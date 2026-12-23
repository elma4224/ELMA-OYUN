extends RefCounted
## The opening film of a new game: it runs to its end, says every line, can be
## skipped at any moment, and leaves the room exactly as it found it.

const GAME := "res://scenes/game.tscn"
const STEP := 1.0 / 30.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _game() -> GameRoot:
	SaveStore.folder = "user://test_film_%d" % OS.get_process_id()
	GameSettings.file = "user://test_film_ayarlar_%d.cfg" % OS.get_process_id()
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


## The hammer and the chisel fly to the belt at the start of every game and the
## camera draws back behind the shoulder (no hands of its own there); until then
## the room is not yet as it will be.
func _settled(g: GameRoot) -> void:
	var until := Time.get_ticks_msec() + 4000
	var hammer := g.room.find_child("Hammer", true, false) as Node3D
	while (hammer.visible or g.room.hands.visible) and Time.get_ticks_msec() < until:
		await _tree().process_frame


## Everything the film touches: what is drawn, how strong the lamps and the
## glowing things are, where the sky, the sun and the hull are.
func _look_of(r: WorkshopRoom) -> Dictionary:
	var out := {}
	var space := r.hangar.space
	for n: Node in r.get_children() + r.hangar.get_children() + space.get_children() + space.moon.get_children():
		if n is Node3D and n != r.camera and not n is OpeningFilm and not n.is_queued_for_deletion() and n.name != "Stream":
			out["seen " + str(n.get_path())] = (n as Node3D).visible
	for l: Light3D in r.find_children("*", "Light3D", true, false):
		if not r.outside.is_ancestor_of(l) and not l.is_queued_for_deletion() and not l.get_parent() is OpeningFilm:
			var flame := l.name == "Burner"                  # flickers by itself
			out["lamp %s %d" % [l.get_parent().get_path(), l.get_index()]] = [0.0 if flame else snappedf(l.light_energy, 0.001), l.visible, l.shadow_enabled]
	for mi: MeshInstance3D in r.hangar.find_children("*", "MeshInstance3D", true, false) + r.props.find_children("*", "MeshInstance3D", true, false):
		for i in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled and m.resource_path != "":
				out["glow " + m.resource_path] = snappedf(m.emission_energy_multiplier, 0.001)
	out["hands"] = [r.hands.visible, r.player.hud.visible]
	out["air"] = [r.camera.environment, snappedf(r.light.environment.background_energy_multiplier, 0.001)]
	out["sun"] = r.light.sun.basis.x.snappedf(0.001)
	out["sky"] = [space.transform.is_equal_approx(Transform3D.IDENTITY), space.zuva.scale.snappedf(0.001)]
	return out


func _same(a: Dictionary, b: Dictionary, when: String) -> bool:
	var ok := true
	for k: String in a:
		if not b.has(k) or a[k] != b[k]:
			ok = _check(false, "%s: %s was %s, is %s" % [when, k, a[k], b.get(k)])
	return ok


## The room is the game's again.
func _is_over(g: GameRoot, before: Dictionary, when: String) -> bool:
	var r := g.room
	var ok := _check(g.film == null and not g.in_menu, when + ": the film is still there")
	ok = _check(not r.player.busy and r.player.is_processing() and r.player.mouse_captured and r.player.mode == WorkshopPlayer.WALK, when + ": the player cannot walk") and ok
	ok = _check(g.hud.visible, when + ": the slips are missing") and ok
	var hull := r.outside.hull
	ok = _check(not r.outside.open and not hull.visible and hull.transform.is_equal_approx(Transform3D.IDENTITY), when + ": the ship is somewhere else") and ok
	ok = _check(hull.legs.visible and hull.tape.visible and not hull.panes.visible, when + ": the ship has no legs, no boards or dark windows") and ok
	return _same(before, _look_of(r), when) and ok


