class_name StationMats
extends RefCounted
## Shared palette of the station look (stylised, clean, not grungy). The
## surfaces themselves are baked into the Blender models.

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
const TRAY_BLUE := Color("4a5a74")   # blue-grey sorting tray
const BOLT_WALL := Color("aaa59c")   # wall rivets, close to the panel tone

const LED_YELLOW := Color("f2cf6b")
const LED_CYAN := Color("6fd6dc")
const LAMP_AMBER := Color("ffd6a3")

const ROCK := Color("74767c")
const ROCK_RIM := Color("a4a6ab")

# --- glare tuning: the large matte surfaces under the warm desk lamp ---------
# Rough, low-specular values so the lamp leaves a soft warm sheen on them, never
# a plastic-like highlight. Crystal faces (Minerals) keep their own glossy values.
const MATTE_SPECULAR := 0.26       # metallic_specular of every surface above (Godot default 0.5)
