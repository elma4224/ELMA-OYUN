class_name UiKit
extends RefCounted
## The look of every menu: the printed parts catalogue of the Eklips. Cream
## stock, navy ink, brick orange as the second plate; big, calm type. Screens
## are put together only from the pieces made here, so they stay one family.

const PAPER := Color("ede4d3")
const SLIP := Color("f1e9da")
const SHADE := Color("e2d6c0")
const INK := Color("26344a")
const INK_SOFT := Color("4a5a74")
const ORANGE := Color("b85a2c")          # text and marks on paper (dark enough to read)
const ORANGE_FILL := Color("c96f40")
const GREEN := Color("55713f")
const PURPLE := Color("71539c")
const TEAL := Color("35666d")
const VEIL := Color(0.075, 0.10, 0.15, 0.58)
const SPEAKER := {"zib": Color("7d5fae"), "zub": Color("5f4a8a"), "zab": Color("9a72c0")}

const FONT_DIR := "res://assets/fonts/"
const HEAD := "BarlowCondensed-SemiBold"
const HEAD_BOLD := "BarlowCondensed-Bold"
const BODY := "Barlow-Medium"
const STRONG := "Barlow-SemiBold"
const HAND := "PatrickHand-Regular"
const ZUVA := "Zuva"

## Text size chosen in the settings (1 = normal).
static var text_scale := 1.0
static var _theme: Theme
static var _theme_scale := 0.0
static var _fonts := {}
static var _stamp_mat: ShaderMaterial


static func px(size: float) -> int:
	return roundi(size * text_scale)


static func font(n: String) -> Font:
	if not _fonts.has(n):
		_fonts[n] = load(FONT_DIR + n + ".ttf")
	return _fonts[n]


static func art(n: String) -> Texture2D:
	return load("res://assets/ui/%s.png" % n)


## A catalogue picture ("tool_mallet", "min_ruby" ...), or null when there is none.
static func pic(n: String) -> Texture2D:
	var p := "res://assets/ui/pics/%s.png" % n
	return load(p) if ResourceLoader.exists(p) else null


## The picture on a memory card, or null.
static func memory_pic(id: String) -> Texture2D:
	var p := "res://assets/ui/memories/%s.png" % id
	return load(p) if ResourceLoader.exists(p) else null


# --- boxes -----------------------------------------------------------------------------

static func sheet_box(pad := Vector2(34, 26)) -> InkBox:
	return InkBox.make(art("sheet"), 30.0, 56.0, Color.WHITE, pad)


static func slip_box(pad := Vector2(14, 9)) -> InkBox:
	return InkBox.make(art("slip"), 18.0, 22.0, Color.WHITE, pad)


static func card_box(pad := Vector2(16, 12), tint := Color.WHITE) -> InkBox:
	return InkBox.make(art("card"), 18.0, 8.0, tint, pad)


static func block_box(colour: Color, pad := Vector2(18, 9)) -> InkBox:
	return InkBox.make(art("block"), 20.0, 0.0, colour, pad)


static func frame_box(colour: Color, kind := "frame", pad := Vector2(18, 9)) -> InkBox:
	return InkBox.make(art(kind), 20.0, 0.0, colour, pad)


static func empty_box(pad := Vector2.ZERO) -> StyleBoxEmpty:
	var b := StyleBoxEmpty.new()
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	return b


static func line_box(colour: Color, width := 1.5) -> StyleBoxLine:
	var b := StyleBoxLine.new()
	b.color = colour
	b.thickness = maxi(1, roundi(width))
	return b


# --- theme -----------------------------------------------------------------------------

