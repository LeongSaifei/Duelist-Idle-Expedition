extends SceneTree
## Render the generated collection without loading or changing a player save.
const Data = preload("res://scripts/models/game_data.gd")
const Contract = preload("res://scripts/contracts/achievement_contract.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Badge = preload("res://scripts/views/codex/achievement_badge.gd")

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Use a graphical Godot renderer to capture the achievement sheet.")
		quit(1)
		return
	root.size = Vector2i(1200, 870)
	root.content_scale_size = Vector2i(1200, 870)
	root.transparent_bg = false
	var surface := ColorRect.new()
	surface.color = Color("ded0af")
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	surface.theme = UI.create()
	root.add_child(surface)
	var heading := Label.new()
	heading.text = "旅途成就 · 简约武士像素图标"
	UI.Typography.apply(heading, &"display")
	heading.position = Vector2(28, 18)
	surface.add_child(heading)
	var entries:=Data.ACHIEVEMENTS.filter(func(entry):return not bool(entry.get("hidden",false)))
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var card := Panel.new()
		card.position = Vector2(24 + (index % 5) * 232, 68 + (index / 5) * 260)
		card.size = Vector2(220, 246)
		card.add_theme_stylebox_override("panel", UI.ornament("eee4cc", "b6a17c", 8))
		surface.add_child(card)
		var badge := Badge.new()
		badge.position = Vector2(18, 10)
		badge.size = Vector2(184, 184)
		card.add_child(badge)
		badge.apply_state(str(entry.id), Contract.PlaqueState.CLAIMED, false)
		badge.set_motion_enabled(false)
		var caption := Label.new()
		caption.text = str(entry.name)
		caption.position = Vector2(8, 196)
		caption.size = Vector2(204, 30)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.Typography.apply(caption, &"heading")
		card.add_child(caption)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts")
	var error := root.get_texture().get_image().save_png("res://.local/artifacts/achievement-icons-simple.png")
	print("ACHIEVEMENT_SHEET_CAPTURE error=", error)
	quit(error)
