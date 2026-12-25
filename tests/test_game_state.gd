extends RefCounted
## The rules of the game without any scene: stones, money, tools, research,
## rooms, orders, upkeep, visitors and saving.


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _rich(money := 100000) -> GameState:
	var s := GameState.new(7)
	s.money = money
	s.flags["big_tray"] = true
	return s


func _fill(s: GameState, mineral: StringName, n: int, quality := "temiz", grams := 100) -> void:
	for i in n:
		s.stones.append({"id": s._next_id, "mineral": String(mineral), "quality": quality, "grams": grams, "polished": false, "clean": 1.0, "place": "stack"})
		s._next_id += 1


func test_a_new_game_starts_small_but_can_go_on() -> bool:
	var s := GameState.new(1)
	return s.money == GameState.START_MONEY and s.tools == ["hammer"] and s.stones.is_empty() and s.bin.is_empty() \
		and s.research.is_empty() and s.rooms.is_empty() and s.chapter() == 1 and s.energy == 1.0


func test_the_tray_holds_only_so_many() -> bool:
	var s := GameState.new(1)
	var n := 0
	while not s.add_stone(&"quartz").is_empty():
		n += 1
		if n > 100:
			return false
	var plain := n == GameState.TRAY_SIZE and s.tray_free() == 0
	s.flags["big_tray"] = true
	return plain and s.tray_size() == GameState.TRAY_SIZE + GameState.TRAY_BIG


func test_better_stones_cost_more() -> bool:
	var base := {"mineral": "lapis", "quality": "temiz", "grams": 100, "polished": false}
	var flawless := base.duplicate()
	flawless["quality"] = "kusursuz"
	var cracked := base.duplicate()
	cracked["quality"] = "catlak"
	var shiny := base.duplicate()
	shiny["polished"] = true
	var heavy := base.duplicate()
	heavy["grams"] = 170
	var v := Economy.value(base)
	return Economy.value(flawless) > v and Economy.value(cracked) < v and Economy.value(shiny) > v and Economy.value(heavy) > v \
		and Economy.value(base, 0.6) < v and Economy.PRICE.size() == Minerals.DATA.size()


func test_selling_the_same_stone_lowers_its_price_and_time_brings_it_back() -> bool:
	var s := GameState.new(1)
	_fill(s, &"turquoise", 6)
	var ids := s.stones.map(func(x: Dictionary) -> int: return x["id"])
	var first := s.price_of(s.stone(ids[0]))
	var quoted := s.quote(ids.slice(0, 3))
	var got := s.sell(ids.slice(0, 3))
	var after := s.price_of(s.stone(ids[3]))
	var ok := quoted == got and got < first * 3 and after < first and s.count(&"turquoise") == 3 and s.money == GameState.START_MONEY + got
	for i in 60:
		s.tick(10.0)
	return ok and s.price_of(s.stone(ids[3])) == first and s.stats["sold"] == 3 and s.sell([999]) == 0


func test_a_tool_needs_its_research_card_first() -> bool:
	var s := _rich()
	var early := s.sells_tool("mallet") or s.buy_tool("mallet")
	s.do_research("soft_blow")
	var before := s.money
	return not early and s.sells_tool("mallet") and s.buy_tool("mallet") and s.has_tool("mallet") \
		and before - s.money == ToolData.info("mallet")["price"] and not s.buy_tool("mallet") and not s.sells_tool("fork")


func test_research_takes_money_and_sample_stones() -> bool:
	var s := _rich(int(ResearchData.info("soft_blow")["cost"]))
	var poor := s.research_block("soft_blow") == "" and s.do_research("soft_blow") and s.money == 0
	var no_money := s.research_block("splitting") != ""
	s.money = int(ResearchData.info("splitting")["cost"])
	var no_stone := s.research_block("splitting").begins_with("Örnek")
	var need: Dictionary = ResearchData.info("splitting")["stones"]
	for m: StringName in need:
		_fill(s, m, 1, "kusursuz")
		_fill(s, m, int(need[m]), "catlak")
	var done := s.do_research("splitting")
	# the poorest stones go, the good one stays
	return poor and no_money and no_stone and done and s.money == 0 \
		and need.keys().all(func(m: StringName) -> bool: return s.count(m) == 1 and s.cheapest(m)["quality"] == "kusursuz")


