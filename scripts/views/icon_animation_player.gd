extends RefCounted
## Owner-bound one-shot playback using concrete textures, ready on the first draw.
const UI = preload("res://scripts/views/ui_theme.gd")
const BANK: SpriteFrames = preload("res://assets/animations/icons/icon_animations.tres")
static var frame_cache := {}
const PREFIX := "res://assets/ui/icons/source/"
var owner_ref: WeakRef
var property := "icon"
var symbol := ""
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
	if source == null:
		return ""
	if source.has_meta("samurai_symbol"):
		return str(source.get_meta("samurai_symbol"))
	var source_path := source.resource_path
	if source_path.begins_with(PREFIX) and source_path.ends_with(".svg"):
		var key := source_path.get_file().get_basename()
		return key if BANK.has_animation(key) else ""
	return ""

static func make_frames(key: String) -> Array[Texture2D]:
	if not BANK.has_animation(key):
		return []
	if not frame_cache.has(key):
		# AnimatedTexture proxies do not preserve AtlasTexture UV regions.
		# Extract each high-density frame once, then share those tiny textures globally.
		var first: AtlasTexture = BANK.get_frame_texture(key, 0)
		var sheet := first.atlas.get_image()
		var frames: Array[Texture2D] = []
		for index in BANK.get_frame_count(key):
			var source: AtlasTexture = BANK.get_frame_texture(key, index)
			var pixels := sheet.get_region(Rect2i(source.region))
			pixels.fix_alpha_edges()
			frames.append(ImageTexture.create_from_image(pixels))
		# Neutral endpoints use the exact existing SVG texture, including its
		# import settings, so entering/leaving a hover cannot change its edges.
		frames[0] = UI.icon(key)
		frames[frames.size() - 1] = frames[0]
		for frame in frames:
			frame.set_meta("samurai_symbol", key)
		frame_cache[key] = frames
	return frame_cache[key]

func configure(owner: Control, target_property: String, key: String) -> void:
	owner_ref = weakref(owner)
	property = target_property
	set_symbol(key)
	owner.visibility_changed.connect(_visibility_changed)
	owner.tree_entered.connect(_attach_window)
	owner.tree_exiting.connect(_detach_window)
	_attach_window()

func set_symbol(key: String) -> void:
	if not BANK.has_animation(key):
		return
	var changed := symbol != key or texture == null
	if changed:
		symbol = key
		stop()
		frames = make_frames(key)
		texture = frames[0]
		duration = 0.0
		for index in frames.size():
			duration += BANK.get_frame_duration(key, index) / BANK.get_animation_speed(key)
	var owner: Control = owner_ref.get_ref() if owner_ref != null else null
	if is_instance_valid(owner) and owner.get(property) != texture:
		owner.set(property, texture)
	if changed and hovering and enabled:
		play()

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
	if not enabled or not is_instance_valid(owner) or not owner.is_visible_in_tree() or not owner.get_window().visible:
		return false
	if owner is BaseButton and owner.disabled:
		return false
	stop()
	playing = true
	_show_frame(0)
	playback = owner.create_tween()
	for index in frames.size():
		if index > 0:
			playback.tween_callback(_show_frame.bind(index))
		playback.tween_interval(BANK.get_frame_duration(symbol, index) / BANK.get_animation_speed(symbol))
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
