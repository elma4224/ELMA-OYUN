class_name ToolData
extends RefCounted
## The workshop's tools. Every tool has exactly one job; on anything else it
## does nothing (it never punishes, it only says so). `use` tells the bench how
## it is held:
##   head     replaces the hammer (the flat chisel stays)
##   blade    replaces the chisel (the hammer stays)
##   touch    is held against the shell, no blow
##   machine  stands on the machine stand, works on finished stones
## `shell` is the one shell it is made for ("" = every shell).

const TOOLS := {
	"hammer": {"name": "Çekiç ve yassı keski", "short": "Çekiç", "job": "Her kabukta iş görür.", "use": "head", "shell": "", "price": 0, "mesh": ""},
	"mallet": {"name": "Kauçuk tokmak", "short": "Tokmak", "job": "Kumtaşına yumuşak vurur. Iskalasan da taş pek yıpranmaz.",
		"use": "head", "shell": "kumtasi_kehribar", "price": 35, "mesh": "Mallet"},
	"wedge": {"name": "Yarma kaması", "short": "Kama", "job": "Arduvazın katmanını ayırır, isabetli vuruş iki sayılır.",
		"use": "blade", "shell": "arduvaz_mavi", "price": 60, "mesh": "Wedge"},
	"probe": {"name": "Taş dinleyici", "short": "Dinleyici", "job": "Demir damarlı kabukta gizli noktayı sesinden bulur.",
		"use": "touch", "shell": "demir_murdum", "price": 80, "mesh": "Probe"},
	"brush": {"name": "Kıl fırça", "short": "Fırça", "job": "Kabuğun tozunu alır, altındaki desen görünür.",
		"use": "touch", "shell": "", "price": 25, "mesh": "Brush"},
	"drill": {"name": "Elmas uçlu matkap", "short": "Matkap", "job": "Demir damarlı kabuğa kılavuz delik açar, iki vuruş kazandırır.",
		"use": "touch", "shell": "demir_murdum", "price": 160, "mesh": "Drill"},
	"heat_gun": {"name": "Isı tabancası", "short": "Isı", "job": "Buz kabuğu eritir. Buz varken keski tutmaz.",
		"use": "touch", "shell": "buz_kabuk", "price": 110, "mesh": "HeatGun"},
	"fork": {"name": "Rezonans çatalı", "short": "Çatal", "job": "Anı taşının tonunu bulur, taş kırılmadan açılır.",
		"use": "touch", "shell": "ani_tasi", "price": 0, "mesh": "Fork"},
	"scale": {"name": "Hassas terazi", "short": "Terazi", "job": "Taşı tartar. Ağırlık isteyen siparişleri de alabilirsin.",
		"use": "machine", "shell": "", "price": 90, "mesh": "Scale"},
	"polisher": {"name": "Parlatma çarkı", "short": "Çark", "job": "Tepsideki taşı parlatır, değeri artar.",
		"use": "machine", "shell": "", "price": 180, "mesh": "Polisher"},
	"vacuum": {"name": "El süpürgesi", "short": "Süpürge", "job": "Kırıntıyı toplar, kristal tozu biriktirir.",
		"use": "machine", "shell": "", "price": 45, "mesh": "Vacuum"},
	"laser": {"name": "Lazer platformu", "short": "Lazer", "job": "Taşı kendi kırar ama senin kadar temiz kıramaz.",
		"use": "machine", "shell": "", "price": 1200, "mesh": ""},
}
## Order on the tool rail and on the number keys.
const RAIL := ["hammer", "mallet", "wedge", "probe", "brush", "drill", "heat_gun", "fork"]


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
