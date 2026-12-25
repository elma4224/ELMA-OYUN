class_name TabletScreen
extends UiScreen
## What the tablet in the player's hands shows: along the top the ship's clock,
## its air, its charge and the money, at the left the pages, each with a key of
## its own. A page's key opens the tablet there, turns to the page while another
## one shows and puts the tablet away when it shows already.
## The tablet itself is TabletHold; without one (tests, over the pause page)
## the pages stand alone.

signal turned(id: String)
signal lesson_wanted                       ## the tutorial from the start, please

const PAGE := Vector2(1092, 604)         # the glass; its shape is SCREEN in tools/blender/build_tablet.py
const RADIUS := 14.0
const COME_ON := 0.10                    # how fast the glass lights up
## id, name, its key (KeyMap), its sign.
const PAGES := [
	["log", "Günlük", "notebook", "book"],
	["orders", "Siparişler", "page_orders", "order"],
	["tools", "Aletler", "page_tools", "tool"],
	["people", "Uzaylılar", "page_people", "face"],
	["words", "Kelimeler", "page_words", "speech"],
	["memories", "Anılar", "page_memories", "photo"],
	["stones", "Taşlar", "page_stones", "rock"],
	["keys", "Tuşlar", "page_keys", "keys"],
]
const NIGHT := Color("1b2536")           # the bar along the top
const LIGHT := Color("fbf5ea")           # letters on the dark parts
const DIM := Color("b9c3d3")
const LOW := Color("f0a06a")
const TOOL_GROUPS := [["Taşı yararken", ["head", "blade", "touch"]], ["Kristali çıkarırken", ["fine"]], ["Makineler", ["machine"]]]

var state: GameState
var hold: TabletHold
var _page: VBoxContainer
var _view: ScrollContainer
var _memory := ""
var _stone := &""
var _time: Label
var _dark := false                       # the tablet is still on its way up


func setup(p_state: GameState, first := "log", p_hold: TabletHold = null) -> void:
	state = p_state
	hold = p_hold
	if hold == null:
		var v := ColorRect.new()
		v.name = "Veil"
		v.color = UiKit.VEIL
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
	_make_glass()
	show_page(first)


## The action that opens `page` ("" for none).
static func page_of(event: InputEvent) -> String:
	for p: Array in PAGES:
		if event.is_action_pressed(p[2]):
			return p[0]
	return ""


func show_page(id: String) -> void:
	page = id
	pick_tab(id)
	UiKit.clear(_page)
	_view.scroll_vertical = 0
	match id:
		"log":
			_log_page()
		"orders":
			_orders_page()
		"tools":
			_tools_page()
		"people":
			_people_page()
		"words":
			_words_page()
		"memories":
			_memory_page()
		"stones":
			_stones_page()
		"keys":
			_keys_page()
	turned.emit(id)


# --- the glass ------------------------------------------------------------------------

func _make_glass() -> void:
	_holder = CenterContainer.new()
	_holder.name = "Holder"
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	sheet = UiKit.boxed(SoftBox.flat(UiKit.FACE, RADIUS))
	sheet.name = "Sheet"
	sheet.custom_minimum_size = PAGE
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	_holder.add_child(sheet)
	var low := UiKit.row(0, [_rail()])
	low.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet.add_child(UiKit.column(0, [_top_bar(), low]))
	var room := MarginContainer.new()
	for side: Array in [["left", 22], ["top", 13], ["right", 18], ["bottom", 14]]:
		room.add_theme_constant_override("margin_" + side[0], side[1])
	low.add_child(UiKit.fill(room))
	_view = ScrollContainer.new()
	_view.name = "View"
	_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_view.follow_focus = true
	_view.clip_contents = false
	room.add_child(UiKit.fill(_view))
	body = UiKit.fill(UiKit.column(10))
	body.name = "Body"
	_view.add_child(body)
	_page = body
	body.minimum_size_changed.connect(func() -> void: _view.clip_contents = body.get_combined_minimum_size().y > _view.size.y + 0.5)


