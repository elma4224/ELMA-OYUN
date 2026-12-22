class_name DroneBook
extends CanvasLayer
## The drone's hand book, open beside the drone while DroneWork is at it: signs
## and what they mean, the steps of a repair one under the other, the parts
## that wait to be mounted, the numbers of the drone and its autopilot. Below
## lie the four tools; rings on the picture show where to put the hand.

const SHEET := 404.0                            # width of the page
const EDGE := 14.0
const TAB_H := 46.0
const SAY_TIME := 3.4
const TAGS := {"jet": "Motor", "cell": "Pil", "cable": "Kablo kutusu", "claw": "Kollar", "lens": "Göz"}

var work: DroneWork
var page := "repair"                            # "repair", "parts", "computer"
var root: Control
var sheet: PanelContainer
var tray: PanelContainer
var marks: Control
var glass: PanelContainer                       # the computer's picture, large, while the lens is set
var leave_slip: PanelContainer
var _tabs := {}
var _body: VBoxContainer
var _rows: Array = []                           # of the open job: [number, text, row]
var _said: PanelContainer
var _said_label: Label
var _said_left := 0.0
var _cards := {}                                # tool -> Button
var _wink := ""
var _wink_t := 0.0
var _clock := 0.0
var _slip: StyleBox


func _init() -> void:
	layer = 5
	name = "DroneBook"


func setup(p_work: DroneWork) -> void:
	work = p_work
	_slip = UiKit.slip_box(Vector2.ZERO)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	marks = Control.new()
	marks.name = "Marks"
	marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(_draw_marks)
	root.add_child(marks)
	_build_sheet()
	_build_tray()
	_build_glass()
	_build_said()
	leave_slip = UiKit.boxed(UiKit.slip_box(Vector2(12, 7)), UiKit.row(8, [UiKit.key(KeyMap.name_of("leave_bench"), 15), UiKit.button("Bırak", work.leave, "quiet")]))
	leave_slip.name = "Leave"
	leave_slip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	leave_slip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	leave_slip.offset_right = -18
	leave_slip.offset_left = -18
	leave_slip.offset_top = 16
	root.add_child(leave_slip)
	show_front()


func _wide() -> float:
	return roundf(SHEET * UiKit.text_scale)


## So much of the picture's left side lies under the book (pixels).
func width() -> float:
	return EDGE + _wide() + 10.0


## Whether the pointer is over paper and not over the drone.
func covers(p: Vector2) -> bool:
	for c: Control in [sheet, tray, leave_slip]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p):
			return true
	return p.y < EDGE + TAB_H and p.x < width()


# --- building --------------------------------------------------------------------------------

func _build_sheet() -> void:
	var row := UiKit.row(4)
	row.name = "Tabs"
	row.position = Vector2(EDGE + 16, EDGE)
	var group := ButtonGroup.new()
	for t: Array in [["repair", "Tamir"], ["parts", "Parçalar"], ["computer", "Bilgisayar"]]:
		var b := UiKit.button(t[1], Callable())
		b.name = "Tab_" + String(t[0])
		b.theme_type_variation = "TabButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", UiKit.px(19))
		b.pressed.connect(open_page.bind(t[0]))
		row.add_child(b)
		_tabs[t[0]] = b
	root.add_child(row)
	sheet = PanelContainer.new()
	sheet.name = "Sheet"
	sheet.add_theme_stylebox_override("panel", UiKit.sheet_box(Vector2(24, 20)))
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet.anchor_bottom = 1.0
	sheet.offset_left = EDGE
	sheet.offset_top = EDGE + TAB_H - 6.0
	sheet.offset_right = EDGE + _wide()
	sheet.offset_bottom = -EDGE
	root.add_child(sheet)
	_body = UiKit.column(8)
	sheet.add_child(_body)


func _build_tray() -> void:
	var row := UiKit.row(6)
	for i in RepairData.TOOLS.size():
		var id: String = RepairData.TOOLS[i]
		var b := Button.new()
		b.name = "Tool_" + id
		b.theme_type_variation = "RowButton"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(98, 92) * UiKit.text_scale
		b.pressed.connect(work.pick.bind(id))
		var c := UiKit.column(0)
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pic := UiKit.image(UiKit.pic("dtool_" + id), 50.0 * UiKit.text_scale)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(pic)
		var line := UiKit.row(5, [UiKit.key(str(i + 1), 12), UiKit.text(RepairData.TOOL_NAMES[id], 15, UiKit.INK, UiKit.STRONG)])
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(line)
		b.add_child(c)
		row.add_child(b)
		_cards[id] = b
	tray = UiKit.boxed(UiKit.slip_box(Vector2(10, 7)), row)
	tray.name = "Tray"
	tray.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(tray)


