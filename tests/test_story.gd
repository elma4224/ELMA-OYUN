extends RefCounted
## The story can be played from the first stone to both endings, and the
## translator grows sentence by sentence.


## Plays the steps in order the way a player would, with whatever each asks for.
func _play(s: GameState, until := "") -> Array[String]:
	var seen: Array[String] = []
	for guard in 400:
		var step := StoryData.current(s)
		if step.is_empty() or step["id"] == until:
			break
		if seen.is_empty() or seen[-1] != step["id"]:
			seen.append(step["id"])
		var visit: String = step.get("visit", "")
		if visit != "":
			for v in VisitData.SCENES[visit]["steps"]:
				s.apply_visit_step(v)
				if v.has("choice"):
					s.answer(v["choice"][0], VisitData.SCENES[visit]["who"])
				if v.has("ending"):
					s.finish("kal")
			s.mark_visit(visit)
			continue
		for c in step["when"]:
			match String(c[0]):
				"stat":
					match String(c[1]):
						"cracked":
							s.record_crack("temiz")
						"caught":
							s.bin.clear()
							s.caught(s.roll_geode())
						"sold":
							var st := s.add_stone(&"quartz")
							s.sell([st["id"]])
						"mended":
							s.mend_drone(0)
						"charged":
							s.energy = 0.5
							s.add_powder(1)
							s.charge("powder")
						"orders":
							var o := OrderBook.make(s, s.rng)
							s.add_order(o)
							for w in o["wants"]:
								for i in int(w["count"]):
									s.stones.append({"id": 9000 + s.stones.size(), "mineral": w["mineral"], "quality": "kusursuz", "grams": 200, "polished": true, "place": "stack"})
							s.deliver(o["id"])
				"auto":
					for piece: String in (s.drones[1]["missing"] as Array).duplicate():
						s.build_piece(1, piece)
					s.buy_part("pilot")
					s.mount_part(1, "pilot")
					s.set_auto(1, true)
				"tool":
					for id in ResearchData.ids():
						if s.do_research(id):
							break
					s.buy_tool(c[1])
				"tools":
					s.do_research("soft_blow")
					s.buy_tool("mallet")
				"research", "flag":
					if c[1] == "saw_one":            # the film at the loose leg
						s.saw_somebody()
						continue
					for id in ResearchData.ids():
						if s.do_research(id):
							break
				"room":
					for id in s.buildable_rooms():
						for cell in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(2, 0), Vector2i(2, 1), Vector2i(-2, 0), Vector2i(-2, 1)]:
							if s.build_room(id, cell):
								break
					if not s.has_room(c[1]):
						for id in ResearchData.ids():
							if s.do_research(id):
								break
				"memory_open":
					if s.has_memory_geode():
						for g in s.bin.duplicate():
							if g["memory"] != "":
								s.find_memory(g["memory"])
								s.bin.erase(g)
					elif StoryData.next_memory(s) != "":
						s.caught({"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": StoryData.next_memory(s)})
					else:
						s.record_crack("temiz")      # some rocks lie between two humming stones
					for id in s.memories_with(["found"]):
						s.open_memory(id)
				"memory_given":
					s.give_memory(s.memories_with(["open"])[0], "zib")
	return seen


func _state() -> GameState:
	var s := GameState.new(5)
	s.money = 100000
	for m in Economy.PRICE:
		for i in 40:
			s.stones.append({"id": s._next_id, "mineral": String(m), "quality": "temiz", "grams": 100, "polished": false, "place": "stack"})
			s._next_id += 1
	return s


func test_the_story_can_be_played_to_the_end() -> bool:
	var s := _state()
	var seen := _play(s)
	if s.story_done.size() != StoryData.STEPS.size():
		print("stuck at ", seen[-1])
		return false
	return StoryData.current(s).is_empty() and s.ending == "kal" and s.memories.size() == MemoryData.ORDER.size() and StoryData.ENDINGS.has("git")


func test_the_first_visitor_takes_the_humming_stone_and_the_third_brings_it_back() -> bool:
	var s := _state()
	_play(s, "ziyaret")      # up to the first visit, which is still open
	var hums := s.has_memory_geode()
	for v in VisitData.SCENES["kapida"]["steps"]:
		s.apply_visit_step(v)
	var gone := not s.has_memory_geode() and not s.has_tool("fork")
	for v in VisitData.SCENES["dinle"]["steps"]:
		s.apply_visit_step(v)
	return hums and gone and s.has_memory_geode() and s.has_tool("fork")


