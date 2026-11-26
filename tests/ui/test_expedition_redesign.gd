extends SceneTree
const Game=preload("res://scenes/ui/game_view.tscn")
const Model=preload("res://scripts/models/game_model.gd")
const Provider=preload("res://scripts/models/expedition_provider.gd")
const Controller=preload("res://scripts/controllers/expedition_controller.gd")
const Expedition=preload("res://scripts/models/expedition.gd")
var checks:=0
var failures:=0
func check(value: bool,message: String) -> void:
	checks+=1
	if value:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)
func _initialize() -> void:run.call_deferred()
func frame(n: int=3) -> void:
	for i in n:await process_frame
func click(window: Window,control: Control) -> void:
	if control is BaseButton and control.disabled:return
	if DisplayServer.get_name()=="headless":
		control.grab_focus()
		for down in [true,false]:
			var key:=InputEventKey.new();key.window_id=window.get_window_id();key.keycode=KEY_SPACE;key.pressed=down
			window.push_input(key)
	else:
		window.grab_focus();await create_timer(.08).timeout
		var at:=control.get_global_rect().get_center()
		window.warp_mouse(at);await create_timer(.08).timeout
		var motion:=InputEventMouseMotion.new();motion.position=at;motion.window_id=window.get_window_id();window.push_input(motion,true)
		for down in [true,false]:
			var button:=InputEventMouseButton.new();button.position=at;button.window_id=window.get_window_id();button.button_index=MOUSE_BUTTON_LEFT;button.pressed=down
			window.push_input(button,true)
	await frame()
func place_member(window: Window, source: Control, target: Control) -> void:
	if DisplayServer.get_name() == "headless":
		# Without a native mouse, exercise the keyboard path to the same slot.
		await click(window, source)
		await click(window, target)
		return
	var start := source.get_global_rect().get_center()
	var end := target.get_global_rect().get_center()
	window.grab_focus()
	window.warp_mouse(start)
	await create_timer(.1).timeout
	var event := InputEventMouseButton.new()
	event.window_id = window.get_window_id()
	event.position = start
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	window.push_input(event, true)
	var previous := start
	for at in [start + Vector2(13, 0), end, end + Vector2.ONE]:
		window.warp_mouse(at)
		await create_timer(.06).timeout
		var move := InputEventMouseMotion.new()
		move.window_id = window.get_window_id()
		move.position = at
		move.relative = at - previous
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		window.push_input(move, true)
		previous = at
		await frame(1)
	event = event.duplicate()
	event.position = previous
	event.pressed = false
	window.push_input(event, true)
	await frame()

