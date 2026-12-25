class_name ToolData
extends RefCounted
## The workshop's tools. Every tool has exactly one job; on anything else it
## does nothing (it never punishes, it only says so). `use` tells the bench how
## it is held:
##   head     replaces the hammer (the flat chisel stays)
##   blade    replaces the chisel (the hammer stays)
##   touch    is held against the shell, no blow
##   machine  stands on the machine stand, works on finished stones
##   fine     stands in the little rack behind the turntable: for the opened
##            stone and the crystal in the hand (FineWork)
## `shell` is the one shell it is made for ("" = every shell). `card` is a
## research card that puts it on sale beside that card's own prize. `how`: what
## the hand does with it, [key, words] (KeyHelp).

const TOOLS := {
	"hammer": {"name": "Çekiç ve yassı keski", "short": "Çekiç", "job": "Her kabukta iş görür.", "how": [["Sol tık", "kısa: taşı dinle"], ["Sol tık", "basılı tut, gösterge turuncuyken bırak"]],
		"use": "head", "shell": "", "price": 0, "mesh": ""},
	"mallet": {"name": "Kauçuk tokmak", "short": "Tokmak", "job": "Kumtaşına yumuşak vurur. Iskalasan da taş pek yıpranmaz.",
		"how": [["Sol tık", "basılı tut, gösterge turuncuyken bırak"]],
		"use": "head", "shell": "kumtasi_kehribar", "price": 40, "mesh": "Mallet"},
	"wedge": {"name": "Yarma kaması", "short": "Kama", "job": "Arduvazın katmanını ayırır, çatlak iki kat yol alır.",
		"how": [["Sol tık", "basılı tut, gösterge turuncuyken bırak"]],
		"use": "blade", "shell": "arduvaz_mavi", "price": 70, "mesh": "Wedge"},
	"probe": {"name": "Taş dinleyici", "short": "Dinleyici", "job": "Demir damarlı kabukta vurulacak yeri sesinden bulur.",
		"how": [["Sol tık", "basılı tut, kabukta gezdir"], ["", "Tık sesi sıklaşınca orada bekle."]],
		"use": "touch", "shell": "demir_murdum", "price": 120, "mesh": "Probe"},
	"brush": {"name": "Kıl fırça", "short": "Fırça", "job": "Kabuğun tozunu alır, altındaki desen görünür.",
		"how": [["Sol tık", "basılı tut, tozlu yerde gezdir"]],
		"use": "touch", "shell": "", "price": 30, "mesh": "Brush"},
	"drill": {"name": "Elmas uçlu matkap", "short": "Matkap", "job": "Demir damarlı kabuğa kılavuz delik açar, çatlak oradan yürür.",
		"how": [["Sol tık", "damarın üstünde basılı tut"]],
		"use": "touch", "shell": "demir_murdum", "price": 230, "mesh": "Drill"},
	"heat_gun": {"name": "Isı tabancası", "short": "Isı", "job": "Buz kabuğu eritir. Buz varken keski tutmaz.",
		"how": [["Sol tık", "basılı tut, buzda gezdir"]],
		"use": "touch", "shell": "buz_kabuk", "price": 155, "mesh": "HeatGun"},
	"fork": {"name": "Rezonans çatalı", "short": "Çatal", "job": "Anı taşının tonunu bulur, taş kırılmadan açılır.",
		"how": [["Fare", "taşta sağa sola gezdir"], ["", "Çubuk dolunca orada bekle."]],
		"use": "touch", "shell": "ani_tasi", "price": 0, "mesh": "Fork"},
	"scraper": {"name": "Kum fırçası", "short": "Fırça", "job": "Kristalin etrafındaki kumu süpürür.",
		"how": [["Sol tık", "basılı tut, kumda gezdir"]],
		"use": "fine", "shell": "", "price": 0, "mesh": ""},
	"needle": {"name": "Kalın fırça", "short": "Kalın", "job": "Kumu daha geniş süpürür, kristal çabuk ortaya çıkar.",
		"how": [["Sol tık", "basılı tut, kumda gezdir"]],
		"use": "fine", "shell": "", "price": 50, "mesh": "", "card": "brushing"},
	"airpen": {"name": "Havalı kalem", "short": "Kalem", "job": "Hava üfler. Tuttuğun yerdeki kum uçup gider.",
		"how": [["Sol tık", "basılı tut, kuma tut"]],
		"use": "fine", "shell": "", "price": 340, "mesh": "", "card": "warming"},
	"tongs": {"name": "Kıskaç", "short": "Kıskaç", "job": "Gevşeyen kristali kumdan çeker.",
		"how": [["Sol tık", "kristali tut, fareyi yukarı çek"]],
		"use": "fine", "shell": "", "price": 0, "mesh": ""},
	"toothbrush": {"name": "İnce fırça", "short": "Fırça", "job": "Kristalin üstünde kalan kiri ve tozu alır.",
		"how": [["Sol tık", "basılı tut, kirli yerde gezdir"]],
		"use": "fine", "shell": "", "price": 0, "mesh": ""},
	"spray": {"name": "Su şişesi", "short": "Su", "job": "Kristali ıslatır, kir kolay çıkar.",
		"how": [["Boşluk", "su sık"]],
		"use": "fine", "shell": "", "price": 0, "mesh": ""},
	"scale": {"name": "Hassas terazi", "short": "Terazi", "job": "Taşı tartar. Ağırlık isteyen siparişleri de alabilirsin.",
		"how": [["", "Kendi tartar. Ağırlık tepsi sayfasında yazar."]],
		"use": "machine", "shell": "", "price": 120, "mesh": "Scale"},
	"polisher": {"name": "Parlatma çarkı", "short": "Çark", "job": "Tepsideki taşı parlatır, değeri artar.",
		"how": [["{e}", "kasada tepsiyi aç, Parlat'a bas"]],
		"use": "machine", "shell": "", "price": 255, "mesh": "Polisher"},
	"vacuum": {"name": "El süpürgesi", "short": "Süpürge", "job": "Kırıntıyı toplar, kristal tozu biriktirir.",
		"how": [["", "Kendi çalışır."]],
		"use": "machine", "shell": "", "price": 50, "mesh": "Vacuum"},
	"laser": {"name": "Lazer platformu", "short": "Lazer", "job": "Taşı kendi kırar ama senin kadar temiz kıramaz.",
		"how": [["", "Kutudaki taşları sırayla kendi kırar."]],
		"use": "machine", "shell": "", "price": 1430, "mesh": ""},
}
## Order on the tool rail and on the number keys.
const RAIL := ["hammer", "mallet", "wedge", "probe", "brush", "drill", "heat_gun", "fork"]


## The number key that takes it, "" for the machines.
static func number(id: String) -> String:
	for list: Array in [RAIL, FineWork.DIGGERS, FineWork.CLEANERS]:
		if id in list:
			return str(list.find(id) + 1)
	return ""


static func has(id: String) -> bool:
	return TOOLS.has(id)


static func info(id: String) -> Dictionary:
	return TOOLS[id]


## Whether this tool does its job on this shell. The everyday chisel has no
## entry of its own: like the hammer it fits everywhere.
static func fits(id: String, shell: String) -> bool:
	if not TOOLS.has(id):
		return true
	var s: String = TOOLS[id]["shell"]
	return s == "" or s == shell
