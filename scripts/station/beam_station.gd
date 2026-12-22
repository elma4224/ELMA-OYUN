class_name BeamStation
extends Node3D
## The tractor beam at the left window: sitting down, the stones drifting past
## outside, and pulling one in.
##
## The ring follows the mouse. Holding the button pulls whatever is in the
## ring; the stone wanders and has to be kept inside. Pulling strains the
## beam: when the ring turns red it is time to let go for a moment. Too much
## haste snaps the beam, a stone left outside the ring slips away. Nothing is
## lost but the stone; the belt brings the next one.

signal closed
signal stone_caught(info: Dictionary)
signal stone_lost(why: String)             # "snap" the beam broke, "slip" it left the ring

const VIEW := [Vector3(-4.32, 1.40, -3.42), Vector3(-4.32, 1.50, -5.04), 60.0]   # eye, look-at, fov
const GLIDE := 0.7
const INTAKE := Vector3(-4.32, 0.62, -5.75)     # the hatch under the sill, outside
const EMITTER := Vector3(-4.32, 1.02, -5.45)
const RING := 4.3                               # half angle of the ring, degrees
const REACH := 6.2                              # metres from the eye
const NEAR := 4.0                               # stones drift between NEAR and FAR
const FAR := 7.4
const STONES := 4
const GRAB_TIME := 0.45                         # seconds in the ring before the beam holds
const PULL := 1.05                              # m/s
const STRAIN_UP := 0.33                         # per second of pulling
const STRAIN_DOWN := 0.62
const REST_HOLD := 1.7                          # seconds a held stone waits without a pull
const SNAP_WAIT := 1.3
const OUT_OF_RING := 0.75                       # seconds a stone may leave the ring
const RADIUS := Vector2(0.15, 0.225)            # drawn size of a light and a heavy stone
## How restless each shell is in the beam, and how hard it pulls.
const TEMPER := {
	"standart_gri": [0.30, 1.0], "kumtasi_kehribar": [0.24, 0.85], "arduvaz_mavi": [0.38, 1.0],
	"demir_murdum": [0.26, 1.35], "buz_kabuk": [0.55, 0.95], "ani_tasi": [0.16, 0.7],
}

enum Mode { OFF, ENTER, ON, LEAVE }

var state: GameState
var room: WorkshopRoom
var mode := Mode.OFF
var stones: Array[Dictionary] = []              # {node, info, pos, vel, spin, r, phase, gone}
var held := {}                                  # the stone in the beam
var under := {}                                 # the stone in the ring
var aim := Vector3(0, 0, -1)                    # where the ring points (room space, unit)
var pulling := false
var strain := 0.0
var hud: BeamHud
var _grab := 0.0
var _idle := 0.0
var _outside := 0.0
var _wait := 0.0
var _t := 0.0
var _clock := 0.0
var _from := Transform3D.IDENTITY
var _from_fov := 60.0
var _rng := RandomNumberGenerator.new()
var _cone: MeshInstance3D
var _lamp: SpotLight3D
var _next := 0.0
var _hum: AudioStreamPlayer


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "BeamStation"
	_rng.randomize()
	_lamp = SpotLight3D.new()
	_lamp.name = "Searchlight"
	_lamp.position = Vector3(-5.6, 3.6, -5.5)
	_lamp.spot_range = 24.0
	_lamp.spot_angle = 48.0
	_lamp.spot_attenuation = 0.7
	_lamp.light_color = Color("fff0d6")
	_lamp.light_energy = 14.0
	_lamp.visible = false
	add_child(_lamp)
	_lamp.look_at_from_position(_lamp.position, Vector3(-3.6, 1.6, -11.0), Vector3.UP)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 0.07
	mesh.height = 1.0
	mesh.radial_segments = 40
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	_cone = MeshInstance3D.new()
	_cone.name = "Beam"
	_cone.mesh = mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/beam.gdshader")
	_cone.material_override = m
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cone.visible = false
	add_child(_cone)
	_hum = AudioStreamPlayer.new()
	_hum.name = "Hum"
	if AudioServer.get_bus_index("Efekt") >= 0:
		_hum.bus = "Efekt"
	if ResourceLoader.exists("res://assets/audio/sfx/beam_loop.ogg"):
		_hum.stream = load("res://assets/audio/sfx/beam_loop.ogg")
	add_child(_hum)


