extends RefCounted
## Visits: who waits at the airlock and when, the scenes staged in the room,
## answers and gifts, the door, handing a memory back, and both endings.

const GAME := "res://scenes/game.tscn"
const STEP := 1.0 / 30.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _game() -> GameRoot:
	SaveStore.folder = "user://test_ziyaret_%d" % OS.get_process_id()
	GameSettings.file = "user://test_ziyaret_%d.cfg" % OS.get_process_id()
	for s in SaveStore.SLOTS:
		SaveStore.erase(s)
	var g := (load(GAME) as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	return g


func _end(g: GameRoot) -> void:
	g.queue_free()
	for s in SaveStore.SLOTS:
		SaveStore.erase(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.folder))
	SaveStore.folder = "user://kayit"
	GameSettings.file = GameSettings.FILE


## Plays a whole visit; `answer` picks among the choices.
func _play(v: VisitStage, answer := 0, until := Callable()) -> bool:
	v.set_process(false)
	for i in 6000:
		if not v.is_open():
			return true
		if until.is_valid() and until.call():
			return true
		v.step(STEP)
		if v.phase != VisitStage.Phase.TALK:
			continue
		if v.hud.has_choices():
			v.choose(mini(answer, v._options.size() - 1))
		elif i % 3 == 0:
			v.next()
	return false


func test_scenes_are_complete_and_can_be_staged() -> bool:
	var ok := true
	for s in StoryData.STEPS:
		if s.has("visit"):
			ok = _check(VisitData.SCENES.has(s["visit"]), "no scene %s" % s["visit"]) and ok
	for id: String in VisitData.SCENES:
		var scene: Dictionary = VisitData.SCENES[id]
		ok = _check(VisitStage.STAGES.has(scene.get("stage", "door")), "%s: unknown place" % id) and ok
		ok = _check(scene["steps"][0].has("note"), "%s should open with a remark at the door" % id) and ok
		for st: Dictionary in scene["steps"]:
			if st.has("who"):
				ok = _check(st["who"] in scene["who"], "%s: %s is not there" % [id, st["who"]]) and ok
			if st.has("act"):
				ok = _check(st["act"] == "sit" or Visitor.GESTURE_TIME.has(st["act"]), "%s: unknown gesture %s" % [id, st["act"]]) and ok
	for r: Dictionary in VisitData.REMARKS:
		ok = _check(VisitStage.STAGES.has(r.get("stage", "door")) and Visitor.GESTURE_TIME.has(r.get("act", "look")), "%s: unknown place or gesture" % r["id"]) and ok
	return ok


## Once they know each other, Zaleya reads the name over the windows aloud,
## standing under it; afterwards she leaves by the door like everybody.
func test_zaleya_asks_about_the_name_of_the_ship() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("emir", 4))
	await _tree().process_frame
	g.state.visits.append("cocuk")
	g.state.trust["zab"] = GameState.TRUST_STEPS[2]
	var v := g.room.visit
	v.begin({"kind": "talk", "who": "zab"})
	var ok := _check(_play(v, 0, func() -> bool: return v.at == 1 and v.phase == VisitStage.Phase.TALK) and v.is_open(), "she never speaks")
	ok = _check(v._stage == "sign" and "r_eklips" in g.state.said and v._line[0][0] == "“Eklips.”", "she does not read the sign: %s %s" % [v._stage, v._line]) and ok
	# the whole name is in the picture, above her and clear of the slip
	var sign_: Node3D = g.room.props.pieces["SignShip"]
	var cam := g.room.camera
	var face := cam.unproject_position(v.people[0].head_point())
	var view := cam.get_viewport().get_visible_rect().size
	for x in [-1.55, 1.55]:
		for y in [-0.45, 0.45]:
			var at := cam.unproject_position(sign_.global_transform * Vector3(x, y, 0.1))
			ok = _check(at.x > 0.0 and at.x < view.x and at.y > 0.0 and at.y < face.y - 40.0, "the name is cut off: %s of %s" % [at, view]) and ok
	ok = _check(_play(v), "she never leaves") and ok
	v.begin({"kind": "talk", "who": "zab"})
	ok = _check(_play(v, 0, func() -> bool: return v.at == 1 and v.phase == VisitStage.Phase.TALK) and v._stage == "door", "she says it twice") and ok
	ok = _check(_play(v), "the second visit never ends") and ok
	_end(g)
	return ok


