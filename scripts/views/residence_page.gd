extends VBoxContainer

const ResidenceHallStage = preload("res://scripts/views/residence_hall_stage.gd")
const UI = preload("res://scripts/views/ui_theme.gd")

signal floor_audio_requested(kind: String)

@onready var roster = $Roster
@onready var monsters = $Monsters
@onready var tabs: HBoxContainer = $Tabs
@onready var people_tab: Button = $Tabs/People
@onready var monster_tab: Button = $Tabs/Monsters

var hall_host: Control
var hall_stage: Control
var top_bar: HBoxContainer
var top_left_pill: PanelContainer
var top_left_row: HBoxContainer
var floor_pill: PanelContainer
var floor_row: HBoxContainer
var floor_down_btn: Button
var floor_title_lbl: Label
var floor_up_btn: Button


func _ready() -> void:
	people_tab.pressed.connect(show_monsters.bind(false, true))
	monster_tab.pressed.connect(show_monsters.bind(true, true))
	_build_hall_shell()
	show_monsters(false)


func _build_hall_shell() -> void:
	hall_host = Control.new()
	hall_host.name = "HallHost"
	hall_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hall_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hall_host.clip_contents = true
	add_child(hall_host)
	move_child(hall_host, 0)

	# 1. Full-canvas procedural 3-floor Japanese Residence Interior Stage
	hall_stage = ResidenceHallStage.new()
	hall_stage.name = "ResidenceHallStage"
	hall_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	hall_stage.prop_interacted.connect(func(kind: String): floor_audio_requested.emit(kind))
	hall_host.add_child(hall_stage)

	# 2. Reparent RosterPage cleanly on top of hall_stage (left open area passes clicks straight to hall_stage!)
	roster.reparent(hall_host, false)
	roster.set_anchors_preset(Control.PRESET_FULL_RECT)
	roster.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Keep index_view laid out behind the opaque hall_stage so card cover aspect ratios & drag contracts stay 100% exact
	if roster.index_view != null:
		roster.index_view.reparent(hall_host, false)
		hall_host.move_child(roster.index_view, 0)
		roster.index_view.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		roster.index_view.position = Vector2.ZERO
		roster.index_view.size = Vector2(264.0, 420.0)
		roster.index_view.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 3. Whisper-light floating Top Bar (zero borders — warm translucent washi pills)
	top_bar = HBoxContainer.new()
	top_bar.name = "HallTopBar"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12.0
	top_bar.offset_top = 10.0
	top_bar.offset_right = -12.0
	top_bar.offset_bottom = 48.0
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_theme_constant_override("separation", 8)
	hall_host.add_child(top_bar)

	top_left_pill = PanelContainer.new()
	top_left_pill.name = "TopLeftPill"
	top_left_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_left_pill.add_theme_stylebox_override("panel", _floating_pill_style())
	top_left_pill.visible = false
	top_bar.add_child(top_left_pill)

	top_left_row = HBoxContainer.new()
	top_left_row.add_theme_constant_override("separation", 8)
	top_left_pill.add_child(top_left_row)

	# Keep legacy search/filter/count nodes hidden from the Residence Hall UI
	if roster.compact_search_row != null:
		roster.compact_search_row.reparent(top_left_row, false)
		roster.compact_search_row.visible = false
	if roster.count != null:
		roster.count.reparent(top_left_row, false)
		roster.count.visible = false
	tabs.visible = false
	monsters.visible = false

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(spacer)

	# Staircase hover & click handles floor navigation diegetically; keep top-right beam clutter-free.
	floor_pill = PanelContainer.new()
	floor_pill.name = "FloorSwitcher"
	floor_pill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_pill.visible = false
	floor_pill.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_bar.visible = false
	top_bar.add_child(floor_pill)

	floor_row = HBoxContainer.new()
	floor_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_row.add_theme_constant_override("separation", 8)
	floor_pill.add_child(floor_row)

	floor_down_btn = _create_wood_plaque_button("FloorDown", "▼ 下楼", "下楼")
	floor_down_btn.pressed.connect(func():
		if hall_stage != null and hall_stage.current_floor > 0:
			hall_stage.go_to_floor(hall_stage.current_floor - 1, true))
	floor_row.add_child(floor_down_btn)

	# Hidden label kept for compatibility; the visible floor title is mounted on the interior back wall
	floor_title_lbl = Label.new()
	floor_title_lbl.name = "FloorTitle"
	floor_title_lbl.visible = false
	floor_title_lbl.text = "壹楼·大堂"
	floor_row.add_child(floor_title_lbl)

	floor_up_btn = _create_wood_plaque_button("FloorUp", "▲ 上2楼", "上楼")
	floor_up_btn.pressed.connect(func():
		if hall_stage != null and hall_stage.current_floor < hall_stage.floor_count() - 1:
			hall_stage.go_to_floor(hall_stage.current_floor + 1, true))
	floor_row.add_child(floor_up_btn)

	# Put top_bar cleanly above hall_stage, and RosterPage (right drawer) ABOVE top_bar so drawer is NEVER overlapped!
	hall_host.move_child(top_bar, hall_host.get_child_count() - 1)
	hall_host.move_child(roster, hall_host.get_child_count() - 1)

	hall_stage.floor_changed.connect(_on_floor_changed)
	roster.bind_hall_stage(hall_stage, top_bar)


