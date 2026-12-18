class_name WorkshopRoom
extends Node3D
## The workshop: wall with portholes, shelf, vent and conduits, the modular
## workbench and the stones on it, supply crates and an ore bin, lit by a soft
## warm lamp against cool space light.
## Click a closed geode on the bench (or press Space) to crack it: a weighted
## random mineral from Minerals.DATA appears as one whole natural specimen.
## Run with  -- --view=wide|close  --shot=<png path>  to capture a picture.

signal geode_cracked(mineral: StringName, specimen: Node3D)

const ROOM_W := 6.48                      # 9 wall columns: plenty of floor beside the bench
const ROOM_H := 2.6
const SIDE_LEN := 4.4
const WALL_Z := -0.52                     # front face of the back wall panels
const PORTHOLES := [Vector2(-0.72, 1.62), Vector2(-2.16, 1.62)]
const VENT := Vector2(1.44, 0.48)
const SHELF := Vector3(0.66, 1.56, 0.0)   # shelf top centre (z set from WALL_Z)
const LAMP_POS := Vector2(0.6, -0.26)     # lamp base on the tabletop (x, z)
const MAT_POS := Vector2(-0.02, 0.06)
const SPECIMEN_SIZE := 0.036
const AMBIENT := 0.5                     # strength of the warm/cool hemisphere fill

const CAMERAS := {
	"wide": [Vector3(0.0, 1.85, 3.15), Vector3(0.0, 1.0, -0.3), 56.0],
	"close": [Vector3(0.05, 1.5, 0.98), Vector3(0.0, 0.93, -0.06), 52.0],
}

@export var view := "wide"

## Every seated object: node -> the height it must rest on. Used by the tests.
var supports := {}
## Closed geodes on the bench that can still be cracked.
var closed_geodes: Array[Node3D] = []
var bench: Workbench
var camera: Camera3D
var _built := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	build()
	_maybe_capture()


## Builds the room once (safe to call before the node is ready, e.g. in tests).
func build() -> void:
	if _built:
		return
	_built = true
	_rng.randomize()
	_read_args()
	_build_environment()
	_build_shell()
	bench = Workbench.new()
	bench.name = "Workbench"
	add_child(bench)
	bench.build()
	_build_wall_props()
	_build_floor_props()
	_build_desk_props()
	_build_lights()
	_build_camera()


func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			view = a.get_slice("=", 1)


## Adds `node` under this room at `pos`, then drops it onto height `y`.
func place(node: Node3D, pos: Vector3, y: float, yaw_deg := 0.0, tilt_deg := 0.0) -> Node3D:
	add_child(node)
	node.position = pos
	node.rotation_degrees = Vector3(tilt_deg, yaw_deg, 0)
	MeshKit.rest_on(node, y)
	supports[node] = y
	return node


# --- geode cracking ---------------------------------------------------------

## Cracks a closed geode: it disappears and one whole specimen of a weighted
## random mineral takes its place on the bench. Returns the specimen.
func crack(geode: Node3D, seed_value := -1) -> Node3D:
	if not closed_geodes.has(geode):
		return null
	closed_geodes.erase(geode)
	supports.erase(geode)
	var pos := geode.position
	var y: float = Workbench.TOP_Y
	remove_child(geode)
	geode.queue_free()
	var rng := _rng
	if seed_value >= 0:
		rng = RandomNumberGenerator.new()
		rng.seed = seed_value
	var id := Minerals.roll(rng)
	var sp := Minerals.specimen(id, SPECIMEN_SIZE * 1.2, rng.randi())
	place(sp, pos, y, rng.randf_range(0, 360))
	print("Jeot kırıldı: %s (%s)" % [Minerals.info(id)["tr"], Minerals.rarity(id)])
	geode_cracked.emit(id, sp)
	return sp


func _unhandled_input(event: InputEvent) -> void:
	if closed_geodes.is_empty():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var from := camera.project_ray_origin(event.position)
		var to := from + camera.project_ray_normal(event.position) * 10.0
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if hit and hit.collider.get_parent() in closed_geodes:
			crack(hit.collider.get_parent())
	elif event.is_action_pressed("ui_accept"):
		crack(closed_geodes[0])


