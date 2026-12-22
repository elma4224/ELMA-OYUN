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
	var names := ["Workbench", "Hangar", "Hangar/WindowWall/PanoramaWindow", "Hangar/WindowWall/Porthole", "Hangar/WindowWall/PortholeGlass", "Hangar/AirlockWall/Airlock/AirlockDoor", "Hangar/Ceiling", "Hangar/Ribs", "Hangar/Gantry/GantryBridge", "Hangar/Space/Sky", "Hangar/Space/Zuva/Body", "Light/Sun", "Light/KeyLight", "Hangar/FloorLines", "DeskLamp", "WorkMat", "Hammer", "Chisel", "SortingTray", "Camera", "Workbench/Tabletop", "Workbench/Body", "Workbench/StatusGlow", "Workbench/CrackGuidePoster", "DeskLamp/LampBody", "DeskLamp/LampHead", "DeskLamp/Head/LampLight", "WorkMat/MatBody", "Hammer/Model", "Chisel/Model", "SortingTray/Model", "Props/OreBin/Geodes", "Props/ToolRail", "Props/MachineStand/Polisher", "Props/MachineStand/Scale", "BenchTools/Mallet", "BenchTools/Fork", "GeodeAmethyst", "GeodeQuartz", "SortingTray/Specimen_lapis", "GeodeBench", "GeodeBench/ClickArea", "GeodeBench/Sfx"]
	var ok := true
	for n in names:
		if room.get_node_or_null(n) == null:
			push_error("missing node: %s" % n)
			ok = false
	room.free()
	return ok


func test_props_rest_on_their_support() -> bool:
	var room := _room()
	var ok := room.supports.size() >= 10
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


func test_geode_bench_waits_on_the_mat() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var mat_top := Workbench.TOP_Y + BenchProps.MAT_THICK
	var ok := gb.state == GeodeBench.State.IDLE and gb.queue.size() == 3
	ok = ok and gb.hammer == room.get_node("Hammer") and gb.chisel == room.get_node("Chisel")
	ok = ok and absf(MeshKit.lowest_y(gb.active) - mat_top) < TOLERANCE
	for q in gb.queue:
		ok = ok and absf(MeshKit.lowest_y(q) - Workbench.TOP_Y) < TOLERANCE
	room.free()
	return ok
