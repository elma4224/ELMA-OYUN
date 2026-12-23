class_name PilotPlace
extends RefCounted
## The figure while the player flies the drone: it walks round the seat at the
## drone's desk, sits down, takes the sticks and watches the drone through the
## window. When the drone is home it gets up and walks back to the player.

## Desk space (hangar_props DroneDesk; +z is the seat's side): the hips of
## somebody who sits, of somebody who stands before the seat, the way in beside it.
const HIPS := Vector3(0.0, 0.565, 0.690)
const STANDS := 0.17                            # metres further ahead with straight legs
const BESIDE := Vector2(0.66, 0.60)
const BOOTS := Vector3(0.115, 0.06, 0.235)      # the ankles, on the desk's foot plate
const STICK := Vector3(0.36, 0.941, 0.174)      # middle of a stick's grip
const STICK_WAY := Vector3(0.0, 0.957, 0.291)
const SITTING := 0.36                           # share of the time that goes into sitting down
const LAMP := Vector3(0.10, 1.42, 0.06)         # the light over the desk while somebody flies: the face is seen from outside
const LAMP_COLOUR := Color("ffe3bd")
const LAMP_ENERGY := 1.7
const SEAT_TURN := -9.0                         # how the seat stands while nobody uses it

enum { AWAY, COMES, SITS, GOES }

var body: PlayerBody
var desk: Node3D
var seat: Node3D
var state := AWAY
var chair := {}                                 # what PlayerBody.sit_with() wants, room space
var _from := Vector3.ZERO                       # where the player stands
var _way: PackedVector3Array = []
var _long := 0.0
var _t := 0.0                                   # 0 at the player .. 1 at the sticks
var _time := 1.0
var _was := Vector3.ZERO
var _lamp: OmniLight3D


func _init(p_body: PlayerBody, props: HangarProps) -> void:
	body = p_body
	desk = props.pieces["DroneDesk"]
	seat = props.pieces["PilotSeat"]
	var t := desk.transform
	chair = {"hips": t * HIPS, "yaw": desk.rotation.y + PI, "ahead": STANDS, "boots": {}, "grips": {}}
	for s: String in PlayerBody.SIDES:
		var x := -float(PlayerBody.SIGN[s])     # the figure looks along -z: its left is the desk's right
		chair["boots"][s] = t * (BOOTS * Vector3(x, 1, 1))
		chair["grips"][s] = [t * (STICK * Vector3(x, 1, 1)), t.basis * STICK_WAY]


func is_busy() -> bool:
	return state != AWAY


## From the player's place `at` to the sticks within `seconds`.
func come(at: Vector3, seconds: float) -> void:
	_from = Vector3(at.x, 0, at.z)
	_lay_way()
	state = COMES
	_t = 0.0
	_time = seconds
	_was = _from
	_lamp = OmniLight3D.new()
	_lamp.name = "PilotLamp"
	_lamp.position = LAMP
	_lamp.light_color = LAMP_COLOUR
	_lamp.light_energy = 0.0
	_lamp.omni_range = 2.4
	_lamp.omni_attenuation = 1.2
	_lamp.light_specular = 0.3
	desk.add_child(_lamp)


## And back again.
func go(seconds: float) -> void:
	if state == AWAY:
		return
	settle()
	state = GOES
	_time = seconds


## It sits, at once.
func settle() -> void:
	if state == AWAY:
		return
	state = SITS
	_t = 1.0


func leave() -> void:
	state = AWAY
	_t = 0.0
	seat.rotation_degrees.y = SEAT_TURN
	_lamp.queue_free()
	_lamp = null
	body.stand()


## Round the nearer side of the seat to the place before it.
func _lay_way() -> void:
	var inv := desk.transform.affine_inverse()
	var p := inv * _from
	var side := -1.0 if p.x < -0.12 else 1.0
	var c := Curve3D.new()
	var beside := Vector3(BESIDE.x * side, 0, BESIDE.y)
	var end := Vector3(0, 0, HIPS.z - STANDS)
	var pull := clampf(p.distance_to(beside) * 0.4, 0.05, 0.45)
	c.add_point(p, Vector3.ZERO, (beside - p) * 0.3)
	c.add_point(beside, Vector3(0.10 * side, 0, pull), Vector3(-0.12 * side, 0, -0.12))
	c.add_point(end, Vector3(0.22 * side, 0, 0.0))
	_way.clear()
	for q in c.tessellate(4):
		var r := desk.transform * q
		_way.append(Vector3(r.x, 0, r.z))
	_long = 0.0
	for i in _way.size() - 1:
		_long += _way[i].distance_to(_way[i + 1])


func _on_way(k: float) -> Vector3:
	var left := clampf(k, 0.0, 1.0) * _long
	for i in _way.size() - 1:
		var d := _way[i].distance_to(_way[i + 1])
		if left <= d:
			return _way[i].lerp(_way[i + 1], left / maxf(d, 0.0001))
		left -= d
	return _way[-1]


## One frame; `watch` is what it looks at from the seat (room space).
func step(delta: float, watch: Vector3) -> void:
	if state == AWAY or delta <= 0.0:
		return
	match state:
		COMES:
			_t = minf(1.0, _t + delta / _time)
			if _t >= 1.0:
				state = SITS
		GOES:
			_t = maxf(0.0, _t - delta / _time)
	var walk := 1.0 - SITTING
	var k := clampf((_t - walk) / SITTING, 0.0, 1.0)
	seat.rotation_degrees.y = lerpf(SEAT_TURN, 0.0, smoothstep(0.0, 0.7, k))
	_lamp.light_energy = LAMP_ENERGY * smoothstep(0.55, 1.0, k)
	if k > 0.0:
		body.sit_with(delta, chair, k, watch - body.head_point())
		_was = _way[-1]
		return
	# it sets off and arrives gently
	var on := _t / walk
	var at := _on_way(lerpf(on, on * on * (3.0 - 2.0 * on), 0.6))
	var v := (at - _was) / delta
	_was = at
	var want: float = chair["yaw"] if on > 0.86 else atan2(v.x, v.z) if v.length() > 0.2 else body.heading
	body.walk_with(delta, at, v, want, Basis(Vector3.UP, want) * Vector3(0, -0.12, 1.0))
