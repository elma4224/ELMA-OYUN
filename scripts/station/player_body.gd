class_name PlayerBody
extends Node3D
## The player's own figure, a padded suit with hard plates, seen from behind
## the shoulder. The suit (assets/models/people/suit.glb) is the same for
## everybody; the head is one of four (head_<who>.glb), the colours and the
## name on the pack are the player's choice (CharacterData).
##
## Nothing is a stored animation. A foot is planted on the floor and stays
## there until its next step; the hips ride on the legs, chest and arms follow
## on soft springs, head and eyes look where the player looks. The bones are
## unturned: a pose is a rotation in the body's own axes, +Z ahead, the own
## left at +X.
##
##   dress()      puts on a head, colours and a name
##   walk_with()  every frame: where the player is, how fast, which way it looks
##   shut_visor() closes or opens the helmet
##   reach()      the right hand goes out to a point and comes back
##   gesture()    a wave or an open hand for the visitors
##   look_at_wrist()  the left arm comes up, the eyes read the little screen
##   carry()      the tools that hang on the belt (BeltTools)

const SUIT := "res://assets/models/people/suit.glb"
const HEAD := "res://assets/models/people/head_%s.glb"

## The wrist screen in the suit's mesh: the middle of its glass, across, up, out;
## and the room it takes there.
const WATCH := Transform3D(Basis(Vector3(0.8951, 0.2946, -0.3346), Vector3(-0.3797, 0.8972, -0.2258), Vector3(0.2336, 0.3291, 0.9149)), Vector3(0.3923, 1.071, 0.0844))
const WATCH_BOX := AABB(Vector3(-0.055, -0.062, -0.045), Vector3(0.110, 0.110, 0.055))

const SIDES := ["l", "r"]
const SIGN := {"l": 1.0, "r": -1.0}
## Metres per second: what counts as a full walk and as a full run.
const WALK := 1.8
const RUN := 3.3
const TURN_TOP := 5.2                    # rad/s, a heavy body turns with some patience
const TURN_PUSH := 26.0                  # rad/s²
## The boot from the ankle's shadow on the floor: ball and heel (m).
const BALL := 0.118
const HEEL := -0.100
const TOE_OUT := 0.10                    # rad
const TWIST := 0.52                      # rad: so far a standing boot lets the body turn, then it turns along on its ball
const BOOT := Vector3(0.082, -0.050, 0.148)          # half its width; its middle line from the heel to the toes
const SHIN := 0.102                      # the trouser leg above it is wider than the boot
const APART := 0.022                     # metres that stay free between the two boots
const PASS := 0.255                      # metres between the ankles when one boot passes the other
const BOOT_TOP := 12.0                   # m/s, no boot is quicker
const REACH := 0.988                     # of the leg; a leg never locks
const SETTLE := 0.36                     # seconds of a step on the spot
const RIDE := 27.0                       # quickness of the hips' spring (1/s)
const LEAD := 0.062                      # and how far it looks ahead (s)
const VISOR_TIME := 0.75
const NEAR := Vector2(0.24, 0.62)        # metres from the camera: gone, whole
## Arms at rest, left side (degrees); the right side mirrors them.
const ARM := Vector3(-5.0, 0.0, -7.5)                # the gloves stay clear of the thigh pads
const FORE := Vector3(-19.0, -8.0, 0.0)
const WRIST_ARM := Vector3(-26.0, -4.0, -8.0)        # reading the little screen
const WRIST_FORE := Vector3(-66.0, -58.0, 0.0)
const WRIST_TIME := 2.6
const WAVE_ARM := Vector3(-34.0, 8.0, 34.0)
const WAVE_FORE := Vector3(-104.0, 0.0, 6.0)
const WAVE_HAND := Vector3(-8.0, 0.0, 0.0)
const GIVE_ARM := Vector3(-26.0, 0.0, -4.0)
const GIVE_FORE := Vector3(-58.0, -6.0, 0.0)
const GIVE_HAND := Vector3(-14.0, 88.0, 0.0)
const REACH_TIME := 0.62
const STICK_IN := 24.0                   # degrees the fingers point inward round a stick
const STICK_AT := Vector2(0.033, 0.0765) # where the stick lies in the closed hand: out of the palm, from the wrist
## bone -> [quickness, damping]
const SPRING := {
	"hips": [9.0, 0.9], "spine": [8.0, 0.8], "chest": [7.0, 0.72], "head": [10.0, 0.9], "helmet": [7.0, 0.8],
	"arm_l": [8.0, 0.62], "arm_r": [8.0, 0.62], "fore_l": [8.5, 0.60], "fore_r": [8.5, 0.60], "hand_l": [8.0, 0.55], "hand_r": [8.0, 0.55],
}


## One boot: where it stands, or where it flies.
class Foot:
	var at := Vector3.ZERO               # the ankle's shadow on the floor (room space)
	var yaw := 0.0
	var from := Vector3.ZERO
	var from_yaw := 0.0
	var from_roll := 0.0
	var t := -1.0                        # 0 .. 1 in the air, -1 on the floor
	var high := 0.0
	var roll := 0.0                      # radians, + with the toes down
	var landed := 1.0                    # seconds since it came down
	var hit := 0.0                       # how far the toes were up when it did


signal stepped(foot: String, hard: float)

var skeleton: Skeleton3D
var body: MeshInstance3D
var who := ""
var heading := 0.0                       # yaw of the body, 0 looks along +Z
var visor := 0.0                         # 0 open .. 1 shut
var visor_shut := false
var held: Node3D
var belt: BeltTools

