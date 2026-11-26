extends VBoxContainer
## Preparation sends formation and departure requests to the gameplay modules.
const Bindings=preload("res://scripts/views/scene_bindings.gd")
const BattleLayer=preload("res://scripts/views/expedition_battle_layer.gd")
const TeamTabs=preload("res://scripts/views/expedition_team_tabs.gd")
const Data=preload("res://scripts/models/game_data.gd")
const UI=preload("res://scripts/views/ui_theme.gd")
const Formation = preload("res://scripts/views/expedition_formation.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const CodexCard = preload("res://scripts/views/codex_card.gd")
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
		letters.font_size = 8
		letters.font_color = Color("f6e8cb")
		status.label_settings = letters
		status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		lane_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lane_settings := LabelSettings.new()
		lane_settings.font = Typography.CAPTION
		lane_settings.font_size = 8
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
				hint.add_theme_font_size_override("font_size", 10)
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
signal start_requested
signal expand_requested
signal stage_location_requested(id: String)
signal abort_requested
signal close_requested
signal battle_pause_toggled
signal battle_speed_requested(speed: float)
signal settle_action_requested(action: String)
signal settlement_state_changed(waiting: bool)
signal sound_requested(kind: String, volume_db: float)
signal codex_monster_requested(visual_id: String)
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
var frontier_button: Button
var chapter_popup: PanelContainer
var chapter_list: GridContainer
var enemy_strip: HBoxContainer
var preview_exit_button: Button
var _locked_preview: Dictionary = {}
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
	_build_loading()
	resized.connect(_arrange);visibility_changed.connect(_cancel_if_hidden)
	get_window().visibility_changed.connect(_cancel_if_hidden)
	_arrange();_refresh_buttons()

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

	# Wrap party_panel inside a translucent warm antique-washi & hinoki floating tray (浅桧和纸浮托).
	var party_island := PanelContainer.new()
	party_island.name = "PartyIsland"
	party_island.mouse_filter = Control.MOUSE_FILTER_STOP
	party_island.size_flags_vertical = Control.SIZE_SHRINK_END
	var island_box := StyleBoxFlat.new()
	island_box.bg_color = Color("f3ebd8", 0.93)
	island_box.set_border_width_all(0)
	island_box.set_corner_radius_all(4)
	island_box.shadow_size = 10
	island_box.shadow_offset = Vector2(0, 3)
	island_box.shadow_color = Color(0.14, 0.10, 0.06, 0.22)
	island_box.content_margin_left = 10.0
	island_box.content_margin_right = 10.0
	island_box.content_margin_top = 7.0
	island_box.content_margin_bottom = 7.0
	party_island.add_theme_stylebox_override("panel", island_box)
	party_island.draw.connect(func():
		var ps := party_island.size
		if ps.x < 24.0 or ps.y < 16.0:
			return
		party_island.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(0.96, 0.92, 0.80, 0.36))
		party_island.draw_rect(Rect2(4.0, 0.0, ps.x - 8.0, 1.5), Color(1.0, 0.99, 0.94, 0.72))
		party_island.draw_rect(Rect2(4.0, ps.y - 2.0, ps.x - 8.0, 2.0), Color(0.28, 0.20, 0.12, 0.18)))
	var party_idx := party_panel.get_index()
	preparation_row.add_child(party_island)
	preparation_row.move_child(party_island, party_idx)
	party_panel.reparent(party_island)
	party_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	# Signature chamfered samurai war-order wooden tally (战令木札) floating cleanly on bottom-right.
	UI.button_icon(start_button, "start", 18)
	start_button.custom_minimum_size = Vector2(128, 46)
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
	team_button.tooltip_text = "展开备战名录，拖入或换位出战队员"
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
	war_letter.offset_right = -18.0
	war_letter.offset_top = 16.0
	war_letter.offset_left = -228.0
	var letter_box := StyleBoxFlat.new()
	letter_box.bg_color = Color("f6efe0", 0.92)
	letter_box.set_border_width_all(0)
	letter_box.set_corner_radius_all(3)
	letter_box.shadow_size = 6
	letter_box.shadow_offset = Vector2(0, 2)
	letter_box.shadow_color = Color(0.12, 0.08, 0.05, 0.16)
	letter_box.content_margin_left = 14.0
	letter_box.content_margin_right = 14.0
	letter_box.content_margin_top = 10.0
	letter_box.content_margin_bottom = 10.0
	war_letter.add_theme_stylebox_override("panel", letter_box)
	war_letter.draw.connect(func():
		var s := war_letter.size
		if s.x < 40.0 or s.y < 30.0:
			return
		war_letter.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.34))
		war_letter.draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 1.0), Color(1.0, 0.99, 0.94, 0.78)))
	war_letter.visible = false
	map_view.add_child(war_letter)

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
	# Row 1: Stage Name (left) + optional quiet cinnabar Duel/Locked label (right)
	# Row 2: Calm subtitle (terrain · waves)
	# Row 3: Codex-unified enemy specimen portraits (self-explanatory, no "敌阵" prefix)
	# Row 4: Pure icon+number rewards (no "战利" prefix)
	stage_details.reparent(letter_col)
	stage_details.add_theme_constant_override("separation", 6)
	var title_row := stage_name.get_parent() as HBoxContainer
	if title_row != null:
		stage_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sub_row := HBoxContainer.new()
		sub_row.name = "StageSubRow"
		sub_row.add_theme_constant_override("separation", 8)
		stage_seal.reparent(sub_row)
		wave_count.reparent(sub_row)
		stage_seal.add_theme_font_size_override("font_size", 11)
		wave_count.add_theme_font_size_override("font_size", 11)
		stage_details.add_child(sub_row)
		stage_details.move_child(sub_row, title_row.get_index() + 1)
		title_row.add_child(war_letter_badge)
		title_row.add_child(preview_exit_button)
	else:
		letter_col.add_child(war_letter_badge)
		letter_col.add_child(preview_exit_button)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	enemy_strip = HBoxContainer.new()
	enemy_strip.name = "EnemyPreviewStrip"
	enemy_strip.add_theme_constant_override("separation", 6)
	enemy_strip.visible = false
	enemy_preview_row = enemy_strip
	stage_details.add_child(enemy_strip)
	stage_details.move_child(enemy_strip, 2)

	# Full-bleed ukiyo-e landscape scroll — zero heavy dark outer frame!
	_build_chapter_plaque()

