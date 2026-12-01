extends Control

const Facts = preload("res://scripts/views/codex/codex_fact_table.gd")
var detail_facts: Facts
## 「地志卷」十大远征地域名所图会 · 左目右画对开组件（Codex 6.0）
## 左页：2 列 × 5 行共 10 枚横幅浮世绘风物贴画（一屏零滚动，三阶工艺：未至水墨拓影 / 已抵淡彩初稿 / 踏破全彩泥金）；
## 右页：全幅 16-bit 一域一景手绘版画画窗 + 五关踏破珠轨（可悬停/直跳关卡）+ 精炼地志题跋 + 可直跳魔物卷的栖息名录。

signal expedition_stage_requested(stage_id: String)
signal monster_inspect_requested(visual_id: String)
signal sound_requested(kind: String)
signal page_flipped(dir: int)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const CodexCard = preload("res://scripts/views/codex/codex_card.gd")
const BookChrome = preload("res://scripts/views/codex/codex_book_chrome.gd")
const CodexIcons = preload("res://scripts/views/codex/codex_icons.gd")
const MarginSlip = preload("res://scripts/views/codex/codex_margin_slip.gd")
const InteractiveLayer = preload("res://scripts/views/codex/codex_interactive_layer.gd")
const RegionArt = preload("res://scripts/views/codex/codex_region_art.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")

const WHEEL_COOLDOWN_MS := 220

var left_page: VBoxContainer
var right_host: Control
var right_page: VBoxContainer
var tally_label: Label
var plates_grid: GridContainer
var plate_buttons: Array[Button] = []

var prev_btn: Button
var next_btn: Button
var stage_frame: Control
var region_art: RegionArt
var rubbing_overlay: Control
var stage_mount_overlay: Control
var name_label: Label
var hanko_seal: Control
var margin_slip: MarginSlip
var expedition_btn: Button
var stage_beads: Control
var quote_label: Label
var ecology_box: VBoxContainer
var ecology_row: HFlowContainer
var whisper_show: Callable = Callable()
var whisper_hide: Callable = Callable()

var active_region := 0
var presentation: Dictionary = {}
var codex_data: Dictionary = {}
var library: Library
var daylight := Vector3.ZERO
var motion_enabled := true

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


