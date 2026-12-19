class_name RoomParts
extends RefCounted
## Builders for the workshop shell: modular wall panels, porthole with a space
## view, conduits, vent grille, wall shelf with jars and the articulated desk lamp.
## Wall builders work in the wall's local space: X along the wall, Y up, +Z out
## of the wall into the room, z = 0 on the panel front faces.

const PANEL_W := 0.72
const PANEL_H := 0.6
const PANEL_T := 0.04
const PANEL_GAP := 0.004   # thin, shallow seams
const BASEBOARD_H := 0.12

# --- desk lamp light: a soft warm pool on the mat, no glare -------------------
# The lamp head hangs only ~22 cm above the mat, so the distance falloff is kept
# calm (low LAMP_ATTEN) and the energy low. Godot shapes the cone as
# 1 - rim^(1 / spot_angle_attenuation): values above 1 fade the pool gently all
# the way to the cone edge (no bright ring); values below 1 cut it off sharply.
const LAMP_ENERGY := 0.58           # light_energy
const LAMP_SPECULAR := 0.55         # light_specular: highlight strength on glossy facets
const LAMP_RANGE := 1.5             # spot_range (m)
const LAMP_ANGLE := 80.0            # spot_angle (deg, half-angle of the cone)
const LAMP_ANGLE_ATTEN := 1.8       # spot_angle_attenuation: soft fade toward the cone edge
const LAMP_ATTEN := 0.25            # spot_attenuation: distance falloff exponent
const LAMP_BULB_GLOW := 1.4         # emission of the visible bulb


# --- small mesh helpers -------------------------------------------------------

