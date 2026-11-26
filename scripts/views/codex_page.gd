extends Control
## 异闻图鉴 3.1：「极简博物标本木匣」（魔物卷 · 人物卷 · 岁时卷）
## 克制简洁、低视觉负担、京都博物画册级留白排版：
## 轻薄胡桃木浅匣 + 露耳和纸分卷签 + 疏朗 14px 标本墙 + 无框横排数值条 + 零表单标签书卷手记。

signal entry_read_requested(volume: String, visual_id: String)
signal roster_inspect_requested(member_id: String)
signal neighbor_visit_requested(npc_id: String)
signal return_requested(page_key: String)
signal sound_requested(kind: String)

const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const Library = preload("res://scripts/views/character_library.gd")
const CodexCard = preload("res://scripts/views/codex_card.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp_npc_portrait.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

const STAT_LABELS := {"hp": "生命", "damage": "攻击", "attack_interval": "间隔", "range": "射程"}
const CLASS_NAMES := {"tank": "重卫", "warrior": "战士", "archer": "射手", "mage": "术士"}
const SPEED_OPTIONS := [0.5, 1.0, 2.0]
const SPEED_LABELS := ["0.5×", "1×", "2×"]
const RETURN_LABELS := {"expedition": "返回远征", "roster": "返回居所", "almanac": "返回历书", "camp": "返回邻里", "camp_neighbors": "返回邻里"}
const VOLUME_CYCLE := ["monsters", "humans", "neighbors", "almanac"]
const SEASON_BEAD_COLORS := [Color("a64253"), Color("396b4d"), Color("b05a28"), Color("3e6282")]
const DRAWER_WIDTH := 424.0
const TOP_RIM_HEIGHT := 38.0
const CASE_INSET_X := 12.0
const CASE_INSET_BOTTOM := 10.0
const CARD_GAP := 14
const MAX_ACTION_CHIPS := 3

var library := Library.new(true)
var almanac: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/character_almanac.json"))

var presentation: Dictionary = {}
var codex_data: Dictionary = {}
var visual_members: Dictionary = {}
var climate_chronicle := {"phenomena": [], "terms": [], "occasions": []}

var active_volume := "monsters"
var active_lineage := ""
var only_missing := false
var rumors_expanded := false
var search_expanded := false
var active_detail_id := ""
var return_origin := ""
var speed_index := 1
var paused := false
var motion_enabled := true
var daylight := Vector3.ZERO
var _drawer_tween: Tween
var _active_action := ""
var _stage_cycle_actions: Array[String] = []
var _stage_cycle_idx := 0

## 木匣顶沿露耳书签与静默搜索
var rim_bar: HBoxContainer
var origin_back_btn: Button
var volume_buttons: Dictionary = {}
var volume_dots: Dictionary = {}
var tally_label: Label
var search_toggle_btn: Button
var search: LineEdit

## 匣内麻纸标本床
var bed_box: VBoxContainer
var lineage_bar: HFlowContainer
var lineage_buttons: Dictionary = {}
var missing_toggle: Button
var main_split: HBoxContainer
var gallery_scroll: ScrollContainer
var gallery_grid: GridContainer
var upcoming_section: VBoxContainer
var upcoming_toggle_btn: Button
var upcoming_grid: GridContainer
var empty_box: VBoxContainer
var empty_reset: Button
var cards: Dictionary = {}
var playable_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}
var upcoming_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}
var volume_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}

## 岁时卷（天象风物 · 岁时节庆 · 二十四节气）
var almanac_view: VBoxContainer
var almanac_scroll: ScrollContainer
var almanac_phenomena_section: VBoxContainer
var almanac_phenomena_header: Label
var almanac_phenomena_grid: GridContainer
var almanac_occasions_section: VBoxContainer
var almanac_occasions_header: Label
var almanac_occasions_grid: GridContainer
var almanac_terms_section: VBoxContainer
var almanac_terms_header: Label
var almanac_terms_grid: GridContainer
var almanac_empty_box: VBoxContainer
var almanac_terms_track: Control

## 右侧抽拉「博物考据托盘」
var detail_drawer: PanelContainer
var detail_serial: Label
var prev_button: Button
var next_button: Button
var detail_page_label: Label
var drawer_close_btn: Button
var stage_frame: Control
var habitat_stage: Habitat
var stage_actor: PixelActor
var stage_npc_portrait: NpcPortrait
var action_bar: HBoxContainer
var action_chips_box: HBoxContainer
var action_chips: Dictionary = {}
var playback_btn: Button
var speed_cycle_btn: Button
var dossier_scroll: ScrollContainer
var dossier_content: VBoxContainer
var detail_name: Label
var detail_sub: Label
var detail_record: Label
var detail_roster_btn: Button
var detail_visit_btn: Button
var detail_stats_block: VBoxContainer
var detail_stats_grid: GridContainer
var detail_stat_values: Dictionary = {}
var detail_mid_divider: ColorRect
var detail_skill_box: VBoxContainer
var detail_skill_name: Label
var detail_skill_desc: Label
var detail_advice: Label
var detail_story_box: PanelContainer
var detail_story: Label
var detail_sealed_label: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_volume_order()
	_build_layout()
	_select_volume("monsters", false)
	resized.connect(_update_grid_columns)
	visibility_changed.connect(_on_visibility_changed)
	call_deferred("_update_grid_columns")


func _draw() -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	var dusk := clampf(daylight.y * 0.14, 0.0, 0.16)
	var night := clampf(daylight.x * 0.18, 0.0, 0.22)

	# 1. 轻薄胡桃木标本浅匣外框（温润木色随昼夜微调）
	var wood_col := Color("3b2b1e").lerp(Color("453122"), dusk * 0.6).lerp(Color("2b211a"), night)
	draw_rect(Rect2(Vector2.ZERO, size), wood_col)
	_draw_tiled(Rect2(Vector2.ZERO, size), WALNUT_TEX, Color(1.0, 0.94, 0.86, 0.42))
	draw_rect(Rect2(0.0, 0.0, size.x, 1.5), Color(0.84, 0.72, 0.56, 0.20))
	draw_rect(Rect2(0.0, TOP_RIM_HEIGHT - 2.0, size.x, 2.0), Color(0.09, 0.06, 0.03, 0.24))

	# 2. 匣内温润手工和纸标本床
	var bed := Rect2(CASE_INSET_X, TOP_RIM_HEIGHT, size.x - CASE_INSET_X * 2.0, size.y - TOP_RIM_HEIGHT - CASE_INSET_BOTTOM)
	for step in range(3, 0, -1):
		var a := (4 - step) * 0.05
		var grown := bed.grow(float(step) * 1.1)
		draw_rect(grown, Color(0.05, 0.03, 0.02, a))
	var paper_col := Color("efe6d2").lerp(Color("f4e6cf"), dusk).lerp(Color("dfd8c7"), night)
	draw_rect(bed, paper_col)
	_draw_tiled(bed, WASHI_TEX, Color(0.96, 0.92, 0.84, 0.32))
	draw_rect(Rect2(bed.position.x, bed.position.y, bed.size.x, 1.0), Color(1.0, 0.99, 0.95, 0.68))
	draw_rect(Rect2(bed.position.x, bed.end.y - 2.0, bed.size.x, 2.0), Color(0.24, 0.18, 0.12, 0.10))

	# 纸床右下角极淡朱砂「博物」藏书落款印
	if not is_detail_open() and active_volume != "almanac" and bed.size.x > 400.0 and bed.size.y > 260.0:
		var seal_pos := Vector2(bed.end.x - 40.0, bed.end.y - 40.0)
		var seal_col := Color(0.62, 0.26, 0.20, 0.13)
		draw_rect(Rect2(seal_pos, Vector2(22.0, 22.0)), seal_col, false, 1.5)
		draw_rect(Rect2(seal_pos + Vector2(3.0, 3.0), Vector2(16.0, 16.0)), Color(0.62, 0.26, 0.20, 0.05))
		var seal_font: Font = Typography.SECTION
		if seal_font != null:
			draw_string(seal_font, seal_pos + Vector2(3.5, 10.5), "博", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.26, 0.20, 0.19))
			draw_string(seal_font, seal_pos + Vector2(11.0, 18.5), "物", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.62, 0.26, 0.20, 0.19))

	# 3. 木匣四角嵌入式黄铜榫钉
	var brass := Color("cfa85c")
	var gleam := Color("f6e0a4")
	for pt in [Vector2(5.0, 5.0), Vector2(size.x - 8.0, 5.0), Vector2(5.0, size.y - 7.0), Vector2(size.x - 8.0, size.y - 7.0)]:
		draw_rect(Rect2(pt, Vector2(3.0, 3.0)), Color(0.14, 0.09, 0.05, 0.42))
		draw_rect(Rect2(pt, Vector2(2.0, 2.0)), brass)
		draw_rect(Rect2(pt, Vector2(1.0, 1.0)), gleam)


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


func _build_volume_order() -> void:
	var m_play: Array = []
	var m_up: Array = []
	for id in Codex.playable_monster_ids():
		if library.entries.has(id) and not m_play.has(id):
			m_play.append(id)
	for role in library.roles("Monsters"):
		var id := str(role.id)
		if not m_play.has(id):
			m_up.append(id)
	playable_order["monsters"] = m_play
	upcoming_order["monsters"] = m_up
	volume_order["monsters"] = m_play + m_up

	var h_play: Array = []
	var h_up: Array = []
	for id in Codex.playable_human_ids():
		if library.entries.has(id) and not h_play.has(id):
			h_play.append(id)
	for role in library.roles("Humans"):
		var id := str(role.id)
		if not h_play.has(id):
			h_up.append(id)
	playable_order["humans"] = h_play
	upcoming_order["humans"] = h_up
	volume_order["humans"] = h_play + h_up

	var n_play: Array = []
	for npc_id in CampNpcs.all_ids():
		n_play.append(npc_id)
	playable_order["neighbors"] = n_play
	upcoming_order["neighbors"] = []
	volume_order["neighbors"] = n_play.duplicate()


func _borderless_box(bg: Color, radius := 3, pad_x := 10.0, pad_y := 4.0, accent_col := Color.TRANSPARENT, accent_side := SIDE_BOTTOM, accent_w := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_border_width_all(0)
	if accent_w > 0 and accent_col.a > 0.0:
		style.border_color = accent_col
		style.set_border_width(accent_side, accent_w)
	style.set_corner_radius_all(radius)
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	return style


func _apply_ear_tab_skin(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("523d2c")
	normal.set_border_width_all(0)
	normal.corner_radius_top_left = 5
	normal.corner_radius_top_right = 5
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("644c38")

	var pressed := StyleBoxFlat.new()
	pressed.bg_color = Color("efe6d2")
	pressed.set_border_width_all(0)
	pressed.border_color = UI.SEAL
	pressed.border_width_top = 2.5
	pressed.corner_radius_top_left = 5
	pressed.corner_radius_top_right = 5
	pressed.content_margin_left = 15.0
	pressed.content_margin_right = 15.0
	pressed.content_margin_top = 3.5
	pressed.content_margin_bottom = 5.0

	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = UI.SEAL
	focus.set_border_width_all(2)
	focus.corner_radius_top_left = 5
	focus.corner_radius_top_right = 5

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color("d8c8ad"))
	button.add_theme_color_override("font_hover_color", Color("f4ead4"))
	button.add_theme_color_override("font_pressed_color", UI.INK)
	button.add_theme_color_override("font_hover_pressed_color", UI.INK)


func _apply_rim_ghost_skin(button: Button, pad_x := 8.0) -> void:
	button.add_theme_stylebox_override("normal", _borderless_box(Color(0, 0, 0, 0), 3, pad_x, 3.0))
	button.add_theme_stylebox_override("hover", _borderless_box(Color(1.0, 0.94, 0.82, 0.12), 3, pad_x, 3.0))
	button.add_theme_stylebox_override("pressed", _borderless_box(Color(1.0, 0.94, 0.82, 0.20), 3, pad_x, 3.0))
	button.add_theme_stylebox_override("hover_pressed", _borderless_box(Color(1.0, 0.94, 0.82, 0.20), 3, pad_x, 3.0))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("e8c47a")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color("e4d6bb"))
	button.add_theme_color_override("font_hover_color", Color("faf2df"))
	button.add_theme_color_override("font_pressed_color", Color("faf2df"))
	button.add_theme_color_override("icon_normal_color", Color("e4d6bb"))
	button.add_theme_color_override("icon_hover_color", Color("faf2df"))
	button.add_theme_color_override("icon_pressed_color", Color("faf2df"))


