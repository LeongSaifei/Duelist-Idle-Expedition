extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Inventory item effects. The model is borrowed for one command, never retained.
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const Recruitment = preload("res://scripts/models/recruitment.gd")
const Data = preload("res://scripts/models/game_data.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")


static var CHARGE_EFFECTS := {
	"charm_fortune": {
		"field": "fortune_wins", "gain": BagShop.FORTUNE_CHARM_WINS, "limit": BagShop.MAX_CHARM_WINS,
		"full": CopyCatalog.FEEDBACK["fortune_cap_fmt"], "note": CopyCatalog.FEEDBACK["fortune_omamori_fmt"],
	},
	"charm_edict": {
		"field": "edict_wins", "gain": BagShop.EDICT_CHARM_WINS, "limit": BagShop.MAX_CHARM_WINS,
		"full": GameText.interface("bag_item_use.charge_effects.charm_edict.full"), "note": CopyCatalog.FEEDBACK["swift_edict_fmt"],
	},
	"charm_drum": {
		"field": "drum_wins", "gain": BagShop.DRUM_CHARM_WINS, "limit": BagShop.MAX_CHARM_WINS,
		"full": GameText.interface("bag_item_use.charge_effects.charm_drum.full"), "note": CopyCatalog.FEEDBACK["war_drum_used_fmt"],
	},
	"temper_forge": {
		"field": "temper_ready", "gain": 1, "limit": BagShop.MAX_TEMPER_STACK,
		"full": GameText.interface("bag_item_use.charge_effects.temper_forge.full"), "note": GameText.interface("bag_item_use.charge_effects.temper_forge.note"),
	},
}


static func charge_block_reason(charms: Dictionary, rule: Dictionary) -> String:
	if int(charms.get(rule.field, 0)) >= int(rule.limit):
		return String(rule.full) % int(rule.limit)
	return ""


static func _add_charges(state: Dictionary, item_id: String, rule: Dictionary) -> Dictionary:
	var charms: Dictionary = state.inventory.charms
	var reason := charge_block_reason(charms, rule)
	if not reason.is_empty():
		return {"ok": false, "reason": reason}
	BagShop.remove_item(state, item_id, 1)
	var charges := mini(int(rule.limit), int(charms.get(rule.field, 0)) + int(rule.gain))
	charms[rule.field] = charges
	return {"ok": true, "note": String(rule.note) % charges}


static func apply(model: RefCounted, item_id: String, target: String) -> Dictionary:
	var def := BagShop.item_def(item_id)
	if def.is_empty():
		return {"ok": false, "reason": GameText.interface("bag_item_use.apply.reason")}
	if BagShop.item_qty(model.state, item_id) <= 0:
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["item_missing"]}

	var result: Dictionary
	match String(def.use_kind):
		"open_wood":
			result = _open_wood(model, def, target)
		"open_mats":
			result = _open_materials(model, def, target)
		"camp_harvest", "seasonal_brew":
			result = _camp_harvest(model, def)
		"reroll_hero":
			result = _reroll_talent(model, item_id, target)
		"gift_npc":
			result = _gift_npc(model, def, target)
		"seasonal_hearth":
			result = _seasonal_hearth(model, def)
		"weather_pray":
			result = _weather_pray(model, item_id, target)
		"recruit_lobby":
			result = Recruitment.roll_batch(model, item_id)
		_:
			var rule: Dictionary = CHARGE_EFFECTS.get(def.use_kind, {})
			if rule.is_empty():
				return {"ok": false, "reason": CopyCatalog.FEEDBACK["item_not_usable"]}
			result = _add_charges(model.state, item_id, rule)
	if result.ok:
		var stats: Dictionary = model.state.inventory.stats
		stats.used_total = int(stats.get("used_total", 0)) + int(result.get("used", 1))
		result.erase("used")
		if def.use_kind == "gift_npc":
			model._check_achievements()
		model.message.emit(result.note)
		model.changed.emit()
	return result


