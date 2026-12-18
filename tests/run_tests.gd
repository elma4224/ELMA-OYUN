extends SceneTree
## Tiny test runner. Scans one directory (non-recursive) for test_*.gd files,
## calls every method starting with "test_". A test passes only if it returns
## exactly true; false, null (runtime error) or any other value is a failure.
## Usage: godot --headless --path . --script res://tests/run_tests.gd -- [--dir=res://tests]

func _initialize() -> void:
	var dir_path := "res://tests"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			dir_path = arg.trim_prefix("--dir=")

	var passed := 0
	var failed := 0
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
		if script == null:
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
			var result = instance.call(m)
			if result is bool and result == true:
				print("PASS %s::%s" % [f, m])
				passed += 1
			else:
				print("FAIL %s::%s" % [f, m])
				failed += 1

	# Project-wide guard: every script must compile, even without its own test.
	for path in _find_scripts("res://"):
		var s := load(path) as GDScript
		if s == null or not (s.can_instantiate() or s.is_abstract()):
			print("FAIL %s::<compile>" % path)
			failed += 1

	if passed + failed == 0:
		print("FAIL no tests found in %s" % dir_path)
		failed += 1

	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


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
