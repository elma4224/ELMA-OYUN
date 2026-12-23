extends RefCounted
## The long list a visitor leaves: who works slowly is asked for less, a stone
## goes into the crate at any time, a full crate brings money and a present,
## and a list that runs out costs nothing.


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _state(cracked := 60, hours := 2.0) -> GameState:
	var s := GameState.new(7)
	s.stats["cracked"] = cracked
	s.stats["visits"] = 6
	s.play_time = hours * 3600.0
	for w: String in GameState.VISITORS:
		s.trust[w] = 5
	return s


func _with_list(who := "zab") -> GameState:
	var s := _state()
	s.visit_over({"kind": "talk", "who": who})
	return s


func test_a_visitor_leaves_a_list_that_can_be_done() -> bool:
	var ok := true
	var early := _state(4, 0.4)
	early.stats["visits"] = 1
	early.visit_over({"kind": "talk", "who": "zib"})
	ok = _check(early.guest_list.is_empty(), "the first visitors leave no list") and ok
	for who: String in GameState.VISITORS:
		var s := _with_list(who)
		var l := s.guest_list
		if not _check(not l.is_empty() and l["who"] == who, "%s left no list" % who):
			return false
		var lines: Array = l["lines"]
		ok = _check(lines.size() >= 4 and lines.size() <= 6, "%d lines" % lines.size()) and ok
		var worth := 0
		for x: Dictionary in lines:
			worth += int(Economy.PRICE[StringName(x["mineral"])]) * int(x["count"])
			ok = _check(int(x["count"]) >= 1 and int(x["count"]) <= GuestList.MOST, "%d of %s" % [int(x["count"]), x["mineral"]]) and ok
			ok = _check(float(s.stone_share("", true).get(StringName(x["mineral"]), 0.0)) > 0.0, "%s cannot be had" % x["mineral"]) and ok
		ok = _check(int(l["pay"]) > worth * 1.5, "it pays %d for %d" % [int(l["pay"]), worth]) and ok
		ok = _check(GiftData.info(l["gift"])["who"] == who, "a present from somebody else") and ok
	return ok


func test_slow_hands_are_asked_for_less() -> bool:
	var sums := []
	for cracked: int in [24, 80]:
		var n := 0
		for i in 12:
			var s := _state(cracked)
			s.rng.seed = i + 1
			n += GuestList.filled(GuestList.make(s, "zub", s.rng)).y
		sums.append(n)
	return _check(sums[0] * 1.4 < sums[1], "slow %d, quick %d stones" % sums)


func test_a_full_crate_pays_and_brings_the_present() -> bool:
	var s := _with_list("zab")
	var l := s.guest_list
	var said: Array[String] = []
	var ended := []
	s.notice.connect(func(t: String) -> void: said.append(t))
	s.list_over.connect(func(x: Dictionary, done: bool) -> void: ended.append([x["who"], done]))
	var money := s.money
	var trust: int = s.trust["zab"]
	var ok := _check(s.fill_crate() == 0, "nothing on board, nothing in the crate")
	for i in (l["lines"] as Array).size():
		var x: Dictionary = l["lines"][i]
		for k in int(x["count"]):
			s.stones.append({"id": 500 + i * 10 + k, "mineral": x["mineral"], "quality": "temiz", "grams": 100, "polished": false, "clean": 1.0, "place": "tray"})
	s.stones.append({"id": 900, "mineral": l["lines"][0]["mineral"], "quality": "kirik", "grams": 100, "polished": false, "clean": 1.0, "place": "tray"})
	ok = _check(not GuestList.fits(s.stone(900), l["lines"][0]), "broken pieces are not taken") and ok
	# by hand first, then the rest at once
	ok = _check(s.put_in_crate(0) and int(l["lines"][0]["have"]) == 1 and s.money == money, "one stone in the crate") and ok
	while s.fill_crate() > 0 or not s.guest_list.is_empty() and range((l["lines"] as Array).size()).any(func(i: int) -> bool: return s.put_in_crate(i)):
		pass
	ok = _check(s.guest_list.is_empty() and s.money == money + int(l["pay"]) and s.trust["zab"] == trust + 3, "the pay came: %d" % (s.money - money)) and ok
	ok = _check(s.gifts == [l["gift"]] and s.stats["lists"] == 1 and ended == [["zab", true]], "the present came: %s" % [s.gifts]) and ok
	ok = _check(s.stones.size() == 1 and s.stones[0]["id"] == 900, "the broken one stays") and ok
	ok = _check(said.any(func(t: String) -> bool: return t.contains("su çanı")), "it was said: %s" % [said]) and ok
	# not at once again
	s.visit_over({"kind": "talk", "who": "zib"})
	ok = _check(s.guest_list.is_empty(), "the next one takes its time") and ok
	s.list_wait = 0.0
	s.visit_over({"kind": "talk", "who": "zab"})
	return _check(not s.guest_list.is_empty() and s.guest_list["gift"] == "beads", "the next present is another one") and ok


