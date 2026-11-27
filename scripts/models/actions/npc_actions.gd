class_name NpcActions
extends RefCounted
## Domain ActionRegistry handlers for camp neighbors & seasonal courtyard ritual actions.

const Data = preload("res://scripts/models/game_data.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")

const DOMAIN := &"npc"
const ACTIONS: Array[String] = [
	"npc_interact",
	"npc_welcome_ack",
	"camp_festival_ritual",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(NpcActions, "availability"), Callable(NpcActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var state: Dictionary = model.state
	var reason := ""
	match action:
		"npc_interact":
			var raw_verb := option if not option.is_empty() else "greet"
			var verb := raw_verb.get_slice(":", 0)
			if verb == "talk":
				verb = "greet"
			var cur_day: int = model.journey_day()
			var tea_rem := CampNpcs.tea_spirit_remaining(state, cur_day)
			if verb == "tea_party":
				var block := CampNpcs.ensure_state(state)
				var tp_wood := CampNpcs.tea_party_wood_cost(state)
				if int(block.get("tea_party_day", 0)) == cur_day:
					reason = "今日已围炉共饮，明日再来煮新茶"
				elif tea_rem < CampNpcs.TEA_PARTY_SPIRIT_COST:
					reason = "今日茶兴不足"
				elif int(state.wood) < tp_wood:
					reason = "还差木材 %d" % (tp_wood - int(state.wood))
			elif verb == "dilemma":
				var pair_id := raw_verb.get_slice(":", 1) if raw_verb.get_slice_count(":") >= 2 else ""
				var side := raw_verb.get_slice(":", 2) if raw_verb.get_slice_count(":") >= 3 else ""
				var pair := CampNpcs.social_pair_of(pair_id)
				var done_list := CampNpcs.dilemmas_done_today(state, cur_day)
				if pair.is_empty() or not (side in ["a", "b"]):
					reason = "未知的茶亭评理抉择"
				elif not CampNpcs.is_unlocked(String(pair.a), int(state.camp)) or not CampNpcs.is_unlocked(String(pair.b), int(state.camp)):
					reason = "邻里尚未入营"
				elif done_list.has(pair_id):
					reason = "今日这段争执已评过理"
				elif done_list.size() >= CampNpcs.dilemma_daily_cap(state):
					reason = "今日茶话评理已达上限"
				elif tea_rem < 1:
					reason = "今日茶兴已尽"
			else:
				var npc := CampNpcs.npc_of(id)
				if npc.is_empty():
					reason = "找不到这位营地邻里"
				elif not CampNpcs.is_unlocked(id, int(state.camp)):
					reason = "营地扩建至 Lv.%d 后结识" % int(npc.unlock_camp)
				elif verb == "keepsake":
					var row := CampNpcs.entry_row(state, id)
					var ks := CampNpcs.Keepsakes.keepsake_of_npc(id)
					if ks.is_empty():
						reason = "暂无可领受的挚友信物"
					elif CampNpcs.bond_level_for(int(row.get("bond", 0))) < CampNpcs.Keepsakes.REQUIRED_BOND_LEVEL:
						reason = "需达到「%s」满级方可领受信物" % Glossary.bond_title(5)
					elif CampNpcs.Keepsakes.is_owned(state, String(ks.id)):
						reason = "已珍藏此位挚友的专属信物"
				elif verb == "charm":
					var row := CampNpcs.entry_row(state, id)
					var block := CampNpcs.ensure_state(state)
					if CampNpcs.bond_level_for(int(row.get("bond", 0))) < CampNpcs.CHARM_BOND_LEVEL:
						reason = "需达到「知交」后方可请领送行御守"
					elif int(block.get("charm_day", 0)) == cur_day:
						reason = "今日已请领送行御守"
					elif tea_rem < 1:
						reason = "今日茶兴已尽"
				elif verb == "gift":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("gift_day", 0)) == cur_day:
						reason = "今日已赠心意，明日再来吧"
					else:
						reason = model._missing_resources_reason(npc.get("gift_cost", {}))
				elif verb == "play":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("play_day", 0)) == cur_day:
						reason = "今日雅玩已尽兴，明日再约"
					elif tea_rem < 1:
						reason = "今日茶兴已尽"
				elif verb == "favor":
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.has_daily_favor(id, cur_day, int(state.camp)):
						reason = "今日暂未发布小托付"
					elif int(row.get("favor_day", 0)) == cur_day:
						reason = "今日小托付已完成"
					else:
						var fspec := CampNpcs.favor_spec_of(id)
						reason = model._missing_resources_reason(fspec.get("cost", {}))
				elif verb == "moment":
					var row := CampNpcs.entry_row(state, id)
					var mkey := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
					if mkey.is_empty():
						reason = "当前天时暂无共赏彩蛋"
					elif int(row.get("moment_day", 0)) == cur_day:
						reason = "今日已共赏过这份天时"
					elif tea_rem < 1:
						reason = "今日茶兴已尽"
				elif verb == "toast":
					var row := CampNpcs.entry_row(state, id)
					var tspec := CampNpcs.toast_spec_of(id)
					if not CampNpcs.is_verb_unlocked("toast", CampNpcs.bond_level_for(int(row.get("bond", 0)))):
						reason = "需「初识」后方可对酌"
					elif int(row.get("toast_day", 0)) == cur_day:
						reason = "今日已小酌尽兴"
					elif tea_rem < int(tspec.get("tea_cost", 1)):
						reason = "今日茶兴已尽"
					else:
						reason = model._missing_resources_reason(tspec.get("cost", {}))
				elif verb == "lesson":
					var row := CampNpcs.entry_row(state, id)
					var lspec := CampNpcs.lesson_spec_of(id)
					if not CampNpcs.is_verb_unlocked("lesson", CampNpcs.bond_level_for(int(row.get("bond", 0)))):
						reason = "需「熟络」后方可请教"
					elif int(row.get("lesson_day", 0)) == cur_day:
						reason = "今日技艺已请教过"
					elif tea_rem < int(lspec.get("tea_cost", 1)):
						reason = "今日茶兴已尽"
					else:
						reason = model._missing_resources_reason(lspec.get("cost", {}))
				elif verb == "rumor":
					var row := CampNpcs.entry_row(state, id)
					var rspec := CampNpcs.rumor_spec_of(id)
					if int(row.get("rumor_day", 0)) == cur_day:
						reason = "今日已向其打听过风声"
					elif CampNpcs.rumors_remaining(state, cur_day) <= 0:
						reason = "今日风声已探尽"
					else:
						reason = model._missing_resources_reason(rspec.get("cost", {}))
				elif verb == "venue":
					var vkey := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.is_valid_venue(vkey):
						reason = "未知的营地场所"
					elif int(row.get("venue_day", 0)) != cur_day and tea_rem < 1:
						reason = "今日茶兴已尽"
				elif verb == "wake":
					pass
				elif verb == "greet":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("greet_day", 0)) != cur_day and tea_rem < 1:
						reason = "今日茶兴已尽"
				else:
					reason = "暂不支持此互动方式"
		"npc_welcome_ack":
			if not (int(id) in CampNpcs.UNLOCK_TIERS):
				reason = "未知的迎新营地阶段"
		"camp_festival_ritual":
			var r_ctx: Dictionary = model._camp_hub_context()
			var r_day := int(r_ctx.day)
			var r_oc := String(r_ctx.occasion_id)
			var r_target := id if not id.is_empty() else r_oc
			var r_spec := CampHub.ritual_spec(r_target, int(state.camp))
			if r_spec.is_empty() or r_target != r_oc:
				reason = "今日并非此项岁时节庆日"
			elif CampHub.ritual_claimed_today(state, r_day, r_target):
				reason = "今日岁时暖礼已领，可继续免费赏景"
			elif int((r_spec.get("reward", {}) as Dictionary).get("metals", 0)) > 0 and int(state.metals) + int((r_spec.get("reward", {}) as Dictionary).get("metals", 0)) > Data.METAL_CAP:
				reason = "秘银库存已满，腾出空间后再领"
	return {"ok": reason.is_empty(), "reason": reason, "cost": 0, "gold_cost": 0}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"npc_interact":
			var interact_out: Dictionary = model._interact_npc(id, option if not option.is_empty() else "talk")
			result.merge(interact_out, true)
		"npc_welcome_ack":
			CampNpcs.ack_welcome_tier(model.state, int(id))
			result.ok = true
			model.changed.emit()
		"camp_festival_ritual":
			var ritual_out: Dictionary = model.camp_festival_ritual(id)
			result.merge(ritual_out, true)
	if not result.ok:
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
	return result
