class_name RoomLight
extends Node3D
## The light of the hangar: the sun falling in through the windows, the warm
## strips under the vault, small lamps where people work, the glow of screens
## and plants, and the air itself. Three levels for slower and faster computers.

enum Quality { LOW, MID, HIGH }

## Hemisphere fill: warm from above, slate from the floor. Low on purpose, so
## the lamps and the sun shape the room.
const AMBIENT := 0.36
## Filmic tone mapping: above 1 bright cream surfaces roll off softly instead
## of clipping to white.
const TONEMAP_WHITE := 4.0
const EXPOSURE := 1.18
const SUN_DIR := Vector3(0.55, -0.36, 0.75)       # the way the sunlight travels
const SUN_COLOUR := Color("ffdcb0")
const STRIP_COLOUR := Color("ffe2b8")
const SKY_COLOUR := Color("a9c1ea")
const LAMP_COLOUR := Color("ffcf94")
const STRIP_X := 2.88
const BLOCKER_LAYER := 1 << 9                     # the hull that keeps the sun out (seen by the sun only)
const SHADE_LAYER := 1 << 10                      # furniture the sun never reaches: not drawn into its shadow map
const WINDOW := Vector2(2.40, 1.50)               # opening of a panorama window, its corner radius, the porthole's radius
const WINDOW_R := 0.24
const PORT_R := 0.43

var environment: Environment
var sun: DirectionalLight3D
var key: DirectionalLight3D
var quality := Quality.MID
var power := 1.0
var hall: Node3D                                  # the workshop's own lamps (out of sight from another room)
var _strips: Array[Light3D] = []
var _fills: Array[Light3D] = []
var _powered := {}                                # ship lamps -> their full energy
var _failing := {}                                # lamps and glowing materials -> how strong they are, while the film turns them off


func build() -> void:
	_build_environment()
	_build_sun()
	hall = Node3D.new()
	hall.name = "Hall"
	add_child(hall)
	_build_strips()
	_build_windows()
	_build_corners()
	set_quality(quality)


func set_quality(q: int) -> void:
	quality = clampi(q, Quality.LOW, Quality.HIGH) as Quality
	var e := environment
	e.ssao_enabled = quality >= Quality.MID
	e.ssil_enabled = quality == Quality.HIGH
	e.volumetric_fog_enabled = quality == Quality.HIGH
	e.glow_enabled = true
	key.shadow_enabled = true
	# this light is faint and its shadows are soft: a second, finer map of the whole room shows no difference
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if quality == Quality.HIGH else DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_enabled = true
	for l in _strips:
		l.visible = quality >= Quality.MID
	for l in _fills:
		l.visible = quality == Quality.LOW
	var soft: int = [RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][quality]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][quality], true)


## The ship's own lamps go down with its energy (0 .. 1); the sun does not care.
func set_power(level: float) -> void:
	power = clampf(level, 0.0, 1.0)
	for l: Light3D in _powered:
		_dim(l)


func _dim(l: Light3D) -> void:
	l.light_energy = float(_powered[l]) * lerpf(0.28, 1.0, power)


## The opening film: the lamps of the hall go out and come back, a quarter of
## it at a time (window left and right, airlock left and right; 0 .. 1). With
## all of them at 1 everything is as it was.
func set_quarters(q: Array) -> void:
	var whole := q.all(func(k: float) -> bool: return k >= 1.0)
	if _failing.is_empty():
		if whole:
			return
		_note_failing()
	var all := 0.0
	for k: float in q:
		all += k / q.size()
	for thing: Variant in _failing:
		if not is_instance_valid(thing):
			continue
		if thing is Light3D:
			var p := (thing as Light3D).global_position
			var on := float(q[(0 if p.x < 0.0 else 1) + (0 if p.z < Hangar.MID_Z else 2)])
			(thing as Light3D).light_energy = float(_failing[thing]) * (lerpf(0.38, 1.0, all) if _is_sky(thing) else on)
		elif thing is BaseMaterial3D:
			(thing as BaseMaterial3D).emission_energy_multiplier = float(_failing[thing]) * all
	key.light_energy = float(_failing[key]) * lerpf(0.05, 1.0, all)
	# with the ambient light taken from a sky this is what scales it; ambient_light_energy does nothing
	environment.background_energy_multiplier = lerpf(0.20, 1.0, all)
	if whole:
		_failing.clear()


func _is_sky(l: Light3D) -> bool:
	return l.name.begins_with("Window") or l.name.begins_with("Porthole")


