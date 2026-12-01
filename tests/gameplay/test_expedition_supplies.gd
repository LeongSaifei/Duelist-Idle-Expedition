extends RefCounted
## 四种功能物品的入口、真实消耗点、战斗救援、节庆记录与存档兼容回归。

const Model = preload("res://scripts/models/game_model.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Provider = preload("res://scripts/models/expedition_provider.gd")
const Supplies = preload("res://scripts/models/expedition_supplies.gd")
const Feast = preload("res://scripts/models/expedition_feast.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const ItemEffects = preload("res://scripts/contracts/item_effects.gd")
const ItemIcons = preload("res://scripts/views/shared/item_icons.gd")


func run(check: Callable) -> void:
	_test_registration(check)
	_test_scout(check)
	_test_medkit(check)
	_test_order(check)
	_test_feast(check)
	_test_saves(check)


func _test_registration(check: Callable) -> void:
	var valid := true
	for item_id: String in Supplies.SUPPLY_IDS:
		var item := BagShop.item_def(item_id)
		var spec := ItemEffects.spec(String(item.get("use_kind", "")))
		valid = valid and String(item.get("category", "")) == "supplies"
		valid = valid and not bool(item.get("staple", true))
		valid = valid and int(item.get("buy_base", 0)) > 0 and int(item.get("sell_base", 0)) > 0
		valid = valid and String(spec.get("handler", "")) == "supply"
		valid = valid and ItemIcons.has_icon("items/expedition_supplies/" + item_id)
	check.call(valid, "expedition supplies: four items share registered supply handlers, prices and pixel icon slices")


func _test_scout(check: Callable) -> void:
	var model := Model.new()
	var stage_id := Expedition.stage_id_at(0)
	BagShop.add_item(model.state, Supplies.SCOUT, 2)
	var prepared: Dictionary = model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id)
	var snap_prepared := Supplies.preparation_snapshot(model, 0, stage_id)
	check.call(bool(prepared.get("ok", false)) and BagShop.item_qty(model.state, Supplies.SCOUT) == 2
		and bool(snap_prepared.scout) and not bool(snap_prepared.scouted) and (snap_prepared.scout_waves as Array).is_empty(),
		"expedition supplies: scout preparation reserves without consuming inventory or leaking waves before battle")
	var preview: Array = Supplies.scout_preview(stage_id)
	var template := Expedition.template_of(0)
	var matches := preview.size() == (template.get("waves", []) as Array).size()
	if matches and not preview.is_empty():
		var expected := 0
		for enemy: Dictionary in template.waves[0].get("enemies", []):
			expected += 1
		var actual := 0
		for group: Dictionary in preview[0].get("enemies", []):
			actual += int(group.get("quantity", 0))
		matches = actual == expected and actual > 0
	check.call(matches, "expedition supplies: scout preview and battle setup read the same stage template")
	var provider := Provider.new(model)
	provider.request_stage(stage_id)
	var cancelled: Dictionary = model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id + ":cancel")
	check.call(bool(cancelled.get("ok", false)) and BagShop.item_qty(model.state, Supplies.SCOUT) == 2
		and not bool(Supplies.preparation_snapshot(model, 0, stage_id).scout),
		"expedition supplies: cancelling scout keeps the item")
	model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id)
	provider.request_stage(Expedition.stage_id_at(1))
	check.call(BagShop.item_qty(model.state, Supplies.SCOUT) == 2
		and not bool(Supplies.preparation_snapshot(model, 0, Expedition.stage_id_at(1)).scout),
		"expedition supplies: changing stage clears preparation without consuming inventory")
	model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id)
	provider.request_stage(stage_id)
	var original_party: Array = model.state.party.duplicate()
	model.state.party = []
	provider.request_start()
	check.call(not provider.run.active() and BagShop.item_qty(model.state, Supplies.SCOUT) == 2
		and bool(Supplies.preparation_snapshot(model, 0, stage_id).scout),
		"expedition supplies: rejected battle start does not consume scout")
	model.state.party = original_party
	provider.request_start()
	var after_start: Dictionary = provider.preparation().get("supplies", {})
	check.call(provider.run.active() and BagShop.item_qty(model.state, Supplies.SCOUT) == 1
		and not bool(after_start.get("scout", false)) and bool(after_start.get("scouted", false))
		and not (after_start.get("scout_waves", []) as Array).is_empty(),
		"expedition supplies: successful run.begin consumes one scout and reveals stage deployment")
	provider.abort_run()
	# Single remaining feather cannot be simultaneously reserved by both teams
	var team0_prep: Dictionary = model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id)
	var team1_blocked: Dictionary = model.execute("bag_use", Supplies.SCOUT + "@1:" + stage_id)
	check.call(bool(team0_prep.get("ok", false)) and not bool(team1_blocked.get("ok", true)),
		"expedition supplies: single owned supply cannot be reserved by two teams simultaneously")
	model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id + ":cancel")
	var team1_ok: Dictionary = model.execute("bag_use", Supplies.SCOUT + "@1:" + stage_id)
	check.call(bool(team1_ok.get("ok", false)),
		"expedition supplies: cancelling team 0 releases reservation for team 1")