const CHAPTER_NUMERALS := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]

func _build_chapter_plaque() -> void:
	# Light translucent antique-washi chapter plaque: harmonious with the bright ukiyo-e scroll (zero dark top-left brick!).
	chapter_bar = PanelContainer.new()
	chapter_bar.name = "ChapterPlaque"
	chapter_bar.z_index = MAP_OVERLAY_Z
	chapter_bar.position = Vector2(18, 16)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f4ecd9", 0.92)
	box.set_border_width_all(0)
	box.set_corner_radius_all(3)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 2)
	box.shadow_color = Color(0.14, 0.10, 0.06, 0.18)
	box.content_margin_left = 6.0
	box.content_margin_right = 8.0
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	chapter_bar.add_theme_stylebox_override("panel", box)
	chapter_bar.draw.connect(func():
		chapter_bar.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, chapter_bar.size), true, Color(0.96, 0.92, 0.80, 0.36))
		chapter_bar.draw_rect(Rect2(3.0, 0.0, chapter_bar.size.x - 6.0, 1.0), Color(1.0, 0.99, 0.94, 0.72)))
	chapter_bar.visible = false
	map_view.add_child(chapter_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chapter_bar.add_child(row)

	# Clickable chapter-trigger button containing the cinnabar dot + live chapter_label + subtle caret.
	chapter_button = Button.new()
	chapter_button.name = "ChapterTrigger"
	chapter_button.text = ""
	chapter_button.tooltip_text = "展开十章舆图印谱，快速滑卷切换章节"
	_style_cedar_action(chapter_button)
	chapter_button.pressed.connect(_toggle_chapter_popup)
	row.add_child(chapter_button)

	var trigger_row := HBoxContainer.new()
	trigger_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trigger_row.add_theme_constant_override("separation", 6)
	chapter_button.add_child(trigger_row)

	var seal_dot := ColorRect.new()
	seal_dot.color = UI.SEAL
	seal_dot.custom_minimum_size = Vector2(6, 6)
	seal_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trigger_row.add_child(seal_dot)

	chapter_label = Label.new()
	chapter_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(chapter_label, &"heading")
	chapter_label.add_theme_font_size_override("font_size", 13)
	chapter_label.add_theme_color_override("font_color", Color("322419"))
	trigger_row.add_child(chapter_label)

	var caret := Label.new()
	caret.text = "▾"
	caret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(caret, &"caption")
	caret.add_theme_font_size_override("font_size", 10)
	caret.add_theme_color_override("font_color", Color("7a654a"))
	caret.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trigger_row.add_child(caret)

	var div := ColorRect.new()
	div.color = Color("bfa984", 0.55)
	div.custom_minimum_size = Vector2(1, 14)
	div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(div)

	frontier_button = Button.new()
	frontier_button.text = "前沿"
	frontier_button.tooltip_text = "滑卷定位至当前最新可攻前沿关"
	_style_cedar_action(frontier_button)
	frontier_button.pressed.connect(_jump_to_frontier)
	row.add_child(frontier_button)

	# 2x5 Washi Chapter Seal Index (十章和纸印谱 — 与左上角章牌同源无暗黑顶条，已通统一用像素丸朱印).
	chapter_popup = PanelContainer.new()
	chapter_popup.name = "ChapterPopup"
	chapter_popup.z_index = MAP_OVERLAY_Z + 1
	chapter_popup.position = Vector2(18, 52)
	var popup_box := StyleBoxFlat.new()
	popup_box.bg_color = Color("f5eedc", 0.96)
	popup_box.set_border_width_all(0)
	popup_box.set_corner_radius_all(3)
	popup_box.shadow_size = 10
	popup_box.shadow_offset = Vector2(0, 3)
	popup_box.shadow_color = Color(0.12, 0.08, 0.05, 0.24)
	popup_box.content_margin_left = 10.0
	popup_box.content_margin_right = 10.0
	popup_box.content_margin_top = 9.0
	popup_box.content_margin_bottom = 9.0
	chapter_popup.add_theme_stylebox_override("panel", popup_box)
	chapter_popup.draw.connect(func():
		var ps := chapter_popup.size
		if ps.x < 20.0 or ps.y < 20.0:
			return
		chapter_popup.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, ps), true, Color(0.96, 0.92, 0.80, 0.36))
		chapter_popup.draw_rect(Rect2(3.0, 0.0, ps.x - 6.0, 1.0), Color(1.0, 0.99, 0.94, 0.78))
		chapter_popup.draw_rect(Rect2(3.0, ps.y - 2.0, ps.x - 6.0, 2.0), Color(0.24, 0.18, 0.11, 0.14)))
	chapter_popup.visible = false
	map_view.add_child(chapter_popup)
	chapter_list = GridContainer.new()
	chapter_list.columns = 2
	chapter_list.add_theme_constant_override("h_separation", 6)
	chapter_list.add_theme_constant_override("v_separation", 4)
	chapter_popup.add_child(chapter_list)

