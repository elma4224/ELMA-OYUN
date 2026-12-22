class_name VisitStage
extends Node3D
## A visit from the first knock to the goodbye: the door opens, the visitors
## come in, stand where the scene wants them, speak and gesture, wait for an
## answer, hand things over and leave again. What is said and what it changes
## is written in VisitData and GameState; this class only stages it.

signal finished(visit: Dictionary)
signal ending_reached

const DOOR_TIME := 1.7
const GLIDE := 1.5
const FADE := 0.45
## Where the camera stands, what it looks at (heights are worked out from who is
## there, see `_shot`), its angle; marks for one, two or
## three visitors. "door": just inside the airlock. "window": the broken
## planet behind them. "sign": under the ship's name, faces lower in the
## picture ("faces") so that the name fits above them.
const STAGES := {
	"door": {"cam": [Vector3(0.36, 0, 2.35), Vector3(0.0, 0, 4.8), 47.0],
		"marks": [[Vector3(-0.12, 0, 4.75)], [Vector3(-0.62, 0, 4.85), Vector3(0.62, 0, 4.65)], [Vector3(-1.05, 0, 4.75), Vector3(0.10, 0, 5.15), Vector3(1.12, 0, 4.55)]]},
	"bench": {"cam": [Vector3(-1.05, 0, 3.35), Vector3(0.12, 0, 1.15), 47.0], "marks": [[Vector3(0.18, 0, 1.22)], [Vector3(-0.30, 0, 1.30), Vector3(0.80, 0, 1.02)]]},
	"window": {"cam": [Vector3(-0.72, 0, -0.76), Vector3(0.06, 0, -3.1), 50.0],
		"marks": [[Vector3(0.36, 0, -3.02)], [Vector3(-0.45, 0, -3.25), Vector3(0.78, 0, -2.95)], [Vector3(-1.02, 0, -3.15), Vector3(0.10, 0, -3.55), Vector3(1.18, 0, -2.95)]]},
	"table": {"cam": [Vector3(-0.34, 0, -0.62), Vector3(0.02, 0, -3.4), 54.0],
		"marks": [[Vector3(0, 0, -3.7)], [Vector3(-0.8, 0, -3.4), Vector3(0.8, 0, -3.4)], [Vector3(-1.02, 0, -3.02), Vector3(0.02, 0, -3.92), Vector3(1.06, 0, -3.10)]]},
	"sign": {"cam": [Vector3(-2.6, 0, 0.35), Vector3(-0.80, 0, -3.0), 60.0], "faces": 0.63, "marks": [[Vector3(-0.25, 0, -2.25)]]},
}
const KEY_ENERGY := 2.3
const RIM_ENERGY := 1.3
const FACES_AT := 0.35                   # how far down the picture the faces are, unless the place says otherwise
const LIT := 1 << 9                      # a render layer of their own: the talk's light falls on them alone
const TABLE_AT := Vector3(0.02, 0, -2.78)
const GATE_AT := Vector3(0, 0, 7.35)
const THANKS := [["Tavu.", "Teşekkür.", 2], ["Uru tavu.", "Çok teşekkür.", 2]]

enum Phase { OFF, OPEN, COME, TALK, FADE_OUT, FADE_IN, GO, SHUT }

var room: WorkshopRoom
var state: GameState
var phase := Phase.OFF
var visit := {}
var steps: Array = []
var at := -1
var people: Array[Visitor] = []
var hud: VisitHud
var speaker: Visitor
var _t := 0.0
var _clock := 0.0
var _stage := "door"
var _place := "door"                     # where this visit is held once the door is behind them
var _spoken := 0
var _wait := 0.0
var _line: Array = []
var _options: Array = []
var _from := Transform3D.IDENTITY
var _from_fov := 60.0
var _glide := 1.0
var _props: Node3D
var _gate: Node3D
var _gate_light: OmniLight3D
var _key: OmniLight3D
var _rim: OmniLight3D
var _rng := RandomNumberGenerator.new()


func setup(p_room: WorkshopRoom, p_state: GameState) -> void:
	room = p_room
	state = p_state
	name = "VisitStage"
	_rng.randomize()
	_props = Node3D.new()
	_props.name = "Things"
	add_child(_props)
	_key = _talk_light("Key", Color("fff4ea"), 4.6)
	_rim = _talk_light("Rim", Color("bcd0ff"), 4.0)
	_show_gate()


