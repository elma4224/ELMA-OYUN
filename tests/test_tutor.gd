extends RefCounted
## The tutorial of a new game (scripts/ui/tutor.gd): one card after the other
## with the keys it needs, each gone once the player did what it says; shut and
## begun again on the pause page; the tools that come later are told once.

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


## Holds an action's key for so many seconds of the tutorial's time.
func _hold(t: Tutor, action: String, seconds: float) -> void:
	Input.action_press(action)
	for i in ceili(seconds / STEP):
		t.step(STEP)
	Input.action_release(action)


func _ticks(t: Tutor) -> int:
	var n := 0
	for r in t.card.find_child("Rows", true, false).get_children():
		n += 1 if r.get_child_count() > 2 and (r.get_child(2) as Control).modulate.a > 0.5 else 0
	return n


func test_every_card_goes_when_its_work_is_done() -> bool:
	var g := _game()
	var t := g.hud.tutor
	var gb := g.room.geode_bench
	var p := g.room.player
	var state := g.state
	gb.instant = true
	t.step(STEP)
	var ok := _check(t._shown == "walk" and t.card != null and not t.speaks(), "the tutorial does not begin with walking: %s" % t._shown)
	# every key it names gets its tick, then the card goes
	for i in 2:
		p.position += Vector3(0, 0, 0.9)
		p.yaw += 0.6
		t.step(STEP)
	ok = _check(t._shown == "walk" and _ticks(t) == 1, "looking round: %d ticks on %s" % [_ticks(t), t._shown]) and ok
	_hold(t, "move_forward", 0.6)
	_hold(t, "sprint", 0.5)
	ok = _check(t._shown == "walk" and _ticks(t) == 3, "after walking and running: %d ticks on %s" % [_ticks(t), t._shown]) and ok
	_hold(t, "drone_up", 0.05)
	ok = _check(t._shown == "sit" and t.place_of("workbench") != Vector3.INF, "after the four keys it says %s" % t._shown) and ok
	p.enter_mode(WorkshopPlayer.BENCH)
	t.step(STEP)
	ok = _check(t._shown == "listen" and t.speaks(), "at the bench it says %s" % t._shown) and ok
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
	ok = _check(t._shown == "fly" and t.goal_place() == "drone_desk" and t.place_of("drone_desk") != Vector3.INF, "on foot again it says %s" % t._shown) and ok
	state.stats["caught"] = 1
	t.step(STEP)
	ok = _check(t._shown == "sell" and t.goal_place() == "trade_kiosk" and t.place_of("trade_kiosk") != Vector3.INF, "after the flight it says %s" % t._shown) and ok
	state.stats["sold"] = 1
	t.step(STEP)
	ok = _check(t._shown == "tablet", "after the sale it says %s" % t._shown) and ok
	g.room.tablet.times += 1
	t.step(STEP)
	ok = _check(t._shown == "end", "after the tablet it says %s" % t._shown) and ok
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
	g = _game()
	t = g.hud.tutor
	t.step(STEP)
	for i in 3:                                      # walks and looks round, but never runs or jumps
		g.room.player.position += Vector3(0, 0, 0.8)
		g.room.player.yaw += 0.5
		t.step(STEP)
	ok = _check(t._shown == "walk", "the first card goes at once") and ok
	t.step(Tutor.PATIENCE)
	ok = _check(t._shown == "sit", "it waits for ever for a jump: %s" % t._shown) and ok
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
	d.erase("tutor_from")
	ok = _check(GameState.from_dict(d).tutor == -1 and GameState.from_dict(d).tutor_from.is_empty(), "a save from before is taught") and ok
	g.open_pause()
	var b := g.stack[0].find_child("tutor", true, false) as Button
	ok = _check(b != null and b.text == "Öğreticiyi kapat", "the pause page cannot shut the tutorial") and ok
	b.pressed.emit()
	await _tree().process_frame
	t.step(STEP)
	ok = _check(g.state.tutor == -1 and g.stack.is_empty() and t.card == null, "the tutorial goes on") and ok
	g.free()
	return ok


## Somebody far into the game wants it once more: what was done before does not
## count, and the counts are in the save.
func test_it_begins_again() -> bool:
	var g := _game()
	var t := g.hud.tutor
	g.state.tutor = -1
	for k: String in ["cracked", "caught", "sold"]:
		g.state.stats[k] = 40
	t.step(STEP)
	var ok := _check(t._shown == "", "it teaches though it is shut")
	g.open_pause()
	var b := g.stack[0].find_child("tutor", true, false) as Button
	ok = _check(b != null and b.text == "Öğreticiyi aç", "the pause page cannot begin it") and ok
	b.pressed.emit()
	await _tree().process_frame
	t.step(STEP)
	ok = _check(g.stack.is_empty() and g.state.tutor == 0 and t._shown == "walk", "it does not begin with walking: %d %s" % [g.state.tutor, t._shown]) and ok
	var d: Dictionary = JSON.parse_string(JSON.stringify(g.state.to_dict()))
	ok = _check(GameState.from_dict(d).tutor_from == {"cracked": 40, "caught": 40, "sold": 40}, "the counts are not in the save: %s" % [GameState.from_dict(d).tutor_from]) and ok
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	t.step(STEP)
	ok = _check(t._shown == "listen", "at the bench it says %s" % t._shown) and ok
	# from the tablet too
	g.open_tablet("keys")
	(g.stack[0].find_child("Lesson", true, false) as Button).pressed.emit()
	await _tree().create_timer(UiScreen.OPEN_TIME + 0.15).timeout
	ok = _check(g.stack.is_empty() and g.state.tutor == 0, "the tablet does not begin it") and ok
	# nothing left to crack: first some stones
	g.room.player.enter_mode(WorkshopPlayer.WALK)
	g.state.tutor = 2
	g.state.bin.clear()
	g.room.geode_bench.active = null
	t.step(STEP)
	ok = _check(t._shown == "fetch", "without a stone it says %s" % t._shown) and ok
	g.free()
	return ok


