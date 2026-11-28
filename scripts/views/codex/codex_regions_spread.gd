extends Control
## 「地志卷」十大远征地域名所图会 · 左目右画对开组件（Codex 6.0）
## 左页：2 列 × 5 行共 10 枚横幅浮世绘风物贴画（一屏零滚动，三阶工艺：未至水墨拓影 / 已抵淡彩初稿 / 踏破全彩泥金）；
## 右页：全幅 16-bit 一域一景手绘版画画窗 + 五关踏破珠轨（可悬停/直跳关卡）+ 精炼地志题跋 + 可直跳魔物卷的栖息名录。

signal expedition_stage_requested(stage_id: String)
signal monster_inspect_requested(visual_id: String)
signal return_requested()
signal sound_requested(kind: String)
signal page_flipped(dir: int)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const RegionArt = preload("res://scripts/views/codex/codex_region_art.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")

const WHEEL_COOLDOWN_MS := 220

var left_page: VBoxContainer
var right_page: VBoxContainer
var tally_label: Label
var back_btn: Button
var plates_grid: GridContainer
var plate_buttons: Array[Button] = []

var prev_btn: Button
var next_btn: Button
var stage_frame: Control
var region_art: RegionArt
var stage_mount_overlay: Control
var name_label: Label
var seal_badge: Control
var expedition_btn: Button
var subtitle_label: Label
var stage_beads: Control
var note_label: Label
var quote_box: HBoxContainer
var quote_label: Label
var sealed_label: Label
var ecology_box: VBoxContainer
var ecology_row: HFlowContainer

var active_region := 0
var presentation: Dictionary = {}
var codex_data: Dictionary = {}
var library: Library
var daylight := Vector3.ZERO
var motion_enabled := true

var _seal_text := ""
var _seal_bg := Color("9e4232")
var _seal_fg := Color("fbf3df")
var _seal_gold := false
var _stage_hovered := false
var _hover_stage_idx := -1
var _stage_bead_rects: Array[Rect2] = []
var _last_wheel_ms := -1000
var _last_render_sig := ""
var _apply_ink_tab_fn: Callable
var _focus_ring_fn: Callable


