class_name CampForage
extends RefCounted
## Pure desktop foraging model:
## - Tree shaking / wood gathering (摇林拾薪) with 4-hit rhythm combos & seasonal wood finds
## - Entity fishing (溪畔闲钓): 28 species x 5 rarities (凡品/雅物/名品/秘珍/传世),
##   zero auto-sell on catch — fish enter fish_bag -> Bag "渔获" tab / Yorozuya consignment /
##   neighbor & ginger cat gifting / Legendary King release into brook pond for permanent aura!
## - Every tree click grants wood. Fishing and leaf rewards follow their daily limits.

const Data = preload("res://scripts/models/game_data.gd")
const Rewards = preload("res://scripts/models/reward_pipeline.gd")
const CampNpcs = preload("res://scripts/models/neighbors/camp_npcs.gd")
const Codex = preload("res://scripts/models/codex/codex.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")

const CAT_NPC_ID := "pet_mikan"
const DEFAULT_FISH_LIMIT := 12
const DEFAULT_LEAF_LIMIT := 6
const DEFAULT_COMBO_EVERY := 4
const MAX_STACK_PER_FISH := 999
const RARITY_ORDER := {"common": 0, "uncommon": 1, "rare": 2, "epic": 3, "legendary": 4}
const RARITY_BOND := {"common": 2, "uncommon": 4, "rare": 7, "epic": 10, "legendary": 15}
const RARITY_ROMANCE := {"common": 0, "uncommon": 1, "rare": 2, "epic": 4, "legendary": 8}

static var _table_cache: Dictionary = {}


static func _table() -> Dictionary:
	if _table_cache.is_empty():
		var res: Resource = load("res://data/camp_forage.json")
		if res != null and res.get("data") is Dictionary:
			_table_cache = res.data
	return _table_cache


static func limits() -> Dictionary:
	var raw: Variant = _table().get("daily_limits", {})
	return raw if raw is Dictionary else {}


static func fish_pool() -> Array:
	var raw: Variant = _table().get("fish_pool", [])
	return raw if raw is Array else []


static func wood_finds() -> Array:
	var raw: Variant = _table().get("wood_finds", [])
	return raw if raw is Array else []


static func fish_by_id(fid: String) -> Dictionary:
	for row in fish_pool():
		if row is Dictionary and String(row.get("id", "")) == fid:
			return row
	return {}


static func wood_by_id(wid: String) -> Dictionary:
	for row in wood_finds():
		if row is Dictionary and String(row.get("id", "")) == wid:
			return row
	return {}


static func valid_fish_ids() -> Dictionary:
	var out := {}
	for row in fish_pool():
		if row is Dictionary:
			out[String(row.get("id", ""))] = true
	return out


static func valid_wood_ids() -> Dictionary:
	var out := {}
	for row in wood_finds():
		if row is Dictionary:
			out[String(row.get("id", ""))] = true
	return out


static func default_state() -> Dictionary:
	return {
		"day": 1,
		"game_chops": 0,
		"real_chops": 0,
		"chop_date": 0,
		"fish_today": 0,
		"leaf_today": 0,
		"fresh_fish": 0,
		"cat_fed_day": 0,
		"wish_day": 0,
		"total_chops": 0,
		"total_catches": 0,
		"caught_species": {},
		"collected_woods": {},
		"fish_bag": {},
		"locked_fish": [],
		"released_kings": [],
		"fish_gifted_day": {},
	}


