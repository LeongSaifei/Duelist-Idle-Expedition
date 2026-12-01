class_name ForgeAnvilTable
extends ForgeCloseupBase
## 2. 刀铭铁砧特写台（悬绳刀铭架最高 50 枚 + 钢砧二段挥锤 + 左炭口二段熔毁 + 右水槽淬火砂 + 50 人点将木槽与悬纸点将簿）。

signal inscription_selected(uid: int)
signal recipe_selected(recipe_id: String)
signal craft_mode_toggled(to_craft: bool)
signal anvil_struck
signal equip_toggled(uid: int, member_id: String)
signal salvage_pressed
signal temper_sand_requested

const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UIIcons = preload("res://scripts/views/shared/ui_icons.gd")
const ForgeCraftChrome = preload("res://scripts/views/forge/forge_craft_chrome.gd")
const ShopCraftChrome = preload("res://scripts/views/shop_bag/shop_craft_chrome.gd")

const RAIL_PAGE_SIZE := 6

var _craft_mode := false
var _rack: Array = []
var _rack_cap := 50
var _rack_filter := "all" # "all" | "idle"
var _recipes: Array = []
var _equip_targets: Array = []
var _selected_uid := -1
var _selected_recipe_id := "ironwall"
var _selected_item := {}
var _selected_recipe := {}
var _can_strike := false
var _can_salvage := false
var _salvage_armed := false
var _strike_label := ""
var _temper_ready := 0
var _sand_qty := 0

var _rack_bar: HBoxContainer
var _rack_count_lbl: Label
var _rack_filter_btn: Button
var _rack_scroll: ScrollContainer
var _rack_row: HBoxContainer
var _anvil_btn: Button
var _hearth_btn: Button
var _sand_btn: Button
var _crest_header: HBoxContainer
var _crest_filter_btns := {}
var _crest_prev_btn: Button
var _crest_page_lbl: Label
var _crest_next_btn: Button
var _roster_book_btn: Button
var _crest_row: HBoxContainer
var _focus_slip: PanelContainer
var _slip_title: Label
var _slip_eff: Label
var _cost_row: HBoxContainer
var _reason_lbl: Label

# 50-Hero Rail & Expandable Washi Point-Roster Folio ("悬纸点将簿") state
var _rail_filter := "all" # "all" | "active" | "free"
var _rail_page := 0
var _book_backdrop: Control
var _book_panel: PanelContainer
var _book_title_lbl: Label
var _book_count_lbl: Label
var _book_search: LineEdit
var _book_squad_btns := {}
var _book_job_btns := {}
var _book_grid: GridContainer
var _book_squad := "all" # "all" | "active" | "team0" | "team1" | "free"
var _book_job := ""
var _book_query := ""

# Animated hammer & drag state
var _hammer_t := 0.0
var _dragging_uid := -1
var _dragging_icon: Texture2D
var _drag_origin := Vector2.ZERO
var _drag_pos := Vector2.ZERO
var _drag_active := false


func _init() -> void:
	_setup_stage("inscriptions", 1)
	_build_table()


## ── 统一公共接口 ───────────────────────────────────────────────────────────────
func get_primary_control() -> Button:
	return _anvil_btn


func get_cost_row() -> HBoxContainer:
	return _cost_row


func get_salvage_control() -> Button:
	return _hearth_btn


func is_salvage_armed() -> bool:
	return _salvage_armed


func is_roster_book_open() -> bool:
	return _book_backdrop != null and _book_backdrop.visible


func open_roster_book() -> void:
	if _craft_mode or _selected_item.is_empty():
		return
	_book_backdrop.visible = true
	sound_requested.emit("paper")
	_rebuild_roster_book_grid()


func close_roster_book() -> void:
	if _book_backdrop != null and _book_backdrop.visible:
		if _book_search != null and _book_search.has_focus():
			_book_search.release_focus()
		_book_backdrop.visible = false
		sound_requested.emit("wood")


func handle_escape() -> bool:
	if is_roster_book_open():
		close_roster_book()
		return true
	return false


func reset_transient_state() -> void:
	_dragging_uid = -1
	_drag_active = false
	_danger_flare = 0.90 if _salvage_armed else 0.0
	if _book_backdrop != null and _book_backdrop.visible:
		if _book_search != null and _book_search.has_focus():
			_book_search.release_focus()
		_book_backdrop.visible = false
	if _fx_layer != null:
		_fx_layer.queue_redraw()


func set_equip_targets_preview(targets: Array) -> void:
	_equip_targets = targets
	_rail_filter = "all"
	_rail_page = 0
	_rebuild_crest_rail()


func set_roster_book_filter(squad: String, job := "", query := "") -> void:
	_book_squad = squad
	_book_job = job
	_book_query = query.strip_edges().to_lower()
	_rebuild_roster_book_grid()


func get_crest_rail_state() -> Dictionary:
	var filtered := _filtered_targets(_rail_filter, "", "")
	var page_count := maxi(1, ceili(float(filtered.size()) / float(RAIL_PAGE_SIZE)))
	return {
		"visible_count": _crest_row.get_child_count() if _crest_row != null else 0,
		"filtered_total": filtered.size(),
		"page": _rail_page,
		"page_count": page_count,
		"page_text": _crest_page_lbl.text if _crest_page_lbl != null else "",
		"roster_book_visible": _roster_book_btn != null and _roster_book_btn.visible,
		"roster_book_open": is_roster_book_open(),
		"book_grid_count": _book_grid.get_child_count() if _book_grid != null else 0,
	}


func fire_hammer_fx() -> void:
	_hammer_t = 1.0 if motion_enabled else 0.0
	trigger_impact(5.0, 1.0)
	spawn_ring(Vector2(560, 354), 86.0, Color("fff2c4", 0.92), 0.36)
	spawn_burst(Vector2(560, 344), 28, [Color("fffbe0"), Color("ffd46e"), Color("f0762e")], 290.0, 90.0, 275.0)
	sound_requested.emit("forge_anvil")
	if motion_enabled and is_inside_tree():
		get_tree().create_timer(0.14).timeout.connect(func():
			if is_inside_tree():
				sound_requested.emit("quench_hiss"))


func fire_salvage_fx() -> void:
	trigger_impact(3.0, 0.7)
	spawn_ring(Vector2(156, 412), 72.0, Color("ff7a45", 0.85), 0.40)
	spawn_burst(Vector2(156, 412), 20, [Color("ffad42"), Color("e85624"), Color("ffea99")], -75.0, 40.0, 130.0)


