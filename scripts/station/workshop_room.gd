class_name WorkshopRoom
extends Node3D
## The workshop: a large closed hangar (Hangar, Paket 3: 14.40 x 11.52 x 4.80 m,
## window wall with two panorama windows and the porthole, airlock wall with
## the closed double door and two alcoves, ribbed vault, gantry crane) with the
## workbench as an island in the middle, its tool rail (BenchTools) and the
## stones on it, everything around it placed by HangarProps, lit by a soft warm
## lamp, cream-amber ceiling strips and cool light from the windows.
## With a GameState (`state`, set before build) the bench takes its geodes from
## the ore bin, stones land in the tray and only the owned tools hang on the
## rail. Without one the room stands alone: every tool, random geodes (tests,
## pictures).
## The player walks the hangar in first person (WorkshopPlayer) and sits down
## at the bench with E; geode cracking then happens on the work mat (GeodeBench).
## The walls, alcoves, floor, ceiling, the bench and the floor props collide.
## Run with  -- --mode=walk|bench  (or --view=wide|close)  --shot=<png path>
## to capture a picture.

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
## Where the player starts: between the airlock and the bench island, looking
## across the hangar at the bench and the window wall. (yaw, pitch) in degrees.
const SPAWN := Vector3(0.0, 0.0, 4.3)
const SPAWN_LOOK := Vector2(0.0, -7.0)
## Machines on the stand beside the bench (stand space) once they are bought.
const POLISHER_AT := Vector3(-0.2, 0.0, 0.01)
const SCALE_AT := Vector3(0.27, 0.0, 0.0)
const STAND_TOP := 0.866
const VACUUM_AT := Vector3(0.64, 0.0, 0.345)     # on the bench, front right
const BENCH_TOOLS := "res://assets/models/tools/bench_tools.glb"
## Lights: cream-amber fills under the ceiling strips, cool light at the windows.
const STRIP_FILLS := [Vector3(-2.88, 4.2, -2.16), Vector3(2.88, 4.2, -2.16), Vector3(-2.88, 4.2, 3.6), Vector3(2.88, 4.2, 3.6)]
const STRIP_COLOUR := Color("f3dfc0")
const WINDOW_COLOUR := Color("c4d4ef")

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
var hangar: Hangar
var props: HangarProps
var tools: BenchTools
var state: GameState
var tray: Node3D
var machines := {}                        # tool id -> Node3D on the stand
var _tray_stones := {}                    # stone id -> [spot index, node]
var _refilling := false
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
	hangar = Hangar.new()
	hangar.name = "Hangar"
	add_child(hangar)
	hangar.build()
	bench = Workbench.new()
	bench.name = "Workbench"
	add_child(bench)
	bench.build()
	props = HangarProps.new()
	props.name = "Props"
	add_child(props)
	props.build()
	_build_desk_props()
	_build_machines()
	_build_lights()
	_build_camera()
	_build_collisions()
	_build_player()
	_bind_state()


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
	tray = place(BenchProps.sorting_tray(4, state == null), Vector3(-0.56, top, -0.17), top, 4.0)
	# the geode on the mat and the closed ones waiting behind it
	geode_bench = GeodeBench.new()
	geode_bench.name = "GeodeBench"
	add_child(geode_bench)
	if state != null:
		geode_bench.supply = state.take_geode
		geode_bench.tray_room = state.tray_free
		geode_bench.tray_target = func() -> Vector3: return BenchProps.tray_spot(_free_tray_spot())
		geode_bench.tolerance_mult = CharacterData.effect(state.character, "tolerance", 1.0)
		geode_bench.miss_mult = CharacterData.effect(state.character, "miss", 1.0)
	geode_bench.setup(hammer, chisel, tray, mat_top, top, ACTIVE_SLOT, QUEUE_SLOTS, randi() % 100000 + 1)
	tools = BenchTools.new()
	tools.name = "BenchTools"
	add_child(tools)
	tools.setup(geode_bench)
	var lamp_dir := (MAT_POS + Vector2(0.03, -0.07)) - LAMP_POS
	var yaw := rad_to_deg(atan2(lamp_dir.y, -lamp_dir.x))
	place(RoomParts.desk_lamp(), Vector3(LAMP_POS.x, top, LAMP_POS.y), top, yaw)
	# crack guide: clamped to the left bench edge, part of the bench node (it
	# moves with the bench); the clamp's top jaw rests on the tabletop
	poster = BenchProps.crack_guide_poster()
	bench.add_child(poster)
	poster.position = Vector3(POSTER_POS.x, top, POSTER_POS.y)


