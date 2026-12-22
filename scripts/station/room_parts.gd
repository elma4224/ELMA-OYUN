class_name RoomParts
extends RefCounted
## The desk lamp: its Blender model and the warm light inside its shade. The
## hangar shell is built by Hangar, everything standing in it by HangarProps.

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
