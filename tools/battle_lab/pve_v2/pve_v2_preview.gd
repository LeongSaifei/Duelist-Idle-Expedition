extends Control

## PvE v2 静态预览界面（worker D）。
##
## 简化情报页：选波、完整静态敌阵、当前准备阵容、敌人图鉴全数值与规则。
## 后台逐波预计算全部单位的 probe_unit；点击读取缓存，未完成则显示加载中。
## 显示初始追击目标、双方射程、
## 实际初始路线；射程内明确写"可直接攻击，无需移动"且不画路线；无目标时明确文案。
## 没有时间轴 / 回放 / 播放 / 生成闪烁，不模拟未来、不预测首击；索敌只调
## v2_sim.probe_unit，预览与战斗共用同一候选函数。
##
## 契约见 .local/tasks/pve_v2_20261028/API.md §4。E/F 直接实例化本 Control 并调用
## set_context(level, placements)；切波用 select_wave(index)，点单位用
## select_unit(unit_id)，测试/调试用 get_state()。

signal back_requested

const V2Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const PreviewJobs := preload("res://tools/battle_lab/pve_v2/v2_preview_jobs.gd")
const PreviewModel := preload("res://tools/battle_lab/pve_v2/v2_preview_model.gd")
const PreviewBoard := preload("res://tools/battle_lab/pve_v2/v2_preview_board.gd")

const COLOR_ROOT_BG := Color("0b141c")
const COLOR_PANEL := Color("13212c")
const COLOR_PANEL_ALT := Color("162735")
const COLOR_ROW := Color("172632")
const COLOR_BORDER := Color("2a4053")
const COLOR_ACCENT := Color("ffd166")
const COLOR_ACCENT_2 := Color("4fd1a5")
const COLOR_TEXT := Color("d7e2ec")
const COLOR_MUTED := Color("93a7b8")
const COLOR_HEADING := Color("f1f6fb")
const COLOR_DANGER := Color("e87979")

var _level: Dictionary = {}
var _placements: Array = []
var _model: Dictionary = {}
var _waves: Array = []
var _catalog: Array = []
var _class_catalog: Array = []
var _setup: Dictionary = {}

var _wave_index := 0
var _selected_unit_id := ""
var _probe: Dictionary = {}
var _info_text := ""

var _enemy_name_by_id: Dictionary = {}
var _class_stats_by_id: Dictionary = {}

var _job = null
var _probe_cache: Dictionary = {}
var _wave_errors: Dictionary = {}
var _probes_total := 0
var _probes_ready := 0
var _calculation_done := true
var _loading_label: Label = null

var _ui_ready := false
var _board = null
var _title_label: Label = null
var _subtitle_label: Label = null
var _rules_label: Label = null
var _wave_option: OptionButton = null
var _info_label: Label = null
var _roster_label: Label = null
var _catalog_box: VBoxContainer = null
var _class_box: VBoxContainer = null


# --------------------------------------------------------------------------
# 生命周期
# --------------------------------------------------------------------------

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_ui()
	_refresh_all()
	_start_precompute()


# --------------------------------------------------------------------------
# 固定公开 API
# --------------------------------------------------------------------------