func test_visitors_come_in_the_order_of_the_story() -> bool:
	var s := GameState.new("mira", 11)
	s.tick(5.0)
	var ok := _check(s.caller == "", "somebody came before the story began")
	# everything before the first visit is done
	for step in StoryData.STEPS:
		if step["id"] == "ziyaret":
			break
		s.story_done.append(step["id"])
	s.visit_wait = 0.0
	s.tick(0.1)
	ok = _check(s.waiting() == {"kind": "story", "id": "kapida"}, "the first visitor is not there: %s" % s.caller) and ok
	s.visit_over(s.waiting())
	ok = _check(s.caller == "" and "kapida" in s.visits and s.visit_wait > 60.0, "the visit does not end") and ok
	# later one of the people already met drops by
	s.visit_wait = 0.0
	s.tick(0.1)
	ok = _check(s.waiting().get("kind", "") == "talk" and s.waiting().get("who", "") == "zib", "only Ziravi is known so far: %s" % s.caller) and ok
	# and somebody waiting is still there after loading
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	ok = _check(again.caller == s.caller, "the caller was forgotten") and ok
	return ok


func test_a_story_visit_from_the_knock_to_the_goodbye() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("leyla", 3))
	await _tree().process_frame
	var s := g.state
	for step in StoryData.STEPS:
		if step["id"] == "ziyaret":
			break
		s.story_done.append(step["id"])
	s.add_memory_geode("su_canlari")
	s.visit_wait = 0.0
	s.tick(0.1)
	var ok := _check(g.room.life.calling and g.room.player.hints["airlock_door"] != WorkshopPlayer.HINTS["airlock_door"], "nothing shows that somebody waits")
	var money := s.money
	g._on_used("airlock_door")
	var v := g.room.visit
	ok = _check(v.is_open() and g.room.player.busy and v.people.size() == 1, "the visit did not begin") and ok
	ok = _check(not g.room.life.calling, "the beacon still calls") and ok
	var most := [0.0]
	var done := _play(v, 2, func() -> bool:
		most[0] = maxf(most[0], g.room.hangar.airlock.openness)
		return false)
	ok = _check(done, "the visit never ends") and ok
	ok = _check(most[0] > 0.99 and g.room.hangar.airlock.openness == 0.0 and not g.room.hangar.airlock.chamber.visible, "the door did not open and shut") and ok
	ok = _check(not g.room.player.busy and g.hud.visible, "the player is still held") and ok
	ok = _check("kapida" in s.visits and "ziyaret" in s.story_done, "the story did not move on") and ok
	ok = _check(s.money == money + 40 and not s.has_memory_geode(), "nothing changed hands: %d" % s.money) and ok
	ok = _check(int(s.trust["zib"]) >= 2, "a kind answer counts for nothing") and ok
	_end(g)
	return ok


func test_every_scene_can_be_played_to_its_end() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("asya", 5))
	await _tree().process_frame
	var ok := true
	for id: String in VisitData.SCENES:
		if id == "kapi":
			continue
		for answer in 2:
			g.room.visit.begin({"kind": "story", "id": id})
			ok = _check(_play(g.room.visit, answer), "%s never ends" % id) and ok
	ok = _check(g.state.has_tool("fork"), "the fork was not given") and ok
	_end(g)
	return ok


