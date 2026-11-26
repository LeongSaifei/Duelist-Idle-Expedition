extends Control
## Borderless Japanese 「邻里茶话」 (Camp Neighbors) interaction menu mounted as a full-bleed sub-view inside 本阵.
## Strictly follows design-principles.md: zero outer borders, warm walnut & washi materiality,
## crisp NEAREST procedural pixel portraits, contextual weather/season/phenomena dialogue, and MVC signals only.

signal interact_requested(npc_id: String, verb: String)
signal codex_jump_requested(npc_id: String)
signal sound_requested(kind: String)

const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const NpcPortrait = preload("res://scripts/views/camp_npc_portrait.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

var active_group := ""
var selected_npc_id := "innkeeper_osuzu"
var motion_enabled := true
var daylight := Vector3.ZERO
var env_context := {"weather_mode": "clear", "phase": "day", "phenomenon": "", "summer_sun": false}

var _snapshot: Dictionary = {}
var _npcs_data: Dictionary = {}
var _last_dialogue_by_npc: Dictionary = {}
var _last_feedback_text := ""

var group_buttons: Dictionary = {}
var npc_cards: Dictionary = {}
var summary_label: Label
var list_grid: GridContainer
var list_scroll: ScrollContainer

var stage_habitat: TextureRect
var stage_portrait: NpcPortrait
var detail_name: Label
var detail_meta: Label
var bond_badge: Label
var codex_link_btn: Button
var bond_bar: ProgressBar
var bond_progress_label: Label
var dialogue_label: Label
var feedback_label: Label
var talk_btn: Button
var gift_btn: Button
var story_btn: Button
var bio_label: Label
var habit_label: Label
var bond_note_box: PanelContainer
var bond_note_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_ui()


func _draw() -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	var night := clampf(daylight.x * 0.16, 0.0, 0.20)
	var desk_col := Color("3b2b1e").lerp(Color("2c221b"), night)
	draw_rect(Rect2(Vector2.ZERO, size), desk_col)
	_draw_tiled(Rect2(Vector2.ZERO, size), WALNUT_TEX, Color(1.0, 0.94, 0.86, 0.42))

	# Borderless warm washi folio below the unified CampManagement top room bar
	var folio := Rect2(20.0, 56.0, size.x - 40.0, size.y - 74.0)
	if folio.size.x < 40.0 or folio.size.y < 40.0:
		return
	for step in range(4, 0, -1):
		var a := (5 - step) * 0.055
		var grown := folio.grow(float(step) * 1.4)
		draw_rect(Rect2(grown.position + Vector2(0.0, float(step) * 1.2), grown.size), Color(0.05, 0.03, 0.02, a))
	var paper_col := Color("efe6d2").lerp(Color("dfd8c7"), night)
	draw_rect(folio, paper_col)
	_draw_tiled(folio, WASHI_TEX, Color(0.96, 0.92, 0.84, 0.34))
	draw_rect(Rect2(folio.position.x + 1.0, folio.position.y, folio.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.95, 0.72))
	draw_rect(Rect2(folio.position.x + 1.0, folio.end.y - 2.0, folio.size.x - 2.0, 2.0), Color(0.24, 0.18, 0.12, 0.10))


func _draw_tiled(rect: Rect2, tex: Texture2D, tint: Color) -> void:
	if tex == null or rect.size.x < 4.0 or rect.size.y < 4.0:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	var y := rect.position.y
	while y < rect.end.y:
		var ch := minf(th, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var cw := minf(tw, rect.end.x - x)
			draw_texture_rect_region(tex, Rect2(x, y, cw, ch), Rect2(0.0, 0.0, cw, ch), tint)
			x += tw
		y += th


func _box(bg: Color, radius := 3, px := 10.0, py := 6.0, left_accent := Color.TRANSPARENT, left_w := 0, bottom_accent := Color.TRANSPARENT, bottom_w := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_border_width_all(0)
	if left_w > 0 and left_accent.a > 0.0:
		s.border_color = left_accent
		s.border_width_left = left_w
	if bottom_w > 0 and bottom_accent.a > 0.0:
		s.border_color = bottom_accent
		s.border_width_bottom = bottom_w
	s.set_corner_radius_all(radius)
	s.content_margin_left = px
	s.content_margin_right = px
	s.content_margin_top = py
	s.content_margin_bottom = py
	return s


func _build_ui() -> void:
	var outer := MarginContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.add_theme_constant_override("margin_left", 36)
	outer.add_theme_constant_override("margin_right", 36)
	outer.add_theme_constant_override("margin_top", 68)
	outer.add_theme_constant_override("margin_bottom", 30)
	add_child(outer)

	var split := HBoxContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 22)
	outer.add_child(split)

	# ── Left Column: Neighbor Directory ──
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(416, 0)
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	split.add_child(left_col)

	var left_head := HBoxContainer.new()
	left_head.add_theme_constant_override("separation", 10)
	left_col.add_child(left_head)

	var heading := Label.new()
	heading.text = "营地邻里"
	Typography.apply(heading, &"heading")
	heading.add_theme_color_override("font_color", UI.INK)
	left_head.add_child(heading)

	summary_label = Label.new()
	summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(summary_label, &"caption")
	summary_label.add_theme_color_override("font_color", UI.MUTED)
	left_head.add_child(summary_label)

	var group_bar := HBoxContainer.new()
	group_bar.add_theme_constant_override("separation", 4)
	left_col.add_child(group_bar)
	var group_specs := [["", "全部"], ["町民", "町民"], ["匠师", "匠师"], ["长者", "长者"], ["灵伴", "灵伴"]]
	for gs in group_specs:
		var g_key := String(gs[0])
		var btn := Button.new()
		btn.text = String(gs[1])
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Typography.apply(btn, &"caption")
		btn.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0), 3, 9.0, 3.0))
		btn.add_theme_stylebox_override("hover", _box(Color("e6dcc5"), 3, 9.0, 3.0))
		btn.add_theme_stylebox_override("pressed", _box(UI.PAPER_RAISED, 3, 9.0, 3.0, Color.TRANSPARENT, 0, UI.SEAL, 2))
		btn.add_theme_stylebox_override("hover_pressed", _box(UI.PAPER_RAISED, 3, 9.0, 3.0, Color.TRANSPARENT, 0, UI.SEAL, 2))
		btn.add_theme_color_override("font_color", UI.MUTED)
		btn.add_theme_color_override("font_hover_color", UI.INK)
		btn.add_theme_color_override("font_pressed_color", UI.INK)
		btn.add_theme_color_override("font_hover_pressed_color", UI.INK)
		btn.pressed.connect(func():
			sound_requested.emit("wood")
			_select_group(g_key))
		group_bar.add_child(btn)
		group_buttons[g_key] = btn

	list_scroll = OverlayScroll.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(list_scroll)

	list_grid = GridContainer.new()
	list_grid.columns = 2
	list_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_grid.add_theme_constant_override("h_separation", 8)
	list_grid.add_theme_constant_override("v_separation", 8)
	list_scroll.add_child(list_grid)

	for entry in CampNpcs.NPCS:
		var id := String(entry.id)
		var card := _build_npc_card(entry)
		list_grid.add_child(card)
		npc_cards[id] = card

	# Quiet vertical washi divider
	var vsep := ColorRect.new()
	vsep.custom_minimum_size = Vector2(1, 0)
	vsep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vsep.color = Color(0.55, 0.48, 0.37, 0.25)
	vsep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split.add_child(vsep)

	# ── Right Column: Live Interaction Stage & Dialogue ──
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	split.add_child(right_col)

	# Stage container
	var stage_panel := PanelContainer.new()
	stage_panel.custom_minimum_size = Vector2(0, 152)
	stage_panel.add_theme_stylebox_override("panel", _box(UI.PAPER_RECESS, 4, 0.0, 0.0))
	right_col.add_child(stage_panel)

	var stage_root := Control.new()
	stage_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_root.clip_contents = true
	stage_panel.add_child(stage_root)

	stage_habitat = TextureRect.new()
	stage_habitat.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_habitat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_habitat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_habitat.stretch_mode = TextureRect.STRETCH_SCALE
	stage_habitat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_root.add_child(stage_habitat)

	stage_portrait = NpcPortrait.new()
	stage_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_portrait.pixel_scale = 5.0
	stage_root.add_child(stage_portrait)

	codex_link_btn = Button.new()
	codex_link_btn.name = "JumpToNeighborCodex"
	codex_link_btn.text = "邻里图鉴 →"
	codex_link_btn.theme_type_variation = "QuietButton"
	codex_link_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(codex_link_btn, &"caption")
	codex_link_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	codex_link_btn.offset_left = -104
	codex_link_btn.offset_top = 8
	codex_link_btn.offset_right = -10
	codex_link_btn.offset_bottom = 34
	codex_link_btn.pressed.connect(func():
		if not selected_npc_id.is_empty():
			sound_requested.emit("paper")
			codex_jump_requested.emit(selected_npc_id))
	stage_root.add_child(codex_link_btn)

	# Title + Bond badge row
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	right_col.add_child(title_row)

	detail_name = Label.new()
	Typography.apply(detail_name, &"heading")
	detail_name.add_theme_color_override("font_color", UI.INK)
	title_row.add_child(detail_name)

	detail_meta = Label.new()
	detail_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(detail_meta, &"caption")
	detail_meta.add_theme_color_override("font_color", UI.MUTED)
	title_row.add_child(detail_meta)

	bond_badge = Label.new()
	bond_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(bond_badge, &"section")
	bond_badge.add_theme_color_override("font_color", UI.SEAL)
	title_row.add_child(bond_badge)

	# Bond gauge trough
	var gauge_row := HBoxContainer.new()
	gauge_row.add_theme_constant_override("separation", 10)
	right_col.add_child(gauge_row)

	bond_bar = ProgressBar.new()
	bond_bar.custom_minimum_size = Vector2(0, 10)
	bond_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bond_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bond_bar.show_percentage = false
	var track := StyleBoxFlat.new()
	track.bg_color = Color("d8ccb2")
	track.set_border_width_all(0)
	track.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UI.SEAL
	fill.set_border_width_all(0)
	fill.set_corner_radius_all(3)
	bond_bar.add_theme_stylebox_override("background", track)
	bond_bar.add_theme_stylebox_override("fill", fill)
	gauge_row.add_child(bond_bar)

	bond_progress_label = Label.new()
	Typography.apply(bond_progress_label, &"caption")
	bond_progress_label.add_theme_color_override("font_color", UI.MUTED)
	gauge_row.add_child(bond_progress_label)

	# Contextual living speech plaque
	var speech_box := PanelContainer.new()
	speech_box.add_theme_stylebox_override("panel", _box(UI.PAPER_RAISED, 3, 14.0, 10.0, UI.SEAL, 3))
	right_col.add_child(speech_box)

	var speech_vb := VBoxContainer.new()
	speech_vb.add_theme_constant_override("separation", 4)
	speech_box.add_child(speech_vb)

	dialogue_label = Label.new()
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(dialogue_label, &"body")
	dialogue_label.add_theme_color_override("font_color", UI.INK)
	speech_vb.add_child(dialogue_label)

	feedback_label = Label.new()
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(feedback_label, &"caption")
	feedback_label.add_theme_color_override("font_color", Color("526d4a"))
	feedback_label.hide()
	speech_vb.add_child(feedback_label)

	# 3 restrained interaction actions
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	right_col.add_child(action_row)

	talk_btn = Button.new()
	talk_btn.name = "NpcTalkButton"
	talk_btn.theme_type_variation = "PrimaryButton"
	talk_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk_btn.custom_minimum_size = Vector2(0, 38)
	talk_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(talk_btn, &"action")
	talk_btn.pressed.connect(func(): _emit_interact("talk"))
	action_row.add_child(talk_btn)

	gift_btn = Button.new()
	gift_btn.name = "NpcGiftButton"
	gift_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gift_btn.custom_minimum_size = Vector2(0, 38)
	gift_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(gift_btn, &"action")
	gift_btn.pressed.connect(func(): _emit_interact("gift"))
	action_row.add_child(gift_btn)

	story_btn = Button.new()
	story_btn.name = "NpcStoryButton"
	story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_btn.custom_minimum_size = Vector2(0, 38)
	story_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(story_btn, &"action")
	story_btn.pressed.connect(func(): _emit_interact("story"))
	action_row.add_child(story_btn)

	# Bio, weather habit & Lv.3 bond anecdote
	var info_scroll := OverlayScroll.new()
	info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(info_scroll)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 8)
	info_scroll.add_child(info_vb)

	bio_label = Label.new()
	bio_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(bio_label, &"body")
	bio_label.add_theme_color_override("font_color", UI.INK)
	info_vb.add_child(bio_label)

	habit_label = Label.new()
	habit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(habit_label, &"caption")
	habit_label.add_theme_color_override("font_color", UI.MUTED)
	info_vb.add_child(habit_label)

	bond_note_box = PanelContainer.new()
	bond_note_box.add_theme_stylebox_override("panel", _box(UI.PAPER_RECESS, 3, 12.0, 8.0, Color("b89658"), 2))
	info_vb.add_child(bond_note_box)

	bond_note_label = Label.new()
	bond_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(bond_note_label, &"caption")
	bond_note_label.add_theme_color_override("font_color", UI.INK)
	bond_note_box.add_child(bond_note_label)

	_select_group("")


