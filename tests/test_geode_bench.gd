extends RefCounted
## Hand cracking on the work mat (GeodeBench). Runs headless in instant mode:
## every step finishes at once, so states, signals, scores and resting poses
## can be checked without waiting for animations.

const TOLERANCE := 0.001
const BENCH_Y := 0.9
const MAT_Y := 0.912
const SLOT := Vector3(-0.04, 0.0, 0.03)
const QUEUE := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]
## Work mat footprint (x, z) as placed in the workshop.
const MAT_RECT := Rect2(-0.38, -0.16, 0.72, 0.44)
const SHELL_HITS := {"standart_gri": 3, "kumtasi_kehribar": 4, "arduvaz_mavi": 5, "demir_murdum": 5, "buz_kabuk": 4}


func _bench(seed_value := 7, shell_id := "") -> GeodeBench:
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
	return gb.active.position + dir.normalized() * r


func test_full_cycle_runs_states_and_signals_in_order() -> bool:
	var gb := _bench(7, "standart_gri")
	var events := _listen(gb)
	var states := [gb.state]
	for i in 4:
		gb.press()
		states.append(gb.state)
	var S := GeodeBench.State
	var ok := states == [S.IDLE, S.CRACKING, S.CRACKING, S.REVEALED, S.IDLE]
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
	var want := [
		"state:%d" % S.CRACKING, "hit:1/3:true:standart_gri:" + tier, "hit:2/3:true:standart_gri:" + tier,
		"state:%d" % S.OPENING, "hit:3/3:true:standart_gri:" + tier, "opened" + tail, "state:%d" % S.REVEALED,
		"state:%d" % S.COLLECTING, "collected" + tail, "state:%d" % S.IDLE]
	if order != want:
		push_error("signal order %s, expected %s" % [order, want])
		ok = false
	_done(gb)
	return ok


func test_each_shell_opens_in_its_own_blows_with_a_stone_from_its_pool() -> bool:
	var ok := true
	var gb := _bench(11)
	for shell_id in GeodeBench.SHELLS:
		var want: int = SHELL_HITS[shell_id]
		ok = ok and int(GeodeBench.SHELLS[shell_id]["max_hits"]) == want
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
			if gb.state != GeodeBench.State.REVEALED or gb.hit_index != want:
				push_error("%s did not open on blow %d" % [shell_id, want])
				ok = false
			if not pool.has(gb.mineral) or _specimens(gb) != 1:
				push_error("%s gave %s (%d stones)" % [shell_id, gb.mineral, _specimens(gb)])
				ok = false
			gb.press()
	_done(gb)
	return ok


func test_sweet_hits_keep_the_stone_flawless() -> bool:
	var ok := true
	var gb := _bench(5)
	var events := _listen(gb)
	for shell_id in GeodeBench.SHELLS:
		gb.set_active_shell(shell_id)
		for i in SHELL_HITS[shell_id] + 1:
			gb.press()
			ok = ok and (gb.integrity == 100 or gb.state == GeodeBench.State.IDLE)
		var opened := _last(events, "opened")
		var got := _last(events, "collected")
		for e in [opened, got]:
			if e.get("integrity") != 100 or e.get("quality") != "kusursuz" or not is_equal_approx(e.get("mult", 0.0), 1.2) or e.get("shell") != shell_id:
				push_error("%s: %s" % [shell_id, e])
				ok = false
	for e in events:
		if e["kind"] == "hit" and not e["sweet"]:
			ok = false
	_done(gb)
	return ok


