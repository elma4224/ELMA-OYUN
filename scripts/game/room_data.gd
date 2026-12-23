class_name RoomData
extends RefCounted
## Rooms that can be docked to the workshop on the station plan. `open` rooms
## can be built from the start; the others wait for a research card.

const ROOMS := {
	"depo": {"name": "Depo", "text": "Rafları ve istif yeri var. Taşlarını burada saklarsın.", "price": 170, "open": true, "colour": Color("c96f40")},
	"yatak": {"name": "Yatak odası", "text": "Yatağın ve birkaç eşyan burada durur. Oyunu buradan da kaydedersin.", "price": 225, "open": true, "colour": Color("b58a5a")},
	"sera": {"name": "Sera", "text": "Hava süzgecinin yükünü hafifletir. Çay da burada yetişir.", "price": 295, "open": false, "colour": Color("6d8a5a")},
	"lab": {"name": "Laboratuvar", "text": "Kristal okuyucu burada durur, anı taşlarını onunla açarsın.", "price": 385, "open": false, "colour": Color("4a7f86")},
	"dron": {"name": "Dron hangarı", "text": "Dronlar buradan çıkar, getirdiklerini cevher kutusuna bırakır.", "price": 535, "open": false, "colour": Color("4a5a74")},
	"kubbe": {"name": "Gözlem kubbesi", "text": "Kuşağın hangi bölgesinden taş toplayacağını buradan seçersin.", "price": 520, "open": false, "colour": Color("8a6cb4")},
}
## The grid of the plan: columns west to east, rows from the window side to the
## airlock side. The hangar covers HANGAR; row 0-1 only, so every room keeps a
## window side or an airlock side free.
const COLS := Vector2i(-3, 4)
const ROWS := Vector2i(0, 1)
const HANGAR := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]


## Which wall of the workshop the way to a room opens in, for a note.
static func way_to(cell: Vector2i) -> String:
	var wall := "sol" if cell.x < 0 else "sağ"
	var end := "pencere" if cell.y == 0 else "hava kilidi"
	if cell.x == -1 or cell.x == 2:
		return "Kapısı %s duvarda, %s tarafında." % [wall, end]
	return "Yolu %s taraftaki odadan geçiyor." % wall


static func info(id: String) -> Dictionary:
	return ROOMS[id]


static func on_grid(cell: Vector2i) -> bool:
	return cell.x >= COLS.x and cell.x <= COLS.y and cell.y >= ROWS.x and cell.y <= ROWS.y and not (cell in HANGAR)


static func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		out.append(cell + d)
	return out
