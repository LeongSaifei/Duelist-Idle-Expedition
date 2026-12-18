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
	check.call(int(m.snapshot().camp_forage.get("game_left", -1)) == CampForage.GAME_CHOPS - 1 and int(m.snapshot().camp_forage.get("real_left", -1)) == CampForage.REAL_CHOPS - 1,
		"forage snapshot: daily chop headroom tracks game-day and real-day quotas")
	var r4: Dictionary = m.execute("forage_chop", "cherry@4@0")
	var wood_after_4 := int(m.state.wood)
	check.call(bool(r4.ok) and (wood_after_4 - wood_after_1) >= (wood_after_1 - wood_before) * 2,
		"forage chop: 4th rhythm combo doubles wood reward")
	for i in 10: m.execute("forage_chop", "cherry@1@0")
	var capped := int(m.state.wood)
	check.call(not m.execute("forage_chop", "cherry@1@0").ok and m.state.wood == capped, "chop: game day limit")
	var restored := {}
	check.call(ForageValidator.validate_slice(m.export_state(), restored) and restored.camp_forage.game_chops == 12 and restored.camp_forage.real_chops == 12, "chop: quotas persist")
	var other := Model.new()
	other.state.camp_forage = restored.camp_forage
	for d in 9:
		other.state.game_seconds += 1200
		for i in 12: other.execute("forage_chop", "cherry@1@0")
	other.state.game_seconds += 1200
	check.call(other.state.camp_forage.total_chops == 120 and not other.execute("forage_chop", "cherry@1@0").ok, "chop: real day limit")
	other.state.camp_forage.chop_date -= 1
	check.call(other.execute("forage_chop","cherry@1@0").ok and other.state.camp_forage.real_chops == 1, "chop: midnight reset")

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
	var cof_mat := String(cof_res.forage.get("mat_id", ""))
	var cof_amt := int(cof_res.forage.get("mat_amount", 0))
	var cof_amt_ok := (cof_amt >= 2) if cof_mat == "wood" else (cof_amt == 1)
	check.call(bool(cof_res.ok) and int(m.state.gold) > g_pre_cof and not block.fish_bag.has("driftwood_coffer") and cof_amt_ok,
		"forage fish #74: opening driftwood_coffer grants gold + camp material, consumes coffer, and reports exact mat_amount")
	var rel_res: Dictionary = m.execute("forage_release_fish", "king_sakura_koi")
	var rel_dup: Dictionary = m.execute("forage_release_fish", "king_sakura_koi")
	check.call(bool(rel_res.ok) and not bool(rel_dup.ok) and is_equal_approx(CampForage.king_prod_bonus(m.state), 0.02),
		"forage fish: releasing Legendary King permanently grants +2% camp prod and blocks duplicate release")

	# 4. Neighbor fish gifting & ginger cat feeding (#46)
	block.fish_bag["kohaku_koi"] = 2
	block.fish_bag["river_shrimp"] = 2
	block.fish_bag["driftwood_coffer"] = 1
	var tea_before := int(CampNpcs.entry_row(m.state, "innkeeper_osuzu").get("bond", 0))
	var gift_res: Dictionary = m.execute("forage_gift_fish", "innkeeper_osuzu@kohaku_koi")
	var tea_after := int(CampNpcs.entry_row(m.state, "innkeeper_osuzu").get("bond", 0))
	var codex_met := bool(m.state.get("codex", {}).get("neighbors", {}).get("innkeeper_osuzu", {}).get("met", false))
	check.call(bool(gift_res.ok) and tea_after >= tea_before + 3 and int(block.fish_bag.get("kohaku_koi", 0)) == 1
		and String(gift_res.get("npc_id", "")) == "innkeeper_osuzu" and String(gift_res.get("verb", "")) == "gift"
		and codex_met,
		"forage gift #46: gifting rare fish awards rarity-scaled bond, consumes 1 fish, records codex neighbor_met, and exposes NPC feedback fields")
	var gift_dup: Dictionary = m.execute("forage_gift_fish", "innkeeper_osuzu@kohaku_koi")
	check.call(not bool(gift_dup.ok) and int(block.fish_bag.get("kohaku_koi", 0)) == 1
		and int(CampNpcs.entry_row(m.state, "innkeeper_osuzu").get("bond", 0)) == tea_after,
		"forage gift #46: repeat same-day fish gift to same neighbor is rejected without destroying fish")
	var owned_gifts_done := CampNpcs.owned_bag_gifts(m.snapshot(), "innkeeper_osuzu")
	var owned_gifts_other := CampNpcs.owned_bag_gifts(m.snapshot(), "blacksmith_genzo")
	check.call(not owned_gifts_done.any(func(g: Dictionary) -> bool: return String(g.get("id", "")).begins_with("fish:"))
		and owned_gifts_other.any(func(g: Dictionary) -> bool: return String(g.get("id", "")).begins_with("fish:")),
		"forage gift #46: owned_bag_gifts hides fish for neighbor already gifted today while keeping fish for other neighbors")
	# Explicit fish gift rejects locked fish, driftwood_coffer, and locked (un-unlocked) neighbors
	m.execute("forage_toggle_lock_fish", "kohaku_koi")
	var gift_locked: Dictionary = m.execute("forage_gift_fish", "blacksmith_genzo@kohaku_koi")
	var gift_coffer: Dictionary = m.execute("forage_gift_fish", "blacksmith_genzo@driftwood_coffer")
	var gift_unmet_tier: Dictionary = m.execute("forage_gift_fish", "monk_genkai@river_shrimp")
	check.call(not bool(gift_locked.ok) and not bool(gift_coffer.ok) and not bool(gift_unmet_tier.ok)
		and int(block.fish_bag.get("kohaku_koi", 0)) == 1 and int(block.fish_bag.get("driftwood_coffer", 0)) == 1
		and int(block.fish_bag.get("river_shrimp", 0)) == 2,
		"forage gift #46: rejects locked fish, driftwood_coffer, and un-unlocked neighbor without consuming fish")
	# availability("forage_feed_cat") rejects when only locked fish & coffer exist
	var saved_shrimp := int(block.fish_bag.get("river_shrimp", 0))
	block.fish_bag.erase("river_shrimp")
	block["fresh_fish"] = CampForage._bag_total(block.fish_bag)
	var avail_cat_blocked: Dictionary = m.availability("forage_feed_cat", "")
	check.call(not bool(avail_cat_blocked.ok),
		"forage cat #46: availability rejects feeding cat when only locked fish or driftwood_coffer remain")
	block.fish_bag["river_shrimp"] = saved_shrimp
	block.fish_bag.erase("driftwood_coffer")
	block["fresh_fish"] = CampForage._bag_total(block.fish_bag)
	m.execute("forage_toggle_lock_fish", "kohaku_koi")

	var cat_before := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	var feed1: Dictionary = m.execute("forage_feed_cat", "")
	var cat_after_1 := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	var fish_after_feed1 := int(block.fresh_fish)
	check.call(bool(feed1.ok) and bool(feed1.forage.first_today) and cat_after_1 >= cat_before + 2,
		"forage cat: first fish feeding today awards cat bond and consumes 1 fish")
	var feed2: Dictionary = m.execute("forage_feed_cat", "")
	var cat_after_2 := int(CampNpcs.entry_row(m.state, CampForage.CAT_NPC_ID).get("bond", 0))
	check.call(not bool(feed2.ok) and cat_after_2 == cat_after_1 and int(block.fresh_fish) == fish_after_feed1,
		"forage cat #46: second same-day cat feed is blocked without destroying a second fish")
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
