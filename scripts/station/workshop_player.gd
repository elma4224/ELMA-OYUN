class_name WorkshopPlayer
extends CharacterBody3D
## Walking around the workshop (WALK), seen from behind the player's shoulder
## or through its own eyes, and the close view over the work mat for cracking
## geodes (BENCH), with a soft camera glide between them.
##
## WALK: WASD or the arrow keys walk, Shift walks a little faster, Space jumps,
## the mouse looks around, V changes between the two views (`third`). E uses what the
## centre dot points at: the bench (sits down at it), the consoles, the ore
## bin, the crates or the airlock door (they signal what was used; the game
## opens the matching screen).
## Esc frees the mouse, a click captures it again.
## BENCH: the camera rests over the mat and the mouse is free for the geode.
## Q stands up again.
## One camera serves both modes, so nothing jumps. While it glides, E, Q,
## clicks and Space are ignored, and the geode only takes hand input in BENCH.
## While a page, a visit or the drone has the player (set_busy), nobody walks
## and the mouse is free.
## A jump lifts the eyes and the figure (`hop`), not the body the physics know:
## that one stays on the floor, so nobody ends up on top of a shelf.

signal mode_changed(new_mode: String)
signal player_interacted(target_id: String)
signal view_changed(third: bool)

const WALK := "walk"
const BENCH := "bench"
## Physics layers: walls / floor / ceiling, solid props (bench, crates, ore
## bin) and the player body (nothing looks for it).
const LAYER_WORLD := 1
const LAYER_PROPS := 1 << 1
const LAYER_PLAYER := 1 << 2
const HELMET := 1.88                 # metres from the floor to its top
const LANDING := Vector2(8.0, 0.85)  # how the knees take a landing: quickness (1/s), damping
const JUMP_AGAIN := 0.18             # seconds a key pressed too early still counts
## Hint under the centre dot for each interactable (target id -> text).
const HINTS := {
	"workbench": "Tezgâh [E]",
	"geode_crate": "Cevher Kutusu [E]",
	"storage_crates": "Malzeme Kasası [E]",
	"trade_kiosk": "Ticaret Terminali [E]",
	"research_desk": "Araştırma Konsolu [E]",
	"drone_desk": "Dronu Uçur [E]",
	"drone_stand": "Dron Kaidesi [E]",
	"drone_stand_1": "Dron Kaidesi [E]",
	"drone_stand_2": "Dron Kaidesi [E]",
	"station_plan": "İstasyon Planı [E]",
	"airlock_door": "Hava Kilidi (Kilitli)",
	"power_unit": "Enerji Ünitesi [E]",
	"air_filter": "Hava Süzgeci [E]",
	"machine_stand": "Makineler [E]",
	"laser": "Lazer Platformu [E]",
	"stone_rack": "Taş Rafı [E]",
	"stone_stack": "İstif [E]",
	"order_desk": "Sipariş Masası [E]",
	"save_desk": "Yazı Masası [E]",
	"tea_rack": "Çay Rafı [E]",
	"crystal_reader": "Kristal Okuyucu [E]",
	"drift_map": "Kuşak Haritası [E]",
	"telescope": "Teleskop [E]",
	"guest_crate": "Konuk Sandığı [E]",
}

@export_group("Walk")
@export var walk_speed := 1.6        ## m/s: a heavy suit, sure steps
@export var sprint_speed := 3.3      ## m/s with Shift
@export var accel := 6.5             ## m/s² when speeding up: a soft start, no lurch
@export var decel := 8.5             ## m/s² when slowing down: stops soon, never slides like ice
@export var gravity := 9.8

@export_group("Jump")
@export var jump_height := 0.85      ## metres: out here not much pulls anybody back
@export var jump_pull := 3.7         ## m/s², so it takes its time coming down
@export var jump_crouch := 0.13      ## metres the knees give before it
@export var air_steer := 0.30        ## how much of `accel` is left without the floor

@export_group("Look")
@export var mouse_sensitivity := 0.0022  ## radians per mouse pixel
@export var pitch_limit_deg := 75.0      ## look up / down at most this far
@export var walk_fov := 68.0
@export var eye_height := 1.6            ## metres above the floor
@export var head_bob_enabled := true
@export var head_bob_amp := 0.025        ## metres, a gentle up and down while walking

