class_name DroneStand
extends Node3D
## Where a drone lives inside the ship (tools/blender/build_stand.py): the
## round lift in the floor, the cradle that turns and holds the drone by its
## cage, the computer on its arm with the tools and the hand book, the box a
## new drone comes in. It puts everything in place and moves it; a drone that
## flies on its own goes down with the lift and comes up again. Flying is
## DroneStation, repairs are DroneWork.

const KIT := "res://assets/models/drone/drone_stand.glb"
const HALL := Vector3(-3.6, 0, -1.44)           # middle of a floor tile, by the drone's desk
const HOVER := 1.07                             # height of the drone on its cradle
const DOWN := 1.62                              # how far the lift goes
const TURN_RATE := 3.4                          # how fast the cradle follows (1/s)
const RADIUS := 0.62
const LIFT_TIME := 3.0                          # seconds, for a drone that flies on its own
## How the pieces of a new drone lie in its box and on it: mesh, place, turn.
const PACKED := {
	"jet_bl": [["DroneJet", Vector3(-0.36, 0.31, -0.16), Vector3(90, 0, 0)]], "jet_br": [["DroneJet", Vector3(-0.36, 0.31, 0.12), Vector3(90, 20, 0)]],
	"jet_fl": [["DroneJet", Vector3(-0.13, 0.31, 0.14), Vector3(90, -30, 0)]], "jet_fr": [["DroneJet", Vector3(-0.12, 0.31, -0.17), Vector3(90, 50, 0)]],
	"arm_l": [["ArmL", Vector3(0.10, 0.365, 0.22), Vector3(0, 8, 84)], ["JawL", Vector3(0.16, 0.365, -0.04), Vector3(0, 40, 88)]],
	"arm_r": [["ArmR", Vector3(0.21, 0.365, 0.25), Vector3(0, -6, -84)], ["JawR", Vector3(0.30, 0.365, 0.02), Vector3(0, -28, -88)]],
	"eye": [["DroneEye", Vector3(0.10, 0.27, -0.20), Vector3(0, 200, 0)], ["EyeLens", Vector3(0.10, 0.27, -0.20), Vector3(0, 200, 0)]],
	"cell": [["DroneCell", Vector3(0.36, 0.30, -0.12), Vector3(-90, 0, 90)]],
	"cage": [["DroneCage", Vector3(0.02, 0.62, 0.0), Vector3(0, 90, 0)]],
}
## The arm with the computer: foot on the tile's corner, turned to whoever works here.
const POST := Vector3(0.605, 0, -0.605)
const FACE := 45.0
const SCREEN := Vector3(0, 1.250, 0.070)
const SCREEN_TILT := -12.0
const GLASS := Rect2(-0.136, -0.066, 0.272, 0.172)  # of the screen, in front of it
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
var book: MeshInstance3D                        # out of its pocket while somebody reads it
var link_hung: MeshInstance3D
var link_taut: MeshInstance3D
var bodies: Array[StaticBody3D] = []
var want_turn := 0.0                            # degrees the cradle turns to
var fixed := false                              # something else moves the drone just now
var away := 0.0                                 # 0 on its stand .. 1 below and out, for a drone that flies on its own
var crate: Node3D                               # with the pieces of a new drone; null when it is built
var crate_at := Transform3D(Basis(Vector3.UP, deg_to_rad(24.0)), Vector3(-0.30, 0, 1.02))
var _packed := {}                               # piece -> its meshes in the box
var _voice: AudioStreamPlayer3D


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
	book = _mesh(self, "DroneBook")
	link_hung = _mesh(self, "LinkHung")
	link_taut = _mesh(self, "LinkTaut")
	link_taut.visible = false
	screen = DroneScreen.new()
	screen.setup(state, index)
	add_child(screen)
	var glass := _mesh(self, "StandScreen")
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.material_override = screen.material()
	glass.mesh = GlbModels.with_picture(glass.mesh, (arm.transform * _tilted()).affine_inverse(), GLASS)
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


