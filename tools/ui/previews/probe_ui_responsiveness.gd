extends SceneTree
## Render pacing probe, isolated from player saves. Includes native windows and
## character animation; excludes gameplay tick/storage by pausing the shell loop.
## Godot --path . --script tools/ui/previews/probe_ui_responsiveness.gd -- --smoke-test
class ProbeShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		push_error("Probe requires -- --smoke-test")
		quit(1)
		return
	call_deferred("_probe")

func _percentile(samples: Array[float], fraction: float) -> float:
	var ordered := samples.duplicate()
	ordered.sort()
	return ordered[mini(ordered.size() - 1, int(ordered.size() * fraction))]

func _probe() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(ProbeShell)
	root.add_child(app)
	app.set_process(false)
	var ui = app.view
	var results := {"platform": OS.get_name(), "samples_per_page": 90, "scope": "native UI rendering with character animation; gameplay tick and disk saves excluded", "pages": {}}
	for page in ["expedition", "roster", "camp", "pvp", "settings"]:
		var opened := Time.get_ticks_usec()
		ui._navigate(page)
		await process_frame
		await RenderingServer.frame_post_draw
		var first_paint_ms := (Time.get_ticks_usec() - opened) / 1000.0
		for warmup in 15:
			await process_frame
		var intervals: Array[float] = []
		var last := Time.get_ticks_usec()
		for index in 90:
			if index % 30 == 0:
				ui.motion_feedback._press(ui.refs.close_window)
			await process_frame
			var now := Time.get_ticks_usec()
			intervals.append((now - last) / 1000.0)
			last = now
		var entry := {"first_paint_ms": first_paint_ms, "median_frame_ms": _percentile(intervals, 0.5), "p95_frame_ms": _percentile(intervals, 0.95), "max_frame_ms": intervals.max()}
		results.pages[page] = entry
		print(page, ": ", JSON.stringify(entry))
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
	var file := FileAccess.open("res://.local/artifacts/ui-motion-profile.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results, "\t") + "\n")
	print("PROFILE_COMPLETE")
	quit()
