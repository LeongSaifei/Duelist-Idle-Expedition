extends Node2D
const Typography = preload("res://scripts/views/typography.gd")

const WORLD_WIDTH := 6000.0
const DemoPlayer = preload("res://scripts/backgrounds/demo_player.gd")
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
const CATALOG := Paths.CATALOG
var _catalog: Array = []
var _gallery: PanelContainer
var _grid: GridContainer
var _zone: Label
var _progress: ProgressBar
var _filter_picker: OptionButton
@onready var player: DemoPlayer = $Player
@onready var camera: Camera2D = $Camera2D


func _ready() -> void:
	var window := get_window()
	window.title = "远征旅途 · 横版 2D 场景"
	window.borderless = false
	window.always_on_top = false
	window.unresizable = false
	window.transparent = false
	window.transparent_bg = false
	window.content_scale_size = Vector2i(1280, 720)
	window.size = Vector2i(1280, 720)
	window.move_to_center()
	_catalog = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))["assets"]
	_build_hud()
	if "--smoke-test" in OS.get_cmdline_user_args():
		_smoke_test.call_deferred()


func _process(_delta: float) -> void:
	camera.position.x = clampf(player.position.x + 160, 640, WORLD_WIDTH - 640)
	var zone := "01  山间参道"
	if player.position.x > 4000:
		zone = "03  宿场町"
	elif player.position.x > 2000:
		zone = "02  神社与竹林"
	_zone.text = zone
	_progress.value = player.position.x / WORLD_WIDTH * 100


func _unhandled_key_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_G:
		_gallery.visible = not _gallery.visible
		player.controls_enabled = not _gallery.visible
	elif event.physical_keycode == KEY_ESCAPE:
		_gallery.hide()
		player.controls_enabled = true
	elif event.physical_keycode == KEY_R:
		_reset()


