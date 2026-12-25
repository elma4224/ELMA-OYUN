class_name PlayerHands
extends Node3D
## Both hands of the player, seen through the player's own eyes (a child of
## the room's camera).
##   walking   they swing at the edge of the picture; in front of something
##             that answers to E the right hand comes up and presses it
##   bench     the right hand holds the tool in use, the left the chisel or
##             rests on the bench
##   gesture() a wave or an open hand for the visitors, a look at the wrist
##   at the drone's stand DroneWork says where both hands are, with a stone in
##   the hand StoneHold does, with the tablet TabletHold
## While another page or the drone has the player they are out of sight.

## Camera space, right hand; the left hand mirrors it. Meant for a view of
## VIEW degrees.
const VIEW := 68.0
const ELBOW := Vector3(0.31, -0.52, 0.16)
const ELBOW_BENCH := Vector3(0.56, -0.62, -0.06)
const ELBOW_BLOW := Vector3(0.62, 0.10, -0.12)     # leaning in to split: up at the side, or the arms would hide the stone
const ELBOW_HOLD := Vector3(0.66, -0.06, -0.24)
const ELBOW_ROOM := 0.17                 # nearer than this to the other fist a forearm gives way: the right one up, the left one down
const STAND_AT := Vector3(0.262, -0.300, -0.405)
const STAND_TURN := Vector3(15.0, 9.0, -58.0)           # degrees
const LEFT_OFF := Vector3(0.010, -0.014, 0.012)         # no two hands hang alike
const LEFT_TURN := Vector3(-4.0, 3.0, 9.0)
const IDLE_DROP := Vector3(0.012, -0.040, 0.020)        # after a while without a step
const LOOK_UP_DROP := 0.20                              # metres per radian
const AWAY_DROP := Vector3(0.03, -0.30, 0.10)
const PRESS := Vector3(-0.045, 0.040, -0.085)           # E: the easy hand goes out this far and comes back
const PRESS_TIME := 0.32
const WAVE_AT := Vector3(0.200, -0.075, -0.470)
const WAVE_TURN := Vector3(82.0, 6.0, -4.0)
const GIVE_AT := Vector3(0.120, -0.140, -0.470)
const GIVE_TURN := Vector3(8.0, 18.0, -172.0)
const READ_AT := Vector3(-0.078, -0.106, -0.352)         # the left arm across the body, its screen before the eyes
const READ_TURN := Vector3(9.2, 72.3, 62.1)
const ELBOW_READ := Vector3(0.44, -0.24, -0.26)
const REST := Vector3(-0.330, 0.058, 0.255)             # left wrist on the bench (above the mat)
const REST_TURN := Vector3(0.0, -24.0, 8.0)
const CATCH_TIME := 0.14
const IN_REACH := 0.35                   # sitting down: nearer to the seat than this the hands go for the tools
const LIFT_TIME := 0.45                  # the elbows go up while the player leans in
const FOLLOW := 13.0                                     # how fast a free hand gets where it wants (1/s)

var player: WorkshopPlayer
var tools: BenchTools
var gb: GeodeBench
var right: PlayerHand
var left: PlayerHand
var work: DroneWork                       # the repair stand
var hold: StoneHold                       # looking at a stone
var tablet: TabletHold                    # reading the tablet

var _grips := {}                          # hand -> {"node", "grip", "catch", "from"}
var _pins := {}                           # hand -> Pin on the held tool
var _seated := false
var _lent := false                        # DroneWork, StoneHold or TabletHold has the hands
var _press := 0.0                         # 1 .. 0 while a press runs
var _gesture := ""
var _gesture_t := 0.0
var _gesture_time := 0.0
var _still := 0.0                         # seconds without a step
var _sway := Vector2.ZERO
var _last_look := Vector2.ZERO
var _clock := 0.0
var _lifted := 0.0                       # how far the elbows are up (0..1)


## Rides on a held tool and tells the hand at once when the tool moves (the
## blows are tweens: they run after every _process).
class Pin extends Node3D:
	var moved := Callable()

	func _init() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED and moved.is_valid():
			moved.call()


func setup(p_player: WorkshopPlayer, p_tools: BenchTools, p_bench: GeodeBench, look: Dictionary) -> void:
	name = "Hands"
	player = p_player
	tools = p_tools
	gb = p_bench
	process_priority = 5
	var d := CharacterData.colours(look)
	for is_left: bool in [false, true]:
		var h := PlayerHand.new()
		h.setup(is_left, d["glove"], d["suit"])
		add_child(h)
		h.set_near(true)
		h.transform = _free_place(is_left, STAND_AT + AWAY_DROP, STAND_TURN)
		if is_left:
			left = h
		else:
			right = h
	player.player_interacted.connect(_on_used)
	_last_look = Vector2(player.yaw, player.pitch)


func _exit_tree() -> void:
	for p: Node in _pins.values():
		if is_instance_valid(p):
			p.queue_free()
	_pins.clear()


func _on_used(id: String) -> void:
	if id != "workbench":
		_press = 1.0