func _apply_wood_divider_skin(button: Button, compact := false) -> void:
	var px := 10.0 if compact else 12.0
	var py := 3.0 if compact else 4.0
	button.add_theme_stylebox_override("normal", _borderless_box(Color(0, 0, 0, 0), 3, px, py))
	button.add_theme_stylebox_override("hover", _borderless_box(Color("e6dcc5"), 3, px, py))
	button.add_theme_stylebox_override("pressed", _borderless_box(UI.PAPER_RAISED, 3, px, py, UI.SEAL, SIDE_BOTTOM, 2))
	button.add_theme_stylebox_override("hover_pressed", _borderless_box(UI.PAPER_RAISED, 3, px, py, UI.SEAL, SIDE_BOTTOM, 2))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = UI.SEAL
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", UI.MUTED)
	button.add_theme_color_override("font_hover_color", UI.INK)
	button.add_theme_color_override("font_pressed_color", UI.INK)
	button.add_theme_color_override("font_hover_pressed_color", UI.INK)


func _hairline(color := Color(0.55, 0.48, 0.37, 0.24)) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _bind_quiet_hover(btn: Button, rest_alpha := 0.62) -> void:
	btn.modulate.a = rest_alpha
	btn.mouse_entered.connect(func(): btn.modulate.a = 1.0)
	btn.mouse_exited.connect(func(): btn.modulate.a = 1.0 if btn.has_focus() else rest_alpha)
	btn.focus_entered.connect(func(): btn.modulate.a = 1.0)
	btn.focus_exited.connect(func(): btn.modulate.a = 1.0 if btn.is_hovered() else rest_alpha)


func _build_layout() -> void:
	# ── 1. 轻薄胡桃木匣顶沿（38px）：返回 + 三露耳分卷签 + 静默计数 + 静默放大镜 ──
	rim_bar = HBoxContainer.new()
	rim_bar.name = "SpecimenRim"
	rim_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	rim_bar.offset_left = CASE_INSET_X + 10.0
	rim_bar.offset_right = -(CASE_INSET_X + 32.0)
	rim_bar.offset_top = 6.0
	rim_bar.offset_bottom = TOP_RIM_HEIGHT
	rim_bar.add_theme_constant_override("separation", 6)
	add_child(rim_bar)

	origin_back_btn = Button.new()
	origin_back_btn.name = "ReturnToOrigin"
	origin_back_btn.text = "返回远征"
	origin_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	origin_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(origin_back_btn, &"caption")
	UI.button_icon(origin_back_btn, "back", 14)
	_apply_rim_ghost_skin(origin_back_btn, 8.0)
	origin_back_btn.pressed.connect(_return_to_origin)
	origin_back_btn.hide()
	rim_bar.add_child(origin_back_btn)

	var all_volumes: Array = Codex.VOLUMES.duplicate(true)
	all_volumes.append({"id": "almanac", "name": "岁时卷", "icon": "history"})
	for volume in all_volumes:
		var vid := String(volume.id)
		var btn := Button.new()
		btn.name = "Volume_" + vid
		btn.text = String(volume.name)
		btn.toggle_mode = true
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Typography.apply(btn, &"section")
		UI.button_icon(btn, String(volume.icon), 14)
		_apply_ear_tab_skin(btn)
		btn.pressed.connect(func():
			sound_requested.emit("wood")
			_select_volume(vid, true))
		rim_bar.add_child(btn)
		volume_buttons[vid] = btn

		var dot := Panel.new()
		dot.name = "UnreadDot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot_style := StyleBoxFlat.new()
		dot_style.bg_color = UI.SEAL
		dot_style.set_border_width_all(0)
		dot_style.set_corner_radius_all(4)
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -10
		dot.offset_top = 7
		dot.offset_right = -5
		dot.offset_bottom = 12
		dot.hide()
		btn.add_child(dot)
		volume_dots[vid] = dot

	var tally_pad := MarginContainer.new()
	tally_pad.add_theme_constant_override("margin_left", 10)
	tally_pad.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rim_bar.add_child(tally_pad)

	tally_label = Label.new()
	tally_label.name = "CollectionCount"
	Typography.apply(tally_label, &"caption")
	tally_label.add_theme_color_override("font_color", Color("d2c09d"))
	tally_pad.add_child(tally_label)

	var rim_spacer := Control.new()
	rim_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rim_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim_bar.add_child(rim_spacer)

	search_toggle_btn = Button.new()
	search_toggle_btn.name = "SearchToggle"
	search_toggle_btn.custom_minimum_size = Vector2(26, 26)
	search_toggle_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	search_toggle_btn.tooltip_text = "检索 · /"
	UI.button_icon(search_toggle_btn, "search", 14)
	_apply_rim_ghost_skin(search_toggle_btn, 4.0)
	search_toggle_btn.pressed.connect(func():
		sound_requested.emit("wood")
		_set_search_expanded(true))
	rim_bar.add_child(search_toggle_btn)

	search = LineEdit.new()
	search.name = "CodexSearch"
	search.placeholder_text = "名称或系谱"
	search.tooltip_text = "按 / 检索，按 Esc 收起"
	search.custom_minimum_size = Vector2(160, 24)
	search.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	search.right_icon = UI.icon("search")
	search.clear_button_enabled = true
	search.add_theme_stylebox_override("normal", UI.padded_ornament("ebe2cc", "8b6b49", 9.0, 2.0, "field", true))
	search.add_theme_stylebox_override("focus", UI.padded_ornament("f4ebd6", "9e4232", 9.0, 2.0, "field", true))
	search.text_changed.connect(func(_text: String): _apply_filters(true))
	search.focus_exited.connect(func():
		if search.text.strip_edges().is_empty():
			_set_search_expanded(false))
	search.hide()
	rim_bar.add_child(search)

	# ── 2. 匣内麻纸标本床（放宽页边距与呼吸留白） ──
	var bed_margin := MarginContainer.new()
	bed_margin.name = "SpecimenBed"
	bed_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bed_margin.add_theme_constant_override("margin_left", int(CASE_INSET_X) + 18)
	bed_margin.add_theme_constant_override("margin_right", int(CASE_INSET_X) + 18)
	bed_margin.add_theme_constant_override("margin_top", int(TOP_RIM_HEIGHT) + 10)
	bed_margin.add_theme_constant_override("margin_bottom", int(CASE_INSET_BOTTOM) + 10)
	add_child(bed_margin)

	bed_box = VBoxContainer.new()
	bed_box.name = "CodexRoot"
	bed_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bed_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bed_box.add_theme_constant_override("separation", 8)
	bed_margin.add_child(bed_box)

	var filter_row := HBoxContainer.new()
	filter_row.name = "FilterRow"
	filter_row.add_theme_constant_override("separation", 8)
	bed_box.add_child(filter_row)

	lineage_bar = HFlowContainer.new()
	lineage_bar.name = "LineageBar"
	lineage_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lineage_bar.add_theme_constant_override("h_separation", 4)
	lineage_bar.add_theme_constant_override("v_separation", 4)
	filter_row.add_child(lineage_bar)

	missing_toggle = Button.new()
	missing_toggle.name = "MissingOnlyToggle"
	missing_toggle.text = "未录"
	missing_toggle.toggle_mode = true
	missing_toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	missing_toggle.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	missing_toggle.tooltip_text = "只看尚未收录条目"
	Typography.apply(missing_toggle, &"caption")
	_apply_wood_divider_skin(missing_toggle, true)
	missing_toggle.toggled.connect(func(pressed: bool):
		sound_requested.emit("wood")
		only_missing = pressed
		_apply_filters(true))
	filter_row.add_child(missing_toggle)

	bed_box.add_child(_hairline())

	main_split = HBoxContainer.new()
	main_split.name = "CodexMainSplit"
	main_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_split.add_theme_constant_override("separation", 16)
	bed_box.add_child(main_split)

	_build_gallery_wall()
	_build_almanac_view()
	_build_detail_drawer()


