extends RefCounted
## 锻造坊核心玩法、战斗映射、双队油膏消耗、源藏折扣、成就与 SaveStore v12 迁移测试。

const Data = preload("res://scripts/models/game_data.gd")
const CampResources = preload("res://scripts/models/camp/camp_resources.gd")
const Model = preload("res://scripts/models/game_model.gd")
const ForgeWorkshop = preload("res://scripts/models/workshop/forge_workshop.gd")
const StatMapper = preload("res://scripts/models/roster/stat_mapper.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const Provider = preload("res://scripts/models/expedition/expedition_provider.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")


func run(_tree: SceneTree, check: Callable) -> void:
	_test_unlocks_and_smelt(check)
	_test_bulk_smelt(check)
	_test_append(check)
	_test_smelt_timing_and_cancel(check)
	_test_temper_payment(check)
	_test_inscriptions_and_combat_mapping(check)
	_test_doctrines_and_genzo_discount(check)
	_test_oils_and_expedition_consumption(check)
	_test_spouse_decree_and_override_combat(check)
	_test_achievements_and_save_v12(check)


func _test_unlocks_and_smelt(check: Callable) -> void:
	var model := Model.new()
	model.state.gold = 500
	model.state.wood = 40
	model.state.materials["iron"] = 10

	# Lv.1: 熔炉与基础油膏开放；刀铭（Lv.2）与研造（Lv.3）锁定
	check.call(model.availability("forge_smelt", "wood@iron@1").ok, "forge: smelter is available at camp Lv.1")
	check.call(not model.availability("forge_craft_inscription", "ironwall").ok, "forge: inscriptions are gated until camp Lv.2")
	check.call(not model.availability("forge_research", "tempering").ok, "forge: doctrines are gated until camp Lv.3")
	check.call(model.availability("forge_brew_oil", "whetstone").ok, "forge: basic battle oil is available at camp Lv.1")
	check.call(not model.availability("forge_brew_oil", "windbalm").ok, "forge: advanced battle oil is gated until camp Lv.2")

	# 秘银严禁参与熔炉转料
	check.call(not model.availability("forge_smelt", "wood@metals@1").ok, "forge: smelter forbids transmuting into mithril")
	check.call(not model.availability("forge_smelt", "metals@iron@1").ok, "forge: smelter forbids transmuting from mithril")

	# 木材 → 尚未招募职业的专属料（如 dust），4:1 + 10 金币
	var dust_before := model.material_amount("dust")
	var wood_before := int(model.state.wood)
	var gold_before := int(model.state.gold)
	var res := model.execute("forge_smelt", "wood@dust@2")
	check.call(model.material_amount("dust") == dust_before and not model.execute("forge_smelt","wood@iron@1").ok, "forge bulk: busy and no instant payout")
	model.tick(12)
	check.call(model.material_amount("dust") == dust_before + 1, "forge bulk: sequential output")
	model.tick(12)
	check.call(res.ok, "forge: smelter converts wood into unrecruited specialty material")
	check.call(int(model.state.wood) == wood_before - 8 and model.material_amount("dust") == dust_before + 2,
		"forge: Lv.0 wood->specialty ratio is 4:1")
	check.call(int(model.state.gold) == gold_before - 20, "forge: smelter charges base 10 gold per batch")

	# 专属料 → 专属料 2:1
	var iron_before := model.material_amount("iron")
	var hide_before := model.material_amount("hide")
	var res2 := model.execute("forge_smelt", "iron@hide@2")
	model.tick(24)
	check.call(res2.ok and model.material_amount("iron") == iron_before - 4 and model.material_amount("hide") == hide_before + 2,
		"forge: Lv.0 specialty->specialty ratio is 2:1")


func _test_append(check: Callable) -> void:
	var m := Model.new()
	m.state.gold = 100
	m.state.wood = 100
	m.state.materials.iron = 0
	m.execute("forge_smelt", "wood@iron@2")
	m.tick(18)
	check.call(not m.execute("forge_smelt","hide@iron@1").ok and not m.execute("forge_smelt","wood@hide@1").ok, "append: reject other recipes")
	check.call(m.execute("forge_smelt","wood@iron@2").ok and m.state.forge.smelt_job.left == 3 and m.state.forge.smelt_job.progress == 0.5, "append: preserve progress")
	var saved := SaveStore.validate(JSON.parse_string(JSON.stringify(m.export_state())))
	check.call(saved.get("forge",{}).get("smelt_job",{}).get("left",0) == 3, "append: save")
	check.call(not m.execute("forge_smelt","wood@iron@99").ok and m.state.gold == 60 and m.state.wood == 84, "append: reject short payment")
	m.tick(6)
	m.execute("forge_cancel_smelt","")
	check.call(m.state.gold == 80 and m.state.wood == 92 and m.material_amount("iron") == 2, "append: refund only unprocessed items")

func _test_bulk_smelt(check: Callable) -> void:
	var model := Model.new()
	model.state.npc_bonds.entries[ForgeWorkshop.GENZO_NPC_ID] = {"met": true, "bond": 140}
	var discount := ForgeWorkshop.genzo_discount(model.state)
	var ratio := ForgeWorkshop.smelt_ratio("wood_to_spec")
	var quote_three := ForgeWorkshop.smelt_quote(model.state, "wood", "iron", 3)
	var limit := ForgeWorkshop.max_smelt_batches(ratio, discount, 400, int(quote_three.gold), 0)
	check.call(limit == 3 and int(quote_three.gold) < int(ForgeWorkshop.smelt_quote(model.state, "wood", "iron", 1).gold) * 3,
		"forge bulk: max uses the rounded total with the actual discount")
	check.call(ForgeWorkshop.max_smelt_batches(ratio, discount, 0, 100, 0) == 0,
		"forge bulk: max is zero when no input is available")

	var count := 1_000_000
	var quote := ForgeWorkshop.smelt_quote(model.state, "wood", "iron", count)
	model.state.wood = int(quote.input)
	model.state.gold = int(quote.gold)
	model.state.materials["iron"] = 0
	var result := model.execute("forge_smelt", "wood@iron@%d" % count)
	var saved := SaveStore.validate(JSON.parse_string(JSON.stringify(model.export_state())))
	check.call(saved.get("forge", {}).has("smelt_job"), "forge bulk: persists active batch")
	check.call(String(saved.get("forge", {}).get("smelt_job", {}).get("from", "")) == "wood"
		and int(saved.get("forge", {}).get("smelt_job", {}).get("paid", 0)) == count,
		"forge bulk: persisted smelt job keeps its prepaid refund fields")
	preload("res://scripts/models/workshop/forge_operations.gd").advance_smelt(model, count * 12.0)
	check.call(result.ok and int(model.state.wood) == 0 and int(model.state.gold) == 0
		and model.material_amount("iron") == int(quote.output),
		"forge bulk: the 1m batch spends and credits the full quote")
	check.call(ForgeWorkshop.max_smelt_batches(ratio, discount, 12_000_000, 40_000_000, 0) == 3_000_000,
		"forge bulk: max can exceed the largest fixed option")

	model.state.wood = 12
	model.state.gold = 100
	model.state.materials["iron"] = CampResources.MAX_SAVED_BALANCE - 1
	check.call(ForgeWorkshop.max_smelt_batches(ratio, discount, 12, 100, model.material_amount("iron")) == 1,
		"forge bulk: max stops at the output inventory limit")
	check.call(not model.execute("forge_smelt", "wood@iron@2").ok and int(model.state.wood) == 12
		and int(model.state.gold) == 100,
		"forge bulk: an oversized output is rejected before spending")
	var last := model.execute("forge_smelt", "wood@iron@1")
	model.tick(12)
	check.call(last.ok and model.material_amount("iron") == CampResources.MAX_SAVED_BALANCE,
		"forge bulk: exact remaining capacity can be filled")


func _test_smelt_timing_and_cancel(check: Callable) -> void:
	# 每个目标物品占用一份基准时长：Lv.0 铁→木一份产 2 木，应占用两倍时间。
	var capped := preload("res://scripts/models/roster/five_class_model.gd").new()
	capped.state.forge.doctrines.smelting = 5
	capped.state.wood = 1000
	capped.state.gold = 5000
	capped.state.five_class.clock.day = floori(capped.progression_time() / 86400.0)
	capped.state.five_class.clock.seconds = 36000
	capped.state.five_class.buildings.forge = 10
	var before := int(capped.state.materials.dust)
	check.call(capped.execute("forge_smelt", "wood@dust@4").ok and capped.state.materials.dust == before + 4 and capped.state.wood == 424, "instant four dust")
	check.call(not capped.state.forge.has("smelt_job") and not capped.execute("forge_smelt","wood@dust@4").ok, "instant no queue or overdraft")
	check.call(not capped.execute("forge_brew_oil","whetstone").ok and not capped.execute("forge_research","smelting").ok, "retired stations")
	var multi := Model.new()
	for level in range(ForgeWorkshop.MAX_DOCTRINE_LEVEL + 1):
		multi.state.forge.doctrines.smelting = level
		check.call(ForgeWorkshop.batch_seconds(multi.state) == 12 - 2 * level, "smelt duration level %d" % level)
	multi.state.forge.doctrines.smelting = 4
	multi.state.wood = 500
	multi.state.gold = 5000
	multi.state.materials.iron = 0
	var ops = preload("res://scripts/models/workshop/forge_operations.gd")
	check.call(multi.execute("forge_smelt", "wood@iron@100").ok and multi.progress().smelt_left == 200, "5:2 starts 200 cycles")
	ops.advance_smelt(multi, 6.0)
	check.call(multi.material_amount("iron") == 1 and multi.progress().smelt_left == 199 and multi.progress().smelt_progress == 0.5, "5:2 credits each item")
	var restored := SaveStore.validate(JSON.parse_string(JSON.stringify(multi.export_state())))
	check.call(restored.get("forge", {}).get("smelt_job", {}).get("delivered", 0) == 1, "5:2 saves partial delivery")
	multi.state.wood = 5
	check.call(multi.execute("forge_smelt","wood@iron@1").ok and multi.progress().smelt_left == 201, "5:2 appends two cycles")
	multi.execute("forge_cancel_smelt", "")
	check.call(multi.state.wood == 502 and multi.material_amount("iron") == 1, "5:2 refund rounds down after odd output")
	multi.state.wood = 500
	multi.state.materials.iron = 0
	multi.execute("forge_smelt", "wood@iron@100")
	var sequential := true
	for i in 200:
		ops.advance_smelt(multi, 4.0)
		sequential = sequential and multi.material_amount("iron") == i + 1 and multi.progress().get("smelt_left", 0) == 199 - i
	check.call(sequential and not multi.state.forge.has("smelt_job") and multi.state.wood == 0, "5:2 all 200 deliveries over 800 seconds")
	var timed := Model.new()
	timed.state.gold = 200
	timed.state.wood = 0
	timed.state.materials["iron"] = 3
	var quote := ForgeWorkshop.smelt_quote(timed.state, "iron", "wood", 1)
	check.call(int(quote.unit_in) == 1 and int(quote.unit_out) == 2, "forge timing: Lv.0 iron->wood yields 2 wood per batch")
	var started := timed.execute("forge_smelt", "iron@wood@1")
	timed.tick(12)
	check.call(started and int(timed.state.wood) == 1 and timed.material_amount("iron") == 2,
		"forge timing: first output arrives after one interval")
	timed.tick(12)
	check.call(int(timed.state.wood) == 2 and timed.snapshot().forge.smelt_job.is_empty(),
		"forge timing: the 2-output batch delivers after two base batches")

	# 终止未完成的转料：已交付的不动，剩余未完成份数按份退回原料与金币。
	var cancelling := Model.new()
	cancelling.state.gold = 500
	cancelling.state.wood = 40
	cancelling.state.materials["iron"] = 0
	var single := ForgeWorkshop.smelt_quote(cancelling.state, "wood", "iron", 1)
	var bulk := cancelling.execute("forge_smelt", "wood@iron@3")
	cancelling.tick(12)
	check.call(bulk and cancelling.material_amount("iron") == 1 and int(cancelling.snapshot().forge.smelt_job.left) == 2,
		"forge cancel: one batch completes before cancelling")
	var wood_before := int(cancelling.state.wood)
	var gold_before := int(cancelling.state.gold)
	var cancelled := cancelling.execute("forge_cancel_smelt", "")
	check.call(cancelled.ok and cancelling.material_amount("iron") == 1,
		"forge cancel: unfinished batches are cancelable without touching delivered output")
	check.call(int(cancelling.state.wood) == wood_before + int(single.input) * 2
		and int(cancelling.state.gold) == gold_before + int(single.gold) * 2,
		"forge cancel: refunds remaining input and gold")
	check.call(cancelling.snapshot().forge.smelt_job.is_empty() and not cancelling.availability("forge_cancel_smelt", "").ok,
		"forge cancel: job clears and a second cancel is rejected")

	var partial := Model.new()
	partial.state.gold = 100
	partial.state.wood = 12
	var full := ForgeWorkshop.smelt_quote(partial.state, "wood", "iron", 3)
	partial.execute("forge_smelt", "wood@iron@3")
	partial.tick(5)
	var partial_wood := int(partial.state.wood)
	var partial_gold := int(partial.state.gold)
	check.call(partial.execute("forge_cancel_smelt", "").ok
		and int(partial.state.wood) == partial_wood + int(full.input)
		and int(partial.state.gold) == partial_gold + int(full.gold),
		"forge cancel: a partially refined batch refunds its whole prepaid quote")


func _test_temper_payment(check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 8
	model.state.gold = 0
	model.state.wood = 500
	for mat in model.state.materials:
		model.state.materials[mat] = 500
	model.state.inventory.charms.temper_ready = 2
	check.call(not model.forge_craft_inscription("ironwall") and model.state.inventory.charms.temper_ready == 2,
		"forge: failed craft preserves temper charges")
	model.state.gold = 20000
	check.call(model.forge_craft_inscription("ironwall") and model.state.inventory.charms.temper_ready == 1,
		"forge: paid craft consumes one temper charge")
	var uid := int(model.state.forge.inscriptions[0].uid)
	model.state.gold = 0
	check.call(not model.forge_upgrade_inscription(uid) and model.state.inventory.charms.temper_ready == 1,
		"forge: failed upgrade preserves the remaining temper charge")
	model.state.gold = 20000
	check.call(model.forge_upgrade_inscription(uid) and model.state.inventory.charms.temper_ready == 0,
		"forge: paid upgrade consumes the remaining temper charge")


func _test_inscriptions_and_combat_mapping(check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 8
	model.state.gold = 20000
	model.state.wood = 500
	for mk in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 500

	# 基准战斗属性（无刀铭）
	var knight := model.member_by_id("knight")
	var ranger := model.member_by_id("ranger")
	var base_knight_def := StatMapper.definition("knight", knight, model.combat_mods_for("knight"))
	var base_ranger_def := StatMapper.definition("ranger", ranger, model.combat_mods_for("ranger"))

	# 铸造「铁壁铭」与「穿云铭」
	check.call(model.execute("forge_craft_inscription", "ironwall").ok, "forge: crafts ironwall inscription")
	check.call(model.execute("forge_craft_inscription", "farshot").ok, "forge: crafts farshot inscription")
	var snap := model.snapshot()
	check.call((snap.forge.rack as Array).size() == 2, "forge: crafted inscriptions appear on the workshop rack")
	var uid_wall := int(snap.forge.rack[0].uid)
	var uid_far := int(snap.forge.rack[1].uid)

	# 装配到铁卫与神射手
	check.call(model.execute("forge_equip_inscription", "%d@knight" % uid_wall).ok, "forge: equips ironwall onto knight")
	check.call(model.execute("forge_equip_inscription", "%d@ranger" % uid_far).ok, "forge: equips farshot onto ranger")

	var buff_knight_def := StatMapper.definition("knight", knight, model.combat_mods_for("knight"))
	var buff_ranger_def := StatMapper.definition("ranger", ranger, model.combat_mods_for("ranger"))
	check.call(float(buff_knight_def.hp) > float(base_knight_def.hp) * 1.07,
		"forge: ironwall inscription raises knight effective HP via hp_mult + armor")
	check.call(float(buff_ranger_def.range) > float(base_ranger_def.range) + 0.25 and float(buff_ranger_def.damage) > float(base_ranger_def.damage),
		"forge: farshot inscription extends ranger native range and damage")

	# 精锻至 Ⅱ 阶并确认数值再次提升
	check.call(model.execute("forge_upgrade_inscription", str(uid_wall)).ok, "forge: upgrades ironwall to tier II")
	var t2_knight_def := StatMapper.definition("knight", knight, model.combat_mods_for("knight"))
	check.call(float(t2_knight_def.hp) > float(buff_knight_def.hp), "forge: tier II inscription further raises effective HP")

	# 出征锁定保护：锁定一队（含 knight）后禁止拆装/精锻
	model.set_expedition_party_locked(0, true)
	check.call(not model.execute("forge_equip_inscription", "%d@" % uid_wall).ok,
		"forge: cannot unequip inscription while owner's team is on expedition")
	var locked_unequip := model.availability("forge_unequip_inscription", str(uid_wall))
	check.call(not locked_unequip.ok and locked_unequip.code == &"forge.owner_locked",
		"forge #92: forge_unequip_inscription respects expedition lock")
	check.call(not model.execute("forge_upgrade_inscription", str(uid_wall)).ok,
		"forge: cannot upgrade inscription while owner's team is on expedition")
	model.set_expedition_party_locked(0, false)

	# 已装配时禁止熔毁；经契约动作 forge_unequip_inscription 卸下后可熔毁并按 50% 返料
	check.call(not model.execute("forge_salvage_inscription", str(uid_wall)).ok,
		"forge: cannot salvage equipped inscription")
	var unequip_res := model.execute("forge_unequip_inscription", str(uid_wall))
	check.call(unequip_res.ok and String(ForgeWorkshop.inscription_by_uid(model.state, uid_wall).get("owner", "")) == "",
		"forge #92: forge_unequip_inscription unequips inscription cleanly")
	check.call(not model.availability("forge_unequip_inscription", str(uid_wall)).ok,
		"forge #92: forge_unequip_inscription rejects already-unequipped inscription")
	var iron_pre := model.material_amount("iron")
	check.call(model.execute("forge_salvage_inscription", str(uid_wall)).ok, "forge: salvages unequipped inscription")
	check.call(model.material_amount("iron") > iron_pre, "forge: salvaging refunds materials")


func _test_doctrines_and_genzo_discount(check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 8
	model.state.gold = 30000
	model.state.wood = 800
	for mk in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 800

	# 铁匠源藏情谊折扣：Lv.0 (0%) vs Lv.5 (-20%)
	var base_cost := int(ForgeWorkshop.inscription_cost(model.state, "vow", 1).gold)
	model.state.npc_bonds.entries[ForgeWorkshop.GENZO_NPC_ID] = {"met": true, "bond": 300, "talks": 1, "gifts": 1, "stories": 1}
	var disc_cost := int(ForgeWorkshop.inscription_cost(model.state, "vow", 1).gold)
	check.call(ForgeWorkshop.genzo_bond_level(model.state) == 5 and disc_cost < base_cost,
		"forge: blacksmith Genzo bond Lv.5 grants workshop gold discount")

	# 研造「百炼淬火」Lv.2 → 强化金币折扣 + 强化战力增幅
	var knight := model.member_by_id("knight")
	knight.gear = 5
	var gear_gold_0 := ForgeWorkshop.gear_gold_cost_for(model.state, knight)
	var hp_before := float(Data.stats_precise(knight, model.combat_mods_for("knight")).hp)
	check.call(model.execute("forge_research", "tempering").ok and model.execute("forge_research", "tempering").ok,
		"forge: researches tempering doctrine to Lv.2")
	var gear_gold_2 := ForgeWorkshop.gear_gold_cost_for(model.state, knight)
	var hp_after := float(Data.stats_precise(knight, model.combat_mods_for("knight")).hp)
	check.call(gear_gold_2 < gear_gold_0 and hp_after > hp_before,
		"forge: tempering doctrine discounts gear gold and amplifies gear stats")

	var offer: Dictionary = model.snapshot().members.knight.actions.forge
	var gold_before := int(model.state.gold)
	var material := Data.forge_material(knight)
	var material_before := model.material_amount(material)
	check.call(offer.ok and model.execute("forge", "knight") == offer,
		"gear: the residence preview and upgrade action return the same discounted quote")
	check.call(model.state.gold == gold_before - int(offer.gold_cost)
		and model.material_amount(material) == material_before - int(offer.cost),
		"gear: the upgrade debits the gold and class material shown in the residence")

	# 研造「精炉提纯」Lv.2 → 专属料互转优化为 3 换 2，且离线专属料提速
	check.call(model.execute("forge_research", "smelting").ok and model.execute("forge_research", "smelting").ok,
		"forge: researches smelting doctrine to Lv.2")
	var quote := ForgeWorkshop.smelt_quote(model.state, "iron", "hide", 1)
	check.call(int(quote.unit_in) == 3 and int(quote.unit_out) == 2,
		"forge: smelting Lv.2 improves specialty->specialty ratio to 3:2")
	check.call(ForgeWorkshop.specialty_material_mult(model.state) > 1.15,
		"forge: smelting Lv.2 boosts camp specialty material production")

	# 研造「战备司库」Lv.2 → 每瓶油膏生效胜场由 3 场升至 4 场
	check.call(ForgeWorkshop.oil_charges_per_bottle(model.state) == 3, "forge: default battle oil lasts 3 wins")
	check.call(model.execute("forge_research", "provisions").ok and model.execute("forge_research", "provisions").ok,
		"forge: researches provisions doctrine to Lv.2")
	check.call(ForgeWorkshop.oil_charges_per_bottle(model.state) == 4,
		"forge: provisions Lv.2 extends oil duration to 4 wins")


func _test_oils_and_expedition_consumption(check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 4
	model.state.gold = 5000
	model.state.wood = 200
	for mk in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 200

	# 熬制并涂抹给一队，验证战斗映射生效
	check.call(model.execute("forge_brew_oil", "whetstone").ok, "forge: brews whetstone battle oil")
	check.call(model.execute("forge_apply_oil", "whetstone@0").ok, "forge: applies whetstone oil to team 0")
	var no_oil_dmg := float(StatMapper.definition("knight", model.member_by_id("knight"), model.combat_mods_for("knight", 1)).damage)
	var oiled_dmg := float(StatMapper.definition("knight", model.member_by_id("knight"), model.combat_mods_for("knight", 0)).damage)
	check.call(oiled_dmg > no_oil_dmg * 1.10, "forge: battle oil amplifies only the coated team's combat damage")

	# 真实通过 ExpeditionProvider 跑一次撤退（不扣次）与一次胜利（扣 1 次）
	var prov := Provider.new(model, 0)
	prov.auto_repeat = false
	prov.request_stage(Expedition.stage_id_at(0))
	prov.request_start()
	check.call(prov.run.active(), "forge: expedition starts with oiled team")
	check.call(not model.execute("forge_apply_oil", "whetstone@0").ok, "forge: cannot re-coat team during active expedition")
	prov.abort_run()
	check.call(int(ForgeWorkshop.team_oil_state(model.state, 0).charges) == 3,
		"forge: aborting expedition does not consume battle oil charges")

	# 强化队伍后打通第 1 关，验证胜场扣 1 次且记录 oil_wins
	for m in model.state.roster:
		m.level = 6
		m.gear = 3
	prov.request_start()
	prov.auto_repeat = true
	var commits := []
	var capture_commit := func() -> void:
		if not prov.run.active():
			commits.append([
				model.expedition_cleared(Expedition.stage_id_at(0)),
				int(ForgeWorkshop.team_oil_state(model.state, 0).charges),
				prov.team_phase() == Provider.TeamPhase.COUNTDOWN,
				model.expedition_party_locked(0),
			])
	model.changed.connect(capture_commit)
	var guard := 0
	while prov.run.active() and guard < 4000:
		prov.tick(0.05)
		guard += 1
	model.changed.disconnect(capture_commit)
	check.call(commits == [[true, 2, true, true]], "forge: terminal frame commits clear, oil and countdown together")
	prov.return_to_map()
	check.call(int(ForgeWorkshop.team_oil_state(model.state, 0).charges) == 2,
		"forge: expedition victory consumes exactly 1 oil charge")
	check.call(int(model.state.forge.stats.oil_wins) == 1,
		"forge: expedition victory with oil increments oil_wins stat")

	# 零存瓶一键现熬并涂抹至二队（原子扣费 + 立即获得胜场次数且库存不虚增）
	var stock_before := int(model.state.forge.oils.get("ironwax", 0))
	var gold_before := int(model.state.gold)
	check.call(model.execute("forge_brew_and_apply_oil", "ironwax@1").ok,
		"forge: 1-click brew-and-apply oil succeeds when stock is 0")
	check.call(int(model.state.forge.oils.get("ironwax", 0)) == stock_before and int(model.state.gold) < gold_before,
		"forge: 1-click brew-and-apply deducts gold without leaving leftover bottle")
	check.call(String(ForgeWorkshop.team_oil_state(model.state, 1).id) == "ironwax" and int(ForgeWorkshop.team_oil_state(model.state, 1).charges) == 3,
		"forge: 1-click brew-and-apply coats team 2 immediately with full win charges")

	# Issue #91: 同款战备药油已满场次时禁止重复涂抹或直熬抹旗
	var gold_full := int(model.state.gold)
	var dup_brew_apply := model.execute("forge_brew_and_apply_oil", "ironwax@1")
	check.call(not dup_brew_apply.ok and dup_brew_apply.code == &"forge.oil_already_full" and int(model.state.gold) == gold_full,
		"forge #91: brew-and-apply rejects re-coating same full-charge oil without spending gold")
	check.call(model.execute("forge_brew_oil", "ironwax").ok, "forge #91: brewing spare ironwax bottle into stock succeeds")
	var stock_full := int(model.state.forge.oils.get("ironwax", 0))
	var dup_apply := model.execute("forge_apply_oil", "ironwax@1")
	check.call(not dup_apply.ok and dup_apply.code == &"forge.oil_already_full" and int(model.state.forge.oils.get("ironwax", 0)) == stock_full,
		"forge #91: apply_oil rejects re-coating same full-charge oil without destroying stock")
	# 允许换涂不同药油，也允许消耗 1 场后补满同款药油
	check.call(model.availability("forge_brew_and_apply_oil", "whetstone@1").ok,
		"forge #91: switching to a different oil remains allowed even at full charges")
	model.consume_team_oil(1)
	check.call(model.execute("forge_apply_oil", "ironwax@1").ok and int(ForgeWorkshop.team_oil_state(model.state, 1).charges) == 3,
		"forge #91: topping up same oil after losing a charge remains allowed")


func _test_spouse_decree_and_override_combat(check: Callable) -> void:
	# Issue #38: Craft/Grace spouse bonuses & Martial decree must apply through real combat stats.
	var model := Model.new()
	var knight: Dictionary = model.member_by_id("knight")
	var base_mods := model.combat_mods_for("knight", 0)
	var base_precise := Data.stats_precise(knight, base_mods)
	var base_def := StatMapper.definition("knight", knight, base_mods)

	model.state.camp_hub["decree"] = "martial"
	var martial_mods := model.combat_mods_for("knight", 0)
	var martial_precise := Data.stats_precise(knight, martial_mods)
	var martial_def := StatMapper.definition("knight", knight, martial_mods)
	check.call(float(martial_precise.atk) > float(base_precise.atk) * 1.039
		and float(martial_precise.def) > float(base_precise.def) * 1.039
		and float(martial_def.damage) > float(base_def.damage) * 1.039
		and float(martial_def.hp) > float(base_def.hp) * 1.039,
		"forge #38: martial decree increases real atk/def and StatMapper damage/hp by +4%")

	model.state.camp_hub["decree"] = "harvest"
	model.state.npc_bonds["spouse_id"] = "blacksmith_genzo"
	var craft_mods := model.combat_mods_for("knight", 0)
	var craft_precise := Data.stats_precise(knight, craft_mods)
	var craft_def := StatMapper.definition("knight", knight, craft_mods)
	check.call(float(craft_precise.atk) > float(base_precise.atk) * 1.059
		and float(craft_precise.def) > float(base_precise.def) * 1.059
		and float(craft_def.damage) > float(base_def.damage) * 1.059
		and float(craft_def.hp) > float(base_def.hp) * 1.059,
		"forge #38: craft spouse increases real atk/def and StatMapper damage/hp by +6%")

	model.state.npc_bonds["spouse_id"] = "shrine_kaede"
	var grace_mods := model.combat_mods_for("knight", 0)
	var grace_precise := Data.stats_precise(knight, grace_mods)
	var grace_def := StatMapper.definition("knight", knight, grace_mods)
	check.call(float(grace_precise.hp) > float(base_precise.hp) * 1.059
		and float(grace_precise.interval) < float(base_precise.interval) * 0.96
		and float(grace_def.hp) > float(base_def.hp) * 1.059
		and float(grace_def.attack_interval) < float(base_def.attack_interval),
		"forge #38: grace spouse increases real hp by +6% and speeds up attack_interval by +5%")

	# Issue #61: expedition_class overrides preserve range_add and receive ember no_aoe_atk_pct when melee.
	var ov_model := Model.new()
	ov_model.state.camp = 8
	ov_model.state.gold = 30000
	ov_model.state.wood = 800
	for mk: String in ["iron", "hide", "dust", "ash", "amber"]:
		ov_model.state.materials[mk] = 800
	const PALADIN := "Humans/Knight/Paladin"
	const BULWARK := "Humans/Knight/Bulwark"
	const BANNERET := "Humans/Knight/Banneret"
	const ARCHON := "Humans/Warlock/Archon"
	ov_model.state.slots["knight"] = {"archetype": "knight", "name": "誓卫", "visual": PALADIN}
	ov_model.state.slots["cleric"] = {"archetype": "cleric", "name": "执旗官", "visual": BANNERET}
	ov_model.state.roster = [
		{"id": "knight", "archetype": "knight", "level": 5, "gear": 0, "spec": "", "talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}},
		{"id": "cleric", "archetype": "cleric", "level": 5, "gear": 0, "spec": "", "talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}},
	]
	ov_model.state.forge.inscriptions = [
		{"uid": 101, "kind": "farshot", "tier": 3, "owner": "knight"},
		{"uid": 102, "kind": "ember", "tier": 3, "owner": "cleric"},
	]
	var pal_mods := ov_model.combat_mods_for("knight", -1)
	var pal_def := StatMapper.expedition_definition("knight", ov_model.member_by_id("knight"), PALADIN, pal_mods)
	var bul_def := StatMapper.expedition_definition("knight", ov_model.member_by_id("knight"), BULWARK, pal_mods)
	check.call(is_equal_approx(float(pal_def.range), 1.35) and is_equal_approx(float(pal_def.range), float(bul_def.range)),
		"forge #61: tank-overridden Paladin retains farshot range_add matching Bulwark")

	var ban_mods := ov_model.combat_mods_for("cleric", -1)
	var arch_mods := ForgeWorkshop.combat_mods_for(ov_model.state, "cleric", "cleric", -1, ARCHON)
	var ban_def := StatMapper.expedition_definition("cleric", ov_model.member_by_id("cleric"), BANNERET, ban_mods)
	var arch_def := StatMapper.expedition_definition("cleric", ov_model.member_by_id("cleric"), ARCHON, arch_mods)
	var snap_cleric: Dictionary = ov_model.snapshot().members["cleric"]
	check.call(is_equal_approx(float(ban_mods.aoe_radius_add), 0.0)
		and float(ban_mods.atk_mult) > float(arch_mods.atk_mult) * 1.059
		and float(ban_def.aoe_radius) == 0.0
		and float(ban_def.damage) > float(arch_def.damage) * 1.059
		and float(arch_def.aoe_radius) > 0.8 + 0.44
		and is_equal_approx(float(snap_cleric.forge_mods.atk_mult), float(ban_mods.atk_mult)),
		"forge #61: tank-overridden cleric receives ember no_aoe_atk_pct fallback while ranged cleric keeps aoe_radius_add")


func _test_achievements_and_save_v12(check: Callable) -> void:
	var model := Model.new()
	model.state.camp = 8
	model.state.gold = 30000
	model.state.wood = 800
	for mk in ["iron", "hide", "dust", "ash", "amber"]:
		model.state.materials[mk] = 800

	model.execute("forge_smelt", "wood@iron@1")
	model.execute("forge_craft_inscription", "ironwall")
	var uid := int(model.snapshot().forge.rack[0].uid)
	model.execute("forge_equip_inscription", "%d@knight" % uid)
	for _i in 5:
		model.execute("forge_research", "tempering")
	model.execute("forge_brew_oil", "whetstone")
	model.execute("forge_apply_oil", "whetstone@0")
	for _j in 3:
		model.consume_team_oil(0)

	check.call(model.state.achievements.has("forge_smelt_first"), "forge achievement: forge_smelt_first unlocks")
	check.call(model.state.achievements.has("forge_inscription_first"), "forge achievement: forge_inscription_first unlocks")
	check.call(model.state.achievements.has("forge_doctrine_5"), "forge achievement: forge_doctrine_5 unlocks")
	check.call(model.state.achievements.has("forge_oil_win"), "forge achievement: forge_oil_win unlocks")

	# SaveStore v12 往返校验
	var exported := model.export_state()
	var validated := SaveStore.validate(exported)
	check.call(not validated.is_empty() and int(validated.version) == SaveStore.CURRENT_VERSION and (validated.forge.inscriptions as Array).size() == 1,
		"save v12: valid forge state round-trips cleanly")

	# 篡改拦截：同一成员装配两枚刀铭必须拒绝
	var bad_dup := exported.duplicate(true)
	bad_dup.forge.inscriptions.append({"uid": 999, "kind": "vow", "tier": 1, "owner": "knight"})
	check.call(SaveStore.validate(bad_dup).is_empty(), "save v12: rejects duplicate inscription owner")
	model.restore_state(bad_dup)
	var targets: Array = ForgeWorkshop.snapshot(model).equip_targets
	check.call(targets[0].id == "knight" and targets[0].inscription_uid == uid,
		"forge: direct restore displays the first rack entry for a repeated owner")
	var orphan := exported.duplicate(true)
	orphan.forge.inscriptions[0].owner = "s12"
	model.restore_state(orphan)
	check.call(model.state.forge.inscriptions[0].owner == "" and orphan.forge.inscriptions[0].owner == "s12"
		and SaveStore.validate(orphan).is_empty(), "forge: restore unassigns an absent owner on the model copy")

	# 篡改拦截：非法研造键或越界阶数必须拒绝
	var bad_tier := exported.duplicate(true)
	bad_tier.forge.inscriptions[0].tier = 9
	check.call(SaveStore.validate(bad_tier).is_empty(), "save v12: rejects out-of-range inscription tier")

	# v11 旧档平滑迁移到 v12
	var v11 := Data.starting_state()
	v11.version = 11
	v11.erase("forge")
	var migrated := SaveStore.validate(v11)
	check.call(not migrated.is_empty() and int(migrated.version) == SaveStore.CURRENT_VERSION and migrated.has("forge"),
		"save v12: v11 save migrates seamlessly with default forge block")
