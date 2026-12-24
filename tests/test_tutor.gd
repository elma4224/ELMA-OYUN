extends RefCounted
## The tutorial of a new game (scripts/ui/tutor.gd): one card after the other,
## each gone once the player did what it says; shut on the pause page; never in
## a save that is older than it.

const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _game() -> GameRoot:
	var g := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	g.start(GameRoot.fresh(3))
	g.hud.tutor.set_process(false)
	return g


func _press(gb: GeodeBench) -> void:
	gb.instant = true
	gb.press()


func test_every_card_goes_when_its_work_is_done() -> bool:
	var g := _game()
	var t := g.hud.tutor
	var gb := g.room.geode_bench
	var p := g.room.player
	var state := g.state
	gb.instant = true
	t.step(STEP)
	var ok := _check(t._shown == "walk" and t.card != null and not t.speaks(), "the tutorial does not begin with walking: %s" % t._shown)
	p.position += Vector3(0, 0, 0.9)
	t.step(STEP)
	p.position += Vector3(0, 0, 0.9)
	p.yaw += 1.2
	t.step(STEP)
	ok = _check(t._shown == "sit" and t.place_of("workbench") != Vector3.INF, "after a few steps it says %s" % t._shown) and ok
	p.enter_mode(WorkshopPlayer.BENCH)
	t.step(STEP)
	ok = _check(t._shown == "listen" and t.speaks(), "at the bench it says %s" % t._shown) and ok
	g.hud._show_geode()
	ok = _check(not g.hud.geode.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "kısa: dinle"), "the geode's slip says the same as the card") and ok
	gb.split.heard = 0.6
	t.step(STEP)
	ok = _check(t._shown == "listen", "a dull sound is enough") and ok
	gb.split.heard = 1.0
	t.step(STEP)
	ok = _check(t._shown == "strike", "after listening it says %s" % t._shown) and ok
	_press(gb)
	t.step(STEP)
	ok = _check(t._shown == "split", "after the first crack it says %s" % t._shown) and ok
	# up in the middle of the work: the way back to the bench, nothing lost
	p.enter_mode(WorkshopPlayer.WALK)
	t.step(STEP)
	ok = _check(t._shown == "sit" and state.tutor == 4, "away from the bench it says %s" % t._shown) and ok
	p.enter_mode(WorkshopPlayer.BENCH)
	t.step(STEP)
	ok = _check(t._shown == "split", "back at the bench it says %s" % t._shown) and ok
	for i in 12:
		if gb.fine.is_open():
			break
		_press(gb)
	t.step(STEP)
	ok = _check(t._shown == "sweep", "over the sand it says %s" % t._shown) and ok
	gb.fine.share = FineWork.EASY
	t.step(STEP)
	ok = _check(t._shown == "pull", "when it is loose it says %s" % t._shown) and ok
	_press(gb)
	t.step(STEP)
	ok = _check(t._shown == "clean", "with the crystal in the hand it says %s" % t._shown) and ok
	gb.fine.stage = FineWork.Stage.SHOW
	t.step(STEP)
	ok = _check(t._shown == "tray", "with a clean crystal it says %s" % t._shown) and ok
	state.stats["cracked"] = 1
	gb.fine.close()
	gb.split.started = false                        # the next stone lies on the mat
	gb.split.taps = 0
	t.step(STEP)
	ok = _check(t._shown == "up", "after the tray it says %s" % t._shown) and ok
	gb.split.taps = 1
	t.step(STEP)
	ok = _check(t._shown == "" and t.card == null and state.tutor > 0, "it talks while the next stone is worked on: %s" % t._shown) and ok
	p.enter_mode(WorkshopPlayer.WALK)
	t.step(STEP)
	ok = _check(t._shown == "fly" and t.place_of("drone_desk") != Vector3.INF, "on foot again it says %s" % t._shown) and ok
	state.stats["caught"] = 1
	t.step(STEP)
	ok = _check(t._shown == "sell" and t.place_of("trade_kiosk") != Vector3.INF, "after the flight it says %s" % t._shown) and ok
	state.stats["sold"] = 1
	t.step(STEP)
	ok = _check(t._shown == "end", "after the sale it says %s" % t._shown) and ok
	t.step(Tutor.LAST + 0.1)
	t.step(STEP)
	ok = _check(state.tutor == -1 and t._shown == "" and t.card == null, "the last card stays") and ok
	g.free()
	return ok


func test_whoever_is_quicker_skips_the_cards() -> bool:
	var g := _game()
	var t := g.hud.tutor
	g.state.stats["cracked"] = 3
	t.step(STEP)
	var ok := _check(t._shown == "fly", "somebody with three stones is told: %s" % t._shown)
	g.free()
	return ok


func test_it_is_kept_in_the_file_and_shut_on_the_pause_page() -> bool:
	var g := _game()
	var t := g.hud.tutor
	g.state.tutor = 1
	t.step(STEP)
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.state.to_dict()))
	var ok := _check(GameState.from_dict(d).tutor == 1, "the step is not in the save")
	d.erase("tutor")
	ok = _check(GameState.from_dict(d).tutor == -1, "a save from before is taught") and ok
	g.open_pause()
	var page := g.stack[0] as PauseScreen
	var b := page.find_child("tutor", true, false) as Button
	ok = _check(b != null, "the pause page cannot shut the tutorial") and ok
	if b != null:
		b.pressed.emit()
	await _tree().process_frame
	t.step(STEP)
	ok = _check(g.state.tutor == -1 and g.stack.is_empty() and t.card == null, "the tutorial goes on") and ok
	g.open_pause()
	ok = _check(g.stack[0].find_child("tutor", true, false) == null, "the button is there though nothing is taught") and ok
	g.free()
	return ok


## Every card fits between the goal and the purse, at every text size.
func test_the_cards_fit_the_picture() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size, UiKit.text_scale]
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var ok := true
	for scale: float in [1.0, 1.3]:
		UiKit.text_scale = scale
		var g := _game()
		UiKit.text_scale = scale
		var t := g.hud.tutor
		for i in Tutor.STEPS.size():
			g.state.tutor = i
			t._show(Tutor.STEPS[i]["id"])
			await _tree().process_frame
			await _tree().process_frame
			var r := t.card.get_global_rect()
			ok = _check(Rect2(8, 8, 1264, 704).encloses(r), "%s at %.1f hangs out of the picture: %s" % [Tutor.STEPS[i]["id"], scale, r]) and ok
			for other: Control in [g.hud.goal, g.hud.purse]:
				ok = _check(not other.get_global_rect().intersects(r), "%s at %.1f covers the %s: %s, %s" % [Tutor.STEPS[i]["id"], scale, other.name, r, other.get_global_rect()]) and ok
		g.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	return ok