func _build_glass() -> void:
	var pic := TextureRect.new()
	pic.texture = work.stand.screen.get_texture()
	pic.custom_minimum_size = Vector2(272, 172)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass = UiKit.boxed(UiKit.slip_box(Vector2(12, 10)), UiKit.column(6, [UiKit.text("Bilgisayardaki görüntü", 16, UiKit.INK, UiKit.STRONG), pic]))
	glass.name = "Glass"
	glass.visible = false
	root.add_child(glass)


func _build_said() -> void:
	_said_label = UiKit.text("", 22, UiKit.INK, UiKit.HAND)
	_said = UiKit.boxed(UiKit.slip_box(Vector2(18, 7)), _said_label)
	_said.name = "Said"
	_said.visible = false
	root.add_child(_said)


# --- pages --------------------------------------------------------------------------------------

func open_page(id: String) -> void:
	if id != page or work.job != "":
		UiSounds.play("page")
	if work.job != "":
		work.stop_job()
	page = id
	show_front()


func _start_page() -> void:
	UiKit.clear(_body)
	_rows.clear()
	glass.visible = false
	for id: String in _tabs:
		(_tabs[id] as Button).set_pressed_no_signal(id == page)


func _drone() -> Dictionary:
	return work.state.drones[work.index]


## The page of the open tab.
func show_front() -> void:
	_start_page()
	match page:
		"repair":
			_signs()
		"parts":
			_parts()
		"computer":
			_computer()


## What one notices, and where to look then.
func _signs() -> void:
	_body.add_child(UiKit.heading("Ne oluyor?", 29))
	var fault: String = _drone()["fault"]
	var line := "%s çalışıyor. Bozulursa belirtisini burada ara." % DroneData.NAMES[work.index]
	if fault != "":
		line = "%s: %s" % [DroneData.NAMES[work.index], (DroneData.FAULTS[fault]["sign"] as String)]
	_body.add_child(UiKit.boxed(UiKit.slip_box(Vector2(14, 9)), UiKit.para(line, 22, UiKit.INK if fault == "" else UiKit.ORANGE, UiKit.HAND)))
	for id: String in DroneData.FAULTS:
		var f: Dictionary = DroneData.FAULTS[id]
		var words := UiKit.column(0, [UiKit.text(f["part"], 20, UiKit.INK, UiKit.STRONG), UiKit.para(f["sign"], 17, UiKit.INK_SOFT)])
		_body.add_child(_row_button("fix_" + id, 62, words, work.start.bind(id), "Page_" + id))
	_body.add_child(UiKit.para("Sayfayı buradan ya da dronun üstünden aç.", 16, UiKit.INK_SOFT))


