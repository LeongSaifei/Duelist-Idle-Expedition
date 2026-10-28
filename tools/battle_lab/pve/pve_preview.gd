extends Control
## PvE 关卡情报预览主界面（P3，只读整页界面）。
##
## 不运行 PveSim（point_circle 核心），不模拟移动、死亡或通关结果；不读写存档、
## 不修改种子、标题或父窗口，也不自行销毁。固定接口见
## docs/PVE_PREVIEW_CONTRACT.md。
##
## 性能约定：右侧事件列表只在波次或筛选变化时重建；游标只更新亮度、
## 摘要、选中态与跟随滚动。生成实例按 tick+点+template 合并，最多 512 个。

signal back_requested

const PvePreviewModel := preload("res://tools/battle_lab/pve/pve_preview_model.gd")
const PvePreviewBoard := preload("res://tools/battle_lab/pve/pve_preview_board.gd")
const PveLevel := preload("res://tools/battle_lab/pve/pve_level.gd")

const STEP := 1.0 / 60.0
const BRIGHTNESS_WINDOW := 0.10
const PREVIEW_PADDING := 0.2
const MAX_EVENT_INSTANCES := 512
const SPEED_VALUES := [1.0, 2.0, 4.0]

const CLASS_NAMES := {
	"tank": "坦克",
	"warrior": "战士",
	"mage": "法师",
	"archer": "射手",
}
const STAT_FIELDS := [
	"hp",
	"damage",
	"attack_interval",
	"range",
	"windup",
	"backswing",
	"move_speed",
	"radius",
	"projectile_speed",
	"aoe_radius",
]
const STAT_FIELD_NAMES := {
	"hp": "生命值 HP",
	"damage": "伤害 / 次",
	"attack_interval": "攻击间隔（秒，含前摇+后摇）",
	"range": "射程（攻击者中心→目标受击边缘）",
	"windup": "前摇（秒）",
	"backswing": "后摇（秒）",
	"move_speed": "移动速度（格/秒）",
	"radius": "受击半径（格；圆形受击与绘制尺寸，非寻路碰撞）",
	"projectile_speed": "弹道速度（格/秒；0=无弹道）",
	"aoe_radius": "范围伤害半径（格；0=单体）",
}

const COLOR_ROOT_BG := Color("0b141c")
const COLOR_PANEL := Color("13212c")
const COLOR_PANEL_ALT := Color("162735")
const COLOR_ROW := Color("172632")
const COLOR_ROW_HOVER := Color("203746")
const COLOR_ROW_SELECTED := Color("24455c")
const COLOR_BORDER := Color("2a4053")
const COLOR_ACCENT := Color("ffd166")
const COLOR_ACCENT_2 := Color("4fd1a5")
const COLOR_TEXT := Color("d7e2ec")
const COLOR_MUTED := Color("93a7b8")
const COLOR_HEADING := Color("f1f6fb")
const COLOR_SELECTED := Color("ffffff")
const COLOR_DANGER := Color("e87979")

var _level: Dictionary = {}
var _waves: Array = []
var _catalog: Array = []
var _catalog_by_id: Dictionary = {}
var _wave_mode := false
var _placements: Array = []

var _wave_index := 0
var _time := 0.0
var _playing := false
var _speed := 1.0
var _selected_point_id := ""
var _catalog_point_id := ""
var _active_tab := 0
var _follow := true
var _expanded_templates: Dictionary = {}

var _ui_ready := false
var _rows: Array = []
var _highlighted_rows: Array = []
var _highlight_tick := -1
var _summary_tick := -1
var _follow_index_cached := -1

var _silent_scroll_until_ms := 0
var _slider_sync := false

var _row_normal_style: StyleBoxFlat = null
var _row_hover_style: StyleBoxFlat = null
var _row_selected_style: StyleBoxFlat = null

var _board = null
var _timeline_bar = null
var _tabs: TabContainer = null
var _timeline_scroll: ScrollContainer = null
var _timeline_rows: VBoxContainer = null
var _catalog_scroll: ScrollContainer = null
var _catalog_rows: VBoxContainer = null
var _catalog_entries: Array = []
var _catalog_entry_by_id: Dictionary = {}

var _back_button: Button = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _info_button: Button = null
var _summary_label: Label = null
var _point_list_label: Label = null
var _filter_label: Label = null
var _show_all_button: Button = null
var _follow_button: Button = null
var _wave_option: OptionButton = null
var _end_label: Label = null
var _time_label: Label = null
var _play_button: Button = null
var _prev_button: Button = null
var _next_button: Button = null
var _speed_option: OptionButton = null
var _time_slider: HSlider = null
var _wave_note_label: Label = null
var _catalog_filter_option: OptionButton = null
var _catalog_filter_button: Button = null
var _catalog_filter_label: Label = null
var _catalog_option_point_ids: Array = []
var _info_overlay: Control = null
var _info_body: RichTextLabel = null


# --------------------------------------------------------------------------
# 生命周期
# --------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	_refresh_cursor(true)


func _process(delta: float) -> void:
	if not _playing:
		return
	if _waves.is_empty():
		_playing = false
		return
	var duration := _preview_end()
	if duration <= 0.0:
		_playing = false
		_update_play_button()
		return
	_time += delta * _speed
	if _time >= duration:
		_time = duration
		_playing = false
		_update_play_button()
	_refresh_cursor()


# User input is authoritative even during the programmatic-scroll guard.
# Dense spawn schedules may scroll more often than every 200 ms.
func _input(event: InputEvent) -> void:
	if not _ui_ready or _timeline_scroll == null or not is_visible_in_tree():
		return
	if _tabs.current_tab != 0 or (_info_overlay != null and _info_overlay.visible):
		return
	var manual := false
	if event is InputEventMouseButton and event.pressed:
		var over_list := _timeline_scroll.get_global_rect().has_point(event.position)
		var bar := _timeline_scroll.get_v_scroll_bar()
		manual = over_list and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		manual = manual or (bar.is_visible_in_tree() and bar.get_global_rect().has_point(event.position) and event.button_index == MOUSE_BUTTON_LEFT)
	elif event is InputEventScreenDrag:
		manual = _timeline_scroll.get_global_rect().has_point(event.position)
	elif event is InputEventKey and event.pressed:
		var owner := get_viewport().gui_get_focus_owner()
		manual = owner != null and _timeline_scroll.is_ancestor_of(owner) and event.keycode in [KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END]
	if manual:
		_follow = false
		_update_follow_button()


func _unhandled_input(event: InputEvent) -> void:
	if _info_overlay == null or not _info_overlay.visible:
		return
	if event.is_action_pressed("ui_cancel") and InputMap.has_action("ui_cancel"):
		_close_info()
		get_viewport().set_input_as_handled()


# --------------------------------------------------------------------------
# 固定公开接口
# --------------------------------------------------------------------------

## 加载关卡（可在入树前或入树后）。返回错误时完全保留旧内容。
func set_level(level: Dictionary, placements: Array = []) -> Array[String]:
	var errors: Array[String] = PveLevel.validate(level)
	if not errors.is_empty():
		return errors
	var built_value: Variant = PvePreviewModel.build(level.duplicate(true))
	if typeof(built_value) != TYPE_DICTIONARY:
		errors.append("预览模型未返回关卡数据")
		return errors
	var built: Dictionary = built_value
	var waves_value: Variant = built.get("waves", null)
	if typeof(waves_value) != TYPE_ARRAY:
		errors.append("预览模型缺少波次数据")
		return errors
	var waves: Array = waves_value
	if waves.is_empty():
		errors.append("预览模型未生成任何波次")
		return errors
	var level_value: Variant = built.get("level", null)
	if typeof(level_value) != TYPE_DICTIONARY:
		errors.append("预览模型未返回规范化关卡")
		return errors
	var catalog_value: Variant = built.get("catalog", null)
	if typeof(catalog_value) != TYPE_ARRAY:
		errors.append("预览模型缺少图鉴数据")
		return errors

	_level = level_value
	_waves = waves
	_catalog = catalog_value
	_wave_mode = bool(built.get("wave_mode", false))
	if typeof(placements) == TYPE_ARRAY:
		_placements = placements.duplicate(true)
	else:
		_placements = []
	_wave_index = 0
	_time = -PREVIEW_PADDING
	_playing = false
	_selected_point_id = ""
	_catalog_point_id = ""
	_follow = true
	_follow_index_cached = -1
	_summary_tick = -1
	_highlight_tick = -1
	_highlighted_rows.clear()
	_expanded_templates.clear()
	_catalog_by_id.clear()
	for item in _catalog:
		if item is Dictionary:
			_catalog_by_id[String(item.get("id", ""))] = item

	_ensure_ui()
	_apply_level_header()
	_apply_wave_options()
	_load_wave(0)
	return errors


func get_level() -> Dictionary:
	if _level.is_empty():
		return {}
	return _level.duplicate(true)