var _plate: SubViewport
var _head: Node3D
var _head_bones: Skeleton3D
var _face: MeshInstance3D
var _lid_turn := 0.0
var _bones := {}
var _rest := {}                          # bone -> where it turns, in the body
var _rest_basis := {}
var _pose := {}
var _rate := {}
var _feet := {}
var _placed := false
var _at := Vector3.ZERO
var _turn := 0.0
var _to_turn := 0.0                      # what is left of the turn (rad)
var _speed := 0.0
var _flat := Vector3.ZERO
var _push := Vector3.ZERO                # smoothed acceleration, body axes
var _going := false
var _phase := 0.0
var _hip_y := 0.93
var _hip_v := 0.0
var _sits := 0.0                         # 0 on its feet .. 1 sits
var _chair := {}
var _sway := 0.0
var _t := 0.0
var _gaze := Vector3(0, 0, 1)
var _blink := -1.0
var _next_blink := 1.5
var _glance := Vector2.ZERO
var _next_glance := 1.0
var _wrist_t := -1.0
var _reach_t := -1.0
var _reach_at := Vector3.ZERO
var _sign := ""                          # the gesture that runs
var _sign_t := 0.0
var _sign_time := 1.0
var _wide := {}                          # what the goals share within one frame
var _fingers := {}
var _finger_pose := {"l": "easy", "r": "easy"}
var _shown := "whole"
var _noise := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	name = "Body"
	top_level = true                     # it stands where it is told, not where its parent is


## The materials go before the meshes that wear them, so a figure that never
## saw a frame can be thrown away without a complaint from the renderer.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for mi: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			for i in mi.get_surface_override_material_count():
				mi.set_surface_override_material(i, null)


func setup(look: Dictionary, seed_value := 0) -> void:
	_rng.seed = seed_value if seed_value != 0 else randi()
	_noise.seed = _rng.randi()
	_noise.frequency = 1.0
	_t = _rng.randf() * 30.0
	var scene := Kept.scene(SUIT).instantiate() as Node3D
	scene.name = "Suit"
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	body = scene.find_children("*", "MeshInstance3D", true, false)[0]
	body.extra_cull_margin = 0.6
	GlbModels.prepare(body.mesh)
	for b in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(b)
		_bones[n] = b
		_rest[n] = skeleton.get_bone_global_rest(b).origin
		_rest_basis[n] = skeleton.get_bone_rest(b).basis
		if SPRING.has(n):
			_pose[n] = Vector3.ZERO
			_rate[n] = Vector3.ZERO
	for s: String in SIDES:
		_feet[s] = Foot.new()
		_fingers[s] = {}
		for f: String in PlayerHand.FINGERS:
			_fingers[s][f] = PackedFloat32Array(PlayerHand.POSES["easy"][f])
	belt = BeltTools.new()
	skeleton.add_child(belt)
	stepped.connect(func(_foot: String, hard: float) -> void: belt.knock(hard))
	dress(look)
	_show_fingers(1.0)


## `look`: CharacterData.colours(): {"who": a head, "suit", "accent", "glove", "plate": colours}
func dress(look: Dictionary) -> void:
	_own_materials(body)
	for n: String in ["Suit", "Accent", "Glove", "Plate"]:
		var m := material(n)
		var c: Color = look[n.to_lower()]
		if m != null:
			m.albedo_color = Color(minf(1.0, c.r / PlayerHand.GREY), minf(1.0, c.g / PlayerHand.GREY), minf(1.0, c.b / PlayerHand.GREY))
	if String(look["who"]) == who:
		return
	who = look["who"]
	if _head != null:
		_head.queue_free()
	_head = Kept.scene(HEAD % who).instantiate() as Node3D
	_head.name = "Head"
	skeleton.add_child(_head)
	_head_bones = _head.find_children("*", "Skeleton3D", true, false)[0]
	_face = _head.find_children("*", "MeshInstance3D", true, false)[0]
	_face.extra_cull_margin = 0.2
	GlbModels.prepare(_face.mesh)
	_own_materials(_face)
	_lid_turn = deg_to_rad(float((_face.get_meta("extras", {}) as Dictionary).get("jk_lid", 22.0)))


