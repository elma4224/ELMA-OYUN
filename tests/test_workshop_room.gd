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
	var low := MeshKit.lowest_y(gb.active)                 # it stands in the turntable's ring
	ok = ok and low > mat_top + GeodeBench.PLATE_TOP - TOLERANCE and low < mat_top + GeodeBench.RING_TOP
	for q in gb.queue:
		ok = ok and absf(MeshKit.lowest_y(q) - Workbench.TOP_Y) < TOLERANCE
	room.free()
	return ok


## What the visitor carries away must not stay behind on the bench, on the mat
## or in the row behind it.
func test_the_humming_stone_leaves_the_bench_with_the_visitor() -> bool:
	var ok := true
	for turns in 3:
		var st := GameRoot.fresh(3)
		st.add_memory_geode("su_canlari")
		var room := WorkshopRoom.new()
		room.state = st
		(Engine.get_main_loop() as SceneTree).root.add_child(room)
		var gb := room.geode_bench
		gb.instant = true
		gb.set_input_enabled(true)
		for i in turns:
			gb.set_aside()
		var on_it := func() -> Array: return ([gb.active] + gb.queue).filter(func(n: Node3D) -> bool: return n != null).map(func(n: Node3D) -> Dictionary: return gb.info_of(n))
		if not (on_it.call() as Array).any(func(i: Dictionary) -> bool: return i["memory"] == "su_canlari"):
			push_error("the humming stone did not come to the bench")
			ok = false
		st.drop_memory_geode()
		var left: Array = on_it.call()
		if left.any(func(i: Dictionary) -> bool: return i["memory"] != "") or left.size() != st.on_bench.size() or left.size() + st.bin.size() != 3:
			push_error("after %d turns the bench holds %s, the game says %s" % [turns, left, st.on_bench])
			ok = false
		if gb.active == null or gb.shell == GeodeBench.MEMORY:
			push_error("nothing to work on after the visit")
			ok = false
		room.free()
	return ok
