class_name Workbench
extends Node3D
## Industrial modular workbench. Origin = floor level, centre of the footprint.
## The model is Blender-made (tools/blender/build_workbench.py ->
## assets/models/bench/workbench.glb): chamfered cream body, orange corner
## bumpers and legs, slate drawer grips and rails, the side tool rack, the
## yellow LED power bar and the cyan status light (baked emission mask).
## Its meshes are "Tabletop" and "Body". The measures below are the ones the
## model is built to, so props placed with MeshKit.rest_on(prop,
## Workbench.TOP_Y) sit exactly on the tabletop.

const MODEL := "res://assets/models/bench/workbench.glb"
const WIDTH := 1.6
const DEPTH := 0.8
const TOP_Y := 0.92          # height of the work surface
const TOP_THICK := 0.1
## Where the cyan status light sits on the front edge (its soft glow light).
const STATUS_LIGHT := Vector3(-0.39, TOP_Y - TOP_THICK / 2.0, DEPTH / 2.0 - 0.004)

var _built := false


func _ready() -> void:
	build()


## Builds the bench once (safe to call before the node is ready, e.g. in tests).
func build() -> void:
	if _built:
		return
	_built = true
	GlbModels.add_all(self, MODEL)
	var glow := OmniLight3D.new()
	glow.name = "StatusGlow"
	glow.light_color = StationMats.LED_CYAN
	glow.light_energy = 0.12
	glow.omni_range = 0.35
	glow.position = STATUS_LIGHT + Vector3(0, 0, 0.045)
	add_child(glow)
