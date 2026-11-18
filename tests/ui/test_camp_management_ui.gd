extends SceneTree
## Camp presentation, native actions and fixed expansion area; no player save access.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Data=preload("res://scripts/models/game_data.gd")
var checks:=0
var failures:=0
var native:=DisplayServer.get_name()!="headless"
var captures:="res://.local/artifacts/headquarters-ui/"
func _initialize() -> void:run.call_deferred()
func check(value: bool,message: String) -> void:
 checks+=1
 if value:print("PASS: "+message)
 else:failures+=1;push_error("FAIL: "+message)
func settle() -> void:
 for i in 12:await process_frame
func redraw(node: Node) -> void:
 if node is CanvasItem:node.queue_redraw()
 for child in node.get_children():redraw(child)
func capture(game: Control,name: String) -> void:
 if not native:return
 redraw(game.pages.camp)
 await settle()
 await RenderingServer.frame_post_draw
 game.management_window.get_texture().get_image().save_png(captures+name+".png")
func activate(button: Button,mouse: bool) -> void:
 var window:=button.get_window()
 if native:window.grab_focus()
 var ancestor:=button.get_parent()
 while ancestor!=null and ancestor!=window:
  if ancestor is ScrollContainer:ancestor.ensure_control_visible(button)
  ancestor=ancestor.get_parent()
 button.grab_focus();await settle()
 if mouse:
  var point:=button.get_global_rect().get_center()
  if native:window.warp_mouse(point)
  var motion:=InputEventMouseMotion.new();motion.position=point;motion.window_id=window.get_window_id()
  window.push_input(motion,true)
  await settle()
  check(window.get_visible_rect().encloses(button.get_global_rect()),"mouse target is fully visible after scrolling: "+str(button.name))
  for pressed in [true,false]:
   var event:=InputEventMouseButton.new();event.position=point;event.global_position=point
   event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.window_id=window.get_window_id()
   window.push_input(event,true);await process_frame
 else:
  for pressed in [true,false]:
   var event:=InputEventKey.new();event.keycode=KEY_SPACE;event.pressed=pressed;event.window_id=window.get_window_id()
   window.push_input(event,true);await process_frame
 await settle()
