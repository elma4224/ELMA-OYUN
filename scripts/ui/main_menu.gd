class_name MainMenu
extends UiScreen
## The cover of the catalogue, lying on the left over the quiet hangar.

signal chosen(what: String)


func setup(has_save: bool) -> void:
	can_close = false
	sheet = UiKit.boxed(UiKit.sheet_box(Vector2(40, 34)))
	sheet.name = "Sheet"
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.anchor_top = 0.5
	sheet.anchor_bottom = 0.5
	sheet.offset_left = 62
	sheet.offset_right = 62 + 430
	sheet.offset_top = -306
	sheet.offset_bottom = 306
	add_child(sheet)
	body = UiKit.column(10)
	sheet.add_child(body)
	var name_l := UiKit.text("Jeot Kırıcı", 74, UiKit.INK, UiKit.HEAD_BOLD)
	name_l.add_theme_font_size_override("font_size", 74)
	name_l.add_theme_constant_override("line_spacing", -18)
	body.add_child(name_l)
	body.add_child(double_rule())
	body.add_child(_cover_art())
	body.add_child(UiKit.gap())
	if has_save:
		body.add_child(_entry("Devam et", "continue", "block"))
		body.add_child(_entry("Yeni oyun", "new", "frame"))
		body.add_child(_entry("Kayıtlar", "saves", "frame"))
	else:
		body.add_child(_entry("Yeni oyun", "new", "block"))
	body.add_child(UiKit.row(10, [UiKit.grow(_entry("Ayarlar", "settings", "frame")), UiKit.grow(_entry("Çıkış", "quit", "frame"))]))
	_add_grain()


func _entry(s: String, what: String, kind: String) -> Button:
	var b := UiKit.button(s, func() -> void: chosen.emit(what), kind)
	b.name = what
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


## A row of stones from the catalogue, like the plate on an old cover.
func _cover_art() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 190)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for e: Array in [["shell_kumtasi_kehribar", Vector2(-6, 34), 150.0], ["min_amethyst", Vector2(118, 2), 172.0], ["tool_mallet", Vector2(212, 78), 140.0]]:
		var im := UiKit.image(UiKit.pic(e[0]), e[2])
		im.position = e[1]
		im.size = Vector2.ONE * float(e[2])
		c.add_child(im)
	return c


func open_anim() -> void:
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.5)
