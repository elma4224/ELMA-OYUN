extends SceneTree
## Prints how a whole game goes for the made-up player (auto_player.gd):
##   godot --headless --path . -s res://tools/balance/report.gd -- [character] [seed] [games]
## With more than one game only the totals are printed, one line for each.

const AutoPlayer := preload("res://tools/balance/auto_player.gd")


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var who: String = a[0] if a.size() > 0 else "defne"
	var first := int(a[1]) if a.size() > 1 else 1
	var games := int(a[2]) if a.size() > 2 else 1
	for i in games:
		var p: RefCounted = AutoPlayer.new(who, first + i)
		var done: bool = p.play()
		if games == 1:
			_story(p)
		_totals(p, first + i, done)
	quit()


func _clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 3600, int(s) / 60 % 60]


func _story(p: RefCounted) -> void:
	var before := 0.0
	for e: Dictionary in p.events:
		print("%s  +%3d min  %5d z  %s" % [_clock(e["at"]), int((float(e["at"]) - before) / 60.0), e["money"], e["what"]])
		before = e["at"]
	var keys: Array = p.spent.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return p.spent[x] > p.spent[y])
	print("time went into: ", ", ".join(keys.map(func(k: String) -> String: return "%s %d min" % [k, int(p.spent[k] / 60.0)])))


func _totals(p: RefCounted, seed_value: int, done: bool) -> void:
	var st: GameState = p.st
	print("seed %d %s %s  cracked %d  earned %d  sold %d  orders %d  visits %d  low power %d min  idle %d min  drifts %d  dropped %d  charged %d  cleaned %d  left %d z, %d stones  trust %s" % [
		seed_value, "END " if done else "STUCK at " + StoryData.current(st).get("id", "?"), _clock(st.play_time), st.stats["cracked"], st.stats["earned"], st.stats["sold"], st.stats["orders"],
		st.stats["visits"], int(p.low_time / 60.0), int(p.idle / 60.0), p.moves.size(), p.dropped, st.stats["charged"], st.stats["cleaned"], st.money, st.stones.size(), st.trust])
