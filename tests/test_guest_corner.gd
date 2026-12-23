extends RefCounted
## The visitors' corner by the airlock: presents stand on their boards without
## touching each other, only those that were given can be seen and used, the
## crate holds the stones that went in, and it all fits where it hangs.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	room.state = GameRoot.fresh(5)
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	room.player.set_physics_process(false)
	room.player.set_process(false)
	return room


func _box_of(n: Node3D, space: Node3D) -> AABB:
	var out := AABB()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var b := space.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


func test_presents_stand_on_their_boards_and_keep_apart() -> bool:
	var room := await _room()
	var c := room.guests
	var ok := _check(GuestCorner.SPOTS.keys().all(func(id: String) -> bool: return GiftData.GIFTS.has(id)) and GuestCorner.SPOTS.size() == GiftData.GIFTS.size(), "every present has a place")
	var boxes := {}
	for id: String in GuestCorner.SPOTS:
		var g := c.get_node(id.capitalize()) as Node3D
		var b := _box_of(g, c)
		boxes[id] = b
		var at: Vector3 = GuestCorner.SPOTS[id]
		if id != "quilt":
			ok = _check(absf(b.position.y - at.y) < 0.004, "%s stands %.3f off its board" % [id, b.position.y - at.y]) and ok
		ok = _check(b.position.z > 0.0 and b.end.z < 0.27 and absf(b.get_center().x) + b.size.x / 2.0 < 0.63, "%s sticks out: %s" % [id, b]) and ok
		ok = _check(b.end.y < at.y + 0.36, "%s is too tall for its board: %.2f" % [id, b.end.y - at.y]) and ok
	for a: String in boxes:
		for b: String in boxes:
			if a < b:
				ok = _check(not (boxes[a] as AABB).grow(-0.004).intersects((boxes[b] as AABB).grow(-0.004)), "%s touches %s" % [a, b]) and ok
	# the shelf fits on the wall between the alcove and the door
	var shelf := _box_of(c.get_node("GuestShelf"), room)
	ok = _check(shelf.position.x > Hangar.ALCOVES[0].y + 0.03 and shelf.end.x < Hangar.DOOR_SPAN.x - 0.03, "the shelf hangs at %s" % shelf) and ok
	room.free()
	return ok


func test_only_what_was_given_is_there() -> bool:
	var room := await _room()
	var c := room.guests
	var st := room.state
	var shown := func() -> Array: return GuestCorner.SPOTS.keys().filter(func(id: String) -> bool: return (c.get_node(id.capitalize()) as Node3D).visible)
	var ok := _check((shown.call() as Array).is_empty() and c.touch("bowl") == "", "an empty shelf at first")
	st.gifts.append("bowl")
	st.gift_added.emit("bowl")
	ok = _check(shown.call() == ["bowl"], "the bowl stands there: %s" % [shown.call()]) and ok
	# E finds it, and only it
	await _tree().physics_frame
	await _tree().physics_frame
	var hit := func(id: String) -> String:
		var to: Vector3 = c.global_transform * (GuestCorner.SPOTS[id] + Vector3(0, 0.07, 0))
		var q := PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.1, -1.6), to, WorkshopPlayer.LAYER_PROPS | WorkshopPlayer.LAYER_WORLD)
		var r := room.get_world_3d().direct_space_state.intersect_ray(q)
		return "" if r.is_empty() else String((r["collider"] as Node).get_meta("interact_id", String((r["collider"] as Node).name)))
	ok = _check(hit.call("bowl") == "gift:bowl" and not String(hit.call("doorstone")).begins_with("gift"), "E finds %s and %s" % [hit.call("bowl"), hit.call("doorstone")]) and ok
	ok = _check(room.player.hints["gift:bowl"] == "Oyma kâse, Ubzum'dan [E]", "its line: %s" % room.player.hints["gift:bowl"]) and ok
	room.free()
	return ok


## Every present does its small thing and ends as it stood.
func test_every_present_does_something_and_comes_to_rest() -> bool:
	var room := await _room()
	var c := room.guests
	c.show_gifts(GiftData.ids())
	var ok := true
	var before := {}
	for id: String in GuestCorner.SPOTS:
		before[id] = _box_of(c.get_node(id.capitalize()), c)
		var tone := c.touch(id)
		ok = _check(ResourceLoader.exists(UiSounds.path_of(tone)), "%s has no sound (%s)" % [id, tone]) and ok
	ok = _check(not c.lit, "the lantern goes out") and ok
	for i in 12:
		await _tree().process_frame
	var moved := GuestCorner.SPOTS.keys().filter(func(id: String) -> bool: return id != "lantern" and not (before[id] as AABB).is_equal_approx(_box_of(c.get_node(id.capitalize()), c)))
	ok = _check(moved.size() >= 6, "these moved: %s" % [moved]) and ok
	# a second touch in the middle starts over from the proper place
	for id: String in GuestCorner.SPOTS:
		c.touch(id)
	for t: Tween in c._moves.values():
		t.custom_step(12.0)
	for id: String in GuestCorner.SPOTS:
		var b := _box_of(c.get_node(id.capitalize()), c)
		ok = _check((before[id] as AABB).position.distance_to(b.position) < 0.002 and (before[id] as AABB).size.distance_to(b.size) < 0.002, "%s ends at %s, stood at %s" % [id, b, before[id]]) and ok
	ok = _check(c.lit, "and the lantern is lit again") and ok
	room.free()
	return ok


func test_the_crate_shows_what_went_in() -> bool:
	var room := await _room()
	var c := room.guests
	var st := room.state
	var crate := c.get_node("GuestCrate") as Node3D
	var ok := _check(not crate.visible and c._crate_solid.disabled, "no list, no crate")
	st.stats["cracked"] = 60
	st.stats["visits"] = 6
	st.play_time = 7200.0
	st.trust["zib"] = 12
	st.visit_over({"kind": "talk", "who": "zib"})
	ok = _check(crate.visible and not c._crate_solid.disabled and c.stones_shown() == 0, "the crate came with the list") and ok
	for i in (st.guest_list["lines"] as Array).size():
		var x: Dictionary = st.guest_list["lines"][i]
		st.stones.append({"id": 700 + i, "mineral": x["mineral"], "quality": "temiz", "grams": 100, "polished": false, "clean": 1.0, "place": "tray"})
	st.fill_crate()
	ok = _check(c.stones_shown() > 2 and c.stones_shown() == GuestList.filled(st.guest_list).x, "%d stones in it, %s went in" % [c.stones_shown(), GuestList.filled(st.guest_list)]) and ok
	# a full one: the stones stay between its walls, not above the posts by more than half
	var l := st.guest_list.duplicate(true)
	for x: Dictionary in l["lines"]:
		x["count"] = GuestList.MOST
		x["have"] = GuestList.MOST
	while (l["lines"] as Array).size() < 6:
		(l["lines"] as Array).append({"mineral": "selenite", "count": 5, "have": 5, "quality": ""})
	c.show_list(l)
	var most := AABB()
	for m: MeshInstance3D in c._stones:
		if m.visible:
			var b := c.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
			most = b if most.size == Vector3.ZERO else most.merge(b)
	ok = _check(c.stones_shown() == 30 and most.position.x > -0.35 and most.end.x < 0.35 and most.position.z > 0.06 and most.end.z < 0.5 and most.end.y < 0.52, "a full crate holds %d in %s" % [c.stones_shown(), most]) and ok
	st.guest_list["until"] = 0.0
	st.tick(0.1)
	ok = _check(not crate.visible and c.stones_shown() == 0, "and it is taken away") and ok
	room.free()
	return ok
