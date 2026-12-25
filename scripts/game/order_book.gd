class_name OrderBook
extends RefCounted
## Orders from the visitors. An order asks for a few stones, pays more than the
## terminal and has no deadline; a time bonus is there for whoever hurries.
## A want is {mineral, count, quality, polished, grams}: quality "" means any,
## grams 0 means any weight.

const PAY_MULT := 1.55
const BONUS_SHARE := 0.35
const AN_HOUR := 22.0                  # stones an hour of work brings: nobody asks for more of a kind than that holds
## What they write under an order; the special ones only with that wish.
const NOTES := {
	"zib": {"": ["Yolluk için.", "Bir düğün var, sorma kimin.", "Rengi tutarsa öderim.", "Pazarda bunu soruyorlar.", "Üç durak ötede birine söz verdim.", "Pelerinime dikeceğim. Gülme."],
		"grams": ["Avucu doldursun."], "polished": ["Işıkta göz alsın."], "quality": ["Alıcısı kılı kırk yarıyor."]},
	"zub": {"": ["Kapı eşiğine konacak.", "Duvar örüyoruz.", "Eski ustam böylesini isterdi.", "Ocağın üstüne.", "Masanın kısa ayağına."],
		"grams": ["Ağır olsun, rüzgâr uçurmasın."], "polished": ["Su tutmasın diye parlak olsun."], "quality": ["Üstüne yük binecek, çatlak olmasın."]},
	"zab": {"": ["Kayıt için.", "Bunun sesi farklı.", "Listede eksik.", "Rengini bir kelimeye benzettim.", "Adını sordum, söylemediler."],
		"grams": ["Üstüne yazı sığmalı."], "polished": ["Okurken yüzüm görünsün."], "quality": ["Küçük olabilir ama temiz olsun."]},
}


static func make(state: GameState, rng: RandomNumberGenerator) -> Dictionary:
	var who: String = GameState.VISITORS[rng.randi_range(0, 2)]
	# only stones the player can already meet
	var pool := state.stone_share()
	var level := state.trust_level(who)
	var kinds := 1 + (1 if rng.randf() < 0.25 + 0.15 * level else 0)
	var wants := []
	var worth := 0.0
	for k in kinds:
		var m := _pick(pool, rng)
		if m == &"":
			break
		var most := clampi(roundi(float(pool[m]) * AN_HOUR), 1, 3)
		pool.erase(m)
		var price: int = Economy.PRICE[m]
		var n := clampi(roundi(rng.randf_range(34.0, 70.0) / price), 1, most)
		var w := {"mineral": String(m), "count": n, "quality": "", "polished": false, "grams": 0}
		if rng.randf() < 0.3:
			w["quality"] = "kusursuz" if rng.randf() < 0.35 else "temiz"
		if state.has_tool("polisher") and rng.randf() < 0.4:
			w["polished"] = true
		if state.has_tool("scale") and rng.randf() < 0.45:
			w["grams"] = [90, 110, 130][rng.randi_range(0, 2)]
		_keep_it_fair(w)
		wants.append(w)
		worth += price * n * _wish_mult(w)
	var pay := roundi(worth * PAY_MULT * (1.0 + 0.05 * level))
	return {"id": 0, "who": who, "wants": wants, "pay": pay, "bonus": maxi(2, roundi(pay * BONUS_SHARE)),
		"bonus_until": state.play_time + rng.randf_range(900.0, 1500.0), "note": _note(state, who, wants, rng)}


