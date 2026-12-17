extends RefCounted
## Unit tests for CampForage pure model, EconomyLedger forage channel, and SaveValidation tamper checks.

const Model = preload("res://scripts/models/game_model.gd")
const CampForage = preload("res://scripts/models/camp/camp_forage.gd")
const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const ForageValidator = preload("res://scripts/services/save_validation/camp_forage.gd")


func run(_tree: SceneTree, check: Callable) -> void:
	var m := Model.new()
	m.ledger.set_test_mode(m, false)
	var snap0 := m.snapshot()
	var f0: Dictionary = snap0.get("camp_forage", {})
	check.call(not f0.has("chop_remaining") and int(f0.get("fish_cap", 0)) == 12 and int(f0.get("fish_total", 0)) == 28 and int(f0.get("wood_total", 0)) == 5,
		"forage model: fresh save exposes uncapped chopping, 12 daily fishing rewards, 28 fish species and 5 wood finds")

	# Verify 5-tier rarity distribution across all 28 species
	var rar_counts := {}
	for frow in CampForage.fish_pool():
		var r := String((frow as Dictionary).get("rarity", ""))
		rar_counts[r] = int(rar_counts.get(r, 0)) + 1
	check.call(int(rar_counts.get("common", 0)) == 7 and int(rar_counts.get("uncommon", 0)) == 8 and int(rar_counts.get("rare", 0)) == 6 and int(rar_counts.get("epic", 0)) == 3 and int(rar_counts.get("legendary", 0)) == 4,
		"forage model: 28 fish species span 5 rarities (7/8/6/3/4)")

	# 1. Chopping always yields wood and doubles it on the fourth combo.
	var wood_before := int(m.state.wood)
	var r1: Dictionary = m.execute("forage_chop", "cherry@1@0")
	var wood_after_1 := int(m.state.wood)
	check.call(bool(r1.ok) and wood_after_1 > wood_before, "forage chop: single chop grants camp-scaled wood")
	var r4: Dictionary = m.execute("forage_chop", "cherry@4@0")
	var wood_after_4 := int(m.state.wood)
	check.call(bool(r4.ok) and (wood_after_4 - wood_after_1) >= (wood_after_1 - wood_before) * 2,
		"forage chop: 4th rhythm combo doubles wood reward")
	var paid_clicks := 0
	for i in 520:
		var before := int(m.state.wood)
		var result: Dictionary = m.execute("forage_chop", "bamboo@%d@0" % (i + 1))
		if result.ok and int(result.forage.wood) > 0 and int(m.state.wood) - before == int(result.forage.wood):
			paid_clicks += 1
	check.call(paid_clicks == 520, "forage chop: every click grants wood beyond the former daily cap")
	var previous: Dictionary = m.export_state()
	previous.camp_forage["chop_today"] = 12
	var restored := {}
	var valid := ForageValidator.validate_slice(previous, restored)
	check.call(valid and not restored.camp_forage.has("chop_today") and int(restored.camp_forage.total_chops) == 522,
		"forage save: accepts an exhausted legacy chopping day and keeps lifetime records")

	# 2. Physical fish economy: catching fish enters fish_bag with ZERO auto-sell gold, and projects into Bag & Yorozuya
	var gold_before := int(m.state.gold)
	var rf: Dictionary = m.execute("forage_fish", "1@0@2@600@1") # perfect catch, spring, rain, daytime, spouse_along=1
	var snap_after_f1 := m.snapshot()
	check.call(bool(rf.ok) and int(m.state.gold) == gold_before and int(snap_after_f1.camp_forage.fresh_fish) == 1 and int(snap_after_f1.camp_forage.caught_count) == 1,
		"forage fish: catch enters fish_bag without auto-selling gold and records species")
	var rf_snow: Dictionary = m.execute("forage_fish", "0@3@4@1320@0") # winter snow night
	check.call(bool(rf_snow.ok) and int(m.snapshot().camp_forage.fresh_fish) == 2,
		"forage fish: winter snow night catch succeeds and stocks fish_bag")
	var bag_snap := BagShop.snapshot_bag(m)
	var shop_snap := BagShop.snapshot_shop(m)
	check.call(int(bag_snap.counts.get("fish", 0)) >= 1 and (shop_snap.sell_rows as Array).any(func(r): return String(r.kind) == "fish"),
		"forage fish: fish_bag projects into Bag 'fish' category and Yorozuya consignment sell_rows")

	# 3. Lock, single sell, bulk sell (common/uncommon only), coffer open, and Legendary King release
	var block := CampForage.ensure_state(m.state, m.journey_day())
	block.fish_bag["crucian_carp"] = 3
	block.fish_bag["kohaku_koi"] = 2 # rare
	block.fish_bag["driftwood_coffer"] = 1
	block.fish_bag["king_sakura_koi"] = 1
	var lk_res: Dictionary = m.execute("forage_toggle_lock_fish", "crucian_carp")
	var sell_locked: Dictionary = m.execute("forage_sell_fish", "crucian_carp@1")
	check.call(bool(lk_res.ok) and CampForage.is_fish_locked(m.state, "crucian_carp") and not bool(sell_locked.ok),
		"forage fish: locked fish cannot be sold")
	m.execute("forage_toggle_lock_fish", "crucian_carp")
	var g_pre_sell := int(m.state.gold)
	var sell_one: Dictionary = m.execute("forage_sell_fish", "crucian_carp@1")
	check.call(bool(sell_one.ok) and int(m.state.gold) > g_pre_sell and int(block.fish_bag.get("crucian_carp", 0)) == 2,
		"forage fish: single sell credits gold and decrements fish_bag")
	var bulk_res: Dictionary = m.execute("forage_sell_fish_all", "")
	check.call(bool(bulk_res.ok) and not block.fish_bag.has("crucian_carp") and int(block.fish_bag.get("kohaku_koi", 0)) == 2 and int(block.fish_bag.get("king_sakura_koi", 0)) == 1,
		"forage fish: bulk sell clears unlocked common/uncommon while preserving rare & legendary catches")
	var g_pre_cof := int(m.state.gold)
	var cof_res: Dictionary = m.execute("forage_open_coffer", "driftwood_coffer")
	check.call(bool(cof_res.ok) and int(m.state.gold) > g_pre_cof and not block.fish_bag.has("driftwood_coffer"),
		"forage fish: opening driftwood_coffer grants gold + camp material and consumes coffer")
	var rel_res: Dictionary = m.execute("forage_release_fish", "king_sakura_koi")
	var rel_dup: Dictionary = m.execute("forage_release_fish", "king_sakura_koi")
	check.call(bool(rel_res.ok) and not bool(rel_dup.ok) and is_equal_approx(CampForage.king_prod_bonus(m.state), 0.02),
		"forage fish: releasing Legendary King permanently grants +2% camp prod and blocks duplicate release")

	# 4. Neighbor fish gifting & ginger cat feeding
	block.fish_bag["kohaku_koi"] = 2
	block.fish_bag["river_shrimp"] = 2
	var tea_before := int(CampNpcs.entry_row(m.state, "innkeeper_osuzu").get("bond", 0))
	var gift_res: Dictionary = m.execute("forage_gift_fish", "innkeeper_osuzu@kohaku_koi")
	var tea_after := int(CampNpcs.entry_row(m.state, "innkeeper_osuzu").get("bond", 0))
	check.call(bool(gift_res.ok) and tea_after >= tea_before + 3 and int(block.fish_bag.get("kohaku_koi", 0)) == 1,
		"forage gift: gifting rare fish to neighbor awards rarity-scaled bond and consumes 1 fish")
	var owned_gifts := CampNpcs.owned_bag_gifts(m.snapshot(), "innkeeper_osuzu")
	check.call(owned_gifts.any(func(g): return String(g.get("id", "")).begins_with("fish:")),
		"forage gift: owned unlocked fish appear in CampNpcs.owned_bag_gifts tea dossier popup")

	var cat_before := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	var feed1: Dictionary = m.execute("forage_feed_cat", "")
	var cat_after_1 := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	check.call(bool(feed1.ok) and bool(feed1.forage.first_today) and cat_after_1 >= cat_before + 2,
		"forage cat: first fish feeding today awards cat bond and consumes 1 fish")
	var feed2: Dictionary = m.execute("forage_feed_cat", "")
	var cat_after_2 := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	check.call(bool(feed2.ok) and not bool(feed2.forage.first_today) and cat_after_2 == cat_after_1,
		"forage cat: second feeding same day stays fun without duplicating bond gain")
	block.fish_bag.clear()
	block["fresh_fish"] = 0
	var feed_empty: Dictionary = m.execute("forage_feed_cat", "")
	check.call(not bool(feed_empty.ok), "forage cat: fails gracefully when fish_bag is empty")

	# 5. Leaf sweep & star wish respect daily caps
	var r_leaf: Dictionary = m.execute("forage_leaf", "")
	check.call(bool(r_leaf.ok) and (int(r_leaf.forage.wood) > 0 or int(r_leaf.forage.gold) > 0),
		"forage leaf: spring/autumn ground leaf sweep yields small wood or gold")
	var r_wish1: Dictionary = m.execute("forage_wish", "")
	var r_wish2: Dictionary = m.execute("forage_wish", "")
	check.call(bool(r_wish1.ok) and int(r_wish1.forage.gold) > 0 and bool(r_wish2.ok) and int(r_wish2.forage.gold) == 0,
		"forage wish: star-wish grants gold once per camp day")

	# 6. SaveValidation accepts valid state & rejects tampered fish_bag / released_kings / unknown species
	var valid_out := {}
	check.call(ForageValidator.validate_slice(m.export_state(), valid_out) and valid_out.has("camp_forage"),
		"forage save: validator accepts clean exported camp_forage state")
	var bad_species := {"camp_forage": {"day": 1, "caught_species": {"fake_leviathan": 1}}}
	var bad_out := {}
	check.call(not ForageValidator.validate_slice(bad_species, bad_out),
		"forage save: validator rejects unknown fish species ID")
	var bad_king := {"camp_forage": {"day": 1, "released_kings": ["crucian_carp"]}}
	check.call(not ForageValidator.validate_slice(bad_king, bad_out),
		"forage save: validator rejects non-king fish in released_kings")
	var bad_stock := {"camp_forage": {"day": 1, "fish_bag": {"crucian_carp": 9999}}}
	check.call(not ForageValidator.validate_slice(bad_stock, bad_out),
		"forage save: validator rejects out-of-range fish_bag stack")

	# 7. Weather tag classification regression (#72): heavy rain (6) -> rain, crimson tempest (32) -> storm, dry dust haze (21) -> clear
	check.call(CampForage._weather_tag(6) == "rain"
		and CampForage._weather_tag(32) == "storm"
		and CampForage._weather_tag(21) == "clear",
		"forage weather #72: classifies heavy rain (6) as rain, crimson tempest (32) as storm, and dust haze (21) as clear")
