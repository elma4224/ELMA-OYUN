class_name NewGameScreen
extends UiScreen
## "Yeni oyun" while a game lies on the automatic save: says what becomes of it
## and asks once more.

signal agreed


func setup() -> void:
	make_sheet("Yeni oyun başlasın mı?", Vector2(620, 330), true, false)
	var d := SaveStore.summary("auto")
	if not d.is_empty():
		body.add_child(SavesScreen.game_card("auto", d))
	body.add_child(UiKit.para(what_happens(), 20))
	body.add_child(UiKit.gap(4))
	var stay := UiKit.button("Vazgeç", close, "frame")
	stay.name = "stay"
	var begin := UiKit.button("Yeni oyun başlat", func() -> void: agreed.emit(), "block")
	begin.name = "begin"
	body.add_child(UiKit.row(10, [UiKit.grow(stay), UiKit.grow(begin)]))


static func what_happens() -> String:
	var to := SaveStore.place_for_auto()
	if to == "":
		return "Yeni oyun bu kaydın üstüne yazılır ve bu oyun silinir. Saklamak istersen önce onu aç, Mola'dan boş bir yere kaydet."
	if not SaveStore.read(to).is_empty():
		return "Bu oyun Kayıtlar'da \"%s\" adıyla durur. Orada duran eski oyun silinir." % SavesScreen.NAMES[to]
	return "Bu oyun silinmez, Kayıtlar'da \"%s\" adıyla durur." % SavesScreen.NAMES[to]
