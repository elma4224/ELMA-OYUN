class_name NotebookScreen
extends UiScreen
## The player's notebook (J): the story so far, the words the translator knows,
## the memories, the stones and the visitors.

var state: GameState
var _page: VBoxContainer
var _memory := ""
var _stone := &""


func setup(p_state: GameState, first := "log") -> void:
	state = p_state
	make_sheet("Defter", Vector2(1080, 600))
	_page = UiKit.column(12)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_page)
	make_tabs([["log", "Günlük"], ["words", "Kelimeler"], ["memories", "Anılar"], ["stones", "Taşlar"], ["people", "Konuklar"]], show_page)
	pick_tab(first)
	show_page(first)


func show_page(id: String) -> void:
	page = id
	UiKit.clear(_page)
	match id:
		"log":
			title.text = "Günlük"
			_log_page()
		"words":
			title.text = "Kelimeler"
			_words_page()
		"memories":
			title.text = "Anılar"
			_memory_page()
		"stones":
			title.text = "Taşlar"
			_stones_page()
		"people":
			title.text = "Konuklar"
			_people_page()


# --- the log --------------------------------------------------------------------------

func _log_page() -> void:
	var h := UiKit.row(34)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var sc := UiKit.scroller(10)
	h.add_child(UiKit.grow(sc[0], 1.55))
	var col: VBoxContainer = sc[1]
	var now := StoryData.current(state)
	var done := StoryData.STEPS.filter(func(s: Dictionary) -> bool: return s["id"] in state.story_done)
	var shown := done.duplicate()
	if not now.is_empty():
		shown.append(now)
	shown.reverse()
	var last := -1
	for s: Dictionary in shown:
		if int(s["chapter"]) != last:
			last = int(s["chapter"])
			var ch := UiKit.row(12, [UiKit.heading("%d. %s" % [last, StoryData.CHAPTERS[last - 1]], 26, UiKit.ORANGE), UiKit.rule(Color(UiKit.ORANGE, 0.6))])
			col.add_child(ch)
		col.add_child(UiKit.column(0, [UiKit.text(s["title"], 20, UiKit.INK, UiKit.STRONG), UiKit.hand(s["text"], 21)]))
	var side_sc := UiKit.scroller(12)
	(side_sc[0] as Control).size_flags_horizontal = Control.SIZE_FILL
	(side_sc[0] as Control).custom_minimum_size.x = 354
	var side: VBoxContainer = side_sc[1]
	var card := UiKit.column(8)
	if now.is_empty():
		card.add_child(UiKit.heading("Hikâye tamamlandı", 26))
		card.add_child(UiKit.para("Eklips'te kaldığın yerden devam edebilirsin."))
	else:
		card.add_child(UiKit.heading("Şimdi", 26))
		card.add_child(UiKit.para(now["goal"], 20, UiKit.INK, UiKit.STRONG))
		var pr := StoryData.progress_text(now, state)
		if pr != "":
			card.add_child(UiKit.text(pr, 24, UiKit.ORANGE, UiKit.STRONG))
	side.add_child(UiKit.boxed(UiKit.card_box(Vector2(20, 16)), card))
	side.add_child(UiKit.heading("Sayılarla", 24))
	side.add_child(UiKit.rule())
	for e: Array in [["Kırılan jeot", state.stats["cracked"]], ["Kusursuz açılan", state.stats["perfect"]], ["Yakalanan kaya", state.stats["caught"]],
			["Satılan taş", state.stats["sold"]], ["Teslim edilen sipariş", state.stats["orders"]]]:
		side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(e[0], 18)), UiKit.text(str(int(e[1])), 19, UiKit.INK, UiKit.STRONG)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Tanıdığın kristal", 18)), UiKit.text("%d / %d" % [state.found.size(), Economy.PRICE.size()], 19, UiKit.INK, UiKit.STRONG)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Kazanılan", 18)), UiKit.money(int(state.stats["earned"]), 19)]))
	side.add_child(UiKit.row(8, [UiKit.grow(UiKit.text("Eklips'te geçen süre", 18)), UiKit.text(UiKit.played_text(state.play_time), 19, UiKit.INK, UiKit.STRONG)]))
	h.add_child(side_sc[0])


