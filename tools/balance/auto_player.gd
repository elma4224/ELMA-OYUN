extends RefCounted
## A made-up player who plays a whole game by the rules alone (GameState), each
## thing taking about as long as it takes a person. It shows how long the game
## lasts, what holds the player up and whether everything can be reached.
##   godot --headless --path . -s res://tools/balance/report.gd -- [seed]

## Seconds a person needs, the walk there included.
const TAKES := {
	"sit": 5.0, "fly_out": 12.0, "catch": 17.0, "catch_wide": 12.5, "fly_home": 13.0, "mend": 45.0, "build_drone": 110.0, "mount": 35.0, "load": 20.0,
	"place": 3.0, "blow": 3.4, "open": 1.5, "dig": 1.0, "wash": 25.0, "collect": 4.0, "tool": 2.0, "brush": 6.0, "heat": 7.0, "probe": 6.0, "drill": 5.0, "fork": 34.0,
	"sell": 24.0, "order": 16.0, "buy": 14.0, "research": 24.0, "build": 45.0, "charge": 14.0, "clean": 16.0, "polish": 7.0, "store": 14.0,
	"outside": 15.0, "visit": 95.0, "talk": 40.0, "read_memory": 40.0, "notes": 14.0, "look_round": 45.0, "drift": 25.0,
}
## Seconds of tapping until the weak place is found, and of brushing until the
## crystal comes loose. The mouse hand (bench_hand.gd) needs about half of it.
const FIND := {"standart_gri": 9.0, "kumtasi_kehribar": 4.0, "arduvaz_mavi": 4.0, "demir_murdum": 22.0, "buz_kabuk": 4.0}
const DIG := {"standart_gri": 20.0, "kumtasi_kehribar": 20.0, "arduvaz_mavi": 20.0, "demir_murdum": 22.0, "buz_kabuk": 20.0}
const CLOSE := 0.6                     # part of the brushing that goes on close to the crystal (its `grip`)
## Chance that a blow drives the crack on, with the right tool in hand, and how
## much a stone suffers from start to end (percent, for a beginner).
const AIM := {"standart_gri": 0.84, "kumtasi_kehribar": 0.80, "arduvaz_mavi": 0.72, "demir_murdum": 0.78, "buz_kabuk": 0.80}
const HURT := {"standart_gri": 11.0, "kumtasi_kehribar": 12.0, "arduvaz_mavi": 15.0, "demir_murdum": 15.0, "buz_kabuk": 13.0}
const RIGHT := {"kumtasi_kehribar": "mallet", "arduvaz_mavi": "wedge", "demir_murdum": "probe", "buz_kabuk": "heat_gun"}
const TICK := 1.0

var st: GameState
var rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []     # {at, what, money}
var spent := {}                        # what the time went into, seconds
var low_time := 0.0                    # seconds with little power
var idle := 0.0                        # seconds with nothing sensible to do
var opened := {}                       # shell -> how many
var moves: Array[String] = []          # where the station drifted
var dropped := 0                       # orders given up
var _seen := {}
var _flew := -999.0


func _init(seed_value := 1) -> void:
	st = GameState.new(seed_value)
	rng.seed = seed_value * 7919 + 13
	for i in 3:
		st.add_geode({"shell": "standart_gri", "dusty": false, "grams": 100, "memory": ""})
	st.story_changed.connect(func() -> void:
		for s: String in st.story_done:
			_mark("story " + s))
	st.research_done.connect(func(id: String) -> void: _mark("card  " + id))
	st.tool_added.connect(func(id: String) -> void: _mark("tool  " + id))
	st.room_added.connect(func(id: String, _c: Vector2i) -> void: _mark("room  " + id))
	st.memory_changed.connect(func(id: String, how: String) -> void: _mark("memory %s %s" % [id, how]))
	st.trust_changed.connect(func(who: String, lv: int, _up: bool) -> void: _mark("trust %s %s" % [who, GameState.TRUST_NAMES[lv]]))
	st.zone_changed.connect(func(id: String) -> void: moves.append(id))


