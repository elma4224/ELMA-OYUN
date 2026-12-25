class_name UiKit
extends RefCounted
## The look of every menu: soft cards. A clean face a step lighter than bone,
## round corners all about, an orange rim that melts into the card, navy
## letters. Screens are put together only from the pieces made here, so they
## stay one family.

const FACE := Color("fbf5ea")           # a page, a card over the picture
const CARD := Color("fffcf6")           # a card lying on a page
const SHADE := Color("f1e6d4")          # wells, resting tabs, what is switched off
const SEAM := Color("e8d9c0")           # thin lines between things
const INK := Color("26344a")
const INK_SOFT := Color("4a5a74")
const ORANGE := Color("ad5122")         # letters (dark enough to read on a card)
const ORANGE_FULL := Color("b95824")    # full buttons, under light letters
const ORANGE_DEEP := Color("8a3f1a")
const ORANGE_FILL := Color("e2803f")    # marks, bars, rings
const RIM := Color("ea9a63")
const TINT := Color("fdeadb")           # the ground of something picked
const GREEN := Color("4b6b38")
const PURPLE := Color("71539c")
const TEAL := Color("35666d")
const VEIL := Color(0.075, 0.10, 0.15, 0.58)
const SPEAKER := {"zib": Color("7d5fae"), "zub": Color("5f4a8a"), "zab": Color("8d63b6")}

const FONT_DIR := "res://assets/fonts/"
const HEAD := "BarlowCondensed-SemiBold"
const HEAD_BOLD := "BarlowCondensed-Bold"
const BODY := "Barlow-Medium"
const STRONG := "Barlow-SemiBold"
const HAND := "PatrickHand-Regular"
const ZUVA := "Zuva"

## Text size chosen in the settings (1 = normal).
static var _brush: StyleBoxFlat
static var text_scale := 1.0
static var _theme: Theme
static var _theme_scale := 0.0
static var _fonts := {}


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

## A whole page.
static func sheet_box(pad := Vector2(34, 26)) -> SoftBox:
	return SoftBox.card(FACE, 28.0, pad, RIM, 3.0, 11.0, 26.0)


## A small card lying over the picture.
static func slip_box(pad := Vector2(14, 9), radius := 18.0) -> SoftBox:
	return SoftBox.card(FACE, radius, pad, RIM, 2.5, 7.0, 11.0)


## A card on a page.
static func card_box(pad := Vector2(16, 12), face := CARD, line := SEAM) -> SoftBox:
	return SoftBox.card(face, 18.0, pad, line, 1.5)


## A full patch of one colour: buttons, picked things.
static func block_box(colour: Color, pad := Vector2(18, 9), radius := 14.0) -> SoftBox:
	return SoftBox.card(colour, radius, pad, colour, 0.0)


