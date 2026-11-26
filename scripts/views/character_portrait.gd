extends PanelContainer
## Shared visual-only animation player. No recruitment or battle actions.
signal page_requested(direction: int)
const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")
@onready var title: Label = $Content/Title
@onready var subtitle: Label = $Content/Subtitle
@onready var badge: Label = $Content/Badge
@onready var stage: PanelContainer = $Content/Stage
@onready var preview: Control = $Content/Stage/Preview
@onready var action_picker: OptionButton = $Content/ActionRow/Action
@onready var replay: Button = $Content/ActionRow/Replay
@onready var extras: HBoxContainer = $Content/ActionRow/Extras
@onready var playback: Button = $Content/Navigation/Playback
@onready var speed: OptionButton = $Content/Navigation/Speed
@onready var navigation: HBoxContainer = $Content/Navigation
@onready var previous: Button = $Content/Navigation/Previous
@onready var next: Button = $Content/Navigation/Next
@onready var page_number: Label = $Content/Navigation/Page
@onready var animation_info: Label = $Content/AnimationInfo
var library: RefCounted
var character_id := ""
var compact_surface := false
var idle_only := false
var paused := false
var motion_enabled := true
var residence_mode := false
var demo_actions: Array[String] = []
var demo_index := 0
var showing_cover := false
var cover_layer: Control
var cover_image: TextureRect
var mode_toggle: Button
var demo_badge: Label

const NON_BODY_DEMO_ACTIONS := [
	"death", "dead", "die", "hurt", "hit", "hit_white_silhouette",
	"arrow_move", "arrow_static", "spear", "spear_move", "orb_move", "orb_explode",
	"bolt_move", "shell_move", "shell_explode", "bottle_move", "bottle_impact",
	"dart_move", "bombmove", "bombexplode", "vanish",
	"jump", "fall", "run", "run_fast", "runfast", "walk", "move",
	"going_up", "going_down", "hover", "float", "crouch", "slide", "roll", "smoke",
]

func _ready() -> void:
	action_picker.item_selected.connect(func(_index): play_selected())
	replay.pressed.connect(play_selected)
	playback.pressed.connect(func():
		paused = not paused
		sync_motion())
	speed.item_selected.connect(func(index): preview.actor.speed_scale = [0.5, 1.0, 2.0][index])
	previous.pressed.connect(func(): page_requested.emit(-1))
	next.pressed.connect(func(): page_requested.emit(1))
	preview.actor.animation_finished.connect(_on_actor_animation_finished)
	for btn in [replay, playback, previous, next, action_picker, speed]:
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func set_character(source: RefCounted, id: String, include_effects := false, force := false) -> void:
	if not force and library == source and character_id == id:
		return
	library = source
	character_id = id
	preview.set_visual(library, id)
	action_picker.set_meta("visual_id", id)
	action_picker.clear()
	demo_actions.clear()
	demo_index = 0
	var chosen := 0
	var default_name := str(library.default_action(id))
	var sprite_frames: SpriteFrames = library.frames(id)
	for entry in library.entries[id].animations:
		var index := action_picker.item_count
		action_picker.add_item(str(Library.ACTIONS.get(entry.name, entry.name)))
		action_picker.set_item_metadata(index, str(entry.name))
		var ename := str(entry.name)
		if ename == default_name:
			chosen = index
		elif ename not in NON_BODY_DEMO_ACTIONS and (sprite_frames == null or not sprite_frames.get_animation_loop(ename)):
			demo_actions.append(ename)
	if include_effects:
		for effect in library.effects(id):
			for entry in effect.animations:
				action_picker.add_item("特效 · " + str(effect.name) + " / " + str(Library.ACTIONS.get(entry.name, entry.name)))
				action_picker.set_item_metadata(action_picker.item_count - 1, str(effect.id) + "::" + str(entry.name))
	action_picker.select(chosen)
	play_selected()
	_sync_residence_cover()