## 应用"关卡 + 当前准备阵容"。校验失败返回 errors 且完全保留旧状态（事务性）。
func set_context(level: Dictionary, placements: Array = []) -> Array[String]:
	var built: Dictionary = PreviewModel.build(level, placements)
	if not bool(built.get("ok", false)):
		return _string_array(built.get("errors", []))
	# 空阵容也构建一份零玩家 setup（A 的 allow_empty_placement 开关）：编辑器可在
	# 没有阵容时先看完整敌阵与图鉴。注意 v2_sim 仍要求至少一名玩家，所以空阵容只
	# 展示、不打 probe；点击单位由 select_unit 明确提示，绝不伪造玩家。
	var runtime: Array = V2Level.runtime_placements(level, placements)
	var setup_options: Dictionary = {}
	if placements.is_empty():
		setup_options["allow_empty_placement"] = true
	var setup: Dictionary = V2Level.engine_setup(level, runtime, setup_options)
	var setup_errors: Array[String] = _string_array(setup.get("errors", []))
	if not setup_errors.is_empty():
		return setup_errors

	_cancel_precompute()
	_probe_cache.clear()
	_wave_errors.clear()
	_probes_ready = 0
	_level = (built.get("level", {}) as Dictionary).duplicate(true)
	_placements = placements.duplicate(true)
	_model = built
	_waves = built.get("waves", [])
	_catalog = built.get("catalog", [])
	_class_catalog = built.get("class_catalog", [])
	_setup = setup
	_wave_index = 0
	_selected_unit_id = ""
	_probe = {}
	_info_text = _default_info()
	_rebuild_name_caches()
	if _ui_ready:
		_refresh_all()
	_start_precompute()
	var no_errors: Array[String] = []
	return no_errors


## 只读状态快照，供测试/调试；不改变任何状态、不暴露节点。
func get_state() -> Dictionary:
	var target_id := String(_probe.get("target_id", ""))
	var wave := _current_wave()
	return {
		"loading": not _calculation_done,
		"probes_ready": _probes_ready,
		"probes_total": _probes_total,
		"selected_loading": not _selected_unit_id.is_empty() and not _probe_cache.has(_cache_key(_wave_index, _selected_unit_id)) and not _calculation_done,
		"wave_index": _wave_index,
		"wave_count": _waves.size(),
		"wave_id": String(wave.get("id", "")),
		"selected_unit": _selected_unit_id,
		"target_id": target_id,
		"attackable": bool(_probe.get("attackable", false)),
		"in_range": bool(_probe.get("in_range", false)),
		"reason": String(_probe.get("reason", "")),
		"path_size": _path_size(_probe),
		"text": _info_text,
		"enemy_ids": _current_enemy_ids(),
		"roster_ids": _current_roster_ids(),
	}


## 切波：只换静态敌阵（保留关卡、规则、阵容），清除选中与路线。
func select_wave(index: int) -> void:
	if index < 0 or index >= _waves.size():
		return
	_wave_index = index
	_selected_unit_id = ""
	_probe = {}
	_info_text = _default_info()
	if not _ui_ready:
		return
	if _wave_option != null:
		_wave_option.select(index)
	_board.clear_selection()
	_refresh_board()
	_set_info(_info_text)


## 选中任一单位（敌我皆可）：仅查缓存，不在主线程计算路线。
func select_unit(unit_id: String) -> void:
	if _waves.is_empty() or _setup.is_empty() or _placements.is_empty():
		_selected_unit_id = ""
		_probe = {}
		if not _waves.is_empty() and _placements.is_empty():
			_info_text = "当前准备阵容为空：没有红方单位，无法计算初始追击目标。\n完整敌阵与图鉴仍可查看。"
		else:
			_info_text = "未加载关卡或当前准备阵容，无法计算初始追击目标。"
		if _ui_ready:
			_board.clear_selection()
			_set_info(_info_text)
		return
	var unit := _find_unit(unit_id)
	if unit.is_empty():
		_selected_unit_id = ""
		_probe = {}
		_info_text = "棋盘上没有单位 %s，无法预览。" % unit_id
		if _ui_ready:
			_board.clear_selection()
			_set_info(_info_text)
		return
	_selected_unit_id = unit_id
	_apply_cached_selection()


func _cache_key(wave: int, unit: String) -> String:
	return "%d/%s" % [wave, unit]


func _cancel_precompute() -> void:
	if is_instance_valid(_job):
		_job.cancel()
	_job = null


func _exit_tree() -> void:
	_cancel_precompute()


