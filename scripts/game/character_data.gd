class_name CharacterData
extends RefCounted
## What the player looks like. One person is left on the Eklips, and that is
## the player: one of four heads, the colours of the suit, and a name they type
## themselves. None of it changes a number in the game.

## The heads (assets/models/people/head_<id>.glb). The ids are never shown.
const LOOKS := ["deniz", "emre", "asya", "kemal"]
## Cloth, painted parts and gloves of the suit; the plates stay cream.
const SUITS := {
	"lacivert": {"name": "Lacivert", "suit": Color("46566e"), "accent": Color("c9622f"), "glove": Color("39414f")},
	"grafit": {"name": "Grafit", "suit": Color("3d4753"), "accent": Color("4d8c88"), "glove": Color("39414f")},
	"toprak": {"name": "Toprak", "suit": Color("6a5648"), "accent": Color("d29a35"), "glove": Color("3d3531")},
	"zeytin": {"name": "Zeytin", "suit": Color("58674f"), "accent": Color("a8432f"), "glove": Color("3b3f38")},
	"bordo": {"name": "Bordo", "suit": Color("6e4144"), "accent": Color("d6a25c"), "glove": Color("3d3335")},
	"duman": {"name": "Duman", "suit": Color("7f8a92"), "accent": Color("35597c"), "glove": Color("3a424c")},
}
const PLATE := Color("e9dfcb")
## The suit each head comes in until the player picks another.
const FIRST := {"deniz": "lacivert", "emre": "grafit", "asya": "toprak", "kemal": "zeytin"}
const NAME_MAX := 14
const NO_NAME := "Usta"                  # what the visitors say to somebody who gave no name

## Saves from when eight people stood to choose from: who looks most like them.
const OLD := {"defne": "deniz", "mira": "asya", "leyla": "asya", "kaan": "emre", "teo": "kemal", "emir": "emre", "baran": "kemal"}


static func look(who: String, suit := "") -> Dictionary:
	var w := who if who in LOOKS else String(OLD.get(who, LOOKS[0]))
	return {"who": w, "suit": suit if SUITS.has(suit) else String(FIRST[w])}


## What PlayerBody.dress() and the hands put on.
static func colours(p_look: Dictionary) -> Dictionary:
	var l := look(String(p_look.get("who", "")), String(p_look.get("suit", "")))
	var s: Dictionary = SUITS[l["suit"]]
	return {"who": l["who"], "suit": s["suit"], "accent": s["accent"], "glove": s["glove"], "plate": PLATE}


## A typed name without the spaces round it, never too long, never with
## characters the print does not have.
static func clean_name(typed: String) -> String:
	var out := ""
	for c in typed.strip_edges().left(NAME_MAX):
		if c == " " or c == "-" or c == "'" or c == "." or c.to_upper() != c.to_lower() or c.is_valid_int():
			out += c
	return out.strip_edges()
