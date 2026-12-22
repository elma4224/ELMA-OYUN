class_name OrderBook
extends RefCounted
## Orders from the visitors. An order asks for a few stones, pays more than the
## terminal and has no deadline; a time bonus is there for whoever hurries.
## A want is {mineral, count, quality, polished, grams}: quality "" means any,
## grams 0 means any weight.

const PAY_MULT := 1.55
const BONUS_SHARE := 0.35
const NOTES := {
	"zib": ["Yolluk için.", "Bir düğün var, sorma kimin.", "Rengi tutarsa öderim.", "Pazarda bunu soruyorlar."],
	"zub": ["Kapı eşiğine konacak.", "Ağır olsun, rüzgâr almasın.", "Duvar örüyoruz.", "Eski ustam böylesini isterdi."],
	"zab": ["Kayıt için.", "Bunun sesi farklı.", "Listede eksik.", "Küçük olabilir ama temiz olsun."],
}


static func make(state: GameState, rng: RandomNumberGenerator) -> Dictionary:
	var who: String = GameState.VISITORS[rng.randi_range(0, 2)]
	# only stones the player can already meet
	var pool := {}
	var shells := state.shell_weights()
	for sh in shells:
		for m in GeodeBench.SHELLS[sh]["pool"]:
			pool[m] = float(pool.get(m, 0.0)) + shells[sh] * float(GeodeBench.SHELLS[sh]["pool"][m])
	var level := state.trust_level(who)
	var kinds := 1 + (1 if rng.randf() < 0.25 + 0.15 * level else 0)
	var wants := []
	var worth := 0.0
	for k in kinds:
		var m := _pick(pool, rng)
		if m == &"":
			break
		pool.erase(m)
		var price: int = Economy.PRICE[m]
		var n := clampi(roundi(rng.randf_range(34.0, 70.0) / price), 1, 4)
		var w := {"mineral": String(m), "count": n, "quality": "", "polished": false, "grams": 0}
		var mult := 1.0
		if rng.randf() < 0.3:
			w["quality"] = "kusursuz" if rng.randf() < 0.35 else "temiz"
			mult *= 1.35 if w["quality"] == "kusursuz" else 1.1
		if state.has_tool("polisher") and rng.randf() < 0.4:
			w["polished"] = true
			mult *= Economy.POLISH_MULT
		if state.has_tool("scale") and rng.randf() < 0.45:
			w["grams"] = [90, 110, 130][rng.randi_range(0, 2)]
			mult *= 1.0 + (w["grams"] - 70) * 0.004
		wants.append(w)
		worth += price * n * mult
	var pay := roundi(worth * PAY_MULT * (1.0 + 0.05 * level))
	return {"id": 0, "who": who, "wants": wants, "pay": pay, "bonus": maxi(2, roundi(pay * BONUS_SHARE)),
		"bonus_until": state.play_time + rng.randf_range(240.0, 480.0), "note": (NOTES[who] as Array)[rng.randi_range(0, NOTES[who].size() - 1)]}


static func _pick(pool: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0.0
	for m in pool:
		total += pool[m]
	var p := rng.randf() * total
	for m in pool:
		p -= pool[m]
		if p <= 0.0:
			return m
	return pool.keys()[0] if not pool.is_empty() else &""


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
			return stone["quality"] != "catlak"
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
