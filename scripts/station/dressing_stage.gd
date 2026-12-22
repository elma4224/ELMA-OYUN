class_name DressingStage
extends Node3D
## The player's figure behind the cover and on the page where it is chosen: it
## stands in the live hangar beside the bench, looks out of the window, turns
## to the camera when it is its turn, and wears what is picked at once.

const SPOT := Vector3(0.95, 0.0, 1.75)   # where it stands
const AWAY_YAW := 168.0                  # degrees: over the bench to the window
## What the page sees of it: camera, look-at, angle. The page lies on the left.
const VIEW := [Vector3(0.62, 1.28, 5.25), Vector3(0.10, 0.86, 1.75), 39.0]
const FACE_VIEW := [Vector3(0.86, 1.60, 3.42), Vector3(0.60, 1.52, 1.75), 34.0]
const GLIDE := 1.3
const LIT := 1 << 8                      # a render layer of its own: these lamps fall on nothing else

var room: WorkshopRoom
var body: PlayerBody
var on := false                          # it is being dressed
var close_up := false
var yaw := 0.0                           # how far the player has turned it (degrees)
var _view := Transform3D.IDENTITY
var _fov := 58.0
var _t := 1.0
var _from := Transform3D.IDENTITY
var _from_fov := 58.0
var _lamps: Array[OmniLight3D] = []
var _clock := 0.0


func setup(p_room: WorkshopRoom) -> void:
	name = "DressingStage"
	room = p_room
	body = room.player.body
	room.player.set_process(false)       # nobody plays yet: the figure is moved from here
	body.show_as("whole")
	body.place(SPOT, deg_to_rad(AWAY_YAW))
	for l: Array in [["Key", Color("fff0de"), 2.0, 5.0, Vector3(-0.6, 2.25, 3.9)], ["Rim", Color("bcd0ff"), 2.4, 4.0, Vector3(2.3, 2.3, 0.6)]]:
		var o := OmniLight3D.new()
		o.name = l[0]
		o.light_color = l[1]
		o.omni_range = l[3]
		o.omni_attenuation = 0.8
		o.light_specular = 0.4
		o.light_cull_mask = LIT
		o.light_energy = 0.0
		o.position = l[4]
		o.set_meta("full", l[2])
		add_child(o)
		_lamps.append(o)
	_light_up()


func _light_up() -> void:
	for mi: Node in body.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).layers |= LIT


func begin(from: Transform3D, from_fov: float) -> void:
	on = true
	yaw = 0.0
	close_up = false
	_glide_from(from, from_fov)


func end() -> void:
	on = false
	body.shut_visor(false)


func wear(look: Dictionary) -> void:
	body.dress(CharacterData.colours(look))
	_light_up()


func turn(degrees: float) -> void:
	yaw = wrapf(yaw + degrees, -180.0, 180.0)


## Close to the face, or the whole figure.
func look_close(p_close: bool) -> void:
	if close_up != p_close:
		close_up = p_close
		_glide_from(_view, _fov)


func _glide_from(from: Transform3D, from_fov: float) -> void:
	_from = from
	_from_fov = from_fov
	_view = from
	_fov = from_fov
	_t = 0.0


## The figure lives on, whatever the camera does.
func step(delta: float) -> void:
	_clock += delta
	for l in _lamps:
		l.light_energy = move_toward(l.light_energy, float(l.get_meta("full")) if on else 0.0, delta * 2.4)
		l.visible = l.light_energy > 0.001
	var eye := room.camera.position
	var to_eye := Vector3(eye.x - SPOT.x, 0, eye.z - SPOT.z)
	var want := atan2(to_eye.x, to_eye.z) + deg_to_rad(yaw - 14.0) if on else deg_to_rad(AWAY_YAW)
	var gaze := (eye - body.head_point()).normalized() if on else Vector3(-0.25 + 0.35 * sin(_clock * 0.21), -0.02 + 0.06 * sin(_clock * 0.13), -1.0)
	body.walk_with(delta, SPOT, Vector3.ZERO, want, gaze)
	if not on:
		return
	var v: Array = FACE_VIEW if close_up else VIEW
	_t = minf(1.0, _t + delta / GLIDE)
	var k := 0.5 - 0.5 * cos(PI * _t)
	var sway := Vector3(0.010 * sin(_clock * 0.5), 0.007 * sin(_clock * 0.77 + 1.0), 0)
	var at: Vector3 = (v[0] as Vector3) + sway
	var to := Transform3D(Basis.looking_at((v[1] as Vector3) - at, Vector3.UP), at)
	_view = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), _from.origin.lerp(at, k))
	_fov = lerpf(_from_fov, v[2], k)
	room.camera.transform = _view
	room.camera.fov = _fov
