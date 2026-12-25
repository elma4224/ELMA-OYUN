extends RefCounted
## How many pictures a second the game asks for: a laptop must not run hot for
## nothing (GameSettings.pace, GameRoot._wanted_pace).


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


## Every picture stays up for a whole number of the screen's own.
func test_an_even_share_of_what_the_screen_shows() -> bool:
	var ok := true
	for hz: float in [59.94, 60.0, 75.0, 90.0, 100.0, 120.0, 143.9, 144.0, 165.0, 180.0, 240.0, 360.0]:
		for want: int in [30, 60]:
			var got := GameSettings.pace(want, hz)
			var times := hz / got
			ok = _check(got <= want * 1.45 and got >= want * 0.7, "%d wanted on %.1f Hz gives %d" % [want, hz, got]) and ok
			ok = _check(roundi(times) == 1 or got == roundi(hz / roundf(times)), "%d on %.1f Hz: a picture stays up %.2f times" % [got, hz, times]) and ok
	ok = _check(GameSettings.pace(60, 165.0) == 55 and GameSettings.pace(60, 144.0) == 72 and GameSettings.pace(60, 60.0) == 61, "the usual screens") and ok
	ok = _check(GameSettings.pace(0, 165.0) == 0 and GameSettings.pace(60, -1.0) == 60, "no limit, or a screen that does not tell") and ok
	return ok


func test_less_when_nobody_looks() -> bool:
	var g := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	g.start(GameRoot.fresh(3))
	var was: int = GameSettings.get_value("fps")
	var focus := g.get_window().has_focus()
	var ok := _check(was == 60, "a new player is given %d" % was)
	ok = _check(g._wanted_pace() == (60 if focus else GameSettings.REST_FPS), "walking: %d" % g._wanted_pace()) and ok
	g.open_pause()
	ok = _check(g._wanted_pace() == GameSettings.REST_FPS, "on the pause page: %d" % g._wanted_pace()) and ok
	GameSettings.set_value("fps", 0)
	ok = _check(g._wanted_pace() == GameSettings.REST_FPS, "on the pause page without a limit: %d" % g._wanted_pace()) and ok
	g._pop(g.stack[-1])
	ok = _check(g._wanted_pace() == (0 if focus else GameSettings.REST_FPS), "without a limit: %d" % g._wanted_pace()) and ok
	GameSettings.set_value("fps", was)
	g.free()
	return ok
