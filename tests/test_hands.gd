extends RefCounted
## The player's gloved hands (PlayerHand, PlayerHands): the closed hand really
## goes round the handle, it stays on the tool while the tool moves, and it
## keeps out of the way otherwise. Headless.

const Gap := preload("res://tools/balance/hand_gap.gd")
const STEP := 1.0 / 60.0
const ALL := ["hammer", "mallet", "wedge", "probe", "brush", "drill", "heat_gun", "fork"]


func _check(ok: bool, what: String) -> bool:
	if not ok:
		print("    failed: ", what)
	return ok


func _room() -> WorkshopRoom:
	var room := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.build()
	room.player.set_physics_process(false)
	room.player.set_process(false)
	room.hands.set_process(false)
	room.geode_bench.instant = true
	room.tools.set_owned(ALL)
	return room


func _run(room: WorkshopRoom, seconds: float) -> void:
	for i in int(seconds / STEP):
		room.hands.step(STEP)


## Distance of a point from the line through `at` along `dir`.
static func _off(p: Vector3, at: Vector3, dir: Vector3) -> float:
	return (p - at).cross(dir.normalized()).length()


## How far the bar in the closed hand is from the grip of the tool (m), and
## how far its direction is off (degrees).
func _grip_error(h: PlayerHand, tool: Node3D, id: String) -> Vector2:
	var g: Array = BenchTools.GRIPS[id]
	var c: Vector3 = PlayerHand.BARS[g[0]][0]
	var d: Vector3 = PlayerHand.BARS[g[0]][1]
	if h.left:
		c.x = -c.x
		d.x = -d.x
	var at := h.global_transform * c
	var want := tool.global_transform * (g[1] as Vector3)
	var dir := (h.global_transform.basis * d).normalized()
	var to := (tool.global_transform.basis * (g[2] as Vector3)).normalized()
	return Vector2(at.distance_to(want), rad_to_deg(dir.angle_to(to)))


func test_the_left_hand_mirrors_the_right() -> bool:
	var r := PlayerHand.new()
	var l := PlayerHand.new()
	r.setup(false, Color.WHITE, Color.WHITE)
	l.setup(true, Color.WHITE, Color.WHITE)
	var ok := true
	for pose: String in PlayerHand.POSES:
		r.set_pose(pose, true)
		l.set_pose(pose, true)
		for i in r.skeleton.get_bone_count():
			var a := r.skeleton.get_bone_global_pose(i).origin
			var b := l.skeleton.get_bone_global_pose(i).origin
			ok = _check(b.distance_to(Vector3(-a.x, a.y, a.z)) < 0.0005, "%s, %s: %s and %s" % [pose, r.skeleton.get_bone_name(i), a, b]) and ok
	var ra := r.mesh.mesh.get_aabb()
	var la := l.mesh.mesh.get_aabb()
	ok = _check(absf(ra.position.x + la.end.x) < 0.001 and l.basis.determinant() > 0.0, "mirrored mesh %s and %s" % [ra, la]) and ok
	r.free()
	l.free()
	return ok


## A surface of the hand as its bones hold it now.
static func skinned(mi: MeshInstance3D, bones: Skeleton3D, surface: int) -> PackedVector3Array:
	var a := mi.mesh.surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ids: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var to: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		var bone := mi.skin.get_bind_bone(i)
		to.append(bones.get_bone_global_pose(bone if bone >= 0 else bones.find_bone(mi.skin.get_bind_name(i))) * mi.skin.get_bind_pose(i))
	var n := ids.size() / v.size()
	var out := PackedVector3Array()
	for i in v.size():
		var p := Vector3.ZERO
		for k in range(i * n, i * n + n):
			if weights[k] > 0.0:
				p += to[ids[k]] * v[i] * weights[k]
		out.append(p)
	return out


