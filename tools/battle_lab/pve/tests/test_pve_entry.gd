extends SceneTree
var checks := 0
var failures: Array[String] = []
var out_path := "user://pve_entry.json"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_path = arg.substr(6)
	call_deferred("run")

func check_case(label: String, ok: bool) -> void:
	checks += 1
	if not ok: failures.append(label)
	print("PASS " if ok else "FAIL ", label)

func visible_confirmation(node: Node) -> ConfirmationDialog:
	for dialog in node.find_children("*", "ConfirmationDialog", true, false):
		if dialog.visible: return dialog
	return null

func run() -> void:
	var scene = load("res://tools/battle_lab/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var original := JSON.stringify(scene.data, "", true, true)
	var auto_quit_before := auto_accept_quit
	check_case("entry:test_open", scene.open_pve_tool(false).is_empty())
	await process_frame
	var tester: Control = scene._pve_tool
	check_case("entry:test_visible", tester != null and tester.is_visible_in_tree() and not scene._main_panel.visible)
	tester.back_requested.emit()
	await process_frame
	check_case("entry:test_return", scene._pve_tool == null and scene._main_panel.visible)
	check_case("entry:duel_draft_preserved", original == JSON.stringify(scene.data, "", true, true))
	check_case("entry:editor_open", scene.open_pve_tool(true).is_empty())
	await process_frame
	var editor: Control = scene._pve_tool
	var document: Dictionary = editor.get_document()
	document["name"] = "entry unsaved draft"
	check_case("entry:editor_load", editor.load_document(document).is_empty())
	editor._dirty = true
	check_case("entry:editor_close_guard", not auto_accept_quit)
	scene._on_pve_window_close()
	var dialog := visible_confirmation(editor)
	check_case("entry:dirty_close_prompts", dialog != null)
	if dialog != null:
		dialog.canceled.emit()
	await process_frame
	check_case("entry:cancel_close_keeps_editor", scene._pve_tool == editor and editor.get_document().name == "entry unsaved draft")
	check_case("entry:cancel_clears_quit_intent", not scene._pve_closing)
	editor.request_back()
	dialog = visible_confirmation(editor)
	check_case("entry:dirty_back_prompts", dialog != null)
	if dialog != null:
		check_case("entry:discard_message_truthful", dialog.dialog_text.contains("丢弃"))
		dialog.confirmed.emit()
	await process_frame
	check_case("entry:confirmed_back_returns_duel", scene._pve_tool == null and scene._main_panel.visible)
	check_case("entry:quit_policy_restored", auto_accept_quit == auto_quit_before)
	check_case("entry:duel_after_editor_unchanged", original == JSON.stringify(scene.data, "", true, true))
	root.remove_child(scene)
	scene.free()
	# Standalone editor uses the same close/cancel contract through its scene host.
	var host = load("res://tools/battle_lab/pve/editor.tscn").instantiate()
	root.add_child(host)
	await process_frame
	var standalone_editor: Control = host._tool
	standalone_editor._dirty = true
	host._on_close_requested()
	dialog = visible_confirmation(standalone_editor)
	check_case("entry:standalone_close_prompts", dialog != null)
	if dialog != null: dialog.canceled.emit()
	await process_frame
	check_case("entry:standalone_cancel_clears_intent", not host._closing)
	check_case("entry:standalone_normal_window", root.content_scale_size == Vector2i(1280, 850))
	root.remove_child(host)
	host.free()
	check_case("entry:standalone_quit_policy_restored", auto_accept_quit == auto_quit_before)
	var report := {"checks": checks, "failures": failures, "passed": failures.is_empty()}
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify(report, "  ", true, true))
	print("PVE ENTRY ", checks, " failures=", failures)
	quit(0 if failures.is_empty() else 1)
