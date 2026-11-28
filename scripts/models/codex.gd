extends RefCounted
## 图鉴系统纯数据模型：管理魔物/人物分卷、三级探索态、出没线索与收集里程碑。
## 不依赖场景树或渲染；视图只读 snapshot() 投影，修改一律走 GameModel。

const Data = preload("res://scripts/models/game_data.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Names = preload("res://scripts/models/character_names.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")

## 可扩展分卷注册表：魔物卷 / 人物卷 / 邻里卷。
static var VOLUMES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex.volumes"])

## 图鉴收集里程碑奖励（手动领取，不破坏战斗数值校准）。
static var MILESTONES := [
	{"id": "codex_m_1", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_1.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_1.desc"),
		"kind": "monsters_defeated", "goal": 1, "reward": {"gold": 60}},
	{"id": "codex_m_4", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_4.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_4.desc"),
		"kind": "monsters_defeated", "goal": 4, "reward": {"wood": 60}},
	{"id": "codex_m_8", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_8.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_8.desc"),
		"kind": "monsters_defeated", "goal": 8, "reward": {"gold": 400}},
	{"id": "codex_m_14", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_14.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_14.desc"),
		"kind": "monsters_defeated", "goal": 14, "reward": {"metals": 1}},
	{"id": "codex_m_30", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_30.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_30.desc"),
		"kind": "monsters_defeated", "goal": 30, "reward": {"gold": 900, "wood": 450}},
	{"id": "codex_m_50", "volume": "monsters", "name": GameText.codex_ui("codex.milestones.codex_m_50.name"), "desc": GameText.codex_ui("codex.milestones.codex_m_50.desc"),
		"kind": "monsters_defeated", "goal": 50, "reward": {"gold": 1800, "wood": 900, "metals": 1}},
	{"id": "codex_h_6", "volume": "humans", "name": GameText.codex_ui("codex.milestones.codex_h_6.name"), "desc": GameText.codex_ui("codex.milestones.codex_h_6.desc"),
		"kind": "humans_recruited", "goal": 6, "reward": {"gold": 300, "wood": 150}},
	{"id": "codex_h_18", "volume": "humans", "name": GameText.codex_ui("codex.milestones.codex_h_18.name"), "desc": GameText.codex_ui("codex.milestones.codex_h_18.desc"),
		"kind": "humans_recruited", "goal": 18, "reward": {"gold": 600, "wood": 300}},
	{"id": "codex_h_36", "volume": "humans", "name": GameText.codex_ui("codex.milestones.codex_h_36.name"), "desc": GameText.codex_ui("codex.milestones.codex_h_36.desc"),
		"kind": "humans_recruited", "goal": 36, "reward": {"gold": 1200, "wood": 600}},
	{"id": "codex_h_50", "volume": "humans", "name": GameText.codex_ui("codex.milestones.codex_h_50.name"), "desc": GameText.codex_ui("codex.milestones.codex_h_50.desc"),
		"kind": "humans_recruited", "goal": 50, "reward": {"gold": 2000, "wood": 1000, "metals": 1}},
	{"id": "codex_n_4", "volume": "neighbors", "name": GameText.codex_ui("codex.milestones.codex_n_4.name"), "desc": GameText.codex_ui("codex.milestones.codex_n_4.desc"),
		"kind": "neighbors_met", "goal": 4, "reward": {"gold": 80}},
	{"id": "codex_n_10", "volume": "neighbors", "name": GameText.codex_ui("codex.milestones.codex_n_10.name"), "desc": GameText.codex_ui("codex.milestones.codex_n_10.desc"),
		"kind": "neighbors_met", "goal": 10, "reward": {"gold": 240, "wood": 160}},
	{"id": "codex_n_14", "volume": "neighbors", "name": GameText.codex_ui("codex.milestones.codex_n_14.name"), "desc": GameText.codex_ui("codex.milestones.codex_n_14.desc"),
		"kind": "neighbors_met", "goal": 14, "reward": {"gold": 360, "wood": 240}},
	{"id": "codex_n_24", "volume": "neighbors", "name": GameText.codex_ui("codex.milestones.codex_n_24.name"), "desc": GameText.codex_ui("codex.milestones.codex_n_24.desc"),
		"kind": "neighbors_met", "goal": 24, "reward": {"gold": 520, "wood": 320}},
	{"id": "codex_n_36", "volume": "neighbors", "name": GameText.codex_ui("codex.milestones.codex_n_36.name"), "desc": GameText.codex_ui("codex.milestones.codex_n_36.desc"),
		"kind": "neighbors_met", "goal": 36, "reward": {"gold": 800, "wood": 480, "metals": 1}},
]

static var _encounter_cache: Dictionary = {}
static var _playable_monsters_cache: Array[String] = []
static var _boss_monsters_cache: Array[String] = []


static func _ensure_catalog() -> void:
	if not _encounter_cache.is_empty():
		return
	var ordered: Array[String] = []
	var bosses: Array[String] = []
	for stage in Expedition.total_stages():
		var template := Expedition.template_of(stage)
		var region := Expedition.region_of(stage)
		var waves: Array = template.get("waves", [])
		for wave_index in waves.size():
			for enemy in waves[wave_index].get("enemies", []):
				var is_boss := bool(enemy.get("boss", false))
				var id := Expedition.enemy_visual(stage, String(enemy.get("class_id", "")), is_boss)
				if id.is_empty():
					continue
				if not _encounter_cache.has(id):
					ordered.append(id)
					_encounter_cache[id] = {
						"first_stage": stage,
						"first_wave": wave_index,
						"first_enemy": enemy.duplicate(true),
						"boss": is_boss,
						"boss_title": Expedition.boss_title(stage) if is_boss else "",
						"regions": [region],
						"stages": [stage],
					}
				else:
					var entry: Dictionary = _encounter_cache[id]
					if is_boss and not bool(entry.boss):
						entry["boss"] = true
						entry["boss_title"] = Expedition.boss_title(stage)
					if not (entry.regions as Array).has(region):
						(entry.regions as Array).append(region)
					if not (entry.stages as Array).has(stage):
						(entry.stages as Array).append(stage)
				if is_boss and not bosses.has(id):
					bosses.append(id)
	for id in _encounter_cache:
		var entry: Dictionary = _encounter_cache[id]
		var first_region := int((entry.regions as Array)[0])
		var region_name := String(Data.REGIONS[first_region].name)
		var stage_name := Expedition.stage_name_at(int(entry.first_stage))
		if bool(entry.boss):
			entry["clue"] = GameText.codex_ui("codex.ensure_catalog") % [region_name, stage_name]
		elif (entry.regions as Array).size() > 1:
			entry["clue"] = GameText.codex_ui("codex.ensure_catalog_2") % [region_name, (entry.regions as Array).size(), stage_name]
		else:
			entry["clue"] = GameText.codex_ui("codex.ensure_catalog_3") % [region_name, stage_name]
	_playable_monsters_cache = ordered
	_boss_monsters_cache = bosses


static func encounter_catalog() -> Dictionary:
	_ensure_catalog()
	return _encounter_cache


static func playable_monster_ids() -> Array[String]:
	_ensure_catalog()
	return _playable_monsters_cache


static func boss_monster_ids() -> Array[String]:
	_ensure_catalog()
	return _boss_monsters_cache


static func playable_human_ids() -> Array[String]:
	return Data.all_human_visuals()


static func stage_monster_entries(stage_index: int) -> Array:
	var result: Array = []
	var seen := {}
	if stage_index < 0 or stage_index >= Expedition.total_stages():
		return result
	var waves: Array = Expedition.template_of(stage_index).get("waves", [])
	for wave in waves:
		for enemy in wave.get("enemies", []):
			var is_boss := bool(enemy.get("boss", false))
			var visual := Expedition.enemy_visual(stage_index, String(enemy.get("class_id", "")), is_boss)
			if visual.is_empty() or seen.has(visual):
				continue
			seen[visual] = true
			result.append({
				"visual": visual,
				"boss": is_boss,
				"name": Names.title(visual),
			})
	# 首领置前，方便战前一眼辨认区域守关强敌。
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return bool(a.boss) and not bool(b.boss))
	return result