## 兼容别名：set_level 的另一种叫法（关卡 + 阵容即预览 context）；C/D 可任选其一。
func set_context(level: Dictionary, placements: Array = []) -> Array[String]:
	return set_level(level, placements)


## 只读状态快照，供调用方断言/调试；不暴露节点，也不改变任何状态。
func get_state() -> Dictionary:
	var point_states := {}
	for point_value in _current_wave().get("points", []):
		if point_value is Dictionary:
			var point: Dictionary = point_value
			point_states[String(point.get("id", ""))] = PvePreviewModel.point_state(point, _time)
	return {
		"level": get_level(),
		"wave_mode": _wave_mode,
		"wave_index": _wave_index,
		"wave_count": _waves.size(),
		"time": _time,
		"duration": _duration(),
		"preview_start": -PREVIEW_PADDING,
		"preview_end": _preview_end(),
		"point_id": _selected_point_id,
		"catalog_point_id": _catalog_point_id,
		"playing": _playing,
		"speed": _speed,
		"active_tab": _active_tab,
		"follow": _follow,
		"point_states": point_states,
	}


## 切波：暂停、回到前置空档、清除出怪点筛选；保留关卡与阵容。
func set_wave(index: int) -> void:
	if _waves.is_empty():
		return
	if index < 0 or index >= _waves.size():
		return
	if not _ui_ready:
		_wave_index = index
		_time = -PREVIEW_PADDING
		return
	_load_wave(index)


func set_cursor(time: float) -> void:
	if _waves.is_empty():
		_time = -PREVIEW_PADDING
		return
	_time = clampf(time, -PREVIEW_PADDING, _preview_end())
	_refresh_cursor()


## 空字符串清除筛选；未知点按清除处理。
func select_point(point_id: String) -> void:
	if _waves.is_empty():
		_selected_point_id = ""
		return
	var normalized := ""
	if point_id != "" and _is_valid_point(point_id):
		normalized = point_id
	if normalized == _selected_point_id:
		_refresh_cursor(true)
		return
	_selected_point_id = normalized
	_follow = true
	_follow_index_cached = -1
	_summary_tick = -1
	_highlight_tick = -1
	if _ui_ready:
		_build_timeline_rows()
		_update_play_button()
		_update_filter_ui()
	_refresh_cursor(true)


func current_wave_index() -> int:
	return _wave_index


func current_time() -> float:
	return _time


func current_point_id() -> String:
	return _selected_point_id


func is_playing() -> bool:
	return _playing


# --------------------------------------------------------------------------
# UI 构建
# --------------------------------------------------------------------------

func _ensure_ui() -> void:
	if _ui_ready:
		return
	_ui_ready = true
	_row_normal_style = _box_style(COLOR_ROW, COLOR_BORDER, 1, 5, 6.0, 2.0, 6.0, 2.0)
	_row_hover_style = _box_style(COLOR_ROW_HOVER, COLOR_ACCENT, 1, 5, 6.0, 2.0, 6.0, 2.0)
	_row_selected_style = _box_style(COLOR_ROW_SELECTED, COLOR_SELECTED, 2, 5, 6.0, 2.0, 6.0, 2.0)

	var backdrop := ColorRect.new()
	backdrop.color = COLOR_ROOT_BG
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	_build_header(column)
	_build_body(column)
	_build_bottom(column)
	_build_info_overlay()


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0.0, 34.0)
	header.add_theme_constant_override("separation", 8)
	parent.add_child(header)

	_back_button = _make_button("返回", 70.0)
	_back_button.name = "BackButton"
	_back_button.tooltip_text = "返回上层（不修改存档、种子或标题）"
	_back_button.pressed.connect(_on_back_pressed)
	header.add_child(_back_button)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)
	_title_label = _make_label("关卡情报预览", 17, COLOR_HEADING)
	_title_label.name = "TitleLabel"
	title_box.add_child(_title_label)
	_subtitle_label = _make_label("未加载关卡", 11, COLOR_MUTED)
	_subtitle_label.name = "SubtitleLabel"
	title_box.add_child(_subtitle_label)

	var badge := _make_label("只读预览 · 不模拟战斗结果", 11, COLOR_MUTED)
	badge.name = "ReadOnlyBadge"
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(badge)
	_info_button = _make_button("关卡说明与规则", 132.0)
	_info_button.name = "InfoButton"
	_info_button.pressed.connect(_on_info_pressed)
	header.add_child(_info_button)


func _build_body(parent: VBoxContainer) -> void:
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	parent.add_child(body)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)

	var map_panel := PanelContainer.new()
	map_panel.name = "MapPanel"
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_panel(map_panel, COLOR_PANEL, COLOR_BORDER, 1, 8)
	left.add_child(map_panel)
	var map_margin := MarginContainer.new()
	map_margin.add_theme_constant_override("margin_left", 4)
	map_margin.add_theme_constant_override("margin_right", 4)
	map_margin.add_theme_constant_override("margin_top", 4)
	map_margin.add_theme_constant_override("margin_bottom", 4)
	map_panel.add_child(map_margin)

	_board = PvePreviewBoard.new()
	_board.name = "PreviewBoard"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_margin.add_child(_board)
	_board.point_selected.connect(_on_board_point_selected)

	var summary_panel := PanelContainer.new()
	summary_panel.name = "MapSummaryPanel"
	summary_panel.custom_minimum_size = Vector2(0.0, 134.0)
	_apply_panel(summary_panel, COLOR_PANEL, COLOR_BORDER, 1, 8)
	left.add_child(summary_panel)
	var summary_margin := MarginContainer.new()
	summary_margin.add_theme_constant_override("margin_left", 8)
	summary_margin.add_theme_constant_override("margin_right", 8)
	summary_margin.add_theme_constant_override("margin_top", 6)
	summary_margin.add_theme_constant_override("margin_bottom", 6)
	summary_panel.add_child(summary_margin)
	var summary_box := VBoxContainer.new()
	summary_box.add_theme_constant_override("separation", 2)
	summary_margin.add_child(summary_box)
	var summary_heading := _make_label("生成进度：琥珀虚线=还有后续，青绿双环=已全部生成（并非存活数）", 11, COLOR_ACCENT)
	summary_box.add_child(summary_heading)
	_summary_label = _make_label("", 12, COLOR_TEXT, true)
	_summary_label.name = "SummaryLabel"
	summary_box.add_child(_summary_label)
	_point_list_label = _make_label("", 11, COLOR_MUTED, true)
	_point_list_label.name = "PointListLabel"
	_point_list_label.max_lines_visible = 3
	summary_box.add_child(_point_list_label)

	var right := PanelContainer.new()
	right.name = "RightPanel"
	right.custom_minimum_size = Vector2(524.0, 0.0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_panel(right, COLOR_PANEL, COLOR_BORDER, 1, 8)
	body.add_child(right)
	var right_margin := MarginContainer.new()
	right_margin.add_theme_constant_override("margin_left", 6)
	right_margin.add_theme_constant_override("margin_right", 6)
	right_margin.add_theme_constant_override("margin_top", 6)
	right_margin.add_theme_constant_override("margin_bottom", 6)
	right.add_child(right_margin)

	_tabs = TabContainer.new()
	_tabs.name = "RightTabs"
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.current_tab = _active_tab
	_tabs.tab_changed.connect(_on_tab_changed)
	right_margin.add_child(_tabs)
	_build_timeline_page()
	_build_catalog_page()


func _build_timeline_page() -> void:
	var page := VBoxContainer.new()
	page.name = "出怪时间轴"
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 4)
	_tabs.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	page.add_child(head)
	_filter_label = _make_label("显示全部出怪点（未筛选）", 11, COLOR_ACCENT)
	_filter_label.name = "TimelineFilterLabel"
	_filter_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(_filter_label)
	_follow_button = _make_button("恢复跟随", 84.0)
	_follow_button.name = "RestoreFollowButton"
	_follow_button.visible = false
	_follow_button.pressed.connect(_restore_follow)
	head.add_child(_follow_button)
	_show_all_button = _make_button("显示全部出怪点", 126.0)
	_show_all_button.name = "ShowAllPointsButton"
	_show_all_button.pressed.connect(_clear_point_filter)
	head.add_child(_show_all_button)

	var hint := _make_label("点击行：暂停并跳到该时刻、按点筛选；点怪物名可跳图鉴详情。", 10, COLOR_MUTED, true)
	page.add_child(hint)

	_timeline_scroll = ScrollContainer.new()
	_timeline_scroll.name = "TimelineScroll"
	_timeline_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_timeline_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_timeline_scroll)
	_timeline_rows = VBoxContainer.new()
	_timeline_rows.name = "TimelineRows"
	_timeline_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline_rows.add_theme_constant_override("separation", 2)
	_timeline_scroll.add_child(_timeline_rows)
	_timeline_scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_changed)


