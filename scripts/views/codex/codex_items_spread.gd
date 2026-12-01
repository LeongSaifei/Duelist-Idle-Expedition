extends Control

const Facts = preload("res://scripts/views/codex/codex_fact_table.gd")
var detail_facts: Facts
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## 「器物卷」百物器用图录 · 左目右鉴对开组件（Codex 10.0）
## 完整收录全仓 100 件物品（资材 / 补给 / 礼盒 / 闲趣小物 / 珍玩 / 刀铭与油膏），
## 实时对接 BagShop / ForgeWorkshop / GameModel 快照，区分「持有 / 曾得 / 未拥」三阶状态，
## 支持品类与拥有态筛选、床之间花台 3× 像素大展、与行囊 / 商铺 / 锻造坊 / 远征 / 茶亭双向跳转。

signal bag_requested(item_id: String)
signal shop_requested(tab: String)
signal forge_requested(station: String)
signal expedition_requested()
signal camp_neighbor_requested(npc_id: String)
signal neighbor_codex_requested(npc_id: String)
signal almanac_occasion_requested(occasion_id: String)
signal monster_codex_requested(visual_id: String)
signal region_codex_requested(region_idx: int)
signal sound_requested(kind: String)
signal page_flipped(dir: int)

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const OverlayScroll = preload("res://scripts/views/shared/overlay_scroll_container.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const CodexIcons = preload("res://scripts/views/codex/codex_icons.gd")
const MarginSlip = preload("res://scripts/views/codex/codex_margin_slip.gd")
const InteractiveLayer = preload("res://scripts/views/codex/codex_interactive_layer.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const GameplayCatalog = preload("res://scripts/models/gameplay_catalog.gd")
const CampNpcFestivals = preload("res://scripts/models/camp_npc_festivals.gd")
const ExpeditionDrops = preload("res://scripts/models/expedition_drops.gd")
const GameData = preload("res://scripts/models/game_data.gd")
const ItemCatalog = preload("res://scripts/models/codex_item_catalog.gd")
const ItemIcons = preload("res://scripts/views/shared/item_icons.gd")

const WHEEL_COOLDOWN_MS := 220
const OWN_FILTERS := ["all", "owned", "unowned"]
static var OWN_FILTER_LABELS: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/codex_ui.json").data["codex_items_spread.own_filter_labels"])
const STAGE_W := 224
const STAGE_H := 98

static var _stage_bg_cache := {}

var left_page: VBoxContainer
var right_host: Control
var right_page: VBoxContainer
var tally_label: Label
var category_bar: HBoxContainer
var category_buttons: Dictionary = {}
var ownership_btn: Button
var items_scroll: ScrollContainer
var items_grid: GridContainer
var empty_box: VBoxContainer
var empty_reset: Button

var prev_btn: Button
var next_btn: Button
var stage_frame: Control
var stage_bg_rect: TextureRect
var stage_icon_canvas: Control
var rubbing_overlay: Control
var stage_mount_overlay: Control
var name_label: Label
var hanko_seal: Control
var summary_bar: Control
var story_label: Label
var drop_source_box: VBoxContainer
var drop_source_row: HFlowContainer
var margin_slip: MarginSlip
var colophon_box: VBoxContainer
var osuzu_note_label: Label
var colophon_row: HFlowContainer
var jump_btn: Button
var whisper_show: Callable = Callable()
var whisper_hide: Callable = Callable()

var active_category := "all"
var ownership_filter := "all" # "all" / "owned" / "unowned"
var active_item_id := ""
var available_jumps := {"bag": false, "shop": false, "forge": false, "expedition": true, "camp": false}
var daylight := Vector3.ZERO
var motion_enabled := true

var _entries: Array[Dictionary] = []
var _visible_entries: Array[Dictionary] = []
var _tile_buttons: Dictionary = {}
var _presentation: Dictionary = {}
var _last_render_sig := ""
var _last_wheel_ms := -1000
var _stage_hovered := false
var _elapsed := 0.0
var _shimmer := 0.0
var _apply_ink_tab_fn: Callable
var _focus_ring_fn: Callable


func _init() -> void:
	name = "ItemsCodexSpread"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	set_process(false)


func _ready() -> void:
	MotionGuard.bind(self, _sync_process)


func _sync_process() -> void:
	var ent := _active_entry()
	var is_owned := String(ent.get("state", "")) == CodexContract.STATE_OWNED
	var active := motion_enabled and (is_owned or _shimmer > 0.01)
	MotionGuard.sync(self, active)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	if _shimmer > 0.0:
		_shimmer = maxf(0.0, _shimmer - dt * 2.4)
	if not motion_enabled and _shimmer <= 0.01:
		set_process(false)
	if stage_icon_canvas != null:
		stage_icon_canvas.queue_redraw()


func build(apply_ink_tab_skin: Callable, focus_ring_fn: Callable, hairline_fn: Callable) -> void:
	_apply_ink_tab_fn = apply_ink_tab_skin
	_focus_ring_fn = focus_ring_fn

	# ── 左页：器物卷目录（分类墨签 + 拥有态切换 + 4 列器物贴画墙） ──
	left_page = VBoxContainer.new()
	left_page.name = "ItemsLeftPage"
	left_page.add_theme_constant_override("separation", 6)
	add_child(left_page)

	var left_head := HBoxContainer.new()
	left_head.add_theme_constant_override("separation", 8)
	left_page.add_child(left_head)

	var bar := ColorRect.new()
	bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.78)
	bar.custom_minimum_size = Vector2(2.5, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(bar)

	var title := Label.new()
	title.name = "ItemsTitle"
	UI.set_copy(title, GameText.codex_ui("codex_items_spread.build.title_text"))
	Typography.apply(title, &"heading")
	title.add_theme_color_override("font_color", UI.INK)
	left_head.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(sp)

	tally_label = Label.new()
	tally_label.name = "ItemsTally"
	tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(tally_label, &"caption")
	tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	left_head.add_child(tally_label)


	# 分类与拥有态筛行（单行清净排布）
	var filter_row := HBoxContainer.new()
	filter_row.name = "ItemsFilterRow"
	filter_row.add_theme_constant_override("separation", 4)
	left_page.add_child(filter_row)

	category_bar = HBoxContainer.new()
	category_bar.name = "ItemsCategoryBar"
	category_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	category_bar.add_theme_constant_override("separation", 4)
	filter_row.add_child(category_bar)

	for cid: String in ItemCatalog.CATEGORY_ORDER:
		var btn := Button.new()
		btn.name = "ItemCat_" + cid
		CodexIcons.configure_seal_filter_button(
			btn,
			cid,
			String(ItemCatalog.CATEGORY_LABELS[cid]),
			whisper_show,
			whisper_hide
		)
		var cap_cid := cid
		btn.pressed.connect(func():
			if active_category != cap_cid:
				active_category = cap_cid
				sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
				_sync_filter_buttons()
				_rebuild_grid(true))
		category_bar.add_child(btn)
		category_buttons[cid] = btn

	ownership_btn = Button.new()
	ownership_btn.name = "ItemsOwnershipFilter"
	CodexIcons.configure_seal_filter_button(
		ownership_btn,
		"all",
		String(OWN_FILTER_LABELS.get("all", GameText.codex_ui("achievement_page.ready"))),
		whisper_show,
		whisper_hide,
		Color("4c6b53")
	)
	ownership_btn.pressed.connect(_cycle_ownership_filter)
	filter_row.add_child(ownership_btn)

	left_page.add_child(hairline_fn.call())

	items_scroll = OverlayScroll.new()
	items_scroll.name = "ItemsScroll"
	items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items_scroll.follow_focus = true
	left_page.add_child(items_scroll)

	var scroll_margin := MarginContainer.new()
	scroll_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_margin.add_theme_constant_override("margin_left", 2)
	scroll_margin.add_theme_constant_override("margin_right", 4)
	scroll_margin.add_theme_constant_override("margin_top", 5)
	scroll_margin.add_theme_constant_override("margin_bottom", 10)
	items_scroll.add_child(scroll_margin)

	var scroll_col := VBoxContainer.new()
	scroll_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_col.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll_col.add_theme_constant_override("separation", 10)
	scroll_margin.add_child(scroll_col)

	items_grid = GridContainer.new()
	items_grid.name = "ItemsGrid"
	items_grid.columns = 4
	items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	items_grid.add_theme_constant_override("h_separation", 8)
	items_grid.add_theme_constant_override("v_separation", 8)
	scroll_col.add_child(items_grid)

	empty_box = VBoxContainer.new()
	empty_box.name = "ItemsEmptyState"
	empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	empty_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_box.add_theme_constant_override("separation", 8)
	var empty_lbl := Label.new()
	UI.set_copy(empty_lbl, GameText.codex_ui("codex_items_spread.build.empty_lbl_text"))
	empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(empty_lbl, &"body")
	empty_lbl.add_theme_color_override("font_color", UI.MUTED)
	empty_box.add_child(empty_lbl)
	empty_reset = Button.new()
	empty_reset.name = "ItemsResetFilter"
	UI.set_copy(empty_reset, GameText.codex_ui("codex_items_spread.build.empty_reset_text"))
	empty_reset.theme_type_variation = "QuietButton"
	empty_reset.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	empty_reset.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	empty_reset.pressed.connect(func():
		active_category = "all"
		ownership_filter = "all"
		sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
		_sync_filter_buttons()
		_rebuild_grid(true))
	empty_box.add_child(empty_reset)
	empty_box.hide()
	scroll_col.add_child(empty_box)

	# ── 右页：床之间漆木花台大展 + 题铭方印 + 图标摘要 + 手记正文 + 可拉出宣纸考据夹签 ──
	right_host = Control.new()
	right_host.name = "ItemsRightHost"
	right_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right_host)

	right_page = VBoxContainer.new()
	right_page.name = "ItemsRightPage"
	right_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	right_page.add_theme_constant_override("separation", 10)
	right_page.gui_input.connect(_on_right_wheel)
	right_host.add_child(right_page)

	var head_bar := HBoxContainer.new()
	head_bar.add_theme_constant_override("separation", 4)
	head_bar.hide()
	right_page.add_child(head_bar)

	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_bar.add_child(hsp)

	prev_btn = Button.new()
	prev_btn.name = "PrevItem"
	UI.set_copy(prev_btn, "‹")
	prev_btn.custom_minimum_size = Vector2(24, 20)
	prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(prev_btn, &"heading")
	prev_btn.add_theme_font_size_override("font_size", 16)
	apply_ink_tab_skin.call(prev_btn, true)
	prev_btn.pressed.connect(func(): step_item(-1))
	head_bar.add_child(prev_btn)

	next_btn = Button.new()
	next_btn.name = "NextItem"
	UI.set_copy(next_btn, "›")
	next_btn.custom_minimum_size = Vector2(24, 20)
	next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(next_btn, &"heading")
	next_btn.add_theme_font_size_override("font_size", 16)
	apply_ink_tab_skin.call(next_btn, true)
	next_btn.pressed.connect(func(): step_item(1))
	head_bar.add_child(next_btn)

	# 床之间花台展窗（224×98 2× NEAREST 和风漆木花台 + 96×96 3× 器物主图）
	stage_frame = Control.new()
	stage_frame.name = "ItemStageFrame"
	stage_frame.custom_minimum_size = Vector2(0, 196)
	stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_frame.clip_contents = true
	stage_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_frame.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				pulse_active_item()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_on_right_wheel(event))
	stage_frame.mouse_entered.connect(func():
		_stage_hovered = true
		if stage_mount_overlay != null:
			stage_mount_overlay.queue_redraw())
	stage_frame.mouse_exited.connect(func():
		_stage_hovered = false
		if stage_mount_overlay != null:
			stage_mount_overlay.queue_redraw())
	right_page.add_child(stage_frame)

	stage_bg_rect = TextureRect.new()
	stage_bg_rect.name = "ItemPedestalBackdrop"
	stage_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stage_bg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	stage_bg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_frame.add_child(stage_bg_rect)

	stage_icon_canvas = Control.new()
	stage_icon_canvas.name = "ItemShowcaseCanvas"
	stage_icon_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_icon_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage_icon_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_icon_canvas.draw.connect(_draw_stage_item)
	stage_frame.add_child(stage_icon_canvas)

	rubbing_overlay = InteractiveLayer.CodexRubbingOverlay.new()
	rubbing_overlay.motion_enabled = motion_enabled
	rubbing_overlay.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	stage_frame.add_child(rubbing_overlay)

	stage_mount_overlay = Control.new()
	stage_mount_overlay.name = "ItemStageMountCorners"
	stage_mount_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_mount_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_mount_overlay.draw.connect(func():
		BookChrome.draw_stage_mount_corners(stage_mount_overlay)
		if _stage_hovered and stage_mount_overlay.size.x > 40.0:
			stage_mount_overlay.draw_rect(Rect2(14.0, 0.0, stage_mount_overlay.size.x - 28.0, 1.5), Color(1.0, 0.97, 0.88, 0.42)))
	stage_frame.add_child(stage_mount_overlay)

	# 题铭区：大号器名 + 手刻方印 + 卷角木印直达行囊/商铺/锻坊/远征
	var title_block := VBoxContainer.new()
	title_block.add_theme_constant_override("separation", 6)
	right_page.add_child(title_block)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	title_block.add_child(head_row)

	name_label = Label.new()
	name_label.name = "ItemDetailName"
	Typography.apply(name_label, &"display")
	name_label.add_theme_color_override("font_color", Color("2c231b"))
	head_row.add_child(name_label)

	hanko_seal = MarginSlip.HankoSeal.new()
	hanko_seal.name = "ItemHankoSeal"
	head_row.add_child(hanko_seal)

	var nsp := Control.new()
	nsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(nsp)

	jump_btn = Button.new()
	jump_btn.name = "ItemSystemJump"
	jump_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	CodexIcons.configure_wooden_stamp_button(
		jump_btn, "bag",
		GameText.codex_ui("codex_items_spread.build.jump_btn_text"),
		whisper_show, whisper_hide)
	jump_btn.pressed.connect(_trigger_system_jump)
	head_row.add_child(jump_btn)

	summary_bar = MarginSlip.IconSummaryBar.new()
	summary_bar.name = "ItemSummaryBar"
	summary_bar.whisper_show = whisper_show
	summary_bar.whisper_hide = whisper_hide
	title_block.add_child(summary_bar)

	var details := Facts.scroll_body(right_page)
	story_label = Label.new()
	story_label.name = "ItemStoryText"
	Facts.style_story(story_label)
	details.add_child(story_label)

	# 战利品掉落魔物 / 区域来源（常驻右页正文下方，一目了然并可直跳魔物卷/地志卷）
	drop_source_box = VBoxContainer.new()
	drop_source_box.name = "ItemDropSourceBox"
	drop_source_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop_source_box.add_theme_constant_override("separation", 6)
	drop_source_box.hide()
	var ds_pad := MarginContainer.new()
	ds_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds_pad.add_theme_constant_override("margin_top", 8)
	ds_pad.add_theme_constant_override("margin_right", 24)
	ds_pad.add_child(drop_source_box)
	details.add_child(ds_pad)
	drop_source_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))
	drop_source_row = HFlowContainer.new()
	drop_source_row.name = "ItemDropSourceRow"
	drop_source_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	drop_source_row.add_theme_constant_override("h_separation", 8)
	drop_source_row.add_theme_constant_override("v_separation", 4)
	drop_source_box.add_child(drop_source_row)

	# 可拉出半透明宣纸考据夹签（承载 detail_facts）
	margin_slip = MarginSlip.new()
	margin_slip.name = "ItemsMarginSlip"
	margin_slip.set_motion_enabled(motion_enabled)
	margin_slip.whisper_show = whisper_show
	margin_slip.whisper_hide = whisper_hide
	margin_slip.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	right_host.add_child(margin_slip)

	var slip_box := margin_slip.get_content_box()
	var slip_head := Label.new()
	UI.set_copy(slip_head, GameText.codex_ui("codex_v9.slip.items"))
	Typography.apply(slip_head, &"section")
	slip_head.add_theme_font_size_override("font_size", 12)
	slip_head.add_theme_color_override("font_color", UI.SEAL)
	slip_box.add_child(slip_head)
	slip_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.18)))
	detail_facts = Facts.new()
	slip_box.add_child(detail_facts)

	colophon_box = VBoxContainer.new()
	colophon_box.name = "ItemColophonBox"
	colophon_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colophon_box.add_theme_constant_override("separation", 6)
	colophon_box.hide()
	slip_box.add_child(colophon_box)

	colophon_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))

	osuzu_note_label = Label.new()
	osuzu_note_label.name = "ItemOsuzuNote"
	osuzu_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	osuzu_note_label.add_theme_constant_override("line_spacing", 4)
	Typography.apply(osuzu_note_label, &"caption")
	osuzu_note_label.add_theme_font_size_override("font_size", 11)
	osuzu_note_label.add_theme_color_override("font_color", Color("665643"))
	osuzu_note_label.hide()
	colophon_box.add_child(osuzu_note_label)

	colophon_row = HFlowContainer.new()
	colophon_row.name = "ItemColophonRow"
	colophon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colophon_row.add_theme_constant_override("h_separation", 8)
	colophon_row.add_theme_constant_override("v_separation", 4)
	colophon_box.add_child(colophon_row)

	_sync_filter_buttons()


