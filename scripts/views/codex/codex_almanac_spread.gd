extends Control
## 「岁时卷」纯净四目观天岁时图录 · 左目右鉴对开组件（Codex 8.0）
## 与魔物 / 人物 / 邻里 / 器物 / 地志五卷 100% 同构：
##   - 左页四目清净墨签（天象 12 / 锋面 5 / 节气 24 / 节庆 12，共 53 枚岁时印），四目皆零滚动一屏展印
##     其中二十四节气按春夏秋冬 4 行 × 6 枚圆形像素章整齐排布
##   - 右页为 224×98 时令浮世绘景窗（2× NEAREST）+ 居中 3× 朱印特写 + 邂逅条件（未遇亦明示）+
##     天时祝福与风物札记（亲历或当令启封）+ 「营地历书 ›」双向直达

signal almanac_requested()
signal return_requested()
signal sound_requested(kind: String)
signal page_flipped(dir: int)
signal spread_flipped(dir: int)

const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const AlmanacCatalog = preload("res://scripts/models/codex_almanac_catalog.gd")
const AlmanacArtHelper = preload("res://scripts/views/codex/codex_almanac_art.gd")

const SEASON_COLORS := [Color("a64253"), Color("396b4d"), Color("b05a28"), Color("3e6282")]
const SEASON_TINTS := [Color("f5e5e7"), Color("e3efe7"), Color("f5e9db"), Color("e4edf3")]
const WHEEL_COOLDOWN_MS := 220

var left_page: VBoxContainer
var right_page: VBoxContainer
var tally_label: Label
var back_btn: Button
var category_bar: HBoxContainer
var category_buttons: Dictionary = {}
var category_active_dots: Dictionary = {}
var cat_tally_label: Label
var gallery_host: VBoxContainer
var current_jump_btn: Button
var left_colophon_note: Label

# 四目容器（亦便于自动化测试直接核验结构）
var phenomena_grid: GridContainer
var spells_list: VBoxContainer
var terms_rows_box: VBoxContainer
var occasions_box: VBoxContainer
var festivals_grid: GridContainer
var events_grid: GridContainer

# 右页考据画页控件
var stage: AlmanacArtHelper.AlmanacShowcaseStage
var name_label: Label
var seal_badge: Control
var almanac_jump_btn: Button
var subtitle_label: Label
var stats_grid: GridContainer
var stat_keys: Array[Label] = []
var stat_vals: Array[Label] = []
var trigger_caption: Label
var trigger_label: Label
var blessing_box: HBoxContainer
var blessing_label: Label
var lore_box: HBoxContainer
var lore_label: Label
var sealed_label: Label
var page_counter_label: Label

# 兼容只读属性（供外部脚本查询状态）
var climate_chronicle := {"phenomena": [], "spells": [], "terms": [], "occasions": []}
var live_context := {"solar_term_name": "", "spell_id": "", "occasion_id": "", "active_phenomena": []}
var current_solar_term := ""
var active_category := AlmanacCatalog.CAT_PHENOMENA
var active_entry_key := ""
var daylight := Vector3.ZERO
var motion_enabled := true

var _entries: Array[Dictionary] = []
var _cat_entries: Array[Dictionary] = []
var _tile_buttons: Dictionary = {}
var _last_render_sig := ""
var _last_wheel_ms := -1000
var _seal_text := ""
var _seal_bg := Color("526d4a")
var _seal_fg := Color("fbf3df")
var _seal_gold := false
var _apply_ink_tab_fn: Callable
var _focus_ring_fn: Callable
var _hairline_fn: Callable


