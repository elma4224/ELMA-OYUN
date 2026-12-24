class_name DroneWork
extends Node3D
## A drone on its stand is mended, fitted out or put together by hand. The
## camera goes close, the hand book opens (DroneBook), the right glove follows
## the pointer and holds the tool in use, the left one keeps what came off.
## What there is to do stands in RepairData; this carries it out on the real
## model, piece by piece. A job left half done is put back the way it was; only
## a new drone keeps the pieces it already has.

signal closed
signal job_done(job: String)

const CAM := 62.0                               # where the player stands: degrees round the stand, from +Z toward +X
const FOLLOW := 5.5                             # how fast the camera gets to another view (1/s)
const LEAVE_TIME := 0.6
## How the drone is looked at: `side` of it turned to the player (0 stern, 90
## its right, 180 nose), the point `at` in the middle of the free picture, how
## far off, how many degrees from above. `turn` instead of `side`: the cradle
## stands like that and the player goes round (`cam`). `elbow`: the right arm
## comes from there (camera space), where the drone would be in its way.
const VIEWS := {
	"whole": {"side": 150.0, "at": Vector3(0, -0.03, 0), "dist": 1.42, "up": 17.0, "fov": 50.0},
	"jet": {"side": -24.0, "at": Vector3(-0.345, 0.02, 0.28), "dist": 0.60, "up": 22.0, "fov": 48.0},
	"stern": {"side": 14.0, "at": Vector3(0, -0.02, 0.33), "dist": 0.80, "up": 26.0, "fov": 48.0},
	"bay": {"side": 90.0, "at": Vector3(0.20, 0.07, 0.0), "dist": 0.72, "up": 40.0, "fov": 48.0},
	"box": {"side": 90.0, "at": Vector3(0.215, 0.072, 0.0), "dist": 0.47, "up": 46.0, "fov": 48.0},
	"claw": {"side": 146.0, "at": Vector3(0.06, -0.10, -0.32), "dist": 0.62, "up": 32.0, "fov": 48.0},
	"eye": {"side": 164.0, "at": Vector3(0, 0.12, -0.17), "dist": 0.52, "up": 18.0, "fov": 48.0, "elbow": Vector3(0.66, -0.08, -0.20)},
	"front": {"side": 156.0, "at": Vector3(0, 0, -0.04), "dist": 1.08, "up": 34.0, "fov": 50.0},
	"under": {"side": 38.0, "at": Vector3(0, -0.20, 0.14), "dist": 1.05, "up": 5.0, "fov": 50.0},
	"chin": {"side": 162.0, "at": Vector3(0, -0.03, -0.30), "dist": 0.58, "up": 5.0, "fov": 48.0},
	"link": {"turn": 0.0, "cam": 72.0, "at": Vector3(0.42, 0.10, -0.24), "dist": 1.18, "up": 21.0, "fov": 50.0},
	"glass": {"turn": 0.0, "cam": 48.0, "at": Vector3(0.62, 0.16, -0.51), "dist": 0.62, "up": 12.0, "fov": 48.0},
}
## The places of the whole drone that open a page of the book: the piece, and
## the side it looks to (hull space). What looks away cannot be pressed.
const SPOTS := {"jet": ["JetBLDust", Vector3(-0.35, 0.25, 1.0)], "cell": ["Cell", Vector3(0, 0.25, 1.0)], "cable": ["DroneCover", Vector3(1.0, 0.7, 0)],
	"claw": ["ElbowR", Vector3(0.45, 0.2, -1.0)], "lens": ["EyeLens", Vector3(0, 0.2, -1.0)]}
const HOLD_TIME := {"undo": 0.62, "drive": 0.62, "drip": 1.0, "fit": 1.0}
const RUB_WAY := {"JetBLDust": 0.75, "CellRust": 0.60, "EyeGrime": 0.40}      # metres of wiping until it is clean
const LOAD_TIME := 3.6
const EXIT := 0.11                              # a piece first leaves its place straight, this far
const SCREW_OUT := 0.013
const FULL_TURN := 80.0                         # degrees: the lens is not sharper than this at all
## The tools: where they touch the work, and how the right hand holds them
## (pose, a point of the bar, its way from the thumb to the little finger).
const TIPS := {"driver": Vector3(0, -0.150, 0), "brush": Vector3(0, -0.114, 0), "oil": Vector3(0, 0.078, 0.166), "cloth": Vector3(0, -0.009, 0)}
const GRIPS := {
	"driver": ["grip", Vector3(0, 0.004, 0), Vector3.UP],
	"brush": ["pinch", Vector3(0, -0.018, 0), Vector3.DOWN],
	"oil": ["can", Vector3(0, 0.016, 0.022), Vector3(0, -0.616, -0.788)],
}
const ELBOW := Vector3(0.40, -0.56, -0.02)      # camera space, right arm
const REST_AT := Vector3(0.30, -0.33, -0.46)    # the right hand while the pointer reads the book
const PALM_AT := Vector3(-0.125, -0.225, -0.47) # the left palm with the screws, clear of the right sleeve
const OVER_LEFT := 0.050
const STEP_CLOSER := 0.25
const LEFT_AWAY := Vector3(-0.20, -0.52, -0.36)

var room: WorkshopRoom
var state: GameState
var stand: DroneStand
var model: DroneModel
var book: DroneBook
var index := 0
var open := false
var leaving := false
# the job
var job := ""                                   # a fault, a part or "kit"; "" while the book lies open at its front
var steps: Array = []
var at_step := 0
var done := {}                                  # pieces of this step that are finished
var amount := {}                                # piece -> 0 .. 1 of a hold or a rub
var healthy := false                            # the open page is about a part with nothing wrong
var over := false                               # the job is finished
# the player
var mouse := Vector2(-1, -1)
var pressing := false
var aim := ""                                   # what is under the pointer
var tool := ""                                  # in the right hand
var plug := ""                                  # a plug in the right hand
var view := "whole"

var _home := {}                                 # piece -> [parent, transform in it]
var _where := {}                                # piece -> "park", "palm", "gone"; not in here: at home
var _lift := {}                                 # parked piece -> 0 below the picture .. 1 in it
var _swap := {}                                 # parked old piece on its way down, the new one comes up
var _fly := {}                                  # piece -> {"t", "time", "to", "then"}
var _angle := 0.0                               # of the lens ring
var _still := 0.0
var _swing := {}                                # lever or lid -> [now, want]
var _try := -1.0
var _loading := -1.0
var _arms := 0.0
var _parts: Array = []                          # what the model shows
var _from := Transform3D.IDENTITY
var _from_fov := 60.0
var _t := 0.0
var _pace := 0.0
var _far := false                               # the eyes are still on their way
var _eye := Transform3D.IDENTITY                # the camera on its way
var _fov := 50.0
var _spin := 0.0                                # the whole drone turned by the player
var _dragging := false
var _dragged := -1.0                            # pixels a plug went with the button down; -1: it was let go
var _clock := 0.0
var _heard := 0.0                               # metres wiped since the last sound
var _tip := Vector3.ZERO                        # where the hand or the tool is, and which way it stands
var _tip_out := Vector3.UP
var _tool_now := Transform3D.IDENTITY           # camera space
var _elbow := ELBOW
var _hand := {}                                 # hand -> {"key", "t", "from"}
var _cables: MeshInstance3D
var _puff: CPUParticles3D
var _drops: CPUParticles3D


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "DroneWork"
	_cables = MeshInstance3D.new()
	_cables.name = "Cables"
	_cables.mesh = ArrayMesh.new()
	_cables.visible = false
	add_child(_cables)
	_puff = _dust(26, Color("a3967f"), 0.045)
	_drops = _dust(7, Color("8a6424"), 0.010)
	_drops.gravity = Vector3(0, -1.2, 0)
	add_child(_puff)
	add_child(_drops)


