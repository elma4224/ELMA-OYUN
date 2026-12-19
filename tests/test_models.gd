extends RefCounted
## Paket 1: the Blender models (.glb) of the bench load with their baked PBR
## materials, the shells split cleanly at the equator, and the bench reads its
## aiming, marks and the stone's seat from the same shell triangles.

const SHELL_TRIS := Vector2i(1500, 2800)
const MINERAL_TRIS := Vector2i(600, 1400)


func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		n += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n


func _baked(m: BaseMaterial3D, size: int, specular: float) -> bool:
	if m == null or m.albedo_texture == null or m.roughness_texture == null or m.normal_texture == null:
		return false
	var ok := m.albedo_texture.get_width() == size and m.normal_texture.get_width() == size
	ok = ok and m.albedo_texture.get_image().has_mipmaps()
	ok = ok and is_equal_approx(m.metallic_specular, specular)
	ok = ok and m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return ok


func test_four_shells_load_as_two_halves_split_at_the_equator() -> bool:
	var ok := true
	for id in GeodeBench.SHELLS:
		var m := GeodeModels.meshes(GeodeModels.SHELL_PATH % id)
		var up := m.get(GeodeModels.UPPER) as Mesh
		var low := m.get(GeodeModels.LOWER) as Mesh
		if up == null or low == null:
			push_error("%s: halves missing (%s)" % [id, m.keys()])
			ok = false
			continue
		var total := _tris(up) + _tris(low)
		ok = ok and total >= SHELL_TRIS.x and total <= SHELL_TRIS.y
		# pivot at the equator centre: the halves meet on y = 0, outer radius ~ R0
		var a := up.get_aabb()
		var b := low.get_aabb()
		ok = ok and absf(a.position.y) < 0.0002 and absf(b.end.y) < 0.0002
		for box in [a, b]:
			ok = ok and absf(box.get_center().x) < 0.006 and absf(box.get_center().z) < 0.006
			ok = ok and box.size.x > GeodeModels.SHELL_R0 * 1.8 and box.size.x < GeodeModels.SHELL_R0 * 2.2
		for mesh in [up, low]:
			ok = ok and _baked(mesh.surface_get_material(0), 1024, 0.26)
		if not ok:
			push_error("%s: shell model off (tris %d, up %s, low %s)" % [id, total, a, b])
	return ok


func test_eight_minerals_and_the_chips_load_with_baked_materials() -> bool:
	var ok := true
	for id in Minerals.ids():
		var stone := GeodeModels.mineral_stone(id, 0.04)
		var mesh := stone.mesh
		if mesh == null:
			push_error("%s: no model" % id)
			stone.free()
			ok = false
			continue
		var n := _tris(mesh)
		ok = ok and n >= MINERAL_TRIS.x and n <= MINERAL_TRIS.y
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			var crystal := String(m.resource_name).ends_with("_crystal")
			var host := String(m.resource_name).ends_with("_host")
			var spec: float = 0.7 if crystal else (0.26 if host else float(m.get_meta("extras", {}).get("jk_specular", -1.0)))
			ok = ok and _baked(m, 512, spec) and stone.material_override == null
		# base on y = 0, about R0 across
		var box := mesh.get_aabb()
		ok = ok and absf(box.position.y) < 0.0005 and maxf(box.size.x, box.size.z) <= GeodeModels.MINERAL_R0 * 2.0 + 0.0005
		if not ok:
			push_error("%s: mineral model off (%d tris, %s)" % [id, n, box])
		stone.free()
	var chips := GeodeModels.meshes(GeodeModels.CHIP_PATH)
	ok = ok and chips.size() == 2
	for k in chips:
		var cm := (chips[k] as Mesh).surface_get_material(0) as BaseMaterial3D
		ok = ok and _baked(cm, 256, 0.26)
	return ok


func test_bench_aims_on_the_glb_shell_and_the_stone_fits_its_hollow() -> bool:
	var ok := true
	var root := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var gb := GeodeBench.new()
	gb.instant = true
	root.add_child(gb)
	for id in GeodeBench.SHELLS:
		var g := gb._new_geode(Vector3.ZERO, 0.0, id)
		gb.active = g
		var r: float = g.get_meta("radius")
		var k := r / GeodeModels.SHELL_R0
		# the shell halves are the model scaled to the geode, no mirror
		var low := g.get_node("Bottom/Shell") as MeshInstance3D
		ok = ok and low.scale.is_equal_approx(Vector3.ONE * k) and g.get_node_or_null("Top/Mirror") == null
		# ray-surface: a ray from outside toward the centre and the bench's ray
		# test both land on the glb's own outer triangles
		for az_el in [GeodeBench.SEAM_SPOT + Vector2(0, 8), GeodeBench.KNOT_SPOT, GeodeBench.VEIN_SPOT, Vector2(40, -30)]:
			var dir := GeodeBench._dir(az_el)
			var sp: Array = gb._surface(g, dir)
			var p: Vector3 = sp[0]
			ok = ok and p.length() > r * 0.85 and p.length() < r * 1.15 and (sp[1] as Vector3).dot(dir) > 0.3
			var from := g.position + dir * r * 3.0
			var hit: Variant = gb._ray_geode(gb._world(from), gb.global_transform.basis * -dir)
			ok = ok and hit != null and (gb._from_world(hit) - g.position).distance_to(p) < 0.0015
			# the outer triangles hold the model: the hit lies on a scaled glb vertex plane
			var tris: PackedVector3Array = g.get_meta("outer")
			var on := MeshKit.ray_tris(tris, dir * r * 3.0, -dir)
			ok = ok and not on.is_empty() and (on["point"] as Vector3).distance_to(p) < 0.0005
		# rim points ring the outside of the cut lip
		var rim: PackedVector3Array = g.get_meta("rim")
		ok = ok and rim.size() >= 24
		for q in rim:
			ok = ok and absf(q.y) < 0.0001 and q.length() > r * 0.85 and q.length() < r * 1.15
		# a stone of stone_size x radius rests on the hollow, inside the rim
		var stone := Minerals.specimen(&"amethyst", r * gb.stone_size, 3)
		g.get_node("Bottom").add_child(stone)
		var inner: PackedVector3Array = g.get_meta("inner")
		gb._rest_in_shell(stone, inner)
		var gap := INF
		for v in MeshKit.points(stone):
			var h := MeshKit.height_on(inner, v.x, v.z)
			if not is_finite(h):
				push_error("%s: stone past the rim" % id)
				ok = false
				break
			gap = minf(gap, v.y - h)
		ok = ok and gap > -0.0005 and gap < 0.002
		g.free()
	root.free()
	return ok


func test_decor_geode_halves_reuse_the_models() -> bool:
	var half := BenchProps.geode_half(0.08, 8, &"quartz")
	var shell := half.get_node("Shell") as MeshInstance3D
	var ok := shell.mesh == GeodeModels.shell_mesh(half.get_meta("shell"), GeodeModels.LOWER)
	var stone := half.get_node("Specimen_quartz/Stone") as MeshInstance3D
	ok = ok and stone.mesh == GeodeModels.mineral_stone(&"quartz", 0.04).mesh
	ok = ok and half.find_children("Crystals", "", true, false).is_empty()
	half.free()
	return ok
