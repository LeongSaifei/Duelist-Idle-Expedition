extends RefCounted
## Loads and validates authored gameplay tables once per process.
const ProgressMetrics = preload("res://data/progress_metrics.json")
const ItemEffects = preload("res://scripts/contracts/item_effects.gd")
const SchemaCheck = preload("res://scripts/contracts/catalog_schema.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ExpeditionCatalog = preload("res://scripts/models/expedition/expedition_catalog.gd")
const StageFiles = preload("res://scripts/models/expedition/expedition_stage_files.gd")
const Names = preload("res://scripts/models/roster/character_names.gd")
const EMPTY_ARRAY := []
const EMPTY_DICTIONARY := {}
const TABLE_FILES := ["camp_npcs", "camp_npc_stories", "bag_shop", "game_balance", "forge_workshop", "expedition"]
const INSCRIPTION_TIER_COUNT := 3
const DOCTRINE_LEVEL_COUNT := 5
const TEAM_OIL_CHARGE_LIMIT := 6
const KEEPSAKE_BONUS_KEYS := [
	"camp_prod", "mat_prod", "metal_speed", "sandglass_bonus", "forge_discount",
	"shop_buy_disc", "shop_sell_bonus", "restock_disc", "expedition_loot", "curio_drop",
	"scavenge_chance", "bond_gain", "tea_spirit_max", "rumor_cap", "dilemma_cap", "tea_party_wood_disc",
]

static var _tables: Dictionary = {}
static var _errors: Array[String] = []
static var _loaded := false


static func table(group: String, key: String, fallback: Variant) -> Variant:
	return tables(group).get(key, fallback)


static func tables(group: String) -> Dictionary:
	_load()
	return _tables.get(group, EMPTY_DICTIONARY)


static func neighbor(id: String) -> Dictionary:
	return table("camp_npcs", "by_id", EMPTY_DICTIONARY).get(id, EMPTY_DICTIONARY)


static func validation_errors() -> Array[String]:
	_load()
	return _errors.duplicate()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var schema := _read("res://data/gameplay_schema.json")
	if schema.is_empty():
		return
	for group: String in TABLE_FILES:
		var path := ExpeditionCatalog.CAMPAIGN_PATH if group == "expedition" else "res://data/%s.json" % group
		var data := _read(path)
		if data.is_empty():
			continue
		if data.get("schema_version") != 1:
			_errors.append(path + ": unsupported schema_version")
			continue
		data.erase("schema_version")
		var error_count := _errors.size()
		SchemaCheck.check(data, schema.get(group), path, _errors)
		if _errors.size() == error_count:
			_tables[group] = data
	if not _errors.is_empty():
		return
	_tables.expedition_layouts = StageFiles.prepare(_tables.expedition,
		_read(ExpeditionCatalog.LAYOUTS_PATH), _errors, schema.expedition_wave)
	if not _errors.is_empty():
		return
	_bind_names()
	_resolve_description_terms()
	_check_references()
	for group: Dictionary in _tables.values():
		freeze(group)


static func _read(path: String) -> Dictionary:
	var parser := JSON.new()
	if not FileAccess.file_exists(path):
		_errors.append(path + ": missing file")
	elif parser.parse(FileAccess.get_file_as_string(path)) != OK:
		_errors.append("%s:%d: %s" % [path, parser.get_error_line(), parser.get_error_message()])
	elif parser.data is Dictionary and not parser.data.is_empty():
		return parser.data
	else:
		_errors.append(path + ": expected a non-empty object")
	return {}


## Schema nodes describe a primitive, an array of one item shape, or object fields.
## A '?' suffix marks optional fields. '*' describes a map of uniform values.
static func _resolve_description_terms() -> void:
	var fields := {
		"bag_shop": {"items": ["short", "use_label", "codex_source", "codex_short"], "curio_sets": ["text"]},
		"forge_workshop": {"inscriptions": ["subtitle", "codex_source", "codex_short"], "doctrines": ["subtitle"], "oils": ["subtitle", "codex_source", "codex_short"]},
		"game_balance": {"achievements": ["desc"], "collection_milestones": ["desc"], "achievement_stages": ["note"]},
	}
	for catalog in fields:
		for group in fields[catalog]:
			for row: Dictionary in _tables[catalog][group]:
				for field: String in fields[catalog][group]:
					if row.has(field):
						row[field] = Glossary.resolve_copy(row[field])

	_tables.camp_npcs = Glossary.resolve_copy_data(_tables.camp_npcs)


static func _bind_names() -> void:
	for row: Dictionary in _tables.bag_shop.items:
		row.desc = CopyCatalog.item_desc(row.id)
	_tables.game_balance.characters_by_job = Names.recruits_by_job()
	for row: Dictionary in _tables.game_balance.heroes:
		_bind(row, "name", row.visual_id, Names.NAMES, "game_balance")
		_bind(row, "job", row.id, Glossary.JOBS, "game_balance")

	var forge: Dictionary = _tables.forge_workshop
	for row: Dictionary in forge.inscriptions:
		_bind(row, "name", row.id, Glossary.INSCRIPTIONS, "forge_workshop/inscriptions")
		_bind(row, "desc", row.id, CopyCatalog.INSCRIPTION_DESCS, "forge_workshop/inscriptions")
	for row: Dictionary in forge.doctrines:
		_bind(row, "name", row.id, Glossary.DOCTRINES, "forge_workshop/doctrines")
		_bind(row, "desc", row.id, CopyCatalog.DOCTRINE_DESCS, "forge_workshop/doctrines")
	for row: Dictionary in forge.oils:
		_bind(row, "name", row.id, Glossary.OILS, "forge_workshop/oils")
		_bind(row, "desc", row.id, CopyCatalog.OIL_DESCS, "forge_workshop/oils")


static func _bind(row: Dictionary, field: String, key: String, source: Dictionary, group: String) -> void:
	if not source.has(key):
		_errors.append("%s/%s/%s: unknown reference %s" % [group, row.id, field, key])
	row[field] = source.get(key, "")


static func _ids(rows: Array, path: String, key := "id") -> Dictionary:
	var result := {}
	for row: Dictionary in rows:
		var id: Variant = row[key]
		if (id is String and id.is_empty()) or result.has(id):
			_errors.append("%s: empty or duplicate %s %s" % [path, key, id])
		result[id] = true
	return result


static func _same_ids(actual: Dictionary, expected: Dictionary, path: String) -> void:
	if actual.size() != expected.size() or not actual.has_all(expected.keys()):
		_errors.append(path + ": unexpected or missing IDs")


static func _check_references() -> void:
	var npc: Dictionary = _tables.camp_npcs
	var neighbors := _ids(npc.neighbors, "camp_npcs/neighbors")
	var groups := Glossary.NPC_GROUP_NAMES
	_same_ids(npc.wake_grumbles, groups, "camp_npcs/wake_grumbles")
	_same_ids(npc.charm_profiles, groups, "camp_npcs/charm_profiles")
	for kind: String in npc.news_lines:
		_same_ids(npc.news_lines[kind], groups, "camp_npcs/news_lines/" + kind)
	npc.by_id = {}
	for row: Dictionary in npc.neighbors:
		npc.by_id[row.id] = row
		if not groups.has(row.group):
			_errors.append("camp_npcs/neighbors/%s: unknown group %s" % [row.id, row.group])
		if row.bond_lines.size() != 5:
			_errors.append("camp_npcs/neighbors/%s/bond_lines: expected five lines" % row.id)
		for venue: String in row.get("venue_acts", {}):
			if not npc.venues.has(venue):
				_errors.append("camp_npcs/neighbors/%s: unknown venue %s" % [row.id, venue])
	_ids(npc.social_pairs, "camp_npcs/social_pairs")
	for pair: Dictionary in npc.social_pairs:
		if pair.a == pair.b or not neighbors.has_all([pair.a, pair.b]):
			_errors.append("camp_npcs/social_pairs/%s: invalid participants" % pair.id)
	_same_ids(_ids(npc.keepsakes, "camp_npcs/keepsakes"), Glossary.KEEPSAKES, "camp_npcs/keepsakes")
	var owners := _ids(npc.keepsakes, "camp_npcs/keepsakes", "npc_id")
	if not neighbors.has_all(owners.keys()):
		_errors.append("camp_npcs/keepsakes: unknown neighbor")
	for row: Dictionary in npc.keepsakes:
		if not Color.html_is_valid(row.pal_main) or not Color.html_is_valid(row.pal_trim):
			_errors.append("camp_npcs/keepsakes/%s: invalid palette" % row.id)
		for field in ["passive_key", "equip_key"]:
			if not KEEPSAKE_BONUS_KEYS.has(row[field]):
				_errors.append("camp_npcs/keepsakes/%s/%s: unknown bonus" % [row.id, field])
	for venue: String in npc.venue_defaults:
		if not npc.venues.has(venue):
			_errors.append("camp_npcs/venue_interactions/%s: unknown venue" % venue)
	_check_neighbor_events(npc)
	var shop: Dictionary = _tables.bag_shop
	var items := _ids(shop.items, "bag_shop/items")
	_same_ids(items, Glossary.ITEMS, "bag_shop/items")
	var curios := {}
	for item: Dictionary in shop.items:
		if ItemEffects.spec(item.use_kind).is_empty():
			_errors.append("bag_shop/items/%s: unknown effect %s" % [item.id, item.use_kind])
		if not ItemEffects.validate_args(item.use_kind, item.get("effect_args", {})):
			_errors.append("bag_shop/items/%s: invalid effect arguments" % item.id)
		if item.category == "curios" or bool(item.get("displayable", false)):
			curios[item.id] = true
		if item.buy_base < 0 or item.sell_base < 0 or item.camp < 1:
			_errors.append("bag_shop/items/%s: invalid price or camp level" % item.id)
		if item.codex_jump not in ["shop", "bag", "expedition", "forge", "camp"] or str(item.codex_source).is_empty() or str(item.codex_short).is_empty():
			_errors.append("bag_shop/items/%s: missing codex presentation or unknown jump target" % item.id)
	_same_ids(shop.curio_display_effects, curios, "bag_shop/curio_display_effects")
	for key in ["material_discount", "curio_discount"]:
		if shop.rules[key].size() != 2:
			_errors.append("bag_shop/rules/%s: expected two discount options" % key)
	_ids(shop.curio_sets, "bag_shop/curio_sets")
	for row: Dictionary in shop.curio_sets:
		if row.min_count < 1 or row.min_count > row.members.size() or not curios.has_all(row.members):
			_errors.append("bag_shop/curio_sets/%s: invalid members or min_count" % row.id)
	var balance: Dictionary = _tables.game_balance
	var heroes := _ids(balance.heroes, "game_balance/heroes")
	_same_ids(balance.specs, heroes, "game_balance/specs")
	_same_ids(balance.hero_cost, heroes, "game_balance/hero_cost")
	_same_ids(balance.characters_by_job, heroes, "game_balance/characters_by_job")
	var visuals := {}
	for hero: String in balance.characters_by_job:
		if balance.characters_by_job[hero].is_empty():
			_errors.append("game_balance/characters_by_job/%s: expected at least one visual" % hero)
		for visual: String in balance.characters_by_job[hero]:
			if not Names.NAMES.has(visual) or visuals.has(visual):
				_errors.append("game_balance/characters_by_job/%s: unknown or duplicate visual %s" % [hero, visual])
			visuals[visual] = true
	if balance.hire_names.is_empty() or balance.hire_names.has(""):
		_errors.append("game_balance/hire_names: expected non-empty names")
	for hero: String in balance.specs:
		_ids(balance.specs[hero], "game_balance/specs/" + hero)
	for hero: String in balance.unlocks:
		if not heroes.has_all([hero, balance.unlocks[hero].of]):
			_errors.append("game_balance/unlocks/%s: unknown hero reference" % hero)
	var tiers := _ids(balance.talent_tiers, "game_balance/talent_tiers")
	_same_ids(balance.talent_cost_bonus, tiers, "game_balance/talent_cost_bonus")
	var stages := _ids(balance.achievement_stages, "game_balance/achievement_stages")
	_ids(balance.achievements, "game_balance/achievements")
	_ids(balance.collection_milestones, "game_balance/collection_milestones")
	for milestone: Dictionary in balance.collection_milestones:
		if ProgressMetrics.data.get(milestone.kind, {}).get("mode") != "collection":
			_errors.append("game_balance/collection_milestones/%s: unknown collection metric" % milestone.id)

	for achievement: Dictionary in balance.achievements:
		var mode: String = ProgressMetrics.data.get(achievement.get("test", achievement.get("kind", "")), {}).get("mode", "")
		if (achievement.has("test") and (mode != "test" or achievement.has("kind"))) or (not achievement.has("test") and mode not in ["count", "collection"]):
			_errors.append("game_balance/achievements/%s: invalid progress metric" % achievement.id)
		if not stages.has(achievement.stage):
			_errors.append("game_balance/achievements/%s: unknown stage" % achievement.id)
	_ids(_tables.expedition.regions, ExpeditionCatalog.CAMPAIGN_PATH + "/regions", "name")

	_check_forge(_tables.forge_workshop)


static func _check_neighbor_events(npc: Dictionary) -> void:
	var profiles := {"default": true, "child": true, "companion": true, "artisan": true, "elder": true}
	_same_ids(npc.toast_profiles, profiles, "camp_npcs/toast_profiles")
	_same_ids(npc.lesson_profiles, profiles, "camp_npcs/lesson_profiles")
	if npc.rumor_fallbacks.is_empty() or npc.rumor_fallbacks.has(""):
		_errors.append("camp_npcs/rumor_fallbacks: expected non-empty dialogue")
	for group in ["toast_profiles", "lesson_profiles"]:
		for id: String in npc[group]:
			var event: Dictionary = npc[group][id]
			for field in ["cost", "great_reward", "good_reward"]:
				if not Glossary.RESOURCES.has_all(event[field].keys()):
					_errors.append("camp_npcs/%s/%s/%s: unknown resource" % [group, id, field])

	for row: Dictionary in npc.neighbors:
		if row.has("lesson"):
			for field in ["cost", "great_reward", "good_reward"]:
				if not Glossary.RESOURCES.has_all(row.lesson[field].keys()):
					_errors.append("camp_npcs/neighbors/%s/lesson/%s: unknown resource" % [row.id, field])


static func _check_forge(forge: Dictionary) -> void:
	const PATH := "forge_workshop"
	var smelting: Dictionary = forge.smelting
	var known_materials := {}
	for id: String in Glossary.RESOURCES:
		if id not in ["gold", "metals"]:
			known_materials[id] = true
	var smelt_ids := {}
	for id: String in smelting.materials:
		smelt_ids[id] = true
	_same_ids(smelt_ids, known_materials, PATH + "/smelting/materials")
	if smelt_ids.size() != smelting.materials.size():
		_errors.append(PATH + "/smelting/materials: duplicate material")
	if smelting.batch_options.is_empty() or int(smelting.batch_options[0]) != 1:
		_errors.append(PATH + "/smelting/batch_options: first option must be 1")
	var previous_batch := 0
	for size: int in smelting.batch_options:
		if size <= previous_batch:
			_errors.append(PATH + "/smelting/batch_options: expected strictly ascending options")
			break
		previous_batch = size
	if smelting.ratios.size() != 3 or smelting.ratios[0].min_level != 0:
		_errors.append(PATH + "/smelting/ratios: expected three tiers starting at level zero")
	var previous_level := -1
	for tier: Dictionary in smelting.ratios:
		if tier.min_level <= previous_level or tier.min_level > DOCTRINE_LEVEL_COUNT:
			_errors.append(PATH + "/smelting/ratios: tiers must ascend within the doctrine levels")
			break
		previous_level = tier.min_level

	_same_ids(_ids(forge.inscriptions, PATH + "/inscriptions"), Glossary.INSCRIPTIONS, PATH + "/inscriptions")
	_same_ids(_ids(forge.doctrines, PATH + "/doctrines"), Glossary.DOCTRINES, PATH + "/doctrines")
	_same_ids(_ids(forge.oils, PATH + "/oils"), Glossary.OILS, PATH + "/oils")
	if forge.inscription_tier_costs.size() != INSCRIPTION_TIER_COUNT:
		_errors.append(PATH + "/inscription_tier_costs: expected one cost per tier")
	if forge.doctrine_level_costs.size() != DOCTRINE_LEVEL_COUNT:
		_errors.append(PATH + "/doctrine_level_costs: expected one cost per level")
	for row: Dictionary in forge.inscriptions + forge.doctrines:
		if row.mats.size() != 2 or row.mats[0] == row.mats[1] or not known_materials.has_all(row.mats):
			_errors.append("%s/%s/mats: expected two distinct workshop materials" % [PATH, row.id])
	for row: Dictionary in forge.inscriptions:
		if row.tiers.size() != INSCRIPTION_TIER_COUNT or {} in row.tiers:
			_errors.append("%s/inscriptions/%s/tiers: expected a non-empty effect per tier" % [PATH, row.id])
	for row: Dictionary in forge.oils:
		if row.mats.is_empty() or not known_materials.has_all(row.mats.keys()) or row.effect.is_empty():
			_errors.append("%s/oils/%s: expected workshop materials and an effect" % [PATH, row.id])
	var modifiers: Dictionary = forge.modifiers
	if modifiers.salvage_base_rate > modifiers.salvage_cap:
		_errors.append(PATH + "/modifiers/salvage_cap: below base salvage rate")
	var charges: Array = modifiers.oil_charges_by_level
	if charges.size() != DOCTRINE_LEVEL_COUNT + 1 or charges.max() > TEAM_OIL_CHARGE_LIMIT:
		_errors.append(PATH + "/modifiers/oil_charges_by_level: one supported charge count is required per level")


static func freeze(value: Variant) -> void:
	if value is Dictionary:
		for child in value.values():
			freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value:
			freeze(child)
		value.make_read_only()
