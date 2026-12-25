class_name PlayerBody
extends Node3D
## The player's own figure, a padded suit with hard plates, seen from behind
## the shoulder. The suit (assets/models/people/suit.glb) is the same for
## everybody; the head is one of four (head_<who>.glb), the colours and the
## name on the pack are the player's choice (CharacterData).
##
## It walks and runs the way people were measured to (Gait): how far the boots
## go and how they roll, how hips, chest and arms swing against each other. No
## clip is played, though. A boot is planted on the floor and stays there until
## its next step, and the legs reach for it from wherever the player really
## goes. What does not belong to the stride hangs on soft springs: leaning into
## a start, turning, breathing, gestures. The bones are unturned: a pose is a
## rotation in the body's own axes, +Z ahead, the own left at +X.
##
##   dress()      puts on a head, colours and a name
##   walk_with()  every frame: where the player is, how fast, which way it looks
##   leap()       before it, while a jump goes on: how high, and how far through the air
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
const WALK := 1.6
const RUN := 3.3
const GAITS_AT := Vector3(0.95, 1.6, 3.1)           # m/s the three measured gaits belong to
const FRONT := Vector3(0.46, 0.445, 0.29)            # of the way a boot stands, how much lies ahead of the hips
const STAND_WAY := Vector3(0.80, 0.80, 0.73)        # metres, no boot stands longer than the hips go in that
const TURN_TOP := 5.2                    # rad/s, a heavy body turns with some patience
const TURN_PUSH := 26.0                  # rad/s²
## The boot from the ankle's shadow on the floor: ball and heel (m).
const HEEL := -0.100                     # from the ankle: what it rolls on, coming down
const BEND := Vector3(0, -0.093, 0.076)  # where the sole gives (the bone toe_*)
const TIP := 0.200                       # and its end
const FLAT := 26.0                       # degrees the heel comes up before the toes leave the floor too
const UP := 74.0                         # and no further
const TOE_OUT := 0.10                    # rad
const TWIST := 0.52                      # rad: so far a standing boot lets the body turn, then it turns along on its ball
const BOOT := Vector3(0.082, -0.050, 0.148)          # half its width; its middle line from the heel to the toes
const SHIN := 0.102                      # the trouser leg above it is wider than the boot
const APART := 0.022                     # metres that stay free between the two boots
const PASS := 0.230                      # metres between the ankles when one boot passes the other
const PASS_ROUND := 0.275                # and in a turn
const TRACK := 0.108                     # from the middle to a boot on the way; standing, they are further apart
const BOOT_TOP := 12.0                   # m/s, no boot is quicker
const REACH := 0.988                     # of the leg; a leg never locks
const GIVES := 0.045                     # so much shorter it is by the time its boot leaves the floor
const LOOSE := 0.93                      # and in the air it begins to give here
const PULL := 13.0                       # rad/s, a heel does not come up quicker
const COMES_DOWN := 1.6                  # how hard a landing is, next to a step
const SETTLE := 0.36                     # seconds of a step on the spot
const HURRY := 2.2                       # a boot that got left behind makes the legs go this much quicker
const QUICKEST := 0.19                   # seconds, no boot swings in less
const RIDE := 15.0                       # quickness of the hips' spring (1/s)
const STANDING := 0.920                  # how high the hips are when nothing goes on
## A jump, as people were recorded doing it, from leaving the floor (first) to
## touching it again (last): degrees the thigh is ahead, the knee is bent, the
## toes hang, the arm is ahead, held out and bent.
const AIR_THIGH := [7.0, 9.0, 13.0, 19.0, 22.0, 20.0, 17.0]
const AIR_KNEE := [22.0, 27.0, 38.0, 48.0, 44.0, 35.0, 28.0]
const AIR_FOOT := [46.0, 46.0, 44.0, 40.0, 37.0, 37.0, 38.0]
const AIR_ARM := [10.0, 8.0, 2.0, -5.0, -10.0, -13.0, -14.0]
const AIR_OUT := [32.0, 38.0, 40.0, 37.0, 30.0, 23.0, 17.0]
const AIR_ELBOW := [56.0, 52.0, 44.0, 36.0, 33.0, 32.0, 32.0]
const AIR_APART := 4.5                   # degrees the legs hang outward
const LEAD := Vector2(27.0, 6.0)         # degrees, thigh and knee of the leg that goes first when it jumps at a run
const TRAIL := Vector2(-31.0, 8.0)       # and of the other
const OFF := 0.24                        # seconds from the last push to hanging loose
const PUSH := Vector2(0.972, 58.0)       # so far the leg stretches when it pushes, and degrees the heel is up when that ends
const LONG := 0.965                      # of the leg: so far it stretches for the floor
const SOFT := 0.35                       # of the way down out of a jump is for the knees, the rest for the heels
const KNEES := 0.13                      # metres of crouching that count as all of it
const VISOR_TIME := 0.75
const NEAR := Vector2(0.24, 0.62)        # metres from the camera: gone, whole
## Arms at rest, left side (degrees); the right side mirrors them.
const ARM := Vector3(-5.0, 0.0, -7.5)                # the gloves stay clear of the thigh pads
const FORE := Vector3(-19.0, -8.0, 0.0)
const ELBOW := 0.82                                 # the sleeves let the elbows bend this much of what was measured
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
	var from_bend := 0.0
	var from_ankle := Vector3.ZERO
	var crosses := 0.0                   # 0 .. 1: after a turn it begins on the other boot's side
	var t := -1.0                        # 0 .. 1 in the air, -1 on the floor
	var high := 0.0
	var roll := 0.0                      # radians, + with the toes down
	var bend := 0.0                      # how much of that the toes do not follow
	var lies := 0.0                      # the roll the stride asks for, before the leg has its say
	var slack := 0.0                     # what is left of a sudden change of that
	var pulled := 0.0                    # how much further the leg pulls the heel up
	var leaves := 0.0                    # 0 .. 1 at the end of its stand: the knee gives before the boot goes
	var strain := 0.0                    # metres the leg is too short for it
	var strides := false                 # it stood as part of a stride in the last frame
	var landed := 1.0                    # seconds since it came down
	var loose := false                   # off the floor in a jump
	var since := 0.0                     # seconds of that
	var off := Vector3.ZERO              # the ankle from the hip, then (body axes)
	var soft := 0.0                      # how high the hips still were when its toes touched; 0 once the heel is down
	var long := 0.0                      # and how long the leg was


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
var _ahead := 0.0                        # how far the boots, in a hurry, are ahead of the arms' swing
var _leap := 0.0                         # metres a jump has the hips above their place, below zero in its knees
var _air := -1.0                         # 0 .. 1 through the air, -1 with the boots on the floor
var _air_was := 1.0                      # and what that was last
var _split := 0.0                        # 0 both legs alike .. 1 one goes first
var _first := "l"
var _hips_up := 0.0                      # the leap in the last frame
var _climb := 0.0                        # m/s of the leap, and how that changes (m/s²)
var _heave := 0.0
var _hip_y := STANDING
var _hip_v := 0.0
var _way := Vector3.ZERO                 # where it goes, a little late: turning back is not done in one frame
var _dip := 0.0                          # metres the hips go down to a boot that is hard to reach
var _dt := 1.0
var _strides := 0.0                      # 0 stands .. 1 is on its way: how much of the measured gait shows
var _swing := {}                         # bone -> what the stride adds to its turn (degrees)
var _jolt := {}                          # what is left of a sudden change in that
var _new_step := false
var _hips_at := Vector3(0, STANDING, 0)  # where they are shown, in the body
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
var _reach_along := Vector3.ZERO         # the way the thing points that this hand closes round (zero: nothing)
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
		f.bend = 0.0
		f.lies = 0.0
		f.slack = 0.0
		f.pulled = 0.0
		f.landed = 1.0
		f.loose = false
		f.soft = 0.0
	_settle_leap()
	_way = Vector3.ZERO
	_dip = 0.0
	_ahead = 0.0
	_dt = 1.0
	_strides = 0.0
	_swing.clear()
	_jolt.clear()
	_hip_y = STANDING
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
	_reach_along = Vector3.ZERO
	_reach_t = 0.0