func _build_npc_card(entry: Dictionary) -> Button:
	var id := String(entry.id)
	var btn := Button.new()
	btn.name = "NpcCard_" + id
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(188, 66)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_stylebox_override("normal", _box(UI.PAPER_RAISED, 3, 8.0, 6.0))
	btn.add_theme_stylebox_override("hover", _box(Color("faf4e6"), 3, 8.0, 6.0))
	btn.add_theme_stylebox_override("pressed", _box(Color("faf4e6"), 3, 8.0, 6.0, Color.TRANSPARENT, 0, UI.SEAL, 2))
	btn.add_theme_stylebox_override("hover_pressed", _box(Color("faf4e6"), 3, 8.0, 6.0, Color.TRANSPARENT, 0, UI.SEAL, 2))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)

	var port_holder := PanelContainer.new()
	port_holder.custom_minimum_size = Vector2(46, 50)
	port_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	port_holder.add_theme_stylebox_override("panel", _box(UI.PAPER_RECESS, 3, 0.0, 0.0))
	hb.add_child(port_holder)

	var port := NpcPortrait.new()
	port.name = "Portrait"
	port.pixel_scale = 2.6
	port.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	port.configure(id, false, 2.6)
	port_holder.add_child(port)

	var text_vb := VBoxContainer.new()
	text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text_vb.add_theme_constant_override("separation", 2)
	text_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(text_vb)

	var name_lbl := Label.new()
	name_lbl.name = "NameLabel"
	name_lbl.text = "%s · %s" % [String(entry.name), String(entry.title)]
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(name_lbl, &"caption")
	name_lbl.add_theme_color_override("font_color", UI.INK)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vb.add_child(name_lbl)

	var status_lbl := Label.new()
	status_lbl.name = "StatusLabel"
	Typography.apply(status_lbl, &"caption")
	status_lbl.add_theme_font_size_override("font_size", 11)
	status_lbl.add_theme_color_override("font_color", UI.MUTED)
	status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_vb.add_child(status_lbl)

	btn.set_meta("portrait", port)
	btn.set_meta("status_label", status_lbl)
	btn.set_meta("npc_group", String(entry.group))
	btn.pressed.connect(func():
		sound_requested.emit("paper")
		select_npc(id))
	return btn


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if stage_portrait != null:
		stage_portrait.set_motion_enabled(enabled)
	for card in npc_cards.values():
		var port: NpcPortrait = card.get_meta("portrait")
		if port != null:
			port.set_motion_enabled(false)