func _build_gallery_wall() -> void:
	gallery_scroll = OverlayScroll.new()
	gallery_scroll.name = "GalleryScroll"
	gallery_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gallery_scroll.follow_focus = true
	gallery_scroll.gui_input.connect(_on_gallery_bg_input)
	main_split.add_child(gallery_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	gallery_scroll.add_child(margin)

	var scroll_body := VBoxContainer.new()
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_body.add_theme_constant_override("separation", 18)
	margin.add_child(scroll_body)

	gallery_grid = GridContainer.new()
	gallery_grid.name = "GalleryGrid"
	gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	gallery_grid.add_theme_constant_override("h_separation", CARD_GAP)
	gallery_grid.add_theme_constant_override("v_separation", CARD_GAP)
	scroll_body.add_child(gallery_grid)

	upcoming_section = VBoxContainer.new()
	upcoming_section.name = "UpcomingSection"
	upcoming_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upcoming_section.mouse_filter = Control.MOUSE_FILTER_PASS
	upcoming_section.add_theme_constant_override("separation", 12)
	scroll_body.add_child(upcoming_section)

	var seal_row := HBoxContainer.new()
	seal_row.add_theme_constant_override("separation", 12)
	upcoming_section.add_child(seal_row)
	seal_row.add_child(_hairline())

	upcoming_toggle_btn = Button.new()
	upcoming_toggle_btn.name = "UpcomingToggle"
	upcoming_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	upcoming_toggle_btn.tooltip_text = "展开或收起尚未登场的传闻条目"
	Typography.apply(upcoming_toggle_btn, &"caption")
	_apply_wood_divider_skin(upcoming_toggle_btn, true)
	upcoming_toggle_btn.pressed.connect(func():
		sound_requested.emit("paper")
		rumors_expanded = not rumors_expanded
		_rebuild_lineage_bar()
		_apply_filters(false))
	seal_row.add_child(upcoming_toggle_btn)
	seal_row.add_child(_hairline())

	upcoming_grid = GridContainer.new()
	upcoming_grid.name = "UpcomingGrid"
	upcoming_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upcoming_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	upcoming_grid.add_theme_constant_override("h_separation", CARD_GAP)
	upcoming_grid.add_theme_constant_override("v_separation", CARD_GAP)
	upcoming_grid.hide()
	upcoming_section.add_child(upcoming_grid)

	empty_box = VBoxContainer.new()
	empty_box.name = "EmptyState"
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_box.add_theme_constant_override("separation", 8)
	var empty_label := Label.new()
	empty_label.text = "当前筛选下暂无标本。"
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(empty_label, &"body")
	empty_label.add_theme_color_override("font_color", UI.MUTED)
	empty_box.add_child(empty_label)
	empty_reset = Button.new()
	empty_reset.name = "ResetFilters"
	empty_reset.text = "清除筛选"
	empty_reset.theme_type_variation = "QuietButton"
	empty_reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	empty_reset.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	empty_reset.pressed.connect(_reset_filters)
	empty_box.add_child(empty_reset)
	empty_box.hide()
	scroll_body.add_child(empty_box)

	gallery_scroll.resized.connect(_update_grid_columns)


func _build_almanac_view() -> void:
	almanac_view = VBoxContainer.new()
	almanac_view.name = "AlmanacChronicleView"
	almanac_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	almanac_view.add_theme_constant_override("separation", 8)
	almanac_view.hide()
	main_split.add_child(almanac_view)

	almanac_scroll = OverlayScroll.new()
	almanac_scroll.name = "AlmanacScroll"
	almanac_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	almanac_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	almanac_scroll.follow_focus = true
	almanac_view.add_child(almanac_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	almanac_scroll.add_child(margin)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	margin.add_child(body)

	almanac_phenomena_section = VBoxContainer.new()
	almanac_phenomena_section.name = "PhenomenaSection"
	almanac_phenomena_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_phenomena_section.add_theme_constant_override("separation", 10)
	body.add_child(almanac_phenomena_section)

	var ph_head := HBoxContainer.new()
	ph_head.add_theme_constant_override("separation", 10)
	almanac_phenomena_section.add_child(ph_head)
	almanac_phenomena_header = Label.new()
	almanac_phenomena_header.name = "PhenomenaHeader"
	Typography.apply(almanac_phenomena_header, &"section")
	almanac_phenomena_header.add_theme_color_override("font_color", UI.INK)
	ph_head.add_child(almanac_phenomena_header)
	ph_head.add_child(_hairline())

	almanac_phenomena_grid = GridContainer.new()
	almanac_phenomena_grid.name = "PhenomenaGrid"
	almanac_phenomena_grid.columns = 4
	almanac_phenomena_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_phenomena_grid.add_theme_constant_override("h_separation", 14)
	almanac_phenomena_grid.add_theme_constant_override("v_separation", 12)
	almanac_phenomena_section.add_child(almanac_phenomena_grid)

	almanac_occasions_section = VBoxContainer.new()
	almanac_occasions_section.name = "OccasionsSection"
	almanac_occasions_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_occasions_section.add_theme_constant_override("separation", 10)
	body.add_child(almanac_occasions_section)

	var occ_head := HBoxContainer.new()
	occ_head.add_theme_constant_override("separation", 10)
	almanac_occasions_section.add_child(occ_head)
	almanac_occasions_header = Label.new()
	almanac_occasions_header.name = "OccasionsHeader"
	Typography.apply(almanac_occasions_header, &"section")
	almanac_occasions_header.add_theme_color_override("font_color", UI.INK)
	occ_head.add_child(almanac_occasions_header)
	occ_head.add_child(_hairline())

	almanac_occasions_grid = GridContainer.new()
	almanac_occasions_grid.name = "OccasionsGrid"
	almanac_occasions_grid.columns = 4
	almanac_occasions_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_occasions_grid.add_theme_constant_override("h_separation", 14)
	almanac_occasions_grid.add_theme_constant_override("v_separation", 12)
	almanac_occasions_section.add_child(almanac_occasions_grid)

	almanac_terms_section = VBoxContainer.new()
	almanac_terms_section.name = "TermsSection"
	almanac_terms_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_terms_section.add_theme_constant_override("separation", 10)
	body.add_child(almanac_terms_section)

	var tm_head := HBoxContainer.new()
	tm_head.add_theme_constant_override("separation", 10)
	almanac_terms_section.add_child(tm_head)
	almanac_terms_header = Label.new()
	almanac_terms_header.name = "TermsHeader"
	Typography.apply(almanac_terms_header, &"section")
	almanac_terms_header.add_theme_color_override("font_color", UI.INK)
	tm_head.add_child(almanac_terms_header)
	tm_head.add_child(_hairline())

	almanac_terms_grid = GridContainer.new()
	almanac_terms_grid.name = "TermsGrid"
	almanac_terms_grid.columns = 4
	almanac_terms_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_terms_grid.add_theme_constant_override("h_separation", 12)
	almanac_terms_grid.add_theme_constant_override("v_separation", 10)
	almanac_terms_section.add_child(almanac_terms_grid)

	almanac_empty_box = VBoxContainer.new()
	almanac_empty_box.name = "AlmanacEmptyState"
	almanac_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	almanac_empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	almanac_empty_box.add_theme_constant_override("separation", 8)
	var a_empty_lbl := Label.new()
	a_empty_lbl.text = "当前筛选下暂无岁时印录。"
	a_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(a_empty_lbl, &"body")
	a_empty_lbl.add_theme_color_override("font_color", UI.MUTED)
	almanac_empty_box.add_child(a_empty_lbl)
	var a_reset := Button.new()
	a_reset.text = "清除筛选"
	a_reset.theme_type_variation = "QuietButton"
	a_reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	a_reset.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	a_reset.pressed.connect(_reset_filters)
	almanac_empty_box.add_child(a_reset)
	almanac_empty_box.hide()
	body.add_child(almanac_empty_box)

	almanac_view.add_child(_hairline(Color(0.42, 0.33, 0.22, 0.20)))

	almanac_terms_track = Control.new()
	almanac_terms_track.name = "AlmanacTermsTrack"
	almanac_terms_track.custom_minimum_size = Vector2(0, 24)
	almanac_terms_track.mouse_filter = Control.MOUSE_FILTER_STOP
	almanac_terms_track.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	almanac_terms_track.draw.connect(_draw_almanac_terms_track)
	almanac_terms_track.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			sound_requested.emit("wood")
			active_lineage = "" if active_lineage == "terms" else "terms"
			_sync_lineage_pressed()
			_apply_filters(true))
	almanac_view.add_child(almanac_terms_track)


func _build_detail_drawer() -> void:
	# 右侧抽拉「博物考据托盘」：京都画册级留白排版，零多余底盒与表单标签
	detail_drawer = PanelContainer.new()
	detail_drawer.name = "DetailDrawer"
	detail_drawer.custom_minimum_size = Vector2(DRAWER_WIDTH, 0)
	detail_drawer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var drawer_style := StyleBoxFlat.new()
	drawer_style.bg_color = UI.PAPER_RAISED
	drawer_style.set_border_width_all(0)
	drawer_style.border_color = UI.SEAL
	drawer_style.border_width_left = 3
	drawer_style.set_corner_radius_all(4)
	drawer_style.shadow_size = 10
	drawer_style.shadow_offset = Vector2(-3, 2)
	drawer_style.shadow_color = Color(0.10, 0.07, 0.04, 0.14)
	drawer_style.content_margin_left = 18
	drawer_style.content_margin_right = 18
	drawer_style.content_margin_top = 12
	drawer_style.content_margin_bottom = 14
	detail_drawer.add_theme_stylebox_override("panel", drawer_style)
	detail_drawer.draw.connect(func():
		var ds := detail_drawer.size
		if ds.y < 60.0:
			return
		detail_drawer.draw_rect(Rect2(4.0, 0.0, ds.x - 8.0, 1.0), Color(1.0, 0.99, 0.96, 0.85))
		var mid_y := ds.y * 0.5
		detail_drawer.draw_rect(Rect2(0.0, mid_y - 16.0, 3.0, 32.0), Color("c9a255"))
		detail_drawer.draw_rect(Rect2(1.0, mid_y - 14.0, 1.0, 28.0), Color("f4dc9e", 0.72)))
	detail_drawer.hide()
	main_split.add_child(detail_drawer)

	var drawer_col := VBoxContainer.new()
	drawer_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drawer_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drawer_col.add_theme_constant_override("separation", 10)
	detail_drawer.add_child(drawer_col)

	# 1. 顶行：极简汉字版号 + 静默翻页与关闭
	var nav_bar := HBoxContainer.new()
	nav_bar.name = "DetailNav"
	nav_bar.add_theme_constant_override("separation", 4)
	drawer_col.add_child(nav_bar)

	detail_serial = Label.new()
	detail_serial.name = "DetailSerial"
	Typography.apply(detail_serial, &"caption")
	detail_serial.add_theme_color_override("font_color", UI.MUTED)
	nav_bar.add_child(detail_serial)

	var nav_spacer := Control.new()
	nav_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_bar.add_child(nav_spacer)

	prev_button = Button.new()
	prev_button.name = "PreviousEntry"
	prev_button.theme_type_variation = "UtilityButton"
	prev_button.custom_minimum_size = Vector2(24, 24)
	prev_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	prev_button.tooltip_text = "上一枚 · ←"
	UI.button_icon(prev_button, "previous", 13)
	prev_button.pressed.connect(_step_detail.bind(-1))
	_bind_quiet_hover(prev_button, 0.65)
	nav_bar.add_child(prev_button)

	detail_page_label = Label.new()
	detail_page_label.name = "DetailPage"
	Typography.apply(detail_page_label, &"caption")
	detail_page_label.add_theme_color_override("font_color", UI.FAINT)
	nav_bar.add_child(detail_page_label)

	next_button = Button.new()
	next_button.name = "NextEntry"
	next_button.theme_type_variation = "UtilityButton"
	next_button.custom_minimum_size = Vector2(24, 24)
	next_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	next_button.tooltip_text = "下一枚 · →"
	UI.button_icon(next_button, "next", 13)
	next_button.pressed.connect(_step_detail.bind(1))
	_bind_quiet_hover(next_button, 0.65)
	nav_bar.add_child(next_button)

	drawer_close_btn = Button.new()
	drawer_close_btn.name = "CloseDrawer"
	drawer_close_btn.theme_type_variation = "UtilityButton"
	drawer_close_btn.custom_minimum_size = Vector2(24, 24)
	drawer_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	drawer_close_btn.tooltip_text = "收起 · Esc / 右键"
	UI.button_icon(drawer_close_btn, "close", 12)
	drawer_close_btn.pressed.connect(func(): close_detail(false))
	_bind_quiet_hover(drawer_close_btn, 0.65)
	nav_bar.add_child(drawer_close_btn)

	# 2. 嵌入式活态生态观察窗（未见态纯暗墨剪影，绝不叠大问号）
	stage_frame = Control.new()
	stage_frame.name = "HabitatShowcase"
	stage_frame.custom_minimum_size = Vector2(0, 192)
	stage_frame.clip_contents = true
	stage_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_frame.tooltip_text = "轻点角色直接试招 · Space 定格"
	stage_frame.gui_input.connect(_on_stage_input)
	drawer_col.add_child(stage_frame)

	habitat_stage = Habitat.new()
	habitat_stage.name = "CodexHabitat"
	habitat_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_frame.add_child(habitat_stage)

	stage_actor = PixelActor.new()
	stage_actor.name = "ShowcaseActor"
	stage_actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_actor.preserve_relative_size = false
	stage_actor.focus_idle_camera = true
	stage_actor.scale_step = 0.5
	stage_actor.ground_ratio = 0.80
	stage_actor.max_display_size = Vector2(216, 158)
	stage_frame.add_child(stage_actor)

	stage_npc_portrait = NpcPortrait.new()
	stage_npc_portrait.name = "ShowcaseNpcPortrait"
	stage_npc_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_npc_portrait.pixel_scale = 5.0
	stage_npc_portrait.hide()
	stage_frame.add_child(stage_npc_portrait)

	# 3. 精简动作木签条（最多 3 个核心动作；播停与倍速常态轻隐不抢眼）
	action_bar = HBoxContainer.new()
	action_bar.name = "ActionChipBar"
	action_bar.add_theme_constant_override("separation", 4)
	drawer_col.add_child(action_bar)

	action_chips_box = HBoxContainer.new()
	action_chips_box.name = "ActionChips"
	action_chips_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_chips_box.add_theme_constant_override("separation", 4)
	action_bar.add_child(action_chips_box)

	playback_btn = Button.new()
	playback_btn.name = "StagePlayback"
	playback_btn.theme_type_variation = "UtilityButton"
	playback_btn.custom_minimum_size = Vector2(24, 24)
	playback_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	playback_btn.tooltip_text = "定格 / 继续 · Space"
	UI.button_icon(playback_btn, "pause", 12)
	playback_btn.pressed.connect(_toggle_stage_playback)
	_bind_quiet_hover(playback_btn, 0.58)
	action_bar.add_child(playback_btn)

	speed_cycle_btn = Button.new()
	speed_cycle_btn.name = "SpeedCycle"
	speed_cycle_btn.text = SPEED_LABELS[speed_index]
	speed_cycle_btn.theme_type_variation = "UtilityButton"
	speed_cycle_btn.custom_minimum_size = Vector2(34, 24)
	speed_cycle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	speed_cycle_btn.tooltip_text = "切换动作倍速"
	Typography.apply(speed_cycle_btn, &"caption")
	speed_cycle_btn.pressed.connect(_cycle_speed)
	_bind_quiet_hover(speed_cycle_btn, 0.58)
	action_bar.add_child(speed_cycle_btn)

	# 4. 下半区书卷手记（去框化、去表单标签、留白疏朗）
	dossier_scroll = OverlayScroll.new()
	dossier_scroll.name = "DossierScroll"
	dossier_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dossier_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	drawer_col.add_child(dossier_scroll)

	dossier_content = VBoxContainer.new()
	dossier_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dossier_content.add_theme_constant_override("separation", 12)
	dossier_scroll.add_child(dossier_content)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	dossier_content.add_child(head_row)

	var name_col := VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 3)
	head_row.add_child(name_col)

	var title_line := HBoxContainer.new()
	title_line.add_theme_constant_override("separation", 10)
	name_col.add_child(title_line)

	detail_name = Label.new()
	detail_name.name = "EntryName"
	Typography.apply(detail_name, &"heading")
	detail_name.add_theme_color_override("font_color", UI.INK)
	title_line.add_child(detail_name)

	detail_record = Label.new()
	detail_record.name = "EncounterRecord"
	detail_record.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(detail_record, &"caption")
	detail_record.add_theme_color_override("font_color", UI.GREEN)
	title_line.add_child(detail_record)

	detail_sub = Label.new()
	detail_sub.name = "EntrySubtitle"
	detail_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_sub, &"caption")
	detail_sub.add_theme_color_override("font_color", UI.MUTED)
	name_col.add_child(detail_sub)

	detail_roster_btn = Button.new()
	detail_roster_btn.name = "InspectInRoster"
	detail_roster_btn.text = "居所 →"
	detail_roster_btn.theme_type_variation = "CaptionQuietButton"
	detail_roster_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_roster_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_roster_btn.tooltip_text = "前往居所查看兵装与修习"
	detail_roster_btn.pressed.connect(func():
		var member_id := String(visual_members.get(active_detail_id, ""))
		if not member_id.is_empty():
			return_origin = ""
			sound_requested.emit("wood")
			roster_inspect_requested.emit(member_id))
	detail_roster_btn.hide()
	head_row.add_child(detail_roster_btn)

	detail_visit_btn = Button.new()
	detail_visit_btn.name = "VisitNeighborButton"
	detail_visit_btn.text = "去拜访 →"
	detail_visit_btn.theme_type_variation = "CaptionQuietButton"
	detail_visit_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_visit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_visit_btn.tooltip_text = "前往本阵「邻里」与这位邻里寒暄赠礼"
	detail_visit_btn.pressed.connect(func():
		if active_volume == "neighbors" and not active_detail_id.is_empty():
			return_origin = ""
			sound_requested.emit("wood")
			neighbor_visit_requested.emit(active_detail_id))
	detail_visit_btn.hide()
	head_row.add_child(detail_visit_btn)

	# 无框通透单行数值条（基准口径收进悬停提示，彻底告别 4 个独立方块与啰嗦注释行）
	detail_stats_block = VBoxContainer.new()
	detail_stats_block.name = "StatsBlock"
	detail_stats_block.mouse_filter = Control.MOUSE_FILTER_PASS
	detail_stats_block.add_theme_constant_override("separation", 6)
	dossier_content.add_child(detail_stats_block)

	detail_stats_block.add_child(_hairline(Color(0.55, 0.48, 0.37, 0.20)))

	detail_stats_grid = GridContainer.new()
	detail_stats_grid.name = "DetailStats"
	detail_stats_grid.columns = 4
	detail_stats_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_stats_grid.add_theme_constant_override("h_separation", 10)
	detail_stats_block.add_child(detail_stats_grid)

	for key in STAT_LABELS:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 1)
		detail_stats_grid.add_child(col)
		var k_label := Label.new()
		k_label.text = STAT_LABELS[key]
		k_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(k_label, &"caption")
		k_label.add_theme_color_override("font_color", UI.FAINT)
		col.add_child(k_label)
		var v_label := Label.new()
		v_label.text = "—"
		v_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		Typography.apply(v_label, &"section")
		v_label.add_theme_color_override("font_color", UI.INK)
		col.add_child(v_label)
		detail_stat_values[key] = v_label

	detail_mid_divider = _hairline(Color(0.55, 0.48, 0.37, 0.20))
	dossier_content.add_child(detail_mid_divider)

	# 战技与应对（无表单标签，朱色招式名 → 正文 → 轻点应对句自然衔接）
	detail_skill_box = VBoxContainer.new()
	detail_skill_box.name = "SkillBlock"
	detail_skill_box.add_theme_constant_override("separation", 6)
	dossier_content.add_child(detail_skill_box)

	detail_skill_name = Label.new()
	detail_skill_name.name = "SkillName"
	Typography.apply(detail_skill_name, &"section")
	detail_skill_name.add_theme_color_override("font_color", UI.SEAL)
	detail_skill_box.add_child(detail_skill_name)

	detail_skill_desc = Label.new()
	detail_skill_desc.name = "SkillDescription"
	detail_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_skill_desc, &"body")
	detail_skill_desc.add_theme_color_override("font_color", UI.INK)
	detail_skill_box.add_child(detail_skill_desc)

	detail_advice = Label.new()
	detail_advice.name = "TacticalAdvice"
	detail_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_advice, &"caption")
	detail_advice.add_theme_color_override("font_color", UI.MUTED)
	detail_skill_box.add_child(detail_advice)

	# 底部无底色框、仅左缘 2px 淡朱竖线的旅人引语
	detail_story_box = PanelContainer.new()
	detail_story_box.name = "StoryBlock"
	detail_story_box.add_theme_stylebox_override("panel", _borderless_box(Color.TRANSPARENT, 0, 10.0, 2.0, Color(0.62, 0.26, 0.20, 0.55), SIDE_LEFT, 2))
	dossier_content.add_child(detail_story_box)

	detail_story = Label.new()
	detail_story.name = "TravelerJournal"
	detail_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_story, &"body")
	detail_story.add_theme_color_override("font_color", UI.MUTED)
	detail_story_box.add_child(detail_story)

	# 一句话极简封缄提示（无厚重灰底盒、无括号大段说教）
	detail_sealed_label = Label.new()
	detail_sealed_label.name = "SealedClue"
	detail_sealed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_sealed_label, &"body")
	detail_sealed_label.add_theme_color_override("font_color", UI.MUTED)
	detail_sealed_label.hide()
	dossier_content.add_child(detail_sealed_label)