func _start_precompute() -> void:
	if not is_inside_tree() or _job != null:
		return
	_probes_total = 0
	if not _placements.is_empty():
		for wave in _waves:
			_probes_total += _placements.size() + wave.get("enemies", []).size()
	_calculation_done = _probes_total == 0
	if not _calculation_done:
		_job = PreviewJobs.new()
		get_tree().root.add_child(_job)
		var error: Error = _job.start(_setup)
		if error != OK:
			for index in _waves.size():
				_wave_errors[index] = "无法启动后台路线计算（%s）" % error_string(error)
			_calculation_done = true
			_cancel_precompute()
	_update_loading_text()


func _process(_delta: float) -> void:
	if not is_instance_valid(_job):
		return
	var selected_ready := false
	var packets: Array = _job.take_results()
	var done: bool = _job.is_done()
	if done:
		packets.append_array(_job.take_results())
	for packet in packets:
		var wave := int(packet.get("wave", -1))
		if packet.has("errors"):
			_wave_errors[wave] = "；".join(packet["errors"])
			selected_ready = selected_ready or wave == _wave_index
		else:
			var id := String(packet.get("unit", ""))
			_probe_cache[_cache_key(wave, id)] = packet["probe"]
			_probes_ready += 1
			selected_ready = selected_ready or (wave == _wave_index and id == _selected_unit_id)
	if done and not _calculation_done:
		_calculation_done = true
		for index in _waves.size():
			if _wave_errors.has(index): continue
			for unit in _waves[index].get("enemies", []) + _model.get("placements", []):
				var id := String(unit.get("unit_id", unit.get("id", "")))
				if not _probe_cache.has(_cache_key(index, id)):
					_wave_errors[index] = "后台计算未返回完整结果，请重新打开预览。"
					selected_ready = selected_ready or index == _wave_index
					break
	_update_loading_text()
	if selected_ready and not _selected_unit_id.is_empty():
		_apply_cached_selection()


func _update_loading_text() -> void:
	if _loading_label == null: return
	if _probes_total == 0:
		_loading_label.text = "当前无玩家阵容：仅展示敌阵与图鉴。"
	elif not _calculation_done:
		_loading_label.text = "路线加载中：%d/%d（所有波次、双方单位）" % [_probes_ready, _probes_total]
	elif not _wave_errors.is_empty():
		_loading_label.text = "部分路线加载失败，请点击单位查看原因。"
	else:
		_loading_label.text = "全部路线已就绪：%d/%d" % [_probes_ready, _probes_total]


func _apply_cached_selection() -> void:
	var unit := _find_unit(_selected_unit_id)
	if unit.is_empty(): return
	_probe = _probe_cache.get(_cache_key(_wave_index, _selected_unit_id), {})
	if _wave_errors.has(_wave_index):
		_info_text = "路线加载失败：%s" % _wave_errors[_wave_index]
	elif _probe.is_empty():
		_info_text = "已选 %s · 路线加载中……\n后台正在计算所有波次的初始索敌与路线，请稍候。" % _selected_unit_id
	else:
		_info_text = _describe(unit, _probe)
	if _ui_ready:
		_board.set_selection(_selected_unit_id, _probe)
		_set_info(_info_text)


# --------------------------------------------------------------------------
# 公开辅助（给 E/F 的嵌入便利，不属于冻结接口）
# --------------------------------------------------------------------------

func has_context() -> bool:
	return not _waves.is_empty()


func current_wave_index() -> int:
	return _wave_index


func current_wave_count() -> int:
	return _waves.size()


# --------------------------------------------------------------------------
# 数据与描述
# --------------------------------------------------------------------------

func _current_wave() -> Dictionary:
	if _wave_index < 0 or _wave_index >= _waves.size():
		return {}
	return _waves[_wave_index]


func _current_enemy_ids() -> Array:
	var ids: Array = []
	for enemy in _current_wave().get("enemies", []):
		ids.append(String(enemy.get("unit_id", "")))
	return ids


func _current_roster_ids() -> Array:
	var ids: Array = []
	for placement in _model.get("placements", []):
		ids.append(String(placement.get("unit_id", placement.get("id", ""))))
	return ids


