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
 preload("res://scripts/models/workshop/bag_shop.gd").add_item(model.state, "recruit_invite", 2)
 model.state.gold=10000;model.recruit("rogue")
 model.state.gold=45;model.state.wood=4600;model.state.materials.iron=0
 var intents: Array=[]
 game.action_requested.connect(func(action,id):
  intents.append([action,id])
  if action=="camp":model.upgrade_camp()
  elif action=="lobby":model.refresh_lobby()
  elif action=="recruit":model.recruit(id)
  game.render(model.snapshot()))
 game.render(model.snapshot());game._navigate("camp")
 game.management_window.size=Vector2i(2240,1400);await settle()
 var page=game.pages.camp
 page.open_drawer("visitors");await settle()
 check(page.roster_cap_plaque.is_visible_in_tree() and page.roster_cap_plaque.text.begins_with("4/4") and page.roster_cap_plaque.tooltip_text.is_empty(),"full roster shows a concise 4/4 plaque without a tooltip")
 check(page.swap.text=="换批" and page.swap_caption.get_parsed_text()=="换批" and page.swap.tooltip_text.is_empty(),"refresh shows only its action name at rest")
 var swap_size: Vector2 = page.swap.size
 page.swap.mouse_entered.emit()
 await create_timer(0.18).timeout
 check(page.swap_caption.get_parsed_text()=="免费" and page.swap.size==swap_size,"free refresh fades to an inline quote without resizing the plaque")
 page.swap.mouse_exited.emit()
 await create_timer(0.18).timeout
 check(page.swap_caption.get_parsed_text()=="换批","the action name returns when the pointer leaves")
 check(page.invite_tea_btn.is_visible_in_tree() and page.invite_caption.get_parsed_text()==page.invite_tea_btn.text,"invitation starts with the action name only")
 page.invite_tea_btn.mouse_entered.emit()
 await create_timer(0.18).timeout
 check(page.invite_caption.get_parsed_text()=="×2","invitation reveals stock in the same caption slot")
 page.invite_tea_btn.mouse_exited.emit()
 check(not page.recruit_drawer_open and page.selected_candidate_id.is_empty() and page.teahouse_stage.candidate_count()>0,"tea house opens panoramically with standing candidates and no pre-selected drawer")
 var close_hidden: bool=(not game.refs.has("close_window")) or (not game.refs.close_window.visible)
 check(not page.veranda_dock.visible and close_hidden and page.room_top_bar.visible,"sub-views hide veranda dock and close button while showing minimalist top plaques")
 page.open_drawer("expansion");await settle()
 check(page.last_transition_kind=="room_slide_left","switching right-to-left from tea house to main hall records directional horizontal slide")
 var header = page.drawer_title
 check(header.number.text=="1 → 2" and not header.suffix.visible
  and header.number.get_theme_font("font")==header.Typography.level_font()
  and header.number.get_theme_font("font").has_char(0x2192)
  and header.number.get_theme_font_size("font_size")==23,"expansion lays out both levels and the arrow in the same 23 px text run")
 var lining_tag := TextServerManager.get_primary_interface().name_to_tag("lnum")
 check(header.Typography.level_font().opentype_features.get(lining_tag, 0)==1,"level numerals use lining figures to keep their visible heights aligned")
 var shortage_iron_chip: HBoxContainer = page.expansion.get_node("Costs/iron")
 var iron_cost: Label = shortage_iron_chip.get_child(1)
 var cost_snapshot: Dictionary = model.snapshot()
 var iron_required := int(cost_snapshot.camp.upgrade.iron)
 var iron_shortage := iron_required - int(cost_snapshot.iron)
 check(game.refs.camp_upgrade.disabled and not game.refs.camp_reason.visible and iron_cost.text==str(iron_required) and iron_cost.get_theme_color("font_color")==page.ESTATE_ALERT and shortage_iron_chip.tooltip_text==("还差 %d 铁锭"%iron_shortage),"expansion shows the required amount in red and puts the exact shortage in the resource tooltip")
 check(not page.result_label.visible,"initial presentation never announces a purchase")
 await capture(game,"01-shortage")
 page.open_drawer("store");await settle()
 check(page.last_transition_kind=="room_slide_left" and page.gold_plaque.is_visible_in_tree(),"switching to storehouse records directional slide and mounts diegetic gold plaque")
 var tile: Control=page.materials.get_node("wood")
 tile.grab_focus();await settle()
 model.state.wood+=1
 game.render(model.snapshot());await settle()
 check(page.materials.get_node("wood")==tile and game.management_window.gui_get_focus_owner()==tile,"income updates preserve the focused inventory plaque")
 var large:=model.snapshot()
 for entry in large.material_rows:entry.amount=999999999
 page.present_materials(large);await settle()
 check(tile.get_node("Body/Heading/Amount").text=="999M" and tile.tooltip_text.is_empty(),"diegetic bay wooden plaques show abbreviated stock without a tooltip")
 page.open_drawer("expansion");await settle()
 for extent in [Vector2i(1120,700)]:
  game.management_window.size=extent
  for level in [1,3,7,11,29]:
   model.state.camp=level;model.state.unlocked=0 if level<12 else 2
   model.state.gold=0;model.state.wood=0;model.state.materials.iron=0
   game.render(model.snapshot());await settle()
   var viewport: Rect2=game.management_window.get_visible_rect()
   check(viewport.encloses(game.refs.camp_upgrade.get_global_rect()) and viewport.encloses(page.expansion.get_node("Costs").get_global_rect()),"%s level%d keeps expansion seal and inline costs visible"%[extent,level])
   check(page.drawer.size.y>=180,"%s level%d leaves usable space for the focused scroll"%[extent,level])
 model.state.camp=3;model.state.unlocked=0
 model.state.gold=100000;model.state.wood=100000;model.state.materials.iron=100000
 game.render(model.snapshot());await settle()
 check(page.capacity_grid.get_node("Party/Body/Value").text.contains("→3") and page.capacity_grid.get_node("Jobs/Body/Value").text.contains("→5"),"milestone expansion discloses actual capacity deltas in-place inside scale tiles without repeating a top summary")
 var milestone_snapshot: Dictionary = model.snapshot()
 check(page.capacity_grid.get_node("Roster/Body/Value").text==str(milestone_snapshot.roster_limit) and page.expansion.get_node("Costs/gold").tooltip_text.is_empty(),"unchanged capacity shows only the limit and affordable costs have no shortage tooltip")
 check(not page.expansion.get_node("Benefit").visible and not page.expansion.get_node("Benefit").text.contains("时产"),"unchanged production is not presented as an increase and Benefit stays hidden when uncapped")
 page.result_label.hide()
 await capture(game,"02-small-milestone")
 var before:=model.export_state()
 await activate(game.refs.camp_upgrade,native)
 check(int(model.state.camp)==4 and intents.size()==1 and intents[0][0]=="camp","one activation requests and performs exactly one expansion")
 check(model.state.gold==before.gold-Data.camp_upgrade_gold(3) and model.state.wood==before.wood-Data.camp_upgrade_wood(3) and model.state.materials.iron==before.materials.iron-Data.camp_upgrade_iron(3),"existing model charges its original costs exactly once")
 check(not page.result_toast.visible and page.drawer_title.text.contains("Lv 4"),"completed expansion updates the level without opening a toast")
 page.set_motion_enabled(false)
 check(not page.art.is_processing() and page.art.upgrade_flash==0 and not page.result_toast.visible,"reduced motion leaves the expanded level visible without flash or toast")
 await capture(game,"03-small-expanded")
 var recruit_state:=model.export_state()
 var offered_id: String=game.presentation.lobby[0].id
 page.open_drawer("visitors");await settle()
 page.select_candidate(offered_id,false);await settle()
 check(page.recruit_drawer_open and page.recruit_dossier.is_visible_in_tree() and page.recruit_dossier.current_id==offered_id,"selecting a standing tea house candidate slides out their 招贤帖 drawer without spending resources")
 check(model.export_state()==recruit_state and intents.size()==1,"inspecting a candidate in 招贤帖 cannot recruit or spend resources")
 check(page.handle_escape() and not page.recruit_drawer_open and page.active_drawer=="visitors","first Esc closes only 招贤帖 drawer")
 await activate(page.swap,false)
 check(intents.size()==2 and intents[1][0]=="lobby" and model.state.lobby_rolled==recruit_state.lobby_rolled+1,"keyboard refresh uses the original lobby command once")
 page.swap.mouse_entered.emit()
 check(page.roster_cap_plaque.is_visible_in_tree() and game.lobby_header.text=="换批"
  and page.swap_caption.get_parsed_text().begins_with("300")
  and page.swap_caption.source_text.contains("[[icon:gold]]"),"paid refresh reveals the next original price with the gold icon in reduced motion")
 page.swap.mouse_exited.emit()
 var after_refresh:=model.export_state()
 await create_timer(2.7).timeout
 var cleared:=true
 for card in game.lobby_rows.get_children():cleared=cleared and not card.get_node("Identity/Talents").text.contains("已更新")
 check(cleared,"temporary talent highlights clear after the feedback interval")
 check(model.export_state()==after_refresh,"clearing presentation feedback cannot alter talents, stock or progression")
 var inventory_before:=model.export_state()
 game.management_window.size=Vector2i(1120,700);await settle()
 page.result_label.hide()
 await capture(game,"04-normal-expanded")
 page.open_drawer("store");await settle()
 page.store_scroll.scroll_vertical=99999;await settle()
 await capture(game,"05-small-scrolled")
 check(model.export_state()==inventory_before,"presentation, scrolling and resizing never change economic state")
 page.open_drawer("expansion")
 model.state.camp=Data.camp_cap(0);game.render(model.snapshot());await settle()
 check(page.expansion.get_node("NextLevel").text=="当前上限已满" and not game.refs.camp_upgrade.visible,"regional ceiling retains its existing gate presentation")
 check(page.drawer_title.number.text.is_valid_int(),"single-level header clears the upgrade preview at the regional ceiling")
 await activate(page.expansion.get_node("Expedition"),false)
 check(game.active_page=="expedition","regional gate navigates to the expedition with the keyboard")
 model.state.unlocked=Data.REGIONS.size()-1;model.state.camp=Data.camp_cap(model.state.unlocked)
 game.render(model.snapshot());game._navigate("camp");page.open_drawer("expansion");await settle()
 check(page.expansion.get_node("NextLevel").text.contains("最高等级") and not page.expansion.get_node("Costs").visible,"final construction never offers an impossible purchase")
 await capture(game,"06-completed")
 # Edge-case regression checks: mid-transition Esc/cancel, staggered curfew, 2-row tea house, final recruit celebration, delivery popups & tooltips
 page.set_motion_enabled(true)
 page.open_drawer("");await settle()
 # 1) Staggered curfew lights-out: at 23:06 (1386 min), storehouse is dimming/out while HQ is still lit
 page.art.set_environment(Vector3(0.92,0.0,0.0),0,0.0,1386.0)
 var curfew_st: float=page.art.storehouse_sprite.material.get_shader_parameter("window_lit")
 var curfew_hq: float=page.art.get_node("House").material.get_shader_parameter("window_lit")
 check(curfew_st<curfew_hq,"curfew staggered lights-out dims storehouse before main hall")
 # 2) Mid-transition Esc cancels cleanly back to Courtyard without leaving veil or scale stuck
 page.open_drawer("store")
 check(page.transition_active,"animated courtyard-to-interior transition starts cleanly when motion is enabled")
 check(page.handle_escape() and not page.transition_active and page.active_drawer.is_empty() and not page.transition_veil.visible and page.stage.scale.is_equal_approx(Vector2.ONE),"pressing Esc mid-transition cancels cleanly back to Courtyard")
 # 3) Rapid room-switch cancellation back to current room settles cleanly without bogus slide
 page.set_motion_enabled(false);page.open_drawer("store");page.set_motion_enabled(true)
 page.open_drawer("visitors")
 check(page.transition_active,"room-to-room switch begins shoji slide")
 page.open_drawer("store")
 check(not page.transition_active and page.active_drawer=="store" and page.last_transition_kind=="instant","clicking current room mid-transition cancels cleanly without a bogus slide")
 # 4) Storehouse alcove hover tooltip + live delivery popup + zero-item offline ledger fallback
 var gold_center: Vector2=page.storehouse_stage.bay_rect("gold").get_center()
 check(page.storehouse_stage.get_tooltip(gold_center).is_empty(),"hovering the stacked goods alcove shows no tooltip")
 model.state.gold+=120;model.state.wood+=60;game.render(model.snapshot());await process_frame
 check(page.storehouse_stage._popups.size()>=2,"live resource delivery spawns floating +N popups above receiving bay plaques")
 page.set_offline_reward({"seconds":10,"gold":0,"wood":0});page.set_ledger_open(true);await process_frame
 check(page.ledger_entries_box.get_child_count()>=2,"ledger popover falls back to hourly efficiency instead of blank sheet when offline duration yielded zero ticks")
 await settle()
 var plaque_rect: Rect2 = page.ledger_btn.get_global_rect()
 var rates_rect: Rect2 = page.ledger_popover.get_global_rect()
 check(is_equal_approx(rates_rect.position.x, plaque_rect.position.x) and is_equal_approx(rates_rect.position.y - plaque_rect.end.y, 8.0), "ledger opens below its wooden plaque with aligned left edges")
 page.set_offline_reward({"seconds":60,"gold":5});await settle()
 var offline_rect: Rect2 = page.ledger_popover.get_global_rect()
 check(offline_rect.position.is_equal_approx(rates_rect.position) and offline_rect.size.y < rates_rect.size.y and page.storehouse_view.get_global_rect().encloses(offline_rect), "ledger stays anchored and shrinks to fit shorter offline receipts")
 page.set_offline_reward({})
 page.set_ledger_open(false)
 # 5) 2-row Tea House layout (6 candidates) non-overlapping back/front hitboxes
 var six_snap:=model.snapshot().duplicate(true)
 var six_lobby: Array=[]
 for hero_spec in Data.HEROES:
  six_lobby.append({"id":hero_spec.id,"hero":hero_spec})
 six_snap.lobby=six_lobby
 page.set_motion_enabled(false);page.open_drawer("visitors");await settle()
 page.teahouse_stage.present_candidates(six_snap,"")
 var row_overlap:=false
 for bi in range(3):
  var br: Rect2=page.teahouse_stage.candidate_hit_rect(String(six_lobby[bi].id))
  for fi in range(3,6):
   var fr: Rect2=page.teahouse_stage.candidate_hit_rect(String(six_lobby[fi].id))
   if br.intersects(fr):row_overlap=true
 check(page.teahouse_stage.candidate_count()==6 and not row_overlap,"2-row Tea House layout places 6 candidates with zero hitbox overlap between back and front rows")
 # 6) Live recruitment to empty Tea House keeps vermilion celebration active and never mutates shared SpriteFrames loops
 page.set_motion_enabled(true)
 model.state.camp=40;model.state.unlocked=99;model.state.gold=500000
 game.render(model.snapshot());await settle()
 var remaining: Array=model.snapshot().lobby
 check(remaining.size()>0,"campaign still has unrecruited candidates before final-recruit test")
 var sample_vid:=String(remaining[0].hero.visual_id)
 var sample_frames: SpriteFrames=game.character_library.frames(sample_vid)
 var loop_before: Dictionary={}
 if sample_frames!=null:
  for aname in sample_frames.get_animation_names():loop_before[String(aname)]=sample_frames.get_animation_loop(aname)
 page.select_candidate(String(remaining[0].id),true);await process_frame
 var recruit_button: Button=page.recruit_dossier._recruit_btn
 var recruit_price: HBoxContainer=page.recruit_dossier._recruit_price
 var recruit_amount: Label=page.recruit_dossier._recruit_price_amount
 check(recruit_button.icon==null and recruit_button.text=="招募" and recruit_button.alignment==HORIZONTAL_ALIGNMENT_CENTER and recruit_price.is_visible_in_tree() and recruit_price.tooltip_text.is_empty() and recruit_amount.get_theme_color("font_color")==Color("fbf1dc"),"available recruitment centers its label and shows the separate price in the usual color")
 var sample_hero: Dictionary=remaining[0].hero
 var job_title: String=preload("res://scripts/contracts/glossary.gd").job_name(String(sample_hero.archetype))
 check(page.recruit_dossier._role_label.text.begins_with(job_title),"recruit dossier shows the official archetype name instead of the visual lineage")
 var loop_unchanged:=true
 if sample_frames!=null:
  for aname in loop_before:
   if sample_frames.get_animation_loop(aname)!=loop_before[aname]:loop_unchanged=false
 check(loop_unchanged,"selecting a Tea House candidate never mutates shared SpriteFrames animation loop flags")
 for entry in remaining:
  var cid:=String(entry.id)
  page.select_candidate(cid,false)
  page.recruit_dossier._recruit_btn.pressed.emit()
  await process_frame
 check(page.teahouse_stage.candidate_count()==0 and not page.recruit_drawer_open and page.teahouse_stage.has_active_celebration(),"recruiting the final Tea House candidate closes 招贤帖, transitions to empty hall, and keeps celebration VFX active")
 # 7) Refined interaction & restraint checks: vermilion expand dot, single flip-tag + click-hall blueprint flip, doorway exits, empty-bay -> teahouse, click-selected close, keyboard flip, exact shortfall, full-roster -> main hall, right-click back & Q/E slide
 page.set_motion_enabled(false)
 var fresh_model:=Model.new()
 fresh_model.state.camp=3;fresh_model.state.unlocked=0;fresh_model.state.gold=5000;fresh_model.state.wood=5000;fresh_model.state.materials.iron=500;fresh_model.state.materials.amber=0
 game.render(fresh_model.snapshot());await settle()
 page.open_drawer("");await settle()
 for plaque_button in page._hotspot_buttons.values():
  var plaque:Label=plaque_button.get_node("Plaque")
  check(plaque.get_child_count()==0,"courtyard building plaque contains only its name")
 check(page.backdrop.sky.material.shader==preload("res://assets/camp/shaders/camp_sky.gdshader") and page.stage.get_node("WeatherAir").material.shader==preload("res://assets/camp/shaders/camp_air.gdshader") and page.backdrop.ground.material.shader==preload("res://assets/camp/shaders/camp_ground.gdshader"),"courtyard shares the camp sky, precipitation and ground weather renderers")
 var key_q:=InputEventKey.new();key_q.keycode=KEY_Q;key_q.pressed=true
 page.handle_shortcut(key_q, page.get_viewport());await settle()
 check(page.active_drawer=="store","pressing Q in Courtyard slides directly into left Storehouse")
 check(page.storehouse_stage.get_tooltip(page.storehouse_stage.doorway_rect().get_center()).is_empty(),"hovering the storehouse doorway shows no tooltip")
 page.storehouse_stage.doorway_exit_requested.emit();await settle()
 check(page.active_drawer.is_empty(),"clicking open Kura vault doorway returns cleanly to Courtyard")
 page.open_drawer("store");await settle()
 page._on_shelf_selected("gold");await process_frame
 check(page.active_drawer=="store","clicking a stocked bay keeps player in Storehouse with tactile feedback")
 page._on_shelf_selected("amber");await settle()
 check(page.active_drawer=="visitors","clicking an empty unproduced bay routes smoothly into Tea House")
 page.open_drawer("expansion");await settle()
 check(absf(page.backdrop.horizon_y - page.art.floor_y())<=4.0,"Main Hall locks courtyard ground horizon strictly to building foundation so it never floats above the wall")
 check(not page.preview_current_btn.visible and page.preview_next_btn.visible and page.preview_next_btn.text=="蓝图","Main Hall collapses dual toggle into a single restrained flip-tag")
 var hall_click:=InputEventMouseButton.new();hall_click.button_index=MOUSE_BUTTON_LEFT;hall_click.pressed=true;hall_click.position=page._main_hall_interactive_rect().get_center()
 page._on_stage_gui_input(hall_click);await process_frame
 check(page.active_drawer=="expansion" and page.art.blueprint_active and page.preview_next_btn.text=="当前","clicking Main Hall building flips into blueprint mode instead of accidentally closing")
 var rclick_hall:=InputEventMouseButton.new();rclick_hall.button_index=MOUSE_BUTTON_RIGHT;rclick_hall.pressed=true
 page._input(rclick_hall);await settle()
 check(page.active_drawer.is_empty(),"right-clicking inside Main Hall returns smoothly to Courtyard")
 fresh_model.state.camp=30;fresh_model.state.unlocked=4;game.render(fresh_model.snapshot());page.open_drawer("expansion");await settle()
 check(not page.preview_bar.visible,"Main Hall auto-hides blueprint flip-tag at maximum architectural tier")
 var tea_model:=Model.new()
 tea_model.state.camp=1;tea_model.state.gold=55
 game.render(tea_model.snapshot());page.open_drawer("visitors");await settle()
 var first_tea_id:=String(page.teahouse_stage.candidates[0].id)
 page._on_teahouse_candidate_clicked(first_tea_id);await settle()
 var insufficient_offer: Dictionary=tea_model.snapshot().members[first_tea_id].actions.recruit
 var shortage:=int(insufficient_offer.cost)-int(tea_model.state.gold)
 check(page.recruit_drawer_open and recruit_button.disabled and recruit_button.text=="招募" and recruit_button.tooltip_text.is_empty() and recruit_price.tooltip_text=="还差 %d 金币"%shortage and recruit_amount.get_theme_color("font_color")==Color("ff8a77"),"insufficient gold colors the price red and discloses the exact shortage only on its tooltip")
 var key_right:=InputEventKey.new();key_right.keycode=KEY_RIGHT;key_right.pressed=true
 page.handle_shortcut(key_right, page.get_viewport());await process_frame
 check(page.selected_candidate_id!=first_tea_id and page.recruit_drawer_open,"pressing Right arrow inside Tea House flips smoothly to next standing candidate")
 var flipped_id: String=String(page.selected_candidate_id)
 page._on_teahouse_candidate_clicked(flipped_id);await settle()
 check(not page.recruit_drawer_open and page.active_drawer=="visitors","clicking the already-selected Tea House candidate toggles 招贤帖 closed")
 page.teahouse_stage.doorway_exit_requested.emit();await settle()
 check(page.active_drawer.is_empty(),"clicking Tea House noren doorway exits back to Courtyard")
 tea_model.state.gold=10000;tea_model.recruit("rogue");tea_model.recruit("mage")
 game.render(tea_model.snapshot());page.open_drawer("visitors");await settle()
 page.roster_cap_plaque.pressed.emit();await settle()
 check(page.active_drawer=="expansion","clicking full 4/4 roster plaque in Tea House glides directly to Main Hall to expand")
 # 8) Deep bug-hunt & smooth-loop checks: active room-tab toggle back, blueprint auto-exit + centered walnut toast + Tab/Enter shortcuts, Storehouse empty-bay hover cue & handcart tap, Tea House R reroll + full-roster dossier redirect + empty auto-hide swap, hidden-window _input guard
 page.open_drawer("store");await settle()
 page.room_switch_buttons["store"].pressed.emit();await settle()
 check(page.active_drawer.is_empty(),"clicking the currently active top-right room tab toggles cleanly back to Courtyard")
 page.open_drawer("store");await settle()
 var amber_tile: PanelContainer=page.materials.get_node("amber")
 page.storehouse_stage.set_focused_resource("amber")
 check(amber_tile.get_node("Body/Rate").text=="去招贤馆 ›","hovering an empty unproduced bay plaque morphs — into amber 去招贤馆 › cue")
 page.storehouse_stage.set_focused_resource("")
 check(amber_tile.get_node("Body/Rate").text=="—","leaving empty unproduced bay restores quiet — resting readout")
 var cart_hits:=[0]
 page.storehouse_stage.cart_interacted.connect(func(): cart_hits[0]+=1)
 var cart_click:=InputEventMouseButton.new();cart_click.button_index=MOUSE_BUTTON_LEFT;cart_click.pressed=true;cart_click.position=page.storehouse_stage.handcart_rect().get_center()
 page.storehouse_stage._gui_input(cart_click)
 check(cart_hits[0]==1,"clicking Storehouse rolling supply handcart triggers tactile courier interaction")
 # Main Hall: Tab flips blueprint, exact blueprint_mat_rect click stays in hall, Enter upgrades and auto-exits blueprint without a toast
 model.state.camp=3;model.state.unlocked=0;model.state.gold=50000;model.state.wood=50000;model.state.materials.iron=5000
 game.render(model.snapshot());page.open_drawer("expansion");await settle()
 var key_tab:=InputEventKey.new();key_tab.keycode=KEY_TAB;key_tab.pressed=true
 page.handle_shortcut(key_tab, page.get_viewport());await process_frame
 check(page.art.blueprint_active and page._main_hall_interactive_rect()==page.art.blueprint_mat_rect(),"pressing Tab in Main Hall flips into blueprint mode with exact cyanotype hitbox")
 var key_enter:=InputEventKey.new();key_enter.keycode=KEY_ENTER;key_enter.pressed=true
 page.handle_shortcut(key_enter, page.get_viewport());await settle()
 check(int(model.state.camp)==4 and not page.art.blueprint_active and not page.result_toast.visible,"pressing Enter in Main Hall blueprint upgrades and returns to the live hall without a toast")
 # Tea House: full-roster dossier bottom button becomes clickable wooden 去扩建 › redirecting to Main Hall; empty Tea House hides swap button
 page.open_drawer("visitors");await settle()
 var full_snap:=tea_model.snapshot()
 game.render(full_snap);await settle()
 var full_cid:=String(page.teahouse_stage.candidates[0].id)
 page.select_candidate(full_cid,false);await process_frame
 check(page.recruit_dossier.is_full_redirect() and not page.recruit_dossier._recruit_btn.disabled and page.recruit_dossier._recruit_btn.text=="去扩建 ›" and not recruit_price.is_visible_in_tree(),"full-roster Tea House dossier turns bottom button into clickable 去扩建 › wood plaque")
 page.recruit_dossier._recruit_btn.pressed.emit();await settle()
 check(page.active_drawer=="expansion","clicking 去扩建 › inside full-roster dossier glides directly to Main Hall")
 page.open_drawer("visitors");await settle()
 var r_intents_before:=intents.size()
 var key_r:=InputEventKey.new();key_r.keycode=KEY_R;key_r.pressed=true
 page.handle_shortcut(key_r, page.get_viewport());await process_frame
 check(intents.size()==r_intents_before+1 and intents[-1][0]=="lobby","pressing R inside Tea House triggers quick batch refresh")
 var empty_snap:=full_snap.duplicate(true)
 empty_snap.lobby=[]
 page.present(empty_snap);await process_frame
 check(not page.swap.visible,"empty Tea House automatically hides the unused 换批 button")
 # Hidden window _input guard: hiding management_window blocks stray CampPage keyboard shortcuts
 page.open_drawer("store");await settle()
 game.management_window.visible=false
 var hidden_e:=InputEventKey.new();hidden_e.keycode=KEY_E;hidden_e.pressed=true
 page.handle_shortcut(hidden_e, page.get_viewport());await process_frame
 check(page.active_drawer=="store","hidden management window blocks stray CampPage keyboard shortcuts")
 game.management_window.visible=true
 # 9) Bespoke Japanese pixel-craft button identity checks across all 4 rooms (zero generic flat-rectangle buttons!)
 check(String(game.refs.camp_upgrade.get_meta("camp_button_kind",""))=="hanko_seal" and game.refs.camp_upgrade.icon==null,"Main Hall expansion uses bespoke hand-carved cinnabar hanko seal without mismatched generic house icon")
 check(String(page.expansion.get_node("Expedition").get_meta("camp_button_kind",""))=="expedition_edict","Main Hall capped expedition action uses bespoke sumi-ink military edict plaque")
 var plaque_buttons: Array = [page.back_to_courtyard_btn, page.ledger_btn, page.roster_cap_plaque, page.swap, page.invite_tea_btn]
 plaque_buttons.append_array(page.room_switch_buttons.values())
 var chalk_colors := {}
 var plaque_icons := {}
 for plaque: Button in plaque_buttons:
  check(String(plaque.get_meta("camp_button_kind",""))=="room_charm" and plaque.icon!=null and not plaque.text.is_empty() and not plaque.accessibility_name.is_empty() and plaque.vertical_icon_alignment==VERTICAL_ALIGNMENT_TOP and plaque.alignment==HORIZONTAL_ALIGNMENT_CENTER,"camp navigation uses the shared icon-over-text wooden plaque with accessibility label for "+String(plaque.name))
  if plaque.icon!=null:
   var symbol := UIIcons.symbol_of(plaque.icon)
   if not symbol.is_empty() and plaque.icon.get_size() == Vector2(20, 20):
    plaque_icons[symbol] = true
  chalk_colors[plaque.get_theme_color("icon_normal_color")] = true
  check(plaque.get_children().all(func(child: Node) -> bool: return child==page.swap_caption or child==page.invite_caption),"room header plaque carries no message markers")
 check(plaque_icons.size()==10 and chalk_colors.size()==1 and chalk_colors.has(Color.WHITE),"room header uses distinct registered icons in white")
 var recruit_chalk: Image = page.room_switch_buttons["visitors"].icon.get_image()
 var chalk_visible := false
 var chalk_neutral := true
 for y in recruit_chalk.get_height():
  for x in recruit_chalk.get_width():
   var pixel := recruit_chalk.get_pixel(x, y)
   if pixel.a > 0.0:
    chalk_visible = true
    chalk_neutral = chalk_neutral and is_equal_approx(pixel.r, pixel.g) and is_equal_approx(pixel.g, pixel.b)
 check(chalk_visible and chalk_neutral,"recruitment plaque uses actual monochrome chalk pixels")
 check(String(page.room_switch_buttons["expansion"].get_meta("camp_button_kind",""))=="room_charm" and String(page.preview_next_btn.get_meta("camp_button_kind",""))=="blueprint_scroll","room switcher uses hanging cedar room charms and blueprint toggle uses miniature indigo scroll tag")
 check(String(page.recruit_dossier._recruit_btn.get_meta("camp_button_kind","")) in ["teahouse_seal","wood_redirect"]  ,"Tea House dossier action uses centered Mizuhiki cinnabar seal or chamfered cedar redirect tally")
 # 10) Leaving Main Hall clears shared notices
 page.set_motion_enabled(false)
 page.open_drawer("expansion");await process_frame
 page.show_notice("节庆祈福");await process_frame
 page.open_drawer("");await process_frame
 check(not page.result_toast.visible and not page.result_label.visible,"returning to Courtyard clears the shared hall notice")
 # 11) Seamless cross-room links & living courtyard micro-craft: cost-chip -> focused storehouse bay, Mithril full azure dot + ice-blue rate, Courtyard building navigation, stone lantern & tsukubai hitboxes, Tea House hover whisper + dossier mouse-wheel flip
 model.state.camp=3;model.state.unlocked=0;model.state.gold=500;model.state.metals=Data.METAL_CAP
 game.render(model.snapshot());page.open_drawer("");await settle()
 check(page.find_child("CourtyardMithrilDot",true,false)==null,"courtyard plaque stays clear at maximum stock or available expansion")
 check(page._hotspot_buttons.values().all(func(hotspot: Button) -> bool: return hotspot.tooltip_text.is_empty()),"Courtyard building plaques provide the names without a second label on hover")
 check(page.art.stone_lantern_rects().size()==2 and page.art.hit_courtyard_prop(page.art.tsukubai_rect().get_center())=="tsukubai","Courtyard stone lanterns and mossy tsukubai basin expose silent interactive hitboxes")
 page.open_drawer("expansion");await settle()
 var iron_chip: Control=page.expansion.get_node("Costs/iron")
 var chip_click:=InputEventMouseButton.new();chip_click.button_index=MOUSE_BUTTON_LEFT;chip_click.pressed=true
 iron_chip.gui_input.emit(chip_click);await settle()
 check(page.active_drawer=="store" and page.storehouse_stage.focused_id=="iron","clicking a Main Hall cost chip jumps directly to Storehouse and highlights that exact shelf")
 var metal_rate: Label=page.materials.get_node("metal/Body/Rate")
 check(metal_rate.text=="已凝满" and metal_rate.get_theme_color("font_color").is_equal_approx(Color("9fd8f5")),"capped Mithril bay tints 已凝满 in calm celestial ice-blue")
 var full_rate := metal_rate.text
 model.state.metals = Data.METAL_CAP - 1
 game.render(model.snapshot());await settle()
 check(page.materials.get_node("metal/Body/Rate").text != full_rate, "Mithril below capacity shows the production timer")
 game.render(tea_model.snapshot());page.open_drawer("visitors");await settle()
 var tea_c0:=String(page.teahouse_stage.candidates[0].id)
 var c0_center: Vector2=page.teahouse_stage.candidate_hit_rect(tea_c0).get_center()
 check(page.teahouse_stage.get_tooltip(c0_center).is_empty(),"hovering a Tea House candidate shows no tooltip")
 page.select_candidate(tea_c0,false);await process_frame
 var wheel_down:=InputEventMouseButton.new();wheel_down.button_index=MOUSE_BUTTON_WHEEL_DOWN;wheel_down.pressed=true
 page.recruit_dossier._gui_input(wheel_down);await process_frame
 check(page.selected_candidate_id!=tea_c0 and page.recruit_drawer_open,"scrolling mouse wheel over 漆木折帖 smoothly cycles to the next standing candidate")
 # 12) Complete spatial flow & muscle-memory checks: Courtyard W -> Main Hall, Courtyard Identity stays passive, Storehouse Tab -> Ledger toggle, stocked-bay plaque hover unity, Main Hall Roster tile -> Tea House, Tea House material strip 新产 + click -> Storehouse focus
 page.open_drawer("");await process_frame
 var key_w:=InputEventKey.new();key_w.keycode=KEY_W;key_w.pressed=true
 page.handle_shortcut(key_w, page.get_viewport());await process_frame
 check(page.active_drawer=="expansion","pressing W in Courtyard steps straight into center Main Hall")
 page.open_drawer("");await process_frame
 var identity_model:=Model.new()
 identity_model.state.camp=6
 game.render(identity_model.snapshot());await process_frame
 var identity: Control=page.overview.get_node("Identity")
 var level_caption: HBoxContainer=identity.get_node("CampLevel")
 var camp_title: Label=identity.get_node("CampTitle")
 check(camp_title.text=="本阵" and camp_title.get_theme_font_size("font_size")==level_caption.number.get_theme_font_size("font_size"),"courtyard identity uses the official page name and one font size")
 for part: Label in [level_caption.stamp,level_caption.number]:
  check(part.get_theme_font_size("font_size")==camp_title.get_theme_font_size("font_size") and part.get_theme_color("font_shadow_color")==camp_title.get_theme_color("font_shadow_color"),"courtyard level matches the heading size and shadow ink")
  for key in ["shadow_offset_x","shadow_offset_y","shadow_outline_size"]:
   check(part.get_theme_constant(key)==camp_title.get_theme_constant(key),"courtyard level matches heading "+key)
 for resource in ["Gold","Wood"]:
  var row: Control=page.overview.get_node("Income/"+resource)
  var amount: Label=row.get_node("Amount")
  var icon: TextureRect=row.get_node("Icon")
  var unit: Label=row.get_node("Unit")
  var center_y:=icon.get_global_rect().get_center().y
  check(amount.text.is_valid_int() and not amount.text.begins_with("+") and icon.texture!=null and absf(amount.get_global_rect().get_center().y-center_y)<=0.5 and absf(unit.get_global_rect().get_center().y-center_y)<=0.5,"courtyard "+resource+" output aligns its unsigned amount, icon and unit")
 check(identity.mouse_filter==Control.MOUSE_FILTER_IGNORE and identity.get_node("CampTitle").mouse_filter==Control.MOUSE_FILTER_IGNORE and level_caption.mouse_filter==Control.MOUSE_FILTER_IGNORE,"the courtyard title and level pass mouse events through")
 check(identity.tooltip_text.is_empty() and identity.get_node("CampTitle").tooltip_text.is_empty() and level_caption.tooltip_text.is_empty() and level_caption.text=="Lv 6","courtyard identity shows plain Lv.6 and exposes no tooltip")
 var id_click:=InputEventMouseButton.new();id_click.button_index=MOUSE_BUTTON_LEFT;id_click.pressed=true
 identity.gui_input.emit(id_click);await process_frame
 check(page.active_drawer.is_empty(),"clicking the courtyard title does not open a room")
 page.open_drawer("store", true);await process_frame
 var store_tab_key:=InputEventKey.new();store_tab_key.keycode=KEY_TAB;store_tab_key.pressed=true;store_tab_key.window_id=game.management_window.get_window_id()
 game.management_window.push_input(store_tab_key, true);await process_frame
 check(page.ledger_open,"pressing Tab inside Storehouse opens the ledger popover")
 game.management_window.push_input(store_tab_key, true);await process_frame
 check(not page.ledger_open,"pressing Tab again inside Storehouse closes the ledger popover")
 page.storehouse_stage.set_focused_resource("gold")
 check(bool(page.gold_plaque.get_meta("hovered",false)),"hovering a stocked bay warms its wooden tally plaque in sync with the alcove")
 page.storehouse_stage.set_focused_resource("")
 var open_slot_model:=Model.new()
 open_slot_model.state.camp=1;open_slot_model.state.gold=500
 game.render(open_slot_model.snapshot());page.open_drawer("expansion");await settle()
 var roster_click:=InputEventMouseButton.new();roster_click.button_index=MOUSE_BUTTON_LEFT;roster_click.pressed=true
 page.capacity_grid.get_node("Roster").gui_input.emit(roster_click);await settle()
 check(page.active_drawer=="visitors","clicking Main Hall Roster tile with open slots glides into Tea House")
 var unprod_cid:=String(page.teahouse_stage.candidates[0].id)
 page.select_candidate(unprod_cid,false);await process_frame
 check(page.recruit_dossier._mat_new_badge.visible,"Tea House dossier surfaces subtle 新产 cue when candidate unlocks an unproduced material")
 var expected_mat: String=String(page.recruit_dossier._current_material_id)
 var mat_click:=InputEventMouseButton.new();mat_click.button_index=MOUSE_BUTTON_LEFT;mat_click.pressed=true
 page.recruit_dossier._mat_pill.gui_input.emit(mat_click);await settle()
 check(page.active_drawer=="store" and page.storehouse_stage.focused_id==expected_mat,"clicking Tea House material strip jumps directly to Storehouse focusing that exact shelf")
 # 13) Pixel-exact scroll & dossier alignment checks: Main Hall auto-fit width & symmetric seal margins (shortage first-open + ready + capped) and Tea House dossier bottom symmetry
 var align_model:=Model.new()
 align_model.state.camp=3;align_model.state.unlocked=0;align_model.state.gold=240;align_model.state.wood=460;align_model.state.materials.iron=0
 page.open_drawer("");await settle()
 game.render(align_model.snapshot());page.open_drawer("expansion");await settle()
 var dr_short: Rect2=page.drawer.get_global_rect()
 var cap_short: Rect2=page.capacity_grid.get_global_rect()
 var up_short: Rect2=game.refs.camp_upgrade.get_global_rect()
 var short_top_gap: float=up_short.position.y-cap_short.end.y
 var short_bot_gap: float=(dr_short.end.y-19.0)-(up_short.end.y-2.0)
 check(absf(short_top_gap-short_bot_gap)<=2.0 and short_top_gap>=15.0 and short_top_gap<=21.0,"Main Hall shortage first-open auto-fits scroll height with symmetric margins (top=%.1f bot=%.1f)"%[short_top_gap,short_bot_gap])
 align_model.state.gold=9000;align_model.state.wood=9000;align_model.state.materials.iron=500
 game.render(align_model.snapshot());page.open_drawer("expansion");await settle()
 var dr_rect: Rect2=page.drawer.get_global_rect()
 var cap_rect: Rect2=page.capacity_grid.get_global_rect()
 var up_rect: Rect2=game.refs.camp_upgrade.get_global_rect()
 var up_top_gap: float=up_rect.position.y-cap_rect.end.y
 var up_bot_gap: float=(dr_rect.end.y-19.0)-(up_rect.end.y-2.0)
 check(absf(dr_rect.size.x-page.MAIN_HALL_DRAWER_W)<=1.0 and absf(up_rect.get_center().x-dr_rect.get_center().x)<=1.0 and absf(up_rect.get_center().x-cap_rect.get_center().x)<=1.0,"Main Hall expansion seal stays dead-center horizontally inside fixed-width scroll")
 check(absf(up_top_gap-up_bot_gap)<=2.0 and up_top_gap>=15.0 and up_top_gap<=21.0,"Main Hall expansion seal keeps symmetric top and bottom margins without excess bottom dead space (top=%.1f bot=%.1f)"%[up_top_gap,up_bot_gap])
 align_model.state.camp=12;align_model.state.unlocked=0
 game.render(align_model.snapshot());page.open_drawer("expansion");await settle()
 var dr_cap_rect: Rect2=page.drawer.get_global_rect()
 var cap_grid_rect2: Rect2=page.capacity_grid.get_global_rect()
 var exp_btn_rect: Rect2=page.expansion.get_node("Expedition").get_global_rect()
 var exp_top_gap: float=exp_btn_rect.position.y-cap_grid_rect2.end.y
 var exp_bot_gap: float=(dr_cap_rect.end.y-19.0)-(exp_btn_rect.end.y-2.0)
 check(absf(exp_btn_rect.get_center().x-dr_cap_rect.get_center().x)<=1.0 and absf(exp_top_gap-exp_bot_gap)<=2.0,"Main Hall capped expedition edict stays centered with symmetric vertical margins (top=%.1f bot=%.1f)"%[exp_top_gap,exp_bot_gap])
 game.render(open_slot_model.snapshot());page.open_drawer("visitors");await settle()
 page.select_candidate(String(page.teahouse_stage.candidates[0].id),false);await settle()
 var d_rect: Rect2=page.recruit_dossier.get_global_rect()
 var ws_rect: Rect2=page.recruit_dossier.get_node("DrawerColumn/WashiSheet").get_global_rect()
 var rb_rect: Rect2=page.recruit_dossier._recruit_btn.get_global_rect()
 var price_rect:=recruit_price.get_global_rect()
 var rb_top_gap: float=price_rect.position.y-ws_rect.end.y
 var rb_bot_gap: float=d_rect.end.y-(rb_rect.end.y-2.0)
 check(absf(rb_rect.get_center().x-d_rect.get_center().x)<=1.0 and absf(rb_top_gap-rb_bot_gap)<=2.0,"Tea House dossier action area keeps symmetric top and bottom margins (top=%.1f bot=%.1f)"%[rb_top_gap,rb_bot_gap])
 check(absf(price_rect.position.x-rb_rect.position.x-14.0)<=1.0 and price_rect.end.y<rb_rect.position.y,"recruit price sits above the seal and aligns with the red face")
 var dossier=page.recruit_dossier
 var talent_rows:VBoxContainer=dossier._talent_rows
 var original_rows:=talent_rows.get_children()
 for repeat in 12:
  page.select_candidate(String(page.teahouse_stage.candidates[repeat % page.teahouse_stage.candidates.size()].id),false)
 check(talent_rows.get_children()==original_rows and original_rows.size()==3,"rapid candidate switches reuse all three talent rows in the same frame")
 await settle()
 check(dossier.size.is_equal_approx(d_rect.size),"rapid candidate switches keep the dossier at its normal height")
 var full_snapshot:=open_slot_model.snapshot()
 var current_id:=String(page.selected_candidate_id)
 full_snapshot.roster_count=full_snapshot.roster_limit
 full_snapshot.members[current_id].actions.recruit.ok=false
 dossier.present_candidate(full_snapshot,current_id)
 await settle()
 var full_height:float=dossier.size.y
 check(dossier.is_full_redirect() and full_height<d_rect.size.y,"dossier shrinks when the full-roster action hides the price row")
 game.render(open_slot_model.snapshot());await settle()
 check(dossier.size.is_equal_approx(d_rect.size) and not dossier.is_full_redirect(),"dossier returns to its normal height when the price row is shown again")
 # 14) 5-room Q/E cycling including Neighbors & Yorozuya Shop, keyboard A/D stepping, nested Esc & room-exit dossier reset
 page.set_motion_enabled(false)
 align_model.state.camp=12
 game.render(align_model.snapshot());page.open_drawer("visitors");await settle()
 var key_e:=InputEventKey.new();key_e.keycode=KEY_E;key_e.pressed=true
 var key_q4:=InputEventKey.new();key_q4.keycode=KEY_Q;key_q4.pressed=true
 page.handle_shortcut(key_e, page.get_viewport());await process_frame
 check(page.active_drawer=="neighbors","pressing E in Tea House glides cleanly into 4th room Neighbors")
 var key_d4:=InputEventKey.new();key_d4.keycode=KEY_D;key_d4.pressed=true
 page.neighbors_panel.step_neighbor(1);await process_frame
 var first_npc: String=page.neighbors_panel.selected_npc_id
 check(page.neighbors_panel.dossier_open and not first_npc.is_empty(),"selecting unlocked neighbor in Neighbors opens neighbor tea card")
 page.handle_shortcut(key_d4, page.get_viewport());await process_frame
 check(page.neighbors_panel.dossier_open and page.neighbors_panel.selected_npc_id!=first_npc,"pressing D in Neighbors steps smoothly to the next unlocked neighbor")
 check(page.handle_escape() and not page.neighbors_panel.dossier_open and page.active_drawer=="neighbors","first Esc in Neighbors closes only the neighbor tea card")
 page.neighbors_panel.select_npc(first_npc,false);await process_frame
 page.handle_shortcut(key_e, page.get_viewport());await process_frame
 check(page.active_drawer=="shop" and not page.neighbors_panel.dossier_open,"pressing E in Neighbors glides cleanly into 5th room Yorozuya Shop and closes neighbor tea card")
 page.handle_shortcut(key_e, page.get_viewport());await process_frame
 check(page.active_drawer=="store","pressing E in Yorozuya Shop wraps cleanly to Storehouse")
 page.handle_shortcut(key_q4, page.get_viewport());await process_frame
 check(page.active_drawer=="shop","pressing Q in Storehouse wraps cleanly back to Yorozuya Shop")
 # 15) Audio craft: custom-audio buttons avoid double-firing via ui_motion, and UiAudio routes Camp/Almanac/Achievement/Codex cleanly
 check(bool(page.back_to_courtyard_btn.get_meta("ui_custom_audio",false)) and bool(page.ledger_btn.get_meta("ui_custom_audio",false)) and bool(page.swap.get_meta("ui_custom_audio",false)) and bool(page.room_switch_buttons["store"].get_meta("ui_custom_audio",false)) and bool(page._hotspot_buttons["expansion"].get_meta("ui_custom_audio",false)) and bool(page.recruit_dossier._recruit_btn.get_meta("ui_custom_audio",false)),"Camp custom buttons declare ui_custom_audio so ui_motion never double-fires click audio")
 game.ui_audio.clear_requested_log()
 page.sound_requested.emit("recruit_seal")
 page.sound_requested.emit("level_up")
 game.pages.almanac.page_turned.emit("month")
 game.pages.almanac.page_turned.emit("day")
 check(game.ui_audio.recent_requested_kinds==["recruit_seal","level_up","volume_turn","page_flip"],"Camp and Almanac audio requests route cleanly through UiAudio bespoke Foley mix")
 # 16) Tea House proportional 2.0x uniform hero scale & zero label/tea-table/drawer overlap
 game.render(open_slot_model.snapshot());page.open_drawer("visitors",true);await settle()
 var tea_stage=page.teahouse_stage
 var uniform_zoom_ok:=true
 for i in range(tea_stage.candidate_count()):
  var n=tea_stage._actor_nodes[i]
  if not is_equal_approx(float(n.zoom_ratio),float(tea_stage.UNIFORM_HERO_ZOOM)):
   uniform_zoom_ok=false
 check(uniform_zoom_ok,"Tea House enforces uniform category-wide hero zoom without per-hero distortion")
 var tables: Array[Rect2]=tea_stage.tea_table_rects()
 var pan_clear:=true
 for entry in tea_stage.candidates:
  var lr: Rect2=tea_stage.candidate_label_rect(String(entry.id))
  for tr in tables:
   if lr.intersects(tr):
    pan_clear=false
 check(pan_clear,"Tea House panoramic foot labels never overlap left or right low tea tables")
 page.select_candidate(String(tea_stage.candidates[0].id),false);await settle()
 var dr_open_rect: Rect2=page.recruit_drawer_slot.get_rect()
 var open_clear:=true
 for entry in tea_stage.candidates:
  var lr2: Rect2=tea_stage.candidate_label_rect(String(entry.id))
  if lr2.intersects(dr_open_rect):
   open_clear=false
  for tr2 in tables:
   if lr2.intersects(tr2):
    open_clear=false
 check(open_clear,"Tea House drawer-open foot labels clear both low tea tables and the right lacquer dossier")
 # 17) Camp UI Overhaul checks (Modules A~F): Storehouse focus bar & hourly ledger, Teahouse filter & dossier dedup, Tea Veranda top-beam wing tabs & Tea Spirit, Veranda hub chips & avoid_rects, Main Hall 5-tier milestone bar
 var ov_model:=Model.new()
 ov_model.state.camp=14;ov_model.state.unlocked=2;ov_model.state.gold=12000;ov_model.state.wood=4000;ov_model.state.materials.iron=240;ov_model.state.metals=3
 game.render(ov_model.snapshot());page.open_drawer("",true);await settle()
 check(page.courtyard_neighbors!=null and page.courtyard_neighbors.bubble_avoid_rects.size()>=5,"Courtyard neighbors register all visible building plaques in bubble_avoid_rects")
 check(page.veranda_hub_chips!=null and page.veranda_hub_chips.get_child_count()>=1,"Courtyard veranda mounts compact clickable hub status chips when actionable events exist")
 page.open_drawer("store",true);await settle()
 page._on_shelf_selected("iron");await settle()
 check(page.store_focus_bar!=null and page.store_focus_bar.visible and String(page.store_focus_bar.get_node("Row/Info").text).contains("铁锭"),"clicking a stocked material bay opens top-beam StoreFocusBar with stock, hourly rate & smelter CTA")
 var smelt_seen:=[""]
 page.forge_smelt_requested.connect(func(mid: String): smelt_seen[0]=mid)
 page.store_focus_bar.get_node("Row/SmeltBtn").pressed.emit();await process_frame
 check(smelt_seen[0]=="iron","clicking 去熔炉 inside StoreFocusBar emits forge_smelt_requested with the focused material")
 game._navigate("camp");await settle()
 page.open_drawer("visitors",true);await settle()
 check(page.teahouse_filter_bar!=null and page.teahouse_filter_bar.visible and page.teahouse_filter_bar.get_child_count()==3,"Tea House exposes 3-state top-beam filter slips (全部 / 新产 / 缺编)")
 var first_v_id:=String(page.teahouse_stage.candidates[0].id)
 page.select_candidate(first_v_id,false);await settle()
 var same_name_job: bool=page.recruit_dossier._name_label.text==page.recruit_dossier._role_label.text
 check((not same_name_job) or (not page.recruit_dossier._role_label.visible),"Tea House dossier hides duplicate role subtitle when hero name matches job title")
 page.open_drawer("neighbors",true);await settle()
 var nstage=page.neighbors_panel.stage
 check(nstage.wing_tab_rect(0).has_area() and nstage.wing_tab_rect(1).has_area() and nstage.wing_tab_rect(2).has_area(),"Tea Veranda exposes 3 clickable top-beam wing navigation tabs")
 var tab1_click:=InputEventMouseButton.new();tab1_click.button_index=MOUSE_BUTTON_LEFT;tab1_click.pressed=true;tab1_click.position=nstage.wing_tab_rect(1).get_center()
 nstage._gui_input(tab1_click);await settle()
 check(int(nstage.current_wing)==1,"clicking 2nd top-beam wing tab switches Tea Veranda directly to 花庭别苑")
 page.open_drawer("expansion",true);await settle()
 check(page.hall_tier_bar!=null and page.hall_tier_bar.visible and page.hall_tier_bar.get_child_count()==5,"Main Hall displays the 5-tier architectural evolution milestone scale")
 page.hall_tier_bar.get_node("HallTier_3").pressed.emit();await settle()
 check(page.art.blueprint_active and int(page.art.preview_level)==21,"clicking next unlocked milestone tier previews that exact tier blueprint")
 # 18) Camp Evolution Phases 0-3 regression guards: Main Hall 2x interior + milestone tag, Storehouse bay slip + empty_clicked + neighbor clearance, Recruit dossier subtitle, set_occasion env merge, unified interior stage contract
 var camp_contract = preload("res://scripts/contracts/camp_contract.gd")
 var stages_ok := true
 for st_node in [page.main_hall_stage, page.storehouse_stage, page.teahouse_stage, page.neighbors_panel]:
  for m_name in camp_contract.INTERIOR_STAGE_METHODS:
   if st_node == null or not st_node.has_method(String(m_name)):
    stages_ok = false
 check(stages_ok,"all 4 dedicated Camp interior stages implement unified CampContract.INTERIOR_STAGE_METHODS lifecycle protocol")
 check(page.has_main_hall_interior() and page.main_hall_stage != null,"CampPage mounts dedicated 2x pixel-art Main Hall interior stage")
 open_slot_model.state.camp = 3
 open_slot_model.notify_changed()
 page.open_main_hall_blueprint(false)
 game.render(open_slot_model.snapshot());page.open_drawer("expansion",true);await settle()
 check(page.main_hall_stage.visible and page.main_hall_stage.milestone_text().contains("Lv 6"),"Main Hall interior displays dynamic upcoming milestone tag for Lv 6 unlock")
 page.open_main_hall_blueprint(true);await process_frame
 check(page.is_main_hall_blueprint_active() and page.main_hall_stage.is_blueprint_active(),"Main Hall interior shader syncs blueprint_active state via public API")
 page.open_main_hall_blueprint(false);await process_frame
 page.open_drawer("store",true);await settle()
 page._on_shelf_selected("wood");await process_frame
 check(page.is_store_bay_slip_open() and page._store_slip_smelt_btn.visible and page._store_slip_sell_btn.visible,"clicking stocked material bay reveals compact diegetic 去熔炉/去寄售 action slip")
 page.storehouse_stage.empty_clicked.emit();await process_frame
 check(not page.is_store_bay_slip_open(),"clicking empty cedar floor in Storehouse dismisses bay action slip")
 page._on_shelf_selected("wood");await process_frame
 check(page.handle_escape() and not page.is_store_bay_slip_open() and page.active_room() == "store","first Esc inside Storehouse closes bay action slip before exiting room")
 var cart_r: Rect2 = page.storehouse_stage.handcart_rect()
 var sh_lanes_clear := true
 for lane in page.storehouse_neighbors.lanes:
  if float(lane.y) * page.storehouse_view.size.y >= cart_r.position.y + 8.0:
   sh_lanes_clear = false
 check(sh_lanes_clear,"Storehouse strolling neighbor lanes stay cleanly above foreground handcart rail")
 page.open_drawer("visitors",true);await settle()
 var first_cand_id := String(page.teahouse_stage.candidates[0].id)
 page.select_candidate(first_cand_id, false);await process_frame
 check(page.recruit_dossier._role_label.text != page.recruit_dossier._name_label.text and (page.recruit_dossier._role_label.text.contains("已招") or page.recruit_dossier._role_label.text.contains("未收录")),"Recruit dossier subtitle shows combat positioning and same-job roster count without repeating hero name")
 page.set_environment(Vector3(0.0, 0.0, 1.0), 1, 0.0, 0.0, 720.0, 3, 0.6, 0.0)
 page.set_occasion("summer_tanabata", "", "")
 check(String(page.neighbors_panel.env_context.get("occasion","")) == "summer_tanabata" and String(page.neighbors_panel.env_context.get("weather_mode","")) == "rain","set_occasion merges festival key without wiping weather_mode context")
 check(camp_contract.is_valid_sound("water") and camp_contract.step_room("shop", 1) == "store","CampContract registers water Foley cue and unified circular room stepping")
 page.reset_session()
 check(not page.is_store_bay_slip_open() and not page.main_hall_stage.is_blueprint_active(),"CampPage.reset_session clears all sub-stage transient states cleanly")
 # 19) Camp 2.0 full regression: Main Hall props & Hearth Decree rack, Storehouse shortage & mithril forge slip, Recruit skill & preference, Tea Veranda attention jump & keepsake toggle, Date/Wedding upgrades, Offline spouse reunion & Dock spouse sync
 open_slot_model.state.camp = 5
 open_slot_model.state.gold = 10
 open_slot_model.state.wood = 5
 open_slot_model.state.metals = 2
 var osuzu_ks_id := String(preload("res://scripts/models/neighbors/camp_npcs.gd").Keepsakes.keepsake_of_npc("innkeeper_osuzu").get("id", ""))
 open_slot_model.state.npc_bonds["spouse_id"] = "innkeeper_osuzu"
 open_slot_model.state.npc_bonds["keepsakes"] = [osuzu_ks_id] if not osuzu_ks_id.is_empty() else []
 open_slot_model.state.npc_bonds["equipped_keepsakes"] = []
 open_slot_model.notify_changed()
 game.render(open_slot_model.snapshot());await settle()
 check(game.camp_dock.villagers.spouse_id == "innkeeper_osuzu","Desktop CampDock villagers receives live spouse_id from snapshot")
 page.open_drawer("store",true);await settle()
 check(page.storehouse_stage.is_bay_shortage("gold") and page.storehouse_stage.is_bay_shortage("wood"),"Storehouse marks upgrade-shortage bays cleanly when camp expansion needs more gold/wood")
 page._on_shelf_selected("metal");await process_frame
 check(page.is_store_bay_slip_open() and page._store_slip_forge_btn.visible and not page._store_slip_smelt_btn.visible,"clicking stocked Mithril bay shows dedicated 去锻造坊 › slip without smelt/sell clutter")
 page.open_drawer("expansion",true);await settle()
 var bp_roll_c: Vector2 = page.main_hall_stage.prop_rect("blueprint_roll").get_center()
 check(page.main_hall_stage.handle_click(bp_roll_c) and page.is_main_hall_blueprint_active(),"clicking under-table rolled blueprint tubes toggles Main Hall blueprint preview")
 page.open_main_hall_blueprint(false);await process_frame
 var dec_c: Vector2 = page.main_hall_stage.prop_rect("decree").get_center()
 check(page.main_hall_stage.handle_click(dec_c) and page.main_hall_stage.is_decree_rack_open(),"clicking hanging wooden Decree plaque opens inline 3-slip Hearth Decree rack")
 check(page.handle_escape() and not page.main_hall_stage.is_decree_rack_open() and page.active_room() == "expansion","first Esc in Main Hall closes Hearth Decree rack before exiting room")
 var emitted_decree := [""]
 var dec_conn := func(d_id: String): emitted_decree[0] = d_id
 page.camp_decree_requested.connect(dec_conn)
 page.main_hall_stage.handle_click(dec_c)
 var martial_slip_c: Vector2 = page.main_hall_stage.decree_slip_rect(1).get_center()
 page.main_hall_stage.handle_click(martial_slip_c)
 page.camp_decree_requested.disconnect(dec_conn)
 check(emitted_decree[0] == "martial" and not page.main_hall_stage.is_decree_rack_open(),"clicking a Hearth Decree slip emits camp_decree_requested and closes rack")
 game.render(open_slot_model.snapshot());await settle()
 page.open_drawer("visitors",true);await settle()
 check(page.recruit_pref_btn != null and page.recruit_pref_btn.visible and page.recruit_pref_caption != null,"Tea House shows compact recruit preference cycle charm with matching monochrome icon and hover caption")
 page.cycle_recruit_preference()
 check(page.recruit_preference() == "need_mat" and page.teahouse_stage.preference_filter == "need_mat","cycling Tea House recruit preference advances to need_mat and immediately spotlights matching candidates on tatami")
 var bias_model := Model.new()
 bias_model.state.camp = 12; bias_model.state.gold = 9999
 check(bias_model.refresh_lobby("warden"),"refresh_lobby with job preference succeeds cleanly")
 var warden_count := 0
 for cand in bias_model.snapshot().lobby:
  if String(cand.archetype) == "warden":
   warden_count += 1
 check(warden_count >= 2,"refresh_lobby with job preference genuinely biases refreshed batch to include >= 2 matching candidates")
 page.reset_session()
 page.open_drawer("visitors",true);await settle()
 var cand_id2 := String(page.teahouse_stage.candidates[0].id)
 page.select_candidate(cand_id2, false);await process_frame
 var cand_vid := String(open_slot_model.hero_of(cand_id2).get("visual_id", ""))
 var expected_skill := String(preload("res://scripts/models/roster/character_names.gd").profiles().get(cand_vid, {}).get("skill_name", ""))
 check(expected_skill.is_empty() or page.recruit_dossier._role_label.text.contains(expected_skill),"Recruit dossier displays hero signature skill name inline in subtitle")
 page.open_drawer("neighbors",true);await settle()
 var att_list: Array[String] = page.neighbors_panel.attention_neighbor_ids()
 if not att_list.is_empty():
  check(page.neighbor_attention_btn != null and page.neighbor_attention_btn.visible and page.neighbor_attention_caption != null,"Tea Veranda shows monochrome 寻访 quick-jump charm with live attention count caption")
  check(page.neighbors_panel.jump_next_attention() and page.neighbors_panel.dossier_open,"clicking 寻访 jumps straight to an attention neighbor and opens dossier")
 page.neighbors_panel.select_npc("innkeeper_osuzu", false);await process_frame
 check(page.neighbors_panel.dossier._keepsake_toggle_btn.visible,"Neighbor dossier exposes direct keepsake equip/unequip button once Lv.5 keepsake is owned")
 var got_ks := [""]
 var ks_conn := func(k_id: String): got_ks[0] = k_id
 page.keepsake_toggle_requested.connect(ks_conn)
 page.neighbors_panel.dossier._keepsake_toggle_btn.pressed.emit()
 page.keepsake_toggle_requested.disconnect(ks_conn)
 check(got_ks[0] == osuzu_ks_id and not osuzu_ks_id.is_empty(),"clicking neighbor dossier keepsake button emits keepsake_toggle_requested with exact keepsake ID")
 page.neighbors_panel.date_tray.open_for("innkeeper_osuzu");await process_frame
 check(page.neighbors_panel.date_tray.is_open and page.neighbors_panel.date_tray._portrait.npc_id == "innkeeper_osuzu","upgraded Date Tray mounts live NEAREST neighbor portrait beside prompt")
 page.neighbors_panel.date_tray.close_tray()
 page.neighbors_panel.wedding_ceremony.begin_wedding("innkeeper_osuzu", "营地产出 +12%");await process_frame
 check(page.neighbors_panel.wedding_ceremony.is_active and page.neighbors_panel.wedding_ceremony._portrait.npc_id == "innkeeper_osuzu","upgraded Wedding Ceremony mounts spouse portrait and Mizuhiki crest")
 page.neighbors_panel.wedding_ceremony.set_motion_enabled(false)
 check(page.neighbors_panel.wedding_ceremony._petals.is_empty(),"Wedding Ceremony clears animated petals cleanly when reduced motion is enabled")
 page.neighbors_panel.wedding_ceremony.dismiss()
 var off_r: Control = game.refs.offline_receipt
 off_r.set_reunion_context("innkeeper_osuzu", ["伴侣 铃子 守营", "施策 兴农积粟"])
 off_r.present({"seconds": 7200, "gold": 120, "wood": 40, "metals": 0, "materials": []})
 await process_frame
 check(off_r.spouse_id() == "innkeeper_osuzu" and off_r.vignette._spouse_portrait.visible and off_r.note.visible and off_r.note.text.contains("伴侣 铃子 守营"),"Offline Receipt displays welcoming spouse beside campfire and single-line bonus summary footer")
 # 1120x700 logical-canvas geometry invariants for active management page and interactive buttons
 page.open_drawer("main_hall", true); await settle()
 var page_rect: Rect2 = page.get_global_rect()
 var canvas_bounds := page_rect.grow(2.0)
 check(is_equal_approx(page_rect.size.x, 1120.0) and is_equal_approx(page_rect.size.y, 700.0),
  "1120x700 geometry invariant: camp management root matches fixed 1120x700 logical canvas (%s)" % [page_rect])
 var bad_buttons: Array[String] = []
 var stack: Array[Node] = [page]
 while not stack.is_empty():
  var cur: Node = stack.pop_back()
  for ch in cur.get_children():
   stack.append(ch)
  if cur is BaseButton and (cur as Control).is_visible_in_tree():
   var br: Rect2 = (cur as Control).get_global_rect()
   if br.size.x <= 0.0 or br.size.y <= 0.0 or not canvas_bounds.encloses(br):
    bad_buttons.append("%s:%s" % [cur.name, br])
 check(bad_buttons.is_empty(), "1120x700 geometry invariant: all visible main-hall interactive buttons fit cleanly inside canvas (%s)" % [bad_buttons])
 # 20) Batch F regressions (#53 camp shortcuts/overlays/post-recruit/store slip, #56 almanac forecast/blessing/festival birthday)
 page.open_drawer("", true); await settle()
 page.welcome_ceremony.set_motion_enabled(true)
 page.welcome_ceremony.start_ceremony(6, {}, {})
 page.welcome_ceremony.elapsed = 0.0
 page.welcome_ceremony._layout_ceremony()
 check(page.welcome_ceremony.is_active and page.welcome_ceremony._card_rect.end.y <= 700.0,
  "batch F #53: CampWelcomeCeremony card stays within 700px viewport at initial slide elapsed=0 (end.y=%.1f)" % [page.welcome_ceremony._card_rect.end.y])
 var ev53_q := InputEventKey.new(); ev53_q.keycode = KEY_Q; ev53_q.pressed = true
 var ev53_w := InputEventKey.new(); ev53_w.keycode = KEY_W; ev53_w.pressed = true
 check(page.handle_shortcut(ev53_q, game.management_window) and page.handle_shortcut(ev53_w, game.management_window) and page.active_drawer.is_empty() and page.welcome_ceremony.is_active,
  "batch F #53: shortcuts cannot bypass active CampWelcomeCeremony")
 page.open_drawer("store", true); await settle()
 check(not page.welcome_ceremony.is_active,
  "batch F #53: switching into a room dismisses active CampWelcomeCeremony instead of only hiding it")
 page._on_shelf_selected("iron"); await process_frame
 check(page.is_store_bay_slip_open(), "batch F #53: selecting iron bay opens store bay slip")
 page.open_store_focus("wood", true); await process_frame
 check(not page.is_store_bay_slip_open(),
  "batch F #53: open_store_focus while already in store dismisses stale StoreBayActionSlip")
 var sh_ids53: Array[String] = page.storehouse_neighbors.active_npc_ids()
 if not sh_ids53.is_empty():
  page.storehouse_neighbors.open_quick_menu_for(sh_ids53[0])
  check(page.storehouse_neighbors.quick_menu.is_open, "batch F #53: storehouse neighbor QuickMenu opens before room switch")
 page.open_drawer("visitors", true); await settle()
 check(not page.storehouse_neighbors.quick_menu.is_open,
  "batch F #53: switching rooms dismisses neighbor QuickMenu/DilemmaTray cleanly")
 page._show_post_recruit_bar("test_hero_53", "测试侠客"); await process_frame
 var top_bar_bottom53: float = page.room_top_bar.position.y + maxf(51.0, page.room_top_bar.size.y)
 check(page.post_recruit_bar.visible and page.post_recruit_bar.position.y >= top_bar_bottom53,
  "batch F #53: PostRecruitShortcut sits cleanly below RoomTopBar without overlap (y=%.1f >= %.1f)" % [page.post_recruit_bar.position.y, top_bar_bottom53])
 page.open_drawer("neighbors", true); await settle()
 page.neighbors_panel.select_npc("innkeeper_osuzu", false); await process_frame
 var prev_sel53: String = page.neighbors_panel.selected_npc_id
 page.neighbors_panel.date_tray.open_for("innkeeper_osuzu"); await process_frame
 var ev53_r := InputEventKey.new(); ev53_r.keycode = KEY_RIGHT; ev53_r.pressed = true
 page.handle_shortcut(ev53_r, game.management_window)
 check(page.neighbors_panel.date_tray.is_open and page.neighbors_panel.selected_npc_id == prev_sel53 and page.active_drawer == "neighbors",
  "batch F #53: Right/Left shortcuts do not step neighbors behind open DateTray")
 page.neighbors_panel.date_tray.close_tray()
 page.neighbors_panel.wedding_ceremony.begin_wedding("innkeeper_osuzu", "伴侣测试"); await process_frame
 page.handle_shortcut(ev53_r, game.management_window)
 check(page.neighbors_panel.wedding_ceremony.is_active and page.neighbors_panel.selected_npc_id == prev_sel53,
  "batch F #53: Right/Left shortcuts do not step neighbors behind active WeddingCeremony")
 page.neighbors_panel.wedding_ceremony.dismiss()

 var AlmChrome56 = preload("res://scripts/views/camp/almanac/almanac_chrome.gd")
 var AlmSheet56 = preload("res://scripts/views/camp/almanac/almanac_day_sheet.gd")
 var Typo56 = preload("res://scripts/views/shared/widgets/typography.gd")
 var fc_col_ok := true
 for w56 in ["赤霞雷暴", "雷阵雨", "太阳雨", "暴风雪"]:
  var lay56: Dictionary = AlmChrome56.ForecastDayRow.weather_column_layout(String(w56), Typo56.BODY, true, true)
  if float(lay56.prayer_x) < float(lay56.name_end_x) + 3.0 or float(lay56.moon_x) < float(lay56.prayer_x) + 15.0 or float(lay56.moon_x) + 10.0 > 252.0:
   fc_col_ok = false
 check(fc_col_ok, "batch F #56: Almanac forecast weather names stay clear of teru_bozu and moon icons")
 game._navigate("almanac"); await settle()
 var alm_p = game.pages.get("almanac")
 check(alm_p != null and alm_p.sheet_blessing_label.autowrap_mode != TextServer.AUTOWRAP_OFF,
  "batch F #56: Almanac DaySheet sheet_blessing_label wraps long climate blessing + birthday text")
 var bdot56: Vector2 = AlmSheet56.birthday_dot_position(Vector2(106.0, 92.0), {
  "day_num": 15, "is_today": true, "is_today_festival": true,
  "occasion_name": "花见", "is_key_moon": false, "prayer_active": false,
 })
 var fest_w56: float = Typo56.text_width(Typo56.DISPLAY, "花见", 15) if Typo56.DISPLAY != null else 30.0
 var fest_text_r56 := Rect2(12.0, 10.0, fest_w56, 16.0)
 check(not fest_text_r56.grow(3.6).has_point(bdot56),
  "batch F #56: today-festival birthday dot avoids overlapping festival title (dot=%s, title_rect=%s)" % [bdot56, fest_text_r56])

 # Batch G #52.3: Main hall tier preview pills sync main_hall_stage blueprint shader state
 game._navigate("camp"); await settle()
 page.open_drawer("expansion", true); await settle()
 var ProcBldg52 = preload("res://scripts/views/camp/dock/camp_buildings_procedural.gd")
 var cur_t52: int = ProcBldg52.stage_tier(maxi(1, int(page.art.level)))
 var other_t52: int = (cur_t52 + 1) if cur_t52 < 4 else 0
 var tier_btn_other: Button = page.hall_tier_bar.get_node_or_null("HallTier_%d" % other_t52) as Button
 if tier_btn_other != null and not tier_btn_other.disabled and page.main_hall_stage != null:
  tier_btn_other.pressed.emit(); await process_frame
  var bp_synced_on: bool = page.art.blueprint_active and page.main_hall_stage.is_blueprint_active()
  var tier_btn_cur: Button = page.hall_tier_bar.get_node_or_null("HallTier_%d" % cur_t52) as Button
  if tier_btn_cur != null:
   tier_btn_cur.pressed.emit(); await process_frame
  var bp_synced_off: bool = (not page.art.blueprint_active) and (not page.main_hall_stage.is_blueprint_active())
  check(bp_synced_on and bp_synced_off, "batch G #52: HallTier preview buttons sync main_hall_stage blueprint shader state")

 # Batch G #93: Max-level MainHall expedition button navigates to expedition page instead of staying on camp
 page._frontier_region_index = 2
 page.frontier_expedition_requested.emit(2); await settle()
 check(game.active_page == "expedition" and game.pages.expedition.visible,
  "batch G #93: MainHall frontier_expedition_requested switches active page to expedition")

 game.free();await process_frame
 print("CAMP_MANAGEMENT_UI: %d checks, %d failures (%s)"%[checks,failures,"native" if native else "headless"])
 quit(1 if failures else 0)
