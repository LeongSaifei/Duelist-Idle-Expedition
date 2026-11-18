extends VBoxContainer
## Preparation is a read-only projection. The module still owns validation and combat.
const Bindings=preload("res://scripts/views/scene_bindings.gd")
const BattleLayer=preload("res://scripts/views/expedition_battle_layer.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
class DeploymentCard extends "res://scripts/views/character_card.gd":
	func _get_drag_data(_position: Vector2) -> Variant:return null
	func _arrange() -> void:
		super._arrange()
		cover.position = Vector2(6, 5)
		cover.size = Vector2(30, 40)
		caption.hide()
		status.hide()
		level_badge.hide()
const Library=preload("res://scripts/views/character_library.gd")
signal stage_selection_requested
signal team_selection_requested
signal party_member_requested(id: String)
signal start_requested
signal expand_requested
signal codex_requested
signal stage_location_requested(id: String)
signal abort_requested
signal settle_action_requested(action: String)
var stage_button: Button
var team_button: Button
var start_button: Button
var stage_summary: Label
var team_summary: Label
var status: Label
var full_view: VBoxContainer
var compact_view: VBoxContainer
var map_view: Control
var codex_button: Button
var preparation_row: BoxContainer
var arena_host: Control
var dashboard: ScrollContainer
var dashboard_row: BoxContainer
var map_panel: PanelContainer
var stage_panel: PanelContainer
var party_panel: PanelContainer
var region_title: Label
var route_progress: Label
var stage_seal: Label
var stage_name: Label
var stage_description: Label
var reward_label: RichTextLabel
var party_count: Label
var party_grid: GridContainer
var party_empty: Label
var provider_available:=false
var selection_valid:=false
var battle_layer: Control
var maintenance_banner: PanelContainer
var maintenance_mode:=false
var battle_running:=false
var party_entries: Array=[]
var party_cards: Array[Button]=[]
var _party_signature:=""
var _selected_details: Dictionary={}
var _compact_footer: PanelContainer
var _footer_row: HBoxContainer
var _footer_label: Label
var _footer_info: VBoxContainer
var _footer_team: Button
var _arranging:=false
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
	map_view.chapter_changed.connect(func(chapter):region_title.text = chapter)
	codex_button.pressed.connect(func():codex_requested.emit())
	stage_button.pressed.connect(func():stage_selection_requested.emit())
	team_button.pressed.connect(func():team_selection_requested.emit())
	start_button.pressed.connect(_request_start)
	compact_view.get_node("Button").pressed.connect(func():expand_requested.emit())
	_skin();_build_maintenance();_build_battle_layer();_build_compact_footer();_build_loading()
	resized.connect(_arrange);visibility_changed.connect(_cancel_if_hidden)
	get_window().visibility_changed.connect(_cancel_if_hidden)
	_arrange();_refresh_buttons()

func _paper(color: String,padding: int=12) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new();box.bg_color=Color(color)
	box.border_color=Color("c5b79b");box.set_border_width_all(1);box.set_corner_radius_all(4)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:box.set_content_margin(side,padding)
	return box
func _skin() -> void:
	for panel in [map_panel, stage_panel, party_panel]:
		panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	for label in [route_progress, stage_description, party_count, status]:
		label.add_theme_color_override("font_color", UI.MUTED)
	reward_label.add_theme_color_override("default_color", UI.INK)
	UI.button_icon(codex_button, "book", 18)
	UI.button_icon(stage_button, "next", 16)
	UI.button_icon(team_button, "party", 18)
	UI.button_icon(start_button, "start", 20)
	codex_button.text = ""
	codex_button.tooltip_text = "角色图鉴"
	stage_button.text = ""
	stage_button.tooltip_text = "前往下一关"
	stage_button.custom_minimum_size = Vector2(32, 28)
	team_button.text = "编队"
	stage_button.theme_type_variation = "UtilityButton"
	for button in [codex_button, team_button]:
		button.theme_type_variation = "QuietButton"
	status.theme_type_variation = "CaptionLabel"
	stage_description.hide()
	region_title.mouse_filter = Control.MOUSE_FILTER_PASS
	region_title.tooltip_text = "拖动地图浏览，点选关卡\nShift＋滚轮横向移动"

func _build_battle_layer() -> void:
	battle_layer=BattleLayer.new();battle_layer.visible=false;arena_host.add_child(battle_layer)
	battle_layer.abort_requested.connect(func():abort_requested.emit())
	battle_layer.settle_action.connect(func(action):settle_action_requested.emit(action))
func _build_compact_footer() -> void:
	_compact_footer=PanelContainer.new();_compact_footer.z_index=2
	_compact_footer.add_theme_stylebox_override("panel",_paper("e9dfca",4))
	arena_host.add_child(_compact_footer)
	_compact_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_compact_footer.offset_top=-56;_compact_footer.offset_bottom=-2
	_footer_row=HBoxContainer.new();_footer_row.add_theme_constant_override("separation",8);_compact_footer.add_child(_footer_row)
	_footer_label=Label.new();_footer_label.theme_type_variation="CaptionLabel";_footer_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_footer_info = VBoxContainer.new()
	_footer_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_info.add_theme_constant_override("separation", 2)
	_footer_row.add_child(_footer_info)
	_footer_label.mouse_filter=Control.MOUSE_FILTER_PASS
	_footer_label.clip_text=true;_footer_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;_footer_info.add_child(_footer_label)
	_footer_team=UI.utility_button("party","",32);_footer_team.tooltip_text="调整编队";_footer_row.add_child(_footer_team)
	_footer_team.pressed.connect(func():team_selection_requested.emit())
	_compact_footer.hide()
func _arrange() -> void:
	if dashboard_row == null or _arranging:return
	_arranging = true
	var compact := size.y < 400 or size.x < 800
	dashboard_row.vertical = true
	preparation_row.vertical = false
	preparation_row.custom_minimum_size = Vector2.ZERO
	preparation_row.add_theme_constant_override("separation", 24)
	preparation_row.visible = not compact and not battle_running
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	party_panel.size_flags_horizontal = Control.SIZE_FILL
	stage_panel.get_node("StageDetails").add_theme_constant_override("separation", 4)
	party_grid.columns = maxi(1, party_entries.size())
	for card in party_cards:
		card.custom_minimum_size = Vector2(42, 52)
		card._arrange()
	party_panel.get_node("PartyDetails/PartyHeading/PartyTitle").hide()
	party_count.tooltip_text = "当前出战人数 / 出战上限"
	route_progress.visible = false
	region_title.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.Typography.apply(region_title, &"heading")
	UI.Typography.apply(stage_name, &"section")
	stage_description.hide()
	var footer_visible := compact and not battle_running and not (maintenance_mode and not provider_available)
	if is_instance_valid(_compact_footer):
		if footer_visible and start_button.get_parent() != _footer_row:
			start_button.reparent(_footer_row)
			reward_label.reparent(_footer_info)
		elif not footer_visible and start_button.get_parent() != preparation_row:
			start_button.reparent(preparation_row)
			reward_label.reparent(stage_panel.get_node("StageDetails"))
			reward_label.get_parent().move_child(reward_label, stage_description.get_index() + 1)
		_compact_footer.visible = footer_visible
		_footer_label.text = str(_selected_details.get("label", "选择关卡"))
		if not _selected_details.is_empty():
			_footer_label.text += " · %d 波" % int(_selected_details.get("waves", 1))
		_footer_label.tooltip_text = stage_summary.text + "\n" + team_summary.text
	start_button.custom_minimum_size = Vector2(132, 38)
	start_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	map_view.custom_minimum_size.y = 104 if compact else 180
	status.visible = not selection_valid and provider_available and not compact
	dashboard.offset_bottom = -64 if footer_visible else 0
	_arranging = false

func set_map(texture: Texture2D,locations: Array,selected_id:="") -> void:
	var previous:=str(_selected_details.get("id",""))
	map_view.set_map(texture,locations,selected_id)
	_selected_details={}
	var cleared:=0
	for entry in locations:
		if entry.get("cleared",false):cleared+=1
		if str(entry.get("id",""))==selected_id:_selected_details=entry.duplicate(true)
	if _departing and previous!=str(_selected_details.get("id","")):_cancel_departure()
	var focus: Dictionary = _selected_details
	if focus.is_empty():
		for entry in locations:
			if entry.get("route_focus", false):
				focus = entry
				break
	region_title.text = map_view.chapter_name if not map_view.chapter_name.is_empty() else str(focus.get("region_name", "远征"))
	route_progress.text = "%d 处已通关" % cleared
	_show_stage()
func _show_stage() -> void:
	var entry:=_selected_details
	if _footer_label!=null:_footer_label.text="%s · %d 人出战"%[str(entry.get("label","选择关卡")),party_entries.size()]
	if entry.is_empty():
		stage_seal.text="";stage_name.text="选择关卡"
		stage_description.text="在绘卷上选择地点，查看此次行军的详情。";reward_label.text=""
		stage_name.tooltip_text = stage_description.text
		reward_label.tooltip_text = ""
		start_button.text="启程"
		return
	var cleared:=bool(entry.get("cleared",false))
	stage_seal.text = "%d 波 · %s" % [int(entry.get("waves", 1)), str(entry.get("terrain_name", ""))]
	stage_seal.add_theme_color_override("font_color", UI.MUTED)
	stage_name.text=str(entry.get("label",""))
	stage_description.text="%s\n战场 · %s"%[str(entry.get("description","")),str(entry.get("terrain_name",""))]
	var reward: Dictionary=entry.get("reward",{})
	reward_label.text=""
	if not reward.is_empty():
		reward_label.text = "金币 %d · 木材 %d" % [int(reward.get("gold", 0)), int(reward.get("wood", 0))]
		if int(reward.get("metals",0))>0:reward_label.text+=" · 秘银 %d"%int(reward.metals)
	reward_label.set_value(reward_label.text)
	start_button.text = "重战本关" if cleared else "出征本关"
	stage_name.tooltip_text = stage_description.text
	reward_label.tooltip_text = "重复挑战奖励" if cleared else "首次通关奖励"

func present_party(projection: Dictionary) -> void:
	var entries: Array=[]
	for id in projection.get("party",[]):
		var data: Dictionary=projection.get("members",{}).get(id,{})
		if data.is_empty():continue
		var hero: Dictionary=data.get("hero",{});var member: Dictionary=data.get("member",{})
		entries.append({"id":str(id),"name":str(hero.get("name",id)),"job":str(hero.get("job","")),"visual":str(hero.get("visual_id","")),"level":int(member.get("level",1))})
	var signature:=JSON.stringify([entries,projection.get("party_limit",0)])
	if signature==_party_signature:return
	_party_signature=signature
	if _departing:_cancel_departure()
	party_entries=entries
	while party_cards.size()>entries.size():party_cards.pop_back().free()
	while party_cards.size()<entries.size():
		var card:=DeploymentCard.new();card.owned=true;card.toggle_mode=false
		card.set_meta("ui_allow_caption_trim",true)
		card.pressed.connect(func():
			if not card.member_id.is_empty():party_member_requested.emit(card.member_id))
		party_grid.add_child(card);party_cards.append(card)
		card.set_motion_enabled(_motion_enabled)
	for i in entries.size():
		var entry: Dictionary=entries[i];var card=party_cards[i]
		card.member_id=entry.id;card.set_cover(entry.visual)
		card.caption.text=entry.name;card.status.text="Lv.%d"%entry.level
		card.caption.add_theme_font_size_override("font_size",11);card.status.add_theme_font_size_override("font_size",9)
		card.tooltip_text="%s · %s\nLv.%d · 点击前往旅团整备"%[entry.name,entry.job,entry.level]
	party_count.text="%d / %d"%[entries.size(),int(projection.get("party_limit",entries.size()))]
	party_empty.visible=entries.is_empty();party_grid.visible=not entries.is_empty()
	_arrange();_refresh_buttons()

func set_battle(snapshot: Dictionary) -> void:
	if battle_layer==null:return
	battle_running=not snapshot.is_empty()
	if battle_running:_cancel_departure()
	battle_layer.set_snapshot(snapshot)
	_refresh_maintenance_layout()
	if battle_running:map_view.hide()
	else:map_view.visible=not (maintenance_mode and not provider_available)
func _build_maintenance() -> void:
	maintenance_banner=PanelContainer.new();maintenance_banner.visible=false
	maintenance_banner.add_theme_stylebox_override("panel",UI.ornament("fdf3e2","c9a25e",10))
	full_view.add_child(maintenance_banner);full_view.move_child(maintenance_banner,0)
	var column:=VBoxContainer.new();maintenance_banner.add_child(column)
	var title:=Label.new();title.text="远征暂未开放";title.add_theme_font_size_override("font_size",17);column.add_child(title)
	var body:=Label.new();body.text="关卡暂未开放，可先查看角色图鉴或管理旅团。";body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(body)
func set_maintenance(enabled: bool) -> void:
	maintenance_mode=enabled;maintenance_banner.visible=enabled
	_refresh_maintenance_layout()
	if enabled and not provider_available:
		status.text="远征暂未开放。";map_view.hide()
	elif not enabled:map_view.visible=not battle_running
func _refresh_maintenance_layout() -> void:
	var unavailable:=maintenance_mode and not provider_available
	status.visible=not unavailable and not battle_running
	dashboard.visible=not battle_running and not unavailable
	codex_button.visible=not battle_running;preparation_row.visible=not battle_running
	arena_host.custom_minimum_size.y=56 if unavailable else 96
	_arrange()
func set_provider_available(value: bool) -> void:
	provider_available=value
	if not value:
		_cancel_departure();set_map(null,[]);set_battle({});reset_preparation()
	else:map_view.visible=not battle_running
	map_view.set_available(value);_refresh_maintenance_layout();_refresh_buttons()
func set_preparation(stage_text: String,team_text: String,valid: bool,reason: String) -> void:
	stage_summary.text=stage_text;team_summary.text=team_text;selection_valid=valid;status.text=reason
	if _footer_label!=null:_footer_label.tooltip_text=stage_text+"\n"+team_text
	_arrange()
	if not valid and _departing:_cancel_departure()
	_refresh_buttons()
func reset_preparation() -> void:
	_cancel_departure()
	set_preparation("尚未选择关卡","尚未选择队伍",false,"请选择关卡和队伍。" if provider_available else "远征功能暂未开放。")
func set_compact(value: bool) -> void:
	full_view.visible=not value;compact_view.visible=value
func set_motion_enabled(value: bool) -> void:
	_motion_enabled=value
	if map_view!=null:map_view.set_motion_enabled(value)
	for card in party_cards:card.set_motion_enabled(value)
	if is_instance_valid(battle_layer):battle_layer.battle_view.set_motion_enabled(value)
func _refresh_buttons() -> void:
	stage_button.disabled=not provider_available or _departing
	team_button.disabled=not provider_available or _departing
	if _footer_team!=null:_footer_team.disabled=team_button.disabled
	start_button.disabled=not provider_available or not selection_valid or _departing
	start_button.tooltip_text=status.text if start_button.disabled else "整备场景与同行者，进入选定战场"
	for card in party_cards:card.disabled=not provider_available or _departing

func _build_loading() -> void:
	loading_overlay=ColorRect.new();loading_overlay.color=Color(.91,.87,.77,.93);loading_overlay.z_index=4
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
	if (not is_visible_in_tree() or not get_window().visible) and _departing:_cancel_departure()
func _cancel_departure() -> void:
	_departure_token+=1;_departing=false
	if is_instance_valid(loading_overlay):loading_overlay.hide()
	if is_instance_valid(start_button):_refresh_buttons()
func _show_loading_error(message: String) -> void:
	_cancel_departure()
	status.text = message
	status.show()
	start_button.tooltip_text = message
	if _compact_footer.visible:
		_footer_label.text = message

func _request_start() -> void:
	if not provider_available or not selection_valid or _departing:return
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
