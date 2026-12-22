class_name SaveStore
extends RefCounted
## Save files: one JSON per slot. "auto" is written by the game itself, slots
## "1" .. "3" by the player. A save is written to a side file first and then
## swapped in, so a crash mid-write never costs the old one.

const SLOTS := ["auto", "1", "2", "3"]

## Folder of the saves (tests point it somewhere else).
static var folder := "user://kayit"


static func path(slot: String) -> String:
	return folder.path_join("ceviz_%s.json" % slot)          # the ship's first name; kept, so older saves still open


static func exists(slot: String) -> bool:
	return FileAccess.file_exists(path(slot))


static func write(slot: String, state: GameState) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var d := state.to_dict()
	d["saved_at"] = Time.get_datetime_string_from_system(false, true)
	var side := path(slot) + ".yeni"
	var f := FileAccess.open(side, FileAccess.WRITE)
	if f == null:
		push_warning("save %s failed: %s" % [slot, error_string(FileAccess.get_open_error())])
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(side), ProjectSettings.globalize_path(path(slot))) == OK


## The raw dictionary of a slot, {} when it is missing or unreadable.
static func read(slot: String) -> Dictionary:
	if not exists(slot):
		return {}
	var j := JSON.new()
	if j.parse(FileAccess.get_file_as_string(path(slot))) != OK or not j.data is Dictionary:
		return {}
	return j.data


static func load_state(slot: String) -> GameState:
	var d := read(slot)
	return null if d.is_empty() else GameState.from_dict(d)


## What the load screen shows: {} for an empty slot.
static func summary(slot: String) -> Dictionary:
	var d := read(slot)
	if d.is_empty():
		return {}
	var s := GameState.from_dict(d)
	return {"look": s.look, "name": s.player_name, "money": s.money, "play_time": s.play_time, "chapter": s.chapter(), "saved_at": String(d.get("saved_at", ""))}


## The newest slot, or "".
static func latest() -> String:
	var best := ""
	var when := ""
	for s in SLOTS:
		var t := String(read(s).get("saved_at", ""))
		if t > when:
			when = t
			best = s
	return best


static func erase(slot: String) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(slot)))