func _find_unit(unit_id: String) -> Dictionary:
	for unit in _current_units():
		if String(unit.get("unit_id", "")) == unit_id:
			return unit
	return {}


## 当前波全部单位（蓝方完整敌阵 + 红方准备阵容），带各自射程供棋盘画圈。
func _current_units() -> Array:
	var units: Array = []
	var wave := _current_wave()
	for enemy in wave.get("enemies", []):
		var stats: Dictionary = enemy.get("stats", {})
		units.append({
			"unit_id": String(enemy.get("unit_id", "")),
			"team": "blue",
			"class_id": String(enemy.get("class_id", "")),
			"cell": enemy.get("cell", Vector2i(-1, -1)),
			"range": 0.0 if enemy.get("body_size", Vector2.ZERO) != Vector2.ZERO else float(stats.get("range", 0.0)),
			"body_size": enemy.get("body_size", Vector2.ZERO),
			"mage_boss": enemy.get("mage_boss", false),
			"tank_boss": enemy.get("tank_boss", false),
			"priest_boss": enemy.get("priest_boss", false),
			"warrior_boss": enemy.get("warrior_boss", false),
			"warrior_clone": enemy.get("warrior_clone", false),
			"fixed": enemy.get("fixed", false),
		})
	for placement in _model.get("placements", []):
		var class_id := String(placement.get("class_id", ""))
		var class_stats: Dictionary = _class_stats_by_id.get(class_id, {})
		units.append({
			"unit_id": String(placement.get("unit_id", placement.get("id", ""))),
			"team": "red",
			"class_id": class_id,
			"cell": placement.get("cell", Vector2i(-1, -1)),
			"range": float(class_stats.get("range", 0.0)),
			"fixed": placement.get("fixed", false),
		})
	return units


func _rebuild_name_caches() -> void:
	_enemy_name_by_id.clear()
	for wave in _waves:
		for enemy in wave.get("enemies", []):
			_enemy_name_by_id[String(enemy.get("unit_id", ""))] = String(enemy.get("name", ""))
	_class_stats_by_id.clear()
	for item in _class_catalog:
		_class_stats_by_id[String(item.get("class_id", ""))] = item.get("stats", {})


func _unit_display_name(unit: Dictionary) -> String:
	var unit_id := String(unit.get("unit_id", ""))
	if _enemy_name_by_id.has(unit_id):
		var enemy_name := String(_enemy_name_by_id[unit_id])
		if not enemy_name.is_empty():
			return enemy_name
	return PreviewModel.class_name_of(String(unit.get("class_id", "")))


func _describe(unit: Dictionary, probe: Dictionary) -> String:
	var lines: Array[String] = []
	var team_text := "红方玩家" if String(unit.get("team", "")) == "red" else "蓝方敌人"
	lines.append("已选 %s · %s（%s）" % [
		String(unit.get("unit_id", "")),
		team_text,
		PreviewModel.class_name_of(String(unit.get("class_id", ""))),
	])
	var support: bool = probe.get("support", false)
	lines.append("%s %s 格 · 受击半径 %s 格" % [
		"治疗范围" if support else "射程",
		PreviewModel.number_text(float(probe.get("range", 0.0))),
		PreviewModel.number_text(float(probe.get("hurt_radius", 0.0))),
	])
	if unit.get("fixed", false):
		lines.append("固定单位：开战后原地待命。")
	var target_id := String(probe.get("target_id", ""))
	if target_id.is_empty():
		if String(probe.get("reason", "")) == "fixed_wait":
			lines.append("固定单位：射程内没有可攻击的敌人，且无法移动。")
		lines.append("待命。有伤员进入治疗范围时会施法，附近无队友时会跟队。" if support else "没有任何可攻击或可达的敌人。")
		return "\n".join(lines)
	var target := _find_unit(target_id)
	var target_name := target_id
	if not target.is_empty():
		target_name = "%s（%s）" % [target_id, _unit_display_name(target)]
	lines.append(("初始支援目标：%s" if support else "初始追击目标：%s") % target_name)
	if bool(probe.get("in_range", false)):
		lines.append("伤员已在范围内，可原地治疗。" if support else "目标已在射程内 —— 可直接攻击，无需移动。")
	else:
		var route: Dictionary = probe.get("route", {})
		if bool(route.get("reachable", false)):
			var distance := float(route.get("distance", INF))
			var distance_text := "—"
			if is_finite(distance):
				distance_text = PreviewModel.number_text(distance)
			lines.append("不在射程内。实际初始路线：%d 个路径点，路程约 %s 格。" % [
				_path_size(probe),
				distance_text,
			])
		else:
			lines.append("不在射程内，且没有可达路线。")
	lines.append("仅展示开波时的支援路线，牧师会随伤情调整目标。" if support else "提示：初始追击目标可能在移动中改变（仅展示开波瞬间状态，不预测未来、不预测首击）。")
	return "\n".join(lines)