func run() -> void:
	var previous_mouse:=DisplayServer.mouse_get_position() if DisplayServer.get_name()!="headless" else Vector2i.ZERO
	var game:=Game.instantiate();root.add_child(game)
	var model:=Model.new();model.state.camp=12;model.state.party=["knight","ranger","cleric"]
	for member in model.state.roster:member.level=10
	game.render(model.snapshot())
	var provider:=Provider.new(model);var controller:=Controller.new(game.expedition,game.floating_status)
	controller.bind_provider(provider);game._navigate("expedition")
	var page=game.expedition;var window: Window=game.management_window
	window.size=Vector2i(1600,1000);await frame(6)
	var before:=model.export_state()
	check(page.party_cards.size()==model.party_cap(),"preparation shows every available deployment slot")
	var identities:=true
	for i in page.party_entries.size():
		var entry: Dictionary=page.party_entries[i];var card=page.party_cards[i]
		identities=identities and card.member_id==model.state.party[i] and card.preview.actor.sprite_frames!=null and card.preview.is_visible_in_tree() and card.caption.text==entry.name and card.status.text=="Lv.10"
	check(identities,"cards use the actual member identities, portrait art and levels")
	check(page.map_view.locations.size()==Expedition.total_stages() and page.map_view.scrolling_route and page.map_view.global_position == page.dashboard.global_position,"route presents the complete catalogue as a pannable scroll")
	var selected: Array=[];page.stage_location_requested.connect(func(id):selected.append(id))
	await click(window,page.map_view.markers[1])
	check(selected.is_empty() and provider.stage_index<0,"locked destinations cannot emit a selection or start combat")
	await click(window,page.map_view.markers[0])
	check(provider.stage_index==0 and not provider.run.active() and not page.start_button.disabled,"selecting an open route only prepares the destination")
	check(page.stage_name.text==Expedition.stage_name_at(0) and page.stage_seal.text.contains(str(Expedition.map_of(0).name)),"destination details show the actual stage and battlefield")
	var reward_host: Node = page.reward_label.get_parent()
	var reward: Dictionary=Expedition.reward_for(0,true)
	check(page.reward_label.text.contains(str(int(reward.gold))) and page.reward_label.text.contains(str(int(reward.wood))),"displayed first-clear rewards use the existing reward table")
	window.size = Vector2i(1920, 1080)
	await frame(6)
	check(page.preparation_row.visible and page.map_view.size.x >= page.dashboard.size.x - 4, "wide preparation gives the map the full content width above the existing party controls")
	window.size = Vector2i(1120, 700)
	await frame(6)
	check(page.reward_label.is_visible_in_tree() and window.get_visible_rect().encloses(page.reward_label.get_global_rect()), "compact preparation keeps actual rewards beside the reachable departure action")
	window.size = Vector2i(1920, 1080)
	await frame(6)
	check(page.reward_label.get_parent() == reward_host and page.reward_label.text.contains(str(int(reward.gold))), "resizing keeps the live reward in the same stage details")
	page.set_motion_enabled(false)
	var clock: float=page.map_view._clock;page.map_view._process(.3)
	check(page.map_view._clock==clock and page.party_cards[0].art_material.get_shader_parameter("motion_enabled")==0.0,"reduced motion freezes map mist and card motion together")
	page.set_motion_enabled(true)
	var starts: Array=[];page.start_requested.connect(func():starts.append(true))
	page.start_button.pressed.emit();page.start_button.pressed.emit()
	check(page.loading_overlay.visible and not provider.run.active() and starts.is_empty(),"departure waits for resource readiness instead of starting behind a loading screen")
	page.loading_cancel.pressed.emit();await create_timer(.25).timeout
	check(starts.is_empty() and not page._departing and not page.loading_overlay.visible and not page.start_button.disabled,"cancelling loading restores preparation and never emits start")
	check(model.export_state()==before,"selection and cancelled loading cannot change saved gameplay state")
	page.start_button.pressed.emit();game._navigate("roster");await create_timer(.25).timeout
	check(starts.is_empty() and not page._departing,"leaving preparation cancels any pending departure")
	game._navigate("expedition");provider.request_stage(Expedition.stage_id_at(0));await frame()
	page.start_button.pressed.emit();page.start_button.pressed.emit()
	var guard:=0
	while not provider.run.active() and guard<600:
		await process_frame;guard+=1
	check(starts.size()==1 and provider.run.active() and page.battle_running,"restarting after cancellation loads resources and dispatches exactly one real battle")
	var rendered: Array=provider.run.snapshot().units.filter(func(unit):return str(unit.team)=="red")
	var matching: bool=rendered.size()==page.party_entries.size()
	for i in rendered.size():matching=matching and str(rendered[i].visual)==str(page.party_entries[i].visual)
	check(matching,"loaded actors keep the exact identities shown on the departure cards")
	check(not page.dashboard.visible and page.battle_layer.size.y>=page.arena_host.size.y-1,"combat replaces the entire dashboard, not just the map column")
	provider.abort_run();await frame()
	check(page.dashboard.visible and not page.battle_layer.visible and page.party_cards.size()==model.party_cap(),"returning from combat restores the selected route and party cards")
	var card_id: String=page.party_cards[0].member_id
	page.party_cards[0].pressed.emit()
	check(game.active_page=="roster" and game.selected_hero==card_id,"clicking a party card opens that member's existing roster details")
	game._navigate("expedition");window.size=Vector2i(1120,700);await frame(6)
	var start_rect: Rect2=page.start_button.get_global_rect()
	check(window.get_visible_rect().encloses(start_rect),"minimum-size preparation keeps the departure action in reach")
	check(window.get_visible_rect().encloses(page.preparation_row.get_global_rect()),"compact preparation avoids horizontal scrolling")
	var remapped:=Model.new()
	remapped.state.slots.knight={"archetype":"mage","name":"同行法师"}
	for member in remapped.state.roster:
		if member.id=="knight":member.archetype="mage"
	var probe:=Expedition.new();probe.begin(0,["knight","ranger","cleric"],remapped.state.roster,7)
	var actor: Dictionary=probe.snapshot().units.filter(func(unit):return str(unit.id)=="p0")[0]
	check(str(actor.visual)==str(remapped.hero_of("knight").visual_id),"randomized slot roles preserve the same portrait identity upon departure")
	# Exercise Godot picking and drag forwarding with a full two-slot starter party.
	var starter := Model.new()
	game.action_requested.connect(func(action, id):
		starter.execute(action, id)
		game.render(starter.snapshot()))
	game.render(starter.snapshot())
	window.size = Vector2i(1600, 1000)
	await frame(5)
	await click(window, page.team_button)
	var shelf = page.formation
	check(shelf.visible and shelf.grid.get_child_count() == starter.state.roster.size(), "formation displays every owned portrait on the map")
	check(shelf.get_global_rect().end.y <= page.team_button.global_position.y and window.get_visible_rect().encloses(shelf.get_global_rect()), "formation opens above the button and leaves the slots uncovered")
	var reserve = shelf.grid.get_child(2)
	check(reserve.cover.size == page.party_cards[0].cover.size and reserve.caption.is_visible_in_tree() and reserve.caption.text == starter.hero_of(reserve.member_id).name and reserve.caption.position.y >= reserve.cover.get_rect().end.y, "picker names appear below a slot-sized cover")
	check(reserve.status.is_visible_in_tree() and reserve.status.get_rect().has_point(reserve.cover.position) and reserve.status.text == "%d级" % starter.member_by_id(reserve.member_id).level, "actual member level overlays the upper-left of the cover")
	await place_member(window, reserve, page.party_cards[0])
	check(starter.state.party == ["cleric", "ranger"] and page.party_cards[0].member_id == "cleric", "dragging onto a full lineup replaces just the target slot")
	await place_member(window, reserve, page.party_cards[1])
	check(starter.state.party == ["ranger", "cleric"], "dragging a deployed portrait swaps its position without duplicating it")
	var costly := starter.member_by_id("knight")
	var original_talent: Dictionary = costly.talent
	costly.talent = {"hp": 2.0, "atk": 2.0, "spd": 2.0}
	check(not starter.execute("party_slot", "knight@1").ok and starter.state.party == ["ranger", "cleric"], "an over-budget replacement preserves both original slots")
	costly.talent = original_talent
	starter.state.camp = 4
	game.render(starter.snapshot())
	window.size = Vector2i(1120, 700)
	await frame(5)
	check(shelf.visible and window.get_visible_rect().encloses(shelf.get_global_rect()) and page.party_cards[2].is_visible_in_tree(), "minimum window keeps the open shelf and its empty drop target reachable")
	await place_member(window, shelf.grid.get_child(0), page.party_cards[2])
	check(starter.state.party == ["ranger", "cleric", "knight"] and not provider.run.active(), "dropping on an empty slot deploys immediately without starting combat")
	var unchanged: Array = starter.state.party.duplicate()
	check(not starter.execute("party_slot", "mage@0").ok and not starter.execute("party_slot", "knight@9").ok and starter.state.party == unchanged, "unowned characters and locked slots cannot alter the party")
	starter.state.camp = 12
	for id in ["mage", "rogue", "warden"]:
		var member: Dictionary = starter.state.roster[0].duplicate(true)
		member.id = id
		member.archetype = id
		starter.state.roster.append(member)
	game.render(starter.snapshot())
	await frame(5)
	var last_card: Control = shelf.grid.get_child(-1)
	check(shelf.grid.get_child_count() == 6 and last_card.position.y == shelf.grid.get_child(0).position.y and window.get_visible_rect().encloses(last_card.get_global_rect()), "all six owned portraits fit on a single row in the minimum window")
	check(last_card.cover.size == page.party_cards[0].cover.size and Rect2(Vector2.ZERO, last_card.size).encloses(last_card.caption.get_rect()), "compact picker portraits resize with the deployment slots")
	check(page.chapter_bar.visible and not page.chapter_label.text.is_empty(), "chapter plaque displays live region name and clear progress")
	await click(window, page.frontier_button)
	check(not page.map_view.frontier_id().is_empty(), "frontier jump button centers the active frontier destination")
	var right_click := InputEventMouseButton.new()
	right_click.window_id = window.get_window_id()
	right_click.button_index = MOUSE_BUTTON_RIGHT
	right_click.pressed = true
	right_click.position = page.party_cards[0].global_position + page.party_cards[0].size * 0.5
	window.push_input(right_click, true)
	await frame(3)
	check(not starter.state.party.has("ranger"), "right-clicking a deployment slot removes that hero from the party")
	if DisplayServer.get_name() != "headless" and not page.party_cards[0].member_id.is_empty():
		var dragged_out_id: String = page.party_cards[0].member_id
		var drag_from: Vector2 = page.party_cards[0].get_global_rect().get_center()
		var blank_drop: Vector2 = page.map_view.get_global_rect().get_center()
		window.grab_focus()
		window.warp_mouse(drag_from)
		await create_timer(.08).timeout
		var press_ev := InputEventMouseButton.new()
		press_ev.window_id = window.get_window_id()
		press_ev.position = drag_from
		press_ev.button_index = MOUSE_BUTTON_LEFT
		press_ev.pressed = true
		window.push_input(press_ev, true)
		var prev_pos := drag_from
		for pt in [drag_from + Vector2(0, -18), blank_drop]:
			window.warp_mouse(pt)
			await create_timer(.06).timeout
			var mv := InputEventMouseMotion.new()
			mv.window_id = window.get_window_id()
			mv.position = pt
			mv.relative = pt - prev_pos
			mv.button_mask = MOUSE_BUTTON_MASK_LEFT
			window.push_input(mv, true)
			prev_pos = pt
			await frame(1)
		var rel_ev := press_ev.duplicate() as InputEventMouseButton
		rel_ev.position = blank_drop
		rel_ev.pressed = false
		window.push_input(rel_ev, true)
		await frame(3)
		check(not starter.state.party.has(dragged_out_id), "dragging a deployed slot out into blank space removes that hero from the party")
	var locked_entry: Dictionary = page.map_view.locations[2]
	page.map_view.locked_preview_requested.emit(locked_entry)
	await frame(2)
	check(page.stage_name.text.contains("未解锁") and page.start_button.disabled and page.enemy_strip.visible, "locked preview inspects enemy silhouette and unlock reason without enabling departure")
	page.preview_exit_button.pressed.emit()
	await frame(2)
	controller.unbind_provider();game.free();await process_frame
	if DisplayServer.get_name()!="headless":DisplayServer.warp_mouse(previous_mouse)
	print("RESULT: %d checks, %d failures"%[checks,failures]);quit(1 if failures else 0)