func test_every_research_card_can_be_reached_and_gives_something_real() -> bool:
	var s := _rich()
	for m in Economy.PRICE:
		_fill(s, m, 40)
	var ok := ResearchData.NODES.size() == 24
	var left := ResearchData.ids()
	var places := {}
	for round_i in 24:
		for id in left.duplicate():
			if s.do_research(id):
				left.erase(id)
	for id in ResearchData.ids():
		var d := ResearchData.info(id)
		var g: Dictionary = d["gives"]
		var part := DroneData.PARTS.values().any(func(p: Dictionary) -> bool: return p["card"] == id)
		ok = ok and (g.has("flag") or ToolData.has(g.get("tool", "?")) or RoomData.ROOMS.has(g.get("room", "?")) or part)
		ok = ok and ResearchData.BRANCHES.has(d["branch"]) and String(d["text"]).length() < 130
		var key := [d["branch"], d["at"]]
		ok = ok and not places.has(key)
		places[key] = id
		for n in d["needs"]:
			ok = ok and ResearchData.info(n)["at"].x < d["at"].x
	return ok and left.is_empty() and s.has_flag("gate")


func test_every_tool_can_be_had() -> bool:
	# a tool is sold after a card, or somebody gives it (the fork), or it is there from the start
	var there := ["hammer", "fork", "scraper", "tongs", "toothbrush", "spray"]
	var from_cards := ResearchData.ids().map(func(id: String) -> String: return (ResearchData.info(id)["gives"] as Dictionary).get("tool", ""))
	for id in ToolData.TOOLS:
		var t := ToolData.info(id)
		if t["price"] == 0:
			if not id in there:
				return false
		elif not id in from_cards and not ResearchData.ids().has(t.get("card", "")):
			return false
	return ToolData.fits("hammer", "arduvaz_mavi") and ToolData.fits("wedge", "arduvaz_mavi") and not ToolData.fits("wedge", "standart_gri")


func test_rooms_dock_only_where_they_touch() -> bool:
	var s := _rich()
	var ok := s.can_place(Vector2i(-1, 0)) and s.can_place(Vector2i(2, 1)) and not s.can_place(Vector2i(-2, 0)) and not s.can_place(Vector2i(0, 0)) \
		and not s.can_place(Vector2i(9, 0))
	ok = ok and not s.build_room("sera", Vector2i(-1, 0))          # needs research
	ok = ok and s.build_room("depo", Vector2i(-1, 0)) and s.has_room("depo") and not s.build_room("depo", Vector2i(2, 0))
	ok = ok and not s.build_room("yatak", Vector2i(-1, 0)) and s.build_room("yatak", Vector2i(-2, 0))
	return ok and s.rooms.size() == 2 and s.rooms[Vector2i(-2, 0)] == "yatak"


func test_the_storage_room_takes_the_tray() -> bool:
	var s := _rich()
	for i in 5:
		s.add_stone(&"quartz")
	var early := s.store_tray("shelf")
	s.build_room("depo", Vector2i(-1, 0))
	return early == 0 and s.store_tray("shelf") == 5 and s.in_place("shelf").size() == 5 and s.tray_free() == s.tray_size()


