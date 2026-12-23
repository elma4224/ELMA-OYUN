extends RefCounted
## Walking the workshop (WALK) and sitting at the bench (BENCH): the camera
## glide and its spam safety, hand input only at the bench, a closed hangar
## that holds the player in (alcoves included), the E hooks, and the airlock
## wall with its door and alcoves.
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
	return gb.to_global(gb.active.transform * (gb._surface(gb.active, gb.sweet_dir())[0] as Vector3))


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
	gb.set_active_shell("standart_gri")
	var hits := [0]
	gb.geode_hit.connect(func(_i: int, _m: int, _s: bool, _g: String, _r: String, _p: Vector3) -> void: hits[0] += 1)
	var spot := _sweet_point(gb)
	# WALK: Space, a click, the cursor over the hidden spot, direct calls: nothing
	_key(room, KEY_SPACE)
	_click(room, Vector2(640, 360))
	_hover(room, p.camera.unproject_position(spot))
	gb.press()
	var free := func() -> bool: return gb.split.phase == SplitWork.Phase.FREE and gb.split.taps == 0
	var ok: bool = hits[0] == 0 and gb.hit_index == 0 and gb.state == GeodeBench.State.IDLE and free.call()
	# BENCH: a short press is a light tap, a held one strikes
	p.enter_mode("bench")
	_finish_glide(p)
	for i in 2000:                                 # hammer and chisel come off the belt
		if not room.tools.is_flying(gb.hammer) and not room.tools.is_flying(gb.chisel):
			break
		await _tree().process_frame
	var at := p.camera.unproject_position(gb.to_global(gb.active.position + Vector3(0, 0.01, 0.05)))
	_hover(room, at)
	_click(room, at)
	ok = ok and gb.split.phase == SplitWork.Phase.DOWN
	for i in 60:
		gb.split.step(STEP)
	ok = ok and gb.split.taps == 1 and hits[0] == 0 and gb.integrity == 100
	gb.press()                                     # a whole good blow, without the hand
	for i in 90:
		gb.split.step(STEP)
	ok = ok and hits[0] == 1 and gb.hit_index == 1
	# back to WALK: locked again, and a waiting press is dropped
	p.enter_mode("walk")
	_key(room, KEY_SPACE)
	gb.press()
	ok = ok and hits[0] == 1 and gb.split.taps == 1 and not gb.has_pending()
	room.free()
	return ok