func _build_catalog_page() -> void:
	var page := VBoxContainer.new()
	page.name = "怪物图鉴"
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 4)
	_tabs.add_child(page)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	page.add_child(head)
	head.add_child(_make_label("范围：", 11, COLOR_TEXT))
	_catalog_filter_option = OptionButton.new()
	_catalog_filter_option.name = "CatalogFilterOption"
	_catalog_filter_option.custom_minimum_size = Vector2(168.0, 26.0)
	_catalog_filter_option.focus_mode = Control.FOCUS_NONE
	_catalog_filter_option.add_theme_font_size_override("font_size", 11)
	_catalog_filter_option.item_selected.connect(_on_catalog_filter_selected)
	head.add_child(_catalog_filter_option)
	_catalog_filter_button = _make_button("按当前点筛选", 108.0)
	_catalog_filter_button.name = "CatalogFilterCurrentPointButton"
	_catalog_filter_button.pressed.connect(_on_catalog_filter_current_point)
	head.add_child(_catalog_filter_button)

	_catalog_filter_label = _make_label("开战前可查看全关敌人，也可按本波出怪点筛选。", 10, COLOR_MUTED, true)
	_catalog_filter_label.name = "CatalogFilterLabel"
	page.add_child(_catalog_filter_label)

	_catalog_scroll = ScrollContainer.new()
	_catalog_scroll.name = "CatalogScroll"
	_catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_catalog_scroll)
	_catalog_rows = VBoxContainer.new()
	_catalog_rows.name = "CatalogRows"
	_catalog_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_rows.add_theme_constant_override("separation", 4)
	_catalog_scroll.add_child(_catalog_rows)


func _build_bottom(parent: VBoxContainer) -> void:
	var bottom := PanelContainer.new()
	bottom.name = "BottomPanel"
	bottom.custom_minimum_size = Vector2(0.0, 178.0)
	_apply_panel(bottom, COLOR_PANEL, COLOR_BORDER, 1, 8)
	parent.add_child(bottom)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	bottom.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	margin.add_child(column)

	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 6)
	column.add_child(controls)
	controls.add_child(_make_label("波次：", 12, COLOR_TEXT))
	_wave_option = OptionButton.new()
	_wave_option.name = "WaveOption"
	_wave_option.custom_minimum_size = Vector2(196.0, 28.0)
	_wave_option.focus_mode = Control.FOCUS_NONE
	_wave_option.add_theme_font_size_override("font_size", 12)
	_wave_option.item_selected.connect(_on_wave_selected)
	controls.add_child(_wave_option)
	_end_label = _make_label("出怪结束 --:--.---", 11, COLOR_MUTED)
	_end_label.name = "WaveEndLabel"
	_end_label.custom_minimum_size = Vector2(148.0, 0.0)
	_end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(_end_label)

	_prev_button = _make_button("上一生成", 82.0)
	_prev_button.name = "PreviousEventButton"
	_prev_button.pressed.connect(_on_prev_pressed)
	controls.add_child(_prev_button)
	_play_button = _make_button("播放", 64.0)
	_play_button.name = "PlayButton"
	_play_button.pressed.connect(_on_play_pressed)
	controls.add_child(_play_button)
	_next_button = _make_button("下一生成", 82.0)
	_next_button.name = "NextEventButton"
	_next_button.pressed.connect(_on_next_pressed)
	controls.add_child(_next_button)

	controls.add_child(_make_label("倍速：", 12, COLOR_TEXT))
	_speed_option = OptionButton.new()
	_speed_option.name = "SpeedOption"
	_speed_option.custom_minimum_size = Vector2(64.0, 28.0)
	_speed_option.focus_mode = Control.FOCUS_NONE
	_speed_option.add_theme_font_size_override("font_size", 12)
	for index in range(SPEED_VALUES.size()):
		_speed_option.add_item("%dx" % int(SPEED_VALUES[index]), index)
	_speed_option.selected = 0
	_speed_option.item_selected.connect(_on_speed_selected)
	controls.add_child(_speed_option)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(spacer)
	_time_label = _make_label("00:00.000 / 00:00.000", 12, COLOR_TEXT)
	_time_label.name = "TimeLabel"
	_time_label.custom_minimum_size = Vector2(158.0, 0.0)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	controls.add_child(_time_label)

	_timeline_bar = TimelineBar.new()
	_timeline_bar.name = "TimelineBar"
	_timeline_bar.scrub_requested.connect(_on_timeline_scrub)
	column.add_child(_timeline_bar)

	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 6)
	column.add_child(slider_row)
	slider_row.add_child(_make_label("时间滑条", 11, COLOR_MUTED))
	_time_slider = HSlider.new()
	_time_slider.name = "TimeSlider"
	_time_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time_slider.custom_minimum_size = Vector2(0.0, 16.0)
	_time_slider.focus_mode = Control.FOCUS_NONE
	_time_slider.min_value = -PREVIEW_PADDING
	_time_slider.max_value = 0.0
	_time_slider.step = 0.001
	_time_slider.value = 0.0
	_time_slider.editable = false
	_time_slider.drag_started.connect(_on_slider_drag_started)
	_time_slider.value_changed.connect(_on_slider_changed)
	slider_row.add_child(_time_slider)

	_wave_note_label = _make_label("", 11, COLOR_MUTED, true)
	_wave_note_label.name = "WaveNoteLabel"
	_wave_note_label.max_lines_visible = 2
	column.add_child(_wave_note_label)


func _build_info_overlay() -> void:
	_info_overlay = Control.new()
	_info_overlay.name = "InfoOverlay"
	_info_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_info_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_overlay.z_index = 20
	_info_overlay.visible = false
	add_child(_info_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_info_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "InfoPanel"
	panel.custom_minimum_size = Vector2(760.0, 570.0)
	_apply_panel(panel, COLOR_PANEL, COLOR_ACCENT, 1, 10)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)

	var head := HBoxContainer.new()
	column.add_child(head)
	var title := _make_label("关卡说明 · 规则 · 出怪计划", 15, COLOR_HEADING)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_button := _make_button("关闭", 66.0)
	close_button.pressed.connect(_on_close_info)
	head.add_child(close_button)

	_info_body = RichTextLabel.new()
	_info_body.name = "InfoBody"
	_info_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_info_body.scroll_active = true
	_info_body.add_theme_font_size_override("normal_font_size", 12)
	_info_body.add_theme_color_override("default_color", COLOR_TEXT)
	column.add_child(_info_body)


# --------------------------------------------------------------------------
# 关卡 / 波次装载
# --------------------------------------------------------------------------

func _apply_level_header() -> void:
	var level_name := String(_level.get("name", "")).strip_edges()
	if level_name.is_empty():
		level_name = String(_level.get("id", "")).strip_edges()
	if level_name.is_empty():
		level_name = "未命名关卡"
	_title_label.text = "关卡情报预览 · %s" % level_name
	var map_value: Variant = _level.get("map", {})
	var map: Dictionary = map_value if typeof(map_value) == TYPE_DICTIONARY else {}
	var mode_text := "波次模式" if _wave_mode else "整关时间表"
	var subtitle := "只读 · 不模拟移动/死亡/通关 · 地图 %dx%d · %s" % [
		int(map.get("width", 0)), int(map.get("height", 0)), mode_text
	]
	var terrain_counts := _terrain_counts(map)
	if int(terrain_counts.get("walls", 0)) > 0 or int(terrain_counts.get("fixed", 0)) > 0:
		subtitle += " · 地形：障碍 %d / 固定点 %d" % [
			int(terrain_counts.get("walls", 0)), int(terrain_counts.get("fixed", 0))
		]
	_subtitle_label.text = subtitle


func _load_wave(index: int) -> void:
	if _waves.is_empty():
		return
	_wave_index = clampi(index, 0, _waves.size() - 1)
	_time = -PREVIEW_PADDING
	_playing = false
	_selected_point_id = ""
	_catalog_point_id = ""
	_follow = true
	_follow_index_cached = -1
	_summary_tick = -1
	_highlight_tick = -1
	_highlighted_rows.clear()
	if _board != null:
		_board.set_preview(_level.get("map", {}), _current_wave().get("points", []), _placements)
	var duration := _duration()
	if _timeline_bar != null:
		_timeline_bar.configure(duration, PvePreviewModel.format_time(duration), _current_wave().get("events", []), _selected_point_id)
	_update_wave_options_selection()
	_update_play_button()
	_update_filter_ui()
	_update_wave_note()
	_build_timeline_rows()
	_rebuild_catalog()
	_refresh_cursor(true)
	_deferred_scroll_follow()


func _apply_wave_options() -> void:
	if _wave_option == null:
		return
	_wave_option.set_block_signals(true)
	_wave_option.clear()
	for index in range(_waves.size()):
		_wave_option.add_item(_wave_display_name(index), index)
	_wave_option.set_block_signals(false)
	_update_wave_options_selection()


func _update_wave_options_selection() -> void:
	if _wave_option == null:
		return
	_wave_option.set_block_signals(true)
	_wave_option.selected = _wave_index
	_wave_option.set_block_signals(false)