func build(lib: Library, apply_ink_tab_skin: Callable, focus_ring_fn: Callable, hairline_fn: Callable) -> void:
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
	UI.set_copy(title, GameText.codex_ui("codex_regions_spread.build.title_text"))
	Typography.apply(title, &"heading")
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
	tally_label.add_theme_color_override("font_color", Color("8a7c68"))
	left_head.add_child(tally_label)


	left_page.add_child(hairline_fn.call())

	plates_grid = GridContainer.new()
	plates_grid.name = "RegionsPlatesGrid"
	plates_grid.columns = 2
	plates_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	plates_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plates_grid.add_theme_constant_override("h_separation", 10)
	plates_grid.add_theme_constant_override("v_separation", 8)
	left_page.add_child(plates_grid)

	for i in GameCatalogView.regions().size():
		var plate := _create_region_plate(i)
		plates_grid.add_child(plate)
		plate_buttons.append(plate)

	# ── 右页：全幅名所版画 + 题铭方印 + 五关踏破珠轨 + 诗意题跋 + 可拉出考据夹签 ──
	right_host = Control.new()
	right_host.name = "RegionsRightHost"
	right_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right_host)

	right_page = VBoxContainer.new()
	right_page.name = "RegionsRightPage"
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
	prev_btn.name = "PrevRegion"
	UI.set_copy(prev_btn, "‹")
	prev_btn.custom_minimum_size = Vector2(24, 20)
	prev_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	Typography.apply(prev_btn, &"heading")
	prev_btn.add_theme_font_size_override("font_size", 16)
	apply_ink_tab_skin.call(prev_btn, true)
	prev_btn.pressed.connect(func(): step_region(-1))
	head_bar.add_child(prev_btn)

	next_btn = Button.new()
	next_btn.name = "NextRegion"
	UI.set_copy(next_btn, "›")
	next_btn.custom_minimum_size = Vector2(24, 20)
	next_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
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

	rubbing_overlay = InteractiveLayer.CodexRubbingOverlay.new()
	rubbing_overlay.motion_enabled = motion_enabled
	rubbing_overlay.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	stage_frame.add_child(rubbing_overlay)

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

	# 题铭行：地域正名 + 手刻朱泥方印 + 卷角远征木印
	var title_block := VBoxContainer.new()
	title_block.add_theme_constant_override("separation", 4)
	right_page.add_child(title_block)

	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 8)
	title_block.add_child(head_row)

	name_label = Label.new()
	name_label.name = "RegionName"
	Typography.apply(name_label, &"display")
	name_label.add_theme_color_override("font_color", Color("2c231b"))
	head_row.add_child(name_label)

	hanko_seal = MarginSlip.HankoSeal.new()
	hanko_seal.name = "RegionHankoSeal"
	head_row.add_child(hanko_seal)

	var nsp := Control.new()
	nsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head_row.add_child(nsp)

	expedition_btn = Button.new()
	expedition_btn.name = "JumpRegionExpedition"
	expedition_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	CodexIcons.configure_wooden_stamp_button(
		expedition_btn, "expedition",
		GameText.codex_ui("codex_regions_spread.build.expedition_btn_text"),
		whisper_show, whisper_hide)
	expedition_btn.pressed.connect(_jump_to_region_expedition)
	head_row.add_child(expedition_btn)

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

	var details := Facts.scroll_body(right_page)
	quote_label = Label.new()
	quote_label.name = "RegionStory"
	Facts.style_story(quote_label)
	details.add_child(quote_label)

	# 可拉出半透明宣纸考据夹签（承载地域进度事实 + 栖息魔物直跳名录）
	margin_slip = MarginSlip.new()
	margin_slip.name = "RegionsMarginSlip"
	margin_slip.set_motion_enabled(motion_enabled)
	margin_slip.whisper_show = whisper_show
	margin_slip.whisper_hide = whisper_hide
	margin_slip.sound_requested.connect(func(kind: String): sound_requested.emit(kind))
	right_host.add_child(margin_slip)

	var slip_box := margin_slip.get_content_box()
	var slip_head := Label.new()
	UI.set_copy(slip_head, GameText.codex_ui("codex_v9.slip.regions"))
	Typography.apply(slip_head, &"section")
	slip_head.add_theme_font_size_override("font_size", 12)
	slip_head.add_theme_color_override("font_color", UI.SEAL)
	slip_box.add_child(slip_head)
	slip_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.18)))

	detail_facts = Facts.new()
	slip_box.add_child(detail_facts)

	ecology_box = VBoxContainer.new()
	ecology_box.name = "RegionEcologyColophon"
	ecology_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ecology_box.add_theme_constant_override("separation", 6)
	slip_box.add_child(ecology_box)

	ecology_box.add_child(hairline_fn.call(Color(0.42, 0.34, 0.24, 0.16)))

	ecology_row = HFlowContainer.new()
	ecology_row.name = "RegionEcologyRow"
	ecology_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ecology_row.add_theme_constant_override("h_separation", 8)
	ecology_row.add_theme_constant_override("v_separation", 4)
	ecology_box.add_child(ecology_row)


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
			Typography.draw_text(overlay, Typography.CAPTION, r.position + Vector2(2.5, 10.5), GameText.codex_ui("codex_regions_spread.draw_plate_craft"), 9, Color("fbf3df"))
	if is_sel:
		overlay.draw_rect(Rect2(14.0, s.y - 2.5, maxf(4.0, s.x - 28.0), 2.5), UI.SEAL)


func bind_whisper(show_fn: Callable, hide_fn: Callable) -> void:
	whisper_show = show_fn
	whisper_hide = hide_fn
	if margin_slip != null:
		margin_slip.whisper_show = show_fn
		margin_slip.whisper_hide = hide_fn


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
	return str(active_region)


func is_full_mastery() -> bool:
	var n := GameCatalogView.regions().size()
	if n <= 0:
		return false
	for i in n:
		if _region_state(i) != CodexContract.STATE_CLEARED:
			return false
	return true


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
	# Jump to current frontier visited region, else highest cleared region.
	for i in range(GameCatalogView.regions().size() - 1, -1, -1):
		if i != active_region and _region_state(i) == CodexContract.STATE_VISITED:
			select_region(i, true)
			return
	for i in range(GameCatalogView.regions().size() - 1, -1, -1):
		if i != active_region and _region_state(i) == CodexContract.STATE_CLEARED:
			select_region(i, true)
			return


