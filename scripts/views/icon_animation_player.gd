extends RefCounted
## Independent one-shot playback per icon owner; all frames share one atlas bank.
const UI = preload("res://scripts/views/ui_theme.gd")
const BANK: SpriteFrames = preload("res://assets/animations/icons/icon_animations.tres")
static var frame_cache := {}
const PREFIX := "res://assets/ui/icons/source/"
var owner_ref: WeakRef
var property := "icon"
var symbol := ""
var texture: AnimatedTexture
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

static func make_texture(key: String) -> AnimatedTexture:
	if not BANK.has_animation(key):
		return null
	if not frame_cache.has(key):
		# AnimatedTexture proxies do not preserve AtlasTexture UV regions.
		# Extract each 24px frame once, then share those tiny textures globally.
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
		frame_cache[key] = frames
	var result := AnimatedTexture.new()
	result.frames = BANK.get_frame_count(key)
	result.one_shot = true
	result.pause = true
	result.set_meta("samurai_symbol", key)
	for index in result.frames:
		result.set_frame_texture(index, frame_cache[key][index])
		result.set_frame_duration(index, BANK.get_frame_duration(key, index) / BANK.get_animation_speed(key))
	return result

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
		texture = make_texture(key)
		duration = BANK.get_frame_count(key) / BANK.get_animation_speed(key)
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
	texture.current_frame = 0
	texture.pause = false
	return true

func stop() -> void:
	if texture != null:
		texture.pause = true
		texture.current_frame = 0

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
