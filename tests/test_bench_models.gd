extends RefCounted
## Paket 2: the workbench, the mat, the lamp, the hand tools, the separate
## sorting tray and the crack guide poster are Blender models (.glb) with baked
## PBR materials. They sit exactly where the old props sat, the tools strike
## every shell without passing through it, the lamp's light hangs inside its
## shade, and the sandstone geode stays whole in the BENCH and WALK views.

const TOL := 0.001
const VIEW := Vector2(1280, 720)   # the game window (project.godot)
const MODELS := {
	"res://assets/models/bench/workbench.glb": {"meshes": ["Body", "Tabletop"], "tex": 1024},
	"res://assets/models/bench/work_mat.glb": {"meshes": ["work_mat"], "tex": 1024},
	"res://assets/models/bench/desk_lamp.glb": {"meshes": ["LampBody", "LampHead"], "tex": 1024},
	"res://assets/models/bench/hammer.glb": {"meshes": ["hammer"], "tex": 512},
	"res://assets/models/bench/chisel.glb": {"meshes": ["chisel"], "tex": 512},
	"res://assets/models/props/sorting_tray.glb": {"meshes": ["sorting_tray"], "tex": 512},
	"res://assets/models/props/crack_guide_poster.glb": {"meshes": ["PosterFace", "PosterStand"], "tex": 0},
}


func _check(cond: bool, what: String) -> bool:
	if not cond:
		push_error(what)
	return cond


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(room)
	room.build()
	room.player.set_physics_process(false)
	return room


