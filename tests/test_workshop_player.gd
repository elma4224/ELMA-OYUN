extends RefCounted
## Walking the workshop (WALK) and sitting at the bench (BENCH): the camera
## glide and its spam safety, hand input only at the bench, a closed room
## that holds the player in, the E hooks, and the fourth wall with its door.
## These tests run in the live tree and wait for physics frames.

const STEP := 1.0 / 60.0


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A workshop in the tree, physics settled, the player frozen so the test
## alone moves it.
func _room(mode := WorkshopPlayer.WALK) -> WorkshopRoom:
	var room := WorkshopRoom.new()
	room.start_mode = mode
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	room.player.set_physics_process(false)
	room.player.set_process(false)
	return room


func _key(room: WorkshopRoom, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	room.get_viewport().push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	room.get_viewport().push_input(up)


func _click(room: WorkshopRoom, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = at
	ev.global_position = at
	ev.pressed = true
	room.get_viewport().push_input(ev, true)
	var up := ev.duplicate() as InputEventMouseButton
	up.pressed = false
	room.get_viewport().push_input(up, true)


func _hover(room: WorkshopRoom, at: Vector2, rel := Vector2.ZERO) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	ev.relative = rel
	room.get_viewport().push_input(ev, true)


## Runs the camera glide to its end, one frame at a time; returns the frames.
func _finish_glide(p: WorkshopPlayer) -> int:
	var n := 0
	while p.is_transitioning() and n < 600:
		p.advance(STEP)
		n += 1
	return n


## World point on the active geode's shell at its sweet spot.
func _sweet_point(gb: GeodeBench) -> Vector3:
	return gb.to_global(gb.active.position + gb.sweet_dir() * float(gb.active.get_meta("radius")))


func test_walk_to_bench_and_back_glides_and_ignores_spam() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var gb := room.geode_bench
	var modes: Array = []
	var used: Array = []
	var hits := [0]
	p.mode_changed.connect(func(m: String) -> void: modes.append(m))
	p.player_interacted.connect(func(id: String) -> void: used.append(id))
	gb.geode_hit.connect(func(_i: int, _m: int, _s: bool, _g: String, _r: String, _p: Vector3) -> void: hits[0] += 1)
	var ok := p.mode == "walk" and p.mouse_captured and not gb.input_enabled and p.hud.dot.visible and not p.hud.stand.visible
	ok = ok and is_equal_approx(p.camera.fov, p.walk_fov) and p.camera.transform.is_equal_approx(p.eye_transform())
	# from the spawn point the bench is out of reach: E does nothing
	_key(room, KEY_E)
	ok = ok and not p.is_transitioning() and used.is_empty()
	# step up to the bench and look at the mat
	p.position = Vector3(0.1, 0.0, 1.15)
	p.look_at_point(Vector3(0.0, Workbench.TOP_Y, 0.05))
	var eye := p.eye_transform()
	ok = ok and p.current_target() == "workbench"
	_key(room, KEY_E)
	ok = ok and p.is_transitioning() and used == ["workbench"] and modes.is_empty() and not gb.input_enabled and not p.hud.dot.visible
	# spam while the camera glides: nothing changes course, nothing hits the geode
	var frames := 0
	for i in 6:
		_key(room, KEY_E)
		_key(room, KEY_Q)
		_key(room, KEY_SPACE)
		_click(room, Vector2(640, 360))
		p.advance(STEP)
		frames += 1
	var mid := p.camera.transform.origin
	ok = ok and p.is_transitioning() and mid.distance_to(eye.origin) > 0.001 and mid.distance_to(room.bench_transform().origin) > 0.001
	frames += _finish_glide(p)
	var want := int(ceil(p.transition_time / STEP))
	if absi(frames - want) > 1:
		push_error("glide took %d frames, expected about %d" % [frames, want])
		ok = false
	ok = ok and modes == ["bench"] and p.mode == "bench" and used == ["workbench"]
	ok = ok and p.camera.transform.is_equal_approx(room.bench_transform()) and is_equal_approx(p.camera.fov, WorkshopRoom.BENCH_VIEW[2])
	ok = ok and gb.input_enabled and not p.mouse_captured and p.hud.stand.visible and not p.hud.dot.visible
	ok = ok and hits[0] == 0 and gb.state == GeodeBench.State.IDLE
	# E at the bench does nothing; Q stands up again, spam ignored on the way
	_key(room, KEY_E)
	ok = ok and not p.is_transitioning() and used == ["workbench"]
	_key(room, KEY_Q)
	ok = ok and p.is_transitioning() and not gb.input_enabled
	for i in 6:
		_key(room, KEY_Q)
		_key(room, KEY_E)
		_key(room, KEY_SPACE)
		p.advance(STEP)
	_finish_glide(p)
	ok = ok and modes == ["bench", "walk"] and p.mode == "walk" and p.mouse_captured and not gb.input_enabled
	ok = ok and p.camera.transform.is_equal_approx(eye) and is_equal_approx(p.camera.fov, p.walk_fov)
	ok = ok and p.position.is_equal_approx(Vector3(0.1, 0.0, 1.15)) and p.hud.dot.visible and hits[0] == 0 and used == ["workbench"]
	room.free()
	return ok


func test_geode_takes_hand_input_only_at_the_bench() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var gb := room.geode_bench
	gb.instant = true
	gb.set_active_shell("demir_murdum")
	var hits := [0]
	gb.geode_hit.connect(func(_i: int, _m: int, _s: bool, _g: String, _r: String, _p: Vector3) -> void: hits[0] += 1)
	var spot := _sweet_point(gb)
	# WALK: Space, a click, the cursor over the hidden spot, direct calls: nothing
	_key(room, KEY_SPACE)
	_click(room, Vector2(640, 360))
	_hover(room, p.camera.unproject_position(spot))
	gb.press()
	var ok: bool = hits[0] == 0 and gb.hit_index == 0 and gb.state == GeodeBench.State.IDLE
	ok = ok and gb._last_probe < -999.0 and not gb.probe_at(spot, 50.0)
	# BENCH: the same input works as before
	p.enter_mode("bench")
	_key(room, KEY_SPACE)
	ok = ok and hits[0] == 1 and gb.hit_index == 1
	_click(room, p.camera.unproject_position(spot))
	ok = ok and hits[0] == 2 and gb.hit_index == 2
	_hover(room, p.camera.unproject_position(spot))
	ok = ok and gb._last_probe > -999.0
	ok = ok and gb.probe_at(spot, gb._last_probe + gb.probe_cooldown + 0.1)
	# back to WALK: locked again, and a waiting press is dropped
	p.enter_mode("walk")
	_key(room, KEY_SPACE)
	ok = ok and hits[0] == 2 and not gb.has_pending()
	room.free()
	return ok


func test_room_is_closed_and_holds_the_player() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var ok := true
	for n in ["RoomBounds/Floor", "RoomBounds/Ceiling", "RoomBounds/BackWall", "RoomBounds/FrontWall", "RoomBounds/SideWallL", "RoomBounds/SideWallR", "RoomBounds/Shelf", "WorkbenchBody/Box0", "StorageCratesBody/Box0", "StorageCratesBody/Box1", "OreBinBody/Box0", "SideCrateBody/Box0"]:
		var cs := room.get_node_or_null(n) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D):
			push_error("missing collision: %s" % n)
			ok = false
	ok = ok and (room.get_node("RoomBounds") as StaticBody3D).collision_layer == WorkshopPlayer.LAYER_WORLD
	for b in ["WorkbenchBody", "StorageCratesBody", "OreBinBody", "SideCrateBody"]:
		ok = ok and (room.get_node(b) as StaticBody3D).collision_layer == WorkshopPlayer.LAYER_PROPS
	ok = ok and p.collision_mask == WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	var r := p.body_radius
	ok = ok and absf(p.eye_height - 1.6) < 0.03 and absf(p.body_height - 1.72) < 0.01 and absf(r - 0.3) < 0.01
	# the spawn point touches nothing
	var space := room.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = (p.get_node("Body") as CollisionShape3D).shape
	q.transform = Transform3D(Basis.IDENTITY, WorkshopRoom.SPAWN + Vector3(0, p.body_height / 2.0 + 0.01, 0))
	q.collision_mask = WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	ok = ok and space.intersect_shape(q).is_empty()
	# rays from the middle of the room hit a wall, floor or ceiling in every direction
	var centre := Vector3(0, 1.4, WorkshopRoom.WALL_Z + WorkshopRoom.SIDE_LEN / 2.0)
	for i in 48:
		for el in [-70.0, -30.0, 0.0, 30.0, 70.0]:
			var d := Vector3(sin(TAU * i / 48.0), 0, cos(TAU * i / 48.0)).rotated(Vector3(cos(TAU * i / 48.0), 0, -sin(TAU * i / 48.0)), deg_to_rad(el))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(centre, centre + d * 8.0, WorkshopPlayer.LAYER_WORLD))
			if hit.is_empty() or (hit.position as Vector3).distance_to(centre) > 4.0:
				push_error("open towards %s" % d)
				ok = false
	# walk into every wall, the bench and the floor props: always stopped in time
	var x_max := WorkshopRoom.ROOM_W / 2.0 - WorkshopRoom.SIDE_CLEAR - r
	var z_min := WorkshopRoom.WALL_Z + WorkshopRoom.BACK_CLEAR + r
	var z_max := WorkshopRoom.FRONT_Z - WorkshopRoom.FRONT_CLEAR - r
	var runs := [
		[WorkshopRoom.SPAWN, Vector2(0, -1), "bench"],
		[WorkshopRoom.SPAWN, Vector2(0, 1), "front"],
		[Vector3(0, 0, 2.0), Vector2(-1, 0), "left"],
		[Vector3(0, 0, 2.0), Vector2(1, 0), "right"],
		[Vector3(-2.3, 0, 1.4), Vector2(0, -1), "crate stack"],
		[Vector3(-1.65, 0, 1.4), Vector2(0, -1), "single crate"],
		[Vector3(2.05, 0, 1.4), Vector2(0, -1), "ore bin"],
		[Vector3(2.75, 0, 1.4), Vector2(0, -1), "side crate"],
		[Vector3(1.25, 0, 1.4), Vector2(0, -1), "beside the bench"],
		[Vector3(0, 0, 2.0), Vector2(-1, 1), "front left corner"],
		[Vector3(0, 0, 2.0), Vector2(1, 1), "front right corner"],
		[Vector3(0.5, 0, 1.6), Vector2(1, -1), "between bench and ore bin"],
	]
	for run in runs:
		p.position = run[0]
		p.velocity = Vector3.ZERO
		p.yaw = 0.0
		var moved := 0.0
		for s in 300:
			var before := p.position
			p.move_step(STEP, run[1], s % 2 == 0)
			moved += before.distance_to(p.position)
			var pos := p.position
			var inside := absf(pos.x) <= x_max + 0.01 and pos.z >= z_min - 0.01 and pos.z <= z_max + 0.01 and pos.y > -0.02 and pos.y < 0.05
			for b in room.blockers:
				var box: AABB = room.blockers[b]
				var dx := maxf(maxf(box.position.x - pos.x, pos.x - box.end.x), 0.0)
				var dz := maxf(maxf(box.position.z - pos.z, pos.z - box.end.z), 0.0)
				if Vector2(dx, dz).length() < r - 0.02:
					inside = false
			if not inside:
				push_error("%s: the player got through at %s" % [run[2], pos])
				ok = false
				break
		if moved < 0.3:
			push_error("%s: the player did not walk" % run[2])
			ok = false
	# head-on runs end right at the wall faces (stopped, not stuck far away)
	p.position = WorkshopRoom.SPAWN
	p.velocity = Vector3.ZERO
	for s in 200:
		p.move_step(STEP, Vector2(0, 1))
	ok = ok and absf(p.position.z - z_max) < 0.03
	room.free()
	return ok


