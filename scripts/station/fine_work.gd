class_name FineWork
extends Node3D
## What comes after the split: the crystal is still stuck in the rock of the
## lower half.
##   DIG    the rock round it is taken off with a scraper, a needle or the air
##          pen until it comes loose, then the tongs pull it out
##   LIFT   it travels from the rock into the left hand
##   CLEAN  a brush and some water take the dirt off it
##   SHOW   clean, it turns in the hand until the player puts it on the tray
## The mouse is the tool's tip. Hard rock slows the tip down, a tip that runs
## over bare crystal scratches it, a crystal that is pulled too early suffers
## (GeodeBench.hurt). The node sits at the bench's origin like GeodeBench and
## works in its space; "half" below means the space of the lower half shell.

signal changed

enum Stage { OFF, DIG, LIFT, CLEAN, SHOW }

const MODEL := "res://assets/models/tools/fine_tools.glb"
const DIGGERS := ["scraper", "needle", "airpen", "tongs"]        # the number keys while digging
const CLEANERS := ["toothbrush", "spray"]
const PARTS := {"scraper": ["Scraper"], "needle": ["Needle"], "airpen": ["AirPen"], "tongs": ["TongsL", "TongsR"],
	"toothbrush": ["Toothbrush"], "spray": ["SprayBottle", "SprayTrigger"]}
## Height of each tool's own axis while it lies on the table, the end of its
## handle (tools/blender/build_fine.py has the frames).
const AXIS := {"scraper": 0.0085, "needle": 0.0078, "airpen": 0.0112, "tongs": 0.0080, "toothbrush": 0.0150}
const END_X := {"scraper": 0.0417, "needle": 0.0495, "airpen": 0.0469, "tongs": 0.0572, "toothbrush": 0.0585}
const TIP_X := -0.125
const HINGE := Vector3(0.052, 0.008, 0.0)
const PADS := Vector3(-0.118, 0.008, 0.0)                # between the tongs' tips
const ARM := 0.170                                       # hinge to pads
const NOZZLE := Vector3(-0.033, 0.099, 0.0)
const TRIGGER := Vector3(-0.0165, 0.0925, 0.0)
## The stand and the bottle, from the middle of the turntable.
const STAND := Vector3(-0.190, 0.0, -0.098)
const STAND_YAW := 14.0
const STAND_TOP := 0.040
const HOLES := {"scraper": -0.060, "needle": -0.030, "airpen": 0.000, "tongs": 0.034, "toothbrush": 0.064}
const DEEP := 0.030                                      # a handle goes this far into its hole
const BOTTLE := Vector3(-0.300, 0.0, 0.006)
const BOTTLE_YAW := -38.0

## Where the hand holds each tool: pose, a point on its axis, the way the bar
## runs from thumb to little finger (BenchTools.GRIPS).
const GRIPS := {
	"scraper": ["pinch", Vector3(-0.052, 0.0085, 0.0), Vector3.LEFT],
	"needle": ["pinch", Vector3(-0.054, 0.0078, 0.0), Vector3.LEFT],
	"airpen": ["pinch", Vector3(-0.062, 0.0112, 0.0), Vector3.LEFT],
	"tongs": ["pinch", Vector3(-0.030, 0.0080, 0.0), Vector3.LEFT],
	"toothbrush": ["pinch", Vector3(-0.034, 0.0120, 0.0), Vector3.LEFT],
	"spray": ["can", Vector3(0.0, 0.0560, 0.0), Vector3.DOWN],
}
## The way the handle points while the tool works (bench space), how far it
## follows the stroke, and how the tool feels: how fast its tip gets through the
## rock, how badly it scratches bare crystal.
const OUT := {"scraper": Vector3(0.52, 0.72, 0.50), "needle": Vector3(0.40, 0.92, 0.40), "airpen": Vector3(0.46, 0.86, 0.46), "tongs": Vector3(0.42, 0.86, 0.40)}
const FOLLOW := 34.0                                     # degrees
const FEEL := {
	"scraper": {"speed": 1.0, "scratch": 1.0, "pitch": 1.0},
	"needle": {"speed": 1.15, "scratch": 0.55, "pitch": 1.30},
	"airpen": {"speed": 1.0, "scratch": 1.7, "pitch": 0.92},
}
const HOVER := 0.0075                                    # the tip waits this high over the rock
const GRACE := 0.0025                                    # metres of bare crystal a stroke may touch for free
const SCRATCH_MM := 3.2                                  # then every so many millimetres cost one point
const EASY := 0.85                                       # looser than this, the crystal comes out by itself
const TIGHT := 0.60                                      # tighter, the tongs slip off
const PULL := 0.20                                       # of the picture's height, to pull it out
const LIFT_TIME := 0.95
const LAY_TIME := 0.55                          # seconds from the hand back into the rock
const LIFT_UP := 0.075

## In the hand (camera space), as StoneHold shows a stone.
const AT := Vector3(-0.034, -0.002, -0.315)
const HAND_SIZE := 0.047
const NEAREST := 0.235
const FARTHEST := 0.42
const TURN := 0.0085                                     # radians per mouse pixel
const TURN_KEYS := 2.0                                   # radians per second
const BRUSH_REACH := 0.0165
const BRUSH_DRY := 1.60                                  # dirt per second under the bristles
const BRUSH_WET := 4.8
const WET_TIME := 9.0                                    # seconds until it has dried
const SPRAY_TIME := 0.78
const SPRAY_AT := 0.34

var gb: GeodeBench
var stage := Stage.OFF
var held := ""                                           # the tool in the right hand
var nodes := {}                                          # tool -> Node3D
var owned: Array[String] = ["scraper", "tongs", "toothbrush", "spray"]
var fill: RockFill                                       # the rock in the lower half ...
var lid_fill: RockFill                                   # ... and in the lid
var dirt: GemDirt
var stone: Node3D                                        # the crystal
var half: Node3D                                         # the lower half shell
var mineral: StringName = &""                             # the model it wears (Minerals.model_of)
var share := 0.0                                         # of the stage that is done, 0 .. 1