func _init() -> void:
	name = "AlmanacChronicleView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func build(apply_return_ribbon_skin: Callable, apply_ink_tab_skin: Callable, focus_ring_fn: Callable, hairline_fn: Callable) -> void:
	_apply_ink_tab_fn = apply_ink_tab_skin
	_focus_ring_fn = focus_ring_fn
	_hairline_fn = hairline_fn

	# ── 左页：岁时卷目录（四目墨签 + 零滚动印谱陈列 + 当令速跳页脚） ──
	left_page = VBoxContainer.new()
	left_page.name = "AlmanacLeftPage"
	left_page.add_theme_constant_override("separation", 6)
	add_child(left_page)

	var left_head := HBoxContainer.new()
	left_head.custom_minimum_size = Vector2(0, 26)
	left_head.add_theme_constant_override("separation", 8)
	left_page.add_child(left_head)

	var bar := ColorRect.new()
	bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.78)
	bar.custom_minimum_size = Vector2(2.5, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(bar)

	var title := Label.new()
	title.name = "AlmanacTitle"
	title.text = GameText.codex_ui("codex_almanac_spread.build.title_text")
	Typography.apply(title, &"heading")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UI.INK)
	left_head.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(sp)

	tally_label = Label.new()
	tally_label.name = "AlmanacTally"
	tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(tally_label, &"caption")
	tally_label.add_theme_font_size_override("font_size", 12)
	tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	left_head.add_child(tally_label)

	back_btn = Button.new()
	back_btn.name = "AlmanacReturnShortcut"
	back_btn.text = GameText.codex_ui("codex_almanac_spread.build.back_btn_text")
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(back_btn, &"section")
	back_btn.add_theme_font_size_override("font_size", 11)
	apply_return_ribbon_skin.call(back_btn)
	back_btn.pressed.connect(func(): return_requested.emit())
	back_btn.hide()
	left_head.add_child(back_btn)

	# 四目墨签行（天象 / 季候天气 / 节气 / 节庆）
	var filter_row := HBoxContainer.new()
	filter_row.name = "AlmanacFilterRow"
	filter_row.add_theme_constant_override("separation", 6)
	left_page.add_child(filter_row)

	category_bar = HBoxContainer.new()
	category_bar.name = "AlmanacCategoryBar"
	category_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	category_bar.add_theme_constant_override("separation", 6)
	filter_row.add_child(category_bar)

	for cid: String in AlmanacCatalog.CATEGORY_ORDER:
		var btn := Button.new()
		btn.name = "AlmanacCat_" + cid
		btn.text = String(AlmanacCatalog.CATEGORY_LABELS[cid])
		btn.toggle_mode = true
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Typography.apply(btn, &"section")
		btn.add_theme_font_size_override("font_size", 13)
		apply_ink_tab_skin.call(btn, false, true)
		var cap_cid := cid
		btn.pressed.connect(func():
			if active_category != cap_cid:
				select_category(cap_cid, true))
		category_bar.add_child(btn)
		category_buttons[cid] = btn

	cat_tally_label = Label.new()
	cat_tally_label.name = "AlmanacCatTally"
	cat_tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(cat_tally_label, &"caption")
	cat_tally_label.add_theme_font_size_override("font_size", 11)
	cat_tally_label.add_theme_color_override("font_color", Color("8f806b"))
	filter_row.add_child(cat_tally_label)

	left_page.add_child(hairline_fn.call())

	gallery_host = VBoxContainer.new()
	gallery_host.name = "AlmanacGalleryHost"
	gallery_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gallery_host.add_theme_constant_override("separation", 6)
	left_page.add_child(gallery_host)

	# 四个专属零滚动印谱容器
	phenomena_grid = GridContainer.new()
	phenomena_grid.name = "PhenomenaGrid"
	phenomena_grid.columns = 3
	phenomena_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phenomena_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	phenomena_grid.add_theme_constant_override("h_separation", 10)
	phenomena_grid.add_theme_constant_override("v_separation", 10)
	gallery_host.add_child(phenomena_grid)

	spells_list = VBoxContainer.new()
	spells_list.name = "SpellsList"
	spells_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spells_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spells_list.add_theme_constant_override("separation", 9)
	spells_list.hide()
	gallery_host.add_child(spells_list)

	terms_rows_box = VBoxContainer.new()
	terms_rows_box.name = "SolarTermsRows"
	terms_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	terms_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	terms_rows_box.add_theme_constant_override("separation", 8)
	terms_rows_box.hide()
	gallery_host.add_child(terms_rows_box)

	occasions_box = VBoxContainer.new()
	occasions_box.name = "OccasionsBox"
	occasions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	occasions_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	occasions_box.add_theme_constant_override("separation", 8)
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
	ev_sep_row.add_theme_constant_override("separation", 8)
	var ev_cap := Label.new()
	ev_cap.text = GameText.codex_ui("codex_almanac_catalog.resolve_entries_8")
	Typography.apply(ev_cap, &"caption")
	ev_cap.add_theme_font_size_override("font_size", 11)
	ev_cap.add_theme_color_override("font_color", Color("8a7b67"))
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

	left_page.add_child(hairline_fn.call(Color(0.42, 0.33, 0.22, 0.16)))

	var left_foot := HBoxContainer.new()
	left_foot.custom_minimum_size = Vector2(0, 22)
	left_foot.add_theme_constant_override("separation", 8)
	left_page.add_child(left_foot)

	current_jump_btn = Button.new()
	current_jump_btn.name = "JumpCurrentTerm"
	current_jump_btn.text = GameText.codex_ui("codex_almanac_spread.build.current_jump_btn_text")
	current_jump_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	current_jump_btn.tooltip_text = GameText.tooltips("codex_almanac_spread.build.current_jump_btn")
	Typography.apply(current_jump_btn, &"caption")
	current_jump_btn.add_theme_font_size_override("font_size", 11)
	apply_ink_tab_skin.call(current_jump_btn, true, false)
	current_jump_btn.add_theme_color_override("font_color", UI.SEAL)
	current_jump_btn.add_theme_color_override("font_hover_color", Color("7a2b1d"))
	current_jump_btn.pressed.connect(_jump_to_current_term)
	left_foot.add_child(current_jump_btn)

	var lf_sp := Control.new()
	lf_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lf_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_foot.add_child(lf_sp)

	left_colophon_note = Label.new()
	left_colophon_note.name = "AlmanacLeftColophon"
	left_colophon_note.text = ""
	left_colophon_note.hide()
	left_foot.add_child(left_colophon_note)

	# ── 右页：时令景窗 + 3× 朱印特写 + 完整邂逅条件 / 天时祝福 / 物候札记 + 历书直达 ──
	right_page = VBoxContainer.new()
	right_page.name = "AlmanacRightPage"
	right_page.add_theme_constant_override("separation", 10)
	right_page.gui_input.connect(_on_right_wheel)
	add_child(right_page)

	stage = AlmanacArtHelper.AlmanacShowcaseStage.new()
	stage.custom_minimum_size = Vector2(0, 196)
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.stage_clicked.connect(pulse_active_entry)
	right_page.add_child(stage)

	# 标题行：条目名 + 朱砂/松青/石印状态章 + 右侧「营地历书 ›」直达
	var title_row := HBoxContainer.new()
	title_row.name = "AlmanacDetailTitleRow"
	title_row.add_theme_constant_override("separation", 8)
	right_page.add_child(title_row)

	name_label = Label.new()
	name_label.name = "AlmanacEntryName"
	name_label.text = GameText.codex_ui("codex_almanac_spread.build.name_label_text")
	Typography.apply(name_label, &"display")
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", UI.INK)
	title_row.add_child(name_label)

	seal_badge = Control.new()
	seal_badge.name = "AlmanacEntrySeal"
	seal_badge.custom_minimum_size = Vector2(36, 22)
	seal_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_badge.draw.connect(_draw_seal_badge)
	title_row.add_child(seal_badge)

	var tr_sp := Control.new()
	tr_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(tr_sp)

	almanac_jump_btn = Button.new()
	almanac_jump_btn.name = "AlmanacDirectJump"
	almanac_jump_btn.text = GameText.codex_ui("codex_almanac_spread.build.almanac_jump_btn_text")
	almanac_jump_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	almanac_jump_btn.tooltip_text = GameText.tooltips("codex_almanac_spread.build.almanac_jump_btn")
	Typography.apply(almanac_jump_btn, &"section")
	almanac_jump_btn.add_theme_font_size_override("font_size", 12)
	apply_ink_tab_skin.call(almanac_jump_btn, true, false)
	almanac_jump_btn.add_theme_color_override("font_color", UI.SEAL)
	almanac_jump_btn.add_theme_color_override("font_hover_color", Color("7a2b1d"))
	almanac_jump_btn.pressed.connect(func():
		sound_requested.emit(CodexContract.SOUND_WOOD)
		almanac_requested.emit())
	title_row.add_child(almanac_jump_btn)

	subtitle_label = Label.new()
	subtitle_label.name = "AlmanacEntrySubtitle"
	Typography.apply(subtitle_label, &"caption")
	subtitle_label.add_theme_font_size_override("font_size", 12)
	subtitle_label.add_theme_color_override("font_color", UI.MUTED)
	right_page.add_child(subtitle_label)

	# 三栏无框事实横栏（与器物卷 / 邻里卷 100% 统一）
	right_page.add_child(hairline_fn.call())

	stats_grid = GridContainer.new()
	stats_grid.name = "AlmanacFactGrid"
	stats_grid.columns = 3
	stats_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_grid.add_theme_constant_override("h_separation", 12)
	right_page.add_child(stats_grid)

	stat_keys.clear()
	stat_vals.clear()
	for idx in 3:
		var col_box := VBoxContainer.new()
		col_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_box.add_theme_constant_override("separation", 2)
		var kl := Label.new()
		Typography.apply(kl, &"caption")
		kl.add_theme_font_size_override("font_size", 11)
		kl.add_theme_color_override("font_color", Color("8f806b"))
		col_box.add_child(kl)
		var vl := Label.new()
		Typography.apply(vl, &"section")
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", UI.INK)
		vl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col_box.add_child(vl)
		stats_grid.add_child(col_box)
		stat_keys.append(kl)
		stat_vals.append(vl)

	right_page.add_child(hairline_fn.call())

	# 考据正文区：邂逅条件（恒显）+ 天时祝福与风物札记（亲历/当令启封）
	var body_box := VBoxContainer.new()
	body_box.name = "AlmanacDetailBody"
	body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_box.clip_contents = true
	body_box.add_theme_constant_override("separation", 12)
	right_page.add_child(body_box)

	var trig_box := VBoxContainer.new()
	trig_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trig_box.add_theme_constant_override("separation", 3)
	body_box.add_child(trig_box)

	trigger_caption = Label.new()
	trigger_caption.name = "TriggerCaption"
	trigger_caption.text = GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label")
	Typography.apply(trigger_caption, &"caption")
	trigger_caption.add_theme_font_size_override("font_size", 11)
	trigger_caption.add_theme_color_override("font_color", Color("8f806b"))
	trig_box.add_child(trigger_caption)

	trigger_label = Label.new()
	trigger_label.name = "TriggerText"
	trigger_label.custom_minimum_size = Vector2(220, 0)
	trigger_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trigger_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(trigger_label, &"body")
	trigger_label.add_theme_font_size_override("font_size", 13)
	trigger_label.add_theme_color_override("font_color", Color("46392c"))
	trig_box.add_child(trigger_label)

	blessing_box = HBoxContainer.new()
	blessing_box.name = "BlessingBox"
	blessing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blessing_box.add_theme_constant_override("separation", 8)
	var bl_bar := ColorRect.new()
	bl_bar.color = Color("b68232", 0.78)
	bl_bar.custom_minimum_size = Vector2(2.5, 0)
	bl_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bl_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blessing_box.add_child(bl_bar)
	blessing_label = Label.new()
	blessing_label.name = "BlessingText"
	blessing_label.custom_minimum_size = Vector2(200, 0)
	blessing_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blessing_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(blessing_label, &"section")
	blessing_label.add_theme_font_size_override("font_size", 13)
	blessing_label.add_theme_color_override("font_color", Color("84521c"))
	blessing_box.add_child(blessing_label)
	body_box.add_child(blessing_box)

	lore_box = HBoxContainer.new()
	lore_box.name = "LoreBox"
	lore_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore_box.add_theme_constant_override("separation", 8)
	var lore_bar := ColorRect.new()
	lore_bar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.42)
	lore_bar.custom_minimum_size = Vector2(2.0, 0)
	lore_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lore_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lore_box.add_child(lore_bar)
	lore_label = Label.new()
	lore_label.name = "LoreText"
	lore_label.custom_minimum_size = Vector2(200, 0)
	lore_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lore_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(lore_label, &"body")
	lore_label.add_theme_font_size_override("font_size", 13)
	lore_label.add_theme_color_override("font_color", Color("625342"))
	lore_box.add_child(lore_label)
	body_box.add_child(lore_box)

	sealed_label = Label.new()
	sealed_label.name = "SealedHint"
	sealed_label.text = GameText.codex_ui("codex_almanac_spread.build.sealed_label_text")
	sealed_label.custom_minimum_size = Vector2(200, 0)
	sealed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sealed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(sealed_label, &"caption")
	sealed_label.add_theme_font_size_override("font_size", 12)
	sealed_label.add_theme_color_override("font_color", Color("968874"))
	sealed_label.hide()
	body_box.add_child(sealed_label)

	right_page.add_child(hairline_fn.call(Color(0.42, 0.33, 0.22, 0.16)))

	var right_foot := HBoxContainer.new()
	right_foot.custom_minimum_size = Vector2(0, 22)
	right_foot.add_theme_constant_override("separation", 8)
	right_page.add_child(right_foot)

	page_counter_label = Label.new()
	page_counter_label.name = "AlmanacPageCounter"
	page_counter_label.text = "01 / 12"
	Typography.apply(page_counter_label, &"caption")
	page_counter_label.add_theme_font_size_override("font_size", 11)
	page_counter_label.add_theme_color_override("font_color", UI.MUTED)
	right_foot.add_child(page_counter_label)

	var rf_sp := Control.new()
	rf_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rf_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_foot.add_child(rf_sp)

	var curl_pad := Control.new()
	curl_pad.custom_minimum_size = Vector2(14, 0)
	curl_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_foot.add_child(curl_pad)


