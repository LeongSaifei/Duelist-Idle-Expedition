extends RefCounted
## 花见食盒只在胜利结算触发共宴；复用邻里节庆对白，不执行其互动奖励。

const Supplies = preload("res://scripts/models/expedition/expedition_supplies.gd")
const CampHub = preload("res://scripts/models/camp/camp_hub.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const Data = preload("res://scripts/models/game_data.gd")


static func settle(model: RefCounted, team: int, stage_id: String) -> Dictionary:
	var ctx: Dictionary = model._camp_hub_context()
	var occasion_id := String(ctx.get("occasion_id", ""))
	if String(ctx.get("occasion_kind", "")) != "festival" or occasion_id.is_empty():
		return {}
	if Supplies.bento_occasion(model.state, team, stage_id) != occasion_id:
		return {}
	var day := int(ctx.get("day", model.journey_day()))
	var hub := CampHub.ensure_state(model.state)
	var previous: Dictionary = hub.get("last_feast", {})
	if int(previous.get("day", 0)) == day and String(previous.get("occasion_id", "")) == occasion_id:
		return {}
	if not Supplies.consume_bento(model.state, team, stage_id, occasion_id):
		return {}

	var seconds := float(model.state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var minute := fposmod(seconds, float(Data.CAMP_DAY_SECONDS)) / float(Data.CAMP_DAY_SECONDS) * 1440.0
	var env := {"day": day, "minute": minute, "occasion": occasion_id}
	var cast := CampNpcs.venue_cast("courtyard", int(model.state.get("camp", 1)), env, Vector3.ZERO, 4)
	var participants: Array[Dictionary] = []
	for person in cast:
		var npc_id := String(person.get("id", ""))
		# 只取现有对白文本。active_moment_for 同时返回的 reward 明确不进入结算。
		var moment := CampNpcs.active_moment_for(npc_id, env)
		var line := String(moment.get("line", "")).strip_edges()
		if line.is_empty():
			line = String(person.get("line", "")).strip_edges()
		participants.append({
			"id": npc_id,
			"name": String(person.get("name", npc_id)),
			"title": String(person.get("title", "")),
			"line": line,
		})
	var record := {
		"day": day,
		"occasion_id": occasion_id,
		"occasion_name": String(ctx.get("occasion_name", occasion_id)),
		"team": team,
		"participants": participants,
	}
	hub["feast_seq"] = int(hub.get("feast_seq", 0)) + 1
	hub["last_feast"] = record
	var result := record.duplicate(true)
	result["ok"] = true
	result["seq"] = int(hub.feast_seq)
	result["notice"] = GameText.interface("expedition_supplies.feast_notice") % String(record.occasion_name)
	return result