## Opens the book at drone `i`. False when there is no drone to work on now.
func begin(i := 0) -> bool:
	if open or room.flight.is_open():
		return false
	var st := room.stand_of(i)
	if st == null or st.model == null or i >= state.drones.size():
		return false
	index = i
	stand = st
	model = st.model
	open = true
	leaving = false
	stand.fixed = true                                      # one that is out on its own comes up again
	state.held_drone = i
	stand.book.visible = false
	_parts = (_drone()["parts"] as Array).duplicate()
	_home.clear()
	for id: String in model.pieces:
		_home[id] = [model.pieces[id].get_parent(), model.pieces[id].transform]
	for id: String in ["EyeLens", "EyeGrime"]:
		_home[id][1] = Transform3D(Basis.IDENTITY, model.lens_at())
	for id: String in model.joints:                         # a joint and its first mesh share a name: the joint counts
		_home[id] = [model.joints[id].get_parent(), Transform3D(Basis.IDENTITY, model.joints[id].position)]
	_from = room.camera.global_transform
	_from_fov = room.camera.fov
	_eye = _from
	_fov = _from_fov
	_pace = 0.0
	_t = 0.0
	_spin = 0.0
	_clock = 0.0
	tool = ""
	aim = ""
	pressing = false
	room.player.set_busy(true)
	room.player.away = true
	_clear_job()
	_look("whole")
	book = DroneBook.new()
	add_child(book)
	book.setup(self)
	UiSounds.play("open")
	if not (_drone()["missing"] as Array).is_empty():
		start("kit")
	elif _drone()["fault"] != "" and int(state.stats["mended"]) == 0:
		start(_drone()["fault"])                            # the first time the book opens at the right page
	step(0.0)
	return true


func _drone() -> Dictionary:
	return state.drones[index]


## Closes the book; what is still off the drone goes back on.
func leave() -> void:
	if not open or leaving:
		return
	stop_job()
	leaving = true
	_t = 0.0
	_from = room.camera.global_transform
	_from_fov = room.camera.fov
	tool = ""
	pressing = false
	stand.want_turn = 0.0
	model.held.clear()
	if book != null:
		book.queue_free()
		book = null
	UiSounds.play("close")


func _finish_leaving() -> void:
	open = false
	leaving = false
	for id: String in stand.tools:
		stand.tools[id].transform = stand.tool_rest(id)
	model.set_arms(0.0)
	stand.book.visible = true
	stand.fixed = false
	state.held_drone = -1
	stand.refresh()
	_cables.visible = false
	_hand.clear()
	room.player.away = false
	room.player.set_busy(false)
	closed.emit()


# --- jobs -----------------------------------------------------------------------------------

## Opens a page of the book: a fault, a part that waits, or "kit".
func start(id: String) -> void:
	stop_job()
	job = id
	healthy = DroneData.FAULTS.has(id) and _drone()["fault"] != id
	steps = RepairData.steps(id, _drone()["missing"])
	at_step = 0
	if not healthy:
		if id == "cable":
			for p: String in DroneModel.PLUGS:
				_node(p).transform = _loose(p)
		_enter_step()
	else:
		_look(RepairData.view(id, steps[0]))
	if book != null:
		book.show_job()


## Everything back in its place, the book at its front.
func stop_job() -> void:
	if job == "":
		return
	_clear_job()
	_look("whole")
	if book != null:
		book.show_front()


func _clear_job() -> void:
	job = ""
	steps = []
	at_step = 0
	healthy = false
	over = false
	done.clear()
	amount.clear()
	_where.clear()
	_lift.clear()
	_swap.clear()
	_fly.clear()
	_swing.clear()
	plug = ""
	_try = -1.0
	_loading = -1.0
	_dragging = false
	_cables.visible = false
	stand.link_hung.visible = true
	stand.link_taut.visible = false
	stand.screen.page = ""
	stand.screen.over = ""
	for id: String in _home:
		_node(id).transform = _home[id][1]
		if _node(id) is GeometryInstance3D:
			(_node(id) as GeometryInstance3D).transparency = 0.0
	_parts = (_drone()["parts"] as Array).duplicate()
	model.fit(_parts)
	model.show_fault(_drone()["fault"])
	model.show_missing(_drone()["missing"])


func now() -> Dictionary:
	return steps[at_step] if at_step < steps.size() and not healthy and not over else {}


func _enter_step() -> void:
	done.clear()
	amount.clear()
	pressing = false
	aim = ""
	var s := now()
	if tool != "" and s.get("tool", "") != tool:                # that one is not needed any more
		pick(tool)
	_look(RepairData.view(job, s))
	stand.screen.page = ""
	match s["do"]:
		"fit":
			_bring_new(s)
		"turn":
			_angle = (1.0 if randf() < 0.5 else -1.0) * randf_range(52.0, 74.0)
			_still = 0.0
			stand.screen.page = "sharp"
		"load":
			_loading = -1.0
			stand.screen.page = "load"
			stand.screen.amount = 0.0
	if book != null:
		book.show_step()


## The next new piece comes up in the left hand; an old one in its place goes down first.
func _bring_new(s: Dictionary) -> void:
	for id: String in s["what"]:
		if done.has(id):
			continue
		var old: bool = _where.get(id, "") == "park"
		if old:
			_swap[id] = true
			return
		_show_new()
		_where[id] = "park"
		_lift[id] = 0.0
		return


## The model shows the part that is being mounted, but only where it already is.
func _show_new() -> void:
	if job == "kit":
		var left: Array = (_drone()["missing"] as Array).duplicate()
		left.erase(now()["piece"])
		model.show_missing(left)
		return
	if job in _parts or not DroneData.PARTS.has(job):
		return
	_parts.append(job)
	model.fit(_parts)
	var s := now()
	if (s["what"] as Array).size() > 1:
		for id: String in s["what"]:
			_node(id).visible = false


func _finish_piece(id: String) -> void:
	done[id] = true
	amount.erase(id)
	var s := now()
	if s["do"] == "fit":
		if job == "kit":
			state.build_piece(index, s["piece"])
		else:
			_bring_new(s)
	if done.size() >= (s["what"] as Array).size():
		at_step += 1
		if at_step >= steps.size():
			_finish_job()
		else:
			if book != null:
				UiSounds.play("write")
			_enter_step()
	elif book != null:
		book.show_step()


