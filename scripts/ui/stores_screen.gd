class_name StoresScreen
extends UiScreen
## All the stones the player owns, by where they lie. Here they are polished,
## weighed, and carried from the tray to the storage room.

const PLACE_NAME := {"tray": "Tepside", "shelf": "Rafta", "stack": "İstifte"}

var state: GameState
var _page: VBoxContainer


func setup(p_state: GameState, first := "tray") -> void:
	state = p_state
	make_sheet("Taşların", Vector2(1020, 590))
	_page = UiKit.column(10)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_page)
	make_tabs([["tray", "Tepsi"], ["shelf", "Raf"], ["stack", "İstif"]], show_page)
	pick_tab(first)
	show_page(first)


func _size_of(place: String) -> int:
	return {"tray": state.tray_size(), "shelf": GameState.SHELF_SIZE, "stack": GameState.STACK_SIZE}[place]


func show_page(id: String) -> void:
	page = id
	UiKit.clear(_page)
	if id != "tray" and not state.has_room("depo"):
		_page.add_child(UiKit.empty_note("Depo kurulu değil", "İstasyon planından depoyu kurunca taşların rafa da dizilir, kasaya da istiflenir."))
		return
	var here := state.in_place(id)
	var head := UiKit.row(12, [UiKit.text("%d / %d" % [here.size(), _size_of(id)], 24, UiKit.INK, UiKit.STRONG), UiKit.text(PLACE_NAME[id].to_lower(), 19, UiKit.INK_SOFT), UiKit.gap()])
	if state.powder > 0 or state.has_tool("vacuum"):
		head.add_child(UiKit.text("Kristal tozu: %d" % state.powder, 18, UiKit.INK_SOFT))
	if id == "tray" and state.has_room("depo"):
		head.add_child(_move("Rafa diz", "shelf"))
		head.add_child(_move("İstife kaldır", "stack"))
	_page.add_child(head)
	if here.is_empty():
		_page.add_child(UiKit.empty_note("Burada taş yok", "Tezgâhta kırdığın jeotlardan çıkanlar tepsiye düşer." if id == "tray" else "Tepsi sekmesinden taşları buraya taşıyabilirsin."))
		return
	var sc := UiKit.scroller(2)
	_page.add_child(sc[0])
	here.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Economy.value(a) > Economy.value(b))
	for s: Dictionary in here:
		(sc[1] as VBoxContainer).add_child(_row(s))
		(sc[1] as VBoxContainer).add_child(UiKit.dotted())


func _move(caption: String, place: String) -> Button:
	var b := UiKit.button(caption, func() -> void:
		if state.store_tray(place) > 0:
			UiSounds.play("stamp")
		show_page("tray"), "frame")
	b.disabled = state.in_place("tray").is_empty() or state.in_place(place).size() >= _size_of(place)
	return b


func _row(s: Dictionary) -> Control:
	var m := StringName(s["mineral"])
	var words: Array[String] = [Economy.QUALITY_NAME[s["quality"]]]
	if s["polished"]:
		words.append("parlatılmış")
	var names := UiKit.column(-2, [UiKit.text(Minerals.info(m)["tr"], 21, UiKit.INK, UiKit.STRONG), UiKit.text(", ".join(words), 17, UiKit.INK_SOFT)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var row := UiKit.row(16, [UiKit.picture("min_" + String(m), 54), UiKit.grow(names)])
	row.custom_minimum_size.y = 60
	if state.has_tool("scale"):
		var w := UiKit.row(5, [UiKit.mark("weight", 18, UiKit.INK_SOFT), UiKit.text("%d gr" % int(s["grams"]), 19)])
		w.custom_minimum_size.x = 100
		row.add_child(w)
	var price := UiKit.money(state.price_of(s), 21)
	price.custom_minimum_size.x = 80
	row.add_child(price)
	if state.has_tool("polisher"):
		var b := UiKit.button("Parlat", func() -> void: _polish(int(s["id"])), "frame")
		b.disabled = s["polished"]
		b.custom_minimum_size.x = 104
		row.add_child(b)
	return row


func _polish(id: int) -> void:
	if state.polish(id):
		UiSounds.play("polish")
	show_page(page)
