extends RefCounted
## Owner-bound one-shot playback using concrete textures, ready on the first draw.
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const IconSurface = preload("res://scripts/views/shared/icons/icon_surface.gd")
const Icons = preload("res://scripts/views/shared/icons/ui_icons.gd")
const CLIPS = Icons.Index.HOVER_CLIPS
# The full bank is available to the inspector and animation audits.
static var BANK: SpriteFrames:
	get: return load("res://assets/icons/_generated/icon_animations.tres")
static var frame_cache := {}
var owner_ref: WeakRef
var property := "icon"
var symbol := ""
var size_px := 0
var text_sized := false
var surface: StringName = &"light"
var texture: Texture2D
var frames: Array[Texture2D] = []
var current_frame := 0
var playing := false
var playback: Tween
var enabled := true
var hovering := false
var duration := 0.0
var watched_window: Window

static func symbol_for(source: Texture2D) -> String:
	var key := Icons.symbol_of(source)
	return key if (not key.is_empty() and CLIPS.has(key)) else ""

static func make_frames(key: String, target_surface: StringName = &"light", extent := 0, match_text := false) -> Array[Texture2D]:
	if not CLIPS.has(key):
		return []
	var resolved := IconSurface.resolve_surface(key, target_surface)
	var cache_key := "%s::%s::%d::%s" % [key, resolved, extent, match_text]
	if not frame_cache.has(cache_key):
		if extent > 0:
			var sized: Array[Texture2D] = []
			var neutral := Icons.text_texture(key, extent, resolved) if match_text else Icons.texture_at(key, extent, resolved)
			var count := int(CLIPS[key].count)
			for index in count:
				sized.append(neutral if index == 0 or index == count - 1 else Icons.frame_at(key, extent, index, resolved, match_text))
			frame_cache[cache_key] = sized
		elif resolved == &"light":
			# AnimatedTexture proxies do not preserve AtlasTexture UV regions.
			# Extract each high-density frame once, then share those tiny textures globally.
			var clip: Dictionary = CLIPS[key]
			var atlas: Texture2D = load(clip.sheet)
			var sheet := atlas.get_image()
			var size_px := int(clip.size)
			var columns := int(clip.columns)
			var extracted: Array[Texture2D] = []
			var neutral := UI.icon(key)
			for index in int(CLIPS[key].count):
				if index == 0 or index == int(CLIPS[key].count) - 1:
					extracted.append(neutral)
					continue
				var region := Rect2i((index % columns) * size_px, floori(float(index) / columns) * size_px, size_px, size_px)
				var pixels := sheet.get_region(region)
				pixels.fix_alpha_edges()
				extracted.append(ImageTexture.create_from_image(pixels))
			for frame in extracted:
				frame.set_meta("samurai_symbol", key)
			frame_cache[cache_key] = extracted
		else:
			var base_frames := make_frames(key, &"light")
			var adapted: Array[Texture2D] = []
			var neutral_dark := UI.icon(key, resolved)
			var last_idx := base_frames.size() - 1
			for index in base_frames.size():
				if index == 0 or index == last_idx:
					adapted.append(neutral_dark)
					continue
				adapted.append(IconSurface.transform_texture(key, base_frames[index], resolved))
			for frame in adapted:
				frame.set_meta("samurai_symbol", key)
				frame.set_meta("icon_surface", resolved)
			frame_cache[cache_key] = adapted
	return frame_cache[cache_key]

func configure(owner: Control, target_property: String, key: String, target_surface: StringName = &"light", extent := 0, match_text := false) -> void:
	owner_ref = weakref(owner)
	property = target_property
	surface = IconSurface.resolve_surface(key, target_surface)
	set_symbol(key, surface, extent, match_text)
	owner.visibility_changed.connect(_visibility_changed)
	owner.tree_entered.connect(_attach_window)
	owner.tree_exiting.connect(_detach_window)
	_attach_window()

func set_surface(target_surface: StringName) -> void:
	if symbol.is_empty():
		surface = target_surface if target_surface != &"" else &"light"
		return
	var resolved := IconSurface.resolve_surface(symbol, target_surface)
	if surface == resolved:
		return
	surface = resolved
	if playing:
		frames = make_frames(symbol, surface, size_px, text_sized)
		texture = frames[current_frame]
	else:
		frames = []
		current_frame = 0
		texture = _neutral()
	var owner: Control = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner) and owner.get(property) != texture:
		owner.set(property, texture)

func set_symbol(key: String, target_surface: StringName = &"", extent := -1, match_text := false) -> void:
	if not CLIPS.has(key):
		stop()
		# Frames are shared through frame_cache. Release only this player's reference.
		frames = []
		symbol = ""
		return
	var next_surface := IconSurface.resolve_surface(key, target_surface if target_surface != &"" else surface)
	var next_size := size_px if extent < 0 else extent
	var changed := symbol != key or surface != next_surface or size_px != next_size or text_sized != match_text or texture == null
	if changed:
		symbol = key
		size_px = next_size
		text_sized = match_text
		surface = next_surface
		stop()
		frames = []
		current_frame = 0
		texture = _neutral()
		duration = float(CLIPS[key].count) / float(CLIPS[key].fps)
	var owner: Control = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner) and owner.get(property) != texture:
		owner.set(property, texture)
	if changed and hovering and enabled:
		play()

func _neutral() -> Texture2D:
	if text_sized:
		return Icons.text_texture(symbol, size_px, surface)
	return Icons.texture_at(symbol, size_px, surface) if size_px > 0 else UI.icon(symbol, surface)


func set_enabled(value: bool) -> void:
	if enabled == value:
		return
	enabled = value
	if not enabled:
		stop()
		hovering = false

func hover_to(active: bool) -> bool:
	if not active:
		hovering = false
		stop()
		return false
	if hovering:
		return false
	hovering = true
	return play()

func play() -> bool:
	var owner: Control = owner_ref.get_ref()
	if symbol.is_empty() or not enabled or not is_instance_valid(owner) or not owner.is_visible_in_tree() or not owner.get_window().visible:
		return false
	if owner is BaseButton and owner.disabled:
		return false
	stop()
	if frames.is_empty():
		frames = make_frames(symbol, surface, size_px, text_sized)
	playing = true
	_show_frame(0)
	playback = TweenSlots.restart_tween(owner, &"playback")
	for index in frames.size():
		if index > 0:
			playback.tween_callback(_show_frame.bind(index))
		playback.tween_interval(1.0 / float(CLIPS[symbol].fps))
	playback.tween_callback(func(): playing = false)
	return true

func _show_frame(index: int) -> void:
	current_frame = index
	texture = frames[index]
	var owner: Control = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner):
		owner.set(property, texture)

func stop() -> void:
	if playback != null:
		playback.kill()
		playback = null
	playing = false
	if not frames.is_empty():
		_show_frame(0)

func _attach_window() -> void:
	var owner: Control = owner_ref.get_ref()
	if not is_instance_valid(owner) or not owner.is_inside_tree():
		return
	var window := owner.get_window()
	if watched_window == window:
		return
	_detach_window()
	watched_window = window
	watched_window.visibility_changed.connect(_visibility_changed)

func _detach_window() -> void:
	stop()
	hovering = false
	if is_instance_valid(watched_window) and watched_window.visibility_changed.is_connected(_visibility_changed):
		watched_window.visibility_changed.disconnect(_visibility_changed)
	watched_window = null

func _visibility_changed() -> void:
	var owner: Control = owner_ref.get_ref()
	if not is_instance_valid(owner) or not owner.is_visible_in_tree() or not owner.get_window().visible:
		stop()
		hovering = false


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	frame_cache.clear()
