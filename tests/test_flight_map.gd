extends RefCounted
## The pilot's map (scripts/ui/flight_map.gd): every stone of the flight is on
## it, one that was scanned where it is, the others near where they are; a
## click marks one and the compass points to it; M opens and shuts it while the
## flight waits.

const Pages := preload("res://tests/test_pages.gd")
const STEP := 1.0 / 30.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _flying(state: GameState) -> WorkshopRoom:
	var r := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	r.state = state
	_tree().root.add_child(r)
	r.flight.set_process(false)
	r.flight.enter()
	for i in 400:
		r.flight.step(STEP)
		if r.flight.mode == DroneStation.Mode.FLY:
			break
	return r


func _map(f: DroneStation) -> FlightMap:
	var m := FlightMap.new()
	m.setup(f)
	return m


func _click(m: FlightMap, p: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = p
	m._on_map_input(e)


func test_every_stone_is_on_the_map() -> bool:
	var ok := true
	for n in 3:
		var state := GameState.new(20 + n)
		state.zone = ["akinti", "sayfa", "bogaz"][n]
		state.stats["cracked"] = 60
		var r := _flying(state)
		var f := r.flight
		var all := f.belt.stones
		all[2]["known"] = true
		all[9]["known"] = true
		var m := _map(f)
		_tree().root.add_child(m)
		ok = _check(m._places.size() == BeltField.STONES, "%d stones on the map" % m._places.size()) and ok
		var off := 0.0
		for e: Array in m._places:
			var s: Dictionary = e[0]
			var far := BeltField.place(s).distance_to(s["at"])
			off = maxf(off, far)
			ok = _check(far == 0.0 if s["known"] else far < BeltField.GUESS, "a stone is %.1f m from where the map has it" % far) and ok
			ok = _check(m.on_map(s["at"]).distance_to(e[1]) < FlightMap.PATCH * FlightMap.MAP.x / m.view.size.x, "a stone lies outside its patch") and ok
			for p: Vector2 in [e[1], e[2]]:
				ok = _check(Rect2(Vector2.ZERO, FlightMap.MAP).grow(-12.0).has_point(p), "a stone hangs over the map's edge: %s" % p) and ok
			for o: Array in m._places:
				ok = _check(is_same(o, e) or (o[2] as Vector2).distance_to(e[2]) > FlightMap.APART * 0.8, "two pictures cover each other: %s, %s" % [o[2], e[2]]) and ok
		ok = _check(off > 1.0, "the map knows what nobody scanned") and ok
		var counted := 0
		for some: Array in m.kinds().values():
			counted += some.size()
			ok = _check(some.size() < 2 or m._far(some[0]) <= m._far(some[1]), "the nearest is not first") and ok
		ok = _check(counted == all.size() and m._rows.size() == m.kinds().size(), "the list has %d stones" % counted) and ok
		m.free()
		r.free()
	return ok


func test_a_click_marks_a_stone_and_the_compass_keeps_it() -> bool:
	var r := _flying(GameState.new(31))
	var f := r.flight
	var m := _map(f)
	_tree().root.add_child(m)
	var ok := _check(f.mark.is_empty() and m._note.find_child("Unmark", true, false) == null, "something is marked before the first click")
	var e: Array = m._places[4]
	_click(m, e[2])
	ok = _check(is_same(f.mark, e[0]) and m.kind == e[0]["info"]["shell"], "the click marked nothing") and ok
	ok = _check((m._rows[m.kind] as Button).button_pressed and m._note.find_child("Unmark", true, false) != null, "the list does not show the mark") and ok
	_click(m, e[2])
	ok = _check(f.mark.is_empty(), "a second click does not take the mark away") and ok
	(m._rows[m.kinds().keys()[0]] as Button).pressed.emit()
	ok = _check(is_same(f.mark, m.kinds().values()[0][0]), "a line of the list does not mark its nearest stone") and ok
	m.free()
	# near it the pilot is told once, and the scanner makes it sure
	var s := f.mark
	f.hud.told.visible = false
	f.at = BeltField.place(s) + Vector3(0, 3, 0)
	f._watch_mark()
	ok = _check(f.hud.told.visible, "nobody says that the marked stone is close") and ok
	f.hud.told.visible = false
	f._watch_mark()
	ok = _check(not f.hud.told.visible, "it is said twice") and ok
	f.hud.root.size = Vector2(1280, 720)
	f.hud.step(STEP)
	# taken aboard, the mark is gone
	f._take(s)
	ok = _check(f.mark.is_empty() and not f.belt.stones.any(func(q: Dictionary) -> bool: return is_same(q, s)), "the mark stays where no stone is any more") and ok
	r.free()
	return ok


func test_m_opens_the_map_and_the_flight_waits() -> bool:
	var g := (load("res://scenes/game.tscn") as PackedScene).instantiate() as GameRoot
	_tree().root.add_child(g)
	g.start(GameRoot.fresh(3))
	await _tree().process_frame
	_key("map")
	var ok := _check(g.stack.is_empty(), "the map opens inside the ship")
	g._on_used("drone_desk")
	var f := g.room.flight
	f.set_process(false)
	_key("map")
	ok = _check(g.stack.is_empty(), "the map opens before the drone is out") and ok
	for i in 400:
		f.step(STEP)
		if f.mode == DroneStation.Mode.FLY:
			break
	f.vel = Vector3(0, 0, -3)
	_key("map")
	ok = _check(g.stack.size() == 1 and g.stack[0] is FlightMap and f.still and not f.hud.visible, "M does not open the map") and ok
	var was := [f.at, f.vel, float(f.drone()["cell"])]
	f.set_process(true)
	for i in 8:
		await _tree().process_frame
	ok = _check(was == [f.at, f.vel, float(f.drone()["cell"])], "something moved under the map") and ok
	(g.stack[0] as FlightMap).pick(f.belt.stones[3])
	_key("map")
	await _tree().process_frame
	ok = _check(g.stack.is_empty() and not f.still and f.hud.visible and not f.mark.is_empty(), "M does not shut the map") and ok
	_key("map")
	_key("ui_cancel")
	await _tree().process_frame
	ok = _check(g.stack.is_empty() and f.mode == DroneStation.Mode.FLY, "Esc does not shut the map") and ok
	g.free()
	return ok


func _key(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	_tree().root.push_input(e)


func test_the_map_fits_at_every_text_size() -> bool:
	var pages := Pages.new()
	var root := _tree().root
	var was := [root.size, root.content_scale_size, UiKit.text_scale]
	root.size = Pages.VIEW
	root.content_scale_size = Pages.VIEW
	var state := pages._full()
	state.bin.clear()
	var r := _flying(state)
	var shells := FlightMap.ROWS + ["ani_tasi"]
	for i in r.flight.belt.stones.size():                      # one of each kind: the longest list there can be
		r.flight.belt.stones[i]["info"] = {"shell": shells[i % 6], "dusty": false, "grams": 160, "memory": "x" if i % 6 == 5 else ""}
	r.flight.belt.stones[1]["known"] = true
	r.flight.set_mark(r.flight.belt.stones[1])
	var ok := true
	for size: float in Pages.SIZES:
		UiKit.text_scale = size
		var m := _map(r.flight)
		root.add_child(m)
		m._opening.custom_step(1.0)
		for tab: String in ["near", "belt"]:
			m.tab_button(tab).pressed.emit()
			for i in 3:
				await _tree().process_frame
			ok = pages._look_over("map %s at %.2f" % [tab, size], m) and ok
			if tab == "belt":
				ok = _check(m.body.find_children("Out_*", "", true, false).size() == FlightMap.ROWS.size(), "a shell has no list") and ok
				# the columns stand under each other in every line
				var xs := {}
				for line in m.body.find_children("*", "HBoxContainer", true, false):
					if line.get_child_count() == 6 and line.get_parent() is Container:
						xs[roundi((line.get_child(3) as Control).global_position.x)] = true
				ok = _check(xs.size() == 1, "the columns stand apart: %s" % [xs.keys()]) and ok
		m.free()
	r.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	return ok
