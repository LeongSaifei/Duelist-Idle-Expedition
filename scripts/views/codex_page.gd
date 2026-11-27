extends Control
## 异闻图鉴 5.0：「案上摊开的和装线装《异闻博物帖》」
## 深胡桃木书案 + 多层书页切口叠厚 + 中缝装订折影与垂落朱丝书签带 + 右缘织锦露耳分卷签 +
## 常驻对开「左目右鉴」（墨拓 / 淡彩 / 浮世绘泥金三阶工艺 + 高精 28×36 邻里精灵 + 平衡页底落款）
## + 岁时卷左右对开「御朱印折本」（委托 codex_book_chrome.gd 与 codex_almanac_spread.gd 协作渲染）。

signal entry_read_requested(volume: String, visual_id: String)
signal roster_inspect_requested(member_id: String)
signal neighbor_visit_requested(npc_id: String)
signal expedition_stage_requested(stage_id: String)
signal bag_requested(item_id: String)
signal shop_requested(tab: String)
signal forge_requested(station: String)
signal expedition_requested()
signal almanac_requested()
signal return_requested(page_key: String)
signal sound_requested(kind: String)

const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const Library = preload("res://scripts/views/character_library.gd")
const CodexCard = preload("res://scripts/views/codex_card.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const BookChrome = preload("res://scripts/views/codex_book_chrome.gd")
const AlmanacSpread = preload("res://scripts/views/codex_almanac_spread.gd")
const AlmanacCatalog = preload("res://scripts/models/codex_almanac_catalog.gd")
const RegionsSpread = preload("res://scripts/views/codex_regions_spread.gd")
const ItemsSpread = preload("res://scripts/views/codex_items_spread.gd")
const ItemCatalog = preload("res://scripts/models/codex_item_catalog.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp_npc_portrait.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const FIGURE_DEPTH_SHADER = preload("res://assets/ui/shaders/codex_figure_depth.gdshader")

const STAT_LABELS := {"hp": "生命", "damage": "攻击", "attack_interval": "间隔", "range": "射程"}
const CLASS_NAMES := {"tank": "重卫", "warrior": "战士", "archer": "射手", "mage": "术士"}
const RETURN_LABELS := {"expedition": "返回远征", "roster": "返回居所", "almanac": "返回历书", "camp": "返回邻里", "camp_neighbors": "返回邻里", "regions": "返回地志", "bag": "返回行囊", "shop": "返回万屋", "forge": "返回锻坊"}
const VOLUME_CYCLE := CodexContract.VALID_VOLUMES
const VOLUME_TABS := [
	{"id": CodexContract.VOLUME_MONSTERS, "label": "魔\n物", "title": "魔物卷", "tip": "魔物卷 · 远征魔物与区域首领", "bg": Color("654c39")},
	{"id": CodexContract.VOLUME_HUMANS, "label": "人\n物", "title": "人物卷", "tip": "人物卷 · 旅团成员与更多人物", "bg": Color("4e5a63")},
	{"id": CodexContract.VOLUME_NEIGHBORS, "label": "邻\n里", "title": "邻里卷", "tip": "邻里卷 · 营地居民与小动物", "bg": Color("5b614b")},
	{"id": CodexContract.VOLUME_ITEMS, "label": "器\n物", "title": "器物卷", "tip": "器物卷 · 资材、补给、礼盒、珍玩与兵装", "bg": Color("7a5b3b")},
	{"id": CodexContract.VOLUME_REGIONS, "label": "地\n志", "title": "地志卷", "tip": "地志卷 · 十大远征地区风貌与关卡", "bg": Color("3f5e5c")},
	{"id": CodexContract.VOLUME_ALMANAC, "label": "岁\n时", "title": "岁时卷", "tip": "岁时卷 · 天象、季候天气、二十四节气与节庆", "bg": Color("72493d")},
]

# 1120 × 700 固定画布上的精算书册物理几何
const BOOK_LEFT := 38.0
const BOOK_TOP := 24.0
const BOOK_RIGHT_MARGIN := 92.0
const BOOK_BOTTOM_MARGIN := 38.0
const SPINE_RATIO := 0.486
const PAGE_PAD_OUTER := 22.0
const PAGE_PAD_GUTTER := 24.0
const PAGE_PAD_TOP := 18.0
const PAGE_PAD_BOTTOM := 18.0
const CARD_GAP_H := 10
const CARD_GAP_V := 12
const MAX_ACTION_CHIPS := 3
const WHEEL_FLIP_COOLDOWN_MS := 220

var library := Library.new(true)
var almanac: Dictionary = {}
var presentation: Dictionary = {}
var codex_data: Dictionary = {}
var climate_chronicle: Dictionary = {"phenomena": [], "occasions": [], "terms": []}
var visual_members: Dictionary = {}
var playable_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}
var upcoming_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}
var volume_order: Dictionary = {"monsters": [], "humans": [], "neighbors": []}

var active_volume := CodexContract.VOLUME_MONSTERS
var active_lineage := ""
var rumors_expanded := false
var active_detail_id := ""
var return_origin := ""
var motion_enabled := true
var paused := false
var daylight := Vector3.ZERO
var _active_action := "idle"
var _stage_cycle_actions: Array[String] = []
var _stage_cycle_cursor := 0
var _detail_seal_text := ""
var _detail_seal_bg := Color("9e4232")
var _detail_seal_fg := Color("fbf3df")
var _detail_seal_gold := false
var _curl_prev_hover := false
var _curl_next_hover := false
var _curl_prev_t := 0.0
var _curl_next_t := 0.0
var _curl_prev_tween: Tween
var _curl_next_tween: Tween
var _turn_progress := 1.0
var _turn_dir := 1
var _turn_tween: Tween
var _ribbon_angle := 0.0
var _ribbon_vel := 0.0
var _seal_ripple := 0.0
var _seal_ripple_tween: Tween
var _brush_progress := 1.0
var _brush_tween: Tween
var _spread_tween: Tween
var _demo_one_shot := false
var _page_tween: Tween
var _seal_tween: Tween
var _tab_tweens: Dictionary = {}
var _bond_beads_level := 0
var _last_wheel_flip_ms := -1000

# 书册物理容器与外露书签
var book_overlay: Control
var tabs_rail: Control
var volume_buttons: Dictionary = {}
var volume_dots: Dictionary = {}

# 常驻双页区域
var spread_host: Control
var left_page_host: Control
var right_page_host: Control

# 左页目录控件
var origin_back_btn: Button
var unread_jump_btn: Button
var volume_title_label: Label
var tally_label: Label
var lineage_bar: HFlowContainer
var lineage_buttons: Dictionary = {}
var gallery_scroll: ScrollContainer
var gallery_grid: GridContainer
var upcoming_section: VBoxContainer
var upcoming_toggle_btn: Button
var upcoming_grid: GridContainer
var empty_box: VBoxContainer
var empty_reset: Button
var cards: Dictionary = {}

# 右页考据画页控件（沿用 detail_drawer 等公开命名以兼容跨模块调用与测试）
var detail_drawer: Control
var detail_scroll: ScrollContainer
var detail_serial: Label
var detail_prev_btn: Button
var detail_page_label: Label
var detail_next_btn: Button
var stage_frame: Control
var habitat_stage: Control
var stage_actor: Control
var stage_npc_portrait: Control
var stage_mount_overlay: Control
var action_bar: HBoxContainer
var action_chips_box: HBoxContainer
var action_chips: Dictionary = {}
var detail_name: Label
var detail_seal_badge: Control
var detail_record: Label
var detail_sub: Label
var detail_roster_btn: Button
var detail_visit_btn: Button
var detail_stats_block: VBoxContainer
var detail_stats_grid: GridContainer
var detail_stat_values: Dictionary = {}
var detail_mid_divider: Control
var detail_skill_box: VBoxContainer
var detail_skill_name: Label
var detail_skill_desc: Label
var detail_advice: Label
var detail_story_box: HBoxContainer
var detail_story: Label
var detail_sealed_label: Label
var detail_colophon_box: VBoxContainer
var detail_colophon_row: HFlowContainer
var detail_bond_beads: Control
var stage_shadow_layer: Control
var _stage_depth_mat: ShaderMaterial
var _stage_shadow_tier := "collected"
var _stage_hovered := false
var _hover_bond_idx := -1
var _bond_bead_rects: Array[Rect2] = []
var _rendered_detail_key := ""

# 岁时卷专属左右对开「纯净四目观天岁时图录」（Codex 8.0，委托 AlmanacSpread 管理）
var almanac_spread: AlmanacSpread
var almanac_view: Control
var almanac_left_page: Control
var almanac_right_page: Control
var almanac_back_btn: Button
var almanac_phenomena_grid: GridContainer

# 地志卷专属左右对开「十大远征地域名所图会」
var regions_spread: RegionsSpread

# 器物卷专属左右对开「百物器用图录」
var items_spread: ItemsSpread

# 页角翻页热区
var curl_prev_btn: Button
var curl_next_btn: Button


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	_load_catalogs()


func _ready() -> void:
	_build_ui()
	_layout_book(false)
	_select_volume("monsters", false, false)
	visibility_changed.connect(_on_visibility_changed)
	resized.connect(_on_resized)
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if not motion_enabled or not is_visible_in_tree():
		_ribbon_angle = 0.0
		_ribbon_vel = 0.0
		set_process(false)
		queue_redraw()
		return
	var dt := minf(delta, 0.05)
	var accel := -76.0 * _ribbon_angle - 7.4 * _ribbon_vel
	_ribbon_vel += accel * dt
	_ribbon_angle = clampf(_ribbon_angle + _ribbon_vel * dt, -0.062, 0.062)
	queue_redraw()
	if absf(_ribbon_angle) < 0.0008 and absf(_ribbon_vel) < 0.002:
		_ribbon_angle = 0.0
		_ribbon_vel = 0.0
		set_process(false)


func _nudge_ribbon(impulse: float) -> void:
	if not motion_enabled or not is_visible_in_tree():
		return
	_ribbon_vel = clampf(_ribbon_vel + impulse, -0.72, 0.72)
	set_process(true)


func play_book_open() -> void:
	sound_requested.emit("book_open")
	_nudge_ribbon(0.36)
	if not motion_enabled or not is_visible_in_tree() or spread_host == null:
		return
	if _spread_tween != null:
		_spread_tween.kill()
	spread_host.modulate.a = 0.72
	_spread_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spread_tween.tween_property(spread_host, "modulate:a", 1.0, 0.18)


func _book_rect() -> Rect2:
	var w := maxf(640.0, size.x)
	var h := maxf(440.0, size.y)
	return Rect2(BOOK_LEFT, BOOK_TOP, w - BOOK_LEFT - BOOK_RIGHT_MARGIN, h - BOOK_TOP - BOOK_BOTTOM_MARGIN)


func _spine_x() -> float:
	var b := _book_rect()
	return floorf(b.position.x + b.size.x * SPINE_RATIO)


func _left_page_rect() -> Rect2:
	var b := _book_rect()
	var sx := _spine_x()
	return Rect2(
		b.position.x + PAGE_PAD_OUTER,
		b.position.y + PAGE_PAD_TOP,
		sx - b.position.x - PAGE_PAD_OUTER - PAGE_PAD_GUTTER,
		b.size.y - PAGE_PAD_TOP - PAGE_PAD_BOTTOM
	)


func _right_page_rect() -> Rect2:
	var b := _book_rect()
	var sx := _spine_x()
	return Rect2(
		sx + PAGE_PAD_GUTTER,
		b.position.y + PAGE_PAD_TOP,
		b.end.x - sx - PAGE_PAD_GUTTER - PAGE_PAD_OUTER,
		b.size.y - PAGE_PAD_TOP - PAGE_PAD_BOTTOM
	)


func _draw() -> void:
	BookChrome.draw_desk_and_book(self, size, _book_rect(), _spine_x(), daylight, _ribbon_angle)


func _draw_book_overlay() -> void:
	if book_overlay == null or size.x < 120.0:
		return
	var show_chop := active_volume != CodexContract.VOLUME_ALMANAC
	var show_curls := (active_volume == CodexContract.VOLUME_ALMANAC) or (active_volume == CodexContract.VOLUME_REGIONS) or (active_volume == CodexContract.VOLUME_ITEMS) or (show_chop and _current_order().size() > 1)
	BookChrome.draw_book_overlay(
		book_overlay, _book_rect(), _spine_x(),
		show_chop, show_curls, _turn_progress, _turn_dir, _curl_prev_t, _curl_next_t)


func _load_catalogs() -> void:
	var text := FileAccess.get_file_as_string("res://data/character_almanac.json")
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		almanac = parsed
	for hero in Codex.Data.HEROES:
		visual_members[String(hero.visual_id)] = String(hero.id)

	var m_play := Codex.playable_monster_ids()
	var m_up: Array[String] = []
	for role in library.roles("Monsters"):
		var id := String(role.id)
		if not m_play.has(id):
			m_up.append(id)
	m_up.sort()
	playable_order["monsters"] = m_play
	upcoming_order["monsters"] = m_up
	volume_order["monsters"] = m_play + m_up

	var h_play := Codex.playable_human_ids()
	var h_up: Array[String] = []
	for role in library.roles("Humans"):
		var id := String(role.id)
		if not h_play.has(id):
			h_up.append(id)
	h_up.sort()
	playable_order["humans"] = h_play
	upcoming_order["humans"] = h_up
	volume_order["humans"] = h_play + h_up

	var n_play := CampNpcs.all_ids()
	playable_order["neighbors"] = n_play
	upcoming_order["neighbors"] = []
	volume_order["neighbors"] = n_play


func _focus_ring(radius := 2) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = Color.TRANSPARENT
	f.border_color = UI.SEAL
	f.set_border_width_all(2)
	f.set_corner_radius_all(radius)
	return f


func _hairline(color := Color(0.42, 0.34, 0.24, 0.16)) -> ColorRect:
	var line := ColorRect.new()
	line.color = color
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _apply_ink_tab_skin(btn: Button, compact := false, brush_mark := false) -> void:
	var pad_x := 6.0 if compact else 8.0
	var pad_y := 3.0 if compact else 4.0
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	normal.set_border_width_all(0)
	normal.set_corner_radius_all(2)
	normal.content_margin_left = pad_x
	normal.content_margin_right = pad_x
	normal.content_margin_top = pad_y
	normal.content_margin_bottom = pad_y + (3.0 if brush_mark else 1.0)

	var hover := normal.duplicate()
	hover.bg_color = Color(0.46, 0.36, 0.24, 0.13)
	hover.border_width_bottom = 1
	hover.border_color = Color(0.56, 0.40, 0.24, 0.36)

	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.0, 0.0, 0.0, 0.0)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("hover_pressed", pressed)
	btn.add_theme_stylebox_override("disabled", normal)
	btn.add_theme_stylebox_override("focus", _focus_ring(2))
	btn.add_theme_color_override("font_color", UI.MUTED)
	btn.add_theme_color_override("font_disabled_color", UI.FAINT)
	btn.add_theme_color_override("font_hover_color", UI.INK)
	btn.add_theme_color_override("font_pressed_color", UI.SEAL)
	btn.add_theme_color_override("font_hover_pressed_color", UI.SEAL)
	if brush_mark:
		btn.draw.connect(_draw_brush_mark.bind(btn))