## A soft light that only touches the visitors, as on a stage.
func _talk_light(n: String, colour: Color, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.light_color = colour
	l.omni_range = reach
	l.omni_attenuation = 0.8
	l.light_size = 0.0
	l.light_specular = 0.35
	l.light_cull_mask = LIT
	l.light_energy = 0.0
	l.visible = false
	add_child(l)
	return l


func is_open() -> bool:
	return phase != Phase.OFF


# --- coming -------------------------------------------------------------------------------

## `visit`: {"kind": "story", "id": scene} or {"kind": "talk", "who": id}.
func begin(v: Dictionary) -> void:
	if phase != Phase.OFF:
		return
	visit = v
	var who: Array = [v["who"]] if v["kind"] == "talk" else VisitData.SCENES[v["id"]]["who"]
	_place = "door" if v["kind"] == "talk" else VisitData.SCENES[v["id"]].get("stage", "door")
	steps = _talk_steps(v["who"]) if v["kind"] == "talk" else VisitData.SCENES[v["id"]]["steps"].duplicate()
	at = -1
	room.player.set_busy(true)
	hud = VisitHud.new()
	add_child(hud)
	hud.next_wanted.connect(next)
	hud.picked.connect(choose)
	_show_gate()
	var marks: Array = STAGES["door"]["marks"][who.size() - 1]
	for i in who.size():
		var p := Visitor.new()
		add_child(p)
		p.setup(who[i])
		for m: GeometryInstance3D in p.find_children("*", "GeometryInstance3D", true, false):
			m.layers |= LIT
		p.set_process(false)                 # they move with the scene's own clock
		var from := Vector3((marks[i] as Vector3).x * 0.62, 0, Hangar.DOOR_Z + 1.15 + 0.5 * (i % 2))
		p.place(from, Vector3(0, 0, 2.0))
		p.gaze = _eye("door")
		people.append(p)
	speaker = people[0]
	var hold: Dictionary = {} if v["kind"] == "talk" else VisitData.SCENES[v["id"]].get("hold", {})
	for w in hold:
		_give_in_hand(_person(w), hold[w])
	phase = Phase.OPEN
	_t = 0.0
	_look_from("door", false)
	UiSounds.play("door")


## Small talk: a word or two, tea-less and friendly, and the chance to hand a
## memory back to its people.
func _talk_steps(who: String) -> Array:
	var lv := state.trust_level(who)
	var name_: String = VisitData.who(who)["name"]
	var owns := state.memories_with(["open"]).any(func(id: String) -> bool: return MemoryData.info(id)["owner"] == who)
	var t := VisitData.next_talk(state, who, _rng, owns)
	_place = t.get("stage", "door")
	var out: Array = [{"note": t["note"]}, {"who": who, "act": t.get("act", "look" if lv < 2 else "nod"), "say": t["say"]}]
	if t.has("choice"):
		out.append({"choice": t["choice"]})
		return out
	var c: Array = [{"text": "Hoş geldin, %s." % name_ if lv > 0 else "Merhaba.", "trust": 1, "hand": "wave", "say": [["Iya.", "Evet.", 1]] if lv < 2 else [["Zali.", "Güzel.", 1]]}]
	for id: String in MemoryData.ORDER:
		if state.memories.get(id, "") == "open" and MemoryData.info(id)["owner"] == who and c.size() < 3:
			c.append({"text": "“%s” anısını geri ver." % MemoryData.info(id)["title"], "memory": id, "trust": 0, "say": THANKS})
	if lv >= 2 and c.size() < 3:
		c.append({"text": "Biraz otur, acelen yok.", "trust": 1, "hand": "give", "stay": true, "say": [["Iya.", "Olur.", 1]]})
	c.append({"text": "(Başını salla, işine dön.)", "trust": 0, "say": [["Zib zab.", "Selam.", 1]]})
	out.append({"choice": c})
	return out


func _person(who: String) -> Visitor:
	for p in people:
		if p.id == who:
			return p
	return people[0]


func _eye(stage: String) -> Vector3:
	return _shot(stage)[0]


## The picture for the people who are there: [position, what it looks at, angle].
## Their faces stay clear of the slip with the words, and one small visitor is
## met further down and nearer.
func _shot(stage: String) -> Array:
	var c: Array = STAGES[stage]["cam"]
	var top := 0.0
	var low := 9.0
	for v in people:
		var h := v.head_point().y
		top = maxf(top, h)
		low = minf(low, h)
	if people.is_empty():
		top = 1.7
		low = 1.7
	var face := 0.5 * (top + low)
	var aim: Vector3 = c[1]
	var small := clampf((1.75 - top) / 0.7, 0.0, 1.0)
	var at_: Vector3 = (c[0] as Vector3).lerp(aim, 0.24 * small)
	var tall := 2.0 * tan(deg_to_rad(float(c[2])) * 0.5) * at_.distance_to(aim)
	at_.y = clampf(face + 0.06, 0.95, 1.62)
	aim.y = face - (0.5 - float(STAGES[stage].get("faces", FACES_AT))) * tall
	return [at_, aim, c[2]]


func _look_from(stage: String, at_once: bool) -> void:
	_stage = stage
	_from = room.camera.transform
	_from_fov = room.camera.fov
	_glide = 1.0 if at_once else 0.0


func _camera(delta: float) -> void:
	if phase in [Phase.GO, Phase.SHUT] and _glide >= 1.0 and phase == Phase.SHUT:
		return
	_glide = minf(1.0, _glide + delta / GLIDE)
	var k := 0.5 - 0.5 * cos(PI * _glide)
	var to: Transform3D
	var fov: float
	if phase == Phase.SHUT:
		to = room.player.eye_transform()
		fov = room.player.walk_fov
	else:
		var c := _shot(_stage)
		# standing there, not nailed down
		var sway := Vector3(0.012 * sin(_clock * 0.55), 0.008 * sin(_clock * 0.83 + 1.0), 0.0)
		var aim: Vector3 = c[1]
		if speaker != null and people.size() > 1:
			var to_speaker := speaker.head_point()
			aim = aim.lerp(Vector3(to_speaker.x, aim.y + 0.35 * (to_speaker.y - aim.y), to_speaker.z), 0.22)
		to = Transform3D(Basis.looking_at(aim - (c[0] as Vector3) - sway, Vector3.UP), (c[0] as Vector3) + sway)
		fov = c[2]
	if k >= 1.0 and people.size() > 1:
		var q := room.camera.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), 1.0 - exp(-delta * 2.2))
		room.camera.transform = Transform3D(Basis(q), to.origin)
	else:
		room.camera.transform = Transform3D(Basis(_from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), _from.origin.lerp(to.origin, k))
	room.camera.fov = lerpf(_from_fov, fov, k)