func _closed_geode(radius: float, seed_value: int) -> Node3D:
	var g := BenchProps.rock(radius, seed_value)
	g.name = "ClosedGeode"
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	body.add_child(shape)
	g.add_child(body)
	closed_geodes.append(g)
	return g


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1c2433")
	# hemisphere-style ambient: warm from above, cool slate bounce from the floor
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("f0e4d4")
	sky_mat.sky_horizon_color = Color("ddd8cf")
	sky_mat.ground_horizon_color = Color("c3c8cf")
	sky_mat.ground_bottom_color = Color("8995a6")
	sky_mat.sun_angle_max = 0.0
	sky_mat.energy_multiplier = AMBIENT  # the compatibility renderer ignores ambient_light_energy for sky light
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.4
	# soft contact shadows (needs the Forward+ or Compatibility renderer)
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.ssao_intensity = 1.2
	env.ssao_power = 1.2
	env.ssao_detail = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_shell() -> void:
	# muted slate floor with faint tile seams
	MeshKit.add_box(self, Vector3(ROOM_W, 0.06, SIDE_LEN), Vector3(0, -0.03, WALL_Z + SIDE_LEN / 2.0 - 0.05), StationMats.FLOOR, StationMats.wall(), 0.0, "Floor")
	var seam := MeshKit._tint(StationMats.FLOOR, 0.88)
	for i in range(1, int(SIDE_LEN / 0.8) + 1):
		MeshKit.add_box(self, Vector3(ROOM_W, 0.002, 0.006), Vector3(0, 0.0008, WALL_Z + i * 0.8), seam, StationMats.wall(), 0.0)
	for i in range(-4, 5):
		MeshKit.add_box(self, Vector3(0.006, 0.002, SIDE_LEN), Vector3(i * 0.72, 0.0008, WALL_Z + SIDE_LEN / 2.0), seam, StationMats.wall(), 0.0)
	# back wall with porthole and vent cut-outs
	var pw := RoomParts.PANEL_W
	var skip := []
	for p in PORTHOLES:
		skip.append(Rect2(p.x - pw / 2.0, p.y - pw / 2.0, pw, pw))
	var vent_rect := Rect2(VENT.x - pw / 2.0, RoomParts.BASEBOARD_H, pw, RoomParts.PANEL_H)
	skip.append(vent_rect)
	var back := RoomParts.panel_wall(ROOM_W, ROOM_H, skip, 3)
	back.name = "BackWall"
	back.position = Vector3(0, 0, WALL_Z)
	add_child(back)
	for k in PORTHOLES.size():
		var port := RoomParts.porthole(0.26, RoomParts.PANEL_W, k == 0)
		port.name = "Porthole" if k == 0 else "Porthole%d" % k
		port.position = Vector3(PORTHOLES[k].x, PORTHOLES[k].y, 0)
		back.add_child(port)
	MeshKit.add_box(back, Vector3(pw - RoomParts.PANEL_GAP, RoomParts.PANEL_H - RoomParts.PANEL_GAP, RoomParts.PANEL_T), Vector3(VENT.x, vent_rect.get_center().y, -RoomParts.PANEL_T / 2.0), StationMats.WHITE_PANEL, StationMats.wall(), 0.006, "VentPanel")
	var v := RoomParts.vent()
	v.position = Vector3(VENT.x, VENT.y, 0.0)
	back.add_child(v)
	# ceiling
	MeshKit.add_box(self, Vector3(ROOM_W, 0.06, SIDE_LEN), Vector3(0, ROOM_H + 0.03, WALL_Z + SIDE_LEN / 2.0 - 0.05), StationMats.WHITE_PANEL.darkened(0.12), StationMats.wall(), 0.0, "Ceiling")
	# side walls, with rounded trim posts closing the back corners
	for sx in [-1.0, 1.0]:
		var side := RoomParts.panel_wall(SIDE_LEN, ROOM_H, [], 5 + int(sx))
		side.name = "SideWall%s" % ("L" if sx < 0 else "R")
		side.position = Vector3(sx * ROOM_W / 2.0, 0, WALL_Z + SIDE_LEN / 2.0)
		side.rotation_degrees = Vector3(0, -90.0 * sx, 0)
		add_child(side)
		var post := RoomParts.corner_post(ROOM_H)
		post.position += Vector3(sx * (ROOM_W / 2.0 - 0.02), 0, WALL_Z + 0.02)
		add_child(post)
	# conduits: two runs along the top, one riser between the portholes
	var top_y := ROOM_H - 0.22
	back.add_child(RoomParts.conduit(Vector3(-ROOM_W / 2.0, top_y, 0.045), Vector3(ROOM_W / 2.0, top_y, 0.045), 0.032))
	back.add_child(RoomParts.conduit(Vector3(-ROOM_W / 2.0, top_y - 0.09, 0.04), Vector3(ROOM_W / 2.0, top_y - 0.09, 0.04), 0.022, 0.72))
	back.add_child(RoomParts.conduit(Vector3(-1.44, RoomParts.BASEBOARD_H, 0.04), Vector3(-1.44, top_y - 0.03, 0.04), 0.026, 0.5))
	# thin warning stripes: above the vent and beside the porthole
	RoomParts._decal(back, Vector2(pw - 0.08, 0.04), Vector3(VENT.x, vent_rect.end.y + 0.05, 0.004))
	RoomParts._decal(back, Vector2(0.04, 0.46), Vector3(PORTHOLES[0].x + pw / 2.0 + 0.045, PORTHOLES[0].y, 0.004))


