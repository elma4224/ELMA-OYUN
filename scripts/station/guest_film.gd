class_name GuestFilm
extends Node3D
## The short films in between: somebody stands on the hill while the player
## tightens a bolt outside, and what goes on out there before a guest of the
## story knocks. What is seen, how long and from where is written in FilmData;
## this class builds the people, moves them and the camera and puts everything
## back at the end. Esc skips a film.

signal finished(id: String, skipped: bool)

const TURN := 1.15                              # seconds one pull at the wrench takes
const TOOL := "res://assets/models/tools/wrench.glb"
const GRIP := 0.205                             # metres from the bolt to the hand on the wrench (build_wrench.py)
const PULL := Vector2(24.0, -38.0)              # degrees from upright: where a pull begins, where it ends
const DARK := 0.35                              # seconds to and from black
const LAMPS := {"lantern": [Color("ffc47a"), 6.5, 2.6], "door": [Color("ffcf94"), 15.0, 7.0], "laser": [Color("ff5a4a"), 9.0, 7.0]}      # colour, reach, energy
const FOLK_LAYER := 1 << 13                      # the people alone, for the soft light on their faces
const FILL := 0.55
const DOOR_LAMP := Vector3(0.0, 3.1, 11.6)
const LASER_LAMP := Vector3(0.0, 1.7, -6.3)     # what comes through the window
const PANE := [Vector3(0.0, 1.7, -5.36), Vector2(2.5, 1.7)]          # the middle window from outside: where, how large
const ROWS_AT := Vector2(11.2, 12.1)            # the nineteen stones in the dust
const SHELLS := ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum"]

var room: WorkshopRoom
var frame: FilmFrame
var playing := false
var id := ""
var shots: Array = []
var shot := -1
var at := 0.0                                   # seconds into the shot
var turned := 0.0                               # pulls at the wrench done in this shot
var pressing := false
var folk := {}                                  # who -> Visitor
var _waits := {}                                # who -> [seconds, points]: they set off later
var _things := {}                               # "shot/entry" -> a thing that lies there from its moment on
var _rows: Array[Node3D] = []
var _wrench: Node3D
var _bolt: Node3D
var _dust: FilmBits
var _lamps := {}                                # name -> OmniLight3D
var _fill: DirectionalLight3D
var _pane: MeshInstance3D                       # the light in the window while the laser runs
var _glow := {}                                 # name -> [how bright, steady]
var _done := {}
var _clock := 0.0
var _released := 0.0                            # when the bolt was tight (seconds of the shot)
var _me := Vector3.ZERO
var _me_yaw := 0.0
var _me_there := false
var _layers := {}                               # the figure's meshes and their own layers
var _third := false
var _visor := false


## Built once with the room: a film starts without a hitch.
func setup(p_room: WorkshopRoom) -> void:
	name = "GuestFilm"
	room = p_room
	frame = FilmFrame.new()
	add_child(frame)
	frame.visible = false
	_dust = FilmBits.new()
	_dust.setup("FilmDust", 40, false, {"lit": Color("cdbfb4"), "shade": Color("5c5668"), "soft": 1.2})
	_dust.visible = false
	add_child(_dust)
	for n: String in LAMPS:
		var l := OmniLight3D.new()
		l.name = "Lamp_" + n
		l.light_color = LAMPS[n][0]
		l.omni_range = LAMPS[n][1]
		l.light_energy = 0.0
		l.light_specular = 0.2
		l.light_cull_mask = BeltField.LAYER | ShipHull.FACE_LAYER
		l.visible = false
		add_child(l)
		_lamps[n] = l
	_fill = DirectionalLight3D.new()             # most of them stand with the sun behind them
	_fill.name = "Fill"
	_fill.light_color = Color("f1e2d2")
	_fill.light_energy = FILL
	_fill.light_specular = 0.1
	_fill.light_cull_mask = FOLK_LAYER
	_fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_fill.visible = false
	add_child(_fill)
	(_lamps["door"] as Node3D).position = DOOR_LAMP
	(_lamps["laser"] as Node3D).position = LASER_LAMP
	_pane = _make_pane()
	add_child(_pane)