## How many points of the strap's outer side lie under the cuff. Counted in
## centimetres: TriangleMesh takes triangles of a millimetre or two for lines.
static func strap_under(mi: MeshInstance3D, bones: Skeleton3D) -> Vector2i:
	var cuff := PackedVector3Array()
	var strap := PackedVector3Array()
	for i in mi.mesh.get_surface_count():
		var id := mi.mesh.surface_get_material(i).resource_name
		if id == "Sleeve":
			continue
		var rest: PackedVector3Array = mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		var now := skinned(mi, bones, i)
		if id == "Glove":
			for k: int in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]:
				cuff.append(now[k] * 100.0)
			continue
		for k in rest.size():
			var r := Vector2(rest[k].x / 1.14, (rest[k].y + 0.001) / 0.98).length()
			if absf(rest[k].z - 0.0225) < 0.0085 and r > 0.0425 + 0.1 * rest[k].z:
				strap.append(now[k] * 100.0)
	var mid := Vector3.ZERO
	for p in strap:
		mid += p / strap.size()
	var glove := TriangleMesh.new()
	glove.create_from_faces(cuff)
	var under := 0
	for p in strap:
		if not glove.intersect_segment(p, p + (p - mid).normalized() * 1.2).is_empty():
			under += 1
	return Vector2i(under, strap.size())


func test_the_strap_stays_on_the_bent_wrist() -> bool:
	var h := PlayerHand.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(h)
	h.setup(false, Color.WHITE, Color.WHITE)
	var ok := true
	for i in h.mesh.mesh.get_surface_count():
		ok = _check(not (h.mesh.get_surface_override_material(i) as BaseMaterial3D).vertex_color_use_as_albedo, "the paint is multiplied in twice") and ok
	for to: Vector3 in [Vector3(0, 0, 1), Vector3(0, -0.5, 0.85), Vector3(0, 0.5, 0.85), Vector3(0.5, 0, 0.85), Vector3(-0.4, -0.25, 0.85), Vector3(0, -0.9, 0.6), Vector3(0.8, 0, 0.6), Vector3(-0.6, -0.3, 0.7)]:
		h.aim_arm(to * 0.6)
		var under := strap_under(h.mesh, h.skeleton)
		# past half a right angle the heel of the hand folds over a little of it, on the inner side
		var may := under.y / 25 if to.angle_to(Vector3.BACK) > deg_to_rad(40.0) else 0
		ok = _check(under.y > 150 and under.x <= may, "arm toward %s: %d of %d points of the strap are under the cuff" % [to, under.x, under.y]) and ok
	h.free()
	return ok


func test_the_closed_hand_goes_round_the_bar() -> bool:
	var h := PlayerHand.new()
	h.setup(false, Color.WHITE, Color.WHITE)
	var ok := true
	for bar: String in ["fist", "grip", "pistol"]:
		h.set_pose(bar, true)
		var at: Vector3 = PlayerHand.BARS[bar][0]
		var dir: Vector3 = PlayerHand.BARS[bar][1]
		for f: String in ["index", "middle", "ring", "pinky"]:
			if bar == "pistol" and f == "index":
				continue                                    # on the trigger
			var knuckle := h.skeleton.get_bone_global_pose(h.skeleton.find_bone(f + "1")).origin
			var last := h.skeleton.get_bone_global_pose(h.skeleton.find_bone(f + "3")).origin
			ok = _check(knuckle.y > at.y and last.y < at.y + 0.012, "%s: %s stays above the bar" % [bar, f]) and ok
			var d := _off(last, at, dir)
			ok = _check(d > 0.012 and d < 0.047, "%s: %s is %.3f from the bar" % [bar, f, d]) and ok
	h.free()
	return ok


