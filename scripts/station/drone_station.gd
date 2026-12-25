class_name DroneStation
extends Node3D
## Flying the drone from the console at the left window: down through the floor
## on its lift, out of the hatch, round the boulders, and home with whatever
## the claws brought in.
##
## The mouse is where the drone looks, W flies there. The left button, held,
## lets the claws take the stone in front; the right button sends the scanner's
## ring out. V changes between behind the drone and its own eye, Q brings it
## home by itself. Nothing is lost out there: an empty battery, a full cage or
## a hard knock only end the trip.

signal closed
signal stone_caught(info: Dictionary)
signal stone_held(info: Dictionary)
signal said(what: String)                       # something the pilot should know

enum Mode { OFF, LAUNCH, FLY, HOME, DOCK, LEAVE }

const LAUNCH_IN := 2.1                          # seconds the lift goes down, seen from inside
const SIT_IN := 1.95                            # of them the pilot needs to the seat and the sticks
const GET_UP := 1.30                            # so long before the drone is back up the pilot leaves them
const LAUNCH_OUT := 2.3                         # out of the hatch until the player has it
const DOCK_OUT := 1.5
const DOCK_IN := 1.9
const GLIDE := 0.7
const HATCH := Vector3(-3.6, -1.46, -4.4)       # the drone in the open way out, still under the floor
const HOME := BeltField.HOME                    # in front of it
const GATE := Vector3(-0.84, -1.46, -4.4)       # in the way in, beside the other
const DOOR := Vector3(-0.84, -1.6, -7.2)        # and in front of that
const OVER_GROUND := 2.2                        # as low as it comes home by itself
const OVER_SHIP := 2.4                          # and this far over the roof when the ship is in the way
const ROOM_ROUND := DroneModel.LENGTH + 0.35    # it wants so much room on the way home
const SLOW := 1.2                               # m/s: whoever hovers before the hatch wants in
const BOOST := 1.7
const BOOST_COST := 2.3
const IDLE_COST := 0.5
const SCAN_COST := 0.015                        # of a full battery
const SCAN_WAIT := 2.2
const EASE := Vector2(0.42, 0.62)               # seconds to reach a speed, to come to rest
const TURN_EASE := 0.13
const SENSITIVITY := 0.0019
const PITCH_MAX := 78.0
const GRAB_REACH := 2.7                         # a stone this close can be taken
const GRAB_EASE := 0.16                         # seconds: it comes to a stone without swinging past
const CARRY := 1.0                              # seconds from the claws into the cage
const LAUNCH_CELL := 0.3
const LOW_CELL := 0.25
const SIGNAL := BeltField.REACH
const CHASE := Vector3(0.0, 0.92, 2.75)         # behind and above the drone
const TILT := -0.42                             # the picture looks this far under the way ahead: the drone stays clear of the plate
const SIGHT := 9.0                              # metres ahead: where the claws are drawn while nothing is near
const CLOSE := Vector3(0.78, 0.92, 1.15)        # nearer when a stone is close by
const BESIDE := Vector3(1.22, 0.62, -0.10)      # beside it while the claws work
const NEAR_BY := 0.42                           # how far it comes round for a stone that is only close
const LOOK_OUT := Vector3(0, 1.3, -10.0)       # from the stand: out of the window
const FOV := 62.0
const EYE_FOV := 74.0
const EYE_AT := Vector3(0, 0.134, -0.225)
const EYE_OVER := Vector3(0, 0.20, -0.36)       # while the claws work the eye leans out over them
const EYE_DOWN := 84.0                          # degrees

var state: GameState
var room: WorkshopRoom
var stand: DroneStand
var pilot: PilotPlace                           # the player's figure at the desk
var mode := Mode.OFF
var model: DroneModel
var belt: BeltField
var hull: ShipHull:
	get: return room.outside.hull
var hud: DroneHud
var sun: DirectionalLight3D:
	get: return room.outside.sun