func _make_pane() -> MeshInstance3D:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	soft.colors = PackedColorArray([Color(1, 1, 1), Color(0.42, 0.42, 0.42), Color(0, 0, 0)])
	var disc := GradientTexture2D.new()
	disc.gradient = soft
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.62, 0.45)
	disc.fill_to = Vector2(0.62, 1.15)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = disc
	m.albedo_color = Color.BLACK
	var q := QuadMesh.new()
	q.size = PANE[1]
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Pane"
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = PANE[0]
	mi.rotation.y = PI                           # it is looked at from outside
	mi.visible = false
	return mi


func begin(p_id: String) -> void:
	if playing or not FilmData.has(p_id):
		return
	id = p_id
	shots = FilmData.FILMS[id]
	playing = true
	shot = -1
	_clock = 0.0
	pressing = false
	var p := room.player
	p.set_busy(true)
	p.set_process(false)                        # the figure and the camera are moved from here
	_third = p.third
	p.hud.visible = false
	room.hands.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	room.outside.build()
	_visor = p.body.visor_shut
	p.body.shut_visor(true, true)
	for mi: GeometryInstance3D in p.body.find_children("*", "GeometryInstance3D", true, false):
		_layers[mi] = mi.layers
		mi.layers = BeltField.LAYER | FOLK_LAYER
	_make_folk()
	_make_things()
	for n: Node in find_children("*", "GeometryInstance3D", true, false):
		(n as GeometryInstance3D).layers = BeltField.LAYER
	for who: String in folk:
		for n: Node in (folk[who] as Node).find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).layers = BeltField.LAYER | FOLK_LAYER
	for n: String in LAMPS:
		_glow[n] = [0.0, 0.0]
		(_lamps[n] as Light3D).visible = true
	_fill.visible = true
	_dust.visible = true
	room.outside.show_outside(true, [self])
	frame.visible = true
	frame.set_bars(1.0)
	frame.set_black(1.0)
	frame.show_hint()
	_next()
	_camera()


func _make_folk() -> void:
	for s: Dictionary in shots:
		for who: String in s.get("folk", {}):
			if not folk.has(who):
				var v := Visitor.new()
				add_child(v)
				v.setup(who, hash(id + who))
				v.set_process(false)
				v.visible = false
				folk[who] = v


func _make_things() -> void:
	if id == "ayak":
		_bolt = GlbModels.mesh_instance(TOOL, "Bolt", "Bolt")
		_wrench = GlbModels.mesh_instance(TOOL, "Wrench", "Wrench")
		_things["bolt"] = _bolt
		_things["wrench"] = _wrench
		add_child(_bolt)
		add_child(_wrench)
		_set_wrench(0.0)
	for i in shots.size():
		var list: Array = shots[i].get("do", [])
		for k in list.size():
			var e: Array = list[k]
			var n: Node3D
			match String(e[1]):
				"stone":
					n = HangarProps.whole_geode(e[4], e[3], 30 + k)
					n.position = _on(Vector3(e[2].x, float(e[3]) * 0.72, e[2].y))
					n.rotation.y = 1.3 * k
				"lay":
					n = _slab()
					n.position = _on(Vector3(e[3].x, 0.045, e[3].y))
				"rows":
					if _rows.is_empty():
						_make_rows()
			if n != null:
				n.visible = false
				add_child(n)
				_things["%d/%d" % [i, k]] = n


func _make_rows() -> void:
	for i in 19:
		var row := 0 if i < 10 else 1
		var r := 0.042 + 0.012 * absf(sin(i * 2.7))
		var n := HangarProps.whole_geode(SHELLS[(i * 7) % 4], r, 60 + i)
		n.position = _on(Vector3(ROWS_AT.x - 0.95 + 0.21 * (i % 10) + 0.105 * row + 0.02 * sin(i * 5.1), r * 0.7, ROWS_AT.y + 0.32 * row + 0.02 * cos(i * 3.3)))
		n.rotation.y = 2.1 * i
		n.visible = false
		add_child(n)
		_rows.append(n)


func _slab() -> Node3D:
	var n := Node3D.new()
	n.name = "Slab"
	var g := HangarProps.whole_geode("arduvaz_mavi", 0.17, 12)
	g.scale = Vector3(1.35, 0.32, 1.05)
	n.add_child(g)
	return n


