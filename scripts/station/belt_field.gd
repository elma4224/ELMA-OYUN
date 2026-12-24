class_name BeltField
extends Node3D
## What the drone flies through: the moon's ground with the stones that lie on
## it (MoonGround), the belt's boulders floating above it (tools/space/
## build_belt.py), rubble, dust, and the stones worth bringing home: in the
## dust, on a boulder, or adrift. Answers two questions: what is close to this
## point, and what does the scanner find.

signal found(stone: Dictionary)

const KIT := "res://assets/space/belt.glb"
const DIR := "res://assets/space/"
const KINDS := 4
const SHAPE := Vector2(0.4, 1.6)                # radius at grey 0 and 1 in belt_shape.png
const LAYER := 1 << 11                          # what is outside: lit by the sun out there, not by the ship's lamps
const REACH := 92.0                             # the drone's signal ends here (metres from HOME)
const HOME := Vector3(-3.6, -1.6, -7.2)         # in front of the hatch
const KEEP := AABB(Vector3(-40, -13, -15.0), Vector3(84, 29, 60))   # room for the ship
const WAVE := 34.0                              # m/s of the scanner's ring
const STONES := 15
const GUESS := 5.0                              # metres: how far off the map is about a stone nobody scanned
const STONE_R := Vector2(0.10, 0.128)           # light and heavy
const RUBBLE := 110                             # pieces of each kind
const ROOF := 46.0                              # boulders float up to here
const CELL := 12.0                              # rocks are looked up by where they are, in blocks of this size
const CLOSE := 3.5                              # as far as that look reaches; near() with more goes through all
const PEBBLE := 0.12                            # rubble bigger than this has a boulder's skin
## What each stretch of the belt looks like: which boulders, their tint, the
## dust on them.
const LOOK := {
	"akinti": {"kinds": [4, 1, 1, 3], "tint": Color("ffffff"), "dust": Color("a99f9a"), "dusty": 0.45},
	"kiyi": {"kinds": [1, 6, 0, 1], "tint": Color("ffeed6"), "dust": Color("d2ab78"), "dusty": 0.75},
	"sayfa": {"kinds": [1, 0, 6, 1], "tint": Color("e6eeff"), "dust": Color("cfdde6"), "dusty": 0.85},
	"bogaz": {"kinds": [1, 1, 1, 5], "tint": Color("f2cdbf"), "dust": Color("9c5a44"), "dusty": 0.70},
}

static var _radii := []                         # kind -> PackedFloat32Array (64 x 32)

var rocks: Array[Dictionary] = []               # {node, at, turn, size, kind, spin, ground: lies on the moon}
var pebbles: Array[Dictionary] = []             # {node, axis, spin}
var stones: Array[Dictionary] = []              # {node, info, at, r, seen, known, glow, taken}
var scan := {}                                  # the ring on its way: {from, reach, far, shown}
var dust: ShaderMaterial
var others: Array[ShaderMaterial] = []          # what else the scanner's ring runs over (MoonGround.scanned)
var _skins: Array[ShaderMaterial] = []
var _cells := {}                                # block -> the rocks near it
var _rng := RandomNumberGenerator.new()


## `infos`: the geodes to lay out (GameState.roll_geode).
func build(zone: String, infos: Array, seed_value := 0) -> void:
	name = "Belt"
	if seed_value != 0:
		_rng.seed = seed_value
	else:
		_rng.randomize()
	var look: Dictionary = LOOK.get(zone, LOOK["akinti"])
	for k in KINDS:
		_skins.append(skin(k, look))
	_lay_rocks(look["kinds"])
	_lay_rubble()
	_build_dust()
	for i in infos.size():
		_lay_stone(infos[i], i)