var own_eye := false                            # V: through the drone's eye
var on_escape := Callable()                     # what Esc does out there
var on_map := Callable()                        # and M
var still := false                              # everything stands where it is: a page lies over the flight
# where it is and what it does
var at := HOME
var vel := Vector3.ZERO
var yaw := 0.0                                  # where the pilot looks (radians)
var pitch := 0.0
var facing := Vector2.ZERO                      # where the drone points: follows (yaw, pitch)
var wish := Vector3.ZERO                        # keys: right, up, back
var boost := false
var pressing := false                           # the left button is down
var numbers := {}
var cage: Array[Dictionary] = []                # the stones on board
var aim := {}                                   # the stone the claws could take
var mark := {}                                  # the stone picked on the map: the compass points to it
var grab := 0.0                                 # 0 .. 1 while they close
var noise := 0.0                                # 0 .. 1: how weak the signal is
var knock := 0.0                                # 0 .. 1 just after a bump
var guide := -1                                 # step of the first flight, -1 when known
var push := Vector3.ZERO                        # what the jets do now (the drone's own axes)
var _t := 0.0
var _clock := 0.0
var _scan_wait := 0.0
var _coming := {}                               # a stone on its way into the cage: {stone, t, from}
var _from := Transform3D.IDENTITY
var _from_fov := 60.0
var _back := 1.0                                # how much of the way to the camera is free
var _near := 0.0                                # 0 behind, 1 beside the drone (claws at work)
var _side := 1.0                                # which side: 1 right, -1 left
var _shake := 0.0
var _roll := 0.0
var _cut := false
var _let_go := false                            # on the way home: the flying keys have been up since
var _path := Vector3.ZERO
var _flown := 0.0
var _seen_low := false
var _mark_near := false
var _map_seen := false                          # the map was open on this flight
var _boxes: Array[AABB] = []                    # what is solid out there: first the ship's parts,
var _of_ship := 0                               # so many of them, then what stands round it
var _jets: AudioStreamPlayer


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "DroneStation"
	stand = DroneStand.new()
	add_child(stand)
	stand.setup(room, state)
	room.hangar.lift_tile(DroneStand.HALL)
	for b in stand.bodies:
		var box := (b.get_child(0) as CollisionShape3D)
		var size: Vector3 = Vector3(DroneStand.RADIUS * 2.0, (box.shape as CylinderShape3D).height, DroneStand.RADIUS * 2.0) if box.shape is CylinderShape3D else (box.shape as BoxShape3D).size
		room.blockers["%s/Box0" % b.name] = AABB(stand.position + box.position - size / 2.0, size)
	_jets = AudioStreamPlayer.new()
	_jets.name = "Jets"
	_jets.bus = &"Efekt" if AudioServer.get_bus_index(&"Efekt") >= 0 else &"Master"
	_jets.stream = RoomSound.looped("jets")
	_jets.volume_db = -50.0
	add_child(_jets)


func is_open() -> bool:
	return mode != Mode.OFF


func is_flying() -> bool:
	return mode == Mode.FLY or mode == Mode.HOME


func drone() -> Dictionary:
	return state.drones[0]


## Why the drone stays on its stand now, or "".
func refusal() -> String:
	if state.bin_room() <= 0:
		return "Kutu dolu, hepsi alet bekliyor. Kutuya bakıp birini bırak." if state.is_blocked() else "Cevher kutusu dolu. Önce tezgâha."
	if float(drone()["cell"]) < LAUNCH_CELL:
		return "Dronun pili doluyor. Biraz bekle."
	return ""


# --- out ------------------------------------------------------------------------------------

func enter() -> void:
	if mode != Mode.OFF or refusal() != "":
		return
	room.player.set_busy(true)
	if room.player.body != null:
		pilot = PilotPlace.new(room.player.body, room.props)
		pilot.come(room.player.position, SIT_IN)
		room.player.led = true
	mode = Mode.LAUNCH
	_t = 0.0
	_cut = false
	_from = room.camera.transform
	_from_fov = room.camera.fov
	numbers = DroneData.numbers(drone()["parts"], drone()["fault"])
	numbers["cage"] = mini(numbers["cage"], state.bin_room())
	cage.clear()
	aim = {}
	grab = 0.0
	_coming = {}
	guide = -1 if state.has_flag("flown") else 0
	state.drone_out = true
	state.on_board = 0
	state.aboard = cage
	stand.screen.way = "Kapağa iniyor"
	UiSounds.play("lift")


