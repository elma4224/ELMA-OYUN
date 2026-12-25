extends RefCounted
## The tablet in the player's hands (TabletHold) and the page over its glass
## (TabletScreen): each page has a key, Tab takes it out and puts it away, the
## player gets the game back as it was, and the glass lies under the page.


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


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KeyMap.key_of(action) as Key
		e.keycode = e.physical_keycode
		e.pressed = down
		_tree().root.push_input(e)


func _wait() -> void:
	await _tree().create_timer(UiScreen.OPEN_TIME + 0.15).timeout


func test_every_page_has_its_key() -> bool:
	var g := _game()
	await _tree().process_frame
	var ok := true
	var free := g.room.camera.global_transform
	for p: Array in TabletScreen.PAGES:
		_press(p[2])
		var page := g.stack[0] as TabletScreen if g.stack.size() == 1 else null
		ok = _check(page != null and page.page == p[0] and g.room.player.busy and g.room.tablet.open and not g.hud.visible, "%s does not open the tablet at %s" % [KeyMap.name_of(p[2]), p[1]]) and ok
		if page == null:
			break
		await _wait()
		_press(p[2])
		await _wait()
		ok = _check(g.stack.is_empty() and not g.room.tablet.open and not g.room.player.busy and g.hud.visible, "%s does not shut it again" % KeyMap.name_of(p[2])) and ok
	ok = _check(g.room.camera.global_transform.origin.distance_to(free.origin) < 0.02, "the view did not come back") and ok
	# from one page to the next, and Tab
	_press("page_tools")
	await _wait()
	_press("page_words")
	ok = _check(g.stack.size() == 1 and (g.stack[0] as TabletScreen).page == "words", "another page's key does not turn to it") and ok
	_press("tablet")
	await _wait()
	ok = _check(g.stack.is_empty() and not g.room.player.busy, "Tab does not put it away") and ok
	_press("tablet")
	ok = _check(g.stack.size() == 1 and (g.stack[0] as TabletScreen).page == "words", "Tab does not open the page of last time") and ok
	g.free()
	return ok


func test_at_the_bench_and_after_a_jump() -> bool:
	var g := _game()
	await _tree().process_frame
	var p := g.room.player
	p.enter_mode(WorkshopPlayer.BENCH)
	var seat := g.room.camera.global_transform
	_press("tablet")
	var ok := _check(g.stack.size() == 1 and g.room.camera.global_transform.is_equal_approx(seat), "at the bench it does not come, or the view moves")
	await _wait()
	_press("tablet")
	await _wait()
	ok = _check(g.stack.is_empty() and p.mode == WorkshopPlayer.BENCH and not p.busy and g.room.geode_bench.input_enabled, "the bench does not go on after it") and ok
	p.enter_mode(WorkshopPlayer.WALK)
	for i in 4:
		await _tree().physics_frame
	p.jump()
	_press("page_orders")
	ok = _check(p.leap != "" and g.stack.is_empty(), "it comes out in the middle of a jump") and ok
	for i in 240:
		await _tree().physics_frame
		if not g.stack.is_empty():
			break
	ok = _check(p.leap == "" and g.stack.size() == 1 and (g.stack[0] as TabletScreen).page == "orders", "after the jump it does not come") and ok
	g.free()
	return ok


func test_not_where_it_would_be_in_the_way() -> bool:
	var g := _game()
	await _tree().process_frame
	g.open_pause()
	_press("tablet")
	var ok := _check(g.stack.size() == 1 and g.stack[0] is PauseScreen, "it opens over the pause page")
	g._close_all()
	g._go_on()
	g._on_used("drone_desk")
	_press("page_stones")
	ok = _check(g.room.flight.is_open() and g.stack.is_empty() and not g.room.tablet.open, "it opens while the drone is flown") and ok
	g.free()
	return ok


## The page is drawn over the picture, the glass is a thing in it: both have to
## lie on top of each other, in any window.
func test_the_glass_lies_under_the_page() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size]
	var ok := true
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1680, 720), Vector2i(1280, 960)]:
		root.size = size
		root.content_scale_size = size
		var g := _game()
		await _tree().process_frame
		for bench: bool in [false, true]:
			if bench:
				g.room.player.enter_mode(WorkshopPlayer.BENCH)
			g.open_tablet("log")
			g.room.tablet.step(0.1)
			await _tree().process_frame
			await _tree().process_frame
			ok = _check(g.room.tablet.is_up(), "it is not up") and ok
			var cam := g.room.camera
			var glass := g.room.tablet.find_child("TabletGlass", true, false) as MeshInstance3D
			var box := glass.get_aabb()
			var a := cam.unproject_position(glass.global_transform * Vector3(box.position.x, box.end.y, box.end.z))
			var b := cam.unproject_position(glass.global_transform * Vector3(box.end.x, box.position.y, box.end.z))
			var page := (g.stack[0] as TabletScreen).sheet.get_global_rect()
			ok = _check(absf(a.x - page.position.x) < 4.0 and absf(a.y - page.position.y) < 4.0 and absf(b.x - page.end.x) < 4.0 and absf(b.y - page.end.y) < 4.0,
				"%s, bench %s: the glass is %s..%s, the page %s..%s" % [size, bench, a, b, page.position, page.end]) and ok
			(g.stack[0] as TabletScreen).close()
			await _wait()
		g.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	return ok


## No finger goes into the tablet, and the thumbs lie on its front.
func test_the_hands_hold_it() -> bool:
	var g := _game()
	await _tree().process_frame
	g.open_tablet("log")
	for i in 4:
		await _tree().process_frame
	var t := g.room.tablet
	var ok := true
	for hand: PlayerHand in [g.room.hands.right, g.room.hands.left]:
		var at := t.global_transform.affine_inverse() * hand.global_transform.origin
		ok = _check(hand.is_visible_in_tree() and absf(absf(at.x) - TabletHold.WRIST.origin.x) < 0.01 and absf(at.y - TabletHold.WRIST.origin.y) < 0.01, "the %s hand is at %s" % ["left" if hand.left else "right", at]) and ok
	g.free()
	return ok


func test_the_clock() -> bool:
	var ok := _check(UiKit.clock_text(0.0) == "08:00" and UiKit.clock_text(16.0 * 3600.0) == "00:00" and UiKit.clock_text(65.0 * 60.0 + 59.0) == "09:05", "the clock runs wrong")
	ok = _check(UiKit.day_text(0.0) == "1. gün" and UiKit.day_text(16.0 * 3600.0 + 1.0) == "2. gün", "the days are counted wrong") and ok
	ok = _check(UiKit.until_text(65.0 * 60.0, 43.0 * 60.0) == "En geç 09:05, 22 dk kaldı", "until when: " + UiKit.until_text(65.0 * 60.0, 43.0 * 60.0)) and ok
	var g := _game()
	g.state.play_time = 754.0 * 60.0
	g.hud._refresh_slow()
	ok = _check(g.hud._clock.text == "20:34", "the purse shows " + g.hud._clock.text) and ok
	g.free()
	return ok


## The page about the tools says for each of them how it is used.
func test_every_tool_says_how() -> bool:
	var ok := true
	for id: String in ToolData.TOOLS:
		var how: Array = ToolData.info(id).get("how", [])
		ok = _check(not how.is_empty(), id + " does not say how it is used") and ok
		for row: Array in how:
			ok = _check(row.size() == 2 and String(row[1]).length() > 3 and not "{" in KeyMap.own_keys(row[0]), "%s: %s" % [id, row]) and ok
	return ok
