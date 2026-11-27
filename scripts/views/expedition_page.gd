extends VBoxContainer
## Preparation sends formation and departure requests to the gameplay modules.
const Bindings=preload("res://scripts/views/scene_bindings.gd")
const BattleLayer=preload("res://scripts/views/expedition_battle_layer.gd")
const TeamTabs=preload("res://scripts/views/expedition_team_tabs.gd")
const Data=preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
const Formation = preload("res://scripts/views/expedition_formation.gd")
const DualRoster = preload("res://scripts/views/expedition_dual_roster.gd")
const OilPopover = preload("res://scripts/views/expedition_oil_popover.gd")
const UIIcons = preload("res://scripts/views/ui_icons.gd")
const ItemIcons = preload("res://scripts/views/item_icons.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const CodexCard = preload("res://scripts/views/codex_card.gd")
const MapChrome = preload("res://scripts/views/expedition_map_chrome.gd")
const ExpeditionAmbientAudio = preload("res://scripts/views/expedition_ambient_audio.gd")
const ArtifactBtn = preload("res://scripts/views/camp_tea_artifact_btn.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const SLOT_ROLES := ["上前", "前线", "下前", "下线", "中后"]
const SLOT_NUMERALS := ["壹", "贰", "叁", "肆", "伍"]

class DeploymentCard extends Formation.Portrait:
	var shelf: PanelContainer
	var slot_index := 0
	var slot_role := ""
	var lane_tag := Label.new()
	var _drop_hovered := false
	var _invite_glow := false
	var _drop_overlay: Control
	var _dragging_member_id := ""
	var _drag_preview_box: Control
	var _drag_release_hint: Label
	signal member_dropped(id: String)
	signal right_clicked(id: String)
	signal drag_removed(id: String)

	func _init() -> void:
		super()
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("2e2217", 0.78)
		ink.corner_radius_bottom_right = 2
		ink.content_margin_left = 3
		ink.content_margin_right = 3
		status.add_theme_stylebox_override("normal", ink)
		var letters := LabelSettings.new()
		letters.font = Typography.ACTION
		letters.font_size = 10
		letters.font_color = Color("f6e8cb")
		status.label_settings = letters
		status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		lane_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lane_settings := LabelSettings.new()
		lane_settings.font = Typography.CAPTION
		lane_settings.font_size = 10
		lane_settings.font_color = Color("7e6a50")
		lane_tag.label_settings = lane_settings
		surface.add_child(lane_tag)
		_drop_overlay = Control.new()
		_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_drop_overlay.draw.connect(_draw_drop_glow)
		add_child(_drop_overlay)
		mouse_entered.connect(func(): preview.set_motion_enabled(motion_enabled))
		mouse_exited.connect(func():
			preview.set_motion_enabled(false)
			_clear_drop_hover())
		set_process(false)

	func _process(_delta: float) -> void:
		if _dragging_member_id.is_empty():
			set_process(false)
			return
		if is_instance_valid(_drag_preview_box) and is_instance_valid(_drag_release_hint):
			var mouse_pos := get_viewport().get_mouse_position()
			var tray_rect := _party_tray_rect()
			var outside := not tray_rect.has_point(mouse_pos)
			_drag_preview_box.modulate.a = 0.62 if outside else 0.96
			_drag_release_hint.visible = outside

	func _party_tray_rect() -> Rect2:
		var parent_ctrl := get_parent() as Control
		if parent_ctrl != null:
			return parent_ctrl.get_global_rect().grow(10.0)
		return get_global_rect().grow(10.0)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_drop_hover()
			set_process(false)
			_drag_preview_box = null
			_drag_release_hint = null
			if not _dragging_member_id.is_empty():
				var dragged_id := _dragging_member_id
				_dragging_member_id = ""
				var vp := get_viewport()
				if vp != null and not vp.gui_is_drag_successful():
					var mouse_pos := vp.get_mouse_position()
					# Dropping outside the bottom slot tray onto open map/blank space naturally removes the hero!
					if not _party_tray_rect().has_point(mouse_pos):
						drag_removed.emit(dragged_id)

	func _clear_drop_hover() -> void:
		if _drop_hovered:
			_drop_hovered = false
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()

	func set_invite_glow(active: bool) -> void:
		if _invite_glow != active:
			_invite_glow = active
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()

	func _draw_drop_glow() -> void:
		if (not _drop_hovered and not _invite_glow) or _drop_overlay == null:
			return
		var s := _drop_overlay.size
		if s.x < 8.0 or s.y < 8.0:
			return
		if _drop_hovered:
			# Luminous gilded groove highlight when dragging a warrior tally directly over this slot.
			_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color("f5cf7c", 0.28))
			_drop_overlay.draw_rect(Rect2(0.0, 0.0, s.x, 2.5), Color("f7d788", 0.96))
			_drop_overlay.draw_rect(Rect2(0.0, s.y - 2.5, s.x, 2.5), Color("f7d788", 0.96))
		elif _invite_glow:
			# Soft warm amber invitation glow showing where a dragged/selected reserve hero can slot in.
			_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color("f2cb74", 0.14))
			_drop_overlay.draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 2.0), Color("f0c970", 0.78))
			_drop_overlay.draw_rect(Rect2(3.0, s.y - 2.0, s.x - 6.0, 2.0), Color("f0c970", 0.78))

	func _apply_tally_surface() -> void:
		var filled := not member_id.is_empty()
		var box := StyleBoxFlat.new()
		box.set_border_width_all(0)
		box.set_corner_radius_all(3)
		if filled:
			box.bg_color = Color("faf4e5")
			box.shadow_size = 3
			box.shadow_offset = Vector2(0, 2)
			box.shadow_color = Color(0.16, 0.12, 0.07, 0.16)
		else:
			box.bg_color = Color("e3d7bd")
		paper.add_theme_stylebox_override("panel", box)
		shadow.visible = filled
		caption.add_theme_color_override("font_color", Color("8a7658"))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not disabled and not member_id.is_empty():
				right_clicked.emit(member_id)
				accept_event()

	func _arrange() -> void:
		super._arrange()
		_apply_tally_surface()
		status.visible = not member_id.is_empty() and not status.text.is_empty()
		if status.visible:
			status.position = cover.position - Vector2.ONE
			status.reset_size()
		lane_tag.visible = false
		preview.set_motion_enabled(motion_enabled and is_hovered())

	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled or member_id.is_empty():
			return null
		_dragging_member_id = member_id
		if preview.actor.sprite_frames != null:
			var frame_tex := preview.actor.sprite_frames.get_frame_texture(preview.action, preview.actor.frame)
			if frame_tex != null:
				var wrap := VBoxContainer.new()
				wrap.alignment = BoxContainer.ALIGNMENT_CENTER
				wrap.add_theme_constant_override("separation", 2)
				var image := TextureRect.new()
				image.texture = frame_tex
				image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				image.custom_minimum_size = drag_preview_size
				wrap.add_child(image)
				var hint := Label.new()
				hint.text = "松手离阵"
				hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				Typography.apply(hint, &"caption")
				hint.add_theme_font_size_override("font_size", 11)
				hint.add_theme_color_override("font_color", Color("faf2df"))
				var pill := StyleBoxFlat.new()
				pill.bg_color = Color("3a2b1e", 0.84)
				pill.set_corner_radius_all(2)
				pill.content_margin_left = 5
				pill.content_margin_right = 5
				pill.content_margin_top = 1
				pill.content_margin_bottom = 1
				hint.add_theme_stylebox_override("normal", pill)
				hint.visible = false
				wrap.add_child(hint)
				_drag_preview_box = wrap
				_drag_release_hint = hint
				set_drag_preview(wrap)
				set_process(true)
		return {"kind": "roster_member", "source": "slot", "id": member_id, "slot": slot_index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if disabled or not data is Dictionary or data.get("kind") != "roster_member":
			_clear_drop_hover()
			return false
		var src := str(data.get("source", ""))
		var ok := false
		if src == "roster":
			ok = shelf != null and shelf.is_visible_in_tree()
		elif src == "slot":
			ok = int(data.get("slot", -1)) != slot_index
		if ok != _drop_hovered:
			_drop_hovered = ok
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()
		return ok

	func _drop_data(at: Vector2, data: Variant) -> void:
		var ok := _can_drop_data(at, data)
		_clear_drop_hover()
		if ok:
			member_dropped.emit(str(data.id))

# Map scenery uses layers 0–5, including the foreground canopy and leaves.
const MAP_OVERLAY_Z := 6
const Library=preload("res://scripts/views/character_library.gd")
signal stage_selection_requested
signal team_selection_requested
signal party_member_requested(id: String)
signal party_remove_requested(id: String)
signal party_slot_requested(id: String, slot: int)
signal party_assign_requested(hero_id: String, target_team: int, target_slot: int)
signal party_swap_teams_requested
signal start_requested
signal expand_requested
signal stage_location_requested(id: String)
signal abort_requested
signal close_requested
signal battle_pause_toggled
signal battle_speed_requested(speed: float)
signal deployment_move_requested(hero_id: String, cell: Vector2i)
signal deployment_bench_drop_requested(hero_id: String, cell: Vector2i)
signal deployment_bench_quick_requested(hero_id: String)
signal deployment_recall_requested(hero_id: String)
signal deployment_reset_requested
signal deployment_confirm_requested
signal deployment_cancel_requested
signal battle_redeploy_requested
signal settle_action_requested(action: String)
signal settlement_state_changed(waiting: bool)
signal sound_requested(kind: String, volume_db: float)
signal codex_monster_requested(visual_id: String)
signal forge_oil_requested(oil_id: String, team: int)
signal forge_workshop_requested(station_key: String)
signal bag_item_use_requested(item_id: String)
signal bag_curio_requested(curio_id: String)
signal shop_requested(tab: String)
## 底部切了队伍。控制器据此把浮窗/摘要换成那一队。
signal team_selected(team: int)
var team_button: Button
var roster_pill_button: Button
var _roster_pill_icon: TextureRect
var _roster_pill_label: Label
var _roster_sep: ColorRect
var dual_roster: Control
var _team_picker_initialized := false
var oil_button: Button
var _oil_pill_icon: TextureRect
var _oil_pill_label: Label
var _oil_active_dot: Control
var oil_slip: PanelContainer
var oil_popup: PopupMenu
var charm_prep_button: Button
var _charm_pill_icon: TextureRect
var _charm_pill_label: Label
var charm_prep_popup: PopupMenu
var _charm_sep: ColorRect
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
var wave_count: Label
var stage_name: Label
var reward_label: RichTextLabel
var party_count: Label
var party_grid: GridContainer
var party_empty: Label
var provider_available:=false
var selection_valid:=false
var formation := Formation.new()
var battle_layer: Control
## 底部选中的队伍（编队、选关、出征都作用于它）。
var selected_team:=0
## 正在看哪一队：-1 = 看地图。手动出征成功后切到对应战场。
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
var _motion_enabled:=true
var _departing:=false
var _departure_token:=0
var loading_overlay: ColorRect
var loading_title: Label
var loading_status: Label
var loading_progress: ProgressBar
var loading_cancel: Button
var loading_roster_strip: HBoxContainer
var war_letter: PanelContainer
var war_letter_badge: Label
var chapter_bar: PanelContainer
var chapter_label: Label
var chapter_button: Button
var chapter_crest: TextureRect
var _chapter_crest_frame: Control
var chapter_beads: Control
var frontier_button: Button
var frontier_icon: TextureRect
var chapter_popup: PanelContainer
var chapter_list: GridContainer
var _popup_head_title: Label
var _popup_total_label: Label
var team_picker_pill: PanelContainer
var _team_sep: ColorRect
var _chapter_region_idx := 0
var _chapter_cleared := 0
var _chapter_total := 5
var _chapter_region_count := 1
var _ui_theme_region := -1
var _ui_theme: Dictionary = {}
var _ambient_audio: Node
var _ambient_audio_enabled := true
var _team_icon_rects: Array[TextureRect] = []
var _team_overlay_nodes: Array[Control] = []
var enemy_strip: HBoxContainer
var preview_exit_button: Button
var _locked_preview: Dictionary = {}
var _charm_holder: Control
var _charm_pendant: ArtifactBtn
var _charm_slip: Control
var _charm_hovered := false
var _active_charm_data: Dictionary = {}
var _library:=Library.new(true)

func _ready() -> void:
	var nodes:=Bindings.collect(self,"expedition_ref")
	for key in nodes:set(key,nodes[key])
	map_view.location_requested.connect(func(id):
		_locked_preview = {}
		stage_location_requested.emit(id))
	map_view.quick_launch_requested.connect(func(id):
		_locked_preview = {}
		if str(_selected_details.get("id", "")) != id:
			stage_location_requested.emit(id)
		_request_start())
	map_view.locked_preview_requested.connect(_preview_locked_stage)
	map_view.chapter_changed.connect(func(_c): _refresh_chapter_bar())
	map_view.frontier_centered_changed.connect(func(_c): _refresh_chapter_bar())
	map_view.blank_clicked.connect(func():
		if chapter_popup != null and chapter_popup.visible:
			chapter_popup.hide()
		close_oil_slip()
		close_formation())
	team_button.pressed.connect(_toggle_formation)
	start_button.pressed.connect(_request_start)
	compact_view.get_node("Button").pressed.connect(func():expand_requested.emit())
	_skin();_build_maintenance();_build_battle_layer();_build_tabs();_build_team_picker()
	formation.z_index = MAP_OVERLAY_Z + 1
	formation.quick_toggle_requested.connect(_quick_toggle_member)
	formation.reserve_hovered.connect(_on_reserve_hovered)
	formation.selection_changed.connect(_on_formation_selection_changed)
	formation.drag_active_changed.connect(_on_formation_drag_active)
	formation.quick_remove_requested.connect(func(id: String):
		if not id.is_empty():
			sound_requested.emit("wood", -16.0)
			party_remove_requested.emit(id))
	arena_host.add_child(formation)
	dual_roster = DualRoster.new(_library)
	dual_roster.z_index = MAP_OVERLAY_Z + 3
	dual_roster.assign_requested.connect(func(hid: String, dst_team: int, dst_slot: int):
		party_assign_requested.emit(hid, dst_team, dst_slot))
	dual_roster.swap_teams_requested.connect(func():
		party_swap_teams_requested.emit())
	dual_roster.team_focus_requested.connect(func(t: int):
		_set_selected_team(t, true))
	dual_roster.sound_requested.connect(func(kind: String, vol: float):
		sound_requested.emit(kind, vol))
	dual_roster.closed.connect(func():
		sound_requested.emit("paper", -18.0))
	arena_host.add_child(dual_roster)
	oil_slip = OilPopover.new()
	oil_slip.z_index = MAP_OVERLAY_Z + 3
	oil_slip.oil_apply_requested.connect(func(oid: String, t_idx: int):
		forge_oil_requested.emit(oid, t_idx))
	oil_slip.forge_requested.connect(func(station_key: String):
		forge_workshop_requested.emit(station_key))
	oil_slip.sound_requested.connect(func(kind: String, vol: float):
		sound_requested.emit(kind, vol))
	arena_host.add_child(oil_slip)
	_build_active_charm_badge()
	_build_loading()
	_ambient_audio = ExpeditionAmbientAudio.new()
	_ambient_audio.name = "ExpeditionAmbientAudio"
	add_child(_ambient_audio)
	_ambient_audio.set_enabled(_ambient_audio_enabled)
	resized.connect(_arrange);visibility_changed.connect(_on_page_visibility_changed)
	get_window().visibility_changed.connect(_on_page_visibility_changed)
	_arrange();_refresh_buttons();_sync_ambient_audio()

func _paper(color: String,padding: int=12) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new();box.bg_color=Color(color)
	box.set_border_width_all(0);box.set_corner_radius_all(3)
	box.shadow_size=4;box.shadow_offset=Vector2(0,2);box.shadow_color=Color(0.10,0.07,0.04,0.22)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:box.set_content_margin(side,padding)
	return box
func _style_cedar_action(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.Typography.apply(button, &"caption")
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_color", Color("5e4b36"))
	for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(st, Color("291d13"))
	button.add_theme_color_override("font_pressed_color", Color("9c3828"))
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 6.0
	empty.content_margin_right = 6.0
	empty.content_margin_top = 2.0
	empty.content_margin_bottom = 2.0
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("disabled", empty)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("dccfb4", 0.55)
	hover.set_border_width_all(0)
	hover.set_corner_radius_all(2)
	hover.content_margin_left = 6.0
	hover.content_margin_right = 6.0
	hover.content_margin_top = 2.0
	hover.content_margin_bottom = 2.0
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("hover_pressed", hover)

func _skin() -> void:
	for label in [stage_seal, wave_count, status]:
		label.add_theme_color_override("font_color", Color("66533e"))
	party_count.add_theme_color_override("font_color", Color("6e5a42"))
	party_empty.add_theme_color_override("font_color", Color("7a654b"))
	reward_label.add_theme_color_override("default_color", Color("4c3b29"))
	UI.Typography.apply(stage_name, &"heading")
	stage_name.add_theme_font_size_override("font_size", 17)
	stage_name.add_theme_color_override("font_color", Color("332418"))
	# Engraved plain ink terrain label inside wooden tally (zero HTML pill box!).
	stage_seal.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stage_seal.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	stage_seal.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	stage_seal.add_theme_color_override("font_color", Color("7a5f42"))

	# Full-bleed floating-island bottom overlay: zero heavy full-width dark slab!
	# Left floating light-hinoki party tray + open transparent middle river + right floating war-order tally.
	var footer: PanelContainer = preparation_row.get_parent()
	footer.reparent(map_view)
	footer.z_index = MAP_OVERLAY_Z
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.offset_left = 18.0
	footer.offset_right = -18.0
	footer.offset_bottom = -14.0
	footer.offset_top = -102.0
	footer.custom_minimum_size = Vector2.ZERO
	footer.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	preparation_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preparation_row.size_flags_vertical = Control.SIZE_SHRINK_END

	var action_div := preparation_row.find_child("ActionDivider", false, false) as Control
	if action_div != null:
		action_div.visible = false

	# 编队调整已整体移入关卡内战前布阵态：舆图页隐藏底部大编队托盘，彻底释放浮世绘河岸画幅。
	var party_island := PanelContainer.new()
	party_island.name = "PartyIsland"
	party_island.visible = false
	party_island.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_island.size_flags_vertical = Control.SIZE_SHRINK_END
	var party_idx := party_panel.get_index()
	preparation_row.add_child(party_island)
	preparation_row.move_child(party_island, party_idx)
	party_panel.reparent(party_island)
	party_panel.visible = false
	party_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 复古锻铁护角朱漆军令木牌（与本阵木札体系同源）
	UI.button_icon(start_button, "start", 18)
	start_button.custom_minimum_size = Vector2(130, 46)
	start_button.size_flags_vertical = Control.SIZE_SHRINK_END
	start_button.add_theme_font_size_override("font_size", 15)
	start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_war_order_button(start_button, "vermilion", 22.0, 8.0)

	# Light antique-hinoki & brass pull-ring chest clasp (浅桧黄铜拉环匣扣).
	team_button.theme_type_variation = "UtilityButton"
	team_button.toggle_mode = true
	team_button.custom_minimum_size = Vector2(64, 46)
	team_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	team_button.add_theme_font_size_override("font_size", 13)
	team_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	team_button.tooltip_text = CopyCatalog.EXPEDITION["formation_toggle_tip"]
	UI.style_chest_clasp_button(team_button, 12.0, 9.0)
	party_count.tooltip_text = "当前出战人数 / 出战上限"
	# Hide redundant "3 / 5" counter — the 5 visible deployment slots communicate count directly!
	party_count.visible = false
	preparation_row.get_parent().z_index = MAP_OVERLAY_Z
	var team_col := team_button.get_parent() as VBoxContainer
	if team_col != null:
		team_col.alignment = BoxContainer.ALIGNMENT_CENTER

	# Open transparent spacer between left party island and right war-order button (lets the river breathe!).
	var stage_details: VBoxContainer = stage_name.get_parent().get_parent()
	var spacer := Control.new()
	spacer.name = "RailSpacer"
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preparation_row.add_child(spacer)
	preparation_row.move_child(spacer, party_island.get_index() + 1)

	war_letter = PanelContainer.new()
	war_letter.name = "WarLetter"
	war_letter.z_index = MAP_OVERLAY_Z
	war_letter.mouse_filter = Control.MOUSE_FILTER_STOP
	war_letter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	war_letter.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	war_letter.grow_vertical = Control.GROW_DIRECTION_END
	war_letter.offset_right = -18.0
	war_letter.offset_top = 16.0
	war_letter.offset_left = -196.0
	var letter_box := StyleBoxFlat.new()
	letter_box.bg_color = Color("f6efe0", 0.93)
	letter_box.set_border_width_all(0)
	letter_box.set_corner_radius_all(3)
	letter_box.shadow_size = 6
	letter_box.shadow_offset = Vector2(0, 2)
	letter_box.shadow_color = Color(0.12, 0.08, 0.05, 0.16)
	letter_box.content_margin_left = 12.0
	letter_box.content_margin_right = 12.0
	letter_box.content_margin_top = 9.0
	letter_box.content_margin_bottom = 9.0
	war_letter.add_theme_stylebox_override("panel", letter_box)
	war_letter.draw.connect(func():
		var s := war_letter.size
		if s.x < 40.0 or s.y < 30.0:
			return
		var t := _active_ui_theme()
		war_letter.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(t.washi_tint))
		war_letter.draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 1.0), Color(t.top_hi))
		war_letter.draw_rect(Rect2(3.0, s.y - 2.0, s.x - 6.0, 2.0), Color(t.bottom_shade)))
	war_letter.visible = false
	map_view.add_child(war_letter)
	war_letter.minimum_size_changed.connect(_pin_war_letter_top_right)
	map_view.resized.connect(_pin_war_letter_top_right)

	var letter_col := VBoxContainer.new()
	letter_col.add_theme_constant_override("separation", 6)
	war_letter.add_child(letter_col)
	war_letter_badge = Label.new()
	war_letter_badge.text = ""
	war_letter_badge.visible = false
	UI.Typography.apply(war_letter_badge, &"heading")
	war_letter_badge.add_theme_font_size_override("font_size", 11)
	war_letter_badge.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	war_letter_badge.add_theme_color_override("font_color", UI.SEAL)
	war_letter_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	preview_exit_button = Button.new()
	preview_exit_button.text = "返回"
	preview_exit_button.visible = false
	preview_exit_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_tablet_button(preview_exit_button, 6.0, 1.0)
	preview_exit_button.add_theme_font_size_override("font_size", 11)
	preview_exit_button.pressed.connect(func():
		_locked_preview = {}
		_show_stage()
		_refresh_buttons())

	# Clean typographic hierarchy inside WarLetter:
	# Row 1: Stage Name (left) + compact wave/duel count (right) + optional locked-preview return
	# Row 2: Codex-unified enemy specimen portraits (clean frameless recessed pockets)
	# Row 3: Pure icon+number rewards
	stage_details.reparent(letter_col)
	stage_details.add_theme_constant_override("separation", 7)
	var title_row := stage_name.get_parent() as HBoxContainer
	if title_row != null:
		title_row.add_theme_constant_override("separation", 8)
		stage_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stage_seal.visible = false
		stage_seal.reparent(letter_col)
		wave_count.reparent(title_row)
		wave_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		wave_count.add_theme_font_size_override("font_size", 11)
		wave_count.add_theme_color_override("font_color", Color("7a654b"))
		title_row.add_child(war_letter_badge)
		title_row.add_child(preview_exit_button)
	else:
		letter_col.add_child(war_letter_badge)
		letter_col.add_child(preview_exit_button)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_constant_override("line_spacing", 4)
	status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	enemy_strip = HBoxContainer.new()
	enemy_strip.name = "EnemyPreviewStrip"
	enemy_strip.add_theme_constant_override("separation", 6)
	enemy_strip.visible = false
	enemy_preview_row = enemy_strip
	stage_details.add_child(enemy_strip)
	stage_details.move_child(enemy_strip, 1)

	# Full-bleed ukiyo-e landscape scroll — zero heavy dark outer frame!
	_build_chapter_plaque()

