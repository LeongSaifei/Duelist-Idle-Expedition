extends Control

const Facts = preload("res://scripts/views/codex/codex_fact_table.gd")
var detail_facts: Facts
## 「岁时卷」纯净四目观天岁时图录 · 左目右鉴对开组件（Codex 8.0）
## 与魔物 / 人物 / 邻里 / 器物 / 地志五卷 100% 同构：
##   - 左页四目清净墨签（天象 12 / 锋面 5 / 节气 24 / 节庆 12，共 53 枚岁时印），四目皆零滚动一屏展印
##     其中二十四节气按春夏秋冬 4 行 × 6 枚圆形像素章整齐排布
##   - 右页为 224×98 时令浮世绘景窗（2× NEAREST）+ 居中 3× 朱印特写 + 邂逅条件（未遇亦明示）+
##     天时祝福与风物札记（亲历或当令启封）

signal item_codex_requested(item_id: String)
signal sound_requested(kind: String)
signal page_flipped(dir: int)
signal spread_flipped(dir: int)
signal showcase_requested(entry: Dictionary)

const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const CodexIcons = preload("res://scripts/views/codex/codex_icons.gd")
const MarginSlip = preload("res://scripts/views/codex/codex_margin_slip.gd")
const InteractiveLayer = preload("res://scripts/views/codex/codex_interactive_layer.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const AlmanacArtHelper = preload("res://scripts/views/codex/codex_almanac_art.gd")
const ForageContract = preload("res://scripts/contracts/camp_forage_contract.gd")

const SEASON_COLORS := [Color("a64253"), Color("396b4d"), Color("b05a28"), Color("3e6282")]
const SEASON_TINTS := [Color("f5e5e7"), Color("e3efe7"), Color("f5e9db"), Color("e4edf3")]
const WHEEL_COOLDOWN_MS := 220

var left_page: VBoxContainer
var right_host: Control
var right_page: VBoxContainer
var tally_label: Label
var category_bar: HBoxContainer
var category_buttons: Dictionary = {}
var category_active_dots: Dictionary = {}
var cat_tally_label: Label
var gallery_host: VBoxContainer

# 五目容器（亦便于自动化测试直接核验结构）
var phenomena_grid: GridContainer
var rare_list: VBoxContainer
var spells_list: VBoxContainer
var terms_rows_box: VBoxContainer
var occasions_box: VBoxContainer
var festivals_grid: GridContainer
var events_grid: GridContainer

# 右页考据画页控件
var stage: AlmanacArtHelper.AlmanacShowcaseStage
var rubbing_overlay: Control
var name_label: Label
var hanko_seal: Control
var showcase_btn: Button
var summary_bar: Control
var margin_slip: MarginSlip
var colophon_box: VBoxContainer
var colophon_row: HFlowContainer
var lore_label: Label
var page_counter_label: Label
var whisper_show: Callable = Callable()
var whisper_hide: Callable = Callable()

# 兼容只读属性（供外部脚本查询状态）
var climate_chronicle := {"phenomena": [], "spells": [], "terms": [], "occasions": []}
var live_context := {"solar_term_name": "", "spell_id": "", "occasion_id": "", "active_phenomena": []}
var current_solar_term := ""
var active_category := GameCatalogView.ALMANAC_CAT_PHENOMENA
var active_entry_key := ""
var daylight := Vector3.ZERO
var motion_enabled := true

var _entries: Array[Dictionary] = []
var _cat_entries: Array[Dictionary] = []
var _tile_buttons: Dictionary = {}
var _last_render_sig := ""
var _last_wheel_ms := -1000
var _apply_ink_tab_fn: Callable
var _focus_ring_fn: Callable
var _hairline_fn: Callable
var forage_strip_btn: Button
var forage_detail_box: PanelContainer
var forage_detail_scroll: ScrollContainer
var forage_detail_label: Label
var _forage_snapshot: Dictionary = {}
var _left_page_rect: Rect2 = Rect2()


func set_forage_snapshot(snap: Dictionary) -> void:
	_forage_snapshot = snap
	if not is_instance_valid(forage_strip_btn):
		return
	var fc := int(snap.get("caught_count", 0))
	var ft := maxi(1, int(snap.get("fish_total", ForageContract.fish_pool().size())))
	var wc := int(snap.get("wood_count", 0))
	var wt := maxi(1, int(snap.get("wood_total", ForageContract.wood_finds().size())))
	UI.set_copy(forage_strip_btn, GameText.camp_ui("camp_forage.codex_strip") % [fc, ft, wc, wt])
	if is_instance_valid(forage_detail_label):
		var caught: Dictionary = snap.get("caught_species", {})
		var woods: Dictionary = snap.get("collected_woods", {})
		var fish_names: Array[String] = []
		for row in ForageContract.fish_pool():
			var fid := String(row.get("id", ""))
			fish_names.append(String(row.get("name", "")) if caught.has(fid) else "？")
		var wood_names: Array[String] = []
		for wrow in ForageContract.wood_finds():
			var wid := String(wrow.get("id", ""))
			wood_names.append(String(wrow.get("name", "")) if woods.has(wid) else "？")
		UI.set_copy(forage_detail_label, "%s\n%s" % [" ".join(fish_names), " ".join(wood_names)])


func _init() -> void:
	name = "AlmanacChronicleView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func build(apply_ink_tab_skin: Callable, focus_ring_fn: Callable, hairline_fn: Callable) -> void:
	_apply_ink_tab_fn = apply_ink_tab_skin
	_focus_ring_fn = focus_ring_fn
	_hairline_fn = hairline_fn

	# ── 左页：岁时卷目录（四目墨签 + 零滚动印谱陈列 + 当令速跳页脚） ──
	left_page = VBoxContainer.new()
	left_page.name = "AlmanacLeftPage"
	UI.set_spacing(left_page, 6)
	add_child(left_page)

	var left_head := HBoxContainer.new()
	left_head.custom_minimum_size = Vector2(0, 26)
	UI.set_spacing(left_head, 8)
	left_page.add_child(left_head)

	var bar := ColorRect.new()
	bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.78)
	bar.custom_minimum_size = Vector2(2.5, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(bar)

	var title := Label.new()
	title.name = "AlmanacTitle"
	UI.set_copy(title, GameText.codex_ui("codex_almanac_spread.build.title_text"))
	Typography.apply(title, &"heading")
	UI.set_ink(title, UI.INK)
	left_head.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(sp)

	tally_label = Label.new()
	tally_label.name = "AlmanacTally"
	tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(tally_label, &"caption")
	UI.set_ink(tally_label, Color("8a7c68"))
	left_head.add_child(tally_label)


	# 四目墨签行（天象 / 季候天气 / 节气 / 节庆）
	var filter_row := HBoxContainer.new()
	filter_row.name = "AlmanacFilterRow"
	UI.set_spacing(filter_row, 6)
	left_page.add_child(filter_row)

	category_bar = HBoxContainer.new()
	category_bar.name = "AlmanacCategoryBar"
	category_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.set_spacing(category_bar, 6)
	filter_row.add_child(category_bar)

	for cid: String in GameCatalogView.ALMANAC_CATEGORY_ORDER:
		var btn := Button.new()
		btn.name = "AlmanacCat_" + cid
		CodexIcons.configure_seal_filter_button(
			btn,
			cid,
			String(GameCatalogView.codex_almanac_category_labels()[cid]),
			whisper_show,
			whisper_hide
		)
		var cap_cid := cid
		btn.pressed.connect(func():
			if active_category != cap_cid:
				select_category(cap_cid, true))
		category_bar.add_child(btn)
		category_buttons[cid] = btn

	cat_tally_label = Label.new()
	cat_tally_label.name = "AlmanacCatTally"
	cat_tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(cat_tally_label, &"caption", 11)
	UI.set_ink(cat_tally_label, Color("8f806b"))
	filter_row.add_child(cat_tally_label)

	left_page.add_child(hairline_fn.call())

	gallery_host = VBoxContainer.new()
	gallery_host.name = "AlmanacGalleryHost"
	gallery_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.set_spacing(gallery_host, 6)
	left_page.add_child(gallery_host)

	# 五个专属零滚动印谱容器
	phenomena_grid = GridContainer.new()
	phenomena_grid.name = "PhenomenaGrid"
	phenomena_grid.columns = 4
	phenomena_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phenomena_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	phenomena_grid.add_theme_constant_override("h_separation", 8)
	phenomena_grid.add_theme_constant_override("v_separation", 8)
	gallery_host.add_child(phenomena_grid)

	rare_list = VBoxContainer.new()
	rare_list.name = "RareWeatherList"
	rare_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rare_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.set_spacing(rare_list, 8)
	rare_list.hide()
	gallery_host.add_child(rare_list)

	spells_list = VBoxContainer.new()
	spells_list.name = "SpellsList"
	spells_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.set_spacing(spells_list, 5)
	spells_list.hide()
	gallery_host.add_child(spells_list)

	terms_rows_box = VBoxContainer.new()
	terms_rows_box.name = "SolarTermsRows"
	terms_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terms_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.set_spacing(terms_rows_box, 8)
	terms_rows_box.hide()
	gallery_host.add_child(terms_rows_box)

	occasions_box = VBoxContainer.new()
	occasions_box.name = "OccasionsBox"
	occasions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	occasions_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UI.set_spacing(occasions_box, 8)
	occasions_box.hide()
	gallery_host.add_child(occasions_box)

	festivals_grid = GridContainer.new()
	festivals_grid.name = "FestivalsGrid"
	festivals_grid.columns = 4
	festivals_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	festivals_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	festivals_grid.size_flags_stretch_ratio = 2.0
	festivals_grid.add_theme_constant_override("h_separation", 8)
	festivals_grid.add_theme_constant_override("v_separation", 8)
	occasions_box.add_child(festivals_grid)

	var ev_sep_row := HBoxContainer.new()
	UI.set_spacing(ev_sep_row, 8)
	var ev_cap := Label.new()
	UI.set_copy(ev_cap, GameText.codex_ui("codex_almanac_catalog.resolve_entries_8"))
	Typography.apply(ev_cap, &"caption", 11)
	UI.set_ink(ev_cap, Color("8a7b67"))
	ev_sep_row.add_child(ev_cap)
	ev_sep_row.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.14)))
	occasions_box.add_child(ev_sep_row)

	events_grid = GridContainer.new()
	events_grid.name = "EventsGrid"
	events_grid.columns = 4
	events_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	events_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	events_grid.size_flags_stretch_ratio = 1.0
	events_grid.add_theme_constant_override("h_separation", 8)
	events_grid.add_theme_constant_override("v_separation", 8)
	occasions_box.add_child(events_grid)

	left_page.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.14)))
	forage_strip_btn = Button.new()
	forage_strip_btn.name = "ForageJournalStrip"
	forage_strip_btn.flat = true
	forage_strip_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	forage_strip_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(forage_strip_btn, &"caption", 11)
	forage_strip_btn.modulate = Color("6f5d49")
	UI.set_copy(forage_strip_btn, GameText.camp_ui("camp_forage.codex_strip") % [0, ForageContract.fish_pool().size(), 0, ForageContract.wood_finds().size()])
	forage_strip_btn.pressed.connect(func():
		if is_instance_valid(forage_detail_box):
			forage_detail_box.visible = not forage_detail_box.visible
			if forage_detail_box.visible:
				_layout_forage_detail()
			sound_requested.emit("paper"))
	left_page.add_child(forage_strip_btn)

	forage_detail_box = PanelContainer.new()
	forage_detail_box.name = "ForageJournalDetail"
	forage_detail_box.z_index = 6
	forage_detail_box.clip_contents = true
	var forage_box := UI.make_box(Color("faf3e4"), Color.TRANSPARENT, 6, 0, 10.0, 8.0)
	forage_box.shadow_size = 6
	forage_box.shadow_color = Color(0.16, 0.11, 0.06, 0.16)
	forage_box.shadow_offset = Vector2(0, 2)
	UI.set_panel_style(forage_detail_box, forage_box)
	forage_detail_box.hide()
	forage_detail_scroll = ScrollContainer.new()
	forage_detail_scroll.name = "ForageJournalScroll"
	forage_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	forage_detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	forage_detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forage_detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	forage_detail_box.add_child(forage_detail_scroll)
	forage_detail_label = Label.new()
	forage_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	forage_detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Typography.apply(forage_detail_label, &"caption", 11)
	UI.set_ink(forage_detail_label, Color("5f4e3c"))
	forage_detail_scroll.add_child(forage_detail_label)
	add_child(forage_detail_box)
	if not _forage_snapshot.is_empty():
		set_forage_snapshot(_forage_snapshot)

	right_host = Control.new()
	right_host.name = "AlmanacRightHost"
	right_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right_host)

	right_page = VBoxContainer.new()
	right_page.name = "AlmanacRightPage"
	right_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.set_spacing(right_page, 10)
	right_page.gui_input.connect(_on_right_wheel)
	right_host.add_child(right_page)

	stage = AlmanacArtHelper.AlmanacShowcaseStage.new()
	stage.custom_minimum_size = Vector2(0, 214)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.stage_clicked.connect(pulse_active_entry)
	right_page.add_child(stage)

	rubbing_overlay = InteractiveLayer.CodexRubbingOverlay.new()
	rubbing_overlay.motion_enabled = motion_enabled
	rubbing_overlay.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	stage.add_child(rubbing_overlay)

	var title_block := VBoxContainer.new()
	UI.set_spacing(title_block, 6)
	right_page.add_child(title_block)

	var head_row := HBoxContainer.new()
	UI.set_spacing(head_row, 8)
	title_block.add_child(head_row)

	name_label = Label.new()
	name_label.name = "AlmanacEntryName"
	UI.set_copy(name_label, GameText.codex_ui("codex_almanac_spread.build.name_label_text"))
	Typography.apply(name_label, &"display", 22)
	UI.set_ink(name_label, UI.INK)
	head_row.add_child(name_label)

	hanko_seal = MarginSlip.HankoSeal.new()
	hanko_seal.name = "AlmanacHankoSeal"
	head_row.add_child(hanko_seal)

	var head_sp := Control.new()
	head_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(head_sp)

	showcase_btn = Button.new()
	showcase_btn.name = "AlmanacShowcaseBtn"
	UI.set_copy(showcase_btn, GameText.codex_ui("codex_almanac_spread.showcase_btn"))
	showcase_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	showcase_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(showcase_btn, &"caption", 11)
	UI.set_ink(showcase_btn, UI.SEAL)
	showcase_btn.add_theme_color_override("font_hover_color", Color("7a2417"))
	showcase_btn.add_theme_color_override("font_pressed_color", Color("5e1a10"))
	showcase_btn.add_theme_stylebox_override("normal", UI.make_box(Color(0.62, 0.24, 0.18, 0.08), Color.TRANSPARENT, 3, 0, 8.0, 3.0))
	showcase_btn.add_theme_stylebox_override("hover", UI.make_box(Color(0.62, 0.24, 0.18, 0.16), Color.TRANSPARENT, 3, 0, 8.0, 3.0))
	showcase_btn.add_theme_stylebox_override("pressed", UI.make_box(Color(0.62, 0.24, 0.18, 0.22), Color.TRANSPARENT, 3, 0, 8.0, 3.0))
	showcase_btn.add_theme_stylebox_override("focus", _focus_ring_fn.call(3))
	showcase_btn.pressed.connect(func():
		var ent := _active_entry()
		if not ent.is_empty():
			sound_requested.emit("seal")
			showcase_requested.emit(ent))
	showcase_btn.hide()
	head_row.add_child(showcase_btn)

	summary_bar = MarginSlip.IconSummaryBar.new()
	summary_bar.name = "AlmanacSummaryBar"
	summary_bar.whisper_show = whisper_show
	summary_bar.whisper_hide = whisper_hide
	title_block.add_child(summary_bar)

	var details := Facts.scroll_body(right_page)
	lore_label = Label.new()
	lore_label.name = "LoreText"
	Facts.style_story(lore_label)
	details.add_child(lore_label)

	# 保留隐藏计数器节点供兼容，主页面洁净无机械页码栏
	page_counter_label = Label.new()
	page_counter_label.name = "AlmanacPageCounter"
	UI.set_copy(page_counter_label, "01 / 12")
	page_counter_label.hide()
	right_page.add_child(page_counter_label)

	# 可拉出半透明宣纸考据夹签（承载 detail_facts）
	margin_slip = MarginSlip.new()
	margin_slip.name = "AlmanacMarginSlip"
	margin_slip.set_motion_enabled(motion_enabled)
	margin_slip.whisper_show = whisper_show
	margin_slip.whisper_hide = whisper_hide
	margin_slip.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	right_host.add_child(margin_slip)

	var slip_box := margin_slip.get_content_box()
	var slip_head := Label.new()
	UI.set_copy(slip_head, GameText.codex_ui("codex_v9.slip.almanac"))
	slip_head.theme_type_variation = &"VermilionStampLabel"
	slip_box.add_child(slip_head)
	slip_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.18)))
	detail_facts = Facts.new()
	slip_box.add_child(detail_facts)

	colophon_box = VBoxContainer.new()
	colophon_box.name = "AlmanacColophonBox"
	colophon_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.set_spacing(colophon_box, 6)
	colophon_box.hide()
	slip_box.add_child(colophon_box)

	colophon_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))

	colophon_row = HFlowContainer.new()
	colophon_row.name = "AlmanacColophonRow"
	colophon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colophon_row.add_theme_constant_override("h_separation", 8)
	colophon_row.add_theme_constant_override("v_separation", 4)
	colophon_box.add_child(colophon_row)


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
	_left_page_rect = lp
	if left_page != null:
		left_page.position = lp.position
		left_page.size = lp.size
	if right_host != null:
		right_host.position = rp.position
		right_host.size = rp.size
	_layout_forage_detail()


