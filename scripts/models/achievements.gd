extends RefCounted
## 成就系统的判定逻辑（第 ④ 层：只读状态 + 一份奖励表，不改战斗数值）。
##
## 设计原则（2026-10-28 修订）：
## - 成就仍然是"描述玩家已经做到的事"，不是可刷的任务；
## - 但达成时**发放基础资源奖励**（金币 / 木材 / 秘银）。以前只弹一条提示、
##   账上什么都没变，正反馈是空的；现在解锁那一帧真的入账，玩家能立刻再推进一步；
## - 奖励只走基础资源，不碰战力、不给成员、不给等级 —— 所以养成曲线不会被推翻，
##   它只是把"你刚学会的那件事"折成一点资源；
## - 判定是全量重算而不是事件订阅——成就数量在两位数，重算成本可以忽略，
##   而且避免了漏接事件导致的漏发。发奖由 model 的 `_check_achievements()` 做，
##   它拿着"新解锁 id 的列表"逐条发一次，所以同一 id 不会重复发。

const Data = preload("res://scripts/models/game_data.gd")


## 返回全部成就的当前进度，顺序与 Data.ACHIEVEMENTS 一致。
##
## 两种判定口径：
## - 普通条目是"一个数值 vs 一个目标"（`kind` + `goal`），进度条也用这套；
## - 秘闻（`test`）是复合条件，交给 `_condition()` 里的命名判定，进度只有 0/1。
##
## `hidden: true` 且**还没解锁**的条目，这里会把名字和描述换成问号：
## 遮蔽放在判定层而不是界面层，是因为"未解锁的秘闻不能剧透"是数据口径，
## 任何读 `evaluate()` 的地方（成就册、提示、导出）都该自动一致。
static func evaluate(state: Dictionary) -> Array:
	var rows: Array = []
	var unlocked_list: Array = state.get("achievements", [])
	for entry in Data.ACHIEVEMENTS:
		var id := String(entry.id)
		var goal := int(entry.goal)
		var progress := 0
		var done := false
		if entry.has("test"):
			done = _condition(state, String(entry.test))
			progress = goal if done else 0
		else:
			progress = _progress(state, String(entry.kind))
			done = progress >= goal
			progress = mini(progress, goal)
		# 解锁过的条目永不回退：金币花掉了，"攒到 1 万"仍然算达成。
		if not done and unlocked_list.has(id):
			done = true
			progress = goal
		var hidden := bool(entry.get("hidden", false)) and not done
		rows.append({"id": id,
			"name": "？？？" if hidden else String(entry.name),
			"desc": "做到之后才会显现" if hidden else String(entry.desc),
			"stage": int(entry.get("stage", 1)),
			"hidden": bool(entry.get("hidden", false)),
			"reward": entry.get("reward", {}), "reward_text": "" if hidden else reward_text(id),
			"progress": progress, "goal": goal, "done": done})
	return rows


## 一条成就发什么。找不到 id 时返回空字典（发奖侧据此什么都不做）。
static func reward_of(id: String) -> Dictionary:
	for entry in Data.ACHIEVEMENTS:
		if String(entry.id) == id:
			return entry.get("reward", {})
	return {}


## 奖励的可读文案，界面和日志共用一份口径。空奖励返回空串。
static func reward_text(id: String) -> String:
	return reward_label(reward_of(id))