const CHAPTER_NUMERALS := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]

## 十章远征 UI 随境换肤表（昼明夜润 · 严守零外线框，通过纸面/木漆色温、高光与点缀色联动当前地域）。
const REGION_UI_THEMES := [
	{ # 0 风林 · 晴昼暖米和纸
		"dark": false, "bg": Color("f6efe0", 0.94), "popup_bg": Color("f7f0e2", 0.97),
		"pocket": Color("ebe1cb", 0.92), "pocket_hover": Color("f9f2e2", 0.98),
		"hover": Color("e2d5b8", 0.58), "chip_active": Color("e6d7b6", 0.96), "chip_alt": Color("dce3df", 0.94),
		"washi_tint": Color(0.96, 0.92, 0.80, 0.36), "top_hi": Color(1.0, 0.99, 0.94, 0.80), "bottom_shade": Color(0.28, 0.20, 0.12, 0.14),
		"ink": Color("2b1e14"), "muted": Color("746047"), "accent": Color("b63826"), "boss": Color("c68b2e"),
		"bead_empty": Color("c7b593", 0.78), "bead_core": Color("f6efe0", 0.86), "crest_bg": Color("ddd2ba", 0.82),
		"scroll_rod": Color("4f3926"), "scroll_hi": Color("7b5a3d", 0.72), "rod_cap": Color("c7a058"),
		"shadow": Color(0.12, 0.08, 0.05, 0.18), "divider": Color("bfa984", 0.55),
	},
	{ # 1 秋原 · 金午琥珀和纸
		"dark": false, "bg": Color("f8ecd6", 0.94), "popup_bg": Color("f9eedb", 0.97),
		"pocket": Color("ecdcbe", 0.92), "pocket_hover": Color("fbf2e0", 0.98),
		"hover": Color("e6cea6", 0.58), "chip_active": Color("ecd4ad", 0.96), "chip_alt": Color("e3dac7", 0.94),
		"washi_tint": Color(0.98, 0.90, 0.74, 0.36), "top_hi": Color(1.0, 0.98, 0.90, 0.82), "bottom_shade": Color(0.32, 0.20, 0.10, 0.15),
		"ink": Color("332012"), "muted": Color("7e5f40"), "accent": Color("c45424"), "boss": Color("d48d28"),
		"bead_empty": Color("cfb68d", 0.78), "bead_core": Color("f8ecd6", 0.88), "crest_bg": Color("e2cca8", 0.82),
		"scroll_rod": Color("5a3820"), "scroll_hi": Color("8b5a34", 0.72), "rod_cap": Color("d6a44e"),
		"shadow": Color(0.16, 0.09, 0.04, 0.19), "divider": Color("c7a474", 0.55),
	},
	{ # 2 古迹 · 月夜深靛润纸（浅金暖字）
		"dark": true, "bg": Color("1c2840", 0.92), "popup_bg": Color("1a253c", 0.96),
		"pocket": Color("283854", 0.92), "pocket_hover": Color("334668", 0.96),
		"hover": Color("2f4264", 0.72), "chip_active": Color("32486e", 0.96), "chip_alt": Color("2a3e5e", 0.94),
		"washi_tint": Color(0.54, 0.68, 0.92, 0.10), "top_hi": Color(0.76, 0.86, 1.0, 0.28), "bottom_shade": Color(0.05, 0.08, 0.16, 0.38),
		"ink": Color("f6edd8"), "muted": Color("adc0da"), "accent": Color("ebb95a"), "boss": Color("f5cc72"),
		"bead_empty": Color("4c6184", 0.85), "bead_core": Color("23324d", 0.90), "crest_bg": Color("2a3b58", 0.92),
		"scroll_rod": Color("121a2c"), "scroll_hi": Color("364a70", 0.75), "rod_cap": Color("e2be72"),
		"shadow": Color(0.03, 0.05, 0.12, 0.42), "divider": Color("4c6288", 0.60), "habitat_tint": Color("b8c6de"),
	},
	{ # 3 苇泽 · 烟雨竹青润纸
		"dark": false, "bg": Color("e7f0eb", 0.93), "popup_bg": Color("ebf3ee", 0.97),
		"pocket": Color("d5e3dc", 0.92), "pocket_hover": Color("eff7f2", 0.98),
		"hover": Color("c6dad1", 0.60), "chip_active": Color("cde0d7", 0.96), "chip_alt": Color("d6e2df", 0.94),
		"washi_tint": Color(0.84, 0.93, 0.90, 0.30), "top_hi": Color(0.96, 1.0, 0.98, 0.82), "bottom_shade": Color(0.14, 0.24, 0.22, 0.15),
		"ink": Color("1e2f2b"), "muted": Color("546e68"), "accent": Color("2b766c"), "boss": Color("be4836"),
		"bead_empty": Color("9cb6ae", 0.80), "bead_core": Color("e7f0eb", 0.88), "crest_bg": Color("c5d8cf", 0.84),
		"scroll_rod": Color("2d423e"), "scroll_hi": Color("4e6e67", 0.72), "rod_cap": Color("b8a268"),
		"shadow": Color(0.07, 0.13, 0.12, 0.20), "divider": Color("94b0a7", 0.58), "habitat_tint": Color("eff6f2"),
	},
	{ # 4 菌窟 · 幽暮青杉深底
		"dark": true, "bg": Color("1a2f34", 0.92), "popup_bg": Color("182c30", 0.96),
		"pocket": Color("254046", 0.92), "pocket_hover": Color("305259", 0.96),
		"hover": Color("2c4a51", 0.72), "chip_active": Color("2c5056", 0.96), "chip_alt": Color("26444a", 0.94),
		"washi_tint": Color(0.46, 0.86, 0.78, 0.09), "top_hi": Color(0.60, 0.94, 0.86, 0.28), "bottom_shade": Color(0.04, 0.10, 0.12, 0.40),
		"ink": Color("e8f4ee"), "muted": Color("97bfb8"), "accent": Color("4ad6b4"), "boss": Color("f0ca6c"),
		"bead_empty": Color("41656b", 0.85), "bead_core": Color("1e353a", 0.90), "crest_bg": Color("264248", 0.92),
		"scroll_rod": Color("112024"), "scroll_hi": Color("2e5258", 0.75), "rod_cap": Color("68c9b0"),
		"shadow": Color(0.03, 0.08, 0.10, 0.42), "divider": Color("43686e", 0.60), "habitat_tint": Color("b0d0c9"),
	},
	{ # 5 晶洞 · 星夜深蓝秘底
		"dark": true, "bg": Color("172642", 0.92), "popup_bg": Color("15233d", 0.96),
		"pocket": Color("22365c", 0.92), "pocket_hover": Color("2c4574", 0.96),
		"hover": Color("2a406b", 0.74), "chip_active": Color("2d4775", 0.96), "chip_alt": Color("263c64", 0.94),
		"washi_tint": Color(0.52, 0.78, 1.0, 0.10), "top_hi": Color(0.68, 0.88, 1.0, 0.30), "bottom_shade": Color(0.04, 0.07, 0.16, 0.42),
		"ink": Color("edf2fc"), "muted": Color("9eb8dc"), "accent": Color("68c4f6"), "boss": Color("f2cf78"),
		"bead_empty": Color("445d88", 0.85), "bead_core": Color("1b2d4d", 0.90), "crest_bg": Color("22385e", 0.92),
		"scroll_rod": Color("0f192d"), "scroll_hi": Color("324f82", 0.75), "rod_cap": Color("88cef6"),
		"shadow": Color(0.02, 0.05, 0.14, 0.44), "divider": Color("445f8c", 0.62), "habitat_tint": Color("b4c6e2"),
	},
	{ # 6 霜林 · 冬晨素白霜纸
		"dark": false, "bg": Color("eef4f8", 0.94), "popup_bg": Color("f2f7fa", 0.97),
		"pocket": Color("dce7ef", 0.92), "pocket_hover": Color("f6fafd", 0.98),
		"hover": Color("cfe0ec", 0.60), "chip_active": Color("d3e3ef", 0.96), "chip_alt": Color("dce6ee", 0.94),
		"washi_tint": Color(0.90, 0.95, 1.0, 0.28), "top_hi": Color(1.0, 1.0, 1.0, 0.90), "bottom_shade": Color(0.16, 0.24, 0.32, 0.14),
		"ink": Color("1e2c3a"), "muted": Color("5b7084"), "accent": Color("3870a4"), "boss": Color("c44a38"),
		"bead_empty": Color("a4bacb", 0.80), "bead_core": Color("eef4f8", 0.90), "crest_bg": Color("cfdce6", 0.85),
		"scroll_rod": Color("2f3f52"), "scroll_hi": Color("526d88", 0.72), "rod_cap": Color("b8cce0"),
		"shadow": Color(0.08, 0.13, 0.20, 0.19), "divider": Color("9cb4c8", 0.58), "habitat_tint": Color("f3f8fc"),
	},
	{ # 7 雪岭 · 暮雪霞韵和纸
		"dark": false, "bg": Color("f4ebe8", 0.93), "popup_bg": Color("f7efec", 0.97),
		"pocket": Color("e6d8d6", 0.92), "pocket_hover": Color("fbf4f2", 0.98),
		"hover": Color("decac8", 0.60), "chip_active": Color("e2cfd0", 0.96), "chip_alt": Color("dadbe6", 0.94),
		"washi_tint": Color(0.98, 0.89, 0.85, 0.30), "top_hi": Color(1.0, 0.97, 0.95, 0.84), "bottom_shade": Color(0.24, 0.18, 0.26, 0.16),
		"ink": Color("2a2234"), "muted": Color("6c6074"), "accent": Color("bc4240"), "boss": Color("3a5e94"),
		"bead_empty": Color("baa8b2", 0.80), "bead_core": Color("f4ebe8", 0.88), "crest_bg": Color("dfd0d2", 0.84),
		"scroll_rod": Color("3d3246"), "scroll_hi": Color("685575", 0.72), "rod_cap": Color("d4a468"),
		"shadow": Color(0.13, 0.09, 0.16, 0.20), "divider": Color("b49ea8", 0.58), "habitat_tint": Color("f8f0ee"),
	},
	{ # 8 岩谷 · 熔霞熏杉深底
		"dark": true, "bg": Color("2c1f1c", 0.93), "popup_bg": Color("281c19", 0.96),
		"pocket": Color("3e2c27", 0.92), "pocket_hover": Color("4e3730", 0.96),
		"hover": Color("4a332b", 0.76), "chip_active": Color("54382c", 0.96), "chip_alt": Color("44302a", 0.94),
		"washi_tint": Color(0.95, 0.58, 0.36, 0.10), "top_hi": Color(1.0, 0.76, 0.54, 0.30), "bottom_shade": Color(0.10, 0.05, 0.04, 0.42),
		"ink": Color("faebd4"), "muted": Color("c8aa96"), "accent": Color("f27c34"), "boss": Color("f7c45c"),
		"bead_empty": Color("6a4c42", 0.85), "bead_core": Color("33231f", 0.90), "crest_bg": Color("3f2c26", 0.92),
		"scroll_rod": Color("1c1210"), "scroll_hi": Color("5c3a2d", 0.75), "rod_cap": Color("e8964c"),
		"shadow": Color(0.08, 0.03, 0.02, 0.44), "divider": Color("6e4d42", 0.60), "habitat_tint": Color("d4beb2"),
	},
	{ # 9 古垒 · 烬夜黑漆金字
		"dark": true, "bg": Color("211920", 0.94), "popup_bg": Color("1e161d", 0.97),
		"pocket": Color("322630", 0.92), "pocket_hover": Color("42323f", 0.96),
		"hover": Color("3d2d39", 0.76), "chip_active": Color("4a2e33", 0.96), "chip_alt": Color("382a36", 0.94),
		"washi_tint": Color(0.92, 0.52, 0.46, 0.09), "top_hi": Color(0.98, 0.78, 0.62, 0.28), "bottom_shade": Color(0.06, 0.03, 0.06, 0.44),
		"ink": Color("faf0dc"), "muted": Color("c4aba8"), "accent": Color("e44e3a"), "boss": Color("f5c660"),
		"bead_empty": Color("5d4854", 0.85), "bead_core": Color("271e26", 0.90), "crest_bg": Color("342731", 0.92),
		"scroll_rod": Color("140e14"), "scroll_hi": Color("4c3442", 0.75), "rod_cap": Color("e2b058"),
		"shadow": Color(0.05, 0.02, 0.05, 0.46), "divider": Color("614854", 0.60), "habitat_tint": Color("ceb8bc"),
	},
]

