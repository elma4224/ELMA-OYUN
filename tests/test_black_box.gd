extends RefCounted
## The file that remembers the last steps of a game that closed by itself.

var DIR := "user://test_kara_kutu_%d/" % OS.get_process_id()       # several test processes run at once


func _clean() -> void:
	BlackBox.stop()
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	BlackBox.folder = DIR


func _done(ok: bool) -> bool:
	_clean()
	DirAccess.remove_absolute(DIR)
	BlackBox.folder = "user://"
	BlackBox.broke = false
	return ok


func test_a_game_that_vanishes_leaves_its_last_steps() -> bool:
	_clean()
	BlackBox.start()
	var ok := not BlackBox.broke
	BlackBox.note("tezgâhtan kalkıyor")
	BlackBox.detail("fare yakalandı")
	for i in 12:
		BlackBox.frame(0.016)
	BlackBox._file = null                         # the process is gone, nobody wrote the last line
	BlackBox.start()
	var r := FileAccess.get_file_as_string(DIR + BlackBox.REPORT)
	ok = ok and BlackBox.broke and r.contains("tezgâhtan kalkıyor") and r.contains("  fare yakalandı") and r.contains("kare 10 ") and r.contains("ekran kartı:")
	return _done(ok)


func test_the_usual_end_is_no_crash() -> bool:
	_clean()
	BlackBox.start()
	BlackBox.note("kapak")
	BlackBox.stop()
	BlackBox.note("sonrası yazılmaz")
	BlackBox.start()
	return _done(not BlackBox.broke and not FileAccess.file_exists(DIR + BlackBox.REPORT))


func test_a_long_game_does_not_fill_the_disk() -> bool:
	_clean()
	BlackBox.start()
	for i in BlackBox.MOST + 50:
		BlackBox.note("adım %d" % i)
	var lines := FileAccess.get_file_as_string(DIR + BlackBox.FILE).split("\n", false)
	return _done(lines.size() < BlackBox.KEEP + 100 and lines[0].begins_with("Jeot Kırıcı") and lines[-1].contains("adım %d" % (BlackBox.MOST + 49)))


func test_a_way_of_drawing_that_fails_is_not_tried_twice() -> bool:
	_clean()
	var keep := GameSettings.values.duplicate()
	var files := [GameSettings.file, GameSettings.screen_file]
	GameSettings.file = DIR + "ayarlar.cfg"
	GameSettings.screen_file = DIR + "ekran.cfg"
	var chosen := func() -> String:
		var c := ConfigFile.new()
		c.load(GameSettings.screen_file)
		return c.get_value("rendering", GameSettings.DRIVER_KEY, "")
	GameSettings.values["driver"] = "d3d12"
	GameSettings._save_screen("d3d12")
	GameSettings.try_driver()                     # the start: Vulkan is written until it has worked
	var ok: bool = chosen.call() == "vulkan" and GameSettings.values["driver"] == "d3d12"
	GameSettings.keep_driver()
	ok = ok and chosen.call() == "d3d12"
	GameSettings.try_driver()                     # this time the game never gets to the cover
	GameSettings.try_driver()                     # so the next start leaves it
	ok = ok and GameSettings.values["driver"] == "vulkan"
	GameSettings.values = keep
	GameSettings.file = files[0]
	GameSettings.screen_file = files[1]
	return _done(ok)
