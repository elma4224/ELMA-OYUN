class_name Hangar
extends Node3D
## The workshop hangar (Paket 3): 14.40 x 11.52 x 4.80 m inside, built only
## from the Blender kits in assets/models/hangar (tools/blender/build_hangar.py).
## Hangar space = room space: the bench stands at the origin, the window wall
## is at -Z, the airlock wall at +Z.
##
## Window wall (z = WIN_Z): two wide panorama windows left of centre and the
## porthole on the right, the broken planet Zuva outside (SpaceView). Airlock wall (z = DOOR_Z):
## the closed double-leaf airlock door in the middle, an empty alcove on each
## side (a maintenance hatch in the right one). Long walls: plain modules, a
## bare frame on the left wall for the trade kiosk of Paket 4. Ribs rise from
## the long walls into the chamfered vault every 2.88 m; pipes run along the
## wall tops, a gantry crane rides two rails under the ribs.
## Architecture casts no shadows (the key light reaches the room through it;
## RoomLight has its own hull that keeps the sun out).

const DIR := "res://assets/models/hangar/"
const WALLS := DIR + "hangar_walls.glb"
const FLOOR := DIR + "hangar_floor.glb"
const CEILING := DIR + "hangar_ceiling.glb"
const RIBS := DIR + "hangar_ribs.glb"
const METAL := DIR + "hangar_metal.glb"
const OPENINGS := DIR + "hangar_openings.glb"
const DOOR := DIR + "airlock_door.glb"
const GLASS := DIR + "hangar_glass.glb"
const LINES := DIR + "floor_lines.glb"
const SEALS := DIR + "hangar_seals.glb"
const SEAL_LEN := 1.44

const GRID := 0.72
const HALL_W := 14.4                 # 20 x 0.72
const HALL_D := 11.52                # 16 x 0.72
const HALL_H := 4.8
const WALL_H := 3.2                  # straight walls; the vault rises above
const SLOPE_IN := 2.16               # vault slope: 2.16 m in, 1.6 m up
const HALF_W := HALL_W / 2.0
const WIN_Z := -5.04                 # window wall face
const DOOR_Z := WIN_Z + HALL_D       # airlock wall face (6.48)
const MID_Z := (WIN_Z + DOOR_Z) / 2.0
const RIBS_Z := [-2.16, 0.72, 3.6]
const RIB_T := 0.3
const RIB_D := 0.2                   # ribs stand this far out of walls and vault
## Openings (x ranges, hangar space)
const WINDOWS := [Vector2(-5.76, -2.88), Vector2(-1.44, 1.44)]
const PORTHOLE := Vector2(2.88, 4.32)
const WIN_CY := 1.7                  # window and porthole centre height
const FRAME := Vector2(2.72, 1.84)   # outer size of the big windows' frame
const BASE_H := 0.12
const DOOR_SPAN := Vector2(-2.16, 2.16)
const DOOR_OPEN := Vector2(3.36, 2.76)   # clear width, height
const ALCOVES := [Vector2(-6.48, -3.6), Vector2(3.6, 6.48)]
const ALCOVE_D := 1.44
const ALCOVE_H := 2.86
const KIOSK_Z := -0.72               # bare frame on the left wall for the trade kiosk
const VENTS := [Vector2i(2, 1), Vector2i(7, 1), Vector2i(1, 4), Vector2i(8, 6)]
## Gantry crane
const RAIL_X := 3.6
const BRIDGE_Z := 4.6
const TROLLEY_X := -2.6

## Collision faces stand this far in from the visible faces (ribs, frames,
## the door console never touch the body).
const SIDE_CLEAR := RIB_D + 0.02
const WIN_CLEAR := 0.15
const DOOR_CLEAR := 0.30
const ALCOVE_CLEAR := 0.08

var space: SpaceView
var airlock: Airlock
var _built := false


func build() -> void:
	if _built:
		return
	_built = true
	_build_floor()
	_build_walls()
	_build_vault()
	_build_metal()
	_build_seals()
	_build_outside()


