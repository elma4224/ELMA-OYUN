extends RefCounted
## A geode's way over the work mat (GeodeBench): split (SplitWork), dug out and
## cleaned (FineWork), put on the tray. Runs headless in instant mode: every step
## finishes at once, so states, signals, scores and resting poses can be checked
## without waiting for animations. The hand's own work with a real mouse is
## played by the robot (tools/balance/bench_hand.gd).

const TOLERANCE := 0.001
const BENCH_Y := 0.9
const MAT_Y := 0.912
const SLOT := Vector3(-0.04, 0.0, 0.03)
const QUEUE := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]
## Work mat footprint (x, z) as placed in the workshop.
const MAT_RECT := Rect2(-0.38, -0.16, 0.72, 0.44)
const SHELL_HITS := {"standart_gri": 4, "kumtasi_kehribar": 5, "arduvaz_mavi": 5, "demir_murdum": 6, "buz_kabuk": 4}


func _bench(seed_value := 7, shell_id := "") -> GeodeBench:
	KeyMap.apply()
	var root := Node3D.new()
	root.name = "TestRoom"
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var hammer := BenchProps.hammer()
	root.add_child(hammer)
	hammer.position = Vector3(0.53, 0.0, 0.12)
	hammer.rotation_degrees.y = -60.0
	MeshKit.rest_on(hammer, BENCH_Y)
	var chisel := BenchProps.chisel()
	root.add_child(chisel)
	chisel.position = Vector3(-0.29, 0.0, 0.17)
	chisel.rotation_degrees.y = 18.0
	MeshKit.rest_on(chisel, MAT_Y)
	var tray := BenchProps.sorting_tray()
	root.add_child(tray)
	tray.position = Vector3(-0.56, 0.0, -0.17)
	MeshKit.rest_on(tray, BENCH_Y)
	var gb := GeodeBench.new()
	gb.instant = true
	gb.sound_enabled = false
	root.add_child(gb)
	gb.setup(hammer, chisel, tray, MAT_Y, BENCH_Y, SLOT, QUEUE, seed_value)
	if shell_id != "":
		gb.set_active_shell(shell_id)
	return gb


func _done(gb: GeodeBench) -> void:
	gb.get_parent().free()


## Records every signal as a dictionary, in order.
func _listen(gb: GeodeBench) -> Array:
	var events: Array = []
	gb.state_changed.connect(func(s: int) -> void: events.append({"kind": "state", "state": s}))
	gb.geode_hit.connect(func(i: int, m: int, sweet: bool, gt: String, rt: String, _p: Vector3) -> void:
		events.append({"kind": "hit", "index": i, "max": m, "sweet": sweet, "shell": gt, "rarity": rt}))
	gb.geode_opened.connect(func(id: String, gt: String, rt: String, integ: int, q: String, mult: float, _p: Vector3) -> void:
		events.append({"kind": "opened", "id": id, "shell": gt, "rarity": rt, "integrity": integ, "quality": q, "mult": mult}))
	gb.mineral_collected.connect(func(id: String, gt: String, rt: String, integ: int, q: String, mult: float) -> void:
		events.append({"kind": "collected", "id": id, "shell": gt, "rarity": rt, "integrity": integ, "quality": q, "mult": mult}))
	return events


func _last(events: Array, kind: String) -> Dictionary:
	for i in range(events.size() - 1, -1, -1):
		if events[i]["kind"] == kind:
			return events[i]
	return {}