func test_misses_never_break_the_stone_or_lock_the_game() -> bool:
	var ok := true
	# every blow a miss: two misses in a row move the crack on, so it still opens
	for shell_id in GeodeBench.SHELLS:
		var gb := _bench(3, shell_id)
		var events := _listen(gb)
		var presses := 0
		while gb.state != GeodeBench.State.REVEALED and presses < 40:
			gb.press_hit(false)
			presses += 1
			ok = ok and gb.integrity >= gb.integrity_floor
		var opened := _last(events, "opened")
		var want_presses: int = SHELL_HITS[shell_id] * gb.max_consecutive_misses_before_advance
		if presses != want_presses or opened.get("integrity") != 40 or opened.get("quality") != "catlak" or not is_equal_approx(opened.get("mult", 0.0), 0.75):
			push_error("%s all misses: %d presses, %s" % [shell_id, presses, opened])
			ok = false
		for e in events:
			ok = ok and (e["kind"] != "hit" or e["sweet"] == false)
		_done(gb)
	# one miss, then good blows: still a clean stone
	var gb2 := _bench(4, "kumtasi_kehribar")
	var ev2 := _listen(gb2)
	gb2.press_hit(false)
	ok = ok and gb2.hit_index == 0 and gb2.integrity == 85 and gb2.misses_in_row == 1
	gb2.press_hit(true)
	ok = ok and gb2.hit_index == 1 and gb2.misses_in_row == 0
	while gb2.state != GeodeBench.State.REVEALED:
		gb2.press()
	var o2 := _last(ev2, "opened")
	ok = ok and o2.get("integrity") == 85 and o2.get("quality") == "temiz" and is_equal_approx(o2.get("mult", 0.0), 1.0)
	_done(gb2)
	# with miss_advances_stage every miss also moves the crack on
	var gb3 := _bench(6, "standart_gri")
	gb3.miss_advances_stage = true
	var ev3 := _listen(gb3)
	for i in 3:
		gb3.press_hit(false)
	var o3 := _last(ev3, "opened")
	ok = ok and gb3.state == GeodeBench.State.REVEALED and o3.get("integrity") == 55 and o3.get("quality") == "catlak"
	_done(gb3)
	# a click is judged by where it lands
	var gb4 := _bench(8, "standart_gri")
	var ev4 := _listen(gb4)
	gb4.press_at(_shell_point(gb4, gb4.sweet_dir()))
	ok = ok and _last(ev4, "hit").get("sweet") == true
	gb4.press_at(_shell_point(gb4, gb4._miss_dir()))
	ok = ok and _last(ev4, "hit").get("sweet") == false and gb4.integrity == 85
	_done(gb4)
	return ok


func test_wandering_sweet_spot_moves_on_every_good_blow_and_faces_the_viewer() -> bool:
	var ok := true
	for seed_value in [1, 9, 21, 33]:
		var gb := _bench(seed_value, "arduvaz_mavi")
		var prev := gb.sweet_dir()
		ok = ok and rad_to_deg(prev.angle_to(GeodeBench.FRONT)) <= gb.front_cone_deg + 0.01
		for i in SHELL_HITS["arduvaz_mavi"] - 1:
			gb.press()
			var now := gb.sweet_dir()
			var moved := rad_to_deg(now.angle_to(prev))
			var facing := rad_to_deg(now.angle_to(GeodeBench.FRONT))
			var marker := gb.active.get_node_or_null("Top/SweetSpot") if now.y > 0.0 else gb.active.get_node_or_null("Bottom/SweetSpot")
			if moved < gb.wander_min_deg - 0.01 or facing > gb.front_cone_deg + 0.01 or now.dot(GeodeBench.FRONT) <= 0.0 or marker == null:
				push_error("seed %d blow %d: moved %.1f deg, %.1f deg from the viewer, marker %s" % [seed_value, i + 1, moved, facing, marker])
				ok = false
			prev = now
		_done(gb)
	# the other shells keep their spot, also on the side facing the viewer
	for shell_id in ["standart_gri", "kumtasi_kehribar", "demir_murdum"]:
		var gb := _bench(2, shell_id)
		var before := gb.sweet_dir()
		gb.press()
		ok = ok and gb.sweet_dir().is_equal_approx(before) and before.dot(GeodeBench.FRONT) > 0.0
		_done(gb)
	return ok


