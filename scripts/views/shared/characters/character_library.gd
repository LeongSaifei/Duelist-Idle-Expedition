extends RefCounted
## Art catalog only. Gameplay modules bind members with hero.visual_id.
const CATALOG := "res://assets/characters/catalog.json"
const GALLERY_CATALOG := "res://assets/characters/gallery_catalog.json"
const CATEGORIES := GameCatalogView.CHARACTER_CATEGORIES

static var ACTIONS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/interface.json").data["character_library.actions"])
static var _catalogs: Dictionary = {}
const IDLE_PREVIEWS := preload("res://data/character_idle_previews.json")
var entries: Dictionary = {}
var _frames: Dictionary = {}
var _idle_frames := {}
var _pending_loads: Dictionary[String, String] = {}
var _bounds: Dictionary = {}
var _preview_extents: Dictionary = {}
var _animation_extents: Dictionary = {}

func _init(include_generated := false) -> void:
	if not _catalogs.has(include_generated):
		var catalog := load(GALLERY_CATALOG if include_generated else CATALOG) as JSON
		var by_id := {}
		for role in catalog.data.roles:
			if CATEGORIES.has(str(role.id).get_slice("/", 0)):
				by_id[str(role.id)] = role
		GameCatalogView.freeze(by_id)
		_catalogs[include_generated] = by_id
	entries = _catalogs[include_generated]

static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)

static func clear_cache() -> void:
	_catalogs.clear()

func roles(category: String) -> Array:
	var result: Array = []
	for id in entries:
		if str(id).begins_with(category + "/") and not entries[id].has("parent_id"):
			result.append(entries[id])
	return result

func title(id: String) -> String:
	return GameCatalogView.character_title(id)

func group_title(id: String) -> String:
	return GameCatalogView.character_group_title(id)

func prewarm_async(ids: Array[String]) -> int:
	var submitted := 0
	for id: String in ids:
		if _frames.has(id) or _pending_loads.has(id) or not entries.has(id):
			continue
		var path: String = str(entries[id].get("resource", ""))
		if path.is_empty():
			continue
		var cached := ResourceLoader.get_cached_ref(path) as SpriteFrames
		if cached != null:
			_frames[id] = cached
			continue
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path, "SpriteFrames") == OK:
			_pending_loads[id] = path
			submitted += 1
	return submitted


## Each successful threaded request must be collected once, even for a
## character never shown. Only teardown may wait for in-flight requests.
func poll_prewarm(wait_for_pending := false) -> int:
	if _pending_loads.is_empty():
		return 0
	var completed := 0
	var done_ids: Array[String] = []
	for id: String in _pending_loads.keys():
		var path: String = _pending_loads[id]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait_for_pending:
			continue
		done_ids.append(id)
		if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var res := ResourceLoader.load_threaded_get(path) as SpriteFrames
			if res != null:
				_idle_frames.erase(id)
				_frames[id] = res
				completed += 1
	for id: String in done_ids:
		_pending_loads.erase(id)
	return completed


func prewarm_party_from_snapshot(snapshot: Dictionary, limit: int = 8) -> int:
	if DisplayServer.get_name() == "headless":
		return 0
	var ids: Array[String] = []
	var members: Dictionary = snapshot.get("members", {})
	for pid in snapshot.get("party", []):
		var vid := str(members.get(str(pid), {}).get("hero", {}).get("visual_id", ""))
		if not vid.is_empty() and not ids.has(vid):
			ids.append(vid)
			if ids.size() >= limit:
				break
	return prewarm_async(ids)


func pending_prewarm_count() -> int:
	return _pending_loads.size()


func frames(id: String) -> SpriteFrames:
	if not entries.has(id):
		return null
	_idle_frames.erase(id)
	if not _frames.has(id):
		var path: String = str(entries[id].resource)
		if _pending_loads.has(id):
			_pending_loads.erase(id)
			var status := ResourceLoader.load_threaded_get_status(path)
			if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				var threaded := ResourceLoader.load_threaded_get(path) as SpriteFrames
				if threaded != null:
					_frames[id] = threaded
					return threaded
		_frames[id] = load(path) as SpriteFrames
	return _frames[id]