static func _open_wood(model: RefCounted, def: Dictionary, target: String) -> Dictionary:
	var state: Dictionary = model.state
	var item_id := String(def.id)
	var batch := clampi(int(target) if target.is_valid_int() else 1, 1, BagShop.item_qty(state, item_id))
	var gain := BagShop.wood_bundle_amount(int(state.camp)) * batch
	BagShop.remove_item(state, item_id, batch)
	state.wood = int(state.wood) + gain
	model._ledger("in", "shop", 0, gain, GameText.interface("bag_item_use.open_wood") % [String(def.name), batch])
	var note := GameText.interface("bag_item_use.open_wood.note") % [String(def.name), batch, gain]
	return {"ok": true, "used": batch, "note": note}


static func _open_materials(model: RefCounted, def: Dictionary, target: String) -> Dictionary:
	var state: Dictionary = model.state
	var item_id := String(def.id)
	var batch := clampi(int(target) if target.is_valid_int() else 1, 1, BagShop.item_qty(state, item_id))
	var each := BagShop.MATERIAL_PACK_AMOUNT * batch
	BagShop.remove_item(state, item_id, batch)
	for mk: String in ["iron", "hide", "dust", "ash", "amber"]:
		model._add_material(mk, each)
	var note := GameText.interface("bag_item_use.open_materials.note") % [String(def.name), batch, each]
	return {"ok": true, "used": batch, "note": note}


static func _camp_harvest(model: RefCounted, def: Dictionary) -> Dictionary:
	var state: Dictionary = model.state
	BagShop.remove_item(state, String(def.id), 1)
	var is_brew := String(def.use_kind) == "seasonal_brew"
	var seconds := 1200.0 if is_brew else float(BagShop.SANDGLASS_SECONDS)
	var periods := int(floor(seconds / Data.CAMP_PERIOD))
	var camp := maxi(1, int(state.camp))
	var keepsake_bonuses := CampNpcs.Keepsakes.total_bonuses(state)
	var curio_bonuses: Dictionary = BagShop.curio_display_bonuses(state).bonuses
	var harvest_multiplier := 1.0 + float(keepsake_bonuses.get("sandglass_bonus", 0.0)) + float(curio_bonuses.get("sandglass_bonus", 0.0))
	var blessing := (CampNpcs.bond_blessing_mult(state) + float(keepsake_bonuses.get("camp_prod", 0.0)) + float(curio_bonuses.get("camp_prod", 0.0))) * harvest_multiplier
	var gold_gain := int(round(float(periods * Data.camp_gold(camp)) * blessing))
	var wood_gain := int(round(float(periods * Data.camp_wood(camp)) * blessing))
	state.gold = int(state.gold) + gold_gain
	state.wood = int(state.wood) + wood_gain
	var ledger_note := GameText.interface("bag_item_use.camp_harvest.ledger_note") if is_brew else GameText.interface("bag_item_use.camp_harvest.ledger_note_2")
	model._ledger("in", "camp", gold_gain, wood_gain, ledger_note)
	if is_brew:
		var charms: Dictionary = state.inventory.charms
		var f_before := int(charms.get("fortune_wins", 0))
		charms["fortune_wins"] = mini(BagShop.MAX_CHARM_WINS, f_before + 2)
		var f_added := int(charms.fortune_wins) - f_before
		var charm_note := (GameText.interface("bag_item_use.camp_harvest.charm_note") % f_added) if f_added > 0 else ""
		var brew_note := GameText.interface("bag_item_use.camp_harvest.brew_note") % [String(def.name), gold_gain, wood_gain, charm_note]
		return {"ok": true, "note": brew_note}

	var mat_ticks := int(floor(float(periods) / float(Data.MATERIAL_EVERY_N_CAMP_TICKS)))
	var mat_mult := ForgeWorkshop.specialty_material_mult(state) * (1.0 + float(keepsake_bonuses.get("mat_prod", 0.0)) + float(curio_bonuses.get("mat_prod", 0.0))) * harvest_multiplier
	var m_parts: Array[String] = []
	var lines: Dictionary = Data.material_lines(state.roster, camp)
	for mid in lines:
		if String(mid) == "wood":
			continue
		var inc := int(lines[mid])
		if inc > 0 and mat_ticks > 0:
			var m_amt := maxi(1, int(round(float(inc * mat_ticks) * mat_mult)))
			model._add_material(String(mid), m_amt)
			m_parts.append("%s +%d" % [Data.material_name(String(mid)), m_amt])
	var tail := (CopyFormat.META_SPACE + "、".join(m_parts)) if not m_parts.is_empty() else ""
	var note := GameText.interface("bag_item_use.camp_harvest.note") % [gold_gain, wood_gain, tail]
	return {"ok": true, "note": note}


