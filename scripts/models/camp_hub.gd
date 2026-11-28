extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Pure Camp Hub rules & snapshot projector (zero scripts/views/ dependencies):
## 1. Almanac Caravan Market ("行商集市"): 3 deterministic limited-edition offers per market day
##    (discounted scarce material, favorable barter, ready-made oil or rare mithril curio).
## 2. Festival & Special Event Courtyard Rituals ("岁时礼仪"): 1 daily festive gift per camp day
##    (repeatable free visual replay after claiming).
## 3. Cross-system readouts: next caravan countdown, idle recruited heroes visiting courtyard,
##    and latest expedition spoils sequence for Storehouse handcart delivery celebration.

const Data = preload("res://scripts/models/game_data.gd")
const CalendarModel = preload("res://scripts/models/camp_calendar_model.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")

const SPECIALTY_MATS := ["iron", "hide", "dust", "ash", "amber"]
const CARAVAN_SLOTS := ["supply", "barter", "curio"]

## Festive / Special-event courtyard rituals (all 8 festivals + 3 non-caravan special events).
static var RITUAL_DEFS := {
	"new_year": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.new_year.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.new_year.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.new_year.flavor"),
		"gold_base": 45, "mat": "wood", "mat_amt": 12, "metals": 0, "seasonal_item": "sakura_mochi",
	},
	"hanami": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.hanami.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.hanami.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.hanami.flavor"),
		"gold_base": 40, "mat": "amber", "mat_amt": 3, "metals": 0, "seasonal_item": "sakura_branch_fan",
	},
	"tanabata": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.tanabata.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.tanabata.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.tanabata.flavor"),
		"gold_base": 35, "mat": "dust", "mat_amt": 3, "metals": 1, "seasonal_item": "furin_chime",
	},
	"summer_matsuri": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.summer_matsuri.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.summer_matsuri.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.summer_matsuri.flavor"),
		"gold_base": 50, "mat": "iron", "mat_amt": 3, "metals": 0, "seasonal_item": "firefly_lantern",
	},
	"mid_autumn": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.mid_autumn.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.mid_autumn.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.mid_autumn.flavor"),
		"gold_base": 40, "mat": "ash", "mat_amt": 3, "metals": 1, "seasonal_item": "osmanthus_sake",
	},
	"halloween": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.halloween.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.halloween.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.halloween.flavor"),
		"gold_base": 48, "mat": "hide", "mat_amt": 3, "metals": 0, "seasonal_item": "maple_comb",
	},
	"christmas": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.christmas.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.christmas.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.christmas.flavor"),
		"gold_base": 55, "mat": "amber", "mat_amt": 3, "metals": 0, "seasonal_item": "yuzu_brazier_pack",
	},
	"new_years_eve": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.new_years_eve.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.new_years_eve.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.new_years_eve.flavor"),
		"gold_base": 50, "mat": "wood", "mat_amt": 15, "metals": 1, "seasonal_item": "snow_crystal_jade",
	},
	"lantern_night": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.lantern_night.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.lantern_night.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.lantern_night.flavor"),
		"gold_base": 36, "mat": "dust", "mat_amt": 3, "metals": 1,
	},
	"bonfire_feast": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.bonfire_feast.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.bonfire_feast.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.bonfire_feast.flavor"),
		"gold_base": 45, "mat": "wood", "mat_amt": 16, "metals": 0,
	},
	"starlight_watch": {
		"title": GameText.camp_ui("camp_hub.ritual_defs.starlight_watch.title"), "verb": GameText.camp_ui("camp_hub.ritual_defs.starlight_watch.verb"), "flavor": GameText.camp_ui("camp_hub.ritual_defs.starlight_watch.flavor"),
		"gold_base": 35, "mat": "ash", "mat_amt": 3, "metals": 1,
	},
}


static func default_state() -> Dictionary:
	return {
		"caravan_day": 0,
		"caravan_bought": [],
		"ritual_day": 0,
		"ritual_id": "",
	}


static func ensure_state(state: Dictionary) -> Dictionary:
	if not (state.get("camp_hub") is Dictionary):
		state["camp_hub"] = default_state()
	var block: Dictionary = state["camp_hub"]
	if not block.has("caravan_day"):
		block["caravan_day"] = 0
	if not (block.get("caravan_bought") is Array):
		block["caravan_bought"] = []
	if not block.has("ritual_day"):
		block["ritual_day"] = 0
	if not (block.get("ritual_id") is String):
		block["ritual_id"] = ""
	return block


static func _day_hash(day_num: int, seed_val: int, salt: int) -> int:
	var h := int(day_num) * 2654435761 + int(seed_val) * 374761393 + salt * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return abs(h ^ (h >> 16))


