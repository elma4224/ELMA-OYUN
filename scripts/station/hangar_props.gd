class_name HangarProps
extends Node3D
## Everything that fills the workshop hangar (assets/models/hangar_props,
## tools/blender/build_hangar_props.py): where each piece stands, what is solid
## and what E does there. Hangar space = room space.
##
## Two bays on each long wall (A by the windows, D by the airlock) are where
## the doors to new rooms open: a piece marked with such a bay moves to its
## `alt` place, or goes away with the move, when that door is built. Bay C,
## between them, takes what has to stay at hand.

const DIR := "res://assets/models/hangar_props/props_%s.glb"
const WALL := 0.012                      # wall pieces hang this far off the wall plane
const LEFT := -Hangar.HALF_W + WALL
const RIGHT := Hangar.HALF_W - WALL
const FRONT := Hangar.WIN_Z + WALL       # window wall
const BACK := Hangar.DOOR_Z - WALL       # airlock wall
const NOOK := Hangar.DOOR_Z + Hangar.ALCOVE_D - WALL   # back wall of the alcoves
const HOOK_Y := 2.6                      # lip of the crane hook (GantryTrolley)

const BARREL := AABB(Vector3(-0.21, 0, -0.21), Vector3(0.42, 0.7, 0.42))

## name -> kit, mesh (default: the name), at, yaw (degrees), and:
##   box     solid box in the piece's own space (default: its bounds);
##           false = nothing to bump into. The side walls are solid 0.22 m in
##           front of their panels, so a flat piece E should find needs a box
##           deeper than that.
##   hook    what E reports there
##   bay     the door bay it stands in, alt: [at, yaw] once a door opens there
const PLACES := {
	# the bench island
	"ToolRail": {"kit": "bench", "at": Vector3.ZERO, "box": false},
	"ToolChest": {"kit": "bench", "at": Vector3(-1.42, 0, -0.06)},
	"MachineStand": {"kit": "bench", "at": Vector3(1.42, 0, -0.08)},
	"Stool": {"kit": "bench", "at": Vector3(-0.98, 0, 1.02), "yaw": 25.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.6, 0.4))},
	"Radio": {"kit": "bench", "at": Vector3(-1.58, 0.809, 0.05), "yaw": 14.0, "box": false},
	"Notebook": {"kit": "bench", "at": Vector3(-0.6, Workbench.TOP_Y, 0.235), "yaw": 7.0, "box": false},
	"PowderRack": {"kit": "bench", "at": Vector3(-0.585, Workbench.TOP_Y, -0.348), "yaw": -3.0, "box": false},
	"Mug": {"kit": "bench", "at": Vector3(0.7, Workbench.TOP_Y, 0.06), "yaw": -35.0, "box": false},
	"Goggles": {"kit": "bench", "at": Vector3(0.36, Workbench.TOP_Y + 0.004, 0.37), "yaw": -6.0, "box": false},
	# the drone's desk at the left window (its lift is DroneStand)
	"DroneDesk": {"kit": "beam", "at": Vector3(-4.32, 0, -4.4), "hook": "drone_desk"},
	"PilotSeat": {"kit": "beam", "at": Vector3(-4.3, 0, -3.62), "yaw": -9.0, "hook": "drone_desk"},
	"OreBin": {"kit": "right", "at": Vector3(-2.16, 0, FRONT + 0.41), "hook": "geode_crate"},
	# right of the middle window
	"HydroPlanter": {"kit": "right", "at": Vector3(2.16, 0, FRONT + 0.02)},
	"SampleShelfA": {"kit": "right", "at": Vector3(5.09, 0, FRONT)},
	"SampleShelfB": {"kit": "right", "at": Vector3(6.35, 0, FRONT)},
	# left wall, bay A: supplies under the powder shelf
	"JarShelf": {"kit": "left", "at": Vector3(LEFT, 0, -3.62), "yaw": 90.0, "bay": "LA", "alt": [Vector3(LEFT, 0, 2.16), 90.0]},
	"CrateLarge": {"kit": "left", "mesh": "CrateL", "at": Vector3(LEFT + 0.3, 0, -4.1), "yaw": 90.0, "hook": "storage_crates", "bay": "LA", "alt": [Vector3(-6.66, 0, FRONT + 0.3), 0.0]},
	"CrateTop": {"kit": "left", "mesh": "CrateM", "at": Vector3(LEFT + 0.29, 0.509, -4.14), "yaw": 84.0, "hook": "storage_crates", "bay": "LA", "alt": [Vector3(-6.68, 0.509, FRONT + 0.3), -5.0]},
	"CrateMiddle": {"kit": "left", "mesh": "CrateM", "at": Vector3(LEFT + 0.31, 0, -3.27), "yaw": 95.0, "hook": "storage_crates", "bay": "LA"},
	"CrateSmall": {"kit": "left", "mesh": "CrateS", "at": Vector3(LEFT + 0.27, 0.409, -3.29), "yaw": 78.0, "hook": "storage_crates", "bay": "LA"},
	"CargoCart": {"kit": "left", "at": Vector3(-6.36, 0, -2.3), "yaw": 82.0},
	"CartCrate": {"kit": "left", "mesh": "CrateS", "at": Vector3(-6.38, 0.267, -2.41), "yaw": 88.0, "box": false},
	# left wall, bay B: trade
	"TradeKiosk": {"kit": "left", "at": Vector3(-Hangar.HALF_W, 0, Hangar.KIOSK_Z), "yaw": 90.0, "hook": "trade_kiosk"},
	# left wall, bays C and D: above the parking places
	"PosterStones": {"kit": "nooks", "at": Vector3(LEFT, 0, 1.72), "yaw": 90.0, "box": false, "bay": "LA"},
	"PosterShip": {"kit": "nooks", "at": Vector3(LEFT, 0, 2.62), "yaw": 90.0, "box": false, "bay": "LA"},
	"Ladder": {"kit": "left", "at": Vector3(LEFT, 0, 5.02), "yaw": 90.0, "box": false, "bay": "LD", "alt": [Vector3(LEFT, 0, 2.16), 90.0]},
	# right wall, bay A
	"TallPlant": {"kit": "right", "at": Vector3(6.42, 0, -3.86), "yaw": 40.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4)), "bay": "RA", "alt": [Vector3(6.84, 0, 6.08), 40.0]},
	"GasBottles": {"kit": "left", "at": Vector3(RIGHT - 0.24, 0, -2.72), "yaw": -90.0, "bay": "RA", "alt": [Vector3(-6.84, 0, BACK - 0.4), 180.0]},
	# right wall, bay B: research
	"ResearchConsole": {"kit": "right", "at": Vector3(RIGHT, 0, -1.28), "yaw": -90.0, "hook": "research_desk"},
	"DeskChair": {"kit": "right", "at": Vector3(5.98, 0, -1.2), "yaw": 74.0, "box": AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.95, 0.5)), "hook": "research_desk"},
	"PartsDrawers": {"kit": "left", "at": Vector3(RIGHT, 0, 0.04), "yaw": -90.0},
	"PartsCrate": {"kit": "left", "mesh": "CrateL", "at": Vector3(RIGHT - 0.3, 0, 0.06), "yaw": -88.0},
	# right wall, bay C
	"Barrel": {"kit": "beam", "at": Vector3(RIGHT - 0.27, 0, 1.3), "yaw": -70.0, "box": BARREL, "bay": "RD"},
	"BarrelB": {"kit": "beam", "mesh": "Barrel", "at": Vector3(RIGHT - 0.29, 0, 1.86), "yaw": -104.0, "box": BARREL, "bay": "RD"},
	"Canister": {"kit": "beam", "at": Vector3(RIGHT - 0.16, 0, 2.34), "yaw": -82.0, "bay": "RD"},
	"CableReel": {"kit": "left", "at": Vector3(RIGHT - 0.36, 0, 2.86), "yaw": -86.0, "bay": "RD"},
	# right wall, bay D: planning
	"Whiteboard": {"kit": "nooks", "at": Vector3(RIGHT, 0, 5.02), "yaw": -90.0, "box": AABB(Vector3(-0.65, 1.1, 0), Vector3(1.3, 1.0, 0.27)), "hook": "station_plan", "bay": "RD", "alt": [Vector3(RIGHT, 0, 2.16), -90.0]},
	"PlanCrate": {"kit": "left", "mesh": "CrateM", "at": Vector3(RIGHT - 0.27, 0, 5.4), "yaw": -92.0, "bay": "RD", "alt": [Vector3(RIGHT - 0.27, 0, 2.54), -92.0]},
	"PlanCrateB": {"kit": "left", "mesh": "CrateS", "at": Vector3(RIGHT - 0.22, 0, 4.74), "yaw": -81.0, "bay": "RD", "alt": [Vector3(RIGHT - 0.22, 0, 1.88), -81.0]},
	# airlock wall: the safety things right of the door, the visitors' corner (GuestCorner) left of it
	"Extinguisher": {"kit": "nooks", "at": Vector3(2.4, 0, BACK), "yaw": 180.0, "box": false},
	"FirstAid": {"kit": "nooks", "at": Vector3(3.37, 0, BACK), "yaw": 180.0, "box": false},
	"PosterRules": {"kit": "nooks", "at": Vector3(2.88, 0, BACK), "yaw": 180.0, "box": false},
	"WallClock": {"kit": "nooks", "at": Vector3(2.88, 0, BACK), "yaw": 180.0, "box": false},
	"BollardL": {"kit": "nooks", "mesh": "Bollard", "at": Vector3(-2.3, 0, 5.72)},
	"BollardR": {"kit": "nooks", "mesh": "Bollard", "at": Vector3(2.3, 0, 5.72)},
	# left alcove: getting dressed for outside
	"Lockers": {"kit": "nooks", "at": Vector3(-5.42, 0, NOOK), "yaw": 180.0},
	"SuitRack": {"kit": "nooks", "at": Vector3(-4.03, 0, 7.58), "yaw": 182.0},
	"WallCables": {"kit": "nooks", "at": Vector3(Hangar.ALCOVES[0].x + WALL, 0, 6.86), "yaw": 90.0, "box": false},
	# right alcove: a corner to sit down in
	"Rug": {"kit": "nooks", "at": Vector3(5.02, 0.004, 6.98), "yaw": 12.0, "box": false},
	"CornerBench": {"kit": "nooks", "at": Vector3(Hangar.ALCOVES[1].y - WALL, 0, 7.18), "yaw": -90.0},
	"SideTable": {"kit": "nooks", "at": Vector3(5.5, 0.006, 6.8), "yaw": 14.0},
	"TeaCrate": {"kit": "left", "mesh": "CrateS", "at": Vector3(3.93, 0, 7.6), "yaw": 86.0},
	"Kettle": {"kit": "bench", "at": Vector3(3.93, 0.331, 7.62), "yaw": 130.0, "box": false},
	"PegBoard": {"kit": "nooks", "at": Vector3(Hangar.ALCOVES[1].x + WALL, 0, 7.16), "yaw": 90.0, "box": false},
	"StarChart": {"kit": "nooks", "at": Vector3(Hangar.ALCOVES[1].y - WALL, 0, 7.18), "yaw": -90.0, "box": false},
	"PendantLamp": {"kit": "beam", "at": Vector3(5.72, Hangar.ALCOVE_H, 7.16), "box": false},
	"AirFilter": {"kit": "air", "at": Vector3((Hangar.ALCOVES[1].x + Hangar.ALCOVES[1].y) / 2.0, 0, NOOK), "yaw": 180.0, "box": AABB(Vector3(-0.44, 0.31, 0), Vector3(0.88, 1.35, 0.22)), "hook": "air_filter"},
	# the crane: a load on its way down to the pallet
	"SlingLoad": {"kit": "beam", "at": Vector3(Hangar.TROLLEY_X, HOOK_Y, Hangar.BRIDGE_Z), "yaw": 18.0, "box": AABB(Vector3(-0.44, -2.5, -0.42), Vector3(0.88, 1.9, 0.86))},
	"Pallet": {"kit": "beam", "at": Vector3(Hangar.TROLLEY_X, 0, Hangar.BRIDGE_Z), "yaw": 4.0, "box": false},
	# up high: the ship's name, air ducts under the vault, the fan, the airlock's beacon
	"SignShip": {"kit": "upper", "at": Vector3(0, 3.66, FRONT), "box": false},
	"DuctLA": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(-4.62, 4.22, -3.6), "box": false},
	"DuctLB": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(-4.62, 4.22, -0.72), "box": false},
	"DuctLC": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(-4.62, 4.22, 2.16), "box": false},
	"DuctLD": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(-4.62, 4.22, 5.04), "box": false},
	"DuctRA": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(4.62, 4.22, -3.6), "yaw": 180.0, "box": false},
	"DuctRB": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(4.62, 4.22, -0.72), "yaw": 180.0, "box": false},
	"DuctRC": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(4.62, 4.22, 2.16), "yaw": 180.0, "box": false},
	"DuctRD": {"kit": "upper", "mesh": "DuctRun", "at": Vector3(4.62, 4.22, 5.04), "yaw": 180.0, "box": false},
	"WallFan": {"kit": "upper", "at": Vector3(3.3, 3.72, BACK), "yaw": 180.0, "box": false},
	"DockBeacon": {"kit": "upper", "at": Vector3(0, 3.34, BACK), "yaw": 180.0, "box": false},
	# under the porthole: the crystal stove that feeds the ship
	"PowerUnit": {"kit": "machines", "at": Vector3(3.6, 0, FRONT), "box": AABB(Vector3(-0.58, 0, 0), Vector3(1.16, 1.05, 0.5)), "hook": "power_unit"},
	# greenery under the ribs
	"HangingPlantL": {"kit": "beam", "mesh": "HangingPlant", "at": Vector3(-6.05, 3.79, -2.16), "yaw": 20.0, "box": false},
	"HangingPlantR": {"kit": "beam", "mesh": "HangingPlant", "at": Vector3(6.0, 3.83, -2.16), "yaw": 130.0, "box": false},
}
## Where the geodes lie in the ore tub (its own space): x, z, height of the
## geode's centre. The first ones are the ones on top.
const BIN_SPOTS := [
	Vector3(-0.27, 0.4, 0.1), Vector3(-0.06, 0.43, -0.07), Vector3(0.18, 0.41, 0.09), Vector3(0.33, 0.39, -0.11), Vector3(-0.31, 0.38, -0.14),
	Vector3(0.05, 0.38, 0.17), Vector3(-0.16, 0.34, 0.02), Vector3(0.24, 0.34, -0.02), Vector3(0.02, 0.33, -0.16), Vector3(-0.38, 0.33, 0.01),
]
const BIN_RADIUS := 0.088                # tub geodes are the big uncut ones
## Decor on the sample shelves: [shelf, level, x, what, seed]. The upper levels
## keep room at the front for what the player puts there later.
const SHELF_LEVELS := [0.42, 0.86, 1.3]
const SHELF_DECOR := [
	["SampleShelfA", 0, -0.42, "rock:standart_gri", 3], ["SampleShelfA", 0, -0.14, "rock:arduvaz_mavi", 5], ["SampleShelfA", 0, 0.16, "half:quartz", 9], ["SampleShelfA", 0, 0.44, "rock:kumtasi_kehribar", 8],
	["SampleShelfA", 1, -0.44, "stone:amethyst", 11], ["SampleShelfA", 1, -0.18, "half:citrine", 5], ["SampleShelfA", 1, 0.12, "stone:rose_quartz", 13], ["SampleShelfA", 1, 0.42, "half:amethyst", 12],
	["SampleShelfA", 2, -0.4, "half:rose_quartz", 6], ["SampleShelfA", 2, -0.08, "stone:citrine", 14], ["SampleShelfA", 2, 0.22, "stone:quartz", 15], ["SampleShelfA", 2, 0.46, "stone:turquoise", 16],
	["SampleShelfB", 0, -0.4, "rock:demir_murdum", 4], ["SampleShelfB", 0, -0.08, "half:malachite", 7], ["SampleShelfB", 0, 0.24, "rock:standart_gri", 9],
	["SampleShelfB", 1, -0.44, "stone:lapis", 17], ["SampleShelfB", 1, -0.16, "stone:malachite", 18], ["SampleShelfB", 1, 0.16, "half:turquoise", 10], ["SampleShelfB", 1, 0.45, "stone:ruby", 19],
	["SampleShelfB", 2, -0.38, "stone:turquoise", 21], ["SampleShelfB", 2, -0.06, "half:lapis", 11], ["SampleShelfB", 2, 0.3, "stone:amethyst", 23],
]

