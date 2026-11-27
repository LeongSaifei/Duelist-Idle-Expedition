class_name ArchiveActions
extends RefCounted
## Domain ActionRegistry handlers for achievements & codex archive actions.

const Data = preload("res://scripts/models/game_data.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex.gd")

const DOMAIN := &"archive"
const ACTIONS: Array[String] = [
	"claim_achievement",
	"claim_codex_milestone",
	"codex_read",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(ArchiveActions, "availability"), Callable(ArchiveActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var state: Dictionary = model.state
	var reason := ""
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
	return {"ok": reason.is_empty(), "reason": reason, "cost": 0, "gold_cost": 0}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"claim_achievement":
			model._claim_achievement(id)
		"claim_codex_milestone":
			model._claim_codex_milestone(id)
		"codex_read":
			result.ok = model.mark_codex_read(id, option)
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
		if action in ["claim_achievement", "claim_codex_milestone"]:
			model.changed.emit()
	return result
