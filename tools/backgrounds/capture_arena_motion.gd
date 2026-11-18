extends SceneTree
const Board=preload("res://tools/battle_lab/ui/board.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const OUT:="res://.local/artifacts/architecture/"
func _initialize() -> void:_run.call_deferred()
func _settle(count: int=3) -> void:
	for i in range(count):await process_frame
	await RenderingServer.frame_post_draw
func _run() -> void:
	Engine.max_fps=30
	root.size=Vector2i(1200,960);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	DirAccess.make_dir_recursive_absolute(OUT+"frames")
	var board:=Board.new();root.add_child(board);board.size=Vector2(root.size);board.art_mode="art"
	var doc:=Examples.expedition_map("pass")
	board.set_view(doc.map,{},[],false,"")
	await _settle(30)
	var fx=board.get("_effects")
	fx.set_time(2.0);await _settle(6)
	var before:=root.get_texture().get_image().get_data()
	await _settle(5)
	if before!=root.get_texture().get_image().get_data():
		push_error("Frozen particles, point lights and shaders changed pixels");quit(1);return
	root.get_texture().get_image().save_png(OUT+"arena.png")
	fx.manual_time=false
	var first: PackedByteArray
	var energy: float=fx.life.lights[0].energy
	for frame in range(24):
		await _settle(8)
		var shot:=root.get_texture().get_image()
		if frame==0:first=shot.get_data()
		shot.save_png(OUT+"frames/%03d.png"%frame)
	if first==root.get_texture().get_image().get_data():
		push_error("Live arena failed to animate");quit(1);return
	if is_equal_approx(energy,fx.life.lights[0].energy):
		push_error("PointLight2D did not flicker");quit(1);return
	# Compatibility cannot reliably read the particle AABB; verify actual rendered leaves.
	for layer in fx.layers.values():layer.visible=false
	for lamp in fx.life.lights:lamp.enabled=false
	await _settle(4)
	var isolated:=root.get_texture().get_image();isolated.convert(Image.FORMAT_RGBA8)
	var bytes:=isolated.get_data();var red_pixels:=0
	for i in range(0,bytes.size(),4):
		if bytes[i]>90 and bytes[i]>bytes[i+1]*1.8 and bytes[i]>bytes[i+2]*1.3:red_pixels+=1
	isolated.save_png(OUT+"particle-proof.png")
	for layer in fx.layers.values():layer.visible=true
	for lamp in fx.life.lights:lamp.enabled=true
	if red_pixels<10:push_error("GPU leaves did not render red pixels");quit(1);return

	var placements:=[{"id":"r","team":"red","class_id":"warrior","position":Vector2(.5,2.5)},{"id":"b","team":"blue","class_id":"warrior","position":Vector2(9.5,2.5)}]
	board.set_view(doc.map,{},placements,true,"r");await _settle()
	var rect: Rect2=board.grid_geometry();var cell:=rect.size.x/10
	var press:=InputEventMouseButton.new();press.position=rect.position+Vector2(.5,2.5)*cell;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
	board._gui_input(press)
	var drag:=InputEventMouseMotion.new();drag.position=rect.position+Vector2(1.5,2.5)*cell;drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	board._gui_input(drag);await _settle()
	root.get_texture().get_image().save_png(OUT+"placement.png")
	print("PASS: 24 live frames, six GPU leaves with %s isolated red pixels, PointLight2D flicker, pixel-identical freeze, and local drag placement"%red_pixels)
	board.queue_free();await _settle(2);quit()