func _init() -> void:
	name = "RegionsCodexSpread"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func build(lib: Library, apply_return_ribbon_skin: Callable, apply_ink_tab_skin: Callable, focus_ring_fn: Callable, hairline_fn: Callable) -> void:
	library = lib
	_apply_ink_tab_fn = apply_ink_tab_skin
	_focus_ring_fn = focus_ring_fn

	# ── 左页：地志卷 2×5 十枚横幅风物贴画（一屏零滚动） ──
	left_page = VBoxContainer.new()
	left_page.name = "RegionsLeftPage"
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
	title.name = "RegionsTitle"
	title.text = GameText.codex_ui("codex_regions_spread.build.title_text")
	Typography.apply(title, &"heading")
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UI.INK)
	left_head.add_child(title)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_head.add_child(sp)

	tally_label = Label.new()
	tally_label.name = "RegionsTally"
	tally_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Typography.apply(tally_label, &"caption")
	tally_label.add_theme_font_size_override("font_size", 12)
	tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	left_head.add_child(tally_label)

	back_btn = Button.new()
	back_btn.name = "RegionsReturnShortcut"
	back_btn.text = GameText.codex_ui("codex_page_canvas.build_left_directory.host_origin_back_btn_text")
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(back_btn, &"section")
	back_btn.add_theme_font_size_override("font_size", 11)
	apply_return_ribbon_skin.call(back_btn)
	back_btn.pressed.connect(func(): return_requested.emit())
	back_btn.hide()
	left_head.add_child(back_btn)

	left_page.add_child(hairline_fn.call())

	plates_grid = GridContainer.new()
	plates_grid.name = "RegionsPlatesGrid"
	plates_grid.columns = 2
	plates_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plates_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plates_grid.add_theme_constant_override("h_separation", 10)
	plates_grid.add_theme_constant_override("v_separation", 8)
	left_page.add_child(plates_grid)

	for i in Codex.Data.REGIONS.size():
		var plate := _create_region_plate(i)
		plates_grid.add_child(plate)
		plate_buttons.append(plate)

	# ── 右页：全幅名所版画 + 题铭 + 五关踏破珠轨 + 栖息魔物落款 ──
	right_page = VBoxContainer.new()
	right_page.name = "RegionsRightPage"
	right_page.add_theme_constant_override("separation", 10)
	right_page.gui_input.connect(_on_right_wheel)
	add_child(right_page)

	var head_bar := HBoxContainer.new()
	head_bar.add_theme_constant_override("separation", 4)
	right_page.add_child(head_bar)

	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_bar.add_child(hsp)

	prev_btn = Button.new()
	prev_btn.name = "PrevRegion"
	prev_btn.text = "‹"
	prev_btn.custom_minimum_size = Vector2(24, 20)
	prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	prev_btn.tooltip_text = GameText.tooltips("codex_regions_spread.build.prev_btn")
	Typography.apply(prev_btn, &"heading")
	prev_btn.add_theme_font_size_override("font_size", 16)
	apply_ink_tab_skin.call(prev_btn, true)
	prev_btn.pressed.connect(func(): step_region(-1))
	head_bar.add_child(prev_btn)

	next_btn = Button.new()
	next_btn.name = "NextRegion"
	next_btn.text = "›"
	next_btn.custom_minimum_size = Vector2(24, 20)
	next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	next_btn.tooltip_text = GameText.tooltips("codex_regions_spread.build.next_btn")
	Typography.apply(next_btn, &"heading")
	next_btn.add_theme_font_size_override("font_size", 16)
	apply_ink_tab_skin.call(next_btn, true)
	next_btn.pressed.connect(func(): step_region(1))
	head_bar.add_child(next_btn)

	stage_frame = Control.new()
	stage_frame.name = "RegionStageFrame"
	stage_frame.custom_minimum_size = Vector2(0, 214)
	stage_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_frame.clip_contents = true
	stage_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_frame.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if _region_state(active_region) != CodexContract.STATE_UNVISITED:
					region_art.pulse_breeze()
					sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
				else:
					sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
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

	region_art = RegionArt.new()
	region_art.name = "RegionArtStage"
	region_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_frame.add_child(region_art)

	stage_mount_overlay = Control.new()
	stage_mount_overlay.name = "RegionStageMount"
	stage_mount_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_mount_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_mount_overlay.draw.connect(func():
		BookChrome.draw_stage_mount_corners(stage_mount_overlay)
		if _stage_hovered and _region_state(active_region) != CodexContract.STATE_UNVISITED:
			var s := stage_mount_overlay.size
			if s.x > 40.0:
				stage_mount_overlay.draw_rect(Rect2(14.0, 0.0, s.x - 28.0, 1.5), Color(1.0, 0.97, 0.88, 0.42)))
	stage_frame.add_child(stage_mount_overlay)

	# 题铭行：地域正名 + 手刻朱泥方印 + 远征 →
	var title_block := VBoxContainer.new()
	title_block.add_theme_constant_override("separation", 4)
	right_page.add_child(title_block)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	title_block.add_child(head_row)

	name_label = Label.new()
	name_label.name = "RegionName"
	Typography.apply(name_label, &"display")
	name_label.add_theme_font_size_override("font_size", 24)
	name_label.add_theme_color_override("font_color", Color("2c231b"))
	head_row.add_child(name_label)

	seal_badge = Control.new()
	seal_badge.name = "RegionSealBadge"
	seal_badge.custom_minimum_size = Vector2(36, 24)
	seal_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	seal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal_badge.draw.connect(_draw_seal)
	head_row.add_child(seal_badge)

	var nsp := Control.new()
	nsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(nsp)

	expedition_btn = Button.new()
	expedition_btn.name = "JumpRegionExpedition"
	expedition_btn.text = GameText.codex_ui("codex_regions_spread.build.expedition_btn_text")
	expedition_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	expedition_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	expedition_btn.tooltip_text = GameText.tooltips("codex_regions_spread.build.expedition_btn")
	Typography.apply(expedition_btn, &"caption")
	apply_ink_tab_skin.call(expedition_btn, true)
	expedition_btn.add_theme_color_override("font_color", Color("736350"))
	expedition_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	expedition_btn.pressed.connect(_jump_to_region_expedition)
	head_row.add_child(expedition_btn)

	subtitle_label = Label.new()
	subtitle_label.name = "RegionSubtitle"
	Typography.apply(subtitle_label, &"caption")
	subtitle_label.add_theme_font_size_override("font_size", 12)
	subtitle_label.add_theme_color_override("font_color", Color("7b6e5c"))
	title_block.add_child(subtitle_label)

	right_page.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))

	# 五关踏破珠轨（一关一珠 + 第五关朱金星印，支持悬停预览与点击定位该关）
	stage_beads = Control.new()
	stage_beads.name = "RegionStageBeads"
	stage_beads.custom_minimum_size = Vector2(0, 34)
	stage_beads.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_beads.mouse_filter = Control.MOUSE_FILTER_STOP
	stage_beads.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	stage_beads.draw.connect(_draw_stage_beads)
	stage_beads.gui_input.connect(_on_stage_beads_input)
	stage_beads.mouse_exited.connect(func():
		if _hover_stage_idx != -1:
			_hover_stage_idx = -1
			stage_beads.queue_redraw())
	right_page.add_child(stage_beads)

	right_page.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.14)))

	# 精炼双段风土手记
	var prose := VBoxContainer.new()
	prose.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prose.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prose.add_theme_constant_override("separation", 10)
	right_page.add_child(prose)

	note_label = Label.new()
	note_label.name = "RegionNote"
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(note_label, &"body")
	note_label.add_theme_font_size_override("font_size", 13)
	note_label.add_theme_constant_override("line_spacing", 6)
	note_label.add_theme_color_override("font_color", Color("3a3026"))
	prose.add_child(note_label)

	quote_box = HBoxContainer.new()
	quote_box.name = "RegionQuoteBox"
	quote_box.add_theme_constant_override("separation", 10)
	prose.add_child(quote_box)

	var qbar := ColorRect.new()
	qbar.color = Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.36)
	qbar.custom_minimum_size = Vector2(2, 0)
	qbar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	qbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quote_box.add_child(qbar)

	quote_label = Label.new()
	quote_label.name = "RegionQuote"
	quote_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quote_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(quote_label, &"section")
	quote_label.add_theme_font_size_override("font_size", 12)
	quote_label.add_theme_constant_override("line_spacing", 5)
	quote_label.add_theme_color_override("font_color", Color("645544"))
	quote_box.add_child(quote_label)

	sealed_label = Label.new()
	sealed_label.name = "RegionSealedClue"
	sealed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Typography.apply(sealed_label, &"body")
	sealed_label.add_theme_font_size_override("font_size", 13)
	sealed_label.add_theme_constant_override("line_spacing", 6)
	sealed_label.add_theme_color_override("font_color", Color("7b6d5b"))
	sealed_label.hide()
	prose.add_child(sealed_label)

	# 页底落款：该域栖息魔物与镇守首领（点击直跳魔物卷并挂载「返回地志」折签）
	ecology_box = VBoxContainer.new()
	ecology_box.name = "RegionEcologyColophon"
	ecology_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ecology_box.add_theme_constant_override("separation", 6)
	right_page.add_child(ecology_box)

	ecology_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))

	var eco_pad := MarginContainer.new()
	eco_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eco_pad.add_theme_constant_override("margin_right", 34)
	ecology_box.add_child(eco_pad)

	ecology_row = HFlowContainer.new()
	ecology_row.name = "RegionEcologyRow"
	ecology_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ecology_row.add_theme_constant_override("h_separation", 10)
	ecology_row.add_theme_constant_override("v_separation", 4)
	eco_pad.add_child(ecology_row)