## The theme every menu root carries (rebuilt when the text size changes).
static func theme() -> Theme:
	if _theme != null and is_equal_approx(_theme_scale, text_scale):
		return _theme
	var t := Theme.new()
	_theme = t
	_theme_scale = text_scale
	t.default_font = font(BODY)
	t.default_font_size = px(19)
	t.set_color("font_color", "Label", INK)
	_button_style(t, "Button", "block")
	for v in ["FrameButton", "QuietButton", "TabButton", "RowButton", "CardButton"]:
		t.set_type_variation(v, "Button")
	_button_style(t, "FrameButton", "frame")
	# quiet: only underlined text
	for s in ["normal", "disabled"]:
		t.set_stylebox(s, "QuietButton", empty_box(Vector2(8, 6)))
	t.set_stylebox("hover", "QuietButton", empty_box(Vector2(8, 6)))
	t.set_stylebox("pressed", "QuietButton", empty_box(Vector2(8, 6)))
	t.set_stylebox("focus", "QuietButton", frame_box(ORANGE_FILL, "frame", Vector2(8, 6)))
	_button_colours(t, "QuietButton", INK, ORANGE, ORANGE, Color(INK, 0.45))
	# index tabs
	var tab := InkBox.make(art("tab"), 22.0, 8.0, Color.WHITE, Vector2(20, 8))
	var tab_back := InkBox.make(art("tab"), 22.0, 8.0, Color("d3c6ae"), Vector2(20, 8))
	var tab_over := InkBox.make(art("tab"), 22.0, 8.0, Color("e2d5bd"), Vector2(20, 8))
	t.set_stylebox("normal", "TabButton", tab_back)
	t.set_stylebox("hover", "TabButton", tab_over)
	t.set_stylebox("pressed", "TabButton", tab)
	t.set_stylebox("hover_pressed", "TabButton", tab)
	t.set_stylebox("disabled", "TabButton", tab_back)
	t.set_stylebox("focus", "TabButton", empty_box())
	_button_colours(t, "TabButton", INK_SOFT, INK, INK, Color(INK, 0.4))
	# rows and cards that can be picked
	t.set_stylebox("normal", "RowButton", empty_box(Vector2(10, 7)))
	t.set_stylebox("hover", "RowButton", InkBox.make(art("block"), 20.0, 0.0, Color(ORANGE_FILL, 0.16), Vector2(10, 7)))
	t.set_stylebox("pressed", "RowButton", InkBox.make(art("block"), 20.0, 0.0, Color(INK, 0.13), Vector2(10, 7)))
	t.set_stylebox("hover_pressed", "RowButton", InkBox.make(art("block"), 20.0, 0.0, Color(INK, 0.17), Vector2(10, 7)))
	t.set_stylebox("disabled", "RowButton", empty_box(Vector2(10, 7)))
	t.set_stylebox("focus", "RowButton", frame_box(ORANGE_FILL, "frame", Vector2(10, 7)))
	_button_colours(t, "RowButton", INK, INK, INK, Color(INK, 0.45))
	t.set_stylebox("normal", "CardButton", card_box(Vector2(14, 12)))
	t.set_stylebox("hover", "CardButton", card_box(Vector2(14, 12), Color("fff6e8")))
	t.set_stylebox("pressed", "CardButton", card_box(Vector2(14, 12), Color("f3e7d2")))
	t.set_stylebox("hover_pressed", "CardButton", card_box(Vector2(14, 12), Color("f3e7d2")))
	t.set_stylebox("disabled", "CardButton", card_box(Vector2(14, 12), Color(1, 1, 1, 0.6)))
	t.set_stylebox("focus", "CardButton", frame_box(ORANGE_FILL, "frame_bold", Vector2(14, 12)))
	_button_colours(t, "CardButton", INK, INK, INK, Color(INK, 0.5))
	# panels
	t.set_stylebox("panel", "PanelContainer", empty_box())
	t.set_stylebox("panel", "Panel", empty_box())
	# scrolling: a thin printed rail
	for bar in ["VScrollBar", "HScrollBar"]:
		var rail := StyleBoxFlat.new()
		rail.bg_color = Color(INK, 0.10)
		rail.set_corner_radius_all(3)
		rail.set_content_margin_all(3)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color(INK, 0.55)
		grab.set_corner_radius_all(3)
		grab.set_content_margin_all(3)
		var over := grab.duplicate() as StyleBoxFlat
		over.bg_color = ORANGE_FILL
		t.set_stylebox("scroll", bar, rail)
		t.set_stylebox("scroll_focus", bar, rail)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, over)
		t.set_stylebox("grabber_pressed", bar, over)
	# sliders: a ruler line with a block to pull
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(INK, 0.30)
	groove.content_margin_top = 1.5
	groove.content_margin_bottom = 1.5
	var filled := groove.duplicate() as StyleBoxFlat
	filled.bg_color = ORANGE_FILL
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _knob(INK))
	t.set_icon("grabber_highlight", "HSlider", _knob(ORANGE_FILL))
	t.set_icon("grabber_disabled", "HSlider", _knob(Color(INK, 0.4)))
	# writing on a form: a printed line, ink from the player's own hand
	var line := StyleBoxFlat.new()
	line.bg_color = Color(INK, 0.05)
	line.border_color = INK
	line.border_width_bottom = 2
	line.content_margin_left = 12
	line.content_margin_right = 12
	line.content_margin_top = 4
	line.content_margin_bottom = 4
	var lit := line.duplicate() as StyleBoxFlat
	lit.bg_color = Color(ORANGE_FILL, 0.12)
	lit.border_color = ORANGE
	t.set_stylebox("normal", "LineEdit", line)
	t.set_stylebox("read_only", "LineEdit", line)
	t.set_stylebox("focus", "LineEdit", lit)
	t.set_font("font", "LineEdit", font(HAND))
	t.set_font_size("font_size", "LineEdit", px(28))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK_SOFT, 0.85))
	t.set_color("caret_color", "LineEdit", ORANGE)
	t.set_color("selection_color", "LineEdit", Color(ORANGE_FILL, 0.35))
	t.set_color("font_selected_color", "LineEdit", INK)
	t.set_stylebox("panel", "TooltipPanel", slip_box())
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_font_size("font_size", "TooltipLabel", px(17))
	return t