## A module mesh as a child of `parent` at `pos`, turned `yaw` degrees about Y.
func module(parent: Node3D, path: String, mesh_name: String, pos: Vector3, yaw := 0.0, node_name := "") -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(path, mesh_name, node_name)
	mi.position = pos
	mi.rotation_degrees.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi, true)
	return mi


func _group(n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	add_child(g)
	return g


func _build_floor() -> void:
	var g := _group("Floor")
	for i in 10:
		for j in 8:
			var m := "FloorVent" if Vector2i(i, j) in VENTS else "FloorTile"
			module(g, FLOOR, m, Vector3(-HALF_W + GRID + 2 * GRID * i, 0, WIN_Z + GRID + 2 * GRID * j), 0.0, m)
	for a in ALCOVES:
		for k in 2:
			module(g, FLOOR, "FloorTile", Vector3(a.x + GRID + 2 * GRID * k, 0, DOOR_Z + GRID))
	module(self, LINES, "FloorLines", Vector3.ZERO)


## Takes the floor tile round `at` out: the drone's lift comes up there.
func lift_tile(at: Vector3) -> void:
	for t in get_node("Floor").get_children():
		if (t as Node3D).position.distance_to(at) < 0.1:
			t.get_parent().remove_child(t)
			t.queue_free()


## Wall columns from x0 to x1 (wall space) under `wall`, panels alternating plain / inset.
func _columns(wall: Node3D, x0: float, x1: float, y := 0.0, mesh_name := "") -> void:
	var n := int(round((x1 - x0) / GRID))
	for c in n:
		var x := x0 + GRID * (c + 0.5)
		var m := mesh_name
		if m == "":
			m = "WallPanelInset" if int(round((x + HALF_W) / GRID)) % 3 == 1 else "WallPanel"
		module(wall, WALLS, m, Vector3(x, y, 0), 0.0, m)


## Cuts the upper columns of an end wall along the slope of the vault. Inside
## nobody sees the rest, but from the drone it would stand out of the ship.
func _trim_gable(wall: Node3D) -> void:
	for c: MeshInstance3D in wall.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("WallUpper")):
		if absf(c.position.x) > HALF_W - SLOPE_IN:
			var out := Vector3(signf(c.position.x) * (HALL_H - WALL_H), SLOPE_IN, 0).normalized()
			var edge := Vector3(signf(c.position.x) * HALF_W, WALL_H, 0) + out * 0.05
			c.mesh = GlbModels.cut(c.mesh, Plane(out, edge - c.position))


func _wall(n: String, pos: Vector3, yaw: float) -> Node3D:
	var w := _group(n)
	w.position = pos
	w.rotation_degrees.y = yaw
	return w