func _create_region_plate(idx: int) -> Button:
	var btn := Button.new()
	btn.name = "RegionPlate_%d" % idx
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 96)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(func():
		if active_region == idx:
			if _region_state(idx) != CodexContract.STATE_UNVISITED:
				region_art.pulse_breeze()
				sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
			else:
				sound_requested.emit(CodexContract.SOUND_BLIND_TAP)
		else:
			select_region(idx, true))

	var body := VBoxContainer.new()
	body.name = "Body"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 5
	body.offset_top = 5
	body.offset_right = -5
	body.offset_bottom = -6
	body.add_theme_constant_override("separation", 4)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(body)

	var pic_wrap := Control.new()
	pic_wrap.name = "PicWrap"
	pic_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pic_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(pic_wrap)

	var tex_rect := TextureRect.new()
	tex_rect.name = "Thumb"
	tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic_wrap.add_child(tex_rect)

	var foot := HBoxContainer.new()
	foot.name = "Foot"
	foot.add_theme_constant_override("separation", 6)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(foot)

	var cap := Label.new()
	cap.name = "Caption"
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(cap, &"section")
	cap.add_theme_font_size_override("font_size", 12)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(cap)

	var prog := Label.new()
	prog.name = "Prog"
	Typography.apply(prog, &"caption")
	prog.add_theme_font_size_override("font_size", 10)
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(prog)

	var craft_overlay := Control.new()
	craft_overlay.name = "CraftOverlay"
	craft_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	craft_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	craft_overlay.draw.connect(_draw_plate_craft.bind(craft_overlay, idx))
	btn.add_child(craft_overlay)
	return btn