func _set_search_expanded(open: bool) -> void:
	search_expanded = open
	search_toggle_btn.visible = not open
	search.visible = open
	if open:
		search.grab_focus.call_deferred()
		search.select_all()


func set_environment(daylight_vec: Vector3) -> void:
	if daylight.distance_squared_to(daylight_vec) <= 0.0004:
		return
	daylight = daylight_vec
	queue_redraw()
	if habitat_stage != null:
		habitat_stage.set_daylight(daylight)


func set_climate_chronicle(data: Dictionary) -> void:
	var ph: Variant = data.get("phenomena", [])
	var tm: Variant = data.get("terms", [])
	var oc: Variant = data.get("occasions", [])
	climate_chronicle = {
		"phenomena": ph.duplicate() if ph is Array else [],
		"terms": tm.duplicate() if tm is Array else [],
		"occasions": oc.duplicate() if oc is Array else [],
	}
	if active_volume == "almanac":
		_refresh_header()
		_refresh_almanac_view(false)


func open_almanac_chronicle(sub_filter := "", origin_page := "") -> void:
	if not origin_page.is_empty():
		return_origin = origin_page
	_refresh_origin_back()
	_select_volume("almanac", false)
	if sub_filter in ["phenomena", "occasions", "terms"]:
		active_lineage = sub_filter
		_sync_lineage_pressed()
		_apply_filters(true)


func render(new_presentation: Dictionary) -> void:
	presentation = new_presentation
	codex_data = presentation.get("codex", {})
	visual_members.clear()
	for member_id in presentation.get("members", {}):
		var mdata: Dictionary = presentation.members[member_id]
		var vid := String(mdata.get("hero", {}).get("visual_id", ""))
		if not vid.is_empty():
			visual_members[vid] = String(member_id)
	_refresh_header()
	if active_volume == "almanac":
		_refresh_almanac_view(false)
	else:
		_refresh_cards()
		if is_detail_open():
			_refresh_detail()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for card in cards.values():
		card.set_motion_enabled(enabled)
	_sync_stage_motion()


func is_detail_open() -> bool:
	return not active_detail_id.is_empty() and detail_drawer != null and detail_drawer.visible


func handle_escape() -> bool:
	if search != null and search.visible and (search.has_focus() or not search.text.is_empty()):
		search.text = ""
		search.release_focus()
		_set_search_expanded(false)
		_apply_filters(true)
		return true
	if is_detail_open():
		close_detail(false)
		return true
	if not return_origin.is_empty():
		_return_to_origin()
		return true
	return false


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	if not is_visible_in_tree():
		return false
	var focus_owner := viewport.gui_get_focus_owner()
	if is_detail_open():
		match event.keycode:
			KEY_LEFT, KEY_A:
				_step_detail(-1)
				return true
			KEY_RIGHT, KEY_D:
				_step_detail(1)
				return true
			KEY_SPACE:
				if not (focus_owner is BaseButton) and _entry_state(active_volume, active_detail_id) != "unseen":
					_toggle_stage_playback()
					return true
	else:
		if event.keycode == KEY_Q or event.keycode == KEY_E:
			var cur_idx := VOLUME_CYCLE.find(active_volume)
			if cur_idx < 0:
				cur_idx = 0
			var step := 1 if event.keycode == KEY_E else -1
			sound_requested.emit("wood")
			_select_volume(VOLUME_CYCLE[posmod(cur_idx + step, VOLUME_CYCLE.size())], true)
			return true
	if event.keycode == KEY_SLASH and search != null:
		_set_search_expanded(true)
		viewport.set_input_as_handled()
		return true
	return false


func open_entry(volume: String, visual_id: String, keep_origin := true, from_page := "") -> void:
	var target_vol := volume if volume in ["monsters", "humans", "neighbors"] else ("neighbors" if CampNpcs.is_known(visual_id) else "monsters")
	if not keep_origin:
		return_origin = from_page
		_refresh_origin_back()
	if active_volume != target_vol:
		_select_volume(target_vol, false)
	if target_vol == "neighbors":
		if not CampNpcs.is_known(visual_id):
			return
	elif not library.entries.has(visual_id):
		return
	if (upcoming_order.get(target_vol, []) as Array).has(visual_id) and not rumors_expanded:
		rumors_expanded = true
		_rebuild_lineage_bar()
		_apply_filters(false)

	var was_open := is_detail_open()
	var was_unread := _is_unread(target_vol, visual_id)
	active_detail_id = visual_id
	paused = false
	detail_drawer.visible = true
	_sync_selected_cards()
	_refresh_detail()
	_update_grid_columns()
	_scroll_to_active_card()

	if not was_open:
		_animate_drawer_in()
	queue_redraw()
	sound_requested.emit("seal" if was_unread else "paper")

	if was_unread:
		entry_read_requested.emit(target_vol, visual_id)