func test_orders_can_be_filled_and_a_late_one_only_loses_the_bonus() -> bool:
	var ok := true
	for i in 40:
		var s := _rich()
		s.rng.seed = 100 + i
		s.stats["visits"] = 1
		s.stats["cracked"] = 30
		if i % 2:
			s.tools.append_array(["polisher", "scale"])
		var o := OrderBook.make(s, s.rng)
		s.add_order(o)
		for w in o["wants"]:
			_fill(s, StringName(w["mineral"]), int(w["count"]), "kusursuz", 180)
			for st in s.stones:
				st["polished"] = true
		ok = ok and s.stones_for(o).size() == o["wants"].reduce(func(a: int, w: Dictionary) -> int: return a + int(w["count"]), 0)
		var late := i % 3 == 0
		if late:
			s.play_time = float(o["bonus_until"]) + 1.0
		var before := s.money
		ok = ok and s.deliver(o["id"]) and s.money - before == int(o["pay"]) + (0 if late else int(o["bonus"])) and s.stones.is_empty()
		# an order always pays better than the terminal
		var plain := 0
		for w in o["wants"]:
			plain += Economy.PRICE[StringName(w["mineral"])] * int(w["count"])
		ok = ok and int(o["pay"]) > plain and OrderBook.summary(o) != ""
	return ok


func test_an_order_does_not_take_stones_that_miss_its_wishes() -> bool:
	var s := _rich()
	var o := {"id": 0, "who": "zab", "wants": [{"mineral": "ruby", "count": 2, "quality": "temiz", "polished": false, "grams": 110}], "pay": 200, "bonus": 20, "bonus_until": 50.0, "note": ""}
	s.add_order(o)
	_fill(s, &"ruby", 1, "temiz", 150)
	_fill(s, &"ruby", 1, "catlak", 150)
	_fill(s, &"ruby", 1, "temiz", 80)
	var no := s.stones_for(o).is_empty() and not s.deliver(o["id"])
	_fill(s, &"ruby", 1, "kusursuz", 120)
	return no and s.deliver(o["id"]) and s.stones.size() == 2


func test_the_station_gets_dim_but_never_stops() -> bool:
	var s := GameState.new(3)
	var low: Array[String] = []
	s.upkeep_changed.connect(func(kind: String, is_low: bool) -> void:
		if is_low:
			low.append(kind))
	for i in 6000:
		s.tick(1.0)
	var ok := s.energy == 0.0 and s.air == 0.0 and low.size() == 2 and s.machine_speed() > 0.0
	ok = ok and not s.charge("quartz") and s.clean_air() and s.air == 1.0
	s.add_stone(&"quartz")
	ok = ok and s.charge("quartz") and is_equal_approx(s.energy, GameState.QUARTZ_CHARGE) and s.stones.is_empty()
	s.add_powder(1)
	return ok and s.charge("powder") and s.powder == 0 and not s.charge("powder")


func test_filling_up_always_takes_at_least_one() -> bool:
	var s := GameState.new(4)
	_fill(s, &"quartz", 6)
	s.energy = 0.93
	var ok := s.charge_up("quartz") == 1 and is_equal_approx(s.energy, 1.0) and s.count(&"quartz") == 5
	ok = ok and s.charge_up("quartz") == 0 and s.count(&"quartz") == 5          # full is full
	s.energy = 0.1
	return ok and s.charge_up("quartz") == 4 and s.energy > 0.9 and s.count(&"quartz") == 1


## Rocks that wait for a tool must never close the way: they come to the bench
## last, they are rarer, and they can go back to the belt.
func test_a_bin_full_of_ice_is_not_the_end() -> bool:
	var s := GameState.new(4)
	var rock := func(shell: String, memory := "") -> Dictionary: return {"shell": shell, "dusty": false, "grams": 100, "memory": memory}
	s.stats["cracked"] = 40
	var early: float = s.shell_share("akinti")["buz_kabuk"]
	for i in 4:
		s.add_geode(rock.call("buz_kabuk"))
	s.add_geode(rock.call("standart_gri"))
	var ok: bool = not s.is_blocked() and s.take_geode()["shell"] == "standart_gri"          # the one that can be opened comes first
	s.geode_done(s.on_bench[0])
	s.add_geode(rock.call("buz_kabuk"))
	ok = ok and s.is_blocked() and not s.add_geode(rock.call("standart_gri"))
	ok = ok and s.free_geode(2) and s.bin.size() == 4 and not s.is_blocked() and s.add_geode(rock.call("standart_gri"))
	ok = ok and not s.free_geode(9) and not s.free_geode(-1)
	# a humming stone stays, and it lies on top
	s.add_memory_geode("su_canlari")
	ok = ok and not s.free_geode(0) and not s.can_open(s.bin[0]) and s.take_geode()["memory"] == "su_canlari"
	s.tools.append("heat_gun")
	s.tools.append("fork")
	ok = ok and s.can_open(rock.call("buz_kabuk")) and s.can_open(rock.call("ani_tasi", "teras")) and not s.is_blocked()
	return ok and float(s.shell_share("akinti")["buz_kabuk"]) > early * 2.0