const REGION_CTA_PALETTES := [
	# [start_palette, retry_palette, disabled_bg, disabled_trim]
	{ # 0 风林 · 朱泥 / 暖铜杉
		"start": ["a24231", "b74e3b", "833325", "e8cc8c", "f7e2aa"],
		"retry": ["8d5b36", "a26b41", "704628", "e6cb8e", "f5dfa8"],
		"dis_bg": "e4d9c2", "dis_trim": "9c8b70",
	},
	{ # 1 秋原 · 枫红 / 焙栗木
		"start": ["b34926", "c75832", "91381b", "f2d28b", "fce4a8"],
		"retry": ["8a542d", "9e6338", "6e4120", "e8c47e", "f7da9e"],
		"dis_bg": "e8d8bc", "dis_trim": "a68e6c",
	},
	{ # 2 古迹 · 月夜琉璃靛 / 暮青石
		"start": ["2f548c", "3d68a8", "223f6c", "f0cf7a", "fce29d"],
		"retry": ["293f66", "365180", "1d2e4c", "a4bfe0", "c4d8f2"],
		"dis_bg": "24324c", "dis_trim": "556b90",
	},
	{ # 3 苇泽 · 烟雨黛竹青 / 烟苇绿
		"start": ["286b62", "358278", "1d524b", "dfd69c", "f2ebbd"],
		"retry": ["46645c", "567a70", "354e47", "bdd4ca", "d8eae2"],
		"dis_bg": "cfe0d8", "dis_trim": "7f9c92",
	},
	{ # 4 菌窟 · 幽暮荧翠青 / 幽苔青
		"start": ["22796b", "2d9282", "185c52", "8ef0d8", "b4fae8"],
		"retry": ["264d4e", "336364", "1b393a", "7dbab0", "a2d6cd"],
		"dis_bg": "223a3f", "dis_trim": "4b7378",
	},
	{ # 5 晶洞 · 星夜寒晶蓝 / 星靛蓝
		"start": ["2765a6", "347bc2", "1c4c80", "9edcff", "c4ebff"],
		"retry": ["254370", "32568c", "1b3257", "8cb8e4", "b4d4f5"],
		"dis_bg": "1e3052", "dis_trim": "4f6c9a",
	},
	{ # 6 霜林 · 冬晨寒松蓝 / 霜灰松
		"start": ["34628f", "4376a8", "264a6e", "d8e8f5", "eef6fc"],
		"retry": ["526b7e", "648096", "3e5363", "c4d8e8", "dfecf6"],
		"dis_bg": "d8e4ed", "dis_trim": "8aa2b6",
	},
	{ # 7 雪岭 · 暮雪霞红 / 寒岚紫
		"start": ["a83e42", "bf4c50", "872e32", "f2d0a0", "fce2bc"],
		"retry": ["585678", "6b6890", "44425e", "d8c8de", "ece0f0"],
		"dis_bg": "e2d6d6", "dis_trim": "9c8a92",
	},
	{ # 8 岩谷 · 熔岩炽橙 / 灼玄岩
		"start": ["be4d24", "d45d31", "993a18", "f8cc74", "ffe09c"],
		"retry": ["633b2e", "7a4a3a", "4c2c22", "dfa26e", "f2be8e"],
		"dis_bg": "3d2b26", "dis_trim": "7a584c",
	},
	{ # 9 古垒 · 焚城炽焰朱 / 烬铁漆
		"start": ["b83228", "cf3f34", "91241c", "f6cc70", "ffe094"],
		"retry": ["522f34", "693d44", "3d2226", "d8ab6a", "edc68c"],
		"dis_bg": "30232d", "dis_trim": "6a505e",
	},
]

var _start_button_mode := "start"

func _active_ui_theme() -> Dictionary:
	if _ui_theme.is_empty():
		return REGION_UI_THEMES[0]
	return _ui_theme

func _draw_stage_beads(canvas: Control, cleared: int, total: int, unlocked: bool, bead_px := 5.0, gap := 4.0) -> void:
	var t := _active_ui_theme()
	var count := maxi(1, total)
	var cy := roundf(canvas.size.y * 0.5)
	var x := 1.0
	var acc: Color = t.accent
	var boss_c: Color = t.boss
	var empty_c: Color = t.bead_empty
	var core_c: Color = t.bead_core
	var hi_c := acc.lightened(0.28)
	for i in count:
		var is_boss := (i == count - 1 and count >= 5)
		var filled := unlocked and i < cleared
		var fill_col := acc if filled else (empty_c if unlocked else empty_c * Color(1, 1, 1, 0.62))
		if is_boss:
			var r := bead_px * 0.5 + 1.0
			var cx := roundf(x + r)
			var pts := PackedVector2Array([
				Vector2(cx, cy - r), Vector2(cx + r, cy), Vector2(cx, cy + r), Vector2(cx - r, cy)
			])
			canvas.draw_colored_polygon(pts, boss_c if filled else fill_col)
			if filled:
				canvas.draw_rect(Rect2(cx - 1.0, cy - 1.0, 2.0, 2.0), Color("fff3d4"))
			x += r * 2.0 + gap
		else:
			var d := bead_px
			var ry := roundf(cy - d * 0.5)
			canvas.draw_rect(Rect2(x, ry, d, d), fill_col)
			if filled:
				canvas.draw_rect(Rect2(x + 1.0, ry + 1.0, 1.0, 1.0), hi_c)
			else:
				canvas.draw_rect(Rect2(x + 1.0, ry + 1.0, maxf(1.0, d - 2.0), maxf(1.0, d - 2.0)), core_c)
			x += d + gap


