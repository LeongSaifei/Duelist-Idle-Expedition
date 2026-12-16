extends SceneTree
const Tester = preload("res://tools/battle_lab/pve_v2/pve_v2_tester.gd")
const DATA := "res://tools/battle_lab/pve_v2/data/"

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var tester := Tester.new()
	root.add_child(tester)
	var event := InputEventKey.new()
	event.keycode = KEY_F3
	event.pressed = true
	var ok := not tester._perf.visible
	tester._input(event)
	ok = ok and tester._perf.visible
	ok = ok and tester.load_level_path(DATA+"levels/intro_v2_01_first_deploy.json").is_empty()
	ok = ok and tester.load_roster_path(DATA+"rosters/intro_v2_01_first_deploy_example.json").is_empty()
	ok = ok and tester.start_battle().is_empty()
	if ok:
		tester._process(1.0/60)
		ok = tester._perf.total==1 and tester._perf.text.contains("P99")
		print(tester._perf.text)
		tester._perf.record(4001,1000,0,0,tester._session,true)
		ok = ok and tester._perf.over>=1
		tester._input(event)
		ok = ok and not tester._perf.visible
	tester.close()
	tester.free()
	print("F3 monitor: ",ok)
	quit(0 if ok else 1)
