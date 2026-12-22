extends RefCounted
## Last scene polish: the game opens straight into the workshop as "Jeot Kırıcı",
## the desk lamp and the big matte surfaces stay soft (no glare), and a miss
## leaves a matte two-layer chisel mark on every shell that goes away with it.

const MAIN_SCENE := "res://scenes/game.tscn"
const ROOM_SCENE := "res://scenes/workshop_room.tscn"
const TITLE := "Jeot Kırıcı"
const MAT_Y := 0.912
const BENCH_Y := 0.9
const SLOT := Vector3(-0.04, 0.0, 0.03)
const QUEUE := [Vector3(0.1, 0.0, -0.3), Vector3(0.24, 0.0, -0.3), Vector3(0.38, 0.0, -0.3)]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(cond: bool, what: String) -> bool:
	if not cond:
		push_error(what)
	return cond


func test_game_opens_in_the_workshop_named_jeot_kirici() -> bool:
	var ok := _check(ProjectSettings.get_setting("application/run/main_scene") == MAIN_SCENE, "main scene is not the game")
	ok = _check(ProjectSettings.get_setting("application/config/name") == TITLE, "window title is not %s" % TITLE) and ok
	ok = _check(not ResourceLoader.exists("res://scenes/main.tscn"), "the old placeholder scene is still there") and ok
	# exported builds show the same name; the Android package id must never change
	var presets := ConfigFile.new()
	ok = _check(presets.load("res://export_presets.cfg") == OK, "export presets unreadable") and ok
	ok = _check(presets.get_value("preset.0.options", "application/product_name", "") == TITLE, "Windows product name") and ok
	ok = _check(presets.get_value("preset.2.options", "package/name", "") == TITLE, "Android app name") and ok
	ok = _check(presets.get_value("preset.2.options", "package/unique_name", "") == "com.elma4224.elmaoyun", "Android package id changed") and ok
	# the workshop on its own starts walking, with the bench input locked
	var room := (load(ROOM_SCENE) as PackedScene).instantiate()
	_tree().root.add_child(room)
	await _tree().process_frame
	ok = _check(room is WorkshopRoom, "the scene's root is not the workshop room") and ok
	if room is WorkshopRoom:
		var w := room as WorkshopRoom
		w.player.set_physics_process(false)
		ok = _check(w.player.mode == WorkshopPlayer.WALK, "the game does not open walking") and ok
		ok = _check(not w.geode_bench.input_enabled, "the geode takes input while walking") and ok
		ok = _check(w.camera.current and w.camera.global_transform.is_equal_approx(w.player.eye_transform()), "the view is not the player's eyes") and ok
		for label in room.find_children("*", "Label", true, false):
			ok = _check(not (label as Label).text.contains("Elma Oyun"), "placeholder text on screen") and ok
	room.free()
	return ok


