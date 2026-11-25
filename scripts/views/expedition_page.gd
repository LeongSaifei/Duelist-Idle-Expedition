extends VBoxContainer
## Preparation sends formation and departure requests to the gameplay modules.
const Bindings=preload("res://scripts/views/scene_bindings.gd")
const BattleLayer=preload("res://scripts/views/expedition_battle_layer.gd")
const TeamTabs=preload("res://scripts/views/expedition_team_tabs.gd")
const Data=preload("res://scripts/models/game_data.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
const Formation = preload("res://scripts/views/expedition_formation.gd")
class DeploymentCard extends Formation.Portrait:
	var shelf: PanelContainer
	signal member_dropped(id: String)
	func _get_drag_data(_position: Vector2) -> Variant:
		return null
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if disabled or not shelf.is_visible_in_tree() or not data is Dictionary:
			return false
		return data.get("kind") == "roster_member" and data.get("source") == "roster"
	func _drop_data(at: Vector2, data: Variant) -> void:
		if _can_drop_data(at, data):
			member_dropped.emit(str(data.id))
# Map scenery uses layers 0–5, including the foreground canopy and leaves.
const MAP_OVERLAY_Z := 6
const Library=preload("res://scripts/views/character_library.gd")
signal stage_selection_requested
signal team_selection_requested
signal party_member_requested(id: String)
signal start_requested
signal expand_requested
signal party_slot_requested(id: String, slot: int, team: int)
signal stage_location_requested(id: String)
signal abort_requested
signal settle_action_requested(action: String)
## 底部切了队伍。控制器据此把浮窗/摘要换成那一队。
signal team_selected(team: int)
var team_button: Button
var start_button: Button
var stage_summary: Label
var team_summary: Label
var status: Label
var full_view: VBoxContainer
var compact_view: VBoxContainer
var map_view: Control
var preparation_row: BoxContainer
var arena_host: Control
var dashboard: VBoxContainer
var party_panel: HBoxContainer
var stage_seal: Label
var stage_name: Label
var reward_label: RichTextLabel
var party_count: Label
var party_grid: GridContainer
var party_empty: Label
var provider_available:=false
var selection_valid:=false
var battle_layer: Control
## 底部选中的队伍（编队、选关、出征都作用于它）。
var selected_team:=0
## 正在看哪一队：-1 = 看地图。出征**不会**改这个值 —— 玩家点了「出征」之后
## 仍然站在地图上，只是顶部多出一个该队的战斗标签。
var viewing_team:=-1
## 每一队的最后一帧战斗快照 / 地图 / 摘要。切标签时按队取，不重算。
var team_snaps:={}
var team_maps:={}
var team_prep:={}
var team_tabs: Control
var team_picker: BoxContainer
var team_cards: Array[Button]=[]
var maintenance_banner: PanelContainer
var maintenance_mode:=false
var battle_running:=false
var party_entries: Array=[]
var party_cards: Array[Button]=[]
var _party_signature:=""
## 最近一次来自模型快照的编队投影。切队伍时用它重画，不必再等一次模型推送。
var _projection: Dictionary={}
var _selected_details: Dictionary={}
var formation := Formation.new()
var _motion_enabled:=true
var _departing:=false
var _departure_token:=0
var loading_overlay: ColorRect
var loading_title: Label
var loading_status: Label
var loading_progress: ProgressBar
var loading_cancel: Button
var _library:=Library.new(true)

func _ready() -> void:
	var nodes:=Bindings.collect(self,"expedition_ref")
	for key in nodes:set(key,nodes[key])
	map_view.location_requested.connect(func(id):stage_location_requested.emit(id))
	team_button.pressed.connect(_toggle_formation)
	start_button.pressed.connect(_request_start)
	compact_view.get_node("Button").pressed.connect(func():expand_requested.emit())
	_skin();_build_maintenance();_build_battle_layer();_build_tabs();_build_team_picker()
	formation.z_index = MAP_OVERLAY_Z + 1
	arena_host.add_child(formation)
	_build_loading()
	resized.connect(_arrange);visibility_changed.connect(_cancel_if_hidden)
	get_window().visibility_changed.connect(_cancel_if_hidden)
	_arrange();_refresh_buttons()

func _paper(color: String,padding: int=12) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new();box.bg_color=Color(color)
	box.border_color=Color("c5b79b");box.set_border_width_all(1);box.set_corner_radius_all(4)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:box.set_content_margin(side,padding)
	return box
func _skin() -> void:
	for label in [stage_seal, party_count, status]:
		label.add_theme_color_override("font_color", UI.MUTED)
	reward_label.add_theme_color_override("default_color", UI.MUTED)
	UI.Typography.apply(stage_name, &"section")
	UI.button_icon(start_button, "start", 18)
	team_button.theme_type_variation = "UtilityButton"
	team_button.toggle_mode = true
	team_button.tooltip_text = "调整编队"
	party_count.tooltip_text = "当前出战人数 / 出战上限"
	preparation_row.get_parent().z_index = MAP_OVERLAY_Z

func _build_battle_layer() -> void:
	battle_layer=BattleLayer.new();battle_layer.visible=false;arena_host.add_child(battle_layer)
	battle_layer.abort_requested.connect(func():abort_requested.emit())
	battle_layer.settle_action.connect(func(action):settle_action_requested.emit(action))

## 顶部标签行：固定在战场/地图上方，切的是"看哪一队"，不改任何运行态。
func _build_tabs() -> void:
	team_tabs=TeamTabs.new();team_tabs.name="TeamTabs"
	full_view.add_child(team_tabs)
	full_view.move_child(team_tabs, arena_host.get_index())
	team_tabs.view_requested.connect(_on_tab_viewed)

## 底部选队：编队、选关、出征都作用于这里选中的那一队。
func _build_team_picker() -> void:
	team_picker=HBoxContainer.new()
	team_picker.add_theme_constant_override("separation",4)
	var footer: Node = preparation_row.get_parent()
	dashboard.add_child(team_picker)
	dashboard.move_child(team_picker, footer.get_index())
	var group:=ButtonGroup.new()
	for i in Data.EXPEDITION_TEAMS:
		var button:=Button.new()
		button.toggle_mode=true;button.button_group=group
		button.theme_type_variation=&"TabButton"
		button.custom_minimum_size=Vector2(0,24)
		button.focus_mode=Control.FOCUS_NONE
		button.text="一队" if i==0 else "二队"
		button.pressed.connect(_on_team_card_pressed.bind(i))
		team_picker.add_child(button)
		team_cards.append(button)
	_on_team_card_pressed(0)

func _on_team_card_pressed(index: int) -> void:
	_set_selected_team(index, true)

func _on_tab_viewed(index: int) -> void:
	# 点了一个已经没有战场的队（比如刚结算完返回地图）：退回地图，不要显示空战场。
	viewing_team = index if index < 0 or team_snaps.has(index) else -1
	if viewing_team >= 0:
		_set_selected_team(viewing_team, false)
	_refresh_tabs()
	_render_view()
	# 主动点开一支有战报的队伍 = 玩家就是要看那份战报，焦点直接给它主操作。
	if viewing_team >= 0:
		battle_layer.call_deferred("focus_settlement")

func _set_selected_team(index: int, announce: bool) -> void:
	selected_team=clampi(index,0,Data.EXPEDITION_TEAMS-1)
	if selected_team < team_cards.size():
		team_cards[selected_team].set_pressed_no_signal(true)
	if not _projection.is_empty():
		_party_signature=""
		present_party(_projection)
	_render_map();_render_preparation();_refresh_tabs()
	if announce: team_selected.emit(selected_team)

## 标签内容全部从"这一队有没有战场"推出来，不另存一套状态：
## 有快照 = 有标签；快照里有结算 = 显示战报与倒计时。
func _refresh_tabs() -> void:
	if team_tabs==null: return
	var keep: Array=[-1]
	team_tabs.set_tab(-1,"地图",false,"回到地图，选择关卡")
	for team_index in team_snaps.keys():
		var snap: Dictionary = team_snaps[team_index]
		var settlement: Dictionary = snap.get("settlement", {})
		var label: String = "一队" if team_index==0 else "二队"
		var tip := label
		if settlement.is_empty():
			label += " · " + str(snap.get("stage_name","作战中"))
			tip = str(snap.get("stage_name","")) + " · 作战中"
		else:
			var left := int(settlement.get("countdown",0))
			label += " · 战报" + ("" if left<=0 else " %ds"%left)
			tip = str(settlement.get("reason",""))
		team_tabs.set_tab(team_index,label,viewing_team!=team_index and not settlement.is_empty(),tip)
		keep.append(team_index)
	team_tabs.drop_extra(keep)
	team_tabs.select(viewing_team)
func _arrange() -> void:
	if dashboard == null or not is_inside_tree(): return
	var compact := size.y < 400 or size.x < 800
	var portrait_size := Vector2(32, 38) if compact else Vector2(43, 54)
	formation.set_portrait_size(portrait_size)
	party_grid.columns = maxi(1, party_cards.size())
	for card in party_cards:
		card.custom_minimum_size = portrait_size
	preparation_row.add_theme_constant_override("separation", 9 if compact else 16)
	map_view.custom_minimum_size.y = 96 if compact else 160

func set_map(texture: Texture2D,locations: Array,selected_id:="",team_index:=0) -> void:
	team_maps[team_index] = {"texture": texture, "locations": locations, "selected_id": selected_id}
	# 不是当前选中的队伍就先存着：底下切回来的时候直接渲染，不用再问一次 provider。
	if team_index != selected_team: return
	_render_map()

func _render_map() -> void:
	var data: Dictionary = team_maps.get(selected_team, {})
	var locations: Array = data.get("locations", [])
	var selected_id := str(data.get("selected_id", ""))
	var previous:=str(_selected_details.get("id",""))
	map_view.set_map(data.get("texture"),locations,selected_id)
	_selected_details={}
	for entry in locations:
		if str(entry.get("id", "")) == selected_id:
			_selected_details = entry.duplicate(true)
			break
	if _departing and previous != str(_selected_details.get("id", "")): _cancel_departure()
	_show_stage()
func _show_stage() -> void:
	var entry := _selected_details
	stage_name.text = str(entry.get("label", "选择关卡"))
	stage_seal.visible = not entry.is_empty()
	var reward: Dictionary = entry.get("reward", {})
	reward_label.visible = not reward.is_empty()
	if entry.is_empty():
		stage_seal.text = ""
		stage_seal.tooltip_text = ""
		reward_label.set_value("")
		start_button.text = "启程"
		return
	var terrain := str(entry.get("terrain_name", ""))
	stage_seal.text = "%d 波" % int(entry.get("waves", 1))
	if not terrain.is_empty(): stage_seal.text += " · " + terrain
	stage_seal.tooltip_text = "\n".join(PackedStringArray([str(entry.get("description", "")), terrain])).strip_edges()
	var cleared := bool(entry.get("cleared", false))
	if not reward.is_empty():
		var amounts := {"gold": int(reward.get("gold", 0)), "wood": int(reward.get("wood", 0))}
		if int(reward.get("metals", 0)) > 0: amounts.metals = int(reward.metals)
		reward_label.set_amounts(amounts, "奖励  ")
		reward_label.tooltip_text = "重复挑战奖励" if cleared else "首次通关奖励"
	start_button.text = "再战" if cleared else "出征"

func _toggle_formation() -> void:
	if formation.visible:
		close_formation()
	elif not team_button.disabled:
		formation.open(team_button, party_grid)
		team_button.set_pressed_no_signal(true)

func close_formation() -> void:
	if formation.visible:
		formation.close()
		team_button.set_pressed_no_signal(false)

func _input(event: InputEvent) -> void:
	if not formation.visible or not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var at: Vector2 = event.position
		if not formation.get_global_rect().has_point(at) and not party_panel.get_global_rect().has_point(at):
			close_formation()

func _slot_pressed(slot: int) -> void:
	if formation.visible:
		if not formation.selected_id.is_empty():
			party_slot_requested.emit(formation.selected_id, slot, selected_team)
	elif slot < party_entries.size():
		party_member_requested.emit(party_entries[slot].id)
	else:
		_toggle_formation()

func present_party(projection: Dictionary) -> void:
	_projection = projection
	var owned: Array = []
	var by_id := {}
	for id in projection.get("members", {}):
		var data: Dictionary = projection.members[id]
		if not data.get("owned", false): continue
		var hero: Dictionary = data.hero
		var entry := {"id": id, "name": hero.name, "job": hero.job,
			"visual": str(hero.get("visual_id", "")), "level": int(data.member.get("level", 1))}
		owned.append(entry)
		by_id[id] = entry
	# 编队网格显示的是**选中那一队**的成员，不是"全部出战成员"。
	var teams: Array = projection.get("teams", [])
	var row: Dictionary = teams[selected_team] if selected_team < teams.size() else {}
	var deployed: Array = row.get("ids", projection.get("party", []))
	var limit := int(row.get("cap", projection.get("party_limit", deployed.size())))
	var signature := JSON.stringify([owned, deployed, limit, selected_team])
	if signature == _party_signature: return
	_party_signature = signature
	var entries: Array = []
	for id in deployed:
		if by_id.has(id): entries.append(by_id[id])
	if _departing and party_entries != entries: _cancel_departure()
	party_entries = entries
	formation.present(owned, deployed)
	while party_cards.size() > limit:
		party_cards.pop_back().free()
	while party_cards.size() < limit:
		var card := DeploymentCard.new()
		card.toggle_mode = false
		card.set_meta("ui_allow_caption_trim", true)
		var slot := party_cards.size()
		card.pressed.connect(_slot_pressed.bind(slot))
		card.shelf = formation
		card.member_dropped.connect(func(id): party_slot_requested.emit(id, slot, selected_team))
		party_grid.add_child(card)
		party_cards.append(card)
		card.set_motion_enabled(_motion_enabled)
	for i in limit:
		var card = party_cards[i]
		var entry: Dictionary = entries[i] if i < entries.size() else {}
		card.member_id = str(entry.get("id", ""))
		card.cover.texture = null
		card.preview.hide()
		card.caption.text = str(entry.get("name", "＋"))
		card.status.text = ""
		card.tooltip_text = "空出征位 · 拖入角色"
		if not entry.is_empty():
			card.set_cover(entry.visual)
			card.status.text = "Lv.%d" % entry.level
			card.tooltip_text = "%s · %s · Lv.%d" % [entry.name, entry.job, entry.level]
		card._arrange()
	party_count.text = "%d / %d" % [entries.size(), limit]
	party_empty.visible = owned.is_empty()
	party_grid.visible = limit > 0
	_arrange()
	_refresh_buttons()

func set_battle(snapshot: Dictionary, team_index := 0) -> void:
	if battle_layer==null:return
	# 空的快照 = 这一队回地图了（撤退 / 结算后返回），标签跟着消失。
	if snapshot.is_empty():
		team_snaps.erase(team_index)
	else:
		team_snaps[team_index] = snapshot
	_refresh_tabs()
	if viewing_team >= 0 and not team_snaps.has(viewing_team):
		viewing_team = -1
	_render_view()


## 按"正在看哪一队"决定战场层显示什么。**出征不经过这里**：
## 开战只是让 team_snaps 多一条，viewing_team 不动，所以玩家仍然站在地图上。
func _render_view() -> void:
	var snapshot: Dictionary = team_snaps.get(viewing_team, {}) if viewing_team >= 0 else {}
	battle_running = not snapshot.is_empty()
	if battle_running: _cancel_departure()
	battle_layer.set_snapshot(snapshot)
	if battle_running:
		map_view.hide()
	else:
		map_view.visible = not (maintenance_mode and not provider_available)
	_refresh_maintenance_layout()
func _build_maintenance() -> void:
	maintenance_banner=PanelContainer.new();maintenance_banner.visible=false
	maintenance_banner.add_theme_stylebox_override("panel",UI.ornament("fdf3e2","c9a25e",10))
	full_view.add_child(maintenance_banner);full_view.move_child(maintenance_banner,0)
	var column:=VBoxContainer.new();maintenance_banner.add_child(column)
	var title:=Label.new();title.text="远征暂未开放";title.add_theme_font_size_override("font_size",17);column.add_child(title)
	var body:=Label.new();body.text="关卡暂未开放，可先前往居所管理旅团。";body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(body)
func set_maintenance(enabled: bool) -> void:
	maintenance_mode=enabled;maintenance_banner.visible=enabled
	_refresh_maintenance_layout()
	if enabled and not provider_available:
		status.text="远征暂未开放。";map_view.hide()
	elif not enabled:map_view.visible=not battle_running
func _refresh_maintenance_layout() -> void:
	var unavailable:=maintenance_mode and not provider_available
	status.visible=not unavailable and not battle_running and not selection_valid and not _selected_details.is_empty()
	dashboard.visible=not battle_running and not unavailable
	if battle_running or unavailable: close_formation()
	arena_host.custom_minimum_size.y=56 if unavailable else 96
	_arrange()
func set_provider_available(value: bool, _team_index := 0) -> void:
	provider_available=value
	if not value:
		close_formation()
		_cancel_departure()
		team_maps.clear();team_prep.clear();team_snaps.clear()
		selected_team=0;viewing_team=-1
		_render_map();_render_view();reset_preparation()
	map_view.set_available(value);_refresh_tabs();_refresh_maintenance_layout();_refresh_buttons()
func set_preparation(stage_text: String,team_text: String,valid: bool,reason: String,team_index:=0) -> void:
	team_prep[team_index]={"stage":stage_text,"team":team_text,"valid":valid,"reason":reason}
	# 摘要只显示选中的那一队；另一队的更新先存着，切过去时立刻是对的。
	if team_index != selected_team: return
	_render_preparation()

func _render_preparation() -> void:
	var data: Dictionary = team_prep.get(selected_team, {
		"stage":"尚未选择关卡","team":"尚未选择队伍","valid":false,
		"reason":"请选择关卡和队伍。" if provider_available else "远征功能暂未开放。"})
	stage_summary.text=str(data.stage);team_summary.text=str(data.team)
	selection_valid=bool(data.valid);status.text=str(data.reason)
	stage_name.tooltip_text = str(data.stage) + "\n" + str(data.team)
	status.visible = not selection_valid and dashboard.visible and not _selected_details.is_empty()
	if not selection_valid and _departing:_cancel_departure()
	_refresh_buttons()

func reset_preparation() -> void:
	close_formation()
	_cancel_departure()
	team_prep.clear()
	_render_preparation()
func set_compact(value: bool) -> void:
	full_view.visible=not value;compact_view.visible=value
func set_motion_enabled(value: bool) -> void:
	_motion_enabled=value
	formation.set_motion_enabled(value)
	if map_view!=null:map_view.set_motion_enabled(value)
	for card in party_cards:card.set_motion_enabled(value)
	if is_instance_valid(battle_layer):battle_layer.set_motion_enabled(value)
func _refresh_buttons() -> void:
	team_button.disabled=not provider_available or _departing
	start_button.disabled=not provider_available or not selection_valid or _departing
	start_button.tooltip_text=status.text if start_button.disabled else "整备场景与同行者，进入选定战场"
	for card in party_cards:card.disabled=not provider_available or _departing

func _build_loading() -> void:
	loading_overlay=ColorRect.new();loading_overlay.color=Color(.91,.87,.77,.93);loading_overlay.z_index=MAP_OVERLAY_Z+2
	arena_host.add_child(loading_overlay);loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new();loading_overlay.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel:=PanelContainer.new();panel.custom_minimum_size=Vector2(280,0);panel.add_theme_stylebox_override("panel",_paper("eee4ce",20));center.add_child(panel)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",12);panel.add_child(column)
	loading_title=Label.new();loading_title.text="整备行装";loading_title.add_theme_font_size_override("font_size",20);column.add_child(loading_title)
	loading_status=Label.new();loading_status.add_theme_font_size_override("font_size",12);column.add_child(loading_status)
	loading_progress=ProgressBar.new();loading_progress.show_percentage=false;loading_progress.custom_minimum_size.y=4;column.add_child(loading_progress)
	loading_cancel=Button.new();loading_cancel.text="返回整备";loading_cancel.pressed.connect(_cancel_departure);column.add_child(loading_cancel)
	loading_overlay.hide()
func _cancel_if_hidden() -> void:
	if not is_visible_in_tree() or not get_window().visible:
		close_formation()
		if _departing: _cancel_departure()
func _cancel_departure() -> void:
	_departure_token+=1;_departing=false
	if is_instance_valid(loading_overlay):loading_overlay.hide()
	if is_instance_valid(start_button):_refresh_buttons()
func _show_loading_error(message: String) -> void:
	_cancel_departure()
	status.text = message
	status.show()
	start_button.tooltip_text = message

func _request_start() -> void:
	if not provider_available or not selection_valid or _departing:return
	close_formation()
	# Providers without detailed art projections retain their synchronous request contract.
	if _selected_details.is_empty() or not _selected_details.has("enemy_visuals"):
		selection_valid=false;_refresh_buttons();start_requested.emit();return
	_departing=true;_departure_token+=1
	var token:=_departure_token
	var began:=Time.get_ticks_msec()
	loading_overlay.show();loading_title.text="启程 · "+str(_selected_details.get("label",""))
	loading_status.text="整备同行者与战场";loading_progress.value=0;_refresh_buttons()
	var paths: Array[String]=[]
	var assets: Dictionary=battle_layer.battle_view._art._assets
	for id in ["ground/cedar_00","river/river_255_0","banks/flat_pebble","bridges/horizontal","environment/washi_sky","environment/ukiyoe_clouds","perimeter/gate","perimeter/shrine_precinct","props/stone_lantern","props/war_banner"]:
		var path: String="res://"+str(assets.get(id,{}).get("atlas",""))
		if ResourceLoader.exists(path) and not paths.has(path):paths.append(path)
	var visuals: Array=[]
	for entry in party_entries:visuals.append(entry.visual)
	visuals.append_array(_selected_details.get("enemy_visuals",[]))
	for visual in visuals:
		var resource: String=_library.entries.get(visual,{}).get("resource","")
		if not resource.is_empty() and not paths.has(resource):paths.append(resource)
	var retained: Array[Resource]=[]
	await get_tree().process_frame
	for i in paths.size():
		if token!=_departure_token:return
		var path:=paths[i]
		if not ResourceLoader.exists(path):continue
		var progress: Array=[]
		var state:=ResourceLoader.load_threaded_get_status(path,progress)
		if state==ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			var error:=ResourceLoader.load_threaded_request(path)
			if error!=OK:
				_show_loading_error("场景暂未准备好，请重试。");return
			state=ResourceLoader.load_threaded_get_status(path,progress)
		while state==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if token!=_departure_token:return
			loading_progress.value=(i+(float(progress[0]) if not progress.is_empty() else 0.0))/paths.size()*100.0
			await get_tree().process_frame
			state=ResourceLoader.load_threaded_get_status(path,progress)
		if state!=ResourceLoader.THREAD_LOAD_LOADED:
			_show_loading_error("场景资源加载失败，可返回整备后重试。");return
		retained.append(ResourceLoader.load_threaded_get(path))
		loading_status.text="行装准备 %d / %d"%[i+1,paths.size()];loading_progress.value=float(i+1)/paths.size()*100.0
		await get_tree().process_frame
	while Time.get_ticks_msec()-began<200:
		if token!=_departure_token:return
		await get_tree().process_frame
	if token!=_departure_token or not selection_valid:return
	_departing=false;loading_overlay.hide();selection_valid=false;_refresh_buttons()
	start_requested.emit()
