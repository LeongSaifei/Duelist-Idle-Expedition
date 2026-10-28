extends SceneTree

## P1 纯模型自测：不依赖场景树/时钟/战斗循环，只校验 build/point_state/format_time。
## 运行：--headless --path . --script res://tests/pve/test_pve_preview_model.gd

const Model = preload("res://tools/battle_lab/pve/pve_preview_model.gd")
const BattleSim = preload("res://scripts/battle_core/battle_sim.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		print("PASS PREVIEW MODEL: ", label)
	else:
		failures += 1
		push_error("FAIL PREVIEW MODEL: " + label)


func stats(hp: float) -> Dictionary:
	return {
		"hp": hp,
		"damage": 10.0,
		"attack_interval": 1.2,
		"range": 0.5,
		"windup": 0.1,
		"backswing": 0.2,
		"move_speed": 1.5,
		"radius": 0.3,
		"projectile_speed": 0.0,
		"aoe_radius": 0.0
	}


func base_level() -> Dictionary:
	return {
		"schema_version": 1,
		"id": "preview_fixture",
		"name": "预览夹具",
		"description": "完整关卡说明：教学文本与规则都应可访问。",
		"map": {"width": 4, "height": 3, "deployment": ["1000", "1000", "1000"]},
		"rules": {"max_units": 4, "timeout": 60.0, "revives": 2, "revive_delay": 5.0, "default_seed": 7},
		"enemy_templates": {
			"grunt": {"class_id": "warrior", "name": "步兵", "description": "基础近战", "stats": stats(100.0)},
			"archer": {"class_id": "archer", "name": "", "description": "远程射手", "stats": stats(60.0)},
			"unused": {"class_id": "mage", "name": "未使用", "description": "不该出现在图鉴", "stats": stats(40.0)}
		},
		"spawns": []
	}


func legacy_level() -> Dictionary:
	var level := base_level()
	level["spawns"] = [
		{"id": "s1", "time": 0.0, "template_id": "grunt", "cell": [0, 2], "count": 3, "interval": 0.1, "wave": "old_a"},
		{"id": "s2", "time": 0.0, "template_id": "grunt", "cell": [0, 2], "count": 2, "interval": 0.0, "wave": "old_b"},
		{"id": "s3", "time": 0.05, "template_id": "archer", "cell": [2, 0], "count": 1, "interval": 0.0, "wave": "old_a"},
		{"id": "s4", "time": 0.05, "template_id": "grunt", "cell": [2, 0], "count": 1, "interval": 0.0, "wave": "old_b"},
		{"id": "s5", "time": 0.1, "template_id": "grunt", "cell": [2, 0], "count": 1, "interval": 0.0}
	]
	return level


func wave_level() -> Dictionary:
	var level := base_level()
	level["waves"] = [
		{"id": "w_open", "name": "开场", "wait_after_clear": 2.0},
		{"id": "w_final", "name": "", "wait_after_clear": 5.0}
	]
	level["spawns"] = [
		{"id": "o1", "time": 0.0, "template_id": "grunt", "cell": [3, 1], "count": 2, "interval": 0.5, "wave": "w_open"},
		{"id": "f1", "time": 0.0, "template_id": "grunt", "cell": [3, 1], "count": 1, "interval": 0.0, "wave": "w_final"},
		{"id": "f2", "time": 0.2, "template_id": "archer", "cell": [1, 1], "count": 1, "interval": 0.0, "wave": "w_final"}
	]
	return level


func single_spawn_level(seconds: float, count: int = 1, interval: float = 0.0) -> Dictionary:
	var level := base_level()
	level["spawns"] = [
		{"id": "only", "time": seconds, "template_id": "grunt", "cell": [0, 0], "count": count, "interval": interval}
	]
	return level


func _initialize() -> void:
	test_legacy()
	test_waves()
	test_quantization()
	test_point_state()
	test_point_labels()
	test_format_time()
	test_immutability()
	test_limits()
	print("PVE PREVIEW MODEL RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func test_legacy() -> void:
	var level := legacy_level()
	var before := level.duplicate(true)
	var result := Model.build(level)
	check(level == before, "build 不修改输入（旧格式）")
	check(result.wave_mode == false, "缺省 waves 时 wave_mode=false")
	var waves: Array = result.waves
	check(waves.size() == 1, "缺省 waves 时只有整关单时间轴")
	var wave: Dictionary = waves[0]
	check(wave.id == "" and wave.name == "整关时间表", "旧格式单 wave id/name")
	check(wave.wait_after_clear == 0.0 and wave.has_next == false, "旧格式没有下一波、等待为 0")
	check(wave.end_tick == 12, "end_tick 取本波最大 tick")

	var points: Array = wave.points
	check(points.size() == 2, "按格子聚合出两个点")
	check(points[0].id == "A" and points[0].cell == Vector2i(2, 0) and points[0].total == 3, "点按 y,x 编号：A=(2,0) 共 3")
	check(points[1].id == "B" and points[1].cell == Vector2i(0, 2) and points[1].total == 5, "点按 y,x 编号：B=(0,2) 共 5")

	var events: Array = wave.events
	check(events.size() == 6, "同 tick+点+template 合并为 6 行")
	check(events[0].tick == 0 and events[0].point_id == "B" and events[0].template_id == "grunt" and events[0].count == 3, "0 秒同点同模板数量合并")
	check(events[1].tick == 3 and events[1].point_id == "A" and events[1].template_id == "archer" and events[1].count == 1, "同 tick 不同模板分开")
	check(events[2].tick == 3 and events[2].point_id == "A" and events[2].template_id == "grunt", "同 tick+点按 template 排序")
	check(events[3].tick == 6 and events[3].point_id == "A" and events[3].template_id == "grunt", "同一时刻按 tick 排序")
	check(events[4].tick == 6 and events[4].point_id == "B", "同 tick 两个点按 point_id 排序")
	check(events[5].tick == 12 and events[5].point_id == "B" and events[5].count == 1, "最后生成事件")
	check(is_equal_approx(events[3].time, 6.0 * Model.STEP), "event.time 用精确内部 tick")

	var point_a: Dictionary = points[0]
	var point_b: Dictionary = points[1]
	check(point_a.events.size() == 3 and point_b.events.size() == 3, "点事件只含本点")
	check(is_same(point_a.events[0], events[1]) and is_same(point_b.events[0], events[0]), "点事件与波事件同引用")
	check(int(point_a.events[0].count) + int(point_a.events[1].count) + int(point_a.events[2].count) == point_a.total, "点事件数量之和等于点总数")
	check(int(point_b.events[0].count) + int(point_b.events[1].count) + int(point_b.events[2].count) == point_b.total, "合并后不丢数量")

	var catalog: Array = result.catalog
	check(catalog.size() == 2, "图鉴排除未引用模板")
	check(catalog[0].id == "archer" and catalog[0].name == "archer", "空 name 回退模板 id")
	check(catalog[0].description == "远程射手" and catalog[0].class_id == "archer", "图鉴保留 description/class_id")
	check(catalog[0].total == 1 and catalog[0].wave_counts == [1], "旧格式图鉴全关/波次数量")
	check(catalog[1].id == "grunt" and catalog[1].name == "步兵", "图鉴使用模板 name")
	check(catalog[1].total == 7 and catalog[1].wave_counts == [7], "图鉴合并 count 与 interval 展开")
	var expected_fields := ["hp", "damage", "attack_interval", "range", "windup", "backswing", "move_speed", "radius", "projectile_speed", "aoe_radius"]
	var stats_ok: bool = int(catalog[1].stats.size()) == 10
	for field in expected_fields:
		stats_ok = stats_ok and catalog[1].stats.has(field)
	check(stats_ok and is_equal_approx(float(catalog[1].stats.hp), 100.0), "图鉴包含完整 10 项 stats")
	check(result.level.description == "完整关卡说明：教学文本与规则都应可访问。", "level.description 完整可访问")
	check(result.level.rules.timeout == 60.0 and result.level.map.width == 4, "level.rules/map 复制完整")
	check(result.level.enemy_templates.has("unused"), "level 副本保留全部模板（只有图鉴排除未引用）")


func test_waves() -> void:
	var level := wave_level()
	var result := Model.build(level)
	check(result.wave_mode == true and result.waves.size() == 2, "waves 存在时逐波输出")
	var open_wave: Dictionary = result.waves[0]
	var final_wave: Dictionary = result.waves[1]
	check(open_wave.id == "w_open" and open_wave.name == "开场" and open_wave.has_next == true, "第一波 id/name/has_next")
	check(open_wave.wait_after_clear == 2.0, "第一波导出配置的等待秒数")
	check(open_wave.end_tick == 30, "每波时间从 0 开始（0..本波最后生成）")
	check(final_wave.id == "w_final" and final_wave.name == "" and final_wave.has_next == false, "最后一波无下一波")
	check(final_wave.wait_after_clear == 5.0, "最后一波等待只导出不执行，交给 UI 说明")
	check(final_wave.end_tick == 12, "第二波独立计时，不累加第一波")
	check(open_wave.points.size() == 1 and open_wave.points[0].id == "A" and open_wave.points[0].cell == Vector2i(3, 1), "第一波点独立编号")
	check(final_wave.points.size() == 2, "第二波点独立编号")
	check(final_wave.points[0].id == "A" and final_wave.points[0].cell == Vector2i(1, 1), "第二波 A=(1,1)")
	check(final_wave.points[1].id == "B" and final_wave.points[1].cell == Vector2i(3, 1), "同格在不同波是不同点")
	check(open_wave.events.size() == 2 and open_wave.events[0].tick == 0 and open_wave.events[1].tick == 30, "count+interval 展开为独立生成时刻")
	check(final_wave.events[0].tick == 0 and final_wave.events[0].point_id == "B" and final_wave.events[1].tick == 12 and final_wave.events[1].point_id == "A", "第二波事件 tick 相对本波起点")

	var catalog: Array = result.catalog
	check(catalog.size() == 2 and catalog[0].id == "archer" and catalog[1].id == "grunt", "图鉴按引用模板排序且排除未引用")
	check(catalog[0].total == 1 and catalog[0].wave_counts == [0, 1], "图鉴各波数量正确（archer）")
	check(catalog[1].total == 3 and catalog[1].wave_counts == [2, 1], "图鉴各波数量正确（grunt）")
	for item in catalog:
		var wave_sum := 0
		for value in item.wave_counts:
			wave_sum += int(value)
		check(item.wave_counts.size() == result.waves.size() and wave_sum == int(item.total), "图鉴波次长度与合计一致：%s" % String(item.id))
	check(result.level.waves.size() == 2 and result.level.waves[1].id == "w_final", "level 副本保留 waves 顺序")


func test_quantization() -> void:
	var values := [0.0, 1e-9, 1.0 / 60.0, 2.0 / 60.0, 3.0 / 60.0, 0.05, 0.1, 0.1 + 1.0 / 60.0, 0.5, 1.0, 1.5, 2.0, 59.99]
	for seconds in values:
		var result := Model.build(single_spawn_level(float(seconds)))
		var event: Dictionary = result.waves[0].events[0]
		var expected := BattleSim._ticks_for_seconds(float(seconds))
		check(event.tick == expected, "量化与 sim 一致：%s 秒 -> %d" % [str(seconds), expected])
		check(is_equal_approx(float(event.time), float(expected) * BattleSim.STEP), "事件时间等于 tick*STEP：%s 秒" % str(seconds))
	var stepped := Model.build(single_spawn_level(0.0, 4, 1.0 / 60.0))
	var stepped_ticks: Array = []
	for event in stepped.waves[0].events:
		stepped_ticks.append(int(event.tick))
	check(stepped_ticks == [0, 1, 2, 3], "count+1/60 间隔无累计误差")
	var decimated := Model.build(single_spawn_level(0.0, 3, 0.1))
	var decimated_ticks: Array = []
	for event in decimated.waves[0].events:
		decimated_ticks.append(int(event.tick))
	check(decimated_ticks == [0, 6, 12], "0.1 秒间隔量化为 6 tick 步进")
	check(Model.format_time(stepped.waves[0].events[1].time) == "00:00.017", "显示用精确 tick 而非近似秒")
	check(Model.format_time(decimated.waves[0].events[2].time) == "00:00.200", "0.2 秒显示为 3 位毫秒")


func test_point_state() -> void:
	var wave: Dictionary = Model.build(legacy_level()).waves[0]
	var point_a: Dictionary = wave.points[0]
	var point_b: Dictionary = wave.points[1]

	var at_zero := Model.point_state(point_b, 0.0)
	check(at_zero.generated == 3 and at_zero.total == 5 and at_zero.complete == false, "0 秒事件初始已生成")
	check(is_equal_approx(float(at_zero.brightness), 1.0), "游标在事件该刻亮度为 1")
	var before_tick := Model.point_state(point_b, 5.5 * Model.STEP)
	check(before_tick.generated == 3, "未到该 tick 不计入生成")
	var at_tick := Model.point_state(point_b, 6.0 * Model.STEP)
	check(at_tick.generated == 4, "该 tick 当刻计入生成")
	var at_end := Model.point_state(point_b, 12.0 * Model.STEP)
	check(at_end.generated == 5 and at_end.complete == true, "全部生成后 complete=true")
	check(Model.point_state(point_a, 0.0).generated == 0, "点在首个事件前没有生成")
	check(Model.point_state(point_a, 3.0 * Model.STEP).generated == 2, "同 tick 多个事件都计入生成")

	var left := Model.point_state(point_b, 12.0 * Model.STEP - 0.05)
	var right := Model.point_state(point_b, 12.0 * Model.STEP + 0.05)
	check(is_equal_approx(float(left.brightness), 0.5) and is_equal_approx(float(right.brightness), 0.5), "亮度正倒拖对称且精确")
	check(is_equal_approx(float(Model.point_state(point_b, 0.075).brightness), 0.75), "多事件亮度取最大")
	check(is_zero_approx(float(Model.point_state(point_b, 0.3).brightness)), "超出亮度窗口归零")
	check(is_zero_approx(float(Model.point_state(point_b, 0.3).brightness)), "重复读取不累积亮度")
	var first := Model.point_state(point_b, 0.1)
	Model.point_state(point_b, 0.3)
	var again := Model.point_state(point_b, 0.1)
	check(first == again, "暂停/倒拖到同一时刻结果相同")
	check(Model.point_state(point_a, 6.0 * Model.STEP).complete == true and not Model.point_state(point_a, 5.0 * Model.STEP).complete, "点完成态只由已生成数决定")


func test_point_labels() -> void:
	var level := base_level()
	level.map = {"width": 9, "height": 3, "deployment": ["0".repeat(9), "0".repeat(9), "0".repeat(9)]}
	var spawns: Array = []
	for index in 27:
		spawns.append({
			"id": "point_spawn_%d" % index,
			"time": 0.0,
			"template_id": "grunt",
			"cell": [index % 9, index / 9],
			"count": 1,
			"interval": 0.0
		})
	level.spawns = spawns
	var wave: Dictionary = Model.build(level).waves[0]
	check(wave.points.size() == 27, "27 个格子生成 27 个独立点")
	check(wave.points[0].id == "A" and wave.points[25].id == "Z" and wave.points[26].id == "AA", "点编号 A..Z 后进入 AA")
	check(wave.points[0].cell == Vector2i(0, 0) and wave.points[26].cell == Vector2i(8, 2), "编号按 y,x 稳定排序")
	check(wave.events.size() == 27 and wave.events[0].point_id == "A" and wave.events[1].point_id == "AA", "同 tick 事件按 point_id 字符串排序（AA 在 B 前）")


func test_format_time() -> void:
	check(Model.format_time(-0.2) == "-00:00.200", "预览前置空档显示负时间")
	check(Model.format_time(0.0) == "00:00.000", "format_time 0")
	check(Model.format_time(3.017) == "00:03.017", "format_time 3.017")
	check(Model.format_time(1.0 / 60.0) == "00:00.017", "format_time 一个 tick")
	check(Model.format_time(6.0 / 60.0) == "00:00.100", "format_time 6 tick")
	check(Model.format_time(61.5) == "01:01.500", "format_time 超过一分钟")
	check(Model.format_time(3599.9996) == "60:00.000", "format_time 进位到 60 分钟")
	check(Model.format_time(3600.0) == "60:00.000", "format_time 分钟可超过 59")
	check(Model.format_time(0.0004) == "00:00.000", "format_time 毫秒四舍五入向下")


func test_immutability() -> void:
	var level := legacy_level()
	var result := Model.build(level)
	check(level == legacy_level(), "旧 wave 标签只作注释，不改写输入")
	level.name = "changed"
	level.map.deployment[0] = "0000"
	level.rules.timeout = 1.0
	level.spawns[0].count = 1
	check(result.level.name == "预览夹具", "返回副本隔离 name")
	check(result.level.map.deployment[0] == "1000", "返回副本隔离 deployment")
	check(result.level.rules.timeout == 60.0, "返回副本隔离 rules")
	check(result.waves[0].points[1].total == 5, "返回结果不受构建后输入修改影响")

	var tagged := legacy_level()
	var untagged := legacy_level()
	for spawn in untagged.spawns:
		spawn.erase("wave")
	var tagged_result := Model.build(tagged)
	var untagged_result := Model.build(untagged)
	check(tagged_result.wave_mode == untagged_result.wave_mode and tagged_result.waves == untagged_result.waves, "旧 wave 标签被忽略（时间轴一致）")
	check(tagged_result.catalog == untagged_result.catalog, "旧 wave 标签被忽略（图鉴一致）")


func test_limits() -> void:
	var zero := Model.build(single_spawn_level(0.0, 3, 0.0))
	var zero_wave: Dictionary = zero.waves[0]
	check(zero_wave.end_tick == 0 and zero_wave.events.size() == 1 and zero_wave.events[0].count == 3, "全 0 秒生成合并为单行")
	var zero_state := Model.point_state(zero_wave.points[0], 0.0)
	check(zero_state.generated == 3 and zero_state.complete == true, "0 长度显示全部 0 秒生成")

	var rows: Array = []
	for index in 32:
		rows.append("0".repeat(32))
	var level := base_level()
	level.map = {"width": 32, "height": 32, "deployment": rows}
	level.rules.timeout = 60.0
	level.spawns = [
		{"id": "swarm", "time": 0.0, "template_id": "grunt", "cell": [31, 31], "count": 512, "interval": 1.0 / 60.0}
	]
	var result := Model.build(level)
	var wave: Dictionary = result.waves[0]
	check(wave.events.size() == 512, "最大 512 个生成实例逐 tick 展开")
	check(wave.end_tick == 511, "512 实例的 end_tick=511")
	check(wave.points[0].total == 512, "512 实例点总数")
	check(Model.point_state(wave.points[0], 510.0 * Model.STEP).generated == 511, "末刻前一 tick 只生成 511")
	var final_state := Model.point_state(wave.points[0], 511.0 * Model.STEP)
	check(final_state.generated == 512 and final_state.complete, "末刻全部 512 生成")
	check(result.catalog[0].total == 512 and result.catalog[0].wave_counts == [512], "图鉴合计 512")
	check(wave.events[511].tick == 511 and wave.points[0].events.size() == 512, "点事件逐个 tick 可见")
