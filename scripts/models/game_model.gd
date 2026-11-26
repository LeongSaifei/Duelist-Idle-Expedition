extends "res://scripts/contracts/gameplay_module.gd"
## Deterministic simulation with no scene-tree or rendering dependencies.
const Data = preload("res://scripts/models/game_data.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
signal hit(side: String, index: int, amount: int, skill: bool)

var state: Dictionary = Data.starting_state()
var _expedition_party_locks: Dictionary = {}
var allies: Array = []
var enemies: Array = []
var running := false
var battle_started := false
var speed := 1
var rest := 0.0
var camp_clock := 0.0
## 专属料的周期余数（单位：营地周期）。材料比金币/木材慢，余数留下来避免取整丢产量。
var material_carry := 0
var combat_clock := 0.0
## 纯正向「时令天时」实时加成（默认空字典 = 1.0x，保证所有隔离单元测试零扰动）。
var climate_blessing := {}
var _blessing_gold_carry := 0.0
var _blessing_wood_carry := 0.0
var _blessing_mat_carry := 0.0
var status := "等待远征准备"
var recent_loot := "整装出发，旅途总有新的发现。"
## ── 经济测试（测试阶段专用）───────────────────────────────────────────────
## 打开后做两件事：
## 1) 资源一次性补满，让"想验一条消费线"不用先挂机两小时；
## 2) 把**每一笔收入和支出**写进 `user://economy_test_<时间戳>.csv`。
##
## 记账是为了回答"钱从哪来、花到哪去"：营地挂机 / 关卡掉落 / 升级 / 强化 /
## 招募 / 营火这六条线的真实比例，光读代码是估不准的（还有首通、重复刷折扣、离线补发）。
## 账本本身**不进存档**：它是一场测试的记录，换一局就该归零。
const TEST_STOCK := 999999999
const TEST_MATERIAL_STOCK := 9999
const ECONOMY_LOG_CAP := 4000
## 渠道的显示名。收入和支出共用一张表：`camp` 两条线都有（挂机产出 / 营火扩建）。
const ECONOMY_CHANNELS := {
	"camp": "营地", "stage": "关卡", "expedition": "远征", "offline": "离线",
	"achievement": "成就", "codex": "图鉴", "level": "等级", "forge": "强化", "recruit": "招募",
}
## 「营地挂机」那一行必须单独列出来的渠道：它是唯一一条"不看支出也成立"的收入线。
const ECONOMY_CAMP := "camp"
var test_mode := false
var economy: Dictionary = {"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0,
	"entries": 0, "log_path": "", "started_at": "", "channels": {}}
var _economy_log: Array = []
## 开启经济测试前的**资产快照**（金币 / 木材 / 秘银 / 材料）。
## 测试是旁路，关掉就必须把钱还回去 ——
## 以前只清账面不清资源，关掉之后金币还是 999,999,999。
## 只备份资产是刻意的：测试期间的购买与升级应当保留（见 set_test_mode）。
var _test_backup: Dictionary = {}

## 判断"这个存档是不是被经济测试刷脏了"的阈值。
##
## 测试补给是 9.99 亿金币 / 木材、每种材料 9999；正常玩法够不着：
## 营火 Lv.1 每小时 120 金币，攒到 100 万要 8300 小时。所以 100 万是很宽的安全线 ——
## 真玩家永远到不了，而任何一次测试补给都必然越过它。
## 六种材料里有四种顶到 9999 也只可能是补给（材料只靠挂机产，不吃不花）。
const POLLUTION_GOLD := 1000000
const POLLUTION_MATERIAL := 9999
const POLLUTION_MATERIAL_KINDS := 4
## 营历一日 = 现实 20 分钟（与 CampCalendar.CYCLE 保持一致），用于按营历日记录每日产出。
const CAMP_DAY_SECONDS := 1200
const MAX_DAILY_LOGS := 365
const DAILY_LOG_FIELDS := ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals", "offline_s", "battles"]

func _init(start_immediately := false) -> void:
	# The interface shell stays idle. Legacy simulation tests can explicitly opt in.
	if start_immediately:
		begin_battle()


## 经济测试开关。
##
## 开：先存一份**资产快照**，再补满资源、开一张新账。
## 关：只把金币 / 木材 / 材料 / 秘银放回开启前的数量。
##     测试期间的招募、升级、强化、营火、成就、关卡进度**一律保留** ——
##     那些是真做过的操作，回退等于把人和进度一起抹掉，比"钱没还回去"更糟。
##     账面也保留：那是这场测试唯一的产出，界面上还要看。
## 中途关掉进程也没关系：开关不进存档，资源在测试期间也不写盘（见 game_controller.save）。
func set_test_mode(enabled: bool) -> void:
	if test_mode == enabled:
		return
	test_mode = enabled
	if enabled:
		# 只备份"钱"，不备份整份 state：关闭时要还原的只有资产这一层。
		_test_backup = _asset_snapshot()
		economy = {"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0,
			"entries": 0, "log_path": "user://%s" % _economy_file_name(),
			"started_at": Time.get_datetime_string_from_system(), "channels": {}}
		_economy_log.clear()
		_write_log_header()
		_grant_test_stock()
		# 开局补满**不计入账面**：那不是玩法收入，算进去会让"赚了多少"失真。
		_ledger("in", "test", TEST_STOCK, TEST_STOCK, "经济测试开启：资源补满（不计入账面）", false)
		message.emit("经济测试已开启：资源补满，收支写入 %s" % economy.log_path)
	else:
		var tapped := int(economy.in_gold)
		var spent := int(economy.out_gold)
		_restore_assets(_test_backup)
		# Test income is rolled back too, so its rewards must be collectible again.
		state.pending_achievement_rewards.append_array(_test_backup.get("reward_claims", []))
		var codex_state := Codex.ensure_state(state)
		for milestone_id in _test_backup.get("codex_claims", []):
			codex_state.claimed_milestones.erase(milestone_id)
		_test_backup = {}
		# 资产变回原样之后补算一次：测试里靠补满的钱达到的成就留在列表里（不回退），
		# 这里只是保证"关闭后立刻该有的"不需要再等下一次操作。
		_check_achievements()
		message.emit("经济测试已关闭：资源已恢复到开启前（购买与升级保留）。本轮账单：赚 %d 金币 / 花 %d 金币。" % [
			tapped, spent])
	changed.emit()


## 补满一次。留着给"花到见底再点一次开"的场景，比每次消费都偷偷塞钱可读。
func _grant_test_stock() -> void:
	state.gold = TEST_STOCK
	state.wood = TEST_STOCK
	state.metals = mini(int(Data.METAL_CAP), TEST_MATERIAL_STOCK)
	var materials: Dictionary = state.get("materials", {})
	for entry in Data.MATERIALS:
		materials[String(entry.id)] = TEST_MATERIAL_STOCK
	state["materials"] = materials


## 经济测试只覆盖**资产**这一层，所以快照也只取这四个字段。
## 不取整份 state 是刻意的：等级 / 装备 / 营火 / 成员 / 成就 / 关卡进度
## 都该在测试结束后留在原地 —— 关测试不该把玩家的操作一起撤销。
func _asset_snapshot() -> Dictionary:
	return {"gold": int(state.get("gold", 0)), "wood": int(state.get("wood", 0)),
		"metals": int(state.get("metals", 0)),
		"materials": (state.get("materials", {}) as Dictionary).duplicate(true)}


## 把资产放回快照那一刻。空快照什么都不做（比如开关状态被外部弄乱时）。
func _restore_assets(snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	state.gold = int(snapshot.get("gold", 0))
	state.wood = int(snapshot.get("wood", 0))
	state.metals = int(snapshot.get("metals", 0))
	state["materials"] = (snapshot.get("materials", {}) as Dictionary).duplicate(true)


## 唯一记账口。direction 只认 "in" / "out"；channel 是六条线之一。
## 没开测试模式时它什么都不做——正常游玩不应该有额外 IO。
## `count` 为 false 时只写文件、不计入账面：用来记"开局补满"这种**不是玩法收入**的行。
func _ledger(direction: String, channel: String, gold: int, wood: int, note := "", count := true) -> void:
	if not test_mode:
		return
	# 分渠道累计。**总账几乎永远为负**（测试模式花的是补满的资源），
	# 只看得懂"营地赚了多少"必须靠这一层分列，见 economy_summary()。
	var slot: Dictionary = economy.channels.get(channel,
		{"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0, "count": 0})
	if count:
		if direction == "in":
			economy.in_gold = int(economy.in_gold) + gold
			economy.in_wood = int(economy.in_wood) + wood
			slot.in_gold = int(slot.in_gold) + gold
			slot.in_wood = int(slot.in_wood) + wood
		else:
			economy.out_gold = int(economy.out_gold) + gold
			economy.out_wood = int(economy.out_wood) + wood
			slot.out_gold = int(slot.out_gold) + gold
			slot.out_wood = int(slot.out_wood) + wood
	slot.count = int(slot.count) + 1
	economy.channels[channel] = slot
	economy.entries = int(economy.entries) + 1
	var row := {"at": Time.get_datetime_string_from_system(), "direction": direction,
		"channel": channel, "gold": gold, "wood": wood, "note": note}
	if _economy_log.size() < ECONOMY_LOG_CAP:
		_economy_log.append(row)
	_append_log_line(row)


## 测试期间某一渠道的明细（不存在时给一份零值，调用方不用判空）。
func economy_channel(channel: String) -> Dictionary:
	return economy.channels.get(channel,
		{"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0, "count": 0})


## 营地按当前等级每小时能产多少。这是"实际生产"的口径 ——
## 跳数与小时换算只写在 Data.CAMP_PERIOD 一处，这里不另存一份。
func camp_hourly() -> Dictionary:
	var ticks := 3600.0 / Data.CAMP_PERIOD
	return {"gold": float(Data.camp_gold(int(state.camp))) * ticks,
		"wood": float(Data.camp_wood(int(state.camp))) * ticks}


func economy_summary() -> String:
	if String(economy.log_path).is_empty():
		return "经济测试未开启。"
	var camp := economy_channel(ECONOMY_CAMP)
	var hourly := camp_hourly()
	var other_gold := int(economy.in_gold) - int(camp.in_gold)
	var other_wood := int(economy.in_wood) - int(camp.in_wood)
	var spent_gold := int(economy.out_gold)
	var spent_wood := int(economy.out_wood)
	var lines: Array[String] = [
		"营地挂机  +%d 金 / +%d 木（每 %d 秒 %d 金 + %d 木 ≈ %.0f 金/时 · %.0f 木/时）" % [
			int(camp.in_gold), int(camp.in_wood), int(Data.CAMP_PERIOD),
			Data.camp_gold(int(state.camp)), Data.camp_wood(int(state.camp)),
			hourly.gold, hourly.wood],
		"其它收入  +%d 金 / +%d 木（关卡 %d · 远征 %d · 离线 %d · 成就 %d）" % [
			other_gold, other_wood,
			int(economy_channel("stage").in_gold), int(economy_channel("expedition").in_gold),
			int(economy_channel("offline").in_gold), int(economy_channel("achievement").in_gold)],
		"总支出    −%d 金 / −%d 木（营火 %d/%d · 等级 %d · 强化 %d/%d · 招募 %d）" % [
			spent_gold, spent_wood,
			int(economy_channel("camp").out_gold), int(economy_channel("camp").out_wood),
			int(economy_channel("level").out_gold),
			int(economy_channel("forge").out_gold), int(economy_channel("forge").out_wood),
			int(economy_channel("recruit").out_gold)],
		"净额      %+d 金 / %+d 木 · 共 %d 笔" % [
			int(economy.in_gold) - spent_gold, int(economy.in_wood) - spent_wood,
			int(economy.entries)],
	]
	lines.append(_camp_upgrade_note())
	return "\n".join(lines)


## 营火"下一级值不值"的一句话结论。
## 营火的产出是按 `ceil(等级 × 系数)` 走的台阶，Lv.1~6 都是 1 金/跳 ——
## 那几级买的是**容量**（可派几人 / 招募上限 / 等级上限），不是产量。
## 不把这句话写出来，玩家看到"升级了但每小时产出没变、净额还是负的"只会以为坏了。
func _camp_upgrade_note() -> String:
	var level := int(state.camp)
	if camp_at_maximum():
		return "营火 Lv.%d 已完成当前全部扩建，继续提供营地产出。" % level
	if camp_at_cap():
		return "营火 Lv.%d 已到「%s」的扩建上限，通关该区域决斗后继续。" % [level, camp_frontier().name]
	var gold_cost := Data.camp_upgrade_gold(level)
	var wood_cost := Data.camp_upgrade_wood(level)
	var hourly := camp_hourly()
	var grows := Data.camp_gold(level + 1) > Data.camp_gold(level) \
		or Data.camp_wood(level + 1) > Data.camp_wood(level)
	if grows:
		var payback := float(gold_cost) / maxf(1.0, hourly.gold)
		return "营火 Lv.%d → Lv.%d：%d 金 / %d 木，产出会涨；按当前速率约 %.1f 小时回本（金币线）。" % [
			level, level + 1, gold_cost, wood_cost, payback]
	return "营火 Lv.%d → Lv.%d：%d 金 / %d 木，产出不变（这级买的是容量：可派几人、招募上限、等级上限）。" % [
		level, level + 1, gold_cost, wood_cost]


func economy_log_path() -> String:
	return String(economy.log_path)


func _economy_file_name() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	return "economy_test_%s.csv" % stamp


func _write_log_header() -> void:
	var file := FileAccess.open(String(economy.log_path), FileAccess.WRITE)
	if file == null:
		return
	file.store_line("时间,方向,渠道,金币,木材,备注")
	file.close()


func _append_log_line(row: Dictionary) -> void:
	var path := String(economy.log_path)
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return
		file.store_line("时间,方向,渠道,金币,木材,备注")
	file.seek_end()
	file.store_line("%s,%s,%s,%d,%d,%s" % [row.at, row.direction, row.channel,
		int(row.gold), int(row.wood), String(row.note).replace(",", "，")])
	file.close()


func stop_battle() -> void:
	running = false
	battle_started = false
	allies.clear()
	enemies.clear()
	rest = 0.0
	combat_clock = 0.0
	status = "等待远征准备"
	changed.emit()

func member_by_id(id: String) -> Dictionary:
	for member in state.roster:
		if member.id == id:
			return member
	return {}


## 槽位 →「这局这个人是谁」。职业、数值、立绘都从这里取；
## 直接写 hero_of(slot_id) 会拿到"同名职业模板"，随机化之后就是错的。
func hero_of(id: String) -> Dictionary:
	return Data.slot_hero(state.get("slots", {}), id)


## 槽位 → 这局的职业 id。所有按职业查表的地方（解锁规则、专精、战斗职业）都用它。
func archetype_of(id: String) -> String:
	return Data.archetype_of_slot(state.get("slots", {}), id)


## 大厅里还没入队的人（界面用来列"这批新人"）。
func lobby() -> Array:
	var rows: Array = []
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		if not member_by_id(id).is_empty():
			continue
		var hero := hero_of(id)
		var talent := talent_of(id)
		rows.append({"id": id, "hero": hero, "archetype": String(hero.get("archetype", id)),
			"talent": {"hp": float(talent.get("hp", 1.0)), "atk": float(talent.get("atk", 1.0)),
				"spd": float(talent.get("spd", 1.0))},
			"talent_tiers": _talent_tiers_of(talent),
			"talent_attempt": int(talent.get("attempt", 0)),
			"cost": Data.recruit_cost(state.roster.size()),
			"unlocked": bool(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).ok),
			"unlock_text": String(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).text)})
	return rows


func _talent_tiers_of(talent: Dictionary) -> Dictionary:
	var tiers := {}
	for key in Data.TALENT_KEYS:
		tiers[key] = Data.talent_tier(float(talent.get(key, 1.0)))
	return tiers


## 材料：木材存在 state.wood（v1 起就有这个字段，不动它），
## 其余五种放在 state.materials 里，旧存档缺这个字段时按 0 处理。
func material_amount(mat_id: String) -> int:
	if mat_id == "wood":
		return int(state.wood)
	return int(state.get("materials", {}).get(mat_id, 0))


func _add_material(mat_id: String, amount: int) -> void:
	if amount <= 0:
		return
	if mat_id == "wood":
		state.wood = int(state.wood) + amount
		return
	if not state.has("materials"):
		state["materials"] = {}
	state.materials[mat_id] = material_amount(mat_id) + amount


func _spend_material(mat_id: String, amount: int) -> bool:
	if material_amount(mat_id) < amount:
		return false
	if mat_id == "wood":
		state.wood = int(state.wood) - amount
	else:
		state.materials[mat_id] = material_amount(mat_id) - amount
	return true


## 职业锁：条件是单调量，所以这里是纯派生查询，不写存档。
func hero_unlocked(id: String) -> bool:
	return bool(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).ok)


## 三种容量都是营火的派生量，不写存档：营火涨了容量自动涨，营火不会降所以也不会缩。
func party_cap() -> int:
	return Data.party_cap(int(state.camp))


## ── 队伍（0 = 一队，1 = 二队）───────────────────────────────────────────────
## 两队只是两组成员 id：一队存 `state.party`（沿用旧字段），二队存 `state.party_b`。
## **同一个成员不能同时在两队**，执法点在 can_join() 与 save_store 的校验里各有一道。
func party_key(team := 0) -> String:
	return String(Data.PARTY_KEYS[clampi(team, 0, Data.EXPEDITION_TEAMS - 1)])


func party_of(team := 0) -> Array:
	var ids: Array = state.get(party_key(team), [])
	return ids


## 从 `角色@槽位@队伍` 这类载荷里读队伍下标。越界或不是数字一律当一队，
## 这样旧调用点（没有第三段）不需要改，也不会因为拼错一个字符串就全军覆没。
func _team_from_parts(parts: PackedStringArray, index: int) -> int:
	if parts.size() <= index:
		return 0
	var raw := String(parts[index])
	if not raw.is_valid_int():
		return 0
	return clampi(int(raw), 0, Data.EXPEDITION_TEAMS - 1)


## 这一队能用的人：旅团里除"已被另一队带走"之外的所有成员。
func available_members(team := 0) -> Array:
	var other := party_of(1 - team) if Data.EXPEDITION_TEAMS > 1 else []
	var rows: Array = []
	for member in state.roster:
		if other.has(String(member.get("id", ""))):
			continue
		rows.append(String(member.get("id", "")))
	return rows


## 能不能把这个人放进来。返回 {ok, reason}，界面直接读 reason，不再自己拼条件。
func expedition_party_locked(team: int) -> bool:
	return _expedition_party_locks.has(team)


func set_expedition_party_locked(team: int, locked: bool) -> void:
	if locked == expedition_party_locked(team):
		return
	if locked:
		_expedition_party_locks[team] = true
	else:
		_expedition_party_locks.erase(team)
	changed.emit()


func _expedition_party_lock_reason(team: int) -> String:
	return "%s正在远征，结束或撤退后可调整编队" % _team_label(team)


func can_join(team: int, id: String, slot := -1) -> Dictionary:
	if expedition_party_locked(team):
		return {"ok": false, "reason": _expedition_party_lock_reason(team)}
	if member_by_id(id).is_empty():
		return {"ok": false, "reason": "请先招募这位成员"}
	var key := party_key(team)
	var mine: Array = state.get(key, [])
	if mine.has(id):
		return {"ok": true, "reason": ""}
	# 另一队的人不许直接过来：先把他从那一队移出去，再放这一队。
	for other in Data.EXPEDITION_TEAMS:
		if other == team:
			continue
		if party_of(other).has(id):
			return {"ok": false, "reason": "该成员已在%s" % _team_label(other)}
	var replacing := slot >= 0 and slot < mine.size()
	if not replacing and mine.size() >= party_cap():
		return {"ok": false, "reason": "%s已满 %d 人" % [_team_label(team), party_cap()]}
	var cost := party_cost_of(team) + party_cost_delta(team, id)
	if replacing:
		cost -= Data.member_cost(member_by_id(String(mine[slot])))
	if cost > party_budget():
		return {"ok": false, "reason": "队伍费用 %d 超过上限 %d" % [cost, party_budget()]}
	return {"ok": true, "reason": ""}


func _team_label(team: int) -> String:
	return "一队" if team == 0 else "二队"


## 把 id 加进这一队的费用增量（已经在队里就是 0）。
func party_cost_delta(team: int, id: String) -> int:
	if party_of(team).has(id):
		return 0
	var member := member_by_id(id)
	return 0 if member.is_empty() else Data.member_cost(member)


func party_cost_of(team := 0) -> int:
	return _ids_cost(party_of(team))


## 两队一行一支：标签行、底部选队、浮窗都读这一份，免得三处各算一遍。
func teams_snapshot() -> Array:
	var rows: Array = []
	for team in Data.EXPEDITION_TEAMS:
		rows.append({"team": team, "label": _team_label(team), "ids": party_of(team),
			"count": party_of(team).size(), "cap": party_cap(), "locked": expedition_party_locked(team),
			"cost": party_cost_of(team), "budget": party_budget()})
	return rows


func _ids_cost(ids: Array) -> int:
	var total := 0
	for id in ids:
		var member := member_by_id(String(id))
		if not member.is_empty():
			total += Data.member_cost(member)
	return total


func roster_cap() -> int:
	return Data.roster_cap(int(state.camp))


func job_cap() -> int:
	return Data.job_cap(int(state.camp))


## 队伍费用：只卡人数的话最优解永远固定，加上费用才有取舍。
func party_cost(extra := "") -> int:
	var total := party_cost_of(0)
	if not extra.is_empty() and not party_of(0).has(extra):
		var candidate := member_by_id(extra)
		if not candidate.is_empty():
			total += Data.member_cost(candidate)
	return total


func party_budget() -> int:
	return Data.party_budget(int(state.camp))


## 营火天花板：由"已通关区域数"决定（state.unlocked 就是通关区域数）。
func camp_cap() -> int:
	return Data.camp_cap(int(state.unlocked))


func camp_at_cap() -> bool:
	return int(state.camp) >= camp_cap()


## The last authored region has no subsequent duel that can raise this ceiling.
func camp_at_maximum() -> bool:
	return camp_at_cap() and int(state.unlocked) >= Data.REGIONS.size() - 1


## Camp construction follows the furthest unlocked region, including during replays.
func camp_frontier() -> Dictionary:
	var index := clampi(int(state.unlocked), 0, Data.REGIONS.size() - 1)
	return {"index": index, "name": str(Data.REGIONS[index].name),
		"progress": region_progress(index), "can_raise_cap": index < Data.REGIONS.size() - 1}


## 区域进度：可刷胜场，满 PROGRESS_FULL 才解锁该区域的决斗。
func region_progress(region := -1) -> int:
	var index := int(state.region) if region < 0 else region
	return int(state.get("progress", {}).get(str(index), 0))


## 追随者 = 首次通关过的关卡数。往回刷旧关不会涨，所以"刷第一关刷出 Boss"不成立。
func followers() -> int:
	return (state.get("cleared", []) as Array).size()


func duel_ready() -> bool:
	return region_progress() >= Data.PROGRESS_FULL and followers() >= Data.DUEL_FOLLOWERS


func talent_free_ready(now := 0) -> bool:
	var stamp := now if now > 0 else int(Time.get_unix_time_from_system())
	return stamp - int(state.get("talent_free_at", 0)) >= Data.TALENT_FREE_PERIOD


func job_count(extra := "") -> int:
	## 一职业一人，所以职业数就是人数；extra 用来"假如再招一个"地试算。
	var jobs: Array[String] = []
	for member in state.roster:
		var job := String(hero_of(String(member.id)).job)
		if not jobs.has(job):
			jobs.append(job)
	if not extra.is_empty() and not jobs.has(String(hero_of(extra).job)):
		jobs.append(String(hero_of(extra).job))
	return jobs.size()


## 未拥有 + 条件没满足 = 锁定。已拥有的角色永远算解锁（防止撤下队伍后被锁回去）。
func hero_locked(id: String) -> bool:
	return member_by_id(id).is_empty() and not hero_unlocked(id)

func begin_battle() -> void:
	if not battle_started:
		running = true
	battle_started = true
	# 决斗（第 5 关）要进度满 + 追随者够；存档或外部直接改 stage 时在这里兜底。
	if int(state.stage) >= Data.DUEL_STAGE and not duel_ready():
		state.stage = Data.DUEL_STAGE - 1
	allies.clear()
	enemies.clear()
	combat_clock = 0.0
	for id in state.party:
		var member := member_by_id(id)
		var unit := Data.stats(member)
		unit.merge({"id": id, "health": unit.hp, "timer": 0.3 + allies.size() * 0.15, "turns": 0})
		allies.append(unit)
	var region: Dictionary = Data.REGIONS[int(state.region)]
	var boss: bool = int(state.stage) == 5
	var scale_factor: float = 1.0 + (int(state.stage) - 1) * 0.25
	for i in range(1 if boss else 3):
		var hp := int(float(region.hp) * scale_factor * (3.5 if boss else 1.0))
		enemies.append({"id": "boss" if boss else "slime", "hp": hp, "health": hp,
			"atk": int(float(region.atk) * scale_factor * (1.6 if boss else 1.0)),
			"def": int(state.region) * 3 + int(state.stage), "timer": 1.0 + i * 0.35,
			"interval": 1.7, "turns": 0})
	status = "首领挑战" if boss else "远征进行中"
	rest = 0.0
	changed.emit()

func set_climate_blessing(blessing: Dictionary) -> void:
	climate_blessing = blessing.duplicate() if blessing is Dictionary else {}


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	# 游戏时刻跟随真实在线时长推进（每 20 分钟为营历 1 日）。
	state["game_seconds"] = float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)) + delta
	# Camp production follows real elapsed time, not the battle speed setting.
	camp_clock += delta
	var gold_mult := maxf(1.0, float(climate_blessing.get("gold_mult", 1.0)))
	var wood_mult := maxf(1.0, float(climate_blessing.get("wood_mult", 1.0)))
	var mat_mult := maxf(1.0, float(climate_blessing.get("material_mult", 1.0)))
	var metal_mult := maxf(1.0, float(climate_blessing.get("metal_mult", 1.0)))
	if camp_clock >= Data.CAMP_PERIOD:
		var periods := int(camp_clock / Data.CAMP_PERIOD)
		camp_clock -= periods * Data.CAMP_PERIOD
		var base_gold := periods * Data.camp_gold(int(state.camp))
		var base_wood := periods * Data.camp_wood(int(state.camp))
		_blessing_gold_carry += float(base_gold) * (gold_mult - 1.0)
		_blessing_wood_carry += float(base_wood) * (wood_mult - 1.0)
		var bonus_gold := floori(_blessing_gold_carry)
		var bonus_wood := floori(_blessing_wood_carry)
		_blessing_gold_carry -= float(bonus_gold)
		_blessing_wood_carry -= float(bonus_wood)
		var tick_gold := base_gold + bonus_gold
		var tick_wood := base_wood + bonus_wood
		state.gold += tick_gold
		state.wood += tick_wood
		_ledger("in", "camp", tick_gold, tick_wood, "营地 %d 跳" % periods)
		var daily_tick := {"gold": tick_gold, "wood": tick_wood}
		# 专属料：招到谁才产谁那条线。周期比金币/木材慢（每 3 个周期结算一次），
		# 余数留在 material_carry 里，所以长时间挂机不会因为取整丢产量。
		# 木材已经在上面加过了，这里跳过。
		_blessing_mat_carry += float(periods) * mat_mult
		var eff_periods := floori(_blessing_mat_carry)
		_blessing_mat_carry -= float(eff_periods)
		material_carry += eff_periods
		var mat_steps := int(material_carry / Data.MATERIAL_EVERY_N_CAMP_TICKS)
		material_carry -= mat_steps * Data.MATERIAL_EVERY_N_CAMP_TICKS
		if mat_steps > 0:
			for mat_id in Data.material_lines(state.roster, int(state.camp)):
				if String(mat_id) == "wood":
					continue
				var mat_gain := mat_steps * int(Data.material_income(String(mat_id), int(state.camp)))
				_add_material(String(mat_id), mat_gain)
				daily_tick[String(mat_id)] = int(daily_tick.get(String(mat_id), 0)) + mat_gain
		_record_daily_gain(daily_tick)
		_check_achievements()
		changed.emit()
	_advance_metals(delta * metal_mult)
	if not running or not battle_started:
		return
	var remaining := minf(delta, 60.0) * speed
	while remaining > 0.0:
		var step := minf(remaining, 0.05)
		remaining -= step
		_step_battle(step)

func _step_battle(delta: float) -> void:
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			begin_battle()
		return
	combat_clock += delta
	for i in range(allies.size()):
		var unit: Dictionary = allies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer > 0:
			continue
		unit.timer += float(unit.interval)
		unit.turns += 1
		var target := _first_alive(enemies)
		if target < 0:
			break
		var special: bool = int(unit.turns) % (3 if unit.id in ["cleric", "mage", "warden"] else 4) == 0
		if special and unit.id == "cleric":
			var weakest := i
			for j in range(allies.size()):
				if allies[j].health > 0 and float(allies[j].health) / allies[j].hp < float(allies[weakest].health) / allies[weakest].hp:
					weakest = j
			var amount := mini(int(unit.atk) * 3, int(allies[weakest].hp - allies[weakest].health))
			allies[weakest].health += amount
			hit.emit("allies", weakest, -amount, true)
		elif special and unit.id == "mage":
			for j in range(enemies.size()):
				if enemies[j].health > 0:
					_damage(enemies, j, int(unit.atk) * 2, "enemies", true)
		else:
			var multiplier := (3 if unit.id == "rogue" else 2) if special else 1
			_damage(enemies, target, int(unit.atk) * multiplier, "enemies", special)
			if special and unit.id == "warden":
				var healing := mini(45, int(unit.hp - unit.health))
				unit.health += healing
				hit.emit("allies", i, -healing, true)
	if _first_alive(enemies) < 0:
		_win()
		return
	for i in range(enemies.size()):
		var unit: Dictionary = enemies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer <= 0:
			unit.timer += float(unit.interval)
			unit.turns += 1
			var target := _first_alive(allies)
			if target >= 0:
				_damage(allies, target, int(unit.atk), "allies", false)
	if _first_alive(allies) < 0 or combat_clock >= 120.0:
		status = "休整中 · 8 秒后再出发"
		rest = 8.0
		message.emit("小队暂时撤退，资源不会丢失。升级成员或强化装备后再试。")
		changed.emit()

func _damage(team: Array, index: int, attack: int, side: String, special: bool) -> void:
	var amount := maxi(1, attack - int(team[index].def))
	team[index].health = maxi(0, int(team[index].health) - amount)
	hit.emit(side, index, amount, special)

func _first_alive(team: Array) -> int:
	for i in range(team.size()):
		if team[i].health > 0:
			return i
	return -1

## 胜利记账：进度按胜场算（可重复刷同一关），「已通关」只在首次通关时 +1。
## 「已通关」同时就是追随者的来源，所以一笔账写两处：progress（可刷胜场）与 cleared（首通）。
func _record_clear(region: int, stage: int) -> void:
	if not state.get("progress", null) is Dictionary:
		state["progress"] = {}
	var key := str(region)
	state.progress[key] = mini(Data.PROGRESS_FULL, int(state.progress.get(key, 0)) + 1)
	if not state.get("cleared", null) is Array:
		state["cleared"] = []
	var mark := Data.stage_id(region, stage)
	if not state.cleared.has(mark):
		state.cleared.append(mark)


func _win() -> void:
	var region := int(state.region)
	var stage := int(state.stage)
	var boss: bool = stage == Data.DUEL_STAGE
	var payout: Dictionary = Data.stage_reward(region, stage)
	# 首通要在记进度之前判断：记完之后这一关就不算"新"了。
	var first: bool = not (state.get("cleared", []) as Array).has(Data.stage_id(region, stage))
	var gold := int(payout.gold)
	var wood := int(payout.wood)
	state.gold += gold
	state.wood += wood
	_ledger("in", "stage", gold, wood, "%s %d-%d%s" % [String(Data.REGIONS[region].name),
		region + 1, stage, " 首通" if first else " 重复刷"])
	# 区域决斗的首通额外给一枚秘银 —— 和远征那条线是同一个口径，不另算一份。
	var metals_before := int(state.metals)
	if int(payout.metals) > 0 and first:
		state.metals = mini(int(Data.METAL_CAP), int(state.metals) + int(payout.metals))
	var gained_metals := maxi(0, int(state.metals) - metals_before)
	_record_daily_gain({"gold": gold, "wood": wood, "metals": gained_metals, "battles": 1})
	state.wins += 1
	_record_clear(region, stage)
	recent_loot = "战斗胜利！  +%d 金币  +%d 木材" % [gold, wood]
	message.emit(recent_loot)
	status = "胜利 · 整理战利品"
	rest = 3.0
	if boss and region < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), region + 1)
	if state.auto_advance:
		if stage < Data.STAGES_PER_REGION - 1 or (stage == Data.STAGES_PER_REGION - 1 and duel_ready()):
			state.stage += 1
		elif boss and region < Data.REGIONS.size() - 1:
			state.region += 1
			state.stage = 1
	_check_achievements()
	changed.emit()