## What a boulder of this kind wears in a stretch of the belt (LOOK).
static func skin(kind: int, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("belt_rock")
	m.set_shader_parameter("skin", load(DIR + "belt_skin%d.webp" % kind))
	m.set_shader_parameter("bumps", load(DIR + "belt_bumps%d.jpg" % kind))
	m.set_shader_parameter("grain", load(DIR + "belt_grain.png"))
	m.set_shader_parameter("tint", look["tint"])
	m.set_shader_parameter("dust", look["dust"])
	m.set_shader_parameter("dusty", look["dusty"])
	m.set_shader_parameter("up", Vector3(0.35, 0.9, -0.2).normalized())
	return m


## The air out there: no warm ceiling, only the sky's faint blue in the shadows.
## The picture is developed as inside (RoomLight), so the sky keeps its colours.
static func outside_air() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10151f")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6f7fae")
	env.ambient_light_energy = 0.34
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = RoomLight.EXPOSURE
	env.tonemap_white = RoomLight.TONEMAP_WHITE
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.0
	return env


static func outside_sun() -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.name = "OutsideSun"
	l.light_color = Color("fff0d8")
	l.light_energy = 2.5
	l.light_specular = 0.8
	l.light_cull_mask = LAYER
	l.shadow_caster_mask = LAYER            # what stands inside the ship is behind its hull
	l.shadow_enabled = true
	l.shadow_bias = 0.06
	l.shadow_normal_bias = 1.4
	l.shadow_blur = 1.2
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	l.directional_shadow_max_distance = 95.0
	l.directional_shadow_split_1 = 0.06
	l.directional_shadow_split_2 = 0.18
	l.directional_shadow_split_3 = 0.45
	l.directional_shadow_blend_splits = true          # no straight line across a shadow where two maps meet
	l.look_at_from_position(Vector3.ZERO, -SpaceView.SUN, Vector3.UP)
	return l


# --- the boulders -----------------------------------------------------------------------

func _pick_kind(weights: Array) -> int:
	var sum := 0.0
	for w in weights:
		sum += w
	var p := _rng.randf() * sum
	for k in weights.size():
		p -= weights[k]
		if p <= 0.0:
			return k
	return 0


func _lay_rocks(weights: Array) -> void:
	for r in MoonGround.rocks():
		_file(r)
	# this moon hardly pulls: a few giants float over it, then smaller and
	# smaller ones into the gaps between them, most of them low
	var sizes := []
	for i in 5:
		sizes.append(_rng.randf_range(7.0, 11.5))
	for i in 15:
		sizes.append(_rng.randf_range(3.0, 6.2))
	for i in 38:
		sizes.append(_rng.randf_range(0.9, 2.7))
	for s: float in sizes:
		for tries in 40:
			var at := HOME + Vector3(_rng.randf_range(-78, 78), 0, -_rng.randf_range(6, 90))
			at.y = lerpf(MoonGround.height(at.x, at.z) + s * 2.1 + 2.2, ROOF, pow(_rng.randf(), 1.5))
			if at.distance_to(HOME) - s > REACH + 6.0 or not _is_free(at, s, lerpf(2.6, 5.5, clampf(s / 9.0, 0.0, 1.0))):
				continue
			_add_rock(_pick_kind(weights), at, s, true)
			break
	# far ones nobody reaches, over the hills: the belt goes on
	for i in 46:
		var a := _rng.randf_range(-1.9, 1.9)
		var d := _rng.randf_range(135.0, 300.0)
		var at := HOME + Vector3(sin(a) * d, _rng.randf_range(0.16, 0.62) * d, -cos(a) * d)
		_add_rock(_pick_kind(weights), at, _rng.randf_range(4.0, 15.0), false)


## Whether a boulder of this size fits: clear of the ship, of the way out of the
## hatch, and of the others.
func _is_free(at: Vector3, size: float, gap: float) -> bool:
	if KEEP.grow(size + 1.5).has_point(at):
		return false
	var way := Geometry3D.get_closest_point_to_segment(at, HOME, HOME + Vector3(0, 0.5, -30))
	if way.distance_to(at) < size * 1.1 + 5.0:
		return false
	var light := Geometry3D.get_closest_point_to_segment(at, HOME, HOME + SpaceView.SUN.normalized() * 95.0)
	if light.distance_to(at) < size * 1.1 + 3.0:                 # nothing keeps the sun from the hatch
		return false
	for r in rocks:
		if r["near"] and at.distance_to(r["at"]) < (size + float(r["size"])) * 1.08 + gap:
			return false
	return true