func _layout_forage_detail() -> void:
	if not is_instance_valid(forage_detail_box):
		return
	var lp := _left_page_rect
	if lp.size.x <= 1.0 and left_page != null:
		lp = Rect2(left_page.position, left_page.size)
	if lp.size.x < 40.0 or lp.size.y < 60.0:
		return
	var strip_h := maxf(24.0, forage_strip_btn.size.y if is_instance_valid(forage_strip_btn) else 24.0)
	var box_h := clampf(floorf(lp.size.y * 0.36), 112.0, 176.0)
	var box_y := maxf(lp.position.y + 8.0, lp.end.y - strip_h - box_h - 6.0)
	forage_detail_box.position = Vector2(lp.position.x, box_y)
	forage_detail_box.size = Vector2(lp.size.x, box_h)
	move_child(forage_detail_box, get_child_count() - 1)


func get_right_page() -> Control:
	return right_page


func current_entry_id() -> String:
	return active_entry_key


func is_full_mastery() -> bool:
	var c := GameCatalogView.codex_almanac_summary_counts(_entries)
	return int(c.total) > 0 and int(c.collected) >= int(c.total)


func focus_occasion(occasion_id: String, emit_cue := true) -> void:
	if occasion_id.is_empty():
		return
	if _entries.is_empty():
		refresh(true)
	for ent in _entries:
		if String(ent.get("category", "")) == GameCatalogView.ALMANAC_CAT_OCCASIONS and String(ent.get("id", "")) == occasion_id:
			select_entry(String(ent.key), emit_cue)
			return


