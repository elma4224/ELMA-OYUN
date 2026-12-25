class_name OpeningFilm
extends Node3D
## How it began, before the first time the player gets up from the floor: the
## Eklips in the belt, Zuva at the window, the stone from behind, the lamps
## going out, the fall onto the small moon, and coming to. It plays in the room
## of the game that is about to start, with its own ship, sky and figure, and
## puts everything back at the end. Esc skips it.

signal finished(skipped: bool)
signal struck                                   # the stone: the music stops

## id and seconds; the words are StoryData.FILM.
const SCENES := [["kusak", 11.0], ["pencere", 7.2], ["carpma", 4.9], ["karanlik", 5.0], ["dusus", 8.0], ["uyanis", 12.6]]
const TURN := 5.7                               # in the belt: the second picture, from behind
const HIT := 2.6                                # the stone reaches the engine
const LAND := 4.3                               # the hull touches the ground
const STOP := 7.0                               # and lies still
const ROCKS := 210                              # stones of the belt on their way
const SPEED := 15.0                             # m/s past the stones of the belt
const DROPS := [0.30, 0.72, 1.08, 1.34]         # the lamps go, with the sound of `lights_out`
const BACK := [3.5, 4.7, 5.5, 6.1]              # and come back
const RISE := 6.9                               # up from the floor
const UP := 9.9
const TOUCH := 64.0                             # where the hull meets the ground, behind the place it stands
const LYING := Vector3(0.34, 0.25, 3.55)        # the head on the floor
const SOUND := "res://assets/audio/film/%s.ogg"

var room: WorkshopRoom
var frame: FilmFrame
var playing := false
var scene := -1
var at := 0.0                                   # seconds into the scene
var _place := ""
var _hid: Array[Node3D] = []
var _stream: Node3D                             # the stones they fly through
var _rocks: Array[Dictionary] = []              # {node, axis, spin, turn, size}
var _striker: MeshInstance3D
var _chips: Array[Dictionary] = []              # {node, at, vel, axis, spin}
var _smoke: FilmBits
var _dust: FilmBits
var _sparks: FilmBits
var _fires: Array[Dictionary] = []              # one for each engine: {throat, flame, lamp}
var _flash: OmniLight3D
var _alarm: OmniLight3D
var _cabin: OmniLight3D                         # makes the windows warm from far off
var _voices: Array[AudioStreamPlayer] = []
var _engine: AudioStreamPlayer
var _burn := [1.0, 1.0]                         # how the engines run
var _cough := [0.0, 0.0]
var _shake := 0.0
var _clock := 0.0
var _owed := 0.0                                # puffs not thrown yet
var _done := {}                                 # what happens once in a scene
var _sun_was := Basis.IDENTITY
var _third := false
var _rng := RandomNumberGenerator.new()


# --- before it starts -----------------------------------------------------------------------------

func setup(p_room: WorkshopRoom) -> void:
	name = "OpeningFilm"
	room = p_room
	_rng.seed = 21
	frame = FilmFrame.new()
	add_child(frame)
	room.outside.build()
	_build_stream()
	_build_engines()
	_smoke = FilmBits.new()
	_smoke.setup("Smoke", 130, false, {"lit": Color("78727c"), "shade": Color("211f29"), "soft": 1.6})
	add_child(_smoke)
	_dust = FilmBits.new()
	_dust.setup("Dust", 170, false, {"lit": Color("cdbfb4"), "shade": Color("5c5668"), "soft": 2.4})
	add_child(_dust)
	_sparks = FilmBits.new()
	_sparks.setup("Sparks", 260, true)
	add_child(_sparks)
	_dust.material_override.render_priority = 1      # all three hang at one place: without this their order is chance
	_sparks.material_override.render_priority = 2
	_flash = _lamp("Flash", Color("ffc78a"), 46.0)
	_cabin = OmniLight3D.new()
	_cabin.name = "Cabin"
	_cabin.light_color = Color("ffcf94")
	_cabin.omni_range = 11.0
	_cabin.light_energy = 0.0
	_cabin.light_cull_mask = 1 | RoomLight.SHADE_LAYER
	_cabin.position = Vector3(-1.6, 3.2, -1.6)
	add_child(_cabin)
	_alarm = OmniLight3D.new()
	_alarm.name = "Alarm"
	_alarm.light_color = Color("ff7a3c")
	_alarm.omni_range = 9.0
	_alarm.light_energy = 0.0
	_alarm.position = Vector3(0.0, 4.2, 5.6)
	add_child(_alarm)
	for i in 7:
		_voices.append(_voice("Voice%d" % i, &"Efekt"))
	_engine = _voice("Engines", &"Ortam")
	if ResourceLoader.exists(SOUND % "engines"):
		_engine.stream = load(SOUND % "engines")
		(_engine.stream as AudioStreamOggVorbis).loop = true