func _draw_plate_craft(overlay: Control, idx: int) -> void:
	var s := overlay.size
	if s.x < 24.0 or s.y < 24.0:
		return
	var st := _region_state(idx)
	var is_sel := (idx == active_region)
	if st != CodexContract.STATE_UNVISITED:
		overlay.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.80))
		if st == CodexContract.STATE_CLEARED:
			# 已通关：左上微型朱泥金印「通」（叠于图幅之上）
			var r := Rect2(9.0, 9.0, 14.0, 14.0)
			overlay.draw_rect(r, Color("a64232", 0.92))
			overlay.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), r.size - Vector2(2.0, 2.0)), Color("f0cf7d", 0.34), false, 1.0)
			overlay.draw_string(Typography.CAPTION, r.position + Vector2(2.5, 10.5), GameText.codex_ui("codex_regions_spread.draw_plate_craft"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fbf3df"))
	if is_sel:
		overlay.draw_rect(Rect2(14.0, s.y - 2.5, maxf(4.0, s.x - 28.0), 2.5), UI.SEAL)


func layout_pages(lp: Rect2, rp: Rect2) -> void:
	if left_page != null:
		left_page.position = lp.position
		left_page.size = lp.size
	if right_page != null:
		right_page.position = rp.position
		right_page.size = rp.size


func set_daylight(value: Vector3) -> void:
	daylight = value
	if region_art != null:
		region_art.set_daylight(value)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if region_art != null:
		region_art.set_motion_enabled(enabled)


func render(next_pres: Dictionary, next_codex: Dictionary) -> void:
	presentation = next_pres
	codex_data = next_codex
	var sig := _compute_render_sig()
	if sig == _last_render_sig:
		return
	_last_render_sig = sig
	_refresh_all()


func _compute_render_sig() -> String:
	var cleared_keys: Array = _cleared_set().keys()
	cleared_keys.sort()
	var m_known: Array[String] = []
	var msaved: Dictionary = codex_data.get("monsters", {})
	for k in msaved:
		var row: Dictionary = msaved[k]
		if bool(row.get("seen", false)) or bool(row.get("defeated", false)):
			m_known.append(String(k))
	m_known.sort()
	return "%d|%s|%s" % [active_region, ",".join(cleared_keys), ",".join(m_known)]


func pulse_active_region() -> void:
	if _region_state(active_region) != CodexContract.STATE_UNVISITED:
		if region_art != null:
			region_art.pulse_breeze()
		sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
	else:
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP)


func select_region(idx: int, animated := true) -> void:
	var target := clampi(idx, 0, Codex.Data.REGIONS.size() - 1)
	var dir := 1 if target >= active_region else -1
	active_region = target
	_hover_stage_idx = -1
	_last_render_sig = _compute_render_sig()
	_refresh_all()
	if animated:
		var st := _region_state(active_region)
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP if st == CodexContract.STATE_UNVISITED else CodexContract.SOUND_PAGE_FLIP)
		page_flipped.emit(dir)


