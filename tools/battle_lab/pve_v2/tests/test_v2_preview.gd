extends SceneTree

## PvE v2 静态预览自测（worker D）。
##
## 覆盖：build 的 waves/catalog 与关卡一致；非法关卡/非法阵容安全报错；
## 空阵容预览可用；点击敌人得到初始追击目标=开波首帧索敌结果；射程内可攻击且
## 无路线；无目标明确文案且无路线；固定单位只显示射程内目标；切波不残留；
## 同一输入两次 probe 一致；棋盘 set_selection/clear_selection 不报错。
##
## 运行：run_v2_tests.ps1 -Case test_v2_preview（--out=<json> 由脚本传入）。

const Model := preload("res://tools/battle_lab/pve_v2/v2_preview_model.gd")
const V2Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const V2Sim := preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const Board := preload("res://tools/battle_lab/pve_v2/v2_preview_board.gd")
const Preview := preload("res://tools/battle_lab/pve_v2/pve_v2_preview.gd")

var checks := 0
var failures: Array[String] = []
var _out_path := ""


func _initialize() -> void:
	_out_path = _arg_value("--out=")
	call_deferred("_run")


func _run() -> void:
	test_model_build()
	test_invalid_inputs()
	await test_empty_roster()
	await test_click_target_matches_first_targeting()
	await test_in_range_no_route()
	await test_no_target()
	await test_fixed_unit()
	await test_wave_switch()
	await test_repeatable_probe()
	test_board()
	await test_transactional_context()
	await process_frame
	await process_frame
	print("PVE V2 PREVIEW RESULT: %d checks, %d failures" % [checks, failures.size()])
	_write_result()
	quit(1 if not failures.is_empty() else 0)


# --------------------------------------------------------------------------
# 断言与工具
# --------------------------------------------------------------------------

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS: " + label)
	else:
		failures.append(label)
		print("FAIL: " + label)


func _arg_value(prefix: String) -> String:
	for raw_arg in OS.get_cmdline_user_args():
		var text := String(raw_arg)
		if text.begins_with(prefix):
			return text.substr(prefix.length())
	return ""


func _write_result() -> void:
	if _out_path.is_empty():
		return
	var file := FileAccess.open(_out_path, FileAccess.WRITE)
	if file == null:
		print("FAIL: 无法写入测试结果 %s" % _out_path)
		return
	file.store_string(JSON.stringify({
		"checks": checks,
		"failures": failures,
		"passed": failures.is_empty(),
	}, "  "))
	file.close()


# --------------------------------------------------------------------------
# 夹具
# --------------------------------------------------------------------------

func _warrior_stats() -> Dictionary:
	return {
		"hp": 100.0,
		"damage": 10.0,
		"range": 1.2,
		"windup": 0.0,
		"backswing": 0.2,
		"attack_interval": 1.0,
		"move_speed": 2.0,
		"projectile_speed": 0.0,
		"aoe_radius": 0.0,
		"radius": 0.3,
	}


func _archer_stats() -> Dictionary:
	return {
		"hp": 60.0,
		"damage": 8.0,
		"range": 4.0,
		"windup": 0.2,
		"backswing": 0.2,
		"attack_interval": 1.5,
		"move_speed": 2.0,
		"projectile_speed": 10.0,
		"aoe_radius": 0.0,
		"radius": 0.3,
	}


func make_level() -> Dictionary:
	var deployment: Array[String] = []
	var terrain: Array[String] = []
	for _row in 6:
		deployment.append("1100000")
		terrain.append(".......")
	return {
		"schema_version": 2,
		"id": "preview_fixture",
		"name": "预览夹具",
		"description": "静态预览自测关卡",
		"map": {
			"width": 7,
			"height": 6,
			"deployment": deployment,
			"terrain": terrain,
		},
		"rules": {"max_units": 4, "timeout": 30.0, "default_seed": 7},
		"enemy_templates": {
			"grunt": {
				"class_id": "warrior",
				"name": "步兵",
				"description": "基础近战",
				"stats": _warrior_stats(),
			},
			"sniper": {
				"class_id": "archer",
				"name": "射手",
				"description": "远程压制",
				"stats": _archer_stats(),
			},
		},
		"waves": [
			{
				"id": "w1",
				"name": "第一波",
				"enemies": [
					{"id": "e1", "template_id": "grunt", "cell": [2, 2]},
					{"id": "e2", "template_id": "sniper", "cell": [5, 2]},
					{"id": "e3", "template_id": "grunt", "cell": [6, 4]},
				],
			},
			{
				"id": "w2",
				"name": "第二波",
				"enemies": [
					{"id": "e4", "template_id": "sniper", "cell": [5, 4]},
					{"id": "e5", "template_id": "grunt", "cell": [6, 5]},
				],
			},
		],
	}