static func _knob(c: Color) -> ImageTexture:
	var im := Image.create(14, 26, false, Image.FORMAT_RGBA8)
	im.fill(c)
	for p in [Vector2i(0, 0), Vector2i(13, 0), Vector2i(0, 25), Vector2i(13, 25)]:
		im.set_pixelv(p, Color(c, 0.3))
	for y in range(7, 19):
		im.set_pixel(6, y, PAPER)
		im.set_pixel(7, y, PAPER)
	return ImageTexture.create_from_image(im)


static func _button_style(t: Theme, type: String, kind: String) -> void:
	var pad := Vector2(20, 9)
	var solid := kind == "block"
	t.set_stylebox("normal", type, block_box(INK, pad) if solid else frame_box(INK, "frame_bold", pad))
	t.set_stylebox("hover", type, block_box(ORANGE, pad))
	var down := block_box(Color("8f431f"), pad)
	down.shift = Vector2(0, 1)
	t.set_stylebox("pressed", type, down)
	t.set_stylebox("hover_pressed", type, down)
	t.set_stylebox("disabled", type, frame_box(Color(INK, 0.45), "frame_dash", pad))
	var ring := frame_box(ORANGE_FILL, "frame_bold", pad)
	t.set_stylebox("focus", type, ring)
	_button_colours(t, type, PAPER if solid else INK, PAPER, PAPER, Color(INK, 0.55))
	t.set_font("font", type, font(STRONG))
	t.set_font_size("font_size", type, px(19))


