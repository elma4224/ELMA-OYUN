class_name ResearchScreen
extends UiScreen
## The research chart: 24 cards on a grid of eight columns, one lane per
## branch, joined by lines. The slip below reads out the picked card.

const COL := 133.0
const CARD := Vector2(118, 54)
const ROW := 64.0
const LANE_GAP := 8.0

var state: GameState
var picked := ""
var _chart: Control
var _slip: PanelContainer
var _money: HBoxContainer
var _cards := {}


func setup(p_state: GameState, first := "") -> void:
	state = p_state
	make_sheet("Araştırma", Vector2(1136, 640))
	body.add_theme_constant_override("separation", 10)
	_money = UiKit.row(6)
	title_row.add_child(_money)
	title_row.move_child(_money, 2)
	_chart = Control.new()
	_chart.custom_minimum_size = Vector2(COL * 8.0, ROW * 6.0 + LANE_GAP * 2.0)
	_chart.draw.connect(_draw_chart)
	body.add_child(_chart)
	for id: String in ResearchData.NODES:
		_cards[id] = _make_card(id)
	_slip = UiKit.boxed(UiKit.card_box(Vector2(20, 12)))
	_slip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_slip)
	pick(first if first != "" else _first_open())
	refresh()


func _first_open() -> String:
	for id: String in ResearchData.NODES:
		if not id in state.research and _reachable(id):
			return id
	return "gate"


## The card's place on the chart.
static func spot(id: String) -> Vector2:
	var d := ResearchData.info(id)
	var lane := ResearchData.BRANCHES.keys().find(d["branch"])
	var at: Vector2i = d["at"]
	var y := lane * (ROW * 2.0 + LANE_GAP) + at.y * ROW + (ROW - CARD.y) / 2.0
	if id == "gate":
		y = ROW * 3.0 + LANE_GAP - CARD.y / 2.0             # the gate stands where the three lanes meet
	return Vector2(at.x * COL + (COL - CARD.x) / 2.0, y)


func _reachable(id: String) -> bool:
	return (ResearchData.info(id)["needs"] as Array).all(func(n: String) -> bool: return n in state.research)


func _make_card(id: String) -> Button:
	var d := ResearchData.info(id)
	var b := UiKit.button(d["name"], func() -> void: pick(id))
	b.theme_type_variation = "RowButton"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_override("font", UiKit.font(UiKit.HEAD))
	b.add_theme_font_size_override("font_size", mini(UiKit.px(18), 21))
	b.add_theme_constant_override("line_spacing", -6)
	b.position = spot(id)
	b.size = CARD
	b.custom_minimum_size = CARD
	b.clip_text = true
	_chart.add_child(b)
	return b


func _branch_colour(id: String) -> Color:
	return ResearchData.BRANCHES[ResearchData.info(id)["branch"]]["colour"]


func refresh() -> void:
	UiKit.clear(_money)
	_money.add_child(UiKit.text("Kasan", 18, UiKit.INK_SOFT))
	_money.add_child(UiKit.money(state.money, 24))
	for id: String in _cards:
		var b: Button = _cards[id]
		var colour := _branch_colour(id)
		var pad := Vector2(7, 3)
		var done: bool = id in state.research
		var open := _reachable(id)
		var base: StyleBox
		var ink := UiKit.INK
		if done:
			base = UiKit.block_box(colour.darkened(0.30), pad)
			ink = UiKit.CARD
		elif open:
			base = SoftBox.card(UiKit.CARD, 14.0, pad, colour, 2.5)
		else:
			base = UiKit.block_box(UiKit.SHADE, pad)
			ink = Color(UiKit.INK, 0.68)
		var over := UiKit.block_box(UiKit.ORANGE_FULL, pad)
		b.add_theme_stylebox_override("normal", base)
		b.add_theme_stylebox_override("hover", over)
		b.add_theme_stylebox_override("pressed", over)
		b.add_theme_stylebox_override("focus", UiKit.empty_box(pad))
		b.add_theme_color_override("font_color", ink)
		b.add_theme_color_override("font_focus_color", ink)
		b.add_theme_color_override("font_hover_color", UiKit.CARD)
		b.add_theme_color_override("font_pressed_color", UiKit.CARD)
	_chart.queue_redraw()
	_show_slip()