func _finish_job() -> void:
	over = true
	var what := job
	if DroneData.FAULTS.has(job):
		state.mend_drone(index)
	elif job != "kit":
		state.mount_part(index, job)
		if job == "pilot":
			state.set_auto(index, true)
	_parts = (_drone()["parts"] as Array).duplicate()
	stand.fixed = false
	stand.refresh()
	stand.fixed = true
	for id: String in _home:
		if _node(id) is GeometryInstance3D:
			(_node(id) as GeometryInstance3D).transparency = 0.0
	for id: String in ["EyeLens", "EyeGrime"]:                  # another eye has its lens somewhere else
		_home[id][1] = Transform3D(Basis.IDENTITY, model.lens_at())
	for id: String in _home:
		_node(id).transform = _home[id][1]
	_where.clear()
	_cables.visible = false
	stand.screen.page = ""
	_look("whole")
	_arms = 0.35                                            # a short stretch: it is well again
	UiSounds.play("mended")
	if book != null:
		book.show_done()
	job_done.emit(what)


# --- pieces ------------------------------------------------------------------------------------

func _node(id: String) -> Node3D:
	return model.joints[id] if model.joints.has(id) else model.pieces[id]


## The mesh that stands for a piece when it is measured or held.
func _mesh_of(id: String) -> MeshInstance3D:
	match id:
		"Cell":
			return model.pieces["CellBig" if "long_cell" in _parts else "DroneCell"]
		"Eye":
			return model.pieces["EyeWide" if "wide_eye" in _parts else "DroneEye"]
		"Cage":
			return model.pieces["CageLong" if "big_cage" in _parts else "DroneCage"]
		"ElbowR":
			return model.pieces["JawR"]
	return model.pieces[id]


func _middle(id: String) -> Vector3:
	return _mesh_of(id).get_aabb().get_center()


func _home_now(id: String) -> Transform3D:
	return (_home[id][0] as Node3D).global_transform * (_home[id][1] as Transform3D)


## The way a piece leaves its place (world).
func _out(id: String) -> Vector3:
	var h := _home_now(id).basis
	if id.begins_with("Screw") or id.begins_with("Plug"):
		return h.z.normalized()
	if id.ends_with("Guard") or id.ends_with("Strong") or id in ["DroneSecondEye", "EyeLens", "EyeGrime"]:
		return -h.z.normalized()
	match id:
		"Eye", "JawPebble", "ElbowR":
			return Vector3.UP
		"PilotCard":
			return h.y.normalized()
		"DroneCover":
			return (model.hull.global_basis * DroneModel.frame_at(92.0, 35.0).basis.z).normalized()
		"ArmL", "ArmR":
			return (h * Vector3(0, -0.45, -0.9)).normalized()
		"JetFL", "JetBL":
			return -h.x.normalized()
		"JetFR", "JetBR":
			return h.x.normalized()
	return h.z.normalized()


## Where the left hand holds a piece that is off: low in the free part of the picture.
func _park(id: String) -> Transform3D:
	var v: Dictionary = VIEWS[view]
	var h := _half_height(v)
	var cam := _eye.basis
	var b := Basis(cam.x, deg_to_rad(16.0)) * Basis(cam.y, deg_to_rad(20.0)) * _home_now(id).basis
	var p := _point_of(v) + cam * (Vector3(-0.62, -0.50, 0.16) * h)
	p -= cam.y * (1.0 - smoothstep(0.0, 1.0, float(_lift.get(id, 1.0)))) * h * 1.5
	return Transform3D(b, p - b * _middle(id))


## On the way from home (0) to the left hand (1): straight out first.
func _between(id: String, s: float) -> Transform3D:
	var a := _home_now(id)
	var b := _park(id)
	var p := a.origin + _out(id) * EXIT * smoothstep(0.0, 0.38, s)
	var q := a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), smoothstep(0.3, 1.0, s))
	return Transform3D(Basis(q), p.lerp(b.origin, smoothstep(0.30, 1.0, s)))


func _send(id: String, to: String, time: float, then := Callable()) -> void:
	_fly[id] = {"t": 0.0, "time": time, "to": to, "then": then}


func _place_pieces(delta: float) -> void:
	for id: String in _fly.keys():
		if id == "Link":                                        # the cable has its own way (_fly_link)
			continue
		var f: Dictionary = _fly[id]
		f["t"] = minf(1.0, float(f["t"]) + delta / float(f["time"]))
		var k: float = 0.5 - 0.5 * cos(PI * float(f["t"]))
		match f["to"]:
			"park":
				_node(id).global_transform = _between(id, k)
			"home":
				_node(id).global_transform = _between(id, 1.0 - k)
			"palm":
				var a := _home_now(id)
				a.origin += _out(id) * SCREW_OUT
				_node(id).global_transform = _bow(a, _palm_place(id), k)
			"hole":
				var h := _home_now(id)
				h.origin += _out(id) * SCREW_OUT
				_node(id).global_transform = _bow(_palm_place(id), h, k)
			"socket":
				_node(id).global_transform = (f["from"] as Transform3D).interpolate_with(_home_now(id), k)
			"loose":
				_node(id).global_transform = (f["from"] as Transform3D).interpolate_with((_home[id][0] as Node3D).global_transform * _loose(id), k)
		if f["t"] >= 1.0:
			_fly.erase(id)
			if f["to"] in ["home", "socket"]:
				_where.erase(id)
				_node(id).transform = _home[id][1]
			elif f["to"] in ["park", "palm"]:
				_where[id] = f["to"]
			if (f["then"] as Callable).is_valid():
				(f["then"] as Callable).call()
	for id: String in _where:
		if _fly.has(id):
			continue
		if _where[id] == "park":
			if _swap.has(id):
				_lift[id] = float(_lift.get(id, 1.0)) - delta / 0.28
				if _lift[id] <= 0.0:
					_swap.erase(id)
					_show_new()
					_lift[id] = 0.0
			elif float(_lift.get(id, 1.0)) < 1.0:
				_lift[id] = minf(1.0, float(_lift[id]) + delta / 0.34)
				_node(id).visible = true
			if amount.has(id) and now().get("do", "") == "fit":
				var a: float = amount[id]
				_node(id).global_transform = _between(id, 1.0 - smoothstep(0.0, 0.62, a))
			else:
				_node(id).global_transform = _park(id)
		elif _where[id] == "palm":
			_node(id).global_transform = _palm_place(id)
	for id: String in _swing:
		var w: Array = _swing[id]
		w[0] = move_toward(w[0], w[1], delta / 0.42)
		var k := smoothstep(0.0, 1.0, w[0])
		if id == "DroneLatch":
			_node(id).transform = (_home[id][1] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(82.0) * k), Vector3.ZERO)
		else:
			_node(id).transform = DroneModel.lid_open(k) * (_home[id][1] as Transform3D)