func expedition_cleared(stage_id: String) -> bool:
	## 这一关是否已经通关过（决定发首通奖励还是重复刷的小额奖励）。
	return state.get("cleared", []).has(Data.canonical_stage_id(stage_id))


## 远征结算：加资源、记进度与首通，不碰自动战斗的关卡指针。
## 关卡线（远征）与营地挂机是两条产出线，奖励结构不同：
## 营地挂机稳定全额，远征首通有大奖、重复刷打折、决斗关首通还给秘银。
##
## 返回实际入账的数量与秘银溢出量，供战报和状态提示统一使用。
##
## `mutual` = 这一关是"同归于尽"打下来的（双方全灭，但对面确实清空了）。
## 它和普通胜利同价发奖 —— 结果一样，过程更惨，没道理少给；
## 但要在存档里留一个数，否则"以同归于尽通关"这件事过后就再也读不出来了。
func grant_expedition_reward(gold: int, wood: int, metals := 0, region := 0, stage := 1,
		mutual := false) -> Dictionary:
	_record_clear(region, stage)
	# Expedition duels open the next chapter exactly as the existing _win path.
	if stage == Data.DUEL_STAGE and region < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), region + 1)
	state.gold = int(state.gold) + maxi(0, gold)
	state.wood = int(state.wood) + maxi(0, wood)
	_ledger("in", "expedition", maxi(0, gold), maxi(0, wood), "远征 %d-%d" % [region + 1, stage])
	var metals_before := int(state.metals)
	if metals > 0:
		# 秘银受星台上限约束，溢出的部分不发（和星台自然产出同一套规则）。
		state.metals = mini(int(Data.METAL_CAP), int(state.metals) + metals)
	var received_metals := maxi(0, int(state.metals) - metals_before)
	var overflow := maxi(0, metals) - received_metals
	_record_daily_gain({"gold": maxi(0, gold), "wood": maxi(0, wood), "metals": received_metals, "battles": 1})
	if mutual:
		state["mutual_wins"] = int(state.get("mutual_wins", 0)) + 1
	Codex.sync_from_progress(state, true)
	var parts: Array[String] = ["+%d 金币" % maxi(0, gold), "+%d 木材" % maxi(0, wood)]
	if received_metals > 0:
		parts.append("+%d 秘银" % received_metals)
	if overflow > 0:
		parts.append("秘银已满（%d 枚未入账）" % overflow)
	recent_loot = ("惨胜！  " if mutual else "远征胜利！  ") + "  ".join(parts)
	message.emit(recent_loot)
	_check_achievements()
	changed.emit()
	return {"gold": maxi(0, gold), "wood": maxi(0, wood), "metals": received_metals, "metals_overflow": overflow}


