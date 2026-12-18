extends RefCounted
## Hand cracking on the work mat (GeodeBench). Runs headless in instant mode:
## every step finishes at once, so states, signals and resting poses can be
## checked without waiting for animations.

const TOLERANCE := 0.001
const BENCH_Y := 0.9
const MAT_Y := 0.912
const SLOT := Vector3(-0.04, 0.0, 0.03)
const QUEUE := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]
## Work mat footprint (x, z) as placed in the workshop.
const MAT_RECT := Rect2(-0.38, -0.16, 0.72, 0.44)


func _bench(seed_value := 7) -> GeodeBench:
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
	return gb


func _done(gb: GeodeBench) -> void:
	gb.get_parent().free()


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


func test_full_cycle_runs_states_and_signals_in_order() -> bool:
	var gb := _bench()
	var events: Array = []
	gb.state_changed.connect(func(s: int) -> void: events.append("state:%d" % s))
	gb.geode_hit.connect(func(stage: int, tier: String, _p: Vector3) -> void: events.append("hit:%d:%s" % [stage, tier]))
	gb.geode_opened.connect(func(id: String, tier: String, _p: Vector3) -> void: events.append("opened:%s:%s" % [id, tier]))
	gb.mineral_collected.connect(func(id: String, tier: String) -> void: events.append("collected:%s:%s" % [id, tier]))
	var states := [gb.state]
	for i in 4:
		gb.press()
		states.append(gb.state)
	var ok := states == [GeodeBench.State.IDLE, GeodeBench.State.CRACK_1, GeodeBench.State.CRACK_2, GeodeBench.State.REVEALED, GeodeBench.State.IDLE]
	var id := ""
	var tier := ""
	for e in events:
		if e.begins_with("opened:"):
			id = e.get_slice(":", 1)
			tier = e.get_slice(":", 2)
	ok = ok and Minerals.ids().has(StringName(id)) and tier == Minerals.rarity_tier(StringName(id))
	var want := ["state:1", "hit:1:" + tier, "state:2", "hit:2:" + tier, "state:3", "hit:3:" + tier,
		"opened:%s:%s" % [id, tier], "state:4", "state:5", "collected:%s:%s" % [id, tier], "state:0"]
	if events != want:
		push_error("signal order %s, expected %s" % [events, want])
		ok = false
	_done(gb)
	return ok


func test_second_crack_glows_in_the_colour_of_the_stone_inside() -> bool:
	var ok := true
	var seen := {}
	for seed_value in range(1, 40):
		var gb := _bench(seed_value)
		gb.press()
		gb.press()
		var hint := gb.active.get_node_or_null("Hint") as MeshInstance3D
		var glow := hint.material_override as StandardMaterial3D if hint else null
		var opened := [""]
		gb.geode_opened.connect(func(id: String, _t: String, _p: Vector3) -> void: opened[0] = id)
		gb.press()
		var id := StringName(opened[0])
		if glow == null or not Minerals.ids().has(id):
			push_error("seed %d: no hint glow or no stone" % seed_value)
			ok = false
		elif not glow.emission.is_equal_approx(Minerals.hint_color(id)) or glow.emission_energy_multiplier > 0.6:
			push_error("seed %d: hint %s does not match %s" % [seed_value, glow.emission, id])
			ok = false
		elif gb.specimen.get_meta("mineral") != id:
			ok = false
		seen[id] = true
		_done(gb)
	# the hint is the stone's own tone: on (or right next to) the line from its
	# body colour to its tip colour
	for id in Minerals.ids():
		var h := Minerals.hint_color(id)
		var d: Dictionary = Minerals.info(id)
		var near := _segment_dist(h, d["base"], d["tip"])
		if near > 0.05:
			push_error("%s hint is far from its stone colours (%.2f)" % [id, near])
			ok = false
	return ok and seen.size() >= 4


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
	gb.mineral_collected.connect(func(_i: String, _t: String) -> void: collected[0] += 1)
	# presses during a running animation fold into one queued press
	gb._begin()
	for i in 10:
		gb.press()
	var ok := gb.state == GeodeBench.State.IDLE and gb.is_busy()
	gb._end()
	ok = ok and gb.state == GeodeBench.State.CRACK_1 and not gb.is_busy() and not gb._pending
	# a long run of presses: always at most one stone, tools back home, geodes seated
	for i in 59:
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
	ok = ok and collected[0] == 15 and gb.state == GeodeBench.State.IDLE
	_done(gb)
	return ok


func test_opened_halves_stay_on_the_mat_and_the_stone_rests_in_the_shell() -> bool:
	var ok := true
	for seed_value in [2, 11, 23, 31, 47]:
		var gb := _bench(seed_value)
		for i in 3:
			gb.press()
		ok = ok and gb.state == GeodeBench.State.REVEALED
		var bowl := gb.active.get_node("Bottom") as Node3D
		var lid := gb.active.get_node("Top") as Node3D
		for h in [bowl, lid]:
			var box := _bounds(h, gb)
			var foot := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
			if absf(box.position.y - MAT_Y) > TOLERANCE or not MAT_RECT.encloses(foot):
				push_error("seed %d: %s at y %.4f, footprint %s" % [seed_value, h.name, box.position.y, foot])
				ok = false
		# bowl on the left, lid on the right
		ok = ok and _bounds(bowl, gb).get_center().x < _bounds(lid, gb).get_center().x
		# the whole stone lies in the open bottom shell: it touches the hollow,
		# never dips through it and stays inside the rim
		var sp := gb.specimen
		ok = ok and sp.get_parent() == bowl and sp.scale.is_equal_approx(Vector3.ONE)
		var tris := MeshKit.geode_inner_tris(gb.active.get_meta("radius"), gb.active.get_meta("seed"))
		var gap := INF
		for p in MeshKit.points(sp):          # in the bowl's own space
			var h := MeshKit.height_on(tris, p.x, p.z)
			if not is_finite(h):
				push_error("seed %d: stone sticks out past the shell rim" % seed_value)
				ok = false
				break
			gap = minf(gap, p.y - h)
		if gap < -TOLERANCE or gap > 0.002:
			push_error("seed %d: stone sits %.4f above the shell's hollow" % [seed_value, gap])
			ok = false
		_done(gb)
	return ok


func test_placeholder_sounds_build_and_stay_silent_when_off() -> bool:
	var ok := true
	var streams: Array = [GeodeSfx.split_stream()]
	for stage in [1, 2, 3]:
		streams.append(GeodeSfx.hit_stream(stage))
	for tier in ["common", "uncommon", "rare", "very_rare"]:
		streams.append(GeodeSfx.chime_stream(tier))
	for s in streams:
		ok = ok and s is AudioStreamWAV and (s as AudioStreamWAV).data.size() > 1000
	var sfx := GeodeSfx.new()
	sfx.enabled = false
	sfx.play_hit(1)
	sfx.play_split()
	sfx.play_chime("rare")
	sfx.free()
	return ok
