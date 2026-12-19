class_name GeodeModels
extends RefCounted
## The Blender-made models of the bench (Paket 1): the four geode shells (two
## halves each), the eight minerals and the flying rock chips. They come in as
## .glb files with baked, embedded PBR textures (tools/blender/build_*.py);
## this helper loads them once, keeps their imported materials untouched
## (only the approved specular and anisotropic filtering are set on them) and
## reads the shell geometry the bench uses for aiming, marks and resting.

const SHELL_PATH := "res://assets/models/geodes/%s.glb"
const MINERAL_PATH := "res://assets/models/minerals/%s.glb"
const CHIP_PATH := "res://assets/models/chips/rock_chips.glb"
const SHELL_R0 := 0.063          # outer radius the shells are modelled at (build_geodes.py R0)
const MINERAL_R0 := 0.04         # horizontal radius the minerals are modelled at (build_minerals.py)
const CHIP_R0 := 0.01            # chip size the chips are modelled at (build_minerals.py)
const UPPER := "UpperHalf"
const LOWER := "LowerHalf"

static var _models := {}         # path -> {node name: Mesh}
static var _shell_geo := {}      # shell id -> {"outer": tris, "inner": tris} at SHELL_R0
static var _tinted := {}         # chip colour -> material


## Meshes of a .glb by node name, loaded once.
static func meshes(path: String) -> Dictionary:
	if _models.has(path):
		return _models[path]
	var out := {}
	var scene := load(path) as PackedScene
	if scene == null:
		push_error("missing model %s" % path)
		_models[path] = out
		return out
	var root := scene.instantiate()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		_prepare(mi.mesh)
		out[String(mi.name)] = mi.mesh
	root.free()
	_models[path] = out
	return out


## The imported material stays as baked; only what the glTF importer drops is
## set: the approved specular (material extra "jk_specular") and anisotropic
## mipmapped filtering for sharp veins at grazing angles.
static func _prepare(mesh: Mesh) -> void:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m == null or m.has_meta("jk_ready"):
			continue
		var extras: Dictionary = m.get_meta("extras", {})
		if extras.has("jk_specular"):
			m.metallic_specular = float(extras["jk_specular"])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.set_meta("jk_ready", true)


## Mean of the baked roughness map of a material (0.88 for a shell, ~0.2 for a crystal).
static func rough_mean(m: BaseMaterial3D) -> float:
	var extras: Dictionary = m.get_meta("extras", {})
	return float(extras.get("jk_rough_mean", 0.5))


static func shell_mesh(shell_id: String, half: String) -> Mesh:
	return meshes(SHELL_PATH % shell_id).get(half)