func present_state(data: Dictionary) -> void:
	_craft_mode = bool(data.craft_mode)
	_rack = data.rack
	_rack_cap = int(data.rack_cap)
	_recipes = data.recipes
	_equip_targets = data.equip_targets
	_selected_uid = int(data.selected_uid)
	_selected_recipe_id = String(data.selected_recipe_id)
	_selected_item = data.selected_item
	_selected_recipe = data.selected_recipe
	_can_strike = bool(data.can_strike)
	_can_salvage = bool(data.can_salvage)
	_salvage_armed = bool(data.salvage_armed)
	_strike_label = String(data.strike_label)
	_temper_ready = int(data.temper_ready)
	_sand_qty = int(data.sand_qty)
	_danger_flare = 0.90 if _salvage_armed else 0.0
	_heat_level = 0.50 if _can_strike else 0.15

	_rebuild_rack_row(_rack_cap)
	_rebuild_crest_rail()

	if _craft_mode and not _selected_recipe.is_empty():
		UI.set_copy(_slip_title, String(_selected_recipe.name))
		UI.set_copy(_slip_eff, String(_selected_recipe.effect_text))
	elif not _selected_item.is_empty():
		UI.set_copy(_slip_title, String(_selected_item.label))
		UI.set_copy(_slip_eff, String(_selected_item.effect_text))
	else:
		UI.set_copy(_slip_title, "")
		UI.set_copy(_slip_eff, "")

	fill_cost_row(_cost_row, data.costs, data.stock, true, false)
	var reason := String(data.reason)
	UI.set_copy(_reason_lbl, reason)
	_reason_lbl.visible = not reason.is_empty()

	_sand_btn.visible = (_temper_ready > 0 or _sand_qty > 0) and bool(data.can_sand)
	_sand_btn.queue_redraw()
	_anvil_btn.disabled = not _can_strike
	_anvil_btn.queue_redraw()
	_hearth_btn.visible = not _craft_mode and not _selected_item.is_empty()
	_hearth_btn.disabled = not _can_salvage
	UI.set_copy(_hearth_btn, GameText.forge_ui("forge_page.fill_inscription_rack_mode.salvage_btn_text") if _salvage_armed else Glossary.verb("salvage"))
	_hearth_btn.queue_redraw()