func _draw_brush_mark(btn: Button) -> void:
	if not btn.button_pressed:
		return
	var s := btn.size
	if s.x < 12.0 or s.y < 10.0:
		return
	# 手绘朱笔晕染与自左向右「一笔撇出」起收锋细笔
	var p := clampf(_brush_progress, 0.15, 1.0)
	var cx := s.x * 0.5
	var y_base := s.y - 2.5
	var hw := minf(15.0, s.x * 0.32)
	var x0 := cx - hw
	var x1 := lerpf(x0 + 4.0, cx + hw, p)
	var span := x1 - x0
	btn.draw_circle(Vector2(cx, s.y * 0.46), minf(s.x, s.y) * 0.42, Color("9e4232", 0.055 * p))
	var brush := PackedVector2Array([
		Vector2(x0, y_base + 0.3),
		Vector2(x0 + span * 0.32, y_base - 1.1),
		Vector2(x0 + span * 0.72, y_base - 0.9),
		Vector2(x1, y_base - 0.1),
		Vector2(x0 + span * 0.70, y_base + 1.1),
		Vector2(x0 + span * 0.30, y_base + 1.0),
	])
	btn.draw_colored_polygon(brush, Color("9e4232", 0.82))


func _animate_brush_stroke(target_btn: Button) -> void:
	if _brush_tween != null:
		_brush_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		_brush_progress = 1.0
		if target_btn != null and is_instance_valid(target_btn):
			target_btn.queue_redraw()
		return
	_brush_progress = 0.08
	var target_ref: WeakRef = weakref(target_btn)
	_brush_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_brush_tween.tween_method(func(v: float):
		_brush_progress = v
		var btn_obj: Variant = target_ref.get_ref()
		if btn_obj is Control and is_instance_valid(btn_obj):
			(btn_obj as Control).queue_redraw(), 0.08, 1.0, 0.14)


func _apply_return_ribbon_skin(btn: Button) -> void:
	# 拟物「朱丝和纸回程折签」：左缘朱砂丝带折边 + 宣纸细光影，零现代圆角胶囊按钮感
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("efe3cc")
	normal.set_border_width_all(0)
	normal.set_corner_radius_all(1)
	normal.shadow_color = Color(0.18, 0.13, 0.08, 0.12)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 1)
	normal.content_margin_left = 11.0
	normal.content_margin_right = 9.0
	normal.content_margin_top = 3.0
	normal.content_margin_bottom = 3.0

	var hover := normal.duplicate()
	hover.bg_color = Color("f6ebd6")

	var pressed := normal.duplicate()
	pressed.bg_color = Color("e5d5b9")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", _focus_ring(2))
	btn.add_theme_color_override("font_color", Color("6d2c20"))
	btn.add_theme_color_override("font_hover_color", UI.SEAL)
	btn.add_theme_color_override("font_pressed_color", Color("6d2c20"))
	btn.draw.connect(func():
		var s := btn.size
		if s.x < 12.0 or s.y < 10.0:
			return
		btn.draw_rect(Rect2(0.0, 0.0, 3.5, s.y), UI.SEAL)
		btn.draw_rect(Rect2(3.5, 0.0, 1.0, s.y), Color(0.20, 0.12, 0.08, 0.14))
		btn.draw_rect(Rect2(4.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.72)))


func _apply_bookmark_tab_skin(btn: Button, base_bg: Color) -> void:
	# 右缘织锦露耳书签：常态为织锦色阶，选中态为连体和纸白签（四边均零外描边，通过绘制呈现右沿朱丝织边）
	var normal := StyleBoxFlat.new()
	normal.bg_color = base_bg
	normal.set_border_width_all(0)
	normal.corner_radius_top_right = 5
	normal.corner_radius_bottom_right = 5
	normal.shadow_color = Color(0.05, 0.03, 0.01, 0.28)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(2, 2)
	normal.content_margin_left = 8.0
	normal.content_margin_right = 10.0
	normal.content_margin_top = 10.0
	normal.content_margin_bottom = 10.0

	var hover := normal.duplicate()
	hover.bg_color = base_bg.lightened(0.10)

	var active := StyleBoxFlat.new()
	active.bg_color = Color("f4eddc")
	active.set_border_width_all(0)
	active.corner_radius_top_right = 5
	active.corner_radius_bottom_right = 5
	active.shadow_color = Color(0.05, 0.03, 0.01, 0.22)
	active.shadow_size = 3
	active.shadow_offset = Vector2(3, 2)
	active.content_margin_left = 10.0
	active.content_margin_right = 12.0
	active.content_margin_top = 10.0
	active.content_margin_bottom = 10.0

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", active)
	btn.add_theme_stylebox_override("hover_pressed", active)
	btn.add_theme_stylebox_override("focus", _focus_ring(3))
	btn.add_theme_color_override("font_color", Color("e7dac3"))
	btn.add_theme_color_override("font_hover_color", Color("fbf3df"))
	btn.add_theme_color_override("font_pressed_color", UI.INK)
	btn.add_theme_color_override("font_hover_pressed_color", UI.INK)


func _build_ui() -> void:
	# ── 1. 右缘织锦露耳书签栏（彻底替代顶栏浏览器标签！） ──
	tabs_rail = Control.new()
	tabs_rail.name = "BookmarkTabsRail"
	tabs_rail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tabs_rail)

	for spec in VOLUME_TABS:
		var vid := String(spec.id)
		var btn := Button.new()
		btn.name = "VolumeTab_" + vid
		btn.text = String(spec.label)
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = String(spec.tip)
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(btn, &"section")
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_constant_override("line_spacing", 2)
		_apply_bookmark_tab_skin(btn, spec.bg)
		btn.draw.connect(_draw_bookmark_craft.bind(btn, vid))
		btn.mouse_entered.connect(_animate_bookmark_hover.bind(vid, true))
		btn.mouse_exited.connect(_animate_bookmark_hover.bind(vid, false))
		btn.pressed.connect(func():
			if vid != active_volume:
				sound_requested.emit("volume_turn")
				_select_volume(vid, true, true))
		tabs_rail.add_child(btn)
		volume_buttons[vid] = btn

		var dot := Panel.new()
		dot.name = "UnreadDot"
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var dot_style := StyleBoxFlat.new()
		dot_style.bg_color = UI.SEAL
		dot_style.set_border_width_all(0)
		dot_style.set_corner_radius_all(4)
		dot.add_theme_stylebox_override("panel", dot_style)
		dot.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -12
		dot.offset_top = 7
		dot.offset_right = -6
		dot.offset_bottom = 13
		dot.hide()
		btn.add_child(dot)
		volume_dots[vid] = dot

	# ── 2. 摊开书页内容承载层（左页 + 右页） ──
	spread_host = Control.new()
	spread_host.name = "CodexSpreadHost"
	spread_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spread_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(spread_host)

	left_page_host = Control.new()
	left_page_host.name = "LeftDirectoryPage"
	left_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread_host.add_child(left_page_host)

	right_page_host = Control.new()
	right_page_host.name = "RightMonographPage"
	right_page_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spread_host.add_child(right_page_host)

	_build_left_directory()
	_build_right_monograph()
	_build_almanac_goshuincho()
	_build_regions_spread()
	_build_items_spread()

	# ── 3. 顶层物理光影叠加层（中缝书脊折影、线装丝痕、博物小印、页角折痕） ──
	book_overlay = Control.new()
	book_overlay.name = "BookPhysicalOverlay"
	book_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	book_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	book_overlay.draw.connect(_draw_book_overlay)
	add_child(book_overlay)

	# ── 4. 左右页底翻页折角隐形点击热区 ──
	curl_prev_btn = Button.new()
	curl_prev_btn.name = "PrevPageCurl"
	curl_prev_btn.flat = true
	curl_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	curl_prev_btn.tooltip_text = "翻至上一条 · ←"
	for st in ["normal", "hover", "pressed", "focus"]:
		curl_prev_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	curl_prev_btn.mouse_entered.connect(func():
		_curl_prev_hover = true
		_animate_curl(false, 1.0))
	curl_prev_btn.mouse_exited.connect(func():
		_curl_prev_hover = false
		_animate_curl(false, 0.0))
	curl_prev_btn.pressed.connect(func():
		_kick_curl(false)
		_step_detail(-1))
	add_child(curl_prev_btn)

	curl_next_btn = Button.new()
	curl_next_btn.name = "NextPageCurl"
	curl_next_btn.flat = true
	curl_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	curl_next_btn.tooltip_text = "翻至下一条 · →"
	for st in ["normal", "hover", "pressed", "focus"]:
		curl_next_btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	curl_next_btn.mouse_entered.connect(func():
		_curl_next_hover = true
		_animate_curl(true, 1.0))
	curl_next_btn.mouse_exited.connect(func():
		_curl_next_hover = false
		_animate_curl(true, 0.0))
	curl_next_btn.pressed.connect(func():
		_kick_curl(true)
		_step_detail(1))
	add_child(curl_next_btn)


func _animate_curl(is_next: bool, target: float) -> void:
	if is_next:
		if _curl_next_tween != null:
			_curl_next_tween.kill()
		if not motion_enabled or not is_visible_in_tree():
			_curl_next_t = target
			if book_overlay != null:
				book_overlay.queue_redraw()
			return
		_curl_next_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_curl_next_tween.tween_method(func(v: float):
			_curl_next_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), _curl_next_t, target, 0.16)
	else:
		if _curl_prev_tween != null:
			_curl_prev_tween.kill()
		if not motion_enabled or not is_visible_in_tree():
			_curl_prev_t = target
			if book_overlay != null:
				book_overlay.queue_redraw()
			return
		_curl_prev_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_curl_prev_tween.tween_method(func(v: float):
			_curl_prev_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), _curl_prev_t, target, 0.16)


func _kick_curl(is_next: bool) -> void:
	if not motion_enabled or not is_visible_in_tree():
		return
	var rest := (1.0 if _curl_next_hover else 0.0) if is_next else (1.0 if _curl_prev_hover else 0.0)
	if is_next:
		if _curl_next_tween != null:
			_curl_next_tween.kill()
		_curl_next_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_curl_next_tween.tween_method(func(v: float):
			_curl_next_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), _curl_next_t, 1.38, 0.07)
		_curl_next_tween.tween_method(func(v: float):
			_curl_next_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), 1.38, rest, 0.16)
	else:
		if _curl_prev_tween != null:
			_curl_prev_tween.kill()
		_curl_prev_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_curl_prev_tween.tween_method(func(v: float):
			_curl_prev_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), _curl_prev_t, 1.38, 0.07)
		_curl_prev_tween.tween_method(func(v: float):
			_curl_prev_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), 1.38, rest, 0.16)


func _draw_bookmark_craft(btn: Button, vid: String) -> void:
	var s := btn.size
	if s.x < 10.0 or s.y < 10.0:
		return
	var is_active := (vid == active_volume)
	if is_active:
		# 激活态：与右页无缝连体 + 右沿 3px 雅致朱砂织带边 + 顶部受光
		btn.draw_rect(Rect2(0.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))
		btn.draw_rect(Rect2(s.x - 4.0, 4.0, 3.0, s.y - 8.0), UI.SEAL)
		btn.draw_rect(Rect2(0.0, s.y - 1.5, s.x - 4.0, 1.5), Color(0.24, 0.18, 0.12, 0.12))
	else:
		# 非激活态：左缘书页切口暗影 + 极轻金线织边
		btn.draw_rect(Rect2(0.0, 0.0, 5.0, s.y), Color(0.08, 0.05, 0.02, 0.26))
		btn.draw_rect(Rect2(s.x - 5.0, 8.0, 1.0, s.y - 16.0), Color("e2c996", 0.28))


func _animate_bookmark_hover(vid: String, hovered: bool) -> void:
	if not volume_buttons.has(vid):
		return
	var btn: Button = volume_buttons[vid]
	var b := _book_rect()
	var is_active := (vid == active_volume)
	var base_x := b.end.x - 6.0 if is_active else b.end.x + 6.0
	var target_x := base_x + (4.0 if (hovered and not is_active) else 0.0)
	if _tab_tweens.has(vid) and _tab_tweens[vid] != null:
		(_tab_tweens[vid] as Tween).kill()
	if motion_enabled and is_visible_in_tree():
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "position:x", target_x, 0.14)
		_tab_tweens[vid] = tw
	else:
		btn.position.x = target_x