## The machines wait for their buyer: built once, shown when owned.
func _build_machines() -> void:
	var stand := props.pieces["MachineStand"] as Node3D
	var polisher := Node3D.new()
	polisher.name = "Polisher"
	polisher.add_child(GlbModels.mesh_instance(BENCH_TOOLS, "Polisher", "Model"))
	var wheel := GlbModels.mesh_instance(BENCH_TOOLS, "PolishWheel", "Wheel")
	wheel.position = Vector3(0.15, 0.19, 0.0)
	polisher.add_child(wheel)
	stand.add_child(polisher)
	polisher.position = POLISHER_AT + Vector3(0, STAND_TOP, 0)
	var scale_node := Node3D.new()
	scale_node.name = "Scale"
	scale_node.add_child(GlbModels.mesh_instance(BENCH_TOOLS, "Scale", "Model"))
	stand.add_child(scale_node)
	scale_node.position = SCALE_AT + Vector3(0, STAND_TOP, 0)
	var vacuum := Node3D.new()
	vacuum.name = "Vacuum"
	vacuum.add_child(GlbModels.mesh_instance(BENCH_TOOLS, "Vacuum", "Model"))
	add_child(vacuum)
	vacuum.position = VACUUM_AT + Vector3(0, Workbench.TOP_Y + 0.002, 0)
	vacuum.rotation_degrees.y = 172.0
	machines = {"polisher": polisher, "scale": scale_node, "vacuum": vacuum}


# --- the game state ----------------------------------------------------------------

func _bind_state() -> void:
	if state == null:
		tools.set_owned(ToolData.RAIL)
		props.show_bin(["standart_gri", "arduvaz_mavi", "kumtasi_kehribar", "standart_gri", "demir_murdum", "kumtasi_kehribar", "standart_gri", "arduvaz_mavi", "standart_gri"])
		return
	_show_tools()
	_show_tray()
	_show_bin()
	state.tool_added.connect(func(_id: String) -> void: _show_tools())
	state.stones_changed.connect(_show_tray)
	state.bin_changed.connect(_on_bin_changed)
	geode_bench.geode_opened.connect(_on_geode_opened)
	geode_bench.mineral_collected.connect(_on_mineral_collected)
	geode_bench.memory_opened.connect(func(id: String, _at: Vector3) -> void: state.find_memory(id))
	geode_bench.memory_taken.connect(func(_id: String) -> void: state.geode_done(geode_bench.info_of(geode_bench.active)))


func _on_geode_opened(_mineral: String, _shell: String, _rarity: String, _integrity: int, q: String, _mult: float, _at: Vector3) -> void:
	state.record_crack(q)
	if state.has_tool("vacuum"):
		state.add_powder(1)


func _on_mineral_collected(mineral: String, _shell: String, _rarity: String, _integrity: int, q: String, _mult: float) -> void:
	var info := geode_bench.info_of(geode_bench.active)
	state.add_stone(StringName(mineral), q, int(info.get("grams", 100)))
	state.geode_done(info)


func _show_tools() -> void:
	tools.set_owned(state.tools)
	for id in machines:
		(machines[id] as Node3D).visible = state.has_tool(id)


func _show_bin() -> void:
	props.show_bin(state.bin.map(func(g: Dictionary) -> String: return g["shell"]))


## The bin fills or empties: show it, and let the bench take what it can hold.
func _on_bin_changed() -> void:
	if _refilling:
		return
	_refilling = true
	geode_bench.refill()
	_refilling = false
	_show_bin()


func _free_tray_spot() -> int:
	var used := _tray_stones.values().map(func(e: Array) -> int: return e[0])
	for i in BenchProps.TRAY_SPOTS:
		if not i in used:
			return i
	return BenchProps.TRAY_SPOTS - 1


