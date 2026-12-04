extends RefCounted
## Validates the whole save through the ordered domain slices. Only a complete result is published.
const Format = preload("res://scripts/services/save_format.gd")
const Migrations = preload("res://scripts/services/save_migrations/chain.gd")
## Explicit script roots keep the domains available in exported projects.
const DOMAINS := [
	preload("res://scripts/services/save_validation/five_class.gd"),
	preload("res://scripts/services/save_validation/camp_economy.gd"),
	preload("res://scripts/services/save_validation/roster.gd"),
	preload("res://scripts/services/save_validation/achievements.gd"),
	preload("res://scripts/services/save_validation/expedition.gd"),
	preload("res://scripts/services/save_validation/calendar.gd"),
	preload("res://scripts/services/save_validation/neighbors.gd"),
	preload("res://scripts/services/save_validation/codex.gd"),
	preload("res://scripts/services/save_validation/forge.gd"),
	preload("res://scripts/services/save_validation/formations.gd"),
	preload("res://scripts/services/save_validation/camp_hub.gd"),
	preload("res://scripts/services/save_validation/camp_forage.gd"),
	preload("res://scripts/services/save_validation/bag_shop.gd"),
]


static var _validators: Array[Callable] = []


static func _static_init() -> void:
	var domains := {}
	for script: GDScript in DOMAINS:
		script.register(domains)
	var completed := {}
	while completed.size() < domains.size():
		var initial_size := completed.size()
		for id in domains:
			var definition: Dictionary = domains[id]
			if not completed.has(id) and definition.after.all(func(dep): return completed.has(dep)):
				completed[id] = true
				_validators.append(definition.validate)
		if completed.size() == initial_size:
			push_error("Invalid save domain dependencies")
			_validators.clear()
			return


static func validate(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not Format.whole(raw.get("version"), 1, Format.CURRENT_VERSION):
		return {}
	var source: Dictionary = Migrations.upgrade(raw) if int(raw.version) < Format.CURRENT_VERSION else raw
	if _validators.size() != DOMAINS.size():
		return {}
	var result := {"version": Format.CURRENT_VERSION}
	for validator in _validators:
		if not validator.call(source, result):
			return {}
	return result
