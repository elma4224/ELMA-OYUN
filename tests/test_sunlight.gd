extends RefCounted
## What the lights leave out of their shadow maps to spare the computer must
## not show: a thing the sun can touch is always in its map.


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


## The same question asked the slow way: from points in the box back along the
## sunbeam to the window wall.
func _lit(p: Vector3) -> bool:
	var t := (p.z - Hangar.WIN_Z) / RoomLight.SUN_DIR.z
	if t < 0.0:
		return false
	var q := p - RoomLight.SUN_DIR * t
	for w: Vector2 in Hangar.WINDOWS:
		if q.x > w.x + 0.24 and q.x < w.y - 0.24 and absf(q.y - Hangar.WIN_CY) < RoomLight.WINDOW.y / 2.0:
			return true
	return Vector2(q.x - (Hangar.PORTHOLE.x + Hangar.PORTHOLE.y) / 2.0, q.y - Hangar.WIN_CY).length() < RoomLight.PORT_R


func test_whatever_a_sunbeam_meets_is_in_its_map() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	var lit := 0
	var spared := 0
	for i in 4000:
		var size := Vector3(rng.randf_range(0.05, 1.6), rng.randf_range(0.05, 1.6), rng.randf_range(0.05, 1.2))
		var box := AABB(Vector3(rng.randf_range(-7.0, 7.0), rng.randf_range(0.0, 3.0), rng.randf_range(-5.0, 6.0)), size)
		var touched := false
		for k in 40:
			touched = touched or _lit(box.position + size * Vector3(rng.randf(), rng.randf(), rng.randf()))
		lit += 1 if touched else 0
		spared += 0 if RoomLight.in_the_sun(box) else 1
		if touched and not RoomLight.in_the_sun(box):
			ok = _check(false, "the sun falls on %s and it would throw no shadow" % box) and ok
	return _check(lit > 300 and spared > 1500, "of 4000 boxes %d lit, %d left out" % [lit, spared]) and ok


func test_the_furniture_in_the_shade_is_left_out() -> bool:
	var room := (load("res://scenes/workshop_room.tscn") as PackedScene).instantiate() as WorkshopRoom
	_tree().root.add_child(room)
	var sun := room.light.sun
	var ok := _check(sun.shadow_caster_mask & RoomLight.SHADE_LAYER == 0 and sun.shadow_caster_mask & 1 == 1 and sun.shadow_caster_mask & RoomLight.BLOCKER_LAYER != 0, "the sun's mask")
	var count := [0, 0]
	for gi: GeometryInstance3D in room.props.find_children("*", "GeometryInstance3D", true, false):
		var shade: bool = gi.layers == RoomLight.SHADE_LAYER
		count[0 if shade else 1] += 1
		if shade:
			var box := gi.global_transform * gi.get_aabb()
			for i in 27:
				var p := box.position + box.size * Vector3(i % 3, (i / 3) % 3, i / 9) / 2.0
				ok = _check(not _lit(p), "%s stands in the sun and throws no shadow" % room.get_path_to(gi)) and ok
	ok = _check(count[0] > 60, "only %d of %d are left out" % [count[0], count[0] + count[1]]) and ok
	# nothing else notices: every lamp of the room lights them, every camera sees them
	for l: Light3D in room.find_children("*", "Light3D", true, false):
		if l.light_cull_mask & 1 and l != sun:
			ok = _check(l.light_cull_mask & RoomLight.SHADE_LAYER != 0, "%s does not light the furniture in the shade" % l.name) and ok
			ok = _check(not l.shadow_enabled or l.shadow_caster_mask & RoomLight.SHADE_LAYER != 0, "%s: they throw no shadow" % l.name) and ok
	for c: Camera3D in room.find_children("*", "Camera3D", true, false):
		ok = _check(c.cull_mask & 1 == 0 or c.cull_mask & RoomLight.SHADE_LAYER != 0, "%s does not see them" % c.name) and ok
	room.free()
	return ok
