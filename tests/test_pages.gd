extends RefCounted
## Every page the player can open, at each of the three text sizes, filled as
## full as a long game fills it: the sheet stays on the screen, nothing on it
## hangs out, and every button can be clicked wherever one points at it.

const SIZES := [1.0, 1.15, 1.3]
const VIEW := Vector2i(1280, 720)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check(ok: bool, what: String) -> bool:
	if not ok:
		printerr(what)
	return ok


func _full() -> GameState:
	var s := GameRoot.fresh(5)
	s.player_name = "Mustafa Kemalettin"
	s.money = 98765
	s.tools.assign(ToolData.TOOLS.keys().slice(0, 9))
	s.research.assign(["soft_blow", "brushing", "big_tray", "splitting", "word_book", "weighing", "strong_beam", "voices"])
	s.rooms = {Vector2i(-1, 0): "depo", Vector2i(2, 0): "kubbe", Vector2i(2, 1): "yatak"}
	for f: String in ["big_tray", "strong_beam", "words_1", "words_2", "flown", "repairs"]:
		s.flags[f] = true
	for m: StringName in Economy.PRICE:
		s.found[m] = 12
		var st := s.add_stone(m, "temiz", 90)
		if not st.is_empty() and s.stones.size() % 4 == 0:
			st["polished"] = true
	for shell: String in ["standart_gri", "kumtasi_kehribar", "arduvaz_mavi", "demir_murdum", "buz_kabuk"]:
		s.bin.append({"shell": shell, "dusty": true, "grams": 140, "memory": ""})
	s.stats.merge({"cracked": 1234, "perfect": 321, "sold": 1200, "earned": 98765, "orders": 88, "caught": 1300, "visits": 44, "charged": 90, "flights": 99}, true)
	s.visits.assign(["kapida", "usta", "dinle"])
	s.story_done.assign(StoryData.STEPS.map(func(x: Dictionary) -> String: return x["id"]).slice(0, 14))
	for id: String in MemoryData.ORDER:
		s.memories[id] = "open"
	s.trust = {"zib": 99, "zub": 99, "zab": 99}
	s.gifts.assign(GiftData.ids())
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 3:
		s.add_order(OrderBook.make(s, r))
	s.guest_list = GuestList.make(s, "zib", r)
	s.energy = 0.12
	s.air = 0.12
	s.play_time = 51200.0
	return s


## [name, page] for every page; the ones with tabs are walked through later.
func _pages(s: GameState) -> Array:
	var out := []
	var add := func(n: String, p: UiScreen, args: Array) -> UiScreen:
		p.callv("setup", args)
		out.append([n, p])
		return p
	add.call("terminal", TerminalScreen.new(), [s, "sell"])
	add.call("research", ResearchScreen.new(), [s])
	add.call("plan", PlanScreen.new(), [s])
	add.call("stores", StoresScreen.new(), [s])
	add.call("notebook", NotebookScreen.new(), [s, "log"])
	add.call("pause", PauseScreen.new(), [s])
	add.call("settings", SettingsScreen.new(), [])
	add.call("saves", SavesScreen.new(), [false])
	add.call("again", NewGameScreen.new(), [])
	add.call("write", SavesScreen.new(), [true])
	add.call("menu", MainMenu.new(), [true])
	(add.call("crash", MainMenu.new(), [true]) as MainMenu).tell_of_crash()
	add.call("character", CharacterScreen.new(), [])
	add.call("drift", DriftScreen.new(), [s])
	add.call("memory", MemoryScreen.new(), [s, MemoryData.ORDER[0]])
	add.call("bin", BinScreen.new(), [s])
	add.call("power", PowerScreen.new(), [s])
	add.call("ending", EndingScreen.new(), [s])
	for how: String in ["git", "kal"]:
		(add.call("ending_" + how, EndingScreen.new(), [s]) as EndingScreen).choose(how)
	return out


func _point(p: Vector2) -> Control:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	_tree().root.push_input(e, true)
	return _tree().root.gui_get_hovered_control()


## What of a control its scrollers let through.
func _seen(c: Control, page: Control) -> Rect2:
	var r := c.get_global_rect()
	var up := c.get_parent()
	while up != null and up != page:
		if up is ScrollContainer and (up as Control).clip_contents:
			r = r.intersection((up as Control).get_global_rect())
		up = up.get_parent()
	return r


