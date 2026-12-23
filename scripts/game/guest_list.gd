class_name GuestList
extends RefCounted
## The long list a visitor leaves behind now and then: four to six kinds of
## stone. They go into the crate by the airlock whenever one is there. All of it
## in time brings a good sum and a present (GiftData). When the time runs out
## the visitor pays what lies in the crate like any sale; nothing else happens.
## A line is {mineral, count, have, quality}; broken pieces are never taken.

const TIME := 5400.0                   # seconds of play a list stays open
const GAP := Vector2(1000, 1700)       # until somebody may leave the next one
const PAY_MULT := 1.75
const PART := 0.5                      # of a kind it asks for half of what the work brings in that time
const MOST := 5                        # of one kind
const NOTES := {
	"zib": ["Uzun yol var, sandık boş gitmesin.", "Pazar kuruluyor, tezgâhım dolu dursun.", "Alıcılar benden önce sıraya girmiş.", "Bu sefer yüküm hafif, yer var."],
	"zub": ["Yeni kapının eşiğine dizilecek.", "Duvarın bir sırası bu kadar tutuyor.", "Çıraklar bunlarla öğrenecek.", "Ustabaşı saydı, ben yazdım."],
	"zab": ["Eski bir listede bunlar yazıyordu.", "Her harfe bir taş koyuyoruz.", "Çocuklar taşların adını soruyor.", "Rafın bir gözü boş kaldı."],
}


## A list somebody could leave now, or {} while too few kinds come in.
static func make(state: GameState, who: String, rng: RandomNumberGenerator) -> Dictionary:
	var hours := maxf(state.play_time / 3600.0, 0.5)
	var pace := clampf(float(state.stats["cracked"]) / hours, 12.0, 40.0)          # whoever works slowly is asked for less
	var level := state.trust_level(who)
	var share := state.stone_share("", true)
	var odds := {}
	var counts := {}
	for m: StringName in share:
		var n := roundi(float(share[m]) * pace * TIME / 3600.0 * PART * rng.randf_range(0.85, 1.2))
		if n >= 1:
			counts[m] = mini(n, MOST)
			odds[m] = sqrt(float(share[m]))
	if odds.size() < 4:
		return {}
	var lines := []
	var worth := 0.0
	for i in mini(4 + (1 if level >= 2 else 0) + (1 if level >= 4 else 0), odds.size()):
		var m := GeodeBench.roll_pool(odds, rng)
		odds.erase(m)
		var clean := rng.randf() < 0.25
		lines.append({"mineral": String(m), "count": int(counts[m]), "have": 0, "quality": "temiz" if clean else ""})
		worth += int(Economy.PRICE[m]) * int(counts[m]) * (1.1 if clean else 1.0)
	lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(Economy.PRICE[StringName(a["mineral"])]) < int(Economy.PRICE[StringName(b["mineral"])]))
	var notes: Array = NOTES[who]
	return {"who": who, "lines": lines, "until": state.play_time + TIME, "pay": roundi(worth * PAY_MULT / 5.0) * 5, "worth": 0,
		"gift": GiftData.next_for(who, state.gifts), "note": notes[rng.randi_range(0, notes.size() - 1)]}


static func fits(stone: Dictionary, line: Dictionary) -> bool:
	if String(stone["mineral"]) != String(line["mineral"]) or stone["quality"] == "kirik":
		return false
	return line["quality"] != "temiz" or stone["quality"] != "catlak"


static func full(line: Dictionary) -> bool:
	return int(line["have"]) >= int(line["count"])


## How many stones lie in the crate, and how many the list asks for.
static func filled(l: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	for line: Dictionary in l.get("lines", []):
		out += Vector2i(int(line["have"]), int(line["count"]))
	return out


static func from_dict(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	var lines := []
	for x: Dictionary in d["lines"]:
		lines.append({"mineral": String(x["mineral"]), "count": int(x["count"]), "have": int(x["have"]), "quality": String(x["quality"])})
	return {"who": String(d["who"]), "lines": lines, "until": float(d["until"]), "pay": int(d["pay"]), "worth": int(d["worth"]),
		"gift": String(d["gift"]), "note": String(d["note"])}