func close_detail(clear_origin := false) -> void:
	var was_open := is_detail_open()
	if clear_origin:
		return_origin = ""
		_refresh_origin_back()
	active_detail_id = ""
	paused = false
	if detail_drawer != null:
		detail_drawer.hide()
	_sync_selected_cards()
	_sync_stage_motion()
	_update_grid_columns()
	queue_redraw()
	if was_open:
		sound_requested.emit("paper")


func _animate_drawer_in() -> void:
	if _drawer_tween != null:
		_drawer_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		detail_drawer.modulate.a = 1.0
		return
	detail_drawer.modulate.a = 0.0
	_drawer_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_drawer_tween.tween_property(detail_drawer, "modulate:a", 1.0, 0.16)


func _scroll_to_active_card() -> void:
	if gallery_scroll == null or active_detail_id.is_empty() or not cards.has(active_detail_id):
		return
	var card: Control = cards[active_detail_id]
	if card.visible:
		gallery_scroll.ensure_control_visible.call_deferred(card)


func _sync_selected_cards() -> void:
	var open := is_detail_open()
	for id in cards:
		cards[id].set_selected(open and id == active_detail_id)


func _on_gallery_bg_input(event: InputEvent) -> void:
	if not is_detail_open():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		close_detail(false)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and is_detail_open():
		close_detail(false)
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if search != null and search.has_focus():
		if event.keycode == KEY_ESCAPE:
			search.text = ""
			search.release_focus()
			_set_search_expanded(false)
			_apply_filters(true)
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_SLASH:
			_set_search_expanded(true)
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			if is_detail_open():
				_step_detail(-1)
				get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			if is_detail_open():
				_step_detail(1)
				get_viewport().set_input_as_handled()
		KEY_SPACE:
			if is_detail_open():
				_toggle_stage_playback()
				get_viewport().set_input_as_handled()


func _on_visibility_changed() -> void:
	_sync_stage_motion()
	for card in cards.values():
		card._sync_state()
	if is_visible_in_tree():
		call_deferred("_update_grid_columns")


func _sync_stage_motion() -> void:
	if stage_actor == null or habitat_stage == null:
		return
	var state := _entry_state(active_volume, active_detail_id)
	var is_neighbor := active_volume == "neighbors"
	var masked := (state != "recruited") if is_neighbor else (state == "unseen")
	var active := is_visible_in_tree() and is_detail_open() and not masked
	var live := active and motion_enabled and not paused
	stage_actor.set_motion_enabled(live and not is_neighbor)
	if stage_npc_portrait != null:
		stage_npc_portrait.set_motion_enabled(active and motion_enabled and is_neighbor)
	habitat_stage.set_motion_enabled(live)
	if playback_btn != null:
		UI.button_icon(playback_btn, "start" if paused else "pause", 12)
		playback_btn.tooltip_text = "继续播放 · Space" if paused else "暂停定格 · Space"


func _return_to_origin() -> void:
	var target := return_origin
	return_origin = ""
	_refresh_origin_back()
	if not target.is_empty():
		sound_requested.emit("wood")
		return_requested.emit(target)


func clear_return_origin() -> void:
	return_origin = ""
	_refresh_origin_back()


func _refresh_origin_back() -> void:
	if origin_back_btn == null:
		return
	origin_back_btn.visible = RETURN_LABELS.has(return_origin)
	if origin_back_btn.visible:
		origin_back_btn.text = String(RETURN_LABELS[return_origin])


func _select_volume(volume: String, clear_origin := true) -> void:
	active_volume = volume
	active_lineage = ""
	only_missing = false
	rumors_expanded = false
	var is_alm := active_volume == "almanac"
	if missing_toggle != null:
		missing_toggle.set_pressed_no_signal(false)
		missing_toggle.tooltip_text = "只看尚未收录的天象、节庆与节气" if is_alm else "只看尚未收录条目"
	if search != null:
		search.text = ""
		search.placeholder_text = "天象或节庆" if is_alm else "名称或系谱"
	_set_search_expanded(false)
	if clear_origin:
		return_origin = ""
		_refresh_origin_back()
	for vid in volume_buttons:
		volume_buttons[vid].set_pressed_no_signal(vid == active_volume)
	close_detail(false)
	if gallery_scroll != null:
		gallery_scroll.visible = not is_alm
	if almanac_view != null:
		almanac_view.visible = is_alm
	_rebuild_lineage_bar()
	if is_alm:
		_refresh_header()
		_refresh_almanac_view(true)
	else:
		_rebuild_cards()
		_refresh_header()
		_refresh_cards()
	queue_redraw()


func _available_lineages(volume: String, include_upcoming: bool) -> Array[String]:
	var out: Array[String] = []
	for id in playable_order.get(volume, []):
		var g := String(id).get_slice("/", 1)
		if not g.is_empty() and not out.has(g):
			out.append(g)
	if include_upcoming:
		for id in upcoming_order.get(volume, []):
			var g := String(id).get_slice("/", 1)
			if not g.is_empty() and not out.has(g):
				out.append(g)
	return out


func _rebuild_lineage_bar() -> void:
	for child in lineage_bar.get_children():
		lineage_bar.remove_child(child)
		child.queue_free()
	lineage_buttons.clear()
	_add_lineage_button("", "全部")
	if active_volume == "almanac":
		_add_lineage_button("phenomena", "天象风物")
		_add_lineage_button("occasions", "岁时节庆")
		_add_lineage_button("terms", "二十四节气")
		_sync_lineage_pressed()
		return
	if active_volume == "neighbors":
		for g in CampNpcs.GROUPS:
			_add_lineage_button(String(g), String(g))
		_sync_lineage_pressed()
		return
	var groups := _available_lineages(active_volume, rumors_expanded)
	if not active_lineage.is_empty() and not groups.has(active_lineage):
		active_lineage = ""
	for group in groups:
		var title := String(Library.GROUPS.get(group, group))
		_add_lineage_button(group, title)
	_sync_lineage_pressed()


func _add_lineage_button(group: String, title: String) -> void:
	var btn := Button.new()
	btn.name = "Lineage_" + ("All" if group.is_empty() else group)
	btn.text = title
	btn.toggle_mode = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(btn, &"caption")
	_apply_wood_divider_skin(btn, true)
	btn.pressed.connect(func():
		sound_requested.emit("wood")
		active_lineage = group
		_sync_lineage_pressed()
		_apply_filters(true))
	lineage_bar.add_child(btn)
	lineage_buttons[group] = btn


func _sync_lineage_pressed() -> void:
	for key in lineage_buttons:
		lineage_buttons[key].set_pressed_no_signal(key == active_lineage)


func _rebuild_cards() -> void:
	for grid in [gallery_grid, upcoming_grid]:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	cards.clear()
	for id in playable_order.get(active_volume, []):
		_spawn_card(String(id), gallery_grid)
	for id in upcoming_order.get(active_volume, []):
		_spawn_card(String(id), upcoming_grid)
	_update_grid_columns()


func _spawn_card(id: String, parent_grid: GridContainer) -> void:
	var card := CodexCard.new()
	card.name = "CodexCard_" + id.replace("/", "_")
	card.set_motion_enabled(motion_enabled)
	card.pressed.connect(func():
		if is_detail_open() and active_detail_id == id:
			close_detail(false)
		else:
			open_entry(active_volume, id, true, ""))
	parent_grid.add_child(card)
	cards[id] = card


func _refresh_header() -> void:
	var cur := 0
	var total := 1
	if active_volume == "almanac":
		var seen_ph: Array = climate_chronicle.get("phenomena", [])
		var seen_occ: Array = climate_chronicle.get("occasions", [])
		cur = seen_ph.size() + seen_occ.size()
		total = maxi(1, Calendar.PHENOMENA_CATALOG.size() + Calendar.OCCASIONS_CATALOG.size())
		if tally_label != null:
			tally_label.text = "%d / %d 印" % [cur, total]
	else:
		var m_done := int(codex_data.get("monsters_defeated", 0))
		var m_total := int(codex_data.get("monsters_total", Codex.playable_monster_ids().size()))
		var h_done := int(codex_data.get("humans_recruited", 0))
		var h_total := int(codex_data.get("humans_total", Codex.playable_human_ids().size()))
		var n_done := int(codex_data.get("neighbors_met", 0))
		var n_total := int(codex_data.get("neighbors_total", CampNpcs.NPCS.size()))
		cur = m_done if active_volume == "monsters" else (n_done if active_volume == "neighbors" else h_done)
		total = m_total if active_volume == "monsters" else (n_total if active_volume == "neighbors" else h_total)
		if tally_label != null:
			tally_label.text = "已录 %d / %d" % [cur, total]

	if missing_toggle != null:
		var has_missing := cur < total
		missing_toggle.visible = has_missing
		if not has_missing and only_missing:
			only_missing = false
			missing_toggle.set_pressed_no_signal(false)

	var unread_m := int(codex_data.get("unread_monsters", 0))
	var unread_h := int(codex_data.get("unread_humans", 0))
	var unread_n := int(codex_data.get("unread_neighbors", 0))
	if volume_dots.has("monsters"):
		volume_dots["monsters"].visible = unread_m > 0
	if volume_dots.has("humans"):
		volume_dots["humans"].visible = unread_h > 0
	if volume_dots.has("neighbors"):
		volume_dots["neighbors"].visible = unread_n > 0
	if volume_dots.has("almanac"):
		volume_dots["almanac"].visible = false


func _entry_state(volume: String, id: String) -> String:
	if volume == "neighbors":
		var ninfo: Dictionary = codex_data.get("neighbors", {}).get(id, {})
		if bool(ninfo.get("met", false)):
			return "recruited"
		var camp_lvl := int(presentation.get("camp", {}).get("level", 1))
		if not CampNpcs.is_unlocked(id, camp_lvl):
			return "upcoming"
		return "unseen"
	if volume == "monsters":
		var info: Dictionary = codex_data.get("monsters", {}).get(id, {})
		if info.is_empty():
			if Codex.encounter_catalog().has(id):
				return "unseen"
			return "upcoming"
		if bool(info.get("defeated", false)):
			return "defeated"
		if bool(info.get("seen", false)):
			return "seen"
		return "unseen"
	var hinfo: Dictionary = codex_data.get("humans", {}).get(id, {})
	if not hinfo.is_empty():
		if bool(hinfo.get("recruited", false)):
			return "recruited"
		var member_id := String(visual_members.get(id, ""))
		var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
		if not mdata.is_empty() and not bool(mdata.get("unlocked", true)):
			return "locked"
		return "unrecruited"
	if visual_members.has(id):
		var member_id := String(visual_members[id])
		var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
		if bool(mdata.get("owned", false)):
			return "recruited"
		return "locked" if not bool(mdata.get("unlocked", true)) else "unrecruited"
	return "upcoming"


func _is_unread(volume: String, id: String) -> bool:
	var bkey := "humans" if volume == "humans" else ("neighbors" if volume == "neighbors" else "monsters")
	var bucket: Dictionary = codex_data.get(bkey, {})
	return bool(bucket.get(id, {}).get("unread", false))


func _plate_serial_of(volume: String, id: String) -> int:
	var order: Array = volume_order.get(volume, [])
	var idx := order.find(id)
	return idx + 1 if idx >= 0 else 1


