extends RefCounted
## 「器物卷」全仓物品图鉴目录与状态投影适配器（Codex 7.0）
## 商品从 BagShop 定义生成，资材及锻件补充各自的专属条目。
## 运行时直接读取 presentation.bag / presentation.forge / presentation.material_rows 实时推导
## 「持有（owned）/ 曾得（discovered）/ 未拥（unowned）」三阶收录态与当前持有数、估值、来源线索。

const BagShop = preload("res://scripts/models/workshop/bag_shop.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const CampNpcFestivals = preload("res://scripts/models/neighbors/camp_npc_festivals.gd")

const CATEGORY_ORDER := ["all", "materials", "supplies", "gifts", "trinkets", "curios", "spoils", "gear"]
static var CATEGORY_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_item_catalog.category_labels"])
static var SEASON_NAMES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_item_catalog.season_names"])

static var RARITY_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_item_catalog.rarity_labels"])
const RARITY_COLORS := {
	"common": Color("7d6b56"),
	"uncommon": Color("466b43"),
	"rare": Color("486d8f"),
	"epic": Color("a8422b"),
}

## 资材列在商品之前，锻件列在商品之后。
static var _materials := [
	# ── 资材（7）──
	{"id": "wood", "kind": "material", "icon_id": "wood", "name": Glossary.RESOURCES["wood"], "category": "materials", "rarity": "common",
		"source": GameText.codex_ui("codex_item_catalog.catalog.wood.source"), "jump": "bag",
		"short": GameText.codex_ui("codex_item_catalog.catalog.wood.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["wood"]},
	{"id": "iron", "kind": "material", "icon_id": "iron", "name": Glossary.RESOURCES["iron"], "category": "materials", "rarity": "uncommon",
		"source": GameText.codex_ui("codex_item_catalog.catalog.iron.source"), "jump": "forge",
		"short": GameText.codex_ui("codex_item_catalog.catalog.iron.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["iron"]},
	{"id": "hide", "kind": "material", "icon_id": "hide", "name": Glossary.RESOURCES["hide"], "category": "materials", "rarity": "uncommon",
		"source": GameText.codex_ui("codex_item_catalog.catalog.hide.source"), "jump": "forge",
		"short": GameText.codex_ui("codex_item_catalog.catalog.hide.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["hide"]},
	{"id": "dust", "kind": "material", "icon_id": "dust", "name": Glossary.RESOURCES["dust"], "category": "materials", "rarity": "uncommon",
		"source": GameText.codex_ui("codex_item_catalog.catalog.dust.source"), "jump": "forge",
		"short": GameText.codex_ui("codex_item_catalog.catalog.dust.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["dust"]},
	{"id": "ash", "kind": "material", "icon_id": "ash", "name": Glossary.RESOURCES["ash"], "category": "materials", "rarity": "uncommon",
		"source": GameText.codex_ui("codex_item_catalog.catalog.ash.source"), "jump": "forge",
		"short": GameText.codex_ui("codex_item_catalog.catalog.ash.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["ash"]},
	{"id": "amber", "kind": "material", "icon_id": "amber", "name": Glossary.RESOURCES["amber"], "category": "materials", "rarity": "uncommon",
		"source": GameText.codex_ui("codex_item_catalog.catalog.amber.source"), "jump": "forge",
		"short": GameText.codex_ui("codex_item_catalog.catalog.amber.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["amber"]},
	{"id": "metal", "kind": "material", "icon_id": "metal", "name": Glossary.RESOURCES["metals"], "category": "materials", "rarity": "epic",
		"source": GameText.codex_ui("codex_item_catalog.catalog.metal.source"), "jump": "bag",
		"short": GameText.codex_ui("codex_item_catalog.catalog.metal.short"),
		"desc": CopyCatalog.MATERIAL_DESCS["metal"]},

]

const GameplayCatalog = preload("res://scripts/models/gameplay_catalog.gd")


static func _gear_entries() -> Array:
	var entries := []
	for section: String in ["inscriptions", "oils"]:
		var inscription := section == "inscriptions"
		for row: Dictionary in GameplayCatalog.table("forge_workshop", section, []):
			var id := ("ins_" if inscription else "oil_") + String(row.id)
			var camp := int(row.get("camp", 2))
			var entry := {
				"id": id, "icon_id": id, "name": row.name, "category": "gear", "camp": camp,
				"kind": "inscription" if inscription else "oil",
				"rarity": "rare" if camp >= 2 else "uncommon", "jump": "forge",
				"source": row.codex_source, "short": row.codex_short, "desc": row.desc,
			}
			entry["forge_kind" if inscription else "oil_id"] = row.id
			entries.append(entry)
	return entries


static var _catalog: Array = []
static var CATALOG: Array:
	get:
		if _catalog.is_empty():
			var items: Array = BagShop.ITEMS.duplicate()
			items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.codex_order < b.codex_order)
			_catalog.append_array(_materials)
			for item: Dictionary in items:
				var entry := item.duplicate()
				entry.merge({"kind": "item", "icon_id": String(item.get("icon_id", item.id)), "jump": item.codex_jump,
					"source": item.codex_source, "short": item.codex_short}, true)
				_catalog.append(entry)
			_catalog.append_array(_gear_entries())
		return _catalog


static func total_count() -> int:
	return CATALOG.size()


static func resolve_entries(presentation: Dictionary) -> Array[Dictionary]:
	var bag: Dictionary = presentation.get("bag", {})
	var forge: Dictionary = presentation.get("forge", {})

	# 1. Build live lookup maps from BagShop.snapshot_bag(), ForgeWorkshop.snapshot(), and base presentation
	var slot_by_id := {}
	var discovered_map := {}
	for d_id in bag.get("discovered", []):
		discovered_map[String(d_id)] = true
	for s_id in bag.get("seasonal_discovered_ids", []):
		discovered_map[String(s_id)] = true

	var ins_counts := {}
	var ins_max_tier := {}
	var ins_owners := {}
	for sl in bag.get("slots", []):
		var slot: Dictionary = sl
		var skind := String(slot.get("kind", ""))
		var sid := String(slot.get("id", ""))
		if skind == "inscription":
			ins_counts[sid] = int(ins_counts.get(sid, 0)) + 1
			ins_max_tier[sid] = maxi(int(ins_max_tier.get(sid, 0)), int(slot.get("tier", 1)))
			var own := String(slot.get("owner_name", ""))
			if not own.is_empty() and not ins_owners.has(sid):
				ins_owners[sid] = own
		elif skind == "oil":
			slot_by_id["oil_" + sid] = slot
		else:
			slot_by_id[sid] = slot

	# Also read ForgeWorkshop snapshot directly (covers equipped/rack inscriptions and active team oils)
	for ins in forge.get("rack", []):
		var row: Dictionary = ins
		var kind := String(row.get("kind", ""))
		if not ins_counts.has(kind):
			ins_counts[kind] = 0
		if bag.is_empty():
			ins_counts[kind] = int(ins_counts.get(kind, 0)) + 1
		ins_max_tier[kind] = maxi(int(ins_max_tier.get(kind, 0)), int(row.get("tier", 1)))
		var own := String(row.get("owner_name", ""))
		if not own.is_empty() and not ins_owners.has(kind):
			ins_owners[kind] = own

	var oil_stocks := {}
	for oil in forge.get("oils", []):
		var orow: Dictionary = oil
		var oid := String(orow.get("id", ""))
		oil_stocks[oid] = maxi(int(oil_stocks.get(oid, 0)), int(orow.get("stock", 0)))
	for toil in forge.get("team_oils", []):
		var trow: Dictionary = toil
		var oid := String(trow.get("id", ""))
		if not oid.is_empty() and int(trow.get("charges", 0)) > 0:
			discovered_map["oil_" + oid] = true

	# Fallback material quantities from base GameModel.snapshot() (works even without bag_shop)
	var base_mats := {
		"wood": int(presentation.get("wood", 0)),
		"metal": int(presentation.get("metals", 0)),
		"iron": int(presentation.get("iron", 0)),
	}
	for mrow in presentation.get("material_rows", []):
		var md: Dictionary = mrow
		var mid := String(md.get("id", ""))
		base_mats[mid] = maxi(int(base_mats.get(mid, 0)), int(md.get("amount", 0)))

	# 2. Project every catalog entry into unified read-only Codex rows
	var out: Array[Dictionary] = []
	for i in CATALOG.size():
		var spec: Dictionary = CATALOG[i]
		if spec.id == "metal":
			spec = spec.duplicate()
			spec.desc = CopyCatalog.material_desc("metal", CopyFormat.duration_words(Data.METAL_PERIOD))
		var cid := String(spec.id)
		var kind := String(spec.kind)
		var qty := 0
		var discovered := false
		var sell_unit := int(spec.get("sell_base", 0))
		var live_desc := String(spec.desc)
		var extra_meta := ""

		if kind == "material":
			if slot_by_id.has(cid):
				var srow: Dictionary = slot_by_id[cid]
				qty = int(srow.get("qty", 0))
				sell_unit = int(srow.get("sell_unit", sell_unit))
			else:
				qty = int(base_mats.get(cid, 0))
		elif kind == "item":
			if live_desc.contains("{amount}"):
				live_desc = BagShop.item_description(spec, int((presentation.get("camp", {}) as Dictionary).get("level", 1)))
			if slot_by_id.has(cid):
				var srow: Dictionary = slot_by_id[cid]
				qty = int(srow.get("qty", 0))
				sell_unit = int(srow.get("sell_unit", sell_unit))
				var dtxt := String(srow.get("desc", ""))
				if not dtxt.is_empty():
					live_desc = dtxt
			discovered = discovered_map.has(cid)
			if String(spec.get("category", "")) == "trinkets":
				var meta_parts: Array[String] = []
				var fest_id := String(spec.get("festival_id", ""))
				if not fest_id.is_empty():
					var fn := CampNpcFestivals.festival_name(fest_id)
					if not fn.is_empty():
						meta_parts.append(CopyFormat.meta(GameText.codex_ui("codex_v10.meta.festival"), fn))
				var fav_id := String(spec.get("fav_recipient", ""))
				if not fav_id.is_empty():
					var fav_name := String(GameplayCatalog.neighbor(fav_id).get("name", ""))
					if not fav_name.is_empty():
						meta_parts.append(CopyFormat.meta(GameText.codex_ui("codex_v10.meta.fav_recipient"), fav_name))
				if bool(spec.get("displayable", false)):
					meta_parts.append(GameText.codex_ui("codex_v10.meta.displayable"))
				extra_meta = CopyFormat.join_meta(meta_parts)
		elif kind == "inscription":
			var fkind := String(spec.get("forge_kind", ""))
			qty = int(ins_counts.get(fkind, 0))
			var mt := int(ins_max_tier.get(fkind, 0))
			if mt > 0:
				var romans: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ"]
				extra_meta = GameText.codex_ui("codex_item_catalog.resolve_entries.extra_meta") % romans[clampi(mt - 1, 0, 2)]
				if ins_owners.has(fkind):
					extra_meta += GameText.codex_ui("codex_item_catalog.resolve_entries") % String(ins_owners[fkind])
		elif kind == "oil":
			var oid := String(spec.get("oil_id", ""))
			qty = int(oil_stocks.get(oid, 0))
			if slot_by_id.has(cid):
				qty = maxi(qty, int((slot_by_id[cid] as Dictionary).get("qty", 0)))
			discovered = discovered_map.has(cid)

		var state := CodexContract.STATE_OWNED if qty > 0 else (CodexContract.STATE_DISCOVERED if discovered else CodexContract.STATE_UNOWNED)
		var season_idx := int(spec.get("season", -1))
		var season_tag := (GameText.codex_ui("codex_item_catalog.resolve_entries.season_tag") % SEASON_NAMES[season_idx]) if (season_idx >= 0 and season_idx < SEASON_NAMES.size()) else ""

		out.append({
			"serial": i + 1,
			"id": cid,
			"kind": kind,
			"icon_id": String(spec.icon_id),
			"name": String(spec.name),
			"category": String(spec.category),
			"rarity": String(spec.rarity),
			"season": season_idx,
			"season_tag": season_tag,
			"qty": qty,
			"state": state,
			"owned": state == CodexContract.STATE_OWNED,
			"collected": state != CodexContract.STATE_UNOWNED,
			"sell_unit": sell_unit,
			"buy_base": int(spec.get("buy_base", 0)),
			"source": String(spec.source),
			"jump": String(spec.jump),
			"short": String(spec.short),
			"desc": live_desc,
			"extra_meta": extra_meta,
			"giver_npc": String(spec.get("giver_npc", "")),
			"fav_recipient": String(spec.get("fav_recipient", "")),
			"festival_id": String(spec.get("festival_id", "")),
			"displayable": bool(spec.get("displayable", false)),
			"osuzu_note": String(spec.get("osuzu_note", "")),
		})
	return out


static func summary_counts(entries: Array[Dictionary]) -> Dictionary:
	var owned := 0
	var discovered := 0
	var unowned := 0
	for e in entries:
		var st := String(e.get("state", CodexContract.STATE_UNOWNED))
		if st == CodexContract.STATE_OWNED:
			owned += 1
		elif st == CodexContract.STATE_DISCOVERED:
			discovered += 1
		else:
			unowned += 1
	return {
		"owned": owned,
		"discovered": discovered,
		"collected": owned + discovered,
		"unowned": unowned,
		"total": entries.size(),
	}