func _voice(n: String, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = n
	p.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	add_child(p)
	return p


func _lamp(n: String, colour: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.light_color = colour
	l.omni_range = reach
	l.light_energy = 0.0
	l.light_cull_mask = BeltField.LAYER
	add_child(l)
	return l


## The belt they fly through: far more than drifts past the windows later, laid
## once and moved as a whole. The way of the ship and of the cameras is free.
func _build_stream() -> void:
	_stream = Node3D.new()
	_stream.name = "Stream"
	room.hangar.space.add_child(_stream)
	var clear := [Vector2(-21, 4), Vector2(-7, 5), Vector2(10.5, 4.5)]
	var skins := []
	for kind in 4:
		skins.append(SpaceView.boulder_skin(kind))
	while _rocks.size() < ROCKS:
		var i := _rocks.size()
		var a := _rng.randf() * TAU
		var r := 14.0 + 130.0 * pow(_rng.randf(), 1.5)
		var p := Vector3(cos(a) * r * 1.35, sin(a) * r * 0.62, lerpf(130.0, -430.0, (i + _rng.randf()) / ROCKS))
		var size := lerpf(0.35, 2.0, _rng.randf()) if r < 34.0 else lerpf(0.9, 8.5, pow(_rng.randf(), 2.2))
		if absf(p.x) < 11.0 + size and absf(p.y) < 10.0 + size or clear.any(func(c: Vector2) -> bool: return Vector2(p.x, p.y).distance_to(c) < size + 3.4):
			continue
		var kind := _rng.randi() % 4
		var node := _stone(_stream, "Rock%d" % i, kind, skins[kind], size, SpaceView.FACES[2] if r < 34.0 or size > 5.0 else SpaceView.FACES[0])
		node.position = p
		_rocks.append({"node": node, "size": size, "axis": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), "spin": _rng.randf_range(-0.35, 0.35), "turn": Basis.from_euler(Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * TAU)})
	_striker = _stone(self, "Striker", 2, skins[2], 2.3)
	for i in 26:
		var kind := i % 4
		var node := _stone(self, "Chip%d" % i, kind, skins[kind], 0.2, SpaceView.FACES[0])
		_chips.append({"node": node, "size": lerpf(0.10, 0.62, pow(_rng.randf(), 1.8)), "at": Vector3.ZERO, "vel": Vector3.ZERO, "axis": Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized(), "spin": _rng.randf_range(2.0, 7.0)})
	_stream.visible = false


func _stone(parent: Node3D, n: String, kind: int, skin: Material, size: float, most := 0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = SpaceView.boulder(kind, most)
	mi.material_override = skin
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * size
	parent.add_child(mi)
	mi.visible = parent == _stream
	return mi


## The fire in the two bells. It hangs on the hull and goes where the hull goes.
func _build_engines() -> void:
	for i in 2:
		var mouth: Vector3 = ShipHull.ENGINES[i]
		var throat := MeshInstance3D.new()
		throat.name = "Throat%d" % i
		var card := QuadMesh.new()
		card.size = Vector2.ONE * ShipHull.BELL * 2.0
		throat.mesh = card
		throat.material_override = _fire("film_throat", i)
		throat.position = mouth + Vector3(0, 0, -0.55)
		var flame := MeshInstance3D.new()
		flame.name = "Flame%d" % i
		flame.mesh = QuadMesh.new()
		flame.material_override = _fire("jet_flame", i)
		(flame.material_override as ShaderMaterial).set_shader_parameter("wide", 1.18)
		flame.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled_local(Vector3(1.0, 9.0, 1.0)), mouth + Vector3(0, 0, 3.4))
		flame.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 2, 4))
		var halo := MeshInstance3D.new()
		halo.name = "Halo%d" % i
		var wide := QuadMesh.new()
		wide.size = Vector2.ONE * ShipHull.BELL * 5.6
		halo.mesh = wide
		halo.material_override = _fire("jet_glow", i)
		(halo.material_override as ShaderMaterial).set_shader_parameter("core", Color("ff9a4a"))
		halo.position = mouth + Vector3(0, 0, 0.35)
		var lamp := OmniLight3D.new()
		lamp.name = "Fire%d" % i
		lamp.light_color = Color("ffb06a")
		lamp.omni_range = 9.0
		lamp.light_cull_mask = BeltField.LAYER
		lamp.position = mouth + Vector3(0, 0, 1.7)
		for n: Node3D in [throat, flame, halo, lamp]:
			if n is GeometryInstance3D:
				(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			room.outside.hull.add_child(n)
		_fires.append({"throat": throat, "flame": flame, "halo": halo, "lamp": lamp})


func _fire(shader: String, i: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = Kept.shader(shader)
	m.set_shader_parameter("seed", 1.7 * i)
	return m


# --- the timeline ------------------------------------------------------------------------------------

func begin() -> void:
	playing = true
	room.player.set_busy(true)
	room.player.set_process(false)              # the figure and the camera are moved from here
	_third = room.player.third
	room.player.set_third(false, true)
	room.player.hud.visible = false
	room.hands.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sun_was = room.light.sun.basis
	room.light.sun.shadow_caster_mask = 0xFFFFF                    # the falling ship turns its other sides to it
	frame.set_bars(1.0)
	frame.set_black(1.0)
	frame.show_hint()
	_next()


static func length() -> float:
	var sum := 0.0
	for s: Array in SCENES:
		sum += s[1]
	return sum


func _process(delta: float) -> void:
	if playing:
		step(minf(delta, 0.1))


func step(delta: float) -> void:
	_clock += delta
	at += delta
	if at >= float(SCENES[scene][1]):
		at -= float(SCENES[scene][1])
		if scene == SCENES.size() - 1:
			_end(false)
			return
		_next()
	var id: String = SCENES[scene][0]
	_shake = move_toward(_shake, 0.0, delta * 0.9 * maxf(_shake, 0.12))
	call("_" + id, at, delta)
	frame.say(StoryData.FILM[id], at)
	frame.step(delta)
	_fly_on(delta)


func _next() -> void:
	scene += 1
	_done.clear()
	_owed = 0.0


## True the first time `at` has passed `t` in this scene.
func _once(what: String, t: float) -> bool:
	if at < t or _done.has(what):
		return false
	_done[what] = true
	return true


func _unhandled_input(event: InputEvent) -> void:
	if not playing or event is InputEventMouseMotion or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()
	elif not event is InputEventKey or (event as InputEventKey).keycode != KEY_F11:
		get_viewport().set_input_as_handled()
		frame.show_hint()


## Which music fits (MusicBox.MOODS).
func mood() -> String:
	return "film" if scene < 2 or scene == 2 and at < HIT else "off"


func skip() -> void:
	if playing:
		_end(true)


## Everything back where the game expects it.
func _end(skipped: bool) -> void:
	playing = false
	_go("ship")
	_light_engines(0.0, 0.0)
	room.light.set_quarters([1.0, 1.0, 1.0, 1.0])
	room.light.sun.basis = _sun_was
	room.light.sun.shadow_caster_mask = 0xFFFFF & ~RoomLight.SHADE_LAYER
	var space := room.hangar.space
	space.transform = Transform3D.IDENTITY
	space.zuva.scale = Vector3.ONE * SpaceView.ZUVA_SCALE
	_stream.queue_free()
	for f in _fires:
		for n: Node3D in f.values():
			n.queue_free()
	room.outside.hull.transform = Transform3D.IDENTITY
	room.hands.visible = true
	room.player.hud.visible = true
	room.player.set_process(true)
	for p in _voices + [_engine]:
		_let_out(p)
	room.player.set_third(_third, skipped)      # after the whole film the camera draws back behind the shoulder by itself
	finished.emit(skipped)


## A sound that is still there dies away by itself after the film.
func _let_out(p: AudioStreamPlayer) -> void:
	if not p.playing or not p.is_inside_tree():
		return
	p.reparent(room)
	var t := p.create_tween()
	t.tween_property(p, "volume_db", -50.0, 0.7)
	t.tween_callback(p.queue_free)


# --- places ---------------------------------------------------------------------------------------------

## flight: outside, no ground, legs folded · wreck: the same without the hall
## behind the windows · moon: outside over the ground, still no legs · cabin:
## inside, in flight · ship: inside, as the game knows it.
func _go(place: String) -> void:
	if _place == place:
		return
	_place = place
	var hull := room.outside.hull
	var out := place in ["flight", "wreck", "moon"]
	if room.outside.open != out:
		room.outside.show_outside(out, [self])
	var home := place == "ship"
	var space := room.hangar.space
	space.moon.visible = home or place == "moon"
	_stream.visible = place in ["flight", "wreck", "cabin"]
	for n: String in ["Boulders", "Lane0", "Lane1", "Lane2", "Lane3"]:
		(space.get_node(n) as Node3D).visible = home
	for n in space.moon.things:                 # what the player put up out there comes later
		n.visible = home
	var pale := place == "moon"
	(_smoke.material_override as ShaderMaterial).set_shader_parameter("lit", Color("c4bab6") if pale else Color("78727c"))
	(_smoke.material_override as ShaderMaterial).set_shader_parameter("shade", Color("77708a") if pale else Color("211f29"))
	hull.legs.visible = home
	hull.tape.visible = home
	hull.panes.visible = place in ["wreck", "moon"]
	_show_hall(place not in ["wreck", "moon"])
	room.player.body.show_as("whole" if place == "cabin" else "none")
	for b in [_smoke, _dust, _sparks]:
		b.clear()
	for c in _chips:
		(c["node"] as Node3D).visible = false
	_striker.visible = false
	_flash.light_energy = 0.0
	_alarm.light_energy = 0.0
	_cabin.light_energy = 5.0 if place == "flight" else 0.0


## The hall and all that stands in it: gone while the hull flies about.
func _show_hall(on: bool) -> void:
	if on:
		for n in _hid:
			if is_instance_valid(n):
				n.visible = true
		if not _hid.is_empty():
			_hid.clear()
			room.tools.refresh()                 # what went to the belt meanwhile stays there
		return
	if not _hid.is_empty():
		return
	var all: Array[Node] = room.get_children() + room.hangar.get_children()
	for n in all:
		if n is Node3D and (n as Node3D).visible and n not in [self, room.hangar, room.hangar.space, room.outside, room.light, room.camera, room.player]:
			_hid.append(n)
			(n as Node3D).visible = false


func _look(from: Vector3, to: Vector3, fov: float, roll := 0.0) -> void:
	var b := Basis.looking_at(to - from, Vector3.UP) * Basis(Vector3.BACK, roll)
	var calm := not bool(GameSettings.get_value("bob"))       # who turned the swaying off gets little of it here too
	var j := _shake * _shake * (0.25 if calm else 1.0)
	var n := func(f: float, p: float) -> float: return sin(_clock * f + p) * 0.6 + sin(_clock * f * 2.3 + p * 2.0) * 0.4
	b = b * Basis.from_euler(Vector3(n.call(31.0, 0.0) * 0.045, n.call(27.0, 2.0) * 0.045, n.call(23.0, 4.0) * 0.05) * j)
	var sway := Vector3(sin(_clock * 0.53), sin(_clock * 0.71 + 1.0), sin(_clock * 0.43 + 2.0)) * 0.012
	room.camera.transform = Transform3D(b, from + sway + Vector3(n.call(29.0, 1.0), n.call(33.0, 3.0), n.call(25.0, 5.0)) * 0.10 * j)
	room.camera.fov = fov


static func _ease(a: float, b: float, t: float) -> float:
	return smoothstep(0.0, 1.0, clampf(inverse_lerp(a, b, t), 0.0, 1.0))


# --- the scenes: `t` seconds into each of them --------------------------------------------------------------

## The Eklips between the stones, then from behind with Zuva far ahead.
func _kusak(t: float, _delta: float) -> void:
	if _once("start", 0.0):
		_go("flight")
		_play_engines(-9.0)
	frame.set_black(1.0 - _ease(0.1, 1.7, t))
	_light_engines(1.0, 1.0)
	room.hangar.space.zuva.scale = Vector3.ONE * SpaceView.ZUVA_SCALE * 0.62
	if t < TURN:
		var k := t / TURN
		_look(Vector3(-23.0, 5.4, -15.5).lerp(Vector3(-19.5, 2.6, -18.5), k), Vector3(0.6, 0.6, -0.5).lerp(Vector3(0.2, 1.3, -1.5), k), 41.0)
	else:
		if _once("behind", TURN):
			_engine.volume_db = -3.0
		var k := (t - TURN) / (float(SCENES[0][1]) - TURN)
		_look(Vector3(-9.0, 6.6, 34.0).lerp(Vector3(-6.4, 4.8, 27.5), k), Vector3(1.8, 3.6, -60.0), 50.0)


## At the window, over the player's shoulder.
func _pencere(t: float, delta: float) -> void:
	if _once("start", 0.0):
		_go("cabin")
		_engine.volume_db = -17.0
		room.player.body.place(Vector3(0.05, 0, -3.75), PI)
	var k := _ease(0.0, 7.2, t)
	room.hangar.space.zuva.scale = Vector3.ONE * SpaceView.ZUVA_SCALE * lerpf(0.92, 1.0, k)
	room.player.body.walk_with(delta, Vector3(0.05, 0, -3.75), Vector3.ZERO, PI, Vector3(-0.10 + 0.05 * sin(t * 0.7), 0.10, -1.0))
	_look(Vector3(1.05, 1.62, -1.35).lerp(Vector3(0.85, 1.66, -1.75), k), Vector3(-0.55, 1.86, -6.0), 46.0)


## From behind: the engines, and the stone that comes past the camera.
func _carpma(t: float, delta: float) -> void:
	if _once("start", 0.0):
		_go("wreck")
		_engine.volume_db = -3.0
	var hull := room.outside.hull
	var bell: Vector3 = ShipHull.ENGINES[1]
	var from := Vector3(16.5, 9.5, 88.0)
	_striker.visible = t > 0.7 and t < HIT
	_striker.position = from.lerp(bell + Vector3(0.1, 0.3, 1.0), clampf((t - 0.7) / (HIT - 0.7), 0.0, 1.0))
	_striker.basis = Basis(Vector3(0.4, 0.8, 0.3).normalized(), t * 2.1).scaled(Vector3.ONE * 2.3)
	if _once("hit", HIT):
		_blow(bell)
	var after := maxf(0.0, t - HIT)
	if after > 0.0:
		# the right engine goes at once, the left one coughs and follows
		_light_engines(maxf(0.0, 1.0 - after * 1.7), 0.0, 1.0)
		_burn[0] = maxf(0.0, 1.05 - after * 0.55)
		var push := 1.0 - exp(-after * 1.6)
		hull.transform = Transform3D(Basis.from_euler(Vector3(0.05, -0.16, -0.13) * push), Vector3(-1.2, -0.3, -1.6) * push)
		_owed += delta * (30.0 * exp(-after * 0.7))
		while _owed >= 1.0:
			_owed -= 1.0
			var p := hull.transform * bell
			_smoke.throw(p + _smoke.near(Vector3.UP, 1.0) * 0.9, _smoke.near(Vector3(1.0, 0.45, 0.9), 0.5) * _smoke.dice(3.0, 7.5), _smoke.dice(1.3, 2.4), {"size": _smoke.dice(0.9, 1.9), "grow": 1.9, "drag": 0.7, "glow": 1.0 if after < 0.8 else 0.55, "thick": 0.92})
			if _smoke.dice(0.0, 1.0) < 0.6:
				_sparks.throw(p, _sparks.near(Vector3(0.3, 0.3, 1.0), 0.9) * _sparks.dice(6.0, 20.0), _sparks.dice(0.4, 1.1), {"size": _sparks.dice(0.02, 0.05), "drag": 0.5, "thick": 1.0})
	else:
		_light_engines(1.0, 1.0)
	_flash.light_energy = 26.0 * exp(-after * 9.0) + 3.2 * exp(-after * 1.8) * (0.7 + 0.3 * sin(_clock * 41.0)) if after > 0.0 else 0.0
	_look(Vector3(11.2, 4.4, 26.5).lerp(Vector3(10.4, 3.9, 25.0), _ease(0.0, 4.9, t)), Vector3(2.6, 1.3, 8.0), 47.0)


func _blow(p: Vector3) -> void:
	_shake = 1.25
	struck.emit()
	_play("hit", 0.0)
	_play("dying", -3.0)
	_engine.stop()
	_flash.position = p + Vector3(0.2, 0.4, 2.6)
	for i in 150:
		_sparks.throw(p + _sparks.near(Vector3.UP, 1.0) * 0.6, _sparks.near(Vector3(0.25, 0.30, 1.0), 1.1) * _sparks.dice(9.0, 46.0), _sparks.dice(0.35, 1.5), {"size": _sparks.dice(0.02, 0.07), "drag": 0.9, "thick": _sparks.dice(0.6, 1.3)})
	for i in 18:
		_smoke.throw(p + _smoke.near(Vector3.UP, 1.0) * 0.8, _smoke.near(Vector3(0.55, 0.25, 1.0), 0.9) * _smoke.dice(4.0, 14.0), _smoke.dice(0.6, 1.5), {"size": _smoke.dice(1.1, 2.3), "grow": 1.6, "drag": 2.0, "glow": 1.0, "thick": 0.95})
	for c in _chips:
		var node := c["node"] as MeshInstance3D
		node.visible = true
		c["at"] = p + Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.9, 0.9), 0.8)
		c["vel"] = (Vector3(0.35, 0.25, 1.0) + Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn() * 0.5) * 0.62).normalized() * _rng.randf_range(5.0, 21.0)


