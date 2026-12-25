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


## Where a point lies in a 16:9 picture, 0..1 from the top left.
func _on_screen(cam: Camera3D, p: Vector3) -> Vector2:
	var l := cam.transform.affine_inverse() * p
	var k := tan(deg_to_rad(cam.fov) * 0.5)
	return Vector2(0.5 + 0.5 * l.x / -l.z / k * 9.0 / 16.0, 0.5 - 0.5 * l.y / -l.z / k)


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
	g.start(GameRoot.fresh(4))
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
	var s := GameState.new(11)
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
	g.start(GameRoot.fresh(3))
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
	ok = _check(g.room.film.playing and g.room.film.id == "kapida" and not v.is_open() and not g.hud.visible, "nobody is seen outside first") and ok
	g.room.film.skip()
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
	g.start(GameRoot.fresh(5))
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


## They use the name the player has typed, in what they say and in the answers.
func test_the_visitors_know_the_name() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(3, {}, "Ege"))
	await _tree().process_frame
	var v := g.room.visit
	v.begin({"kind": "talk", "who": "zub"})
	v._say(v.people[0], [["{ad},", "{ad},", 0], ["ziri vasa.", "biraz dur.", 2]])
	var ok := _check(ZuvaTongue.spoken(v._line) == "Ege, ziri vasa." and ZuvaTongue.heard(v._line, 3) == "Ege, biraz dur.", "he says %s" % [v._line])
	for who: String in VisitData.TALK:
		ok = _check(str(VisitData.TALK[who]).contains("{ad}"), "%s never says the name" % who) and ok
	v.stop()
	_end(g)
	return ok


## The mason weighs the player's own hammer: while he holds it, it hangs neither
## on the belt nor at the bench, and he gives it back.
func test_the_mason_borrows_the_hammer() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(4))
	await _tree().process_frame
	var belt := g.room.player.body.belt
	var v := g.room.visit
	var ok := _check("hammer" in belt.tools(), "no hammer on the belt: %s" % [belt.tools()])
	v.begin({"kind": "story", "id": "usta"})
	ok = _check(_play(v, 0, func() -> bool: return v.phase == VisitStage.Phase.COME) and v.people[0]._held == null, "he brings a hammer along") and ok
	ok = _check(_play(v, 0, func() -> bool: return v._stage == "bench" and v.phase == VisitStage.Phase.TALK) and v.people[0]._held != null, "he does not take the hammer") and ok
	ok = _check(not "hammer" in belt.tools() and "chisel" in belt.tools() and not g.room.tools.nodes["hammer"].visible, "there are two hammers: %s" % [belt.tools()]) and ok
	# he weighs it on his open palm, high enough to be seen over the slip with the words
	for i in 40:
		v.step(1.0 / 30.0)
	var arm: Skeleton3D = v.people[0].skeleton
	var lies := arm.global_transform * arm.get_bone_global_pose(arm.find_bone("hand_r")) * (v.people[0]._held.get_child(0) as Node3D).transform
	var seen := _on_screen(g.room.camera, lies * Vector3(-0.15, 0.03, 0))
	ok = _check(v.people[0].act == "weigh" and lies.basis.y.normalized().y > 0.7, "the hammer does not lie on his palm: %s, %s" % [v.people[0].act, lies.basis.y]) and ok
	ok = _check(seen.x > 0.1 and seen.x < 0.95 and seen.y > 0.1 and seen.y < 0.74, "the hammer is out of sight: %s" % seen) and ok
	ok = _check(_play(v) and "hammer" in belt.tools(), "the hammer did not come back: %s" % [belt.tools()]) and ok
	_end(g)
	return ok


## Seen from outside, the player's own figure is part of every scene: at the
## edge of the picture, nobody's face behind it, the helmet shut while the
## airlock stands open.
func test_the_player_stands_in_the_picture() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(5))
	await _tree().process_frame
	var v := g.room.visit
	var body := g.room.player.body
	var cam := g.room.camera
	var ok := _check(g.room.player.is_outside(), "the game does not begin behind the shoulder")
	for id: String in VisitData.SCENES:
		if id == "kapi":
			continue
		v.begin({"kind": "story", "id": id})
		var bare := [false]
		var seen := {}
		_play(v, 0, func() -> bool:
			bare[0] = bare[0] or (g.room.hangar.airlock.openness > 0.02 and not body.visor_shut)
			if v.phase != VisitStage.Phase.TALK or v._glide < 1.0 or v._curtain > 0.0 or seen.has(v._stage):
				return false
			seen[v._stage] = true
			var me := _on_screen(cam, body.head_point())
			var r := absf(_on_screen(cam, body.head_point() + cam.basis.x * 0.17).x - me.x)
			if me.x < 0.07 or me.x > 0.22 or me.y < 0.08:
				push_error("%s at %s: the figure stands at %s" % [id, v._stage, me])
				ok = false
			for p in v.people:
				var face := _on_screen(cam, p.head_point())
				if face.x < me.x + r + 0.06 or face.x > 0.96 or face.y < 0.06 or face.y > 0.62:
					push_error("%s at %s: %s is not to be seen (%s, the figure %s, %.2f wide)" % [id, v._stage, p.id, face, me, r])
					ok = false
			return false)
		ok = _check(not bare[0], "%s: the airlock opens before the helmet is shut" % id) and ok
		ok = _check(not body.visor_shut and g.room.player.is_outside() and g.room.player.is_processing(), "%s: the player is not back" % id) and ok
	_end(g)
	return ok


