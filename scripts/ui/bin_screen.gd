class_name BinScreen
extends UiScreen
## A look into the ore bin: what waits there and which tool suits each rock.

func setup(state: GameState) -> void:
	make_sheet("Cevher kutusu", Vector2(860, 500))
	var all: Array = state.on_bench + state.bin
	body.add_child(UiKit.row(10, [UiKit.text("%d / %d" % [state.bin.size(), state.bin_size()], 24, UiKit.INK, UiKit.STRONG), UiKit.text("kutuda", 19, UiKit.INK_SOFT),
		UiKit.gap(12.0), UiKit.text(str(state.on_bench.size()), 24, UiKit.INK, UiKit.STRONG), UiKit.text("tezgâhta", 19, UiKit.INK_SOFT)]))
	if all.is_empty():
		body.add_child(UiKit.empty_note("Kutu boş", "Pencerenin önündeki çekim ışınıyla kaya yakala."))
		return
	var sc := UiKit.scroller(0)
	body.add_child(sc[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 4)
	(sc[1] as VBoxContainer).add_child(grid)
	for g: Dictionary in all:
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
		line.custom_minimum_size = Vector2(370, 82)
		grid.add_child(UiKit.grow(line))