func test_matte_surfaces_and_the_lamp_stay_soft() -> bool:
	var room := WorkshopRoom.new()
	_tree().root.add_child(room)
	room.player.set_physics_process(false)
	var ok := true
	# the tabletop shares the bench's baked texture set: read its own texels
	ok = _area_matte(room.get_node("Workbench/Tabletop"), Vector2(0.8, 0.85), "tabletop") and ok
	ok = _baked_matte(room.get_node("WorkMat/MatBody"), Vector2(0.88, 0.92), "work mat") and ok
	for n in ["Workbench/Tabletop", "Workbench/Body", "WorkMat/MatBody", "DeskLamp/LampHead", "SortingTray/Model", "CrackGuidePoster/PosterFace"]:
		var node := room.get_node_or_null(n)
		if node == null:
			node = room.bench.get_node(n)
		ok = _check(_texture_ok(node), "%s has pure white or black" % n) and ok
	var gb := room.geode_bench
	for id in GeodeBench.SHELLS:
		var g := gb._new_geode(Vector3(2.0, 0.0, 0.0), 0.0, id)
		var shells := g.find_children("Shell", "MeshInstance3D", true, false)
		ok = _check(shells.size() == 2, "%s: two shell halves" % id) and ok
		for mi in shells:
			ok = _baked_matte(mi, Vector2(0.85, 0.92), "%s shell" % id) and ok
			ok = _check(_texture_ok(mi), "%s shell has pure white or black" % id) and ok
		gb.remove_child(g)
		g.free()
	# crystal faces stay clearly glossier than every matte surface
	for id in [&"amethyst", &"quartz", &"citrine", &"ruby"]:
		var stone := GeodeModels.mineral_stone(id, 0.04)
		var shiny := false
		for s in stone.mesh.get_surface_count():
			var cm := stone.mesh.surface_get_material(s) as BaseMaterial3D
			if String(cm.resource_name).ends_with("_crystal"):
				shiny = cm.roughness * GeodeModels.rough_mean(cm) <= 0.3 and cm.metallic_specular >= 0.6
		ok = _check(shiny, "%s facets lost their shine" % id) and ok
		stone.free()
	# the lamp: warm amber, low energy, wide cone that fades softly, calm falloff
	var lamp := room.find_child("LampLight", true, false) as SpotLight3D
	ok = _check(lamp.light_color.is_equal_approx(Color("ffd6a3")), "lamp is not warm amber") and ok
	ok = _check(lamp.light_energy >= 0.3 and lamp.light_energy <= 1.0, "lamp energy %.2f out of range" % lamp.light_energy) and ok
	ok = _check(lamp.light_specular <= 0.8, "lamp highlights too strong") and ok
	ok = _check(lamp.spot_angle >= 72.0, "lamp cone too narrow") and ok
	# Godot shapes the cone as 1 - rim^(1 / spot_angle_attenuation): above 1 it fades to the edge
	ok = _check(lamp.spot_angle_attenuation >= 1.2, "lamp pool has a hard edge") and ok
	ok = _check(lamp.spot_attenuation <= 0.5, "lamp distance falloff too steep") and ok
	var head := room.get_node("DeskLamp/LampHead") as MeshInstance3D
	var hm := head.mesh.surface_get_material(0) as StandardMaterial3D
	ok = _check(head.material_override == null and hm.emission_enabled and hm.emission_texture != null, "the bulb lost its baked glow") and ok
	ok = _check(hm.emission_energy_multiplier <= 1.6, "bulb glows too hard") and ok
	var env := (room.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	ok = _check(env.tonemap_white > 1.0, "bright surfaces clip to white") and ok
	# palette: nothing pure white, pure black or neon
	for path in ["res://scripts/station/station_mats.gd", "res://scripts/station/geode_bench.gd"]:
		var consts := (load(path) as Script).get_script_constant_map()
		for key in consts:
			for c in _colours_in(consts[key]):
				ok = _check(_soft(c), "%s %s is pure white, black or neon: %s" % [path.get_file(), key, c.to_html(false)]) and ok
	room.free()
	return ok


func test_a_miss_leaves_a_matte_two_layer_mark_on_every_shell() -> bool:
	var ok := true
	for id in GeodeBench.SHELLS:
		var gb := _bench(11, id)
		var g := gb.active
		var r: float = g.get_meta("radius")
		var d := _top_miss_dir(gb)
		gb.press_at(gb.to_global(g.position + d * r))     # a miss on the top, facing the lamp
		var marks := _marks(g)
		ok = _check(marks.size() == 1, "%s: %d marks after one miss" % [id, marks.size()]) and ok
		if marks.size() == 1:
			ok = _mark_ok(gb, g, marks[0], id) and ok
		gb.press_hit(false)                                 # a second miss adds a second mark
		ok = _check(_marks(g).size() == 2, "%s: second miss left no mark" % id) and ok
		var guard := 0
		while gb.state != GeodeBench.State.REVEALED and guard < 20:
			gb.press_hit(true)
			guard += 1
		ok = _check(_marks(g).size() == 2, "%s: marks lost before the shell went away" % id) and ok
		var old_id := g.get_instance_id()
		gb.press()                                          # collect: the shell goes, the next geode rolls in
		ok = _check(gb.active.get_instance_id() != old_id and (not is_instance_valid(g) or not g.is_inside_tree()), "%s: old shell still there" % id) and ok
		ok = _check(_marks(gb).is_empty(), "%s: marks left behind for the next geode" % id) and ok
		# swapping the waiting geode clears its marks too
		gb.press_hit(false)
		ok = _check(_marks(gb).size() == 1, "%s: miss on the next geode left no mark" % id) and ok
		gb.press_hit(true)
		while gb.state != GeodeBench.State.REVEALED and guard < 40:
			gb.press_hit(true)
			guard += 1
		gb.press()
		gb.set_active_shell(id)
		ok = _check(_marks(gb).is_empty(), "%s: marks survive a fresh geode" % id) and ok
		gb.get_parent().free()
	return ok


# --- helpers ---------------------------------------------------------------------

func _bench(seed_value: int, shell_id: String) -> GeodeBench:
	var root := Node3D.new()
	root.name = "TestRoom"
	_tree().root.add_child(root)
	var hammer := BenchProps.hammer()
	root.add_child(hammer)
	hammer.position = Vector3(0.53, 0.0, 0.12)
	MeshKit.rest_on(hammer, BENCH_Y)
	var chisel := BenchProps.chisel()
	root.add_child(chisel)
	chisel.position = Vector3(-0.29, 0.0, 0.17)
	MeshKit.rest_on(chisel, MAT_Y)
	var tray := BenchProps.sorting_tray()
	root.add_child(tray)
	tray.position = Vector3(-0.56, 0.0, -0.17)
	MeshKit.rest_on(tray, BENCH_Y)
	var gb := GeodeBench.new()
	gb.instant = true
	gb.sound_enabled = false
	root.add_child(gb)
	gb.setup(hammer, chisel, tray, MAT_Y, BENCH_Y, SLOT, QUEUE, seed_value)
	gb.set_active_shell(shell_id)
	return gb


## A plain-shell point on the upper front, the side the lamp and the player see.
func _top_miss_dir(gb: GeodeBench) -> Vector3:
	var aim := GeodeBench._dir(Vector2(-10.0, 42.0))
	var best := Vector3.UP
	var gap := INF
	for az in range(-60, 61, 5):
		for el in range(20, 66, 5):
			var d := GeodeBench._dir(Vector2(az, el))
			if rad_to_deg(d.angle_to(gb.sweet_dir())) < gb.sweet_tolerance_deg() + 6.0:
				continue
			if d.angle_to(aim) < gap:
				gap = d.angle_to(aim)
				best = d
	return best


func _marks(node: Node) -> Array:
	return node.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("miss_mark"))


