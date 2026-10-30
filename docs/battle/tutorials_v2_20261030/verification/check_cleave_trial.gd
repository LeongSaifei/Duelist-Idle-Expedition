extends SceneTree
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Sim = preload("res://tools/battle_lab/pve_v2/v2_sim.gd")
const Cache = preload("res://tools/battle_lab/pve_v2/v2_navigation_cache.gd")
func _initialize():call_deferred("run")
func run():
 var root="res://"
 var id="tutorial_v2_03_tank_cleave_trial"
 var level=JSON.parse_string(FileAccess.get_file_as_string(root+"tools/battle_lab/pve_v2/data/levels/"+id+".json"))
 var out=[]
 var checks=0
 var errors_all=[]
 for index in range(1,6):
  var roster=[]
  if index<5:
   var doc=JSON.parse_string(FileAccess.get_file_as_string(root+"tools/battle_lab/pve_v2/data/rosters/"+id+"_solution_%02d.json"%index))
   roster=doc.placements
  else:
   for i in 4:roster.append({"id":"p%d"%(i+1),"class_id":"warrior","cell":[[2,2],[2,3],[2,4],[1,3]][i]})
  var errors=Level.validate(level);errors.append_array(Level.validate_roster(level,roster))
  var setup=Level.engine_setup(level,Level.runtime_placements(level,roster))
  var sim=Sim.new();sim.set_navigation_cache(Cache.new());errors.append_array(sim.start_wave(setup,0))
  var max_targets=0
  var area_errors=0
  var ranged_hits=0
  for tick in 10800:
   if not sim.wave_outcome().is_empty():break
   sim.step()
   var hits=0
   var impact=Vector2(INF,INF)
   for event in sim.drain_events():
    if event.get("source_id","")!="e1":continue
    if event.get("type","")=="hit" and event.get("kind","")=="fireball":impact=event.position
    if event.get("type","")=="damage":
     hits+=1
     if impact.is_finite() and impact.distance_to(event.position)>1.1001:area_errors+=1
     for p in roster:
      if event.get("target_id","")==p.id and p.class_id in ["archer","mage"]:ranged_hits+=1
   max_targets=maxi(max_targets,hits)
  var expected="clear" if index<5 else "party_dead"
  checks+=1
  if not errors.is_empty() or sim.wave_outcome()!=expected or area_errors>0:errors_all.append({"index":index,"errors":errors,"outcome":sim.wave_outcome(),"area_errors":area_errors})
  if index==5 and max_targets<2:errors_all.append("群攻未命中多个战士：检查事件source_id")
  out.append({"index":index,"outcome":sim.wave_outcome(),"seconds":sim.active_ticks()/60.0,"errors":errors,"max_targets_per_hit":max_targets,"area_errors":area_errors,"ranged_hits":ranged_hits})
 print("RESULT_JSON ",JSON.stringify({"passed":errors_all.is_empty(),"checks":checks,"failures":errors_all,"results":out}))
 quit(0 if errors_all.is_empty() else 1)
