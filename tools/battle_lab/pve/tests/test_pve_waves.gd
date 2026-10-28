extends SceneTree
const Level=preload("res://tools/battle_lab/pve/pve_level.gd")
const Sim=preload("res://tools/battle_lab/pve/pve_sim.gd")
const Config=preload("res://tools/battle_lab/pve/compat_config.gd")
var checks:=0
var failures:=0
func check(ok: bool, label: String) -> void:
	checks+=1
	if ok: print("PASS WAVES: ",label)
	else: failures+=1; push_error("FAIL WAVES: "+label)
func roster() -> Array:
	return [{"id":"p1","team":"red","class_id":"warrior","position":Vector2(0.5,1.5)}]
func definitions() -> Dictionary:
	var defs:=Config.classes()
	defs.warrior.merge({"hp":1000.0,"damage":10.0,"range":20.0,"windup":0.0,"backswing":0.0,"attack_interval":0.1,"move_speed":1.5},true)
	return defs
func fixture(wait: float=0.03) -> Dictionary:
	var level:=Level.default_level()
	level.map={"width":4,"height":3,"deployment":["1000","1000","1000"]}
	level.rules.revives=0
	level.rules.timeout=10.0
	var foe: Dictionary=definitions().warrior.duplicate(true)
	foe.hp=1.0
	foe.damage=0.0
	level.enemy_templates={"foe":{"class_id":"warrior","stats":foe}}
	level.waves=[{"id":"z_first","wait_after_clear":wait},{"id":"a_last","name":"最后一波","wait_after_clear":999.0}]
	level.spawns=[{"id":"last","time":0.0,"template_id":"foe","cell":[3,1],"wave":"a_last"},{"id":"first","time":0.0,"template_id":"foe","cell":[3,1],"wave":"z_first"}]
	return level
func finish(sim) -> void:
	for i in range(5000):
		if sim.get_status()!="running": return
		sim.step()
func run_case(level: Dictionary, defs: Dictionary={}) -> Dictionary:
	var sim:=Sim.new()
	var errors: Array=sim.start_level(level,roster(),definitions() if defs.is_empty() else defs)
	check(errors.is_empty(),"valid fixture starts: "+str(errors))
	finish(sim)
	return {"snapshot":sim.snapshot(),"events":sim.drain_events()}