## ── 台面构建 ───────────────────────────────────────────────────────────────────
func _build_table() -> void:
	# Quiet Upper-Right Rack Counter & Idle Filter (visible when player owns > 6 inscriptions, scales to 50!)
	_rack_bar = HBoxContainer.new()
	_rack_bar.name = "AnvilRackToolbar"
	_rack_bar.position = Vector2(848, 60)
	_rack_bar.size = Vector2(196, 24)
	_rack_bar.alignment = BoxContainer.ALIGNMENT_END
	_rack_bar.add_theme_constant_override("separation", 6)
	_rack_bar.visible = false
	add_child(_rack_bar)

	_rack_filter_btn = make_index_chip("只看未装")
	_rack_filter_btn.name = "RackIdleFilterButton"
	_rack_filter_btn.custom_minimum_size = Vector2(66, 22)
	_rack_filter_btn.pressed.connect(func():
		_rack_filter = "idle" if _rack_filter == "all" else "all"
		sound_requested.emit("focus_tick")
		_rebuild_rack_row(_rack_cap))
	_rack_bar.add_child(_rack_filter_btn)

	_rack_count_lbl = Label.new()
	_rack_count_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Typography.apply(_rack_count_lbl, &"caption")
	_rack_count_lbl.add_theme_font_size_override("font_size", 11)
	_rack_count_lbl.add_theme_color_override("font_color", Color("d8c096"))
	_rack_bar.add_child(_rack_count_lbl)

	# Top Recessed Dark-Lacquer Hanging Rack (x=76..1044, y=88..268 — horizontal wheel scroll for up to 50!)
	_rack_scroll = ScrollContainer.new()
	_rack_scroll.name = "AnvilRackScroll"
	_rack_scroll.position = Vector2(78, 92)
	_rack_scroll.size = Vector2(964, 174)
	_rack_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rack_scroll.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				var delta_x := -118 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 118
				_rack_scroll.scroll_horizontal = maxi(0, _rack_scroll.scroll_horizontal + delta_x)
				accept_event())
	add_child(_rack_scroll)

	_rack_row = HBoxContainer.new()
	_rack_row.name = "AnvilRackRow"
	_rack_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rack_row.add_theme_constant_override("separation", 10)
	_rack_scroll.add_child(_rack_row)

	# Left Smoldering Salvage Hearth Mouth (x=48..264, y=324..504)
	_hearth_btn = Button.new()
	_hearth_btn.name = "SalvageHearth"
	_hearth_btn.position = Vector2(48, 324)
	_hearth_btn.size = Vector2(216, 180)
	prep_hit_button(_hearth_btn)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		_hearth_btn.add_theme_color_override(st, Color(0, 0, 0, 0))
	_hearth_btn.draw.connect(_draw_hearth_overlay)
	_hearth_btn.pressed.connect(func(): salvage_pressed.emit())
	_hearth_btn.mouse_entered.connect(func():
		if _can_salvage:
			_danger_flare = 0.65
			sound_requested.emit("hall_hover")
		_hearth_btn.queue_redraw())
	_hearth_btn.mouse_exited.connect(func():
		_danger_flare = 0.90 if _salvage_armed else 0.0
		_hearth_btn.queue_redraw())
	add_child(_hearth_btn)

	# Center Interactive Cast-Iron Anvil Face (x=324..788, y=300..524)
	_anvil_btn = Button.new()
	_anvil_btn.name = "ForgeAnvilHit"
	_anvil_btn.position = Vector2(324, 300)
	_anvil_btn.size = Vector2(464, 224)
	prep_hit_button(_anvil_btn)
	_anvil_btn.draw.connect(_draw_anvil_overlay)
	_anvil_btn.pressed.connect(func():
		if _can_strike:
			anvil_struck.emit()
		else:
			sound_requested.emit("locked_thud"))
	_anvil_btn.mouse_entered.connect(func():
		_heat_level = 0.78 if _can_strike else 0.25
		_anvil_btn.queue_redraw())
	_anvil_btn.mouse_exited.connect(func():
		_heat_level = 0.45 if _can_strike else 0.15
		_anvil_btn.queue_redraw())
	add_child(_anvil_btn)

	# Right Quenching Bucket Temper-Sand Pouch
	_sand_btn = Button.new()
	_sand_btn.name = "SprinkleTemperSandButton"
	_sand_btn.position = Vector2(852, 354)
	_sand_btn.size = Vector2(204, 146)
	_sand_btn.visible = false
	prep_hit_button(_sand_btn)
	_sand_btn.draw.connect(_draw_sand_pouch)
	_sand_btn.pressed.connect(func(): temper_sand_requested.emit())
	add_child(_sand_btn)

	# Minimal Floating Appraisal & Cost Slip centered cleanly right below anvil stump
	_focus_slip = make_focus_slip_panel(true)
	_focus_slip.name = "AnvilFocusSlip"
	_focus_slip.position = Vector2(360, 424)
	_focus_slip.custom_minimum_size = Vector2(400, 74)
	add_child(_focus_slip)

	var fcol := VBoxContainer.new()
	fcol.alignment = BoxContainer.ALIGNMENT_CENTER
	fcol.add_theme_constant_override("separation", 4)
	_focus_slip.add_child(fcol)

	var top_r := HBoxContainer.new()
	top_r.alignment = BoxContainer.ALIGNMENT_CENTER
	top_r.add_theme_constant_override("separation", 10)
	fcol.add_child(top_r)

	_slip_title = Label.new()
	Typography.apply(_slip_title, &"heading")
	_slip_title.add_theme_font_size_override("font_size", 14)
	_slip_title.add_theme_color_override("font_color", Color("fbf0d6"))
	top_r.add_child(_slip_title)

	_slip_eff = Label.new()
	Typography.apply(_slip_eff, &"caption")
	_slip_eff.add_theme_font_size_override("font_size", 12)
	_slip_eff.add_theme_color_override("font_color", Color("9de899"))
	top_r.add_child(_slip_eff)

	_cost_row = HBoxContainer.new()
	_cost_row.name = "AnvilCostRow"
	_cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cost_row.add_theme_constant_override("separation", 12)
	fcol.add_child(_cost_row)

	_reason_lbl = Label.new()
	_reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Typography.apply(_reason_lbl, &"caption")
	_reason_lbl.add_theme_font_size_override("font_size", 11)
	_reason_lbl.add_theme_color_override("font_color", COST_SHORTAGE_COLOR)
	_reason_lbl.visible = false
	fcol.add_child(_reason_lbl)

	# Upper Carved Index Rim for 50-Hero Samurai Crest Trough (x=56..1064, y=533..561)
	_crest_header = HBoxContainer.new()
	_crest_header.name = "CrestRailHeader"
	_crest_header.position = Vector2(56, 533)
	_crest_header.size = Vector2(1008, 28)
	_crest_header.add_theme_constant_override("separation", 6)
	add_child(_crest_header)

	for pair in [["all", "全部"], ["active", "出阵"], ["free", "未铭"]]:
		var fkey: String = pair[0]
		var flbl: String = pair[1]
		var fb := make_index_chip(flbl)
		fb.name = "CrestFilter_" + fkey
		var k_cap := fkey
		fb.pressed.connect(func():
			_rail_filter = k_cap
			_rail_page = 0
			sound_requested.emit("focus_tick")
			_rebuild_crest_rail())
		_crest_header.add_child(fb)
		_crest_filter_btns[fkey] = fb

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crest_header.add_child(spacer)

	_crest_prev_btn = make_index_chip("‹")
	_crest_prev_btn.name = "CrestPrevPage"
	_crest_prev_btn.custom_minimum_size = Vector2(28, 24)
	_crest_prev_btn.pressed.connect(func():
		if _rail_page > 0:
			_rail_page -= 1
			sound_requested.emit("paper")
			_rebuild_crest_rail())
	_crest_header.add_child(_crest_prev_btn)

	_crest_page_lbl = Label.new()
	_crest_page_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_crest_page_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crest_page_lbl.custom_minimum_size = Vector2(46, 24)
	Typography.apply(_crest_page_lbl, &"caption")
	_crest_page_lbl.add_theme_font_size_override("font_size", 11)
	_crest_page_lbl.add_theme_color_override("font_color", Color("d8c096"))
	_crest_header.add_child(_crest_page_lbl)

	_crest_next_btn = make_index_chip("›")
	_crest_next_btn.name = "CrestNextPage"
	_crest_next_btn.custom_minimum_size = Vector2(28, 24)
	_crest_next_btn.pressed.connect(func():
		_rail_page += 1
		sound_requested.emit("paper")
		_rebuild_crest_rail())
	_crest_header.add_child(_crest_next_btn)

	_roster_book_btn = make_index_chip("名册 ▾")
	_roster_book_btn.name = "OpenRosterBookButton"
	_roster_book_btn.custom_minimum_size = Vector2(88, 24)
	_roster_book_btn.pressed.connect(func(): open_roster_book())
	_crest_header.add_child(_roster_book_btn)

	# Bottom Samurai Crest Rail (x=56..1064, y=570..666 — 6 paged crest plaques per page)
	_crest_row = HBoxContainer.new()
	_crest_row.name = "SamuraiCrestRail"
	_crest_row.position = Vector2(56, 570)
	_crest_row.size = Vector2(1008, 96)
	_crest_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_crest_row.add_theme_constant_override("separation", 10)
	_crest_row.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and _rail_page > 0:
				_rail_page -= 1
				sound_requested.emit("focus_tick")
				_rebuild_crest_rail()
				accept_event()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				var total := _filtered_targets(_rail_filter, "", "").size()
				var max_p := maxi(0, (total - 1) / RAIL_PAGE_SIZE)
				if _rail_page < max_p:
					_rail_page += 1
					sound_requested.emit("focus_tick")
					_rebuild_crest_rail()
					accept_event())
	add_child(_crest_row)

	_build_roster_book_overlay()