func play_hanko_stamp(animated := true) -> void:
	if hanko_seal != null:
		hanko_seal.play_stamp_in(animated)


func tuck_margin_slip(emit_audio := false) -> bool:
	if is_instance_valid(forage_detail_box) and forage_detail_box.visible:
		forage_detail_box.hide()
		if emit_audio:
			sound_requested.emit("paper")
		return true
	if margin_slip != null and margin_slip.is_open:
		margin_slip.set_open(false, emit_audio)
		return true
	return false


func close_margin_slip_if_open() -> bool:
	return tuck_margin_slip(true)


func focus_featured() -> void:
	# Jump directly to the currently active live solar term / phenomenon / spell / occasion!
	for ent in _entries:
		if bool(ent.get("active", false)) and String(ent.key) != active_entry_key:
			select_entry(String(ent.key), true)
			return
	for ent in _entries:
		if bool(ent.get("collected", false)) and String(ent.key) != active_entry_key:
			select_entry(String(ent.key), true)
			return


func focus_featured_entry() -> void:
	focus_featured()


func loupe_inspect(global_pos: Vector2) -> Dictionary:
	if stage != null:
		var sr := stage.get_global_rect()
		if sr.has_point(global_pos):
			var ent := _active_entry()
			if not ent.is_empty():
				var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
				var st_tex := AlmanacArtHelper.entry_stamp_texture(ent, 72)
				return {
					"texture": st_tex,
					"region": Rect2(Vector2.ZERO, st_tex.get_size()) if st_tex != null else Rect2(),
					"stage_rect": Rect2(sr.position - global_position, sr.size),
					"zoom": 2.2,
					"modulate": Color.WHITE if lit else Color(0.75, 0.68, 0.56, 0.72),
					"clue": String(ent.get("trigger_text", "")) if not lit else "",
					"bg_color": Color("ebe2cf"),
				}
	for ent in _cat_entries:
		var k := String(ent.key)
		if not _tile_buttons.has(k):
			continue
		var btn: Control = _tile_buttons[k]
		if not is_instance_valid(btn) or not btn.visible:
			continue
		var br := btn.get_global_rect()
		if br.has_point(global_pos):
			var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
			var st_tex := AlmanacArtHelper.entry_stamp_texture(ent, 72)
			return {
				"texture": st_tex,
				"region": Rect2(Vector2.ZERO, st_tex.get_size()) if st_tex != null else Rect2(),
				"stage_rect": Rect2(br.position - global_position, br.size),
				"zoom": 1.8,
				"modulate": Color.WHITE if lit else Color(0.75, 0.68, 0.56, 0.72),
				"clue": String(ent.get("trigger_text", "")) if not lit else "",
				"bg_color": Color("f3ead7"),
			}
	return {}


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if margin_slip != null:
		margin_slip.set_motion_enabled(enabled)
	if rubbing_overlay != null:
		rubbing_overlay.motion_enabled = enabled
	if stage != null:
		stage.set_motion(enabled and is_visible_in_tree())