func _initialize() -> void:
	create_timer(40.0).timeout.connect(func(): push_error("wave test watchdog"); quit(1))
	var level:=fixture()
	check(Level.validate(level).is_empty(),"optional waves accepts ordered structure")
	var normalized:=Level.normalize(level)
	check(normalized.waves[0].id=="z_first" and normalized.waves[1].id=="a_last","normalization preserves array order")
	var old:=level.duplicate(true)
	old.erase("waves")
	old.spawns[0].time=2.0
	check(Level.validate(old).is_empty() and not Level.normalize(old).has("waves"),"legacy labels remain annotations and no waves field is injected")
	for bad in [null,{},[],[{}],[{"id":"x","wait_after_clear":true}],[{"id":"x","wait_after_clear":-1.0}],[{"id":"x","wait_after_clear":INF}],[{"id":"x","wait_after_clear":NAN}],[{"id":"x","name":1}],[{"id":"x","extra":0}],[{"id":"x"},{"id":"x"}]]:
		var invalid:=level.duplicate(true)
		invalid.waves=bad
		check(not Level.validate(invalid).is_empty(),"reject malformed wave structure "+str(bad))
	var invalid:=level.duplicate(true)
	invalid.spawns[0].erase("wave")
	check(not Level.validate(invalid).is_empty(),"wave-mode spawn requires reference")
	invalid=level.duplicate(true)
	invalid.spawns[0].wave="missing"
	check(not Level.validate(invalid).is_empty(),"unknown wave reference rejected")
	invalid=level.duplicate(true)
	invalid.waves.append({"id":"empty"})
	check(not Level.validate(invalid).is_empty(),"empty wave cannot be saved")
	invalid=level.duplicate(true)
	invalid.spawns[0].time=1e200
	check(not Level.validate(invalid).is_empty(),"huge finite relative time rejected safely")
	invalid=fixture(0.03)
	invalid.rules.timeout=0.05
	check(not Level.validate(invalid).is_empty(),"unreachable final spawn at earliest deadline tick rejected")
	var sim:=Sim.new()
	check(sim.start_level(level,roster(),definitions()).is_empty(),"ordered simulator starts")
	sim.step()
	var first:=sim.snapshot()
	check(first.spawned_enemies==1 and first.killed_enemies==1 and first.phase=="wave_wait","clear first wave without winning")
	check(first.wave_index==1 and first.wave_results.size()==1 and is_equal_approx(first.wave_results[0].cleared_at,Sim.STEP),"first-wave score is end-of-damage-step time")
	check(is_equal_approx(first.wave_wait_remaining,2.0*Sim.STEP),"0.03-second wait rounds to two ticks")
	sim.step()
	sim.step()
	check(sim.snapshot().spawned_enemies==1,"next wave not spawned before wait elapses")
	sim.step()
	check(sim.snapshot().spawned_enemies==2 and sim.snapshot().wave_index==2,"next wave starts at exact clear-boundary plus wait ticks")
	finish(sim)
	var final:=sim.snapshot()
	check(final.result=="victory" and final.wave_results.size()==2,"final wave completes level and records both scores")
	check(is_equal_approx(final.wave_results[1].started_at,3.0*Sim.STEP),"wave array order wins over lexical IDs and spawn input order")
	check(final.wave_results[1].wait_after_clear==0.0 and final.time<999.0,"last-wave configured wait is ignored")
	check(is_equal_approx(final.time,final.wave_results[1].cleared_at),"total score includes waits and freezes on final clear")
	var events: Array=sim.drain_events()
	var starts: Array=[]
	for event in events:
		if event.type=="wave_start": starts.append(event)
	check(starts.size()==2 and starts[0].wave_id=="z_first" and starts[1].tick==3,"wave events emitted once with deterministic order")
	var stable:=sim.snapshot()
	check(not sim.start_level(invalid,roster(),definitions()).is_empty() and sim.snapshot()==stable,"invalid wave restart preserves final match")
	level=fixture(0.0)
	sim=Sim.new()
	sim.start_level(level,roster(),definitions())
	sim.step()
	check(sim.snapshot().spawned_enemies==1,"zero wait does not recursively spawn inside same damage batch")
	sim.step()
	check(sim.snapshot().spawned_enemies==2,"zero wait starts next wave on following simulation step")
	level=fixture(0.0)
	level.spawns.append({"id":"reinforce","time":0.5,"template_id":"foe","cell":[3,1],"wave":"z_first","count":2,"interval":0.1})
	sim=Sim.new()
	sim.start_level(level,roster(),definitions())
	for i in range(30): sim.step()
	check(sim.snapshot().wave_index==1 and sim.snapshot().wave_results.is_empty(),"future same-wave reinforcements prevent early clear")
	sim.step()
	check(sim.snapshot().spawned_enemies==2,"same-wave reinforcement arrives at fixed relative time")
	finish(sim)
	check(sim.snapshot().result=="victory" and sim.snapshot().killed_enemies==4,"count and interval stay active within each wave")
	# Faster opening damage moves the next-wave start earlier and improves total score.
	level=fixture(0.1)
	level.enemy_templates.foe.stats.hp=10.0
	var fast:=run_case(level)
	var slow_defs:=definitions()
	slow_defs.warrior.damage=5.0
	var slow:=run_case(level,slow_defs)
	check(fast.snapshot.wave_results[1].started_at<slow.snapshot.wave_results[1].started_at and fast.snapshot.time<slow.snapshot.time,"early-wave speed contributes to total competition score")
	# Actual slow clear can push a valid schedule past global deadline.
	level=fixture(0.2)
	level.rules.timeout=0.25
	var delayed:=definitions()
	level.enemy_templates.foe.stats.hp=20.0
	var timeout:=run_case(level,delayed)
	check(timeout.snapshot.reason=="timeout" and timeout.snapshot.spawned_enemies==1,"global timeout remains active during wave wait")
	# Intermediate mutual destruction is not level victory; final mutual destruction is.
	level=fixture(0.0)
	level.enemy_templates.foe.stats.damage=1000.0
	var mutual:=run_case(level)
	check(mutual.snapshot.result=="defeat" and mutual.snapshot.reason=="party_wiped" and mutual.snapshot.wave_results.size()==1,"intermediate mutual annihilation cannot skip remaining waves")
	level.waves.resize(1)
	level.spawns=[level.spawns[1]]
	mutual=run_case(level)
	check(mutual.snapshot.result=="victory" and mutual.snapshot.players[0].deaths==1,"final-wave mutual annihilation still wins")
	# Waiting for resurrection does not postpone the wave clock.
	level=fixture(0.05)
	level.enemy_templates.foe.stats.damage=1000.0
	level.rules.revives=1
	level.rules.revive_delay=0.2
	sim=Sim.new()
	sim.start_level(level,roster(),definitions())
	for i in range(5): sim.step()
	check(sim.snapshot().spawned_enemies==2 and not sim.snapshot().players[0].alive and sim.snapshot().players[0].revive_in>0.0,"next wave spawns while entire party is awaiting revival")
	finish(sim)
	check(sim.snapshot().result=="victory" and sim.snapshot().players[0].deaths==2,"resurrection remains independent across waves")
	# Real projectiles persist across intermediate clears; final hostile tail is irreversible.
	level=fixture(0.0)
	level.rules.timeout=0.2
	var mage: Dictionary=Config.classes().mage.duplicate(true)
	mage.merge({"hp":1.0,"damage":1000.0,"range":20.0,"windup":0.0,"backswing":0.0,"projectile_speed":1.0},true)
	level.enemy_templates.foe={"class_id":"mage","stats":mage}
	var tail:=run_case(level)
	check(tail.snapshot.result=="victory" and tail.snapshot.elapsed_time>level.rules.timeout and tail.snapshot.players[0].deaths==1,"hostile tails cross waves and cannot reverse final victory after deadline")
	check(Level.save_level("res://artifacts/wave-roundtrip.json",fixture()).is_empty(),"wave JSON save succeeds")
	check(Level.load_level("res://artifacts/wave-roundtrip.json").level==Level.normalize(fixture()),"wave JSON file round trip preserves order/waits/references")
	var legacy_level:=fixture(0.0)
	legacy_level.erase("waves")
	legacy_level.spawns[0].time=0.5
	var legacy_run:=run_case(legacy_level)
	var one_wave:=legacy_level.duplicate(true)
	one_wave.waves=[{"id":"all","wait_after_clear":0.0}]
	for spawn in one_wave.spawns: spawn.wave="all"
	var one_run:=run_case(one_wave)
	check(legacy_run.snapshot.time==one_run.snapshot.time and legacy_run.snapshot.units==one_run.snapshot.units and legacy_run.snapshot.players==one_run.snapshot.players,"one wave reproduces original pressure schedule without changing battle outcomes")
	var sample := Level.load_level("res://tools/battle_lab/pve/data/levels/level_04_wave_chain.json")
	check(sample.errors.is_empty(),"sample wave-chain level loads")
	var sample_roster := Level.load_roster("res://tools/battle_lab/pve/data/rosters/roster_04_wave_chain.json",sample.level)
	check(sample_roster.errors.is_empty(),"sample wave-chain roster loads")
	sim = Sim.new()
	check(sim.start_level(sample.level,sample_roster.placements).is_empty(),"sample starts with actual default player stats")
	finish(sim)
	check(sim.snapshot().result=="victory" and sim.snapshot().wave_results.size()==3,"provided sample lineup wins all three waves")
	print("WAVE SAMPLE time=",sim.snapshot().time," kills=",sim.snapshot().killed_enemies," scores=",sim.snapshot().wave_results)
	print("PVE WAVES RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