## A line of a list with a picture; the whole line can be pressed.
func _row_button(pic: String, side: float, words: Control, on_press: Callable, n: String) -> Button:
	var b := Button.new()
	b.name = n
	b.theme_type_variation = "RowButton"
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size.y = (side + 14.0) * UiKit.text_scale
	b.pressed.connect(on_press)
	b.mouse_entered.connect(func() -> void: UiSounds.play("hover"))
	b.button_down.connect(func() -> void: UiSounds.play("press"))
	var place := CenterContainer.new()
	place.custom_minimum_size = Vector2(side * 1.25, side) * UiKit.text_scale
	place.add_child(UiKit.image(UiKit.pic(pic), side * UiKit.text_scale))
	var r := UiKit.row(12, [place, UiKit.grow(words)])
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_left = 8
	r.offset_right = -8
	b.add_child(r)
	for c: Node in b.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _parts() -> void:
	var d := _drone()
	_body.add_child(UiKit.heading("Parçalar", 29))
	var waiting := work.state.parts_for(work.index)
	var got: Array = d["parts"]
	var s: Array = UiKit.scroller(8)
	var list: VBoxContainer = s[1]
	_body.add_child(UiKit.fill(s[0]))
	if not (d["missing"] as Array).is_empty():
		var n: int = DroneData.KIT.size() - (d["missing"] as Array).size()
		list.add_child(_row_button("drone_kit", 84, UiKit.column(1, [UiKit.text("Dron takımı", 21, UiKit.INK, UiKit.STRONG),
			UiKit.para("Dokuz parça elle takılıyor. %s" % ("Başlamak için bas." if n == 0 else "Takılı olan: %d." % n), 17, UiKit.INK_SOFT)]), work.start.bind("kit"), "Page_kit"))
		return
	if _grounded() and not "pilot" in waiting:
		list.add_child(UiKit.para("Bu dron otopilot kartı olmadan kalkmaz. Kart terminalde satılıyor.", 18, UiKit.ORANGE))
	if waiting.is_empty():
		list.add_child(UiKit.para("Takılmayı bekleyen parça yok. Yenilerini terminalden alırsın.", 18, UiKit.INK_SOFT))
	else:
		for id: String in waiting:
			var p := DroneData.info(id)
			list.add_child(_row_button("drone_" + id, 84, UiKit.column(1, [UiKit.text("%s tak" % p["name"], 21, UiKit.INK, UiKit.STRONG), UiKit.para(p["text"], 17, UiKit.INK_SOFT)]), work.start.bind(id), "Page_" + id))
	if not got.is_empty():
		list.add_child(UiKit.rule())
		list.add_child(UiKit.text("Dronun üstünde", 20, UiKit.INK, UiKit.HEAD))
		for id: String in got:
			var place := CenterContainer.new()
			place.custom_minimum_size = Vector2(56, 40) * UiKit.text_scale
			place.add_child(UiKit.image(UiKit.pic("drone_" + id), 42.0 * UiKit.text_scale))
			list.add_child(UiKit.row(10, [place, UiKit.text(DroneData.info(id)["name"], 18)]))


## The player flies only the first drone from the console; the others need a card.
func _grounded() -> bool:
	return work.index > 0 and not "pilot" in (_drone()["parts"] as Array)


func _computer() -> void:
	var d := _drone()
	_body.add_child(UiKit.heading(DroneData.NAMES[work.index], 29))
	var n := DroneData.numbers(d["parts"], d["fault"])
	var rows := [["Tarayıcı", "%d metre" % int(n["scan"]) if float(n["scan"]) > 0.0 else "çalışmıyor"], ["Taşlar parlak kalır", "%s saniye" % str(snappedf(n["shown"], 0.1)).replace(".", ",")],
		["Sepet", "%d taş" % int(n["cage"])], ["Dolu pil", UiKit.time_text(n["battery"])], ["Hız", "%s m/sn" % str(snappedf(n["speed"], 0.1)).replace(".", ",")]]
	for r: Array in rows:
		_body.add_child(UiKit.row(6, [UiKit.text(r[0], 19), UiKit.grow(UiKit.dotted()), UiKit.text(r[1], 19, UiKit.INK, UiKit.STRONG)]))
	_body.add_child(UiKit.gap(4.0))
	_body.add_child(UiKit.rule())
	_body.add_child(UiKit.text("Otopilot", 24, UiKit.INK, UiKit.HEAD))
	if not "pilot" in d["parts"]:
		_body.add_child(UiKit.para("Otopilot kartı yok. %s" % ("Kart takılmadan bu dron kalkmaz." if _grounded() else "Kartı takınca dron taşları kendi toplar."), 18, UiKit.INK_SOFT))
		return
	var on: bool = d["auto"]
	var words := "Dron taşları kendi topluyor."
	if not on:
		words = "Dron yerinde duruyor. Açarsan taşları kendi toplar."
	elif work.index == 0:
		words += " Masadan sen de uçurabilirsin."
	_body.add_child(UiKit.para(words, 18, UiKit.INK_SOFT))
	var b := UiKit.button("Otopilotu kapat" if on else "Otopilotu aç", func() -> void:
		work.state.set_auto(work.index, not on)
		UiSounds.play("latch")
		show_front(), "frame" if on else "block")
	b.name = "Pilot"
	b.focus_mode = Control.FOCUS_NONE
	_body.add_child(b)


# --- a job -----------------------------------------------------------------------------------------