func _build_chapter_plaque() -> void:
	# 左上极简单签：仅保留「30×30 地域像素章印 + 2字简洁地名 + 5颗进度珠」，点击展开十章印谱。
	chapter_bar = PanelContainer.new()
	chapter_bar.name = "ChapterPlaque"
	chapter_bar.z_index = MAP_OVERLAY_Z
	chapter_bar.position = Vector2(18, 16)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f6efe0", 0.94)
	box.set_border_width_all(0)
	box.set_corner_radius_all(3)
	box.shadow_size = 7
	box.shadow_offset = Vector2(0, 2)
	box.shadow_color = Color(0.12, 0.08, 0.05, 0.18)
	box.content_margin_left = 6.0
	box.content_margin_right = 8.0
	box.content_margin_top = 5.0
	box.content_margin_bottom = 5.0
	chapter_bar.add_theme_stylebox_override("panel", box)
	chapter_bar.draw.connect(func():
		var ps := chapter_bar.size
		if ps.x < 24.0 or ps.y < 20.0:
			return
		var t := _active_ui_theme()
		chapter_bar.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		chapter_bar.draw_rect(Rect2(3.0, 0.0, ps.x - 6.0, 1.0), Color(t.top_hi))
		chapter_bar.draw_rect(Rect2(3.0, ps.y - 2.0, ps.x - 6.0, 2.0), Color(t.bottom_shade)))
	chapter_bar.visible = false
	map_view.add_child(chapter_bar)

	# 唯一主触发按钮（点整枚签即可展开/收起十章印谱）
	chapter_button = Button.new()
	chapter_button.name = "ChapterTrigger"
	chapter_button.text = ""
	chapter_button.focus_mode = Control.FOCUS_ALL
	chapter_button.tooltip_text = "十章舆图（C）"
	_style_cedar_action(chapter_button)
	chapter_button.pressed.connect(_toggle_chapter_popup)
	chapter_bar.add_child(chapter_button)

	var trigger_row := HBoxContainer.new()
	trigger_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trigger_row.add_theme_constant_override("separation", 8)
	chapter_button.add_child(trigger_row)

	# 左侧 32×32 像素风貌章印（无角标，纯粹清透）
	_chapter_crest_frame = Control.new()
	_chapter_crest_frame.custom_minimum_size = Vector2(32, 32)
	_chapter_crest_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_chapter_crest_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter_crest_frame.draw.connect(func():
		var t := _active_ui_theme()
		_chapter_crest_frame.draw_rect(Rect2(Vector2.ZERO, _chapter_crest_frame.size), Color(t.crest_bg))
		_chapter_crest_frame.draw_rect(Rect2(0.0, _chapter_crest_frame.size.y - 1.0, _chapter_crest_frame.size.x, 1.0), Color(t.top_hi)))
	trigger_row.add_child(_chapter_crest_frame)

	chapter_crest = UI.texture_rect(null, 30)
	chapter_crest.position = Vector2(1, 1)
	chapter_crest.size = Vector2(30, 30)
	_chapter_crest_frame.add_child(chapter_crest)

	# 右侧两行：2字简洁地名 + 5颗极微进度珠
	var text_col := VBoxContainer.new()
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.add_theme_constant_override("separation", 4)
	trigger_row.add_child(text_col)

	chapter_label = Label.new()
	chapter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(chapter_label, &"heading")
	chapter_label.add_theme_font_size_override("font_size", 15)
	chapter_label.add_theme_color_override("font_color", Color("2b1e14"))
	text_col.add_child(chapter_label)

	chapter_beads = Control.new()
	chapter_beads.custom_minimum_size = Vector2(46, 8)
	chapter_beads.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chapter_beads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chapter_beads.draw.connect(func():
		_draw_stage_beads(chapter_beads, _chapter_cleared, _chapter_total, true, 4.5, 3.5))
	text_col.add_child(chapter_beads)

	# 十章山川画卷印谱（双卷轴 + 顶部内置「前沿」直达钮 + 2×5 简洁地域卡）
	chapter_popup = PanelContainer.new()
	chapter_popup.name = "ChapterPopup"
	chapter_popup.z_index = MAP_OVERLAY_Z + 1
	chapter_popup.position = Vector2(18, 66)
	var popup_box := StyleBoxFlat.new()
	popup_box.bg_color = Color("f7f0e2", 0.97)
	popup_box.set_border_width_all(0)
	popup_box.set_corner_radius_all(3)
	popup_box.shadow_size = 12
	popup_box.shadow_offset = Vector2(0, 4)
	popup_box.shadow_color = Color(0.10, 0.07, 0.04, 0.26)
	popup_box.content_margin_left = 14.0
	popup_box.content_margin_right = 14.0
	popup_box.content_margin_top = 10.0
	popup_box.content_margin_bottom = 11.0
	chapter_popup.add_theme_stylebox_override("panel", popup_box)
	chapter_popup.draw.connect(func():
		var ps := chapter_popup.size
		if ps.x < 24.0 or ps.y < 24.0:
			return
		var t := _active_ui_theme()
		chapter_popup.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		chapter_popup.draw_rect(Rect2(6.0, 0.0, ps.x - 12.0, 1.0), Color(t.top_hi))
		chapter_popup.draw_rect(Rect2(6.0, ps.y - 2.0, ps.x - 12.0, 2.0), Color(t.bottom_shade))
		for rx in [0.0, ps.x - 5.0]:
			chapter_popup.draw_rect(Rect2(rx, 0.0, 5.0, ps.y), Color(t.scroll_rod))
			chapter_popup.draw_rect(Rect2(rx + 1.0, 0.0, 1.0, ps.y), Color(t.scroll_hi))
			chapter_popup.draw_rect(Rect2(rx, 0.0, 5.0, 3.0), Color(t.rod_cap))
			chapter_popup.draw_rect(Rect2(rx, ps.y - 3.0, 5.0, 3.0), Color(t.rod_cap)))
	chapter_popup.visible = false
	map_view.add_child(chapter_popup)

	var popup_col := VBoxContainer.new()
	popup_col.add_theme_constant_override("separation", 8)
	chapter_popup.add_child(popup_col)

	var popup_head := HBoxContainer.new()
	popup_head.add_theme_constant_override("separation", 8)
	popup_col.add_child(popup_head)

	_popup_head_title = Label.new()
	_popup_head_title.text = "舆图"
	UI.Typography.apply(_popup_head_title, &"heading")
	_popup_head_title.add_theme_font_size_override("font_size", 13)
	_popup_head_title.add_theme_color_override("font_color", Color("3a2b1d"))
	popup_head.add_child(_popup_head_title)

	_popup_total_label = Label.new()
	_popup_total_label.name = "AtlasTotalProgress"
	_popup_total_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_total_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	UI.Typography.apply(_popup_total_label, &"caption")
	_popup_total_label.add_theme_font_size_override("font_size", 11)
	_popup_total_label.add_theme_color_override("font_color", Color("826c51"))
	popup_head.add_child(_popup_total_label)

	# 「回前沿」快捷钮收进印谱顶部，平时完全不打扰主画幅（仍保留快捷键 H）
	frontier_button = Button.new()
	frontier_button.name = "FrontierJumpButton"
	frontier_button.text = "回前沿"
	frontier_button.focus_mode = Control.FOCUS_ALL
	frontier_button.custom_minimum_size = Vector2(62, 22)
	frontier_button.tooltip_text = "前沿关（H）"
	_style_cedar_action(frontier_button)
	frontier_button.icon = MapChrome.frontier_flag_texture(true)
	frontier_button.expand_icon = false
	frontier_button.pressed.connect(_jump_to_frontier)
	popup_head.add_child(frontier_button)

	chapter_list = GridContainer.new()
	chapter_list.columns = 2
	chapter_list.add_theme_constant_override("h_separation", 7)
	chapter_list.add_theme_constant_override("v_separation", 6)
	popup_col.add_child(chapter_list)

func _sync_chapter_trigger_size() -> void:
	if chapter_button == null or chapter_button.get_child_count() == 0:
		return
	var row := chapter_button.get_child(0) as HBoxContainer
	if row == null:
		return
	var min_s := row.get_combined_minimum_size()
	chapter_button.custom_minimum_size = Vector2(min_s.x + 8.0, maxf(36.0, min_s.y + 4.0))
	row.position = Vector2(4.0, roundf((chapter_button.custom_minimum_size.y - min_s.y) * 0.5))

func _toggle_chapter_popup() -> void:
	chapter_popup.visible = not chapter_popup.visible
	sound_requested.emit("paper", -17.0)
	if not chapter_popup.visible:
		return
	_rebuild_chapter_popup_items()

func _rebuild_chapter_popup_items() -> void:
	if chapter_list == null or map_view == null:
		return
	var t := _active_ui_theme()
	for child in chapter_list.get_children():
		child.free()
	var summary: Array[Dictionary] = map_view.regions_summary()
	var current_name := str(map_view.chapter_name)
	var total_cleared := 0
	var total_stages := 0
	for info in summary:
		total_cleared += int(info.get("cleared", 0))
		total_stages += int(info.get("total", 0))
	if _popup_total_label != null:
		_popup_total_label.text = "%d/%d" % [total_cleared, total_stages]

	for info in summary:
		var r := int(info.get("region_index", 0))
		var name := str(info.get("region_name", ""))
		var cleared := int(info.get("cleared", 0))
		var total := int(info.get("total", 0))
		var unlocked := bool(info.get("unlocked", false))
		var is_current := (name == current_name)
		var is_done := (total > 0 and cleared >= total)

		var btn := Button.new()
		btn.text = ""
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(142.0, 40.0)
		var num: String = CHAPTER_NUMERALS[r] if r < CHAPTER_NUMERALS.size() else str(r + 1)
		btn.tooltip_text = "%s · %s（%s）" % [num, name, "全通" if is_done else (("%d/%d" % [cleared, total]) if unlocked else "未启")]

		var normal := StyleBoxFlat.new()
		normal.bg_color = Color(t.chip_active) if is_current else (Color(t.pocket) if unlocked else Color(t.pocket) * Color(1, 1, 1, 0.56))
		normal.set_border_width_all(0)
		normal.set_corner_radius_all(3)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(t.pocket_hover) if unlocked else Color(t.hover)
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", hover)

		var inner := HBoxContainer.new()
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 7)
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.offset_left = 7.0
		inner.offset_right = -16.0 if is_done else -7.0
		inner.offset_top = 5.0
		inner.offset_bottom = -5.0
		btn.add_child(inner)

		inner.add_child(UI.texture_rect(MapChrome.region_crest_texture(r, unlocked), 28))

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 3)
		inner.add_child(col)

		var title_lbl := Label.new()
		title_lbl.text = "%s · %s" % [num, name]
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(title_lbl, &"heading" if is_current else &"body")
		title_lbl.add_theme_font_size_override("font_size", 12)
		title_lbl.add_theme_color_override("font_color", Color(t.ink) if unlocked else Color(t.muted) * Color(1, 1, 1, 0.72))
		col.add_child(title_lbl)

		var mini_beads := Control.new()
		mini_beads.custom_minimum_size = Vector2(44, 7)
		mini_beads.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mini_beads.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var c_cleared := cleared
		var c_total := total
		var c_unlocked := unlocked
		mini_beads.draw.connect(func():
			_draw_stage_beads(mini_beads, c_cleared, c_total, c_unlocked, 4.0, 3.0))
		col.add_child(mini_beads)

		if is_current or is_done:
			var acc_col := Color(t.accent)
			var core_col := Color(t.bg)
			btn.draw.connect(func():
				if is_current:
					btn.draw_rect(Rect2(0.0, 5.0, 3.0, btn.size.y - 10.0), acc_col)
				if is_done:
					var cx := roundf(btn.size.x - 11.0)
					var cy := roundf(btn.size.y * 0.5)
					btn.draw_rect(Rect2(cx - 4.0, cy - 1.0, 9.0, 3.0), acc_col)
					btn.draw_rect(Rect2(cx - 1.0, cy - 4.0, 3.0, 9.0), acc_col)
					btn.draw_rect(Rect2(cx - 3.0, cy - 3.0, 7.0, 7.0), acc_col)
					btn.draw_rect(Rect2(cx - 1.0, cy - 1.0, 3.0, 3.0), core_col)
					btn.draw_rect(Rect2(cx, cy, 1.0, 1.0), acc_col))

		var target_region := r
		btn.pressed.connect(func():
			chapter_popup.hide()
			map_view.scroll_to_region(target_region, true))
		chapter_list.add_child(btn)

func _apply_region_ui_theme(region_idx: int, force := false) -> void:
	var idx := clampi(region_idx, 0, REGION_UI_THEMES.size() - 1)
	if not force and idx == _ui_theme_region and not _ui_theme.is_empty():
		return
	_ui_theme_region = idx
	var t: Dictionary = REGION_UI_THEMES[idx]
	_ui_theme = t

	# 1) 左上极简单签
	if chapter_bar != null:
		var cbox := chapter_bar.get_theme_stylebox("panel") as StyleBoxFlat
		if cbox != null:
			cbox.bg_color = t.bg
			cbox.shadow_color = t.shadow
		chapter_bar.queue_redraw()
	if _chapter_crest_frame != null:
		_chapter_crest_frame.queue_redraw()
	if chapter_label != null:
		chapter_label.add_theme_color_override("font_color", t.ink)
	if chapter_button != null:
		var chov := chapter_button.get_theme_stylebox("hover") as StyleBoxFlat
		if chov != null:
			chov.bg_color = t.hover
	if chapter_beads != null:
		chapter_beads.queue_redraw()

	# 2) 十章印谱浮卷
	if chapter_popup != null:
		var pbox := chapter_popup.get_theme_stylebox("panel") as StyleBoxFlat
		if pbox != null:
			pbox.bg_color = t.popup_bg
			pbox.shadow_color = t.shadow
		chapter_popup.queue_redraw()
		if _popup_head_title != null:
			_popup_head_title.add_theme_color_override("font_color", t.ink)
		if _popup_total_label != null:
			_popup_total_label.add_theme_color_override("font_color", t.muted)
		if frontier_button != null:
			frontier_button.add_theme_color_override("font_color", t.accent)
			for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
				frontier_button.add_theme_color_override(st, t.ink)
			var fhov := frontier_button.get_theme_stylebox("hover") as StyleBoxFlat
			if fhov != null:
				fhov.bg_color = t.hover
		if chapter_popup.visible:
			_rebuild_chapter_popup_items()

	# 3) 右上战报关札
	if war_letter != null:
		var wbox := war_letter.get_theme_stylebox("panel") as StyleBoxFlat
		if wbox != null:
			wbox.bg_color = t.bg
			wbox.shadow_color = t.shadow
		war_letter.queue_redraw()
	if stage_name != null:
		stage_name.add_theme_color_override("font_color", t.ink)
	if wave_count != null:
		wave_count.add_theme_color_override("font_color", t.muted)
	if war_letter_badge != null:
		war_letter_badge.add_theme_color_override("font_color", t.accent)
	if status != null:
		status.add_theme_color_override("font_color", t.muted)
	if reward_label != null:
		reward_label.add_theme_color_override("default_color", t.ink if bool(t.dark) else Color("4c3b29"))
	if enemy_strip != null:
		var hab_tint: Color = Color(t.habitat_tint) if t.has("habitat_tint") else Color.WHITE
		for slot in enemy_strip.get_children():
			if slot is Button:
				var nb := slot.get_theme_stylebox("normal") as StyleBoxFlat
				if nb != null:
					nb.bg_color = t.pocket
					nb.shadow_color = t.shadow
				var hb := slot.get_theme_stylebox("hover") as StyleBoxFlat
				if hb != null:
					hb.bg_color = t.pocket_hover
				var pb := slot.get_theme_stylebox("pressed") as StyleBoxFlat
				if pb != null:
					pb.bg_color = t.chip_active
				var hab := slot.find_child("HabitatBackdrop", false, false) as TextureRect
				if hab != null:
					hab.modulate = hab_tint

	# 4) 右下双队军旗与油膏托盘
	if team_picker_pill != null:
		var tbox := team_picker_pill.get_theme_stylebox("panel") as StyleBoxFlat
		if tbox != null:
			tbox.bg_color = t.bg
			tbox.shadow_color = t.shadow
		team_picker_pill.queue_redraw()
	if _team_sep != null:
		_team_sep.color = t.divider
	for i in team_cards.size():
		var btn := team_cards[i]
		var th := btn.get_theme_stylebox("hover") as StyleBoxFlat
		if th != null:
			th.bg_color = t.hover
		var ta := btn.get_theme_stylebox("pressed") as StyleBoxFlat
		if ta != null:
			ta.bg_color = t.chip_active if i == 0 else t.chip_alt
	for ov in _team_overlay_nodes:
		ov.queue_redraw()
	var dark_ui := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark_ui else &"light"
	if _roster_sep != null:
		_roster_sep.color = t.divider
	if roster_pill_button != null:
		var rh := roster_pill_button.get_theme_stylebox("hover") as StyleBoxFlat
		if rh != null:
			rh.bg_color = t.hover
		if _roster_pill_icon != null:
			_roster_pill_icon.texture = UIIcons.get_texture("party", surf)
		if _roster_pill_label != null:
			_roster_pill_label.add_theme_color_override("font_color", Color(t.ink))
	if oil_button != null:
		var oh := oil_button.get_theme_stylebox("hover") as StyleBoxFlat
		if oh != null:
			oh.bg_color = t.hover
		_refresh_team_oil_button()
	if _charm_sep != null:
		_charm_sep.color = t.divider
	if charm_prep_button != null:
		var ch := charm_prep_button.get_theme_stylebox("hover") as StyleBoxFlat
		if ch != null:
			ch.bg_color = t.hover
		_refresh_team_charm_button()
	_refresh_start_button_theme()

