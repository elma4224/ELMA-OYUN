class_name ShipHull
extends Node3D
## Eklips from outside (tools/blender/build_hull.py): the hull of the hall, a
## shell round every room that was built, the flap of the drone's hatch. It is
## only there while the drone flies; from inside nobody sees it.

const DIR := "res://assets/models/ship/%s.glb"
const FACE := -5.43                             # the front plates' outside
const HATCH := Vector2(-3.6, -1.46)             # middle of the drone's hatch, and its size
const HATCH_SIZE := Vector2(1.72, 1.20)
const OPEN := -97.0                             # degrees the flap falls outward
const FACE_LAYER := 1 << 12                      # the hull alone, for its own flood lamp: the sun stands behind the ship
const HALL := AABB(Vector3(-7.75, -3.95, -5.62), Vector3(15.5, 9.42, 13.98))
const SHELL := AABB(Vector3(-3.95, -0.97, -3.12), Vector3(7.9, 4.78, 5.98))      # room space
const DOME := AABB(Vector3(-2.1, 3.7, -2.1), Vector3(4.2, 0.85, 4.2))

var flap: Node3D
var glow: OmniLight3D
var _boxes: Array[AABB] = []


## `rooms`: what is docked to the hall (null: nothing).
func build(rooms: StationRooms) -> void:
	name = "ShipHull"
	for m in [["hull_front", "HullFront"], ["hull_body", "HullBody"]]:
		_piece(self, m[0], m[1])
	flap = _piece(self, "hull_front", "HullFlap")
	flap.position = Vector3(HATCH.x, HATCH.y - HATCH_SIZE.y / 2.0, FACE - 0.03)
	glow = OmniLight3D.new()
	glow.name = "HatchGlow"
	glow.position = Vector3(HATCH.x, HATCH.y + 0.2, FACE + 0.75)
	glow.light_color = Color("ffcf94")
	glow.light_energy = 1.4
	glow.omni_range = 3.4
	glow.light_cull_mask = BeltField.LAYER
	add_child(glow)
	var flood := DirectionalLight3D.new()
	flood.name = "Flood"
	flood.light_color = Color("ffe6c4")
	flood.light_energy = 0.62
	flood.light_specular = 0.3
	flood.light_cull_mask = FACE_LAYER
	flood.shadow_enabled = false
	add_child(flood)
	flood.basis = Basis.looking_at(Vector3(-0.35, -0.55, 1.0))
	_boxes = [HALL]
	if rooms == null:
		return
	for cell: Vector2i in rooms.rooms:
		_add_room((rooms.rooms[cell] as StationRoom).id, cell)
	for w: Dictionary in rooms.ways:
		var hall: bool = StationRooms.HALL in [w["a"], w["b"]]
		var sleeve := _piece(self, "hull_rooms", "DockSleeve")
		sleeve.transform = (w["node"] as Node3D).transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.65 if hall else -0.36))


func _piece(parent: Node3D, kit: String, mesh: String) -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(DIR % kit, mesh, mesh)
	mi.layers = BeltField.LAYER | FACE_LAYER
	parent.add_child(mi, true)
	return mi


## The shell of one room and its roof.
func _add_room(id: String, cell: Vector2i) -> void:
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
	_boxes.append(g.transform * SHELL)
	if dome:
		_boxes.append(g.transform * DOME)


## Everything solid the drone may bump into.
func boxes() -> Array[AABB]:
	return _boxes


func open_flap(k: float) -> void:
	flap.rotation_degrees.x = OPEN * clampf(k, 0.0, 1.0)
	glow.light_energy = 0.25 + 1.15 * clampf(k * 2.0, 0.0, 1.0)