func focus_featured_region() -> void:
	focus_featured()


func loupe_inspect(global_pos: Vector2) -> Dictionary:
	if stage_frame != null:
		var sr := stage_frame.get_global_rect()
		if sr.has_point(global_pos):
			var st := _region_state(active_region)
			var tex := RegionArt.card_texture(active_region, st)
			var clue := String(rubbing_overlay.clue_text) if (st == CodexContract.STATE_UNVISITED and rubbing_overlay != null) else ""
			return {
				"texture": tex,
				"region": Rect2(Vector2.ZERO, tex.get_size()) if tex != null else Rect2(),
				"stage_rect": Rect2(sr.position - global_position, sr.size),
				"zoom": 3.5,
				"modulate": Color.WHITE,
				"clue": clue,
				"bg_color": Color("ebe2cf"),
			}
	for i in plate_buttons.size():
		var btn := plate_buttons[i]
		if not is_instance_valid(btn) or not btn.visible:
			continue
		var br := btn.get_global_rect()
		if br.has_point(global_pos):
			var st := _region_state(i)
			var tex := RegionArt.card_texture(i, st)
			return {
				"texture": tex,
				"region": Rect2(Vector2.ZERO, tex.get_size()) if tex != null else Rect2(),
				"stage_rect": Rect2(br.position - global_position, br.size),
				"zoom": 2.4,
				"modulate": Color.WHITE,
				"clue": String(GameCatalogView.regions()[i].name) if st != CodexContract.STATE_UNVISITED else GameText.codex_ui("codex_v9.whisper.unvisited_region"),
				"bg_color": Color("f3ead7"),
			}
	return {}


func set_daylight(value: Vector3) -> void:
	daylight = value
	if region_art != null:
		region_art.set_daylight(value)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if margin_slip != null:
		margin_slip.set_motion_enabled(enabled)
	if rubbing_overlay != null:
		rubbing_overlay.motion_enabled = enabled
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


func pulse_active() -> void:
	if _region_state(active_region) != CodexContract.STATE_UNVISITED:
		if region_art != null:
			region_art.pulse_breeze()
		sound_requested.emit(CodexContract.SOUND_INK_BRUSH)
	else:
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP)


func pulse_active_region() -> void:
	pulse_active()


func select_region(idx: int, animated := true) -> void:
	var target := clampi(idx, 0, GameCatalogView.regions().size() - 1)
	var dir := 1 if target >= active_region else -1
	active_region = target
	tuck_margin_slip()
	_hover_stage_idx = -1
	_last_render_sig = _compute_render_sig()
	_refresh_all()
	if animated:
		var st := _region_state(active_region)
		sound_requested.emit(CodexContract.SOUND_BLIND_TAP if st == CodexContract.STATE_UNVISITED else CodexContract.SOUND_PAGE_FLIP)
		page_flipped.emit(dir)


func step_entry(delta: int) -> void:
	var n := GameCatalogView.regions().size()
	var next_idx := posmod(active_region + delta, n)
	var dir := 1 if delta >= 0 else -1
	active_region = next_idx
	tuck_margin_slip()
	_hover_stage_idx = -1
	_last_render_sig = _compute_render_sig()
	_refresh_all()
	var st := _region_state(active_region)
	sound_requested.emit(CodexContract.SOUND_BLIND_TAP if st == CodexContract.STATE_UNVISITED else CodexContract.SOUND_PAGE_FLIP)
	page_flipped.emit(dir)


func step_region(delta: int) -> void:
	step_entry(delta)


func _cleared_set() -> Dictionary:
	var out := {}
	var raw_p: Variant = presentation.get("cleared", [])
	if raw_p is Array:
		for item in raw_p:
			out[GameCatalogView.canonical_stage_id(String(item))] = true
	var raw_c: Variant = codex_data.get("cleared_stages", [])
	if raw_c is Array:
		for item in raw_c:
			out[GameCatalogView.canonical_stage_id(String(item))] = true
	return out


func _region_cleared_count(idx: int) -> int:
	var cleared := _cleared_set()
	var count := 0
	for s in GameCatalogView.STAGES_PER_REGION:
		var st_id := GameCatalogView.expedition_stage_id_at(idx * GameCatalogView.STAGES_PER_REGION + s)
		if cleared.has(st_id):
			count += 1
	return count