## This figure's own copies of its baked materials. What comes close to the
## camera dissolves instead of filling the picture.
static func _own_materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		if mi.get_surface_override_material(i) != null:
			continue
		if mi.mesh.surface_get_material(i).resource_name == "Glass":
			var g := ShaderMaterial.new()
			g.shader = Kept.shader("visor")
			g.set_shader_parameter("near", NEAR)
			mi.set_surface_override_material(i, g)
			continue
		var m := (mi.mesh.surface_get_material(i) as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
		m.distance_fade_min_distance = NEAR.x
		m.distance_fade_max_distance = NEAR.y
		mi.set_surface_override_material(i, m)


## A material of the suit by its name in Blender ("Suit", "Plate", "Accent",
## "Light", "Wrist", "Name", "Glove", "Fixed"), or null.
func material(n: String) -> BaseMaterial3D:
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name == n:
			return body.get_surface_override_material(i)
	return null


## The live screen on the wrist.
func show_screen(picture: Texture2D) -> void:
	var m := material("Wrist")
	m.albedo_color = Color.WHITE
	m.albedo_texture = picture
	m.emission_enabled = true
	m.emission_texture = picture
	m.emission_energy_multiplier = 1.1


## The wrist screen on its own, for the sleeve that the player sees through its
## own eyes (PlayerHand.wear). The middle of the glass is at the origin, it looks
## along +Z.
func watch() -> Node3D:
	var out := Node3D.new()
	out.name = "Watch"
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name in ["Fixed", "Wrist"]:
			var mi := MeshInstance3D.new()
			mi.mesh = GlbModels.piece(body.mesh, i, WATCH, WATCH_BOX, true)
			mi.set_surface_override_material(0, body.get_surface_override_material(i).duplicate())
			(mi.get_surface_override_material(0) as BaseMaterial3D).distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_DISABLED
			out.add_child(mi)
	return out


## The name on the pack.
func show_name(who: String) -> void:
	if _plate != null:
		_plate.queue_free()
	_plate = WristScreen.name_plate(who)
	add_child(_plate)
	var m := material("Name")
	m.albedo_color = Color.WHITE
	m.albedo_texture = _plate.get_texture()


# --- what the others ask for ----------------------------------------------------------------

## Puts the figure somewhere at once, both boots on the floor.
func place(at: Vector3, yaw: float) -> void:
	_at = at
	heading = yaw
	_turn = 0.0
	_flat = Vector3.ZERO
	_speed = 0.0
	_push = Vector3.ZERO
	_going = false
	for s: String in SIDES:
		var f: Foot = _feet[s]
		f.at = _home(s, at, yaw)
		f.yaw = yaw + TOE_OUT * float(SIGN[s])
		f.t = -1.0
		f.high = 0.0
		f.roll = 0.0
		f.landed = 1.0
		f.hit = 0.0
	_hip_y = 0.918
	_hip_v = 0.0
	_sway = 0.0
	_placed = true
	_share()
	for n: String in _pose:
		_pose[n] = _goal(n)
		_rate[n] = Vector3.ZERO
	_show()
	belt.settle()


func shut_visor(on: bool, at_once := false) -> void:
	visor_shut = on
	if at_once:
		visor = 1.0 if on else 0.0


## The right hand goes out to `p` (room space) and comes back.
func reach(p: Vector3) -> void:
	_reach_at = p
	_reach_t = 0.0


## "wave" lifts the right hand, "give" holds it out open, "both" holds out both.
func gesture(id: String, seconds := 1.9) -> void:
	_sign = id
	_sign_t = 0.0
	_sign_time = seconds
	set_fingers("r", "open" if id == "wave" else "cup")
	if id == "both":
		set_fingers("l", "cup")


func look_at_wrist() -> void:
	_wrist_t = 0.0


func is_reading() -> bool:
	return _wrist_t >= 0.0


## Hangs exactly these tools on the belt.
func carry(ids: Array) -> void:
	if belt.tools() == ids:
		return
	belt.carry(ids)
	for mi: MeshInstance3D in belt.find_children("*", "MeshInstance3D", true, false):
		_own_materials(mi)
		mi.layers = body.layers
	show_as(_shown)


## Closes the fingers of a hand round something, or opens them again.
func set_fingers(side: String, pose: String) -> void:
	_finger_pose[side] = pose


## "whole", "shadow" (only its shadow: the player looks through its eyes) or "none".
func show_as(how: String) -> void:
	_shown = how
	visible = how != "none"
	var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if how == "shadow" else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for mi: Node in find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = cast


## The middle of the face (room space).
func head_point() -> Vector3:
	return _at + Basis(Vector3.UP, heading) * Vector3(_sway, _hip_y - 0.93 + 1.6, 0.05)


# --- motion -----------------------------------------------------------------------------------

## One frame. `at` is the floor under the player and `velocity` its speed (room
## space), `want` the yaw the body should turn to, `gaze` the way it looks.
func walk_with(delta: float, at: Vector3, velocity: Vector3, want: float, gaze: Vector3) -> void:
	if _sits > 0.0:
		stand()
	if not _placed or at.distance_to(_at) > 1.2:
		place(at, want)
	_t += delta
	var before := _flat
	_flat = Vector3(velocity.x, 0, velocity.z)
	_at = at
	_speed = lerpf(_speed, _flat.length(), 1.0 - exp(-delta * 14.0))
	# (slerp() complains about its axis when the two are all but the same)
	_look_to(gaze, delta)
	# the body turns: quicker the further it has to, but it has weight
	var off := wrapf(want - heading, -PI, PI)
	_to_turn = off
	_turn = move_toward(_turn, clampf(off * 7.5, -TURN_TOP, TURN_TOP), TURN_PUSH * delta)
	heading = wrapf(heading + _turn * delta, -PI, PI)
	var acc := Basis(Vector3.UP, -heading) * ((_flat - before) / maxf(delta, 0.001))
	_push = _push.lerp(acc.limit_length(9.0), 1.0 - exp(-delta * 7.0))
	_walk(delta)
	_ride(delta)
	_live(delta)


func _look_to(gaze: Vector3, delta: float) -> void:
	_gaze = _gaze.lerp(gaze.normalized(), 1.0 - exp(-delta * 12.0)).normalized() if _gaze.angle_to(gaze) < 3.0 else gaze.normalized()


## What goes on in every frame, on its feet or on a seat.
func _live(delta: float) -> void:
	_eyes(delta)
	if _wrist_t >= 0.0:
		_wrist_t += delta
		if _wrist_t > WRIST_TIME:
			_wrist_t = -1.0
	if _reach_t >= 0.0:
		_reach_t += delta
		if _reach_t > REACH_TIME:
			_reach_t = -1.0
	if _sign != "":
		_sign_t += delta
		if _sign_t > _sign_time:
			_sign = ""
			set_fingers("r", "easy")
			set_fingers("l", "easy")
	visor = move_toward(visor, 1.0 if visor_shut else 0.0, delta / VISOR_TIME)
	_share()
	for n: String in _pose:
		var s: Array = SPRING[n]
		var w: float = s[0]
		var v: Vector3 = _rate[n]
		v += ((_goal(n) - (_pose[n] as Vector3)) * w * w - v * 2.0 * float(s[1]) * w) * delta
		_rate[n] = v
		_pose[n] += v * delta
	_show_fingers(1.0 - exp(-delta * PlayerHand.POSE_RATE))
	_show()
	belt.step(delta, Basis.from_euler(_pose["hips"]), _push, {"l": skeleton.get_bone_pose_rotation(_bones["thigh_l"]), "r": skeleton.get_bone_pose_rotation(_bones["thigh_r"])})


# --- on a seat --------------------------------------------------------------------------------------------

## One frame at a seat, `k` of the way from standing before it (0) to sitting (1).
## `chair` (room space): "hips" of somebody who sits, "yaw", "ahead" (how far
## before that place it stands), "boots": the ankles' place on the floor or a
## foot plate, "grips": per hand [middle of a stick's grip, its way up].
func sit_with(delta: float, chair: Dictionary, k: float, gaze: Vector3) -> void:
	_t += delta
	_chair = chair
	_sits = smoothstep(0.0, 1.0, k)
	var hips: Vector3 = chair["hips"]
	var before := Vector3(hips.x, 0, hips.z) + Basis(Vector3.UP, float(chair["yaw"])) * Vector3(0, 0, float(chair["ahead"]))
	_at = before.lerp(Vector3(hips.x, 0, hips.z), _sits)
	heading = lerp_angle(heading, chair["yaw"], 1.0 - exp(-delta * 9.0)) if k < 1.0 else float(chair["yaw"])
	_hip_y = lerpf(0.915, hips.y, _sits)
	_hip_v = 0.0
	_sway = lerpf(_sway, 0.0, 1.0 - exp(-delta * 8.0))
	_flat = Vector3.ZERO
	_speed = 0.0
	_turn = 0.0
	_to_turn = 0.0
	_going = false
	_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-delta * 7.0))
	_wide["pace"] = move_toward(float(_wide.get("pace", 0.0)), 0.0, delta * 4.0)
	_wide["run"] = 0.0
	_look_to(gaze, delta)
	for s: String in SIDES:                                     # one boot after the other goes to its place
		var f: Foot = _feet[s]
		var step := smoothstep(0.0, 0.5, k) if s == "l" else smoothstep(0.25, 0.75, k)
		var there: Vector3 = chair["boots"][s]
		var stood := _home(s, before, float(chair["yaw"]))
		var soft := 1.0 - exp(-delta * 20.0) if k < 1.0 else 1.0
		f.at = f.at.lerp(stood.lerp(Vector3(there.x, 0, there.z), step), soft)
		f.high = lerpf(f.high, there.y * step + 0.07 * sin(PI * step), soft)
		f.yaw = lerp_angle(f.yaw, float(chair["yaw"]) + TOE_OUT * float(SIGN[s]), soft)
		f.roll = lerpf(f.roll, 0.0, soft)
		f.t = -1.0
		set_fingers(s, "grip" if k > 0.86 else "easy")
	_live(delta)


