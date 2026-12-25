extends RefCounted
## The game around the workshop: the cover menu, starting a playthrough, the
## page every hook opens, the clock, and saving.

const GAME := "res://scenes/game.tscn"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


## A game with its files in a folder of its own.
func _game() -> GameRoot:
	SaveStore.folder = "user://test_akis_%d" % OS.get_process_id()          # the runner works in several processes
	GameSettings.file = "user://test_akis_ayarlar_%d.cfg" % OS.get_process_id()
	for s in SaveStore.SLOTS:
		SaveStore.erase(s)
	var g := (load(GAME) as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	return g


func _end(g: GameRoot) -> void:
	g.queue_free()
	for s in SaveStore.SLOTS:
		SaveStore.erase(s)
	if FileAccess.file_exists(GameSettings.file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.folder))
	SaveStore.folder = "user://kayit"
	GameSettings.file = GameSettings.FILE


func test_the_cover_opens_over_the_hangar_and_a_new_game_starts() -> bool:
	var g := _game()
	await _tree().process_frame
	var ok := _check(g.in_menu and g.stack.size() == 1 and g.stack[0] is MainMenu, "no cover at the start")
	ok = _check(g.room != null and g.room.player.busy and not g.room.player.mouse_captured, "the player is not held back behind the cover") and ok
	var menu := g.stack[0] as MainMenu
	ok = _check(menu.find_child("continue", true, false) == null, "offers to go on without a save") and ok
	var before := GameRoot.fresh(2)
	before.money = 777
	SaveStore.write("auto", before)
	# a game lies on the automatic save: first a question, and "Vazgeç" changes nothing
	(menu.find_child("new", true, false) as Button).pressed.emit()
	ok = _check(g.stack.size() == 2 and g.stack[1] is NewGameScreen, "a new game begins over a saved one without a question") and ok
	(g.stack[-1].find_child("stay", true, false) as Button).pressed.emit()
	ok = _check(g.stack.size() == 1 and menu.visible and int(SaveStore.summary("auto").get("money", 0)) == 777, "saying no does not lead back to the menu") and ok
	(menu.find_child("new", true, false) as Button).pressed.emit()
	(g.stack[-1].find_child("begin", true, false) as Button).pressed.emit()
	ok = _check(g.stack.size() == 2 and g.stack[1] is CharacterScreen, "no page to choose the look") and ok
	var files := g.stack[1] as CharacterScreen
	files.pick("emre")
	files.pick_suit("bordo")
	files.name_edit.text = " Ege "
	(files.find_child("Go", true, false) as Button).pressed.emit()
	await _tree().process_frame
	ok = _check(not g.in_menu and g.stack.is_empty() and g.state.look == {"who": "emre", "suit": "bordo"} and g.state.player_name == "Ege", "the new game did not start") and ok
	ok = _check(g.film != null and g.film.playing and g.room.player.busy, "a new game starts without its film") and ok
	ok = _check(int(SaveStore.summary("onceki").get("money", 0)) == 777, "the game before it is gone") and ok
	if g.film != null:
		g.film.skip()
	await _tree().process_frame
	ok = _check(g.state.on_bench.size() + g.state.bin.size() == 3 and g.room.geode_bench.has_geode(), "three rocks should wait") and ok
	ok = _check(g.room.player.mode == WorkshopPlayer.WALK and not g.room.player.busy and g.room.player.mouse_captured and g.hud.visible, "not walking after the start") and ok
	_end(g)
	return ok


