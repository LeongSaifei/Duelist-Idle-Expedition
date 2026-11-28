@tool
class_name GameText
extends RefCounted
## JSON templates are loaded once as Godot resources. Callers supply runtime arguments.

const Glossary = preload("res://scripts/contracts/glossary.gd")


static func battle_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/battle_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func camp_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/camp_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func codex_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/codex_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func forge_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/forge_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func interface(key: String) -> String:
	const TEXT = preload("res://data/copy/interface.json")
	return Glossary.resolve_copy(TEXT.data[key])


static func npc_dialogue(key: String, fields: Dictionary = {}) -> String:
	const TEXT = preload("res://data/copy/npc_dialogue.json")
	var template := Glossary.resolve_copy(TEXT.data[key])
	return template if fields.is_empty() else template.format(fields)


static func npc_interactions(key: String, fields: Dictionary = {}) -> String:
	const TEXT = preload("res://data/copy/npc_interactions.json")
	var template := Glossary.resolve_copy(TEXT.data[key])
	return template if fields.is_empty() else template.format(fields)


static func residence_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/residence_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func settings_ui(key: String) -> String:
	const TEXT = preload("res://data/copy/settings_ui.json")
	return Glossary.resolve_copy(TEXT.data[key])


static func shop_bag_ui(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/shop_bag_ui.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func tooltips(key: String, keep_icons := false) -> String:
	const TEXT = preload("res://data/copy/tooltips.json")
	return Glossary.resolve_copy(TEXT.data[key], keep_icons)


static func almanac_ui(key: String) -> String:
	const TEXT = preload("res://data/copy/almanac_ui.json")
	return Glossary.resolve_copy(TEXT.data[key])
