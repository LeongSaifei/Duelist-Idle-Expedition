extends SceneTree
## Godot --path . --script tools/ui/preview_samurai_theme.gd -- --smoke-test
## Uses the shell's isolated smoke-test storage; never loads player progress.
const UI = preload("res://scripts/views/ui_theme.gd")
class PreviewShell extends "res://scripts/main.gd":
	func _run_smoke() -> void:
		pass

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--smoke-test"):
		push_error("Preview requires -- --smoke-test to isolate player storage")
		quit(1)
		return
	call_deferred("_render")

func _settle() -> void:
	for index in 4:
		await process_frame
	await RenderingServer.frame_post_draw

func _render() -> void:
	var app: Control = load("res://scenes/main.tscn").instantiate()
	app.set_script(PreviewShell)
	root.add_child(app)
	app.set_process(false)
	var ui = app.view
	ui.motion_feedback.set_enabled(false)
	var entries: Array = []
	for page in ["expedition", "roster", "camp", "pvp", "settings"]:
		ui._navigate(page)
		await _settle()
		entries.append([ui.PAGE_NAMES[page], ImageTexture.create_from_image(ui.management_window.get_texture().get_image())])
	ui._navigate("roster")
	ui.pages.roster.show_monsters(true)
	await _settle()
	entries.append(["怪物图鉴", ImageTexture.create_from_image(ui.management_window.get_texture().get_image())])
	ui._show_help()
	await _settle()
	entries.append(["确认与说明弹窗", ImageTexture.create_from_image(ui.dialog_window.get_texture().get_image())])
	ui._close_modal()
	ui._return_to_camp()
	ui._set_compact(true)
	await _settle()
	entries.append(["悬浮窗", ImageTexture.create_from_image(root.get_texture().get_image())])
	ui._set_compact(false)
	ui.management_window.hide()
	ui.dialog_window.hide()
	ui.hide()
	var preview_window := Window.new()
	preview_window.title = "武士旅团 · 统一界面预览"
	preview_window.size = Vector2i(1500, 1060)
	preview_window.content_scale_size = Vector2i(1500, 1060)
	preview_window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	preview_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.add_child(preview_window)
	preview_window.show()
	var board := Control.new()
	board.theme = UI.create()
	preview_window.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = UI.BG
	background.size = Vector2(1500, 1060)
	board.add_child(background)
	var title := Label.new()
	title.text = "武士旅团 · 全界面统一预览"
	title.position = Vector2(28, 16)
	title.theme_type_variation = "DisplayLabel"
	board.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "纸色底面 / 墨色正文 / 朱红主操作 / 同一套字体、边框与图标"
	subtitle.position = Vector2(28, 56)
	subtitle.add_theme_color_override("font_color", UI.MUTED)
	board.add_child(subtitle)
	for index in entries.size():
		var origin := Vector2(28 + (index % 3) * 488, 104 + (index / 3) * 312)
		var label := Label.new()
		label.text = entries[index][0]
		label.position = origin
		label.theme_type_variation = "SectionLabel"
		board.add_child(label)
		var panel := PanelContainer.new()
		panel.position = origin + Vector2(0, 28)
		panel.size = Vector2(466, 268)
		panel.add_theme_stylebox_override("panel", preload("res://assets/ui/samurai/paper_8.tres"))
		board.add_child(panel)
		var preview := TextureRect.new()
		preview.texture = entries[index][1]
		preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panel.add_child(preview)
	await _settle()
	var result := preview_window.get_texture().get_image().save_png("res://docs/UI/samurai-theme-preview.png")
	print("Theme preview saved: ", result)
	quit(result)
