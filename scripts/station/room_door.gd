class_name RoomDoor
extends Node3D
## One end of the way between two rooms: the frame in the wall, two leaves that
## slide into it, and the sign over it. +Z looks into the room it belongs to.

const KIT := "res://assets/models/hangar_props/props_dock.glb"
const OPEN := Vector2(1.10, 2.24)       # clear width and height
const WIDTH := 1.44                     # two wall columns
const LEAF_Z := -0.13
const SLIDE := 0.562

var leaves: Array[MeshInstance3D] = []


## `to` is the room behind the door ("" = the workshop: no sign).
func build(to := "") -> void:
	name = "Door"
	_mesh("RoomDoor", "Frame")
	for i in 2:
		var leaf := _mesh("RoomLeaf", "LeafL" if i == 0 else "LeafR")
		leaf.rotation_degrees.y = 180.0 if i == 0 else 0.0
		leaves.append(leaf)
	var lid := GlbModels.mesh_instance(Hangar.SEALS, "Sill", "Lid")        # over the leaves, or space shows above them
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lid.transform = Transform3D(Basis.from_scale(Vector3(0.30, 1.0, 0.40)), Vector3(0, OPEN.y + 0.085, -0.15))
	add_child(lid)
	var back := GlbModels.mesh_instance(Hangar.SEALS, "Sill", "LidBack")    # and behind their upper edge
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.transform = Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN) * Basis.from_scale(Vector3(0.30, 1.0, 0.20)), Vector3(0, OPEN.y + 0.03, -0.25))
	add_child(back)
	if to != "":
		var sign_plate := _mesh("Sign_" + to, "Sign")
		sign_plate.position = Vector3(0, 2.62, 0)
	open(0.0)


func _mesh(mesh: String, n: String) -> MeshInstance3D:
	var mi := GlbModels.mesh_instance(KIT, mesh, n)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## 0 shut .. 1 open.
func open(k: float) -> void:
	var way := smoothstep(0.0, 1.0, clampf(k, 0.0, 1.0)) * SLIDE
	leaves[0].position = Vector3(-way, 0, LEAF_Z)
	leaves[1].position = Vector3(way, 0, LEAF_Z)