## A line round an empty place; `width` 1.5 for quiet ones, 2.5 for what is picked.
static func frame_box(colour: Color, width := 1.5, pad := Vector2(18, 9), radius := 14.0) -> StyleBoxFlat:
	var b := SoftBox.flat(Color(colour, 0.0), radius, pad, colour, width)
	b.draw_center = false
	return b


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
	t.set_stylebox("focus", "QuietButton", frame_box(ORANGE_FILL, 1.5, Vector2(8, 6), 10.0))
	_button_colours(t, "QuietButton", INK, ORANGE, ORANGE, Color(INK, 0.45))
	# tabs: round buttons over the page, the open one is full
	var tab_pad := Vector2(20, 8)
	var tab := SoftBox.card(ORANGE_FULL, 17.0, tab_pad, RIM, 2.5, 0.0, 9.0)
	var tab_back := SoftBox.card(SHADE, 17.0, tab_pad, SEAM, 1.5, 0.0, 9.0)
	t.set_stylebox("normal", "TabButton", tab_back)
	t.set_stylebox("hover", "TabButton", SoftBox.card(FACE, 17.0, tab_pad, RIM, 2.5, 0.0, 9.0))
	t.set_stylebox("pressed", "TabButton", tab)
	t.set_stylebox("hover_pressed", "TabButton", tab)
	t.set_stylebox("disabled", "TabButton", tab_back)
	t.set_stylebox("focus", "TabButton", frame_box(INK, 2.0, tab_pad, 17.0))
	_button_colours(t, "TabButton", INK_SOFT, INK, CARD, Color(INK, 0.4))
	# rows and cards that can be picked
	var row_pad := Vector2(10, 7)
	t.set_stylebox("normal", "RowButton", empty_box(row_pad))
	t.set_stylebox("hover", "RowButton", block_box(Color(RIM, 0.22), row_pad))
	t.set_stylebox("pressed", "RowButton", SoftBox.card(TINT, 14.0, row_pad, ORANGE_FILL, 2.0))
	t.set_stylebox("hover_pressed", "RowButton", SoftBox.card(TINT, 14.0, row_pad, ORANGE_FILL, 2.0))
	t.set_stylebox("disabled", "RowButton", empty_box(row_pad))
	t.set_stylebox("focus", "RowButton", frame_box(ORANGE_FILL, 2.0, row_pad))
	_button_colours(t, "RowButton", INK, INK, INK, Color(INK, 0.45))
	var card_pad := Vector2(14, 12)
	t.set_stylebox("normal", "CardButton", card_box(card_pad))
	t.set_stylebox("hover", "CardButton", card_box(card_pad, CARD, RIM))
	t.set_stylebox("pressed", "CardButton", SoftBox.card(TINT, 18.0, card_pad, ORANGE_FILL, 3.0))
	t.set_stylebox("hover_pressed", "CardButton", SoftBox.card(TINT, 18.0, card_pad, ORANGE_FILL, 3.0))
	t.set_stylebox("disabled", "CardButton", card_box(card_pad, SHADE.lerp(FACE, 0.45)))
	t.set_stylebox("focus", "CardButton", frame_box(ORANGE_FILL, 2.5, card_pad, 18.0))
	_button_colours(t, "CardButton", INK, INK, INK, Color(INK, 0.5))
	# panels
	t.set_stylebox("panel", "PanelContainer", empty_box())
	t.set_stylebox("panel", "Panel", empty_box())
	# scrolling: a thin round rail
	for bar in ["VScrollBar", "HScrollBar"]:
		var rail := SoftBox.flat(SHADE, 4.0, Vector2.ONE * 4.0)
		var grab := SoftBox.flat(RIM, 4.0, Vector2.ONE * 4.0)
		var over := SoftBox.flat(ORANGE, 4.0, Vector2.ONE * 4.0)
		t.set_stylebox("scroll", bar, rail)
		t.set_stylebox("scroll_focus", bar, rail)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, over)
		t.set_stylebox("grabber_pressed", bar, over)
	# sliders: a round groove with a round knob
	var groove := SoftBox.flat(SEAM, 4.0, Vector2(0, 4))
	var filled := SoftBox.flat(ORANGE_FILL, 4.0, Vector2(0, 4))
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	t.set_icon("grabber", "HSlider", _knob(ORANGE_FILL))
	t.set_icon("grabber_highlight", "HSlider", _knob(ORANGE))
	t.set_icon("grabber_disabled", "HSlider", _knob(SEAM))
	# a field to write in
	var line := SoftBox.flat(CARD, 14.0, Vector2(16, 6), SEAM, 2.0)
	var lit := SoftBox.flat(CARD, 14.0, Vector2(16, 6), ORANGE_FILL, 2.0)
	t.set_stylebox("normal", "LineEdit", line)
	t.set_stylebox("read_only", "LineEdit", line)
	t.set_stylebox("focus", "LineEdit", lit)
	t.set_font("font", "LineEdit", font(STRONG))
	t.set_font_size("font_size", "LineEdit", px(25))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(INK_SOFT, 0.85))
	t.set_color("caret_color", "LineEdit", ORANGE)
	t.set_color("selection_color", "LineEdit", Color(ORANGE_FILL, 0.35))
	t.set_color("font_selected_color", "LineEdit", INK)
	return t


## A round knob, drawn large enough for big screens.
static func _knob(c: Color) -> Texture2D:
	var side := 88
	var im := Image.create(side, side, false, Image.FORMAT_RGBA8)
	var mid := Vector2.ONE * (side - 1) / 2.0
	for y in side:
		for x in side:
			var d := Vector2(x, y).distance_to(mid)
			im.set_pixel(x, y, Color(CARD.lerp(c, clampf(d - 26.0, 0.0, 1.0)), clampf(42.0 - d, 0.0, 1.0)))
	im.generate_mipmaps()
	var tex := ImageTexture.create_from_image(im)
	tex.set_size_override(Vector2i(22, 22))
	return tex


