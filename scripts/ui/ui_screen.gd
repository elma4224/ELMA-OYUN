class_name UiScreen
extends Control
## One page, a large soft card lying over the game. A subclass calls make_sheet()
## and fills `body`. Esc (or the close button) closes it; `closed` tells the
## game, which frees the page.

signal closed

const OPEN_TIME := 0.22

var sheet: PanelContainer
var body: VBoxContainer
var title_row: HBoxContainer
var title: Label
var tab_row: HBoxContainer
var can_close := true
var page := ""
var _holder: CenterContainer
var _stack: VBoxContainer
var _tabs := {}
var _closing := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiKit.theme()


## The veil, the sheet, its title and the close button.
func make_sheet(heading: String, sheet_size := Vector2(1120, 620), veil := true, with_close := true) -> void:
	if veil:
		var v := ColorRect.new()
		v.name = "Veil"
		v.color = UiKit.VEIL
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
	_holder = CenterContainer.new()
	_holder.name = "Holder"
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_stack = VBoxContainer.new()
	_stack.add_theme_constant_override("separation", 10)
	_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(_stack)
	tab_row = UiKit.row(8)
	tab_row.visible = false
	var tab_pad := MarginContainer.new()
	tab_pad.add_theme_constant_override("margin_left", 18)
	tab_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tab_pad.add_child(tab_row)
	_stack.add_child(tab_pad)
	sheet = UiKit.boxed(UiKit.sheet_box())
	sheet.name = "Sheet"
	sheet.custom_minimum_size = sheet_size
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_stack.add_child(sheet)
	body = UiKit.column(12)
	body.name = "Body"
	sheet.add_child(body)
	title = UiKit.heading(heading, 38)
	title_row = UiKit.row(18, [title, UiKit.gap()])
	body.add_child(title_row)
	if can_close and with_close:
		title_row.add_child(close_button())
	body.add_child(UiKit.rule())


func close_button(caption := "Kapat") -> Control:
	var b := UiKit.button(caption, close, "quiet")
	return UiKit.row(6, [b, UiKit.key("Esc", 15)])


## The round buttons over the page: pages is [[id, caption], ...].
func make_tabs(pages: Array, on_pick: Callable) -> void:
	tab_row.visible = true
	var group := ButtonGroup.new()
	for p: Array in pages:
		var b := UiKit.button(p[1], Callable())
		b.theme_type_variation = "TabButton"
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.x = 132
		b.pressed.connect(func() -> void:
			if page != p[0]:
				UiSounds.play("page")
			page = p[0]
			on_pick.call(p[0]))
		tab_row.add_child(b)
		_tabs[p[0]] = b


func pick_tab(id: String) -> void:
	page = id
	(_tabs[id] as Button).set_pressed_no_signal(true)


func tab_button(id: String) -> Button:
	return _tabs[id]


func _ready() -> void:
	open_anim()


func open_anim() -> void:
	UiSounds.play("open")
	if _holder == null:
		return
	modulate.a = 0.0
	_holder.offset_top = 22.0
	_holder.offset_bottom = 22.0
	var t := create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(self, "modulate:a", 1.0, OPEN_TIME * 0.7)
	t.tween_property(_holder, "offset_top", 0.0, OPEN_TIME)
	t.tween_property(_holder, "offset_bottom", 0.0, OPEN_TIME)


func close() -> void:
	if _closing:
		return
	_closing = true
	UiSounds.play("close")
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if can_close and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
