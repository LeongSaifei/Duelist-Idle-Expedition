class_name EconomyLedger
extends RefCounted
## Economic test-mode accounting, CSV ledger writer, asset rollback, and save pollution repair.
## Owned by GameModel as a pure-data collaborator (receives model/state by argument to prevent ref cycles).

const Data = preload("res://scripts/models/game_data.gd")
const Codex = preload("res://scripts/models/codex/codex.gd")

const TEST_STOCK := 999999999
const TEST_MATERIAL_STOCK := 9999
const ECONOMY_LOG_CAP := 4000
const ECONOMY_CAMP := "camp"
static var ECONOMY_CHANNELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/interface.json").data["economy_ledger.economy_channels"])
const POLLUTION_GOLD := 1000000
const POLLUTION_MATERIAL := 9999
const POLLUTION_MATERIAL_KINDS := 4

var test_mode := false
var economy: Dictionary = {
	"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0,
	"entries": 0, "log_path": "", "started_at": "", "channels": {},
}
var _economy_log: Array = []
var _test_backup: Dictionary = {}


func set_test_mode(model: RefCounted, enabled: bool) -> void:
	if test_mode == enabled:
		return
	test_mode = enabled
	var state: Dictionary = model.state
	if enabled:
		_test_backup = asset_snapshot(state)
		economy = {
			"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0,
			"entries": 0, "log_path": "user://%s" % _economy_file_name(),
			"started_at": Time.get_datetime_string_from_system(), "channels": {},
		}
		_economy_log.clear()
		_write_log_header()
		grant_test_stock(state)
		record("in", "test", TEST_STOCK, TEST_STOCK, GameText.interface("economy_ledger.set_test_mode"), false)
		model.notify_message(GameText.interface("economy_ledger.set_test_mode_2") % economy.log_path)
	else:
		var tapped := int(economy.in_gold)
		var spent := int(economy.out_gold)
		restore_official_assets(state)
		finish_test_session()
		model.notify_message(GameText.interface("economy_ledger.set_test_mode_3") % [
			tapped, spent])
	model.notify_changed()


## Apply the rollback to a detached export before replacing a save.
func restore_official_assets(state: Dictionary) -> void:
	if _test_backup.is_empty():
		return
	restore_assets(state, _test_backup)
	state.pending_achievement_rewards.append_array(_test_backup.get("reward_claims", []))
	var codex_state := Codex.ensure_state(state)
	for milestone_id in _test_backup.get("codex_claims", []):
		codex_state.claimed_milestones.erase(milestone_id)
	preload("res://scripts/models/achievements.gd").record_unlocks(state)


func finish_test_session() -> void:
	test_mode = false
	_test_backup = {}


func on_state_restored(state: Dictionary) -> void:
	if test_mode:
		_test_backup = asset_snapshot(state)
		grant_test_stock(state)


func record_reward_claim(id: String) -> void:
	if test_mode:
		_test_backup.get_or_add("reward_claims", []).append(id)


func record_codex_claim(milestone_id: String) -> void:
	if test_mode:
		_test_backup.get_or_add("codex_claims", []).append(milestone_id)


func grant_test_stock(state: Dictionary) -> void:
	state.gold = TEST_STOCK
	state.wood = TEST_STOCK
	state.metals = mini(int(Data.METAL_CAP), TEST_MATERIAL_STOCK)
	var materials: Dictionary = state.get("materials", {})
	for entry in Data.MATERIALS:
		materials[String(entry.id)] = TEST_MATERIAL_STOCK
	state["materials"] = materials


func asset_snapshot(state: Dictionary) -> Dictionary:
	return {
		"gold": int(state.get("gold", 0)),
		"wood": int(state.get("wood", 0)),
		"metals": int(state.get("metals", 0)),
		"materials": (state.get("materials", {}) as Dictionary).duplicate(true),
	}


func restore_assets(state: Dictionary, snapshot: Dictionary) -> void:
	if snapshot.is_empty():
		return
	state.gold = int(snapshot.get("gold", 0))
	state.wood = int(snapshot.get("wood", 0))
	state.metals = int(snapshot.get("metals", 0))
	state["materials"] = (snapshot.get("materials", {}) as Dictionary).duplicate(true)


func record(direction: String, channel: String, gold: int, wood: int, note := "", count := true) -> void:
	if not test_mode:
		return
	var slot: Dictionary = economy.channels.get(channel, {
		"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0, "count": 0,
	})
	if count:
		if direction == "in":
			economy.in_gold = int(economy.in_gold) + gold
			economy.in_wood = int(economy.in_wood) + wood
			slot.in_gold = int(slot.in_gold) + gold
			slot.in_wood = int(slot.in_wood) + wood
		else:
			economy.out_gold = int(economy.out_gold) + gold
			economy.out_wood = int(economy.out_wood) + wood
			slot.out_gold = int(slot.out_gold) + gold
			slot.out_wood = int(slot.out_wood) + wood
	slot.count = int(slot.count) + 1
	economy.channels[channel] = slot
	economy.entries = int(economy.entries) + 1
	var row := {
		"at": Time.get_datetime_string_from_system(),
		"direction": direction,
		"channel": channel,
		"gold": gold,
		"wood": wood,
		"note": note,
	}
	if _economy_log.size() < ECONOMY_LOG_CAP:
		_economy_log.append(row)
	_append_log_line(row)


func channel(name: String) -> Dictionary:
	return economy.channels.get(name, {
		"in_gold": 0, "out_gold": 0, "in_wood": 0, "out_wood": 0, "count": 0,
	})


