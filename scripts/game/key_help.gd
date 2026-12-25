class_name KeyHelp
extends RefCounted
## What every key does, once and in one place: the tablet's page of keys shows
## all of it, the slip low on the left and the goal card take their lines from
## here. {w} and the like stand for the player's own keys (KeyMap.own_keys).

## Groups of [keys, words]; `at`: where the player is then.
const GROUPS := [
	{"id": "walk", "title": "Yürürken", "rows": [
		["{w} {a} {s} {d}", "yürü"],
		["Fare", "etrafına bak"],
		["{e}", "önündeki şeyi kullan"],
		["{shift}", "basılı tut, hızlan"],
		["{space}", "zıpla"],
		["{v}", "arkadan ya da kendi gözünden bak"]]},
	{"id": "split", "title": "Tezgâhta, taşı yararken", "rows": [
		["Sol tık", "kısa: taşı dinle"],
		["Sol tık", "basılı tut, bırak: vur"],
		["{a} {d}", "taşı çevir"],
		["1 - 8", "alet seç"],
		["{r}", "taşı kenara koy, sıradaki gelsin"],
		["{q}", "kalk"]]},
	{"id": "clean", "title": "Kristali çıkarırken", "rows": [
		["Sol tık", "basılı tut, fırçala"],
		["{w} {a} {s} {d}", "taşı çevir"],
		["4", "kıskaç: kristali tut, yukarı çek"],
		["Boşluk", "kristale su sık"],
		["{e}", "kristali tepsiye koy"]]},
	{"id": "drone", "title": "Dronu uçururken", "rows": [
		["{w} {a} {s} {d}", "uç"],
		["Fare", "yönünü çevir"],
		["{space} {c}", "yüksel, alçal"],
		["{shift}", "hızlan"],
		["Sağ tık", "taşları tara"],
		["Sol tık", "basılı tut, taşı al"],
		["{m}", "haritayı aç"],
		["{v}", "dronun gözünden bak"],
		["{q}", "eve dön"]]},
	{"id": "all", "title": "Her yerde", "rows": [
		["{tab}", "tableti çıkar, kaldır"],
		["Esc", "mola ver, sayfayı kapat"],
		["F11", "tam ekran"]]},
]


static func group(id: String) -> Dictionary:
	for g: Dictionary in GROUPS:
		if g["id"] == id:
			return g
	return {}


## The caps of "{w} {a}": a small box for each key, "Sol tık" and "1 - 8" are one.
static func caps(keys: String, size := 15.0, tint := UiKit.INK) -> HBoxContainer:
	var row := UiKit.row(4)
	for s: String in (keys.split(" ") if "{" in keys else PackedStringArray([keys])):
		var cap := UiKit.key(KeyMap.own_keys(s), size, tint)
		cap.set_meta("press", s)
		row.add_child(cap)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


## Whether the key a cap stands for is down right now.
static func is_down(s: String) -> bool:
	if KeyMap.SHORT.has(s):
		return Input.is_action_pressed(KeyMap.SHORT[s])
	match s:
		"Sol tık":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		"Sağ tık":
			return Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		"Boşluk":
			return Input.is_physical_key_pressed(KEY_SPACE)
	return s.length() == 1 and s.is_valid_int() and Input.is_physical_key_pressed((KEY_0 + s.to_int()) as Key)


## The caps under `root` whose keys are held light up, the others go out.
static func light(root: Control) -> void:
	for cap: PanelContainer in root.find_children("*", "PanelContainer", true, false):
		if not cap.has_meta("press"):
			continue
		var on := is_down(cap.get_meta("press"))
		if on == bool(cap.get_meta("lit", false)):
			continue
		cap.set_meta("lit", on)
		if on:
			cap.set_meta("dark", cap.get_theme_stylebox("panel"))
			cap.add_theme_stylebox_override("panel", UiKit.lit_cap())
		else:
			cap.add_theme_stylebox_override("panel", cap.get_meta("dark"))
