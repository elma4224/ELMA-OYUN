class_name SpaceView
extends Node3D
## What the windows look out on (assets/space, made by tools/space): the small
## moon Eklips stands on (MoonGround), the broken planet Zuva over its hills
## with the ring of its rubble, and stones of the belt drifting by above the
## ground. The shaders light all of it with a sun of its own; no lamp of the
## station reaches it.

const DIR := "res://assets/space/"
const SUN := Vector3(-0.80, 0.45, 0.40)          # toward the sun, for everything out there
const SKY_R := 2600.0
const ZUVA_AZ := -6.0                            # where Zuva stands from the hangar (degrees, distance)
const ZUVA_EL := 6.5
const ZUVA_DIST := 1040.0
const ZUVA_SCALE := 2.6                          # everything of the planet is built for 400 m and stands that much farther: behind the hills
const ZUVA_R := 74.0
const BITE := Vector3(0.66, 0.10, 0.74)          # the open side (tools/space BITE)
const RING_TILT := Vector3(17.0, 0.0, -14.0)
const RING_SPIN := 0.0022                        # rad/s
const LANE := 150.0                              # drifting stones wrap in a lane this wide
const LANE_FROM := 104.0                         # metres: no boulder floats where the drone could fetch it (BeltField.REACH)
const LANE_FAR := 340.0                          # their lane is wider: it is farther off
const LANE_END := 6.0                            # they shrink away over its last metres, nobody sees one vanish
const PLAIN := 0.010                             # radius : distance; whatever looks bigger is a boulder with a skin of its own
const SPECK := 2.4                               # smaller stones round Zuva are a few pixels wide: 80 faces will do
const FACES := [1200, 1800, 3500]                # triangles at most: a bigger one from the windows; a speck and a bigger one through the telescope

var zuva: Node3D
var moon: MoonGround
var boulders: Array[Dictionary] = []             # {node, size, x, drift, axis, spin, turn}
var _ring: Node3D
var _clouds: Array[Dictionary] = []              # {node, kind, big, plain, skin}
var _t := 0.0

static var _levels := {}                         # Vector2i(kind, most triangles): the boulder's mesh


func build(seed_value := 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ball := SphereMesh.new()
	ball.radius = SKY_R
	ball.height = SKY_R * 2.0
	ball.radial_segments = 32
	ball.rings = 16
	var far := _mat("space_sky", {"sky": load(DIR + "sky.png")})
	far.render_priority = Material.RENDER_PRIORITY_MIN      # it writes no depth: the engine lays it among the see-through things, and it must be the first of them
	var sky := _part(self, "Sky", ball, far)
	sky.custom_aabb = AABB(Vector3.ONE * -SKY_R, Vector3.ONE * SKY_R * 2.0)
	zuva = Node3D.new()
	zuva.name = "Zuva"
	add_child(zuva)
	zuva.position = direction(ZUVA_AZ, ZUVA_EL) * ZUVA_DIST
	zuva.scale = Vector3.ONE * ZUVA_SCALE
	var skin := {"skin": load(DIR + "zuva_albedo.png"), "bumps": load(DIR + "zuva_bumps.png"), "sun": SUN}
	var body := _part(zuva, "Body", _mesh("zuva.glb", "Zuva"), _mat("space_zuva", skin))
	body.scale = Vector3.ONE * ZUVA_R
	var shell := SphereMesh.new()
	shell.radius = 1.0
	shell.height = 2.0
	shell.radial_segments = 96
	shell.rings = 48
	var air := _part(zuva, "Air", shell, _mat("space_air", {"sun": SUN}))
	air.scale = Vector3.ONE * ZUVA_R * 1.045
	_build_ring(rng)
	_build_wound(rng)
	moon = MoonGround.new()
	add_child(moon)
	moon.build()
	_build_lane(rng)
	look_closer(false)


## Unit vector from azimuth (0 = straight out of the windows, + right) and elevation.
static func direction(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))


func _process(delta: float) -> void:
	_t += delta
	if _ring != null:
		_ring.rotate_object_local(Vector3.UP, RING_SPIN * delta)
		zuva.get_node("Body").rotation_degrees = Vector3(0.0, 5.0 * sin(_t * 0.008), 1.5 * sin(_t * 0.005))
	for b in boulders:
		var node := b["node"] as Node3D
		if node.is_visible_in_tree():
			_drift(b)


## Through the telescope the specks grow to stones: they are the belt's
## boulders too, as the bigger ones always are.
func look_closer(on: bool) -> void:
	for c in _clouds:
		var mi := c["node"] as MultiMeshInstance3D
		var real: bool = on or c["big"]
		mi.multimesh.mesh = _level(c["kind"], FACES[(2 if c["big"] else 1) if on else 0]) if real else _mesh("rocks.glb", "Grit%d" % c["kind"])
		mi.material_override = c["skin"] if real else c["plain"]


