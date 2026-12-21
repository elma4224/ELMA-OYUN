extends SceneTree
## Tiny test runner. Scans one directory (non-recursive) for test_*.gd files,
## calls every method starting with "test_". A test passes only if it returns
## exactly true; false, null (runtime error) or any other value is a failure.
## Tests run inside the live scene tree (physics, _ready and tweens work), and a
## test may be a coroutine: it can `await` frames before returning its result.
## A test that never finishes (or stops on a runtime error after an await)
## fails after TEST_TIMEOUT seconds; the whole run gives up after RUN_TIMEOUT.
## Usage: godot --headless --path . --script res://tests/run_tests.gd -- [--dir=res://tests] [--queue=<folder>]
## --queue: several runners share the work (tools/run-tests.sh). Each test is
## claimed by making a folder in the queue folder, which only one process can
## do, so every test runs exactly once. "TOTAL n" is the number of tests found,
## so the caller can check that none went missing.

const TEST_TIMEOUT := 60.0
const RUN_TIMEOUT := 900.0

var _queue := ""

func _initialize() -> void:
	create_timer(RUN_TIMEOUT, true).timeout.connect(func() -> void:
		print("FAIL run timed out after %d s" % int(RUN_TIMEOUT))
		quit(1))
	# the root joins the tree only after _initialize returns: wait one frame
	await process_frame
	var dir_path := "res://tests"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			dir_path = arg.trim_prefix("--dir=")
		elif arg.begins_with("--queue="):
			_queue = arg.trim_prefix("--queue=")

	var passed := 0
	var failed := 0
	var total := 0
	var files: Array[String] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		printerr("FAIL cannot open directory %s" % dir_path)
		quit(1)
		return
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()

	for f in files:
		var script := load(dir_path.path_join(f)) as GDScript
		if script == null or not script.can_instantiate():
			total += 1
			if _claim("%s::<load>" % f):
				print("FAIL %s::<load>" % f)
				failed += 1
			continue
		var instance = script.new()
		var methods: Array[String] = []
		for m in script.get_script_method_list():
			if String(m.name).begins_with("test_"):
				methods.append(m.name)
		methods.sort()
		for m in methods:
			total += 1
			if not _claim("%s::%s" % [f, m]):
				continue
			var t0 := Time.get_ticks_msec()
			var result = await _run_test(instance, m)
			var took := (Time.get_ticks_msec() - t0) / 1000.0
			if result is bool and result == true:
				print("PASS %s::%s (%.1f s)" % [f, m, took])
				passed += 1
			else:
				print("FAIL %s::%s (%.1f s)" % [f, m, took])
				failed += 1

	if total == 0:
		print("FAIL no tests found in %s" % dir_path)
		failed += 1

	# Project-wide guard: every script must compile, even without its own test.
	if _claim("<compile>"):
		for path in _find_scripts("res://"):
			var s := load(path) as GDScript
			if s == null or not (s.can_instantiate() or s.is_abstract()):
				print("FAIL %s::<compile>" % path)
				failed += 1
		print("COMPILE checked")

	print("TOTAL %d" % total)
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Takes one piece of work; false when another runner already has it.
func _claim(key: String) -> bool:
	return _queue == "" or DirAccess.make_dir_absolute(_queue.path_join(key.md5_text())) == OK


## Calls one test. A coroutine test is waited for, at most TEST_TIMEOUT seconds.
func _run_test(instance: Object, method: String) -> Variant:
	var result = instance.call(method)
	if not (result is Object and result.get_class() == "GDScriptFunctionState"):
		return result
	var box := [null, false]
	result.completed.connect(func(v: Variant) -> void:
		box[0] = v
		box[1] = true)
	var start := Time.get_ticks_msec()
	while not box[1] and Time.get_ticks_msec() - start < TEST_TIMEOUT * 1000.0:
		await process_frame
	if not box[1]:
		print("TIMEOUT %s (no result after %d s)" % [method, int(TEST_TIMEOUT)])
	return box[0]


func _find_scripts(path: String) -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(path)
	if d == null:
		return out
	for sub in d.get_directories():
		if not sub.begins_with("."):
			out.append_array(_find_scripts(path.path_join(sub)))
	for f in d.get_files():
		if f.ends_with(".gd"):
			out.append(path.path_join(f))
	return out