func test_the_film_runs_to_its_end_and_says_everything() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(3))
	await _settled(g)
	var before := _look_of(g.room)
	g.start(GameRoot.fresh(3), true)
	g.film.set_process(false)
	var ok := _check(g.film != null and g.room.player.busy and not g.hud.visible, "no film at the start of a new game")
	var energy := g.state.energy
	var said := {}
	var order := []
	var struck := [0]
	g.film.struck.connect(func() -> void: struck[0] += 1)
	var steps := 0
	while g.film != null and steps < 3000:
		var f := g.film
		if order.is_empty() or order[-1] != OpeningFilm.SCENES[f.scene][0]:
			order.append(OpeningFilm.SCENES[f.scene][0])
		if f.frame.words() != "":
			said[f.frame.words()] = true
		f.step(STEP)
		steps += 1
		if steps % 200 == 0:
			await _tree().process_frame                     # the game goes on round it; its clock must not
	ok = _check(absf(steps * STEP - OpeningFilm.length()) < 0.3, "it takes %.1f s instead of %.1f" % [steps * STEP, OpeningFilm.length()]) and ok
	ok = _check(order == OpeningFilm.SCENES.map(func(s: Array) -> String: return s[0]), "the scenes come as %s" % [order]) and ok
	for id: String in StoryData.FILM:
		for l: Array in StoryData.FILM[id]:
			ok = _check(said.has(l[2]), "never said: " + l[2]) and ok
	ok = _check(struck[0] == 1, "the stone struck %d times" % struck[0]) and ok
	ok = _check(is_equal_approx(g.state.energy, energy), "the station's clock ran") and ok
	await _settled(g)
	ok = _is_over(g, before, "at the end") and ok
	await _tree().process_frame
	ok = _check(g.room.find_children("OpeningFilm", "", true, false).is_empty() and g.room.hangar.space.get_node_or_null("Stream") == null and g.room.outside.hull.find_children("Flame*", "", true, false).is_empty(), "something of the film stays") and ok
	_end(g)
	return ok


func test_esc_ends_it_at_any_moment() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(3))
	await _settled(g)
	var before := _look_of(g.room)
	var ok := true
	for when: float in [0.0, 4.0, 14.0, 20.9, 24.6, 30.0, 34.5, 39.0, 46.5]:
		g.start(GameRoot.fresh(3), true)
		g.film.set_process(false)
		var t := 0.0
		while t < when:
			g.film.step(STEP)
			t += STEP
		var key := InputEventKey.new()
		key.keycode = KEY_W
		key.physical_keycode = KEY_W
		key.pressed = true
		g.film._unhandled_input(key)
		ok = _check(g.film != null, "any key ends it") and ok
		key = InputEventKey.new()
		key.keycode = KEY_ESCAPE
		key.physical_keycode = KEY_ESCAPE
		key.pressed = true
		g.film._unhandled_input(key)
		await _settled(g)
		ok = _is_over(g, before, "after %.1f s" % when) and ok
	_end(g)
	return ok


## The stones of the belt pass; none goes through the camera or the ship.
func test_no_stone_goes_through_the_camera() -> bool:
	var g := _game()
	await _tree().process_frame
	g.start(GameRoot.fresh(3), true)
	var f := g.film
	f.set_process(false)
	var ok := true
	var ship := ShipHull.HALL.grow(-0.6)
	var worst := INF
	while f.scene < 3:
		f.step(STEP)
		if f._place == "cabin":
			continue
		var eye := g.room.camera.position
		for r in f._rocks:
			var at := (r["node"] as Node3D).global_position
			var gap := at.distance_to(eye) - float(r["size"]) * 1.25
			worst = minf(worst, gap)
			if ship.has_point(at.move_toward(Vector3(0, 0.7, 1.4), float(r["size"]))):
				ok = _check(false, "a stone at %s is in the ship" % at)
	ok = _check(worst > 0.6, "a stone comes as near as %.2f m" % worst) and ok
	_end(g)
	return ok


## The fall is one smooth way onto the ground and ends where the ship stands.
func test_the_ship_falls_onto_the_ground_and_stays_there() -> bool:
	var ok := true
	var last := OpeningFilm.hull_at(0.0)
	var t := 0.0
	while t < OpeningFilm.SCENES[4][1]:
		t += 0.02
		var now := OpeningFilm.hull_at(t)
		var speed := now.origin.distance_to(last.origin) / 0.02
		ok = _check(speed < 150.0, "it jumps at %.2f s (%.0f m/s)" % [t, speed]) and ok
		var belly := now.origin.y - 3.95 - MoonGround.height(now.origin.x, now.origin.z)
		ok = _check(belly > -1.6, "it is %.1f m under the ground at %.2f s" % [-belly, t]) and ok
		last = now
	ok = _check(last.origin.distance_to(Vector3(0, -1.5, 0)) < 0.2 and last.basis.get_euler().length() < 0.08, "it comes to rest at %s" % last) and ok
	return ok


## Its sounds are there, and what they belong to lasts at least as long.
func test_its_sounds_are_there() -> bool:
	var ok := true
	for n: String in ["engines", "hit", "dying", "lights_out", "alarm", "fall", "crash", "coming_to", "lamp_on", "rise"]:
		ok = _check(ResourceLoader.exists(OpeningFilm.SOUND % n), "no sound " + n) and ok
	var fall := (load(OpeningFilm.SOUND % "fall") as AudioStream).get_length()
	ok = _check(absf(fall - OpeningFilm.LAND) < 0.8, "the fall sounds for %.1f s, it takes %.1f" % [fall, OpeningFilm.LAND]) and ok
	return ok