# --- time --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if playing:
		step(minf(delta, 0.1))


func step(delta: float) -> void:
	_clock += delta
	at += delta
	var s: Dictionary = shots[shot]
	var work := float(s.get("work", 0))
	if turned < work:
		_turn_bolt(delta, work)
	if turned >= work and at >= _released + float(s["time"]):
		if shot == shots.size() - 1:
			_end(false)
			return
		_next()
		s = shots[shot]
	var acts: Array = s.get("do", [])
	for k in acts.size():
		if at >= float(acts[k][0]) and not _done.has(k):
			_done[k] = true
			_do(acts[k], "%d/%d" % [shot, k])
	for who: String in s.get("folk", {}):
		var list: Array = s["folk"][who].get("acts", [])
		for k in list.size():
			if at >= float(list[k][0]) and not _done.has(who + str(k)):
				_done[who + str(k)] = true
				(folk[who] as Visitor).gesture(list[k][1])
	for who: String in folk:
		(folk[who] as Visitor).step(delta)
	_figure(delta)
	_light(delta)
	_dust.step(delta, room.camera.position)
	_camera()
	frame.say(s.get("say", []), at)
	var last := shot == shots.size() - 1
	frame.set_black(maxf(1.0 - _clock / DARK if shot == 0 else 0.0, 1.0 - (_released + float(s["time"]) - at) / DARK if last else 0.0))
	frame.step(delta)


func _next() -> void:
	shot += 1
	at = 0.0
	turned = 0.0
	_released = 0.0
	_done.clear()
	var s: Dictionary = shots[shot]
	for who: String in s.get("folk", {}):
		_send(folk[who], s["folk"][who])
	if s.has("me"):
		_me_there = not s["me"] is String
		if _me_there:
			_me = _on(s["me"][0])
			var to: Vector2 = s["me"][1] - s["me"][0]
			_me_yaw = atan2(to.x, to.y)
			if shot == 0 or not room.player.body.visible:
				room.player.body.place(_me, _me_yaw)
	room.player.body.show_as("whole" if _me_there else "none")
	if s.has("work"):
		frame.set_task(FilmData.WORK[0], FilmData.WORK[1], 0.0)


## Puts a visitor where the shot wants them and sends them on their way.
func _send(v: Visitor, how: Dictionary) -> void:
	v.visible = true
	var from := _on(how["at"])
	var way := []
	for p: Variant in how.get("walk", []):
		way.append(_on(p))
	var toward: Vector3 = way[0] if not way.is_empty() else _on(how["toward"])
	v.place(from, toward)
	v.sitting = how.get("sit", false)
	v._sink = 0.0 if not v.sitting else (0.44 if v.id != "zab" else 0.26)
	v.gaze = _on(how["gaze"]) if how.has("gaze") else toward + Vector3(0, 1.5, 0)
	if how.has("hold"):
		_give(v, how["hold"])
	if not way.is_empty():
		v.walk(_along([from] + way))


## The way over the ground, a point every half metre: nobody walks through a hill.
func _along(points: Array) -> Array:
	var out := []
	for i in range(1, points.size()):
		var a: Vector3 = points[i - 1]
		var b: Vector3 = points[i]
		var on_ground := absf(a.y - MoonGround.height(a.x, a.z)) < 0.05 and absf(b.y - MoonGround.height(b.x, b.z)) < 0.05
		var n := maxi(1, roundi(Vector2(b.x - a.x, b.z - a.z).length() / 0.5))
		for k in range(1, n + 1):
			var p := a.lerp(b, float(k) / n)
			if on_ground:
				p.y = MoonGround.height(p.x, p.z)
			out.append(p)
	return out


