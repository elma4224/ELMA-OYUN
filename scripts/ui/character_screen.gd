class_name CharacterScreen
extends UiScreen
## Eight personnel files; one of them is left alone on the Eklips.

signal chosen(id: String)

var picked := "defne"
var _files := {}
var _open: VBoxContainer


func setup() -> void:
	make_sheet("Kim kaldı?", Vector2(1180, 620))
	var h := UiKit.row(30)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(h)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	h.add_child(grid)
	var group := ButtonGroup.new()
	for id: String in CharacterData.ORDER:
		var b := _file(id)
		b.button_group = group
		grid.add_child(b)
		_files[id] = b
	_open = UiKit.column(10)
	var side := UiKit.boxed(UiKit.card_box(Vector2(24, 18)), _open)
	h.add_child(UiKit.grow(side))
	pick(picked)


func _file(id: String) -> Button:
	var d := CharacterData.info(id)
	var b := UiKit.button("", func() -> void: pick(id))
	b.theme_type_variation = "CardButton"
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(170, 240)
	var v := UiKit.column(0)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 9
	v.offset_right = -9
	v.offset_top = 9
	v.offset_bottom = -9
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UiKit.image(CharacterScreen.face(id), 152))
	v.add_child(UiKit.gap(2.0))
	var n := UiKit.heading(d["name"], 24)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(n)
	var j := UiKit.text(d["job"], 15.5, UiKit.INK_SOFT)
	j.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(j)
	b.add_child(v)
	b.draw.connect(func() -> void:
		if b.button_pressed:
			b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(1.0), UiKit.ORANGE_FILL, false, 3.0, true))
	return b


static func face(id: String) -> Texture2D:
	var f := UiKit.pic("face_" + id)
	return f if f != null else UiKit.pic("shell_standart_gri")


func pick(id: String) -> void:
	picked = id
	(_files[id] as Button).set_pressed_no_signal(true)
	for f: String in _files:
		(_files[f] as Button).queue_redraw()
	UiKit.clear(_open)
	var d := CharacterData.info(id)
	var im := UiKit.image(CharacterScreen.face(id), 180.0 / pow(UiKit.text_scale, 3.0))
	im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_open.add_child(im)
	_open.add_child(UiKit.row(12, [UiKit.heading(d["name"], 36), UiKit.text(d["job"], 19, UiKit.INK_SOFT)]))
	_open.add_child(UiKit.rule())
	_open.add_child(UiKit.hand(d["text"], 22, UiKit.INK))
	_open.add_child(UiKit.para(d["perk"], 18, UiKit.ORANGE, UiKit.STRONG))
	_open.add_child(UiKit.gap())
	var go := UiKit.button("Eklips'te kal", func() -> void: chosen.emit(picked))
	go.name = "Go"
	_open.add_child(go)