func _test_medkit(check: Callable) -> void:
	var model := Model.new()
	var stage_id := Expedition.stage_id_at(0)
	BagShop.add_item(model.state, Supplies.MEDKIT, 1)
	model.execute("bag_use", Supplies.MEDKIT + "@0:" + stage_id)
	var blocked := BagShop.can_sell_item_qty(model.state, Supplies.MEDKIT, 1)
	check.call(not bool(blocked.get("ok", true)) and int(blocked.get("max_qty", -1)) == 0,
		"expedition supplies: prepared medkit cannot be consigned")
	var provider := Provider.new(model)
	provider.request_stage(stage_id)
	provider.request_start()
	var sim: RefCounted = provider.run._sim
	var first := _first_red(sim)
	var max_hp := float(first.max_hp)
	sim._apply_damage([_lethal(String(first.id), max_hp)], 0)
	provider.run._drain()
	var revived := provider.run.drain_revives()
	var rescue := Supplies.consume_medkit(model.state, 0, stage_id, revived)
	check.call(revived.size() == 1 and String(revived[0].get("unit_id", "")) == String(first.id)
		and is_equal_approx(float(first.hp), max_hp * 0.30) and not bool(first.dead)
		and String(rescue.get("unit_id", "")) == String(first.id)
		and BagShop.item_qty(model.state, Supplies.MEDKIT) == 0,
		"expedition supplies: first red fatal hit revives at 30 percent and consumes one medkit")
	provider.run._start_wave(1, 818)
	var second_sim: RefCounted = provider.run._sim
	var second := _first_red(second_sim)
	second_sim._apply_damage([_lethal(String(second.id), float(second.max_hp))], 0)
	provider.run._drain()
	check.call(provider.run.drain_revives().is_empty() and bool(second.dead),
		"expedition supplies: rescue stays used across waves and never resets")
	provider._settle({"result": "defeat", "defeat_reason": "wipe", "elapsed": 12.0, "wave": 1, "waves": 2})
	check.call(BagShop.item_qty(model.state, Supplies.MEDKIT) == 0
		and not bool(Supplies.preparation_snapshot(model, 0, stage_id).medkit),
		"expedition supplies: a triggered rescue is not refunded on defeat")

	var retreat_model := Model.new()
	BagShop.add_item(retreat_model.state, Supplies.MEDKIT, 1)
	retreat_model.execute("bag_use", Supplies.MEDKIT + "@0:" + stage_id)
	var retreat_provider := Provider.new(retreat_model)
	retreat_provider.request_stage(stage_id)
	retreat_provider.request_start()
	retreat_provider.abort_run()
	check.call(BagShop.item_qty(retreat_model.state, Supplies.MEDKIT) == 1
		and bool(Supplies.preparation_snapshot(retreat_model, 0, stage_id).medkit),
		"expedition supplies: retreat without a revive keeps the prepared medkit")
	var cancel: Dictionary = retreat_model.execute("bag_use", Supplies.MEDKIT + "@0:" + stage_id + ":cancel")
	check.call(bool(cancel.get("ok", false))
		and bool(BagShop.can_sell_item_qty(retreat_model.state, Supplies.MEDKIT, 1).ok),
		"expedition supplies: cancelling preparation releases the consignment reservation")