func test_stones_somebody_waits_for_are_set_apart() -> bool:
	var s := GameState.new(4)
	s.research.assign(["soft_blow", "brushing", "word_book"])
	_fill(s, &"rose_quartz", 4)
	_fill(s, &"quartz", 2)
	_fill(s, &"lapis", 1)
	_fill(s, &"citrine", 2, "temiz", 60)
	_fill(s, &"citrine", 1, "temiz", 160)
	s.orders.append({"id": 1, "who": "zib", "wants": [{"mineral": "citrine", "count": 1, "grams": 120, "polished": false, "quality": ""}], "pay": 10, "bonus": 1, "bonus_until": 0.0, "note": ""})
	var used := s.spoken_for()
	var kinds := {}
	for id: int in used:
		var k := "%s %s" % [s.stone(id)["mineral"], used[id]]
		kinds[k] = int(kinds.get(k, 0)) + 1
	# weighing wants two rose quartz, warming a citrine; nobody asks for quartz or lapis yet
	var ok := kinds == {"citrine order": 1, "citrine card": 1, "rose_quartz card": 2}
	if not ok:
		push_error("set apart: %s" % [kinds])
	var heavy := s.stones.filter(func(x: Dictionary) -> bool: return x["mineral"] == "citrine" and int(x["grams"]) == 160)
	return ok and used.get(heavy[0]["id"], "") == "order"


## One person, chosen by the look alone: head, suit and a typed name are kept,
## and a save from the days of the eight people still opens.
func test_the_look_and_the_name_are_kept_and_old_saves_still_open() -> bool:
	var s := GameRoot.fresh(1, {"who": "kemal", "suit": "bordo"}, "  Ayşe Nur  ")
	var t := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var ok := t.look == {"who": "kemal", "suit": "bordo"} and t.player_name == "Ayşe Nur" and t.called() == "Ayşe Nur" and GameState.new(1).called() == "Usta"
	var d := s.to_dict()
	d.erase("look")
	d.erase("player_name")
	for old: String in CharacterData.OLD:
		d["character"] = old
		var o := GameState.from_dict(d)
		ok = ok and o.look["who"] == CharacterData.OLD[old] and o.look["suit"] == CharacterData.FIRST[o.look["who"]] and o.player_name == ""
	for who: String in CharacterData.LOOKS:
		ok = ok and CharacterData.SUITS.has(CharacterData.FIRST[who]) and ResourceLoader.exists(PlayerBody.HEAD % who) and CharacterScreen.face(who) != null
	return ok and CharacterData.look("nobody", "none") == {"who": "deniz", "suit": "lacivert"} and CharacterData.clean_name("Göktuğ {ad}\n\"<b>12345") == "Göktuğ ad"


## `n` drones that fly on their own.
static func _alone(s: GameState, n: int) -> void:
	s.drones.clear()
	for i in n:
		var d := DroneData.fresh()
		d["parts"].append("pilot")
		s.drones.append(d)
		s.set_auto(i, true)