func _build_wall_props() -> void:
	var sh := RoomParts.shelf(0.7)
	sh.position = Vector3(SHELF.x, SHELF.y, WALL_Z)
	add_child(sh)
	var jars := [
		[StationMats.POWDER_AMBER, 0.0, 0.62],
		[StationMats.POWDER_WHITE, 0.0, 0.5],
		[StationMats.POWDER_CYAN, 0.5, 0.7],
	]
	for i in jars.size():
		var j: Array = jars[i]
		var jar := RoomParts.jar(j[0], j[1], j[2])
		place(jar, Vector3(SHELF.x - 0.2 + i * 0.2, SHELF.y + 0.1, WALL_Z + RoomParts.SHELF_DEPTH / 2.0), SHELF.y)


func _build_floor_props() -> void:
	# left: stacked supply crates; right: ore bin full of uncracked geodes + crate
	place(RoomParts.crate(), Vector3(-2.35, 0.0, -0.12), 0.0, 4.0)
	var top_crate := place(RoomParts.crate(Vector3(0.5, 0.36, 0.4)), Vector3(-2.33, 0.6, -0.12), 0.42, -7.0)
	top_crate.name = "CrateTop"
	place(RoomParts.crate(Vector3(0.48, 0.34, 0.4)), Vector3(-1.65, 0.0, -0.18), 0.0, 12.0)
	place(RoomParts.ore_bin(), Vector3(2.05, 0.0, 0.0), 0.0, -8.0)
	place(RoomParts.crate(Vector3(0.52, 0.4, 0.42)), Vector3(2.75, 0.0, -0.15), 0.0, 3.0)


func _build_desk_props() -> void:
	var top := Workbench.TOP_Y
	var mat := place(BenchProps.work_mat(), Vector3(MAT_POS.x, top, MAT_POS.y), top)
	mat.name = "WorkMat"
	var mat_top := top + BenchProps.MAT_THICK
	place(BenchProps.chisel(), Vector3(-0.29, top, 0.17), mat_top, 18.0)
	var left := place(BenchProps.geode_half(0.088, 21, &"amethyst"), Vector3(-0.13, top, -0.01), mat_top, 10.0, 38.0)
	left.name = "GeodeAmethyst"
	var right := place(BenchProps.geode_half(0.08, 8, &"quartz"), Vector3(0.13, top, 0.0), mat_top, -25.0, 32.0)
	right.name = "GeodeQuartz"
	# sample row in front of the mat
	var row := [&"citrine", &"rose_quartz", &"ruby", &"turquoise"]
	for i in row.size():
		var sp := Minerals.specimen(row[i], SPECIMEN_SIZE, 30 + i)
		place(sp, Vector3(-0.14 + i * 0.12, top, 0.185), mat_top, -20.0 + i * 25.0)
	place(BenchProps.hammer(), Vector3(0.53, top, 0.12), top, -60.0)
	place(BenchProps.sorting_tray(), Vector3(-0.56, top, -0.17), top, 4.0)
	# closed geodes waiting to be cracked
	place(_closed_geode(0.06, 3), Vector3(0.22, top, -0.3), top, 0.0)
	place(_closed_geode(0.048, 9), Vector3(0.05, top, -0.31), top, 40.0)
	var lamp_dir := (MAT_POS + Vector2(0.03, -0.07)) - LAMP_POS
	var yaw := rad_to_deg(atan2(lamp_dir.y, -lamp_dir.x))
	place(RoomParts.desk_lamp(), Vector3(LAMP_POS.x, top, LAMP_POS.y), top, yaw)


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.light_color = Color("fff4ea")
	key.light_energy = 0.26
	key.shadow_enabled = true
	key.shadow_blur = 2.5
	key.shadow_opacity = 0.5
	key.rotation_degrees = Vector3(-55, -25, 0)
	add_child(key)
	# cool light falling in through the portholes
	for k in PORTHOLES.size():
		var port := OmniLight3D.new()
		port.name = "PortholeLight%d" % k
		port.light_color = Color("c4d4ef")
		port.light_energy = 0.28
		port.omni_range = 2.4
		port.position = Vector3(PORTHOLES[k].x, PORTHOLES[k].y, WALL_Z + 0.35)
		add_child(port)
	# soft fill from the room side so nothing falls into hard darkness
	var fill := OmniLight3D.new()
	fill.name = "FillLight"
	fill.light_color = Color("e2e6ee")
	fill.light_energy = 0.22
	fill.omni_range = 5.0
	fill.position = Vector3(-0.6, 2.2, 2.2)
	add_child(fill)


func _build_camera() -> void:
	var c: Array = CAMERAS.get(view, CAMERAS["wide"])
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = c[2]
	add_child(camera)
	camera.look_at_from_position(c[0], c[1])
	camera.current = true


func _maybe_capture() -> void:
	var shot := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.get_slice("=", 1)
	if shot == "":
		return
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()
