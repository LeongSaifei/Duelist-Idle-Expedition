class_name BagShopActions
extends RefCounted
## Domain ActionRegistry handlers for Bag inventory, Yorozuya Shop, and Caravan trading actions.

const BagArrangement = preload("res://scripts/models/bag_arrangement.gd")
const BagItemUse = preload("res://scripts/models/bag_item_use.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampOccasions = preload("res://scripts/models/camp_occasion_transactions.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")

const Recruitment = preload("res://scripts/models/recruitment.gd")

const DOMAIN := &"bag_shop"
const ACTIONS: Array[String] = [
	"camp_caravan_buy",
	"bag_equip_keepsake",
	"bag_display_curio",
	"bag_toggle_lock",
	"bag_mark_seen",
	"bag_use",
	"shop_buy_daily",
	"shop_buy_staple",
	"shop_restock",
	"shop_sell_item",
	"shop_sell_material",
	"shop_sell_inscription",
	"shop_sell_curios_all",
]


static func register(registry: ActionRegistry) -> void:
	registry.register_actions(ACTIONS, Callable(BagShopActions, "availability"), Callable(BagShopActions, "execute"), DOMAIN)


static func availability(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	var state: Dictionary = model.state
	var reason := ""
	var code: StringName = &""
	var args := []
	var gold_cost := 0
	match action:
		"camp_caravan_buy":
			return CampOccasions.caravan(model, id, false)
		"bag_equip_keepsake":
			reason = String(BagArrangement.equip_keepsake(model, id, false).get("reason", ""))
		"bag_display_curio":
			reason = String(BagArrangement.display_curio(model, id, false).get("reason", ""))
		"bag_toggle_lock":
			reason = String(BagArrangement.toggle_lock(model, id, false).get("reason", ""))
		"bag_mark_seen":
			pass
		"bag_use":
			var def := BagShop.item_def(id)
			if def.is_empty():
				code = &"bag_shop.item_missing"
			elif BagShop.item_qty(state, id) <= 0:
				reason = CopyCatalog.FEEDBACK["item_missing"]
			elif String(def.use_kind) == "curio":
				reason = CopyCatalog.FEEDBACK["curio_use_hint"]
			elif BagItemUse.CHARGE_EFFECTS.has(def.use_kind):
				var charms: Dictionary = BagShop.ensure_inventory(state).charms
				reason = BagItemUse.charge_block_reason(charms, BagItemUse.CHARGE_EFFECTS[def.use_kind])
			elif String(def.use_kind) == "recruit_lobby":
				if not Recruitment.has_candidates(model):
					code = &"bag_shop.recruit_slots_full"
			elif String(def.use_kind) == "reroll_hero":
				if model.member_by_id(option).is_empty():
					code = &"bag_shop.member_required"
				elif model.member_expedition_locked(option):
					reason = CopyCatalog.FEEDBACK["reroll_busy"]
			elif String(def.use_kind) == "gift_npc":
				var npc := CampNpcs.npc_of(option)
				if npc.is_empty():
					code = &"bag_shop.neighbor_required"
				elif not CampNpcs.is_unlocked(option, int(state.camp)):
					code = &"bag_shop.neighbor_level"
					args = [int(npc.unlock_camp)]
		"shop_buy_daily":
			var s_idx := int(id) if id.is_valid_int() else -1
			var offers := BagShop.ensure_daily_offers(state, model.journey_day())
			if s_idx < 0 or s_idx >= offers.size():
				code = &"bag_shop.offer_missing"
			else:
				var row: Dictionary = offers[s_idx]
				gold_cost = BagShop.buy_price_of(state, int(row.base_price), int(row.discount_pct))
				if int(row.bought) >= int(row.stock):
					code = &"bag_shop.offer_sold_out"
				elif int(state.gold) < gold_cost:
					code = &"resource.gold_shortfall"
					args = [(gold_cost - int(state.gold))]
		"shop_buy_staple":
			var def := BagShop.item_def(id)
			var qty := clampi(int(option) if option.is_valid_int() else 1, 1, 10)
			if def.is_empty() or not bool(def.get("staple", false)):
				code = &"bag_shop.staple_missing"
			elif int(state.camp) < int(def.camp):
				code = &"bag_shop.staple_level"
				args = [int(def.camp)]
			elif BagShop.item_qty(state, id) + qty > BagShop.MAX_STACK:
				code = &"bag_shop.stack_full"
			else:
				gold_cost = BagShop.item_buy_price(state, id, 0) * qty
				if int(state.gold) < gold_cost:
					code = &"resource.gold_shortfall"
					args = [(gold_cost - int(state.gold))]
		"shop_restock":
			var sh := BagShop.ensure_shop(state)
			BagShop.ensure_daily_offers(state, model.journey_day())
			gold_cost = BagShop.restock_cost(state)
			if int(sh.get("restock_count", 0)) >= BagShop.MAX_DAILY_RESTOCKS:
				code = &"bag_shop.restock_limit"
			elif int(state.gold) < gold_cost:
				code = &"resource.gold_shortfall"
				args = [(gold_cost - int(state.gold))]
		"shop_sell_item":
			var sell_chk := BagShop.can_sell_item_qty(state, id, 1)
			if not bool(sell_chk.ok):
				reason = String(sell_chk.reason)
		"shop_sell_material":
			if not BagShop.MATERIAL_SELL_BASE.has(id):
				reason = CopyCatalog.FEEDBACK["material_unsellable"]
			else:
				var have: int = int(state.wood) if id == "wood" else model.material_amount(id)
				if have <= 0:
					code = &"bag_shop.stock_shortfall"
		"shop_sell_inscription":
			var uid := int(id) if id.is_valid_int() else -1
			var ins := ForgeWorkshop.inscription_by_uid(state, uid)
			if ins.is_empty():
				code = &"bag_shop.inscription_missing"
			elif not String(ins.get("owner", "")).is_empty():
				code = &"bag_shop.inscription_equipped"
		"shop_sell_curios_all":
			var has_dup := false
			for entry: Dictionary in BagShop.curio_defs():
				var cid := String(entry.id)
				if not BagShop.is_item_locked(state, cid) and BagShop.item_qty(state, cid) > 1:
					has_dup = true
					break
			if not has_dup:
				code = &"bag_shop.no_spare_curios"
	return {"ok": reason.is_empty() and code == &"", "reason": reason, "code": code, "args": args, "cost": 0, "gold_cost": gold_cost}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var id := String(parts[0])
	if action == "camp_caravan_buy":
		var settled := CampOccasions.caravan(model, id, true)
		if settled.ok:
			model._check_achievements()
		return settled
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"bag_equip_keepsake":
			var ks_out: Dictionary = model.bag_equip_keepsake(id)
			result.merge(ks_out, true)
		"bag_display_curio":
			var disp_out: Dictionary = model.bag_display_curio(id)
			result.merge(disp_out, true)
		"bag_toggle_lock":
			var lock_out: Dictionary = model.bag_toggle_lock(id)
			result.merge(lock_out, true)
		"bag_mark_seen":
			var seen_out: Dictionary = model.bag_mark_seen(id)
			result.merge(seen_out, true)
		"bag_use":
			var bag_out: Dictionary = model.bag_use(id, option)
			result.merge(bag_out, true)
		"shop_buy_daily":
			result.ok = model.shop_buy_daily(int(id))
		"shop_buy_staple":
			var qty := int(option) if option.is_valid_int() else 1
			result.ok = model.shop_buy_staple(id, qty)
		"shop_restock":
			result.ok = model.shop_restock()
		"shop_sell_item":
			var sqty := int(option) if option.is_valid_int() else 1
			result.ok = model.shop_sell_item(id, sqty)
		"shop_sell_material":
			var mqty := int(option) if option.is_valid_int() else 1
			result.ok = model.shop_sell_material(id, mqty)
		"shop_sell_inscription":
			result.ok = model.shop_sell_inscription(int(id))
		"shop_sell_curios_all":
			result.ok = model.shop_sell_curios_all()
	if not result.ok:
		result["code"] = &"action.state_changed"
		result["args"] = []
	else:
		model._check_achievements()
	return result