var pieces := {}                         # name -> Node3D
var bodies := {}                         # name -> StaticBody3D
var bin: Node3D                          # the geodes in the ore tub
var open_bays := {}                      # bay -> true
var _boxes := {}                         # name -> AABB in the piece's space


static func path_of(piece: String) -> String:
	return DIR % PLACES[piece]["kit"]


static func mesh_of(piece: String) -> String:
	return PLACES[piece].get("mesh", piece)


func build() -> void:
	for n: String in PLACES:
		var p: Dictionary = PLACES[n]
		var node := Node3D.new()
		node.name = n
		add_child(node)
		var mi := GlbModels.mesh_instance(path_of(n), mesh_of(n), "Model")
		if n == "Rug":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
		node.position = p["at"]
		node.rotation_degrees.y = p.get("yaw", 0.0)
		pieces[n] = node
		var box: Variant = p.get("box", null)
		if box is bool:
			continue
		_boxes[n] = box if box is AABB else mi.get_aabb()
	bin = Node3D.new()
	bin.name = "Geodes"
	pieces["OreBin"].add_child(bin)
	_dress_shelves()


## The solid boxes, one body per piece, on the props layer with what E does
## there. Returns body name -> box in room space.
func build_bodies() -> Dictionary:
	var out := {}
	for n: String in _boxes:
		var body := StaticBody3D.new()
		body.name = n + "Body"
		body.collision_layer = WorkshopPlayer.LAYER_PROPS
		body.collision_mask = 0
		if PLACES[n].has("hook"):
			body.set_meta("interact_id", PLACES[n]["hook"])
		var box: AABB = _boxes[n]
		var cs := CollisionShape3D.new()
		cs.name = "Box0"
		var shape := BoxShape3D.new()
		shape.size = box.size
		cs.shape = shape
		cs.position = box.get_center()
		body.add_child(cs)
		(pieces[n] as Node3D).add_child(body)
		bodies[n] = body
		out[n + "Body/Box0"] = room_box(n)
	return out


