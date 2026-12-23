class_name SavesScreen
extends UiScreen
## The save slots, to write into or to open.

signal picked(slot: String)

const NAMES := {"auto": "Otomatik kayıt", "onceki": "Önceki oyun", "1": "1. kayıt", "2": "2. kayıt", "3": "3. kayıt"}

var writing := false
var _list: VBoxContainer
var _sure := ""


func setup(p_writing: bool) -> void:
	writing = p_writing
	make_sheet("Kaydet" if writing else "Kayıtlar", Vector2(800, 520 if writing or not SaveStore.exists("onceki") else 630))
	_list = UiKit.column(8)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_list)
	refresh()


func refresh() -> void:
	UiKit.clear(_list)
	for slot: String in SaveStore.SLOTS:
		if writing and slot in SaveStore.OWN or slot == "onceki" and not SaveStore.exists(slot):
			continue
		_list.add_child(_slot_row(slot))
		_list.add_child(UiKit.seam())


## "2026-12-23 16:30:05" as it is written here: "23.12.2026 16:30".
static func _day(at: String) -> String:
	return "%s.%s.%s %s" % [at.substr(8, 2), at.substr(5, 2), at.left(4), at.substr(11, 5)] if at.length() >= 16 else at


## Whose game it is, how far it went and when it was saved.
static func _tell(row: HBoxContainer, slot: String, d: Dictionary) -> void:
	row.add_child(UiKit.photo(CharacterScreen.face(d["look"]["who"]), 76, 18.0))
	var line := "%s · %s · %s" % [d["name"] if d["name"] != "" else CharacterData.NO_NAME, StoryData.CHAPTERS[int(d["chapter"]) - 1], UiKit.played_text(float(d["play_time"]))]
	var names := UiKit.column(-1, [UiKit.text(NAMES[slot], 20, UiKit.INK, UiKit.STRONG), UiKit.text(line, 18), UiKit.text(_day(String(d["saved_at"])), 16, UiKit.INK_SOFT)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(UiKit.grow(names))
	row.add_child(UiKit.money(int(d["money"]), 21))


## The same on a page of its own (NewGameScreen).
static func game_card(slot: String, d: Dictionary) -> Control:
	var row := UiKit.row(16)
	row.custom_minimum_size.y = 92
	_tell(row, slot, d)
	return row


func _slot_row(slot: String) -> Control:
	var d := SaveStore.summary(slot)
	var row := UiKit.row(16)
	row.custom_minimum_size.y = 92
	if d.is_empty():
		row.add_child(UiKit.gap(76.0))
		var empty := UiKit.column(0, [UiKit.text(NAMES[slot], 20, UiKit.INK, UiKit.STRONG), UiKit.text("Boş", 18, UiKit.INK_SOFT)])
		empty.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(UiKit.grow(empty))
	else:
		_tell(row, slot, d)
	if writing:
		row.add_child(UiKit.button("Kaydet" if d.is_empty() else "Üstüne yaz", func() -> void: picked.emit(slot), "block" if d.is_empty() else "frame"))
	elif not d.is_empty():
		if _sure == slot:
			row.add_child(UiKit.button("Sil", func() -> void:
				SaveStore.erase(slot)
				_sure = ""
				refresh(), "frame"))
			row.add_child(UiKit.button("Vazgeç", func() -> void:
				_sure = ""
				refresh(), "quiet"))
		else:
			row.add_child(UiKit.button("Aç", func() -> void: picked.emit(slot)))
			row.add_child(UiKit.button("Sil", func() -> void:
				_sure = slot
				refresh(), "quiet"))
	for b in row.get_children():
		if b is Button:
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.custom_minimum_size.x = 76
	return row