func test_drones_fill_the_bin_and_the_laser_cracks() -> bool:
	var s := _rich()
	s.tick(GameState.DRONE_TRIP * 3.0)
	var none := s.bin.is_empty()                         # by itself the player's drone stays home
	_alone(s, 1)
	s.tick(GameState.DRONE_TRIP + 1.0)
	var one := none and s.bin.size() == 1
	for i in 30:
		s.energy = 1.0
		s.tick(GameState.DRONE_TRIP)
	var full := s.bin.size() == s.bin_size() - GameState.OWN_PLACES and s.bin_room() == GameState.OWN_PLACES     # the rest is for the player's own flights
	s.give_tool("laser")
	var seen := s.stones.size()
	for i in 5:
		s.energy = 1.0
		s.tick(GameState.LASER_TIME + 1.0)
	var cracked := s.stones.size() > seen and s.stones.all(func(x: Dictionary) -> bool: return x["quality"] != "kusursuz")
	while s.tray_free() > 1:
		s.add_stone(&"quartz")
	s.on_bench.append(s.roll_geode())                    # the last place in the tray is for the stone on the mat
	s.energy = 1.0
	s.tick(GameState.LASER_TIME * 2.0)
	var kept := s.tray_free() == 1 and not s.laser_works()
	s.on_bench.clear()
	var hums := s.bin.duplicate()
	s.bin.assign([{"shell": "ani_tasi", "dusty": false, "grams": 100, "memory": "su_canlari"}])
	var left := not s.laser_works()                      # the humming stone is the player's
	s.bin.assign(hums)
	s.energy = 1.0
	s.tick(GameState.LASER_TIME * 2.0)
	return one and full and cracked and kept and left and s.tray_free() == 0