func _concise_place(enc_meta: Dictionary) -> String:
	var raw := String(enc_meta.get("clue", "")).strip_edges()
	if raw.is_empty():
		return ""
	raw = raw.replace("镇守", "").replace("（区域决斗）", "").replace("出没于", "").strip_edges()
	# 将「风语林地」· 第五关 整理为更顺口简练的 第五关「风语林地」
	var segs := raw.split(" · ")
	if segs.size() == 2 and segs[1].begins_with("第"):
		return "%s%s" % [segs[1].strip_edges(), segs[0].strip_edges()]
	return raw


func _refresh_cards() -> void:
	var catalog := Codex.encounter_catalog()
	for id in cards:
		var card: Button = cards[id]
		var state := _entry_state(active_volume, id)
		var unread := _is_unread(active_volume, id)
		var serial_num := _plate_serial_of(active_volume, id)
		if active_volume == "neighbors":
			var npc := CampNpcs.npc_of(id)
			var ninfo: Dictionary = codex_data.get("neighbors", {}).get(id, {})
			var title_text := String(npc.get("name", id))
			var group_label := String(npc.get("group", "町民"))
			var blv := int(ninfo.get("bond_level", 0))
			var btitle := String(ninfo.get("bond_title", CampNpcs.bond_title(blv)))
			var badge_text := ""
			var tip := ""
			if state == "recruited":
				badge_text = "Lv.%d" % blv if blv > 0 else ""
				tip = "%s · %s\n情谊 Lv.%d %s" % [title_text, String(npc.get("title", "")), blv, btitle]
			elif state == "upcoming":
				badge_text = "Lv.%d" % int(npc.get("unlock_camp", 1))
				tip = "未识邻里 · %s\n本阵 Lv.%d 后现身于营地" % [group_label, int(npc.get("unlock_camp", 1))]
			else:
				tip = "未识邻里 · %s\n常驻%s，前往本阵「邻里」或轻点桌面小人即可结识" % [group_label, String(npc.get("facility_label", "营地"))]
			card.configure(library, id, "neighbors", title_text, state, false, unread, tip, serial_num, badge_text)
			card.set_selected(is_detail_open() and active_detail_id == id)
			continue
		var title_text := library.title(id)
		var group_text := library.group_title(id)
		var enc_meta: Dictionary = catalog.get(id, {})
		var is_boss := active_volume == "monsters" and bool(enc_meta.get("boss", false))
		var tip := ""
		if state == "unseen":
			var place := _concise_place(enc_meta)
			tip = "%s · %s\n%s" % ["未识首领" if is_boss else "未识魔物", group_text, place if not place.is_empty() else "未知区域"]
		elif state == "seen":
			tip = "%s · %s\n已遭遇（击败后解封手记）" % [title_text, group_text]
		elif state == "defeated":
			var kills := int(codex_data.get("monsters", {}).get(id, {}).get("kills", 0))
			tip = "%s%s · %s\n击败 %d 次" % [title_text, "（首领）" if is_boss else "", group_text, kills]
		elif state == "recruited":
			tip = "%s · %s\n在册武者" % [title_text, group_text]
		elif state == "upcoming":
			tip = "%s · %s\n传闻预览" % [title_text, group_text]
		else:
			tip = "%s · %s\n尚未入团" % [title_text, group_text]
		card.configure(library, id, active_volume, title_text, state, is_boss, unread, tip, _plate_serial_of(active_volume, id))
		card.set_selected(is_detail_open() and active_detail_id == id)
	_apply_filters(false)


func _matches_filter(key: String, query: String) -> bool:
	var state := _entry_state(active_volume, key)
	if active_volume == "neighbors":
		var npc := CampNpcs.npc_of(key)
		var grp := String(npc.get("group", "町民"))
		if not active_lineage.is_empty() and grp != active_lineage:
			return false
		if only_missing and state == "recruited":
			return false
		if not query.is_empty():
			var hay := grp + " " + String(npc.get("facility_label", ""))
			if state == "recruited":
				hay += " " + String(npc.get("name", "")) + " " + String(npc.get("title", ""))
			if not hay.to_lower().contains(query):
				return false
		return true
	var group := key.get_slice("/", 1)
	if not active_lineage.is_empty() and group != active_lineage:
		return false
	if only_missing and state not in ["unseen", "seen", "unrecruited", "locked"]:
		return false
	if not query.is_empty():
		var haystack := library.group_title(key) + " " + group
		if state != "unseen":
			haystack += " " + library.title(key) + " " + key
		if not haystack.to_lower().contains(query):
			return false
	return true


func _apply_filters(reset_scroll := false) -> void:
	if active_volume == "almanac":
		_refresh_almanac_view(reset_scroll)
		return
	var query := search.text.strip_edges().to_lower() if search != null else ""
	var playable_visible := 0
	for id in playable_order.get(active_volume, []):
		var key := String(id)
		if not cards.has(key):
			continue
		var ok := _matches_filter(key, query)
		cards[key].visible = ok
		if ok:
			playable_visible += 1

	var upcoming_matches := 0
	for id in upcoming_order.get(active_volume, []):
		var key := String(id)
		if not cards.has(key):
			continue
		var ok := _matches_filter(key, query)
		cards[key].visible = ok
		if ok:
			upcoming_matches += 1

	var show_upcoming_grid := upcoming_matches > 0 and (rumors_expanded or not query.is_empty())
	gallery_grid.visible = playable_visible > 0
	upcoming_section.visible = upcoming_matches > 0
	upcoming_grid.visible = show_upcoming_grid

	var rumor_title := "远域传闻" if active_volume == "monsters" else "异闻武者"
	upcoming_toggle_btn.text = ("收起%s ▴" % rumor_title) if show_upcoming_grid else ("%s · %d ▾" % [rumor_title, upcoming_matches])

	var effective_visible := playable_visible + (upcoming_matches if show_upcoming_grid else 0)
	empty_box.visible = effective_visible == 0 and upcoming_matches == 0
	if reset_scroll and gallery_scroll != null:
		gallery_scroll.scroll_vertical = 0
	if is_detail_open():
		_refresh_page_counter()


func _reset_filters() -> void:
	active_lineage = ""
	only_missing = false
	if missing_toggle != null:
		missing_toggle.set_pressed_no_signal(false)
	search.text = ""
	_set_search_expanded(false)
	_sync_lineage_pressed()
	_apply_filters(true)


func _visible_ids() -> Array[String]:
	var ids: Array[String] = []
	for id in playable_order.get(active_volume, []):
		var key := String(id)
		if cards.has(key) and cards[key].visible:
			ids.append(key)
	if upcoming_grid != null and upcoming_grid.visible:
		for id in upcoming_order.get(active_volume, []):
			var key := String(id)
			if cards.has(key) and cards[key].visible:
				ids.append(key)
	if ids.is_empty():
		for id in playable_order.get(active_volume, []):
			ids.append(String(id))
	return ids


func _refresh_page_counter() -> void:
	var vis_ids := _visible_ids()
	var vis_pos := vis_ids.find(active_detail_id)
	if vis_pos < 0:
		vis_pos = 0
	detail_page_label.text = "%02d / %02d" % [vis_pos + 1, maxi(1, vis_ids.size())]
	prev_button.disabled = vis_ids.size() < 2
	next_button.disabled = vis_ids.size() < 2


func _step_detail(direction: int) -> void:
	var ids := _visible_ids()
	if ids.size() < 2:
		return
	var idx := ids.find(active_detail_id)
	if idx < 0:
		idx = 0
	var target := ids[posmod(idx + direction, ids.size())]
	open_entry(active_volume, target, true, "")


func _on_stage_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		return
	if _entry_state(active_volume, active_detail_id) == "unseen":
		sound_requested.emit("wood")
		return
	_trigger_stage_demo()


func _trigger_stage_demo() -> void:
	if active_detail_id.is_empty() or _stage_cycle_actions.is_empty():
		return
	var act := _stage_cycle_actions[_stage_cycle_idx % _stage_cycle_actions.size()]
	_stage_cycle_idx = (_stage_cycle_idx + 1) % _stage_cycle_actions.size()
	sound_requested.emit("focus_tick")
	habitat_stage.pulse_signature()
	_play_stage_action(act)


func _toggle_stage_playback() -> void:
	if stage_actor == null or _entry_state(active_volume, active_detail_id) == "unseen":
		return
	var anim_sprite: AnimatedSprite2D = stage_actor.actor
	if not paused and anim_sprite != null and not anim_sprite.is_playing():
		_play_stage_action(_active_action)
		return
	paused = not paused
	sound_requested.emit("wood")
	_sync_stage_motion()


func _cycle_speed() -> void:
	speed_index = (speed_index + 1) % SPEED_OPTIONS.size()
	sound_requested.emit("wood")
	_apply_speed()


func _apply_speed() -> void:
	if speed_cycle_btn != null:
		speed_cycle_btn.text = SPEED_LABELS[speed_index]
	if stage_actor != null and stage_actor.actor != null:
		stage_actor.actor.speed_scale = SPEED_OPTIONS[speed_index]


func _rebuild_action_chips(id: String, masked: bool) -> void:
	for child in action_chips_box.get_children():
		action_chips_box.remove_child(child)
		child.queue_free()
	action_chips.clear()
	_stage_cycle_actions.clear()
	_stage_cycle_idx = 0
	action_bar.visible = not masked
	if masked or not library.entries.has(id):
		return

	var raw_anims: Array = library.entries[id].animations
	var avail: Array[String] = []
	for entry in raw_anims:
		avail.append(String(entry.name))

	var def_act := String(library.default_action(id))
	var sig_act := _signature_action_name(id)

	# 精简为最多 3 个最核心动作（待机 / 招牌 / 主攻；非必要不塞「死亡」增加噪音）
	var chosen: Array[String] = []
	for candidate in [def_act, sig_act, "attack", "attack1", "attack2", "cast", "skill", "walk", "run"]:
		if not candidate.is_empty() and avail.has(candidate) and not chosen.has(candidate):
			chosen.append(candidate)
		if chosen.size() >= MAX_ACTION_CHIPS:
			break
	for extra in avail:
		if chosen.size() >= MAX_ACTION_CHIPS:
			break
		if extra != "death" and not chosen.has(extra):
			chosen.append(extra)
	if chosen.size() < 2 and avail.has("death") and not chosen.has("death"):
		chosen.append("death")

	if not sig_act.is_empty():
		_stage_cycle_actions.append(sig_act)
	for act in chosen:
		if act != def_act and act != "death" and not _stage_cycle_actions.has(act):
			_stage_cycle_actions.append(act)
	if _stage_cycle_actions.is_empty() and not chosen.is_empty():
		_stage_cycle_actions.append(chosen[0])

	for act in chosen:
		var is_sig := (act == sig_act and act != def_act)
		var btn := Button.new()
		btn.name = "ActionChip_" + act
		var base_label := String(Library.ACTIONS.get(act, act))
		btn.text = base_label + (" ·" if is_sig else "")
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if is_sig:
			btn.tooltip_text = "招牌招式"
		Typography.apply(btn, &"caption")
		_apply_wood_divider_skin(btn, true)
		if is_sig:
			btn.add_theme_color_override("font_color", UI.SEAL)
		btn.pressed.connect(func():
			if is_sig:
				sound_requested.emit("focus_tick")
				habitat_stage.pulse_signature()
			else:
				sound_requested.emit("wood")
			_play_stage_action(act))
		action_chips_box.add_child(btn)
		action_chips[act] = btn

	_play_stage_action(def_act if not def_act.is_empty() else (chosen[0] if not chosen.is_empty() else "idle"))


func _play_stage_action(action_name: String) -> void:
	if active_detail_id.is_empty() or _entry_state(active_volume, active_detail_id) == "unseen":
		return
	_active_action = action_name
	paused = false
	stage_actor.set_visual(library, active_detail_id)
	stage_actor.play_action(StringName(action_name))
	_apply_speed()
	for key in action_chips:
		action_chips[key].set_pressed_no_signal(key == action_name)
	_sync_stage_motion()