func is_open() -> bool:
	return mode != Mode.OFF


# --- sitting down and standing up -------------------------------------------------------

func enter() -> void:
	if mode != Mode.OFF:
		return
	room.player.set_busy(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN
	mode = Mode.ENTER
	_t = 0.0
	_from = room.camera.transform
	_from_fov = room.camera.fov
	_lamp.visible = true
	while stones.size() < STONES:
		_add_stone(true)
	hud = BeamHud.new()
	add_child(hud)
	hud.setup(self)
	var at := room.camera.get_viewport().get_visible_rect().size / 2.0 if room.camera.is_inside_tree() else Vector2(640, 360)
	hud.move_ring(at)


func leave() -> void:
	if mode != Mode.ON:
		return
	hold(false)
	_let_go("")
	mode = Mode.LEAVE
	_t = 0.0
	_from = room.camera.transform
	_from_fov = room.camera.fov
	if hud != null:
		hud.queue_free()
		hud = null


static func view_transform() -> Transform3D:
	var pos: Vector3 = VIEW[0]
	return Transform3D(Basis.looking_at(VIEW[1] - pos, Vector3.UP), pos)


func _glide(delta: float) -> bool:
	_t = minf(1.0, _t + delta / GLIDE)
	var k := 0.5 - 0.5 * cos(PI * _t)
	var to := view_transform() if mode == Mode.ENTER else room.player.eye_transform()
	var fov: float = VIEW[2] if mode == Mode.ENTER else room.player.walk_fov
	room.camera.transform = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), _from.origin.lerp(to.origin, k))
	room.camera.fov = lerpf(_from_fov, fov, k)
	return _t >= 1.0


func _process(delta: float) -> void:
	step(delta)


## One moment at the beam (called every frame, or by the tests).
func step(delta: float) -> void:
	match mode:
		Mode.OFF:
			return
		Mode.ENTER:
			if _glide(delta):
				mode = Mode.ON
		Mode.LEAVE:
			if _glide(delta):
				mode = Mode.OFF
				_lamp.visible = false
				for s in stones:
					(s["node"] as Node3D).queue_free()
				stones.clear()
				room.player.set_busy(false)
				closed.emit()
				return
	_clock += delta
	_drift(delta)
	if mode == Mode.ON:
		_work(delta)
	_show_beam()


# --- the stones outside -----------------------------------------------------------------

func ring_angle() -> float:
	return deg_to_rad(RING * (1.4 if state.has_flag("strong_beam") else 1.0))


func reach() -> float:
	return REACH * CharacterData.effect(state.character, "beam", 1.0)


## A stone drifts in from one side; the first ones already hang in the window.
func _add_stone(anywhere := false) -> void:
	var info := state.roll_geode()
	var due := StoryData.next_memory(state)
	var singing := stones.any(func(s: Dictionary) -> bool: return s["info"]["memory"] != "")
	if due != "" and not singing and _rng.randf() < 0.45:
		info = {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": due}
	add_stone_at(info, Vector3.INF, anywhere)


func add_stone_at(info: Dictionary, at := Vector3.INF, anywhere := false) -> Dictionary:
	var eye: Vector3 = VIEW[0]
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var d := _rng.randf_range(NEAR, FAR)
	var speed := _rng.randf_range(0.26, 0.52)
	var x := (_rng.randf_range(-0.55, 0.55) if anywhere else -side * 0.80) * d
	var pos := eye + Vector3(x, d * tan(deg_to_rad(_rng.randf_range(-5.0, 25.0))), -d)
	if at != Vector3.INF:
		pos = at
	var r := lerpf(RADIUS.x, RADIUS.y, clampf((float(info["grams"]) - 60.0) / 110.0, 0.0, 1.0))
	var node := HangarProps.whole_geode(info["shell"], r, _rng.randi_range(0, 359))
	add_child(node)
	node.position = pos
	var s := {"node": node, "info": info, "pos": pos, "vel": Vector3(side * speed, _rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.04, 0.04)),
		"spin": Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * 0.35, "r": r, "phase": _rng.randf() * TAU, "gone": false}
	stones.append(s)
	return s


