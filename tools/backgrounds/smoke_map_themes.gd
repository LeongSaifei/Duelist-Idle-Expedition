extends SceneTree
## Actual mouse/keyboard interaction in the art workspace, with isolated assignments.
const Editor=preload("res://tools/battle_lab/ui/map_theme_editor.gd")
const Art=preload("res://scripts/battle_art/board_art_config.gd")
const Library=preload("res://scripts/battle_art/board_art_library.gd")
var checks:=0
var failures:=0
var previous_mouse:=Vector2i.ZERO
func _initialize() -> void:run.call_deferred()
func settle() -> void:
	for i in range(6):await process_frame
	await RenderingServer.frame_post_draw
func check(condition: bool,message: String) -> void:
	checks+=1
	if condition:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func click(control: Control) -> void:
	var window:=control.get_window();var point:=control.get_global_rect().get_center()
	if window.is_embedded():
		point+=Vector2(window.position)
		window=root
	window.grab_focus();await create_timer(.15).timeout
	window.warp_mouse(point)
	var motion:=InputEventMouseMotion.new();motion.position=point;motion.window_id=window.get_window_id();window.push_input(motion,true)
	await settle()
	for down in [true,false]:
		var event:=InputEventMouseButton.new();event.position=point;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down;event.window_id=window.get_window_id()
		window.push_input(event,true);await process_frame
	await settle()
func key(window: Window,code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new();event.keycode=code;event.pressed=down;event.window_id=window.get_window_id();window.push_input(event,true);await process_frame
func choose_last(option: OptionButton) -> void:
	await click(option)
	var popup:=option.get_popup()
	check(popup.visible,"actual click opens option menu")
	# Drain asynchronous WM mouse-enter events before keyboard navigation;
	# otherwise a late pointer hover can replace the keyboard's highlighted row.
	root.warp_mouse(Vector2(root.size.x-8,8))
	await create_timer(.25).timeout
	popup.grab_focus()
	for i in range(option.item_count):
		if popup.get_focused_item()==option.item_count-1:break
		await key(root,KEY_DOWN)
	await key(root,KEY_ENTER);await settle()
func button(node: Node,title: String) -> Button:
	if node is Button and node.text==title:return node
	for child in node.get_children():
		var found:=button(child,title)
		if found:return found
	return null
func run() -> void:
	previous_mouse=DisplayServer.mouse_get_position()
	root.size=Vector2i(1440,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.transparent=false;root.transparent_bg=false;root.borderless=false;root.unfocusable=false
	root.gui_embed_subwindows=true
	var editor:=Editor.new();editor.assignment_path="user://map_theme_native_assignments.json";root.add_child(editor);editor.open_level("r1_s1")
	await settle()
	await create_timer(.35).timeout
	var source: Dictionary=editor._source_map.duplicate(true)
	var latest: String=Art.THEMES.back()
	await choose_last(editor._selectors.theme)
	check(Art.settings(editor.data.map).theme==latest,"keyboard menu choice applies the newest scene")
	await click(button(editor,"撤销"));check(Art.settings(editor.data.map).theme=="spring_shrine","actual undo button restores prior theme")
	await click(button(editor,"重做"));check(Art.settings(editor.data.map).theme==latest,"actual redo button restores edit")
	editor._request_level("r1_s2");await settle()
	check(editor._switch_dialog.visible,"dirty level switch requires explicit confirmation")
	await click(editor._switch_dialog.get_cancel_button());check(editor.level_id=="r1_s1" and not editor._switch_dialog.visible,"cancel dismisses dialog and preserves current map and draft")
	await click(button(editor,"保存到此关卡"))
	check(Library.assignments(editor.assignment_path).has("r1_s1"),"actual save writes only isolated level art configuration")
	editor.open_level("r1_s1");await settle()
	check(Art.settings(editor.data.map).theme==latest,"reopening same level reads its saved appearance")
	await choose_last(editor._selectors.profile)
	check(Art.settings(editor.data.map).effects.profile=="night","actual light menu selects night independently")
	check(editor._board._effects.materials.backdrop.get_shader_parameter("night_mix")==1.0,"preview uses actual night shader")
	await click(editor._motion_toggle)
	check(not Art.settings(editor.data.map).effects.motion,"actual motion toggle freezes animation")
	editor._board._effects.set_time(5);await settle()
	var first:=root.get_texture().get_image()
	await settle();var second:=root.get_texture().get_image()
	check(first.get_data()==second.get_data(),"frozen shaders and particles keep viewport pixels stable")
	check(editor._source_map==source and editor.validate_document().is_empty(),"all native operations preserve source geometry")
	DirAccess.remove_absolute(editor.assignment_path)
	DisplayServer.warp_mouse(previous_mouse)
	print("THEME_NATIVE_SMOKE: ",checks," checks; ",failures," failures; no source map or player save written")
	quit(1 if failures else 0)
