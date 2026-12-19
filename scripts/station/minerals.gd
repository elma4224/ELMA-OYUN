class_name Minerals
extends RefCounted
## Natural stone system: 8 minerals in 4 archetypes (data, odds, rarity). Each
## stone's look is its Blender model (assets/models/minerals, Paket 1):
##   CLUSTER  crystal prisms on a small matte host rock (quartz, amethyst, citrine)
##   CHUNK    raw fractured lump (rose quartz, lapis with fine gold flecks)
##   MATRIX   dark host rock with blunt flat-topped crystals (ruby)
##   NODULE   rounded waxy nodule or botryoidal bubbles (turquoise, malachite)
## Crystal faces are glossy (roughness ~0.2, specular 0.7); host rock is matte.

enum Archetype { CLUSTER, CHUNK, MATRIX, NODULE }

const HOST_ROCK := Color("7d7a74")     # small matte rock socket under clusters
const MATRIX_ROCK := Color("4f5258")   # dark grey host rock for garnet

## Weight = chance when a geode is cracked (relative to the sum, 100).
const DATA := {
	&"quartz": {"tr": "Beyaz Kuvars", "en": "White Quartz", "archetype": Archetype.CLUSTER,
		"base": Color("d9dcd8"), "tip": Color("f7f8f5"), "rough": 0.2, "glow": 0.04,
		"count": [7, 9], "slender": 0.17, "weight": 30},
	&"amethyst": {"tr": "Ametist", "en": "Amethyst", "archetype": Archetype.CLUSTER,
		"base": Color("4a2a78"), "tip": Color("a77fdc"), "rough": 0.22, "glow": 0.05,
		"count": [7, 9], "slender": 0.24, "weight": 18},
	&"citrine": {"tr": "Sitrin", "en": "Citrine", "archetype": Archetype.CLUSTER,
		"base": Color("a8591c"), "tip": Color("f2b545"), "rough": 0.22, "glow": 0.05,
		"count": [6, 8], "slender": 0.3, "weight": 14},
	&"rose_quartz": {"tr": "Pembe Kuvars", "en": "Rose Quartz", "archetype": Archetype.CHUNK,
		"base": Color("d98a9c"), "tip": Color("efb6c3"), "rough": 0.24, "glow": 0.03,
		"pattern": "cloud", "weight": 14},
	&"turquoise": {"tr": "Turkuaz", "en": "Turquoise", "archetype": Archetype.NODULE,
		"base": Color("3fa9a3"), "tip": Color("6cc9bf"), "rough": 0.5, "glow": 0.0,
		"pattern": "veins", "weight": 9},
	&"malachite": {"tr": "Malahit", "en": "Malachite", "archetype": Archetype.NODULE,
		"base": Color("1d5a3c"), "tip": Color("3fa36b"), "rough": 0.6, "glow": 0.0,
		"pattern": "bands", "weight": 7},
	&"lapis": {"tr": "Lapis Lazuli", "en": "Lapis Lazuli", "archetype": Archetype.CHUNK,
		"base": Color("22398a"), "tip": Color("3553a8"), "rough": 0.35, "glow": 0.0,
		"pattern": "pyrite", "weight": 5},
	&"ruby": {"tr": "Ham Yakut", "en": "Raw Ruby", "archetype": Archetype.MATRIX,
		"base": Color("7a0f22"), "tip": Color("c4223d"), "rough": 0.18, "glow": 0.04,
		"weight": 3},
}

## Main tone of each stone: the faint glow that leaks through the second crack.
const HINT := {
	&"quartz": Color("d9dcd8"),
	&"amethyst": Color("a77fdc"),
	&"citrine": Color("f2b545"),
	&"rose_quartz": Color("e3a0b0"),
	&"turquoise": Color("5fc2b9"),
	&"malachite": Color("3fa36b"),
	&"lapis": Color("3553a8"),
	&"ruby": Color("c4223d"),
}



static func ids() -> Array:
	return DATA.keys()


static func hint_color(id: StringName) -> Color:
	return HINT[id]


static func info(id: StringName) -> Dictionary:
	return DATA[id]


## Stable rarity tier for code and signals: common, uncommon, rare, very_rare.
static func rarity_tier(id: StringName) -> String:
	var w: int = DATA[id]["weight"]
	if w >= 15:
		return "common"
	if w >= 8:
		return "uncommon"
	if w >= 5:
		return "rare"
	return "very_rare"


## Turkish rarity label for display.
static func rarity(id: StringName) -> String:
	return {"common": "Yaygın", "uncommon": "Sık", "rare": "Nadir", "very_rare": "Çok nadir"}[rarity_tier(id)]


## Weighted random mineral for a freshly cracked geode.
static func roll(rng: RandomNumberGenerator) -> StringName:
	var total := 0
	for id in DATA:
		total += int(DATA[id]["weight"])
	var pick := rng.randi_range(1, total)
	for id in DATA:
		pick -= int(DATA[id]["weight"])
		if pick <= 0:
			return id
	return DATA.keys()[0]


## A whole natural specimen about `size` metres in radius, base at y = 0: the
## mineral's Blender model (assets/models/minerals/<id>.glb, tools/blender/
## build_minerals.py) with its baked crystal / host rock materials.
## `seed_value` is kept for callers; the model is the same for every stone.
static func specimen(id: StringName, size := 0.04, seed_value := 1) -> Node3D:
	var root := Node3D.new()
	root.name = "Specimen_%s" % id
	root.set_meta("mineral", id)
	root.set_meta("seed", seed_value)
	root.add_child(GeodeModels.mineral_stone(id, size))
	return root