func set_daylight(value: Vector3) -> void:
	daylight = value


func set_current_solar_term(term_name: String) -> void:
	if current_solar_term == term_name and String(live_context.get("solar_term_name", "")) == term_name:
		return
	current_solar_term = term_name
	live_context["solar_term_name"] = term_name
	if left_page != null and is_visible_in_tree():
		refresh(false)


func set_current_climate(conditions: Dictionary, active_phenomena: Array = []) -> void:
	var term_name := String(conditions.get("solar_term_name", current_solar_term))
	var spell_id := String(conditions.get("spell_id", ""))
	var occ_id := String(conditions.get("occasion_id", ""))
	var ph_arr: Array[String] = []
	for p in active_phenomena:
		ph_arr.append(String(p))
	var next_ctx := {
		"solar_term_name": term_name,
		"spell_id": spell_id,
		"occasion_id": occ_id,
		"active_phenomena": ph_arr,
	}
	if next_ctx == live_context:
		return
	current_solar_term = term_name
	live_context = next_ctx
	if left_page != null and is_visible_in_tree():
		refresh(false)


func select_chronicle_filter(sub_filter: String) -> String:
	var category := GameCatalogView.ALMANAC_CAT_PHENOMENA
	match sub_filter:
		"spells", "seasonal": category = GameCatalogView.ALMANAC_CAT_SPELLS
		"terms": category = GameCatalogView.ALMANAC_CAT_TERMS
		"occasions": category = GameCatalogView.ALMANAC_CAT_OCCASIONS
	select_category(category, false)
	return category

