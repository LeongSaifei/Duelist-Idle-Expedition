extends RefCounted
## Desktop foraging (摇林拾薪 / 溪畔闲钓 / 28种实体鱼篓 / 传世放流 / 邻里赠鱼) save slice validator.
const Format = preload("res://scripts/services/save_format.gd")


static func register(registry: Dictionary) -> void:
	registry[&"camp_forage"] = {"validate": validate_slice, "after": []}


static func validate_slice(source: Dictionary, result: Dictionary) -> bool:
	if not source.has("camp_forage"):
		result["camp_forage"] = CampForage.default_state()
		return true
	var block := _validate_block(source.get("camp_forage", null))
	if block.is_empty():
		return false
	result["camp_forage"] = block
	return true


static func _validate_block(source: Variant) -> Dictionary:
	if not (source is Dictionary):
		return {}
	for key in ["day", "cat_fed_day", "wish_day"]:
		if not Format.whole(source.get(key, 0), 0, 10000000):
			return {}
	if not Format.whole(source.get("game_chops", 0), 0, CampForage.GAME_CHOPS): return {}
	if not Format.whole(source.get("real_chops", 0), 0, CampForage.REAL_CHOPS): return {}
	if not Format.whole(source.get("chop_date", 0), 0, 10000000): return {}
	for key in ["fish_today", "leaf_today"]:
		if not Format.whole(source.get(key, 0), 0, 500):
			return {}
	if not Format.whole(source.get("fresh_fish", 0), 0, 100000):
		return {}
	for key in ["total_chops", "total_catches"]:
		if not Format.whole(source.get(key, 0), 0, 10000000):
			return {}
	var valid_fish := CampForage.valid_fish_ids()
	var caught_raw: Variant = source.get("caught_species", {})
	if not (caught_raw is Dictionary):
		return {}
	var caught := {}
	for fid in caught_raw:
		var k := String(fid)
		if not valid_fish.has(k) or not Format.whole(caught_raw[fid], 1, 1000000):
			return {}
		caught[k] = int(caught_raw[fid])
	var bag_raw: Variant = source.get("fish_bag", {})
	if not (bag_raw is Dictionary):
		return {}
	var bag := {}
	for fid in bag_raw:
		var k := String(fid)
		if not valid_fish.has(k) or not Format.whole(bag_raw[fid], 1, CampForage.MAX_STACK_PER_FISH):
			return {}
		bag[k] = int(bag_raw[fid])
	var locked_raw: Variant = source.get("locked_fish", [])
	if not (locked_raw is Array):
		return {}
	var locked: Array = []
	for item in locked_raw:
		var k := String(item)
		if not (item is String) or not valid_fish.has(k) or locked.has(k):
			return {}
		locked.append(k)
	var kings_raw: Variant = source.get("released_kings", [])
	if not (kings_raw is Array):
		return {}
	var kings: Array = []
	for item in kings_raw:
		var k := String(item)
		if not (item is String) or not bool(CampForage.fish_by_id(k).get("is_king", false)) or kings.has(k):
			return {}
		kings.append(k)
	var gifted_raw: Variant = source.get("fish_gifted_day", {})
	if not (gifted_raw is Dictionary):
		return {}
	var gifted := {}
	for nid in gifted_raw:
		if not Format.whole(gifted_raw[nid], 0, 10000000):
			return {}
		gifted[String(nid)] = int(gifted_raw[nid])
	var valid_wood := CampForage.valid_wood_ids()
	var woods_raw: Variant = source.get("collected_woods", {})
	if not (woods_raw is Dictionary):
		return {}
	var woods := {}
	for wid in woods_raw:
		var k := String(wid)
		if not valid_wood.has(k) or not Format.whole(woods_raw[wid], 1, 1000000):
			return {}
		woods[k] = int(woods_raw[wid])
	var total_bag := 0
	for k in bag:
		total_bag += int(bag[k])
	return {
		"day": maxi(1, int(source.get("day", 1))),
		"game_chops": int(source.get("game_chops", 0)),
		"real_chops": int(source.get("real_chops", 0)),
		"chop_date": int(source.get("chop_date", 0)),
		"fish_today": int(source.get("fish_today", 0)),
		"leaf_today": int(source.get("leaf_today", 0)),
		"fresh_fish": total_bag if not bag.is_empty() else int(source.get("fresh_fish", 0)),
		"cat_fed_day": int(source.get("cat_fed_day", 0)),
		"wish_day": int(source.get("wish_day", 0)),
		"total_chops": int(source.get("total_chops", 0)),
		"total_catches": int(source.get("total_catches", 0)),
		"caught_species": caught,
		"collected_woods": woods,
		"fish_bag": bag,
		"locked_fish": locked,
		"released_kings": kings,
		"fish_gifted_day": gifted,
	}
