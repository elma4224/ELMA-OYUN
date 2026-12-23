class_name Minerals
extends RefCounted
## The twenty crystals: how rare each is, how it behaves at the bench and what
## the notebook says about it. Their looks are Blender models
## (assets/models/minerals, tools/blender/build_minerals.py and build_gems.py);
## each file also holds the crystal's broken twin (model_of).
##
##   tier     0 common .. 3 very rare
##   tone     its main colour: the glow that leaks through the second crack
##   hard     how far a slipping tool gets before it costs something (1: quartz)
##   grip     how tightly the rock holds it: digging close to it is that much slower
##   dirt     how stubborn the dirt on it is
##   brittle  how much a wrong blow or an early pull hurts it
##   note     the player's own line in the notebook

const DATA := {
	&"quartz": {"tr": "Beyaz Kuvars", "tier": 0, "tone": Color("d9dcd8"), "hard": 1.0, "grip": 1.0, "dirt": 1.0, "brittle": 1.0,
		"note": "Nereye baksam bu var. Elim buna alışsın."},
	&"agate": {"tr": "Akik", "tier": 0, "tone": Color("c2703a"), "hard": 1.2, "grip": 1.15, "dirt": 0.8, "brittle": 0.7,
		"note": "Dışı patates gibi, içi halka halka."},
	&"pyrite": {"tr": "Pirit", "tier": 0, "tone": Color("cbb06c"), "hard": 0.9, "grip": 1.2, "dirt": 0.7, "brittle": 0.9,
		"note": "Altın sandım. Demirmiş."},
	&"amethyst": {"tr": "Ametist", "tier": 0, "tone": Color("a77fdc"), "hard": 1.0, "grip": 1.05, "dirt": 1.1, "brittle": 1.0,
		"note": "Uçların arası hep toprak. Fırçayı araya sokmak gerekiyor."},
	&"citrine": {"tr": "Sitrin", "tier": 0, "tone": Color("f2b545"), "hard": 1.0, "grip": 1.05, "dirt": 1.0, "brittle": 1.0,
		"note": "Bal rengi. Işığa tutunca belli oluyor."},
	&"rose_quartz": {"tr": "Pembe Kuvars", "tier": 0, "tone": Color("e3a0b0"), "hard": 1.0, "grip": 1.1, "dirt": 0.9, "brittle": 0.75,
		"note": "Tek parça geliyor, kolay çatlamıyor."},
	&"selenite": {"tr": "Selenit", "tier": 1, "tone": Color("e6e2d8"), "hard": 0.5, "grip": 1.0, "dirt": 1.3, "brittle": 1.6,
		"note": "Tırnağım bile çiziyor. Eldivenle tutuyorum."},
	&"fluorite": {"tr": "Florit", "tier": 1, "tone": Color("7f86b8"), "hard": 0.65, "grip": 1.2, "dirt": 1.1, "brittle": 1.4,
		"note": "Küpler düz yerinden ayrılıveriyor. Çekici hafif tutuyorum."},
	&"turquoise": {"tr": "Turkuaz", "tier": 1, "tone": Color("5fc2b9"), "hard": 0.8, "grip": 1.3, "dirt": 1.2, "brittle": 1.0,
		"note": "Kayaya yapışmış gibi. Kenarını uzun uzun kazıdım."},
	&"malachite": {"tr": "Malahit", "tier": 1, "tone": Color("3fa36b"), "hard": 0.6, "grip": 1.3, "dirt": 1.5, "brittle": 1.1,
		"note": "Boğumların arasında hep çamur kalıyor."},
	&"olivine": {"tr": "Olivin", "tier": 1, "tone": Color("a3a842"), "hard": 1.0, "grip": 1.7, "dirt": 1.0, "brittle": 0.8,
		"note": "Metalin içinde cam gibi duruyor. Çıkarması uzun iş."},
	&"lapis": {"tr": "Lapis Lazuli", "tier": 2, "tone": Color("3553a8"), "hard": 0.8, "grip": 1.4, "dirt": 1.2, "brittle": 0.9,
		"note": "İçindeki sarı benekler piritmiş."},
	&"tourmaline": {"tr": "Turmalin", "tier": 2, "tone": Color("cf5f86"), "hard": 1.1, "grip": 1.5, "dirt": 1.3, "brittle": 1.3,
		"note": "Dibi yeşil, ucu pembe. Yandan dokunmaya gelmiyor."},
	&"bismuth": {"tr": "Bizmut", "tier": 2, "tone": Color("9f74c4"), "hard": 0.5, "grip": 1.3, "dirt": 1.9, "brittle": 1.2,
		"note": "Basamaklara çamur doluyor. Suyu bol sıkıyorum."},
	&"opal": {"tr": "Opal", "tier": 2, "tone": Color("8fc4c0"), "hard": 0.8, "grip": 1.7, "dirt": 0.9, "brittle": 1.4,
		"note": "İçinde su varmış. Sarsılınca çatlıyor."},
	&"ruby": {"tr": "Ham Yakut", "tier": 3, "tone": Color("c4223d"), "hard": 1.6, "grip": 2.7, "dirt": 1.6, "brittle": 1.0,
		"note": "Kazıyıcı bunu çizmiyor bile. Kaya da bırakmıyor."},
	&"crocoite": {"tr": "Krokoit", "tier": 3, "tone": Color("e0622a"), "hard": 0.5, "grip": 1.9, "dirt": 2.3, "brittle": 1.9,
		"note": "İğneleri saç teli gibi. Fırçalarken nefesimi tuttum."},
	&"emerald": {"tr": "Zümrüt", "tier": 3, "tone": Color("35a36c"), "hard": 1.3, "grip": 2.9, "dirt": 1.9, "brittle": 1.5,
		"note": "İçi baştan çatlak dolu. Bir tane de ben eklemeyeyim."},
	&"diamond": {"tr": "Elmas", "tier": 3, "tone": Color("b9cad2"), "hard": 3.0, "grip": 3.0, "dirt": 1.7, "brittle": 0.8,
		"note": "Kazıyıcının ucu köreldi, taşta iz yok."},
	&"zuvanite": {"tr": "Zuvanit", "tier": 3, "tone": Color("a077c8"), "hard": 1.1, "grip": 3.0, "dirt": 2.1, "brittle": 1.5,
		"note": "Dipleri ışık veriyor. Bizim kitaplarda böyle bir taş yok."},
}
const TIERS := ["common", "uncommon", "rare", "very_rare"]
const TIER_NAMES := ["Yaygın", "Sık", "Nadir", "Çok nadir"]
const BROKEN := "_broken"


