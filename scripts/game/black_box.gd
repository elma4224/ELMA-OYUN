class_name BlackBox
extends RefCounted
## Writes down, step by step, what the game is doing, so that a window that
## closes by itself leaves its last steps behind. Every line goes to the disk at
## once. A game that ends the usual way adds LAST; when the next start finds a
## file without it, that one is kept as REPORT together with the end of the
## engine's own log, and `broke` is true: the cover then shows a small card.
## GameRoot starts it, only in the exported game.

const FILE := "kara_kutu.txt"
const REPORT := "kapanma.txt"
const LAST := "SON: oyun düzgün kapandı."
const BEATS := [1, 2, 3, 5, 10, 30, 90]          # frames after a step that are written too
const SLOW := 0.25                               # seconds; a frame this long is worth a line
const MOST := 3000                               # lines in the file; then only the last KEEP stay
const KEEP := 600

static var folder := "user://"
static var broke := false                        # the game closed by itself last time
static var _file: FileAccess
static var _head: Array[String] = []
static var _lines: Array[String] = []
static var _since := 0
static var _programs := 0


static func is_on() -> bool:
	return _file != null


## Begins a new file. What an earlier game left without its last line is kept.
static func start() -> void:
	broke = false
	var old := FileAccess.get_file_as_string(folder + FILE) if FileAccess.file_exists(folder + FILE) else ""
	if old != "" and not old.contains(LAST):
		broke = true
		var r := FileAccess.open(folder + REPORT, FileAccess.WRITE)
		if r != null:
			r.store_string(old + "\n--- motorun kaydı ---\n" + _engine_log())
			r.close()
	_file = FileAccess.open(folder + FILE, FileAccess.WRITE)
	_head = _facts()
	_lines.clear()
	_since = 1 << 20
	_programs = _count_programs()
	for l in _head:
		_write(l)


## The usual end.
static func stop() -> void:
	if _file == null:
		return
	_write(LAST)
	_file = null


## One step: "sayfa: TerminalScreen", "kalkıyor".
static func note(text: String) -> void:
	if _file == null:
		return
	_line(text)
	_since = 0


## Something smaller inside a step: which part of getting up was done last.
static func detail(text: String) -> void:
	if _file != null:
		_line("  " + text)


## Called every frame: the first frames after a step leave a mark, so that the
## report shows whether the picture still came after it.
static func frame(delta: float) -> void:
	if _file == null:
		return
	_since += 1
	if delta >= SLOW:
		_line("yavaş kare: %d ms" % roundi(delta * 1000.0))
	if _since in BEATS:
		var p := _count_programs()
		_line("  kare %d · boş bellek %d MB · görüntü belleği %d MB · %d düğüm, %d nesne%s" % [_since, int(OS.get_memory_info().get("available", 0)) >> 20,
			int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) >> 20, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), " · yeni çizim programı %d" % (p - _programs) if p != _programs else ""])
		_programs = p


static func report_path() -> String:
	return ProjectSettings.globalize_path(folder + REPORT)


static func _line(text: String) -> void:
	var l := "%9.2f  %s" % [Time.get_ticks_msec() / 1000.0, text]
	_lines.append(l)
	if _lines.size() >= MOST:
		_lines = _lines.slice(-KEEP)
		_file = FileAccess.open(folder + FILE, FileAccess.WRITE)
		for old: String in _head + _lines.slice(0, -1):
			_write(old)
	_write(l)


static func _write(text: String) -> void:
	if _file == null:                      # nowhere to write (a full disk): the game goes on without it
		return
	_file.store_line(text)
	_file.flush()


static func _count_programs() -> int:
	var n := 0
	for m in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE,
			Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += int(Performance.get_monitor(m))
	return n


## The computer and the settings: the first lines of every file.
static func _facts() -> Array[String]:
	var ram := OS.get_memory_info()
	var screen := DisplayServer.screen_get_size()
	var out: Array[String] = [
		"Jeot Kırıcı · %s · %s" % [BuildInfo.NAME, Time.get_datetime_string_from_system(false, true)],
		"sistem: %s %s · %s · %d çekirdek · bellek %d MB (boş %d MB)" % [OS.get_name(), OS.get_version(), OS.get_processor_name(), OS.get_processor_count(),
			int(ram.get("physical", 0)) >> 20, int(ram.get("available", 0)) >> 20],
		"ekran kartı: %s · %s · sürücü %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(), " ".join(OS.get_video_adapter_driver_info())],
		"çizim: %s · %s · %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(), RenderingServer.get_video_adapter_api_version()],
		"ekran: %dx%d · pencere %s · ayarlar %s" % [screen.x, screen.y, str(DisplayServer.window_get_size()), JSON.stringify(GameSettings.values)],
	]
	return out


## The end of the log the engine wrote last time (it renames the file at the
## next start, so the newest one with a date in its name is the one).
static func _engine_log() -> String:
	var at := folder + "logs"
	if not DirAccess.dir_exists_absolute(at):
		return "yok"
	var names := Array(DirAccess.get_files_at(at)).filter(func(n: String) -> bool: return n.begins_with("godot") and n != "godot.log")
	if names.is_empty():
		return "yok"
	names.sort()
	return "\n".join(FileAccess.get_file_as_string(at + "/" + names[-1]).split("\n").slice(-80))