func _give(v: Visitor, what: String) -> void:
	var lap: Vector3 = {"zib": Vector3(0, -0.36, 0.25), "zub": Vector3(0, -0.30, 0.46), "zab": Vector3(0, -0.20, 0.17)}[v.id]
	var n: Node3D
	var place := Transform3D(Basis.IDENTITY, lap)
	match what:
		"bundle":
			n = GlbModels.mesh_instance("res://assets/models/hangar_props/props_story.glb", "Bundle", "Bundle")
			place = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.72 if v.id == "zab" else 0.95)), lap - Vector3(0, 0.05, 0))
		"bread":
			n = GlbModels.mesh_instance("res://assets/models/hangar_props/props_story.glb", "Bread", "Bread")
		"slab":
			n = _slab()
		"lantern":
			n = GlbModels.mesh_instance(GuestCorner.KIT, "Lantern", "Lantern")
			n.add_child(GlbModels.mesh_instance(GuestCorner.KIT, "LanternGlow", "LanternGlow"))
			place.origin += Vector3(0, 0.16, 0.06)
	v.hold(n, "both", place)
	for mi: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
		if mi is GeometryInstance3D:
			(mi as GeometryInstance3D).layers = BeltField.LAYER | FOLK_LAYER


func _do(e: Array, key: String) -> void:
	match String(e[1]):
		"stone":
			(_things[key] as Node3D).visible = true
			UiSounds.play("pebble", 1.0 - 0.06 * _done.size())
			_puff(e[2], 3)
		"lay":
			(_things[key] as Node3D).visible = true
			(folk[e[2]] as Visitor).drop()
		"rows":
			for i in _rows.size():
				_rows[i].visible = i < int(e[2])
			if at > 0.1:
				UiSounds.play("pebble", 1.1 + 0.03 * (int(e[2]) % 5))
		"puff":
			_puff(e[2], 10)
		"sound":
			UiSounds.play(e[2])
		"blink":
			_glow[e[2]][0] = 1.0
			UiSounds.play("press", 1.2 if e[2] == "door" else 1.5)
		"light":
			_glow[e[2]][1] = 1.0


func _puff(spot: Vector2, n: int) -> void:
	for i in n:
		var way := _dust.near(Vector3.UP, 1.4)
		_dust.throw(_on(Vector3(spot.x, 0.04, spot.y)), Vector3(way.x, absf(way.y) * 0.5, way.z) * _dust.dice(0.2, 0.6), _dust.dice(0.9, 1.6), {"size": _dust.dice(0.10, 0.22), "grow": 1.8, "drag": 1.8, "thick": 0.45})


# --- the player outside ----------------------------------------------------------------------------

func _turn_bolt(delta: float, work: float) -> void:
	var before := ceili(turned)
	if pressing:
		turned = minf(work, turned + delta / TURN)
	if ceili(turned) > before:                   # the next pull begins
		UiSounds.play("screw", 0.85 + 0.1 * turned)
	frame.set_task(FilmData.WORK[0], FilmData.WORK[1], turned / work)
	if turned >= work:
		_released = at
		frame.set_task("", "", 0.0)
		UiSounds.play("latch")


## So many pulls: over together with the bolt, back again without it.
func _set_wrench(pulls: float) -> void:
	var t := fposmod(pulls, 1.0)
	var over := smoothstep(0.0, 0.62, t)
	_bolt.transform = FilmData.BOLT * Transform3D(Basis(Vector3.BACK, deg_to_rad(PULL.y - PULL.x) * (floorf(pulls) + over)), Vector3.ZERO)
	var now := lerpf(PULL.x, PULL.y, over * (1.0 - smoothstep(0.66, 1.0, t)))
	_wrench.transform = FilmData.BOLT * Transform3D(Basis(Vector3.BACK, deg_to_rad(now)), Vector3.ZERO)


func _figure(delta: float) -> void:
	if not _me_there:
		return
	var body := room.player.body
	var gaze := Vector3(sin(_me_yaw), 0.0, cos(_me_yaw))
	if (shots[shot].get("work", 0) > 0 or id == "ayak" and shot == 0):
		_set_wrench(turned if shot > 0 else at * 0.42)
		body.hold_to(_wrench.transform * Vector3(0, GRIP, 0), _wrench.basis.y)
		body.set_fingers("r", "grip")
		gaze = _bolt.position - body.head_point()
	else:
		body.set_fingers("r", "easy")
	body.walk_with(delta, _me, Vector3.ZERO, _me_yaw, gaze)


# --- light and camera ----------------------------------------------------------------------------------

