class_name TerminalScreen
extends UiScreen
## The trade terminal on the wall: stones for sale, the visitors' orders, and
## the tools and drone parts whose research card is open.

var state: GameState
var basket := {}                       # group key -> how many go on the slip
var _money: HBoxContainer
var _page: VBoxContainer
var _slip: VBoxContainer
var _rows := {}                        # group key -> [count label, how many, minus, plus, how many are spoken for]
var _spoken := {}                      # stone id -> "order", "card" or "list" (GameState.spoken_for)


func setup(p_state: GameState, first := "sell") -> void:
	state = p_state
	make_sheet("Ticaret terminali", Vector2(1130, 600))
	_money = UiKit.row(6)
	title_row.add_child(_money)
	title_row.move_child(_money, 2)
	_page = UiKit.column(12)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_page)
	make_tabs([["sell", "Taş sat"], ["orders", "Siparişler"], ["list", "Liste"], ["tools", "Aletler"], ["parts", "Dron parçaları"]], show_page)
	pick_tab(first)
	show_page(first)


func show_page(id: String) -> void:
	page = id
	UiKit.clear(_money)
	_money.add_child(UiKit.text("Kasan", 18, UiKit.INK_SOFT))
	_money.add_child(UiKit.money(state.money, 24))
	UiKit.clear(_page)
	_rows.clear()
	_spoken = state.spoken_for()
	match id:
		"sell":
			_sell_page()
		"orders":
			_orders_page()
		"list":
			_list_page()
		"tools":
			_tools_page()
		"parts":
			_parts_page()


# --- selling ---------------------------------------------------------------------------

## Stones that look the same: "mineral|quality|polished" -> stones, cheapest
## first, those that already have a use last.
static func groups(p_state: GameState) -> Dictionary:
	var out := {}
	var used := p_state.spoken_for()
	for s in p_state.stones:
		var k := "%s|%s|%s" % [s["mineral"], s["quality"], s["polished"]]
		if not out.has(k):
			out[k] = []
		out[k].append(s)
	for k in out:
		(out[k] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ua := used.has(a["id"])
			return Economy.value(a) < Economy.value(b) if ua == used.has(b["id"]) else not ua)
	return out


func _group_list() -> Array:
	var g := TerminalScreen.groups(state)
	var keys := g.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var pa: int = Economy.PRICE[StringName(a.get_slice("|", 0))]
		var pb: int = Economy.PRICE[StringName(b.get_slice("|", 0))]
		return a < b if pa == pb else pa > pb)
	return keys.map(func(k: String) -> Array: return [k, g[k]])


func _sell_page() -> void:
	var list := _group_list()
	if list.is_empty():
		_page.add_child(UiKit.empty_note("Satacak taş yok", "Tezgâhta jeot kır. Çıkan taşlar tepsiye düşer, buradan satılır."))
		return
	for k in basket.keys():
		if not list.any(func(e: Array) -> bool: return e[0] == k):
			basket.erase(k)
	var h := UiKit.row(26)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var sc := UiKit.scroller(2)
	h.add_child(UiKit.grow(sc[0], 1.0))
	var col: VBoxContainer = sc[1]
	for e: Array in list:
		col.add_child(_sell_row(e[0], e[1]))
		col.add_child(UiKit.seam())
	var side := UiKit.boxed(UiKit.card_box(Vector2(20, 16)))
	side.custom_minimum_size.x = 306
	h.add_child(side)
	_slip = UiKit.column(8)
	side.add_child(_slip)
	_show_slip()