static func ids() -> Array:
	return DATA.keys()


static func info(id: StringName) -> Dictionary:
	return DATA[id]


static func hint_color(id: StringName) -> Color:
	return DATA[id]["tone"]


## Stable rarity tier for code and signals: common, uncommon, rare, very_rare.
static func rarity_tier(id: StringName) -> String:
	return TIERS[DATA[id]["tier"]]


static func rarity(id: StringName) -> String:
	return TIER_NAMES[DATA[id]["tier"]]


## How hard it is, how the rock holds it, how its dirt clings and how easily it
## breaks: [name, 1 .. 5] each, for the notebook.
static func marks(id: StringName) -> Array:
	var d: Dictionary = DATA[id]
	return [["Sertliği", _step(d["hard"], [0.6, 0.95, 1.15, 1.5])], ["Kayaya tutunması", _step(d["grip"], [1.12, 1.25, 1.55, 2.4])],
		["Kiri", _step(d["dirt"], [0.95, 1.15, 1.35, 1.85])], ["Kırılganlığı", _step(d["brittle"], [0.85, 1.05, 1.25, 1.5])]]


static func _step(v: float, over: Array) -> int:
	return 1 + over.filter(func(o: float) -> bool: return v >= o).size()


## What to look out for with this one, the strongest first, two at most.
static func habits(id: StringName) -> Array[String]:
	var d: Dictionary = DATA[id]
	var found := []
	for h: Array in [[0.75 / float(d["hard"]), "Kolay çizilir"], [float(d["brittle"]) / 1.25, "Çabuk kırılır"], [float(d["grip"]) / 1.45, "Kayaya sıkı tutunur"],
			[float(d["dirt"]) / 1.35, "Kiri zor çıkar"], [float(d["hard"]) / 1.5, "Zor çizilir"]]:
		if h[0] >= 1.0:
			found.append(h)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array[String] = []
	for h: Array in found.slice(0, 2):
		out.append(h[1])
	return out


## The model of a stone of this quality: its own, or its broken twin.
static func model_of(id: StringName, quality: String) -> StringName:
	return StringName(String(id) + BROKEN) if quality == "kirik" else id


## A whole natural specimen about `size` metres in radius, base at y = 0.
## `model` is a mineral's id or a name from model_of.
static func specimen(model: StringName, size := 0.04) -> Node3D:
	var root := Node3D.new()
	root.name = "Specimen_%s" % model
	root.set_meta("mineral", StringName(String(model).trim_suffix(BROKEN)))
	root.add_child(GeodeModels.mineral_stone(model, size))
	return root