func test_walking_feels_soft_and_the_view_is_clamped() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	p.position = Vector3(2.6, 0, 2.0)
	p.yaw = PI / 2.0                         # facing -X: a long free run across the room
	var ok := true
	var speeds: Array = []
	for s in 60:
		p.move_step(STEP, Vector2(0, -1))
		speeds.append(Vector2(p.velocity.x, p.velocity.z).length())
	# soft start: not at full speed after one frame, at walk speed within a second
	ok = ok and speeds[0] < p.walk_speed * 0.3 and absf(speeds[59] - p.walk_speed) < 0.01
	for s in 30:
		p.move_step(STEP, Vector2(0, -1), true)
	ok = ok and Vector2(p.velocity.x, p.velocity.z).length() > p.walk_speed + 0.5
	# let go: slows down over a few frames, standing still within half a second
	p.move_step(STEP, Vector2.ZERO)
	ok = ok and Vector2(p.velocity.x, p.velocity.z).length() > 1.0
	for s in 30:
		p.move_step(STEP, Vector2.ZERO)
	ok = ok and Vector2(p.velocity.x, p.velocity.z).length() < 0.001
	# head bob: small while walking, none with it switched off
	p.position = Vector3(2.6, 0, 2.0)
	p.velocity = Vector3.ZERO
	var lowest := INF
	var highest := -INF
	for s in 90:
		p.move_step(STEP, Vector2(0, -1))
		var y := p.eye_transform().origin.y - p.position.y
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
	ok = ok and highest - lowest > 0.01 and highest - lowest <= 2.0 * p.head_bob_amp + 0.001
	p.head_bob_enabled = false
	ok = ok and is_equal_approx(p.eye_transform().origin.y - p.position.y, p.eye_height)
	# the mouse looks around freely sideways, at most 75 degrees up or down
	p.enter_mode("walk")
	p.pitch = 0.0
	_hover(room, Vector2(640, 360), Vector2(300, -5000))
	ok = ok and is_equal_approx(rad_to_deg(p.pitch), p.pitch_limit_deg) and absf(p.yaw) > 0.0
	_hover(room, Vector2(640, 360), Vector2(0, 9000))
	ok = ok and is_equal_approx(rad_to_deg(p.pitch), -p.pitch_limit_deg)
	# Esc frees the mouse while walking, a click takes it back; at the bench Esc does nothing
	_key(room, KEY_ESCAPE)
	ok = ok and not p.mouse_captured
	var yaw := p.yaw
	_hover(room, Vector2(640, 360), Vector2(200, 0))
	ok = ok and p.yaw == yaw                 # a free mouse does not turn the view
	_click(room, Vector2(640, 360))
	ok = ok and p.mouse_captured
	p.enter_mode("bench")
	_key(room, KEY_ESCAPE)
	ok = ok and not p.mouse_captured and p.mode == "bench"
	room.free()
	return ok