## The cut: from the hall to the hatch outside.
func _go_out() -> void:
	_cut = true
	if pilot != null:
		pilot.settle()
	stand.away = 0.0
	stand.screen.way = ""
	model = stand.release()
	model.visible = true
	add_child(model)
	model.set_layers(BeltField.LAYER)
	model.set_burning(true)
	model.set_headlight(true)
	room.outside.build()
	_boxes = hull.boxes()
	_of_ship = _boxes.size()
	_boxes.append_array(room.hangar.space.moon.boxes())
	if belt == null:
		var infos: Array = []
		for i in BeltField.STONES:
			infos.append(state.roll_geode())
		infos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["grams"] < b["grams"])      # the heavy ones lie farther out
		var due := StoryData.next_memory(state)
		if due != "":
			infos[randi_range(5, 9)] = {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": due}
			state.hum_out = true
		belt = BeltField.new()
		add_child(belt)
		belt.others = room.hangar.space.moon.scanned()
		belt.solid = _boxes
		belt.build(state.zone, infos)
		belt.found.connect(_on_found)
	_show_outside(true)
	at = HATCH
	vel = Vector3.ZERO
	yaw = 0.0
	pitch = 0.0
	facing = Vector2.ZERO
	_back = 1.0
	_near = 0.0
	_flown = 0.0
	_seen_low = false
	_map_seen = false


## Swaps what the camera sees and which lamps burn.
func _show_outside(on: bool) -> void:
	room.outside.show_outside(on, [model])
	model.headlight.light_cull_mask = BeltField.LAYER
	belt.visible = on


## The pilot has the drone.
func _take_over() -> void:
	mode = Mode.FLY
	_new_hud()
	_set_mouse(true)


func _new_hud() -> void:
	hud = DroneHud.new()
	add_child(hud)
	hud.setup(self)
	if guide >= 0:
		hud.guide(guide)


## The text size changed under way.
func renew_hud() -> void:
	if hud != null:
		hud.free()
		_new_hud()
		hud.visible = not still


## Esc: the drone, the stones around it and its battery wait until the page
## over them is shut.
func set_still(on: bool) -> void:
	if still == on or not is_open():
		return
	still = on
	pressing = false
	_let_go = false
	_jets.stream_paused = on
	if hud != null:
		hud.visible = not on
		hud.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	_set_mouse(not on and is_flying())


func _set_mouse(captured: bool) -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


# --- home -------------------------------------------------------------------------------------

## The stone the pilot picked on the map ({}: none).
func set_mark(s: Dictionary) -> void:
	mark = s
	_mark_near = false


## Said once: the marked stone nobody scanned yet is somewhere here.
func _watch_mark() -> void:
	if _mark_near or mark.is_empty() or mark["known"] or hud == null or at.distance_to(BeltField.place(mark)) > 12.0:
		return
	_mark_near = true
	hud.tell("İşaretlediğin taş bu civarda. Tara.")


## Q: the drone finds its way back. Pressed again, the rest of the way is skipped.
func call_home(why := "") -> void:
	if mode == Mode.FLY:
		mode = Mode.HOME
		pressing = false
		_let_go = false
		_drop_grab()
		if hud != null:
			hud.tell(why if why != "" else "Dron eve dönüyor.")
	elif mode == Mode.HOME and why == "":
		_dock()


func _dock() -> void:
	mode = Mode.DOCK
	_t = 0.0
	_cut = false
	_path = at if at.distance_to(DOOR) < 9.0 else DOOR + Vector3(0.5, 0.4, -5.0)
	_drop_grab()
	_set_mouse(false)
	if hud != null:
		hud.visible = false            # (it must not draw again once the stones are gone)
		hud.queue_free()
		hud = null


## The cut back into the hall; the lift comes up with the drone.
func _come_in() -> void:
	_cut = true
	remove_child(model)
	model.set_burning(false)
	model.set_headlight(false)
	model.set_layers(1)
	model.set_arms(0.0)
	stand.receive(model)
	stand.screen.way = "Geri geldi"
	_show_outside(false)
	belt.queue_free()
	belt = null
	mark = {}
	UiSounds.play("lift")


## Everything the claws brought goes into the ore bin.
func _unload() -> void:
	state.hum_out = false
	for info in cage:
		if state.caught(info):
			stone_caught.emit(info)
	if not cage.is_empty():
		UiSounds.play("unload")
	cage.clear()
	model.clear_cargo()
	model = null
	stand.screen.way = ""
	state.landed()


# --- every frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if still:
		return
	if is_flying() and hud != null:
		wish = Vector3(Input.get_axis("move_left", "move_right"), Input.get_axis("drone_down", "drone_up"), Input.get_axis("move_forward", "move_back"))
		boost = Input.is_action_pressed("sprint")
	step(delta)


## One moment (called every frame, or by the tests with `wish` set).
func step(delta: float) -> void:
	_clock += delta
	match mode:
		Mode.OFF:
			return
		Mode.LAUNCH:
			_launch(delta)
		Mode.FLY:
			_fly(delta)
		Mode.HOME:
			_fly_home(delta)
		Mode.DOCK:
			_docking(delta)
		Mode.LEAVE:
			_t = minf(1.0, _t + delta / GLIDE)
			var k := 0.5 - 0.5 * cos(PI * _t)
			_camera(_blend(_from, room.player.eye_transform(), k), lerpf(_from_fov, room.player.view_fov(), k))
			if _t >= 1.0:
				mode = Mode.OFF
				_pilot_is_back()
				room.player.set_busy(false)
				closed.emit()
	if belt != null:
		belt.step(delta, vel)
	if pilot != null:                                   # it keeps an eye on the drone
		pilot.step(minf(delta, 0.05), at if belt != null else stand.position + LOOK_OUT)
	_hum(delta)


## The figure stands where the player stands again.
func _pilot_is_back() -> void:
	if pilot == null:
		return
	pilot.leave()
	pilot = null
	room.player.facing = room.player.body.heading
	room.player.led = false


## The jets as the pilot hears them: louder and higher the harder they work.
func _hum(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or _jets.stream == null:
		return
	var out := belt != null
	if out and not _jets.playing:
		_jets.play()
	var work := clampf(push.length(), 0.0, 1.3) if out else 0.0
	_jets.volume_db = move_toward(_jets.volume_db, lerpf(-24.0, -11.0, work / 1.3) if out else -60.0, delta * (30.0 if out else 90.0))
	_jets.pitch_scale = lerpf(_jets.pitch_scale, (0.86 + 0.34 * work + (0.12 if boost and work > 0.3 else 0.0)) * (0.82 if drone()["fault"] == "jet" else 1.0), 1.0 - exp(-delta * 5.0))
	if not out and _jets.volume_db < -55.0:
		_jets.stop()


static func _blend(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), k)), a.origin.lerp(b.origin, k))


