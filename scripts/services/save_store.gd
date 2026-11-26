extends RefCounted
## Versioned JSON saves. A validated prior save is kept as a recovery copy.
const Data = preload("res://scripts/models/game_data.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
## 已通关关卡列表的长度上限：比关卡表宽松很多，只用来挡住明显被改坏的存档。
const MAX_CLEARED := 64
## 本机支持的存档版本上界。改存档结构时**必须**同步抬这个数，
## 否则新档会被"未来版本保护"当成更新版本、直接拒绝读取。
##   v1 五十级制 / v2 二十级制 + 秘银 / v3 天赋 / v4 区域进度 + 天赋每日免费
##   v5 槽位身份 / v6 待领成就 / v7 建营时间戳或双队 party_b / v8 营历每日产出账本 / v9 异闻图鉴 / v10 营地邻里情谊 / v11 双队 party_b 与 12 槽位统一
const CURRENT_VERSION := 11
const MAX_DAILY_LOGS := 400
const DAILY_LOG_KEYS := ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals", "offline_s", "battles"]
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


## 返回最近一次重置/导入前备份的元信息（路径与 unix 秒级时间戳），供档案页展示。
func latest_reset_backup_info() -> Dictionary:
	var file := latest_reset_backup()
	if file.is_empty():
		return {}
	var prefix := path.get_file() + RESET_PREFIX
	var tail := file.get_file().trim_prefix(prefix)
	var parts := String(tail).split(".")[0].split("-")
	var unix_ts := int(parts[0]) if parts.size() >= 1 and parts[0].is_valid_int() else 0
	return {"path": file, "name": file.get_file(), "unix": unix_ts}


## 导出当前有效存档到指定路径（原子写入，不改动主存档）。
func export_to_file(state: Dictionary, dest_path: String) -> Error:
	if dest_path.strip_edges().is_empty() or validate(state).is_empty():
		return ERR_INVALID_DATA
	var saved := state.duplicate(true)
	saved.last_seen = maxi(int(saved.last_seen), int(Time.get_unix_time_from_system()))
	var tmp := dest_path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(saved, "\t"))
	file.flush()
	var err := file.get_error()
	file.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(tmp, dest_path)