func _path_size(probe: Dictionary) -> int:
	var path = probe.get("path", null)
	if path is Array and not (path as Array).is_empty():
		return (path as Array).size()
	var route = probe.get("route", null)
	if route is Dictionary:
		var route_path = (route as Dictionary).get("path", null)
		if route_path is Array:
			return (route_path as Array).size()
	return 0


func _default_info() -> String:
	return "点击任意单位查看初始追击目标与实际初始路线。\n初始追击目标可能在移动中改变（只展示开波瞬间状态，不模拟未来、不预测首击）。"


# --------------------------------------------------------------------------
# UI 构建
# --------------------------------------------------------------------------

func _ensure_ui() -> void:
	if _ui_ready:
		return
	_ui_ready = true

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
	_refresh_all()


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0.0, 38.0)
	header.add_theme_constant_override("separation", 8)
	parent.add_child(header)

	var back_button := _make_button("返回", 70.0)
	back_button.name = "BackButton"
	back_button.pressed.connect(func() -> void: back_requested.emit())
	header.add_child(back_button)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)
	_title_label = _make_label("PvE v2 静态预览", 17, COLOR_HEADING)
	_title_label.name = "TitleLabel"
	# Metadata must not enlarge the header beyond the viewport. Full text stays in tooltips.
	_title_label.clip_text = true
	_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_title_label)
	_subtitle_label = _make_label("未加载关卡", 11, COLOR_MUTED)
	_subtitle_label.name = "SubtitleLabel"
	_subtitle_label.clip_text = true
	_subtitle_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_box.add_child(_subtitle_label)

	var wave_label := _make_label("波次", 11, COLOR_MUTED)
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(wave_label)
	_wave_option = OptionButton.new()
	_wave_option.name = "WaveOption"
	_wave_option.custom_minimum_size = Vector2(170.0, 28.0)
	_wave_option.focus_mode = Control.FOCUS_NONE
	_wave_option.add_theme_font_size_override("font_size", 12)
	_wave_option.item_selected.connect(_on_wave_selected)
	header.add_child(_wave_option)

	_rules_label = _make_label("", 11, COLOR_MUTED)
	_rules_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_rules_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rules_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_rules_label)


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
	_board = PreviewBoard.new()
	_board.name = "PreviewBoard"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_margin.add_child(_board)
	_board.unit_selected.connect(_on_board_unit_selected)

	var info_panel := PanelContainer.new()
	info_panel.name = "SelectionPanel"
	info_panel.custom_minimum_size = Vector2(0.0, 158.0)
	_apply_panel(info_panel, COLOR_PANEL, COLOR_BORDER, 1, 8)
	left.add_child(info_panel)
	var info_margin := MarginContainer.new()
	info_margin.add_theme_constant_override("margin_left", 10)
	info_margin.add_theme_constant_override("margin_right", 10)
	info_margin.add_theme_constant_override("margin_top", 6)
	info_margin.add_theme_constant_override("margin_bottom", 6)
	info_panel.add_child(info_margin)
	var info_box := VBoxContainer.new()
	info_box.add_theme_constant_override("separation", 3)
	info_margin.add_child(info_box)
	var info_heading := _make_label("初始索敌与路线（静态，不模拟未来）", 12, COLOR_ACCENT)
	info_box.add_child(info_heading)
	_info_label = _make_label(_default_info(), 12, COLOR_TEXT, true)
	_info_label.name = "InfoLabel"
	_info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_box.add_child(_info_label)
	_loading_label = _make_label("", 12, COLOR_ACCENT, true)
	_loading_label.name = "RouteLoadingLabel"
	info_box.add_child(_loading_label)
	_update_loading_text()
	_roster_label = _make_label("", 11, COLOR_MUTED, true)
	_roster_label.name = "RosterLabel"
	info_box.add_child(_roster_label)

	var right := PanelContainer.new()
	right.name = "RightPanel"
	right.custom_minimum_size = Vector2(486.0, 0.0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_apply_panel(right, COLOR_PANEL, COLOR_BORDER, 1, 8)
	body.add_child(right)
	var right_margin := MarginContainer.new()
	right_margin.add_theme_constant_override("margin_left", 8)
	right_margin.add_theme_constant_override("margin_right", 8)
	right_margin.add_theme_constant_override("margin_top", 6)
	right_margin.add_theme_constant_override("margin_bottom", 6)
	right.add_child(right_margin)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 4)
	right_margin.add_child(right_box)

	var catalog_heading := _make_label("敌人图鉴（全关模板 · 完整数值 · 每波数量）", 12, COLOR_ACCENT)
	right_box.add_child(catalog_heading)
	var catalog_scroll := ScrollContainer.new()
	catalog_scroll.name = "CatalogScroll"
	catalog_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	catalog_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_box.add_child(catalog_scroll)
	_catalog_box = VBoxContainer.new()
	_catalog_box.name = "CatalogBox"
	_catalog_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_catalog_box.add_theme_constant_override("separation", 4)
	catalog_scroll.add_child(_catalog_box)

	var class_heading := _make_label("玩家职业默认数值", 12, COLOR_ACCENT)
	right_box.add_child(class_heading)
	var class_scroll := ScrollContainer.new()
	class_scroll.name = "ClassScroll"
	class_scroll.custom_minimum_size = Vector2(0.0, 150.0)
	class_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_box.add_child(class_scroll)
	_class_box = VBoxContainer.new()
	_class_box.name = "ClassBox"
	_class_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_class_box.add_theme_constant_override("separation", 4)
	class_scroll.add_child(_class_box)