func _look_over(what: String, page: UiScreen) -> bool:
	var ok := true
	var view := Rect2(Vector2.ZERO, VIEW)
	for c: Control in page.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c is ColorRect or c.size.x < 1.0 or c.size.y < 1.0:
			continue
		var r := _seen(c, page)
		if r.size.x < 1.0 or r.size.y < 1.0:
			continue
		if (c is Label or c is BaseButton or c is PanelContainer or c is TextureRect) and not view.grow(0.5).encloses(r):
			ok = _check(false, "%s: %s '%s' hangs out of the screen: %s" % [what, c.name, c.get("text"), r])
		if page.sheet != null and page.sheet.is_ancestor_of(c) and c is Label and not page.sheet.get_global_rect().encloses(r):
			ok = _check(false, "%s: '%s' hangs out of its sheet: %s, sheet %s" % [what, c.get("text"), r, page.sheet.get_global_rect()])
		var card := c.get_parent()
		while card != page and card != page.sheet and not (card is BaseButton or card is PanelContainer):
			card = card.get_parent()
		if c is Label and card is BaseButton and not (card as Control).get_global_rect().grow(1.0).encloses(c.get_global_rect()):
			ok = _check(false, "%s: '%s' hangs out of its card: %s, card %s" % [what, c.get("text"), c.get_global_rect(), (card as Control).get_global_rect()])
		if c is BaseButton and minf(r.size.x, r.size.y) > 4.0:
			for fx: float in [0.04, 0.25, 0.5, 0.75, 0.96]:
				for fy: float in [0.12, 0.5, 0.88]:
					var hit := _point(r.position + r.size * Vector2(fx, fy))
					if hit != c and not (hit != null and c.is_ancestor_of(hit)):
						ok = _check(false, "%s: '%s' is covered at %.2f, %.2f by %s" % [what, c.get("text"), fx, fy, hit])
						break
	return ok


func test_every_page_fits_and_every_button_is_free_at_every_text_size() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size, UiKit.text_scale, SaveStore.folder]
	root.size = VIEW
	root.content_scale_size = VIEW
	SaveStore.folder = "user://test_pages"
	var s := _full()
	for slot: String in SaveStore.SLOTS:
		SaveStore.write(slot, s)
	var ok := true
	for size: float in SIZES:
		UiKit.text_scale = size
		for e: Array in _pages(s):
			var page: UiScreen = e[1]
			root.add_child(page)
			if page._opening != null:
				page._opening.custom_step(1.0)              # (a page glides in)
			for tab: String in (page._tabs.keys() if not page._tabs.is_empty() else [""]):
				if tab != "":
					page.tab_button(tab).pressed.emit()
				if page is TerminalScreen and tab == "sell":
					(page as TerminalScreen)._add_all()
				for i in 3:
					await _tree().process_frame
				ok = _look_over("%s %s at %.2f" % [e[0], tab, size], page) and ok
			page.free()
	for slot: String in SaveStore.SLOTS:
		SaveStore.erase(slot)
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	SaveStore.folder = was[3]
	return ok


func test_a_hint_lies_over_its_button_and_lets_the_mouse_through() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size]
	root.size = VIEW
	root.content_scale_size = VIEW
	var page := TerminalScreen.new()
	page.setup(_full(), "sell")
	root.add_child(page)
	for i in 3:
		await _tree().process_frame
	var ok := true
	for r: Array in page._rows.values().slice(0, 4):
		var plus: Button = r[3]
		UiHint.show_over(plus)
		await _tree().process_frame
		var h := UiHint.shown(plus)
		ok = _check(h != null and UiHint.of(plus) == "Bir ekle", "no hint over the plus") and ok
		var q := h.get_global_rect()
		ok = _check(q.end.y <= plus.get_global_rect().position.y and q.size.x < 160.0, "the hint does not sit over its button: %s, %s" % [q, plus.get_global_rect()]) and ok
		ok = _check(q.end.x < page._slip.get_global_rect().position.x, "the hint covers the slip: %s" % q) and ok
		ok = _check(_point(q.get_center()) != h and root.get_embedded_subwindows().is_empty(), "the hint catches the mouse") and ok
		UiHint.drop(plus)
		await _tree().process_frame
		ok = _check(UiHint.shown(plus) == null and not is_instance_valid(h), "the hint stays") and ok
	page.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	return ok


## The goal of the day is one line in one chapter and five in another.
func test_the_log_fits_at_every_step_of_the_story() -> bool:
	var root := _tree().root
	var was := [root.size, root.content_scale_size, UiKit.text_scale]
	root.size = VIEW
	root.content_scale_size = VIEW
	var ok := true
	for size: float in SIZES:
		UiKit.text_scale = size
		for i in StoryData.STEPS.size() + 1:
			var s := _full()
			s.story_done.assign(StoryData.STEPS.slice(0, i).map(func(x: Dictionary) -> String: return x["id"]))
			var page := NotebookScreen.new()
			page.setup(s, "log")
			root.add_child(page)
			page._opening.custom_step(1.0)
			for f in 3:
				await _tree().process_frame
			ok = _look_over("log, step %d at %.2f" % [i, size], page) and ok
			page.free()
	root.size = was[0]
	root.content_scale_size = was[1]
	UiKit.text_scale = was[2]
	return ok
