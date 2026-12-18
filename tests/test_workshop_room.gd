extends RefCounted
## The workshop scene builds, has its main parts, and every object rests
## exactly on its support (no floating, no sinking).

const TOLERANCE := 0.001


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.build()
	return room


func test_room_has_main_parts() -> bool:
	var room := _room()
	var names := ["Workbench", "BackWall", "BackWall/Porthole", "BackWall/Vent", "WallShelf", "DeskLamp", "WorkMat", "Hammer", "Chisel", "SortingTray", "Camera", "Workbench/ToolRack", "Workbench/StatusLight", "Workbench/PowerSegment5", "BackWall/Porthole1", "OreBin", "GeodeAmethyst", "GeodeQuartz", "SortingTray/Specimen_lapis"]
	var ok := true
	for n in names:
		if room.get_node_or_null(n) == null:
			push_error("missing node: %s" % n)
			ok = false
	room.free()
	return ok


func test_props_rest_on_their_support() -> bool:
	var room := _room()
	var ok := room.supports.size() >= 12
	for node in room.supports:
		var low := MeshKit.lowest_y(node)
		var want: float = room.supports[node]
		if absf(low - want) > TOLERANCE:
			push_error("%s rests at %.4f, expected %.4f" % [node.name, low, want])
			ok = false
	room.free()
	return ok


func test_tabletop_surface_height() -> bool:
	var room := _room()
	var top := room.bench.get_node("Tabletop") as Node3D
	var aabb := (top as MeshInstance3D).get_aabb()
	var ok := absf(top.position.y + aabb.end.y - Workbench.TOP_Y) < TOLERANCE
	room.free()
	return ok


func test_cracking_a_geode_leaves_a_seated_specimen() -> bool:
	var room := _room()
	var before := room.closed_geodes.size()
	var geode := room.closed_geodes[0]
	var sp := room.crack(geode, 99)
	var id: StringName = sp.get_meta("mineral")
	var ok := before == 2 and room.closed_geodes.size() == 1 and Minerals.ids().has(id)
	ok = ok and room.supports.has(sp) and not room.supports.has(geode)
	ok = ok and absf(MeshKit.lowest_y(sp) - Workbench.TOP_Y) < TOLERANCE
	room.free()
	return ok