func _drift(delta: float) -> void:
	var eye: Vector3 = VIEW[0]
	for s in stones.duplicate():
		if s != held:
			s["pos"] += (s["vel"] as Vector3) * delta
		var node := s["node"] as Node3D
		node.position = s["pos"]
		node.rotation += (s["spin"] as Vector3) * delta
		var rel := (s["pos"] as Vector3) - eye
		if s != held and (absf(rel.x) > -rel.z * 0.95 + 0.6 or rel.y > -rel.z * 0.95 or rel.y < rel.z * 0.7 or -rel.z > FAR + 3.0):
			_remove(s)
	if stones.size() < STONES:
		_next -= delta
		if _next <= 0.0:
			_next = _rng.randf_range(1.0, 2.8)
			_add_stone()


func _remove(s: Dictionary) -> void:
	stones.erase(s)
	(s["node"] as Node3D).queue_free()
	if under == s:
		under = {}


## Angle between the ring's middle and a stone, less a part of the stone itself.
func offset_of(s: Dictionary) -> float:
	var rel := (s["pos"] as Vector3) - (VIEW[0] as Vector3)
	return maxf(0.0, aim.angle_to(rel) - 0.5 * atan(float(s["r"]) / rel.length()))


func distance_of(s: Dictionary) -> float:
	return ((s["pos"] as Vector3) - (VIEW[0] as Vector3)).length()


# --- pulling ----------------------------------------------------------------------------

func hold(on: bool) -> void:
	if on and (mode != Mode.ON or _wait > 0.0):
		return
	if on and not pulling and state.bin.size() >= state.bin_size() and (under.is_empty() or under["info"]["memory"] == ""):
		if hud != null:
			hud.tell("Kutu dolu, hepsi alet bekliyor. Kutuya bakıp birini bırak." if state.is_blocked() else "Cevher kutusu dolu. Önce tezgâha.")
		UiSounds.play("deny")
		return
	if on != pulling:
		pulling = on
		if on:
			UiSounds.play("beam_on")