## Inside again, through the player's own eyes: the sky turns, the lamps go.
func _karanlik(t: float, _delta: float) -> void:
	if _once("start", 0.0):
		_go("cabin")
		room.player.body.show_as("shadow")
		room.outside.hull.transform = Transform3D.IDENTITY
		_light_engines(0.0, 0.0)
		_shake = 0.9
		_play("lights_out", -1.0, 1.0, DROPS[0])
		_play("alarm", -4.0, 1.0, 1.5)
	var q := []
	for i in 4:
		var d := t - float(DROPS[i])
		q.append(1.0 if d < -0.12 else (0.35 if d < -0.05 else (0.9 if d < 0.0 else maxf(0.0, 0.25 * exp(-d * 7.0)))))
	room.light.set_quarters([q[2], q[0], q[3], q[1]])
	# the ship tumbles: from in here it is the sky and the sun that turn
	var turn := (0.22 * t + 0.11 * t * t) * (1.0 if GameSettings.get_value("bob") else 0.45)
	var spin := Basis(Vector3(0.35, 0.25, 1.0).normalized(), turn)
	room.hangar.space.basis = spin
	room.light.sun.basis = Basis(Vector3(0.25, 1.0, 0.2).normalized(), -turn * 0.42) * _sun_was
	_alarm.light_energy = 2.6 * pow(maxf(0.0, sin((t - 1.5) * TAU / 1.36)), 2.0) if t > 1.5 else 0.0
	var turned := _ease(1.0, 2.5, t)
	var way := Vector3(-0.35, 0.02, -1.0).normalized().slerp(Vector3(-0.42, 0.03, 1.0).normalized(), turned) if turned < 1.0 else Vector3(-0.42, 0.03, 1.0).normalized()
	var eye := Vector3(0.25, 1.62, -3.5) + Vector3(0.25, -0.18, 0.35) * _ease(0.0, 0.5, t) + Vector3(0.0, -0.12, 0.0) * _ease(3.2, 5.0, t)
	_look(eye, eye + way, 66.0, 0.10 * sin(t * 1.3) * _ease(0.0, 0.6, t) + 0.10 * _ease(2.8, 5.0, t))