func _build_walls() -> void:
	# window wall: faces +Z, wall x = hangar x
	var win := _wall("WindowWall", Vector3(0, 0, WIN_Z), 0.0)
	var edges := [-HALF_W]
	for w in WINDOWS:
		_columns(win, edges[-1], w.x)
		var c: float = (w.x + w.y) / 2.0
		shut_frame(module(win, OPENINGS, "PanoramaWindow", Vector3(c, 0, 0), 0.0, "PanoramaWindow"))
		module(win, GLASS, "PanoramaGlass", Vector3(c, 0, 0), 0.0, "PanoramaGlass")
		edges.append(w.y)
	_columns(win, edges[-1], PORTHOLE.x)
	var pc := (PORTHOLE.x + PORTHOLE.y) / 2.0
	module(win, OPENINGS, "PortholeWall", Vector3(pc, 0, 0), 0.0, "Porthole")
	module(win, GLASS, "PortholeGlass", Vector3(pc, 0, 0), 0.0, "PortholeGlass")
	_columns(win, PORTHOLE.y, HALF_W)
	_columns(win, -HALF_W, HALF_W, WALL_H, "WallUpper")
	_trim_gable(win)
	# airlock wall: faces -Z, wall x = -hangar x
	var air := _wall("AirlockWall", Vector3(0, 0, DOOR_Z), 180.0)
	var cuts := [Vector2(-HALF_W, -HALF_W)]
	for r in [ALCOVES[0], DOOR_SPAN, ALCOVES[1]]:
		cuts.append(r)
	cuts.append(Vector2(HALF_W, HALF_W))
	for k in range(cuts.size() - 1):
		var a: Vector2 = cuts[k]
		var b: Vector2 = cuts[k + 1]
		if b.x - a.y > 0.01:
			_columns(air, -b.x, -a.y)
	airlock = Airlock.new()
	air.add_child(airlock)
	airlock.build(self)
	for k in ALCOVES.size():
		var a: Vector2 = ALCOVES[k]
		var c := (a.x + a.y) / 2.0
		module(air, OPENINGS, "AlcoveFrame", Vector3(-c, 0, 0), 0.0, "Alcove%s" % ("L" if k == 0 else "R"))
		_alcove(k, a)
	_columns(air, -HALF_W, HALF_W, WALL_H, "WallUpper")
	_trim_gable(air)
	# long walls: wall x runs along -Z (left) / +Z (right)
	for sx in [-1.0, 1.0]:
		var side := _wall("SideWall%s" % ("L" if sx < 0 else "R"), Vector3(sx * HALF_W, 0, MID_Z), -90.0 * sx)
		_columns(side, -HALL_D / 2.0, HALL_D / 2.0)
	# left wall x runs along -Z: wall x = MID_Z - hangar z
	module(get_node("SideWallL"), OPENINGS, "KioskFrame", Vector3(MID_Z - KIOSK_Z, 0, 0), 0.0, "KioskFrame")
	# corner posts
	for sx in [-1.0, 1.0]:
		for z in [WIN_Z + 0.1, DOOR_Z - 0.1]:
			module(self, WALLS, "CornerPost", Vector3(sx * (HALF_W - 0.1), 0, z), 0.0,
				"CornerPost%s%s" % ["Win" if z < 0.0 else "Door", "L" if sx < 0 else "R"])


## Where a room's door stands in each bay of the side walls (bay -> z).
const BAYS := {"LA": -3.6, "LD": 5.04, "RA": -3.6, "RD": 5.04}


## Opens the side wall for a new room: two wall columns give way to `door`.
## Returns the place of the door in hangar space (its +Z looks into the hall).
func open_dock(bay: String, door: RoomDoor) -> Transform3D:
	var side := get_node("SideWall" + bay[0]) as Node3D
	var x: float = (MID_Z - BAYS[bay]) * (1.0 if bay[0] == "L" else -1.0)
	for c: Node3D in side.get_children():
		if String(c.name).begins_with("WallPanel") and absf(c.position.x - x) < GRID:
			c.visible = false
	(get_node("Foot" + bay) as Node3D).visible = false
	side.add_child(door)
	door.position = Vector3(x, 0, 0)
	return side.transform * door.transform


## The recess beside the airlock door: wall columns on its back and sides; the
## right one has a closed maintenance hatch.
func _alcove(k: int, a: Vector2) -> void:
	var g := _group("AlcoveWalls%s" % ("L" if k == 0 else "R"))
	var back := DOOR_Z + ALCOVE_D
	for c in 4:
		var x := a.x + GRID * (c + 0.5)
		module(g, WALLS, "WallPanel", Vector3(x, 0, back), 180.0)
	for c in 2:
		var z := DOOR_Z + GRID * (c + 0.5)
		module(g, WALLS, "WallPanel", Vector3(a.x, 0, z), 90.0)
		module(g, WALLS, "WallPanel", Vector3(a.y, 0, z), -90.0)
	if k == 1:
		module(g, OPENINGS, "MaintenanceHatch", Vector3((a.x + a.y) / 2.0, 0, back), 180.0, "MaintenanceHatch")