@export_group("Behind the shoulder")
@export var chase_length := 2.25         ## metres from beside the head back to the camera
@export var chase_side := 0.46           ## the figure stands this far left of the centre dot
@export var chase_height := 1.56
@export var chase_fov := 62.0
@export var chase_time := 0.35           ## seconds from one view to the other
@export var chase_near := 0.50           ## closer than this to the head the figure is not drawn
@export var chase_half := 0.30           ## half the figure's width: so much of it stays in the picture beside the dot
@export var chase_trail := 10.0          ## how fast the camera catches up with somebody who sets off (1/s)

@export_group("Body")
@export var body_radius := 0.3
@export var body_height := 1.72

@export_group("Bench")
@export var transition_time := 0.5   ## camera glide between WALK and BENCH (ease in-out)
@export var transition_dip := 0.03   ## the camera sinks this much mid-glide: sitting down, standing up
@export var lean_time := 0.75        ## bending over the work, and back
@export var interact_distance := 2.0 ## the centre dot reaches this far
@export var start_mode := WALK

var mode := WALK
var yaw := 0.0                       # radians, around +Y (0 looks along -Z)
var pitch := 0.0                     # radians, up is positive
var target := ""                     # interactable under the centre dot
var mouse_captured := false
var camera: Camera3D
var ray: RayCast3D
var hud: WorkshopHud
var geode_bench: GeodeBench
var bench_view := Transform3D.IDENTITY
var bench_fov := 52.0
var busy := false                    # something else has the player: a page, a visit, the drone
var third := false                   # seen from behind the shoulder while walking
var led := false                    # the figure is at the drone's desk, somebody else moves it (PilotPlace)
var body: PlayerBody                 # the figure; without one there is only the view through its eyes
var facing := 0.0                    # yaw the figure turns to (0 looks along +Z)
var away := false                    # the camera is somewhere else (a visit, the telescope): no figure
var hints := HINTS.duplicate()       # the game may change a line (somebody waits at the airlock)
## What Esc does while playing; without it Esc only frees the mouse.
var on_escape := Callable()
## Looks for a stone where the dot points: func(id, from, dir, reach) -> bool
## (StoneHold). Then the target is "stone".
var finder := Callable()

var leaning := false                 # bent over the work on the bench
var hop := 0.0                       # metres the jump holds the player up; below zero: in the knees
var leap := ""                       # "" on the floor, "down" into the knees, "push", "air", "land"

var _leap_t := 0.0
var _rise := 0.0                     # m/s, + is up
var _deep := 0.0                     # how far down before this jump
var _from_hop := 0.0
var _hop_went := 0.0                 # the last physics step
var _hop_lag := 0.0                  # as _lag
var _lifted := 0.0                   # how far the camera behind the shoulder has come up with it
var _soon := 0.0                     # seconds a jump asked for in the air is still wanted
var _use_after := false              # E in the air: done once the boots are down

var _lean_from := Transform3D.IDENTITY
var _lean_to := Transform3D.IDENTITY
var _lean_fov := Vector2.ZERO        # from, to
var _lean_t := 1.0
var _moving_to := ""                 # mode the camera glides to, "" when still
var _t := 0.0
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _from_fov := 0.0
var _to_fov := 0.0
var _bob_phase := 0.0
var _bob_weight := 0.0
var _back := 0.0                     # 0 through the eyes .. 1 behind the shoulder
var _boom := 1.0                     # how much of the way back is free of walls
var _ball: SphereShape3D
var _went := Vector3.ZERO            # the last physics step
var _lag := Vector3.ZERO             # from `position` to where the player is drawn, between two physics steps
var _close := false                  # the camera is too close behind the head to draw the figure
var _trail := Vector3.ZERO           # from there to where the camera behind the shoulder still is
var _seen_at := Vector3.ZERO