## The talk's own light: warm from beside the player, cool from behind them.
func _light(delta: float) -> void:
	var on := phase in [Phase.COME, Phase.TALK, Phase.FADE_OUT, Phase.FADE_IN]
	_key.light_energy = move_toward(_key.light_energy, KEY_ENERGY if on else 0.0, delta * 1.6)
	_rim.light_energy = move_toward(_rim.light_energy, RIM_ENERGY if on else 0.0, delta * 1.6)
	_key.visible = _key.light_energy > 0.001
	_rim.visible = _rim.light_energy > 0.001
	var c := _shot(_stage)
	var from: Vector3 = c[0]
	var to: Vector3 = c[1]
	var ahead := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var side := ahead.cross(Vector3.UP)
	_key.position = Vector3(from.x, 2.15, from.z) - side * 1.05 + ahead * 0.55
	_rim.position = Vector3(to.x, 2.55, to.z) + side * 1.7 + ahead * 1.1


func _process(delta: float) -> void:
	step(minf(delta, 0.05))


func step(delta: float) -> void:
	if phase == Phase.OFF:
		return
	_clock += delta
	_t += delta
	for p in people:
		p.step(delta)
	var door := room.hangar.airlock
	match phase:
		Phase.OPEN:
			door.open(_t / DOOR_TIME)
			if _t >= DOOR_TIME * 0.7 and not people[0].is_walking():
				_come_in()
				phase = Phase.COME
		Phase.COME:
			door.open(minf(1.0, door.openness + delta / DOOR_TIME))
			if at < 0 and _t > DOOR_TIME + 0.9 and not steps.is_empty() and steps[0].has("note"):
				_advance()                       # the first remark comes while they walk in
			if not people.any(func(p: Visitor) -> bool: return p.is_walking()):
				phase = Phase.TALK
				if at < 0:
					_advance()
		Phase.TALK:
			_speak(delta)
		Phase.FADE_OUT:
			hud.set_curtain(smoothstep(0.0, FADE, _t))
			if _t >= FADE:
				_set_stage(_place)
				phase = Phase.FADE_IN
				_t = 0.0
		Phase.FADE_IN:
			hud.set_curtain(1.0 - smoothstep(0.0, FADE, _t))
			if _t >= FADE:
				hud.set_curtain(0.0)
				phase = Phase.TALK
				_run()
		Phase.GO:
			if not people.any(func(p: Visitor) -> bool: return p.is_walking() and p.position.z < Hangar.DOOR_Z + 0.2):
				phase = Phase.SHUT
				_t = 0.0
				_glide = 0.0
				_from = room.camera.transform
				_from_fov = room.camera.fov
				UiSounds.play("door")
		Phase.SHUT:
			door.open(1.0 - _t / DOOR_TIME)
			if _t >= DOOR_TIME:
				_end()
				return
	_camera(delta)
	_light(delta)
	_show_life(delta)