func _sync_chapter_trigger_size() -> void:
	if chapter_button == null or chapter_button.get_child_count() == 0:
		return
	var row := chapter_button.get_child(0) as HBoxContainer
	if row == null:
		return
	var min_s := row.get_combined_minimum_size()
	chapter_button.custom_minimum_size = Vector2(min_s.x + 12.0, maxf(24.0, min_s.y + 4.0))
	row.position = Vector2(6.0, roundf((chapter_button.custom_minimum_size.y - min_s.y) * 0.5))

func _toggle_chapter_popup() -> void:
	chapter_popup.visible = not chapter_popup.visible
	sound_requested.emit("paper", -17.0)
	if not chapter_popup.visible:
		return
	for child in chapter_list.get_children():
		child.free()
	var summary: Array[Dictionary] = map_view.regions_summary()
	var current_name := str(map_view.chapter_name)
	for info in summary:
		var r := int(info.get("region_index", 0))
		var name := str(info.get("region_name", ""))
		var cleared := int(info.get("cleared", 0))
		var total := int(info.get("total", 0))
		var unlocked := bool(info.get("unlocked", false))
		var is_current := (name == current_name)
		var is_done := (total > 0 and cleared >= total)

		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.custom_minimum_size = Vector2(152.0, 28.0)
		var num: String = CHAPTER_NUMERALS[r] if r < CHAPTER_NUMERALS.size() else str(r + 1)
		var suffix := "" if is_done else (("  %d/%d" % [cleared, total]) if unlocked else "  未启")
		btn.text = "%s · %s%s" % [num, name, suffix]

		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("e5d7b9") if is_current else Color("f8f2e2", 0.55)
		normal.set_border_width_all(0)
		normal.set_corner_radius_all(2)
		normal.content_margin_left = 10.0
		normal.content_margin_right = 20.0 if is_done else 8.0
		normal.content_margin_top = 4.0
		normal.content_margin_bottom = 4.0
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("e9dab9")
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("focus", hover)
		btn.add_theme_stylebox_override("pressed", hover)
		UI.Typography.apply(btn, &"heading" if is_current else &"body")
		btn.add_theme_font_size_override("font_size", 11)
		var fg := Color("2c2017") if unlocked else Color("8f8370")
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", Color("1f160f"))
		if is_current or is_done:
			btn.draw.connect(func():
				if is_current:
					btn.draw_rect(Rect2(0.0, 5.0, 2.5, btn.size.y - 10.0), Color("b03425"))
				if is_done:
					# Unified 7x7 pixel cinnabar round seal (丸朱印) matching the map stage labels!
					var cx := roundf(btn.size.x - 11.0)
					var cy := roundf(btn.size.y * 0.5)
					var cinnabar := Color("b43726", 0.92)
					btn.draw_rect(Rect2(cx - 3.0, cy - 1.0, 7.0, 3.0), cinnabar)
					btn.draw_rect(Rect2(cx - 1.0, cy - 3.0, 3.0, 7.0), cinnabar)
					btn.draw_rect(Rect2(cx - 2.0, cy - 2.0, 5.0, 5.0), cinnabar)
					btn.draw_rect(Rect2(cx, cy, 1.0, 1.0), Color("f6ead0", 0.92)))

		var target_region := r
		btn.pressed.connect(func():
			chapter_popup.hide()
			map_view.scroll_to_region(target_region, true))
		chapter_list.add_child(btn)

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
	chapter_label.text = "%s · %d/%d" % [
		str(active_info.get("region_name", "")),
		int(active_info.get("cleared", 0)),
		int(active_info.get("total", 0))
	]
	_sync_chapter_trigger_size()
	var fid: String = map_view.frontier_id()
	frontier_button.visible = not fid.is_empty()
	if frontier_button.visible:
		var at_frontier: bool = map_view.is_location_centered(fid) and str(_selected_details.get("id", "")) == fid
		frontier_button.modulate.a = 0.45 if at_frontier else 1.0
		frontier_button.add_theme_color_override("font_color", Color("7a6850") if at_frontier else Color("a83828"))
	chapter_button.disabled = summary.size() <= 1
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
	battle_layer.settle_action.connect(func(action):settle_action_requested.emit(action))
	battle_layer.sound_requested.connect(func(kind: String, vol: float): sound_requested.emit(kind, vol))
	battle_layer.codex_requested.connect(func(id: String): codex_monster_requested.emit(id))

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
	if battle_running:
		team_tabs.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		team_tabs.offset_left = 14.0
		team_tabs.offset_top = 12.0
	else:
		team_tabs.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		team_tabs.offset_top = 14.0