func _region_boss_cleared(idx: int) -> bool:
	var cleared := _cleared_set()
	var boss_stage := idx * GameCatalogView.STAGES_PER_REGION + (GameCatalogView.STAGES_PER_REGION - 1)
	return cleared.has(GameCatalogView.expedition_stage_id_at(boss_stage))


func _region_state(idx: int) -> String:
	if _region_boss_cleared(idx):
		return CodexContract.STATE_CLEARED
	if idx == 0 or _region_cleared_count(idx) > 0 or _region_boss_cleared(idx - 1):
		return CodexContract.STATE_VISITED
	return CodexContract.STATE_UNVISITED


func _refresh_all() -> void:
	var cleared_regions := 0
	for i in GameCatalogView.regions().size():
		if _region_state(i) == CodexContract.STATE_CLEARED:
			cleared_regions += 1
	if tally_label != null:
		UI.set_copy(tally_label, "%d / %d" % [cleared_regions, GameCatalogView.regions().size()])
	_refresh_plates()
	_refresh_detail()


func _refresh_plates() -> void:
	for i in plate_buttons.size():
		var btn := plate_buttons[i]
		var st := _region_state(i)
		var is_sel := (i == active_region)
		var reg: Dictionary = GameCatalogView.regions()[i]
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
			UI.set_copy(cap, CodexCard.format_cn_serial(i + 1))
			cap.add_theme_color_override("font_color", Color("a59882"))
			UI.set_copy(prog, "")
		else:
			UI.set_copy(cap, String(reg.name))
			cap.add_theme_color_override("font_color", UI.INK)
			UI.set_copy(prog, "%d/5" % cc if st == CodexContract.STATE_VISITED else "")
			prog.add_theme_color_override("font_color", Color("8a7b66"))
		btn.queue_redraw()
		var ov := btn.get_node_or_null("CraftOverlay")
		if ov != null:
			(ov as Control).queue_redraw()


func _refresh_detail() -> void:
	var idx := active_region
	var st := _region_state(idx)
	var reg: Dictionary = GameCatalogView.regions()[idx]
	var lore: Dictionary = RegionArt.REGION_LORE[idx]
	var cc := _region_cleared_count(idx)
	var unvisited := (st == CodexContract.STATE_UNVISITED)

	region_art.set_daylight(daylight)
	region_art.configure(idx, st)
	region_art.set_motion_enabled(motion_enabled and not unvisited)
	stage_frame.mouse_default_cursor_shape = Control.CURSOR_ARROW if unvisited else Control.CURSOR_POINTING_HAND

	UI.set_copy(name_label, GameText.codex_ui("codex_regions_spread.refresh_detail.name_label_text") if unvisited else String(reg.name))
	expedition_btn.visible = not unvisited

	var status_key := "codex_entry_presenter.refresh_detail_6"
	if st == CodexContract.STATE_CLEARED:
		status_key = "codex_regions_spread.refresh_detail"
	elif st == CodexContract.STATE_VISITED:
		status_key = "codex_regions_spread.refresh_detail_2"
	var facts: Array = [
		["order", GameText.codex_ui("fact.region_order"), str(idx + 1)],
		["progress", GameText.codex_ui("fact.progress"), "%d / 5" % cc],
		["status", GameText.codex_ui("fact.status"), GameText.codex_ui(status_key)],
	]
	var notes: Array = []
	if unvisited:
		var prev_known := idx > 0 and _region_state(idx - 1) != CodexContract.STATE_UNVISITED
		var clue := GameText.codex_ui("codex_regions_spread.refresh_detail.sealed_label_text") % String(GameCatalogView.regions()[idx - 1].name) if prev_known else GameText.codex_ui("codex_regions_spread.refresh_detail.sealed_label_text_2")
		notes.append(["clue", GameText.codex_ui("fact.conditions"), clue])
	detail_facts.set_facts(facts, notes)
	if hanko_seal != null:
		var seal_tone := "gold" if st == CodexContract.STATE_CLEARED else ("moss" if st == CodexContract.STATE_VISITED else "muted")
		hanko_seal.set_seal(GameText.codex_ui(status_key), seal_tone)
	if rubbing_overlay != null:
		var rub_clue := String(notes[0][2]) if not notes.is_empty() else ""
		rubbing_overlay.configure(unvisited, rub_clue)
	stage_beads.visible = not unvisited
	stage_beads.queue_redraw()
	if unvisited:
		var clue_txt := String(notes[0][2]) if not notes.is_empty() else ""
		quote_label.visible = not clue_txt.is_empty()
		UI.set_copy(quote_label, clue_txt)
		quote_label.add_theme_color_override("font_color", Color("7a6c59"))
	else:
		quote_label.visible = true
		UI.set_copy(quote_label, "%s\n%s" % [String(lore.note), CopyFormat.quote(String(lore.quote))])
		quote_label.add_theme_color_override("font_color", Color("3f3326"))

	_refresh_ecology(idx, unvisited)