func test_e_hooks_report_what_the_player_uses() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var used: Array = []
	p.player_interacted.connect(func(id: String) -> void: used.append(id))
	var ok := true
	var spots := [
		[Vector3(0.1, 0, 1.15), Vector3(0.0, Workbench.TOP_Y, 0.05), "workbench"],
		[Vector3(-2.0, 0, 1.0), (room.get_node("StorageCratesBody/Box0") as Node3D).position, "storage_crates"],
		[Vector3(-1.65, 0, 0.9), (room.get_node("StorageCratesBody/Box1") as Node3D).position, "storage_crates"],
		[Vector3(2.05, 0, 1.0), (room.get_node("OreBinBody/Box0") as Node3D).position, "geode_crate"],
		[Vector3(2.75, 0, 1.0), (room.get_node("SideCrateBody/Box0") as Node3D).position, ""],
		[Vector3(0, 0, 2.0), Vector3(-3.0, 1.2, 2.0), ""],
		[WorkshopRoom.SPAWN, Vector3(0.0, Workbench.TOP_Y, 0.0), ""],
	]
	for s in spots:
		p.enter_mode("walk")
		p.position = s[0]
		p.look_at_point(s[1])
		used.clear()
		var id: String = s[2]
		p._update_target()
		var hint_ok: bool = p.hud.hint.visible == (id != "") and p.hud.hint.text == WorkshopPlayer.HINTS.get(id, "")
		var seen := p.current_target()
		var did := p.interact()
		if seen != id or did != (id != "") or used != ([id] if id != "" else []) or not hint_ok:
			push_error("looking at %s from %s: got '%s', used %s, hint '%s'" % [s[1], s[0], seen, used, p.hud.hint.text])
			ok = false
		# only the bench starts the glide; the crates and the ore bin just report
		ok = ok and p.is_transitioning() == (id == "workbench")
		_finish_glide(p)
	# at the bench, E uses nothing
	p.enter_mode("bench")
	used.clear()
	ok = ok and not p.interact() and used.is_empty()
	room.free()
	return ok


