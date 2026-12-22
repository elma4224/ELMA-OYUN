class_name SettingsScreen
extends UiScreen
## Picture, sound and comfort. Every change works at once and is kept.

signal changed(key: String)


## The piano's recording is free to use only when its maker is named here.
const CREDITS := "Müzik ve sesler bu oyun için yazıldı. Çalgılar gerçek kayıtlardan: Salamander Grand Piano (Alexander Holm, CC BY 3.0, uyarlandı) ve VS Chamber Orchestra: Community Edition (Sam Gossner, Simon Dalzell, CC0). Yazılar: Barlow (Jeremy Tribby) ve Patrick Hand (Patrick Wagesreiter), SIL Open Font License. Oyun Godot Engine ile yapıldı."


func setup() -> void:
	make_sheet("Ayarlar", Vector2(940, 560))
	var sc := UiKit.scroller()
	body.add_child(sc[0])
	var h := UiKit.row(48)
	(sc[1] as VBoxContainer).add_child(h)
	var a := UiKit.column(12)
	var b := UiKit.column(12)
	h.add_child(UiKit.grow(a))
	h.add_child(UiKit.grow(b))
	a.add_child(UiKit.heading("Görüntü", 27))
	a.add_child(UiKit.rule())
	a.add_child(_choice("Grafik", "quality", [[0, "Hızlı"], [1, "Dengeli"], [2, "Yüksek"]]))
	a.add_child(UiKit.para("Oyun yavaşlarsa bunu kendisi düşürür. Sen seçersen seçtiğin kalır.", 16, UiKit.INK_SOFT))
	a.add_child(_choice("Ekran", "fullscreen", [[false, "Pencere"], [true, "Tam ekran"]]))
	a.add_child(_choice("Yazı boyu", "text", [[1.0, "Normal"], [1.15, "Büyük"], [1.3, "Çok büyük"]]))
	a.add_child(UiKit.gap(6))
	a.add_child(UiKit.heading("Yürürken", 27))
	a.add_child(UiKit.rule())
	a.add_child(_slider("Fare hızı", "mouse", 0.3, 2.2))
	a.add_child(_choice("Baş sallanması", "bob", [[true, "Açık"], [false, "Kapalı"]]))
	b.add_child(UiKit.heading("Ses", 27))
	b.add_child(UiKit.rule())
	b.add_child(_slider("Hepsi", "volume_all", 0.0, 1.0))
	b.add_child(_slider("Müzik", "volume_music", 0.0, 1.0))
	b.add_child(_slider("Aletler ve menü", "volume_effects", 0.0, 1.0))
	b.add_child(_slider("Geminin sesi", "volume_room", 0.0, 1.0))
	b.add_child(UiKit.gap(6))
	b.add_child(UiKit.heading("Tuşlar", 27))
	b.add_child(UiKit.rule())
	for k: Array in [["W A S D", "Yürü"], ["Shift", "Hızlı yürü"], ["E", "Kullan"], ["Q", "Tezgâhtan kalk"], ["1 - 8", "Alet seç"], ["R", "Taşı kenara koy"], ["J", "Defter"], ["F11", "Tam ekran"], ["Esc", "Duraklat"]]:
		b.add_child(UiKit.row(12, [UiKit.grow(UiKit.text(k[1], 17)), UiKit.key(k[0], 15)]))
	var low := sc[1] as VBoxContainer
	low.add_child(UiKit.gap(10))
	low.add_child(UiKit.heading("Kaynaklar", 27))
	low.add_child(UiKit.rule())
	low.add_child(UiKit.para(CREDITS, 16, UiKit.INK_SOFT))


func _choice(caption: String, key: String, options: Array) -> Control:
	var row := UiKit.row(6)
	row.add_child(UiKit.grow(UiKit.text(caption, 19)))
	var group := ButtonGroup.new()
	for o: Array in options:
		var b := UiKit.button(o[1], Callable(), "frame")
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_stylebox_override("pressed", UiKit.block_box(UiKit.INK, Vector2(14, 5)))
		b.add_theme_stylebox_override("hover_pressed", UiKit.block_box(UiKit.INK, Vector2(14, 5)))
		b.add_theme_stylebox_override("normal", UiKit.frame_box(Color(UiKit.INK, 0.6), "frame", Vector2(14, 5)))
		b.add_theme_stylebox_override("hover", UiKit.frame_box(UiKit.ORANGE, "frame", Vector2(14, 5)))
		b.add_theme_color_override("font_hover_color", UiKit.ORANGE)
		b.add_theme_font_size_override("font_size", UiKit.px(17))
		b.set_pressed_no_signal(GameSettings.get_value(key) == o[0])
		b.pressed.connect(func() -> void: _change(key, o[0]))
		row.add_child(b)
	return row


func _slider(caption: String, key: String, lo: float, hi: float) -> Control:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(GameSettings.get_value(key))
	s.custom_minimum_size = Vector2(170, 26)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := UiKit.text("", 17, UiKit.INK, UiKit.STRONG)
	n.custom_minimum_size.x = 46
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var show := func(v: float) -> void: n.text = "%d" % roundi(v * 100.0)
	show.call(s.value)
	s.value_changed.connect(func(v: float) -> void:
		show.call(v)
		_change(key, v))
	return UiKit.row(10, [UiKit.grow(UiKit.text(caption, 19)), s, n])


func _change(key: String, v: Variant) -> void:
	GameSettings.set_value(key, v)
	if key == "quality":                    # chosen by hand: the game leaves it alone from now on
		GameSettings.set_value("auto", false)
		GameSettings.set_value("saver", false)
	GameSettings.save_file()
	changed.emit(key)
	if key == "text":                       # show the new size at once
		GameSettings.apply_text()
		refresh.call_deferred()


func refresh() -> void:
	theme = UiKit.theme()
	UiKit.clear(self)
	_tabs.clear()
	setup()
	modulate.a = 1.0
