class_name GemDirt
extends RefCounted
## What sticks to a crystal that was just dug out, and the scratches the tools
## left on it: a small 3D picture round the stone (dirt and scratch per cell)
## that a thin overlay shows on its baked skin. rub() cleans where the brush is,
## scratch() leaves a mark. Everything is measured in the model's own space
## (radius GeodeModels.MINERAL_R0).

const N := 30
const SPOTS := 420                       # points on the skin that are looked at for left()
const DONE := 0.05                       # less than this goes by itself

static var _tris := {}                   # model (Minerals.model_of) -> its triangles
static var _trees := {}
static var _spots := {}

var mineral: StringName                  # its model
var material: ShaderMaterial
var wet := 0.0
var box := AABB()

var _cells := PackedByteArray()          # two bytes each: dirt, scratch
var _slices: Array[Image] = []
var _tex: ImageTexture3D
var _changed := {}                       # slices to send again
var _on := PackedFloat32Array()          # dirt at each spot
var _left := 1.0


## The model's triangles, read back from the graphics card once: the room asks
## for every mineral while it loads, that reading stops the picture.
static func tris(id: StringName) -> PackedVector3Array:
	if not _tris.has(id):
		var stone := GeodeModels.mineral_stone(id, GeodeModels.MINERAL_R0)
		_tris[id] = GeodeModels._triangles(stone.mesh)
		stone.free()
	return _tris[id]


static func tree(id: StringName) -> TriangleMesh:
	if not _trees.has(id):
		_trees[id] = MeshKit.tree(tris(id))
	return _trees[id]


## Points spread evenly over the skin the player can get at.
static func spots(id: StringName) -> PackedVector3Array:
	if _spots.has(id):
		return _spots[id]
	var t := tris(id)
	var sums := PackedFloat32Array()
	var sum := 0.0
	for i in range(0, t.size(), 3):
		sum += (t[i + 1] - t[i]).cross(t[i + 2] - t[i]).length()
		sums.append(sum)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var out := PackedVector3Array()
	var search := tree(id)
	for n in SPOTS * 3:
		var k := sums.bsearch(rng.randf() * sum) * 3
		var u := rng.randf()
		var v := rng.randf()
		if u + v > 1.0:
			u = 1.0 - u
			v = 1.0 - v
		var p := t[k] + (t[k + 1] - t[k]) * u + (t[k + 2] - t[k]) * v
		# a spot in a crack that no brush reaches does not count
		var way := (p - Vector3(0, 0.018, 0)).normalized()
		if MeshKit.ray_tree(search, p + way * 0.0008, way).is_empty():
			out.append(p)
			if out.size() >= SPOTS:
				break
	_spots[id] = out
	return out


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = Kept.shader("gem_dirt")
	_cells.resize(N * N * N * 2)
	for k in N:
		_slices.append(Image.create_from_data(N, N, false, Image.FORMAT_RG8, _cells.slice(0, N * N * 2)))
	_tex = ImageTexture3D.new()
	_tex.create(Image.FORMAT_RG8, N, N, N, false, _slices)
	material.set_shader_parameter("layer", _tex)


## Covers `stone` (Minerals.specimen) afresh.
func lay(id: StringName, stone: Node3D, rock: Color, seed_value: int) -> void:
	mineral = id
	wet = 0.0
	box = AABB(tris(id)[0], Vector3.ZERO)
	for p in tris(id):
		box = box.expand(p)
	box = box.grow(box.get_longest_axis_size() * 0.05)
	var rough := FastNoiseLite.new()
	rough.seed = seed_value
	rough.frequency = 0.11
	rough.fractal_octaves = 2
	for k in N:
		for j in N:
			for i in N:
				_cells[((k * N + j) * N + i) * 2] = int(clampf(0.66 + 0.60 * rough.get_noise_3d(i, j, k), 0.16, 1.0) * 255.0)
				_cells[((k * N + j) * N + i) * 2 + 1] = 0
		_changed[k] = true
	material.set_shader_parameter("box_at", box.position)
	material.set_shader_parameter("box_size", box.size)
	material.set_shader_parameter("clay", rock.lerp(Color("cbb9a3"), 0.35))
	material.set_shader_parameter("clay_dark", rock.darkened(0.42))
	material.set_shader_parameter("glint", -1.0)
	(stone.get_node("Stone") as MeshInstance3D).material_overlay = material
	_on.resize(spots(id).size())
	_look_all()
	flush()