func _build_roster_book_overlay() -> void:
	_book_backdrop = Control.new()
	_book_backdrop.name = "RosterBookOverlay"
	_book_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_book_backdrop.visible = false
	_book_backdrop.z_index = 30
	_book_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_book_backdrop.draw.connect(func():
		_book_backdrop.draw_rect(Rect2(Vector2.ZERO, _book_backdrop.size), Color(0.06, 0.04, 0.02, 0.62)))
	_book_backdrop.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				if not Rect2(_book_panel.position, _book_panel.size).has_point(mb.position):
					close_roster_book()
					accept_event())
	add_child(_book_backdrop)

	_book_panel = PanelContainer.new()
	_book_panel.name = "RosterBookPanel"
	_book_panel.position = Vector2(76, 86)
	_book_panel.size = Vector2(968, 566)
	var pstyle := UI.flat_box({
		"bg_color": Color("2a1b12fa"),
		"corner_radius": 4,
		"shadow_size": 16,
		"shadow_offset": Vector2(0, 6),
		"shadow_color": Color(0.04, 0.02, 0.01, 0.65),
		"content_margin_left": 18.0,
		"content_margin_right": 18.0,
		"content_margin_top": 14.0,
		"content_margin_bottom": 16.0,
	})
	_book_panel.add_theme_stylebox_override("panel", pstyle)
	_book_panel.draw.connect(func():
		var s := _book_panel.size
		_book_panel.draw_rect(Rect2(4.0, 0.0, s.x - 8.0, 2.0), Color("d6b268", 0.55))
		_book_panel.draw_rect(Rect2(4.0, s.y - 2.0, s.x - 8.0, 2.0), Color("8a6638", 0.35)))
	_book_backdrop.add_child(_book_panel)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 10)
	_book_panel.add_child(root_col)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_col.add_child(hdr)

	_book_title_lbl = Label.new()
	Typography.apply(_book_title_lbl, &"heading")
	_book_title_lbl.add_theme_font_size_override("font_size", 16)
	_book_title_lbl.add_theme_color_override("font_color", Color("fbf0d6"))
	hdr.add_child(_book_title_lbl)

	_book_count_lbl = Label.new()
	Typography.apply(_book_count_lbl, &"caption")
	_book_count_lbl.add_theme_font_size_override("font_size", 12)
	_book_count_lbl.add_theme_color_override("font_color", Color("c9b087"))
	hdr.add_child(_book_count_lbl)

	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(hsp)

	_book_search = LineEdit.new()
	_book_search.name = "RosterBookSearch"
	_book_search.placeholder_text = "搜名 / 职业"
	_book_search.custom_minimum_size = Vector2(184, 28)
	_book_search.clear_button_enabled = true
	Typography.apply(_book_search, &"caption")
	_book_search.add_theme_font_size_override("font_size", 12)
	_book_search.add_theme_color_override("font_color", Color("fbf0d6"))
	_book_search.add_theme_color_override("font_placeholder_color", Color("968068"))
	var sbox := UI.flat_box({
		"bg_color": Color("1c120c"),
		"corner_radius": 3,
		"content_margin_left": 10.0,
		"content_margin_right": 8.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})
	_book_search.add_theme_stylebox_override("normal", sbox)
	_book_search.add_theme_stylebox_override("focus", sbox)
	_book_search.text_changed.connect(func(txt: String):
		_book_query = txt.strip_edges().to_lower()
		_rebuild_roster_book_grid())
	hdr.add_child(_book_search)

	var close_b := make_index_chip("✕")
	close_b.name = "CloseRosterBookButton"
	close_b.custom_minimum_size = Vector2(30, 28)
	close_b.pressed.connect(func(): close_roster_book())
	hdr.add_child(close_b)

	var fbar := HBoxContainer.new()
	fbar.add_theme_constant_override("separation", 6)
	root_col.add_child(fbar)

	for sp in [["all", "全部"], ["active", "出阵"], ["team0", Glossary.team_name(0)], ["team1", Glossary.team_name(1)], ["free", "未铭"]]:
		var sk: String = sp[0]
		var sb := make_index_chip(String(sp[1]))
		sb.name = "BookSquad_" + sk
		var cap_s := sk
		sb.pressed.connect(func():
			_book_squad = cap_s
			sound_requested.emit("focus_tick")
			_rebuild_roster_book_grid())
		fbar.add_child(sb)
		_book_squad_btns[sk] = sb

	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fbar.add_child(fsp)

	var all_job_b := make_index_chip("全职")
	all_job_b.name = "BookJob_all"
	all_job_b.pressed.connect(func():
		_book_job = ""
		sound_requested.emit("focus_tick")
		_rebuild_roster_book_grid())
	fbar.add_child(all_job_b)
	_book_job_btns[""] = all_job_b

	for jid: String in Glossary.JOB_ORDER:
		var jb := make_index_chip(Glossary.job_name(jid))
		jb.name = "BookJob_" + jid
		jb.custom_minimum_size = Vector2(46, 24)
		var cap_j := jid
		jb.pressed.connect(func():
			_book_job = "" if _book_job == cap_j else cap_j
			sound_requested.emit("focus_tick")
			_rebuild_roster_book_grid())
		fbar.add_child(jb)
		_book_job_btns[jid] = jb

	var sc := ScrollContainer.new()
	sc.name = "RosterBookScroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_col.add_child(sc)

	_book_grid = GridContainer.new()
	_book_grid.name = "RosterBookGrid"
	_book_grid.columns = 5
	_book_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_book_grid.add_theme_constant_override("h_separation", 10)
	_book_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_book_grid)


## ── 50 人智能排序与筛选 ────────────────────────────────────────────────────────
func _sorted_targets() -> Array:
	var owner_id := String(_selected_item.get("owner", ""))
	var list := _equip_targets.duplicate()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_own := (String(a.id) == owner_id)
		var b_own := (String(b.id) == owner_id)
		if a_own != b_own:
			return a_own
		var ta := int(a.get("team", -1))
		var tb := int(b.get("team", -1))
		var ra := ta if ta >= 0 else 99
		var rb := tb if tb >= 0 else 99
		if ra != rb:
			return ra < rb
		var la := int(a.get("level", 1))
		var lb := int(b.get("level", 1))
		if la != lb:
			return la > lb
		return String(a.id) < String(b.id))
	return list


func _filtered_targets(squad_mode: String, job_filter: String, query: String) -> Array:
	var owner_id := String(_selected_item.get("owner", ""))
	var out: Array = []
	for t: Dictionary in _sorted_targets():
		var tid := String(t.id)
		var is_own := (tid == owner_id)
		var team_i := int(t.get("team", -1))
		var has_ins := int(t.get("inscription_uid", 0)) > 0
		match squad_mode:
			"active":
				if team_i < 0 and not is_own:
					continue
			"team0":
				if team_i != 0:
					continue
			"team1":
				if team_i != 1:
					continue
			"free":
				if has_ins and not is_own:
					continue
		if not job_filter.is_empty() and String(t.get("job", "")) != job_filter:
			continue
		if not query.is_empty():
			var hay := (String(t.get("name", "")) + " " + Glossary.job_name(String(t.get("job", ""))) + " " + String(t.get("inscription_label", ""))).to_lower()
			if not hay.contains(query):
				continue
		out.append(t)
	return out


