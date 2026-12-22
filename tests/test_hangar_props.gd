extends RefCounted
## What fills the hangar (HangarProps): baked models only, nothing floats or
## stands in something else, every place stays reachable on foot, and E does
## the right thing at each station.

const KITS := ["bench", "left", "right", "nooks", "beam"]
## Pieces that stand on another piece or hang; everything else stands on the floor.
const RAISED := ["ToolRail", "Radio", "Notebook", "PowderRack", "Mug", "Goggles", "CrateTop", "CrateSmall", "CartCrate", "Kettle", "PendantLamp", "SlingLoad", "HangingPlantL", "HangingPlantR",
	"JarShelf", "TradeKiosk", "PosterStones", "PosterShip", "PosterRules", "Ladder", "PartsDrawers", "Whiteboard", "Extinguisher", "FirstAid", "WallClock", "WallCables", "PegBoard", "StarChart", "Rug",
	"SignShip", "DuctLA", "DuctLB", "DuctLC", "DuctLD", "DuctRA", "DuctRB", "DuctRC", "DuctRD", "WallFan", "DockBeacon", "AirFilter"]
const STEP := 0.2


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	room.player.set_physics_process(false)
	room.player.set_process(false)
	return room


func test_pieces_are_baked_models_and_no_model_is_left_out() -> bool:
	var ok := true
	var used := {}
	for n: String in HangarProps.PLACES:
		var path := HangarProps.path_of(n)
		var mesh: Mesh = GlbModels.meshes(path).get(HangarProps.mesh_of(n))
		ok = _check(mesh != null, "%s has no model" % n) and ok
		if mesh == null:
			continue
		used[HangarProps.mesh_of(n)] = true
		var m := mesh.surface_get_material(0) as StandardMaterial3D
		ok = _check(m != null and m.albedo_texture != null and m.roughness_texture != null and m.normal_texture != null, "%s: no baked textures" % n) and ok
	for kit in KITS:
		for m in GlbModels.meshes(HangarProps.DIR % kit):
			ok = _check(used.has(m) or m in ["CrateL", "CrateM", "CrateS", "Bollard", "Barrel", "HangingPlant"], "%s of the %s kit is never placed" % [m, kit]) and ok
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	for mi in room.props.find_children("*", "MeshInstance3D", true, false):
		ok = _check((mi as MeshInstance3D).material_override == null, "%s wears a flat material" % mi.name) and ok
	for old in ["crate", "ore_bin"]:
		ok = _check(not (load("res://scripts/station/room_parts.gd") as Script).source_code.contains("func %s(" % old), "RoomParts.%s still exists" % old) and ok
	room.free()
	return ok


func test_floor_pieces_stand_on_the_floor_and_nothing_overlaps() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	for n: String in room.props.pieces:
		if n in RAISED:
			continue
		var low := INF
		var mi := (room.props.pieces[n] as Node3D).get_node("Model") as MeshInstance3D
		for v in mi.mesh.get_faces():
			low = minf(low, (room.props.pieces[n] as Node3D).position.y + v.y)
		ok = _check(absf(low) < 0.012, "%s stands at %.3f" % [n, low]) and ok
	var space := room.get_world_3d().direct_space_state
	for n: String in room.props.bodies:
		var cs := (room.props.bodies[n] as StaticBody3D).get_node("Box0") as CollisionShape3D
		var q := PhysicsShapeQueryParameters3D.new()
		var small := BoxShape3D.new()
		small.size = (cs.shape as BoxShape3D).size - Vector3.ONE * 0.03
		q.shape = small
		q.transform = cs.global_transform
		q.collision_mask = WorkshopPlayer.LAYER_PROPS
		q.exclude = [(room.props.bodies[n] as StaticBody3D).get_rid()]
		for hit in space.intersect_shape(q):
			ok = _check(false, "%s stands in %s" % [n, hit["collider"].name]) and ok
	room.free()
	return ok


## Every cell of the floor the player can walk to from the spawn point.
func _reach(room: WorkshopRoom, radius := 0.3) -> Dictionary:
	var space := room.get_world_3d().direct_space_state
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	var start := Vector2i(roundi(WorkshopRoom.SPAWN.x / STEP), roundi(WorkshopRoom.SPAWN.z / STEP))
	var seen := {start: true}
	var open := [start]
	while not open.is_empty():
		var c: Vector2i = open.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if seen.has(n) or absf(n.x * STEP) > 7.4 or n.y * STEP < -5.4 or n.y * STEP > 8.2:
				continue
			q.transform.origin = Vector3(n.x * STEP, 0.9, n.y * STEP)
			if space.intersect_shape(q, 1).is_empty():
				seen[n] = true
				open.append(n)
	return seen