## Off the seat, at once: from here on walk_with() has it again.
func stand() -> void:
	if _sits > 0.0:
		for s: String in SIDES:
			(_feet[s] as Foot).high = 0.0
			set_fingers(s, "easy")
	_sits = 0.0
	_chair = {}


## Where the wrist goes and how the hand turns (body space) for a closed hand
## round a stick at `at` that points along `up`, the thumb on top.
func _round_stick(s: String, at: Vector3, up: Vector3) -> Array:
	var side := float(SIGN[s])
	var wrist: Vector3 = _rest["hand_" + s]
	var w := ((_rest["middle1_" + s] as Vector3) - wrist).normalized()
	var u := ((_rest["pinky1_" + s] as Vector3) - (_rest["index1_" + s] as Vector3)).normalized()
	var palm := (u.cross(w) * side).normalized()                # out of the palm
	var rest := axes(-u, w)
	var fwd := Vector3(0, 0, 1).rotated(Vector3.UP, -deg_to_rad(STICK_IN) * side)
	var turn := axes(up, fwd) * rest.transposed()
	return [at - turn * (w * STICK_AT.y + palm * STICK_AT.x), turn]


## A boot on the floor: the middle of its heel, of its toes, and the ankle.
func _sole(s: String, at: Vector3, yaw: float) -> Array[Vector3]:
	var b := Basis(Vector3.UP, yaw - TOE_OUT * float(SIGN[s]))
	var side := 0.012 * float(SIGN[s])
	return [at + b * Vector3(side, 0, BOOT.y), at + b * Vector3(side, 0, BOOT.z), at]


static func _between(a: Array[Vector3], b: Array[Vector3]) -> float:
	var p := Geometry3D.get_closest_points_between_segments(a[0], a[1], b[0], b[1])
	return minf(p[0].distance_to(p[1]) - 2.0 * BOOT.x, a[2].distance_to(b[2]) - 2.0 * SHIN)


## Metres between the two boots (or the legs above them), below zero when one is inside the other.
func boots_apart() -> float:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	return _between(_sole("l", l.at, l.yaw), _sole("r", r.at, r.yaw))


## A standing boot does not twist the leg: once the body has turned too far it
## goes round with it, on its ball or on its heel, whichever keeps clear of the other.
func _pivot(s: String) -> void:
	var f: Foot = _feet[s]
	var off := wrapf(heading + TOE_OUT * float(SIGN[s]) - f.yaw, -PI, PI)
	if absf(off) <= TWIST:
		return
	var o: Foot = _feet["r" if s == "l" else "l"]
	var other := _sole("r" if s == "l" else "l", o.at, o.yaw)
	var yaw := f.yaw + off - clampf(off, -TWIST, TWIST)
	var best := f.at
	var room := -9.0
	for z: float in [BALL, HEEL]:
		var at := f.at + Basis(Vector3.UP, f.yaw) * Vector3(0, 0, z) - Basis(Vector3.UP, yaw) * Vector3(0, 0, z)
		var gap := _between(_sole(s, at, yaw), other)
		if gap > room + 0.004:
			room = gap
			best = at
		if gap >= APART:
			break
	f.at = best
	f.yaw = yaw


## The boot in the air goes round the one that stands, on its own side of the
## body: the nearer they pass each other, the further out it swings.
func _keep_clear(s: String, f: Foot, was: Vector3, delta: float) -> void:
	var o: Foot = _feet["r" if s == "l" else "l"]
	var axes_ := Basis(Vector3.UP, heading)
	var side := float(SIGN[s])
	var d := axes_.transposed() * (f.at - o.at)
	var need := PASS * (1.0 - smoothstep(0.30, 0.62, absf(d.z)))
	f.at += axes_.x * side * maxf(0.0, need - d.x * side) * smoothstep(0.0, 0.3, f.t)
	f.at = was.move_toward(f.at, BOOT_TOP * delta)
	var other := _sole("r" if s == "l" else "l", o.at, o.yaw)
	for i in 6:
		var gap := _between(_sole(s, f.at, f.yaw), other)
		if gap >= APART:
			break
		f.at += axes_.x * side * (APART - gap + 0.004)


## Where a boot belongs when the body stands at `at`.
func _home(s: String, at: Vector3, yaw: float) -> Vector3:
	var a: Vector3 = _rest["foot_" + s]
	return at + Basis(Vector3.UP, yaw) * Vector3(a.x, 0, a.z)


