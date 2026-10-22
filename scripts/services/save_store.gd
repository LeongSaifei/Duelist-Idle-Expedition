extends RefCounted
## Versioned JSON saves. A validated prior save is kept as a recovery copy.
const Data = preload("res://scripts/models/game_data.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
var path: String
var warning := ""
var writable := true

func _init(save_path := "user://expedition_v1.json") -> void:
	path = save_path

func replace_with_backup(previous: Dictionary, initial: Dictionary) -> Error:
	if not writable:
		warning = "当前存档受到版本保护，无法覆盖。"
		return ERR_UNAUTHORIZED
	var backup = get_script().new(path + ".before-reset-%d-%d.json" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()])
	var result: Error = backup.write(previous)
	if result != OK:
		warning = "备份失败，已取消重新开始。"
		return result
	result = write(initial)
	if result != OK:
		warning = "新存档写入失败，当前旅团保持不变。"
	return result

func read() -> Dictionary:
	warning = ""
	if not FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			var backup := validate(_decode(path + ".bak"))
			if not backup.is_empty():
				warning = "主存档缺失，已恢复上次备份。"
				return backup
		return {}
	var raw: Variant = _decode(path)
	if raw is Dictionary and _whole(raw.get("version"), 2, 100000):
		warning = "存档来自较新版本，已暂停自动保存以保护原存档。"
		writable = false
		return {}
	var data := validate(raw)
	if not data.is_empty():
		return data
	if FileAccess.file_exists(path + ".bak"):
		data = validate(_decode(path + ".bak"))
		if not data.is_empty():
			warning = "主存档读取失败，已恢复上次备份。"
			return data
	warning = "存档读取失败，已启动新旅团；原文件保存在 .damaged 中。"
	DirAccess.copy_absolute(path, path + ".damaged")
	return {}

func write(state: Dictionary) -> Error:
	if not writable or validate(state).is_empty():
		return ERR_INVALID_DATA
	var saved := state.duplicate(true)
	saved.last_seen = maxi(int(saved.last_seen), int(Time.get_unix_time_from_system()))
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(saved, "\t"))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if FileAccess.file_exists(path) and not validate(_decode(path)).is_empty():
		error = DirAccess.copy_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(path + ".tmp", path)

static func _decode(filename: String) -> Variant:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(filename)) != OK:
		return null
	return json.data

static func _whole(value: Variant, low: int, high: int) -> bool:
	if not (value is int or value is float):
		return false
	return is_finite(float(value)) and float(value) == floor(float(value)) and value >= low and value <= high

static func validate(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not _whole(raw.get("version"), 1, 1):
		return {}
	var bounds := {"gold": [0, 1000000000000], "wood": [0, 1000000000000], "camp": [1, Data.MAX_CAMP],
		"region": [0, 2], "unlocked": [0, 2], "stage": [1, 5], "wins": [0, 1000000000], "last_seen": [0, 4102444800]}
	var result := Data.starting_state()
	for key in bounds:
		if not _whole(raw.get(key), bounds[key][0], bounds[key][1]):
			return {}
		result[key] = int(raw[key])
	if result.region > result.unlocked or not raw.get("auto_advance") is bool:
		return {}
	result.auto_advance = raw.auto_advance
	if not raw.get("roster") is Array or raw.roster.is_empty() or raw.roster.size() > Data.HEROES.size():
		return {}
	var ids: Array = []
	result.roster = []
	for member in raw.roster:
		if not member is Dictionary or not member.get("id") is String:
			return {}
		if Data.hero(member.id).is_empty() or ids.has(member.id):
			return {}
		if not _whole(member.get("level"), 1, Data.MAX_LEVEL) or not _whole(member.get("gear"), 0, Data.MAX_GEAR):
			return {}
		ids.append(member.id)
		result.roster.append({"id": member.id, "level": int(member.level), "gear": int(member.gear)})
	if not raw.get("party") is Array or raw.party.is_empty() or raw.party.size() > 4:
		return {}
	result.party = []
	for id in raw.party:
		if not id is String or not ids.has(id) or result.party.has(id):
			return {}
		result.party.append(id)
	# 成就字段是后加的：旧存档没有它，按"未达成任何成就"处理，不判损坏。
	var unlocked: Array = []
	if raw.has("achievements"):
		if not raw.get("achievements") is Array:
			return {}
		for id in raw.achievements:
			if not id is String or not Achievements.is_known(id) or unlocked.has(id):
				return {}
			unlocked.append(id)
	result.achievements = unlocked
	return result
