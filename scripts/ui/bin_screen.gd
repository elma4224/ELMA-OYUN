class_name BinScreen
extends UiScreen
## A look into the ore bin: what waits there and which tool suits each rock.
## A rock nobody can use goes back to the belt from here.

var state: GameState
var _page: VBoxContainer


func setup(p_state: GameState) -> void:
	state = p_state
	make_sheet("Cevher kutusu", Vector2(980, 520))
	_page = UiKit.column(10)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_page)
	_show()


func _show() -> void:
	UiKit.clear(_page)
	_page.add_child(UiKit.row(10, [UiKit.text("%d / %d" % [state.bin.size(), state.bin_size()], 24, UiKit.INK, UiKit.STRONG), UiKit.text("kutuda", 19, UiKit.INK_SOFT),
		UiKit.gap(12.0), UiKit.text(str(state.on_bench.size()), 24, UiKit.INK, UiKit.STRONG), UiKit.text("tezgâhta", 19, UiKit.INK_SOFT)]))
	if state.is_blocked():
		_page.add_child(UiKit.para("Kutu dolu ve hepsi alet bekliyor. Birini kuşağa bırakırsan yeni kayaya yer açılır.", 18, UiKit.ORANGE))
	if state.bin.is_empty() and state.on_bench.is_empty():
		_page.add_child(UiKit.empty_note("Kutu boş", "Pencerenin önündeki çekim ışınıyla kaya yakala."))
		return
	var sc := UiKit.scroller(0)
	_page.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 4)
	(sc[1] as VBoxContainer).add_child(grid)
	for g in state.on_bench:
		grid.add_child(_line(g, UiKit.text("Tezgâhta", 16, UiKit.INK_SOFT)))
	for i in state.bin.size():
		var free: Control = null
		if state.bin[i]["memory"] == "":
			free = UiKit.button("Geri bırak", _free.bind(i), "quiet")
			free.tooltip_text = "Kaya kuşağa döner"
		grid.add_child(_line(state.bin[i], free))


func _line(g: Dictionary, end: Control) -> Control:
	var shell: String = g["shell"]
	var tips: Array[String] = []
	if g["memory"] != "":
		tips.append("Uğulduyor. Kırılmaz, dinlenir.")
	else:
		if g["dusty"]:
			tips.append("Tozlu, önce fırça ister.")
		for id: String in ToolData.RAIL:
			if ToolData.info(id)["shell"] == shell:
				tips.append("%s%s" % [ToolData.info(id)["short"], "" if state.has_tool(id) else " (sende yok)"])
	var names := UiKit.column(-2, [UiKit.text(GeodeBench.SHELL_NAMES.get(shell, "Uğuldayan taş"), 20, UiKit.INK, UiKit.STRONG), UiKit.para(" · ".join(tips) if not tips.is_empty() else "Çekiç yeter.", 16.5, UiKit.INK_SOFT)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var line := UiKit.row(12, [UiKit.picture("shell_" + shell, 72), UiKit.grow(names)])
	if end != null:
		end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(end)
	line.custom_minimum_size = Vector2(430, 82)
	return UiKit.grow(line)


func _free(i: int) -> void:
	if state.free_geode(i):
		UiSounds.play("close")
	_show()