func _mark(what: String) -> void:
	if not _seen.has(what):
		_seen[what] = st.play_time
		events.append({"at": st.play_time, "what": what, "money": st.money})


## Plays until an ending or `hours`. Returns whether the story ended.
func play(hours := 24.0) -> bool:
	while st.ending == "" and st.play_time < hours * 3600.0:
		_step()
	return st.ending != ""


func _pass(what: String, seconds := -1.0) -> void:
	var t: float = TAKES[what] if seconds < 0.0 else seconds
	spent[what] = float(spent.get(what, 0.0)) + t
	while t > 0.0:
		var d := minf(TICK, t)
		st.tick(d)
		if st.energy < GameState.LOW:
			low_time += d
		t -= d


# --- one thing after another -----------------------------------------------------------

func _step() -> void:
	var before := st.story_done.size()
	if _visitor() or _upkeep() or _drones() or _memories() or _orders() or _list() or _spend() or _drift() or _look_for_a_memory() or _crack() or _fly() or _sell(true):
		pass
	else:
		idle += 5.0
		_pass("look_round", 5.0)
	if st.story_done.size() > before:
		_pass("notes")


func _visitor() -> bool:
	var v := st.waiting()
	if v.is_empty():
		if StoryData.current(st).get("id", "") != "ayak":
			return false
		_pass("outside")                       # out to the loose bolt; the film itself stops the clock
		st.saw_somebody()
		return true
	if v["kind"] == "story":
		_pass("visit")
		var scene: Dictionary = VisitData.SCENES[v["id"]]
		for step: Dictionary in scene["steps"]:
			if step.has("choice"):
				st.answer(step["choice"][rng.randi_range(0, step["choice"].size() - 1)], scene["who"])
			elif step.has("ending"):
				st.visit_over(v)
				st.finish("kal" if rng.randf() < 0.5 else "git")
				return true
			st.apply_visit_step(step)
	else:
		_pass("talk")
		var gave := false
		for id: String in st.memories_with(["open"]):
			if not gave and MemoryData.info(id)["owner"] == v["who"]:
				gave = st.give_memory(id, v["who"])
		if not gave:
			st.answer({"trust": 1}, [v["who"]])
	st.visit_over(v)
	return true


func _upkeep() -> bool:
	if StoryData.current(st).get("id", "") == "bakim" and st.energy < 0.98 and st.count(&"quartz") > 0:
		_pass("charge")
		return st.charge("quartz")
	if st.energy < 0.3:
		if st.powder >= 4:
			while st.powder > 0 and st.energy < 0.9:
				st.charge("powder")
			_pass("charge")
			return true
		if st.count(&"quartz") > 0:
			while st.count(&"quartz") > 0 and st.energy < 0.75:
				st.charge("quartz")
			_pass("charge")
			return true
	if st.air < 0.3:
		_pass("clean")
		return st.clean_air()
	return false


func _memories() -> bool:
	for id: String in st.memories_with(["found"]):
		if st.has_room("lab"):
			_pass("read_memory")
			return st.open_memory(id)
	return false


## What the long list asks for goes into its crate.
func _list() -> bool:
	if st.ready_for_list() < 1:
		return false
	_pass("order")
	return st.fill_crate() > 0


func _orders() -> bool:
	for o in st.orders.duplicate():
		if not st.stones_for(o).is_empty():
			_pass("order")
			return st.deliver(o["id"])
		if st.play_time > float(o["bonus_until"]) + 2400.0:     # nothing came of it: let it go
			dropped += 1
			st.drop_order(o["id"])
	return false


## Lets the station go where the stone it lacks is found most.
func _drift() -> bool:
	if not st.has_room("kubbe") or st.energy < 0.5:
		return false
	var lacks := &""
	for w: Array in _wishes():
		if w[0] != "card":
			continue
		for m: StringName in ResearchData.info(w[1])["stones"]:
			if st.count(m) < int(ResearchData.info(w[1])["stones"][m]):
				lacks = m
		if lacks != &"":
			break
	if lacks == &"":
		return false
	var best := st.zone
	for z: String in GameState.ZONES:
		if _part(z, lacks) > _part(best, lacks) * 1.3:
			best = z
	if best == st.zone or st.zone_block(best) != "":
		return false
	_pass("drift")
	return st.set_zone(best)


