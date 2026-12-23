extends RefCounted
## The rooms that dock to the workshop: every place on the plan gives a closed
## room, doors open when the player comes and let them through, nothing stands
## in a doorway, the racks and cases show what is stored, the reader reads.

const LAYOUT := {Vector2i(-1, 0): "depo", Vector2i(2, 0): "lab", Vector2i(-1, 1): "yatak", Vector2i(2, 1): "sera", Vector2i(3, 0): "kubbe", Vector2i(3, 1): "dron"}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room(layout := LAYOUT) -> WorkshopRoom:
	var st := GameState.new(1)
	st.rooms = layout.duplicate()
	var room := WorkshopRoom.new()
	room.state = st
	_tree().root.add_child(room)
	room.player.set_physics_process(false)
	room.player.set_process(false)
	room.rooms.set_process(false)
	for i in 2:
		await _tree().physics_frame
	return room


## Walks the body straight from `a` toward `b`; returns where it ends up.
func _walk(room: WorkshopRoom, a: Vector3, b: Vector3) -> Vector3:
	var p := room.player
	p.position = a
	var way := (b - a) * Vector3(1, 0, 1)
	var steps := ceili(way.length() / 0.05)
	for i in steps:
		p.move_and_collide(way / steps)
	return p.position


func test_doors_lead_from_the_hall_into_every_room() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := _check(room.rooms.rooms.size() == 6 and room.rooms.ways.size() == 9, "%d rooms, %d ways" % [room.rooms.rooms.size(), room.rooms.ways.size()])
	for w: Dictionary in room.rooms.ways:
		var from: Vector3 = w["from"]
		var to: Vector3 = w["to"]
		var along := (to - from).normalized()
		var end := _walk(room, from - along * 0.62, to + along * 0.62)
		ok = _check(end.distance_to((to + along * 0.62) * Vector3(1, 0, 1) + Vector3(0, end.y, 0)) < 0.12, "the way %s -> %s is blocked: stopped at %s" % [w["a"], w["b"], end]) and ok
		# and back again
		end = _walk(room, to + along * 0.62, from - along * 0.62)
		ok = _check(Vector2(end.x - from.x, end.z - from.z).length() > 0.5 and (end - from).dot(along) < 0.0, "no way back %s -> %s" % [w["b"], w["a"]]) and ok
	room.free()
	return ok


func test_a_door_opens_for_the_player_and_shuts_again() -> bool:
	var room: WorkshopRoom = await _room({Vector2i(-1, 0): "depo"})
	var r := room.rooms
	var w: Dictionary = r.ways[0]
	var depo := r.room_of("depo")
	var ok := true
	room.player.position = Vector3(0, 0, 3.0)
	r.step(1.0)
	ok = _check(w["open"] == 0.0 and not depo.visible and r.hall_shown and r.here == StationRooms.HALL, "the storage room should be shut and out of sight") and ok
	room.player.position = (w["from"] as Vector3) + Vector3(0.8, 0, 0)
	r.step(0.2)
	ok = _check(w["open"] > 0.2 and w["open"] < 1.0 and depo.visible, "the door does not begin to slide") and ok
	r.step(0.6)
	var leaf := (w["doors"][0] as RoomDoor).leaves[1]
	ok = _check(w["open"] == 1.0 and leaf.position.x > RoomDoor.OPEN.x / 2.0, "the door does not open all the way") and ok
	room.player.position = RoomSets.centre(Vector2i(-1, 0)) + Vector3(-1.8, 0, 1.0)
	for i in 10:
		r.step(0.1)
	ok = _check(w["open"] == 0.0 and depo.visible and not r.hall_shown and r.here == Vector2i(-1, 0), "from inside only the storage room should be drawn") and ok
	ok = _check(not room.hangar.get_node("Floor").visible and room.hangar.space.visible, "the hall should rest, space should not") and ok
	room.free()
	return ok


func test_rooms_are_closed_and_their_doorways_free() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	var space := room.get_world_3d().direct_space_state
	for cell: Vector2i in LAYOUT:
		var r := room.rooms.rooms[cell] as StationRoom
		# a body can never leave the room other than by its doors
		for i in 24:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
			var from := r.position + Vector3(0, 2.5, 0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 9.0, WorkshopPlayer.LAYER_WORLD))
			var at: Vector3 = r.transform.affine_inverse() * (hit.get("position", Vector3.INF) as Vector3)
			ok = _check(not hit.is_empty() and absf(at.x) < RoomSets.W / 2.0 and absf(at.z) < RoomSets.D / 2.0, "%s has a hole toward %s" % [r.id, dir]) and ok
		# no furniture in front of a door, built or not
		for s: String in StationRoom.SIDES:
			var free_box := RoomSets.dock(s) * AABB(Vector3(-0.55, 0.02, 0.1), Vector3(1.1, 2.0, 0.95))
			for n: String in r.boxes:
				ok = _check(not (r.boxes[n] as AABB).intersects(free_box), "%s: %s stands in the doorway %s" % [r.id, n, s]) and ok
		# nothing stands in the wall or in another piece
		var inside := AABB(Vector3(-RoomSets.W / 2.0, -0.05, -RoomSets.D / 2.0), Vector3(RoomSets.W, RoomSets.TOP + 0.1, RoomSets.D))
		for n: String in r.boxes:
			ok = _check(inside.encloses(r.boxes[n]), "%s: %s reaches through the wall: %s" % [r.id, n, r.boxes[n]]) and ok
			for m: String in r.boxes:
				if m > n:
					ok = _check(not (r.boxes[n] as AABB).grow(-0.02).intersects((r.boxes[m] as AABB).grow(-0.02)), "%s: %s stands in %s" % [r.id, n, m]) and ok
	room.free()
	return ok


