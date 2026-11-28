extends SceneTree
const Level = preload("res://tools/pve/scripts/pve_level.gd")
const Sim = preload("res://tools/pve/scripts/pve_sim.gd")
const Config = preload("res://scripts/battle_core/battle_config.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: print("PASS INTEGRATION: " + label)
	else: failures += 1; push_error("FAIL INTEGRATION: " + label)
func level_for(class_id: String, stats: Dictionary, timeout: float = 20.0) -> Dictionary:
	var level := Level.default_level()
	level.id = "integration"
	level.map = {"width":4,"height":3,"deployment":["1000","1000","1000"]}
	level.rules.timeout = timeout
	level.rules.revives = 0
	level.enemy_templates = {"foe":{"class_id":class_id,"stats":stats.duplicate(true)}}
	level.spawns = [{"id":"first","time":0.0,"template_id":"foe","cell":[3,1]}]
	return level
func roster(class_id: String = "warrior") -> Array:
	return [{"id":"p1","team":"red","class_id":class_id,"position":Vector2(0.5,1.5)}]
func run_to_end(sim, guard: int = 4000) -> void:
	for i in range(guard):
		if sim.get_status() != "running": return
		sim.step()
func _initialize() -> void:
	var defs := Config.classes()
	defs.warrior.merge({"hp":1.0,"damage":1000.0,"range":20.0,"backswing":0.0},true)
	var foe: Dictionary = defs.warrior.duplicate(true)
	var sim := Sim.new()
	var level := level_for("warrior",foe)
	check(sim.start_level(level,roster(),defs).is_empty(),"mutual kill starts")
	sim.step()
	check(sim.get_result()=="victory" and sim.snapshot().players[0].deaths==1,"final simultaneous annihilation wins without extra lives")
	check(sim.snapshot().time==Sim.STEP,"inclusive clear time is the end of damage step")
	var stable: Dictionary = sim.snapshot()
	sim.step()
	check(stable==sim.snapshot(),"finished scene stays frozen")

	# Empty intervals and duplicate same-time spawns must not be mistaken for level completion.
	foe.damage = 0.0
	level = level_for("warrior",foe)
	level.spawns.append({"id":"second","time":2.0,"template_id":"foe","cell":[3,1],"count":2,"interval":0.0})
	sim = Sim.new()
	check(sim.start_level(level,roster(),defs).is_empty(),"absolute schedule starts")
	sim.step()
	check(sim.get_status()=="running" and sim.snapshot().spawned_enemies==1,"empty first-wave gap does not finish")
	for i in range(119): sim.step()
	check(sim.snapshot().spawned_enemies==1,"second wave not early")
	sim.step()
	check(sim.snapshot().spawned_enemies==3,"count2 interval0 spawns both at exact second")
	run_to_end(sim)
	check(sim.get_result()=="victory" and sim.snapshot().killed_enemies==3,"complete schedule is required for victory")

	# Two revivals = three distinct lives, including zero-delay safe next-tick handling.
	var harmless := Config.classes()
	harmless.warrior.merge({"hp":1.0,"damage":0.0,"range":20.0,"backswing":0.0},true)
	foe = Config.classes().warrior.duplicate(true)
	foe.merge({"hp":10000.0,"damage":10.0,"range":20.0,"backswing":0.0,"attack_interval":Sim.STEP},true)
	level = level_for("warrior",foe)
	level.rules.revives = 2
	level.rules.revive_delay = 0.0
	sim = Sim.new()
	check(sim.start_level(level,roster(),harmless).is_empty(),"zero-delay revival starts")
	sim.step()
	check(sim.get_status()=="running" and not sim.snapshot().players[0].alive,"death not revived within same damage batch")
	run_to_end(sim)
	var revivals := 0
	for event in sim.drain_events():
		if event.type=="revive": revivals+=1
	check(sim.get_result()=="defeat" and sim.snapshot().players[0].deaths==3 and revivals==2,"exactly two revivals and three deaths")

	# Success at cutoff wins, but tail simulation may extend past the frozen deadline.
	defs = Config.classes()
	defs.warrior.merge({"hp":20.0,"damage":1000.0,"range":20.0,"backswing":0.0},true)
	foe = Config.classes().mage.duplicate(true)
	foe.merge({"hp":1.0,"damage":100.0,"range":20.0,"windup":0.0,"backswing":0.0,"projectile_speed":5.0},true)
	level = level_for("mage",foe,Sim.STEP)
	sim = Sim.new()
	check(sim.start_level(level,roster(),defs).is_empty(),"cutoff-tail level starts")
	sim.step()
	check(sim.snapshot().phase=="victory_tail" and sim.snapshot().time_frozen,"cutoff kill locks success before deadline failure")
	var clear_time: float = sim.snapshot().time
	run_to_end(sim)
	check(sim.get_result()=="victory" and sim.snapshot().elapsed_time>float(level.rules.timeout),"hostile tail can exceed level deadline")
	check(sim.snapshot().time==clear_time and sim.snapshot().players[0].deaths==1,"tail death cannot reverse clear or advance score clock")
	check(sim.snapshot().projectiles.is_empty(),"hostile projectile actually settled")

	# Last stand wins only if the final friendly damage arrives in time.
	defs = Config.classes()
	defs.mage.merge({"hp":1.0,"damage":1000.0,"range":20.0,"windup":0.0,"backswing":0.0,"projectile_speed":1.0},true)
	foe = Config.classes().warrior.duplicate(true)
	foe.merge({"hp":1.0,"damage":1000.0,"range":20.0,"backswing":0.0},true)
	level = level_for("warrior",foe,10.0)
	sim = Sim.new()
	check(sim.start_level(level,roster("mage"),defs).is_empty(),"last stand starts")
	sim.step()
	check(sim.snapshot().phase=="last_stand" and sim.get_status()=="running","friendly projectile delays party wipe")
	run_to_end(sim)
	check(sim.get_result()=="victory" and sim.snapshot().time>2.0,"posthumous fireball clears level")
	level.rules.timeout = 0.2
	sim = Sim.new()
	sim.start_level(level,roster("mage"),defs)
	run_to_end(sim)
	check(sim.get_result()=="defeat" and sim.snapshot().reason=="timeout","late projectile cannot save a timeout")
	check(not sim.snapshot().projectiles.is_empty(),"timeout freezes remaining projectile in scene")
	stable = sim.snapshot()
	for i in range(60): sim.step()
	check(sim.snapshot()==stable,"timeout scene never resumes")

	# Invalid re-start is transactional, including nested malformed types.
	var invalid := level.duplicate(true)
	invalid.rules.timeout = {"bad":true}
	check(not sim.start_level(invalid,roster(),defs).is_empty() and sim.snapshot()==stable,"malformed level preserves complete old match")
	var bad_options := {"random_seed":"bad"}
	check(not sim.start_level(level,roster("mage"),defs,bad_options).is_empty() and sim.snapshot()==stable,"malformed seed preserves complete old match")
	var blocked := roster()
	blocked[0].position = Vector2(1.5,1.5)
	check(not sim.start_level(level,blocked,defs).is_empty() and sim.snapshot()==stable,"runtime forbidden deployment rejected without state mutation")
	blocked[0].position = Vector2(0.6,1.5)
	check(not sim.start_level(level,blocked,defs).is_empty(),"runtime off-center deployment rejected")
	check(not Level.validate_roster(level,blocked,defs).is_empty(),"data API independently rejects off-center placement")
	var late_level := level.duplicate(true)
	late_level.rules.timeout = 1.0
	late_level.spawns[0].time = 0.9999
	check(not Level.validate(late_level).is_empty(),"spawn quantized onto deadline is rejected instead of silently never spawning")
	check(not sim.start_level(late_level,roster("mage"),defs).is_empty() and sim.snapshot()==stable,"unreachable late spawn preserves existing match on rejection")
	print("PVE INTEGRATION RESULT: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