func _top_bar() -> Control:
	var box := SoftBox.flat(NIGHT, RADIUS, Vector2(20, 6))
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	_time = UiKit.text(UiKit.clock_text(state.play_time), 24, LIGHT, UiKit.STRONG)
	_time.name = "Clock"
	var bar := UiKit.row(8, [UiKit.mark("clock", 21, LIGHT), _time, UiKit.text(UiKit.day_text(state.play_time), 17, DIM), UiKit.gap()])
	for e: Array in [["air", "Hava", state.air], ["bolt", "Enerji", state.energy]]:
		var c := LOW if float(e[2]) < GameState.LOW else LIGHT
		bar.add_child(UiKit.row(6, [UiKit.mark(e[0], 19, c), UiKit.text(e[1], 17, DIM), UiKit.text("%%%d" % ceili(float(e[2]) * 100.0), 18, c, UiKit.STRONG)]))
		bar.add_child(UiKit.gap(12.0))
	bar.add_child(UiKit.row(5, [UiKit.mark("shard", 20, Color("cdb2f0")), UiKit.text(str(state.money), 19, LIGHT, UiKit.STRONG)]))
	bar.add_child(UiKit.gap())
	var b := UiKit.button("Kapat", close, "quiet")
	b.name = "Close"
	for c: String in ["font_color", "font_focus_color"]:
		b.add_theme_color_override(c, LIGHT)
	for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, LOW)
	bar.add_child(UiKit.row(6, [b, UiKit.key(KeyMap.name_of("tablet"), 14, LIGHT)]))
	return UiKit.boxed(box, bar)


## The pages, one under the other: sign, name, key.
func _rail() -> Control:
	var box := SoftBox.flat(UiKit.INK, RADIUS, Vector2(8, 10))
	box.corner_radius_top_left = 0
	box.corner_radius_top_right = 0
	box.corner_radius_bottom_right = 0
	var col := UiKit.column(3)
	var group := ButtonGroup.new()
	for p: Array in PAGES:
		var b := UiKit.button(p[1], Callable())
		b.name = "Tab_" + String(p[0])
		b.theme_type_variation = "TabButton"
		b.toggle_mode = true
		b.button_group = group
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.icon = UiKit.art("sign_" + String(p[3]))
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", UiKit.px(21))
		b.add_theme_constant_override("h_separation", 10)
		b.custom_minimum_size = Vector2(174, 46) * Vector2(UiKit.text_scale, lerpf(1.0, UiKit.text_scale, 0.6))
		var pad := Vector2(11, 4)
		b.add_theme_stylebox_override("normal", UiKit.empty_box(pad))
		b.add_theme_stylebox_override("hover", SoftBox.flat(Color(LIGHT, 0.10), 12.0, pad))
		for s: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(s, SoftBox.flat(UiKit.ORANGE_FULL, 12.0, pad))
		b.add_theme_stylebox_override("focus", UiKit.frame_box(LIGHT, 1.5, pad, 12.0))
		for c: String in ["font_color", "font_focus_color", "icon_normal_color", "icon_focus_color"]:
			b.add_theme_color_override(c, DIM)
		for c: String in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(c, LIGHT)
		var cap := UiKit.key(KeyMap.name_of(p[2]), 13, LIGHT)
		cap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		cap.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		cap.grow_vertical = Control.GROW_DIRECTION_BOTH
		cap.offset_right = -9.0
		cap.offset_left = -9.0
		b.add_child(cap)
		b.pressed.connect(func() -> void:
			if page != p[0]:
				UiSounds.play("page")
				show_page(p[0]))
		col.add_child(b)
		_tabs[p[0]] = b
	var rail := UiKit.boxed(box, col)
	rail.name = "Rail"
	return rail


## Name of the page and, at the right, what belongs beside it.
func _head(words: String, side: Control = null) -> void:
	var r := UiKit.row(14, [UiKit.grow(UiKit.heading(words, 30))])
	if side != null:
		side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(side)
	_page.add_child(r)
	_page.add_child(UiKit.rule())


func open_anim() -> void:
	if hold == null:
		super()
		return
	UiSounds.play("open")
	hold.lift()
	_dark = true
	_holder.visible = false


func _process(_delta: float) -> void:
	_time.text = UiKit.clock_text(state.play_time)
	if not _dark or not hold.is_up():
		return
	_dark = false
	_holder.visible = true
	_holder.modulate.a = 0.0
	_opening = create_tween()
	_opening.tween_property(_holder, "modulate:a", 1.0, COME_ON)


