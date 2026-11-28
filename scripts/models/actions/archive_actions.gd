class_name ArchiveActions
extends RefCounted
## Domain ActionRegistry handlers for achievements & codex archive actions.

const Rewards = preload("res://scripts/models/reward_pipeline.gd")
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
	var code: StringName = &""
	match action:
		"claim_achievement":
			if not state.pending_achievement_rewards.has(id) or not option.is_empty():
				code = &"archive.achievement_unavailable"
			elif int(state.metals) + int(Achievements.reward_of(id).get("metals", 0)) > Data.METAL_CAP:
				code = &"archive.mithril_full"
		"claim_codex_milestone":
			var milestone := Codex.milestone_of(id)
			var codex_state := Codex.ensure_state(state)
			if milestone.is_empty() or not option.is_empty():
				code = &"archive.milestone_missing"
			elif codex_state.claimed_milestones.has(id):
				code = &"archive.milestone_claimed"
			elif Codex.milestone_progress(state, String(milestone.kind)) < int(milestone.goal):
				code = &"archive.milestone_incomplete"
			elif int(state.metals) + int(milestone.reward.get("metals", 0)) > Data.METAL_CAP:
				code = &"archive.mithril_full"
		"codex_read":
			if id.is_empty() or option.is_empty():
				code = &"archive.entry_missing"
	return {"ok": code == &"", "code": code, "args": [], "cost": 0, "gold_cost": 0}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"claim_achievement":
			var reward := Achievements.reward_of(id)
			model.state.pending_achievement_rewards.erase(id)
			model.ledger.record_reward_claim(id)
			Rewards.grant(model, reward, "achievement", {"note": GameText.interface("archive_actions.execute.note") % Achievements.name_of(id),
				"day": model.journey_day(), "record_empty": true, "check_achievements": false})
		"claim_codex_milestone":
			var milestone := Codex.milestone_of(id)
			Codex.ensure_state(model.state).claimed_milestones.append(id)
			model.ledger.record_codex_claim(id)
			Rewards.grant(model, milestone.reward, "codex", {"note": GameText.interface("archive_actions.execute.note_2") % String(milestone.name),
				"record_empty": true, "record_daily": false, "check_achievements": false})
		"codex_read":
			result.ok = model.mark_codex_read(id, option)
	if not result.ok:
		result.code = &"action.state_changed"
	else:
		model._check_achievements()
		if action in ["claim_achievement", "claim_codex_milestone"]:
			model.changed.emit()
	return result
