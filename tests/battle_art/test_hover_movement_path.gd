extends SceneTree
## 自动化回归测试：验证战前布阵态与战斗进行时，悬停我方与敌方单位均能算出真实绕障移动路径（含固定高台与射程内判定）。

const Battle = preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")

var _checks := 0
var _failures := 0


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("PASS: %s" % msg)
	else:
		_failures += 1
		printerr("FAIL: %s" % msg)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var view := Battle.new()
	view.size = Vector2(1120, 700)
	root.add_child(view)
	await process_frame

	# 1. 战前布阵态（第 2 关风语林地：中央有河道 '#' 与双桥 '.'）
	var stage_index := 1
	var party := ["knight", "ranger", "mage"]
	var roster := [
		{"id": "knight", "archetype": "knight", "level": 3},
		{"id": "ranger", "archetype": "ranger", "level": 3},
		{"id": "mage", "archetype": "mage", "level": 3},
	]
	var deploy_snap := Expedition.preview_deployment_snapshot(stage_index, party, roster, {})
	view.set_snapshot(deploy_snap)
	await process_frame

	var ally_id := ""
	var enemy_id := ""
	for u in deploy_snap.get("units", []):
		if u is Dictionary:
			if String(u.get("team", "")) == "red" and String(u.get("class_id", "")) == "tank" and ally_id.is_empty():
				ally_id = String(u.get("id", ""))
			elif String(u.get("team", "")) == "blue" and enemy_id.is_empty():
				enemy_id = String(u.get("id", ""))

	_check(not ally_id.is_empty() and not enemy_id.is_empty(), "deploy snapshot provides both ally and enemy ids")

	# 1a. 战前悬停我方近战：应沿桥绕过河道墙格 '#'
	view._hovered_unit_id = ally_id
	var ally_prev := view.hover_movement_preview()
	var ally_wps: Array = ally_prev.get("waypoints", [])
	_check(bool(ally_prev.get("valid", false)) and String(ally_prev.get("team", "")) == "red", "deploy hover ally returns valid red preview")
	_check(ally_wps.size() >= 2, "deploy hover ally produces multi-point movement path (%d pts)" % ally_wps.size())
	var ally_clear := true
	for i in range(ally_wps.size() - 1):
		if not view._nav_terrain.segment_clear(ally_wps[i], ally_wps[i + 1]):
			ally_clear = false
			break
	_check(ally_clear, "deploy hover ally path passes Terrain.segment_clear across river bridge")

	# 1b. 战前悬停敌方单位：应返回蓝方真实绕障路径
	view._hovered_unit_id = enemy_id
	var enemy_prev := view.hover_movement_preview()
	var enemy_wps: Array = enemy_prev.get("waypoints", [])
	_check(bool(enemy_prev.get("valid", false)) and String(enemy_prev.get("team", "")) == "blue", "deploy hover enemy returns valid blue preview")
	_check(enemy_wps.size() >= 2, "deploy hover enemy produces multi-point movement path (%d pts)" % enemy_wps.size())
	var enemy_clear := true
	for i in range(enemy_wps.size() - 1):
		if not view._nav_terrain.segment_clear(enemy_wps[i], enemy_wps[i + 1]):
			enemy_clear = false
			break
	_check(enemy_clear, "deploy hover enemy path passes Terrain.segment_clear across river bridge")

	# 2. 战斗进行时（推进若干步后同时检验悬停我方与敌方）
	var run := Expedition.new()
	var err := run.begin(stage_index, party, roster, 42)
	_check(err.is_empty(), "expedition combat run begins cleanly")
	for _t in 10:
		run.tick(0.05)
	var live_snap := run.snapshot()
	view.set_snapshot(live_snap)
	await process_frame

	var live_ally := ""
	var live_enemy := ""
	for u in live_snap.get("units", []):
		if u is Dictionary and float(u.get("hp", 0.0)) > 0.0:
			if String(u.get("team", "")) == "red" and live_ally.is_empty():
				live_ally = String(u.get("id", ""))
			elif String(u.get("team", "")) == "blue" and live_enemy.is_empty():
				live_enemy = String(u.get("id", ""))

	view._hovered_unit_id = live_ally
	var live_ally_prev := view.hover_movement_preview()
	_check(bool(live_ally_prev.get("valid", false)) and not String(live_ally_prev.get("target_id", "")).is_empty(), "live combat hover ally resolves locked target & movement preview")

	view._hovered_unit_id = live_enemy
	var live_enemy_prev := view.hover_movement_preview()
	_check(bool(live_enemy_prev.get("valid", false)) and not String(live_enemy_prev.get("target_id", "")).is_empty(), "live combat hover enemy resolves locked target & movement preview")

	# 3. 固定高台 'F' 与已在射程内单位：不产生虚假步行折线
	var synthetic_map := {
		"width": 8,
		"height": 5,
		"deployment": ["11100222", "11100222", "11100222", "11100222", "11100222"],
		"terrain": ["........", "..F.....", "........", "........", "........"],
	}
	view.set_snapshot({
		"phase": "deploy",
		"map": synthetic_map,
		"units": [
			{"id": "p_fixed", "team": "red", "class_id": "archer", "position": Vector2(2.5, 1.5), "hp": 100.0, "max_hp": 100.0, "range": 2.0, "fixed": true},
			{"id": "p_close", "team": "red", "class_id": "warrior", "position": Vector2(5.5, 2.5), "hp": 100.0, "max_hp": 100.0, "range": 1.4},
			{"id": "e0", "team": "blue", "class_id": "warrior", "position": Vector2(6.2, 2.5), "hp": 100.0, "max_hp": 100.0, "range": 1.2},
		],
	})
	await process_frame
	view._hovered_unit_id = "p_fixed"
	var fixed_prev := view.hover_movement_preview()
	_check(bool(fixed_prev.get("fixed", false)) and (fixed_prev.get("waypoints", []) as Array).is_empty(), "fixed high-ground unit reports stationary fixed state with empty walk path")

	view._hovered_unit_id = "p_close"
	var close_prev := view.hover_movement_preview()
	_check(bool(close_prev.get("in_range", false)) and (close_prev.get("waypoints", []) as Array).is_empty(), "unit already in attack range reports in_range with empty walk path")

	var healer := {"id":"pr", "class_id":"priest", "team":"red", "position":Vector2(2.5, 2.5), "range":2.6, "hp":100, "max_hp":100}
	var ally := {"id":"a", "team":"red", "position":Vector2(3.5, 2.5), "hp":100, "max_hp":100}
	var other := {"id":"b", "team":"red", "position":Vector2(4.5, 2.5), "hp":100, "max_hp":100}
	var enemy := {"id":"foe", "team":"blue", "position":Vector2(2.6, 2.5), "hp":1, "max_hp":100}
	var frame := {"phase":"deploy", "map":synthetic_map, "units":[healer, ally, other, enemy]}
	view.set_snapshot(frame)
	view._hovered_unit_id = "pr"
	_check(not view.hover_movement_preview().valid, "healthy priest waits with healthy allies in range")
	ally.hp = 60
	other.hp = 25
	view.set_snapshot(frame)
	_check(view.hover_movement_preview().get("target_id") == "b", "healer prioritizes lowest allied HP ratio over nearby enemy")
	other.hp = 80
	view.set_snapshot(frame)
	_check(view.hover_movement_preview().get("target_id") == "a", "health alone invalidates cached target")
	frame.bench_members = [{"id":"reserve", "deploy_targets":[Vector2i(1, 2)]}]
	view.set_snapshot(frame)
	view._bench_drag = {"hero_id":"reserve", "class_id":"priest", "range":2.6}
	view._drag_hover_cell = Vector2i(1, 2)
	_check(view.hover_movement_preview().get("target_id") == "a", "bench drag retains priest role")
	view._bench_drag = {}
	const Presenter = preload("res://scripts/views/expedition/formation/expedition_deployment_presenter.gd")
	var swap := Presenter.movement_preview_for(view, "pr", ally.position)
	_check(swap.get("target_id") == "a" and swap.target_pos == healer.position, "preview follows swapped patient to priest origin")
	frame.phase = "combat"
	healer.target_id = "b"
	view.set_snapshot(frame)
	view._hovered_unit_id = "pr"
	_check(view.hover_movement_preview().get("target_id") == "b", "live priest follows allied lock")
	healer.target_id = "foe"
	view.set_snapshot(frame)
	_check(view.hover_movement_preview().get("target_id") == "a", "priest rejects hostile lock")
	ally.hp = 0
	other.position = Vector2(7.5, 2.5)
	view.set_snapshot(frame)
	var route := view.hover_movement_preview()
	_check(route.get("target_id") == "b" and not route.in_range, "priest routes to distant injured ally")
	other.hp = 0
	view.set_snapshot(frame)
	_check(not view.hover_movement_preview().valid, "isolated priest never targets enemy")

	# 4. 鼠标离开清理悬停态
	view._on_mouse_exited()
	_check(not bool(view.hover_movement_preview().get("valid", false)), "mouse_exited clears hover movement preview")

	view.queue_free()
	await process_frame
	print("RESULT: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
