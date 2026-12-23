extends RefCounted
## Taking a stone in the hand (StoneHold): it leaves its place, lies in the
## palm, turns with the mouse and goes back; on foot the centre dot finds the
## stones in the tray and on the racks. Headless.

const STEP := 1.0 / 60.0


func _check(ok: bool, what: String) -> bool:
	if not ok:
		print("    failed: ", what)
	return ok


func _room(depo := false) -> WorkshopRoom:
	var s := GameState.new(5)
	for i in 5:
		s.add_stone([&"amethyst", &"citrine", &"ruby", &"lapis", &"turquoise"][i], ["temiz", "kusursuz", "catlak"][i % 3], 90 + 10 * i)
	if depo:
		s.rooms[Vector2i(-1, 0)] = "depo"
		s.store_tray("shelf")
		for i in 3:
			s.add_stone(&"quartz")
		s.store_tray("stack")
		for i in 2:
			s.add_stone(&"malachite")
	var room := WorkshopRoom.new()
	room.state = s
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.build()
	for n: Node in [room.player, room.hands, room.hold, room.rooms]:
		n.set_process(false)
		n.set_physics_process(false)
	room.geode_bench.instant = true
	return room


func _run(room: WorkshopRoom, seconds: float) -> void:
	for i in int(seconds / STEP):
		room.hold.step(STEP) if room.hold.open else null
		room.hands.step(STEP)


func test_a_stone_from_the_tray_comes_into_the_palm_and_goes_back() -> bool:
	var room := _room()
	var h := room.hold
	room.player.enter_mode(WorkshopPlayer.BENCH)
	var all := h.stones_in("bench").filter(func(e: Dictionary) -> bool: return e["id"] >= 0)
	var ok := _check(all.size() == 5, "%d stones of the tray can be taken" % all.size())
	var e: Dictionary = all[1]
	var node: Node3D = e["node"]
	ok = _check(h.take(e) and h.open and room.player.busy, "the stone is not taken") and ok
	_run(room, 1.6)
	ok = _check(not node.visible, "it still lies in the tray") and ok
	var held := h.get_node("Held") as Node3D
	var cam := room.camera.global_transform
	var c := cam.affine_inverse() * (held.global_transform * StoneHold.middle(e["mineral"]))
	ok = _check(c.z < -0.2 and c.z > -0.6 and absf(c.x) < 0.1 and absf(c.y) < 0.1, "it is held at %s" % c) and ok
	for turn: Vector2 in [Vector2.ZERO, Vector2(0.8, 0.3), Vector2(-1.7, 1.2), Vector2(0.4, -2.2)]:
		h._spin(turn)
		_run(room, 0.5)
		var palm := room.hands.left.global_transform
		var at := palm * Vector3(0, PlayerHand.PALM.y, PlayerHand.PALM.z)
		var out := -palm.basis.y.normalized()
		var low := INF
		for p in StoneHold.outline(e["mineral"]):
			low = minf(low, (held.global_transform * p - at).dot(out))
		ok = _check(absf(low) < 0.004, "turned by %s it floats %.1f mm over the palm" % [turn, low * 1000.0]) and ok
	h.leave()
	_run(room, 1.0)
	ok = _check(not h.open and not room.player.busy and node.visible and h._node == null and h._going.is_empty(), "it does not go back") and ok
	room.free()
	return ok


func test_the_next_stone_comes_and_the_last_goes_home() -> bool:
	var room := _room()
	var h := room.hold
	room.player.enter_mode(WorkshopPlayer.BENCH)
	h.take(h.stones_in("bench")[0])
	_run(room, 1.0)
	var first: Node3D = h.now()["node"]
	var n := h.list.size()
	h.other(1)
	_run(room, 1.0)
	var ok := _check(n == 5 and h.index == 1 and first.visible and not (h.now()["node"] as Node3D).visible, "after the first of %d comes number %d" % [n, h.index])
	h.other(-1)
	h.other(-1)
	_run(room, 1.0)
	ok = _check(h.index == n - 1 and h._going.is_empty() and first.visible, "round the other way: %d" % h.index) and ok
	h.leave()
	_run(room, 1.0)
	ok = _check(room.tray_stones().values().all(func(v: Array) -> bool: return (v[1] as Node3D).visible), "a stone is missing from the tray") and ok
	room.free()
	return ok


func test_the_samples_on_the_mat_can_be_looked_at() -> bool:
	var room := _room()
	var h := room.hold
	room.player.enter_mode(WorkshopPlayer.BENCH)
	var mat := h.stones_in("bench").filter(func(e: Dictionary) -> bool: return e["id"] < 0)
	var ok := _check(mat.size() == 4, "%d samples" % mat.size())
	for e: Dictionary in mat:
		var p := room.camera.unproject_position((e["at"] as Transform3D).origin + Vector3(0, float(e["size"]) * 0.7, 0))
		var got := h.under(p)
		ok = _check(not got.is_empty() and got.get("node") == e["node"], "a click on the %s finds %s" % [e["mineral"], got.get("mineral", "nothing")]) and ok
	ok = _check(h.take(mat[2]) and h.list.size() == 4, "a sample is not taken") and ok
	h.leave()
	_run(room, 1.0)
	room.free()
	return ok


func test_on_foot_the_dot_finds_stones_and_e_takes_them() -> bool:
	var room := _room(true)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.physics_frame
	var p := room.player
	var h := room.hold
	var ok := true
	p.position = Vector3(-0.5, 0, 0.95)
	var tray := h.stones_in("bench").filter(func(e: Dictionary) -> bool: return e["id"] >= 0)
	p.look_at_point((tray[0]["at"] as Transform3D).origin + Vector3(0, 0.015, 0))
	ok = _check(p.current_target() == "stone", "over the tray the dot is on '%s'" % p.current_target()) and ok
	p.look_at_point(Vector3(0.45, 0.95, 0.1))
	ok = _check(p.current_target() == "workbench", "beside it the dot is on '%s'" % p.current_target()) and ok
	for place: String in ["shelf", "stack"]:
		var lies := h.stones_in(place)
		ok = _check(lies.size() == {"shelf": 5, "stack": 3}[place], "%d stones in the %s" % [lies.size(), place]) and ok
		var at: Vector3 = (lies[0]["at"] as Transform3D).origin
		var c := RoomSets.centre(Vector2i(-1, 0))
		var way := Vector3(c.x - at.x, 0, 0).normalized() if place == "shelf" else Vector3(0, 0, 1)
		p.position = Vector3(at.x, 0, at.z) + way * 0.95
		p.look_at_point(at + Vector3(0, float(lies[0]["size"]) * 0.7, 0))
		ok = _check(p.current_target() == "stone", "before the %s the dot is on '%s'" % [place, p.current_target()]) and ok
		ok = _check(p.interact() and h.open and h.now()["place"] == place, "E does not take a stone from the %s" % place) and ok
		_run(room, 1.2)
		ok = _check(room.rooms._lifted == int(h.now()["id"]), "the %s still shows it" % place) and ok
		h.leave()
		_run(room, 1.0)
		ok = _check(room.rooms._lifted == -1 and not h.open and not p.busy, "it does not go back to the %s" % place) and ok
	room.free()
	return ok