func _refresh_all() -> void:
	if not _ui_ready:
		return
	var level_name := String(_level.get("name", ""))
	var level_id := String(_level.get("id", ""))
	_title_label.text = "PvE v2 静态预览 · %s" % (level_name if not level_name.is_empty() else "未加载关卡")
	var subtitle := ""
	if not level_id.is_empty():
		subtitle = "关卡 id：%s" % level_id
		var description := String(_level.get("description", ""))
		if not description.is_empty():
			subtitle += " · " + description
	_subtitle_label.text = subtitle if not subtitle.is_empty() else "未加载关卡"
	_title_label.tooltip_text = _title_label.text
	_subtitle_label.tooltip_text = subtitle
	_rules_label.text = _rules_text()
	_apply_wave_options()
	_rebuild_catalog()
	_refresh_board()
	_set_info(_info_text)


func _rules_text() -> String:
	if _model.is_empty():
		return ""
	var rules: Dictionary = _model.get("rules", {})
	return "规则：最多 %d 人 · 总时限 %s 秒 · 默认种子 %d · 共 %d 波" % [
		int(rules.get("max_units", 0)),
		PreviewModel.number_text(float(rules.get("timeout", 0.0))),
		int(rules.get("default_seed", 0)),
		int(rules.get("wave_count", 0)),
	]


