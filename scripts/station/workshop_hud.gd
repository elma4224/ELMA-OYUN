class_name WorkshopHud
extends CanvasLayer
## Very quiet on-screen hints for the workshop. While walking: a small soft
## cream dot in the middle of the screen, with a short hint under it only when
## it points at something that can be used. At the bench: no dot, a small
## "Kalk [Q]" in the lower left corner. Nothing here takes mouse clicks.

const DOT_COL := Color(0.839, 0.816, 0.769, 0.62)   # #D6D0C4, low opacity
const DOT_RIM := Color(0.18, 0.2, 0.235, 0.45)       # faint slate rim: reads on light walls
const DOT_SIZE := 6.0
const TEXT_COL := Color("e6e0d5")                   # warm cream, never pure white
const OUTLINE_COL := Color(0.18, 0.2, 0.235, 0.72)   # soft slate edge: reads on walls and floor
const SHADOW_COL := Color(0.12, 0.14, 0.17, 0.22)
const HINT_SIZE := 17
const BENCH_HINT := "Kalk [Q]"

var dot: Panel
var hint: Label
var stand: Label


func _init() -> void:
	layer = 5
	var root := Control.new()
	root.name = "Root"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	dot = Panel.new()
	dot.name = "Dot"
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = DOT_COL
	sb.border_color = DOT_RIM
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(int(DOT_SIZE / 2.0))
	sb.anti_aliasing = true
	dot.add_theme_stylebox_override("panel", sb)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -DOT_SIZE / 2.0
	dot.offset_top = -DOT_SIZE / 2.0
	dot.offset_right = DOT_SIZE / 2.0
	dot.offset_bottom = DOT_SIZE / 2.0
	root.add_child(dot)
	hint = _label("Hint", HINT_SIZE)
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.offset_left = -220
	hint.offset_right = 220
	hint.offset_top = 16
	hint.offset_bottom = 44
	root.add_child(hint)
	stand = _label("Stand", 16)
	stand.text = BENCH_HINT
	stand.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stand.offset_left = 26
	stand.offset_right = 226
	stand.offset_top = -48
	stand.offset_bottom = -22
	stand.modulate.a = 0.85
	root.add_child(stand)
	show_none()


func _label(node_name: String, size: int) -> Label:
	var l := Label.new()
	l.name = node_name
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TEXT_COL)
	l.add_theme_color_override("font_outline_color", OUTLINE_COL)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_shadow_color", SHADOW_COL)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l


## Walking: the dot, and `text` under it (empty hides the hint).
func show_walk(text: String) -> void:
	dot.visible = true
	hint.text = text
	hint.visible = text != ""
	stand.visible = false


## At the bench: only the quiet "Kalk [Q]" in the corner.
func show_bench() -> void:
	dot.visible = false
	hint.visible = false
	stand.visible = true


## While the camera glides: nothing.
func show_none() -> void:
	dot.visible = false
	hint.visible = false
	stand.visible = false
