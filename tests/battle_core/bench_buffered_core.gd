extends SceneTree
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")

func _initialize() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var eq := arg.find("=")
		if eq >= 0: args[arg.substr(0,eq)] = arg.substr(eq+1)
	var mode: String = args.get("--mode","sync")
	var fixture: String = args.get("--fixture","res://tests/fixtures/point_circle/hardest_8v12.json")
	var steps := int(args.get("--steps","600"))
	var speed := float(args.get("--speed","1"))
	var delay_us := int(args.get("--delay","0"))
	var delay_every := int(args.get("--delay-every","30"))
	var out: String = args.get("--out","user://bench_buffered.json")
	var cfg: Dictionary = Config.load_file(fixture)
	if not cfg.errors.is_empty():push_error(str(cfg.errors));quit(1);return
	var player = null
	var sim = null
	var errors: Array
	var began := Time.get_ticks_usec()
	var loading_work: Array = []
	if mode == "buffered":
		var Playback = load("res://scripts/battle_core/point_circle/buffered_playback.gd")
		player = Playback.new()
		errors = player.start(cfg.data.map,cfg.data.placements,cfg.data.classes,cfg.data.options,{"diagnostic_step_delay_usec":delay_us,"diagnostic_delay_every_ticks":delay_every})
		if not errors.is_empty():push_error(str(errors));player.close();quit(1);return
		player.set_speed(speed)
		while player.get_status() == "loading":
			var before := Time.get_ticks_usec()
			player.advance(0.0)
			loading_work.append(Time.get_ticks_usec()-before)
			if Time.get_ticks_usec()-began > 15000000:push_error("LOADING_TIMEOUT");player.close();quit(1);return
			OS.delay_usec(1000)
		if player.get_status() == "error":push_error(str(player.get_errors()));player.close();quit(1);return
	else:
		sim = Sim.new()
		errors = sim.start(cfg.data.map,cfg.data.placements,cfg.data.classes,cfg.data.options)
		if not errors.is_empty():push_error(str(errors));quit(1);return
	var ready_us := Time.get_ticks_usec()-began
	var started := Time.get_ticks_usec()
	var last_frame := started
	var main_us: Array = []
	var frame_intervals_us: Array = []
	var step_times_us: Array = []
	var queued: Array = []
	var consumed := 0
	var hash := HashingContext.new();hash.start(HashingContext.HASH_SHA256)
	var packet_bytes_total := 0
	var packet_bytes_max := 0
	var sync_accumulator := 0.0
	var _displayed_snapshot := {}
	var stats := {}
	while consumed < steps:
		var frame_start := Time.get_ticks_usec()
		frame_intervals_us.append(frame_start-last_frame);last_frame=frame_start
		var delta := minf(1.0/60.0,float(steps-consumed)*Sim.STEP/speed)
		var packets: Array = []
		var tick_start := Time.get_ticks_usec()
		if mode == "buffered":
			packets = player.advance(delta)
			_displayed_snapshot = player.snapshot()
		else:
			sync_accumulator += delta*speed
			while sync_accumulator+1e-12 >= Sim.STEP and consumed+packets.size()<steps and sim.get_status()=="running":
				var step_start := Time.get_ticks_usec();sim.step();step_times_us.append(Time.get_ticks_usec()-step_start)
				var tick: int = consumed+packets.size()+1
				if delay_us>0 and tick%delay_every==0:OS.delay_usec(delay_us)
				packets.append({"tick":tick,"snapshot":sim.snapshot(),"events":sim.drain_events()})
				sync_accumulator-=Sim.STEP
			if not packets.is_empty():_displayed_snapshot=packets[-1].snapshot
		main_us.append(Time.get_ticks_usec()-tick_start)
		for packet in packets:
			if int(packet.tick)!=consumed+1:
				push_error("TICK_GAP "+str([consumed,packet.tick]))
				if player!=null:player.close()
				quit(1);return
			var bytes := var_to_bytes([packet.snapshot,packet.events]);hash.update(bytes)
			packet_bytes_total+=bytes.size();packet_bytes_max=maxi(packet_bytes_max,bytes.size());consumed+=1
		if player!=null:
			stats=player.get_stats();queued.append(stats.producer.queued_ticks)
			if player.get_status()=="error":push_error(str(player.get_errors()));player.close();quit(1);return
			if player.get_status()=="finished" and consumed<steps:break
		elif sim.get_status()=="finished":break
		if Time.get_ticks_usec()-started>30000000:
			push_error("PLAY_TIMEOUT")
			if player!=null:player.close()
			quit(1);return
		var remaining := 16667-(Time.get_ticks_usec()-frame_start)
		if remaining>0 and consumed<steps:OS.delay_usec(remaining)
	var play_wall_us := Time.get_ticks_usec()-started
	var outcome: String = player.get_result() if player!=null else sim.get_result()
	if player!=null:stats=player.get_stats();player.close()
	var result := {"mode":mode,"fixture":fixture,"speed":speed,"delay_us":delay_us,"delay_every":delay_every,"requested_ticks":steps,"consumed_ticks":consumed,"digest":hash.finish().hex_encode(),"ready_us":ready_us,"loading_work_us":loading_work,"play_wall_us":play_wall_us,"main_work_us":main_us,"frame_intervals_us":frame_intervals_us,"core_step_us":step_times_us,"queued":queued,"stats":stats,"result":outcome,"packet_bytes_total":packet_bytes_total,"packet_bytes_max":packet_bytes_max,"sim_seconds":consumed*Sim.STEP,"actual_speed":float(consumed)*Sim.STEP/(float(play_wall_us)/1e6)}
	FileAccess.open(out,FileAccess.WRITE).store_string(JSON.stringify(result))
	print("BUFFER_BENCH_OK ",mode," ticks=",consumed," ready_ms=",ready_us/1000.0," digest=",result.digest)
	quit(0)