func _apply_wave_options() -> void:
	if _wave_option == null:
		return
	_wave_option.clear()
	for wave in _waves:
		_wave_option.add_item("%d. %s" % [int(wave.get("index", 0)) + 1, String(wave.get("name", ""))])
	if not _waves.is_empty():
		var index := clampi(_wave_index, 0, _waves.size() - 1)
		_wave_option.select(index)


func _rebuild_catalog() -> void:
	_clear_box(_catalog_box)
	_clear_box(_class_box)
	for item in _catalog:
		var per_wave := PreviewModel.per_wave_text(item.get("per_wave", []))
		var header := "%s（%s） · 模板 %s · 合计 %d · 每波 %s" % [
			String(item.get("name", "")),
			String(item.get("class_name", "")),
			String(item.get("template_id", "")),
			int(item.get("total", 0)),
			per_wave,
		]
		var body := String(item.get("stats_text", ""))
		var description := String(item.get("description", ""))
		if not description.is_empty():
			body += "\n" + description
		_add_catalog_row(_catalog_box, header, body, COLOR_TEXT)
	for item in _class_catalog:
		var header := "%s（%s）" % [
			String(item.get("class_name", "")),
			String(item.get("class_id", "")),
		]
		_add_catalog_row(_class_box, header, String(item.get("stats_text", "")), COLOR_TEXT)


func _add_catalog_row(parent: VBoxContainer, header: String, body: String, color: Color) -> void:
	var panel := PanelContainer.new()
	_apply_panel(panel, COLOR_ROW, COLOR_BORDER, 1, 5)
	parent.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 7)
	margin.add_theme_constant_override("margin_right", 7)
	margin.add_theme_constant_override("margin_top", 3)
	margin.add_theme_constant_override("margin_bottom", 3)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	margin.add_child(box)
	var header_label := _make_label(header, 12, COLOR_HEADING, true)
	box.add_child(header_label)
	var body_label := _make_label(body, 10, color, true)
	box.add_child(body_label)


func _refresh_board() -> void:
	if not _ui_ready or _board == null:
		return
	if _waves.is_empty():
		_board.set_preview({}, [], [])
		_roster_label.text = "阵容：未加载"
		return
	_board.set_preview(_model.get("map", {}), _current_units(), [])
	var roster_parts: Array[String] = []
	for placement in _model.get("placements", []):
		var cell: Vector2i = placement.get("cell", Vector2i(-1, -1))
		roster_parts.append("%s %s(%d,%d)" % [
			String(placement.get("unit_id", placement.get("id", ""))),
			PreviewModel.class_name_of(String(placement.get("class_id", ""))),
			cell.x + 1,
			cell.y + 1,
		])
	if roster_parts.is_empty():
		_roster_label.text = "准备阵容：未提供"
	else:
		_roster_label.text = "准备阵容（%d 人）：%s" % [roster_parts.size(), "，".join(roster_parts)]


func _set_info(text: String) -> void:
	_info_text = text
	if _ui_ready and _info_label != null:
		_info_label.text = text


func _on_wave_selected(index: int) -> void:
	select_wave(index)


func _on_board_unit_selected(unit_id: String) -> void:
	select_unit(unit_id)


# --------------------------------------------------------------------------
# 工具
# --------------------------------------------------------------------------

func _string_array(value) -> Array[String]:
	var output: Array[String] = []
	if value is Array:
		for item in value:
			output.append(String(item))
	return output


func _clear_box(box: VBoxContainer) -> void:
	if box == null:
		return
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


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
	button.add_theme_stylebox_override("normal", _box_style(COLOR_PANEL_ALT, COLOR_BORDER, 1, 6, 8.0, 3.0, 8.0, 3.0))
	button.add_theme_stylebox_override("hover", _box_style(COLOR_ROW, COLOR_ACCENT, 1, 6, 8.0, 3.0, 8.0, 3.0))
	button.add_theme_stylebox_override("pressed", _box_style(COLOR_PANEL, COLOR_ACCENT, 1, 6, 8.0, 3.0, 8.0, 3.0))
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
	panel.add_theme_stylebox_override("panel", style)