## The stone broke: `model` is what is left of it, the dirt stays where it was.
func become(model: StringName) -> void:
	mineral = model
	_on.resize(spots(model).size())
	_look_all()


func _cell(p: Vector3) -> Vector3i:
	var q := (p - box.position) / box.size * N
	return Vector3i(clampi(int(q.x), 0, N - 1), clampi(int(q.y), 0, N - 1), clampi(int(q.z), 0, N - 1))


## Takes `amount` of dirt off round `p` (model space), less toward `reach`.
func rub(p: Vector3, reach: float, amount: float) -> void:
	_around(p, reach, func(i: int, near: float) -> void:
		_cells[i] = maxi(0, _cells[i] - int(ceilf(amount * near * 255.0))))
	var pts := spots(mineral)
	for i in pts.size():
		if pts[i].distance_squared_to(p) < reach * reach * 1.3:
			_look_at(i)
	_sum()


## A tool slipped over the skin at `p`.
func scratch(p: Vector3, reach: float) -> void:
	_around(p, reach, func(i: int, near: float) -> void:
		_cells[i + 1] = mini(255, _cells[i + 1] + int(near * 210.0))
		_cells[i] = maxi(0, _cells[i] - int(near * 90.0)))


func _around(p: Vector3, reach: float, change: Callable) -> void:
	var a := _cell(p - Vector3.ONE * reach)
	var b := _cell(p + Vector3.ONE * reach)
	var one := box.size / N
	for k in range(a.z, b.z + 1):
		for j in range(a.y, b.y + 1):
			for i in range(a.x, b.x + 1):
				var c := box.position + one * Vector3(i + 0.5, j + 0.5, k + 0.5)
				var d := c.distance_to(p) / reach
				if d < 1.0:
					change.call(((k * N + j) * N + i) * 2, 1.0 - d * d)
		_changed[k] = true


func _look_at(i: int) -> void:
	var c := _cell(spots(mineral)[i])
	_on[i] = _cells[((c.z * N + c.y) * N + c.x) * 2] / 255.0


func _look_all() -> void:
	for i in _on.size():
		_look_at(i)
	_sum()


func _sum() -> void:
	var s := 0.0
	var all := 0.0001
	for v in _on:
		s += minf(1.0, v * 1.6)
		all += 1.0
	_left = s / all


## 1: as it came out of the rock, 0: clean.
func left() -> float:
	return _left


## Everything at once: 1 leaves it as it is, 0 cleans it.
func fade(to: float) -> void:
	var most := int(clampf(to, 0.0, 1.0) * 255.0)
	for i in range(0, _cells.size(), 2):
		if _cells[i] > most:
			_cells[i] = most
	for k in N:
		_changed[k] = true
	_look_all()


func set_wet(w: float) -> void:
	if absf(w - wet) > 0.004 or w == 0.0 and wet != 0.0:
		wet = w
		material.set_shader_parameter("wet", w)


## Where the dirt lies thickest among what `eye` (model space) can see: for the
## robot and the tests.
func worst(eye: Vector3) -> Vector3:
	var best := Vector3.INF
	var most := 0.04
	var pts := spots(mineral)
	for i in pts.size():
		var way := (eye - pts[i]).normalized()
		if _on[i] > most and MeshKit.ray_tree(tree(mineral), pts[i] + way * 0.0009, way).is_empty():
			most = _on[i]
			best = pts[i]
	return best


## Sends what changed to the picture (once a frame).
func flush() -> void:
	if _changed.is_empty():
		return
	for k: int in _changed:
		_slices[k] = Image.create_from_data(N, N, false, Image.FORMAT_RG8, _cells.slice(k * N * N * 2, (k + 1) * N * N * 2))
	_changed.clear()
	_tex.update(_slices)
