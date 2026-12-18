class_name WorkshopRoom
extends Node3D
## The workshop corner: wall with porthole, shelf, vent and conduits, the
## modular workbench, and the objects on it, lit by a warm lamp against cool
## space light. Run with  -- --view=wide|close  --shot=<png path>  to capture.

const ROOM_W := 3.6
const ROOM_H := 2.6
const SIDE_LEN := 3.2
const WALL_Z := -0.52                     # front face of the back wall panels
const PORTHOLE := Vector2(-0.72, 1.62)    # wall X / Y of the porthole centre
const VENT := Vector2(1.44, 0.48)
const SHELF := Vector3(0.66, 1.56, 0.0)   # shelf top centre (z set from WALL_Z)
const LAMP_POS := Vector2(0.6, -0.26)     # lamp base on the tabletop (x, z)
const MAT_POS := Vector2(-0.02, 0.06)

const CAMERAS := {
	"wide": [Vector3(0.0, 1.75, 2.2), Vector3(0.0, 1.08, -0.2), 50.0],
	"close": [Vector3(0.05, 1.5, 0.98), Vector3(0.0, 0.93, -0.06), 52.0],
}

@export var view := "wide"

## Every seated object: node -> the height it must rest on. Used by the tests.
var supports := {}
var bench: Workbench
var camera: Camera3D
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


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10162b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d3ea")
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.25
	env.ssao_enabled = true          # Forward+ only; ignored by the mobile/compat renderers
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_shell() -> void:
	# navy floor with faint tile seams
	MeshKit.add_box(self, Vector3(ROOM_W, 0.06, SIDE_LEN), Vector3(0, -0.03, WALL_Z + SIDE_LEN / 2.0 - 0.05), StationMats.FLOOR, StationMats.polymer(), 0.0, "Floor")
	var seam := MeshKit._tint(StationMats.FLOOR, 0.75)
	for i in range(1, 4):
		MeshKit.add_box(self, Vector3(ROOM_W, 0.002, 0.008), Vector3(0, 0.0008, WALL_Z + i * 0.8), seam, StationMats.polymer(), 0.0)
	for i in range(-2, 3):
		MeshKit.add_box(self, Vector3(0.008, 0.002, SIDE_LEN), Vector3(i * 0.8, 0.0008, WALL_Z + SIDE_LEN / 2.0), seam, StationMats.polymer(), 0.0)
	# back wall with the porthole and vent cut-outs
	var pw := RoomParts.PANEL_W
	var port_rect := Rect2(PORTHOLE.x - pw / 2.0, PORTHOLE.y - pw / 2.0, pw, pw)
	var vent_rect := Rect2(VENT.x - pw / 2.0, RoomParts.BASEBOARD_H, pw, RoomParts.PANEL_H)
	var back := RoomParts.panel_wall(ROOM_W, ROOM_H, [port_rect, vent_rect], 3)
	back.name = "BackWall"
	back.position = Vector3(0, 0, WALL_Z)
	add_child(back)
	var port := RoomParts.porthole()
	port.position = Vector3(PORTHOLE.x, PORTHOLE.y, 0)
	back.add_child(port)
	MeshKit.add_box(back, Vector3(pw - RoomParts.PANEL_GAP, RoomParts.PANEL_H - RoomParts.PANEL_GAP, RoomParts.PANEL_T), Vector3(VENT.x, vent_rect.get_center().y, -RoomParts.PANEL_T / 2.0), StationMats.WHITE_PANEL, StationMats.polymer(), 0.012, "VentPanel")
	var v := RoomParts.vent()
	v.position = Vector3(VENT.x, VENT.y, 0.0)
	back.add_child(v)
	# side walls
	for sx in [-1.0, 1.0]:
		var side := RoomParts.panel_wall(SIDE_LEN, ROOM_H, [], 5 + int(sx))
		side.name = "SideWall%s" % ("L" if sx < 0 else "R")
		side.position = Vector3(sx * ROOM_W / 2.0, 0, WALL_Z + SIDE_LEN / 2.0)
		side.rotation_degrees = Vector3(0, -90.0 * sx, 0)
		add_child(side)
	# conduits: two runs along the top, one riser in the left corner
	var top_y := ROOM_H - 0.22
	back.add_child(RoomParts.conduit(Vector3(-ROOM_W / 2.0, top_y, 0.045), Vector3(ROOM_W / 2.0, top_y, 0.045), 0.032))
	back.add_child(RoomParts.conduit(Vector3(-ROOM_W / 2.0, top_y - 0.09, 0.04), Vector3(ROOM_W / 2.0, top_y - 0.09, 0.04), 0.022, 0.72))
	back.add_child(RoomParts.conduit(Vector3(-1.3, RoomParts.BASEBOARD_H, 0.04), Vector3(-1.3, top_y - 0.03, 0.04), 0.026, 0.5))
	# warning stripes: above the vent, beside the porthole, along the corner
	RoomParts._decal(back, Vector2(pw - 0.06, 0.05), Vector3(VENT.x, vent_rect.end.y + 0.05, 0.004))
	RoomParts._decal(back, Vector2(0.05, 0.5), Vector3(PORTHOLE.x + pw / 2.0 + 0.045, PORTHOLE.y, 0.004))
	RoomParts._decal(back, Vector2(ROOM_W - 0.1, 0.035), Vector3(0, RoomParts.BASEBOARD_H + 0.03, 0.004))


