class_name BeamHud
extends CanvasLayer
## Over the window while the beam is manned: the ring with its strain, what
## lies in it, and a slip with the keys. The ring is the only pointer.

const TELL_TIME := 3.4

var beam: BeamStation
var root: Control
var ring: Control
var slip: PanelContainer
var card: PanelContainer
var told: PanelContainer
var _told_label: Label
var _told_left := 0.0
var _card_key := ""
var _at := Vector2(640, 360)
var _bin: Label


func _init() -> void:
	layer = 5
	name = "BeamHud"


func setup(p_beam: BeamStation) -> void:
	beam = p_beam
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	ring = Control.new()
	ring.name = "Ring"
	ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.draw.connect(_draw_ring)
	root.add_child(ring)
	_bin = UiKit.text("", 18, UiKit.INK, UiKit.STRONG)
	slip = UiKit.boxed(UiKit.slip_box(Vector2(16, 9)), UiKit.row(10, [
		UiKit.mark("rock", 22), _bin, UiKit.gap(8.0),
		UiKit.key("Sol tık", 15), UiKit.text("Basılı tut, çek", 17), UiKit.gap(4.0), UiKit.key(KeyMap.name_of("leave_bench"), 15), UiKit.text("Kalk", 17)]))
	slip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	slip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	slip.offset_top = -20
	slip.offset_bottom = -20
	root.add_child(slip)
	card = UiKit.boxed(UiKit.slip_box(Vector2(12, 7)), Control.new())
	card.visible = false
	root.add_child(card)
	_told_label = UiKit.text("", 23, UiKit.INK, UiKit.HAND)
	told = UiKit.boxed(UiKit.slip_box(Vector2(20, 7)), _told_label)
	told.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	told.grow_horizontal = Control.GROW_DIRECTION_BOTH
	told.grow_vertical = Control.GROW_DIRECTION_BEGIN
	told.offset_top = -82
	told.offset_bottom = -82
	told.visible = false
	root.add_child(told)
	if int(beam.state.stats["caught"]) < 3:
		tell("Kayayı halkada tut. Halka kızarırsa bir nefes bırak.")
	_refresh()


func move_ring(at: Vector2) -> void:
	_at = at
	var cam := beam.room.camera
	if cam.is_inside_tree():
		beam.aim = cam.project_ray_normal(at)


func tell(s: String) -> void:
	_told_label.text = s
	_told_left = TELL_TIME
	told.visible = true
	told.modulate.a = 1.0
	told.reset_size()


func caught(info: Dictionary) -> void:
	tell("%s, %d gram. Kutuda." % [GeodeBench.SHELL_NAMES[info["shell"]], int(info["grams"])])
	_refresh()


func _refresh() -> void:
	_bin.text = "%d / %d" % [beam.state.bin.size(), beam.state.bin_size()]


func _process(delta: float) -> void:
	# the picture may move under a resting mouse (gliding in)
	move_ring(_at)
	ring.queue_redraw()
	_show_card()
	if _told_left > 0.0:
		_told_left -= delta
		if _told_left <= 0.0:
			told.visible = false
		elif _told_left < 0.4:
			told.modulate.a = _told_left / 0.4


## What lies in the ring: its picture, name and weight, beside the ring.
func _show_card() -> void:
	var s := beam.held if not beam.held.is_empty() else beam.under
	card.visible = not s.is_empty() and beam.mode == BeamStation.Mode.ON
	if s.is_empty():
		return
	var info: Dictionary = s["info"]
	var far := beam.held.is_empty() and beam.distance_of(s) > beam.reach()
	var key := "%s%d%s" % [info["shell"], info["grams"], far]
	if key != _card_key:
		_card_key = key
		for c in card.get_children():
			card.remove_child(c)
			c.queue_free()
		card.add_child(UiKit.row(8, [UiKit.image(UiKit.pic("shell_" + String(info["shell"])), 42), UiKit.column(0, [
			UiKit.text(GeodeBench.SHELL_NAMES[info["shell"]], 18, UiKit.PURPLE if info["memory"] != "" else UiKit.INK, UiKit.STRONG),
			UiKit.text("Uzak, yaklaşsın" if far else "%d gr" % int(info["grams"]), 16, UiKit.ORANGE if far else UiKit.INK_SOFT)])]))
		card.reset_size()
	var r := _ring_px()
	var x := _at.x + r + 22.0
	if x + card.size.x > root.size.x - 16.0:
		x = _at.x - r - 22.0 - card.size.x
	card.position = Vector2(x, clampf(_at.y - card.size.y / 2.0, 16.0, root.size.y - card.size.y - 90.0))


func _ring_px() -> float:
	var cam := beam.room.camera
	return tan(beam.ring_angle()) / tan(deg_to_rad(cam.fov) / 2.0) * root.size.y / 2.0


func _draw_ring() -> void:
	if beam.mode != BeamStation.Mode.ON:
		return
	var r := _ring_px()
	var strain := beam.strain
	var idle := beam._wait > 0.0
	var line := Color(UiKit.PAPER, 0.35 if idle else 0.95)
	if not beam.held.is_empty():
		var c := beam.room.camera.unproject_position(beam.held["pos"])
		ring.draw_line(_at + (c - _at).limit_length(r), c, Color(UiKit.PAPER, 0.5), 1.5, true)
	# paper-white ring with four gaps, on a dark hairline so it reads over anything
	for i in 4:
		var a0 := TAU * i / 4.0 + 0.16
		ring.draw_arc(_at, r, a0, a0 + TAU / 4.0 - 0.32, 28, Color(UiKit.INK, 0.55), 6.0, true)
		ring.draw_arc(_at, r, a0, a0 + TAU / 4.0 - 0.32, 28, line, 3.0, true)
	ring.draw_circle(_at, 3.0, line)
	# the strain runs round the outside
	if strain > 0.01:
		var col := UiKit.PAPER.lerp(UiKit.ORANGE_FILL, smoothstep(0.35, 0.75, strain))
		if strain > 0.78:
			col = UiKit.ORANGE_FILL.lerp(Color("e2472b"), smoothstep(0.78, 1.0, strain))
		ring.draw_arc(_at, r + 11.0, -PI / 2.0, -PI / 2.0 + TAU * minf(strain, 1.0), 64, Color(UiKit.INK, 0.5), 9.0, true)
		ring.draw_arc(_at, r + 11.0, -PI / 2.0, -PI / 2.0 + TAU * minf(strain, 1.0), 64, col, 6.0, true)