## From one place to another in a small bow toward the player.
func _bow(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var t := a.interpolate_with(b, k)
	t.origin += _eye.basis.z * 0.05 * sin(PI * k)
	return t


## A screw lies in the left palm.
func _palm_place(id: String) -> Transform3D:
	var i := int(id.right(1))
	var hand := room.hands.left.global_transform
	var spot := Vector3(-0.012 + 0.017 * (i % 2), -0.028, -0.078 + 0.019 * (i / 2))
	return hand * Transform3D(Basis.from_euler(Vector3(1.9 + i * 0.5, i * 1.3, 0.4)), spot)


## A plug that came out: it lies over somebody else's socket (in the hull).
func _loose(id: String) -> Transform3D:
	var i: int = {"PlugOrange": 1, "PlugBlue": 2, "PlugAmber": 0}[id]
	var at := Vector3(-0.036 + 0.036 * i, 0.012 + 0.005 * (i % 2), 0.017)
	return DroneModel.bay_frame() * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-52.0), deg_to_rad(-14.0 + 15.0 * i), deg_to_rad(12.0 - 11.0 * i))), at)


## The cables of the three plugs: from each plug up to the edge of the box.
## They follow the plugs, so they are drawn every frame while the lid is open.
func _draw_cables() -> void:
	var on := open and _swing.has("DroneCover") and float(_swing["DroneCover"][0]) > 0.02
	_cables.visible = on
	if not on:
		return
	var mesh := _cables.mesh as ArrayMesh
	mesh.clear_surfaces()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bay := model.hull.global_transform * DroneModel.bay_frame()
	for id: String in DroneModel.PLUGS:
		var t := _node(id).global_transform
		var a := t * Vector3(0, 0, 0.036)
		var x: float = (DroneModel.PLUGS[id] as Vector3).x
		var e := bay * Vector3(x * 1.25, 0.034, 0.004)
		var c := PackedVector3Array()
		for k in 11:
			var s := k / 10.0
			c.append(a.bezier_interpolate(a + t.basis.z * 0.030, e + bay.basis.z * 0.034, e, s))
		_tube(st, c, 0.0034, _cable_uv(id))
	st.generate_tangents()
	st.commit(mesh)
	mesh.surface_set_material(0, model.pieces["PlugOrange"].mesh.surface_get_material(0))


## A place on the plug's own painted part: the cable has the same colour.
func _cable_uv(id: String) -> Vector2:
	if not has_meta(id):
		var arrays: Array = (model.pieces[id] as MeshInstance3D).mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var best := 0
		for i in v.size():                                  # the flat end of the coloured collar
			if absf(v[i].z - 0.027) + absf(v[i].x) * 0.2 + absf(absf(v[i].y) - 0.0066) < absf(v[best].z - 0.027) + absf(v[best].x) * 0.2 + absf(absf(v[best].y) - 0.0066):
				best = i
		set_meta(id, uv[best])
	return get_meta(id)


static func _tube(st: SurfaceTool, c: PackedVector3Array, r: float, uv: Vector2) -> void:
	const SIDES := 7
	var rings := []
	var up := Vector3.UP
	for i in c.size():
		var way := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
		var x := up.cross(way)
		x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		var y := way.cross(x)
		var ring := []
		for k in SIDES:
			var a := TAU * k / SIDES
			ring.append(x * cos(a) + y * sin(a))
		rings.append(ring)
	for i in c.size() - 1:
		for k in SIDES:
			var l := (k + 1) % SIDES
			for q: Array in [[i, k], [i + 1, k], [i + 1, l], [i, k], [i + 1, l], [i, l]]:
				var n: Vector3 = rings[q[0]][q[1]]
				st.set_normal(n)
				st.set_uv(uv + Vector2(0.00001 * q[1], 0.00001 * q[0]))
				st.add_vertex(c[q[0]] + n * r)


# --- what can be touched ------------------------------------------------------------------------

## The places that answer to the pointer now: id, point, way out, radius (world).
func targets() -> Array:
	var out := []
	if not open or leaving or book == null or stand.away > 0.0:
		return out
	if job == "":
		if book.page == "repair" and _drone()["missing"].is_empty():
			for id: String in SPOTS:
				var piece: String = SPOTS[id][0]
				var at := _home_now(piece) * _middle(piece) if id != "claw" else _node(piece).global_position
				if (model.hull.global_basis * (SPOTS[id][1] as Vector3)).normalized().dot((_eye.origin - at).normalized()) > 0.25:
					out.append({"id": id, "at": at, "out": _eye.basis.z, "r": 0.052})
		return out
	var s := now()
	if s.is_empty() or not _fly.is_empty() or not _swap.is_empty() or done.has("wait"):
		return out
	match s["do"]:
		"plug":
			for id: String in s["what"]:
				if done.has(id):
					continue
				if plug == "":
					out.append(_target(id, false, 0.017))
				else:
					out.append(_target(id, true, 0.017))
			return out
		"link", "unlink":
			var at := _port().origin if s["do"] == "unlink" else _hook().origin
			return [{"id": "Link", "at": at, "out": _eye.basis.z, "r": 0.045}]
		"load":
			if _loading >= 0.0:
				return out
			return [{"id": "Screen", "at": _glass(DroneScreen.button_rect().get_center()), "out": (stand.screen_frame().basis.z).normalized(), "r": 0.052}]
		"try":
			if _try >= 0.0:
				return out
	for id: String in s["what"]:
		if not done.has(id):
			out.append(_target(id, s["do"] in ["put", "fit"] or id.begins_with("Screw")))
			if s["do"] == "fit":                                 # the one that is in the hand first
				if _where.get(id, "") != "park":
					out.pop_back()
	if s["do"] == "fit" and (s["what"] as Array).size() > 1 and not out.is_empty():
		var held: String = out[0]["id"]
		out.clear()
		for id: String in s["what"]:                             # the same piece fits on every empty place
			if not done.has(id):
				out.append(_target(id, true))
		out.sort_custom(func(a: Dictionary, _b: Dictionary) -> bool: return a["id"] == held)
	return out


func _target(id: String, home: bool, r := 0.0) -> Dictionary:
	var at: Vector3
	if id == "ElbowR":
		at = _node(id).global_position + Vector3(0, 0.017, 0)
	elif id == "ArmR":
		at = (_node("ElbowR").global_position + _node("ElbowL").global_position) / 2.0
	else:
		at = (_home_now(id) if home else _node(id).global_transform) * _middle(id)
	if r <= 0.0:
		r = clampf(_mesh_of(id).get_aabb().size.length() * 0.36, 0.014, 0.085)
		if id == "ElbowR":
			r = 0.026
		elif id == "ArmR":
			r = 0.075
	return {"id": id, "at": at, "out": _out(id) if not id.begins_with("Plug") else (model.hull.global_basis * DroneModel.bay_frame().basis.z).normalized(), "r": r}


func _target_now(id: String) -> Dictionary:
	for t: Dictionary in targets():
		if t["id"] == id:
			return t
	return {}


## The end of the cable on its hook, and in the drone.
func _hook() -> Transform3D:
	return stand.global_transform * stand.arm.transform * Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(-0.074, 0.330, 0.052))


func _port() -> Transform3D:
	return model.hull.global_transform * DroneModel.frame_at(92.0, 35.0, -0.028)


## A point of the computer's picture (pixels) in the room.
func _glass(p: Vector2) -> Vector3:
	var k := p / Vector2(DroneScreen.PIXELS)
	var g := DroneStand.GLASS
	return stand.screen_frame() * Vector3(g.position.x + k.x * g.size.x, g.end.y - k.y * g.size.y, 0.0145)