func bind_whisper(show_fn: Callable, hide_fn: Callable) -> void:
	whisper_show = show_fn
	whisper_hide = hide_fn
	if margin_slip != null:
		margin_slip.whisper_show = show_fn
		margin_slip.whisper_hide = hide_fn
	if summary_bar != null:
		summary_bar.whisper_show = show_fn
		summary_bar.whisper_hide = hide_fn


func layout_pages(lp: Rect2, rp: Rect2) -> void:
	if left_page != null:
		left_page.position = lp.position
		left_page.size = lp.size
	if right_host != null:
		right_host.position = rp.position
		right_host.size = rp.size


func get_right_page() -> Control:
	return right_page


func current_entry_id() -> String:
	return active_item_id


func is_full_mastery() -> bool:
	var c := ItemCatalog.summary_counts(_entries)
	return int(c.total) > 0 and int(c.collected) >= int(c.total)


func play_hanko_stamp(animated := true) -> void:
	if hanko_seal != null:
		hanko_seal.play_stamp_in(animated)


func tuck_margin_slip(emit_audio := false) -> bool:
	if margin_slip != null and margin_slip.is_open:
		margin_slip.set_open(false, emit_audio)
		return true
	return false


func close_margin_slip_if_open() -> bool:
	return tuck_margin_slip(true)


