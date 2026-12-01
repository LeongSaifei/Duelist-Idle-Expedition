extends SceneTree
## Native or headless integration checks; isolated model, never reads player saves.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Data=preload("res://scripts/models/game_data.gd")
const UI=preload("res://scripts/views/shared/widgets/ui_theme.gd")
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
 game.management_window.size=Vector2i(1120,700);await frame()
 var browser=game.refs.roster_browser
 check(game.roster_filter==1 and game.refs.roster_count.text=="3 人","residence opens with an explicit count of the three owned members")
 check(browser.journal_tabs.tab_count==2 and browser.journal_tabs.current_tab==0 and browser.journal_view.scroll.visible,"archive is the initial dossier tab in the 2-tab residence card")
 var upgrade: Button=game.refs.upgrade;var forge: Button=game.refs.forge
 check(browser.journal_view.actions.is_ancestor_of(upgrade) and browser.journal_view.actions.is_ancestor_of(forge),"original model-bound actions live in the fixed footer")
 check(not forge.is_visible_in_tree() and upgrade.is_visible_in_tree(),"archive exposes one primary operation")
 var level_before: int=model.member_by_id("knight").level
 var gold_before: int=model.state.gold;var cost: int=Data.level_cost(model.member_by_id("knight"))
 check(game.refs.upgrade_preview.is_visible_in_tree() and game.refs.upgrade_preview.source_text.contains(str(cost)) and not browser.balance.visible,"archive exposes its real next-level price in the footer without a duplicate inventory row")
 var next_member: Dictionary=game.presentation.members.knight.display_member.duplicate(true)
 next_member.level+=1
 var predicted: Dictionary=Data.stats(next_member)
 for stat_key in ["hp","atk","def"]:
  var current:=int(game.presentation.members.knight.stats[stat_key])
  var after:=int(predicted[stat_key])
  var delta_lbl: Label=browser.stat_delta_labels[stat_key]
  if after>current:
   check(delta_lbl.visible and delta_lbl.text=="%+d"%(after-current),"archive previews inline +%d %s gain"%[after-current,stat_key])
  else:
   check(not delta_lbl.visible,"unchanged %s hides redundant inline delta"%stat_key)
 await activate(upgrade)
 check(model.member_by_id("knight").level==level_before+1 and model.state.gold==gold_before-cost,"keyboard upgrade spends the actual cost exactly once")
 check(game.refs.upgrade==upgrade and browser.journal_tabs.current_tab==0 and game.selected_hero=="knight","model refresh preserves the selected member, tab and action instance")
 check(game.refs.stat_values.hp.text==str(int(game.presentation.members.knight.stats.hp)),"archive stats reflect the updated model")
 await tab(browser,1)
 check(browser.equipment_scroll.visible and browser.weapon_forge.is_visible_in_tree() and forge.is_visible_in_tree() and not upgrade.is_visible_in_tree(),"forge tab displays procedural weapon showcase and its primary operation")
 gold_before=model.state.gold
 var iron_before: int=model.state.materials.iron
 var gear_before: int=model.member_by_id("knight").gear
 var amount: int=Data.forge_amount(model.member_by_id("knight"));cost=Data.forge_gold_cost(model.member_by_id("knight"))
 await activate(forge)
 check(model.member_by_id("knight").gear==gear_before+1 and model.state.gold==gold_before-cost and model.state.materials.iron==iron_before-amount,"keyboard forging charges the selected member's gold and iron exactly once")
 check(browser.equipment_readout.text.ends_with("Lv 1") and game.refs.forge==forge,"equipment refresh preserves the action and updates the enhancement readout")
 for window_size in [Vector2i(1120,700)]:
  game.management_window.size=window_size;await frame()
  for index in [0,1]:
   await tab(browser,index)
   var active: Button=forge if index==1 else upgrade
   var viewport: Rect2=game.management_window.get_visible_rect()
   check(viewport.encloses(active.get_global_rect()) and active.is_visible_in_tree(),"%s tab%d keeps its primary operation fully visible"%[window_size,index])
   var price=game.refs.forge_preview if index==1 else game.refs.upgrade_preview
   check(price.is_visible_in_tree() and viewport.encloses(price.get_global_rect()),"%s tab%d keeps the actual operation price visible"%[window_size,index])
   check(absf(price.size.x - price.get_content_width()) <= 1.0,"tab%d limits the hover target to the rendered price"%index)
   if index==1:
    check(game.refs.forge_preview.is_visible_in_tree() and viewport.encloses(game.refs.forge_preview.get_global_rect()) and game.refs.forge_preview.source_text.contains("铁锭"),"equipment cost stays visible beside the preview")
   if index==0:
    browser.journal_view.scroll.scroll_vertical=99999;await frame()
   check(browser.journal_view.get_global_rect().end.x<=viewport.end.x+1,"dossier fits the window width")
 var funded_gold: int=model.state.gold
 var training_need: int=Data.level_cost(model.member_by_id("knight"))
 model.state.gold=training_need-7
 game.render(model.snapshot());await tab(browser,0)
 var training_price: RichTextLabel=game.refs.upgrade_preview
 check(upgrade.disabled and training_price.get_parsed_text().replace(UI.Typography.KEEP_TOGETHER, "").strip_edges()==str(training_need) and training_price._parts.count([str(training_need), browser.COST_SHORTAGE_COLOR])==1 and training_price.tooltip_text=="还差 7 金币","training shows only its required amount in shortage red and reveals the exact gold gap on hover")
 model.state.gold=training_need
 game.render(model.snapshot());await frame()
 check(not upgrade.disabled and not training_price._parts.any(func(part): return part[1]==browser.COST_SHORTAGE_COLOR) and training_price.tooltip_text.is_empty(),"funding training restores normal price text and clears the shortage hover")
 model.state.gold=funded_gold
 var material_id: String=Data.forge_material(model.member_by_id("knight"))
 model.state.materials[material_id]=Data.forge_amount(model.member_by_id("knight"))-7
 game.render(model.snapshot());await tab(browser,1)
 check(forge.disabled and game.refs.forge_preview.tooltip_text.contains("还差 7") and not game.refs.forge_preview.get_parsed_text().contains("缺7") and game.refs.forge_preview._parts.any(func(part): return part[1]==browser.COST_SHORTAGE_COLOR) and not game.refs.forge_reason.visible,"equipment shortage appears on hover without an inline shortage or duplicate reason")
 var unchanged:=model.export_state();game.render(model.snapshot());await frame()
 check(game.refs.forge_preview.tooltip_text.contains("还差 7") and not game.refs.forge_preview.get_parsed_text().contains("缺7") and model.export_state()==unchanged,"repeated snapshots preserve the shortage and cannot spend resources")
 model.member_by_id("knight").level=int(model.snapshot().level_cap)
 game.render(model.snapshot());await tab(browser,0)
 check(upgrade.disabled and not game.refs.upgrade_preview.visible and not browser.stat_delta_labels.hp.visible,"capped members show no impossible next-level gains or purchase price")
 game.refs.filter.select(0);game.refs.filter.item_selected.emit(0)
 game._select_visual("Humans/Monk/IronFist");await frame()
 check(browser.journal_tabs.is_tab_disabled(1) and browser.journal_tabs.current_tab==0,"unimplemented selection removes stale equipment access")
 check(upgrade.disabled and not forge.is_visible_in_tree(),"unimplemented appearance cannot spend on the previous member")
 var state:=model.export_state();game._forge_selected()
 check(model.export_state()==state,"stale equipment command cannot mutate model state")
 game._select_hero("ranger");await frame()
 await tab(browser,1)
 var equipment_content := browser.equipment_scroll.get_child(0) as VBoxContainer
 var extra_content := Control.new()
 extra_content.custom_minimum_size.y = 160.0
 equipment_content.add_child(extra_content)
 await frame()
 var tall_height: float = browser.drawer_panel.size.y
 extra_content.hide()
 browser._sync_adaptive_drawer_box()
 var scroll_padding: float = browser.equipment_scroll.get_theme_stylebox("panel").get_minimum_size().y
 check(browser.equipment_scroll.custom_minimum_size.y <= equipment_content.get_combined_minimum_size().y + scroll_padding,
  "equipment layout ignores the old rendered height before the next container sort")
 await frame()
 check(browser.drawer_panel.size.y < tall_height, "equipment drawer shrinks when visible content is removed")
 extra_content.queue_free()
 model.member_by_id("ranger").gear = Data.MAX_GEAR
 game.render(model.snapshot());await tab(browser,0);await tab(browser,1)
 var footer_gap: float = browser.drawer_panel.get_global_rect().end.y - browser.action_ledge.get_global_rect().end.y
 var bottom_margin: float = browser.drawer_panel.get_theme_stylebox("panel").get_margin(SIDE_BOTTOM)
 check(forge.disabled and not game.refs.forge_preview.visible and absf(footer_gap - bottom_margin) <= 1.0,
  "maxed equipment leaves only the drawer's bottom margin below the footer after switching tabs")
 game.reset_session()
 check(game.roster_filter==1 and game.refs.filter.selected==1,"session reset keeps the owned filter and visible selector in sync")
 # Residence bug-fix regression checks: weapon classification, animated floor sync, programmatic focus preserves drawer, and 1F neighbors clear nameplates/drawer
 var WeaponArt=preload("res://scripts/views/forge/weapon_forge_art.gd")
 check(WeaponArt._classify("Humans/Mage/ArcaneWizard","法师")=="sorcerer" and WeaponArt._classify("Humans/Gunner/Cannon","火炮")=="musketeer","weapon forge classifies arcane mages as sorcerers rather than musketeers")
 var res_model:=Model.new();res_model.state.camp=15;res_model.state.gold=99999
 for row in res_model.snapshot().lobby:
  if res_model.state.roster.size()>=8:break
  res_model.recruit(String(row.id))
 game.render(res_model.snapshot());game._navigate("roster");game.management_window.size=Vector2i(1120,700);await frame()
 var hall=game.pages.roster.hall_stage
 var f1_vids: Array[String]=hall.ordered_floor_visuals()
 hall.go_to_floor(1,true)
 check(hall.current_floor==1 and hall.ordered_floor_visuals()!=f1_vids,"animated floor climb updates floor actor layout immediately without a 1-frame stale flash")
 hall.go_to_floor(0,false);await frame()
 game._select_hero("knight",false);await frame()
 var f2_vid: String=String(hall.floor_info(1).entries[0].visual_id)
 hall.focus_visual(f2_vid,false)
 check(hall.current_floor==1 and browser.is_drawer_open(),"programmatic cross-floor focus keeps the hero dossier drawer open")
 hall.go_to_floor(0,false);await frame()
 game._select_hero("knight",false);await frame()
 var npcs=game.pages.roster.residence_neighbors
 var plates: Dictionary=hall.actor_nameplate_rects()
 var npc_clear:=true
 if npcs!=null and npcs.visible:
  var dr_left: float=browser.drawer_panel.get_global_rect().position.x
  for nr in npcs.actor_rects():
   if nr.end.x>dr_left+2.0:npc_clear=false
   for pr in plates.values():
    if nr.intersects(Rect2(pr)):npc_clear=false
 check(npc_clear,"1F visiting neighbors stay below front-row hero nameplates and clear of the open dossier drawer")
 # Residence polish & compliance regression checks: 50-hero weapon classification, contract row sync, unified PageRegistry audio, Lv N forge banner, SkillStrip, and maxed-gear reason suppression.
 var ResContract=preload("res://scripts/contracts/residence_contract.gd")
 var wf_ok: bool = WeaponArt._classify("Humans/Ranger/Windrunner","风行者")=="archer" and WeaponArt._classify("Humans/Knight/Inquisitor","异端审判")=="paladin" and WeaponArt._classify("Humans/Knight/Banneret","执旗官")=="commander" and WeaponArt._classify("Humans/Alchemist/Bapper","投弹工匠")=="musketeer" and WeaponArt._classify("Humans/Assassin/Duelist","决斗家")=="samurai" and WeaponArt._classify("Humans/Monk/ZenMaster","禅心尊者")=="samurai" and WeaponArt._classify("Humans/Alchemist/PlagueDoctor","鸟嘴医者")=="sorcerer"
 check(wf_ok,"weapon forge classifies modern Ranger, Knight, Alchemist, Monk, and Duelist classes accurately without retired terms")
 var slots_6: Array=hall._slot_formation(6)
 var contract_sync: bool = is_equal_approx(float(slots_6[0].ny), ResContract.BACK_ROW_NY) and is_equal_approx(float(slots_6[2].ny), ResContract.FRONT_ROW_NY) and ResContract.NAMEPLATE_MIN_FONT_PX >= 10
 var tiny_plate: Dictionary = hall._fit_nameplate(ThemeDB.fallback_font, "极其漫长的测试姓名", true, 99, 44.0)
 check(contract_sync and int(tiny_plate.font_size) >= ResContract.NAMEPLATE_MIN_FONT_PX,"ResidenceContract row ratios match hall stage and nameplate fallback never drops below 10px")
 game.ui_audio.clear_requested_log()
 game.pages.roster._emit_sound(ResContract.SOUND_RECRUIT_SEAL)
 var talisman_btn: Button = game.pages.roster.talent_talisman_btn
 check(game.ui_audio.last_requested_kind == ResContract.SOUND_RECRUIT_SEAL and talisman_btn != null and bool(talisman_btn.get_meta("ui_custom_audio", false)),"ResidencePage routes audio through PageRegistry DOMAIN_RESIDENCE and TalentTalismanButton avoids double-fire audio")
 hall.play_forge_effect(game.selected_visual, 5, "")
 var forge_headline: String = String(hall._celebrations[-1].headline) if not hall._celebrations.is_empty() else ""
 var skill_strip: Node = browser.journal_view.content.get_node_or_null("SkillStrip")
 res_model.state.roster[0].gear = Data.MAX_GEAR
 game.render(res_model.snapshot()); browser.set_growth_tab_silent(1); await frame()
 check(forge_headline.contains("Lv 5") and not forge_headline.contains("+5") and skill_strip != null and not game.refs.forge_reason.visible,"forge celebration uses Lv N typography, archive wraps hero skill in SkillStrip, and maxed gear hides duplicate reason text")
 game.free();await process_frame
 print("RESULT: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