func test_what_can_be_used_can_be_reached() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	var hooks := {}
	for cell: Vector2i in LAYOUT:
		var r := room.rooms.rooms[cell] as StationRoom
		for b: StaticBody3D in r.find_children("*", "StaticBody3D", true, false):
			var id: String = b.get_meta("interact_id", "")
			if id != "":
				hooks[id] = true
				ok = _check(WorkshopPlayer.HINTS.has(id), "no hint for %s" % id) and ok
	for id in ["stone_rack", "stone_stack", "order_desk", "save_desk", "tea_rack", "crystal_reader", "drone_stand_1", "drone_stand_2", "drift_map", "telescope"]:
		ok = _check(hooks.has(id), "nothing in the rooms answers to %s" % id) and ok
	room.free()
	return ok


func test_every_place_on_the_plan_can_take_a_room() -> bool:
	var ok := true
	# a chain to both ends of the plan, in both rows, with doors between the rows
	var layout := {Vector2i(-1, 0): "depo", Vector2i(-2, 0): "yatak", Vector2i(-3, 0): "sera", Vector2i(-3, 1): "lab", Vector2i(-2, 1): "dron", Vector2i(-1, 1): "kubbe"}
	var room: WorkshopRoom = await _room(layout)
	ok = _check(room.rooms.ways.size() == 9, "ways on the left: %d" % room.rooms.ways.size()) and ok
	var boxes: Array[AABB] = []
	for cell: Vector2i in layout:
		var c := RoomSets.centre(cell)
		var b := AABB(c - Vector3(RoomSets.W / 2.0, 0, RoomSets.D / 2.0), Vector3(RoomSets.W, 3.0, RoomSets.D))
		for o in boxes:
			ok = _check(not b.intersects(o), "two rooms share the same place") and ok
		boxes.append(b)
		ok = _check(b.end.x < -Hangar.HALF_W, "a room stands in the hall") and ok
	for w: Dictionary in room.rooms.ways:
		var gap := (w["to"] as Vector3).distance_to(w["from"])
		ok = _check(absf(gap - (1.08 if w["a"] == StationRooms.HALL else 0.72)) < 0.01, "a tunnel of %.2f m" % gap) and ok
		var inner := (w["doors"][1] as RoomDoor).global_position
		ok = _check(inner.distance_to(w["to"]) < 0.02, "the doors of %s and %s do not face each other: %s, %s" % [w["a"], w["b"], inner, w["to"]]) and ok
	room.free()
	return ok


func test_racks_and_cases_show_the_stored_stones() -> bool:
	var room: WorkshopRoom = await _room({Vector2i(-1, 0): "depo"})
	var st := room.state
	var depo := room.rooms.room_of("depo")
	var ok := _check(_count(depo.get_node("Shown_shelf")) == 0 and depo.get_node("Cases").get_child_count() == 4, "an empty store should show empty racks and four empty cases")
	for i in 95:
		st.stones.append({"id": 1000 + i, "mineral": ["quartz", "ruby", "lapis"][i % 3], "place": "shelf" if i < 30 else "stack"})
	st.stones_changed.emit()
	ok = _check(_count(depo.get_node("Shown_shelf")) == 30, "30 stones on the racks, %d shown" % _count(depo.get_node("Shown_shelf"))) and ok
	ok = _check(depo.get_node("Cases").get_child_count() == 7, "65 stones need 7 cases") and ok
	# a dirty one and a cracked one look it, the clean ones stay as they are
	for s: Dictionary in st.stones:
		s["quality"] = "temiz"
		s["clean"] = 1.0
	st.stones[0]["clean"] = 0.2
	st.stones[1]["quality"] = "kirik"
	st.stones_changed.emit()
	var looks := {}
	for mi: MultiMeshInstance3D in depo.get_node("Shown_shelf").get_children():
		var kind := String(mi.name).rstrip("0123456789")
		looks[kind] = int(looks.get(kind, 0)) + 1
	ok = _check(looks == {"quartz": 2, "ruby": 1, "ruby_broken": 1, "lapis": 1} and _count(depo.get_node("Shown_shelf")) == 30, "worn stones should have a look of their own: %s" % [looks]) and ok
	# every stone lies inside the shelf's room
	for i in GameState.SHELF_SIZE:
		var p := StationRooms.rack_spot(depo, i)
		ok = _check(absf(p.x) < RoomSets.W / 2.0 and p.y > 0.5 and p.y < 2.0, "rack place %d is at %s" % [i, p]) and ok
	room.free()
	return ok


