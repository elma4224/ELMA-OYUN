class_name ShipHull
extends Node3D
## Eklips from outside (tools/blender/build_hull.py): the hull of the hall, a
## shell round every room that was built, the flaps of the drone's two hatches;
## and what it all stands on (tools/blender/build_outpost.py): four legs, stilts
## under the rooms, the stairs to the airlock. It is only there while the drone
## flies and in the opening film; from inside nobody sees it.

const DIR := "res://assets/models/ship/%s.glb"
const FACE := -5.43                             # the front plates' outside
const HATCH := Vector2(-3.6, -1.46)             # middle of the hatch the drone leaves by
const GATE := Vector2(-0.84, -1.46)             # and of the one beside it, where it comes back in
const HATCH_SIZE := Vector2(1.72, 1.20)
const OPEN := -97.0                             # degrees the flap falls outward
const FACE_LAYER := 1 << 12                      # the hull alone, for its own flood lamp: the sun stands behind the ship
const HALL := AABB(Vector3(-7.75, -3.95, -5.62), Vector3(15.5, 9.42, 13.98))
const SHELL := AABB(Vector3(-3.95, -0.97, -3.12), Vector3(7.9, 4.78, 5.98))      # room space
const ENGINES := [Vector3(-4.70, 1.05, 9.98), Vector3(4.70, 1.05, 9.98)]          # the middle of each bell's mouth
const BELL := 1.33                              # and its radius inside
const DOME := AABB(Vector3(-2.1, 3.7, -2.1), Vector3(4.2, 0.85, 4.2))
const LEGS := [Vector2(7.95, -2.2), Vector2(7.95, 3.9), Vector2(-7.95, -2.2), Vector2(-7.95, 3.9)]      # x, z of the feet
const POSTS := Vector2(3.05, 1.95)              # of the stilts, from the middle of the room

var flap: Node3D
var gate: Node3D
var glow: OmniLight3D
var gate_glow: OmniLight3D
var legs: Node3D                                # what holds it up, and the stair: the film flies it without them
var tape: Node3D                                # the boards before the engines, hung there after the crash
var panes: Node3D                               # dark glass, for when the hall is not behind the windows
var _boxes: Array[AABB] = []
var _solid: Array[AABB] = []                    # the hull and what holds it up
var _feet: Array[AABB] = []
var _outpost: ShaderMaterial
var _shells := {}                               # cell: the room docked there as seen from outside
var _sleeves := 0


## `rooms`: what is docked to the hall (null: nothing).
func build(rooms: StationRooms) -> void:
	name = "ShipHull"
	legs = Node3D.new()
	legs.name = "Legs"
	add_child(legs)
	_piece(self, "hull_front", "HullFront")
	_piece(self, "hull_body", "HullBody")
	tape = _piece(self, "hull_body", "HullTape")
	panes = _piece(self, "hull_body", "HullPanes")
	panes.visible = false
	flap = _piece(self, "hull_front", "HullFlap")
	flap.position = Vector3(HATCH.x, HATCH.y - HATCH_SIZE.y / 2.0, FACE - 0.03)
	gate = _piece(self, "hull_front", "HullGate")
	gate.position = Vector3(GATE.x, GATE.y - HATCH_SIZE.y / 2.0, FACE - 0.03)
	glow = _hatch_glow(HATCH)
	gate_glow = _hatch_glow(GATE)
	open_flap(0.0)
	open_gate(0.0)
	var flood := DirectionalLight3D.new()
	flood.name = "Flood"
	flood.light_color = Color("ffe6c4")
	flood.light_energy = 0.62
	flood.light_specular = 0.3
	flood.light_cull_mask = FACE_LAYER
	flood.shadow_enabled = false
	add_child(flood)
	flood.basis = Basis.looking_at(Vector3(-0.35, -0.55, 1.0))
	_outpost = MoonGround.outpost_skin(true)
	for l: Vector2 in LEGS:
		var foot := _prop("Leg", Vector3(l.x, MoonGround.height(l.x, l.y), l.y), 0.0 if l.x > 0.0 else PI)
		_feet.append(AABB(foot.position + Vector3(-1.8 if l.x > 0.0 else -0.4, 0.0, -0.45), Vector3(2.2, 2.8, 0.9)))
	_prop("Stair", Vector3.ZERO)
	_feet.append(AABB(Vector3(-1.45, MoonGround.FLOOR, 8.8), Vector3(2.9, 6.6, 1.6)))
	for i in 4:
		_feet.append(AABB(Vector3(1.45 + 1.8 * i, -1.75 - 1.4 * i, 8.85), Vector3(1.8, 2.7, 1.55)))
	show_rooms(rooms)