func test_every_hook_opens_its_page_and_the_clock_waits() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(3))
	await _tree().process_frame
	var ok := true
	var pages := {"trade_kiosk": TerminalScreen, "research_desk": ResearchScreen, "station_plan": PlanScreen, "storage_crates": StoresScreen,
		"geode_crate": BinScreen, "power_unit": PowerScreen}
	for id: String in pages:
		g.room.player.player_interacted.emit(id)
		ok = _check(g.stack.size() == 1 and is_instance_of(g.stack[0], pages[id]), "%s opens %s" % [id, g.stack]) and ok
		ok = _check(g.room.player.busy and not g.room.player.mouse_captured and not g.hud.visible, "%s: the player is still free" % id) and ok
		var t := g.state.play_time
		await _tree().process_frame
		await _tree().process_frame
		ok = _check(g.state.play_time == t, "%s: the clock runs behind the page" % id) and ok
		g.stack[-1].close()
		ok = _check(g.stack.is_empty() and not g.room.player.busy and g.room.player.mouse_captured and g.hud.visible, "%s: closing leaves something open" % id) and ok
	var before := g.state.play_time
	await _tree().process_frame
	await _tree().process_frame
	ok = _check(g.state.play_time > before, "the clock stands still while walking") and ok
	_end(g)
	return ok


func test_pause_settings_and_saving() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(4, {"who": "kemal"}))
	await _tree().process_frame
	g.state.add_money(88)
	var ok := _check(g.room.player.on_escape.is_valid(), "Esc has no pause page")
	g.room.player.on_escape.call()
	ok = _check(g.stack.size() == 1 and g.stack[0] is PauseScreen, "no pause page") and ok
	(g.stack[0].find_child("settings", true, false) as Button).pressed.emit()
	ok = _check(g.stack.size() == 2 and g.stack[1] is SettingsScreen and not g.stack[0].visible, "settings did not open over the pause page") and ok
	(g.stack[1] as SettingsScreen)._change("mouse", 2.0)
	ok = _check(is_equal_approx(g.room.player.mouse_sensitivity, GameSettings.MOUSE_BASE * 2.0), "the mouse speed did not change") and ok
	(g.stack[1] as SettingsScreen)._change("quality", 0)
	ok = _check(g.room.light.quality == RoomLight.Quality.LOW, "the picture quality did not change") and ok
	(g.stack[1] as SettingsScreen)._change("mouse", 1.0)
	(g.stack[1] as SettingsScreen)._change("quality", 1)
	g.stack[1].close()
	ok = _check(g.stack.size() == 1 and g.stack[0].visible, "the pause page did not come back") and ok
	(g.stack[0].find_child("save", true, false) as Button).pressed.emit()
	(g.stack[1] as SavesScreen).picked.emit("2")
	ok = _check(SaveStore.exists("2") and int(SaveStore.summary("2")["money"]) == 100, "slot 2 was not written") and ok
	g.stack[1].close()
	(g.stack[0].find_child("menu", true, false) as Button).pressed.emit()
	await _tree().process_frame
	ok = _check(g.in_menu and SaveStore.exists("auto"), "leaving did not save") and ok
	var menu := g.stack[0] as MainMenu
	(menu.find_child("continue", true, false) as Button).pressed.emit()
	await _tree().process_frame
	ok = _check(not g.in_menu and g.state.money == 100 and g.state.look["who"] == "kemal", "the save did not come back") and ok
	_end(g)
	return ok


func _key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	_tree().root.push_input(e)