func _work(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
	if held.is_empty():
		_seek(delta)
	else:
		_pull(delta)
	if _hum.stream != null:
		var want := pulling or not held.is_empty()
		if want and not _hum.playing:
			_hum.play()
		_hum.volume_db = move_toward(_hum.volume_db, -9.0 if want else -50.0, delta * 90.0)
		_hum.pitch_scale = lerpf(0.86, 1.28, strain)
		if not want and _hum.volume_db <= -49.0 and _hum.playing:
			_hum.stop()


## Nothing held yet: find the stone in the ring; the button makes the beam take it.
func _seek(delta: float) -> void:
	strain = move_toward(strain, 0.0, STRAIN_DOWN * delta)
	var best := ring_angle()
	under = {}
	for s in stones:
		var a := offset_of(s)
		if a < best:
			best = a
			under = s
	if pulling and not under.is_empty() and distance_of(under) <= reach():
		_grab += delta
		if _grab >= GRAB_TIME:
			held = under
			_idle = 0.0
			_outside = 0.0
			_grab = 0.0
			UiSounds.play("beam_grab")
	else:
		_grab = maxf(0.0, _grab - delta * 2.0)


func _pull(delta: float) -> void:
	var s := held
	under = s
	var temper: Array = TEMPER.get(s["info"]["shell"], [0.3, 1.0])
	var weight: float = float(temper[1]) * lerpf(0.85, 1.2, clampf((float(s["info"]["grams"]) - 60.0) / 110.0, 0.0, 1.0))
	var to := INTAKE - (s["pos"] as Vector3)
	# the stone wanders sideways in the beam, less so close to the hatch
	var far := clampf(to.length() / 3.0, 0.15, 1.0)
	var t := _clock * 1.25 + float(s["phase"])
	var wander := Vector3(sin(t) + 0.6 * sin(t * 2.3 + 1.0), 0.75 * cos(t * 0.83) + 0.4 * sin(t * 1.9), 0.0) * float(temper[0]) * far
	s["pos"] += wander * delta
	# the ring nudges it the way the player leads
	var rel := (s["pos"] as Vector3) - (VIEW[0] as Vector3)
	var led := aim * rel.length() - rel
	led.z = 0.0
	s["pos"] += led.limit_length(0.5) * 0.9 * delta
	var off := offset_of(s)
	if pulling:
		_idle = 0.0
		var speed := PULL * (1.45 if state.has_flag("strong_beam") else 1.0) / weight
		s["pos"] += to.normalized() * minf(speed * delta, to.length())
		strain += STRAIN_UP * weight * (1.0 + 0.7 * minf(off / ring_angle(), 1.5)) * delta
	else:
		_idle += delta
		strain = maxf(0.0, strain - STRAIN_DOWN * delta)
		s["pos"] += Vector3(0, 0.02, -0.12) * delta
	# close to the hatch the ring no longer matters: the station has it
	var near := (INTAKE - (s["pos"] as Vector3)).length()
	_outside = _outside + delta if off > ring_angle() and near > 1.1 else maxf(0.0, _outside - delta * 2.0)
	if near < 0.42:
		_take(s)
	elif strain >= 1.0:
		_wait = SNAP_WAIT
		_let_go("snap")
	elif _outside >= OUT_OF_RING or _idle >= REST_HOLD:
		_let_go("slip")


func _take(s: Dictionary) -> void:
	held = {}
	strain = minf(strain, 0.5)
	pulling = false
	_remove(s)
	if state.caught(s["info"]):
		UiSounds.play("beam_catch")
		if hud != null:
			hud.caught(s["info"])
		stone_caught.emit(s["info"])


func _let_go(why: String) -> void:
	var s := held
	held = {}
	_grab = 0.0
	if s.is_empty():
		return
	var away := ((s["pos"] as Vector3) - INTAKE).normalized()
	s["vel"] = away * (1.5 if why == "snap" else 0.5) + Vector3(_rng.randf_range(-0.3, 0.3), 0.12, 0)
	if why == "":
		return
	pulling = false
	if why == "snap":
		strain = 0.35
		UiSounds.play("beam_snap")
	else:
		UiSounds.play("beam_slip")
	if hud != null:
		hud.tell("Işın koptu. Halka kızarınca bir nefes bırak." if why == "snap" else "Kaydı. Kayayı halkada tut.")
	stone_lost.emit(why)


func _show_beam() -> void:
	var on := mode == Mode.ON and (pulling or not held.is_empty())
	_cone.visible = on
	if not on:
		return
	var goal := aim * 9.0 + (VIEW[0] as Vector3)
	var wide := 9.0 * tan(ring_angle())
	if not held.is_empty():
		goal = held["pos"]
		wide = float(held["r"]) * 1.7
	elif not under.is_empty():
		wide = distance_of(under) * tan(ring_angle())
		goal = aim * distance_of(under) + (VIEW[0] as Vector3)
	var axis := goal - EMITTER
	var b := Basis.IDENTITY
	b.y = axis.normalized()
	b.x = Vector3.UP.cross(b.y).normalized()
	b.z = b.x.cross(b.y)
	_cone.transform = Transform3D(Basis(b.x * wide, axis, b.z * wide), EMITTER + axis / 2.0)
	var m := _cone.material_override as ShaderMaterial
	m.set_shader_parameter("strain", strain)
	m.set_shader_parameter("power", 1.0 if pulling else 0.45)


# --- input ------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if mode == Mode.OFF:
		return
	if event is InputEventMouseMotion:
		if hud != null:
			hud.move_ring((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		hold(event.pressed)
	elif event is InputEventKey and event.physical_keycode == KEY_SPACE and not event.echo:
		get_viewport().set_input_as_handled()
		hold(event.pressed)
	elif event.is_action_pressed("leave_bench") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		leave()