## Every lamp but the sun, and everything that glows by itself.
func _note_failing() -> void:
	var room := get_parent()
	for l: Light3D in room.find_children("*", "Light3D", true, false):
		if l == sun or (room as WorkshopRoom).outside.is_ancestor_of(l) or l is DirectionalLight3D and l != key:
			continue
		_failing[l] = l.light_energy
	for mi: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		for i in (mi.mesh.get_surface_count() if mi.mesh != null else 0):
			var m := mi.get_active_material(i) as BaseMaterial3D
			if m != null and m.emission_enabled:
				_failing[m] = m.emission_energy_multiplier


func _build_environment() -> void:
	var env := Environment.new()
	environment = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10151f")
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("f0dcc0")
	sky_mat.sky_horizon_color = Color("cfcbd2")
	sky_mat.ground_horizon_color = Color("9fa9bd")
	sky_mat.ground_bottom_color = Color("5c6b88")
	sky_mat.sun_angle_max = 0.0
	sky_mat.energy_multiplier = AMBIENT
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = EXPOSURE
	env.tonemap_white = TONEMAP_WHITE
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.10
	env.glow_intensity = 0.45
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# contact shadows
	env.ssao_radius = 0.55
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssao_detail = 0.35
	env.ssao_light_affect = 0.12
	env.ssil_radius = 2.6
	env.ssil_intensity = 0.8
	# dust in the air: the sun draws beams in it
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color("dfe3ee")
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 22.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_gi_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.name = "Air"
	we.environment = env
	add_child(we)


func _build_sun() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = SUN_COLOUR
	sun.light_energy = 4.6
	sun.light_volumetric_fog_energy = 2.2
	sun.light_specular = 0.6
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.6
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 26.0
	# the fine map reaches as far as one looks at the floor, and it melts into
	# the coarse one: their border cut shadows off along a straight line
	sun.directional_shadow_split_1 = 0.25
	sun.directional_shadow_blend_splits = true
	sun.shadow_caster_mask = 0xFFFFF & ~SHADE_LAYER
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, SUN_DIR, Vector3.UP)
	# soft light from straight above: gives everything on the floor its shadow
	key = DirectionalLight3D.new()
	key.name = "KeyLight"
	key.light_color = Color("fff0dc")
	key.light_energy = 0.30
	key.light_specular = 0.2
	key.light_volumetric_fog_energy = 0.0
	key.shadow_enabled = true
	key.shadow_blur = 3.0
	key.shadow_opacity = 0.85
	key.shadow_caster_mask = 0xFFFFF & ~BLOCKER_LAYER
	key.directional_shadow_max_distance = 18.0
	key.directional_shadow_split_1 = 0.25
	key.directional_shadow_blend_splits = true
	key.rotation_degrees = Vector3(-72, -22, 0)
	add_child(key)
	var hull := MeshInstance3D.new()
	hull.name = "SunBlocker"
	hull.mesh = blocker_mesh()
	hull.layers = BLOCKER_LAYER
	hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(hull)


## The sun's map holds the whole room twice, every frame. What stands where no
## sunbeam comes changes nothing in it: `root`'s models there are left out.
func spare_the_sun(root: Node3D) -> void:
	if not root.is_inside_tree():                   # nobody knows yet where it stands
		return
	for gi: GeometryInstance3D in root.find_children("*", "GeometryInstance3D", true, false):
		if gi.layers == 1 and not in_the_sun((gi.global_transform * gi.get_aabb()).grow(SWAY)):
			gi.layers = SHADE_LAYER


const SWAY := 0.4                                 # a chair turns, a lamp swings

## Whether the sun can touch anything in `box` (room space), coming in through
## the openings of the window wall.
static func in_the_sun(box: AABB) -> bool:
	var slope := SUN_DIR / SUN_DIR.z
	var seen := Rect2()
	for i in 8:                                      # where the box lies on the window wall, looked at along the beams
		var p := box.get_endpoint(i)
		var q := p - slope * (p.z - Hangar.WIN_Z)
		seen = Rect2(q.x, q.y, 0, 0) if i == 0 else seen.expand(Vector2(q.x, q.y))
	for w: Vector2 in Hangar.WINDOWS + [Hangar.PORTHOLE]:
		var half := WINDOW / 2.0 if w != Hangar.PORTHOLE else Vector2.ONE * PORT_R
		if Rect2(Vector2((w.x + w.y) / 2.0, Hangar.WIN_CY) - half, half * 2.0).grow(0.1).intersects(seen):
			return true
	return false


