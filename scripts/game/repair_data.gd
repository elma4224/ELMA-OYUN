class_name RepairData
extends RefCounted
## The drone's hand book as data: for every fault and every part the steps in
## their order. DroneWork carries them out, DroneBook prints them.
##
## A step has `do` (the move), `what` (pieces of DroneModel, any order), `text`
## (the line in the book), and if needed `tool` ("" is the bare hand) and `view`
## (another look at the drone, DroneWork.VIEWS). The moves:
##   take            press a piece: it comes off into the left hand
##   put             press its place: it goes back
##   open / shut     press a lever or a lid
##   undo / drive    hold the driver on a screw until it is out / in
##   rub             hold and move a tool over the dirt
##   drip            hold the oil can on a joint
##   plug            take a plug, press the socket of its colour
##   turn            hold the ring and move the mouse until the picture is sharp
##   fit             hold on the empty place: a new part goes in and is fastened
##   try             press: the drone shows that it works
##   link / unlink   the cable of the computer
##   load            press the button on the computer

const JOBS := {
	# --- what can break (DroneData.FAULTS) ---
	"jet": {"view": "jet", "steps": [
		{"do": "take", "what": ["JetBLGrill"], "text": "Motorun ızgarasını çıkar."},
		{"do": "rub", "tool": "brush", "what": ["JetBLDust"], "text": "İçeride sıkışan tozu fırçala."},
		{"do": "put", "what": ["JetBLGrill"], "text": "Izgarayı yerine tak."},
	]},
	"cell": {"view": "stern", "steps": [
		{"do": "open", "what": ["DroneLatch"], "text": "Pilin mandalını kaldır."},
		{"do": "take", "what": ["Cell"], "text": "Pili kendine doğru çek."},
		{"do": "rub", "tool": "cloth", "what": ["CellRust"], "text": "Uçlardaki yeşil pası bezle sil."},
		{"do": "put", "what": ["Cell"], "text": "Pili yuvasına it."},
		{"do": "shut", "what": ["DroneLatch"], "text": "Mandalı indir."},
	]},
	"cable": {"view": "bay", "steps": [
		{"do": "undo", "tool": "driver", "what": ["Screw0", "Screw1", "Screw2", "Screw3"], "text": "Kapağın dört vidasını sök."},
		{"do": "open", "what": ["DroneCover"], "text": "Kapağı aç."},
		{"do": "plug", "view": "box", "what": ["PlugOrange", "PlugBlue", "PlugAmber"], "text": "Her fişi kendi rengindeki yuvaya tak."},
		{"do": "shut", "what": ["DroneCover"], "text": "Kapağı kapat."},
		{"do": "drive", "tool": "driver", "what": ["Screw0", "Screw1", "Screw2", "Screw3"], "text": "Vidaları geri sık."},
	]},
	"claw": {"view": "claw", "steps": [
		{"do": "take", "what": ["JawPebble"], "text": "Eklemin arasındaki çakılı çek."},
		{"do": "drip", "tool": "oil", "what": ["ElbowR"], "text": "Ekleme yağ damlat."},
		{"do": "try", "what": ["ArmR"], "text": "Kollara bas, bir açılıp kapansın."},
	]},
	"lens": {"view": "eye", "steps": [
		{"do": "rub", "tool": "cloth", "what": ["EyeGrime"], "text": "Merceği bezle sil."},
		{"do": "turn", "what": ["EyeLens"], "text": "Halkayı tutup çevir. Bilgisayardaki görüntü netleşsin."},
	]},
	# --- what is bought (DroneData.PARTS) ---
	"wide_eye": {"view": "eye", "steps": [
		{"do": "take", "what": ["Eye"], "text": "Eski gözü yukarı çek."},
		{"do": "fit", "what": ["Eye"], "text": "Geniş gözü yuvaya oturt, kilitlenene kadar bas."},
	]},
	"dust_caps": {"view": "front", "steps": [
		{"do": "fit", "what": ["JetFLGuard", "JetFRGuard", "JetBLGuard", "JetBRGuard"], "text": "Dört motorun önüne birer süzgeç tak."},
	]},
	"big_cage": {"view": "under", "steps": [
		{"do": "take", "what": ["Cage"], "text": "Eski sepeti rayından çek."},
		{"do": "fit", "what": ["Cage"], "text": "Uzun sepeti aynı raya sür."},
	]},
	"long_cell": {"view": "stern", "steps": [
		{"do": "open", "what": ["DroneLatch"], "text": "Pilin mandalını kaldır."},
		{"do": "take", "what": ["Cell"], "text": "Eski pili çek."},
		{"do": "fit", "what": ["Cell"], "text": "Uzun pili yuvaya it."},
		{"do": "shut", "what": ["DroneLatch"], "text": "Mandalı indir."},
	]},
	"pilot": {"view": "bay", "steps": [
		{"do": "undo", "tool": "driver", "what": ["Screw0", "Screw1", "Screw2", "Screw3"], "text": "Kablo kutusunun dört vidasını sök."},
		{"do": "open", "what": ["DroneCover"], "text": "Kapağı aç."},
		{"do": "fit", "view": "box", "what": ["PilotCard"], "text": "Otopilot kartını boş yuvaya it."},
		{"do": "link", "what": ["Link"], "view": "link", "text": "Bilgisayarın kablosunu drona tak."},
		{"do": "load", "what": ["Screen"], "view": "glass", "text": "Bilgisayarda Yükle düğmesine bas."},
		{"do": "unlink", "what": ["Link"], "view": "link", "text": "Yükleme bitince kabloyu çıkar."},
		{"do": "shut", "what": ["DroneCover"], "text": "Kapağı kapat."},
		{"do": "drive", "tool": "driver", "what": ["Screw0", "Screw1", "Screw2", "Screw3"], "text": "Vidaları sık."},
	]},
	"strong_jets": {"view": "front", "steps": [
		{"do": "fit", "what": ["JetFLStrong", "JetFRStrong", "JetBLStrong", "JetBRStrong"], "text": "Yeni kovanları dört motora geçir."},
	]},
	"near_eye": {"view": "chin", "steps": [
		{"do": "fit", "what": ["DroneSecondEye"], "text": "Yakın gözü burnun altına tak."},
	]},
}

