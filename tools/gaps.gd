extends SceneTree
## Looks for places where space shows through the walls. Everything outside is
## painted magenta, the windows are shut with black, the furniture is taken out,
## and a camera looks all round from many places the player can stand on.
##
##   DISPLAY=:99 VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json godot --path . \
##     --rendering-driver vulkan --rendering-method forward_plus --resolution 1024x1024 \
##     -s res://tools/gaps.gd -- <folder for pictures> [hall|<room id> ...]
##
## Prints one GAP line for each direction with magenta in it (how many pixels,
## and where the first one points to) and keeps that picture. Last line: the
## number of such directions.

const LAYOUT := {Vector2i(-1, 0): "depo", Vector2i(2, 0): "lab", Vector2i(-1, 1): "yatak", Vector2i(2, 1): "sera", Vector2i(3, 0): "kubbe", Vector2i(3, 1): "dron"}
const LOOKS := [Vector2(0, 0), Vector2(90, 0), Vector2(180, 0), Vector2(270, 0), Vector2(0, 89.9), Vector2(0, -89.9)]
const EYE := 1.6

var _cam: Camera3D
var _out := ""
var _found := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var want := args.slice(1)
	for with_rooms in [false, true]:                # the hall is looked at with its walls whole and with every door in place
		var homes := ["hall"] if not with_rooms else ["hall"] + LAYOUT.values()
		homes = homes.filter(func(h: String) -> bool: return want.is_empty() or h in want)
		if homes.is_empty() or (not with_rooms and not want.is_empty() and not "hall" in want):
			continue
		var room := _build(with_rooms)
		for h: String in homes:
			for at: Vector3 in _stands(room, h):
				await _look_round(h + ("_doors" if with_rooms and h == "hall" else ""), at)
		room.free()
		_cam.free()
	print("GAPS %d" % _found)
	OS.kill(OS.get_process_id())


func _build(with_rooms: bool) -> WorkshopRoom:
	var st := GameState.new("defne", 1)
	if with_rooms:
		st.rooms = LAYOUT.duplicate()
	var room := WorkshopRoom.new()
	room.state = st
	root.add_child(room)
	room.process_mode = Node.PROCESS_MODE_DISABLED
	room.player.hud.show_none()
	root.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	room.hangar.space.visible = false
	for n in ["Props", "Workbench"]:
		if room.has_node(n):
			(room.get_node(n) as Node3D).visible = false
	var shut := StandardMaterial3D.new()
	shut.albedo_color = Color.BLACK
	shut.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shut.cull_mode = BaseMaterial3D.CULL_DISABLED
	for l: Light3D in room.find_children("*", "Light3D", true, false):
		l.visible = false
	for m: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).contains("Glass"):
			m.material_override = shut
	for r: StationRoom in room.rooms.find_children("*", "StationRoom", true, false):
		r.visible = true
		for p: Node3D in r.pieces.values():
			p.visible = false
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 0, 1)
	_cam = Camera3D.new()
	_cam.fov = 92.0
	_cam.near = 0.02
	_cam.far = 200.0
	_cam.environment = env
	root.add_child(_cam)
	_cam.make_current()
	return room


## Places to look from: a few in each room, two in each alcove of the hall.
func _stands(room: WorkshopRoom, home: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if home == "hall":
		for x in [-6.0, -2.0, 2.6, 6.0]:
			for z in [-3.9, 1.6, 5.4]:
				out.append(Vector3(x, EYE, z))
		for a: Vector2 in Hangar.ALCOVES:
			out.append(Vector3((a.x + a.y) / 2.0, EYE, Hangar.DOOR_Z + 0.5))
			out.append(Vector3(a.x + 0.5, EYE, Hangar.DOOR_Z + 1.0))
			out.append(Vector3(a.y - 0.5, EYE, Hangar.DOOR_Z + 1.0))
		return out
	var r: StationRoom = room.rooms.room_of(home)
	for at in [Vector3(0, EYE, 0), Vector3(-2.6, EYE, -1.9), Vector3(2.6, EYE, 1.9), Vector3(-2.6, EYE, 1.9), Vector3(2.6, EYE, -1.9)]:
		out.append(r.global_transform * at)
	return out


func _look_round(home: String, at: Vector3) -> void:
	for l: Vector2 in LOOKS:
		_cam.global_position = at
		_cam.global_basis = Basis(Vector3.UP, deg_to_rad(l.x)) * Basis(Vector3.RIGHT, deg_to_rad(l.y))
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var data := im.get_data()
		var w := im.get_width()
		var n := 0
		var first := Vector2i.ZERO
		for i in range(0, data.size(), 3):
			if data[i + 1] < 40 and data[i] > 150 and data[i + 2] > 150:
				if n == 0:
					first = Vector2i((i / 3) % w, i / 3 / w)
				n += 1
		if n == 0:
			continue
		_found += 1
		var dir := _cam.project_ray_normal(Vector2(first) * root.get_visible_rect().size / Vector2(im.get_size()))
		var file := "%s/%s_%.1f_%.1f_%d_%d.png" % [_out, home, at.x, at.z, l.x, l.y]
		im.save_png(file)
		print("GAP %s from %s looking %s: %d pixels, first towards %s  %s" % [home, at, l, n, dir.snappedf(0.001), file.get_file()])
