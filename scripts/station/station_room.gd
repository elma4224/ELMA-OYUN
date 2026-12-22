class_name StationRoom
extends Node3D
## One room docked to the workshop: its shell from the hangar's own wall, floor
## and window modules, what RoomSets puts into it, its lamps and its walls to
## bump into. StationRooms opens the doors and shows what the game keeps here.

const CLEAR := 0.13                     # solid faces stand this far in front of the walls
const T := 0.4                          # thickness of the solid boxes
const SIDES := ["W", "E", "IN"]
const HULL := 0.16                      # the sun's hull stands this far outside

var id := ""
var cell := Vector2i.ZERO
var pieces := {}                        # name -> Node3D
var bodies := {}                        # name -> StaticBody3D
var boxes := {}                         # name -> AABB in room space
var doors := {}                         # side -> RoomDoor
var lamps: Array[Node3D] = []
var _hangar: Hangar
var _walls := {}                        # side -> Node3D
var _bounds: StaticBody3D
var _paint: BaseMaterial3D


func build(p_id: String, p_cell: Vector2i, hangar: Hangar, light: RoomLight) -> void:
	id = p_id
	cell = p_cell
	name = "Room_" + id
	_hangar = hangar
	position = RoomSets.centre(cell)
	rotation_degrees.y = RoomSets.yaw(cell)
	var data := RoomSets.info(id)
	_build_deck(data.get("dome", false))
	_build_window_wall(data["windows"])
	for s: String in SIDES:
		_build_side(s, null)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_module(self, Hangar.WALLS, "CornerPost", Vector3(sx * (RoomSets.W / 2.0 - 0.1), 0, sz * (RoomSets.D / 2.0 - 0.1)))
	_build_seals()
	_paint_walls(data.get("walls", Color.WHITE))
	_build_pieces(data["pieces"], light)
	_build_light(data, light)
	_build_bounds()