## "wave" lifts the hand, "give" holds it out open, "both" holds out both,
## "wrist" brings the left arm's screen before the eyes.
func gesture(id: String, seconds := 1.5) -> void:
	_gesture = id
	_gesture_t = 0.0
	_gesture_time = seconds


## Whether the player sits at the bench, or is just sitting down.
func at_bench() -> bool:
	return player.mode == WorkshopPlayer.BENCH if not player.is_transitioning() else player._moving_to == WorkshopPlayer.BENCH


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	_clock += delta
	var seat := at_bench()
	var read := tablet != null and tablet.open
	var lent := read or work != null and work.open or hold != null and hold.open
	visible = seat or lent or not player.is_outside()       # seen from behind, the figure has its own hands
	if lent != _lent:
		_lent = lent
		for h: PlayerHand in [right, left]:
			h.set_near(read or not lent and not seat)
	if seat != _seated:
		_seated = seat
		tools.sit(seat)
		for h: PlayerHand in [right, left]:
			_let_go(h)
			h.set_near(not seat)
	if read:
		tablet.place_hands(self, delta)
	elif lent and hold != null and hold.open:
		hold.place_hands(self, delta)
	elif lent:
		work.place_hands(self, delta)
	elif seat:
		_at_bench(delta)
	else:
		_walking(delta)
	right.advance(delta)
	left.advance(delta)


# --- on foot --------------------------------------------------------------------------

func _free_place(is_left: bool, at: Vector3, turn: Vector3) -> Transform3D:
	var t := turn * (PI / 180.0)
	if is_left:
		return Transform3D(Basis.from_euler(Vector3(t.x, -t.y, -t.z)), Vector3(-at.x, at.y, at.z))
	return Transform3D(Basis.from_euler(t), at)


func _walking(delta: float) -> void:
	# the hands trail a little behind the look
	var look := Vector2(player.yaw, player.pitch)
	var d := Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y)
	_last_look = look
	var push := Vector2(clampf(d.x * 0.5, -0.05, 0.05), clampf(-d.y * 0.4, -0.04, 0.04))
	_sway = (_sway + push) * exp(-delta * 9.0)
	var moving := player._bob_weight
	_still = 0.0 if moving > 0.05 or _press > 0.0 else _still + delta
	_press = maxf(0.0, _press - delta / PRESS_TIME)
	if _gesture != "":
		_gesture_t += delta
		if _gesture_t >= _gesture_time:
			_gesture = ""
	var away := player.busy and _press <= 0.0
	# the same place in the picture, whatever the angle of the view
	var far := tan(deg_to_rad(VIEW) * 0.5) / tan(deg_to_rad((get_parent() as Camera3D).fov) * 0.5)
	var step_at := sin(player._bob_phase)
	for h: PlayerHand in [right, left]:
		var side := -1.0 if h.left else 1.0
		var at := STAND_AT + (LEFT_OFF if h.left else Vector3.ZERO)
		var turn := STAND_TURN + (LEFT_TURN if h.left else Vector3.ZERO)
		var pose := "easy"
		var elbow := ELBOW
		if _gesture == "wrist" and h.left:
			at = READ_AT
			turn = READ_TURN
			elbow = ELBOW_READ
			pose = "fist"
		elif _gesture in ["wave", "give"] and h == right or _gesture == "both":
			var t := _gesture_t
			if _gesture == "wave":
				at = WAVE_AT + Vector3(sin(t * 9.0) * 0.022, 0, 0)
				turn = WAVE_TURN + Vector3(0, 0, sin(t * 9.0) * 13.0)
				pose = "open"
			else:
				at = GIVE_AT
				turn = GIVE_TURN
				pose = "cup"
		elif away:
			at += AWAY_DROP
		else:
			at += IDLE_DROP * smoothstep(3.0, 5.0, _still)
			at.y -= LOOK_UP_DROP * maxf(0.0, player.pitch)       # looking up, they stay down
			# arms swing against each other, a little up at both ends
			at += Vector3(0.006 * step_at * side, 0.014 * absf(step_at) - 0.010, -0.050 * step_at * side) * moving
			turn.x += 7.0 * step_at * side * moving
			if h == right:
				at += PRESS * sin(PI * clampf(_press, 0.0, 1.0))
		at.y += 0.0035 * sin(_clock * 1.25 + (0.6 if h.left else 0.0))
		at.z *= far
		var want := _free_place(h.left, at, turn)
		want.origin += Vector3(_sway.x, _sway.y, 0)
		h.set_pose(pose)
		_drift(h, want, delta, 1.7 if _press > 0.0 and h == right else 1.0)
		h.aim_arm(global_transform * _mirror(elbow, h.left))


static func _mirror(p: Vector3, is_left: bool) -> Vector3:
	return Vector3(-p.x, p.y, p.z) if is_left else p