static func _reroll_talent(model: RefCounted, item_id: String, target: String) -> Dictionary:
	var state: Dictionary = model.state
	var member: Dictionary = model.member_by_id(target)
	if member.is_empty():
		return {"ok": false, "reason": GameText.interface("bag_item_use.reroll_talent.reason")}
	if model.member_expedition_locked(target):
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["reroll_busy"]}
	BagShop.remove_item(state, item_id, 1)
	var entry: Dictionary = model.talent_of(target)
	var attempt := int(entry.get("attempt", 0)) + 1
	var rolled := Recruitment.roll_talent(state, target, attempt, int(state.camp))
	entry["attempt"] = attempt
	entry["hp"] = float(rolled.hp)
	entry["atk"] = float(rolled.atk)
	entry["spd"] = float(rolled.spd)
	member["talent"] = {"hp": float(rolled.hp), "atk": float(rolled.atk), "spd": float(rolled.spd)}
	var hname := String(model.hero_of(target).get("name", target))
	var note := GameText.interface("bag_item_use.reroll_talent.note") % [hname, float(rolled.hp), float(rolled.atk), float(rolled.spd)]
	return {"ok": true, "note": note}


static func _gift_npc(model: RefCounted, def: Dictionary, target: String) -> Dictionary:
	var state: Dictionary = model.state
	var item_id := String(def.id)
	var npc := CampNpcs.npc_of(target)
	if npc.is_empty():
		return {"ok": false, "reason": GameText.interface("bag_item_use.gift_npc.reason")}
	if not CampNpcs.is_unlocked(target, int(state.camp)):
		return {"ok": false, "reason": GameText.interface("bag_item_use.gift_npc.reason_2") % int(npc.unlock_camp)}
	BagShop.remove_item(state, item_id, 1)
	var row := CampNpcs.entry_row(state, target)
	row["met"] = true
	var gain := int(def.get("bond_gain", 30))
	var in_season_gift := false
	if int(def.get("artisan_bond_gain", 0)) > 0 and BagShop.is_artisan_npc(target):
		gain = int(def.artisan_bond_gain)
	elif int(def.get("season", -1)) >= 0 and int(def.get("season", -1)) == BagShop.current_season_for_state(state) and int(def.get("season_bond_gain", 0)) > 0:
		gain = int(def.season_bond_gain)
		in_season_gift = true
	var b_mult := 1.0 + float(CampNpcs.Keepsakes.total_bonuses(state).get("bond_gain", 0.0)) + float((BagShop.curio_display_bonuses(state).bonuses as Dictionary).get("bond_gain", 0.0))
	if b_mult > 1.001:
		gain = int(round(float(gain) * b_mult))
	var before_lv := CampNpcs.bond_level_for(int(row.get("bond", 0)))
	row["bond"] = mini(9999, int(row.get("bond", 0)) + gain)
	row["gifts"] = int(row.get("gifts", 0)) + 1
	CampNpcs.ensure_state(state).entries[target] = row
	var after_lv := CampNpcs.bond_level_for(int(row.bond))
	Codex.sync_from_progress(state, true)
	var ks_hint: String = CopyCatalog.FEEDBACK["gift_can_claim_keepsake"] if (after_lv >= CampNpcs.Keepsakes.REQUIRED_BOND_LEVEL and CampNpcs.Keepsakes.can_claim_for(state, target, after_lv)) else ""
	var lv_note := (GameText.interface("bag_item_use.gift_npc.lv_note") % [after_lv, CampNpcs.bond_title(after_lv), ks_hint]) if after_lv > before_lv else (GameText.interface("bag_item_use.gift_npc.lv_note_2") if in_season_gift else "")
	var note: String = CopyCatalog.FEEDBACK["gift_sent_fmt"] % [String(def.name), String(npc.name), lv_note]
	return {"ok": true, "note": note}


