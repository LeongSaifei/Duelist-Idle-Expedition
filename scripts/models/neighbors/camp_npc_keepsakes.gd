extends RefCounted
## 36 位满级挚友（Lv.5「挚友」）专属收藏信物目录与双层混合效果引擎（无场景树依赖）。
## - 第一层（收藏常驻光环）：只要收进行囊即永久生效微幅轻松挂机/生活品质加成，全收集有扎实底蕴；
## - 第二层（随身佩带，最多 3 件）：激活高辨识度生活品质特技（营产/沙漏/商铺/锻造/寻珍/茶兴），少扰动战斗数值平衡。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")

const MAX_EQUIPPED := 3
const REQUIRED_BOND_LEVEL := 5

## 36 位具名邻里专属收藏信物（顺序与 CampNpcs.NPCS 一一对应，绝不可在商铺出售）
static var KEEPSAKES: Array = Catalog.table("camp_npcs", "keepsakes", Catalog.EMPTY_ARRAY)


static var _by_id: Dictionary = {}
static var _by_npc: Dictionary = {}


static func _ensure_index() -> void:
	if not _by_id.is_empty():
		return
	for entry: Dictionary in KEEPSAKES:
		_by_id[String(entry.id)] = entry
		_by_npc[String(entry.npc_id)] = entry


static func keepsake_of_npc(npc_id: String) -> Dictionary:
	_ensure_index()
	return _by_npc.get(npc_id, {})