static func resolve_calendar_context(day_num: int, override_ctx: Dictionary = {}) -> Dictionary:
	var d := maxi(1, day_num)
	if not override_ctx.is_empty():
		var oc_id := String(override_ctx.get("occasion_id", ""))
		var oc_name := String(override_ctx.get("occasion_name", ""))
		var oc_kind := String(override_ctx.get("occasion_kind", ""))
		var bl: Dictionary = override_ctx.get("blessing", {}) if override_ctx.get("blessing") is Dictionary else {}
		var ev_id := String(override_ctx.get("special_event_id", oc_id if oc_kind == "event" else ""))
		var fest_id := String(override_ctx.get("festival_id", oc_id if oc_kind == "festival" else ""))
		return {
			"day": maxi(1, int(override_ctx.get("day", d))),
			"festival_id": fest_id,
			"special_event_id": ev_id,
			"occasion_id": oc_id if not oc_id.is_empty() else (fest_id if not fest_id.is_empty() else ev_id),
			"occasion_name": oc_name,
			"occasion_kind": oc_kind,
			"blessing_title": String(bl.get("title", override_ctx.get("blessing_title", ""))),
			"blessing_short": String(bl.get("short", override_ctx.get("blessing_short", ""))),
		}
	var fest := CalendarModel.camp_festival_at(d)
	var ev := CalendarModel.camp_special_event_at(d)
	var oc_id := ""
	var oc_name := ""
	var oc_kind := ""
	var bl := {}
	if not fest.is_empty():
		oc_id = String(fest.get("id", ""))
		oc_name = String(fest.get("name", ""))
		oc_kind = "festival"
		bl = fest.get("blessing", {})
	elif not ev.is_empty():
		oc_id = String(ev.get("id", ""))
		oc_name = String(ev.get("name", ""))
		oc_kind = "event"
		bl = ev.get("blessing", {})
	return {
		"day": d,
		"festival_id": String(fest.get("id", "")),
		"special_event_id": String(ev.get("id", "")),
		"occasion_id": oc_id,
		"occasion_name": oc_name,
		"occasion_kind": oc_kind,
		"blessing_title": String(bl.get("title", "")),
		"blessing_short": String(bl.get("short", "")),
	}


static func is_caravan_active(ctx: Dictionary) -> bool:
	return String(ctx.get("special_event_id", "")) == "caravan_market" or String(ctx.get("occasion_id", "")) == "caravan_market"


static func days_until_next_caravan(day_num: int, active_now := false) -> int:
	if active_now:
		return 0
	var start_d := maxi(1, day_num)
	for offset in range(1, CalendarModel.DAYS_PER_YEAR + 1):
		var ev := CalendarModel.camp_special_event_at(start_d + offset)
		if String(ev.get("id", "")) == "caravan_market":
			return offset
	return 30


static func _bought_ids_for_day(state: Dictionary, day_num: int) -> Array[String]:
	var block := ensure_state(state)
	var out: Array[String] = []
	if int(block.get("caravan_day", 0)) != day_num:
		return out
	for raw_id in block.get("caravan_bought", []):
		var s := String(raw_id)
		if not s.is_empty() and not out.has(s):
			out.append(s)
	return out


static func _format_bundle(bundle: Dictionary) -> String:
	var parts: Array[String] = []
	if int(bundle.get("gold", 0)) > 0:
		parts.append(GameText.camp_ui("camp_resources.workshop_shortfall") % int(bundle.gold))
	if int(bundle.get("wood", 0)) > 0:
		parts.append(GameText.camp_ui("camp_hub.format_bundle") % int(bundle.wood))
	for mk: String in SPECIALTY_MATS:
		if int(bundle.get(mk, 0)) > 0:
			parts.append("%s %d" % [Data.material_name(mk), int(bundle[mk])])
	if int(bundle.get("metals", 0)) > 0:
		parts.append(GameText.camp_ui("camp_hub.format_bundle_2") % int(bundle.metals))
	var oil_id := String(bundle.get("oil_id", ""))
	if not oil_id.is_empty() and int(bundle.get("oil_qty", 0)) > 0:
		var odef := ForgeWorkshop.oil_def(oil_id)
		parts.append("%s ×%d" % [String(odef.get("name", oil_id)), int(bundle.oil_qty)])
	var item_id := String(bundle.get("item_id", ""))
	if not item_id.is_empty() and int(bundle.get("item_qty", 0)) > 0:
		var idef := BagShop.item_def(item_id)
		parts.append("%s ×%d" % [String(idef.get("name", item_id)), int(bundle.item_qty)])
	return CopyFormat.join_meta(parts)