func _walk(delta: float) -> void:
	var pace := clampf(_speed / WALK, 0.0, 1.0)
	var run := clampf((_speed - WALK * 1.2) / (RUN - WALK * 1.2), 0.0, 1.0)
	var stride := lerpf(0.40, 0.70, pace) + 0.36 * run          # metres from one boot to the other
	# seconds until the same boot steps again; whoever is just setting off steps for the speed to come
	var soon := _speed + 0.17 * maxf(0.0, (Basis(Vector3.UP, heading) * _push).dot(_flat.normalized()))
	var cycle := 2.0 * stride / maxf(soon, 0.45)
	var duty := lerpf(0.60, 0.42, run)                          # part of it on the floor
	_wide["ahead"] = cycle * duty * 0.5                         # seconds of the way a boot comes down ahead
	var moving := _flat.length() > 0.22
	_wide["pace"] = pace
	_wide["run"] = run
	if moving:
		if not _going:
			_going = true
			_set_off(duty)
		var late := 0.0                                         # a boot that is left too far behind hurries
		for s: String in SIDES:
			var f: Foot = _feet[s]
			var d := _home(s, _at, heading) - f.at
			if f.t < 0.0 and d.dot(_flat) > 0.0:
				late = maxf(late, d.length())
		cycle /= 1.0 + 1.1 * smoothstep(0.30, 1.10, absf(_to_turn))                      # turning takes small, quick steps
		_phase = fposmod(_phase + delta / cycle * (1.0 + 5.0 * smoothstep(0.42, 0.54, late)), 1.0)
		for s: String in SIDES:
			var f: Foot = _feet[s]
			var p := fposmod(_phase + (0.0 if s == "l" else 0.5), 1.0)
			if p >= duty:
				if f.t < 0.0:
					_lift(f)
				f.t = maxf(f.t, (p - duty) / (1.0 - duty))
			elif f.t >= 0.0:
				_land(s, f, pace)
			else:
				f.landed += delta
				if (_home(s, _at, heading) - f.at).length() > 0.62:              # left behind (a wall, a jump)
					_lift(f)
	else:
		_going = false
		var worst := ""
		var much := 1.0
		var flying := false
		for s: String in SIDES:
			var f: Foot = _feet[s]
			if f.t >= 0.0:
				flying = true
				f.t += delta / SETTLE
				if f.t >= 1.0:
					_land(s, f, 0.35)
			else:
				f.landed += delta
				var d := (_home(s, _at, heading) - f.at).length() / 0.13 + absf(wrapf(heading + TOE_OUT * float(SIGN[s]) - f.yaw, -PI, PI)) / 0.55
				if d > much:
					much = d
					worst = s
		if worst != "" and not flying:
			_lift(_feet[worst])
	# the boots in the air
	for s: String in SIDES:
		var f: Foot = _feet[s]
		if f.t < 0.0:
			_pivot(s)
			f.high = 0.0
			f.roll = _stance_roll(s, f, pace)
			continue
		var left := (1.0 - f.t) * (cycle * (1.0 - duty) if moving else SETTLE)
		var to := _home(s, _at + _flat * left, heading + _turn * left * 0.6)
		if moving:
			to += _flat * (cycle * duty * 0.5)
		var e := smoothstep(0.0, 1.0, f.t)
		var was := f.at
		f.at = f.from.lerp(to, e)
		# it comes down turned a little further, the way the body is going
		f.yaw = lerp_angle(f.from_yaw, heading + clampf(_turn * left, -0.5, 0.5) + TOE_OUT * float(SIGN[s]), e)
		_keep_clear(s, f, was, delta)
		f.high = (lerpf(0.045, 0.075, pace) + 0.05 * run) * pow(sin(PI * pow(f.t, 0.8)), 1.2)
		f.roll = lerpf(f.from_roll, -deg_to_rad(15.0) * pace, smoothstep(0.1, 0.85, f.t))


## The first step goes to the boot that is further back.
func _set_off(duty: float) -> void:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	if l.t >= 0.0:
		_phase = duty + l.t * (1.0 - duty)
	elif r.t >= 0.0:
		_phase = fposmod(duty + r.t * (1.0 - duty) + 0.5, 1.0)
	else:
		var d := _flat.normalized()
		_phase = duty if (l.at - _at).dot(d) <= (r.at - _at).dot(d) else fposmod(duty + 0.5, 1.0)


func _lift(f: Foot) -> void:
	f.t = 0.0
	f.from = f.at
	f.from_yaw = f.yaw
	f.from_roll = f.roll


func _land(s: String, f: Foot, hard: float) -> void:
	f.t = -1.0
	f.high = 0.0
	f.hit = f.roll
	f.landed = 0.0
	stepped.emit(s, hard)


## On the floor: the toes come down after the heel, later the heel leaves first.
func _stance_roll(s: String, f: Foot, pace: float) -> float:
	var back := (_home(s, _at, heading) - f.at).dot(Basis(Vector3.UP, f.yaw).z)
	var off := deg_to_rad(41.0) * smoothstep(0.06, 0.45, back)
	return off + minf(0.0, f.hit) * (1.0 - smoothstep(0.0, 0.11, f.landed)) * clampf(pace + 0.3, 0.0, 1.0)


func _ankle(f: Foot) -> Vector3:
	var y: float = (_rest["foot_l"] as Vector3).y
	var pivot := Vector3(0, 0, BALL if f.roll > 0.0 else HEEL)
	return f.at + Vector3(0, f.high, 0) + Basis(Vector3.UP, f.yaw) * (pivot + Basis(Vector3.RIGHT, f.roll) * (Vector3(0, y, 0) - pivot))


func _to_body(p: Vector3) -> Vector3:
	return Basis(Vector3.UP, -heading) * (p - _at)