func _signature_action_name(id: String) -> String:
	if not library.entries.has(id):
		return ""
	var avail: Array[String] = []
	for entry in library.entries[id].animations:
		avail.append(String(entry.name))
	var preferred := String(almanac.get(id, {}).get("action", ""))
	for action in [preferred, "flame_breath", "time_rewind", "frost_cast", "spore_aura", "gravity_net", "rift_open", "tomb_place", "trap_place", "smoke", "cast", "howl", "attack2", "attack1", "attack", "roll_attack", "transform"]:
		if not action.is_empty() and avail.has(action):
			return action
	return ""


func _refresh_detail() -> void:
	if active_detail_id.is_empty():
		return
	if active_volume == "neighbors":
		_refresh_neighbor_detail(active_detail_id)
		return
	if not library.entries.has(active_detail_id):
		return
	if stage_npc_portrait != null:
		stage_npc_portrait.hide()
	stage_actor.show()
	if detail_visit_btn != null:
		detail_visit_btn.hide()
	var id := active_detail_id
	var state := _entry_state(active_volume, id)
	var masked := state == "unseen"
	var profile: Dictionary = almanac.get(id, {})
	var catalog := Codex.encounter_catalog()
	var is_monster := active_volume == "monsters"
	var enc_meta: Dictionary = catalog.get(id, {})
	var is_boss := is_monster and bool(enc_meta.get("boss", false))
	var vol_name := "魔物卷" if is_monster else "人物卷"
	var cn_num := CodexCard.format_cn_serial(_plate_serial_of(active_volume, id))
	var place := _concise_place(enc_meta)

	detail_serial.text = "%s · %s · 区域首领" % [vol_name, cn_num] if is_boss else "%s · %s" % [vol_name, cn_num]
	_refresh_page_counter()

	var group := id.get_slice("/", 1)
	habitat_stage.set_daylight(daylight)
	habitat_stage.configure(group, not is_monster, masked, state == "upcoming")
	stage_actor.set_visual(library, id)
	stage_actor.modulate = CodexCard.SILHOUETTE_TINT if masked else (CodexCard.UPCOMING_TINT if state == "upcoming" else (CodexCard.UNRECRUITED_TINT if state in ["unrecruited", "locked"] else Color.WHITE))
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if masked else Control.CURSOR_POINTING_HAND
	stage_frame.tooltip_text = "未遭遇标本" if masked else "轻点角色直接试招 · Space 定格"
	_rebuild_action_chips(id, masked)
	if masked:
		stage_actor.play_action(library.default_action(id))
		stage_actor.set_motion_enabled(false)
		habitat_stage.set_motion_enabled(false)

	var group_title := library.group_title(id)
	detail_name.text = ("未识首领" if is_boss else "未识魔物") if masked else library.title(id)
	var member_id := String(visual_members.get(id, ""))
	detail_roster_btn.visible = (not is_monster) and not member_id.is_empty()

	if is_monster:
		var m_saved: Dictionary = codex_data.get("monsters", {}).get(id, {})
		if state == "defeated":
			var boss_tag := (String(enc_meta.boss_title) + " · ") if is_boss and not String(enc_meta.boss_title).is_empty() else ""
			detail_record.text = "%s击败 %d 次" % [boss_tag, int(m_saved.get("kills", 0))]
			detail_record.add_theme_color_override("font_color", UI.GREEN)
		elif state == "seen":
			detail_record.text = "已遭遇"
			detail_record.add_theme_color_override("font_color", UI.SEAL)
		elif state == "unseen":
			detail_record.text = ""
		else:
			detail_record.text = "传闻"
			detail_record.add_theme_color_override("font_color", UI.MUTED)

		# 极简两段副标题（告别四段连点与重复括号）
		if not place.is_empty():
			detail_sub.text = "%s · %s" % [group_title, place]
		else:
			var role_text := String(profile.get("role", ""))
			detail_sub.text = "%s · %s" % [group_title, role_text] if not role_text.is_empty() else group_title
	else:
		var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
		var role_text := String(profile.get("role", ""))
		if state == "recruited" and not mdata.is_empty():
			var lv := int(mdata.get("member", {}).get("level", 1))
			var gear := int(mdata.get("member", {}).get("gear", 0))
			detail_record.text = "Lv.%d · 兵装 +%d" % [lv, gear]
			detail_record.add_theme_color_override("font_color", UI.GREEN)
			detail_sub.text = "%s · 专属 %s" % [group_title, String(mdata.material_name)]
		elif state == "unrecruited" and not mdata.is_empty():
			detail_record.text = "可招募"
			detail_record.add_theme_color_override("font_color", UI.SEAL)
			detail_sub.text = "%s · 本阵大厅可招募" % group_title
		elif state == "locked" and not mdata.is_empty():
			detail_record.text = "未解锁"
			detail_record.add_theme_color_override("font_color", UI.MUTED)
			detail_sub.text = "%s · %s" % [group_title, String(mdata.unlock_text)]
		else:
			detail_record.text = "异闻"
			detail_record.add_theme_color_override("font_color", UI.MUTED)
			detail_sub.text = "%s · %s" % [group_title, role_text] if not role_text.is_empty() else group_title

	# 无框横排数值条（基准口径静默收进悬停提示）
	var stats := {}
	var basis_text := ""
	if not masked:
		if is_monster:
			if not enc_meta.is_empty():
				stats = Expedition.encounter_stats(int(enc_meta.first_stage), int(enc_meta.first_wave), enc_meta.first_enemy, 1.0)
				basis_text = "数值基准：%s第 %d 波 · 队伍 1 级" % [
					Expedition.stage_name_at(int(enc_meta.first_stage)), int(enc_meta.first_wave) + 1]
			else:
				var archetype := String(profile.get("reference_class", ""))
				stats = Expedition.Config.classes().get(archetype, {})
				basis_text = "数值基准：%s职业参考值" % CLASS_NAMES.get(archetype, "通用")
		else:
			var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
			if not mdata.is_empty():
				var hstats: Dictionary = mdata.get("stats", {})
				stats = {"hp": hstats.get("hp", 0), "damage": hstats.get("atk", 0),
					"attack_interval": hstats.get("interval", 0), "range": hstats.get("range", 0)}
				basis_text = "数值基准：当前旅团属性" if state == "recruited" else "数值基准：1 级初始参考"

	var show_stats := not masked and not stats.is_empty()
	detail_stats_block.visible = show_stats
	detail_mid_divider.visible = show_stats
	if show_stats:
		detail_stats_block.tooltip_text = basis_text
		for key in detail_stat_values:
			if not stats.has(key):
				detail_stat_values[key].text = "—"
			else:
				var suffix := "s" if key == "attack_interval" else ""
				detail_stat_values[key].text = String.num(snappedf(float(stats[key]), 0.01)).trim_suffix(".0") + suffix

	var lore_unlocked := (state in ["defeated", "upcoming"]) if is_monster else (state in ["recruited", "upcoming"])
	detail_skill_box.visible = lore_unlocked
	detail_story_box.visible = lore_unlocked
	detail_sealed_label.visible = not lore_unlocked

	if lore_unlocked:
		detail_skill_name.text = String(profile.get("skill_name", "—"))
		detail_skill_desc.text = String(profile.get("skill", ""))
		var adv := String(profile.get("advice", "")).strip_edges()
		detail_advice.visible = not adv.is_empty()
		detail_advice.text = "· " + adv if not adv.is_empty() else ""
		detail_story.text = "「%s」" % String(profile.get("story", ""))
	else:
		if state == "unseen":
			detail_sealed_label.text = "踏入%s后显露形貌，击败后解封手记。" % (place if not place.is_empty() else "对应关卡")
		elif state == "seen":
			detail_sealed_label.text = "首次击败后解封招式与手记。"
		else:
			detail_sealed_label.text = "招募入团后解封完整手记。"


func _refresh_neighbor_detail(id: String) -> void:
	var npc := CampNpcs.npc_of(id)
	if npc.is_empty():
		return
	var state := _entry_state("neighbors", id)
	var masked := state != "recruited"
	var ninfo: Dictionary = codex_data.get("neighbors", {}).get(id, {})
	var camp_lvl := int(presentation.get("camp", {}).get("level", 1))
	var unlocked := CampNpcs.is_unlocked(id, camp_lvl)
	var grp := String(npc.get("group", "町民"))
	var blv := int(ninfo.get("bond_level", 0))
	var btitle := String(ninfo.get("bond_title", CampNpcs.bond_title(blv)))
	var cn_num := CodexCard.format_cn_serial(_plate_serial_of("neighbors", id))

	detail_serial.text = "邻里卷 · %s · %s" % [cn_num, grp]
	_refresh_page_counter()

	habitat_stage.set_daylight(daylight)
	habitat_stage.configure("Town", true, masked, not unlocked)
	stage_actor.hide()
	if stage_npc_portrait != null:
		stage_npc_portrait.show()
		stage_npc_portrait.configure(id, masked)
		stage_npc_portrait.set_motion_enabled(not masked and motion_enabled and is_visible_in_tree())
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW
	stage_frame.tooltip_text = "未结识邻里" if masked else "%s · %s" % [String(npc.get("name", "")), String(npc.get("title", ""))]
	action_bar.visible = false
	detail_roster_btn.hide()
	if detail_visit_btn != null:
		detail_visit_btn.visible = unlocked

	detail_name.text = "未识邻里" if masked else String(npc.get("name", ""))
	if not masked:
		detail_record.text = "情谊 Lv.%d · %s" % [blv, btitle]
		detail_record.add_theme_color_override("font_color", UI.GREEN if blv >= 3 else UI.SEAL)
		detail_sub.text = "%s · 常驻%s" % [String(npc.get("title", "")), String(npc.get("facility_label", "营地"))]
	elif not unlocked:
		detail_record.text = "本阵 Lv.%d 现身" % int(npc.get("unlock_camp", 1))
		detail_record.add_theme_color_override("font_color", UI.MUTED)
		detail_sub.text = "%s · 扩建本阵后现身" % grp
	else:
		detail_record.text = "待结识"
		detail_record.add_theme_color_override("font_color", UI.MUTED)
		detail_sub.text = "%s · 常驻%s" % [grp, String(npc.get("facility_label", "营地"))]

	detail_stats_block.visible = false
	detail_mid_divider.visible = false
	detail_skill_box.visible = not masked
	detail_story_box.visible = not masked
	detail_sealed_label.visible = masked

	if not masked:
		detail_skill_name.text = "偏好 · " + String(npc.get("gift_name", "营地小物"))
		detail_skill_desc.text = String(npc.get("bio", ""))
		var habit := String(npc.get("habit", "")).strip_edges()
		detail_advice.visible = not habit.is_empty()
		detail_advice.text = "· " + habit if not habit.is_empty() else ""
		if blv >= 3:
			detail_story.text = String(npc.get("bond_note", ""))
		else:
			detail_story.text = "「情谊达 Lv.3 知交后解封深层手记。」"
	else:
		if not unlocked:
			detail_sealed_label.text = "本阵扩建至 Lv.%d 后现身于营地。" % int(npc.get("unlock_camp", 1))
		else:
			detail_sealed_label.text = "前往本阵「邻里」或轻点桌面小人寒暄后启封。"


