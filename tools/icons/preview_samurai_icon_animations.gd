extends SceneTree
## Native animated-texture gallery: all 45 gestures, plus small button examples.
const UI = preload("res://scripts/views/ui_theme.gd")
const Player = preload("res://scripts/views/icon_animation_player.gd")
var players: Array = []

func _initialize() -> void:
	call_deferred("_render")

func _label(host: Node, text: String, point: Vector2, size := 14, tint: Color = UI.INK) -> void:
	var label := Label.new()
	label.text = text
	label.position = point
	label.add_theme_font_override("font", UI.Typography.ROLES[UI.Typography.role_for_size(size)].font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	host.add_child(label)

func _render() -> void:
	root.content_scale_size = Vector2i(1300, 880)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1300, 880)
	var canvas := Control.new()
	canvas.theme = UI.create()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = UI.BG
	backdrop.size = Vector2(1300, 880)
	canvas.add_child(backdrop)
	_label(canvas, "武士旅团 · 45 枚独立图标动画", Vector2(28, 16), 24)
	_label(canvas, "逐个部件绘制 / 悬停播放一次 / 离开恢复静态 / 点击可重播 / 每个按钮独立播放", Vector2(28, 54), 14, UI.MUTED)
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/icons/frames/manifest.json"))
	var index := 0
	for key in metadata:
		var origin := Vector2(28 + (index % 9) * 139, 94 + (index / 9) * 132)
		var button := Button.new()
		button.position = origin
		button.size = Vector2(128, 92)
		button.theme_type_variation = "QuietButton"
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.add_theme_constant_override("icon_max_width", 48)
		button.tooltip_text = metadata[key].gesture
		canvas.add_child(button)
		var player := Player.new()
		player.configure(button, "icon", key)
		players.append(player)
		button.mouse_entered.connect(func(): player.play())
		_label(canvas, str(metadata[key].caption) + " / " + key, origin + Vector2(2, 98), 12)
		index += 1
	_label(canvas, "游戏原生尺寸示例（20 px）：", Vector2(28, 766), 14, UI.ORANGE)
	for pair in [["weapon", "出征"], ["save", "保存"], ["settings", "设置"], ["book", "图鉴"], ["forge", "强化"], ["camp", "营火"]]:
		var button := Button.new()
		button.text = pair[1]
		button.position = Vector2(28 + (players.size() - 45) * 205, 800)
		button.size = Vector2(184, 44)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 20)
		canvas.add_child(button)
		var player := Player.new()
		player.configure(button, "icon", pair[0])
		players.append(player)
	DirAccess.make_dir_recursive_absolute("res://.local/artifacts/icon-motion-frames")
	var recorded := 0
	for frame in 228:
		if frame in [24, 120]:
			for player in players:
				player.play()
		await process_frame
		await RenderingServer.frame_post_draw
		if frame == 55:
			print("Native atlas playback frame: ", players[1].texture.current_frame)
			root.get_texture().get_image().save_png("res://docs/UI/icon-animation-preview.png")
		if frame % 3 == 0:
			root.get_texture().get_image().save_png("res://.local/artifacts/icon-motion-frames/frame-%03d.png" % recorded)
			recorded += 1
	print("One-shot final frame: ", players[1].texture.current_frame)
	print("ICON_GALLERY_COMPLETE frames=", recorded)
	quit()
