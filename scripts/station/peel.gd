class_name Peel
extends Node3D
## Shavings: while the scraper goes through clay or frost a strip rolls up in
## front of its blade; it breaks off, hops over the rim and lies on the bench
## for a while. A few of them are made once and used over and over, all with one
## material: digging gives the graphics card nothing new to compile.

const COUNT := 9
const LONGEST := 0.075                   # then it breaks off by its own weight (m)
const SHORTEST := 0.007                  # shorter ones are only crumbs
const FALL := 7.5
const LIES := 9.0                        # seconds
const RINGS := 46

var ground := Callable()                 # func(point) -> height it can lie on (this node's space)

var _items: Array[Dictionary] = []
var _live := -1                          # the one at the blade
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Peels"
	_mat = ShaderMaterial.new()
	_mat.shader = Kept.shader("peel")
	var mesh := _strip()
	for i in COUNT:
		var mi := MeshInstance3D.new()
		mi.name = "Peel%d" % i
		mi.mesh = mesh
		mi.material_override = _mat
		mi.custom_aabb = AABB(Vector3(-0.02, -0.02, -0.012), Vector3(0.04, 0.04, 0.05))
		mi.visible = false
		mi.set_instance_shader_parameter("seed", float(i) * 0.618)
		add_child(mi)
		_items.append({"mi": mi, "state": 0, "long": 0.0, "thick": 0.001, "core": 0.0026, "loose": 1.7, "way": Vector3.ZERO, "spin": 0.0, "axis": Vector3.RIGHT, "at": Vector3.ZERO, "turn": Basis(), "left": 0.0, "age": 0.0})


## The rock the shavings come from: its picture and the tone of a fresh cut.
func from_rock(picture: Texture2D, cut: Color) -> void:
	_mat.set_shader_parameter("skin", picture)
	_mat.set_shader_parameter("cut_tint", cut)


static func roll_radius(long: float, thick: float, core: float, loose: float) -> float:
	return sqrt(core * core + 2.0 * (maxf(thick * loose, 0.0002) / TAU) * long)


## The blade at `base` took another `ds` metres going `way`; `up` points out of
## the rock. All in this node's space.
func feed(base: Vector3, way: Vector3, up: Vector3, width: float, thick: float, ds: float) -> void:
	if _live < 0:
		_live = _free_one()
		var fresh := _items[_live]
		fresh["state"] = 1
		fresh["long"] = 0.0
		fresh["core"] = _rng.randf_range(0.0020, 0.0031)
		fresh["loose"] = _rng.randf_range(1.45, 2.3)
		fresh["thick"] = thick
		var mi0: MeshInstance3D = fresh["mi"]
		mi0.set_instance_shader_parameter("core", fresh["core"])
		mi0.set_instance_shader_parameter("loose", fresh["loose"])
		mi0.set_instance_shader_parameter("drift", _rng.randf_range(-0.0010, 0.0010))
		mi0.set_instance_shader_parameter("shrink", 1.0)
		mi0.visible = true
	var it := _items[_live]
	var mi: MeshInstance3D = it["mi"]
	it["long"] = float(it["long"]) + ds
	it["thick"] = lerpf(it["thick"], thick, 0.12)
	mi.set_instance_shader_parameter("grown", maxf(0.0006, it["long"]))
	mi.set_instance_shader_parameter("width", width)
	mi.set_instance_shader_parameter("thick", it["thick"])
	var z := (way - up * way.dot(up)).normalized()
	var x := up.cross(z).normalized()
	var want := Basis(x, up, z)
	it["turn"] = want if float(it["long"]) <= ds else Basis((it["turn"] as Basis).get_rotation_quaternion().slerp(want.get_rotation_quaternion(), 0.35))
	mi.transform = Transform3D(it["turn"], base)


## Whether the strip at the blade is so long that it wants to break off.
func ripe() -> bool:
	return _live >= 0 and float(_items[_live]["long"]) > LONGEST


func growing() -> float:
	return _items[_live]["long"] if _live >= 0 else 0.0


