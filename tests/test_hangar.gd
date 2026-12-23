extends RefCounted
## The hangar of Paket 3: its size, a closed shell (hall, vault, alcoves), an
## open spawn point and a free walkway around the bench island, modules that
## come only from the Blender kits with their baked materials, and the texture
## compression settings.

const MODELS := "res://assets/models"
const LOSSLESS_LIST := "res://tools/blender/lossless-textures.txt"


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		push_error(msg)
	return cond


func _room() -> WorkshopRoom:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	for i in 3:
		await _tree().physics_frame
	room.player.set_physics_process(false)
	room.player.set_process(false)
	return room


## Box around the world-space vertices of every mesh under `n`.
func _mesh_bounds(n: Node) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var a := m.get_aabb()
		for k in 8:
			var p := m.global_transform * a.get_endpoint(k)
			box = AABB(p, Vector3.ZERO) if first else box.expand(p)
			first = false
	return box


func test_hangar_size_and_a_sealed_shell() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	# inner size: 14.40 x 11.52 x 4.80 m on the 0.72 m grid
	ok = _check(Hangar.HALL_W >= 14.0 and Hangar.HALL_D >= 11.0 and Hangar.HALL_H >= 4.5, "hangar too small") and ok
	for v in [Hangar.HALL_W, Hangar.HALL_D, Hangar.WIN_Z, Hangar.DOOR_Z, Hangar.HALF_W]:
		ok = _check(absf(v / Hangar.GRID - roundf(v / Hangar.GRID)) < 0.001, "%s is off the 0.72 m grid" % v) and ok
	# the built shell really spans it: floor, walls and vault meshes
	var shell := _mesh_bounds(room.get_node("Hangar/Floor"))
	ok = _check(shell.size.x >= Hangar.HALL_W - 0.01 and shell.position.z <= Hangar.WIN_Z + 0.01 and shell.end.z >= Hangar.DOOR_Z - 0.01, "floor does not cover the hall: %s" % shell) and ok
	var ceiling := _mesh_bounds(room.get_node("Hangar/Ceiling"))
	ok = _check(ceiling.end.y >= Hangar.HALL_H - 0.01 and ceiling.size.x >= Hangar.HALL_W - 0.05, "vault too low or narrow: %s" % ceiling) and ok
	for w in ["Hangar/WindowWall", "Hangar/AirlockWall", "Hangar/SideWallL", "Hangar/SideWallR"]:
		var b := _mesh_bounds(room.get_node(w))
		ok = _check(b.position.y <= 0.001 and b.end.y >= Hangar.WALL_H - 0.01, "%s does not reach floor to wall top" % w) and ok
	# rays from several points (hall middle, near the corners, inside each
	# alcove) hit the shell in every direction, never farther than its outside
	var space := room.get_world_3d().direct_space_state
	var outer := AABB(Vector3(-Hangar.HALF_W - 0.05, -0.05, Hangar.WIN_Z - 0.05), Vector3(Hangar.HALL_W + 0.1, Hangar.HALL_H + 0.1, Hangar.HALL_D + Hangar.ALCOVE_D + 0.1))
	var origins := [Vector3(0, 1.4, Hangar.MID_Z), Vector3(-6.0, 2.0, -4.2), Vector3(6.0, 2.0, 5.6), Vector3(0, 4.2, 1.0)]
	for a in Hangar.ALCOVES:
		origins.append(Vector3((a.x + a.y) / 2.0, 1.3, Hangar.DOOR_Z + 0.7))
	for o in origins:
		for i in 36:
			for el in [-80.0, -45.0, -10.0, 0.0, 10.0, 45.0, 80.0]:
				var yaw := TAU * i / 36.0
				var d := Vector3(sin(yaw), 0, cos(yaw)).rotated(Vector3(cos(yaw), 0, -sin(yaw)), deg_to_rad(el))
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 30.0, WorkshopPlayer.LAYER_WORLD))
				if hit.is_empty() or not outer.has_point(hit.position):
					ok = _check(false, "shell open from %s towards %s" % [o, d]) and ok
	room.free()
	return ok