## The same, but it stays there as long as this is called every frame. With
## `along` the hand closes round a handle at `p` that points this way, the thumb
## on its side.
func hold_to(p: Vector3, along := Vector3.ZERO) -> void:
	_reach_at = p
	_reach_along = along
	_reach_t = minf(maxf(_reach_t, 0.0), REACH_TIME * 0.5)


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
	return _at + Basis(Vector3.UP, heading) * Vector3(_sway, _hip_y + _leap - 0.93 + 1.6, 0.05)


## Where the stride is, as the turn of a head that bobs with it (radians): lowest
## on two boots at a walk, on one at a run.
func beat() -> float:
	return fposmod(_phase - lerpf(0.05, 0.19, float(_wide.get("run", 0.0))), 1.0) * TAU - PI / 4.0


## A jump, told before every walk_with(): `up` metres the hips are above their
## place (below zero: in the knees), `through` 0 .. 1 the air, -1 on the floor.
func leap(up: float, through: float) -> void:
	_leap = up
	if through >= 0.0 and _air < 0.0:
		_off_the_floor()
	_air = through


func _settle_leap() -> void:
	_leap = 0.0
	_air = -1.0
	_hips_up = 0.0
	_climb = 0.0
	_heave = 0.0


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
	var was_up := _hips_up
	_hips_up = _leap
	var climb := (_leap - was_up) / maxf(delta, 0.001)
	_heave = lerpf(_heave, clampf((climb - _climb) / maxf(delta, 0.001), -4.0, 16.0), 1.0 - exp(-delta * 14.0))
	_climb = climb
	_at = at
	_dt = delta
	_way = _way.lerp(_flat, 1.0 - exp(-delta * 10.0))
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
	_stride_turns(delta)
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
	belt.step(delta, Basis.from_euler(_turned("hips")), _push + Vector3(0, _heave, 0), {"l": skeleton.get_bone_pose_rotation(_bones["thigh_l"]), "r": skeleton.get_bone_pose_rotation(_bones["thigh_r"])})


# --- on a seat --------------------------------------------------------------------------------------------