func _rebuild_roster_book_grid() -> void:
	if _book_grid == null:
		return
	for c in _book_grid.get_children():
		_book_grid.remove_child(c)
		c.queue_free()
	if _selected_item.is_empty():
		return
	var owner_id := String(_selected_item.get("owner", ""))
	var cur_uid := int(_selected_item.uid)
	var owner_locked := bool(_selected_item.get("owner_locked", false))
	var matches := _filtered_targets(_book_squad, _book_job, _book_query)
	UI.set_copy(_book_title_lbl, "为“%s”点将" % String(_selected_item.get("label", "")))
	UI.set_copy(_book_count_lbl, "%d / %d 人" % [matches.size(), _equip_targets.size()])
	for sk in _book_squad_btns:
		style_index_chip(_book_squad_btns[sk], sk == _book_squad)
	for jk in _book_job_btns:
		style_index_chip(_book_job_btns[jk], jk == _book_job)
	for t: Dictionary in matches:
		var tid := String(t.id)
		var is_mine := (tid == owner_id)
		var locked := bool(t.locked) or (owner_locked and not is_mine)
		var card := Button.new()
		card.name = "BookCrest_" + tid
		card.custom_minimum_size = Vector2(174, 82)
		card.disabled = locked
		prep_hit_button(card)
		var t_copy := t
		card.draw.connect(func(): _draw_crest_plaque(card, t_copy, is_mine, locked))
		card.pressed.connect(func():
			equip_toggled.emit(cur_uid, "" if is_mine else tid)
			close_roster_book())
		_book_grid.add_child(card)


## ── 悬绳刀铭架（支持最高 50 枚刀铭 + 未装速筛）──────────────────────────────────
func _rebuild_rack_row(rack_cap: int) -> void:
	for child in _rack_row.get_children():
		_rack_row.remove_child(child)
		child.queue_free()

	if _rack_bar != null:
		_rack_bar.visible = (not _craft_mode) and _rack.size() > 6
		UI.set_copy(_rack_count_lbl, "%d / %d" % [_rack.size(), rack_cap])
		style_index_chip(_rack_filter_btn, _rack_filter == "idle")

	if _craft_mode:
		if not _rack.is_empty():
			var back_peg := Button.new()
			back_peg.name = "BackToRackPeg"
			back_peg.custom_minimum_size = Vector2(78, 152)
			prep_hit_button(back_peg)
			back_peg.draw.connect(func():
				var hov := back_peg.is_hovered()
				back_peg.draw_rect(Rect2(6, 22, back_peg.size.x - 12, 108), Color("422b1c") if hov else Color("2c1c12"))
				var fc := Typography.CAPTION
				if fc != null:
					var t := "‹ 刃架"
					var tsz := Typography.text_size(fc, t, 12)
					Typography.draw_text(back_peg, fc, Vector2(roundf((back_peg.size.x - tsz.x) * 0.5), 80.0), t, 12, Color("f5dec0")))
			back_peg.pressed.connect(func():
				sound_requested.emit("paper")
				craft_mode_toggled.emit(false))
			_rack_row.add_child(back_peg)
		for rec in _recipes:
			var rid := String(rec.id)
			var is_sel := (rid == _selected_recipe_id)
			var peg := _make_medallion_peg(String(rec.name), UIIcons.item_at(ForgeCraftChrome.inscription_icon_id(rid), 48), Color(String(rec.get("accent", "a83928"))), 0, false, is_sel)
			peg.pressed.connect(func():
				sound_requested.emit("anvil_tink")
				recipe_selected.emit(rid))
			_rack_row.add_child(peg)
	else:
		for item in _rack:
			var uid := int(item.uid)
			var is_eq := not String(item.get("owner", "")).is_empty()
			if _rack_filter == "idle" and is_eq and uid != _selected_uid:
				continue
			var is_sel := (uid == _selected_uid)
			var icon_t: Texture2D = UIIcons.item_at(ForgeCraftChrome.inscription_icon_id(String(item.get("kind", "ironwall"))), 48)
			var peg := _make_medallion_peg(String(item.name), icon_t, Color(String(item.get("accent", "a83928"))), int(item.tier), is_eq, is_sel)
			peg.gui_input.connect(func(ev: InputEvent): _on_peg_gui_input(ev, uid, icon_t, peg))
			_rack_row.add_child(peg)
		# Trailing Brass "+" Forging Stamp Peg
		var add_peg := Button.new()
		add_peg.name = "ForgeNewStampPeg"
		add_peg.custom_minimum_size = Vector2(104, 152)
		add_peg.disabled = _rack.size() >= rack_cap
		prep_hit_button(add_peg)
		add_peg.draw.connect(func():
			var w := add_peg.size.x
			var hov := add_peg.is_hovered() and not add_peg.disabled
			if hov:
				ShopCraftChrome.draw_soft_glow(add_peg, Vector2(w * 0.5, 76.0), 42.0, Color(0.96, 0.58, 0.24, 0.30))
			var cc := Color("f2ce78") if hov else (Color("c9a252", 0.85) if not add_peg.disabled else Color("6b5a49", 0.45))
			add_peg.draw_line(Vector2(w * 0.5, 0.0), Vector2(w * 0.5, 34.0), Color("8a6a3d", 0.70), 2.0)
			add_peg.draw_circle(Vector2(w * 0.5, 6.0), 3.0, Color("d4a44a"))
			var pr := Rect2(12.0, 34.0 - (3.0 if hov else 0.0), w - 24.0, 86.0)
			add_peg.draw_rect(Rect2(pr.position + Vector2(0, 4), pr.size), Color(0.04, 0.02, 0.01, 0.42))
			add_peg.draw_rect(pr, Color("382518") if hov else Color("291b12"))
			add_peg.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 2.0), Color("d4a44a", 0.65 if hov else 0.30))
			add_peg.draw_rect(Rect2(w * 0.5 - 11.0, pr.position.y + 30.0, 22.0, 3.0), cc)
			add_peg.draw_rect(Rect2(w * 0.5 - 1.5, pr.position.y + 20.5, 3.0, 22.0), cc)
			var fc := Typography.CAPTION
			if fc != null:
				var t := Glossary.verb("inscribe") if not add_peg.disabled else GameText.forge_ui("forge_craft_chrome.draw.t_2")
				var tsz := Typography.text_size(fc, t, 11)
				Typography.draw_text(add_peg, fc, Vector2(roundf((w - tsz.x) * 0.5), pr.end.y - 10.0), t, 11, cc))
		add_peg.pressed.connect(func():
			sound_requested.emit("paper")
			craft_mode_toggled.emit(true))
		_rack_row.add_child(add_peg)