func _near(cells: Dictionary, p: Vector3, within: float) -> bool:
	for c: Vector2i in cells:
		if Vector2(c.x * STEP - p.x, c.y * STEP - p.z).length() <= within:
			return true
	return false


func test_every_station_can_be_walked_to() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	var cells := _reach(room, 0.36)
	# all the way round the bench island
	for p in [Vector3(0, 0, 0.95), Vector3(-2.25, 0, 0), Vector3(2.35, 0, 0), Vector3(0, 0, -1.2), Vector3(-1.4, 0, -1.2), Vector3(1.4, 0, -1.2)]:
		ok = _check(_near(cells, p, 0.35), "no way round the bench at %s" % p) and ok
	# the airlock, both alcoves with the hatch, the window, the porthole
	for p in [Vector3(0, 0, 5.6), Vector3(-5.1, 0, 6.9), Vector3(4.6, 0, 7.2), Vector3(0, 0, -4.2), Vector3(3.6, 0, -4.2)]:
		ok = _check(_near(cells, p, 0.45), "cannot walk to %s" % p) and ok
	# each station can be used from somewhere the player can stand
	var p := room.player
	var done := {}
	for n: String in room.props.bodies:
		var id := room.props.hook_of(n)
		if id == "" or done.has(id):
			continue
		var centre := room.props.room_box(n).get_center()
		for c: Vector2i in cells:
			var at := Vector3(c.x * STEP, 0, c.y * STEP)
			if Vector2(at.x - centre.x, at.z - centre.z).length() > 1.7:
				continue
			p.position = at
			p.look_at_point(centre)
			if p.current_target() == id:
				done[id] = true
				break
	for id in ["trade_kiosk", "research_desk", "beam_console", "geode_crate", "storage_crates", "station_plan", "power_unit"]:
		ok = _check(done.has(id), "%s cannot be reached" % id) and ok
		ok = _check(WorkshopPlayer.HINTS.has(id), "%s has no hint" % id) and ok
	room.free()
	return ok


func test_parking_places_and_the_hatch_stay_clear() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	var pockets := AABB(Vector3(-6.9, 0.0, 1.8), Vector3(2.2, 2.0, 4.32))
	for b in room.blockers:
		ok = _check(not pockets.intersects(room.blockers[b]), "%s stands on a parking place" % b) and ok
	var space := room.get_world_3d().direct_space_state
	var hatch := Vector3(5.04, 0.95, Hangar.DOOR_Z + Hangar.ALCOVE_D - 0.1)
	for off in [Vector3.ZERO, Vector3(-0.45, 0.5, 0), Vector3(-0.45, -0.5, 0), Vector3(0.45, 0.5, 0)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(4.7, 1.6, 5.4), hatch + off, WorkshopPlayer.LAYER_PROPS))
		ok = _check(hit.is_empty() or hit["collider"].name == "AirFilterBody", "the air filter is hidden behind %s" % ("" if hit.is_empty() else hit["collider"].name)) and ok
	# the way from the spawn point to the bench is open
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(WorkshopRoom.SPAWN + Vector3(0, 1.0, 0), Vector3(0, 1.0, 0.6), WorkshopPlayer.LAYER_PROPS))
	ok = _check(hit.is_empty(), "something stands between the spawn point and the bench") and ok
	room.free()
	return ok


func test_doorways_to_new_rooms_can_be_cleared() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	for bay: String in ["LA", "LD", "RA", "RD"]:
		room.props.open_bay(bay)
	for i in 2:
		await _tree().physics_frame
	var space := room.get_world_3d().direct_space_state
	for sx: float in [-1.0, 1.0]:
		for z: float in [-3.6, 5.04]:
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(1.1, 2.0, 1.3)
			q.shape = box
			q.transform.origin = Vector3(sx * (Hangar.HALF_W - 0.6), 1.05, z)
			q.collision_mask = WorkshopPlayer.LAYER_PROPS
			for hit in space.intersect_shape(q):
				ok = _check(false, "%s blocks the doorway at %s, %.1f" % [hit["collider"].name, "left" if sx < 0 else "right", z]) and ok
	# the crates are still there to use
	var top := room.props.pieces["CrateLarge"] as Node3D
	ok = _check(top.visible and (room.props.bodies["CrateLarge"] as StaticBody3D).collision_layer == WorkshopPlayer.LAYER_PROPS, "the supply crates are gone") and ok
	for n in ["CrateLarge", "CrateTop", "JarShelf"]:
		for m: String in room.props.bodies:
			if m == n or (room.props.bodies[m] as StaticBody3D).collision_layer == 0:
				continue
			ok = _check(not room.props.room_box(n).grow(-0.012).intersects(room.props.room_box(m).grow(-0.012)), "%s moved into %s" % [n, m]) and ok
	room.free()
	return ok