func _update_wave_note() -> void:
	if _wave_note_label == null:
		return
	var duration := _duration()
	_end_label.text = "出怪结束 %s" % PvePreviewModel.format_time(duration)
	if not _wave_mode:
		_wave_note_label.text = "整关出怪结束于 %s；时间轴前后各留 0.2 秒预览空档。" % PvePreviewModel.format_time(duration)
		return
	var wave := _current_wave()
	var wait := float(wave.get("wait_after_clear", 0.0))
	if bool(wave.get("has_next", false)):
		if wait > 0.0:
			_wave_note_label.text = "本波出怪结束（%s）→ 全部计划敌人生成并被消灭 → 等待 %s 秒 → 下一波；暂停/拖动不会自动切波。" % [
				PvePreviewModel.format_time(duration), _num_text(wait)
			]
		else:
			_wave_note_label.text = "本波出怪结束（%s）→ 全部计划敌人生成并被消灭 → 立即进入下一波；暂停/拖动不会自动切波。" % [
				PvePreviewModel.format_time(duration)
			]
	else:
		_wave_note_label.text = "本波出怪结束（%s）· 最后一波：无下一波，等待不执行；不自动切波。" % PvePreviewModel.format_time(duration)


# --------------------------------------------------------------------------
# 游标刷新（禁止在此重建右侧列表）
# --------------------------------------------------------------------------

func _refresh_cursor(force_summary: bool = false) -> void:
	if not _ui_ready or _waves.is_empty():
		return
	var duration := _duration()
	_time = clampf(_time, -PREVIEW_PADDING, _preview_end())
	if _board != null:
		_board.set_cursor(_time, _selected_point_id)
	_update_time_labels()
	_set_slider_silent()
	if _timeline_bar != null:
		_timeline_bar.set_cursor(_time, _selected_point_id)
	_update_rows_cursor()
	_update_summary(force_summary)
	_update_follow_scroll()


func _update_time_labels() -> void:
	if _time_label == null:
		return
	var duration := _duration()
	_time_label.text = "%s / %s" % [PvePreviewModel.format_time(_time), PvePreviewModel.format_time(_preview_end())]


func _set_slider_silent() -> void:
	if _time_slider == null:
		return
	var duration := _duration()
	_slider_sync = true
	_time_slider.min_value = -PREVIEW_PADDING
	_time_slider.max_value = _preview_end()
	_time_slider.editable = not _waves.is_empty()
	_time_slider.set_value(clampf(_time, -PREVIEW_PADDING, _preview_end()))
	_slider_sync = false


func _update_play_button() -> void:
	if _play_button == null:
		return
	_play_button.text = "暂停" if _playing else "播放"
	_play_button.disabled = _waves.is_empty()
	var has_events := not _visible_events().is_empty()
	_prev_button.disabled = not has_events
	_next_button.disabled = not has_events


func _update_filter_ui() -> void:
	if _filter_label == null:
		return
	var point := _point_by_id(_selected_point_id)
	if point.is_empty():
		_filter_label.text = "显示全部出怪点（未筛选）"
	else:
		var cell: Vector2i = point.get("cell", Vector2i.ZERO)
		_filter_label.text = "筛选：%s（%d,%d）· 只显示该点" % [
			String(point.get("id", "")), cell.x, cell.y
		]
	_show_all_button.disabled = _selected_point_id == ""
	_catalog_filter_button.disabled = _selected_point_id == ""
	_update_follow_button()
	_update_catalog_filter_labels()


func _update_follow_button() -> void:
	if _follow_button == null:
		return
	_follow_button.visible = not _follow


func _update_summary(force: bool = false) -> void:
	if _summary_label == null or _waves.is_empty():
		return
	var tick := _cursor_tick()
	if not force and tick == _summary_tick:
		return
	_summary_tick = tick
	var wave := _current_wave()
	var total := 0
	var generated := 0
	var parts: Array[String] = []
	var selected := _point_by_id(_selected_point_id)
	var list_limit := 12
	var listed := 0
	for point_value in wave.get("points", []):
		if not (point_value is Dictionary):
			continue
		var point: Dictionary = point_value
		var state := PvePreviewModel.point_state(point, _time)
		total += int(state.get("total", 0))
		generated += int(state.get("generated", 0))
		if listed < list_limit:
			var cell: Vector2i = point.get("cell", Vector2i.ZERO)
			var suffix := "完" if bool(state.get("complete", false)) else "续"
			parts.append("%s(%d,%d) %d/%d%s" % [
				String(point.get("id", "")), cell.x, cell.y,
				int(state.get("generated", 0)), int(state.get("total", 0)), suffix
			])
			listed += 1
	_summary_label.text = "时间 %s / %s · 出怪点 %d · 已生成 %d/%d · 待生成 %d · 出怪结束 %s" % [
		PvePreviewModel.format_time(_time),
		PvePreviewModel.format_time(_preview_end()),
		wave.get("points", []).size(),
		generated, total, maxi(total - generated, 0),
		PvePreviewModel.format_time(_duration())
	]
	if not selected.is_empty():
		var state := PvePreviewModel.point_state(selected, _time)
		var cell: Vector2i = selected.get("cell", Vector2i.ZERO)
		var state_text := "已全部生成" if bool(state.get("complete", false)) else "还有后续生成"
		_summary_label.text += "\n选中 %s（%d,%d）：%s（%d/%d）" % [
			String(selected.get("id", "")), cell.x, cell.y, state_text,
			int(state.get("generated", 0)), int(state.get("total", 0))
		]
	else:
		_summary_label.text += "\n未选点：点击地图上的出怪点可筛选右侧时间轴；右侧行可定位。"
	var list_text := "出怪点："
	if parts.is_empty():
		list_text += "（本波无出怪点）"
	else:
		list_text += " · ".join(PackedStringArray(parts))
		if int(wave.get("points", []).size()) > list_limit:
			list_text += " …（共 %d 点）" % int(wave.get("points", []).size())
	_point_list_label.text = list_text


func _update_rows_cursor() -> void:
	var tick := _cursor_tick()
	if tick != _highlight_tick:
		for record in _highlighted_rows:
			_set_row_selected(record, false)
		_highlighted_rows.clear()
		for record in _rows:
			if int(record.get("tick", -1)) == tick:
				_set_row_selected(record, true)
				_highlighted_rows.append(record)
		_highlight_tick = tick
	for record in _rows:
		var brightness := clampf(1.0 - absf(_time - float(record.get("time", 0.0))) / BRIGHTNESS_WINDOW, 0.0, 1.0)
		if absf(brightness - float(record.get("brightness", -1.0))) > 0.01:
			record["brightness"] = brightness
			var node: Control = record["node"]
			node.modulate = Color(1.0, 1.0, 1.0, lerpf(0.62, 1.0, brightness))


func _set_row_selected(record: Dictionary, selected: bool) -> void:
	var bg: Button = record.get("bg", null)
	if bg == null:
		return
	bg.add_theme_stylebox_override("normal", _row_selected_style if selected else _row_normal_style)
	bg.add_theme_stylebox_override("hover", _row_selected_style if selected else _row_hover_style)
	bg.add_theme_stylebox_override("pressed", _row_selected_style if selected else _row_hover_style)
	var time_label: Label = record.get("time_label", null)
	if time_label != null:
		time_label.add_theme_color_override("font_color", COLOR_HEADING if selected else COLOR_TEXT)
	var point_label: Label = record.get("point_label", null)
	if point_label != null:
		point_label.add_theme_color_override("font_color", COLOR_SELECTED if selected else COLOR_ACCENT)


# --------------------------------------------------------------------------
# 时间轴列表（只在波次/筛选变化时重建）
# --------------------------------------------------------------------------

func _build_timeline_rows() -> void:
	if _timeline_rows == null:
		return
	_begin_silent_scroll()
	for child in _timeline_rows.get_children():
		_timeline_rows.remove_child(child)
		child.queue_free()
	_rows.clear()
	_highlighted_rows.clear()
	_highlight_tick = -1
	_follow_index_cached = -1
	_summary_tick = -1
	var events := _visible_events()
	var instances := 0
	var truncated := false
	for event_value in events:
		if not (event_value is Dictionary):
			continue
		var event: Dictionary = event_value
		var count := int(event.get("count", 0))
		if instances + count > MAX_EVENT_INSTANCES:
			truncated = true
			break
		instances += count
		_make_timeline_row(event)
	if _rows.is_empty():
		var empty_text := "本波没有出怪"
		if _selected_point_id != "":
			empty_text = "该出怪点没有生成事件"
		var empty := _make_label(empty_text, 12, COLOR_MUTED, true)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(0.0, 42.0)
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_timeline_rows.add_child(empty)
	if truncated:
		var note := _make_label("生成实例超过 %d：仅显示前 %d 个实例。" % [MAX_EVENT_INSTANCES, MAX_EVENT_INSTANCES], 11, COLOR_ACCENT, true)
		_timeline_rows.add_child(note)