## Adds the rooms built since the last look from outside.
func show_rooms(rooms: StationRooms) -> void:
	if rooms != null:
		for cell: Vector2i in rooms.rooms:
			if not _shells.has(cell):
				_shells[cell] = _add_room((rooms.rooms[cell] as StationRoom).id, cell)
		while _sleeves < rooms.ways.size():
			var w: Dictionary = rooms.ways[_sleeves]
			var hall: bool = StationRooms.HALL in [w["a"], w["b"]]
			var sleeve := _piece(self, "hull_rooms", "DockSleeve")
			sleeve.transform = (w["node"] as Node3D).transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.65 if hall else -0.36))
			_sleeves += 1
	_boxes = boxes_of(rooms)
	_solid = _boxes + _feet


func _hatch_glow(at: Vector2) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "HatchGlow"
	l.position = Vector3(at.x, at.y + 0.2, FACE + 0.75)
	l.light_color = Color("ffcf94")
	l.omni_range = 3.4
	l.light_cull_mask = BeltField.LAYER
	add_child(l, true)
	return l


## A piece of outpost.glb.
func _prop(piece: String, at: Vector3, yaw := 0.0) -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(MoonGround.OUTPOST, piece, piece)
	mi.material_override = _outpost
	mi.layers = BeltField.LAYER
	mi.position = at
	mi.rotation.y = yaw
	legs.add_child(mi, true)
	return mi


func _piece(parent: Node3D, kit: String, mesh: String) -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(DIR % kit, mesh, mesh)
	mi.layers = BeltField.LAYER | FACE_LAYER
	parent.add_child(mi, true)
	return mi


## The shell of one room and its roof.
func _add_room(id: String, cell: Vector2i) -> Node3D:
	var data := RoomSets.info(id)
	var g := Node3D.new()
	g.name = "Shell_" + id
	add_child(g)
	g.position = RoomSets.centre(cell)
	g.rotation_degrees.y = RoomSets.yaw(cell)
	var windows: Array = data["windows"]
	_piece(g, "hull_rooms", "RoomPort" if windows[0][0] == "port" else ("RoomTwin" if windows.size() > 1 else "RoomPano"))
	var dome: bool = data.get("dome", false)
	_piece(g, "hull_rooms", "RoomRoofDome" if dome else "RoomRoof")
	var yaw := g.rotation.y
	_prop("Stilts", g.position, yaw)
	for x: float in [-POSTS.x, POSTS.x]:
		for z: float in [-POSTS.y, POSTS.y]:
			var at := g.position + Vector3(x, 0, z)
			_prop("Pad", Vector3(at.x, MoonGround.height(at.x, at.z), at.z))
	_feet.append(AABB(g.position + Vector3(-POSTS.x - 0.2, MoonGround.FLOOR - 0.6, -POSTS.y - 0.2), Vector3(POSTS.x * 2.0 + 0.4, 5.3, POSTS.y * 2.0 + 0.4)))
	return g


## The hall and what is docked to it, as boxes.
static func boxes_of(rooms: StationRooms) -> Array[AABB]:
	var out: Array[AABB] = [HALL]
	if rooms != null:
		for cell: Vector2i in rooms.rooms:
			var place := Transform3D(Basis(Vector3.UP, deg_to_rad(RoomSets.yaw(cell))), RoomSets.centre(cell))
			out.append(place * SHELL)
			if RoomSets.info((rooms.rooms[cell] as StationRoom).id).get("dome", false):
				out.append(place * DOME)
	return out


## Everything solid the drone may bump into.
func boxes() -> Array[AABB]:
	return _solid


func open_flap(k: float) -> void:
	flap.rotation_degrees.x = OPEN * clampf(k, 0.0, 1.0)
	glow.light_energy = 0.25 + 1.15 * clampf(k * 2.0, 0.0, 1.0)


func open_gate(k: float) -> void:
	gate.rotation_degrees.x = OPEN * clampf(k, 0.0, 1.0)
	gate_glow.light_energy = 0.25 + 1.15 * clampf(k * 2.0, 0.0, 1.0)