## A drone in its box: the line of the book for every piece (DroneData.KIT).
const BUILD := {
	"cage": "Sepeti gövdenin altına tak.",
	"jet_bl": "Bir motoru sol arka kola tak.",
	"jet_br": "Sağ arkaya da bir tane.",
	"jet_fl": "Üçüncü motor sol öne.",
	"jet_fr": "Son motoru sağ öne tak.",
	"arm_l": "Sol kolu burnun altına bağla.",
	"arm_r": "Sağ kolu da yanına.",
	"eye": "Gözü tepeye oturt.",
	"cell": "Pili arkadan yerine it.",
}
const BUILD_VIEW := {"cage": "under", "jet_bl": "stern", "jet_br": "stern", "jet_fl": "front", "jet_fr": "front", "arm_l": "claw", "arm_r": "claw", "eye": "eye", "cell": "stern"}

const TOOLS := ["driver", "brush", "oil", "cloth"]
const TOOL_NAMES := {"driver": "Tornavida", "brush": "Fırça", "oil": "Yağdanlık", "cloth": "Bez"}
## What the pointer has to do, said beside the place.
const HOW := {"take": "Tıkla", "put": "Tıkla", "open": "Tıkla", "shut": "Tıkla", "undo": "Basılı tut", "drive": "Basılı tut", "rub": "Basılı tut, gezdir", "drip": "Basılı tut",
	"plug": "Tıkla", "turn": "Basılı tut, çevir", "fit": "Basılı tut", "try": "Tıkla", "link": "Tıkla", "unlink": "Tıkla", "load": "Tıkla"}


## The steps of a job: a fault, a part, or "kit" with the pieces still missing.
static func steps(job: String, missing: Array = []) -> Array:
	if job != "kit":
		return JOBS[job]["steps"]
	var out := []
	for p: String in DroneData.KIT:
		if p in missing:
			out.append({"do": "fit", "what": [DroneModel.PIECES[p]], "text": BUILD[p], "view": BUILD_VIEW[p], "piece": p})
	return out


static func view(job: String, step: Dictionary) -> String:
	return step.get("view", JOBS[job]["view"] if JOBS.has(job) else "whole")


static func title(job: String) -> String:
	if job == "kit":
		return "Dron takımı"
	return DroneData.FAULTS[job]["name"] if DroneData.FAULTS.has(job) else DroneData.info(job)["name"]