## The rubble that has spread into a tilted ring round the planet.
func _build_ring(rng: RandomNumberGenerator) -> void:
	var tilt := Node3D.new()
	tilt.name = "RingTilt"
	tilt.rotation_degrees = RING_TILT
	zuva.add_child(tilt)
	_ring = Node3D.new()
	_ring.name = "Ring"
	tilt.add_child(_ring)
	for kind in 4:
		var places := []
		for i in (420 if kind > 1 else 90):
			var r := ZUVA_R * (1.42 + 0.92 * pow(rng.randf(), 1.4) + (0.09 if rng.randf() < 0.3 else 0.0))
			var a := rng.randf() * TAU
			var big := pow(rng.randf(), 5.0)
			var s := lerpf(0.35, 4.2, big) if kind > 1 else lerpf(0.8, 5.5, big)
			places.append([Vector3(cos(a) * r, rng.randfn(0.0, 2.6), sin(a) * r), s, 0.25, 0.0, rng.randf_range(0.75, 1.0)])
		_cloud(_ring, "Ring%d" % kind, kind, places, rng, 0.0)


## Pieces still leaving the open side.
func _build_wound(rng: RandomNumberGenerator) -> void:
	for kind in 2:
		var places := []
		for i in 46:
			var out := pow(rng.randf(), 1.2)
			var side := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * lerpf(0.42, 0.75, out)
			var dir := (BITE.normalized() + side + Vector3(0.35, 0.16, 0.0) * out).normalized()
			var s := lerpf(4.2, 0.6, sqrt(out)) * rng.randf_range(0.3, 1.0)
			places.append([dir * ZUVA_R * lerpf(1.02, 1.9, out), s, 0.18, 0.0, 1.0])
		_cloud(zuva, "Wound%d" % kind, kind, places, rng, 0.0)


## Stones of the belt that drift by over the hills, all of them farther out than
## the drone goes, and grit near the glass. The bigger ones are the belt's own
## boulders.
func _build_lane(rng: RandomNumberGenerator) -> void:
	var lane := Node3D.new()
	lane.name = "Boulders"
	add_child(lane)
	for kind in 4:
		var skin := _mat("space_boulder", _skin(kind))
		var places := []
		for i in 24:
			var near := rng.randf()
			var z := -lerpf(LANE_FROM, 165.0, near * near)
			var s := lerpf(0.05, 2.1, pow(rng.randf(), 1.7)) * 3.6
			var p := [Vector3(rng.randf_range(-LANE_FAR, LANE_FAR) * 0.5, rng.randf_range(3.0, 7.0) - z * (0.05 + 0.15 * absf(rng.randfn())) + s, z), s, rng.randf_range(0.05, 0.5), rng.randf_range(0.12, 0.5), 1.0]
			if s / -z < PLAIN:
				places.append(p)
			else:
				_boulder(lane, kind, p, skin)
		for i in 40:                                              # grit
			var z := -rng.randf_range(6.5, 26.0)
			places.append([Vector3(rng.randf_range(-LANE, LANE) * 0.5, rng.randf_range(0.5, 13.0), z), rng.randf_range(0.006, 0.03), rng.randf_range(0.3, 1.4), rng.randf_range(0.1, 0.35), 1.0])
		_cloud(self, "Lane%d" % kind, kind, places, rng, LANE)


## One of the bigger ones; `p` as in _cloud.
func _boulder(parent: Node3D, kind: int, p: Array, skin: ShaderMaterial) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = boulders.size() * 7919 + kind
	var mi := _part(parent, "Boulder%d" % boulders.size(), _mesh("belt.glb", "Boulder%d" % kind), skin)
	mi.position = p[0]
	var b := {"node": mi, "size": p[1], "x": (p[0] as Vector3).x, "drift": p[3], "axis": Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(),
		"spin": float(p[2]) * (0.5 if rng.randf() < 0.5 else -0.5), "turn": Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU)}
	boulders.append(b)
	_drift(b)


## Where a boulder is by now, and how it has turned.
func _drift(b: Dictionary) -> void:
	var node := b["node"] as Node3D
	var x := fposmod(float(b["x"]) + _t * float(b["drift"]) + LANE_FAR * 0.5, LANE_FAR) - LANE_FAR * 0.5
	var here := clampf((LANE_FAR * 0.5 - absf(x)) / LANE_END, 0.02, 1.0)
	node.transform = Transform3D((Basis(b["axis"], _t * float(b["spin"])) * (b["turn"] as Basis)).scaled(Vector3.ONE * float(b["size"]) * here), Vector3(x, node.position.y, node.position.z))