func _exit_tree() -> void:
	if hold != null and is_instance_valid(hold):
		hold.put_away()


## Its keys go before the buttons: Tab would only move from one to the next.
func _input(event: InputEvent) -> void:
	if _closing or not is_visible_in_tree() or not event is InputEventKey:
		return
	if event.is_action_pressed("tablet"):
		get_viewport().set_input_as_handled()
		close()
		return
	var id := page_of(event)
	if id == "":
		return
	get_viewport().set_input_as_handled()
	if id == page:
		close()
	else:
		UiSounds.play("page")
		show_page(id)


# --- the log --------------------------------------------------------------------------

func _log_page() -> void:
	var now := StoryData.current(state)
	_head("Günlük", null if now.is_empty() else UiKit.text("%d. bölüm: %s" % [int(now["chapter"]), StoryData.CHAPTERS[int(now["chapter"]) - 1]], 18, UiKit.ORANGE, UiKit.STRONG))
	var h := UiKit.row(28)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var sc := UiKit.scroller(10)
	h.add_child(UiKit.grow(sc[0], 1.55))
	var col: VBoxContainer = sc[1]
	var done := StoryData.STEPS.filter(func(s: Dictionary) -> bool: return s["id"] in state.story_done)
	var shown := done.duplicate()
	if not now.is_empty() and not StoryData.on_the_way(now, state):
		shown.append(now)
	shown.reverse()
	var last := -1
	for s: Dictionary in shown:
		if int(s["chapter"]) != last:
			last = int(s["chapter"])
			var ch := UiKit.row(12, [UiKit.heading("%d. %s" % [last, StoryData.CHAPTERS[last - 1]], 26, UiKit.ORANGE), UiKit.rule(Color(UiKit.ORANGE, 0.6))])
			col.add_child(ch)
		col.add_child(UiKit.column(0, [UiKit.text(s["title"], 20, UiKit.INK, UiKit.STRONG), UiKit.hand(s["text"], 21)]))
	var side_sc := UiKit.scroller(11)
	(side_sc[0] as Control).size_flags_horizontal = Control.SIZE_FILL
	(side_sc[0] as Control).custom_minimum_size.x = 314
	var side: VBoxContainer = side_sc[1]
	var card := UiKit.column(8)
	if now.is_empty():
		card.add_child(UiKit.heading("Hikâye tamamlandı", 26))
		card.add_child(UiKit.para("Eklips'te kaldığın yerden devam edebilirsin."))
	else:
		card.add_child(UiKit.heading("Şimdi", 26))
		card.add_child(UiKit.para(StoryData.goal(now, state), 20, UiKit.INK, UiKit.STRONG))
		var pr := StoryData.progress_text(now, state)
		if pr != "":
			card.add_child(UiKit.text(pr, 24, UiKit.ORANGE, UiKit.STRONG))
	side.add_child(UiKit.boxed(UiKit.card_box(Vector2(18, 14)), card))
	side.add_child(UiKit.heading("Sayılarla", 24))
	side.add_child(UiKit.rule())
	for e: Array in [["Kırılan jeot", state.stats["cracked"]], ["Kusursuz açılan", state.stats["perfect"]], ["Yakalanan kaya", state.stats["caught"]],
			["Satılan taş", state.stats["sold"]], ["Teslim edilen sipariş", state.stats["orders"]]]:
		side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(e[0], 18)), UiKit.text(str(int(e[1])), 19, UiKit.INK, UiKit.STRONG)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Tanıdığın kristal", 18)), UiKit.text("%d / %d" % [state.found.size(), Economy.PRICE.size()], 19, UiKit.INK, UiKit.STRONG)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Kazanılan", 18)), UiKit.money(int(state.stats["earned"]), 19)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Eklips'te geçen süre", 18)), UiKit.text(UiKit.played_text(state.play_time), 19, UiKit.INK, UiKit.STRONG)]))
	h.add_child(side_sc[0])


# --- orders and the clock ---------------------------------------------------------------

