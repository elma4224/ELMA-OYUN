extends RefCounted
## The job-specific tools (BenchTools) and what lies on a geode: dust, ice, and
## the humming stone that must not be struck. Headless, instant mode.

const Bench := preload("res://tests/test_geode_bench.gd")
const ALL := ["hammer", "mallet", "wedge", "probe", "brush", "drill", "heat_gun", "fork"]
const STEP := 1.0 / 60.0

var said: Array = []


func _check(ok: bool, what: String) -> bool:
	if not ok:
		print("    failed: ", what)
	return ok


func _tools(shell: String, info := {}, owned := ALL) -> BenchTools:
	var gb: GeodeBench = Bench.new()._bench(7)
	var t := BenchTools.new()
	t.name = "BenchTools"
	gb.get_parent().add_child(t)
	t.setup(gb)
	t.set_owned(owned)
	said = []
	gb.said.connect(func(text: String) -> void: said.append(text))
	gb.set_active_shell(shell, info)
	return t


func _free(t: BenchTools) -> void:
	t.get_parent().free()


## The tool's tip on the shell in direction `dir` (the geode's own space, as it
## stands turned on the turntable).
func _touch(t: BenchTools, dir: Vector3) -> void:
	var g := t.gb.active
	t.touch_at(t.gb.to_global(g.transform * (t.gb._surface(g, dir.normalized())[0] as Vector3)))
	t.pressing = true


## Whether the geode on the mat stands in the turntable's ring.
func _seated(gb: GeodeBench) -> bool:
	var low := MeshKit.lowest_y(gb.active)
	return low > gb.surface_y + GeodeBench.PLATE_TOP - 0.001 and low < gb.surface_y + GeodeBench.RING_TOP + 0.001


## Good blows until the shell is open. Returns how many it took.
func _split(gb: GeodeBench) -> int:
	for i in 24:
		if not gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING]:
			return i
		gb.press_hit(true)
	return 24


func _work(t: BenchTools, seconds: float) -> void:
	for i in int(seconds / STEP):
		if t.pressing:
			t.work(STEP)


## Sweeps the tool all over the geode, as if it were turned round once.
func _sweep(t: BenchTools, seconds_each := 0.5) -> void:
	for az in range(-180, 180, 40):
		for el: float in [-10.0, 25.0, 60.0]:
			if t.gb.cover_of(t.gb.active) == null:
				return
			_touch(t, GeodeBench._dir(Vector2(az, el)))
			_work(t, seconds_each)


func test_every_rail_tool_has_a_model_and_a_hook() -> bool:
	var t := _tools("standart_gri")
	var ok := true
	for id: String in ToolData.RAIL:
		ok = _check(t.nodes.has(id), "%s has no node" % id) and ok
		if id == "hammer":
			continue
		var model := (t.nodes[id] as Node3D).get_node("Model") as MeshInstance3D
		ok = _check(model.mesh != null and model.material_override == null, "%s model" % id) and ok
		# hangs in front of the board, below its hook and above the bench
		var low := INF
		var high := -INF
		var back := INF
		for p in MeshKit.points(t.nodes[id]):
			low = minf(low, p.y)
			high = maxf(high, p.y)
			back = minf(back, p.z)
		ok = _check(low > 0.93 and high < 1.45, "%s hangs from %.3f to %.3f" % [id, low, high]) and ok
		ok = _check(back > BenchTools.RAIL_Z - 0.003, "%s is %.4f into the board" % [id, back - BenchTools.RAIL_Z]) and ok
	_free(t)
	return ok