## Two drones and the player's own flight never bring the same humming stone.
func test_one_humming_stone_at_a_time() -> bool:
	var s := GameState.new(5)
	s.tools.append("fork")
	s.rooms[Vector2i(-1, 0)] = "lab"
	while s.drones.size() < 3:
		s.drones.append(DroneData.fresh())
	for i in [1, 2]:
		s.drones[i]["parts"] = ["pilot", "near_eye", "big_cage", "strong_jets"]
		s.set_auto(i, true)
	var hums := func(g: Dictionary) -> bool: return g["memory"] != ""
	var ok := true
	var came: Array[String] = []
	for n in 9000:
		s.energy = 1.0
		s.air = 1.0
		for i in [1, 2]:
			s.drones[i]["fault"] = ""
		s.tick(3.0)
		var on_way := s.bin.filter(hums).size() + s.drones.filter(func(d: Dictionary) -> bool: return d.has("brings") and hums.call(d["brings"])).size()
		if not _check(on_way <= 1, "%d humming stones at once" % on_way):
			return false
		for g: Dictionary in s.bin.filter(hums):
			ok = _check(not g["memory"] in came, "%s came twice" % g["memory"]) and ok
			came.append(g["memory"])
			s.memories[g["memory"]] = "open"
			s.memory_due = 0
		s.bin.clear()
	ok = _check(came.size() == MemoryData.ORDER.size(), "only %d of %d came" % [came.size(), MemoryData.ORDER.size()]) and ok
	# the player flies with one before the drone, and a twin that comes aboard all the same
	s.memories.erase(MemoryData.ORDER[-1])
	s.hum_out = true
	ok = _check(StoryData.next_memory(s) == "", "a second one is promised while one is out there") and ok
	s.hum_out = false
	ok = _check(StoryData.next_memory(s) == MemoryData.ORDER[-1], "the last one is not promised") and ok
	var twin := {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": MemoryData.ORDER[0]}
	s.caught(twin.duplicate())
	s.add_memory_geode(MemoryData.ORDER[0])
	ok = _check(s.bin.size() == 1 and not s.has_memory_geode(), "a known stone hums in the bin") and ok
	s.bin.append(twin.duplicate())
	ok = _check(not GameState.from_dict(s.to_dict()).has_memory_geode(), "an old save keeps the twin") and ok
	return ok


## The second drone lays the tray out on the shelf, but never under somebody's
## hands, and the last few stones stay in the tray.
func test_the_second_drone_tidies_the_tray() -> bool:
	var s := GameState.new(6)
	s.rooms = {Vector2i(-1, 0): "dron", Vector2i(-1, 1): "depo"}
	_alone(s, 1)
	s.flags["big_tray"] = true
	while not s.add_stone(&"quartz").is_empty():
		pass
	var full := s.in_place("tray").size()
	var told: Array[String] = []
	s.notice.connect(func(t: String) -> void: told.append(t))
	for i in 60:
		s.tick(1.0)
	var ok := s.in_place("tray").size() == full          # one drone only looks for rocks
	_alone(s, 2)
	s.at_bench = true
	for i in 60:
		s.tick(1.0)
	ok = ok and s.in_place("tray").size() == full
	s.at_bench = false
	for i in 400:
		s.tick(1.0)
	ok = ok and s.in_place("tray").size() == GameState.CARRY_LEAVES and s.in_place("shelf").size() == full - GameState.CARRY_LEAVES
	ok = ok and told.filter(func(t: String) -> bool: return t.begins_with("Dronlardan biri")).size() == 1
	# a full shelf sends the rest to the cases
	for x in s.stones:
		x["place"] = "tray"
	_fill(s, &"citrine", GameState.SHELF_SIZE)
	for x in s.stones.slice(full):
		x["place"] = "shelf"
	for i in 30:
		s.tick(1.0)
	return ok and s.in_place("stack").size() == 2


func test_a_saved_game_comes_back_the_same() -> bool:
	var s := _rich(543)
	s.build_room("depo", Vector2i(-1, 1))
	s.stats["visits"] = 2
	s.stats["cracked"] = 20
	_fill(s, &"lapis", 3, "kusursuz", 133)
	s.add_order(OrderBook.make(s, s.rng))
	s.add_geode({"shell": "arduvaz_mavi", "dusty": true, "grams": 90, "memory": ""})
	s.add_memory_geode("su_canlari")
	var hurt := s.take_geode()                  # one lies on the bench: it must not be lost
	hurt["whole"] = 61.5
	hurt["mineral"] = "malachite"
	s.memories["teras"] = "open"
	s.trust["zub"] = 11
	s.energy = 0.42
	s.flags["words_1"] = true
	s.play_time = 1234.5
	var text := JSON.stringify(s.to_dict())
	var t := GameState.from_dict(JSON.parse_string(text))
	var a := JSON.stringify(s.to_dict())
	var b := JSON.stringify(t.to_dict())
	return a == b and t.bin.size() == 2 and t.bin[0]["whole"] == 61.5 and t.bin[0]["mineral"] == "malachite" and t.has_memory_geode() and t.rooms[Vector2i(-1, 1)] == "depo" and t.count(&"lapis") == 3 \
		and t.trust_level("zub") == 2 and t.stone(s.stones[0]["id"])["grams"] == 133 and t.rng.randi() == s.rng.randi()


## A new game writes to the automatic save: the one that was there steps aside.
func test_a_new_game_never_costs_the_old_one() -> bool:
	var keep := SaveStore.folder
	SaveStore.folder = "user://test_yer_%d" % OS.get_process_id()
	var game := func(money: int, hours: float) -> void:
		var s := _rich(money)
		s.play_time = hours * 3600.0
		SaveStore.write("auto", s)
	var on := func(slot: String) -> int: return int(SaveStore.summary(slot).get("money", 0))
	var ok := _check(SaveStore.make_room() == "", "it moved a game that is not there")
	game.call(11, 9.0)
	ok = _check(NewGameScreen.what_happens().contains("silinmez") and NewGameScreen.what_happens().contains("Önceki oyun"), "the question does not say that the game is kept") and ok
	ok = _check(SaveStore.make_room() == "onceki" and on.call("onceki") == 11 and not SaveStore.exists("auto"), "the first game did not step aside") and ok
	game.call(22, 0.05)
	ok = _check(NewGameScreen.what_happens().contains("üstüne yazılır"), "the question does not say that the game goes") and ok
	ok = _check(SaveStore.make_room() == "" and on.call("onceki") == 11 and not SaveStore.exists("1"), "a game of three minutes took a place") and ok
	game.call(33, 1.0)
	ok = _check(SaveStore.make_room() == "1" and on.call("1") == 33 and on.call("onceki") == 11, "the second game has no place") and ok
	for i in 2:
		game.call(44 + i, 1.0)
		SaveStore.make_room()
	ok = _check(on.call("2") == 44 and on.call("3") == 45, "the empty slots were not used") and ok
	game.call(55, 2.0)
	ok = _check(SaveStore.make_room() == "" and on.call("onceki") == 11, "a short game pushed the long one out") and ok
	game.call(66, 12.0)
	ok = _check(NewGameScreen.what_happens().contains("Orada duran eski oyun silinir"), "the question does not say that the older game goes") and ok
	ok = _check(SaveStore.make_room() == "onceki" and on.call("onceki") == 66, "the longer game was not kept") and ok
	ok = _check(on.call("1") == 33 and on.call("2") == 44 and on.call("3") == 45, "the player's own saves were touched") and ok
	for slot in SaveStore.SLOTS:
		SaveStore.erase(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.folder))
	SaveStore.folder = keep
	return ok


