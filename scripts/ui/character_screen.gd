class_name CharacterScreen
extends UiScreen
## Who sets out: one of four people, the colours of the suit and a name. The
## figure stands in the hangar beside the page (DressingStage) and wears what
## is picked at once; dragging on it turns it round.

signal chosen(look: Dictionary, player_name: String)
signal changed(look: Dictionary)
signal turned(degrees: float)
signal visor(shut: bool)
signal close_up(on: bool)

const WIDE := 512.0
const TURN := 0.35                       # degrees per pixel

var picked := CharacterData.look("")
var name_edit: LineEdit
var _faces := {}
var _suits := {}
var _suit_name: Label
var _own_suit := false                   # the player chose the colours: another head keeps them
var _dragging := false


func setup(first := {}) -> void:
	picked = CharacterData.look(String(first.get("who", "")), String(first.get("suit", "")))
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	sheet = UiKit.boxed(UiKit.sheet_box(Vector2(36, 28)))
	sheet.name = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.mouse_default_cursor_shape = Control.CURSOR_ARROW
	sheet.anchor_top = 0.5
	sheet.anchor_bottom = 0.5
	sheet.offset_left = 46
	sheet.offset_right = 46 + WIDE
	sheet.offset_top = -318
	sheet.offset_bottom = 318
	add_child(sheet)
	body = UiKit.column(9)
	sheet.add_child(body)
	title = UiKit.heading("Eklips'te sen varsın", 38)
	title_row = UiKit.row(12, [title, UiKit.gap(), close_button("Geri")])
	body.add_child(title_row)
	body.add_child(double_rule())
	var faces := UiKit.row(9)
	body.add_child(faces)
	var group := ButtonGroup.new()
	for who: String in CharacterData.LOOKS:
		var b := _face(who)
		b.button_group = group
		faces.add_child(b)
		_faces[who] = b
	body.add_child(UiKit.gap(2))
	_suit_name = UiKit.text("", 19, UiKit.INK_SOFT)
	body.add_child(UiKit.row(10, [UiKit.heading("Tulum", 25), _suit_name]))
	var suits := UiKit.row(9)
	body.add_child(suits)
	var other := ButtonGroup.new()
	for id: String in CharacterData.SUITS:
		var b := _suit(id)
		b.button_group = other
		suits.add_child(b)
		_suits[id] = b
	body.add_child(UiKit.gap(2))
	body.add_child(UiKit.heading("Adın", 25))
	name_edit = LineEdit.new()
	name_edit.name = "Name"
	name_edit.max_length = CharacterData.NAME_MAX
	name_edit.placeholder_text = "Buraya yaz"
	name_edit.context_menu_enabled = false
	name_edit.custom_minimum_size.y = UiKit.px(30) + 14
	name_edit.text_submitted.connect(func(_t: String) -> void: _go())
	body.add_child(name_edit)
	body.add_child(UiKit.para("Misafirlerin seni bu adla çağırır. Boş kalırsa “Usta” derler.", 17, UiKit.INK_SOFT))
	body.add_child(UiKit.gap())
	var go := UiKit.button("Gemiye bin", _go)
	go.name = "Go"
	body.add_child(go)
	_add_grain()
	_build_tools()
	_show()


## Two small things to do with the figure itself, on a slip at its feet.
func _build_tools() -> void:
	var face := UiKit.button("Yüze yaklaş", Callable(), "frame")
	face.name = "Close"
	face.toggle_mode = true
	face.toggled.connect(func(on: bool) -> void:
		face.text = "Uzaklaş" if on else "Yüze yaklaş"
		close_up.emit(on))
	var glass := UiKit.button("Kaskı kapat", Callable(), "frame")
	glass.name = "Visor"
	glass.toggle_mode = true
	glass.toggled.connect(func(on: bool) -> void:
		glass.text = "Kaskı aç" if on else "Kaskı kapat"
		visor.emit(on))
	var hint := UiKit.text("Çevirmek için sürükle", 18, UiKit.INK_SOFT)
	var slip := UiKit.boxed(UiKit.slip_box(Vector2(16, 9)), UiKit.row(12, [hint, face, glass]))
	slip.name = "Tools"
	slip.mouse_filter = Control.MOUSE_FILTER_STOP
	slip.mouse_default_cursor_shape = Control.CURSOR_ARROW
	slip.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	slip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slip.offset_right = -40
	slip.offset_bottom = -30
	add_child(slip)
	for b: Button in [face, glass]:
		UiKit.tighten(b, Vector2(14, 5))
		b.add_theme_stylebox_override("pressed", UiKit.block_box(UiKit.INK, Vector2(14, 5)))
		b.add_theme_color_override("font_pressed_color", UiKit.PAPER)


