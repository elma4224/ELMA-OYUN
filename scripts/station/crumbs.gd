class_name Crumbs
extends Node3D
## Loose bits at the bench: chips and grains that fly off a tool, hop over the
## bench and lie there for a while, and small motes (dust, sparks, drops). The
## pool is made once, with one material for each kind: while the player works
## nothing new is built and the graphics card has nothing to compile.

const CHIPS := 240
const MOTES := 150
const KINDS := 3                         # rock chip models in use
const FALL := 7.5                        # m/s2
const BOUNCE := 0.30
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var ground := Callable()                 # func(point) -> height a bit can lie on (this node's space)

var _chips: Array[MultiMesh] = []
var _motes: MultiMesh
var _at := PackedVector3Array()          # chips, one entry each
var _way := PackedVector3Array()
var _spin := PackedVector3Array()
var _turn: Array[Basis] = []
var _size := PackedVector3Array()
var _left := PackedFloat32Array()        # seconds it still lies there; below 0.35 it shrinks
var _live: Array[int] = []               # chips in the air
var _lying: Array[int] = []
var _next := 0
var _drift: Array[Dictionary] = []       # motes on their way
var _free: Array[int] = []
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Crumbs"
	var models := GeodeModels.meshes(GeodeModels.CHIP_PATH)
	var keys := models.keys()
	keys.sort()
	var room := AABB(Vector3(-1.2, 0.5, -1.0), Vector3(2.4, 1.6, 2.4))
	for k in KINDS:
		var mesh := models[keys[k % keys.size()]] as Mesh
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = CHIPS / KINDS
		mm.custom_aabb = room
		var mi := MultiMeshInstance3D.new()
		mi.name = "Chips%d" % k
		mi.multimesh = mm
		var m := (mesh.surface_get_material(0) as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.vertex_color_use_as_albedo = true
		mi.material_override = m
		add_child(mi)
		_chips.append(mm)
	_at.resize(CHIPS)
	_way.resize(CHIPS)
	_spin.resize(CHIPS)
	_size.resize(CHIPS)
	_left.resize(CHIPS)
	for i in CHIPS:
		_turn.append(Basis.IDENTITY)
		_chips[i % KINDS].set_instance_transform(i / KINDS, GONE)
	var dot := QuadMesh.new()
	dot.size = Vector2(2.0, 2.0)
	_motes = MultiMesh.new()
	_motes.transform_format = MultiMesh.TRANSFORM_3D
	_motes.use_colors = true
	_motes.use_custom_data = true
	_motes.mesh = dot
	_motes.instance_count = MOTES
	_motes.custom_aabb = room
	var mist := MultiMeshInstance3D.new()
	mist.name = "Motes"
	mist.multimesh = _motes
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = Kept.shader("mote")
	mist.material_override = mat
	add_child(mist)
	for i in MOTES:
		_motes.set_instance_transform(i, GONE)
		_free.append(i)


## One chip leaves `at` with the speed `way`; `flat` presses it to a flake, it
## lies `stay` seconds where it lands.
func chip(at: Vector3, way: Vector3, size: float, col: Color, flat := 1.0, stay := 1.2) -> void:
	var i := _next
	_next = (_next + 1) % CHIPS
	_live.erase(i)
	_lying.erase(i)
	_at[i] = at
	_way[i] = way
	_spin[i] = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 22.0
	_turn[i] = Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0.0))
	_size[i] = Vector3(1.0, flat, _rng.randf_range(0.7, 1.0)) * (size / GeodeModels.CHIP_R0)
	_left[i] = stay
	_live.append(i)
	_chips[i % KINDS].set_instance_color(i / KINDS, col)
	_draw_chip(i, 1.0)


## A handful, thrown to `side` (a direction) with the speed `push`.
func chips(at: Vector3, side: Vector3, n: int, size_min: float, size_max: float, cols: Array, flat := 1.0, push := 0.45, stay := 1.2) -> void:
	for k in n:
		var a := _rng.randf_range(-1.1, 1.1)
		var way := side.rotated(Vector3.UP, a) * push * _rng.randf_range(0.5, 1.3) + Vector3(0, _rng.randf_range(0.45, 1.05) * push * 1.5, 0)
		chip(at, way, _rng.randf_range(size_min, size_max), cols[_rng.randi() % cols.size()], flat, stay * _rng.randf_range(0.75, 1.3))


## A dot that drifts from `from` to `to` and fades. `shine`: how much light it
## gives itself, `airy`: 0 a drop or a grain, 1 a breath of dust or mist.
func mote(from: Vector3, to: Vector3, col: Color, size: float, shine: float, life: float, airy := 0.0) -> void:
	if _free.is_empty():
		return
	var i: int = _free.pop_back()
	_motes.set_instance_custom_data(i, Color(shine, airy, 0, 0))
	_drift.append({"i": i, "from": from, "to": to, "col": col, "size": size, "t": 0.0, "life": maxf(life, 0.05)})


## A little cloud that spreads while it goes. `thick`: how much it hides.
func puff(at: Vector3, way: Vector3, n: int, col: Color, size := 0.004, life := 0.55, thick := 0.20) -> void:
	for k in n:
		var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.6, 1), _rng.randf_range(-1, 1)) * 0.6
		mote(at + off * size, at + (way + off * way.length()) * _rng.randf_range(0.6, 1.2), Color(col.darkened(0.12), thick), size * _rng.randf_range(1.6, 3.2), 0.0, life * _rng.randf_range(0.9, 1.6), 1.0)


## Everything that lies about is wiped away.
func sweep() -> void:
	for i in _lying + _live:
		_left[i] = minf(_left[i], 0.35 + _rng.randf() * 0.25)


func lying() -> int:
	return _lying.size()


func _draw_chip(i: int, k: float) -> void:
	_chips[i % KINDS].set_instance_transform(i / KINDS, Transform3D(_turn[i] * Basis.from_scale(_size[i] * k), _at[i]))


func _ground(p: Vector3) -> float:
	return ground.call(p) if ground.is_valid() else 0.0


func _process(delta: float) -> void:
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	for i: int in _live.duplicate():
		_way[i].y -= FALL * delta
		var p := _at[i] + _way[i] * delta
		var w := _spin[i]
		if w.length_squared() > 0.01:
			_turn[i] = Basis(w.normalized(), w.length() * delta) * _turn[i]
		var low := _ground(p) + _size[i].y * GeodeModels.CHIP_R0 * 0.35
		if p.y < low and _way[i].y < 0.0:
			p.y = low
			if _way[i].y > -0.35:
				_live.erase(i)
				_lying.append(i)
			else:
				_way[i] = Vector3(_way[i].x * 0.5, -_way[i].y * BOUNCE, _way[i].z * 0.5)
				_spin[i] *= 0.4
		_at[i] = p
		_draw_chip(i, 1.0)
	for i: int in _lying.duplicate():
		_left[i] -= delta
		if _left[i] < 0.35:
			_draw_chip(i, maxf(0.0, _left[i] / 0.35))
			if _left[i] <= 0.0:
				_lying.erase(i)
	for m: Dictionary in _drift.duplicate():
		m["t"] = float(m["t"]) + delta / float(m["life"])
		var t: float = m["t"]
		var i: int = m["i"]
		if t >= 1.0:
			_drift.erase(m)
			_free.append(i)
			_motes.set_instance_transform(i, GONE)
			continue
		var col: Color = m["col"]
		col.a *= 1.0 - t * t
		var at := (m["from"] as Vector3).lerp(m["to"], 1.0 - (1.0 - t) * (1.0 - t))
		_motes.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(m["size"])), at))
		_motes.set_instance_color(i, col)