func play_selected() -> void:
	if library == null or action_picker.selected < 0:
		return
	var value: String = library.default_action(character_id) if idle_only else str(action_picker.get_selected_metadata())
	var id := value.get_slice("::", 0) if value.contains("::") else character_id
	var action := value.get_slice("::", 1) if value.contains("::") else value
	preview.set_visual(library, id)
	preview.play_action(action)
	preview.actor.speed_scale = [0.5, 1.0, 2.0][speed.selected]
	var frames: SpriteFrames = preview.actor.sprite_frames
	animation_info.text = "%d 帧 · %s fps · %s" % [frames.get_frame_count(action), frames.get_animation_speed(action), "循环" if frames.get_animation_loop(action) else "单次"]
	action_picker.tooltip_text = action_picker.get_item_text(action_picker.selected)
	sync_motion()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	stage.set_motion_enabled(enabled)
	sync_motion()

func sync_motion() -> void:
	preview.set_motion_enabled(motion_enabled and not paused)
	playback.tooltip_text = "继续播放" if paused else "暂停播放"
	UI.button_icon(playback, "play" if paused else "pause")

func adapt(short: bool, narrow := false) -> void:
	stage.custom_minimum_size.y = 64 if short else 24
	$Content.add_theme_constant_override("separation",4 if short else 6)
	if short != compact_surface:
		compact_surface = short
		add_theme_stylebox_override("panel",UI.ornament("f5efdf","b6a17c",8 if short else 12))
	# Keep actions reachable at minimum window height; trim secondary text first.
	navigation.visible = not idle_only
	badge.visible = not short
	subtitle.visible = not short
	title.theme_type_variation = "HeadingLabel" if short else "DisplayLabel"
	speed.visible = not narrow
	animation_info.visible = false


func use_residence_stage() -> void:
	residence_mode = true
	stage.ground_ratio = 0.80
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("e6decb")
	frame.set_border_width_all(0)
	frame.border_width_top = 1
	frame.border_color = Color(0.24, 0.17, 0.10, 0.14)
	frame.set_corner_radius_all(3)
	frame.set_content_margin_all(1)
	stage.add_theme_stylebox_override("panel", frame)
	preview.ground_ratio = 0.80
	preview.scale_step = 0.25
	preview.focus_idle_camera = true
	preview.preserve_relative_size = true
	idle_only = true
	var light := ShaderMaterial.new()
	light.shader = preload("res://assets/ui/shaders/portrait_actor_light.gdshader")
	preview.actor.material = light
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage.focus_mode = Control.FOCUS_NONE
	stage.tooltip_text = ""
	if not stage.gui_input.is_connected(_on_stage_input):
		stage.gui_input.connect(_on_stage_input)
	_ensure_residence_overlays()
	$Content/ActionRow.hide()
	navigation.hide()