func focus_featured() -> void:
	for rarity_pref in ["epic", "rare", "uncommon"]:
		for e: Dictionary in _entries:
			if String(e.id) != active_item_id and bool(e.collected) and String(e.get("rarity", "")) == rarity_pref:
				focus_item(String(e.id), true)
				return
	for e: Dictionary in _entries:
		if String(e.id) != active_item_id and bool(e.collected):
			focus_item(String(e.id), true)
			return


func focus_featured_item() -> void:
	focus_featured()


func loupe_inspect(global_pos: Vector2) -> Dictionary:
	if stage_frame != null:
		var sr := stage_frame.get_global_rect()
		if sr.has_point(global_pos):
			var ent := _active_entry()
			if not ent.is_empty():
				var tex := UIIcons.item_at(String(ent.icon_id), 96)
				var unowned := String(ent.state) == CodexContract.STATE_UNOWNED
				return {
					"texture": tex,
					"region": Rect2(Vector2.ZERO, tex.get_size()) if tex != null else Rect2(),
					"stage_rect": Rect2(sr.position - global_position, sr.size),
					"zoom": 1.85,
					"modulate": Color(0.24, 0.19, 0.14, 0.56) if unowned else Color.WHITE,
					"clue": String(ent.source) if unowned else "",
					"bg_color": Color("ebe2cf"),
				}
	# Also magnify any hovered left-page item tile!
	for ent: Dictionary in _visible_entries:
		var iid := String(ent.id)
		if not _tile_buttons.has(iid):
			continue
		var btn: Control = _tile_buttons[iid]
		if not is_instance_valid(btn) or not btn.visible:
			continue
		var br := btn.get_global_rect()
		if br.has_point(global_pos):
			var tex := UIIcons.item_at(String(ent.icon_id), 96)
			var unowned := String(ent.state) == CodexContract.STATE_UNOWNED
			return {
				"texture": tex,
				"region": Rect2(Vector2.ZERO, tex.get_size()) if tex != null else Rect2(),
				"stage_rect": Rect2(br.position - global_position, br.size),
				"zoom": 1.45,
				"modulate": Color(0.24, 0.19, 0.14, 0.56) if unowned else Color.WHITE,
				"clue": String(ent.source) if unowned else "",
				"bg_color": Color("f3ead7"),
			}
	return {}


func set_available_jumps(jumps: Dictionary) -> void:
	available_jumps = jumps.duplicate()
	if not active_item_id.is_empty():
		_refresh_detail()


func set_daylight(value: Vector3) -> void:
	daylight = value
	if not active_item_id.is_empty():
		_refresh_detail()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if margin_slip != null:
		margin_slip.set_motion_enabled(enabled)
	if rubbing_overlay != null:
		rubbing_overlay.motion_enabled = enabled
	if not enabled:
		_shimmer = 0.0
	_sync_process()
	if stage_icon_canvas != null:
		stage_icon_canvas.queue_redraw()


func render(next_pres: Dictionary, force := false) -> void:
	_presentation = next_pres
	_entries = ItemCatalog.resolve_entries(_presentation)
	var sig := _compute_sig()
	if not force and sig == _last_render_sig and not _tile_buttons.is_empty():
		return
	_last_render_sig = sig
	var counts := ItemCatalog.summary_counts(_entries)
	if tally_label != null:
		UI.set_copy(tally_label, "%d / %d" % [int(counts.collected), int(counts.total)])
	_rebuild_grid(false)


func _compute_sig() -> String:
	var parts: Array[String] = [active_category, ownership_filter, active_item_id]
	for e: Dictionary in _entries:
		parts.append("%s:%s:%d" % [String(e.id), String(e.state), int(e.qty)])
	return "|".join(parts)


func focus_item(item_id: String, animated := false) -> void:
	if item_id.is_empty():
		return
	# Support bag keys like "item:sandglass" / "mat:wood" / "oil:whetstone" / "ins:..." or raw ids
	var target_id := item_id
	if target_id.begins_with("item:") or target_id.begins_with("mat:"):
		target_id = target_id.get_slice(":", 1)
	elif target_id.begins_with("oil:"):
		target_id = "oil_" + target_id.get_slice(":", 1)
	elif target_id.begins_with("ins_"):
		pass
	var matched := false
	for e: Dictionary in _entries:
		if String(e.id) == target_id or String(e.get("icon_id", "")) == target_id:
			target_id = String(e.id)
			matched = true
			break
	if not matched:
		return
	if active_category != "all" or ownership_filter != "all":
		active_category = "all"
		ownership_filter = "all"
		_sync_filter_buttons()
		_rebuild_grid(false)
	select_item(target_id, animated)


func select_item(item_id: String, animated := true) -> void:
	if item_id.is_empty():
		return
	var prev_idx := _visible_index_of(active_item_id)
	var next_idx := _visible_index_of(item_id)
	var dir := -1 if (prev_idx >= 0 and next_idx >= 0 and next_idx < prev_idx) else 1
	active_item_id = item_id
	tuck_margin_slip()
	_shimmer = 0.0
	_last_render_sig = _compute_sig()
	_sync_selected_tiles()
	_refresh_detail()
	_last_render_sig = _compute_sig()
	_scroll_to_active()
	if animated:
		var ent := _active_entry()
		var unowned := String(ent.get("state", "")) == CodexContract.STATE_UNOWNED
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP if unowned else CodexContract.SOUND_PAGE_FLIP)
		page_flipped.emit(dir)


func step_entry(delta: int) -> void:
	if _visible_entries.size() <= 1:
		return
	var idx := _visible_index_of(active_item_id)
	if idx < 0:
		idx = 0
	var next_ent: Dictionary = _visible_entries[posmod(idx + delta, _visible_entries.size())]
	select_item(String(next_ent.id), true)


func step_item(delta: int) -> void:
	step_entry(delta)


func pulse_active() -> void:
	var ent := _active_entry()
	if ent.is_empty():
		return
	var st := String(ent.get("state", CodexContract.STATE_UNOWNED))
	if st == CodexContract.STATE_UNOWNED:
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
	else:
		_shimmer = 1.0
		_sync_process()
		sound_requested.emit(CodexContract.SOUND_CHIME if String(ent.get("rarity", "")) in ["rare", "epic"] else CodexContract.SOUND_INK_BRUSH)
		if stage_icon_canvas != null:
			stage_icon_canvas.queue_redraw()


func pulse_active_item() -> void:
	pulse_active()


func _cycle_ownership_filter() -> void:
	var idx := OWN_FILTERS.find(ownership_filter)
	ownership_filter = OWN_FILTERS[(idx + 1) % OWN_FILTERS.size()]
	sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
	_sync_filter_buttons()
	_rebuild_grid(true)


func _sync_filter_buttons() -> void:
	for cid in category_buttons:
		var btn: Button = category_buttons[cid]
		btn.set_pressed_no_signal(String(cid) == active_category)
		btn.queue_redraw()
	if ownership_btn != null:
		ownership_btn.set_meta("seal_icon_id", ownership_filter)
		ownership_btn.set_meta("seal_whisper", String(OWN_FILTER_LABELS.get(ownership_filter, GameText.codex_ui("achievement_page.ready"))))
		ownership_btn.set_pressed_no_signal(ownership_filter != "all")
		ownership_btn.queue_redraw()


func _matches_filters(entry: Dictionary) -> bool:
	if active_category != "all" and String(entry.category) != active_category:
		return false
	if ownership_filter == "owned":
		return bool(entry.collected)
	if ownership_filter == "unowned":
		return not bool(entry.collected)
	return true


func _rebuild_grid(reset_scroll: bool) -> void:
	if items_grid == null:
		return
	for ch in items_grid.get_children():
		items_grid.remove_child(ch)
		ch.queue_free()
	_tile_buttons.clear()
	_visible_entries.clear()

	for ent: Dictionary in _entries:
		if _matches_filters(ent):
			_visible_entries.append(ent)
			var tile := _create_item_tile(ent)
			items_grid.add_child(tile)
			_tile_buttons[String(ent.id)] = tile

	empty_box.visible = _visible_entries.is_empty()
	items_grid.visible = not _visible_entries.is_empty()
	if reset_scroll and items_scroll != null:
		items_scroll.scroll_vertical = 0

	if not _visible_entries.is_empty():
		if _visible_index_of(active_item_id) < 0:
			# 优先默认展示第一件已拥有的物品，让开卷右页即现彩绘器物
			var pick_id := String(_visible_entries[0].id)
			for ent: Dictionary in _visible_entries:
				if bool(ent.collected):
					pick_id = String(ent.id)
					break
			active_item_id = pick_id
	_sync_selected_tiles()
	_refresh_detail()
	_last_render_sig = _compute_sig()


func _create_item_tile(ent: Dictionary) -> Button:
	var iid := String(ent.id)
	var st := String(ent.state)
	var rarity := String(ent.rarity)
	var qty := int(ent.qty)
	var collected := bool(ent.collected)
	var rarity_col: Color = ItemCatalog.RARITY_COLORS.get(rarity, Color("7d6b56"))

	var btn := Button.new()
	btn.name = "ItemPlate_" + iid
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(92, 92)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func():
		if active_item_id == iid:
			pulse_active_item()
		else:
			select_item(iid, true))

	_style_item_tile(btn, st, iid == active_item_id)

	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 4
	body.offset_top = 6
	body.offset_right = -4
	body.offset_bottom = -6
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 3)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(body)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = UIIcons.item_at(String(ent.icon_id), 48)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(48, 48)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if st == CodexContract.STATE_UNOWNED:
		# 未拥：古宣墨拓柔影，一眼辨明器形而不刺眼
		icon.modulate = Color(0.24, 0.19, 0.14, 0.44)
	elif st == CodexContract.STATE_DISCOVERED:
		icon.modulate = Color(0.92, 0.88, 0.80, 0.84)
	else:
		icon.modulate = Color.WHITE
	body.add_child(icon)

	var cap := Label.new()
	cap.name = "Caption"
	UI.set_copy(cap, String(ent.name))
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(cap, &"caption")
	cap.add_theme_font_size_override("font_size", 11)
	cap.add_theme_color_override("font_color", UI.INK if st == CodexContract.STATE_OWNED else (Color("6f614e") if collected else Color("9c8f7b")))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(cap)

	var overlay := Control.new()
	overlay.name = "TileCraft"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_item_tile_craft.bind(overlay, iid, st, qty, rarity_col, int(ent.season)))
	btn.add_child(overlay)
	return btn


func _style_item_tile(btn: Button, st: String, is_sel: bool) -> void:
	var paper: Color
	if is_sel:
		paper = Color("fcf6e8")
	elif st == CodexContract.STATE_OWNED:
		paper = Color("faf3e3")
	elif st == CodexContract.STATE_DISCOVERED:
		paper = Color("f2ead7")
	else:
		paper = Color("eae1ce")
	var owned := st != CodexContract.STATE_UNOWNED
	var hover := Color("fdf8ec") if owned else Color("efe7d5")
	var shadow := 4 if is_sel else (3 if owned else 0)
	BookChrome.style_paper_tile(btn, paper, hover, _focus_ring_fn.call(2),
		Vector4(-1, -1, -1, -1), shadow, Color(0.18, 0.13, 0.08, 0.14 if is_sel else 0.09))



func _draw_item_tile_craft(ov: Control, iid: String, st: String, qty: int, rarity_col: Color, season_idx: int) -> void:
	var s := ov.size
	if s.x < 24.0 or s.y < 24.0:
		return
	var is_sel := (iid == active_item_id)
	if st == CodexContract.STATE_UNOWNED:
		# 古宣盲压四隅角痕
		var m := 5.5
		var ln := 4.5
		var c := Color(0.50, 0.40, 0.27, 0.22)
		ov.draw_line(Vector2(m, m), Vector2(m + ln, m), c, 1.0)
		ov.draw_line(Vector2(m, m), Vector2(m, m + ln), c, 1.0)
		ov.draw_line(Vector2(s.x - m, m), Vector2(s.x - m - ln, m), c, 1.0)
		ov.draw_line(Vector2(s.x - m, m), Vector2(s.x - m, m + ln), c, 1.0)
		ov.draw_line(Vector2(m, s.y - m), Vector2(m + ln, s.y - m), c, 1.0)
		ov.draw_line(Vector2(m, s.y - m), Vector2(m, s.y - m - ln), c, 1.0)
		ov.draw_line(Vector2(s.x - m, s.y - m), Vector2(s.x - m - ln, s.y - m), c, 1.0)
		ov.draw_line(Vector2(s.x - m, s.y - m), Vector2(s.x - m, s.y - m - ln), c, 1.0)
	else:
		ov.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.82))
		# 左上品阶矿彩微点
		ov.draw_circle(Vector2(9.0, 9.0), 2.5, rarity_col, true, -1, true)
		if season_idx >= 0:
			var scols: Array[Color] = [Color("c46478"), Color("4a8a63"), Color("c46a32"), Color("4d789e")]
			ov.draw_circle(Vector2(16.0, 9.0), 2.0, scols[clampi(season_idx, 0, 3)], true, -1, true)
		# 右上持有数量或「曾」印
		var f := Typography.CAPTION
		if st == CodexContract.STATE_OWNED and qty > 0:
			var qtxt := "99+" if qty > 99 else ("×%d" % qty)
			var tw := Typography.text_width(f, qtxt, 9)
			Typography.draw_text(ov, f, Vector2(s.x - tw - 6.0, 12.5), qtxt, 9, Color("635442"))
		elif st == CodexContract.STATE_DISCOVERED:
			var tw := Typography.text_width(f, GameText.codex_ui("codex_items_spread.draw_item_tile_craft.tw"), 9)
			Typography.draw_text(ov, f, Vector2(s.x - tw - 6.0, 12.5), GameText.codex_ui("codex_items_spread.draw_item_tile_craft.tw"), 9, Color("9a8668"))
	if is_sel:
		ov.draw_rect(Rect2(12.0, s.y - 2.5, maxf(4.0, s.x - 24.0), 2.5), UI.SEAL)


func _sync_selected_tiles() -> void:
	for ent: Dictionary in _visible_entries:
		var iid := String(ent.id)
		if not _tile_buttons.has(iid):
			continue
		var btn: Button = _tile_buttons[iid]
		_style_item_tile(btn, String(ent.state), iid == active_item_id)
		var ov := btn.get_node_or_null("TileCraft")
		if ov != null:
			(ov as Control).queue_redraw()


func _scroll_to_active() -> void:
	if items_scroll == null or active_item_id.is_empty():
		return
	call_deferred("_scroll_to_active_now", active_item_id)


func _scroll_to_active_now(target_id: String) -> void:
	if items_scroll == null or not _tile_buttons.has(target_id):
		return
	var btn: Control = _tile_buttons[target_id]
	if is_instance_valid(btn) and btn.visible and items_scroll.is_ancestor_of(btn):
		items_scroll.ensure_control_visible(btn)


func _active_entry() -> Dictionary:
	for ent: Dictionary in _entries:
		if String(ent.id) == active_item_id:
			return ent
	if not _visible_entries.is_empty():
		return _visible_entries[0]
	return {}


func _visible_index_of(item_id: String) -> int:
	for i in _visible_entries.size():
		if String(_visible_entries[i].id) == item_id:
			return i
	return -1


func _refresh_detail() -> void:
	var ent := _active_entry()
	prev_btn.disabled = _visible_entries.size() <= 1
	next_btn.disabled = _visible_entries.size() <= 1
	if ent.is_empty():
		UI.set_copy(name_label, GameText.codex_ui("codex_items_spread.refresh_detail.name_label_text"))
		detail_facts.set_facts([])
		jump_btn.hide()
		return

	var st := String(ent.state)
	var rarity := String(ent.rarity)
	var qty := int(ent.qty)
	var unowned := (st == CodexContract.STATE_UNOWNED)
	var cat_name := String(ItemCatalog.CATEGORY_LABELS.get(String(ent.category), GameText.codex_ui("codex_items_spread.refresh_detail.cat_name")))
	var rar_name := String(ItemCatalog.RARITY_LABELS.get(rarity, GameText.codex_ui("codex_items_spread.refresh_detail.rar_name")))

	stage_bg_rect.texture = _pedestal_texture(st, rarity)
	stage_icon_canvas.queue_redraw()
	_sync_process()

	UI.set_copy(name_label, String(ent.name))
	name_label.add_theme_color_override("font_color", Color("6b5e4c") if unowned else Color("2c231b"))

	# 情境卷角木印（持有优先行囊，未拥有直达获取处；按当前宿主支持页面动态显隐）
	var target_jump := _resolve_jump_target(ent)
	jump_btn.visible = not target_jump.is_empty()
	if jump_btn.visible:
		jump_btn.set_meta("stamp_icon_id", "neighbors" if target_jump == "camp" else target_jump)
		match target_jump:
			"bag":
				jump_btn.set_meta("stamp_whisper", GameText.codex_ui("codex_items_spread.build.jump_btn_text"))
			"shop":
				jump_btn.set_meta("stamp_whisper", GameText.codex_ui("codex_items_spread.refresh_detail.jump_btn_text"))
			"forge":
				jump_btn.set_meta("stamp_whisper", GameText.codex_ui("codex_items_spread.refresh_detail.jump_btn_text_2"))
			"expedition":
				jump_btn.set_meta("stamp_whisper", GameText.codex_ui("codex_regions_spread.build.expedition_btn_text"))
			"camp":
				jump_btn.set_meta("stamp_whisper", GameText.codex_ui("codex_v10.whisper.camp_visit"))
		jump_btn.queue_redraw()

	var status := GameText.codex_ui("codex_items_spread.refresh_detail" if st == CodexContract.STATE_OWNED else ("codex_items_spread.create_item_tile" if st == CodexContract.STATE_DISCOVERED else "codex_items_spread.create_item_tile_2"))
	var sell_u := int(ent.get("sell_unit", 0))
	var buy_b := int(ent.get("buy_base", 0))
	var price := GameText.codex_ui("codex_items_spread.refresh_detail.text_3" if String(ent.id) == "metal" else "codex_items_spread.refresh_detail_2")
	if sell_u > 0:
		price = GameText.codex_ui("codex_items_spread.refresh_detail.text", true) % sell_u
	elif buy_b > 0:
		price = GameText.codex_ui("codex_items_spread.refresh_detail.text_2", true) % buy_b
	var facts: Array = [
		["category", GameText.codex_ui("fact.category"), cat_name],
		["rarity", GameText.codex_ui("codex_items_spread.build"), rar_name],
		["qty", GameText.codex_ui("codex_items_spread.build_2"), str(qty)],
		["value", GameText.codex_ui("codex_items_spread.build_3"), price],
		["status", GameText.codex_ui("fact.status"), status],
	]
	var season_val := String(ent.get("season_tag", ""))
	if not season_val.is_empty():
		facts.append(["season_tag", GameText.codex_ui("fact.season"), season_val])
	var desc := CopyCatalog.item_desc_for_rich_text(String(ent.id), String(ent.desc))
	var notes: Array = [
		["effect", GameText.codex_ui("fact.effect"), desc if not desc.is_empty() else String(ent.short)],
		["source", GameText.codex_ui("fact.source"), String(ent.source)],
	]
	var extra_val := String(ent.get("extra_meta", ""))
	if not extra_val.is_empty():
		notes.append(["extra_meta", GameText.codex_ui("fact.other"), extra_val])
	detail_facts.set_facts(facts, notes)
	if hanko_seal != null:
		var seal_tone := "seal" if st == CodexContract.STATE_OWNED else ("moss" if st == CodexContract.STATE_DISCOVERED else "muted")
		hanko_seal.set_seal(status, seal_tone)
	if summary_bar != null:
		var rarity_col: Color = ItemCatalog.RARITY_COLORS.get(rarity, Color("7d6b56"))
		var clean_price := price.strip_edges()
		if sell_u > 0:
			clean_price = GameText.codex_ui("codex_v9.price.sell", true) % sell_u
		elif buy_b > 0:
			clean_price = GameText.codex_ui("codex_v9.price.buy", true) % buy_b
		var s_items: Array = [
			{"icon": "rarity", "value": rar_name, "whisper": GameText.codex_ui("codex_v9.whisper.rarity"), "accent": rarity_col},
			{"icon": "qty", "value": "×%d" % qty, "whisper": GameText.codex_ui("codex_v9.whisper.qty"), "accent": Color("4c6b53") if qty > 0 else Color("8a7c68")},
			{"icon": "coin", "value": clean_price, "whisper": GameText.codex_ui("codex_v9.whisper.price"), "accent": Color("9a722d")},
		]
		var stag := String(ent.get("season_tag", ""))
		if not stag.is_empty():
			s_items.append({"icon": "season", "value": stag, "whisper": GameText.codex_ui("codex_v9.whisper.season"), "accent": Color("a64253")})
		if bool(ent.get("displayable", false)):
			s_items.append({"icon": "display", "value": GameText.codex_ui("codex_v10.whisper.displayable"), "whisper": GameText.codex_ui("codex_v10.meta.displayable"), "accent": Color("8e6a32")})
		summary_bar.set_items(s_items)
	_refresh_item_colophon(ent)
	if rubbing_overlay != null:
		rubbing_overlay.configure(unowned, String(ent.source))
	if story_label != null:
		var main_body := desc.strip_edges()
		if main_body.is_empty():
			main_body = String(ent.short).strip_edges()
		if main_body.is_empty():
			main_body = String(ent.source).strip_edges()
		UI.set_copy(story_label, main_body)
		story_label.visible = not main_body.is_empty()
		story_label.add_theme_color_override("font_color", Color("7a6c59") if unowned else Color("3f3326"))


func _resolve_jump_target(ent: Dictionary) -> String:
	var st := String(ent.get("state", CodexContract.STATE_UNOWNED))
	var preferred := String(ent.get("jump", ""))
	if st == CodexContract.STATE_OWNED and bool(available_jumps.get("bag", false)):
		return "bag"
	if not preferred.is_empty() and bool(available_jumps.get(preferred, false)):
		return preferred
	if bool(available_jumps.get("bag", false)):
		return "bag"
	return ""


func _trigger_system_jump() -> void:
	var ent := _active_entry()
	if ent.is_empty():
		return
	var target := _resolve_jump_target(ent)
	if target.is_empty():
		return
	sound_requested.emit(CodexContract.SOUND_WOOD)
	match target:
		"bag":
			bag_requested.emit(String(ent.id))
		"shop":
			var tab := "daily" if (int(ent.get("season", -1)) >= 0 or String(ent.category) == "curios") else "staples"
			shop_requested.emit(tab)
		"forge":
			var st_key := "oils" if String(ent.kind) == "oil" else ("inscriptions" if String(ent.kind) == "inscription" else "smelt")
			forge_requested.emit(st_key)
		"expedition":
			expedition_requested.emit()
		"camp":
			camp_neighbor_requested.emit(String(ent.get("giver_npc", "")))


