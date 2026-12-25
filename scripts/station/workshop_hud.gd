class_name WorkshopHud
extends CanvasLayer
## The quiet marks in the middle of the picture. While walking: a small cream
## dot, and under it a small card with what E does there. At the bench: no
## dot, only "Kalk [Q]" in the lower left corner. Nothing here takes clicks.

const DOT_COL := Color(0.945, 0.914, 0.855, 0.85)
const DOT_RIM := Color(0.149, 0.204, 0.29, 0.7)      # ink rim: reads on light walls
const DOT_SIZE := 7.0
const BENCH_HINT := "Kalk [Q]"

var dot: Panel
var hint: Label
var stand: Label
var told := false                      # the keys are told elsewhere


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
	sb.set_corner_radius_all(ceili(DOT_SIZE / 2.0))
	sb.anti_aliasing = true
	dot.add_theme_stylebox_override("panel", sb)
	dot.set_anchors_preset(Control.PRESET_CENTER)
	dot.offset_left = -DOT_SIZE / 2.0
	dot.offset_top = -DOT_SIZE / 2.0
	dot.offset_right = DOT_SIZE / 2.0
	dot.offset_bottom = DOT_SIZE / 2.0
	root.add_child(dot)
	hint = _slip("Hint", 20)
	hint.set_anchors_preset(Control.PRESET_CENTER)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = 26
	root.add_child(hint)
	stand = _slip("Stand", 18)
	stand.text = BENCH_HINT
	stand.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	stand.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stand.offset_left = 26
	stand.offset_top = -20
	stand.offset_bottom = -20
	root.add_child(stand)
	show_none()


## The player chose another text size.
func refresh_size() -> void:
	hint.add_theme_font_size_override("font_size", UiKit.px(20))
	stand.add_theme_font_size_override("font_size", UiKit.px(18))
	hint.reset_size()
	stand.reset_size()


func _slip(node_name: String, size: int) -> Label:
	var l := UiKit.text("", size, UiKit.INK, UiKit.STRONG)
	l.name = node_name
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_stylebox_override("normal", UiKit.slip_box(Vector2(17, 7), 16.0))
	return l


## Walking: the dot, and `text` under it (empty hides the hint). [E] and [Q]
## stand for the player's own keys.
func show_walk(text: String) -> void:
	text = KeyMap.fill(text)
	dot.visible = true
	if hint.text != text:
		hint.text = text
		hint.reset_size()
	hint.visible = text != ""
	stand.visible = false


## At the bench: only the quiet "Kalk [Q]" in the corner, unless the slip with
## the keys lies there and says it (KeySlip).
func show_bench() -> void:
	dot.visible = false
	hint.visible = false
	stand.text = KeyMap.fill(BENCH_HINT)
	stand.reset_size()
	stand.visible = not told


## Whether something else says how to get up.
func set_told(on: bool) -> void:
	told = on
	if on:
		stand.visible = false


## While the camera glides or a page lies open: nothing.
func show_none() -> void:
	dot.visible = false
	hint.visible = false
	stand.visible = false