## A piece's solid box as it stands, in room space.
func room_box(n: String) -> AABB:
	return (pieces[n] as Node3D).transform * (_boxes[n] as AABB)


func hook_of(n: String) -> String:
	return PLACES[n].get("hook", "")


## Fills the ore tub with the geodes that wait in it ([] = empty).
func show_bin(shells: Array) -> void:
	for c in bin.get_children():
		bin.remove_child(c)
		c.queue_free()
	for i in mini(shells.size(), BIN_SPOTS.size()):
		var g := whole_geode(shells[i], BIN_RADIUS * (0.92 + 0.05 * posmod(i * 7, 4)), i * 53)
		bin.add_child(g)
		g.position = BIN_SPOTS[i]


## A closed geode for show: both shell halves, turned by the seed.
static func whole_geode(shell_id: String, radius: float, turn: int) -> Node3D:
	var g := Node3D.new()
	g.name = "Geode"
	g.add_child(GeodeModels.shell_half(shell_id, GeodeModels.LOWER, radius), true)
	g.add_child(GeodeModels.shell_half(shell_id, GeodeModels.UPPER, radius), true)
	g.rotation_degrees = Vector3(posmod(turn * 3, 50) - 25, turn, posmod(turn * 5, 60) - 30)
	return g


func _dress_shelves() -> void:
	for d: Array in SHELF_DECOR:
		var shelf := pieces[d[0]] as Node3D
		var y: float = SHELF_LEVELS[d[1]]
		var kind: String = (d[3] as String).get_slice(":", 0)
		var id: String = (d[3] as String).get_slice(":", 1)
		var node: Node3D
		match kind:
			"rock":
				node = whole_geode(id, 0.085 + 0.004 * posmod(d[4], 4), d[4] * 31)
			"half":
				node = BenchProps.geode_half(0.085, d[4], StringName(id))
				node.rotation_degrees = Vector3(34, posmod(d[4] * 13, 40) - 20, 0)
			_:
				node = Minerals.specimen(StringName(id), 0.06)
				node.rotation_degrees.y = d[4] * 47
		node.name = "Decor"
		shelf.add_child(node, true)
		node.position = Vector3(d[2], 0, 0.2 + 0.02 * (posmod(d[4], 3) - 1))
		MeshKit.rest_on(node, y)


## A door to a new room opens in this bay: its pieces move over or leave.
func open_bay(bay: String) -> void:
	open_bays[bay] = true
	for n: String in PLACES:
		var p: Dictionary = PLACES[n]
		if p.get("bay", "") != bay:
			continue
		var node := pieces[n] as Node3D
		if p.has("alt"):
			node.position = p["alt"][0]
			node.rotation_degrees.y = p["alt"][1]
		else:
			node.visible = false
			if bodies.has(n):
				(bodies[n] as StaticBody3D).collision_layer = 0
