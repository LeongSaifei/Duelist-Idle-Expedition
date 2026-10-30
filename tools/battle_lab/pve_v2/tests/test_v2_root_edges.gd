extends SceneTree
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Sim = preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const Run = preload("res://tools/battle_lab/pve_v2/v2_run.gd")
var failures: Array[String] = []
var checks := 0
var out := "user://v2_root_edges.json"
func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.substr(6)
	call_deferred("run")
func ck(name: String, ok: bool) -> void:
	checks += 1
	if not ok: failures.append(name)
	print("PASS " if ok else "FAIL ", name)
func setup_for(wave_count: int, budget: int) -> Dictionary:
	var level: Dictionary = Level.default_level()
	level["map"] = {"width":6,"height":3,"terrain":["......","......","......"],"deployment":["100000","100000","100000"]}
	level["rules"] = {"max_units":1,"timeout":10.0,"default_seed":17}
	var stats: Dictionary = Level.default_definitions()["warrior"].duplicate(true)
	stats.merge({"hp":1.0,"damage":1000.0,"attack_interval":1.0,"range":2.0,"windup":0.0,"backswing":0.1},true)
	level["enemy_templates"] = {"grunt":{"class_id":"warrior","stats":stats}}
	level["waves"] = []
	for i in wave_count:
		level.waves.append({"id":"w%d"%i,"name":"Wave %d"%i,"enemies":[{"id":"e%d"%(i+1),"template_id":"grunt","cell":[1,1]}]})
	var roster: Array = [{"id":"p1","class_id":"warrior","cell":Vector2i(0,1)}]
	var setup: Dictionary = Level.engine_setup(level,Level.runtime_placements(level,roster))
	ck("fixture_setup_%d_%d"%[wave_count,budget], setup.get("errors",[]).is_empty())
	if not setup.get("errors",[]).is_empty():
		print(setup.errors)
		return setup
	setup.classes.warrior.range = 2.0
	setup.rules.total_ticks = budget
	setup.rules.timeout = float(budget)/60.0
	return setup
func run() -> void:
	var setup := setup_for(2,2)
	var run_model = Run.new()
	ck("run_starts",run_model.begin(setup).is_empty())
	var frames: Array = []
	run_model.pump(20,frames)
	ck("two_mutual_clears_win",run_model.result()=="victory")
	ck("score_exact_two_ticks",int(run_model.summary().get("total_active_ticks",-1))==2)
	var starts := 0
	var both_dead := false
	var second_attacked := false
	for frame in frames:
		if frame.get("kind","") != "sim": continue
		var snap: Dictionary = frame.snapshot
		if frame.get("wave_start",false):
			starts += 1
			var full := true
			for u in snap.units: full = full and u.hp==u.max_hp
			ck("fresh_start_%d"%starts,int(frame.tick)==0 and full)
		if int(frame.wave_index)==1:
			if frame.get("wave_start",false):
				var alive_and_idle := true
				for unit in snap.units:
					if unit.team=="red": alive_and_idle = alive_and_idle and unit.hp>0 and unit.phase=="idle"
				ck("dead_unit_reset_to_alive_idle",alive_and_idle)
			for event in frame.get("events",[]):
				second_attacked = second_attacked or (event.get("type","")=="attack" and event.get("source_id","")=="p1")
		if int(frame.wave_index)==0 and frame.get("wave_clear",false):
			both_dead = true
			for u in snap.units: both_dead = both_dead and float(u.hp)<=0.0
	ck("mutual_death_was_real",both_dead)
	ck("two_start_packets",starts==2)
	ck("dead_unit_fights_again_next_wave",second_attacked)
	var timeout_model = Run.new()
	ck("deadline_fixture_starts",timeout_model.begin(setup_for(2,1)).is_empty())
	var timeout_frames: Array = []
	timeout_model.pump(20,timeout_frames)
	ck("middle_clear_at_deadline_is_timeout",timeout_model.result()=="timeout")
	var opened_second := false
	for frame in timeout_frames: opened_second = opened_second or (frame.get("kind","")=="sim" and int(frame.wave_index)>0)
	ck("timeout_never_opens_next_wave",not opened_second)
	var last_model = Run.new()
	ck("last_deadline_fixture_starts",last_model.begin(setup_for(1,1)).is_empty())
	var last_frames: Array = []
	last_model.pump(20,last_frames)
	ck("last_clear_at_deadline_wins",last_model.result()=="victory")
	# 中间波截止步清敌时，敌方余弹不能把超时冻结延后。
	var tail_setup := setup_for(2,1)
	tail_setup.templates.grunt.damage = 0.0
	for wave in tail_setup.waves:
		for enemy in wave.enemies: enemy.stats.damage = 0.0
	var tail_run = Run.new()
	ck("tail_deadline_fixture_starts",tail_run.begin(tail_setup).is_empty())
	var opening: Array = []
	tail_run.pump(1,opening)
	if tail_run._sim != null:
		tail_run._sim._projectiles.append({"id":"inflight","source_id":"e1","target_id":"p1","team":"blue","kind":"arrow","spawn_tick":-1,"position":Vector2(5.5,1.5),"destination":Vector2(0.5,1.5),"speed":0.1,"damage":1.0,"aoe_radius":0.0})
	var cutoff: Array = []
	tail_run.pump(1,cutoff)
	ck("middle_deadline_freezes_without_tail",tail_run.result()=="timeout")
	var bad: Dictionary = Level.default_level()
	bad.waves[0].enemies[0].cell = [0,0]
	ck("whole_deployment_forbidden_even_without_roster",not Level.validate(bad).is_empty())
	var duplicate: Dictionary = Level.default_level()
	var copy: Dictionary = duplicate.waves[0].enemies[0].duplicate(true)
	copy.id = "e2"
	duplicate.waves[0].enemies.append(copy)
	ck("same_wave_duplicate_cell_rejected",not Level.validate(duplicate).is_empty())
	# 编辑器控件显示必须与文档实际参数一致，不能被min/step偏移成1.21等。
	var editor = load("res://tools/battle_lab/pve_v2/pve_v2_editor.gd").new()
	root.add_child(editor)
	editor.load_document(Level.default_level())
	var expected: Dictionary = Level.template_stats(editor.get_document(), editor._selected_template)
	for field in ["hp","attack_interval","move_speed"]:
		ck("editor_display_exact_"+field,is_equal_approx(float(editor._stat_spins[field].value),float(expected[field])))
	root.remove_child(editor)
	editor.free()
	var capped: Dictionary = Level.default_level()
	capped.rules.max_units = 1
	var too_many: Array = [{"id":"p1","class_id":"tank","cell":Vector2i(0,0)},{"id":"p2","class_id":"tank","cell":Vector2i(1,0)}]
	var capped_setup: Dictionary = Level.engine_setup(capped,Level.runtime_placements(capped,too_many),{"allow_empty_placement":true})
	ck("preview_allow_empty_does_not_bypass_unit_cap",not capped_setup.get("errors",[]).is_empty())
	var file := FileAccess.open(out,FileAccess.WRITE)
	if file != null: file.store_string(JSON.stringify({"checks":checks,"failures":failures,"passed":failures.is_empty()},"  ",true,true))
	quit(0 if failures.is_empty() else 1)