func _test_order(check: Callable) -> void:
	var model := Model.new()
	model.state.gold = 100000
	BagShop.add_item(model.state, Supplies.ORDER, 3)
	var ordered: Dictionary = model.execute("bag_use", Supplies.ORDER + "@supplies")
	check.call(bool(ordered.get("ok", false)) and BagShop.item_qty(model.state, Supplies.ORDER) == 3
		and String(Supplies.order_for(model.state).get("category", "")) == "supplies",
		"expedition supplies: ordering supplies does not consume the tag")
	var before := model.state.duplicate(true)
	BagShop.snapshot_shop(model)
	BagShop.purchase_quote(model.state, model.journey_day(), "shop_restock")
	check.call(model.state == before, "expedition supplies: shop snapshots and quotes never consume the live order")
	var offers := BagShop.ensure_daily_offers(model.state, model.journey_day())
	check.call(BagShop.item_qty(model.state, Supplies.ORDER) == 2 and Supplies.order_for(model.state).is_empty()
		and _ordered_offers(offers, "supplies"),
		"expedition supplies: actual shelf generation consumes one tag and orders two supply slots")
	model.execute("bag_use", Supplies.ORDER + "@gifts")
	model.execute("shop_restock", "")
	offers = model.state.shop.offers
	check.call(BagShop.item_qty(model.state, Supplies.ORDER) == 1 and _ordered_offers(offers, "gifts"),
		"expedition supplies: paid restock generates two gift slots and preserves material and curio slots")
	model.execute("bag_use", Supplies.ORDER + "@supplies")
	var cancel: Dictionary = model.execute("bag_use", Supplies.ORDER + "@cancel")
	check.call(bool(cancel.get("ok", false)) and BagShop.item_qty(model.state, Supplies.ORDER) == 1
		and Supplies.order_for(model.state).is_empty(),
		"expedition supplies: cancelling an ungenerated order does not consume the tag")


func _test_feast(check: Callable) -> void:
	var stage_id := Expedition.stage_id_at(0)
	var ordinary := Model.new()
	ordinary.state.game_seconds = 1200.0 + 400.0
	BagShop.add_item(ordinary.state, Supplies.BENTO, 1)
	var denied: Dictionary = ordinary.execute("bag_use", Supplies.BENTO + "@0:" + stage_id)
	check.call(not bool(denied.get("ok", true)) and BagShop.item_qty(ordinary.state, Supplies.BENTO) == 1,
		"expedition supplies: bento cannot be prepared outside a festival")

	var model := Model.new()
	model.state.game_seconds = 14.0 * 1200.0 + 400.0
	BagShop.add_item(model.state, Supplies.BENTO, 2)
	var prepared: Dictionary = model.execute("bag_use", Supplies.BENTO + "@0:" + stage_id)
	var bonds_before: Dictionary = model.state.npc_bonds.duplicate(true)
	var ritual_before: Variant = model.state.camp_hub.get("ritual_day", 0)
	var provider := Provider.new(model)
	provider.request_stage(stage_id)
	provider._settle({"result": "defeat", "defeat_reason": "wipe", "elapsed": 10.0, "wave": 0, "waves": 2})
	provider._settle({"result": "defeat", "defeat_reason": "timeout", "elapsed": 20.0, "wave": 0, "waves": 2})
	provider.request_start()
	provider.abort_run()
	check.call(bool(prepared.get("ok", false)) and BagShop.item_qty(model.state, Supplies.BENTO) == 2
		and String(Supplies.bento_occasion(model.state, 0, stage_id)) == "hanami",
		"expedition supplies: defeat, timeout and retreat do not consume the prepared bento")
	provider._settle({"result": "victory", "elapsed": 20.0, "wave": 1, "waves": 2})
	var feast: Dictionary = model.state.camp_hub.get("last_feast", {})
	var seq := int(model.state.camp_hub.get("feast_seq", 0))
	# 正常胜利会写远征邻里见闻；这两个字段不属于共宴，其余互动与情谊状态必须原样保留。
	var bonds_after: Dictionary = model.state.npc_bonds.duplicate(true)
	bonds_before.erase("news_day")
	bonds_before.erase("news_kind")
	bonds_after.erase("news_day")
	bonds_after.erase("news_kind")
	check.call(BagShop.item_qty(model.state, Supplies.BENTO) == 1 and seq == 1
		and String(feast.get("occasion_id", "")) == "hanami"
		and bonds_after == bonds_before and model.state.camp_hub.get("ritual_day", 0) == ritual_before,
		"expedition supplies: festival victory holds one feast without bond or interaction rewards")
	model.execute("bag_use", Supplies.BENTO + "@0:" + stage_id)
	var repeated := Feast.settle(model, 0, stage_id)
	check.call(repeated.is_empty() and BagShop.item_qty(model.state, Supplies.BENTO) == 1
		and int(model.state.camp_hub.get("feast_seq", 0)) == seq,
		"expedition supplies: the same festival day cannot hold a second feast")
	model.state.game_seconds = 15.0 * 1200.0 + 400.0
	check.call(Feast.settle(model, 0, stage_id).is_empty()
		and BagShop.item_qty(model.state, Supplies.BENTO) == 1,
		"expedition supplies: changed or ended festivities leave the bento unconsumed")