## Brush, heat gun, fork and drill: one card when a stone first asks for them,
## none the second time, and none for somebody without the tool.
func test_later_tools_are_told_once() -> bool:
	var g := _game()
	var t := g.hud.tutor
	var gb := g.room.geode_bench
	gb.instant = true
	g.state.tutor = -1
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	var ok := true
	for e: Array in [["dust", "brush", {"shell": "arduvaz_mavi", "dusty": true, "grams": 100, "memory": ""}], ["ice", "heat_gun", {"shell": "buz_kabuk", "dusty": false, "grams": 110, "memory": ""}],
			["hum", "fork", {"shell": GeodeBench.MEMORY, "dusty": false, "grams": 120, "memory": "su_canlari"}], ["iron", "drill", {"shell": "demir_murdum", "dusty": false, "grams": 120, "memory": ""}]]:
		var info: Dictionary = e[2]
		g.room.tools.set_owned(["hammer"])
		gb.set_active_shell(info["shell"], info.duplicate())
		t.step(STEP)
		ok = _check(t._shown == "", "%s: a card about a tool nobody has: %s" % [e[0], t._shown]) and ok
		g.room.tools.set_owned(["hammer", e[1]])
		t.step(STEP)
		ok = _check(t._shown == e[0] and t.speaks(), "%s: it says %s" % [e[0], t._shown]) and ok
		match e[0]:                                        # the work is done
			"dust", "ice":
				gb.work_cover(Vector3.UP, 1.0, 360.0)
			"hum":
				gb.open_memory_stone()
			"iron":
				gb.active.set_meta("drilled", true)
		t.step(STEP)
		ok = _check(t._shown == "" and g.state.flags.get("ders_" + e[0], false), "%s: it is not learnt" % e[0]) and ok
		if e[0] == "hum":
			gb.press()
		gb.set_active_shell(info["shell"], info.duplicate())
		t.step(STEP)
		ok = _check(t._shown == "", "%s: it is told again" % e[0]) and ok
	g.free()
	return ok


## The story sends the player to a place for the first time: the pin shows the
## way there, and never again once it was used.
func test_the_pin_shows_the_way_to_a_new_place() -> bool:
	var g := _game()
	var t := g.hud.tutor
	g.state.tutor = -1
	g.state.story_done.assign(["ilk_tas", "isin", "terminal"])
	t.step(STEP)
	var ok := _check(t.goal_place() == "power_unit" and t.place_of("power_unit") != Vector3.INF, "for the ship's fuel it points at '%s'" % t.goal_place())
	g._on_used("power_unit")
	ok = _check(t.goal_place() == "", "it still points there") and ok
	for id: String in StoryData.PLACES:
		ok = _check(StoryData.STEPS.any(func(s: Dictionary) -> bool: return s["id"] == id), "no step %s" % id) and ok
		ok = _check(WorkshopPlayer.HINTS.has(StoryData.PLACES[id]), "no place %s" % StoryData.PLACES[id]) and ok
	g.free()
	return ok


## Every card names each key it needs, and its text wraps inside.
func test_every_card_names_its_keys() -> bool:
	var ok := true
	for list: Array in [Tutor.STEPS, Tutor.LATER, Tutor.BETWEEN]:
		for s: Dictionary in list:
			ok = _check(not (s["rows"] as Array).is_empty() and not "{" in KeyMap.own_keys(s["text"]), "%s has no key" % s["id"]) and ok
			for r: Array in s["rows"]:
				ok = _check(not "{" in KeyMap.own_keys(r[0]) and String(r[1]).length() > 3, "%s: %s" % [s["id"], r]) and ok
	for e: Array in [["hum", "fork"], ["dust", "brush"], ["ice", "heat_gun"], ["iron", "drill"], ["pull", "tongs"]]:
		ok = _check(Tutor.card_of(e[0])["rows"][0][0] == str(ToolData.number(e[1])), "%s calls the %s by a wrong number" % e) and ok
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
		for list: Array in [Tutor.STEPS, Tutor.LATER, Tutor.BETWEEN]:
			for i in list.size():
				g.state.tutor = i if list == Tutor.STEPS else -1
				t._show(list[i]["id"])
				await _tree().process_frame
				await _tree().process_frame
				var r := t.card.get_global_rect()
				ok = _check(Rect2(8, 8, 1264, 420).encloses(r), "%s at %.1f hangs out of its place: %s" % [list[i]["id"], scale, r]) and ok
				for other: Control in [g.hud.goal, g.hud.purse, g.hud.keys]:
					ok = _check(not other.get_global_rect().intersects(r), "%s at %.1f covers the %s: %s, %s" % [list[i]["id"], scale, other.name, r, other.get_global_rect()]) and ok
		g.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	return ok
