extends SceneTree
const Lab=preload("res://tools/battle_lab/ui/lab.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
var checks:=0
var failures:=0
func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:_run.call_deferred()
func _button(board: Control,at: Vector2,pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.position=at;event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
	board._gui_input(event)
func _motion(board: Control,at: Vector2) -> void:
	var event:=InputEventMouseMotion.new()
	event.position=at;event.button_mask=MOUSE_BUTTON_MASK_LEFT
	board._gui_input(event)
func _run() -> void:
	root.size=Vector2i(1440,1000);root.content_scale_size=root.size
	var lab:=Lab.new();root.add_child(lab)
	var document:=Examples.document(6,5,"none")
	document.placements=[{"id":"drag_red","team":"red","class_id":"warrior","position":Vector2(.5,2.5)},{"id":"drag_blue","team":"blue","class_id":"warrior","position":Vector2(5.5,2.5)}]
	check(lab.apply_map_document(document).is_empty(),"apply isolated valid two-team fixture")
	check(lab.data.placements.size()==2,"test uses real normalized lab placements")
	await process_frame;await process_frame
	var board: Control=lab.board
	var rect: Rect2=board.grid_geometry();var cell:=rect.size.x/6.0
	var start:=rect.position+Vector2(.5,2.5)*cell
	var target:=rect.position+Vector2(1.5,2.5)*cell
	_button(board,start,true)
	check(not board._dragging_unit,"selection alone never activates placement brackets")
	_motion(board,target)
	check(board._dragging_unit and board._hover_allowed(),"drag activates valid local placement feedback")
	_button(board,target,false)
	check(lab.data.placements[0].position==Vector2(1.5,2.5),"drop flows through the existing lab move validator")
	check(not board._dragging_unit,"drop clears the transient feedback")
	_button(board,target,true);_motion(board,rect.position+Vector2(4.5,2.5)*cell)
	check(not board._hover_allowed(),"enemy deployment cells reject player placement")
	_button(board,rect.position+Vector2(4.5,2.5)*cell,false)
	check(lab.data.placements[0].position==Vector2(1.5,2.5),"invalid drop preserves placement")
	_button(board,target,true);_motion(board,start)
	board.set_view(lab.data.map,{},lab.data.placements,false,"")
	check(not board._dragging_unit and board._drag_candidate.is_empty(),"combat transition cancels active dragging")
	lab.queue_free();await process_frame;await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)