# --- the pointer -----------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not open or leaving:
		return
	if event is InputEventMouseMotion:
		move_to(event.position, event.relative)
	elif event is InputEventMouseButton:
		mouse = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			if event.pressed:
				press()
			else:
				release()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and now().get("do", "") == "turn":
			_turn_ring(7.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -7.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("leave_bench") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			leave()
		elif event.keycode >= KEY_1 and event.keycode < KEY_1 + RepairData.TOOLS.size():
			get_viewport().set_input_as_handled()
			pick(RepairData.TOOLS[event.keycode - KEY_1])


func move_to(p: Vector2, way := Vector2.ZERO) -> void:
	mouse = p
	if _dragged >= 0.0:
		_dragged += way.length()
	if _dragging:
		_spin += way.x * 0.35
	elif pressing and now().get("do", "") == "turn":
		var t := _target_now("EyeLens")
		if t.is_empty():
			return
		var o := mouse - room.camera.unproject_position(t["at"])
		var round := o.normalized().cross(way) if o.length() > 12.0 else 0.0
		_turn_ring((round if absf(round) > way.length() * 0.6 else way.x) * 0.42)


func _turn_ring(deg: float) -> void:
	_angle = clampf(_angle + deg, -110.0, 110.0)
	_still = 0.0


## Takes a tool from the tray, or puts the one in the hand back.
func pick(id: String) -> void:
	if not open or leaving:
		return
	release()
	tool = "" if tool == id else id
	if tool != "":
		_tool_now = room.camera.global_transform.affine_inverse() * (stand.tools[tool] as Node3D).global_transform
	UiSounds.play("slide", 1.5)
	if book != null:
		book.show_tool()


func press() -> void:
	if not open or leaving or book == null:
		return
	pressing = true
	aim = _under_pointer()
	if job == "":
		if aim != "":
			start(aim)
		else:
			_dragging = true
		return
	var s := now()
	if s.is_empty():
		return
	if aim == "":
		if plug != "":
			_drop_plug()
		return
	var need: String = s.get("tool", "")
	if need != tool:
		if need != "":
			UiSounds.play("deny")
			book.say("Bunun için %s lazım." % (RepairData.TOOL_NAMES[need] as String).to_lower())
			book.wink(need)
			pressing = false
			return
		pick(tool)                                          # both hands are needed: the tool goes back by itself
		pressing = true
	_begin(s, aim)


func _begin(s: Dictionary, id: String) -> void:
	match s["do"]:
		"take":
			UiSounds.play("pebble" if id == "JawPebble" else "slide")
			_lift[id] = 1.0
			_send(id, "park", 0.62, _finish_piece.bind(id))
		"put":
			_send(id, "home", 0.58, func() -> void:
				UiSounds.play("plug")
				_finish_piece(id))
		"open", "shut":
			UiSounds.play("latch" if id == "DroneLatch" else "lid")
			_swing[id] = [1.0 if s["do"] == "shut" else 0.0, 0.0 if s["do"] == "shut" else 1.0]
			done["wait"] = id
		"plug":
			if plug == "":
				plug = id
				_dragged = 0.0
				UiSounds.play("slide", 1.4)
			else:
				_put_plug(id)
		"try":
			_try = 0.0
			UiSounds.play("servo")
		"link":
			stand.link_hung.visible = false
			UiSounds.play("slide", 1.2)
			_fly["Link"] = {"t": 0.0, "to": "port"}
		"unlink":
			stand.link_taut.visible = false
			UiSounds.play("slide", 1.2)
			_fly["Link"] = {"t": 0.0, "to": "hook"}
		"load":
			_loading = 0.0
			UiSounds.play("keys")
		"turn":
			_still = 0.0


func release() -> void:
	var was := pressing
	pressing = false
	_dragging = false
	if was and plug != "" and _dragged > 40.0:                  # pulled over with the button down, not clicked
		var id := _under_pointer()
		if id != "":
			_put_plug(id)
	_dragged = -1.0


func _put_plug(id: String) -> void:
	var p := plug
	if id == p:
		plug = ""
		_fly[p] = {"t": 0.0, "time": 0.2, "to": "socket", "from": _node(p).global_transform, "then": func() -> void:
			UiSounds.play("plug")
			_finish_piece(p)}
	else:
		UiSounds.play("deny")
		book.say("Renkler tutmuyor. Bu fişin yuvası başka.")


func _drop_plug() -> void:
	var p := plug
	plug = ""
	_fly[p] = {"t": 0.0, "time": 0.22, "to": "loose", "from": _node(p).global_transform, "then": Callable()}


## The nearest thing that answers under the pointer.
func _under_pointer() -> String:
	var best := ""
	var near := INF
	var cam := room.camera
	for t: Dictionary in targets():
		if cam.is_position_behind(t["at"]):
			continue
		var p := cam.unproject_position(t["at"])
		var d := p.distance_to(mouse)
		var reach := maxf(radius_on_screen(t) * 1.15, 26.0)
		if d < reach and d / reach < near:
			near = d / reach
			best = t["id"]
	return best


## How large a target looks (pixels).
func radius_on_screen(t: Dictionary) -> float:
	var cam := room.camera
	var d := maxf(0.05, (t["at"] as Vector3).distance_to(cam.global_position))
	return float(t["r"]) / d / tan(deg_to_rad(cam.fov) / 2.0) * cam.get_viewport().get_visible_rect().size.y / 2.0


func _on_plane(at: Vector3, out: Vector3) -> Vector3:
	var o := room.camera.project_ray_origin(mouse)
	var d := room.camera.project_ray_normal(mouse)
	var k := d.dot(out)
	if absf(k) < 0.05:
		return at
	return o + d * ((at - o).dot(out) / k)


# --- every frame ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	step(minf(delta, 0.1))


func step(delta: float) -> void:
	if not open:
		return
	_clock += delta
	_move_camera(delta)
	if not open:
		return
	if job == "" and not leaving:
		if not _dragging and aim == "":
			_spin += delta * 5.0
		stand.want_turn = CAM - float(VIEWS["whole"]["side"]) + _spin
	var want_arms := 1.0 if view == "claw" and not leaving else 0.0
	if _try >= 0.0:
		_try += delta / 1.7
		want_arms = 1.0 - absf(sin(PI * 2.0 * minf(_try, 1.0)))
		_arms = want_arms
		if _try >= 1.0:
			_try = -1.0
			_finish_piece("ArmR")
	_arms = lerpf(_arms, want_arms, 1.0 - exp(-delta * 6.0))
	model.set_arms(_arms)
	if not leaving:
		_work(delta)
	_place_pieces(delta)
	_fly_link(delta)
	_draw_cables()
	_carry_tools(delta)
	if book != null:
		book.step(delta)


func _work(delta: float) -> void:
	if not pressing:
		aim = _under_pointer()
	stand.screen.over = "load" if aim == "Screen" else ""
	if done.has("wait"):                                        # a lever or a lid is on its way
		var id: String = done["wait"]
		if absf(float(_swing[id][0]) - float(_swing[id][1])) < 0.001:
			done.erase("wait")
			_finish_piece(id)
		return
	var s := now()
	if s.is_empty():
		return
	var verb: String = s["do"]
	match verb:
		"undo", "drive", "drip":
			_hold(verb, delta)
		"fit":
			_fit(delta)
		"rub":
			_rub(delta)
		"plug":
			if plug != "" and not _fly.has(plug):
				var bay := model.hull.global_transform * DroneModel.bay_frame()
				var on: Dictionary = _target_now(_under_pointer()) if _under_pointer() != "" else {}
				var at: Vector3 = (on["at"] as Vector3) + bay.basis.z * 0.020 if not on.is_empty() else _on_plane(bay * Vector3(0, 0, 0.040), bay.basis.z)
				var n := _node(plug)
				var want := Transform3D(bay.basis.orthonormalized(), at - bay.basis.z.normalized() * 0.016)
				n.global_transform = n.global_transform.interpolate_with(want, 1.0 - exp(-delta * 18.0))
		"turn":
			_sharpen(delta)
		"load":
			if _loading >= 0.0:
				var before := _loading
				_loading = minf(1.0, _loading + delta / LOAD_TIME)
				stand.screen.amount = maxf(0.004, _loading)
				if int(before * 5.0) != int(_loading * 5.0):
					UiSounds.play("keys")
				if _loading >= 1.0:
					_loading = -1.0
					UiSounds.play("found")
					_finish_piece("Screen")


## A screw turns, or oil drips, for as long as the button is down.
func _hold(verb: String, delta: float) -> void:
	if verb == "drive":                                         # the screws come out of the palm by themselves
		for id: String in now()["what"]:
			if id == aim and _where.get(id, "") == "palm" and not _fly.has(id) and pressing:
				_send(id, "hole", 0.24, func() -> void: _where[id] = "hole")
				return
	if not pressing or aim == "" or done.has(aim) or _fly.has(aim):
		return
	if verb == "drive" and _where.get(aim, "") == "palm":
		return
	if _under_pointer() != aim:
		return
	var a := float(amount.get(aim, 0.0))
	var before := a
	a = minf(1.0, a + delta / float(HOLD_TIME[verb]))
	amount[aim] = a
	if verb == "drip":
		if int(before * 3.0) != int(a * 3.0) or before == 0.0:
			UiSounds.play("oil")
			_drops.global_position = _target_now(aim)["at"]
			_drops.restart()
			_drops.emitting = true
	else:
		if int(before * 3.0) != int(a * 3.0) or before == 0.0:
			UiSounds.play("screw")
		_place_screw(aim, a if verb == "undo" else 1.0 - a)
	if a >= 1.0:
		var id := aim
		if verb == "undo":
			_send(id, "palm", 0.34, _finish_piece.bind(id))
			amount.erase(id)
			pressing = false
		else:
			if verb == "drive":
				_where.erase(id)
				_node(id).transform = _home[id][1]
			_finish_piece(id)


func _place_screw(id: String, k: float) -> void:
	_node(id).transform = (_home[id][1] as Transform3D) * Transform3D(Basis(Vector3.BACK, TAU * 2.5 * k), Vector3(0, 0, SCREW_OUT * k))


## A new part goes from the left hand to its place and is fastened there.
func _fit(delta: float) -> void:
	var held := ""
	for id: String in now()["what"]:
		if _where.get(id, "") == "park" and not done.has(id):
			held = id
	if held == "" or _swap.has(held) or float(_lift.get(held, 1.0)) < 1.0:
		return
	if pressing and aim != "" and aim != held and not amount.has(held):
		# another empty place: the piece in the hand goes there
		_where.erase(held)
		_node(held).visible = false
		_node(held).transform = _home[held][1]
		_where[aim] = "park"
		_lift[aim] = 1.0
		_node(aim).visible = true
		held = aim
	var a := float(amount.get(held, 0.0))
	var on := pressing and aim == held and _under_pointer() == held
	var before := a
	a = minf(1.0, a + delta / float(HOLD_TIME["fit"])) if on else maxf(0.0, a - delta * 2.4)
	if a <= 0.0:
		amount.erase(held)
		return
	amount[held] = a
	if before < 0.62 and a >= 0.62:
		UiSounds.play("plug")
	elif int(before * 6.0) != int(a * 6.0) and a > 0.66:
		UiSounds.play("screw")
	if a >= 1.0:
		_where.erase(held)
		_node(held).transform = _home[held][1]
		pressing = false
		_finish_piece(held)


## Wiping, brushing: what counts is the way the tool goes over the dirt.
func _rub(delta: float) -> void:
	if not pressing or aim == "" or done.has(aim):
		return
	var t := _target_now(aim)
	if t.is_empty():
		return
	var p := _on_plane(t["at"], t["out"])
	if p.distance_to(t["at"]) > float(t["r"]) * 1.7:
		return
	var way := minf(_tip.distance_to(p), 0.6 * delta + 0.01)
	if way < 0.0004:
		return
	var a := minf(1.0, float(amount.get(aim, 0.0)) + way / float(RUB_WAY[aim]))
	amount[aim] = a
	_heard += way
	(_node(aim) as GeometryInstance3D).transparency = a * 0.92
	if _heard > 0.055:
		_heard = 0.0
		UiSounds.play("bristle" if now()["tool"] == "brush" else "wipe", randf_range(0.92, 1.1))
		if now()["tool"] == "brush":
			_puff.global_position = p
			_puff.direction = (t["out"] as Vector3 + Vector3.DOWN * 0.4).normalized()
			_puff.restart()
			_puff.emitting = true
	if a >= 1.0:
		_node(aim).visible = false
		_finish_piece(aim)


## The ring of the lens: the computer shows what the eye sees.
func _sharpen(delta: float) -> void:
	if done.has("EyeLens"):
		return
	stand.screen.amount = 1.0 - absf(_angle) / FULL_TURN if absf(_angle) < FULL_TURN else 0.0
	_node("EyeLens").transform = (_home["EyeLens"][1] as Transform3D) * Transform3D(Basis(Vector3.BACK, deg_to_rad(_angle)), Vector3.ZERO)
	if absf(_angle) < 6.0:
		_still += delta
		if not pressing or _still > 0.25:
			_angle = 0.0
			stand.screen.amount = 1.0
			_node("EyeLens").transform = _home["EyeLens"][1]
			UiSounds.play("latch", 1.4)
			_finish_piece("EyeLens")


func _fly_link(delta: float) -> void:
	if not _fly.has("Link"):
		return
	var f: Dictionary = _fly["Link"]
	f["t"] = minf(1.0, float(f["t"]) + delta / 0.6)
	if f["t"] < 1.0:
		return
	_fly.erase("Link")
	UiSounds.play("plug")
	if f["to"] == "port":
		stand.link_taut.visible = true
	else:
		stand.link_hung.visible = true
	_finish_piece("Link")


# --- the camera ----------------------------------------------------------------------------------------

func _look(id: String) -> void:
	if view != id:
		_pace = 0.0
	view = id
	if stand == null:
		return
	var v: Dictionary = VIEWS[id]
	stand.want_turn = float(v["turn"]) if v.has("turn") else CAM - float(v["side"]) + (_spin if id == "whole" else 0.0)
	model.held.clear()
	if id != "whole":
		for n: String in DroneModel.JETS:
			model.held[n] = -16.0 if id == "jet" and n == "JetBL" else 4.0


func _half_height(v: Dictionary) -> float:
	return float(v["dist"]) * tan(deg_to_rad(v["fov"]) / 2.0)


## The point of a view in the room, with the cradle where it will be.
func _point_of(v: Dictionary) -> Vector3:
	return stand.global_transform * (Basis(Vector3.UP, deg_to_rad(stand.want_turn)) * (v["at"] as Vector3) + Vector3(0, DroneStand.HOVER, 0))


## The camera of a view. The book covers the left of the picture: what one
## works on stands in the middle of the rest.
func shot(id: String) -> Array:
	var v: Dictionary = VIEWS[id]
	var az := deg_to_rad(float(v.get("cam", CAM)))
	var up := deg_to_rad(v["up"])
	var at := _point_of(v)
	var from := at + stand.global_basis * Vector3(sin(az) * cos(up), sin(up), cos(az) * cos(up)) * float(v["dist"])
	var b := Basis.looking_at(at - from, Vector3.UP)
	var s := room.camera.get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(v["fov"]) / 2.0) * s.x / maxf(1.0, s.y)
	var covered := book.width() / s.x if book != null else 0.0
	b = b.rotated(b.y, atan(half * covered))
	b = b.rotated(b.x, -atan(tan(deg_to_rad(v["fov"]) / 2.0) * 0.07))       # a little higher than the middle: the tools lie below
	return [Transform3D(b.orthonormalized(), from), float(v["fov"])]


