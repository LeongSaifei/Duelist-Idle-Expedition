extends SceneTree
## Full-repository compile and scene-parse smoke gate under strict project.godot compiler warnings.

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		push_error("FAIL: " + msg)


func _collect_files(root_dir: String, suffix: String) -> Array[String]:
	var out: Array[String] = []
	var queue: Array[String] = [root_dir]
	while not queue.is_empty():
		var dir_path: String = queue.pop_back()
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		d.list_dir_begin()
		var name := d.get_next()
		while name != "":
			if not name.begins_with("."):
				var full := dir_path + "/" + name
				if d.current_is_dir():
					queue.append(full)
				elif name.ends_with(suffix):
					out.append(full)
			name = d.get_next()
	out.sort()
	return out


func _run() -> void:
	var scripts := _collect_files("res://scripts", ".gd")
	for path: String in scripts:
		var res: Resource = ResourceLoader.load(path)
		_check(res is GDScript, "compile: %s loads as GDScript" % path)

	var tests := _collect_files("res://tests", ".gd")
	for path: String in tests:
		if path.ends_with("/test_compile_all.gd"):
			continue
		var res: Resource = ResourceLoader.load(path)
		_check(res is GDScript, "test compile: %s loads as GDScript" % path)

	var scenes := _collect_files("res://scenes", ".tscn")
	for path: String in scenes:
		var res: Resource = ResourceLoader.load(path)
		_check(res is PackedScene, "scene: %s loads as PackedScene" % path)

	print("COMPILE_ALL_COMPLETE checks=%d failures=%d scripts=%d tests=%d scenes=%d" % [
		checks, failures, scripts.size(), tests.size(), scenes.size()
	])
	quit(0 if failures == 0 else 1)