## Esc out there: the flight stands still under the pause page and goes on from
## the same place. Only Q brings the drone home.
func test_esc_holds_the_flight_still_and_q_brings_it_home() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(3))
	await _tree().process_frame
	g._on_used("drone_desk")
	var f := g.room.flight
	f.set_process(false)
	var ok := _check(f.is_open(), "the flight did not start")
	for i in 400:
		f.step(1.0 / 30.0)
		if f.mode == DroneStation.Mode.FLY:
			break
	f.vel = Vector3(0, 0, -3)
	f.cage.append({"shell": "buz_kabuk", "dusty": false, "grams": 77, "memory": ""})
	g.state.on_board = 1
	var rocks := g.state.bin.size() + g.state.on_bench.size()
	_key("ui_cancel")
	ok = _check(g.stack.size() == 1 and g.stack[0] is PauseScreen and f.mode == DroneStation.Mode.FLY, "Esc does not open the pause page in flight") and ok
	ok = _check(f.still and not f.hud.visible, "the flight goes on under the page") and ok
	var was := [f.at, f.vel, float(f.drone()["cell"]), g.state.play_time]
	f.set_process(true)
	for i in 12:
		await _tree().process_frame
	ok = _check(was == [f.at, f.vel, float(f.drone()["cell"]), g.state.play_time], "something moved while the game was paused") and ok
	_key("leave_bench")
	ok = _check(f.mode == DroneStation.Mode.FLY, "Q reached the drone through the page") and ok
	var saved := GameState.from_dict(JSON.parse_string(JSON.stringify(g.state.to_dict())))
	ok = _check(saved.bin.size() == rocks + 1 and int(saved.stats["caught"]) == int(g.state.stats["caught"]) + 1, "the stone in the cage is not in the save: %d of %d" % [saved.bin.size(), rocks + 1]) and ok
	_key("ui_cancel")
	await _tree().process_frame
	ok = _check(g.stack.is_empty() and not f.still and f.hud.visible and g.room.player.busy and not g.hud.visible, "the flight does not go on after the page") and ok
	for i in 6:
		await _tree().process_frame
	ok = _check(f.mode == DroneStation.Mode.FLY and f.at != was[0], "the drone stands still for good") and ok
	_key("leave_bench")
	ok = _check(f.mode == DroneStation.Mode.HOME, "Q does not bring the drone home") and ok
	_key("leave_bench")
	f.set_process(false)
	for i in 600:
		f.step(1.0 / 30.0)
		if not f.is_open():
			break
	ok = _check(not f.is_open() and g.state.bin.size() + g.state.on_bench.size() == rocks + 1 and g.state.aboard.is_empty(), "the stone did not come home") and ok
	ok = _check(g.state.to_dict()["bin"].size() == rocks + 1 and not g.room.player.busy and g.hud.visible, "the hall is not as it was") and ok
	_end(g)
	return ok


func _sizes(page: Control) -> Array:
	var keys := page.get_node_or_null("Keys")                  # filled again when the game goes on
	return page.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return keys == null or not keys.is_ancestor_of(l)) \
		.map(func(l: Label) -> int: return l.get_theme_font_size("font_size"))


## The pause page lies under the settings; it has the new size before anybody
## shuts it.
func test_a_new_text_size_shows_on_every_open_page_at_once() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(3))
	await _tree().process_frame
	g.open_pause()
	var ok := true
	var small := _sizes(g.stack[0])
	var small_hud := _sizes(g.hud.root)
	var small_keys := _sizes(g.hud.keys)
	g._on_pause("settings")
	for size: float in [1.3, 1.0]:
		(g.stack[1] as SettingsScreen)._change("text", size)
		await _tree().process_frame
		ok = _check(g.stack.size() == 2 and g.stack[0] is PauseScreen and not g.stack[0].visible and g.stack[1].visible, "the pages are mixed up") and ok
		for e: Array in [[small, _sizes(g.stack[0])], [small_hud, _sizes(g.hud.root)]]:
			ok = _check(e[0].size() == e[1].size() and e[0].size() > 2, "another page: %s, %s" % e) and ok
			for i in mini(e[0].size(), e[1].size()):
				ok = _check(absf(e[1][i] - e[0][i] * size) <= 1.0, "still the old size: %s, %s" % e) and ok
	(g.stack[1] as SettingsScreen).close()
	await _tree().process_frame
	ok = _check(g.stack.size() == 1 and g.stack[0].visible, "the pause page is gone") and ok
	g._on_pause("resume")
	await _tree().process_frame
	ok = _check(g.stack.is_empty() and g.hud.visible and not g.room.player.busy, "the game does not go on") and ok
	await _tree().process_frame
	ok = _check(small_keys.size() > 4 and _sizes(g.hud.keys) == small_keys, "the keys: %s, %s" % [small_keys, _sizes(g.hud.keys)]) and ok
	_end(g)
	return ok