func set_environment(new_daylight: Vector3, new_env := {}) -> void:
	daylight = new_daylight
	if not new_env.is_empty():
		env_context = new_env
	queue_redraw()
	if is_visible_in_tree():
		_refresh_detail()


func present(full_snapshot: Dictionary) -> void:
	_snapshot = full_snapshot
	_npcs_data = full_snapshot.get("camp_npcs", {})
	if _npcs_data.is_empty():
		return
	var met := int(_npcs_data.get("met_count", 0))
	var total := int(_npcs_data.get("total", CampNpcs.NPCS.size()))
	var rem := int(_npcs_data.get("daily_tokens_remaining", 0))
	summary_label.text = "已结识 %d / %d · 今日寒暄回礼余 %d 次" % [met, total, rem]
	_refresh_cards()
	_refresh_detail()


func select_npc(npc_id: String) -> void:
	if not CampNpcs.is_known(npc_id):
		return
	selected_npc_id = npc_id
	_last_feedback_text = ""
	if feedback_label != null:
		feedback_label.hide()
	for id in npc_cards:
		npc_cards[id].set_pressed_no_signal(id == selected_npc_id)
	_refresh_detail()


func apply_interaction_feedback(result: Dictionary) -> void:
	if not bool(result.get("ok", false)):
		return
	var id := String(result.get("npc_id", selected_npc_id))
	if id != selected_npc_id:
		select_npc(id)
	var verb := String(result.get("verb", "talk"))
	var story_idx := int(result.get("story_index", 0))
	var line := CampNpcs.contextual_line(id, env_context, verb, story_idx)
	_last_dialogue_by_npc[id] = line
	var parts: Array[String] = ["情谊 +%d" % int(result.get("bond_delta", 0))]
	if bool(result.get("newly_met", false)):
		parts.append("已收录至「邻里卷」")
	if bool(result.get("leveled_up", false)):
		parts.append("升至 Lv.%d %s" % [int(result.get("bond_level", 0)), String(result.get("bond_title", ""))])
	var rtext := String(result.get("reward_text", ""))
	if not rtext.is_empty():
		parts.append("回礼：" + rtext)
	_last_feedback_text = " · ".join(parts)
	if stage_portrait != null:
		stage_portrait.trigger_reaction(verb == "gift" or bool(result.get("leveled_up", false)))
	sound_requested.emit("claim_celebrate" if bool(result.get("leveled_up", false)) else "paper")
	_refresh_detail()