func test_hands_hold_the_tools_at_the_bench_and_follow_the_blow() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var hammer_home := gb.hammer.transform
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 1.0)
	var ok := _check(not gb.hammer.transform.is_equal_approx(hammer_home), "the hammer is in the hand")
	for pair: Array in [[room.hands.right, gb.hammer, "hammer"], [room.hands.left, gb.chisel, "chisel"]]:
		var e := _grip_error(pair[0], pair[1], pair[2])
		ok = _check(e.x < 0.001 and e.y < 0.5, "%s in hand: %.4f m, %.1f deg" % [pair[2], e.x, e.y]) and ok
	# a blow moves the tools without the hands being asked
	var dir := GeodeBench._dir(Vector2(20, 35))
	var surf := gb._surface(gb.active, dir)
	var plan := gb.plan(gb.active, {"dir": dir, "p": surf[0], "n": surf[1]})
	for at: float in [0.0, SplitWork.LOW_DEG, SplitWork.HIGH_DEG]:
		gb.hammer.transform = GeodeBench.swung(plan, at)
		gb.chisel.transform = plan["hold"]
		for pin: Node3D in room.hands._pins.values():
			pin.force_update_transform()
		for pair: Array in [[room.hands.right, gb.hammer, "hammer"], [room.hands.left, gb.chisel, "chisel"]]:
			var e := _grip_error(pair[0], pair[1], pair[2])
			ok = _check(e.x < 0.001 and e.y < 0.5, "%s at %d deg: %.4f m, %.1f deg" % [pair[2], at, e.x, e.y]) and ok
	# standing up they go to the belt
	gb.hammer.transform = gb._hammer_rest
	gb.chisel.transform = gb._chisel_rest
	room.player.enter_mode(WorkshopPlayer.WALK)
	_run(room, 0.2)
	ok = _check(not gb.hammer.visible and not gb.chisel.visible and room.player.body.belt.tools().slice(0, 2) == ["hammer", "chisel"], "tools on the belt") and ok
	ok = _check(room.hands._grips.is_empty(), "empty hands on foot") and ok
	room.free()
	return ok


## What of the hands, sleeves and hammer may stand before the stone: [middle, radius].
func _in_the_way(room: WorkshopRoom) -> Array:
	var out := []
	for h: PlayerHand in [room.hands.right, room.hands.left]:
		var to_world := h.skeleton.global_transform
		var arm := h.skeleton.find_bone("arm")
		for i in h.skeleton.get_bone_count():
			if i != arm:
				out.append([to_world * h.skeleton.get_bone_global_pose(i).origin, 0.014])
		var sleeve := to_world * h.skeleton.get_bone_global_pose(arm)
		for i in 12:
			out.append([sleeve * Vector3(0, 0, PlayerHand.SLEEVE * i / 11.0), 0.045])
	var hammer := room.geode_bench.hammer.global_transform
	for i in 9:
		out.append([hammer * GeodeBench.HAMMER_FACE.lerp(Vector3(-0.17, 0.035, -0.06), i / 8.0), 0.026])
		out.append([hammer * Vector3(lerpf(-0.17, 0.18, i / 8.0), 0.034, 0.0), 0.014])
	return out


func _hidden(eyes: Vector3, p: Vector3, things: Array) -> bool:
	var d := p - eyes
	for t: Array in things:
		var k := clampf(((t[0] as Vector3) - eyes).dot(d) / d.length_squared(), 0.0, 0.97)
		if (eyes + d * k).distance_to(t[0]) < float(t[1]):
			return true
	return false