func test_a_list_that_runs_out_costs_nothing() -> bool:
	var s := _with_list("zib")
	var l := s.guest_list
	var x: Dictionary = l["lines"][-1]
	var st := {"id": 1, "mineral": x["mineral"], "quality": "kusursuz", "grams": 100, "polished": false, "clean": 1.0, "place": "tray"}
	s.stones.append(st)
	var worth := s.price_of(st)
	var trust := s.trust.duplicate()
	var ok := _check(s.put_in_crate((l["lines"] as Array).size() - 1), "it goes in")
	var money := s.money
	s.play_time = float(l["until"]) + 1.0
	s.tick(0.1)
	ok = _check(s.guest_list.is_empty() and s.money == money + worth, "what lay in the crate is paid: %d for %d" % [s.money - money, worth]) and ok
	return _check(s.trust == trust and s.gifts.is_empty() and s.stats["lists"] == 0, "nobody is cross") and ok


## Orders and research samples keep their stones when the crate is filled at once.
func test_the_crate_leaves_what_is_spoken_for() -> bool:
	var s := _with_list("zub")
	s.guest_list["lines"] = [{"mineral": "rose_quartz", "count": 3, "have": 0, "quality": ""}, {"mineral": "zuvanite", "count": 1, "have": 0, "quality": ""}]
	s.research.assign(["word_book"])                       # its next cards want two of them
	for i in 4:
		s.add_stone(&"rose_quartz", "temiz", 90 + i * 10)
	var ok := _check(s.ready_for_list() == 2 and s.fill_crate() == 2 and s.count(&"rose_quartz") == 2, "two samples stay, two go: %d" % s.count(&"rose_quartz"))
	return _check(s.put_in_crate(0) and s.count(&"rose_quartz") == 1, "by hand a sample can go too") and ok


func test_the_list_goes_into_the_save() -> bool:
	var s := _with_list("zab")
	s.gifts.assign(["chime", "bird"])
	s.stones.append({"id": 1, "mineral": s.guest_list["lines"][0]["mineral"], "quality": "temiz", "grams": 100, "polished": false, "clean": 1.0, "place": "tray"})
	s.put_in_crate(0)
	var b := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	return _check(b.guest_list == s.guest_list and b.gifts == s.gifts, "it came back as %s" % b.guest_list) \
		and _check(GameState.from_dict({"money": 5}).guest_list.is_empty(), "an old save knows no list")


## Every present has its giver, a name and its own words.
func test_the_presents() -> bool:
	var ok := _check(GiftData.GIFTS.size() == 9, "nine presents")
	for who: String in GameState.VISITORS:
		var had: Array[String] = []
		for i in 3:
			var g := GiftData.next_for(who, had)
			ok = _check(g != "" and GiftData.label(g).contains(String(VisitData.who(who)["name"])), "%s brings %d" % [who, i]) and ok
			had.append(g)
		ok = _check(GiftData.next_for(who, had) == "", "%s has no fourth one" % who) and ok
	return ok