func _refresh_ecology(idx: int, unvisited: bool) -> void:
	for child in ecology_row.get_children():
		ecology_row.remove_child(child)
		child.queue_free()
	ecology_box.visible = not unvisited
	if unvisited:
		return

	var lbl := Label.new()
	UI.set_copy(lbl, GameText.codex_ui("codex_regions_spread.refresh_ecology.lbl_text"))
	Typography.apply(lbl, &"caption")
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("7b6c58"))
	ecology_row.add_child(lbl)

	# 收集本地域 5 关出现的全部魔物（含第 5 关镇守首领），去重且首领置后标「★」
	var seen_ids: Array[String] = []
	var regulars: Array[String] = []
	var bosses: Array[String] = []
	for s in GameCatalogView.STAGES_PER_REGION:
		var st_idx := idx * GameCatalogView.STAGES_PER_REGION + s
		for ent in GameCatalogView.codex_stage_monster_entries(st_idx):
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
		UI.set_copy(btn, (m_title + " ★ →") if is_boss else (m_title + " →"))
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Typography.apply(btn, &"caption")
		btn.add_theme_font_size_override("font_size", 11)
		_apply_ink_tab_fn.call(btn, true)
		btn.add_theme_color_override("font_color", UI.SEAL if (is_boss and known) else (Color("5a4b38") if known else Color("9e907b")))
		btn.add_theme_color_override("font_hover_color", UI.SEAL)
		btn.pressed.connect(func():
			sound_requested.emit(CodexContract.SOUND_WOOD)
			monster_inspect_requested.emit(vid))
		ecology_row.add_child(btn)


func _draw_stage_beads() -> void:
	if stage_beads == null:
		return
	var s := stage_beads.size
	if s.x < 120.0:
		return
	_stage_bead_rects.clear()
	var cleared := _cleared_set()
	var font := Typography.CAPTION
	var fsize := 11
	var y_mid := 11.0
	var labels: Array[String] = [GameText.codex_ui("codex_regions_spread.draw_stage_beads"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_2"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_3"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_4"), GameText.codex_ui("codex_regions_spread.draw_stage_beads_5")]
	var step := minf(84.0, (s.x - 24.0) / 5.0)
	var start_x := 14.0
	for k in 5:
		var st_idx := active_region * GameCatalogView.STAGES_PER_REGION + k
		var st_id := GameCatalogView.expedition_stage_id_at(st_idx)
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
		var tw := Typography.text_width(font, txt, fsize)
		var t_col := UI.SEAL if (is_hov or (is_boss and is_done)) else (Color("4b3c2d") if is_done else Color("9e907b"))
		Typography.draw_text(stage_beads, font, Vector2(cx - tw * 0.5, 29.0), txt, fsize, t_col)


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
			stage_beads.queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var mb := event as InputEventMouseButton
		for i in _stage_bead_rects.size():
			if _stage_bead_rects[i].has_point(mb.position):
				var st_id := GameCatalogView.expedition_stage_id_at(active_region * GameCatalogView.STAGES_PER_REGION + i)
				sound_requested.emit(CodexContract.SOUND_WOOD)
				expedition_stage_requested.emit(st_id)
				return


func _jump_to_region_expedition() -> void:
	var cleared := _cleared_set()
	var target_stage := active_region * GameCatalogView.STAGES_PER_REGION
	for s in GameCatalogView.STAGES_PER_REGION:
		var idx := active_region * GameCatalogView.STAGES_PER_REGION + s
		if not cleared.has(GameCatalogView.expedition_stage_id_at(idx)):
			target_stage = idx
			break
	sound_requested.emit(CodexContract.SOUND_WOOD)
	expedition_stage_requested.emit(GameCatalogView.expedition_stage_id_at(target_stage))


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