## Leaning in to split: wherever the player aims, and however high the hammer
## is, hands, sleeves and hammer leave the stone and the place itself in sight,
## and no hand is in the other one's sleeve.
func test_hands_and_hammer_leave_the_stone_in_sight() -> bool:
	var room := _room()
	var gb := room.geode_bench
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 1.0)
	var ok := true
	var k := 0
	for id: String in ["arduvaz_mavi", "standart_gri", "buz_kabuk", "kumtasi_kehribar"]:
		k += 1
		seed(k * 7 + 1)
		gb._rng.seed = k * 13 + 5
		gb.set_active_shell(id)
		var g := gb.active
		var eyes := gb.view_of("split")[0] as Transform3D
		room.hands._lifted = 1.0
		(room.hands.get_parent() as Node3D).global_transform = gb.global_transform * eyes
		# the side of the stone the player sees
		var seen := []
		for el in range(-50, 90, 14):
			for az in range(-90, 91, 18):
				var d := GeodeBench._dir(Vector2(az, el))
				var s := gb._surface(g, d)
				if (s[1] as Vector3).normalized().dot((eyes.origin - g.transform * (s[0] as Vector3)).normalized()) > 0.35:
					seen.append([d, s])
		ok = _check(seen.size() > 40, "%s: only %d places in sight" % [id, seen.size()]) and ok
		var worst := 0.0
		var gone := 0
		for a: Array in seen:
			var plan := gb.plan(g, {"dir": a[0], "p": a[1][0], "n": a[1][1]})
			gb.chisel.transform = plan["hold"]
			for deg: float in [SplitWork.LOW_DEG, 20.0, SplitWork.HIGH_DEG]:
				gb.hammer.transform = GeodeBench.swung(plan, deg)
				for h: PlayerHand in [room.hands.right, room.hands.left]:
					room.hands._follow(h)
				var o := Gap.overlap(Gap.shapes(room.hands.right), Gap.shapes(room.hands.left))
				ok = _check(o["deep"] < 0.004, "%s, %d deg: %.3f m inside each other (%s)" % [id, deg, o["deep"], o["what"]]) and ok
				var things := _in_the_way(room)
				var from := gb.global_transform * eyes.origin
				var n := 0
				for b: Array in seen:
					if _hidden(from, gb.global_transform * g.transform * (b[1][0] as Vector3), things):
						n += 1
				worst = maxf(worst, float(n) / seen.size())
				if _hidden(from, gb.global_transform * g.transform * (a[1][0] as Vector3), things):
					gone += 1
		ok = _check(worst < 0.25, "%s: %.0f %% of the stone is hidden" % [id, worst * 100.0]) and ok
		ok = _check(gone == 0, "%s: the place is hidden at %d of %d aims" % [id, gone, seen.size() * 3]) and ok
	room.free()
	return ok


func test_every_tool_has_a_grip_and_the_other_hand_rests() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var chisel_home := room.tools._rest_blade
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 0.5)
	var ok := true
	for id: String in ALL:
		if id != room.tools.held:
			ok = _check(room.tools.choose(id), "%s can be chosen" % id) and ok
		_run(room, 1.0)
		var node: Node3D = gb.hammer if id == "wedge" else room.tools.nodes[id]
		var e := _grip_error(room.hands.right, node, "hammer" if id == "wedge" else id)
		ok = _check(e.x < 0.001 and e.y < 0.5, "%s: %.4f m, %.1f deg" % [id, e.x, e.y]) and ok
		var low := INF
		for i in room.hands.left.skeleton.get_bone_count():
			low = minf(low, (room.to_local(room.hands.left.skeleton.global_transform * room.hands.left.skeleton.get_bone_global_pose(i).origin)).y)
		if room.tools.is_touch():
			ok = _check(gb.chisel.transform.is_equal_approx(chisel_home), "%s: the chisel lies on the mat" % id) and ok
			ok = _check(low > gb.surface_y + 0.004 and low < gb.surface_y + 0.05, "%s: the left hand is %.3f above the mat" % [id, low - gb.surface_y]) and ok
	room.free()
	return ok


func test_on_foot_the_hands_keep_to_the_edge_of_the_picture() -> bool:
	var room := _room()
	room.player.enter_mode(WorkshopPlayer.WALK)
	_run(room, 1.5)
	var hands := room.hands
	var ok := true
	var half := tan(deg_to_rad(room.player.walk_fov) / 2.0)
	for h: PlayerHand in [hands.right, hands.left]:
		var tip := h.transform * h.skeleton.get_bone_global_pose(h.skeleton.find_bone("middle3")).origin
		ok = _check(tip.y / -tip.z < -0.30 * half, "%s reaches up to %.2f of the picture" % [h.name, tip.y / -tip.z / half]) and ok
		ok = _check(absf(tip.x) > 0.10, "%s is in the middle" % h.name) and ok
	# something to use: the hands stay as they are (no raised finger), E sends the right one out and back
	var low := hands.right.position
	room.player.target = "trade_kiosk"
	_run(room, 0.8)
	ok = _check(hands.right.position.distance_to(low) < 0.02 and hands.right.pose == "easy" and hands.left.pose == "easy", "a hand moves before a thing: %s, %s" % [hands.right.position - low, hands.right.pose]) and ok
	var near := hands.right.position.z
	hands._on_used("trade_kiosk")
	_run(room, 0.16)
	ok = _check(hands.right.position.z < near - 0.03, "and presses") and ok
	# a page takes the player: both hands leave
	room.player.set_busy(true)
	_run(room, 1.2)
	for h: PlayerHand in [hands.right, hands.left]:
		ok = _check(h.position.y / -h.position.z < -1.05 * half, "%s is out of sight" % h.name) and ok
	room.free()
	return ok