func _make_medallion_peg(title: String, icon_t: Texture2D, accent: Color, tier: int, equipped: bool, is_sel: bool) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(108, 152)
	prep_hit_button(btn)
	btn.draw.connect(func():
		var w := btn.size.x
		var hov := btn.is_hovered()
		btn.draw_line(Vector2(w * 0.5, 0.0), Vector2(w * 0.5, 40.0), Color("a83928") if (is_sel or equipped) else Color("856749"), 2.2)
		btn.draw_circle(Vector2(w * 0.5, 6.0), 3.0, Color("d4a44a"))
		if is_sel or hov:
			ShopCraftChrome.draw_soft_glow(btn, Vector2(w * 0.5, 72.0), 46.0, Color(accent.r, accent.g, accent.b, 0.42 if is_sel else 0.20))
		var lift := 4.0 if (is_sel or hov) else 0.0
		var pr := Rect2(12.0, 34.0 - lift, w - 24.0, 86.0)
		btn.draw_rect(Rect2(pr.position + Vector2(0, 4), pr.size), Color(0.04, 0.02, 0.01, 0.50))
		btn.draw_rect(pr, Color("f6eedc") if is_sel else Color("2b1d14"))
		if is_sel:
			btn.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 3.0), accent)
		else:
			btn.draw_rect(Rect2(pr.position.x, pr.end.y - 2.0, pr.size.x, 2.0), Color("8c6848", 0.35))
		if icon_t != null:
			btn.draw_texture_rect(icon_t, Rect2(roundf((w - 44.0) * 0.5), roundf(pr.position.y + 12.0), 44.0, 44.0), false)
		if tier > 0:
			for ti in range(3):
				var rc := Color("d4a44a") if ti < tier else Color(0.55, 0.45, 0.35, 0.30)
				btn.draw_rect(Rect2(pr.position.x + 7.0 + float(ti) * 7.0, pr.position.y + 7.0, 4.5, 4.5), rc)
		if equipped:
			var sc := Vector2(pr.end.x - 11.0, pr.position.y + 11.0)
			btn.draw_circle(sc, 8.5, Color("b23828"))
			var fc0 := Typography.CAPTION
			if fc0 != null:
				var eq_t := GameText.forge_ui("forge_page.fill_inscription_rack_mode_3")
				var esz := Typography.text_size(fc0, eq_t, 10)
				Typography.draw_text(btn, fc0, Vector2(roundf(sc.x - esz.x * 0.5), sc.y + 3.5), eq_t, 10, Color("fbf0da"))
		var fc := Typography.CAPTION
		if fc != null:
			var nsz := Typography.text_size(fc, title, 11)
			Typography.draw_text(btn, fc, Vector2(roundf((w - nsz.x) * 0.5), pr.end.y - 9.0), title, 11, UI.INK if is_sel else Color("efe2c9")))
	return btn


## ── 底部点将槽与三行对齐木牌绘制 ───────────────────────────────────────────────
func _rebuild_crest_rail() -> void:
	for child in _crest_row.get_children():
		_crest_row.remove_child(child)
		child.queue_free()
	var show_rail := not _craft_mode and not _selected_item.is_empty()
	if _crest_header != null:
		_crest_header.visible = show_rail
	if not show_rail:
		if is_roster_book_open():
			close_roster_book()
		return
	var owner_id := String(_selected_item.get("owner", ""))
	var cur_uid := int(_selected_item.uid)
	var owner_locked := bool(_selected_item.get("owner_locked", false))
	var total_roster := _equip_targets.size()
	var has_active := false
	for t: Dictionary in _equip_targets:
		if int(t.get("team", -1)) >= 0:
			has_active = true
			break
	if _rail_filter == "active" and not has_active:
		_rail_filter = "all"
	var filtered := _filtered_targets(_rail_filter, "", "")
	if filtered.is_empty() and total_roster > 0 and _rail_filter != "all":
		_rail_filter = "all"
		filtered = _filtered_targets("all", "", "")
	var page_count := maxi(1, ceili(float(filtered.size()) / float(RAIL_PAGE_SIZE)))
	_rail_page = clampi(_rail_page, 0, page_count - 1)
	var start_idx := _rail_page * RAIL_PAGE_SIZE
	var end_idx := mini(filtered.size(), start_idx + RAIL_PAGE_SIZE)

	for fk in _crest_filter_btns:
		var fb: Button = _crest_filter_btns[fk]
		if fk == "active":
			fb.visible = total_roster > 4 and has_active
		else:
			fb.visible = total_roster > 4 or fk == "all"
		style_index_chip(fb, fk == _rail_filter)
	if _crest_filter_btns.has("all"):
		UI.set_copy(_crest_filter_btns["all"], "全部 %d" % total_roster)
	var need_paging := page_count > 1
	_crest_prev_btn.visible = need_paging
	_crest_prev_btn.disabled = _rail_page <= 0
	_crest_page_lbl.visible = need_paging
	UI.set_copy(_crest_page_lbl, "%d / %d" % [_rail_page + 1, page_count])
	_crest_next_btn.visible = need_paging
	_crest_next_btn.disabled = _rail_page >= page_count - 1
	style_index_chip(_crest_prev_btn, false)
	style_index_chip(_crest_next_btn, false)
	_roster_book_btn.visible = total_roster > RAIL_PAGE_SIZE
	UI.set_copy(_roster_book_btn, "名册 %d ▾" % total_roster)
	style_index_chip(_roster_book_btn, is_roster_book_open(), true)

	for idx in range(start_idx, end_idx):
		var t: Dictionary = filtered[idx]
		var tid := String(t.id)
		var is_mine := (tid == owner_id)
		var locked := bool(t.locked) or (owner_locked and not is_mine)
		var card := Button.new()
		card.name = "Crest_" + tid
		card.custom_minimum_size = Vector2(154, 84)
		card.disabled = locked
		prep_hit_button(card)
		var t_copy := t
		card.draw.connect(func(): _draw_crest_plaque(card, t_copy, is_mine, locked))
		card.pressed.connect(func(): equip_toggled.emit(cur_uid, "" if is_mine else tid))
		_crest_row.add_child(card)
	if is_roster_book_open():
		_rebuild_roster_book_grid()