## 底部选队：编队、选关、出征都作用于这里选中的那一队。
func _build_team_picker() -> void:
	team_picker=HBoxContainer.new()
	team_picker.name="TeamPicker"
	team_picker.add_theme_constant_override("separation",4)
	var heading := team_button.get_parent()
	if heading != null:
		heading.add_child(team_picker)
		heading.move_child(team_picker, 0)
	else:
		dashboard.add_child(team_picker)
	var group:=ButtonGroup.new()
	for i in Data.EXPEDITION_TEAMS:
		var button:=Button.new()
		button.toggle_mode=true;button.button_group=group
		button.theme_type_variation=&"TabButton"
		button.custom_minimum_size=Vector2(0,22)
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
	team_tabs.visible = not team_snaps.is_empty()
	_position_team_tabs()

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

		# Exact CodexCard paper specimen frame (zero border, soft shadow, subtle hover lift).
		var box := StyleBoxFlat.new()
		box.bg_color = UI.PAPER_BASE
		box.set_border_width_all(0)
		box.set_corner_radius_all(3)
		box.shadow_size = 2
		box.shadow_offset = Vector2(0, 1)
		box.shadow_color = Color(0.16, 0.12, 0.08, 0.16)
		box.set_content_margin_all(2)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			var s := box.duplicate()
			if st == "hover":
				s.bg_color = UI.PAPER_RAISED
				s.shadow_size = 4
				s.shadow_offset = Vector2(0, 2)
			elif st == "pressed" or st == "hover_pressed":
				s.bg_color = Color("ede2ca")
			slot.add_theme_stylebox_override(st, s)
		slot.custom_minimum_size = Vector2(44, 42)
		slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var monster_name := String(names_by_visual.get(visual, _library.title(visual)))
		slot.tooltip_text = ("%s%s · 点击查看图鉴" % [monster_name, "（区域首领）" if is_boss else ""]) if seen else ("未知%s · 点击查看图鉴线索" % ("首领" if is_boss else "魔物"))

		# Exact CodexHabitat pixel lineage background (100% unified with CodexCard!).
		var habitat_rect := TextureRect.new()
		habitat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		habitat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		habitat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		habitat_rect.stretch_mode = TextureRect.STRETCH_SCALE
		habitat_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		habitat_rect.offset_left = 2.0
		habitat_rect.offset_right = -2.0
		habitat_rect.offset_top = 2.0
		habitat_rect.offset_bottom = -2.0
		habitat_rect.texture = Habitat.card_texture(group, is_human, masked, false)
		slot.add_child(habitat_rect)

		# Exact CodexCard PixelActor framing (ground_ratio = 0.84, calm at rest, wakes softly on hover!).
		var actor := PixelActor.new()
		actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		actor.offset_left = 2.0
		actor.offset_right = -2.0
		actor.offset_top = 2.0
		actor.offset_bottom = -2.0
		actor.focus_idle_camera = true
		actor.preserve_relative_size = false
		actor.scale_step = 0.25
		actor.ground_ratio = 0.84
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
		if previewing:
			war_letter_badge.text = "未启"
			war_letter_badge.visible = true
		elif bool(entry.get("duel", false)):
			war_letter_badge.text = "决斗"
			war_letter_badge.visible = true
		else:
			war_letter_badge.text = ""
			war_letter_badge.visible = false
	if preview_exit_button != null:
		preview_exit_button.visible = previewing and not _selected_details.is_empty()
	stage_name.text = ("%s（未解锁）" % str(entry.get("label", ""))) if previewing else str(entry.get("label", "选择关卡"))
	stage_seal.text = str(entry.get("terrain_name", ""))
	stage_seal.visible = not stage_seal.text.is_empty()
	wave_count.visible = not entry.is_empty()
	var reward: Dictionary = entry.get("reward", {})
	reward_label.visible = not reward.is_empty()
	_refresh_enemy_strip(entry)
	if entry.is_empty():
		stage_seal.text = ""
		stage_seal.tooltip_text = ""
		reward_label.set_value("")
		start_button.text = "启程"
		return
	wave_count.text = "%d 波" % int(entry.get("waves", 1))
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
		UI.style_war_order_button(start_button, "cedar", 22.0, 8.0)
	else:
		start_button.text = "再战" if cleared else "出征"
		UI.button_icon(start_button, "retry" if cleared else "start", 18)
		UI.style_war_order_button(start_button, "bronze" if cleared else "vermilion", 22.0, 8.0)