static func _button_style(t: Theme, type: String, kind: String) -> void:
	var pad := Vector2(20, 9)
	var solid := kind == "block"
	t.set_stylebox("normal", type, block_box(ORANGE_FULL, pad) if solid else SoftBox.card(CARD, 14.0, pad, RIM, 2.0))
	t.set_stylebox("hover", type, SoftBox.card(ORANGE, 14.0, pad, RIM, 2.5) if solid else SoftBox.card(TINT, 14.0, pad, ORANGE_FILL, 2.0))
	var down := block_box(ORANGE_DEEP, pad) if solid else SoftBox.card(Color("f8d9c0"), 14.0, pad, ORANGE, 2.0)
	down.shift = Vector2(0, 1)
	t.set_stylebox("pressed", type, down)
	t.set_stylebox("hover_pressed", type, down)
	t.set_stylebox("disabled", type, block_box(SHADE, pad))
	t.set_stylebox("focus", type, frame_box(INK, 2.0, pad))
	var ink := CARD if solid else INK
	_button_colours(t, type, ink, ink, ink, Color(INK, 0.58))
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


## A name that has to stay on one line: set smaller when the line is too narrow.
static func snug(l: Label, wide: float) -> Label:
	var f := l.get_theme_font("font")
	var s := l.get_theme_font_size("font_size")
	while s > 11 and f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, s).x > wide:
		s -= 1
	l.add_theme_font_size_override("font_size", s)
	return l


## Lays things on a button and keeps it as tall as they are.
static func lay_on(b: Button, v: Control, edge := Vector2(14, 10)) -> void:
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = edge.x
	v.offset_right = -edge.x
	v.offset_top = edge.y
	v.offset_bottom = -edge.y
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var least := b.custom_minimum_size.y
	b.add_child(v)
	v.minimum_size_changed.connect(func() -> void:
		b.custom_minimum_size.y = maxf(least, v.get_combined_minimum_size().y + edge.y * 2.0))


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


## A picture with round corners; `crop` cuts that share off every side.
static func photo(tex: Texture2D, side: float, radius := 14.0, crop := 0.0) -> TextureRect:
	var r := image(tex, side)
	var m := ShaderMaterial.new()
	m.shader = Kept.shader("ui_round")
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("crop", crop)
	r.material = m
	r.resized.connect(func() -> void: m.set_shader_parameter("size", r.size))
	m.set_shader_parameter("size", r.custom_minimum_size)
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
static func tighten(b: Button, pad: Vector2, radius := 11.0) -> void:
	b.add_theme_stylebox_override("normal", SoftBox.card(CARD, radius, pad, RIM, 1.5))
	b.add_theme_stylebox_override("hover", SoftBox.card(TINT, radius, pad, ORANGE_FILL, 1.5))
	b.add_theme_stylebox_override("pressed", SoftBox.card(Color("f8d9c0"), radius, pad, ORANGE, 1.5))
	b.add_theme_stylebox_override("hover_pressed", SoftBox.card(Color("f8d9c0"), radius, pad, ORANGE, 1.5))
	b.add_theme_stylebox_override("disabled", block_box(SHADE, pad, radius))
	b.add_theme_stylebox_override("focus", frame_box(INK, 1.5, pad, radius))


## A button that stays down while it is the one that holds (settings, looks).
static func choice(b: Button, pad := Vector2(14, 5)) -> void:
	tighten(b, pad)
	for s in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(s, block_box(ORANGE_FULL, pad, 11.0))
	for c in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, CARD)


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


## A quiet line across the column.
static func rule(colour := SEAM, width := 2.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, maxf(3.0, width + 2.0))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void: bar(c, Rect2(0, c.size.y / 2.0 - width / 2.0, c.size.x, width), colour))
	return c


## The thinner line between the rows of a list.
static func seam() -> Control:
	return rule(Color(SEAM, 0.75), 1.5)


## A bar with round ends, drawn on `c`.
static func bar(c: Control, r: Rect2, colour: Color) -> void:
	patch(c, r, colour, minf(r.size.x, r.size.y) / 2.0)


## A patch with round corners, drawn on `c`. One brush serves them all: some are
## painted anew every frame.
static func patch(c: Control, r: Rect2, colour: Color, radius: float) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if _brush == null:
		_brush = SoftBox.flat(colour, radius)
	_brush.bg_color = colour
	_brush.set_corner_radius_all(roundi(radius))
	c.draw_style_box(_brush, r)


