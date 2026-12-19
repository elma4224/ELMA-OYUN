class_name WorkshopRoom
extends Node3D
## The workshop: a closed room (back wall with portholes, shelf, vent and
## conduits; side walls; a fourth wall with a closed airlock door; floor and
## ceiling), the modular workbench and the stones on it, supply crates and an
## ore bin, lit by a soft warm lamp against cool space light.
## The player walks the room in first person (WorkshopPlayer) and sits down at
## the bench with E; geode cracking then happens on the work mat (GeodeBench).
## Every wall, the floor, the ceiling, the bench and the floor props collide.
## Run with  -- --mode=walk|bench  (or --view=wide|close)  --shot=<png path>
## to capture a picture.

const ROOM_W := 6.48                      # 9 wall columns: plenty of floor beside the bench
const ROOM_H := 2.6
const SIDE_LEN := 4.4                     # room depth: back wall face to fourth wall face
const WALL_Z := -0.52                     # front face of the back wall panels
const FRONT_Z := WALL_Z + SIDE_LEN        # inner face of the fourth wall (behind the player)
const PORTHOLES := [Vector2(-0.72, 1.62), Vector2(-2.16, 1.62)]
const VENT := Vector2(1.44, 0.48)
const SHELF := Vector3(0.66, 1.56, 0.0)   # shelf top centre (z set from WALL_Z)
const LAMP_POS := Vector2(0.6, -0.26)     # lamp base on the tabletop (x, z)
const MAT_POS := Vector2(-0.02, 0.06)
const POSTER_POS := Vector2(-0.765, -0.2)  # crack guide clamp on the left bench edge (x, z)
const SPECIMEN_SIZE := 0.036
const ACTIVE_SLOT := Vector3(-0.04, 0.0, 0.03)  # the geode being cracked, on the mat
const QUEUE_SLOTS := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]
const AMBIENT := 0.5                     # strength of the warm/cool hemisphere fill
## Filmic tone mapping: TONEMAP_WHITE above 1 rolls bright cream surfaces off
## softly instead of clipping them to white under the lamp; EXPOSURE is raised
## a touch so mid-tones (walls, cabinet) stay where they were.
const TONEMAP_WHITE := 1.5
const EXPOSURE := 1.02

## BENCH camera: position, the point it looks at, vertical field of view.
const BENCH_VIEW := [Vector3(0.05, 1.5, 0.98), Vector3(0.0, 0.93, -0.06), 52.0]
## Where the player starts: across the room from the bench, with free floor on
## both sides in view. (yaw, pitch) in degrees.
const SPAWN := Vector3(0.0, 0.0, 2.95)
const SPAWN_LOOK := Vector2(0.0, -12.0)
## Collision faces stand this far into the room from the wall panel faces, so
## conduits, portholes, the vent and the door frame never poke the body.
const BACK_CLEAR := 0.07
const FRONT_CLEAR := 0.1
const SIDE_CLEAR := 0.03

@export var start_mode := WorkshopPlayer.WALK

## Every seated object: node -> the height it must rest on. Used by the tests.
var supports := {}
## Solid floor props: "Body/BoxN" -> collision box in room space (tests, tools).
var blockers := {}
var bench: Workbench
var poster: Node3D
var geode_bench: GeodeBench
var camera: Camera3D
var player: WorkshopPlayer
var _shelf_parts: Array[Node3D] = []
var _storage: Array = []                  # left supply crates, as stacks: [[crate, ...], ...]
var _ore_bin: Node3D
var _side_crate: Node3D
var _built := false


func _ready() -> void:
	build()
	_maybe_capture()


## Builds the room once (safe to call before the node is ready, e.g. in tests).
func build() -> void:
	if _built:
		return
	_built = true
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
	_build_collisions()
	_build_player()


func _read_args() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--mode="):
			start_mode = WorkshopPlayer.BENCH if v == "bench" else WorkshopPlayer.WALK
		elif a.begins_with("--view="):
			start_mode = WorkshopPlayer.BENCH if v == "close" else WorkshopPlayer.WALK