func _refresh_start_button_theme() -> void:
	if start_button == null:
		return
	var idx := clampi(maxi(0, _ui_theme_region), 0, REGION_CTA_PALETTES.size() - 1)
	var pal: Dictionary = REGION_CTA_PALETTES[idx]
	var t := _active_ui_theme()
	var dark_ui := bool(t.get("dark", false))
	var dis_font: Color = Color(t.muted) if dark_ui else Color("7b7060")
	var colors: Array = pal.start if _start_button_mode == "start" else pal.retry
	UI.style_war_order_button_custom(start_button, colors, String(pal.dis_bg), String(pal.dis_trim), dis_font, 22.0, 8.0)

func _jump_to_frontier() -> void:
	chapter_popup.hide()
	var fid: String = map_view.frontier_id()
	if fid.is_empty():
		return
	map_view.ensure_location_visible(fid, true, true)
	for loc in map_view.locations:
		if str(loc.get("id", "")) == fid and bool(loc.get("available", false)):
			_locked_preview = {}
			stage_location_requested.emit(fid)
			return

func _refresh_chapter_bar() -> void:
	if chapter_bar == null:
		return
	if not provider_available or map_view.locations.is_empty() or not map_view.scrolling_route:
		chapter_bar.hide()
		chapter_popup.hide()
		return
	var summary: Array[Dictionary] = map_view.regions_summary()
	var current_name := str(map_view.chapter_name)
	var active_info: Dictionary = summary[0] if not summary.is_empty() else {}
	for info in summary:
		if str(info.get("region_name", "")) == current_name:
			active_info = info
			break
	if active_info.is_empty():
		chapter_bar.hide()
		return
	_chapter_region_idx = int(active_info.get("region_index", 0))
	_chapter_cleared = int(active_info.get("cleared", 0))
	_chapter_total = maxi(1, int(active_info.get("total", 5)))
	_chapter_region_count = summary.size()
	var unlocked := bool(active_info.get("unlocked", true))
	chapter_label.text = str(active_info.get("region_name", ""))
	chapter_button.tooltip_text = "%s · %d/%d（C）" % [chapter_label.text, _chapter_cleared, _chapter_total]
	if chapter_crest != null:
		chapter_crest.texture = MapChrome.region_crest_texture(_chapter_region_idx, unlocked)
	if chapter_beads != null:
		chapter_beads.queue_redraw()
	_sync_chapter_trigger_size()
	var fid: String = map_view.frontier_id()
	if frontier_button != null:
		frontier_button.visible = not fid.is_empty()
		if frontier_button.visible:
			var at_frontier: bool = map_view.is_location_centered(fid) and str(_selected_details.get("id", "")) == fid
			frontier_button.modulate.a = 0.52 if at_frontier else 1.0
			frontier_button.icon = MapChrome.frontier_flag_texture(not at_frontier)
	chapter_button.disabled = summary.size() <= 1
	_apply_region_ui_theme(_chapter_region_idx)
	_sync_ambient_audio()
	chapter_bar.show()

func _preview_locked_stage(entry: Dictionary) -> void:
	_locked_preview = entry.duplicate(true)
	_show_stage()
	_refresh_buttons()

func _build_battle_layer() -> void:
	battle_layer=BattleLayer.new();battle_layer.visible=false;arena_host.add_child(battle_layer)
	battle_layer.abort_requested.connect(func():abort_requested.emit())
	battle_layer.pause_toggled.connect(func():battle_pause_toggled.emit())
	battle_layer.speed_requested.connect(func(speed: float):battle_speed_requested.emit(speed))
	battle_layer.deployment_move_requested.connect(func(hero_id: String, cell: Vector2i): deployment_move_requested.emit(hero_id, cell))
	battle_layer.deployment_bench_drop_requested.connect(func(hero_id: String, cell: Vector2i): deployment_bench_drop_requested.emit(hero_id, cell))
	battle_layer.deployment_bench_quick_requested.connect(func(hero_id: String): deployment_bench_quick_requested.emit(hero_id))
	battle_layer.deployment_recall_requested.connect(func(hero_id: String): deployment_recall_requested.emit(hero_id))
	battle_layer.deployment_reset_requested.connect(func(): deployment_reset_requested.emit())
	battle_layer.deployment_confirm_requested.connect(func(): deployment_confirm_requested.emit())
	battle_layer.deployment_cancel_requested.connect(func(): deployment_cancel_requested.emit())
	battle_layer.redeploy_requested.connect(func(): battle_redeploy_requested.emit())
	battle_layer.settle_action.connect(func(action):settle_action_requested.emit(action))
	battle_layer.sound_requested.connect(func(kind: String, vol: float): sound_requested.emit(kind, vol))
	battle_layer.codex_requested.connect(func(id: String): codex_monster_requested.emit(id))
	battle_layer.bag_curio_requested.connect(func(cid: String): bag_curio_requested.emit(cid))


func show_deployment_feedback(reason: String) -> void:
	if battle_layer != null and battle_layer.has_method("show_deployment_feedback"):
		battle_layer.show_deployment_feedback(reason)

## 悬浮标签行：仅在存在活跃远征时浮现，不占用顶部栏位，保持舆图与战场 100% 通铺。
func _build_tabs() -> void:
	team_tabs=TeamTabs.new();team_tabs.name="TeamTabs"
	team_tabs.z_index = MAP_OVERLAY_Z + 1
	team_tabs.visible = false
	arena_host.add_child(team_tabs)
	team_tabs.view_requested.connect(_on_tab_viewed)
	_position_team_tabs()


func _position_team_tabs() -> void:
	if team_tabs == null:
		return
	var in_battle := viewing_team >= 0 and team_snaps.has(viewing_team)
	team_tabs.set_battle_style(in_battle)
	if in_battle:
		team_tabs.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		team_tabs.offset_left = 14.0
		team_tabs.offset_top = 10.0
	else:
		team_tabs.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		team_tabs.offset_top = 14.0

## 地图页右下「双队军旗图章」浮托：2 枚 44×44 像素军旗徽章钮（朱红主旗 / 靛金燕尾副旗），
## 与右侧 46px 战令木札等高对齐，底部微缩人数点阵 + 后台交战星火直觉呈现双队状态。
func _build_team_picker() -> void:
	team_picker_pill = PanelContainer.new()
	team_picker_pill.name = "TeamPickerPill"
	team_picker_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	team_picker_pill.size_flags_vertical = Control.SIZE_SHRINK_END
	var pill_box := StyleBoxFlat.new()
	pill_box.bg_color = Color("f6efe0", 0.94)
	pill_box.set_border_width_all(0)
	pill_box.set_corner_radius_all(3)
	pill_box.shadow_size = 7
	pill_box.shadow_offset = Vector2(0, 2)
	pill_box.shadow_color = Color(0.12, 0.08, 0.05, 0.20)
	pill_box.content_margin_left = 3.0
	pill_box.content_margin_right = 3.0
	pill_box.content_margin_top = 2.0
	pill_box.content_margin_bottom = 2.0
	team_picker_pill.add_theme_stylebox_override("panel", pill_box)
	team_picker_pill.draw.connect(func():
		var ps := team_picker_pill.size
		if ps.x < 16.0 or ps.y < 16.0:
			return
		var t := _active_ui_theme()
		team_picker_pill.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(t.washi_tint))
		team_picker_pill.draw_rect(Rect2(3.0, 0.0, ps.x - 6.0, 1.0), Color(t.top_hi))
		team_picker_pill.draw_rect(Rect2(2.0, ps.y - 2.0, ps.x - 4.0, 2.0), Color(t.bottom_shade)))
	var start_idx := start_button.get_index()
	preparation_row.add_child(team_picker_pill)
	preparation_row.move_child(team_picker_pill, start_idx)
	team_picker = HBoxContainer.new()
	team_picker.name = "TeamPicker"
	team_picker.add_theme_constant_override("separation", 3)
	team_picker_pill.add_child(team_picker)
	var group := ButtonGroup.new()
	_team_icon_rects.clear()
	_team_overlay_nodes.clear()
	for i in Data.EXPEDITION_TEAMS:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(44, 46)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.text = ""
		button.tooltip_text = "%s · 切换当前出征队伍" % Glossary.team_name(i)

		var empty := StyleBoxEmpty.new()
		var hov := StyleBoxFlat.new()
		hov.bg_color = Color("e5d8bc", 0.56)
		hov.set_border_width_all(0)
		hov.set_corner_radius_all(2)
		var act := StyleBoxFlat.new()
		act.bg_color = Color("e7d7b6", 0.94) if i == 0 else Color("dce2e0", 0.92)
		act.set_border_width_all(0)
		act.set_corner_radius_all(2)
		button.add_theme_stylebox_override("normal", empty)
		button.add_theme_stylebox_override("hover", hov)
		button.add_theme_stylebox_override("focus", hov)
		button.add_theme_stylebox_override("pressed", act)
		button.add_theme_stylebox_override("hover_pressed", act)

		# 居中 26×26 像素武士军旗图章
		var icon := UI.texture_rect(MapChrome.team_banner_texture(i, i == 0), 26)
		icon.position = Vector2(9, 4)
		icon.size = Vector2(26, 26)
		button.add_child(icon)
		_team_icon_rects.append(icon)

		# 底部成员点阵 + 选中漆色底条 + 后台作战星火
		var overlay := Control.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var team_idx := i
		overlay.draw.connect(func(): _draw_team_icon_overlay(overlay, team_idx))
		button.add_child(overlay)
		_team_overlay_nodes.append(overlay)

		button.pressed.connect(_on_team_card_pressed.bind(i))
		team_picker.add_child(button)
		team_cards.append(button)

	_roster_sep = ColorRect.new()
	_roster_sep.custom_minimum_size = Vector2(1, 26)
	_roster_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_roster_sep.color = Color("bcae92", 0.55)
	_roster_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	team_picker.add_child(_roster_sep)

	var roster_pack := _make_pill_icon_button("TeamRosterButton", "编队", UIIcons.get_texture("party", &"light"), 50)
	roster_pill_button = roster_pack.button
	_roster_pill_icon = roster_pack.icon
	_roster_pill_label = roster_pack.label
	roster_pill_button.tooltip_text = "双营点将 · 拖拽调整甲队与乙队成员（T）"
	roster_pill_button.pressed.connect(toggle_dual_roster)
	team_picker.add_child(roster_pill_button)

	_team_sep = ColorRect.new()
	_team_sep.custom_minimum_size = Vector2(1, 26)
	_team_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_team_sep.color = Color("bcae92", 0.55)
	_team_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	team_picker.add_child(_team_sep)

	var oil_pack := _make_pill_icon_button("TeamOilButton", "药油", UIIcons.get_texture("oil", &"light"), 52)
	oil_button = oil_pack.button
	_oil_pill_icon = oil_pack.icon
	_oil_pill_label = oil_pack.label
	oil_button.pressed.connect(_toggle_oil_slip)
	_oil_active_dot = Control.new()
	_oil_active_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_oil_active_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_oil_active_dot.visible = false
	_oil_active_dot.draw.connect(func():
		var ds := _oil_active_dot.size
		_oil_active_dot.draw_rect(Rect2(ds.x - 9.0, 4.0, 5.0, 5.0), Color("4f9468"))
		_oil_active_dot.draw_rect(Rect2(ds.x - 8.0, 5.0, 2.0, 2.0), Color("d7f5de")))
	oil_button.add_child(_oil_active_dot)
	team_picker.add_child(oil_button)

	_charm_sep = ColorRect.new()
	_charm_sep.custom_minimum_size = Vector2(1, 26)
	_charm_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_charm_sep.color = Color("bcae92", 0.55)
	_charm_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charm_sep.visible = false
	team_picker.add_child(_charm_sep)

	var charm_pack := _make_pill_icon_button("TeamCharmButton", "符令", UIIcons.get_texture("ema", &"light"), 52)
	charm_prep_button = charm_pack.button
	_charm_pill_icon = charm_pack.icon
	_charm_pill_label = charm_pack.label
	charm_prep_button.visible = false
	charm_prep_button.pressed.connect(_open_charm_menu)
	team_picker.add_child(charm_prep_button)

	charm_prep_popup = PopupMenu.new()
	charm_prep_popup.name = "TeamCharmMenu"
	charm_prep_popup.id_pressed.connect(_on_charm_menu_selected)
	add_child(charm_prep_popup)

	_on_team_card_pressed(0)
	_team_picker_initialized = true
	_apply_region_ui_theme(0, true)


## 构造托盘统一 46px 高「图标在上 · 文字在下」像素按钮（同时保留 button.text 供无障碍与测试校验）。
func _make_pill_icon_button(node_name: String, caption: String, icon_tex: Texture2D, min_w: float) -> Dictionary:
	var btn := Button.new()
	btn.name = node_name
	btn.text = caption
	btn.custom_minimum_size = Vector2(min_w, 46)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st_col in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_disabled_color"]:
		btn.add_theme_color_override(st_col, Color(0, 0, 0, 0))
	var empty := StyleBoxEmpty.new()
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color("e5d8bc", 0.56)
	hov.set_border_width_all(0)
	hov.set_corner_radius_all(2)
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("disabled", empty)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("pressed", hov)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 2)
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.offset_top = 3
	vbox.offset_bottom = -2
	btn.add_child(vbox)

	var icon_rect := TextureRect.new()
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_rect.texture = icon_tex
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(20, 20)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(icon_rect)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = caption
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", UI.INK)
	vbox.add_child(lbl)

	return {"button": btn, "icon": icon_rect, "label": lbl}


func _toggle_oil_slip() -> void:
	if oil_slip == null or oil_button == null:
		return
	if oil_slip.visible:
		close_oil_slip()
		return
	close_dual_roster()
	close_formation()
	if chapter_popup != null and chapter_popup.visible:
		chapter_popup.hide()
	sound_requested.emit("paper", -17.0)
	var forge_snap: Dictionary = _projection.get("forge", {})
	oil_slip.open_above(oil_button, forge_snap, selected_team)


func close_oil_slip() -> void:
	if oil_slip != null and oil_slip.visible:
		oil_slip.close()