static func ensure_state(state: Dictionary, day := 1) -> Dictionary:
	if not (state.get("camp_forage") is Dictionary):
		state["camp_forage"] = default_state()
	var block: Dictionary = state["camp_forage"]
	var def := default_state()
	for k in def:
		if not block.has(k):
			block[k] = (def[k] as Dictionary).duplicate(true) if def[k] is Dictionary else ((def[k] as Array).duplicate(true) if def[k] is Array else def[k])
	for dict_k in ["caught_species", "collected_woods", "fish_bag", "fish_gifted_day"]:
		if not (block.get(dict_k) is Dictionary):
			block[dict_k] = {}
	for arr_k in ["locked_fish", "released_kings"]:
		if not (block.get(arr_k) is Array):
			block[arr_k] = []
	# Migrate legacy fresh_fish count into fish_bag if older save had fresh_fish without fish_bag
	var legacy_ff := int(block.get("fresh_fish", 0))
	var bag: Dictionary = block.fish_bag
	if legacy_ff > 0 and bag.is_empty():
		bag["crucian_carp"] = mini(MAX_STACK_PER_FISH, legacy_ff)
	block["fresh_fish"] = _bag_total(bag)
	var day_n := maxi(1, day)
	if int(block.get("day", 1)) != day_n:
		block["day"] = day_n
		block["game_chops"] = 0
		block["fish_today"] = 0
		block["leaf_today"] = 0
	return block


static func _bag_total(bag: Dictionary) -> int:
	var total := 0
	for k in bag:
		total += maxi(0, int(bag[k]))
	return total


static func king_prod_bonus(state: Dictionary) -> float:
	var raw: Variant = state.get("camp_forage", null)
	if not (raw is Dictionary):
		return 0.0
	var kings: Variant = (raw as Dictionary).get("released_kings", [])
	return float((kings as Array).size()) * 0.02 if kings is Array else 0.0


static func fish_sell_price(state: Dictionary, fid: String, sell_bonus_rate := 0.0) -> int:
	var fish := fish_by_id(fid)
	if fish.is_empty():
		return 0
	var camp_lv := maxi(1, int(state.get("camp", 1)))
	var base := maxi(4, int(floor(float(Data.camp_gold(camp_lv)) * 0.35)))
	var raw := maxi(2, roundi(float(base) * float(fish.get("gold_mult", 1.0))))
	return maxi(1, roundi(float(raw) * (1.0 + maxf(0.0, sell_bonus_rate))))


static func is_fish_locked(state: Dictionary, fid: String) -> bool:
	var raw: Variant = state.get("camp_forage", null)
	if not (raw is Dictionary):
		return false
	var locked: Variant = (raw as Dictionary).get("locked_fish", [])
	return locked is Array and (locked as Array).has(fid)


static func best_gift_fish_for(state: Dictionary, npc_id: String) -> String:
	var raw: Variant = state.get("camp_forage", null)
	if not (raw is Dictionary):
		return ""
	var bag: Variant = (raw as Dictionary).get("fish_bag", {})
	if not (bag is Dictionary) or (bag as Dictionary).is_empty():
		return ""
	var locked: Array = (raw as Dictionary).get("locked_fish", []) if (raw as Dictionary).get("locked_fish") is Array else []
	var arch := CampNpcs.Romance.archetype_of(npc_id)
	var best_id := ""
	var best_score := -1
	for k in bag:
		var fid := String(k)
		if int((bag as Dictionary)[k]) <= 0 or locked.has(fid):
			continue
		var fish := fish_by_id(fid)
		if fish.is_empty() or bool(fish.get("is_coffer", false)):
			continue
		var rar := String(fish.get("rarity", "common"))
		var r_rank := int(RARITY_ORDER.get(rar, 0))
		# Avoid auto-picking legendary kings unless nothing else is available
		var score := (10 if r_rank == 4 else (30 + r_rank * 12)) + (10 if (not arch.is_empty() and String(fish.get("likes", "")) == arch) else 0)
		if score > best_score:
			best_score = score
			best_id = fid
	return best_id


static func _weather_tag(weather_id: int) -> String:
	if weather_id in [4, 11, 14, 16, 17, 20, 22, 24, 26]:
		return "snow"
	if weather_id in [5, 8, 9, 10, 32]:
		return "storm"
	if weather_id in [2, 6, 7, 15, 23]:
		return "rain"
	if weather_id in [3, 13]:
		return "fog"
	return "clear"


static func _time_tag(minute: float) -> String:
	var m := fposmod(minute, 1440.0)
	if m < 360.0 or m >= 1140.0:
		return "night"
	if m < 480.0 or m >= 1020.0:
		return "dusk"
	return "day"