## Through the player's own eyes there is no figure, only the edge of the visor.
func test_a_visit_through_the_players_own_eyes() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(6))
	await _tree().process_frame
	g.room.player.set_third(false, true)
	var v := g.room.visit
	v.begin({"kind": "story", "id": "kapida"})
	var glass := func() -> float: return (v.hud.visor.material as ShaderMaterial).get_shader_parameter("shut")
	var ok := _check(v.phase == VisitStage.Phase.OPEN and g.room.player.away, "the figure plays along")
	_play(v, 0, func() -> bool: return v.phase == VisitStage.Phase.TALK)
	ok = _check(v.hud.visor.visible and is_equal_approx(glass.call(), 1.0), "the visor is not shut") and ok
	var last := [1.0]
	ok = _check(_play(v, 0, func() -> bool:
		if v.hud != null:
			last[0] = glass.call()
		return false), "the visit never ends") and ok
	ok = _check(last[0] < 0.05 and not g.room.player.away and not g.room.player.busy, "the visor stays before the eyes: %.2f" % last[0]) and ok
	_end(g)
	return ok


func test_a_memory_goes_back_to_its_owner() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(9))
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
		var s := GameRoot.fresh(2)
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


## After somebody has left, nobody knocks for a few minutes, and the goal does not
## send the player to a door with nobody behind it.
func test_guests_do_not_come_one_right_after_the_other() -> bool:
	var ok := true
	for seed_value in 6:
		var s := GameState.new(40 + seed_value)
		for step in StoryData.STEPS:
			if step["id"] == "ziyaret":
				break
			s.story_done.append(step["id"])
		s.add_memory_geode("su_canlari")
		var left := -1.0
		var came := 0
		for i in 3600:
			s.tick(1.0)
			if s.caller == "":
				continue
			came += 1
			if left >= 0.0:
				ok = _check(s.play_time - left >= GameState.GUEST_REST.x - 1.0, "%s knocks %.0f s after the last guest" % [s.caller, s.play_time - left]) and ok
			var v := s.waiting()
			if v["kind"] == "story":
				ok = _check(StoryData.goal(StoryData.current(s), s) == StoryData.current(s)["goal"], "somebody waits and the goal does not say so") and ok
				for step: Dictionary in VisitData.SCENES[v["id"]]["steps"]:
					s.apply_visit_step(step)
			s.visit_over(v)
			left = s.play_time
			s.story_done.append_array(["siparis", "depo", "guven"].filter(func(x: String) -> bool: return not x in s.story_done))      # as if the work between were done
			s.check_story()
			var now := StoryData.current(s)
			if now.has("visit"):
				ok = _check(StoryData.goal(now, s) == StoryData.NOT_YET and StoryData.title(now, s) == StoryData.QUIET, "“%s” while nobody is there" % now["goal"]) and ok
		ok = _check(came >= 3, "only %d guests in an hour" % came) and ok
	return ok


## The step before the first guest: E at the airlock leads out, the bolt is
## tightened, somebody stands on the hill, and that is all that happens.
func test_the_first_time_somebody_is_only_seen() -> bool:
	var g := _game()
	var fresh := GameRoot.fresh(3)
	for step in StoryData.STEPS:
		if step["id"] == "ayak":
			break
		fresh.story_done.append(step["id"])
	g.start(fresh)
	await _tree().process_frame
	var s := g.state
	var ok := _check(StoryData.current(s)["id"] == "ayak" and g.room.player.hints["airlock_door"] == "Dışarı çık", "the airlock does not say that one can go out: %s" % g.room.player.hints["airlock_door"])
	var money := s.money
	g._on_used("airlock_door")
	var f := g.room.film
	ok = _check(f.playing and f.id == "ayak", "E at the airlock does nothing") and ok
	f.pressing = true
	for i in 1200:
		if not f.playing:
			break
		f.step(STEP)
	ok = _check(not f.playing and "ayak" in s.story_done and s.caller == "" and not g.room.visit.is_open(), "it is more than a look") and ok
	ok = _check(s.money == money and g.hud.visible and not g.room.player.busy, "the workshop is not back") and ok
	ok = _check(g.room.player.hints["airlock_door"] == WorkshopPlayer.HINTS["airlock_door"], "the airlock still leads out") and ok
	_end(g)
	# a save from before the bolt is not sent back to it
	var old := GameState.new(4)
	for step in StoryData.STEPS:
		if step["id"] == "ziyaret":
			break
		if step["id"] != "ayak":
			old.story_done.append(step["id"])
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(old.to_dict())))
	return _check(StoryData.current(again)["id"] == "ziyaret", "an old save has to go back: %s" % StoryData.current(again)["id"]) and ok