func _build_vault() -> void:
	var g := _group("Ceiling")
	for i in 7:
		for j in 8:
			var x := -4.32 + 2 * GRID * i
			var m := "CeilingLight" if absf(absf(x) - 2.88) < 0.01 else "CeilingPanel"
			module(g, CEILING, m, Vector3(x, HALL_H, WIN_Z + GRID + 2 * GRID * j), 0.0, m)
	for j in 8:
		var z := WIN_Z + GRID + 2 * GRID * j
		module(g, CEILING, "CeilingSlope", Vector3(0, 0, z), 0.0, "SlopeL")
		module(g, CEILING, "CeilingSlope", Vector3(0, 0, z), 180.0, "SlopeR")
	var r := _group("Ribs")
	for z in RIBS_Z:
		module(r, RIBS, "RibSide", Vector3(0, 0, z), 0.0, "RibSideL")
		module(r, RIBS, "RibSide", Vector3(0, 0, z), 180.0, "RibSideR")
		module(r, RIBS, "RibBeam", Vector3(0, 0, z), 0.0, "RibBeam")


func _build_metal() -> void:
	var p := _group("Pipes")
	var bays := [WIN_Z]
	bays.append_array(RIBS_Z)
	bays.append(DOOR_Z)
	for sx in [-1.0, 1.0]:
		for k in range(bays.size() - 1):
			var c: float = (bays[k] + bays[k + 1]) / 2.0
			module(p, METAL, "PipeRun", Vector3(sx * HALF_W, 0, c), -90.0 * sx)
	var g := _group("Gantry")
	for sx in [-1.0, 1.0]:
		for k in 4:
			module(g, METAL, "GantryRail", Vector3(sx * RAIL_X, 0, WIN_Z + 4 * GRID * (k + 0.5)))
		for z in [WIN_Z + 0.14, DOOR_Z - 0.14]:
			module(g, METAL, "GantryHanger", Vector3(sx * RAIL_X, 0, z))
		for z in RIBS_Z:
			module(g, METAL, "GantryHanger", Vector3(sx * RAIL_X, 0, z))
	module(g, METAL, "GantryBridge", Vector3(0, 0, BRIDGE_Z), 0.0, "GantryBridge")
	module(g, METAL, "GantryTrolley", Vector3(TROLLEY_X, 0, BRIDGE_Z), 0.0, "GantryTrolley")


## The panels do not quite touch where two surfaces meet: dark sheet stands
## behind those edges, or the stars would show through (tools/gaps.gd looks).
func _build_seals() -> void:
	var g := _group("Seals")
	for z in [WIN_Z, DOOR_Z]:
		seal(g, Vector3(0, HALL_H, z), Vector3(0, 0, -signf(z)), Vector3.DOWN, HALL_W - 2.0 * SLOPE_IN + 0.3)
	for sx in [-1.0, 1.0]:
		seal(g, Vector3(sx * HALF_W, WALL_H, MID_Z), Vector3(-sx, 0, 0), Vector3.DOWN, HALL_D + 0.3, 0.6)     # narrow: the ship's skin is close there
	for a: Vector2 in ALCOVES:
		seal(g, Vector3(a.x, ALCOVE_H / 2.0, DOOR_Z + ALCOVE_D), Vector3(0, 0, -1), Vector3.RIGHT, ALCOVE_H + 0.9)
		seal(g, Vector3(a.y, ALCOVE_H / 2.0, DOOR_Z + ALCOVE_D), Vector3(0, 0, -1), Vector3.LEFT, ALCOVE_H + 0.9)
	module(g, SEALS, "Sill", Vector3(0, 0, DOOR_Z), 180.0, "Sill")
	for sx in [-1.0, 1.0]:                        # where the flat ceiling turns into the slopes
		var corner := Vector3(sx * (HALF_W - SLOPE_IN), HALL_H, MID_Z)
		seal(g, corner, Vector3(-sx, 0, 0), Vector3.DOWN, HALL_D + 0.6)
		strip(g, corner, Vector3.DOWN, Vector3.BACK, HALL_D + 0.6)
	# under and over the baseboards, except where a door may open
	_shut_foot(g, Vector3(0, 0, WIN_Z), Vector3.BACK, HALL_W)
	for k: Vector2 in [Vector2(-HALF_W, ALCOVES[0].x), Vector2(ALCOVES[0].y, DOOR_SPAN.x), Vector2(DOOR_SPAN.y, ALCOVES[1].x), Vector2(ALCOVES[1].y, HALF_W)]:
		_shut_foot(g, Vector3((k.x + k.y) / 2.0, 0, DOOR_Z), Vector3.FORWARD, k.y - k.x)
	for k: Vector2 in [Vector2(WIN_Z, BAYS["LA"] - GRID), Vector2(BAYS["LA"] + GRID, BAYS["LD"] - GRID), Vector2(BAYS["LD"] + GRID, DOOR_Z)]:
		for sx in [-1.0, 1.0]:
			_shut_foot(g, Vector3(sx * HALF_W, 0, (k.x + k.y) / 2.0), Vector3(-sx, 0, 0), k.y - k.x + 0.12)     # a little way under the door's frame
	for bay: String in BAYS:                      # these go when a door opens there
		var foot := _group("Foot" + bay)
		var sx := -1.0 if bay[0] == "L" else 1.0
		_shut_foot(foot, Vector3(sx * HALF_W, 0, BAYS[bay]), Vector3(-sx, 0, 0), 2.0 * GRID)
	for a: Vector2 in ALCOVES:
		_shut_foot(g, Vector3((a.x + a.y) / 2.0, 0, DOOR_Z + ALCOVE_D), Vector3.FORWARD, a.y - a.x)
		_shut_foot(g, Vector3(a.x, 0, DOOR_Z + ALCOVE_D / 2.0), Vector3.RIGHT, ALCOVE_D)
		_shut_foot(g, Vector3(a.y, 0, DOOR_Z + ALCOVE_D / 2.0), Vector3.LEFT, ALCOVE_D)


