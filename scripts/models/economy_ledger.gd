class_name EconomyLedger
extends RefCounted
## Economic test-mode accounting, CSV ledger writer, asset rollback, and save pollution repair.
## Owned by GameModel as a pure-data collaborator (receives model/state by argument to prevent ref cycles).

const Data = preload("res://scripts/models/game_data.gd")
const Codex = preload("res://scripts/models/codex.gd")

const TEST_STOCK := 999999999
const TEST_MATERIAL_STOCK := 9999
const ECONOMY_LOG_CAP := 4000
const ECONOMY_CAMP := "camp"
const ECONOMY_CHANNELS := {
	"camp": "营地", "stage": "关卡", "expedition": "远征", "offline": "离线",
	"achievement": "成就", "codex": "图鉴", "level": "等级", "forge": "强化",
	"workshop": "锻坊", "shop": "万屋", "recruit": "招募",
}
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
		record("in", "test", TEST_STOCK, TEST_STOCK, "经济测试开启：资源补满（不计入账面）", false)
		model.message.emit("经济测试已开启：资源补满，收支写入 %s" % economy.log_path)
	else:
		var tapped := int(economy.in_gold)
		var spent := int(economy.out_gold)
		restore_assets(state, _test_backup)
		state.pending_achievement_rewards.append_array(_test_backup.get("reward_claims", []))
		var codex_state := Codex.ensure_state(state)
		for milestone_id in _test_backup.get("codex_claims", []):
			codex_state.claimed_milestones.erase(milestone_id)
		_test_backup = {}
		model._check_achievements()
		model.message.emit("经济测试已关闭：资源已恢复到开启前（购买与升级保留）。本轮账单：赚 %d 金币 / 花 %d 金币。" % [
			tapped, spent])
	model.changed.emit()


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
		return "经济测试未开启。"
	var camp := channel(ECONOMY_CAMP)
	var camp_level := int(model.state.camp)
	var hourly := camp_hourly(camp_level)
	var other_gold := int(economy.in_gold) - int(camp.in_gold)
	var other_wood := int(economy.in_wood) - int(camp.in_wood)
	var spent_gold := int(economy.out_gold)
	var spent_wood := int(economy.out_wood)
	var lines: Array[String] = [
		"营地挂机  +%d 金 / +%d 木（每 %d 秒 %d 金 + %d 木 ≈ %.0f 金/时 · %.0f 木/时）" % [
			int(camp.in_gold), int(camp.in_wood), int(Data.CAMP_PERIOD),
			Data.camp_gold(camp_level), Data.camp_wood(camp_level),
			hourly.gold, hourly.wood],
		"其它收入  +%d 金 / +%d 木（关卡 %d · 远征 %d · 离线 %d · 成就 %d）" % [
			other_gold, other_wood,
			int(channel("stage").in_gold), int(channel("expedition").in_gold),
			int(channel("offline").in_gold), int(channel("achievement").in_gold)],
		"总支出    −%d 金 / −%d 木（营火 %d/%d · 等级 %d · 强化 %d/%d · 招募 %d）" % [
			spent_gold, spent_wood,
			int(channel("camp").out_gold), int(channel("camp").out_wood),
			int(channel("level").out_gold),
			int(channel("forge").out_gold), int(channel("forge").out_wood),
			int(channel("recruit").out_gold)],
		"净额      %+d 金 / %+d 木 · 共 %d 笔" % [
			int(economy.in_gold) - spent_gold, int(economy.in_wood) - spent_wood,
			int(economy.entries)],
	]
	lines.append(camp_upgrade_note(model))
	return "\n".join(lines)


func camp_upgrade_note(model: RefCounted) -> String:
	var level := int(model.state.camp)
	if model.camp_at_maximum():
		return "营火 Lv.%d 已完成当前全部扩建，继续提供营地产出。" % level
	if model.camp_at_cap():
		return "营火 Lv.%d 已到「%s」的扩建上限，通关该区域决斗后继续。" % [level, model.camp_frontier().name]
	var gold_cost := Data.camp_upgrade_gold(level)
	var wood_cost := Data.camp_upgrade_wood(level)
	var hourly := camp_hourly(level)
	var grows := Data.camp_gold(level + 1) > Data.camp_gold(level) \
		or Data.camp_wood(level + 1) > Data.camp_wood(level)
	if grows:
		var payback := float(gold_cost) / maxf(1.0, hourly.gold)
		return "营火 Lv.%d → Lv.%d：%d 金 / %d 木，产出会涨；按当前速率约 %.1f 小时回本（金币线）。" % [
			level, level + 1, gold_cost, wood_cost, payback]
	return "营火 Lv.%d → Lv.%d：%d 金 / %d 木，产出不变（这级买的是容量：可派几人、招募上限、等级上限）。" % [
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
	model.message.emit("检测到经济测试残留的补给库存，已扣回：金币 %d · 木材 %d。" % [
		int(state.gold), int(state.wood)])
	model.changed.emit()
	return fixed


func _economy_file_name() -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
	return "economy_test_%s.csv" % stamp


func _write_log_header() -> void:
	var file := FileAccess.open(String(economy.log_path), FileAccess.WRITE)
	if file == null:
		return
	file.store_line("时间,方向,渠道,金币,木材,备注")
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
		file.store_line("时间,方向,渠道,金币,木材,备注")
	file.seek_end()
	file.store_line("%s,%s,%s,%d,%d,%s" % [
		row.at, row.direction, row.channel,
		int(row.gold), int(row.wood), String(row.note).replace(",", "，")])
	file.close()