func _part(zone: String, mineral: StringName) -> float:
	return st.stone_share(zone).get(mineral, 0.0)


## The next things to spend on: what the story asks for first, then the cheapest.
func _wishes() -> Array:
	var goal := StoryData.current(st)
	var story := []
	for c: Array in goal.get("when", []):
		match String(c[0]):
			"research":
				_with_needs(c[1], story)
			"flag":
				for id: String in ResearchData.ids():
					if (ResearchData.info(id)["gives"] as Dictionary).get("flag", "") == c[1]:
						_with_needs(id, story)
			"room":
				for id: String in ResearchData.ids():
					if (ResearchData.info(id)["gives"] as Dictionary).get("room", "") == c[1]:
						_with_needs(id, story)
				if not st.has_room(c[1]):
					story.append(["room", c[1], int(RoomData.info(c[1])["price"])])
			"auto":
				if st.sells_part("pilot"):
					story.append(["part", "pilot", int(DroneData.info("pilot")["price"])])
	var rest := []
	for id: String in ResearchData.ids():
		if not id in st.research and (ResearchData.info(id)["needs"] as Array).all(func(n: String) -> bool: return n in st.research):
			rest.append(["card", id, int(ResearchData.info(id)["cost"])])
	for id: String in ToolData.TOOLS:
		if st.sells_tool(id):
			rest.append(["tool", id, int(ToolData.info(id)["price"])])
	for id: String in st.buildable_rooms():
		rest.append(["room", id, int(RoomData.info(id)["price"])])
	for id: String in DroneData.SHELF:
		if st.sells_part(id):
			rest.append(["part", id, int(DroneData.info(id)["price"])])
	if st.sells_kit():
		rest.append(["kit", "", GameState.KIT_PRICE])
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	# a drone that only its autopilot can fly waits for nothing but the card
	for i in range(1, st.drones.size()):
		if st.drone_whole(i) and not "pilot" in st.drones[i]["parts"] and st.sells_part("pilot"):
			story.append(["part", "pilot", int(DroneData.info("pilot")["price"])])
			break
	var out := []
	for w: Array in story + rest:
		if not out.any(func(o: Array) -> bool: return o[0] == w[0] and o[1] == w[1]):
			out.append(w)
	return out


func _with_needs(id: String, out: Array) -> void:
	if id in st.research:
		return
	for n: String in ResearchData.info(id)["needs"]:
		_with_needs(n, out)
	out.append(["card", id, int(ResearchData.info(id)["cost"])])


func _spend() -> bool:
	var wishes := _wishes()
	for i in mini(wishes.size(), 4):
		var w: Array = wishes[i]
		# a cheap extra may go before the story's wish, never eat it up
		if i > 0 and st.money - int(w[2]) < int(wishes[0][2]) * 0.5:
			continue
		match String(w[0]):
			"card":
				if st.research_block(w[1]) == "":
					_pass("research")
					return st.do_research(w[1])
			"tool":
				if st.money >= int(w[2]):
					_pass("buy")
					return st.buy_tool(w[1])
			"room":
				for c in _cells():
					if st.room_block(w[1], c) == "":
						_pass("build")
						return st.build_room(w[1], c)
			"part":
				if st.money >= int(w[2]):
					_pass("buy")
					return st.buy_part(w[1])
			"kit":
				if st.money >= int(w[2]):
					_pass("buy")
					return st.buy_kit()
	return false


