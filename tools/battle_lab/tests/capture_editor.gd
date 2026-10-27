extends SceneTree
var lab
func _initialize()->void:call_deferred("run")
func run()->void:
    lab=load("res://tools/battle_lab/main.tscn").instantiate()
    root.add_child(lab)
    await process_frame
    var errors:Array=lab.open_map_editor()
    if not errors.is_empty():push_error(str(errors));lab.queue_free();quit(1);return
    await process_frame
    var path:="user://editor.png"
    var invalid:=false
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture="):path=arg.substr(10)
        if arg=="--invalid=1":invalid=true
    if invalid:
        var editor=lab.get("_map_editor")
        var draft:Dictionary=editor.get_document()
        draft.map={"id":"bad_draft","name":"对角缝提示示例","width":6,"height":5,"terrain":["......","..#...","...#..","......","......"],"deployment":["110022","110022","110022","110022","110022"]}
        draft.placements=[]
        editor.open_document(draft)
    await process_frame
    await RenderingServer.frame_post_draw
    var err:=root.get_texture().get_image().save_png(path)
    print("EDITOR_CAPTURE ",err," ",path)
    lab.queue_free()
    await process_frame
    quit(0 if err==OK else 1)