func _move_camera(delta: float) -> void:
	if leaving:
		_t = minf(1.0, _t + delta / LEAVE_TIME)
		var k := 0.5 - 0.5 * cos(PI * _t)
		_eye = DroneStation._blend(_from, room.player.eye_transform(), k)
		_fov = lerpf(_from_fov, room.player.view_fov(), k)
		room.camera.global_transform = _eye
		room.camera.fov = _fov
		if _t >= 1.0:
			_finish_leaving()
		return
	_pace = move_toward(_pace, 1.0, delta / 0.4)
	var want := shot(view)
	var k := 1.0 - exp(-delta * FOLLOW * _pace)
	_eye = DroneStation._blend(_eye, want[0], k)
	_fov = lerpf(_fov, want[1], k)
	room.camera.global_transform = _eye
	room.camera.fov = _fov


## The camera is where it wants to be, nothing is on its way.
func is_still() -> bool:
	return open and not leaving and stand.away <= 0.0 and _fly.is_empty() and _swap.is_empty() and _eye.origin.distance_to((shot(view)[0] as Transform3D).origin) < 0.02 and absf(angle_difference(stand.cradle.rotation.y, deg_to_rad(stand.want_turn))) < 0.03


# --- the hands ------------------------------------------------------------------------------------------

func _lean(w: float, out: Vector3) -> Vector3:
	var c := _eye.basis
	return (out * w + (c.x * 0.60 + c.y * 0.18 + c.z * 0.72).normalized() * (1.0 - w)).normalized()


