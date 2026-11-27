extends RefCounted
## Versioned JSON saves. A validated prior save is kept as a recovery copy.
const Data = preload("res://scripts/models/game_data.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
## 已通关关卡列表的长度上限：比关卡表宽松很多，只用来挡住明显被改坏的存档。
const MAX_CLEARED := 64
## 本机支持的存档版本上界。改存档结构时**必须**同步抬这个数，
## 否则新档会被"未来版本保护"当成更新版本、直接拒绝读取。
##   v1 五十级制 / v2 二十级制 + 秘银 / v3 天赋 / v4 区域进度 + 天赋每日免费
##   v5 槽位身份 / v6 待领成就 / v7 建营时间戳或双队 party_b / v8 营历每日产出账本 / v9 异闻图鉴 / v10 营地邻里情谊 / v11 双队 party_b 与 12 槽位统一 / v12 战前布阵持久化与兵装锻坊 / v13 本阵跨系统中枢（行商集市与岁时礼仪防刷）/ v14 随身行囊与万屋商铺 / v15 行囊全链路联动（床之间珍玩陈设、物品上锁/未阅、军阵鼓令与淬锋玉砂）
const CURRENT_VERSION := 15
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
		var bonds_data := _npc_bonds_block(source.get("npc_bonds", null), int(result.camp))
		if bonds_data.is_empty():
			return {}
		result["npc_bonds"] = bonds_data
	else:
		var def_bonds := CampNpcs.default_state()
		var seeded_wt: Array = []
		for t in CampNpcs.UNLOCK_TIERS:
			if int(t) <= int(result.camp):
				seeded_wt.append(int(t))
		def_bonds["welcomed_tiers"] = seeded_wt
		result["npc_bonds"] = def_bonds
	# 异闻图鉴（v9/v10）：旧档或省略字段时从 cleared/roster/npc_bonds 补齐；存在时按白名单校验形状。
	if source.has("codex"):
		var codex_data := _codex_block(source.get("codex", null))
		if codex_data.is_empty():
			return {}
		result.codex = codex_data
	else:
		result.codex = Codex.default_state()
	Codex.sync_from_progress(result, false)
	# 兵装锻坊（v12）：旧档省略时初始化为空锻坊；存在时按白名单校验刀铭、研造、油膏与双队涂抹。
	if source.has("forge"):
		var forge_data := _forge_block(source.get("forge", null), ids)
		if forge_data.is_empty():
			return {}
		result["forge"] = forge_data
	else:
		result["forge"] = ForgeWorkshop.default_state()
	# 战前排兵布阵记忆（v12）：按地形 map_id 记录成员格点，旧档缺省视为空字典；存在时按白名单校验形状。
	if source.has("formations"):
		var formations_data: Variant = _formations_block(source.get("formations", null))
		if formations_data == null:
			return {}
		result["formations"] = formations_data
	else:
		result["formations"] = {}
	# 本阵跨系统中枢（v13）：行商集市限购与岁时庭院礼仪每日防刷记录，旧档缺省初始化为空块。
	if source.has("camp_hub"):
		var hub_data := _camp_hub_block(source.get("camp_hub", null))
		if hub_data.is_empty():
			return {}
		result["camp_hub"] = hub_data
	else:
		result["camp_hub"] = CampHub.default_state()
	# 随身行囊与万屋商铺（v14）：旧档缺省时初始化为空行囊/空商铺；存在时按白名单校验。
	if source.has("inventory"):
		var inv_data := _inventory_block(source.get("inventory", null))
		if inv_data.is_empty():
			return {}
		result["inventory"] = inv_data
	else:
		result["inventory"] = BagShop.default_inventory()
	if source.has("shop"):
		var shop_data := _shop_block(source.get("shop", null))
		if shop_data.is_empty():
			return {}
		result["shop"] = shop_data
	else:
		result["shop"] = BagShop.default_shop()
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
	if int(migrated.version) == 11:
		migrated = _migrate_v11(migrated)
	if int(migrated.version) == 12:
		migrated = _migrate_v12(migrated)
	if int(migrated.version) == 13:
		migrated = _migrate_v13(migrated)
	if int(migrated.version) == 14:
		migrated = _migrate_v14(migrated)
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


## v11→v12：补齐战前布阵记忆与兵装锻坊（刀铭、研造、油膏、双队涂抹与统计）默认状态。
static func _migrate_v11(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 12
	if not migrated.get("formations") is Dictionary:
		migrated["formations"] = {}
	if not migrated.get("forge") is Dictionary:
		migrated["forge"] = ForgeWorkshop.default_state()
	return migrated


## v12→v13：补齐本阵跨系统中枢（行商集市每日限购与岁时庭院礼仪防刷）默认状态。
static func _migrate_v12(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 13
	if not migrated.get("camp_hub") is Dictionary:
		migrated["camp_hub"] = CampHub.default_state()
	return migrated


## v13→v14：补齐随身行囊（inventory）与万屋商铺（shop）默认状态。
static func _migrate_v13(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 14
	if not migrated.get("inventory") is Dictionary:
		migrated["inventory"] = BagShop.default_inventory()
	if not migrated.get("shop") is Dictionary:
		migrated["shop"] = BagShop.default_shop()
	return migrated


## v14→v15：补齐行囊床之间陈设（displayed_curios）、锁定防误售（locked_items）、新入囊角标（unseen）与军阵鼓令/淬锋玉砂状态。
static func _migrate_v14(raw: Dictionary) -> Dictionary:
	var migrated := raw.duplicate(true)
	migrated["version"] = 15
	BagShop.ensure_inventory(migrated)
	return migrated


static func _inventory_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	var raw_items: Variant = source.get("items", {})
	if not raw_items is Dictionary:
		return {}
	var items := {}
	for k in raw_items:
		if not k is String or not BagShop.is_known_item(String(k)):
			return {}
		if not _whole(raw_items[k], 0, BagShop.MAX_STACK):
			return {}
		var amt := int(raw_items[k])
		if amt > 0:
			items[String(k)] = amt
	var raw_disc: Variant = source.get("discovered", [])
	if not raw_disc is Array:
		return {}
	var discovered: Array = []
	for d in raw_disc:
		if not d is String or not BagShop.is_known_item(String(d)):
			return {}
		if not discovered.has(String(d)):
			discovered.append(String(d))
	var raw_disp: Variant = source.get("displayed_curios", [])
	if not raw_disp is Array or (raw_disp as Array).size() > BagShop.MAX_DISPLAYED_CURIOS:
		return {}
	var displayed_curios: Array = []
	for dc in raw_disp:
		if not dc is String or not BagShop.is_curio_id(String(dc)):
			return {}
		var sdc := String(dc)
		if int(items.get(sdc, 0)) > 0 and not displayed_curios.has(sdc):
			displayed_curios.append(sdc)
	var raw_locked: Variant = source.get("locked_items", [])
	if not raw_locked is Array:
		return {}
	var locked_items: Array = []
	for li in raw_locked:
		if not li is String or not BagShop.is_known_item(String(li)):
			return {}
		var sli := String(li)
		if not locked_items.has(sli):
			locked_items.append(sli)
	var raw_unseen: Variant = source.get("unseen", [])
	if not raw_unseen is Array:
		return {}
	var unseen: Array = []
	for ui_id in raw_unseen:
		if not ui_id is String or not BagShop.is_known_item(String(ui_id)):
			return {}
		var sui := String(ui_id)
		if int(items.get(sui, 0)) > 0 and not unseen.has(sui):
			unseen.append(sui)
	var raw_charms: Variant = source.get("charms", {})
	if not raw_charms is Dictionary:
		return {}
	if not _whole(raw_charms.get("fortune_wins", 0), 0, BagShop.MAX_CHARM_WINS):
		return {}
	if not _whole(raw_charms.get("edict_wins", 0), 0, BagShop.MAX_CHARM_WINS):
		return {}
	if not _whole(raw_charms.get("drum_wins", 0), 0, BagShop.MAX_CHARM_WINS):
		return {}
	if not _whole(raw_charms.get("temper_ready", 0), 0, BagShop.MAX_TEMPER_STACK):
		return {}
	var raw_stats: Variant = source.get("stats", {})
	if not raw_stats is Dictionary:
		return {}
	if not _whole(raw_stats.get("used_total", 0), 0, 1000000000):
		return {}
	if not _whole(raw_stats.get("curios_found", 0), 0, 1000000000):
		return {}
	return {
		"items": items,
		"discovered": discovered,
		"displayed_curios": displayed_curios,
		"locked_items": locked_items,
		"unseen": unseen,
		"charms": {
			"fortune_wins": int(raw_charms.get("fortune_wins", 0)),
			"edict_wins": int(raw_charms.get("edict_wins", 0)),
			"drum_wins": int(raw_charms.get("drum_wins", 0)),
			"temper_ready": int(raw_charms.get("temper_ready", 0)),
		},
		"stats": {
			"used_total": int(raw_stats.get("used_total", 0)),
			"curios_found": int(raw_stats.get("curios_found", 0)),
		},
	}


static func _shop_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	if not _whole(source.get("day", 0), 0, 1000000000):
		return {}
	if not _whole(source.get("restock_count", 0), 0, BagShop.MAX_DAILY_RESTOCKS):
		return {}
	var raw_offers: Variant = source.get("offers", [])
	if not raw_offers is Array or (raw_offers as Array).size() > BagShop.DAILY_OFFER_COUNT:
		return {}
	var offers: Array = []
	for row in raw_offers:
		if not row is Dictionary:
			return {}
		var kind_raw: Variant = row.get("kind", "")
		var tid_raw: Variant = row.get("target_id", "")
		if not kind_raw is String or not tid_raw is String:
			return {}
		var kind := String(kind_raw)
		var tid := String(tid_raw)
		if kind == "material":
			if not BagShop.MATERIAL_SELL_BASE.has(tid):
				return {}
		elif kind == "oil":
			if ForgeWorkshop.oil_def(tid).is_empty():
				return {}
		elif kind == "item":
			if not BagShop.is_known_item(tid):
				return {}
		else:
			return {}
		if not _whole(row.get("slot", 0), 0, BagShop.DAILY_OFFER_COUNT - 1):
			return {}
		if not _whole(row.get("qty", 1), 1, 999):
			return {}
		if not _whole(row.get("base_price", 1), 1, 1000000):
			return {}
		if not _whole(row.get("discount_pct", 0), 0, 50):
			return {}
		if not _whole(row.get("stock", 1), 1, 99):
			return {}
		if not _whole(row.get("bought", 0), 0, 99):
			return {}
		offers.append({
			"slot": int(row.get("slot", 0)),
			"kind": kind,
			"target_id": tid,
			"qty": int(row.get("qty", 1)),
			"base_price": int(row.get("base_price", 1)),
			"discount_pct": int(row.get("discount_pct", 0)),
			"stock": int(row.get("stock", 1)),
			"bought": mini(int(row.get("bought", 0)), int(row.get("stock", 1))),
		})
	var raw_stats: Variant = source.get("stats", {})
	if not raw_stats is Dictionary:
		return {}
	for sk in ["bought_total", "sold_total", "gold_spent", "gold_earned"]:
		if not _whole(raw_stats.get(sk, 0), 0, 1000000000000):
			return {}
	return {
		"day": int(source.get("day", 0)),
		"restock_count": int(source.get("restock_count", 0)),
		"offers": offers,
		"stats": {
			"bought_total": int(raw_stats.get("bought_total", 0)),
			"sold_total": int(raw_stats.get("sold_total", 0)),
			"gold_spent": int(raw_stats.get("gold_spent", 0)),
			"gold_earned": int(raw_stats.get("gold_earned", 0)),
		},
	}


static func _camp_hub_block(source: Variant) -> Dictionary:
	if not source is Dictionary:
		return {}
	if not _whole(source.get("caravan_day", 0), 0, 10000000):
		return {}
	if not _whole(source.get("ritual_day", 0), 0, 10000000):
		return {}
	var bought_raw: Variant = source.get("caravan_bought", [])
	if not bought_raw is Array or (bought_raw as Array).size() > CampHub.CARAVAN_SLOTS.size():
		return {}
	var bought: Array = []
	for item in bought_raw:
		if not item is String or not CampHub.CARAVAN_SLOTS.has(String(item)) or bought.has(String(item)):
			return {}
		bought.append(String(item))
	var rid_raw: Variant = source.get("ritual_id", "")
	if not rid_raw is String:
		return {}
	var rid := String(rid_raw)
	if not rid.is_empty() and not CampHub.RITUAL_DEFS.has(rid):
		return {}
	return {
		"caravan_day": int(source.get("caravan_day", 0)),
		"caravan_bought": bought,
		"ritual_day": int(source.get("ritual_day", 0)),
		"ritual_id": rid,
	}


static func _forge_block(source: Variant, roster_ids: Array) -> Dictionary:
	if not source is Dictionary:
		return {}
	if not _whole(source.get("next_uid", 1), 1, 1000000000):
		return {}
	var next_uid := int(source.get("next_uid", 1))
	var raw_ins: Variant = source.get("inscriptions", [])
	if not raw_ins is Array or (raw_ins as Array).size() > ForgeWorkshop.MAX_INSCRIPTIONS:
		return {}
	var inscriptions: Array = []
	var seen_uids := {}
	var seen_owners := {}
	for entry in raw_ins:
		if not entry is Dictionary:
			return {}
		if not _whole(entry.get("uid", 0), 1, 1000000000):
			return {}
		var uid := int(entry.uid)
		if seen_uids.has(uid):
			return {}
		seen_uids[uid] = true
		var kind_raw: Variant = entry.get("kind", "")
		if not kind_raw is String or not ForgeWorkshop.is_known_inscription(String(kind_raw)):
			return {}
		if not _whole(entry.get("tier", 1), 1, ForgeWorkshop.MAX_INSCRIPTION_TIER):
			return {}
		var owner_raw: Variant = entry.get("owner", "")
		if not owner_raw is String:
			return {}
		var owner := String(owner_raw)
		if not owner.is_empty():
			if not roster_ids.has(owner) or seen_owners.has(owner):
				return {}
			seen_owners[owner] = true
		next_uid = maxi(next_uid, uid + 1)
		inscriptions.append({
			"uid": uid,
			"kind": String(kind_raw),
			"tier": int(entry.tier),
			"owner": owner,
		})
	var raw_doc: Variant = source.get("doctrines", {})
	if not raw_doc is Dictionary:
		return {}
	var doctrines := {}
	for key in (raw_doc as Dictionary):
		if not key is String or not ForgeWorkshop.is_known_doctrine(String(key)):
			return {}
	for def in ForgeWorkshop.DOCTRINES:
		var did := String(def.id)
		if not _whole((raw_doc as Dictionary).get(did, 0), 0, ForgeWorkshop.MAX_DOCTRINE_LEVEL):
			return {}
		doctrines[did] = int((raw_doc as Dictionary).get(did, 0))
	var raw_oils: Variant = source.get("oils", {})
	if not raw_oils is Dictionary:
		return {}
	var oils := {}
	for key in (raw_oils as Dictionary):
		if not key is String or not ForgeWorkshop.is_known_oil(String(key)):
			return {}
	for def in ForgeWorkshop.OILS:
		var oid := String(def.id)
		if not _whole((raw_oils as Dictionary).get(oid, 0), 0, ForgeWorkshop.OIL_STOCK_CAP):
			return {}
		oils[oid] = int((raw_oils as Dictionary).get(oid, 0))
	var raw_toils: Variant = source.get("team_oils", [])
	if not raw_toils is Array or (raw_toils as Array).size() > Data.EXPEDITION_TEAMS:
		return {}
	var team_oils: Array = []
	for i in Data.EXPEDITION_TEAMS:
		if i >= (raw_toils as Array).size():
			team_oils.append({"id": "", "charges": 0})
			continue
		var tentry: Variant = (raw_toils as Array)[i]
		if not tentry is Dictionary:
			return {}
		var tid_raw: Variant = tentry.get("id", "")
		if not tid_raw is String:
			return {}
		var tid := String(tid_raw)
		if not tid.is_empty() and not ForgeWorkshop.is_known_oil(tid):
			return {}
		if not _whole(tentry.get("charges", 0), 0, ForgeWorkshop.MAX_TEAM_OIL_CHARGES):
			return {}
		var charges := int(tentry.get("charges", 0))
		if tid.is_empty() or charges <= 0:
			team_oils.append({"id": "", "charges": 0})
		else:
			team_oils.append({"id": tid, "charges": charges})
	var raw_stats: Variant = source.get("stats", {})
	if not raw_stats is Dictionary:
		return {}
	var stats := {}
	for sk in ["smelts", "inscriptions_forged", "oils_brewed", "oil_wins"]:
		if not _whole((raw_stats as Dictionary).get(sk, 0), 0, 1000000000):
			return {}
		stats[sk] = int((raw_stats as Dictionary).get(sk, 0))
	return {
		"next_uid": next_uid,
		"inscriptions": inscriptions,
		"doctrines": doctrines,
		"oils": oils,
		"team_oils": team_oils,
		"stats": stats,
	}


## 战前阵型白名单校验：合法返回清洗后的 Dictionary，形状不合法返回 null 触发损坏保护。
static func _formations_block(source: Variant) -> Variant:
	if not source is Dictionary:
		return null
	var raw: Dictionary = source
	if raw.size() > Data.MAX_FORMATIONS:
		return null
	var cleaned := {}
	for map_key in raw:
		if not map_key is String or String(map_key).strip_edges().is_empty():
			return null
		var entry: Variant = raw[map_key]
		if not entry is Dictionary or (entry as Dictionary).size() > Data.ROSTER_LIMIT:
			return null
		var cells := {}
		for hero_key in entry:
			if not hero_key is String or not Data.SLOTS.has(String(hero_key)):
				return null
			var pair: Variant = entry[hero_key]
			if not pair is Array or (pair as Array).size() != 2:
				return null
			if not _whole(pair[0], 0, 31) or not _whole(pair[1], 0, 31):
				return null
			cells[String(hero_key)] = [int(pair[0]), int(pair[1])]
		if not cells.is_empty():
			cleaned[String(map_key)] = cells
	return cleaned


static func _npc_bonds_block(source: Variant, camp_lvl := 1) -> Dictionary:
	if not source is Dictionary:
		return {}
	var entries_raw: Variant = source.get("entries", {})
	if not entries_raw is Dictionary or (entries_raw as Dictionary).size() > 64:
		return {}
	if not _whole(source.get("daily_tokens_day", 1), 1, 10000000):
		return {}
	if not _whole(source.get("daily_tokens_used", 0), 0, 100):
		return {}
	if not _whole(source.get("tea_spirit_day", 1), 1, 10000000):
		return {}
	if not _whole(source.get("tea_spirit_used", 0), 0, 100):
		return {}
	if not _whole(source.get("rumor_day", 1), 1, 10000000):
		return {}
	if not _whole(source.get("rumor_used", 0), 0, 100):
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
		if not _whole(row.get("greet_day", 0), 0, 10000000) or not _whole(row.get("gift_day", 0), 0, 10000000) or not _whole(row.get("moment_day", 0), 0, 10000000):
			return {}
		if not _whole(row.get("play_day", 0), 0, 10000000) or not _whole(row.get("favor_day", 0), 0, 10000000):
			return {}
		if not _whole(row.get("venue_day", 0), 0, 10000000) or not _whole(row.get("wake_day", 0), 0, 10000000):
			return {}
		if not _whole(row.get("toast_day", 0), 0, 10000000) or not _whole(row.get("lesson_day", 0), 0, 10000000) or not _whole(row.get("rumor_day", 0), 0, 10000000):
			return {}
		var mtag: Variant = row.get("moment_tag", "")
		if not mtag is String or String(mtag).length() > 32:
			return {}
		var vlast: Variant = row.get("venue_last", "")
		if not vlast is String or String(vlast).length() > 24:
			return {}
		var bond := int(row.get("bond", 0))
		entries[String(key)] = {
			"met": bool(row.get("met", false)) or bond > 0,
			"bond": bond,
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
			"greet_day": int(row.get("greet_day", 0)),
			"gift_day": int(row.get("gift_day", 0)),
			"moment_day": int(row.get("moment_day", 0)),
			"moment_tag": String(mtag),
			"play_day": int(row.get("play_day", 0)),
			"favor_day": int(row.get("favor_day", 0)),
			"venue_day": int(row.get("venue_day", 0)),
			"venue_last": String(vlast),
			"wake_day": int(row.get("wake_day", 0)),
			"toast_day": int(row.get("toast_day", 0)),
			"lesson_day": int(row.get("lesson_day", 0)),
			"rumor_day": int(row.get("rumor_day", 0)),
		}
	if not _whole(source.get("tea_party_day", 0), 0, 10000000) or not _whole(source.get("tea_parties", 0), 0, 1000000) or not _whole(source.get("favors_done", 0), 0, 1000000) or not _whole(source.get("venue_visits", 0), 0, 1000000):
		return {}
	if not _whole(source.get("dilemma_day", 1), 1, 10000000) or not _whole(source.get("charm_day", 0), 0, 10000000):
		return {}
	var charm_npc_raw: Variant = source.get("charm_npc_id", "")
	if not charm_npc_raw is String:
		return {}
	var charm_npc := String(charm_npc_raw)
	if not charm_npc.is_empty() and not CampNpcs.is_known(charm_npc):
		return {}
	var dd_clean: Array = []
	var dd_raw: Variant = source.get("dilemmas_done", [])
	if not dd_raw is Array or (dd_raw as Array).size() > 16:
		return {}
	for pid in dd_raw:
		if not pid is String or not CampNpcs.is_known_pair(String(pid)):
			return {}
		if not dd_clean.has(String(pid)):
			dd_clean.append(String(pid))
	var sp_clean: Array = []
	var sp_raw: Variant = source.get("seen_pairs", [])
	if not sp_raw is Array or (sp_raw as Array).size() > 32:
		return {}
	for pid in sp_raw:
		if not pid is String or not CampNpcs.is_known_pair(String(pid)):
			return {}
		if not sp_clean.has(String(pid)):
			sp_clean.append(String(pid))
	var wt_clean: Array = []
	if source.has("welcomed_tiers"):
		var wt_raw: Variant = source.get("welcomed_tiers", [1])
		if not wt_raw is Array or (wt_raw as Array).size() > 8:
			return {}
		for tv in wt_raw:
			if not _whole(tv, 1, 100) or not (int(tv) in CampNpcs.UNLOCK_TIERS):
				return {}
			if not wt_clean.has(int(tv)):
				wt_clean.append(int(tv))
	else:
		for tv in CampNpcs.UNLOCK_TIERS:
			if int(tv) <= camp_lvl:
				wt_clean.append(int(tv))
	if not wt_clean.has(1):
		wt_clean.append(1)
	var ks_clean: Array = []
	var ks_raw: Variant = source.get("keepsakes", [])
	if not ks_raw is Array or (ks_raw as Array).size() > 64:
		return {}
	for kid in ks_raw:
		if not kid is String or not CampNpcs.Keepsakes.is_known(String(kid)):
			return {}
		if not ks_clean.has(String(kid)):
			ks_clean.append(String(kid))
	var eq_clean: Array = []
	var eq_raw: Variant = source.get("equipped_keepsakes", [])
	if not eq_raw is Array or (eq_raw as Array).size() > CampNpcs.Keepsakes.MAX_EQUIPPED:
		return {}
	for kid in eq_raw:
		if not kid is String or not ks_clean.has(String(kid)):
			return {}
		if not eq_clean.has(String(kid)):
			eq_clean.append(String(kid))
	if not _whole(source.get("news_day", 0), 0, 10000000):
		return {}
	var news_raw: Variant = source.get("news_kind", "")
	if not news_raw is String or (not String(news_raw).is_empty() and not CampNpcs.Lines.is_valid_news(String(news_raw))):
		return {}
	return {
		"entries": entries,
		"daily_tokens_day": int(source.get("daily_tokens_day", 1)),
		"daily_tokens_used": int(source.get("daily_tokens_used", 0)),
		"tea_spirit_day": int(source.get("tea_spirit_day", 1)),
		"tea_spirit_used": int(source.get("tea_spirit_used", 0)),
		"rumor_day": int(source.get("rumor_day", 1)),
		"rumor_used": int(source.get("rumor_used", 0)),
		"dilemma_day": int(source.get("dilemma_day", 1)),
		"dilemmas_done": dd_clean,
		"seen_pairs": sp_clean,
		"charm_day": int(source.get("charm_day", 0)),
		"charm_npc_id": charm_npc,
		"tea_party_day": int(source.get("tea_party_day", 0)),
		"tea_parties": int(source.get("tea_parties", 0)),
		"favors_done": int(source.get("favors_done", 0)),
		"venue_visits": int(source.get("venue_visits", 0)),
		"welcomed_tiers": wt_clean,
		"keepsakes": ks_clean,
		"equipped_keepsakes": eq_clean,
		"news_day": int(source.get("news_day", 0)),
		"news_kind": String(news_raw),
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
