class_name MeshKit
extends RefCounted
## Procedural low-to-mid-poly building blocks: chamfered boxes, faceted rocks,
## geode halves, crystals, batched bolts, and helpers to seat props on surfaces.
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


## Box with flat 45-degree chamfers on every edge and small corner facets.
## Chamfer faces get a lighter tint so edges catch light like worn plastic.
static func chamfer_box(size: Vector3, chamfer: float, col: Color, edge_tint := 1.08) -> ArrayMesh:
	var h := size * 0.5
	var c := minf(chamfer, minf(h.x, minf(h.y, h.z)) * 0.9)
	var edge_col := _tint(col, edge_tint)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pt := func(s: Vector3, axis: int) -> Vector3:
		var p := Vector3(s.x * (h.x - c), s.y * (h.y - c), s.z * (h.z - c))
		p[axis] = s[axis] * h[axis]
		return p
	var cyc := [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]
	# 6 main faces
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var pts := []
			for q in cyc:
				var s := Vector3.ZERO
				s[axis] = sgn
				s[u] = q.x
				s[v] = q.y
				pts.append(pt.call(s, axis))
			var out := Vector3.ZERO
			out[axis] = sgn
			_poly(st, pts, col, out)
	# 12 edge chamfers
	for a3 in 3:
		var a1 := (a3 + 1) % 3
		var a2 := (a3 + 2) % 3
		for s1 in [-1.0, 1.0]:
			for s2 in [-1.0, 1.0]:
				var sp := Vector3.ZERO
				sp[a1] = s1
				sp[a2] = s2
				sp[a3] = 1.0
				var sm := sp
				sm[a3] = -1.0
				var pts := [pt.call(sp, a1), pt.call(sm, a1), pt.call(sm, a2), pt.call(sp, a2)]
				var out := Vector3.ZERO
				out[a1] = s1
				out[a2] = s2
				_poly(st, pts, edge_col, out)
	# 8 corner facets
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				_poly(st, [pt.call(s, 0), pt.call(s, 1), pt.call(s, 2)], edge_col, s)
	return st.commit()


## Chunky faceted rock (flat shaded), slightly squashed so it sits on a surface.
static func faceted_rock(radius: float, seed_value: int, col: Color, squash := 0.8, n_lat := 5, n_lon := 8, roughness_amt := 0.2) -> ArrayMesh:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rows := []
	for i in n_lat + 1:
		var th := -PI / 2.0 + PI * float(i) / n_lat
		var row := []
		for j in n_lon:
			var ph := TAU * (float(j) + (0.5 if i % 2 == 1 else 0.0)) / n_lon
			var d := Vector3(cos(th) * cos(ph), sin(th), cos(th) * sin(ph))
			var k := 1.0 + roughness_amt * noise.get_noise_3dv(d)
			row.append(Vector3(d.x * k, d.y * k * squash, d.z * k) * radius)
		rows.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n_lat:
		for j in n_lon:
			var j2 := (j + 1) % n_lon
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i][j2]
			var c: Vector3 = rows[i + 1][j]
			var d: Vector3 = rows[i + 1][j2]
			_poly(st, [a, b, c], _tint(col, rng.randf_range(0.93, 1.06)), (a + b + c) / 3.0)
			_poly(st, [b, d, c], _tint(col, rng.randf_range(0.93, 1.06)), (b + c + d) / 3.0)
	return st.commit()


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


## A chamfered box in one call.
static func add_box(parent: Node, size: Vector3, pos: Vector3, col: Color, mat: Material, chamfer := 0.01, node_name := "") -> MeshInstance3D:
	return add_mesh(parent, chamfer_box(size, chamfer, col), mat, pos, node_name)


static func cylinder(r_top: float, r_bottom: float, height: float, segments := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = height
	c.radial_segments = segments
	c.rings = 1
	return c


## Chamfered bar spanning from a to b (lamp arms, brackets, wrench shafts).
static func add_bar(parent: Node, a: Vector3, b: Vector3, width: float, thick: float, col: Color, mat: Material) -> MeshInstance3D:
	var mi := add_mesh(parent, chamfer_box(Vector3(width, a.distance_to(b), thick), minf(width, thick) * 0.25, col), mat)
	mi.transform = Transform3D(basis_y(b - a), (a + b) * 0.5)
	return mi


## All bolts of one part in a single draw call: low-poly hex heads.
## Each entry of `spots` is [position, normal] in the parent's space.
static func add_bolts(parent: Node, spots: Array, radius := 0.008, height := 0.006, col := StationMats.CHARCOAL) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cylinder(radius * 0.85, radius, height, 6)
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector3 = spots[i][0]
		var n: Vector3 = spots[i][1]
		mm.set_instance_transform(i, Transform3D(basis_y(n), p + n.normalized() * height * 0.5))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Bolts"
	mmi.multimesh = mm
	mmi.material_override = StationMats.solid(col, 0.45, 0.6)
	parent.add_child(mmi)
	return mmi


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
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for v in verts:
				best = minf(best, (xf * v).y)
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
		for s in mi.mesh.get_surface_count():
			for v in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	return out


## Moves `node` vertically so its lowest vertex sits exactly at height `y`
## (in the parent's space).
static func rest_on(node: Node3D, y: float) -> void:
	var low := lowest_y(node)
	if is_finite(low):
		node.position.y += y - low