func _update_grid_columns() -> void:
	if gallery_grid == null or gallery_scroll == null:
		return
	var drawer_open := is_detail_open()
	var fallback_w := (size.x - 72.0 - (DRAWER_WIDTH + 16.0 if drawer_open else 0.0))
	var available := maxf(320.0, gallery_scroll.size.x - 16.0 if gallery_scroll.size.x > 60.0 else fallback_w)
	var cols := 4 if drawer_open else 6
	if available < 540.0:
		cols = mini(cols, 3)
	gallery_grid.columns = cols
	if upcoming_grid != null:
		upcoming_grid.columns = cols
	var actual_w := floorf((available - float(cols - 1) * float(CARD_GAP)) / float(cols))
	var card_h := 148.0 if drawer_open else 156.0
	for card in cards.values():
		card.custom_minimum_size = Vector2(maxf(106.0, actual_w), card_h)


func _build_almanac_stamp_tile(spec: Dictionary, is_occasion: bool, got: bool) -> PanelContainer:
	# 减负后的岁时御朱印格：未遇只留印纹与淡名（去重「未遇 · 待录」），完整风物说明收进悬停提示
	var pid := String(spec.id)
	var pname := String(spec.name)
	var phint := String(spec.hint)
	var tile := PanelContainer.new()
	tile.name = ("OccasionStamp_" if is_occasion else "PhenomenonStamp_") + pid
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0, 106)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	var kind_tag := ""
	if is_occasion:
		kind_tag = " · 节庆" if String(spec.get("kind", "")) == "festival" else " · 事件"
	tile.tooltip_text = "%s%s（%s）\n%s" % [pname, kind_tag, "已录" if got else "未遇", phint]

	var tst := StyleBoxFlat.new()
	tst.bg_color = Color("f6eedc") if got else Color(0.89, 0.84, 0.75, 0.28)
	tst.set_corner_radius_all(3)
	tst.set_border_width_all(0)
	if got:
		tst.shadow_color = Color(0.16, 0.11, 0.06, 0.09)
		tst.shadow_size = 4
		tst.shadow_offset = Vector2(0, 1)
	tst.content_margin_left = 10
	tst.content_margin_right = 10
	tst.content_margin_top = 10
	tst.content_margin_bottom = 10
	tile.add_theme_stylebox_override("panel", tst)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var stamp := TextureRect.new()
	stamp.texture = AlmanacArt.occasion_stamp_texture(pid, got) if is_occasion else AlmanacArt.phenomenon_stamp_texture(pid, got)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.custom_minimum_size = Vector2(48, 48)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(stamp)

	var title := Label.new()
	title.text = pname
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(title, &"section" if got else &"caption")
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", UI.SEAL if got else Color("988b76"))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)

	if got:
		var sub := Label.new()
		sub.text = phint
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Typography.apply(sub, &"caption")
		sub.add_theme_font_size_override("font_size", 10)
		sub.add_theme_color_override("font_color", UI.MUTED)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(sub)
	return tile


func _build_almanac_term_tile(t_idx: int, spec: Dictionary, got: bool) -> PanelContainer:
	# 减负后的节气卡：四季岩彩珠 + 节气名 + 一行物候（习俗收进悬停提示，拒绝文字墙）
	var s_idx := clampi(t_idx / 6, 0, 3)
	var tname := String(spec.name)
	var phen := String(spec.get("phenology", spec.get("hint", "")))
	var custom := String(spec.get("custom", ""))
	var is_major := bool(spec.get("major", false))
	var tile := PanelContainer.new()
	tile.name = "SolarTerm_" + str(t_idx)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0, 56)
	tile.mouse_filter = Control.MOUSE_FILTER_PASS
	tile.tooltip_text = "%s · %s%s（%s）\n物候：%s%s" % [
		Calendar.SEASONS[s_idx], tname, " · 大节气" if is_major else "",
		"已历" if got else "未历", phen,
		("\n习俗：" + custom) if not custom.is_empty() else ""]

	var tst := StyleBoxFlat.new()
	tst.bg_color = Color("f6eedc") if got else Color(0.89, 0.84, 0.75, 0.28)
	tst.set_corner_radius_all(3)
	tst.set_border_width_all(0)
	if got:
		tst.shadow_color = Color(0.16, 0.11, 0.06, 0.08)
		tst.shadow_size = 3
		tst.shadow_offset = Vector2(0, 1)
	tst.content_margin_left = 10
	tst.content_margin_right = 10
	tst.content_margin_top = 8
	tst.content_margin_bottom = 8
	tile.add_theme_stylebox_override("panel", tst)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)

	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(7, 7)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_st := StyleBoxFlat.new()
	dot_st.bg_color = SEASON_BEAD_COLORS[s_idx] if got else Color(0.55, 0.49, 0.40, 0.34)
	dot_st.set_border_width_all(0)
	dot_st.set_corner_radius_all(4)
	dot.add_theme_stylebox_override("panel", dot_st)
	head.add_child(dot)

	var name_lbl := Label.new()
	name_lbl.text = tname
	Typography.apply(name_lbl, &"section" if got else &"caption")
	name_lbl.add_theme_font_size_override("font_size", 13)
	name_lbl.add_theme_color_override("font_color", SEASON_BEAD_COLORS[s_idx] if got else Color("8a7c66"))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(name_lbl)

	var season_lbl := Label.new()
	season_lbl.text = Calendar.SEASONS[s_idx].left(1)
	season_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	season_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Typography.apply(season_lbl, &"caption")
	season_lbl.add_theme_font_size_override("font_size", 10)
	season_lbl.add_theme_color_override("font_color", UI.FAINT)
	season_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(season_lbl)

	var phen_lbl := Label.new()
	phen_lbl.text = phen
	phen_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(phen_lbl, &"caption")
	phen_lbl.add_theme_font_size_override("font_size", 11)
	phen_lbl.add_theme_color_override("font_color", UI.MUTED if got else Color("a69984"))
	phen_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(phen_lbl)
	return tile


func _refresh_almanac_view(reset_scroll := false) -> void:
	if almanac_view == null:
		return
	var query := search.text.strip_edges().to_lower() if search != null else ""
	var seen_ph: Array = climate_chronicle.get("phenomena", [])
	var seen_occ: Array = climate_chronicle.get("occasions", [])
	var seen_tm: Array = climate_chronicle.get("terms", [])

	var show_ph := active_lineage == "" or active_lineage == "phenomena"
	var show_occ := active_lineage == "" or active_lineage == "occasions"
	var show_tm := active_lineage == "terms" or (active_lineage == "" and not query.is_empty())

	for grid in [almanac_phenomena_grid, almanac_occasions_grid, almanac_terms_grid]:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()

	var ph_count := 0
	if show_ph:
		for spec: Dictionary in Calendar.PHENOMENA_CATALOG:
			var pid := String(spec.id)
			var got := seen_ph.has(pid)
			if only_missing and got:
				continue
			if not query.is_empty():
				var hay := (String(spec.name) + " " + String(spec.hint) + " " + pid).to_lower()
				if not hay.contains(query):
					continue
			almanac_phenomena_grid.add_child(_build_almanac_stamp_tile(spec, false, got))
			ph_count += 1
	almanac_phenomena_header.text = "天象风物  %d/%d" % [seen_ph.size(), Calendar.PHENOMENA_CATALOG.size()]
	almanac_phenomena_section.visible = ph_count > 0

	var occ_count := 0
	if show_occ:
		for spec: Dictionary in Calendar.OCCASIONS_CATALOG:
			var oid := String(spec.id)
			var got := seen_occ.has(oid)
			if only_missing and got:
				continue
			if not query.is_empty():
				var kind_cn := "节庆 节日" if String(spec.get("kind", "")) == "festival" else "事件 特殊"
				var hay := (String(spec.name) + " " + String(spec.hint) + " " + kind_cn + " " + oid).to_lower()
				if not hay.contains(query):
					continue
			almanac_occasions_grid.add_child(_build_almanac_stamp_tile(spec, true, got))
			occ_count += 1
	almanac_occasions_header.text = "岁时节庆  %d/%d" % [seen_occ.size(), Calendar.OCCASIONS_CATALOG.size()]
	almanac_occasions_section.visible = occ_count > 0

	var tm_count := 0
	if show_tm:
		for t_i in Calendar.SOLAR_TERMS.size():
			var spec: Dictionary = Calendar.SOLAR_TERMS[t_i]
			var tn := String(spec.name)
			var got := seen_tm.has(tn)
			if only_missing and got:
				continue
			if not query.is_empty():
				var s_name := String(Calendar.SEASONS[clampi(t_i / 6, 0, 3)])
				var hay := (tn + " " + s_name + " " + String(spec.get("phenology", "")) + " " + String(spec.get("custom", "")) + " " + String(spec.get("hint", ""))).to_lower()
				if not hay.contains(query):
					continue
			almanac_terms_grid.add_child(_build_almanac_term_tile(t_i, spec, got))
			tm_count += 1
	almanac_terms_header.text = "二十四节气  %d/24" % seen_tm.size()
	almanac_terms_section.visible = tm_count > 0

	almanac_empty_box.visible = (ph_count + occ_count + tm_count) == 0

	var tip_lines: Array[String] = ["二十四节气（%d / 24 · 点击展开）" % seen_tm.size()]
	for s_i in 4:
		var seg_names: Array[String] = []
		for t_i in range(s_i * 6, s_i * 6 + 6):
			var tn := String(Calendar.SOLAR_TERMS[t_i].name)
			seg_names.append(("●" if seen_tm.has(tn) else "○") + tn)
		tip_lines.append("%s：%s" % [Calendar.SEASONS[s_i], " ".join(seg_names)])
	almanac_terms_track.tooltip_text = "\n".join(tip_lines)
	almanac_terms_track.queue_redraw()
	if reset_scroll and almanac_scroll != null:
		almanac_scroll.scroll_vertical = 0


func _draw_almanac_terms_track() -> void:
	if almanac_terms_track == null:
		return
	var s := almanac_terms_track.size
	if s.x < 120.0:
		return
	var seen_tm: Array = climate_chronicle.get("terms", [])
	var font: Font = Typography.CAPTION
	var fsize := 11
	var y_mid := s.y * 0.5
	var baseline := y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	var head_txt := "节气 %d/24" % seen_tm.size()
	almanac_terms_track.draw_string(font, Vector2(4.0, baseline), head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, UI.MUTED)
	var start_x := font.get_string_size(head_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 22.0
	var tail_txt := "收起 ▴" if active_lineage == "terms" else "二十四节气 →"
	var tail_w := font.get_string_size(tail_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	almanac_terms_track.draw_string(font, Vector2(s.x - tail_w - 4.0, baseline), tail_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, UI.SEAL if active_lineage == "terms" else UI.MUTED)
	var avail_w := maxf(160.0, s.x - start_x - tail_w - 28.0)
	var group_gap := 14.0
	var bead_pitch := minf(22.0, (avail_w - group_gap * 3.0) / 24.0)
	var cursor := start_x
	for s_i in 4:
		var col: Color = SEASON_BEAD_COLORS[s_i]
		for k in 6:
			var t_idx := s_i * 6 + k
			var tn := String(Calendar.SOLAR_TERMS[t_idx].name)
			var got := seen_tm.has(tn)
			var cx := cursor + bead_pitch * 0.5
			if got:
				almanac_terms_track.draw_circle(Vector2(cx, y_mid), 3.8, col, true, -1, true)
				almanac_terms_track.draw_circle(Vector2(cx - 1.0, y_mid - 1.0), 1.2, Color(1.0, 0.96, 0.88, 0.50), true, -1, true)
			else:
				almanac_terms_track.draw_circle(Vector2(cx, y_mid), 2.3, Color(0.55, 0.49, 0.40, 0.30), true, -1, true)
			cursor += bead_pitch
		if s_i < 3:
			var sx := cursor + group_gap * 0.5
			almanac_terms_track.draw_line(Vector2(sx, y_mid - 4.0), Vector2(sx, y_mid + 4.0), Color(0.45, 0.38, 0.28, 0.20), 1.0)
			cursor += group_gap