func test_the_hand_greets_and_every_gesture_is_known() -> bool:
	var room := _room()
	var hands := room.hands
	room.player.enter_mode(WorkshopPlayer.WALK)
	room.player.set_busy(true)
	_run(room, 1.0)
	var low := hands.right.position.y
	hands.gesture("wave", 1.2)
	_run(room, 0.8)
	var ok := _check(hands.right.position.y > low + 0.2 and hands.right.pose == "open", "the hand is raised")
	ok = _check(hands.left.position.y < low + 0.05, "the other one stays down") and ok
	_run(room, 1.4)
	ok = _check(hands.right.position.y < low + 0.05, "and goes down again") and ok
	hands.gesture("both", 1.2)
	_run(room, 0.8)
	ok = _check(hands.left.position.y > low + 0.1 and hands.left.pose == "cup", "both hands take a gift") and ok
	for scene: Dictionary in VisitData.SCENES.values():
		for s: Dictionary in scene["steps"]:
			for c: Dictionary in s.get("choice", []):
				ok = _check(c.get("hand", "wave") in ["wave", "give", "both"], "unknown gesture in “%s”" % c["text"]) and ok
	room.free()
	return ok


## The suit's wrist screen is on the left sleeve too, and comes before the eyes
## when the air runs low.
func test_the_wrist_screen_can_be_read() -> bool:
	var room := _room()
	room.player.enter_mode(WorkshopPlayer.WALK)
	_run(room, 0.6)
	var watch := room.hands.left._watch
	var ok := _check(watch != null and room.hands.right._watch == null, "no screen on the sleeve")
	for mi: MeshInstance3D in watch.get_children():
		ok = _check(mi.mesh.get_faces().size() / 3 > 500, "%s was cut away: %d faces" % [mi.mesh.surface_get_material(0).resource_name, mi.mesh.get_faces().size() / 3]) and ok
	var half := tan(deg_to_rad(room.camera.fov) * 0.5)
	var low := watch.position.y / -watch.position.z / half
	room._on_upkeep("air", true)
	_run(room, 0.9)
	var at := room.hands.global_transform.affine_inverse() * watch.global_position
	var out := room.hands.global_basis.inverse() * watch.global_basis.z.normalized()
	ok = _check(Vector2(at.x, at.y).length() / -at.z / half < 0.75 and out.angle_to(-at) < deg_to_rad(30.0), "it cannot be read: at %s, looking %s (before: %.2f)" % [at, out, low]) and ok
	_run(room, 3.0)
	ok = _check(room.hands.left.position.y < -0.2, "the arm stays up") and ok
	room.free()
	return ok


