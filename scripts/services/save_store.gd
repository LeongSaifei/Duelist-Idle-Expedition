extends RefCounted
## Versioned JSON saves. A validated prior save is kept as a recovery copy.
const Data = preload("res://scripts/models/game_data.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
## 已通关关卡列表的长度上限：比关卡表宽松很多，只用来挡住明显被改坏的存档。
const MAX_CLEARED := 64
## 本机支持的存档版本上界。改存档结构时**必须**同步抬这个数，
## 否则新档会被"未来版本保护"当成更新版本、直接拒绝读取。
##   v1 五十级制 / v2 二十级制 + 秘银 / v3 天赋 / v4 区域进度 + 天赋每日免费
##   v5 身份槽位（六个人形坑位）/ v6 成就奖励改为手动领取 / v7 二队 `party_b`
const CURRENT_VERSION := 7
## 营火没有玩法上限（成本是指数软墙），这里只是存档校验的兜底水位：
## 1.22^199 已经远超任何人类能刷到的量，写坏到超过它也说明文件被动过了。
const MAX_CAMP_SAVED := 200
## 区域进度 / 已通关列表的形状上限：比现在的关卡表宽松很多，只用来挡住明显被改坏的存档。
const MAX_PROGRESS := 64
## 重置前保留的备份格式：`<存档名>.before-reset-<时间戳>-<usec>.json`
const RESET_PREFIX := ".before-reset-"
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

## 恢复最近一次"重置前"的备份。恢复本身也可回退：write() 会先把当前主存档复制成 .bak，
## 所以"重置 → 恢复 → 又想回到重置后的状态"这条路没有断。
func restore_latest() -> Dictionary:
	if not writable:
		return {"ok": false, "reason": "当前存档受到版本保护，未做恢复。", "state": {}}
	var file := latest_reset_backup()
	if file.is_empty():
		return {"ok": false, "reason": "找不到可恢复的重置备份。", "state": {}}
	var data := validate(_decode(file))
	if data.is_empty():
		return {"ok": false, "reason": "备份文件无法通过校验，未做恢复。", "state": {}}
	var error := write(data)
	if error != OK:
		return {"ok": false, "reason": "恢复写入失败（错误码 %d），当前进度未变。" % error, "state": {}}
	return {"ok": true, "reason": "", "state": data, "file": file}


## 重置前备份是 `<存档名>.before-reset-<unix>-<usec>.json`，这里取最近的一份。
## 用文件名里的时间戳排序，而不是文件 mtime：连点两次重置时 mtime 可能落在同一秒。
func latest_reset_backup() -> String:
	var folder := path.get_base_dir()
	var prefix := path.get_file() + RESET_PREFIX
	var best := ""
	var best_stamp := -1
	var dir := DirAccess.open(folder)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.begins_with(prefix) and entry.ends_with(".json"):
			var stamp := _stamp_of(entry.trim_prefix(prefix))
			if stamp > best_stamp:
				best_stamp = stamp
				best = folder.path_join(entry)
		entry = dir.get_next()
	dir.list_dir_end()
	return best


## 把 `<unix>-<usec>.json` 拼成单调可比的一串：unix 秒 × 1e6 + usec。
static func _stamp_of(tail: String) -> int:
	var parts := String(tail).split(".")[0].split("-")
	if parts.size() < 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return -1
	return int(parts[0]) * 1000000 + int(parts[1])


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
	# 版本号超过本机支持的上界（CURRENT_VERSION）才算"来自更新版本"。
	# 这条一定要跟着 CURRENT_VERSION 一起改，否则新档会被自己判成未来档。
	if raw is Dictionary and int(raw.get("version", 0)) > CURRENT_VERSION:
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
	if not raw is Dictionary or not _whole(raw.get("version"), 1, CURRENT_VERSION):
		return {}
	# 老版本存档读进来先迁移，不要求玩家手动处理。
	var source: Dictionary = _migrate(raw) if int(raw.get("version")) < CURRENT_VERSION else raw
	var bounds := {"gold": [0, 1000000000000], "wood": [0, 1000000000000],
		"metals": [0, Data.METAL_CAP], "camp": [1, MAX_CAMP_SAVED],
		"region": [0, Data.REGIONS.size() - 1], "unlocked": [0, Data.REGIONS.size() - 1],
		"stage": [1, Data.STAGES_PER_REGION], "wins": [0, 1000000000],
		"last_seen": [0, 4102444800]}
	var result := Data.starting_state()
	for key in bounds:
		if not _whole(source.get(key), bounds[key][0], bounds[key][1]):
			return {}
		result[key] = int(source[key])
	# 星台计时是小数秒，不能用整数校验。
	var clock: Variant = source.get("metal_clock", 0.0)
	if not (clock is int or clock is float) or not is_finite(float(clock)):
		return {}
	if float(clock) < 0.0 or float(clock) >= float(Data.METAL_PERIOD):
		return {}
	result.metal_clock = float(clock)
	if result.region > result.unlocked or not source.get("auto_advance") is bool:
		return {}
	result.auto_advance = source.auto_advance
	# 上限必须是**旅团名额**（12），不是职业数（6）。写死 HEROES.size() 的时候，
	# 玩家招到第 7 个人就会连写盘都过不了校验，整份档又被判成损坏。
	if not source.get("roster") is Array or source.roster.is_empty() or source.roster.size() > Data.ROSTER_LIMIT:
		return {}
	# 身份映射（槽位 → 职业 + 名字）先落位：成员里的 spec 校验要靠它才知道这人是哪一行。
	var slots := _slots_block(source.get("slots", null))
	if slots.is_empty():
		return {}
	result.slots = slots
	if not _whole(source.get("seed", 0), 0, 2147483647):
		return {}
	result.seed = int(source.get("seed", 0))
	if not _whole(source.get("lobby_rolled", 0), 0, 1000000000):
		return {}
	result.lobby_rolled = int(source.get("lobby_rolled", 0))
	var ids: Array = []
	result.roster = []
	for member in source.roster:
		if not member is Dictionary or not member.get("id") is String:
			return {}
		# id 现在是**槽位号**，不是职业；职业在 archetype 上，且必须是存在的模板。
		if not Data.SLOTS.has(member.id) or ids.has(member.id):
			return {}
		var archetype := String(member.get("archetype", member.id))
		if Data.hero(archetype).is_empty():
			return {}
		if not _whole(member.get("level"), 1, Data.MAX_LEVEL) or not _whole(member.get("gear"), 0, Data.MAX_GEAR):
			return {}
		if not member.get("broken", false) is bool or not member.get("awakened", false) is bool:
			return {}
		var spec := String(member.get("spec", ""))
		if not spec.is_empty() and Data.spec_of(archetype, spec).is_empty():
			return {}
		ids.append(member.id)
		var member_row := {"id": member.id, "archetype": archetype,
			"level": int(member.level), "gear": int(member.gear),
			"broken": bool(member.get("broken", false)), "awakened": bool(member.get("awakened", false)),
			"spec": spec}
		# 天赋是 v3 加的：旧存档没有就留空，读进模型后由 talent_of() 按 hero_id 补一份，
		# 这样"老档也能带天赋"而不用在迁移里发明数值。
		var talent := _talent_block(member.get("talent", null))
		if not talent.is_empty():
			member_row["talent"] = talent
		result.roster.append(member_row)
	# 两支队伍：一队沿用 `party`（必须非空），二队 `party_b` 可以为空。
	# **人员不许跨队重复** —— 这是"同一成员不能同时在两队"的存档执法点，
	# 模型里的 can_join() 是第二道；两道都挡，是因为改存档比点按钮容易得多。
	var claimed := {}
	for team in Data.EXPEDITION_TEAMS:
		var key := String(Data.PARTY_KEYS[team])
		var raw_team: Variant = source.get(key, [] if team > 0 else null)
		if not raw_team is Array or raw_team.size() > Data.PARTY_LIMIT:
			return {}
		if team == 0 and raw_team.is_empty():
			return {}
		var team_ids: Array = []
		for id in raw_team:
			if not id is String or not ids.has(id) or claimed.has(id):
				return {}
			claimed[id] = true
			team_ids.append(id)
		result[key] = team_ids
	# 成就字段是后加的：旧存档没有它，按"未达成任何成就"处理，不判损坏。
	var unlocked: Array = []
	if source.has("achievements"):
		if not source.get("achievements") is Array:
			return {}
		for id in source.achievements:
			if not id is String or not Achievements.is_known(id) or unlocked.has(id):
				return {}
			unlocked.append(id)
	result.achievements = unlocked
	if not source.get("pending_achievement_rewards") is Array:
		return {}
	for id in source.pending_achievement_rewards:
		if not unlocked.has(id) or result.pending_achievement_rewards.has(id):
			return {}
		result.pending_achievement_rewards.append(id)
	# 远征「已通关」记录同样是后加的：旧存档没有它，按"一关都没打过"处理。
	# 只校验形状（字符串数组 / 去重 / 上限），**不校验关卡 id 是否还在当前关卡表里**：
	# 以后加关卡、改关卡 id 时，旧存档里那个过期的 id 不该让整份存档报废。
	var cleared: Array = []
	if source.has("cleared"):
		if not source.get("cleared") is Array or source.cleared.size() > MAX_CLEARED:
			return {}
		var seen := {}
		for id in source.cleared:
			if not id is String or id.is_empty() or seen.has(id):
				return {}
			seen[id]=true
			var key:=Data.canonical_stage_id(id)
			if not cleared.has(key):cleared.append(key)
	result.cleared = cleared
	# In the 15-stage campaign this duel had no next region to unlock.
	if result.unlocked == 2 and cleared.has(Data.stage_id(2, Data.DUEL_STAGE)):
		result.unlocked = 3
	# 区域进度：key 必须是区域下标，值不能超过 PROGRESS_FULL。
	# 这是 v4 加的字段，旧档没有就按"一关都没打过"处理。
	var progress: Dictionary = {}
	if source.has("progress"):
		if not source.get("progress") is Dictionary or source.progress.size() > MAX_PROGRESS:
			return {}
		for key in source.progress:
			if not key is String or not key.is_valid_int():
				return {}
			if not _whole(source.progress[key], 0, Data.PROGRESS_FULL):
				return {}
			progress[key] = int(source.progress[key])
	result.progress = progress
	# 同归于尽的通关次数：后加的字段，旧档没有就当没打过。
	# 只是计数，不参与任何数值计算，所以允许缺省、也不需要迁移。
	if source.has("mutual_wins"):
		if not _whole(source.get("mutual_wins"), 0, 1000000):
			return {}
		result.mutual_wins = int(source.mutual_wins)
	# 天赋每日免费的计时（v4）：旧档没有就按"没享受过免费"处理。
	if source.has("talent_free_at"):
		if not _whole(source.get("talent_free_at"), 0, 4102444800):
			return {}
		result.talent_free_at = int(source.talent_free_at)
	# 职业专属材料同样是后加的：旧存档没有 materials 字段，按"一份都没有"处理；
	# 只认 MATERIALS 表里存在的 id，多出来的键直接忽略（不像天赋那样会决定数值，不必判损坏）。
	var mats: Dictionary = {}
	var stored: Variant = source.get("materials", {})
	if not stored is Dictionary:
		return {}
	for entry in Data.MATERIALS:
		var mat_id := String(entry.id)
		if mat_id == "wood":
			continue
		if not _whole(stored.get(mat_id, 0), 0, 1000000000000):
			return {}
		mats[mat_id] = int(stored.get(mat_id, 0))
	result.materials = mats
	# 待招募角色的天赋表：只认已知英雄，倍率必须在合法区间内。
	# 形状不对就整份丢掉重roll（天赋是体验向的，不值得让存档因此报废）。
	var talents: Dictionary = {}
	if source.get("talents") is Dictionary:
		for slot_id in Data.SLOTS:
			var key := String(slot_id)
			var entry: Variant = source.talents.get(key, null)
			if not entry is Dictionary:
				continue
			var block := _talent_block(entry)
			if block.is_empty():
				continue
			block["attempt"] = maxi(0, int(entry.get("attempt", 0)))
			talents[key] = block
	result.talents = talents
	# 营火天花板（camp_cap）与等级硬墙（level_cap）都**不在这里夹紧**。
	# 理由：它们是"还能不能继续涨"的闸门，不是"已经涨到多少"的合法性判据。
	# 老存档本来就可能有比新规则更高的营火/等级，夹一刀等于白送一次数据丢失；
	# 而这条规则在两个地方已经生效了 —— upgrade_camp() 撞天花板就拒绝、
	# restore_state() 保证读进来的状态自洽。存档层只挡"结构坏了"，不替玩家做减法。
	return result


## 身份映射的形状检查：六个槽位都必须在、职业必须是存在的模板、名字非空。
## 任何一处不对就返回空字典 —— 调用方据此判"整份存档坏了"。
## 这里不做"缺的就补恒等映射"的兜底：补出来的名字和职业是假的，
## 玩家会看到"莱恩变成了圣骑士"这种没发生过的事，不如老实报损坏走备份。
static func _slots_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var block := {}
	for slot_id in Data.SLOTS:
		var key := String(slot_id)
		var entry: Variant = source.get(key, null)
		if not entry is Dictionary:
			return {}
		var archetype := String(entry.get("archetype", ""))
		var hero_name := String(entry.get("name", ""))
		if Data.hero(archetype).is_empty() or hero_name.strip_edges().is_empty():
			return {}
		var row := {"archetype": archetype, "name": hero_name}
		# 立绘是 v7 才进档的：老档没有这一项是**合法**的（读档时 normalize_slots
		# 按职业补一张），但写下来的就必须原样还回去 —— 否则每读一次档，
		# 玩家队伍的脸都会重新分一次，同职业的两个槽位还会换位。
		var visual: Variant = entry.get("visual", null)
		if visual is String and not String(visual).strip_edges().is_empty():
			row["visual"] = String(visual)
		block[key] = row
	return block


## 天赋三项必须是 [0.5, 2.0] 内的有限数；任何一项缺失或不合法就整块作废。
static func _talent_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var block := {}
	for key in Data.TALENT_KEYS:
		var value: Variant = source.get(key, null)
		if not (value is int or value is float):
			return {}
		if not is_finite(float(value)) or float(value) < 0.5 or float(value) > 2.0:
			return {}
		block[key] = float(value)
	return block


## 迁移链：v1 → v2 → v3 → v4，每一段只做自己那一步，串起来交给 validate。
## 迁移的目标是"让老档能读"，不是"帮老档补齐所有新玩法内容"：
## 进度、天赋这些缺了都有合理的零值，不该由迁移去发明数值。
static func _migrate(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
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
	if int(migrated.get("version", 6)) <= 6:
		migrated = _migrate_v6(migrated)
	return migrated


## v6→v7：补二队字段 + 把 6 个槽位扩到 12 个。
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
	if not migrated.get("party_b") is Array:
		migrated["party_b"] = []
	var defaults := Data.identity_slots()
	var slots: Dictionary = {}
	if migrated.get("slots") is Dictionary:
		slots = (migrated.get("slots") as Dictionary).duplicate(true)
	for slot_id in Data.SLOTS:
		var key := String(slot_id)
		if slots.has(key):
			continue
		slots[key] = (defaults[key] as Dictionary).duplicate(true)
	var member_ids: Array = []
	if migrated.get("roster") is Array:
		for member in migrated.roster:
			if member is Dictionary:
				member_ids.append(String(member.get("id", "")))
	migrated["slots"] = Data.normalize_slots(slots, member_ids)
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