func show_job() -> void:
	if work.job != "":
		page = "repair" if DroneData.FAULTS.has(work.job) else "parts"
	_start_page()
	var back := UiKit.button("Belirtiler" if page == "repair" else "Parça listesi", work.stop_job, "quiet")
	back.name = "Back"
	back.focus_mode = Control.FOCUS_NONE
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_body.add_child(back)
	_body.add_child(UiKit.heading(RepairData.title(work.job), 29))
	var short := work.steps.size() <= 5
	var pic := UiKit.pic(("fix_" if DroneData.FAULTS.has(work.job) else "drone_") + work.job)
	if pic != null:
		var place := CenterContainer.new()
		place.custom_minimum_size.y = (172.0 if short else 104.0) * UiKit.text_scale
		var size := pic.get_size()
		var side := place.custom_minimum_size.y - 10.0
		place.add_child(UiKit.image(pic, side * maxf(size.x, size.y) / size.y if size.x < size.y * 1.7 else 290.0))
		_body.add_child(UiKit.boxed(UiKit.frame_box(Color(UiKit.INK, 0.55), "frame", Vector2(6, 5)), place))
	if work.healthy:
		_body.add_child(UiKit.boxed(UiKit.slip_box(Vector2(14, 9)), UiKit.para("Burası sağlam. Başka sayfaya bak.", 22, UiKit.INK, UiKit.HAND)))
	var s: Array = UiKit.scroller(9 if short else 6)
	_body.add_child(UiKit.fill(s[0]))
	for i in work.steps.size():
		var number := Control.new()
		number.custom_minimum_size = Vector2(32, 32) * UiKit.text_scale
		number.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		number.draw.connect(_draw_number.bind(number, i))
		var words := UiKit.para(work.steps[i]["text"], 19 if short else 18)
		var line := UiKit.row(11, [number, UiKit.grow(words)])
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		(s[1] as VBoxContainer).add_child(line)
		_rows.append([number, words, line])
	show_step()


## Marks the step that is on; what is done gets its tick.
func show_step() -> void:
	for i in _rows.size():
		var words: Label = _rows[i][1]
		var is_on := i == work.at_step and not work.healthy and not work.over
		words.add_theme_font_override("font", UiKit.font(UiKit.STRONG if is_on else UiKit.BODY))
		words.add_theme_color_override("font_color", UiKit.INK if is_on or i > work.at_step else UiKit.INK_SOFT)
		(_rows[i][0] as Control).queue_redraw()
	if work.at_step < _rows.size() and is_inside_tree():
		var scroll := (_rows[work.at_step][2] as Control).get_parent().get_parent() as ScrollContainer
		if scroll != null:
			scroll.ensure_control_visible.call_deferred(_rows[work.at_step][2])
	glass.visible = work.now().get("do", "") == "turn"