## What is asked for and until what hour. Handing over is done at the terminal.
func _orders_page() -> void:
	_head("Siparişler", UiKit.text("Teslim yeri duvardaki terminal", 17, UiKit.INK_SOFT))
	var h := UiKit.row(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var left := UiKit.column(10)
	left.custom_minimum_size.x = 226
	var face := UiKit.column(-4, [UiKit.text(UiKit.clock_text(state.play_time), 52, UiKit.INK, UiKit.HEAD_BOLD), UiKit.text(UiKit.day_text(state.play_time), 19, UiKit.INK_SOFT)])
	for l: Label in face.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(UiKit.boxed(UiKit.card_box(Vector2(16, 8)), face))
	var there := not state.waiting().is_empty()
	left.add_child(UiKit.row(9, [UiKit.mark("door", 24, UiKit.ORANGE if there else UiKit.INK_SOFT), UiKit.para("Hava kilidinde biri bekliyor." if there else "Kapıda kimse yok.", 18, UiKit.INK if there else UiKit.INK_SOFT)]))
	left.add_child(UiKit.row(9, [UiKit.mark("rock", 24, UiKit.INK_SOFT), UiKit.para("Kutuda %d kaya var." % state.bin.size() if not state.bin.is_empty() else "Kutuda kaya kalmadı.", 18, UiKit.INK_SOFT)]))
	h.add_child(left)
	var sc := UiKit.scroller(12)
	h.add_child(UiKit.grow(sc[0]))
	var col: VBoxContainer = sc[1]
	if state.orders.is_empty() and state.guest_list.is_empty():
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		(col.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(UiKit.empty_note("Şu an sipariş yok", "Yeni sipariş gelince burada ve terminalde görünür."))
		return
	for o in state.orders:
		col.add_child(_order_card(o))
	if not state.guest_list.is_empty():
		col.add_child(_list_card(state.guest_list))


func _order_card(o: Dictionary) -> Control:
	var v := UiKit.column(7)
	v.add_child(UiKit.row(10, [UiKit.photo(UiKit.pic("who_" + String(o["who"])), 46, 12.0, 0.075), UiKit.grow(UiKit.heading(VisitData.who(o["who"])["name"], 24, UiKit.SPEAKER[o["who"]])), UiKit.money(int(o["pay"]), 22)]))
	for w in o["wants"]:
		var have := state.stones.filter(func(s: Dictionary) -> bool: return OrderBook.fits(s, w)).size()
		var ok := have >= int(w["count"])
		var wish := OrderBook.wishes(w)
		v.add_child(UiKit.row(8, [UiKit.picture("min_" + String(w["mineral"]), 34), UiKit.text("%d %s" % [w["count"], Minerals.info(StringName(w["mineral"]))["tr"]], 19, UiKit.INK, UiKit.STRONG),
			UiKit.grow(UiKit.para(wish, 16, UiKit.INK_SOFT)), UiKit.text("%d var" % have, 17, UiKit.GREEN if ok else UiKit.ORANGE)] + ([UiKit.mark("check", 17, UiKit.GREEN)] if ok else [])))
	var left: float = float(o["bonus_until"]) - state.play_time
	if left > 0.0:
		v.add_child(UiKit.row(7, [UiKit.mark("clock", 17, UiKit.INK_SOFT), UiKit.grow(UiKit.text(UiKit.until_text(o["bonus_until"], state.play_time), 17, UiKit.INK_SOFT)), UiKit.text("Ek", 17, UiKit.PURPLE), UiKit.money(int(o["bonus"]), 18, UiKit.PURPLE)]))
	else:
		v.add_child(UiKit.text("Ek ödeme kaçtı ama sipariş duruyor.", 16, UiKit.INK_SOFT))
	return UiKit.boxed(UiKit.card_box(Vector2(16, 11)), v)


## The long list the visitors leave behind: how much of it lies in the crate.
func _list_card(l: Dictionary) -> Control:
	var v := UiKit.column(7)
	v.add_child(UiKit.row(10, [UiKit.photo(UiKit.pic("who_" + String(l["who"])), 46, 12.0, 0.075), UiKit.grow(UiKit.heading("%s, uzun liste" % VisitData.who(l["who"])["name"], 24, UiKit.SPEAKER[l["who"]])), UiKit.money(int(l["pay"]), 22)]))
	for line: Dictionary in l["lines"]:
		var full := GuestList.full(line)
		v.add_child(UiKit.row(8, [UiKit.picture("min_" + String(line["mineral"]), 34), UiKit.grow(UiKit.text(Minerals.info(StringName(line["mineral"]))["tr"], 19, UiKit.INK, UiKit.STRONG)),
			UiKit.text("%d / %d" % [line["have"], line["count"]], 18, UiKit.GREEN if full else UiKit.ORANGE, UiKit.STRONG)]))
	v.add_child(UiKit.row(7, [UiKit.mark("clock", 17, UiKit.INK_SOFT), UiKit.text(UiKit.until_text(l["until"], state.play_time), 17, UiKit.INK_SOFT)]))
	return UiKit.boxed(UiKit.card_box(Vector2(16, 11)), v)


# --- tools ------------------------------------------------------------------------------

## Every tool: what it is for, what the hand does with it, its number.
func _tools_page() -> void:
	var mine := ToolData.TOOLS.keys().filter(func(id: String) -> bool: return state.has_tool(id)).size()
	_head("Aletler", UiKit.text("%d alet sende" % mine, 18, UiKit.INK, UiKit.STRONG))
	var sc := UiKit.scroller(9)
	_page.add_child(sc[0])
	for g: Array in TOOL_GROUPS:
		var ids := ToolData.TOOLS.keys().filter(func(id: String) -> bool: return ToolData.info(id)["use"] in g[1] and not _secret(id))
		if ids.is_empty():
			continue
		(sc[1] as VBoxContainer).add_child(UiKit.heading(g[0], 25, UiKit.ORANGE))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
		(sc[1] as VBoxContainer).add_child(grid)
		for id: String in ids:
			grid.add_child(_tool_card(id))


## What only the story or a later card shows is not given away here.
func _secret(id: String) -> bool:
	return not state.has_tool(id) and (int(ToolData.info(id)["price"]) == 0 or id == "laser" and not state.sells_tool(id))


func _tool_card(id: String) -> Control:
	var d := ToolData.info(id)
	var own := state.has_tool(id)
	var number := ToolData.number(id)
	var words := UiKit.column(3)
	var top := UiKit.row(8, [UiKit.grow(UiKit.para(d["name"], 19, UiKit.INK if own else UiKit.INK_SOFT, UiKit.STRONG))])
	if own and number != "":
		var cap := UiKit.key(number, 15)
		cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		top.add_child(cap)
	words.add_child(top)
	words.add_child(UiKit.para(d["job"], 16, UiKit.INK_SOFT))
	if own:
		for h: Array in d["how"]:
			words.add_child(UiKit.para(h[1], 16) if h[0] == "" else UiKit.row(7, [KeyHelp.caps(h[0], 13.0), UiKit.grow(UiKit.para(h[1], 16))]))
	else:
		words.add_child(UiKit.row(6, [UiKit.text("Terminalde", 16), UiKit.money(int(d["price"]), 17)]) if state.sells_tool(id) else
			UiKit.row(6, [UiKit.mark("lock", 15, UiKit.INK_SOFT), UiKit.text("Araştırma: %s" % ResearchData.name_for_tool(id), 16, UiKit.INK_SOFT)]))
	var pic := UiKit.image(UiKit.pic("tool_" + id), 68, Color.WHITE if own else Color(1, 1, 1, 0.45))
	pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var frame := UiKit.gap()
	frame.custom_minimum_size = Vector2(68, 68)
	frame.size_flags_horizontal = Control.SIZE_FILL
	pic.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.add_child(pic)
	var card := UiKit.boxed(UiKit.card_box(Vector2(13, 10), UiKit.CARD if own else UiKit.FACE), UiKit.row(12, [frame, UiKit.grow(words)]))
	card.name = "Tool_" + id
	return UiKit.grow(card)


# --- words -----------------------------------------------------------------------------

func _words_page() -> void:
	var level := state.word_level()
	var known := ZuvaTongue.known_words(level)
	if known.is_empty() or int(state.stats["visits"]) == 0:
		_head("Kelimeler")
		_page.add_child(UiKit.empty_note("Henüz bir kelime yok", "Kapıya gelen olursa söylediklerini buraya yazarsın."))
		return
	var names := ["", "Sesler tanınıyor", "Cümleler yarım yarım geliyor", "Çoğu anlaşılıyor", "Neredeyse hepsi anlaşılıyor"]
	_head("Kelimeler", UiKit.row(20, [UiKit.text(names[clampi(level, 0, 4)], 18, UiKit.INK_SOFT), UiKit.text("%d / %d kelime" % [known.size(), ZuvaTongue.WORDS.size()], 19, UiKit.INK, UiKit.STRONG)]))
	var sc := UiKit.scroller(0)
	_page.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 3 if UiKit.text_scale < 1.1 else 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 2)
	(sc[1] as VBoxContainer).add_child(grid)
	var words := ZuvaTongue.WORDS.keys()
	words.sort()
	for w: String in words:
		var open: bool = w in known
		var line := UiKit.row(10)
		line.custom_minimum_size = Vector2(240, 50)
		var glyph := UiKit.text(w, 29, UiKit.PURPLE if open else Color(UiKit.INK, 0.4), UiKit.ZUVA)
		glyph.custom_minimum_size.x = 104
		line.add_child(glyph)
		line.add_child(UiKit.grow(UiKit.column(-4, [UiKit.text(w, 19, UiKit.INK if open else Color(UiKit.INK, 0.6), UiKit.STRONG), UiKit.text(ZuvaTongue.WORDS[w][0] if open else "?", 17, UiKit.INK_SOFT)])))
		grid.add_child(UiKit.grow(UiKit.column(0, [line, UiKit.seam()])))


# --- memories ---------------------------------------------------------------------------

func _memory_page() -> void:
	var seen := MemoryData.ORDER.filter(func(id: String) -> bool: return state.memories.has(id))
	_head("Anılar", UiKit.text("%d / %d taş" % [seen.size(), MemoryData.ORDER.size()], 18, UiKit.INK, UiKit.STRONG) if not seen.is_empty() else null)
	if seen.is_empty():
		_page.add_child(UiKit.empty_note("Henüz bir anı yok", "Kuşakta uğuldayan bir taş varmış. Duyarsan kırma, dinle."))
		return
	if not _memory in seen:
		_memory = seen[-1]
	var h := UiKit.row(24)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var sc := UiKit.scroller(2)
	(sc[0] as Control).custom_minimum_size.x = 236
	(sc[0] as Control).size_flags_horizontal = Control.SIZE_FILL
	h.add_child(sc[0])
	for id: String in seen:
		var st: String = state.memories[id]
		var b := UiKit.button(MemoryData.info(id)["title"] if st != "found" else "Açılmamış taş", func() -> void:
			_memory = id
			UiSounds.play("page")
			show_page("memories"))
		b.theme_type_variation = "RowButton"
		b.toggle_mode = true
		b.set_pressed_no_signal(id == _memory)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if st == "given":
			b.icon = UiKit.art("sign_check")
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_theme_constant_override("icon_max_width", 20)
			UiHint.give(b, "Sahibine geri verildi")
		(sc[1] as VBoxContainer).add_child(b)
	h.add_child(UiKit.fill(MemoryScreen.card(_memory, state.memories[_memory], 330.0)))


# --- stones -----------------------------------------------------------------------------

## All twenty, cheap to dear; the ones that never came up are shadows.
func _stones_page() -> void:
	_head("Taşlar", UiKit.text("%d / %d çeşit" % [state.found.size(), Economy.PRICE.size()], 18, UiKit.INK, UiKit.STRONG))
	if _stone == &"":
		var known := Economy.PRICE.keys().filter(func(m: StringName) -> bool: return state.found.has(m))
		_stone = known[-1] if not known.is_empty() else &"quartz"
	var h := UiKit.row(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	h.add_child(UiKit.grow(grid, 2.0))
	for m: StringName in Economy.PRICE:
		grid.add_child(_stone_button(m))
	h.add_child(_stone_card(_stone))


func _stone_button(m: StringName) -> Button:
	var b := UiKit.button("", func() -> void:
		_stone = m
		UiSounds.play("page")
		show_page("stones"))
	b.name = String(m)
	b.theme_type_variation = "RowButton"
	b.toggle_mode = true
	b.set_pressed_no_signal(m == _stone)
	b.custom_minimum_size = Vector2(98, 92)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var known := state.found.has(m)
	var v := UiKit.column(-2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_child(_stone_pic(m, 62))
	var l := UiKit.text(Minerals.info(m)["tr"] if known else "?", 16, UiKit.INK if known else UiKit.INK_SOFT, UiKit.STRONG if known else UiKit.BODY)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(UiKit.snug(l, 96.0))
	b.add_child(v)
	return b


func _stone_pic(m: StringName, side: float) -> TextureRect:
	var pic := UiKit.picture("min_" + String(m), side)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not state.found.has(m):
		pic.self_modulate = Color(0.10, 0.13, 0.20, 0.30)
	return pic


func _stone_card(m: StringName) -> Control:
	var info := Minerals.info(m)
	var known := state.found.has(m)
	var sc := UiKit.scroller(5)
	var v: VBoxContainer = sc[1]
	v.add_child(_stone_pic(m, 118))
	v.add_child(UiKit.heading(info["tr"] if known else "?", 28))
	v.add_child(UiKit.row(10, [UiKit.grow(UiKit.text(Minerals.rarity(m), 17, UiKit.ORANGE, UiKit.STRONG)), UiKit.money(int(Economy.PRICE[m]), 19)] if known
		else [UiKit.text(Minerals.rarity(m), 17, UiKit.ORANGE, UiKit.STRONG)]))
	v.add_child(UiKit.para(_found_in(m), 16.5, UiKit.INK_SOFT))
	v.add_child(UiKit.seam())
	if known:
		for e: Array in Minerals.marks(m):
			v.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(e[0], 16.5)), UiKit.gauge(int(e[1]) / 5.0, 100, 0.0, UiKit.ORANGE_FILL)]))
		v.add_child(UiKit.hand(info["note"], 20))
		v.add_child(UiKit.seam())
		v.add_child(UiKit.para("%s, toplam %d çıkardın" % ["Elinde yok" if state.count(m) == 0 else "Elinde %d var" % state.count(m), int(state.found[m])], 16.5))
	else:
		v.add_child(UiKit.hand("Buna daha rastlamadım.", 20))
	var card := UiKit.boxed(UiKit.card_box(Vector2(16, 11)), sc[0])
	card.name = "StoneCard"
	card.custom_minimum_size.x = 296
	return card


