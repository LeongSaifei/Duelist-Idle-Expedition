class_name GameSnapshotBuilder
extends RefCounted
## Pure read-only UI snapshot projection built from GameModel.
## Never mutates model.state; always returns a detached deep copy.

const Data = preload("res://scripts/models/game_data.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")


static func growth(member: Dictionary, field: String, mods := {}) -> Dictionary:
	var upgraded := member.duplicate(true)
	upgraded[field] += 1
	var before := Data.stats_precise(member, mods)
	var after := Data.stats_precise(upgraded, mods)
	return {
		"hp": snappedf(float(after.hp) - float(before.hp), 0.1),
		"atk": snappedf(float(after.atk) - float(before.atk), 0.1),
		"def": snappedf(float(after.def) - float(before.def), 0.1),
	}


static func gear_interval_growth(member: Dictionary, mods := {}) -> float:
	var upgraded := member.duplicate(true)
	upgraded.gear += 1
	return snappedf(float(Data.stats(member, mods).interval) - float(Data.stats(upgraded, mods).interval), 0.01)


static func build(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var members := {}
	var catalog: Array = []
	var camp := int(state.camp)
	var cap := Data.level_cap(camp)

	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		var hero: Dictionary = Data.slot_hero(state.get("slots", {}), id)
		if hero.is_empty():
			continue
		var archetype := String(hero.archetype)
		var member: Dictionary = model.member_by_id(id)
		var talent: Dictionary = model.talent_of(id)
		var talent_values := {
			"hp": float(talent.get("hp", 1.0)),
			"atk": float(talent.get("atk", 1.0)),
			"spd": float(talent.get("spd", 1.0)),
		}
		var display: Dictionary = member if not member.is_empty() else {
			"id": id, "archetype": archetype, "level": 1, "gear": 0,
			"broken": false, "awakened": false, "spec": "", "talent": talent_values,
		}
		var commands := {}
		for action in ["upgrade", "recruit", "party", "forge", "breakthrough", "awaken"]:
			commands[action] = model.availability(action, id)
		var party_offers: Array = [commands.party]
		for team in range(1, Data.EXPEDITION_TEAMS):
			party_offers.append(model.availability("party", "%s@%d" % [id, team]))
		var spec_choices: Array = []
		for entry in Data.specs_for(archetype):
			spec_choices.append({
				"id": String(entry.id),
				"name": String(entry.name),
				"desc": String(entry.desc),
				"ready": model.availability("spec", "%s@%s" % [id, entry.id]).ok,
			})
		var spec_id := String(display.get("spec", ""))
		var gate: Dictionary = Data.unlock_state(archetype, state.roster, camp)
		var mat_id := Data.forge_material(display)
		var talent_tiers := {}
		for talent_key in Data.TALENT_KEYS:
			talent_tiers[talent_key] = Data.talent_tier(float(talent.get(talent_key, 1.0)))
		catalog.append(hero)
		var member_mods: Dictionary = model.combat_mods_for(id, -1) if not member.is_empty() else {}
		var inscription_snap: Dictionary = ForgeWorkshop.member_inscription_snapshot(state, id, archetype) if not member.is_empty() else {}
		members[id] = {
			"hero": hero, "slot": id, "archetype": archetype,
			"member": member, "display_member": display,
			"owned": not member.is_empty(),
			"stats": Data.stats(display, member_mods),
			"actions": commands, "party_offers": party_offers,
			"level_cap": cap, "battle_class": StatMapper.battle_class(archetype),
			"talent": talent_values, "cost": Data.member_cost(display),
			"talent_tiers": talent_tiers, "talent_attempt": int(talent.get("attempt", 0)),
			"talent_locked": model.talent_locked(id),
			"talent_cost": 0 if model.talent_free_ready() else Data.TALENT_REFRESH_COST,
			"talent_refresh": model.availability("talent", id),
			"power": StatMapper.power(archetype, display, member_mods),
			"forge_mods": member_mods,
			"inscription": inscription_snap,
			"broken": bool(display.get("broken", false)),
			"awakened": bool(display.get("awakened", false)),
			"spec": spec_id,
			"spec_name": String(Data.spec_of(archetype, spec_id).get("name", "")),
			"spec_choices": spec_choices,
			"unlocked": bool(gate.ok),
			"unlock_text": String(gate.text),
			"unlock_hint": String(gate.hint),
			"material": mat_id,
			"material_name": Data.material_name(mat_id),
			"material_have": model.material_amount(mat_id),
			"level_at_limit": int(display.level) >= cap,
			"gear_at_limit": int(display.gear) >= Data.MAX_GEAR,
			"level_growth": growth(display, "level", member_mods),
			"gear_growth": growth(display, "gear", member_mods),
			"gear_interval_growth": gear_interval_growth(display, member_mods),
		}

	var metals := int(state.metals)
	var remaining := 0.0 if metals >= Data.METAL_CAP else maxf(0.0, float(Data.METAL_PERIOD) - float(state.metal_clock))
	var lines: Dictionary = Data.material_lines(state.roster, camp)
	var material_rows: Array = []
	for entry in Data.MATERIALS:
		var mat_id := String(entry.id)
		var amount: int = model.material_amount(mat_id)
		if not lines.has(mat_id) and amount <= 0:
			continue
		material_rows.append({
			"id": mat_id, "name": String(entry.name), "note": String(entry.note),
			"amount": amount, "income": int(lines.get(mat_id, 0)),
			"cycles": Data.MATERIAL_EVERY_N_CAMP_TICKS,
			"period": Data.CAMP_PERIOD * float(Data.MATERIAL_EVERY_N_CAMP_TICKS),
		})

	return {
		"created_at": int(state.created_at),
		"first_play_date": String(state.get("first_play_date", Data.date_string_from_unix(int(state.created_at)))),
		"game_seconds": float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)),
		"journey_day": model.journey_day(),
		"daily_logs": state.get("daily_logs", {}),
		"gold": int(state.gold), "wood": int(state.wood), "metals": metals,
		"party_cost": model.party_cost(), "party_budget": model.party_budget(),
		"camp_cap": model.camp_cap(), "camp_at_cap": model.camp_at_cap(),
		"camp_at_maximum": model.camp_at_maximum(),
		"camp_frontier": model.camp_frontier(),
		"progress": model.region_progress(), "progress_full": Data.PROGRESS_FULL,
		"followers": model.followers(), "duel_followers": Data.DUEL_FOLLOWERS,
		"duel_ready": model.duel_ready(), "talent_free": model.talent_free_ready(),
		"talent_gate": Data.next_talent_gate(camp),
		"lobby": model.lobby(), "lobby_cost": Data.LOBBY_REFRESH_COST,
		"lobby_free": model.talent_free_ready(), "lobby_refresh": model.availability("lobby"),
		"recruit_cost": model.effective_recruit_cost(),
		"recruit_base_cost": Data.recruit_cost(state.roster.size()),
		"recruit_discount": model.recruit_discount_rate(),
		"recruit_discount_title": String(model.climate_blessing.get("title", "")) if model.recruit_discount_rate() > 0.005 else "",
		"lobby_rolled": int(state.get("lobby_rolled", 0)),
		"run_seed": int(state.get("seed", 0)),
		"iron": model.material_amount("iron"),
		"metal_cap": Data.METAL_CAP, "metal_remaining": remaining,
		"party": model.party_of(0),
		"teams": model.teams_snapshot(),
		"party_limit": model.party_cap(), "party_limit_max": Data.PARTY_LIMIT,
		"party_next_camp": Data.next_tier_camp(camp, model.party_cap(), Data.PARTY_LIMIT, 4),
		"roster_limit": model.roster_cap(), "roster_limit_max": Data.ROSTER_LIMIT,
		"roster_next_camp": Data.next_tier_camp(camp, model.roster_cap(), Data.ROSTER_LIMIT, Data.ROSTER_STEP),
		"residence_slots_per_floor": Data.RESIDENCE_SLOTS_PER_FLOOR,
		"residence_floors_unlocked": Data.residence_unlocked_floors(camp),
		"residence_floors_max": Data.residence_max_floors(),
		"residence_next_floor_camp": Data.residence_next_floor_camp(camp),
		"job_limit": model.job_cap(), "job_limit_max": Data.JOB_LIMIT, "job_count": model.job_count(),
		"job_next_camp": Data.next_tier_camp(camp, model.job_cap(), Data.JOB_LIMIT, 4),
		"roster_count": state.roster.size(), "catalog": catalog,
		"members": members, "level_cap": cap, "level_cap_max": Data.MAX_LEVEL,
		"achievements": model.achievement_snapshot(),
		"codex": model.codex_snapshot(),
		"camp_npcs": CampNpcs.snapshot(state, camp, model.journey_day()),
		"camp_hub": CampHub.snapshot(model, model.camp_calendar_context, model._last_expedition_spoils_seq, model._last_expedition_spoils),
		"forge": ForgeWorkshop.snapshot(model),
		"bag": BagShop.snapshot_bag(model),
		"shop": BagShop.snapshot_shop(model),
		"economy": {
			"test_mode": model.ledger.test_mode,
			"summary": model.ledger.summary(model),
			"path": model.ledger.log_path(),
			"pollution": not EconomyLedger.detect_pollution(state).is_empty(),
		},
		"material_rows": material_rows,
		"expedition_enabled": Data.EXPEDITION_ENABLED,
		"camp": {
			"level": camp, "period": Data.CAMP_PERIOD,
			"gold_per_tick": Data.camp_gold(camp),
			"wood_per_tick": Data.camp_wood(camp),
			"next_gold_per_tick": Data.camp_gold(camp + 1),
			"next_wood_per_tick": Data.camp_wood(camp + 1),
			"gold_growth": Data.CAMP_GOLD_PER_LEVEL,
			"wood_growth": Data.CAMP_WOOD_PER_LEVEL,
			"upgrade_rate": Data.CAMP_UPGRADE_RATE,
			"next_level_cap": Data.level_cap(camp + 1),
			"upgrade": {
				"gold": Data.camp_upgrade_gold(camp),
				"wood": Data.camp_upgrade_wood(camp),
				"iron": Data.camp_upgrade_iron(camp),
			},
			"action": model.availability("camp"),
		},
	}.duplicate(true)