static func default_state() -> Dictionary:
	return {"monsters": {}, "humans": {}, "neighbors": {}, "claimed_milestones": []}


static func ensure_state(state: Dictionary) -> Dictionary:
	if not state.get("codex", null) is Dictionary:
		state["codex"] = default_state()
	var codex: Dictionary = state["codex"]
	if not codex.get("monsters", null) is Dictionary:
		codex["monsters"] = {}
	if not codex.get("humans", null) is Dictionary:
		codex["humans"] = {}
	if not codex.get("neighbors", null) is Dictionary:
		codex["neighbors"] = {}
	if not codex.get("claimed_milestones", null) is Array:
		codex["claimed_milestones"] = []
	return codex


static func playable_neighbor_ids() -> Array[String]:
	return CampNpcs.all_ids()


## 从已通关关卡与旅团名册补齐图鉴记录（用于旧档迁移与读档纠偏）。
static func sync_from_progress(state: Dictionary, mark_unread := false) -> void:
	var codex := ensure_state(state)
	var monsters: Dictionary = codex.monsters
	for stage_id in state.get("cleared", []):
		var index := Expedition.index_of_id(String(stage_id))
		if index < 0:
			continue
		for item in stage_monster_entries(index):
			var visual := String(item.visual)
			var row: Dictionary = monsters.get(visual, {"seen": false, "defeated": false, "kills": 0, "unread": false})
			var was_defeated := bool(row.get("defeated", false))
			row["seen"] = true
			row["defeated"] = true
			row["kills"] = maxi(1, int(row.get("kills", 0)))
			if not was_defeated and mark_unread:
				row["unread"] = true
			monsters[visual] = row
	var humans: Dictionary = codex.humans
	var slots: Dictionary = state.get("slots", {})
	for member in state.get("roster", []):
		if not member is Dictionary:
			continue
		var slot_id := String(member.get("id", ""))
		var archetype := Data.archetype_of_member(member)
		var visual := Data.visual_of_slot(slots, slot_id) if (not slot_id.is_empty() and slots.has(slot_id)) else Data.visual_of(archetype)
		if visual.is_empty():
			continue
		var row: Dictionary = humans.get(visual, {"recruited": false, "unread": false})
		var was_recruited := bool(row.get("recruited", false))
		row["recruited"] = true
		if not was_recruited and mark_unread:
			row["unread"] = true
		humans[visual] = row
	var neighbors: Dictionary = codex.neighbors
	var bonds := CampNpcs.ensure_state(state)
	for npc_id in CampNpcs.all_ids():
		if bool(bonds.entries.get(npc_id, {}).get("met", false)):
			var nrow: Dictionary = neighbors.get(npc_id, {"met": false, "unread": false})
			var was_met := bool(nrow.get("met", false))
			nrow["met"] = true
			if not was_met and mark_unread:
				nrow["unread"] = true
			neighbors[npc_id] = nrow