## "Kumtaşı, arduvaz içinde" kind of line: the shells this mineral hides in.
func _found_in(m: StringName) -> String:
	var out: Array[String] = []
	for sh: String in GeodeBench.SHELLS:
		if (GeodeBench.SHELLS[sh]["pool"] as Dictionary).has(m):
			out.append(String(GeodeBench.SHELL_NAMES[sh]) if out.is_empty() else String(GeodeBench.SHELL_NAMES[sh]).to_lower())
	return ", ".join(out) + (" içinde" if not out.is_empty() else "")


# --- visitors ----------------------------------------------------------------------------

func _people_page() -> void:
	_head("Uzaylılar", UiKit.text("%d ziyaret" % int(state.stats["visits"]), 18, UiKit.INK, UiKit.STRONG) if int(state.stats["visits"]) > 0 else null)
	if int(state.stats["visits"]) == 0:
		_page.add_child(UiKit.empty_note("Kimse gelmedi", "Kapıyı çalan olursa burada görürsün."))
		return
	var h := UiKit.row(14)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	for id: String in GameState.VISITORS:
		h.add_child(_person_card(id))


func _met(id: String) -> bool:
	for v in state.visits:
		if VisitData.SCENES.has(v) and id in (VisitData.SCENES[v]["who"] as Array):
			return true
	return int(state.trust[id]) != 0