static func _seasonal_hearth(model: RefCounted, def: Dictionary) -> Dictionary:
	var state: Dictionary = model.state
	var item_id := String(def.id)
	BagShop.remove_item(state, item_id, 1)
	var camp := maxi(1, int(state.camp))
	var wood_gain := maxi(24, int(round(float(BagShop.wood_bundle_amount(camp)) * 0.5)))
	state.wood = int(state.wood) + wood_gain
	var mats := ["iron", "hide", "dust", "ash", "amber"]
	var m_idx := absi(int(state.get("seed", 0)) + int(state.inventory.stats.get("used_total", 0)) * 7 + model.journey_day()) % mats.size()
	var mat_a: String = mats[m_idx]
	var mat_b: String = mats[(m_idx + 2) % mats.size()]
	model._add_material(mat_a, 3)
	model._add_material(mat_b, 3)
	model._ledger("in", "camp", 0, wood_gain, GameText.interface("bag_item_use.seasonal_hearth"))
	var charms: Dictionary = state.inventory.charms
	var e_before := int(charms.get("edict_wins", 0))
	charms["edict_wins"] = mini(BagShop.MAX_CHARM_WINS, e_before + 2)
	var e_added := int(charms.edict_wins) - e_before
	var edict_note := (GameText.interface("bag_item_use.seasonal_hearth.edict_note") % e_added) if e_added > 0 else ""
	var note := GameText.interface("bag_item_use.seasonal_hearth.note") % [String(def.name), wood_gain, Data.material_name(mat_a), Data.material_name(mat_b), edict_note]
	return {"ok": true, "note": note}


static func _weather_pray(model: RefCounted, item_id: String, target: String) -> Dictionary:
	var state: Dictionary = model.state
	var weather_tag := "sunny"
	var batch := 1
	var have_w := BagShop.item_qty(state, item_id)
	if target.is_valid_int():
		batch = clampi(int(target), 1, have_w)
	elif target.contains(":"):
		weather_tag = target.get_slice(":", 0).strip_edges().to_lower()
		var b_str := target.get_slice(":", 1).strip_edges()
		batch = clampi(int(b_str) if b_str.is_valid_int() else 1, 1, have_w)
	elif not target.is_empty():
		weather_tag = target.strip_edges().to_lower()
	BagShop.remove_item(state, item_id, batch)
	var g_add := 0
	var w_add := 0
	var mat_grants := {}
	var w_label := GameText.interface("bag_item_use.weather_pray.w_label")
	if weather_tag in ["rain", "storm", "drizzle", "typhoon", "shower", "plum_rain"]:
		w_label = GameText.interface("bag_item_use.weather_pray.w_label_2")
		g_add = 14 * batch
		mat_grants = {"iron": 2 * batch, "ash": 2 * batch}
	elif weather_tag in ["snow", "fog", "frost", "blizzard", "sleet", "cold_snap", "mist"]:
		w_label = GameText.interface("bag_item_use.weather_pray.w_label_3")
		g_add = 16 * batch
		mat_grants = {"dust": 2 * batch, "amber": 2 * batch}
	else:
		w_label = GameText.interface("bag_item_use.weather_pray.w_label_4")
		g_add = 14 * batch
		w_add = 16 * batch
		mat_grants = {"hide": 2 * batch}
	state.gold = int(state.gold) + g_add
	if w_add > 0:
		state.wood = int(state.wood) + w_add
	var grant_parts: Array[String] = [GameText.interface("bag_item_use.weather_pray") % g_add]
	if w_add > 0:
		grant_parts.append(GameText.interface("bag_item_use.weather_pray_2") % w_add)
	for mk in mat_grants:
		var ma := int(mat_grants[mk])
		model._add_material(String(mk), ma)
		grant_parts.append("%s +%d" % [Data.material_name(String(mk)), ma])
	model._ledger("in", "camp", g_add, w_add, GameText.interface("bag_item_use.weather_pray_3") % [batch, w_label])
	var note := GameText.interface("bag_item_use.weather_pray.note") % [batch, w_label, CopyFormat.join_meta(grant_parts)]
	return {"ok": true, "used": batch, "note": note, "weather_label": w_label}