## A closed box round the hangar with the window openings cut out. Never seen:
## it only casts the sun's shadow, so the sunlight comes in through the glass.
static func blocker_mesh() -> ArrayMesh:
	var z0 := Hangar.WIN_Z - 0.16
	var z1 := Hangar.DOOR_Z + Hangar.ALCOVE_D + 0.25
	var holes := []
	for w: Vector2 in Hangar.WINDOWS:
		holes.append([(w.x + w.y) / 2.0, WINDOW / 2.0, WINDOW_R])
	holes.append([(Hangar.PORTHOLE.x + Hangar.PORTHOLE.y) / 2.0, Vector2.ONE * PORT_R, PORT_R])
	return hull_mesh(AABB(Vector3(-Hangar.HALF_W - 0.25, -0.3, z0), Vector3(Hangar.HALL_W + 0.5, Hangar.HALL_H + 0.6, z1 - z0)), holes)


## Such a box for any room: `holes` in its -Z side as [x, half size, corner
## radius], `skylight` = half width of a square opening in the middle of its top.
static func hull_mesh(box: AABB, holes: Array, skylight := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x0 := box.position.x
	var x1 := box.end.x
	var y0 := box.position.y
	var y1 := box.end.y
	var z0 := box.position.z
	var z1 := box.end.z
	var x := x0
	for h: Array in holes:
		var c: float = h[0]
		var half: Vector2 = h[1]
		_quad(st, Vector3(x, y0, z0), Vector3(c - half.x, y0, z0), Vector3(c - half.x, y1, z0), Vector3(x, y1, z0))
		_quad(st, Vector3(c - half.x, y0, z0), Vector3(c + half.x, y0, z0), Vector3(c + half.x, Hangar.WIN_CY - half.y, z0), Vector3(c - half.x, Hangar.WIN_CY - half.y, z0))
		_quad(st, Vector3(c - half.x, Hangar.WIN_CY + half.y, z0), Vector3(c + half.x, Hangar.WIN_CY + half.y, z0), Vector3(c + half.x, y1, z0), Vector3(c - half.x, y1, z0))
		for sx in [-1.0, 1.0]:                       # the rounded corners
			for sy in [-1.0, 1.0]:
				var tip := Vector3(c + sx * half.x, Hangar.WIN_CY + sy * half.y, z0)
				var mid := Vector3(tip.x - sx * h[2], tip.y - sy * h[2], z0)
				for i in 6:
					var a := i * PI / 12.0
					var b := (i + 1) * PI / 12.0
					st.add_vertex(tip)
					st.add_vertex(mid + Vector3(sx * cos(a), sy * sin(a), 0) * float(h[2]))
					st.add_vertex(mid + Vector3(sx * cos(b), sy * sin(b), 0) * float(h[2]))
		x = c + half.x
	_quad(st, Vector3(x, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x, y1, z0))
	_quad(st, Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0))
	_quad(st, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0))
	if skylight > 0.0:
		var c := box.get_center()
		_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, c.z - skylight), Vector3(x0, y1, c.z - skylight))
		_quad(st, Vector3(x0, y1, c.z + skylight), Vector3(x1, y1, c.z + skylight), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
		_quad(st, Vector3(x0, y1, c.z - skylight), Vector3(c.x - skylight, y1, c.z - skylight), Vector3(c.x - skylight, y1, c.z + skylight), Vector3(x0, y1, c.z + skylight))
		_quad(st, Vector3(c.x + skylight, y1, c.z - skylight), Vector3(x1, y1, c.z - skylight), Vector3(x1, y1, c.z + skylight), Vector3(c.x + skylight, y1, c.z + skylight))
	else:
		_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1))
	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for p in [a, b, c, a, c, d]:
		st.add_vertex(p)


func _build_strips() -> void:
	# the two long rows of ceiling lights, as real areas
	for sx in [-1.0, 1.0]:
		for k in 2:
			var z := Hangar.MID_Z + (k - 0.5) * Hangar.HALL_D * 0.5
			var l := area("Strip%s%d" % ["L" if sx < 0 else "R", k], STRIP_COLOUR, 1.5, 6.5, Vector2(0.26, Hangar.HALL_D * 0.46), Vector3(sx * STRIP_X, Hangar.HALL_H - 0.12, z), Vector3(-90, 0, 0))
			_strips.append(l)
			_powered[l] = l.light_energy
			for dz in [-1.4, 1.4]:                    # plain lamps instead, on slow computers
				var f := omni("StripFill%s%d%s" % ["L" if sx < 0 else "R", k, "A" if dz < 0 else "B"], STRIP_COLOUR, 0.42, 5.4, Vector3(sx * STRIP_X, 4.1, z + dz))
				_fills.append(f)
				_powered[f] = f.light_energy


