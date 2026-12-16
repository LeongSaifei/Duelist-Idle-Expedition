extends SceneTree
## Compare the public full-frame run with buffered playback. No speed-dependent
## event thinning, including the frame that ends each wave.
const Level = preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const Run = preload("res://tools/battle_lab/pve_v2/v2_run.gd")
const Session = preload("res://tools/battle_lab/pve_v2/v2_session.gd")
const Board = preload("res://tools/battle_lab/pve_v2/board_view.gd")
const DATA := "res://tools/battle_lab/pve_v2/data/"
var failed := false

func _initialize() -> void:
	call_deferred("_check")

func _expect(value: bool, reason: String) -> void:
	if not value and not failed:
		printerr("FAIL P0 ",reason)
		failed = true

func _check() -> void:
	var board := Board.new()
	var source := {"units":[{"id":"p1","hp":27}]}
	board.set_battle_snapshot(source)
	source.units[0].hp = 0
	_expect(board.battle_snapshot.units[0].hp == 27,"setter must isolate input")
	var exposed := board.battle_snapshot
	exposed.units.clear()
	_expect(board.battle_snapshot.units.size() == 1,"getter must isolate nested data")
	board.free()
	_play("intro_v2_01_first_deploy","intro_v2_01_first_deploy_example",2)
	_play("intro_v2_07_hold_position","intro_v2_07_hold_position_example",1)
	_play("priest_boss_mirror_court","",2)
	if "--mage" in OS.get_cmdline_user_args():
		_play("mage_boss_crossroads","roster-09",2)
	print("P0 playback parity: ",not failed)
	quit(1 if failed else 0)

func _play(id: String, roster: String, speed: int) -> void:
	if failed:
		return
	var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA+"levels/"+id+".json"))
	var team := []
	if roster != "":
		team = JSON.parse_string(FileAccess.get_file_as_string(DATA+"rosters/"+roster+".json")).placements
	else:
		var cells := [[10,1],[1,3],[12,4],[0,6],[11,7],[2,9]]
		for i in cells.size():
			team.append({"id":"p%d"%(i+1),"class_id":["tank","warrior","mage","archer","priest","archer"][i],"cell":cells[i]})
	var setup := Level.engine_setup(level,Level.runtime_placements(level,team))
	var ref := Run.new()
	var session := Session.new()
	_expect(ref.begin(setup).is_empty() and session.begin(setup).is_empty(),id+" setup")
	if failed:
		session.close()
		return
	var original := session.snapshot()
	var escaped := session.snapshot()
	escaped.units[0].hp = -123
	escaped.units.clear()
	_expect(session.snapshot()==original,"public snapshot isolation")
	var done := 0
	var merged := 0
	var removed := 0
	var death_events := 0
	var event_count := 0
	var held := {}
	var backup := {}
	var limit := Time.get_ticks_msec()+240000
	while session.get_status() not in ["finished","error"] and not failed:
		if Time.get_ticks_msec()>limit:
			_expect(false,id+" timeout")
			break
		var before := session.diagnostics()
		if before.status in ["combat","victory_tail"] and before.buffer.buffered < speed and not before.buffer.producer_done:
			OS.delay_usec(500)
			continue
		var actual := session.advance(speed/60.0)
		var after := session.diagnostics()
		var count := int(after.consumed_frames)-done
		if count==0:
			_expect(actual.is_empty(),id+" wait events")
			continue
		done += count
		if count>1:
			merged += 1
		_expect(int(after.visual_publications)-int(before.visual_publications)==1,id+" publications")
		var frames := []
		ref.pump(count,frames)
		var expected := []
		for f in frames:
			expected.append_array(f.events)
		_expect(expected==actual,id+" event order at "+str(done))
		event_count += actual.size()
		for e in actual:
			if e.get("type","")=="death":
				death_events+=1
		var full: Dictionary = frames.back().snapshot
		var view := session.playback_snapshot()
		var visible: Array = full.units.filter(func(u): return u.team=="red" or u.hp>0)
		removed = maxi(removed,full.units.size()-visible.size())
		_expect(view.units==visible,id+" filtered units at "+str(done))
		for k in ["dead_players","dead_enemies","enemy_count","tick","projectiles","mage_bosses","priest_bosses"]:
			_expect(view.get(k)==full.get(k),id+" "+k+" at "+str(done))
		if held.is_empty():
			held=view
			backup=view.duplicate(true)
	var final_frames := []
	_expect(ref.pump(1,final_frames) and final_frames.size()==1 and final_frames[0].kind=="end",id+" complete stream")
	_expect(held==backup,id+" previously published view changed")
	_expect(session.get_errors().is_empty() and session.get_result()==ref.result(),id+" outcome")
	_expect(merged>0 if speed==2 else merged==0,id+" coalescing")
	_expect(death_events>0,id+" death events")
	if id.begins_with("mage"):
		_expect(removed>100,"summon stress")
	print(id," consumed=",done," merged=",merged," events=",event_count," deaths=",death_events," peak_removed=",removed)
	session.close()
