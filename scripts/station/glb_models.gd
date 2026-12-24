class_name GlbModels
extends RefCounted
## Loads the Blender-made .glb models (tools/blender/build_*.py) once and keeps
## their imported, baked PBR materials untouched. It sets only what the glTF
## importer drops:
##   - the approved specular (material extra "jk_specular" -> metallic_specular);
##   - anisotropic mipmapped filtering, so veins, grids and print stay sharp at
##     grazing angles.
## Shared by the geodes and minerals (GeodeModels) and the bench, its tools,
## the lamp, the sorting tray and the crack guide poster (BenchProps, Workbench,
## RoomParts).

static var _models := {}         # path -> {mesh node name: Mesh}


## Meshes of a .glb by node name, loaded and prepared once.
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
		prepare(mi.mesh)
		out[String(mi.name)] = mi.mesh
	root.free()
	_models[path] = out
	return out


## The material stays as baked; only the specular extra and the filter are set.
static func prepare(mesh: Mesh) -> void:
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m == null or m.has_meta("jk_ready"):
			continue
		var extras: Dictionary = m.get_meta("extras", {})
		if extras.has("jk_specular"):
			m.metallic_specular = float(extras["jk_specular"])
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.set_meta("jk_ready", true)


## One mesh of a model as a MeshInstance3D called `node_name` (default: the
## mesh's own name). The model's vertices are already in its own space (base
## centre at the origin), so the instance needs no offset.
static func mesh_instance(path: String, mesh_name: String, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name if node_name != "" else mesh_name
	mi.mesh = meshes(path).get(mesh_name)
	if mi.mesh == null:
		push_error("%s has no mesh %s" % [path, mesh_name])
	return mi


## A copy of a model's mesh for a live picture: instead of its baked texture's
## places it carries the picture flat over `area` (x to the right, y up) of the
## surface that `flat` turns into the xy plane.
static func with_picture(mesh: Mesh, flat: Transform3D, area: Rect2) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in uv.size():
			var p: Vector3 = flat * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
			uv[i] = Vector2((p.x - area.position.x) / area.size.x, 1.0 - (p.y - area.position.y) / area.size.y)
		a[Mesh.ARRAY_TEX_UV] = uv
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## The faces of surface `s` that lie wholly in `box`, both the box and the new
## mesh in the space of `frame` (given in mesh space). Keeps the baked material.
## `whole`: nothing of a part the box only cuts into, it would leave splinters,
## and a side that is open because it lay against something else is closed.
static func piece(mesh: Mesh, s: int, frame: Transform3D, box: AABB, whole := false) -> ArrayMesh:
	var a := mesh.surface_get_arrays(s)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tan4: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var to := frame.affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var part := parts(at, index) if whole else PackedInt32Array()
	var split := {}
	var rim := {}                              # place|place -> the two vertices of an edge with one face
	for i in (index if whole else PackedInt32Array()):
		if not box.has_point(to * at[i]):
			split[part[i]] = true
	for t in range(0, index.size(), 3):
		if whole and split.has(part[index[t]]):
			continue
		if not (box.has_point(to * at[index[t]]) and box.has_point(to * at[index[t + 1]]) and box.has_point(to * at[index[t + 2]])):
			continue
		for k in 3:
			var i := index[t + k]
			var side := to.basis * Vector3(tan4[i * 4], tan4[i * 4 + 1], tan4[i * 4 + 2])
			st.set_normal(to.basis * normal[i])
			st.set_uv(uv[i])
			st.set_tangent(Plane(side.x, side.y, side.z, tan4[i * 4 + 3]))
			st.add_vertex(to * at[i])
			if whole:
				var j := index[t + (k + 1) % 3]
				var here := (at[i] * 20000.0).round()
				var there := (at[j] * 20000.0).round()
				if not rim.erase([there, here]):
					rim[[here, there]] = [i, j]
	if not rim.is_empty():
		_close(st, rim.values(), at, uv, to)
	st.index()
	st.set_material(mesh.surface_get_material(s))
	return st.commit()


## Faces from an open rim to its middle, in the colour the rim has there.
static func _close(st: SurfaceTool, rim: Array, at: PackedVector3Array, uv: PackedVector2Array, to: Transform3D) -> void:
	var middle := Vector3.ZERO
	for e: Array in rim:
		middle += to * at[e[0]] / rim.size()
	for e: Array in rim:
		var a := to * at[e[0]]
		var b := to * at[e[1]]
		var out := (a - b).cross(middle - b).normalized()       # faces turn clockwise
		var along := (a - b).normalized()
		for v: Vector3 in [b, a, middle]:
			st.set_normal(-out)
			st.set_uv(uv[e[0]])
			st.set_tangent(Plane(along.x, along.y, along.z, 1.0))
			st.add_vertex(v)


## For each vertex the number of the connected part it belongs to; vertices in
## the same place count as one.
static func parts(at: PackedVector3Array, index: PackedInt32Array) -> PackedInt32Array:
	var place := {}
	var up := PackedInt32Array()
	up.resize(at.size())
	for i in at.size():
		var key := (at[i] * 20000.0).round()
		up[i] = place.get_or_add(key, i)
	for t in range(0, index.size(), 3):
		var a: int = _top(up, index[t])
		for k in [1, 2]:
			var b: int = _top(up, index[t + k])
			var low := mini(a, b)
			up[a] = low
			up[b] = low
			a = low
	var out := PackedInt32Array()
	out.resize(at.size())
	for i in at.size():
		out[i] = _top(up, i)
	return out


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i


## A copy of a model's mesh without what lies over `plane` (mesh space). The
## cut edge stays open: use it where nobody can look at it.
static func cut(mesh: Mesh, plane: Plane) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var tan4: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for t in range(0, index.size(), 3):
			var face := []                                  # [corner a, corner b, share of b]
			for k in 3:
				var i := index[t + k]
				var j := index[t + (k + 1) % 3]
				var di := plane.distance_to(at[i])
				var dj := plane.distance_to(at[j])
				if di <= 0.0:
					face.append([i, i, 0.0])
				if (di <= 0.0) != (dj <= 0.0):
					face.append([i, j, di / (di - dj)])
			for k in range(1, face.size() - 1):
				for c: Array in [face[0], face[k], face[k + 1]]:
					var i: int = c[0]
					var j: int = c[1]
					st.set_normal(normal[i].lerp(normal[j], c[2]).normalized())
					st.set_uv(uv[i].lerp(uv[j], c[2]))
					st.set_tangent(Plane(tan4[i * 4], tan4[i * 4 + 1], tan4[i * 4 + 2], tan4[i * 4 + 3]))
					st.add_vertex(at[i].lerp(at[j], c[2]))
		st.index()
		st.set_material(mesh.surface_get_material(s))
		st.commit(out)
	return out


## Every mesh of a model, added to `parent` under its own name (sorted).
static func add_all(parent: Node3D, path: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var names := meshes(path).keys()
	names.sort()
	for n in names:
		var mi := mesh_instance(path, n)
		parent.add_child(mi)
		out.append(mi)
	return out
