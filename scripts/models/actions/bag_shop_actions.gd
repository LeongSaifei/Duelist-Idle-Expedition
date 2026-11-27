class_name BagShopActions
extends RefCounted
## Domain ActionRegistry handlers for Bag inventory, Yorozuya Shop, and Caravan trading actions.

const Data = preload("res://scripts/models/game_data.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")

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
	var gold_cost := 0
	match action:
		"camp_caravan_buy":
			var h_ctx: Dictionary = model._camp_hub_context()
			var h_day := int(h_ctx.day)
			if not CampHub.is_caravan_active(h_ctx):
				reason = CopyCatalog.FEEDBACK["no_caravan_today"]
			else:
				var c_offer := CampHub.find_caravan_offer(state, h_day, true, id)
				if c_offer.is_empty():
					reason = "找不到这项行商货品"
				elif bool(c_offer.get("bought", false)):
					reason = "今日此项特惠已售罄"
				else:
					var cb: Dictionary = c_offer.get("cost", {})
					var rb: Dictionary = c_offer.get("reward", {})
					gold_cost = int(cb.get("gold", 0))
					var mc := {}
					for k in cb:
						if String(k) != "gold" and int(cb[k]) > 0:
							mc[String(k)] = int(cb[k])
					if int(rb.get("metals", 0)) > 0 and int(state.metals) + int(rb.metals) > Data.METAL_CAP:
						reason = "秘银库存已满，腾出空间后再购"
					elif not String(rb.get("oil_id", "")).is_empty() and int(ForgeWorkshop.ensure_state(state).oils.get(String(rb.oil_id), 0)) + int(rb.get("oil_qty", 1)) > ForgeWorkshop.OIL_STOCK_CAP:
						reason = "药油库存已满"
					else:
						reason = model._missing_workshop_resources(gold_cost, mc)
		"bag_equip_keepsake":
			if not CampNpcs.Keepsakes.is_known(id):
				reason = "找不到这件挚友信物"
			elif not CampNpcs.Keepsakes.is_owned(state, id):
				reason = CopyCatalog.FEEDBACK["keepsake_missing"]
			elif not CampNpcs.Keepsakes.is_equipped(state, id) and CampNpcs.Keepsakes.equipped_ids(state).size() >= CampNpcs.Keepsakes.MAX_EQUIPPED:
				reason = "随身佩带已满 %d 件，请先卸下一件" % CampNpcs.Keepsakes.MAX_EQUIPPED
		"bag_display_curio":
			if not BagShop.is_curio_id(id):
				reason = CopyCatalog.FEEDBACK["curio_only_display"]
			elif BagShop.item_qty(state, id) <= 0:
				reason = "行囊中尚未持有此件珍玩"
			elif not BagShop.is_curio_displayed(state, id) and BagShop.displayed_curio_ids(state).size() >= BagShop.MAX_DISPLAYED_CURIOS:
				reason = "床之间已陈设满 %d 件，请先取下一件" % BagShop.MAX_DISPLAYED_CURIOS
		"bag_toggle_lock":
			if not BagShop.is_known_item(id) or BagShop.item_qty(state, id) <= 0:
				reason = "行囊中找不到此件器物"
		"bag_mark_seen":
			pass
		"bag_use":
			var def := BagShop.item_def(id)
			if def.is_empty():
				reason = "找不到这件行囊物品"
			elif BagShop.item_qty(state, id) <= 0:
				reason = CopyCatalog.FEEDBACK["item_missing"]
			elif String(def.use_kind) == "curio":
				reason = CopyCatalog.FEEDBACK["curio_use_hint"]
			elif String(def.use_kind) == "charm_fortune":
				if int((BagShop.ensure_inventory(state).charms as Dictionary).get("fortune_wins", 0)) >= BagShop.MAX_CHARM_WINS:
					reason = CopyCatalog.FEEDBACK["fortune_cap_fmt"] % BagShop.MAX_CHARM_WINS
			elif String(def.use_kind) == "charm_edict":
				if int((BagShop.ensure_inventory(state).charms as Dictionary).get("edict_wins", 0)) >= BagShop.MAX_CHARM_WINS:
					reason = "寻珍军令悬令次数已达上限（%d 场）" % BagShop.MAX_CHARM_WINS
			elif String(def.use_kind) == "charm_drum":
				if int((BagShop.ensure_inventory(state).charms as Dictionary).get("drum_wins", 0)) >= BagShop.MAX_CHARM_WINS:
					reason = "军阵鼓令余次已达上限（%d 场）" % BagShop.MAX_CHARM_WINS
			elif String(def.use_kind) == "temper_forge":
				if int((BagShop.ensure_inventory(state).charms as Dictionary).get("temper_ready", 0)) >= BagShop.MAX_TEMPER_STACK:
					reason = "淬锋玉砂已叠满上限（%d 次）" % BagShop.MAX_TEMPER_STACK
			elif String(def.use_kind) == "recruit_lobby":
				if model.lobby().is_empty():
					reason = "大厅已无空余待招募席位"
			elif String(def.use_kind) == "reroll_hero":
				if model.member_by_id(option).is_empty():
					reason = "请先选择一位已招募成员"
				elif model.member_expedition_locked(option):
					reason = CopyCatalog.FEEDBACK["reroll_busy"]
			elif String(def.use_kind) == "gift_npc":
				var npc := CampNpcs.npc_of(option)
				if npc.is_empty():
					reason = "请选择一位营地邻里"
				elif not CampNpcs.is_unlocked(option, int(state.camp)):
					reason = "营地扩建至 Lv.%d 后结识此邻里" % int(npc.unlock_camp)
		"shop_buy_daily":
			var s_idx := int(id) if id.is_valid_int() else -1
			var offers := BagShop.ensure_daily_offers(state, model.journey_day())
			if s_idx < 0 or s_idx >= offers.size():
				reason = "找不到这项今日特惠"
			else:
				var row: Dictionary = offers[s_idx]
				gold_cost = BagShop.buy_price_of(state, int(row.base_price), int(row.discount_pct))
				if int(row.bought) >= int(row.stock):
					reason = "今日已售罄"
				elif int(state.gold) < gold_cost:
					reason = "还差 %d 金币" % (gold_cost - int(state.gold))
		"shop_buy_staple":
			var def := BagShop.item_def(id)
			var qty := clampi(int(option) if option.is_valid_int() else 1, 1, 10)
			if def.is_empty() or not bool(def.get("staple", false)):
				reason = "找不到这项常备商品"
			elif int(state.camp) < int(def.camp):
				reason = "营火 Lv.%d 进货" % int(def.camp)
			elif BagShop.item_qty(state, id) + qty > BagShop.MAX_STACK:
				reason = "行囊堆叠已满"
			else:
				gold_cost = BagShop.item_buy_price(state, id, 0) * qty
				if int(state.gold) < gold_cost:
					reason = "还差 %d 金币" % (gold_cost - int(state.gold))
		"shop_restock":
			var sh := BagShop.ensure_shop(state)
			BagShop.ensure_daily_offers(state, model.journey_day())
			gold_cost = BagShop.restock_cost(state)
			if int(sh.get("restock_count", 0)) >= BagShop.MAX_DAILY_RESTOCKS:
				reason = "今日招货次数已满"
			elif int(state.gold) < gold_cost:
				reason = "还差 %d 金币" % (gold_cost - int(state.gold))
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
					reason = "库存不足"
		"shop_sell_inscription":
			var uid := int(id) if id.is_valid_int() else -1
			var ins := ForgeWorkshop.inscription_by_uid(state, uid)
			if ins.is_empty():
				reason = "找不到这枚刀铭"
			elif not String(ins.get("owner", "")).is_empty():
				reason = "请先从成员身上卸下刀铭再寄售"
		"shop_sell_curios_all":
			var has_dup := false
			for entry: Dictionary in BagShop.curio_defs():
				var cid := String(entry.id)
				if not BagShop.is_item_locked(state, cid) and BagShop.item_qty(state, cid) > 1:
					has_dup = true
					break
			if not has_dup:
				reason = "暂无冗余珍玩可批量售出"
	return {"ok": reason.is_empty(), "reason": reason, "cost": 0, "gold_cost": gold_cost}


static func execute(model: RefCounted, action: String, raw_id: String) -> Dictionary:
	var result := availability(model, action, raw_id)
	if not result.ok:
		return result
	var parts := raw_id.split("@")
	var id := String(parts[0])
	var option := String(parts[1]) if parts.size() > 1 else ""
	match action:
		"camp_caravan_buy":
			result.ok = model.camp_caravan_buy(id)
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
		result.reason = "状态已变化，请重试"
	else:
		model._check_achievements()
	return result