func step_region(delta: int) -> void:
	var n := Codex.Data.REGIONS.size()
	var next_idx := posmod(active_region + delta, n)
	var dir := 1 if delta >= 0 else -1
	active_region = next_idx
	_hover_stage_idx = -1
	_last_render_sig = _compute_render_sig()
	_refresh_all()
	var st := _region_state(active_region)
	sound_requested.emit(CodexContract.SOUND_BLIND_TAP if st == CodexContract.STATE_UNVISITED else CodexContract.SOUND_PAGE_FLIP)
	page_flipped.emit(dir)


func _cleared_set() -> Dictionary:
	var out := {}
	var raw_p: Variant = presentation.get("cleared", [])
	if raw_p is Array:
		for item in raw_p:
			out[Codex.Data.canonical_stage_id(String(item))] = true
	var raw_c: Variant = codex_data.get("cleared_stages", [])
	if raw_c is Array:
		for item in raw_c:
			out[Codex.Data.canonical_stage_id(String(item))] = true
	return out


func _region_cleared_count(idx: int) -> int:
	var cleared := _cleared_set()
	var count := 0
	for s in Codex.Data.STAGES_PER_REGION:
		var st_id := Expedition.stage_id_at(idx * Codex.Data.STAGES_PER_REGION + s)
		if cleared.has(st_id):
			count += 1
	return count


func _region_boss_cleared(idx: int) -> bool:
	var cleared := _cleared_set()
	var boss_stage := idx * Codex.Data.STAGES_PER_REGION + (Codex.Data.STAGES_PER_REGION - 1)
	return cleared.has(Expedition.stage_id_at(boss_stage))


func _region_state(idx: int) -> String:
	if _region_boss_cleared(idx):
		return CodexContract.STATE_CLEARED
	if idx == 0 or _region_cleared_count(idx) > 0 or _region_boss_cleared(idx - 1):
		return CodexContract.STATE_VISITED
	return CodexContract.STATE_UNVISITED


func _refresh_all() -> void:
	var cleared_regions := 0
	for i in Codex.Data.REGIONS.size():
		if _region_state(i) == CodexContract.STATE_CLEARED:
			cleared_regions += 1
	if tally_label != null:
		tally_label.text = "%d / %d" % [cleared_regions, Codex.Data.REGIONS.size()]
	_refresh_plates()
	_refresh_detail()


