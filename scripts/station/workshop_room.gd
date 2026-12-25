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
const SAMPLE_SLOTS := [Vector3(0.200, 0.0, 0.205), Vector3(0.290, 0.0, 0.220), Vector3(0.232, 0.0, 0.128), Vector3(0.316, 0.0, 0.140)]
const QUEUE_SLOTS := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]

## BENCH camera: position, the point it looks at, vertical field of view.
const BENCH_VIEW := [Vector3(0.05, 1.5, 0.98), Vector3(0.0, 0.93, -0.06), 52.0]
## Where the player starts: between the airlock and the bench island, looking
## across the hangar at the bench and the window wall. (yaw, pitch) in degrees.
const SPAWN := Vector3(0.0, 0.0, 3.1)
const SPAWN_LOOK := Vector2(0.0, -7.0)
## Machines on the stand beside the bench (stand space) once they are bought.
const POLISHER_AT := Vector3(-0.2, 0.0, 0.01)
const SCALE_AT := Vector3(0.27, 0.0, 0.0)
const STAND_TOP := 0.866
const VACUUM_AT := Vector3(0.64, 0.0, 0.345)     # on the bench, front right
const BENCH_TOOLS := "res://assets/models/tools/bench_tools.glb"
const MACHINES := "res://assets/models/hangar_props/props_machines.glb"
const GUESTS_AT := Vector3((Hangar.ALCOVES[0].y + Hangar.DOOR_SPAN.x) / 2.0, 0, HangarProps.BACK)      # the wall left of the airlock
const LASER_AT := Vector3(4.25, 0.0, 2.35)       # on the free floor right of the bench
const LASER_YAW := -64.0
const LASER_BOX := AABB(LASER_AT + Vector3(-0.6, 0, -0.6), Vector3(1.2, 1.1, 1.2))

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
var hands: PlayerHands
var wrist: WristScreen                    # what the little screen on the arm shows
var hangar: Hangar
var props: HangarProps
var light: RoomLight
var tools: BenchTools
var life: RoomLife
var outside: OutsideView
var flight: DroneStation
var work: DroneWork                             # the drones' repair stand
var visit: VisitStage
var film: GuestFilm                             # what goes on outside before a guest comes in
var hold: StoneHold                             # a stone in the player's hand
var tablet: TabletHold                          # the tablet in both hands
var guests: GuestCorner                         # the visitors' shelf, crate and list by the airlock
var samples: Array[Node3D] = []                 # stones that lie on the bench for show
var sound: RoomSound
var rooms: StationRooms
var state: GameState
var tray: Node3D
var machines := {}                        # tool id -> Node3D on the stand
var _tray_stones := {}                    # stone id -> [spot index, node]
var _refilling := false
var _laser_body: StaticBody3D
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
	_build_lamps()
	life = RoomLife.new()
	add_child(life)
	life.setup(self, state)
	_build_camera()
	_build_collisions()
	_build_player()
	_bind_state()
	sound = RoomSound.new()
	sound.setup(self, state)
	add_child(sound)
	rooms = StationRooms.new()
	add_child(rooms)
	rooms.setup(self, state)
	if state != null:
		outside = OutsideView.new()
		add_child(outside)
		outside.setup(self)
		flight = DroneStation.new()
		add_child(flight)
		flight.setup(self, state)
		work = DroneWork.new()
		add_child(work)
		work.setup(self, state)
		hands.work = work
		visit = VisitStage.new()
		add_child(visit)
		visit.setup(self, state)
		film = GuestFilm.new()
		add_child(film)
		film.setup(self)
	guests = GuestCorner.new()
	add_child(guests)
	guests.transform = Transform3D(Basis(Vector3.UP, PI), GUESTS_AT)
	guests.setup(light, player)
	if state != null:
		guests.bind(state)
	else:
		guests.show_gifts(GiftData.ids())
	hold = StoneHold.new()
	add_child(hold)
	hold.setup(self, state)
	hands.hold = hold
	light.spare_the_sun(props)
	tablet = TabletHold.new()
	camera.add_child(tablet)
	tablet.setup(self)
	hands.tablet = tablet