func layout_pages(lp: Rect2, rp: Rect2) -> void:
	if left_page != null:
		left_page.position = lp.position
		left_page.size = lp.size
	if right_page != null:
		right_page.position = rp.position
		right_page.size = rp.size


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if stage != null:
		stage.set_motion(enabled and is_visible_in_tree())


func set_daylight(value: Vector3) -> void:
	daylight = value


func set_current_solar_term(term_name: String) -> void:
	if current_solar_term == term_name and String(live_context.get("solar_term_name", "")) == term_name:
		return
	current_solar_term = term_name
	live_context["solar_term_name"] = term_name
	if left_page != null:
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
	if left_page != null:
		refresh(false)


func select_category(cat_id: String, emit_cue := true) -> void:
	var target := cat_id if AlmanacCatalog.CATEGORY_ORDER.has(cat_id) else AlmanacCatalog.CAT_PHENOMENA
	if active_category == target and not _cat_entries.is_empty():
		return
	var prev_idx := AlmanacCatalog.CATEGORY_ORDER.find(active_category)
	var next_idx := AlmanacCatalog.CATEGORY_ORDER.find(target)
	active_category = target
	active_entry_key = ""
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


func pulse_active_entry() -> void:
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


func _jump_to_current_term() -> void:
	var tname := current_solar_term
	if tname.is_empty():
		tname = GameText.codex_ui("codex_almanac_spread.jump_to_current_term.tname")
	for ent in _entries:
		if String(ent.category) == AlmanacCatalog.CAT_TERMS and String(ent.id) == tname:
			select_entry(String(ent.key), true, 1)
			return
	select_category(AlmanacCatalog.CAT_TERMS, true)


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

	_entries = AlmanacCatalog.resolve_entries(climate_chronicle, live_context)
	var counts := AlmanacCatalog.summary_counts(_entries)
	var by_cat: Dictionary = counts.by_category

	if tally_label != null:
		tally_label.text = "%d / %d" % [int(counts.collected), int(counts.total)]
	if current_jump_btn != null:
		var term_txt := current_solar_term if not current_solar_term.is_empty() else GameText.codex_ui("codex_almanac_spread.jump_to_current_term.tname")
		current_jump_btn.text = GameText.codex_ui("codex_almanac_spread.refresh.current_jump_btn_text") % term_txt

	for cid: String in AlmanacCatalog.CATEGORY_ORDER:
		var cinfo: Dictionary = by_cat.get(cid, {"collected": 0, "total": 0, "has_active": false})
		if category_buttons.has(cid):
			var btn: Button = category_buttons[cid]
			btn.set_pressed_no_signal(cid == active_category)
			btn.tooltip_text = GameText.tooltips("codex_almanac_spread.refresh.btn") % [
				String(AlmanacCatalog.CATEGORY_TITLES[cid]),
				int(cinfo.collected),
				int(cinfo.total),
			]
			btn.queue_redraw()

	var cur_cat_info: Dictionary = by_cat.get(active_category, {"collected": 0, "total": 0})
	if cat_tally_label != null:
		cat_tally_label.text = "%d / %d" % [int(cur_cat_info.collected), int(cur_cat_info.total)]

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
	phenomena_grid.visible = active_category == AlmanacCatalog.CAT_PHENOMENA
	spells_list.visible = active_category == AlmanacCatalog.CAT_SPELLS
	terms_rows_box.visible = active_category == AlmanacCatalog.CAT_TERMS
	occasions_box.visible = active_category == AlmanacCatalog.CAT_OCCASIONS

	_clear_container(phenomena_grid)
	_clear_container(spells_list)
	_clear_container(terms_rows_box)
	_clear_container(festivals_grid)
	_clear_container(events_grid)

	match active_category:
		AlmanacCatalog.CAT_PHENOMENA:
			for ent in _cat_entries:
				var tile := _build_square_stamp_tile(ent, 48, 108)
				phenomena_grid.add_child(tile)
				_tile_buttons[String(ent.key)] = tile
		AlmanacCatalog.CAT_SPELLS:
			for ent in _cat_entries:
				var plaque := _build_spell_plaque(ent)
				spells_list.add_child(plaque)
				_tile_buttons[String(ent.key)] = plaque
		AlmanacCatalog.CAT_TERMS:
			for s_idx in 4:
				var row := HBoxContainer.new()
				row.name = "SolarSeasonRow_%d" % s_idx
				row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.size_flags_vertical = Control.SIZE_EXPAND_FILL
				row.add_theme_constant_override("separation", 6)
				terms_rows_box.add_child(row)

				var badge := _build_season_row_badge(s_idx)
				row.add_child(badge)

				var six_row := HBoxContainer.new()
				six_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				six_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
				six_row.add_theme_constant_override("separation", 5)
				row.add_child(six_row)

				for k in 6:
					var t_idx := s_idx * 6 + k
					if t_idx < _cat_entries.size():
						var ent: Dictionary = _cat_entries[t_idx]
						var tile := _build_term_compact_tile(ent)
						six_row.add_child(tile)
						_tile_buttons[String(ent.key)] = tile
		AlmanacCatalog.CAT_OCCASIONS:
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
	var ch := String(AlmanacCatalog.SEASON_SHORT[s_idx])
	c.draw.connect(func():
		var sz := c.size
		if sz.y < 24.0:
			return
		c.draw_rect(Rect2(0.0, 4.0, sz.x, sz.y - 8.0), Color(tint.r, tint.g, tint.b, 0.72))
		c.draw_rect(Rect2(0.0, 4.0, 2.5, sz.y - 8.0), Color(col.r, col.g, col.b, 0.85))
		var f := Typography.SECTION
		var fsize := 12
		var tw := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var baseline := sz.y * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5
		c.draw_string(f, Vector2((sz.x - tw) * 0.5 + 1.0, baseline), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col))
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
		tile.draw_string(f, r.position + Vector2(2.0, 9.5), GameText.codex_ui("codex_almanac_spread.draw_plate_overlay"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("fbf3df"))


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
	tile.tooltip_text = GameText.tooltips("codex_almanac_spread.tile.format") % [String(ent.name), GameText.tooltips("codex_almanac_spread.build_square_stamp_tile.tile") if is_active else (GameText.tooltips("codex_almanac_spread.build_square_stamp_tile.tile_2") if lit else GameText.tooltips("codex_entry_presenter.refresh_detail.host_stage_frame")), String(ent.trigger_text)]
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
	vb.add_theme_constant_override("separation", 4)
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
	title.text = String(ent.name)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(title, &"section" if lit else &"caption")
	title.add_theme_font_size_override("font_size", 11 if active_category == AlmanacCatalog.CAT_OCCASIONS else 12)
	title.add_theme_color_override("font_color", UI.SEAL if is_active else (Color("5a3829") if lit else Color("8f806a")))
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
	tile.tooltip_text = GameText.tooltips("codex_almanac_spread.tile.format_alt") % [
		AlmanacCatalog.SEASON_NAMES[s_idx], String(ent.name),
		GameText.codex_ui("codex_almanac_spread.build_term_compact_tile") if is_active else (GameText.codex_ui("codex_almanac_catalog.resolve_entries_3") if lit else GameText.codex_ui("codex_almanac_catalog.resolve_entries_4")),
		String(ent.lore),
	]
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
	vb.add_theme_constant_override("separation", 4)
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
	title.text = String(ent.name)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(title, &"section" if lit else &"caption")
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", UI.SEAL if is_active else (season_col if lit else Color("8f806a")))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(title)
	return tile


func _build_spell_plaque(ent: Dictionary) -> Button:
	var ekey := String(ent.key)
	var lit := bool(ent.get("collected", false)) or bool(ent.get("active", false))
	var is_active := bool(ent.get("active", false))
	var accent := Color(String(ent.get("accent_hex", "5c7a8a")))

	var tile := Button.new()
	tile.name = "SpellPlaque_" + String(ent.id)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tile.tooltip_text = GameText.tooltips("codex_almanac_spread.tile.format") % [String(ent.name), GameText.tooltips("codex_almanac_spread.build_square_stamp_tile.tile") if is_active else (GameText.tooltips("codex_almanac_spread.build_square_stamp_tile.tile_2") if lit else GameText.tooltips("codex_entry_presenter.refresh_detail.host_stage_frame")), String(ent.trigger_text)]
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
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(hb)

	var stamp := TextureRect.new()
	stamp.texture = AlmanacArtHelper.entry_stamp_texture(ent)
	stamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stamp.custom_minimum_size = Vector2(48, 48)
	stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.modulate = Color.WHITE if lit else Color(0.86, 0.78, 0.66, 0.62)
	hb.add_child(stamp)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 3)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(mid)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(top_r)

	var nm := Label.new()
	nm.text = String(ent.name)
	Typography.apply(nm, &"heading" if lit else &"section")
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", UI.SEAL if is_active else (accent if lit else Color("7e705c")))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_child(nm)

	var sched := Label.new()
	sched.text = GameText.codex_ui("codex_almanac_spread.build_spell_plaque.sched_text") % [String(ent.fact_2_val), int(ent.get("duration", 3))]
	sched.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(sched, &"caption")
	sched.add_theme_font_size_override("font_size", 11)
	sched.add_theme_color_override("font_color", Color("8a7c68"))
	sched.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_child(sched)

	var phases_arr: Array = ent.get("phases", [])
	var phase_lbl := Label.new()
	phase_lbl.text = " → ".join(PackedStringArray(phases_arr))
	phase_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(phase_lbl, &"caption")
	phase_lbl.add_theme_font_size_override("font_size", 11)
	phase_lbl.add_theme_color_override("font_color", Color("665848") if lit else Color("9a8c78"))
	phase_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(phase_lbl)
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
		var st_tex := AlmanacArtHelper.entry_stamp_texture(ent)
		stage.configure(ent, bg_tex, st_tex)
		stage.set_motion(motion_enabled and is_visible_in_tree())
		stage.tooltip_text = GameText.tooltips("codex_almanac_spread.refresh_detail.stage") if lit else GameText.tooltips("codex_almanac_spread.refresh_detail.stage_2")

	name_label.text = String(ent.name)
	if is_active:
		_set_seal(GameText.codex_ui("codex_almanac_spread.build_term_compact_tile"), UI.SEAL, Color("fbf3df"), true)
	elif lit:
		_set_seal(GameText.codex_ui("codex_almanac_catalog.resolve_entries_3"), Color("526d4a"), Color("fbf3df"), false)
	else:
		_set_seal(GameText.codex_ui("codex_almanac_catalog.resolve_entries_4"), Color("8c7e6a"), Color("f6eedc"), false)

	subtitle_label.text = String(ent.subtitle)

	var facts := [
		[String(ent.fact_1_key), String(ent.fact_1_val)],
		[String(ent.fact_2_key), String(ent.fact_2_val)],
		[String(ent.fact_3_key), String(ent.fact_3_val)],
	]
	for i in mini(3, stat_keys.size()):
		stat_keys[i].text = facts[i][0]
		stat_vals[i].text = facts[i][1]

	# 出现条件永远展示，天时加成与风物介绍亲历后解锁
	trigger_caption.text = String(ent.get("trigger_label", GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label")))
	trigger_label.text = String(ent.get("trigger_text", ""))

	var bl_title := String(ent.get("blessing_title", ""))
	var bl_short := String(ent.get("blessing_short", ""))
	var lore_txt := String(ent.get("lore", ""))

	blessing_box.visible = lit and (not bl_title.is_empty() or not bl_short.is_empty())
	if blessing_box.visible:
		blessing_label.text = GameText.codex_ui("codex_almanac_spread.refresh_detail.blessing_label_text") % [bl_title, bl_short] if (not bl_title.is_empty() and not bl_short.is_empty()) else (GameText.codex_ui("codex_almanac_spread.refresh_detail.blessing_label_text_2") % [bl_title, bl_short])

	lore_box.visible = lit and not lore_txt.is_empty()
	if lore_box.visible:
		lore_label.text = "「%s」" % lore_txt.trim_suffix("。")

	sealed_label.visible = not lit

	var cur_idx := 1
	for i in _cat_entries.size():
		if String(_cat_entries[i].key) == active_entry_key:
			cur_idx = i + 1
			break
	if page_counter_label != null:
		page_counter_label.text = "%02d / %02d" % [cur_idx, maxi(1, _cat_entries.size())]


func _set_seal(text_val: String, bg: Color, fg: Color, gold: bool) -> void:
	_seal_text = text_val
	_seal_bg = bg
	_seal_fg = fg
	_seal_gold = gold
	if seal_badge != null:
		var f := Typography.SECTION
		var tw := f.get_string_size(text_val, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		seal_badge.custom_minimum_size = Vector2(maxf(28.0, tw + 10.0), 20.0)
		seal_badge.queue_redraw()


func _draw_seal_badge() -> void:
	if seal_badge == null or _seal_text.is_empty():
		return
	var f := Typography.SECTION
	var fsize := 10
	var tw := f.get_string_size(_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var bw := maxf(28.0, tw + 10.0)
	var bh := 19.0
	var r := Rect2(0.0, (seal_badge.size.y - bh) * 0.5, bw, bh)
	seal_badge.draw_rect(r, _seal_bg)
	var inner_col := Color("f5d68a", 0.52) if _seal_gold else Color(1.0, 0.96, 0.88, 0.24)
	seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), inner_col, false, 1.0)
	var baseline := r.position.y + bh * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5 - 0.5
	seal_badge.draw_string(f, Vector2(r.position.x + (bw - tw) * 0.5, baseline), _seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _seal_fg)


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
