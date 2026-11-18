extends SceneTree
## Narrow-window access, real input and cross-surface progression; isolated model.
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Data=preload("res://scripts/models/game_data.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
var checks:=0
var failures:=0
func _initialize() -> void:run.call_deferred()
func check(value: bool,message: String) -> void:
 checks+=1
 if value:print("PASS: "+message)
 else:failures+=1;push_error("FAIL: "+message)
func settle() -> void:
 for i in 12:await process_frame
func activate(button: Button) -> void:
 if DisplayServer.get_name()!="headless":button.get_window().grab_focus()
 button.grab_focus();await settle()
 for pressed in [true,false]:
  var event:=InputEventKey.new();event.keycode=KEY_SPACE;event.pressed=pressed;event.window_id=button.get_window().get_window_id()
  button.get_viewport().push_input(event,true);await process_frame
 await settle()
func run() -> void:
 var game:=Game.instantiate();root.add_child(game)
 var model:=Model.new()
 game.render(model.snapshot());game._navigate("roster")
 game.management_window.size=game.management_window.min_size;await settle()
 game.refs.search.text="no-matching-member-xyz";game.refs.search.text_changed.emit(game.refs.search.text);await settle()
 await activate(game.refs.roster_browser.get_node("EmptySelection/Message/Reset"))
 check(game.management_window.gui_get_focus_owner()==game.refs.search,"fresh-camp empty recovery preserves search focus through responsive reparenting")
 game.refs.search.text="keep-query"
 for window_size in [Vector2i(1920,1080),game.management_window.min_size]:
  game.management_window.size=window_size;await settle()
  check(game.management_window.gui_get_focus_owner()==game.refs.search and game.refs.search.text=="keep-query","resizing keeps the active search field and its query")
 game._filter_roster(1)
 model.state.camp=8;model.state.gold=0;model.state.wood=0
 game.render(model.snapshot());game._navigate("camp")
 game.management_window.size=game.management_window.min_size;await settle()
 var viewport: Rect2=game.management_window.get_visible_rect()
 check(viewport.encloses(game.refs.camp_upgrade.get_global_rect()),"minimum camp viewport exposes expansion without scrolling past artwork")
 check(game.refs.camp_reason.get_parsed_text().contains("还差") and viewport.encloses(game.refs.camp_reason.get_global_rect()),"resource shortage is visible next to the actual expansion action")
 model.state.gold=1000000;model.state.wood=1000000;model.state.materials.iron=1000000
 game.render(model.snapshot());await settle()
 var intents: Array=[]
 game.action_requested.connect(func(action,id):intents.append([action,id]))
 await activate(game.refs.camp_upgrade)
 check(intents.size()==1 and intents[0][0]=="camp","compact camp action requests one expansion through the existing binding")
 for level in [11,23,24,31]:
  model.state.camp=level;game.render(model.snapshot());await settle()
  var dock=game.camp_dock.get_node("Camp/ThatchHouse")
  check(dock.texture==game.pages.camp.art.get_node("House").texture,"dock and headquarters share level %d artwork"%level)
 model.state.progress={"0":2};model.state.cleared=[Expedition.stage_id_at(0),Expedition.stage_id_at(1)]
 var provider:=Provider.new(model)
 var controller:=Controller.new(game.expedition,game.floating_status);controller.bind_provider(provider)
 game._navigate("expedition");game.management_window.size=game.management_window.min_size;await settle()
 viewport=game.management_window.get_visible_rect()
 for index in [0,1]:
  var id: String=Expedition.stage_id_at(index);provider.request_stage(id);await settle()
  check(viewport.encloses(game.expedition.start_button.get_global_rect()) and game.expedition._footer_label.text.contains(str(game.expedition._selected_details.get("label",""))),"compact departure stays visible and follows the selected stage")
  var current_preparation: Dictionary=provider.preparation()
  check(game.expedition._footer_label.tooltip_text==str(current_preparation.stage)+"\n"+str(current_preparation.team),"compact departure tooltip follows the current stage and party without requiring a resize")
  var map=game.expedition.map_view
  var fits:=true
  for marker in map.markers:
   if marker.position.x>=0 and marker.get_rect().end.x<=map.size.x:
    if marker.position.y< -1 or marker.get_rect().end.y>map.size.y+1:print("OUTSIDE LANDMARK ",marker.get_meta("location_id")," ",marker.get_rect()," MAP ",map.size)
    fits=fits and marker.position.y>=-1 and marker.get_rect().end.y<=map.size.y+1
  check(fits,"visible route landmarks and their labels fit vertically")
 game.management_window.size=Vector2i(1920,1080);await settle()
 var instructions: Label=game.expedition.route_progress
 check(not instructions.is_visible_in_tree() and game.expedition.map_view.tooltip_text.contains("点选地标"),"normal map exposes selection guidance through the map tooltip with a quiet chapter heading")
 game.management_window.size=game.management_window.min_size;await settle()
 check(not instructions.is_visible_in_tree() and game.expedition.map_view.tooltip_text.contains("拖动浏览"),"minimum map retains drag guidance through the same accessible tooltip")
 check(game.expedition.map_view.size.y>=game.expedition.map_view.custom_minimum_size.y and viewport.encloses(game.expedition.start_button.get_global_rect()),"compact route guidance fits without clipping its text, map or departure action")
 var before:=model.state.duplicate(true)
 await activate(game.expedition._footer_team)
 check(game.pages.roster.is_visible_in_tree() and model.state==before,"compact team shortcut reaches the residence without modifying progression")
 game._navigate("achievements");await settle()
 var book=game.pages.achievements
 var row:=true
 for button in book.tabs.get_children():row=row and is_equal_approx(button.position.y,0)
 check(row and viewport.encloses(book.tabs.get_global_rect()) and viewport.encloses(book.overall.get_global_rect()),"achievement categories and left progress fit one compact toolbar")
 # Search-driven automatic selection must refresh the entire dossier and prices.
 game._navigate("roster");game._filter_roster(1);game._select_hero("knight")
 var browser=game.refs.roster_browser
 browser.journal_tabs.current_tab=2
 game.refs.search.text=str(game.presentation.members.ranger.hero.name)
 game.refs.search.text_changed.emit(game.refs.search.text);await settle()
 check(game.selected_hero=="ranger" and browser.growth_data.hero.id=="ranger" and browser.equipment_stats.get_child(4).text==str(int(game.presentation.members.ranger.stats.hp)),"search auto-selection updates the actual equipment attributes to the matching member")
 check(game.refs.forge_preview.source_text.contains("木材") and not game.refs.forge_preview.source_text.contains("铁锭"),"search auto-selection shows the selected job's equipment material instead of the previous member's")
 check(browser.portrait_view.title.text==str(game.presentation.members.ranger.hero.name) and browser.portrait_view.title.tooltip_text.contains(str(game.presentation.members.ranger.hero.job)),"compact identity and category tooltip follow the selected member")
 game._filter_roster(0);game._select_hero("mage");await settle()
 check(browser.portrait_view.title.text==str(game.presentation.members.mage.hero.name) and browser.portrait_view.badge.text=="未招募" and browser.journal_tabs.is_tab_disabled(1) and browser.journal_tabs.is_tab_disabled(2),"unowned member identity and unavailable growth tabs remain synchronized")
 game.refs.search.text="no-matching-member-xyz";game.refs.search.text_changed.emit(game.refs.search.text);await settle()
 var reset: Button=browser.get_node("EmptySelection/Message/Reset")
 check(reset.is_visible_in_tree(),"empty search exposes an actionable reset")
 await activate(reset)
 check(game.refs.search.text.is_empty() and game.roster_filter==0 and game.management_window.gui_get_focus_owner()==game.refs.search,"keyboard reset clears filters and returns focus to the visible search field")
 model.state.gold=999951234;model.state.wood=999977123
 game.render(model.snapshot());game._set_compact(true);await settle()
 var floating=game.floating_status
 check(floating.resources.source_text=="金币 999M · 木材 999M" and floating.resources.get_line_count()==1,"floating balances keep large holdings on one readable icon-and-amount line")
 check(floating.resources.tooltip_text.contains("999,951,234") and floating.resources.tooltip_text.contains("999,977,123"),"floating balance hover preserves exact holdings behind abbreviated amounts")
 floating.set_activity("远征进行中","最后一波敌人即将抵达",0.8);await settle()
 var floating_rect: Rect2=game.get_window().get_visible_rect()
 check(floating_rect.encloses(floating.resources.get_global_rect()) and floating_rect.encloses(floating.expedition_button.get_global_rect()) and floating.resources.tooltip_text.contains("999,951,234"),"active expedition keeps the compact balances, precise hints and navigation within the floating window")
 game._set_compact(false)
 game._navigate("expedition");game.management_window.size=game.management_window.min_size;await settle()
 var layer=game.expedition.battle_layer
 for why in ["timeout","wipe"]:
  provider.stage_index=0
  game.expedition.set_battle({"map":Expedition.map_of(0),"waves":3,"wave":0,"units":[],"elapsed":5.0})
  layer.abort_button.grab_focus()
  provider._settle({"result":"defeat","defeat_reason":why,"elapsed":30,"wave":1,"waves":3})
  await settle()
  check(game.management_window.gui_get_focus_owner()==layer.settle_map_button,"new settlement moves lost battle focus to its map action: "+why)
  layer.settle_team_button.grab_focus()
  game.expedition.set_battle(layer.battle_view.snapshot.duplicate(true));await settle()
  check(game.management_window.gui_get_focus_owner()==layer.settle_team_button,"settlement refresh preserves the player's chosen action: "+why)
  game._navigate("settings");game._navigate("expedition");await settle()
  check(game.management_window.gui_get_focus_owner()==layer.settle_map_button,"returning from settings to an existing settlement focuses its visible map action: "+why)
  var returned_viewport: Rect2=game.management_window.get_visible_rect()
  check(returned_viewport.encloses(game.refs.window_title.get_global_rect()) and returned_viewport.encloses(game.refs.close_window.get_global_rect()) and returned_viewport.encloses(layer.settle_panel.get_global_rect()),"returning to a compact settlement restores its header, close action and complete report inside the window: "+why)
  check(layer.settle_note.text==("单波战斗超时" if why=="timeout" else "队伍全灭") and layer.settle_hint.text.contains("输出" if why=="timeout" else "生存"),"defeat settlement preserves the actual cause and gives matching preparation advice: "+why)
  var failed_state:=model.state.duplicate(true)
  var defeat_viewport: Rect2=game.management_window.get_visible_rect()
  check(layer.settle_team_button.visible and defeat_viewport.encloses(layer.settle_panel.get_global_rect()) and defeat_viewport.encloses(layer.settle_team_button.get_global_rect()),"defeat preparation and retry actions fit the minimum window")
  game._filter_roster(0);game.refs.search.text="hidden-owned-members";game.refs.search.text_changed.emit(game.refs.search.text)
  await activate(layer.settle_team_button)
  check(game.active_page=="roster" and game.refs.roster_browser.visible and model.state==failed_state,"defeat preparation shortcut reaches residence without changing progress or rewards")
  check(game.roster_filter==1 and game.refs.search.text.is_empty() and not game.refs.roster_browser.get_node("EmptySelection").visible,"defeat preparation reveals recruited members despite previous search and recruitment filters")
  game._navigate("expedition");await settle()
 game.expedition.set_battle({});game._navigate("roster")
 game.refs.search.grab_focus()
 game.expedition.set_battle({"settlement":{"won":false,"defeat_reason":"wipe"}});await settle()
 check(game.management_window.gui_get_focus_owner()==game.refs.search,"a background settlement never takes focus away from the active roster search")
 game._navigate("expedition")
 await settle()
 check(game.management_window.gui_get_focus_owner()==layer.settle_map_button,"opening a settlement that arrived in the background restores keyboard access to its actions")
 layer._update_hud({"settlement":{"won":true,"gold":8,"wood":4,"metals":0,"first_clear":true,"has_next":true}})
 check(not layer.settle_team_button.visible and layer.settle_next_button.visible,"victory restores the original map, retry and next-stage actions")
 game.expedition.set_battle({});game._navigate("expedition");game._show_codex(true)
 game.management_window.size=game.management_window.min_size;await settle()
 var gallery=game.refs.enemy_gallery
 for candidate in gallery.index_view.visible_ids().slice(1):
  if gallery.library.entries[candidate].animations.size()>1:
   gallery.select(candidate);break
 var codex_id: String=gallery.selected
 gallery.action_picker.select(1);gallery._play_selected();gallery.paused=true;gallery._sync_motion()
 gallery.journal_scroll.scroll_vertical=45;await settle()
 var original_action: String=str(gallery.action_picker.get_selected_metadata())
 var original_scroll: int=gallery.journal_scroll.scroll_vertical
 var original_frame: int=gallery.preview.actor.frame
 gallery.search.text=gallery.library.title(codex_id);gallery.search.text_changed.emit(gallery.search.text);await settle()
 check(gallery.selected==codex_id and str(gallery.action_picker.get_selected_metadata())==original_action and gallery.paused and gallery.preview.actor.frame==original_frame,"codex search preserves the paused demonstration when the same entry still matches")
 check(original_scroll>0 and gallery.journal_scroll.scroll_vertical==original_scroll,"codex search preserves the current entry's reading position")
 gallery.search.text="no-codex-match-xyz";gallery.search.text_changed.emit(gallery.search.text);await settle()
 check(gallery.selected==codex_id and not gallery.details.visible and not gallery.preview.actor.is_playing(),"empty codex results retain the previously selected entry while hiding and pausing its presentation")
 gallery.search.text="";gallery.search.text_changed.emit("");await settle()
 check(gallery.selected==codex_id and str(gallery.action_picker.get_selected_metadata())==original_action and gallery.paused and gallery.preview.actor.frame==original_frame and gallery.journal_scroll.scroll_vertical==original_scroll,"clearing an empty search restores the non-first entry, chosen action, paused frame and reading position")
 gallery.action_picker.select(0)
 for i in gallery.action_picker.item_count:
  if str(gallery.action_picker.get_item_metadata(i))=="idle":gallery.action_picker.select(i);break
 gallery._play_selected();gallery.paused=false;gallery._sync_motion()
 gallery.search.text="no-codex-match-xyz";gallery.search.text_changed.emit(gallery.search.text);await settle()
 check(not gallery.preview.actor.is_playing(),"empty codex search pauses a hidden preview")
 gallery.search.text=gallery.library.title(codex_id);gallery.search.text_changed.emit(gallery.search.text);await settle()
 check(gallery.selected==codex_id and gallery.preview.actor.is_playing(),"restoring codex results resumes playback according to the user's prior preference")
 gallery.search.text="";gallery.search.text_changed.emit("");await settle()
 for id in gallery.cards:
  if id!=codex_id and gallery.cards[id].visible:
   gallery.select(id);break
 await settle()
 check(gallery.selected!=codex_id and gallery.journal_scroll.scroll_vertical==0,"selecting a different codex entry opens its information from the beginning")
 var notice_model:=Model.new();notice_model.state.camp=5
 notice_model.state.roster[0].gear=5;notice_model.state.achievements=["camp_5","gear_5"]
 game.render(notice_model.snapshot());game._navigate("achievements")
 game.management_window.size=game.management_window.min_size;await settle()
 var notice=game.achievement_notice
 notice.clear();game.achievement_page.select_stage(2)
 var notice_rows: Dictionary={}
 for notice_row in notice_model.achievement_snapshot().rows:notice_rows[str(notice_row.id)]=notice_row
 notice.enqueue(notice_rows.camp_5);notice.enqueue(notice_rows.gear_5);await settle()
 var notice_state:=notice_model.export_state()
 var notice_open: Button=notice.get_child(0).get_child(1)
 await activate(notice_open)
 var revealed: Control=game.achievement_page.cards.camp_5.panel
 check(game.active_page=="achievements" and game.achievement_page.selected_stage==int(game.achievement_page.cards.camp_5.stage) and revealed.is_visible_in_tree(),"achievement notification reveals its earned card even when another category was active")
 check(game.achievement_page.scroll.get_global_rect().encloses(revealed.get_global_rect()) and game.management_window.gui_get_focus_owner()==revealed,"achievement notification scrolls to and focuses the named card in the minimum window")
 check(notice.current.get("id","")=="gear_5" and notice.pending.is_empty(),"opening an unlock preserves the next queued achievement notification")
 await activate(notice_open)
 check(game.achievement_page.selected_stage==int(game.achievement_page.cards.gear_5.stage) and game.management_window.gui_get_focus_owner()==game.achievement_page.cards.gear_5.panel and not notice.visible,"the next queued unlock navigates independently and dismisses only its own notice")
 check(notice_model.export_state()==notice_state,"opening queued achievement notifications never pays rewards a second time")
 var final_model:=Model.new()
 final_model.state.unlocked=Data.REGIONS.size()-1
 final_model.state.camp=Data.camp_cap(final_model.state.unlocked)
 final_model.member_by_id("knight").level=Data.level_cap(final_model.state.camp)
 game.render(final_model.snapshot());game._navigate("camp");await settle()
 var expansion=game.pages.camp.expansion
 check(expansion.get_node("NextLevel").text.contains("全部完成") and not expansion.get_node("Benefit").text.contains("通关") and not expansion.get_node("Benefit").tooltip_text.contains("扩建后"),"final camp presentation shows completed construction and actual current benefits")
 check(expansion.get_node("Expedition").text=="查看远征" and not game.refs.camp_upgrade.visible,"final camp retains map access without offering an impossible construction action")
 game._navigate("roster");game._select_hero("knight");await settle()
 check(game.refs.upgrade.disabled and game.refs.upgrade.text=="当前修习已满" and game.refs.hero_reason.source_text.contains("全部扩建"),"final training cap gives an accurate completed-content explanation")
 final_model.state.unlocked=0;final_model.state.camp=Data.camp_cap(0)
 final_model.member_by_id("knight").level=Data.level_cap(final_model.state.camp)
 game.render(final_model.snapshot());game._navigate("camp");await settle()
 check(expansion.get_node("NextLevel").text=="本境已筑成" and expansion.get_node("Benefit").text.contains("通关") and expansion.get_node("Expedition").text=="前往远征","a regional ceiling still gives the real duel-to-expand guidance after leaving a final-cap projection")
 final_model.state.unlocked=1;final_model.state.region=0;final_model.state.camp=Data.camp_cap(1)
 final_model.state.progress={"0":Data.PROGRESS_FULL,"1":1}
 game.render(final_model.snapshot());game._navigate("camp");game.management_window.size=game.management_window.min_size;await settle()
 var boundary: Label=game.pages.camp.overview.get_node("Boundary")
 var expected_progress: String="进度 1/%d"%Data.PROGRESS_FULL
 check(boundary.text.contains(str(Data.REGIONS[1].name)) and boundary.tooltip_text.contains(expected_progress) and boundary.mouse_filter==Control.MOUSE_FILTER_PASS,"camp boundary identifies the real construction region and exposes its current progress")
 check(expansion.get_node("Benefit").text.contains(str(Data.REGIONS[1].name)) and expansion.get_node("Benefit").text.contains(expected_progress),"compact camp shows the correct regional gate and progress directly instead of an old region's completed bar")
 check(game.management_window.get_visible_rect().encloses(expansion.get_node("Expedition").get_global_rect()),"named regional progress keeps the expedition action inside the minimum camp window")
 controller.unbind_provider()
 var route_model:=Model.new();route_model.state.unlocked=1;route_model.state.region=0
 for cleared_stage in range(1,Data.DUEL_STAGE+1):route_model.state.cleared.append(Data.stage_id(0,cleared_stage))
 route_model.state.cleared.append(Data.stage_id(1,1))
 game.render(route_model.snapshot())
 game.expedition.set_map(null,[],"")
 var route_provider:=Provider.new(route_model);controller.bind_provider(route_provider)
 game._navigate("expedition");game.management_window.size=game.management_window.min_size;await settle()
 var next_id: String=Expedition.stage_id_at(Expedition.stage_index(1,2))
 var next_marker=game.expedition.map_view.marker_for(next_id)
 check(next_marker!=null and game.expedition.map_view.get_global_rect().encloses(next_marker.get_global_rect()) and not route_provider.run.active() and route_provider.stage_index<0,"initial map camera brings the next playable chapter into the minimum viewport without starting a battle")
 route_provider.request_stage(Expedition.stage_id_at(0));await settle()
 var replay_marker=game.expedition.map_view.marker_for(Expedition.stage_id_at(0))
 check(replay_marker!=null and game.expedition.map_view.get_global_rect().encloses(replay_marker.get_global_rect()),"explicit replay selection moves the camera back to the requested old chapter")
 check(game.expedition.start_button.text=="重战本关","cleared destination labels departure as a replay")
 route_model.restore_state(route_model.initial_state());game.render(route_model.snapshot())
 controller.reset_session();await settle()
 var entrance=game.expedition.map_view.marker_for(Expedition.stage_id_at(0))
 check(entrance!=null and not entrance.disabled and game.expedition.map_view.get_global_rect().encloses(entrance.get_global_rect()),"starting a fresh session leaves the old chapter and reveals the playable entrance")
 check(game.expedition.map_view.selected_id.is_empty() and not route_provider.run.active() and game.expedition.start_button.disabled,"session camera reset clears stale selection and waits for an explicit departure")
 check(game.expedition.start_button.text=="启程" and not game.expedition._footer_label.tooltip_text.contains("再战") and not game.expedition._footer_label.tooltip_text.contains("已通关"),"resetting after a replay clears its button wording and obsolete reward tooltip")
 route_model.state.unlocked=1
 for cleared_stage in range(1,Data.DUEL_STAGE+1):route_model.state.cleared.append(Data.stage_id(0,cleared_stage))
 route_model.state.cleared.append(Data.stage_id(1,1));game.render(route_model.snapshot())
 game.expedition.map_view.set_scroll_offset(game.expedition.map_view.max_scroll())
 controller.reset_session();await settle()
 next_marker=game.expedition.map_view.marker_for(next_id)
 check(next_marker!=null and game.expedition.map_view.get_global_rect().encloses(next_marker.get_global_rect()) and game.expedition.map_view.selected_id.is_empty(),"restoring progress recenters an unselected browsing camera on its actual playable frontier")
 var browsing_offset: float=game.expedition.map_view.scroll_offset
 game._navigate("camp");game._navigate("expedition");await settle()
 check(game.expedition.map_view.scroll_offset==browsing_offset,"ordinary camp and map navigation preserves the current browsing camera")
 controller.unbind_provider()
 var pvp_model:=Model.new();game.render(pvp_model.snapshot());game._navigate("pvp")
 game.management_window.size=game.management_window.min_size;await settle()
 var pvp_scroll: ScrollContainer=game.pages.pvp.get_node("ScrollContainer")
 var manage_party: Button=game.pages.pvp.find_child("NavigateButton",true,false)
 var has_party_names:=true
 var pvp_snapshot:=pvp_model.snapshot()
 for id in pvp_model.state.party:
  has_party_names=has_party_names and game.refs.pvp_party.text.contains(str(pvp_snapshot.members[id].hero.name))
 check(has_party_names and pvp_scroll.get_global_rect().encloses(game.refs.pvp_party.get_global_rect()) and pvp_scroll.get_global_rect().encloses(manage_party.get_global_rect()),"minimum arena viewport shows the actual party and its management action without scrolling")
 pvp_model.state.party=[];game.render(pvp_model.snapshot());await settle()
 check(game.refs.pvp_party.text.contains("出战 0 /") and game.refs.pvp_party.text.contains("尚未安排") and game.refs.pvp_party.text.contains("居所"),"empty arena party explains how to assign members instead of leaving a blank roster")
 check(pvp_scroll.get_global_rect().encloses(manage_party.get_global_rect()),"empty-party guidance keeps the arena's management action visible in the minimum window")
 var pvp_state:=pvp_model.export_state()
 game._filter_roster(0);game.refs.search.text="no-matching-party-member";game.refs.search.text_changed.emit(game.refs.search.text)
 await activate(manage_party)
 check(game.active_page=="roster" and pvp_model.export_state()==pvp_state,"arena management reaches the residence without creating a match or changing progression")
 check(game.roster_filter==1 and game.refs.search.text.is_empty() and not game.refs.roster_browser.get_node("EmptySelection").visible,"arena management clears stale browsing conditions and exposes owned members for deployment")
 game._filter_roster(0);game.refs.search.text="keep-browsing-query";game.refs.search.text_changed.emit(game.refs.search.text)
 game._navigate("pvp");game._navigate("roster");await settle()
 check(game.roster_filter==0 and game.refs.search.text=="keep-browsing-query","ordinary navigation preserves the all-members toggle and search text")
 game._navigate("expedition")
 game.expedition.party_member_requested.emit("ranger");await settle()
 check(game.active_page=="roster" and game.selected_hero=="ranger" and game.roster_filter==1 and game.refs.search.text.is_empty() and not game.refs.roster_browser.get_node("EmptySelection").visible,"expedition member shortcut reveals the requested owned dossier even after a hidden search")
 pvp_model.state.party=["knight"];game.render(pvp_model.snapshot());game._select_hero("knight");await settle()
 var lineup=game.refs.roster_browser.lineup
 var drag_hint: Label=lineup.get_node("Header/Hint")
 check(not drag_hint.visible and lineup.slots.get_child_count()>0,"minimum residence keeps drag targets without a permanent instruction line")
 var last_slot: Button=lineup.slots.get_child(0)
 check(last_slot.tooltip_text.contains("至少保留 1 名") and not last_slot.tooltip_text.contains("拖回名录撤下"),"the final deployed member explains its recall restriction instead of promising removal")
 pvp_model.state.party.append("ranger");game.render(pvp_model.snapshot());await settle()
 check(lineup.slots.get_child(0).tooltip_text.contains("拖回名录撤下") and not lineup.slots.get_child(0).tooltip_text.contains("至少保留"),"adding another member restores the actual permitted recall instruction")
 game._select_hero("knight");game.refs.roster_browser.journal_tabs.current_tab=0;await settle()
 var roster_reading: ScrollContainer=game.refs.roster_browser.journal_scroll
 roster_reading.scroll_vertical=99999;await settle()
 var reading_offset:=roster_reading.scroll_vertical
 game.render(pvp_model.snapshot());await settle()
 check(reading_offset>0 and roster_reading.scroll_vertical==reading_offset,"refreshing the same residence member preserves the current dossier reading position")
 game.refs.search.text=str(pvp_model.hero_of("knight").name);game.refs.search.text_changed.emit(game.refs.search.text);await settle()
 check(game.selected_hero=="knight" and roster_reading.scroll_vertical==reading_offset,"search that retains the selected residence member also preserves its reading position")
 game.refs.search.text="";game.refs.search.text_changed.emit("");game._select_hero("ranger");await settle()
 check(roster_reading.scroll_vertical==0 and game.refs.stat_values.hp.is_visible_in_tree() and roster_reading.get_global_rect().intersects(game.refs.stat_values.hp.get_global_rect()),"selecting a different member opens its dossier from the beginning with core attributes in view")
 game._navigate("settings");game.pages.settings.select_section(0)
 game.management_window.size=game.management_window.min_size;await settle()
 var display_scroll: ScrollContainer=game.pages.settings.get_node("Main/Body/Pages/Display")
 var compact_button: Button=display_scroll.get_node("Content/Actions/SetCompactButton")
 check(display_scroll.scroll_vertical==0 and display_scroll.get_global_rect().encloses(game.refs.reset_windows.get_global_rect()) and display_scroll.get_global_rect().encloses(compact_button.get_global_rect()),"minimum display settings keep window recovery and compact-mode actions visible without scrolling")
 var switches_fit:=true
 for control in [game.refs.ui_scale,game.refs.pinned,game.refs.motion]:switches_fit=switches_fit and display_scroll.get_global_rect().encloses(control.get_global_rect())
 check(switches_fit and not display_scroll.get_v_scroll_bar().visible,"compact display settings show all three preferences and actions on one complete page")
 game.management_window.size=Vector2i(1920,1080);await settle()
 check(display_scroll.get_node("Content/Scale/Copy/Note").is_visible_in_tree() and display_scroll.get_node("Content/Pinned/Copy/Note").is_visible_in_tree(),"expanding display settings restores the full preference descriptions")
 game._navigate("achievements");game.management_window.size=game.management_window.min_size
 for mithril_stock in [Data.METAL_CAP,Data.METAL_CAP-1]:
  var cap_model:=Model.new();cap_model.state.metals=mithril_stock
  cap_model.state.camp=8
  for achievement in Data.ACHIEVEMENTS:
   if achievement.id!="all_level_10":cap_model.state.achievements.append(achievement.id)
  for member in cap_model.state.roster:member.level=10
  var final_member: Dictionary=cap_model.state.roster.back();final_member.level=9
  cap_model.state.gold=Data.level_cost(final_member)
  game.reset_achievement_notifications();game.render(cap_model.snapshot())
  var premature_notices: Array[bool]=[]
  var refresh_receipt:=func():
   game.render(cap_model.snapshot())
   if not cap_model.state.achievements.has("all_level_10"):premature_notices.append(not game.achievement_notice.current.is_empty())
  cap_model.changed.connect(refresh_receipt)
  var upgraded_receipt: Dictionary=cap_model.execute("upgrade",str(final_member.id))
  cap_model.changed.disconnect(refresh_receipt)
  game.render(cap_model.snapshot());game.tick_display(0);await settle()
  check(upgraded_receipt.ok and not premature_notices.is_empty() and not premature_notices.has(true),"real upgrade refresh waits for achievement payout before announcing the reward")
  var reward_caption: String=game.achievement_notice.caption.source_text
  var capped_reward: bool=mithril_stock==Data.METAL_CAP
  check(int(cap_model.state.metals)==Data.METAL_CAP and (reward_caption.contains("1 枚未入账") and not reward_caption.contains("奖励 秘银 ×1") if capped_reward else reward_caption.contains("奖励 秘银 ×1") and not reward_caption.contains("未入账")),"achievement unlock notice matches the actually credited mithril at stock %d"%mithril_stock)
  check(game.achievement_notice.current.get("id","")=="all_level_10" and game.achievement_notice.caption.get_content_height()<=game.achievement_notice.caption.size.y and game.management_window.get_visible_rect().encloses(game.achievement_notice.get_global_rect()),"achievement receipt and overflow explanation fit the minimum window notice")
 game.achievement_notice.clear();game.refs.management_surface.grab_focus()
 if DisplayServer.get_name()!="headless":game.management_window.warp_mouse(Vector2(12,8));await settle()
 game.show_modal("确认信息","查看确认信息期间保留未读的功绩提示。","知道了")
 game.achievement_notice.enqueue({"id":"camp_5","name":"薪火渐旺","reward_text":"木材 ×80"})
 game.achievement_notice.enqueue({"id":"gear_5","name":"初试锋芒","reward_text":"金币 ×600"})
 var held_notice_time: float=game.achievement_notice.remaining
 game.achievement_notice._process(5)
 check(game.achievement_notice.current.get("id","")=="camp_5" and game.achievement_notice.remaining==held_notice_time and game.achievement_notice.pending.size()==1,"achievement notices arriving behind a confirmation keep their complete reading time and queue")
 game.show_modal("补充说明","更新弹窗内容时仍保留当前功绩提示。","知道了")
 game.achievement_notice._process(5)
 check(game.achievement_notice.current.get("id","")=="camp_5" and game.achievement_notice.remaining==held_notice_time,"replacing a confirmation cannot restart or consume the suspended achievement timer")
 game._close_modal();game.achievement_notice._process(held_notice_time+1)
 check(game.achievement_notice.current.get("id","")=="gear_5" and game.achievement_notice.pending.is_empty(),"closing confirmation resumes the current notice before advancing the remaining queue")
 game.free();await process_frame
 print("RESULT: %d checks, %d failures"%[checks,failures])
 quit(1 if failures else 0)