## The stand of drone `i`, null while there is none.
func stand_of(i: int) -> DroneStand:
	if i == 0:
		return flight.stand
	return rooms.stands[i - 1] if rooms != null and i <= rooms.stands.size() else null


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
	# samples on the right front corner of the mat, out of the way of the work
	var row := [&"citrine", &"rose_quartz", &"ruby", &"turquoise"]
	for i in row.size():
		var sp := Minerals.specimen(row[i], SPECIMEN_SIZE)
		samples.append(place(sp, SAMPLE_SLOTS[i] + Vector3(0, top, 0), mat_top, -20.0 + i * 25.0))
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
	geode_bench.setup(hammer, chisel, tray, mat_top, top, ACTIVE_SLOT, QUEUE_SLOTS, randi() % 100000 + 1)
	geode_bench.warm_up()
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
	var laser := Node3D.new()
	laser.name = "LaserPlatform"
	laser.add_child(GlbModels.mesh_instance(MACHINES, "LaserBase", "Model"))
	add_child(laser)
	laser.position = LASER_AT
	laser.rotation_degrees.y = LASER_YAW
	machines = {"polisher": polisher, "scale": scale_node, "vacuum": vacuum, "laser": laser}


# --- the game state ----------------------------------------------------------------

func _bind_state() -> void:
	if state == null:
		tools.set_owned(ToolData.RAIL)
		geode_bench.fine.set_owned(["needle", "airpen"])
		_show_machines(["polisher", "scale", "vacuum"])
		props.show_bin(["standart_gri", "arduvaz_mavi", "kumtasi_kehribar", "standart_gri", "demir_murdum", "kumtasi_kehribar", "standart_gri", "arduvaz_mavi", "standart_gri"])
		return
	_show_tools()
	_show_tray()
	_show_bin()
	state.at_bench = false
	player.mode_changed.connect(func(m: String) -> void: state.at_bench = m == WorkshopPlayer.BENCH)
	state.tool_added.connect(func(_id: String) -> void: _show_tools())
	state.stones_changed.connect(_show_tray)
	state.bin_changed.connect(_on_bin_changed)
	state.memory_geode_gone.connect(geode_bench.take_away)
	geode_bench.put_back = func(info: Dictionary) -> void: state.geode_done(info, true)
	geode_bench.memory_waits = func() -> bool: return state.bin.any(func(g: Dictionary) -> bool: return g["memory"] != "")
	geode_bench.mineral_collected.connect(_on_mineral_collected)
	geode_bench.memory_opened.connect(func(id: String, _at: Vector3) -> void: state.find_memory(id))
	geode_bench.memory_taken.connect(func(_id: String) -> void: state.geode_done(geode_bench.info_of(geode_bench.active)))


func _on_mineral_collected(mineral: String, _shell: String, _rarity: String, _integrity: int, q: String, _mult: float) -> void:
	var info := geode_bench.info_of(geode_bench.active)
	state.record_crack(q)
	if state.has_tool("vacuum"):
		state.add_powder(1)
	state.add_stone(StringName(mineral), q, int(info.get("grams", 100)), geode_bench.cleaned)
	state.geode_done(info)


func _show_tools() -> void:
	tools.set_owned(state.tools)
	geode_bench.fine.set_owned(state.tools)
	_show_machines(state.tools)


## Machines appear once they are owned; the stand answers to E when one of its
## two machines is on it, the laser platform is solid only when it is there.
func _show_machines(owned: Array) -> void:
	for id in machines:
		(machines[id] as Node3D).visible = id in owned
	_laser_body.collision_layer = WorkshopPlayer.LAYER_PROPS if "laser" in owned else 0
	if "laser" in owned:
		blockers["LaserBody/Box0"] = LASER_BOX
	else:
		blockers.erase("LaserBody/Box0")
	var stand := props.bodies["MachineStand"] as StaticBody3D
	if "polisher" in owned or "scale" in owned:
		stand.set_meta("interact_id", "machine_stand")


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


## The stones in the tray: id -> [spot, node].
func tray_stones() -> Dictionary:
	return _tray_stones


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
		var sp := Minerals.specimen(Minerals.model_of(StringName(s["mineral"]), s["quality"]), BenchProps.TRAY_STONE)
		GeodeBench.apply_quality(sp, s["quality"], float(s.get("clean", 1.0)))
		tray.add_child(sp)
		sp.position = BenchProps.tray_spot(k)
		sp.rotation_degrees.y = float(posmod(int(s["id"]) * 67, 360))
		MeshKit.rest_on(sp, BenchProps.TRAY_FLOOR)
		_tray_stones[s["id"]] = [k, sp]


