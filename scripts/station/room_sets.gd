class_name RoomSets
extends RefCounted
## What stands in each room that docks to the workshop (StationRoom builds it).
## Room space: the middle of the floor is the origin, the wall with the windows
## is at -Z, the wall toward the other row at +Z. Doors can open in the west
## and east wall at DOOR_AT and in the middle of the +Z wall, so those spots
## stay free. Rooms on the airlock side of the plan are the same, turned round.

const W := 7.2                          # 10 columns
const D := 5.04                         # 7 columns
const DOOR_AT := -1.44                  # z of the doors in the west and east wall
const WALL := HangarProps.WALL
const WEST := -W / 2.0 + WALL
const EAST := W / 2.0 - WALL
const OUT := -D / 2.0 + WALL            # wall with the windows
const IN := D / 2.0 - WALL
const TOP := Hangar.WALL_H

const WARM := Color("ffcf94")
const CLEAN := Color("dfeef2")
const SCREEN := Color("8fd0c8")
const SCONCE := [WARM, 0.55, 1.9, Vector3(0, 1.80, 0.2)]

## Resting places in the storage room (rack and pallet space).
const RACK_ROWS := [0.62, 1.0, 1.38, 1.76]
const RACK_COLS := [-0.725, -0.435, -0.145, 0.145, 0.435, 0.725]
const RACK_DEPTH := 0.2
const CRATE := Vector3(0.6, 0.232, 0.42)
const STACKS := [Vector3(-0.94, 0.13, -1.98), Vector3(-0.5, 0.13, -1.98), Vector3(0.5, 0.13, -1.98), Vector3(0.94, 0.13, -1.98)]
const STACK_HIGH := 4
const PER_CRATE := 10
## The lifts of the second and the third drone: floor tile and turn; beside each
## the box its drone comes in (seen from the stand).
const STANDS := [{"at": Vector3(-1.44, 0, -0.36), "yaw": 0.0, "crate": Vector3(-0.30, 0, 1.02), "crate_yaw": 24.0},
	{"at": Vector3(1.44, 0, -0.36), "yaw": -90.0, "crate": Vector3(1.40, 0, -0.52), "crate_yaw": 78.0}]
const CRADLE := Vector3(0, 0.985, 0)    # where the reader holds a memory crystal

