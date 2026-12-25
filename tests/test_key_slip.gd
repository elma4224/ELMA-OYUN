extends RefCounted
## The slip low on the left (KeySlip): it names the keys for what the player is
## doing right now, follows them everywhere, and covers nothing.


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
	return g


func _says(g: GameRoot) -> Array:
	return KeySlip.rows_now(g.room).map(func(r: Array) -> String: return "%s: %s" % r)


func test_it_follows_what_the_player_does() -> bool:
	var g := _game()
	await _tree().process_frame
	var p := g.room.player
	var gb := g.room.geode_bench
	var tools := g.room.tools
	gb.instant = true
	g.hud._refresh_slow()
	var ok := _check(g.hud.keys.visible and g.hud.keys._rows == KeySlip.FOOT, "on foot it does not tell how to walk")
	p.enter_mode(WorkshopPlayer.BENCH)
	g.hud._refresh_slow()
	ok = _check(g.hud.keys.visible and g.hud.keys._rows == KeySlip.rows_now(g.room), "at the bench it does not follow") and ok
	ok = _check(not p.hud.stand.visible, "the old hint about getting up lies over it") and ok
	ok = _check("Sol tık: kısa: dinle" in _says(g) and "Sol tık: basılı tut, bırak: vur" in _says(g) and "{q}: kalk" in _says(g), "with the hammer: %s" % [_says(g)]) and ok
	ok = _check(not _says(g).any(func(s: String) -> bool: return s.ends_with("alet seç")), "one tool, and it says choose") and ok
	# more tools, and stones that want one of them first
	g.state.tools.assign(ToolData.RAIL)
	tools.set_owned(g.state.tools)
	ok = _check("1 - 8: alet seç" in _says(g), "with every tool: %s" % [_says(g)]) and ok
	gb.set_active_shell("arduvaz_mavi", {"shell": "arduvaz_mavi", "dusty": true, "grams": 100, "memory": ""})
	ok = _check(_says(g)[0] == "5: fırçayı al", "over a dusty shell: %s" % [_says(g)]) and ok
	tools.choose("brush")
	ok = _check(_says(g)[0] == "Sol tık: basılı tut, tozu al", "with the brush: %s" % [_says(g)]) and ok
	tools.choose("hammer")
	# into the stone and through it
	for i in 12:
		if gb.fine.is_open():
			break
		gb.press()
	ok = _check("Sol tık: basılı tut, süpür" in _says(g) and "{a} {d}: taşı çevir" in _says(g), "over the sand: %s" % [_says(g)]) and ok
	gb.press()
	ok = _check("Sol tık: basılı tut, fırçala" in _says(g) and "Boşluk: su sık" in _says(g), "with the crystal in the hand: %s" % [_says(g)]) and ok
	g.free()
	return ok


func test_a_humming_stone_asks_for_the_fork() -> bool:
	var g := _game()
	await _tree().process_frame
	var gb := g.room.geode_bench
	gb.instant = true
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	g.state.tools.assign(ToolData.RAIL)
	g.room.tools.set_owned(g.state.tools)
	gb.set_active_shell(GeodeBench.MEMORY, {"shell": GeodeBench.MEMORY, "dusty": false, "grams": 120, "memory": "su_canlari"})
	var ok := _check(gb.shell == GeodeBench.MEMORY and _says(g)[0] == "8: çatalı al", "at a humming stone: %s" % [_says(g)])
	ok = _check(not _says(g).any(func(s: String) -> bool: return s.ends_with("vur")), "it says strike the humming stone") and ok
	g.room.tools.choose("fork")
	ok = _check(_says(g)[0] == "Fare: taşta yavaşça gezdir", "with the fork: %s" % [_says(g)]) and ok
	g.free()
	return ok


## Every line on the slip names a key there is and stays short.
func test_the_lines_are_short_and_name_real_keys() -> bool:
	var ok := true
	var all: Array = KeySlip.FOOT + KeySlip.FLIGHT
	for id: String in KeySlip.TOOL:
		all += KeySlip.TOOL[id]
	for r: Array in all:
		ok = _check(not "{" in KeyMap.own_keys(r[0]) and String(r[1]).length() <= 24, "%s" % [r]) and ok
	for id: String in ToolData.RAIL + FineWork.DIGGERS:
		ok = _check(KeySlip.TOOL.has(id), id + " has no line") and ok
	for id: String in KeySlip.TAKE:
		ok = _check(ToolData.number(id).to_int() > 0, id + " has no number") and ok
	return ok


func test_a_cap_lights_up_with_its_key() -> bool:
	var row := KeyHelp.caps("{w} {e}")
	_tree().root.add_child(row)
	var w := row.get_child(0) as PanelContainer
	var e := row.get_child(1) as PanelContainer
	var dark := w.get_theme_stylebox("panel")
	Input.action_press("move_forward")
	KeyHelp.light(row)
	var ok := _check(w.get_theme_stylebox("panel") != dark and not bool(e.get_meta("lit", false)), "W is held and its cap stays dark, or E lights up")
	Input.action_release("move_forward")
	KeyHelp.light(row)
	ok = _check(w.get_theme_stylebox("panel") == dark, "the cap stays lit") and ok
	row.free()
	return ok


func test_the_settings_shut_it() -> bool:
	var g := _game()
	await _tree().process_frame
	GameSettings.set_value("key_help", false)
	g.hud.refresh_keys()
	var ok := _check(not g.hud.keys.visible, "it is shut and still there")
	g.room.player.enter_mode(WorkshopPlayer.BENCH)
	ok = _check(g.room.player.hud.stand.visible, "without it nothing says how to get up") and ok
	GameSettings.set_value("key_help", true)
	g.hud.refresh_keys()
	ok = _check(g.hud.keys.visible and not g.room.player.hud.stand.visible, "it does not come back, or both are there") and ok
	g.free()
	return ok


## At every text size it covers neither the goal nor the tools, on foot and at
## the bench with everything on the rail.
func test_it_covers_nothing() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size, UiKit.text_scale]
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var ok := true
	for scale: float in GameSettings.TEXT_SIZES:
		UiKit.text_scale = scale
		var g := _game()
		UiKit.text_scale = scale
		g.state.tools.assign(ToolData.RAIL)
		g.room.tools.set_owned(g.state.tools)
		for bench: bool in [false, true]:
			if bench:
				g.room.player.enter_mode(WorkshopPlayer.BENCH)
			g.hud.show_mode()
			await _tree().process_frame
			await _tree().process_frame
			var r := g.hud.keys.get_global_rect()
			ok = _check(g.hud.keys.visible and Rect2(8, 8, 1264, 704).encloses(r), "at %.2f it hangs out of the picture: %s" % [scale, r]) and ok
			for other: Control in [g.hud.goal, g.hud.purse, g.hud.strip, g.hud.geode]:
				if other.visible:
					ok = _check(not other.get_global_rect().intersects(r), "at %.2f, bench %s, it covers the %s: %s, %s" % [scale, bench, other.name, r, other.get_global_rect()]) and ok
		g.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	return ok
