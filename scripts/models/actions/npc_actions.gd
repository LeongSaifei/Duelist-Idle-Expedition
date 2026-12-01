class_name NpcActions
extends RefCounted
## Domain ActionRegistry handlers for camp neighbors & seasonal courtyard ritual actions.

const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const CampOccasions = preload("res://scripts/models/camp/camp_occasion_transactions.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")

const NeighborInteraction = preload("res://scripts/models/neighbors/neighbor_interaction.gd")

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
	var code: StringName = &""
	var args := []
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
					code = &"npc.tea_party_used"
				elif tea_rem < CampNpcs.TEA_PARTY_SPIRIT_COST:
					code = &"npc.tea_insufficient"
				elif int(state.wood) < tp_wood:
					code = &"npc.wood_shortfall"
					args = [(tp_wood - int(state.wood))]
			elif verb == "dilemma":
				var pair_id := raw_verb.get_slice(":", 1) if raw_verb.get_slice_count(":") >= 2 else ""
				var side := raw_verb.get_slice(":", 2) if raw_verb.get_slice_count(":") >= 3 else ""
				var pair := CampNpcs.social_pair_of(pair_id)
				var done_list := CampNpcs.dilemmas_done_today(state, cur_day)
				if pair.is_empty() or not (side in ["a", "b"]):
					code = &"npc.dilemma_invalid"
				elif not CampNpcs.is_unlocked(String(pair.a), int(state.camp)) or not CampNpcs.is_unlocked(String(pair.b), int(state.camp)):
					code = &"npc.dilemma_unavailable"
				elif done_list.has(pair_id):
					code = &"npc.dilemma_used"
				elif done_list.size() >= CampNpcs.dilemma_daily_cap(state):
					code = &"npc.dilemma_limit"
				elif tea_rem < 1:
					code = &"npc.tea_exhausted"
			else:
				var npc := CampNpcs.npc_of(id)
				if npc.is_empty():
					code = &"npc.neighbor_missing"
				elif not CampNpcs.is_unlocked(id, int(state.camp)):
					code = &"npc.neighbor_level"
					args = [int(npc.unlock_camp)]
				elif verb == "keepsake":
					var row := CampNpcs.entry_row(state, id)
					var ks := CampNpcs.Keepsakes.keepsake_of_npc(id)
					if ks.is_empty():
						code = &"npc.keepsake_unavailable"
					elif CampNpcs.bond_level_for(int(row.get("bond", 0))) < CampNpcs.Keepsakes.REQUIRED_BOND_LEVEL:
						code = &"npc.keepsake_bond"
						args = [Glossary.bond_title(5)]
					elif CampNpcs.Keepsakes.is_owned(state, String(ks.id)):
						code = &"npc.keepsake_owned"
				elif verb == "charm":
					var row := CampNpcs.entry_row(state, id)
					var block := CampNpcs.ensure_state(state)
					if CampNpcs.bond_level_for(int(row.get("bond", 0))) < CampNpcs.CHARM_BOND_LEVEL:
						code = &"npc.charm_bond"
					elif int(block.get("charm_day", 0)) == cur_day:
						code = &"npc.charm_used"
					elif tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "gift":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("gift_day", 0)) == cur_day:
						code = &"npc.gift_used"
					else:
						reason = model._missing_resources_reason(npc.get("gift_cost", {}))
				elif verb == "play":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("play_day", 0)) == cur_day:
						code = &"npc.game_used"
					elif tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "favor":
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.has_daily_favor(id, cur_day, int(state.camp)):
						code = &"npc.favor_missing"
					elif int(row.get("favor_day", 0)) == cur_day:
						code = &"npc.favor_finished"
					else:
						var fspec := CampNpcs.favor_spec_of(id)
						reason = model._missing_resources_reason(fspec.get("cost", {}))
				elif verb == "moment":
					var row := CampNpcs.entry_row(state, id)
					var mkey := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
					if mkey.is_empty():
						code = &"npc.moment_missing"
					elif int(row.get("moment_day", 0)) == cur_day:
						code = &"npc.moment_used"
					elif tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "toast":
					var row := CampNpcs.entry_row(state, id)
					var tspec := CampNpcs.toast_spec_of(id)
					if not CampNpcs.is_verb_unlocked("toast", CampNpcs.bond_level_for(int(row.get("bond", 0)))):
						code = &"npc.toast_bond"
					elif int(row.get("toast_day", 0)) == cur_day:
						code = &"npc.toast_used"
					elif tea_rem < int(tspec.get("tea_cost", 1)):
						code = &"npc.tea_exhausted"
					else:
						reason = model._missing_resources_reason(tspec.get("cost", {}))
				elif verb == "lesson":
					var row := CampNpcs.entry_row(state, id)
					var lspec := CampNpcs.lesson_spec_of(id)
					if not CampNpcs.is_verb_unlocked("lesson", CampNpcs.bond_level_for(int(row.get("bond", 0)))):
						code = &"npc.lesson_bond"
					elif int(row.get("lesson_day", 0)) == cur_day:
						code = &"npc.lesson_used"
					elif tea_rem < int(lspec.get("tea_cost", 1)):
						code = &"npc.tea_exhausted"
					else:
						reason = model._missing_resources_reason(lspec.get("cost", {}))
				elif verb == "rumor":
					var row := CampNpcs.entry_row(state, id)
					var rspec := CampNpcs.rumor_spec_of(id)
					if int(row.get("rumor_day", 0)) == cur_day:
						code = &"npc.rumor_used"
					elif CampNpcs.rumors_remaining(state, cur_day) <= 0:
						code = &"npc.rumor_limit"
					else:
						reason = model._missing_resources_reason(rspec.get("cost", {}))
				elif verb == "venue":
					var vkey := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.is_valid_venue(vkey):
						code = &"npc.venue_missing"
					elif int(row.get("venue_day", 0)) != cur_day and tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "wake":
					pass
				elif verb == "greet":
					var row := CampNpcs.entry_row(state, id)
					if int(row.get("greet_day", 0)) != cur_day and tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "date":
					var dgate := CampNpcs.Romance.can_date(state, id, cur_day)
					if not bool(dgate.ok):
						code = StringName(dgate.get("code", &"npc.date_used"))
					elif raw_verb.contains(":"):
						var cstr := raw_verb.get_slice(":", 1)
						if not cstr.is_valid_int() or int(cstr) < 0 or int(cstr) > 2:
							code = &"npc.date_choice_invalid"
				elif verb == "marry":
					var mgate := CampNpcs.Romance.can_marry(state, id)
					if not bool(mgate.ok):
						code = StringName(mgate.get("code", &"npc.marry_romance"))
				elif verb == "divorce":
					if not CampNpcs.Romance.is_spouse(state, id):
						code = &"npc.divorce_not_spouse"
				elif verb == "spouse_gift":
					var sgate := CampNpcs.Romance.can_claim_spouse_gift(state, id, cur_day)
					if not bool(sgate.ok):
						code = StringName(sgate.get("code", &"npc.spouse_gift_used"))
				elif verb == "festival":
					var row := CampNpcs.entry_row(state, id)
					var occ_id := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
					if occ_id.is_empty():
						occ_id = String(model._camp_hub_context().get("occasion_id", ""))
					if occ_id.is_empty() or not CampNpcs.Festivals.is_known_festival(occ_id):
						code = &"npc.festival_inactive"
					elif int(row.get("festival_day", 0)) == cur_day:
						code = &"npc.festival_used"
				elif verb == "stroll":
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.is_verb_unlocked("stroll", CampNpcs.bond_level_for(int(row.get("bond", 0)))):
						code = &"npc.stroll_bond"
					elif int(row.get("stroll_day", 0)) == cur_day:
						code = &"npc.stroll_used"
					elif tea_rem < 1:
						code = &"npc.tea_exhausted"
				elif verb == "birthday":
					var row := CampNpcs.entry_row(state, id)
					if not CampNpcs.Stories.is_birthday(id, cur_day):
						code = &"npc.birthday_inactive"
					elif int(row.get("birthday_day", 0)) == cur_day:
						code = &"npc.birthday_used"
				elif verb == "story":
					var row := CampNpcs.entry_row(state, id)
					var lvl := CampNpcs.bond_level_for(int(row.get("bond", 0)))
					if not CampNpcs.Stories.can_advance_story(state, id, lvl):
						code = &"npc.story_unavailable"
					elif raw_verb.contains(":"):
						var cstr := raw_verb.get_slice(":", 1)
						if not cstr.is_valid_int() or int(cstr) < 0 or int(cstr) > 2:
							code = &"npc.story_choice_invalid"
				else:
					code = &"npc.interaction_unsupported"
		"npc_welcome_ack":
			if not (int(id) in CampNpcs.UNLOCK_TIERS):
				code = &"npc.welcome_tier_invalid"
		"camp_festival_ritual":
			return CampOccasions.ritual(model, id, false)
	return {"ok": reason.is_empty() and code == &"", "reason": reason, "code": code, "args": args, "cost": 0, "gold_cost": 0}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	if action == "camp_festival_ritual":
		var settled := CampOccasions.ritual(model, id, true)
		if settled.ok:
			model._check_achievements()
		return settled
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"npc_interact":
			var interact_out: Dictionary = NeighborInteraction.apply(model, id, option if not option.is_empty() else "talk")
			result.merge(interact_out, true)
		"npc_welcome_ack":
			CampNpcs.ack_welcome_tier(model.state, int(id))
			result.ok = true
			model.notify_changed()
	if not result.ok:
		result["code"] = &"action.state_changed"
		result["args"] = []
	else:
		model._check_achievements()
	return result