static func _look(from: Vector3, to: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(to - from, Vector3.UP), from)


func _camera(t: Transform3D, fov: float) -> void:
	if _shake > 0.0:
		var s := _shake * _shake * 0.05
		t.origin += t.basis * Vector3(sin(_clock * 71.0) * s, cos(_clock * 57.0) * s, 0)
		t.basis = t.basis.rotated(t.basis.z, sin(_clock * 63.0) * s * 0.7)
	room.camera.transform = t
	room.camera.fov = fov


func _launch(delta: float) -> void:
	_t += delta
	if not _cut:
		var k := clampf(_t / LAUNCH_IN, 0.0, 1.0)
		var watch := stand.watch_from()
		var in_k := smoothstep(0.0, 0.55, k)
		var here := _look(watch, stand.global_position + Vector3(0, lerpf(1.0, 0.25, smoothstep(0.35, 1.0, k)), 0))
		_camera(_blend(_from, here, in_k), lerpf(_from_fov, 52.0, in_k))
		stand.lower(maxf(smoothstep(0.0, 1.0, stand.away), smoothstep(0.30, 1.0, k)))    # it may be out already, on its own
		if k < 1.0:
			return
		_t = 0.0
		_go_out()                                                       # the next picture is already from outside
	var k := clampf(_t / LAUNCH_OUT, 0.0, 1.0)
	hull.open_flap(smoothstep(0.0, 0.30, k))
	var out := smoothstep(0.22, 1.0, k)
	var goal := HOME + Vector3(0, 0.25, -4.5)
	var before := at
	at = HATCH.lerp(HOME, minf(1.0, out * 2.0)).lerp(goal, maxf(0.0, out * 2.0 - 1.0))
	vel = (at - before) / maxf(delta, 0.001)
	_show_model(delta, Vector3(0, 0.1, -0.9))
	# from beside the hatch round behind the drone
	var side := _look(Vector3(-0.2, -2.7, -10.6), at + Vector3(0, 0.1, 0))
	var swing := smoothstep(0.42, 1.0, k)
	_camera(_blend(side, _chase_view(delta), swing), lerpf(50.0, FOV, swing))
	if k >= 1.0:
		hull.open_flap(0.0)
		_take_over()


func _docking(delta: float) -> void:
	_t += delta
	if not _cut:
		var k := clampf(_t / DOCK_OUT, 0.0, 1.0)
		hull.open_gate(smoothstep(0.0, 0.35, k))
		var before := at
		var on := smoothstep(0.0, 1.0, k)
		at = _path.lerp(DOOR, minf(1.0, on * 1.7)).lerp(GATE, clampf(on * 2.4 - 1.4, 0.0, 1.0))
		vel = (at - before) / maxf(delta, 0.001)
		yaw = lerp_angle(yaw, PI, 1.0 - exp(-delta * 7.0))
		pitch = lerpf(pitch, 0.0, 1.0 - exp(-delta * 7.0))
		_show_model(delta, Vector3(0, 0.0, -0.4))
		_camera(_look(Vector3(1.9, -0.6, -11.8).lerp(Vector3(1.4, -0.8, -10.4), k), at.lerp(GATE, 0.45)), 48.0)
		if k < 1.0:
			return
		_t = 0.0
		hull.open_gate(0.0)
		_come_in()
	if pilot != null and pilot.state == PilotPlace.SITS and _t > DOCK_IN - GET_UP:
		pilot.go(GET_UP + GLIDE - 0.05)
	var k := clampf(_t / DOCK_IN, 0.0, 1.0)
	stand.lower(1.0 - smoothstep(0.0, 0.75, k))
	_camera(_look(stand.watch_from(), stand.global_position + Vector3(0, lerpf(0.25, 1.0, smoothstep(0.0, 0.8, k)), 0)), 52.0)
	if k >= 1.0:
		_unload()
		mode = Mode.LEAVE
		_t = 0.0
		_from = room.camera.transform
		_from_fov = room.camera.fov


# --- flying -------------------------------------------------------------------------------------------

func _view() -> Basis:
	return Basis.from_euler(Vector3(pitch, yaw, 0))


func _fly(delta: float) -> void:
	var b := _view()
	var dir := (b * Vector3(wish.x, 0, wish.z) + Vector3.UP * wish.y).limit_length(1.0)
	var fast := boost and dir.length() > 0.1
	var top := top_speed() * (BOOST if fast else 1.0)
	var want := dir * top
	want -= b.x * float(numbers["pull"]) * 0.26 * want.length()        # a choked jet drags to one side
	aim = belt.stone_near(at, -b.z, GRAB_REACH) if _coming.is_empty() and cage.size() < int(numbers["cage"]) else {}
	var ease := EASE.x if dir.length() > 0.05 else EASE.y
	if pressing and not aim.is_empty():
		want = _reach_for(aim, delta)
		ease = GRAB_EASE
	elif grab > 0.0:
		_drop_grab()
	_steer(want, ease, delta)
	_use_cell(dir.length(), fast, delta)
	_flown += delta
	_show_model(delta, _model_thrust(want, top))
	_bring_in(delta)
	_camera(_eye_view(delta) if own_eye else _chase_view(delta), move_toward(room.camera.fov, (EYE_FOV if own_eye else FOV) + (5.0 if fast else 0.0), delta * 40.0))
	_scan_wait = maxf(0.0, _scan_wait - delta)
	_teach()
	_watch_mark()
	if _flown > 6.0 and (vel.dot(Vector3.BACK) > 0.0 or vel.length() < SLOW) and at.distance_to(Geometry3D.get_closest_point_to_segment(at, HOME, DOOR)) < 2.6:
		_dock()                                                        # before either hatch: it goes round to the right one