func _person_card(id: String) -> Control:
	var d := VisitData.who(id)
	var met := _met(id)
	var v := UiKit.column(7)
	var face := UiKit.pic("who_" + id if met else "who_%s_shadow" % id)
	if face != null:
		var im := UiKit.photo(face, roundi(122.0 / UiKit.text_scale), 22.0, 0.075)
		im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(im)
	if not met:
		v.add_child(UiKit.heading("?", 30, UiKit.INK_SOFT))
		v.add_child(UiKit.hand("Onunla henüz karşılaşmadın."))
		return UiKit.grow(UiKit.boxed(UiKit.card_box(Vector2(17, 12)), v))
	v.add_child(UiKit.row(12, [UiKit.heading(d["name"], 30, UiKit.SPEAKER[id]), UiKit.text(String(d["name"]).to_lower(), 23, UiKit.INK_SOFT, UiKit.ZUVA)]))
	v.add_child(UiKit.para("%s halkından, %s" % [d["folk"], d["trade"]], 17, UiKit.INK_SOFT))
	v.add_child(UiKit.rule())
	var lv := state.trust_level(id)
	v.add_child(UiKit.text(GameState.TRUST_NAMES[lv], 21, UiKit.INK, UiKit.STRONG))
	v.add_child(TabletScreen.trust_line(lv, UiKit.SPEAKER[id]))
	v.add_child(UiKit.hand(["Uzak duruyor, etrafı izliyor.", "Alışverişe geliyor. Fazla konuşmuyor.", "Merak etmeye başladı. Bazen soru soruyor.",
		"Sana güveniyor, evinden söz ediyor.", "Gelince sofraya oturuyor. Artık arkadaşsınız."][lv], 20))
	v.add_child(UiKit.gap())
	v.add_child(UiKit.text("Getirdiği hediyeler", 16.5, UiKit.INK_SOFT))
	v.add_child(_presents_of(id))
	return UiKit.grow(UiKit.boxed(UiKit.card_box(Vector2(17, 12)), v))


