extends Control

const CATALOG := "res://assets/animations/characters/catalog.json"

var roles: Array = []
var character_picker: OptionButton
var action_picker: OptionButton
var sprite: AnimatedSprite2D
var stage: Panel
var details: Label
var play_button: Button
var _playing := true


func _ready() -> void:
	# This independent preview must not inherit the game's 160px transparent dock.
	var window := get_window()
	window.title = "Sprite Animation Preview"
	window.borderless = false
	window.always_on_top = false
	window.unresizable = false
	window.transparent = false
	window.transparent_bg = false
	window.content_scale_size = Vector2i(1280, 800)
	window.size = Vector2i(1280, 800)
	window.move_to_center()
	roles = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))["roles"]
	_build_ui()
	for role in roles:
		character_picker.add_item(role["id"])
	_select_character(0)
	if "--smoke-test" in OS.get_cmdline_user_args():
		_smoke_test.call_deferred()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("172332")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	margin.add_child(layout)
	var title := Label.new()
	title.text = GameText.interface("sprite_animation_preview.build_ui.title_text")
	title.add_theme_font_size_override("font_size", 24)
	layout.add_child(title)
	character_picker = OptionButton.new()
	character_picker.item_selected.connect(_select_character)
	layout.add_child(character_picker)
	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 12)
	layout.add_child(toolbar)
	action_picker = OptionButton.new()
	action_picker.custom_minimum_size.x = 230
	action_picker.item_selected.connect(_select_action)
	toolbar.add_child(action_picker)
	play_button = Button.new()
	play_button.text = GameText.interface("sprite_animation_preview.build_ui.play_button_text")
	play_button.pressed.connect(_toggle_playback)
	toolbar.add_child(play_button)
	var replay := Button.new()
	replay.text = GameText.interface("sprite_animation_preview.build_ui.replay_text")
	replay.pressed.connect(_restart)
	toolbar.add_child(replay)
	var mirror := CheckButton.new()
	mirror.text = GameText.interface("sprite_animation_preview.build_ui.mirror_text")
	mirror.toggled.connect(func(enabled: bool): sprite.flip_h = enabled)
	toolbar.add_child(mirror)
	var scale_label := Label.new()
	scale_label.text = GameText.interface("sprite_animation_preview.build_ui.scale_label_text")
	toolbar.add_child(scale_label)
	var zoom := HSlider.new()
	zoom.min_value = 1
	zoom.max_value = 6
	zoom.step = 1
	zoom.value = 3
	zoom.custom_minimum_size.x = 100
	zoom.value_changed.connect(func(value: float): sprite.scale = Vector2.ONE * value)
	toolbar.add_child(zoom)
	var speed_label := Label.new()
	speed_label.text = GameText.interface("sprite_animation_preview.build_ui.speed_label_text")
	toolbar.add_child(speed_label)
	var speed := HSlider.new()
	speed.min_value = 0.25
	speed.max_value = 2
	speed.step = 0.25
	speed.value = 1
	speed.custom_minimum_size.x = 100
	speed.value_changed.connect(func(value: float): sprite.speed_scale = value)
	toolbar.add_child(speed)
	stage = Panel.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.clip_contents = true
	var style := StyleBoxFlat.new()
	style.bg_color = Color("293c4c")
	stage.add_theme_stylebox_override("panel", style)
	layout.add_child(stage)
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * 3
	stage.add_child(sprite)
	stage.resized.connect(func(): sprite.position = stage.size / 2)
	details = Label.new()
	layout.add_child(details)
	var hint := Label.new()
	hint.text = GameText.interface("sprite_animation_preview.build_ui.hint_text")
	layout.add_child(hint)


func _select_character(index: int) -> void:
	var role: Dictionary = roles[index]
	sprite.sprite_frames = load(role["resource"])
	action_picker.clear()
	var idle_index := 0
	for action in role["animations"]:
		if action["name"] == "idle":
			idle_index = action_picker.item_count
		action_picker.add_item(action["name"])
	action_picker.select(idle_index)
	_select_action(idle_index)


func _select_action(index: int) -> void:
	var role: Dictionary = roles[character_picker.selected]
	var action: Dictionary = role["animations"][index]
	sprite.stop()
	sprite.play(action["name"])
	if not _playing:
		sprite.pause()
	details.text = GameText.interface("sprite_animation_preview.select_action.details_text") % [
		role["name"], action["name"], action["frame_count"],
		action["frame_size"][0], action["frame_size"][1], action["fps"],
		GameText.interface("sprite_animation_preview.select_action") if action["loop"] else GameText.interface("sprite_animation_preview.select_action_2")]


func _toggle_playback() -> void:
	_playing = not _playing
	play_button.text = GameText.interface("sprite_animation_preview.build_ui.play_button_text") if _playing else GameText.interface("sprite_animation_preview.toggle_playback.play_button_text")
	if _playing:
		sprite.play()
	else:
		sprite.pause()


func _restart() -> void:
	_select_action(action_picker.selected)


func _smoke_test() -> void:
	for index in range(roles.size()):
		character_picker.select(index)
		_select_character(index)
		for action_index in range(action_picker.item_count):
			action_picker.select(action_index)
			_select_action(action_index)
			if sprite.sprite_frames.get_frame_count(sprite.animation) < 1 or details.text.is_empty():
				get_tree().quit(1)
				return
	character_picker.select(0)
	_select_character(0)
	_toggle_playback()
	_toggle_playback()
	_restart()
	await get_tree().create_timer(0.25).timeout
	await RenderingServer.frame_post_draw
	if get_window().content_scale_size != Vector2i(1280, 800) or stage.size.y < 300:
		push_error("Animation preview inherited dock dimensions")
		get_tree().quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.local/artifacts"))
	var result := get_viewport().get_texture().get_image().save_png("res://.local/artifacts/sprite-animation-preview.png")
	print("SPRITE_PREVIEW_COMPLETE roles=%d screenshot=%s" % [roles.size(), error_string(result)])
	get_tree().quit(0 if result == OK else 1)
