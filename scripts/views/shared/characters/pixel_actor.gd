extends Control
## Nearest-neighbor art, integer enlargement and reciprocal-integer reduction.
const Library = preload("res://scripts/views/shared/characters/character_library.gd")

## 为同一排/同一舞台展示的多个角色计算统一的同像素密度缩放倍率：
## 所有角色严格共用同一个屏幕像素倍率（scale = factor / pixel_density），保留原画真实高矮差且像素颗粒全局一致。
static func shared_pixel_scale(lib: Library, visual_ids: Array, room: Vector2, min_ruler_h: float = 0.0, max_scale: float = 2.0, min_scale: float = 0.25, step: float = 0.05) -> float:
	if lib == null or room.x <= 1.0 or room.y <= 1.0:
		return 1.0
	var max_w := 1.0
	var max_h := maxf(1.0, min_ruler_h)
	for raw_id in visual_ids:
		var id := str(raw_id)
		if id.is_empty():
			continue
		var action := lib.default_action(id)
		if action == &"":
			continue
		var b := lib.bounds(id, action)
		if not b.has_area():
			continue
		var d := lib.pixel_density(id)
		max_w = maxf(max_w, b.size.x / d)
		max_h = maxf(max_h, b.size.y / d)
	var fit := clampf(minf(room.x / max_w, room.y / max_h), min_scale, max_scale)
	if step > 0.0 and fit >= step:
		fit = maxf(min_scale, floorf(fit / step) * step)
	return fit
var actor := AnimatedSprite2D.new()
var library: Library
var visual_id := ""
var action: StringName = &"idle"
var motion_enabled := true
enum VisualMode { ALL_ACTIONS, IDLE, STILL }
var _visual_mode := VisualMode.ALL_ACTIONS
var visible_bounds := Rect2()
@export var ground_ratio := 0.0
@export var zoom_ratio := 1.0
## 当 > 0 时，跳过单卡自适配，直接按统一的同像素密度倍率缩放（actor.scale = uniform_pixel_scale / density）。
@export var uniform_pixel_scale := 0.0
@export var lock_action_scale := false
@export var keep_idle_scale := false
## Hero displays can use finer camera steps without fitting individual actors.
@export var scale_step := 1.0
@export var focus_idle_camera := false
@export var max_display_size := Vector2.ZERO
## Portraits share a category-wide ruler; compact cards may fit individually.
@export var preserve_relative_size := true
## Deterministic idle phase desync prevents multi-actor stages from breathing in robotic lockstep.
@export var desync_idle := true
@export var phase_salt := ""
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

func set_visual(source: Library, id: String, mode := VisualMode.ALL_ACTIONS) -> void:
	if library == source and visual_id == id and _visual_mode <= mode:
		return
	library = source
	visual_id = id
	_visual_mode = mode
	actor.sprite_frames = library.frames(id) if mode == VisualMode.ALL_ACTIONS else library.idle_frames(id, mode == VisualMode.STILL)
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
	if desync_idle and motion_enabled and action == &"idle" and actor.sprite_frames.get_animation_loop(action):
		var count := actor.sprite_frames.get_frame_count(action)
		if count > 1:
			var key := visual_id if phase_salt.is_empty() else (visual_id + ":" + phase_salt)
			var h: int = absi(key.hash())
			actor.set_frame_and_progress(h % count, float((h / count) % 10) * 0.1)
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
	var idle_action := library.default_action(visual_id) if library != null else &""
	var idle_bounds := library.bounds(visual_id, idle_action) if (library != null and not idle_action.is_empty()) else Rect2()
	var factor := 1.0
	if uniform_pixel_scale > 0.0:
		factor = uniform_pixel_scale
	else:
		if preserve_relative_size and library != null:
			if keep_idle_scale:
				reference = library.preview_extent(visual_id.get_slice("/", 0))
			else:
				reference = library.animation_extent(visual_id.get_slice("/",0)) if lock_action_scale else library.preview_extent(visual_id.get_slice("/", 0)).max(reference)
				# The resting portrait has a closer category-wide camera; action demos
				# reserve the complete shared animation envelope for weapons and effects.
				if focus_idle_camera and action == idle_action:
					reference = library.preview_extent(visual_id.get_slice("/",0))
		elif keep_idle_scale and idle_bounds.has_area():
			reference = idle_bounds.size / density
		var fit := minf(room.x / reference.x, room.y / reference.y) * zoom_ratio
		# A viewer camera may zoom toward small characters, but never crop the full
		# animation or change its aspect ratio/native pixel step.
		var actual := visible_bounds.size / density
		if not lock_action_scale and not keep_idle_scale:
			fit = minf(fit,minf(room.x/actual.x,room.y/actual.y))
		factor = floorf(fit) if fit >= 1 else 1.0 / ceilf(1.0 / fit)
		if scale_step < 1.0:
			factor = maxf(scale_step, floorf(fit / scale_step) * scale_step) if fit >= scale_step else fit
	actor.scale = Vector2.ONE * factor / density
	var anchor_bounds := visible_bounds
	if (keep_idle_scale or uniform_pixel_scale > 0.0) and idle_bounds.has_area() and actor.sprite_frames != null:
		var cur_tex := actor.sprite_frames.get_frame_texture(action, 0) if actor.sprite_frames.has_animation(action) else null
		var def_tex := actor.sprite_frames.get_frame_texture(idle_action, 0) if actor.sprite_frames.has_animation(idle_action) else null
		if cur_tex != null and def_tex != null and cur_tex.get_size() == def_tex.get_size():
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