func _ensure_residence_overlays() -> void:
	if cover_layer != null:
		return
	cover_layer = Control.new()
	cover_layer.name = "CoverOverlay"
	cover_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_layer.clip_contents = true
	cover_layer.visible = false
	var cover_mat := ColorRect.new()
	cover_mat.name = "CoverMat"
	cover_mat.anchor_right = 1.0
	cover_mat.anchor_bottom = 1.0
	cover_mat.color = Color("e8e0ce")
	cover_mat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_layer.add_child(cover_mat)
	cover_image = TextureRect.new()
	cover_image.name = "CoverImage"
	cover_image.anchor_right = 1.0
	cover_image.anchor_bottom = 1.0
	cover_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover_image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cover_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover_layer.add_child(cover_image)
	stage.add_child(cover_layer)

	var hud := Control.new()
	hud.name = "StageHud"
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(hud)

	mode_toggle = Button.new()
	mode_toggle.name = "CoverToggle"
	mode_toggle.text = "立绘"
	mode_toggle.tooltip_text = "切换高清立绘 / 像素动态"
	mode_toggle.theme_type_variation = "CaptionButton"
	mode_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mode_toggle.focus_mode = Control.FOCUS_NONE
	mode_toggle.anchor_left = 1.0
	mode_toggle.anchor_right = 1.0
	mode_toggle.offset_left = -52.0
	mode_toggle.offset_top = 7.0
	mode_toggle.offset_right = -7.0
	mode_toggle.offset_bottom = 29.0
	var pill := StyleBoxFlat.new()
	pill.bg_color = Color(0.95, 0.92, 0.85, 0.88)
	pill.set_border_width_all(0)
	pill.shadow_size = 2
	pill.shadow_offset = Vector2(0, 1)
	pill.shadow_color = Color(0.12, 0.09, 0.06, 0.18)
	pill.set_corner_radius_all(3)
	pill.content_margin_left = 6
	pill.content_margin_right = 6
	pill.content_margin_top = 1
	pill.content_margin_bottom = 1
	var pill_hover := pill.duplicate()
	pill_hover.bg_color = Color(0.99, 0.96, 0.90, 0.96)
	mode_toggle.add_theme_stylebox_override("normal", pill)
	mode_toggle.add_theme_stylebox_override("hover", pill_hover)
	mode_toggle.add_theme_stylebox_override("pressed", pill_hover)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		mode_toggle.add_theme_color_override(c, UI.INK)
	mode_toggle.pressed.connect(func():
		showing_cover = not showing_cover
		_sync_residence_cover())
	hud.add_child(mode_toggle)

	demo_badge = Label.new()
	demo_badge.name = "DemoCaption"
	demo_badge.theme_type_variation = "CaptionLabel"
	demo_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo_badge.anchor_top = 1.0
	demo_badge.anchor_bottom = 1.0
	demo_badge.offset_left = 8.0
	demo_badge.offset_top = -22.0
	demo_badge.offset_right = 140.0
	demo_badge.offset_bottom = -4.0
	demo_badge.add_theme_color_override("font_color", Color(0.32, 0.27, 0.21, 0.85))
	demo_badge.visible = false
	hud.add_child(demo_badge)

	if stage.inset_shadow != null:
		stage.move_child(stage.inset_shadow, stage.get_child_count() - 2)
		stage.move_child(hud, stage.get_child_count() - 1)

func _cover_path(id: String) -> String:
	var parts := id.to_lower().split("/")
	if parts.size() != 3 or parts[0] not in ["humans", "monsters"]:
		return ""
	var path := "res://assets/ui/cards/%s/%s_%s.png" % [parts[0], parts[1], parts[2]]
	return path if ResourceLoader.exists(path) else ""

func _sync_residence_cover() -> void:
	if not residence_mode or cover_layer == null:
		return
	var path := _cover_path(character_id)
	var has_cover := not path.is_empty()
	if not has_cover:
		showing_cover = false
	mode_toggle.visible = has_cover
	mode_toggle.text = "像素" if showing_cover else "立绘"
	if showing_cover and has_cover:
		cover_image.texture = load(path)
		cover_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cover_layer.visible = showing_cover and has_cover
	preview.visible = not cover_layer.visible
	stage.tooltip_text = ""
	if demo_badge != null:
		demo_badge.visible = false

func _on_stage_input(event: InputEvent) -> void:
	if not residence_mode:
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	if showing_cover:
		showing_cover = false
		_sync_residence_cover()
		return
	if not motion_enabled or demo_actions.is_empty() or library == null or character_id.is_empty():
		return
	var action_name: String = demo_actions[demo_index % demo_actions.size()]
	demo_index += 1
	preview.play_action(action_name)
	if demo_badge != null:
		demo_badge.text = str(Library.ACTIONS.get(action_name, action_name))
		demo_badge.visible = true

func celebrate_action() -> void:
	if not residence_mode or not motion_enabled or demo_actions.is_empty() or library == null or character_id.is_empty():
		return
	if showing_cover:
		return
	var action_name: String = demo_actions[demo_index % demo_actions.size()]
	demo_index += 1
	preview.play_action(action_name)

func _on_actor_animation_finished() -> void:
	if not residence_mode or library == null or character_id.is_empty():
		return
	var default_name := str(library.default_action(character_id))
	if str(preview.action) != default_name:
		preview.play_action(default_name)
		if demo_badge != null:
			demo_badge.visible = false