## 同一批远征事件按原顺序入册，重复击破逐次计数；空批次不初始化旧档。
static func record_monsters(state: Dictionary, visual_ids: Array, defeated: bool) -> Dictionary:
	var new_ids: Array[String] = []
	var monsters: Dictionary
	var recorded := false
	for visual in visual_ids:
		var id := String(visual)
		if id.is_empty():
			continue
		if not recorded:
			monsters = ensure_state(state).monsters
			recorded = true
		if _record_monster(monsters, id, 1 if defeated else 0):
			new_ids.append(id)
	return {"new_ids": new_ids, "recorded": recorded}


static func record_monster_seen(state: Dictionary, visual_id: String) -> bool:
	if visual_id.is_empty():
		return false
	return _record_monster(ensure_state(state).monsters, visual_id, 0)


static func record_monster_defeated(state: Dictionary, visual_id: String, count := 1) -> bool:
	if visual_id.is_empty() or count <= 0:
		return false
	return _record_monster(ensure_state(state).monsters, visual_id, count)


static func _record_monster(monsters: Dictionary, id: String, kills: int) -> bool:
	if not monsters.has(id):
		monsters[id] = {"seen": false, "defeated": false, "kills": 0, "unread": false}
	var row: Dictionary = monsters[id]
	var fresh := not bool(row.get("defeated" if kills > 0 else "seen", false))
	if kills > 0:
		row["defeated"] = true
		row["kills"] = int(row.get("kills", 0)) + kills
	if fresh or kills > 0:
		row["seen"] = true
	if fresh:
		row["unread"] = true
	return fresh


static func record_human_recruited(state: Dictionary, visual_id: String, mark_unread := true) -> bool:
	if visual_id.is_empty():
		return false
	var codex := ensure_state(state)
	var row: Dictionary = codex.humans.get(visual_id, {"recruited": false, "unread": false})
	var newly_recruited := not bool(row.get("recruited", false))
	if newly_recruited:
		row["recruited"] = true
		row["unread"] = mark_unread
		codex.humans[visual_id] = row
	return newly_recruited