func top_speed() -> float:
	return float(numbers["speed"]) * (1.0 - float(numbers["heavy"]) * cage.size())


func _steer(want: Vector3, ease: float, delta: float) -> void:
	vel = vel.lerp(want, 1.0 - exp(-delta / ease))
	var far := at.distance_to(HOME)
	noise = clampf((far - SIGNAL + 14.0) / 14.0, 0.0, 1.0)
	if far > SIGNAL:                                                    # the signal holds it back, softly
		vel += (HOME - at).normalized() * (far - SIGNAL) * 4.0 * delta
	var steps := maxi(1, ceili(vel.length() * delta / 0.2))
	for i in steps:
		var free := at
		at += vel * delta / steps
		if not _touch():                                   # wedged in a dip: no further that way
			at = free
			vel *= 0.4
	knock = maxf(0.0, knock - delta * 1.6)
	_shake = maxf(0.0, _shake - delta * 2.2)


## Ground, boulders and the ship push the drone off; a hard knock wears it.
## False when there is no room for it here.
func _touch() -> bool:
	for i in 4:                                       # out of one boulder may be into the next
		var hit := belt.near(at, DroneModel.LENGTH + 0.1)
		if hit.is_empty() or float(hit["d"]) >= DroneModel.LENGTH - 0.01:
			break
		_push(hit["n"], DroneModel.LENGTH - float(hit["d"]))
	for box in _boxes:
		var b := box.grow(DroneModel.LENGTH)
		if not b.has_point(at):
			continue
		var c := b.get_center()
		var rel := at - c
		var room_left := b.size / 2.0 - rel.abs()
		var axis := room_left.min_axis_index()
		var n := Vector3.ZERO
		n[axis] = signf(rel[axis]) if rel[axis] != 0.0 else 1.0
		_push(n, room_left[axis])
	var left := belt.near(at, DroneModel.LENGTH)
	return left.is_empty() or float(left["d"]) > DroneModel.LENGTH * 0.88


func _push(n: Vector3, by: float) -> void:
	at += n * by
	var into := -vel.dot(n)
	if into <= 0.0:
		return
	vel += n * into * 1.3
	if into > 2.4 and mode == Mode.FLY:
		knock = 1.0
		_shake = clampf(into / 9.0, 0.3, 1.0)
		UiSounds.play("bump")
		if state.wear_drone(0, DroneData.WEAR_BUMP * clampf(into / 6.0, 0.4, 1.6)) != "":
			_broke()


func _use_cell(work: float, fast: bool, delta: float) -> void:
	var d := drone()
	var share := (BOOST_COST if fast else lerpf(IDLE_COST, 1.0, work)) / float(numbers["battery"])
	d["cell"] = maxf(0.0, float(d["cell"]) - share * delta)
	model.set_charge(d["cell"])
	if d["cell"] < LOW_CELL and not _seen_low:
		_seen_low = true
		if hud != null:
			hud.tell("Pil azaldı. %s dronu eve getirir." % KeyMap.name_of("leave_bench"))
		UiSounds.play("low_cell")
	if d["cell"] <= 0.0 and mode == Mode.FLY:
		call_home("Pil bitti. Dron yavaş yavaş eve dönüyor.")
	elif state.wear_drone(0, DroneData.WEAR_FLYING * delta) != "":
		_broke()


## Something came loose out here: the drone limps on.
func _broke() -> void:
	var kind: String = drone()["fault"]
	numbers = DroneData.numbers(drone()["parts"], kind)
	numbers["cage"] = maxi(cage.size(), mini(numbers["cage"], state.bin_room()))
	model.show_fault(kind)
	UiSounds.play("fault")
	if hud != null:
		hud.tell("Bir şey bozuldu. %s" % DroneData.FAULTS[kind]["sign"])


func _model_thrust(want: Vector3, top: float) -> Vector3:
	var push := (want - vel) / maxf(top, 1.0) * 0.9 + want / maxf(top, 1.0) * 0.55
	return push * Basis.from_euler(Vector3(facing.y, facing.x, 0))