## Lowest point and x/z footprint of every mesh under `node`, in `space`'s
## coordinates (`node` must be inside `space`).
func _bounds(node: Node3D, space: Node3D) -> AABB:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != space:
		xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var box := AABB()
	var first := true
	var stack: Array = [[node, xf]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		for ch in (item[0] as Node).get_children():
			if ch is Node3D:
				stack.append([ch, (item[1] as Transform3D) * (ch as Node3D).transform])
		var mi := item[0] as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = (item[1] as Transform3D) * v
				if first:
					box = AABB(p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(p)
	return box


func _specimens(n: Node) -> int:
	var count := 1 if n.name.begins_with("Specimen_") else 0
	for ch in n.get_children():
		count += _specimens(ch)
	return count


## World point on the active geode's shell in direction `dir` from its centre.
func _shell_point(gb: GeodeBench, dir: Vector3) -> Vector3:
	var r: float = gb.active.get_meta("radius")
	return gb.active.transform * (dir.normalized() * r)


## Good blows until the shell is open.
func _split(gb: GeodeBench) -> void:
	for i in 24:
		if not gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING]:
			return
		gb.press()


func test_full_cycle_runs_states_and_signals_in_order() -> bool:
	var gb := _bench(7, "standart_gri")
	var events := _listen(gb)
	var states := [gb.state]
	for i in 7:
		gb.press()
		states.append(gb.state)
	var S := GeodeBench.State
	var ok := states == [S.IDLE, S.CRACKING, S.CRACKING, S.CRACKING, S.DIGGING, S.CLEANING, S.REVEALED, S.IDLE]
	if not ok:
		push_error("states %s" % [states])
	var opened := _last(events, "opened")
	var id: String = opened.get("id", "")
	var tier: String = opened.get("rarity", "")
	ok = ok and Minerals.ids().has(StringName(id)) and tier == Minerals.rarity_tier(StringName(id))
	var order: Array = []
	for e in events:
		match e["kind"]:
			"state":
				order.append("state:%d" % e["state"])
			"hit":
				order.append("hit:%d/%d:%s:%s:%s" % [e["index"], e["max"], e["sweet"], e["shell"], e["rarity"]])
			"opened", "collected":
				order.append("%s:%s:%s:%s:%d:%s:%.2f" % [e["kind"], e["id"], e["shell"], e["rarity"], e["integrity"], e["quality"], e["mult"]])
	var tail := ":%s:standart_gri:%s:100:kusursuz:1.20" % [id, tier]
	var hit := ":true:standart_gri:" + tier
	var want := [
		"state:%d" % S.CRACKING, "hit:1/4" + hit, "hit:2/4" + hit, "hit:3/4" + hit, "hit:4/4" + hit,
		"state:%d" % S.OPENING, "opened" + tail, "state:%d" % S.DIGGING, "state:%d" % S.CLEANING, "state:%d" % S.REVEALED,
		"state:%d" % S.COLLECTING, "collected" + tail, "state:%d" % S.IDLE]
	if order != want:
		push_error("signal order %s, expected %s" % [order, want])
		ok = false
	_done(gb)
	return ok


func test_each_shell_opens_in_its_own_blows_with_a_stone_from_its_pool() -> bool:
	var ok := true
	var gb := _bench(11)
	for shell_id: String in GeodeBench.SHELLS:
		var want: int = SHELL_HITS[shell_id]
		ok = ok and int(GeodeBench.SHELLS[shell_id]["max_hits"]) == want and SplitWork.blows(shell_id) == want
		var pool: Dictionary = GeodeBench.SHELLS[shell_id]["pool"]
		var total := 0
		for id in pool:
			total += int(pool[id])
		ok = ok and total == 100
		for rep in 8:
			gb.set_active_shell(shell_id)
			for i in want - 1:
				gb.press()
			if gb.state != GeodeBench.State.CRACKING:
				push_error("%s opened early" % shell_id)
				ok = false
			gb.press()
			if gb.state != GeodeBench.State.DIGGING or gb.hit_index != want:
				push_error("%s did not open on blow %d" % [shell_id, want])
				ok = false
			if not pool.has(gb.mineral) or _specimens(gb) != 1:
				push_error("%s gave %s (%d stones)" % [shell_id, gb.mineral, _specimens(gb)])
				ok = false
			for i in 3:
				gb.press()
			ok = ok and gb.state == GeodeBench.State.IDLE
	_done(gb)
	return ok


func test_good_work_keeps_the_stone_flawless() -> bool:
	var ok := true
	var gb := _bench(5)
	var events := _listen(gb)
	for shell_id: String in GeodeBench.SHELLS:
		gb.set_active_shell(shell_id)
		for i in SHELL_HITS[shell_id] + 3:
			ok = ok and gb.integrity == 100
			gb.press()
		var opened := _last(events, "opened")
		var got := _last(events, "collected")
		for e: Dictionary in [opened, got]:
			if e.get("integrity") != 100 or e.get("quality") != "kusursuz" or not is_equal_approx(e.get("mult", 0.0), 1.2) or e.get("shell") != shell_id:
				push_error("%s: %s" % [shell_id, e])
				ok = false
	for e: Dictionary in events:
		if e["kind"] == "hit" and not e["sweet"]:
			ok = false
	_done(gb)
	return ok


## What a blow does: where it lands and how hard it is both count.
func test_a_blow_is_judged_by_its_place_and_its_force() -> bool:
	var ok := true
	for shell_id: String in GeodeBench.SHELLS:
		var gb := _bench(3, shell_id)
		var s := gb.split
		var b := s.band()
		var fine := s.good_force()
		ok = ok and b.x >= 0.1 and b.y <= 1.0 and b.y - b.x >= 0.10
		# far from the weak place: nothing cracks, the stone inside suffers
		var off := s.judge(gb._miss_dir(), fine)
		ok = ok and off["place"] == "off" and off["run"] == 0.0 and off["hurt"] > 0.0
		# too light: it bounces off, no harm and no gain
		var soft := s.judge(gb.sweet_dir(), b.x - 0.06)
		ok = ok and soft["feel"] == "soft" and soft["run"] == 0.0 and soft["hurt"] == 0.0
		var good := s.judge(gb.sweet_dir(), fine)
		ok = ok and good["place"] == "good" and good["feel"] == "good" and is_equal_approx(good["run"], s.run_length()) and good["hurt"] == 0.0
		if b.y < 0.94:                       # too hard: the crack runs, but it is felt inside
			var hard := s.judge(gb.sweet_dir(), 1.0)
			ok = ok and hard["feel"] == "hard" and hard["run"] > good["run"] and hard["hurt"] >= 4.0 and hard["hurt"] <= 12.0
		if not ok:
			push_error("%s: off %s, soft %s, good %s" % [shell_id, off, soft, good])
		# the crack is there: from now on its ends count
		gb.press()
		ok = ok and s.started and s.share() > 0.1 and s.share() < 0.5
		for side: int in [-1, 1]:
			var v := s.judge(s.end_dir(side), fine)
			ok = ok and v["place"] == "good" and v["end"] == side
			var beside := s.judge(Basis(Vector3.UP, -side * deg_to_rad(20.0)) * s.end_dir(side), fine)
			ok = ok and beside["place"] == "weak" and beside["run"] < v["run"] and beside["hurt"] > 0.0
			var high := s.judge((s.end_dir(side) + Vector3(0, 0.9, 0)).normalized(), fine)
			ok = ok and high["place"] == "off"
		_done(gb)
		if not ok:
			push_error("%s is judged wrongly" % shell_id)
			return false
	return ok


func test_bad_blows_spoil_the_stone_but_never_lock_the_game() -> bool:
	var ok := true
	for shell_id: String in GeodeBench.SHELLS:
		var gb := _bench(3, shell_id)
		var events := _listen(gb)
		var last := gb.integrity
		for i in 14:                         # a stubborn player
			gb.press_hit(false)
			ok = ok and gb.integrity <= last and gb.integrity >= 0 and gb.hit_index == 0
			last = gb.integrity
		ok = ok and gb.integrity <= 5 and gb.state == GeodeBench.State.IDLE and not gb.split.started
		_split(gb)
		var opened := _last(events, "opened")
		if gb.state != GeodeBench.State.DIGGING or opened.get("quality") != "kirik" or not is_equal_approx(opened.get("mult", 0.0), 0.25):
			push_error("%s after bad blows: %s" % [shell_id, opened])
			ok = false
		_done(gb)
	# one bad blow, then good ones: still a clean stone
	var gb2 := _bench(4, "kumtasi_kehribar")
	var ev2 := _listen(gb2)
	gb2.press_hit(false)
	ok = ok and gb2.hit_index == 0 and gb2.integrity < 100 and gb2.integrity >= 88
	_split(gb2)
	var o2 := _last(ev2, "opened")
	ok = ok and o2.get("quality") in ["temiz", "kusursuz"] and int(o2.get("integrity")) == gb2.integrity
	_done(gb2)
	# a click is judged by where it lands
	var gb4 := _bench(8, "standart_gri")
	var ev4 := _listen(gb4)
	gb4.press_at(_shell_point(gb4, gb4._miss_dir()))
	ok = ok and _last(ev4, "hit").get("sweet") == false and gb4.integrity < 100
	gb4.press_at(_shell_point(gb4, gb4.sweet_dir()))
	ok = ok and _last(ev4, "hit").get("sweet") == true and gb4.hit_index == 1
	_done(gb4)
	return ok


func test_quality_follows_what_is_left_of_the_stone() -> bool:
	var want := {100: "kusursuz", 95: "kusursuz", 94: "temiz", 70: "temiz", 69: "catlak", 40: "catlak", 39: "kirik", 0: "kirik"}
	for n: int in want:
		if GeodeBench.quality_for(n)[0] != want[n]:
			push_error("%d gives %s" % [n, GeodeBench.quality_for(n)])
			return false
	for q: Array in GeodeBench.QUALITY:           # the shop pays the same shares
		if not is_equal_approx(float(Economy.QUALITY_MULT[q[1]]), float(q[2])):
			push_error("%s is worth %s here and %s in the shop" % [q[1], q[2], Economy.QUALITY_MULT[q[1]]])
			return false
	return true


## The hollow sound leads to the weak place from anywhere round the stone.
func test_tapping_leads_to_the_weak_place() -> bool:
	var ok := true
	for shell_id: String in GeodeBench.SHELLS:
		for seed_value: int in [2, 5]:
			var gb := _bench(seed_value, shell_id)
			var s := gb.split
			var sweet := gb.sweet_dir()
			var axis := sweet.cross(Vector3.UP).normalized()
			var last := 2.0
			for deg: int in [0, 8, 20, 35, 50, 65, 100]:
				var near := s.tap(sweet.rotated(axis, deg_to_rad(deg)))
				ok = ok and near < last + 0.0001
				last = near
			ok = ok and last == 0.0 and gb.active.has_meta("found")            # the first tap was right on it
			ok = ok and gb.integrity == 100 and gb.hit_index == 0 and gb.state == GeodeBench.State.IDLE
			_done(gb)
			var gb2 := _bench(seed_value, shell_id)
			gb2.split.tap(sweet.rotated(axis, deg_to_rad(40.0)))
			ok = ok and not gb2.active.has_meta("found")
			_done(gb2)
	return ok


func test_slate_wants_the_end_that_glints() -> bool:
	var ok := true
	var ends := {}
	for seed_value: int in [1, 9, 21, 33]:
		var gb := _bench(seed_value, "arduvaz_mavi")
		for i in SHELL_HITS["arduvaz_mavi"] - 1:
			gb.press()
			var s := gb.split
			ok = ok and s.good_end in [-1, 1]
			ends[s.good_end] = true
			var good := s.judge(s.end_dir(s.good_end), s.good_force())
			var other := s.judge(s.end_dir(-s.good_end), s.good_force())
			ok = ok and good["run"] > other["run"] * 1.8 and s.next_dir().is_equal_approx(s.end_dir(s.good_end))
			ok = ok and (gb.active.get_node_or_null("Top/SweetSpot") != null or gb.active.get_node_or_null("Bottom/SweetSpot") != null)
		_done(gb)
	ok = ok and ends.size() == 2
	# the other shells keep the place that was found
	for shell_id: String in ["standart_gri", "kumtasi_kehribar", "demir_murdum"]:
		var gb := _bench(2, shell_id)
		var before := gb.sweet_dir()
		gb.press()
		ok = ok and gb.sweet_dir().is_equal_approx(before) and gb.split.good_end == 0
		_done(gb)
	return ok


func test_right_tools_make_the_shells_easier() -> bool:
	var ok := true
	for pair: Array in [["kumtasi_kehribar", "mallet"], ["arduvaz_mavi", "wedge"], ["demir_murdum", "drilled"]]:
		var bands: Dictionary = SplitWork.BANDS[pair[0]]
		var plain: Vector2 = bands["hammer"]
		var better: Vector2 = bands[pair[1]]
		ok = ok and better.y - better.x > (plain.y - plain.x) * 1.4
	return ok


func test_glow_in_the_crack_matches_the_stone() -> bool:
	var ok := true
	var seen := {}
	for shell_id: String in GeodeBench.SHELLS:
		for seed_value in range(1, 9):
			var gb := _bench(seed_value, shell_id)
			var hint := gb.split.get_node("Hint") as MeshInstance3D
			ok = ok and not hint.visible
			for i in int(SHELL_HITS[shell_id]) - 1:
				gb.press()
			var id := gb.mineral
			var glow := hint.material_override as StandardMaterial3D
			if not hint.visible or not glow.emission.is_equal_approx(Minerals.hint_color(id)) or glow.emission_energy_multiplier > 0.9:
				push_error("%s seed %d: glow %s does not match %s" % [shell_id, seed_value, glow.emission, id])
				ok = false
			gb.press()
			ok = ok and not hint.visible and gb.mineral == id
			seen[id] = true
			_done(gb)
	# the glow is the stone's own tone: that hue is on its model
	for id: StringName in Minerals.ids():
		var near := _hue_share(id, Minerals.hint_color(id))
		if near < 0.02:
			push_error("%s: only %.3f of its picture has the hue of its glow" % [id, near])
			ok = false
	return ok and seen.size() >= 6


## How much of a crystal's colour picture has about the hue of `tone` (a grey
## tone looks for grey).
func _hue_share(id: StringName, tone: Color) -> float:
	var img := Image.new()
	for s in GeodeModels.mineral_mesh(id).get_surface_count():
		var m := GeodeModels.mineral_mesh(id).surface_get_material(s) as BaseMaterial3D
		if not String(m.resource_name).ends_with("_host"):
			img = m.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	var hit := 0
	var n := 0
	for y in range(4, img.get_height(), 16):
		for x in range(4, img.get_width(), 16):
			var c := img.get_pixel(x, y)
			n += 1
			if tone.s < 0.18:
				hit += 1 if c.s < 0.35 and c.v > 0.3 else 0
			elif c.s > 0.12 and absf(wrapf(c.h - tone.h, -0.5, 0.5)) < 0.07:
				hit += 1
	return float(hit) / n


func test_spam_presses_never_break_the_cycle() -> bool:
	var gb := _bench(3)
	var hammer_rest := gb.hammer.transform
	var chisel_rest := gb.chisel.transform
	var collected := [0]
	gb.mineral_collected.connect(func(_i: String, _g: String, _r: String, _n: int, _q: String, _m: float) -> void: collected[0] += 1)
	# presses during a running animation fold into one queued press
	gb._begin()
	for i in 10:
		gb.press()
	var ok := gb.state == GeodeBench.State.IDLE and gb.is_busy() and gb.has_pending()
	gb._end()
	ok = ok and gb.state == GeodeBench.State.CRACKING and gb.hit_index == 1 and not gb.is_busy() and not gb.has_pending()
	# a long run of presses: always at most one stone, tools back home, geodes seated
	var parts := gb.get_child_count()
	for i in 119:
		if i % 3 == 0:
			gb.press_hit(false)
		else:
			gb.press()
		if _specimens(gb) > 1:
			push_error("press %d: %d stones at once" % [i, _specimens(gb)])
			ok = false
		ok = ok and gb.hammer.transform.is_equal_approx(hammer_rest) and gb.chisel.transform.is_equal_approx(chisel_rest)
		ok = ok and gb.queue.size() == 3 and gb.get_child_count() == parts
		if gb.state == GeodeBench.State.IDLE:
			var low := _bounds(gb.active, gb).position.y
			# it stands in the turntable's ring, a little over the plate
			ok = ok and low >= gb.surface_y + GeodeBench.PLATE_TOP - TOLERANCE and low < gb.surface_y + GeodeBench.RING_TOP
			for q in gb.queue:
				ok = ok and absf(_bounds(q, gb).position.y - BENCH_Y) < TOLERANCE
	if not ok:
		push_error("children %d of %d, lowest %.4f over %.4f" % [gb.get_child_count(), parts, _bounds(gb.active, gb).position.y, gb.surface_y])
	ok = ok and collected[0] >= 8
	_done(gb)
	return ok


func test_the_lid_lies_on_the_mat_and_the_stone_stands_in_the_lower_half() -> bool:
	var ok := true
	for shell_id: String in GeodeBench.SHELLS:
		for seed_value: int in [2, 11, 23]:
			var gb := _bench(seed_value, shell_id)
			_split(gb)
			ok = ok and gb.state == GeodeBench.State.DIGGING
			var bowl := gb.active.get_node("Bottom") as Node3D
			var lid := gb.active.get_node("Top") as Node3D
			for h: Node3D in [bowl, lid]:
				var box := _bounds(h, gb)
				var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				if box.position.y < gb.surface_y - TOLERANCE or not MAT_RECT.encloses(foot):
					push_error("%s seed %d: %s at y %.4f, footprint %s" % [shell_id, seed_value, h.name, box.position.y, foot])
					ok = false
			# the bowl stays on the turntable, the lid lies on its back beside it
			var there := _bounds(lid, gb)
			ok = ok and _bounds(bowl, gb).end.x < there.position.x + 0.004 and there.position.y < gb.surface_y + TOLERANCE
			ok = ok and (lid.global_transform.basis * Vector3.UP).y < -0.9
			ok = ok and gb.specimen.get_parent() == bowl and gb.specimen.visible
			_done(gb)
	return ok


func test_shells_are_told_apart_by_colour_and_pattern() -> bool:
	var ok := true
	var looks: Array = []
	for shell_id in GeodeBench.SHELLS:
		var d: Dictionary = GeodeBench.SHELLS[shell_id]
		looks.append([d["outer"], d["rim"] if d["pattern"] == "seam" else d["pattern_col"], d["pattern"]])
		var gb := _bench(12, shell_id)
		var g := gb.active
		# both halves are the shell's own Blender model, its look baked in
		ok = ok and _is_shell(g, shell_id)
		var albedo := _albedo(g.get_node("Bottom/Shell"))
		ok = ok and _has_texel(albedo, d["outer"], 0.09) and _has_texel(albedo, d["inner"], 0.09)
		# the pattern (seam lip, amber veins, pale specks, red vein) is in the texture
		var pattern: Color = d["rim"] if d["pattern"] == "seam" else d["pattern_col"]
		if not _has_texel(albedo, pattern, 0.1):
			push_error("%s: pattern missing" % shell_id)
			ok = false
		# geodes waiting in the queue already show their own shell
		for q in gb.queue:
			ok = ok and _is_shell(q, q.get_meta("shell"))
		_done(gb)
	# another body colour, or (the frosted grey rock) a clearly other pattern
	for i in looks.size():
		for j in range(i + 1, looks.size()):
			var apart := _far(looks[i][0], looks[j][0]) > 0.1
			ok = ok and (apart or (looks[i][2] != looks[j][2] and _far(looks[i][1], looks[j][1]) > 0.3))
	return ok


func _far(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _is_shell(g: Node3D, shell_id: String) -> bool:
	var low := g.get_node_or_null("Bottom/Shell") as MeshInstance3D
	var up := g.get_node_or_null("Top/Shell") as MeshInstance3D
	var ok := low != null and up != null
	ok = ok and low.mesh == GeodeModels.shell_mesh(shell_id, GeodeModels.LOWER)
	ok = ok and up.mesh == GeodeModels.shell_mesh(shell_id, GeodeModels.UPPER)
	ok = ok and low.material_override == null and up.material_override == null
	if not ok:
		push_error("%s: not its Blender shell" % shell_id)
	return ok


func _albedo(n: Node) -> Image:
	var m := (n as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
	var img := m.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	return img


## Any texel of `img` (sampled on a grid) within `tol` of `col`.
func _has_texel(img: Image, col: Color, tol: float) -> bool:
	for y in range(0, img.get_height(), 4):
		for x in range(0, img.get_width(), 4):
			var c := img.get_pixel(x, y)
			if Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length() < tol:
				return true
	return false


func test_queue_follows_the_shell_and_pool_weights() -> bool:
	var gb := _bench(19)
	var counts := {}
	var n := 20000
	for i in n:
		var id: String = gb._roll_shell()
		counts[id] = counts.get(id, 0) + 1
	var ok := true
	for id in GeodeBench.SHELLS:
		var want := float(GeodeBench.SHELLS[id]["weight"]) / 100.0
		ok = ok and absf(float(counts.get(id, 0)) / n - want) < 0.015
	var pool: Dictionary = GeodeBench.SHELLS["demir_murdum"]["pool"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var got := {}
	for i in n:
		var m := GeodeBench.roll_pool(pool, rng)
		got[m] = got.get(m, 0) + 1
	for m in pool:
		ok = ok and absf(float(got.get(m, 0)) / n - float(pool[m]) / 100.0) < 0.015
	ok = ok and got.size() == pool.size()
	_done(gb)
	return ok


func test_worn_stones_look_worn() -> bool:
	var ok := true
	for look: Array in [["catlak", 1.0, 0.18], ["kirik", 1.0, 0.32], ["temiz", 0.3, 0.30]]:
		var sp := Minerals.specimen(&"amethyst", 0.04)
		GeodeBench.apply_quality(sp, look[0], look[1])
		var mi := sp.get_node("Stone") as MeshInstance3D
		ok = ok and sp.get_meta("quality") == look[0]
		for s in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
			var now := mi.get_surface_override_material(s) as BaseMaterial3D
			if base == null:
				continue
			# the baked maps stay; the mean roughness rises
			var mean := GeodeModels.rough_mean(base)
			ok = ok and now != null and now.albedo_texture == base.albedo_texture and now.roughness_texture == base.roughness_texture and now.normal_texture == base.normal_texture
			ok = ok and absf(now.roughness * mean - minf(1.0, base.roughness * mean + float(look[2]))) < 0.001
		sp.free()
	# a flawless or a clean stone keeps its own look
	for q: String in ["kusursuz", "temiz"]:
		var sp := Minerals.specimen(&"amethyst", 0.04)
		GeodeBench.apply_quality(sp, q)
		ok = ok and (sp.get_node("Stone") as MeshInstance3D).get_surface_override_material(0) == null
		sp.free()
	return ok


func test_placeholder_sounds_build_and_stay_silent_when_off() -> bool:
	var ok := true
	var streams: Array = [GeodeSfx.split_stream(), GeodeSfx.sweet_stream(), GeodeSfx.miss_stream(), GeodeSfx.probe_stream()]
	for tier in ["common", "uncommon", "rare", "very_rare"]:
		streams.append(GeodeSfx.chime_stream(tier))
	for s in streams:
		ok = ok and s is AudioStreamWAV and (s as AudioStreamWAV).data.size() > 1000
	# the miss is shorter and lower than the sweet blow
	ok = ok and GeodeSfx.miss_stream().data.size() < GeodeSfx.sweet_stream().data.size()
	var sfx := GeodeSfx.new()
	sfx.enabled = false
	sfx.play_strike(true)
	sfx.play_strike(false)
	sfx.play_probe()
	sfx.play_split()
	sfx.play_chime("rare")
	sfx.free()
	return ok


func _dot_colour(gb: GeodeBench) -> Color:
	return ((gb.split._dots[-1] as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray)[0]


## Thirty places before the first crack and thirty after it: every one leaves
## its dot, and the dots turn orange toward the place for the next blow.
## The crack is drawn apart from the shell: it has to go with the geode when it
## is turned, shakes after a blow or squashes.
func test_the_crack_turns_with_the_geode() -> bool:
	var ok := true
	for shell_id: String in ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum", "buz_kabuk"]:
		var gb := _bench(3, shell_id)
		gb.split.drive(1.2, 0, Vector3(0.3, 0.0, 1.0).normalized())
		gb.split.settle()
		ok = _check(gb.split.started and gb.split._gap.visible, "%s: there is no crack" % shell_id) and ok
		for by: float in [0.4, -1.7, 2.6]:
			gb.turn(by)
			for mi: MeshInstance3D in [gb.split._edge, gb.split._gap, gb.split._glow]:
				ok = _check(mi.global_transform.is_equal_approx(gb.active.global_transform), "%s: %s stays behind when the geode is turned by %.1f" % [shell_id, mi.name, by]) and ok
		gb.instant = false
		gb.kick(1.0, true)
		gb._process(0.02)
		ok = _check(gb.split._gap.global_transform.is_equal_approx(gb.active.global_transform), "%s: the crack does not shake with the geode" % shell_id) and ok
		_done(gb)
	return ok


func test_listening_leaves_a_dot_before_and_after_the_first_crack() -> bool:
	var ok := true
	for shell_id: String in ["standart_gri", "arduvaz_mavi"]:
		var gb := _bench(3, shell_id)
		var s := gb.split
		for cracked: bool in [false, true]:
			if cracked:
				s.strike(s.next_dir(), s.good_force())
				ok = _check(s.started and s.share() < 0.9, "no first crack") and ok
				ok = _check(s._dots.is_empty(), "the old dots still point at the old place") and ok
			gb.instant = false
			for i in 30:
				var before: Node3D = s._dots[-1] if not s._dots.is_empty() else null
				s.tap(Vector3(cos(TAU * i / 30.0), 0.2 * sin(i * 1.7), sin(TAU * i / 30.0)).normalized())
				ok = _check(s._dots.size() == mini(i + 1, SplitWork.DOTS) and s._dots[-1] != before and is_instance_valid(s._dots[-1]), "tap %d left no dot (crack: %s)" % [i + 1, cracked]) and ok
			var goal := s.next_dir()
			var axis := goal.cross(Vector3.UP).normalized()
			var last := 9.0
			for deg: int in [0, 25, 50, 75]:
				s.tap(goal.rotated(axis, deg_to_rad(deg)))
				var c := _dot_colour(gb)
				ok = _check(c.r - c.b < last, "%d degrees off is as orange as nearer (crack: %s)" % [deg, cracked]) and ok
				last = c.r - c.b
			gb.instant = true
		ok = _check(gb.integrity == 100 and s.taps == 68, "listening costs something") and ok
		_done(gb)
	return ok


## Q while the crystal lies in the hand: the player stays, and is told why.
func test_nobody_gets_up_with_the_crystal_in_the_hand() -> bool:
	var gb := _bench(7, "standart_gri")
	_split(gb)
	var q := InputMap.action_get_events("leave_bench")[0].duplicate() as InputEventKey
	q.pressed = true
	var said: Array[String] = []
	gb.said.connect(func(s: String) -> void: said.append(s))
	var ok := _check(gb.state == GeodeBench.State.DIGGING and not gb.takes_key(q) and said.is_empty(), "digging, Q belongs to the player: %s" % [said])
	gb.press()
	ok = _check(gb.state == GeodeBench.State.CLEANING and gb.takes_key(q), "cleaning, Q gets the player up") and ok
	ok = _check(said.size() == 1 and said[0].contains(KeyMap.name_of("interact")), "said: %s" % [said]) and ok
	_done(gb)
	return ok


## The crystal goes to the tray while the bottle still sprays: at the next stone
## every tool can be taken as before.
func test_a_spray_cut_short_leaves_the_tools_free() -> bool:
	var gb := _bench(7, "standart_gri")
	_split(gb)
	gb.press()
	var f := gb.fine
	f.spray()
	f.step(0.05)
	var ok := _check(f.held == "spray" and f._spray >= 0.0, "the bottle is not in the hand")
	gb.collect()
	gb.set_active_shell("arduvaz_mavi")
	_split(gb)
	ok = _check(gb.state == GeodeBench.State.DIGGING and f.stage == FineWork.Stage.DIG, "the next stone is not being dug at") and ok
	f.choose("tongs")
	ok = _check(f.held == "tongs", "the tongs stay on their stand, the hand has '%s'" % f.held) and ok
	var one := InputEventKey.new()
	one.physical_keycode = KEY_1
	one.pressed = true
	f.handle(one)
	ok = _check(f.held == "scraper", "1 takes '%s'" % f.held) and ok
	_done(gb)
	return ok


## With a full tray nobody may be caught at the bench: the crystal goes back into
## its rock, the player gets up, and it lies in the hand again afterwards.
func test_a_full_tray_lets_the_player_get_up() -> bool:
	var gb := _bench(7, "standart_gri")
	var free := [0]
	gb.tray_room = func() -> int: return free[0]
	_split(gb)
	gb.press()
	var f := gb.fine
	var q := InputMap.action_get_events("leave_bench")[0].duplicate() as InputEventKey
	q.pressed = true
	var said: Array[String] = []
	gb.said.connect(func(s: String) -> void: said.append(s))
	var in_hand := f.stone.transform.origin
	gb.collect()
	var ok := _check(gb.state == GeodeBench.State.CLEANING and said.size() == 1 and said[0].begins_with("Tepsi dolu"), "a full tray took the crystal: %s" % [said])
	ok = _check(not gb.takes_key(q), "Q does not reach the player, the bench has them caught") and ok
	gb.set_input_enabled(false)
	for i in 4: f.step(0.05)
	ok = _check(f.laid and f.held == "" and f.stone.transform.origin.distance_to(in_hand) > 0.05, "the crystal still hangs in the air") and ok
	ok = _check(f.stone.transform.origin.distance_to(f._from.origin) < 0.001, "it is not in its rock") and ok
	free[0] = 2
	gb.set_input_enabled(true)
	for i in 30: f.step(0.05)
	ok = _check(not f.laid and f.held == "toothbrush" and f.stone.transform.origin.distance_to(in_hand) < 0.01, "the crystal did not come back into the hand") and ok
	ok = _check(gb.takes_key(q), "with room on the tray Q asks for the crystal first") and ok
	gb.collect()
	ok = _check(gb.state != GeodeBench.State.CLEANING, "it does not go to the tray") and ok
	_done(gb)
	return ok


## "Take the tongs" is said when the crystal really comes, not while the tongs
## still creak on it.
func test_the_tongs_are_called_for_when_the_crystal_comes_out() -> bool:
	var ok := true
	for steps: Array in [[0.40, 0.60, 0.72, 0.78], [0.40, 0.60, 0.72, 0.78, 0.82]]:
		var gb := _bench(7, "standart_gri")
		_split(gb)
		var f := gb.fine
		ok = _check(gb.state == GeodeBench.State.DIGGING and f.stage == FineWork.Stage.DIG, "the stone is not in the sand") and ok
		var said: Array[String] = []
		gb.said.connect(func(s: String) -> void: said.append(s))
		_pour(f, gb)
		ok = _check(f.freedom() < 0.2, "nothing holds the crystal") and ok
		var whole := gb.integrity
		for free: float in steps:
			ok = _check(said.is_empty(), "too early, before %.2f: %s" % [free, said]) and ok
			f.fill._free = free
			f._step_dig(0.016)
		var easy: bool = steps[-1] >= FineWork.EASY
		ok = _check(said.size() == int(easy), "at %.2f: %s" % [steps[-1], said]) and ok
		said.clear()
		f.held = "tongs"
		f._clamped = true
		for p: float in [0.35, 0.60, 0.85, 1.0]:
			f._pull = p if f._clamped else 0.0
			f._step_dig(0.016)
		ok = _check(gb.integrity == whole, "pulling hurt the crystal: %d, it was %d" % [gb.integrity, whole]) and ok
		if easy:
			ok = _check(f.stage != FineWork.Stage.DIG and said.is_empty(), "the crystal did not come out: %s" % [said]) and ok
		else:
			ok = _check(f.stage == FineWork.Stage.DIG and not f._clamped and said.size() == 1 and said[0].contains("kuma gömülü"), "a crystal that is still buried: %s" % [said]) and ok
		_done(gb)
	return ok


func test_brushing_frees_the_crystal_and_never_harms_it() -> bool:
	var ok := true
	for tool: String in ["scraper", "needle", "airpen"]:
		var gb := _bench(7, "standart_gri")
		_split(gb)
		var f := gb.fine
		_pour(f, gb)
		f.held = tool
		var whole := gb.integrity
		var place := f.half_place()
		var way := 0.0
		var t := 0.0
		var r := 0.004
		while f.freedom() < FineWork.EASY and t < 20.0:      # round and round over the crystal, at a calm pace
			var a := way / 0.012
			var from := Vector3(cos(a), 0, sin(a)) * r
			way += 0.16 / 60.0
			r = 0.013 + 0.007 * sin(t * 1.7)
			var to := Vector3(cos(way / 0.012), 0, sin(way / 0.012)) * r
			if tool == "airpen":
				f._blow(to, 1.0 / 60.0, place)
			else:
				f._sweep(from, to, 1.0 / 60.0, place)
			f.fill.settle(1.0 / 60.0)
			t += 1.0 / 60.0
		ok = _check(t > 0.4 and t < 10.0, "%s: the crystal is loose after %.1f s" % [tool, t]) and ok
		ok = _check(gb.integrity == whole and f.fill.revealed > 50, "%s: %d%% whole, it was %d%%, %d cells bare" % [tool, gb.integrity, whole, f.fill.revealed]) and ok
		_done(gb)
	return ok


func test_sand_slides_until_no_slope_is_steep() -> bool:
	var fill := SandFill.new()
	fill.fill("kumtasi_kehribar", 0.063, PackedVector3Array(), 3)
	for i in SandFill.N * SandFill.N:                        # a full half without a crystal
		fill.field[i * 2] = SandFill.RIM
		fill.first[i] = SandFill.RIM
	for i in 40:
		fill.blow(Vector3(0.004, 0, 0.002), "airpen", 1.0 / 60.0)
	var deep := fill.height(0.004, 0.002)
	var before := _steepest(fill)
	for i in int(SandFill.SLIDE * 60.0) + 2:
		fill.settle(1.0 / 60.0)
	var after := _steepest(fill)
	var ok := _check(deep < -0.008, "the air made a hollow of %.1f mm" % (-deep * 1000.0))
	ok = _check(before > SandFill.STEEP and after < SandFill.STEEP * 1.25 and fill.height(0.004, 0.002) > deep, "the steepest slope went from %.2f to %.2f" % [before, after]) and ok
	ok = _check(not fill.settle(1.0 / 60.0), "it never comes to rest") and ok
	fill.free()
	return ok


func _steepest(fill: SandFill) -> float:
	var most := 0.0
	for j in range(40, SandFill.N - 40):
		for i in range(40, SandFill.N - 40):
			var k := j * SandFill.N + i
			for o: int in [1, SandFill.N]:
				most = maxf(most, absf(fill.field[k * 2] - fill.field[(k + o) * 2]) / fill.cell)
	return most


## Sand round a plain crystal (an instant stone comes without any).
func _pour(f: FineWork, gb: GeodeBench) -> void:
	var crystal := BoxMesh.new()
	crystal.size = Vector3(0.02, 0.06, 0.02)
	f.fill.fill("standart_gri", float(gb.active.get_meta("radius")), crystal.get_faces(), 1)
	f.fill.visible = true
	f.fill.sectors()


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


## The broad brush lies in the hand first as soon as it was bought; whoever
## takes another one finds that at the next stone.
func test_the_broad_brush_comes_first() -> bool:
	var gb := _bench(7, "standart_gri")
	var f := gb.fine
	_split(gb)
	var ok := _check(f.held == "scraper", "without it: '%s'" % f.held)
	gb.press()
	gb.collect()
	f.set_owned(["needle"])
	gb.set_active_shell("arduvaz_mavi")
	_split(gb)
	ok = _check(f.held == "needle", "with it: '%s'" % f.held) and ok
	f.choose("scraper")
	gb.press()
	gb.collect()
	gb.set_active_shell("standart_gri")
	_split(gb)
	ok = _check(f.held == "scraper", "the player's own choice: '%s'" % f.held) and ok
	f.set_owned(["needle", "airpen"])
	f.choose("tongs")
	gb.press()
	gb.collect()
	gb.set_active_shell("standart_gri")
	_split(gb)
	ok = _check(f.held == "scraper", "the tongs are no brush: '%s'" % f.held) and ok
	_done(gb)
	return ok


## W and S tip the crystal in the hand over, so its foot can be brushed too; and
## when only a twentieth of the dirt is left it counts as clean.
func test_every_side_can_be_cleaned_and_a_little_dirt_is_forgiven() -> bool:
	var gb := _bench(7, "standart_gri")
	_split(gb)
	gb.press()
	var f := gb.fine
	gb.input_enabled = true
	var up := f._turn * Vector3.UP
	Input.action_press("move_forward")
	var most := 0.0
	for i in 90:
		f._turn_in_hand(1.0 / 30.0)
		most = maxf(most, rad_to_deg(up.angle_to(f._turn * Vector3.UP)))
	Input.action_release("move_forward")
	var ok := _check(most > 150.0, "W tips it by %.0f degrees" % most)
	# all but a small patch is brushed off
	f.dirt.lay(f.mineral, f.stone, Color("9a8f80"), 5)
	var pts := GemDirt.spots(f.mineral)
	var far := pts[0]
	for p in pts:
		far = p if p.y < far.y else far
	for p in pts:
		if p.distance_to(far) > 0.0105:
			f.dirt.rub(p, 0.004, 1.0)
	var left := f.dirt.left()
	f.step(1.0 / 30.0)
	ok = _check((left < GemDirt.DONE) == (f.stage == FineWork.Stage.SHOW) and f.clean() > 0.9, "%.3f left, stage %d" % [left, f.stage]) and ok
	f.dirt.fade(GemDirt.FAINT)
	ok = _check(f.dirt.left() == 0.0, "a film nobody sees still counts: %.3f" % f.dirt.left()) and ok
	_done(gb)
	return ok