static func record_neighbor_met(state: Dictionary, npc_id: String, mark_unread := true) -> bool:
	if npc_id.is_empty() or not CampNpcs.is_known(npc_id):
		return false
	var codex := ensure_state(state)
	var row: Dictionary = codex.neighbors.get(npc_id, {"met": false, "unread": false})
	var newly_met := not bool(row.get("met", false))
	if newly_met:
		row["met"] = true
		row["unread"] = mark_unread
		codex.neighbors[npc_id] = row
	return newly_met


static func mark_read(state: Dictionary, volume: String, visual_id: String) -> bool:
	var codex := ensure_state(state)
	var bucket_key := "humans" if volume == "humans" else ("neighbors" if volume == "neighbors" else "monsters")
	var bucket: Dictionary = codex[bucket_key]
	if not bucket.has(visual_id):
		return false
	var row: Dictionary = bucket[visual_id]
	if not bool(row.get("unread", false)):
		return false
	row["unread"] = false
	bucket[visual_id] = row
	return true


static func defeated_monster_count(state: Dictionary) -> int:
	var codex := ensure_state(state)
	var count := 0
	for id in playable_monster_ids():
		if bool(codex.monsters.get(id, {}).get("defeated", false)):
			count += 1
	return count


static func seen_monster_count(state: Dictionary) -> int:
	var codex := ensure_state(state)
	var count := 0
	for id in playable_monster_ids():
		if bool(codex.monsters.get(id, {}).get("seen", false)):
			count += 1
	return count


static func defeated_boss_count(state: Dictionary) -> int:
	var codex := ensure_state(state)
	var count := 0
	for id in boss_monster_ids():
		if bool(codex.monsters.get(id, {}).get("defeated", false)):
			count += 1
	return count


static func recruited_human_count(state: Dictionary) -> int:
	var codex := ensure_state(state)
	var count := 0
	for id in playable_human_ids():
		if bool(codex.humans.get(id, {}).get("recruited", false)):
			count += 1
	return count


static func met_neighbor_count(state: Dictionary) -> int:
	var codex := ensure_state(state)
	var count := 0
	for id in playable_neighbor_ids():
		if bool(codex.neighbors.get(id, {}).get("met", false)):
			count += 1
	return count


static func milestone_of(id: String) -> Dictionary:
	for entry in MILESTONES:
		if String(entry.id) == id:
			return entry
	return {}


static func is_known_milestone(id: String) -> bool:
	return not milestone_of(id).is_empty()