func _reset() -> void:
	player.position = Vector2(350, 560)
	player.velocity = Vector2.ZERO
	camera.position = Vector2(640, 360)
	camera.reset_smoothing()


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.13, 0.13, 0.88)
	style.border_color = Color(0.72, 0.67, 0.48, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func _build_hud() -> void:
	var ui_theme: Theme = preload("res://assets/ui/game_theme.tres")
	var canvas := CanvasLayer.new()
	canvas.layer = 20
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.theme = ui_theme
	panel.position = Vector2(28, 22)
	panel.size = Vector2(1224, 80)
	panel.add_theme_stylebox_override("panel", _panel_style())
	canvas.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	var title := Label.new()
	title.text = "旅途场景  /  山路到宿场"
	Typography.apply(title, &"display")
	title.add_theme_color_override("font_color", Color("e4d1a0"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_zone = Label.new()
	Typography.apply(_zone, &"body")
	_zone.custom_minimum_size.x = 165
	row.add_child(_zone)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size = Vector2(145, 14)
	_progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.show_percentage = false
	row.add_child(_progress)
	var gallery_button := Button.new()
	gallery_button.text = "素材图鉴  G"
	gallery_button.focus_mode = Control.FOCUS_NONE
	gallery_button.pressed.connect(func():
		_gallery.visible = not _gallery.visible
		player.controls_enabled = not _gallery.visible)
	row.add_child(gallery_button)
	var hint := Label.new()
	hint.theme = ui_theme
	hint.position = Vector2(36, 682)
	hint.text = "A / D 或 ← → 行走     空格 跳跃     R 回到起点     G 素材图鉴     98 个独立素材 · 四层视差"
	Typography.apply(hint, &"caption")
	hint.add_theme_color_override("font_shadow_color", Color("192924"))
	hint.add_theme_constant_override("shadow_offset_x", 1)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	canvas.add_child(hint)
	_gallery = PanelContainer.new()
	_gallery.theme = ui_theme
	_gallery.position = Vector2(60, 116)
	_gallery.size = Vector2(1160, 548)
	_gallery.add_theme_stylebox_override("panel", _panel_style())
	_gallery.hide()
	canvas.add_child(_gallery)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_gallery.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var heading := Label.new()
	Typography.apply(heading, &"heading")
	heading.text = "背景素材图鉴 · 可拖入场景的 Sprite2D"
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	_filter_picker = OptionButton.new()
	var filter := _filter_picker
	filter.focus_mode = Control.FOCUS_NONE
	for label in ["全部 98", "远景 far", "中景 mid", "前景 near", "城镇 town", "装饰 deco"]:
		filter.add_item(label)
	filter.item_selected.connect(func(index: int): _fill_gallery(["", "far", "mid", "near", "town", "deco"][index]))
	header.add_child(filter)
	var close := Button.new()
	close.text = "关闭 Esc"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func():
		_gallery.hide()
		player.controls_enabled = true)
	header.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 7
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_fill_gallery("")


func _fill_gallery(category: String) -> void:
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	for asset in _catalog:
		if not category.is_empty() and not asset["id"].begins_with(category + "/"):
			continue
		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(150, 128)
		card.tooltip_text = asset["scene"]
		_grid.add_child(card)
		var texture := TextureRect.new()
		texture.texture = load(asset["animation"])
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		texture.custom_minimum_size = Vector2(150, 92)
		card.add_child(texture)
		var label := Label.new()
		label.text = asset["label"]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(label, &"caption")
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(label)


func _smoke_test() -> void:
	var failures := 0
	await get_tree().create_timer(0.2).timeout
	if not player.is_on_floor():
		failures += 1
	var start_x := player.position.x
	var far_before: float = $Far.get_child(0).get_global_transform_with_canvas().origin.x
	var middle_before: float = $Middle.get_child(0).get_global_transform_with_canvas().origin.x
	var near_before: float = $Foreground.get_child(0).get_global_transform_with_canvas().origin.x
	Input.action_press("background_right")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("background_right")
	if player.position.x < start_x + 300 or player.sprite.animation != "run":
		failures += 1
	var far_delta: float = absf($Far.get_child(0).get_global_transform_with_canvas().origin.x - far_before)
	var middle_delta: float = absf($Middle.get_child(0).get_global_transform_with_canvas().origin.x - middle_before)
	var near_delta: float = absf($Foreground.get_child(0).get_global_transform_with_canvas().origin.x - near_before)
	if not (middle_delta > 30 and far_delta < middle_delta * 0.5 and near_delta > middle_delta):
		failures += 1
	Input.action_press("background_jump")
	await get_tree().create_timer(0.12).timeout
	Input.action_release("background_jump")
	if player.is_on_floor() or player.position.y > 530:
		failures += 1
	await get_tree().create_timer(0.9).timeout
	if not player.is_on_floor() or absf(player.position.y - 560) > 2:
		failures += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.local/artifacts"))
	for index in range(3):
		player.position = Vector2([640, 3000, 5200][index], 560)
		camera.position.x = clampf(player.position.x + 160, 640, WORLD_WIDTH - 640)
		camera.reset_smoothing()
		await get_tree().create_timer(0.2).timeout
		await RenderingServer.frame_post_draw
		if get_viewport().get_texture().get_image().save_png("res://.local/artifacts/background-zone-%d.png" % (index + 1)) != OK:
			failures += 1
	_gallery.show()
	player.controls_enabled = false
	_filter_picker.select(4)
	_fill_gallery("town")
	if _grid.get_child_count() != 15:
		failures += 1
	await RenderingServer.frame_post_draw
	if get_viewport().get_texture().get_image().save_png("res://.local/artifacts/background-gallery.png") != OK:
		failures += 1
	_gallery.hide()
	player.controls_enabled = true
	player.position.x = -100
	await get_tree().physics_frame
	await get_tree().process_frame
	if player.position.x < 96:
		failures += 1
	player.position.x = WORLD_WIDTH + 100
	await get_tree().physics_frame
	await get_tree().process_frame
	if player.position.x > player.max_x:
		failures += 1
	_reset()
	await get_tree().process_frame
	if camera.position.x != 640 or player.position.x != 350:
		failures += 1
	print("BACKGROUND_SCENE_COMPLETE assets=%d failures=%d" % [_catalog.size(), failures])
	get_tree().quit(0 if failures == 0 else 1)