func _toggle_formation() -> void:
	if formation.visible:
		close_formation()
	elif not team_button.disabled:
		formation.open(team_button, party_grid)
		team_button.set_pressed_no_signal(true)
		sound_requested.emit("wood", -16.0)

func close_formation() -> void:
	if formation.visible:
		formation.close()
		team_button.set_pressed_no_signal(false)
		sound_requested.emit("paper", -18.0)

func handle_back() -> bool:
	if battle_running:
		if battle_layer != null and battle_layer.has_method("disarm_retreat_if_armed") and battle_layer.disarm_retreat_if_armed():
			return true
		return false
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
	if battle_running or formation.visible or not _locked_preview.is_empty():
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
		elif not battle_running and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if not formation.visible and (chapter_popup == null or not chapter_popup.visible) and _locked_preview.is_empty():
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
		var label := str(teams[t].get("label", "一队" if t == 0 else "二队"))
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
		card.tooltip_text = "槽位 %d（%s）· 拖入或点选角色入阵" % [i + 1, card.slot_role]
		if not entry.is_empty():
			card.set_cover(entry.visual)
			card.status.text = "Lv.%d" % entry.level
			card.tooltip_text = "%s · %d级%s（%s）\n拖动换位 · 拖出空白处离阵 · 左键详情" % [entry.name, entry.level, entry.job, card.slot_role]
		card._arrange()
	party_count.text = "%d / %d%s" % [entries.size(), limit, " · 远征中" if locked else ""]
	party_empty.visible = entries.is_empty()
	party_grid.visible = limit > 0
	team_button.disabled = locked
	team_button.tooltip_text = "该队正在远征，结束或撤退后可调整编队" if locked else "展开备战名录，拖入或换位出战队员"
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
		map_view.hide()
	else:
		map_view.visible = not (maintenance_mode and not provider_available)
	_position_team_tabs()
	_refresh_maintenance_layout()
