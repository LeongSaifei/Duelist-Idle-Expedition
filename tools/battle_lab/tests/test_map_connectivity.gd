extends SceneTree
const Docs=preload("res://tools/battle_lab/scripts/map_documents.gd")
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
const Rules=preload("res://tools/battle_lab/scripts/map_legality.gd")
const Level=preload("res://tools/battle_lab/pve_v2/v2_level.gd")
var output := ""
var failures: Array=[]
var checks:=0
func _initialize()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output=arg.substr(6)
	call_deferred("run")
func ck(ok:bool,name:String)->void:
	checks+=1
	if not ok:failures.append(name)
	print("PASS " if ok else "FAIL ",name)
func run()->void:
	ck(Rules.validate_map({"width":3,"height":2}).is_empty(),"省略terrain视为全地面")
	ck(Rules.validate_map({"width":1,"height":1,"terrain":["F"]}).is_empty(),"单个固定远程格连通")
	ck(Rules.validate_map({"width":3,"height":1,"terrain":[".F."]}).is_empty(),"F桥接两侧地面")
	ck(not Rules.validate_map({"width":3,"height":1,"terrain":[".#."]}).is_empty(),"墙隔开的地面拒绝")
	ck(not Rules.validate_map({"width":3,"height":1,"terrain":["F#F"]}).is_empty(),"固定格不能隔墙算连通")
	ck(not Rules.validate_map({"width":2,"height":2,"terrain":["##","##"]}).is_empty(),"全障碍地图拒绝")
	ck(not Rules.validate_map({"width":2,"height":2,"terrain":[".#","#."]}).is_empty(),"对角接触不算连通且保留对角缝规则")
	var pocket={"width":5,"height":3,"terrain":["..#..","..#..","..#.."],"deployment":["10000","00000","00000"]}
	var regions:Array=Rules.find_walkable_components(pocket)
	ck(regions.size()==2 and regions[0]["size"]==6 and regions[1]["size"]==6,"未部署的孤立地面也参与检查")
	ck(str(Rules.validate_map(pocket)).contains("2个区域"),"错误显示区域数量和位置")
	ck(not Rules.validate_map({"width":3,"height":2,"terrain":["..."]}).is_empty(),"错误尺寸安全拒绝")
	var old:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/tests/fixtures/disconnected_pve_v2.json"))
	ck(str(Level.validate(old)).contains("不连通"),"不连通关卡加载校验拒绝")
	var setup:Dictionary=Level.engine_setup(old,[{"id":"p1","class_id":"archer","team":"red","position":Vector2(0.5,0.5)}])
	ck(str(setup.errors).contains("不连通"),"开战配置拒绝不连通地图")
	var keep:="user://connectivity_must_not_create_%d.json" % Time.get_ticks_usec()
	ck(str(Level.save_level(keep,old)).contains("不连通"),"保存前拒绝不连通地图")
	ck(not FileAccess.file_exists(keep),"失败保存不创建文件")
	var result:Dictionary=Level.load_level("res://tools/battle_lab/tests/fixtures/disconnected_pve_v2.json")
	ck(str(result.errors).contains("不连通"),"实际文件加载拒绝不连通地图")
	for id in ["tutorial_v2_01_mage","tutorial_v2_02_archer","tutorial_v2_03_tank","tutorial_v2_04_warrior"]:
		var level:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/data/levels/"+id+".json"))
		ck(Level.validate(level).is_empty(),id+" 新关卡合法")
		ck(Rules.find_walkable_components(level.map).size()==1,id+" 所有非障碍格连通")
	var fixture:Dictionary=Config.load_file("res://tools/battle_lab/fixtures/normal_7x10_6v10.json")
	ck(fixture.errors.is_empty(),"红蓝测试台正常夹具可加载")
	if fixture.errors.is_empty():
		var doc:Dictionary=fixture.data.duplicate(true)
		var rows:Array=[]
		for y in int(doc.map.height): rows.append("...#"+".".repeat(int(doc.map.width)-4))
		doc.map.terrain=rows
		ck(Config.normalize(Docs.to_plain(doc)).errors.is_empty(),"红蓝不连通夹具结构合法")
		ck(str(Docs.validate_document(doc)).contains("不连通"),"红蓝应用层校验拒绝不连通")
		ck(str(Docs.save_file("user://must_not_create_core_connectivity.json",doc)).contains("不连通"),"红蓝保存前检查连通性")
	for filename in DirAccess.get_files_at("res://tools/battle_lab/pve_v2/data/levels"):
		if not filename.ends_with(".json"): continue
		var level:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tools/battle_lab/pve_v2/data/levels/"+filename))
		ck(Level.validate(level).is_empty(),"全部当前样例有效："+filename)
		for template in level.enemy_templates.values():
			var damage:=float(template.get("stats",{}).get("damage",0.0))
			ck(is_equal_approx(damage,roundf(damage)),"当前敌人伤害为整数："+filename)
	var report:Dictionary={"passed":failures.is_empty(),"checks":checks,"failures":failures}
	if not output.is_empty():
		var file:=FileAccess.open(output,FileAccess.WRITE)
		if file==null:
			push_error("无法写测试报告："+output)
			quit(1)
			return
		file.store_string(JSON.stringify(report,"  "))
	print("REPORT_JSON ",JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)