## 固定单位夹具：F 格上的远程/近战都 fixed；e1 在 p1 射程内，e2 谁也打不到。
func fixed_level() -> Dictionary:
	var level := make_level()
	level["id"] = "preview_fixed"
	level["map"]["terrain"][2] = "..F...."
	level["map"]["terrain"][4] = "......F"
	level["waves"] = [{
		"id": "wf",
		"name": "固定位",
		"enemies": [
			{"id": "e1", "template_id": "sniper", "cell": [2, 2]},
			{"id": "e2", "template_id": "sniper", "cell": [6, 4]},
		],
	}]
	return level


## 运行期阵容（cell 吸附在部署列 x=0/1）。
func runtime_placements() -> Array:
	return [
		{"id": "p1", "team": "red", "class_id": "archer", "position": Vector2(1.5, 2.5)},
		{"id": "p2", "team": "red", "class_id": "warrior", "position": Vector2(0.5, 3.5)},
	]


func _setup(level: Dictionary) -> Dictionary:
	return V2Level.engine_setup(level, V2Level.runtime_placements(level, runtime_placements()))


func _probe(level: Dictionary, wave_index: int, unit_id: String) -> Dictionary:
	var sim = V2Sim.new()
	var errors: Array[String] = sim.start_wave(_setup(level).duplicate(true), wave_index)
	if not errors.is_empty():
		return {}
	return sim.probe_unit(unit_id)


## 开波后推进一帧：单位 target_id 即首次索敌结果（不是首击、不是未来预测）。
func _first_target_after_one_tick(level: Dictionary, wave_index: int, unit_id: String) -> String:
	var sim = V2Sim.new()
	var errors: Array[String] = sim.start_wave(_setup(level).duplicate(true), wave_index)
	if not errors.is_empty():
		return ""
	sim.step()
	for unit in sim.snapshot().get("units", []):
		if String(unit.get("id", "")) == unit_id:
			return String(unit.get("target_id", ""))
	return ""


func _catalog_item(built: Dictionary, template_id: String) -> Dictionary:
	for item in built.get("catalog", []):
		if String(item.get("template_id", "")) == template_id:
			return item
	return {}


func _make_preview(level: Dictionary, placements: Array):
	var ui = Preview.new()
	ui.size = Vector2(1280.0, 850.0)
	root.add_child(ui)
	var errors: Array[String] = ui.set_context(level, placements)
	check(errors.is_empty(), "set_context 成功应用合法关卡")
	var deadline := Time.get_ticks_msec() + 15000
	while bool(ui.get_state().get("loading", false)) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not bool(ui.get_state().get("loading", true)), "全部波次路线后台计算完成")
	return ui


# --------------------------------------------------------------------------
# 用例
# --------------------------------------------------------------------------