func test_save_files_are_written_listed_and_survive_rubbish() -> bool:
	var keep := SaveStore.folder
	SaveStore.folder = "user://test_kayit_%d" % OS.get_process_id()
	var s := _rich(77)
	var ok := SaveStore.latest() == "" and SaveStore.load_state("1") == null and SaveStore.summary("2").is_empty()
	ok = ok and SaveStore.write("1", s) and SaveStore.exists("1") and SaveStore.load_state("1").money == 77 and SaveStore.latest() == "1"
	ok = ok and SaveStore.summary("1")["look"]["who"] == "deniz" and SaveStore.summary("1")["name"] == ""
	var f := FileAccess.open(SaveStore.path("2"), FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	ok = ok and SaveStore.load_state("2") == null and SaveStore.latest() == "1"
	for slot in SaveStore.SLOTS:
		SaveStore.erase(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveStore.folder))
	SaveStore.folder = keep
	return ok


## The first order comes a few seconds after the first guest, and it is one the
## player can fill; after that the board is never empty for long.
func test_the_first_order_follows_the_first_guest() -> bool:
	var s := GameState.new(21)
	for i in 3:
		s.add_stone(&"amethyst")
	for i in 900:
		s.tick(1.0)
	var ok := _check(s.orders.is_empty(), "somebody orders before anybody has been here")
	s.visit_over({"kind": "story", "id": "kapida"})
	var waited := 0
	while s.orders.is_empty() and waited < 60:
		s.tick(1.0)
		waited += 1
	ok = _check(waited <= 10, "the first order comes after %d s" % waited) and ok
	ok = _check(not s.orders.is_empty() and not s.stones_for(s.orders[0]).is_empty(), "the first order cannot be filled: %s" % [s.orders]) and ok
	s.orders.clear()
	s.stats["orders"] = 1
	waited = 0
	while s.orders.is_empty() and waited < 900:
		s.tick(1.0)
		waited += 1
	ok = _check(waited <= GameState.ORDER_SOON + 1, "an empty board stays empty for %d s" % waited) and ok
	# an old save with a long wait in it is put right as well
	var old := s.to_dict()
	old["orders"] = []
	old["order_wait"] = 600.0
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(old)))
	waited = 0
	while again.orders.is_empty() and waited < 900:
		again.tick(1.0)
		waited += 1
	return _check(waited <= GameState.ORDER_SOON + 1, "an old save waits %d s for an order" % waited) and ok