func test_spawn_is_open_and_the_bench_island_has_room_all_round() -> bool:
	var room: WorkshopRoom = await _room()
	var p := room.player
	var ok := true
	var space := room.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = (p.get_node("Body") as CollisionShape3D).shape
	q.transform = Transform3D(Basis.IDENTITY, WorkshopRoom.SPAWN + Vector3(0, p.body_height / 2.0 + 0.01, 0))
	q.collision_mask = WorkshopPlayer.LAYER_WORLD | WorkshopPlayer.LAYER_PROPS
	ok = _check(space.intersect_shape(q).is_empty(), "the spawn point touches something") and ok
	# the spawn lies between the airlock and the bench, and looks at the bench
	ok = _check(WorkshopRoom.SPAWN.z > 0.4 and WorkshopRoom.SPAWN.z < Hangar.DOOR_Z - 1.0, "spawn is not between the bench and the airlock") and ok
	var eye := p.eye_transform()
	var to_bench := (Vector3(0, Workbench.TOP_Y, 0) - eye.origin).normalized()
	ok = _check((-eye.basis.z).dot(to_bench) > 0.95, "the first view does not face the bench") and ok
	# at least 2.5 m from the bench to every wall
	var bench: AABB = room.blockers["WorkbenchBody/Box0"]
	var free := AABB(bench.position - Vector3(2.5, 0, 2.5), bench.size + Vector3(5.0, 0, 5.0))
	ok = _check(free.position.x >= -Hangar.HALF_W + Hangar.SIDE_CLEAR and free.end.x <= Hangar.HALF_W - Hangar.SIDE_CLEAR, "the island is too close to a long wall") and ok
	ok = _check(free.position.z >= Hangar.WIN_Z + Hangar.WIN_CLEAR and free.end.z <= Hangar.DOOR_Z - Hangar.DOOR_CLEAR - 0.04, "the island is too close to an end wall") and ok
	# the island (bench, tool chest, machine stand, stool) keeps at least 1 m of
	# open floor to everything else
	var island := bench
	var own := ["WorkbenchBody", "ToolChestBody", "MachineStandBody", "StoolBody"]
	for b in room.blockers:
		if String(b).get_slice("/", 0) in own:
			island = island.merge(room.blockers[b])
	ok = _check(island.size.x < 4.0 and island.size.z < 2.0, "the bench island has grown to %s" % island.size) and ok
	var ring := AABB(island.position - Vector3(1.0, 0, 1.0), island.size + Vector3(2.0, 0, 2.0))
	for b in room.blockers:
		if String(b).get_slice("/", 0) in own:
			continue
		var box: AABB = room.blockers[b]
		var flat := AABB(Vector3(box.position.x, ring.position.y, box.position.z), Vector3(box.size.x, ring.size.y, box.size.z))
		ok = _check(not ring.intersects(flat), "%s stands within 1 m of the bench island" % b) and ok
	room.free()
	return ok