## The hips ride as high as the legs let them, on a stiff spring.
func _ride(delta: float) -> void:
	var run: float = _wide["run"]
	var pace: float = _wide["pace"]
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	var bears := float(l.t < 0.0) - float(r.t < 0.0)            # +1: all on the left boot
	var want := bears * lerpf(0.034, 0.020, run)
	if bears == 0.0 and pace < 0.1:                             # standing: the weight wanders
		want = 0.026 * smoothstep(-0.25, 0.25, _drift(40, 0.045)) - 0.013
	_sway = lerpf(_sway, want, 1.0 - exp(-delta * (7.0 if pace > 0.1 else 1.6)))
	# the hips make ready for what the legs will need in a moment: the boot that
	# stays behind, and the one that is about to come down ahead
	var flat := Basis(Vector3.UP, -heading) * _flat
	var top := 0.93
	var most := 0.95
	for s: String in SIDES:
		var f: Foot = _feet[s]
		var a := _to_body(_ankle(f))
		if f.t < 0.0:
			most = minf(most, _hip_over(s, a))
			top = minf(top, _hip_over(s, a - flat * LEAD))
		else:
			var heel := deg_to_rad(15.0) * pace                 # it comes down on the heel, the ankle further back and higher
			var there := Vector3(_rest["foot_" + s].x + _sway, _rest["foot_" + s].y - HEEL * sin(heel), 0) + flat * float(_wide.get("ahead", 0.0))
			there -= flat.normalized() * float(_rest["foot_" + s].y) * sin(heel)
			top = lerpf(top, minf(top, _hip_over(s, there)), smoothstep(0.25, 0.95, f.t))
	# on the way the knees stay a little bent, so the body rides level
	var goal := clampf(top - lerpf(0.010, 0.014, pace) - 0.045 * run, 0.80, 0.93 - 0.038 * pace)
	_hip_v += ((goal - _hip_y) * RIDE * RIDE - _hip_v * 2.0 * 0.85 * RIDE) * delta
	_hip_y = clampf(_hip_y + _hip_v * delta, 0.78, 0.94)
	if _hip_y > most + 0.004 and most > 0.78:                    # never higher than the legs are long
		_hip_y = most + 0.004
		_hip_v = minf(_hip_v, 0.0)


## How high the hips can be with the ankle at `a` (body axes) and the leg all but straight.
func _hip_over(s: String, a: Vector3) -> float:
	var j: Vector3 = _rest["thigh_" + s]
	var leg := REACH * _leg()
	var far := Vector2(a.x - j.x - _sway, a.z).length()
	return a.y + sqrt(maxf(0.04, leg * leg - far * far)) + (0.93 - j.y)


func _leg() -> float:
	return (_rest["knee_l"] - _rest["thigh_l"] as Vector3).length() + (_rest["foot_l"] - _rest["knee_l"] as Vector3).length()


func _eyes(delta: float) -> void:
	_next_blink -= delta
	if _next_blink <= 0.0:
		_blink = 0.0
		_next_blink = _rng.randf_range(2.0, 5.5) if _rng.randf() > 0.15 else 0.3
	if _blink >= 0.0:
		_blink += delta / 0.19
		if _blink >= 1.0:
			_blink = -1.0
	_next_glance -= delta
	if _next_glance <= 0.0:
		_next_glance = _rng.randf_range(1.2, 3.8)
		_glance = Vector2(_rng.randf_range(-7, 7), _rng.randf_range(-4, 4))


## Slow wandering, -1 .. 1, different for every channel.
func _drift(channel: float, rate := 0.23) -> float:
	return clampf(_noise.get_noise_2d(_t * rate, channel * 17.3) * 1.8, -1.0, 1.0)


## What the goals of one frame have in common.
func _share() -> void:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	if not _wide.has("pace"):
		_wide["pace"] = 0.0
		_wide["run"] = 0.0
	_wide["apart"] = clampf(_to_body(l.at).z - _to_body(r.at).z, -0.9, 0.9)          # + the left boot is ahead
	_wide["bears"] = float(l.t < 0.0) - float(r.t < 0.0)
	_wide["breath"] = sin(_t * TAU * lerpf(0.23, 0.42, _wide["run"]))
	_wide["wrist"] = smoothstep(0.0, 0.45, _wrist_t) * (1.0 - smoothstep(WRIST_TIME - 0.6, WRIST_TIME, _wrist_t)) if _wrist_t >= 0.0 else 0.0
	_wide["sign"] = smoothstep(0.0, 0.40, _sign_t) * (1.0 - smoothstep(_sign_time - 0.45, _sign_time, _sign_t)) if _sign != "" else 0.0
	# where the player looks, from the chest
	var g := Basis(Vector3.UP, -heading) * _gaze
	var yaw := rad_to_deg(atan2(g.x, g.z))
	if absf(yaw) > 115.0:                                       # looking over its own shoulder: give up and look ahead
		yaw = lerpf(yaw, 0.0, smoothstep(115.0, 150.0, absf(yaw)))
	_wide["yaw"] = yaw
	_wide["pitch"] = rad_to_deg(-asin(clampf(g.y, -1.0, 1.0)))