## The tools in use hang on the belt while the player is about, and lie on the
## bench or in the hands while the player sits there; never in both places.
func test_the_small_tools_go_with_the_player() -> bool:
	var room := _room()
	var belt := room.player.body.belt
	var t := room.tools
	var ok := true
	t.set_owned(["hammer"])
	room.player.enter_mode(WorkshopPlayer.WALK)
	_run(room, 0.6)
	ok = _check(belt.tools() == ["hammer", "chisel"], "on the belt: %s" % [belt.tools()]) and ok
	ok = _check(not t.nodes["hammer"].visible and not t._chisel.visible, "they lie on the bench as well") and ok
	t.set_owned(["hammer", "mallet", "wedge", "brush", "probe", "drill"])
	_run(room, 0.6)
	ok = _check(belt.tools() == ["hammer", "chisel", "brush", "probe"], "bought ones are not on the belt: %s" % [belt.tools()]) and ok
	ok = _check(t.nodes["drill"].visible and t.nodes["mallet"].visible and not t.nodes["brush"].visible, "the rail shows the wrong tools") and ok
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 0.8)
	ok = _check(belt.tools().is_empty() and t.nodes["hammer"].visible and t._chisel.visible and t.nodes["brush"].visible, "the belt is not emptied at the bench: %s" % [belt.tools()]) and ok
	ok = _check(t.choose("mallet"), "no mallet") and ok
	_run(room, 0.8)
	room.player.enter_mode(WorkshopPlayer.WALK)
	_run(room, 0.8)
	ok = _check(belt.tools().has("mallet") and not belt.tools().has("hammer") and t.nodes["hammer"].visible, "the mallet stays behind: %s" % [belt.tools()]) and ok
	# they give way to the leg behind them and never go through it
	for p: String in belt.hung:
		var h: BeltTools.Hung = belt.hung[p]
		belt.step(0.02, Basis.IDENTITY, Vector3.ZERO, {"l": Quaternion.IDENTITY, "r": Quaternion.IDENTITY})
		ok = _check(absf(h.out) < 0.3, "%s stands off the belt" % h.id) and ok
		var way := 1.0 if BeltTools.PLACES[p][1] < 1.2 else -1.0
		var leg := Quaternion(Vector3.RIGHT, -0.45 * way)
		belt.step(0.02, Basis.IDENTITY, Vector3.ZERO, {"l": leg, "r": leg})
		ok = _check(h.out > 0.12, "%s goes through the leg: %.2f" % [h.id, h.out]) and ok
	room.free()
	return ok


## Everything the room can draw: node and surface -> its material, with all the
## switches that choose the material's shader.
static func _drawn(room: Node) -> Dictionary:
	var kinds := {}
	var out := {}
	for n: GeometryInstance3D in room.find_children("*", "GeometryInstance3D", true, false):
		var worn: Array[Material] = [n.material_override, n.material_overlay]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			for i in (n as MeshInstance3D).mesh.get_surface_count():
				worn.append((n as MeshInstance3D).get_active_material(i))
		for i in worn.size():
			var m := worn[i]
			if m != null and not kinds.has(m):
				var switches := ""
				for p: Dictionary in m.get_property_list():
					if p["type"] in [TYPE_BOOL, TYPE_INT] and p["usage"] & PROPERTY_USAGE_STORAGE:
						switches += "%s=%s " % [p["name"], m.get(p["name"])]
				kinds[m] = "%d %s" % [m.get_instance_id(), switches]
			out["%d %s %d" % [n.get_instance_id(), n.name, i]] = kinds.get(m, "")
	return out


## What is drawn when somebody sits down or gets up is there since the room was
## built. A mesh, a material or a switch of its shader that comes and goes there
## makes the graphics card build its programs anew at every rise.
func test_sitting_down_and_getting_up_builds_nothing_anew() -> bool:
	var ok := true
	for held: String in ["hammer", "mallet", "wedge", "brush"]:
		var room := _room()
		room.player.enter_mode(WorkshopPlayer.WALK)
		_run(room, 0.6)
		var first := _drawn(room)
		room.player.enter_mode(WorkshopPlayer.BENCH)
		_run(room, 0.6)
		room.tools.choose(held)
		_run(room, 0.6)
		for mode: String in [WorkshopPlayer.WALK, WorkshopPlayer.BENCH, WorkshopPlayer.WALK]:
			var before := _drawn(room)
			room.player.enter_mode(mode)
			_run(room, 0.6)
			var after := _drawn(room)
			for k: String in before:
				if not after.has(k):
					ok = _check(false, "%s, %s: %s is gone" % [held, mode, k]) and ok
				elif after[k] != before[k]:
					ok = _check(false, "%s, %s: %s changes its material" % [held, mode, k]) and ok
			for k: String in after:
				if not before.has(k):
					ok = _check(false, "%s, %s: %s is new" % [held, mode, k]) and ok
		room.free()
	return ok


