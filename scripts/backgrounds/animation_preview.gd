extends Node2D

const Art = preload("res://scripts/views/camp/dock/camp_decoration_art.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
var _assets: Array = []

func _ready() -> void:
	var window := get_window()
	window.title = GameText.interface("animation_preview.ready.window_title")
	window.borderless = false
	window.always_on_top = false
	window.unresizable = false
	window.transparent = false
	window.transparent_bg = false
	window.content_scale_size = Vector2i(1400, 880)
	window.size = Vector2i(1400, 880)
	window.move_to_center()
	_assets = Art.LABELS.keys()
	_label(self, GameText.interface("animation_preview.ready") % _assets.size(), Vector2(24, 18), true)
	for i in _assets.size():
		var kind: String = _assets[i]
		var card := Node2D.new()
		var cell_width := 680.0
		card.position = Vector2(24 + (i % 2) * cell_width, 135 + (i / 2) * 244)
		add_child(card)
		_label(card, Art.LABELS[kind], Vector2(4, 0))
		var animated := Art.animation(kind)
		var original := animated.get_frame_texture(0)
		for column in 2:
			var sprite := Sprite2D.new()
			sprite.texture = original if column == 0 else animated
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.offset.y = -original.get_height() / 2.0
			sprite.position = Vector2(cell_width * (0.22 if column == 0 else 0.72), 219)
			var caption := _label(card, GameText.interface("animation_preview.first_frame" if column == 0 else "animation_preview.animation"), Vector2(0, 25))
			caption.position.x = sprite.position.x - caption.size.x * 0.5
			sprite.scale = Vector2.ONE * minf((cell_width * 0.44) / original.get_width(), 160.0 / original.get_height())
			card.add_child(sprite)
	if "--smoke-test" in OS.get_cmdline_user_args():
		_capture.call_deferred()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1400, 880), Color("c7d9ce"))

func _label(parent: Node, value: String, at: Vector2, title := false) -> Label:
	var label := Label.new()
	label.text = value
	label.position = at
	Typography.apply(label, &"heading" if title else &"body")
	label.add_theme_color_override("font_color", Color("293b31"))
	parent.add_child(label)
	return label

func _capture() -> void:
	var folder := "res://.local/artifacts/background-animation/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var failures := 0
	var hashes := {}
	for i in 8:
		await get_tree().create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var screenshot := get_viewport().get_texture().get_image()
		hashes[hash(screenshot.get_data())] = true
		screenshot.save_png(folder + "preview-%02d.png" % i)
	if hashes.size() < 3:
		failures += 1
	print("BACKGROUND_ANIMATION_PREVIEW_COMPLETE assets=%d distinct_frames=%d failures=%d" % [_assets.size(), hashes.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)