func _refresh_team_oil_button() -> void:
	if oil_button == null:
		return
	var forge_snap: Dictionary = _projection.get("forge", {})
	var team_oils: Array = forge_snap.get("team_oils", [])
	var entry: Dictionary = team_oils[selected_team] if selected_team < team_oils.size() else {}
	var active_id := String(entry.get("id", ""))
	var active_name := String(entry.get("name", ""))
	var charges := int(entry.get("charges", 0))
	var t := _active_ui_theme()
	var dark := bool(t.get("dark", false))
	var dark_ui := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark_ui else &"light"
	if not active_id.is_empty() and charges > 0:
		var lbl_txt := "余%d场" % charges
		oil_button.text = "%s·余%d" % [active_name.left(2), charges]
		if _oil_pill_icon != null:
			_oil_pill_icon.texture = ItemIcons.texture("oil_" + active_id)
		if _oil_pill_label != null:
			_oil_pill_label.text = lbl_txt
			_oil_pill_label.add_theme_color_override("font_color", Color("72e0a8") if dark else UI.GREEN)
		if _oil_active_dot != null:
			_oil_active_dot.visible = true
		oil_button.tooltip_text = CopyCatalog.EXPEDITION["oil_active_tip_fmt"] % [
			Glossary.team_name(selected_team), active_name, String(entry.get("effect_text", "")), charges]
	else:
		oil_button.text = "药油"
		if _oil_pill_icon != null:
			_oil_pill_icon.texture = UIIcons.get_texture("oil", surf)
		if _oil_pill_label != null:
			_oil_pill_label.text = "药油"
			_oil_pill_label.add_theme_color_override("font_color", Color(t.ink))
		if _oil_active_dot != null:
			_oil_active_dot.visible = false
		oil_button.tooltip_text = CopyCatalog.EXPEDITION["oil_empty_tip"]
	if oil_slip != null and oil_slip.visible:
		oil_slip.present(forge_snap, selected_team)


func _bag_owned_qty(item_id: String) -> int:
	var bag: Dictionary = _projection.get("bag", {})
	for s_raw in bag.get("slots", []):
		if s_raw is Dictionary and String(s_raw.get("kind", "")) == "item" and String(s_raw.get("id", "")) == item_id:
			return int(s_raw.get("qty", 0))
	return 0


func _open_charm_menu() -> void:
	if charm_prep_popup == null or charm_prep_button == null:
		return
	var charms: Dictionary = (_projection.get("bag", {}) as Dictionary).get("charms", {})
	var defs := [
		{"id": "fortune_omamori", "name": Glossary.ITEMS["fortune_omamori"], "wins_key": "fortune_wins", "desc": "金木 +35%（+3 胜）"},
		{"id": "swift_edict", "name": Glossary.ITEMS["swift_edict"], "wins_key": "edict_wins", "desc": "赠专属材 · 珍玩翻倍（+3 胜）"},
		{"id": "war_drum_order", "name": Glossary.ITEMS["war_drum_order"], "wins_key": "drum_wins", "desc": "胜局护油不扣次（+3 胜）"},
	]
	charm_prep_popup.clear()
	for i in defs.size():
		var d: Dictionary = defs[i]
		var iid := String(d.id)
		var qty := _bag_owned_qty(iid)
		var active_w := int(charms.get(String(d.wins_key), 0))
		var status_s := ("生效余 %d · 持 %d" % [active_w, qty]) if active_w > 0 else ("行囊持 %d" % qty)
		charm_prep_popup.add_item("%s（%s）· %s" % [String(d.name), status_s, String(d.desc)], i)
		charm_prep_popup.set_item_metadata(i, iid)
		charm_prep_popup.set_item_disabled(i, qty <= 0 or active_w >= BagShop.MAX_CHARM_WINS)
	charm_prep_popup.add_separator()
	charm_prep_popup.add_item("前往万屋采买符令 →", 99)
	charm_prep_popup.set_item_metadata(charm_prep_popup.item_count - 1, "__shop__")
	var r := charm_prep_button.get_global_rect()
	charm_prep_popup.position = Vector2i(int(r.position.x), int(r.position.y - 132.0))
	charm_prep_popup.popup()


func _on_charm_menu_selected(id: int) -> void:
	if charm_prep_popup == null:
		return
	var idx := charm_prep_popup.get_item_index(id)
	if idx < 0:
		return
	var meta := String(charm_prep_popup.get_item_metadata(idx))
	if meta == "__shop__":
		shop_requested.emit("staples")
	elif not meta.is_empty():
		sound_requested.emit("seal", -14.0)
		bag_item_use_requested.emit(meta)


func _refresh_team_charm_button() -> void:
	if charm_prep_button == null or _charm_sep == null:
		return
	var charms: Dictionary = (_projection.get("bag", {}) as Dictionary).get("charms", {})
	var fw := int(charms.get("fortune_wins", 0))
	var ew := int(charms.get("edict_wins", 0))
	var dw := int(charms.get("drum_wins", 0))
	var owned_total := _bag_owned_qty("fortune_omamori") + _bag_owned_qty("swift_edict") + _bag_owned_qty("war_drum_order")
	var active_parts: Array[String] = []
	if fw > 0:
		active_parts.append("招财·余%d" % fw)
	if ew > 0:
		active_parts.append("寻珍·余%d" % ew)
	if dw > 0:
		active_parts.append("鼓令·余%d" % dw)
	var show_btn := (not active_parts.is_empty()) or (owned_total > 0)
	charm_prep_button.visible = show_btn
	_charm_sep.visible = show_btn
	if not show_btn:
		return
	var t := _active_ui_theme()
	var dark := bool(t.get("dark", false))
	var dark_ui := bool(t.get("dark", false))
	var surf: StringName = &"dark" if dark_ui else &"light"
	if _charm_pill_icon != null:
		_charm_pill_icon.texture = ItemIcons.texture("fortune_omamori") if not active_parts.is_empty() else UIIcons.get_texture("ema", surf)
	if active_parts.size() == 1:
		charm_prep_button.text = active_parts[0]
		if _charm_pill_label != null:
			_charm_pill_label.text = active_parts[0].split("·")[-1]
			_charm_pill_label.add_theme_color_override("font_color", Color("f4cc72") if dark else UI.SEAL)
	elif active_parts.size() > 1:
		charm_prep_button.text = "符令·%d" % active_parts.size()
		if _charm_pill_label != null:
			_charm_pill_label.text = "符令·%d" % active_parts.size()
			_charm_pill_label.add_theme_color_override("font_color", Color("f4cc72") if dark else UI.SEAL)
	else:
		charm_prep_button.text = "符令"
		if _charm_pill_label != null:
			_charm_pill_label.text = "符令"
			_charm_pill_label.add_theme_color_override("font_color", Color(t.ink))
	var tip_lines: Array[String] = []
	if not active_parts.is_empty():
		tip_lines.append("当前生效：" + " / ".join(active_parts))
	if owned_total > 0:
		tip_lines.append("行囊可启用符令共 %d 件（点击一键佩带）" % owned_total)
	charm_prep_button.tooltip_text = "\n".join(tip_lines)


func _draw_team_icon_overlay(overlay: Control, team_idx: int) -> void:
	var t := _active_ui_theme()
	var dark := bool(t.get("dark", false))
	var active := (team_idx == selected_team)
	var accent := (Color("f0765a") if dark else Color("b43726")) if team_idx == 0 else (Color("68b8ea") if dark else Color("2e5673"))
	var teams: Array = _projection.get("teams", [])
	var count := 0
	var cap := 5
	if team_idx < teams.size() and teams[team_idx] is Dictionary:
		var tinfo: Dictionary = teams[team_idx]
		count = int(tinfo.get("count", 0))
		cap = maxi(1, int(tinfo.get("cap", 5)))
	else:
		count = party_entries.size() if active else 0
	# 底部微缩编队人数点阵（清晰表达几人已入阵）
	var pips := mini(5, cap)
	var dot := 3.0
	var gap := 3.0
	var total_w := float(pips) * dot + float(pips - 1) * gap
	var start_x := roundf((overlay.size.x - total_w) * 0.5)
	var y := 35.0
	for k in pips:
		var px := start_x + float(k) * (dot + gap)
		if k < count:
			overlay.draw_rect(Rect2(px, y, dot, dot), accent if active else Color(t.muted))
		else:
			overlay.draw_rect(Rect2(px, y, dot, dot), Color(t.bead_empty))
			overlay.draw_rect(Rect2(px + 1.0, y + 1.0, 1.0, 1.0), Color(t.bead_core))
	# 选中态底部 2px 专属色条
	if active:
		overlay.draw_rect(Rect2(6.0, overlay.size.y - 2.0, overlay.size.x - 12.0, 2.0), accent)
	# 后台作战或布阵星火（右上角 5×5 像素朱金小钻）
	if team_snaps.has(team_idx):
		var sx := overlay.size.x - 7.0
		var sy := 5.0
		var spark_col := Color("d96b2b") if String(team_snaps[team_idx].get("phase", "")) != "deploy" else Color("c9a45c")
		overlay.draw_rect(Rect2(sx - 1.0, sy, 3.0, 1.0), spark_col)
		overlay.draw_rect(Rect2(sx, sy - 1.0, 1.0, 3.0), spark_col)
		overlay.draw_rect(Rect2(sx, sy, 1.0, 1.0), Color("fff4d4"))


func _refresh_team_icons() -> void:
	var teams: Array = _projection.get("teams", [])
	for i in mini(team_cards.size(), _team_icon_rects.size()):
		var active := (i == selected_team)
		_team_icon_rects[i].texture = MapChrome.team_banner_texture(i, active)
		_team_icon_rects[i].modulate.a = 1.0 if active else 0.78
		if i < _team_overlay_nodes.size():
			_team_overlay_nodes[i].queue_redraw()
		var tname := Glossary.team_name(i)
		var count := 0
		var cap := 5
		if i < teams.size() and teams[i] is Dictionary:
			count = int(teams[i].get("count", 0))
			cap = maxi(1, int(teams[i].get("cap", 5)))
		var state_note := ""
		if team_snaps.has(i):
			var ph := String(team_snaps[i].get("phase", ""))
			state_note = " · 布阵中" if ph == "deploy" else " · 作战中"
		elif count == 0:
			state_note = " · 空编（点此展开点将卷）"
		elif active:
			state_note = " · 再点展开点将卷"
		team_cards[i].tooltip_text = "%s · %d/%d 人%s" % [tname, count, cap, state_note]

func _on_team_card_pressed(index: int) -> void:
	if _team_picker_initialized and index == selected_team:
		toggle_dual_roster()
		return
	_set_selected_team(index, true)

func _on_tab_viewed(index: int) -> void:
	# 单队处于战前布阵态时点击左上「← 返回舆图」直接取消布阵并解锁编队，不留僵尸布阵态
	if index == -1 and viewing_team >= 0 and team_snaps.size() == 1:
		var cur_snap: Dictionary = team_snaps.get(viewing_team, {})
		if String(cur_snap.get("phase", "")) == "deploy":
			deployment_cancel_requested.emit()
			return
	# 点了一个已经没有战场的队（比如刚结算完返回地图）：退回地图，不要显示空战场。
	viewing_team = index if index < 0 or team_snaps.has(index) else -1
	if viewing_team >= 0:
		_set_selected_team(viewing_team, false)
	_refresh_tabs()
	_render_view()
	# 主动点开一支有战报的队伍 = 玩家就是要看那份战报，焦点直接给它主操作。
	if viewing_team >= 0:
		battle_layer.call_deferred("focus_settlement")

func focus_team(index: int) -> void:
	if not team_snaps.has(index):
		return
	_on_tab_viewed(index)

func _set_selected_team(index: int, announce: bool) -> void:
	var next_team := clampi(index, 0, Data.EXPEDITION_TEAMS - 1)
	if next_team != selected_team:
		close_formation()
	selected_team = next_team
	if selected_team < team_cards.size():
		team_cards[selected_team].set_pressed_no_signal(true)
	_refresh_team_icons()
	if not _projection.is_empty():
		_party_signature=""
		present_party(_projection)
	_render_map();_render_preparation();_refresh_tabs()
	if announce: team_selected.emit(selected_team)

## 标签内容全部从"这一队有没有战场"推出来，不另存一套状态：
## 单队在战场中时精简为单一「← 舆图（挂机）」或「← 返回舆图」，双队并行时展开紧凑队签。
func _refresh_tabs() -> void:
	if team_tabs==null: return
	var keep: Array=[-1]
	var in_battle := viewing_team >= 0 and team_snaps.has(viewing_team)
	var single_in_battle := in_battle and team_snaps.size() == 1
	if single_in_battle:
		var cur_snap: Dictionary = team_snaps.get(viewing_team, {})
		if String(cur_snap.get("phase", "")) == "deploy":
			team_tabs.set_tab(-1, "← 舆图", false, CopyCatalog.EXPEDITION["cancel_deploy_tip"])
		else:
			team_tabs.set_tab(-1, "← 舆图", false, CopyCatalog.EXPEDITION["background_battle_tip"])
		team_tabs.drop_extra(keep)
		team_tabs.select(viewing_team)
		team_tabs.visible = true
		_position_team_tabs()
		return
	team_tabs.set_tab(-1, "舆图", false, "回到舆图，选择关卡")
	for team_index in team_snaps.keys():
		var snap: Dictionary = team_snaps[team_index]
		var settlement: Dictionary = snap.get("settlement", {})
		var label: String = Glossary.team_name(team_index)
		var tip := label
		if String(snap.get("phase", "")) == "deploy":
			label += " · 布阵"
			tip = str(snap.get("stage_name", "")) + " · 战前排兵布阵"
		elif settlement.is_empty():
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
	team_tabs.visible = not team_snaps.is_empty()
	_position_team_tabs()
	_refresh_team_icons()

func _arrange() -> void:
	if dashboard == null or not is_inside_tree(): return
	var portrait_size := Vector2(62, 74)
	formation.set_portrait_size(portrait_size)
	party_grid.columns = maxi(1, party_cards.size())
	party_grid.add_theme_constant_override("h_separation", 6)
	for card in party_cards:
		card.custom_minimum_size = portrait_size
	preparation_row.add_theme_constant_override("separation", 16)
	map_view.custom_minimum_size.y = 160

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
	if locations.is_empty() or (not selected_id.is_empty() and selected_id != previous):
		_locked_preview = {}
	if _departing and previous != str(_selected_details.get("id", "")): _cancel_departure()
	_refresh_chapter_bar()
	_show_stage()

var _codex_monsters: Dictionary = {}
var enemy_preview_row: HBoxContainer

func present_codex(data: Dictionary) -> void:
	_codex_monsters = data.get("monsters", {}).duplicate(true)
	var entry := _locked_preview if not _locked_preview.is_empty() else _selected_details
	if not entry.is_empty():
		_refresh_enemy_strip(entry)