var _parts := {}                                         # tool -> its meshes' nodes
var _fly := {}                                           # tool -> {from, t}: on its way
var _mouse := Vector2.ZERO
var _down := false
var _turning := false                                    # the right button turns what is being worked on
var _spot := {}                                          # what the pointer is on (half)
var _tip := Vector3.ZERO                                 # where the tool's tip is (half)
var _biting := false
var _way := Vector3.RIGHT                                # of the stroke (bench)
var _peel_way := Vector3.RIGHT                           # when the shaving at the blade began
var _yaw := 0.0
var _bare := 0.0                                         # metres over bare crystal in this stroke
var _run := 0.0
var _shed_at := 0.0
var _shiver := 0.0
var _rest := Transform3D.IDENTITY                        # of the crystal in the rock
var _grip := {}                                          # where the tongs take it: {at, across, gap} (half)
var _gap := 0.010                                        # the tongs' arms now
var _clamped := false
var _pull := 0.0
var _creaks := 0
var _t := 0.0                                            # seconds in this stage
var _from := Transform3D.IDENTITY                        # of the crystal when it was lifted
var laid := false                               # the crystal is back in its rock: the tray was full and the player got up
var _laid := 0.0                                # 0 in the hand .. 1 in the rock
var _turn := Basis.IDENTITY                              # of the crystal in the hand (camera)
var _push := Vector2.ZERO
var _dist := -AT.z
var _on := {}                                            # what the brush is on: {point, normal} (world), model
var _rub_t := 0.0
var _spray := -1.0                                       # seconds into a squirt
var _wet_left := 0.0
var _glint := -1.0
var _tick := 0.0
var _clock := 0.0
var _light: OmniLight3D
var _said := {}
var _rng := RandomNumberGenerator.new()


func setup(bench: GeodeBench) -> void:
	gb = bench
	name = "FineWork"
	var foot := Vector3(gb.slot.x, gb.surface_y, gb.slot.z)
	var stand := Node3D.new()
	stand.name = "Stand"
	stand.add_child(GlbModels.mesh_instance(MODEL, "FineStand", "Model"))
	stand.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(STAND_YAW)), foot + STAND)
	add_child(stand)
	for id: String in PARTS:
		var n := Node3D.new()
		n.name = String(PARTS[id][0]).trim_suffix("L").trim_suffix("Bottle")
		_parts[id] = []
		for mesh: String in PARTS[id]:
			var at := {"TongsL": HINGE, "TongsR": HINGE, "SprayTrigger": TRIGGER}.get(mesh, Vector3.ZERO) as Vector3
			var pivot := Node3D.new()
			pivot.name = mesh
			pivot.position = at
			var mi := GlbModels.mesh_instance(MODEL, mesh, "Model")
			mi.position -= at
			pivot.add_child(mi)
			n.add_child(pivot)
			_parts[id].append(pivot)
		add_child(n)
		nodes[id] = n
		n.transform = home(id)
	set_owned(owned)
	_set_gap(0.010)
	fill = RockFill.new()
	lid_fill = RockFill.new()
	lid_fill.name = "LidFill"
	for f: RockFill in [fill, lid_fill]:
		f.visible = false
		add_child(f)
	dirt = GemDirt.new()
	_light = OmniLight3D.new()
	_light.name = "Glint"
	_light.light_color = Color("fff1dc")
	_light.omni_range = 0.9
	_light.light_energy = 0.0
	_light.visible = false
	add_child(_light)


func set_owned(list: Array) -> void:
	for id: String in ["needle", "airpen"]:
		owned.erase(id)
		if id in list:
			owned.append(id)
	for id: String in nodes:
		(nodes[id] as Node3D).visible = id in owned


## Where a tool waits: standing in its hole, tip up; the bottle on the mat.
func home(id: String) -> Transform3D:
	var foot := Vector3(gb.slot.x, gb.surface_y, gb.slot.z)
	if id == "spray":
		return Transform3D(Basis(Vector3.UP, deg_to_rad(BOTTLE_YAW)), foot + BOTTLE)
	var stand := Transform3D(Basis(Vector3.UP, deg_to_rad(STAND_YAW)), foot + STAND)
	var x: float = HOLES[id]
	var lean := Basis(Vector3.RIGHT, deg_to_rad(-3.0 + 40.0 * absf(x))) * Basis(Vector3.BACK, deg_to_rad(-55.0 * x))
	var b := lean * Basis(Vector3.DOWN, Vector3.BACK, Vector3.LEFT)
	var hole := Vector3(x, STAND_TOP - DEEP, 0)
	return stand * Transform3D(b, hole - b * Vector3(END_X[id], AXIS[id], 0))


func is_open() -> bool:
	return stage != Stage.OFF


## Whether the player may stand up now: with a crystal in the hand first the
## crystal has to go somewhere.
func holds_stone() -> bool:
	return stage in [Stage.LIFT, Stage.CLEAN, Stage.SHOW]


# --- from stage to stage ------------------------------------------------------------------------

## The geode has come apart: `p_half` stands on the turntable, `p_stone` sits in it.
func open(p_half: Node3D, p_stone: Node3D, id: StringName) -> void:
	half = p_half
	stone = p_stone
	mineral = id
	_rest = stone.transform
	_said.clear()
	_down = false
	_turning = false
	_biting = false
	_clamped = false
	_pull = 0.0
	_yaw = 0.0
	_shiver = 0.0
	share = 0.0
	_tip = Vector3(0.030, 0.012, 0.030)
	_grip = {} if gb.instant else _find_grip()
	_enter(Stage.DIG)
	take("scraper")


## The crystal broke in the rock or in the hand: `model` is what is left of it.
func broke(model: StringName) -> void:
	mineral = model
	if stage == Stage.DIG:
		_let_go_of_crystal()
		if fill.visible:
			fill.reshape(_model_place(_rest) * GemDirt.tris(model))
		_grip = _find_grip()
	dirt.become(model)


func _enter(s: Stage) -> void:
	stage = s
	_t = 0.0
	changed.emit()