## A tool that touches `at` on a face that looks `out` (world).
func _tool_place(id: String, at: Vector3, out: Vector3, firm: bool) -> Transform3D:
	var c := _eye.basis
	var x: Vector3
	var y: Vector3
	var z: Vector3
	match id:
		"oil":                                              # the can stands beside the work, its spout comes from the right
			z = -(c.x * 0.86 + c.y * 0.34 + c.z * 0.38).normalized()
			y = (Vector3.UP + c.y * 0.4 - z * z.dot(Vector3.UP + c.y * 0.4)).normalized()
			x = y.cross(z)
		"cloth":
			y = out
			z = c * Vector3(0.45, -0.75, 0.4)
			z = (z - y * z.dot(y)).normalized()
			x = y.cross(z)
		_:
			y = _lean(0.45 if id == "brush" else (0.97 if firm else 0.72), out)
			x = c.x - y * y.dot(c.x)
			x = x.normalized() if x.length() > 0.05 else c.z
			z = x.cross(y)
	var b := Basis(x, y, z)
	if id == "driver" and pressing and amount.has(aim):
		b = b * Basis(Vector3.UP, TAU * 2.5 * float(amount[aim]) * (1.0 if now().get("do", "") == "undo" else -1.0))
	return Transform3D(b, at - b * (TIPS[id] as Vector3))


func _over_paper() -> bool:
	return book == null or book.covers(mouse) or mouse.x < 0.0


## The tool in use follows the pointer, the others lie on their tray.
func _carry_tools(delta: float) -> void:
	var c := _eye.basis
	_elbow = _elbow.lerp(VIEWS[view].get("elbow", ELBOW), 1.0 - exp(-delta * 7.0))
	var near := _target_now(aim) if aim != "" else {}
	if near.is_empty():
		_tip_out = c.z
		var p := _on_plane(_point_of(VIEWS[view]) + c.z * 0.035, c.z)
		_tip = p
	else:
		_tip_out = near["out"]
		if now().get("do", "") == "rub":
			var p := _on_plane(near["at"], near["out"])
			var off := p - (near["at"] as Vector3)
			_tip = (near["at"] as Vector3) + off.limit_length(float(near["r"]) * 1.7)
		else:
			_tip = near["at"]
	for id: String in stand.tools:
		var n := stand.tools[id] as Node3D
		if id != tool or leaving:
			var rest := stand.tool_rest(id)
			n.transform = n.transform.interpolate_with(rest, 1.0 - exp(-delta * 11.0)) if n.transform.origin.distance_to(rest.origin) > 0.002 else rest
			continue
		var want: Transform3D
		if _over_paper():
			var b := Basis(c.x, -0.5) * c
			want = Transform3D(b, _eye * REST_AT)
		else:
			var firm := pressing and not near.is_empty()
			want = _tool_place(id, _tip + _tip_out * (0.0 if firm else 0.014), _tip_out, firm)
		var rel := _eye.affine_inverse() * want
		_tool_now = _tool_now.interpolate_with(rel, 1.0 - exp(-delta * (34.0 if pressing else 17.0)))
		n.global_transform = _eye * _tool_now


## Called by PlayerHands: both gloves (they hang on the camera).
func place_hands(h: PlayerHands, delta: float) -> void:
	# until the eyes are at the drone its pieces are out of reach
	_far = not leaving and _eye.origin.distance_to((shot(view)[0] as Transform3D).origin) > STEP_CLOSER
	_place_right(h.right, delta)
	_place_left(h.left, delta)