## One frame at a seat, `k` of the way from standing before it (0) to sitting (1).
## `chair` (room space): "hips" of somebody who sits, "yaw", "ahead" (how far
## before that place it stands), "boots": the ankles' place on the floor or a
## foot plate, "grips": per hand [middle of a stick's grip, its way up].
func sit_with(delta: float, chair: Dictionary, k: float, gaze: Vector3) -> void:
	_t += delta
	_dt = delta
	_chair = chair
	_sits = smoothstep(0.0, 1.0, k)
	var hips: Vector3 = chair["hips"]
	var before := Vector3(hips.x, 0, hips.z) + Basis(Vector3.UP, float(chair["yaw"])) * Vector3(0, 0, float(chair["ahead"]))
	_at = before.lerp(Vector3(hips.x, 0, hips.z), _sits)
	heading = lerp_angle(heading, chair["yaw"], 1.0 - exp(-delta * 9.0)) if k < 1.0 else float(chair["yaw"])
	_settle_leap()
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
	_strides = move_toward(_strides, 0.0, delta * 4.0)
	_stride_turns(delta)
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
		f.bend = clampf(f.roll, 0.0, f.bend)
		f.t = -1.0
		f.loose = false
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
## round a stick at `at` that points along `up`, the thumb on top. The fingers
## point to `fwd`, or a little inward if there is none.
func _round_stick(s: String, at: Vector3, up: Vector3, fwd := Vector3.ZERO) -> Array:
	var side := float(SIGN[s])
	var wrist: Vector3 = _rest["hand_" + s]
	var w := ((_rest["middle1_" + s] as Vector3) - wrist).normalized()
	var u := ((_rest["pinky1_" + s] as Vector3) - (_rest["index1_" + s] as Vector3)).normalized()
	var palm := (u.cross(w) * side).normalized()                # out of the palm
	var rest := axes(-u, w)
	if fwd == Vector3.ZERO:
		fwd = Vector3(0, 0, 1).rotated(Vector3.UP, -deg_to_rad(STICK_IN) * side)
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
	for z: float in [BEND.z, HEEL]:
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
	var need := lerpf(PASS, PASS_ROUND, maxf(_round(), f.crosses)) * (1.0 - smoothstep(0.30, 0.62, absf(d.z) - 0.16 * f.crosses))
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
	return at + Basis(Vector3.UP, yaw) * Vector3(lerpf(a.x, TRACK * float(SIGN[s]), _strides * (1.0 - _round())), 0, a.z)


## 0 on a straight way .. 1 in a sharp turn, where the legs need more room.
func _round() -> float:
	return smoothstep(0.12, 0.60, absf(_to_turn))


## Metres from one print of a boot to its next.
static func stride_at(speed: float) -> float:
	if speed < GAITS_AT.x:
		return lerpf(0.50, 1.07, speed / GAITS_AT.x)
	if speed < WALK:
		return lerpf(1.07, 1.43, inverse_lerp(GAITS_AT.x, WALK, speed))
	return lerpf(1.43, 2.24, inverse_lerp(WALK, RUN, speed))


func _walk(delta: float) -> void:
	var mix := Gait.shares(_speed, GAITS_AT)
	# whoever is just setting off steps for the speed to come
	var soon := maxf(0.45, _speed + 0.17 * maxf(0.0, (Basis(Vector3.UP, heading) * _push).dot(_flat.normalized())))
	var cycle := stride_at(soon) / soon                         # seconds until the same boot steps again
	var duty := minf(Gait.stands(mix), STAND_WAY.dot(mix) / (cycle * soon))
	var moving := _flat.length() > 0.22
	_wide["pace"] = clampf(_speed / WALK, 0.0, 1.0)
	_wide["run"] = mix.z
	_wide["mix"] = mix
	_strides = move_toward(_strides, smoothstep(0.1, 0.8, _speed) if moving and _air < 0.0 else 0.0, delta / 0.30)
	if _air >= 0.0:
		_in_the_air(delta)
		return
	_come_down(moving)
	if moving:
		if not _going:
			_going = true
			_set_off(duty)
		var late := 0.0                                         # a boot that is left too far behind hurries
		for s: String in SIDES:
			var f: Foot = _feet[s]
			var d := _home(s, _at, heading) - f.at
			if f.t < 0.0:
				late = maxf(late, smoothstep(0.03, 0.12, f.strain))
				if d.dot(_flat) > 0.0:
					late = maxf(late, smoothstep(0.62, 0.80, d.length()))
		cycle /= 1.0 + 0.9 * smoothstep(0.45, 1.30, absf(_to_turn))                      # turning takes small, quick steps
		var on := delta / cycle * (1.0 + HURRY * late)
		_phase = fposmod(_phase + on, 1.0)
		_ahead = wrapf(_ahead + delta / cycle * HURRY * late, -0.5, 0.5) * exp(-delta * 4.0)
		for s: String in SIDES:
			var f: Foot = _feet[s]
			var p := fposmod(_phase + (0.0 if s == "l" else 0.5), 1.0)
			var u := (p - duty) / (1.0 - duty)                  # where in the air the stride has it
			if f.t >= 0.0:
				# it never waits up there: between a run and a walk the two do not agree
				f.t += minf(on / (1.0 - duty) * clampf(1.0 + 4.0 * ((u if u >= 0.0 else 1.25) - f.t), 0.7, 2.0), delta / QUICKEST)
				if f.t >= 1.0:
					_land(s, f, float(_wide["pace"]))
				continue
			f.landed += delta
			if u >= 0.0 and u < 0.5 or (_home(s, _at, heading) - f.at).length() > 0.90:             # its turn, or left behind (a wall)
				_lift(f, _feet["r" if s == "l" else "l"], SIGN[s])
				f.t = u if u >= 0.0 and u < 0.5 else 0.0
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
			_lift(_feet[worst], _feet["r" if worst == "l" else "l"], SIGN[worst])
	for s: String in SIDES:
		var f: Foot = _feet[s]
		if f.t < 0.0:
			_pivot(s)
			f.high = 0.0
			_stand(f, fposmod(_phase + (0.0 if s == "l" else 0.5), 1.0) / duty, mix, delta)
			_sink(s, f)
		else:
			_fly(s, f, cycle * (1.0 - duty) if moving else SETTLE, _flat * (cycle * duty * FRONT.dot(mix)), mix, delta)