## Everything is put away; the rock leaves the halves before they are thrown out.
func close() -> void:
	if stage == Stage.OFF:
		return
	_enter(Stage.OFF)
	take("")
	_down = false
	_spray = -1.0                       # it may still have been spraying: no tool can be taken meanwhile
	_wet_left = 0.0
	(_parts["spray"][1] as Node3D).rotation.z = 0.0
	stone = null
	half = null
	laid = false
	_laid = 0.0
	_light.visible = false
	_light.light_energy = 0.0
	for f: RockFill in [fill, lid_fill]:
		if f.get_parent() != self:
			f.get_parent().remove_child(f)
			add_child(f)
		f.visible = false


## The player gets up in the middle of it, or sits down again.
func pause(on: bool) -> void:
	_down = false
	_turning = false
	_let_go_of_crystal()
	if stage == Stage.DIG:
		take("" if on else "scraper")
	elif not on and laid:
		laid = false
		if stage == Stage.CLEAN:
			take("toothbrush")


## No room on the tray: the crystal goes back where it sat in the rock, so the
## player can get up and make some.
func lay_back() -> void:
	laid = true
	_push = Vector2.ZERO
	_spray = -1.0
	(_parts["spray"][1] as Node3D).rotation.z = 0.0
	take("")
	if gb.instant:
		_laid = 1.0
		stone.transform = _from


## The right hand takes `id` ("" puts away what it has).
func take(id: String) -> bool:
	if id == held or id != "" and not id in owned:
		return false
	if held != "":
		_fly[held] = {"from": (nodes[held] as Node3D).transform, "t": 0.0}
		_end_stroke()
	held = id
	_down = false
	_clamped = false
	if id != "":
		_fly[id] = {"from": (nodes[id] as Node3D).transform, "t": 0.0}
		if gb.instant:
			(nodes[id] as Node3D).transform = _want(id)
			_fly.erase(id)
	changed.emit()
	return true


func is_flying(id: String) -> bool:
	return _fly.has(id)


## The tools of this stage, in number-key order.
func choice() -> Array[String]:
	var out: Array[String] = []
	out.assign((DIGGERS if stage == Stage.DIG else CLEANERS if stage == Stage.CLEAN else []).filter(func(id: String) -> bool: return id in owned))
	return out


## 0 .. 1: how loose the crystal sits.
func freedom() -> float:
	return fill.freedom() if stage == Stage.DIG and fill.visible else (1.0 if stage > Stage.DIG else 0.0)


## 0 .. 1: how much of the dirt is gone.
func clean() -> float:
	if stage == Stage.SHOW:
		return 1.0
	return 1.0 - dirt.left() if stage == Stage.CLEAN else 0.0


## The next step done well, at once (tests, fast-forward).
func skip() -> void:
	match stage:
		Stage.DIG:
			_take_out()
			_arrive()
		Stage.LIFT:
			_arrive()
		Stage.CLEAN:
			_finish_clean()


# --- every frame ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if gb != null:
		step(minf(delta, 0.05))


func step(delta: float) -> void:
	_clock += delta
	_t += delta
	var live := gb.input_enabled
	match stage:
		Stage.DIG:
			_step_dig(delta if live else 0.0)
		Stage.LIFT:
			_step_lift(delta)
		Stage.CLEAN:
			_step_clean(delta)
		Stage.SHOW:
			_step_show(delta)
	_move_tools(delta)
	if stage == Stage.DIG and fill.visible:
		fill.flush()
	if stage >= Stage.LIFT:
		dirt.flush()


## Every tool goes where it belongs: into the hand's place or home.
func _move_tools(delta: float) -> void:
	for id: String in nodes:
		var n: Node3D = nodes[id]
		var to := _want(id) if id == held else home(id)
		if _fly.has(id):
			var f: Dictionary = _fly[id]
			f["t"] = float(f["t"]) + delta / 0.30
			var k := smoothstep(0.0, 1.0, clampf(f["t"], 0.0, 1.0))
			var a: Transform3D = f["from"]
			n.transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)),
				a.origin.lerp(to.origin, k) + Vector3(0, 0.055, 0.035) * sin(PI * k))
			if f["t"] >= 1.0:
				_fly.erase(id)
		elif id == held:
			var k := 1.0 - exp(-delta * (60.0 if _biting else 20.0))
			n.transform = Transform3D(Basis(n.transform.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), minf(k, 0.35))), n.transform.origin.lerp(to.origin, k))
		elif n.transform != to:
			n.transform = to
	if held == "tongs" or _fly.has("tongs"):
		var want: float = 0.010
		if held == "tongs" and not _grip.is_empty():
			want = float(_grip["gap"]) if _clamped else float(_grip["gap"]) + 0.0075
		_set_gap(move_toward(_gap, want, delta * 0.12))


func _set_gap(g: float) -> void:
	_gap = g
	var a := asin(clampf((g - 0.0035) / ARM, -0.02, 0.3))
	(_parts["tongs"][0] as Node3D).rotation.y = a
	(_parts["tongs"][1] as Node3D).rotation.y = -a


## The pointer's ray in bench space: [from, direction], [] without a camera.
func _ray() -> Array:
	var cam := gb.get_viewport().get_camera_3d() if gb.is_inside_tree() else null
	if cam == null:
		return []
	var inv := gb.global_transform.affine_inverse()
	return [inv * cam.project_ray_origin(_mouse), (inv.basis * cam.project_ray_normal(_mouse)).normalized()]


## Half space -> bench space.
func half_place() -> Transform3D:
	return gb.active.transform * half.transform


# --- digging --------------------------------------------------------------------------------------------

func _step_dig(delta: float) -> void:
	if not fill.visible:
		return
	var place := half_place()
	var inv := place.affine_inverse()
	var ray := _ray()
	_spot = fill.hit(inv * (ray[0] as Vector3), (inv.basis * (ray[1] as Vector3)).normalized()) if not ray.is_empty() else {}
	_shiver = maxf(0.0, _shiver - delta * 2.4)
	if held == "tongs":
		_step_tongs(delta)
	elif held != "" and delta > 0.0 and not _fly.has(held):
		_step_tip(delta, place)
	_sit_in_rock()
	share = freedom()
	if stage == Stage.DIG and share >= EASY:             # not before: earlier the tongs creak and hurt it
		_tell("loose", "Kristal oynuyor. Kıskacı al, kristali tut ve yukarı çek.")