static func _button_colours(t: Theme, type: String, normal: Color, hover: Color, pressed: Color, off: Color) -> void:
	t.set_color("font_color", type, normal)
	t.set_color("font_hover_color", type, hover)
	t.set_color("font_pressed_color", type, pressed)
	t.set_color("font_hover_pressed_color", type, pressed)
	t.set_color("font_focus_color", type, normal)
	t.set_color("font_disabled_color", type, off)
	for k in ["icon_normal_color", "icon_focus_color"]:
		t.set_color(k, type, normal)
	t.set_color("icon_hover_color", type, hover)
	t.set_color("icon_pressed_color", type, pressed)
	t.set_color("icon_hover_pressed_color", type, pressed)
	t.set_color("icon_disabled_color", type, off)
	t.set_constant("h_separation", type, 9)
	t.set_font("font", type, font(STRONG))
	t.set_font_size("font_size", type, px(19))


# --- text ------------------------------------------------------------------------------

static func text(s: String, size := 19.0, colour := INK, f := BODY) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font(f))
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", colour)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func heading(s: String, size := 28.0, colour := INK) -> Label:
	var l := text(s, size, colour, HEAD)
	l.add_theme_constant_override("line_spacing", -4)
	return l


## Running text that wraps to its column.
static func para(s: String, size := 19.0, colour := INK, f := BODY) -> Label:
	var l := text(s, size, colour, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_constant_override("line_spacing", 2)
	return l


static func hand(s: String, size := 21.0, colour := INK_SOFT) -> Label:
	return para(s, size, colour, HAND)


# --- pictures --------------------------------------------------------------------------

static func image(tex: Texture2D, side: float, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# `side` is the longer one: a wide picture gets a wide place, no empty bands
	var sz := tex.get_size() if tex != null else Vector2.ONE
	r.custom_minimum_size = sz * (side / maxf(sz.x, sz.y))
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.self_modulate = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


static func mark(n: String, side := 22.0, tint := INK) -> TextureRect:
	return image(art("sign_" + n), side, tint)


static func picture(n: String, side: float) -> TextureRect:
	return image(pic(n), side)


# --- buttons ---------------------------------------------------------------------------

static func button(s: String, on_press: Callable, kind := "block") -> Button:
	var b := Button.new()
	b.text = s
	if kind == "frame":
		b.theme_type_variation = "FrameButton"
	elif kind == "quiet":
		b.theme_type_variation = "QuietButton"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if on_press.is_valid():
		b.pressed.connect(on_press)
	b.mouse_entered.connect(func() -> void:
		if not b.disabled: UiSounds.play("hover"))
	b.button_down.connect(func() -> void: UiSounds.play("press"))
	if kind == "quiet":
		b.draw.connect(func() -> void:
			var c := b.get_theme_color("font_hover_color" if b.is_hovered() and not b.disabled else "font_color")
			b.draw_line(Vector2(8, b.size.y - 7), Vector2(b.size.x - 8, b.size.y - 7), Color(c, 0.6), 1.5))
	return b


## The frame button's boxes with less room inside (steppers, choices).
static func tighten(b: Button, pad: Vector2) -> void:
	b.add_theme_stylebox_override("normal", frame_box(INK, "frame", pad))
	b.add_theme_stylebox_override("hover", block_box(ORANGE, pad))
	b.add_theme_stylebox_override("pressed", block_box(Color("8f431f"), pad))
	b.add_theme_stylebox_override("hover_pressed", block_box(Color("8f431f"), pad))
	b.add_theme_stylebox_override("disabled", frame_box(Color(INK, 0.4), "frame_dash", pad))
	b.add_theme_stylebox_override("focus", frame_box(ORANGE_FILL, "frame", pad))


# --- layout ----------------------------------------------------------------------------

static func row(gap := 10, children: Array = []) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	for c in children:
		h.add_child(c)
	return h


static func column(gap := 8, children: Array = []) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	for c in children:
		v.add_child(c)
	return v


static func gap(size := 0.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size > 0.0:
		c.custom_minimum_size = Vector2.ONE * size
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func grow(c: Control, ratio := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = ratio
	return c


static func fill(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


## A printed rule across the column.
static func rule(colour := INK, width := 1.5) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, maxf(3.0, width + 2.0))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: c.draw_line(Vector2(0, c.size.y / 2.0), Vector2(c.size.x, c.size.y / 2.0), colour, width, true))
	return c


static func dotted(colour := Color(0.149, 0.204, 0.29, 0.5)) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 4)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: c.draw_dashed_line(Vector2(0, 2), Vector2(c.size.x, 2), colour, 1.5, 4.0))
	return c


static func boxed(box: StyleBox, child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if child != null:
		p.add_child(child)
	return p


## A scrolling column. Returns [scroll, column].
static func scroller(separation := 8) -> Array:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 14)
	s.add_child(m)
	var v := column(separation)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(v)
	return [s, v]


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


# --- catalogue pieces -------------------------------------------------------------------

## An amount of money: the shard and the number.
static func money(n: int, size := 20.0, colour := INK) -> HBoxContainer:
	var h := row(5, [mark("shard", px(size) * 0.95, colour if colour != INK else PURPLE), text(str(n), size, colour, STRONG)])
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


## A rubber stamp, a little crooked.
static func stamp(s: String, colour := ORANGE, angle := -6.0, size := 22.0) -> Control:
	var l := text(s, size, colour, HEAD_BOLD)
	l.uppercase = false
	var p := boxed(frame_box(colour, "frame_bold", Vector2(12, 3)), l)
	if _stamp_mat == null:
		_stamp_mat = ShaderMaterial.new()
		_stamp_mat.shader = load("res://assets/shaders/ui_stamp.gdshader")
		_stamp_mat.set_shader_parameter("rub", art("rub"))
	p.material = _stamp_mat
	l.use_parent_material = true
	p.rotation_degrees = angle
	p.resized.connect(func() -> void: p.pivot_offset = p.size / 2.0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## A printed ruler with a needle: 0 .. 1.
static func gauge(value: float, width := 130.0, low := 0.25, colour := INK) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 18)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("value", clampf(value, 0.0, 1.0))
	c.draw.connect(func() -> void:
		var w := c.size.x
		var v: float = c.get_meta("value")
		var y := c.size.y - 3.0
		c.draw_rect(Rect2(0, y - 6, w * low, 6), Color(ORANGE_FILL, 0.35))
		c.draw_line(Vector2(0, y), Vector2(w, y), colour, 1.5)
		for i in 11:
			var x := w * i / 10.0
			c.draw_line(Vector2(x, y), Vector2(x, y - (9.0 if i % 5 == 0 else 5.0)), colour, 1.5)
		var nx := clampf(w * v, 1.5, w - 1.5)
		var col := ORANGE if v < low else colour
		c.draw_colored_polygon(PackedVector2Array([Vector2(nx - 5, 0), Vector2(nx + 5, 0), Vector2(nx, 11)]), col)
		c.draw_line(Vector2(nx, 9), Vector2(nx, y), col, 2.0))
	return c


static func set_gauge(g: Control, value: float) -> void:
	g.set_meta("value", clampf(value, 0.0, 1.0))
	g.queue_redraw()


## A key cap: [E]
static func key(s: String, size := 17.0, tint := INK) -> PanelContainer:
	var l := text(s, size, tint, STRONG)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = px(size) * 0.9
	var p := boxed(frame_box(tint, "frame", Vector2(8, 1)), l)
	p.custom_minimum_size.y = px(size) + 13
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## An empty page that says what will stand here and how to get it.
static func empty_note(title: String, how: String) -> Control:
	var v := column(6, [heading(title, 26, INK_SOFT), hand(how)])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	(v.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(v.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(side, 90)
	m.add_child(v)
	return fill(m)


static func time_text(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d sa %d dk" % [s / 3600, (s / 60) % 60]
	return "%d:%02d" % [s / 60, s % 60]
