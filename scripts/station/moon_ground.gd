class_name MoonGround
extends Node3D
## The ground Eklips stands on: a small moon of Zuva (tools/space/build_moon.py
## makes its shape, its pictures and the list of the stones and things on it;
## the things themselves are tools/blender/build_outpost.py).
##
## There are two ways to see it. From the windows it is lit by its shaders
## alone, like the sky; while the drone flies it takes the light and the
## shadows of the lamps out there. set_flight() changes over, nothing is made
## anew. height() and near() tell whoever flies over it where the ground is.

const DIR := "res://assets/space/"
const OUTPOST := "res://assets/models/ship/outpost.glb"
const FLOOR := -5.6                             # under the ship
const MIDDLE := Vector2(-4.0, -8.0)             # of the fine pictures (x, z)
const HALF := 112.0
const LOW := -30.0                              # moon_shape.png: heights at 0, and how much 1 adds
const SPAN := 64.0
const SMALL := 0.9                              # stones under this size throw no shadow of their own
## Lamplight on the ground (x, z, how wide, how strong): what falls out of the
## hall's windows, and under the lamps on the mast.
const POOLS := [Vector4(-4.3, -11.5, 6.0, 0.30), Vector4(0.0, -11.5, 5.5, 0.30), Vector4(-5.4, -17.0, 4.6, 0.55)]
const MAST_LAMP := Vector3(0.0, 5.05, -0.1)     # on the mast, and which way it shines
const MAST_TURN := Vector3(-40.0, -55.0, 0.0)

static var _heights := PackedByteArray()
static var _wide := 0
static var _step := 3                           # bytes a point

var stones: Array[MeshInstance3D] = []
var things: Array[MeshInstance3D] = []
var lamp: SpotLight3D
var _land: Array[MeshInstance3D] = []
var _window: Array[ShaderMaterial] = []         # near, far
var _flight: Array[ShaderMaterial] = []
var _calm: Array[ShaderMaterial] = []           # the stones' skins from the windows, one for each kind
var _lit: Array[ShaderMaterial] = []            # and in the drone's light
var _thing_calm: ShaderMaterial
var _thing_lit: ShaderMaterial