## Moves a hand to `want` (world); when it takes up something else it glides over.
func _move_hand(h: PlayerHand, key: String, want: Transform3D, pose: String, elbow: Vector3, delta: float) -> void:
	var rel := _eye.affine_inverse() * want
	if not _hand.has(h):
		_hand[h] = {"key": key, "t": 0.0, "from": h.transform}
	var s: Dictionary = _hand[h]
	if s["key"] != key:
		s["key"] = key
		s["t"] = 0.0
		s["from"] = h.transform
	s["t"] = minf(1.0, float(s["t"]) + delta / 0.20)
	var k := smoothstep(0.0, 1.0, s["t"])
	h.transform = rel if k >= 1.0 else (s["from"] as Transform3D).interpolate_with(rel, k)
	h.set_pose(pose)
	h.aim_arm(elbow)


func _place_right(h: PlayerHand, delta: float) -> void:
	var elbow := _eye * _elbow
	if leaving or _far:
		_move_hand(h, "away", _eye * Transform3D(Basis.IDENTITY, Vector3(0.3, -0.6, -0.3)), "easy", elbow, delta)
		return
	if tool != "":
		var t := (stand.tools[tool] as Node3D).global_transform
		if tool == "cloth":                                     # under the fingers, so one sees what is wiped
			var back := elbow - t.origin
			back = (back - t.basis.y * back.dot(t.basis.y)).normalized()
			_move_hand(h, "tool cloth", PlayerHand.flat(false, t * Vector3(0, 0.017, 0) + back * 0.074, t.basis.y, elbow), "easy", elbow, delta)
		else:
			var g: Array = GRIPS[tool]
			_move_hand(h, "tool " + tool, PlayerHand.around(g[0], false, t * (g[1] as Vector3), t.basis * (g[2] as Vector3), elbow), g[0], elbow, delta)
		return
	var held := _carried()
	if held == "Link":
		var t := _link_place()
		_move_hand(h, "link", PlayerHand.around("pinch", false, t * Vector3(0, 0, 0.050), -t.basis.z, elbow), "pinch", elbow, delta)
	elif held != "":
		var g := _hold_of(held, false, elbow)
		_move_hand(h, "piece " + held, g[0], g[1], elbow, delta)
	elif _over_paper():
		_move_hand(h, "rest", _eye * Transform3D(Basis.from_euler(Vector3(0.35, 0.25, -0.5)), REST_AT), "easy", elbow, delta)
	else:
		var way := (_tip - elbow).normalized()
		var tip := _tip + _tip_out * (0.004 if pressing else 0.016)
		if _in_left() != "":                                    # over what the other hand holds it stays nearer to the eyes
			tip += (_eye.origin - tip).normalized() * OVER_LEFT
		_move_hand(h, "free", PlayerHand.pointing(false, tip, way, _eye.basis.y * 0.8 + _eye.basis.x * 0.5), "point", elbow, delta)


## What the right hand carries now.
func _carried() -> String:
	if plug != "":
		return plug
	for id: String in _fly:
		if not (id as String).begins_with("Screw"):
			return id
	if now().get("do", "") == "fit":
		for id: String in amount:
			return id
	if done.has("wait"):
		return done["wait"]
	if now().get("do", "") == "turn" and pressing and aim == "EyeLens":
		return "EyeLens"
	return ""


## Where a hand holds a piece: small ones between the fingertips, large ones
## with the flat hand on the side that is nearest to the elbow.
func _hold_of(id: String, is_left: bool, elbow: Vector3) -> Array:
	var mi := _mesh_of(id)
	var box := mi.get_aabb()
	var t := mi.global_transform
	var c := t * box.get_center()
	var size := box.size
	var big := maxf(size.x, maxf(size.y, size.z))
	if id == "EyeLens" or id == "JetBLGrill" or id == "DroneLatch":
		# a ring or a lever: by its rim, on the elbow's side
		var axis := t.basis.z.normalized()
		var to := elbow - c
		to = (to - axis * to.dot(axis)).normalized()
		var r := 0.028 if id == "EyeLens" else (0.070 if id == "JetBLGrill" else 0.030)
		if id == "EyeLens":
			to = to.rotated(axis, deg_to_rad(_angle) * 0.35)
		return [PlayerHand.around("pinch", is_left, c + to * r, (-to * 0.75 - _eye.basis.z * 0.66).normalized(), elbow), "pinch"]
	if big < 0.075:
		var way := (c - elbow).normalized()
		return [PlayerHand.around("pinch", is_left, c - way * 0.004, (way - _eye.basis.y * 0.2).normalized(), elbow), "pinch"]
	if is_left:                                                 # it lies on the open palm
		var low := INF
		for i in 8:
			low = minf(low, (t * box.get_endpoint(i) - c).dot(_eye.basis.y))
		var at := c + _eye.basis.y * maxf(low * 0.72, -0.11)
		return [PlayerHand.flat(true, at, -_eye.basis.y * 0.86 + _eye.basis.z * 0.5, elbow), "cup"]
	var best := -INF
	var face := Vector3.ZERO
	for n: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var w := (t.basis * n).normalized()
		var k := w.dot((_eye.basis.x * 0.8 + _eye.basis.z * 0.35 - _eye.basis.y * 0.1).normalized())
		if k > best:
			best = k
			face = n
	return [PlayerHand.flat(is_left, t * (box.get_center() + face * size * 0.5), t.basis * face, elbow), "easy"]


## The free end of the computer's cable on its way (world).
func _link_place() -> Transform3D:
	var f: Dictionary = _fly["Link"]
	var k: float = 0.5 - 0.5 * cos(PI * float(f["t"]))
	return _bow(_hook(), _port(), k if f["to"] == "port" else 1.0 - k)


## The piece that lies in the left hand.
func _in_left() -> String:
	for id: String in _where:
		if _where[id] == "park" and not _fly.has(id) and not amount.has(id):
			return id
	return ""


func _place_left(h: PlayerHand, delta: float) -> void:
	var elbow := _eye * Vector3(-ELBOW.x, ELBOW.y, ELBOW.z)
	if not leaving and not _far:
		var held := _in_left()
		if held != "":
			var g := _hold_of(held, true, elbow)
			_move_hand(h, "hold " + held, g[0], g[1], elbow, delta)
			return
		var screws := false
		for id: String in _where:
			screws = screws or _where[id] == "palm"
		for id: String in _fly:
			screws = screws or _fly[id]["to"] in ["palm", "hole"]
		if screws or now().get("do", "") == "undo" and not amount.is_empty():
			var b := Basis.from_euler(Vector3(0.55, -0.35, PI + 0.25))
			_move_hand(h, "palm", _eye * Transform3D(b, PALM_AT), "cup", elbow, delta)
			return
	_move_hand(h, "away", _eye * Transform3D(Basis.from_euler(Vector3(0.3, -0.2, 0.6)), LEFT_AWAY), "easy", elbow, delta)


# --- what comes off ---------------------------------------------------------------------------------------

## Grit from the brush, oil from the can: a few soft specks that fall.
func _dust(amount_of: int, colour: Color, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = amount_of
	p.lifetime = 0.9
	p.explosiveness = 0.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size * 0.6
	p.direction = Vector3.DOWN
	p.spread = 55.0
	p.gravity = Vector3(0, -0.55, 0)
	p.initial_velocity_min = 0.04
	p.initial_velocity_max = 0.22
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.1, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = fade
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = soft
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.albedo_texture = disc
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.roughness = 1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
