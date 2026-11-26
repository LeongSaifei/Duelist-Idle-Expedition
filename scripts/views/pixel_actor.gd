extends Control
## Nearest-neighbor art, integer enlargement and reciprocal-integer reduction.
const Library = preload("res://scripts/views/character_library.gd")
var actor := AnimatedSprite2D.new()
var library: Library
var visual_id := ""
var action: StringName = &"idle"
var motion_enabled := true
var visible_bounds := Rect2()
@export var ground_ratio := 0.0
@export var zoom_ratio := 1.0
@export var lock_action_scale := false
@export var keep_idle_scale := false
## Hero displays can use finer camera steps without fitting individual actors.
@export var scale_step := 1.0
@export var focus_idle_camera := false
@export var max_display_size := Vector2.ZERO
## Portraits share a category-wide ruler; compact cards may fit individually.
@export var preserve_relative_size := true
var _finished := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	actor.centered = false
	add_child(actor)
	actor.animation_finished.connect(func(): _finished = true)
	resized.connect(arrange)
	visibility_changed.connect(sync_playback)

func _ready() -> void:
	arrange()
	sync_playback()

func set_visual(source: Library, id: String) -> void:
	if library == source and visual_id == id:
		return
	library = source
	visual_id = id
	actor.sprite_frames = library.frames(id)
	actor.visible = actor.sprite_frames != null
	if actor.visible:
		play_action(library.default_action(id))

func play_action(value: StringName) -> void:
	if actor.sprite_frames == null or not actor.sprite_frames.has_animation(value):
		return
	action = value
	_finished = false
	visible_bounds = library.bounds(visual_id, action)
	actor.stop()
	actor.play(action)
	arrange()
	sync_playback()

func arrange() -> void:
	if not visible_bounds.has_area():
		return
	var room := (size - Vector2(8, 8)).max(Vector2.ONE)
	if max_display_size.x > 0:
		room.x = minf(room.x, max_display_size.x)
	if max_display_size.y > 0:
		room.y = minf(room.y, max_display_size.y)
	if ground_ratio > 0:
		room.y = minf(room.y, size.y * ground_ratio - 4)
	var density := library.pixel_density(visual_id) if library != null else 1.0
	var reference := visible_bounds.size / density
	if preserve_relative_size and library != null:
		if keep_idle_scale:
			reference = library.preview_extent(visual_id.get_slice("/", 0))
		else:
			reference = library.animation_extent(visual_id.get_slice("/",0)) if lock_action_scale else library.preview_extent(visual_id.get_slice("/", 0)).max(reference)
			# The resting portrait has a closer category-wide camera; action demos
			# reserve the complete shared animation envelope for weapons and effects.
			if focus_idle_camera and action == library.default_action(visual_id):
				reference = library.preview_extent(visual_id.get_slice("/",0))
	var fit := minf(room.x / reference.x, room.y / reference.y) * zoom_ratio
	# A viewer camera may zoom toward small characters, but never crop the full
	# animation or change its aspect ratio/native pixel step.
	var actual := visible_bounds.size / density
	if not lock_action_scale and not keep_idle_scale:
		fit = minf(fit,minf(room.x/actual.x,room.y/actual.y))
	var factor := floorf(fit) if fit >= 1 else 1.0 / ceilf(1.0 / fit)
	if scale_step < 1.0:
		factor = maxf(scale_step, floorf(fit / scale_step) * scale_step) if fit >= scale_step else fit
	actor.scale = Vector2.ONE * factor / density
	var anchor_bounds := visible_bounds
	if keep_idle_scale and library != null:
		var idle_bounds := library.bounds(visual_id, library.default_action(visual_id))
		if idle_bounds.has_area():
			anchor_bounds = idle_bounds
	actor.offset = -Vector2(floorf(anchor_bounds.get_center().x), anchor_bounds.end.y)
	actor.position = Vector2(floorf(size.x / 2), floorf(size.y * ground_ratio) if ground_ratio > 0 else floorf((size.y + reference.y * factor) / 2))

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	sync_playback()

func sync_playback() -> void:
	if actor.sprite_frames == null:
		return
	var window_visible := get_window() == null or get_window().visible
	if motion_enabled and is_visible_in_tree() and window_visible and not _finished:
		if not actor.is_playing():
			actor.play(action)
	else:
		actor.pause()