func _build_left_directory() -> void:
	var root := VBoxContainer.new()
	root.name = "LeftDirectoryRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 6)
	left_page_host.add_child(root)

	# 眉行：古籍朱砂竖引 + 卷名 + 轻墨计数 + 回程朱丝折签（按需）；彻底移除啰嗦的放大镜与「未录」开关
	var top_row := HBoxContainer.new()
	top_row.name = "DirectoryHeader"
	top_row.add_theme_constant_override("separation", 8)
	root.add_child(top_row)

	var title_bar := ColorRect.new()
	title_bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.78)
	title_bar.custom_minimum_size = Vector2(2.5, 16)
	title_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(title_bar)

	volume_title_label = Label.new()
	volume_title_label.name = "VolumeTitle"
	volume_title_label.text = "魔物卷"
	Typography.apply(volume_title_label, &"heading")
	volume_title_label.add_theme_font_size_override("font_size", 18)
	volume_title_label.add_theme_color_override("font_color", UI.INK)
	top_row.add_child(volume_title_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(sp)

	tally_label = Label.new()
	tally_label.name = "CollectionCount"
	tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(tally_label, &"caption")
	tally_label.add_theme_font_size_override("font_size", 12)
	tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	top_row.add_child(tally_label)

	# 仅在存在未读条目时静默浮现的「未读 →」朱墨速跳签
	unread_jump_btn = Button.new()
	unread_jump_btn.name = "JumpUnread"
	unread_jump_btn.text = "未读 →"
	unread_jump_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	unread_jump_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	unread_jump_btn.tooltip_text = "前往下一条未读的新收录条目"
	Typography.apply(unread_jump_btn, &"section")
	unread_jump_btn.add_theme_font_size_override("font_size", 11)
	_apply_ink_tab_skin(unread_jump_btn, true)
	unread_jump_btn.add_theme_color_override("font_color", UI.SEAL)
	unread_jump_btn.add_theme_color_override("font_hover_color", Color("7d2d20"))
	unread_jump_btn.pressed.connect(_jump_to_next_unread)
	unread_jump_btn.hide()
	top_row.add_child(unread_jump_btn)

	origin_back_btn = Button.new()
	origin_back_btn.name = "ReturnToOrigin"
	origin_back_btn.text = "返回远征"
	origin_back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	origin_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(origin_back_btn, &"section")
	origin_back_btn.add_theme_font_size_override("font_size", 11)
	_apply_return_ribbon_skin(origin_back_btn)
	origin_back_btn.pressed.connect(_return_to_origin)
	origin_back_btn.hide()
	top_row.add_child(origin_back_btn)

	# 系谱筛行（纯古籍墨字 + 朱笔收锋短横，无网页方框）
	lineage_bar = HFlowContainer.new()
	lineage_bar.name = "LineageBar"
	lineage_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lineage_bar.add_theme_constant_override("h_separation", 6)
	lineage_bar.add_theme_constant_override("v_separation", 2)
	root.add_child(lineage_bar)

	root.add_child(_hairline())

	# 左页 3 列标本贴画墙
	gallery_scroll = OverlayScroll.new()
	gallery_scroll.name = "GalleryScroll"
	gallery_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gallery_scroll.follow_focus = true
	root.add_child(gallery_scroll)

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	margin.add_theme_constant_override("margin_left", 2)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 12)
	gallery_scroll.add_child(margin)

	var scroll_body := VBoxContainer.new()
	scroll_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_body.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_body.add_theme_constant_override("separation", 14)
	margin.add_child(scroll_body)

	gallery_grid = GridContainer.new()
	gallery_grid.name = "GalleryGrid"
	gallery_grid.columns = 3
	gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	gallery_grid.add_theme_constant_override("h_separation", CARD_GAP_H)
	gallery_grid.add_theme_constant_override("v_separation", CARD_GAP_V)
	scroll_body.add_child(gallery_grid)

	upcoming_section = VBoxContainer.new()
	upcoming_section.name = "UpcomingSection"
	upcoming_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upcoming_section.mouse_filter = Control.MOUSE_FILTER_PASS
	upcoming_section.add_theme_constant_override("separation", 10)
	scroll_body.add_child(upcoming_section)

	var seal_row := HBoxContainer.new()
	seal_row.add_theme_constant_override("separation", 10)
	upcoming_section.add_child(seal_row)
	seal_row.add_child(_hairline())

	upcoming_toggle_btn = Button.new()
	upcoming_toggle_btn.name = "UpcomingToggle"
	upcoming_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	upcoming_toggle_btn.tooltip_text = "展开或收起尚未登场的条目"
	Typography.apply(upcoming_toggle_btn, &"caption")
	_apply_ink_tab_skin(upcoming_toggle_btn, true)
	upcoming_toggle_btn.pressed.connect(func():
		sound_requested.emit("paper")
		rumors_expanded = not rumors_expanded
		_rebuild_lineage_bar()
		_apply_filters(false))
	seal_row.add_child(upcoming_toggle_btn)
	seal_row.add_child(_hairline())

	upcoming_grid = GridContainer.new()
	upcoming_grid.name = "UpcomingGrid"
	upcoming_grid.columns = 3
	upcoming_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upcoming_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	upcoming_grid.add_theme_constant_override("h_separation", CARD_GAP_H)
	upcoming_grid.add_theme_constant_override("v_separation", CARD_GAP_V)
	upcoming_grid.hide()
	upcoming_section.add_child(upcoming_grid)

	empty_box = VBoxContainer.new()
	empty_box.name = "EmptyState"
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_box.add_theme_constant_override("separation", 8)
	var empty_label := Label.new()
	empty_label.text = "无匹配条目"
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


func _build_right_monograph() -> void:
	# 右页：直接印于和纸页上的博物单页考据（零侧栏白盒子，零关闭叉，常驻对开）
	detail_drawer = VBoxContainer.new()
	detail_drawer.name = "DetailDrawer"
	detail_drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	detail_drawer.add_theme_constant_override("separation", 8)
	detail_drawer.gui_input.connect(_on_right_page_wheel)
	right_page_host.add_child(detail_drawer)

	# 1. 页眉极简：去除重复卷名与页码文字，仅留一对清雅左右翻页箭头
	var head_bar := HBoxContainer.new()
	head_bar.add_theme_constant_override("separation", 4)
	detail_drawer.add_child(head_bar)

	# 保留节点供内部兼容，常态隐藏消除与左页/书签的文字重复
	detail_serial = Label.new()
	detail_serial.name = "DetailSerial"
	detail_serial.hide()
	head_bar.add_child(detail_serial)

	var head_sp := Control.new()
	head_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_bar.add_child(head_sp)

	detail_prev_btn = Button.new()
	detail_prev_btn.name = "PrevEntry"
	detail_prev_btn.text = "‹"
	detail_prev_btn.custom_minimum_size = Vector2(24, 20)
	detail_prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_prev_btn.tooltip_text = "上一页 · ←"
	Typography.apply(detail_prev_btn, &"heading")
	detail_prev_btn.add_theme_font_size_override("font_size", 16)
	_apply_ink_tab_skin(detail_prev_btn, true)
	detail_prev_btn.pressed.connect(func(): _step_detail(-1))
	head_bar.add_child(detail_prev_btn)

	detail_page_label = Label.new()
	detail_page_label.name = "DetailPageCounter"
	detail_page_label.hide()
	head_bar.add_child(detail_page_label)

	detail_next_btn = Button.new()
	detail_next_btn.name = "NextEntry"
	detail_next_btn.text = "›"
	detail_next_btn.custom_minimum_size = Vector2(24, 20)
	detail_next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_next_btn.tooltip_text = "下一页 · →"
	Typography.apply(detail_next_btn, &"heading")
	detail_next_btn.add_theme_font_size_override("font_size", 16)
	_apply_ink_tab_skin(detail_next_btn, true)
	detail_next_btn.pressed.connect(func(): _step_detail(1))
	head_bar.add_child(detail_next_btn)

	# 2. 右页滚动内容主体（正常单页高度一屏完整呈现，超长文自动顺滑容错）
	detail_scroll = OverlayScroll.new()
	detail_scroll.name = "MonographScroll"
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.gui_input.connect(_on_right_page_wheel)
	detail_drawer.add_child(detail_scroll)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	detail_scroll.add_child(body)

	# 2a. 全幅木版画活态生态画窗（四隅手工宣纸裱角，点击直接演武或邻里互动）
	stage_frame = Control.new()
	stage_frame.name = "StageFrame"
	stage_frame.custom_minimum_size = Vector2(0, 214)
	stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_frame.clip_contents = true
	stage_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_frame.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_trigger_stage_demo()
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				_flip_stage_facing()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_on_right_page_wheel(event))
	stage_frame.mouse_entered.connect(func():
		_stage_hovered = true
		if stage_mount_overlay != null:
			stage_mount_overlay.queue_redraw())
	stage_frame.mouse_exited.connect(func():
		_stage_hovered = false
		if stage_mount_overlay != null:
			stage_mount_overlay.queue_redraw())
	body.add_child(stage_frame)

	habitat_stage = Habitat.new()
	habitat_stage.name = "HabitatStage"
	habitat_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_frame.add_child(habitat_stage)

	# 动态贴合足宽的双层接地影 + 斜投射影（位于背景之上、前景角色之下）
	stage_shadow_layer = Control.new()
	stage_shadow_layer.name = "StageGroundShadow"
	stage_shadow_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_shadow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_shadow_layer.draw.connect(_draw_stage_ground_shadow)
	stage_frame.add_child(stage_shadow_layer)

	_stage_depth_mat = ShaderMaterial.new()
	_stage_depth_mat.shader = FIGURE_DEPTH_SHADER
	_stage_depth_mat.set_shader_parameter("strength", 1.0)
	_stage_depth_mat.set_shader_parameter("relief_alpha", 0.22)

	stage_actor = PixelActor.new()
	stage_actor.name = "StageActor"
	stage_actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_actor.preserve_relative_size = true
	stage_actor.keep_idle_scale = true
	stage_actor.focus_idle_camera = false
	stage_actor.scale_step = 0.5
	stage_actor.ground_ratio = 0.88
	stage_actor.actor.material = _stage_depth_mat
	stage_actor.actor.animation_finished.connect(_on_stage_demo_cycle_done)
	stage_actor.actor.animation_looped.connect(_on_stage_demo_cycle_done)
	stage_frame.add_child(stage_actor)

	stage_npc_portrait = NpcPortrait.new()
	stage_npc_portrait.name = "StageNpcPortrait"
	stage_npc_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_npc_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_npc_portrait.pixel_scale = 2.0
	stage_npc_portrait.material = _stage_depth_mat
	stage_npc_portrait.hide()
	stage_frame.add_child(stage_npc_portrait)
	stage_frame.resized.connect(func():
		if stage_shadow_layer != null:
			stage_shadow_layer.queue_redraw())

	# 宣纸手工裱角（画窗四隅极克制的三角形和纸裱贴，真实古籍插画册触感）
	stage_mount_overlay = Control.new()
	stage_mount_overlay.name = "StageMountCorners"
	stage_mount_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_mount_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_mount_overlay.draw.connect(_draw_stage_mount_corners)
	stage_frame.add_child(stage_mount_overlay)

	# 2b. 紧贴画幅底沿的极轻「朱墨手书演武条」（隐藏冗余暂停/倍速播放器按钮，仅保留克制演武动作）
	action_bar = HBoxContainer.new()
	action_bar.name = "ActionBar"
	action_bar.add_theme_constant_override("separation", 6)
	body.add_child(action_bar)

	action_chips_box = HBoxContainer.new()
	action_chips_box.name = "ActionChips"
	action_chips_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_chips_box.add_theme_constant_override("separation", 6)
	action_bar.add_child(action_chips_box)

	# 2c. 题铭区：严格双色三层京都画册排版（深墨正名 + 手刻方印 + 静默副题，取消右侧红字乒乓冲突）
	var title_block := VBoxContainer.new()
	title_block.add_theme_constant_override("separation", 4)
	body.add_child(title_block)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	title_block.add_child(head_row)

	detail_name = Label.new()
	detail_name.name = "DetailName"
	Typography.apply(detail_name, &"display")
	detail_name.add_theme_font_size_override("font_size", 24)
	detail_name.add_theme_color_override("font_color", Color("2c231b"))
	head_row.add_child(detail_name)

	detail_seal_badge = Control.new()
	detail_seal_badge.name = "DetailSealBadge"
	detail_seal_badge.custom_minimum_size = Vector2(26, 26)
	detail_seal_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_seal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_seal_badge.draw.connect(_draw_detail_seal)
	head_row.add_child(detail_seal_badge)

	var name_sp := Control.new()
	name_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(name_sp)

	detail_roster_btn = Button.new()
	detail_roster_btn.name = "InspectInRoster"
	detail_roster_btn.text = "居所 →"
	detail_roster_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_roster_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_roster_btn.tooltip_text = "在居所中查看"
	Typography.apply(detail_roster_btn, &"caption")
	_apply_ink_tab_skin(detail_roster_btn, true)
	detail_roster_btn.add_theme_color_override("font_color", Color("736350"))
	detail_roster_btn.add_theme_color_override("font_hover_color", UI.SEAL)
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
	detail_visit_btn.text = "拜访 →"
	detail_visit_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	detail_visit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	detail_visit_btn.tooltip_text = "前往本阵「邻里」拜访"
	Typography.apply(detail_visit_btn, &"caption")
	_apply_ink_tab_skin(detail_visit_btn, true)
	detail_visit_btn.add_theme_color_override("font_color", Color("736350"))
	detail_visit_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	detail_visit_btn.pressed.connect(func():
		if active_volume == "neighbors" and not active_detail_id.is_empty():
			return_origin = ""
			sound_requested.emit("wood")
			neighbor_visit_requested.emit(active_detail_id))
	detail_visit_btn.hide()
	head_row.add_child(detail_visit_btn)

	detail_sub = Label.new()
	detail_sub.name = "DetailSubtitle"
	detail_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(detail_sub, &"caption")
	detail_sub.add_theme_font_size_override("font_size", 12)
	detail_sub.add_theme_color_override("font_color", Color("7b6e5c"))
	title_block.add_child(detail_sub)

	# 保留 detail_record 属性供外部兼容，常态静默隐藏避免右侧色彩乒乓冲突
	detail_record = Label.new()
	detail_record.name = "DetailRecord"
	detail_record.hide()
	title_block.add_child(detail_record)

	# 2d. 统一无框通透「事实横栏」（魔物/武者为 4 列数值，邻里为 3 列常驻/偏好/情谊；上下细墨线收束）
	detail_stats_block = VBoxContainer.new()
	detail_stats_block.name = "StatsBlock"
	detail_stats_block.mouse_filter = Control.MOUSE_FILTER_PASS
	detail_stats_block.add_theme_constant_override("separation", 9)
	body.add_child(detail_stats_block)

	detail_stats_block.add_child(_hairline(Color(0.42, 0.34, 0.24, 0.15)))

	detail_stats_grid = GridContainer.new()
	detail_stats_grid.columns = 4
	detail_stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_stats_grid.add_theme_constant_override("h_separation", 12)
	detail_stats_block.add_child(detail_stats_grid)

	for key in ["hp", "damage", "attack_interval", "range"]:
		var col := VBoxContainer.new()
		col.name = "StatCol_" + key
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		var k_label := Label.new()
		k_label.name = "Key"
		k_label.text = String(STAT_LABELS[key])
		Typography.apply(k_label, &"caption")
		k_label.add_theme_font_size_override("font_size", 10)
		k_label.add_theme_color_override("font_color", Color("9a8d79"))
		col.add_child(k_label)
		var v_label := Label.new()
		v_label.name = "Val"
		v_label.text = "—"
		Typography.apply(v_label, &"section")
		v_label.add_theme_font_size_override("font_size", 14)
		v_label.add_theme_color_override("font_color", Color("2e251d"))
		col.add_child(v_label)
		detail_stat_values[key] = v_label
		detail_stats_grid.add_child(col)

	detail_mid_divider = _hairline(Color(0.42, 0.34, 0.24, 0.15))
	body.add_child(detail_mid_divider)

	# 2e. 手抄博物考据正文（宽行距、克制深墨与淡褐双阶，去除杂乱红字与多余符号）
	var prose_pad := MarginContainer.new()
	prose_pad.add_theme_constant_override("margin_top", 4)
	body.add_child(prose_pad)

	var prose_col := VBoxContainer.new()
	prose_col.add_theme_constant_override("separation", 12)
	prose_pad.add_child(prose_col)

	detail_skill_box = VBoxContainer.new()
	detail_skill_box.name = "SkillBox"
	detail_skill_box.add_theme_constant_override("separation", 7)
	prose_col.add_child(detail_skill_box)

	detail_skill_name = Label.new()
	detail_skill_name.name = "SkillName"
	Typography.apply(detail_skill_name, &"section")
	detail_skill_name.add_theme_font_size_override("font_size", 14)
	detail_skill_name.add_theme_color_override("font_color", Color("2e251d"))
	detail_skill_box.add_child(detail_skill_name)

	detail_skill_desc = Label.new()
	detail_skill_desc.name = "SkillDesc"
	detail_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_skill_desc, &"body")
	detail_skill_desc.add_theme_font_size_override("font_size", 13)
	detail_skill_desc.add_theme_constant_override("line_spacing", 6)
	detail_skill_desc.add_theme_color_override("font_color", Color("3a3026"))
	detail_skill_box.add_child(detail_skill_desc)

	detail_advice = Label.new()
	detail_advice.name = "SkillAdvice"
	detail_advice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_advice, &"body")
	detail_advice.add_theme_font_size_override("font_size", 12)
	detail_advice.add_theme_constant_override("line_spacing", 5)
	detail_advice.add_theme_color_override("font_color", Color("766856"))
	detail_skill_box.add_child(detail_advice)

	detail_story_box = HBoxContainer.new()
	detail_story_box.name = "StoryQuote"
	detail_story_box.add_theme_constant_override("separation", 10)
	prose_col.add_child(detail_story_box)

	var quote_bar := ColorRect.new()
	quote_bar.name = "QuoteBar"
	quote_bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.36)
	quote_bar.custom_minimum_size = Vector2(2, 0)
	quote_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	quote_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_story_box.add_child(quote_bar)

	detail_story = Label.new()
	detail_story.name = "StoryText"
	detail_story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_story, &"section")
	detail_story.add_theme_font_size_override("font_size", 12)
	detail_story.add_theme_constant_override("line_spacing", 5)
	detail_story.add_theme_color_override("font_color", Color("645544"))
	detail_story_box.add_child(detail_story)

	detail_sealed_label = Label.new()
	detail_sealed_label.name = "SealedClue"
	detail_sealed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(detail_sealed_label, &"body")
	detail_sealed_label.add_theme_font_size_override("font_size", 13)
	detail_sealed_label.add_theme_constant_override("line_spacing", 6)
	detail_sealed_label.add_theme_color_override("font_color", Color("7b6d5b"))
	detail_sealed_label.hide()
	prose_col.add_child(detail_sealed_label)

	# 3. 页底克制「考据落款栏」（锚定于右页底端：魔物出没关直达签 / 人物双队与专精印 / 邻里五阶情谊珠）
	detail_colophon_box = VBoxContainer.new()
	detail_colophon_box.name = "MonographColophon"
	detail_colophon_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_colophon_box.add_theme_constant_override("separation", 6)
	detail_colophon_box.hide()
	detail_drawer.add_child(detail_colophon_box)

	detail_colophon_box.add_child(_hairline(Color(0.42, 0.34, 0.24, 0.16)))

	var colophon_pad := MarginContainer.new()
	colophon_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colophon_pad.add_theme_constant_override("margin_right", 34)
	detail_colophon_box.add_child(colophon_pad)

	detail_colophon_row = HFlowContainer.new()
	detail_colophon_row.name = "ColophonRow"
	detail_colophon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_colophon_row.add_theme_constant_override("h_separation", 12)
	detail_colophon_row.add_theme_constant_override("v_separation", 4)
	colophon_pad.add_child(detail_colophon_row)

	detail_bond_beads = Control.new()
	detail_bond_beads.name = "BondBeadsTrack"
	detail_bond_beads.custom_minimum_size = Vector2(0, 24)
	detail_bond_beads.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_bond_beads.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_bond_beads.draw.connect(_draw_neighbor_bond_beads)
	detail_bond_beads.gui_input.connect(_on_bond_beads_input)
	detail_bond_beads.mouse_exited.connect(func():
		if _hover_bond_idx != -1:
			_hover_bond_idx = -1
			detail_bond_beads.queue_redraw())
	detail_bond_beads.hide()
	detail_colophon_box.add_child(detail_bond_beads)