## The presents this visitor has brought, and round places for those to come.
func _presents_of(who: String) -> Control:
	var row := UiKit.row(8)
	row.name = "Presents"
	for g: String in GiftData.ids():
		if GiftData.info(g)["who"] != who:
			continue
		var here := g in state.gifts
		var box := UiKit.boxed(UiKit.card_box(Vector2(5, 5), UiKit.TINT if here else UiKit.FACE), UiKit.picture("gift_" + g, 54) if here else UiKit.gap(54.0))
		box.custom_minimum_size = Vector2(66, 66)
		if here:
			box.mouse_filter = Control.MOUSE_FILTER_PASS
			UiHint.give(box, "%s\n%s" % [GiftData.info(g)["name"], GiftData.info(g)["text"]])
		row.add_child(box)
	return row


## Five marks for how close somebody is.
static func trust_line(level: int, colour: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 22)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := c.size.x - 16.0
		c.draw_line(Vector2(8, 11), Vector2(8 + w, 11), Color(UiKit.INK, 0.4), 1.5)
		if level > 0:
			c.draw_line(Vector2(8, 11), Vector2(8 + w * level / 4.0, 11), colour, 4.0)
		for i in 5:
			var p := Vector2(8 + w * i / 4.0, 11)
			c.draw_circle(p, 8.0, UiKit.CARD, true, -1.0, true)
			if i <= level:
				c.draw_circle(p, 7.0, colour, true, -1.0, true)
			else:
				c.draw_circle(p, 6.5, Color(UiKit.INK, 0.45), false, 1.5, true))
	return c