## Wires the player to the room's camera and bench. Call before adding it to
## the tree. `look` is (yaw, pitch) in degrees.
func setup(p_camera: Camera3D, p_bench_view: Transform3D, p_bench_fov: float, p_geode_bench: GeodeBench, spawn: Vector3, look: Vector2) -> void:
	KeyMap.apply()
	camera = p_camera
	bench_view = p_bench_view
	bench_fov = p_bench_fov
	geode_bench = p_geode_bench
	collision_layer = LAYER_PLAYER
	collision_mask = LAYER_WORLD | LAYER_PROPS
	floor_snap_length = 0.1
	var shape := CollisionShape3D.new()
	shape.name = "Body"
	var capsule := CapsuleShape3D.new()
	capsule.radius = body_radius
	capsule.height = body_height
	shape.shape = capsule
	shape.position = Vector3(0, body_height / 2.0, 0)
	add_child(shape)
	_ball = SphereShape3D.new()
	_ball.radius = 0.15
	ray = RayCast3D.new()
	ray.name = "InteractRay"
	ray.target_position = Vector3(0, 0, -interact_distance)
	ray.collision_mask = LAYER_WORLD | LAYER_PROPS
	camera.add_child(ray)
	hud = WorkshopHud.new()
	hud.name = "Hud"
	add_child(hud)
	position = spawn
	yaw = deg_to_rad(look.x)
	pitch = deg_to_rad(look.y)
	facing = yaw + PI
	enter_mode(start_mode)


## Gives the player a figure. It stands where the player stands.
func set_body(p_body: PlayerBody) -> void:
	body = p_body
	add_child(body)
	body.place(position, facing)
	_show_body()


func _ready() -> void:
	ray.add_exception(self)
	_set_mouse(mouse_captured)


func is_transitioning() -> bool:
	return _moving_to != ""


## A page opens over the game, or closes again: the player stands still, the
## geode waits and the mouse is free meanwhile.
func set_busy(on: bool) -> void:
	if busy == on:
		return
	busy = on
	velocity = Vector3.ZERO
	_bob_weight = 0.0
	if on:
		hud.show_none()
		geode_bench.set_input_enabled(false)
		_set_mouse(false)
	elif mode == BENCH:
		hud.show_bench()
		geode_bench.set_input_enabled(true)
	else:
		camera.transform = eye_transform()
		camera.fov = view_fov()
		_set_mouse(true)
		_update_target()


## Puts the player in `m` at once, without a glide (start of the scene, tests).
func enter_mode(m: String) -> void:
	_moving_to = ""
	mode = BENCH if m == BENCH else WALK
	_stop_leaning()
	_on_the_floor()
	_lifted = 0.0
	if mode == BENCH:
		camera.transform = bench_view
		camera.fov = bench_fov
		geode_bench.set_input_enabled(true)
		hud.show_bench()
		_set_mouse(false)
	else:
		_bob_weight = 0.0
		_boom = 1.0
		camera.transform = eye_transform()
		camera.fov = view_fov()
		geode_bench.set_input_enabled(false)
		target = ""
		hud.show_walk("")
		_set_mouse(true)


## E: uses what the centre dot points at. The bench starts the glide to BENCH;
## the ore bin and the crates only report it. Returns whether anything was used.
func interact() -> bool:
	if mode != WALK or is_transitioning() or busy:
		return false
	var id := current_target()
	if id == "":
		return false
	if leap in ["down", "push", "air"]:
		_use_after = true
		return true
	if body != null and _back > 0.0 and id != "workbench":
		var p := ray.get_collision_point()
		facing = atan2(p.x - position.x, p.z - position.z)
		body.reach(p)
	player_interacted.emit(id)
	if id == "workbench":
		_glide_to(BENCH)
	return true


## Space: up, higher and slower than anybody would at home.
func jump() -> bool:
	if mode != WALK or is_transitioning() or busy or not is_on_floor():
		return false
	if leap in ["down", "push", "air"]:
		_soon = JUMP_AGAIN
		return false
	leap = "down"
	_leap_t = 0.0
	_from_hop = hop
	_soon = 0.0
	_deep = jump_crouch * lerpf(1.0, 0.55, _hurry())
	return true