func _refresh_plates() -> void:
	for i in plate_buttons.size():
		var btn := plate_buttons[i]
		var st := _region_state(i)
		var is_sel := (i == active_region)
		var reg: Dictionary = Codex.Data.REGIONS[i]
		var visited := st != CodexContract.STATE_UNVISITED
		var paper := Color("fcf6e8") if is_sel else (Color("f8f1e0") if visited else Color("eae1ce"))
		var hover := Color("fdf8ec") if visited else Color("efe7d5")
		var shadow := 4 if is_sel else (3 if visited else 0)
		BookChrome.style_paper_tile(btn, paper, hover, _focus_ring_fn.call(2), Vector4(5, 5, 5, 4),
			shadow, Color(0.18, 0.13, 0.08, 0.14 if is_sel else 0.09))

		var thumb: TextureRect = btn.get_node("Body/PicWrap/Thumb")
		thumb.texture = RegionArt.card_texture(i, st)

		var cap: Label = btn.get_node("Body/Foot/Caption")
		var prog: Label = btn.get_node("Body/Foot/Prog")
		var cc := _region_cleared_count(i)
		if st == CodexContract.STATE_UNVISITED:
			cap.text = CodexCard.format_cn_serial(i + 1)
			cap.add_theme_color_override("font_color", Color("a59882"))
			prog.text = ""
			btn.tooltip_text = GameText.tooltips("codex_regions_spread.refresh_plates.btn")
		else:
			cap.text = String(reg.name)
			cap.add_theme_color_override("font_color", UI.INK)
			prog.text = "%d/5" % cc if st == CodexContract.STATE_VISITED else ""
			prog.add_theme_color_override("font_color", Color("8a7b66"))
			btn.tooltip_text = GameText.tooltips("codex_regions_spread.btn.format") % [String(reg.name), cc]
		btn.queue_redraw()
		var ov := btn.get_node_or_null("CraftOverlay")
		if ov != null:
			(ov as Control).queue_redraw()


func _refresh_detail() -> void:
	var idx := active_region
	var st := _region_state(idx)
	var reg: Dictionary = Codex.Data.REGIONS[idx]
	var lore: Dictionary = RegionArt.REGION_LORE[idx]
	var cc := _region_cleared_count(idx)
	var unvisited := (st == CodexContract.STATE_UNVISITED)

	region_art.set_daylight(daylight)
	region_art.configure(idx, st)
	region_art.set_motion_enabled(motion_enabled and not unvisited)
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if unvisited else Control.CURSOR_POINTING_HAND
	stage_frame.tooltip_text = GameText.tooltips("codex_regions_spread.refresh_detail.stage_frame") if unvisited else GameText.tooltips("codex_regions_spread.refresh_detail.stage_frame_2") % String(reg.name)

	name_label.text = GameText.codex_ui("codex_regions_spread.refresh_detail.name_label_text") if unvisited else String(reg.name)
	expedition_btn.visible = not unvisited

	var ord_num := idx + 1
	if st == CodexContract.STATE_CLEARED:
		_set_seal(GameText.codex_ui("codex_regions_spread.refresh_detail"), UI.SEAL, Color("fbf3df"), true)
		subtitle_label.text = GameText.codex_ui("codex_regions_spread.refresh_detail.subtitle_label_text") % ord_num
	elif st == CodexContract.STATE_VISITED:
		_set_seal(GameText.codex_ui("codex_regions_spread.refresh_detail_2"), Color("b8833c"), Color("fbf3df"), false)
		subtitle_label.text = GameText.codex_ui("codex_regions_spread.refresh_detail.subtitle_label_text_2") % [ord_num, cc]
	else:
		_set_seal(GameText.codex_ui("codex_entry_presenter.refresh_detail_6"), Color("8c7e6a"), Color("f6eedc"), false)
		subtitle_label.text = GameText.codex_ui("codex_regions_spread.refresh_detail.subtitle_label_text_3") % ord_num

	stage_beads.visible = not unvisited
	stage_beads.queue_redraw()

	note_label.visible = not unvisited
	quote_box.visible = not unvisited
	sealed_label.visible = unvisited
	if not unvisited:
		note_label.text = String(lore.note)
		quote_label.text = "「%s」" % String(lore.quote)
	else:
		var prev_name := String(Codex.Data.REGIONS[idx - 1].name) if idx > 0 else GameText.codex_ui("codex_regions_spread.refresh_detail.prev_name")
		var prev_known := idx > 0 and _region_state(idx - 1) != CodexContract.STATE_UNVISITED
		sealed_label.text = (GameText.codex_ui("codex_regions_spread.refresh_detail.sealed_label_text") % prev_name) if prev_known else GameText.codex_ui("codex_regions_spread.refresh_detail.sealed_label_text_2")

	_refresh_ecology(idx, unvisited)