## The hull follows the pilot's look and leans into its turns.
func _show_model(delta: float, thrust: Vector3) -> void:
	push = thrust
	var k := 1.0 - exp(-delta / TURN_EASE)
	var before := facing.x
	facing.x = lerp_angle(facing.x, yaw, k)
	facing.y = lerpf(facing.y, pitch, k)
	var turn := wrapf(facing.x - before, -PI, PI) / maxf(delta, 0.001)
	var b := Basis.from_euler(Vector3(facing.y, facing.x, 0))
	_roll = lerpf(_roll, clampf(turn * 0.22 - (vel * b).x * 0.045, -0.6, 0.6), 1.0 - exp(-delta * 6.0))
	model.transform = Transform3D(b, at)
	model.hull.rotation = Vector3(0.10 * clampf(thrust.z, -1.0, 1.0) + 0.012 * sin(_clock * 1.7), 0, _roll)
	model.hull.position = Vector3(0, 0.012 * sin(_clock * 1.3), 0)
	model.drive(thrust, clampf(turn * 0.35, -1.0, 1.0))
	model.look(clampf(wrapf(yaw - facing.x, -PI, PI) * 60.0, -60.0, 60.0), clampf((pitch - facing.y) * 40.0, -15.0, 15.0))
	_aim_lamp(delta, b)


## The lamp in the nose dims in front of a wall, and follows the claws down to
## the stone they reach for.
func _aim_lamp(delta: float, b: Basis) -> void:
	if belt == null:
		return
	var ahead := belt.clear_way(at, at - b.z * 9.0, 0.15) * 9.0
	var k := 1.0 - exp(-delta * 6.0)
	model.headlight.light_energy = lerpf(model.headlight.light_energy, lerpf(1.5, 9.0, smoothstep(0.6, 7.0, ahead)), k)
	model.headlight.rotation_degrees.x = lerpf(model.headlight.rotation_degrees.x, -4.0 - 36.0 * _near, k)
	model.light_claws(0.0 if own_eye else at_work(), _side)


# --- the cameras ------------------------------------------------------------------------------------------

func _chase_view(delta: float) -> Transform3D:
	var b := _view()
	var pivot := at + Vector3(0, 0.18, 0)
	var far := INF if aim.is_empty() else at.distance_to(aim["at"])
	if _near == 0.0 and far < 1.7:                       # it goes round on the side with more room
		_side = 1.0 if belt.clear_way(pivot, pivot + b * BESIDE, 0.22) >= belt.clear_way(pivot, pivot + b * (BESIDE * Vector3(-1, 1, 1)), 0.22) else -1.0
	var n := _watch_claws(1.0 if pressing and far < 1.3 else (NEAR_BY if far < 1.7 else 0.0), delta)
	var off := CHASE.lerp(CLOSE, n).lerp(CLOSE.lerp(BESIDE, n), n)
	var way := b * (off * Vector3(_side, 1, 1))
	var free := 1.0 if belt == null else minf(belt.clear_way(pivot, pivot + way, 0.22), _clear_of_ship(pivot, pivot + way))
	_back = minf(_back, free) if free < _back else move_toward(_back, free, delta * 1.4)
	var from := pivot + way * maxf(_back, 0.12) - vel * 0.03
	var goal := at + b * Vector3(0, TILT, -5.0).lerp(Vector3(0, -0.24, -0.34), n)
	return Transform3D(Basis.looking_at(goal - from, b.y), from)


## How far one sees from `a` toward `b` before the ship is in the way (0 .. 1).
func _clear_of_ship(a: Vector3, b: Vector3) -> float:
	var free := 1.0
	for box in _boxes:
		var hit: Variant = box.grow(0.25).intersects_segment(a, b)
		if hit != null:
			free = minf(free, a.distance_to(hit) / a.distance_to(b))
	return free


## 0 .. 1 while the picture shows the claws at work: the marks on the glass make room.
func at_work() -> float:
	return clampf((_near - NEAR_BY) / (1.0 - NEAR_BY), 0.0, 1.0)


## Where the drone goes when W is held: a point ahead of its nose.
func sight() -> Vector3:
	return at + _view() * Vector3(0, 0, -SIGHT)


## Through the drone's eye. It looks down at its own claws while they work.
func _eye_view(delta: float) -> Transform3D:
	var b := _view()
	var n := _watch_claws(1.0 if not aim.is_empty() and pressing and at.distance_to(aim["at"]) < 1.1 else 0.0, delta)
	return Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-EYE_DOWN * n)), at + b * EYE_AT.lerp(EYE_OVER, n))


## How far the picture has come to the claws: 0 to 1. It stays there until the
## stone lies in the cage.
func _watch_claws(goal: float, delta: float) -> float:
	_near = move_toward(_near, goal if _coming.is_empty() else 1.0, delta * 1.8)
	return smoothstep(0.0, 1.0, _near)


# --- the claws ----------------------------------------------------------------------------------------------