func _add_rock(kind: int, at: Vector3, size: float, near: bool) -> Dictionary:
	var turn := Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)
	var mi := MeshInstance3D.new()
	mi.name = "Rock"
	mi.mesh = GlbModels.meshes(KIT)["Boulder%d" % kind]
	mi.material_override = _skins[kind]
	mi.transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi, true)
	var r := {"node": mi, "at": at, "turn": turn, "size": size, "kind": kind, "near": near,
		"spin": _rng.randf_range(-0.05, 0.05) if near and size < 3.0 else 0.0, "axis": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), "ground": false}
	_file(r)
	return r


## Notes a rock, and in which blocks one has to feel for it.
func _file(r: Dictionary) -> void:
	rocks.append(r)
	if not r["near"]:
		return
	var wide := Vector3.ONE * (float(r["size"]) * 1.4 + CLOSE)
	var a := Vector3i(((r["at"] - wide) / CELL).floor())
	var b := Vector3i(((r["at"] + wide) / CELL).floor())
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				_cells.get_or_add(Vector3i(x, y, z), []).append(r)


## Small stuff between them: rubble that nobody minds. What is big enough to be
## looked at is a small boulder, the grit is not.
func _lay_rubble() -> void:
	var floating := rocks.filter(func(r: Dictionary) -> bool: return r["near"] and not r["ground"])
	for kind in 4:
		var grit := []
		for i in RUBBLE:
			var at := HOME + Vector3(_rng.randf_range(-74, 74), 0, -_rng.randf_range(5, 90))
			at.y = lerpf(MoonGround.height(at.x, at.z) + 1.0, ROOF, pow(_rng.randf(), 1.7))
			if i % 3 > 0 and not floating.is_empty():             # most of it keeps close to a boulder
				var r: Dictionary = floating[_rng.randi_range(0, floating.size() - 1)]
				at = r["at"] + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * (float(r["size"]) * 1.15 + absf(_rng.randfn(0.0, 2.2)))
			var s := lerpf(0.03, 0.34, pow(_rng.randf(), 3.0))
			var where := Transform3D(Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU).scaled(Vector3.ONE * s), at)
			var how := Color(_rng.randf(), _rng.randf_range(-0.5, 0.5), 0.0, _rng.randf_range(0.7, 1.0))
			if s > PEBBLE:
				_add_pebble(kind, where, how.g)
			else:
				grit.append([where, how])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = GlbModels.meshes(DIR + "rocks.glb")["Rock%d" % kind]
		mm.instance_count = grit.size()
		for i in grit.size():
			mm.set_instance_transform(i, grit[i][0])
			mm.set_instance_custom_data(i, grit[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Rubble%d" % kind
		mi.multimesh = mm
		mi.material_override = SpaceView._mat("space_rock", {"sun": SpaceView.SUN, "span": 0.0})
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = LAYER
		add_child(mi)


func _add_pebble(kind: int, where: Transform3D, spin: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Pebble"
	mi.mesh = GlbModels.meshes(KIT)["Boulder%d" % kind]
	mi.material_override = _skins[kind]
	mi.transform = where
	mi.layers = LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi, true)
	pebbles.append({"node": mi, "axis": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), "spin": spin * 0.6})


func _build_dust() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 700
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 26.0))
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), 0, 0))
	dust = SpaceView._mat("belt_dust", {"box": 26.0})
	var mi := MultiMeshInstance3D.new()
	mi.name = "Dust"
	mi.multimesh = mm
	mi.material_override = dust
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	mi.layers = LAYER
	add_child(mi)


# --- feeling the way ----------------------------------------------------------------------