## The pointer jumps from one side of the stone to the other: the hammer turns
## round on the way, and its arm goes around the one with the chisel.
func test_hammer_and_chisel_change_places_without_touching() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var work := gb.split
	gb.set_process(false)
	work.set_process(false)
	(room.get_viewport() as Window).size = Vector2i(1280, 720)
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 1.0)
	gb.instant = false
	gb._leaning = "split"
	_run(room, 1.0)
	var cam := room.get_viewport().get_camera_3d()
	cam.fov = gb.view_of("split")[1]
	cam.global_transform = gb.global_transform * (gb.view_of("split")[0] as Transform3D)
	var low := [Vector2(720, 496), Vector2(760, 464), Vector2(680, 496)]
	var others := [Vector2(640, 368), Vector2(720, 464), Vector2(600, 368), Vector2(640, 496), Vector2(720, 496), Vector2(560, 440)]
	var ok := true
	var moves := 0
	for id: String in ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi"]:
		for turn: int in ([2, 0] if id == "standart_gri" else [2]):
			seed(turn * 11 + 2)
			gb._rng.seed = turn * 17 + 3
			gb.set_active_shell(id)
			gb.active.rotation.y = turn * 2.1
			room.tools.choose({"kumtasi_kehribar": "mallet", "arduvaz_mavi": "wedge"}.get(id, "hammer"))
			room.tools._flying.clear()
			for a: Vector2 in low:
				for b: Vector2 in others:
					for way: Array in [[a, b], [b, a]]:
						work._mouse = way[0]
						work._look_for_place()
						if work.aim.is_empty():
							continue
						for i in 24:
							work._ready_tools(1.0 / 24.0)
						work._mouse = way[1]
						work._look_for_place()
						if work.aim.is_empty():
							continue
						moves += 1
						var worst := {"deep": -INF}
						for i in 5:
							work._ready_tools(1.0 / 60.0)
							work._ready_tools(1.0 / 60.0)
							room.hands.step(1.0)
							var o := Gap.overlap(Gap.shapes(room.hands.right), Gap.shapes(room.hands.left))
							if o["deep"] > worst["deep"]:
								worst = o
						ok = _check(worst["deep"] < 0.004, "%s, turn %d, %s to %s: %.3f m inside each other (%s)" % [id, turn, way[0], way[1], worst["deep"], worst.get("what", "")]) and ok
	ok = _check(moves > 90, "only %d moves" % moves) and ok
	room.free()
	return ok


## The wrist screen on the bare arm is cut out of the figure: nothing of what is
## next to it there comes along as splinters, and its case has a back.
func test_the_wrist_screen_comes_off_the_figure_clean() -> bool:
	var ok := true
	for who: String in ["deniz", "asya", "emre", "kemal"]:
		var body := PlayerBody.new()
		(Engine.get_main_loop() as SceneTree).root.add_child(body)
		body.setup(CharacterData.colours(CharacterData.look(who)), 3)
		var watch := body.watch()
		ok = _check(watch.get_child_count() == 2, "%s: %d pieces" % [who, watch.get_child_count()]) and ok
		for mi: MeshInstance3D in watch.get_children():
			var a := mi.mesh.surface_get_arrays(0)
			var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var part := GlbModels.parts(a[Mesh.ARRAY_VERTEX], index)
			var faces := {}
			for t in range(0, index.size(), 3):
				faces[part[index[t]]] = faces.get(part[index[t]], 0) + 1
			ok = _check(faces.values() == [index.size() / 3] and index.size() > 1500, "%s: parts of %s faces" % [who, faces.values()]) and ok
			# closed all round, seen from the arm too
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var open := {}
			for t in range(0, index.size(), 3):
				for k in 3:
					var here := (at[index[t + k]] * 20000.0).round()
					var there := (at[index[t + (k + 1) % 3]] * 20000.0).round()
					if not open.erase([there, here]):
						open[[here, there]] = true
			ok = _check(open.is_empty(), "%s: %d open edges" % [who, open.size()]) and ok
		watch.free()
		body.free()
	return ok