## The first order of all is an easy one: a stone or two of the kind the player
## has most of, from whoever has just been here.
static func first(state: GameState) -> Dictionary:
	var have := {}
	for s: Dictionary in state.stones:
		if (GeodeBench.SHELLS["standart_gri"]["pool"] as Dictionary).has(StringName(s["mineral"])) and not s["quality"] in ["catlak", "kirik"]:
			have[s["mineral"]] = int(have.get(s["mineral"], 0)) + 1
	var m := "quartz"
	for id: String in have:
		if int(have[id]) > int(have.get(m, 0)):
			m = id
	var who: String = VisitData.SCENES["kapida"]["who"][0]
	var n := 2 if int(have.get(m, 0)) > 1 else 1
	var pay := roundi(int(Economy.PRICE[StringName(m)]) * n * PAY_MULT)
	return {"id": 0, "who": who, "wants": [{"mineral": m, "count": n, "quality": "", "polished": false, "grams": 0}], "pay": pay, "bonus": maxi(2, roundi(pay * BONUS_SHARE)),
		"bonus_until": state.play_time + 1200.0, "note": NOTES[who][""][0]}


## A line that suits the wishes and is not on the board already.
static func _note(state: GameState, who: String, wants: Array, rng: RandomNumberGenerator) -> String:
	var lines: Dictionary = NOTES[who]
	var pool: Array = lines[""].duplicate()
	for w: Dictionary in wants:
		for wish: String in ["quality", "polished", "grams"]:
			if w[wish]:
				for i in 3:                    # a special line fits better than a plain one
					pool.append_array(lines[wish])
	var free := pool.filter(func(t: String) -> bool: return not state.orders.any(func(o: Dictionary) -> bool: return o["note"] == t))
	return free[rng.randi_range(0, free.size() - 1)]


## Two wishes at most, and only one when several stones have to match it.
static func _keep_it_fair(w: Dictionary) -> void:
	var most := 1 if int(w["count"]) >= 3 else 2
	for wish: Array in [["grams", 0], ["quality", ""], ["polished", false]]:
		if [w["quality"] != "", w["polished"], int(w["grams"]) > 0].count(true) > most:
			w[wish[0]] = wish[1]


static func _wish_mult(w: Dictionary) -> float:
	var m := 1.0
	if w["quality"] != "":
		m *= 1.35 if w["quality"] == "kusursuz" else 1.1
	if w["polished"]:
		m *= Economy.POLISH_MULT
	if int(w["grams"]) > 0:
		m *= 1.0 + (int(w["grams"]) - 70) * 0.004
	return m


static func _pick(pool: Dictionary, rng: RandomNumberGenerator) -> StringName:
	return &"" if pool.is_empty() else GeodeBench.roll_pool(pool, rng)


static func fits(stone: Dictionary, want: Dictionary) -> bool:
	if String(stone["mineral"]) != String(want["mineral"]):
		return false
	if want["polished"] and not stone["polished"]:
		return false
	if int(stone["grams"]) < int(want["grams"]):
		return false
	match String(want["quality"]):
		"kusursuz":
			return stone["quality"] == "kusursuz"
		"temiz":
			return not stone["quality"] in ["catlak", "kirik"]
	return true


## "2 Ametist, 1 Lapis Lazuli"
static func summary(o: Dictionary) -> String:
	return ", ".join((o["wants"] as Array).map(func(w: Dictionary) -> String:
		return "%d %s" % [int(w["count"]), Minerals.info(StringName(w["mineral"]))["tr"]]))


## The extra wishes of one want, in words: "parlatılmış, en az 110 gr".
static func wishes(w: Dictionary) -> String:
	var out := []
	if w["quality"] == "kusursuz":
		out.append("kusursuz")
	elif w["quality"] == "temiz":
		out.append("çatlaksız")
	if w["polished"]:
		out.append("parlatılmış")
	if int(w["grams"]) > 0:
		out.append("en az %d gr" % int(w["grams"]))
	return ", ".join(out)


static func from_dict(d: Dictionary) -> Dictionary:
	var wants := []
	for w in d["wants"]:
		wants.append({"mineral": String(w["mineral"]), "count": int(w["count"]), "quality": String(w["quality"]), "polished": bool(w["polished"]), "grams": int(w["grams"])})
	return {"id": int(d["id"]), "who": String(d["who"]), "wants": wants, "pay": int(d["pay"]), "bonus": int(d["bonus"]),
		"bonus_until": float(d["bonus_until"]), "note": String(d["note"])}
