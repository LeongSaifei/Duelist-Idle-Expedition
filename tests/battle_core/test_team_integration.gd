extends SceneTree

const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const ToolWindow = preload("res://scripts/views/shared/shell/tool_window.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var fixture: Dictionary = Config.load_file("res://tests/fixtures/point_circle/fixture_normal.json")
	check(fixture.errors.is_empty(), "shared battle fixture loads")
	var data: Dictionary = fixture.data
	var definitions: Dictionary = data.classes.duplicate(true)
	var selected: Dictionary = data.placements[0]
	selected["definition"] = {"hp": 877.0}
	var sim := Sim.new()
	check(sim.start(data.map, data.placements, data.classes, data.options).is_empty(), "v28 accepts the game's per-unit override")
	var found := false
	for unit in sim.snapshot().units:
		if unit.id == selected.id:
			found = true
			check(unit.hp == 877.0 and unit.max_hp == 877.0, "PvE unit keeps its own health override")
		else:
			check(unit.max_hp == definitions[unit.class_id].hp, "override does not leak to other units")
	check(found and data.classes == definitions, "shared class definitions remain unchanged")
	for scene in ["res://tools/battle_lab/main.tscn", "res://tools/battle_lab/legacy/battle_lab.tscn", "res://tools/pve/scenes/pve_editor.tscn", "res://tools/pve/scenes/pve_tester.tscn"]:
		root.unfocusable = true
		root.content_scale_size = Vector2i(1280, 160)
		root.size = Vector2i.ONE
		var tool: Control = load(scene).instantiate()
		root.add_child(tool)
		await process_frame
		check(not root.unfocusable, "standalone tool restores focus: " + scene)
		check(root.content_scale_size.y >= 720 and root.size.y >= 720, "standalone tool replaces the camp strip dimensions: " + scene)
		check(not root.transparent_bg, "standalone tool restores opaque drawing: " + scene)
		tool.queue_free()
		await process_frame
	var host := Control.new()
	var embedded := Control.new()
	root.add_child(host)
	host.add_child(embedded)
	root.content_scale_size = Vector2i(760, 440)
	ToolWindow.configure(embedded)
	check(root.content_scale_size == Vector2i(760, 440), "embedded tools do not resize their host window")
	host.queue_free()
	await process_frame
	print("TEAM_INTEGRATION: %d checks, %d failures" % [checks, failures])
	quit(failures)
