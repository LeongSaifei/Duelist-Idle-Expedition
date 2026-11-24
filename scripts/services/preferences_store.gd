extends RefCounted
## Display preferences are separate from game progression.
var path: String

func _init(value := "user://interface_settings.cfg") -> void:
	path = value

func read() -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	var values := {}
	for key in ["pinned", "reduce_motion", "thunder_enabled", "dock_scale", "dock", "camp_clock_offset", "camp_environment"]:
		if config.has_section_key("display", key):
			values[key] = config.get_value("display", key)
	return values

func write(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	for key in values:
		config.set_value("display", key, values[key])
	return config.save(path)