func _mark_ok(gb: GeodeBench, g: Node3D, mark: Node3D, id: String) -> bool:
	var ok := _check(mark.get_parent() == g.get_node("Top"), "%s: mark is not on the struck top half" % id)
	var light: bool = id in GeodeBench.SCUFF_LIGHT_SHELLS
	var want := {"Ring": GeodeBench.SCUFF_RING_COL_LIGHT if light else GeodeBench.SCUFF_RING_COL,
		"Notch": GeodeBench.SCUFF_NOTCH_COL_LIGHT if light else GeodeBench.SCUFF_NOTCH_COL}
	if light:
		want["Line"] = GeodeBench.SCUFF_LINE_COL_LIGHT
	ok = _check(mark.get_child_count() == want.size(), "%s: %d layers" % [id, mark.get_child_count()]) and ok
	# the outer ring stands out from the shell, the notch (and the pale line) from the ring
	var outer: Color = GeodeBench.SHELLS[id]["outer"]
	ok = _check(absf(want["Ring"].get_luminance() - outer.get_luminance()) >= 0.1, "%s: ring blends into the shell" % id) and ok
	if light:
		# light sandstone: darker dusty edge, darker notch, and a pale chisel line across both
		ok = _check(want["Ring"].get_luminance() < outer.get_luminance() and want["Notch"].get_luminance() < want["Ring"].get_luminance(), "%s: edge and notch not darker than the shell" % id) and ok
		ok = _check(want["Line"].get_luminance() - want["Ring"].get_luminance() >= 0.3, "%s: chisel line too faint" % id) and ok
	else:
		# dark shells: pale dust ring around a dark notch
		ok = _check(want["Ring"].get_luminance() - want["Notch"].get_luminance() >= 0.3, "%s: notch blends into the ring" % id) and ok
	for layer in want:
		var mi := mark.get_node_or_null(layer) as MeshInstance3D
		if not _check(mi != null, "%s: no %s layer" % [id, layer]):
			ok = false
			continue
		var m := mi.material_override as StandardMaterial3D
		ok = _check(not m.emission_enabled and m.roughness >= 0.9 and m.metallic == 0.0 and m.metallic_specular <= 0.15, "%s %s: not matte or glowing" % [id, layer]) and ok
		var arrays := mi.mesh.surface_get_arrays(0)
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for c in cols:
			ok = _check(c.is_equal_approx(want[layer]), "%s %s colour %s" % [id, layer, c.to_html(false)]) and ok
		# every layer lies just outside the facets, close to the shell
		for v in verts:
			var s: Vector3 = gb._surface(g, v.normalized())[0]
			var off := v.length() - s.length()
			ok = _check(off > 0.0004 and off < 0.003, "%s %s off the shell by %.4f" % [id, layer, off]) and ok
	return ok