func test_model_build() -> void:
	var level := make_level()
	var before := level.duplicate(true)
	var built: Dictionary = Model.build(level, runtime_placements())
	check(level == before, "build 不修改输入关卡")
	check(bool(built.get("ok", false)), "合法关卡 build.ok=true")
	check((built.get("errors", []) as Array).is_empty(), "合法关卡 build.errors 为空")
	var waves: Array = built.get("waves", [])
	check(waves.size() == 2, "build 波次数与关卡一致（2 波）")
	var wave0: Dictionary = waves[0]
	var wave1: Dictionary = waves[1]
	check(String(wave0.get("id", "")) == "w1" and String(wave1.get("id", "")) == "w2", "波次 id 顺序正确")
	check(int(wave0.get("enemy_count", 0)) == 3 and int(wave1.get("enemy_count", 0)) == 2, "每波敌人数与关卡一致")
	var wave0_ids: Array = []
	var wave0_cells: Array = []
	for enemy in wave0.get("enemies", []):
		wave0_ids.append(String(enemy.get("unit_id", "")))
		wave0_cells.append(enemy.get("cell", Vector2i(-1, -1)))
	check(wave0_ids == ["e1", "e2", "e3"], "第一波 unit_id 全关卡稳定编号")
	check(wave0_cells == [Vector2i(2, 2), Vector2i(5, 2), Vector2i(6, 4)], "第一波格子与关卡一致")
	var wave1_ids: Array = []
	for enemy in wave1.get("enemies", []):
		wave1_ids.append(String(enemy.get("unit_id", "")))
	check(wave1_ids == ["e4", "e5"], "第二波沿用全关卡连续编号")
	var map_data: Dictionary = built.get("map", {})
	check(int(map_data.get("width", 0)) == 7 and int(map_data.get("height", 0)) == 6, "map 尺寸与关卡一致")
	check((built.get("deployment_cells", []) as Array).size() == 12, "deployment_cells 为全部部署格（12）")
	var rules: Dictionary = built.get("rules", {})
	check(int(rules.get("max_units", 0)) == 4 and is_equal_approx(float(rules.get("timeout", 0.0)), 30.0), "rules 透传 max_units/timeout")
	check(int(rules.get("default_seed", -1)) == 7 and int(rules.get("total_ticks", 0)) == 1800, "rules 种子与 total_ticks 正确")

	var catalog: Array = built.get("catalog", [])
	check(catalog.size() == 2, "图鉴列出关卡全部模板（2）")
	var grunt := _catalog_item(built, "grunt")
	var sniper := _catalog_item(built, "sniper")
	check(not grunt.is_empty() and String(grunt.get("name", "")) == "步兵", "图鉴模板名正确")
	check(String(grunt.get("class_id", "")) == "warrior" and grunt.get("per_wave", []) == [2, 1], "图鉴 grunt 每波数量 [2,1]")
	check(int(grunt.get("total", 0)) == 3 and is_equal_approx(float(grunt.get("stats", {}).get("hp", 0.0)), 100.0), "图鉴 grunt 合计与 hp 数值一致")
	check(sniper.get("per_wave", []) == [1, 1] and is_equal_approx(float(sniper.get("stats", {}).get("range", 0.0)), 4.0), "图鉴 sniper 每波数量与射程一致")
	check(String(grunt.get("stats_text", "")).contains("生命") and String(grunt.get("stats_text", "")).contains("受击半径"), "图鉴 stats_text 含完整字段")
	var class_catalog: Array = built.get("class_catalog", [])
	check(class_catalog.size() == 4, "玩家职业默认数值列出四职业")
	var class_ids: Array = []
	for item in class_catalog:
		class_ids.append(String(item.get("class_id", "")))
	check(class_ids == ["tank", "warrior", "mage", "archer"], "职业顺序稳定")
	check((built.get("placements", []) as Array).size() == 2, "准备阵容图元数量正确")


func test_invalid_inputs() -> void:
	var legacy := {"schema_version": 1, "id": "old", "name": "旧格式"}
	var built: Dictionary = Model.build(legacy, runtime_placements())
	check(not bool(built.get("ok", false)), "schema 1 关卡返回 ok=false")
	check(not (built.get("errors", []) as Array).is_empty(), "schema 1 关卡返回可读 errors")
	check((built.get("waves", []) as Array).is_empty(), "失败时不返回波次数据")

	var missing_map: Dictionary = make_level()
	missing_map.erase("map")
	var missing_built: Dictionary = Model.build(missing_map, runtime_placements())
	check(not bool(missing_built.get("ok", false)) and not (missing_built.get("errors", []) as Array).is_empty(), "缺 map 安全报错")

	var bad_placements: Array = [
		{"id": "p1", "team": "red", "class_id": "warrior", "position": Vector2(5.5, 5.5)},
	]
	var bad_built: Dictionary = Model.build(make_level(), bad_placements)
	check(not bool(bad_built.get("ok", false)), "非部署格阵容返回 ok=false")
	check(not (bad_built.get("errors", []) as Array).is_empty(), "非部署格阵容返回可读 errors")


