extends RefCounted
## Music and sounds: every name the code plays has its recording, the music
## changes with what is going on, and steps are heard while walking.


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir + "/" + d))
	return out


func test_every_sound_named_in_the_code_exists() -> bool:
	var ok := true
	var rx := RegEx.create_from_string("UiSounds\\.play\\(\"([a-z_]+)\"")
	var seen := {}
	for p in _scripts("res://scripts"):
		for m in rx.search_all(FileAccess.get_file_as_string(p)):
			seen[m.get_string(1)] = p
	ok = _check(seen.size() >= 14, "found only %d sound names" % seen.size())
	for n: String in seen:
		ok = _check(ResourceLoader.exists(UiSounds.DIR + n + ".ogg"), "%s plays %s, which does not exist" % [seen[n], n]) and ok
	for i in RoomSound.CREAKS:
		ok = _check(ResourceLoader.exists(RoomSound.DIR % ("creak_%d" % (i + 1))), "creak %d is missing" % (i + 1)) and ok
	for i in RoomSound.STEPS:
		ok = _check(ResourceLoader.exists(RoomSound.DIR % ("step_%d" % (i + 1))), "step %d is missing" % (i + 1)) and ok
	for n in ["hum", "laser", "drone", "jets"]:
		ok = _check(ResourceLoader.exists(RoomSound.DIR % n), "%s is missing" % n) and ok
	for who in Visitor.LOOKS:
		for v in Visitor.VOWELS:
			ok = _check(ResourceLoader.exists(Visitor.VOICE % [who, v]), "%s cannot say %s" % [who, v]) and ok
	for n in ["strike_sweet", "strike_dull", "probe", "split", "wood", "tap"]:
		ok = _check(GeodeSfx.take(n, func() -> AudioStream: return null) != null, "no take of %s" % n) and ok
	for n in ["ani", "bulgu", "teslim"]:
		ok = _check(ResourceLoader.exists(MusicBox.DIR % ("an_" + n)), "the figure %s is missing" % n) and ok
	return ok


func test_no_take_twice_in_a_row() -> bool:
	var last: AudioStream = null
	for i in 40:
		var s := GeodeSfx.take("strike_sweet", func() -> AudioStream: return null)
		if not _check(s != last, "the same blow twice in a row"):
			return false
		last = s
	return true


func test_the_music_follows_the_moment() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var m := MusicBox.new()
	tree.root.add_child(m)
	m.set_process(false)
	var ok := true
	for mood: String in MusicBox.MOODS:
		for n: String in MusicBox.MOODS[mood]["pieces"]:
			ok = _check(ResourceLoader.exists(MusicBox.DIR % n), "%s wants %s" % [mood, n]) and ok
	m.set_mood("menu")
	for i in 40:
		m.step(0.05)
	ok = _check(m.playing == "eklips", "the cover is silent") and ok
	m.set_mood("walk")
	ok = _check(m.playing == "eklips", "a piece that still fits was cut off") and ok
	m.set_mood("visit")
	ok = _check(m.playing == "", "the old piece goes on during a visit") and ok
	for i in 60:
		m.step(0.05)
	ok = _check(m.playing == "taslarin_dili", "a visit has the wrong music: %s" % m.playing) and ok
	m.set_mood("gate")
	for i in 30:
		m.step(0.05)
	ok = _check(m.playing == "kapi", "the last evening has the wrong music") and ok
	# never the same piece twice while there is a choice
	m.set_mood("walk")
	for i in 20:
		var before := m._last
		var n := m.next_piece()
		ok = _check(n != before, "the same piece again") and ok
		m._last = n
	m.free()
	return ok


func test_steps_are_heard_while_walking() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var room := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	tree.root.add_child(room)
	var s := room.sound
	var p := room.player
	p.set_physics_process(false)
	p.set_process(false)
	p.set_third(true, true)
	var heard := [0]
	var last := [s._last_step]
	var listen := func() -> void:
		if s._last_step != last[0]:
			heard[0] += 1
			last[0] = s._last_step
	p.position = Vector3(-3.0, 0, 4.0)
	p.move_body(0.02)
	p.velocity = Vector3(1.9, 0, 0)
	for i in 168:                                        # 6.4 metres
		p.position.x += 1.9 * 0.02
		p.move_body(0.02)
		listen.call()
	var ok := _check(heard[0] >= 7 and heard[0] <= 12, "%d steps on 6.4 metres" % heard[0])
	p.velocity = Vector3.ZERO
	for i in 60:                                         # the feet come together
		p.move_body(0.02)
		listen.call()
	var still: int = heard[0]
	for i in 200:
		p.move_body(0.02)
		listen.call()
	ok = _check(heard[0] == still, "steps while standing still") and ok
	room.queue_free()
	return ok