## Where a bone wants to be now (degrees in, radians out).
func _goal(n: String) -> Vector3:
	var g := Vector3.ZERO
	var pace: float = _wide["pace"]
	var run: float = _wide["run"]
	var apart: float = _wide["apart"]
	var bears: float = _wide["bears"]
	var breath: float = _wide["breath"]
	var wrist: float = _wide["wrist"]
	var sign_: float = _wide["sign"]
	var still := 1.0 - pace
	var side := 1.0 if n.ends_with("_l") else -1.0
	match n:
		"hips":
			g = Vector3(2.0 * pace + 4.0 * run + 0.55 * _push.z, -11.0 * apart, 2.4 * bears * pace - 0.5 * _push.x + 60.0 * _sway * still)
		"spine":
			g = Vector3(1.0 * pace + 2.5 * run + 0.35 * _push.z + 0.5 * breath, 9.0 * apart, -1.6 * bears * pace - 0.35 * _push.x - 45.0 * _sway * still)
		"chest":
			g = Vector3(0.5 + 1.0 * pace + 1.5 * run + 0.3 * _push.z - 0.9 * breath + 3.0 * wrist, 10.0 * apart + 0.10 * clampf(_wide["yaw"], -60.0, 60.0) + 1.5 * _drift(4, 0.12) * still + 4.0 * wrist,
				-0.9 * bears * pace - 0.3 * _push.x + rad_to_deg(_turn) * -0.012)
		"head":
			g = Vector3(clampf(float(_wide["pitch"]) * 0.75, -26.0, 30.0) + 1.0 * _drift(6, 0.3), clampf(float(_wide["yaw"]) * 0.72, -58.0, 58.0) + 1.5 * _drift(7, 0.25), 1.6 * _drift(8, 0.2) - 0.05 * rad_to_deg(_turn) * 0.4)
			g = g.lerp(Vector3(17, 15, 3), wrist)
		"helmet":
			g = Vector3(clampf(float(_wide["pitch"]) * 0.14, -5.0, 5.0), clampf(float(_wide["yaw"]) * 0.30, -24.0, 24.0), 0.0)
			g = g.lerp(Vector3(5, 8, 0), wrist)
		"arm_l", "arm_r":
			var swing := -apart * side                          # + forward: against the leg of the same side
			g = Vector3(ARM.x - 30.0 * swing * lerpf(1.0, 1.25, run) - 4.0 * run - 0.9 * _push.z, 0.0, (ARM.z + 1.3 * breath + 2.5 * pace - 2.0 * run) * side + 0.8 * _push.x)
			g += Vector3(1.4 * _drift(9 + side, 0.15), 0, 1.2 * _drift(11 + side, 0.13)) * still
			if side > 0.0:
				g = g.lerp(WRIST_ARM, wrist)
			if sign_ > 0.0 and (side < 0.0 or _sign == "both"):
				g = g.lerp((WAVE_ARM if _sign == "wave" else GIVE_ARM) * Vector3(1, side, side), sign_)
		"fore_l", "fore_r":
			var swing := -apart * side
			g = Vector3(FORE.x - 4.0 * pace - 38.0 * run - 12.0 * maxf(0.0, swing) * pace, (FORE.y - 6.0 * pace - 10.0 * run) * side, 0.0)
			g += Vector3(2.0 * _drift(13 + side, 0.17), 2.0 * _drift(15 + side, 0.15), 0) * still
			if side > 0.0:
				g = g.lerp(WRIST_FORE, wrist)
			if sign_ > 0.0 and (side < 0.0 or _sign == "both"):
				var f := WAVE_FORE + Vector3(0, 0, 15.0 * sin(_sign_t * 9.0)) if _sign == "wave" else GIVE_FORE
				g = g.lerp(f * Vector3(1, side, side), sign_)
		"hand_l", "hand_r":
			g = Vector3(-3.0 * pace + 2.0 * _drift(17 + side, 0.2), 0, 3.0 * _drift(19 + side, 0.2) - 2.0 * side)
			if side > 0.0:
				g = g.lerp(Vector3(6, 0, 0), wrist)
			if sign_ > 0.0 and (side < 0.0 or _sign == "both"):
				g = g.lerp((WAVE_HAND if _sign == "wave" else GIVE_HAND) * Vector3(1, side, side), sign_)
	if _sits > 0.0:
		var bow := sin(PI * _sits)                              # nobody sits down with a straight back
		match n:
			"hips":
				g = g.lerp(Vector3(-4.0, 0, 0), _sits) + Vector3(20.0 * bow, 0, 0)
			"spine":
				g = g.lerp(Vector3(5.0 + 0.5 * breath, 0, 0), _sits) + Vector3(12.0 * bow, 0, 0)
			"chest":
				g = g.lerp(Vector3(6.0 - 0.9 * breath, 0.08 * clampf(_wide["yaw"], -60.0, 60.0), 0), _sits)
			"head":
				g.x -= 5.0 * _sits + 14.0 * bow
	return g * (PI / 180.0)


# --- putting it on the bones --------------------------------------------------------------------