func test_modules_are_blender_kits_with_baked_materials() -> bool:
	var room: WorkshopRoom = await _room()
	var ok := true
	var known := {}
	for path in [Hangar.WALLS, Hangar.FLOOR, Hangar.CEILING, Hangar.RIBS, Hangar.METAL, Hangar.OPENINGS, Hangar.DOOR, Hangar.GLASS, Hangar.LINES, Hangar.SEALS]:
		for m in GlbModels.meshes(path).values():
			known[m] = path
	for m in Airlock._parts().values():                     # the same door, its leaves taken out so that they can slide
		known[m] = Hangar.DOOR
	var count := 0
	var mats := {}
	for n in room.get_node("Hangar").find_children("*", "GeometryInstance3D", true, false):
		if room.get_node("Hangar/Space").is_ancestor_of(n):
			continue                                    # outside: SpaceView, see below
		var mi := n as MeshInstance3D
		var upper: Mesh = GlbModels.meshes(Hangar.WALLS)["WallUpper"]                # cut along the vault, still the baked one
		var trimmed := mi != null and String(n.name).begins_with("WallUpper") and mi.mesh.surface_get_material(0) == upper.surface_get_material(0)
		ok = _check(mi != null and (known.has(mi.mesh) or trimmed), "%s is not a Blender kit mesh" % n.name) and ok
		if mi == null:
			continue
		count += 1
		ok = _check(mi.material_override == null, "%s has a material override" % mi.name) and ok
		ok = _check(mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts shadows" % mi.name) and ok
		for s in mi.mesh.get_surface_count():
			mats[mi.mesh.surface_get_material(s)] = mi.name
	ok = _check(count > 200, "only %d modules" % count) and ok
	for m in mats:
		var sm := m as StandardMaterial3D
		var who: String = mats[m]
		ok = _check(sm != null and sm.albedo_texture != null and sm.normal_texture != null, "%s: no baked PBR set" % who) and ok
		if sm == null:
			continue
		ok = _check(sm.has_meta("jk_ready") and absf(sm.metallic_specular - float(sm.get_meta("extras", {}).get("jk_specular", -1.0))) < 0.001, "%s: approved specular not applied" % who) and ok
		ok = _check(not sm.emission_enabled or sm.emission_energy_multiplier <= 1.0, "%s: emission too strong" % who) and ok
		# palette: no pure white or black texel in the baked colour
		var img := sm.albedo_texture.get_image()
		if img.is_compressed():
			img.decompress()
		img.resize(128, 128, Image.INTERPOLATE_NEAREST)
		var lo := 1.0
		var hi := 0.0
		for y in 128:
			for x in 128:
				var c := img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				lo = minf(lo, maxf(c.r, maxf(c.g, c.b)))
				hi = maxf(hi, minf(c.r, minf(c.g, c.b)))
		ok = _check(lo > 0.02 and hi < 0.98, "%s: pure black or white in the albedo (%.3f .. %.3f)" % [who, lo, hi]) and ok
	# the old code-built room shell is gone
	for old in ["BackWall", "FrontWall", "WallShelf", "Floor", "Ceiling", "SideWallL", "SideWallR", "CornerPostBackL"]:
		ok = _check(room.get_node_or_null(old) == null, "old shell part still built: %s" % old) and ok
	var src := (load("res://scripts/station/room_parts.gd") as Script).source_code
	for f in ["panel_wall", "porthole", "conduit", "vent", "airlock_door", "corner_post", "starfield_texture", "shelf"]:
		ok = _check(not src.contains("func %s(" % f), "RoomParts.%s still exists" % f) and ok
	room.free()
	return ok


## Every baked texture of the Blender models: VRAM compressed (normal maps as
## normal maps), except the files listed as lossless.
func test_texture_compression_settings() -> bool:
	var ok := true
	var keep := {}
	var f := FileAccess.open(LOSSLESS_LIST, FileAccess.READ)
	ok = _check(f != null, "missing %s" % LOSSLESS_LIST) and ok
	if f != null:
		while not f.eof_reached():
			var line := f.get_line().strip_edges()
			if line != "" and not line.begins_with("#"):
				keep["res://" + line] = true
	var n := 0
	var normals := 0
	var dirs := [MODELS]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(d):
			dirs.append(d + "/" + sub)
		for file in DirAccess.get_files_at(d):
			if not file.ends_with(".png.import"):
				continue
			var cfg := ConfigFile.new()
			cfg.load(d + "/" + file)
			var png := d + "/" + file.trim_suffix(".import")
			var mode: int = cfg.get_value("params", "compress/mode", -1)
			var nm: int = cfg.get_value("params", "compress/normal_map", -1)
			var mips: bool = cfg.get_value("params", "mipmaps/generate", false)
			n += 1
			ok = _check(mips and cfg.get_value("params", "detect_3d/compress_to", -1) == 0, "%s: mipmaps / auto switch" % png) and ok
			if keep.has(png):
				ok = _check(mode == 0, "%s should stay lossless" % png) and ok
			elif png.ends_with("_normal.png"):
				normals += 1
				ok = _check(mode == 2 and nm == 1, "%s: not compressed as a normal map" % png) and ok
			else:
				ok = _check(mode == 2 and cfg.get_value("params", "compress/high_quality", false) and nm != 1, "%s: not high-quality VRAM compressed" % png) and ok
	ok = _check(n > 40 and normals > 10, "only %d textures (%d normal maps) found" % [n, normals]) and ok
	return ok


## Outside: the planet with its open side fills a good part of the view from
## the middle window, nothing out there casts shadows or sits in the hangar,
## and all of it with the ground stays within a small computer's budget.
func test_the_windows_look_out_on_the_broken_planet() -> bool:
	var room: WorkshopRoom = await _room()
	var space := (room.get_node("Hangar") as Hangar).space
	var ok := _check(space != null and space.zuva != null, "no planet outside")
	var tris := 0
	var draws := 0
	var close := 0
	for n in space.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		ok = _check(gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s casts shadows" % n.name) and ok
		ok = _check(gi.material_override is ShaderMaterial and (gi.material_override as ShaderMaterial).shader != null, "%s has no space shader" % n.name) and ok
		var drifts: bool = n.get_parent().name == "Boulders"
		var stands: bool = n.has_meta("piece")
		if drifts or stands or n.name == "Body" or n.has_meta("kind"):   # drawn coarser the farther they are (their own levels)
			var levels: Array = RenderingServer.mesh_get_surface((n as MeshInstance3D).mesh.get_rid(), 0).get("lods", [])
			ok = _check(levels.size() > (0 if stands else 2), "%s has only %d coarser levels" % [n.name, levels.size()]) and ok
			close += 1 if drifts else 0
			continue
		draws += 1
		var mesh: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else (n as MultiMeshInstance3D).multimesh.mesh
		var count := 1 if n is MeshInstance3D else (n as MultiMeshInstance3D).multimesh.instance_count
		ok = _check(mesh != null, "%s has no mesh" % n.name) and ok
		if mesh != null:
			for s in mesh.get_surface_count():
				tris += count * mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	ok = _check(draws <= 38 and tris < 350000, "outside: %d draws, %d triangles" % [draws, tris]) and ok
	var speck := space.zuva.get_node("RingTilt/Ring/Ring2Specks") as MultiMeshInstance3D
	var few := speck.multimesh.mesh.get_faces().size()
	space.look_closer(true)
	ok = _check(speck.multimesh.mesh.get_faces().size() >= few * 4, "the telescope shows the ring's stones with %d corners" % speck.multimesh.mesh.get_faces().size()) and ok
	space.look_closer(false)
	ok = _check(speck.multimesh.mesh.get_faces().size() == few, "the ring keeps its close-up stones") and ok
	ok = _check(close > 24 and close <= 60, "%d boulders drift past the windows" % close) and ok
	# from the bench the planet's centre lies behind a window, not behind the wall
	var eye := Vector3(0, 1.6, 2.4)
	var to := (space.zuva.position - eye).normalized()
	var at := eye + to * ((Hangar.WIN_Z - eye.z) / to.z)
	var seen := false
	for w: Vector2 in Hangar.WINDOWS:
		seen = seen or (at.x > w.x and at.x < w.y and absf(at.y - Hangar.WIN_CY) < 0.75)
	ok = _check(seen, "the planet hides behind the wall at %s" % at) and ok
	ok = _check(space.zuva.position.length() - SpaceView.ZUVA_R * SpaceView.ZUVA_SCALE * 2.4 > 60.0, "the ring reaches the station") and ok
	room.free()
	return ok


## The sky writes no depth, so the engine sorts it among the see-through things:
## smoke, fire and sparks in front of it are only there if it is drawn first.
func test_the_sky_is_drawn_before_all_that_lies_in_front_of_it() -> bool:
	var room: WorkshopRoom = await _room()
	var sky := (room.get_node("Hangar") as Hangar).space.get_node("Sky") as MeshInstance3D
	var ok := _check(sky.material_override.render_priority == Material.RENDER_PRIORITY_MIN, "the sky comes at %d" % sky.material_override.render_priority)
	for n in room.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		var worn: Array[Material] = [gi.material_override, gi.material_overlay]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			for s in (n as MeshInstance3D).mesh.get_surface_count():
				worn.append((n as MeshInstance3D).get_active_material(s))
		for m in worn:
			ok = _check(gi == sky or m == null or m.render_priority > Material.RENDER_PRIORITY_MIN, "%s is drawn as early as the sky" % n.name) and ok
	room.free()
	return ok


## The ship stands on ground, it does not float: under its floor, flat where
## its legs are, and what one feels there is what one sees.
func test_the_ship_stands_on_the_moon() -> bool:
	var room: WorkshopRoom = await _room()
	var moon := (room.get_node("Hangar") as Hangar).space.moon
	var ok := _check(moon != null and moon.stones.size() > 150 and moon.things.size() > 25, "nothing stands out there")
	for x in range(-9, 10, 3):
		for z in range(-9, 10, 3):
			ok = _check(absf(MoonGround.height(x, z) - MoonGround.FLOOR) < 0.45, "the ground under the ship is at %.2f (%d, %d)" % [MoonGround.height(x, z), x, z]) and ok
	var beside := 0
	var points := 0
	for mi in moon._land:
		if not mi.name.begins_with("Near"):
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0, v.size(), 7):
			if Vector2(v[i].x, v[i].z).length() < 60.0:
				var off := absf(MoonGround.height(v[i].x, v[i].z) - v[i].y)
				points += 1
				beside += 1 if off > 0.2 else 0
				ok = _check(off < 0.8, "the ground is felt %.2f m beside where it is seen at %s" % [off, v[i]]) and ok
	ok = _check(points > 300 and beside < points / 40, "%d of %d points of the ground are felt elsewhere" % [beside, points]) and ok
	# above it, on it, under it
	var h := MoonGround.height(-20.0, -20.0)
	var over := MoonGround.near(Vector3(-20.0, h + 1.5, -20.0), 3.0)
	ok = _check(over.get("d", 9.0) > 0.9 and over.get("d", 9.0) < 1.55 and (over["n"] as Vector3).y > 0.7, "1.5 m over the ground: %s" % over) and ok
	ok = _check(float(MoonGround.near(Vector3(-20.0, h - 0.5, -20.0), 3.0).get("d", 9.0)) < -0.2, "under the ground is not under it") and ok
	ok = _check(MoonGround.near(Vector3(-20.0, h + 12.0, -20.0), 3.0).is_empty(), "the ground reaches 12 m up") and ok
	# stones lie in the ground, none floats over it and none is buried
	for r in MoonGround.rocks():
		var at: Vector3 = r["at"]
		var up := at.y - MoonGround.height(at.x, at.z)
		ok = _check(up > -0.4 * float(r["size"]) and up < 0.8 * float(r["size"]), "a stone of %.1f m hangs %.2f m over the ground" % [r["size"], up]) and ok
	for t: Array in MoonRocks.THINGS:
		ok = _check(absf((t[1] as Vector3).y - MoonGround.height(t[1].x, t[1].z)) < 0.25, "%s does not stand on the ground" % t[0]) and ok
	room.free()
	return ok


## Stones drift past the windows for hours, and none of them appears or
## vanishes in view: where their lane begins and ends they are tiny.
func test_drifting_stones_never_pop() -> bool:
	var space := SpaceView.new()
	space.build()
	var ok := _check(space.boulders.size() > 24, "only %d boulders" % space.boulders.size())
	var jumps := 0
	for i in 900:
		space._t += 1.0
		for b in space.boulders:
			var node := b["node"] as Node3D
			var x := node.position.x
			var big := node.scale.x
			space._drift(b)
			if absf(node.position.x - x) > 10.0:
				jumps += 1
				ok = _check(maxf(big, node.scale.x) < float(b["size"]) * 0.12, "a stone of %.2f m vanishes in view" % b["size"]) and ok
	ok = _check(jumps > 10, "only %d stones came round again" % jumps) and ok
	space.free()
	return ok