func run() -> void:
 DirAccess.make_dir_recursive_absolute(captures)
 var game:=Game.instantiate();root.add_child(game)
 var model:=Model.new()
 model.state.gold=10000;model.recruit("rogue")
 model.state.gold=45;model.state.wood=4600;model.state.materials.iron=0
 var intents: Array=[]
 game.action_requested.connect(func(action,id):
  intents.append([action,id])
  if action=="camp":model.upgrade_camp()
  elif action=="lobby":model.refresh_lobby()
  game.render(model.snapshot()))
 game.render(model.snapshot());game._navigate("camp")
 game.management_window.size=Vector2i(2240,1112);await settle()
 var page=game.pages.camp
 check(page.visitor_status.visible and page.visitor_status.text.contains("4/4") and page.visitor_status.text.contains("6"),"full roster explains its capacity and next expansion milestone beside the visitors")
 check(game.refs.camp_upgrade.disabled and game.refs.camp_reason.source_text.contains("55") and game.refs.camp_reason.source_text.contains("铁锭"),"expansion exposes actual shortages without changing availability")
 check(not page.result_label.visible,"initial presentation never announces a purchase")
 check(page.swap.text.contains("刷新天赋") and page.swap.tooltip_text.contains("不增加招募名额"),"refresh describes talents and the full-roster limitation")
 await capture(game,"01-shortage")
 var tile: Control=page.materials.get_node("wood")
 tile.grab_focus();await settle()
 model.state.wood+=1
 game.render(model.snapshot());await settle()
 check(page.materials.get_node("wood")==tile and game.management_window.gui_get_focus_owner()==tile,"income updates preserve the focused inventory tile")
 var large:=model.snapshot()
 for entry in large.material_rows:entry.amount=999999999
 page.present_materials(large);await settle()
 check(tile.get_node("Body/Heading/Amount").text=="999M" and tile.tooltip_text.contains("999,999,999"),"compact material rows preserve precise holdings behind abbreviated stock")
 for extent in [Vector2i(2240,1112),game.management_window.min_size]:
  game.management_window.size=extent
  for level in [1,3,7,11,29]:
   model.state.camp=level;model.state.unlocked=0 if level<12 else 2
   model.state.gold=0;model.state.wood=0;model.state.materials.iron=0
   game.render(model.snapshot());await settle()
   var viewport: Rect2=game.management_window.get_visible_rect()
   check(viewport.encloses(game.refs.camp_upgrade.get_global_rect()) and viewport.encloses(game.refs.camp_reason.get_global_rect()),"%s level%d keeps expansion and shortage visible"%[extent,level])
   check(page.get_node("Scroll").size.y>=48,"%s level%d leaves usable space for the lower management area"%[extent,level])
   var fixed: Rect2=game.refs.camp_upgrade.get_global_rect()
   page.get_node("Scroll").scroll_vertical=99999;await settle()
   check(game.refs.camp_upgrade.get_global_rect()==fixed,"scrolling inventory cannot move the expansion action")
   page.get_node("Scroll").scroll_vertical=0
 model.state.camp=3;model.state.unlocked=0
 model.state.gold=100000;model.state.wood=100000;model.state.materials.iron=100000
 game.render(model.snapshot());await settle()
 check(page.expansion.get_node("Benefit").text.contains("出征席位 2→3") and page.expansion.get_node("Benefit").text.contains("职业种类 4→5"),"milestone expansion discloses the actual capacity changes before purchase")
 check(not page.expansion.get_node("Benefit").text.contains("时产"),"unchanged production is not presented as an increase")
 page.result_label.hide()
 await capture(game,"02-small-milestone")
 var before:=model.export_state()
 await activate(game.refs.camp_upgrade,native)
 check(int(model.state.camp)==4 and intents.size()==1 and intents[0][0]=="camp","one activation requests and performs exactly one expansion")
 check(model.state.gold==before.gold-Data.camp_upgrade_gold(3) and model.state.wood==before.wood-Data.camp_upgrade_wood(3) and model.state.materials.iron==before.materials.iron-Data.camp_upgrade_iron(3),"existing model charges its original costs exactly once")
 check(page.result_label.visible and page.result_label.tooltip_text.contains("出征席位 +1"),"completed expansion summarizes actual gains in place")
 page.set_motion_enabled(false)
 check(not page.art.is_processing() and page.art.upgrade_flash==0 and page.result_label.visible,"reduced motion preserves useful success text without animated light")
 await capture(game,"03-small-expanded")
 var recruit_state:=model.export_state()
 var offered_id: String=game.presentation.lobby[0].id
 await activate(game.lobby_rows.get_child(0).get_node("Inspect"),native)
 check(game.active_page=="roster" and game.selected_hero==offered_id and game.roster_filter==0 and game.refs.search.text.is_empty(),"visitor portrait opens the exact offered member's dossier")
 check(model.export_state()==recruit_state and intents.size()==1,"reading a visitor dossier cannot recruit or spend resources")
 game._navigate("camp");await settle()
 await activate(page.swap,false)
 check(intents.size()==2 and intents[1][0]=="lobby" and model.state.lobby_rolled==recruit_state.lobby_rolled+1,"keyboard refresh uses the original lobby command once")
 check(page.visitor_status.visible and game.lobby_header.text.contains("300"),"capacity explanation survives refresh and the next original price is visible")
 var after_refresh:=model.export_state()
 await create_timer(2.7).timeout
 var cleared:=true
 for card in game.lobby_rows.get_children():cleared=cleared and not card.get_node("Identity/Talents").text.contains("已更新")
 check(cleared,"temporary talent highlights clear after the feedback interval")
 check(model.export_state()==after_refresh,"clearing presentation feedback cannot alter talents, stock or progression")
 var inventory_before:=model.export_state()
 game.management_window.size=Vector2i(2240,1112);await settle()
 page.result_label.hide()
 await capture(game,"04-normal-expanded")
 game.management_window.size=game.management_window.min_size;await settle()
 page.get_node("Scroll").scroll_vertical=99999;await settle()
 await capture(game,"05-small-scrolled")
 check(model.export_state()==inventory_before,"presentation, scrolling and resizing never change economic state")
 model.state.camp=Data.camp_cap(0);game.render(model.snapshot());await settle()
 check(page.expansion.get_node("NextLevel").text=="本境已筑成" and not game.refs.camp_upgrade.visible,"regional ceiling retains its existing gate presentation")
 await activate(page.expansion.get_node("Expedition"),false)
 check(game.active_page=="expedition","regional gate navigates to the expedition with the keyboard")
 model.state.unlocked=2;model.state.camp=Data.camp_cap(2)
 game.render(model.snapshot());game._navigate("camp");await settle()
 check(page.expansion.get_node("NextLevel").text.contains("全部完成") and not page.expansion.get_node("Costs").visible,"final construction never offers an impossible purchase")
 await capture(game,"06-completed")
 game.free();await process_frame
 print("CAMP_MANAGEMENT_UI: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