func _draw_stage_mount_corners() -> void:
	BookChrome.draw_stage_mount_corners(stage_mount_overlay)
	if _stage_hovered and _stage_shadow_tier != "unseen" and stage_mount_overlay != null:
		var s := stage_mount_overlay.size
		if s.x > 40.0 and s.y > 40.0:
			# 悬停画幅时极轻盈的顶沿受光微晕，无多余文字、自然暗示可点击演武/右键转身
			stage_mount_overlay.draw_rect(Rect2(14.0, 0.0, s.x - 28.0, 1.5), Color(1.0, 0.97, 0.88, 0.42))


func _draw_detail_seal() -> void:
	if detail_seal_badge == null or _detail_seal_text.is_empty():
		return
	if _seal_ripple > 0.01:
		var center := detail_seal_badge.size * 0.5
		var rad := lerpf(12.0, 28.0, 1.0 - _seal_ripple)
		detail_seal_badge.draw_circle(center, rad, Color(_detail_seal_bg.r, _detail_seal_bg.g, _detail_seal_bg.b, _seal_ripple * 0.16))
		detail_seal_badge.draw_arc(center, rad, 0.0, TAU, 24, Color(_detail_seal_bg.r, _detail_seal_bg.g, _detail_seal_bg.b, _seal_ripple * 0.34), 1.2, true)
	var f := Typography.SECTION
	var ch_len := _detail_seal_text.length()
	if ch_len == 4:
		# 四字传统 2×2 正方朱泥篆印（如「萍水 / 相逢」），告别拉长网页胶囊标！
		var side := 24.0
		var r := Rect2(0.0, (detail_seal_badge.size.y - side) * 0.5, side, side)
		detail_seal_badge.draw_rect(r, _detail_seal_bg)
		var border_col := Color("f5d68a", 0.48) if _detail_seal_gold else Color(1.0, 0.96, 0.88, 0.28)
		detail_seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), border_col, false, 1.0)
		var fsize := 9
		var top_row := _detail_seal_text.substr(0, 2)
		var bot_row := _detail_seal_text.substr(2, 2)
		var tw1 := f.get_string_size(top_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var tw2 := f.get_string_size(bot_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		detail_seal_badge.draw_string(f, Vector2(r.position.x + (side - tw1) * 0.5, r.position.y + 10.5), top_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _detail_seal_fg)
		detail_seal_badge.draw_string(f, Vector2(r.position.x + (side - tw2) * 0.5, r.position.y + 20.5), bot_row, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _detail_seal_fg)
		return
	var fsize := 10
	var tw := f.get_string_size(_detail_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var bw := maxf(26.0, tw + 10.0)
	var bh := 19.0
	var r := Rect2(0.0, (detail_seal_badge.size.y - bh) * 0.5, bw, bh)
	detail_seal_badge.draw_rect(r, _detail_seal_bg)
	var inner_col := Color("f5d68a", 0.48) if _detail_seal_gold else Color(1.0, 0.96, 0.88, 0.24)
	detail_seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), inner_col, false, 1.0)
	var baseline := r.position.y + bh * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5 - 0.5
	detail_seal_badge.draw_string(f, Vector2(r.position.x + (bw - tw) * 0.5, baseline), _detail_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _detail_seal_fg)


func _build_almanac_goshuincho() -> void:
	# 岁时卷专属：委托独立组件 CodexAlmanacSpread 构建左目右鉴「纯净四目观天岁时图录」（Codex 8.0）
	almanac_spread = AlmanacSpread.new()
	spread_host.add_child(almanac_spread)
	almanac_spread.build(_apply_return_ribbon_skin, _apply_ink_tab_skin, _focus_ring, _hairline)
	almanac_spread.almanac_requested.connect(func(): almanac_requested.emit())
	almanac_spread.return_requested.connect(_return_to_origin)
	almanac_spread.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	almanac_spread.page_flipped.connect(_on_almanac_spread_flipped)
	almanac_view = almanac_spread
	almanac_left_page = almanac_spread.left_page
	almanac_right_page = almanac_spread.right_page
	almanac_back_btn = almanac_spread.back_btn
	almanac_phenomena_grid = almanac_spread.phenomena_grid


func _build_regions_spread() -> void:
	# 地志卷专属：委托独立组件 CodexRegionsSpread 构建十大远征地域名所图会
	regions_spread = RegionsSpread.new()
	spread_host.add_child(regions_spread)
	regions_spread.build(library, _apply_return_ribbon_skin, _apply_ink_tab_skin, _focus_ring, _hairline)
	regions_spread.expedition_stage_requested.connect(func(stage_id: String): expedition_stage_requested.emit(stage_id))
	regions_spread.monster_inspect_requested.connect(func(vid: String): open_entry(CodexContract.VOLUME_MONSTERS, vid, false, CodexContract.VOLUME_REGIONS))
	regions_spread.return_requested.connect(_return_to_origin)
	regions_spread.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	regions_spread.page_flipped.connect(_on_regions_page_flipped)


func _build_items_spread() -> void:
	# 器物卷专属：委托独立组件 CodexItemsSpread 构建百物器用图录
	items_spread = ItemsSpread.new()
	spread_host.add_child(items_spread)
	items_spread.build(_apply_return_ribbon_skin, _apply_ink_tab_skin, _focus_ring, _hairline)
	items_spread.bag_requested.connect(func(item_id: String): bag_requested.emit(item_id))
	items_spread.shop_requested.connect(func(tab: String): shop_requested.emit(tab))
	items_spread.forge_requested.connect(func(station: String): forge_requested.emit(station))
	items_spread.expedition_requested.connect(func(): expedition_requested.emit())
	items_spread.return_requested.connect(_return_to_origin)
	items_spread.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	items_spread.page_flipped.connect(_on_items_page_flipped)


func _layout_book(animated := false) -> void:
	if left_page_host == null or right_page_host == null:
		return
	var b := _book_rect()
	var lp := _left_page_rect()
	var rp := _right_page_rect()

	left_page_host.position = lp.position
	left_page_host.size = lp.size
	right_page_host.position = rp.position
	right_page_host.size = rp.size

	if almanac_spread != null:
		almanac_spread.layout_pages(lp, rp)
	if regions_spread != null:
		regions_spread.layout_pages(lp, rp)
	if items_spread != null:
		items_spread.layout_pages(lp, rp)

	# 右缘六枚竖排织锦露耳书签（支持切卷时 0.18s 顺滑弹性伸缩）
	var tab_y := b.position.y + 28.0
	var tab_h := 66.0
	var tab_gap := 7.0
	var do_anim := animated and motion_enabled and is_visible_in_tree()
	for i in VOLUME_TABS.size():
		var vid := String(VOLUME_TABS[i].id)
		if not volume_buttons.has(vid):
			continue
		var btn: Button = volume_buttons[vid]
		var is_active := (vid == active_volume)
		var x_pos := b.end.x - 6.0 if is_active else b.end.x + 6.0
		var y_pos := tab_y + float(i) * (tab_h + tab_gap)
		var w_val := 60.0 if is_active else 46.0
		btn.z_index = 2 if is_active else 0
		if _tab_tweens.has(vid) and _tab_tweens[vid] != null:
			(_tab_tweens[vid] as Tween).kill()
		if do_anim and btn.size.x > 1.0:
			btn.position.y = y_pos
			btn.size.y = tab_h
			var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(btn, "position:x", x_pos, 0.18)
			tw.parallel().tween_property(btn, "size:x", w_val, 0.18)
			_tab_tweens[vid] = tw
		else:
			btn.position = Vector2(x_pos, y_pos)
			btn.size = Vector2(w_val, tab_h)

	# 左右底角翻页折角点击热区
	if curl_prev_btn != null:
		curl_prev_btn.position = Vector2(b.position.x, b.end.y - 30.0)
		curl_prev_btn.size = Vector2(30.0, 30.0)
	if curl_next_btn != null:
		curl_next_btn.position = Vector2(b.end.x - 30.0, b.end.y - 30.0)
		curl_next_btn.size = Vector2(30.0, 30.0)

	_update_grid_columns()
	if book_overlay != null:
		book_overlay.queue_redraw()
	queue_redraw()


func _on_resized() -> void:
	_layout_book(false)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if almanac_spread != null:
		almanac_spread.set_motion_enabled(enabled)
	if regions_spread != null:
		regions_spread.set_motion_enabled(enabled)
	if items_spread != null:
		items_spread.set_motion_enabled(enabled)
	if not enabled:
		for tw in [_page_tween, _seal_tween, _turn_tween, _curl_prev_tween, _curl_next_tween, _seal_ripple_tween, _brush_tween, _spread_tween]:
			if tw != null:
				tw.kill()
		for tw in _tab_tweens.values():
			if tw != null:
				(tw as Tween).kill()
		_ribbon_angle = 0.0
		_ribbon_vel = 0.0
		_turn_progress = 1.0
		_seal_ripple = 0.0
		_brush_progress = 1.0
		_curl_prev_t = 1.0 if _curl_prev_hover else 0.0
		_curl_next_t = 1.0 if _curl_next_hover else 0.0
		set_process(false)
		if detail_drawer != null:
			detail_drawer.modulate.a = 1.0
			detail_drawer.position.x = 0.0
		if spread_host != null:
			spread_host.modulate.a = 1.0
		if detail_seal_badge != null:
			detail_seal_badge.scale = Vector2.ONE
			detail_seal_badge.queue_redraw()
		if book_overlay != null:
			book_overlay.queue_redraw()
		queue_redraw()
	for card in cards.values():
		card.set_motion_enabled(enabled)
	_sync_stage_motion()


func set_environment(value: Vector3) -> void:
	if daylight.distance_squared_to(value) <= 0.0004:
		return
	daylight = value
	if habitat_stage != null:
		habitat_stage.set_daylight(daylight)
	if almanac_spread != null:
		almanac_spread.set_daylight(daylight)
	if regions_spread != null:
		regions_spread.set_daylight(daylight)
	if items_spread != null:
		items_spread.set_daylight(daylight)
	queue_redraw()


func set_item_jumps(jumps: Dictionary) -> void:
	if items_spread != null:
		items_spread.set_available_jumps(jumps)


func open_item_codex(item_id := "", from_page := "") -> void:
	if not from_page.is_empty():
		return_origin = from_page
		_refresh_origin_back()
	_select_volume(CodexContract.VOLUME_ITEMS, false, false)
	if items_spread != null and not item_id.is_empty():
		items_spread.focus_item(item_id, false)


func set_climate_chronicle(chronicle: Dictionary) -> void:
	if climate_chronicle == chronicle:
		return
	climate_chronicle = chronicle.duplicate(true)
	if almanac_spread != null:
		almanac_spread.climate_chronicle = climate_chronicle
	if active_volume == CodexContract.VOLUME_ALMANAC:
		_refresh_header()
		_refresh_almanac_view(false)


func set_current_solar_term(term_name: String) -> void:
	if almanac_spread != null:
		almanac_spread.set_current_solar_term(term_name)


func set_current_climate(conditions: Dictionary, active_phenomena: Array = []) -> void:
	if almanac_spread != null:
		almanac_spread.set_current_climate(conditions, active_phenomena)


func open_almanac_chronicle(sub_filter := "", from_page := "") -> void:
	if not from_page.is_empty():
		return_origin = from_page
		_refresh_origin_back()
	_select_volume(CodexContract.VOLUME_ALMANAC, false)
	if almanac_spread != null:
		var target_cat := AlmanacCatalog.CAT_PHENOMENA
		match sub_filter:
			"spells", "seasonal":
				target_cat = AlmanacCatalog.CAT_SPELLS
			"terms":
				target_cat = AlmanacCatalog.CAT_TERMS
			"occasions":
				target_cat = AlmanacCatalog.CAT_OCCASIONS
			"phenomena":
				target_cat = AlmanacCatalog.CAT_PHENOMENA
		if not sub_filter.is_empty():
			active_lineage = target_cat
			almanac_spread.select_category(target_cat, false)
		_refresh_almanac_view(true)


func render(next_presentation: Dictionary) -> void:
	presentation = next_presentation
	codex_data = presentation.get("codex", {})
	if presentation.has("climate_chronicle"):
		climate_chronicle = presentation.get("climate_chronicle", climate_chronicle)
		if almanac_spread != null:
			almanac_spread.climate_chronicle = climate_chronicle
	_refresh_header()
	if active_volume == CodexContract.VOLUME_ALMANAC:
		_refresh_almanac_view(false)
	elif active_volume == CodexContract.VOLUME_REGIONS:
		if regions_spread != null:
			regions_spread.render(presentation, codex_data)
	elif active_volume == CodexContract.VOLUME_ITEMS:
		if items_spread != null:
			items_spread.render(presentation, false)
	else:
		_refresh_cards()
		_ensure_active_selection(false)
		if is_detail_open():
			_refresh_detail(true)


func is_detail_open() -> bool:
	return active_volume != CodexContract.VOLUME_ALMANAC and active_volume != CodexContract.VOLUME_REGIONS and active_volume != CodexContract.VOLUME_ITEMS and detail_drawer != null and detail_drawer.visible and not active_detail_id.is_empty()


func handle_escape() -> bool:
	if not return_origin.is_empty():
		_return_to_origin()
		return true
	if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null and almanac_spread.active_category != AlmanacCatalog.CAT_PHENOMENA:
		active_lineage = ""
		almanac_spread.select_category(AlmanacCatalog.CAT_PHENOMENA, true)
		return true
	return false


func handle_shortcut(event: InputEventKey, viewport: Viewport) -> bool:
	if event == null or not event.pressed or event.echo or event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return false
	var focus_owner := viewport.gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return false
	if event.keycode == KEY_Q or event.keycode == KEY_E:
		var cur_idx := VOLUME_CYCLE.find(active_volume)
		if cur_idx < 0:
			cur_idx = 0
		var step := 1 if event.keycode == KEY_E else -1
		sound_requested.emit(CodexContract.SOUND_VOLUME_TURN)
		_select_volume(VOLUME_CYCLE[posmod(cur_idx + step, VOLUME_CYCLE.size())], true, true)
		return true
	if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null:
		match event.keycode:
			KEY_LEFT, KEY_A:
				almanac_spread.step_entry(-1)
				return true
			KEY_RIGHT, KEY_D:
				almanac_spread.step_entry(1)
				return true
			KEY_SPACE:
				if not (focus_owner is BaseButton):
					almanac_spread.pulse_active_entry()
					return true
	if active_volume == CodexContract.VOLUME_REGIONS and regions_spread != null:
		match event.keycode:
			KEY_LEFT, KEY_A:
				regions_spread.step_region(-1)
				return true
			KEY_RIGHT, KEY_D:
				regions_spread.step_region(1)
				return true
			KEY_SPACE:
				if not (focus_owner is BaseButton):
					regions_spread.pulse_active_region()
					return true
	if active_volume == CodexContract.VOLUME_ITEMS and items_spread != null:
		match event.keycode:
			KEY_LEFT, KEY_A:
				items_spread.step_item(-1)
				return true
			KEY_RIGHT, KEY_D:
				items_spread.step_item(1)
				return true
			KEY_SPACE:
				if not (focus_owner is BaseButton):
					items_spread.pulse_active_item()
					return true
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
	return false


func open_entry(volume: String, visual_id: String, keep_origin := true, from_page := "", turn_dir := 0) -> void:
	var target_vol := volume if volume in ["monsters", "humans", "neighbors"] else ("neighbors" if CampNpcs.is_known(visual_id) else "monsters")
	if not keep_origin:
		return_origin = from_page
		_refresh_origin_back()
	if active_volume != target_vol:
		_select_volume(target_vol, false, true)
	if target_vol == "neighbors":
		if not CampNpcs.is_known(visual_id):
			return
	elif not library.entries.has(visual_id):
		return
	if (upcoming_order.get(target_vol, []) as Array).has(visual_id) and not rumors_expanded:
		rumors_expanded = true
		_rebuild_lineage_bar()
		_apply_filters(false)

	var prev_id := active_detail_id
	var changed := (prev_id != visual_id)
	var resolved_dir := turn_dir
	if resolved_dir == 0 and changed and not prev_id.is_empty():
		var order := _current_order()
		var prev_idx := order.find(prev_id)
		var next_idx := order.find(visual_id)
		resolved_dir = -1 if (prev_idx >= 0 and next_idx >= 0 and next_idx < prev_idx) else 1
	elif resolved_dir == 0:
		resolved_dir = 1

	var was_unread := _is_unread(target_vol, visual_id)
	var state := _entry_state(target_vol, visual_id)
	var is_blind := (state == "unseen") or (target_vol == "neighbors" and state != "recruited")
	active_detail_id = visual_id
	_demo_one_shot = false
	paused = false
	detail_drawer.visible = true
	_sync_selected_cards()
	_refresh_detail()
	_scroll_to_active_card()

	if changed:
		_animate_page_turn(resolved_dir)
	if was_unread:
		_animate_seal_stamp()
	if book_overlay != null:
		book_overlay.queue_redraw()
	if was_unread:
		sound_requested.emit("seal")
	elif is_blind:
		sound_requested.emit("ema_blind_tap")
	else:
		sound_requested.emit("page_flip")

	if was_unread:
		entry_read_requested.emit(target_vol, visual_id)


func close_detail(clear_origin := false) -> void:
	if clear_origin:
		return_origin = ""
		_refresh_origin_back()
	# 常驻对开「左目右鉴」下不清空右页，保持书页完整优雅
	paused = false
	_demo_one_shot = false
	_sync_stage_motion()
	if book_overlay != null:
		book_overlay.queue_redraw()


func _animate_page_turn(dir := 1) -> void:
	if detail_drawer == null:
		return
	if _page_tween != null:
		_page_tween.kill()
	if _turn_tween != null:
		_turn_tween.kill()
	_turn_dir = 1 if dir >= 0 else -1
	if not motion_enabled or not is_visible_in_tree():
		detail_drawer.modulate.a = 1.0
		detail_drawer.position.x = 0.0
		_turn_progress = 1.0
		return
	detail_drawer.modulate.a = 0.30
	detail_drawer.position.x = 10.0 * float(_turn_dir)
	_page_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(detail_drawer, "modulate:a", 1.0, 0.16)
	_page_tween.parallel().tween_property(detail_drawer, "position:x", 0.0, 0.18)

	_turn_progress = 0.0
	_turn_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn_tween.tween_method(func(v: float):
		_turn_progress = v
		if book_overlay != null:
			book_overlay.queue_redraw(), 0.0, 1.0, 0.21)
	_nudge_ribbon(-0.26 if _turn_dir >= 0 else 0.26)


func _animate_seal_stamp() -> void:
	if detail_seal_badge == null:
		return
	if _seal_tween != null:
		_seal_tween.kill()
	if _seal_ripple_tween != null:
		_seal_ripple_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		detail_seal_badge.scale = Vector2.ONE
		_seal_ripple = 0.0
		detail_seal_badge.queue_redraw()
		return
	detail_seal_badge.pivot_offset = detail_seal_badge.size * 0.5
	detail_seal_badge.scale = Vector2(1.28, 1.28)
	_seal_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_seal_tween.tween_property(detail_seal_badge, "scale", Vector2(0.95, 0.95), 0.10)
	_seal_tween.tween_property(detail_seal_badge, "scale", Vector2.ONE, 0.12)

	_seal_ripple = 1.0
	_seal_ripple_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_seal_ripple_tween.tween_method(func(v: float):
		_seal_ripple = v
		if detail_seal_badge != null:
			detail_seal_badge.queue_redraw(), 1.0, 0.0, 0.32)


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


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_LEFT, KEY_A:
			if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null:
				almanac_spread.step_entry(-1)
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_REGIONS and regions_spread != null:
				regions_spread.step_region(-1)
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_ITEMS and items_spread != null:
				items_spread.step_item(-1)
				get_viewport().set_input_as_handled()
			elif is_detail_open():
				_step_detail(-1)
				get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null:
				almanac_spread.step_entry(1)
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_REGIONS and regions_spread != null:
				regions_spread.step_region(1)
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_ITEMS and items_spread != null:
				items_spread.step_item(1)
				get_viewport().set_input_as_handled()
			elif is_detail_open():
				_step_detail(1)
				get_viewport().set_input_as_handled()
		KEY_SPACE:
			if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null:
				almanac_spread.pulse_active_entry()
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_REGIONS and regions_spread != null:
				regions_spread.pulse_active_region()
				get_viewport().set_input_as_handled()
			elif active_volume == CodexContract.VOLUME_ITEMS and items_spread != null:
				items_spread.pulse_active_item()
				get_viewport().set_input_as_handled()
			elif is_detail_open():
				_toggle_stage_playback()
				get_viewport().set_input_as_handled()


func _on_visibility_changed() -> void:
	_sync_stage_motion()
	if almanac_spread != null:
		almanac_spread.set_motion_enabled(motion_enabled and is_visible_in_tree() and active_volume == CodexContract.VOLUME_ALMANAC)
	if regions_spread != null:
		regions_spread.set_motion_enabled(motion_enabled and is_visible_in_tree() and active_volume == CodexContract.VOLUME_REGIONS)
	if items_spread != null:
		items_spread.set_motion_enabled(motion_enabled and is_visible_in_tree() and active_volume == CodexContract.VOLUME_ITEMS)
	for card in cards.values():
		card._sync_state()
	if is_visible_in_tree():
		call_deferred("_layout_book")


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


func _on_right_page_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed or not is_detail_open():
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_WHEEL_DOWN and mb.button_index != MOUSE_BUTTON_WHEEL_UP:
		return
	if detail_scroll != null:
		var vb := detail_scroll.get_v_scroll_bar()
		if vb != null and vb.max_value > vb.page + 4.0:
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and vb.value < vb.max_value - vb.page - 2.0:
				return
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and vb.value > 2.0:
				return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_wheel_flip_ms < WHEEL_FLIP_COOLDOWN_MS:
		return
	_last_wheel_flip_ms = now_ms
	_step_detail(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	accept_event()


func _return_to_origin() -> void:
	var target := return_origin
	return_origin = ""
	_refresh_origin_back()
	if target == CodexContract.VOLUME_REGIONS:
		sound_requested.emit(CodexContract.SOUND_VOLUME_TURN)
		_select_volume(CodexContract.VOLUME_REGIONS, true, true)
		return
	if not target.is_empty():
		sound_requested.emit("wood")
		return_requested.emit(target)


func clear_return_origin() -> void:
	return_origin = ""
	_refresh_origin_back()


func _refresh_origin_back() -> void:
	var has_origin := RETURN_LABELS.has(return_origin)
	var lbl := String(RETURN_LABELS[return_origin]) if has_origin else ""
	if origin_back_btn != null:
		origin_back_btn.visible = has_origin
		if has_origin:
			origin_back_btn.text = lbl
	if almanac_back_btn != null:
		almanac_back_btn.visible = has_origin and active_volume == CodexContract.VOLUME_ALMANAC
		if has_origin:
			almanac_back_btn.text = lbl
	if regions_spread != null and regions_spread.back_btn != null:
		regions_spread.back_btn.visible = has_origin and active_volume == CodexContract.VOLUME_REGIONS and return_origin != CodexContract.VOLUME_REGIONS
		if has_origin:
			regions_spread.back_btn.text = lbl
	if items_spread != null and items_spread.back_btn != null:
		items_spread.back_btn.visible = has_origin and active_volume == CodexContract.VOLUME_ITEMS
		if has_origin:
			items_spread.back_btn.text = lbl


func _select_volume(volume: String, clear_origin := true, animated := false) -> void:
	active_volume = volume
	active_lineage = ""
	rumors_expanded = false
	active_detail_id = ""
	_demo_one_shot = false
	var is_alm := active_volume == CodexContract.VOLUME_ALMANAC
	var is_reg := active_volume == CodexContract.VOLUME_REGIONS
	var is_itm := active_volume == CodexContract.VOLUME_ITEMS
	if clear_origin:
		return_origin = ""
	_refresh_origin_back()

	for spec in VOLUME_TABS:
		var vid := String(spec.id)
		if volume_buttons.has(vid):
			volume_buttons[vid].set_pressed_no_signal(vid == active_volume)
			volume_buttons[vid].queue_redraw()
		if vid == active_volume and volume_title_label != null:
			volume_title_label.text = String(spec.title)

	left_page_host.visible = not is_alm and not is_reg and not is_itm
	right_page_host.visible = not is_alm and not is_reg and not is_itm
	if almanac_view != null:
		almanac_view.visible = is_alm
	if regions_spread != null:
		regions_spread.visible = is_reg
	if items_spread != null:
		items_spread.visible = is_itm
	if curl_prev_btn != null:
		curl_prev_btn.visible = true
		curl_prev_btn.tooltip_text = "上一条 · ←" if is_alm else ("上一地区 · ←" if is_reg else ("上一件物品 · ←" if is_itm else "上一条 · ←"))
	if curl_next_btn != null:
		curl_next_btn.visible = true
		curl_next_btn.tooltip_text = "下一条 · →" if is_alm else ("下一地区 · →" if is_reg else ("下一件物品 · →" if is_itm else "下一条 · →"))

	_layout_book(animated)
	_rendered_detail_key = ""
	if is_alm:
		_sync_stage_motion()
		if regions_spread != null:
			regions_spread.set_motion_enabled(false)
		if items_spread != null:
			items_spread.set_motion_enabled(false)
		if almanac_spread != null:
			almanac_spread.set_daylight(daylight)
			almanac_spread.set_motion_enabled(motion_enabled and is_visible_in_tree())
		_refresh_header()
		_refresh_almanac_view(true)
	elif is_reg:
		_sync_stage_motion()
		if almanac_spread != null:
			almanac_spread.set_motion_enabled(false)
		if items_spread != null:
			items_spread.set_motion_enabled(false)
		_refresh_header()
		if regions_spread != null:
			regions_spread.set_daylight(daylight)
			regions_spread.set_motion_enabled(motion_enabled and is_visible_in_tree())
			regions_spread.render(presentation, codex_data)
	elif is_itm:
		_sync_stage_motion()
		if almanac_spread != null:
			almanac_spread.set_motion_enabled(false)
		if regions_spread != null:
			regions_spread.set_motion_enabled(false)
		_refresh_header()
		if items_spread != null:
			items_spread.set_daylight(daylight)
			items_spread.set_motion_enabled(motion_enabled and is_visible_in_tree())
			items_spread.render(presentation, true)
	else:
		if almanac_spread != null:
			almanac_spread.set_motion_enabled(false)
		if regions_spread != null:
			regions_spread.set_motion_enabled(false)
		if items_spread != null:
			items_spread.set_motion_enabled(false)
		_rebuild_lineage_bar()
		_rebuild_cards()
		_refresh_header()
		_refresh_cards()
		_ensure_active_selection(false)
	if animated and motion_enabled and is_visible_in_tree():
		_nudge_ribbon(-0.42)
		if spread_host != null:
			if _spread_tween != null:
				_spread_tween.kill()
			spread_host.modulate.a = 0.65
			_spread_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_spread_tween.tween_property(spread_host, "modulate:a", 1.0, 0.16)
	if book_overlay != null:
		book_overlay.queue_redraw()
	queue_redraw()


func _ensure_active_selection(emit_read := false) -> void:
	if active_volume == CodexContract.VOLUME_ALMANAC or active_volume == CodexContract.VOLUME_REGIONS or active_volume == CodexContract.VOLUME_ITEMS:
		return
	var order := _current_order()
	if order.is_empty():
		return
	if not active_detail_id.is_empty() and order.has(active_detail_id):
		detail_drawer.visible = true
		_sync_selected_cards()
		return
	# 优先选中第一个已收集/已遇条目，让打开图鉴右页即呈现精彩活态插画（不静默清除未读印）
	var chosen := String(order[0])
	for id in order:
		var st := _entry_state(active_volume, String(id))
		if st in ["defeated", "recruited", "seen"]:
			chosen = String(id)
			break
	active_detail_id = chosen
	paused = false
	detail_drawer.visible = true
	_sync_selected_cards()
	_refresh_detail()
	if emit_read and _is_unread(active_volume, chosen):
		entry_read_requested.emit(active_volume, chosen)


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
	if _brush_tween != null:
		_brush_tween.kill()
	_brush_progress = 1.0
	for child in lineage_bar.get_children():
		lineage_bar.remove_child(child)
		child.queue_free()
	lineage_buttons.clear()
	_add_lineage_button("", "全部")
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
	Typography.apply(btn, &"section")
	btn.add_theme_font_size_override("font_size", 12)
	_apply_ink_tab_skin(btn, true, true)
	btn.pressed.connect(func():
		sound_requested.emit("ink_brush")
		active_lineage = group
		_sync_lineage_pressed()
		_animate_brush_stroke(btn)
		_apply_filters(true))
	lineage_bar.add_child(btn)
	lineage_buttons[group] = btn


func _sync_lineage_pressed() -> void:
	for key in lineage_buttons:
		lineage_buttons[key].set_pressed_no_signal(key == active_lineage)
		lineage_buttons[key].queue_redraw()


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
			_trigger_stage_demo()
		else:
			open_entry(active_volume, id, true, ""))
	parent_grid.add_child(card)
	cards[id] = card


func _refresh_header() -> void:
	var cur := 0
	var total := 1
	if active_volume == CodexContract.VOLUME_ALMANAC:
		var live_ctx: Dictionary = almanac_spread.live_context if almanac_spread != null else {}
		var alm_counts := AlmanacCatalog.summary_counts(AlmanacCatalog.resolve_entries(climate_chronicle, live_ctx))
		cur = int(alm_counts.collected)
		total = maxi(1, int(alm_counts.total))
		if tally_label != null:
			tally_label.text = "%d / %d" % [cur, total]
	elif active_volume == CodexContract.VOLUME_REGIONS:
		var r_done := 0
		var cleared_map := {}
		for item in codex_data.get("cleared_stages", []):
			cleared_map[Codex.Data.canonical_stage_id(String(item))] = true
		for ri in Codex.Data.REGIONS.size():
			var boss_stage := ri * Codex.Data.STAGES_PER_REGION + (Codex.Data.STAGES_PER_REGION - 1)
			if cleared_map.has(Expedition.stage_id_at(boss_stage)):
				r_done += 1
		if tally_label != null:
			tally_label.text = "%d / %d" % [r_done, Codex.Data.REGIONS.size()]
	elif active_volume == CodexContract.VOLUME_ITEMS:
		var item_counts := ItemCatalog.summary_counts(ItemCatalog.resolve_entries(presentation))
		if tally_label != null:
			tally_label.text = "%d / %d" % [int(item_counts.collected), int(item_counts.total)]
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
			tally_label.text = "%d / %d" % [cur, total]

	var unread_m := int(codex_data.get("unread_monsters", 0))
	var unread_h := int(codex_data.get("unread_humans", 0))
	var unread_n := int(codex_data.get("unread_neighbors", 0))
	var unread_total := unread_m + unread_h + unread_n
	if volume_dots.has("monsters"):
		volume_dots["monsters"].visible = unread_m > 0
	if volume_dots.has("humans"):
		volume_dots["humans"].visible = unread_h > 0
	if volume_dots.has("neighbors"):
		volume_dots["neighbors"].visible = unread_n > 0
	if volume_dots.has("items"):
		volume_dots["items"].visible = false
	if volume_dots.has("regions"):
		volume_dots["regions"].visible = false
	if volume_dots.has("almanac"):
		volume_dots["almanac"].visible = false
	if unread_jump_btn != null:
		unread_jump_btn.visible = unread_total > 0 and active_volume != CodexContract.VOLUME_ALMANAC and active_volume != CodexContract.VOLUME_REGIONS and active_volume != CodexContract.VOLUME_ITEMS
		if unread_jump_btn.visible:
			unread_jump_btn.text = "未读 %d →" % unread_total


func _jump_to_next_unread() -> void:
	var search_order: Array[String] = []
	if active_volume in CodexContract.DATA_VOLUMES:
		search_order.append(active_volume)
	for vol in CodexContract.DATA_VOLUMES:
		if not search_order.has(vol):
			search_order.append(vol)
	for vol in search_order:
		for id in playable_order.get(vol, []):
			var sid := String(id)
			if _is_unread(vol, sid):
				if vol == active_volume and not active_lineage.is_empty():
					active_lineage = ""
					_sync_lineage_pressed()
					_apply_filters(false)
				open_entry(vol, sid, true, "")
				return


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
		var serial := _plate_serial_of(active_volume, id)
		if active_volume == "neighbors":
			var npc := CampNpcs.npc_of(id)
			var ninfo: Dictionary = codex_data.get("neighbors", {}).get(id, {})
			var met := state == "recruited"
			var blv := int(ninfo.get("bond_level", 0))
			var btitle := String(ninfo.get("bond_title", CampNpcs.bond_title(blv)))
			var tip := ""
			if met:
				tip = "%s · %s（情谊 Lv.%d %s）" % [String(npc.get("name", "")), String(npc.get("title", "")), blv, btitle]
			elif state == "upcoming":
				tip = "本阵 Lv.%d 后出现" % int(npc.get("unlock_camp", 1))
			else:
				tip = "营地邻里 · 前往本阵聊过天后结识"
			var btag := ("知交" if blv >= 3 else "") if met else ""
			card.configure(library, id, active_volume, String(npc.get("name", "")), state, false, unread, tip, serial, btag)
			card.set_selected(is_detail_open() and active_detail_id == id)
			continue
		var is_boss := active_volume == "monsters" and bool(catalog.get(id, {}).get("boss", false))
		var title := library.title(id)
		var tip := ""
		if active_volume == "monsters":
			var enc_meta: Dictionary = catalog.get(id, {})
			var place := _concise_place(enc_meta)
			if state == "unseen":
				tip = "尚未遇见 · %s" % (place if not place.is_empty() else "待探索")
			elif state == "seen":
				tip = "%s · 已遇见（首次击败后解锁详情）" % title
			elif state == "defeated":
				var kills := int(codex_data.get("monsters", {}).get(id, {}).get("kills", 0))
				tip = "%s · 击败 %d 次" % [title, kills]
			else:
				tip = "%s · 未登场魔物" % title
		else:
			if state == "recruited":
				tip = "%s · 已入队" % title
			elif state == "unrecruited":
				tip = "%s · 可在营地招募" % title
			elif state == "locked":
				tip = "%s · 尚未解锁" % title
			else:
				tip = "%s · 未登场人物" % title
		card.configure(library, id, active_volume, title, state, is_boss, unread, tip, serial)
		card.set_selected(is_detail_open() and active_detail_id == id)
	_apply_filters(false)


func _matches_entry(id: String) -> bool:
	if active_lineage.is_empty():
		return true
	if active_volume == CodexContract.VOLUME_NEIGHBORS:
		return String(CampNpcs.npc_of(id).get("group", "")) == active_lineage
	return id.get_slice("/", 1) == active_lineage


func _apply_filters(reset_scroll: bool) -> void:
	if active_volume == CodexContract.VOLUME_ALMANAC:
		_refresh_almanac_view(reset_scroll)
		return
	var playable_visible := 0
	for id in playable_order.get(active_volume, []):
		var card: Button = cards.get(id)
		if card == null:
			continue
		var show := _matches_entry(String(id))
		card.visible = show
		if show:
			playable_visible += 1

	var upcoming_ids: Array = upcoming_order.get(active_volume, [])
	var upcoming_matched := 0
	var show_upcoming_cards := rumors_expanded
	for id in upcoming_ids:
		var card: Button = cards.get(id)
		if card == null:
			continue
		var matched := _matches_entry(String(id))
		if matched:
			upcoming_matched += 1
		card.visible = show_upcoming_cards and matched

	upcoming_section.visible = upcoming_matched > 0
	upcoming_grid.visible = show_upcoming_cards and upcoming_matched > 0
	if upcoming_toggle_btn != null:
		var prefix := "未登场魔物" if active_volume == CodexContract.VOLUME_MONSTERS else "未登场人物"
		upcoming_toggle_btn.text = "%s · %d %s" % [prefix, upcoming_matched, "▴" if upcoming_grid.visible else "▾"]

	var total_visible := playable_visible + (upcoming_matched if upcoming_grid.visible else 0)
	empty_box.visible = total_visible == 0
	if reset_scroll and gallery_scroll != null:
		gallery_scroll.scroll_vertical = 0
	_refresh_page_counter()


func _reset_filters() -> void:
	active_lineage = ""
	if active_volume == CodexContract.VOLUME_ALMANAC:
		_refresh_almanac_view(true)
	else:
		_sync_lineage_pressed()
		_apply_filters(true)


func _current_order() -> Array[String]:
	var order: Array[String] = []
	for id in playable_order.get(active_volume, []):
		var card: Button = cards.get(id)
		if card != null and card.visible:
			order.append(String(id))
	if upcoming_grid != null and upcoming_grid.visible:
		for id in upcoming_order.get(active_volume, []):
			var card: Button = cards.get(id)
			if card != null and card.visible:
				order.append(String(id))
	if order.is_empty():
		for id in playable_order.get(active_volume, []):
			order.append(String(id))
	return order


func _refresh_page_counter() -> void:
	if detail_page_label == null or active_detail_id.is_empty():
		return
	var order := _current_order()
	var idx := order.find(active_detail_id)
	var total := maxi(1, order.size())
	var cur := idx + 1 if idx >= 0 else 1
	detail_page_label.text = "%02d / %02d" % [cur, total]
	detail_prev_btn.disabled = total <= 1
	detail_next_btn.disabled = total <= 1


func _step_detail(delta: int) -> void:
	if active_volume == CodexContract.VOLUME_ALMANAC and almanac_spread != null:
		almanac_spread.step_entry(delta)
		return
	if active_volume == CodexContract.VOLUME_REGIONS and regions_spread != null:
		regions_spread.step_region(delta)
		return
	if active_volume == CodexContract.VOLUME_ITEMS and items_spread != null:
		items_spread.step_item(delta)
		return
	var order := _current_order()
	if order.size() <= 1:
		return
	var idx := order.find(active_detail_id)
	if idx < 0:
		idx = 0
	var target := order[posmod(idx + delta, order.size())]
	open_entry(active_volume, target, true, "", 1 if delta >= 0 else -1)


func _toggle_stage_playback() -> void:
	if active_detail_id.is_empty():
		return
	if active_volume == CodexContract.VOLUME_NEIGHBORS:
		_trigger_stage_demo()
		return
	if _entry_state(active_volume, active_detail_id) == "unseen":
		return
	paused = not paused
	sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
	_sync_stage_motion()


func _flip_stage_facing() -> void:
	if active_detail_id.is_empty():
		return
	if active_volume == CodexContract.VOLUME_NEIGHBORS:
		if _entry_state(active_volume, active_detail_id) != "recruited":
			sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
			return
		if stage_npc_portrait != null:
			stage_npc_portrait.set_facing(1 if stage_npc_portrait.flip_h else -1)
			sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
		return
	if _entry_state(active_volume, active_detail_id) == "unseen":
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
		return
	if stage_actor != null:
		stage_actor.actor.flip_h = not stage_actor.actor.flip_h
		sound_requested.emit(CodexContract.SOUND_INK_BRUSH)


func _demo_sound_for_action(act: String, is_boss: bool) -> String:
	var a := act.to_lower()
	if a in ["idle", "idle_closed", "idle_open", "idle_transformed", "walk", "run", "run_fast", "runfast", "move", "fly", "hover", "float"]:
		return "ink_brush"
	for kw in ["bow", "arrow", "dart", "shuriken", "bolt", "sniper"]:
		if a.contains(kw):
			return "arrow_hit"
	for kw in ["fire", "flame", "cast", "spore", "frost", "meteor", "rift", "smoke", "orb", "lava", "blackhole", "lightning", "magic", "poison", "acid", "water", "wave", "holy", "arcane", "time_rewind", "silence", "heal", "wish"]:
		if a.contains(kw):
			return "fireball_boom"
	if is_boss:
		return "heavy_hit"
	for kw in ["heavy", "shatter", "roll", "charge", "pounce", "howl", "transform", "tomb", "bomb", "burst", "eruption", "gear", "steam"]:
		if a.contains(kw):
			return "heavy_hit"
	return "blade_hit"


func _is_one_shot_demo(act: String) -> bool:
	var def_act := String(library.default_action(active_detail_id)) if not active_detail_id.is_empty() else "idle"
	if act == def_act or act in ["idle", "walk", "run", "run_fast", "runfast", "move", "fly", "hover", "float", "flying_idle", "float_idle"]:
		return false
	return true


func _on_stage_demo_cycle_done() -> void:
	if not _demo_one_shot or active_detail_id.is_empty() or active_volume == "neighbors":
		return
	_demo_one_shot = false
	var def_act := String(library.default_action(active_detail_id))
	if not def_act.is_empty() and _active_action != def_act:
		_play_stage_action(def_act, false)


func _trigger_stage_demo() -> void:
	if active_detail_id.is_empty():
		return
	if active_volume == CodexContract.VOLUME_NEIGHBORS:
		if _entry_state(active_volume, active_detail_id) != "recruited":
			sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
			return
		var ninfo: Dictionary = codex_data.get("neighbors", {}).get(active_detail_id, {})
		var blv := int(ninfo.get("bond_level", 0))
		if stage_npc_portrait != null and stage_npc_portrait.has_method("trigger_reaction"):
			stage_npc_portrait.trigger_reaction(blv >= 3)
		habitat_stage.pulse_signature()
		sound_requested.emit(CodexContract.SOUND_CHIME if blv >= 3 else CodexContract.SOUND_INK_BRUSH)
		return
	if _entry_state(active_volume, active_detail_id) == "unseen":
		return
	if _stage_cycle_actions.is_empty():
		return
	var next_act := _stage_cycle_actions[_stage_cycle_cursor % _stage_cycle_actions.size()]
	_stage_cycle_cursor += 1
	if next_act == _active_action and _stage_cycle_actions.size() > 1:
		next_act = _stage_cycle_actions[_stage_cycle_cursor % _stage_cycle_actions.size()]
		_stage_cycle_cursor += 1
	var is_boss := active_volume == CodexContract.VOLUME_MONSTERS and bool(Codex.encounter_catalog().get(active_detail_id, {}).get("boss", false))
	sound_requested.emit(_demo_sound_for_action(next_act, is_boss))
	habitat_stage.pulse_signature()
	_play_stage_action(next_act, _is_one_shot_demo(next_act))
	if action_chips.has(next_act):
		_animate_brush_stroke(action_chips[next_act])


func _rebuild_action_chips(id: String, masked: bool) -> void:
	for child in action_chips_box.get_children():
		action_chips_box.remove_child(child)
		child.queue_free()
	action_chips.clear()
	_stage_cycle_actions.clear()
	_stage_cycle_cursor = 0
	action_bar.visible = not masked
	if masked or not library.entries.has(id):
		return

	var avail: Array[String] = []
	for entry in library.entries[id].animations:
		avail.append(String(entry.name))
	var def_act := String(library.default_action(id))
	var sig_act := _signature_action_name(id)

	var chosen: Array[String] = []
	if not def_act.is_empty() and avail.has(def_act):
		chosen.append(def_act)
	if not sig_act.is_empty() and avail.has(sig_act) and not chosen.has(sig_act):
		chosen.append(sig_act)
	for candidate in ["attack", "attack1", "attack2", "cast", "roll_attack", "transform", "walk", "run", "death"]:
		if chosen.size() >= MAX_ACTION_CHIPS:
			break
		if avail.has(candidate) and not chosen.has(candidate):
			chosen.append(candidate)
	if chosen.size() < MAX_ACTION_CHIPS:
		for candidate in avail:
			if chosen.size() >= MAX_ACTION_CHIPS:
				break
			if not chosen.has(candidate):
				chosen.append(candidate)

	for act in chosen:
		if act != def_act:
			_stage_cycle_actions.append(act)
	if _stage_cycle_actions.is_empty() and not chosen.is_empty():
		_stage_cycle_actions.append(chosen[0])

	for act in chosen:
		var is_sig := (act == sig_act and act != def_act)
		var btn := Button.new()
		btn.name = "ActionChip_" + act
		var base_label := String(Library.ACTIONS.get(act, act))
		btn.text = base_label
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		if is_sig:
			btn.tooltip_text = "招牌招式"
		Typography.apply(btn, &"section")
		btn.add_theme_font_size_override("font_size", 12)
		_apply_ink_tab_skin(btn, true, true)
		if is_sig:
			btn.add_theme_color_override("font_color", UI.SEAL)
		btn.pressed.connect(func():
			var is_boss := active_volume == "monsters" and bool(Codex.encounter_catalog().get(active_detail_id, {}).get("boss", false))
			var one_shot := _is_one_shot_demo(act)
			sound_requested.emit(_demo_sound_for_action(act, is_boss))
			if one_shot:
				habitat_stage.pulse_signature()
			_play_stage_action(act, one_shot)
			_animate_brush_stroke(btn))
		action_chips_box.add_child(btn)
		action_chips[act] = btn

	_play_stage_action(def_act if not def_act.is_empty() else (chosen[0] if not chosen.is_empty() else "idle"), false)


func _play_stage_action(action_name: String, one_shot := false) -> void:
	if active_detail_id.is_empty() or _entry_state(active_volume, active_detail_id) == "unseen":
		return
	_active_action = action_name
	_demo_one_shot = one_shot
	paused = false
	stage_actor.set_visual(library, active_detail_id)
	stage_actor.play_action(StringName(action_name))
	for key in action_chips:
		action_chips[key].set_pressed_no_signal(key == action_name)
		action_chips[key].queue_redraw()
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


func _set_detail_seal(text: String, bg: Color, fg := Color("fbf3df"), gold := false) -> void:
	_detail_seal_text = text
	_detail_seal_bg = bg
	_detail_seal_fg = fg
	_detail_seal_gold = gold
	if detail_seal_badge != null:
		detail_seal_badge.visible = not text.is_empty()
		if detail_seal_badge.visible:
			if text.length() == 4:
				detail_seal_badge.custom_minimum_size = Vector2(26.0, 26.0)
			else:
				var f := Typography.SECTION
				var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				detail_seal_badge.custom_minimum_size = Vector2(maxf(26.0, tw + 10.0), 24.0)
		detail_seal_badge.queue_redraw()


func _refresh_detail(preserve_stage := false) -> void:
	if active_detail_id.is_empty():
		return
	if active_volume == "neighbors":
		_refresh_neighbor_detail(active_detail_id, preserve_stage)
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
	var detail_key := "%s|%s|%s" % [active_volume, id, state]
	var keep_stage := preserve_stage and (detail_key == _rendered_detail_key)
	_rendered_detail_key = detail_key
	var profile: Dictionary = almanac.get(id, {})
	var catalog := Codex.encounter_catalog()
	var is_monster := active_volume == "monsters"
	var enc_meta: Dictionary = catalog.get(id, {})
	var is_boss := is_monster and bool(enc_meta.get("boss", false))
	var vol_name := "魔物卷" if is_monster else "人物卷"
	var serial_num := _plate_serial_of(active_volume, id)
	var cn_num := CodexCard.format_cn_serial(serial_num)
	var place := _concise_place(enc_meta)

	detail_serial.text = "%s · %s" % [vol_name, cn_num]
	_refresh_page_counter()

	var tier := "unseen" if masked else ("sketch" if state in ["seen", "unrecruited", "locked"] else ("upcoming" if state == "upcoming" else ("boss" if is_boss else "collected")))
	var group := id.get_slice("/", 1)
	if not keep_stage:
		habitat_stage.set_daylight(daylight)
		habitat_stage.configure(group, not is_monster, masked, state == "upcoming", tier, maxi(0, serial_num - 1))
		var def_act := library.default_action(id)
		var idle_norm_h := library.bounds(id, def_act).size.y / maxf(1.0, library.pixel_density(id))
		# 魔物与人物右页舞台严格统一为 2.0x 真实世界像素比例（仅超巨型传闻武者回退 1.5x 防裁顶）
		stage_actor.zoom_ratio = 1.0 if is_monster else (1.15 if idle_norm_h <= 90.0 else 1.0)
		stage_actor.actor.flip_h = false
		stage_actor.set_visual(library, id)
		stage_actor.arrange()
		_sync_stage_depth_visual(tier)
		stage_actor.modulate = CodexCard.SILHOUETTE_TINT if masked else (CodexCard.SEEN_TINT if state == "seen" else (CodexCard.UPCOMING_TINT if state == "upcoming" else (CodexCard.UNRECRUITED_TINT if state in ["unrecruited", "locked"] else Color.WHITE)))
		stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if masked else Control.CURSOR_POINTING_HAND
		stage_frame.tooltip_text = "尚未遇见" if masked else "左键演示动作 · 右键转身 · 空格暂停"
		_rebuild_action_chips(id, masked)
		if masked:
			stage_actor.play_action(library.default_action(id))
			stage_actor.set_motion_enabled(false)
			habitat_stage.set_motion_enabled(false)

	var group_title := library.group_title(id)
	detail_name.text = ("未知首领" if is_boss else "未知魔物") if masked else library.title(id)
	var member_id := String(visual_members.get(id, ""))
	detail_roster_btn.visible = (not is_monster) and not member_id.is_empty()

	if is_monster:
		var m_saved: Dictionary = codex_data.get("monsters", {}).get(id, {})
		if state == "defeated":
			_set_detail_seal("首领" if is_boss else "已收录", Color("9e4232") if is_boss else Color("526d4a"), Color("fbf3df"), is_boss)
			var kills := int(m_saved.get("kills", 0))
			detail_sub.text = ("%s  ·  击败 %d 次" % [group_title, kills]) if kills > 0 else group_title
		elif state == "seen":
			_set_detail_seal("已遇见", Color("b8833c"), Color("fbf3df"), is_boss)
			detail_sub.text = group_title
		elif state == "unseen":
			_set_detail_seal("首领" if is_boss else "", Color("8c7448", 0.72), Color("f6eedc"), is_boss)
			detail_sub.text = group_title
		else:
			_set_detail_seal("未登场", Color("8a7c66"), Color("f6eedc"), false)
			detail_sub.text = group_title
	else:
		var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
		if state == "recruited" and not mdata.is_empty():
			var lv := int(mdata.get("member", {}).get("level", 1))
			var gear := int(mdata.get("member", {}).get("gear", 0))
			_set_detail_seal("已入队", Color("526d4a"), Color("fbf3df"), false)
			detail_sub.text = ("%s  ·  Lv.%d  +%d" % [group_title, lv, gear]) if gear > 0 else ("%s  ·  Lv.%d" % [group_title, lv])
		elif state == "unrecruited" and not mdata.is_empty():
			_set_detail_seal("可招募", Color("b8833c"), Color("fbf3df"), false)
			detail_sub.text = group_title
		elif state == "locked" and not mdata.is_empty():
			_set_detail_seal("未解锁", Color("8c7e6a"), Color("f6eedc"), false)
			detail_sub.text = "%s  ·  %s" % [group_title, String(mdata.unlock_text)]
		else:
			_set_detail_seal("未登场", Color("8a7c66"), Color("f6eedc"), false)
			detail_sub.text = group_title

	# 无框横排 4 列数值条（恢复 4 列魔物/武者标题）
	detail_stats_grid.columns = 4
	for key in ["hp", "damage", "attack_interval", "range"]:
		var col_node := detail_stats_grid.get_node_or_null("StatCol_" + key)
		if col_node != null:
			col_node.show()
			(col_node.get_node("Key") as Label).text = String(STAT_LABELS[key])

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
		# 极简双段阅读：一句精炼招式说明（隐藏冗长教学段落，收进悬停提示）+ 一句诗意手记，彻底消除文字墙
		var sname := String(profile.get("skill_name", "")).strip_edges()
		var sdesc := String(profile.get("skill", "")).strip_edges()
		detail_skill_name.hide()
		detail_skill_desc.text = "%s — %s" % [sname, sdesc] if not sname.is_empty() else sdesc
		var adv := String(profile.get("advice", "")).strip_edges()
		detail_skill_box.tooltip_text = ("应对：" + adv) if not adv.is_empty() else ""
		detail_advice.hide()
		var qbar := detail_story_box.get_node_or_null("QuoteBar")
		if qbar != null:
			qbar.show()
		detail_story.add_theme_color_override("font_color", Color("645544"))
		detail_story.text = "「%s」" % String(profile.get("story", ""))
	else:
		if state == "unseen":
			detail_sealed_label.text = "遭遇后显示外形，击败后解锁详情。"
		elif state == "seen":
			detail_sealed_label.text = "击败后解锁详情。"
		else:
			detail_sealed_label.text = "招募入队后解锁详情。"
	_refresh_colophon_for_entry(is_monster, id, state, enc_meta, member_id)
	if not keep_stage and detail_scroll != null:
		detail_scroll.scroll_vertical = 0


func _refresh_neighbor_detail(id: String, preserve_stage := false) -> void:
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
	var serial_num := _plate_serial_of("neighbors", id)
	var cn_num := CodexCard.format_cn_serial(serial_num)

	detail_serial.text = "邻里卷 · %s · %s" % [cn_num, grp]
	_refresh_page_counter()

	var tier := "unseen" if masked else ("boss" if blv >= 3 else "collected")
	var detail_key := "neighbors|%s|%s|%s" % [id, state, tier]
	var keep_stage := preserve_stage and (detail_key == _rendered_detail_key)
	_rendered_detail_key = detail_key
	if not keep_stage:
		habitat_stage.set_daylight(daylight)
		habitat_stage.configure(Habitat.neighbor_habitat_key(grp), true, masked, not unlocked, tier, maxi(0, serial_num - 1))
		stage_actor.hide()
		if stage_npc_portrait != null:
			stage_npc_portrait.show()
			stage_npc_portrait.set_facing(1)
			stage_npc_portrait.configure(id, masked)
			stage_npc_portrait.modulate = Color(1.0, 0.94, 0.84, 0.66) if masked else Color.WHITE
			stage_npc_portrait.set_motion_enabled(not masked and motion_enabled and is_visible_in_tree())
		_sync_stage_depth_visual(tier)
		stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if masked else Control.CURSOR_POINTING_HAND
		stage_frame.tooltip_text = "尚未结识" if masked else "左键互动 · 右键转身"
		action_bar.visible = false
	detail_roster_btn.hide()
	if detail_visit_btn != null:
		detail_visit_btn.visible = unlocked

	detail_name.text = "未知邻里" if masked else String(npc.get("name", ""))
	if not masked:
		_set_detail_seal(btitle, UI.GREEN if blv >= 3 else UI.SEAL, Color("fbf3df"), blv >= 3)
		detail_sub.text = String(npc.get("title", ""))
	elif not unlocked:
		_set_detail_seal("未解锁", Color("8c7e6a"), Color("f6eedc"), false)
		detail_sub.text = "%s  ·  本阵 Lv.%d 出现" % [grp, int(npc.get("unlock_camp", 1))]
	else:
		_set_detail_seal("待结识", Color("b8833c"), Color("fbf3df"), false)
		detail_sub.text = "%s  ·  常驻%s" % [grp, String(npc.get("facility_label", "营地"))]

	# 邻里已结识：用统一的细墨线「三栏事实横栏」（常驻 / 偏好 / 情谊）收束所有属性，彻底告别零散红字与重复文案！
	detail_stats_block.visible = not masked
	detail_mid_divider.visible = not masked
	if not masked:
		detail_stats_block.tooltip_text = "前往本阵聊天或赠礼可提升情谊"
		detail_stats_grid.columns = 3
		var n_cols := [
			["hp", "常驻", String(npc.get("facility_label", "营地"))],
			["damage", "偏好", String(npc.get("gift_name", "营地小物"))],
			["attack_interval", "情谊", "Lv.%d" % blv],
		]
		for spec in n_cols:
			var col_node := detail_stats_grid.get_node_or_null("StatCol_" + String(spec[0]))
			if col_node != null:
				col_node.show()
				(col_node.get_node("Key") as Label).text = String(spec[1])
				(col_node.get_node("Val") as Label).text = String(spec[2])
		var fourth := detail_stats_grid.get_node_or_null("StatCol_range")
		if fourth != null:
			fourth.hide()

	detail_skill_box.visible = not masked
	detail_story_box.visible = not masked
	detail_sealed_label.visible = masked

	if not masked:
		detail_skill_name.hide()
		detail_skill_desc.text = String(npc.get("bio", ""))
		var habit := String(npc.get("habit", "")).strip_edges()
		detail_skill_box.tooltip_text = ("习性：" + habit) if not habit.is_empty() else ""
		detail_advice.hide()
		var qbar := detail_story_box.get_node_or_null("QuoteBar")
		if blv >= 3:
			if qbar != null:
				qbar.show()
			detail_story.add_theme_color_override("font_color", Color("645544"))
			detail_story.text = String(npc.get("bond_note", ""))
		else:
			if qbar != null:
				qbar.hide()
			detail_story.add_theme_color_override("font_color", Color("9b8e7a"))
			detail_story.text = "情谊达到 Lv.3（知交）后解锁。"
	else:
		if not unlocked:
			detail_sealed_label.text = "本阵达到 Lv.%d 后出现。" % int(npc.get("unlock_camp", 1))
		else:
			detail_sealed_label.text = "前往本阵聊过天后解锁。"
	_refresh_colophon_for_neighbor(masked, blv, npc)
	if not keep_stage and detail_scroll != null:
		detail_scroll.scroll_vertical = 0


func _clear_colophon() -> void:
	if detail_colophon_row != null:
		for child in detail_colophon_row.get_children():
			detail_colophon_row.remove_child(child)
			child.queue_free()
	if detail_bond_beads != null:
		detail_bond_beads.hide()


func _add_colophon_note(text_val: String, accent := false) -> void:
	var lbl := Label.new()
	lbl.text = text_val
	Typography.apply(lbl, &"section" if accent else &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UI.SEAL if accent else Color("7b6c58"))
	detail_colophon_row.add_child(lbl)


func _refresh_colophon_for_entry(is_monster: bool, id: String, state: String, enc_meta: Dictionary, member_id: String) -> void:
	if detail_colophon_box == null:
		return
	_clear_colophon()
	if is_monster:
		var stages: Array = enc_meta.get("stages", [])
		if stages.is_empty():
			detail_colophon_box.hide()
			return
		_add_colophon_note("出没")
		var shown_regions: Array[int] = []
		var added := 0
		for st_raw in stages:
			var st_idx := int(st_raw)
			var reg := Expedition.region_of(st_idx)
			if shown_regions.has(reg) and stages.size() > 2:
				continue
			shown_regions.append(reg)
			var st_id := Expedition.stage_id_at(st_idx)
			var reg_name := String(Codex.Data.REGIONS[reg].name)
			var st_name := Expedition.stage_name_at(st_idx)
			var btn := Button.new()
			btn.name = "SightingStage_%d" % st_idx
			btn.text = "「%s」%s →" % [reg_name, st_name]
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.tooltip_text = "定位远征关卡（不开战）"
			Typography.apply(btn, &"caption")
			btn.add_theme_font_size_override("font_size", 11)
			_apply_ink_tab_skin(btn, true)
			btn.add_theme_color_override("font_color", Color("6f5b46"))
			btn.add_theme_color_override("font_hover_color", UI.SEAL)
			btn.pressed.connect(func():
				sound_requested.emit(CodexContract.SOUND_WOOD)
				expedition_stage_requested.emit(st_id))
			detail_colophon_row.add_child(btn)
			added += 1
			if added >= 2:
				break
		if stages.size() > added:
			_add_colophon_note("等 %d 关" % stages.size())
		detail_colophon_box.show()
		return

	# 人物卷：极简落款（甲队 / 乙队 / 备战席、专精名、突破/觉醒）
	var mdata: Dictionary = presentation.get("members", {}).get(member_id, {})
	if mdata.is_empty() or state != "recruited":
		detail_colophon_box.hide()
		return
	var team_label := "备战席"
	var teams: Array = presentation.get("teams", presentation.get("parties", []))
	var matched_team := false
	for ti in teams.size():
		var t_row: Dictionary = teams[ti]
		if (t_row.get("ids", []) as Array).has(member_id):
			team_label = String(t_row.get("label", "甲队" if ti == 0 else "乙队"))
			matched_team = true
			break
	if not matched_team and (presentation.get("party", []) as Array).has(member_id):
		team_label = "甲队"
	_add_colophon_note(team_label, team_label != "备战席")
	var member_dict: Dictionary = mdata.get("member", {})
	var spec_id := String(member_dict.get("spec", ""))
	if not spec_id.is_empty():
		var arch := String(member_dict.get("archetype", member_id))
		var spec_info := Codex.Data.spec_of(arch, spec_id)
		var spec_name := String(spec_info.get("name", spec_id))
		_add_colophon_note(spec_name, true)
	if bool(member_dict.get("awakened", false)):
		_add_colophon_note("觉醒", true)
	elif bool(member_dict.get("broken", false)):
		_add_colophon_note("突破")
	detail_colophon_box.show()


func _refresh_colophon_for_neighbor(masked: bool, bond_lv: int, npc: Dictionary) -> void:
	if detail_colophon_box == null:
		return
	_clear_colophon()
	_hover_bond_idx = -1
	if masked:
		detail_colophon_box.hide()
		return
	_bond_beads_level = clampi(bond_lv, 0, 5)
	if detail_bond_beads != null:
		detail_bond_beads.tooltip_text = "情谊 Lv.%d / 5 · 偏爱%s" % [_bond_beads_level, String(npc.get("gift_name", "营地小物"))]
		detail_bond_beads.show()
		detail_bond_beads.queue_redraw()
	detail_colophon_box.show()


func _on_bond_beads_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var next_idx := -1
		for i in _bond_bead_rects.size():
			if _bond_bead_rects[i].has_point(mm.position):
				next_idx = i
				break
		if next_idx != _hover_bond_idx:
			_hover_bond_idx = next_idx
			var titles := ["初识", "熟络", "知交 · 解锁更多故事", "莫逆", "挚友"]
			if _hover_bond_idx >= 0 and _hover_bond_idx < titles.size():
				detail_bond_beads.tooltip_text = "Lv.%d %s" % [_hover_bond_idx + 1, titles[_hover_bond_idx]]
			detail_bond_beads.queue_redraw()


func _draw_neighbor_bond_beads() -> void:
	if detail_bond_beads == null:
		return
	var s := detail_bond_beads.size
	if s.x < 120.0:
		return
	_bond_bead_rects.clear()
	var font := Typography.CAPTION
	var fsize := 11
	var y_mid := s.y * 0.5
	var baseline := y_mid + (font.get_ascent(fsize) - font.get_descent(fsize)) * 0.5
	var titles := ["初识", "熟络", "知交", "莫逆", "挚友"]
	var step := minf(76.0, maxf(54.0, (s.x - 42.0) / 5.0))
	for i in 5:
		var lv := i + 1
		var cx := 6.0 + float(i) * step
		var reached := _bond_beads_level >= lv
		var hovered := (_hover_bond_idx == i)
		_bond_bead_rects.append(Rect2(cx - 8.0, 0.0, step - 2.0, s.y))
		var dot_col := (Color("c4923e") if lv >= 4 else UI.SEAL) if reached else Color(0.58, 0.51, 0.42, 0.34)
		if hovered:
			detail_bond_beads.draw_arc(Vector2(cx, y_mid), 5.8, 0.0, TAU, 18, Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.48), 1.1, true)
		detail_bond_beads.draw_circle(Vector2(cx, y_mid), 3.4 if (reached or hovered) else 2.2, dot_col, true, -1, true)
		if reached:
			detail_bond_beads.draw_circle(Vector2(cx - 0.9, y_mid - 0.9), 1.0, Color(1.0, 0.96, 0.88, 0.55), true, -1, true)
		var t_col := UI.INK if hovered else (Color("4b3c2d") if reached else Color("9e907b"))
		var label_x := cx + 8.0
		detail_bond_beads.draw_string(font, Vector2(label_x, baseline), titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, t_col)
		if i < 4:
			var tw := font.get_string_size(titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var lx0 := label_x + tw + 6.0
			var lx1 := 6.0 + float(i + 1) * step - 6.0
			if lx1 > lx0 + 2.0:
				var line_col := Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.36) if _bond_beads_level >= lv + 1 else Color(0.55, 0.48, 0.38, 0.24)
				detail_bond_beads.draw_line(Vector2(lx0, y_mid), Vector2(lx1, y_mid), line_col, 1.0)