## The leg that swings when the jump begins goes first, or the one that is ahead.
func _off_the_floor() -> void:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	var ahead := Basis(Vector3.UP, heading).z
	_split = smoothstep(0.7, 3.0, _speed) * clampf(ahead.dot(_flat) / maxf(_speed, 0.1), -0.4, 1.0)
	_first = "l" if l.t >= 0.0 or r.t < 0.0 and (l.at - r.at).dot(ahead) > 0.0 else "r"
	for s: String in SIDES:
		if (_feet[s] as Foot).t >= 0.0:
			_let_go(s)


func _let_go(s: String) -> void:
	var f: Foot = _feet[s]
	f.from_yaw = wrapf(f.yaw - heading, -PI, PI)
	f.from_roll = f.roll
	f.from_bend = f.bend
	f.off = (_to_body(_ankle(f)) - _hip_joint(s)).limit_length(PUSH.x * _leg())
	f.loose = true
	f.since = 0.0
	f.t = 1.0
	f.pulled = 0.0


func _hip_joint(s: String) -> Vector3:
	return Vector3(_sway, _hip_y + _leap, 0) + (_swing.get("at", Vector3.ZERO) as Vector3) + Basis.from_euler(_turned("hips")) * ((_rest["thigh_" + s] as Vector3) - (_rest["hips"] as Vector3))


## Off the floor: the heels come up first, a boot goes when its leg has no more
## to give, hangs, and is there again before the knees take the weight.
func _in_the_air(delta: float) -> void:
	_going = false
	for s: String in SIDES:
		var f: Foot = _feet[s]
		if f.loose:
			_hang(s, f, delta)
			if _air > 0.5 and f.high <= 0.003:
				_touch(s, f)
			continue
		f.landed += delta
		if _air > 0.5:
			_stand(f, 1.0, _wide["mix"], delta)
			_sink(s, f)
			continue
		var from := _hip_joint(s)
		var low := maxf(f.roll, 0.0)
		var high := maxf(low, deg_to_rad(PUSH.y))
		_roll_to(f, low)
		if from.distance_to(_to_body(_ankle(f))) > PUSH.x * _leg():
			for i in 8:
				_roll_to(f, (low + high) * 0.5)
				if from.distance_to(_to_body(_ankle(f))) > PUSH.x * _leg():
					low = f.roll
				else:
					high = f.roll
			if high >= deg_to_rad(PUSH.y):
				_let_go(s)
				_hang(s, f, 0.0)


func _hang(s: String, f: Foot, delta: float) -> void:
	f.since += delta
	var k := smoothstep(0.0, OFF, f.since)
	var side := float(SIGN[s])
	var way := (LEAD if s == _first else TRAIL) * _split * (1.0 - 0.45 * smoothstep(0.55, 1.0, _air))
	var thigh := deg_to_rad(_key(AIR_THIGH, _air) + way.x)
	var shin := thigh - deg_to_rad(_key(AIR_KNEE, _air) + absf(way.y))
	var a: Vector3 = _rest["thigh_" + s]
	var b: Vector3 = _rest["knee_" + s]
	var c: Vector3 = _rest["foot_" + s]
	var off := Basis(Vector3.BACK, deg_to_rad(AIR_APART) * side) * (Basis(Vector3.RIGHT, -thigh) * Vector3(0, -(b - a).length(), 0) + Basis(Vector3.RIGHT, -shin) * Vector3(0, -(c - b).length(), 0))
	f.roll = lerpf(f.from_roll, deg_to_rad(_key(AIR_FOOT, _air)) - minf(thigh, 0.0) * 0.6, k)
	# the toes are turned up again before they touch
	f.bend = clampf(maxf(f.from_bend * (1.0 - k), deg_to_rad(FLAT) * smoothstep(0.72, 0.94, _air)), 0.0, maxf(f.roll, 0.0))
	f.yaw = wrapf(heading + lerp_angle(f.from_yaw, TOE_OUT * side, k), -PI, PI)
	var from := _hip_joint(s)
	var over := _over(f.roll, f.bend)
	# coming down, the legs reach for the floor, as far as they stretch
	var there := f.off.lerp(off, k)
	var want := over.y - from.y                                                                   # the ankle of a boot that just touches it
	var most := -sqrt(maxf(0.04, pow(LONG * _leg(), 2.0) - there.x * there.x - there.z * there.z))
	if s == _first or _split <= 0.1:
		there.y = lerpf(there.y, clampf(want, most, there.y), smoothstep(0.80, 0.94, _air))
	var at := _at + Basis(Vector3.UP, heading) * (from + there)
	f.at = Vector3(at.x, _at.y, at.z) - Basis(Vector3.UP, f.yaw) * Vector3(0, 0, over.z)
	f.high = at.y - _at.y - over.y


