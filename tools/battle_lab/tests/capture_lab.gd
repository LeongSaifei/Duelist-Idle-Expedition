extends SceneTree
var lab
var fixture := ""
var target := 0.0
var path := ""
func _initialize() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--fixture="): fixture=arg.substr(10)
        if arg.begins_with("--time="): target=float(arg.substr(7))
        if arg.begins_with("--capture="): path=arg.substr(10)
    call_deferred("run_capture")
func run_capture() -> void:
    var scene=load("res://tools/battle_lab/main.tscn")
    lab=scene.instantiate()
    root.add_child(lab)
    await process_frame
    if not fixture.is_empty():
        var errors:Array=lab.load_fixture(fixture)
        if not errors.is_empty(): push_error(str(errors)); lab.queue_free();quit(1);return
    if target>0.0:
        var errors:Array=lab.begin_battle()
        if not errors.is_empty(): push_error(str(errors));lab.queue_free();quit(1);return
        var deadline:=Time.get_ticks_msec()+20000
        while float(lab.snapshot.get("time",0.0))<target and Time.get_ticks_msec()<deadline:
            await process_frame
        if float(lab.snapshot.get("time",0.0))<target:push_error("CAPTURE_PLAY_TIMEOUT");lab.queue_free();quit(1);return
        lab.pause_battle(true)
    await process_frame
    await RenderingServer.frame_post_draw
    var image:=root.get_texture().get_image()
    var err:=image.save_png(path)
    print("LAB_CAPTURE ",err," ",path)
    lab.queue_free()
    await process_frame
    quit(0 if err==OK else 1)
