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
	(menu.find_child("new", true, false) as Button).pressed.emit()
	ok = _check(g.stack.size() == 2 and g.stack[1] is CharacterScreen, "no personnel files") and ok
	var files := g.stack[1] as CharacterScreen
	files.pick("kaan")
	(files.find_child("Go", true, false) as Button).pressed.emit()
	await _tree().process_frame
	ok = _check(not g.in_menu and g.stack.is_empty() and g.state.character == "kaan", "the new game did not start") and ok
	ok = _check(g.state.on_bench.size() + g.state.bin.size() == 3 and g.room.geode_bench.has_geode(), "three rocks should wait") and ok
	ok = _check(g.room.player.mode == WorkshopPlayer.WALK and not g.room.player.busy and g.room.player.mouse_captured and g.hud.visible, "not walking after the start") and ok
	_end(g)
	return ok


func test_every_hook_opens_its_page_and_the_clock_waits() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("mira", 3))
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
	g.start(GameRoot.fresh("asya", 4))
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
	ok = _check(not g.in_menu and g.state.money == 100 and g.state.character == "asya", "the save did not come back") and ok
	_end(g)
	return ok


func test_low_energy_dims_the_ship_lamps_and_quartz_brings_them_back() -> bool:
	var g := _game()
	g.start(GameRoot.fresh("defne", 5))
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


## Every page can be built with an empty game and with a full one, at every
## text size, without spilling over the 1280 x 720 picture.
func test_pages_fit_the_picture_at_every_text_size() -> bool:
	var ok := true
	var poor := GameRoot.fresh("defne", 1)
	var rich := GameRoot.fresh("baran", 2)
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
	var makers := {
		"terminal": func(s: GameState, tab: String) -> UiScreen:
			var t := TerminalScreen.new()
			t.setup(s, tab)
			return t,
		"notebook": func(s: GameState, tab: String) -> UiScreen:
			var t := NotebookScreen.new()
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
	var tabs := {"terminal": ["sell", "orders", "tools"], "notebook": ["log", "words", "memories", "stones", "people"], "stores": ["tray", "shelf", "stack"]}
	for size: float in GameSettings.TEXT_SIZES:
		UiKit.text_scale = size
		for state: GameState in [poor, rich]:
			for n: String in makers:
				for tab: String in tabs.get(n, [""]):
					var page: UiScreen = makers[n].call(state, tab)
					page.set_anchors_preset(Control.PRESET_TOP_LEFT)
					page.size = Vector2(1280, 720)
					_tree().root.add_child(page)
					await _tree().process_frame
					var need := page._stack.get_combined_minimum_size()
					if need.x > 1250.0 or need.y > 712.0:
						ok = _check(false, "%s %s at %.2f needs %s" % [n, tab, size, need])
					page.queue_free()
	UiKit.text_scale = 1.0
	return ok