static func keepsake_of_id(ks_id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(ks_id, {})


static func is_known(ks_id: String) -> bool:
	_ensure_index()
	return _by_id.has(ks_id)


static func owned_ids(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var block: Variant = state.get("npc_bonds", {})
	if not block is Dictionary:
		return out
	var raw: Variant = (block as Dictionary).get("keepsakes", [])
	if raw is Array:
		for item in raw:
			var sid := String(item)
			if is_known(sid) and not out.has(sid):
				out.append(sid)
	return out


static func equipped_ids(state: Dictionary) -> Array[String]:
	var owned := owned_ids(state)
	var out: Array[String] = []
	var block: Variant = state.get("npc_bonds", {})
	if not block is Dictionary:
		return out
	var raw: Variant = (block as Dictionary).get("equipped_keepsakes", [])
	if raw is Array:
		for item in raw:
			var sid := String(item)
			if owned.has(sid) and not out.has(sid):
				out.append(sid)
				if out.size() >= MAX_EQUIPPED:
					break
	return out


static func is_owned(state: Dictionary, ks_id: String) -> bool:
	return owned_ids(state).has(ks_id)


static func is_npc_claimed(state: Dictionary, npc_id: String) -> bool:
	var ks := keepsake_of_npc(npc_id)
	return not ks.is_empty() and is_owned(state, String(ks.id))


static func is_equipped(state: Dictionary, ks_id: String) -> bool:
	return equipped_ids(state).has(ks_id)


static func can_claim_for(state: Dictionary, npc_id: String, bond_level: int) -> bool:
	if bond_level < REQUIRED_BOND_LEVEL:
		return false
	var ks := keepsake_of_npc(npc_id)
	if ks.is_empty():
		return false
	return not is_owned(state, String(ks.id))


## 汇总当前全部已收录信物的「收藏常驻光环」+ 最多 3 件「随身佩带特技」总加成（带合理软上限）
static func total_bonuses(state: Dictionary) -> Dictionary:
	var totals := {}
	for key in Catalog.KEEPSAKE_BONUS_KEYS:
		totals[key] = 0.0
	var owned := owned_ids(state)
	if owned.is_empty():
		return totals
	var eq := equipped_ids(state)
	for ks_id in owned:
		var ks := keepsake_of_id(ks_id)
		if ks.is_empty():
			continue
		var pk := String(ks.get("passive_key", ""))
		if totals.has(pk):
			totals[pk] = float(totals[pk]) + float(ks.get("passive_val", 0.0))
		if eq.has(ks_id):
			var ek := String(ks.get("equip_key", ""))
			if totals.has(ek):
				totals[ek] = float(totals[ek]) + float(ks.get("equip_val", 0.0))

	# Cozy, balanced caps across full 36-keepsake collection + 3 equipped perks
	totals["camp_prod"] = minf(0.35, float(totals["camp_prod"]))
	totals["mat_prod"] = minf(0.35, float(totals["mat_prod"]))
	totals["metal_speed"] = minf(0.35, float(totals["metal_speed"]))
	totals["sandglass_bonus"] = minf(0.45, float(totals["sandglass_bonus"]))
	totals["forge_discount"] = minf(0.20, float(totals["forge_discount"]))
	totals["shop_buy_disc"] = minf(0.15, float(totals["shop_buy_disc"]))
	totals["shop_sell_bonus"] = minf(0.25, float(totals["shop_sell_bonus"]))
	totals["restock_disc"] = minf(0.40, float(totals["restock_disc"]))
	totals["expedition_loot"] = minf(0.30, float(totals["expedition_loot"]))
	totals["curio_drop"] = minf(0.60, float(totals["curio_drop"]))
	totals["scavenge_chance"] = minf(0.40, float(totals["scavenge_chance"]))
	totals["bond_gain"] = minf(0.40, float(totals["bond_gain"]))
	totals["tea_spirit_max"] = minf(2.0, float(totals["tea_spirit_max"]))
	totals["rumor_cap"] = minf(2.0, float(totals["rumor_cap"]))
	totals["dilemma_cap"] = minf(1.0, float(totals["dilemma_cap"]))
	totals["tea_party_wood_disc"] = minf(6.0, float(totals["tea_party_wood_disc"]))
	return totals


## 返回当前全部生效（常驻 + 随身佩带）信物加成的精简中文标签列表（纯模型层格式化，供行囊与面板展示）
static func active_bonus_summary(state: Dictionary) -> Array[String]:
	return format_bonuses(total_bonuses(state))


static func format_bonuses(totals: Dictionary) -> Array[String]:
	var specs := [
		["tea_spirit_max", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses"), "int", "+"],
		["camp_prod", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_2"), "pct", "+"],
		["mat_prod", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_3"), "pct", "+"],
		["metal_speed", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_4"), "pct", "+"],
		["forge_discount", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_5"), "pct", "−"],
		["shop_buy_disc", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_6"), "pct", "−"],
		["shop_sell_bonus", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_7"), "pct", "+"],
		["restock_disc", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_8"), "pct", "−"],
		["sandglass_bonus", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_9"), "pct", "+"],
		["expedition_loot", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_10"), "pct", "+"],
		["curio_drop", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_11"), "pct", "+"],
		["scavenge_chance", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_12"), "pct", "+"],
		["bond_gain", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_13"), "text", ""],
		["rumor_cap", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_14"), "int", "+"],
		["dilemma_cap", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_15"), "int", "+"],
		["tea_party_wood_disc", GameText.npc_interactions("camp_npc_keepsakes.format_bonuses_16"), "int", "−"],
	]
	var out: Array[String] = []
	for sp: Array in specs:
		var k := String(sp[0])
		var lbl := String(sp[1])
		var mode := String(sp[2])
		var sign_ch := String(sp[3])
		var v := float(totals.get(k, 0.0))
		if v <= 0.0001:
			continue
		if mode == "text":
			out.append(lbl)
		elif mode == "int":
			out.append("%s %s%d" % [lbl, sign_ch, int(round(v))])
		else:
			var pct := v * 100.0
			var num_txt := ("%d%%" % int(round(pct))) if absf(pct - round(pct)) < 0.05 else ("%.1f%%" % pct)
			out.append("%s %s%s" % [lbl, sign_ch, num_txt])
	return out


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_by_id.clear()
	_by_npc.clear()
