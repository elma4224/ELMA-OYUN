class_name GiftData
extends RefCounted
## The presents the visitors bring for a finished list (GuestList). They stand
## on the shelf beside the airlock and each does one small thing (GiftShelf).

const GIFTS := {
	"lantern": {"who": "zib", "name": "Yol feneri", "text": "Gece yolda önden giden bunu taşırmış."},
	"scales": {"who": "zib", "name": "Pazar terazisi", "text": "Bir kefesi hep biraz ağır basıyor, sor niye."},
	"quilt": {"who": "zib", "name": "Dikişli örtü", "text": "Her parçası başka bir duraktan."},
	"bird": {"who": "zub", "name": "Taş kuş", "text": "Dokununca başını çeviriyor. İçinde yay yok, bir ağırlık var."},
	"bowl": {"who": "zub", "name": "Oyma kâse", "text": "Kenarına vurunca uzun uzun çınlıyor."},
	"doorstone": {"who": "zub", "name": "Kapı taşı", "text": "Misafir girerken eline alırmış."},
	"chime": {"who": "zab", "name": "Su çanı", "text": "İçindeki su sesi inceltip kalınlaştırıyor."},
	"beads": {"who": "zab", "name": "Söz ipi", "text": "Her boncuk bir kelime."},
	"whistle": {"who": "zab", "name": "Rüzgâr düdüğü", "text": "Burada rüzgâr yok, üflemek gerekiyor."},
}


static func info(id: String) -> Dictionary:
	return GIFTS[id]


static func ids() -> Array:
	return GIFTS.keys()


## The next present of this visitor, "" when all of theirs stand on the shelf.
static func next_for(who: String, had: Array) -> String:
	for id: String in GIFTS:
		if GIFTS[id]["who"] == who and not id in had:
			return id
	return ""


## "Su çanı, Zaleya'dan"
static func label(id: String) -> String:
	return "%s, %s" % [GIFTS[id]["name"], {"zib": "Ziravi'den", "zub": "Ubzum'dan", "zab": "Zaleya'dan"}[GIFTS[id]["who"]]]