func _face(who: String) -> Button:
	var b := UiKit.button("", func() -> void: pick(who))
	b.name = "Face_" + who
	b.theme_type_variation = "CardButton"
	b.toggle_mode = true
	b.custom_minimum_size = Vector2((WIDE - 72.0 - 27.0) / 4.0, 138)
	var im := UiKit.image(CharacterScreen.face(who), 0)
	im.set_anchors_preset(Control.PRESET_FULL_RECT)
	im.offset_left = 6
	im.offset_right = -6
	im.offset_top = 6
	im.offset_bottom = -6
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	im.clip_contents = true
	b.add_child(im)
	_ring(b)
	return b


## A swatch cut from the cloth, its corner in the colour of the painted parts.
func _suit(id: String) -> Button:
	var s: Dictionary = CharacterData.SUITS[id]
	var b := UiKit.button("", func() -> void: pick_suit(id))
	b.name = "Suit_" + id
	b.theme_type_variation = "CardButton"
	b.toggle_mode = true
	b.tooltip_text = s["name"]
	b.custom_minimum_size = Vector2((WIDE - 72.0 - 45.0) / 6.0, 54)
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 6
	c.offset_right = -6
	c.offset_top = 6
	c.offset_bottom = -6
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var z := c.size
		c.draw_rect(Rect2(Vector2.ZERO, z), s["suit"])
		for i in range(1, 6):                               # the folds of the padding
			var y := z.y * i / 6.0
			c.draw_line(Vector2(0, y), Vector2(z.x, y), Color((s["suit"] as Color).darkened(0.28), 0.8), 1.5)
		c.draw_colored_polygon(PackedVector2Array([Vector2(z.x, z.y * 0.28), z, Vector2(z.x * 0.42, z.y)]), s["accent"])
		c.draw_line(Vector2(z.x, z.y * 0.28), Vector2(z.x * 0.42, z.y), CharacterData.PLATE, 3.0, true))
	b.add_child(c)
	_ring(b)
	return b


static func _ring(b: Button) -> void:
	b.draw.connect(func() -> void:
		if b.button_pressed:
			b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(1.0), UiKit.ORANGE_FILL, false, 3.0, true))


## The person's picture (also beside a save).
static func face(who: String) -> Texture2D:
	return UiKit.pic("look_" + who)


func pick(who: String) -> void:
	picked = CharacterData.look(who, picked["suit"] if _own_suit else "")
	_show()
	changed.emit(picked)


func pick_suit(id: String) -> void:
	_own_suit = true
	picked = CharacterData.look(picked["who"], id)
	_show()
	changed.emit(picked)


func _show() -> void:
	for who: String in _faces:
		(_faces[who] as Button).set_pressed_no_signal(who == picked["who"])
		(_faces[who] as Button).queue_redraw()
	for id: String in _suits:
		(_suits[id] as Button).set_pressed_no_signal(id == picked["suit"])
		(_suits[id] as Button).queue_redraw()
	_suit_name.text = CharacterData.SUITS[picked["suit"]]["name"]


func _go() -> void:
	chosen.emit(picked, CharacterData.clean_name(name_edit.text))


func open_anim() -> void:
	UiSounds.play("open")
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)


## Everything beside the page belongs to the figure.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			name_edit.release_focus()
	elif event is InputEventMouseMotion and _dragging:
		turned.emit(event.relative.x * TURN)
