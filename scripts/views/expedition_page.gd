extends VBoxContainer
## Preparation sends formation and departure requests to the gameplay modules.
const Bindings=preload("res://scripts/views/scene_bindings.gd")
const BattleLayer=preload("res://scripts/views/expedition_battle_layer.gd")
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
signal party_slot_requested(id: String, slot: int)
signal stage_location_requested(id: String)
signal abort_requested
signal settle_action_requested(action: String)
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
var maintenance_banner: PanelContainer
var maintenance_mode:=false
var battle_running:=false
var party_entries: Array=[]
var party_cards: Array[Button]=[]
var _party_signature:=""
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
	_skin();_build_maintenance();_build_battle_layer()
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

func set_map(texture: Texture2D,locations: Array,selected_id:="") -> void:
	var previous:=str(_selected_details.get("id",""))
	map_view.set_map(texture,locations,selected_id)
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
			party_slot_requested.emit(formation.selected_id, slot)
	elif slot < party_entries.size():
		party_member_requested.emit(party_entries[slot].id)
	else:
		_toggle_formation()

func present_party(projection: Dictionary) -> void:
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
	var deployed: Array = projection.get("party", [])
	var limit := int(projection.get("party_limit", deployed.size()))
	var signature := JSON.stringify([owned, deployed, limit])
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
		card.member_dropped.connect(func(id): party_slot_requested.emit(id, slot))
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
func set_provider_available(value: bool) -> void:
	provider_available=value
	if not value:
		close_formation()
		_cancel_departure();set_map(null,[]);set_battle({});reset_preparation()
	else:map_view.visible=not battle_running
	map_view.set_available(value);_refresh_maintenance_layout();_refresh_buttons()
func set_preparation(stage_text: String,team_text: String,valid: bool,reason: String) -> void:
	stage_summary.text=stage_text;team_summary.text=team_text;selection_valid=valid;status.text=reason
	stage_name.tooltip_text = stage_text + "\n" + team_text
	status.visible = not valid and dashboard.visible and not _selected_details.is_empty()
	if not valid and _departing:_cancel_departure()
	_refresh_buttons()
func reset_preparation() -> void:
	close_formation()
	_cancel_departure()
	set_preparation("尚未选择关卡","尚未选择队伍",false,"请选择关卡和队伍。" if provider_available else "远征功能暂未开放。")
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