## The strip comes off the blade and is pushed `way`. False: there was only a crumb.
func snap(way: Vector3) -> bool:
	if _live < 0:
		return false
	var it := _items[_live]
	var mi: MeshInstance3D = it["mi"]
	_live = -1
	if float(it["long"]) < SHORTEST:
		it["state"] = 0
		mi.visible = false
		return false
	it["state"] = 2
	it["left"] = LIES * _rng.randf_range(0.8, 1.25)
	it["age"] = 0.0
	var r := roll_radius(it["long"], it["thick"], it["core"], it["loose"])
	it["r"] = r
	it["at"] = mi.transform * Vector3(0, 0, r)
	it["way"] = way * _rng.randf_range(0.8, 1.2) + Vector3(0, _rng.randf_range(0.30, 0.50), 0)
	it["axis"] = (mi.basis.x + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))).normalized()
	it["spin"] = _rng.randf_range(6.0, 13.0)
	return true


func sweep() -> void:
	for it in _items:
		if it["state"] >= 2:
			it["left"] = minf(it["left"], 0.3 + _rng.randf() * 0.3)


func lying() -> int:
	return _items.filter(func(it: Dictionary) -> bool: return it["state"] >= 2).size()


func _free_one() -> int:
	var best := 0
	var least := INF
	for i in COUNT:
		if _items[i]["state"] == 0:
			return i
		if float(_items[i]["left"]) < least:
			least = _items[i]["left"]
			best = i
	return best


func _floor(p: Vector3) -> float:
	return ground.call(p) if ground.is_valid() else 0.0


func _process(delta: float) -> void:
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	for it in _items:
		if it["state"] < 2:
			continue
		var mi: MeshInstance3D = it["mi"]
		var r: float = it["r"]
		if it["state"] == 2:
			var v: Vector3 = it["way"]
			v.y -= FALL * delta
			var p: Vector3 = it["at"] + v * delta
			var low := _floor(p) + r * 0.94
			if p.y < low:
				if low - p.y > 0.022:                    # it bumped into the side of something
					p = it["at"]
					v = Vector3(-v.x * 0.3, v.y, -v.z * 0.3)
				else:
					p.y = low
					v.y = -v.y * 0.24 if v.y < -0.25 else 0.0
					v.x *= 0.62
					v.z *= 0.62
					# once down it lies on its side and rolls a little
					it["spin"] = Vector2(v.x, v.z).length() / r
					var roll := Vector3(v.z, 0, -v.x)
					if roll.length() > 0.01:
						it["axis"] = roll.normalized()
			it["way"] = v
			it["at"] = p
			it["age"] = float(it["age"]) + delta
			it["turn"] = (Basis(it["axis"], float(it["spin"]) * delta) * (it["turn"] as Basis)).orthonormalized()
			# its own axis comes down level
			var ax: Vector3 = (it["turn"] as Basis).x
			if v.y == 0.0 and absf(ax.y) > 0.01:
				var flat := Vector3(ax.x, 0, ax.z).normalized()
				it["turn"] = Basis(Quaternion(ax, ax.slerp(flat, minf(1.0, delta * 14.0)).normalized())) * (it["turn"] as Basis)
			if v.length() < 0.015 and absf(ax.y) < 0.05 or it["age"] > 2.0:
				it["state"] = 3
		it["left"] = float(it["left"]) - delta
		var k := clampf(float(it["left"]) / 0.3, 0.0, 1.0)
		mi.set_instance_shader_parameter("shrink", k)
		var b: Basis = it["turn"]
		mi.transform = Transform3D(b, (it["at"] as Vector3) - b * Vector3(0, 0, r) * k)
		if k <= 0.0:
			it["state"] = 0
			mi.visible = false


## A closed strip, 1 wide and 1 long. UV2.x: 1 on the side that slid over the blade.
static func _strip() -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	# four faces: outer, inner, two edges; each with its own corners
	var faces := [
		[Vector3(-0.5, 0, 1), Vector3(0.5, 0, 1), Vector3(0, 0, 1), 1.0],
		[Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0, -1), 0.0],
		[Vector3(0.5, 0, 1), Vector3(0.5, 0, 0), Vector3(1, 0, 0), 0.0],
		[Vector3(-0.5, 0, 0), Vector3(-0.5, 0, 1), Vector3(-1, 0, 0), 0.0],
	]
	for f: Array in faces:
		var base := v.size()
		for i in RINGS + 1:
			var y := float(i) / RINGS
			for e in 2:
				v.append((f[e] as Vector3) + Vector3(0, y, 0))
				n.append(f[2])
				uv2.append(Vector2(f[3], y))
		for i in RINGS:
			var a := base + i * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