func _make_timeline_row(event: Dictionary) -> void:
	var row := Control.new()
	row.custom_minimum_size = Vector2(0.0, 30.0)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Button.new()
	bg.name = "SelectRow"
	bg.text = ""
	bg.focus_mode = Control.FOCUS_NONE
	bg.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("normal", _row_normal_style)
	bg.add_theme_stylebox_override("hover", _row_hover_style)
	bg.add_theme_stylebox_override("pressed", _row_hover_style)

	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 7.0
	box.offset_right = -6.0

	var tick := int(event.get("tick", 0))
	var event_time := float(event.get("time", float(tick) * STEP))
	var point_id := String(event.get("point_id", ""))
	var template_id := String(event.get("template_id", ""))
	var count := int(event.get("count", 0))

	var time_label := _make_label(PvePreviewModel.format_time(event_time), 12, COLOR_TEXT)
	time_label.custom_minimum_size = Vector2(86.0, 0.0)
	time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(time_label)
	var point_label := _make_label(point_id, 12, COLOR_ACCENT)
	point_label.custom_minimum_size = Vector2(22.0, 0.0)
	point_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(point_label)

	var enemy_button := _make_button("%s（详情）" % _template_name(template_id), 0.0)
	enemy_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_button.custom_minimum_size = Vector2(0.0, 24.0)
	enemy_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	enemy_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	enemy_button.clip_text = true
	enemy_button.add_theme_font_size_override("font_size", 12)
	enemy_button.pressed.connect(_on_row_enemy_pressed.bind(template_id))
	box.add_child(enemy_button)

	var count_label := _make_label("x%d" % count, 12, COLOR_TEXT)
	count_label.custom_minimum_size = Vector2(46.0, 0.0)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(count_label)

	var record := {
		"node": row,
		"bg": bg,
		"time_label": time_label,
		"point_label": point_label,
		"enemy_button": enemy_button,
		"count_label": count_label,
		"tick": tick,
		"time": event_time,
		"point_id": point_id,
		"template_id": template_id,
		"count": count,
		"brightness": -1.0,
	}
	bg.pressed.connect(_on_event_row_pressed.bind(record))
	_timeline_rows.add_child(row)
	_rows.append(record)


func _visible_events() -> Array:
	if _waves.is_empty():
		return []
	var events: Array = _current_wave().get("events", [])
	if _selected_point_id == "":
		return events
	return _events_for_point(events, _selected_point_id)


func _events_for_point(events: Array, point_id: String) -> Array:
	var filtered: Array = []
	for event_value in events:
		if not (event_value is Dictionary):
			continue
		var event: Dictionary = event_value
		if String(event.get("point_id", "")) == point_id:
			filtered.append(event)
	return filtered


# --------------------------------------------------------------------------
# 图鉴
# --------------------------------------------------------------------------

func _rebuild_catalog() -> void:
	if _catalog_rows == null:
		return
	for child in _catalog_rows.get_children():
		_catalog_rows.remove_child(child)
		child.queue_free()
	_catalog_entries.clear()
	_catalog_entry_by_id.clear()
	var filter_counts := {}
	if _catalog_point_id != "":
		filter_counts = _point_counts(_catalog_point_id)
	var shown := 0
	for item_value in _catalog:
		if not (item_value is Dictionary):
			continue
		var item: Dictionary = item_value
		var template_id := String(item.get("id", ""))
		if _catalog_point_id != "" and not filter_counts.has(template_id):
			continue
		_make_catalog_entry(item, filter_counts)
		shown += 1
	if shown == 0:
		var text := "本关没有实际引用的敌兵模板"
		if _catalog_point_id != "":
			text = "该出怪点没有敌兵"
		var empty := _make_label(text, 12, COLOR_MUTED, true)
		empty.custom_minimum_size = Vector2(0.0, 36.0)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_catalog_rows.add_child(empty)
	_refresh_catalog_filter_options()
	_update_catalog_filter_labels()


func _make_catalog_entry(item: Dictionary, filter_counts: Dictionary) -> void:
	var template_id := String(item.get("id", ""))
	var wave_counts: Array = item.get("wave_counts", [])
	var current_count := 0
	if _wave_index >= 0 and _wave_index < wave_counts.size():
		current_count = int(wave_counts[_wave_index])
	var expanded := _expanded_templates.has(template_id)

	var entry := PanelContainer.new()
	entry.name = "Catalog_" + template_id
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if current_count > 0:
		_apply_panel(entry, COLOR_PANEL_ALT, COLOR_ACCENT, 1, 6)
	else:
		_apply_panel(entry, COLOR_PANEL_ALT, COLOR_BORDER, 1, 6)
	_catalog_rows.add_child(entry)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	entry.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	margin.add_child(box)

	var title := "%s · %s" % [String(item.get("name", template_id)), _class_name_of(String(item.get("class_id", "")))]
	var header := _make_button(("[-] " if expanded else "[+] ") + title, 0.0)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.clip_text = true
	header.add_theme_font_size_override("font_size", 13)
	header.add_theme_color_override("font_color", COLOR_ACCENT_2 if current_count > 0 else COLOR_HEADING)
	header.pressed.connect(_toggle_catalog_details.bind(template_id))
	box.add_child(header)

	var counts := HFlowContainer.new()
	counts.add_theme_constant_override("separation", 8)
	box.add_child(counts)
	counts.add_child(_make_label("全关 x%d" % int(item.get("total", 0)), 11, COLOR_TEXT))
	if _catalog_point_id != "":
		counts.add_child(_make_label("本点 x%d" % int(filter_counts.get(template_id, 0)), 11, COLOR_ACCENT))
	elif _wave_mode:
		var wave_labels := 0
		for wave_index in range(wave_counts.size()):
			var amount := int(wave_counts[wave_index])
			if amount <= 0:
				continue
			if wave_labels >= 4:
				counts.add_child(_make_label("…", 11, COLOR_MUTED))
				break
			var wave_label := _make_label("第%d波 x%d" % [wave_index + 1, amount], 11, COLOR_MUTED)
			wave_label.tooltip_text = _wave_display_name(wave_index)
			if wave_index == _wave_index:
				wave_label.add_theme_color_override("font_color", COLOR_ACCENT_2)
			counts.add_child(wave_label)
			wave_labels += 1
	if current_count > 0:
		counts.add_child(_make_label("当前波敌人", 11, COLOR_ACCENT_2))

	var description := String(item.get("description", "")).strip_edges()
	if not description.is_empty():
		var desc_label := _make_label(description, 11, COLOR_TEXT, true)
		desc_label.name = "CatalogDescription"
		box.add_child(desc_label)

	var stats_value: Variant = item.get("stats", {})
	var stats: Dictionary = stats_value if typeof(stats_value) == TYPE_DICTIONARY else {}
	var basic := _make_label(_basic_stats_text(stats, String(item.get("class_id", ""))), 11, COLOR_MUTED, true)
	box.add_child(basic)

	var details := VBoxContainer.new()
	details.visible = expanded
	details.add_theme_constant_override("separation", 2)
	box.add_child(details)
	if _wave_mode:
		var all_wave_counts: Array[String] = []
		for wave_index in range(wave_counts.size()):
			all_wave_counts.append("%s：%d" % [_wave_display_name(wave_index), int(wave_counts[wave_index])])
		var distribution := _make_label("各波数量\n" + "\n".join(all_wave_counts), 11, COLOR_TEXT, true)
		distribution.name = "CatalogWaveCounts"
		details.add_child(distribution)
	var details_heading := _make_label("完整参数（10 项）", 11, COLOR_ACCENT)
	details.add_child(details_heading)
	for field in STAT_FIELDS:
		var field_name := String(STAT_FIELD_NAMES.get(field, field))
		var field_label := _make_label("· %s：%s" % [field_name, _num_text(float(stats.get(field, 0.0)))], 11, COLOR_TEXT)
		field_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		details.add_child(field_label)
	var mechanics := _make_label(_mechanics_text(String(item.get("class_id", ""))), 11, COLOR_MUTED, true)
	details.add_child(mechanics)
	var source := _make_label("模板 id：%s（开战前静态参数，预览不运行战斗）" % template_id, 10, COLOR_MUTED, true)
	details.add_child(source)

	_catalog_entries.append({"id": template_id, "entry": entry, "details": details, "header": header, "title": title})
	_catalog_entry_by_id[template_id] = entry


func _apply_catalog_expansion() -> void:
	for record in _catalog_entries:
		var template_id := String(record.get("id", ""))
		var expanded := _expanded_templates.has(template_id)
		var details: VBoxContainer = record.get("details", null)
		if details != null:
			details.visible = expanded
		var header: Button = record.get("header", null)
		if header != null:
			header.text = ("[-] " if expanded else "[+] ") + String(record.get("title", ""))


