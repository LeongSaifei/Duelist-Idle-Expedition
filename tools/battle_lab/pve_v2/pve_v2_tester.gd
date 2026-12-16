extends Control

const PriestBoss := preload("res://tools/battle_lab/pve_v2/priest_boss.gd")
const TankBoss := preload("res://tools/battle_lab/pve_v2/tank_boss.gd")
const Priest := preload("res://tools/battle_lab/pve_v2/priest.gd")
const MageBoss := preload("res://tools/battle_lab/pve_v2/mage_boss.gd")
const WarriorBoss := preload("res://tools/battle_lab/pve_v2/warrior_boss.gd")
## PvE v2 关卡测试器（Tester UI）。
##
## 职责：准备阶段布阵（职业 + 每格 1 人 + 人数上限），开战后交给 v2_session
## 后台有限缓冲播放；UI 只消费快照与事件，不自行步进模拟、不使用倍速。
## 公开 API 见 .local/tasks/pve_v2_20261028/API.md §5。
##
## 嵌入模式：root 的 lab.gd 会 load 本脚本并 new()/add_child()，不经过 scene_host；
## 独立模式：main.tscn -> scene_host.gd -> 本脚本。两种模式都必须可用。
## 依赖（v2_session / 预览 / 编辑器）全部动态 load：文件尚未交付时给出可读错误，
## 不在解析期崩溃。

signal back_requested

const Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const BoardViewScript := preload("res://tools/battle_lab/pve_v2/board_view.gd")
const Artillery := preload("res://tools/battle_lab/pve_v2/artillery_boss.gd")
const SESSION_PATH := "res://tools/battle_lab/pve_v2/v2_session.gd"
const PREVIEW_PATH := "res://tools/battle_lab/pve_v2/pve_v2_preview.gd"
const EDITOR_SCENE := "res://tools/battle_lab/pve_v2/editor.tscn"
const EDITOR_SCRIPT := "res://tools/battle_lab/pve_v2/pve_v2_editor.gd"
const MENU_SCENE := "res://tools/battle_lab/main.tscn"

const PHASE_PREP := "prep"
const PHASE_RUNNING := "running"
const PHASE_PAUSED := "paused"
const PHASE_FINISHED := "finished"

const BUFFER_PREFILL_TICKS := 60
const BUFFER_CAPACITY_TICKS := 180
const MAX_LOG_LINES := 300
const COMPACT_LOG_LINES := 10
const MAX_SAFE_SEED := 9007199254740991
const MAX_SAMPLE_SQUAD := 4

const CLASS_ORDER := ["tank", "warrior", "mage", "archer", Priest.ID]
const CLASS_NAMES := {"tank": "坦克", "warrior": "战士", "mage": "法师", "archer": "射手", Priest.ID: "牧师"}
const FIXED_POINT_CLASSES := ["mage", "archer"]
const TERRAIN_GROUND := "."
const TERRAIN_WALL := "#"

const LOCK_MESSAGE := "战斗进行中或已暂停：关卡、阵容与种子已锁定，请先重置或返回。"
const PREVIEW_LOCK_MESSAGE := "只有准备阶段可以打开情报预览：请先重置到准备阶段。"
const WINDOW_TITLE := "战斗实验室 · PvE v2 关卡测试器　|　F3 性能监控"

const COLOR_IDLE := Color("8fa3b8")
const COLOR_COMBAT := Color("ffffff")
const COLOR_VICTORY_TAIL := Color("4dd0e1")
const COLOR_TIMEOUT := Color("e05d5d")
const COLOR_VICTORY := Color("6dd36d")
const COLOR_HINT := Color("ffd166")
const COLOR_TEXT := Color("c9d6e2")
const COLOR_MUTED := Color("9fb0c2")
const COLOR_HEADING := Color("e8eef5")

## 编辑器往返草稿（同进程内 static，跨场景重建仍保留未保存阵容）。
static var _stashed_draft: Dictionary = {}

var _level: Dictionary = {}
var _classes: Dictionary = {}

var _placements: Array = []
var _prebattle_placements: Array = []
var _selected_unit_id := ""
var _max_units := 4
var _unit_serial := 0
var _state_ready := false

var _phase := PHASE_PREP
var _debug_enabled := true
var _draft_mode := false
var _back_available := true

var _session = null
var _perf := preload("res://tools/battle_lab/pve_v2/perf/monitor.gd").new()
var _last_snapshot: Dictionary = {}
var _final_snapshot: Dictionary = {}
var _result_visible := false
var _session_errors: Array[String] = []

var _seed_value := 0
var _battle_seed := 0
var _has_battle := false

var _log_lines: Array = []
var _log_batching := false
var _log_expanded := false
var _log_dirty := true
var _lock_generation := 0
var _ui_ready := false

var _root: Control = null
var _board = null

var _intel_preview = null
var _intel_layer: Control = null
var _intel_preview_script: Script = null
var _intel_preview_open := false

var _title_label: Label = null
var _level_label: Label = null
var _overview_label: Label = null
var _rules_label: Label = null
var _timetable_label: Label = null
var _templates_label: Label = null
var _fixed_option: CheckButton = null
var _class_option: OptionButton = null
var _squad_label: Label = null
var _defaults_label: Label = null
var _hint_label: Label = null
var _phase_label: Label = null
var _result_label: Label = null
var _time_label: Label = null
var _enemy_label: Label = null
var _wave_label: Label = null
var _players_label: Label = null
var _diagnostics_label: Label = null
var _buffer_label: Label = null
var _log_label: RichTextLabel = null
var _log_heading: Label = null
var _log_toggle_button: Button = null

var _start_button: Button = null
var _pause_button: Button = null
var _step_button: Button = null
var _reset_button: Button = null
var _retry_button: Button = null
var _back_button: Button = null
var _editor_button: Button = null
var _debug_check: CheckButton = null
var _seed_edit: LineEdit = null
var _new_seed_button: Button = null
var _open_level_button: Button = null
var _load_roster_button: Button = null
var _save_roster_button: Button = null
var _sample_roster_button: Button = null
var _intel_button: Button = null

var _level_file_dialog: FileDialog = null
var _roster_open_dialog: FileDialog = null
var _roster_save_dialog: FileDialog = null
var _back_confirm_dialog: ConfirmationDialog = null
var _error_dialog: AcceptDialog = null
var _level_dialog_generation := -1
var _roster_open_generation := -1
var _roster_save_generation := -1


# --------------------------------------------------------------------------
# 生命周期
# --------------------------------------------------------------------------

func _enter_tree() -> void:
	preload("res://tools/battle_lab/pve_v2/tool_theme.gd").apply(self)


func _ready() -> void:
	get_window().title = WINDOW_TITLE
	if get_parent() == get_tree().root:
		_back_available = false
		get_window().min_size = Vector2i(1280, 850)
	_load_classes()
	_build_ui()
	var perf_layer := CanvasLayer.new()
	perf_layer.layer = 90
	add_child(perf_layer)
	perf_layer.add_child(_perf)
	_ui_ready = true
	if _level.is_empty():
		var draft := _take_stashed_draft()
		if not draft.is_empty():
			_level = Level.normalize(draft["level"])
			_reset_for_level_change()
			_placements = (draft["placements"] as Array).duplicate(true)
			_seed_value = int(draft["seed"])
			_battle_seed = _seed_value
			_append_log("已从编辑器往返恢复未保存阵容：玩家 %d 名。" % _placements.size())
		else:
			_level = Level.default_level()
			_reset_for_level_change()
			_append_log("已载入默认关卡：%s。" % _level_title())
	elif not _state_ready:
		_reset_for_level_change()
	_sync_ui_from_state()
	_append_log("PvE v2 测试器就绪（固定 1x，后台有限缓冲）。")
	_set_hint("准备阶段：左侧选职业 → 点击玩家格布阵；拖动换位，右键移除。")


func _exit_tree() -> void:
	_close_session()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_perf.visible = not _perf.visible
		if _perf.visible:
			_perf.reset_samples()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _phase == PHASE_RUNNING or _phase == PHASE_PAUSED:
		if _phase == PHASE_RUNNING and _session != null:
			var measured := _perf.visible
			var t0 := Time.get_ticks_usec() if measured else 0
			var raw_events = _session.advance(delta)
			var t1 := Time.get_ticks_usec() if measured else 0
			if raw_events is Array:
				_consume_events(raw_events)
			if measured:
				var t2 := Time.get_ticks_usec()
				var frame := _session_snapshot()
				var t3 := Time.get_ticks_usec()
				if not frame.is_empty():
					_apply_snapshot(frame)
				_perf.record(t1-t0, t3-t2, t2-t1, Time.get_ticks_usec()-t3, _session, _session_status()=="finished")
			else:
				_refresh_from_session()
			if _check_session_error():
				return
			if _phase != PHASE_FINISHED and _session_status() == "finished":
				_enter_finished()
		_update_labels()
		_update_controls()
		return
	_update_buffer_ui()


func _load_classes() -> void:
	var raw = Level.default_definitions()
	if raw is Dictionary and not (raw as Dictionary).is_empty():
		_classes = (raw as Dictionary).duplicate(true)
	else:
		_classes = {}
	if _classes.is_empty():
		for class_id in CLASS_ORDER:
			_classes[class_id] = {}


func _ensure_classes() -> void:
	if _classes.is_empty():
		_load_classes()


# --------------------------------------------------------------------------
# 公开 API（API.md §5）
# --------------------------------------------------------------------------

