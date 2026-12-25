class_name KeySlip
extends PanelContainer
## Low on the left: the keys that do something right now and what they do. It
## follows the player, on foot, at the bench with whatever tool is in the hand,
## with the crystal in the hand, on the drone; a cap lights up while its key is
## held down. Shut in the settings ("Tuş yazıları").

const CAP := 14.0
const FOOT := [["{w} {a} {s} {d}", "yürü"], ["{shift}", "basılı tut, hızlan"], ["{space}", "zıpla"], ["{e}", "önündekini kullan"],
	["{v}", "bakışı değiştir"], ["{tab}", "tablet"], ["Esc", "mola"]]
const FLIGHT := [["{w} {a} {s} {d}", "uç"], ["{space} {c}", "yüksel, alçal"], ["{shift}", "hızlan"], ["Sağ tık", "taşları tara"],
	["Sol tık", "basılı tut, taşı al"], ["{m}", "harita"], ["{v}", "dronun gözü"], ["{q}", "eve dön"]]
## What the tool in the hand does, in few words (ToolData "how" tells it in full).
const TOOL := {
	"hammer": [["Sol tık", "kısa: dinle"], ["Sol tık", "basılı tut, bırak: vur"]],
	"mallet": [["Sol tık", "kısa: dinle"], ["Sol tık", "basılı tut, bırak: vur"]],
	"wedge": [["Sol tık", "kısa: dinle"], ["Sol tık", "basılı tut, bırak: vur"]],
	"probe": [["Sol tık", "basılı tut, gezdir"]],
	"brush": [["Sol tık", "basılı tut, tozu al"]],
	"drill": [["Sol tık", "basılı tut, del"]],
	"heat_gun": [["Sol tık", "basılı tut, buzu erit"]],
	"fork": [["Fare", "taşta yavaşça gezdir"]],
	"scraper": [["Sol tık", "basılı tut, süpür"]],
	"needle": [["Sol tık", "basılı tut, süpür"]],
	"airpen": [["Sol tık", "basılı tut, üfle"]],
	"tongs": [["Sol tık", "basılı tut, yukarı çek"]],
}
## How a tool that is needed first is called for.
const TAKE := {"brush": "fırçayı al", "heat_gun": "ısı tabancasını al", "fork": "çatalı al", "tongs": "kıskacı al"}

var room: WorkshopRoom
var _rows: Array = []
var _box: VBoxContainer
var _wide := 0.0


func setup(p_room: WorkshopRoom, fixed: Array = []) -> void:
	room = p_room
	name = "Keys"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", UiKit.slip_box(Vector2(15, 11), 20.0))
	_box = UiKit.column(4)
	add_child(_box)
	set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	offset_left = 26
	offset_bottom = -20
	offset_top = -20
	if not fixed.is_empty():
		show_rows(fixed)


static func wanted() -> bool:
	return bool(GameSettings.get_value("key_help"))


## The lines for what the player is doing now; the same ones again cost nothing.
func follow() -> void:
	show_rows(rows_now(room))


func show_rows(rows: Array) -> void:
	if rows == _rows:
		return
	_rows = rows.duplicate(true)
	UiKit.clear(_box)
	var caps: Array[Control] = []
	_wide = 0.0
	for r: Array in rows:
		var c := KeyHelp.caps(r[0], CAP)
		caps.append(c)
		_wide = maxf(_wide, minf(c.get_combined_minimum_size().x, 78.0 * UiKit.text_scale))
		_box.add_child(UiKit.row(9, [c, UiKit.text(r[1], 16)]))
	for c in caps:                                  # the words stand under each other, but not for a long row of caps
		c.custom_minimum_size.x = _wide
	reset_size()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		KeyHelp.light(_box)


static func rows_now(r: WorkshopRoom) -> Array:
	if r.player.mode != WorkshopPlayer.BENCH:
		return FOOT
	return _at_the_bench(r.geode_bench, r.tools) + [["{q}", "kalk"], ["{tab}", "tablet"]]


static func _at_the_bench(gb: GeodeBench, tools: BenchTools) -> Array:
	if not gb.has_geode():
		return []
	if gb.fine.is_open():
		return _over_the_crystal(gb)
	var rows: Array = []
	var first := first_tool(gb)
	if first != "" and tools.held != first:
		rows.append([ToolData.number(first), TAKE[first]])
	if gb.shell != GeodeBench.MEMORY or tools.held == "fork":
		rows.append_array(TOOL.get(tools.held, []))
	rows.append(["{a} {d}", "taşı çevir"])
	var pick := _choice(tools.available(), ToolData.RAIL)
	if pick != "" and rows.size() < 5:
		rows.append([pick, "alet seç"])
	return rows


static func _over_the_crystal(gb: GeodeBench) -> Array:
	var fine := gb.fine
	match fine.stage:
		FineWork.Stage.DIG:
			var rows: Array = []
			if fine.freedom() >= FineWork.EASY and fine.held != "tongs":
				rows.append([ToolData.number("tongs"), TAKE["tongs"]])
			rows.append_array(TOOL.get(fine.held, []))
			rows.append(["{a} {d}", "taşı çevir"])
			var pick := _choice(fine.choice(), FineWork.DIGGERS)
			if pick != "":
				rows.append([pick, "alet seç"])
			return rows
		FineWork.Stage.SHOW:
			return [["{e}", "tepsiye koy"], ["{w} {a} {s} {d}", "elinde çevir"]]
	return [["Sol tık", "basılı tut, fırçala"], ["Boşluk", "su sık"], ["{w} {a} {s} {d}", "elinde çevir"], ["Tekerlek", "yakına al"], ["{e}", "böyle bırak"]]


## The tool the stone on the mat asks for before anything else, if the player has it.
static func first_tool(gb: GeodeBench) -> String:
	var need := ""
	if gb.shell == GeodeBench.MEMORY:
		need = "fork"
	elif gb.covered(ShellCover.ICE) > GeodeBench.ICE_BLOCKS:
		need = "heat_gun"
	elif gb.covered(ShellCover.DUST) > GeodeBench.DUST_BLOCKS:
		need = "brush"
	return need if need != "" and gb.tools != null and need in gb.tools.owned else ""


## "1 - 8", or the few numbers there are; "" when there is nothing to choose.
static func _choice(ids: Array, all: Array) -> String:
	if ids.size() < 2:
		return ""
	var n: Array = ids.map(func(id: String) -> int: return all.find(id) + 1)
	return " / ".join(n.map(func(i: int) -> String: return str(i))) if ids.size() < 4 else "%d - %d" % [n.min(), n.max()]
