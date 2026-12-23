class_name EndingScreen
extends UiScreen
## The last choice, and what became of it. First the two answers stand side by
## side with what each of them means; then the pages of the chosen ending turn
## one by one.

signal decided(how: String)

const PAGES := {"git": ["kapi_acik", "yol", "ev", "canlar"], "kal": ["kapi_acik", "sari", "adlar", "sabah"]}

var state: GameState
var how := ""
var page_at := 0
var _inner: VBoxContainer


func setup(p_state: GameState) -> void:
	state = p_state
	make_sheet("Kapı açık", Vector2(980, 560), true, false)
	can_close = false
	_inner = UiKit.column(12)
	_inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_inner)
	_ask()


func _ask() -> void:
	UiKit.clear(_inner)
	var gave := state.memories_with(["given"]).size()
	_inner.add_child(UiKit.hand("Üçü de bana bakıyor, kararımı bekliyorlar. Acelem yok.", 25, UiKit.INK))
	_inner.add_child(UiKit.gap(6.0))
	var both := UiKit.row(28)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inner.add_child(both)
	for c: Array in [["git", "Eve dön", "Üç taşla defteri yanına alıp kapıdan geçersin. Geri dönemezsin.", "end_git"],
			["kal", "Kal", "Kapının ışığını kısarsın, Eklips'in kapısını birlikte boyarsınız. Oyun devam eder.", "end_kal"]]:
		var v := UiKit.column(8)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var art := UiKit.memory_pic(c[3])
		if art != null:
			var im := UiKit.photo(art, 250, 20.0, 0.035)
			im.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			v.add_child(im)
		v.add_child(UiKit.heading(c[1], 32))
		v.add_child(UiKit.para(c[2], 20, UiKit.INK_SOFT))
		v.add_child(UiKit.gap())
		var b := UiKit.button(c[1], choose.bind(c[0]), "block" if c[0] == "git" else "frame")
		b.name = c[0]
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
		both.add_child(v)
	_inner.add_child(UiKit.text("Geri verdiğin anı: %d / %d" % [gave, MemoryData.ORDER.size()], 18, UiKit.INK_SOFT))


func choose(p_how: String) -> void:
	how = p_how
	page_at = 0
	UiSounds.play("stamp")
	decided.emit(how)
	_show_page()


func _show_page() -> void:
	UiKit.clear(_inner)
	var e: Dictionary = StoryData.ENDINGS[how]
	var lines: Array = e["lines"]
	title.text = e["title"]
	var spread := UiKit.row(34)
	spread.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_inner.add_child(spread)
	var art := UiKit.memory_pic("end_%s_%d" % [how, page_at + 1])
	if art == null:
		art = UiKit.memory_pic("end_" + how)
	if art != null:
		spread.add_child(UiKit.photo(art, 400, 22.0, 0.035))
	var words := UiKit.column(18)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in page_at + 1:
		var last := i == page_at
		words.add_child(UiKit.para(lines[i], 25 if last else 20, UiKit.INK if last else UiKit.INK_SOFT))
	spread.add_child(words)
	var foot := UiKit.row(14, [UiKit.text("%d / %d" % [page_at + 1, lines.size()], 18, UiKit.INK_SOFT), UiKit.gap()])
	var done := page_at >= lines.size() - 1
	var b := UiKit.button(("Eklips'e dön" if how == "kal" else "Kapağa dön") if done else "Çevir", next_page)
	b.name = "Next"
	foot.add_child(b)
	_inner.add_child(foot)
	if b.is_inside_tree():
		b.grab_focus()


func next_page() -> void:
	if page_at >= StoryData.ENDINGS[how]["lines"].size() - 1:
		can_close = true
		close()
		return
	page_at += 1
	UiSounds.play("page")
	_show_page()