## Sitting down, the hands stay with the player until the bench is in reach.
func test_hands_wait_for_the_bench_while_sitting_down() -> bool:
	var room := _room()
	var p := room.player
	p.enter_mode(WorkshopPlayer.WALK)
	p.global_position = room.geode_bench.global_transform * Vector3(0.9, 0.0, 2.4)
	_run(room, 0.6)
	p._glide_to(WorkshopPlayer.BENCH)
	var ok := _check(p.is_transitioning(), "the player is on the way")
	var frames := 0
	for i in 200:
		if not p.is_transitioning():
			break
		p._process(1.0 / 60.0)
		room.hands.step(1.0 / 60.0)
		frames += 1
		for h: PlayerHand in [room.hands.right, room.hands.left]:
			var off := p.camera.global_position.distance_to(h.global_position)
			ok = _check(off < 1.05, "frame %d: a hand is %.2f m from the eyes" % [i, off]) and ok
		var o := Gap.overlap(Gap.shapes(room.hands.right), Gap.shapes(room.hands.left))
		ok = _check(o["deep"] < 0.004, "frame %d: %.3f m inside each other (%s)" % [i, o["deep"], o["what"]]) and ok
	ok = _check(frames > 5 and not p.is_transitioning(), "%d frames on the way" % frames) and ok
	_run(room, 1.0)
	for pair: Array in [[room.hands.right, room.geode_bench.hammer, "hammer"], [room.hands.left, room.geode_bench.chisel, "chisel"]]:
		var e := _grip_error(pair[0], pair[1], pair[2])
		ok = _check(e.x < 0.001 and e.y < 0.5, "%s in hand: %.4f m, %.1f deg" % [pair[2], e.x, e.y]) and ok
	room.free()
	return ok


## The brush goes to every side of a crystal that lies in the left hand, near
## the eyes and far from them: the two hands never touch.
func test_the_brushing_hand_keeps_clear_of_the_one_that_holds() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var f := gb.fine
	gb.set_process(false)
	f.set_process(false)
	(room.get_viewport() as Window).size = Vector2i(1280, 720)
	room.player.enter_mode(WorkshopPlayer.BENCH)
	_run(room, 0.5)
	var cam := room.camera
	cam.fov = gb.view_of("hand")[1]
	cam.global_transform = gb.global_transform * (gb.view_of("hand")[0] as Transform3D)
	var ok := true
	for pair: Array in [["standart_gri", "quartz"], ["demir_murdum", "bismuth"], ["kumtasi_kehribar", "selenite"]]:
		gb.set_active_shell(pair[0], {"mineral": pair[1], "seed": 24})
		for i in 12:
			if gb.state in [GeodeBench.State.IDLE, GeodeBench.State.CRACKING]:
				gb.press()
		gb.press()
		if not _check(f.stage == FineWork.Stage.CLEAN and gb.mineral == StringName(pair[1]), "%s is not in the hand: %s" % [pair[1], gb.mineral]):
			ok = false
			break
		var seen := 0
		for tool: String in ["toothbrush", "spray"]:
			f.take(tool)
			f._fly.clear()
			for turn in 2:
				f._turn = Basis.from_euler(Vector3(0.42 + turn * 0.9, -0.35 + turn * 2.4, 0.0))
				for far: float in [FineWork.NEAREST, FineWork.FARTHEST]:
					f._dist = far
					f.stone.transform = f.held_place()
					var mid := cam.unproject_position(gb.global_transform * (f.stone.transform * (StoneHold.middle(f.mineral) * f._size())))
					for k in 9:
						f._mouse = mid + Vector2(k % 3 - 1, k / 3 - 1) * 66.0
						f._on = f._under_pointer()
						if not f._on.is_empty():
							seen += 1
						f.nodes[tool].transform = f._want(tool)
						room.hands.step(1.0)
						room.hands.step(1.0)
						var o := Gap.overlap(Gap.shapes(room.hands.right), Gap.shapes(room.hands.left))
						ok = _check(o["deep"] < 0.002, "%s, %s at %s: %s are %.0f mm in each other" % [pair[1], tool, f._mouse, o["what"], float(o["deep"]) * 1000.0]) and ok
		ok = _check(seen > 20, "%s: the pointer met the crystal only %d times" % [pair[1], seen]) and ok
		gb.collect()
	(room.get_viewport() as Window).size = Vector2i(64, 64)
	room.free()
	return ok