func _light(delta: float) -> void:
	for n: String in LAMPS:
		var g: Array = _glow[n]
		g[0] = maxf(0.0, float(g[0]) - delta * 1.9)
		var k := maxf(sin(PI * clampf(float(g[0]), 0.0, 1.0)), float(g[1]))
		if n == "laser" and float(g[1]) > 0.0:
			k = 0.35 + 0.65 * maxf(0.0, sin(_clock * 7.0)) * (0.8 + 0.2 * sin(_clock * 31.0))
		(_lamps[n] as Light3D).light_energy = float(LAMPS[n][2]) * k
		if n == "laser":
			_pane.visible = float(g[1]) > 0.0
			((_pane.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(1.0, 0.30, 0.20) * (0.9 * k)
	for who: String in folk:
		var v := folk[who] as Visitor
		if v.is_holding() and v._held.get_child(0).name.begins_with("Lantern"):
			(_lamps["lantern"] as Node3D).position = v.transform * Vector3(0, 1.0, 0.45)


func _camera() -> void:
	var s: Dictionary = shots[shot]
	var whole := maxf(float(s["time"]) + float(s.get("work", 0)) * TURN, 0.1)
	var k := smoothstep(0.0, 1.0, clampf(at / whole, 0.0, 1.0)) * 0.6 + 0.4 * clampf(at / whole, 0.0, 1.0)
	var from := spot(s["cam"][0]).lerp(spot(s["cam"][1]), k)
	var to := spot(s["aim"][0]).lerp(spot(s["aim"][1]), k)
	var fov: float = lerpf(s["fov"][0], s["fov"][1], k) if s["fov"] is Array else float(s["fov"])
	var sway := Vector3(sin(_clock * 0.53), sin(_clock * 0.71 + 1.0), sin(_clock * 0.43 + 2.0)) * 0.010 * clampf(fov / 40.0, 0.1, 1.0)
	room.camera.transform = Transform3D(Basis.looking_at(to - from, Vector3.UP), from + sway)
	room.camera.fov = fov
	_fill.basis = Basis.looking_at(to - from + Vector3(0, -0.25, 0) * (to - from).length(), Vector3.UP)


## A place of FilmData in the ship's space.
func spot(p: Variant) -> Vector3:
	if p is String:
		return (folk[p] as Visitor).head_point()
	return _on(p)


static func _on(p: Variant) -> Vector3:
	if p is Vector4:
		return Vector3(p.x, p.y, p.z)
	if p is Vector2:
		return Vector3(p.x, MoonGround.height(p.x, p.y), p.y)
	return Vector3(p.x, MoonGround.height(p.x, p.z) + p.y, p.z)


# --- keys ------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not playing or event is InputEventMouseMotion:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressing = event.is_pressed()
		get_viewport().set_input_as_handled()
		return
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()
	elif not event is InputEventKey or (event as InputEventKey).keycode != KEY_F11:
		get_viewport().set_input_as_handled()
		frame.show_hint()


## Which music fits (MusicBox.MOODS).
func mood() -> String:
	if id == "ayak":
		return "window" if shot < 2 else "off"
	return "gate" if id == "kapi" else "visit"


func skip() -> void:
	if playing:
		_end(true)


## Everything back where the game expects it.
func _end(skipped: bool) -> void:
	playing = false
	room.outside.show_outside(false)
	for who: String in folk:
		(folk[who] as Node).queue_free()
	folk.clear()
	for n: Node in _things.values() + _rows:
		n.queue_free()
	_things.clear()
	_rows.clear()
	_dust.clear()
	_dust.visible = false
	for n: String in LAMPS:
		(_lamps[n] as Light3D).visible = false
	_fill.visible = false
	_pane.visible = false
	frame.set_task("", "", 0.0)
	frame.set_bars(0.0)
	frame.set_black(0.0)
	frame.visible = false
	var p := room.player
	for mi: GeometryInstance3D in _layers:
		if is_instance_valid(mi):
			mi.layers = _layers[mi]
	_layers.clear()
	p.body.set_fingers("r", "easy")
	p.body.leap(0.0, -1.0)
	p.body.shut_visor(_visor, true)
	p.body.place(p.position, p.facing)
	p.hud.visible = true
	room.hands.visible = true
	p.set_process(true)
	p.set_third(_third, true)
	p.set_busy(false)
	finished.emit(id, skipped)