## 0 at a walk .. 1 at a run.
func _hurry() -> float:
	return clampf(inverse_lerp(walk_speed, sprint_speed, Vector2(velocity.x, velocity.z).length()), 0.0, 1.0)


## 0 .. 1 through the air, -1 with the boots on the floor.
func aloft() -> float:
	return clampf(0.5 - 0.5 * _rise / sqrt(2.0 * jump_pull * jump_height), 0.0, 1.0) if leap == "air" else -1.0


## One step of a jump: into the knees, off the floor, up and down, and the knees
## once more.
func _leap_on(delta: float) -> void:
	var was := hop
	_soon = maxf(0.0, _soon - delta)
	_leap_t += delta
	var top := sqrt(2.0 * jump_pull * jump_height)
	match leap:
		"down":
			var time := lerpf(0.11, 0.07, _hurry())
			hop = lerpf(_from_hop, -_deep, smoothstep(0.0, 1.0, _leap_t / time))
			if _leap_t >= time:
				leap = "push"
				_leap_t -= time
		"push":                                                 # evenly quicker, until it is fast enough at the top
			hop = -_deep + 0.25 * top * top / _deep * _leap_t * _leap_t
			if hop >= 0.0:
				leap = "air"
				_rise = top
		"air":
			_rise -= jump_pull * delta
			hop += _rise * delta
			var ahead := Vector3(velocity.x, 0, velocity.z)
			var roof := _roof(position)
			if ahead.length() > 0.3:                            # a door on the way: down in time
				if hop > _roof(position + ahead * 0.30):
					_rise = minf(_rise, -2.0)
				roof = minf(roof, _roof(position + ahead * delta))
			if hop > roof:
				hop = maxf(roof, minf(was, hop) - 3.0 * delta)
				_rise = minf(_rise, 0.0)
			if hop <= 0.0:
				leap = "land"
				_leap_t = 0.0
		"land":
			var quick := LANDING.x * lerpf(1.0, 1.4, _hurry())
			_rise -= (hop * quick + 2.0 * LANDING.y * _rise) * quick * delta
			hop += _rise * delta
			if absf(hop) < 0.002 and absf(_rise) < 0.02:
				_on_the_floor()
	_hop_went = hop - was
	if leap == "land":
		if _soon > 0.0 and not busy:
			jump()
		elif _use_after:
			_use_after = false
			interact()


## How high a jump may go at `at` before the helmet meets something.
func _roof(at: Vector3) -> float:
	var way := Vector3(0, jump_height + 0.4, 0)
	return maxf(0.0, 1.5 + way.y * free_way(at + Vector3(0, 1.5, 0), way) + _ball.radius - HELMET)


## No jump any more, at once.
func _on_the_floor() -> void:
	leap = ""
	hop = 0.0
	_rise = 0.0
	_hop_went = 0.0
	_hop_lag = 0.0
	_soon = 0.0
	_use_after = false


## Q: stands up from the bench and glides back to the walking eye.
func leave_bench() -> bool:
	if mode != BENCH or is_transitioning() or busy:
		return false
	_glide_to(WALK)
	return true


## At the bench the eyes go down to `view` (room coordinates), where the work
## is; with p_fov 0 back to where the whole bench is seen.
func lean(view: Transform3D, p_fov: float) -> void:
	if mode != BENCH or is_transitioning():
		return
	leaning = p_fov > 0.0
	_lean_from = camera.transform
	_lean_to = view if leaning else bench_view
	_lean_fov = Vector2(camera.fov, p_fov if leaning else bench_fov)
	_lean_t = 0.0
	if transition_time <= 0.0:
		_lean(1.0)


func _lean(by: float) -> void:
	_lean_t = minf(1.0, _lean_t + by)
	var k := 0.5 - 0.5 * cos(PI * _lean_t)
	camera.transform = Transform3D(Basis(_lean_from.basis.get_rotation_quaternion().slerp(_lean_to.basis.get_rotation_quaternion(), k)),
		_lean_from.origin.lerp(_lean_to.origin, k))
	camera.fov = lerpf(_lean_fov.x, _lean_fov.y, k)