func _test_saves(check: Callable) -> void:
	var model := Model.new()
	var stage_id := Expedition.stage_id_at(0)
	BagShop.add_item(model.state, Supplies.SCOUT, 1)
	BagShop.add_item(model.state, Supplies.ORDER, 1)
	model.execute("bag_use", Supplies.SCOUT + "@0:" + stage_id)
	model.execute("bag_use", Supplies.ORDER + "@gifts")
	var exported := model.export_state()
	var validated := SaveStore.validate(exported)
	check.call(not validated.is_empty()
		and validated.inventory.expedition_prep == exported.inventory.expedition_prep
		and validated.shop.order == exported.shop.order,
		"expedition supplies: preparation and shop order survive save validation round-trip")
	var legacy := Data.starting_state(17)
	legacy.version = 12
	legacy.erase("inventory")
	legacy.erase("shop")
	legacy.erase("camp_hub")
	var migrated := SaveStore.validate(legacy)
	check.call(not migrated.is_empty() and migrated.inventory.expedition_prep == Supplies.default_preparations()
		and migrated.shop.order.is_empty() and (migrated.camp_hub.get("last_feast", {}) as Dictionary).is_empty(),
		"expedition supplies: legacy saves receive empty preparation, order and feast defaults")
	var bad_stage := exported.duplicate(true)
	bad_stage.inventory.expedition_prep[0].stage = "not_a_stage"
	var bad_order := exported.duplicate(true)
	bad_order.shop.order = {"category": "weapons"}
	var bad_feast := exported.duplicate(true)
	bad_feast.camp_hub.feast_seq = -1
	check.call(SaveStore.validate(bad_stage).is_empty() and SaveStore.validate(bad_order).is_empty()
		and SaveStore.validate(bad_feast).is_empty(),
		"expedition supplies: save validation rejects invalid stage, order category and feast fields")


func _first_red(sim: RefCounted) -> Dictionary:
	for unit: Dictionary in sim._units:
		if String(unit.get("team", "")) == "red":
			return unit
	return {}


func _lethal(unit_id: String, hp: float) -> Dictionary:
	return {"source_id": "test", "target_id": unit_id, "amount": hp + 1.0,
		"position": Vector2.ZERO, "kind": "normal"}


func _ordered_offers(offers: Array, category: String) -> bool:
	if offers.size() != BagShop.DAILY_OFFER_COUNT:
		return false
	if String(offers[0].get("kind", "")) != "material" or String(BagShop.item_def(String(offers[3].get("target_id", ""))).get("category", "")) != "curios":
		return false
	for index in [1, 2]:
		if String(offers[index].get("kind", "")) != "item":
			return false
		if String(BagShop.item_def(String(offers[index].get("target_id", ""))).get("category", "")) != category:
			return false
	return true
