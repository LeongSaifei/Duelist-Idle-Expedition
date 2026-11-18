extends SceneTree
## Native or headless integration checks; isolated model, never reads player saves.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Data=preload("res://scripts/models/game_data.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
var checks:=0
var failures:=0
var native:=DisplayServer.get_name()!="headless"
func _initialize() -> void:run.call_deferred()
func check(value: bool,message: String) -> void:
 checks+=1
 if value:print("PASS: "+message)
 else:failures+=1;push_error("FAIL: "+message)
func frame() -> void:
 for i in 8:await process_frame
func tab(browser: Control,index: int) -> void:
 if native:
  var bar: TabBar=browser.journal_tabs
  var at:=bar.get_global_rect().position+bar.get_tab_rect(index).get_center()
  bar.get_window().grab_focus();bar.get_viewport().warp_mouse(at);await frame()
  for pressed in [true,false]:
   var event:=InputEventMouseButton.new();event.position=at;event.global_position=at
   event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed
   bar.get_viewport().push_input(event,true);await process_frame
 else:browser.journal_tabs.current_tab=index
 await frame()
 check(browser.journal_tabs.current_tab==index,"tab input selects %d"%index)
func activate(button: Button) -> void:
 button.grab_focus();await frame()
 for pressed in [true,false]:
  var event:=InputEventKey.new();event.keycode=KEY_SPACE;event.pressed=pressed
  button.get_viewport().push_input(event,true);await process_frame
 await frame()