func _refresh_enemy_strip(entry: Dictionary) -> void:
	if enemy_strip == null:
		return
	for child in enemy_strip.get_children():
		enemy_strip.remove_child(child)
		child.queue_free()
	var visuals: Array = entry.get("enemy_visuals", [])
	enemy_strip.visible = not visuals.is_empty()
	if visuals.is_empty():
		return
	var limit := mini(4, visuals.size())
	var shown_visuals := visuals.slice(0, limit)
	# 同关敌阵预览共用同一像素密度倍率，保留魔物原画真实体型高矮差（如巨像与沼鼠同颗粒粗细）
	var shared_enemy_scale := PixelActor.shared_pixel_scale(_library, shown_visuals, Vector2(38.0, 34.0), 54.0, 0.85, 0.30, 0.05)
	var is_duel := bool(entry.get("duel", false))
	var names_by_visual := {}
	for meta in entry.get("enemy_entries", []):
		if meta is Dictionary:
			names_by_visual[String(meta.get("visual", ""))] = String(meta.get("name", ""))
	for i in limit:
		var visual := str(visuals[i])
		var slot := Button.new()
		slot.name = "EnemyPreview_" + visual.replace("/", "_")
		var is_boss := is_duel and i == 0
		var m_info: Dictionary = _codex_monsters.get(visual, {})
		var seen := bool(m_info.get("seen", false)) or bool(m_info.get("defeated", false))
		var masked := not seen
		var group := visual.get_slice("/", 1)
		var is_human := visual.begins_with("Humans/")

		# Clean frameless recessed specimen pocket adapting to current region theme.
		var t := _active_ui_theme()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(t.pocket)
		box.set_border_width_all(0)
		box.set_corner_radius_all(3)
		box.shadow_size = 1
		box.shadow_offset = Vector2(0, 1)
		box.shadow_color = Color(t.shadow)
		box.set_content_margin_all(0)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var s := box.duplicate()
			if st == "hover":
				s.bg_color = Color(t.pocket_hover)
				s.shadow_size = 3
				s.shadow_offset = Vector2(0, 2)
			elif st == "pressed" or st == "hover_pressed":
				s.bg_color = Color(t.chip_active)
			slot.add_theme_stylebox_override(st, s)
		slot.custom_minimum_size = Vector2(48, 44)
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var monster_name := String(names_by_visual.get(visual, _library.title(visual)))
		slot.tooltip_text = ("%s%s · 点击查看图鉴" % [monster_name, "（区域首领）" if is_boss else ""]) if seen else ("未知%s · 点击查看图鉴线索" % ("首领" if is_boss else "魔物"))

		# Exact CodexHabitat pixel lineage background (100% unified with CodexCard!).
		var habitat_rect := TextureRect.new()
		habitat_rect.name = "HabitatBackdrop"
		habitat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		habitat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		habitat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		habitat_rect.stretch_mode = TextureRect.STRETCH_SCALE
		habitat_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		habitat_rect.offset_left = 1.0
		habitat_rect.offset_right = -1.0
		habitat_rect.offset_top = 1.0
		habitat_rect.offset_bottom = -1.0
		habitat_rect.texture = Habitat.card_texture(group, is_human, masked, false)
		habitat_rect.modulate = Color(t.habitat_tint) if t.has("habitat_tint") else Color.WHITE
		slot.add_child(habitat_rect)

		# Exact CodexCard PixelActor framing (ground_ratio = 0.84, calm at rest, wakes softly on hover!).
		var actor := PixelActor.new()
		actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		actor.offset_left = 1.0
		actor.offset_right = -1.0
		actor.offset_top = 1.0
		actor.offset_bottom = -1.0
		actor.focus_idle_camera = true
		actor.preserve_relative_size = false
		actor.uniform_pixel_scale = shared_enemy_scale
		actor.ground_ratio = 0.88
		actor.set_visual(_library, visual)
		actor.set_motion_enabled(false)
		actor.modulate = Color.WHITE if seen else CodexCard.SILHOUETTE_TINT
		slot.add_child(actor)
		slot.mouse_entered.connect(func(): actor.set_motion_enabled(_motion_enabled and seen))
		slot.mouse_exited.connect(func(): actor.set_motion_enabled(false))

		if is_boss:
			# Subtle gilded bottom line marking the regional boss (matches CodexCard selected bar language).
			var boss_bar := ColorRect.new()
			boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			boss_bar.color = Color("cfa14b")
			boss_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			boss_bar.offset_left = 6.0
			boss_bar.offset_right = -6.0
			boss_bar.offset_top = -2.0
			boss_bar.offset_bottom = 0.0
			slot.add_child(boss_bar)

		if masked:
			var q := Label.new()
			q.text = "?"
			q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			UI.Typography.apply(q, &"display")
			q.add_theme_font_size_override("font_size", 14)
			q.add_theme_color_override("font_color", Color("f7eed7"))
			q.add_theme_color_override("font_shadow_color", Color(0.08, 0.06, 0.04, 0.78))
			q.add_theme_constant_override("shadow_offset_x", 0)
			q.add_theme_constant_override("shadow_offset_y", 1)
			q.add_theme_constant_override("shadow_outline_size", 3)
			slot.add_child(q)
		slot.pressed.connect(func(): codex_monster_requested.emit(visual))
		enemy_strip.add_child(slot)

func _show_stage() -> void:
	var previewing := not _locked_preview.is_empty()
	var entry := _locked_preview if previewing else _selected_details
	if war_letter != null:
		war_letter.visible = not entry.is_empty()
	if war_letter_badge != null:
		if not previewing and bool(entry.get("duel", false)):
			war_letter_badge.text = "决斗"
			war_letter_badge.visible = true
		else:
			war_letter_badge.text = ""
			war_letter_badge.visible = false
	if preview_exit_button != null:
		preview_exit_button.visible = previewing and not _selected_details.is_empty()
	stage_name.text = ("%s（未解锁）" % str(entry.get("label", ""))) if previewing else str(entry.get("label", "选择关卡"))
	stage_seal.text = str(entry.get("terrain_name", ""))
	# 地形直见于地图画面，关札内隐藏冗余地形名（保留 text 与悬停提示减轻阅读负担）
	stage_seal.visible = false
	stage_name.tooltip_text = stage_seal.text
	wave_count.visible = not entry.is_empty()
	var reward: Dictionary = entry.get("reward", {})
	reward_label.visible = not reward.is_empty()
	_refresh_enemy_strip(entry)
	if entry.is_empty():
		stage_seal.text = ""
		stage_seal.tooltip_text = ""
		reward_label.set_value("")
		start_button.text = "启程"
		_start_button_mode = "start"
		_refresh_start_button_theme()
		return
	wave_count.text = "%d波" % int(entry.get("waves", 1))
	stage_seal.tooltip_text = stage_seal.text
	wave_count.tooltip_text = str(entry.get("description", ""))
	var cleared := bool(entry.get("cleared", false))
	if not reward.is_empty():
		var amounts := {"gold": int(reward.get("gold", 0)), "wood": int(reward.get("wood", 0))}
		if int(reward.get("metals", 0)) > 0: amounts.metals = int(reward.metals)
		reward_label.set_amounts(amounts, "")
		reward_label.tooltip_text = "首次通关奖励（尚未解锁）" if previewing else ("重复挑战奖励" if cleared else "首次通关奖励")
	if previewing:
		status.text = str(entry.get("reason", "尚未解锁"))
		status.tooltip_text = status.text
		status.visible = true
		start_button.text = "未解锁"
		_start_button_mode = "retry"
		_refresh_start_button_theme()
	else:
		status.visible = not status.text.is_empty()
		start_button.text = "再战" if cleared else "出征"
		UI.button_icon(start_button, "retry" if cleared else "start", 18)
		_start_button_mode = "retry" if cleared else "start"
		_refresh_start_button_theme()
	if war_letter != null:
		_pin_war_letter_top_right()
		call_deferred("_pin_war_letter_top_right")

func _pin_war_letter_top_right() -> void:
	if war_letter == null or map_view == null:
		return
	var min_sz := war_letter.get_combined_minimum_size()
	var w := maxf(184.0, ceilf(min_sz.x))
	var h := maxf(64.0, ceilf(min_sz.y))
	war_letter.anchor_left = 1.0
	war_letter.anchor_right = 1.0
	war_letter.anchor_top = 0.0
	war_letter.anchor_bottom = 0.0
	war_letter.offset_right = -18.0
	war_letter.offset_left = -18.0 - w
	war_letter.offset_top = 16.0
	war_letter.offset_bottom = 16.0 + h

func _toggle_formation() -> void:
	toggle_dual_roster()

func open_dual_roster(hint := "") -> void:
	if dual_roster == null or battle_running or _departing:
		return
	if chapter_popup != null and chapter_popup.visible:
		chapter_popup.hide()
	close_oil_slip()
	close_formation()
	sound_requested.emit("paper", -16.0)
	dual_roster.open(_projection, selected_team)
	if not hint.is_empty():
		dual_roster.show_feedback(hint)

func close_dual_roster() -> void:
	if dual_roster != null and dual_roster.visible:
		dual_roster.close()

func toggle_dual_roster() -> void:
	if dual_roster == null or battle_running:
		return
	if dual_roster.visible:
		close_dual_roster()
	else:
		open_dual_roster()

func close_formation() -> void:
	if formation.visible:
		formation.close()
		team_button.set_pressed_no_signal(false)
		sound_requested.emit("paper", -18.0)

func handle_back() -> bool:
	if battle_running:
		if battle_layer != null and battle_layer.has_method("is_deploying") and battle_layer.is_deploying():
			deployment_cancel_requested.emit()
			sound_requested.emit("paper", -18.0)
			return true
		if battle_layer != null and battle_layer.has_method("disarm_retreat_if_armed") and battle_layer.disarm_retreat_if_armed():
			return true
		return false
	if oil_slip != null and oil_slip.visible:
		close_oil_slip()
		sound_requested.emit("paper", -18.0)
		return true
	if dual_roster != null and dual_roster.visible:
		close_dual_roster()
		return true
	if chapter_popup != null and chapter_popup.visible:
		chapter_popup.hide()
		sound_requested.emit("paper", -18.0)
		return true
	if not _locked_preview.is_empty():
		_locked_preview = {}
		_show_stage()
		_refresh_buttons()
		sound_requested.emit("paper", -18.0)
		return true
	if formation.visible:
		close_formation()
		team_button.grab_focus()
		return true
	return false

func request_start_if_ready() -> bool:
	if battle_running or formation.visible or (dual_roster != null and dual_roster.visible) or not _locked_preview.is_empty():
		return false
	if chapter_popup != null and chapter_popup.visible:
		return false
	if start_button == null or not start_button.visible or start_button.disabled:
		return false
	_request_start()
	return true

func _on_reserve_hovered(id: String, entered: bool) -> void:
	if not formation.selected_id.is_empty():
		return
	var target_slot := -1
	if entered and not id.is_empty():
		for i in party_cards.size():
			if party_cards[i].member_id.is_empty():
				target_slot = i
				break
	for i in party_cards.size():
		if party_cards[i] is DeploymentCard:
			(party_cards[i] as DeploymentCard).set_invite_glow(i == target_slot)

func _on_formation_selection_changed(id: String) -> void:
	var has_sel := not id.is_empty()
	for card in party_cards:
		if card is DeploymentCard:
			(card as DeploymentCard).set_invite_glow(has_sel)

func _on_formation_drag_active(active: bool) -> void:
	for card in party_cards:
		if card is DeploymentCard:
			(card as DeploymentCard).set_invite_glow(active or not formation.selected_id.is_empty())

func _quick_toggle_member(id: String) -> void:
	if id.is_empty():
		return
	for entry in party_entries:
		if str(entry.get("id", "")) == id:
			party_remove_requested.emit(id)
			return
	for i in party_cards.size():
		if party_cards[i].member_id.is_empty():
			party_slot_requested.emit(id, i)
			return

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and is_visible_in_tree():
		if event.keycode == KEY_ESCAPE:
			if handle_back():
				get_viewport().set_input_as_handled()
				return
		elif not battle_running and event.keycode == KEY_T:
			var focus_t := get_viewport().gui_get_focus_owner()
			if not (focus_t is LineEdit or focus_t is TextEdit):
				toggle_dual_roster()
				get_viewport().set_input_as_handled()
				return
		elif not battle_running and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if not formation.visible and (dual_roster == null or not dual_roster.visible) and (chapter_popup == null or not chapter_popup.visible) and _locked_preview.is_empty():
				if not start_button.disabled:
					var focus := get_viewport().gui_get_focus_owner()
					if focus == null or focus == map_view or map_view.is_ancestor_of(focus) or focus == start_button:
						_request_start()
						get_viewport().set_input_as_handled()
						return
	if chapter_popup != null and chapter_popup.visible and event is InputEventMouseButton and event.pressed:
		var at: Vector2 = event.position
		if not chapter_popup.get_global_rect().has_point(at) and not chapter_bar.get_global_rect().has_point(at):
			chapter_popup.hide()
	if oil_slip != null and oil_slip.visible and event is InputEventMouseButton and event.pressed:
		var at_oil: Vector2 = event.position
		if not oil_slip.get_global_rect().has_point(at_oil) and (oil_button == null or not oil_button.get_global_rect().has_point(at_oil)):
			close_oil_slip()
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
		party_member_requested.emit(String(party_entries[slot].id))
	else:
		_toggle_formation()