func _come_in() -> void:
	var marks: Array = STAGES["door"]["marks"][people.size() - 1]
	for i in people.size():
		var m: Vector3 = marks[i]
		people[i].walk([Vector3(m.x * 0.8, 0, Hangar.DOOR_Z - 0.35), m])
		people[i].arrived.connect(func() -> void: people[i].face(_eye(_stage)), CONNECT_ONE_SHOT)


## Everybody looks at whoever speaks; the speaker looks at the player.
func _show_life(_delta: float) -> void:
	for p in people:
		if phase == Phase.GO or phase == Phase.SHUT:
			p.gaze = p.position + Vector3(0, 1.4, 3.0)
		elif p == speaker or people.size() == 1:
			p.gaze = room.camera.position + Vector3(0, -0.04, 0)
		else:
			p.gaze = speaker.head_point()


# --- the scene -------------------------------------------------------------------------------

func _set_stage(stage: String) -> void:
	var marks: Array = STAGES[stage]["marks"][people.size() - 1]
	for i in people.size():
		people[i].place(marks[i], _eye(stage))
	_look_from(stage, true)
	for c in _props.get_children():
		_props.remove_child(c)
		c.queue_free()
	if stage == "table":
		var table := GlbModels.mesh_instance(HangarProps.DIR % "left", "CrateL", "Table")
		_props.add_child(table)
		table.position = TABLE_AT
		table.rotation_degrees.y = 6.0
		var top := table.mesh.get_aabb().end.y
		for t in [["TeaSet", Vector3(-0.24, top, 0.02), 20.0], ["Bread", Vector3(0.26, top, 0.05), -24.0]]:
			var n := _thing(t[0])
			_props.add_child(n)
			n.position = TABLE_AT + (t[1] as Vector3)
			n.rotation_degrees.y = t[2]


## The player goes on: first the line is finished, then the next step comes.
func next() -> void:
	if phase == Phase.COME and at >= 0:
		return
	if phase != Phase.TALK or hud.has_choices():
		return
	if _spoken < _line.size():
		_spoken = _line.size()
		_wait = 0.0
		hud.reveal(_spoken)
		return
	_advance()


func _advance() -> void:
	at += 1
	if at >= steps.size():
		_leave()
		return
	# the first remark is made at the door; then the scene moves where it belongs
	if at >= 1 and _stage != _place and phase == Phase.TALK:
		phase = Phase.FADE_OUT
		_t = 0.0
		hud.hide_slip()
		return
	_run()


func _run() -> void:
	var s: Dictionary = steps[at]
	_line = []
	_spoken = 0
	if s.has("who"):
		speaker = _person(s["who"])
	if s.has("act"):
		var actors: Array[Visitor] = [speaker]
		for p in actors:
			p.gesture(s["act"])
	if s.has("note"):
		hud.show_note(s["note"])
		UiSounds.play("write")
	elif s.has("say"):
		_say(speaker, s["say"])
	elif s.has("choice"):
		_options = (s["choice"] as Array).map(func(c: Dictionary) -> Dictionary:
			return c.merged({"text": String(c["text"]).replace("{ad}", CharacterData.info(state.character)["name"])}, true))
		hud.show_choices(_options)
	elif s.has("ending"):
		hud.hide_slip()
		ending_reached.emit()
	else:
		_hand_over(s)
		_advance()


func _say(p: Visitor, line: Array) -> void:
	speaker = p
	_line = line
	_spoken = 0
	_wait = 0.25
	hud.show_line(p.id, line, state.word_level())


func _speak(delta: float) -> void:
	if _spoken >= _line.size():
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var word: String = _line[_spoken][0]
	_wait = speaker.speak(word) + (0.34 if word.ends_with(".") or word.ends_with("?") or word.ends_with("!") else 0.10)
	_spoken += 1
	hud.reveal(_spoken)