func test_a_memory_goes_back_to_its_owner() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("teo", 9))
	await _tree().process_frame
	var s := g.state
	s.memories["sari_kapi"] = "open"
	g.room.visit.begin({"kind": "talk", "who": "zib"})
	var v := g.room.visit
	var offered := [false]
	var before: int = s.trust["zib"]
	_play(v, 1, func() -> bool:
		if v.hud != null and v.hud.has_choices():
			offered[0] = offered[0] or v._options.any(func(o: Dictionary) -> bool: return o.get("memory", "") == "sari_kapi")
		return false)
	var ok := _check(offered[0], "the memory cannot be handed over")
	ok = _check(s.memories["sari_kapi"] == "given" and int(s.trust["zib"]) >= before + 4, "the memory was not given back") and ok
	# another person is not offered a memory that is not theirs
	s.memories["okul"] = "open"
	g.room.visit.begin({"kind": "talk", "who": "zub"})
	ok = _check(not g.room.visit.steps[-1]["choice"].any(func(o: Dictionary) -> bool: return o.has("memory")), "Ubzum is offered Zaleya's memory") and ok
	g.room.visit.stop()
	_end(g)
	return ok


func test_both_endings() -> bool:
	var g := _game()
	var ok := true
	for how in ["kal", "git"]:
		var s := GameRoot.fresh("baran", 2)
		s.flags["gate"] = true
		g.start(s)
		await _tree().process_frame
		g.room.visit.begin({"kind": "story", "id": "kapi"})
		ok = _check(g.room.hangar.airlock.chamber.get_node_or_null("Gate") != null, "the gate is not there") and ok
		_play(g.room.visit, 0, func() -> bool: return not g.stack.is_empty())
		ok = _check(g.stack.size() == 1 and g.stack[0] is EndingScreen, "no choice at the end") and ok
		var e := g.stack[0] as EndingScreen
		(e.find_child(how, true, false) as Button).pressed.emit()
		ok = _check(s.ending == how, "the choice was not kept") and ok
		for i in StoryData.ENDINGS[how]["lines"].size():
			(e.find_child("Next", true, false) as Button).pressed.emit()
			await _tree().process_frame
		for i in 30:
			await _tree().process_frame
		if how == "kal":
			ok = _check(not g.in_menu and _play(g.room.visit) and not g.room.player.busy, "staying should go on in the station") and ok
		else:
			ok = _check(g.in_menu, "going should lead back to the cover") and ok
	_end(g)
	return ok


func test_a_visitor_moves_like_somebody_alive() -> bool:
	var p := Visitor.new()
	_tree().root.add_child(p)
	p.setup("zib", 4)
	p.set_process(false)
	p.place(Vector3.ZERO, Vector3(0, 0, 2))
	var ok := _check(p.skeleton.get_bone_count() >= 18, "bones are missing")
	var bone := p.skeleton.find_bone("chest")
	var seen := {}
	for i in 240:
		p.step(STEP)
		seen[p.skeleton.get_bone_pose_rotation(bone)] = true
	ok = _check(seen.size() > 200, "stands like a statue") and ok
	var came := [false]
	p.arrived.connect(func() -> void: came[0] = true)
	p.walk([Vector3(0.4, 0, 1.5), Vector3(1.0, 0, 2.6)])
	var fastest := 0.0
	var at := p.position
	for i in 300:
		p.step(STEP)
		fastest = maxf(fastest, p.position.distance_to(at) / STEP)
		at = p.position
	ok = _check(came[0] and p.position.distance_to(Vector3(1.0, 0, 2.6)) < 0.05, "did not arrive: %s" % p.position) and ok
	ok = _check(fastest < 1.2, "rushes: %.2f m/s" % fastest) and ok
	# the gaze follows, within what a neck can do
	p.gaze = p.position + Vector3(3, 1.6, 0)
	for i in 60:
		p.step(STEP)
	var turned := p.skeleton.get_bone_pose_rotation(p.skeleton.find_bone("head")).get_euler().y
	ok = _check(absf(turned) < deg_to_rad(60) and absf(turned) > deg_to_rad(8), "the head turned %.0f degrees" % rad_to_deg(turned)) and ok
	p.free()
	return ok
