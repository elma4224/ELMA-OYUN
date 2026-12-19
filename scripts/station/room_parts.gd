class_name RoomParts
extends RefCounted
## The desk lamp (its Blender model and the warm light inside its shade) and
## the temporary floor props: supply crates and the ore bin (code-built until
## the Paket 4 models replace them). The hangar shell itself is Blender-made
## (Hangar, tools/blender/build_hangar.py).

# --- desk lamp light: a soft warm pool on the mat, no glare -------------------
# The lamp head hangs only ~22 cm above the mat, so the distance falloff is kept
# calm (low LAMP_ATTEN) and the energy low. Godot shapes the cone as
# 1 - rim^(1 / spot_angle_attenuation): values above 1 fade the pool gently all
# the way to the cone edge (no bright ring); values below 1 cut it off sharply.
const LAMP_ENERGY := 0.58           # light_energy
const LAMP_SPECULAR := 0.55         # light_specular: highlight strength on glossy facets
const LAMP_RANGE := 1.5             # spot_range (m)
const LAMP_ANGLE := 80.0            # spot_angle (deg, half-angle of the cone)
const LAMP_ANGLE_ATTEN := 1.8       # spot_angle_attenuation: soft fade toward the cone edge
const LAMP_ATTEN := 0.25            # spot_attenuation: distance falloff exponent


# --- lamp -------------------------------------------------------------------

## Articulated desk lamp (assets/models/bench/desk_lamp.glb). Local -X is the
## reach direction; origin at the base bottom. Meshes "LampBody" (bolted orange
## base, steel joints, aluminium arms) and "LampHead" (tile-orange shade, warm
## low-glow bulb inside). Only the model comes from Blender: the warm SpotLight3D
## and the LAMP_* values live here, the light placed inside the shade just
## under the bulb.
const LAMP_MODEL := "res://assets/models/bench/desk_lamp.glb"
const LAMP_HEAD := Vector3(-0.52, 0.41, 0.0)    # head pivot (build_workbench.py LAMP_REACH, LAMP_HEIGHT - 0.03)
const LAMP_TILT := -12.0                        # head tipped toward the user (deg about z)
const LAMP_BULB := Vector3(0.0, -0.13, 0.0)     # bulb centre in head space
const LAMP_SHADE := Vector2(-0.075, -0.175)     # shade from its cap down to the mouth (head-space y)
const LAMP_LIGHT_Y := -0.16                     # the light: inside the shade, just below the bulb


static func desk_lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "DeskLamp"
	GlbModels.add_all(root, LAMP_MODEL)
	(root.get_node("LampHead") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var head := Node3D.new()
	head.name = "Head"
	head.position = LAMP_HEAD
	head.rotation_degrees = Vector3(0, 0, LAMP_TILT)
	root.add_child(head)
	var spot := SpotLight3D.new()
	spot.name = "LampLight"
	spot.light_color = StationMats.LAMP_AMBER
	spot.light_energy = LAMP_ENERGY
	spot.light_specular = LAMP_SPECULAR
	spot.spot_range = LAMP_RANGE
	spot.spot_angle = LAMP_ANGLE
	spot.spot_angle_attenuation = LAMP_ANGLE_ATTEN
	spot.spot_attenuation = LAMP_ATTEN
	spot.shadow_enabled = true
	spot.shadow_blur = 2.5
	spot.shadow_opacity = 0.55
	spot.position = Vector3(0, LAMP_LIGHT_Y, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	head.add_child(spot)
	return root


# --- floor props ------------------------------------------------------------

## Supply crate: cream body, blue-grey band, bolted orange corner bumpers.
static func crate(size := Vector3(0.6, 0.42, 0.44), seed_value := 1) -> Node3D:
	var root := Node3D.new()
	root.name = "Crate"
	var bolts := []
	var body := MeshKit._tint(StationMats.WHITE, 0.96)
	MeshKit.add_box(root, size - Vector3(0.02, 0, 0.02), Vector3(0, size.y / 2.0, 0), body, StationMats.polymer(), 0.02, "CrateBody")
	MeshKit.add_box(root, Vector3(size.x - 0.06, 0.07, size.z + 0.006), Vector3(0, size.y * 0.55, 0), StationMats.TRAY_BLUE, StationMats.plastic(), 0.008, "Band")
	MeshKit.add_box(root, Vector3(size.x * 0.32, 0.05, 0.012), Vector3(0, size.y * 0.25, size.z / 2.0 - 0.006), StationMats.ANTHRACITE, StationMats.metal(), 0.006, "Handle")
	var b := 0.085
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for sy in [0.0, 1.0]:
				var p := Vector3(sx * (size.x / 2.0 - b / 2.0 + 0.008), b / 2.0 + sy * (size.y - b), sz * (size.z / 2.0 - b / 2.0 + 0.008))
				MeshKit.add_box(root, Vector3(b, b, b), p, StationMats.ORANGE, StationMats.plastic(), 0.016, "CrateBumper")
				bolts.append([p + Vector3(0, 0, sz * b / 2.0), Vector3(0, 0, sz)])
	MeshKit.add_bolts(root, bolts, 0.008, 0.004)
	return root


## Open ore bin with a heap of uncracked geodes from the tractor beam.
static func ore_bin(seed_value := 2) -> Node3D:
	var root := Node3D.new()
	root.name = "OreBin"
	var w := 0.62
	var d := 0.46
	var h := 0.36
	var t := 0.03
	var shell := StationMats.TRAY_BLUE
	MeshKit.add_box(root, Vector3(w, 0.04, d), Vector3(0, 0.02, 0), shell, StationMats.plastic(), 0.01, "BinFloor")
	for sz in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(w, h, t), Vector3(0, h / 2.0, sz * (d / 2.0 - t / 2.0)), shell, StationMats.plastic(), 0.01)
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(t, h, d), Vector3(sx * (w / 2.0 - t / 2.0), h / 2.0, 0), shell, StationMats.plastic(), 0.01)
	for sz in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(w + 0.02, 0.035, 0.05), Vector3(0, h, sz * (d / 2.0 - 0.015)), StationMats.ORANGE, StationMats.plastic(), 0.012, "BinRim")
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(0.05, 0.035, d - 0.06), Vector3(sx * (w / 2.0 - 0.015), h, 0), StationMats.ORANGE, StationMats.plastic(), 0.012, "BinRim")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 9:
		var r := rng.randf_range(0.06, 0.09)
		var rock := MeshKit.add_mesh(root, MeshKit.faceted_rock(r, rng.randi(), StationMats.ROCK, 0.8), StationMats.stone(), Vector3(rng.randf_range(-0.19, 0.19), h - 0.04 + rng.randf_range(-0.02, 0.05), rng.randf_range(-0.12, 0.12)), "BinRock")
		rock.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
	return root