# --- keys --------------------------------------------------------------------------------

## Every key and what it does, in two columns.
func _keys_page() -> void:
	var again := UiKit.button("Öğreticiyi baştan aç", func() -> void: lesson_wanted.emit(), "quiet")
	again.name = "Lesson"
	_head("Tuşlar", again)
	var sc := UiKit.scroller(0)
	_page.add_child(sc[0])
	var both := UiKit.row(16)
	(sc[1] as VBoxContainer).add_child(both)
	for ids: Array in [["walk", "split", "all"], ["drone", "clean"]]:
		var col := UiKit.column(12)
		both.add_child(UiKit.grow(col))
		for id: String in ids:
			var g := KeyHelp.group(id)
			var v := UiKit.column(5, [UiKit.heading(g["title"], 23, UiKit.ORANGE)])
			for r: Array in g["rows"]:
				var keys := KeyHelp.caps(r[0], 13.0)
				keys.custom_minimum_size.x = 124.0 * UiKit.text_scale
				v.add_child(UiKit.row(10, [keys, UiKit.grow(UiKit.para(r[1], 17))]))
			col.add_child(UiKit.boxed(UiKit.card_box(Vector2(16, 10)), v))
	(sc[1] as VBoxContainer).add_child(UiKit.para("Tuşların yerini Ayarlar'dan değiştirebilirsin. Ekranın sol altındaki tuş yazıları da oradan kapanır.", 17, UiKit.INK_SOFT))