## V: from behind the shoulder to the player's own eyes and back.
func set_third(on: bool, at_once := false) -> void:
	third = on and body != null
	if at_once:
		_back = 1.0 if third else 0.0
		_boom = 1.0
		if mode == WALK and not is_transitioning() and not busy:
			camera.transform = eye_transform()
			camera.fov = view_fov()
		_show_body()


## The interactable straight ahead within interact_distance, or "". Behind the
## shoulder the ray starts beside the player, not at the camera: what stands
## between the two is not in reach.
func current_target() -> String:
	if ray == null or not ray.is_inside_tree():
		return ""
	var skip := 0.0
	if _back > 0.0:
		skip = maxf(0.0, (shown_at() + Vector3(0, chase_height + _lifted, 0) - camera.position).dot(-camera.basis.z))
	ray.position = Vector3(0, 0, -skip)
	ray.target_position = Vector3(0, 0, -interact_distance - 0.25 * _back)
	ray.force_raycast_update()
	var c := ray.get_collider()
	if c == null or not c.has_meta("interact_id"):
		return ""
	var id: String = c.get_meta("interact_id")
	if finder.is_valid() and finder.call(id, ray.global_position, -ray.global_basis.z, ray.target_position.length()):
		return "stone"
	return id


## Turns the view towards a point in the room (tools, tests).
func look_at_point(p: Vector3) -> void:
	for i in 12 if _back > 0.0 else 1:                          # the camera swings round the shoulder while it turns
		var d := p - (position + Vector3(0, eye_height + shown_hop(), 0) if _back <= 0.0 else eye_transform().origin)
		yaw = atan2(-d.x, -d.z)
		pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -deg_to_rad(pitch_limit_deg), deg_to_rad(pitch_limit_deg))
	if mode == WALK and not is_transitioning():
		camera.transform = eye_transform()


## The camera is outside the figure (behind its shoulder, or on its way there).
func is_outside() -> bool:
	return _back > 0.0


func view_fov() -> float:
	return lerpf(walk_fov, chase_fov, smoothstep(0.0, 1.0, _back))


## How much of `way` (0 .. 1) a small ball can go from `at` before a wall or a prop stops it.
func free_way(at: Vector3, way: Vector3) -> float:
	if not is_inside_tree() or way.length() < 0.01:
		return 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform = Transform3D(Basis.IDENTITY, at)
	q.motion = way
	q.collision_mask = LAYER_WORLD | LAYER_PROPS
	q.exclude = [get_rid()]
	return get_world_3d().direct_space_state.cast_motion(q)[0]


## Where the player is drawn.
func shown_at() -> Vector3:
	return position + _lag


## How far off the floor (or down in its knees) it is drawn.
func shown_hop() -> float:
	return hop + _hop_lag


## How far beside the head the camera stands with `back` metres between them: the
## less room there is, the more it moves in behind the figure, or half of it
## would stand outside the picture.
func _beside(back: float) -> float:
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(16, 9)
	return clampf(back * tan(deg_to_rad(chase_fov) / 2.0) * size.x / maxf(size.y, 1.0) - chase_half, 0.0, chase_side)


## Beside the head and back along the look, as far as there is room.
func _chase(b: Basis) -> Transform3D:
	var k := smoothstep(0.0, 1.0, _back)
	var neck := shown_at() + _trail * k + Vector3(0, lerpf(eye_height + shown_hop(), chase_height + _lifted, k), 0)
	var side := Basis(Vector3.UP, yaw) * Vector3(_beside(chase_length * _boom) * k, 0, 0)
	var pivot := neck + side * free_way(neck, side)
	var way := b.z * chase_length * k
	return Transform3D(b, pivot + way * minf(_boom, free_way(pivot, way)))


## Where the walking camera sits and looks: behind the shoulder, or in the
## player's eyes with the bob of the head.
func eye_transform() -> Transform3D:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	if _back > 0.0:
		return _chase(b)
	var lift := 0.0
	var sway := 0.0
	if head_bob_enabled:
		lift = sin(_bob_phase * 2.0) * head_bob_amp * _bob_weight
		sway = sin(_bob_phase) * head_bob_amp * 0.4 * _bob_weight
	var side := Basis(Vector3.UP, yaw) * Vector3(sway, 0, 0)
	return Transform3D(b, shown_at() + Vector3(0, eye_height + shown_hop() + lift, 0) + side)