## Adds `node` under this room at `pos`, then drops it onto height `y`.
func place(node: Node3D, pos: Vector3, y: float, yaw_deg := 0.0, tilt_deg := 0.0) -> Node3D:
	add_child(node)
	node.position = pos
	node.rotation_degrees = Vector3(tilt_deg, yaw_deg, 0)
	MeshKit.rest_on(node, y)
	supports[node] = y
	return node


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
	env.tonemap_exposure = EXPOSURE
	env.tonemap_white = TONEMAP_WHITE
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
	var mid_z := WALL_Z + SIDE_LEN / 2.0
	MeshKit.add_box(self, Vector3(ROOM_W, 0.06, SIDE_LEN + 0.1), Vector3(0, -0.03, mid_z), StationMats.FLOOR, StationMats.wall(), 0.0, "Floor")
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
	var ceil_col := StationMats.WHITE_PANEL.darkened(0.12)
	MeshKit.add_box(self, Vector3(ROOM_W, 0.06, SIDE_LEN + 0.1), Vector3(0, ROOM_H + 0.03, mid_z), ceil_col, StationMats.wall(), 0.0, "Ceiling")
	# shallow ceiling seams on the same 0.72 m module as the walls
	var cseam := MeshKit._tint(ceil_col, 0.9)
	for k in range(1, int(round(ROOM_W / pw))):
		MeshKit.add_box(self, Vector3(0.006, 0.002, SIDE_LEN), Vector3(-ROOM_W / 2.0 + k * pw, ROOM_H - 0.0008, mid_z), cseam, StationMats.wall(), 0.0)
	for i in range(1, int(SIDE_LEN / 0.72) + 1):
		MeshKit.add_box(self, Vector3(ROOM_W, 0.002, 0.006), Vector3(0, ROOM_H - 0.0008, WALL_Z + i * 0.72), cseam, StationMats.wall(), 0.0)
	# side walls, with rounded trim posts closing the back corners
	for sx in [-1.0, 1.0]:
		var side := RoomParts.panel_wall(SIDE_LEN, ROOM_H, [], 5 + int(sx))
		side.name = "SideWall%s" % ("L" if sx < 0 else "R")
		side.position = Vector3(sx * ROOM_W / 2.0, 0, WALL_Z + SIDE_LEN / 2.0)
		side.rotation_degrees = Vector3(0, -90.0 * sx, 0)
		add_child(side)
		for z in [WALL_Z + 0.02, FRONT_Z - 0.02]:
			var post := RoomParts.corner_post(ROOM_H)
			post.name = "CornerPost%s%s" % ["Back" if z < 0.0 else "Front", "L" if sx < 0 else "R"]
			post.position += Vector3(sx * (ROOM_W / 2.0 - 0.02), 0, z)
			add_child(post)
	# fourth wall behind the player: same panels, a closed airlock door in the middle
	var outer := RoomParts.DOOR_W / 2.0 + RoomParts.DOOR_FRAME
	var door_rect := Rect2(-1.5 * pw, RoomParts.BASEBOARD_H, 3.0 * pw, 4.0 * RoomParts.PANEL_H)
	var front := RoomParts.panel_wall(ROOM_W, ROOM_H, [door_rect], 9, [Vector2(-outer, outer)])
	front.name = "FrontWall"
	front.position = Vector3(0, 0, FRONT_Z)
	front.rotation_degrees = Vector3(0, 180, 0)
	add_child(front)
	front.add_child(RoomParts.airlock_door(door_rect.size.x, door_rect.end.y))
	RoomParts._decal(front, Vector2(2.0 * outer - 0.1, 0.035), Vector3(0, RoomParts.DOOR_H + RoomParts.DOOR_FRAME + 0.06, 0.004))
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
	_shelf_parts.append(sh)
	var jars := [
		[StationMats.POWDER_AMBER, 0.0, 0.62],
		[StationMats.POWDER_WHITE, 0.0, 0.5],
		[StationMats.POWDER_CYAN, 0.5, 0.7],
	]
	for i in jars.size():
		var j: Array = jars[i]
		var jar := RoomParts.jar(j[0], j[1], j[2])
		_shelf_parts.append(place(jar, Vector3(SHELF.x - 0.2 + i * 0.2, SHELF.y + 0.1, WALL_Z + RoomParts.SHELF_DEPTH / 2.0), SHELF.y))


