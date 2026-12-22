class_name WorkshopPlayer
extends CharacterBody3D
## First-person walk around the workshop (WALK) and the close view over the
## work mat for cracking geodes (BENCH), with a soft camera glide between them.
##
## WALK: WASD or the arrow keys walk, Shift walks a little faster, the mouse
## looks around. E uses what the centre dot points at: the bench (sits down at
## it), the consoles, the ore bin, the crates or the airlock door (they signal
## what was used; the game opens the matching screen).
## Esc frees the mouse, a click captures it again.
## BENCH: the camera rests over the mat and the mouse is free for the geode.
## Q stands up again.
## One camera serves both modes, so nothing jumps. While it glides, E, Q,
## clicks and Space are ignored, and the geode only takes hand input in BENCH.
## While a page, a visit or the beam has the player (set_busy), nobody walks
## and the mouse is free.

signal mode_changed(new_mode: String)
signal player_interacted(target_id: String)

const WALK := "walk"
const BENCH := "bench"
## Physics layers: walls / floor / ceiling, solid props (bench, crates, ore
## bin) and the player body (nothing looks for it).
const LAYER_WORLD := 1
const LAYER_PROPS := 1 << 1
const LAYER_PLAYER := 1 << 2
## Hint under the centre dot for each interactable (target id -> text).
const HINTS := {
	"workbench": "Tezgâh [E]",
	"geode_crate": "Cevher Kutusu [E]",
	"storage_crates": "Malzeme Kasası [E]",
	"trade_kiosk": "Ticaret Terminali [E]",
	"research_desk": "Araştırma Konsolu [E]",
	"beam_console": "Çekim Işını [E]",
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
	"drone_dock": "Dron Yuvaları [E]",
	"drift_map": "Kuşak Haritası [E]",
	"telescope": "Teleskop [E]",
}
## Key bindings, added to the input map when missing (physical keys, so they
## sit in the same place on any keyboard layout).
const KEYS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"interact": [KEY_E],
	"leave_bench": [KEY_Q],
}

@export_group("Walk")
@export var walk_speed := 3.0        ## m/s (the hangar is 14.4 m wide)
@export var sprint_speed := 4.4      ## m/s with Shift
@export var accel := 9.0             ## m/s² when speeding up: a soft start, no lurch
@export var decel := 11.0            ## m/s² when slowing down: stops soon, never slides like ice
@export var gravity := 9.8

@export_group("Look")
@export var mouse_sensitivity := 0.0022  ## radians per mouse pixel
@export var pitch_limit_deg := 75.0      ## look up / down at most this far
@export var walk_fov := 68.0
@export var eye_height := 1.6            ## metres above the floor
@export var head_bob_enabled := true
@export var head_bob_amp := 0.025        ## metres, a gentle up and down while walking
@export var head_bob_freq := 0.9         ## bob cycles per second at walk speed (two steps each)

@export_group("Body")
@export var body_radius := 0.3
@export var body_height := 1.72

@export_group("Bench")
@export var transition_time := 0.5   ## camera glide between WALK and BENCH (ease in-out)
@export var transition_dip := 0.03   ## the camera sinks this much mid-glide: sitting down, standing up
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
var busy := false                    # something else has the player: a page, a visit, the beam
var hints := HINTS.duplicate()       # the game may change a line (somebody waits at the airlock)
## What Esc does while playing; without it Esc only frees the mouse.
var on_escape := Callable()

var _moving_to := ""                 # mode the camera glides to, "" when still
var _t := 0.0
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _from_fov := 0.0
var _to_fov := 0.0
var _bob_phase := 0.0
var _bob_weight := 0.0


## Adds the movement and interaction keys to the input map if they are missing.
static func ensure_input_actions() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


## Wires the player to the room's camera and bench. Call before adding it to
## the tree. `look` is (yaw, pitch) in degrees.
func setup(p_camera: Camera3D, p_bench_view: Transform3D, p_bench_fov: float, p_geode_bench: GeodeBench, spawn: Vector3, look: Vector2) -> void:
	ensure_input_actions()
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
	enter_mode(start_mode)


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
		camera.fov = walk_fov
		_set_mouse(true)
		_update_target()


