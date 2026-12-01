extends RefCounted
## Versions 6–10 to v11, including the parallel roster, clock and codex.
const CampTime = preload("res://scripts/models/camp/camp_time.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Codex = preload("res://scripts/models/codex/codex.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const Format = preload("res://scripts/services/save_format.gd")


static func apply(migrated: Dictionary) -> Dictionary:
	if int(migrated.get("version", 6)) <= 6:
		migrated = _migrate_v6(migrated)
	if int(migrated.version) == 7:
		migrated.version = 8
		if not Format.whole(migrated.get("created_at"), 1, 4102444800):
			var last_v7: Variant = migrated.get("last_seen")
			migrated["created_at"] = int(last_v7) if Format.whole(last_v7, 1, 4102444800) else int(Time.get_unix_time_from_system())
		var created: int = int(migrated.get("created_at", int(Time.get_unix_time_from_system())))
		var seen: int = int(migrated.get("last_seen", created))
		if not CampTime.valid_first_date(migrated.get("first_play_date")):
			migrated["first_play_date"] = Data.date_string_from_unix(created)
		if not (migrated.get("game_seconds") is int or migrated.get("game_seconds") is float):
			migrated["game_seconds"] = CampTime.elapsed_from_timestamps(created, seen)
		if not migrated.get("daily_logs") is Dictionary:
			migrated["daily_logs"] = {}
	if int(migrated.version) == 8:
		migrated.version = 9
		Codex.sync_from_progress(migrated)
	if int(migrated.version) == 9:
		migrated.version = 10
		if not migrated.get("npc_bonds") is Dictionary:
			migrated["npc_bonds"] = CampNpcs.default_state()
		Codex.sync_from_progress(migrated)
	if int(migrated.version) == 10:
		migrated = _migrate_v10(migrated)
	return migrated


## 补齐双队 `party_b` 与 12 槽位身份映射（同时兼容 v6→v7 与本地 v7–v10→v11 升级）。
static func _ensure_parallel_slots(migrated: Dictionary, preserve_legacy_cleric := false) -> void:
	if not migrated.get("party_b") is Array:
		migrated["party_b"] = []
	var defaults := Data.identity_slots()
	var slots: Dictionary = {}
	if migrated.get("slots") is Dictionary:
		slots = (migrated.get("slots") as Dictionary).duplicate(true)
	if preserve_legacy_cleric:
		# v6 及更早的祈师槽位使用当时的持剑默认形象。
		var legacy: Variant = slots.get("cleric", {})
		if legacy is Dictionary and legacy.get("archetype", "cleric") == "cleric" and legacy.get("visual", "") == "":
			legacy["archetype"] = "cleric"
			legacy["name"] = legacy.get("name", Data.Glossary.job_name("cleric"))
			legacy["visual"] = "Humans/Knight/Paladin"
			slots["cleric"] = legacy
	for slot_id in Data.SLOTS:
		var key := String(slot_id)
		if slots.has(key):
			continue
		slots[key] = (defaults[key] as Dictionary).duplicate(true)
	migrated["slots"] = Data.normalize_slots(slots)


## v6→v7：补建营时间戳、二队字段，并把 6 个槽位扩到 12 个。
##
## **不替玩家编一支队伍** —— 老档的二队就是空的，让玩家自己决定要不要分兵；
## 自动拽走一队的人会让人打开游戏就发现队伍瘦了。
##
## **槽位必须在这里补齐**：`_slots_block()` 要求十二个槽位一个不少，而 v6 及更早的档
## 只认识前六个号。少一个就把整份存档判成"损坏" —— 玩家打开游戏看到的是**新旅团**，
## 原来的档被改名成 `.damaged`。（2026-11-25 真事，别再踩。）
## 补齐用 `identity_slots()` 的默认身份再走一遍 `normalize_slots`：老六个槽位的职业、
## 名字、立绘原样保留，新六个拿到合法职业和不撞车的立绘。
static func _migrate_v6(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 7
	if not Format.whole(migrated.get("created_at"), 1, 4102444800):
		var last: Variant = migrated.get("last_seen")
		migrated["created_at"] = int(last) if Format.whole(last, 1, 4102444800) else int(Time.get_unix_time_from_system())
	_ensure_parallel_slots(migrated, true)
	return migrated


## v10→v11：把此前独立演进的 6 槽位 v7–v10 存档平滑并入 12 槽位与双队 `party_b`。
static func _migrate_v10(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 11
	_ensure_parallel_slots(migrated)
	return migrated