func _toggle_catalog_details(template_id: String) -> void:
	if _expanded_templates.has(template_id):
		_expanded_templates.erase(template_id)
	else:
		_expanded_templates[template_id] = true
	_apply_catalog_expansion()


func _refresh_catalog_filter_options() -> void:
	if _catalog_filter_option == null:
		return
	_catalog_option_point_ids.clear()
	_catalog_filter_option.set_block_signals(true)
	_catalog_filter_option.clear()
	_catalog_filter_option.add_item("全关（全部出怪点）", 0)
	var selected_index := 0
	var points: Array = _current_wave().get("points", [])
	for point_value in points:
		if not (point_value is Dictionary):
			continue
		var point: Dictionary = point_value
		var point_id := String(point.get("id", ""))
		var cell: Vector2i = point.get("cell", Vector2i.ZERO)
		_catalog_option_point_ids.append(point_id)
		_catalog_filter_option.add_item("%s（%d,%d）" % [point_id, cell.x, cell.y], _catalog_option_point_ids.size())
		if point_id == _catalog_point_id:
			selected_index = _catalog_option_point_ids.size()
	_catalog_filter_option.selected = selected_index
	_catalog_filter_option.set_block_signals(false)


func _update_catalog_filter_labels() -> void:
	if _catalog_filter_label == null:
		return
	if _catalog_point_id == "":
		_catalog_filter_label.text = "显示全关登场敌人；可按本波出怪点筛选，也可恢复全关。"
	else:
		var point := _point_by_id(_catalog_point_id)
		if point.is_empty():
			_catalog_filter_label.text = "筛选点已不在本波（已回到全关）。"
		else:
			var cell: Vector2i = point.get("cell", Vector2i.ZERO)
			_catalog_filter_label.text = "范围：%s（%d,%d）· 仅列当前波该点的敌兵；可切回全关。" % [
				String(point.get("id", "")), cell.x, cell.y
			]
	if _catalog_filter_button != null:
		_catalog_filter_button.disabled = _selected_point_id == ""


func _point_counts(point_id: String) -> Dictionary:
	var counts := {}
	if _waves.is_empty():
		return counts
	for event_value in _current_wave().get("events", []):
		if not (event_value is Dictionary):
			continue
		var event: Dictionary = event_value
		if String(event.get("point_id", "")) != point_id:
			continue
		var template_id := String(event.get("template_id", ""))
		counts[template_id] = int(counts.get(template_id, 0)) + int(event.get("count", 0))
	return counts


func _basic_stats_text(stats: Dictionary, class_id: String) -> String:
	return "HP %s · 伤害 %s · 间隔 %s 秒 · 射程 %s · 移速 %s · 攻击方式 %s" % [
		_num_text(float(stats.get("hp", 0.0))),
		_num_text(float(stats.get("damage", 0.0))),
		_num_text(float(stats.get("attack_interval", 0.0))),
		_num_text(float(stats.get("range", 0.0))),
		_num_text(float(stats.get("move_speed", 0.0))),
		_attack_method(class_id),
	]


func _mechanics_text(class_id: String) -> String:
	var text := "机制：自动选择受击边缘距离最近的敌人（射程 = 攻击者中心到目标受击边缘，只加目标受击半径，不加攻击者身体），等距时按本局种子随机。攻击间隔包含前摇和后摇；两者期间均不能移动。开始前摇后即便目标离开射程仍会出手，但发射前目标已死亡则取消。单位之间不互相阻挡、可相互穿越；墙体只挡移动，不挡索敌、近战、弹体或 AOE。移动只按单位中心点判定，受击圆可越过墙线或地图边界显示。"
	match class_id:
		"tank", "warrior":
			text += "近战没有弹道，出手时直接命中，前摇结束后不再复查距离。"
		"archer":
			text += "箭矢追踪单个目标，可穿过其他单位；目标死亡后箭矢消失。弹道速度见完整参数。"
		"mage":
			text += "火球落点取发射时目标的位置，此后不追踪；施法者或目标死亡也不取消已发射的火球。爆炸对范围内每名敌人造成完整伤害，无数量上限或伤害衰减；目标受击边缘进入爆炸范围即受伤。弹道可穿过其他单位。范围半径、弹速见完整参数。"
		_:
			text += "该模板职业不在四职业内：按关卡配置参数展示，不推断攻击形态。"
	return text


func _attack_method(class_id: String) -> String:
	match class_id:
		"tank", "warrior":
			return "近战"
		"archer":
			return "远程 · 箭矢"
		"mage":
			return "远程 · 火球（AOE）"
	return "未知（%s）" % (class_id if class_id != "" else "空")


func _class_name_of(class_id: String) -> String:
	return String(CLASS_NAMES.get(class_id, class_id if class_id != "" else "未分类"))


# --------------------------------------------------------------------------
# 交互
# --------------------------------------------------------------------------

func _on_back_pressed() -> void:
	back_requested.emit()


func _on_info_pressed() -> void:
	if _info_overlay == null:
		return
	_info_body.text = _build_info_text()
	_info_overlay.visible = true
	_info_body.scroll_to_line(0)


func _on_close_info() -> void:
	_close_info()


func _close_info() -> void:
	if _info_overlay != null:
		_info_overlay.visible = false


func _on_board_point_selected(point_id: String) -> void:
	if point_id == "":
		return
	select_point(point_id)


func _on_timeline_scrub(time: float) -> void:
	if _waves.is_empty():
		return
	if _playing:
		_playing = false
		_update_play_button()
	_time = clampf(time, -PREVIEW_PADDING, _preview_end())
	_follow = true
	_update_follow_button()
	_refresh_cursor()


func _on_slider_drag_started() -> void:
	if _playing:
		_playing = false
		_update_play_button()


func _on_slider_changed(value: float) -> void:
	if _slider_sync or _waves.is_empty():
		return
	if _waves.is_empty():
		return
	if _playing:
		_playing = false
		_update_play_button()
	_time = clampf(float(value), -PREVIEW_PADDING, _preview_end())
	_follow = true
	_update_follow_button()
	_refresh_cursor()


func _on_speed_selected(index: int) -> void:
	if index < 0 or index >= SPEED_VALUES.size():
		return
	_speed = float(SPEED_VALUES[index])


func _on_play_pressed() -> void:
	if _waves.is_empty():
		return
	if _playing:
		_playing = false
	else:
		if _time >= _preview_end() - 0.000001:
			_time = -PREVIEW_PADDING
		_playing = true
		_follow = true
		_update_follow_button()
	_update_play_button()
	_refresh_cursor()


func _on_prev_pressed() -> void:
	_jump_to_event(-1)


func _on_next_pressed() -> void:
	_jump_to_event(1)


func _jump_to_event(direction: int) -> void:
	var target := -1.0
	if direction < 0:
		for event_time in _event_times():
			if event_time < _time - 0.000001:
				target = event_time
	else:
		for event_time in _event_times():
			if event_time > _time + 0.000001:
				target = event_time
				break
	if target < 0.0:
		return
	if _playing:
		_playing = false
		_update_play_button()
	_time = target
	_follow = true
	_update_follow_button()
	_refresh_cursor()


func _on_wave_selected(index: int) -> void:
	set_wave(index)


func _on_tab_changed(tab: int) -> void:
	_active_tab = tab
	if tab == 0:
		_deferred_scroll_follow()


func _on_catalog_filter_selected(index: int) -> void:
	if index <= 0:
		_catalog_point_id = ""
	else:
		var offset := index - 1
		if offset >= 0 and offset < _catalog_option_point_ids.size():
			_catalog_point_id = String(_catalog_option_point_ids[offset])
	if _catalog_point_id != "" and not _is_valid_point(_catalog_point_id):
		_catalog_point_id = ""
	_rebuild_catalog()


func _on_catalog_filter_current_point() -> void:
	if _selected_point_id == "":
		return
	_catalog_point_id = _selected_point_id
	_rebuild_catalog()


func _on_event_row_pressed(record: Dictionary) -> void:
	if _waves.is_empty():
		return
	if _playing:
		_playing = false
		_update_play_button()
	_time = clampf(float(record.get("time", 0.0)), 0.0, _duration())
	var point_id := String(record.get("point_id", ""))
	if point_id != "" and _is_valid_point(point_id) and point_id != _selected_point_id:
		_selected_point_id = point_id
		_follow = true
		_follow_index_cached = -1
		_summary_tick = -1
		_highlight_tick = -1
		_build_timeline_rows()
		_update_filter_ui()
	_refresh_cursor(true)


func _on_row_enemy_pressed(template_id: String) -> void:
	if template_id == "":
		return
	_active_tab = 1
	if _tabs != null:
		_tabs.current_tab = 1
	_expanded_templates[template_id] = true
	if not _catalog_entry_by_id.has(template_id):
		_catalog_point_id = ""
		_rebuild_catalog()
	else:
		_apply_catalog_expansion()
	_scroll_catalog_to(template_id)