## A free hand glides toward its place (camera space).
func _drift(h: PlayerHand, want: Transform3D, delta: float, hurry := 1.0) -> void:
	var k := 1.0 - exp(-delta * FOLLOW * hurry)
	h.transform = Transform3D(Basis(h.transform.basis.get_rotation_quaternion().slerp(want.basis.get_rotation_quaternion(), k)), h.transform.origin.lerp(want.origin, k))


# --- at the bench -----------------------------------------------------------------------

func _at_bench(delta: float) -> void:
	_still = 0.0
	if player.is_transitioning() and player.camera.transform.origin.distance_to(player.bench_view.origin) > IN_REACH:
		for h: PlayerHand in [right, left]:                    # still on the way there: the arms would stretch across the room
			_let_go(h)
			h.set_pose("easy")
			_drift(h, _free_place(h.left, STAND_AT + AWAY_DROP, STAND_TURN), delta)
			h.aim_arm(global_transform * _mirror(ELBOW, h.left))
		return
	_lifted = move_toward(_lifted, 1.0 if gb.leaning() == "split" and not tools.is_touch() else 0.0, delta / LIFT_TIME)
	if gb.fine.is_open():
		gb.fine.place_hands(self, delta)
		return
	if tools.is_touch():
		_hold(right, tools.nodes[tools.held], tools.held, delta)
		_let_go(left)
		left.set_pose("easy")
		var t := REST_TURN * (PI / 180.0)
		var at := Vector3(REST.x, gb.surface_y + REST.y + 0.0015 * sin(_clock * 1.25), REST.z)
		var want := gb.global_transform * Transform3D(Basis.from_euler(t), at)
		_drift(left, global_transform.affine_inverse() * want, delta)
		left.aim_arm(global_transform * _mirror(ELBOW_BENCH, true))
	else:
		_hold(right, gb.hammer, tools.head(), delta)
		_hold(left, gb.chisel, tools.blade(), delta)


## The hand waits open where the tool will arrive, then closes round it and
## goes wherever the tool goes.
func _hold(h: PlayerHand, node: Node3D, id: String, delta: float) -> void:
	hold_node(h, node, BenchTools.GRIPS[id], tools.is_flying(node), gb.global_transform * tools.place_of(node), delta)


## The same for any tool: how it is held (BenchTools.GRIPS), whether it is still
## on its way, and the place it will arrive at (world).
func hold_node(h: PlayerHand, node: Node3D, g: Array, flying: bool, place: Transform3D, delta: float) -> void:
	var now: Dictionary = _grips.get(h, {})
	if now.get("node") != node:
		_let_go(h)
		if flying:
			h.set_pose("open")
			var want := _grip_place(h, g, place)
			_drift(h, global_transform.affine_inverse() * want, delta)
			h.aim_arm(_elbow(h))
			return
		now = {"node": node, "grip": g, "catch": 0.0, "from": h.global_transform}
		_grips[h] = now
		var pin := Pin.new()
		pin.name = "HandPin"
		node.add_child(pin)
		pin.moved = _follow.bind(h)
		_pins[h] = pin
	now["catch"] = minf(1.0, float(now["catch"]) + delta / CATCH_TIME)
	h.set_pose(g[0])
	_follow(h)


func _let_go(h: PlayerHand) -> void:
	_grips.erase(h)
	if _pins.has(h):
		var p: Node = _pins[h]
		if is_instance_valid(p):
			p.queue_free()
		_pins.erase(h)


func _elbow(h: PlayerHand) -> Vector3:
	var elbow := global_transform * _mirror(ELBOW_BENCH.lerp(ELBOW_HOLD if h.left else ELBOW_BLOW, smoothstep(0.0, 1.0, _lifted)), h.left)
	var other := left if h == right else right
	if not _grips.has(h) or not _grips.has(other):
		return elbow
	var from := _held_at(h)
	var fist := _held_at(other)
	var t := clampf((fist - from).dot(elbow - from) / maxf((elbow - from).length_squared(), 0.0001), 0.0, 1.0)
	var give := maxf(0.0, ELBOW_ROOM - from.lerp(elbow, t).distance_to(fist)) / maxf(t, 0.25)
	return elbow + global_transform.basis.y * (-give if h.left else give)


## Where a hand holds its tool (world).
func _held_at(h: PlayerHand) -> Vector3:
	var g: Dictionary = _grips[h]
	return (g["node"] as Node3D).global_transform * ((g["grip"] as Array)[1] as Vector3)


func _grip_place(h: PlayerHand, g: Array, tool: Transform3D) -> Transform3D:
	return PlayerHand.around(g[0], h.left, tool * (g[1] as Vector3), tool.basis * (g[2] as Vector3), _elbow(h))


func _follow(h: PlayerHand) -> void:
	if not _grips.has(h) or not is_inside_tree():
		return
	var g: Dictionary = _grips[h]
	var node: Node3D = g["node"]
	var want := _grip_place(h, g["grip"], node.global_transform)
	var k: float = smoothstep(0.0, 1.0, g["catch"])
	h.global_transform = want if k >= 1.0 else (g["from"] as Transform3D).interpolate_with(want, k)
	h.aim_arm(_elbow(h))
	h.mesh.force_update_transform()