func build() -> void:
	name = "Moon"
	var pictures := {"near_skin": load(DIR + "moon_skin.webp"), "near_bumps": load(DIR + "moon_bumps.webp"), "far_skin": load(DIR + "moon_far_skin.webp"),
		"far_bumps": load(DIR + "moon_far_bumps.webp"), "dust": load(DIR + "moon_dust.png"), "grain": load(DIR + "belt_grain.png"), "middle": MIDDLE, "near_half": HALF}
	for far in [false, true]:
		var w := SpaceView._mat("moon_window", pictures)
		w.set_shader_parameter("has_near", not far)
		w.set_shader_parameter("sun", SpaceView.SUN)
		w.set_shader_parameter("toward_planet", SpaceView.direction(SpaceView.ZUVA_AZ, SpaceView.ZUVA_EL))
		w.set_shader_parameter("pools", PackedVector4Array(POOLS + [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
		w.set_shader_parameter("pool_count", POOLS.size())
		_window.append(w)
		var f := SpaceView._mat("moon_flight", pictures)
		f.set_shader_parameter("has_near", not far)
		_flight.append(f)
	var parts := GlbModels.meshes(DIR + "moon.glb")
	for n: String in parts:
		var mi := MeshInstance3D.new()
		mi.name = n
		mi.mesh = parts[n]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_land.append(mi)
	for k in BeltField.KINDS:
		var c := SpaceView._mat("space_boulder", SpaceView._skin(k))
		_calm.append(c)
		var l := BeltField.skin(k, BeltField.LOOK["akinti"])
		_lit.append(l)
	_thing_calm = outpost_skin(false)
	_thing_lit = outpost_skin(true)
	for m in _calm + _lit:
		_ground_in(m)
	for r in rocks():
		var mi := MeshInstance3D.new()
		mi.name = "Stone%d" % stones.size()
		mi.mesh = GlbModels.meshes(BeltField.KIT)["Boulder%d" % r["kind"]]
		mi.transform = Transform3D((r["turn"] as Basis).scaled(Vector3.ONE * float(r["size"])), r["at"])
		mi.set_meta("kind", r["kind"])
		mi.set_meta("big", float(r["size"]) > SMALL)
		add_child(mi)
		stones.append(mi)
	for t: Array in MoonRocks.THINGS:
		var mi := GlbModels.mesh_instance(OUTPOST, t[0], "%s%d" % [t[0], things.size()])
		mi.transform = Transform3D(Basis.from_euler(t[2]), t[1])
		mi.set_meta("piece", t[0])
		add_child(mi)
		things.append(mi)
		if t[0] == "Mast":
			lamp = SpotLight3D.new()
			lamp.name = "MastLamp"
			lamp.light_color = Color("ffdca6")
			lamp.light_energy = 5.0
			lamp.spot_range = 17.0
			lamp.spot_angle = 46.0
			lamp.spot_angle_attenuation = 0.8
			lamp.light_cull_mask = BeltField.LAYER
			add_child(lamp)
			lamp.transform = mi.transform * Transform3D(Basis.from_euler(MAST_TURN * PI / 180.0), MAST_LAMP)
	set_flight(false)


## The paint of outpost.glb for either way of seeing it, with the moon's dust
## round the feet of whatever wears it.
static func outpost_skin(flight: bool) -> ShaderMaterial:
	var own := (GlbModels.meshes(OUTPOST)["Mast"] as Mesh).surface_get_material(0) as BaseMaterial3D
	var m := SpaceView._mat("outpost_flight" if flight else "outpost_window", {"paint": own.albedo_texture, "normals": own.normal_texture, "orm": own.orm_texture if own is ORMMaterial3D else own.roughness_texture, "light": own.emission_texture})
	if not flight:
		m.set_shader_parameter("sun", SpaceView.SUN)
	_ground_in(m)
	return m


## The stones on the ground as BeltField knows its boulders.
static func rocks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Array in MoonRocks.ROCKS:
		out.append({"node": null, "at": r[1], "turn": Basis.from_euler(r[3]), "size": r[2], "kind": r[0], "near": true, "spin": 0.0, "axis": Vector3.UP, "ground": true})
	return out


## Stones on the ground wear its dust round their feet.
static func _ground_in(m: ShaderMaterial) -> void:
	m.set_shader_parameter("shape", load(DIR + "moon_shape.png"))
	m.set_shader_parameter("shape_place", Vector4(MIDDLE.x, MIDDLE.y, HALF, 1.0))
	m.set_shader_parameter("shape_height", Vector2(LOW, SPAN))


## `on`: the drone is out, the lamps out there light the ground.
func set_flight(on: bool) -> void:
	var layer := BeltField.LAYER if on else 1
	for mi in _land:
		mi.material_override = (_flight if on else _window)[1 if mi.name.begins_with("Far") else 0]
		mi.layers = layer
	for mi in stones:
		mi.material_override = (_lit if on else _calm)[mi.get_meta("kind")]
		mi.layers = layer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on and mi.get_meta("big") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in things:
		mi.material_override = _thing_lit if on else _thing_calm
		mi.layers = layer
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if lamp != null:
		lamp.visible = on


## What throws a shadow on the ground as seen from inside: the hall and the rooms.
func set_ship(boxes: Array[AABB]) -> void:
	var mid := PackedVector3Array()
	var half := PackedVector3Array()
	for b in boxes.slice(0, 10):
		mid.append(b.get_center())
		half.append(b.size / 2.0)
	var n := mid.size()
	mid.resize(10)
	half.resize(10)
	for m in _window + _calm + [_thing_calm]:
		m.set_shader_parameter("box_mid", mid)
		m.set_shader_parameter("box_half", half)
		m.set_shader_parameter("boxes", n)


## Everything the scanner's ring runs over.
func scanned() -> Array[ShaderMaterial]:
	return _flight + _lit + ([_thing_lit] as Array[ShaderMaterial])


## What the drone may bump into besides ground and stones.
func boxes() -> Array[AABB]:
	var out: Array[AABB] = []
	for mi in things:
		match mi.get_meta("piece"):
			"CableRun":
				pass
			"Mast":
				out.append(AABB(mi.position + Vector3(-0.2, 0, -0.2), Vector3(0.4, 5.0, 0.4)))
				out.append(AABB(mi.position + Vector3(-0.7, 4.7, -0.7), Vector3(1.4, 0.6, 1.4)))
			"Marker":
				out.append(AABB(mi.position + Vector3(-0.1, 0, -0.1), Vector3(0.2, 1.3, 0.2)))
			_:
				out.append((mi.transform * mi.mesh.get_aabb()).grow(-0.12))
	return out


## Whether one of the things stands within `room` metres of this point.
static func is_by_a_thing(p: Vector3, room := 2.6) -> bool:
	for t: Array in MoonRocks.THINGS:
		if t[0] != "CableRun" and Vector2(p.x - t[1].x, p.z - t[1].z).length() < room:
			return true
	return false


# --- feeling the way ----------------------------------------------------------------------

static func height(x: float, z: float) -> float:
	if _heights.is_empty():
		var im := (load(DIR + "moon_shape.png") as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		_wide = im.get_width()
		_heights = im.get_data()
		_step = _heights.size() / (_wide * _wide)
	var u := clampf((x - MIDDLE.x + HALF) / (2.0 * HALF) * _wide - 0.5, 0.0, _wide - 1.001)
	var v := clampf((z - MIDDLE.y + HALF) / (2.0 * HALF) * _wide - 0.5, 0.0, _wide - 1.001)
	var i := int(u)
	var j := int(v)
	var a := (j * _wide + i) * _step
	var b := a + _wide * _step
	var fu := u - i
	var fv := v - j
	var top := lerpf(_heights[a] * 256.0 + _heights[a + 1], _heights[a + _step] * 256.0 + _heights[a + _step + 1], fu)
	var low := lerpf(_heights[b] * 256.0 + _heights[b + 1], _heights[b + _step] * 256.0 + _heights[b + _step + 1], fu)
	return LOW + SPAN * lerpf(top, low, fv) / 65535.0


static func normal(x: float, z: float, e := 0.45) -> Vector3:
	return Vector3(height(x - e, z) - height(x + e, z), 2.0 * e, height(x, z - e) - height(x, z + e)).normalized()


## The ground within `far` metres of a point: {d: distance (negative below),
## n: the way out}, or {}.
static func near(p: Vector3, far := 3.0) -> Dictionary:
	var up := p.y - height(p.x, p.z)
	if up > far * 2.2 + 2.0:
		return {}
	var n := normal(p.x, p.z)
	var d := up * n.y
	if absf(d) < 3.0:                                     # beside a wall or a step the nearest point is not the one below
		var foot := Vector3(p.x, p.y - up, p.z)
		var least := absf(up)
		for ring: float in [0.35, 0.8]:
			for i in 8:
				var q := Vector2.from_angle(TAU * (i + ring) / 8.0) * maxf(absf(d), 0.35) * ring * 1.3
				var at := Vector3(p.x + q.x, height(p.x + q.x, p.z + q.y), p.z + q.y)
				if at.distance_to(p) < least:
					least = at.distance_to(p)
					foot = at
		if least < absf(d) - 0.03 or least < absf(up) - 0.03:
			d = minf(absf(d), least) * signf(up)
			var out := (p - foot) * signf(up)
			n = out.normalized() if out.length() > 0.08 else normal(foot.x, foot.z)
	return {"d": d, "n": n} if d <= far else {}
