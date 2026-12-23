extends RefCounted
## The pacing of the whole game, played through by a made-up player
## (tools/balance/auto_player.gd) with the rules alone.

const AutoPlayer := preload("res://tools/balance/auto_player.gd")
const HOUR := 3600.0


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func test_the_whole_game_lasts_many_evenings_but_can_be_finished() -> bool:
	var ok := true
	for seed_value: int in [1, 21]:
		var p: RefCounted = AutoPlayer.new(seed_value)
		if not _check(p.play(30.0), "game %d is stuck at %s" % [seed_value, StoryData.current(p.st).get("id", "?")]):
			return false
		var s: GameState = p.st
		# somebody who never dawdles; people take about a third longer: 20 to 25 hours
		ok = _check(s.play_time > 14.0 * HOUR and s.play_time < 20.0 * HOUR, "game %d needs %.1f hours" % [seed_value, s.play_time / HOUR]) and ok
		ok = _check(p.idle < 300.0, "game %d had nothing to do for %d s" % [seed_value, int(p.idle)]) and ok
		# there is always something new on the way
		var last := 0.0
		for e: Dictionary in p.events:
			ok = _check(float(e["at"]) - last < 80.0 * 60.0, "game %d waits %d min for %s" % [seed_value, int((float(e["at"]) - last) / 60.0), e["what"]]) and ok
			last = e["at"]
		# the oven wants some care but never holds anybody up
		ok = _check(p.low_time < s.play_time * 0.08 and s.stats["cleaned"] >= 6 and s.stats["charged"] >= 20, "upkeep: low %d s, %d cleanings" % [int(p.low_time), s.stats["cleaned"]]) and ok
		ok = _check(s.stats["orders"] >= 15, "only %d orders could be filled" % s.stats["orders"]) and ok
		ok = _check(GameState.VISITORS.all(func(w: String) -> bool: return s.trust_level(w) == 4), "not everybody became a friend: %s" % s.trust) and ok
	return ok


## The story is spread over the whole game, not told in the first hours.
func test_the_story_keeps_pace() -> bool:
	var p: RefCounted = AutoPlayer.new(8)
	p.play(30.0)
	var at := {}
	for e: Dictionary in p.events:
		at[e["what"]] = float(e["at"]) / p.st.play_time
	return _check(at["story ziyaret"] < 0.10, "the first visitor comes late: %.2f" % at["story ziyaret"]) \
		and _check(at["story ilk_ani"] < 0.20, "the first memory comes late: %.2f" % at["story ilk_ani"]) \
		and _check(at["story on_dokuz"] > 0.40 and at["story on_dokuz"] < 0.75, "the nineteen names: %.2f" % at["story on_dokuz"]) \
		and _check(at["story sofra"] > 0.40 and at["story arsiv"] > 0.60, "the table and the archive come early: %.2f, %.2f" % [at["story sofra"], at["story arsiv"]])