func select_category(cat_id: String, emit_cue := true) -> void:
	var target := cat_id if GameCatalogView.ALMANAC_CATEGORY_ORDER.has(cat_id) else GameCatalogView.ALMANAC_CAT_PHENOMENA
	if active_category == target and not _cat_entries.is_empty():
		return
	var prev_idx := GameCatalogView.ALMANAC_CATEGORY_ORDER.find(active_category)
	var next_idx := GameCatalogView.ALMANAC_CATEGORY_ORDER.find(target)
	active_category = target
	active_entry_key = ""
	if is_instance_valid(forage_detail_box):
		forage_detail_box.hide()
	tuck_margin_slip()
	if emit_cue:
		sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
	refresh(true)
	if emit_cue:
		var dir := 1 if next_idx >= prev_idx else -1
		page_flipped.emit(dir)
		spread_flipped.emit(dir)


func select_entry(entry_key: String, emit_cue := true, dir := 1) -> void:
	if entry_key.is_empty():
		return
	var target_entry := {}
	for ent in _entries:
		if String(ent.key) == entry_key:
			target_entry = ent
			break
	if target_entry.is_empty():
		return
	var target_cat := String(target_entry.category)
	var changed_cat := (target_cat != active_category)
	var changed_item := (active_entry_key != entry_key)
	active_category = target_cat
	active_entry_key = entry_key
	tuck_margin_slip()
	if changed_cat:
		refresh(true)
	else:
		_sync_tile_selection()
		_refresh_detail()
	if emit_cue:
		var lit := bool(target_entry.get("collected", false)) or bool(target_entry.get("active", false))
		sound_requested.emit(CodexContract.SOUND_PAGE_FLIP if lit else CodexContract.SOUND_BLIND_TAP)
		if changed_item or changed_cat:
			page_flipped.emit(dir)


func step_entry(delta: int) -> void:
	if _cat_entries.size() <= 1:
		return
	var idx := 0
	for i in _cat_entries.size():
		if String(_cat_entries[i].key) == active_entry_key:
			idx = i
			break
	var next_idx := posmod(idx + delta, _cat_entries.size())
	select_entry(String(_cat_entries[next_idx].key), true, 1 if delta >= 0 else -1)


func pulse_active() -> void:
	var ent := _active_entry()
	if ent.is_empty():
		return
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	if lit:
		if stage != null:
			stage.trigger_pulse()
		sound_requested.emit(CodexContract.SOUND_SEAL)
		sound_requested.emit(CodexContract.SOUND_CHIME)
	else:
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP)


func pulse_active_entry() -> void:
	pulse_active()


func _active_entry() -> Dictionary:
	for ent in _cat_entries:
		if String(ent.key) == active_entry_key:
			return ent
	if not _cat_entries.is_empty():
		return _cat_entries[0]
	return {}


func _compute_sig() -> String:
	var ph: Array = climate_chronicle.get("phenomena", [])
	var sp: Array = climate_chronicle.get("spells", [])
	var tm: Array = climate_chronicle.get("terms", [])
	var oc: Array = climate_chronicle.get("occasions", [])
	var act_ph: Array = live_context.get("active_phenomena", [])
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		active_category,
		String(live_context.get("solar_term_name", "")),
		String(live_context.get("spell_id", "")),
		String(live_context.get("occasion_id", "")),
		",".join(PackedStringArray(act_ph)),
		",".join(PackedStringArray(ph)),
		",".join(PackedStringArray(sp)),
		",".join(PackedStringArray(tm)),
		",".join(PackedStringArray(oc)),
	]


func refresh(force_rebuild := false, _unused_focus_fn: Variant = null) -> void:
	if left_page == null:
		return
	var sig := _compute_sig()
	if not force_rebuild and sig == _last_render_sig and not _entries.is_empty():
		return
	_last_render_sig = sig

	_entries = GameCatalogView.codex_almanac_entries(climate_chronicle, live_context)
	var counts := GameCatalogView.codex_almanac_summary_counts(_entries)
	var by_cat: Dictionary = counts.by_category

	if tally_label != null:
		UI.set_copy(tally_label, "%d / %d" % [int(counts.collected), int(counts.total)])

	for cid: String in GameCatalogView.ALMANAC_CATEGORY_ORDER:
		if category_buttons.has(cid):
			var btn: Button = category_buttons[cid]
			btn.set_pressed_no_signal(cid == active_category)
			btn.queue_redraw()

	var cur_cat_info: Dictionary = by_cat.get(active_category, {"collected": 0, "total": 0})
	if cat_tally_label != null:
		UI.set_copy(cat_tally_label, "%d / %d" % [int(cur_cat_info.collected), int(cur_cat_info.total)])

	_cat_entries.clear()
	for ent in _entries:
		if String(ent.category) == active_category:
			_cat_entries.append(ent)

	# 保证选中有效条目（优先选中当令条目，其次首条已录条目，再次第一条）
	var valid_selected := false
	for ent in _cat_entries:
		if String(ent.key) == active_entry_key:
			valid_selected = true
			break
	if not valid_selected and not _cat_entries.is_empty():
		var pick := String(_cat_entries[0].key)
		var found_active := false
		for ent in _cat_entries:
			if bool(ent.get("active", false)):
				pick = String(ent.key)
				found_active = true
				break
		if not found_active:
			for ent in _cat_entries:
				if bool(ent.get("collected", false)):
					pick = String(ent.key)
					break
		active_entry_key = pick

	_rebuild_left_gallery()
	_sync_tile_selection()
	_refresh_detail()