func _build_wall_props() -> void:
	var sh := RoomParts.shelf(0.7)
	sh.position = Vector3(SHELF.x, SHELF.y, WALL_Z)
	add_child(sh)
	var jars := [
		[StationMats.CRYSTAL_YELLOW.lerp(StationMats.ORANGE, 0.35), 0.0, 0.62],
		[StationMats.CRYSTAL_WHITE, 0.0, 0.5],
		[StationMats.CRYSTAL_CYAN, 1.6, 0.7],
	]
	for i in jars.size():
		var j: Array = jars[i]
		var jar := RoomParts.jar(j[0], j[1], j[2])
		place(jar, Vector3(SHELF.x - 0.2 + i * 0.2, SHELF.y + 0.1, WALL_Z + RoomParts.SHELF_DEPTH / 2.0), SHELF.y)


func _build_desk_props() -> void:
	var top := Workbench.TOP_Y
	var mat := place(BenchProps.work_mat(), Vector3(MAT_POS.x, top, MAT_POS.y), top)
	var mat_top := top + BenchProps.MAT_THICK
	place(BenchProps.chisel(), Vector3(-0.27, top, 0.17), mat_top, 18.0)
	place(BenchProps.geode_half(0.085, 21, [StationMats.CRYSTAL_YELLOW, StationMats.CRYSTAL_WHITE]), Vector3(-0.13, top, -0.01), mat_top, 10.0, 38.0)
	place(BenchProps.geode_half(0.074, 8, [StationMats.CRYSTAL_CYAN, StationMats.CRYSTAL_WHITE]), Vector3(0.12, top, 0.01), mat_top, -25.0, 30.0)
	var laid := [StationMats.CRYSTAL_YELLOW, StationMats.CRYSTAL_CYAN, StationMats.CRYSTAL_WHITE]
	for i in 3:
		place(BenchProps.loose_crystal(0.07 - i * 0.006, laid[i]), Vector3(-0.1 + i * 0.075, top, 0.17), mat_top, -8.0 + i * 8.0)
	place(BenchProps.hammer(), Vector3(0.53, top, 0.12), top, -60.0)
	place(BenchProps.sorting_tray(), Vector3(-0.56, top, -0.17), top, 4.0)
	place(BenchProps.rock(0.06, 3), Vector3(0.22, top, -0.3), top, 0.0)
	place(BenchProps.rock(0.045, 9), Vector3(0.05, top, -0.31), top, 40.0)
	var lamp_dir := (MAT_POS + Vector2(0.03, -0.07)) - LAMP_POS
	var yaw := rad_to_deg(atan2(lamp_dir.y, -lamp_dir.x))
	place(RoomParts.desk_lamp(), Vector3(LAMP_POS.x, top, LAMP_POS.y), top, yaw)
	mat.name = "WorkMat"


func _build_lights() -> void:
	var key := DirectionalLight3D.new()
	key.name = "KeyLight"
	key.light_color = Color("fff3e6")
	key.light_energy = 0.36
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.shadow_opacity = 0.75
	key.rotation_degrees = Vector3(-52, -28, 0)
	add_child(key)
	# cool light falling in through the porthole
	var port := OmniLight3D.new()
	port.name = "PortholeLight"
	port.light_color = Color("b9cff5")
	port.light_energy = 0.32
	port.omni_range = 2.6
	port.position = Vector3(PORTHOLE.x, PORTHOLE.y, WALL_Z + 0.35)
	add_child(port)
	# soft cool fill from the room side
	var fill := OmniLight3D.new()
	fill.name = "FillLight"
	fill.light_color = Color("cfdcf5")
	fill.light_energy = 0.2
	fill.omni_range = 4.0
	fill.position = Vector3(-0.9, 2.1, 1.6)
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
