extends RefCounted
## Space: up, slowly down again, and everything that may be in the way of it.

const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(ok: bool, what: String) -> bool:
	if not ok:
		printerr(what)
	return ok


func _room(third := true) -> WorkshopRoom:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	var p := room.player
	p.set_physics_process(false)
	p.set_process(false)
	p.set_third(third, true)
	p.position = Vector3(2.6, 0, 2.0)
	p.yaw = PI / 2.0                         # facing -X: a long free run across the room
	p.facing = p.yaw + PI
	p.body.place(p.position, p.facing)
	return room


func _go(p: WorkshopPlayer, n: int, wish := Vector2.ZERO, sprint := false) -> void:
	for i in n:
		p.move_step(STEP, wish, sprint)
		p._follow(STEP)
		p.move_body(STEP)


func test_a_jump_goes_high_and_takes_its_time() -> bool:
	var ok := true
	for third: bool in [true, false]:
		var room: WorkshopRoom = await _room(third)
		var p := room.player
		_go(p, 5)
		var eye := p.camera.position.y
		var stood := p.body._hips_at.y
		ok = _check(p.jump() and p.leap == "down", "it does not begin") and ok
		var top := 0.0
		var seen := 0.0
		var hips := 0.0
		var boots := 0.0
		var up := 0
		var began := -1
		for i in 160:
			_go(p, 1)
			top = maxf(top, p.hop)
			seen = maxf(seen, p.camera.position.y - eye)
			hips = maxf(hips, p.body._hips_at.y - stood)
			var l: PlayerBody.Foot = p.body._feet["l"]
			var r: PlayerBody.Foot = p.body._feet["r"]
			boots = maxf(boots, minf(l.high, r.high))
			if p.leap == "air":
				up += 1
				if began < 0:
					began = i
		ok = _check(top > 0.80 and top <= p.jump_height + 0.01, "it goes %.2f m high" % top) and ok
		ok = _check(up * STEP > 1.2 and up * STEP < 1.5, "%.2f s in the air" % (up * STEP)) and ok
		ok = _check(began * STEP < 0.25, "it takes %.2f s to leave the floor" % (began * STEP)) and ok
		ok = _check(absf(hips - top) < 0.03 and boots > 0.65, "the figure goes up %.2f, its boots %.2f" % [hips, boots]) and ok
		ok = _check(seen > (0.35 if third else 0.80), "the view goes up only %.2f" % seen) and ok
		ok = _check(p.leap == "" and p.hop == 0.0 and absf(p.camera.position.y - eye) < 0.02 and p.position.y < 0.01, "it does not come to rest") and ok
		for s: String in PlayerBody.SIDES:
			var f: PlayerBody.Foot = p.body._feet[s]
			ok = _check(not f.loose and f.t < 0.0 and f.high == 0.0 and absf(f.roll) < 0.02, "the %s boot is not down" % s) and ok
		room.free()
	return ok


## Standing, walking and running: no bone turns at once, the hips do not jump,
## and whoever ran goes on running.
func test_the_figure_is_smooth_through_a_jump() -> bool:
	var ok := true
	for way in 3:
		var room: WorkshopRoom = await _room()
		var p := room.player
		var b := p.body
		p.position = Vector3(3.6, 0, 2.0)
		b.place(p.position, p.facing)
		var wish := Vector2(0, -1) if way > 0 else Vector2.ZERO
		_go(p, 25 if way > 0 else 5, wish, way == 2)
		var was := {}
		var thuds := [0]
		b.stepped.connect(func(_f: String, hard: float) -> void: thuds[0] += int(hard > 1.0))
		p.jump()
		for i in 125:
			_go(p, 1, wish, way == 2)
			for n: String in ["thigh_l", "thigh_r", "shin_l", "shin_r", "arm_l", "arm_r", "fore_l", "fore_r"]:
				var q := b.skeleton.get_bone_pose_rotation(b._bones[n])
				if was.has(n) and rad_to_deg(q.angle_to(was[n])) > 32.0:
					ok = _check(false, "way %d, frame %d (%s): %s turns %.0f degrees at once" % [way, i, p.leap, n, rad_to_deg(q.angle_to(was[n]))])
				was[n] = q
			if was.has("hips") and absf(b._hips_at.y - float(was["hips"])) / STEP > 3.0:
				ok = _check(false, "way %d, frame %d: the hips go at %.1f m/s" % [way, i, (b._hips_at.y - float(was["hips"])) / STEP])
			was["hips"] = b._hips_at.y
		ok = _check(thuds[0] >= 1, "nobody hears it come down") and ok
		room.free()
	return ok


