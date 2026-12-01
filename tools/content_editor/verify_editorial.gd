extends SceneTree
## Load the selected record through its runtime catalog without accessing a save.
const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex/codex.gd")
const Items = preload("res://scripts/models/codex/codex_item_catalog.gd")
const Almanac = preload("res://scripts/models/codex/codex_almanac_catalog.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var entry: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var errors := Catalog.validation_errors()
	errors.append_array(Glossary.validate_self())
	if not errors.is_empty():
		print("\n".join(errors))
		quit(1)
		return
	if not verify(entry):
		print("所选条目与游戏读取结果不一致：" + str(entry.key))
		quit(1)
		return
	print("ENTRY_VERIFIED")
	quit(0)

func verify(entry: Dictionary) -> bool:
	for label in entry.fields:
		var field: Array = entry.fields[label]
		var file := String(field[0])
		if not file.ends_with(".json"):
			continue
		var resource := load("res://" + file) as JSON
		if resource == null or read_path(resource.data, field[1]) != entry.value[label]:
			return false
	var key: String = entry.key
	var values: Dictionary = Glossary.resolve_copy_data(entry.value)
	match entry.runtime:
		"achievement":
			var row := Achievements.entry_of(key)
			if row.is_empty():
				return false
			for label in entry.fields:
				if read_path(row, entry.fields[label][1].slice(2)) != values[label]:
					return false
			return true
		"achievement_group":
			for row in Achievements.stages():
				if str(int(row.id)) == key.get_slice(":", 1):
					return row.name == values["名称"] and row.note == values["说明"]
		"milestone":
			var row := Codex.milestone_of(key)
			return row.get("name") == values["名称"] and row.get("desc") == values["说明"]
		"item":
			for row in Items.CATALOG:
				if row.id == key:
					return row.source == values["来源"] and row.short == values["短说明"] and row.desc == values["详情"]
		"almanac":
			for row in Almanac.resolve_entries({}):
				if row.key == key:
					if row.name != values.get("名称", entry.title):
						return false
					var fields := {
						"季节": "fact_1_val",
						"出现时段": "fact_2_val",
						"出现条件": "trigger_text",
						"祝福名称": "blessing_title",
						"祝福说明": "blessing_short",
						"详情": "lore",
						"图鉴正文": "story",
					}
					if key.begins_with("phenomena:"):
						fields["提示"] = "lore"
					for label in fields:
						if values.has(label) and row[fields[label]] != values[label]:
							return false
					for i in row.get("phases", []).size():
						var label := "天气阶段 %d" % (i + 1)
						if values.has(label) and row.phases[i] != values[label]:
							return false
					return true
		"occasion":
			for row in Almanac.resolve_entries({}):
				if row.key == "occasions:" + key:
					return row.name == values["名称"] and row.story == values.get("图鉴正文", "")
		"glossary":
			var script := Glossary as Script
			var path: Array = entry.fields["词条"][1]
			var value: Variant = script.get_script_constant_map().get(path[0])
			if value is Dictionary:
				value = value.get(path[1])
			elif value is Array:
				value = value[int(path[1])]
			return value == values["词条"]
		"npc":
			return read_path(Catalog.tables("camp_npcs"), entry.fields["文字"][1]) == values["文字"]
		"npc_dialogue":
			return GameText.npc_dialogue(key) == values["文字"]
		"npc_interactions":
			return GameText.npc_interactions(key) == values["文字"]
	return false

func read_path(root_value: Variant, path: Array) -> Variant:
	var value: Variant = root_value
	for part in path:
		value = value[int(part)] if value is Array else value[part]
	return value