func test_low_energy_dims_the_ship_lamps_and_quartz_brings_them_back() -> bool:
	var g := _game()
	g.start(GameRoot.fresh(5))
	var ok := _check(is_equal_approx(g.room.light.power, 1.0), "lamps not at full light")
	g.state.energy = 0.05
	for i in 60:
		g._process(0.1)
	ok = _check(g.room.light.power < 0.4, "lamps stay bright without energy") and ok
	for i in 2:
		g.state.add_stone(&"quartz")
		ok = _check(g.state.charge("quartz"), "the unit takes no quartz") and ok
	for i in 60:
		g._process(0.1)
	ok = _check(is_equal_approx(g.room.light.power, 1.0), "lamps did not come back") and ok
	_end(g)
	return ok


## "Hepsi" fills the slip with what nobody waits for; the rest stays unless it
## is added by hand.
func test_selling_everything_leaves_what_has_a_use() -> bool:
	var s := GameRoot.fresh(5)
	s.research.assign(["word_book"])                       # the next cards want two of them
	for i in 4:
		s.add_stone(&"rose_quartz", "temiz", 90 + i * 10)
	s.add_stone(&"lapis")
	var t := TerminalScreen.new()
	_tree().root.add_child(t)
	t.setup(s, "sell")
	var press := func(caption: String) -> bool:
		for b: Button in t.find_children("*", "Button", true, false):
			if b.text == caption and not b.disabled:
				b.pressed.emit()
				return true
		return false
	var ok := _check(press.call("Hepsi") and t.basket_ids().size() == 3, "the slip should hold two rose quartz and the lapis: %s" % [t.basket])
	ok = _check(press.call("Sat") and s.stones.size() == 2 and s.stones.all(func(x: Dictionary) -> bool: return x["mineral"] == "rose_quartz"), "two samples stay") and ok
	ok = _check(s.stones.map(func(x: Dictionary) -> int: return x["grams"]) == [90, 100], "the plainest ones stay as samples") and ok
	press.call("Hepsi")
	ok = _check(t.basket_ids().is_empty(), "nothing else to sell") and ok
	ok = _check(press.call("+") and press.call("+") and press.call("Sat") and s.stones.is_empty(), "by hand they can go too") and ok
	t.queue_free()
	return ok


## A full bin that waits for tools says so, and gives a rock back.
func test_the_bin_page_lets_a_rock_go() -> bool:
	var s := GameState.new(5)
	for i in s.bin_size():
		s.add_geode({"shell": "buz_kabuk", "dusty": false, "grams": 100, "memory": ""})
	s.add_memory_geode("su_canlari")
	var t := BinScreen.new()
	_tree().root.add_child(t)
	t.setup(s)
	var free := func() -> Array: return t.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Geri bırak" and not b.is_queued_for_deletion())
	var told := t.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with("Kutu dolu"))
	var ok := _check(told and free.call().size() == 5, "five rocks can go, the humming stone cannot")
	(free.call()[0] as Button).pressed.emit()
	ok = _check(s.bin.size() == 5 and s.has_memory_geode() and free.call().size() == 4, "one is gone") and ok
	t.queue_free()
	return ok


## The slips on the picture are as big as what is printed on them.
func test_the_geode_slip_fits_what_it_says() -> bool:
	var g := _game()
	await _tree().process_frame
	var s := GameRoot.fresh(5)
	s.bin.clear()
	for r in ["buz_kabuk", "buz_kabuk", "buz_kabuk"]:
		s.bin.append({"shell": r, "dusty": false, "grams": 100, "memory": ""})
	g.start(s)
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	g.hud.show_mode()
	var ok := true
	for bare in 2:
		for i in 4:
			await _tree().process_frame
		var need := g.hud.geode.get_combined_minimum_size()
		ok = _check(g.hud.geode.visible and g.hud.geode.size.y <= need.y + 1.0 and need.y < (330.0 if bare == 0 else 120.0), "the slip is %s, it needs %s" % [g.hud.geode.size, need]) and ok
		if bare == 0:
			ok = _check(g.hud.find_child("Aside", true, false) != null, "no button to put the ice aside") and ok
			g.room.geode_bench.active = null
			g.hud._show_geode()
	_end(g)
	return ok