func _refresh_item_colophon(ent: Dictionary) -> void:
	if colophon_box == null or colophon_row == null:
		return
	for ch in colophon_row.get_children():
		colophon_row.remove_child(ch)
		ch.queue_free()
	var osuzu := String(ent.get("osuzu_note", "")).strip_edges()
	var show_osuzu := not osuzu.is_empty() and bool(ent.get("collected", false))
	if osuzu_note_label != null:
		osuzu_note_label.visible = show_osuzu
		UI.set_copy(osuzu_note_label, CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.osuzu_note"), CopyFormat.quote(osuzu)) if show_osuzu else "")
	var has_links := false
	var giver_id := String(ent.get("giver_npc", ""))
	if not giver_id.is_empty():
		var gname := String(GameplayCatalog.neighbor(giver_id).get("name", ""))
		if not gname.is_empty():
			colophon_row.add_child(Facts.create_colophon_link(
				CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.giver"), gname),
				"ItemGiver_" + giver_id,
				_apply_ink_tab_fn,
				func():
					sound_requested.emit(CodexContract.SOUND_WOOD)
					neighbor_codex_requested.emit(giver_id)
			))
			has_links = true
	var fav_id := String(ent.get("fav_recipient", ""))
	if not fav_id.is_empty() and fav_id != giver_id:
		var fname := String(GameplayCatalog.neighbor(fav_id).get("name", ""))
		if not fname.is_empty():
			colophon_row.add_child(Facts.create_colophon_link(
				CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.fav"), fname),
				"ItemFav_" + fav_id,
				_apply_ink_tab_fn,
				func():
					sound_requested.emit(CodexContract.SOUND_WOOD)
					neighbor_codex_requested.emit(fav_id)
			))
			has_links = true
	var fest_id := String(ent.get("festival_id", ""))
	if not fest_id.is_empty():
		var fest_name := CampNpcFestivals.festival_name(fest_id)
		if not fest_name.is_empty():
			colophon_row.add_child(Facts.create_colophon_link(
				CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.festival"), fest_name),
				"ItemFest_" + fest_id,
				_apply_ink_tab_fn,
				func():
					sound_requested.emit(CodexContract.SOUND_WOOD)
					almanac_occasion_requested.emit(fest_id)
			))
			has_links = true
	var drop_sources := ExpeditionDrops.sources_for_item(String(ent.get("id", "")))
	if drop_source_row != null:
		for ch in drop_source_row.get_children():
			drop_source_row.remove_child(ch)
			ch.queue_free()
	var has_page_drops := false
	for src: Dictionary in drop_sources:
		if String(src.get("kind", "")) == "monster":
			var vis := String(src.get("visual", ""))
			var mname := String(src.get("name", vis))
			var is_boss := bool(src.get("boss", false))
			var key := "codex_v10.colophon.drop_boss" if is_boss else "codex_v10.colophon.drop_monster"
			var cb := func():
				sound_requested.emit(CodexContract.SOUND_WOOD)
				monster_codex_requested.emit(vis)
			var col := Color("8d3525") if is_boss else Color("5c4835")
			colophon_row.add_child(Facts.create_colophon_link(CopyFormat.meta(GameText.codex_ui(key), mname), "ItemDropMonster_" + vis, _apply_ink_tab_fn, cb, null, col))
			if drop_source_row != null:
				drop_source_row.add_child(Facts.create_colophon_link(CopyFormat.meta(GameText.codex_ui(key), mname), "PageDropMonster_" + vis, _apply_ink_tab_fn, cb, null, col))
				has_page_drops = true
			has_links = true
		elif String(src.get("kind", "")) == "regional":
			var reg_idx := int(src.get("region", -1))
			if reg_idx >= 0 and reg_idx < GameData.REGIONS.size():
				var reg_name := String(GameData.REGIONS[reg_idx].name)
				var rcb := func():
					sound_requested.emit(CodexContract.SOUND_WOOD)
					region_codex_requested.emit(reg_idx)
				colophon_row.add_child(Facts.create_colophon_link(CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.drop_region"), reg_name), "ItemDropRegion_%d" % reg_idx, _apply_ink_tab_fn, rcb, null, Color("3f5e5c")))
				if drop_source_row != null:
					drop_source_row.add_child(Facts.create_colophon_link(CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.drop_region"), reg_name), "PageDropRegion_%d" % reg_idx, _apply_ink_tab_fn, rcb, null, Color("3f5e5c")))
					has_page_drops = true
				has_links = true
	var src_text := String(ent.get("source", "")).strip_edges()
	if not has_page_drops and String(ent.get("category", "")) == "spoils" and not src_text.is_empty():
		var slbl := Label.new()
		UI.set_copy(slbl, CopyFormat.meta(GameText.codex_ui("fact.source"), src_text))
		Typography.apply(slbl, &"caption", 11)
		slbl.add_theme_color_override("font_color", Color("6f5b46"))
		if drop_source_row != null:
			drop_source_row.add_child(slbl)
			has_page_drops = true
		else:
			colophon_row.add_child(slbl)
		has_links = true
	if drop_source_box != null:
		drop_source_box.visible = has_page_drops
	colophon_row.visible = has_links
	colophon_box.visible = show_osuzu or has_links


func _draw_stage_item() -> void:
	if stage_icon_canvas == null:
		return
	var s := stage_icon_canvas.size
	if s.x < 48.0 or s.y < 48.0:
		return
	var ent := _active_entry()
	if ent.is_empty():
		return
	var tex := UIIcons.item_at(String(ent.icon_id), 96)
	if tex == null:
		return
	var st := String(ent.state)
	var unowned := (st == CodexContract.STATE_UNOWNED)
	var rarity_col: Color = ItemCatalog.RARITY_COLORS.get(String(ent.rarity), Color("7d6b56"))
	var cx := roundf(s.x * 0.5)
	var bob := roundf(sin(_elapsed * 2.1) * 1.5) if (motion_enabled and st == CodexContract.STATE_OWNED) else 0.0
	var icon_sz := 96.0 # 32×32 @ 3× 整数近邻放大
	var draw_pos := Vector2(roundf(cx - icon_sz * 0.5), roundf(s.y * 0.44 - icon_sz * 0.5 + bob))

	# 器物在木花台上的柔和接触投影
	var shadow_alpha := 0.14 if unowned else 0.28
	stage_icon_canvas.draw_rect(Rect2(roundf(cx - 28.0), roundf(s.y * 0.72), 56.0, 4.0), Color(0.08, 0.05, 0.03, shadow_alpha))
	stage_icon_canvas.draw_rect(Rect2(roundf(cx - 20.0), roundf(s.y * 0.72 + 1.0), 40.0, 2.0), Color(0.06, 0.04, 0.02, shadow_alpha * 1.2))

	if not unowned and String(ent.rarity) in ["rare", "epic"]:
		var glow_a := (0.14 if String(ent.rarity) == "epic" else 0.09) + _shimmer * 0.14
		stage_icon_canvas.draw_circle(Vector2(cx, s.y * 0.44), 48.0, Color(rarity_col.r, rarity_col.g, rarity_col.b, glow_a))

	var tint := Color(0.24, 0.19, 0.14, 0.46) if unowned else (Color(0.92, 0.88, 0.80, 0.86) if st == CodexContract.STATE_DISCOVERED else Color.WHITE)
	stage_icon_canvas.draw_texture_rect(tex, Rect2(draw_pos, Vector2(icon_sz, icon_sz)), false, tint)

	if _shimmer > 0.01:
		var sx := lerpf(draw_pos.x, draw_pos.x + icon_sz, 1.0 - _shimmer)
		stage_icon_canvas.draw_rect(Rect2(sx - 6.0, draw_pos.y + 4.0, 12.0, icon_sz - 8.0), Color(1.0, 0.97, 0.84, sin(PI * _shimmer) * 0.28))


static func _pedestal_texture(st: String, rarity: String) -> ImageTexture:
	var key := "%s|%s" % [st, rarity]
	if _stage_bg_cache.has(key):
		return _stage_bg_cache[key]
	var img := Image.create(STAGE_W, STAGE_H, false, Image.FORMAT_RGBA8)
	var unowned := (st == CodexContract.STATE_UNOWNED)
	var wall_top := Color("e6dcc8") if unowned else Color("dfd2b8")
	var wall_bot := Color("f0e7d4") if unowned else Color("ede2ca")
	var floor_y := 68
	for y in range(floor_y):
		var t := float(y) / float(maxi(1, floor_y - 1))
		var band := floorf(t * 5.0) / 5.0
		img.fill_rect(Rect2i(0, y, STAGE_W, 1), wall_top.lerp(wall_bot, band))

	# 暖和风床之间障子格暗纹（两翼极轻木棂，中央大面积留白聚焦器物）
	var grid_col := Color("cfc2a8") if unowned else Color("c9b99c")
	for sx in [18, 36, STAGE_W - 37, STAGE_W - 19]:
		img.fill_rect(Rect2i(sx, 8, 1, floor_y - 12), grid_col)
	for sy in [22, 44]:
		img.fill_rect(Rect2i(8, sy, 36, 1), grid_col)
		img.fill_rect(Rect2i(STAGE_W - 44, sy, 36, 1), grid_col)

	# 器物背后浅暖圆光晕（和风丸窗意象）
	var cx := STAGE_W / 2
	var cy := 44
	var halo_col := Color("f6eedc") if unowned else Color("f8f1df")
	for dy in range(-28, 29):
		for dx in range(-28, 29):
			if dx * dx + dy * dy <= 28 * 28:
				var px := cx + dx
				var py := cy + dy
				if px >= 0 and px < STAGE_W and py >= 0 and py < floor_y:
					var dst := img.get_pixel(px, py)
					img.set_pixel(px, py, dst.lerp(halo_col, 0.45))

	# 榻榻米/木案底台
	var desk_hi := Color("d6c9b0") if unowned else Color("b59b78")
	var desk_lo := Color("c9bba0") if unowned else Color("8c7150")
	img.fill_rect(Rect2i(0, floor_y, STAGE_W, 1), desk_hi.darkened(0.12))
	for y in range(floor_y + 1, STAGE_H):
		var t := float(y - floor_y) / float(maxi(1, STAGE_H - floor_y))
		img.fill_rect(Rect2i(0, y, STAGE_W, 1), desk_hi.lerp(desk_lo, floorf(t * 3.0) / 3.0))

	# 中央黑胡桃木雕花台（花台托座）
	var dais_w := 92
	var dx0 := cx - dais_w / 2
	var dais_top := floor_y - 4
	var dais_col := Color("b0a189") if unowned else Color("543b29")
	var dais_hi := Color("c7b9a1") if unowned else Color("78583e")
	var dais_dk := Color("94856e") if unowned else Color("332217")
	img.fill_rect(Rect2i(dx0, dais_top, dais_w, 7), dais_col)
	img.fill_rect(Rect2i(dx0, dais_top, dais_w, 1), dais_hi)
	img.fill_rect(Rect2i(dx0 + 2, dais_top + 6, dais_w - 4, 2), dais_dk)
	# 花台左右短足
	img.fill_rect(Rect2i(dx0 + 6, dais_top + 7, 7, 5), dais_dk)
	img.fill_rect(Rect2i(dx0 + dais_w - 13, dais_top + 7, 7, 5), dais_dk)
	# 秘珍品阶花台细金线点缀
	if not unowned and rarity == "epic":
		img.fill_rect(Rect2i(dx0 + 4, dais_top + 2, dais_w - 8, 1), Color("d9b25f"))
	elif not unowned and rarity == "rare":
		img.fill_rect(Rect2i(dx0 + 6, dais_top + 2, dais_w - 12, 1), Color("8cb0cc"))

	# 极柔和微凹内阴
	img.fill_rect(Rect2i(0, 0, STAGE_W, 2), Color(0.14, 0.10, 0.06, 0.14))
	img.fill_rect(Rect2i(0, STAGE_H - 1, STAGE_W, 1), Color(1.0, 0.98, 0.92, 0.42))

	var tex := ImageTexture.create_from_image(img)
	_stage_bg_cache[key] = tex
	return tex


func _on_right_wheel(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or not event.pressed:
		return
	var mb := event as InputEventMouseButton
	if mb.button_index != MOUSE_BUTTON_WHEEL_DOWN and mb.button_index != MOUSE_BUTTON_WHEEL_UP:
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_wheel_ms < WHEEL_COOLDOWN_MS:
		return
	_last_wheel_ms = now_ms
	step_item(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	accept_event()


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_stage_bg_cache.clear()