## A Blender model's own baked material: textured, mean roughness in `rough`,
## matte specular, not metal, no glow, nothing laid over it.
func _baked_matte(node: Node, rough: Vector2, what: String) -> bool:
	var mi := node as MeshInstance3D
	var m := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var r := m.roughness * GeodeModels.rough_mean(m)
	var ok := _check(mi.material_override == null and m.albedo_texture != null and m.roughness_texture != null and m.normal_texture != null, "%s lost its baked textures" % what)
	ok = _check(r >= rough.x and r <= rough.y, "%s roughness %.2f" % [what, r]) and ok
	ok = _check(m.metallic_specular >= 0.2 and m.metallic_specular <= 0.35, "%s specular %.2f" % [what, m.metallic_specular]) and ok
	return _check(m.metallic == 0.0 and not m.emission_enabled, "%s shines like metal or glows" % what) and ok


## The baked albedo of a model stays inside the palette (no pure white or black).
func _texture_ok(node: Node) -> bool:
	var m := (node as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
	var img := m.albedo_texture.get_image()
	if img.is_compressed():
		img.decompress()
	for y in range(0, img.get_height(), 3):
		for x in range(0, img.get_width(), 3):
			var c := img.get_pixel(x, y)
			if maxf(c.r, maxf(c.g, c.b)) > 0.97 or (c.r < 0.02 and c.g < 0.02 and c.b < 0.02):
				return false
	return true


## Roughness, metallic and emission of the texels a mesh actually covers (its
## triangles' UVs), for a mesh that shares a texture set with other parts.
func _area_matte(node: Node, rough: Vector2, what: String) -> bool:
	var mi := node as MeshInstance3D
	var m := mi.mesh.surface_get_material(0) as StandardMaterial3D
	var arr := mi.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rimg := _img(m.roughness_texture)
	var mimg := _img(m.metallic_texture) if m.metallic_texture else null
	var eimg := _img(m.emission_texture) if m.emission_enabled and m.emission_texture else null
	var r_sum := 0.0
	var n := 0
	var metal := 0.0
	var glow := 0.0
	for t in range(0, idx.size(), 3):
		var c := (uv[idx[t]] + uv[idx[t + 1]] + uv[idx[t + 2]]) / 3.0
		r_sum += _px(rimg, c)[m.roughness_texture_channel] * m.roughness
		n += 1
		if mimg:
			metal = maxf(metal, _px(mimg, c)[m.metallic_texture_channel] * m.metallic)
		if eimg:
			var e := _px(eimg, c)
			glow = maxf(glow, maxf(e.r, maxf(e.g, e.b)))
	var r := r_sum / maxf(n, 1)
	var ok := _check(mi.material_override == null and m.albedo_texture != null and m.normal_texture != null, "%s lost its baked textures" % what)
	ok = _check(r >= rough.x and r <= rough.y, "%s roughness %.2f" % [what, r]) and ok
	ok = _check(m.metallic_specular >= 0.2 and m.metallic_specular <= 0.35, "%s specular %.2f" % [what, m.metallic_specular]) and ok
	return _check(metal < 0.05 and glow < 0.05, "%s shines like metal (%.2f) or glows (%.2f)" % [what, metal, glow]) and ok


func _img(tex: Texture2D) -> Image:
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	return img


func _px(img: Image, uv: Vector2) -> Color:
	var x := clampi(int(uv.x * img.get_width()), 0, img.get_width() - 1)
	var y := clampi(int(uv.y * img.get_height()), 0, img.get_height() - 1)
	return img.get_pixel(x, y)


func _colours_in(v: Variant) -> Array:
	if v is Color:
		return [v]
	var out := []
	if v is Dictionary:
		for k in v:
			out.append_array(_colours_in(v[k]))
	elif v is Array:
		for e in v:
			out.append_array(_colours_in(e))
	return out


## Not pure white, not pure black, not neon (fully saturated and fully bright).
static func _soft(c: Color) -> bool:
	if c.r >= 0.999 and c.g >= 0.999 and c.b >= 0.999:
		return false
	if c.r <= 0.001 and c.g <= 0.001 and c.b <= 0.001:
		return false
	return not (c.s >= 0.9 and c.v >= 0.9)