## One step of walking: `wish` is the stick / key direction (x right, y back),
## turned by the view's yaw. Speeds up with accel, slows down with decel.
func move_step(delta: float, wish: Vector2, sprint := false) -> void:
	if wish.length() > 1.0:
		wish = wish.normalized()
	var dir := Basis(Vector3.UP, yaw) * Vector3(wish.x, 0, wish.y)
	var want := Vector2(dir.x, dir.z) * (sprint_speed if sprint else walk_speed)
	var h := Vector2(velocity.x, velocity.z)
	var grip := accel if want.length_squared() > 0.0001 else decel
	if leap == "air":                                           # nothing to push against, and nothing that brakes
		grip = accel * air_steer if want.length_squared() > 0.0001 else decel * 0.05
	h = h.move_toward(want, grip * delta)
	velocity.x = h.x
	velocity.z = h.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := is_on_floor() and speed > 0.15 and leap != "air"
	_bob_weight = move_toward(_bob_weight, clampf(speed / walk_speed, 0.0, 1.0) if moving else 0.0, delta * 4.0)
	if moving:
		_bob_phase = fmod(_bob_phase + delta * TAU * speed / PlayerBody.stride_at(speed), TAU)
	if leap != "":
		_leap_on(delta)


func _physics_process(delta: float) -> void:
	if busy and leap != "" and mode == WALK and not away and not led:            # a page opened: down it comes all the same
		_leap_on(delta)
		_hop_lag = 0.0
		camera.transform = eye_transform()
	if mode != WALK or is_transitioning() or busy:
		return
	var before := position
	var wish := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	move_step(delta, wish, Input.is_action_pressed("sprint"))
	_went = (position - before).limit_length(0.2)
	_lag = Vector3.ZERO
	_hop_lag = 0.0
	camera.transform = eye_transform()
	_update_target()


## The camera on its way behind the shoulder. A wall pushes it close at once,
## and it takes its time to go back out.
func _swing_back(delta: float) -> void:
	_back = move_toward(_back, 1.0 if third else 0.0, delta / maxf(chase_time, 0.001))
	if _back <= 0.0:
		_boom = 1.0
		return
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	var neck := shown_at() + _trail + Vector3(0, chase_height + _lifted, 0)
	var side := Basis(Vector3.UP, yaw) * Vector3(chase_side, 0, 0)
	var room := free_way(neck + side * free_way(neck, side), b.z * chase_length)
	_boom = room if room < _boom else move_toward(_boom, room, delta * 1.3)


## The figure walks along with the player: it turns the way it goes, and
## through its own eyes the way it looks.
func move_body(delta: float) -> void:
	if body == null:
		return
	if led:
		_show_body()
		return
	var v := velocity if mode == WALK and not is_transitioning() and not busy else Vector3.ZERO
	if _back <= 0.0:
		facing = yaw + PI
	elif Vector2(v.x, v.z).length() > 0.3:
		facing = atan2(v.x, v.z)
	body.leap(shown_hop(), aloft())
	body.walk_with(delta, shown_at(), v, facing, Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD)
	if _bob_weight > 0.0:
		_bob_phase = body.beat()                                # the head goes up and down with the boots that are heard
	_show_body()


## Not at the bench or while a visit has the camera, only as a shadow through
## its own eyes, and never so close that the helmet fills the picture.
func _show_body() -> void:
	if body == null:
		return
	var how := "whole"
	if away or mode == BENCH and not is_transitioning():
		how = "none"
	else:
		_close = camera.position.distance_to(body.head_point()) < chase_near + (0.08 if _close else 0.0)
		if _close:
			how = "shadow"
	body.show_as(how)


func _process(delta: float) -> void:
	advance(delta)
	if _lean_t < 1.0 and not busy:
		_lean(delta / maxf(lean_time, 0.001))
	if mode == WALK and not is_transitioning() and not busy:
		_lag = _went * (Engine.get_physics_interpolation_fraction() - 1.0)
		_hop_lag = _hop_went * (Engine.get_physics_interpolation_fraction() - 1.0) if leap != "" else 0.0
		_follow(minf(delta, 0.05))
	move_body(minf(delta, 0.05))