func test_room_is_closed_and_holds_the_player() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var ok := true
	var names := ["RoomBounds/Floor", "RoomBounds/Ceiling", "RoomBounds/WindowWall", "RoomBounds/SideWallL", "RoomBounds/SideWallR", "RoomBounds/VaultL", "RoomBounds/VaultR", "RoomBounds/AirlockWall0", "RoomBounds/AirlockWall1", "RoomBounds/AirlockWall2", "WorkbenchBody/Box0", "Props/CrateLarge/CrateLargeBody/Box0", "Props/TradeKiosk/TradeKioskBody/Box0", "Props/OreBin/OreBinBody/Box0", "Props/ResearchConsole/ResearchConsoleBody/Box0", "AirlockDoorBody/Box0"]
	for s in ["L", "R"]:
		for part in ["SideA", "SideB", "Back", "Top"]:
			names.append("RoomBounds/Alcove%s%s" % [s, part])
	for n in names:
		var cs := room.get_node_or_null(n) as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D):
			push_error("missing collision: %s" % n)
			ok = false
	ok = ok and (room.get_node("RoomBounds") as StaticBody3D).collision_layer == WorkshopPlayer.LAYER_WORLD
	for b in ["WorkbenchBody", "Props/CrateLarge/CrateLargeBody", "Props/OreBin/OreBinBody", "Props/DroneDesk/DroneDeskBody", "AirlockDoorBody"]:
		ok = ok and (room.get_node(b) as StaticBody3D).collision_layer == WorkshopPlayer.LAYER_PROPS
	ok = ok and p.collision_mask == WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	var r := p.body_radius
	ok = ok and absf(p.eye_height - 1.6) < 0.03 and absf(p.body_height - 1.72) < 0.01 and absf(r - 0.3) < 0.01
	# where the body may stand: the hall inside its collision faces, and the two alcoves
	var x_max := Hangar.HALF_W - Hangar.SIDE_CLEAR - r
	var z_min := Hangar.WIN_Z + Hangar.WIN_CLEAR + r
	var z_max := Hangar.DOOR_Z - Hangar.DOOR_CLEAR - r
	var alcove_end := Hangar.DOOR_Z + Hangar.ALCOVE_D - Hangar.ALCOVE_CLEAR - r
	# walk into every wall, corner, alcove, the bench and the floor props: always stopped in time
	var runs := [
		[WorkshopRoom.SPAWN, Vector2(0, -1), "bench"],
		[WorkshopRoom.SPAWN, Vector2(0, 1), "airlock door"],
		[Vector3(0, 0, 2.5), Vector2(-1, 0), "left wall"],
		[Vector3(0, 0, 2.5), Vector2(1, 0), "right wall"],
		[Vector3(-3.0, 0, -2.0), Vector2(0, -1), "window wall"],
		[Vector3(-3.0, 0, -3.0), Vector2(-1, -1), "window left corner"],
		[Vector3(3.0, 0, -3.0), Vector2(1, -1), "window right corner"],
		[Vector3(-3.0, 0, 4.5), Vector2(-1, 1), "airlock left corner"],
		[Vector3(3.0, 0, 4.5), Vector2(1, 1), "airlock right corner"],
		[Vector3(-5.04, 0, 4.5), Vector2(0, 1), "into the left alcove"],
		[Vector3(5.04, 0, 4.5), Vector2(0, 1), "into the right alcove"],
		[Vector3(-5.04, 0, 7.0), Vector2(-1, 0), "left alcove side"],
		[Vector3(-5.04, 0, 7.0), Vector2(1, 1), "left alcove corner"],
		[Vector3(5.04, 0, 7.0), Vector2(1, 1), "right alcove corner"],
		[Vector3(-4.6, 0, 7.0), Vector2(1, 0), "out of the alcove sideways"],
		[Vector3(-5.6, 0, -3.6), Vector2(-1, 0), "crate stack"],
		[Vector3(-5.4, 0, -0.7), Vector2(-1, 0), "trade kiosk"],
		[Vector3(-2.16, 0, -2.6), Vector2(0, -1), "ore bin"],
		[Vector3(-4.3, 0, -1.6), Vector2(0, -1), "pilot seat"],
		[Vector3(4.6, 0, -1.2), Vector2(1, 0), "research desk"],
		[Vector3(5.6, 0, -2.6), Vector2(0, -1), "sample shelf"],
		[Vector3(1.25, 0, 1.4), Vector2(0, -1), "beside the bench"],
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
			var hall := absf(pos.x) <= x_max + 0.01 and pos.z >= z_min - 0.01 and pos.z <= z_max + 0.01
			var nook := false
			for a in Hangar.ALCOVES:
				if pos.x >= a.x + Hangar.ALCOVE_CLEAR + r - 0.01 and pos.x <= a.y - Hangar.ALCOVE_CLEAR - r + 0.01 and pos.z <= alcove_end + 0.01:
					nook = true
			var inside := (hall or nook) and pos.y > -0.02 and pos.y < 0.05
			if _in_a_blocker(room, pos, r - 0.02):
				inside = false
			if not inside:
				push_error("%s: the player got through at %s" % [run[2], pos])
				ok = false
				break
		if moved < 0.3:
			push_error("%s: the player did not walk" % run[2])
			ok = false
	# head-on runs end right at the faces (stopped, not stuck far away)
	p.position = WorkshopRoom.SPAWN
	p.velocity = Vector3.ZERO
	for s in 200:
		p.move_step(STEP, Vector2(0, 1))
	var door_face := Hangar.DOOR_Z - Hangar.DOOR_CLEAR - 0.04
	ok = ok and absf(p.position.z - (door_face - r)) < 0.03
	p.position = Vector3(4.6, 0, 4.5)            # between the tea crate and the side table, up to the air filter
	p.velocity = Vector3.ZERO
	for s in 200:
		p.move_step(STEP, Vector2(0, 1))
	ok = ok and absf(p.position.z - (room.props.room_box("AirFilter").position.z - r)) < 0.03
	room.free()
	return ok


## Whether a body of radius `r` at `pos` overlaps a solid box. Turned pieces
## are measured in their own space.
func _in_a_blocker(room: WorkshopRoom, pos: Vector3, r: float) -> bool:
	var props := room.props
	for b: String in room.blockers:
		var n := b.get_slice("/", 0).trim_suffix("Body")
		var box: AABB = room.blockers[b]
		var p := pos
		if props.bodies.has(n):
			var cs := (props.bodies[n] as StaticBody3D).get_node("Box0") as CollisionShape3D
			box = AABB(cs.position - (cs.shape as BoxShape3D).size / 2.0, (cs.shape as BoxShape3D).size)
			p = (props.pieces[n] as Node3D).transform.affine_inverse() * pos
		if box.position.y > p.y + 1.72 or box.end.y < p.y:
			continue
		var dx := maxf(maxf(box.position.x - p.x, p.x - box.end.x), 0.0)
		var dz := maxf(maxf(box.position.z - p.z, p.z - box.end.z), 0.0)
		if Vector2(dx, dz).length() < r:
			return true
	return false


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
	var at := func(n: String) -> Vector3: return room.props.room_box(n).get_center()
	var spots := [
		[Vector3(0.1, 0, 1.15), Vector3(0.0, Workbench.TOP_Y, 0.05), "workbench"],
		[Vector3(-5.7, 0, -3.9), at.call("CrateLarge"), "storage_crates"],
		[Vector3(-5.7, 0, -3.3), at.call("CrateSmall"), "storage_crates"],
		[Vector3(-2.16, 0, -3.2), at.call("OreBin"), "geode_crate"],
		[Vector3(-5.6, 0, -0.72), at.call("TradeKiosk"), "trade_kiosk"],
		[Vector3(5.4, 0, -0.4), at.call("ResearchConsole"), "research_desk"],
		[Vector3(-3.4, 0, -3.5), at.call("DroneDesk"), "drone_desk"],
		[Vector3(5.7, 0, 4.9), at.call("Whiteboard"), "station_plan"],
		[Vector3(3.6, 0, -3.8), at.call("HydroPlanter"), ""],
		[Vector3(0.4, 0, 5.0), Vector3(0.4, 1.4, Hangar.DOOR_Z), "airlock_door"],
		[Vector3(4.8, 0, 6.9), at.call("AirFilter"), "air_filter"],
		[Vector3(-5.04, 0, 6.6), Vector3(-5.04, 1.2, Hangar.DOOR_Z + Hangar.ALCOVE_D), ""],
		[Vector3(-4.5, 0, 2.0), Vector3(-7.0, 1.2, 2.0), ""],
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
		# only the bench starts the glide; everything else just reports
		ok = ok and p.is_transitioning() == (id == "workbench")
		_finish_glide(p)
	# at the bench, E uses nothing
	p.enter_mode("bench")
	used.clear()
	ok = ok and not p.interact() and used.is_empty()
	room.free()
	return ok


func test_airlock_wall_door_and_alcoves() -> bool:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	var ok := true
	var wall := room.get_node_or_null("Hangar/AirlockWall") as Node3D
	var door := room.get_node_or_null("Hangar/AirlockWall/Airlock/AirlockDoor") as MeshInstance3D
	if wall == null or door == null:
		room.free()
		return false
	ok = ok and is_equal_approx(wall.position.z, Hangar.DOOR_Z) and is_equal_approx(absf(wall.rotation_degrees.y), 180.0)
	# the door module: a 4.32 m wide double door up to the wall top, nothing of it
	# reaches past the collision face into the walking space
	var box := AABB()
	var first := true
	for v in door.mesh.get_faces():
		var w := door.global_transform * v
		box = AABB(w, Vector3.ZERO) if first else box.expand(w)
		first = false
	ok = ok and box.size.x >= 4.3 and box.end.y >= Hangar.WALL_H - 0.01 and box.position.y <= 0.001
	ok = ok and box.position.z >= Hangar.DOOR_Z - Hangar.DOOR_CLEAR and box.end.z <= Hangar.DOOR_Z + 0.2
	# baked material straight from the .glb; the status light glows only softly
	ok = ok and door.material_override == null
	var m := door.mesh.surface_get_material(0) as StandardMaterial3D
	ok = ok and m != null and m.albedo_texture != null and m.normal_texture != null
	ok = ok and m.emission_enabled and m.emission_texture != null and m.emission_energy_multiplier <= 1.0
	# both alcoves: framed opening, walls, the hatch in the right one, collision
	for s in ["L", "R"]:
		ok = ok and room.get_node_or_null("Hangar/AirlockWall/Alcove%s" % s) is MeshInstance3D
		ok = ok and room.get_node_or_null("Hangar/AlcoveWalls%s" % s) != null
		ok = ok and room.get_node_or_null("RoomBounds/Alcove%sBack" % s) is CollisionShape3D
	ok = ok and room.get_node_or_null("Hangar/AlcoveWallsR/MaintenanceHatch") is MeshInstance3D
	var body := room.get_node_or_null("AirlockDoorBody") as StaticBody3D
	ok = ok and body != null and body.get_meta("interact_id", "") == "airlock_door"
	ok = ok and WorkshopPlayer.HINTS.get("airlock_door", "") == "Hava Kilidi (Kilitli)"
	room.free()
	return ok