# --- words -----------------------------------------------------------------------------

func _words_page() -> void:
	var level := state.word_level()
	var known := ZuvaTongue.known_words(level)
	if known.is_empty() or int(state.stats["visits"]) == 0:
		_page.add_child(UiKit.empty_note("Henüz bir kelime yok", "Kapıya gelen olursa söylediklerini buraya yazarsın."))
		return
	var names := ["", "Sesler tanınıyor", "Cümleler yarım yarım geliyor", "Çoğu anlaşılıyor", "Neredeyse hepsi anlaşılıyor"]
	_page.add_child(UiKit.row(16, [UiKit.grow(UiKit.hand(names[clampi(level, 0, 4)], 23)), UiKit.text("%d / %d kelime" % [known.size(), ZuvaTongue.WORDS.size()], 19, UiKit.INK, UiKit.STRONG)]))
	var sc := UiKit.scroller(0)
	_page.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 2)
	(sc[1] as VBoxContainer).add_child(grid)
	var words := ZuvaTongue.WORDS.keys()
	words.sort()
	for w: String in words:
		var open: bool = w in known
		var line := UiKit.row(12)
		line.custom_minimum_size = Vector2(300, 50)
		var glyph := UiKit.text(w, 29, UiKit.PURPLE if open else Color(UiKit.INK, 0.4), UiKit.ZUVA)
		glyph.custom_minimum_size.x = 112
		line.add_child(glyph)
		line.add_child(UiKit.grow(UiKit.column(-4, [UiKit.text(w, 19, UiKit.INK if open else Color(UiKit.INK, 0.6), UiKit.STRONG), UiKit.text(ZuvaTongue.WORDS[w][0] if open else "?", 17, UiKit.INK_SOFT)])))
		grid.add_child(UiKit.grow(UiKit.column(0, [line, UiKit.seam()])))


# --- memories ---------------------------------------------------------------------------

func _memory_page() -> void:
	var seen := MemoryData.ORDER.filter(func(id: String) -> bool: return state.memories.has(id))
	if seen.is_empty():
		_page.add_child(UiKit.empty_note("Henüz bir anı yok", "Kuşakta uğuldayan bir taş varmış. Duyarsan kırma, dinle."))
		return
	if not _memory in seen:
		_memory = seen[-1]
	var h := UiKit.row(28)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var sc := UiKit.scroller(2)
	(sc[0] as Control).custom_minimum_size.x = 290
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
	h.add_child(UiKit.fill(MemoryScreen.card(_memory, state.memories[_memory], 400.0)))


# --- stones -----------------------------------------------------------------------------