func test_a_low_door_keeps_the_head_down() -> bool:
	var room: WorkshopRoom = await _room(false)
	var p := room.player
	var beam := StaticBody3D.new()
	beam.collision_layer = WorkshopPlayer.LAYER_WORLD
	var c := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 1.0, 3.0)
	c.shape = box
	beam.add_child(c)
	beam.position = Vector3(0.2, 2.25 + 0.5, 2.0)
	room.add_child(beam)
	await _tree().physics_frame
	var ok := true
	p.position = Vector3(3.6, 0, 2.0)
	_go(p, 25, Vector2(0, -1), true)
	p.jump()
	var passed := false
	var top := 0.0
	for i in 90:
		_go(p, 1, Vector2(0, -1), true)
		top = maxf(top, p.hop)
		if absf(p.position.x - 0.2) < 0.30:
			passed = true
			ok = _check(p.hop < 2.25 - WorkshopPlayer.HELMET + 0.04, "under the beam it is %.2f m up" % p.hop) and ok
	ok = _check(passed and top > 0.4, "it did not come through, or not in the air (%.2f)" % top) and ok
	room.free()
	return ok


func test_what_is_asked_for_in_the_air_happens_on_the_floor() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var used: Array[String] = []
	p.player_interacted.connect(func(id: String) -> void: used.append(id))
	p.position = Vector3(0.1, 0, 1.15)
	p.look_at_point(room.geode_bench.global_position + Vector3(0, 0.1, 0))
	_go(p, 5)
	p.look_at_point(room.geode_bench.global_position + Vector3(0, 0.1, 0))
	var ok := _check(p.current_target() == "workbench", "the bench is not in reach: " + p.current_target())
	p.jump()
	_go(p, 20)
	p.look_at_point(room.geode_bench.global_position + Vector3(0, 0.1, 0))
	ok = _check(p.leap == "air" and p.interact() and used.is_empty() and p.mode == WorkshopPlayer.WALK, "%s, %.2f m up: it points at %s, used %s, %s" % [p.leap, p.hop, p.current_target(), used, p.mode]) and ok
	for i in 120:
		if not p.is_transitioning():
			_go(p, 1)
			if p.leap == "air":
				p.look_at_point(room.geode_bench.global_position + Vector3(0, 0.1, 0))
	ok = _check(used == ["workbench"] and p.is_transitioning() and p.hop == 0.0, "after it nothing happened: %s" % [used]) and ok
	p.enter_mode("bench")
	ok = _check(not p.jump() and p.leap == "", "it jumps at the bench") and ok
	# a page opens in the air: it comes down behind it
	p.enter_mode("walk")
	p.position = Vector3(2.6, 0, 2.0)
	_go(p, 5)
	p.jump()
	_go(p, 40)
	ok = _check(p.hop > 0.5, "it is not up there") and ok
	p.set_busy(true)
	ok = _check(not p.jump(), "it jumps behind a page") and ok
	for i in 120:
		p._physics_process(STEP)
	ok = _check(p.leap == "" and p.hop == 0.0, "behind the page it hangs %.2f m up" % p.hop) and ok
	p.set_busy(false)
	room.free()
	return ok


func test_space_is_the_key() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	_go(p, 3)
	var e := InputEventKey.new()
	e.physical_keycode = KeyMap.key_of("drone_up") as Key
	e.pressed = true
	p._unhandled_input(e)
	var ok := _check(p.leap == "down", "Space does nothing")
	# too early for the next one: it follows as soon as the boots are down
	_go(p, 87)
	p._unhandled_input(e)
	ok = _check(p.leap == "air" and p._soon > 0.0, "it is %s, %.2f m up" % [p.leap, p.hop]) and ok
	_go(p, 12)
	ok = _check(p.leap in ["down", "push"], "the second jump does not come: " + p.leap) and ok
	room.free()
	return ok