## How far the surface of a boulder of this kind stands from its middle toward
## `dir` (its own axes, any length), for size 1.
static func radius(kind: int, dir: Vector3) -> float:
	if _radii.is_empty():
		var im := (load(DIR + "belt_shape.png") as Texture2D).get_image()
		if im.is_compressed():
			im.decompress()
		for k in KINDS:
			var a := PackedFloat32Array()
			a.resize(64 * 32)
			for y in 32:
				for x in 64:
					a[y * 64 + x] = lerpf(SHAPE.x, SHAPE.y, im.get_pixel(x, y + 32 * k).r)
			_radii.append(a)
	var d := dir.normalized()
	var u := (atan2(d.x, d.z) / TAU + 0.5) * 64.0 - 0.5
	var v := (0.5 - asin(clampf(d.y, -1.0, 1.0)) / PI) * 32.0 - 0.5
	var x0 := floori(u)
	var y0 := floori(v)
	var fx := u - x0
	var fy := v - y0
	var t: PackedFloat32Array = _radii[kind]
	var ya := clampi(y0, 0, 31) * 64
	var yb := clampi(y0 + 1, 0, 31) * 64
	var xa := posmod(x0, 64)
	var xb := posmod(x0 + 1, 64)
	return lerpf(lerpf(t[ya + xa], t[ya + xb], fx), lerpf(t[yb + xa], t[yb + xb], fx), fy)


## The nearest surface within `far` metres of a point: {d: distance (negative
## inside), n: the way out, rock: which boulder, missing on the ground}, or {}
## when there is none.
func near(p: Vector3, far := 3.0) -> Dictionary:
	var best := MoonGround.near(p, far)
	for r: Dictionary in (rocks if far > CLOSE else _cells.get(Vector3i((p / CELL).floor()), [])):
		if not r["near"]:
			continue
		var rel: Vector3 = p - r["at"]
		var size: float = r["size"]
		var l := rel.length()
		if l > size * 1.4 + far or l < 0.001:
			continue
		var dir := rel / l
		var here := radius(r["kind"], dir * (r["turn"] as Basis)) * size            # v * basis = its inverse, for a rotation
		var gap := l - here
		if gap * 0.35 > far or (not best.is_empty() and gap * 0.35 > float(best["d"])):
			continue                                                       # (straight down it can be three times as far as aslant)
		var n := _slope(r, dir, here)
		var d := gap * maxf(0.35, n.dot(dir))
		if absf(d) < 1.0:                                              # close by: the nearest point of the skin itself
			var f := _foot(r, rel, dir, here)
			d = rel.distance_to(f) * (1.0 if gap > 0.0 else -1.0)
			n = (rel - f).normalized() if d > 0.05 else _slope(r, f.normalized(), f.length())
		if d <= far and (best.is_empty() or d < float(best["d"])):
			best = {"d": d, "n": n, "rock": r}
	return best


## The point of a boulder's skin nearest to `rel`; all from its middle. `dir`
## and `here` are the skin straight below. A look round comes first: beside a
## dip the nearest point is on one of its walls.
static func _foot(r: Dictionary, rel: Vector3, dir: Vector3, here: float) -> Vector3:
	var turn: Basis = r["turn"]
	var size: float = r["size"]
	var best := dir * here
	var least := rel.distance_to(best)
	var a := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := dir.cross(a)
	var wide := clampf((least + 0.1) / here, 0.05, 0.5)
	for i in 14:
		var t := TAU * i / 7.0
		var way := (dir + (a * cos(t) + b * sin(t)) * wide * (0.45 if i < 7 else 0.85)).normalized()
		var q := way * radius(r["kind"], way * turn) * size
		if rel.distance_to(q) < least:
			least = rel.distance_to(q)
			best = q
	for i in 3:                                       # and then downhill
		var n := _slope(r, best.normalized(), best.length())
		var way := (best.normalized() + (rel - n * n.dot(rel - best)).normalized()).normalized()
		var q := way * radius(r["kind"], way * turn) * size
		if rel.distance_to(q) >= least:
			break
		least = rel.distance_to(q)
		best = q
	return best


## The way out of a boulder's skin above `dir` (from its middle), where it is
## `here` metres from the middle.
static func _slope(r: Dictionary, dir: Vector3, here: float) -> Vector3:
	var a := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var b := dir.cross(a)
	var e := 0.06
	var turn: Basis = r["turn"]
	var sa := (radius(r["kind"], (dir + a * e) * turn) - radius(r["kind"], (dir - a * e) * turn)) / (2.0 * e)
	var sb := (radius(r["kind"], (dir + b * e) * turn) - radius(r["kind"], (dir - b * e) * turn)) / (2.0 * e)
	return (dir - (a * sa + b * sb) * float(r["size"]) / here).normalized()