func _draw_crest_plaque(btn: Button, target: Dictionary, is_mine: bool, locked: bool) -> void:
	var w := btn.size.x
	var h := btn.size.y
	var hero_name := String(target.get("name", ""))
	var job_id := String(target.get("job", ""))
	var lv := int(target.get("level", 1))
	var team_i := int(target.get("team", -1))
	var other_lbl := String(target.get("inscription_label", ""))
	var hov := btn.is_hovered() and not locked
	var drag_over := _drag_active and not locked and Rect2(btn.global_position, btn.size).has_point(get_global_mouse_position())
	var lift := 3.0 if (is_mine or hov or drag_over) else 0.0
	var r := Rect2(3.0, 6.0 - lift, w - 6.0, h - 10.0)
	btn.draw_rect(Rect2(r.position + Vector2(0, 3), r.size), Color(0.04, 0.02, 0.01, 0.48))
	var bg := Color("362418") if locked else (Color("f6eedc") if (is_mine or drag_over) else (Color("543925") if hov else Color("3e291b")))
	btn.draw_rect(r, bg)
	if team_i == 0 or team_i == 1:
		var tcol := Color("b8432e") if team_i == 0 else Color("3c648f")
		btn.draw_rect(Rect2(r.position.x, r.position.y, 4.0, r.size.y), tcol if not locked else Color("7d7063"))
	if is_mine or drag_over:
		btn.draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 3.0), Color("b83e2b"))
		btn.draw_circle(Vector2(r.end.x - 12.0, r.position.y + 13.0), 4.5, Color("b83e2b"))
		btn.draw_circle(Vector2(r.end.x - 13.0, r.position.y + 12.0), 1.5, Color("ffd9c2"))
	else:
		btn.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color("d6b272", 0.38 if hov else 0.16))
	var fh := Typography.HEADING
	var fc := Typography.CAPTION
	# Row 1 (top metadata): left team/job tag (>= 11px), right Typography.draw_level (Lv N)
	if fc != null:
		var tag_s := Glossary.team_name(team_i) if (team_i == 0 or team_i == 1) else Glossary.job_name(job_id)
		var tag_col := (Color("b8432e") if team_i == 0 else (Color("4e7eb0") if team_i == 1 else (Color("7d6850") if is_mine else Color("bba37d"))))
		if locked:
			tag_col = Color("857566")
		Typography.draw_text(btn, fc, Vector2(r.position.x + 10.0, r.position.y + 18.0), tag_s, 11, tag_col)
		var lv_w := Typography.level_width(lv, 11)
		var lv_x := r.end.x - lv_w - (22.0 if (is_mine or drag_over) else 10.0)
		Typography.draw_level(btn, Vector2(roundf(lv_x), r.position.y + 18.0), lv, 11, Color("7d6850") if (is_mine or drag_over) else Color("b39a76"))
	# Row 2 (middle hero name): dead-center horizontally
	if fh != null:
		var tsz := Typography.text_size(fh, hero_name, 14)
		var col := Color("8a7865") if locked else (UI.INK if (is_mine or drag_over) else Color("f6ead0"))
		Typography.draw_text(btn, fh, Vector2(roundf((w - tsz.x) * 0.5), r.position.y + 43.0), hero_name, 14, col)
	# Row 3 (bottom inscription status >= 11px): dead-center on uniform baseline
	if fc != null:
		var sub := "远征中" if locked else ("已系铭" if is_mine else (other_lbl if not other_lbl.is_empty() else "待系铭"))
		var ssz := Typography.text_size(fc, sub, 11)
		var scol := Color("8a7865") if locked else (Color("a83223") if is_mine else (Color("e8c484") if not other_lbl.is_empty() else Color("a89270")))
		Typography.draw_text(btn, fc, Vector2(roundf((w - ssz.x) * 0.5), r.end.y - 8.0), sub, 11, scol)


## ── 悬绳拖拽与铁砧/炭炉绘制 ────────────────────────────────────────────────────
func _on_peg_gui_input(ev: InputEvent, uid: int, icon_t: Texture2D, btn: Button) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := ev as InputEventMouseButton
		if mb.pressed:
			_dragging_uid = uid
			_dragging_icon = icon_t
			_drag_origin = btn.global_position + mb.position - global_position
			_drag_pos = _drag_origin
			_drag_active = false
		else:
			if _drag_active and _dragging_uid == uid:
				_finish_peg_drop(uid, btn.global_position + mb.position - global_position)
			else:
				sound_requested.emit("anvil_tink")
				inscription_selected.emit(uid)
			_dragging_uid = -1
			_drag_active = false
			_danger_flare = 0.90 if _salvage_armed else 0.0
			if _fx_layer != null:
				_fx_layer.queue_redraw()
	elif ev is InputEventMouseMotion and _dragging_uid == uid:
		var cur := btn.global_position + (ev as InputEventMouseMotion).position - global_position
		_drag_pos = cur
		if cur.distance_to(_drag_origin) > 10.0:
			_drag_active = true
			_danger_flare = 1.0 if Rect2(_hearth_btn.position, _hearth_btn.size).has_point(cur) else (0.90 if _salvage_armed else 0.0)
			for c in _crest_row.get_children():
				(c as Control).queue_redraw()
			if _fx_layer != null:
				_fx_layer.queue_redraw()


func _finish_peg_drop(uid: int, pos: Vector2) -> void:
	if Rect2(_hearth_btn.position, _hearth_btn.size).has_point(pos):
		if _selected_uid != uid:
			inscription_selected.emit(uid)
		salvage_pressed.emit()
		return
	for child in _crest_row.get_children():
		var btn := child as Button
		if btn == null or btn.disabled:
			continue
		var r := Rect2(btn.global_position - global_position, btn.size)
		if r.has_point(pos):
			var tid := btn.name.trim_prefix("Crest_")
			equip_toggled.emit(uid, tid)
			return
	if _roster_book_btn != null and _roster_book_btn.visible:
		var br := Rect2(_roster_book_btn.global_position - global_position, _roster_book_btn.size)
		if br.has_point(pos):
			if _selected_uid != uid:
				inscription_selected.emit(uid)
			open_roster_book()
			return
	if Rect2(_anvil_btn.position, _anvil_btn.size).has_point(pos):
		if _selected_uid != uid:
			inscription_selected.emit(uid)
		elif _can_strike:
			anvil_struck.emit()
		return
	inscription_selected.emit(uid)