func _clear_point_filter() -> void:
	select_point("")


func _restore_follow() -> void:
	_follow = true
	_follow_index_cached = -1
	_update_follow_button()
	_update_follow_scroll()


# --------------------------------------------------------------------------
# 跟随滚动（程序滚动不得被误判为手动）
# --------------------------------------------------------------------------

func _begin_silent_scroll() -> void:
	_silent_scroll_until_ms = maxi(_silent_scroll_until_ms, Time.get_ticks_msec() + 200)


func _scroll_silent(value: int) -> void:
	_begin_silent_scroll()
	if _timeline_scroll != null:
		_timeline_scroll.scroll_vertical = maxi(0, value)


func _on_scroll_changed(_value: float) -> void:
	if Time.get_ticks_msec() <= _silent_scroll_until_ms:
		return
	if not _follow:
		return
	_follow = false
	_update_follow_button()


func _update_follow_scroll() -> void:
	if not _follow or _timeline_scroll == null or _rows.is_empty() or _active_tab != 0:
		return
	var index := _follow_row_index()
	if index == _follow_index_cached:
		return
	_follow_index_cached = index
	var node: Control = _rows[index]["node"]
	_scroll_silent(maxi(0, int(node.position.y) - 2))


func _follow_row_index() -> int:
	var tick := _cursor_tick()
	for index in range(_rows.size()):
		if int(_rows[index].get("tick", 0)) >= tick:
			return index
	return _rows.size() - 1


func _deferred_scroll_follow() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or not _ui_ready:
		return
	_follow_index_cached = -1
	_update_follow_scroll()


func _scroll_catalog_to(template_id: String) -> void:
	call_deferred("_do_scroll_catalog_to", template_id)


func _do_scroll_catalog_to(template_id: String) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree() or _catalog_scroll == null:
		return
	var node: Control = _catalog_entry_by_id.get(template_id, null)
	if node == null or not is_instance_valid(node):
		return
	_catalog_scroll.scroll_vertical = maxi(0, int(node.position.y))


# --------------------------------------------------------------------------
# 数据辅助
# --------------------------------------------------------------------------

func _current_wave() -> Dictionary:
	if _waves.is_empty():
		return {}
	if _wave_index < 0 or _wave_index >= _waves.size():
		return {}
	var wave: Dictionary = _waves[_wave_index]
	return wave


func _duration() -> float:
	if _waves.is_empty():
		return 0.0
	var wave := _current_wave()
	return maxf(0.0, float(int(wave.get("end_tick", 0))) * STEP)


func _preview_end() -> float:
	return _duration() + PREVIEW_PADDING


func _cursor_tick() -> int:
	return int(floor(_time / STEP + 1e-6))


func _point_by_id(point_id: String) -> Dictionary:
	if point_id == "" or _waves.is_empty():
		return {}
	for point_value in _current_wave().get("points", []):
		if point_value is Dictionary and String(point_value.get("id", "")) == point_id:
			var point: Dictionary = point_value
			return point
	return {}


func _is_valid_point(point_id: String) -> bool:
	return not _point_by_id(point_id).is_empty()


func _event_times() -> Array:
	var times: Array = []
	for event_value in _visible_events():
		if not (event_value is Dictionary):
			continue
		var event_time := float(event_value.get("time", 0.0))
		if times.is_empty() or absf(float(times[times.size() - 1]) - event_time) > 0.000001:
			times.append(event_time)
	return times


func _template_item(template_id: String) -> Dictionary:
	var item: Variant = _catalog_by_id.get(template_id, null)
	if typeof(item) == TYPE_DICTIONARY:
		var data: Dictionary = item
		return data
	return {}


func _template_name(template_id: String) -> String:
	var item := _template_item(template_id)
	var name := String(item.get("name", "")).strip_edges()
	if name.is_empty():
		name = template_id
	if name.is_empty():
		name = "未知模板"
	return name


func _wave_short_name(index: int) -> String:
	if not _wave_mode:
		return "整关"
	if index < 0 or index >= _waves.size():
		return "波?"
	var wave: Dictionary = _waves[index]
	var name := String(wave.get("name", "")).strip_edges()
	if name.is_empty():
		return "波%d" % (index + 1)
	return "波%d %s" % [index + 1, name]


func _wave_display_name(index: int) -> String:
	if not _wave_mode:
		return "整关时间表"
	if index < 0 or index >= _waves.size():
		return "波次?"
	var wave: Dictionary = _waves[index]
	var name := String(wave.get("name", "")).strip_edges()
	if name.is_empty():
		return "第 %d 波" % (index + 1)
	return "第 %d 波 · %s" % [index + 1, name]


func _num_text(value: float) -> String:
	if absf(value - roundf(value)) < 0.0000001:
		return str(int(roundf(value)))
	return String.num(value, 3)


# --------------------------------------------------------------------------
# 文案
# --------------------------------------------------------------------------

## 仅统计合法地形行；无 terrain 或形状异常时返回 0，不凭空推断地形。
func _terrain_counts(map: Dictionary) -> Dictionary:
	var counts := {"walls": 0, "fixed": 0}
	var rows_value: Variant = map.get("terrain", null)
	if typeof(rows_value) != TYPE_ARRAY:
		return counts
	for raw_row in rows_value:
		if typeof(raw_row) != TYPE_STRING:
			continue
		var line := String(raw_row)
		for column_index in line.length():
			match line[column_index]:
				"#":
					counts["walls"] = int(counts["walls"]) + 1
				"F":
					counts["fixed"] = int(counts["fixed"]) + 1
	return counts


func _build_info_text() -> String:
	var lines: Array[String] = []
	var level_name := String(_level.get("name", "")).strip_edges()
	if level_name.is_empty():
		level_name = "未命名关卡"
	var level_id := String(_level.get("id", "")).strip_edges()
	lines.append("关卡：%s（%s）" % [level_name, level_id if level_id != "" else "无 id"])
	lines.append("")
	lines.append("【关卡说明 / 教学说明】")
	var description := String(_level.get("description", "")).strip_edges()
	if description.is_empty():
		lines.append("（未填写说明）")
	else:
		lines.append(description)
	lines.append("")
	lines.append("【规则】")
	var rules_value: Variant = _level.get("rules", {})
	var rules: Dictionary = rules_value if typeof(rules_value) == TYPE_DICTIONARY else {}
	lines.append("人数上限 %d · 限时 %s 秒 · 复活 %d 次 · 复活延迟 %s 秒 · 默认种子 %d" % [
		int(rules.get("max_units", 0)),
		_num_text(float(rules.get("timeout", 0.0))),
		int(rules.get("revives", 0)),
		_num_text(float(rules.get("revive_delay", 0.0))),
		int(rules.get("default_seed", 0)),
	])
	lines.append("")
	lines.append("语义：stats.radius 是圆形受击半径与绘制尺寸，不参与寻路碰撞；射程是攻击者中心到目标受击边缘的距离，不再自动加减半径。")
	var map_value: Variant = _level.get("map", {})
	var map: Dictionary = map_value if typeof(map_value) == TYPE_DICTIONARY else {}
	lines.append("")
	lines.append("【地图】")
	var terrain_counts := _terrain_counts(map)
	var has_terrain := map.has("terrain") and typeof(map.get("terrain", null)) == TYPE_ARRAY
	if has_terrain:
		lines.append("%d × %d；蓝色格允许我方布阵，其余格不能布阵；敌兵出生不受蓝色格限制。部署许可只由蓝色格决定，与地形分层独立。" % [
			int(map.get("width", 0)), int(map.get("height", 0))
		])
		lines.append("地形：. 普通地面可通行；# 静态障碍不可部署、不可生成、不可通行；F 固定远程位（障碍 %d 格 / 固定点 %d 格）。" % [
			int(terrain_counts.get("walls", 0)), int(terrain_counts.get("fixed", 0))
		])
		lines.append("墙体只阻挡移动：不阻挡索敌、近战、弹体或 AOE。移动只按单位中心点判定，受击圆可越过墙线或地图边界显示；出生中心必须在地图内且不在墙体内部。")
		lines.append("F 仅法师/射手可部署或生成，F 上的敌兵同波只能 1 名；F 本身不阻挡移动与攻击，路过单位不会被固定。障碍格不能部署或生成；玩家固定远程位可部署法师/射手，敌方固定出怪点不能同时是玩家部署格。")
		lines.append("固定远程位上的单位出生即固定、终身不移动、无属性增益，但仍可被近战和远程攻击。")
	else:
		lines.append("%d × %d；蓝色格允许我方布阵，其余格不能布阵；敌兵出生不受蓝色格限制。没有障碍格时，开战后所有格均可通行。" % [
			int(map.get("width", 0)), int(map.get("height", 0))
		])
	lines.append("")
	lines.append("【出怪计划】")
	for index in range(_waves.size()):
		var wave: Dictionary = _waves[index]
		var wave_title := "整关时间表"
		if _wave_mode:
			wave_title = "第 %d 波" % (index + 1)
			var wave_name := String(wave.get("name", "")).strip_edges()
			if not wave_name.is_empty():
				wave_title += " · %s" % wave_name
		var point_total := int(wave.get("points", []).size())
		var event_total := int(wave.get("events", []).size())
		var instance_total := 0
		for event_value in wave.get("events", []):
			if event_value is Dictionary:
				instance_total += int(event_value.get("count", 0))
		lines.append("%s：出怪点 %d 个 / 生成批次 %d 组 / 敌人 %d 名 / 最后生成 %s" % [
			wave_title, point_total, event_total, instance_total,
			PvePreviewModel.format_time(float(int(wave.get("end_tick", 0))) * STEP)
		])
		if _wave_mode:
			if bool(wave.get("has_next", false)):
				lines.append("  衔接：全部计划敌人生成并被消灭 → 等待 %s 秒 → 下一波" % _num_text(float(wave.get("wait_after_clear", 0.0))))
			else:
				lines.append("  衔接：最后一波，无下一波，等待不执行")
	lines.append("")
	lines.append("提示：这里只展示出怪计划，不预测战斗结果。返回后保留原来的布阵。")
	return "\n".join(PackedStringArray(lines))