## Steers the drone so the stone comes to lie between its claws, itself square
## to what the stone lies on. The pilot's look is led there as well.
func _reach_for(s: Dictionary, delta: float) -> Vector3:
	var stone: Vector3 = s["at"]
	var out := (at - stone).normalized()
	var ground := belt.near(stone, 1.0)
	if not ground.is_empty() and out.dot(ground["n"]) < 0.84:
		out = out.slerp(ground["n"], 0.55).normalized()
	var turn := atan2(out.x, out.z) if Vector2(out.x, out.z).length() > 0.12 else yaw
	var lift := clampf(asin(clampf(-out.y, -1.0, 1.0)) + atan2(-DroneModel.MOUTH.y, -DroneModel.MOUTH.z), -1.3, 1.3)
	var place := stone - Basis.from_euler(Vector3(lift, turn, 0)) * DroneModel.MOUTH
	yaw = lerp_angle(yaw, turn, 1.0 - exp(-delta * 6.0))
	pitch = lerpf(pitch, lift, 1.0 - exp(-delta * 6.0))
	var gap := place - at
	if gap.length() < 0.16:
		if grab == 0.0:
			UiSounds.play("claws")
		model.feel(s["node"])
		grab += delta / float(numbers["grab"])
		if grab >= 1.0:
			_take(s)
			return Vector3.ZERO
	return gap.limit_length(1.0) * 4.2


func _drop_grab() -> void:
	grab = 0.0


## The claws have it: it goes into the cage.
func _take(s: Dictionary) -> void:
	grab = 0.0
	pressing = false
	aim = {}
	s["taken"] = true
	belt.remove(s)
	if is_same(s, mark):
		mark = {}
	_coming = {"stone": s, "t": 0.0, "from": model.hull.global_transform.affine_inverse() * (s["node"] as Node3D).global_transform}
	var node := s["node"] as Node3D
	node.get_parent().remove_child(node)
	model.hull.add_child(node)
	node.transform = _coming["from"]
	(s["glow"] as ShaderMaterial).set_shader_parameter("power", 0.0)
	UiSounds.play("grab")
	vel += (at - (s["at"] as Vector3)).normalized() * 0.9                # it pulls the stone off


func _bring_in(delta: float) -> void:
	if not _coming.is_empty():
		_coming["t"] = float(_coming["t"]) + delta / CARRY
		var k := minf(1.0, _coming["t"])
		var node := _coming["stone"]["node"] as Node3D
		var a: Transform3D = _coming["from"]
		var p := model.hand_over(k, model.cargo_place(cage.size()), a.origin - DroneModel.MOUTH)
		var small := lerpf(1.0, DroneModel.STONE * 0.97 / float(_coming["stone"]["r"]), smoothstep(0.5, 1.0, k))
		node.transform = Transform3D(a.basis.orthonormalized().scaled(Vector3.ONE * small), p)
		if k >= 1.0:
			var info: Dictionary = _coming["stone"]["info"]
			model.add_cargo(node)
			cage.append(info)
			state.on_board = cage.size()
			_coming = {}
			UiSounds.play("cage")
			stone_held.emit(info)
			if hud != null:
				hud.caught(info)
				if cage.size() >= int(numbers["cage"]):
					hud.tell(("Kutuda bu kadar yer var. %s ile dön." if state.bin_room() <= cage.size() else "Sepet doldu. %s ile dön.") % KeyMap.name_of("leave_bench"))
	else:
		model.reach(move_toward(model.open, 0.0 if aim.is_empty() else 1.0, delta * 2.6), smoothstep(0.15, 0.85, grab))


# --- the scanner ------------------------------------------------------------------------------------------------

func scan() -> void:
	if mode != Mode.FLY or _scan_wait > 0.0 or belt.is_scanning():
		return
	if float(numbers["scan"]) <= 0.0:
		UiSounds.play("deny")
		hud.tell("Tarayıcıdan ses yok. Bir kablo çıkmış olabilir.")
		return
	_scan_wait = SCAN_WAIT
	drone()["cell"] = maxf(0.0, float(drone()["cell"]) - SCAN_COST)
	belt.start_scan(at + _view() * EYE_AT, numbers["scan"], numbers["shown"])
	hud.scanned()
	UiSounds.play("scan")


## 0 .. 1: how far the scanner is with catching its breath.
func scan_ready() -> float:
	return 1.0 - clampf(_scan_wait / SCAN_WAIT, 0.0, 1.0)


func _on_found(s: Dictionary) -> void:
	if hud != null:
		hud.found(s)


# --- the way home by itself ----------------------------------------------------------------------------------------