## All twenty, cheap to dear; the ones that never came up are shadows.
func _stones_page() -> void:
	if _stone == &"":
		var known := Economy.PRICE.keys().filter(func(m: StringName) -> bool: return state.found.has(m))
		_stone = known[-1] if not known.is_empty() else &"quartz"
	var h := UiKit.row(24)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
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
	b.custom_minimum_size = Vector2(122, 98)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var known := state.found.has(m)
	var v := UiKit.column(-2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_child(_stone_pic(m, 66))
	var l := UiKit.text(Minerals.info(m)["tr"] if known else "?", 16, UiKit.INK if known else UiKit.INK_SOFT, UiKit.STRONG if known else UiKit.BODY)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(UiKit.snug(l, 118.0))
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
	v.add_child(_stone_pic(m, 132))
	v.add_child(UiKit.heading(info["tr"] if known else "?", 28))
	v.add_child(UiKit.row(10, [UiKit.grow(UiKit.text(Minerals.rarity(m), 17, UiKit.ORANGE, UiKit.STRONG)), UiKit.money(int(Economy.PRICE[m]), 19)] if known
		else [UiKit.text(Minerals.rarity(m), 17, UiKit.ORANGE, UiKit.STRONG)]))
	v.add_child(UiKit.para(_found_in(m), 16.5, UiKit.INK_SOFT))
	v.add_child(UiKit.seam())
	if known:
		for e: Array in Minerals.marks(m):
			v.add_child(UiKit.row(8, [UiKit.grow(UiKit.text(e[0], 16.5)), UiKit.gauge(int(e[1]) / 5.0, 112, 0.0, UiKit.ORANGE_FILL)]))
		v.add_child(UiKit.hand(info["note"], 20))
		v.add_child(UiKit.seam())
		v.add_child(UiKit.text("%s, toplam %d çıkardın" % ["Elinde yok" if state.count(m) == 0 else "Elinde %d var" % state.count(m), int(state.found[m])], 16.5))
	else:
		v.add_child(UiKit.hand("Buna daha rastlamadım.", 20))
	var card := UiKit.boxed(UiKit.card_box(Vector2(18, 12)), sc[0])
	card.name = "StoneCard"
	card.custom_minimum_size.x = 330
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
	if int(state.stats["visits"]) == 0:
		_page.add_child(UiKit.empty_note("Kimse gelmedi", "Kapıyı çalan olursa burada görürsün."))
		return
	var h := UiKit.row(18)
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
	var v := UiKit.column(8)
	var face := UiKit.pic("who_" + id if met else "who_%s_shadow" % id)
	if face != null:
		var im := UiKit.photo(face, roundi(150.0 / UiKit.text_scale), 24.0, 0.075)
		im.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(im)
	if not met:
		v.add_child(UiKit.heading("?", 30, UiKit.INK_SOFT))
		v.add_child(UiKit.hand("Onunla henüz karşılaşmadın."))
		return UiKit.grow(UiKit.boxed(UiKit.card_box(Vector2(20, 14)), v))
	v.add_child(UiKit.row(12, [UiKit.heading(d["name"], 30, UiKit.SPEAKER[id]), UiKit.text(String(d["name"]).to_lower(), 23, UiKit.INK_SOFT, UiKit.ZUVA)]))
	v.add_child(UiKit.text("%s halkından, %s" % [d["folk"], d["trade"]], 17, UiKit.INK_SOFT))
	v.add_child(UiKit.rule())
	var lv := state.trust_level(id)
	v.add_child(UiKit.text(GameState.TRUST_NAMES[lv], 21, UiKit.INK, UiKit.STRONG))
	v.add_child(NotebookScreen.trust_line(lv, UiKit.SPEAKER[id]))
	v.add_child(UiKit.hand(["Uzak duruyor, etrafı izliyor.", "Alışverişe geliyor. Fazla konuşmuyor.", "Merak etmeye başladı. Bazen soru soruyor.",
		"Sana güveniyor, evinden söz ediyor.", "Gelince sofraya oturuyor. Artık arkadaşsınız."][lv], 21))
	v.add_child(UiKit.gap())
	v.add_child(UiKit.text("Getirdiği hediyeler", 16.5, UiKit.INK_SOFT))
	v.add_child(_presents_of(id))
	return UiKit.grow(UiKit.boxed(UiKit.card_box(Vector2(20, 14)), v))


## The presents this visitor has brought, and round places for those to come.
func _presents_of(who: String) -> Control:
	var row := UiKit.row(10)
	row.name = "Presents"
	for g: String in GiftData.ids():
		if GiftData.info(g)["who"] != who:
			continue
		var here := g in state.gifts
		var box := UiKit.boxed(UiKit.card_box(Vector2(5, 5), UiKit.TINT if here else UiKit.FACE), UiKit.picture("gift_" + g, 60) if here else UiKit.gap(60.0))
		box.custom_minimum_size = Vector2(72, 72)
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