func test_story_data_points_at_things_that_exist() -> bool:
	var ids := {}
	var last := 1
	for st in StoryData.STEPS:
		if ids.has(st["id"]) or int(st["chapter"]) < last or String(st["goal"]).length() > 70:
			print("bad step ", st["id"])
			return false
		ids[st["id"]] = true
		last = st["chapter"]
		if st.has("visit") and not VisitData.SCENES.has(st["visit"]):
			return false
		if st["gift"].has("memory_geode") and not MemoryData.CARDS.has(st["gift"]["memory_geode"]):
			return false
	for v in VisitData.SCENES:
		for w in VisitData.SCENES[v]["who"]:
			if not VisitData.PEOPLE.has(w):
				return false
		if v not in StoryData.STEPS.map(func(st: Dictionary) -> String: return st.get("visit", "")):
			return false
	return last == StoryData.CHAPTERS.size() and MemoryData.CARDS.size() == 12 \
		and MemoryData.ORDER.all(func(id: String) -> bool: return MemoryData.CARDS.has(id))


func test_sentences_grow_whole_as_the_translator_learns() -> bool:
	var line := [["Zuva ba", "Evimizi mi", 3], ["zubiri?", "kırıyorsun?", 2]]
	var ok := ZuvaTongue.spoken(line) == "Zuva ba zubiri?" and ZuvaTongue.heard(line, 0) == "…?" and ZuvaTongue.heard(line, 2) == "… kırıyorsun?" \
		and ZuvaTongue.heard(line, 3) == "Evimizi mi kırıyorsun?"
	return ok and ZuvaTongue.clarity(line, 0) == 0.0 and ZuvaTongue.clarity(line, 3) == 1.0


## Every spoken line grows monotonically and is whole at the highest level the
## player can reach (3), except the name nobody says.
func test_every_line_is_understood_in_the_end() -> bool:
	var lines := []
	for v in VisitData.SCENES:
		for st in VisitData.SCENES[v]["steps"]:
			if st.has("say"):
				lines.append(st["say"])
			for c in st.get("choice", []):
				lines.append(c["say"])
	for w in VisitData.TALK:
		if VisitData.TALK[w].size() != 5:
			return false
		for lv in VisitData.TALK[w]:
			for t in lv:
				lines.append(t["say"] if t is Dictionary else t)
				for c in (t["choice"] if t is Dictionary else []):
					lines.append(c["say"])
	for r in VisitData.REMARKS:
		lines.append(r["say"])
	for l in lines:
		var last := -1.0
		for lv in 4:
			var c := ZuvaTongue.clarity(l, lv)
			if c < last:
				return false
			last = c
		if last < 1.0 and not l.any(func(p: Array) -> bool: return p[1] == "…" and int(p[2]) > 3):
			print(l)
			return false
	return lines.size() > 120


## The same word always means the same thing: every piece of a line is made of
## words from the word book (or of our own words in quotes, names and sighs).
func test_the_language_uses_its_own_words() -> bool:
	var ours := ["zaleya", "on", "dokuz", "yirmi", "çay", "hm", "zubira", "zubiri"]      # the last two: broke, do you break
	var ok := true
	var lines := []
	for v in VisitData.SCENES:
		for st in VisitData.SCENES[v]["steps"]:
			lines.append_array([st["say"]] if st.has("say") else [])
			for c in st.get("choice", []):
				lines.append(c["say"])
	for w in VisitData.TALK:
		for lv in VisitData.TALK[w]:
			for t in lv:
				lines.append(t["say"] if t is Dictionary else t)
				for c in (t["choice"] if t is Dictionary else []):
					lines.append(c["say"])
	for r in VisitData.REMARKS:
		lines.append(r["say"])
	for l in lines:
		for p in l:
			if String(p[0]).begins_with("“"):
				continue
			for word in String(p[0]).to_lower().split(" ", false):
				var w := word.trim_prefix("…").rstrip(".,:;?!…")
				if w != "" and w != "{ad}" and not ZuvaTongue.WORDS.has(w) and not w in ours:
					print("not a word: ", word, " in ", l)
					ok = false
	return ok


## Nobody repeats themselves while there is something left to say.
func test_small_talk_is_new_until_it_runs_out() -> bool:
	var s := GameState.new(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for who in VisitData.TALK:
		for lv in 5:
			s.trust[who] = GameState.TRUST_STEPS[lv]
			var heard := {}
			for i in VisitData.TALK[who][lv].size():
				var t := VisitData.next_talk(s, who, rng)
				if heard.has(str(t["say"])) or t["note"] == "":
					return false
				heard[str(t["say"])] = true
	# a new room is noticed once, by the one who cares
	s.rooms[Vector2i(-1, 0)] = "depo"
	var first := VisitData.next_talk(s, "zub", rng)
	var next := VisitData.next_talk(s, "zub", rng)
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	return first["say"] == VisitData.REMARKS[0]["say"] and next["say"] != first["say"] and again.said == s.said


func test_trust_climbs_slowly_and_never_with_money() -> bool:
	var s := _state()
	var before := s.best_trust()
	s.add_money(5000)
	var same := s.best_trust() == before
	var steps := 0
	while s.trust_level("zab") < 4:
		s.add_trust("zab", 2)
		steps += 1
	return before == 0 and same and steps >= 12 and GameState.TRUST_NAMES.size() == GameState.TRUST_STEPS.size()