## 从外部 JSON 文件导入存档：严格校验并自动迁移旧版本，覆盖前先把当前进度备份为 .before-reset。
func import_from_file(src_path: String, current_state: Dictionary) -> Dictionary:
	if not writable:
		return {"ok": false, "reason": "当前存档受到版本保护，无法导入。", "state": {}}
	if src_path.strip_edges().is_empty() or not FileAccess.file_exists(src_path):
		return {"ok": false, "reason": "找不到指定的存档文件。", "state": {}}
	var raw: Variant = _decode(src_path)
	if raw is Dictionary and int(raw.get("version", 0)) > CURRENT_VERSION:
		return {"ok": false, "reason": "该存档来自更新版本，无法导入。", "state": {}}
	var data := validate(raw)
	if data.is_empty():
		return {"ok": false, "reason": "所选文件不是有效的远征旅团存档，当前进度未受影响。", "state": {}}
	var err := replace_with_backup(current_state, data)
	if err != OK:
		return {"ok": false, "reason": warning if not warning.is_empty() else ("导入写入失败（错误码 %d）。" % err), "state": {}}
	return {"ok": true, "reason": "", "state": data, "file": src_path}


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
		"last_seen": [0, 4102444800], "created_at": [1, 4102444800]}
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
	# 建营首日日期（YYYY-MM-DD）：记录玩家第一天玩的真实日期。缺省时由 created_at 推算。
	var first_date_raw: Variant = source.get("first_play_date", "")
	if first_date_raw is String and Data.is_valid_date_string(String(first_date_raw)):
		result["first_play_date"] = String(first_date_raw)
	elif source.has("first_play_date") and not (first_date_raw is String and String(first_date_raw).is_empty()):
		return {}
	else:
		result["first_play_date"] = Data.date_string_from_unix(int(result.created_at))
	# 营历累计有效时长（在线 + 有收益挂机秒数）：驱动游戏年/季/日与昼夜时刻。
	if source.has("game_seconds"):
		var raw_gs: Variant = source.get("game_seconds")
		if not (raw_gs is int or raw_gs is float) or not is_finite(float(raw_gs)) or float(raw_gs) < 0.0 or float(raw_gs) > 1000000000000.0:
			return {}
		result["game_seconds"] = float(raw_gs)
	else:
		result["game_seconds"] = Data.STARTING_DAY_SECONDS + float(clampi(int(result.last_seen) - int(result.created_at), 0, Data.OFFLINE_CAP_SECONDS))
	# 营历每日产出记录（按建营第 N 天索引）：挂机与在线产出均按营历日（20 分钟/天）累计。
	var daily_logs: Dictionary = {}
	if source.has("daily_logs"):
		var raw_logs: Variant = source.get("daily_logs")
		if not raw_logs is Dictionary or raw_logs.size() > MAX_DAILY_LOGS:
			return {}
		for day_key in raw_logs:
			if not day_key is String or not String(day_key).is_valid_int() or int(day_key) < 1 or int(day_key) > 10000000:
				return {}
			var entry: Variant = raw_logs[day_key]
			if not entry is Dictionary:
				return {}
			var cleaned := {}
			for field in DAILY_LOG_KEYS:
				if entry.has(field):
					if not _whole(entry[field], 0, 1000000000000):
						return {}
					var amount := int(entry[field])
					if amount > 0:
						cleaned[field] = amount
			if not cleaned.is_empty():
				daily_logs[String(day_key)] = cleaned
	result["daily_logs"] = daily_logs
	# 营地邻里情谊（v10）：旧档省略时初始化为空记录，存在时按白名单校验形状。
	if source.has("npc_bonds"):
		var bonds_data := _npc_bonds_block(source.get("npc_bonds", null))
		if bonds_data.is_empty():
			return {}
		result["npc_bonds"] = bonds_data
	else:
		result["npc_bonds"] = CampNpcs.default_state()
	# 异闻图鉴（v9/v10）：旧档或省略字段时从 cleared/roster/npc_bonds 补齐；存在时按白名单校验形状。
	if source.has("codex"):
		var codex_data := _codex_block(source.get("codex", null))
		if codex_data.is_empty():
			return {}
		result.codex = codex_data
	else:
		result.codex = Codex.default_state()
	Codex.sync_from_progress(result, false)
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
	if int(migrated.version) == 7:
		migrated.version = 8
		if not _whole(migrated.get("created_at"), 1, 4102444800):
			var last_v7: Variant = migrated.get("last_seen")
			migrated["created_at"] = int(last_v7) if _whole(last_v7, 1, 4102444800) else int(Time.get_unix_time_from_system())
		var created: int = int(migrated.get("created_at", int(Time.get_unix_time_from_system())))
		var seen: int = int(migrated.get("last_seen", created))
		if not (migrated.get("first_play_date") is String and Data.is_valid_date_string(String(migrated.get("first_play_date")))):
			migrated["first_play_date"] = Data.date_string_from_unix(created)
		if not (migrated.get("game_seconds") is int or migrated.get("game_seconds") is float):
			migrated["game_seconds"] = Data.STARTING_DAY_SECONDS + float(clampi(seen - created, 0, Data.OFFLINE_CAP_SECONDS))
		if not migrated.get("daily_logs") is Dictionary:
			migrated["daily_logs"] = {}
	if int(migrated.version) == 8:
		migrated.version = 9
		Codex.sync_from_progress(migrated, false)
	if int(migrated.version) == 9:
		migrated.version = 10
		if not migrated.get("npc_bonds") is Dictionary:
			migrated["npc_bonds"] = CampNpcs.default_state()
		Codex.sync_from_progress(migrated, false)
	if int(migrated.version) == 10:
		migrated = _migrate_v10(migrated)
	return migrated


## 补齐双队 `party_b` 与 12 槽位身份映射（同时兼容 v6→v7 与本地 v7–v10→v11 升级）。
static func _ensure_parallel_slots(migrated: Dictionary) -> void:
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
	if not _whole(migrated.get("created_at"), 1, 4102444800):
		var last: Variant = migrated.get("last_seen")
		migrated["created_at"] = int(last) if _whole(last, 1, 4102444800) else int(Time.get_unix_time_from_system())
	_ensure_parallel_slots(migrated)
	return migrated