## A shell half as a MeshInstance3D named "Shell", scaled to `radius`.
static func shell_half(shell_id: String, half: String, radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Shell"
	mi.mesh = shell_mesh(shell_id, half)
	mi.scale = Vector3.ONE * (radius / SHELL_R0)
	mi.set_meta("part", half)
	return mi


## Shell geometry at `radius`, in geode space (centre of the equator):
## "outer": outside-facing triangles of both halves (aiming, marks, cracks),
## "inner": the lower half's hollow (resting the stone).
static func shell_geometry(shell_id: String, radius: float) -> Dictionary:
	if not _shell_geo.has(shell_id):
		var outer := PackedVector3Array()
		var inner := PackedVector3Array()
		for half in [LOWER, UPPER]:
			var mesh := shell_mesh(shell_id, half)
			if mesh == null:
				continue
			var tris := _triangles(mesh)
			# winding of the imported mesh: the lowest triangle of the lower half faces down
			var sign := 1.0
			if half == LOWER:
				var low := 0
				for t in range(0, tris.size(), 3):
					if tris[t].y + tris[t + 1].y + tris[t + 2].y < tris[low].y + tris[low + 1].y + tris[low + 2].y:
						low = t
				sign = -1.0 if _normal(tris, low).y > 0.0 else 1.0
				_shell_geo[shell_id + "_sign"] = sign
			else:
				sign = _shell_geo.get(shell_id + "_sign", 1.0)
			for t in range(0, tris.size(), 3):
				var c := (tris[t] + tris[t + 1] + tris[t + 2]) / 3.0
				var facing := (_normal(tris, t) * sign).dot(c.normalized())
				if facing > 0.2:
					outer.append_array([tris[t], tris[t + 1], tris[t + 2]])
				elif facing < -0.2 and half == LOWER and c.y < -0.0004:
					inner.append_array([tris[t], tris[t + 1], tris[t + 2]])
		_shell_geo[shell_id] = {"outer": outer, "inner": inner}
	var base: Dictionary = _shell_geo[shell_id]
	var k := radius / SHELL_R0
	return {"outer": _scaled(base["outer"], k), "inner": _scaled(base["inner"], k)}


static func _triangles(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			out.append_array(verts)
		else:
			for i in idx:
				out.append(verts[i])
	return out


static func _normal(tris: PackedVector3Array, t: int) -> Vector3:
	return (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t]).normalized()


static func _scaled(tris: PackedVector3Array, k: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(tris.size())
	for i in tris.size():
		out[i] = tris[i] * k
	return out


## Nearest hit of a ray on shell triangles (MeshKit.ray_tris). A ray running
## exactly along a shared edge can slip between the two triangles and meet the
## far side instead, so the ray is cast a few times, nudged by 0.02 mm, and
## the nearest hit wins.
static func shell_ray(tris: PackedVector3Array, from: Vector3, dir: Vector3) -> Dictionary:
	var dn := dir.normalized()
	var side := dn.cross(Vector3.UP if absf(dn.y) < 0.9 else Vector3.RIGHT).normalized()
	var best := {}
	for nudge in [Vector3.ZERO, side * 0.00002, side.cross(dn) * 0.00002, -side * 0.00002]:
		var hit := MeshKit.ray_tris(tris, from + nudge, dir)
		if not hit.is_empty() and (best.is_empty() or hit["distance"] < best["distance"]):
			best = hit
	return best


## Outer rim of the closed shell around the seam (geode space): per azimuth the
## widest point of the shell within a few millimetres of the equator, so seam
## bands and crack lips sit on the outside of the cut lip.
static func rim_points(outer: PackedVector3Array, radius: float, count := 36) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for j in count:
		var a := TAU * float(j) / count
		var flat := Vector3(cos(a), 0.0, sin(a))
		var best := 0.0
		for el in [-0.07, -0.035, 0.035, 0.07]:
			var dir := (flat * cos(el) + Vector3.UP * sin(el)).normalized()
			var hit := shell_ray(outer, dir * radius * 2.0, -dir)
			if not hit.is_empty():
				var p: Vector3 = hit["point"]
				best = maxf(best, Vector2(p.x, p.z).length())
		pts.append(flat * (best if best > 0.0 else radius))
	return pts


## A mineral model as a MeshInstance3D named "Stone", about `size` metres in
## radius, its base at y = 0.
static func mineral_stone(id: StringName, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Stone"
	var m := meshes(MINERAL_PATH % id)
	mi.mesh = m.get(String(id), m.values()[0] if not m.is_empty() else null)
	mi.scale = Vector3.ONE * (size / MINERAL_R0)
	return mi


## One of the Blender rock chips, sized `size`, tinted `col` (a duplicated
## material per colour; the baked texture stays).
static func chip(variant: int, size: float, col: Color) -> MeshInstance3D:
	var m := meshes(CHIP_PATH)
	var keys := m.keys()
	keys.sort()
	var mi := MeshInstance3D.new()
	mi.name = "Chip"
	if keys.is_empty():
		return mi
	var mesh: Mesh = m[keys[posmod(variant, keys.size())]]
	mi.mesh = mesh
	mi.scale = Vector3.ONE * (size / CHIP_R0)
	var key := col.to_html(false)
	if not _tinted.has(key):
		var base := mesh.surface_get_material(0) as BaseMaterial3D
		var t := base.duplicate() as BaseMaterial3D
		t.albedo_color = col
		_tinted[key] = t
	mi.set_surface_override_material(0, _tinted[key])
	return mi