## `places`: [position, size, spin, drift, brightness]. What passes the glass
## in a lane is small by itself, round Zuva the size decides.
func _cloud(parent: Node3D, n: String, kind: int, places: Array, rng: RandomNumberGenerator, span: float) -> void:
	var big := []
	var small := []
	for p: Array in places:
		var b := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * float(p[1]))
		var how := Color(rng.randf(), float(p[2]) * (1.0 if rng.randf() < 0.5 else -1.0), p[3], p[4])
		(small if span > 0.0 or float(p[1]) < SPECK else big).append([Transform3D(b, p[0]), how, (p[0] as Vector3).length() + float(p[1])])
	var skin := _mat("space_ring", _skin(kind))
	skin.set_shader_parameter("span", span)
	var plain := _mat("space_rock", {"sun": SUN, "span": span})
	if not big.is_empty():
		_clouds.append({"node": _stones(parent, n, big, _level(kind, FACES[1])), "kind": kind, "big": true, "plain": plain, "skin": skin})
	if not small.is_empty():
		_clouds.append({"node": _stones(parent, n if big.is_empty() else n + "Specks", small, _level(kind, FACES[0])), "kind": kind, "big": false, "plain": plain, "skin": skin})


## `laid`: [transform, custom data, how far from the middle it reaches]
func _stones(parent: Node3D, n: String, laid: Array, stone: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.mesh = stone                                       # before the places: the engine measures them against it
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.instance_count = laid.size()
	var reach := 1.0
	for i in laid.size():
		mm.set_instance_transform(i, laid[i][0])
		mm.set_instance_custom_data(i, laid[i][1])
		reach = maxf(reach, laid[i][2])
	var mi := MultiMeshInstance3D.new()
	mi.name = n
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
	parent.add_child(mi)
	return mi


## A boulder of the belt with at most `most` triangles: one of the coarser
## levels its import made, as a mesh by itself. A MultiMesh would always draw
## the finest one.
static func _level(kind: int, most: int) -> Mesh:
	var key := Vector2i(kind, most)
	if _levels.has(key):
		return _levels[key]
	var fine := _mesh("belt.glb", "Boulder%d" % kind)
	var arrays := fine.surface_get_arrays(0)
	var known := RenderingServer.mesh_get_surface(fine.get_rid(), 0)
	var wide := 4 if int(known["vertex_count"]) > 65535 else 2
	for l: Dictionary in known.get("lods", []):
		var raw: PackedByteArray = l["index_data"]
		if raw.size() / wide <= most * 3:
			var order := PackedInt32Array()
			for i in range(0, raw.size(), wide):
				order.append(raw.decode_u32(i) if wide == 4 else raw.decode_u16(i))
			_keep_used(arrays, order)
			break
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_levels[key] = m
	return m


## A coarser level names few of the fine one's points: only those stay.
static func _keep_used(arrays: Array, order: PackedInt32Array) -> void:
	var to := {}
	var used := PackedInt32Array()
	for i in order.size():
		var v := order[i]
		if not to.has(v):
			to[v] = used.size()
			used.append(v)
		order[i] = to[v]
	var all := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k in Mesh.ARRAY_MAX:
		if arrays[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var each: int = arrays[k].size() / all                       # numbers for each point (4 for a tangent)
		var less: Variant = arrays[k].duplicate()
		less.resize(used.size() * each)
		for i in used.size():
			for j in each:
				less[i * each + j] = arrays[k][used[i] * each + j]
		arrays[k] = less
	arrays[Mesh.ARRAY_INDEX] = order


## A boulder of the belt and what it wears out there, for whoever needs one
## more. `most`: triangles at most (0: as fine as it is).
static func boulder(kind: int, most := 0) -> Mesh:
	return _mesh("belt.glb", "Boulder%d" % kind) if most == 0 else _level(kind, most)


static func boulder_skin(kind: int) -> ShaderMaterial:
	return _mat("space_boulder", _skin(kind))


static func _skin(kind: int) -> Dictionary:
	return {"skin": load(DIR + "belt_skin%d.webp" % kind), "bumps": load(DIR + "belt_bumps%d.jpg" % kind), "grain": load(DIR + "belt_grain.png"), "sun": SUN}


static func _mesh(file: String, mesh_name: String) -> Mesh:
	return GlbModels.meshes(DIR + file).get(mesh_name)


static func _mat(shader: String, values: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Kept.shader(shader)
	for k in values:
		m.set_shader_parameter(k, values[k])
	return m


func _part(parent: Node3D, n: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