## The camera, every frame: smooth also on a screen faster than the physics.
func _follow(delta: float) -> void:
	var now := shown_at()
	var moved := now - _seen_at
	_seen_at = now
	_trail = ((_trail - moved) * exp(-delta * chase_trail)).limit_length(0.3) if moved.length() < 0.5 else Vector3.ZERO
	_lifted = lerpf(_lifted, 0.60 * maxf(shown_hop(), 0.0) + 0.35 * minf(shown_hop(), 0.0), 1.0 - exp(-delta * 9.0))
	_swing_back(delta)
	camera.transform = eye_transform()
	camera.fov = view_fov()


## Moves the camera glide on by `delta` seconds (called every frame).
func advance(delta: float) -> void:
	if not is_transitioning():
		return
	_t = minf(1.0, _t + delta / maxf(transition_time, 0.001))
	var k := 0.5 - 0.5 * cos(PI * _t)
	var q := _from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), k)
	var o := _from.origin.lerp(_to.origin, k) - Vector3(0, transition_dip * sin(PI * k), 0)
	camera.transform = Transform3D(Basis(q), o)
	camera.fov = lerpf(_from_fov, _to_fov, k)
	if _t >= 1.0:
		_arrive()


func _unhandled_input(event: InputEvent) -> void:
	if busy:
		return
	var still := not is_transitioning()
	if event is InputEventMouseMotion:
		if mode == WALK and still and mouse_captured:
			yaw = wrapf(yaw - event.relative.x * mouse_sensitivity, -PI, PI)
			pitch = clampf(pitch - event.relative.y * mouse_sensitivity, -deg_to_rad(pitch_limit_deg), deg_to_rad(pitch_limit_deg))
			camera.transform = eye_transform()
		return
	if mode == BENCH and still and geode_bench.takes_key(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interact()
	elif event.is_action_pressed("leave_bench"):
		get_viewport().set_input_as_handled()
		leave_bench()
	elif event.is_action_pressed("drone_up"):
		if mode == WALK and still:
			get_viewport().set_input_as_handled()
			jump()
	elif event.is_action_pressed("view"):
		if mode == WALK and body != null:
			get_viewport().set_input_as_handled()
			set_third(not third)
			view_changed.emit(third)
	elif event.is_action_pressed("ui_cancel"):
		if on_escape.is_valid():
			if still:
				get_viewport().set_input_as_handled()
				on_escape.call()
		elif mode == WALK and still and mouse_captured:
			get_viewport().set_input_as_handled()
			_set_mouse(false)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if mode == WALK:
			get_viewport().set_input_as_handled()
			if still and not mouse_captured:
				_set_mouse(true)


func _glide_to(m: String) -> void:
	_moving_to = m
	_t = 0.0
	_stop_leaning()
	_on_the_floor()
	geode_bench.set_input_enabled(false)
	hud.show_none()
	_from = camera.transform
	_from_fov = camera.fov
	if m == BENCH:
		velocity = Vector3.ZERO
		_to = bench_view
		_to_fov = bench_fov
	else:
		_bob_weight = 0.0
		_boom = 1.0
		_to = eye_transform()
		_to_fov = view_fov()
	if transition_time <= 0.0:
		_arrive()


func _stop_leaning() -> void:
	leaning = false
	_lean_t = 1.0
	geode_bench.sat_up()


func _arrive() -> void:
	camera.transform = _to
	camera.fov = _to_fov
	mode = _moving_to
	_moving_to = ""
	if mode == BENCH:
		_set_mouse(false)
		geode_bench.set_input_enabled(true)
		hud.show_bench()
	else:
		_set_mouse(true)
		target = ""
		_update_target()
	mode_changed.emit(mode)


func _update_target() -> void:
	target = current_target()
	hud.show_walk(hints.get(target, ""))


func _set_mouse(captured: bool) -> void:
	mouse_captured = captured
	if is_inside_tree() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE
