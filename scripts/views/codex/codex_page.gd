extends Control
## 异闻图鉴 5.0：「案上摊开的和装线装《异闻博物帖》」
## 深胡桃木书案 + 多层书页切口叠厚 + 中缝装订折影与垂落朱丝书签带 + 右缘织锦露耳分卷签 +
## 常驻对开「左目右鉴」（墨拓 / 淡彩 / 浮世绘泥金三阶工艺 + 高精 28×36 邻里精灵 + 平衡页底落款）
## + 岁时卷左右对开「御朱印折本」（委托 codex_book_chrome.gd 与 codex_almanac_spread.gd 协作渲染）。

const CharacterFoley := preload("res://scripts/views/shared/character_foley.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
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

const Canvas = preload("res://scripts/views/codex/codex_page_canvas.gd")
const EntryPresenter = preload("res://scripts/views/codex/codex_entry_presenter.gd")
const VolumePresenter = preload("res://scripts/views/codex/codex_volume_presenter.gd")
const Specs = preload("res://scripts/views/codex/codex_page_specs.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const OverlayScroll = preload("res://scripts/views/shared/overlay_scroll_container.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const Habitat = preload("res://scripts/views/codex/codex_habitat.gd")
const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const AlmanacSpread = preload("res://scripts/views/codex/codex_almanac_spread.gd")
const AlmanacCatalog = preload("res://scripts/models/codex_almanac_catalog.gd")
const RegionsSpread = preload("res://scripts/views/codex/codex_regions_spread.gd")
const ItemsSpread = preload("res://scripts/views/codex/codex_items_spread.gd")
const ItemCatalog = preload("res://scripts/models/codex_item_catalog.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const FIGURE_DEPTH_SHADER = preload("res://assets/ui/shaders/codex_figure_depth.gdshader")

static var STAT_LABELS := Specs.STAT_LABELS
static var CLASS_NAMES := Specs.CLASS_NAMES
static var RETURN_LABELS := Specs.RETURN_LABELS
const VOLUME_CYCLE = Specs.VOLUME_CYCLE
static var VOLUME_TABS := Specs.VOLUME_TABS

# 1120 × 700 固定画布上的精算书册物理几何
const BOOK_LEFT = Specs.BOOK_LEFT
const BOOK_TOP = Specs.BOOK_TOP
const BOOK_RIGHT_MARGIN = Specs.BOOK_RIGHT_MARGIN
const BOOK_BOTTOM_MARGIN = Specs.BOOK_BOTTOM_MARGIN
const SPINE_RATIO = Specs.SPINE_RATIO
const PAGE_PAD_OUTER = Specs.PAGE_PAD_OUTER
const PAGE_PAD_GUTTER = Specs.PAGE_PAD_GUTTER
const PAGE_PAD_TOP = Specs.PAGE_PAD_TOP
const PAGE_PAD_BOTTOM = Specs.PAGE_PAD_BOTTOM
const CARD_GAP_H = Specs.CARD_GAP_H
const CARD_GAP_V = Specs.CARD_GAP_V
const MAX_ACTION_CHIPS = Specs.MAX_ACTION_CHIPS
const WHEEL_FLIP_COOLDOWN_MS = Specs.WHEEL_FLIP_COOLDOWN_MS

var library := Library.new(true)
var almanac: Dictionary = {}
var presentation: Dictionary = {}
var codex_data: Dictionary = {}
var _page_conditions := {}
var _page_phenomena: Array = []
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
	_spread_tween = TweenSlots.restart_tween(self, &"spread_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spread_tween.tween_property(spread_host, "modulate:a", 1.0, 0.18)


func _book_rect() -> Rect2:
	return Canvas._book_rect(self)


func _spine_x() -> float:
	return Canvas._spine_x(self)


func _left_page_rect() -> Rect2:
	return Canvas._left_page_rect(self)


func _draw() -> void:
	BookChrome.draw_desk_and_book(self, size, _book_rect(), _spine_x(), daylight, _ribbon_angle)


func _draw_book_overlay() -> void:
	Canvas._draw_book_overlay(self)


func _load_catalogs() -> void:
	VolumePresenter._load_catalogs(self)


func _focus_ring(radius := 2) -> StyleBoxFlat:
	return Canvas._focus_ring(self, radius)


func _hairline(color := Color(0.42, 0.34, 0.24, 0.16)) -> ColorRect:
	return Canvas._hairline(self, color)


func _apply_ink_tab_skin(btn: Button, compact := false, brush_mark := false) -> void:
	Canvas._apply_ink_tab_skin(self, btn, compact, brush_mark)


func _draw_brush_mark(btn: Button) -> void:
	Canvas._draw_brush_mark(self, btn)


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
	_brush_tween = TweenSlots.restart_tween(self, &"brush_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_brush_tween.tween_method(func(v: float):
		_brush_progress = v
		var btn_obj: Variant = target_ref.get_ref()
		if btn_obj is Control and is_instance_valid(btn_obj):
			(btn_obj as Control).queue_redraw(), 0.08, 1.0, 0.14)


func _apply_return_ribbon_skin(btn: Button) -> void:
	Canvas._apply_return_ribbon_skin(self, btn)


func _build_ui() -> void:
	Canvas._build_ui(self)


func _animate_curl(is_next: bool, target: float) -> void:
	if is_next:
		if _curl_next_tween != null:
			_curl_next_tween.kill()
		if not motion_enabled or not is_visible_in_tree():
			_curl_next_t = target
			if book_overlay != null:
				book_overlay.queue_redraw()
			return
		_curl_next_tween = TweenSlots.restart_tween(self, &"curl_next_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		_curl_prev_tween = TweenSlots.restart_tween(self, &"curl_prev_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		_curl_next_tween = TweenSlots.restart_tween(self, &"curl_next_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		_curl_prev_tween = TweenSlots.restart_tween(self, &"curl_prev_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_curl_prev_tween.tween_method(func(v: float):
			_curl_prev_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), _curl_prev_t, 1.38, 0.07)
		_curl_prev_tween.tween_method(func(v: float):
			_curl_prev_t = v
			if book_overlay != null:
				book_overlay.queue_redraw(), 1.38, rest, 0.16)


func _draw_bookmark_craft(btn: Button, vid: String) -> void:
	Canvas._draw_bookmark_craft(self, btn, vid)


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
		var tw := TweenSlots.restart_tween(btn, &"tab_hover").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "position:x", target_x, 0.14)
		_tab_tweens[vid] = tw
	else:
		btn.position.x = target_x


func _draw_stage_mount_corners() -> void:
	Canvas._draw_stage_mount_corners(self)


func _draw_detail_seal() -> void:
	Canvas._draw_detail_seal(self)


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
	Canvas._layout_book(self, animated)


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


func apply_environment_context(env: Dictionary) -> void:
	set_environment(env.daylight)
	_page_conditions = env.get("conditions", {})
	_page_phenomena = env.get("active_phenomena", [])
	if env.has("climate_chronicle"):
		set_climate_chronicle(env.climate_chronicle)


func snapshot_domains() -> Array[String]:
	return ["common", "calendar", "roster", "forge", "bag", "shop", "codex", "neighbors"]


func snapshot_environment_stamp() -> Array:
	return [_page_conditions.get("solar_term_name", ""), _page_conditions.get("spell_id", ""),
		_page_conditions.get("occasion_id", ""), _page_phenomena.duplicate()]


func present_snapshot(snapshot: Dictionary, _context: Dictionary) -> void:
	set_current_climate(_page_conditions, _page_phenomena)
	render(snapshot)


func has_human_entry(visual_id: String) -> bool:
	return volume_order.get("humans", []).has(visual_id)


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
	var members_map: Dictionary = presentation.get("members", {})
	if not members_map.is_empty():
		visual_members.clear()
		for slot_id in members_map:
			var mrow: Dictionary = members_map[slot_id]
			var vid := String(mrow.get("hero", {}).get("visual_id", ""))
			if not vid.is_empty():
				visual_members[vid] = String(slot_id)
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
	_page_tween = TweenSlots.restart_tween(self, &"page_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(detail_drawer, "modulate:a", 1.0, 0.16)
	_page_tween.parallel().tween_property(detail_drawer, "position:x", 0.0, 0.18)

	_turn_progress = 0.0
	_turn_tween = TweenSlots.restart_tween(self, &"turn_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	_seal_tween = TweenSlots.restart_tween(self, &"seal_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_seal_tween.tween_property(detail_seal_badge, "scale", Vector2(0.95, 0.95), 0.10)
	_seal_tween.tween_property(detail_seal_badge, "scale", Vector2.ONE, 0.12)

	_seal_ripple = 1.0
	_seal_ripple_tween = TweenSlots.restart_tween(self, &"seal_ripple_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		curl_prev_btn.tooltip_text = GameText.tooltips("codex_page.select_volume.curl_prev_btn") if is_alm else (GameText.tooltips("codex_page.select_volume.curl_prev_btn_2") if is_reg else (GameText.tooltips("codex_page.select_volume.curl_prev_btn_3") if is_itm else GameText.tooltips("codex_page.select_volume.curl_prev_btn")))
	if curl_next_btn != null:
		curl_next_btn.visible = true
		curl_next_btn.tooltip_text = GameText.tooltips("codex_page.select_volume.curl_next_btn") if is_alm else (GameText.tooltips("codex_page.select_volume.curl_next_btn_2") if is_reg else (GameText.tooltips("codex_page.select_volume.curl_next_btn_3") if is_itm else GameText.tooltips("codex_page.select_volume.curl_next_btn")))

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
			_spread_tween = TweenSlots.restart_tween(self, &"spread_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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


func _rebuild_lineage_bar() -> void:
	VolumePresenter._rebuild_lineage_bar(self)


func _sync_lineage_pressed() -> void:
	VolumePresenter._sync_lineage_pressed(self)


func _rebuild_cards() -> void:
	VolumePresenter._rebuild_cards(self)


func _refresh_header() -> void:
	VolumePresenter._refresh_header(self)


func _jump_to_next_unread() -> void:
	VolumePresenter._jump_to_next_unread(self)


func _entry_state(volume: String, id: String) -> String:
	return VolumePresenter._entry_state(self, volume, id)


func _is_unread(volume: String, id: String) -> bool:
	return VolumePresenter._is_unread(self, volume, id)


func _plate_serial_of(volume: String, id: String) -> int:
	return VolumePresenter._plate_serial_of(self, volume, id)


func _concise_place(enc_meta: Dictionary) -> String:
	return VolumePresenter._concise_place(self, enc_meta)


func _refresh_cards() -> void:
	VolumePresenter._refresh_cards(self)


func _apply_filters(reset_scroll: bool) -> void:
	VolumePresenter._apply_filters(self, reset_scroll)


func _reset_filters() -> void:
	active_lineage = ""
	if active_volume == CodexContract.VOLUME_ALMANAC:
		_refresh_almanac_view(true)
	else:
		_sync_lineage_pressed()
		_apply_filters(true)


func _current_order() -> Array[String]:
	return VolumePresenter._current_order(self)


func _refresh_page_counter() -> void:
	VolumePresenter._refresh_page_counter(self)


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
	if not _is_one_shot_demo(a) or a in ["idle", "idle_closed", "idle_open", "idle_transformed", "walk", "run", "run_fast", "runfast", "move", "fly", "hover", "float"]:
		return "ink_brush"
	if a in ["death", "fall", "fly_to_fall"]:
		return "unit_down"
	if a in ["hit", "hurt", "hit_white_silhouette"]:
		return "blade_hit"
	var character_cue := CharacterFoley.cue(active_detail_id, a)
	if not character_cue.is_empty():
		return character_cue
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
	for action in [preferred, String(CharacterFoley.offensive_animation(id)), "flame_breath", "time_rewind", "frost_cast", "spore_aura", "gravity_net", "rift_open", "tomb_place", "trap_place", "smoke", "cast", "howl", "attack2", "attack1", "attack", "roll_attack", "transform"]:
		if not action.is_empty() and avail.has(action):
			return action
	return ""


func _refresh_detail(preserve_stage := false) -> void:
	EntryPresenter._refresh_detail(self, preserve_stage)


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
			var titles := [GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_2"), GameText.codex_ui("codex_page.on_bond_beads_input.titles"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_4"), GameText.codex_ui("codex_page_canvas.draw_neighbor_bond_beads.titles_5")]
			if _hover_bond_idx >= 0 and _hover_bond_idx < titles.size():
				detail_bond_beads.tooltip_text = GameText.tooltips("codex_page.detail_bond_beads.format") % [_hover_bond_idx + 1, titles[_hover_bond_idx]]
			detail_bond_beads.queue_redraw()


func _draw_neighbor_bond_beads() -> void:
	Canvas._draw_neighbor_bond_beads(self)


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
	Canvas._draw_stage_ground_shadow(self)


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
		var tw := TweenSlots.restart_tween(almanac_spread.right_page, &"turn_fade").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(almanac_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = TweenSlots.restart_tween(self, &"turn_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		var tw := TweenSlots.restart_tween(regions_spread.right_page, &"turn_fade").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(regions_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = TweenSlots.restart_tween(self, &"turn_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
		var tw := TweenSlots.restart_tween(items_spread.right_page, &"turn_fade").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(items_spread.right_page, "modulate:a", 1.0, 0.16)
	_turn_progress = 0.0
	_turn_tween = TweenSlots.restart_tween(self, &"turn_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