# --------------------------------------------------------------------------
# UI 小工具
# --------------------------------------------------------------------------

func _make_label(text: String, font_size: int, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _make_button(text: String, min_width: float = 0.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(min_width, 28.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_HEADING)
	button.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	button.add_theme_color_override("font_disabled_color", Color(1.0, 1.0, 1.0, 0.32))
	button.add_theme_stylebox_override("normal", _box_style(COLOR_PANEL_ALT, COLOR_BORDER, 1, 6, 8.0, 3.0, 8.0, 3.0))
	button.add_theme_stylebox_override("hover", _box_style(COLOR_ROW_HOVER, COLOR_ACCENT, 1, 6, 8.0, 3.0, 8.0, 3.0))
	button.add_theme_stylebox_override("pressed", _box_style(COLOR_ROW_SELECTED, COLOR_ACCENT, 1, 6, 8.0, 3.0, 8.0, 3.0))
	button.add_theme_stylebox_override("disabled", _box_style(COLOR_PANEL, COLOR_BORDER, 1, 6, 8.0, 3.0, 8.0, 3.0))
	return button


func _box_style(bg: Color, border: Color, border_width: int = 1, radius: int = 6, margin_left: float = 8.0, margin_top: float = 3.0, margin_right: float = 8.0, margin_bottom: float = 3.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_left
	style.content_margin_top = margin_top
	style.content_margin_right = margin_right
	style.content_margin_bottom = margin_bottom
	return style


func _apply_panel(panel: PanelContainer, bg: Color, border: Color, border_width: int = 1, radius: int = 8) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0.0
	style.content_margin_top = 0.0
	style.content_margin_right = 0.0
	style.content_margin_bottom = 0.0
	panel.add_theme_stylebox_override("panel", style)


# --------------------------------------------------------------------------
# 底部时间轴（自绘，密集刻度按像素合并）
# --------------------------------------------------------------------------

class TimelineBar:
	extends Control

	signal scrub_requested(time: float)

	const PADDING := 14.0
	const TICK_MERGE_PX := 2
	const COLOR_BAR_BG := Color("101a24")
	const COLOR_AXIS := Color("31506a")
	const COLOR_TICK := Color("5d8aa8")
	const COLOR_TICK_DIM := Color("3c5c74")
	const COLOR_SELECTED := Color("f8fafc")
	const COLOR_PLAYHEAD := Color("ffd166")
	const COLOR_TEXT := Color("9fb4c6")
	const COLOR_END := Color("e8eef5")

	const EDGE_PADDING := 0.2
	var duration := 0.0
	var duration_text := "00:00.000"
	var events: Array = []
	var cursor_time := 0.0
	var selected_point_id := ""
	var _dragging := false
	var _instance_total := 0

	func _init() -> void:
		custom_minimum_size = Vector2(0.0, 62.0)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = true

	func configure(new_duration: float, new_duration_text: String, new_events: Array, new_selected: String) -> void:
		duration = maxf(0.0, new_duration)
		duration_text = new_duration_text
		events = new_events
		selected_point_id = new_selected
		_instance_total = 0
		for event in events:
			if event is Dictionary:
				_instance_total += int(event.get("count", 0))
		queue_redraw()

	func set_cursor(time: float, new_selected: String) -> void:
		cursor_time = clampf(time, -EDGE_PADDING, duration + EDGE_PADDING)
		selected_point_id = new_selected
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var button := event as InputEventMouseButton
			if button.button_index != MOUSE_BUTTON_LEFT:
				return
			if button.pressed:
				_dragging = true
				_emit_at(button.position.x)
			else:
				_dragging = false
			accept_event()
			return
		if event is InputEventMouseMotion and _dragging:
			_emit_at((event as InputEventMouseMotion).position.x)
			accept_event()

	func _emit_at(x: float) -> void:
		var usable := maxf(1.0, size.x - PADDING * 2.0)
		var ratio := clampf((x - PADDING) / usable, 0.0, 1.0)
		scrub_requested.emit(-EDGE_PADDING + ratio * (duration + EDGE_PADDING * 2.0))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), COLOR_BAR_BG)
		var font := get_theme_default_font()
		if font == null:
			font = ThemeDB.fallback_font
		var font_size := 10
		var axis_y := maxf(24.0, size.y - 20.0)
		var usable := maxf(1.0, size.x - PADDING * 2.0)
		draw_line(Vector2(PADDING, axis_y), Vector2(size.x - PADDING, axis_y), COLOR_AXIS, 2.0, true)

		draw_string(font, Vector2(PADDING, axis_y + 15.0), "-00:00.200", HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, COLOR_TEXT)
		var padded_end_text := PvePreviewModel.format_time(duration + EDGE_PADDING)
		var end_size := font.get_string_size(padded_end_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, Vector2(size.x - PADDING - end_size.x, axis_y + 15.0), padded_end_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, COLOR_TEXT)
		if duration > 0.0:
			var end_caption := "本波出怪结束"
			var caption_size := font.get_string_size(end_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
			var spawn_end_x := PADDING + usable * (duration + EDGE_PADDING) / (duration + EDGE_PADDING * 2.0)
			draw_string(font, Vector2(maxf(PADDING, spawn_end_x - caption_size.x), 14.0), end_caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, COLOR_END)
			draw_line(Vector2(spawn_end_x, 18.0), Vector2(spawn_end_x, axis_y), COLOR_TICK_DIM, 1.0, true)

		if duration <= 0.0:
			var zero_text := "本波全部 %d 名敌人于 0 秒生成" % _instance_total
			if _instance_total <= 0:
				zero_text = "本波没有出怪"
			var zero_size := font.get_string_size(zero_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11)
			draw_string(font, Vector2((size.x - zero_size.x) * 0.5, axis_y - 12.0), zero_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, COLOR_SELECTED)

		var buckets := {}
		for event in events:
			if not (event is Dictionary):
				continue
			var event_time := float(event.get("time", 0.0))
			var x := PADDING + usable * clampf((event_time + EDGE_PADDING) / (duration + EDGE_PADDING * 2.0), 0.0, 1.0)
			var key := int(x / float(TICK_MERGE_PX))
			var bucket: Variant = buckets.get(key, null)
			if bucket == null:
				bucket = {"count": 0, "selected": false, "x": x}
				buckets[key] = bucket
			var data: Dictionary = bucket
			data["count"] = int(data["count"]) + int(event.get("count", 0))
			if selected_point_id != "" and String(event.get("point_id", "")) == selected_point_id:
				data["selected"] = true
		for key in buckets.keys():
			var data: Dictionary = buckets[key]
			var count := int(data["count"])
			var x: float = data["x"]
			var active: bool = bool(data["selected"])
			var height := clampf(6.0 + float(count) * 2.0, 6.0, 26.0)
			var color := COLOR_TICK
			if selected_point_id != "":
				color = COLOR_SELECTED if active else COLOR_TICK_DIM
			elif active:
				color = COLOR_SELECTED
			draw_line(Vector2(x, axis_y - height), Vector2(x, axis_y), color, 2.0 if active else 1.0, true)

		var cursor_x := PADDING + usable * clampf((cursor_time + EDGE_PADDING) / (duration + EDGE_PADDING * 2.0), 0.0, 1.0)
		draw_line(Vector2(cursor_x, 5.0), Vector2(cursor_x, axis_y + 4.0), COLOR_PLAYHEAD, 2.0, true)
		draw_circle(Vector2(cursor_x, axis_y), 4.0, COLOR_PLAYHEAD)
		draw_circle(Vector2(cursor_x, axis_y), 2.0, COLOR_BAR_BG)


func _enter_tree() -> void:
	preload("res://tools/battle_lab/pve/tool_theme.gd").apply(self)
