extends SceneTree
const Config=preload("res://scripts/battle_core/point_circle/config.gd")
const Docs=preload("res://tools/battle_lab/scripts/map_documents.gd")
const Rules=preload("res://tools/battle_lab/scripts/map_legality.gd")
var failures:Array[String]=[]
var checks:=0
func _initialize()->void: call_deferred("run")
func check(ok:bool,name:String)->void:
    checks+=1
    if not ok:failures.append(name);push_error(name)
func run()->void:
    var lab=load("res://tools/battle_lab/ui/lab.gd").new()
    root.add_child(lab)
    await process_frame
    var original:Dictionary=lab.data.duplicate(true)
    var invalid:Dictionary=original.duplicate(true)
    invalid["map"]={"id":"diagonal_test","name":"非法对角缝","width":4,"height":4,"terrain":["#...",".#..","....","...."],"deployment":["0000","0000","0000","0000"]}
    invalid["placements"]=[]
    check(Config.normalize(Docs.to_plain(invalid)).errors.is_empty(),"fixture structurally valid")
    check(not Docs.validate_document(invalid).is_empty(),"shared document rejects topology")
    var target:="user://must_not_overwrite.json"
    FileAccess.open(target,FileAccess.WRITE).store_string("ORIGINAL_BYTES")
    check(not Docs.save_file(target,invalid).is_empty(),"document save rejects diagonal")
    check(FileAccess.get_file_as_string(target)=="ORIGINAL_BYTES","document rejected save preserves bytes")
    var badpath:="user://bad_level.json"
    FileAccess.open(badpath,FileAccess.WRITE).store_string(JSON.stringify(Docs.to_plain(invalid)))
    check(not lab.load_fixture(badpath).is_empty(),"lab load rejects diagonal")
    check(var_to_bytes(lab.data)==var_to_bytes(original),"failed load preserves battle data")
    check(not lab.apply_map_document(invalid).is_empty(),"lab apply rejects diagonal")
    check(var_to_bytes(lab.data)==var_to_bytes(original),"failed apply preserves battle data")
    lab.data=invalid.duplicate(true)
    var errors:Array=lab.begin_battle()
    check(not errors.is_empty() and str(errors).contains("对角缝"),"start rejects illegal topology before spawning worker")
    check(lab.phase=="preparing" and lab.player.get_status() in ["idle","stopped"],"rejected start has no worker")
    check(not lab.save_fixture(target).is_empty(),"lab save rejects diagonal")
    check(FileAccess.get_file_as_string(target)=="ORIGINAL_BYTES","lab rejected save preserves bytes")
    for name in ["fixture_boss.json","fixture_normal.json","fixture_stress.json","hardest_8v12.json","normal_7x10_6v10.json","stress_7x10_6v10.json"]:
        check(Docs.load_file("res://tools/battle_lab/fixtures/"+name).errors.is_empty(),"preset legal "+name)
    check(not Rules.validate_map({"width":[],"height":3}).is_empty(),"bad dimension safe")
    lab.queue_free()
    await process_frame
    var report:={"checks":checks,"failures":failures,"passed":failures.is_empty()}
    var path:="user://map_gates.json"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--out="):path=arg.substr(6)
    FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"  "))
    print("MAP_GATES ",checks," failures=",failures)
    quit(0 if failures.is_empty() else 1)