func test_fourth_wall_and_airlock_close_the_room() -> bool:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	var ok := true
	var front := room.get_node_or_null("FrontWall") as Node3D
	var door := room.get_node_or_null("FrontWall/AirlockDoor") as Node3D
	if front == null or door == null:
		room.free()
		return false
	ok = ok and is_equal_approx(front.position.z, WorkshopRoom.FRONT_Z) and is_equal_approx(absf(front.rotation_degrees.y), 180.0)
	var counts := {}
	for ch in door.get_children():
		var base := String(ch.name).replace("@", "").rstrip("0123456789")
		counts[base] = counts.get(base, 0) + 1
	for part in ["Frame", "Seal", "Leaf", "HandlePanel", "Handle", "Sill", "StatusLight", "StatusLightHousing", "Lintel", "Surround"]:
		if not counts.has(part):
			push_error("airlock door has no %s" % part)
			ok = false
	# the wall spans the whole room, floor to ceiling; the door stands inside the
	# collision face, so nothing pokes through it
	var pts := MeshKit.points(front)
	var box := AABB(pts[0], Vector3.ZERO)
	for v in pts:
		box = box.expand(v)
	ok = ok and box.position.x <= -WorkshopRoom.ROOM_W / 2.0 + 0.01 and box.end.x >= WorkshopRoom.ROOM_W / 2.0 - 0.01
	ok = ok and box.position.y <= 0.001 and box.end.y >= WorkshopRoom.ROOM_H - 0.1
	ok = ok and box.position.z >= WorkshopRoom.FRONT_Z - WorkshopRoom.FRONT_CLEAR and box.end.z <= WorkshopRoom.FRONT_Z + 0.06
	# floor and ceiling reach it, four corner posts close the corners
	for n in ["Floor", "Ceiling"]:
		var far := -INF
		for v in MeshKit.points(room.get_node(n)):
			far = maxf(far, v.z)
		ok = ok and far >= WorkshopRoom.FRONT_Z
	for n in ["CornerPostBackL", "CornerPostBackR", "CornerPostFrontL", "CornerPostFrontR"]:
		ok = ok and room.get_node_or_null(n) is MeshInstance3D
	# palette: cream frame, terracotta seal, slate handle panel, dim cyan light;
	# never pure white or pure black anywhere on the wall
	ok = ok and _has_colour(door.get_node("Frame"), StationMats.WHITE) and _has_colour(door.get_node("Seal"), StationMats.ORANGE)
	ok = ok and _has_colour(door.get_node("HandlePanel"), StationMats.ANTHRACITE)
	var lens := (door.get_node("StatusLight") as MeshInstance3D).material_override as StandardMaterial3D
	ok = ok and lens.emission.is_equal_approx(StationMats.LED_CYAN) and lens.emission_energy_multiplier <= 1.0
	for mi in front.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var arr := mesh.surface_get_arrays(s)
			if arr[Mesh.ARRAY_COLOR] == null:
				continue
			for c in arr[Mesh.ARRAY_COLOR]:
				if (c.r > 0.98 and c.g > 0.98 and c.b > 0.98) or (c.r < 0.02 and c.g < 0.02 and c.b < 0.02):
					push_error("%s uses pure white or black" % mi.name)
					ok = false
					break
	room.free()
	return ok


func _has_colour(n: Node, col: Color) -> bool:
	var mi := n as MeshInstance3D
	for c in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		if Vector3(c.r - col.r, c.g - col.g, c.b - col.b).length() < 0.06:
			return true
	return false