func present_party(projection: Dictionary) -> void:
	_projection = projection
	if dual_roster != null:
		dual_roster.present(projection, selected_team)
	_refresh_team_oil_button()
	_refresh_team_charm_button()
	_refresh_active_charm(projection.get("camp_npcs", {}).get("active_charm", {}))
	# 编队网格显示的是**选中那一队**的成员，不是"全部出战成员"。
	var teams: Array = projection.get("teams", [])
	var row: Dictionary = teams[selected_team] if selected_team < teams.size() else {}
	var deployed: Array = row.get("ids", projection.get("party", []))
	var limit := int(row.get("cap", projection.get("party_limit", deployed.size())))
	var cost := int(row.get("cost", projection.get("party_cost", 0)))
	var budget := int(row.get("budget", projection.get("party_budget", 0)))
	var locked := bool(row.get("locked", false))
	var other_busy := {}
	for t in teams.size():
		if t == selected_team:
			continue
		var label := str(teams[t].get("label", Glossary.team_name(t)))
		for mid in teams[t].get("ids", []):
			other_busy[str(mid)] = label
	var owned: Array = []
	for id in projection.get("members", {}):
		var data: Dictionary = projection.members[id]
		if not data.get("owned", false): continue
		var hero: Dictionary = data.hero
		owned.append({"id": id, "name": hero.name, "job": hero.job,
			"visual": str(hero.get("visual_id", "")), "level": int(data.member.get("level", 1)),
			"busy": str(other_busy.get(str(id), ""))})
	var entries: Array = []
	for id in deployed:
		var data: Dictionary = projection.get("members", {}).get(id, {})
		if data.is_empty():
			continue
		var hero: Dictionary = data.hero
		entries.append({"id": id, "name": hero.name, "job": hero.job,
			"visual": str(hero.get("visual_id", "")), "level": int(data.member.get("level", 1))})
	var signature := JSON.stringify([owned, entries, limit, cost, budget, selected_team, locked])
	if signature == _party_signature: return
	_party_signature = signature
	if _departing and party_entries != entries: _cancel_departure()
	party_entries = entries
	if locked:
		close_formation()
	formation.present(owned, deployed)
	formation.set_budget(cost, budget)
	while party_cards.size() > limit:
		party_cards.pop_back().free()
	while party_cards.size() < limit:
		var card := DeploymentCard.new()
		card.toggle_mode = false
		card.set_meta("ui_allow_caption_trim", true)
		var slot := party_cards.size()
		card.slot_index = slot
		card.slot_role = SLOT_ROLES[slot] if slot < SLOT_ROLES.size() else "预备"
		card.pressed.connect(_slot_pressed.bind(slot))
		card.right_clicked.connect(func(id): party_remove_requested.emit(id))
		card.drag_removed.connect(func(id):
			sound_requested.emit("wood", -16.0)
			party_remove_requested.emit(id))
		card.shelf = formation
		card.member_dropped.connect(func(id): party_slot_requested.emit(id, slot))
		party_grid.add_child(card)
		party_cards.append(card)
		card.set_motion_enabled(_motion_enabled)
	for i in limit:
		var card = party_cards[i]
		var entry: Dictionary = entries[i] if i < entries.size() else {}
		card.slot_index = i
		card.slot_role = SLOT_ROLES[i] if i < SLOT_ROLES.size() else "预备"
		card.member_id = str(entry.get("id", ""))
		card.set_cover("")
		card.caption.text = str(entry.get("name", "＋"))
		card.status.text = ""
		card.tooltip_text = "槽位 %d · %s（点击入阵）" % [i + 1, card.slot_role]
		if not entry.is_empty():
			card.set_cover(entry.visual)
			card.status.text = "Lv.%d" % entry.level
			card.tooltip_text = "%s · %d级%s（%s）\n拖动换位 · 拖出撤下 · 左键详情" % [entry.name, entry.level, entry.job, card.slot_role]
		card._arrange()
	party_count.text = "%d / %d%s" % [entries.size(), limit, " · 远征中" if locked else ""]
	party_empty.visible = entries.is_empty()
	party_grid.visible = limit > 0
	team_button.disabled = locked
	team_button.tooltip_text = CopyCatalog.EXPEDITION["formation_locked_tip"] if locked else CopyCatalog.EXPEDITION["formation_toggle_tip"]
	_refresh_team_icons()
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
	settlement_state_changed.emit(bool(snapshot.get("finished", false)))
	if battle_running:
		close_formation()
		close_dual_roster()
		close_oil_slip()
		map_view.hide()
	else:
		map_view.visible = not (maintenance_mode and not provider_available)
	_position_team_tabs()
	_refresh_maintenance_layout()
	_sync_ambient_audio()
func _build_maintenance() -> void:
	maintenance_banner=PanelContainer.new();maintenance_banner.visible=false
	maintenance_banner.add_theme_stylebox_override("panel",UI.ornament("fdf3e2","c9a25e",10))
	full_view.add_child(maintenance_banner);full_view.move_child(maintenance_banner,0)
	var column:=VBoxContainer.new();maintenance_banner.add_child(column)
	var title:=Label.new();title.text="远征暂未开放";title.add_theme_font_size_override("font_size",17);column.add_child(title)
	var body:=Label.new();body.text=CopyCatalog.EXPEDITION["stage_locked_hint"];body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;body.add_theme_constant_override("line_spacing",4);column.add_child(body)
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
	arena_host.custom_minimum_size.y=56 if unavailable else 96
	_arrange()
func set_provider_available(value: bool, _team_index := 0) -> void:
	provider_available=value
	if not value:
		close_formation()
		close_dual_roster()
		close_oil_slip()
		_cancel_departure()
		team_maps.clear();team_prep.clear();team_snaps.clear()
		selected_team=0;viewing_team=-1
		_render_map();_render_view();reset_preparation()
	else:
		map_view.visible=not battle_running
	map_view.set_available(value);_refresh_chapter_bar();_refresh_tabs();_refresh_maintenance_layout();_refresh_buttons()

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
	selection_valid=bool(data.valid)
	if _locked_preview.is_empty():
		status.text=str(data.reason)
		status.tooltip_text=str(data.reason)
		status.visible = not selection_valid and dashboard.visible and not _selected_details.is_empty()
	stage_name.tooltip_text = str(data.stage) + "\n" + str(data.team)
	if not selection_valid and _departing:_cancel_departure()
	_refresh_buttons()

func reset_preparation() -> void:
	_locked_preview = {}
	close_formation()
	_cancel_departure()
	team_prep.clear()
	_render_preparation()
func set_compact(value: bool) -> void:
	full_view.visible=not value;compact_view.visible=value
func set_motion_enabled(value: bool) -> void:
	_motion_enabled=value
	if map_view!=null:map_view.set_motion_enabled(value)
	if dual_roster != null:
		dual_roster.set_motion_enabled(value)
	if oil_slip != null:
		oil_slip.set_motion_enabled(value)
	for card in party_cards:card.set_motion_enabled(value)
	if enemy_strip != null:
		for slot in enemy_strip.get_children():
			for child in slot.get_children():
				if child.has_method("set_motion_enabled"):
					child.set_motion_enabled(value)
	if loading_roster_strip != null:
		for child in loading_roster_strip.get_children():
			if child.has_method("set_motion_enabled"):
				child.set_motion_enabled(value)
	if is_instance_valid(battle_layer):battle_layer.set_motion_enabled(value)
	if is_instance_valid(_charm_pendant):_charm_pendant.set_motion_enabled(value)


func _build_active_charm_badge() -> void:
	if arena_host == null or _charm_holder != null:
		return
	_charm_holder = Control.new()
	_charm_holder.name = "ExpeditionOmamoriHolder"
	_charm_holder.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_charm_holder.offset_left = -68.0
	_charm_holder.offset_top = 10.0
	_charm_holder.offset_right = -12.0
	_charm_holder.offset_bottom = 68.0
	_charm_holder.z_index = MAP_OVERLAY_Z
	_charm_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charm_holder.visible = false
	arena_host.add_child(_charm_holder)

	_charm_pendant = ArtifactBtn.new()
	_charm_pendant.name = "ActiveOmamoriPendant"
	_charm_pendant.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_charm_pendant.pixel_scale = 1.15
	_charm_pendant.grounded_plaque = false
	_charm_pendant.hover_detail_changed.connect(func(_b: Button, active: bool):
		_charm_hovered = active
		if is_instance_valid(_charm_slip):
			_charm_slip.queue_redraw())
	_charm_holder.add_child(_charm_pendant)

	_charm_slip = Control.new()
	_charm_slip.name = "OmamoriHoverSlip"
	_charm_slip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_charm_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_charm_slip.z_index = 12
	_charm_slip.draw.connect(_draw_charm_slip)
	_charm_holder.add_child(_charm_slip)


func _refresh_active_charm(charm: Dictionary) -> void:
	_active_charm_data = charm if charm is Dictionary else {}
	if _charm_holder == null or _charm_pendant == null:
		return
	var active := bool(_active_charm_data.get("active", false))
	_charm_holder.visible = active
	if not active:
		return
	var pal := "%s|%s" % [
		String(_active_charm_data.get("palette_main", "b53e2e")),
		String(_active_charm_data.get("palette_trim", "f4d47c")),
	]
	_charm_pendant.configure_artifact("omamori_charm", "", "", Color("f7dc8e"), "", pal, null, [])
	_charm_pendant.set_motion_enabled(_motion_enabled)
	if is_instance_valid(_charm_slip):
		_charm_slip.queue_redraw()


func _draw_charm_slip() -> void:
	if not _charm_hovered or not bool(_active_charm_data.get("active", false)):
		return
	var font := UI.Typography.CAPTION
	if font == null:
		return
	var title := "%s · %s" % [String(_active_charm_data.get("npc_name", "")), String(_active_charm_data.get("title", "送行御守"))]
	var desc := String(_active_charm_data.get("summary", ""))
	var w1 := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var w2 := font.get_string_size(desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var bw := maxf(w1, w2) + 20.0
	var bh := 38.0
	var bx := -bw - 6.0
	var by := 12.0
	var paper := Color("f7f0df")
	_charm_slip.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.06, 0.03, 0.01, 0.30))
	_charm_slip.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper)
	_charm_slip.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper)
	_charm_slip.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, 2.0), Color("d9ad52"))
	_charm_slip.draw_string(font, Vector2(bx + 10.0, by + 16.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("34291f"))
	_charm_slip.draw_string(font, Vector2(bx + 10.0, by + 31.0), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("73624e"))
func _selected_team_locked() -> bool:
	var teams: Array = _projection.get("teams", [])
	return selected_team < teams.size() and bool(teams[selected_team].get("locked", false))

func _refresh_buttons() -> void:
	var team_locked := _selected_team_locked()
	team_button.disabled=not provider_available or _departing or team_locked
	team_button.tooltip_text = CopyCatalog.EXPEDITION["formation_locked_tip"] if team_locked else CopyCatalog.EXPEDITION["formation_toggle_tip"]
	if roster_pill_button != null:
		roster_pill_button.disabled = not provider_available or _departing
	var empty_team_guide := (
		provider_available and not _departing and _locked_preview.is_empty()
		and not _selected_details.is_empty() and not _projection.is_empty()
		and party_entries.is_empty() and not team_locked and dual_roster != null
	)
	start_button.disabled = (not empty_team_guide) and (not provider_available or not selection_valid or _departing or not _locked_preview.is_empty())
	start_button.tooltip_text = ("%s尚未编入成员，点击展开双营点将卷" % Glossary.team_name(selected_team)) if empty_team_guide else (status.text if start_button.disabled else CopyCatalog.EXPEDITION["enter_battle_tip"])
	for card in party_cards:card.disabled=not provider_available or _departing

func _build_loading() -> void:
	loading_overlay=ColorRect.new();loading_overlay.color=Color(0.93, 0.89, 0.79, 0.94);loading_overlay.z_index=MAP_OVERLAY_Z+2
	arena_host.add_child(loading_overlay);loading_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new();loading_overlay.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var panel:=PanelContainer.new();panel.custom_minimum_size=Vector2(300,0);panel.add_theme_stylebox_override("panel",UI.ornament("f2ead7","866d4e",18,"panel","folio"));center.add_child(panel)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",10);panel.add_child(column)
	loading_title=Label.new();loading_title.text="整备行装";UI.Typography.apply(loading_title, &"heading");loading_title.add_theme_color_override("font_color", UI.INK);column.add_child(loading_title)
	loading_roster_strip=HBoxContainer.new();loading_roster_strip.add_theme_constant_override("separation",6);loading_roster_strip.alignment=BoxContainer.ALIGNMENT_CENTER;column.add_child(loading_roster_strip)
	loading_status=Label.new();UI.Typography.apply(loading_status, &"caption");loading_status.add_theme_color_override("font_color", UI.MUTED);column.add_child(loading_status)
	loading_progress=ProgressBar.new();loading_progress.show_percentage=false;loading_progress.custom_minimum_size.y=4
	var pbg := StyleBoxFlat.new();pbg.bg_color = Color("dcd0b6");pbg.set_corner_radius_all(2)
	var pfill := StyleBoxFlat.new();pfill.bg_color = UI.GOLD;pfill.set_corner_radius_all(2)
	loading_progress.add_theme_stylebox_override("background", pbg)
	loading_progress.add_theme_stylebox_override("fill", pfill)
	column.add_child(loading_progress)
	loading_cancel=Button.new();loading_cancel.text="返回整备";UI.style_tablet_button(loading_cancel,14.0,5.0);loading_cancel.pressed.connect(_cancel_departure);column.add_child(loading_cancel)
	loading_overlay.hide()
func set_ambient_audio_enabled(value: bool) -> void:
	_ambient_audio_enabled = value
	if _ambient_audio != null:
		_ambient_audio.set_enabled(value)
		_sync_ambient_audio()

func _on_page_visibility_changed() -> void:
	_cancel_if_hidden()
	_sync_ambient_audio()

func _sync_ambient_audio() -> void:
	if _ambient_audio == null:
		return
	var map_shown := is_visible_in_tree() and get_window() != null and get_window().visible and not battle_running and provider_available and map_view != null and map_view.visible
	_ambient_audio.set_region(_chapter_region_idx)
	_ambient_audio.set_active(map_shown)

func _cancel_if_hidden() -> void:
	if not is_visible_in_tree() or not get_window().visible:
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
	if not provider_available or _departing:return
	# 选中队伍尚未编入任何成员时，优先展开「双营点将卷」引导快速点将入营
	if not _projection.is_empty() and party_entries.is_empty() and not _selected_team_locked() and _locked_preview.is_empty() and not _selected_details.is_empty() and dual_roster != null:
		open_dual_roster("%s暂无成员，请先从备战席点将入营" % Glossary.team_name(selected_team))
		return
	if not selection_valid:return
	# Providers without detailed art projections retain their synchronous request contract.
	if _selected_details.is_empty() or not _selected_details.has("enemy_visuals"):
		selection_valid=false;_refresh_buttons();start_requested.emit();return
	_departing=true;_departure_token+=1
	var token:=_departure_token
	var began:=Time.get_ticks_msec()
	loading_overlay.show();loading_title.text="前往"+str(_selected_details.get("label",""))
	if loading_roster_strip != null:
		for child in loading_roster_strip.get_children():
			child.free()
		for entry in party_entries:
			var actor := PixelActor.new()
			actor.custom_minimum_size = Vector2(32, 34)
			actor.focus_idle_camera = true
			actor.preserve_relative_size = true
			actor.scale_step = 0.5
			actor.ground_ratio = 0.90
			actor.set_visual(_library, str(entry.get("visual", "")))
			actor.set_motion_enabled(_motion_enabled)
			loading_roster_strip.add_child(actor)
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
			_show_loading_error(CopyCatalog.EXPEDITION["load_failed_hint"]);return
		retained.append(ResourceLoader.load_threaded_get(path))
		loading_status.text="行装准备 %d / %d"%[i+1,paths.size()];loading_progress.value=float(i+1)/paths.size()*100.0
		await get_tree().process_frame
	while Time.get_ticks_msec()-began<200:
		if token!=_departure_token:return
		await get_tree().process_frame
	if token!=_departure_token or not selection_valid:return
	_departing=false;loading_overlay.hide();selection_valid=false;_refresh_buttons()
	start_requested.emit()