func _update_grid_columns() -> void:
	if gallery_grid == null:
		return
	var lp := _left_page_rect()
	var available := maxf(260.0, lp.size.x - 10.0)
	var cols := 3
	gallery_grid.columns = cols
	if upcoming_grid != null:
		upcoming_grid.columns = cols
	var actual_w := floorf((available - float(cols - 1) * float(CARD_GAP_H)) / float(cols))
	var card_h := 142.0
	for card in cards.values():
		card.custom_minimum_size = Vector2(maxf(108.0, actual_w), card_h)


func _sync_stage_depth_visual(tier: String) -> void:
	_stage_shadow_tier = tier
	if _stage_depth_mat != null:
		var depth_str := 0.0 if tier == "unseen" else (0.45 if tier in ["sketch", "upcoming"] else 1.0)
		_stage_depth_mat.set_shader_parameter("strength", depth_str)
		var rim := Vector3(1.0, 0.94, 0.80)
		if daylight.x >= 0.45:
			rim = Vector3(0.76, 0.84, 1.0)
		elif daylight.y >= 0.35:
			rim = Vector3(1.0, 0.82, 0.62)
		_stage_depth_mat.set_shader_parameter("rim_tint", rim)
	if stage_shadow_layer != null:
		stage_shadow_layer.queue_redraw()


