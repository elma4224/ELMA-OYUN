class_name SettingsScreen
extends UiScreen
## Picture, sound and comfort. Every change works at once and is kept.

signal changed(key: String)

const KEY_CAP := Vector2(100, 29)
const KEY_HELP := "Değiştirmek için tuşa tıkla, sonra yenisine bas."
## Left and right column: the actions, then keys that stay as they are.
const KEY_ROWS := [["move_forward", "move_back", "move_left", "move_right", "sprint", "drone_up", "drone_down", "tablet", "notebook", "page_orders", "page_tools"],
	["interact", "leave_bench", "put_aside", "view", "scan", "map", "page_people", "page_words", "page_memories", "page_stones", "page_keys"]]
const FIXED_ROWS := [[["1 - 8", "Alet seç"]], [["F11", "Tam ekran"], ["Esc", "Duraklat"]]]

## The piano's recording is free to use only when its maker is named here.
const CREDITS := "Müzik ve sesler bu oyun için yazıldı. Çalgılar gerçek kayıtlardan: Salamander Grand Piano (Alexander Holm, CC BY 3.0, uyarlandı) ve VS Chamber Orchestra: Community Edition (Sam Gossner, Simon Dalzell, CC0). Yazılar: Barlow (Jeremy Tribby) ve Patrick Hand (Patrick Wagesreiter), SIL Open Font License. Yüzler MakeHuman topluluğunun insan modelinden biçimlendirildi (CC0). Yürüyüş, gerçek insanların hareket kayıtlarından ölçüldü: Carnegie Mellon Üniversitesi (mocap.cs.cmu.edu, NSF EIA-0196217) ve Quaternius (CC0). Oyun Godot Engine ile yapıldı."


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
	a.add_child(_choice("Kare sınırı", "fps", [[30, "30"], [60, "60"], [0, "Yok"]]))
	a.add_child(UiKit.para("Sayı küçüldükçe bilgisayar daha az ısınır.", 16, UiKit.INK_SOFT))
	a.add_child(_choice("Ekran", "fullscreen", [[false, "Pencere"], [true, "Tam ekran"]]))
	a.add_child(_choice("Yazı boyu", "text", [[1.0, "Normal"], [1.15, "Büyük"], [1.3, "Çok büyük"]]))
	a.add_child(_choice("Tuş yazıları", "key_help", [[true, "Açık"], [false, "Kapalı"]]))
	if OS.get_name() == "Windows" or OS.has_environment("SHOW_DRIVER"):
		a.add_child(_choice("Çizim yolu", "driver", [["vulkan", "Vulkan"], ["d3d12", "Direct3D"]]))
		a.add_child(UiKit.para("Değiştirirsen oyunu yeniden aç.", 16, UiKit.INK_SOFT))
	b.add_child(UiKit.heading("Ses", 27))
	b.add_child(UiKit.rule())
	b.add_child(_slider("Hepsi", "volume_all", 0.0, 1.0))
	b.add_child(_slider("Müzik", "volume_music", 0.0, 1.0))
	b.add_child(_slider("Aletler ve menü", "volume_effects", 0.0, 1.0))
	b.add_child(_slider("Geminin sesi", "volume_room", 0.0, 1.0))
	b.add_child(UiKit.gap(6))
	b.add_child(UiKit.heading("Yürürken", 27))
	b.add_child(UiKit.rule())
	b.add_child(_choice("Bakış", "third", [[true, "Arkadan"], [false, "Kendi gözünden"]]))
	b.add_child(_slider("Fare hızı", "mouse", 0.3, 2.2))
	b.add_child(_choice("Baş sallanması", "bob", [[true, "Açık"], [false, "Kapalı"]]))
	var low := sc[1] as VBoxContainer
	low.add_child(UiKit.gap(10))
	low.add_child(UiKit.heading("Tuşlar", 27))
	low.add_child(UiKit.rule())
	low.add_child(_keys())
	low.add_child(UiKit.gap(10))
	low.add_child(UiKit.heading("Kaynaklar", 27))
	low.add_child(UiKit.rule())
	low.add_child(UiKit.para(CREDITS, 16, UiKit.INK_SOFT))