static func camp_hourly(camp_level: int) -> Dictionary:
	var ticks := 3600.0 / Data.CAMP_PERIOD
	return {
		"gold": float(Data.camp_gold(camp_level)) * ticks,
		"wood": float(Data.camp_wood(camp_level)) * ticks,
	}


func summary(model: RefCounted) -> String:
	if String(economy.log_path).is_empty():
		return GameText.interface("economy_ledger.summary")
	var camp := channel(ECONOMY_CAMP)
	var camp_level := int(model.state.camp)
	var hourly := camp_hourly(camp_level)
	var other_gold := int(economy.in_gold) - int(camp.in_gold)
	var other_wood := int(economy.in_wood) - int(camp.in_wood)
	var spent_gold := int(economy.out_gold)
	var spent_wood := int(economy.out_wood)
	var lines: Array[String] = [
		GameText.interface("economy_ledger.summary_2") % [
			int(camp.in_gold), int(camp.in_wood), int(Data.CAMP_PERIOD),
			Data.camp_gold(camp_level), Data.camp_wood(camp_level),
			hourly.gold, hourly.wood],
		GameText.interface("economy_ledger.summary_3") % [
			other_gold, other_wood,
			int(channel("stage").in_gold), int(channel("expedition").in_gold),
			int(channel("offline").in_gold), int(channel("achievement").in_gold)],
		GameText.interface("economy_ledger.summary_4") % [
			spent_gold, spent_wood,
			int(channel("camp").out_gold), int(channel("camp").out_wood),
			int(channel("level").out_gold),
			int(channel("forge").out_gold), int(channel("forge").out_wood),
			int(channel("recruit").out_gold)],
		GameText.interface("economy_ledger.summary_5") % [
			int(economy.in_gold) - spent_gold, int(economy.in_wood) - spent_wood,
			int(economy.entries)],
	]
	lines.append(camp_upgrade_note(model))
	return "\n".join(lines)


func camp_upgrade_note(model: RefCounted) -> String:
	var level := int(model.state.camp)
	if model.camp_at_maximum():
		return GameText.interface("economy_ledger.camp_upgrade_note") % level
	if model.camp_at_cap():
		return GameText.interface("economy_ledger.camp_upgrade_note_2") % [level, model.camp_frontier().name]
	var gold_cost := Data.camp_upgrade_gold(level)
	var wood_cost := Data.camp_upgrade_wood(level)
	var hourly := camp_hourly(level)
	var grows := Data.camp_gold(level + 1) > Data.camp_gold(level) \
		or Data.camp_wood(level + 1) > Data.camp_wood(level)
	if grows:
		var payback := float(gold_cost) / maxf(1.0, hourly.gold)
		return GameText.interface("economy_ledger.camp_upgrade_note_3") % [
			level, level + 1, gold_cost, wood_cost, payback]
	return GameText.interface("economy_ledger.camp_upgrade_note_4") % [
		level, level + 1, gold_cost, wood_cost]


func log_path() -> String:
	return String(economy.log_path)


static func detect_pollution(state: Dictionary) -> Dictionary:
	var gold := int(state.get("gold", 0))
	var wood := int(state.get("wood", 0))
	var materials: Dictionary = state.get("materials", {})
	var full := 0
	for entry in Data.MATERIALS:
		if int(materials.get(String(entry.id), 0)) >= POLLUTION_MATERIAL:
			full += 1
	var money := gold >= POLLUTION_GOLD or wood >= POLLUTION_GOLD
	var stock := full >= POLLUTION_MATERIAL_KINDS
	if not money and not stock:
		return {}
	return {"gold": gold, "wood": wood, "materials": full}


func repair_pollution(model: RefCounted) -> Dictionary:
	var state: Dictionary = model.state
	var found := detect_pollution(state)
	if found.is_empty():
		return {}
	var fixed := {"gold": 0, "wood": 0, "materials": 0}
	if int(state.get("gold", 0)) >= POLLUTION_GOLD:
		fixed.gold = int(state.gold)
		state.gold = maxi(0, int(state.gold) - TEST_STOCK)
	if int(state.get("wood", 0)) >= POLLUTION_GOLD:
		fixed.wood = int(state.wood)
		state.wood = maxi(0, int(state.wood) - TEST_STOCK)
	var materials: Dictionary = state.get("materials", {})
	for entry in Data.MATERIALS:
		var id := String(entry.id)
		if int(materials.get(id, 0)) >= POLLUTION_MATERIAL:
			fixed.materials = int(fixed.materials) + 1
			materials[id] = maxi(0, int(materials.get(id, 0)) - TEST_MATERIAL_STOCK)
	state["materials"] = materials
	fixed["dropped"] = model._rebuild_achievements()
	fixed["gold_after"] = int(state.gold)
	fixed["wood_after"] = int(state.wood)
	model.notify_message(GameText.interface("economy_ledger.repair_pollution") % [
		int(state.gold), int(state.wood)])
	model.notify_changed()
	return fixed


func _economy_file_name() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	return "economy_test_%s.csv" % stamp


func _write_log_header() -> void:
	var file := FileAccess.open(String(economy.log_path), FileAccess.WRITE)
	if file == null:
		return
	file.store_line(GameText.interface("economy_ledger.write_log_header"))
	file.close()


func _append_log_line(row: Dictionary) -> void:
	var path := String(economy.log_path)
	if path.is_empty():
		return
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null:
		file = FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			return
		file.store_line(GameText.interface("economy_ledger.write_log_header"))
	file.seek_end()
	file.store_line("%s,%s,%s,%d,%d,%s" % [
		row.at, row.direction, row.channel,
		int(row.gold), int(row.wood), String(row.note).replace(",", "，")])
	file.close()