func _module(parent: Node3D, path: String, mesh: String, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var m := _hangar.module(parent, path, mesh, at, turn)
	if _paint != null and path == Hangar.WALLS:
		m.material_override = _paint
	return m


## Every room has its own coat of paint over the same wall panels.
func _paint_walls(col: Color) -> void:
	if col == Color.WHITE:
		return
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not (String(m.name).begins_with("WallPanel") or String(m.name).begins_with("CornerPost")):
			continue
		if _paint == null:
			_paint = m.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
			_paint.albedo_color = col
		m.material_override = _paint


## Strips behind the joints of walls, ceiling and floor, so that no space shows
## through them. The doorways keep free of the ones on the floor.
func _build_seals() -> void:
	var g := Node3D.new()
	g.name = "Seals"
	add_child(g)
	var w := RoomSets.W
	var d := RoomSets.D
	var free := RoomDoor.WIDTH / 2.0 - 0.06
	for e: Array in [[Vector3(0, 0, -d / 2.0), Vector3.BACK, w, NAN], [Vector3(0, 0, d / 2.0), Vector3.FORWARD, w, 0.0],
			[Vector3(-w / 2.0, 0, 0), Vector3.RIGHT, d, RoomSets.DOOR_AT], [Vector3(w / 2.0, 0, 0), Vector3.LEFT, d, RoomSets.DOOR_AT]]:
		var along := Vector3.RIGHT if (e[1] as Vector3).x == 0.0 else Vector3.BACK
		_hangar.seal(g, e[0] + Vector3(0, RoomSets.TOP, 0), e[1], Vector3.DOWN, e[2] + 0.3)
		var parts := [[-e[2] / 2.0 - 0.1, e[2] / 2.0 + 0.1]]
		if not is_nan(e[3]):
			parts = [[-e[2] / 2.0 - 0.1, e[3] - free], [e[3] + free, e[2] / 2.0 + 0.1]]
		for p: Array in parts:
			_hangar.seal(g, e[0] + along * (p[0] + p[1]) / 2.0, e[1], Vector3.UP, p[1] - p[0], 0.45)


# --- the shell --------------------------------------------------------------------

## Floor and ceiling tiles of 1.44 m; the odd half tile lies under the wall
## toward the other row.
func _build_deck(with_dome: bool) -> void:
	var g := Node3D.new()
	g.name = "Deck"
	add_child(g)
	for i in 5:
		for j in 4:
			var at := Vector3(-2.88 + 1.44 * i, 0, -RoomSets.D / 2.0 + 0.72 + 1.44 * j)
			_module(g, Hangar.FLOOR, "FloorVent" if (i == 4 and j == 2) or (i == 0 and j == 1) else "FloorTile", at)
			if with_dome and i > 0 and i < 4:
				continue
			_module(g, Hangar.CEILING, "CeilingLight" if i % 2 == 1 else "CeilingPanel", at + Vector3(0, RoomSets.TOP, 0))
	if with_dome:
		_module(g, RoomDoor.KIT, "Dome", Vector3(0, RoomSets.TOP, 0))


## Takes the floor tile round `at` out: a drone's lift comes up there.
func lift_tile(at: Vector3) -> void:
	for t in get_node("Deck").get_children():
		if (t as Node3D).position.distance_to(at) < 0.1:
			t.get_parent().remove_child(t)
			t.queue_free()


func _wall(n: String, at: Vector3, turn: float) -> Node3D:
	var w := Node3D.new()
	w.name = n
	add_child(w)
	w.position = at
	w.rotation_degrees.y = turn
	return w


## Wall columns between two x of a wall; half a column fills an odd end.
func _columns(wall: Node3D, x0: float, x1: float, from_right := false) -> void:
	var n := 0
	while x1 - x0 > 0.05:
		var w := minf(Hangar.GRID, x1 - x0)
		var x := x1 - w / 2.0 if from_right else x0 + w / 2.0
		var m := _module(wall, Hangar.WALLS, "WallPanelInset" if n % 3 == 1 and w > 0.5 else "WallPanel", Vector3(x, 0, 0))
		m.scale.x = w / Hangar.GRID
		if from_right:
			x1 -= w
		else:
			x0 += w
		n += 1


func _build_window_wall(windows: Array) -> void:
	var w := _wall("WindowWall", Vector3(0, 0, -RoomSets.D / 2.0), 0.0)
	var x := -RoomSets.W / 2.0
	for d: Array in windows:
		var wide := 2.88 if d[0] == "pano" else 1.44
		var c: float = d[1]
		_columns(w, x, c - wide / 2.0)
		var piece := _module(w, Hangar.OPENINGS, "PanoramaWindow" if d[0] == "pano" else "PortholeWall", Vector3(c, 0, 0))
		if d[0] == "pano":
			_hangar.shut_frame(piece)
		_module(w, Hangar.GLASS, "PanoramaGlass" if d[0] == "pano" else "PortholeGlass", Vector3(c, 0, 0))
		x = c + wide / 2.0
	_columns(w, x, RoomSets.W / 2.0)


## Whether a neighbour could ever dock at this side (the plan's edge has none).
func _can_dock(s: String) -> bool:
	if s == "IN":
		return true
	for dir in [Vector2i(-1, 0), Vector2i(1, 0)]:
		if RoomSets.side(cell, dir) == s:
			return RoomData.on_grid(cell + dir) or (cell + dir) in RoomData.HANGAR
	return false


## A side wall: plain, with a shut dock, or with the door that leads on.
func _build_side(s: String, door: RoomDoor) -> void:
	if _walls.has(s):
		(_walls[s] as Node3D).free()
	var at := RoomSets.dock(s)
	var length := RoomSets.W if s == "IN" else RoomSets.D
	var middle := Vector3(0, 0, RoomSets.D / 2.0) if s == "IN" else Vector3(at.origin.x, 0, 0)
	var w := _wall("Wall" + s, middle, rad_to_deg(at.basis.get_euler().y))
	_walls[s] = w
	if not _can_dock(s):
		_columns(w, -length / 2.0, length / 2.0)
		return
	var x: float = (w.transform.affine_inverse() * at.origin).x
	_columns(w, -length / 2.0, x - RoomDoor.WIDTH / 2.0, true)
	_columns(w, x + RoomDoor.WIDTH / 2.0, length / 2.0)
	if door == null:
		_module(w, RoomDoor.KIT, "DockBlank", Vector3(x, 0, 0))
		_hangar.seal(w, Vector3(x, 0, 0), Vector3.BACK, Vector3.UP, RoomDoor.WIDTH, 0.45)
		return
	w.add_child(door)
	door.position = Vector3(x, 0, 0)
	doors[s] = door


## Opens the way on this side; `to` names the room behind it.
func open_side(s: String, to: String) -> RoomDoor:
	var d := RoomDoor.new()
	d.build(to)
	_build_side(s, d)
	_build_bounds()
	return d


# --- what stands in it --------------------------------------------------------------

func _build_pieces(list: Dictionary, light: RoomLight) -> void:
	var g := Node3D.new()
	g.name = "Pieces"
	add_child(g)
	for n: String in list:
		var p: Dictionary = list[n]
		var node := Node3D.new()
		node.name = n
		g.add_child(node)
		var mi := GlbModels.mesh_instance(RoomSets.path_of(p), p.get("mesh", n), "Model")
		if n in ["Rug", "Mark"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		node.position = p["at"]
		node.rotation_degrees.y = p.get("yaw", 0.0)
		pieces[n] = node
		if p.has("lamp"):
			var l: Array = p["lamp"]
			lamps.append(light.lamp(n + "Lamp", l[0], l[1], l[2], l[3], node))
		var box: Variant = p.get("box", null)
		if box is bool:
			continue
		var solid: AABB = box if box is AABB else mi.get_aabb()
		boxes[n] = node.transform * solid
		bodies[n] = _body(node, n, solid, p.get("hook", ""))


func _body(parent: Node3D, n: String, box: AABB, hook: String) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = n + "Body"
	b.collision_layer = WorkshopPlayer.LAYER_PROPS
	b.collision_mask = 0
	if hook != "":
		b.set_meta("interact_id", hook)
	parent.add_child(b)
	_box(b, "Box0", box)
	return b


static func _box(body: StaticBody3D, n: String, box: AABB) -> void:
	var cs := CollisionShape3D.new()
	cs.name = n
	var bs := BoxShape3D.new()
	bs.size = box.size
	cs.shape = bs
	cs.position = box.get_center()
	body.add_child(cs)


# --- light ----------------------------------------------------------------------------

func _build_light(data: Dictionary, light: RoomLight) -> void:
	var c: Array = data["light"]
	var holes := []
	for d: Array in data["windows"]:
		var wide: bool = d[0] == "pano"
		holes.append([d[1], RoomLight.WINDOW / 2.0 if wide else Vector2.ONE * RoomLight.PORT_R, RoomLight.WINDOW_R if wide else RoomLight.PORT_R])
		var size := RoomLight.WINDOW if wide else Vector2.ONE * RoomLight.PORT_R * 1.7
		lamps.append(light.area_lamp("Sky", RoomLight.SKY_COLOUR, 1.0 if wide else 0.4, 5.0 if wide else 3.2, size, Vector3(d[1], Hangar.WIN_CY, -RoomSets.D / 2.0 + 0.05), Vector3(0, 180, 0), self, false))
	var strips := [-1.44, 1.44] if not data.get("dome", false) else [-2.88, 2.88]
	for x: float in strips:
		lamps.append(light.area_lamp("Strip", c[0], c[1], 4.6, Vector2(0.3, 4.2), Vector3(x, RoomSets.TOP - 0.1, 0), Vector3(-90, 0, 0), self, true))
	var hull := MeshInstance3D.new()
	hull.name = "SunBlocker"
	hull.mesh = RoomLight.hull_mesh(AABB(Vector3(-RoomSets.W / 2.0 - HULL, -0.3, -RoomSets.D / 2.0 - HULL), Vector3(RoomSets.W + 2.0 * HULL, RoomSets.TOP + 0.6, RoomSets.D + 2.0 * HULL)), holes,
		1.9 if data.get("dome", false) else 0.0)
	hull.layers = RoomLight.BLOCKER_LAYER
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(hull)


# --- walls to bump into -----------------------------------------------------------------

func _build_bounds() -> void:
	if _bounds != null:
		_bounds.free()
	_bounds = StaticBody3D.new()
	_bounds.name = "Bounds"
	_bounds.collision_layer = WorkshopPlayer.LAYER_WORLD
	_bounds.collision_mask = 0
	add_child(_bounds)
	var hw := RoomSets.W / 2.0
	var hd := RoomSets.D / 2.0
	var tall := RoomSets.TOP + 2.0 * T
	_box(_bounds, "Floor", AABB(Vector3(-hw - T, -T, -hd - T), Vector3(RoomSets.W + 2.0 * T, T, RoomSets.D + 2.0 * T)))
	_box(_bounds, "Ceiling", AABB(Vector3(-hw - T, RoomSets.TOP, -hd - T), Vector3(RoomSets.W + 2.0 * T, T, RoomSets.D + 2.0 * T)))
	_box(_bounds, "WindowWall", AABB(Vector3(-hw - T, -T, -hd + CLEAR - T), Vector3(RoomSets.W + 2.0 * T, tall, T)))
	var gap := RoomDoor.OPEN.x / 2.0 - 0.02
	for s: String in SIDES:
		var along := -hw - T if s == "IN" else -hd - T
		var till := -along
		var c := 0.0 if s == "IN" else RoomSets.DOOR_AT
		var parts := [[along, till, -T, tall]] if not doors.has(s) else [[along, c - gap, -T, tall], [c + gap, till, -T, tall], [c - gap, c + gap, RoomDoor.OPEN.y, tall - RoomDoor.OPEN.y - T]]
		for i in parts.size():
			var p: Array = parts[i]
			var box: AABB
			match s:
				"W":
					box = AABB(Vector3(-hw + CLEAR - T, p[2], p[0]), Vector3(T, p[3], p[1] - p[0]))
				"E":
					box = AABB(Vector3(hw - CLEAR, p[2], p[0]), Vector3(T, p[3], p[1] - p[0]))
				_:
					box = AABB(Vector3(p[0], p[2], hd - CLEAR), Vector3(p[1] - p[0], p[3], T))
			_box(_bounds, "Wall%s%d" % [s, i], box)