# --- keys --------------------------------------------------------------------------------

var _key_buttons := {}
var _key_note: Label
var _usual: Button
## The action that waits for its new key.
var _asking := ""


func _keys() -> Control:
	_key_buttons.clear()
	_asking = ""
	var columns := UiKit.row(48)
	for i in 2:
		var c := UiKit.column(7)
		columns.add_child(UiKit.grow(c))
		for a: String in KEY_ROWS[i]:
			var b := UiKit.button("", func() -> void: _ask("" if _asking == a else a), "frame")
			b.name = "Key_" + a
			b.custom_minimum_size = KEY_CAP
			b.add_theme_font_size_override("font_size", UiKit.px(16))
			_key_buttons[a] = b
			c.add_child(UiKit.row(12, [UiKit.grow(UiKit.text(KeyMap.CAPTIONS[a], 19)), b]))
		for k: Array in FIXED_ROWS[i]:
			var chip := UiKit.key(k[0], 16, UiKit.INK_SOFT)
			chip.custom_minimum_size = KEY_CAP
			c.add_child(UiKit.row(12, [UiKit.grow(UiKit.text(k[1], 19)), chip]))
	_key_note = UiKit.para(KEY_HELP, 16, UiKit.INK_SOFT)
	_key_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_usual = UiKit.button("İlk tuşlara dön", _use_usual_keys, "quiet")
	_show_keys()
	return UiKit.column(10, [columns, UiKit.row(12, [UiKit.grow(_key_note), _usual])])


func _ask(action: String) -> void:
	_asking = action
	_key_note.text = KEY_HELP if action == "" else "%s için yeni tuşa bas. Vazgeçmek için Esc." % KeyMap.CAPTIONS[action]
	_show_keys()


func _show_keys() -> void:
	for a: String in _key_buttons:
		var b: Button = _key_buttons[a]
		b.text = "Tuşa bas" if a == _asking else KeyMap.name_of(a)
		UiKit.tighten(b, Vector2(12, 3))
		b.remove_theme_color_override("font_color")
		b.remove_theme_color_override("font_focus_color")
		if a == _asking:
			for box: String in ["normal", "focus", "hover"]:
				b.add_theme_stylebox_override(box, UiKit.block_box(UiKit.ORANGE_FULL, Vector2(12, 3), 11.0))
			b.add_theme_color_override("font_color", UiKit.CARD)
			b.add_theme_color_override("font_focus_color", UiKit.CARD)
	_usual.disabled = KeyMap.is_usual()


func _use_usual_keys() -> void:
	KeyMap.reset()
	GameSettings.save_file()
	changed.emit("keys")
	_ask("")


## A row that waits takes the next key; Esc or a click elsewhere leaves it be.
func _input(event: InputEvent) -> void:
	if _asking == "":
		return
	if event is InputEventMouseButton and event.pressed:
		if not (_key_buttons[_asking] as Button).get_global_rect().has_point(event.position):
			_ask("")
	elif event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		var key := int((event as InputEventKey).physical_keycode)
		if key == KEY_ESCAPE:
			_ask("")
		elif not KeyMap.allows(_asking, key):
			_key_note.text = "%s tuşunun kendi işi var, başkasını seç." % KeyMap.key_name(key)
		else:
			var action := _asking
			var other := KeyMap.choose(action, key)
			GameSettings.save_file()
			changed.emit("keys")
			_ask("")
			if other != "":
				_key_note.text = "Bu tuş “%s” içindi. Onun yeni tuşu: %s." % [KeyMap.CAPTIONS[other], KeyMap.name_of(other)]


# --- rows --------------------------------------------------------------------------------

func _choice(caption: String, key: String, options: Array) -> Control:
	var row := UiKit.row(6)
	row.add_child(UiKit.grow(UiKit.text(caption, 19)))
	var group := ButtonGroup.new()
	for o: Array in options:
		var b := UiKit.button(o[1], Callable(), "frame")
		b.toggle_mode = true
		b.button_group = group
		UiKit.choice(b)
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