func _fly_home(delta: float) -> void:
	# the pilot takes it back with a new push; the key held while pressing Q is none
	_let_go = _let_go or wish.length() < 0.2
	if _let_go and wish.length() > 0.5 and float(drone()["cell"]) > 0.0:
		mode = Mode.FLY
		return
	var goal := DOOR + Vector3(0, 0.3, -6.0)
	var left := goal - at
	if left.length() < 1.6:
		_dock()
		return
	var way := _over_the_ship(goal)
	# over whatever the ground does on the way
	var next := at + way * minf(5.0, left.length())
	var low := maxf(MoonGround.height(at.x, at.z), MoonGround.height(next.x, next.z)) + OVER_GROUND - at.y
	way = (way + Vector3.UP * clampf(low * 0.6, 0.0, 1.6)).normalized()
	way = _over_what_stands_there(way, minf(5.0, left.length()))
	# past what stands beside it
	var ahead := belt.near(at + way * 2.6, 3.4)
	if not ahead.is_empty():
		var n: Vector3 = ahead["n"]
		way = (way + (n - way * n.dot(way)).normalized() * clampf(1.5 - float(ahead["d"]) / 3.0, 0.0, 1.5)).normalized()
	var tired := 0.45 if float(drone()["cell"]) <= 0.0 else 1.0
	var top := top_speed() * 1.35 * tired
	var want := way * minf(top, 1.5 + left.length() * 1.2)
	yaw = lerp_angle(yaw, atan2(-way.x, -way.z), 1.0 - exp(-delta * 2.6))
	pitch = lerpf(pitch, asin(clampf(way.y, -1.0, 1.0)) * 0.8, 1.0 - exp(-delta * 2.6))
	_steer(want, EASE.x, delta)
	_flown += delta
	if float(drone()["cell"]) > 0.0:
		_use_cell(0.6, false, delta)
	aim = {}
	_show_model(delta, _model_thrust(want, top))
	_bring_in(delta)
	_camera(_eye_view(delta) if own_eye else _chase_view(delta), move_toward(room.camera.fov, EYE_FOV if own_eye else FOV, delta * 40.0))


## The way toward `goal`: straight there, or first up and over the roof when the
## ship stands between.
func _over_the_ship(goal: Vector3) -> Vector3:
	var top := -INF
	for box in _boxes:
		if box.end.y > 0.0 and box.grow(1.6).intersects_segment(at, goal) != null:
			top = maxf(top, box.end.y + OVER_SHIP)
	if top == -INF:
		return (goal - at).normalized()
	if at.y < top - 0.4:
		var c := ShipHull.HALL.get_center()
		var out := Vector3(at.x - c.x, 0.0, at.z - c.z).normalized() * (0.35 if _boxes.any(func(b: AABB) -> bool: return b.grow(1.6).has_point(at)) else 0.0)
		return (Vector3.UP + out).normalized()
	return (Vector3(goal.x, top, goal.z) - at).normalized()


## The way on when a boulder, the mast or a crate stands right in it: up, and out
## from under what hangs over the drone (the stair, the mast's head), until the
## way is free.
func _over_what_stands_there(way: Vector3, far: float) -> Vector3:
	var there := at + way * far
	var free := belt.clear_way(at, there, ROOM_ROUND)
	var out := Vector3.ZERO
	for i in _boxes.size():
		var b := _boxes[i].grow(ROOM_ROUND)
		var hit: Variant = b.intersects_segment(at, there)
		if hit == null:
			continue
		free = minf(free, at.distance_to(hit) / far)
		if b.has_point(at):
			var c := ShipHull.HALL.get_center() if i < _of_ship else b.get_center()
			out += Vector3(at.x - c.x, 0.0, at.z - c.z).normalized()
	return way if free >= 1.0 else (way * free + Vector3.UP * (1.5 - free) + out.normalized() * 0.6).normalized()


# --- the first flight -------------------------------------------------------------------------------------------------

## One small task after the other until the first stone lies in the cage.
func _teach() -> void:
	if guide < 0 or hud == null:
		return
	var done := guide < 5 and not cage.is_empty()              # somebody quicker than the lesson
	match guide:
		_ when done:
			pass
		0:
			done = at.distance_to(HOME + Vector3(0, 0.25, -4.5)) > 6.0
		1:
			done = _map_seen or _anything_known()
		2:
			done = _anything_known()
		3:
			done = not aim.is_empty()
	if done:
		guide += 1
		hud.guide(guide)


func _anything_known() -> bool:
	return belt.is_scanning() or belt.stones.any(func(s: Dictionary) -> bool: return s["known"])


# --- input -----------------------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open() or still:
		return
	if event.is_action_pressed("ui_cancel") and on_escape.is_valid():
		get_viewport().set_input_as_handled()
		on_escape.call()
		return
	if not is_flying():
		return
	if event is InputEventMouseMotion:
		if mode == Mode.FLY and grab == 0.0:
			yaw = wrapf(yaw - event.relative.x * SENSITIVITY, -PI, PI)
			pitch = clampf(pitch - event.relative.y * SENSITIVITY, -deg_to_rad(PITCH_MAX), deg_to_rad(PITCH_MAX))
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			pressing = event.pressed and mode == Mode.FLY
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			get_viewport().set_input_as_handled()
			scan()
	elif event.is_action_pressed("scan"):
		get_viewport().set_input_as_handled()
		scan()
	elif event.is_action_pressed("map") and on_map.is_valid() and grab == 0.0:
		get_viewport().set_input_as_handled()
		_map_seen = true
		on_map.call()
	elif event.is_action_pressed("view"):
		get_viewport().set_input_as_handled()
		own_eye = not own_eye
		if hud != null:
			hud.view_changed()
	elif event.is_action_pressed("leave_bench"):
		get_viewport().set_input_as_handled()
		call_home()
