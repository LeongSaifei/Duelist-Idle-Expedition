extends RefCounted
## Unified character motion & presentation contract (single source of truth for all 100 active roles).
## Presentation-only: never consumed by battle_core simulation.

const DATA_PATH := "res://data/expedition/character_motion.json"
const ARCHETYPES := ["tank_guard", "assassin_dash", "blade_fast", "caster_ranged"]

const DEFAULT_PROFILE := {
	"archetype": "caster_ranged",
	"clips": {"hit": "", "guard": "", "dash": "", "skill": ""},
	"afterimage": {
		"enabled": false,
		"on_swing": false,
		"on_dash": false,
		"heavy_only": false,
		"tint": "#c9d4db",
		"count": 2,
	},
	"locomotion": {"lean": 0.9, "brake_squash": 0.95, "turn_snap": 0.95},
	"windup": {"style": "steel", "color": "#d9ccb0", "tremor": 0.85},
	"weapon_socket": [0.32, -0.52],
}

static var _cache: Dictionary = {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()


static func _load_roles() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var resource := load(DATA_PATH) as JSON
	if resource != null and resource.data is Dictionary:
		var root_data: Dictionary = resource.data
		var roles_data: Variant = root_data.get("roles", {})
		if roles_data is Dictionary:
			_cache = roles_data
	return _cache


static func roles() -> Dictionary:
	return _load_roles()


static func has_role(visual: String) -> bool:
	return _load_roles().has(visual)


static func profile(visual: String) -> Dictionary:
	var table := _load_roles()
	var entry: Variant = table.get(visual, null)
	if entry is Dictionary:
		return entry as Dictionary
	return DEFAULT_PROFILE


static func archetype(visual: String) -> String:
	return String(profile(visual).get("archetype", "caster_ranged"))


static func clip_for(visual: String, slot: String, frames: SpriteFrames = null) -> StringName:
	var clips: Variant = profile(visual).get("clips", {})
	if not (clips is Dictionary):
		return &""
	var raw := String((clips as Dictionary).get(slot, ""))
	if raw.is_empty():
		return &""
	var name := StringName(raw)
	if frames != null and not frames.has_animation(name):
		return &""
	return name


static func hit_clip(visual: String, frames: SpriteFrames = null) -> StringName:
	return clip_for(visual, "hit", frames)


static func guard_clip(visual: String, frames: SpriteFrames = null) -> StringName:
	return clip_for(visual, "guard", frames)


static func dash_clip(visual: String, frames: SpriteFrames = null) -> StringName:
	return clip_for(visual, "dash", frames)


static func skill_clip(visual: String, frames: SpriteFrames = null) -> StringName:
	return clip_for(visual, "skill", frames)


static func afterimage_spec(visual: String) -> Dictionary:
	var spec: Variant = profile(visual).get("afterimage", DEFAULT_PROFILE.afterimage)
	return spec as Dictionary if spec is Dictionary else DEFAULT_PROFILE.afterimage


static func locomotion_spec(visual: String) -> Dictionary:
	var spec: Variant = profile(visual).get("locomotion", DEFAULT_PROFILE.locomotion)
	return spec as Dictionary if spec is Dictionary else DEFAULT_PROFILE.locomotion


static func windup_spec(visual: String) -> Dictionary:
	var spec: Variant = profile(visual).get("windup", DEFAULT_PROFILE.windup)
	return spec as Dictionary if spec is Dictionary else DEFAULT_PROFILE.windup


static func weapon_socket(visual: String, flip_h: bool = false) -> Vector2:
	var raw: Variant = profile(visual).get("weapon_socket", DEFAULT_PROFILE.weapon_socket)
	var sx := 0.32
	var sy := -0.52
	if raw is Array and (raw as Array).size() >= 2:
		sx = float((raw as Array)[0])
		sy = float((raw as Array)[1])
	return Vector2(-sx if flip_h else sx, sy)


static func validate(library: RefCounted) -> Array[String]:
	var errors: Array[String] = []
	var table := _load_roles()
	if table.is_empty():
		errors.append("character_motion.json failed to load or has empty roles")
		return errors
	var expected_ids: Dictionary = {}
	if library != null:
		for category in ["Humans", "Monsters"]:
			for entry in library.roles(category):
				var vid := String(entry.get("id", ""))
				if not vid.is_empty():
					expected_ids[vid] = true
		for vid: String in expected_ids.keys():
			if not table.has(vid):
				errors.append("missing motion contract role: " + vid)
	for vid: String in table.keys():
		if not expected_ids.is_empty() and not expected_ids.has(vid):
			errors.append("unknown motion contract role: " + vid)
		var entry: Variant = table[vid]
		if not (entry is Dictionary):
			errors.append("role entry is not a Dictionary: " + vid)
			continue
		var d: Dictionary = entry
		var arch := String(d.get("archetype", ""))
		if not (arch in ARCHETYPES):
			errors.append("invalid archetype for %s: %s" % [vid, arch])
		var socket: Variant = d.get("weapon_socket", [])
		if not (socket is Array) or (socket as Array).size() != 2:
			errors.append("invalid weapon_socket for " + vid)
		if library != null:
			var frames: SpriteFrames = library.frames(vid)
			if frames == null:
				errors.append("missing SpriteFrames for " + vid)
				continue
			var clips: Variant = d.get("clips", {})
			if clips is Dictionary:
				for slot in ["hit", "guard", "dash", "skill"]:
					var cname := String((clips as Dictionary).get(slot, ""))
					if not cname.is_empty() and not frames.has_animation(StringName(cname)):
						errors.append("missing clip %s=%s on %s" % [slot, cname, vid])
	return errors