## v10→v11：把此前独立演进的 6 槽位 v7–v10 存档平滑并入 12 槽位与双队 `party_b`。
static func _migrate_v10(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 11
	_ensure_parallel_slots(migrated)
	return migrated


static func _npc_bonds_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var entries_raw: Variant = source.get("entries", {})
	if not entries_raw is Dictionary or (entries_raw as Dictionary).size() > 64:
		return {}
	if not _whole(source.get("daily_tokens_day", 1), 1, 10000000):
		return {}
	if not _whole(source.get("daily_tokens_used", 0), 0, 100):
		return {}
	var entries := {}
	for key in entries_raw:
		if not key is String or not CampNpcs.is_known(String(key)) or not entries_raw[key] is Dictionary:
			return {}
		var row: Dictionary = entries_raw[key]
		if not row.get("met", false) is bool:
			return {}
		if not _whole(row.get("bond", 0), 0, 999999):
			return {}
		if not _whole(row.get("talks", 0), 0, 1000000) or not _whole(row.get("gifts", 0), 0, 1000000) or not _whole(row.get("stories", 0), 0, 1000000):
			return {}
		var bond := int(row.get("bond", 0))
		entries[String(key)] = {
			"met": bool(row.get("met", false)) or bond > 0,
			"bond": bond,
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
		}
	return {
		"entries": entries,
		"daily_tokens_day": int(source.get("daily_tokens_day", 1)),
		"daily_tokens_used": int(source.get("daily_tokens_used", 0)),
	}


static func _codex_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var monsters_raw: Variant = source.get("monsters", {})
	var humans_raw: Variant = source.get("humans", {})
	var neighbors_raw: Variant = source.get("neighbors", {})
	var claimed_raw: Variant = source.get("claimed_milestones", [])
	if not monsters_raw is Dictionary or not humans_raw is Dictionary or not neighbors_raw is Dictionary or not claimed_raw is Array:
		return {}
	if monsters_raw.size() > 256 or humans_raw.size() > 256 or neighbors_raw.size() > 64 or claimed_raw.size() > 64:
		return {}
	var monsters := {}
	for key in monsters_raw:
		if not key is String or key.is_empty() or not monsters_raw[key] is Dictionary:
			return {}
		var row: Dictionary = monsters_raw[key]
		if not row.get("seen", false) is bool or not row.get("defeated", false) is bool or not row.get("unread", false) is bool:
			return {}
		if not _whole(row.get("kills", 0), 0, 1000000000):
			return {}
		var defeated := bool(row.get("defeated", false))
		monsters[key] = {
			"seen": bool(row.get("seen", false)) or defeated,
			"defeated": defeated,
			"kills": int(row.get("kills", 0)),
			"unread": bool(row.get("unread", false)),
		}
	var humans := {}
	for key in humans_raw:
		if not key is String or key.is_empty() or not humans_raw[key] is Dictionary:
			return {}
		var row: Dictionary = humans_raw[key]
		if not row.get("recruited", false) is bool or not row.get("unread", false) is bool:
			return {}
		humans[key] = {
			"recruited": bool(row.get("recruited", false)),
			"unread": bool(row.get("unread", false)),
		}
	var neighbors := {}
	for key in neighbors_raw:
		if not key is String or not CampNpcs.is_known(String(key)) or not neighbors_raw[key] is Dictionary:
			return {}
		var row: Dictionary = neighbors_raw[key]
		if not row.get("met", false) is bool or not row.get("unread", false) is bool:
			return {}
		neighbors[String(key)] = {
			"met": bool(row.get("met", false)),
			"unread": bool(row.get("unread", false)),
		}
	var claimed: Array = []
	for id in claimed_raw:
		if not id is String or not Codex.is_known_milestone(id) or claimed.has(id):
			return {}
		claimed.append(id)
	return {"monsters": monsters, "humans": humans, "neighbors": neighbors, "claimed_milestones": claimed}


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