## Where the hull is `t` seconds into the fall.
static func hull_at(t: float) -> Transform3D:
	var ground := func(z: float) -> float: return MoonGround.height(OpeningFilm.track(z), z) + 3.50
	if t < LAND:
		var u := t / LAND
		var p0 := Vector3(235.0, 140.0, 300.0)
		var p1 := Vector3(track(TOUCH), ground.call(TOUCH), TOUCH)
		var v0 := Vector3(-92.0, -38.0, -48.0) * LAND
		var v1 := Vector3(-13.0, -15.0, -60.0) * LAND
		var a := 2.0 * u * u * u - 3.0 * u * u + 1.0
		var b := u * u * u - 2.0 * u * u + u
		var p := p0 * a + v0 * b + p1 * (1.0 - a) + v1 * (u * u * u - u * u)
		var level := _ease(LAND - 1.1, LAND, t)
		return Transform3D(Basis.from_euler(Vector3(lerpf(-0.20, 0.10, level), lerpf(1.05, 0.20, _ease(0.0, LAND, t)), (0.42 * sin(t * 1.9 + 0.4)) * (1.0 - level) + 0.09 * level)), p)
	var s := clampf((t - LAND) / (STOP - LAND), 0.0, 1.0)
	var z := TOUCH * (1.0 - s) * (1.0 - s)
	var d := t - LAND
	var hop := 1.5 * absf(sin(d * 3.3)) * exp(-d * 1.9)
	var yaw := atan(0.0032 * maxf(z - 8.0, 0.0) + (0.03 if z > 8.0 else 0.0))
	return Transform3D(Basis.from_euler(Vector3(0.10 * exp(-d * 1.4) * cos(d * 6.0), yaw + 0.05 * sin(d * 3.0) * exp(-d), 0.09 * exp(-d * 1.2) * cos(d * 4.0))), Vector3(track(z), lerpf(ground.call(z), -1.5, _ease(12.0, 0.0, z)) + hop, z))