## Flat annulus with inner and outer walls, axis along Z, front face at +depth/2.
static func ring(r_in: float, r_out: float, depth: float, col: Color, segs := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz := depth / 2.0
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		var dm := (d0 + d1).normalized()
		for sz in [-1.0, 1.0]:
			var z := Vector3(0, 0, sz * hz)
			MeshKit._poly(st, [d0 * r_in + z, d1 * r_in + z, d1 * r_out + z, d0 * r_out + z], col, Vector3(0, 0, sz))
		MeshKit._poly(st, [d0 * r_out + Vector3(0, 0, hz), d1 * r_out + Vector3(0, 0, hz), d1 * r_out - Vector3(0, 0, hz), d0 * r_out - Vector3(0, 0, hz)], col, dm)
		MeshKit._poly(st, [d0 * r_in + Vector3(0, 0, hz), d1 * r_in + Vector3(0, 0, hz), d1 * r_in - Vector3(0, 0, hz), d0 * r_in - Vector3(0, 0, hz)], MeshKit._tint(col, 0.8), -dm)
	return st.commit()


## Square plate with a round hole (the wall module that holds the porthole).
static func holed_plate(side: float, r_hole: float, depth: float, col: Color, segs := 32) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := side / 2.0
	var hz := depth / 2.0
	var circ := []
	var sq := []
	for k in segs + 1:
		var a := TAU * k / segs + PI / 4.0
		var d := Vector2(cos(a), sin(a))
		circ.append(d * r_hole)
		sq.append(d / maxf(absf(d.x), absf(d.y)) * h)
	for k in segs:
		for sz in [-1.0, 1.0]:
			var z: float = sz * hz
			var pts := [Vector3(circ[k].x, circ[k].y, z), Vector3(circ[k + 1].x, circ[k + 1].y, z), Vector3(sq[k + 1].x, sq[k + 1].y, z), Vector3(sq[k].x, sq[k].y, z)]
			MeshKit._poly(st, pts, col, Vector3(0, 0, sz))
		var c0 := Vector3(circ[k].x, circ[k].y, 0)
		var c1 := Vector3(circ[k + 1].x, circ[k + 1].y, 0)
		MeshKit._poly(st, [c0 + Vector3(0, 0, hz), c1 + Vector3(0, 0, hz), c1 - Vector3(0, 0, hz), c0 - Vector3(0, 0, hz)], MeshKit._tint(col, 0.75), -(c0 + c1))
	return st.commit()


static func _decal(parent: Node3D, size: Vector2, pos: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StationMats.warning_decal().duplicate() as StandardMaterial3D
	var short := minf(size.x, size.y)
	m.uv1_scale = Vector3(size.x / short, size.y / short, 1)
	var mi := MeshKit.add_mesh(parent, q, m, pos, "WarningStripe")
	mi.rotation_degrees = rot_deg
	return mi


# --- wall -------------------------------------------------------------------

## A run of modular wall panels. `skip` holds Rect2 areas (in wall X/Y) that
## stay empty for modules such as the porthole and the vent; `base_gaps` holds
## Vector2(x0, x1) spans where the baseboard stops (a doorway).
static func panel_wall(width: float, height: float, skip: Array, seed_value := 1, base_gaps := []) -> Node3D:
	var root := Node3D.new()
	root.name = "PanelWall"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var bolts := []
	var backing := StationMats.SEAM
	var cols := int(round(width / PANEL_W))
	var pw := width / cols
	var y := BASEBOARD_H
	while y < height - 0.05:
		var ph := minf(PANEL_H, height - y)
		for c in cols:
			var cx := -width / 2.0 + pw * (c + 0.5)
			var cell := Rect2(cx - pw / 2.0, y, pw, ph)
			var blocked := false
			for r in skip:
				if (r as Rect2).intersects(cell.grow(-0.01)):
					blocked = true
					# filler strips for the parts of the cell the module leaves free
					for span in [[cell.position.y, r.position.y], [r.end.y, cell.end.y]]:
						if span[1] - span[0] > 0.04:
							MeshKit.add_box(root, Vector3(pw - PANEL_GAP, span[1] - span[0] - PANEL_GAP, PANEL_T), Vector3(cx, (span[0] + span[1]) / 2.0, -PANEL_T / 2.0), StationMats.WHITE_PANEL, StationMats.wall(), 0.006, "Panel")
							MeshKit.add_box(root, Vector3(pw, span[1] - span[0], 0.01), Vector3(cx, (span[0] + span[1]) / 2.0, -0.012), backing, StationMats.wall(), 0.0, "Backing")
			if blocked:
				continue
			var col := MeshKit._tint(StationMats.WHITE_PANEL, rng.randf_range(0.985, 1.015))
			var size := Vector3(pw - PANEL_GAP, ph - PANEL_GAP, PANEL_T)
			var centre := Vector3(cx, y + ph / 2.0, -PANEL_T / 2.0)
			MeshKit.add_box(root, size, centre, col, StationMats.wall(), 0.006, "Panel")
			# soft grey backing just behind the panel faces: seams stay shallow
			MeshKit.add_box(root, Vector3(pw, ph, 0.01), Vector3(cx, y + ph / 2.0, -0.012), backing, StationMats.wall(), 0.0, "Backing")
			# every other panel gets a raised inner plate: reads as an inset seam
			if (c + int(y / PANEL_H)) % 2 == 0 and ph > 0.3:
				MeshKit.add_box(root, Vector3(size.x - 0.12, size.y - 0.12, 0.012), centre + Vector3(0, 0, PANEL_T / 2.0 + 0.004), MeshKit._tint(col, 1.02), StationMats.wall(), 0.004)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					bolts.append([centre + Vector3(sx * (size.x / 2.0 - 0.025), sy * (size.y / 2.0 - 0.025), PANEL_T / 2.0), Vector3.BACK])
		y += ph
	# baseboard trim, in runs between the gaps
	var x0 := -width / 2.0
	var runs := []
	for gap in base_gaps:
		runs.append(Vector2(x0, (gap as Vector2).x))
		x0 = (gap as Vector2).y
	runs.append(Vector2(x0, width / 2.0))
	for r in runs:
		if r.y - r.x > 0.01:
			MeshKit.add_box(root, Vector3(r.y - r.x, BASEBOARD_H, 0.03), Vector3((r.x + r.y) / 2.0, BASEBOARD_H / 2.0, -0.005), StationMats.BASEBOARD, StationMats.polymer(), 0.006, "Baseboard")
	MeshKit.add_bolts(root, bolts, 0.0065, 0.003, StationMats.BOLT_WALL)
	return root


## Porthole module: holed plate, thick white bolted flange, radial clamps,
## orange gasket, glass, and a deep starfield with a faint nebula and a moon.
static func porthole(r_glass := 0.26, module := 0.72, with_moon := true) -> Node3D:
	var root := Node3D.new()
	root.name = "Porthole"
	var bolts := []
	MeshKit.add_mesh(root, holed_plate(module - 0.001, r_glass + 0.01, PANEL_T, StationMats.WHITE_PANEL), StationMats.wall(), Vector3(0, 0, -PANEL_T / 2.0), "Plate")
	# tunnel through the wall
	MeshKit.add_mesh(root, ring(r_glass, r_glass + 0.03, 0.3, StationMats.ANTHRACITE), StationMats.metal(), Vector3(0, 0, -0.15), "Tunnel")
	# thick white flange in two steps (reads as a chamfer)
	var r_out := r_glass + 0.075
	MeshKit.add_mesh(root, ring(r_glass - 0.01, r_out, 0.05, StationMats.WHITE), StationMats.polymer(), Vector3(0, 0, 0.025), "Flange")
	MeshKit.add_mesh(root, ring(r_glass - 0.01, r_out - 0.025, 0.016, MeshKit._tint(StationMats.WHITE, 1.05)), StationMats.polymer(), Vector3(0, 0, 0.058), "FlangeLip")
	# orange gasket on the outer edge
	var gasket := TorusMesh.new()
	gasket.inner_radius = r_out - 0.005
	gasket.outer_radius = r_out + 0.015
	gasket.rings = 40
	gasket.ring_segments = 8
	var gm := MeshKit.add_mesh(root, gasket, StationMats.solid(StationMats.ORANGE, 0.6), Vector3(0, 0, 0.02), "Gasket")
	gm.rotation_degrees = Vector3(90, 0, 0)
	# bolts around the flange face
	for k in 12:
		var a := TAU * k / 12.0
		bolts.append([Vector3(cos(a), sin(a), 0) * (r_out - 0.0125) + Vector3(0, 0, 0.05), Vector3.BACK])
	# radial clamps: dark blocks bridging flange and wall plate
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var d := Vector3(cos(a), sin(a), 0)
		var clamp_box := MeshKit.add_box(root, Vector3(0.07, 0.04, 0.03), d * (r_out + 0.03) + Vector3(0, 0, 0.015), StationMats.ANTHRACITE, StationMats.metal(), 0.008, "Clamp")
		clamp_box.rotation = Vector3(0, 0, a)
		bolts.append([d * (r_out + 0.045) + Vector3(0, 0, 0.03), Vector3.BACK])
	# glass
	var glass := MeshKit.add_mesh(root, MeshKit.cylinder(r_glass, r_glass, 0.008, 40), StationMats.glass(), Vector3(0, 0, -0.02), "Glass")
	glass.rotation_degrees = Vector3(90, 0, 0)
	# space outside
	var sky := QuadMesh.new()
	sky.size = Vector2(3.2, 2.4)
	var sky_mat := StandardMaterial3D.new()
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.albedo_texture = starfield_texture(512, 384, 7)
	MeshKit.add_mesh(root, sky, sky_mat, Vector3(0, 0, -1.6), "Starfield")
	if not with_moon:
		MeshKit.add_bolts(root, bolts, 0.008, 0.006)
		return root
	var moon := MeshKit.add_mesh(root, MeshKit.faceted_rock(0.2, 11, Color("9a9ca3"), 0.95, 6, 10, 0.12), StationMats.stone(), Vector3(-0.17, -0.12, -0.95), "Moon")
	moon.rotation_degrees = Vector3(20, 35, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 6:
		var cr := rng.randf_range(0.018, 0.04)
		var crater := MeshKit.add_mesh(root, MeshKit.cylinder(cr, cr * 0.8, 0.012, 7), StationMats.solid(Color("70727a"), 0.95), Vector3.ZERO, "Crater")
		var dir := Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.6, 0.7), 1.0).normalized()
		crater.transform = Transform3D(MeshKit.basis_y(dir), moon.position + dir * 0.188)
	MeshKit.add_bolts(root, bolts, 0.008, 0.006)
	return root


static func starfield_texture(w: int, h: int, seed_value: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	var base := Color("070a18")
	var neb := Color("2b4a9a")
	var neb2 := Color("5a3f8f")
	for y in h:
		for x in w:
			var n := clampf(noise.get_noise_2d(x, y) * 0.9 + 0.15, 0.0, 1.0)
			var m := clampf(noise.get_noise_2d(x + 900, y - 400) * 0.8, 0.0, 1.0)
			img.set_pixel(x, y, base.lerp(neb, n * 0.55).lerp(neb2, m * 0.25))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 520:
		var p := Vector2i(rng.randi_range(0, w - 2), rng.randi_range(0, h - 2))
		var b := rng.randf_range(0.45, 1.0)
		var c := Color(b, b, minf(1.0, b * 1.08))
		img.set_pixelv(p, c)
		if rng.randf() < 0.12:
			img.set_pixelv(p + Vector2i(1, 0), c * 0.7)
			img.set_pixelv(p + Vector2i(0, 1), c * 0.7)
			img.set_pixelv(p + Vector2i(1, 1), c * 0.5)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Dark-grey conduit from a to b, held by clamps every `spacing` metres.
static func conduit(a: Vector3, b: Vector3, radius := 0.03, spacing := 0.6) -> Node3D:
	var root := Node3D.new()
	root.name = "Conduit"
	var pipe := MeshKit.add_mesh(root, MeshKit.cylinder(radius, radius, a.distance_to(b), 12), StationMats.solid(StationMats.ANTHRACITE, 0.5, 0.55), Vector3.ZERO, "Pipe")
	pipe.transform = Transform3D(MeshKit.basis_y(b - a), (a + b) / 2.0)
	var n := int(a.distance_to(b) / spacing)
	var bolts := []
	for i in n:
		var t := (i + 0.5) / n
		var p := a.lerp(b, t)
		var clamp_mesh := MeshKit.add_mesh(root, MeshKit.cylinder(radius + 0.008, radius + 0.008, 0.028, 12), StationMats.solid(StationMats.STEEL_DARK, 0.45, 0.6), Vector3.ZERO, "PipeClamp")
		clamp_mesh.transform = Transform3D(MeshKit.basis_y(b - a), p)
		var side := (b - a).normalized().cross(Vector3.BACK).normalized()
		for s in [-1.0, 1.0]:
			var foot: Vector3 = p + side * s * (radius + 0.02) - Vector3(0, 0, radius - 0.006)
			MeshKit.add_box(root, Vector3(0.024, 0.024, 0.012), foot, StationMats.STEEL_DARK, StationMats.metal(), 0.003, "ClampFoot")
			bolts.append([foot + Vector3(0, 0, 0.006), Vector3.BACK])
	MeshKit.add_bolts(root, bolts, 0.005, 0.004)
	return root


## Vent grille module: dark frame with angled slats.
static func vent(size := Vector2(0.56, 0.4)) -> Node3D:
	var root := Node3D.new()
	root.name = "Vent"
	MeshKit.add_box(root, Vector3(size.x, size.y, 0.05), Vector3(0, 0, -0.01), StationMats.ANTHRACITE, StationMats.metal(), 0.01, "VentFrame")
	MeshKit.add_box(root, Vector3(size.x - 0.06, size.y - 0.06, 0.02), Vector3(0, 0, 0.008), Color("2f353d"), StationMats.polymer(), 0.0, "VentHole")
	var n := 7
	for i in n:
		var y := -size.y / 2.0 + 0.05 + (size.y - 0.1) * i / (n - 1)
		var slat := MeshKit.add_box(root, Vector3(size.x - 0.07, 0.03, 0.006), Vector3(0, y, 0.02), StationMats.STEEL_DARK.lightened(0.08), StationMats.metal(), 0.002, "Slat")
		slat.rotation_degrees = Vector3(-35, 0, 0)
	var bolts := []
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			bolts.append([Vector3(sx * (size.x / 2.0 - 0.015), sy * (size.y / 2.0 - 0.015), 0.015), Vector3.BACK])
	MeshKit.add_bolts(root, bolts, 0.007, 0.004)
	return root


# --- shelf ------------------------------------------------------------------

## Orange metal shelf on two dark L-brackets. Returns the shelf; its top is at
## local y = 0 (constant SHELF_TOP_Y below), so jars rest at that height.
const SHELF_THICK := 0.026
const SHELF_DEPTH := 0.2


static func shelf(width := 0.7) -> Node3D:
	var root := Node3D.new()
	root.name = "WallShelf"
	var bolts := []
	MeshKit.add_box(root, Vector3(width, SHELF_THICK, SHELF_DEPTH), Vector3(0, -SHELF_THICK / 2.0, SHELF_DEPTH / 2.0), StationMats.ORANGE, StationMats.plastic(), 0.008, "Board")
	MeshKit.add_box(root, Vector3(width - 0.02, 0.018, 0.012), Vector3(0, 0.009, SHELF_DEPTH - 0.006), StationMats.ORANGE_DARK, StationMats.plastic(), 0.004, "Lip")
	for sx in [-1.0, 1.0]:
		var x: float = sx * (width / 2.0 - 0.09)
		MeshKit.add_box(root, Vector3(0.034, 0.17, 0.014), Vector3(x, -SHELF_THICK - 0.085, 0.007), StationMats.ANTHRACITE, StationMats.metal(), 0.004, "BracketPlate")
		MeshKit.add_box(root, Vector3(0.034, 0.014, SHELF_DEPTH - 0.03), Vector3(x, -SHELF_THICK - 0.007, (SHELF_DEPTH - 0.03) / 2.0), StationMats.ANTHRACITE, StationMats.metal(), 0.004, "BracketArm")
		MeshKit.add_bar(root, Vector3(x, -SHELF_THICK - 0.15, 0.014), Vector3(x, -SHELF_THICK - 0.014, SHELF_DEPTH - 0.06), 0.02, 0.01, StationMats.ANTHRACITE, StationMats.metal())
		bolts.append([Vector3(x, -SHELF_THICK - 0.03, 0.014), Vector3.BACK])
		bolts.append([Vector3(x, -SHELF_THICK - 0.14, 0.014), Vector3.BACK])
		bolts.append([Vector3(x, 0.0, 0.05), Vector3.UP])
	MeshKit.add_bolts(root, bolts, 0.007, 0.004)
	return root


## Glass jar with dark ridged lid holding a powder. Origin at the jar bottom.
static func jar(powder: Color, glow := 0.0, fill := 0.6) -> Node3D:
	var root := Node3D.new()
	root.name = "Jar"
	var r := 0.042
	var h := 0.11
	var pmat := StationMats.emissive(powder, glow) if glow > 0.0 else StationMats.solid(powder, 0.9)
	MeshKit.add_mesh(root, MeshKit.cylinder(r - 0.004, r - 0.004, h * fill, 16), pmat, Vector3(0, h * fill / 2.0 + 0.002, 0), "Powder")
	MeshKit.add_mesh(root, MeshKit.cylinder(r, r, h, 20), StationMats.glass(), Vector3(0, h / 2.0, 0), "JarGlass")
	var lid_mat := StationMats.solid(StationMats.CHARCOAL, 0.5, 0.4)
	MeshKit.add_mesh(root, MeshKit.cylinder(r + 0.004, r + 0.004, 0.024, 20), lid_mat, Vector3(0, h + 0.012, 0), "Lid")
	for i in 3:
		MeshKit.add_mesh(root, MeshKit.cylinder(r + 0.0065, r + 0.0065, 0.003, 20), lid_mat, Vector3(0, h + 0.004 + i * 0.008, 0))
	return root


# --- lamp -------------------------------------------------------------------

## Articulated desk lamp. Local -X is the reach direction; origin at the base
## bottom. Bolted orange base, twin aluminium arms, orange joint hubs, bell
## shade with an amber bulb and a warm spot light.
static func desk_lamp(reach := 0.52, height := 0.44) -> Node3D:
	var root := Node3D.new()
	root.name = "DeskLamp"
	var bolts := []
	var orange := StationMats.plastic()
	var hub_mat := StationMats.solid(StationMats.ORANGE, 0.6)
	MeshKit.add_box(root, Vector3(0.15, 0.03, 0.15), Vector3(0, 0.015, 0), StationMats.ORANGE, orange, 0.01, "LampBase")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			bolts.append([Vector3(sx * 0.055, 0.03, sz * 0.055), Vector3.UP])
	MeshKit.add_mesh(root, MeshKit.cylinder(0.034, 0.04, 0.04, 16), StationMats.solid(StationMats.CHARCOAL, 0.45, 0.7), Vector3(0, 0.05, 0), "Turret")
	var p0 := Vector3(0, 0.095, 0)
	var p1 := Vector3(-0.07, height, 0)
	var p2 := Vector3(-reach, height - 0.03, 0)
	for z in [-0.016, 0.016]:
		MeshKit.add_bar(root, p0 + Vector3(0, 0, z), p1 + Vector3(0, 0, z), 0.016, 0.008, StationMats.ALU, StationMats.metal())
		MeshKit.add_bar(root, p1 + Vector3(0, 0, z), p2 + Vector3(0, 0, z), 0.014, 0.008, StationMats.ALU, StationMats.metal())
	# spring between the lower arms
	MeshKit.add_bar(root, p0.lerp(p1, 0.15) + Vector3(0.02, 0, 0), p0.lerp(p1, 0.7) + Vector3(0.02, 0, 0), 0.008, 0.008, StationMats.STEEL_DARK, StationMats.metal())
	for p in [p0, p1, p2]:
		var hub := MeshKit.add_mesh(root, MeshKit.cylinder(0.024, 0.024, 0.056, 14), hub_mat, p, "Joint")
		hub.rotation_degrees = Vector3(90, 0, 0)
		var cap := MeshKit.add_mesh(root, MeshKit.cylinder(0.01, 0.01, 0.062, 6), StationMats.solid(StationMats.CHARCOAL, 0.4, 0.8), p)
		cap.rotation_degrees = Vector3(90, 0, 0)
	# head: short neck then bell shade, tipped slightly toward the user
	var head := Node3D.new()
	head.name = "Head"
	head.position = p2
	head.rotation_degrees = Vector3(0, 0, -12)
	root.add_child(head)
	MeshKit.add_mesh(head, MeshKit.cylinder(0.014, 0.014, 0.05, 8), StationMats.solid(StationMats.CHARCOAL, 0.4, 0.8), Vector3(0, -0.03, 0))
	MeshKit.add_mesh(head, MeshKit.cylinder(0.04, 0.042, 0.03, 16), StationMats.solid(StationMats.ORANGE_DARK, 0.6), Vector3(0, -0.06, 0), "ShadeCap")
	var bell := MeshKit.cylinder(0.042, 0.1, 0.1, 20)
	bell.cap_bottom = false
	var shade_mat := StandardMaterial3D.new()
	shade_mat.albedo_color = StationMats.ORANGE
	shade_mat.roughness = 0.6
	shade_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := MeshKit.add_mesh(head, bell, shade_mat, Vector3(0, -0.125, 0), "Shade")
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rim := TorusMesh.new()
	rim.inner_radius = 0.096
	rim.outer_radius = 0.106
	rim.rings = 24
	rim.ring_segments = 6
	var rim_mi := MeshKit.add_mesh(head, rim, StationMats.solid(StationMats.ORANGE_DARK, 0.6), Vector3(0, -0.175, 0), "ShadeRim")
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bulb := SphereMesh.new()
	bulb.radius = 0.032
	bulb.height = 0.05
	bulb.radial_segments = 12
	bulb.rings = 6
	var bulb_mi := MeshKit.add_mesh(head, bulb, StationMats.emissive(StationMats.LAMP_AMBER, LAMP_BULB_GLOW), Vector3(0, -0.13, 0), "Bulb")
	bulb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spot := SpotLight3D.new()
	spot.name = "LampLight"
	spot.light_color = StationMats.LAMP_AMBER
	spot.light_energy = LAMP_ENERGY
	spot.light_specular = LAMP_SPECULAR
	spot.spot_range = LAMP_RANGE
	spot.spot_angle = LAMP_ANGLE
	spot.spot_angle_attenuation = LAMP_ANGLE_ATTEN
	spot.spot_attenuation = LAMP_ATTEN
	spot.shadow_enabled = true
	spot.shadow_blur = 2.5
	spot.shadow_opacity = 0.55
	spot.position = Vector3(0, -0.18, 0)
	spot.rotation_degrees = Vector3(-90, 0, 0)
	head.add_child(spot)
	MeshKit.add_bolts(root, bolts, 0.007, 0.004)
	return root


# --- floor props ------------------------------------------------------------

## Supply crate: cream body, blue-grey band, bolted orange corner bumpers.
static func crate(size := Vector3(0.6, 0.42, 0.44), seed_value := 1) -> Node3D:
	var root := Node3D.new()
	root.name = "Crate"
	var bolts := []
	var body := MeshKit._tint(StationMats.WHITE, 0.96)
	MeshKit.add_box(root, size - Vector3(0.02, 0, 0.02), Vector3(0, size.y / 2.0, 0), body, StationMats.polymer(), 0.02, "CrateBody")
	MeshKit.add_box(root, Vector3(size.x - 0.06, 0.07, size.z + 0.006), Vector3(0, size.y * 0.55, 0), StationMats.TRAY_BLUE, StationMats.plastic(), 0.008, "Band")
	MeshKit.add_box(root, Vector3(size.x * 0.32, 0.05, 0.012), Vector3(0, size.y * 0.25, size.z / 2.0 - 0.006), StationMats.ANTHRACITE, StationMats.metal(), 0.006, "Handle")
	var b := 0.085
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for sy in [0.0, 1.0]:
				var p := Vector3(sx * (size.x / 2.0 - b / 2.0 + 0.008), b / 2.0 + sy * (size.y - b), sz * (size.z / 2.0 - b / 2.0 + 0.008))
				MeshKit.add_box(root, Vector3(b, b, b), p, StationMats.ORANGE, StationMats.plastic(), 0.016, "CrateBumper")
				bolts.append([p + Vector3(0, 0, sz * b / 2.0), Vector3(0, 0, sz)])
	MeshKit.add_bolts(root, bolts, 0.008, 0.004)
	return root


## Open ore bin with a heap of uncracked geodes from the tractor beam.
static func ore_bin(seed_value := 2) -> Node3D:
	var root := Node3D.new()
	root.name = "OreBin"
	var w := 0.62
	var d := 0.46
	var h := 0.36
	var t := 0.03
	var shell := StationMats.TRAY_BLUE
	MeshKit.add_box(root, Vector3(w, 0.04, d), Vector3(0, 0.02, 0), shell, StationMats.plastic(), 0.01, "BinFloor")
	for sz in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(w, h, t), Vector3(0, h / 2.0, sz * (d / 2.0 - t / 2.0)), shell, StationMats.plastic(), 0.01)
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(t, h, d), Vector3(sx * (w / 2.0 - t / 2.0), h / 2.0, 0), shell, StationMats.plastic(), 0.01)
	for sz in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(w + 0.02, 0.035, 0.05), Vector3(0, h, sz * (d / 2.0 - 0.015)), StationMats.ORANGE, StationMats.plastic(), 0.012, "BinRim")
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(0.05, 0.035, d - 0.06), Vector3(sx * (w / 2.0 - 0.015), h, 0), StationMats.ORANGE, StationMats.plastic(), 0.012, "BinRim")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 9:
		var r := rng.randf_range(0.06, 0.09)
		var rock := MeshKit.add_mesh(root, MeshKit.faceted_rock(r, rng.randi(), StationMats.ROCK, 0.8), StationMats.stone(), Vector3(rng.randf_range(-0.19, 0.19), h - 0.04 + rng.randf_range(-0.02, 0.05), rng.randf_range(-0.12, 0.12)), "BinRock")
		rock.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
	return root


