extends SceneTree
const Preview = preload("res://tools/battle_lab/pve_v2/pve_v2_preview.gd")
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Sim = preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
var checks := 0
var failures: Array = []
var metrics := {}
var output := ""
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.substr(6)
	call_deferred("run")
func ck(ok: bool, name: String) -> void:
	checks += 1
	if not ok: failures.append(name)
	print("PASS " if ok else "FAIL ", name)
func wait_ready(ui: Control) -> void:
	var deadline := Time.get_ticks_msec() + 45000
	while ui.get_state().loading and Time.get_ticks_msec() < deadline:
		await process_frame
	ck(not ui.get_state().loading, "后台任务在时限内完成")
func run() -> void:
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/data/levels/hardest_v2.json"))
	var roster: Array = []
	for i in 8:
		roster.append({"id": "p%d" % (i+1), "class_id": ["tank", "warrior", "mage", "archer"][i % 4], "cell": [1, i]})
	var ui = Preview.new()
	root.add_child(ui)
	var begin := Time.get_ticks_usec()
	ck(ui.set_context(level, roster).is_empty(), "hardest 8v12 加载合法")
	metrics["set_context_ms"] = (Time.get_ticks_usec() - begin) / 1000.0
	ck(ui.get_state().loading, "进入预览立即开始异步加载")
	var click := Time.get_ticks_usec()
	ui.select_unit("p1")
	metrics["first_click_ms"] = (Time.get_ticks_usec() - click) / 1000.0
	ck(ui.get_state().selected_loading and ui.get_state().text.contains("加载中"), "未计算单位明确显示加载中")
	ck(ui.get_state().target_id.is_empty(), "加载中不显示虚构追击目标")
	ui.select_wave(1)
	ui.select_unit("e13")
	await wait_ready(ui)
	metrics["all_waves_wall_ms"] = (Time.get_ticks_usec() - begin) / 1000.0
	ck(ui.get_state().probes_ready == 40 and ui.get_state().probes_total == 40, "两波双方共40份结果全部返回")
	ck(not ui.get_state().selected_loading and not ui.get_state().reason.is_empty() and not ui.get_state().text.contains("加载中"), "选中单位结果返回后自动刷新")
	var setup: Dictionary = Level.engine_setup(level, Level.runtime_placements(level, roster))
	var max_click_us := 0
	for wave in 2:
		ui.select_wave(wave)
		var sim = Sim.new()
		ck(sim.start_wave(setup, wave).is_empty(), "独立同步参考启动成功")
		for unit in sim.snapshot().units:
			var id := String(unit.id)
			var reference: Dictionary = sim.probe_unit(id)
			click = Time.get_ticks_usec()
			ui.select_unit(id)
			max_click_us = maxi(max_click_us, Time.get_ticks_usec() - click)
			var cached: Dictionary = ui.get("_probe")
			ck(cached == reference, "缓存与同步参考完全一致 w%d/%s" % [wave+1, id])
	metrics["cached_click_max_ms"] = max_click_us / 1000.0
	# 旧任务在隔离对象中取消，不能把旧关卡结果写进新缓存。
	ui.set_context(level, roster)
	ui.select_unit("p1")
	var sample: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/data/levels/sample_v2_01.json"))
	ck(ui.set_context(sample, [{"id": "p1", "class_id": "warrior", "cell": [0,0]}]).is_empty(), "计算中可切换到新关卡")
	ui.select_unit("p1")
	await wait_ready(ui)
	ck(ui.get_state().probes_ready == 6 and ui.get_state().probes_total == 6, "换关卡只接收新任务6份结果")
	var cache: Dictionary = ui.get("_probe_cache")
	ck(not cache.has("1/e13"), "旧任务结果不会污染新上下文")
	ui.set_context(level, roster)
	var job = ui.get("_job")
	ui.queue_free()
	await process_frame
	var deadline := Time.get_ticks_msec() + 10000
	while is_instance_valid(job) and Time.get_ticks_msec() < deadline:
		await process_frame
	ck(not is_instance_valid(job), "关闭预览取消后台任务并回收线程")
	var report := {"passed": failures.is_empty(), "checks": checks, "failures": failures, "metrics": metrics}
	if not output.is_empty():
		var f := FileAccess.open(output, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
	print(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