func _turn_bone(n: String, q: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(_bones[n], q)


## Two bones from `a` to `b`: where the joint between them goes, on the side of `pole`.
static func joint(a: Vector3, b: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := b - a
	var far := clampf(d.length(), absf(l1 - l2) + 0.01, (l1 + l2) * 0.9995)
	var u := d.normalized()
	var x := (l1 * l1 - l2 * l2 + far * far) / (2.0 * far)
	var side := (pole - u * pole.dot(u)).normalized()
	return a + u * x + side * sqrt(maxf(0.0, l1 * l1 - x * x))


## Axes with y along `way` and z toward `pole`.
static func axes(way: Vector3, pole: Vector3) -> Basis:
	var y := way.normalized()
	var z := (pole - y * pole.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func _show() -> void:
	transform = Transform3D(Basis(Vector3.UP, heading), _at)
	var hips := Basis.from_euler(_pose["hips"])
	var hip_o := Vector3(_sway, _hip_y, 0)
	_turn_bone("hips", hips.get_rotation_quaternion())
	skeleton.set_bone_pose_position(_bones["hips"], hip_o)
	for n: String in ["spine", "chest", "helmet", "head"]:
		_turn_bone(n, Quaternion.from_euler(_pose[n]))
	for s: String in SIDES:
		_show_leg(s, hips, hip_o)
		_show_arm(s)
	var a := smoothstep(0.0, 0.85, visor)
	var b := smoothstep(0.25, 1.0, visor)
	_turn_bone("glass_a", Quaternion(Vector3.RIGHT, deg_to_rad(-166.0) * (1.0 - a)))
	_turn_bone("glass_b", Quaternion(Vector3.RIGHT, deg_to_rad(-58.0) * (1.0 - b)))
	_show_head()


func _show_leg(s: String, hips: Basis, hip_o: Vector3) -> void:
	var f: Foot = _feet[s]
	var j: Vector3 = _rest["thigh_" + s]
	var k: Vector3 = _rest["knee_" + s]
	var an: Vector3 = _rest["foot_" + s]
	var from := hip_o + hips * (j - (_rest["hips"] as Vector3))
	var to := _to_body(_ankle(f))
	var out := wrapf(f.yaw - heading, -PI, PI)
	var pole := Basis(Vector3.UP, out * 0.6 + 0.04 * float(SIGN[s])) * Vector3(0, 0, 1)
	if _sits > 0.0:
		pole = (pole + Vector3(0.10 * float(SIGN[s]), 0.8, 0) * _sits).normalized()
	var knee := joint(from, to, (k - j).length(), (an - k).length(), pole)
	var thigh := axes(knee - from, pole) * axes(k - j, Vector3.BACK).transposed()
	var shin := axes(to - knee, pole) * axes(an - k, Vector3.BACK).transposed()
	var foot := Basis(Vector3.UP, out - TOE_OUT * float(SIGN[s])) * Basis(Vector3.RIGHT, f.roll)
	var q := (hips.transposed() * thigh).get_rotation_quaternion()
	var bend := (thigh.transposed() * shin).get_rotation_quaternion()
	_turn_bone("thigh_" + s, q)
	_turn_bone("tasset_" + s, Quaternion.IDENTITY.slerp(q, 0.80))
	_turn_bone("shin_" + s, bend)
	_turn_bone("knee_" + s, Quaternion.IDENTITY.slerp(bend, 0.5))
	_turn_bone("foot_" + s, (shin.transposed() * foot).get_rotation_quaternion())


func _show_arm(s: String) -> void:
	var arm := Quaternion.from_euler(_pose["arm_" + s])
	var fore := Quaternion.from_euler(_pose["fore_" + s])
	var hand := Quaternion.from_euler(_pose["hand_" + s])
	if s == "r" and _reach_t >= 0.0:
		var e := sin(PI * clampf(_reach_t / REACH_TIME, 0.0, 1.0))
		e = smoothstep(0.0, 0.85, e)
		var to := _arm_to(s, _to_body(_reach_at))
		arm = arm.slerp(to[0], e)
		fore = fore.slerp(to[1], e)
		hand = hand.slerp(Quaternion.from_euler(Vector3(-0.25, 0, 0)), e)
	if _sits > 0.55:
		var e := smoothstep(0.55, 0.98, _sits)
		var grip: Array = _chair["grips"][s]
		var hold := _round_stick(s, _to_body(grip[0]), Basis(Vector3.UP, -heading) * (grip[1] as Vector3))
		var to := _arm_to(s, hold[0])
		arm = arm.slerp(to[0], e)
		fore = fore.slerp(to[1], e)
		hand = hand.slerp(((to[2] as Basis).transposed() * (hold[1] as Basis)).get_rotation_quaternion(), e)
	_turn_bone("arm_" + s, arm)
	_turn_bone("cap_" + s, Quaternion.IDENTITY.slerp(arm, 0.45))
	_turn_bone("fore_" + s, fore)
	_turn_bone("elbow_" + s, Quaternion.IDENTITY.slerp(fore, 0.5))
	_turn_bone("hand_" + s, hand * (_rest_basis["hand_" + s] as Basis).get_rotation_quaternion())


## The arm with its wrist at `at` (body space), the elbow out and down: how the
## upper arm and the forearm turn, and the forearm's axes in the body.
func _arm_to(s: String, at: Vector3) -> Array:
	var chest := skeleton.get_bone_global_pose(_bones["chest"])
	var j: Vector3 = _rest["arm_" + s]
	var el: Vector3 = _rest["fore_" + s]
	var wr: Vector3 = _rest["hand_" + s]
	var from := j - (_rest["chest"] as Vector3)
	var to := chest.affine_inverse() * at
	var l1 := (el - j).length()
	var l2 := (wr - el).length()
	to = from + (to - from).limit_length((l1 + l2) * 0.97)
	var pole := Vector3(0.75 * float(SIGN[s]), -0.8, -0.35)
	var mid := joint(from, to, l1, l2, pole)
	var a := axes(mid - from, pole) * axes(el - j, pole).transposed()
	var f := axes(to - mid, pole) * axes(wr - el, pole).transposed()
	return [a.get_rotation_quaternion(), (a.transposed() * f).get_rotation_quaternion(), chest.basis.orthonormalized() * f]


func _show_fingers(k: float) -> void:
	for s: String in SIDES:
		var pose: Dictionary = PlayerHand.POSES[_finger_pose[s]]
		var shut := 0.0                                         # an idle hand closes a little on the way
		if _finger_pose[s] == "easy" and (s == "r" or float(_wide.get("wrist", 0.0)) < 0.2):
			shut = 0.34 * float(_wide.get("pace", 0.0)) + 0.40 * float(_wide.get("run", 0.0))
		for f: String in PlayerHand.FINGERS:
			var now: PackedFloat32Array = _fingers[s][f]
			var off := 0.0
			for i in now.size():
				var d := lerpf(pose[f][i], PlayerHand.POSES["fist"][f][i], shut) - now[i]
				off = maxf(off, absf(d))
				now[i] += d * k
			if off <= 0.05 and k < 1.0:
				continue
			_fingers[s][f] = now
			for i in 3:
				var q := PlayerHand.bent(f, now, i)
				if s == "l":
					q = Quaternion(q.x, -q.y, -q.z, q.w)
				_turn_bone("%s%d_%s" % [f, i + 1, s], q)


func _show_head() -> void:
	var b: int = _bones["head"]
	_head.transform = skeleton.get_bone_global_pose(b) * skeleton.get_bone_global_rest(b).affine_inverse()
	# the eyes go first and further than the head
	var yaw := clampf(float(_wide["yaw"]) - rad_to_deg((_pose["head"] as Vector3).y) + _glance.x, -24.0, 24.0)
	var pitch := clampf(float(_wide["pitch"]) - rad_to_deg((_pose["head"] as Vector3).x) + _glance.y, -14.0, 16.0)
	if float(_wide["wrist"]) > 0.3:
		yaw = 5.0
		pitch = 13.0
	var q := Quaternion.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	var shut := sin(PI * clampf(_blink, 0.0, 1.0)) if _blink >= 0.0 else 0.0
	shut = clampf(maxf(shut * 1.15, 0.30 * clampf(pitch / 16.0, 0.0, 1.0)), 0.0, 1.0)       # looking down, the lids follow
	for s: String in SIDES:
		_head_bones.set_bone_pose_rotation(_head_bones.find_bone("eye_" + s), q)
		_head_bones.set_bone_pose_rotation(_head_bones.find_bone("lid_" + s), Quaternion(Vector3.RIGHT, _lid_turn * shut))
		var i := _face.find_blend_shape_by_name("blink_" + s)
		if i >= 0:
			_face.set_blend_shape_value(i, shut)