## windows: [module, x]. light: [colour, energy] of the ceiling. walls: paint
## over the wall panels. pieces: like HangarProps.PLACES, plus lamp: [colour,
## energy, reach, at]; box = false only decorates.
const SETS := {
	"depo": {"windows": [["pano", 0.0]], "light": [Color("ffe0b4"), 1.35], "walls": Color("fff4e4"), "pieces": {
		"Mark": {"kit": "dress", "mesh": "MarkDepo", "at": Vector3.ZERO, "box": false},
		"LadderWest": {"kit": "left", "mesh": "Ladder", "at": Vector3(WEST, 0.06, 1.02), "yaw": 90.0, "box": false},
		"ShelfInner": {"kit": "dress", "mesh": "HighShelfA", "at": Vector3(-2.02, 0, IN), "yaw": 180.0, "box": false},
		"Pipes": {"kit": "dress", "mesh": "PipeWall", "at": Vector3(2.02, 0.16, IN), "yaw": 180.0, "box": false},
		"Cart": {"kit": "left", "mesh": "CargoCart", "at": Vector3(0.96, 0, 0.66), "yaw": 24.0, "box": AABB(Vector3(-0.5, 0, -0.46), Vector3(1.0, 0.9, 0.92))},
		"SconceWest": {"kit": "dress", "mesh": "Sconce", "at": Vector3(-2.2, 0, OUT), "box": false, "lamp": SCONCE},
		"SconceEast": {"kit": "dress", "mesh": "Sconce", "at": Vector3(1.66, 0, OUT), "box": false, "lamp": SCONCE},
		"RackWest": {"kit": "living", "mesh": "StoneRack", "at": Vector3(WEST, 0, 1.02), "yaw": 90.0, "hook": "stone_rack", "lamp": [WARM, 0.5, 1.7, Vector3(0, 1.5, 0.75)]},
		"RackEast": {"kit": "living", "mesh": "StoneRack", "at": Vector3(EAST, 0, 1.02), "yaw": -90.0, "hook": "stone_rack", "lamp": [WARM, 0.5, 1.7, Vector3(0, 1.5, 0.75)]},
		"PalletWest": {"kit": "beam", "mesh": "Pallet", "at": Vector3(-0.72, 0, -1.98), "box": AABB(Vector3(-0.49, 0, -0.4), Vector3(0.98, 1.08, 0.8)), "hook": "stone_stack"},
		"PalletEast": {"kit": "beam", "mesh": "Pallet", "at": Vector3(0.72, 0, -1.98), "box": AABB(Vector3(-0.49, 0, -0.4), Vector3(0.98, 1.08, 0.8)), "hook": "stone_stack"},
		"HandTruck": {"kit": "living", "at": Vector3(-1.86, 0, -2.06), "yaw": 24.0},
		"TagDesk": {"kit": "living", "at": Vector3(1.72, 0, 2.2), "yaw": 180.0, "hook": "order_desk"},
		"CrateLarge": {"kit": "left", "mesh": "CrateL", "at": Vector3(-1.5, 0, 2.2), "yaw": 180.0, "hook": "stone_rack"},
		"CrateMiddle": {"kit": "left", "mesh": "CrateM", "at": Vector3(-1.53, 0.509, 2.22), "yaw": 174.0, "box": false},
		"CrateSmall": {"kit": "left", "mesh": "CrateS", "at": Vector3(-2.18, 0, 2.24), "yaw": 187.0},
		"Barrel": {"kit": "beam", "at": Vector3(-2.74, 0, 2.2), "yaw": 160.0, "box": HangarProps.BARREL},
		"CableReel": {"kit": "left", "at": Vector3(2.94, 0, 2.2), "yaw": 182.0},
		"Extinguisher": {"kit": "nooks", "at": Vector3(-0.98, 0, IN), "yaw": 180.0, "box": false},
		"PosterStones": {"kit": "nooks", "at": Vector3(2.2, 0, OUT), "box": false},
		"CrateCorner": {"kit": "left", "mesh": "CrateM", "at": Vector3(2.1, 0, -2.24), "yaw": 4.0},
		"PosterRules": {"kit": "nooks", "at": Vector3(1.72, 0, IN), "yaw": 180.0, "box": false},
		"Lamp": {"kit": "beam", "mesh": "PendantLamp", "at": Vector3(0, TOP, 0.62), "box": false, "lamp": [WARM, 1.3, 3.2, Vector3(0, -1.0, 0)]},
	}},
	"yatak": {"windows": [["pano", 0.0]], "light": [Color("ffd8a4"), 0.85], "walls": Color("ffe9d0"), "pieces": {
		"Books": {"kit": "right", "mesh": "SampleShelfB", "at": Vector3(-2.44, 0, OUT)},
		"HighBooks": {"kit": "dress", "mesh": "HighShelfB", "at": Vector3(EAST, 0, 1.3), "yaw": -90.0, "box": false},
		"Pictures": {"kit": "dress", "mesh": "PictureWall", "at": Vector3(1.44, 0, IN), "yaw": 180.0, "box": false},
		"LampsInner": {"kit": "dress", "mesh": "LightString", "at": Vector3(1.96, 0.28, IN), "yaw": 180.0, "box": false, "lamp": [WARM, 0.7, 2.2, Vector3(0, 2.3, 0.3)]},
		"LampsWindow": {"kit": "dress", "mesh": "LightString", "at": Vector3(0, 0.44, OUT + 0.10), "box": false, "lamp": [WARM, 0.7, 2.2, Vector3(0, 2.3, 0.3)]},
		"Bunk": {"kit": "living", "at": Vector3(WEST, 0, 1.36), "yaw": 90.0, "lamp": [WARM, 0.75, 1.7, Vector3(-0.4, 1.45, 0.5)]},
		"Wardrobe": {"kit": "living", "at": Vector3(-1.66, 0, IN - 0.01), "yaw": 180.0},
		"WriteDesk": {"kit": "living", "at": Vector3(EAST, 0, 1.3), "yaw": -90.0, "hook": "save_desk", "lamp": [WARM, 0.8, 1.6, Vector3(-0.28, 1.05, 0.28)]},
		"DeskChair": {"kit": "right", "at": Vector3(2.62, 0, 1.36), "yaw": 70.0, "box": AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.95, 0.5)), "hook": "save_desk"},
		"StarChart": {"kit": "nooks", "at": Vector3(EAST, 0, 1.3), "yaw": -90.0, "box": false},
		"SuitRack": {"kit": "nooks", "at": Vector3(2.3, 0, 2.2), "yaw": 181.0},
		"Rug": {"kit": "nooks", "at": Vector3(0.1, 0.004, 0.5), "yaw": 24.0, "box": false},
		"CornerBench": {"kit": "nooks", "at": Vector3(-0.1, 0, OUT)},
		"SideTable": {"kit": "nooks", "at": Vector3(0.98, 0, -2.2), "yaw": 14.0},
		"Radio": {"kit": "bench", "at": Vector3(0.98, 0.586, -2.2), "yaw": -16.0, "box": false},
		"TallPlant": {"kit": "right", "at": Vector3(3.16, 0, 2.16), "yaw": 210.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4))},
		"HangingPlant": {"kit": "beam", "at": Vector3(1.86, TOP, -2.2), "yaw": 70.0, "box": false},
		"WallClock": {"kit": "nooks", "at": Vector3(2.52, 0, OUT), "box": false},
		"Lamp": {"kit": "beam", "mesh": "PendantLamp", "at": Vector3(0.1, TOP, 0.5), "box": false, "lamp": [WARM, 1.25, 3.0, Vector3(0, -1.0, 0)]},
	}},
	"sera": {"windows": [["pano", -1.44], ["pano", 1.44]], "light": [Color("fff0d2"), 1.2], "walls": Color("e9f3dc"), "pieces": {
		"GardenEast": {"kit": "dress", "mesh": "WallGarden", "at": Vector3(EAST, 0, 0.62), "yaw": -90.0, "lamp": [Color("ffd2dc"), 0.7, 1.9, Vector3(0, 2.2, 0.7)]},
		"BoardWest": {"kit": "dress", "mesh": "Duckboard", "at": Vector3(-1.42, 0, 1.28), "box": false},
		"BoardEast": {"kit": "dress", "mesh": "Duckboard", "at": Vector3(1.42, 0, 1.28), "box": false},
		"BoardFrontWest": {"kit": "dress", "mesh": "Duckboard", "at": Vector3(-1.42, 0, -0.46), "box": false},
		"BoardFrontEast": {"kit": "dress", "mesh": "Duckboard", "at": Vector3(1.42, 0, -0.46), "box": false},
		"Pipes": {"kit": "dress", "mesh": "PipeWall", "at": Vector3(-2.02, 0.2, IN), "yaw": 180.0, "box": false},
		"BedWest": {"kit": "growing", "mesh": "PlantBed", "at": Vector3(-1.42, 0, 0.42)},
		"BedEast": {"kit": "growing", "mesh": "PlantBed", "at": Vector3(1.42, 0, 0.42)},
		"LampWest": {"kit": "growing", "mesh": "GrowLamp", "at": Vector3(-1.42, TOP, 0.34), "box": false, "lamp": [Color("ffd2dc"), 1.5, 2.5, Vector3(0, -0.95, 0)]},
		"LampEast": {"kit": "growing", "mesh": "GrowLamp", "at": Vector3(1.42, TOP, 0.34), "box": false, "lamp": [Color("ffd2dc"), 1.5, 2.5, Vector3(0, -0.95, 0)]},
		"WaterTank": {"kit": "growing", "at": Vector3(3.08, 0, 1.96), "yaw": -128.0, "box": AABB(Vector3(-0.34, 0, -0.34), Vector3(0.68, 1.5, 0.68))},
		"DryRack": {"kit": "growing", "at": Vector3(-1.62, 0, 2.27), "yaw": 180.0, "hook": "tea_rack"},
		"HydroPlanter": {"kit": "right", "at": Vector3(WEST, 0, 0.8), "yaw": 90.0, "lamp": [Color("ffc9e0"), 0.5, 1.5, Vector3(0, 1.55, 0.3)]},
		"PlantCorner": {"kit": "right", "mesh": "TallPlant", "at": Vector3(-3.04, 0, 2.06), "yaw": 300.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4))},
		"TeaCrate": {"kit": "left", "mesh": "CrateM", "at": Vector3(1.4, 0, 2.24), "yaw": 176.0, "hook": "tea_rack"},
		"TeaSet": {"kit": "story", "at": Vector3(1.4, 0.409, 2.22), "yaw": 30.0, "box": false},
		"PlantInner": {"kit": "right", "mesh": "TallPlant", "at": Vector3(2.16, 0, 2.12), "yaw": 95.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4))},
		"HangingWest": {"kit": "beam", "mesh": "HangingPlant", "at": Vector3(-2.92, TOP, -2.22), "yaw": 20.0, "box": false},
		"HangingMiddle": {"kit": "beam", "mesh": "HangingPlant", "at": Vector3(0, TOP, -2.24), "yaw": 130.0, "box": false},
		"HangingEast": {"kit": "beam", "mesh": "HangingPlant", "at": Vector3(2.92, TOP, -2.22), "yaw": 250.0, "box": false},
	}},
	"lab": {"windows": [["pano", 0.0]], "light": [CLEAN, 0.95], "walls": Color("e4f0f0"), "pieces": {
		"Mark": {"kit": "dress", "mesh": "MarkLab", "at": Vector3.ZERO, "box": false},
		"HighBooks": {"kit": "dress", "mesh": "HighShelfB", "at": Vector3(WEST, 0.02, 1.22), "yaw": 90.0, "box": false},
		"Pipes": {"kit": "dress", "mesh": "PipeWall", "at": Vector3(2.02, 0.2, IN), "yaw": 180.0, "box": false},
		"Samples": {"kit": "right", "mesh": "SampleShelfA", "at": Vector3(-2.44, 0, OUT)},
		"FirstAid": {"kit": "nooks", "at": Vector3(-0.98, 0, IN), "yaw": 180.0, "box": false},
		"SconceWest": {"kit": "dress", "mesh": "Sconce", "at": Vector3(-1.66, 0.1, OUT), "box": false, "lamp": SCONCE},
		"SconceEast": {"kit": "dress", "mesh": "Sconce", "at": Vector3(1.66, 0.1, OUT), "box": false, "lamp": SCONCE},
		"CrystalReader": {"kit": "growing", "at": Vector3(0, 0, -0.42), "box": AABB(Vector3(-0.6, 0, -0.6), Vector3(1.36, 1.3, 1.1)), "hook": "crystal_reader", "lamp": [Color("9be3e6"), 0.9, 2.2, Vector3(0, 1.5, 0.1)]},
		"LabBench": {"kit": "growing", "at": Vector3(WEST, 0, 1.22), "yaw": 90.0, "lamp": [CLEAN, 0.6, 1.8, Vector3(0, 1.75, 0.6)]},
		"Stool": {"kit": "bench", "at": Vector3(-2.44, 0, 1.36), "yaw": 60.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.6, 0.4))},
		"CabinetA": {"kit": "growing", "mesh": "GlassCabinet", "at": Vector3(EAST, 0, 0.5), "yaw": -90.0, "lamp": [WARM, 0.45, 1.3, Vector3(0, 1.45, 0.6)]},
		"CabinetB": {"kit": "growing", "mesh": "FindCabinet", "at": Vector3(EAST, 0, 1.6), "yaw": -90.0, "lamp": [WARM, 0.45, 1.3, Vector3(0, 1.45, 0.6)]},
		"Whiteboard": {"kit": "nooks", "at": Vector3(-1.92, 0, IN), "yaw": 180.0, "box": false},
		"CrateMiddle": {"kit": "left", "mesh": "CrateM", "at": Vector3(-1.62, 0, 2.23), "yaw": 182.0},
		"CrateSmall": {"kit": "left", "mesh": "CrateS", "at": Vector3(-2.26, 0, 2.27), "yaw": 172.0},
		"PosterStones": {"kit": "nooks", "at": Vector3(1.3, 0, IN), "yaw": 180.0, "box": false},
		"StarChart": {"kit": "nooks", "at": Vector3(2.36, 0, IN), "yaw": 180.0, "box": false},
		"TallPlant": {"kit": "right", "at": Vector3(2.18, 0, -2.06), "yaw": 330.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4))},
		"Lamp": {"kit": "beam", "mesh": "PendantLamp", "at": Vector3(0, TOP, 1.1), "box": false, "lamp": [WARM, 0.9, 2.8, Vector3(0, -1.0, 0)]},
	}},
	"dron": {"windows": [["port", -2.16], ["port", 2.16]], "light": [Color("ffe8c8"), 1.1], "walls": Color("eceff4"), "pieces": {
		"Mark": {"kit": "dress", "mesh": "MarkDron", "at": Vector3.ZERO, "box": false},
		"Ladder": {"kit": "left", "at": Vector3(WEST, 0, 1.12), "yaw": 90.0, "box": false},
		"ShelfEast": {"kit": "dress", "mesh": "HighShelfA", "at": Vector3(EAST, 0, 1.2), "yaw": -90.0, "box": false},
		"Pipes": {"kit": "dress", "mesh": "PipeWall", "at": Vector3(2.02, 0.2, IN), "yaw": 180.0, "box": false},
		"Cables": {"kit": "nooks", "mesh": "WallCables", "at": Vector3(1.28, 0, OUT), "box": false},
		"SconceWest": {"kit": "dress", "mesh": "Sconce", "at": Vector3(-1.2, 0.3, OUT), "box": false, "lamp": SCONCE},
		"LaunchHatch": {"kit": "flying", "at": Vector3(0, 0, OUT), "box": AABB(Vector3(-0.36, 0, 0), Vector3(0.72, 1.1, 1.4)), "hook": "drone_dock", "lamp": [Color("ffc97a"), 0.5, 2.4, Vector3(0, 2.2, 0.7)]},
		"DroneDock": {"kit": "flying", "at": Vector3(WEST, 0, 1.12), "yaw": 90.0, "hook": "drone_dock", "lamp": [Color("c9e8d2"), 0.5, 1.9, Vector3(0, 1.75, 0.8)]},
		"DroneBench": {"kit": "flying", "at": Vector3(EAST, 0, 1.2), "yaw": -90.0, "lamp": [WARM, 0.8, 1.9, Vector3(0, 1.75, 0.65)]},
		"Stool": {"kit": "bench", "at": Vector3(2.30, 0, 1.22), "yaw": 110.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.6, 0.4))},
		"PartsDrawers": {"kit": "left", "at": Vector3(-1.6, 0, IN), "yaw": 180.0},
		"CrateLarge": {"kit": "left", "mesh": "CrateL", "at": Vector3(-1.58, 0, 2.21), "yaw": 181.0},
		"GasBottles": {"kit": "left", "at": Vector3(1.34, 0, 2.26), "yaw": 180.0},
		"CableReel": {"kit": "left", "at": Vector3(2.12, 0, 2.18), "yaw": 176.0},
		"Barrel": {"kit": "beam", "at": Vector3(2.78, 0, 2.2), "yaw": 144.0, "box": HangarProps.BARREL},
		"Extinguisher": {"kit": "nooks", "at": Vector3(-0.98, 0, IN), "yaw": 180.0, "box": false},
	}},
	"kubbe": {"windows": [["pano", -1.44], ["pano", 1.44]], "light": [Color("b9c6e6"), 0.55], "walls": Color("8f9cb8"), "dome": true, "pieces": {
		"Mark": {"kit": "dress", "mesh": "MarkKubbe", "at": Vector3.ZERO, "box": false},
		"HighBooks": {"kit": "dress", "mesh": "HighShelfB", "at": Vector3(WEST, 0, 1.3), "yaw": 90.0, "box": false},
		"SconceWest": {"kit": "dress", "mesh": "Sconce", "at": Vector3(-0.98, 0.1, IN), "yaw": 180.0, "box": false, "lamp": SCONCE},
		"SconceEast": {"kit": "dress", "mesh": "Sconce", "at": Vector3(EAST, 0.1, 2.0), "yaw": -90.0, "box": false, "lamp": SCONCE},
		"Telescope": {"kit": "flying", "at": Vector3(-1.3, 0, -0.34), "yaw": 14.0, "box": AABB(Vector3(-0.4, 0, -0.4), Vector3(0.8, 1.5, 0.95)), "hook": "telescope"},
		"ChartTable": {"kit": "flying", "at": Vector3(1.34, 0, 0.3), "yaw": -8.0, "hook": "drift_map", "lamp": [Color("a7cfe0"), 0.8, 1.9, Vector3(0, 1.35, 0)]},
		"Rug": {"kit": "nooks", "at": Vector3(-2.24, 0.004, 1.42), "yaw": 40.0, "box": false},
		"Recliner": {"kit": "flying", "at": Vector3(-2.36, 0.006, 1.42), "yaw": 196.0},
		"SideTable": {"kit": "nooks", "at": Vector3(-1.42, 0.004, 2.12), "yaw": 10.0},
		"Mug": {"kit": "bench", "at": Vector3(-1.42, 0.59, 2.08), "yaw": 60.0, "box": false},
		"StarGlobe": {"kit": "flying", "at": Vector3(3.02, 0, 1.92), "yaw": 30.0},
		"StarChart": {"kit": "nooks", "at": Vector3(EAST, 0, 0.9), "yaw": -90.0, "box": false},
		"PosterShip": {"kit": "nooks", "at": Vector3(1.52, 0, IN), "yaw": 180.0, "box": false},
		"TallPlant": {"kit": "right", "at": Vector3(2.3, 0, 2.14), "yaw": 15.0, "box": AABB(Vector3(-0.2, 0, -0.2), Vector3(0.4, 0.9, 0.4))},
		"HangingPlant": {"kit": "beam", "at": Vector3(2.94, TOP, -2.22), "yaw": 200.0, "box": false, "lamp": [WARM, 0.35, 2.0, Vector3(-0.2, -1.1, 0.3)]},
	}},
}