func _tick_table(dt: float) -> void:
	if _hammer_t > 0.0:
		_hammer_t = maxf(0.0, _hammer_t - dt * 4.2)
		_anvil_btn.queue_redraw()


func _draw_anvil_overlay() -> void:
	var cx := _anvil_btn.size.x * 0.5
	var face_y := 54.0
	var hov := _anvil_btn.is_hovered()
	var icon_id := ""
	if _craft_mode and not _selected_recipe.is_empty():
		icon_id = ForgeCraftChrome.inscription_icon_id(String(_selected_recipe.id))
	elif not _selected_item.is_empty():
		icon_id = ForgeCraftChrome.inscription_icon_id(String(_selected_item.get("kind", "ironwall")))
	if not icon_id.is_empty():
		var glow_a := (0.48 if hov else 0.28) if _can_strike else 0.14
		ShopCraftChrome.draw_soft_glow(_anvil_btn, Vector2(cx, face_y), 58.0, Color(1.0, 0.52, 0.18, glow_a))
		var tex: Texture2D = UIIcons.item_at(icon_id, 48)
		if tex != null:
			_anvil_btn.draw_texture_rect(tex, Rect2(roundf(cx - 26.0), roundf(face_y - 34.0), 52.0, 52.0), false)
	var swing := 0.0
	if _hammer_t > 0.0:
		var p := 1.0 - _hammer_t
		if p < 0.22:
			swing = -sin((p / 0.22) * PI * 0.5) * 0.34
		else:
			swing = sin(((p - 0.22) / 0.78) * PI) * 1.18
	elif hov and _can_strike:
		swing = -0.10 + (sin(_clock * 4.0) * 0.04 if motion_enabled else 0.0)
	var pivot := Vector2(cx + 88.0, face_y + 18.0)
	var ang := -0.62 - swing * 0.92
	var handle_len := 44.0
	var head_pos := pivot + Vector2(cos(ang), sin(ang)) * handle_len
	_anvil_btn.draw_line(pivot, head_pos, Color("7a5030"), 6.0)
	_anvil_btn.draw_line(pivot, head_pos, Color("a67449"), 2.0)
	var perp := Vector2(-sin(ang), cos(ang)) * 16.0
	_anvil_btn.draw_line(head_pos - perp, head_pos + perp, Color("2e2d33"), 14.0)
	_anvil_btn.draw_line(head_pos - perp * 0.85, head_pos + perp * 0.85, Color("6c6e7a"), 5.0)
	var fh := Typography.HEADING
	if fh != null and not _strike_label.is_empty():
		var lsz := Typography.text_size(fh, _strike_label, 14)
		var col := Color("fff4cf") if (_can_strike and hov) else (Color("f2d699") if _can_strike else Color("8c847c"))
		Typography.draw_text(_anvil_btn, fh, Vector2(roundf(cx - lsz.x * 0.5), face_y + 42.0), _strike_label, 14, col)


func _draw_hearth_overlay() -> void:
	if not _hearth_btn.visible:
		return
	var w := _hearth_btn.size.x
	var h := _hearth_btn.size.y
	var hov := _hearth_btn.is_hovered()
	if _salvage_armed or (_can_salvage and hov):
		ShopCraftChrome.draw_soft_glow(_hearth_btn, Vector2(w * 0.5, h * 0.54), 68.0, Color(1.0, 0.34, 0.14, 0.42 if _salvage_armed else 0.22))
	var fh := Typography.HEADING
	if fh != null:
		var txt := GameText.forge_ui("forge_page.fill_inscription_rack_mode.salvage_btn_text") if _salvage_armed else Glossary.verb("salvage")
		var tsz := Typography.text_size(fh, txt, 13)
		var plate_w := maxf(tsz.x + 24.0, 68.0)
		var pr := Rect2(roundf((w - plate_w) * 0.5), h - 32.0, plate_w, 22.0)
		_hearth_btn.draw_rect(pr, Color(0.55, 0.14, 0.08, 0.90) if _salvage_armed else Color(0.08, 0.04, 0.02, 0.78 if _can_salvage else 0.52))
		_hearth_btn.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 1.5), Color("ff8c6b", 0.75) if _salvage_armed else Color("d4a468", 0.35 if _can_salvage else 0.15))
		var col := Color("fff2d8") if _salvage_armed else (Color("ffd8a8") if (_can_salvage and hov) else Color("e8c49c", 0.92 if _can_salvage else 0.45))
		Typography.draw_text(_hearth_btn, fh, Vector2(roundf((w - tsz.x) * 0.5), h - 17.0), txt, 13, col)


func _draw_sand_pouch() -> void:
	var w := _sand_btn.size.x
	var h := _sand_btn.size.y
	var hov := _sand_btn.is_hovered()
	if hov or _temper_ready > 0:
		ShopCraftChrome.draw_soft_glow(_sand_btn, Vector2(w * 0.5, h * 0.45), 48.0, Color(0.95, 0.76, 0.34, 0.28 if _temper_ready > 0 else 0.16))
	var tex: Texture2D = UIIcons.item_at("temper_sand", 32)
	if tex != null:
		_sand_btn.draw_texture_rect(tex, Rect2(roundf(w * 0.5 - 18.0), 36.0, 36.0, 36.0), false)
	var fc := Typography.CAPTION
	if fc != null:
		var t := ("淬火砂 ×%d 生效" % _temper_ready) if _temper_ready > 0 else ("撒淬火砂 (%d)" % _sand_qty)
		var tsz := Typography.text_size(fc, t, 11)
		Typography.draw_text(_sand_btn, fc, Vector2(roundf((w - tsz.x) * 0.5), h - 22.0), t, 11, Color("fae098") if _temper_ready > 0 else Color("dfd0b4"))


func _draw_table_fx(canvas: Control) -> void:
	if _drag_active and _dragging_icon != null:
		ShopCraftChrome.draw_soft_glow(canvas, _drag_pos, 36.0, Color(1.0, 0.68, 0.28, 0.40))
		canvas.draw_texture_rect(_dragging_icon, Rect2(_drag_pos - Vector2(22, 22), Vector2(44, 44)), false)
