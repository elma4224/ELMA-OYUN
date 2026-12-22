class_name Airlock
extends Node3D
## The double door in the airlock wall and the small chamber behind it. The
## door is one baked model; its two leaves are taken out of it here, so they
## can pull back and slide into the wall. The chamber is only there while the
## door is not shut.

const PULL := 0.055                      # the leaves first come this far out of their frame
const SLIDE := 1.60
const DEPTH := 2.88                      # chamber, metres
const LEAF := Vector2(1.676, 2.7515)     # half width and height the leaves fill

var frame: MeshInstance3D
var leaves: Array[MeshInstance3D] = []
var chamber: Node3D
var glow: OmniLight3D
var openness := 0.0
var _backs: MeshInstance3D               # what stands behind the shut leaves

static var _split := {}


## Stands in the airlock wall: +Z looks into the hall.
func build(hangar: Hangar) -> void:
	name = "Airlock"
	var parts := _parts()
	frame = _mesh("AirlockDoor", parts["frame"])
	_backs = _mesh("Backs", parts["backs"])
	for side in ["LeafL", "LeafR"]:
		leaves.append(_mesh(side, parts[side]))
	chamber = Node3D.new()
	chamber.name = "Chamber"
	add_child(chamber)
	var g := Hangar.GRID
	for i in 3:
		for j in 2:
			var at := Vector3(-2 * g + 2 * g * i, 0, -0.15 - g - 2 * g * j)
			hangar.module(chamber, Hangar.FLOOR, "FloorTile", at)
			hangar.module(chamber, Hangar.CEILING, "CeilingLight" if i == 1 else "CeilingPanel", at + Vector3(0, Hangar.WALL_H, 0))
	for k in 4:
		var z := -0.15 - g * (k + 0.5)
		hangar.module(chamber, Hangar.WALLS, "WallPanel" if k % 2 == 0 else "WallPanelInset", Vector3(-2.16, 0, z), 90.0)
		hangar.module(chamber, Hangar.WALLS, "WallPanel" if k % 2 == 0 else "WallPanelInset", Vector3(2.16, 0, z), -90.0)
	hangar.module(chamber, Hangar.DOOR, "AirlockDoor", Vector3(0, 0, -0.15 - DEPTH), 0.0, "OuterDoor")
	glow = OmniLight3D.new()
	glow.name = "Glow"
	glow.position = Vector3(0, 2.75, -1.45)
	glow.light_color = Color("ffe6c4")
	glow.omni_range = 5.0
	glow.omni_attenuation = 1.1
	glow.light_specular = 0.3
	chamber.add_child(glow)
	open(0.0)


## 0 shut .. 1 open. First the leaves come free, then they slide.
func open(k: float) -> void:
	openness = clampf(k, 0.0, 1.0)
	var free := smoothstep(0.0, 0.18, openness)
	var way := smoothstep(0.14, 1.0, openness)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		leaves[i].position = Vector3(s * SLIDE * way, 0, -PULL * free)
	chamber.visible = openness > 0.001
	_backs.visible = not chamber.visible
	glow.light_energy = 1.5 * smoothstep(0.0, 0.5, openness)


func _mesh(n: String, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Sorts the triangles of the baked door into frame, two leaves and the plates
## that close it from behind. Vertices, UVs and the material stay as they are.
static func _parts() -> Dictionary:
	if not _split.is_empty():
		return _split
	var whole := GlbModels.meshes(Hangar.DOOR)["AirlockDoor"] as Mesh
	var arrays := whole.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var lists := {"frame": PackedInt32Array(), "LeafL": PackedInt32Array(), "LeafR": PackedInt32Array(), "backs": PackedInt32Array()}
	for t in range(0, index.size(), 3):
		var a := v[index[t]]
		var b := v[index[t + 1]]
		var c := v[index[t + 2]]
		var lo := a.min(b).min(c)
		var hi := a.max(b).max(c)
		var to := "frame"
		if hi.z < -0.035 and maxf(-lo.x, hi.x) > 1.70 and (hi.x - lo.x > 3.0 or hi.y - lo.y > 2.0):
			to = "backs"
		elif lo.x > -LEAF.x and hi.x < LEAF.x and lo.y > 0.009 and hi.y < LEAF.y and hi.x - lo.x < 1.72:
			to = "LeafL" if a.x + b.x + c.x < 0.0 else "LeafR"
		for i in 3:
			lists[to].append(index[t + i])
	for k in lists:
		var m := ArrayMesh.new()
		var part := arrays.duplicate()
		part[Mesh.ARRAY_INDEX] = lists[k]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part)
		m.surface_set_material(0, whole.surface_get_material(0))
		_split[k] = m
	return _split