## The crystal where it stands, trembling when something works beside it.
func _sit_in_rock() -> void:
	if stone == null:
		return
	var amp := deg_to_rad(1.5) * _shiver * smoothstep(0.45, 1.0, share)
	var sway := Basis(Vector3.RIGHT, amp * sin(_clock * 47.0)) * Basis(Vector3.BACK, amp * sin(_clock * 39.0 + 1.0))
	var up := 0.0
	if _clamped:
		var free := freedom()
		up = 0.030 * pow(clampf(_pull, 0.0, 1.0), 1.4) if free >= EASY else 0.0035 * clampf(_pull, 0.0, 1.0)
		if free < EASY:
			sway = Basis(Vector3.RIGHT, 0.020 * _pull * sin(_clock * 61.0)) * Basis(Vector3.BACK, 0.016 * _pull * sin(_clock * 53.0))
	stone.transform = Transform3D(sway * _rest.basis, sway * _rest.origin + Vector3(0, up, 0))


func _step_tip(delta: float, place: Transform3D) -> void:
	if not _down or _spot.is_empty() and not _biting:
		_end_stroke()
		if not _spot.is_empty():
			var over: Vector3 = _spot["point"]
			_tip = _tip.lerp(Vector3(over.x, maxf(over.y, fill.skin_at(over.x, over.z)), over.z), 1.0 - exp(-delta * 22.0))
		if held == "airpen" and _down:
			gb.sounds.loop("airpen", 1.12, 0.35)
		return
	var goal: Vector3 = _spot["point"] if not _spot.is_empty() else _tip
	if not _biting:
		_tip = _tip.move_toward(goal, delta * 0.55)
		if Vector2(goal.x - _tip.x, goal.z - _tip.z).length() < 0.0022:
			_biting = true
			_bare = 0.0
			_run = 0.0
			_shed_at = 0.0
			fill.begin_stroke(_tip)
		return
	var feel: Dictionary = FEEL[held]
	var go := Vector3(goal.x - _tip.x, 0, goal.z - _tip.z).limit_length(float(fill.kind["speed"]) * float(feel["speed"]) * delta)
	if held == "airpen":
		gb.sounds.loop("airpen", 0.98 + 0.03 * sin(_clock * 23.0), 0.9)
		if go.length() < 0.0004:                 # it hammers on the spot
			go = Vector3(cos(_clock * 9.0), 0, sin(_clock * 9.0)) * 0.0005
	if go.length() < 0.00012:
		return
	_cut(Vector3(_tip.x, 0, _tip.z), Vector3(_tip.x + go.x, 0, _tip.z + go.z), delta, place)
	_tip = Vector3(_tip.x + go.x, fill.skin_at(_tip.x + go.x, _tip.z + go.z), _tip.z + go.z)


## The tool's edge goes from `a` to `b` (half space).
func _cut(a: Vector3, b: Vector3, delta: float, place: Transform3D) -> void:
	var feel: Dictionary = FEEL[held]
	var r := fill.dig(a, b, held)
	var moved := a.distance_to(b)
	var way := (place.basis * (b - a)).normalized()
	_way = way if _way.dot(way) < -0.2 else _way.slerp(way, 0.25).normalized()
	_run += moved
	var loud := clampf(moved / maxf(delta, 0.001) / 0.16, 0.15, 1.0)
	var bare: float = r["bare"]
	var at := place * Vector3(b.x, fill.skin_at(b.x, b.z), b.z)
	var up := (place.basis * fill.normal_at(b.x, b.z)).normalized()
	if bare > moved * 0.5:
		_end_shaving()
		_scratched(b, bare * float(feel["scratch"]), at, up)
		gb.sounds.loop("squeak", 0.9 + 0.25 * loud, loud)
		return
	if held != "airpen":
		gb.sounds.loop(fill.kind["way"], float(feel["pitch"]) * (0.88 + 0.22 * loud), loud * (1.0 if held == "scraper" else 0.6))
	if float(r["cut"]) <= 0.0:
		_end_shaving()
		return
	if share > 0.4:
		_shiver = minf(1.0, _shiver + moved * 40.0)
	_shed(r, at, up, moved)


## What comes off in front of the edge, as this rock gives way.
func _shed(r: Dictionary, at: Vector3, up: Vector3, moved: float) -> void:
	var depth: float = r["depth"]
	var half_wide: float = RockFill.TOOLS[held]["half"]
	var cols: Array = fill.kind["crumb"]
	_shed_at += moved
	match fill.kind["way"]:
		"peel":
			if held == "scraper" and depth > 0.0004:
				if gb.peels.growing() > 0.0 and (_peel_way.dot(_way) < 0.55 or gb.peels.ripe()):
					_end_shaving()
				if gb.peels.growing() <= 0.0:
					_peel_way = _way
				gb.peels.feed(at + up * 0.0004, _way, up, half_wide * 2.0 * clampf(float(r["cut"]) / maxf(moved * 1e6 * half_wide * 2.0 * depth, 0.001), 0.35, 1.0),
					clampf(depth * 0.45, 0.0005, 0.0013), moved * 0.62)
			if _shed_at > 0.008:
				_shed_at = 0.0
				gb.crumbs.chips(at, _way, 2, 0.0006, 0.0017, cols, 0.8, 0.30, 2.2)
		"grain":
			if _shed_at > 0.0022:
				_shed_at = 0.0
				gb.crumbs.chips(at, _way, 3, 0.0004, 0.0010, cols, 0.9, 0.34, 2.4)
				if _rng.randf() < 0.35:
					gb.crumbs.puff(at, up * 0.012 + _way * 0.010, 1, (cols[2] as Color), 0.0032, 0.5)
		"sheet":
			if _shed_at > 0.0065 and depth > 0.0006:
				_shed_at = 0.0
				gb.crumbs.chips(at, _way, 1 + _rng.randi() % 2, 0.0030, 0.0062, cols, 0.20, 0.42, 3.0)
				gb.crumbs.chips(at, _way, 2, 0.0006, 0.0014, cols, 0.7, 0.36, 1.8)
				gb.sounds.once("snap", _rng.randf_range(0.8, 1.1), -13.0)
		_:
			if _shed_at > 0.0034:
				_shed_at = 0.0
				gb.crumbs.chips(at, _way, 2, 0.0004, 0.0012, cols, 0.9, 0.36, 2.0)
				gb.crumbs.puff(at, up * 0.014 + _way * 0.012, 2, (cols[1] as Color), 0.0030, 0.6)