## Repairs, new parts and the drones that come in a box.
func _drones() -> bool:
	for i in st.drones.size():
		var d := st.drones[i]
		if d["fault"] != "":
			_pass("mend")
			st.mend_drone(i)
			_mark("mend %d" % int(st.stats["mended"]))
			return true
		if not (d["missing"] as Array).is_empty():
			_pass("build_drone")
			for p: String in (d["missing"] as Array).duplicate():
				st.build_piece(i, p)
			_mark("drone %d is built" % (i + 1))
			return true
	for id: String in st.parts:
		# the card goes to a drone of its own, everything else first to the one the player flies
		var order := range(st.drones.size())
		if id == "pilot":
			order.reverse()
		for i: int in order:
			if id in st.parts_for(i):
				_pass("mount")
				st.mount_part(i, id)
				_mark("part  %s on %d" % [id, i + 1])
				if id == "pilot":
					_pass("load")
					st.set_auto(i, true)
				return true
	return false


func _cells() -> Array:
	var out := []
	for x in range(RoomData.COLS.x, RoomData.COLS.y + 1):
		for y in range(RoomData.ROWS.x, RoomData.ROWS.y + 1):
			if st.can_place(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


## Stones put aside for the next cards and the orders on the board.
func _kept() -> Array:
	var want := {}
	var n := 0
	for w: Array in _wishes():
		if w[0] != "card" or n >= 4:
			continue
		n += 1
		var need: Dictionary = ResearchData.info(w[1])["stones"]
		for m: StringName in need:
			want[m] = int(want.get(m, 0)) + int(need[m])
	want[&"quartz"] = int(want.get(&"quartz", 0)) + 6
	if st.has_room("depo"):                 # a few of every kind on the shelf, for the orders to come
		for m: StringName in Economy.PRICE:
			want[m] = int(want.get(m, 0)) + 3
	for l: Dictionary in st.guest_list.get("lines", []):
		want[StringName(l["mineral"])] = int(want.get(StringName(l["mineral"]), 0)) + int(l["count"]) - int(l["have"])
	for o in st.orders:
		for x: Dictionary in o["wants"]:
			var m := StringName(x["mineral"])
			want[m] = int(want.get(m, 0)) + int(x["count"])
	var ids := []
	for m: StringName in want:
		var have := st.stones.filter(func(s: Dictionary) -> bool: return StringName(s["mineral"]) == m)
		# plain ones for the cards and the oven, good ones for the people
		have.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Economy.value(a) < Economy.value(b))
		var most := mini(int(want[m]), have.size())
		for i in most:
			ids.append(have[i / 2 if i % 2 == 0 else have.size() - 1 - i / 2]["id"])
	return ids


func _sell(all := false) -> bool:
	var kept := _kept()
	var ids := []
	for s in st.stones:
		if s["id"] in kept:
			continue
		if st.has_tool("polisher") and st.powder > 8 and not s["polished"] and Economy.value(s) >= 14:
			_pass("polish")
			st.polish(s["id"])
		ids.append(s["id"])
	if ids.is_empty() and all and st.tray_free() <= 0:
		ids = st.in_place("tray").slice(0, 4).map(func(s: Dictionary) -> int: return s["id"])
	if ids.is_empty():
		return false
	_pass("sell")
	return st.sell(ids) > 0


func _crack() -> bool:
	if st.bin.is_empty():
		return false
	if st.tidies() and st.stones.size() - _kept().size() >= 8 and _sell():          # the tray never fills up any more
		return true
	if st.tray_free() <= 0:
		if st.has_room("depo") and st.in_place("shelf").size() < GameState.SHELF_SIZE and not _sell():
			_pass("store")
			return st.store_tray("shelf") > 0
		return _sell(true)
	_pass("sit")
	while not st.bin.is_empty() and st.tray_free() > 0 and st.caller == "":
		var g := st.take_geode()
		if g["memory"] != "":
			if not st.has_tool("fork"):
				st.geode_done(g, true)
				if st.bin.size() == 1:
					return false
				continue
			_pass("fork")
			st.find_memory(g["memory"])
			st.geode_done(g)
			_pass("read_memory")
			continue
		_open(g)
	return true