## Once the shell is off, the card says what to watch out for with this crystal.
func test_the_geode_slip_tells_the_crystals_habits() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(5))
	var gb := g.room.geode_bench
	gb.instant = true
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	g.hud.show_mode()
	for i in 24:
		if not gb.fine.is_open():
			gb.press()
	var ok := _check(gb.fine.is_open(), "the stone does not open")
	var told := 0
	for id: StringName in Minerals.DATA:
		gb.mineral = id
		g.hud._show_geode()
		await _tree().process_frame
		var said := ""
		for l: Label in g.hud.geode.find_children("*", "Label", true, false):
			said += l.text + "|"
		var habits := Minerals.habits(id)
		told += mini(1, habits.size())
		ok = _check(habits.is_empty() or said.contains(habits[0]), "%s: the card does not say %s (%s)" % [id, habits, said]) and ok
		ok = _check(g.hud.geode.size.y <= 330.0, "%s: the card is %s" % [id, g.hud.geode.size]) and ok
	ok = _check(told > 10, "only %d crystals have habits" % told) and ok
	_end(g)
	return ok


## The fork over the humming stone: the slip shows how near the note is.
func test_the_slip_of_a_humming_stone_follows_the_note() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(5))
	var tools := g.room.tools
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	tools.set_owned(["hammer", "fork"])
	g.room.geode_bench.set_active_shell(GeodeBench.MEMORY, {"shell": GeodeBench.MEMORY, "dusty": false, "grams": 120, "memory": "su_canlari"})
	tools.choose("fork")
	g.hud.show_mode()
	g.hud._show_geode()
	g.hud._process(0.1)
	var ok := _check(g.hud.geode.visible and g.hud._work_gauge != null, "no slip for the humming stone")
	var quiet := float(g.hud._work_gauge.get_meta("value"))
	tools.nearness = 1.0
	g.hud._process(0.1)
	ok = _check(float(g.hud._work_gauge.get_meta("value")) > quiet + 0.3, "the bar stays at %.2f on the note" % quiet) and ok
	_end(g)
	return ok


func test_settings_file_keeps_what_was_chosen() -> bool:
	GameSettings.file = "user://test_ayarlar_%d.cfg" % OS.get_process_id()
	GameSettings.load_file()
	GameSettings.set_value("volume_music", 0.35)
	GameSettings.set_value("text", 1.15)
	GameSettings.save_file()
	GameSettings.values = GameSettings.DEFAULTS.duplicate()
	GameSettings.load_file()
	var ok := _check(is_equal_approx(GameSettings.get_value("volume_music"), 0.35) and is_equal_approx(GameSettings.get_value("text"), 1.15), "settings were not kept")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.file))
	GameSettings.file = GameSettings.FILE
	GameSettings.values = GameSettings.DEFAULTS.duplicate()
	return ok


## Feeds the watch `seconds` of frames at a steady speed; answers how long it took to complain.
func _watch_for(w: FrameWatch, from: float, seconds: float, fps: float) -> float:
	for i in int(seconds * fps):
		if w.frame(from + i / fps):
			return i / fps
	return -1.0