func _refresh_ecology(idx: int, unvisited: bool) -> void:
	for child in ecology_row.get_children():
		ecology_row.remove_child(child)
		child.queue_free()
	ecology_box.visible = not unvisited
	if unvisited:
		return

	var lbl := Label.new()
	lbl.text = GameText.codex_ui("codex_regions_spread.refresh_ecology.lbl_text")
	Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("7b6c58"))
	ecology_row.add_child(lbl)

	# 收集本地域 5 关出现的全部魔物（含第 5 关镇守首领），去重且首领置后标「★」
	var seen_ids: Array[String] = []
	var regulars: Array[String] = []
	var bosses: Array[String] = []
	for s in Codex.Data.STAGES_PER_REGION:
		var st_idx := idx * Codex.Data.STAGES_PER_REGION + s
		for ent in Codex.stage_monster_entries(st_idx):
			var vid := String(ent.get("visual", ""))
			if vid.is_empty() or seen_ids.has(vid):
				continue
			seen_ids.append(vid)
			if bool(ent.get("boss", false)):
				bosses.append(vid)
			else:
				regulars.append(vid)

	var monsters_saved: Dictionary = codex_data.get("monsters", {})
	var ordered: Array[String] = regulars + bosses
	for vid in ordered:
		var is_boss := bosses.has(vid)
		var minfo: Dictionary = monsters_saved.get(vid, {})
		var known := bool(minfo.get("seen", false)) or bool(minfo.get("defeated", false))
		var m_title := library.title(vid) if (known and library != null and library.entries.has(vid)) else (GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_name_text") if is_boss else GameText.codex_ui("codex_entry_presenter.refresh_detail.host_detail_name_text_2"))
		var btn := Button.new()
		btn.name = "RegionMonster_" + vid.replace("/", "_")
		btn.text = (m_title + " ★ →") if is_boss else (m_title + " →")
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = GameText.tooltips("codex_regions_spread.refresh_ecology.btn") % m_title
		Typography.apply(btn, &"caption")
		btn.add_theme_font_size_override("font_size", 11)
		_apply_ink_tab_fn.call(btn, true)
		btn.add_theme_color_override("font_color", UI.SEAL if (is_boss and known) else (Color("5a4b38") if known else Color("9e907b")))
		btn.add_theme_color_override("font_hover_color", UI.SEAL)
		btn.pressed.connect(func():
			sound_requested.emit(CodexContract.SOUND_WOOD)
			monster_inspect_requested.emit(vid))
		ecology_row.add_child(btn)


func _set_seal(text_val: String, bg: Color, fg: Color, gold: bool) -> void:
	_seal_text = text_val
	_seal_bg = bg
	_seal_fg = fg
	_seal_gold = gold
	if seal_badge != null:
		seal_badge.visible = not text_val.is_empty()
		if seal_badge.visible:
			var f := Typography.SECTION
			var tw := f.get_string_size(text_val, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			seal_badge.custom_minimum_size = Vector2(maxf(30.0, tw + 10.0), 24.0)
		seal_badge.queue_redraw()


func _draw_seal() -> void:
	if seal_badge == null or _seal_text.is_empty():
		return
	var f := Typography.SECTION
	var fsize := 10
	var tw := f.get_string_size(_seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	var bw := maxf(30.0, tw + 10.0)
	var bh := 19.0
	var r := Rect2(0.0, (seal_badge.size.y - bh) * 0.5, bw, bh)
	seal_badge.draw_rect(r, _seal_bg)
	var inner := Color("f5d68a", 0.50) if _seal_gold else Color(1.0, 0.96, 0.88, 0.25)
	seal_badge.draw_rect(Rect2(r.position + Vector2(1.5, 1.5), r.size - Vector2(3.0, 3.0)), inner, false, 1.0)
	var baseline := r.position.y + bh * 0.5 + (f.get_ascent(fsize) - f.get_descent(fsize)) * 0.5 - 0.5
	seal_badge.draw_string(f, Vector2(r.position.x + (bw - tw) * 0.5, baseline), _seal_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, _seal_fg)


func _draw_stage_beads() -> void:
	if stage_beads == null:
		return
	var s := stage_beads.size
	if s.x < 120.0:
		return
	_stage_bead_rects.clear()
	var cleared := _cleared_set()
	var font := Typography.CAPTION
	var fsize := 10
	var y_mid := 12.0
	var labels: Array[String] = [GameText.codex_ui("codex_regions_spread.draw_stage_beads"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_2"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_3"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_4"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_5")]
	var step := minf(84.0, (s.x - 24.0) / 5.0)
	var start_x := 14.0
	for k in 5:
		var st_idx := active_region * Codex.Data.STAGES_PER_REGION + k
		var st_id := Expedition.stage_id_at(st_idx)
		var is_done := cleared.has(st_id)
		var is_boss := (k == 4)
		var is_hov := (_hover_stage_idx == k)
		var cx := start_x + float(k) * step
		_stage_bead_rects.append(Rect2(cx - 18.0, 0.0, step - 4.0, s.y))
		if k < 4:
			var lx0 := cx + 8.0
			var lx1 := start_x + float(k + 1) * step - 8.0
			var line_col := Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.42) if is_done else Color(0.55, 0.48, 0.38, 0.24)
			stage_beads.draw_line(Vector2(lx0, y_mid), Vector2(lx1, y_mid), line_col, 1.2)
		var col := (Color("c4923e") if is_boss else UI.SEAL) if is_done else Color(0.58, 0.51, 0.42, 0.36)
		if is_hov:
			stage_beads.draw_arc(Vector2(cx, y_mid), 7.2, 0.0, TAU, 18, Color(UI.SEAL.r, UI.SEAL.g, UI.SEAL.b, 0.50), 1.2, true)
		var rad := 4.4 if (is_boss and is_done) else (3.6 if (is_done or is_hov) else 2.6)
		stage_beads.draw_circle(Vector2(cx, y_mid), rad, col, true, -1, true)
		if is_done:
			stage_beads.draw_circle(Vector2(cx - 1.0, y_mid - 1.0), 1.1, Color(1.0, 0.96, 0.88, 0.60), true, -1, true)
		var txt := labels[k]
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var t_col := UI.SEAL if (is_hov or (is_boss and is_done)) else (Color("4b3c2d") if is_done else Color("9e907b"))
		stage_beads.draw_string(font, Vector2(cx - tw * 0.5, 29.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, t_col)


func _on_stage_beads_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var next_idx := -1
		for i in _stage_bead_rects.size():
			if _stage_bead_rects[i].has_point(mm.position):
				next_idx = i
				break
		if next_idx != _hover_stage_idx:
			_hover_stage_idx = next_idx
			if _hover_stage_idx >= 0:
				var st_idx := active_region * Codex.Data.STAGES_PER_REGION + _hover_stage_idx
				stage_beads.tooltip_text = GameText.tooltips("codex_regions_spread.on_stage_beads_input.stage_beads") % Expedition.stage_name_at(st_idx)
			stage_beads.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mb := event as InputEventMouseButton
		for i in _stage_bead_rects.size():
			if _stage_bead_rects[i].has_point(mb.position):
				var st_id := Expedition.stage_id_at(active_region * Codex.Data.STAGES_PER_REGION + i)
				sound_requested.emit(CodexContract.SOUND_WOOD)
				expedition_stage_requested.emit(st_id)
				return


func _jump_to_region_expedition() -> void:
	var cleared := _cleared_set()
	var target_stage := active_region * Codex.Data.STAGES_PER_REGION
	for s in Codex.Data.STAGES_PER_REGION:
		var idx := active_region * Codex.Data.STAGES_PER_REGION + s
		if not cleared.has(Expedition.stage_id_at(idx)):
			target_stage = idx
			break
	sound_requested.emit(CodexContract.SOUND_WOOD)
	expedition_stage_requested.emit(Expedition.stage_id_at(target_stage))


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
	step_region(1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
	accept_event()