func _end_shaving() -> void:
	if gb.peels.growing() > 0.0 and gb.peels.snap(_way * 0.26):
		gb.sounds.once("snap", _rng.randf_range(0.9, 1.2), -16.0)


func _end_stroke() -> void:
	if _biting:
		_biting = false
		_end_shaving()


## The tip ran `length` metres over bare crystal at `p` (half space).
func _scratched(p: Vector3, length: float, at: Vector3, up: Vector3) -> void:
	_bare += length
	if _bare < GRACE:
		return
	gb.hurt(length * 1000.0 / SCRATCH_MM, true)
	var model := _model_place(stone.transform).affine_inverse()
	dirt.scratch(model * Vector3(p.x, fill.skin_at(p.x, p.z), p.z), 0.0042)
	dirt.flush()
	_tick -= length
	if _tick <= 0.0:
		_tick = 0.004
		gb.crumbs.mote(at, at + up * 0.012 + _way * 0.010, Color(0.96, 0.95, 0.92, 0.7), 0.0011, 0.5, 0.3)
	_tell("scratch", "Alet kristale sürtüyor, çiziliyor. Ucu taşta tut.")


## The crystal's mesh space in the space its node lives in.
func _model_place(at: Transform3D) -> Transform3D:
	return at * (stone.get_node("Stone") as Node3D).transform


# --- the tongs ------------------------------------------------------------------------------------------------

## Where the crystal is narrow enough near its top for the tongs: its middle
## there, the way across, half its width (half space).
func _find_grip() -> Dictionary:
	var pts := _model_place(_rest) * GemDirt.tris(mineral)
	var hi := -INF
	for p in pts:
		hi = maxf(hi, p.y)
	var near := PackedVector3Array()
	var c := Vector3.ZERO
	for p in pts:
		if p.y > hi - 0.0150 and p.y < hi - 0.0025:
			near.append(p)
	for p in pts:
		if p.y > hi - 0.0030:
			c = p
			break
	if near.is_empty():
		return {"at": Vector3(c.x, hi - 0.006, c.z), "across": Vector3.RIGHT, "gap": 0.006}
	var best := {}
	for k in 12:
		var u := Vector3(cos(PI * k / 12.0), 0, sin(PI * k / 12.0))
		var w := Vector3(-u.z, 0, u.x)
		var lo := 0.0
		var up := 0.0
		for p in near:
			if absf((p - c).dot(w)) < 0.0045:
				var d := (p - c).dot(u)
				if d < up + 0.006 and d > lo - 0.006:       # what hangs together, not the next point
					lo = minf(lo, d)
					up = maxf(up, d)
		var gap := maxf((up - lo) * 0.5, 0.0040)
		if best.is_empty() or gap < best["gap"]:
			best = {"at": Vector3(c.x, hi - 0.0085, c.z) + u * (up + lo) * 0.5, "across": u, "gap": gap}
	return best


## Whether the pointer is close enough to the crystal for the tongs to take it.
func over_crystal() -> bool:
	if _spot.is_empty() or _grip.is_empty():
		return false
	var p: Vector3 = _spot["point"]
	return _spot["crystal"] or Vector2(p.x - _grip["at"].x, p.z - _grip["at"].z).length() < 0.020


func is_pulling() -> bool:
	return _clamped


func pull_share() -> float:
	return _pull


func _step_tongs(delta: float) -> void:
	if not _spot.is_empty():
		var p: Vector3 = _spot["point"]
		_tip = _tip.lerp(p, 1.0 - exp(-delta * 20.0))
	if not _clamped:
		return
	var free := freedom()
	if free < TIGHT:
		if _pull >= 0.45:
			_slip()
		return
	if free < EASY:
		for at: float in [0.30, 0.55, 0.80]:
			if _pull >= at and _creaks < [0.30, 0.55, 0.80].find(at) + 1:
				_creaks += 1
				gb.sounds.once("creak", _rng.randf_range(0.9, 1.1), -8.0)
				gb.hurt((EASY - free) * 30.0)
				_tell("creak", "Gıcırdıyor, hâlâ sıkı. Bıraksan ve biraz daha kazısan iyi olur.")
	if _pull >= 1.0:
		_take_out()


func _grab() -> void:
	if not over_crystal() or gb.is_busy():
		return
	_clamped = true
	_pull = 0.0
	_creaks = 0
	gb.sounds.once("grip", 1.0, -8.0)


## The tongs come off a crystal that is still held by its rock.
func _slip() -> void:
	_clamped = false
	_down = false
	_pull = 0.0
	gb.sounds.once("skip", 1.25, -10.0)
	gb.hurt(3.0)
	_shiver = 1.0
	gb.said.emit("Kıskaç kaydı. Kristal taşa hâlâ sıkı tutunuyor, etrafını kaz.")


func _let_go_of_crystal() -> void:
	if _clamped:
		_clamped = false
		_pull = 0.0


## It is out of the rock.
func _take_out() -> void:
	_from = gb._local(stone)
	_end_stroke()
	if fill.visible:
		fill.imprint()
	stone.get_parent().remove_child(stone)
	add_child(stone)
	stone.transform = _from
	_clamped = false
	_down = false
	_spray = -1.0
	_wet_left = 0.0
	_glint = -1.0
	_dist = -AT.z
	_push = Vector2.ZERO
	_turn = Basis.from_euler(Vector3(0.42, -0.35, 0.0))
	gb.sounds.once("come", 1.0, -5.0)
	if not gb.instant:
		gb.crumbs.chips(_from.origin + Vector3(0, 0.012, 0), Vector3.BACK, 9, 0.0008, 0.0024, fill.kind.get("crumb", [Color("8a6f60")]), 0.8, 0.30, 2.5)
	_enter(Stage.LIFT)
	gb._crystal_out()


# --- into the hand -----------------------------------------------------------------------------------------------

