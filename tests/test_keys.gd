extends RefCounted
## The player's own keys: every action has one, two actions never share one,
## the settings page changes them, and the marks on the picture follow.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _begin() -> void:
	GameSettings.file = "user://test_tus_%d.cfg" % OS.get_process_id()          # the runner works in several processes
	KeyMap.reset()


func _end() -> void:
	KeyMap.reset()
	if FileAccess.file_exists(GameSettings.file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.file))
	GameSettings.file = GameSettings.FILE


func _event(key: Key, down := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = down
	return e


func _press(key: Key) -> void:
	_tree().root.push_input(_event(key))
	_tree().root.push_input(_event(key, false))


## The keys of the input map, the second ones left out.
func _bound() -> Dictionary:
	var out := {}
	for a: String in KeyMap.ACTIONS:
		out[a] = (InputMap.action_get_events(a)[0] as InputEventKey).physical_keycode
	return out


func test_the_usual_keys() -> bool:
	_begin()
	var ok := true
	var seen := {}
	for a: String in KeyMap.ACTIONS:
		var k := KeyMap.key_of(a)
		ok = _check(not seen.has(k) and KeyMap.allows(a, k), "%s: key %d is taken" % [a, k]) and ok
		seen[k] = true
		ok = _check(KeyMap.CAPTIONS.has(a) and KeyMap.name_of(a) != "", "%s has no name" % a) and ok
		for one: int in KeyMap.ACTIONS[a]:
			ok = _check(InputMap.event_is_action(_event(one as Key), a), "%s does not hear key %d" % [a, one]) and ok
	var rows: Array = SettingsScreen.KEY_ROWS[0] + SettingsScreen.KEY_ROWS[1]
	rows.sort()
	var all: Array = KeyMap.ACTIONS.keys()
	all.sort()
	ok = _check(rows == all, "the settings page misses an action") and ok
	ok = _check(KeyMap.fill("Taş Rafı [E]") == "Taş Rafı [E]" and KeyMap.key_name(KEY_SPACE) == "Boşluk", "wrong names on the keys") and ok
	_end()
	return ok


func test_a_new_key_is_kept_and_two_actions_change_places() -> bool:
	_begin()
	var ok := _check(KeyMap.choose("interact", KEY_G) == "", "nobody had G")
	ok = _check(_bound()["interact"] == KEY_G and KeyMap.fill("Kullan [E]") == "Kullan [G]", "G does not work") and ok
	ok = _check(KeyMap.choose("notebook", KEY_Q) == "leave_bench", "it does not say whose key it was") and ok
	ok = _check(_bound()["notebook"] == KEY_Q and _bound()["leave_bench"] == KEY_J, "they did not change places") and ok
	GameSettings.save_file()
	KeyMap.reset()
	ok = _check(_bound()["interact"] == KEY_E and KeyMap.is_usual(), "the usual keys did not come back") and ok
	GameSettings.load_file()
	KeyMap.apply()
	ok = _check(_bound()["interact"] == KEY_G and _bound()["notebook"] == KEY_Q and _bound()["leave_bench"] == KEY_J, "the file lost the keys") and ok
	ok = _check(KeyMap.choose("notebook", KEY_J) == "leave_bench" and KeyMap.choose("interact", KEY_E) == "" and KeyMap.is_usual(), "back by hand should leave nothing in the file") and ok
	_end()
	return ok


func test_the_space_bar_stays_with_the_drone() -> bool:
	_begin()
	var ok := _check(not KeyMap.allows("notebook", KEY_SPACE) and KeyMap.allows("drone_up", KEY_SPACE), "the notebook may have the space bar")
	ok = _check(KeyMap.choose("drone_up", KEY_R) == "put_aside" and _bound()["drone_up"] == KEY_R, "R was not given away") and ok
	var got: int = _bound()["put_aside"]
	ok = _check(got != KEY_SPACE and got != KEY_R and KeyMap.allows("put_aside", got), "the stone at the bench got key %d" % got) and ok
	var all := _bound().values()
	ok = _check(all.all(func(k: int) -> bool: return all.count(k) == 1), "one key does two things") and ok
	_end()
	return ok


func test_a_spoilt_file_gives_the_usual_keys() -> bool:
	_begin()
	var ok := true
	for bad: Dictionary in [{"interact": KEY_Q}, {"interact": KEY_ESCAPE}, {"interact": "F"}, {"uç": KEY_F}, {"notebook": KEY_SPACE}, {"interact": KEY_F, "notebook": KEY_F}]:
		GameSettings.set_value("keys", bad)
		KeyMap.apply()
		ok = _check(KeyMap.is_usual() and _bound()["interact"] == KEY_E, "%s was taken" % bad) and ok
	_end()
	return ok


## Somebody put the notebook on M before the map took that key: what they chose
## stays, the map goes to a free one.
func test_a_new_action_does_not_take_a_key_the_player_uses() -> bool:
	_begin()
	GameSettings.set_value("keys", {"notebook": KEY_M, "view": KEY_B})
	KeyMap.apply()
	var ok := _check(KeyMap.key_of("notebook") == KEY_M and KeyMap.key_of("view") == KEY_B, "the player's own keys are gone")
	var k := KeyMap.key_of("map")
	ok = _check(k != KEY_M and k in KeyMap.SPARE, "the map is on key %d" % k) and ok
	ok = _check(_bound().values().size() == KeyMap.ACTIONS.size() and _bound()["map"] == k, "the input map does not follow") and ok
	_end()
	return ok


func test_the_settings_page_changes_a_key() -> bool:
	_begin()
	var page := SettingsScreen.new()
	page.setup()
	var said: Array[String] = []
	page.changed.connect(func(k: String) -> void: said.append(k))
	_tree().root.add_child(page)
	await _tree().process_frame
	var use := page.find_child("Key_interact", true, false) as Button
	var book := page.find_child("Key_notebook", true, false) as Button
	var ok := _check(use.text == "E" and book.text == "J" and page._usual.disabled, "the page does not show the keys")
	use.pressed.emit()
	ok = _check(use.text == "Tuşa bas", "it does not ask") and ok
	_press(KEY_ESCAPE)
	ok = _check(use.text == "E" and not page._closing, "Esc should only stop the asking") and ok
	use.pressed.emit()
	_press(KEY_SPACE)
	ok = _check(use.text == "Tuşa bas" and page._key_note.text.begins_with("Boşluk"), "Space was given away") and ok
	_press(KEY_J)
	ok = _check(use.text == "J" and book.text == "E" and said == ["keys"], "J and E did not change places: %s %s %s" % [use.text, book.text, said]) and ok
	ok = _check(page._key_note.text.contains("Günlük") and page._key_note.text.ends_with("E."), "it does not say so: " + page._key_note.text) and ok
	_press(KEY_K)
	ok = _check(use.text == "J", "a key was taken though nobody asked") and ok
	page._usual.pressed.emit()
	ok = _check(use.text == "E" and book.text == "J" and page._usual.disabled, "the usual keys did not come back") and ok
	page.queue_free()
	_end()
	return ok


func test_the_game_follows_the_new_keys() -> bool:
	_begin()
	SaveStore.folder = "user://test_tus_%d" % OS.get_process_id()
	var g := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	g.start(GameRoot.fresh(3))
	await _tree().process_frame
	g._open_settings()
	var page := g.stack[-1] as SettingsScreen
	page._ask("notebook")
	_press(KEY_G)
	page._ask("interact")
	_press(KEY_F)
	page.close()
	await _tree().create_timer(UiScreen.OPEN_TIME + 0.2).timeout
	var ok := _check(g.stack.is_empty() and not g.room.player.busy, "the settings page did not close")
	var shown: Array = g.hud.keys.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	ok = _check("F" in shown and not "E" in shown, "the slip still shows %s" % [shown]) and ok
	g.room.player.hud.show_walk("Araştırma Masası [E]")
	ok = _check(g.room.player.hud.hint.text == "Araştırma Masası [F]", "the hint says " + g.room.player.hud.hint.text) and ok
	_press(KEY_J)
	ok = _check(g.stack.is_empty(), "J still opens the log") and ok
	_press(KEY_G)
	ok = _check(g.stack.size() == 1 and g.stack[0] is TabletScreen and (g.stack[0] as TabletScreen).page == "log", "G does not open the log") and ok
	await _tree().create_timer(UiScreen.OPEN_TIME + 0.1).timeout
	_press(KEY_G)
	await _tree().create_timer(UiScreen.OPEN_TIME + 0.2).timeout
	ok = _check(g.stack.is_empty() and not g.room.player.busy, "G does not close it again") and ok
	g.queue_free()
	for s in SaveStore.SLOTS:
		SaveStore.erase(s)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.folder))
	SaveStore.folder = "user://kayit"
	_end()
	return ok