func _build_floor_props() -> void:
	# left: stacked supply crates; right: ore bin full of uncracked geodes + crate
	var low_crate := place(RoomParts.crate(), Vector3(-2.35, 0.0, -0.12), 0.0, 4.0)
	var top_crate := place(RoomParts.crate(Vector3(0.5, 0.36, 0.4)), Vector3(-2.33, 0.6, -0.12), 0.42, -7.0)
	top_crate.name = "CrateTop"
	var single := place(RoomParts.crate(Vector3(0.48, 0.34, 0.4)), Vector3(-1.65, 0.0, -0.18), 0.0, 12.0)
	_storage = [[low_crate, top_crate], [single]]
	_ore_bin = place(RoomParts.ore_bin(), Vector3(2.05, 0.0, 0.0), 0.0, -8.0)
	_side_crate = place(RoomParts.crate(Vector3(0.52, 0.4, 0.42)), Vector3(2.75, 0.0, -0.15), 0.0, 3.0)


func _build_desk_props() -> void:
	var top := Workbench.TOP_Y
	var mat := place(BenchProps.work_mat(), Vector3(MAT_POS.x, top, MAT_POS.y), top)
	mat.name = "WorkMat"
	var mat_top := top + BenchProps.MAT_THICK
	var chisel := place(BenchProps.chisel(), Vector3(-0.29, top, 0.17), mat_top, 18.0)
	# two opened display halves at the back left of the bench
	var left := place(BenchProps.geode_half(0.088, 21, &"amethyst"), Vector3(-0.27, top, -0.27), top, 10.0, 38.0)
	left.name = "GeodeAmethyst"
	var right := place(BenchProps.geode_half(0.08, 8, &"quartz"), Vector3(-0.1, top, -0.29), top, -25.0, 32.0)
	right.name = "GeodeQuartz"
	# sample row in front of the mat
	var row := [&"citrine", &"rose_quartz", &"ruby", &"turquoise"]
	for i in row.size():
		var sp := Minerals.specimen(row[i], SPECIMEN_SIZE, 30 + i)
		place(sp, Vector3(-0.14 + i * 0.12, top, 0.185), mat_top, -20.0 + i * 25.0)
	var hammer := place(BenchProps.hammer(), Vector3(0.53, top, 0.12), top, -60.0)
	var tray := place(BenchProps.sorting_tray(), Vector3(-0.56, top, -0.17), top, 4.0)
	# the geode on the mat and the closed ones waiting behind it
	geode_bench = GeodeBench.new()
	geode_bench.name = "GeodeBench"
	add_child(geode_bench)
	geode_bench.setup(hammer, chisel, tray, mat_top, top, ACTIVE_SLOT, QUEUE_SLOTS, randi() % 100000 + 1)
	var lamp_dir := (MAT_POS + Vector2(0.03, -0.07)) - LAMP_POS
	var yaw := rad_to_deg(atan2(lamp_dir.y, -lamp_dir.x))
	place(RoomParts.desk_lamp(), Vector3(LAMP_POS.x, top, LAMP_POS.y), top, yaw)
	# crack guide: clamped to the left bench edge, part of the bench node (it
	# moves with the bench); the clamp's top jaw rests on the tabletop
	poster = BenchProps.crack_guide_poster()
	bench.add_child(poster)
	poster.position = Vector3(POSTER_POS.x, top, POSTER_POS.y)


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
	# a faint, short-reaching fill by the fourth wall so its panels keep the
	# same warm greige as the rest of the room (it does not reach the bench)
	var door_fill := OmniLight3D.new()
	door_fill.name = "DoorFill"
	door_fill.light_color = Color("ece6dc")
	door_fill.light_energy = 0.2
	door_fill.omni_range = 2.4
	door_fill.position = Vector3(0.0, 2.2, FRONT_Z - 1.1)
	add_child(door_fill)