func _draw_number(c: Control, i: int) -> void:
	var mid := c.size / 2.0
	var r := minf(c.size.x, c.size.y) / 2.0 - 2.0
	var is_on := i == work.at_step and not work.healthy and not work.over
	var ready := (i < work.at_step or work.over) and not work.healthy
	if ready:
		c.draw_arc(mid, r, 0.0, TAU, 32, UiKit.GREEN, 1.8, true)
		c.draw_polyline(PackedVector2Array([mid + Vector2(-0.44, 0.02) * r, mid + Vector2(-0.10, 0.38) * r, mid + Vector2(0.50, -0.38) * r]), UiKit.GREEN, 3.0, true)
		return
	if is_on:
		c.draw_circle(mid, r + 1.0, UiKit.ORANGE, true, -1.0, true)
	else:
		c.draw_arc(mid, r, 0.0, TAU, 32, Color(UiKit.INK, 0.7), 1.8, true)
	var f := UiKit.font(UiKit.HEAD_BOLD)
	var size := UiKit.px(20)
	var s := str(i + 1)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(f, mid + Vector2(-w / 2.0, size * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiKit.SLIP if is_on else UiKit.INK)


func show_done() -> void:
	glass.visible = false
	show_step()
	var d := _drone()
	var words := "Dron uçuşa hazır."
	if work.job == "pilot":
		words = "Otopilot açık. Dron taşları artık kendi toplar."
	elif _grounded():
		words = "Dron tamam. Otopilot kartını da takınca uçar."
	elif work.job != "kit" and DroneData.PARTS.has(work.job):
		words = "%s takıldı." % DroneData.info(work.job)["name"]
	elif d["fault"] != "":
		words = "%s hâlâ arızalı." % DroneData.NAMES[work.index]
	var c := UiKit.row(14, [UiKit.stamp("TAMAM", UiKit.GREEN, -7.0, 27.0), UiKit.grow(UiKit.para(words, 19, UiKit.INK, UiKit.STRONG))])
	_body.add_child(c)
	var more := work.state.parts_for(work.index).size() > 0
	var b := UiKit.button("Sıradaki parça" if more else "Bitti", open_page.bind("parts") if more else work.leave)
	b.name = "Done"
	b.focus_mode = Control.FOCUS_NONE
	_body.add_child(b)


func show_tool() -> void:
	for id: String in _cards:
		(_cards[id] as Button).set_pressed_no_signal(id == work.tool)


## A line under the picture, in handwriting.
func say(s: String) -> void:
	_said_label.text = s
	_said_left = SAY_TIME
	_said.visible = true
	_said.modulate.a = 1.0
	_said.reset_size()


## The tool that is needed nods in its place.
func wink(id: String) -> void:
	_wink = id
	_wink_t = 1.0


# --- every frame -------------------------------------------------------------------------------------

func step(delta: float) -> void:
	_clock += delta
	var size := root.size
	var mid := (width() + size.x) / 2.0
	tray.reset_size()
	tray.position = Vector2(mid - tray.size.x / 2.0, size.y - tray.size.y - 14.0)
	glass.position = Vector2(size.x - glass.size.x - 18.0, 74.0 * UiKit.text_scale)
	if _said_left > 0.0:
		_said_left -= delta
		_said.position = Vector2(mid - _said.size.x / 2.0, tray.position.y - _said.size.y - 10.0)
		_said.modulate.a = clampf(_said_left / 0.4, 0.0, 1.0)
		if _said_left <= 0.0:
			_said.visible = false
	if _wink_t > 0.0:
		_wink_t = maxf(0.0, _wink_t - delta / 0.9)
		(_cards[_wink] as Button).position.y = -absf(sin(_wink_t * PI * 3.0)) * 9.0 * _wink_t
	marks.queue_redraw()


## Rings where something can be done, with what the pointer has to do there.
func _draw_marks() -> void:
	if work.leaving:
		return
	var cam := work.room.camera
	var s := work.now()
	var first := true
	for t: Dictionary in work.targets():
		if cam.is_position_behind(t["at"]):
			continue
		var p := cam.unproject_position(t["at"])
		var on: bool = t["id"] == work.aim
		var r := clampf(work.radius_on_screen(t), 13.0, 92.0) + 5.0
		if work.job == "":
			_draw_ring(p, r * 0.62, on, 0.85 if on else 0.45)
			if on:
				_tag(Vector2(p.x, p.y - r * 0.62 - 12.0), TAGS[t["id"]])
			continue
		var beat := 0.0 if on else 2.5 * sin(_clock * 3.4)
		_draw_ring(p, r + beat, on, 1.0)
		var a := float(work.amount.get(t["id"], 0.0))
		if a > 0.0:
			marks.draw_arc(p, r + 8.0, -PI / 2.0, -PI / 2.0 + TAU * a, 48, UiKit.INK, 9.0, true)
			marks.draw_arc(p, r + 8.0, -PI / 2.0, -PI / 2.0 + TAU * a, 48, UiKit.ORANGE_FILL, 5.5, true)
		elif first and not work.pressing:
			_tag(Vector2(p.x, p.y - r - 12.0), RepairData.HOW[s["do"]] if work.plug == "" else "Yuvasına tak")
		first = false


## A ring drawn with a pen: ink round it, orange in it, open at one place.
func _draw_ring(p: Vector2, r: float, on: bool, alpha: float) -> void:
	var from := -0.6 + _clock * (0.0 if on else 0.35)
	marks.draw_arc(p, r, from, from + TAU * 0.94, 48, Color(UiKit.INK, 0.8 * alpha), 6.0 if on else 5.0, true)
	marks.draw_arc(p, r, from, from + TAU * 0.94, 48, Color(UiKit.SLIP if on else UiKit.ORANGE_FILL, alpha), 3.4 if on else 2.6, true)


func _tag(at: Vector2, words: String) -> void:
	var f := UiKit.font(UiKit.STRONG)
	var size := UiKit.px(16)
	var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Rect2(at.x - w / 2.0 - 11.0, at.y - 27.0 * UiKit.text_scale, w + 22.0, 27.0 * UiKit.text_scale)
	box.position.x = maxf(box.position.x, width() + 4.0)
	marks.draw_style_box(_slip, box)
	marks.draw_string(f, Vector2(box.position.x + 11.0, box.end.y - 8.0 * UiKit.text_scale), words, HORIZONTAL_ALIGNMENT_LEFT, -1, size, UiKit.INK)