func test_choosing_swaps_the_tool_and_puts_the_old_one_back() -> bool:
	var t := _tools("kumtasi_kehribar")
	var gb := t.gb
	var hammer := gb.hammer
	var chisel := gb.chisel
	var home := hammer.transform
	var ok := _check(t.choose("mallet") and gb.hammer == t.nodes["mallet"] and gb.chisel == chisel, "mallet in hand")
	ok = _check(not hammer.transform.is_equal_approx(home), "hammer went to the rail") and ok
	ok = _check(absf(MeshKit.lowest_y(gb.hammer) - gb.bench_y) < 0.001, "mallet lies on the bench") and ok
	ok = _check(t.choose("wedge") and gb.chisel == t.nodes["wedge"] and gb.hammer == hammer, "wedge in hand, hammer back") and ok
	ok = _check(hammer.transform.is_equal_approx(home), "hammer back in place") and ok
	ok = _check(t.nodes["mallet"].transform.is_equal_approx(BenchTools.hook_transform("mallet")), "mallet on its hook") and ok
	ok = _check(t.choose("hammer") and gb.chisel == chisel, "chisel back") and ok
	ok = _check(not t.choose("laser"), "unknown tools are refused") and ok
	t.set_owned(["hammer", "brush"])
	ok = _check(not t.choose("mallet") and t.available() == ["hammer", "brush"], "only owned tools") and ok
	ok = _check(not t.nodes["mallet"].visible and t.nodes["brush"].visible, "only owned tools are seen") and ok
	_free(t)
	return ok


func test_wrong_tool_does_nothing_at_all() -> bool:
	var t := _tools("standart_gri")
	var ok := t.choose("mallet")
	t.gb.press_hit(true)
	ok = _check(t.gb.hit_index == 0 and t.gb.integrity == 100, "mallet on grey rock") and ok
	ok = _check(not said.is_empty(), "it says why") and ok
	ok = t.choose("wedge") and ok
	t.gb.press_hit(true)
	ok = _check(t.gb.hit_index == 0, "wedge on grey rock") and ok
	ok = t.choose("hammer") and ok
	t.gb.press_hit(true)
	ok = _check(t.gb.hit_index == 1, "the hammer works") and ok
	_free(t)
	return ok


func test_mallet_is_kind_and_wedge_counts_double() -> bool:
	var t := _tools("kumtasi_kehribar")
	var plain := t.gb.sweet_tolerance_deg()
	t.choose("mallet")
	var ok := _check(t.gb.sweet_tolerance_deg() > plain, "wider aim with the mallet")
	t.gb.mineral = &"quartz"                 # the same crystal in both: some break sooner than others
	t.gb.press_hit(false)
	var kind := 100 - t.gb.integrity
	t.choose("hammer")
	t.gb.set_active_shell("kumtasi_kehribar")
	t.gb.mineral = &"quartz"
	t.gb.press_hit(false)
	ok = _check(kind > 0 and kind < 100 - t.gb.integrity, "a slip costs %d, with the hammer %d" % [kind, 100 - t.gb.integrity]) and ok
	_free(t)
	t = _tools("arduvaz_mavi")
	t.gb.press_hit(true)
	var run := t.gb.split.share()
	_free(t)
	t = _tools("arduvaz_mavi")
	t.choose("wedge")
	t.gb.press_hit(true)
	ok = _check(is_equal_approx(t.gb.split.share(), run * 2.0), "the wedge drives the crack %.2f, the chisel %.2f" % [t.gb.split.share(), run]) and ok
	ok = _check(_split(t.gb) == 2 and t.gb.state == GeodeBench.State.DIGGING, "open after three") and ok
	_free(t)
	return ok


func test_dust_hides_the_spot_until_it_is_brushed_away() -> bool:
	var t := _tools("arduvaz_mavi", {"shell": "arduvaz_mavi", "dusty": true, "grams": 100, "memory": ""})
	var gb := t.gb
	var clean := gb.sweet_spot_angle_deg * float(GeodeBench.SHELLS["arduvaz_mavi"]["sweet_mult"])
	var ok := _check(gb.covered(ShellCover.DUST) > 0.99 and gb.active.get_node_or_null("Bottom/SweetSpot") == null \
			and gb.active.get_node_or_null("Top/SweetSpot") == null, "dust hides the mark")
	ok = _check(gb.sweet_tolerance_deg() < clean * 0.6, "blind blows are harder") and ok
	t.choose("heat_gun")
	_touch(t, GeodeBench.FRONT)
	_work(t, 1.0)
	ok = _check(gb.covered(ShellCover.DUST) > 0.99, "heat does not clean dust") and ok
	t.choose("brush")
	_sweep(t)
	ok = _check(gb.cover_of(gb.active) == null, "dust left: %.2f" % gb.covered(ShellCover.DUST)) and ok
	ok = _check(gb.active.get_node_or_null("Bottom/SweetSpot") != null or gb.active.get_node_or_null("Top/SweetSpot") != null, "the mark shows") and ok
	ok = _check(absf(gb.sweet_tolerance_deg() - clean) < 0.01, "normal aim again") and ok
	ok = _check((gb.active.get_node("Top/Shell") as MeshInstance3D).material_overlay == null, "no overlay left") and ok
	_free(t)
	return ok