## Split, brush out, clean: the same steps as at the bench.
func _open(g: Dictionary) -> void:
	var shell: String = g["shell"]
	opened[shell] = int(opened.get(shell, 0)) + 1
	var mineral := StringName(g["mineral"])
	var like := Minerals.info(mineral)
	var learned := minf(1.0, float(st.stats["cracked"]) / 60.0)
	var p: float = float(AIM[shell]) * lerpf(0.86, 1.0, learned)
	# only blows do harm
	var hurt: float = float(HURT[shell]) * lerpf(1.0, 0.40, learned) * float(like["brittle"])
	var pace := lerpf(1.15, 0.80, learned)
	_pass("place")
	if g["dusty"]:
		if st.has_tool("brush"):
			_pass("brush")
		else:
			p *= 0.6
	var right: String = RIGHT.get(shell, "")
	if right != "" and st.has_tool(right):
		_pass("tool")
	elif right != "":
		p *= 0.8
		hurt *= 1.3
	var share := 0.0                          # degrees the crack has gone round
	match right:
		"probe":
			if st.has_tool("probe"):
				_pass("probe")
			else:
				_pass("find", float(FIND[shell]) * pace)
			if st.has_tool("drill"):
				_pass("drill")
				share = SplitWork.DRILL_RUN
		"heat_gun":
			_pass("heat")
		_:
			_pass("find", float(FIND[shell]) * pace)
	var run: float = SplitWork.RUN[shell] * (2.0 if right == "wedge" and st.has_tool("wedge") else 1.0)
	while share < 359.0:
		_pass("blow", float(TAKES["blow"]) * pace)
		if rng.randf() < p:
			share += run
		else:
			hurt += (3.0 if st.has_tool(right) else 5.0) * float(like["brittle"])
	_pass("open")
	var dig: float = float(DIG[shell]) * lerpf(1.0, float(like["grip"]), CLOSE)
	if st.has_tool("airpen"):
		dig *= 0.6
	elif st.has_tool("needle"):
		dig *= 0.7
	_pass("dig", dig * pace)
	var whole := clampf(100.0 - hurt * rng.randf_range(0.2, 1.9), 0.0, 100.0)
	var q: String = GeodeBench.quality_for(roundi(whole))[0]
	# whoever has the wheel lets it do the washing of the better stones
	var by_wheel := st.has_tool("polisher") and int(Economy.PRICE[mineral]) >= 14
	if not by_wheel:
		_pass("wash", float(TAKES["wash"]) * lerpf(1.0, float(like["dirt"]), 0.7) * pace)
	_pass("collect")
	st.record_crack(q)
	if st.has_tool("vacuum"):
		st.add_powder(1)
	st.add_stone(mineral, q, int(g["grams"]), 0.35 if by_wheel else 1.0)
	st.geode_done(g)


## Drones that fly on their own do not know the humming stones: the player
## goes out for them.
func _look_for_a_memory() -> bool:
	if StoryData.next_memory(st) == "" or st.drone_count() == 0 or st.play_time - _flew < 240.0:
		return false
	return _fly()


## Out with the drone, home with a full cage.
func _fly() -> bool:
	var d := st.drones[0]
	if st.bin_room() <= 0 or float(d["cell"]) < DroneStation.LAUNCH_CELL + 0.1:
		return false
	_flew = st.play_time
	_pass("fly_out")
	st.drone_out = true
	var n := DroneData.numbers(d["parts"], d["fault"])
	var got := []
	var due := StoryData.next_memory(st)
	while got.size() < mini(n["cage"], st.bin_room()) and float(d["cell"]) > 0.12 and st.caller == "":
		var t: float = TAKES["catch_wide" if "wide_eye" in d["parts"] else "catch"] * rng.randf_range(0.7, 1.4) * 8.5 / float(n["speed"])
		_pass("catch", t)
		d["cell"] = maxf(0.0, float(d["cell"]) - t / float(n["battery"]))
		st.wear_drone(0, DroneData.WEAR_FLYING * t + (DroneData.WEAR_BUMP if rng.randf() < 0.3 else 0.0))
		if due != "" and rng.randf() < 0.25:
			got.append({"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": due})
			due = ""
		else:
			got.append(st.roll_geode())
		st.on_board = got.size()
	_pass("fly_home")
	for g: Dictionary in got:
		st.caught(g)
	st.landed()
	return true