## The track in the ground (build_moon.track_way): its middle at z.
static func track(z: float) -> float:
	var k := maxf(z - 8.0, 0.0)
	return 0.0016 * k * k + 0.03 * k


## From the ground: it comes over the hills, strikes and slides up to the camera.
func _dusus(t: float, delta: float) -> void:
	if _once("start", 0.0):
		_go("moon")
		room.hangar.space.basis = Basis.IDENTITY
		room.light.sun.basis = _sun_was
		room.light.set_quarters([1.0, 1.0, 1.0, 1.0])
		_play("fall", -2.0)
	var hull := room.outside.hull
	hull.transform = hull_at(t)
	_light_engines(0.0, 0.55 if t < LAND else 0.0, 1.0)
	var stern := hull.transform * (ShipHull.ENGINES[1] as Vector3)
	var speed := (hull_at(t + 0.02).origin - hull_at(t).origin) / 0.02
	_owed += delta * (30.0 if t < LAND else 0.0)
	while _owed >= 1.0:
		_owed -= 1.0
		_smoke.throw(stern - speed * delta * _smoke.dice(0.0, 1.0), speed * 0.10 + _smoke.near(Vector3.UP, 1.0) * 1.6, 4.0, {"size": _smoke.dice(2.6, 4.4), "grow": 1.9, "drag": 0.5, "glow": 1.1, "thick": 0.92})
	if _once("land", LAND):
		_shake = 0.9
		_play("crash", 0.0)
		_burst(hull.transform, 46, 1.0)
	if t > LAND and t < STOP + 0.2:
		_shake = maxf(_shake, 0.55 * (1.0 - (t - LAND) / (STOP - LAND) * 0.6))
		var push := clampf(speed.length() / 48.0, 0.0, 1.0)
		if _once("more%d" % int((t - LAND) * 12.0), 0.0):
			_burst(hull.transform, roundi(2.0 + 5.0 * push), 0.55 + 0.45 * push)
		for i in 2:
			_sparks.throw(hull.transform * Vector3(_sparks.dice(-5.0, 5.0), -3.7, _sparks.dice(-5.0, 7.0)), speed * 0.7 + _sparks.near(Vector3.UP, 0.8) * _sparks.dice(3.0, 12.0) * push, 0.7, {"size": 0.035, "drag": 0.6, "thick": push})
	if t > LAND + 1.0 and t < 7.6:                 # the cloud runs ahead of the hull
		var front := hull.transform.origin + Vector3(0, -3.6, -6.0)
		for i in 1:
			var side := _dust.dice(-1.0, 1.0)
			_dust.throw(front + Vector3(side * 11.0, _dust.dice(0.0, 2.0), _dust.dice(-3.0, 3.0)), Vector3(side * 7.0 - 5.0, _dust.dice(1.0, 4.5), -_dust.dice(9.0, 24.0)), 2.6, {"size": _dust.dice(4.0, 8.0), "grow": 1.6, "drag": 0.55, "thick": 0.95})
	var eye := Vector3(-6.5, MoonGround.height(-6.5, -24.0) + 1.5, -24.0)
	var aim := hull.transform.origin + Vector3(0, 0.6, 0) if t < LAND else hull.transform.origin.lerp(Vector3(0, 0.2, 0), _ease(LAND, STOP, t))
	_look(eye, aim, lerpf(27.0, 58.0, _ease(1.4, STOP, t)))
	frame.set_black(_ease(7.25, 7.8, t))


