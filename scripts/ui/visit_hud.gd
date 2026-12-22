class_name VisitHud
extends CanvasLayer
## The words of a visit: one slip at the bottom edge. What the visitor says
## stands there three times: in their own letters, as it sounds, and below the
## dotted line what the translator makes of it. The player's own remarks are
## written by hand. Answers are a short list with number keys.

signal next_wanted
signal picked(i: int)

const WIDTH := 900.0

var root: Control
var slip: PanelContainer
var curtain: ColorRect
var visor: ColorRect                     # the helmet's glass, seen from inside
var _box: MarginContainer
var _script: HBoxContainer
var _sound: HBoxContainer
var _meaning: Label
var _next: Control
var _line: Array = []
var _level := 0
var _choices: Array[Button] = []


func _init() -> void:
	layer = 6
	name = "VisitHud"


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	visor = ColorRect.new()
	visor.name = "Visor"
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/visor_rim.gdshader")
	visor.material = m
	visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visor.visible = false
	root.add_child(visor)
	curtain = ColorRect.new()
	curtain.color = Color(UiKit.INK, 0.0)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(curtain)
	_box = MarginContainer.new()
	slip = UiKit.boxed(UiKit.sheet_box(Vector2(26, 18)), _box)
	slip.name = "Slip"
	slip.custom_minimum_size = Vector2(WIDTH, 0)
	slip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	slip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slip.offset_top = -22
	slip.offset_bottom = -22
	slip.visible = false
	root.add_child(slip)


func hide_slip() -> void:
	slip.visible = false
	_choices.clear()


func _fresh(content: Control) -> void:
	UiKit.clear(_box)
	_choices.clear()
	_box.add_child(content)
	slip.visible = true
	slip.reset_size()


func _next_key() -> Control:
	_next = UiKit.row(8, [UiKit.gap(), UiKit.key("Boşluk", 15), UiKit.text("Devam", 17, UiKit.INK_SOFT)])
	_next.modulate.a = 0.0
	return _next


## Through the player's own eyes: how far the visor is down, 0 .. 1.
func set_visor(k: float) -> void:
	visor.visible = k > 0.0
	(visor.material as ShaderMaterial).set_shader_parameter("shut", k)


## Something seen, written in the player's hand.
func show_note(s: String) -> void:
	var l := UiKit.hand(s, 26, UiKit.INK)
	l.custom_minimum_size = Vector2(WIDTH - 60, 62)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fresh(UiKit.column(4, [l, _next_key()]))
	_next.modulate.a = 1.0


## A line of the visitor's; nothing of it is visible yet (see reveal).
func show_line(who: String, line: Array, level: int) -> void:
	_line = line
	_level = level
	var p := VisitData.who(who)
	var colour: Color = UiKit.SPEAKER[who]
	_script = UiKit.row(16)
	_sound = UiKit.row(9)
	for piece in line:
		var word: String = piece[0]
		var plain := word.replace("…", "").replace("—", "").strip_edges() == ""
		var a := UiKit.text("" if plain else word, 25, colour, UiKit.ZUVA)
		var b := UiKit.text(word, 27, UiKit.INK, UiKit.STRONG)
		a.modulate.a = 0.0
		b.modulate.a = 0.0
		_script.add_child(a)
		_sound.add_child(b)
	_meaning = UiKit.para("", 23, UiKit.INK_SOFT)
	_meaning.custom_minimum_size = Vector2(560, 32)
	var words := UiKit.column(5, [_sound, UiKit.dotted(), _meaning, _next_key()])
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card := UiKit.column(0, [UiKit.heading(p["name"], 30, colour), UiKit.text(p["trade"], 17, UiKit.INK_SOFT), UiKit.gap(3.0), _script])
	card.custom_minimum_size.x = 236
	var parts: Array = []
	var face := UiKit.pic("who_" + who)
	if face != null:
		parts.append(UiKit.image(face, 112))
	parts.append_array([card, words])
	_fresh(UiKit.row(20, parts))


## The first `n` pieces have been spoken.
func reveal(n: int) -> void:
	for i in _line.size():
		for r in [_script, _sound]:
			var l := (r as HBoxContainer).get_child(i) as Label
			var want := 1.0 if i < n else 0.0
			if l.modulate.a != want:
				if DisplayServer.get_name() == "headless":
					l.modulate.a = want
				else:
					l.create_tween().tween_property(l, "modulate:a", want, 0.14)
	_meaning.text = "" if n == 0 else ZuvaTongue.heard(_line.slice(0, n), _level)
	if n >= _line.size() and _next != null:
		_next.modulate.a = 1.0


## The player's possible answers: [{"text", "mark"}].
func show_choices(list: Array) -> void:
	var rows := UiKit.column(3)
	var made: Array[Button] = []
	for i in list.size():
		var c: Dictionary = list[i]
		var b := UiKit.button("", func() -> void: picked.emit(i))
		b.theme_type_variation = "RowButton"
		b.name = "Answer%d" % i
		var line := UiKit.row(12, [UiKit.key(str(i + 1), 16)])
		if c.has("pic") and UiKit.pic(c["pic"]) != null:
			line.add_child(UiKit.image(UiKit.pic(c["pic"]), 34))
		line.add_child(UiKit.grow(UiKit.text(c["text"], 22, UiKit.INK, UiKit.STRONG)))
		line.set_anchors_preset(Control.PRESET_FULL_RECT)
		line.offset_left = 10
		line.offset_right = -10
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(line)
		b.custom_minimum_size = Vector2(WIDTH - 60, UiKit.px(22) + 24)
		rows.add_child(b)
		made.append(b)
	_fresh(rows)
	_choices = made
	if _choices.size() > 0:
		_choices[0].grab_focus()


func has_choices() -> bool:
	return not _choices.is_empty()


## Dark for a moment while the picture changes.
func set_curtain(a: float) -> void:
	curtain.color.a = a


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not slip.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if has_choices():
			var i := k - KEY_1
			if i >= 0 and i < _choices.size():
				get_viewport().set_input_as_handled()
				picked.emit(i)
			return
		if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] or event.is_action_pressed("interact"):
			get_viewport().set_input_as_handled()
			next_wanted.emit()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and not has_choices():
		get_viewport().set_input_as_handled()
		next_wanted.emit()