func upgrade(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.level) >= Data.level_cap(int(state.camp)):
		return false
	var cost := Data.level_cost(member)
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	member.level += 1
	_ledger("out", "level", cost, 0, "%s → Lv.%d" % [hero_of(id).name, member.level])
	_refresh_stats(id)
	if int(member.level) >= Data.level_cap(int(state.camp)):
		message.emit("%s 升至 Lv.%d，已到当前营火允许的上限（扩建营火可继续提升）。" % [hero_of(id).name, member.level])
	else:
		message.emit("%s 升至 Lv.%d" % [hero_of(id).name, member.level])
	changed.emit()
	return true

## 强化只吃**该角色自己的那条材料线**：守卫吃铁锭、游侠吃木材、法师吃晶尘……
## 所以"多招一个职业"不只是多一个人，还多一条产出线，强化不再全挤在木头上。
func forge(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.gear) >= Data.MAX_GEAR:
		return false
	var mat_id := Data.forge_material(member)
	var amount := Data.forge_amount(member)
	var gold_cost := Data.forge_gold_cost(member)
	# 强化是"金币 + 该成员自己的材料线"两项一起付，缺哪项都买不了。
	if int(state.gold) < gold_cost:
		return false
	if not _spend_material(mat_id, amount):
		return false
	state.gold -= gold_cost
	member.gear += 1
	# 强化付的是"金币 + 该成员自己的材料线"。材料线里只有游侠那条是木材，
	# 所以这里要跟着记木材；以前固定写 0，账本上"木材支出"就漏了游侠这一条。
	_ledger("out", "forge", gold_cost, amount if mat_id == "wood" else 0, "%s 强化 +%d（%s ×%d）" % [
		hero_of(id).name, member.gear, Data.material_name(mat_id), amount])
	_refresh_stats(id)
	message.emit("%s 的装备强化至 +%d（消耗 %d 金币 · %d %s）" % [
		hero_of(id).name, member.gear, gold_cost, amount, Data.material_name(mat_id)])
	changed.emit()
	return true