## Dust thrown up where the belly meets the ground.
func _burst(place: Transform3D, n: int, how: float) -> void:
	for i in n:
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := place * Vector3(side * _dust.dice(3.0, 8.0), -3.9, _dust.dice(-6.0, 8.0))
		p.y = MoonGround.height(p.x, p.z) + 0.6
		_dust.throw(p, Vector3(side * _dust.dice(3.0, 13.0), _dust.dice(2.0, 11.0), _dust.dice(-16.0, 3.0)) * how, _dust.dice(1.8, 3.4), {"size": _dust.dice(2.2, 5.2), "grow": 1.9, "drag": 0.8, "thick": 0.95})


## Coming to on the floor of the dark hall; the lamps come back, up again.
func _uyanis(t: float, _delta: float) -> void:
	if _once("start", 0.0):
		_go("ship")
		room.light.set_quarters([0.0, 0.0, 0.0, 0.0])
		_shake = 0.0
		frame.set_black(0.0)
		_play("coming_to", -2.0)
	# two short tries, then the eyes stay open
	var lids := 0.34 * _ease(1.5, 2.2, t) * (1.0 - _ease(2.4, 2.8, t)) + 0.62 * _ease(3.0, 3.7, t) * (1.0 - _ease(4.0, 4.3, t)) + _ease(4.4, 5.6, t)
	frame.set_eyes(lids if t < 5.7 else 1.0, 1.0 - _ease(3.0, 6.0, t))
	var q := []
	for i in 4:
		var d := t - float(BACK[i])
		if _once("lamp%d" % i, BACK[i]):
			_play("lamp_on", -5.0 - i, 0.94 + 0.05 * i)
		q.append(0.0 if d < 0.05 else (0.6 if d < 0.11 else (0.0 if d < 0.26 else (0.8 if d < 0.34 else (0.1 if d < 0.55 else 1.0)))))
	room.light.set_quarters([q[2], q[3], q[0], q[1]])
	if _once("rise", RISE - 0.2):
		_play("rise", -3.0)
	# from lying on the back to standing where the game begins
	var p := room.player
	var home := Transform3D(Basis.from_euler(Vector3(p.pitch, p.yaw, 0)), p.position + Vector3(0, p.eye_height, 0))
	var up := _ease(RISE, UP, t)
	var sit := _ease(RISE, RISE + 1.3, t)
	var eye := LYING.lerp(Vector3(0.22, 0.92, 3.5), sit).lerp(home.origin, _ease(RISE + 1.1, UP, t))
	var lying := Basis.from_euler(Vector3(1.02 - 0.10 * _ease(4.4, 6.6, t), 0.20 - 0.14 * sin(t * 0.45), 0.20))
	var bent := Basis.from_euler(Vector3(-0.42 + 0.12 * sin(t * 2.0), -0.10, 0.06))
	var b := Basis(lying.get_rotation_quaternion().slerp(bent.get_rotation_quaternion(), sit).slerp(home.basis.get_rotation_quaternion(), _ease(RISE + 1.0, UP + 0.6, t)))
	eye.y -= 0.05 * sin(PI * up)
	room.camera.transform = Transform3D(b, eye + Vector3(0, 0.006 * sin(t * 1.7), 0))
	room.camera.fov = lerpf(62.0, p.walk_fov, _ease(RISE, UP, t))
	frame.set_bars(1.0 - _ease(float(SCENES[5][1]) - 0.7, float(SCENES[5][1]), t))