func test_the_frame_watch_knows_slow_from_busy() -> bool:
	var ok := _check(_watch_for(FrameWatch.new(), 100.0, 60.0, 60.0) < 0.0, "complains at 60 frames a second")
	var took := _watch_for(FrameWatch.new(), 100.0, 60.0, 20.0)
	ok = _check(took >= FrameWatch.WARM + FrameWatch.LOOK and took < 25.0, "a slow computer should be noticed in about twenty seconds, not %.1f" % took) and ok
	ok = _check(_watch_for(FrameWatch.new(), 100.0, 60.0, 1.0) > 0.0, "one frame a second is slow too") and ok
	var tv := FrameWatch.new()
	tv.refresh = 30.0
	ok = _check(_watch_for(tv, 100.0, 60.0, 30.0) < 0.0, "a 30 Hz screen is not a slow computer") and ok
	var w := FrameWatch.new()
	ok = _check(_watch_for(w, 0.0, 12.0, 60.0) < 0.0 and _watch_for(w, 16.0, 40.0, 60.0) < 0.0, "one long stop is not slowness") and ok
	w.restart()
	ok = _check(_watch_for(w, 90.0, 12.0, 20.0) < 0.0, "a new room gets time to warm up") and ok
	return ok


func test_a_slow_computer_gets_a_lighter_picture_until_the_player_chooses() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(2))
	var root := _tree().root
	var before := [root.scaling_3d_scale, root.scaling_3d_mode, root.msaa_3d, root.screen_space_aa]
	GameSettings.values = GameSettings.DEFAULTS.duplicate()
	g._watching = true
	g.ease_picture()
	var ok := _check(int(GameSettings.get_value("quality")) == 0 and g.room.light.quality == RoomLight.Quality.LOW and root.msaa_3d == Viewport.MSAA_2X, "the first step should be Hızlı")
	ok = _check(is_equal_approx(root.scaling_3d_scale, clampf(720.0 / root.size.y, 0.4, 1.0)), "Hızlı draws %.2f of %d lines" % [root.scaling_3d_scale, root.size.y]) and ok
	g.ease_picture()
	ok = _check(bool(GameSettings.get_value("saver")) and is_equal_approx(root.scaling_3d_scale, clampf(540.0 / root.size.y, 0.4, 1.0)) and root.msaa_3d == Viewport.MSAA_DISABLED, "the second step should draw fewer lines") and ok
	g.ease_picture()
	ok = _check(not g._watching, "nothing is left to give, it should stop looking") and ok
	GameSettings.load_file()
	ok = _check(bool(GameSettings.get_value("saver")) and int(GameSettings.get_value("quality")) == 0, "the lighter picture was not kept") and ok
	var s := SettingsScreen.new()
	s.setup()
	s._change("quality", 2)
	ok = _check(not GameSettings.get_value("saver") and not GameSettings.ease_picture() and int(GameSettings.get_value("quality")) == 2, "a quality chosen by hand has to stay") and ok
	s._change("quality", 0)
	ok = _check(GameSettings.ease_picture() and int(GameSettings.get_value("quality")) == 0, "Hızlı by hand may still draw fewer lines") and ok
	s.free()
	GameSettings.values = GameSettings.DEFAULTS.duplicate()
	root.scaling_3d_scale = before[0]
	root.scaling_3d_mode = before[1]
	root.msaa_3d = before[2]
	root.screen_space_aa = before[3]
	_end(g)
	return ok


