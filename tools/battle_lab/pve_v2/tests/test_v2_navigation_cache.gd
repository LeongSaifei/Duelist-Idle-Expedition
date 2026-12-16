extends SceneTree
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Sim = preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const Cache = preload("res://tools/battle_lab/pve_v2/v2_navigation_cache.gd")
const Run = preload("res://tools/battle_lab/pve_v2/v2_run.gd")
var checks := 0
var failures: Array = []
var output := ""
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.substr(6)
	call_deferred("run_checks")
func ck(ok: bool, name: String) -> void:
	checks += 1
	if not ok: failures.append(name)
	print("PASS " if ok else "FAIL ", name)
func run_checks() -> void:
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/tests/fixtures/hardest_v2.json"))
	var roster: Array = []
	for i in 8:
		roster.append({"id": "p%d" % (i+1), "class_id": ["tank","warrior","mage","archer"][i%4], "cell": [1,i]})
	var setup: Dictionary = Level.engine_setup(level, Level.runtime_placements(level,roster))
	var cache = Cache.new()
	var first = null
	for wave in 2:
		var cached = Sim.new()
		cached.set_navigation_cache(cache)
		ck(cached.start_wave(setup,wave).is_empty(), "复用波次启动%d" % wave)
		var terrain = cached.get("_terrain")
		ck(int(terrain.navigation_stats().queries.get("point_graph_builds",0)) == (1 if wave == 0 else 0), "仅第一波建立导航图%d" % wave)
		ck(terrain.get("_source_cache").is_empty() and terrain.get("_global_goals").is_empty() and terrain.get("_witness_cache").is_empty(), "新波查询缓存全空%d" % wave)
		var reference = Sim.new()
		ck(reference.start_wave(setup,wave).is_empty(), "独立基准启动%d" % wave)
		for unit in reference.snapshot().units:
			ck(cached.probe_unit(String(unit.id)) == reference.probe_unit(String(unit.id)), "初始索敌路线逐项一致%d/%s" % [wave,unit.id])
		for tick in 60:
			cached.step()
			reference.step()
			ck(cached.snapshot() == reference.snapshot() and cached.drain_events() == reference.drain_events(), "快照与事件逐tick一致%d/%d" % [wave,tick])
		if wave == 0: first = cached
	ck(cache.builds == 1 and cache.restores == 1, "两波只预处理一次")
	# 恶意修改旧波所有可变附件/提示/表，下一波必须从原始快照取得独立状态。
	var old = first.get("_terrain")
	old.get("_point_graph")["last_attach"] = {"poison":true}
	old.get("_source_blocker").set("_queries",123)
	var hints: PackedInt32Array = old.get("_source_blocker").get("_hints")
	hints.fill(123)
	old.get("_source_blocker").set("_hints",hints)
	var states: PackedByteArray = old.get("_source_cells").get("states")
	states.fill(99)
	old.get("_source_cells").set("states",states)
	var next = Sim.new()
	next.set_navigation_cache(cache)
	ck(next.start_wave(setup,1).is_empty(), "污染旧波后新波启动")
	var fresh = next.get("_terrain")
	ck(fresh.get("_point_graph")["last_attach"].is_empty(), "图附件不跨波共享")
	ck(fresh.get("_source_blocker").get("_queries") == 0, "阻挡查询计数不跨波共享")
	ck(fresh.get("_source_blocker").get("_hints").count(123) == 0, "阻挡提示不跨波共享")
	ck(fresh.get("_source_cells").get("states").count(99) == 0, "可见性表副本与旧波隔离")
	var changed: Dictionary = setup.duplicate(true)
	changed["map"]["terrain"] = []
	for row in int(changed["map"]["height"]): changed["map"]["terrain"].append(".".repeat(int(changed["map"]["width"])))
	var changed_sim = Sim.new()
	changed_sim.set_navigation_cache(cache)
	ck(changed_sim.start_wave(changed,0).is_empty() and cache.builds == 2, "更换障碍布局必须重建")
	ck(changed_sim.get("_terrain").navigation_stats().map.walls == 0, "更换空地图不复用旧障碍导航")
	# 实际整关帧流同样只建立一次；用小样例避免复杂图长战斗。
	var sample: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/tests/fixtures/sample_v2_01.json"))
	for template in sample.enemy_templates.values(): template.stats.hp = 1.0
	for wave in sample.waves:
		for enemy in wave.enemies: enemy.cell = [2,0]
		wave.enemies = [wave.enemies[0]]
	var sample_setup: Dictionary = Level.engine_setup(sample, Level.runtime_placements(sample,[{"id":"p1","class_id":"archer","cell":[0,0]}]))
	var run = Run.new()
	ck(run.begin(sample_setup).is_empty(), "整关共享缓存启动")
	var ended := false
	for batch in 100:
		var frames: Array = []
		ended = run.pump(60,frames)
		if ended: break
	ck(ended and run.get("_navigation_cache").builds == 1 and run.get("_navigation_cache").restores == 1, "实际战斗两波也只预处理一次")
	ck(run.begin(sample_setup).is_empty() and run.get("_navigation_cache").builds == 0, "重新开局隔离整关缓存生命周期")
	var report := {"passed":failures.is_empty(),"checks":checks,"failures":failures}
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify(report,"  "))
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
