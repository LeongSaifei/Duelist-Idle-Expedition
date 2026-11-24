extends SceneTree
const Layer=preload("res://scripts/views/expedition_battle_layer.gd")
const Examples=preload("res://scripts/battle_art/board_art_examples.gd")
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
var checks:=0
var failures:=0
func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:run.call_deferred()
func frame() -> void:
	await process_frame;await process_frame
func button(at: Vector2,which: int,pressed: bool=true) -> void:
	var e:=InputEventMouseButton.new();e.position=at;e.global_position=at;e.button_index=which;e.pressed=pressed
	root.push_input(e,true)
func motion(at: Vector2,delta: Vector2=Vector2.ZERO,mask: int=0) -> void:
	var e:=InputEventMouseMotion.new();e.position=at;e.global_position=at;e.relative=delta;e.button_mask=mask
	root.push_input(e,true)
func run() -> void:
	root.size=Vector2i(1200,960);root.content_scale_size=root.size
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var host:=Control.new();host.size=Vector2(1200,960);root.add_child(host)
	var layer:=Layer.new();host.add_child(layer)
	var state: Dictionary={"map":Examples.expedition_map("pass").map,"units":[{"id":"r","visual":"Humans/Knight/Bulwark","team":"red","position":Vector2(3,3),"hp":80,"max_hp":100}],"wave":0,"waves":3,"elapsed":12.0}
	var before_state:=state.duplicate(true)
	layer.set_snapshot(state);await frame()
	var battle=layer.battle_view
	battle.set_process(false)
	var rect: Rect2=battle._board_rect()
	var home_pan: Vector2=battle.view_pan
	var mouse:=rect.position+rect.size*Vector2(.53,.40)
	var point: Vector2=(mouse-rect.position)/(rect.size.x/10)
	var height: float=battle.unit_height("r")
	var builds: int=battle._art.build_count
	motion(mouse);button(mouse,MOUSE_BUTTON_WHEEL_UP);await frame()
	var next: Rect2=battle._board_rect()
	var anchor: Vector2=(mouse-next.position)/(next.size.x/10)
	check(battle.view_zoom>battle.HOME_ZOOM,"native GUI wheel input zooms the battlefield")
	check(point.distance_to(anchor)<.0001,"zoom preserves the exact world point beneath the mouse")
	check(is_equal_approx(battle.unit_height("r")/height,next.size.x/rect.size.x),"actors scale with terrain and architecture")
	var camera_bars:=layer.find_children("*","HBoxContainer",false,false)
	check(camera_bars.is_empty(),"battle has no bottom camera toolbar")
	check(battle._effects.board_rect==next and battle._effects.materials.water.get_shader_parameter("board_origin")==next.position,"river and all shader layers share the camera transform")
	check(is_equal_approx(battle._effects.life.leaves.scale.x,next.size.x/10),"GPU leaves scale in world units alongside the arena")
	check(battle._art.build_count==builds,"camera movement does not rebuild terrain or navigation data")
	var pan_start:=Vector2(900,650)
	motion(pan_start);button(pan_start,MOUSE_BUTTON_MIDDLE)
	motion(pan_start+Vector2(37,-24),Vector2(37,-24),MOUSE_BUTTON_MASK_MIDDLE)
	button(pan_start+Vector2(37,-24),MOUSE_BUTTON_MIDDLE,false);await frame()
	check((battle._board_rect().position-next.position).distance_to(Vector2(37,-24))<.001,"middle-button drag moves the whole battlefield in viewport pixels")
	check(not battle._panning,"releasing middle mouse ends the drag")
	var fixed: Rect2=battle._board_rect()
	motion(pan_start);button(pan_start,MOUSE_BUTTON_LEFT)
	motion(pan_start+Vector2(15,0),Vector2(15,0),MOUSE_BUTTON_MASK_LEFT);button(pan_start,MOUSE_BUTTON_LEFT,false)
	check(battle._board_rect()==fixed,"ordinary clicks cannot accidentally pan the battlefield")
	var ui_before: float=battle.view_zoom
	var hud_at: Vector2=layer.hud.get_global_rect().get_center()
	motion(hud_at);button(hud_at,MOUSE_BUTTON_WHEEL_UP);await frame()
	check(battle.view_zoom==ui_before,"HUD consumes pointer input without leaking wheel events to the map")
	battle.zoom_at(100,Vector2(600,500));check(battle.view_zoom==battle.MAX_ZOOM,"zoom upper limit remains enforced without a toolbar")
	battle.zoom_at(.0001,Vector2(600,500));check(battle.view_zoom==battle.MIN_ZOOM,"zoom lower limit remains recoverable")
	battle.pan_by(Vector2(99999,-99999))
	check(battle._board_rect().intersects(Rect2(Vector2.ZERO,battle.size)),"panning keeps part of the battlefield within reach")
	var reset:=InputEventKey.new();reset.keycode=KEY_F;reset.pressed=true
	root.push_input(reset,true)
	check(battle.view_pan.is_equal_approx(home_pan) and battle.view_zoom==battle.HOME_ZOOM,"F restores the initial combat framing without a reset button")
	battle.zoom_at(1.5,battle.size*.5)
	layer.set_snapshot(state)
	check(battle.view_zoom>battle.HOME_ZOOM,"incoming combat snapshots preserve the player's camera")
	check(state==before_state,"camera and HUD never mutate a combat snapshot")
	check(layer.hud.size.y<90 and layer.abort_button.size.y<=32,"battle HUD uses compact screen-space controls")
	var advancing := state.duplicate(true)
	advancing.stage_name = "第四关"
	advancing.wave = 1
	advancing.units.append({"id":"enemy","team":"blue","hp":15,"position":Vector2(7,5)})
	layer.set_snapshot(advancing)
	check(layer.stage_label.text == "第四关" and layer.abort_button.text == "撤退", "battle HUD uses the campaign stage and labels the abort action")
	check(battle._arrival_marks == [Vector2(7,5)] and battle._arrival_remaining > 0, "wave marks start at the incoming enemies' actual locations")
	battle._process(.1)
	var life: float = battle._arrival_remaining
	layer.set_snapshot(advancing)
	check(is_equal_approx(battle._arrival_remaining, life), "repeated wave snapshots do not replay the arrival")
	layer.set_motion_enabled(false)
	check(battle._arrival_remaining == 0 and layer._wave_tween == null, "reducing motion stops both arrival and HUD accent")
	advancing.wave = 2
	layer.set_snapshot(advancing)
	check(battle._arrival_remaining == 0, "advancing waves with reduced motion keeps the display still")
	var changed:=state.duplicate(true);changed.settlement={"won":false}
	layer.set_snapshot(changed)
	var stopped: float=battle.view_zoom
	battle.zoom_at(2,Vector2(600,500))
	check(battle.view_zoom==stopped and layer.settle_panel.visible,"settlement disables camera input behind its buttons")
	layer.clear();check(battle.view_pan==Vector2.ZERO and battle.view_zoom==battle.HOME_ZOOM,"leaving combat resets transient camera state")
	host.queue_free();await frame()
	var game:=Game.instantiate();root.add_child(game);game.render(Model.new().snapshot());game._navigate("expedition")
	game.management_window.size=Vector2i(1200,800);game.management_window.content_scale_size=Vector2i(1200,800)
	await frame()
	game.expedition.set_battle(state);await frame()
	var header: Control=game.refs.window_title.get_parent()
	check(header.size.y<=32 and game.refs.window_title.theme_type_variation=="CaptionLabel","expedition uses a small header rather than a display title")
	check(not header.get_parent().get_node("HeaderDivider").visible,"expedition removes the redundant header gap and divider")
	check(not game.expedition.status.visible and not game.expedition.team_button.is_visible_in_tree() and not game.expedition.preparation_row.is_visible_in_tree(),"combat hides preparation and duplicate status chrome")
	var actual=game.expedition.battle_layer.battle_view
	check(actual.size.y>=game.management_window.content_scale_size.y*.88,"battlefield occupies nearly the entire management window height")
	game.expedition.set_battle({});await frame()
	check(game.expedition.dashboard.visible and game.expedition.team_button.is_visible_in_tree() and game.expedition.preparation_row.is_visible_in_tree(),"returning to the map restores preparation controls")
	game.free();await process_frame
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
