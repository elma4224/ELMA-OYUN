class_name Economy
extends RefCounted
## What a stone is worth (in zerre, the visitors' crystal money) and how the
## market moves: every sold stone makes its kind a little cheaper, time makes
## it dear again.

const PRICE := {
	&"quartz": 6, &"agate": 9, &"pyrite": 10, &"amethyst": 11, &"citrine": 14, &"rose_quartz": 14,
	&"selenite": 17, &"fluorite": 19, &"turquoise": 22, &"malachite": 28, &"olivine": 32,
	&"lapis": 40, &"tourmaline": 48, &"bismuth": 52, &"opal": 62,
	&"ruby": 78, &"crocoite": 86, &"emerald": 104, &"diamond": 160, &"zuvanite": 240,
}
const QUALITY_MULT := {"kusursuz": 1.2, "temiz": 1.0, "catlak": 0.75, "kirik": 0.25}
const QUALITY_NAME := {"kusursuz": "Kusursuz", "temiz": "Temiz", "catlak": "Çatlak", "kirik": "Kırık"}
const DIRTY_MULT := 0.6                # of a stone nobody has cleaned
const POLISH_MULT := 1.35
const SOLD_DROP := 0.05                # demand lost per stone sold
const DEMAND_MIN := 0.55
const DEMAND_BACK := 0.05              # demand won back per minute


## Price of a stone {mineral, quality, grams, polished, clean} at `demand` (0.55 - 1).
static func value(stone: Dictionary, demand := 1.0) -> int:
	var v := float(PRICE.get(StringName(stone["mineral"]), 1))
	v *= float(QUALITY_MULT.get(stone.get("quality", "temiz"), 1.0))
	v *= size_mult(int(stone.get("grams", 100)))
	v *= lerpf(DIRTY_MULT, 1.0, clampf(float(stone.get("clean", 1.0)), 0.0, 1.0))
	if stone.get("polished", false):
		v *= POLISH_MULT
	return maxi(1, roundi(v * demand))


## 60 g -> 0.8, 100 g -> 1.0, 180 g -> 1.4.
static func size_mult(grams: int) -> float:
	return clampf(1.0 + (grams - 100) * 0.005, 0.7, 1.5)
