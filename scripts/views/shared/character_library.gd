extends RefCounted
## Art catalog only. Gameplay modules bind members with hero.visual_id.
const CATALOG := "res://assets/animations/characters/catalog.json"
const GALLERY_CATALOG := "res://assets/animations/characters/gallery_catalog.json"
const Names = preload("res://scripts/models/character_names.gd")
const CATEGORIES := Names.CATEGORIES
const GROUPS := Names.GROUPS
static var ACTIONS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/interface.json").data["character_library.actions"])
var entries: Dictionary = {}
var _frames: Dictionary = {}
var _bounds: Dictionary = {}
var _preview_extents: Dictionary = {}
var _animation_extents: Dictionary = {}

func _init(include_generated := false) -> void:
	var path := GALLERY_CATALOG if include_generated else CATALOG
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for role in catalog.roles:
		if CATEGORIES.has(str(role.id).get_slice("/", 0)):
			entries[str(role.id)] = role

func roles(category: String) -> Array:
	var result: Array = []
	for id in entries:
		if str(id).begins_with(category + "/") and not entries[id].has("parent_id"):
			result.append(entries[id])
	return result

func title(id: String) -> String:
	return Names.title(id)

func group_title(id: String) -> String:
	return Names.group_title(id)

func frames(id: String) -> SpriteFrames:
	if not entries.has(id):
		return null
	if not _frames.has(id):
		_frames[id] = load(entries[id].resource) as SpriteFrames
	return _frames[id]

func bounds(id: String, action: StringName) -> Rect2:
	var key := id + ":" + str(action)
	if not _bounds.has(key):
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

func default_action(id: String) -> StringName:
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
			for animation in role.animations:
				extent = extent.max(bounds(id,str(animation.name)).size/pixel_density(id))
		_animation_extents[category] = extent
	return _animation_extents[category]