## How far one sees from `a` toward `b` before a boulder is in the way (0 .. 1).
func clear_way(a: Vector3, b: Vector3, keep := 0.25) -> float:
	var l := a.distance_to(b)
	var far := maxf(2.0, keep + 1.0)
	var t := 0.0
	while t < l:
		var hit := near(a.lerp(b, t / l), far)
		var d: float = hit.get("d", far)
		if d < keep:
			return maxf(0.0, t / l)
		t += maxf(0.12, (d - keep) * 0.8)
	return 1.0


# --- the stones -------------------------------------------------------------------------------

## Of five stones two lie in the moon's dust, one on a boulder that stands
## there, one on a boulder that floats, and one is adrift. They are half sunk
## into what grew round them. Heavier ones are farther out.
func _lay_stone(info: Dictionary, i: int) -> void:
	var share := (i + 0.5) / STONES
	var far := lerpf(14.0, 74.0, pow(share, 1.15))
	var r := lerpf(STONE_R.x, STONE_R.y, clampf((float(info["grams"]) - 60.0) / 110.0, 0.0, 1.0))
	var at := Vector3.INF
	var where: String = ["dust", "adrift", "rock", "dust", "boulder"][i % 5]
	for tries in 120:
		if where == "dust":
			var a := _rng.randf_range(-1.25, 1.25)
			var d := maxf(12.0, far + _rng.randf_range(-3.0, 3.0))
			at = Vector3(HOME.x + sin(a) * d, 0, HOME.z - cos(a) * d)
			at.y = MoonGround.height(at.x, at.z) + r * 0.34
			if MoonGround.normal(at.x, at.z).y < 0.84 or KEEP.has_point(Vector3(at.x, 0, at.z)) or at.distance_to(HOME) > REACH - 8.0 \
					or _crowded(at, 3.0) or MoonGround.is_by_a_thing(at) or near(at, 1.2).has("rock") or not has_room(at):
				at = Vector3.INF
				continue
		elif where != "adrift":
			var pick := rocks.filter(func(q: Dictionary) -> bool: return q["near"] and q["ground"] == (where == "boulder") and float(q["size"]) > 0.8 and absf((q["at"] as Vector3).distance_to(HOME) - far) < 8.0 + tries * 0.4)
			if pick.is_empty():
				continue
			var rock: Dictionary = pick[_rng.randi_range(0, pick.size() - 1)]
			var dir := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized()
			if dir.dot((HOME - (rock["at"] as Vector3)).normalized()) < -0.25:       # not on the far side
				dir = -dir
			if rock["ground"]:
				dir.y = absf(dir.y) + 0.25
				dir = dir.normalized()
			at = rock["at"] + dir * (radius(rock["kind"], dir * (rock["turn"] as Basis)) * float(rock["size"]) + r * 0.62)
			if KEEP.has_point(at) or at.distance_to(HOME) > REACH - 8.0 or at.y < MoonGround.height(at.x, at.z) + 0.8 or _crowded(at, 2.5) \
					or near(at, 1.0).get("rock", rock) != rock or not has_room(at):
				at = Vector3.INF
				continue
			rock["spin"] = 0.0
		else:
			at = HOME + Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.6 + 0.06, -absf(_rng.randfn()) - 0.25).normalized() * far
			if KEEP.grow(2.0).has_point(at) or _crowded(at, 3.0) or near(at, 2.0).get("d", 9.0) < 1.6 or not has_room(at):
				at = Vector3.INF
				continue
		break
	if at == Vector3.INF:
		at = HOME + Vector3(0, 0, -far)
		at.y = maxf(at.y, MoonGround.height(at.x, at.z) + 2.5)
	add_stone(info, at, r)


## Whether the drone fits in front of a stone that lies here (where it hovers
## to take one: DroneStation._reach_for).
func has_room(at: Vector3) -> bool:
	var out: Vector3 = near(at, 1.0).get("n", Vector3.UP)
	return float(near(at + out * DroneModel.MOUTH.length(), 1.0).get("d", 1.0)) > DroneModel.LENGTH * 0.92


func _crowded(at: Vector3, gap: float) -> bool:
	return stones.any(func(s: Dictionary) -> bool: return at.distance_to(s["at"]) < gap)