func _count(g: Node) -> int:
	var n := 0
	for mi: MultiMeshInstance3D in g.get_children():
		n += mi.multimesh.instance_count
	return n


## Stones of a kind lie side by side on the racks, the dearest at eye level.
func test_the_shelf_is_sorted_by_kind() -> bool:
	var st := GameRoot.fresh(5)
	st.rooms = {Vector2i(-1, 0): "depo"}
	for i in 4:
		for m: StringName in [&"quartz", &"ruby", &"citrine"]:
			st.stones.append({"id": st.stones.size() + 1, "mineral": String(m), "quality": "temiz", "grams": 100, "polished": false, "place": "shelf"})
	var room := WorkshopRoom.new()
	room.state = st
	_tree().root.add_child(room)
	var kinds: Array = room.rooms._sorted("shelf").map(func(a: Array) -> String: return a[1])
	var ok := _check(kinds.slice(0, 4) == ["ruby", "ruby", "ruby", "ruby"] and kinds.slice(8) == ["quartz", "quartz", "quartz", "quartz"], "the racks are not sorted: %s" % [kinds])
	for i in 4:
		var y := StationRooms.rack_spot(room.rooms.room_of("depo"), i).y
		ok = _check(y > 1.0 and y < 1.6, "the first stones lie at %.2f m, not before the eyes" % y) and ok
	room.free()
	return ok


func test_the_reader_opens_a_found_memory() -> bool:
	var room: WorkshopRoom = await _room({Vector2i(2, 0): "lab"})
	var st := room.state
	var r := room.rooms
	var ok := _check(r.waiting_crystal() == "" and not r.read(func(_id: String) -> void: pass), "an empty reader must not read")
	st.memories["su_canlari"] = "found"
	st.memory_changed.emit("su_canlari", "found")
	ok = _check(r.waiting_crystal() == "su_canlari", "the crystal should wait in the reader") and ok
	var got := [""]
	ok = _check(r.read(func(id: String) -> void:
		got[0] = id
		st.open_memory(id)), "the reader does not start") and ok
	for i in 30:
		r.step(0.1)
	ok = _check(got[0] == "su_canlari" and st.memories["su_canlari"] == "open" and r.waiting_crystal() == "", "the memory was not read: %s" % got[0]) and ok
	await _tree().process_frame                                    # the read crystal is gone now, and its glow with it
	st.memories["teras"] = "found"
	st.memory_changed.emit("teras", "found")
	var glow := room.find_child("CrystalGlow", true, false) as OmniLight3D
	room.light.set_power(0.0)
	var dim := glow.light_energy
	room.light.set_power(1.0)
	ok = _check(dim < glow.light_energy * 0.5, "the next crystal does not dim with the ship: %.2f of %.2f" % [dim, glow.light_energy]) and ok
	room.free()
	return ok


func test_the_dome_lets_the_station_drift() -> bool:
	var st := GameState.new(1)
	var ok := _check(st.zone_block("kiyi") != "" and not st.set_zone("kiyi"), "without the dome nobody can steer")
	st.rooms = {Vector2i(-1, 0): "kubbe"}
	st.energy = 0.9
	ok = _check(st.set_zone("kiyi") and st.zone == "kiyi" and absf(st.energy - 0.7) < 0.001, "drifting should take a fifth of the energy") and ok
	st.energy = 0.1
	ok = _check(not st.set_zone("sayfa"), "too little energy, but it drifts") and ok
	for z: String in GameState.ZONES:
		var sum := 0.0
		for part: float in st.shell_share(z).values():
			sum += part
		ok = _check(absf(sum - 1.0) < 0.001, "the shares of %s add up to %.2f" % [z, sum]) and ok
	return ok


func test_the_greenhouse_dries_tea_for_visitors() -> bool:
	var st := GameState.new(1)
	st.tick(GameState.TEA_TIME + 1.0)
	var ok := _check(st.tea == 0, "no tea without a greenhouse")
	st.rooms = {Vector2i(-1, 0): "sera"}
	for i in 5:
		st.tick(GameState.TEA_TIME + 1.0)
	ok = _check(st.tea == GameState.TEA_MAX, "tea: %d" % st.tea) and ok
	var again := GameState.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	ok = _check(again.tea == GameState.TEA_MAX, "the tea is not saved") and ok
	return ok
