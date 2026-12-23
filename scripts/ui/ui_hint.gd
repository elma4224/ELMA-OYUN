class_name UiHint
extends PanelContainer
## The word or two that come up when the pointer rests on a thing. It lies on
## the page like any other slip, over the thing it speaks of, and lets the mouse
## through: Godot's own tooltip is a window that swallows the clicks on whatever
## lies under it, and cuts the soft shadow off at its corners.
##
##   UiHint.give(button, "Bir ekle")

const WAIT := 0.45                       # seconds the pointer rests first
const AWAY := 6.0                        # pixels between the thing and the slip
const EDGE := 8.0
const WIDEST := 300.0

var owner_: Control


static func give(c: Control, words: String) -> void:
	c.set_meta("hint", words)
	c.mouse_entered.connect(_rest.bind(c))
	c.mouse_exited.connect(drop.bind(c))
	c.tree_exiting.connect(drop.bind(c))
	c.visibility_changed.connect(_hidden.bind(c))
	if c is BaseButton:
		(c as BaseButton).button_down.connect(drop.bind(c))


static func _hidden(c: Control) -> void:
	if not c.is_visible_in_tree():
		drop(c)


## What a thing says when the pointer rests on it.
static func of(c: Control) -> String:
	return String(c.get_meta("hint", ""))


static func shown(c: Control) -> UiHint:
	var h: Variant = c.get_meta("hint_slip") if c.has_meta("hint_slip") else null
	return h as UiHint if is_instance_valid(h) else null


static func _rest(c: Control) -> void:
	var turn := int(c.get_meta("hint_turn", 0)) + 1
	c.set_meta("hint_turn", turn)
	# (by its number: the thing may be gone by then)
	c.get_tree().create_timer(WAIT, true, false, true).timeout.connect(_ripe.bind(c.get_instance_id(), turn))


static func _ripe(id: int, turn: int) -> void:
	var c := instance_from_id(id) as Control
	if c != null and c.is_visible_in_tree() and int(c.get_meta("hint_turn")) == turn:
		show_over(c)


## Puts the slip there at once.
static func show_over(c: Control) -> void:
	if shown(c) != null:
		return
	var page := c
	while page.get_parent() is Control:
		page = page.get_parent()
	var h := UiHint.new()
	h.owner_ = c
	c.set_meta("hint_slip", h)
	page.add_child(h)


static func drop(c: Control) -> void:
	c.set_meta("hint_turn", int(c.get_meta("hint_turn", 0)) + 1)
	var h := shown(c)
	c.remove_meta("hint_slip")
	if h != null:
		h.queue_free()


func _init() -> void:
	name = "Hint"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_level = true
	z_index = 50
	add_theme_stylebox_override("panel", UiKit.slip_box(Vector2(12, 7), 14.0))


func _ready() -> void:
	var words := UiHint.of(owner_)
	var l := UiKit.text(words, 17)
	add_child(l)
	if l.get_combined_minimum_size().x > WIDEST:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = WIDEST
	resized.connect(_settle)
	reset_size()
	_settle()


## Over the thing, under it when there is no room above, always on the screen.
func _settle() -> void:
	if not is_instance_valid(owner_) or not owner_.is_inside_tree():
		return
	var view := get_viewport_rect().grow(-EDGE)
	var r := owner_.get_global_rect()
	var p := Vector2(r.get_center().x - size.x * 0.5, r.position.y - AWAY - size.y)
	if p.y < view.position.y:
		p.y = r.end.y + AWAY
	global_position = Vector2(clampf(p.x, view.position.x, maxf(view.position.x, view.end.x - size.x)), p.y).round()