func _create_wood_plaque_button(node_name: String, label_text: String, tip: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.theme_type_variation = "CaptionLabel"
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.custom_minimum_size = Vector2(88, 30)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.text = label_text
	btn.tooltip_text = tip
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_stylebox_override("normal", _wood_plaque_style("453122f5", "7a583d"))
	btn.add_theme_stylebox_override("hover", _wood_plaque_style("5e432ef8", "a67c52"))
	btn.add_theme_stylebox_override("pressed", _wood_plaque_style("362519fa", "63452e"))
	btn.add_theme_stylebox_override("disabled", _wood_plaque_style("33251bd8", "4d3929"))
	btn.add_theme_stylebox_override("focus", _wood_plaque_style("5e432ef8", "a67c52"))
	btn.add_theme_color_override("font_color", Color("f7efdd"))
	btn.add_theme_color_override("font_hover_color", Color("f7dc8d"))
	btn.add_theme_color_override("font_pressed_color", Color("f4d88c"))
	btn.add_theme_color_override("font_disabled_color", Color("8a7865"))
	btn.draw.connect(_draw_plaque_studs.bind(btn))
	return btn


func _wood_plaque_style(bg_hex: String, hi_hex: String) -> StyleBox:
	return UI.padded_ornament(bg_hex, hi_hex, 12.0, 4.0, "plaque", false)


func _draw_plaque_studs(btn: Button) -> void:
	if not is_instance_valid(btn) or btn.size.x < 16.0 or btn.size.y < 14.0:
		return
	var r := Rect2(Vector2.ZERO, btn.size)
	var stud := Color("75624e") if btn.disabled else (Color("f7dc8d") if btn.is_hovered() else Color("d9ad52"))
	btn.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color(1.0, 0.92, 0.76, 0.24 if btn.disabled else 0.42))
	btn.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), Color(0.08, 0.05, 0.03, 0.42))
	for pt in [
		Vector2(4.0, 4.0),
		Vector2(r.size.x - 6.0, 4.0),
		Vector2(4.0, r.size.y - 6.0),
		Vector2(r.size.x - 6.0, r.size.y - 6.0),
	]:
		btn.draw_rect(Rect2(Vector2(pt), Vector2(2.0, 2.0)), stud)


func _floating_pill_style(pad_x := 8.0, pad_y := 4.0) -> StyleBox:
	return UI.padded_ornament("f2ead7eb", "9d8462", pad_x, pad_y, "panel", false, "estate_card")


func present_hall(library: RefCounted, owned_entries: Array, other_entries: Array, selected_id: String) -> void:
	if hall_stage == null:
		return
	hall_stage.present_roster(library, owned_entries, other_entries, selected_id)
	_rebuild_floor_buttons()


func set_environment(daylight: Vector3, season := 0, camp_level := 1, moon_phase := -1.0) -> void:
	if hall_stage != null:
		hall_stage.set_environment(daylight, season, camp_level, moon_phase)


func _rebuild_floor_buttons() -> void:
	_sync_floor_button_states()


func _on_floor_changed(_floor_index: int, _total: int) -> void:
	_sync_floor_button_states()
	floor_audio_requested.emit("wood")


func _sync_floor_button_states(_avail_w := -1.0) -> void:
	if hall_stage == null or floor_down_btn == null or floor_up_btn == null:
		return
	var total: int = hall_stage.floor_count()
	var idx: int = hall_stage.current_floor
	var info: Dictionary = hall_stage.floor_info(idx)
	if floor_title_lbl != null:
		floor_title_lbl.text = String(info.title)
	var can_down := idx > 0
	var can_up := idx < total - 1
	floor_down_btn.disabled = not can_down
	floor_up_btn.disabled = not can_up
	floor_down_btn.text = ("▼ 下%d楼" % idx) if can_down else "▼ 下楼"
	floor_up_btn.text = ("▲ 上%d楼" % (idx + 2)) if can_up else "▲ 上楼"
	floor_down_btn.tooltip_text = ("前往%d楼" % idx) if can_down else "已在一楼"
	floor_up_btn.tooltip_text = ("前往%d楼" % (idx + 2)) if can_up else "已在顶层"
	floor_down_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_down else Control.CURSOR_ARROW
	floor_up_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can_up else Control.CURSOR_ARROW
	floor_down_btn.queue_redraw()
	floor_up_btn.queue_redraw()
	floor_pill.visible = false
	top_bar.visible = false


func show_monsters(_enabled: bool, _focus_tab := false) -> void:
	# Enemy codex & top-left tabs are retired from the Residence Hall view.
	if top_left_pill != null:
		top_left_pill.visible = false
	tabs.visible = false
	monsters.visible = false
	if hall_host != null:
		hall_host.visible = true
	roster.visible = true
	people_tab.set_pressed_no_signal(true)
	monster_tab.set_pressed_no_signal(false)