static func info(id: String) -> Dictionary:
	return SETS[id]


static func path_of(piece: Dictionary) -> String:
	return HangarProps.DIR % piece["kit"]


## The middle of a plan cell on the workshop's floor.
static func centre(cell: Vector2i) -> Vector3:
	return Vector3(-3.96 + 7.92 * cell.x, 0.0, -2.16 if cell.y == 0 else 3.6)


## Rooms on the airlock side stand turned round: their windows look the other way.
static func yaw(cell: Vector2i) -> float:
	return 0.0 if cell.y == 0 else 180.0


## The bay of the hangar's side wall a room at `cell` docks to, or "".
static func bay(cell: Vector2i) -> String:
	if cell.x == -1:
		return "LA" if cell.y == 0 else "LD"
	if cell.x == 2:
		return "RA" if cell.y == 0 else "RD"
	return ""


## The side of a room (W, E or IN) that faces the cell next to it in `dir`.
static func side(cell: Vector2i, dir: Vector2i) -> String:
	if dir.y != 0:
		return "IN"
	return "E" if (dir.x > 0) == (cell.y == 0) else "W"


## Where a side's door stands in the room and how it is turned (its +Z looks in).
static func dock(side_name: String) -> Transform3D:
	match side_name:
		"W":
			return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-W / 2.0, 0, DOOR_AT))
		"E":
			return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(W / 2.0, 0, DOOR_AT))
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, D / 2.0))
