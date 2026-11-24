extends SceneTree
## Actual mouse/keyboard interaction in the art workspace, with isolated assignments.
const Expedition=preload("res://scripts/models/expedition.gd")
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
	await settle()
	# An embedded popup may receive native focus after its first key event.
	var deadline:=Time.get_ticks_msec()+3000
	while popup.visible and popup.get_focused_item()!=option.item_count-1 and Time.get_ticks_msec()<deadline:
		await key(root,KEY_DOWN)
	check(popup.get_focused_item()==option.item_count-1,"keyboard reaches final menu row")
	await key(root,KEY_ENTER);await settle()
func run() -> void:
	previous_mouse=DisplayServer.mouse_get_position()
	root.size=Vector2i(1440,960);root.content_scale_size=root.size;root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.transparent=false;root.transparent_bg=false;root.borderless=false;root.unfocusable=false
	root.gui_embed_subwindows=true
	var editor:=Editor.new();editor.assignment_path="user://map_theme_native_assignments.json";root.add_child(editor);editor.open_level("stage_001")
	await settle()
	await create_timer(.35).timeout
	var source: Dictionary=editor._source_map.duplicate(true)
	var picker: OptionButton=editor._recipe_picker
	var latest:=str(picker.get_item_text(picker.item_count-1))
	await choose_last(picker)
	check(Art.settings(editor.preview_map()).theme==latest,"keyboard menu choice applies the selected recipe")
	await click(editor._restore);check(Art.settings(editor.preview_map()).theme=="art_spring_shrine","restore reverts the draft without saving")
	await choose_last(picker)
	editor._request_level("stage_002");await settle()
	check(editor._switch_dialog.visible,"dirty level switch requires explicit confirmation")
	await click(editor._switch_dialog.get_cancel_button());check(editor.level_id=="stage_001" and not editor._switch_dialog.visible,"cancel dismisses dialog and preserves current map and draft")
	await click(editor._save)
	check(Library.assignments(editor.assignment_path).has("stage_001"),"actual save writes only isolated level art configuration")
	editor.open_level("stage_001");await settle()
	check(Art.settings(editor.preview_map()).theme==latest,"reopening same level reads its saved appearance")
	await choose_last(editor._light_picker)
	check(Art.settings(editor.preview_map()).effects.profile=="night","actual light menu selects night independently")
	check(editor._board._effects.materials.backdrop.get_shader_parameter("night_mix")==1.0,"preview uses actual night shader")
	var before:=editor.preview_map()
	await click(editor._board)
	check(editor.preview_map()==before,"clicking the preview does not paint")
	editor.request_close();await settle()
	check(editor._switch_dialog.visible,"closing with edits offers to keep the draft")
	await click(editor._switch_dialog.get_cancel_button())
	check(editor.has_unsaved_changes() and editor.level_id=="stage_001","cancel keeps the selected lighting")
	editor._request_level("stage_002");await settle()
	await click(editor._switch_dialog.get_ok_button())
	check(editor.level_id=="stage_002" and not editor.has_unsaved_changes(),"discard switches to the requested stage")
	check(Expedition.map_of(0)==source,"all native operations preserve the source map")
	DirAccess.remove_absolute(editor.assignment_path)
	DisplayServer.warp_mouse(previous_mouse)
	print("THEME_NATIVE_SMOKE: ",checks," checks; ",failures," failures; no source map or player save written")
	quit(1 if failures else 0)
