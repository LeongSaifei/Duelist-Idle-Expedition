extends SceneTree
## Native animated-texture gallery: all canonical gestures, plus small button examples.
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Player = preload("res://scripts/views/shared/icons/icon_animation_player.gd")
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
	Engine.max_fps = 60
	var focused := OS.get_cmdline_user_args().has("--focus")
	var keys: Array = ["coin","wood","iron","hide","dust","ash","amber","metal","recruit","refresh","book","forge","start","reward","save","settings"] if focused else UI.ICONS.keys()
	var columns := 8 if focused else 9
	var bottom := 378 if focused else 1040
	var dimensions := Vector2i(1180,510) if focused else Vector2i(1300,1180)
	var frames_dir := "res://.local/artifacts/icon-redesign/focus-frames" if focused else "res://.local/artifacts/icon-redesign/animation-frames"
	root.content_scale_size = dimensions
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = dimensions
	var canvas := Control.new()
	canvas.theme = UI.create()
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = UI.BG
	backdrop.size = dimensions
	canvas.add_child(backdrop)
	_label(canvas, "武士旅团 · %d 枚独立图标动画" % UI.ICONS.size(), Vector2(28, 16), 24)
	_label(canvas, "逐个部件绘制 / 悬停播放一次 / 离开恢复静态 / 点击可重播 / 每个按钮独立播放", Vector2(28, 54), 14, UI.MUTED)
	var metadata: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/icons/_generated/frames/manifest.json"))
	var index := 0
	for key in keys:
		var origin := Vector2(28 + (index % columns) * 139, 94 + (index / columns) * 132)
		var button := Button.new()
		button.position = origin
		button.size = Vector2(128, 92)
		button.theme_type_variation = "QuietButton"
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.expand_icon = true
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_theme_constant_override("icon_max_width", 48)
		button.tooltip_text = metadata[key].gesture
		canvas.add_child(button)
		var player := Player.new()
		player.configure(button, "icon", key)
		players.append(player)
		button.mouse_entered.connect(func(): player.play())
		_label(canvas, str(metadata[key].caption) + " / " + key, origin + Vector2(2, 98), 12)
		index += 1
	_label(canvas, "游戏原生尺寸示例（20 px）：", Vector2(28, bottom), 14, UI.ORANGE)
	for pair in [["start", "出征"], ["refresh", "刷新天赋"], ["save", "保存"], ["book", "图鉴"], ["forge", "锻造"], ["settings", "设置"]]:
		var button := Button.new()
		button.text = pair[1]
		button.position = Vector2(28 + (players.size() - keys.size()) * (184 if focused else 205), bottom + 34)
		button.size = Vector2(168 if focused else 184, 44)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 20)
		canvas.add_child(button)
		var player := Player.new()
		player.configure(button, "icon", pair[0])
		players.append(player)
	DirAccess.make_dir_recursive_absolute(frames_dir)
	var recorded := 0
	for frame in 228:
		if frame in [24, 120]:
			for player in players:
				player.play()
		await process_frame
		await RenderingServer.frame_post_draw
		if frame == 40:
			print("Native atlas playback frame: ", players[1].current_frame)
			root.get_texture().get_image().save_png("res://.local/artifacts/icon-redesign/animation-preview.png")
		if frame % 3 == 0:
			root.get_texture().get_image().save_png(frames_dir + "/frame-%03d.png" % recorded)
			recorded += 1
	print("One-shot final frame: ", players[1].current_frame)
	print("ICON_GALLERY_COMPLETE frames=", recorded)
	quit()