## Vertices of every mesh under `node`, in the space of `space` (a node).
func _points(node: Node, space: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var inv := space.global_transform.affine_inverse()
	for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
		var m := mi as MeshInstance3D
		var xf := inv * m.global_transform
		for s in m.mesh.get_surface_count():
			for v in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				out.append(xf * v)
	return out


func _world_aabb(node: Node, room: Node3D) -> AABB:
	var pts := _points(node, room)
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	return box


func test_bench_models_load_with_baked_materials() -> bool:
	var ok := true
	for path in MODELS:
		var want: Dictionary = MODELS[path]
		var m := GlbModels.meshes(path)
		var names := m.keys()
		names.sort()
		ok = _check(names == want["meshes"], "%s meshes %s" % [path, names]) and ok
		for n in names:
			var mat := (m[n] as Mesh).surface_get_material(0) as StandardMaterial3D
			var textured := mat != null and mat.albedo_texture != null and mat.roughness_texture != null and mat.normal_texture != null
			ok = _check(textured, "%s/%s has no baked textures" % [path, n]) and ok
			if not textured:
				continue
			var size: int = want["tex"] if want["tex"] > 0 else (1024 if n == "PosterFace" else 512)
			ok = _check(mat.albedo_texture.get_width() == size and mat.albedo_texture.get_image().has_mipmaps(), "%s/%s texture %d px" % [path, n, mat.albedo_texture.get_width()]) and ok
			ok = _check(mat.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC, "%s/%s filter" % [path, n]) and ok
			var extras: Dictionary = mat.get_meta("extras", {})
			ok = _check(extras.has("jk_specular") and is_equal_approx(mat.metallic_specular, float(extras["jk_specular"])), "%s/%s specular not applied" % [path, n]) and ok
	# in the room: every bench prop wears its own baked material, nothing laid over it,
	# and the old box-built parts are gone
	var room := _room()
	for n in ["Workbench", "WorkMat", "Hammer", "Chisel", "DeskLamp", "SortingTray/Model", "Workbench/CrackGuidePoster"]:
		var node := room.get_node(n)
		for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			var mesh_i := mi as MeshInstance3D
			var mat := mesh_i.mesh.surface_get_material(0) as BaseMaterial3D
			ok = _check(mesh_i.material_override == null and mat != null and mat.albedo_texture != null, "%s/%s is not a baked model part" % [n, mesh_i.name]) and ok
	for old in ["Workbench/ToolRack", "Workbench/Leg", "Workbench/Bumper", "WorkMat/MatGrid", "DeskLamp/Head/Bulb", "Hammer/Head", "Chisel/Blade", "SortingTray/Bumper"]:
		ok = _check(room.get_node_or_null(old) == null, "old generated part still built: %s" % old) and ok
	room.free()
	return ok


func test_props_sit_on_the_bench_and_the_tray_and_poster_stand_alone() -> bool:
	var room := _room()
	var ok := true
	var top := Workbench.TOP_Y
	# mat, tools, lamp, tray and the display geodes rest on the top (or the mat)
	for n in ["WorkMat", "Hammer", "Chisel", "DeskLamp", "SortingTray", "GeodeAmethyst", "GeodeQuartz"]:
		var node := room.get_node(n) as Node3D
		ok = _check(room.supports.has(node), "%s is not a seated prop" % n) and ok
		var want: float = room.supports.get(node, top)
		ok = _check(absf(MeshKit.lowest_y(node) - want) < TOL, "%s rests at %.4f, expected %.4f" % [n, MeshKit.lowest_y(node), want]) and ok
	# the tray is its own prop next to the bench, not part of the bench model
	var tray := room.get_node("SortingTray") as Node3D
	ok = _check(tray.get_parent() == room and not room.bench.is_ancestor_of(tray), "the sorting tray is merged into the bench") and ok
	var specimens := tray.find_children("Specimen_*", "Node3D", false, false)
	ok = _check(specimens.size() == 4, "tray holds %d stones, expected 4" % specimens.size()) and ok
	for sp in specimens:
		var low := MeshKit.lowest_y(sp)
		ok = _check(absf(low - BenchProps.TRAY_FLOOR) < TOL, "%s floats or sinks in the tray (%.4f)" % [sp.name, low]) and ok
	# the poster: part of the bench node, clamped on the left edge. Nothing of it
	# is inside the tabletop slab; inside the edge the clamp's top jaw rests
	# exactly on the top and its lower pad touches the underside.
	var poster := room.poster
	ok = _check(poster.get_parent() == room.bench and is_equal_approx(poster.position.y, top), "poster is not clamped to the bench") and ok
	var edge := -(Workbench.WIDTH - 0.02) / 2.0
	var under := top - Workbench.TOP_THICK
	var lowest_above := INF
	var highest_below := -INF
	var buried := 0
	for p in _points(poster, room.bench):
		if p.x > edge + 0.0005:
			if p.y > under + TOL and p.y < top - TOL:
				buried += 1
			elif p.y >= top - TOL:
				lowest_above = minf(lowest_above, p.y)
			else:
				highest_below = maxf(highest_below, p.y)
	ok = _check(buried == 0, "%d poster vertices inside the tabletop" % buried) and ok
	ok = _check(absf(lowest_above - top) < TOL and absf(highest_below - under) < TOL, "poster clamp loose: jaw %.4f, pad %.4f" % [lowest_above, highest_below]) and ok
	# seen from the BENCH camera it covers none of the work: mat, display
	# geodes, tray and the geode being cracked
	var cam := _camera(room, WorkshopRoom.BENCH_VIEW[0], WorkshopRoom.BENCH_VIEW[1], WorkshopRoom.BENCH_VIEW[2])
	var face := _screen_rect(cam, poster.get_node("PosterFace"))
	var view := Rect2(Vector2.ZERO, VIEW)
	ok = _check(view.encloses(face) and face.size.x > 0.08 * view.size.x and face.size.y > 0.2 * view.size.y, "poster is not readable in the BENCH view: %s in %s" % [face, view]) and ok
	var board := _screen_rect(cam, poster)
	for n in ["WorkMat", "GeodeAmethyst", "GeodeQuartz", "SortingTray"]:
		ok = _check(_hidden_by(cam, poster, room.get_node(n), board) == 0, "poster covers %s" % n) and ok
	ok = _check(_hidden_by(cam, poster, room.geode_bench.active, board) == 0, "poster covers the geode") and ok
	room.free()
	return ok


func _camera(room: Node3D, pos: Vector3, at: Vector3, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	room.add_child(cam)
	cam.fov = fov
	cam.look_at_from_position(pos, at)
	return cam


## How many vertices of `target` the `blocker` hides from the camera.
func _hidden_by(cam: Camera3D, blocker: Node, target: Node, blocker_rect: Rect2) -> int:
	if not blocker_rect.intersects(_screen_rect(cam, target)):
		return 0
	var tris := PackedVector3Array()
	var space := cam.get_parent() as Node3D
	for mi in blocker.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var xf := space.global_transform.affine_inverse() * m.global_transform
		var arr := m.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in arr[Mesh.ARRAY_INDEX]:
			tris.append(xf * vs[i])
	var eye := cam.position
	var hidden := 0
	var pts := _points(target, space)
	for k in range(0, pts.size(), maxi(1, pts.size() / 120)):
		var to := pts[k] - eye
		var hit := MeshKit.ray_tris(tris, eye, to.normalized())
		if not hit.is_empty() and float(hit["distance"]) < to.length() - 0.002:
			hidden += 1
	return hidden


## Screen position (pixels of the 1280 x 720 game window) of a room-space point.
func _proj(cam: Camera3D, p: Vector3) -> Vector2:
	var q := cam.transform.affine_inverse() * p
	var f := 1.0 / tan(deg_to_rad(cam.fov) / 2.0)
	var ndc := Vector2(q.x * f / (VIEW.x / VIEW.y), q.y * f) / maxf(-q.z, 0.001)
	return Vector2((ndc.x + 1.0) * 0.5 * VIEW.x, (1.0 - ndc.y) * 0.5 * VIEW.y)


func _screen_rect(cam: Camera3D, node: Node) -> Rect2:
	var pts := _points(node, cam.get_parent() as Node3D)
	var r := Rect2(_proj(cam, pts[0]), Vector2.ZERO)
	for p in pts:
		r = r.expand(_proj(cam, p))
	return r


## Every vertex of `node` stays outside the active geode's shell (deeper than
## `allow` metres counts as passing through it).
func _clear_of_shell(gb: GeodeBench, node: Node3D, xf: Transform3D, allow: float, what: String) -> bool:
	var g := gb.active
	var tree: TriangleMesh = g.get_meta("outer_tree")
	var reach := 0.0                       # a point farther out than the shell's farthest corner is outside
	for v in g.get_meta("outer"):
		reach = maxf(reach, (v as Vector3).length())
	var saved := node.transform
	node.transform = xf
	var worst := 0.0
	var inv := g.transform.affine_inverse()
	for p in _points(node, gb):
		var q := inv * p
		var d := q.length()
		if d < 0.0001 or d > reach:
			continue
		var hit := GeodeModels.shell_ray(tree, Vector3.ZERO, q / d)
		if hit.is_empty():
			continue
		worst = maxf(worst, float(hit["distance"]) - d)
	node.transform = saved
	return _check(worst <= allow, "%s passes %.1f mm into the shell" % [what, worst * 1000.0])


func test_hammer_and_chisel_strike_every_shell_without_passing_through() -> bool:
	var room := _room()
	var gb := room.geode_bench
	var ok := true
	for id in GeodeBench.SHELLS:
		gb.set_active_shell(id)
		var g := gb.active
		var dirs := [gb.sweet_dir(), gb._miss_dir(), Vector3(0, 1, 0.08).normalized()]
		for az in [-60.0, -25.0, 0.0, 30.0, 60.0]:
			for el in [5.0, 30.0, 55.0]:
				dirs.append(GeodeBench._dir(Vector2(az, el)))
		for d in dirs:
			var surf := gb._surface(g, d)
			var plan := gb.plan(g, {"dir": d, "p": surf[0], "n": surf[1]})
			var tip: Vector3 = (plan["hold"] as Transform3D) * GeodeBench.CHISEL_TIP
			ok = _check(tip.distance_to(plan["contact"]) < 0.008, "%s: chisel tip %.1f mm off the struck point" % [id, tip.distance_to(plan["contact"]) * 1000.0]) and ok
			ok = _clear_of_shell(gb, gb.chisel, plan["hold"], 0.0025, "%s chisel (dir %s)" % [id, d]) and ok
			for deg: float in [0.0, SplitWork.LOW_DEG, SplitWork.HIGH_DEG]:
				var pose := GeodeBench.swung(plan, deg)
				ok = _clear_of_shell(gb, gb.hammer, pose, 0.0, "%s hammer raised %d (dir %s)" % [id, deg, d]) and ok
				ok = _check((pose * GeodeBench.HAMMER_FACE).y > gb.surface_y, "%s: the hammer dips into the mat (dir %s)" % [id, d]) and ok
			# the hammer face meets the chisel butt
			var face: Vector3 = (plan["strike"] as Transform3D) * GeodeBench.HAMMER_FACE
			var butt: Vector3 = (plan["hold"] as Transform3D) * GeodeBench.CHISEL_BUTT
			ok = _check(face.distance_to(butt) < 0.004, "%s: hammer misses the chisel butt" % id) and ok
	room.free()
	return ok


func test_lamp_light_hangs_inside_the_new_shade() -> bool:
	var room := _room()
	var lamp := room.get_node("DeskLamp") as Node3D
	var head := lamp.get_node("Head") as Node3D
	var light := head.get_node("LampLight") as SpotLight3D
	var ok := true
	# the shade and the bulb from the model itself, in head space
	var mouth := INF
	var cap := -INF
	var bulb_low := INF
	for p in _points(lamp.get_node("LampHead"), head):
		var r := Vector2(p.x, p.z).length()
		if r > 0.085:
			mouth = minf(mouth, p.y)
			cap = maxf(cap, p.y)
		elif r < 0.02 and p.y < -0.1:
			bulb_low = minf(bulb_low, p.y)
	var lp := light.position
	ok = _check(Vector2(lp.x, lp.z).length() < 0.002, "lamp light off the shade axis") and ok
	ok = _check(lp.y > mouth + 0.005 and lp.y < bulb_low, "lamp light %.3f not inside the shade (mouth %.3f, bulb %.3f)" % [lp.y, mouth, bulb_low]) and ok
	ok = _check(light.global_basis.z.y > 0.9, "lamp light does not point down at the mat") and ok
	ok = _check((lamp.get_node("LampHead") as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the shade shadows its own light") and ok
	# the pool still lands on the mat
	var down := -light.global_basis.z
	var t := (Workbench.TOP_Y - light.global_position.y) / down.y
	var spot := light.global_position + down * t
	var mat := room.get_node("WorkMat") as Node3D
	ok = _check(absf(spot.x - mat.position.x) < 0.36 and absf(spot.z - mat.position.z) < 0.22, "lamp no longer lights the mat (%s)" % spot) and ok
	room.free()
	return ok


func test_sandstone_geode_stays_whole_in_bench_and_walk_views() -> bool:
	var room := _room()
	var gb := room.geode_bench
	gb.set_active_shell("kumtasi_kehribar")
	var g := gb.active
	var low := MeshKit.lowest_y(g) - (Workbench.TOP_Y + BenchProps.MAT_THICK)
	var ok := _check(low > GeodeBench.PLATE_TOP - TOL and low < GeodeBench.RING_TOP, "sandstone geode floats over the turntable or sinks into it")
	var pts := _points(g, room)
	# no other prop pokes into its bounds
	var box := _world_aabb(g, room).grow(0.002)
	var others := {}
	for n in ["DeskLamp", "Hammer", "Chisel", "SortingTray", "GeodeAmethyst", "GeodeQuartz", "Workbench/CrackGuidePoster"]:
		others[n] = room.get_node(n)
	for i in gb.queue.size():
		others["waiting geode %d" % i] = gb.queue[i]
	for n in others:
		var inside := 0
		for v in _points(others[n], room):
			if box.has_point(v):
				inside += 1
		ok = _check(inside == 0, "sandstone geode overlaps %s (%d points)" % [n, inside]) and ok
	# nothing of it is cut by the near plane or out of view: BENCH camera, and the
	# player's eyes at the bench in WALK
	var bench_cam := _camera(room, WorkshopRoom.BENCH_VIEW[0], WorkshopRoom.BENCH_VIEW[1], WorkshopRoom.BENCH_VIEW[2])
	var p := room.player
	p.position = Vector3(0.1, 0, 1.15)
	p.look_at_point(g.global_position)
	var walk_cam := _camera(room, Vector3.ZERO, Vector3.FORWARD, p.walk_fov)
	walk_cam.global_transform = p.eye_transform()
	walk_cam.near = room.camera.near
	for cam in [bench_cam, walk_cam]:
		var c := cam as Camera3D
		for v in pts:
			var depth := -(c.global_transform.affine_inverse() * v).z
			if depth < c.near + 0.01 or not c.is_position_in_frustum(v):
				ok = _check(false, "sandstone geode clipped in the %s view at %s" % ["BENCH" if c == bench_cam else "WALK", v])
				break
	room.free()
	return ok
