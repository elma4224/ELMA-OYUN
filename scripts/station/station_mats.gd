class_name StationMats
extends RefCounted
## Shared palette and materials for the station look (stylised, clean, not grungy).
## Meshes built by MeshKit carry their colour in vertex colours, so one material
## per surface *type* (matte polymer, plastic, metal) serves every colour.

# Soft, eye-friendly palette: warm greige walls, cream bench, terracotta-apricot
# orange, mid steel greys instead of black, slate floor. Nothing pure white or black.
const WHITE := Color("d6d0c4")       # bench top and white bodies: matte warm cream-beige
const WHITE_PANEL := Color("d2cec6") # wall panels: warm matte light greige
const SEAM := Color("9b968d")        # shallow panel seams, soft grey
const ORANGE := Color("c96f40")      # soft terracotta-apricot orange
const ORANGE_DARK := Color("a95a33")
const SOCKET_RED := Color("b5553c")
const ANTHRACITE := Color("454d57")  # mid-dark steel grey: pipes, vent, rack panel
const CHARCOAL := Color("383e46")    # bolts, grips, small frames
const ALU := Color("a9afb6")
const STEEL_DARK := Color("525a64")
const RUBBER := Color("2a2f35")
const FLOOR := Color("344354")       # muted slate blue
const BASEBOARD := Color("59616b")
const MAT_SLATE := Color("3b414a")   # work mat
const MAT_GRID := Color("58606b")
const TRAY_BLUE := Color("4a5a74")   # blue-grey sorting tray
const BOLT_WALL := Color("aaa59c")   # wall rivets, close to the panel tone

const LED_YELLOW := Color("f2cf6b")
const LED_CYAN := Color("6fd6dc")
const LAMP_AMBER := Color("ffd6a3")

# powders in the shelf jars
const POWDER_AMBER := Color("e0a050")
const POWDER_WHITE := Color("ecebe6")
const POWDER_CYAN := Color("74d3d6")

const ROCK := Color("74767c")
const ROCK_INNER := Color("55585e")  # geode hollow: plain dark grey matte stone
const ROCK_RIM := Color("a4a6ab")

# --- glare tuning: the large matte surfaces under the warm desk lamp ---------
# Rough, low-specular values so the lamp leaves a soft warm sheen on them, never
# a plastic-like highlight. Crystal faces (Minerals) keep their own glossy values.
const POLYMER_ROUGH := 0.82        # tabletop, crates, cabinet, white bodies
const SHELL_ROUGH := 0.88          # geode shells and the chips that fly off them
const MATTE_SPECULAR := 0.26       # metallic_specular of every surface above (Godot default 0.5)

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
		m.roughness = POLYMER_ROUGH
		m.metallic = 0.0
		m.metallic_specular = MATTE_SPECULAR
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


## Vertex-coloured faceted stone (geode shells, chips).
static func stone() -> Material:
	return _cached("stone", func():
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = SHELL_ROUGH
		m.metallic_specular = MATTE_SPECULAR
		return m)


## Plain single-colour material for primitive meshes (cylinders, spheres...).
static func solid(col: Color, rough := 0.7, metallic := 0.0) -> Material:
	return _cached("solid_%s_%.2f_%.2f" % [col.to_html(false), rough, metallic], func():
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metallic
		return m)