func choose(i: int) -> void:
	if phase != Phase.TALK or i < 0 or i >= _options.size() or not hud.has_choices():
		return
	var c: Dictionary = _options[i]
	_options = []
	UiSounds.play("stamp" if c.has("memory") else "press")
	if c.has("memory") or c.has("hand"):
		room.hands.gesture(c.get("hand", "give"), 1.9)
	if c.has("memory"):
		state.give_memory(c["memory"], speaker.id)
		speaker.hold(_stone("ani_tasi", 0.05), "both", Transform3D(Basis.IDENTITY, _lap(speaker)))
		speaker.gesture("wrap")
	state.answer(c, people.map(func(p: Visitor) -> String: return p.id))
	if c.get("stay", false):
		var more := VisitData.next_line(state, speaker.id, _rng)
		steps.append({"who": speaker.id, "act": "nod", "say": more["say"]})
		if more.has("choice"):
			steps.append({"choice": more["choice"]})
	_say(speaker, c["say"])


## Things change hands (VisitData "give" and "take").
func _hand_over(s: Dictionary) -> void:
	state.apply_visit_step(s)
	if s.has("take"):
		_give_in_hand(speaker, "bundle")
		UiSounds.play("write")
	var g: Dictionary = s.get("give", {})
	if g.has("money"):
		UiSounds.play("coin")
	if g.has("tool"):
		speaker.drop()
		UiSounds.play("charge")


## In front of the belly, where two hands can carry something.
func _lap(p: Visitor) -> Vector3:
	return {"zib": Vector3(0, -0.36, 0.25), "zub": Vector3(0, -0.30, 0.46), "zab": Vector3(0, -0.20, 0.17)}[p.id]


func _give_in_hand(p: Visitor, what: String) -> void:
	match what:
		"bundle":
			p.hold(_thing("Bundle"), "both", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.72 if p.id == "zab" else 0.95)), _lap(p) - Vector3(0, 0.05, 0)))
		"stone":
			p.hold(_stone("ani_tasi", 0.042), "both", Transform3D(Basis.IDENTITY, _lap(p) + Vector3(0, 0.02, 0)))
		"hammer":
			var h := GlbModels.mesh_instance("res://assets/models/bench/hammer.glb", GlbModels.meshes("res://assets/models/bench/hammer.glb").keys()[0], "Model")
			p.hold(h, "right", Transform3D(Basis.from_euler(Vector3(0.35, 1.2, 1.2)), Vector3(0.02, -0.10, 0.06)))
		"":
			p.drop()


func _thing(n: String) -> Node3D:
	return GlbModels.mesh_instance("res://assets/models/hangar_props/props_story.glb", n, n)


func _stone(shell: String, r: float) -> Node3D:
	return HangarProps.whole_geode(shell, r, 30)


## The player stays: everybody goes home for tonight.
func after_ending() -> void:
	at = steps.size()
	_leave()


# --- leaving ------------------------------------------------------------------------------------

func _leave() -> void:
	hud.hide_slip()
	if _stage != "door":
		# back at the door, seen for a moment from where the player stands
		_set_stage("door")
	phase = Phase.GO
	_t = 0.0
	for i in people.size():
		var p := people[i]
		p.sitting = false
		p.walk([Vector3(p.position.x * 0.7, 0, Hangar.DOOR_Z - 0.2), Vector3(p.position.x * 0.45, 0, Hangar.DOOR_Z + 1.9)])


func _end() -> void:
	room.hangar.airlock.open(0.0)
	phase = Phase.OFF
	for p in people:
		p.queue_free()
	people.clear()
	speaker = null
	for l in [_key, _rim]:
		l.light_energy = 0.0
		l.visible = false
	hud.queue_free()
	hud = null
	for c in _props.get_children():
		c.queue_free()
	var v := visit
	visit = {}
	room.player.set_busy(false)
	finished.emit(v)


## Breaks a visit off at once (menu, loading another game).
func stop() -> void:
	if phase != Phase.OFF:
		_end()


# --- the gate ------------------------------------------------------------------------------------

## The way home stands in the airlock chamber once it was built.
func _show_gate() -> void:
	if _gate != null or not state.has_flag("gate"):
		return
	_gate = Node3D.new()
	_gate.name = "Gate"
	room.hangar.airlock.chamber.add_child(_gate)
	_gate.global_position = GATE_AT
	_gate.global_rotation = Vector3(0, PI, 0)
	_gate.add_child(_thing("GateRing"))
	_gate.add_child(_thing("GateStones"))
	var disc := MeshInstance3D.new()
	disc.name = "Membrane"
	var q := QuadMesh.new()
	q.size = Vector2(1.96, 1.96)
	disc.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/gate.gdshader")
	disc.material_override = m
	disc.position = Vector3(0, 1.33, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate.add_child(disc)
	_gate_light = room.light.omni("GateLight", Color("d8c4ff"), 1.8, 4.2, Vector3(0, 1.33, 0.6), _gate)