func _emit_interact(verb: String) -> void:
	if selected_npc_id.is_empty():
		return
	interact_requested.emit(selected_npc_id, verb)


func _select_group(group_key: String) -> void:
	active_group = group_key
	for k in group_buttons:
		group_buttons[k].set_pressed_no_signal(k == active_group)
	_refresh_cards()


func _refresh_cards() -> void:
	var by_id: Dictionary = _npcs_data.get("by_id", {})
	for id in npc_cards:
		var card: Button = npc_cards[id]
		var g := String(card.get_meta("npc_group", ""))
		card.visible = active_group.is_empty() or g == active_group
		card.set_pressed_no_signal(id == selected_npc_id)
		var info: Dictionary = by_id.get(id, {})
		var status_lbl: Label = card.get_meta("status_label")
		var port: NpcPortrait = card.get_meta("portrait")
		var unlocked := bool(info.get("unlocked", true))
		var met := bool(info.get("met", false))
		if port != null:
			port.configure(id, not unlocked, 2.6)
			port.set_motion_enabled(false)
		if not unlocked:
			status_lbl.text = "营地 Lv.%d 结识" % int(info.get("unlock_camp", 1))
			status_lbl.add_theme_color_override("font_color", UI.MUTED)
			card.modulate = Color(0.84, 0.83, 0.80, 0.92)
		elif met:
			status_lbl.text = "Lv.%d %s" % [int(info.get("bond_level", 0)), String(info.get("bond_title", ""))]
			status_lbl.add_theme_color_override("font_color", UI.SEAL if int(info.get("bond_level", 0)) >= 3 else Color("526d4a"))
			card.modulate = Color.WHITE
		else:
			status_lbl.text = "待寒暄 · %s" % String(info.get("facility_label", ""))
			status_lbl.add_theme_color_override("font_color", UI.MUTED)
			card.modulate = Color.WHITE