func test_glow_before_opening_matches_the_stone() -> bool:
	var ok := true
	var seen := {}
	for shell_id in GeodeBench.SHELLS:
		for seed_value in range(1, 9):
			var gb := _bench(seed_value, shell_id)
			var hits: int = SHELL_HITS[shell_id]
			for i in hits - 1:
				if gb.active.get_node_or_null("Hint") != null:
					push_error("%s: glow before blow %d" % [shell_id, hits - 1])
					ok = false
				gb.press()
			var hint := gb.active.get_node_or_null("Hint") as MeshInstance3D
			var glow := hint.material_override as StandardMaterial3D if hint else null
			var opened := [""]
			gb.geode_opened.connect(func(id: String, _g: String, _r: String, _i: int, _q: String, _m: float, _p: Vector3) -> void: opened[0] = id)
			gb.press()
			var id := StringName(opened[0])
			if glow == null or not Minerals.ids().has(id):
				push_error("%s seed %d: no glow or no stone" % [shell_id, seed_value])
				ok = false
			elif not glow.emission.is_equal_approx(Minerals.hint_color(id)) or glow.emission_energy_multiplier > 0.6:
				push_error("%s seed %d: glow %s does not match %s" % [shell_id, seed_value, glow.emission, id])
				ok = false
			seen[id] = true
			_done(gb)
	# the glow is the stone's own tone: on (or right next to) the line from its
	# body colour to its tip colour
	for id in Minerals.ids():
		var h := Minerals.hint_color(id)
		var d: Dictionary = Minerals.info(id)
		var near := _segment_dist(h, d["base"], d["tip"])
		if near > 0.05:
			push_error("%s hint is far from its stone colours (%.2f)" % [id, near])
			ok = false
	return ok and seen.size() >= 6


func _segment_dist(c: Color, a: Color, b: Color) -> float:
	var p := Vector3(c.r, c.g, c.b)
	var p0 := Vector3(a.r, a.g, a.b)
	var p1 := Vector3(b.r, b.g, b.b)
	var t := clampf((p - p0).dot(p1 - p0) / maxf((p1 - p0).length_squared(), 1e-6), 0.0, 1.0)
	return (p - p0.lerp(p1, t)).length()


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
	for i in 79:
		if i % 3 == 0:
			gb.press_hit(false)
		else:
			gb.press()
		if _specimens(gb) > 1:
			push_error("press %d: %d stones at once" % [i, _specimens(gb)])
			ok = false
		ok = ok and gb.hammer.transform.is_equal_approx(hammer_rest) and gb.chisel.transform.is_equal_approx(chisel_rest)
		ok = ok and gb.queue.size() == 3 and gb.get_child_count() == 2 + 1 + 3
		if gb.state == GeodeBench.State.IDLE:
			ok = ok and absf(_bounds(gb.active, gb).position.y - MAT_Y) < TOLERANCE and gb.specimen == null
			for q in gb.queue:
				ok = ok and absf(_bounds(q, gb).position.y - BENCH_Y) < TOLERANCE
	ok = ok and collected[0] >= 10
	_done(gb)
	return ok