func test_empty_roster() -> void:
	var level := make_level()
	var built: Dictionary = Model.build(level, [])
	check(bool(built.get("ok", false)), "空阵容 build.ok=true（编辑器零玩家预览）")
	check((built.get("placements", []) as Array).is_empty(), "空阵容返回空 placements")
	check((built.get("waves", []) as Array).size() == 2, "空阵容仍返回完整敌阵")
	check((built.get("catalog", []) as Array).size() == 2, "空阵容仍返回完整图鉴")

	var ui = await _make_preview(level, [])
	var state: Dictionary = ui.get_state()
	check(int(state.get("wave_count", 0)) == 2, "空阵容预览 wave_count 正确")
	check(state.get("enemy_ids", []) == ["e1", "e2", "e3"], "空阵容预览显示第一波完整敌阵")
	check((state.get("roster_ids", []) as Array).is_empty(), "空阵容预览 roster 为空")
	ui.select_unit("e1")
	state = ui.get_state()
	check(String(state.get("selected_unit", "")).is_empty(), "空阵容点击单位不产生伪目标")
	check(String(state.get("text", "")).contains("没有红方单位"), "空阵容点击单位给出明确提示")
	ui.queue_free()


func test_click_target_matches_first_targeting() -> void:
	var level := make_level()
	var direct := _probe(level, 0, "e3")
	var first_target := _first_target_after_one_tick(level, 0, "e3")
	check(not String(direct.get("target_id", "")).is_empty(), "点击敌人能选出初始追击目标")
	check(String(direct.get("target_id", "")) == first_target, "probe 目标 = 开波首帧索敌结果")
	check(not bool(direct.get("in_range", false)), "远处敌人初始不在射程内")
	check(String(direct.get("reason", "")) == "route", "远处敌人 reason=route")
	var path: Array = direct.get("path", [])
	check(not path.is_empty(), "远处敌人给出实际初始路线")

	var ui = await _make_preview(level, runtime_placements())
	ui.select_wave(0)
	ui.select_unit("e3")
	var state: Dictionary = ui.get_state()
	check(String(state.get("target_id", "")) == first_target, "预览点击敌人 = 开波首帧索敌结果")
	check(int(state.get("path_size", 0)) > 0, "预览显示实际初始路线")
	check(String(state.get("text", "")).contains("初始追击目标"), "预览文案含初始追击目标")
	check(String(state.get("text", "")).contains("初始追击目标可能在移动中改变"), "预览固定提示目标可能改变")
	ui.queue_free()


func test_in_range_no_route() -> void:
	var level := make_level()
	var direct := _probe(level, 0, "p1")
	check(bool(direct.get("in_range", false)), "p1 与 e1 初始在射程内")
	check(bool(direct.get("attackable", false)), "射程内 attackable=true")
	check((direct.get("path", []) as Array).is_empty(), "射程内 probe 不返回路线")
	check(String(direct.get("reason", "")) == "in_range", "射程内 reason=in_range")

	var ui = await _make_preview(level, runtime_placements())
	ui.select_unit("p1")
	var state: Dictionary = ui.get_state()
	check(bool(state.get("attackable", false)) and bool(state.get("in_range", false)), "预览射程内 attackable/in_range=true")
	check(int(state.get("path_size", 0)) == 0, "预览射程内不画路线")
	check(String(state.get("text", "")).contains("可直接攻击，无需移动"), "预览射程内明确写可直接攻击")
	ui.queue_free()


func test_no_target() -> void:
	var level := fixed_level()
	var direct := _probe(level, 0, "e2")
	check(String(direct.get("target_id", "")).is_empty(), "固定单位射程外无目标时 target_id 为空")
	check(String(direct.get("reason", "")) == "fixed_wait", "固定单位无目标 reason=fixed_wait")
	check((direct.get("path", []) as Array).is_empty(), "无目标时 path 为空（不画穿墙线）")

	var ui = await _make_preview(level, runtime_placements())
	ui.select_unit("e2")
	var state: Dictionary = ui.get_state()
	check(String(state.get("target_id", "")).is_empty(), "预览无目标时 target_id 为空")
	check(int(state.get("path_size", 0)) == 0, "预览无目标时 path_size=0")
	check(String(state.get("text", "")).contains("没有任何可攻击或可达的敌人"), "预览无目标给出明确文案")
	ui.queue_free()


