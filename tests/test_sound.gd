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
	for n in ["hum", "laser", "drone"]:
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
	s.set_process(false)
	room.player.set_physics_process(false)
	var count := 0
	var last := s._last_step
	room.player.position = Vector3(0, 0, 4.0)
	s.step(0.02)
	for i in 160:
		room.player.position.x = -3.0 + 0.04 * i
		s.step(0.02)
		if s._last_step != last:
			count += 1
			last = s._last_step
	var ok := _check(count >= 3 and count <= 5, "%d steps on 6.4 metres" % count)
	var still := s._last_step
	for i in 60:
		s.step(0.02)
	ok = _check(s._last_step == still, "steps while standing still") and ok
	room.queue_free()
	return ok
