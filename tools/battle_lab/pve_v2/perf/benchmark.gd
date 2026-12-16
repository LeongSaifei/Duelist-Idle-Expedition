extends SceneTree
## Lab only. Never scan campaign or legacy PvE folders.
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Run = preload("res://tools/battle_lab/pve_v2/v2_run.gd")
const Session = preload("res://tools/battle_lab/pve_v2/v2_session.gd")
const DATA := "res://tools/battle_lab/pve_v2/data/"
var output: FileAccess
var bad := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if args.size() else "core"
	if mode not in ["core","profile","1x","2x"]:
		quit(2)
		return
	var suffix := ""
	if args.size()>1:
		if not args[1].is_valid_filename() or not FileAccess.file_exists(DATA+"levels/"+args[1]+".json"):
			quit(2)
			return
		suffix = "_" + args[1]
	output = FileAccess.open("user://lab_" + mode + suffix + ".jsonl", FileAccess.WRITE)
	if not output:
		printerr("Cannot write user://")
		quit(2)
		return
	print(output.get_path_absolute())
	var count := 0
	for file in DirAccess.get_files_at(DATA+"levels"):
		if not file.ends_with(".json") or (args.size()>1 and file.get_basename()!=args[1]):
			continue
		count += 1
		var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA+"levels/"+file))
		var row := {"source":"battle_lab_v2","file":file,"id":level.id,"name":level.name,"mode":mode,"seed":level.rules.default_seed,"waves":level.waves.size()}
		var team := _team(level,row)
		row.placements = team
		var errors := Level.validate_roster(level,team)
		if errors.is_empty():
			var setup := Level.engine_setup(level,Level.runtime_placements(level,team))
			if mode in ["core","profile"]:
				_core(setup,row)
			else:
				_play(setup,row,2 if mode=="2x" else 1)
		else:
			row.error = errors
		if not row.has("result") or row.has("error"):
			bad = true
		output.store_line(JSON.stringify(row))
		output.flush()
		print(file," ",row.get("result",row.get("error","failed"))," ",row.get("ticks",row.get("frames",0))," ",row.get("cost",{}))
	output.close()
	quit(1 if bad or count==0 else 0)

func _team(level: Dictionary,row: Dictionary) -> Array:
	for file in DirAccess.get_files_at(DATA+"rosters"):
		if not file.ends_with(".json"): continue
		var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA+"rosters/"+file))
		if roster.level_id==level.id and Level.validate_roster(level,roster.placements).is_empty():
			row.roster=file
			return roster.placements
	row.roster="auto"
	var cells := Level.deployment_cells(level)
	var n := mini(cells.size(),int(level.rules.max_units))
	var team := []
	for i in n:
		var cell: Vector2i = cells[floori((i+0.5)*cells.size()/n)]
		team.append({"id":"p%d"%(i+1),"class_id":["tank","warrior","mage","archer","priest","archer"][i%6],"cell":[cell.x,cell.y]})
	return team

func _stats(samples: Array) -> Dictionary:
	if samples.is_empty(): return {}
	var total := 0.0
	var over := 0
	for us in samples:
		total += us
		if us>5000: over+=1
	samples.sort()
	var n := samples.size()
	return {"n":n,"avg":total/n/1000.0,"p95":samples[ceili(n*0.95)-1]/1000.0,"p99":samples[ceili(n*0.99)-1]/1000.0,"max":samples[-1]/1000.0,"over5":over}

func _core(setup: Dictionary,row: Dictionary) -> void:
	var sim = Run.new()
	if row.mode == "profile":
		sim = load("res://tools/battle_lab/pve_v2/perf/profile_run.gd").new()
	var errors: Array = sim.begin(setup)
	if not errors.is_empty():
		row.error=errors
		return
	var costs := []
	var starts := []
	var peak := 0
	var copies := []
	var worst := 0
	var frames := []
	while true:
		frames.clear()
		var t := Time.get_ticks_usec()
		var done: bool = sim.pump(1,frames)
		var us := Time.get_ticks_usec()-t
		if done: break
		var f: Dictionary = frames[0]
		peak=maxi(peak,f.snapshot.units.size())
		if row.mode=="profile" and (f.tick%30==0 or f.wave_final):
			copies.append(_sample_copy(f))
		if f.wave_start:
			starts.append(us/1000.0)
		else:
			costs.append(us)
			if us>worst:
				worst=us
				row.worst=[f.wave_index+1,f.tick]
	row.peak_units=peak
	row.open_ms=starts
	row.nav=sim.get("_navigation_cache").stats()
	row.cost=_stats(costs)
	row.ticks=costs.size()
	row.result=sim.result()
	row.summary=sim.summary()
	if row.mode=="profile":
		row.phase_us=sim.timings
		row.copy_samples=copies
	if row.summary.reason=="wave_setup_failed": row.error="wave_setup_failed"

func _play(setup: Dictionary,row: Dictionary,speed: int) -> void:
	var session := Session.new()
	var t := Time.get_ticks_usec()
	var errors := session.begin(setup)
	row.start_ms=(Time.get_ticks_usec()-t)/1000.0
	if not errors.is_empty():
		row.error=errors
		session.close()
		return
	var costs := []
	var advance := []
	var snapshot := []
	var start := Time.get_ticks_usec()
	var low := 180
	var deadline := start
	while session.get_status() not in ["finished","error"]:
		var delay := deadline-Time.get_ticks_usec()
		if delay>0: OS.delay_usec(delay)
		t=Time.get_ticks_usec()
		session.advance(speed/60.0)
		var mid := Time.get_ticks_usec()
		session.playback_snapshot()
		var end := Time.get_ticks_usec()
		advance.append(mid-t)
		snapshot.append(end-mid)
		costs.append(end-t)
		deadline=maxi(deadline+16667,end)
		var state: Dictionary = session.get("_buffer").poll_state()
		if not state.producer_done: low=mini(low,state.buffered)
		if end-start>900000000:
			row.error="watchdog"
			break
	var diag := session.diagnostics()
	row.result=session.get_result()
	if not diag.errors.is_empty(): row.error=diag.errors
	row.underflows=diag.underflow_count
	row.frames=diag.consumed_frames
	row.visual_publications=diag.visual_publications
	row.snapshot_api='playback_snapshot'
	row.low=low
	row.wall_s=(Time.get_ticks_usec()-start)/1000000.0
	t=Time.get_ticks_usec()
	session.close()
	row.close_ms=(Time.get_ticks_usec()-t)/1000.0
	row.cost=_stats(costs)
	row.advance=_stats(advance)
	row.snapshot=_stats(snapshot)


## Diagnostic only. The filtered state is never given to gameplay or rendering.
func _sample_copy(frame: Dictionary) -> Dictionary:
	var original: Dictionary = frame.snapshot
	var live := original.duplicate(false)
	live.units = original.units.filter(func(unit): return unit.hp > 0)
	var t := Time.get_ticks_usec()
	var full_clone := original.duplicate(true)
	var mid := Time.get_ticks_usec()
	var live_clone := live.duplicate(true)
	var end := Time.get_ticks_usec()
	return {"wave":frame.wave_index+1,"tick":frame.tick,"units":full_clone.units.size(),
		"live":live_clone.units.size(),"full_us":mid-t,"live_us":end-mid}
