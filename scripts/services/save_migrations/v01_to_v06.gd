extends RefCounted
## Versions 1–5 to the initial v6 format.
const Data = preload("res://scripts/models/game_data.gd")


static func apply(migrated: Dictionary) -> Dictionary:
	if int(migrated.get("version", 1)) <= 1:
		migrated = _migrate_v1(migrated)
	if int(migrated.get("version", 2)) <= 2:
		migrated = _migrate_v2(migrated)
	if int(migrated.get("version", 3)) <= 3:
		migrated = _migrate_v3(migrated)
	if int(migrated.get("version", 4)) <= 4:
		migrated = _migrate_v4(migrated)
	if int(migrated.version) == 5:
		# Older versions paid every recorded unlock immediately.
		migrated.version = 6
		migrated.pending_achievement_rewards = []
	return migrated


## v1→v2：50 级压到 20 级（按 2.5 折算），补上秘银与专精字段。
## 迁移不赠予突破：等级到了 10 级仍需要花 1 枚秘银突破后才能选专精。
static func _migrate_v1(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 2
	migrated["metals"] = 0
	migrated["metal_clock"] = 0.0
	var roster: Array = []
	if migrated.get("roster") is Array:
		for member in migrated.roster:
			if not member is Dictionary:
				continue
			var scaled := 1
			if member.get("level") is int or member.get("level") is float:
				scaled = clampi(int(round(float(member.level) / 2.5)), 1, Data.MAX_LEVEL)
			roster.append({"id": String(member.get("id", "")), "level": scaled,
				"gear": int(member.get("gear", 0)), "broken": false, "awakened": false, "spec": ""})
	migrated["roster"] = roster
	return migrated


## v2→v3：天赋是"后加字段"，缺了由模型按 hero_id 补一份，
## 所以这一步只是把版本号推上去，不往档里塞任何数值。
static func _migrate_v2(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 3
	return migrated


## v4→v5：角色身份从"固定六人"变成"六个人形坑位"。
## 老档里 id 就是职业，所以身份映射直接取恒等映射（槽位号 == 职业、名字沿用模板名），
## 每个成员身上补一个 archetype 字段。老档不会凭空换人，也不会重掷天赋。
static func _migrate_v4(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 5
	if not migrated.get("slots") is Dictionary:
		migrated["slots"] = Data.identity_slots()
		# 早期存档的祈师外观由 v6 迁移按当时的默认形象补齐。
		migrated.slots.cleric.erase("visual")
	if not migrated.get("seed") is int:
		migrated["seed"] = 0
	if not migrated.get("lobby_rolled") is int:
		migrated["lobby_rolled"] = 0
	if migrated.get("roster") is Array:
		for member in migrated.roster:
			if member is Dictionary and not member.has("archetype"):
				member["archetype"] = String(member.get("id", ""))
	return migrated


## v3→v4：区域进度与天赋免费计时同样按零值处理。
## v3 里已经有 cleared（首通记录），它正好是 v4 的追随者来源，不需要额外换算。
static func _migrate_v3(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 4
	if not migrated.get("progress") is Dictionary:
		migrated["progress"] = {}
	if not (migrated.get("talent_free_at") is int or migrated.get("talent_free_at") is float):
		migrated["talent_free_at"] = 0
	return migrated
