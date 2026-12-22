class_name CharacterData
extends RefCounted
## The eight people one of whom is left alone on the Eklips. `perk` is a small
## comfort, never a must; `skin`, `sleeve`, `glove` colour the hands.

const PEOPLE := {
	"defne": {"name": "Defne", "job": "Jeolog", "skin": Color("c98f6b"), "sleeve": Color("c96f40"), "glove": Color("e0d8c8"),
		"text": "Çocukken cebinde taş biriktirirdi, annesi çamaşır makinesinden çıkarırdı. Hâlâ biriktiriyor.",
		"perk": "Zayıf noktalar ona biraz daha geniş gelir.", "effect": {"tolerance": 1.12}},
	"mira": {"name": "Mira", "job": "Makine ustası", "skin": Color("8d5b3f"), "sleeve": Color("4a5a74"), "glove": Color("d9a441"),
		"text": "Bozulan şeye önce kulağını dayar. Eklips'in motorunu üç kez susturdu, dört kez konuşturdu.",
		"perk": "Enerji daha yavaş azalır.", "effect": {"energy": 0.75}},
	"asya": {"name": "Asya", "job": "Bitki bilimci", "skin": Color("e2b594"), "sleeve": Color("6d8a5a"), "glove": Color("e0d8c8"),
		"text": "Saksısını gizlice gemiye soktu. Kayıtlarda o saksı hâlâ 'yedek süzgeç' diye geçiyor.",
		"perk": "Hava filtresi daha yavaş tıkanır.", "effect": {"air": 0.7}},
	"leyla": {"name": "Leyla", "job": "Dilbilimci", "skin": Color("b57a55"), "sleeve": Color("8a6cb4"), "glove": Color("4a5a74"),
		"text": "Yedi dilde özür dileyebilir. Sekizincisini burada öğreneceğini bilmiyor.",
		"perk": "Yabancıları bir adım önde anlar.", "effect": {"words": 1}},
	"kaan": {"name": "Kaan", "job": "Taş ustası", "skin": Color("a9704c"), "sleeve": Color("4a5a74"), "glove": Color("c96f40"),
		"text": "Dedesinin çekiciyle büyüdü. 'Taş acele edeni sevmez' der, sonra acele eder.",
		"perk": "Iskaladığında taş daha az yıpranır.", "effect": {"miss": 0.65}},
	"teo": {"name": "Teo", "job": "Haritacı", "skin": Color("f0c9a8"), "sleeve": Color("6b7f8c"), "glove": Color("e0d8c8"),
		"text": "Kuşağın haritasını çizmeye geldi. Kuşak her gün yer değiştiriyor, o her gün yeniden çiziyor.",
		"perk": "Çekim ışını daha uzağı görür.", "effect": {"beam": 1.2}},
	"emir": {"name": "Emir", "job": "Telsizci", "skin": Color("7a4d36"), "sleeve": Color("d9a441"), "glove": Color("4a5a74"),
		"text": "Boş frekansta bile birine iyi geceler der. Bir gece biri cevap verdi.",
		"perk": "Siparişler daha sık gelir.", "effect": {"orders": 0.75}},
	"baran": {"name": "Baran", "job": "Depocu", "skin": Color("d6a27e"), "sleeve": Color("c96f40"), "glove": Color("4a5a74"),
		"text": "Her kutunun yerini bilir. Kendi gözlüğünü arıyorsa alnında duruyordur.",
		"perk": "Tepsiye iki taş fazla sığar.", "effect": {"tray": 2}},
}
const ORDER := ["defne", "kaan", "mira", "teo", "asya", "emir", "leyla", "baran"]


static func info(id: String) -> Dictionary:
	return PEOPLE[id]


## The person's effect called `key`, or `fallback`.
static func effect(id: String, key: String, fallback: float) -> float:
	if not PEOPLE.has(id):
		return fallback
	return float((PEOPLE[id]["effect"] as Dictionary).get(key, fallback))