## The middle of the computer, x along it, z out of its glass (world).
func screen_frame() -> Transform3D:
	return global_transform * arm.transform * _tilted()


static func _tilted() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(SCREEN_TILT)), SCREEN)


## The lift is not a place to walk on, the arm is in the way as well.
func _build_bodies() -> void:
	var round := CylinderShape3D.new()
	round.radius = RADIUS
	round.height = 1.35
	bodies.append(_body(self, "Lift", round, Vector3(0, 0.675, 0)))
	var post := BoxShape3D.new()
	post.size = Vector3(0.24, 1.45, 0.24)
	bodies.append(_body(self, "Arm", post, POST + Vector3(-0.02, 0.725, 0.02)))


func _body(parent: Node3D, n: String, shape: Shape3D, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "%s%sBody" % [name, n]
	body.collision_layer = WorkshopPlayer.LAYER_PROPS
	body.collision_mask = 0
	body.set_meta("interact_id", hook())
	var cs := CollisionShape3D.new()
	cs.name = "Box0"
	cs.shape = shape
	cs.position = at
	body.add_child(cs)
	parent.add_child(body)
	return body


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
	var d := state.drones[index]
	_show_crate(d["missing"])
	if model == null or fixed:
		return
	if model.parts != d["parts"]:
		model.fit(d["parts"])
	if model.fault != d["fault"]:
		model.show_fault(d["fault"])
	model.show_missing(d["missing"])


## The box a new drone comes in, with what is not on the drone yet.
func _show_crate(missing: Array) -> void:
	if missing.is_empty():
		if crate != null:
			crate.queue_free()
			crate = null
			_packed.clear()
		return
	if crate == null:
		crate = Node3D.new()
		crate.name = "Crate"
		crate.transform = crate_at
		add_child(crate)
		_mesh(crate, "KitCrate")
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.13, 0.60, 0.68)
		_body(crate, "Crate", shape, Vector3(0, 0.30, 0))
		for id: String in PACKED:
			_packed[id] = []
			for p: Array in PACKED[id]:
				var mi := GlbModels.mesh_instance(DroneModel.BODY if p[0] == "DroneCell" else DroneModel.KIT, p[0], "Packed" + String(p[0]))
				crate.add_child(mi, true)
				mi.position = p[1]
				mi.rotation_degrees = p[2]
				_packed[id].append(mi)
	for id: String in _packed:
		for mi: MeshInstance3D in _packed[id]:
			mi.visible = id in missing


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
	_ride(delta)


func _hear(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _voice == null:
		_voice = AudioStreamPlayer3D.new()
		_voice.bus = &"Efekt" if AudioServer.get_bus_index("Efekt") >= 0 else &"Master"
		_voice.unit_size = 2.0
		_voice.volume_db = -8.0
		add_child(_voice)
	_voice.stream = load(UiSounds.path_of(n))
	_voice.play()


## Down and out, up and home: a drone on its own needs nobody. The player's own
## flight moves the lift itself (DroneStation).
func _ride(delta: float) -> void:
	if index == 0 and room.flight != null and room.flight.is_open():
		return
	var want := 1.0 if model != null and not fixed and state.drone_away(index) else 0.0
	if away == want:
		return
	if away == 1.0 - want:                                      # it sets off, with a stone if it comes home
		_hear("lift")
		if want == 1.0:
			model.clear_cargo()
		elif model != null and state.drones[index].has("brings"):
			model.add_cargo(HangarProps.whole_geode(state.drones[index]["brings"]["shell"], DroneModel.STONE, 70 + index))
	away = move_toward(away, want, delta / (LIFT_TIME * (0.5 if fixed else 1.0)))
	lower(smoothstep(0.0, 1.0, away))
	if model != null:
		model.visible = away < 0.995