# --- what flies ------------------------------------------------------------------------------------------------

func _fly_on(delta: float) -> void:
	if _stream.visible and _place != "cabin" or scene == 1:
		_stream.position.z += SPEED * delta
	if _stream.visible:
		for r in _rocks:
			(r["node"] as Node3D).basis = (Basis(r["axis"], _clock * float(r["spin"])) * (r["turn"] as Basis)).scaled(Vector3.ONE * float(r["size"]))
	var eye := room.camera.position
	_smoke.step(delta, eye)
	_dust.step(delta, eye)
	_sparks.step(delta, eye)
	for c in _chips:
		var node := c["node"] as MeshInstance3D
		if node.visible:
			c["at"] = (c["at"] as Vector3) + (c["vel"] as Vector3) * delta
			node.transform = Transform3D(Basis(c["axis"], _clock * float(c["spin"])).scaled(Vector3.ONE * float(c["size"])), c["at"])
	for i in 2:
		var f := _fires[i]
		var on: float = _burn[i]
		for n: String in ["throat", "flame", "halo"]:
			var mi := f[n] as MeshInstance3D
			mi.visible = on > 0.004 and room.outside.open
			(mi.material_override as ShaderMaterial).set_shader_parameter("power", on * float({"throat": 1.0, "flame": 0.75, "halo": 0.30}[n]))
			(mi.material_override as ShaderMaterial).set_shader_parameter("cough" if n == "throat" else "choke", _cough[i])
		(f["lamp"] as OmniLight3D).light_energy = 2.4 * on * (0.95 + 0.05 * sin(_clock * 39.0 + i))


## Left and right engine, 0 .. 1; `cough`: how unevenly they run.
func _light_engines(left: float, right: float, cough := 0.0) -> void:
	_burn = [left, right]
	_cough = [cough, cough]


# --- sounds ------------------------------------------------------------------------------------------------------

func _play_engines(db: float) -> void:
	_engine.volume_db = db
	if DisplayServer.get_name() != "headless" and _engine.stream != null:
		_engine.play()


## `wait`: seconds until it is heard.
func _play(n: String, db: float, pitch := 1.0, wait := 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(SOUND % n):
		return
	for p in _voices:
		if not p.playing and not p.has_meta("waits"):
			p.stream = load(SOUND % n)
			p.volume_db = db
			p.pitch_scale = pitch
			if wait <= 0.0:
				p.play()
				return
			p.set_meta("waits", true)
			var t := p.create_tween()
			t.tween_interval(wait)
			t.tween_callback(func() -> void:
				p.remove_meta("waits")
				if playing:
					p.play())
			return