func _clear_container(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _rebuild_left_gallery() -> void:
	_tile_buttons.clear()
	phenomena_grid.visible = active_category == GameCatalogView.ALMANAC_CAT_PHENOMENA
	rare_list.visible = active_category == GameCatalogView.ALMANAC_CAT_RARE
	spells_list.visible = active_category == GameCatalogView.ALMANAC_CAT_SPELLS
	terms_rows_box.visible = active_category == GameCatalogView.ALMANAC_CAT_TERMS
	occasions_box.visible = active_category == GameCatalogView.ALMANAC_CAT_OCCASIONS

	_clear_container(phenomena_grid)
	_clear_container(rare_list)
	_clear_container(spells_list)
	_clear_container(terms_rows_box)
	_clear_container(festivals_grid)
	_clear_container(events_grid)

	match active_category:
		GameCatalogView.ALMANAC_CAT_PHENOMENA:
			for ent in _cat_entries:
				var tile := _build_square_stamp_tile(ent, 48, 86)
				phenomena_grid.add_child(tile)
				_tile_buttons[String(ent.key)] = tile
		GameCatalogView.ALMANAC_CAT_RARE:
			for ent in _cat_entries:
				var plaque := _build_rare_plaque(ent)
				rare_list.add_child(plaque)
				_tile_buttons[String(ent.key)] = plaque
		GameCatalogView.ALMANAC_CAT_SPELLS:
			for ent in _cat_entries:
				var plaque := _build_spell_plaque(ent)
				spells_list.add_child(plaque)
				_tile_buttons[String(ent.key)] = plaque
		GameCatalogView.ALMANAC_CAT_TERMS:
			for s_idx in 4:
				var row := HBoxContainer.new()
				row.name = "SolarSeasonRow_%d" % s_idx
				row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.size_flags_vertical = Control.SIZE_EXPAND_FILL
				UI.set_spacing(row, 6)
				terms_rows_box.add_child(row)

				var badge := _build_season_row_badge(s_idx)
				row.add_child(badge)

				var six_row := HBoxContainer.new()
				six_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				six_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
				UI.set_spacing(six_row, 5)
				row.add_child(six_row)

				for k in 6:
					var t_idx := s_idx * 6 + k
					if t_idx < _cat_entries.size():
						var ent: Dictionary = _cat_entries[t_idx]
						var tile := _build_term_compact_tile(ent)
						six_row.add_child(tile)
						_tile_buttons[String(ent.key)] = tile
		GameCatalogView.ALMANAC_CAT_OCCASIONS:
			for ent in _cat_entries:
				var tile := _build_square_stamp_tile(ent, 48, 106)
				if String(ent.get("kind", "festival")) == "festival":
					festivals_grid.add_child(tile)
				else:
					events_grid.add_child(tile)
				_tile_buttons[String(ent.key)] = tile


func _build_season_row_badge(s_idx: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(22, 0)
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = SEASON_COLORS[s_idx]
	var tint: Color = SEASON_TINTS[s_idx]
	var ch := String(GameCatalogView.codex_almanac_season_short()[s_idx])
	c.draw.connect(func():
		var sz := c.size
		if sz.y < 24.0:
			return
		c.draw_rect(Rect2(0.0, 4.0, sz.x, sz.y - 8.0), Color(tint.r, tint.g, tint.b, 0.72))
		c.draw_rect(Rect2(0.0, 4.0, 2.5, sz.y - 8.0), Color(col.r, col.g, col.b, 0.85))
		var f := Typography.SECTION
		var fsize := 12
		var tw := Typography.text_width(f, ch, fsize)
		var baseline := sz.y * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5
		Typography.draw_text(c, f, Vector2((sz.x - tw) * 0.5 + 1.0, baseline), ch, fsize, col))
	return c


func _apply_plate_style(tile: Button, lit: bool, is_active: bool, is_sel := false) -> void:
	var paper := Color("fcf6e8") if is_sel else (Color("fcf4e1") if is_active else (Color("faf3e3") if lit else Color(0.56, 0.45, 0.30, 0.044)))
	var hover := Color("fff8ea") if (is_active or is_sel) else (Color("fdf7eb") if lit else Color(0.52, 0.41, 0.27, 0.088))
	var shadow := 0 if not (lit or is_sel) else (5 if is_active or is_sel else 3)
	BookChrome.style_paper_tile(tile, paper, hover, _focus_ring_fn.call(2), Vector4(4, 6, 4, 5),
		shadow, Color(0.18, 0.12, 0.06, 0.14 if is_sel else (0.13 if is_active else 0.10)))



func _draw_plate_overlay(tile: Button, entry_key: String, lit: bool, is_active: bool, accent: Color) -> void:
	var s := tile.size
	var is_sel := (entry_key == active_entry_key)
	if not lit:
		_draw_blind_corners(tile, s)
	else:
		tile.draw_rect(Rect2(2, 0, s.x - 4, 1), Color(1.0, 0.99, 0.95, 0.85))
		if not is_sel:
			var bar_c := Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.56) if is_active else Color(accent.r, accent.g, accent.b, 0.34)
			tile.draw_rect(Rect2(2, s.y - 1.5, s.x - 4, 1.5), bar_c)
	if is_sel:
		# 与魔物 / 人物 / 邻里 / 器物 / 地志五卷完全统一的底部朱砂选中细线
		var pad := minf(12.0, s.x * 0.18)
		tile.draw_rect(Rect2(pad, s.y - 2.5, maxf(4.0, s.x - pad * 2.0), 2.5), UI.SEAL)
	if is_active:
		var r := Rect2(s.x - 16.0, 4.0, 12.0, 12.0)
		tile.draw_rect(r, UI.SEAL)
		var f := Typography.CAPTION
		Typography.draw_text(tile, f, r.position + Vector2(2.0, 9.5), GameText.codex_ui("codex_almanac_spread.draw_plate_overlay"), 8, Color("fbf3df"))


func _build_square_stamp_tile(ent: Dictionary, stamp_px: int, min_h: int) -> Button:
	var ekey := String(ent.key)
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	var is_active := bool(ent.get("active", false))
	var tile := Button.new()
	tile.name = "AlmanacTile_" + ekey.replace(":", "_")
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.custom_minimum_size = Vector2(0, min_h)
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_plate_style(tile, lit, is_active, ekey == active_entry_key)

	var accent := Color(String(ent.get("accent_hex", "9e4232"))) if ent.has("accent_hex") else UI.SEAL
	tile.draw.connect(_draw_plate_overlay.bind(tile, ekey, lit, is_active, accent))
	tile.pressed.connect(func():
		if active_entry_key == ekey:
			pulse_active_entry()
		else:
			select_entry(ekey, true))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(vb, 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var stamp := TextureRect.new()
	stamp.texture = AlmanacArtHelper.entry_stamp_texture(ent)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.custom_minimum_size = Vector2(stamp_px, stamp_px)
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.modulate = Color.WHITE if lit else Color(0.86, 0.78, 0.66, 0.62)
	vb.add_child(stamp)

	var title := Label.new()
	UI.set_copy(title, String(ent.name))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(title, &"section" if lit else &"caption")
	title.add_theme_font_size_override("font_size", 11 if active_category == GameCatalogView.ALMANAC_CAT_OCCASIONS else 12)
	UI.set_ink(title, UI.SEAL if is_active else (Color("5a3829") if lit else Color("8f806a")))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)
	return tile


func _build_term_compact_tile(ent: Dictionary) -> Button:
	var ekey := String(ent.key)
	var s_idx := clampi(int(ent.get("season_idx", 0)), 0, 3)
	var season_col: Color = SEASON_COLORS[s_idx]
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	var is_active := bool(ent.get("active", false))

	var tile := Button.new()
	tile.name = "SolarTerm_" + str(int(ent.get("index", 0)))
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_plate_style(tile, lit, is_active, ekey == active_entry_key)
	tile.draw.connect(_draw_plate_overlay.bind(tile, ekey, lit, is_active, season_col))
	tile.pressed.connect(func():
		if active_entry_key == ekey:
			pulse_active_entry()
		else:
			select_entry(ekey, true))

	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(vb, 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var stamp := TextureRect.new()
	stamp.texture = AlmanacArtHelper.entry_stamp_texture(ent)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.custom_minimum_size = Vector2(48, 48) # 24×24 @ 2× 严格整数像素倍
	stamp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.modulate = Color.WHITE if lit else Color(0.86, 0.78, 0.66, 0.62)
	vb.add_child(stamp)

	var title := Label.new()
	UI.set_copy(title, String(ent.name))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(title, &"section" if lit else &"caption", 11)
	UI.set_ink(title, UI.SEAL if is_active else (season_col if lit else Color("8f806a")))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)
	return tile


func _build_rare_plaque(ent: Dictionary) -> Button:
	return _build_wide_plaque(ent, true)


func _build_spell_plaque(ent: Dictionary) -> Button:
	return _build_wide_plaque(ent, false)


func _build_wide_plaque(ent: Dictionary, is_rare: bool) -> Button:
	var ekey := String(ent.key)
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	var is_active := bool(ent.get("active", false))
	var accent := Color(String(ent.get("accent_hex", "c89438" if is_rare else "5c7a8a")))
	var stamp_px := 48 if is_rare else 24

	var tile := Button.new()
	tile.name = ("RarePlaque_" if is_rare else "SpellPlaque_") + String(ent.id)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_plate_style(tile, lit, is_active, ekey == active_entry_key)
	tile.draw.connect(_draw_plate_overlay.bind(tile, ekey, lit, is_active, accent))
	tile.pressed.connect(func():
		if active_entry_key == ekey:
			pulse_active_entry()
		else:
			select_entry(ekey, true))

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -12
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_spacing(hb, 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(hb)

	var stamp := TextureRect.new()
	stamp.texture = AlmanacArtHelper.entry_stamp_texture(ent, stamp_px)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.custom_minimum_size = Vector2(stamp_px, stamp_px)
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.modulate = Color.WHITE if lit else Color(0.86, 0.78, 0.66, 0.62)
	hb.add_child(stamp)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.set_spacing(mid, 3)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mid)

	var top_r := HBoxContainer.new()
	UI.set_spacing(top_r, 8)
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(top_r)

	var nm := Label.new()
	UI.set_copy(nm, String(ent.name))
	Typography.apply(nm, &"heading" if lit else &"section", 15)
	UI.set_ink(nm, UI.SEAL if is_active else (accent if lit else Color("7e705c")))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_child(nm)

	var meta_lbl := Label.new()
	var meta_text := CopyFormat.meta(String(ent.fact_1_val), String(ent.fact_2_val)) if is_rare else (
		GameText.codex_ui("codex_almanac_spread.build_spell_plaque.sched_text") % [String(ent.fact_2_val), int(ent.get("duration", 3))])
	UI.set_copy(meta_lbl, meta_text)
	meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(meta_lbl, &"caption", 11)
	UI.set_ink(meta_lbl, Color("8a7c68"))
	meta_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_child(meta_lbl)

	var sub_lbl := Label.new()
	var sub_text := String(ent.lore) if is_rare else " → ".join(PackedStringArray(ent.get("phases", [])))
	UI.set_copy(sub_lbl, sub_text)
	sub_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(sub_lbl, &"caption", 11)
	UI.set_ink(sub_lbl, Color("665848") if lit else Color("9a8c78"))
	sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(sub_lbl)
	return tile


func _sync_tile_selection() -> void:
	for ent in _cat_entries:
		var k := String(ent.key)
		if not _tile_buttons.has(k):
			continue
		var btn: Button = _tile_buttons[k]
		if is_instance_valid(btn):
			var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
			var is_active := bool(ent.get("active", false))
			_apply_plate_style(btn, lit, is_active, k == active_entry_key)
			btn.queue_redraw()


func _refresh_detail() -> void:
	var ent := _active_entry()
	if ent.is_empty():
		return
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	var is_active := bool(ent.get("active", false))
	var mood := String(ent.get("mood", "rainbow"))
	var s_idx := int(ent.get("season_idx", 0))

	if stage != null:
		var bg_tex := AlmanacArtHelper.showcase_backdrop_texture(mood, s_idx, lit)
		var st_tex := AlmanacArtHelper.entry_stamp_texture(ent, 72)
		stage.configure(ent, bg_tex, st_tex)
		stage.set_motion(motion_enabled and is_visible_in_tree())

	UI.set_copy(name_label, String(ent.name))
	var status_key := "codex_almanac_spread.build_term_compact_tile" if is_active else ("codex_almanac_catalog.resolve_entries_3" if lit else "codex_almanac_catalog.resolve_entries_4")
	var facts: Array = [
		["first", String(ent.fact_1_key), String(ent.fact_1_val)],
		["second", String(ent.fact_2_key), String(ent.fact_2_val)],
		["status", GameText.codex_ui("fact.status"), GameText.codex_ui(status_key)],
	]
	var category := String(ent.category)
	if String(ent.fact_3_key) != GameText.codex_ui("fact.status"):
		facts.insert(2, ["third", String(ent.fact_3_key), String(ent.fact_3_val)])
	if category != GameCatalogView.ALMANAC_CAT_OCCASIONS:
		var category_name := String(GameCatalogView.codex_almanac_category_labels()[category])
		if bool(ent.get("major", false)):
			category_name = GameText.codex_ui("codex_almanac_catalog.resolve_entries_5")
		facts.push_front(["category", GameText.codex_ui("fact.category"), category_name])
	var notes: Array = [
		["trigger", String(ent.get("trigger_label", GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label"))), String(ent.get("trigger_text", ""))],
	]
	if lit:
		var blessing := CopyFormat.meta(String(ent.get("blessing_title", "")), String(ent.get("blessing_short", "")))
		if not blessing.is_empty():
			notes.append(["blessing", GameText.codex_ui("fact.blessing"), blessing])
	else:
		notes.append(["lore", GameText.codex_ui("fact.conditions"), GameText.codex_ui("codex_almanac_spread.build.sealed_label_text")])
	var story := String(ent.get("story", ""))
	if lit and story.is_empty():
		var lore := String(ent.get("lore", ""))
		if category in [GameCatalogView.ALMANAC_CAT_OCCASIONS, GameCatalogView.ALMANAC_CAT_SPELLS]:
			story = lore
		elif not lore.is_empty():
			notes.append(["description", GameText.codex_ui("fact.description"), lore])
	detail_facts.set_facts(facts, notes)
	if hanko_seal != null:
		var seal_tone := "gold" if is_active else ("seal" if lit else "muted")
		hanko_seal.set_seal(GameText.codex_ui(status_key), seal_tone)
	if showcase_btn != null:
		showcase_btn.visible = lit and category in [GameCatalogView.ALMANAC_CAT_PHENOMENA, GameCatalogView.ALMANAC_CAT_RARE, GameCatalogView.ALMANAC_CAT_SPELLS, GameCatalogView.ALMANAC_CAT_OCCASIONS]
	if summary_bar != null:
		var a_items: Array = []
		var f1 := String(ent.fact_1_val).strip_edges()
		var f2 := String(ent.fact_2_val).strip_edges()
		if not f1.is_empty():
			a_items.append({"icon": "season", "value": f1, "whisper": String(ent.fact_1_key), "accent": SEASON_COLORS[clampi(s_idx, 0, 3)]})
		if not f2.is_empty():
			a_items.append({"icon": "duration", "value": f2, "whisper": String(ent.fact_2_key), "accent": Color("7a6953")})
		if lit:
			var btitle := String(ent.get("blessing_title", "")).strip_edges()
			if not btitle.is_empty():
				a_items.append({"icon": "rarity", "value": btitle, "whisper": GameText.codex_ui("codex_v9.whisper.blessing"), "accent": Color("9e4232")})
		summary_bar.set_items(a_items)
	if rubbing_overlay != null:
		rubbing_overlay.configure(not lit, String(ent.get("trigger_text", "")))
	lore_label.visible = lit and not story.is_empty()
	UI.set_copy(lore_label, story if lore_label.visible else "")
	UI.set_ink(lore_label, Color("3f3326"))

	var cur_idx := 1
	for i in _cat_entries.size():
		if String(_cat_entries[i].key) == active_entry_key:
			cur_idx = i + 1
			break
	if page_counter_label != null:
		UI.set_copy(page_counter_label, "%02d / %02d" % [cur_idx, maxi(1, _cat_entries.size())])
	_refresh_almanac_colophon(ent)


func _refresh_almanac_colophon(ent: Dictionary) -> void:
	if colophon_box == null or colophon_row == null:
		return
	for ch in colophon_row.get_children():
		colophon_row.remove_child(ch)
		ch.queue_free()
	var cat := String(ent.get("category", ""))
	if cat != GameCatalogView.ALMANAC_CAT_OCCASIONS:
		colophon_box.hide()
		return
	var tid: String = GameCatalogView.festival_trinket_for(String(ent.get("id", "")))
	if tid.is_empty():
		colophon_box.hide()
		return
	var tdef: Dictionary = GameCatalogView.trinket_item_def(tid)
	var tname := String(tdef.get("name", tid))
	colophon_row.add_child(Facts.create_colophon_link(
		CopyFormat.meta(GameText.codex_ui("codex_v10.colophon.festival_trinket"), tname),
		"FestivalTrinket_" + tid,
		_apply_ink_tab_fn,
		func():
			sound_requested.emit(CodexContract.SOUND_WOOD)
			item_codex_requested.emit(tid),
		UIIcons.item_at(tid, 18)
	))
	colophon_box.show()


func _draw_blind_corners(canvas: Control, s: Vector2) -> void:
	var m := 6.0
	var ln := 5.0
	var c := Color(0.50, 0.40, 0.27, 0.20)
	canvas.draw_line(Vector2(m, m), Vector2(m + ln, m), c, 1.0)
	canvas.draw_line(Vector2(m, m), Vector2(m, m + ln), c, 1.0)
	canvas.draw_line(Vector2(s.x - m, m), Vector2(s.x - m - ln, m), c, 1.0)
	canvas.draw_line(Vector2(s.x - m, m), Vector2(s.x - m, m + ln), c, 1.0)
	canvas.draw_line(Vector2(m, s.y - m), Vector2(m + ln, s.y - m), c, 1.0)
	canvas.draw_line(Vector2(m, s.y - m), Vector2(m, s.y - m - ln), c, 1.0)
	canvas.draw_line(Vector2(s.x - m, s.y - m), Vector2(s.x - m - ln, s.y - m), c, 1.0)
	canvas.draw_line(Vector2(s.x - m, s.y - m), Vector2(s.x - m, s.y - m - ln), c, 1.0)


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
	step_entry(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	accept_event()