## One small specimen in the tray per stone that lies there.
func _show_tray() -> void:
	var here := state.in_place("tray")
	var ids := here.map(func(s: Dictionary) -> int: return s["id"])
	for id in _tray_stones.keys():
		if not id in ids:
			(_tray_stones[id][1] as Node3D).queue_free()
			_tray_stones.erase(id)
	for s: Dictionary in here:
		if _tray_stones.has(s["id"]) or _tray_stones.size() >= BenchProps.TRAY_SPOTS:
			continue
		var k := _free_tray_spot()
		var sp := Minerals.specimen(StringName(s["mineral"]), BenchProps.TRAY_STONE, int(s["id"]))
		tray.add_child(sp)
		sp.position = BenchProps.tray_spot(k)
		sp.rotation_degrees.y = float(posmod(int(s["id"]) * 67, 360))
		MeshKit.rest_on(sp, BenchProps.TRAY_FLOOR)
		_tray_stones[s["id"]] = [k, sp]


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.light_color = Color("fff4ea")
	key.light_energy = 0.26
	key.shadow_enabled = true
	key.shadow_blur = 2.5
	key.shadow_opacity = 0.5
	key.directional_shadow_max_distance = 16.0
	key.rotation_degrees = Vector3(-55, -25, 0)
	add_child(key)
	# soft fill from the room side so nothing falls into hard darkness; lowered
	# from 0.22 in the small room, since the strip fills now reach the bench too
	_omni("FillLight", Color("e2e6ee"), 0.1, 5.0, Vector3(-0.6, 2.2, 2.2))
	# cream-amber fills under the ceiling light strips: the middle of the hall
	# never drops into a dark pit; no shadows
	for k in STRIP_FILLS.size():
		_omni("StripFill%d" % k, STRIP_COLOUR, 0.42, 6.0, STRIP_FILLS[k])
	# cool light falling in through the panorama windows and the porthole
	for k in Hangar.WINDOWS.size():
		var w: Vector2 = Hangar.WINDOWS[k]
		_omni("WindowLight%d" % k, WINDOW_COLOUR, 0.34, 4.0, Vector3((w.x + w.y) / 2.0, Hangar.WIN_CY, Hangar.WIN_Z + 0.6))
	var pc := (Hangar.PORTHOLE.x + Hangar.PORTHOLE.y) / 2.0
	_omni("PortholeLight", WINDOW_COLOUR, 0.26, 2.6, Vector3(pc, Hangar.WIN_CY, Hangar.WIN_Z + 0.4))
	# the airlock wall and the alcoves keep the same warm greige
	_omni("DoorFill", Color("ece6dc"), 0.24, 3.0, Vector3(0.0, 2.6, Hangar.DOOR_Z - 1.2))
	for k in Hangar.ALCOVES.size():
		var a: Vector2 = Hangar.ALCOVES[k]
		_omni("AlcoveLight%d" % k, STRIP_COLOUR, 0.22, 2.4, Vector3((a.x + a.y) / 2.0, 2.3, Hangar.DOOR_Z + 0.75))


func _omni(n: String, col: Color, energy: float, reach: float, pos: Vector3) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.position = pos
	add_child(l)
	return l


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