func _draw_stage_ground_shadow() -> void:
	if stage_shadow_layer == null:
		return
	var s := stage_shadow_layer.size
	if s.x < 32.0 or s.y < 32.0 or active_detail_id.is_empty():
		return
	var cx := roundf(s.x * 0.5)
	var foot_y := roundf(s.y * 0.88)
	var foot_w := 44.0
	if active_volume == CodexContract.VOLUME_NEIGHBORS:
		var is_pet := active_detail_id.begins_with("pet_")
		foot_w = (36.0 if is_pet else 34.0) * (stage_npc_portrait.pixel_scale / 2.0)
	elif stage_actor != null and library != null and library.entries.has(active_detail_id):
		var def_act := library.default_action(active_detail_id)
		var ib := library.bounds(active_detail_id, def_act)
		if ib.has_area():
			foot_w = clampf(ib.size.x * stage_actor.actor.scale.x * 0.68, 30.0, s.x * 0.52)
	var rx := roundf(foot_w * 0.5)
	var ry := clampf(roundf(foot_w * 0.085), 3.0, 6.0)
	var unseen_mul := 0.42 if _stage_shadow_tier == "unseen" else 1.0
	# 1. 右下斜向轻投影（与左上日光一致，塑造真实地面纵深）
	CodexCard._draw_pixel_oval(stage_shadow_layer, cx + 8.0, foot_y + 2.0, rx * 1.18, ry * 1.12, Color(0.11, 0.08, 0.06, 0.14 * unseen_mul))
	# 2. 紧贴角色双足的核心接触 AO 影（稳稳锚定在地面，彻底消除漂浮纸片感）
	CodexCard._draw_pixel_oval(stage_shadow_layer, cx, foot_y, rx * 0.88, ry * 0.84, Color(0.08, 0.06, 0.05, 0.34 * unseen_mul))