func _refresh_stats(id: String) -> void:
	for unit in allies:
		if unit.id == id:
			var updated := Data.stats(member_by_id(id))
			var alive: bool = unit.health > 0
			unit.health = mini(int(updated.hp), int(unit.health) + int(updated.hp - unit.hp)) if alive else 0
			unit.merge(updated, true)

func recruit(id: String) -> bool:
	if hero_of(id).is_empty() or not member_by_id(id).is_empty():
		return false
	if hero_locked(id):
		return false
	if state.roster.size() >= roster_cap() or job_count(id) > job_cap():
		return false
	var cost := Data.recruit_cost(state.roster.size())
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	_ledger("out", "recruit", cost, 0, "招募 %s（%s）" % [String(Data.slot_name(state.get("slots", {}), id)),
		String(hero_of(id).get("job", ""))])
	var talent := talent_of(id)
	# 天赋随人：把这张待招募表上的天赋焊进成员本身，之后不能再刷新。
	# archetype 必须跟着成员走：招募之后这个人就"定型"了，换大厅也不会变职业。
	state.roster.append({"id": id, "archetype": archetype_of(id), "level": 1, "gear": 0,
		"broken": false, "awakened": false, "spec": "",
		"talent": {"hp": float(talent.hp), "atk": float(talent.atk), "spd": float(talent.spd)}})
	var mat_id := Data.material_of(archetype_of(id))
	Codex.record_human_recruited(state, Data.visual_of(archetype_of(id)), true)
	message.emit("%s 加入旅团！营地开始产出%s，可在远征编队中安排出战。" % [hero_of(id).name, Data.material_name(mat_id)])
	changed.emit()
	return true


## ── 天赋 ──────────────────────────────────────────────────────────────────
## 天赋表 `state.talents[hero_id]` 是"这个人现在是什么天赋"的唯一真相；
## 成员身上的 `talent` 是招募那一刻的拷贝。已招募的人不能再刷新——
## 这就是"长期伴随角色"的落地方式：它只在招募前可变。
func talent_of(id: String) -> Dictionary:
	if not state.get("talents", null) is Dictionary:
		state["talents"] = {}
	if not state.talents.has(id):
		state.talents[id] = {"attempt": 0}
		state.talents[id].merge(Data.roll_talent(_talent_salt(id), 0, int(state.camp)), true)
	var entry: Dictionary = state.talents[id]
	# 旧存档迁移：老成员没有 talent 字段时，按天赋表补一份。
	var member := member_by_id(id)
	if not member.is_empty() and not member.has("talent"):
		member["talent"] = {"hp": float(entry.get("hp", 1.0)), "atk": float(entry.get("atk", 1.0)),
			"spd": float(entry.get("spd", 1.0))}
	return entry


func talent_attempt(id: String) -> int:
	return int(talent_of(id).get("attempt", 0))


func talent_locked(id: String) -> bool:
	return not member_by_id(id).is_empty()


## 刷新天赋：只对"还没招募"的人开放，10 金币一次。
## 花的是金币而不是秘银——秘银是突破/觉醒的唯一货币，不该被抽卡稀释。
func refresh_talent(id: String) -> bool:
	if hero_of(id).is_empty() or talent_locked(id):
		return false
	var now := int(Time.get_unix_time_from_system())
	var free := talent_free_ready(now)
	if not free and int(state.gold) < Data.TALENT_REFRESH_COST:
		return false
	var entry := talent_of(id)
	var attempt := int(entry.get("attempt", 0)) + 1
	if free:
		state["talent_free_at"] = now
	else:
		state.gold = int(state.gold) - Data.TALENT_REFRESH_COST
	# 抽的时候用当前营火：营火越高，候选池里才会出现更高的档位。
	var rolled := Data.roll_talent(_talent_salt(id), attempt, int(state.camp))
	rolled["attempt"] = attempt
	state.talents[id] = rolled
	message.emit("%s 的天赋重新测定（第 %d 次%s）。" % [
		hero_of(id).name, attempt, "，每日免费" if free else ""])
	changed.emit()
	return true


## 天赋种子里的本局 salt。和 Data.starting_state(seed) 用的是同一套口径，
## 所以"重置 → 新的一批人"之后，天赋一定跟上一局不一样。
func _talent_salt(id: String) -> String:
	var seed_value := int(state.get("seed", 0))
	if seed_value == 0:
		return id
	return Data.talent_salt(id, seed_value, int(state.get("lobby_rolled", 0)))


## 刷新大厅：**换一批人**。
##
## 只换还没入队的人——已经招募的人职业和天赋都定型了，否则"天赋跟随角色"
## 就变成"天赋跟随大厅"，玩家可以靠反复刷大厅把一个人洗成绝世。
## 一次刷新换整批（而不是一个个刷），所以价格按一次算，复用的是每日免费那套额度。
func refresh_lobby() -> bool:
	var now := int(Time.get_unix_time_from_system())
	var free := talent_free_ready(now)
	if not free and int(state.gold) < Data.LOBBY_REFRESH_COST:
		return false
	var slots: Dictionary = state.get("slots", {})
	# 新人不许和老队员重名：名字池 100+ 个，排除掉已入队的那几个之后
	# 掷出来的这几个才"看起来是另一批人"，而不是又来了一个莱恩。
	var taken: Array = []
	var open_slots: Array = []
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		if member_by_id(id).is_empty():
			open_slots.append(id)
		else:
			taken.append(Data.slot_name(slots, id))
	if open_slots.is_empty():
		return false
	var names := Data.roll_names(_next_lobby_seed(), open_slots.size(), taken)
	# 批次号要先推进：天赋的 salt 里掺的就是它，晚一步推就等于按旧批次掷。
	state["lobby_rolled"] = int(state.get("lobby_rolled", 0)) + 1
	var changed_any := false
	for i in open_slots.size():
		var id := String(open_slots[i])
		# **只换名字，不动职业和立绘**：职业是掷槽位时定下的（现在允许重复，
		# 但重复与否不该被"换一批"改变），立绘更是和槽位绑死的身份 ——
		# 换一批人只该换"这批人叫什么"。以前这里重掷了职业，掷出了脏档。
		var entry: Dictionary = slots.get(id, {}).duplicate(true)
		entry["archetype"] = Data.archetype_of_slot(slots, id)
		entry["visual"] = Data.visual_of_slot(slots, id)
		if i < names.size():
			entry["name"] = String(names[i])
		slots[id] = entry
		# 换人 = 天赋重来：旧人的天赋不该留给新人。次数从 0 起算。
		state.talents[id] = {"attempt": 0}
		state.talents[id].merge(Data.roll_talent(_talent_salt(id), 0, int(state.camp)), true)
		changed_any = true
	if not changed_any:
		return false
	state["slots"] = slots
	if free:
		state["talent_free_at"] = now
	else:
		state.gold = int(state.gold) - Data.LOBBY_REFRESH_COST
	message.emit("大厅换了一批新人（第 %d 批），名字与天赋一并重掷。" % (int(state["lobby_rolled"]) + 1))
	changed.emit()
	return true


## 每次刷大厅都要掷出真正不同的一批：拿时间戳 + 已刷次数当种子，
## 而不是拿固定值，否则第二次刷新跟第一次一模一样。
func _next_lobby_seed() -> int:
	var stamp := int(Time.get_unix_time_from_system())
	return absi((stamp * 2654435761 + int(state.get("lobby_rolled", 0)) * 40503) & 0x7FFFFFFF) + 1


## 秘银推进：12 小时 1 枚，存满 3 枚后停表，避免离线回来一次补发一堆。
func _advance_metals(delta: float) -> void:
	if delta <= 0.0:
		return
	if int(state.metals) >= Data.METAL_CAP:
		state.metal_clock = 0.0
		return
	state.metal_clock = float(state.metal_clock) + delta
	while float(state.metal_clock) >= float(Data.METAL_PERIOD) and int(state.metals) < Data.METAL_CAP:
		state.metal_clock = float(state.metal_clock) - float(Data.METAL_PERIOD)
		state.metals = int(state.metals) + 1
		_record_daily_gain({"metals": 1})
		message.emit("星台凝出一枚秘银（%d/%d）" % [int(state.metals), Data.METAL_CAP])
		_check_achievements()
		changed.emit()