## Small lights that belong to a piece of furniture (they move with it).
func _build_lamps() -> void:
	light = RoomLight.new()
	light.name = "Light"
	add_child(light)
	light.build()
	var glow := {
		"PendantLamp": ["Bulb", RoomLight.LAMP_COLOUR, 1.2, 2.6, Vector3(0, -0.98, 0)],
		"HydroPlanter": ["Grow", Color("ffc9e0"), 0.6, 1.5, Vector3(0, 1.55, 0.3)],
		"TradeKiosk": ["Screen", Color("8fd0c8"), 0.5, 1.7, Vector3(0, 1.45, 0.75)],
		"ResearchConsole": ["Screen", Color("8fc7d8"), 0.45, 1.6, Vector3(0, 1.25, 0.6)],
		"DroneDesk": ["Screen", Color("86cfd8"), 0.45, 1.5, Vector3(0, 1.25, 0.15)],
		"JarShelf": ["Strip", RoomLight.LAMP_COLOUR, 0.45, 1.5, Vector3(0, 1.95, 0.45)],
	}
	for n: String in glow:
		var p := props.pieces.get(n) as Node3D
		if p != null:
			var g: Array = glow[n]
			light.omni(g[0], g[1], g[2], g[3], g[4], p)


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
	_side_wall(world, "L", [])
	_side_wall(world, "R", [])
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
	# the laser platform stands in the way only once it is bought
	_laser_body = _prop_body("LaserBody", "laser", [LASER_BOX])
	# the closed airlock door: a thin face just in front of the wall face
	var dw := Hangar.DOOR_OPEN.x / 2.0 + 0.24
	_prop_body("AirlockDoorBody", "airlock_door", [AABB(Vector3(-dw, 0.0, face - 0.04), Vector3(2.0 * dw, Hangar.DOOR_OPEN.y + 0.24, 0.04))])


## The solid face of a long wall, with a doorway at every z in `cuts`.
func _side_wall(world: StaticBody3D, side: String, cuts: Array) -> void:
	var t := 0.4
	var x := Hangar.HALF_W - Hangar.SIDE_CLEAR if side == "R" else -Hangar.HALF_W + Hangar.SIDE_CLEAR - t
	var gap := RoomDoor.OPEN.x / 2.0 - 0.02
	var tall := Hangar.HALL_H + 2.0 * t
	var z := Hangar.WIN_Z - t
	var n := 0
	for c: float in cuts + [INF]:
		var till := c - gap if c < INF else Hangar.DOOR_Z + Hangar.ALCOVE_D + t
		_box(world, "SideWall%s%s" % [side, "" if n == 0 else str(n)], AABB(Vector3(x, -t, z), Vector3(t, tall, till - z)))
		if c < INF:
			_box(world, "SideWall%sTop%d" % [side, n], AABB(Vector3(x, RoomDoor.OPEN.y, c - gap), Vector3(t, tall - RoomDoor.OPEN.y - t, 2.0 * gap)))
		z = c + gap
		n += 1


## A room docked at this bay: cuts its doorway into the solid wall.
func open_side_wall(bay: String) -> void:
	var world := get_node("RoomBounds") as StaticBody3D
	for c in world.get_children():
		if String(c.name).begins_with("SideWall" + bay[0]):
			world.remove_child(c)
			c.free()
	var cuts := []
	for b: String in props.open_bays:
		if b[0] == bay[0]:
			cuts.append(Hangar.BAYS[b])
	cuts.sort()
	_side_wall(world, bay[0], cuts)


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
	geode_bench.lean = player.lean
	add_child(player)
	var look: Dictionary = state.look if state != null else {}
	hands = PlayerHands.new()
	camera.add_child(hands)
	hands.setup(player, tools, geode_bench, look)
	var body := PlayerBody.new()
	body.setup(CharacterData.colours(look))
	player.set_body(body)
	tools.belt_changed.connect(body.carry)
	tools.give_belt()
	wrist = WristScreen.new()
	wrist.setup(state)
	add_child(wrist)
	body.show_screen(wrist.get_texture())
	hands.left.wear(body.watch())
	body.show_name(state.called() if state != null else CharacterData.NO_NAME)
	if state != null:
		state.upkeep_changed.connect(_on_upkeep)


## The player looks at the wrist screen when energy or air runs low.
func _on_upkeep(_kind: String, low: bool) -> void:
	if not low or player.busy or player.mode != WorkshopPlayer.WALK:
		return
	if player.is_outside():
		player.body.look_at_wrist()
	else:
		hands.gesture("wrist", 2.6)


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