## Walls, alcoves, floor and vault on the world layer; the bench, the floor
## props and the airlock door on the props layer, each tagged with what E does
## there. Every face stands a little in front of what it covers (ribs, frames,
## the door console), so the body and the camera never touch them.
func _build_collisions() -> void:
	var world := StaticBody3D.new()
	world.name = "RoomBounds"
	world.collision_layer = WorkshopPlayer.LAYER_WORLD
	world.collision_mask = 0
	add_child(world)
	var t := 0.4
	var hw := Hangar.HALF_W
	var z0 := Hangar.WIN_Z
	var z1 := Hangar.DOOR_Z + Hangar.ALCOVE_D
	var tall := Hangar.HALL_H + 2.0 * t
	var all := AABB(Vector3(-hw - t, -t, z0 - t), Vector3(Hangar.HALL_W + 2.0 * t, tall, z1 - z0 + 2.0 * t))
	_box(world, "Floor", AABB(all.position, Vector3(all.size.x, t, all.size.z)))
	_box(world, "Ceiling", AABB(Vector3(all.position.x, Hangar.HALL_H, all.position.z), Vector3(all.size.x, t, all.size.z)))
	_box(world, "WindowWall", AABB(Vector3(all.position.x, -t, z0 + Hangar.WIN_CLEAR - t), Vector3(all.size.x, tall, t)))
	var side := hw - Hangar.SIDE_CLEAR
	_box(world, "SideWallL", AABB(Vector3(-side - t, -t, all.position.z), Vector3(t, tall, all.size.z)))
	_box(world, "SideWallR", AABB(Vector3(side, -t, all.position.z), Vector3(t, tall, all.size.z)))
	# the vault: two slabs lying on the slopes
	var slope := Vector2(Hangar.SLOPE_IN, Hangar.HALL_H - Hangar.WALL_H)
	var ang := atan2(slope.y, slope.x)
	for sx in [-1.0, 1.0]:
		var mid := Vector3(sx * (hw - slope.x / 2.0), Hangar.WALL_H + slope.y / 2.0, Hangar.MID_Z + Hangar.ALCOVE_D / 2.0)
		var out := Vector3(sx * sin(ang), cos(ang), 0) * (t / 2.0)
		var cs := _box(world, "Vault%s" % ("L" if sx < 0 else "R"), AABB(-Vector3(slope.length() / 2.0 + t, t / 2.0, all.size.z / 2.0), Vector3(slope.length() + 2.0 * t, t, all.size.z)))
		cs.position = mid + out
		cs.rotation.z = -sx * ang
	# airlock wall: segments beside the alcoves and the door, then each alcove
	var face := Hangar.DOOR_Z - Hangar.DOOR_CLEAR
	var xs := [-hw - t]
	for a in Hangar.ALCOVES:
		xs.append(a.x)
		xs.append(a.y)
	xs.append(hw + t)
	for k in range(0, xs.size(), 2):
		_box(world, "AirlockWall%d" % int(k / 2.0), AABB(Vector3(xs[k], -t, face), Vector3(xs[k + 1] - xs[k], tall, z1 + t - face)))
	for k in Hangar.ALCOVES.size():
		var a: Vector2 = Hangar.ALCOVES[k]
		var s := "L" if k == 0 else "R"
		var c := Hangar.ALCOVE_CLEAR
		_box(world, "Alcove%sSideA" % s, AABB(Vector3(a.x - t, -t, face), Vector3(t + c, tall, z1 + t - face)))
		_box(world, "Alcove%sSideB" % s, AABB(Vector3(a.y - c, -t, face), Vector3(t + c, tall, z1 + t - face)))
		_box(world, "Alcove%sBack" % s, AABB(Vector3(a.x - t, -t, z1 - c), Vector3(a.y - a.x + 2.0 * t, tall, t + c)))
		_box(world, "Alcove%sTop" % s, AABB(Vector3(a.x - t, Hangar.ALCOVE_H, face), Vector3(a.y - a.x + 2.0 * t, tall, z1 + t - face)))
	# the bench: its body, and the space just above the top (lamp, geodes) so
	# the centre dot finds the bench wherever it points on it
	var bench_box := _bounds([bench])
	var above := AABB(Vector3(bench_box.position.x, bench_box.end.y, bench_box.position.z), Vector3(bench_box.size.x, 0.55, bench_box.size.z))
	_prop_body("WorkbenchBody", "workbench", [bench_box, above])
	blockers.merge(props.build_bodies())
	# the closed airlock door: a thin face just in front of the wall face
	var dw := Hangar.DOOR_OPEN.x / 2.0 + 0.24
	_prop_body("AirlockDoorBody", "airlock_door", [AABB(Vector3(-dw, 0.0, face - 0.04), Vector3(2.0 * dw, Hangar.DOOR_OPEN.y + 0.24, 0.04))])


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


func _box(body: StaticBody3D, shape_name: String, box: AABB) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	cs.name = shape_name
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.get_center()
	body.add_child(cs)
	return cs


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