func _build_windows() -> void:
	# the cool light of the sky: each opening is a soft lamp facing in
	for k in Hangar.WINDOWS.size():
		var w: Vector2 = Hangar.WINDOWS[k]
		var at := Vector3((w.x + w.y) / 2.0, Hangar.WIN_CY, Hangar.WIN_Z + 0.05)
		_strips.append(area("WindowSky%d" % k, SKY_COLOUR, 1.1, 5.5, WINDOW, at, Vector3(0, 180, 0)))
		_fills.append(omni("WindowLight%d" % k, SKY_COLOUR, 0.4, 4.0, at + Vector3(0, 0, 0.6)))
	var p := Vector3((Hangar.PORTHOLE.x + Hangar.PORTHOLE.y) / 2.0, Hangar.WIN_CY, Hangar.WIN_Z + 0.05)
	_strips.append(area("PortholeSky", SKY_COLOUR, 0.4, 3.4, Vector2.ONE * PORT_R * 1.7, p, Vector3(0, 180, 0)))
	_fills.append(omni("PortholeLight", SKY_COLOUR, 0.26, 2.6, p + Vector3(0, 0, 0.4)))


func _build_corners() -> void:
	# the work light: a warm pool over the bench island
	var work := SpotLight3D.new()
	work.name = "WorkLight"
	work.light_color = LAMP_COLOUR
	work.light_energy = 3.4
	work.light_specular = 0.35
	work.light_volumetric_fog_energy = 0.8
	work.spot_range = 6.5
	work.spot_angle = 30.0
	work.spot_angle_attenuation = 1.6
	work.spot_attenuation = 0.6
	work.shadow_enabled = true
	work.shadow_blur = 2.2
	work.shadow_opacity = 0.8
	work.shadow_caster_mask = 0xFFFFF & ~BLOCKER_LAYER
	hall.add_child(work)
	work.look_at_from_position(Vector3(0.5, 4.5, 1.3), Vector3(0.0, 0.7, -0.05), Vector3.FORWARD)
	_powered[work] = work.light_energy
	omni("DoorFill", Color("ffe6c8"), 0.35, 3.6, Vector3(0.0, 3.0, Hangar.DOOR_Z - 1.1))
	for k in Hangar.ALCOVES.size():
		var a: Vector2 = Hangar.ALCOVES[k]
		omni("AlcoveLight%d" % k, STRIP_COLOUR, 0.55, 3.0, Vector3((a.x + a.y) / 2.0, 2.45, Hangar.DOOR_Z + 0.75))


# --- lamps -----------------------------------------------------------------------------

## A small lamp of a room: it dims with the ship's energy like the others.
func lamp(n: String, colour: Color, energy: float, reach: float, at: Vector3, parent: Node3D) -> OmniLight3D:
	var l := omni(n, colour, energy, reach, at, parent)
	_powered[l] = energy
	l.tree_exiting.connect(func() -> void: _powered.erase(l))      # the glow of a crystal goes when the crystal is read
	_dim(l)
	return l


## A soft area lamp of a room; on slow computers a plain lamp in its place.
## `ship` lamps dim with the energy, the light of the sky does not.
func area_lamp(n: String, colour: Color, energy: float, reach: float, size: Vector2, at: Vector3, turn: Vector3, parent: Node3D, ship: bool) -> Node3D:
	var hold := Node3D.new()
	hold.name = n
	parent.add_child(hold, true)
	var a := area("Area", colour, energy, reach, size, at, turn, hold)
	var f := omni("Fill", colour, energy * 0.42, reach * 0.95, at + Basis.from_euler(turn * PI / 180.0) * Vector3(0, 0, -0.5), hold)
	a.visible = quality >= Quality.MID
	f.visible = quality == Quality.LOW
	_strips.append(a)
	_fills.append(f)
	if ship:
		for l: Light3D in [a, f]:
			_powered[l] = l.light_energy
			_dim(l)
	return hold


func omni(n: String, colour: Color, energy: float, reach: float, at: Vector3, parent: Node3D = null) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = n
	l.light_color = colour
	l.light_energy = energy
	l.omni_range = reach
	l.position = at
	l.light_volumetric_fog_energy = 0.25
	(parent if parent != null else hall).add_child(l)
	return l


func area(n: String, colour: Color, energy: float, reach: float, size: Vector2, at: Vector3, turn: Vector3, parent: Node3D = null) -> AreaLight3D:
	var l := AreaLight3D.new()
	l.name = n
	l.light_color = colour
	l.light_energy = energy
	l.area_range = reach
	l.area_size = size
	l.position = at
	l.rotation_degrees = turn
	l.light_specular = 0.4
	l.light_volumetric_fog_energy = 0.3
	(parent if parent != null else hall).add_child(l)
	return l
