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
	for key in [
		"pinned", "dock_pinned", "reduce_motion", "thunder_enabled",
		"ambient_audio_enabled", "climate_chronicle",
		"dock_scale", "fps_cap", "master_volume", "ui_sfx_enabled",
		"dock", "camp_clock_offset", "camp_environment",
	]:
		if config.has_section_key("display", key):
			values[key] = config.get_value("display", key)
	return values

func write(values: Dictionary) -> Error:
	var config := ConfigFile.new()
	for key in values:
		config.set_value("display", key, values[key])
	return config.save(path)