static func reward_label(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for key in ["gold", "wood", "metals"]:
		var amount := int(reward.get(key, 0))
		if amount <= 0:
			continue
		parts.append("%s ×%d" % [_resource_name(key), amount])
	return "、".join(parts)


static func _resource_name(key: String) -> String:
	match key:
		"gold": return "金币"
		"wood": return "木材"
		"metals": return "秘银"
		_: return key


## 阶段表（给界面分节用）。查表逻辑在 Data 那一层，这里只是同名的转发口。
static func stage_info(stage: int) -> Dictionary:
	return Data.achievement_stage(stage)


## 相比 already 新增达成的成就 id。
static func newly_unlocked(state: Dictionary, already: Array) -> Array:
	var fresh: Array = []
	for row in evaluate(state):
		if bool(row.done) and not already.has(row.id):
			fresh.append(row.id)
	return fresh


static func is_known(id: String) -> bool:
	for entry in Data.ACHIEVEMENTS:
		if entry.id == id:
			return true
	return false


static func name_of(id: String) -> String:
	for entry in Data.ACHIEVEMENTS:
		if entry.id == id:
			return String(entry.name)
	return id


## 秘闻的判定。每条都是"几个状态一起成立"，写成一个命名条件而不是数值阈值。
##
## 共同的约束：**只用 state 里已有的量**（party / roster / gear / level / cleared /
## materials / lobby_rolled / awakened），不新开存档字段 —— 秘闻是彩蛋，不该为了它改存档格式。
## 代价是"曾经做过"这类语义做不了（没记录），所以每条都写成"现在正处在这个状态"，
## 这样它反而更像一个称号：你此刻是这样玩的。
static func _condition(state: Dictionary, name: String) -> bool:
	match name:
		"lone_wolf":
			# 一个人上阵，而且已经连赢三关 —— 少一个人的战损是真要自己扛的。
			return (state.get("party", []) as Array).size() == 1 \
				and (state.get("cleared", []) as Array).size() >= 3
		"bare_hands":
			# 全员一件装备都没强化，却已经打穿某个区域的决斗关。
			for member in state.get("roster", []):
				if int(member.get("gear", 0)) > 0:
					return false
			return _cleared_duel(state)
		"even_keel":
			# 四个人以上、等级完全齐平，而且都已经过了 Lv.5 —— 故意压着谁都不升。
			var roster: Array = state.get("roster", [])
			if roster.size() < 4:
				return false
			return _extreme(state, "level", true) == _extreme(state, "level", false) \
				and _extreme(state, "level", false) >= 5
		"carry":
			# 一个人比第二高的人高出整整 10 级：资源全押在一个人身上。
			var levels: Array = []
			for member in state.get("roster", []):
				levels.append(int(member.get("level", 1)))
			if levels.size() < 2:
				return false
			var best := 0
			var second := 0
			for value in levels:
				if value > best:
					second = best
					best = value
				elif value > second:
					second = value
			return best - second >= 10
		"hoarder":
			# 六条材料线都囤到 60。材料只进不出，所以这条等价于"这么久一件都没强化"。
			var materials: Dictionary = state.get("materials", {})
			for entry in Data.MATERIALS:
				var id := String(entry.id)
				# 木材存在 state.wood 里（v1 起的老字段），不在 materials 里。
				var amount: int = int(state.get("wood", 0)) if id == "wood" else int(materials.get(id, 0))
				if amount < 60:
					return false
			return true
		"gambler":
			# 大厅「换一批」累计 25 次：为了一个天赋反复重掷。
			return int(state.get("lobby_rolled", 0)) >= 25
		"awakened":
			for member in state.get("roster", []):
				if bool(member.get("awakened", false)):
					return true
			return false
		"mutual_wipe":
			# 至少有一关是"双方全灭"打下来的。计数由 grant_expedition_reward 写，
			# 判定只看它有没有 —— 那一刀是不是同时把两边都清空，结算时已经定过了。
			return int(state.get("mutual_wins", 0)) > 0
		"all_clear":
			return (state.get("cleared", []) as Array).size() >= Data.REGIONS.size() * Data.STAGES_PER_REGION
	return false


## 是否打通过任意一个区域的决斗关（`r?_s5`）。
static func _cleared_duel(state: Dictionary) -> bool:
	var cleared: Array = state.get("cleared", [])
	for region in Data.REGIONS.size():
		if cleared.has(Data.stage_id(region, Data.DUEL_STAGE)):
			return true
	return false


static func _progress(state: Dictionary, kind: String) -> int:
	match kind:
		"roster":
			return state.roster.size()
		"any_level":
			return _extreme(state, "level", true)
		"any_gear":
			# 装备物品化之后"任意一件装备"有两处：某个人手上的武器，和全队共用的那件甲。
			# 只看武器会让"把盔甲练满"这件事在成就里完全看不见。
			return maxi(_extreme(state, "gear", true), int(state.get("armor_gear", 0)))
		"all_level":
			# 没有成员时不算达成，避免空旅团意外解锁。
			if state.roster.is_empty():
				return 0
			return _extreme(state, "level", false)
		"camp":
			return int(state.camp)
		"gold":
			return int(state.gold)
		"broken":
			var count := 0
			for member in state.roster:
				if bool(member.get("broken", false)):
					count += 1
			return count
		"spec":
			var picked: Array = []
			for member in state.roster:
				var spec := String(member.get("spec", ""))
				if not spec.is_empty() and not picked.has(spec):
					picked.append(spec)
			return picked.size()
		_:
			return 0


static func _extreme(state: Dictionary, field: String, want_max: bool) -> int:
	var best := 0 if want_max else Data.MAX_LEVEL
	var first := true
	for member in state.roster:
		var value := int(member.get(field, 0))
		if first:
			best = value
			first = false
		elif want_max:
			best = maxi(best, value)
		else:
			best = mini(best, value)
	return best