## The player's eyes in bench space.
func _eyes() -> Transform3D:
	var cam := gb.get_viewport().get_camera_3d() if gb.is_inside_tree() else null
	return gb.global_transform.affine_inverse() * cam.global_transform.orthonormalized() if cam != null else Transform3D(Basis(), Vector3(0, 1.4, 0.7))


## In the hand the middle of the crystal stays where it is while it turns.
func held_place() -> Transform3D:
	var cam := _eyes()
	var size := HAND_SIZE / _size()
	var b := (cam.basis * _turn).scaled(Vector3.ONE * size)
	return Transform3D(b, cam * Vector3(AT.x, AT.y, -_dist) - b * (StoneHold.middle(mineral) * _size()))


## Radius the specimen was made with.
func _size() -> float:
	return (stone.get_node("Stone") as Node3D).scale.x * GeodeModels.MINERAL_R0


func _step_lift(delta: float) -> void:
	var t := _t / LIFT_TIME
	var up := _from.translated(Vector3(0, LIFT_UP * smoothstep(0.0, 0.42, t), 0))
	var k := smoothstep(0.30, 1.0, t)
	stone.transform = up if k <= 0.0 else StoneHold._way(up, held_place(), k)
	if held == "tongs" and t > 0.42:
		take("")
	if t >= 1.0:
		_arrive()
	_shine_on(delta)


func _arrive() -> void:
	_enter(Stage.CLEAN)
	share = 0.0
	stone.transform = held_place()
	take("toothbrush")


## A soft light beside the stone in the hand.
func _shine_on(delta: float) -> void:
	_light.light_energy = move_toward(_light.light_energy, 0.0 if laid else 0.85, delta * 3.0)
	_light.visible = _light.light_energy > 0.0
	_light.position = _eyes() * Vector3(0.22, 0.26, -0.12)


func _spin(by: Vector2) -> void:
	_turn = (Basis(Vector3.UP, by.x) * Basis(Vector3.RIGHT, by.y) * _turn).orthonormalized()


func _turn_in_hand(delta: float) -> void:
	var keys := _keys()
	if keys != 0.0:
		_push = Vector2(keys * TURN_KEYS, 0)
	if not _turning and _push.length() > 0.001:
		_spin(_push * delta)
		_push *= exp(-delta * 5.0)
	_laid = move_toward(_laid, 1.0 if laid else 0.0, delta / LAY_TIME)
	stone.transform = held_place() if _laid <= 0.0 else StoneHold._way(held_place(), _from, smoothstep(0.0, 1.0, _laid)) if _laid < 1.0 else _from
	_shine_on(delta)


func _keys() -> float:
	return Input.get_axis("move_left", "move_right") if gb.input_enabled else 0.0


func _step_clean(delta: float) -> void:
	_turn_in_hand(delta)
	_step_spray(delta)
	if _wet_left > 0.0:
		_wet_left = maxf(0.0, _wet_left - delta)
		dirt.set_wet(clampf(_wet_left / (WET_TIME * 0.7), 0.0, 1.0))
	_on = _under_pointer()
	if _down and held == "toothbrush" and not _fly.has("toothbrush") and not _on.is_empty():
		_rub_t += delta
		_brush(delta)
	share = clean()
	if dirt.left() < GemDirt.DONE:
		_finish_clean()


## The place on the crystal under the pointer: {point, normal} on the bench,
## `model` in its mesh's own space.
func _under_pointer() -> Dictionary:
	var ray := _ray()
	if ray.is_empty():
		return {}
	var m := _model_place(stone.transform)
	var inv := m.affine_inverse()
	var hit := MeshKit.ray_tree(GemDirt.tree(mineral), inv * (ray[0] as Vector3), (inv.basis * (ray[1] as Vector3)).normalized())
	if hit.is_empty():
		return {}
	return {"point": m * (hit["point"] as Vector3), "normal": (m.basis * (hit["normal"] as Vector3)).normalized(), "model": hit["point"]}


func _brush(delta: float) -> void:
	var wet := dirt.wet > 0.12
	dirt.rub(_on["model"], BRUSH_REACH / _model_place(stone.transform).basis.get_scale().x, (BRUSH_WET if wet else BRUSH_DRY) * delta / float(Minerals.info(gb.mineral)["dirt"]))
	gb.sounds.loop("wet" if wet else "teeth", 0.94 + 0.10 * sin(_rub_t * 17.0), 0.9)
	_tick -= delta
	if _tick > 0.0 or dirt.left() < 0.02:
		return
	_tick = 0.055
	var p: Vector3 = _on["point"]
	var n: Vector3 = _on["normal"]
	var cols: Array = fill.kind.get("crumb", [Color("8a6f60"), Color("a58b78")])
	if wet:
		var drop: Color = (cols[0] as Color).lerp(Color("9fb6bf"), 0.45)
		gb.crumbs.mote(p, p + n * 0.010 + Vector3(_rng.randf_range(-0.012, 0.012), -0.055, 0), Color(drop, 0.85), 0.0016, 0.15, 0.38)
	elif _rng.randf() < 0.6:
		gb.crumbs.chip(p, n * 0.10 + Vector3(_rng.randf_range(-0.12, 0.12), 0.10, 0.0), _rng.randf_range(0.0005, 0.0012), cols[_rng.randi() % cols.size()], 0.8, 0.8)
		if _rng.randf() < 0.4:
			gb.crumbs.puff(p, n * 0.016, 1, (cols[cols.size() - 1] as Color), 0.0030, 0.5)


## One squirt of water.
func spray() -> void:
	if stage != Stage.CLEAN or _spray >= 0.0:
		return
	_spray = 0.0
	take("spray")


func _step_spray(delta: float) -> void:
	if _spray < 0.0:
		return
	var before := _spray
	_spray += delta
	if before < SPRAY_AT and _spray >= SPRAY_AT:
		_wet_left = WET_TIME
		dirt.set_wet(1.0)
		gb.sounds.once("spray", 1.0, -9.0)
		_mist()
		changed.emit()
	(_parts["spray"][1] as Node3D).rotation.z = 0.34 * sin(PI * clampf((_spray - SPRAY_AT + 0.10) / 0.24, 0.0, 1.0))
	if _spray >= SPRAY_TIME:
		_spray = -1.0
		take("toothbrush")