## The one camera of the room. WorkshopPlayer moves it: at the walking eye,
## over the bench, and smoothly in between.
func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = BENCH_VIEW[2]
	camera.near = 0.05
	add_child(camera)
	camera.transform = bench_transform()
	camera.current = true


func bench_transform() -> Transform3D:
	var pos: Vector3 = BENCH_VIEW[0]
	return Transform3D(Basis.looking_at(BENCH_VIEW[1] - pos, Vector3.UP), pos)


# --- collisions -----------------------------------------------------------------

## Walls, floor, ceiling and the shelf on the world layer; the bench and the
## floor props on the props layer, each tagged with what E does there.
func _build_collisions() -> void:
	var world := StaticBody3D.new()
	world.name = "RoomBounds"
	world.collision_layer = WorkshopPlayer.LAYER_WORLD
	world.collision_mask = 0
	add_child(world)
	var t := 0.4
	var mid_z := WALL_Z + SIDE_LEN / 2.0
	var wide := Vector3(ROOM_W + 2.0 * t, t, SIDE_LEN + 2.0 * t)
	_box(world, "Floor", AABB(Vector3(-wide.x / 2.0, -t, mid_z - wide.z / 2.0), wide))
	_box(world, "Ceiling", AABB(Vector3(-wide.x / 2.0, ROOM_H, mid_z - wide.z / 2.0), wide))
	var tall := ROOM_H + 2.0 * t
	_box(world, "BackWall", AABB(Vector3(-wide.x / 2.0, -t, WALL_Z + BACK_CLEAR - t), Vector3(wide.x, tall, t)))
	_box(world, "FrontWall", AABB(Vector3(-wide.x / 2.0, -t, FRONT_Z - FRONT_CLEAR), Vector3(wide.x, tall, t)))
	var side := ROOM_W / 2.0 - SIDE_CLEAR
	_box(world, "SideWallL", AABB(Vector3(-side - t, -t, mid_z - wide.z / 2.0), Vector3(t, tall, wide.z)))
	_box(world, "SideWallR", AABB(Vector3(side, -t, mid_z - wide.z / 2.0), Vector3(t, tall, wide.z)))
	_box(world, "Shelf", _bounds(_shelf_parts))
	# the bench: its body, and the space just above the top (lamp, geodes) so
	# the centre dot finds the bench wherever it points on it
	var bench_box := _bounds([bench])
	var above := AABB(Vector3(bench_box.position.x, bench_box.end.y, bench_box.position.z), Vector3(bench_box.size.x, 0.55, bench_box.size.z))
	_prop_body("WorkbenchBody", "workbench", [bench_box, above])
	var stacks: Array = []
	for stack in _storage:
		stacks.append(_bounds(stack))
	_prop_body("StorageCratesBody", "storage_crates", stacks)
	_prop_body("OreBinBody", "geode_crate", [_bounds([_ore_bin])])
	_prop_body("SideCrateBody", "", [_bounds([_side_crate])])


func _prop_body(body_name: String, interact_id: String, boxes: Array) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = WorkshopPlayer.LAYER_PROPS
	body.collision_mask = 0
	if interact_id != "":
		body.set_meta("interact_id", interact_id)
	add_child(body)
	for i in boxes.size():
		_box(body, "Box%d" % i, boxes[i])
		blockers["%s/Box%d" % [body_name, i]] = boxes[i]
	return body


func _box(body: StaticBody3D, shape_name: String, box: AABB) -> void:
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.get_center()
	body.add_child(cs)


## Box around every mesh vertex of `nodes` (children of this room), room space.
func _bounds(nodes: Array) -> AABB:
	var box := AABB()
	var first := true
	for n in nodes:
		for p in MeshKit.points(n):
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box


func _build_player() -> void:
	player = WorkshopPlayer.new()
	player.name = "Player"
	player.start_mode = start_mode
	player.setup(camera, bench_transform(), BENCH_VIEW[2], geode_bench, SPAWN, SPAWN_LOOK)
	add_child(player)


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