func test_ice_turns_the_chisel_away_until_it_melts() -> bool:
	var t := _tools("buz_kabuk", {"shell": "buz_kabuk", "dusty": false, "grams": 110, "memory": ""})
	var gb := t.gb
	var ok := _check(gb.active.has_node("Ice") and _seated(gb), "ice rests in the ring")
	gb.press_hit(true)
	ok = _check(gb.hit_index == 0 and gb.integrity == 100 and said.size() == 1, "no blow through the ice") and ok
	t.choose("brush")
	_touch(t, GeodeBench.FRONT)
	_work(t, 1.0)
	ok = _check(gb.covered(ShellCover.ICE) > 0.99, "the brush does not melt") and ok
	t.choose("heat_gun")
	_sweep(t, 0.7)
	ok = _check(gb.cover_of(gb.active) == null and not gb.active.has_node("Ice"), "ice left %.2f" % gb.covered(ShellCover.ICE)) and ok
	ok = _check(_seated(gb), "the rock settled in the ring") and ok
	t.choose("hammer")
	ok = _check(_split(gb) == gb.max_hits and gb.state == GeodeBench.State.DIGGING, "opens like any other") and ok
	_free(t)
	return ok


func test_listener_finds_the_hidden_vein_and_the_drill_helps() -> bool:
	var t := _tools("demir_murdum")
	var gb := t.gb
	t.choose("probe")
	_touch(t, gb._miss_dir())
	_work(t, 1.5)
	var ok := _check(not gb.active.has_meta("found"), "nothing on the plain side")
	_touch(t, gb.sweet_dir())
	_work(t, 1.0)
	ok = _check(gb.active.has_meta("found") and gb.active.find_child("ChalkRing", true, false) != null, "chalk ring") and ok
	t.choose("drill")
	_touch(t, gb._miss_dir())
	_work(t, 3.0)
	ok = _check(gb.hit_index == 0, "no hole in the thick side") and ok
	_touch(t, gb.sweet_dir())
	_work(t, 1.7)
	var bored := gb.split.share()
	ok = _check(gb.split.started and bored > 0.3 and gb.state == GeodeBench.State.CRACKING and gb.integrity == 100, "a third of the way, no damage (%.2f)" % bored) and ok
	_touch(t, gb.sweet_dir())
	_work(t, 2.0)
	ok = _check(gb.split.share() == bored, "once per geode") and ok
	t.choose("hammer")
	ok = _check(gb.split.tool_key() == "drilled" and _split(gb) == 4 and gb.state == GeodeBench.State.DIGGING, "four blows finish it") and ok
	_free(t)
	return ok


