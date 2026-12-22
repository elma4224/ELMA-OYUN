extends RefCounted
## The pacing of the whole game, played through by a made-up player
## (tools/balance/auto_player.gd) with the rules alone.

const AutoPlayer := preload("res://tools/balance/auto_player.gd")
const HOUR := 3600.0


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func test_the_whole_game_can_be_finished_in_an_evening_or_three() -> bool:
	var ok := true
	for g: Array in [["defne", 1], ["baran", 21]]:
		var p: RefCounted = AutoPlayer.new(g[0], g[1])
		if not _check(p.play(20.0), "%s is stuck at %s" % [g[0], StoryData.current(p.st).get("id", "?")]):
			return false
		var s: GameState = p.st
		# somebody who never dawdles; people take about half as long again
		ok = _check(s.play_time > 5.0 * HOUR and s.play_time < 8.5 * HOUR, "%s needs %.1f hours" % [g[0], s.play_time / HOUR]) and ok
		ok = _check(p.idle < 300.0, "%s had nothing to do for %d s" % [g[0], int(p.idle)]) and ok
		# there is always something new on the way
		var last := 0.0
		for e: Dictionary in p.events:
			ok = _check(float(e["at"]) - last < 50.0 * 60.0, "%s waits %d min for %s" % [g[0], int((float(e["at"]) - last) / 60.0), e["what"]]) and ok
			last = e["at"]
		# the oven wants some care but never holds anybody up
		ok = _check(p.low_time < s.play_time * 0.08 and s.stats["cleaned"] >= 6 and s.stats["charged"] >= 20, "upkeep: low %d s, %d cleanings" % [int(p.low_time), s.stats["cleaned"]]) and ok
		ok = _check(s.stats["orders"] >= 15, "only %d orders could be filled" % s.stats["orders"]) and ok
		ok = _check(GameState.VISITORS.all(func(w: String) -> bool: return s.trust_level(w) == 4), "not everybody became a friend: %s" % s.trust) and ok
	return ok


## The story is spread over the whole game, not told in the first hours.
func test_the_story_keeps_pace() -> bool:
	var p: RefCounted = AutoPlayer.new("mira", 8)
	p.play(20.0)
	var at := {}
	for e: Dictionary in p.events:
		at[e["what"]] = float(e["at"]) / p.st.play_time
	return _check(at["story ziyaret"] < 0.10, "the first visitor comes late: %.2f" % at["story ziyaret"]) \
		and _check(at["story ilk_ani"] < 0.20, "the first memory comes late: %.2f" % at["story ilk_ani"]) \
		and _check(at["story on_dokuz"] > 0.40 and at["story on_dokuz"] < 0.75, "the nineteen names: %.2f" % at["story on_dokuz"]) \
		and _check(at["story sofra"] > 0.40 and at["story arsiv"] > 0.60, "the table and the archive come early: %.2f, %.2f" % [at["story sofra"], at["story arsiv"]])
