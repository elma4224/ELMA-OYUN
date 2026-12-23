class_name DroneData
extends RefCounted
## The collecting drones: the parts that are bought and mounted by hand, what
## each one changes, and what can break. Pure tables; GameState keeps the
## drones, the belt and the repair stand read their numbers here.

## Parts for sale. `card` opens it at the terminal, `where` is the place it is
## mounted (an older part there comes off). `mesh` as in assets/models/drone.
const PARTS := {
	"wide_eye": {"name": "Geniş göz", "text": "Tarayıcı daha uzağı görür, taşlar daha uzun parlar.", "price": 45, "card": "strong_beam", "where": "eye", "mesh": "EyeWide"},
	"dust_caps": {"name": "Toz süzgeci", "text": "Motorların önüne takılır. Dron yarı yarıya az arızalanır.", "price": 55, "card": "dust", "where": "jet_front", "mesh": "JetGuard"},
	"big_cage": {"name": "Uzun sepet", "text": "Bir seferde üç yerine beş taş taşır.", "price": 75, "card": "deep_bin", "where": "cage", "mesh": "CageLong"},
	"long_cell": {"name": "Uzun pil", "text": "Dron dışarıda neredeyse iki kat uzun kalır.", "price": 75, "card": "far_map", "where": "cell", "mesh": "CellBig"},
	"pilot": {"name": "Otopilot kartı", "text": "Takıp bilgisayardan yükleyince dron kendi başına taş toplar. Kutudaki son iki yeri sana bırakır.", "price": 190, "card": "drone_bay", "where": "bay", "mesh": "PilotCard"},
	"strong_jets": {"name": "Güçlü motor", "text": "Dron daha hızlı uçar, yükü pek hissetmez.", "price": 120, "card": "drone_two", "where": "jet_body", "mesh": "JetStrong"},
	"near_eye": {"name": "Yakın göz", "text": "Otonom dron bununla anı taşlarını da tanır.", "price": 120, "card": "careful_drone", "where": "chin", "mesh": "DroneSecondEye"},
}
## Order in lists.
const SHELF := ["wide_eye", "dust_caps", "big_cage", "long_cell", "pilot", "strong_jets", "near_eye"]

## What can break. `sign` is what the player notices, `part` the thing to look
## at, `name` how the booklet calls it.
const FAULTS := {
	"jet": {"name": "Tıkanmış motor", "sign": "Bir yana çekiyor, yavaş gidiyor.", "part": "Motor"},
	"cell": {"name": "Kirli pil ucu", "sign": "Pil çabuk bitiyor.", "part": "Pil"},
	"cable": {"name": "Çıkmış kablo", "sign": "Tarayıcı çalışmıyor.", "part": "Kablo kutusu"},
	"claw": {"name": "Sıkışmış kıskaç", "sign": "Kollar taşı zor tutuyor.", "part": "Kollar"},
	"lens": {"name": "Kirli mercek", "sign": "Görüntü bulanık.", "part": "Göz"},
}

## Pieces a new drone is built from, in the order the booklet asks for them.
const KIT := ["cage", "jet_bl", "jet_br", "jet_fl", "jet_fr", "arm_l", "arm_r", "eye", "cell"]

const WEAR_FLYING := 1.0 / 520.0        # share of a breakdown per second in the air
const WEAR_BUMP := 0.05                 # a hard knock against a rock
const WEAR_TRIP := 0.075                # a trip of its own
const CHARGE_TIME := 34.0               # seconds on the stand from empty to full
const CHARGE_COST := 0.03               # share of the ship's energy a full charge takes
## What a part takes off the trip of a drone that flies on its own.
const TRIP := {"big_cage": 0.85, "strong_jets": 0.85, "wide_eye": 0.92, "long_cell": 0.94}
const NAMES := ["Birinci dron", "İkinci dron", "Üçüncü dron"]


static func info(part: String) -> Dictionary:
	return PARTS[part]


## What a drone with these parts can do.
static func numbers(parts: Array, fault := "") -> Dictionary:
	var n := {
		"cage": 5 if "big_cage" in parts else 3,             # stones per flight
		"battery": 260.0 if "long_cell" in parts else 150.0,  # seconds of quiet flying
		"speed": 11.5 if "strong_jets" in parts else 8.5,    # m/s
		"heavy": 0.03 if "strong_jets" in parts else 0.08,   # speed lost per stone on board
		"scan": 62.0 if "wide_eye" in parts else 36.0,       # metres the scanner reaches
		"shown": 5.0 if "wide_eye" in parts else 3.6,        # seconds the stones stay lit
		"wear": 0.5 if "dust_caps" in parts else 1.0,
		"grab": 0.8,                                         # seconds the arms need
		"pull": 0.0,                                         # sideways drift of a choked jet
	}
	match fault:
		"jet":
			n["speed"] *= 0.62
			n["pull"] = 1.0
		"cell":
			n["battery"] *= 0.45
		"cable":
			n["scan"] = 0.0
		"claw":
			n["grab"] = 2.6
	return n


## How much of a trip is left of the usual one for a drone that flies on its own.
static func trip_share(parts: Array) -> float:
	var k := 1.0
	for p: String in TRIP:
		if p in parts:
			k *= float(TRIP[p])
	return k


## A drone ready to fly; `kit` true: a box of pieces that waits to be built.
static func fresh(kit := false) -> Dictionary:
	return {"parts": [], "auto": false, "wear": 0.0, "fault": "", "last": "", "cell": 1.0, "trip": 0.0, "of": 0.0, "missing": KIT.duplicate() if kit else []}


## A saved drone back from JSON.
static func from_dict(d: Dictionary) -> Dictionary:
	var out := fresh()
	for k in ["parts", "missing"]:
		out[k] = (d.get(k, []) as Array).map(func(v: Variant) -> String: return String(v))
	out["parts"] = out["parts"].filter(func(p: String) -> bool: return PARTS.has(p))
	out["missing"] = out["missing"].filter(func(p: String) -> bool: return p in KIT)
	out["auto"] = bool(d.get("auto", false))
	for k in ["fault", "last"]:
		out[k] = String(d.get(k, "")) if FAULTS.has(String(d.get(k, ""))) else ""
	for k in ["wear", "cell", "trip", "of"]:
		out[k] = float(d.get(k, out[k]))
	return out
