class_name MeshKit
extends RefCounted
## Small mesh helpers for what the running game draws itself (crack lines,
## marks, chips) and for seating props: rays and heights on triangles, bounds.
## Godot treats clockwise winding as the front face; _poly() orders every face so.


## Adds one flat convex polygon (fan) whose normal points along `outward`.
static func _poly(st: SurfaceTool, pts: Array, col: Color, outward: Vector3) -> void:
	for i in range(1, pts.size() - 1):
		var a: Vector3 = pts[0]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var g := (b - a).cross(c - a)
		if g.length_squared() < 1e-14:
			continue
		if g.dot(outward) > 0.0:
			var tmp := b
			b = c
			c = tmp
			g = -g
		var n := -g.normalized()
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)


static func _tint(col: Color, k: float) -> Color:
	return Color(clampf(col.r * k, 0, 1), clampf(col.g * k, 0, 1), clampf(col.b * k, 0, 1), col.a)


## Nearest hit of a ray on the triangles `tris`: {"point", "normal" (facing the
## ray's origin), "distance"}, or an empty dictionary.
static func ray_tris(tris: PackedVector3Array, from: Vector3, dir: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, a, b, c)
		if hit == null:
			continue
		var d := (hit as Vector3).distance_to(from)
		if d < best_d:
			var n := (b - a).cross(c - a)
			if n.length_squared() < 1e-14:
				continue
			n = n.normalized()
			if n.dot(dir) > 0.0:
				n = -n
			best_d = d
			best = {"point": hit, "normal": n, "distance": d}
	return best


## Height of the surface `tris` straight below/above (x, z); -INF if the
## vertical line misses it. For a bowl this is the floor under that point.
static func height_on(tris: PackedVector3Array, x: float, z: float) -> float:
	var best := -INF
	var p := Vector2(x, z)
	for t in range(0, tris.size(), 3):
		var a := tris[t]
		var b := tris[t + 1]
		var c := tris[t + 2]
		var a2 := Vector2(a.x, a.z)
		var v0 := Vector2(b.x, b.z) - a2
		var v1 := Vector2(c.x, c.z) - a2
		var v2 := p - a2
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-12:
			continue
		var u := (v2.x * v1.y - v1.x * v2.y) / den
		var v := (v0.x * v2.y - v2.x * v0.y) / den
		if u < -1e-6 or v < -1e-6 or u + v > 1.0 + 1e-6:
			continue
		best = maxf(best, a.y + u * (b.y - a.y) + v * (c.y - a.y))
	return best


## A search tree over triangles, for surfaces that are asked many times (shell
## hits, seating stones): ray_tree() and height_tree() give the same answers as
## ray_tris() and height_on(), about 30 times faster. The tree is built in
## millimetres: in metres the engine's ray test takes the shells' tiny
## triangles for empty ones and skips them.
const TREE_SCALE := 1000.0


static func tree(tris: PackedVector3Array) -> TriangleMesh:
	var t := TriangleMesh.new()
	if not tris.is_empty():
		t.create_from_faces(Transform3D(Basis.from_scale(Vector3.ONE * TREE_SCALE), Vector3.ZERO) * tris)
	return t


static func ray_tree(t: TriangleMesh, from: Vector3, dir: Vector3) -> Dictionary:
	var hit := t.intersect_ray(from * TREE_SCALE, dir)
	if hit.is_empty():
		return {}
	var p: Vector3 = hit["position"] / TREE_SCALE
	var n: Vector3 = hit["normal"]
	return {"point": p, "normal": -n if n.dot(dir) > 0.0 else n, "distance": p.distance_to(from)}


## Height of the surface at (x, z), -INF beside it. A line exactly through a
## shared edge can slip between two triangles, so it is tried a hair aside too.
static func height_tree(t: TriangleMesh, x: float, z: float) -> float:
	for off in [Vector2.ZERO, Vector2(0.00002, 0.00001), Vector2(-0.00002, -0.00001)]:
		var hit := t.intersect_ray(Vector3(x + off.x, 1.0, z + off.y) * TREE_SCALE, Vector3.DOWN)
		if not hit.is_empty():
			return (hit["position"] as Vector3).y / TREE_SCALE
	return -INF


## The underside at (x, z): the lowest height of the surface there, INF beside it.
static func under_tree(t: TriangleMesh, x: float, z: float) -> float:
	for off in [Vector2.ZERO, Vector2(0.00002, 0.00001), Vector2(-0.00002, -0.00001)]:
		var hit := t.intersect_ray(Vector3(x + off.x, -1.0, z + off.y) * TREE_SCALE, Vector3.UP)
		if not hit.is_empty():
			return (hit["position"] as Vector3).y / TREE_SCALE
	return INF


## Basis whose Y axis points along `axis`.
static func basis_y(axis: Vector3) -> Basis:
	var y := axis.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x := y.cross(ref).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)


static func add_mesh(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, node_name := "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	return mi


static var _corners := {}                # model -> its vertices


## Every vertex of a mesh. A model from a file is read back from the graphics
## card once and kept: that reading stops the picture for a moment.
static func corners(mesh: Mesh) -> PackedVector3Array:
	if _corners.has(mesh):
		return _corners[mesh]
	var out := PackedVector3Array()
	for s in mesh.get_surface_count():
		out.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	if mesh.resource_path != "":
		_corners[mesh] = out
	return out


## Lowest Y of every visible mesh vertex under `node`, measured in the space of
## node's parent (bolts excluded). Walks local transforms, so it also works
## before the node enters the scene tree.
static func lowest_y(node: Node3D) -> float:
	var best := INF
	var stack: Array = [[node, node.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		for ch in n.get_children():
			if ch is Node3D:
				stack.append([ch, xf * (ch as Node3D).transform])
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var y := Vector4(xf.basis.x.y, xf.basis.y.y, xf.basis.z.y, xf.origin.y)
		for v in corners(mi.mesh):
			best = minf(best, v.x * y.x + v.y * y.y + v.z * y.z + y.w)
	return best


## Every visible mesh vertex under `node`, in the space of node's parent.
static func points(node: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var stack: Array = [[node, node.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var xf: Transform3D = item[1]
		for ch in n.get_children():
			if ch is Node3D:
				stack.append([ch, xf * (ch as Node3D).transform])
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		out.append_array(xf * corners(mi.mesh))
	return out


## Moves `node` vertically so its lowest vertex sits exactly at height `y`
## (in the parent's space).
static func rest_on(node: Node3D, y: float) -> void:
	var low := lowest_y(node)
	if is_finite(low):
		node.position.y += y - low