func _have_resource(res_key: String) -> int:
	if res_key == "gold":
		return int(_snapshot.get("gold", 0))
	if res_key == "wood":
		return int(_snapshot.get("wood", 0))
	if res_key == "iron":
		return int(_snapshot.get("iron", 0))
	for row in _snapshot.get("material_rows", []):
		if String(row.get("id", "")) == res_key:
			return int(row.get("amount", 0))
	return 0


func _refresh_detail() -> void:
	if detail_name == null:
		return
	var by_id: Dictionary = _npcs_data.get("by_id", {})
	var info: Dictionary = by_id.get(selected_npc_id, {})
	if info.is_empty():
		return
	var unlocked := bool(info.get("unlocked", true))
	var met := bool(info.get("met", false))
	var lvl := int(info.get("bond_level", 0))
	var pts := int(info.get("bond", 0))
	var floor_pts := int(info.get("bond_floor", 0))
	var next_pts := int(info.get("bond_next", 20))
	var is_max := bool(info.get("bond_max", false))

	stage_habitat.texture = Habitat.card_texture("Samurai", true, not unlocked, false)
	stage_portrait.configure(selected_npc_id, not unlocked, 5.0)
	stage_portrait.set_motion_enabled(motion_enabled and is_visible_in_tree())

	detail_name.text = String(info.name)
	detail_meta.text = "%s · %s · 常驻%s" % [String(info.title), String(info.group), String(info.facility_label)]
	bond_badge.text = ("营地 Lv.%d 结识" % int(info.unlock_camp)) if not unlocked else ("情谊 Lv.%d · %s" % [lvl, String(info.bond_title)])
	codex_link_btn.visible = met

	if is_max:
		bond_bar.max_value = 100.0
		bond_bar.value = 100.0
		bond_progress_label.text = "%d · 已达挚友" % pts
	else:
		bond_bar.max_value = maxf(1.0, float(next_pts - floor_pts))
		bond_bar.value = clampf(float(pts - floor_pts), 0.0, bond_bar.max_value)
		bond_progress_label.text = "%d / %d" % [pts, next_pts]

	if not unlocked:
		dialogue_label.text = "「尚未抵达营地。待营地扩建至 Lv.%d 后，便会在%s与你相见。」" % [int(info.unlock_camp), String(info.facility_label)]
	else:
		var shown := String(_last_dialogue_by_npc.get(selected_npc_id, ""))
		if shown.is_empty():
			shown = CampNpcs.contextual_line(selected_npc_id, env_context, "talk", 0)
		dialogue_label.text = "「%s」" % shown

	if _last_feedback_text.is_empty():
		feedback_label.hide()
	else:
		feedback_label.text = _last_feedback_text
		feedback_label.show()

	# Action buttons
	talk_btn.text = "%s (+12)" % String(info.talk_label)
	talk_btn.disabled = not unlocked
	talk_btn.tooltip_text = "与%s互动增进情谊；每日营地前 %d 次寒暄附带邻里小回礼" % [String(info.name), CampNpcs.DAILY_TOKEN_CAP]

	var gcost: Dictionary = info.get("gift_cost", {})
	var can_gift := unlocked
	var missing_parts: Array[String] = []
	for rk in gcost:
		var need := int(gcost[rk])
		var have := _have_resource(String(rk))
		if have < need:
			can_gift = false
			missing_parts.append("%s 缺 %d" % [CampNpcs.cost_label({rk: need}), need - have])
	gift_btn.text = "%s (%s)" % [String(info.gift_label), String(info.gift_cost_text)]
	gift_btn.disabled = not can_gift
	gift_btn.tooltip_text = ("赠送心头好，情谊 +35" if can_gift else ("暂不可赠：" + " / ".join(missing_parts)))

	var story_ok := unlocked and bool(info.get("story_unlocked", false))
	story_btn.text = "%s (+18)" % String(info.story_label)
	story_btn.disabled = not story_ok
	story_btn.tooltip_text = ("聆听%s的营地见闻或嬉戏彩蛋" % String(info.name)) if story_ok else "情谊达到 Lv.1 初识后解锁"

	bio_label.text = String(info.bio)
	habit_label.text = "作息与天时：%s" % String(info.habit)
	if bool(info.get("bond_note_unlocked", false)):
		bond_note_label.text = "知交手记 · %s" % String(info.bond_note)
		bond_note_label.add_theme_color_override("font_color", UI.INK)
	else:
		bond_note_label.text = "知交手记 · 情谊达到 Lv.3 知交后解封"
		bond_note_label.add_theme_color_override("font_color", UI.MUTED)