## Every page can be built with an empty game and with a full one, at every
## text size, without spilling over the 1280 x 720 picture.
func test_pages_fit_the_picture_at_every_text_size() -> bool:
	var ok := true
	var poor := GameRoot.fresh(1)
	var rich := GameRoot.fresh(2)
	rich.tools.assign(ToolData.TOOLS.keys())
	rich.research.assign(ResearchData.NODES.keys())
	rich.rooms = {Vector2i(-1, 0): "depo", Vector2i(-1, 1): "sera", Vector2i(2, 0): "lab"}
	rich.stats["visits"] = 9
	rich.money = 12345
	rich.visits.assign(["kapida", "usta", "dinle"])
	for id: String in MemoryData.ORDER:
		rich.memories[id] = "open"
	for m: StringName in Economy.PRICE:
		rich.add_stone(m)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in 3:
		rich.add_order(OrderBook.make(rich, r))
	rich.play_time = 30.0 * 3600.0
	rich.guest_list = GuestList.make(rich, "zub", r)
	rich.gifts.assign(GiftData.ids())
	var makers := {
		"terminal": func(s: GameState, tab: String) -> UiScreen:
			var t := TerminalScreen.new()
			t.setup(s, tab)
			return t,
		"tablet": func(s: GameState, tab: String) -> UiScreen:
			var t := TabletScreen.new()
			t.setup(s, tab)
			return t,
		"stores": func(s: GameState, tab: String) -> UiScreen:
			var t := StoresScreen.new()
			t.setup(s, tab)
			return t,
		"research": func(s: GameState, _tab: String) -> UiScreen:
			var t := ResearchScreen.new()
			t.setup(s)
			return t,
		"plan": func(s: GameState, _tab: String) -> UiScreen:
			var t := PlanScreen.new()
			t.setup(s)
			return t,
		"bin": func(s: GameState, _tab: String) -> UiScreen:
			var t := BinScreen.new()
			t.setup(s)
			return t,
		"power": func(s: GameState, _tab: String) -> UiScreen:
			var t := PowerScreen.new()
			t.setup(s)
			return t,
		"pause": func(s: GameState, _tab: String) -> UiScreen:
			var t := PauseScreen.new()
			t.setup(s)
			return t,
		"settings": func(_s: GameState, _tab: String) -> UiScreen:
			var t := SettingsScreen.new()
			t.setup()
			return t,
		"character": func(_s: GameState, _tab: String) -> UiScreen:
			var t := CharacterScreen.new()
			t.setup()
			return t,
	}
	var tabs := {"terminal": ["sell", "orders", "list", "tools", "parts"], "tablet": TabletScreen.PAGES.map(func(p: Array) -> String: return p[0]), "stores": ["tray", "shelf", "stack"]}
	var was := _tree().root.size
	_tree().root.size = Vector2i(1280, 720)                    # (headless it is a small square)
	for size: float in GameSettings.TEXT_SIZES:
		UiKit.text_scale = size
		for state: GameState in [poor, rich]:
			for n: String in makers:
				for tab: String in tabs.get(n, [""]):
					var page: UiScreen = makers[n].call(state, tab)
					page.set_anchors_preset(Control.PRESET_TOP_LEFT)
					page.size = Vector2(1280, 720)
					_tree().root.add_child(page)
					for i in 3:                                # (lines wrap, then the sheet takes its height)
						await _tree().process_frame
					var need := (page._stack if page._stack != null else page.sheet).get_combined_minimum_size()
					if need.x > 1250.0 or need.y > (712.0 if page._stack != null else page.sheet.size.y + 0.5):
						ok = _check(false, "%s %s at %.2f needs %s" % [n, tab, size, need])
					page.queue_free()
	_tree().root.size = was
	UiKit.text_scale = 1.0
	return ok


## Every card of the memories, on the tablet and on its own page, whole at every text size.
func test_every_memory_card_fits_at_every_text_size() -> bool:
	var ok := true
	var s := GameState.new(1)
	for size: float in GameSettings.TEXT_SIZES:
		UiKit.text_scale = size
		for id: String in MemoryData.ORDER:
			s.memories = {id: "open"}
			var book := TabletScreen.new()
			book.setup(s)
			var alone := MemoryScreen.new()
			alone.setup(s, id)
			for page: UiScreen in [book, alone]:
				page.set_anchors_preset(Control.PRESET_TOP_LEFT)
				page.size = Vector2(1280, 720)
				_tree().root.add_child(page)
			book.show_page("memories")
			await _tree().process_frame
			for page: UiScreen in [book, alone]:
				var need := (page._stack if page._stack != null else page.sheet).get_combined_minimum_size()
				if need.x > 1250.0 or need.y > (712.0 if page._stack != null else page.sheet.size.y + 0.5):
					ok = _check(false, "%s in the %s at %.2f needs %s" % [id, "tablet" if page == book else "card", size, need])
				page.queue_free()
	UiKit.text_scale = 1.0
	return ok