func run() -> void:
 var game:=Game.instantiate();root.add_child(game)
 var model:=Model.new();model.state.camp=23;model.state.gold=100000;model.state.wood=10000;model.state.materials.iron=10000
 game.action_requested.connect(func(action,id):
  if action=="upgrade":model.upgrade(id)
  elif action=="forge":model.forge(id)
  game.render(model.snapshot()))
 game.render(model.snapshot());game._navigate("roster");game._select_hero("knight")
 game.management_window.size=Vector2i(1920,1080);await frame()
 var browser=game.refs.roster_browser
 check(game.roster_filter==1 and game.refs.roster_count.text=="3 人","residence opens with an explicit count of the three owned members")
 check(browser.journal_tabs.current_tab==0 and browser.journal_view.scroll.visible,"overview is the initial dossier tab")
 var upgrade: Button=game.refs.upgrade;var forge: Button=game.refs.forge
 check(browser.journal_view.actions.is_ancestor_of(upgrade) and browser.journal_view.actions.is_ancestor_of(forge),"original model-bound actions live in the fixed footer")
 check(not forge.is_visible_in_tree() and upgrade.is_visible_in_tree(),"overview exposes one primary operation")
 check(game.refs.hero_skill is RichTextLabel and game.refs.hero_skill.fit_content and not game.refs.hero_skill.scroll_active and game.refs.hero_skill.size.y>=game.refs.hero_skill.get_content_height(),"overview skill reserves its complete wrapped text height without an inner scrolling control")
 check(browser.journal_view.scroll.get_global_rect().encloses(game.refs.hero_skill.get_global_rect()),"standard residence shows the complete skill description above its fixed action area")
 await tab(browser,1)
 check(browser.growth_scroll.visible and not browser.journal_view.scroll.visible,"growth tab replaces only the scrollable readout")
 var level_before: int=model.member_by_id("knight").level
 var gold_before: int=model.state.gold;var cost: int=Data.level_cost(model.member_by_id("knight"))
 check(game.refs.upgrade_preview.is_visible_in_tree() and game.refs.upgrade_preview.source_text.contains(str(cost)) and not browser.balance.visible,"growth exposes its real next-level price without a duplicate inventory row")
 var next_member: Dictionary=game.presentation.members.knight.display_member.duplicate(true)
 next_member.level+=1
 var predicted: Dictionary=Data.stats(next_member)
 for row in [["hp",5],["atk",8],["def",11]]:
  var current:=int(game.presentation.members.knight.stats[row[0]])
  var after:=int(predicted[row[0]])
  var cell: Label=browser.growth_stats.get_child(row[1])
  check(cell.text==("%d  +%d"%[after,after-current] if after>current else "%d  不变"%after),"growth previews the actual rounded post-upgrade "+str(row[0]))
  if after==current:check(cell.get_theme_color("font_color")==UI.MUTED,"unchanged attributes retain the final value in neutral ink")
 await activate(upgrade)
 check(model.member_by_id("knight").level==level_before+1 and model.state.gold==gold_before-cost,"keyboard upgrade spends the actual cost exactly once")
 check(game.refs.upgrade==upgrade and browser.journal_tabs.current_tab==1 and game.selected_hero=="knight","model refresh preserves the selected member, tab and action instance")
 check(browser.growth_stats.get_child(4).text==str(int(game.presentation.members.knight.stats.hp)),"growth comparison reflects the updated model")
 await tab(browser,2)
 check(forge.is_visible_in_tree() and not upgrade.is_visible_in_tree(),"equipment exposes only its own primary operation")
 gold_before=model.state.gold
 var iron_before: int=model.state.materials.iron
 var gear_before: int=model.member_by_id("knight").gear
 var amount: int=Data.forge_amount(model.member_by_id("knight"));cost=Data.forge_gold_cost(model.member_by_id("knight"))
 await activate(forge)
 check(model.member_by_id("knight").gear==gear_before+1 and model.state.gold==gold_before-cost and model.state.materials.iron==iron_before-amount,"keyboard forging charges the selected member's gold and iron exactly once")
 check(browser.equipment_readout.text.ends_with("+1") and game.refs.forge==forge,"equipment refresh preserves the action and updates the enhancement readout")
 for window_size in [Vector2i(1920,1080),game.management_window.min_size]:
  game.management_window.size=window_size;await frame()
  for index in [0,1,2]:
   await tab(browser,index)
   var active: Button=forge if index==2 else upgrade
   var viewport: Rect2=game.management_window.get_visible_rect()
   check(viewport.encloses(active.get_global_rect()) and active.is_visible_in_tree(),"%s tab%d keeps its primary operation fully visible"%[window_size,index])
   var price=game.refs.forge_preview if index==2 else game.refs.upgrade_preview
   check(price.is_visible_in_tree() and viewport.encloses(price.get_global_rect()),"%s tab%d keeps the actual operation price visible"%[window_size,index])
   if index==2:
    check(game.refs.forge_preview.is_visible_in_tree() and viewport.encloses(game.refs.forge_preview.get_global_rect()) and game.refs.forge_preview.source_text.contains("铁锭"),"equipment cost stays visible beside the preview")
   if index==0:
    browser.journal_view.scroll.scroll_vertical=99999;await frame()
    check(game.refs.hero_skill.get_global_rect().end.y<=browser.journal_view.scroll.get_global_rect().end.y+1,"scrolling the dossier reaches the final line of the skill at %s"%window_size)
   check(browser.journal_view.get_global_rect().end.x<=viewport.end.x+1,"dossier fits the window width")
 var material_id: String=Data.forge_material(model.member_by_id("knight"))
 model.state.materials[material_id]=Data.forge_amount(model.member_by_id("knight"))-7
 game.render(model.snapshot());await tab(browser,2)
 check(forge.disabled and game.refs.forge_preview.source_text.contains("缺7") and not game.refs.forge_reason.visible,"equipment shortage stays beside the correct price without a duplicate reason line")
 var unchanged:=model.export_state();game.render(model.snapshot());await frame()
 check(game.refs.forge_preview.source_text.contains("缺7") and model.export_state()==unchanged,"repeated snapshots preserve the shortage and cannot spend resources")
 model.member_by_id("knight").level=int(model.snapshot().level_cap)
 game.render(model.snapshot());await tab(browser,1)
 check(upgrade.disabled and not game.refs.upgrade_preview.visible and browser.growth_stats.get_child(5).text=="—","capped members show no impossible next-level gains or purchase price")
 game.refs.filter.select(0);game.refs.filter.item_selected.emit(0)
 game._select_visual("Humans/Monk/IronFist");await frame()
 check(browser.journal_tabs.is_tab_disabled(2) and browser.journal_tabs.current_tab==0,"unimplemented selection removes stale equipment access")
 check(upgrade.disabled and not forge.is_visible_in_tree(),"unimplemented appearance cannot spend on the previous member")
 var state:=model.export_state();game._forge_selected()
 check(model.export_state()==state,"stale equipment command cannot mutate model state")
 game.reset_session()
 check(game.roster_filter==1 and game.refs.filter.selected==1,"session reset keeps the owned filter and visible selector in sync")
 game.free();await process_frame
 print("RESULT: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