func _build_maintenance() -> void:
	maintenance_banner=PanelContainer.new();maintenance_banner.visible=false
	maintenance_banner.add_theme_stylebox_override("panel",UI.ornament("fdf3e2","c9a25e",10))
	full_view.add_child(maintenance_banner);full_view.move_child(maintenance_banner,0)
	var column:=VBoxContainer.new();maintenance_banner.add_child(column)
	var title:=Label.new();title.text="远征暂未开放";title.add_theme_font_size_override("font_size",17);column.add_child(title)
	var body:=Label.new();body.text="关卡暂未开放，可先前往居所培养成员。";body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(body)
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
func _selected_team_locked() -> bool:
	var teams: Array = _projection.get("teams", [])
	return selected_team < teams.size() and bool(teams[selected_team].get("locked", false))

func _refresh_buttons() -> void:
	var team_locked := _selected_team_locked()
	team_button.disabled=not provider_available or _departing or team_locked
	team_button.tooltip_text = "当前队伍正在远征，结束或撤退后可调整编队" if team_locked else "展开备战名录，拖入或换位出战队员"
	start_button.disabled = not provider_available or not selection_valid or _departing or not _locked_preview.is_empty()
	start_button.tooltip_text=status.text if start_button.disabled else "进入选定战场（双击关卡棋子或按 Enter 亦可直接出征）"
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
	if not provider_available or not selection_valid or _departing:return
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