static func caravan_offers(state: Dictionary, day_num: int, active: bool) -> Array[Dictionary]:
	if not active:
		return []
	var camp := maxi(1, int(state.get("camp", 1)))
	var seed_val := int(state.get("seed", 0))
	var bought := _bought_ids_for_day(state, day_num)
	var h1 := _day_hash(day_num, seed_val, 11)
	var h2 := _day_hash(day_num, seed_val, 23)
	var h3 := _day_hash(day_num, seed_val, 37)

	# 1. 折价直购：确定性选一种稀缺职业料（偏好旅团已涉足或按日轮换）
	var supply_mat: String = SPECIALTY_MATS[h1 % SPECIALTY_MATS.size()]
	var supply_qty := clampi(4 + int(camp / 4), 4, 14)
	var supply_gold := maxi(28, supply_qty * 8)

	# 2. 优率易货：富余木材或常见料直换另一种职业料（优于常态熔炉汇率）
	var barter_to: String = SPECIALTY_MATS[(h1 + 1 + (h2 % 4)) % SPECIALTY_MATS.size()]
	var use_wood := (h2 % 2) == 0
	var barter_from: String = "wood" if use_wood else String(SPECIALTY_MATS[(h1 + 2 + (h2 % 3)) % SPECIALTY_MATS.size()])
	if barter_from == barter_to:
		barter_from = "wood"
	var barter_out_qty := clampi(3 + int(camp / 5), 3, 10)
	var barter_in_qty := barter_out_qty * 4 if barter_from == "wood" else maxi(2, int(ceil(float(barter_out_qty) * 1.25)))

	# 3. 珍品礼盒：成瓶战备油膏或单枚秘银礼盒（按营火与日期确定性切换）
	var curio_is_metal := (h3 % 3 == 0) and camp >= 2
	var curio_title := ""
	var curio_sub := ""
	var curio_cost := {}
	var curio_reward := {}
	if curio_is_metal:
		curio_title = GameText.camp_ui("camp_hub.caravan_offers.curio_title")
		curio_sub = GameText.camp_ui("camp_hub.caravan_offers.curio_sub")
		curio_cost = {"gold": 95 + camp * 10, "wood": 18 + camp * 2}
		curio_reward = {"metals": 1}
	else:
		var unlocked_oils: Array[Dictionary] = []
		for odef in ForgeWorkshop.OILS:
			if camp >= int(odef.get("camp", 1)):
				unlocked_oils.append(odef)
		if unlocked_oils.is_empty():
			unlocked_oils.append(ForgeWorkshop.OILS[0])
		var chosen_oil: Dictionary = unlocked_oils[h3 % unlocked_oils.size()]
		var oid := String(chosen_oil.get("id", "whetstone"))
		curio_title = GameText.camp_ui("camp_hub.caravan_offers.curio_title_2") % String(chosen_oil.get("name", GameText.camp_ui("camp_hub.caravan_offers.curio_title_3")))
		curio_sub = GameText.camp_ui("camp_hub.caravan_offers.curio_sub_2") % String(chosen_oil.get("subtitle", GameText.camp_ui("camp_hub.caravan_offers.curio_sub_3")))
		curio_cost = {"gold": maxi(36, int(round(float(chosen_oil.get("gold", 40)) * 1.15)))}
		curio_reward = {"oil_id": oid, "oil_qty": 1}

	var specs: Array[Dictionary] = [
		{
			"id": "supply",
			"slot": 0,
			"title": GameText.camp_ui("camp_hub.caravan_offers.title") % Data.material_name(supply_mat),
			"subtitle": GameText.camp_ui("camp_hub.caravan_offers.subtitle"),
			"cost": {"gold": supply_gold},
			"reward": {supply_mat: supply_qty},
		},
		{
			"id": "barter",
			"slot": 1,
			"title": GameText.camp_ui("camp_hub.caravan_offers.title_2") % [Data.material_name(barter_from), Data.material_name(barter_to)],
			"subtitle": GameText.camp_ui("camp_hub.caravan_offers.subtitle_2"),
			"cost": {barter_from: barter_in_qty},
			"reward": {barter_to: barter_out_qty},
		},
		{
			"id": "curio",
			"slot": 2,
			"title": curio_title,
			"subtitle": curio_sub,
			"cost": curio_cost,
			"reward": curio_reward,
		},
	]
	var out: Array[Dictionary] = []
	for sp in specs:
		var oid_s := String(sp.id)
		sp["cost_text"] = _format_bundle(sp.cost)
		sp["reward_text"] = _format_bundle(sp.reward)
		sp["bought"] = bought.has(oid_s)
		out.append(sp)
	return out