func test_memory_stone_opens_only_to_the_fork() -> bool:
	var info := {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": "su_canlari"}
	var t := _tools("ani_tasi", info)
	var gb := t.gb
	var opened: Array = []
	var taken: Array = []
	var stones: Array = []
	gb.memory_opened.connect(func(id: String, _p: Vector3) -> void: opened.append(id))
	gb.memory_taken.connect(func(id: String) -> void: taken.append(id))
	gb.mineral_collected.connect(func(id: String, _s: String, _r: String, _i: int, _q: String, _m: float) -> void: stones.append(id))
	gb.press_hit(true)
	var ok := _check(gb.hit_index == 0 and gb.integrity == 100 and gb.state == GeodeBench.State.IDLE, "it is never struck")
	t.choose("fork")
	for k in BenchTools.NOTES:
		var r: float = gb.active.get_meta("radius")
		var x := (t.target_tone - 0.5) * 1.7 * r
		var y := sqrt(maxf(0.0, r * r * 0.6 - x * x))
		_touch(t, Vector3(x, y * 0.5, y))
		# aim by tone, not by point: the shell is uneven
		t.tone = t.target_tone
		_work(t, 1.2)
		if gb.state != GeodeBench.State.IDLE:
			break
	ok = _check(opened == ["su_canlari"] and gb.state == GeodeBench.State.REVEALED, "opened %s state %d" % [opened, gb.state]) and ok
	ok = _check(gb.specimen != null and gb.specimen.name == "MemoryCrystal", "a crystal inside") and ok
	gb.press()
	ok = _check(taken == ["su_canlari"] and stones.is_empty() and gb.state == GeodeBench.State.IDLE, "taken as a memory, not as a stone") and ok
	_free(t)
	return ok


func test_bench_empties_and_fills_from_the_bin() -> bool:
	var pile := [{"shell": "standart_gri", "dusty": false, "grams": 90, "memory": ""}, {"shell": "kumtasi_kehribar", "dusty": true, "grams": 130, "memory": ""}]
	var gb: GeodeBench = Bench.new()._bench(7)
	for g in [gb.active] + gb.queue:
		gb._dispose(g)
	gb.active = null
	gb.queue.clear()
	gb.supply = func() -> Dictionary: return pile.pop_front() if not pile.is_empty() else {}
	gb.refill()
	var ok := _check(gb.shell == "standart_gri" and gb.queue.size() == 1 and pile.is_empty(), "two geodes came out")
	ok = _check(gb.info_of(gb.active)["grams"] == 90 and gb.info_of(gb.queue[0])["grams"] == 130, "both are what the bin gave") and ok
	_split(gb)
	for i in 3:
		gb.press()
	ok = _check(gb.state == GeodeBench.State.IDLE and gb.shell == "kumtasi_kehribar" and gb.queue.is_empty(), "the next one came up") and ok
	var full := [0]
	gb.tray_room = func() -> int: return full[0]
	_split(gb)
	for i in 3:
		gb.press()
	ok = _check(gb.state == GeodeBench.State.REVEALED, "a full tray keeps the stone here") and ok
	full[0] = 1
	gb.press()
	ok = _check(gb.active == null and gb.state == GeodeBench.State.IDLE, "the mat is bare") and ok
	var words: Array = []
	gb.said.connect(func(text: String) -> void: words.append(text))
	gb.press()
	ok = _check(words.size() == 1 and gb.state == GeodeBench.State.IDLE, "a blow on nothing only says so") and ok
	pile.append({"shell": "arduvaz_mavi", "dusty": false, "grams": 100, "memory": ""})
	gb.refill()
	ok = _check(gb.shell == "arduvaz_mavi" and gb.has_geode(), "a caught geode lands on the mat") and ok
	gb.get_parent().free()
	return ok


## A rock nobody can work yet must never block the bench.
func test_a_geode_can_be_put_aside_until_its_tool_is_there() -> bool:
	var t := _tools("buz_kabuk", {"shell": "buz_kabuk", "dusty": false, "grams": 100, "memory": ""}, ["hammer"])
	var gb := t.gb
	var ice := gb.active
	var row := gb.queue.duplicate()
	gb.supply = func() -> Dictionary: return {}            # nothing else in the bin
	gb.press_hit(true)
	var ok := _check(gb.hit_index == 0 and not gb.workable(), "ice without the heat gun")
	ok = _check(gb.set_aside(), "it can be put aside") and ok
	ok = _check(gb.active == row[0] and gb.queue[-1] == ice, "the next one lies on the mat, the ice at the end of the row") and ok
	ok = _check(_seated(gb) and absf(MeshKit.lowest_y(ice) - gb.bench_y) < 0.004, "both lie on something") and ok
	for i in gb.queue.size():
		ok = _check(Vector2(gb.queue[i].position.x - gb.queue_slots[i].x, gb.queue[i].position.z - gb.queue_slots[i].z).length() < 0.001, "place %d of the row" % i) and ok
	# others wait in the bin: it goes back there and a new one comes up
	var pile := [{"shell": "standart_gri", "dusty": false, "grams": 90, "memory": ""}]
	var back: Array = []
	gb.supply = func() -> Dictionary: return pile.pop_front() if not pile.is_empty() else {}
	gb.put_back = func(info: Dictionary) -> void: back.append(info)
	gb.set_active_shell("ani_tasi", {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": "su_canlari"})
	ok = _check(not gb.workable() and gb.set_aside(), "a humming stone without the fork goes aside") and ok
	ok = _check(back.size() == 1 and back[0]["memory"] == "su_canlari" and gb.queue.size() == 3 and pile.is_empty(), "back in the bin: %s" % [back]) and ok
	# what a bad blow did to a rock stays with it, in the bin too
	gb.set_active_shell("standart_gri", {"shell": "standart_gri", "dusty": false, "grams": 100, "memory": ""})
	gb.press_hit(false)
	var left := gb.integrity
	pile.append({"shell": "standart_gri", "dusty": false, "grams": 90, "memory": ""})
	ok = _check(gb.set_aside() and roundi(back[-1].get("whole", 100.0)) == left and gb.integrity == 100, "a hurt rock goes back hurt") and ok
	gb.set_active_shell("standart_gri", back[-1])
	ok = _check(gb.integrity == left and String(gb.mineral) == back[-1]["mineral"], "and comes back the same") and ok
	# once a crack runs through it, it stays
	gb.set_active_shell("standart_gri")
	gb.press_hit(true)
	ok = _check(gb.hit_index == 1 and not gb.set_aside(), "a cracked one stays") and ok
	t.set_owned(ALL)
	gb.set_active_shell("buz_kabuk", {"shell": "buz_kabuk", "dusty": false, "grams": 100, "memory": ""})
	ok = _check(gb.workable(), "with the heat gun it can be worked") and ok
	_free(t)
	return ok


## What a player does who was only told to move the fork over the stone: no
## button, no ear for the notes, only the bar and the glimmer.
func test_the_fork_sings_without_a_button() -> bool:
	var info := {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": "su_canlari"}
	var t := _tools("ani_tasi", info)
	var gb := t.gb
	t.seated = true
	gb.input_enabled = true
	t.choose("fork")
	var ok := true
	var r: float = gb.active.get_meta("radius")
	for k in BenchTools.NOTES:
		var best := -1.0
		var where := 0.0
		for i in 13:                                  # once across, watching the bar
			var x := lerpf(-0.8, 0.8, i / 12.0) * r
			_touch(t, Vector3(x, 0.5 * sqrt(r * r - x * x), sqrt(r * r - x * x)))
			t._idle = 0.0
			t.pressing = false
			t.work(0.05)
			if t.nearness > best:
				best = t.nearness
				where = x
		ok = _check(best > 0.9, "note %d never shows: %.2f" % [k, best]) and ok
		_touch(t, Vector3(where, 0.5 * sqrt(r * r - where * where), sqrt(r * r - where * where)))
		t.pressing = false
		for i in 40:                                  # and rests there
			t.work(1.0 / 30.0)
			if gb.state != GeodeBench.State.IDLE or t.notes > k:
				break
	ok = _check(gb.state == GeodeBench.State.REVEALED, "opened: state %d, %d notes" % [gb.state, t.notes]) and ok
	_free(t)
	return ok


## The humming stone lies at the back of the row or in the bin: with the fork
## it comes to the mat by itself when the player sits down.
func test_the_humming_stone_comes_to_the_mat() -> bool:
	var ok := true
	for where: String in ["row", "bin"]:
		var t := _tools("standart_gri", {"shell": "standart_gri", "dusty": false, "grams": 100, "memory": ""})
		var gb := t.gb
		var pile: Array = []
		var hums := {"shell": "ani_tasi", "dusty": false, "grams": 120, "memory": "su_canlari"}
		gb.supply = func() -> Dictionary: return {} if pile.is_empty() else pile.pop_front()
		gb.memory_waits = func() -> bool: return pile.any(func(g: Dictionary) -> bool: return g["memory"] != "")
		gb.put_back = func(g: Dictionary) -> void:
			pile.append(g)
			gb.refill(false)
		for g in gb.queue.duplicate():
			gb.queue.erase(g)
			gb._dispose(g)
		for i in gb.queue_slots.size():
			pile.append({"shell": "kumtasi_kehribar", "dusty": false, "grams": 100, "memory": ""})
		if where == "row":
			pile[-1] = hums
		gb.refill(false)
		if where == "bin":
			pile.push_front(hums)
		gb.input_enabled = false
		gb.set_input_enabled(true)
		ok = _check(gb.shell == GeodeBench.MEMORY and gb.queue.size() == gb.queue_slots.size(), "from the %s: %s on the mat" % [where, gb.shell]) and ok
		_free(t)
	return ok