func test_opened_halves_stay_on_the_mat_and_the_stone_rests_in_the_shell() -> bool:
	var ok := true
	for shell_id in GeodeBench.SHELLS:
		for seed_value in [2, 11, 23]:
			var gb := _bench(seed_value, shell_id)
			ok = ok and is_equal_approx(gb.stone_size, 0.62) and gb.halves_face_deg >= 24.0
			for i in SHELL_HITS[shell_id]:
				gb.press()
			ok = ok and gb.state == GeodeBench.State.REVEALED
			var bowl := gb.active.get_node("Bottom") as Node3D
			var lid := gb.active.get_node("Top") as Node3D
			for h in [bowl, lid]:
				var box := _bounds(h, gb)
				var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
				if absf(box.position.y - MAT_Y) > TOLERANCE or not MAT_RECT.encloses(foot):
					push_error("%s seed %d: %s at y %.4f, footprint %s" % [shell_id, seed_value, h.name, box.position.y, foot])
					ok = false
			# bowl on the left, lid on the right
			ok = ok and _bounds(bowl, gb).get_center().x < _bounds(lid, gb).get_center().x
			# the whole stone lies in the open bottom shell: it touches the hollow,
			# never dips through it and stays inside the rim
			var sp := gb.specimen
			ok = ok and sp.get_parent() == bowl and sp.scale.is_equal_approx(Vector3.ONE)
			var tris: PackedVector3Array = gb.active.get_meta("inner")     # the Blender shell's hollow
			var gap := INF
			for p in MeshKit.points(sp):          # in the bowl's own space
				var hgt := MeshKit.height_on(tris, p.x, p.z)
				if not is_finite(hgt):
					push_error("%s seed %d: stone sticks out past the shell rim" % [shell_id, seed_value])
					ok = false
					break
				gap = minf(gap, p.y - hgt)
			if gap < -TOLERANCE or gap > 0.002:
				push_error("%s seed %d: stone sits %.4f above the shell's hollow" % [shell_id, seed_value, gap])
				ok = false
			_done(gb)
	return ok


func test_demir_probe_answers_near_the_hidden_spot_without_spamming() -> bool:
	var gb := _bench(5, "demir_murdum")
	var near := _shell_point(gb, gb.sweet_dir())
	var far := _shell_point(gb, gb._miss_dir())
	var ok := gb.probe_at(near, 10.0)
	ok = ok and not gb.probe_at(near, 10.1)          # cooldown: no tick spam
	ok = ok and gb.probe_at(near, 10.0 + gb.probe_cooldown + 0.01)
	ok = ok and not gb.probe_at(far, 20.0)
	# a little off the spot, but within hover_probe_mult x tolerance, still answers
	var side := gb.sweet_dir().cross(Vector3.UP).normalized()
	var off := gb.sweet_dir().rotated(side, deg_to_rad(gb.sweet_tolerance_deg() * 1.3))
	ok = ok and gb.probe_at(_shell_point(gb, off), 30.0)
	_done(gb)
	# other shells do not probe
	var gb2 := _bench(5, "standart_gri")
	ok = ok and not gb2.probe_at(_shell_point(gb2, gb2.sweet_dir()), 10.0)
	_done(gb2)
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


func test_cracked_stone_is_whole_but_rougher() -> bool:
	var gb := _bench(9, "standart_gri")
	while gb.state != GeodeBench.State.REVEALED:
		gb.press_hit(false)
	var ok: bool = gb.quality == "catlak" and gb.specimen.get_meta("quality") == "catlak" and _specimens(gb) == 1
	var mi := gb.specimen.get_node("Stone") as MeshInstance3D
	for s in mi.mesh.get_surface_count():
		var base := mi.mesh.surface_get_material(s) as BaseMaterial3D
		var look := mi.get_surface_override_material(s) as BaseMaterial3D
		if base == null:
			continue
		# the baked maps stay; the mean roughness rises by cracked_rough_add
		var mean := GeodeModels.rough_mean(base)
		ok = ok and look != null and look.albedo_texture == base.albedo_texture and look.roughness_texture == base.roughness_texture and look.normal_texture == base.normal_texture
		ok = ok and absf(look.roughness * mean - minf(1.0, base.roughness * mean + gb.cracked_rough_add)) < 0.001
	_done(gb)
	# a flawless stone keeps its own look
	var gb2 := _bench(9, "standart_gri")
	for i in 3:
		gb2.press()
	var mi2 := gb2.specimen.get_node("Stone") as MeshInstance3D
	ok = ok and gb2.quality == "kusursuz" and mi2.get_surface_override_material(0) == null
	_done(gb2)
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