## Closes the edge through `at` between two surfaces that face `a` and `b`.
func seal(parent: Node3D, at: Vector3, a: Vector3, b: Vector3, length: float, wide := 1.0) -> void:
	var mi := module(parent, SEALS, "Seal", at)
	mi.basis = Basis(b.cross(a).normalized() * -1.0, -b, a) * Basis.from_scale(Vector3(length / SEAL_LEN, wide, wide))


## The foot of a wall that faces `front`: its joint with the floor and with the baseboard.
func _shut_foot(parent: Node3D, at: Vector3, front: Vector3, length: float) -> void:
	seal(parent, at, front, Vector3.UP, length, 0.45)
	strip(parent, at + Vector3(0, BASE_H, 0), front, Vector3.UP.cross(front), length, 0.12)


## Strips round the frame of a big window (`win`, its wall piece).
func shut_frame(win: Node3D) -> void:
	for s in [-1.0, 1.0]:
		strip(win, Vector3(s * FRAME.x / 2.0, WIN_CY, 0), Vector3.BACK, Vector3.UP, FRAME.y + 0.06, 0.09)
		strip(win, Vector3(0, WIN_CY + s * FRAME.y / 2.0, 0), Vector3.BACK, Vector3.RIGHT, FRAME.x, 0.09)


## Closes a slit in a flat wall that faces `front`: a sheet behind it, `along` the slit.
func strip(parent: Node3D, at: Vector3, front: Vector3, along: Vector3, length: float, wide := 0.2) -> void:
	var mi := module(parent, SEALS, "Sill", at, 0.0, "Strip")
	mi.basis = Basis(along, front, along.cross(front)) * Basis.from_scale(Vector3(length / DOOR_SPAN.y / 2.0, 1.0, wide / 0.5))
	mi.position += along.cross(front) * wide * 0.2            # the sheet lies off its own middle


func _build_outside() -> void:
	space = SpaceView.new()
	space.name = "Space"
	add_child(space)
	space.build()


## Floor area the player can stand on, as boxes in hangar space (hall + alcoves).
static func walk_area() -> Array[AABB]:
	var out: Array[AABB] = []
	out.append(AABB(Vector3(-HALF_W, 0, WIN_Z), Vector3(HALL_W, HALL_H, HALL_D)))
	for a in ALCOVES:
		out.append(AABB(Vector3(a.x, 0, DOOR_Z), Vector3(a.y - a.x, ALCOVE_H, ALCOVE_D)))
	return out
