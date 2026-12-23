extends RefCounted
## What the settings page writes down.

var DIR := "user://test_ayarlar_%d/" % OS.get_process_id()       # several test processes run at once


func test_a_way_of_drawing_that_fails_is_not_tried_twice() -> bool:
	DirAccess.make_dir_recursive_absolute(DIR)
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
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	DirAccess.remove_absolute(DIR)
	return ok