## A value of the AIR_ tables, `u` 0 .. 1 through the air.
static func _key(row: Array, u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * (row.size() - 1)
	var i := mini(int(x), row.size() - 2)
	return lerpf(row[i], row[i + 1], smoothstep(0.0, 1.0, x - i) * 0.3 + (x - i) * 0.7)


func _touch(s: String, f: Foot) -> void:
	f.loose = false
	f.soft = maxf(_leap, 0.001)
	f.long = _hip_joint(s).distance_to(_to_body(_ankle(f)))
	f.from_roll = f.roll
	f.lies = f.roll
	_land(s, f, COMES_DOWN)


## The jump is over. Whoever comes down at a run goes on with the leg that is behind.
func _come_down(moving: bool) -> void:
	for s: String in SIDES:
		var f: Foot = _feet[s]
		if not f.loose:
			continue
		if moving and s != _first and _split > 0.1:
			f.loose = false
			_lift(f, _feet[_first], SIGN[s])
		else:
			_touch(s, f)


## How much a boot rolls from its heel to its toes: not when it goes sideways or back.
func _rolls(f: Foot) -> float:
	return _strides * clampf(_way.dot(Basis(Vector3.UP, f.yaw).z) / maxf(_way.length(), 0.4), 0.0, 1.0)


## A recorded roll as the stiff boot does it (degrees in, radians out).
static func tilt(degrees: float) -> float:
	return deg_to_rad(degrees * (0.95 if degrees > 0.0 else 0.62))


## A boot on the floor: first the heel, then the sole, then the heel comes up again.
func _stand(f: Foot, u: float, mix: Vector3, delta: float) -> void:
	var on := _going and u < 1.0
	var want := tilt(Gait.span(Gait.STAND_ROLL, u, mix)) * _rolls(f) if on else 0.0
	if on != f.strides or f.landed <= 0.0:
		f.slack = (f.roll if f.landed <= 0.0 else f.lies) - want
	f.strides = on
	f.slack *= exp(-delta * 14.0)
	f.lies = want + f.slack
	f.leaves = smoothstep(0.72, 1.0, u) * _strides if on else 0.0
	f.roll = f.lies + f.pulled
	f.bend = clampf(f.roll, 0.0, deg_to_rad(FLAT))


## Out of a jump the toes are down first: the heel follows while the knee bends.
func _sink(s: String, f: Foot) -> void:
	if f.soft <= 0.0:
		return
	var from := _hip_joint(s)
	var long := f.long - SOFT * maxf(0.0, f.soft - _leap)
	var low := 0.0
	var high := maxf(f.roll, f.from_roll)
	_roll_to(f, 0.0)
	if from.distance_to(_to_body(_ankle(f))) <= long or f.landed > 0.3:
		f.soft = 0.0
		high = 0.0
	for i in 8:
		_roll_to(f, (low + high) * 0.5)
		if from.distance_to(_to_body(_ankle(f))) > long:
			low = f.roll
		else:
			high = f.roll
	f.from_roll = high
	f.slack += high - f.lies
	f.lies = high
	_roll_to(f, high)


## A boot in the air, on its way to where it will stand: `time` for all of it,
## `ahead` of where the body will be then.
func _fly(s: String, f: Foot, time: float, ahead: Vector3, mix: Vector3, delta: float) -> void:
	var left := (1.0 - f.t) * time
	var to := _home(s, _at + _flat * left, heading + _turn * left * 0.6) + ahead
	# it comes down turned a little further, the way the body is going
	var yaw := heading + clampf(_turn * left, -0.5, 0.5) + TOE_OUT * float(SIGN[s])
	var much := _rolls(f)
	f.roll = tilt(Gait.span(Gait.FLY_ROLL, f.t, mix)) * much + (f.from_roll - tilt(Gait.span(Gait.FLY_ROLL, 0.0, mix)) * much) * (1.0 - smoothstep(0.0, 0.40, f.t))
	f.bend = clampf(f.from_bend * (1.0 - smoothstep(0.0, 0.35, f.t)), 0.0, maxf(f.roll, 0.0))
	f.yaw = lerp_angle(f.from_yaw, yaw, smoothstep(0.0, 1.0, f.t))
	var end := to + Basis(Vector3.UP, yaw) * _over(tilt(Gait.span(Gait.STAND_ROLL, 0.0, mix)) * much, 0.0)
	var way := f.from_ankle.lerp(end, Gait.span(Gait.FLY_WAY, f.t, mix))
	# as high as it was measured, from where it is and to where it goes; a short step stays low
	var rest: float = (_rest["foot_l"] as Vector3).y
	var tall := _leg() * lerpf(0.30, 1.0, smoothstep(0.15, 1.0, f.from_ankle.distance_to(end))) * (1.0 - 0.55 * f.crosses)
	var y := rest + Gait.span(Gait.FLY_RISE, f.t, mix) * tall
	y += (f.from_ankle.y - rest - Gait.span(Gait.FLY_RISE, 0.0, mix) * tall) * (1.0 - smoothstep(0.0, 0.40, f.t))
	y += (end.y - rest - Gait.span(Gait.FLY_RISE, 1.0, mix) * tall) * smoothstep(0.60, 1.0, f.t)
	var over := _over(f.roll, f.bend)
	var was := f.at
	f.at = Vector3(way.x, _at.y, way.z) - Basis(Vector3.UP, f.yaw) * Vector3(0, 0, over.z)
	_keep_clear(s, f, was, delta)
	f.high = maxf(y - over.y, 0.016 * sin(PI * f.t))


## The first step goes to the boot that is further back.
func _set_off(duty: float) -> void:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	var was := _phase
	_new_step = true
	if l.t >= 0.0:
		_phase = duty + l.t * (1.0 - duty)
	elif r.t >= 0.0:
		_phase = fposmod(duty + r.t * (1.0 - duty) + 0.5, 1.0)
	else:
		var d := _flat.normalized()
		_phase = duty if (l.at - _at).dot(d) <= (r.at - _at).dot(d) else fposmod(duty + 0.5, 1.0)
	_ahead = wrapf(_ahead + _phase - was, -0.5, 0.5) if _strides > 0.05 else 0.0


func _lift(f: Foot, other: Foot, side: float) -> void:
	f.t = 0.0
	f.from = f.at
	f.from_yaw = f.yaw
	f.from_roll = f.roll
	f.from_bend = f.bend
	f.from_ankle = _ankle(f)
	f.crosses = smoothstep(0.10, -0.06, (_to_body(f.at) - _to_body(other.at)).x * side)


func _land(s: String, f: Foot, hard: float) -> void:
	f.t = -1.0
	f.high = 0.0
	f.landed = 0.0
	f.pulled = 0.0
	stepped.emit(s, hard)


## The ankle above the floor and ahead of its place there, the boot rolled by
## `roll`. The heel comes up first and the sole bends behind the steel cap,
## then the toes go as well.
func _over(roll: float, bend: float) -> Vector3:
	var y: float = (_rest["foot_l"] as Vector3).y
	if roll <= 0.0:
		var heel := Vector3(0, 0, HEEL)
		return heel + Basis(Vector3.RIGHT, roll) * (Vector3(0, y, 0) - heel)
	var tip := Vector3(0, 0, TIP)
	var gives := Vector3(0, y, 0) + BEND
	return tip + Basis(Vector3.RIGHT, roll - bend) * (gives - tip) + Basis(Vector3.RIGHT, roll) * -BEND


func _ankle(f: Foot) -> Vector3:
	return f.at + Vector3(0, f.high, 0) + Basis(Vector3.UP, f.yaw) * _over(f.roll, f.bend)


func _to_body(p: Vector3) -> Vector3:
	return Basis(Vector3.UP, -heading) * (p - _at)


## What the hips do of themselves: standing, the weight wanders from one leg to the other.
func _ride(delta: float) -> void:
	var l: Foot = _feet["l"]
	var r: Foot = _feet["r"]
	var bears := float(l.t < 0.0) - float(r.t < 0.0)            # +1: all on the left boot
	var want := bears * 0.034
	if bears == 0.0:
		want = 0.026 * smoothstep(-0.25, 0.25, _drift(40, 0.045)) - 0.013
	_sway = lerpf(_sway, want * (1.0 - _strides), 1.0 - exp(-delta * (7.0 if _wide["pace"] > 0.1 else 1.6)))
	_hip_v += ((STANDING - _hip_y) * RIDE * RIDE - _hip_v * 2.0 * 0.85 * RIDE) * delta
	_hip_y = clampf(_hip_y + _hip_v * delta, 0.62, 0.94)


## What the stride adds to every bone's turn, straight from the measured rings.
func _stride_turns(delta: float) -> void:
	var now := {}
	for n: String in SPRING:
		now[n] = Vector3.ZERO
	now["at"] = Vector3.ZERO                                    # and to the hips' place
	if _strides > 0.0:
		var mix: Vector3 = _wide["mix"]
		var p := _phase - _ahead
		var hips := Vector3(Gait.ring(Gait.HIP_LEAN, p, mix), Gait.ring(Gait.HIP_YAW, p, mix), 0.80 * Gait.ring(Gait.HIP_ROLL, p, mix))
		var chest := Vector3(Gait.ring(Gait.CHEST_LEAN, p, mix), Gait.ring(Gait.CHEST_YAW, p, mix), Gait.ring(Gait.CHEST_ROLL, p, mix))
		now["hips"] = hips
		now["spine"] = (chest - hips) * 0.45
		now["chest"] = (chest - hips) * 0.55
		now["head"] = chest * -0.85                             # the eyes stay level
		now["helmet"] = chest * -0.60
		# the arms were measured against the floor, here they hang on a chest that leans
		var lean := rad_to_deg((_pose["hips"] as Vector3).x + (_pose["spine"] as Vector3).x + (_pose["chest"] as Vector3).x) + chest.x
		for s: String in SIDES:
			var q := p + (0.0 if s == "l" else 0.5)
			var busy := maxf(float(_wide["wrist"]) if s == "l" else 0.0, float(_wide["sign"]) if s == "r" or _sign == "both" else 0.0)
			now["arm_" + s] = Vector3(-ARM.x - 0.95 * Gait.ring(Gait.ARM, q, mix) - lean, 0.0, 0.0) * (1.0 - busy)
			now["fore_" + s] = Vector3(-FORE.x - ELBOW * (Gait.ring(Gait.ELBOW, q, mix) - 14.0), 0.0, 0.0) * (1.0 - busy)
		now["at"] = Vector3(1.15 * Gait.ring(Gait.SWAY, p, mix) * _leg(), _hips_over() + Gait.ring(Gait.HEIGHT, p, mix) * _leg() - STANDING, Gait.ring(Gait.SURGE, p, mix) * _leg())
	for n: String in now:
		var v: Vector3 = now[n] * smoothstep(0.0, 1.0, _strides)
		if _new_step:                                           # the stride begins anew: no bone may jump
			_jolt[n] = (_swing.get(n, v) as Vector3) - v
		_jolt[n] = (_jolt.get(n, Vector3.ZERO) as Vector3) * exp(-delta * 9.0)
		_swing[n] = v + (_jolt[n] as Vector3)
	_new_step = false


## The bone's turn with everything in it (radians).
func _turned(n: String) -> Vector3:
	return (_pose[n] as Vector3) + (_swing.get(n, Vector3.ZERO) as Vector3) * (PI / 180.0)


## The hips' bone above an ankle, less the leg.
func _hips_over() -> float:
	return (_rest["foot_l"] as Vector3).y + (_rest["hips"] as Vector3).y - (_rest["thigh_l"] as Vector3).y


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
	if not _wide.has("pace"):
		_wide["pace"] = 0.0
		_wide["run"] = 0.0
	_wide["knees"] = clampf(-_leap / KNEES, 0.0, 1.0)
	if _air >= 0.0:
		_air_was = _air
	_wide["aloft"] = move_toward(float(_wide.get("aloft", 0.0)), 1.0 if _air >= 0.0 else 0.0, _dt / (0.10 if _air >= 0.0 else 0.35))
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
	var breath: float = _wide["breath"]
	var wrist: float = _wide["wrist"]
	var sign_: float = _wide["sign"]
	var still := 1.0 - pace
	var side := 1.0 if n.ends_with("_l") else -1.0
	match n:
		"hips":
			g = Vector3(2.0 * pace + 4.0 * run + 0.55 * _push.z, 0.0, -0.5 * _push.x + 60.0 * _sway * still)
		"spine":
			g = Vector3(1.0 * pace + 2.5 * run + 0.35 * _push.z + 0.5 * breath, 0.0, -0.35 * _push.x - 45.0 * _sway * still)
		"chest":
			g = Vector3(0.5 + 1.0 * pace + 1.5 * run + 0.3 * _push.z - 0.9 * breath + 3.0 * wrist, 0.10 * clampf(_wide["yaw"], -60.0, 60.0) + 1.5 * _drift(4, 0.12) * still + 4.0 * wrist,
				-0.3 * _push.x + rad_to_deg(_turn) * -0.012)
		"head":
			g = Vector3(clampf(float(_wide["pitch"]) * 0.75, -26.0, 30.0) + 1.0 * _drift(6, 0.3), clampf(float(_wide["yaw"]) * 0.72, -58.0, 58.0) + 1.5 * _drift(7, 0.25), 1.6 * _drift(8, 0.2) - 0.05 * rad_to_deg(_turn) * 0.4)
			g = g.lerp(Vector3(17, 15, 3), wrist)
		"helmet":
			g = Vector3(clampf(float(_wide["pitch"]) * 0.14, -5.0, 5.0), clampf(float(_wide["yaw"]) * 0.30, -24.0, 24.0), 0.0)
			g = g.lerp(Vector3(5, 8, 0), wrist)
		"arm_l", "arm_r":
			g = Vector3(ARM.x - 0.9 * _push.z, 0.0, (ARM.z + 1.3 * breath + 2.5 * pace - 2.0 * run) * side + 0.8 * _push.x)
			g += Vector3(1.4 * _drift(9 + side, 0.15), 0, 1.2 * _drift(11 + side, 0.13)) * still
			if side > 0.0:
				g = g.lerp(WRIST_ARM, wrist)
			if sign_ > 0.0 and (side < 0.0 or _sign == "both"):
				g = g.lerp((WAVE_ARM if _sign == "wave" else GIVE_ARM) * Vector3(1, side, side), sign_)
		"fore_l", "fore_r":
			g = Vector3(FORE.x, (FORE.y - 6.0 * pace - 10.0 * run) * side, 0.0)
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
	g = _goal_of_leap(n, side, g)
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


## What a jump makes of a bone's goal `g` (degrees): bent over into the knees,
## the arms out and up when it goes, and slowly down again.
func _goal_of_leap(n: String, side: float, g: Vector3) -> Vector3:
	var knees: float = _wide["knees"]
	var up: float = _wide["aloft"]
	if knees <= 0.0 and up <= 0.0:
		return g
	match n:
		"hips":
			g.x += 9.0 * knees + 3.0 * up
		"spine":
			g.x += 10.0 * knees + 3.0 * up
		"chest":
			g.x += 6.0 * knees + 2.0 * up
		"head":
			g.x -= 17.0 * knees + 6.0 * up
		"arm_l", "arm_r":
			var busy := maxf(float(_wide["wrist"]) if side > 0.0 else 0.0, float(_wide["sign"]) if side < 0.0 or _sign == "both" else 0.0)
			g.x += 22.0 * knees * (1.0 - busy)
			g = g.lerp(Vector3(ARM.x - _key(AIR_ARM, _air_was), 0.0, (ARM.z + _key(AIR_OUT, _air_was)) * side), up * (1.0 - busy))
		"fore_l", "fore_r":
			var busy := maxf(float(_wide["wrist"]) if side > 0.0 else 0.0, float(_wide["sign"]) if side < 0.0 or _sign == "both" else 0.0)
			g.x = lerpf(g.x, -_key(AIR_ELBOW, _air_was), up * (1.0 - busy))
			g.x -= 10.0 * knees * (1.0 - busy)
	return g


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
	var hips := Basis.from_euler(_turned("hips"))
	var hip_o := Vector3(_sway, _hip_y + _leap, 0) + (_swing.get("at", Vector3.ZERO) as Vector3)
	hip_o.y -= _reach_down(hips, hip_o)
	_hips_at = hip_o
	_turn_bone("hips", hips.get_rotation_quaternion())
	skeleton.set_bone_pose_position(_bones["hips"], hip_o)
	for n: String in ["spine", "chest", "helmet", "head"]:
		_turn_bone(n, Quaternion.from_euler(_turned(n)))
	for s: String in SIDES:
		_show_leg(s, hips, hip_o)
		_show_arm(s)
	var a := smoothstep(0.0, 0.85, visor)
	var b := smoothstep(0.25, 1.0, visor)
	_turn_bone("glass_a", Quaternion(Vector3.RIGHT, deg_to_rad(-166.0) * (1.0 - a)))
	_turn_bone("glass_b", Quaternion(Vector3.RIGHT, deg_to_rad(-58.0) * (1.0 - b)))
	_show_head()


## The legs reach for the boots that stand: a boot behind the body lifts its
## heel as far as it takes, and for what is still missing the hips go down.
func _reach_down(hips: Basis, hip_o: Vector3) -> float:
	var most := 0.0
	for s: String in SIDES:
		var f: Foot = _feet[s]
		f.strain = 0.0
		if f.t >= 0.0 or _sits > 0.0 or _air >= 0.0:
			continue
		var from := hip_o + hips * ((_rest["thigh_" + s] as Vector3) - (_rest["hips"] as Vector3))
		var leg := REACH * _leg() * (1.0 - GIVES * f.leaves)
		var behind := (Basis(Vector3.UP, f.yaw - heading) * Vector3.BACK).dot(from - _to_body(f.at))
		var low := maxf(f.lies, 0.0)
		var high := maxf(low, deg_to_rad(UP) * smoothstep(0.0, 0.22, behind))
		var before := f.pulled
		_roll_to(f, f.lies)
		if from.distance_to(_to_body(_ankle(f))) > leg:
			for i in 8:
				_roll_to(f, (low + high) * 0.5)
				if from.distance_to(_to_body(_ankle(f))) > leg:
					low = f.roll
				else:
					high = f.roll
		f.pulled = move_toward(before, f.roll - f.lies, PULL * _dt)
		_roll_to(f, f.lies + f.pulled)
		var a := _to_body(_ankle(f))
		f.strain = maxf(0.0, from.y - a.y - sqrt(maxf(0.04, leg * leg - Vector2(a.x - from.x, a.z - from.z).length_squared())))
		most = maxf(most, f.strain)
	_dip = move_toward(_dip, lerpf(_dip, minf(most, 0.12), 1.0 - exp(-_dt * 22.0)), 1.3 * _dt)
	return _dip


func _roll_to(f: Foot, roll: float) -> void:
	f.roll = roll
	f.bend = clampf(roll, 0.0, deg_to_rad(FLAT))


func _show_leg(s: String, hips: Basis, hip_o: Vector3) -> void:
	var f: Foot = _feet[s]
	var j: Vector3 = _rest["thigh_" + s]
	var k: Vector3 = _rest["knee_" + s]
	var an: Vector3 = _rest["foot_" + s]
	var from := hip_o + hips * (j - (_rest["hips"] as Vector3))
	var to := _to_body(_ankle(f))
	if f.t >= 0.0 and _sits <= 0.0:                             # a leg in the air does not stretch to its end, the boot comes along
		var leg := _leg()
		var far := from.distance_to(to) / leg
		if far > LOOSE:
			to = (from + (to - from) / far * (LOOSE + (REACH - LOOSE) * (1.0 - exp((LOOSE - far) / (REACH - LOOSE))))).lerp(to, smoothstep(0.70, 1.0, f.t))
	var out := wrapf(f.yaw - heading, -PI, PI)
	var pole := Basis(Vector3.UP, out * 0.6 + 0.04 * float(SIGN[s])) * Vector3(0, 0, 1)
	if _sits > 0.0:
		pole = (pole + Vector3(0.10 * float(SIGN[s]), 0.8, 0) * _sits).normalized()
	var knee := joint(from, to, (k - j).length(), (an - k).length(), pole)
	var upper := axes(knee - from, pole)
	var down := (to - knee).normalized()
	var thigh := upper * axes(k - j, Vector3.BACK).transposed()
	var shin := Basis(upper.x, down, upper.x.cross(down)) * axes(an - k, Vector3.BACK).transposed()           # a knee is a hinge
	var foot := Basis(Vector3.UP, out - TOE_OUT * float(SIGN[s])) * Basis(Vector3.RIGHT, f.roll)
	var q := (hips.transposed() * thigh).get_rotation_quaternion()
	var bend := (thigh.transposed() * shin).get_rotation_quaternion()
	_turn_bone("thigh_" + s, q)
	_turn_bone("tasset_" + s, Quaternion.IDENTITY.slerp(q, 0.80))
	_turn_bone("shin_" + s, bend)
	_turn_bone("knee_" + s, Quaternion.IDENTITY.slerp(bend, 0.5))
	_turn_bone("foot_" + s, (shin.transposed() * foot).get_rotation_quaternion())
	_turn_bone("toe_" + s, Quaternion(Vector3.RIGHT, -f.bend))


func _show_arm(s: String) -> void:
	var arm := Quaternion.from_euler(_turned("arm_" + s))
	var fore := Quaternion.from_euler(_turned("fore_" + s))
	var hand := Quaternion.from_euler(_pose["hand_" + s])
	if s == "r" and _reach_t >= 0.0:
		var e := sin(PI * clampf(_reach_t / REACH_TIME, 0.0, 1.0))
		e = smoothstep(0.0, 0.85, e)
		var hold := [_to_body(_reach_at)]
		if _reach_along != Vector3.ZERO:
			var up := Basis(Vector3.UP, -heading) * _reach_along
			var lies: Basis = _arm_to(s, _round_stick(s, hold[0], up)[0])[2]          # the hand goes on straight from the forearm
			hold = _round_stick(s, hold[0], up, lies * ((_rest["hand_" + s] as Vector3) - (_rest["fore_" + s] as Vector3)))
		var to := _arm_to(s, hold[0])
		arm = arm.slerp(to[0], e)
		fore = fore.slerp(to[1], e)
		hand = hand.slerp(Quaternion.from_euler(Vector3(-0.25, 0, 0)) if hold.size() < 2 else ((to[2] as Basis).transposed() * (hold[1] as Basis)).get_rotation_quaternion(), e)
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
