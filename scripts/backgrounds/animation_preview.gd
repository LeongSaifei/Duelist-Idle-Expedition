extends Node2D
## All 98 assets, paginated, with original/animated comparisons in each card.
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
const PAGE_SIZE := 12
const Typography = preload("res://scripts/views/shared/typography.gd")
const FEATURED := ["deco/flowers", "deco/grass", "deco/leaves", "deco/moss_rock"]
var _assets: Array = []
var _filtered: Array = []
var _page := 0
var _cards: Node2D
var _page_label: Label
var _picker: OptionButton
var _life_mode := false
var _page_size := PAGE_SIZE
var _columns := 4

func _ready() -> void:
	var window := get_window()
	_life_mode = "--town-life" in OS.get_cmdline_user_args()
	if _life_mode:
		_page_size = 15
		_columns = 5
	window.title = GameText.interface("animation_preview.ready.window_title")
	window.borderless = false
	window.always_on_top = false
	window.unresizable = false
	window.transparent = false
	window.transparent_bg = false
	window.content_scale_size = Vector2i(1400, 880)
	window.size = Vector2i(1400, 880)
	window.move_to_center()
	_assets = JSON.parse_string(FileAccess.get_file_as_string(Paths.MANIFEST))["assets"]
	_label(self, GameText.interface("animation_preview.ready") if _life_mode else GameText.interface("animation_preview.ready_2"), Vector2(24, 14), true)
	_label(self, GameText.interface("animation_preview.ready_3") if _life_mode else GameText.interface("animation_preview.ready_4"), Vector2(24, 49))
	var controls := HBoxContainer.new()
	controls.position = Vector2(24, 84)
	controls.add_theme_constant_override("separation", 16)
	add_child(controls)
	var picker := OptionButton.new()
	_picker = picker
	for title in [GameText.interface("animation_preview.ready_5"), GameText.interface("animation_preview.ready_6"), GameText.interface("animation_preview.ready_7"), GameText.interface("animation_preview.ready_8"), GameText.interface("animation_preview.ready_9"), GameText.interface("animation_preview.ready_10"), GameText.interface("animation_preview.ready_11")]:
		picker.add_item(title)
	picker.item_selected.connect(func(i: int): _filter(["featured", "", "far", "mid", "near", "town", "deco"][i]))
	controls.add_child(picker)
	for direction in [-1, 1]:
		var button := Button.new()
		button.text = GameText.interface("animation_preview.ready.button_text") if direction == -1 else GameText.interface("animation_preview.ready_12")
		button.pressed.connect(func():
			_page = posmod(_page + direction, maxi(1, ceili(_filtered.size() / float(_page_size))))
			_show_page())
		controls.add_child(button)
	_page_label = Label.new()
	Typography.apply(_page_label, &"body")
	_page_label.add_theme_color_override("font_color", Color("293b31"))
	controls.add_child(_page_label)
	_cards = Node2D.new()
	add_child(_cards)
	if _life_mode:
		picker.select(5)
	_filter("town" if _life_mode else "featured")
	if "--smoke-test" in OS.get_cmdline_user_args():
		if _life_mode:
			_capture_life.call_deferred()
		else:
			_capture.call_deferred()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1400, 880), Color("c7d9ce"))

func _filter(category: String) -> void:
	_filtered.clear()
	if category == "featured":
		for id in FEATURED:
			for entry in _assets:
				if entry.id == id:
					_filtered.append(entry)
	else:
		for entry in _assets:
			if category.is_empty() or entry.id.begins_with(category + "/"):
				_filtered.append(entry)
	_page = 0
	_show_page()

func _show_page() -> void:
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	_page_label.text = GameText.interface("animation_preview.show_page.page_label_text") % [_page + 1, maxi(1, ceili(_filtered.size() / float(_page_size))), _filtered.size()]
	for i in mini(_page_size, _filtered.size() - _page * _page_size):
		var asset: Dictionary = _filtered[_page * _page_size + i]
		var card := Node2D.new()
		var cell_width := 1376.0 / _columns
		card.position = Vector2(24 + (i % _columns) * cell_width, 135 + (i / _columns) * 244)
		_cards.add_child(card)
		_label(card, asset.label, Vector2(4, 0))
		_label(card, GameText.interface("animation_preview.show_page"), Vector2(26, 25))
		var original := load(Paths.STATIC + asset.id + ".tres") as Texture2D
		for column in 2:
			var sprite := Sprite2D.new()
			sprite.texture = original if column == 0 else load(asset.texture)
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			sprite.offset.y = -original.get_height() / 2.0
			sprite.position = Vector2(cell_width * (0.22 if column == 0 else 0.72), 219)
			sprite.scale = Vector2.ONE * minf((cell_width * 0.44) / original.get_width(), 160.0 / original.get_height())
			card.add_child(sprite)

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
	_picker.select(1)
	_filter("")
	for page in ceili(_filtered.size() / float(_page_size)):
		_page = page
		_show_page()
		var page_hashes := {}
		for i in 3:
			await get_tree().create_timer(0.30).timeout
			await RenderingServer.frame_post_draw
			var screenshot := get_viewport().get_texture().get_image()
			page_hashes[hash(screenshot.get_data())] = true
			if i == 0:
				screenshot.save_png(folder + "all-page-%02d.png" % page)
		if page_hashes.size() < 2:
			failures += 1
	print("BACKGROUND_ANIMATION_PREVIEW_COMPLETE assets=98 distinct_frames=%d failures=%d" % [hashes.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)

func _capture_life() -> void:
	var folder := "res://.local/artifacts/town-life/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var hashes := {}
	for i in 48:
		await get_tree().create_timer(0.125).timeout
		await RenderingServer.frame_post_draw
		var screenshot := get_viewport().get_texture().get_image()
		hashes[hash(screenshot.get_data())] = true
		screenshot.save_png(folder + "preview-%02d.png" % i)
	print("TOWN_LIFE_RENDER_COMPLETE assets=%d distinct_frames=%d" % [_filtered.size(), hashes.size()])
	get_tree().quit(0 if _filtered.size() == 15 and hashes.size() >= 30 else 1)