func _mist() -> void:
	if gb.instant:
		return
	var from := (nodes["spray"] as Node3D).transform * NOZZLE
	var c := stone.transform * (StoneHold.middle(mineral) * _size())
	var aim := c - from
	for i in 34:
		var off := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.030
		var fine_mist := i % 3 == 0
		gb.crumbs.mote(from, from + aim * _rng.randf_range(0.7, 1.0) + off, Color(0.70, 0.80, 0.86, 0.13 if fine_mist else 0.50),
			_rng.randf_range(0.007, 0.013) if fine_mist else _rng.randf_range(0.0004, 0.0010), 0.10, _rng.randf_range(0.16, 0.40), 1.0 if fine_mist else 0.0)


func _finish_clean() -> void:
	dirt.fade(0.0)
	dirt.set_wet(0.0)
	dirt.flush()
	_down = false
	_spray = -1.0
	_glint = 0.0
	share = 1.0
	take("")
	_enter(Stage.SHOW)
	gb._crystal_clean()


func _step_show(delta: float) -> void:
	if not laid and not _turning and _keys() == 0.0:
		_push.x = maxf(_push.x, 0.42)
	_turn_in_hand(delta)
	if _glint >= 0.0:
		_glint += delta / 1.1
		dirt.material.set_shader_parameter("glint", _glint if _glint < 1.0 else -1.0)
		if _glint >= 1.0:
			_glint = -1.0


# --- where the tool is (bench space) ----------------------------------------------------------------------------------

func _want(id: String) -> Transform3D:
	match id:
		"spray":
			return _bottle_place()
		"toothbrush":
			return _brush_place()
		"tongs":
			return _tongs_place()
	var at := Vector3(gb.slot.x + 0.07, gb.surface_y + 0.13, gb.slot.z + 0.05)
	if stage == Stage.DIG and half != null:
		at = half_place() * _tip
		if not _biting:
			at.y += HOVER
	if _biting:
		# the handle trails the stroke a little
		var o: Vector3 = OUT[id]
		var back := Vector2(-_way.x, -_way.z)
		var turn := clampf(rad_to_deg(wrapf(Vector2(o.x, o.z).angle_to(back), -PI, PI)), -FOLLOW, FOLLOW)
		_yaw = lerpf(_yaw, turn, 0.10)
		if id == "airpen":
			at += Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.00045
	else:
		_yaw = lerpf(_yaw, 0.0, 0.05)
	return _aimed(at, (OUT[id] as Vector3).normalized().rotated(Vector3.UP, -deg_to_rad(_yaw)), Vector3(TIP_X, AXIS[id], 0))


## The tool's point `tip` at `at`, its handle along `out`, its edge level.
static func _aimed(at: Vector3, out: Vector3, tip: Vector3) -> Transform3D:
	var x := out.normalized()
	var y := (Vector3.UP - x * x.y).normalized()
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, at - b * tip)


func _tongs_place() -> Transform3D:
	var x := (OUT["tongs"] as Vector3).normalized()
	if stage != Stage.DIG or half == null or _grip.is_empty():
		var at0 := Vector3(gb.slot.x, gb.surface_y + 0.15, gb.slot.z)
		if stage == Stage.LIFT and not _grip.is_empty():
			at0 = stone.transform * (_rest.affine_inverse() * (_grip["at"] as Vector3))
		return _across(at0, x, _last_across)
	var place := half_place()
	var at := place * _tip + Vector3(0, 0.020, 0)
	var across := (place.basis * (_grip["across"] as Vector3)).normalized()
	if _clamped or over_crystal():
		at = place * (stone.transform * (_rest.affine_inverse() * (_grip["at"] as Vector3)))
		if not _clamped:
			at.y += 0.010
	_last_across = across
	return _across(at, x, across)


var _last_across := Vector3.BACK


## The tongs' pads at `at`, opening along `across`.
static func _across(at: Vector3, x: Vector3, across: Vector3) -> Transform3D:
	var z := across - x * across.dot(x)
	z = z.normalized() if z.length() > 0.05 else x.cross(Vector3.UP).normalized()
	var y := z.cross(x)
	if y.y < 0.0:
		z = -z
		y = -y
	var b := Basis(x, y, z)
	return Transform3D(b, at - b * PADS)


func _brush_place() -> Transform3D:
	var cam := _eyes()
	var out := cam.basis * Vector3(0.84, -0.30, 0.34)
	if stage != Stage.CLEAN or _on.is_empty():
		# it waits beside the stone
		var at := cam * Vector3(AT.x + 0.075, AT.y - 0.020, -_dist + 0.035)
		var y0 := (cam.basis * Vector3(0.55, 0.45, 0.70)).normalized()
		return _bristles(at, y0, out)
	var n: Vector3 = _on["normal"]
	n = n.slerp(cam.basis.z, 0.35).normalized()              # leaning toward the player, so the hand has room
	var p: Vector3 = _on["point"]
	if _down and held == "toothbrush":
		p += (out - n * out.dot(n)).normalized() * 0.0036 * sin(_rub_t * 38.0)
	else:
		p += n * 0.010
	return _bristles(p, n, out)


## The bristles' ends at `at`, pointing against `up`, the handle along `out`.
static func _bristles(at: Vector3, up: Vector3, out: Vector3) -> Transform3D:
	var x := (out - up * out.dot(up)).normalized()
	var b := Basis(x, up, x.cross(up))
	return Transform3D(b, at - b * Vector3(-0.112, 0.0002, 0))


func _bottle_place() -> Transform3D:
	var cam := _eyes()
	var nozzle := cam * Vector3(AT.x + 0.118, AT.y + 0.030, -_dist + 0.055)
	var c := cam * Vector3(AT.x, AT.y, -_dist)
	var x := (nozzle - c).normalized()
	var up := cam.basis.y
	var y := (up - x * up.dot(x)).normalized()
	var b := Basis(x, y, x.cross(y))
	return Transform3D(b, nozzle - b * NOZZLE)


# --- the hands (PlayerHands asks) ---------------------------------------------------------------------------------------

