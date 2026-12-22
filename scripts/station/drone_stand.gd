class_name DroneStand
extends Node3D
## Where a drone lives inside the ship (tools/blender/build_stand.py): the
## round lift in the floor, the cradle that turns and holds the drone by its
## cage, the computer on its arm with the tools and the hand book. It puts
## everything in place and moves it; flying is DroneStation, repairs are
## DroneWork.

const KIT := "res://assets/models/drone/drone_stand.glb"
const HALL := Vector3(-3.6, 0, -1.44)           # middle of a floor tile, by the drone's desk
const HOVER := 1.07                             # height of the drone on its cradle
const DOWN := 1.62                              # how far the lift goes
const TURN_RATE := 3.4                          # how fast the cradle follows (1/s)
const RADIUS := 0.62
## The arm with the computer: foot on the tile's corner, turned to whoever works here.
const POST := Vector3(0.605, 0, -0.605)
const FACE := 45.0
const SCREEN := Vector3(0, 1.250, 0.070)
const SCREEN_TILT := -12.0
const TRAY := Vector3(0, 0.832, 0.122)          # on the arm: the middle of the tool tray
## The tools on their tray: x along it, and how they lie.
const TOOLS := {"driver": [-0.112, true], "brush": [-0.058, true], "oil": [0.026, false], "cloth": [0.100, false]}
const TOOL_MESH := {"driver": "DroneDriver", "brush": "DroneBrush", "oil": "DroneOil", "cloth": "DroneCloth"}

var room: WorkshopRoom
var state: GameState
var index := 0                                  # which drone (GameState.drones)
var lift: Node3D
var cradle: Node3D
var model: DroneModel                           # null while it is away
var arm: Node3D
var screen: DroneScreen
var tools := {}                                 # id -> Node3D on the tray (stand space)
var link_hung: MeshInstance3D
var link_taut: MeshInstance3D
var bodies: Array[StaticBody3D] = []
var want_turn := 0.0                            # degrees the cradle turns to
var fixed := false                              # something else moves the drone just now


## `at`: the middle of the floor tile it stands in (parent space).
func setup(p_room: WorkshopRoom, p_state: GameState, p_index := 0, at := HALL) -> void:
	room = p_room
	state = p_state
	index = p_index
	name = "DroneStand%d" % index
	position = at
	_mesh(self, "StandRing").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	lift = Node3D.new()
	lift.name = "Lift"
	add_child(lift)
	_mesh(lift, "StandLift")
	cradle = Node3D.new()
	cradle.name = "Cradle"
	lift.add_child(cradle)
	_mesh(cradle, "StandCradle")
	arm = Node3D.new()
	arm.name = "Arm"
	arm.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(FACE)), POST)
	add_child(arm)
	_mesh(self, "StandArm")
	_mesh(self, "DroneBook")
	link_hung = _mesh(self, "LinkHung")
	link_taut = _mesh(self, "LinkTaut")
	link_taut.visible = false
	screen = DroneScreen.new()
	screen.setup(state, index)
	add_child(screen)
	var glass := _mesh(self, "StandScreen")
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.material_override = screen.material()
	for id: String in TOOLS:
		var t := Node3D.new()
		t.name = "Tool_" + id
		_mesh(t, TOOL_MESH[id])
		add_child(t)
		t.transform = tool_rest(id)
		tools[id] = t
	_build_bodies()
	refresh()
	state.drones_changed.connect(refresh)


static func _mesh(parent: Node3D, mesh: String, n := "") -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(KIT, mesh, n)
	parent.add_child(mi)
	return mi


## Where a tool lies on the tray (stand space).
func tool_rest(id: String) -> Transform3D:
	var d: Array = TOOLS[id]
	var lying := Basis(Vector3.RIGHT, PI / 2.0) if d[1] else Basis.IDENTITY
	return arm.transform * Transform3D(lying, TRAY + Vector3(d[0], 0, 0))


## The lift is not a place to walk on, the arm is in the way as well.
func _build_bodies() -> void:
	for b: Array in [["Lift", AABB(Vector3(-RADIUS * 0.92, 0, -RADIUS * 0.92), Vector3(RADIUS * 1.84, 1.35, RADIUS * 1.84))], ["Arm", AABB(POST + Vector3(-0.14, 0, -0.10), Vector3(0.24, 1.45, 0.24))]]:
		var body := StaticBody3D.new()
		body.name = "%s%sBody" % [name, b[0]]
		body.collision_layer = WorkshopPlayer.LAYER_PROPS
		body.collision_mask = 0
		body.set_meta("interact_id", hook())
		var cs := CollisionShape3D.new()
		cs.name = "Box0"
		var box: AABB = b[1]
		if b[0] == "Lift":
			var c := CylinderShape3D.new()
			c.radius = RADIUS
			c.height = box.size.y
			cs.shape = c
		else:
			var s := BoxShape3D.new()
			s.size = box.size
			cs.shape = s
		cs.position = box.get_center()
		body.add_child(cs)
		add_child(body)
		bodies.append(body)


## What E reports here.
func hook() -> String:
	return "drone_stand" if index == 0 else "drone_stand_%d" % index


## Shows the drone as it is now: its parts, what is broken, what is missing.
func refresh() -> void:
	if index >= state.drones.size():
		if model != null:
			model.queue_free()
			model = null
		return
	if model == null and not (index == 0 and state.drone_out):
		model = DroneModel.new()
		cradle.add_child(model)
		model.position.y = HOVER
		model.build()
	if model == null or fixed:
		return
	var d := state.drones[index]
	if model.parts != d["parts"]:
		model.fit(d["parts"])
	if model.fault != d["fault"]:
		model.show_fault(d["fault"])
	model.show_missing(d["missing"])


# --- leaving and coming home -------------------------------------------------------------------

## The drone goes: whoever flies it takes the node.
func release() -> DroneModel:
	var m := model
	model = null
	cradle.remove_child(m)
	return m


## It is back on its cradle.
func receive(m: DroneModel) -> void:
	model = m
	cradle.add_child(m)
	m.transform = Transform3D(Basis.IDENTITY, Vector3(0, HOVER, 0))
	m.hull.transform = Transform3D.IDENTITY
	m.look(0.0, 0.0)
	m.drive(Vector3.ZERO)


## 0: up in the room, 1: down at the hatch.
func lower(k: float) -> void:
	lift.position.y = -DOWN * clampf(k, 0.0, 1.0)


## Where one sees the lift go down (room space).
func watch_from() -> Vector3:
	return transform * Vector3(0.72, 1.62, 1.45)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	cradle.rotation.y = lerp_angle(cradle.rotation.y, deg_to_rad(want_turn), 1.0 - exp(-delta * TURN_RATE))
	if model != null and not fixed and index < state.drones.size():
		model.set_charge(state.drones[index]["cell"])