func set_level(level: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器再修改关卡。")
		return errors
	if _is_locked():
		errors.append(LOCK_MESSAGE)
		return errors
	var validation := Level.validate(level)
	if not validation.is_empty():
		return validation
	_level = Level.normalize(level)
	_reset_for_level_change()
	_sync_ui_from_state()
	_append_log("已载入关卡：%s。" % _level_title())
	_set_hint("准备阶段：先选职业，再点击玩家格布阵（人数上限 %d）。" % _max_units)
	return errors


func get_level() -> Dictionary:
	return _level.duplicate(true)


func load_level_path(path: String) -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器再加载关卡。")
		return errors
	if _is_locked():
		errors.append(LOCK_MESSAGE)
		return errors
	if path.strip_edges().is_empty():
		errors.append("关卡文件路径不能为空。")
		return errors
	var result: Dictionary = Level.load_level(path)
	for raw in result.get("errors", []):
		errors.append(String(raw))
	if not errors.is_empty():
		return errors
	var raw_level = result.get("level", null)
	if typeof(raw_level) != TYPE_DICTIONARY or (raw_level as Dictionary).is_empty():
		errors.append("关卡文件 %s 没有可用的关卡数据。" % path)
		return errors
	var applied := set_level(raw_level)
	if not applied.is_empty():
		return applied
	_append_log("关卡文件已加载：%s。" % path)
	return errors


func load_roster_path(path: String) -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器再加载阵容。")
		return errors
	if _is_locked():
		errors.append(LOCK_MESSAGE)
		return errors
	if _level.is_empty():
		errors.append("尚未加载关卡，无法加载阵容。")
		return errors
	if path.strip_edges().is_empty():
		errors.append("阵容文件路径不能为空。")
		return errors
	var result: Dictionary = Level.load_roster(path, _level)
	for raw in result.get("errors", []):
		errors.append(String(raw))
	if not errors.is_empty():
		return errors
	var raw_placements = result.get("placements", [])
	if typeof(raw_placements) != TYPE_ARRAY:
		errors.append("阵容文件 %s 的解析结果异常（placements 不是数组）。" % path)
		return errors
	var loaded: Array = (raw_placements as Array).duplicate(true)
	if loaded.is_empty():
		errors.append("阵容文件 %s 里没有有效的玩家单位。" % path)
		return errors
	_placements = loaded
	_clear_selection()
	_after_placements_changed()
	_append_log("阵容文件已加载：%s（玩家 %d 名）。" % [path, _placements.size()])
	_set_hint("已加载阵容 %d 名玩家（文件：%s）。" % [_placements.size(), path])
	return errors


func save_roster_path(path: String) -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器再保存阵容。")
		return errors
	if _is_locked():
		errors.append(LOCK_MESSAGE)
		return errors
	if _level.is_empty():
		errors.append("尚未加载关卡，无法保存阵容。")
		return errors
	if path.strip_edges().is_empty():
		errors.append("阵容保存路径不能为空。")
		return errors
	if _placements.is_empty():
		errors.append("阵容为空：至少需要一名玩家单位才能保存。")
		return errors
	var raw_errors := Level.save_roster(path, _level, _placements)
	for raw in raw_errors:
		errors.append(String(raw))
	if not errors.is_empty():
		return errors
	_append_log("阵容已保存：%s（玩家 %d 名）。" % [path, _placements.size()])
	_set_hint("阵容已保存到 %s。" % path)
	return errors


func set_back_available(available: bool) -> void:
	_back_available = available
	if _back_button != null:
		_back_button.visible = available
		_back_button.disabled = not available


func set_draft_mode(value: bool) -> void:
	_draft_mode = value
	if value:
		_set_hint("草稿测试模式：可直接开始，不要求先保存关卡。")


func get_draft_mode() -> bool:
	return _draft_mode


func current_phase() -> String:
	return _phase


func current_placements() -> Array:
	return _placements.duplicate(true)


func current_snapshot() -> Dictionary:
	return _status_snapshot().duplicate(true)


func current_seed() -> int:
	return _seed_value


func is_result_visible() -> bool:
	return _result_visible


func start_battle() -> Array[String]:
	if _intel_preview_open:
		var preview_errors: Array[String] = ["情报预览已打开：请先返回测试器。"]
		return preview_errors
	var errors: Array[String] = []
	if not _validate_start(errors):
		return errors
	var script := _load_session_script()
	if script == null:
		errors.append("开始失败：缺少后台会话 %s（文件尚未交付或解析失败）。" % SESSION_PATH)
		_fail_start(errors)
		return errors
	var setup := Level.engine_setup(_level, _placements)
	for raw in setup.get("errors", []):
		errors.append(String(raw))
	if not errors.is_empty():
		_fail_start(errors)
		return errors
	var instance = script.new()
	if instance == null or not instance.has_method("begin"):
		errors.append("开始失败：v2_session.gd 缺少 begin()，未进入战斗。")
		_fail_start(errors)
		return errors
	var raw_result = instance.begin(
		setup,
		{"random_seed": _seed_value},
		{"prefill_ticks": BUFFER_PREFILL_TICKS, "capacity_ticks": BUFFER_CAPACITY_TICKS}
	)
	if raw_result is Array:
		for raw in raw_result:
			errors.append(String(raw))
	if not errors.is_empty():
		if instance.has_method("close"):
			instance.close()
		_fail_start(errors)
		return errors
	_close_session()
	_session = instance
	_perf.reset_samples()
	_phase = PHASE_RUNNING
	_battle_seed = _seed_value
	_has_battle = true
	_prebattle_placements = _placements.duplicate(true)
	_last_snapshot = {}
	_final_snapshot = {}
	_result_visible = false
	_session_errors.clear()
	_lock_generation += 1
	_clear_selection()
	if _board != null:
		_board.clear_effects()
		_board.self_modulate = Color.WHITE
		_board.set_battle_snapshot({})
	_clear_log()
	_append_log("开始：%s，玩家 %d 名，人数上限 %d，种子 %d。" % [
		_level_title(), _placements.size(), _max_units, _seed_value,
	])
	_append_log("固定 1x 后台有限缓冲（预填 %d / 容量 %d）；总时限 %.2f 秒（各波有效战斗时间之和）。" % [
		BUFFER_PREFILL_TICKS, BUFFER_CAPACITY_TICKS, _timeout_value(),
	])
	_refresh_from_session()
	if _session_status() == "finished":
		_enter_finished()
	else:
		_set_hint("战斗进行中（固定 1x）：暂停 / 单步 / 重置可用；关卡、阵容与种子已锁定。")
	_update_labels()
	_update_controls()
	return errors


## 兼容旧调用方（无导航预热，等价 start_battle）。
func start_battle_async() -> void:
	start_battle()


func close() -> void:
	_close_session()


func request_back() -> void:
	if _intel_preview_open:
		_close_intel_preview()
		return
	if _is_locked():
		_ensure_back_confirm_dialog()
		_back_confirm_dialog.popup_centered()
		return
	_emit_back_requested()


# --------------------------------------------------------------------------
# 关卡拉 / 阵容辅助
# --------------------------------------------------------------------------

func place_unit(class_id: String, cell: Vector2i) -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器。")
		return errors
	if _phase != PHASE_PREP:
		errors.append("只有准备阶段可以布阵。")
		return errors
	var message := _try_place(cell, class_id)
	if not message.is_empty():
		errors.append(message)
		return errors
	_after_placements_changed()
	return errors


func _is_locked() -> bool:
	return _phase == PHASE_RUNNING or _phase == PHASE_PAUSED


func _timeout_value() -> float:
	var rules := _as_dictionary(_level.get("rules", null))
	return float(rules.get("timeout", Level.DEFAULT_TIMEOUT))


func _reset_for_level_change() -> void:
	_state_ready = true
	_log_expanded = false
	_log_dirty = true
	_placements = []
	_prebattle_placements = []
	_selected_unit_id = ""
	_close_session()
	_phase = PHASE_PREP
	_last_snapshot = {}
	_final_snapshot = {}
	_result_visible = false
	_session_errors.clear()
	_unit_serial = 0
	_has_battle = false
	_lock_generation += 1
	var rules := _as_dictionary(_level.get("rules", null))
	var deployment_count := Level.deployment_cells(_level).size()
	_max_units = maxi(1, mini(int(rules.get("max_units", 4)), maxi(deployment_count, 1)))
	_seed_value = int(rules.get("default_seed", 0))
	_battle_seed = _seed_value
	_log_lines.clear()
	if _board != null:
		_board.self_modulate = Color.WHITE
		_board.set_battle_snapshot({})
		_board.clear_effects()


func _validate_start(errors: Array[String]) -> bool:
	if _log_expanded:
		errors.append("请先收起完整日志，再开始战斗。")
		_set_hint(errors[0])
		return false
	if _is_locked():
		errors.append(LOCK_MESSAGE)
		return false
	if _level.is_empty():
		errors.append("没有关卡文档，无法开始。")
		_set_hint(errors[0])
		_append_log("开始被阻止：" + errors[0])
		return false
	if _placements.is_empty():
		errors.append("开始失败：请先部署至少一名玩家单位（当前阵容为空）。")
		_set_hint(errors[0])
		_append_log("开始被阻止：" + errors[0])
		return false
	if _placements.size() > _max_units:
		errors.append("开始失败：玩家 %d 名超过人数上限 %d，请右键移除多余单位。" % [_placements.size(), _max_units])
		_set_hint(errors[0])
		_append_log("开始被阻止：" + errors[0])
		return false
	if not _commit_seed_text(_seed_edit.text if _seed_edit != null else str(_seed_value)):
		errors.append("种子无效：%d。" % _seed_value)
		return false
	return true


func _fail_start(errors: Array[String]) -> void:
	for message in errors:
		_append_log("开始失败：" + message)
	if not errors.is_empty():
		_set_hint(errors[0])
	_phase = PHASE_PREP
	_update_controls()


# --------------------------------------------------------------------------
# 会话 / 快照 / 事件
# --------------------------------------------------------------------------

func _load_session_script() -> Script:
	if not ResourceLoader.exists(SESSION_PATH):
		return null
	var loaded = load(SESSION_PATH)
	if loaded is Script:
		return loaded
	return null


func _close_session() -> void:
	if _session == null:
		return
	if _session.has_method("close"):
		_session.close()
	_session = null
	_last_snapshot = {}


func _session_status() -> String:
	if _session == null:
		return "idle"
	if _session.has_method("get_status"):
		return String(_session.get_status())
	return "idle"


func _session_snapshot() -> Dictionary:
	if _session == null or not _session.has_method("snapshot"):
		return {}
	var raw = _session.playback_snapshot() if _session.has_method("playback_snapshot") else _session.snapshot()
	if raw is Dictionary:
		return raw
	return {}


func _session_result() -> String:
	if _session != null and _session.has_method("get_result"):
		return String(_session.get_result())
	var snapshot := _status_snapshot()
	return String(snapshot.get("result", ""))


func _session_diagnostics() -> Dictionary:
	if _session != null and _session.has_method("diagnostics"):
		var raw = _session.diagnostics()
		if raw is Dictionary:
			return raw
	return {}


func _refresh_from_session() -> void:
	var snapshot := _session_snapshot()
	if not snapshot.is_empty():
		_apply_snapshot(snapshot)


func _apply_snapshot(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot
	if _board != null:
		# 会话的 fade 表示遮蔽程度：0 可见，1 完全淡出。
		# 仅棋盘淡入淡出，右侧状态和暂停/重置按钮始终可见。
		var fade := clampf(float(snapshot.get("fade", 0.0)), 0.0, 1.0)
		_board.self_modulate = Color(1.0, 1.0, 1.0, 1.0 - fade)
		_board.set_playback_view(snapshot)


func _consume_events(events: Array) -> void:
	var batch := false
	if not events.is_empty():
		batch = true
	_log_batching = batch
	for event in events:
		if event is Dictionary:
			_handle_event(event)
	_log_batching = false
	if batch:
		_render_log()


func _check_session_error() -> bool:
	if _session == null:
		return false
	var diagnostics := _session_diagnostics()
	var messages: Array = []
	var raw_error = diagnostics.get("error", null)
	if raw_error != null and not String(raw_error).is_empty():
		messages.append(String(raw_error))
	var raw_errors = diagnostics.get("errors", null)
	if raw_errors is Array:
		for raw in raw_errors:
			messages.append(String(raw))
	if messages.is_empty():
		return false
	for message in messages:
		_append_log("会话错误：" + message)
		_session_errors.append(message)
	_set_hint("战斗中止：后台会话错误（详见日志）。")
	_phase = PHASE_PREP
	_last_snapshot = {}
	_close_session()
	_update_labels()
	_update_controls()
	return true


func _enter_finished() -> void:
	if _phase == PHASE_FINISHED:
		return
	_phase = PHASE_FINISHED
	var snapshot := _session_snapshot()
	if snapshot.is_empty():
		snapshot = _last_snapshot
	if not snapshot.is_empty():
		_final_snapshot = snapshot.duplicate(true)
	_result_visible = true
	_clear_selection()
	var result := _session_result()
	if result.is_empty():
		result = String(_final_snapshot.get("result", ""))
	var reason := String(_final_snapshot.get("reason", ""))
	_append_log("结果：%s（%s），总用时 %.2f 秒。" % [
		_result_text(result), _reason_text(reason), float(_final_snapshot.get("total_time", 0.0)),
	])
	_set_hint("结果：%s。点重置回到准备阶段，或点重试用同一种子与阵容复现。" % _result_text(result))
	_update_labels()
	_update_controls()


# --------------------------------------------------------------------------
# 按钮
# --------------------------------------------------------------------------

func _on_start_pressed() -> void:
	if _is_locked():
		_set_hint("战斗已开始：请用暂停 / 单步 / 重置。")
		return
	start_battle()


func _on_pause_pressed() -> void:
	if _log_expanded:
		return
	if _phase == PHASE_RUNNING:
		if _session != null and _session.has_method("set_paused"):
			_session.set_paused(true)
		_phase = PHASE_PAUSED
		_set_hint("已暂停：点「单步」推进1/60秒，或点「继续」。")
	elif _phase == PHASE_PAUSED:
		if _session != null and _session.has_method("set_paused"):
			_session.set_paused(false)
		_phase = PHASE_RUNNING
		_set_hint("继续战斗（固定 1x，后台有限缓冲）。")
	else:
		return
	_update_labels()
	_update_controls()


func _on_step_pressed() -> void:
	if _log_expanded or _phase != PHASE_PAUSED or _session == null:
		return
	var payload: Dictionary = {}
	if _session.has_method("single_step"):
		var raw = _session.single_step()
		if raw is Dictionary:
			payload = raw
	var snapshot = payload.get("snapshot", null)
	if snapshot is Dictionary and not (snapshot as Dictionary).is_empty():
		_apply_snapshot(snapshot)
	var events = payload.get("events", null)
	if events is Array:
		_consume_events(events)
	if payload.is_empty():
		_refresh_from_session()
	if _session_status() == "finished":
		_enter_finished()
	else:
		_update_labels()
		_update_controls()


func _on_reset_pressed() -> void:
	_log_expanded = false
	_close_session()
	_phase = PHASE_PREP
	_last_snapshot = {}
	_final_snapshot = {}
	_result_visible = false
	_session_errors.clear()
	if not _prebattle_placements.is_empty():
		_placements = _prebattle_placements.duplicate(true)
	if _has_battle:
		_seed_value = _battle_seed
	_selected_unit_id = ""
	_lock_generation += 1
	if _board != null:
		_board.self_modulate = Color.WHITE
		_board.set_battle_snapshot({})
		_board.clear_effects()
		_board.set_selected_unit("")
		_board.set_selected_cell(Vector2i(-1, -1))
	_refresh_board()
	_apply_seed_to_edit()
	_clear_log()
	_append_log("已重置：回到准备阶段，恢复开战前阵容（玩家 %d 名）与种子 %d。" % [_placements.size(), _seed_value])
	_update_labels()
	_update_controls()
	_set_hint("准备阶段：可继续调整阵容；再点开始会用同一种子复现同一局。")


func _on_retry_pressed() -> void:
	if _log_expanded:
		return
	if _is_locked():
		_set_hint(LOCK_MESSAGE)
		return
	_on_reset_pressed()
	start_battle()


func _on_back_pressed() -> void:
	if _intel_preview_open:
		_close_intel_preview()
		return
	request_back()


func _on_back_confirmed() -> void:
	_close_session()
	_phase = PHASE_PREP
	_result_visible = false
	_append_log("已放弃当前对局并返回（未写入任何存档）。")
	_update_controls()
	_emit_back_requested()


func _emit_back_requested() -> void:
	back_requested.emit()


func _on_editor_pressed() -> void:
	if _is_locked():
		_set_hint("战斗进行中：请先重置再打开编辑器。")
		return
	if not _host_is_scene_host():
		_set_hint("嵌入式模式：请从战斗台菜单打开 PvE v2 编辑器；当前阵容会保留。")
		return
	if not ResourceLoader.exists(EDITOR_SCENE):
		_show_errors(["缺少编辑器场景 %s。" % EDITOR_SCENE])
		return
	stash_draft()
	get_tree().change_scene_to_file(EDITOR_SCENE)


func _on_log_toggle_pressed() -> void:
	_log_expanded = not _log_expanded
	if _log_expanded and _phase == PHASE_RUNNING:
		if _session != null and _session.has_method("set_paused"):
			_session.set_paused(true)
		_phase = PHASE_PAUSED
	_log_dirty = true
	_render_log()
	_update_labels()
	_update_controls()
	if _log_expanded:
		_set_hint("完整日志已展开；战斗保持暂停。请收起日志后手动点「继续」。" if _phase == PHASE_PAUSED else "完整日志已展开；请先收起日志再开始或重试。")
	else:
		_set_hint("已收起日志，战斗仍暂停；请手动点「继续」。" if _phase == PHASE_PAUSED else "已收起日志，实时显示最近10条。")


func _on_class_selected(index: int) -> void:
	if index < 0 or index >= _class_option.item_count:
		return
	var class_id := String(_class_option.get_item_metadata(index))
	_set_hint("当前职业：%s。点击玩家格放置。" % _class_text(class_id))


func _on_debug_toggled(pressed: bool) -> void:
	_debug_enabled = pressed
	if _board != null:
		_board.set_debug_enabled(pressed)


# --------------------------------------------------------------------------
# 种子
# --------------------------------------------------------------------------

func _apply_seed_to_edit() -> void:
	if _seed_edit != null and _seed_edit.text != str(_seed_value):
		_seed_edit.text = str(_seed_value)


func _commit_seed_text(raw_text: String) -> bool:
	var text := raw_text.strip_edges()
	if text.is_empty():
		text = "0"
	if not text.is_valid_int():
		_apply_seed_to_edit()
		_set_hint("种子必须是整数（当前 %d）。" % _seed_value)
		return false
	var value := text.to_int()
	var normalized := text.trim_prefix("+")
	var negative := normalized.begins_with("-")
	normalized = normalized.trim_prefix("-").lstrip("0")
	if normalized.is_empty():
		normalized = "0"
	if negative and normalized != "0":
		normalized = "-" + normalized
	if str(value) != normalized:
		_apply_seed_to_edit()
		_set_hint("种子超出 64 位整数范围（当前 %d）。" % _seed_value)
		return false
	if absf(float(value)) > MAX_SAFE_SEED:
		_apply_seed_to_edit()
		_set_hint("种子绝对值不能超过 9007199254740991（当前 %d）。" % _seed_value)
		return false
	_seed_value = value
	_apply_seed_to_edit()
	return true


func _on_seed_submitted(text: String) -> void:
	if _commit_seed_text(text):
		_append_log("种子已设为 %d（准备阶段结束后锁定）。" % _seed_value)


func _on_seed_focus_exited() -> void:
	if _seed_edit != null:
		_commit_seed_text(_seed_edit.text)


func _on_new_seed_pressed() -> void:
	if _phase != PHASE_PREP:
		return
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	_seed_value = rng.randi_range(0, 2147483647)
	_apply_seed_to_edit()
	_append_log("已换新种子 %d（仅准备阶段）。" % _seed_value)
	_set_hint("新种子 %d：相同种子 + 相同阵容可复现同一局。" % _seed_value)


# --------------------------------------------------------------------------
# 布阵
# --------------------------------------------------------------------------

func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if _phase != PHASE_PREP:
		_set_hint("只有准备阶段可以布阵（当前：%s）。" % String(_phase_display()["text"]))
		return
	if button == MOUSE_BUTTON_RIGHT:
		_remove_at(cell)
		return
	var occupant := _unit_at_cell(cell)
	if not occupant.is_empty():
		_select_unit(String(occupant.get("id", "")), cell)
		return
	var class_id := String(_class_option.get_selected_metadata())
	var message := _try_place(cell, class_id)
	if not message.is_empty():
		_set_hint(message)
		_append_log("布阵被阻止：" + message)
		return
	_after_placements_changed()
	_set_hint("已在 (%d,%d) 部署%s（玩家 %d/%d）。" % [
		cell.x, cell.y, _class_text(class_id), _placements.size(), _max_units,
	])


func _on_unit_dragged(unit_id: String, cell: Vector2i) -> void:
	if _phase != PHASE_PREP:
		_set_hint("只有准备阶段可以移动单位。")
		return
	var placement := _placement_by_id(unit_id)
	if placement.is_empty():
		return
	if not _cell_in_map(cell):
		_set_hint("目标格在地图外。")
		return
	var site_error := _placement_site_error(cell)
	if not site_error.is_empty():
		_set_hint(site_error)
		return
	if _permission_at(cell) != 1:
		_set_hint("(%d,%d) 不是合法的玩家部署格。" % [cell.x, cell.y])
		return
	var occupant := _unit_at_cell(cell)
	if not occupant.is_empty() and String(occupant.get("id", "")) != unit_id:
		_set_hint("(%d,%d) 已有玩家单位：一格最多一名。" % [cell.x, cell.y])
		return
	placement["position"] = Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	_select_unit(unit_id, cell)
	_after_placements_changed()
	_set_hint("玩家 %s 已移动到 (%d,%d)。" % [unit_id, cell.x, cell.y])


func _try_place(cell: Vector2i, class_id: String) -> String:
	_ensure_classes()
	if not _cell_in_map(cell):
		return "目标格在地图外。"
	var site_error := _placement_site_error(cell)
	if not site_error.is_empty():
		return site_error
	if _permission_at(cell) != 1:
		return "(%d,%d) 不是合法的玩家部署格。" % [cell.x, cell.y]
	if not _unit_at_cell(cell).is_empty():
		return "(%d,%d) 已有玩家单位：一格最多一名。" % [cell.x, cell.y]
	if _placements.size() >= _max_units:
		return "已到人数上限 %d：请先右键移除多余单位（不会自动删人）。" % _max_units
	if not _classes.has(class_id):
		return "未知职业：%s。" % class_id
	var placement := {
		"id": _next_unit_id(),
		"team": "red",
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
	}
	_placements.append(placement)
	_selected_unit_id = String(placement["id"])
	return ""


func _remove_at(cell: Vector2i) -> void:
	var occupant := _unit_at_cell(cell)
	if occupant.is_empty():
		_set_hint("(%d,%d) 没有玩家单位可移除。" % [cell.x, cell.y])
		return
	var removed_id := String(occupant.get("id", ""))
	var kept: Array = []
	for placement in _placements:
		if placement is Dictionary and String((placement as Dictionary).get("id", "")) == removed_id:
			continue
		kept.append(placement)
	_placements = kept
	if _selected_unit_id == removed_id:
		_selected_unit_id = ""
	_after_placements_changed()
	_set_hint("已移除玩家 %s（(%d,%d)）。" % [removed_id, cell.x, cell.y])


func _on_sample_roster_pressed() -> void:
	if _phase != PHASE_PREP:
		_set_hint("只有准备阶段可以快速布阵。")
		return
	var cells := _legal_player_cells()
	if cells.is_empty():
		_set_hint("关卡没有合法的玩家部署格，无法快速布阵。")
		return
	var class_ids := _class_ids()
	if class_ids.is_empty():
		_set_hint("没有可用的玩家职业定义。")
		return
	var count: int = mini(mini(_max_units, cells.size()), MAX_SAMPLE_SQUAD)
	var picked := _spread_cells(cells, count)
	_placements = []
	_unit_serial = 0
	for index in range(picked.size()):
		var cell: Vector2i = picked[index]
		_placements.append({
			"id": _next_unit_id(),
			"team": "red",
			"class_id": String(class_ids[index % class_ids.size()]),
			"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
		})
	_clear_selection()
	_after_placements_changed()
	_append_log("已快速部署 %d 名玩家，可继续调整。" % _placements.size())
	_set_hint("已快速布阵：%d 名玩家（上限 %d）。" % [_placements.size(), _max_units])


func _after_placements_changed() -> void:
	_refresh_board()
	_update_labels()
	_update_controls()


func _refresh_board() -> void:
	if _board == null:
		return
	_board.set_placements(_placements)
	_board.set_selected_unit(_selected_unit_id)


func _clear_selection() -> void:
	_selected_unit_id = ""
	if _board != null:
		_board.set_selected_unit("")
		_board.set_selected_cell(Vector2i(-1, -1))


func _select_unit(unit_id: String, cell: Vector2i) -> void:
	_selected_unit_id = unit_id
	if _board != null:
		_board.set_selected_unit(unit_id)
		_board.set_selected_cell(cell)
	_update_controls()
	_set_hint("已选中玩家 %s（%s），可拖动到其他合法空格，右键移除。" % [
		unit_id, _class_text(String(_placement_by_id(unit_id).get("class_id", ""))),
	])


func _on_fixed_toggled(enabled: bool) -> void:
	var unit := _placement_by_id(_selected_unit_id)
	if _phase != PHASE_PREP or _intel_preview_open or not FIXED_POINT_CLASSES.has(unit.get("class_id", "")):
		return
	if enabled:
		unit["fixed"] = true
	else:
		unit.erase("fixed")
	_after_placements_changed()
	_set_hint("玩家 %s %s。" % [_selected_unit_id, "开战后原地待命" if enabled else "开战后可移动"])


func _next_unit_id() -> String:
	var candidate := ""
	while candidate.is_empty() or not _placement_by_id(candidate).is_empty():
		_unit_serial += 1
		candidate = "p%d" % _unit_serial
	return candidate


func _placement_by_id(unit_id: String) -> Dictionary:
	for placement in _placements:
		if not (placement is Dictionary):
			continue
		var item: Dictionary = placement
		if String(item.get("id", "")) == unit_id:
			return item
	return {}


func _unit_at_cell(cell: Vector2i) -> Dictionary:
	var fallback: Dictionary = {}
	for placement in _placements:
		if not (placement is Dictionary):
			continue
		var item: Dictionary = placement
		if _cell_of_position(item) != cell:
			continue
		if String(item.get("id", "")) == _selected_unit_id:
			return item
		if fallback.is_empty():
			fallback = item
	return fallback


func _cell_of_position(placement: Dictionary) -> Vector2i:
	var value = placement.get("position", Vector2.ZERO)
	var world_position := Vector2.ZERO
	if value is Vector2:
		world_position = value
	elif value is Vector2i:
		world_position = Vector2(value)
	return Vector2i(int(floor(world_position.x)), int(floor(world_position.y)))


func _map_data() -> Dictionary:
	return Level.map_for(_level)


func _cell_in_map(cell: Vector2i) -> bool:
	var map_data := _map_data()
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func _terrain_rows() -> Array:
	var map_data := _map_data()
	var raw_rows = map_data.get("terrain", [])
	var output: Array = []
	if raw_rows is Array:
		for raw in raw_rows:
			output.append(String(raw))
	return output


func _terrain_at(cell: Vector2i) -> String:
	if not _cell_in_map(cell):
		return TERRAIN_WALL
	var rows := _terrain_rows()
	if rows.is_empty():
		return TERRAIN_GROUND
	if cell.y >= rows.size():
		return TERRAIN_WALL
	var line := String(rows[cell.y])
	if cell.x >= line.length():
		return TERRAIN_WALL
	return line[cell.x]


func _placement_site_error(cell: Vector2i) -> String:
	var kind := _terrain_at(cell)
	if kind == TERRAIN_WALL:
		return "(%d,%d) 是障碍格（#）：障碍不可部署、不可生成、不可通行。" % [cell.x, cell.y]
	return ""


func _permission_at(cell: Vector2i) -> int:
	if not _cell_in_map(cell):
		return 0
	var map_data := _map_data()
	var rows = map_data.get("deployment", [])
	if not (rows is Array):
		return 0
	var deployment: Array = rows
	if cell.y >= deployment.size():
		return 0
	var line := String(deployment[cell.y])
	if cell.x >= line.length():
		return 0
	return 1 if line[cell.x] == "1" else 0


func _legal_player_cells() -> Array:
	var cells: Array = []
	for cell in Level.deployment_cells(_level):
		var coord: Vector2i = cell
		var kind := _terrain_at(coord)
		if kind == TERRAIN_WALL:
			continue
		cells.append(coord)
	return cells


func _spread_cells(cells: Array, count: int) -> Array:
	if cells.is_empty() or count <= 0:
		return []
	var map_data := _map_data()
	var map_height := int(map_data.get("height", 0))
	var home := Vector2(-1.0, float(map_height) * 0.5 - 0.5)
	var picked: Array = []
	var seed_cell: Vector2i = cells[0]
	var best_distance := INF
	for cell in cells:
		var coord: Vector2i = cell
		var distance := home.distance_to(Vector2(coord) + Vector2(0.5, 0.5))
		if distance < best_distance:
			best_distance = distance
			seed_cell = coord
	picked.append(seed_cell)
	while picked.size() < count:
		var next_cell := Vector2i(-1, -1)
		var next_distance := -1.0
		for cell in cells:
			var coord: Vector2i = cell
			if picked.has(coord):
				continue
			var nearest := INF
			for chosen in picked:
				var chosen_cell: Vector2i = chosen
				var distance := Vector2(coord).distance_to(Vector2(chosen_cell))
				if distance < nearest:
					nearest = distance
			if nearest > next_distance:
				next_distance = nearest
				next_cell = coord
		if next_cell.x < 0:
			break
		picked.append(next_cell)
	return picked


# --------------------------------------------------------------------------
# 文件对话框
# --------------------------------------------------------------------------

func _on_open_level_pressed() -> void:
	if _is_locked():
		_set_hint(LOCK_MESSAGE)
		return
	_ensure_level_dialog()
	_level_dialog_generation += 1
	_level_file_dialog.popup_centered_ratio(0.7)


func _on_load_roster_pressed() -> void:
	if _phase != PHASE_PREP:
		_set_hint("只有准备阶段可以加载阵容。")
		return
	_ensure_roster_open_dialog()
	_roster_open_generation += 1
	_roster_open_dialog.popup_centered_ratio(0.7)


func _on_save_roster_pressed() -> void:
	if _is_locked():
		_set_hint(LOCK_MESSAGE)
		return
	_ensure_roster_save_dialog()
	_roster_save_generation += 1
	_roster_save_dialog.popup_centered_ratio(0.7)


func _ensure_level_dialog() -> void:
	if _level_file_dialog != null:
		return
	_level_file_dialog = FileDialog.new()
	_level_file_dialog.name = "LevelFileDialog"
	_level_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_level_file_dialog.access = FileDialog.ACCESS_RESOURCES
	_level_file_dialog.filters = PackedStringArray(["*.json ; JSON 关卡"])
	_level_file_dialog.current_dir = _default_dialog_dir("res://tools/battle_lab/pve_v2/data/levels")
	_level_file_dialog.file_selected.connect(_on_level_file_selected)
	add_child(_level_file_dialog)


func _ensure_roster_open_dialog() -> void:
	if _roster_open_dialog != null:
		return
	_roster_open_dialog = FileDialog.new()
	_roster_open_dialog.name = "RosterOpenDialog"
	_roster_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_roster_open_dialog.access = FileDialog.ACCESS_RESOURCES
	_roster_open_dialog.filters = PackedStringArray(["*.json ; JSON 阵容"])
	_roster_open_dialog.current_dir = _default_dialog_dir("res://tools/battle_lab/pve_v2/data/rosters")
	_roster_open_dialog.file_selected.connect(_on_roster_open_selected)
	add_child(_roster_open_dialog)


func _ensure_roster_save_dialog() -> void:
	if _roster_save_dialog != null:
		return
	_roster_save_dialog = FileDialog.new()
	_roster_save_dialog.name = "RosterSaveDialog"
	_roster_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_roster_save_dialog.access = FileDialog.ACCESS_RESOURCES
	_roster_save_dialog.filters = PackedStringArray(["*.json ; JSON 阵容"])
	_roster_save_dialog.current_dir = _default_dialog_dir("res://tools/battle_lab/pve_v2/data/rosters")
	_roster_save_dialog.current_file = "roster_v2.json"
	_roster_save_dialog.file_selected.connect(_on_roster_save_selected)
	add_child(_roster_save_dialog)


func _ensure_back_confirm_dialog() -> void:
	if _back_confirm_dialog != null:
		return
	_back_confirm_dialog = ConfirmationDialog.new()
	_back_confirm_dialog.name = "BackConfirmDialog"
	_back_confirm_dialog.title = "放弃当前对局？"
	_back_confirm_dialog.dialog_text = "战斗进行中或已暂停：返回会丢弃当前对局（不会写入存档）。确定返回？"
	_back_confirm_dialog.confirmed.connect(_on_back_confirmed)
	add_child(_back_confirm_dialog)


func _default_dialog_dir(res_relative: String) -> String:
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(res_relative)):
		return res_relative
	return "res://"


func _on_level_file_selected(path: String) -> void:
	var errors := load_level_path(path)
	if not errors.is_empty():
		_show_errors(errors)
		_set_hint("加载关卡失败：" + String(errors[0]))
	else:
		_set_hint("关卡已加载：%s。" % _level_title())


func _on_roster_open_selected(path: String) -> void:
	var errors := load_roster_path(path)
	if not errors.is_empty():
		_show_errors(errors)
	else:
		_set_hint("阵容已加载：%d 名玩家。" % _placements.size())


func _on_roster_save_selected(path: String) -> void:
	var errors := save_roster_path(path)
	if not errors.is_empty():
		_show_errors(errors)


func _show_errors(errors: Array) -> void:
	if errors.is_empty():
		return
	if _error_dialog == null:
		_error_dialog = AcceptDialog.new()
		_error_dialog.name = "ErrorDialog"
		_error_dialog.title = "操作失败"
		add_child(_error_dialog)
	var lines: Array[String] = []
	for raw in errors:
		lines.append(String(raw))
	_error_dialog.dialog_text = "\n".join(lines)
	_error_dialog.popup_centered()


# --------------------------------------------------------------------------
# 情报预览覆盖层
# --------------------------------------------------------------------------

func can_preview_intel() -> bool:
	if _intel_preview_open or _phase != PHASE_PREP or _level.is_empty():
		return false
	return _load_preview_script() != null


func open_intel_preview() -> Array[String]:
	var errors: Array[String] = []
	if _intel_preview_open:
		errors.append("情报预览已打开：请先返回测试器。")
		return errors
	if _phase != PHASE_PREP:
		errors.append(PREVIEW_LOCK_MESSAGE)
		return errors
	if _level.is_empty():
		errors.append("尚未加载关卡，无法打开情报预览。")
		return errors
	if not is_inside_tree():
		errors.append("测试器尚未加入场景树，无法打开情报预览。")
		return errors
	var script := _load_preview_script()
	if script == null:
		errors.append("情报预览界面尚未就绪（缺少 %s）：请等预览文件交付后重试。" % PREVIEW_PATH)
		return errors
	var instance = script.new()
	if not (instance is Control):
		if instance is Node:
			(instance as Node).free()
		errors.append("情报预览界面异常：pve_v2_preview.gd 没有返回 Control。")
		return errors
	var preview: Control = instance
	var layer := Control.new()
	layer.name = "IntelPreviewLayer"
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.focus_mode = Control.FOCUS_ALL
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.visible = false
	add_child(layer)
	_intel_layer = layer
	preview.name = "IntelPreview"
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(preview)
	_intel_preview = preview
	var level_errors: Array[String] = []
	var raw_context = preview.call("set_context", _level.duplicate(true), _placements.duplicate(true))
	if raw_context is Array:
		for raw in raw_context:
			level_errors.append(String(raw))
	if not level_errors.is_empty():
		_discard_intel_layer()
		for message in level_errors:
			errors.append(message)
		return errors
	if not preview.has_signal("back_requested"):
		_discard_intel_layer()
		errors.append("情报预览界面异常：pve_v2_preview.gd 缺少 back_requested 信号。")
		return errors
	preview.connect("back_requested", _on_intel_preview_back_requested)
	_intel_preview_open = true
	if is_inside_tree():
		get_viewport().gui_release_focus()
	if _root != null and is_instance_valid(_root):
		_root.visible = false
	layer.visible = true
	if is_inside_tree():
		layer.grab_focus()
	_append_log("已打开情报预览：准备阶段只读；返回后阵容、种子与关卡保持不变。")
	_set_hint("情报预览已打开：点预览里的返回回到测试器。")
	_update_controls()
	return errors


func _load_preview_script() -> Script:
	if _intel_preview_script != null and is_instance_valid(_intel_preview_script):
		return _intel_preview_script
	if not ResourceLoader.exists(PREVIEW_PATH):
		return null
	var loaded = load(PREVIEW_PATH)
	if loaded is Script:
		_intel_preview_script = loaded
		return loaded
	return null


func _on_intel_preview_back_requested() -> void:
	_close_intel_preview()


func _close_intel_preview() -> void:
	_discard_intel_layer()
	_intel_preview_open = false
	if _root != null and is_instance_valid(_root):
		_root.visible = true
	_set_hint("已返回测试器：阵容、种子与关卡保持不变。")
	_update_controls()


func _discard_intel_layer() -> void:
	if _intel_layer != null and is_instance_valid(_intel_layer):
		_intel_layer.queue_free()
	_intel_layer = null
	_intel_preview = null


# --------------------------------------------------------------------------
# 只读概览
# --------------------------------------------------------------------------

func _refresh_level_overview() -> void:
	if _level.is_empty():
		_level_label.text = "关卡：未加载"
		_rules_label.text = "无规则"
		_timetable_label.text = "无波次"
		_templates_label.text = "无模板"
		_overview_label.text = "关卡只读概览：尚未加载关卡。"
		return
	var map_data := _map_data()
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	var rules := _as_dictionary(_level.get("rules", null))
	_level_label.text = "关卡：%s · %s（%d×%d）" % [
		String(_level.get("id", "")), String(_level.get("name", "")), width, height,
	]
	_overview_label.text = "关卡只读概览（不可编辑）：规则 / 每波敌阵 / 模板参数"
	var description := String(_level.get("description", "")).strip_edges()
	if not description.is_empty():
		_overview_label.text += "\n" + description
	_rules_label.text = "人数上限 %d · 总时限 %s 秒 · 默认种子 %d" % [
		int(rules.get("max_units", 4)), _format_number(float(rules.get("timeout", Level.DEFAULT_TIMEOUT))),
		int(rules.get("default_seed", 0)),
	]
	var deployment_count := Level.deployment_cells(_level).size()
	_rules_label.text += "\n部署格 %d · 总时限 = 各波有效战斗时间之和（不含胜利尾段/0.5秒/2秒/加载）" % deployment_count
	if not _terrain_rows().is_empty():
		_rules_label.text += "\n地形：. 地面 · # 静态障碍 · 法师/射手可在布阵时设为固定"
	_refresh_timetable_text()
	_refresh_templates_text()


func _refresh_timetable_text() -> void:
	var waves_value = _level.get("waves", [])
	var lines: Array[String] = []
	if not (waves_value is Array):
		_timetable_label.text = "（无波次）"
		return
	var waves: Array = waves_value
	for index in range(waves.size()):
		var wave: Dictionary = waves[index] if waves[index] is Dictionary else {}
		var enemies := _as_array(wave.get("enemies", []))
		var cells: Array[String] = []
		for raw_enemy in enemies:
			var enemy := _as_dictionary(raw_enemy)
			var cell := _as_array(enemy.get("cell", []))
			var cell_text := "(?,?)"
			if cell.size() == 2:
				cell_text = "(%d,%d)" % [int(cell[0]), int(cell[1])]
			cells.append("%s@%s" % [String(enemy.get("id", "")), cell_text])
		lines.append("第%d波 %s：%d 名敌人 · %s" % [
			index + 1, String(wave.get("name", wave.get("id", ""))), enemies.size(), "、".join(cells),
		])
	_timetable_label.text = "每波敌阵（开波即全部存在，无生成时间/数量/间隔）：\n" + "\n".join(lines)


func _refresh_templates_text() -> void:
	var templates := _as_dictionary(_level.get("enemy_templates", null))
	var keys: Array = templates.keys()
	keys.sort()
	var lines: Array[String] = []
	for raw_key in keys:
		var template_id := String(raw_key)
		var template := _as_dictionary(templates[raw_key])
		var class_id := String(template.get("class_id", ""))
		var stats := Level.template_stats(_level, template_id)
		if template.get("boss") == PriestBoss.PROFILE:
			lines.append("· %s · 生命 %s\n  %s" % [String(template.get("name", template_id)), _format_number(float(stats["hp"])), PriestBoss.summary()])
			continue
		if template.get("boss") == TankBoss.PROFILE:
			lines.append("· %s · 生命 %s\n  %s" % [String(template.get("name", template_id)), _format_number(float(stats["hp"])), TankBoss.summary()])
			continue
		if template.get("boss") == MageBoss.PROFILE:
			lines.append("· %s · 生命 %s\n  %s" % [String(template.get("name", template_id)), _format_number(float(stats["hp"])), MageBoss.summary(template)])
			continue
		if template.get("boss") == WarriorBoss.PROFILE:
			lines.append("· %s · 生命 %s\n  %s" % [String(template.get("name", template_id)), _format_number(float(stats["hp"])), WarriorBoss.SUMMARY])
			continue
		if template.get("boss") == Artillery.PROFILE:
			lines.append("· %s · 生命 %s\n  %s" % [String(template.get("name", template_id)), _format_number(float(stats["hp"])), Artillery.SUMMARY])
			continue
		lines.append("· %s（%s）hp %s · 伤害 %s · 间隔 %s · 射程 %s\n  前摇 %s · 后摇 %s · 移速 %s · 半径 %s · 弹速 %s · AOE %s" % [
			template_id, _class_text(class_id),
			_format_number(float(stats.get("hp", 0.0))), _format_number(float(stats.get("damage", 0.0))),
			_format_number(float(stats.get("attack_interval", 0.0))), _format_number(float(stats.get("range", 0.0))),
			_format_number(float(stats.get("windup", 0.0))), _format_number(float(stats.get("backswing", 0.0))),
			_format_number(float(stats.get("move_speed", 0.0))), _format_number(float(stats.get("radius", 0.0))),
			_format_number(float(stats.get("projectile_speed", 0.0))), _format_number(float(stats.get("aoe_radius", 0.0))),
		])
	if lines.is_empty():
		_templates_label.text = "（无模板）"
		return
	_templates_label.text = "模板参数（只读）：\n" + "\n".join(lines)


func _format_number(value: float) -> String:
	if not is_finite(value):
		return str(value)
	if value == floor(value) and absf(value) < 1e15:
		return str(int(value))
	return String.num(value, 4)


# --------------------------------------------------------------------------
# 状态标签
# --------------------------------------------------------------------------

func _update_labels() -> void:
	if not _ui_ready:
		return
	var phase_display := _phase_display()
	if _phase_label != null:
		_phase_label.text = "阶段：" + String(phase_display["text"])
		_phase_label.add_theme_color_override("font_color", phase_display["color"])
	var result_display := _result_display()
	if _result_label != null:
		_result_label.text = "结果：" + String(result_display["text"])
		_result_label.add_theme_color_override("font_color", result_display["color"])
	if _time_label != null:
		_time_label.text = _time_text()
	if _enemy_label != null:
		_enemy_label.text = _enemy_text()
	if _wave_label != null:
		_wave_label.text = _wave_text()
		_wave_label.visible = not _level.is_empty()
	if _players_label != null:
		_players_label.text = _players_text()
	if _squad_label != null:
		_squad_label.text = "阵容 %d/%d" % [_placements.size(), _max_units]
	if _seed_edit != null:
		_seed_edit.editable = _phase == PHASE_PREP
	if _diagnostics_label != null:
		_diagnostics_label.text = _diagnostics_text()
	_update_buffer_ui()


func _phase_display() -> Dictionary:
	if _phase == PHASE_PREP:
		return {"text": "准备阶段", "color": COLOR_IDLE}
	if _phase == PHASE_PAUSED:
		return {"text": "已暂停", "color": COLOR_HINT}
	if _phase == PHASE_FINISHED:
		var result := _session_result()
		if result.is_empty():
			result = String(_status_snapshot().get("result", ""))
		var reason := String(_status_snapshot().get("reason", ""))
		if result == "victory":
			return {"text": "胜利（%s）" % _reason_text(reason), "color": COLOR_VICTORY}
		return {"text": "%s（%s）" % [_result_text(result), _reason_text(reason)], "color": COLOR_TIMEOUT}
	match _session_status():
		"victory_tail":
			return {"text": "胜利尾段：用时已冻结", "color": COLOR_VICTORY_TAIL}
		"tail_wait":
			return {"text": "结算等待 0.5 秒", "color": COLOR_VICTORY_TAIL}
		"reorganize":
			return {"text": "波间重组 2 秒", "color": COLOR_HINT}
		"finished":
			return {"text": "已结束", "color": COLOR_COMBAT}
		_:
			return {"text": "战斗", "color": COLOR_COMBAT}


func _result_display() -> Dictionary:
	if _phase == PHASE_PREP:
		return {"text": "未开始", "color": COLOR_IDLE}
	if _phase == PHASE_RUNNING or _phase == PHASE_PAUSED:
		return {"text": "进行中", "color": COLOR_TEXT}
	var result := _session_result()
	if result.is_empty():
		result = String(_status_snapshot().get("result", ""))
	var reason := String(_status_snapshot().get("reason", ""))
	if result == "victory":
		return {"text": "胜利（%s）" % _reason_text(reason), "color": COLOR_VICTORY}
	return {"text": "%s（%s）" % [_result_text(result), _reason_text(reason)], "color": COLOR_TIMEOUT}


func _status_snapshot() -> Dictionary:
	if _phase == PHASE_FINISHED and not _final_snapshot.is_empty():
		return _final_snapshot
	return _last_snapshot


func _time_text() -> String:
	var snapshot := _status_snapshot()
	if snapshot.is_empty():
		return "总用时 0.00 秒 · 本波 0.00 秒 · 剩余 %.2f 秒" % _timeout_value()
	var total := float(snapshot.get("total_time", snapshot.get("active_time", 0.0)))
	var wave_time := float(snapshot.get("wave_active_time", snapshot.get("active_time", 0.0)))
	var remaining = snapshot.get("remaining_time", null)
	if remaining == null:
		remaining = maxf(0.0, _timeout_value() - total)
	return "总用时 %.2f 秒 · 本波 %.2f 秒 · 剩余 %.2f 秒" % [total, wave_time, float(remaining)]


func _enemy_text() -> String:
	var snapshot := _status_snapshot()
	if snapshot.is_empty():
		return "敌兵：尚未开始"
	var alive := 0
	var total := int(snapshot.get("enemy_count", 0))
	var units := _as_array(snapshot.get("units", []))
	for raw in units:
		var unit := _as_dictionary(raw)
		if String(unit.get("team", "")) != "blue":
			continue
		if float(unit.get("hp", 0.0)) > 0.0:
			alive += 1
	if total <= 0:
		total = alive + int(snapshot.get("dead_enemies", 0))
	return "敌兵：存活 %d / 共 %d · 已阵亡 %d" % [alive, total, maxi(0, total - alive)]


func _wave_text() -> String:
	if _level.is_empty():
		return ""
	var snapshot := _status_snapshot()
	if snapshot.is_empty():
		return "波次：共 %d 波" % _as_array(_level.get("waves", [])).size()
	var lines: Array[String] = []
	lines.append("波次 %d/%d · %s" % [
		int(snapshot.get("wave_index", 1)), int(snapshot.get("wave_count", 1)),
		String(snapshot.get("wave_name", snapshot.get("wave_id", ""))),
	])
	var scores := _as_array(snapshot.get("wave_scores", []))
	if not scores.is_empty():
		var score_parts: Array[String] = []
		for raw in scores:
			var score := _as_dictionary(raw)
			score_parts.append("%s %.2fs" % [
				String(score.get("name", score.get("id", "波"))), float(score.get("duration", 0.0)),
			])
		lines.append("每波用时：" + " · ".join(score_parts))
	lines.append("本波有效战斗 %.2f 秒 · 总用时 %.2f 秒" % [
		float(snapshot.get("wave_active_time", snapshot.get("active_time", 0.0))),
		float(snapshot.get("total_time", 0.0)),
	])
	return "\n".join(lines)


func _players_text() -> String:
	var snapshot := _status_snapshot()
	var units := _as_array(snapshot.get("units", []))
	var lines: Array[String] = []
	for raw in units:
		var unit := _as_dictionary(raw)
		if String(unit.get("team", "")) != "red":
			continue
		var hp := float(unit.get("hp", 0.0))
		lines.append("%s %s · HP %s/%s · %s" % [
			String(unit.get("id", "")), _class_text(String(unit.get("class_id", ""))),
			_format_number(maxf(hp, 0.0)), _format_number(float(unit.get("max_hp", unit.get("hp", 0.0)))),
			"存活" if hp > 0.0 else "阵亡",
		])
	if not lines.is_empty():
		return "玩家：\n" + "\n".join(lines)
	if _placements.is_empty():
		return "玩家：尚未布阵"
	for raw in _placements:
		var placement := _as_dictionary(raw)
		lines.append("%s %s · 未开战" % [String(placement.get("id", "")), _class_text(String(placement.get("class_id", "")))])
	return "玩家：\n" + "\n".join(lines)


func _diagnostics_text() -> String:
	if _session == null:
		return "诊断：会话未开始（固定 1x，预填 %d / 容量 %d）" % [BUFFER_PREFILL_TICKS, BUFFER_CAPACITY_TICKS]
	var diagnostics := _session_diagnostics()
	# 不直接输出原始字典：长浮点数会在每帧改变自动换行位置，导致侧栏跳动。
	# 这里只格式化显示值，保留会话内部的时间精度。
	var lines: Array[String] = []
	lines.append("诊断：%s · tick %d · 已消费 %d 帧" % [
		_session_status(), int(diagnostics.get("displayed_tick", 0)),
		int(diagnostics.get("consumed_frames", 0)),
	])
	lines.append("暂停 %s · 用时冻结 %s · 缓冲欠载 %d 次" % [
		"是" if bool(diagnostics.get("paused", false)) else "否",
		"是" if bool(diagnostics.get("score_frozen", false)) else "否",
		int(diagnostics.get("underflow_count", 0)),
	])
	lines.append("等待 %.2f 秒 · 重整进度 %.2f" % [
		float(diagnostics.get("wait_remaining", 0.0)), float(diagnostics.get("fade", 0.0)),
	])
	return "\n".join(lines)


func _update_buffer_ui() -> void:
	if not _ui_ready or _buffer_label == null:
		return
	if _session == null:
		_buffer_label.text = "缓冲诊断：未开始（固定 1x）"
		return
	var diagnostics := _session_diagnostics()
	# v2_session.diagnostics() 的缓冲状态在 "buffer"；同时兼容旧的 producer 形态。
	var producer := _as_dictionary(diagnostics.get("buffer", null))
	if producer.is_empty():
		producer = _as_dictionary(diagnostics.get("producer", null))
	var prefill := int(producer.get("prefill", producer.get("prefill_ticks", BUFFER_PREFILL_TICKS)))
	var capacity := int(producer.get("capacity", producer.get("capacity_ticks", BUFFER_CAPACITY_TICKS)))
	var buffered := int(producer.get("buffered", producer.get("buffered_ticks", 0)))
	var produced := int(producer.get("produced", producer.get("produced_ticks", 0)))
	var consumed := int(producer.get("consumed", diagnostics.get("consumed_frames", 0)))
	_buffer_label.text = "缓冲诊断：%s · 队列 %d/%d · 预填 %d · 生产 %d · 消费 %d" % [
		_session_status(), buffered, capacity, prefill, produced, consumed,
	]


# --------------------------------------------------------------------------
# 事件日志
# --------------------------------------------------------------------------

func _handle_event(event: Dictionary) -> void:
	if _board != null:
		_board.add_effect(event)
	var line := _format_event(event)
	if not line.is_empty():
		_append_log(line)


func _format_event(event: Dictionary) -> String:
	var prefix := "[%7.2fs] " % float(event.get("time", 0.0))
	var event_type := String(event.get("type", ""))
	match event_type:
		"wave_start":
			return prefix + "第%d/%d波开始：%s" % [
				int(event.get("wave_index", 1)), int(event.get("wave_count", 1)),
				String(event.get("wave_name", event.get("wave_id", ""))),
			]
		"wave_clear":
			return prefix + "第%d波已清空：本波 %.2f 秒" % [
				int(event.get("wave_index", 1)), float(event.get("duration", 0.0)),
			]
		"priest_boss_armor":
			return prefix + ("首领进入硬化 · 减伤并反伤" if event["active"] else "首领硬化结束")
		"priest_boss_marked":
			return prefix + "全员标记 · %d 名单位" % int(event["count"])
		"priest_boss_cross_warning":
			return prefix + "十字冲击预警 · %s" % _format_position(event)
		"priest_boss_cross_impact":
			return prefix + "十字冲击 · %s" % _format_position(event)
		"tank_boss_windup":
			return prefix + "苔钢堡垒开始蓄力"
		"tank_boss_launched":
			return prefix + "核弹锁定 %s 当时的位置 %s" % [_display_id(String(event.get("target_id", ""))), _format_position(event)]
		"tank_boss_impact":
			return prefix + "核弹落地 " + _format_position(event)
		"tank_boss_poison_area":
			return prefix + "范围施毒 · 以 %s 为中心 %s" % [_display_id(String(event.get("target_id", ""))), _format_position(event)]
		"tank_boss_poisoned":
			return prefix + "中毒 · %s" % _display_id(String(event.get("target_id", "")))
		"tank_boss_cleansed":
			return prefix + "解毒 · %s" % _display_id(String(event.get("target_id", "")))
		"tank_boss_summon":
			return prefix + "召唤护卫 " + _format_position(event)
		"mage_boss_enrage":
			return prefix + "全图震荡 · 伤害 %d" % int(event.get("amount", 0))
		"mage_boss_summon":
			return prefix + "召唤魔灵 " + _format_position(event)
		"mage_boss_minion_death_damage":
			return prefix + "魔灵阵亡，紫晶核心将承受 %d 点伤害" % int(event.get("amount", 0))
		"warrior_totems_wait":
			return prefix + "首领锁血，2 秒后出现四个图腾"
		"warrior_totems_spawn":
			return prefix + "四角图腾出现，首领进入狂暴"
		"warrior_stunned":
			return prefix + "四个图腾已击破，首领停火并瘫痪 15 秒"
		"warrior_skill":
			var names := {"cone": "扇形", "rain": "天降弹幕", "laser": "穿透激光"}
			return prefix + "灰烬守卫开始蓄力 · " + String(names.get(event.get("skill"), ""))
		"warrior_cone", "warrior_laser":
			return prefix + ("扇形斩击" if event.get("type") == "warrior_cone" else "穿透激光")
		"boss_windup":
			return prefix + "炮台开始蓄力（%.1f 秒）" % Artillery.WINDUP
		"boss_lock":
			return prefix + "炮台锁定 %s 当时的位置 %s" % [_display_id(String(event.get("target_id", ""))), _format_position(event)]
		"boss_waiting":
			return prefix + "蓄力完成，等待圈外目标进入炮击区。"
		"boss_shell":
			return prefix + "炮击 %d/%d" % [int(event.get("shot")), int(event.get("shot_count"))]
		"clear":
			return prefix + "全部敌兵已清空，用时冻结于 %.2f 秒。" % float(event.get("clear_time", 0.0))
		"result":
			return prefix + "结算：%s（%s）。" % [
				_result_text(String(event.get("result", ""))), _reason_text(String(event.get("reason", ""))),
			]
		"attack":
			return prefix + "攻击 %s → %s（%s）" % [
				_display_id(String(event.get("source_id", ""))), _display_id(String(event.get("target_id", ""))),
				_kind_text(String(event.get("kind", ""))),
			]
		"projectile_spawn":
			return prefix + "发射 %s：%s → %s" % [
				_kind_text(String(event.get("kind", ""))), _display_id(String(event.get("source_id", ""))),
				_display_id(String(event.get("target_id", ""))),
			]
		"hit":
			return prefix + "命中（%s）@%s" % [_kind_text(String(event.get("kind", ""))), _format_position(event)]
		"heal":
			return prefix + "%s 受到治疗 +%s" % [
				_display_id(String(event.get("target_id", ""))),
				_format_number(float(event.get("amount", 0.0))),
			]
		"damage":
			return prefix + "伤害 %s → %s -%s" % [
				_display_id(String(event.get("source_id", ""))), _display_id(String(event.get("target_id", ""))),
				_format_number(float(event.get("amount", 0.0))),
			]
		"death":
			return prefix + "阵亡 %s（%s）" % [
				_display_id(String(event.get("unit_id", ""))),
				"红方玩家" if String(event.get("team", "")) == "red" else "蓝方敌兵",
			]
		_:
			return prefix + (event_type if not event_type.is_empty() else "事件")


func _format_position(event: Dictionary) -> String:
	var value = event.get("position", null)
	if value is Vector2:
		var world_position: Vector2 = value
		return "(%.2f,%.2f)" % [world_position.x, world_position.y]
	if value is Vector2i:
		var cell_position: Vector2i = value
		return "(%d,%d)" % [cell_position.x, cell_position.y]
	return ""


func _append_log(line: String) -> void:
	if line.is_empty():
		return
	_log_lines.append(line)
	_log_dirty = true
	while _log_lines.size() > MAX_LOG_LINES:
		_log_lines.remove_at(0)
	if _log_batching:
		return
	_render_log()


func _render_log() -> void:
	if _log_label == null or not _log_dirty:
		return
	var first := 0 if _log_expanded else maxi(0, _log_lines.size() - COMPACT_LOG_LINES)
	var visible_lines := PackedStringArray()
	for index in range(first, _log_lines.size()):
		visible_lines.append(String(_log_lines[index]))
	_log_label.text = "\n".join(visible_lines)
	_log_dirty = false
	if _log_heading != null:
		_log_heading.text = "事件日志（最近 %d 条）" % (MAX_LOG_LINES if _log_expanded else COMPACT_LOG_LINES)
	if _log_toggle_button != null:
		_log_toggle_button.text = "收起日志" if _log_expanded else "展开300条"
	_log_label.custom_minimum_size.y = 300.0 if _log_expanded else 150.0


func _clear_log() -> void:
	_log_lines.clear()
	_log_dirty = true
	_render_log()


func _set_hint(text: String) -> void:
	if _hint_label != null:
		_hint_label.text = text


# --------------------------------------------------------------------------
# UI 构建（全部节点在代码中创建）
# --------------------------------------------------------------------------

func _build_ui() -> void:
	var root := HBoxContainer.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 8.0
	root.offset_top = 8.0
	root.offset_right = -8.0
	root.offset_bottom = -8.0
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	_root = root

	var board_frame := PanelContainer.new()
	board_frame.name = "BoardFrame"
	board_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(board_frame)

	_board = BoardViewScript.new()
	_board.name = "BoardView"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_frame.add_child(_board)
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.unit_dragged.connect(_on_unit_dragged)
	_board.set_editable(false)
	_board.set_debug_enabled(_debug_enabled)

	var sidebar := PanelContainer.new()
	sidebar.name = "Sidebar"
	sidebar.custom_minimum_size = Vector2(480.0, 0.0)
	root.add_child(sidebar)

	var margin := MarginContainer.new()
	margin.name = "SidebarMargin"
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	sidebar.add_child(margin)

	var scroll := ScrollContainer.new()
	scroll.name = "SidebarScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)

	var column := VBoxContainer.new()
	column.name = "SidebarColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	scroll.add_child(column)

	_title_label = _add_label(column, "PvE v2 关卡测试器", 18, COLOR_HEADING)
	_title_label.name = "TitleLabel"
	_level_label = _add_label(column, "关卡：未加载", 12, COLOR_TEXT)
	_level_label.name = "LevelLabel"
	_level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var overview_scroll := ScrollContainer.new()
	overview_scroll.name = "OverviewScroll"
	overview_scroll.custom_minimum_size = Vector2(0.0, 200.0)
	overview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(overview_scroll)
	var overview_box := VBoxContainer.new()
	overview_box.name = "OverviewBox"
	overview_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_box.add_theme_constant_override("separation", 4)
	overview_scroll.add_child(overview_box)
	_overview_label = _add_label(overview_box, "关卡只读概览（不可编辑）", 12, COLOR_HEADING)
	_overview_label.name = "OverviewLabel"
	_overview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_label(overview_box, "规则", 12, COLOR_HINT)
	_rules_label = _add_label(overview_box, "无规则", 11, COLOR_TEXT)
	_rules_label.name = "RulesLabel"
	_rules_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_label(overview_box, "每波敌阵", 12, COLOR_HINT)
	_timetable_label = _add_label(overview_box, "无波次", 11, COLOR_TEXT)
	_timetable_label.name = "TimetableLabel"
	_timetable_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_templates_label = _add_label(overview_box, "（无模板）", 11, COLOR_TEXT)
	_templates_label.name = "TemplatesLabel"
	_templates_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	column.add_child(HSeparator.new())

	var deploy_row := _add_row(column)
	_add_label(deploy_row, "玩家职业", 12, COLOR_TEXT)
	_class_option = OptionButton.new()
	_class_option.name = "ClassOption"
	var class_ids := _class_ids()
	for index in range(class_ids.size()):
		var class_id := String(class_ids[index])
		_class_option.add_item(_class_text(class_id), index)
		_class_option.set_item_metadata(index, class_id)
	_class_option.selected = 0
	_class_option.item_selected.connect(_on_class_selected)
	deploy_row.add_child(_class_option)
	_fixed_option = CheckButton.new()
	_fixed_option.name = "FixedOption"
	_fixed_option.text = "固定所选单位"
	_fixed_option.tooltip_text = "先选中已部署的法师或射手。勾选后，该单位开战后原地攻击，超出射程时不会追击。"
	_fixed_option.toggled.connect(_on_fixed_toggled)
	deploy_row.add_child(_fixed_option)
	_squad_label = _add_label(deploy_row, "阵容 0/4", 12, COLOR_TEXT)
	_squad_label.name = "SquadLabel"
	_squad_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_defaults_label = _add_label(column, _class_defaults_text(), 11, COLOR_MUTED)
	_defaults_label.name = "DefaultsLabel"
	_defaults_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var instruction := _add_label(
		column,
		"左键：在玩家格放置所选职业；点自己的单位选中；按住拖到其他合法空格换位。选中法师或射手后可设为固定，开战后留在部署格。右键移除单位。",
		11,
		COLOR_MUTED
	)
	instruction.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_hint_label = _add_label(column, "", 12, COLOR_HINT)
	_hint_label.name = "HintLabel"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	column.add_child(HSeparator.new())

	var status_row := _add_row(column)
	_phase_label = _add_label(status_row, "阶段：准备阶段", 12, COLOR_IDLE)
	_phase_label.name = "PhaseLabel"
	_phase_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label = _add_label(status_row, "结果：未开始", 12, COLOR_IDLE)
	_result_label.name = "ResultLabel"
	_result_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_time_label = _add_label(column, "总用时 0.00 秒", 12, COLOR_TEXT)
	_time_label.name = "TimeLabel"
	_time_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_enemy_label = _add_label(column, "敌兵：尚未开始", 12, COLOR_TEXT)
	_enemy_label.name = "EnemyLabel"
	_enemy_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wave_label = _add_label(column, "", 11, COLOR_HINT)
	_wave_label.name = "WaveLabel"
	_wave_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_players_label = _add_label(column, "玩家：尚未布阵", 11, COLOR_TEXT)
	_players_label.name = "PlayersLabel"
	_players_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_diagnostics_label = _add_label(column, "诊断：会话未开始", 11, COLOR_MUTED)
	_diagnostics_label.name = "DiagnosticsLabel"
	_diagnostics_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_buffer_label = _add_label(column, "缓冲诊断：未开始（固定 1x）", 11, COLOR_MUTED)
	_buffer_label.name = "BufferLabel"
	_buffer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	column.add_child(HSeparator.new())

	var action_row := _add_row(column)
	_start_button = _make_button(action_row, "开始", _on_start_pressed)
	_start_button.name = "StartButton"
	_pause_button = _make_button(action_row, "暂停", _on_pause_pressed)
	_pause_button.name = "PauseButton"
	_step_button = _make_button(action_row, "单步", _on_step_pressed)
	_step_button.name = "StepButton"
	_reset_button = _make_button(action_row, "重置", _on_reset_pressed)
	_reset_button.name = "ResetButton"

	var action_row_two := _add_row(column)
	_retry_button = _make_button(action_row_two, "重试（同种子同阵容）", _on_retry_pressed)
	_retry_button.name = "RetryButton"
	_intel_button = _make_button(action_row_two, "情报预览", _on_intel_preview_pressed)
	_intel_button.name = "IntelPreviewButton"
	_intel_button.tooltip_text = "打开只读情报预览：不改种子与阵容，不运行战斗。仅准备阶段可用。"
	_back_button = _make_button(action_row_two, "返回", _on_back_pressed)
	_back_button.name = "BackButton"

	var action_row_three := _add_row(column)
	_editor_button = _make_button(action_row_three, "打开编辑器", _on_editor_pressed)
	_editor_button.name = "EditorButton"
	_editor_button.tooltip_text = "独立窗口可切到 PvE v2 编辑器；嵌入式模式请从战斗台菜单打开。"

	var playback_row := _add_row(column)
	_add_label(playback_row, "战斗固定 1x（后台有限缓冲，无倍速）", 11, COLOR_MUTED)
	_debug_check = CheckButton.new()
	_debug_check.name = "DebugCheck"
	_debug_check.text = "调试显示"
	_debug_check.button_pressed = _debug_enabled
	_debug_check.toggled.connect(_on_debug_toggled)
	playback_row.add_child(_debug_check)

	var seed_row := _add_row(column)
	_add_label(seed_row, "种子", 12, COLOR_TEXT)
	_seed_edit = LineEdit.new()
	_seed_edit.name = "SeedEdit"
	_seed_edit.text = "0"
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.tooltip_text = "整数种子。默认取关卡 rules.default_seed；相同种子 + 相同阵容可复现同一局。"
	_seed_edit.text_submitted.connect(_on_seed_submitted)
	_seed_edit.focus_exited.connect(_on_seed_focus_exited)
	seed_row.add_child(_seed_edit)
	_new_seed_button = _make_button(seed_row, "新种子", _on_new_seed_pressed)
	_new_seed_button.name = "NewSeedButton"

	var file_row := _add_row(column)
	_open_level_button = _make_button(file_row, "加载关卡", _on_open_level_pressed)
	_open_level_button.name = "OpenLevelButton"
	_open_level_button.tooltip_text = "实验室关卡位于 tools/battle_lab/pve_v2/data/levels，独立于正式远征和旧版 PvE。"
	_load_roster_button = _make_button(file_row, "加载阵容", _on_load_roster_pressed)
	_load_roster_button.name = "LoadRosterButton"
	_save_roster_button = _make_button(file_row, "保存阵容", _on_save_roster_pressed)
	_save_roster_button.name = "SaveRosterButton"
	_sample_roster_button = _make_button(file_row, "快速布阵", _on_sample_roster_pressed)
	_sample_roster_button.name = "SampleRosterButton"

	column.add_child(HSeparator.new())
	var log_header := _add_row(column)
	_log_heading = _add_label(log_header, "事件日志（最近 %d 条）" % COMPACT_LOG_LINES, 12, COLOR_HEADING)
	_log_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_toggle_button = _make_button(log_header, "展开300条", _on_log_toggle_pressed)
	_log_toggle_button.name = "LogToggleButton"
	_log_label = RichTextLabel.new()
	_log_label.name = "LogLabel"
	_log_label.bbcode_enabled = false
	_log_label.scroll_following = true
	_log_label.fit_content = false
	_log_label.custom_minimum_size = Vector2(0.0, 150.0)
	column.add_child(_log_label)


func _add_label(parent: Node, text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


# --------------------------------------------------------------------------
# 控件状态
# --------------------------------------------------------------------------

func _update_controls() -> void:
	if not _ui_ready:
		return
	var locked := _is_locked() or _intel_preview_open
	var preparing := _phase == PHASE_PREP and not locked
	if _start_button != null:
		_start_button.disabled = _phase != PHASE_PREP or _log_expanded or _intel_preview_open
	if _pause_button != null:
		_pause_button.disabled = _log_expanded or not (_phase == PHASE_RUNNING or _phase == PHASE_PAUSED)
		_pause_button.text = "继续" if _phase == PHASE_PAUSED else "暂停"
	if _step_button != null:
		_step_button.disabled = _log_expanded or _phase != PHASE_PAUSED
	if _reset_button != null:
		_reset_button.disabled = _intel_preview_open
	if _retry_button != null:
		_retry_button.disabled = locked or _log_expanded
	if _back_button != null:
		_back_button.visible = _back_available
		_back_button.disabled = not _back_available or _intel_preview_open
	if _intel_button != null:
		_intel_button.disabled = not can_preview_intel()
	if _editor_button != null:
		_editor_button.disabled = _is_locked() or _intel_preview_open or not _host_is_scene_host()
		_editor_button.tooltip_text = "打开 PvE v2 编辑器（独立窗口）。" if _host_is_scene_host() else "嵌入式模式：请从战斗台菜单打开编辑器。"
	if _class_option != null:
		_class_option.disabled = not preparing
	if _fixed_option != null:
		var unit := _placement_by_id(_selected_unit_id)
		_fixed_option.disabled = not preparing or not FIXED_POINT_CLASSES.has(unit.get("class_id", ""))
		_fixed_option.set_pressed_no_signal(bool(unit.get("fixed", false)))
	if _seed_edit != null:
		_seed_edit.editable = preparing
	if _new_seed_button != null:
		_new_seed_button.disabled = not preparing
	if _open_level_button != null:
		_open_level_button.disabled = locked
	if _load_roster_button != null:
		_load_roster_button.disabled = not preparing
	if _save_roster_button != null:
		_save_roster_button.disabled = locked
	if _sample_roster_button != null:
		_sample_roster_button.disabled = not preparing
	if _board != null:
		_board.set_editable(preparing)


# --------------------------------------------------------------------------
# 辅助
# --------------------------------------------------------------------------

func _on_intel_preview_pressed() -> void:
	var errors := open_intel_preview()
	if errors.is_empty():
		return
	_append_log("情报预览未打开：" + String(errors[0]))
	_set_hint("情报预览不可用：" + String(errors[0]))


func _class_defaults_text() -> String:
	_ensure_classes()
	var parts: Array[String] = []
	for class_id in _class_ids():
		var entry := _as_dictionary(_classes.get(class_id, null))
		if entry.is_empty():
			continue
		if class_id == Priest.ID:
			parts.append("牧师 HP%s / 单体治疗 %s / %.1fs / 范围%s" % [
				_format_number(float(entry["hp"])), _format_number(Priest.HEAL),
				Priest.INTERVAL, _format_number(float(entry["range"])),
			])
			continue
		parts.append("%s 伤害%s / HP%s / 射程%s / 半径%s" % [
			_class_text(String(class_id)),
			_format_number(float(entry.get("damage", 0.0))),
			_format_number(float(entry.get("hp", 0.0))),
			_format_number(float(entry.get("range", 0.0))),
			_format_number(float(entry.get("radius", 0.0))),
		])
	if parts.is_empty():
		return "玩家基础属性加载失败。"
	return "玩家基础属性（只读）：" + " · ".join(parts)


func _class_ids() -> Array:
	_ensure_classes()
	var ids: Array = []
	for class_id in CLASS_ORDER:
		if _classes.has(class_id):
			ids.append(class_id)
	for raw_key in _classes.keys():
		var key_text := String(raw_key)
		if not ids.has(key_text):
			ids.append(key_text)
	if ids.is_empty():
		ids = CLASS_ORDER.duplicate()
	return ids


func _sync_ui_from_state() -> void:
	if not _ui_ready:
		return
	if _board != null:
		_board.configure(_map_data())
		_board.set_debug_enabled(_debug_enabled)
		_board.self_modulate = Color.WHITE
		_board.set_battle_snapshot({})
		_board.clear_effects()
		_board.set_selected_unit("")
		_board.set_selected_cell(Vector2i(-1, -1))
	_refresh_board()
	_apply_seed_to_edit()
	_refresh_level_overview()
	_render_log()
	_update_labels()
	_update_controls()


func _level_title() -> String:
	if _level.is_empty():
		return "未加载关卡"
	var map_data := _map_data()
	return "%s · %s（%d×%d）" % [
		String(_level.get("id", "")), String(_level.get("name", "")),
		int(map_data.get("width", 0)), int(map_data.get("height", 0)),
	]


func _as_dictionary(value: Variant) -> Dictionary:
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value as Dictionary


func _as_array(value: Variant) -> Array:
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _class_text(class_id: String) -> String:
	var label := String(CLASS_NAMES.get(class_id, ""))
	if not label.is_empty():
		return label
	if class_id.is_empty():
		return "未知职业"
	return class_id


func _result_text(result: String) -> String:
	match result:
		"victory":
			return "胜利"
		"defeat":
			return "失败"
		"timeout":
			return "超时"
		"":
			return "未定"
		_:
			return result


func _reason_text(reason: String) -> String:
	match reason:
		"clear", "all_enemies_defeated":
			return "全部敌兵被击败"
		"party_dead", "party_wiped":
			return "全员阵亡"
		"timeout":
			return "超时"
		"stalemate":
			return "战斗僵局"
		"":
			return "未定"
		_:
			return reason


func _kind_text(kind: String) -> String:
	match kind:
		"melee":
			return "近战"
		"arrow":
			return "箭矢"
		"fireball":
			return "火球"
		"boss_shell":
			return "炮弹"
		PriestBoss.BASIC:
			return "蚀血重击"
		PriestBoss.MARK:
			return "标记爆炸"
		PriestBoss.CROSS:
			return "十字冲击"
		PriestBoss.REFLECT:
			return "硬化反伤"
		TankBoss.NUKE:
			return "核弹冲击波"
		TankBoss.POISON:
			return "毒素"
		TankBoss.RECOVERY:
			return "护卫恢复圈"
		"mage_boss_shell":
			return "紫色炮弹"
		"warrior_rain":
			return "天降弹幕"
		"mage_boss_secondary_blast":
			return "粉色二次溅射"
		"mage_boss_minion_death_blast":
			return "魔灵亡语"
		"":
			return "攻击"
		_:
			return kind


func _display_id(unit_id: String) -> String:
	if unit_id.begins_with("__enemy/"):
		return "敌·" + unit_id.trim_prefix("__enemy/")
	if unit_id.begins_with("e") and unit_id.substr(1).is_valid_int():
		return "敌·" + unit_id
	if unit_id.is_empty():
		return "？"
	return unit_id


# --------------------------------------------------------------------------
# 编辑器往返草稿
# --------------------------------------------------------------------------

func _host_is_scene_host() -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	var script = parent.get_script()
	if not (script is Script):
		return false
	return String((script as Script).resource_path).ends_with("pve_v2/scene_host.gd")


func stash_draft() -> void:
	_stashed_draft = {
		"level": _level.duplicate(true),
		"placements": _placements.duplicate(true),
		"seed": _seed_value,
	}


static func has_stashed_draft() -> bool:
	return not _stashed_draft.is_empty()


static func clear_stashed_draft() -> void:
	_stashed_draft = {}


func _take_stashed_draft() -> Dictionary:
	if _stashed_draft.is_empty():
		return {}
	var draft := _stashed_draft
	_stashed_draft = {}
	var level_value = draft.get("level", null)
	if typeof(level_value) != TYPE_DICTIONARY:
		return {}
	if not Level.validate(level_value).is_empty():
		return {}
	return draft