## Closed airlock door module for a panel wall, in the wall's local space
## (door bottom on the floor, centred on x = 0). It fills the wall cells in
## x -module_w/2..module_w/2, y BASEBOARD_H..module_h, so the wall should skip
## that area and leave a baseboard gap of door_w + 2 * frame.
## Thick chamfered cream frame, thin terracotta seal, two cream leaves with a
## slate opening handle panel, a dark sill and a small, dim cyan status light.
const DOOR_W := 1.0        # clear opening
const DOOR_H := 2.05
const DOOR_FRAME := 0.13   # frame bar width
const DOOR_DEPTH := 0.1    # frame depth; it stands DOOR_DEPTH - 0.02 out of the wall


static func airlock_door(module_w := 3 * PANEL_W, module_h := BASEBOARD_H + 4 * PANEL_H) -> Node3D:
	var root := Node3D.new()
	root.name = "AirlockDoor"
	var bolts := []
	var hw := DOOR_W / 2.0
	var outer := hw + DOOR_FRAME
	var top := DOOR_H + DOOR_FRAME
	var cream := StationMats.WHITE
	# surround: wall panels in the same rows as the wall, around the frame
	var y := BASEBOARD_H
	while y < module_h - 0.01:
		var ph := minf(PANEL_H, module_h - y)
		for sx in [-1.0, 1.0]:
			var w := module_w / 2.0 - outer
			var cx: float = sx * (outer + w / 2.0)
			MeshKit.add_box(root, Vector3(w - PANEL_GAP, ph - PANEL_GAP, PANEL_T), Vector3(cx, y + ph / 2.0, -PANEL_T / 2.0), StationMats.WHITE_PANEL, StationMats.wall(), 0.006, "Surround")
			MeshKit.add_box(root, Vector3(w, ph, 0.01), Vector3(cx, y + ph / 2.0, -0.012), StationMats.SEAM, StationMats.wall(), 0.0, "Backing")
			for by in [-1.0, 1.0]:
				bolts.append([Vector3(cx + sx * (w / 2.0 - 0.025), y + ph / 2.0 + by * (ph / 2.0 - 0.025), 0.0), Vector3.BACK])
		y += ph
	# lintel panel over the frame
	var lh := module_h - top
	MeshKit.add_box(root, Vector3(2.0 * outer - PANEL_GAP, lh - PANEL_GAP, PANEL_T), Vector3(0, top + lh / 2.0, -PANEL_T / 2.0), StationMats.WHITE_PANEL, StationMats.wall(), 0.006, "Lintel")
	MeshKit.add_box(root, Vector3(2.0 * outer, lh, 0.01), Vector3(0, top + lh / 2.0, -0.012), StationMats.SEAM, StationMats.wall(), 0.0, "Backing")
	# the heavy frame: two posts and a header, deeply chamfered
	var fz := DOOR_DEPTH / 2.0 - 0.02
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(DOOR_FRAME, top, DOOR_DEPTH), Vector3(sx * (hw + DOOR_FRAME / 2.0), top / 2.0, fz), cream, StationMats.polymer(), 0.035, "Frame")
		bolts.append([Vector3(sx * (hw + DOOR_FRAME / 2.0), 0.18, fz + DOOR_DEPTH / 2.0), Vector3.BACK])
		bolts.append([Vector3(sx * (hw + DOOR_FRAME / 2.0), top - 0.18, fz + DOOR_DEPTH / 2.0), Vector3.BACK])
	MeshKit.add_box(root, Vector3(2.0 * outer, DOOR_FRAME, DOOR_DEPTH), Vector3(0, DOOR_H + DOOR_FRAME / 2.0, fz), cream, StationMats.polymer(), 0.035, "Frame")
	# thin terracotta seal just inside the frame
	var seal := 0.018
	for sx in [-1.0, 1.0]:
		MeshKit.add_box(root, Vector3(seal, DOOR_H, 0.03), Vector3(sx * (hw - seal / 2.0), DOOR_H / 2.0, 0.0), StationMats.ORANGE, StationMats.plastic(), 0.005, "Seal")
	MeshKit.add_box(root, Vector3(DOOR_W, seal, 0.03), Vector3(0, DOOR_H - seal / 2.0, 0.0), StationMats.ORANGE, StationMats.plastic(), 0.005, "Seal")
	# two closed leaves, set back, with a fine centre split and an inset plate
	var leaf_w := hw - seal
	var leaf_h := DOOR_H - seal - 0.03
	for sx in [-1.0, 1.0]:
		var cx: float = sx * leaf_w / 2.0
		MeshKit.add_box(root, Vector3(leaf_w - 0.006, leaf_h, 0.04), Vector3(cx, 0.03 + leaf_h / 2.0, -0.025), MeshKit._tint(StationMats.WHITE_PANEL, 0.97), StationMats.wall(), 0.008, "Leaf")
		MeshKit.add_box(root, Vector3(leaf_w - 0.12, leaf_h * 0.42, 0.01), Vector3(cx, 0.03 + leaf_h * 0.73, 0.0), MeshKit._tint(StationMats.WHITE_PANEL, 1.02), StationMats.wall(), 0.004, "LeafPlate")
		MeshKit.add_box(root, Vector3(leaf_w - 0.12, leaf_h * 0.3, 0.01), Vector3(cx, 0.03 + leaf_h * 0.22, 0.0), MeshKit._tint(StationMats.WHITE_PANEL, 1.02), StationMats.wall(), 0.004, "LeafPlate")
	MeshKit.add_box(root, Vector3(0.008, leaf_h, 0.02), Vector3(0, 0.03 + leaf_h / 2.0, -0.04), StationMats.SEAM, StationMats.wall(), 0.0, "Split")
	# slate opening panel with a vertical pull handle on the right leaf
	MeshKit.add_box(root, Vector3(0.11, 0.6, 0.014), Vector3(0.1, 1.05, 0.0), StationMats.ANTHRACITE, StationMats.metal(), 0.006, "HandlePanel")
	MeshKit.add_box(root, Vector3(0.03, 0.4, 0.035), Vector3(0.1, 1.05, 0.02), StationMats.CHARCOAL, StationMats.metal(), 0.01, "Handle")
	# dark sill on the floor
	MeshKit.add_box(root, Vector3(2.0 * outer, 0.025, DOOR_DEPTH), Vector3(0, 0.0125, fz + 0.01), StationMats.BASEBOARD, StationMats.metal(), 0.008, "Sill")
	# small status light beside the door: slate housing, dim cyan lens
	var lx := outer + 0.12
	MeshKit.add_box(root, Vector3(0.08, 0.13, 0.03), Vector3(lx, 1.38, 0.015), StationMats.ANTHRACITE, StationMats.metal(), 0.008, "StatusLightHousing")
	var lens := MeshKit.add_box(root, Vector3(0.04, 0.07, 0.012), Vector3(lx, 1.39, 0.034), StationMats.LED_CYAN, StationMats.emissive(StationMats.LED_CYAN, 0.6), 0.004, "StatusLight")
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	MeshKit.add_bolts(root, bolts, 0.0065, 0.003, StationMats.BOLT_WALL)
	return root


## Rounded vertical trim that closes a wall corner (no dark gap).
static func corner_post(height: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "CornerPost"
	mi.mesh = MeshKit.chamfer_box(Vector3(0.1, height, 0.1), 0.035, StationMats.WHITE_PANEL.darkened(0.04))
	mi.material_override = StationMats.wall()
	mi.position = Vector3(0, height / 2.0, 0)
	return mi