## Puts the player in `m` at once, without a glide (start of the scene, tests).
func enter_mode(m: String) -> void:
	_moving_to = ""
	mode = BENCH if m == BENCH else WALK
	if mode == BENCH:
		camera.transform = bench_view
		camera.fov = bench_fov
		geode_bench.set_input_enabled(true)
		hud.show_bench()
		_set_mouse(false)
	else:
		_bob_weight = 0.0
		camera.transform = eye_transform()
		camera.fov = walk_fov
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
	player_interacted.emit(id)
	if id == "workbench":
		_glide_to(BENCH)
	return true


## Q: stands up from the bench and glides back to the walking eye.
func leave_bench() -> bool:
	if mode != BENCH or is_transitioning() or busy:
		return false
	_glide_to(WALK)
	return true


## The interactable straight ahead within interact_distance, or "".
func current_target() -> String:
	if ray == null or not ray.is_inside_tree():
		return ""
	ray.force_raycast_update()
	var c := ray.get_collider()
	if c != null and c.has_meta("interact_id"):
		return c.get_meta("interact_id")
	return ""


## Turns the view towards a point in the room (tools, tests).
func look_at_point(p: Vector3) -> void:
	var d := p - (position + Vector3(0, eye_height, 0))
	yaw = atan2(-d.x, -d.z)
	pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -deg_to_rad(pitch_limit_deg), deg_to_rad(pitch_limit_deg))
	if mode == WALK and not is_transitioning():
		camera.transform = eye_transform()


## Where the walking camera sits and looks, head bob included.
func eye_transform() -> Transform3D:
	var b := Basis.from_euler(Vector3(pitch, yaw, 0))
	var lift := 0.0
	var sway := 0.0
	if head_bob_enabled:
		lift = sin(_bob_phase * 2.0) * head_bob_amp * _bob_weight
		sway = sin(_bob_phase) * head_bob_amp * 0.4 * _bob_weight
	var side := Basis(Vector3.UP, yaw) * Vector3(sway, 0, 0)
	return Transform3D(b, position + Vector3(0, eye_height + lift, 0) + side)


## One step of walking: `wish` is the stick / key direction (x right, y back),
## turned by the view's yaw. Speeds up with accel, slows down with decel.
func move_step(delta: float, wish: Vector2, sprint := false) -> void:
	if wish.length() > 1.0:
		wish = wish.normalized()
	var dir := Basis(Vector3.UP, yaw) * Vector3(wish.x, 0, wish.y)
	var want := Vector2(dir.x, dir.z) * (sprint_speed if sprint else walk_speed)
	var h := Vector2(velocity.x, velocity.z)
	h = h.move_toward(want, (accel if want.length_squared() > 0.0001 else decel) * delta)
	velocity.x = h.x
	velocity.z = h.y
	velocity.y = 0.0 if is_on_floor() else velocity.y - gravity * delta
	move_and_slide()
	var speed := Vector2(velocity.x, velocity.z).length()
	var moving := is_on_floor() and speed > 0.15
	_bob_weight = move_toward(_bob_weight, clampf(speed / walk_speed, 0.0, 1.0) if moving else 0.0, delta * 4.0)
	if moving:
		_bob_phase = fmod(_bob_phase + delta * PI * head_bob_freq * speed / walk_speed * 2.0, TAU)


func _physics_process(delta: float) -> void:
	if mode != WALK or is_transitioning() or busy:
		return
	var wish := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	move_step(delta, wish, Input.is_action_pressed("sprint"))
	camera.transform = eye_transform()
	_update_target()


func _process(delta: float) -> void:
	advance(delta)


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
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		interact()
	elif event.is_action_pressed("leave_bench"):
		get_viewport().set_input_as_handled()
		leave_bench()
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
		_to = eye_transform()
		_to_fov = walk_fov
	if transition_time <= 0.0:
		_arrive()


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