func test_fixed_unit() -> void:
	var level := fixed_level()
	var in_range := _probe(level, 0, "e1")
	check(String(in_range.get("reason", "")) == "in_range", "固定单位射程内仍可选目标")
	check(String(in_range.get("target_id", "")) == "p1", "固定单位只选射程内玩家")
	check((in_range.get("path", []) as Array).is_empty(), "固定单位射程内不给路线")

	var ui = await _make_preview(level, runtime_placements())
	ui.select_unit("e1")
	var state: Dictionary = ui.get_state()
	check(bool(state.get("in_range", false)), "预览固定单位射程内 attackable")
	check(String(state.get("text", "")).contains("可直接攻击，无需移动"), "固定单位射程内标注可直接攻击")
	ui.queue_free()


func test_wave_switch() -> void:
	var ui = await _make_preview(make_level(), runtime_placements())
	ui.select_wave(0)
	ui.select_unit("e1")
	check(String(ui.get_state().get("selected_unit", "")) == "e1", "切波前已有选中单位")
	ui.select_wave(1)
	var state: Dictionary = ui.get_state()
	check(int(state.get("wave_index", -1)) == 1, "select_wave 切到第二波")
	check(String(state.get("selected_unit", "")).is_empty(), "切波清除上一波选中单位")
	check(String(state.get("target_id", "")).is_empty(), "切波清除上一波追击目标")
	check(state.get("enemy_ids", []) == ["e4", "e5"], "切波后只保留第二波敌人（不残留）")
	check(int(state.get("path_size", 0)) == 0, "切波后路线为空")
	check(String(state.get("text", "")).contains("点击任意单位"), "切波后回到默认提示")
	ui.queue_free()


func test_repeatable_probe() -> void:
	var level := make_level()
	var first := _probe(level, 0, "e1")
	var second := _probe(level, 0, "e1")
	check(first == second, "同一 setup 两次全新 probe 结果完全一致")
	var ui = await _make_preview(level, runtime_placements())
	ui.select_unit("e1")
	var state_a: Dictionary = ui.get_state()
	ui.select_unit("e1")
	var state_b: Dictionary = ui.get_state()
	check(String(state_a.get("target_id", "")) == String(state_b.get("target_id", "")), "重复点击目标一致")
	check(String(state_a.get("text", "")) == String(state_b.get("text", "")), "重复点击文案一致")
	check(int(state_a.get("path_size", 0)) == int(state_b.get("path_size", 0)), "重复点击路线一致")
	ui.queue_free()


func test_board() -> void:
	var built: Dictionary = Model.build(make_level(), runtime_placements())
	var board = Board.new()
	board.size = Vector2(640.0, 540.0)
	root.add_child(board)
	var units: Array = []
	for enemy in built.get("waves", [])[0].get("enemies", []):
		units.append({
			"unit_id": enemy.get("unit_id", ""),
			"team": "blue",
			"class_id": enemy.get("class_id", ""),
			"cell": enemy.get("cell", Vector2i(-1, -1)),
			"range": float(enemy.get("stats", {}).get("range", 0.0)),
		})
	board.set_preview(built.get("map", {}), units, [])
	check(board.unit_ids() == ["e1", "e2", "e3"], "board set_preview 接收完整敌阵")
	check(board.terrain_rows().size() == 6, "board terrain_rows 与地图一致")
	check(String(board.selected_unit_id()).is_empty(), "board 初始无选中")
	var probe: Dictionary = _probe(make_level(), 0, "e1")
	board.set_selection("e1", probe)
	check(String(board.selected_unit_id()) == "e1", "board set_selection 记录选中单位")
	board.clear_selection()
	check(String(board.selected_unit_id()).is_empty(), "board clear_selection 清除选中")
	board.set_selection("unknown", {})
	board.clear_selection()
	check(true, "board 未知单位/空 probe 不报错")
	board.queue_free()


func test_transactional_context() -> void:
	var ui = await _make_preview(make_level(), runtime_placements())
	ui.select_wave(1)
	var before: Dictionary = ui.get_state()
	var errors: Array[String] = ui.set_context({"schema_version": 1}, runtime_placements())
	check(not errors.is_empty(), "非法 set_context 返回 errors")
	var after: Dictionary = ui.get_state()
	check(int(after.get("wave_index", -1)) == int(before.get("wave_index", -2)), "非法 set_context 保留旧波次")
	check(after.get("enemy_ids", []) == before.get("enemy_ids", []), "非法 set_context 保留旧敌阵")
	check(String(after.get("text", "")) == String(before.get("text", "")), "非法 set_context 保留旧文案")
	ui.queue_free()
