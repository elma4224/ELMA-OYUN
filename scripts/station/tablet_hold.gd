class_name TabletHold
extends Node3D
## The tablet in the player's two hands, before the eyes (a child of the room's
## camera). TabletScreen lays its page exactly over the glass, so the glass is
## held as far away as it takes to look as large as the page.
##   lift()      it comes up; on foot the view goes into the player's own eyes
##   is_up()     the glass is where the page lies
##   put_away()  it goes down again, then `closed`: the player goes on

signal closed

const MODEL := "res://assets/models/hangar_props/tablet.glb"
const GLASS := 0.199                     # how high the glass is (m): SCREEN in tools/blender/build_tablet.py
const FRONT := 0.0008                    # and how far its face lies before the tablet's own zero
const UP_TIME := 0.34
const DOWN_TIME := 0.24
const VIEW := 52.0                       # degrees, on foot: a wider view would draw the hands long
const LOW := Vector3(0.0, -0.36, 0.05)   # where it comes from, seen from its place
const TIP := -58.0                       # and how it is tipped there (degrees)
## The right wrist, measured from the middle of the glass; the left one mirrors
## it. tools/people/hand_poses.py prints it with the pose "tablet".
const WRIST := Transform3D(Basis(Vector3(-0.612, -0.788, 0.070), Vector3(-0.070, -0.034, -0.997), Vector3(0.788, -0.615, -0.035)), Vector3(0.222, -0.088, -0.044))
const ELBOW := Vector3(0.40, -0.44, 0.02)

var room: WorkshopRoom
var open := false
var leaving := false
var times := 0                         # how often it was taken up (the tutorial asks for it once)
var at_once := false                     # tests and the robot: no way up or down

var _up := 0.0                           # 0 out of sight .. 1 before the eyes
var _home := Transform3D.IDENTITY        # the camera without it
var _home_fov := 60.0
var _view := Transform3D.IDENTITY        # and with it
var _view_fov := VIEW
var _hands_from := {}                    # hand -> where it was when the tablet was wanted
var _light: OmniLight3D


func setup(p_room: WorkshopRoom) -> void:
	room = p_room
	name = "TabletHold"
	at_once = DisplayServer.get_name() == "headless"
	for id: String in ["Tablet", "TabletGlass"]:
		var mi := GlbModels.mesh_instance(MODEL, id)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i).duplicate() as BaseMaterial3D
			m.use_z_clip_scale = true              # as the hands: never inside a wall
			m.z_clip_scale = PlayerHand.NEAR
			mi.set_surface_override_material(i, m)
		add_child(mi)
	_light = OmniLight3D.new()
	_light.name = "Shine"
	_light.light_color = Color("fff3e0")
	_light.omni_range = 0.55
	_light.position = Vector3(0, 0.02, 0.16)
	_light.light_energy = 0.0
	add_child(_light)
	visible = false


func is_up() -> bool:
	return open and not leaving and _up >= 1.0


func lift() -> void:
	leaving = false
	if open:
		return
	open = true
	times += 1
	var p := room.player
	var bench := p.mode == WorkshopPlayer.BENCH
	_home = room.camera.global_transform
	_home_fov = room.camera.fov
	_view = _home if bench else room.hold.standing_view()
	_view_fov = _home_fov if bench else VIEW
	_up = 0.0
	for h: PlayerHand in [room.hands.right, room.hands.left]:
		_hands_from[h] = h.transform
	p.away = true
	visible = true
	step(0.0)


func put_away() -> void:
	if not open or leaving:
		return
	leaving = true
	if room.player.mode != WorkshopPlayer.BENCH:
		_home = room.player.eye_transform()
		_home_fov = room.player.view_fov()
	step(0.0)


## How far from the eye the glass is as large as the page.
func reach() -> float:
	var high := get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	return GLASS * high / (2.0 * tan(deg_to_rad(_view_fov) * 0.5) * TabletScreen.PAGE.y)


func _process(delta: float) -> void:
	if open:
		step(minf(delta, 0.05))


func step(delta: float) -> void:
	_up = move_toward(_up, 0.0 if leaving else 1.0, 1.0 if at_once else delta / (DOWN_TIME if leaving else UP_TIME))
	var k := smoothstep(0.0, 1.0, _up)
	room.camera.global_transform = _home.interpolate_with(_view, k)
	room.camera.fov = lerpf(_home_fov, _view_fov, k)
	var low := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TIP)), LOW)
	transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, -reach() - FRONT)) * low.interpolate_with(Transform3D.IDENTITY, k)
	_light.light_energy = 0.35 * smoothstep(0.6, 1.0, _up)
	if leaving and _up <= 0.0:
		open = false
		leaving = false
		visible = false
		room.player.away = false
		closed.emit()


## PlayerHands asks: both hands round the edges, the thumbs on their pads.
func place_hands(h: PlayerHands, _delta: float) -> void:
	var caught := 1.0 if leaving else smoothstep(0.0, 0.55, _up)
	for hand: PlayerHand in [h.right, h.left]:
		h._let_go(hand)
		hand.set_pose("tablet")
		var want := transform * (PlayerHand._mirrored(WRIST) if hand.left else WRIST)
		hand.transform = want if caught >= 1.0 else (_hands_from.get(hand, want) as Transform3D).interpolate_with(want, caught)
		hand.aim_arm(h.global_transform * PlayerHands._mirror(ELBOW, hand.left))
