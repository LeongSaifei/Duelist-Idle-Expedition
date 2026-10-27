extends SceneTree
const Docs=preload("res://tools/battle_lab/scripts/map_documents.gd")
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,name:String)->void:
    checks+=1
    if not ok:failures.append(name);push_error(name)
func run()->void:
    var lab=load("res://tools/battle_lab/ui/lab.gd").new()
    root.add_child(lab)
    await process_frame
    var original:Dictionary=lab.data.duplicate(true)
    check(lab.open_map_editor().is_empty(),"open editor from prepare")
    await process_frame
    var editor=lab.get("_map_editor")
    check(editor!=null and not lab.get("_main_panel").visible,"editor overlays main controls")
    var editor_before:Dictionary=editor.get_document()
    var oversized:Dictionary=editor_before.duplicate(true)
    oversized.map.width=33
    oversized.map.deployment=[]
    oversized.map.terrain=[]
    oversized.placements=[]
    for row in range(int(oversized.map.height)):
        oversized.map.deployment.append("0".repeat(33))
        oversized.map.terrain.append(".".repeat(33))
    check(Docs.save_file("user://oversized_editor.json",oversized).is_empty(),"large source valid outside editor")
    check(not editor.load_document("user://oversized_editor.json").is_empty() and var_to_bytes(editor.get_document())==var_to_bytes(editor_before),"oversized editor load preserves draft")
    editor.data.map.name="discarded name"
    check(var_to_bytes(lab.data)==var_to_bytes(original),"draft edits isolated")
    lab.close_map_editor()
    await process_frame
    check(lab.get("_map_editor")==null and lab.get("_main_panel").visible,"cancel restores main")
    check(var_to_bytes(lab.data)==var_to_bytes(original),"cancel preserves battle map")
    check(lab.open_map_editor().is_empty(),"reopen")
    await process_frame
    editor=lab.get("_map_editor")
    var size_error:Array=editor.resize_map(int(original.map.width)+1,int(original.map.height))
    check(size_error.is_empty(),"editor resize")
    var draft:Dictionary=editor.get_document()
    check(editor.validate_document().is_empty(),"resized document valid")
    editor.apply_requested.emit(draft)
    await process_frame
    check(lab.get("_map_editor")==null and int(lab.data.map.width)==int(original.map.width)+1,"apply adopts and closes")
    check(lab.phase=="preparing","apply stays preparing")
    check(lab.begin_battle().is_empty(),"edited map can start")
    check(not lab.open_map_editor().is_empty(),"cannot edit active battle")
    lab.reset_battle()
    check(lab.phase=="preparing","reset after editor battle")
    lab.queue_free()
    await process_frame
    var path:="user://map_editor_integration.json"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--out="):path=arg.substr(6)
    FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"passed":failures.is_empty()},"  "))
    print("MAP_EDITOR_INTEGRATION ",checks," failures=",failures)
    quit(0 if failures.is_empty() else 1)
