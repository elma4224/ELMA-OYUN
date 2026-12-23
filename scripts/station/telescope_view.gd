class_name TelescopeView
extends Node3D
## Looking through the big telescope of the dome: a round picture of Zuva. The
## mouse turns it slowly, the wheel goes closer; a line of text names what lies
## in the middle.

signal closed

const FOV := Vector2(9.0, 27.0)
const REACH := Vector2(17.0, 13.0)       # how far the view turns from Zuva (degrees)
const EYE := Vector3(0, 7.5, -9.0)       # outside, above the window side
const TURN := 0.0011                     # radians per mouse pixel at the widest view
## What the caption says: [azimuth, elevation from Zuva's middle, reach in degrees, title, text]
const SIGHTS := [
	[5.4, 0.8, 3.6, "Açık yüz", "Kabuk burada kalkmış. Kenarları hâlâ dökülüyor."],
	[-5.0, 2.6, 3.4, "Teraslar", "Dağın yamacını basamak basamak kesmişler. Çoğu boş duruyor."],
	[-3.2, -5.2, 3.0, "Eski su yolları", "Yedi kuyunun yolu buradan geçermiş."],
	[14.0, 3.0, 4.0, "Halka", "Kopan ne varsa buraya diziliyor. Ben de buradan topluyorum."],
	[-14.0, -2.0, 4.0, "Halka", "Kopan ne varsa buraya diziliyor. Ben de buradan topluyorum."],
	[0.0, 0.0, 3.0, "Zuva", "Ziravi, Ubzum ve Zaleya burada yaşıyormuş."],
]

var room: WorkshopRoom
var open := false
var _az := 0.0
var _el := 0.0
var _fov := FOV.y
var _show_fov := FOV.y
var _show := Vector2.ZERO
var _t := 0.0
var _layer: CanvasLayer
var _title: Label
var _text: Label


func setup(p_room: WorkshopRoom) -> void:
	room = p_room
	name = "Telescope"


func enter() -> void:
	if open:
		return
	open = true
	room.player.set_busy(true)
	room.hangar.space.look_closer(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_az = 0.0
	_el = 0.0
	_show = Vector2.ZERO
	_fov = FOV.y
	_show_fov = FOV.y + 8.0
	_t = 0.0
	_build_mask()
	step(0.0)


func leave() -> void:
	if not open:
		return
	open = false
	_layer.queue_free()
	_layer = null
	room.player.set_busy(false)
	room.hangar.space.look_closer(false)
	closed.emit()


func _build_mask() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UiKit.theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	var mask := Control.new()
	mask.name = "Mask"
	mask.set_anchors_preset(Control.PRESET_FULL_RECT)
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.draw.connect(func() -> void: _draw_mask(mask))
	root.add_child(mask)
	_title = UiKit.heading("", 26, UiKit.PAPER)
	_text = UiKit.text("", 19, UiKit.SHADE)
	for l: Label in [_title, _text]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var v := UiKit.column(0, [_title, _text])
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 0)
	v.offset_top = -78.0
	v.offset_bottom = -16.0
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	var keys := UiKit.row(8, [UiKit.key(KeyMap.name_of("leave_bench"), 17, UiKit.PAPER), UiKit.text("Kalk", 18, UiKit.PAPER), UiKit.gap(10.0), UiKit.text("Tekerlek: yaklaş", 18, UiKit.SHADE)])
	keys.position = Vector2(24, 18)
	root.add_child(keys)


## Everything outside the round eyepiece is dark; fine cross hairs inside.
func _draw_mask(m: Control) -> void:
	var c := m.size / 2.0
	var r := minf(m.size.y * 0.40, m.size.y * 0.5 - 88.0)      # clear of the caption, however large the text
	var dark := Color("0c1017")
	var ring := PackedVector2Array()
	for i in 97:
		ring.append(c + Vector2.from_angle(TAU * i / 96.0) * r)
	var far := maxf(m.size.x, m.size.y)
	for i in 96:
		var a := TAU * i / 96.0
		var b := TAU * (i + 1) / 96.0
		m.draw_colored_polygon(PackedVector2Array([ring[i], c + Vector2.from_angle(a) * far, c + Vector2.from_angle(b) * far, ring[i + 1]]), dark)
	for k in 12:
		m.draw_arc(c, r - k * 2.0, 0, TAU, 96, Color(dark, 0.5 * (1.0 - k / 12.0)), 2.2, true)
	m.draw_arc(c, r + 1.0, 0, TAU, 128, Color("3a465c"), 3.0, true)
	var line := Color(UiKit.PAPER, 0.30)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		m.draw_line(c + d * 16.0, c + d * r * 0.94, line, 1.0, true)
		for i in range(2, 10):
			var p := c + d * r * 0.1 * i
			var side := d.orthogonal() * (5.0 if i % 2 == 0 else 3.0)
			m.draw_line(p - side, p + side, line, 1.0, true)


func _process(delta: float) -> void:
	if open:
		step(delta)


func step(delta: float) -> void:
	_t += delta
	var k := 1.0 - exp(-delta * 5.0) if delta > 0.0 else 1.0
	_show = _show.lerp(Vector2(_az, _el), k)
	_show_fov = lerpf(_show_fov, _fov, 1.0 - exp(-delta * 4.0))
	var sway := Vector2(sin(_t * 0.7), cos(_t * 0.53)) * 0.05
	var dir := SpaceView.direction(SpaceView.ZUVA_AZ + _show.x + sway.x, SpaceView.ZUVA_EL + _show.y + sway.y)
	room.camera.transform = Transform3D(Basis.looking_at(dir, Vector3.UP), EYE)
	room.camera.fov = _show_fov
	var s := sight(_show.x, _show.y)
	_title.text = s[0]
	_text.text = s[1]


## What lies in the middle of the view: [title, text].
static func sight(az: float, el: float) -> Array:
	var best := ["", ""]
	var near := INF
	for s: Array in SIGHTS:
		var d := Vector2(az - float(s[0]), el - float(s[1])).length() / float(s[2])
		if d < 1.0 and d < near:
			near = d
			best = [s[3], s[4]]
	return best


func _unhandled_input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventMouseMotion:
		var f := rad_to_deg(TURN) * _show_fov / FOV.y
		_az = clampf(_az + event.relative.x * f, -REACH.x, REACH.x)
		_el = clampf(_el - event.relative.y * f, -REACH.y, REACH.y)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_fov = maxf(FOV.x, _fov * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_fov = minf(FOV.y, _fov / 0.88)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") or event.is_action_pressed("leave_bench") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		leave()