static func _pick_rng(state: Dictionary, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	var base := int(state.get("seed", 2026))
	var block: Dictionary = state.get("camp_forage", {})
	var step := int(block.get("total_chops", 0)) * 31 + int(block.get("total_catches", 0)) * 67 + int(block.get("leaf_today", 0)) * 19
	rng.seed = int(abs(base * 131 + step * 97 + salt * 53 + 17))
	return rng


static func _pick_wood_find(season: int, tree_kind: String, rng: RandomNumberGenerator) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for row in wood_finds():
		if not (row is Dictionary):
			continue
		var seasons: Array = row.get("seasons", [])
		var trees: Array = row.get("trees", [])
		if (seasons.is_empty() or seasons.has(season)) and (trees.is_empty() or trees.has(tree_kind)):
			candidates.append(row)
	if candidates.is_empty():
		for row in wood_finds():
			if row is Dictionary and (row.get("seasons", []) as Array).has(season):
				candidates.append(row)
	if candidates.is_empty():
		return {}
	return candidates[rng.randi_range(0, candidates.size() - 1)]


static func _pick_fish(season: int, w_tag: String, t_tag: String, perfect: bool, bountiful: bool, spouse_along: bool, king_count: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool := fish_pool()
	var weighted: Array[Dictionary] = []
	var total_w := 0.0
	var rare_mult := (1.45 if perfect else 1.0) * (1.18 if spouse_along else 1.0) * (1.0 + float(king_count) * 0.03)
	for row in pool:
		if not (row is Dictionary):
			continue
		var rar := String(row.get("rarity", "common"))
		if not bountiful and rar not in ["common", "uncommon"]:
			continue
		var seasons: Array = row.get("seasons", [])
		if not seasons.is_empty() and not seasons.has(season):
			continue
		var weathers: Array = row.get("weather", [])
		if not weathers.is_empty() and not weathers.has(w_tag):
			continue
		var times: Array = row.get("time", [])
		if not times.is_empty() and not times.has(t_tag):
			continue
		var w := float(row.get("weight", 10))
		if rar in ["rare", "epic", "legendary"]:
			w *= rare_mult
		elif perfect and rar == "uncommon":
			w *= 1.20
		weighted.append({"row": row, "w": w})
		total_w += w
	if weighted.is_empty():
		return fish_by_id("crucian_carp")
	var roll := rng.randf() * total_w
	var acc := 0.0
	for item in weighted:
		acc += float(item.w)
		if roll <= acc:
			return item.row
	return weighted.back().row


static func _parse_chop_payload(raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	return {
		"tree": parts[0] if parts.size() >= 1 and not parts[0].is_empty() else "cherry",
		"combo": maxi(1, int(parts[1])) if parts.size() >= 2 else 1,
		"season": clampi(int(parts[2]), 0, 3) if parts.size() >= 3 else 0,
	}


static func _parse_fish_payload(raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	return {
		"perfect": (int(parts[0]) == 1) if parts.size() >= 1 else false,
		"season": clampi(int(parts[1]), 0, 3) if parts.size() >= 2 else 0,
		"weather_id": int(parts[2]) if parts.size() >= 3 else 0,
		"minute": float(parts[3]) if parts.size() >= 4 else 600.0,
		"spouse_along": (int(parts[4]) == 1) if parts.size() >= 5 else false,
	}


static func _record_feedback(block: Dictionary, feedback: Dictionary) -> void:
	block["_feedback_seq"] = int(block.get("_feedback_seq", 0)) + 1
	block["_last_feedback"] = feedback


const GAME_CHOPS := 12
const REAL_CHOPS := 120

static func chop_date() -> int:
	return floori((Time.get_unix_time_from_system() + 28800.0) / 86400.0)

static func chop_offer(state: Dictionary, day: int) -> Dictionary:
	var block: Dictionary = state.get("camp_forage", {})
	var code := &""
	if int(block.get("chop_date", 0)) >= chop_date() and int(block.get("real_chops", 0)) >= REAL_CHOPS:
		code = &"camp.chop_real"
	elif int(block.get("day", 1)) == day and int(block.get("game_chops", 0)) >= GAME_CHOPS:
		code = &"camp.chop_game"
	return {"ok":code == &"", "code":code, "args":[], "cost":0, "gold_cost":0}

static func execute_chop(model: RefCounted, raw_id: String) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var offer := chop_offer(state, day)
	if not offer.ok: return offer
	var today := chop_date()
	if today > int(block.get("chop_date", 0)):
		block.chop_date = today
		block.real_chops = 0
	block.real_chops = int(block.get("real_chops", 0)) + 1
	block.game_chops = int(block.get("game_chops", 0)) + 1
	var p := _parse_chop_payload(raw_id)
	var combo_every := maxi(2, int(limits().get("combo_every", DEFAULT_COMBO_EVERY)))
	block["total_chops"] = int(block.get("total_chops", 0)) + 1
	var is_combo := (int(p.combo) % combo_every) == 0
	var camp_lv := maxi(1, int(state.get("camp", 1)))
	var wood_gain := maxi(1, int(floor(float(Data.camp_wood(camp_lv)) * 0.25)))
	if state.has("five_class"):
		wood_gain = 1 + floori(camp_lv / 3.0)
	if is_combo:
		wood_gain *= 2
	Rewards.credit(state, model.ledger, {"wood": wood_gain}, "forage", {
		"note": GameText.camp_ui("camp_forage.ledger.chop"),
		"day": day,
	})
	var find_entry := {}
	var is_new_find := false
	var rng := _pick_rng(state, 101 + int(p.season))
	var find_chance := 0.42 if is_combo else 0.14
	if rng.randf() < find_chance:
		find_entry = _pick_wood_find(int(p.season), String(p.tree), rng)
		if not find_entry.is_empty():
			var wid := String(find_entry.id)
			var woods: Dictionary = block.collected_woods
			is_new_find = not woods.has(wid)
			woods[wid] = int(woods.get(wid, 0)) + 1
	var feedback := {
		"kind": "chop",
		"game_left": GAME_CHOPS - int(block.game_chops),
		"real_left": REAL_CHOPS - int(block.real_chops),
		"tree": String(p.tree),
		"wood": wood_gain,
		"combo": is_combo,
		"find_id": String(find_entry.get("id", "")),
		"find_name": String(find_entry.get("name", "")),
		"find_color": String(find_entry.get("color", "d9af57")),
		"is_new": is_new_find,
	}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func execute_fish(model: RefCounted, raw_id: String) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var p := _parse_fish_payload(raw_id)
	var cap := int(limits().get("fish_bountiful", DEFAULT_FISH_LIMIT))
	var used := int(block.get("fish_today", 0))
	var bountiful := used < cap
	if bountiful:
		block["fish_today"] = used + 1
	block["total_catches"] = int(block.get("total_catches", 0)) + 1
	var w_tag := _weather_tag(int(p.weather_id))
	var t_tag := _time_tag(float(p.minute))
	var rng := _pick_rng(state, 307 + int(p.weather_id) * 7 + int(p.season))
	var king_cnt := (block.released_kings as Array).size()
	var fish := _pick_fish(int(p.season), w_tag, t_tag, bool(p.perfect), bountiful, bool(p.spouse_along), king_cnt, rng)
	var fid := String(fish.get("id", "crucian_carp"))
	var rar := String(fish.get("rarity", "common"))
	var species: Dictionary = block.caught_species
	var is_new := not species.has(fid)
	species[fid] = int(species.get(fid, 0)) + 1
	# Zero auto-sell: caught fish enters physical fish_bag for Bag / Yorozuya / Gifting / King Release!
	var bag: Dictionary = block.fish_bag
	bag[fid] = mini(MAX_STACK_PER_FISH, int(bag.get(fid, 0)) + 1)
	block["fresh_fish"] = _bag_total(bag)
	var feedback := {
		"kind": "fish",
		"fish_id": fid,
		"fish_name": String(fish.get("name", "")),
		"rarity": rar,
		"color": String(fish.get("color", "b8c4c8")),
		"gold": 0,
		"perfect": bool(p.perfect),
		"bountiful": bountiful,
		"remaining": maxi(0, cap - int(block.fish_today)),
		"is_new": is_new,
		"is_rare_highlight": rar in ["rare", "epic", "legendary"],
		"fresh_fish": int(block.fresh_fish),
		"spouse_along": bool(p.spouse_along),
	}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func sell_fish(model: RefCounted, raw_id: String, sell_bonus_rate := 0.0) -> Dictionary:
	var parts := raw_id.split("@")
	var fid := parts[0] if parts.size() >= 1 else ""
	var req_qty := 1 if parts.size() < 2 else (int(parts[1]) if parts[1].is_valid_int() else 0)
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var bag: Dictionary = block.fish_bag
	var have := int(bag.get(fid, 0))
	if req_qty <= 0 or req_qty > have or (block.locked_fish as Array).has(fid):
		return {"ok": false, "code": &"camp.fish_unavailable"}
	var qty := req_qty
	var unit := fish_sell_price(state, fid, sell_bonus_rate)
	var total := unit * qty
	if have <= qty:
		bag.erase(fid)
	else:
		bag[fid] = have - qty
	block["fresh_fish"] = _bag_total(bag)
	Rewards.credit(state, model.ledger, {"gold": total}, "forage", {
		"note": GameText.camp_ui("camp_forage.ledger.sell"),
		"day": day,
	})
	var feedback := {"kind": "sell", "fish_id": fid, "qty": qty, "gold": total}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func sell_fish_bulk(model: RefCounted, sell_bonus_rate := 0.0) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var bag: Dictionary = block.fish_bag
	var locked: Array = block.locked_fish
	var sold_qty := 0
	var total_gold := 0
	var to_erase: Array[String] = []
	for k in bag:
		var fid := String(k)
		var qty := int(bag[k])
		if qty <= 0 or locked.has(fid):
			continue
		var fish := fish_by_id(fid)
		if String(fish.get("rarity", "common")) not in ["common", "uncommon"]:
			continue
		sold_qty += qty
		total_gold += fish_sell_price(state, fid, sell_bonus_rate) * qty
		to_erase.append(fid)
	if sold_qty <= 0:
		return {"ok": false, "code": &"camp.fish_unavailable"}
	for fid in to_erase:
		bag.erase(fid)
	block["fresh_fish"] = _bag_total(bag)
	Rewards.credit(state, model.ledger, {"gold": total_gold}, "forage", {
		"note": GameText.camp_ui("camp_forage.ledger.sell"),
		"day": day,
	})
	var feedback := {"kind": "sell", "qty": sold_qty, "gold": total_gold}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func toggle_lock_fish(model: RefCounted, fid: String) -> Dictionary:
	if fish_by_id(fid).is_empty():
		return {"ok": false, "code": &"camp.fish_unavailable"}
	var state: Dictionary = model.state
	var block := ensure_state(state, model.journey_day())
	var locked: Array = block.locked_fish
	if locked.has(fid):
		locked.erase(fid)
	else:
		locked.append(fid)
	model.notify_changed()
	return {"ok": true, "code": &"", "locked": locked.has(fid)}


static func open_coffer(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var bag: Dictionary = block.fish_bag
	var have := int(bag.get("driftwood_coffer", 0))
	if have <= 0:
		return {"ok": false, "code": &"camp.fish_unavailable"}
	if have <= 1:
		bag.erase("driftwood_coffer")
	else:
		bag["driftwood_coffer"] = have - 1
	block["fresh_fish"] = _bag_total(bag)
	var camp_lv := maxi(1, int(state.get("camp", 1)))
	var rng := _pick_rng(state, 733 + have)
	var lines: Dictionary = Data.material_lines(state.get("roster", []), camp_lv)
	var mat_keys: Array = lines.keys()
	var mat_id := String(mat_keys[rng.randi_range(0, mat_keys.size() - 1)]) if not mat_keys.is_empty() else "wood"
	var gold_gain := maxi(8, int(floor(float(Data.camp_gold(camp_lv)) * 0.65)))
	var bundle := {"gold": gold_gain}
	var mat_amount := 1
	if mat_id == "wood":
		mat_amount = maxi(2, Data.camp_wood(camp_lv))
		bundle["wood"] = mat_amount
	else:
		bundle["materials"] = {mat_id: mat_amount}
	Rewards.credit(state, model.ledger, bundle, "forage", {
		"note": GameText.camp_ui("camp_forage.ledger.coffer"),
		"day": day,
	})
	var feedback := {"kind": "coffer", "mat_id": mat_id, "mat_amount": mat_amount, "gold": gold_gain}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func release_king_fish(model: RefCounted, fid: String) -> Dictionary:
	var fish := fish_by_id(fid)
	if fish.is_empty() or not bool(fish.get("is_king", false)):
		return {"ok": false, "code": &"camp.fish_unavailable"}
	var state: Dictionary = model.state
	var block := ensure_state(state, model.journey_day())
	var bag: Dictionary = block.fish_bag
	var have := int(bag.get(fid, 0))
	var kings: Array = block.released_kings
	if have <= 0 or kings.has(fid):
		return {"ok": false, "code": &"camp.fish_unavailable"}
	if have <= 1:
		bag.erase(fid)
	else:
		bag[fid] = have - 1
	kings.append(fid)
	block["fresh_fish"] = _bag_total(bag)
	var feedback := {"kind": "release", "fish_id": fid, "fish_name": String(fish.get("name", "")), "color": String(fish.get("color", "f28da8"))}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func gift_fish_availability(state: Dictionary, day: int, raw_id: String) -> Dictionary:
	var parts := raw_id.split("@")
	var npc_id := parts[0] if parts.size() >= 1 else ""
	var fid := parts[1] if parts.size() >= 2 else ""
	var npc := CampNpcs.npc_of(npc_id)
	if npc_id.is_empty() or npc.is_empty():
		return {"ok": false, "code": &"npc.neighbor_missing", "args": [], "cost": 0, "gold_cost": 0}
	if not CampNpcs.is_unlocked(npc_id, int(state.get("camp", 1))):
		return {"ok": false, "code": &"npc.neighbor_level", "args": [int(npc.get("unlock_camp", 1))], "cost": 0, "gold_cost": 0}
	var raw: Variant = state.get("camp_forage", null)
	var read_block: Dictionary = raw if raw is Dictionary else {}
	var day_n := maxi(1, day)
	var gifted_map: Dictionary = read_block.get("fish_gifted_day", {}) if read_block.get("fish_gifted_day") is Dictionary else {}
	if int(gifted_map.get(npc_id, 0)) == day_n:
		return {"ok": false, "code": &"camp.fish_gifted_today", "args": [], "cost": 0, "gold_cost": 0}
	if fid.is_empty():
		fid = best_gift_fish_for(state, npc_id)
	var bag: Dictionary = read_block.get("fish_bag", {}) if read_block.get("fish_bag") is Dictionary else {}
	var locked: Array = read_block.get("locked_fish", []) if read_block.get("locked_fish") is Array else []
	var have := int(bag.get(fid, 0))
	var fish := fish_by_id(fid)
	if fid.is_empty() or have <= 0 or fish.is_empty():
		return {"ok": false, "code": &"camp.no_fresh_fish", "args": [], "cost": 0, "gold_cost": 0}
	if locked.has(fid) or bool(fish.get("is_coffer", false)):
		return {"ok": false, "code": &"camp.fish_unavailable", "args": [], "cost": 0, "gold_cost": 0}
	return {"ok": true, "code": &"", "args": [], "cost": 0, "gold_cost": 0, "npc_id": npc_id, "fish_id": fid}


static func gift_fish_to_npc(model: RefCounted, raw_id: String) -> Dictionary:
	# Format: "<npc_id>" or "<npc_id>@<fish_id>"
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var gate := gift_fish_availability(state, day, raw_id)
	if not bool(gate.ok):
		return {"ok": false, "code": gate.code, "args": gate.args}
	var npc_id := String(gate.npc_id)
	var fid := String(gate.fish_id)
	var fish := fish_by_id(fid)
	var bag: Dictionary = block.fish_bag
	var have := int(bag.get(fid, 0))
	if have <= 1:
		bag.erase(fid)
	else:
		bag[fid] = have - 1
	block["fresh_fish"] = _bag_total(bag)
	var gifted_map: Dictionary = block.fish_gifted_day
	gifted_map[npc_id] = day
	if npc_id == CAT_NPC_ID:
		block["cat_fed_day"] = day
	var rar := String(fish.get("rarity", "common"))
	var bond_gain := int(RARITY_BOND.get(rar, 2))
	var arch := CampNpcs.Romance.archetype_of(npc_id)
	if npc_id == CAT_NPC_ID or (not arch.is_empty() and String(fish.get("likes", "")) == arch):
		bond_gain += 2
	var nb := CampNpcs.ensure_state(state)
	var row := CampNpcs.entry_row(state, npc_id)
	var prev_met := bool(row.get("met", false))
	var prev_bond := int(row.get("bond", 0))
	var prev_level := CampNpcs.bond_level_for(prev_bond)
	row["met"] = true
	row["bond"] = prev_bond + bond_gain
	var next_level := CampNpcs.bond_level_for(int(row["bond"]))
	var rom_gain := 0
	if CampNpcs.Romance.is_romanceable(npc_id) and next_level >= CampNpcs.Romance.UNLOCK_BOND_LEVEL:
		rom_gain = int(RARITY_ROMANCE.get(rar, 0))
		if rom_gain > 0:
			row["romance"] = mini(CampNpcs.Romance.MAX_ROMANCE, int(row.get("romance", 0)) + rom_gain)
	(nb.entries as Dictionary)[npc_id] = row
	Codex.record_neighbor_met(state, npc_id)
	var feedback := {
		"kind": "feed_cat" if npc_id == CAT_NPC_ID else "gift_fish",
		"npc_id": npc_id,
		"npc_name": String(CampNpcs.npc_of(npc_id).get("name", "")),
		"fish_id": fid,
		"fish_name": String(fish.get("name", "")),
		"bond_gain": bond_gain,
		"romance_gain": rom_gain,
		"first_today": true,
		"fresh_fish": int(block.fresh_fish),
	}
	_record_feedback(block, feedback)
	model._check_achievements()
	model.notify_changed()
	return {
		"ok": true,
		"code": &"",
		"forage": feedback,
		"npc_id": npc_id,
		"verb": "gift",
		"raw_verb": "gift_fish",
		"newly_met": not prev_met,
		"bond_delta": bond_gain,
		"bond": int(row["bond"]),
		"bond_level": next_level,
		"bond_title": CampNpcs.bond_title(next_level),
		"leveled_up": next_level > prev_level,
		"romance_delta": rom_gain,
		"romance": int(row.get("romance", 0)),
		"line_day": day,
		"line_index": int(row.get("gifts", 0)) + int(row.get("talks", 0)),
	}


static func execute_feed_cat(model: RefCounted) -> Dictionary:
	return gift_fish_to_npc(model, CAT_NPC_ID)


static func execute_leaf_sweep(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var cap := int(limits().get("leaf_bountiful", DEFAULT_LEAF_LIMIT))
	var used := int(block.get("leaf_today", 0))
	var bountiful := used < cap
	var gold_gain := 0
	var wood_gain := 0
	if bountiful:
		block["leaf_today"] = used + 1
		var rng := _pick_rng(state, 509 + used)
		if rng.randf() < 0.55:
			wood_gain = 1
		else:
			gold_gain = maxi(2, int(floor(float(Data.camp_gold(maxi(1, int(state.get("camp", 1))))) * 0.15)))
		Rewards.credit(state, model.ledger, {"gold": gold_gain, "wood": wood_gain}, "forage", {
			"note": GameText.camp_ui("camp_forage.ledger.leaf"),
			"day": day,
		})
	var feedback := {
		"kind": "leaf",
		"gold": gold_gain,
		"wood": wood_gain,
		"bountiful": bountiful,
		"remaining": maxi(0, cap - int(block.leaf_today)),
	}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func execute_star_wish(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var day: int = model.journey_day()
	var block := ensure_state(state, day)
	var first_today := int(block.get("wish_day", 0)) != day
	var gold_gain := 0
	if first_today:
		block["wish_day"] = day
		gold_gain = maxi(5, int(floor(float(Data.camp_gold(maxi(1, int(state.get("camp", 1))))) * 0.50)))
		Rewards.credit(state, model.ledger, {"gold": gold_gain}, "forage", {
			"note": GameText.camp_ui("camp_forage.ledger.wish"),
			"day": day,
		})
	var feedback := {
		"kind": "wish",
		"gold": gold_gain,
		"first_today": first_today,
	}
	_record_feedback(block, feedback)
	model.notify_changed()
	return {"ok": true, "code": &"", "forage": feedback}


static func snapshot(state: Dictionary, day: int) -> Dictionary:
	var raw: Variant = state.get("camp_forage", null)
	# Nested collections are copied individually below.
	var read_block: Dictionary = raw if raw is Dictionary else default_state()
	var day_n := maxi(1, day)
	var same_day := int(read_block.get("day", 1)) == day_n
	var fish_cap := int(limits().get("fish_bountiful", DEFAULT_FISH_LIMIT))
	var leaf_cap := int(limits().get("leaf_bountiful", DEFAULT_LEAF_LIMIT))
	var fish_used := int(read_block.get("fish_today", 0)) if same_day else 0
	var leaf_used := int(read_block.get("leaf_today", 0)) if same_day else 0
	var game_chops := int(read_block.get("game_chops", 0)) if same_day else 0
	var real_chops := int(read_block.get("real_chops", 0)) if int(read_block.get("chop_date", 0)) >= chop_date() else 0
	var caught: Dictionary = read_block.get("caught_species", {}) if read_block.get("caught_species") is Dictionary else {}
	var woods: Dictionary = read_block.get("collected_woods", {}) if read_block.get("collected_woods") is Dictionary else {}
	var bag: Dictionary = read_block.get("fish_bag", {}) if read_block.get("fish_bag") is Dictionary else {}
	var locked: Array = read_block.get("locked_fish", []) if read_block.get("locked_fish") is Array else []
	var kings: Array = read_block.get("released_kings", []) if read_block.get("released_kings") is Array else []
	var gifted_day: Dictionary = read_block.get("fish_gifted_day", {}) if read_block.get("fish_gifted_day") is Dictionary else {}
	var fresh_cnt := _bag_total(bag)
	return {
		"day": day_n,
		"fish_today": fish_used,
		"fish_cap": fish_cap,
		"fish_remaining": maxi(0, fish_cap - fish_used),
		"leaf_remaining": maxi(0, leaf_cap - leaf_used),
		"fresh_fish": fresh_cnt,
		"fish_bag": bag.duplicate(true),
		"locked_fish": locked.duplicate(true),
		"released_kings": kings.duplicate(true),
		"fish_gifted_day": gifted_day.duplicate(true),
		"king_prod_bonus": float(kings.size()) * 0.02,
		"cat_fed_today": int(read_block.get("cat_fed_day", 0)) == day_n,
		"wish_done_today": int(read_block.get("wish_day", 0)) == day_n,
		"total_chops": int(read_block.get("total_chops", 0)),
		"total_catches": int(read_block.get("total_catches", 0)),
		"caught_species": caught.duplicate(true),
		"caught_count": caught.size(),
		"fish_total": fish_pool().size(),
		"collected_woods": woods.duplicate(true),
		"wood_count": woods.size(),
		"wood_total": wood_finds().size(),
		"game_left": maxi(0, GAME_CHOPS - game_chops),
		"real_left": maxi(0, REAL_CHOPS - real_chops),
		"feedback_seq": int(read_block.get("_feedback_seq", 0)),
		"last_feedback": (read_block.get("_last_feedback", {}) as Dictionary).duplicate(true) if read_block.get("_last_feedback") is Dictionary else {},
	}
