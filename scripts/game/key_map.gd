class_name KeyMap
extends RefCounted
## Which key does what. Keys are physical: they sit in the same place on every
## keyboard, and the name shown is what is printed on that key. The player's
## own choices live in GameSettings ("keys"); everything else asks here.

## action: [its key, a second one that always works too]
const ACTIONS := {
	"move_forward": [KEY_W, KEY_UP],
	"move_back": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"sprint": [KEY_SHIFT],
	"interact": [KEY_E],
	"leave_bench": [KEY_Q],
	"put_aside": [KEY_R],
	"notebook": [KEY_J],
	"view": [KEY_V],
	"drone_up": [KEY_SPACE],
	"drone_down": [KEY_C, KEY_CTRL],
	"scan": [KEY_F],
	"map": [KEY_M],
	"tablet": [KEY_TAB],
	"page_orders": [KEY_P],
	"page_tools": [KEY_L],
	"page_people": [KEY_U],
	"page_words": [KEY_K],
	"page_memories": [KEY_N],
	"page_stones": [KEY_T],
	"page_keys": [KEY_H],
}
const CAPTIONS := {
	"move_forward": "İleri", "move_back": "Geri", "move_left": "Sola", "move_right": "Sağa", "sprint": "Hızlı yürü",
	"interact": "Kullan", "leave_bench": "Kalk", "put_aside": "Taşı kenara koy", "notebook": "Günlük",
	"view": "Bakışı değiştir", "drone_up": "Zıpla, dronda yüksel", "drone_down": "Dron: alçal", "scan": "Dron: tara", "map": "Dron: harita",
	"tablet": "Tableti çıkar", "page_orders": "Siparişler", "page_tools": "Aletler", "page_people": "Uzaylılar", "page_words": "Kelimeler",
	"page_memories": "Anılar", "page_stones": "Taşlar", "page_keys": "Tuşlar",
}
## How the texts call the player's own keys: "{e}" is whatever "interact" lies on.
const SHORT := {
	"{w}": "move_forward", "{a}": "move_left", "{s}": "move_back", "{d}": "move_right", "{shift}": "sprint", "{space}": "drone_up", "{c}": "drone_down",
	"{e}": "interact", "{q}": "leave_bench", "{r}": "put_aside", "{v}": "view", "{f}": "scan", "{m}": "map", "{tab}": "tablet", "{j}": "notebook", "{p}": "page_orders",
	"{l}": "page_tools", "{u}": "page_people", "{k}": "page_words", "{n}": "page_memories", "{t}": "page_stones", "{h}": "page_keys",
}
## Keys with a job of their own: the pages, the tools on the rail, the answers.
const FIXED := [KEY_NONE, KEY_UNKNOWN, KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F11, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_META, KEY_MENU, KEY_PRINT]
## The space bar also strikes at the bench and turns a visitor's page, so only
## this action may have it (on foot it is the jump); an action that would get it in a swap takes one of
## SPARE.
const ONLY := {KEY_SPACE: "drone_up"}
const SPARE := [KEY_G, KEY_B, KEY_Y, KEY_I, KEY_O, KEY_X, KEY_Z, KEY_H, KEY_N, KEY_T, KEY_U, KEY_K, KEY_L, KEY_P, KEY_F, KEY_R]
## Actions that came with a later version: a player who had already put
## something else on that key keeps it, and the new action takes a free one.
const LATER := ["map", "tablet", "page_orders", "page_tools", "page_people", "page_words", "page_memories", "page_stones", "page_keys"]
const NAMES := {
	KEY_SPACE: "Boşluk", KEY_ESCAPE: "Esc", KEY_TAB: "Tab", KEY_CAPSLOCK: "Caps Lock", KEY_BACKSPACE: "Backspace", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down",
	KEY_COMMA: ",", KEY_PERIOD: ".", KEY_MINUS: "-", KEY_SLASH: "/", KEY_BACKSLASH: "\\", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_QUOTEDBL: "\"",
	KEY_QUOTELEFT: "`", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_EQUAL: "=", KEY_LESS: "<", KEY_ASTERISK: "*", KEY_PLUS: "+",
}


static func key_of(action: String) -> int:
	var own: Variant = (GameSettings.get_value("keys") as Dictionary).get(action)
	return int(own) if own is int else int(ACTIONS[action][0])


## What is printed on the action's key: "E", "Shift", "Boşluk".
static func name_of(action: String) -> String:
	return key_name(key_of(action))


static func key_name(key: int) -> String:
	var printed := key
	if DisplayServer.get_name() != "headless":
		printed = DisplayServer.keyboard_get_label_from_physical(key as Key)
		if printed == KEY_NONE:
			printed = key
	return NAMES[printed] if NAMES.has(printed) else OS.get_keycode_string(printed as Key)


## A text with the player's own keys in place of {w}, {e} and the like.
static func own_keys(s: String) -> String:
	if "{" in s:
		for k: String in SHORT:
			s = s.replace(k, name_of(SHORT[k]))
	return s


## "Kullan [E]" with the player's own key.
static func fill(hint: String) -> String:
	return hint.replace("[E]", "[%s]" % name_of("interact")).replace("[Q]", "[%s]" % name_of("leave_bench"))


## Whether `action` may have this key.
static func allows(action: String, key: int) -> bool:
	return not key in FIXED and ONLY.get(key, action) == action


## Puts the bindings into the input map. A settings file somebody spoilt by
## hand (unknown names, one key twice) falls back to the usual keys.
static func apply() -> void:
	var own: Dictionary = GameSettings.get_value("keys")
	for a: String in LATER:
		if not own.has(a) and own.values().has(ACTIONS[a][0]):
			var moved := own.duplicate()
			moved[a] = _spare(KEY_NONE)
			own = moved
			GameSettings.set_value("keys", own)
	var seen := {}
	for a: String in ACTIONS:
		seen[key_of(a)] = true
	if seen.size() < ACTIONS.size() or own.keys().any(func(a: Variant) -> bool: return not ACTIONS.has(a) or not own[a] is int or not allows(a, own[a])):
		GameSettings.set_value("keys", {})
	for a: String in ACTIONS:
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a)
		for k: int in [key_of(a)] + (ACTIONS[a] as Array).slice(1):
			var ev := InputEventKey.new()
			ev.physical_keycode = k as Key
			InputMap.action_add_event(a, ev)


## Gives `action` a new key. If another action has it, the two change places
## and the answer names that action; "" when nobody had it.
static func choose(action: String, key: int) -> String:
	var own := (GameSettings.get_value("keys") as Dictionary).duplicate()
	var before := key_of(action)
	var other := ""
	for a: String in ACTIONS:
		if a != action and key_of(a) == key:
			other = a
			own[a] = before if allows(a, before) else _spare(key)
	own[action] = key
	for a: String in ACTIONS:
		if own.get(a) == ACTIONS[a][0]:
			own.erase(a)
	GameSettings.set_value("keys", own)
	apply()
	return other


## The first key of SPARE that nobody has (`taken` is about to be given away).
static func _spare(taken: int) -> int:
	for k: int in SPARE:
		if k != taken and not ACTIONS.keys().any(func(a: String) -> bool: return key_of(a) == k):
			return k
	return KEY_INSERT


static func reset() -> void:
	GameSettings.set_value("keys", {})
	apply()


static func is_usual() -> bool:
	return (GameSettings.get_value("keys") as Dictionary).is_empty()
