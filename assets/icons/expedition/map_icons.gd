@tool
extends RefCounted

const Chrome = preload("res://scripts/views/expedition/world/expedition_map_chrome.gd")


static func has_icon(key: String) -> bool:
	return key.begins_with("team_banner_") or key.begins_with("region_crest_") or key == "frontier_flag_0"


static func icon_texture(key: String, _surface: StringName, variant: StringName) -> Texture2D:
	var active := variant != &"inactive"
	if key.begins_with("team_banner_"):
		return Chrome.team_banner_texture(int(key.trim_prefix("team_banner_")), active)
	if key.begins_with("region_crest_"):
		return Chrome.region_crest_texture(int(key.trim_prefix("region_crest_")), active)
	return Chrome.frontier_flag_texture(active)


static func icon_texture_at(key: String, size: int, _surface: StringName, variant: StringName) -> Texture2D:
	return Chrome.team_banner_texture(int(key.trim_prefix("team_banner_")), variant != &"inactive", size)