# ── 岁时卷专属：「左右对开御朱印折本」（委托 CodexAlmanacSpread） ──

func _on_almanac_spread_flipped(dir: int) -> void:
	_turn_dir = 1 if dir >= 0 else -1
	if _turn_tween != null:
		_turn_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		_turn_progress = 1.0
		if almanac_spread != null and almanac_spread.right_page != null:
			almanac_spread.right_page.modulate.a = 1.0
		if book_overlay != null:
			book_overlay.queue_redraw()
		return
	if almanac_spread != null and almanac_spread.right_page != null:
		almanac_spread.right_page.modulate.a = 0.34
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(almanac_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn_tween.tween_method(func(v: float):
		_turn_progress = v
		if book_overlay != null:
			book_overlay.queue_redraw(), 0.0, 1.0, 0.21)
	_nudge_ribbon(-0.26 if _turn_dir >= 0 else 0.26)


func _on_regions_page_flipped(dir: int) -> void:
	_turn_dir = 1 if dir >= 0 else -1
	if _turn_tween != null:
		_turn_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		_turn_progress = 1.0
		if regions_spread != null and regions_spread.right_page != null:
			regions_spread.right_page.modulate.a = 1.0
		if book_overlay != null:
			book_overlay.queue_redraw()
		return
	if regions_spread != null and regions_spread.right_page != null:
		regions_spread.right_page.modulate.a = 0.34
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(regions_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn_tween.tween_method(func(v: float):
		_turn_progress = v
		if book_overlay != null:
			book_overlay.queue_redraw(), 0.0, 1.0, 0.21)
	_nudge_ribbon(-0.26 if _turn_dir >= 0 else 0.26)


func _on_items_page_flipped(dir: int) -> void:
	_turn_dir = 1 if dir >= 0 else -1
	if _turn_tween != null:
		_turn_tween.kill()
	if not motion_enabled or not is_visible_in_tree():
		_turn_progress = 1.0
		if items_spread != null and items_spread.right_page != null:
			items_spread.right_page.modulate.a = 1.0
		if book_overlay != null:
			book_overlay.queue_redraw()
		return
	if items_spread != null and items_spread.right_page != null:
		items_spread.right_page.modulate.a = 0.34
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(items_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_turn_tween.tween_method(func(v: float):
		_turn_progress = v
		if book_overlay != null:
			book_overlay.queue_redraw(), 0.0, 1.0, 0.21)
	_nudge_ribbon(-0.26 if _turn_dir >= 0 else 0.26)


func _refresh_almanac_view(reset_scroll := false) -> void:
	if almanac_spread == null:
		return
	almanac_spread.climate_chronicle = climate_chronicle
	almanac_spread.refresh(reset_scroll, _focus_ring)
