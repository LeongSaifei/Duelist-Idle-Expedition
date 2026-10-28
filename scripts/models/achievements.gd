extends RefCounted
## 成就系统的判定逻辑（第 ④ 层：只读状态，不改数值）。
##
## 设计原则：成就只描述"玩家已经做到的事"，不奖励数值成长，
## 所以它不参与平衡，也不需要和战斗核心对接。
## 判定是全量重算而不是事件订阅——成就数量在两位数，重算成本可以忽略，
## 而且避免了漏接事件导致的漏发。

const Data = preload("res://scripts/models/game_data.gd")


## 返回全部成就的当前进度，顺序与 Data.ACHIEVEMENTS 一致。
static func evaluate(state: Dictionary) -> Array:
	var rows: Array = []
	for entry in Data.ACHIEVEMENTS:
		var progress := _progress(state, String(entry.kind))
		var goal := int(entry.goal)
		rows.append({"id": String(entry.id), "name": String(entry.name), "desc": String(entry.desc),
			"progress": mini(progress, goal), "goal": goal, "done": progress >= goal or state.get("achievements", []).has(String(entry.id))})
	return rows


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


static func _progress(state: Dictionary, kind: String) -> int:
	match kind:
		"roster":
			return state.roster.size()
		"any_level":
			return _extreme(state, "level", true)
		"any_gear":
			return _extreme(state, "gear", true)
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