func _draw_chart() -> void:
	# lanes: a faint tint per branch with its name along the left edge of the lane's gap
	var i := 0
	for br: String in ResearchData.BRANCHES:
		var col: Color = ResearchData.BRANCHES[br]["colour"]
		var y := i * (ROW * 2.0 + LANE_GAP)
		_chart.draw_style_box(SoftBox.flat(Color(col, 0.13), 20.0), Rect2(0, y, COL * 7.0, ROW * 2.0))
		var f := UiKit.font(UiKit.HEAD)
		_chart.draw_string(f, Vector2(COL * 6.0 + 2.0, y + 26.0), ResearchData.BRANCHES[br]["name"], HORIZONTAL_ALIGNMENT_RIGHT, COL - 20.0, UiKit.px(21), col.darkened(0.25))
		i += 1
	for id: String in ResearchData.NODES:
		for n: String in ResearchData.info(id)["needs"]:
			var a := spot(n) + Vector2(CARD.x, CARD.y / 2.0)
			var b := spot(id) + Vector2(0, CARD.y / 2.0)
			var done: bool = n in state.research
			var col := UiKit.INK if done else Color(UiKit.INK, 0.38)
			var w := 2.5 if done else 1.5
			var mid := b.x - 8.0
			var pts := PackedVector2Array([a, Vector2(mid, a.y), Vector2(mid, b.y), b])
			_chart.draw_polyline(pts, col, w, true)
			_chart.draw_circle(b, 3.0 if done else 2.2, col, true, -1.0, true)
	if picked != "":
		var r := Rect2(spot(picked), CARD)
		_chart.draw_style_box(UiKit.frame_box(UiKit.ORANGE_FILL, 3.0, Vector2.ZERO, 18.0), r.grow(5.0))


func pick(id: String) -> void:
	picked = id
	if _slip != null:
		_show_slip()
		_chart.queue_redraw()


## What the card opens, in words: its tool, room or rule, and the drone parts
## the terminal sells from then on.
static func gives_text(id: String) -> String:
	var lines: Array[String] = []
	var g: Dictionary = ResearchData.info(id)["gives"]
	var sold: Array[String] = []
	for t: String in ToolData.TOOLS:
		if t == g.get("tool", "") or ToolData.info(t).get("card", "") == id:
			sold.append(ToolData.info(t)["name"])
	if not sold.is_empty():
		lines.append("Terminalde satışa çıkar: %s" % ", ".join(sold))
	if g.has("room"):
		lines.append("Planda açılır: %s" % RoomData.info(g["room"])["name"])
	match String(g.get("flag", "")):
		"big_tray":
			lines.append("Tepsiye altı taş daha sığar.")
		"deep_bin":
			lines.append("Cevher kutusuna on taş sığar.")
		"drone_two":
			lines.append("Terminale bir dron takımı daha gelir.")
		"careful_drone":
			lines.append("Uğuldayan taşları da getirirler.")
		"words_1", "words_2", "words_3":
			lines.append("Çevirmen daha çok kelime tanır.")
		"tea":
			lines.append("Konuklarına çay verebilirsin.")
		"gate":
			lines.append("Eve dönüş kapısı kurulur.")
	for p: String in DroneData.SHELF:
		if DroneData.info(p)["card"] == id:
			lines.append("Dron parçası: %s" % DroneData.info(p)["name"])
	return "\n".join(lines)


func _show_slip() -> void:
	UiKit.clear(_slip)
	var d := ResearchData.info(picked)
	var done: bool = picked in state.research
	var left := UiKit.column(3, [
		UiKit.heading(d["name"], 27),
		UiKit.para(d["text"], 18),
		UiKit.para(gives_text(picked), 17, _branch_colour(picked).darkened(0.32), UiKit.STRONG)])
	var h := UiKit.row(26, [UiKit.grow(left)])
	_slip.add_child(h)
	if done:
		h.add_child(UiKit.badge("Tamamlandı", UiKit.GREEN, 21))
		return
	var cost := UiKit.column(4)
	cost.alignment = BoxContainer.ALIGNMENT_CENTER
	cost.custom_minimum_size.x = 200
	var short: bool = state.money < int(d["cost"])
	cost.add_child(UiKit.row(8, [UiKit.money(int(d["cost"]), 24, UiKit.ORANGE if short else UiKit.INK)]))
	var samples := UiKit.row(10)
	for m: StringName in d["stones"]:
		var need: int = d["stones"][m]
		var have := state.count(m)
		var one := UiKit.row(3, [UiKit.picture("min_" + String(m), 36), UiKit.text("%d/%d" % [mini(have, need), need], 17, UiKit.INK if have >= need else UiKit.ORANGE, UiKit.STRONG)])
		one.tooltip_text = Minerals.info(m)["tr"]
		one.mouse_filter = Control.MOUSE_FILTER_PASS
		samples.add_child(one)
	cost.add_child(samples)
	h.add_child(cost)
	var why := state.research_block(picked)
	var act := UiKit.column(4)
	act.alignment = BoxContainer.ALIGNMENT_CENTER
	act.custom_minimum_size.x = 210
	var b := UiKit.button("Araştır", _do)
	b.name = "Do"
	b.disabled = why != ""
	act.add_child(b)
	if why != "":
		var w := UiKit.para(why, 16, UiKit.INK_SOFT)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		act.add_child(w)
	h.add_child(act)


func _do() -> void:
	if state.do_research(picked):
		UiSounds.play("stamp")
	refresh()