func add_stone(info: Dictionary, at: Vector3, r := 0.11) -> Dictionary:
	var node := HangarProps.whole_geode(info["shell"], r, _rng.randi_range(0, 359))
	add_child(node, true)
	node.position = at
	var glow := ShaderMaterial.new()
	glow.shader = Kept.shader("scan_glow")
	var memory: bool = info["memory"] != ""
	glow.set_shader_parameter("colour", Color("b79bf0") if memory else Color("ffb766"))
	for m in node.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).layers = LAYER
		(m as MeshInstance3D).material_overlay = glow
	var s := {"node": node, "info": info, "at": at, "r": r, "seen": 0.0, "known": false, "glow": glow, "taken": false, "adrift": near(at, 0.5).is_empty()}
	stones.append(s)
	return s


## Where the map has a stone: where it is once the scanner met it, before that
## a place somewhere near.
static func place(s: Dictionary) -> Vector3:
	var at: Vector3 = s["at"]
	if s["known"]:
		return at
	var a := TAU * fposmod(sin(at.x * 12.9898 + at.z * 78.233) * 43758.5453, 1.0)
	var d := GUESS * sqrt(fposmod(sin(at.x * 39.3461 + at.z * 11.135) * 24634.6345, 1.0))
	return at + Vector3(cos(a), 0.0, sin(a)) * d


func remove(s: Dictionary) -> void:
	stones.erase(s)


## Sends the scanner's ring out.
func start_scan(from: Vector3, reach: float, shown: float) -> void:
	scan = {"from": from, "reach": 0.0, "far": reach, "shown": shown}
	_ring("scan_from", from)


func _ring(what: String, value: Variant) -> void:
	for m in _skins + others:
		m.set_shader_parameter(what, value)


func is_scanning() -> bool:
	return not scan.is_empty()


## The nearest stone the claws could take from `p`: within `reach`, ahead.
func stone_near(p: Vector3, ahead: Vector3, reach: float) -> Dictionary:
	var best := {}
	var least := reach
	for s in stones:
		var rel: Vector3 = s["at"] - p
		var d := rel.length()
		if d < least and (d < 0.7 or rel.normalized().dot(ahead) > 0.35):
			best = s
			least = d
	return best


func step(delta: float, going := Vector3.ZERO) -> void:
	dust.set_shader_parameter("going", going)
	if not scan.is_empty():
		scan["reach"] = float(scan["reach"]) + WAVE * delta
		var reach: float = scan["reach"]
		var far: float = scan["far"]
		for s in stones:
			if s["seen"] <= 0.0 and not s.get("rung", false) and reach >= (s["at"] as Vector3).distance_to(scan["from"]) and (s["at"] as Vector3).distance_to(scan["from"]) <= far:
				s["seen"] = float(scan["shown"])
				s["rung"] = true
				s["known"] = true
				found.emit(s)
		_ring("scan_reach", reach)
		_ring("scan_power", clampf((far - reach) / 10.0 + 1.0, 0.0, 1.0))
		if reach > far + 14.0:
			scan = {}
			for s in stones:
				s.erase("rung")
			_ring("scan_power", 0.0)
	for s in stones:
		var seen: float = s["seen"]
		if seen > 0.0:
			seen = maxf(0.0, seen - delta)
			s["seen"] = seen
		var hum := 0.35 if s["info"]["memory"] != "" else 0.0
		(s["glow"] as ShaderMaterial).set_shader_parameter("power", maxf(hum, smoothstep(0.0, 0.7, seen)))
		if s["adrift"]:
			(s["node"] as Node3D).rotate(Vector3(0.3, 0.9, 0.1).normalized(), 0.12 * delta)
	for p in pebbles:
		(p["node"] as Node3D).rotate(p["axis"], float(p["spin"]) * delta)
	for r in rocks:
		if r["spin"] != 0.0:
			r["turn"] = Basis(r["axis"], float(r["spin"]) * delta) * (r["turn"] as Basis)
			(r["node"] as Node3D).basis = (r["turn"] as Basis).orthonormalized().scaled(Vector3.ONE * float(r["size"]))