## A pin whose tip is at `tip`.
static func draw_pin(c: CanvasItem, tip: Vector2, k: float, a := 1.0) -> void:
	var head := tip + Vector2(0, -15.0) * k
	var shape := PackedVector2Array([tip])
	for i in 17:
		shape.append(head + Vector2.from_angle(lerpf(PI - 0.45, TAU + 0.45, i / 16.0)) * 7.6 * k)
	c.draw_colored_polygon(shape, Color(ORANGE_FILL, a))
	c.draw_polyline(shape + PackedVector2Array([tip]), Color(INK, 0.9 * a), 1.8, true)
	c.draw_circle(head, 2.9 * k, Color(FACE, a), true, -1.0, true)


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


## A small round label that says how something stands: owned, built, done.
static func badge(s: String, colour := GREEN, size := 18.0, sign := "check") -> Control:
	var l := text(s, size, colour, STRONG)
	var inside: Control = l if sign == "" else row(6, [mark(sign, px(size) * 0.9, colour), l])
	var p := boxed(SoftBox.card(CARD.lerp(colour, 0.13), px(size) * 0.85, Vector2(13, 4), CARD.lerp(colour, 0.45), 1.5), inside)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## How full something is, 0 .. 1; orange when it falls under `low`.
static func gauge(value: float, width := 130.0, low := 0.25, colour := TEAL) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, 18)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("value", clampf(value, 0.0, 1.0))
	c.draw.connect(func() -> void:
		var v: float = c.get_meta("value")
		var h := minf(11.0, c.size.y)
		if c.size.y > 24.0:
			h = c.size.y * 0.62
		var y := (c.size.y - h) / 2.0
		bar(c, Rect2(0, y, c.size.x, h), SEAM)
		if v > 0.0:
			bar(c, Rect2(0, y, maxf(h, c.size.x * v), h), ORANGE_FILL if v < low else colour))
	return c


static func set_gauge(g: Control, value: float) -> void:
	g.set_meta("value", clampf(value, 0.0, 1.0))
	g.queue_redraw()


## What the texts call the parts of the mouse, and the signs they get on a cap.
const MOUSE := {"Sol tık": "mouse_left", "Sağ tık": "mouse_right", "Tekerlek": "mouse_wheel", "Fare": "mouse"}


## A key cap: [E]. On a dark ground give it a light `tint`.
static func key(s: String, size := 17.0, tint := INK) -> PanelContainer:
	var l := text(s, size, tint, STRONG)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = px(size) * 0.9
	var dark := tint.get_luminance() < 0.5
	var cap := SoftBox.flat(CARD if dark else Color(tint, 0.08), 8.0, Vector2(8, 1), Color("d8c4a5") if dark else Color(tint, 0.75), 1.5)
	cap.border_width_bottom = 3
	var p := boxed(cap, l if not MOUSE.has(s) else row(5, [mark(MOUSE[s], px(size) + 4, tint), l]))
	p.custom_minimum_size.y = px(size) + 13
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## What a cap wears while its key is held.
static func lit_cap() -> StyleBox:
	var cap := SoftBox.flat(ORANGE_FILL.lerp(CARD, 0.45), 8.0, Vector2(8, 1), ORANGE, 1.5)
	cap.border_width_bottom = 3
	return cap


## An empty page that says what will stand here and how to get it.
static func empty_note(title: String, how: String) -> Control:
	var v := column(6, [heading(title, 26, INK_SOFT), para(how, 20, INK_SOFT)])
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	(v.get_child(0) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(v.get_child(1) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var m := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(side, 90)
	m.add_child(v)
	return fill(m)


## The ship's clock. It runs like any clock; when the game begins it is eight in
## the morning of the first day.
const MORNING := 8.0 * 3600.0
const DAY := 24.0 * 3600.0


static func clock_text(play_time: float) -> String:
	var t := int(MORNING + play_time)
	return "%02d:%02d" % [(t / 3600) % 24, (t / 60) % 60]


static func day_text(play_time: float) -> String:
	return "%d. gün" % (1 + int((MORNING + play_time) / DAY))


## Until what hour, and how long that still is: "En geç 09:05, 22 dk kaldı".
static func until_text(at: float, now: float) -> String:
	return "En geç %s, %s kaldı" % [clock_text(at), played_text(maxf(0.0, at - now))]


## How long something was played: "15 dk", "3 sa 20 dk" (time_text is for clocks that run down).
static func played_text(seconds: float) -> String:
	return time_text(seconds) if seconds >= 3600.0 else "%d dk" % maxi(1, int(seconds / 60.0))


static func time_text(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d sa %d dk" % [s / 3600, (s / 60) % 60]
	return "%d:%02d" % [s / 60, s % 60]
