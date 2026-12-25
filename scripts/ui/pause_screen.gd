class_name PauseScreen
extends UiScreen
## Esc while playing.

signal chosen(what: String)


func setup(state: GameState) -> void:
	make_sheet("Mola", Vector2(420, 470), true, false)
	var line := "%s, Eklips'te %s" % [state.called(), UiKit.played_text(state.play_time)]
	body.add_child(UiKit.text(line, 18, UiKit.INK_SOFT))
	body.add_child(UiKit.gap(2))
	for e: Array in [["Devam et", "resume", "block"], ["Öğreticiyi kapat" if state.tutor >= 0 else "Öğreticiyi aç", "tutor", "frame"], ["Kaydet", "save", "frame"],
			["Ayarlar", "settings", "frame"], ["Ana menü", "menu", "frame"], ["Oyundan çık", "quit", "frame"]]:
		var b := UiKit.button(e[0], func() -> void: chosen.emit(e[1]), e[2])
		b.name = e[1]
		body.add_child(b)
	body.add_child(UiKit.para("Oyun iki dakikada bir kendi de kaydeder.", 16, UiKit.INK_SOFT))
