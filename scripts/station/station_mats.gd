class_name StationMats
extends RefCounted
## Shared palette and materials for the station look (stylised, clean, not grungy).
## Meshes built by MeshKit carry their colour in vertex colours, so one material
## per surface *type* (matte polymer, plastic, metal) serves every colour.

const WHITE := Color("d9d5cc")       # off-white / light cream-grey polymer
const WHITE_PANEL := Color("c9c5bd")
const ORANGE := Color("e66f2a")      # safety orange
const ORANGE_DARK := Color("c25620")
const SOCKET_RED := Color("d9442a")
const ANTHRACITE := Color("3b3f47")
const CHARCOAL := Color("2a2d33")
const ALU := Color("a7adb5")
const STEEL_DARK := Color("4a4f58")
const RUBBER := Color("26282d")
const FLOOR := Color("1d2749")       # dark navy-blue floor
const MAT_BLACK := Color("24262c")
const TRAY_BLUE := Color("22356e")
const SEAM := Color("8f8b84")

const LED_YELLOW := Color("ffd23f")
const LED_CYAN := Color("3fe6f0")
const LAMP_AMBER := Color("ffc27a")

const CRYSTAL_YELLOW := Color("ffd447")
const CRYSTAL_CYAN := Color("5fe3f2")
const CRYSTAL_WHITE := Color("f2f2ee")
const ROCK := Color("6c6f77")
const ROCK_INNER := Color("3e414a")
const ROCK_RIM := Color("9fa2a9")

static var _cache := {}


static func _cached(key: String, maker: Callable) -> Material:
	if not _cache.has(key):
		_cache[key] = maker.call()
	return _cache[key]


## Vertex-coloured matte polymer (walls, bench, white bodies).
static func polymer() -> Material:
	return _cached("polymer", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.72
		m.metallic = 0.0
		return m)


## Vertex-coloured plastic / rubber (orange parts, tray, handles).
static func plastic() -> Material:
	return _cached("plastic", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.6
		m.metallic = 0.0
		return m)


## Vertex-coloured metal (frames, pipes, bolts, lamp arm).
static func metal() -> Material:
	return _cached("metal", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.4
		m.metallic = 0.82
		return m)


## Vertex-coloured faceted stone.
static func stone() -> Material:
	return _cached("stone", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.85
		return m)


## Plain single-colour material for primitive meshes (cylinders, spheres...).
static func solid(col: Color, rough := 0.7, metallic := 0.0) -> Material:
	return _cached("solid_%s_%.2f_%.2f" % [col.to_html(false), rough, metallic], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metallic
		return m)


## Glowing material (LEDs, lamp bulb, stars).
static func emissive(col: Color, energy := 2.0) -> Material:
	return _cached("emit_%s_%.2f" % [col.to_html(false), energy], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		m.roughness = 0.4
		return m)


## Crystal: faceted, slightly glossy, softly glowing from inside.
static func crystal(col: Color) -> Material:
	return _cached("crystal_%s" % col.to_html(false), func():
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.22
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.55
		return m)


static func glass() -> Material:
	return _cached("glass", func():
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.8, 0.9, 1.0, 0.08)
		m.roughness = 0.05
		m.metallic = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


## Yellow / black diagonal hazard stripes (hammer collar).
static func hazard() -> Material:
	return _cached("hazard", func():
		var m := StandardMaterial3D.new()
		m.albedo_texture = stripe_texture(Color("f2c230"), CHARCOAL, 64, 16)
		m.roughness = 0.6
		m.uv1_scale = Vector3(4, 1, 1)
		return m)


## Thin orange warning stripes on transparent ground (wall decals).
static func warning_decal() -> Material:
	return _cached("warning", func():
		var m := StandardMaterial3D.new()
		m.albedo_texture = stripe_texture(ORANGE, Color(0, 0, 0, 0), 64, 12)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.roughness = 0.7
		return m)


static func stripe_texture(a: Color, b: Color, size: int, period: int) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			img.set_pixel(x, y, a if ((x + y) % period) < period / 2 else b)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