func bounds(id: String, action: StringName) -> Rect2:
	var key := id + ":" + str(action)
	if not _bounds.has(key):
		var preview: Dictionary = IDLE_PREVIEWS.data.get(id, {})
		if entries.has(id) and not preview.is_empty() and action == StringName(preview.action):
			_bounds[key] = _rect(preview.bounds)
			return _bounds[key]
		var resource := frames(id)
		var area := Rect2()
		if resource != null and resource.has_animation(action):
			for index in resource.get_frame_count(action):
				var texture := resource.get_frame_texture(action, index)
				var used: Rect2 = texture.get_meta("pose_bounds") if texture.has_meta("pose_bounds") else Rect2(texture.get_image().get_used_rect())
				if used.has_area():
					area = area.merge(used) if area.has_area() else used
		_bounds[key] = area
	return _bounds[key]

## A shared pixel ruler keeps each category's source-art size relationships.
## Use visible idle art so transparent padding cannot change the ruler.
func preview_extent(category: String) -> Vector2:
	if not _preview_extents.has(category):
		var extent := Vector2.ONE
		for role in roles(category):
			extent = extent.max(bounds(str(role.id), default_action(str(role.id))).size / pixel_density(str(role.id)))
		_preview_extents[category] = extent
	return _preview_extents[category]

## Thumbnails reference only the original idle textures and keep their timing and atlas margins.
func idle_frames(id: String, first_only := false) -> SpriteFrames:
	if _frames.has(id) or not IDLE_PREVIEWS.data.has(id) or not entries.has(id):
		return frames(id)
	if not first_only and _idle_frames.has(id):
		return _idle_frames[id]
	var row: Dictionary = IDLE_PREVIEWS.data[id]
	var action := StringName(row.action)
	var preview := SpriteFrames.new()
	preview.remove_animation(&"default")
	preview.add_animation(action)
	preview.set_animation_loop(action, row.loop)
	preview.set_animation_speed(action, row.speed)
	for frame: Dictionary in row.frames:
		var texture := load(frame.path) as Texture2D
		if frame.has("region"):
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = _rect(frame.region)
			if frame.has("margin"):
				atlas.margin = _rect(frame.margin)
			atlas.filter_clip = frame.get("filter_clip", false)
			texture = atlas
		preview.add_frame(action, texture, frame.duration)
		if first_only:
			break
	if not first_only:
		_idle_frames[id] = preview
	return preview

static func _rect(values: Array) -> Rect2:
	return Rect2(values[0], values[1], values[2], values[3])

func default_action(id: String) -> StringName:
	if entries.has(id) and IDLE_PREVIEWS.data.has(id):
		return StringName(IDLE_PREVIEWS.data[id].action)
	var resource := frames(id)
	if resource == null:
		return &""
	if resource.has_animation(&"idle"):
		return &"idle"
	var names := resource.get_animation_names()
	return names[0] if not names.is_empty() else &""

func effects(id: String) -> Array:
	var result: Array = []
	for entry in entries.values():
		if entry.get("parent_id", "") == id:
			result.append(entry)
	return result


func pixel_density(id: String) -> float:
	return maxf(1.0, float(entries.get(id, {}).get("pixel_density", 1.0)))

## One shared canvas ruler for every actor and every action in a category.
func animation_extent(category: String) -> Vector2:
	if not _animation_extents.has(category):
		var extent := Vector2.ONE
		for role in roles(category):
			var id := str(role.id)
			if IDLE_PREVIEWS.data.has(id):
				var extent_xy: Array = IDLE_PREVIEWS.data[id].extent
				extent = extent.max(Vector2(extent_xy[0], extent_xy[1]) / pixel_density(id))
				continue
			for animation in role.animations:
				extent = extent.max(bounds(id,str(animation.name)).size/pixel_density(id))
		_animation_extents[category] = extent
	return _animation_extents[category]