func place_hands(h: PlayerHands, delta: float) -> void:
	var world := gb.global_transform
	if held != "":
		h.hold_node(h.right, nodes[held], GRIPS[held], _fly.has(held), world * _want(held), delta)
	else:
		h._let_go(h.right)
		h.right.set_pose("easy")
		h._drift(h.right, Transform3D(Basis.from_euler(Vector3(0.3, 0.2, -0.6)), StoneHold.REST), delta)
		h.right.aim_arm(h.global_transform * Vector3(0.34, -0.72, 0.1))
	h._let_go(h.left)
	if stage == Stage.DIG:
		_steady(h, delta)
	elif stone != null:
		_palm(h, delta)


## The left hand keeps the half from slipping.
func _steady(h: PlayerHands, delta: float) -> void:
	var g := gb.active
	var dir := Vector3(-0.90, -0.22, 0.38)
	var sp := gb._surface(g, g.transform.basis.inverse() * dir)
	var at := gb.global_transform * (g.transform * (sp[0] as Vector3))
	var elbow := h.global_transform * Vector3(-0.42, -0.52, 0.02)
	var want := PlayerHand.flat(true, at + dir.normalized() * 0.003, (gb.global_transform.basis * dir).normalized(), elbow)
	h.left.set_pose("cup")
	h._drift(h.left, h.global_transform.affine_inverse() * want, delta)
	h.left.aim_arm(elbow)


## The crystal lies in the open left hand.
func _palm(h: PlayerHands, delta: float) -> void:
	var cam := h.global_transform
	var elbow := cam * StoneHold.ELBOW
	var up := (cam.basis * StoneHold.PALM_UP).normalized()
	var place := gb.global_transform * stone.transform
	var size := _size()
	var c := place * (StoneHold.middle(mineral) * size)
	var low := INF
	for p in StoneHold.outline(mineral):
		low = minf(low, (place * (p * size) - c).dot(up))
	var want := PlayerHand.flat(true, c + up * (low + 0.002), -up, elbow)
	if stage == Stage.LIFT:                                  # it waits where the stone will come
		var k := smoothstep(0.30, 1.0, _t / LIFT_TIME)
		var end := gb.global_transform * held_place()
		var there := PlayerHand.flat(true, end * (StoneHold.middle(mineral) * size) + up * (low + 0.002), -up, elbow)
		h.left.set_pose("open" if k < 0.7 else "cup")
		h._drift(h.left, cam.affine_inverse() * there, delta, 1.2)
		h.left.aim_arm(elbow)
		return
	h.left.set_pose("cup")
	h.left.global_transform = want
	h.left.aim_arm(elbow)


# --- input -----------------------------------------------------------------------------------------------------------------

## Returns whether the event was used.
func handle(event: InputEvent) -> bool:
	if stage == Stage.OFF:
		return false
	if event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		_mouse = m.position
		if _turning:
			if stage == Stage.DIG:
				gb.turn(m.relative.x * 0.0085)
			else:
				_spin(m.relative * TURN)
				_push = (_push * 0.5 + m.relative * TURN * 20.0).limit_length(4.0)
		if _clamped:
			_pull = clampf(_pull - m.relative.y / (PULL * gb.get_viewport().get_visible_rect().size.y), -0.1, 1.05)
		return true
	if event is InputEventMouseButton:
		return _button(event)
	if event is InputEventKey and event.pressed and not event.echo:
		var n := int(event.physical_keycode) - KEY_1
		if n >= 0 and n < 8:
			_by_number(n)
			return true
	if event.is_action_pressed("ui_accept"):
		if stage == Stage.CLEAN:
			spray()
		elif stage == Stage.SHOW:
			gb.collect()
		return true
	if event.is_action_pressed("interact") and holds_stone():
		if stage != Stage.LIFT:
			gb.collect()
		return true
	if event.is_action_pressed("leave_bench") and holds_stone():
		if stage == Stage.LIFT:
			return true
		if laid:
			return false
		if gb.has_tray_room():
			gb.said.emit("Kristal elindeyken kalkamazsın. %s ile tepsiye bırak." % KeyMap.name_of("interact"))
			return true
		lay_back()
		gb.said.emit("Tepsi dolu, kristali taşın içine geri koydun. Tepside yer açınca devam edersin.")
		return false
	return false


func _button(b: InputEventMouseButton) -> bool:
	_mouse = b.position
	match b.button_index:
		MOUSE_BUTTON_LEFT:
			_down = b.pressed
			if stage == Stage.SHOW:
				if b.pressed and _t > 0.35:
					gb.collect()
			elif held == "tongs" and stage == Stage.DIG:
				if b.pressed:
					_refresh_spot()
					_grab()
				else:
					_let_go_of_crystal()
			return true
		MOUSE_BUTTON_RIGHT:
			_turning = b.pressed
			if b.pressed:
				_push = Vector2.ZERO
			return true
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if b.pressed:
				var by := 1 if b.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
				if stage == Stage.DIG:
					var list := choice()
					take(list[posmod(list.find(held) + by, list.size())])
				else:
					_dist = clampf(_dist + 0.02 * by, NEAREST, FARTHEST)
			return true
	return false


func _refresh_spot() -> void:
	var ray := _ray()
	if ray.is_empty() or half == null or not fill.visible:
		return
	var inv := half_place().affine_inverse()
	_spot = fill.hit(inv * (ray[0] as Vector3), (inv.basis * (ray[1] as Vector3)).normalized())


func _by_number(n: int) -> void:
	var list: Array = DIGGERS if stage == Stage.DIG else CLEANERS if stage == Stage.CLEAN else []
	if n >= list.size():
		return
	var id: String = list[n]
	if not id in owned:
		gb.said.emit("%s henüz sende değil." % ToolData.info(id)["short"])
	elif id == "spray":
		spray()
	elif _spray < 0.0:
		take(id)


## A tool was chosen on the screen's strip.
func choose(id: String) -> void:
	if id == "spray":
		spray()
	elif id in choice() and _spray < 0.0:
		take(id)


## Said once for every crystal.
func _tell(id: String, text: String) -> void:
	if not _said.has(id):
		_said[id] = true
		gb.said.emit(text)