static func find_caravan_offer(state: Dictionary, day_num: int, active: bool, offer_id: String) -> Dictionary:
	for item in caravan_offers(state, day_num, active):
		if String(item.get("id", "")) == offer_id:
			return item
	return {}


static func ritual_spec(occasion_id: String, camp_level: int) -> Dictionary:
	if not RITUAL_DEFS.has(occasion_id):
		return {}
	var def: Dictionary = RITUAL_DEFS[occasion_id]
	var camp := maxi(1, camp_level)
	var gold := int(def.gold_base) + camp * 6
	var mat := String(def.mat)
	var mat_amt := int(def.mat_amt) + (int(camp / 5) if mat != "wood" else camp * 2)
	var metals := int(def.metals)
	var reward := {"gold": gold, mat: mat_amt}
	if metals > 0:
		reward["metals"] = metals
	var s_item := String(def.get("seasonal_item", ""))
	if not s_item.is_empty() and BagShop.is_known_item(s_item):
		reward["item_id"] = s_item
		reward["item_qty"] = 1
	return {
		"id": occasion_id,
		"title": String(def.title),
		"verb": String(def.verb),
		"flavor": String(def.flavor),
		"reward": reward,
		"reward_text": _format_bundle(reward),
	}


static func ritual_claimed_today(state: Dictionary, day_num: int, occasion_id: String) -> bool:
	var block := ensure_state(state)
	return int(block.get("ritual_day", 0)) == day_num and String(block.get("ritual_id", "")) == occasion_id and not occasion_id.is_empty()


static func idle_courtyard_heroes(model: RefCounted, day_num: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if model == null:
		return out
	var state: Dictionary = model.state
	var candidates: Array[Dictionary] = []
	for member in state.get("roster", []):
		var mid := String(member.get("id", ""))
		if mid.is_empty():
			continue
		if model.has_method("member_expedition_locked") and model.member_expedition_locked(mid):
			continue
		var h: Dictionary = model.hero_of(mid)
		var visual := String(h.get("visual", ""))
		if visual.is_empty():
			continue
		candidates.append({
			"id": mid,
			"name": String(h.get("name", mid)),
			"job": String(h.get("job", "")),
			"visual_id": visual,
			"level": int(member.get("level", 1)),
		})
	if candidates.is_empty():
		return out
	var seed_val := int(state.get("seed", 0))
	var start_idx := _day_hash(day_num, seed_val, 71) % candidates.size()
	var count := mini(2, candidates.size())
	for i in range(count):
		out.append(candidates[(start_idx + i) % candidates.size()])
	return out


static func snapshot(model: RefCounted, override_ctx: Dictionary = {}, last_spoils_seq := 0, last_spoils := {}) -> Dictionary:
	var state: Dictionary = model.state
	var camp := maxi(1, int(state.get("camp", 1)))
	var ctx := resolve_calendar_context(model.journey_day(), override_ctx)
	var day_num := int(ctx.day)
	var oc_id := String(ctx.occasion_id)
	var oc_name := String(ctx.occasion_name)
	var oc_kind := String(ctx.occasion_kind)
	var caravan_on := is_caravan_active(ctx)
	var offers := caravan_offers(state, day_num, caravan_on)
	for offer in offers:
		offer["action"] = model.availability("camp_caravan_buy", String(offer.id))
	var r_spec := ritual_spec(oc_id, camp)
	var r_active := not r_spec.is_empty()
	var r_claimed := ritual_claimed_today(state, day_num, oc_id) if r_active else false
	var r_action: Dictionary = model.availability("camp_festival_ritual", oc_id) if r_active else {"ok": false, "reason": "", "cost": 0, "gold_cost": 0}
	return {
		"day": day_num,
		"occasion_id": oc_id,
		"occasion_name": oc_name,
		"occasion_kind": oc_kind,
		"blessing_title": String(ctx.blessing_title),
		"blessing_short": String(ctx.blessing_short),
		"caravan_active": caravan_on,
		"caravan_next_days": days_until_next_caravan(day_num, caravan_on),
		"caravan_offers": offers,
		"caravan_bought": _bought_ids_for_day(state, day_num),
		"ritual_active": r_active,
		"ritual_claimed": r_claimed,
		"ritual_id": oc_id if r_active else "",
		"ritual_title": String(r_spec.get("title", "")),
		"ritual_verb": String(r_spec.get("verb", "")),
		"ritual_flavor": String(r_spec.get("flavor", "")),
		"ritual_reward_text": String(r_spec.get("reward_text", "")),
		"ritual_action": r_action,
		"idle_heroes": idle_courtyard_heroes(model, day_num),
		"last_spoils_seq": last_spoils_seq,
		"last_spoils": last_spoils.duplicate(true) if last_spoils is Dictionary else {},
	}