func breakthrough(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or bool(member.get("broken", false)):
		return false
	if int(member.level) < Data.BREAK_LEVEL or int(state.metals) < Data.METAL_PER_MILESTONE:
		return false
	state.metals = int(state.metals) - Data.METAL_PER_MILESTONE
	member["broken"] = true
	message.emit("%s 完成突破，可在两条专精中择一。" % hero_of(id).name)
	_check_achievements()
	changed.emit()
	return true


func awaken(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or bool(member.get("awakened", false)) or not bool(member.get("broken", false)):
		return false
	if int(member.level) < Data.AWAKEN_LEVEL or int(state.metals) < Data.METAL_PER_MILESTONE:
		return false
	state.metals = int(state.metals) - Data.METAL_PER_MILESTONE
	member["awakened"] = true
	message.emit("%s 完成觉醒。" % hero_of(id).name)
	_check_achievements()
	changed.emit()
	return true


func specialize(id: String, spec_id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or not bool(member.get("broken", false)) or not String(member.get("spec", "")).is_empty():
		return false
	if Data.spec_of(archetype_of(id), spec_id).is_empty():
		return false
	member["spec"] = spec_id
	message.emit("%s 选择了专精：%s" % [hero_of(id).name, String(Data.spec_of(archetype_of(id), spec_id).name)])
	_check_achievements()
	changed.emit()
	return true

func toggle_party(id: String, team := 0) -> bool:
	if expedition_party_locked(team) or member_by_id(id).is_empty():
		return false
	var key := party_key(team)
	var mine: Array = state.get(key, [])
	if mine.has(id):
		# 一队必须留一个人（开局没有可出征的队伍等于把玩法锁死）；二队允许清空。
		if team == 0 and mine.size() <= 1:
			return false
		mine.erase(id)
	else:
		if not can_join(team, id).ok:
			return false
		mine.append(id)
	state[key] = mine
	_notify_party_changed(team)
	return true

func _notify_party_changed(team := 0) -> void:
	# 只影响这一队：营地那套旧战斗（uses state.party）只跟一队有关，
	# 改二队时不该把一队的战斗重开。
	if team == 0 and battle_started:
		begin_battle()
		message.emit("阵容已调整，当前战斗重新开始。出战顺序决定前后排。")
	else:
		changed.emit()
		message.emit("%s编队已更新。出征请前往远征地图。" % _team_label(team))

## The saved party is ordered and packed. Dropping beyond the last member appends.
func _party_at_slot(id: String, slot: int, team := 0) -> Array:
	var next: Array = party_of(team).duplicate()
	var origin := next.find(id)
	if slot >= next.size():
		if origin >= 0:
			next.remove_at(origin)
		next.append(id)
	elif origin >= 0:
		next[origin] = next[slot]
		next[slot] = id
	else:
		next[slot] = id
	return next

func upgrade_camp() -> bool:
	if camp_at_cap():
		return false
	var before_party := party_cap()
	var before_roster := roster_cap()
	var before_cap := Data.level_cap(int(state.camp))
	var before_gold_tick := Data.camp_gold(int(state.camp))
	var before_wood_tick := Data.camp_wood(int(state.camp))
	var gold_cost := Data.camp_upgrade_gold(int(state.camp))
	var wood_cost := Data.camp_upgrade_wood(int(state.camp))
	var iron_cost := Data.camp_upgrade_iron(int(state.camp))
	if int(state.gold) < gold_cost or int(state.wood) < wood_cost or material_amount("iron") < iron_cost:
		return false
	state.gold -= gold_cost
	state.wood -= wood_cost
	_spend_material("iron", iron_cost)
	_ledger("out", "camp", gold_cost, wood_cost, "营火 → Lv.%d" % (int(state.camp) + 1))
	state.camp += 1
	changed.emit()
	# 只报"这次真的变了"的东西，别每级都刷一遍同样的三行。
	var gains: Array[String] = []
	if Data.level_cap(int(state.camp)) > before_cap:
		gains.append("等级上限 Lv.%d" % Data.level_cap(int(state.camp)))
	if party_cap() > before_party:
		gains.append("可派 %d 人" % party_cap())
	if roster_cap() > before_roster:
		gains.append("可招募 %d 人" % roster_cap())
	var tail := ("提升：" + "、".join(gains) + "。") if not gains.is_empty() else ""
	# 产出是台阶式的（ceil 到整数）：有好几级只加容量、不加产量。
	# 那种时候必须直说"产出没变"，否则玩家会以为升级没生效 —— 经济测试里
	# "升了营火净收益还是负的"就是这么被误读成 bug 的。
	var after_gold_tick := Data.camp_gold(int(state.camp))
	var after_wood_tick := Data.camp_wood(int(state.camp))
	if after_gold_tick == before_gold_tick and after_wood_tick == before_wood_tick:
		message.emit("营地升级到 Lv.%d：产出不变（仍是每 %d 秒 %d 金币 / %d 木材），这一级加的是容量。%s" % [
			int(state.camp), int(Data.CAMP_PERIOD), after_gold_tick, after_wood_tick, tail])
	else:
		message.emit("营地升级！每 %d 秒产出 %d 金币和 %d 木材。%s" % [
			int(Data.CAMP_PERIOD), after_gold_tick, after_wood_tick, tail])
	return true

func select_region(index: int) -> bool:
	if index < 0 or index > int(state.unlocked) or index >= Data.REGIONS.size():
		return false
	state.region = index
	state.stage = 1
	if battle_started:
		begin_battle()
	else:
		changed.emit()
	return true

func apply_offline(now: int) -> Dictionary:
	var previous_seen := int(state.last_seen)
	# 挂机有收益时长上限 8 小时（28,800 秒 = 营历 24 日），游戏时刻仅随有收益时长推进。
	var seconds := clampi(now - previous_seen, 0, Data.OFFLINE_CAP_SECONDS)
	var before_game_s := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var after_game_s := before_game_s + float(seconds)
	state["game_seconds"] = after_game_s
	var periods := int(seconds / Data.CAMP_PERIOD)
	var rewards := {"seconds": seconds, "gold": periods * Data.camp_gold(int(state.camp)),
		"wood": periods * Data.camp_wood(int(state.camp))}
	state.gold += rewards.gold
	state.wood += rewards.wood
	_ledger("in", "offline", int(rewards.gold), int(rewards.wood), "离线 %d 秒补发" % seconds)
	# 离线同样要补专属料，否则"挂一夜回来只多了木材"会让人以为职业材料停产了。
	# 专属料的周期比金币/木材慢，这里按同样的整数倍结算（不足一个周期的零头不计）。
	var gained: Array[String] = []
	var offline_totals := {"gold": int(rewards.gold), "wood": int(rewards.wood)}
	var mat_steps := int(periods / Data.MATERIAL_EVERY_N_CAMP_TICKS)
	for mat_id in Data.material_lines(state.roster, int(state.camp)):
		if String(mat_id) == "wood":
			continue
		var gain := mat_steps * int(Data.material_income(String(mat_id), int(state.camp)))
		if gain <= 0:
			continue
		_add_material(String(mat_id), gain)
		offline_totals[String(mat_id)] = gain
		gained.append("%s +%d" % [Data.material_name(String(mat_id)), gain])
	rewards["materials"] = gained
	# 秘银按真实时长补，但受存量上限约束，不会一次补满。
	var metal_gain := mini(int(seconds / Data.METAL_PERIOD), Data.METAL_CAP - int(state.metals))
	metal_gain = maxi(0, metal_gain)
	state.metals = int(state.metals) + metal_gain
	rewards["metals"] = metal_gain
	if metal_gain > 0:
		offline_totals["metals"] = metal_gain
	if seconds > 0:
		_record_offline_daily_gains(before_game_s, after_game_s, offline_totals)
	state.last_seen = maxi(now, int(state.last_seen))
	_check_achievements()
	return rewards

func availability(action: String, id := "") -> Dictionary:
	# 专精需要一个附加参数，为保持 (action, id) 两参数契约，用 "knight@bulwark" 编码。
	var parts := id.split("@")
	var option := String(parts[1]) if parts.size() > 1 else ""
	id = String(parts[0])
	var member: Dictionary = member_by_id(id)
	var reason := ""
	var cost := 0
	# 强化是唯一"两种资源同时付"的动作，界面要分别显示，所以额外带一个金币成本。
	var gold_cost := 0
	# 队伍下标：`party_slot` 的载荷是 `角色@槽位@队伍`，`party` 是 `角色@队伍`，
	# 缺省一律当一队（旧调用点、旧测试不用改）。
	var team := 0
	match action:
		"claim_achievement":
			if not state.pending_achievement_rewards.has(id) or not option.is_empty():
				reason = "没有可领取的成就奖励"
			elif int(state.metals) + int(Achievements.reward_of(id).get("metals", 0)) > Data.METAL_CAP:
				reason = "秘银库存已满，腾出空间后可领取"
		"claim_codex_milestone":
			var milestone := Codex.milestone_of(id)
			var codex_state := Codex.ensure_state(state)
			if milestone.is_empty() or not option.is_empty():
				reason = "找不到这项图鉴里程碑"
			elif codex_state.claimed_milestones.has(id):
				reason = "这项图鉴赏金已经领取过了"
			else:
				var ready := false
				for row in Codex.evaluate_milestones(state):
					if String(row.id) == id and bool(row.pending):
						ready = true
						break
				if not ready:
					reason = "尚未达到该图鉴收集目标"
				elif int(state.metals) + int(milestone.reward.get("metals", 0)) > Data.METAL_CAP:
					reason = "秘银库存已满，腾出空间后可领取"
		"codex_read":
			if id.is_empty() or option.is_empty():
				reason = "缺少图鉴条目信息"
		"npc_interact":
			var verb := option if not option.is_empty() else "talk"
			var npc := CampNpcs.npc_of(id)
			if npc.is_empty():
				reason = "找不到这位营地邻里"
			elif not CampNpcs.is_unlocked(id, int(state.camp)):
				reason = "营地扩建至 Lv.%d 后结识" % int(npc.unlock_camp)
			elif verb == "story":
				var row := CampNpcs.entry_row(state, id)
				if CampNpcs.bond_level_for(int(row.get("bond", 0))) < 1:
					reason = "情谊达到 Lv.1 初识后解锁"
			elif verb == "gift":
				var gcost: Dictionary = npc.get("gift_cost", {})
				var missing: Array[String] = []
				for res_key in gcost:
					var need := int(gcost[res_key])
					if need <= 0:
						continue
					var have := int(state.gold) if res_key == "gold" else (int(state.wood) if res_key == "wood" else material_amount(String(res_key)))
					if have < need:
						var res_label := "金币" if res_key == "gold" else ("木材" if res_key == "wood" else Data.material_name(String(res_key)))
						missing.append("%s %d" % [res_label, need - have])
				if not missing.is_empty():
					reason = "还差 " + " / ".join(missing)
			elif verb != "talk":
				reason = "暂不支持此互动方式"
		"upgrade", "forge":
			if member.is_empty():
				reason = "请先招募这位成员"
			else:
				var camp_cap := Data.level_cap(int(state.camp))
				var level := int(member.level) if action == "upgrade" else int(member.gear)
				var limit := camp_cap if action == "upgrade" else Data.MAX_GEAR
				if action == "upgrade":
					cost = Data.level_cost(member)
					if level >= limit:
						# 两种墙要分开说：营火硬墙可以靠扩建解开，绝对上限解不开。
						if camp_at_maximum() and camp_cap < Data.MAX_LEVEL:
							reason = "当前营地已完成全部扩建，修习上限为 Lv.%d" % camp_cap
						elif camp_cap < Data.MAX_LEVEL:
							reason = "营火 Lv.%d 只能练到 Lv.%d，扩建营火后继续" % [int(state.camp), camp_cap]
						else:
							reason = "已达到最高等级 Lv.%d" % limit
					elif int(state.gold) < cost:
						reason = "还差 %d 金币" % (cost - int(state.gold))
				else:
					cost = Data.forge_amount(member)
					gold_cost = Data.forge_gold_cost(member)
					var mat_id := Data.forge_material(member)
					if level >= limit:
						reason = "装备已达到最高强化等级"
					else:
						var missing: Array[String] = []
						if int(state.gold) < gold_cost:
							missing.append("金币 %d" % (gold_cost - int(state.gold)))
						if material_amount(mat_id) < cost:
							missing.append("%s %d" % [Data.material_name(mat_id), cost - material_amount(mat_id)])
						if not missing.is_empty():
							reason = "还差 " + " / ".join(missing)
		"breakthrough":
			cost = Data.METAL_PER_MILESTONE
			if member.is_empty():
				reason = "请先招募这位成员"
			elif bool(member.get("broken", false)):
				reason = "已经完成突破"
			elif int(member.level) < Data.BREAK_LEVEL:
				reason = "需要 Lv.%d 才能突破" % Data.BREAK_LEVEL
			elif int(state.metals) < cost:
				reason = "还差 %d 秘银" % (cost - int(state.metals))
		"awaken":
			cost = Data.METAL_PER_MILESTONE
			if member.is_empty():
				reason = "请先招募这位成员"
			elif not bool(member.get("broken", false)):
				reason = "需要先完成突破"
			elif bool(member.get("awakened", false)):
				reason = "已经完成觉醒"
			elif int(member.level) < Data.AWAKEN_LEVEL:
				reason = "需要 Lv.%d 才能觉醒" % Data.AWAKEN_LEVEL
			elif int(state.metals) < cost:
				reason = "还差 %d 秘银" % (cost - int(state.metals))
		"spec":
			if member.is_empty():
				reason = "请先招募这位成员"
			elif not bool(member.get("broken", false)):
				reason = "需要先完成突破"
			elif not String(member.get("spec", "")).is_empty():
				reason = "已经选定专精"
			elif option.is_empty():
				reason = "请选择一条专精"
			elif Data.spec_of(archetype_of(id), option).is_empty():
				reason = "找不到这条专精"
		"lobby":
			cost = Data.LOBBY_REFRESH_COST
			if lobby().is_empty():
				reason = "大厅里已经没有待招募的人"
			elif not talent_free_ready() and int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"recruit":
			cost = Data.recruit_cost(state.roster.size())
			if hero_of(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "这位成员已经加入旅团"
			elif hero_locked(id):
				var gate: Dictionary = Data.unlock_state(archetype_of(id), state.roster, int(state.camp))
				reason = "%s（%s）" % [String(gate.text), String(gate.hint)]
			elif state.roster.size() >= roster_cap():
				var next_camp := Data.next_tier_camp(int(state.camp), roster_cap(), Data.ROSTER_LIMIT, Data.ROSTER_STEP)
				reason = "旅团已满 %d 人%s" % [roster_cap(),
					("，营火 Lv.%d 后可再招" % next_camp) if next_camp > 0 else ""]
			elif job_count(id) > job_cap():
				var next_camp := Data.next_tier_camp(int(state.camp), job_cap(), Data.JOB_LIMIT, 4)
				reason = "营火 Lv.%d 时最多只能拥有 %d 种职业%s" % [int(state.camp), job_cap(),
					("，升到 Lv.%d 后可招第 %d 种" % [next_camp, job_cap() + 1]) if next_camp > 0 else ""]
			elif int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"talent":
			# 刷新天赋只对"还没招募"的人开放：招进来之后天赋就锁在成员身上了。
			# 每天第一次免费，之后每次 20 金币。
			cost = 0 if talent_free_ready() else Data.TALENT_REFRESH_COST
			if hero_of(id).is_empty():
				reason = "找不到这位成员"
			elif not member.is_empty():
				reason = "%s 已入队，天赋从此固定" % String(hero_of(id).name)
			elif cost > 0 and int(state.gold) < cost:
				reason = "还差 %d 金币" % (cost - int(state.gold))
		"party_slot":
			team = _team_from_parts(parts, 2)
			if expedition_party_locked(team):
				reason = _expedition_party_lock_reason(team)
			elif member.is_empty():
				reason = "请先招募这位成员"
			elif not option.is_valid_int() or int(option) < 0 or int(option) >= party_cap():
				reason = "该出征位尚未开放"
			else:
				reason = String(can_join(team, id, int(option)).reason)
		"party":
			team = _team_from_parts(parts, 1)
			var mine := party_of(team)
			if expedition_party_locked(team):
				reason = _expedition_party_lock_reason(team)
			elif member.is_empty():
				reason = "请先招募这位成员"
			elif mine.has(id) and team == 0 and mine.size() == 1:
				reason = "至少保留 1 名出战成员"
			elif not mine.has(id):
				reason = String(can_join(team, id).reason)
		"camp":
			cost = Data.camp_upgrade_gold(int(state.camp))
			var need_wood := Data.camp_upgrade_wood(int(state.camp))
			var need_iron := Data.camp_upgrade_iron(int(state.camp))
			if camp_at_maximum():
				reason = "当前营地已完成全部扩建（Lv.%d）" % int(state.camp)
			elif camp_at_cap():
				reason = "营火已到「%s」的扩建上限 Lv.%d，通关该区域决斗后再扩建" % [camp_frontier().name, camp_cap()]
			elif int(state.gold) < cost or int(state.wood) < need_wood or material_amount("iron") < need_iron:
				var missing: Array[String] = []
				if int(state.gold) < cost:
					missing.append("金币 %d" % (cost - int(state.gold)))
				if int(state.wood) < need_wood:
					missing.append("木材 %d" % (need_wood - int(state.wood)))
				if material_amount("iron") < need_iron:
					missing.append("铁锭 %d" % (need_iron - material_amount("iron")))
				reason = "还差 " + " / ".join(missing)
		_:
			reason = "暂不支持此操作"
	return {"ok": reason.is_empty(), "reason": reason, "cost": cost, "gold_cost": gold_cost}

func execute(action: String, id := "") -> Dictionary:
	var parts := id.split("@")
	var option := String(parts[1]) if parts.size() > 1 else ""
	var hero_id := String(parts[0])
	var team := 0
	var result := availability(action, id)
	if not result.ok:
		return result
	match action:
		"claim_achievement": _claim_achievement(hero_id)
		"claim_codex_milestone": _claim_codex_milestone(hero_id)
		"codex_read": result.ok = mark_codex_read(hero_id, option)
		"npc_interact":
			var interact_out := _interact_npc(hero_id, option if not option.is_empty() else "talk")
			result.merge(interact_out, true)
		"upgrade": result.ok = upgrade(hero_id)
		"forge": result.ok = forge(hero_id)
		"recruit": result.ok = recruit(hero_id)
		"party_slot":
			team = _team_from_parts(parts, 2)
			var next := _party_at_slot(hero_id, int(option), team)
			var key := party_key(team)
			if next != party_of(team):
				state[key] = next
				_notify_party_changed(team)
		"party":
			team = _team_from_parts(parts, 1)
			result.ok = toggle_party(hero_id, team)
		"camp": result.ok = upgrade_camp()
		"breakthrough": result.ok = breakthrough(hero_id)
		"awaken": result.ok = awaken(hero_id)
		"talent": result.ok = refresh_talent(hero_id)
		"lobby": result.ok = refresh_lobby()
		"spec": result.ok = specialize(hero_id, option)
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		_check_achievements()
		if action in ["claim_achievement", "claim_codex_milestone"]:
			changed.emit()
	return result


func record_codex_encounter(visual_ids: Array) -> Array[String]:
	var fresh: Array[String] = []
	for visual in visual_ids:
		var id := String(visual)
		if Codex.record_monster_seen(state, id) and not fresh.has(id):
			fresh.append(id)
	if not fresh.is_empty():
		changed.emit()
	return fresh


func record_codex_defeat(visual_ids: Array) -> Array[String]:
	var fresh: Array[String] = []
	var touched := false
	for visual in visual_ids:
		var id := String(visual)
		if id.is_empty():
			continue
		touched = true
		if Codex.record_monster_defeated(state, id, 1) and not fresh.has(id):
			fresh.append(id)
	if touched:
		_check_achievements()
		changed.emit()
	return fresh


func mark_codex_read(volume: String, visual_id: String) -> bool:
	if Codex.mark_read(state, volume, visual_id):
		changed.emit()
		return true
	return false


func _interact_npc(npc_id: String, verb: String) -> Dictionary:
	var npc := CampNpcs.npc_of(npc_id)
	if npc.is_empty():
		return {"ok": false}
	var block := CampNpcs.ensure_state(state)
	var row: Dictionary = CampNpcs.entry_row(state, npc_id).duplicate(true)
	var prev_met := bool(row.get("met", false))
	var prev_bond := int(row.get("bond", 0))
	var prev_level := CampNpcs.bond_level_for(prev_bond)
	var bond_delta := 12
	var reward_parts: Array[String] = []
	var story_index := int(row.get("stories", 0))
	var cur_day := journey_day()
	if int(block.get("daily_tokens_day", 1)) != cur_day:
		block["daily_tokens_day"] = cur_day
		block["daily_tokens_used"] = 0

	if verb == "gift":
		bond_delta = 35
		var gcost: Dictionary = npc.get("gift_cost", {})
		var spent_gold := 0
		var spent_wood := 0
		for res_key in gcost:
			var need := int(gcost[res_key])
			if need <= 0:
				continue
			if res_key == "gold":
				state.gold -= need
				spent_gold += need
			elif res_key == "wood":
				state.wood -= need
				spent_wood += need
			else:
				state.materials[res_key] = maxi(0, material_amount(String(res_key)) - need)
		if spent_gold > 0 or spent_wood > 0:
			_ledger("out", "npc", spent_gold, spent_wood, "赠礼 %s" % String(npc.name))
		row["gifts"] = int(row.get("gifts", 0)) + 1
	elif verb == "story":
		bond_delta = 18
		row["stories"] = story_index + 1
		# Restrained occasional discovery gift on 1st & 3rd story per NPC (no infinite farm loop).
		if story_index in [0, 2]:
			var s_rew: Dictionary = npc.get("story_reward", {})
			var g := int(s_rew.get("gold", 0))
			var w := int(s_rew.get("wood", 0))
			if g > 0:
				state.gold += g
				reward_parts.append("金币 ×%d" % g)
			if w > 0:
				state.wood += w
				reward_parts.append("木材 ×%d" % w)
			if g > 0 or w > 0:
				_ledger("in", "npc", g, w, "邻里趣闻回礼 %s" % String(npc.name))
	else:
		bond_delta = 12
		row["talks"] = int(row.get("talks", 0)) + 1
		if int(block.get("daily_tokens_used", 0)) < CampNpcs.DAILY_TOKEN_CAP:
			block["daily_tokens_used"] = int(block.get("daily_tokens_used", 0)) + 1
			var t_rew: Dictionary = npc.get("token_reward", {})
			var g := int(t_rew.get("gold", 0))
			var w := int(t_rew.get("wood", 0))
			if g > 0:
				state.gold += g
				reward_parts.append("金币 ×%d" % g)
			if w > 0:
				state.wood += w
				reward_parts.append("木材 ×%d" % w)
			if g > 0 or w > 0:
				_ledger("in", "npc", g, w, "邻里寒暄回礼 %s" % String(npc.name))

	row["met"] = true
	row["bond"] = mini(9999, prev_bond + bond_delta)
	block.entries[npc_id] = row
	var newly_met := not prev_met
	Codex.record_neighbor_met(state, npc_id, true)
	var next_level := CampNpcs.bond_level_for(int(row.bond))
	_check_achievements()
	changed.emit()
	return {
		"ok": true,
		"npc_id": npc_id,
		"verb": verb,
		"newly_met": newly_met,
		"bond_delta": bond_delta,
		"bond": int(row.bond),
		"bond_level": next_level,
		"bond_title": CampNpcs.bond_title(next_level),
		"leveled_up": next_level > prev_level,
		"story_index": story_index,
		"reward_text": "、".join(reward_parts),
	}


func _claim_codex_milestone(id: String) -> void:
	var milestone := Codex.milestone_of(id)
	if milestone.is_empty():
		return
	var codex_state := Codex.ensure_state(state)
	if not codex_state.claimed_milestones.has(id):
		codex_state.claimed_milestones.append(id)
	var reward: Dictionary = milestone.reward
	var gold := int(reward.get("gold", 0))
	var wood := int(reward.get("wood", 0))
	if test_mode:
		_test_backup.get_or_add("codex_claims", []).append(id)
	state.gold += gold
	state.wood += wood
	state.metals += int(reward.get("metals", 0))
	_ledger("in", "codex", gold, wood, "领取图鉴赏金 %s" % String(milestone.name))


func codex_snapshot() -> Dictionary:
	var data := Codex.snapshot(state)
	for row in data.milestones:
		if bool(row.pending):
			row["claim_reason"] = availability("claim_codex_milestone", String(row.id)).reason
	return data


## Unlocks are permanent. The pending list survives until the player collects each reward.
func _check_achievements() -> void:
	var fresh := Achievements.newly_unlocked(state, state.achievements)
	state.achievements.append_array(fresh)
	state.pending_achievement_rewards.append_array(fresh)

func _claim_achievement(id: String) -> void:
	var reward := Achievements.reward_of(id)
	var gold := int(reward.get("gold", 0))
	var wood := int(reward.get("wood", 0))
	state.pending_achievement_rewards.erase(id)
	if test_mode:
		_test_backup.get_or_add("reward_claims", []).append(id)
	state.gold += gold
	state.wood += wood
	var reward_metals := int(reward.get("metals", 0))
	state.metals += reward_metals
	_ledger("in", "achievement", gold, wood, "领取成就 %s" % Achievements.name_of(id))
	_record_daily_gain({"gold": gold, "wood": wood, "metals": reward_metals})

## 成就快照。**公开成就与秘闻分开计数**：
## 顶栏和页面大标题的 "x / total" 只统计公开那 15 条 ——
## 秘闻是"额外发现的东西"，不该把一个本来能刷满的进度条永远钉在 15/23 上。
## 秘闻自己的完成度用 `secret_unlocked` / `secret_total` 单独展示。
func achievement_snapshot() -> Dictionary:
	var rows := Achievements.evaluate(state)
	var unlocked_count := 0
	var total := 0
	var secret_unlocked := 0
	var secret_total := 0
	for row in rows:
		row["pending"] = state.pending_achievement_rewards.has(row.id)
		row["claimed"] = state.achievements.has(row.id) and not row.pending
		if row.pending:
			row["claim_reason"] = availability("claim_achievement", row.id).reason
		if bool(row.hidden):
			secret_total += 1
			if bool(row.done):
				secret_unlocked += 1
			continue
		total += 1
		if bool(row.done):
			unlocked_count += 1
	return {"rows": rows, "unlocked": unlocked_count, "total": total,
		"secret_unlocked": secret_unlocked, "secret_total": secret_total,
		"pending_count": state.pending_achievement_rewards.size()}


## 存档里有没有经济测试留下的补给库存。有则返回一份描述，没有返回空字典。
##
## 这条检测存在的唯一理由是**旧版本真的把脏数据写进了盘**：
## 那几版测试期间照常 save()，于是 999,999,999 金币连同"顺手刷出来的成就"
## 一起进了 expedition_v1.json。只修"关闭时还原"对那种档没用 ——
## 关闭测试还原到的是**那份脏档本身**，玩家看到的数字纹丝不动。
## 所以读档时要能认出来并且洗回去，否则那个档永远回不到可玩状态。
func test_pollution() -> Dictionary:
	var gold := int(state.get("gold", 0))
	var wood := int(state.get("wood", 0))
	var materials: Dictionary = state.get("materials", {})
	var full := 0
	for entry in Data.MATERIALS:
		if int(materials.get(String(entry.id), 0)) >= POLLUTION_MATERIAL:
			full += 1
	var money := gold >= POLLUTION_GOLD or wood >= POLLUTION_GOLD
	var stock := full >= POLLUTION_MATERIAL_KINDS
	if not money and not stock:
		return {}
	return {"gold": gold, "wood": wood, "materials": full}


## 把被测试刷脏的存档洗回可玩状态：扣掉测试补给那份库存，再按真实数值重算成就。
##
## 为什么是"扣掉补给"而不是"回到开局值"：
## 测试期间赚的、花的也是真实发生的，扣完剩下的就是那一段的净残值；
## 直接回到开局值会把玩家自己在测试里推的那点进度也一并抹掉。
## 为什么顺带重算成就：脏档里的 gold_10000 是拿假钱包解锁的，
## 洗完只剩几十金币却还挂着"已解锁"，是又一处对不上。
func repair_test_pollution() -> Dictionary:
	var found := test_pollution()
	if found.is_empty():
		return {}
	var fixed := {"gold": 0, "wood": 0, "materials": 0}
	if int(state.get("gold", 0)) >= POLLUTION_GOLD:
		fixed.gold = int(state.gold)
		state.gold = maxi(0, int(state.gold) - TEST_STOCK)
	if int(state.get("wood", 0)) >= POLLUTION_GOLD:
		fixed.wood = int(state.wood)
		state.wood = maxi(0, int(state.wood) - TEST_STOCK)
	var materials: Dictionary = state.get("materials", {})
	for entry in Data.MATERIALS:
		var id := String(entry.id)
		if int(materials.get(id, 0)) >= POLLUTION_MATERIAL:
			fixed.materials = int(fixed.materials) + 1
			materials[id] = maxi(0, int(materials.get(id, 0)) - TEST_MATERIAL_STOCK)
	state["materials"] = materials
	fixed["dropped"] = _rebuild_achievements()
	fixed["gold_after"] = int(state.gold)
	fixed["wood_after"] = int(state.wood)
	message.emit("检测到经济测试残留的补给库存，已扣回：金币 %d · 木材 %d。" % [
		int(state.gold), int(state.wood)])
	changed.emit()
	return fixed


## 按"当前状态真实达成的"重建成就列表，返回被剔掉的条数。
## 只用于洗脏档：那时列表里的条目可能来自一个已经不存在的假钱包。
## 所有成就的判定量都存在 state 里（成员等级 / 营火 / 金币 / 通关记录），
## 所以重算不会误伤真的做过的事。
func _rebuild_achievements() -> int:
	var previous: Array = state.get("achievements", []).duplicate()
	# 清空之后再 evaluate，`done` 就只剩"当前进度真的够"这一种口径，
	# 不会因为"列表里本来就有"而被算成达成。
	state["achievements"] = []
	var keep: Array = []
	for row in Achievements.evaluate(state):
		if bool(row.done):
			keep.append(String(row.id))
	state["achievements"] = keep
	state.pending_achievement_rewards = keep.filter(func(id): return not previous.has(id) or state.pending_achievement_rewards.has(id))
	var dropped := 0
	for id in previous:
		if not keep.has(id):
			dropped += 1
	return dropped


func export_state() -> Dictionary:
	return state.duplicate(true)


func initial_state() -> Dictionary:
	# 新的一局 = 新的一批人。reset 之后连"谁在这个旅团里"都换掉，
	# 天赋跟着换 —— 这才是"重置进度意味着一切回到初始状态"。
	return Data.starting_state(Data.new_run_seed())

func restore_state(value: Dictionary) -> void:
	state = value.duplicate(true)
	speed = 1
	camp_clock = 0.0
	# 材料周期余数不进存档，读档时清零，免得上一个档的半截周期串到新档里。
	material_carry = 0
	# 槽位纠错：旧版本"换一批"会重掷职业，掷出过脏档；现在人数放到 12 之后
	# 还多了一条"每个槽位得有一张自己的立绘"（重了就会在旅团网格上顶掉一个人）。
	# 成员的职业不动（等级天赋都焊在他身上），只修非法值和撞车的立绘。
	var member_ids: Array = []
	for member in state.get("roster", []):
		member_ids.append(String(member.get("id", "")))
	state["slots"] = Data.normalize_slots(state.get("slots", {}), member_ids)
	# 旧存档可能带着"按老规则合法、按新规则超编"的队伍：人数超了、费用超预算，
	# 或者同一个成员被两队同时点名（改档很容易写出这种）。
	# 这里只裁编队不裁成员：把人从编队里挪出去是可逆的（玩家自己点回来就行），删成员是不可逆的。
	var claimed := {}
	for team in Data.EXPEDITION_TEAMS:
		var key := party_key(team)
		var kept: Array = []
		for raw_id in state.get(key, []):
			var sid := String(raw_id)
			# 跨队重复时一队优先（先遍历到），二队那个名额直接丢掉，并提示玩家。
			if claimed.has(sid) or member_by_id(sid).is_empty():
				continue
			claimed[sid] = true
			kept.append(sid)
		var floor_size := 1 if team == 0 else 0
		while kept.size() > party_cap():
			kept.pop_back()
		while kept.size() > floor_size and _ids_cost(kept) > party_budget():
			kept.pop_back()
		if kept.size() < floor_size:
			# 一队必须留一个人，否则进游戏连"出征"都点不了。补回旅团第一个人。
			for member in state.get("roster", []):
				var mid := String(member.get("id", ""))
				if not claimed.has(mid):
					claimed[mid] = true
					kept.append(mid)
					break
		state[key] = kept
	# 营火天花板**不在这里夹紧**：老档可能比现在的天花板高，夹回去等于白丢进度。
	# 天花板的作用是"禁止继续涨"，由 upgrade_camp() 里的 camp_at_cap() 负责；
	# 高于天花板的存档照样能玩，只是要先把区域打过去才能继续扩建。
	# 决斗关要进度 + 追随者；读档时指针若停在没资格的关上，退回前一关。
	if int(state.stage) >= Data.DUEL_STAGE and not duel_ready():
		state.stage = Data.DUEL_STAGE - 1
	if not (state.get("first_play_date") is String and Data.is_valid_date_string(String(state.get("first_play_date")))):
		state["first_play_date"] = Data.date_string_from_unix(int(state.get("created_at", int(Time.get_unix_time_from_system()))))
	var raw_gs: Variant = state.get("game_seconds", null)
	if not (raw_gs is int or raw_gs is float) or not is_finite(float(raw_gs)) or float(raw_gs) < 0.0:
		state["game_seconds"] = Data.STARTING_DAY_SECONDS
	else:
		state["game_seconds"] = float(raw_gs)
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
	Codex.sync_from_progress(state, false)
	stop_battle()
	# 测试期间读档/重置会换掉整个 state：这时候"开启前的那份资产快照"已经过期了，
	# 不刷新的话，关掉测试会把玩家刚读进来的资产又覆盖回旧的那份。
	# 刷新完立刻重新补满，保持"测试开着 = 资源是补满的"这个不变式。
	if test_mode:
		_test_backup = _asset_snapshot()
		_grant_test_stock()

func progress() -> Dictionary:
	return {"fraction": clampf(camp_clock / Data.CAMP_PERIOD, 0.0, 1.0), "remaining": maxf(0.0, Data.CAMP_PERIOD - camp_clock)}

func _growth(member: Dictionary, field: String) -> Dictionary:
	var upgraded := member.duplicate(true)
	upgraded[field] += 1
	var before := Data.stats_precise(member)
	var after := Data.stats_precise(upgraded)
	return {"hp": snappedf(float(after.hp) - float(before.hp), 0.1),
		"atk": snappedf(float(after.atk) - float(before.atk), 0.1),
		"def": snappedf(float(after.def) - float(before.def), 0.1)}

func snapshot() -> Dictionary:
	# Detached projection: views cannot mutate the saved state or definitions.
	var members := {}
	# 界面按 catalog 建旅团网格（和立绘一一对应），所以这里给的是"本局的六个人"，
	# 不是职业模板表 —— 否则换了一局，卡片上的职业还是原来那六个。
	var catalog: Array = []
	var camp := int(state.camp)
	# 这是"当前营火允许练到几级"，不是绝对上限；界面所有等级提示都该用它。
	var cap := Data.level_cap(camp)
	# 遍历的是**槽位**不是职业模板：同一局里两个槽位可能是同一个职业，
	# 谁是哪一行完全由 state.slots 决定（slot_hero 负责把模板和这局的名字拼起来）。
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		var hero: Dictionary = Data.slot_hero(state.get("slots", {}), id)
		if hero.is_empty():
			continue
		var archetype := String(hero.archetype)
		var member := member_by_id(id)
		var talent := talent_of(id)
		var talent_values := {"hp": float(talent.get("hp", 1.0)), "atk": float(talent.get("atk", 1.0)),
			"spd": float(talent.get("spd", 1.0))}
		# 没招募的人也要带着天赋预览：否则"看一眼属性"和"招进来之后"数字对不上。
		var display: Dictionary = member if not member.is_empty() else {"id": id, "archetype": archetype,
			"level": 1, "gear": 0, "broken": false, "awakened": false, "spec": "", "talent": talent_values}
		var commands := {}
		for action in ["upgrade", "recruit", "party", "forge", "breakthrough", "awaken"]:
			commands[action] = availability(action, id)
		var party_offers: Array = [commands.party]
		for team in range(1, Data.EXPEDITION_TEAMS):
			party_offers.append(availability("party", "%s@%d" % [id, team]))
		var spec_choices: Array = []
		for entry in Data.specs_for(archetype):
			spec_choices.append({"id": String(entry.id), "name": String(entry.name), "desc": String(entry.desc),
				"ready": availability("spec", "%s@%s" % [id, entry.id]).ok})
		var spec_id := String(display.get("spec", ""))
		var gate: Dictionary = Data.unlock_state(archetype, state.roster, int(state.camp))
		var mat_id := Data.forge_material(display)
		var talent_tiers := {}
		for talent_key in Data.TALENT_KEYS:
			talent_tiers[talent_key] = Data.talent_tier(float(talent.get(talent_key, 1.0)))
		catalog.append(hero)
		members[id] = {"hero": hero, "slot": id, "archetype": archetype,
			"member": member, "display_member": display,
			"owned": not member.is_empty(), "stats": Data.stats(display), "actions": commands, "party_offers": party_offers,
			"level_cap": cap, "battle_class": StatMapper.battle_class(archetype),
			"talent": talent_values, "cost": Data.member_cost(display),
			"talent_tiers": talent_tiers, "talent_attempt": int(talent.get("attempt", 0)),
			"talent_locked": talent_locked(id),
			# 每天第一次刷新免费，所以按钮上的价码要跟着免费状态走，不能写死一个数。
			"talent_cost": 0 if talent_free_ready() else Data.TALENT_REFRESH_COST,
			"talent_refresh": availability("talent", id),
			"power": StatMapper.power(archetype, display),
			"broken": bool(display.get("broken", false)), "awakened": bool(display.get("awakened", false)),
			"spec": spec_id, "spec_name": String(Data.spec_of(archetype, spec_id).get("name", "")),
			"spec_choices": spec_choices,
			"unlocked": bool(gate.ok), "unlock_text": String(gate.text), "unlock_hint": String(gate.hint),
			"material": mat_id, "material_name": Data.material_name(mat_id),
			"material_have": material_amount(mat_id),
			"level_at_limit": int(display.level) >= cap, "gear_at_limit": int(display.gear) >= Data.MAX_GEAR,
			"level_growth": _growth(display, "level"), "gear_growth": _growth(display, "gear"),
			"gear_interval_growth": _gear_interval_growth(display)}
	var metals := int(state.metals)
	var remaining := 0.0 if metals >= Data.METAL_CAP else maxf(0.0, float(Data.METAL_PERIOD) - float(state.metal_clock))
	# 材料面板列出"在产出"的线 + 还有存货的线；没招的职业不该在营地面板上占一行，
	# 但已经攒下的料必须看得见——否则玩家会以为铁锭凭空消失了。
	var lines: Dictionary = Data.material_lines(state.roster, camp)
	var material_rows: Array = []
	for entry in Data.MATERIALS:
		var mat_id := String(entry.id)
		var amount := material_amount(mat_id)
		if not lines.has(mat_id) and amount <= 0:
			continue
		material_rows.append({"id": mat_id, "name": String(entry.name), "note": String(entry.note),
			"amount": amount, "income": int(lines.get(mat_id, 0)),
			# 材料线的结算节奏由营地周期推出：界面不该自己写死"每 15 秒"。
			"cycles": Data.MATERIAL_EVERY_N_CAMP_TICKS,
			"period": Data.CAMP_PERIOD * float(Data.MATERIAL_EVERY_N_CAMP_TICKS)})
	return {"created_at": int(state.created_at),
		"first_play_date": String(state.get("first_play_date", Data.date_string_from_unix(int(state.created_at)))),
		"game_seconds": float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)),
		"journey_day": journey_day(),
		"daily_logs": state.get("daily_logs", {}),
		"gold": int(state.gold), "wood": int(state.wood), "metals": metals,
		# 队伍费用与营火天花板：界面拿这两个数显示"还能不能加人/扩建"。
		"party_cost": party_cost(), "party_budget": party_budget(),
		"camp_cap": camp_cap(), "camp_at_cap": camp_at_cap(), "camp_at_maximum": camp_at_maximum(),
		"camp_frontier": camp_frontier(),
		"progress": region_progress(), "progress_full": Data.PROGRESS_FULL,
		"followers": followers(), "duel_followers": Data.DUEL_FOLLOWERS,
		"duel_ready": duel_ready(), "talent_free": talent_free_ready(),
		"talent_gate": Data.next_talent_gate(camp),
		# 大厅：还没入队的人（名字/职业/天赋都是本局掷出来的）+ 换一批的入口。
		"lobby": lobby(), "lobby_cost": Data.LOBBY_REFRESH_COST,
		"lobby_free": talent_free_ready(), "lobby_refresh": availability("lobby"),
		"recruit_cost": Data.recruit_cost(state.roster.size()),
		"lobby_rolled": int(state.get("lobby_rolled", 0)),
		"run_seed": int(state.get("seed", 0)),
		# 铁锭同时是守卫的强化料与营火扩建料，顶栏要单独显示，所以给一个直接字段。
		"iron": material_amount("iron"),
		"metal_cap": Data.METAL_CAP, "metal_remaining": remaining,
		"party": party_of(0),
		# 两支队伍的完整摘要：界面按选中队伍取这一行，不再猜"party 是不是全部"。
		"teams": teams_snapshot(),
		# 三条容量曲线：当前值 + 上限 + "再升到哪级营火会涨一档"（-1 表示已到顶）。
		"party_limit": party_cap(), "party_limit_max": Data.PARTY_LIMIT,
		"party_next_camp": Data.next_tier_camp(camp, party_cap(), Data.PARTY_LIMIT, 4),
		"roster_limit": roster_cap(), "roster_limit_max": Data.ROSTER_LIMIT,
		"roster_next_camp": Data.next_tier_camp(camp, roster_cap(), Data.ROSTER_LIMIT, Data.ROSTER_STEP),
		"job_limit": job_cap(), "job_limit_max": Data.JOB_LIMIT, "job_count": job_count(),
		"job_next_camp": Data.next_tier_camp(camp, job_cap(), Data.JOB_LIMIT, 4),
		"roster_count": state.roster.size(), "catalog": catalog,
		"members": members, "level_cap": cap, "level_cap_max": Data.MAX_LEVEL,
		"achievements": achievement_snapshot(),
		"codex": codex_snapshot(),
		"camp_npcs": CampNpcs.snapshot(state, camp, journey_day()),
		# 经济测试的开关与账单：界面不持有模型，只能从快照里读。
		"economy": {"test_mode": test_mode, "summary": economy_summary(),
			"path": economy_log_path(), "pollution": not test_pollution().is_empty()},
		"material_rows": material_rows, "expedition_enabled": Data.EXPEDITION_ENABLED,
		"camp": {"level": camp, "period": Data.CAMP_PERIOD, "gold_per_tick": Data.camp_gold(camp),
			"wood_per_tick": Data.camp_wood(camp),
			# 产出是按 ceil 的台阶走的，所以"扩建后加多少"要直接给下一级的绝对值，
			# 不能拿 CAMP_GOLD_PER_LEVEL 去乘——那会显示一个玩家永远看不到的小数。
			"next_gold_per_tick": Data.camp_gold(camp + 1),
			"next_wood_per_tick": Data.camp_wood(camp + 1),
			"gold_growth": Data.CAMP_GOLD_PER_LEVEL, "wood_growth": Data.CAMP_WOOD_PER_LEVEL,
			# 区域上限决定当前能否继续扩建；以下保留下一档的价格资料。
			"upgrade_rate": Data.CAMP_UPGRADE_RATE,
			"next_level_cap": Data.level_cap(camp + 1),
			"upgrade": {"gold": Data.camp_upgrade_gold(camp), "wood": Data.camp_upgrade_wood(camp),
				"iron": Data.camp_upgrade_iron(camp)},
			"action": availability("camp")}}.duplicate(true)


func _gear_interval_growth(member: Dictionary) -> float:
	var upgraded := member.duplicate(true)
	upgraded.gear += 1
	return snappedf(float(Data.stats(member).interval) - float(Data.stats(upgraded).interval), 0.01)


## 当前营历日（1-based，由在线与有收益挂机累积的 game_seconds 决定，每 20 分钟 1 日）。
func journey_day() -> int:
	return day_at_game_seconds(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))


static func day_at_game_seconds(seconds: float) -> int:
	return 1 + floori(maxf(0.0, seconds) / float(CAMP_DAY_SECONDS) + 1.0e-6 / 1440.0)


func _record_daily_gain(gains: Dictionary, day_override := -1) -> void:
	if test_mode:
		return
	var day := day_override if day_override >= 1 else journey_day()
	_record_daily_gain_for_day(day, gains)


func _record_daily_gain_for_day(day: int, gains: Dictionary) -> void:
	if day < 1 or gains.is_empty():
		return
	var any_positive := false
	for key in DAILY_LOG_FIELDS:
		if int(gains.get(key, 0)) > 0:
			any_positive = true
			break
	if not any_positive:
		return
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
	var logs: Dictionary = state["daily_logs"]
	var day_key := str(day)
	var entry: Dictionary = logs.get(day_key, {}) if logs.get(day_key) is Dictionary else {}
	for key in DAILY_LOG_FIELDS:
		var delta := int(gains.get(key, 0))
		if delta > 0:
			entry[key] = int(entry.get(key, 0)) + delta
	logs[day_key] = entry
	_prune_daily_logs()


## 将离线挂机期间（至多 8 小时 / 24 日）产生的资源按每个 20 分钟营历日覆盖时长精准分摊入账。
func _record_offline_daily_gains(start_game_s: float, end_game_s: float, totals: Dictionary) -> void:
	if test_mode or end_game_s <= start_game_s:
		return
	var start_day := day_at_game_seconds(start_game_s)
	var end_day := day_at_game_seconds(end_game_s - 0.0001)
	var spans: Array[Dictionary] = []
	var total_span := 0.0
	for day in range(start_day, end_day + 1):
		var seg_start := maxf(start_game_s, float((day - 1) * CAMP_DAY_SECONDS))
		var seg_end := minf(end_game_s, float(day * CAMP_DAY_SECONDS))
		var overlap := maxf(0.0, seg_end - seg_start)
		if overlap > 0.0001:
			spans.append({"day": day, "seconds": overlap})
			total_span += overlap
	if spans.is_empty() or total_span <= 0.0:
		return
	var per_day: Array[Dictionary] = []
	for span in spans:
		per_day.append({"offline_s": maxi(1, roundi(float(span.seconds)))})
	for key in totals:
		var total_amount := int(totals[key])
		if total_amount <= 0 or not DAILY_LOG_FIELDS.has(String(key)):
			continue
		var assigned := 0
		var remainders: Array[Dictionary] = []
		for i in spans.size():
			var exact := float(total_amount) * float(spans[i].seconds) / total_span
			var whole := floori(exact)
			if whole > 0:
				per_day[i][key] = whole
				assigned += whole
			remainders.append({"index": i, "frac": exact - float(whole)})
		var leftover := total_amount - assigned
		if leftover > 0:
			remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if not is_equal_approx(float(a.frac), float(b.frac)):
					return float(a.frac) > float(b.frac)
				return int(a.index) > int(b.index))
			for j in mini(leftover, remainders.size()):
				var idx := int(remainders[j].index)
				per_day[idx][key] = int(per_day[idx].get(key, 0)) + 1
	for i in spans.size():
		_record_daily_gain_for_day(int(spans[i].day), per_day[i])


func _prune_daily_logs() -> void:
	var logs: Variant = state.get("daily_logs")
	if not logs is Dictionary or logs.size() <= MAX_DAILY_LOGS:
		return
	var days: Array[int] = []
	for key in logs:
		if String(key).is_valid_int():
			days.append(int(key))
	days.sort()
	var remove_count := days.size() - MAX_DAILY_LOGS
	for i in range(maxi(0, remove_count)):
		logs.erase(str(days[i]))
