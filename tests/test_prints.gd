extends RefCounted
## What is printed on the models (tools/blender) says what the game does: the
## prices on the trade terminal, the names on the belt table, the shell guide,
## the stone poster, the filter's roster and the plates over the doors. Change
## one, print it again.


func test_terminal_prices_are_the_real_ones() -> bool:
	var ok := true
	var seen := 0
	for m in _find("build_hangar_props", "\\(\"[^\"]+\", \"([^\"]+)\", (\\d+)\\)"):
		var id := _stone(m.get_string(1))
		if id == &"":
			continue
		seen += 1
		if int(m.get_string(2)) != int(Economy.PRICE[id]):
			printerr("terminal says %s for %s, the game pays %d" % [m.get_string(2), id, Economy.PRICE[id]])
			ok = false
	return ok and seen == 6


func test_belt_table_is_the_belt_map() -> bool:
	var ok := true
	var printed := {}
	for m in _find("build_rooms", "\"([^\"]+)\": \\((\\d+), \"#"):
		printed[m.get_string(1).replace("\\n", " ")] = float(m.get_string(2))
	for id: String in GameState.ZONES:
		var name: String = GameState.ZONES[id]["name"]
		if printed.get(name, -1.0) != DriftScreen.TURN[id]:
			printerr("belt table: %s is printed at %s, the map draws it at %s" % [name, printed.get(name, "no place"), DriftScreen.TURN[id]])
			ok = false
	return ok and printed.size() == GameState.ZONES.size()


func test_shell_guide_names() -> bool:
	var ok := true
	for m in _find("build_workbench", "\\(\"shell_(\\w+)\", \"([^\"]+)\""):
		if _upper(GeodeBench.SHELL_NAMES[m.get_string(1)]) != m.get_string(2):
			printerr("shell guide: %s is called %s in the game" % [m.get_string(2), GeodeBench.SHELL_NAMES[m.get_string(1)]])
			ok = false
	return ok


## Every stone is on the poster, with a dot for each shell it is found in.
func test_poster_shows_every_stone() -> bool:
	var shells := {"g": "standart_gri", "k": "kumtasi_kehribar", "a": "arduvaz_mavi", "d": "demir_murdum", "b": "buz_kabuk"}
	var printed := {}
	for m in _find("build_hangar_props", "\\(\"[^\"]+\", \"([A-ZÇĞİÖŞÜ ]+)\", \"([gkadb]+)\"\\)"):
		printed[m.get_string(1)] = m.get_string(2)
	var ok := printed.size() == Economy.PRICE.size()
	for id: StringName in Economy.PRICE:
		var name := _upper(Minerals.info(id)["tr"])
		var homes := ""
		for code: String in shells:
			if (GeodeBench.SHELLS[shells[code]]["pool"] as Dictionary).has(id):
				homes += code
		if printed.get(name, "") != homes:
			printerr("the stone poster says %s: %s, the game says %s" % [name, printed.get(name, "nothing"), homes])
			ok = false
	return ok


func test_door_plates() -> bool:
	var ok := true
	for m in _find("build_rooms", "\"(\\w+)\": \"([A-ZÇĞİÖŞÜ ]+)\""):
		if RoomData.ROOMS.has(m.get_string(1)) and _upper(RoomData.ROOMS[m.get_string(1)]["name"]) != m.get_string(2):
			printerr("door plate: %s, the room is %s" % [m.get_string(2), RoomData.ROOMS[m.get_string(1)]["name"]])
			ok = false
	return ok


## One person lives on the ship: nothing printed there names a crew.
func test_no_print_names_a_crew() -> bool:
	var ok := true
	for script in ["build_machines", "build_hangar_props", "build_rooms", "build_hangar", "build_workbench"]:
		var text := _source(script).to_lower()
		for word in ["defne", "mira", "leyla", "kaan", "teo", "emir", "baran", "nöbeti", "vardiya"]:
			for m in RegEx.create_from_string("(?<![\\wçğıöşü])%s(?![\\wçğıöşü])" % word).search_all(text):
				printerr("%s still says %s" % [script, word])
				ok = false
	return ok


func _source(script: String) -> String:
	return FileAccess.get_file_as_string("res://tools/blender/%s.py" % script)


func _find(script: String, pattern: String) -> Array[RegExMatch]:
	var found := RegEx.create_from_string(pattern).search_all(_source(script))
	if found.is_empty():
		printerr("nothing like %s in %s.py" % [pattern, script])
	return found


func _stone(name: String) -> StringName:
	for id: StringName in Economy.PRICE:
		if String(Minerals.info(id)["tr"]).nocasecmp_to(name) == 0:
			return id
	return &""


## Turkish capitals: i becomes İ.
func _upper(s: String) -> String:
	return s.replace("i", "İ").to_upper()