func _sell_row(key: String, stones: Array) -> Control:
	var s: Dictionary = stones[0]
	var m := StringName(s["mineral"])
	var info := Minerals.info(m)
	var row := UiKit.row(14)
	row.custom_minimum_size.y = 62
	row.add_child(UiKit.picture("min_" + String(Minerals.model_of(m, s["quality"])), 56))
	var words: Array[String] = [Economy.QUALITY_NAME[s["quality"]]]
	if s["polished"]:
		words.append("parlatılmış")
	var name_row := UiKit.row(8, [UiKit.text(info["tr"], 22, UiKit.INK, UiKit.STRONG)])
	var why := {"order": 0, "card": 0, "list": 0}
	for x: Dictionary in stones:
		if _spoken.has(x["id"]):
			why[_spoken[x["id"]]] += 1
	var kept: int = why["order"] + why["card"] + why["list"]
	if kept > 0:
		var uses: Array[String] = []
		if why["order"] > 0:
			uses.append("%d sipariş için" % why["order"])
		if why["card"] > 0:
			uses.append("%d araştırma için" % why["card"])
		if why["list"] > 0:
			uses.append("%d liste için" % why["list"])
		var note := UiKit.row(4, [UiKit.mark("pin", 17, UiKit.ORANGE), UiKit.text(str(kept), 16, UiKit.ORANGE), UiKit.text("ayrıldı", 16, UiKit.ORANGE)])
		note.tooltip_text = ", ".join(uses)
		note.mouse_filter = Control.MOUSE_FILTER_PASS
		name_row.add_child(note)
	var names := UiKit.column(-2, [name_row, UiKit.text(", ".join(words), 17, UiKit.INK_SOFT)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.grow(names))
	var dem := UiKit.column(0, [UiKit.text("Talep", 15, UiKit.INK_SOFT), UiKit.gauge(float(state.demand.get(m, 1.0)), 84, 0.0)])
	dem.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(dem)
	var prices := stones.map(func(x: Dictionary) -> int: return state.price_of(x))
	var lo: int = prices.min()
	var hi: int = prices.max()
	var price := UiKit.row(4, [UiKit.mark("shard", 18, UiKit.PURPLE), UiKit.text(str(lo) if lo == hi else "%d-%d" % [lo, hi], 21, UiKit.INK, UiKit.STRONG)])
	price.custom_minimum_size.x = 92
	price.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(price)
	var minus := _step_button("Bir eksilt", "−")
	var plus := _step_button("Bir ekle", "+")
	var count := UiKit.text("", 21, UiKit.INK, UiKit.STRONG)
	count.custom_minimum_size.x = 62
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rows[key] = [count, stones.size(), minus, plus, kept]
	minus.pressed.connect(func() -> void: _step(key, -1))
	plus.pressed.connect(func() -> void: _step(key, 1))
	row.add_child(UiKit.row(2, [minus, count, plus]))
	_show_count(key)
	return row


func _step_button(tip: String, mark: String) -> Button:
	var b := UiKit.button(mark, Callable(), "frame")
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(38, 38)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UiKit.tighten(b, Vector2(4, 0))
	b.add_theme_font_size_override("font_size", UiKit.px(24))
	return b


func _step(key: String, d: int) -> void:
	var most: int = _rows[key][1]
	var step := d * (5 if Input.is_key_pressed(KEY_SHIFT) else 1)
	basket[key] = clampi(int(basket.get(key, 0)) + step, 0, most)
	_show_count(key)
	_show_slip()


func _show_count(key: String) -> void:
	var r: Array = _rows[key]
	var n: int = mini(int(basket.get(key, 0)), r[1])
	(r[0] as Label).text = "%d / %d" % [n, r[1]]
	(r[2] as Button).disabled = n <= 0
	(r[3] as Button).disabled = n >= int(r[1])


func basket_ids() -> Array:
	var ids := []
	var g := TerminalScreen.groups(state)
	for k in basket:
		if g.has(k):
			for i in mini(int(basket[k]), g[k].size()):
				ids.append(g[k][i]["id"])
	return ids


func _show_slip() -> void:
	UiKit.clear(_slip)
	_slip.add_child(UiKit.heading("Satış fişi", 27))
	_slip.add_child(UiKit.rule())
	var ids := basket_ids()
	var sc := UiKit.scroller(3)
	_slip.add_child(sc[0])
	var g := TerminalScreen.groups(state)
	for k in basket:
		var n := int(basket[k])
		if n <= 0 or not g.has(k):
			continue
		var part: Array = g[k].slice(0, n).map(func(s: Dictionary) -> int: return s["id"])
		var line := UiKit.row(6, [UiKit.text("%d" % n, 18, UiKit.INK, UiKit.STRONG), UiKit.grow(UiKit.text(Minerals.info(StringName(String(k).get_slice("|", 0)))["tr"], 18)), UiKit.text(str(state.quote(part)), 18)])
		(sc[1] as VBoxContainer).add_child(line)
	if ids.is_empty():
		(sc[1] as VBoxContainer).add_child(UiKit.para("Soldan taş ekle. Shift ile beşer beşer.", 18, UiKit.INK_SOFT))
	if not _spoken.is_empty() and ids.all(func(i: int) -> bool: return not _spoken.has(i)):
		(sc[1] as VBoxContainer).add_child(UiKit.para("%d taş ayrıldı: sipariş, araştırma ya da liste bekliyor. “Hepsi” onları eklemez." % _spoken.size(), 16, UiKit.INK_SOFT))
	var row2 := UiKit.row(4, [UiKit.button("Hepsi", _add_all, "quiet"), UiKit.gap(), UiKit.button("Boşalt", _clear_basket, "quiet")])
	_slip.add_child(row2)
	_slip.add_child(UiKit.rule())
	_slip.add_child(UiKit.row(6, [UiKit.grow(UiKit.heading("Toplam", 26)), UiKit.money(state.quote(ids), 27)]))
	var b := UiKit.button("Sat", _sell)
	b.name = "Sell"
	b.disabled = ids.is_empty()
	_slip.add_child(b)


## Everything but what an order, a research card or the list waits for.
func _add_all() -> void:
	for k in _rows:
		basket[k] = maxi(int(basket.get(k, 0)), int(_rows[k][1]) - int(_rows[k][4]))
		_show_count(k)
	_show_slip()


func _clear_basket() -> void:
	for k in basket.keys():
		basket[k] = 0
		if _rows.has(k):
			_show_count(k)
	_show_slip()


func _sell() -> void:
	if state.sell(basket_ids()) > 0:
		UiSounds.play("coin")
	basket.clear()
	show_page("sell")


# --- orders -----------------------------------------------------------------------------

func _orders_page() -> void:
	if state.orders.is_empty():
		if state.can_take_orders():
			_page.add_child(UiKit.empty_note("Bekleyen sipariş yok", "Birkaç dakikada bir yenisi gelir."))
		else:
			_page.add_child(UiKit.empty_note("Bu sayfa boş", "Şimdilik kimse bir şey istemiyor. Belki kapıya biri gelir."))
		return
	var h := UiKit.row(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	for o in state.orders:
		h.add_child(_order_card(o))
	for i in GameState.MAX_ORDERS - state.orders.size():
		h.add_child(UiKit.grow(UiKit.gap()))


func _order_card(o: Dictionary) -> Control:
	var who := VisitData.who(o["who"])
	var colour: Color = UiKit.SPEAKER[o["who"]]
	var v := UiKit.column(9)
	var face := UiKit.pic("who_" + String(o["who"]))
	var head := UiKit.row(12)
	if face != null:
		head.add_child(UiKit.photo(face, 62, 16.0, 0.075))
	head.add_child(UiKit.grow(UiKit.column(-3, [UiKit.heading(who["name"], 27, colour), UiKit.text(String(who["name"]).to_lower(), 20, UiKit.INK_SOFT, UiKit.ZUVA)])))
	v.add_child(head)
	v.add_child(UiKit.para("“%s”" % o["note"], 19, UiKit.INK_SOFT))
	v.add_child(UiKit.rule())
	var ready := true
	for w in o["wants"]:
		var have := state.stones.filter(func(s: Dictionary) -> bool: return OrderBook.fits(s, w)).size()
		var ok := have >= int(w["count"])
		ready = ready and ok
		var words := UiKit.column(-3, [UiKit.text("%d %s" % [w["count"], Minerals.info(StringName(w["mineral"]))["tr"]], 20, UiKit.INK, UiKit.STRONG)])
		var wish := OrderBook.wishes(w)
		if wish != "":
			words.add_child(UiKit.text(wish, 16, UiKit.INK_SOFT))
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		var got := UiKit.row(4, [UiKit.text("%d var" % have, 17, UiKit.GREEN if ok else UiKit.ORANGE)])
		if ok:
			got.add_child(UiKit.mark("check", 18, UiKit.GREEN))
		v.add_child(UiKit.row(8, [UiKit.picture("min_" + String(w["mineral"]), 44), UiKit.grow(words), got]))
	v.add_child(UiKit.gap())
	v.add_child(UiKit.seam())
	v.add_child(UiKit.row(6, [UiKit.grow(UiKit.text("Öder", 19)), UiKit.money(int(o["pay"]), 24)]))
	var left: float = float(o["bonus_until"]) - state.play_time
	if left > 0.0:
		v.add_child(UiKit.row(6, [UiKit.mark("clock", 18, UiKit.INK_SOFT), UiKit.grow(UiKit.text("%s içinde" % UiKit.time_text(left), 17, UiKit.INK_SOFT)), UiKit.text("+", 18, UiKit.PURPLE, UiKit.STRONG), UiKit.money(int(o["bonus"]), 19, UiKit.PURPLE)]))
	else:
		v.add_child(UiKit.text("Ek ödeme kaçtı ama sipariş duruyor.", 16, UiKit.INK_SOFT))
	var give := UiKit.button("Teslim et", func() -> void: _deliver(o))
	give.disabled = not ready or state.stones_for(o).is_empty()
	var row := UiKit.row(8, [UiKit.grow(give), UiKit.button("Vazgeç", func() -> void: _drop(o), "quiet")])
	v.add_child(row)
	return UiKit.grow(UiKit.boxed(UiKit.card_box(Vector2(20, 16)), v))


func _deliver(o: Dictionary) -> void:
	if state.deliver(int(o["id"])):
		UiSounds.play("stamp")
	show_page("orders")


func _drop(o: Dictionary) -> void:
	state.drop_order(int(o["id"]))
	show_page("orders")


# --- the long list ----------------------------------------------------------------------

## Who left it and what a full crate brings on the left, the stones on the right.
func _list_page() -> void:
	var l := state.guest_list
	if l.is_empty():
		_page.add_child(UiKit.empty_note("Şu an liste yok", "Konuklar bazen giderken uzun bir liste bırakır. Hepsini bulana iyi para verirler, bir de hediye."))
		return
	var h := UiKit.row(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(h)
	var who := VisitData.who(l["who"])
	var sc := UiKit.scroller(9)
	var v: VBoxContainer = sc[1]
	var names := UiKit.column(-3, [UiKit.heading(who["name"], 29, UiKit.SPEAKER[l["who"]]), UiKit.text(String(who["name"]).to_lower(), 21, UiKit.INK_SOFT, UiKit.ZUVA)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(UiKit.row(14, [UiKit.photo(UiKit.pic("who_" + String(l["who"])), 84, 18.0, 0.075), UiKit.grow(names)]))
	v.add_child(UiKit.hand("“%s”" % l["note"], 21))
	v.add_child(UiKit.rule())
	v.add_child(UiKit.row(6, [UiKit.mark("clock", 19, UiKit.INK_SOFT), UiKit.grow(UiKit.text("Kalan süre", 19)), UiKit.text(UiKit.time_text(float(l["until"]) - state.play_time), 19, UiKit.INK, UiKit.STRONG)]))
	v.add_child(UiKit.row(6, [UiKit.grow(UiKit.text("Tamamı", 19)), UiKit.money(int(l["pay"]), 24)]))
	if l["gift"] != "":
		v.add_child(UiKit.row(6, [UiKit.grow(UiKit.text("Yanında", 19)), UiKit.text("bir hediye", 19, UiKit.PURPLE, UiKit.STRONG)]))
	v.add_child(UiKit.seam())
	v.add_child(UiKit.para("Yetişmezse sandıktakilerin parasını alırsın.", 17, UiKit.INK_SOFT))
	var ready := state.ready_for_list()
	var all := UiKit.button("Elimdekileri koy", _fill_crate)
	all.name = "Fill"
	all.disabled = ready < 1
	var left := UiKit.column(10, [sc[0], all])
	var card := UiKit.boxed(UiKit.card_box(Vector2(20, 16)), left)
	card.custom_minimum_size.x = 330
	h.add_child(card)
	var lines := UiKit.scroller(2)
	for i in (l["lines"] as Array).size():
		if i > 0:
			(lines[1] as VBoxContainer).add_child(UiKit.seam())
		(lines[1] as VBoxContainer).add_child(_list_line(i, l["lines"][i]))
	h.add_child(UiKit.grow(lines[0]))


func _list_line(i: int, line: Dictionary) -> Control:
	var m := StringName(line["mineral"])
	var full := GuestList.full(line)
	var row := UiKit.row(14)
	row.custom_minimum_size.y = 70
	row.add_child(UiKit.picture("min_" + String(m), 60))
	var wish := UiKit.row(8, [UiKit.text(Minerals.info(m)["tr"], 22, UiKit.INK, UiKit.STRONG)])
	if line["quality"] == "temiz":
		wish.add_child(UiKit.text("çatlaksız", 17, UiKit.INK_SOFT))
	var fit := state.stones_for_line(i)
	var here := "tamam" if full else ("elinde yok" if fit.is_empty() else "elinde %d" % fit.size())
	var names := UiKit.column(-1, [wish, UiKit.text(here, 17, UiKit.GREEN if full else (UiKit.INK_SOFT if fit.is_empty() else UiKit.ORANGE))])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.grow(names))
	row.add_child(_pips(int(line["have"]), int(line["count"])))
	if full:
		var done := UiKit.row(0, [UiKit.gap(), UiKit.mark("check", 26, UiKit.GREEN), UiKit.gap()])
		done.custom_minimum_size.x = 86
		row.add_child(done)
	else:
		var b := UiKit.button("Koy", func() -> void: _put(i), "frame")
		b.disabled = fit.is_empty()
		b.custom_minimum_size.x = 86
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiKit.tighten(b, Vector2(12, 4))
		row.add_child(b)
	return row


## One round for every stone a line asks for, filled when it lies in the crate.
func _pips(have: int, count: int) -> Control:
	var c := Control.new()
	var r := 11.0
	c.custom_minimum_size = Vector2(count * 30.0, 26)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.tooltip_text = "Sandıkta %d, istenen %d" % [have, count]
	c.draw.connect(func() -> void:
		for i in count:
			var at := Vector2(15.0 + i * 30.0, c.size.y / 2.0)
			if i < have:
				c.draw_circle(at, r, UiKit.ORANGE_FULL, true, -1.0, true)
			else:
				c.draw_circle(at, r - 1.0, UiKit.SEAM, false, 2.0, true))
	return c


func _put(i: int) -> void:
	if state.put_in_crate(i):
		UiSounds.play("stamp" if state.guest_list.is_empty() else "pebble")
	show_page("list")


func _fill_crate() -> void:
	if state.fill_crate() > 0:
		UiSounds.play("stamp" if state.guest_list.is_empty() else "pebble")
	show_page("list")


# --- tools -------------------------------------------------------------------------------

## Three cards to a line, scrolled when there are more than fit.
func _grid() -> GridContainer:
	var sc := UiKit.scroller(14)
	_page.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	(sc[1] as VBoxContainer).add_child(grid)
	return grid


func _tools_page() -> void:
	var grid := _grid()
	var ids := ToolData.TOOLS.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _tool_rank(a) < _tool_rank(b))
	for id: String in ids:
		if id == "laser" and not state.sells_tool(id) and not state.has_tool(id):
			continue                                  # a surprise for later
		if int(ToolData.info(id)["price"]) == 0 and not state.has_tool(id):
			continue                                  # a gift, or there from the start
		grid.add_child(_tool_card(id))


func _tool_rank(id: String) -> int:
	var i := ToolData.TOOLS.keys().find(id)
	return i + (0 if state.sells_tool(id) else (300 if state.has_tool(id) else 100))


## The upper half of a card: the picture (pale while its card is closed), the
## name and what it is for.
func _card_top(pic: String, title: String, text: String, open: bool) -> VBoxContainer:
	var v := UiKit.column(6)
	var top := UiKit.row(10)
	var tex := UiKit.pic(pic)
	if tex != null:
		top.add_child(UiKit.image(tex, 92, Color.WHITE if open else Color(1, 1, 1, 0.45)))
	top.add_child(UiKit.grow(UiKit.column(2, [UiKit.para(title, 21, UiKit.INK, UiKit.STRONG), UiKit.para(text, 16, UiKit.INK_SOFT)])))
	v.add_child(top)
	v.add_child(UiKit.gap())
	return v


func _card(v: Control) -> Control:
	var card := UiKit.boxed(UiKit.card_box(Vector2(16, 12)), v)
	card.custom_minimum_size = Vector2(340, 168)
	return UiKit.grow(card)


static func _needs_card(card: String) -> Control:
	return UiKit.row(6, [UiKit.mark("lock", 18, UiKit.INK_SOFT), UiKit.text("Araştırma: %s" % card, 17, UiKit.INK_SOFT)])


func _tool_card(id: String) -> Control:
	var d := ToolData.info(id)
	var v := _card_top("tool_" + id, d["name"], d["job"], state.has_tool(id) or state.sells_tool(id))
	if state.has_tool(id):
		v.add_child(UiKit.row(6, [UiKit.gap(), UiKit.badge("Sende var", UiKit.GREEN, 17)]))
	elif state.sells_tool(id):
		var b := UiKit.button("Satın al", func() -> void: _buy(id))
		b.disabled = state.money < int(d["price"])
		v.add_child(UiKit.row(8, [UiKit.money(int(d["price"]), 23), UiKit.gap(), b]))
	else:
		var need := ""
		for r in ResearchData.NODES:
			if (ResearchData.NODES[r]["gives"] as Dictionary).get("tool", "") == id or d.get("card", "") == r:
				need = ResearchData.NODES[r]["name"]
		v.add_child(_needs_card(need))
	return _card(v)


func _buy(id: String) -> void:
	if state.buy_tool(id):
		UiSounds.play("coin")
	show_page("tools")


# --- drone parts ---------------------------------------------------------------------------

func _parts_page() -> void:
	var grid := _grid()
	if state.sells_kit():
		var v := _card_top("drone_kit", "Dron takımı", "Dokuz parça, bir kutuda. Boş kaidenin yanına gelir, sen toplarsın.", true)
		v.add_child(_price_row(GameState.KIT_PRICE, func() -> void: _buy_part("kit")))
		grid.add_child(_card(v))
	var ids: Array = DroneData.SHELF.duplicate()
	ids.sort_custom(func(a: String, b: String) -> bool: return _part_rank(a) < _part_rank(b))
	for id: String in ids:
		grid.add_child(_part_card(id))


func _part_rank(id: String) -> int:
	return DroneData.SHELF.find(id) + (0 if state.sells_part(id) else (300 if state.part_wanted(id) <= 0 else 100))


func _price_row(price: int, on_buy: Callable) -> Control:
	var b := UiKit.button("Satın al", on_buy)
	b.disabled = state.money < price
	return UiKit.row(8, [UiKit.money(price, 23), UiKit.gap(), b])


func _part_card(id: String) -> Control:
	var d := DroneData.info(id)
	var open: bool = d["card"] in state.research
	var v := _card_top("drone_" + id, d["name"], d["text"], open)
	var waits := state.parts.count(id)
	if waits > 0:
		v.add_child(UiKit.text("%s Dronun kaidesinde tak." % ("Kutuda duruyor." if waits == 1 else "Kutuda %d tane var." % waits), 17, UiKit.GREEN))
	if state.sells_part(id):
		v.add_child(_price_row(int(d["price"]), func() -> void: _buy_part(id)))
	elif not open:
		v.add_child(_needs_card(ResearchData.info(d["card"])["name"]))
	elif waits == 0:
		v.add_child(UiKit.row(6, [UiKit.gap(), UiKit.badge("Takılı", UiKit.GREEN, 17)]))
	return _card(v)


func _buy_part(id: String) -> void:
	if state.buy_kit() if id == "kit" else state.buy_part(id):
		UiSounds.play("coin")
	show_page("parts")