static func reward_label(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for key in ["gold", "wood", "metals"]:
		var amount := int(reward.get(key, 0))
		if amount <= 0:
			continue
		var label := GameText.codex_ui("codex.reward_label.label") if key == "gold" else GameText.codex_ui("codex.reward_label") if key == "wood" else GameText.codex_ui("codex.reward_label_2")
		parts.append("%s ×%d" % [label, amount])
	return "、".join(parts)


static func milestone_progress(state: Dictionary, kind: String) -> int:
	match kind:
		"monsters_defeated": return defeated_monster_count(state)
		"neighbors_met": return met_neighbor_count(state)
		_: return recruited_human_count(state)


static func evaluate_milestones(state: Dictionary) -> Array:
	return _milestone_rows(ensure_state(state).claimed_milestones, {
		"monsters_defeated": defeated_monster_count(state),
		"humans_recruited": recruited_human_count(state),
		"neighbors_met": met_neighbor_count(state),
	})


static func _milestone_rows(claimed_list: Array, counts: Dictionary) -> Array:
	var rows: Array = []
	for entry in MILESTONES:
		var id := String(entry.id)
		var goal := int(entry.goal)
		var kind := String(entry.kind)
		var raw := int(counts[kind])
		var claimed := claimed_list.has(id)
		var done := claimed or raw >= goal
		var progress := goal if done else mini(raw, goal)
		rows.append({
			"id": id,
			"volume": String(entry.volume),
			"name": String(entry.name),
			"desc": String(entry.desc),
			"progress": progress,
			"goal": goal,
			"done": done,
			"claimed": claimed,
			"pending": done and not claimed,
			"reward": entry.reward.duplicate(true),
			"reward_text": reward_label(entry.reward),
		})
	return rows


static func snapshot(state: Dictionary, claim_reason: Callable = Callable()) -> Dictionary:
	var codex := ensure_state(state)
	var catalog := encounter_catalog()
	var monsters_out := {}
	var monsters_seen := 0
	var monsters_defeated := 0
	var bosses_defeated := 0
	var unread_monsters := 0
	for id in playable_monster_ids():
		var saved: Dictionary = codex.monsters.get(id, {})
		var meta: Dictionary = catalog[id]
		var seen := bool(saved.get("seen", false))
		var defeated := bool(saved.get("defeated", false))
		monsters_seen += int(seen)
		monsters_defeated += int(defeated)
		bosses_defeated += int(defeated and bool(meta.boss))
		var unread := bool(saved.get("unread", false)) and (seen or defeated)
		if unread:
			unread_monsters += 1
		monsters_out[id] = {
			"seen": seen,
			"defeated": defeated,
			"kills": int(saved.get("kills", 0)),
			"unread": unread,
			"playable": true,
			"boss": bool(meta.boss),
			"boss_title": String(meta.boss_title),
			"clue": String(meta.clue),
			"first_stage": int(meta.first_stage),
			"first_wave": int(meta.first_wave),
			"regions": (meta.regions as Array).duplicate(),
		}
	var humans_out := {}
	var humans_recruited := 0
	var unread_humans := 0
	for id in playable_human_ids():
		var saved: Dictionary = codex.humans.get(id, {})
		var recruited := bool(saved.get("recruited", false))
		humans_recruited += int(recruited)
		var unread := bool(saved.get("unread", false)) and recruited
		if unread:
			unread_humans += 1
		humans_out[id] = {
			"recruited": recruited,
			"unread": unread,
			"playable": true,
		}
	var neighbors_out := {}
	var neighbors_met := 0
	var unread_neighbors := 0
	var camp_lvl := int(state.get("camp", 1))
	var bond_entries: Dictionary = CampNpcs.ensure_state(state).entries
	for entry in CampNpcs.NPCS:
		var id := String(entry.id)
		var saved: Dictionary = codex.neighbors.get(id, {})
		var raw: Variant = bond_entries.get(id)
		var bond_row: Dictionary = raw if raw is Dictionary else {}
		var recorded := bool(saved.get("met", false))
		neighbors_met += int(recorded)
		var met := recorded or bool(bond_row.get("met", false))
		var unread := bool(saved.get("unread", false)) and met
		if unread:
			unread_neighbors += 1
		var pts := int(bond_row.get("bond", 0))
		var lvl := CampNpcs.bond_level_for(pts)
		neighbors_out[id] = {
			"met": met,
			"unread": unread,
			"playable": true,
			"unlocked": camp_lvl >= int(entry.unlock_camp),
			"unlock_camp": int(entry.unlock_camp),
			"bond": pts,
			"bond_level": lvl,
			"bond_title": CampNpcs.bond_title(lvl),
			"talks": int(bond_row.get("talks", 0)),
			"gifts": int(bond_row.get("gifts", 0)),
			"stories": int(bond_row.get("stories", 0)),
		}
	var milestones := _milestone_rows(codex.claimed_milestones, {
		"monsters_defeated": monsters_defeated, "humans_recruited": humans_recruited, "neighbors_met": neighbors_met,
	})
	var unread_total := unread_monsters + unread_humans + unread_neighbors
	var result := {
		"volumes": VOLUMES.duplicate(true),
		"monsters": monsters_out,
		"humans": humans_out,
		"neighbors": neighbors_out,
		"monsters_seen": monsters_seen,
		"monsters_defeated": monsters_defeated,
		"monsters_total": monsters_out.size(),
		"bosses_defeated": bosses_defeated,
		"bosses_total": boss_monster_ids().size(),
		"humans_recruited": humans_recruited,
		"humans_total": humans_out.size(),
		"neighbors_met": neighbors_met,
		"neighbors_total": neighbors_out.size(),
		"unread_monsters": unread_monsters,
		"unread_humans": unread_humans,
		"unread_neighbors": unread_neighbors,
		"unread_count": unread_total,
		"milestones": milestones,
		"pending_milestones": 0,
		"attention_count": unread_total,
		"cleared_stages": (state.get("cleared", []) as Array).duplicate(),
	}
	for row in milestones:
		if row.pending:
			result.pending_milestones += 1
			if claim_reason.is_valid():
				row["claim_reason"] = claim_reason.call(String(row.id))
	return result


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_encounter_cache.clear()
	_playable_monsters_cache.clear()
	_boss_monsters_cache.clear()
