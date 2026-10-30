extends Control
## 独立战斗台控制器：只负责布阵、播放控制与有界展示。
## 战斗推进全部来自 BufferedPlayback（主线程消费），本文件不创建/调用 Sim。
## 固定 1× 播放，不提供任何倍速界面。

const BoardScript = preload("res://tools/battle_lab/ui/board.gd")
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const Documents = preload("res://tools/battle_lab/scripts/map_documents.gd")
const MapLegality = preload("res://tools/battle_lab/scripts/map_legality.gd")
const Playback = preload("res://scripts/battle_core/point_circle/buffered_playback.gd")

const DEFAULT_FIXTURE := "res://tools/battle_lab/fixtures/normal_7x10_6v10.json"
const FIXTURE_DIR := "res://tools/battle_lab/fixtures"

## 五个预设只描述夹具路径；外部加载会选中“外部配置”项。
const PRESETS := [
	{
		"label": "常规 7×10 · 6v10",
		"path": "res://tools/battle_lab/fixtures/normal_7x10_6v10.json",
		"note": "常规数值 · 7×10 曲折地形 · 红 6 / 蓝 10"
	},
	{
		"label": "常规 15×10 · 8v12",
		"path": "res://tools/battle_lab/fixtures/fixture_normal.json",
		"note": "常规数值 · 15×10 曲折地形 · 红 8 / 蓝 12"
	},
	{
		"label": "压力 7×10 · 100000HP/0伤害",
		"path": "res://tools/battle_lab/fixtures/stress_7x10_6v10.json",
		"note": "压力测试：100000 HP / 0 伤害，仅用于性能观察。"
	},
	{
		"label": "最难 15×10 · 8v12",
		"path": "res://tools/battle_lab/fixtures/hardest_8v12.json",
		"note": "最难地形 15×10 · 红 8 / 蓝 12；高血量零伤害，观察移动与缓冲。"
	},
	{
		"label": "静态 BOSS 6×5",
		"path": "res://tools/battle_lab/fixtures/fixture_boss.json",
		"note": "静态矩形 BOSS · 6×5 小地图"
	}
]

const TEAM_IDS := ["red", "blue"]
const TEAM_LABELS := ["红方", "蓝方"]
const CLASS_IDS := ["tank", "warrior", "mage", "archer"]
const CLASS_LABELS := ["坦克", "战士", "法师", "射手"]

const PHASE_LABELS := {
	"preparing": "准备中",
	"loading": "加载中",
	"playing": "播放中",
	"paused": "已暂停",
	"buffering": "缓冲中",
	"finished": "已结束",
	"error": "错误"
}

const EVENT_LIMIT := 10
const ADVANCE_SAMPLE_LIMIT := 120
const UI_INTERVAL := 0.1
const PREFILL_TICKS := 60
const CAPACITY_TICKS := 180

## 公共状态，供界面和黑盒测试使用。
var data: Dictionary = {}
var snapshot: Dictionary = {}
var phase: String = "preparing"
var player: Variant = null
var board: Control = null

var _pve_closing := false
var _pve_old_auto_quit := true
var _pve_tool: Control = null
var _pve_buttons: Array[Button] = []
var _map_editor: Control = null
var _map_editor_button: Button = null
var _main_panel: Control = null

var _preset_option: OptionButton = null
var _load_button: Button = null
var _save_button: Button = null
var _team_option: OptionButton = null
var _class_option: OptionButton = null
var _seed_spin: SpinBox = null
var _begin_button: Button = null
var _pause_button: Button = null
var _step_button: Button = null
var _reset_button: Button = null

var _preset_note_label: Label = null
var _status_label: Label = null
var _selected_label: Label = null
var _diagnostics_label: Label = null
var _events_label: Label = null
var _error_label: Label = null
var _action_label: Label = null

var _load_dialog: FileDialog = null
var _save_dialog: FileDialog = null

var _preset_index: int = -1
var _selected_id: String = ""
var _result: String = ""
var _shown_tick: int = -1
var _ui_elapsed: float = 0.0
var _action_text: String = ""

var _events: Array[String] = []
var _advance_us: Array[int] = []


## Override desktop idle window settings only for this standalone tool scene.
func _enter_tree() -> void:
	preload("res://tools/battle_lab/pve/tool_theme.gd").apply(self)
	preload("res://scripts/views/tool_window.gd").configure(self, Vector2i(1280, 820), Vector2i(1150, 740))


func _ready() -> void:
	get_window().title = "战斗测试台 · v28 + 地图编辑"
	player = Playback.new()
	_build_ui()
	load_fixture(DEFAULT_FIXTURE)


func _exit_tree() -> void:
	if player != null:
		player.close()


# ---------------------------------------------------------------------------
# 公共 API
# ---------------------------------------------------------------------------

## 严格加载一个 point-circle-battle-v1 JSON。失败时不改动当前数据/阶段。
func load_fixture(path: String) -> Array[String]:
	var loaded: Dictionary = Documents.load_file(path)
	var errors: Array[String] = []
	for message in loaded.get("errors", []):
		errors.append(String(message))
	if not errors.is_empty():
		_show_errors(errors)
		_set_action("加载失败，当前数据未改变")
		return errors

	_adopt_data(loaded.data, path)
	return errors


func _adopt_data(document: Dictionary, path: String = "") -> void:
	_close_player()
	data = document
	phase = "preparing"
	_result = ""
	_selected_id = ""
	_shown_tick = -1
	_events.clear()
	_advance_us.clear()
	_ui_elapsed = 0.0
	snapshot = _build_preview_snapshot()
	_seed_spin.set_value_no_signal(float(_options_seed()))
	_update_preset_selection(path)
	_clear_errors()
	_set_action(("已加载：%s" % path.get_file()) if not path.is_empty() else "地图草稿已应用，可继续布阵")
	_refresh_board()
	_update_controls()
	_refresh_status()
	_refresh_info()
	_refresh_diagnostics()
	_refresh_events()



## 从当前 normalized data 启动作战；只调用一次 player.start()。
func begin_battle() -> Array[String]:
	var errors: Array[String] = []
	if data.is_empty():
		errors.append("尚未加载可用的战斗配置")
		_show_errors(errors)
		return errors
	if phase != "preparing":
		errors.append("战斗已开始，请先重置")
		_show_errors(errors)
		return errors
	if player == null:
		player = Playback.new()

	errors = MapLegality.validate_map(data.get("map", {}))
	if not errors.is_empty():
		_show_errors(errors)
		return errors
	_sync_seed_from_ui()
	errors = _validate_placements(data.get("placements", []))
	if not errors.is_empty():
		_show_errors(errors)
		return errors

	_clear_errors()
	_events.clear()
	_advance_us.clear()
	_ui_elapsed = 0.0
	_result = ""
	_selected_id = ""
	_shown_tick = -1
	snapshot = _build_preview_snapshot()
	phase = "loading"
	_refresh_board()
	_update_controls()
	_refresh_status()

	var immediate: Array[String] = player.start(
		data.get("map", {}),
		data.get("placements", []),
		data.get("classes", {}),
		data.get("options", {}),
		{"prefill_ticks": PREFILL_TICKS, "capacity_ticks": CAPACITY_TICKS}
	)
	if not immediate.is_empty():
		phase = "error"
		_show_errors(immediate)
		_update_controls()
		_refresh_status()
		return immediate

	_set_action("战斗开始：后台预填充 %d 步，容量 %d 步" % [PREFILL_TICKS, CAPACITY_TICKS])
	return immediate


## 关闭播放器并回到准备阶段；保留当前编辑过的布阵与种子。
func reset_battle() -> void:
	_close_player()
	_sync_seed_from_ui()
	phase = "preparing"
	_result = ""
	_selected_id = ""
	_shown_tick = -1
	_events.clear()
	_advance_us.clear()
	_ui_elapsed = 0.0
	snapshot = _build_preview_snapshot()
	_clear_errors()
	_set_action("已重置（保留当前布阵与种子）")
	_refresh_board()
	_update_controls()
	_refresh_status()
	_refresh_info()
	_refresh_diagnostics()
	_refresh_events()


func pause_battle(value: bool) -> void:
	if player == null:
		return
	if not (phase in ["loading", "playing", "buffering", "paused"]):
		return
	player.set_paused(value)
	_apply_player_status(String(player.get_status()))
	_update_controls()
	_refresh_status()


## 仅在暂停阶段消费至多一个包。
func single_step() -> void:
	if player == null or phase != "paused":
		return
	var packet: Dictionary = player.step_once()
	if not packet.is_empty():
		_ingest_packet(packet)
		_sync_snapshot(true)
	_apply_player_status(String(player.get_status()))
	_update_controls()
	_refresh_status()
	_refresh_info()
	_refresh_diagnostics()
	_refresh_events()


## 准备阶段在空格放置下拉框所选阵营/职业。失败时不改动 data。
func place_unit(cell: Vector2i, team: String, class_id: String) -> Array[String]:
	var errors: Array[String] = _require_preparing()
	if not errors.is_empty():
		_show_errors(errors)
		return errors
	if not TEAM_IDS.has(team):
		errors.append("未知阵营：%s" % team)
		_show_errors(errors)
		return errors
	if not data.get("classes", {}).has(class_id):
		errors.append("未知职业：%s" % class_id)
		_show_errors(errors)
		return errors
	if not _placement_at(cell).is_empty():
		errors.append("格子 (%d, %d) 已有单位" % [cell.x, cell.y])
		_show_errors(errors)
		return errors

	var candidate: Array = data.get("placements", []).duplicate(true)
	var unit_id := _make_unit_id(team, class_id, candidate)
	candidate.append({
		"id": unit_id,
		"team": team,
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	})
	errors = _validate_placements(candidate)
	if not errors.is_empty():
		_show_errors(errors)
		return errors

	data["placements"] = candidate
	_selected_id = ""
	_after_edit("已放置 %s（%s）" % [unit_id, cell])
	return errors


## 准备阶段把已有单位移动到空格。失败时不改动 data。
func move_unit(id: String, cell: Vector2i) -> Array[String]:
	var errors: Array[String] = _require_preparing()
	if not errors.is_empty():
		_show_errors(errors)
		return errors

	var placements: Array = data.get("placements", [])
	var index := -1
	for i in placements.size():
		var placement: Dictionary = placements[i]
		if String(placement.get("id", "")) == id:
			index = i
			break
	if index < 0:
		errors.append("找不到单位：%s" % id)
		_show_errors(errors)
		return errors

	var current_position: Vector2 = placements[index].get("position", Vector2.ZERO)
	if _cell_of(current_position) == cell:
		return errors

	var candidate: Array = placements.duplicate(true)
	var moved: Dictionary = candidate[index]
	moved["position"] = Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5)
	errors = _validate_placements(candidate)
	if not errors.is_empty():
		_show_errors(errors)
		return errors

	data["placements"] = candidate
	_selected_id = ""
	_after_edit("已移动 %s 到 (%d, %d)" % [id, cell.x, cell.y])
	return errors


## 准备阶段删除某格单位；删除后仍必须通过 Config.validate_deployment。
func remove_unit(cell: Vector2i) -> void:
	if phase != "preparing":
		_show_errors(_one_error("只能在准备阶段删除单位"))
		return
	var placements: Array = data.get("placements", [])
	var index := _index_of_cell(placements, cell)
	if index < 0:
		return
	var removed: Dictionary = placements[index]
	var candidate: Array = placements.duplicate(true)
	candidate.remove_at(index)
	var errors: Array[String] = _validate_placements(candidate)
	if not errors.is_empty():
		_show_errors(errors)
		return
	data["placements"] = candidate
	if _selected_id == String(removed.get("id", "")):
		_selected_id = ""
	_after_edit("已删除 %s" % String(removed.get("id", "")))


## 只写 format/map/classes/placements/options；先转普通 JSON 再走 Config.normalize 校验。
func save_fixture(path: String) -> Array[String]:
	var errors: Array[String] = []
	if phase != "preparing":
		errors.append("只能在准备阶段保存配置")
		_show_errors(errors)
		return errors
	if data.is_empty():
		errors.append("尚未加载可保存的配置")
		_show_errors(errors)
		return errors
	var target := path.strip_edges()
	if target.is_empty():
		errors.append("保存路径为空")
		_show_errors(errors)
		return errors
	if target.get_extension().is_empty():
		target += ".json"

	_sync_seed_from_ui()
	var payload: Dictionary = {
		"format": Config.FORMAT,
		"map": _to_plain(data.get("map", {})),
		"classes": _to_plain(data.get("classes", {})),
		"placements": _to_plain(data.get("placements", [])),
		"options": _to_plain(data.get("options", {}))
	}
	var validation_errors: Array[String] = Documents.validate_document(payload)
	for message in validation_errors:
		errors.append(String(message))
	if not errors.is_empty():
		_show_errors(errors)
		return errors

	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		errors.append("无法写入：%s（错误码 %d）" % [target, FileAccess.get_open_error()])
		_show_errors(errors)
		return errors
	file.store_string(JSON.stringify(payload, "  ", false, true))
	file.close()
	_clear_errors()
	_set_action("已保存：%s" % target)
	return errors


# ---------------------------------------------------------------------------
# 每帧推进：只消费 BufferedPlayback
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	_ui_elapsed += delta

	if phase in ["loading", "playing", "paused", "buffering"]:
		var was_loading := phase == "loading"
		var started := Time.get_ticks_usec()
		var packets: Array[Dictionary] = player.advance(delta)
		_record_advance_sample(Time.get_ticks_usec() - started)
		var status := String(player.get_status())
		if not packets.is_empty() or (was_loading and status != "loading"):
			_sync_snapshot(false)
		for packet in packets:
			_ingest_packet(packet)

		var previous_phase := phase
		_apply_player_status(status)
		if phase != previous_phase:
			_update_controls()
			_refresh_status()
			if phase == "finished":
				_sync_snapshot(true)

	if _ui_elapsed >= UI_INTERVAL:
		_ui_elapsed = 0.0
		_refresh_status()
		_refresh_info()
		_refresh_diagnostics()
		_refresh_events()


func _apply_player_status(status: String) -> void:
	match status:
		"loading", "playing", "paused", "buffering":
			phase = status
		"finished":
			phase = "finished"
			_result = String(player.get_result())
		"error":
			phase = "error"
			_show_errors(player.get_errors())
		_:
			pass


func _sync_snapshot(force: bool) -> bool:
	if player == null:
		return false
	var current: Dictionary = player.snapshot()
	if current.is_empty():
		return false
	var tick_value := int(current.get("tick", 0))
	if not force and tick_value == _shown_tick:
		return false
	snapshot = current
	_shown_tick = tick_value
	_refresh_board()
	return true


func _ingest_packet(packet: Dictionary) -> void:
	var packet_events: Array = packet.get("events", [])
	for raw_event in packet_events:
		var event: Dictionary = raw_event
		_events.append(_format_event(event))
	while _events.size() > EVENT_LIMIT:
		_events.pop_front()


func _format_event(event: Dictionary) -> String:
	var tick_value := int(event.get("tick", 0))
	var event_type := String(event.get("type", ""))
	match event_type:
		"attack":
			return "t%d 攻击 %s → %s（%s）" % [
				tick_value,
				String(event.get("source_id", "")),
				String(event.get("target_id", "")),
				String(event.get("kind", ""))
			]
		"hit":
			var target := String(event.get("target_id", ""))
			if target.is_empty():
				return "t%d 范围命中（%s）" % [tick_value, String(event.get("kind", ""))]
			return "t%d 命中 %s → %s（%s）" % [
				tick_value,
				String(event.get("source_id", "")),
				target,
				String(event.get("kind", ""))
			]
		"projectile_spawn":
			return "t%d 弹体 %s：%s → %s" % [
				tick_value,
				String(event.get("kind", "")),
				String(event.get("source_id", "")),
				String(event.get("target_id", ""))
			]
		"damage":
			return "t%d 伤害 %s -%.1f（来自 %s）" % [
				tick_value,
				String(event.get("target_id", "")),
				float(event.get("amount", 0.0)),
				String(event.get("source_id", ""))
			]
		"death":
			return "t%d 阵亡 %s" % [tick_value, String(event.get("unit_id", ""))]
		"result":
			return "t%d 结果：%s" % [tick_value, _result_text(String(event.get("result", "")))]
		_:
			return "t%d %s" % [tick_value, event_type]


# ---------------------------------------------------------------------------
# 编辑与数据辅助
# ---------------------------------------------------------------------------

func _require_preparing() -> Array[String]:
	var errors: Array[String] = []
	if data.is_empty():
		errors.append("尚未加载配置")
	elif phase != "preparing":
		errors.append("战斗进行中，重置后才能编辑")
	return errors


func _validate_placements(placements: Array) -> Array[String]:
	var errors: Array[String] = []
	if data.is_empty():
		errors.append("尚未加载配置")
		return errors
	var map_data: Dictionary = data.get("map", {})
	var classes: Dictionary = data.get("classes", {})
	var options: Dictionary = data.get("options", {})
	var max_units := int(options.get("max_units", 4))
	for message in Config.validate_deployment(map_data, placements, max_units, classes):
		errors.append(String(message))
	return errors


func _after_edit(message: String) -> void:
	_clear_errors()
	snapshot = _build_preview_snapshot()
	_shown_tick = -1
	_set_action(message)
	_refresh_board()
	_refresh_status()
	_refresh_info()
	_refresh_diagnostics()
	_update_controls()


func _placement_at(cell: Vector2i) -> Dictionary:
	var placements: Array = data.get("placements", [])
	for raw_placement in placements:
		var placement: Dictionary = raw_placement
		var position: Vector2 = placement.get("position", Vector2.ZERO)
		if _cell_of(position) == cell:
			return placement
	return {}


func _index_of_cell(placements: Array, cell: Vector2i) -> int:
	for index in placements.size():
		var placement: Dictionary = placements[index]
		var position: Vector2 = placement.get("position", Vector2.ZERO)
		if _cell_of(position) == cell:
			return index
	return -1


func _cell_of(position: Vector2) -> Vector2i:
	return Vector2i(int(floor(position.x)), int(floor(position.y)))


func _make_unit_id(team: String, class_id: String, placements: Array) -> String:
	var existing: Dictionary = {}
	for raw_placement in placements:
		var placement: Dictionary = raw_placement
		existing[String(placement.get("id", ""))] = true
	var number := 1
	var candidate := "%s_%s_%d" % [team, class_id, number]
	while existing.has(candidate):
		number += 1
		candidate = "%s_%s_%d" % [team, class_id, number]
	return candidate


func _build_preview_snapshot() -> Dictionary:
	var units: Array = []
	var classes: Dictionary = data.get("classes", {})
	var placements: Array = data.get("placements", [])
	for raw_placement in placements:
		var placement: Dictionary = raw_placement
		var class_id := String(placement.get("class_id", ""))
		var definition: Dictionary = {}
		if classes.has(class_id):
			var raw_definition = classes[class_id]
			if typeof(raw_definition) == TYPE_DICTIONARY:
				definition = raw_definition
		var max_hp := float(definition.get("hp", 0.0))
		var body_size: Vector2 = placement.get("body_size", definition.get("body_size", Config.DEFAULT_BODY_SIZE))
		var move_speed := float(definition.get("move_speed", 0.0))
		var hurt_shape := String(placement.get("hurt_shape", definition.get("hurt_shape", "circle")))
		var hurt_radius := float(placement.get("hurt_radius", definition.get("hurt_radius", 0.0)))
		var position: Vector2 = placement.get("position", Vector2.ZERO)
		units.append({
			"id": String(placement.get("id", "")),
			"team": String(placement.get("team", "")),
			"class_id": class_id,
			"position": position,
			"body_size": body_size,
			"hurt_shape": hurt_shape,
			"hurt_radius": hurt_radius,
			"hp": max_hp,
			"max_hp": max_hp,
			"range": float(definition.get("range", 0.0)),
			"fixed": move_speed <= 0.0,
			"target_id": "",
			"phase": "idle"
		})
	return {
		"random_seed": _options_seed(),
		"target_epsilon": float(data.get("options", {}).get("target_epsilon", 1e-5)),
		"tick": 0,
		"time": 0.0,
		"status": "preparing",
		"result": "",
		"units": units,
		"projectiles": []
	}


func _to_plain(value: Variant) -> Variant:
	match typeof(value):
		TYPE_VECTOR2:
			var vector: Vector2 = value
			return [vector.x, vector.y]
		TYPE_VECTOR2I:
			var vector_i: Vector2i = value
			return [vector_i.x, vector_i.y]
		TYPE_DICTIONARY:
			var source: Dictionary = value
			var output: Dictionary = {}
			for key in source.keys():
				output[String(key)] = _to_plain(source[key])
			return output
		TYPE_ARRAY:
			var items: Array = value
			var output_list: Array = []
			for item in items:
				output_list.append(_to_plain(item))
			return output_list
		_:
			return value


func _options_seed() -> int:
	if data.is_empty():
		return 0
	var options: Dictionary = data.get("options", {})
	return int(options.get("random_seed", 0))


func _options_max_units() -> int:
	if data.is_empty():
		return 4
	var options: Dictionary = data.get("options", {})
	return int(options.get("max_units", 4))


func _sync_seed_from_ui() -> void:
	if data.is_empty() or _seed_spin == null:
		return
	var options: Dictionary = data.get("options", {})
	options["random_seed"] = int(_seed_spin.value)
	data["options"] = options


func _close_player() -> void:
	if player != null:
		player.close()


# ---------------------------------------------------------------------------
# 点击与输入
# ---------------------------------------------------------------------------

func _on_unit_clicked(id: String) -> void:
	_selected_id = id
	_refresh_board()
	_refresh_info()


func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if phase != "preparing":
		if button == MOUSE_BUTTON_RIGHT:
			_show_errors(_one_error("战斗进行中，重置后才能编辑"))
		return
	if button == MOUSE_BUTTON_RIGHT:
		remove_unit(cell)
		return
	if button != MOUSE_BUTTON_LEFT:
		return

	var occupant := _placement_at(cell)
	if not occupant.is_empty():
		_selected_id = String(occupant.get("id", ""))
		_refresh_board()
		_refresh_info()
		return
	if not _selected_id.is_empty():
		move_unit(_selected_id, cell)
		return
	var team_index := clampi(_team_option.selected, 0, TEAM_IDS.size() - 1)
	var class_index := clampi(_class_option.selected, 0, CLASS_IDS.size() - 1)
	place_unit(cell, String(TEAM_IDS[team_index]), String(CLASS_IDS[class_index]))


func _on_preset_selected(index: int) -> void:
	if index < 0 or index >= PRESETS.size():
		if _preset_index >= 0:
			_preset_option.select(_preset_index)
		else:
			_preset_option.select(PRESETS.size())
		return
	var previous := _preset_index
	var errors: Array[String] = load_fixture(String(PRESETS[index]["path"]))
	if not errors.is_empty():
		if previous >= 0:
			_preset_option.select(previous)
		else:
			_preset_option.select(PRESETS.size())


func _on_seed_changed(value: float) -> void:
	if phase != "preparing" or data.is_empty():
		return
	var options: Dictionary = data.get("options", {})
	options["random_seed"] = int(value)
	data["options"] = options
	_set_action("随机种子：%d" % int(value))


func _on_load_file_selected(path: String) -> void:
	load_fixture(path)


func _on_save_file_selected(path: String) -> void:
	save_fixture(path)


# ---------------------------------------------------------------------------
# 界面构建
# ---------------------------------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	_main_panel = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 8)
	margin.add_child(root_box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_box.add_child(header)
	var title := Label.new()
	title.text = "独立战斗台 · v28 有界播放缓冲"
	title.add_theme_font_size_override("font_size", 19)
	header.add_child(title)
	for entry in [{"text": "PvE 关卡测试", "editor": false}, {"text": "PvE 关卡编辑", "editor": true}]:
		var mode_button := Button.new()
		mode_button.text = String(entry.text)
		mode_button.pressed.connect(open_pve_tool.bind(bool(entry.editor)))
		header.add_child(mode_button)
		_pve_buttons.append(mode_button)
	var v2_menu := MenuButton.new()
	v2_menu.text = "PvE v2"
	v2_menu.name = "PveV2Menu"
	v2_menu.get_popup().add_item("新版关卡测试", 0)
	v2_menu.get_popup().add_item("新版关卡编辑", 1)
	v2_menu.get_popup().id_pressed.connect(func(id: int): open_pve_tool(id == 1, true))
	header.add_child(v2_menu)
	_pve_buttons.append(v2_menu)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(header_spacer)
	_status_label = Label.new()
	_status_label.custom_minimum_size = Vector2(280, 0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_status_label)

	var toolbar := HBoxContainer.new()
	toolbar.add_theme_constant_override("separation", 8)
	root_box.add_child(toolbar)
	toolbar.add_child(_make_label("预设"))
	_preset_option = OptionButton.new()
	for preset in PRESETS:
		_preset_option.add_item(String(preset["label"]))
	_preset_option.add_item("外部配置…")
	_preset_option.item_selected.connect(_on_preset_selected)
	toolbar.add_child(_preset_option)

	_load_button = Button.new()
	_load_button.text = "加载 JSON…"
	_load_button.pressed.connect(_open_load_dialog)
	toolbar.add_child(_load_button)
	_save_button = Button.new()
	_save_button.text = "另存 JSON…"
	_save_button.pressed.connect(_open_save_dialog)
	toolbar.add_child(_save_button)
	_map_editor_button = Button.new()
	_map_editor_button.text = "编辑地图…"
	_map_editor_button.pressed.connect(open_map_editor)
	toolbar.add_child(_map_editor_button)

	toolbar.add_child(_make_label("种子"))
	_seed_spin = SpinBox.new()
	_seed_spin.min_value = 0
	_seed_spin.max_value = 2147483647
	_seed_spin.step = 1
	_seed_spin.custom_minimum_size = Vector2(132, 0)
	_seed_spin.value_changed.connect(_on_seed_changed)
	toolbar.add_child(_seed_spin)

	toolbar.add_child(_make_label("阵营"))
	_team_option = OptionButton.new()
	for label in TEAM_LABELS:
		_team_option.add_item(String(label))
	toolbar.add_child(_team_option)
	toolbar.add_child(_make_label("职业"))
	_class_option = OptionButton.new()
	for label in CLASS_LABELS:
		_class_option.add_item(String(label))
	toolbar.add_child(_class_option)

	_preset_note_label = Label.new()
	_preset_note_label.add_theme_font_size_override("font_size", 12)
	_preset_note_label.add_theme_color_override("font_color", Color(0.62, 0.73, 0.82))
	_preset_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_box.add_child(_preset_note_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root_box.add_child(body)

	board = BoardScript.new()
	board.custom_minimum_size = Vector2(760, 550)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(board)
	board.connect("cell_clicked", _on_cell_clicked)
	board.connect("unit_clicked", _on_unit_clicked)

	var side_scroll := ScrollContainer.new()
	side_scroll.custom_minimum_size = Vector2(340, 0)
	side_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(side_scroll)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(322, 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	side_scroll.add_child(side)

	_error_label = Label.new()
	_error_label.add_theme_font_size_override("font_size", 12)
	_error_label.add_theme_color_override("font_color", Color(0.96, 0.52, 0.52))
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.visible = false
	side.add_child(_error_label)

	_selected_label = _add_side_section(side, "选中单位")
	_diagnostics_label = _add_side_section(side, "诊断（10 Hz 刷新）")
	_events_label = _add_side_section(side, "事件（最近 10 条）")
	var help_label := _add_side_section(side, "操作")
	help_label.text = "T 坦克 / W 战士 / M 法师 / A 射手\n左键点单位：选中；再点空格：移动。\n左键点空格：放置下拉框单位。\n右键单位：删除（仅准备阶段）。\n开始后不可编辑；重置保留当前布阵与种子。"

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	root_box.add_child(footer)
	_begin_button = Button.new()
	_begin_button.text = "开始战斗"
	_begin_button.pressed.connect(_on_begin_pressed)
	footer.add_child(_begin_button)
	_pause_button = Button.new()
	_pause_button.text = "暂停"
	_pause_button.pressed.connect(_on_pause_pressed)
	footer.add_child(_pause_button)
	_step_button = Button.new()
	_step_button.text = "单步"
	_step_button.pressed.connect(_on_step_pressed)
	footer.add_child(_step_button)
	_reset_button = Button.new()
	_reset_button.text = "重置"
	_reset_button.pressed.connect(_on_reset_pressed)
	footer.add_child(_reset_button)
	var ranges := CheckBox.new()
	ranges.text = "选中单位射程"
	ranges.toggled.connect(func(value: bool): board.set("show_ranges", value))
	footer.add_child(ranges)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)
	_action_label = Label.new()
	_action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action_label.add_theme_font_size_override("font_size", 12)
	_action_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_action_label)

	_load_dialog = FileDialog.new()
	_load_dialog.title = "加载战斗配置 JSON"
	_load_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_load_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_load_dialog.filters = PackedStringArray(["*.json ; JSON 配置"])
	_load_dialog.current_dir = ProjectSettings.globalize_path(FIXTURE_DIR)
	_load_dialog.file_selected.connect(_on_load_file_selected)
	add_child(_load_dialog)

	_save_dialog = FileDialog.new()
	_save_dialog.title = "另存战斗配置 JSON"
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.filters = PackedStringArray(["*.json ; JSON 配置"])
	_save_dialog.current_dir = ProjectSettings.globalize_path("user://")
	_save_dialog.current_file = "battle_lab_edited.json"
	_save_dialog.file_selected.connect(_on_save_file_selected)
	add_child(_save_dialog)


func _add_side_section(parent: VBoxContainer, heading: String) -> Label:
	parent.add_child(HSeparator.new())
	var title := Label.new()
	title.text = heading
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.70, 0.85, 0.95))
	parent.add_child(title)
	var content := Label.new()
	content.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_theme_font_size_override("font_size", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(content)
	return content


func _make_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	return label


func _open_load_dialog() -> void:
	if _load_dialog == null:
		return
	_load_dialog.popup_centered_ratio(0.75)


func _open_save_dialog() -> void:
	if _save_dialog == null:
		return
	_save_dialog.popup_centered_ratio(0.75)


func _on_begin_pressed() -> void:
	begin_battle()


func _on_pause_pressed() -> void:
	if phase == "paused":
		pause_battle(false)
	else:
		pause_battle(true)


func _on_step_pressed() -> void:
	single_step()


func _on_reset_pressed() -> void:
	reset_battle()


# ---------------------------------------------------------------------------
# 界面刷新
# ---------------------------------------------------------------------------

func _refresh_status() -> void:
	if _status_label == null:
		return
	var parts: Array[String] = []
	parts.append(String(PHASE_LABELS.get(phase, phase)))
	if phase == "playing":
		parts.append("1×")
	if phase == "finished":
		parts.append(_result_text(_result))
	parts.append("tick %d" % int(snapshot.get("tick", 0)))
	_status_label.text = _join_text(parts, " · ")
	if phase == "error":
		_status_label.add_theme_color_override("font_color", Color(0.96, 0.52, 0.52))
	elif phase == "finished":
		_status_label.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	else:
		_status_label.add_theme_color_override("font_color", Color(0.86, 0.92, 0.96))
	if _action_label != null:
		_action_label.text = _action_text


func _refresh_controls() -> void:
	if _begin_button == null:
		return
	var preparing := phase == "preparing"
	_begin_button.disabled = not preparing
	_pause_button.disabled = not (phase in ["loading", "playing", "buffering", "paused"])
	_pause_button.text = "继续" if phase == "paused" else "暂停"
	_step_button.disabled = phase != "paused"
	_reset_button.disabled = false
	_preset_option.disabled = not preparing
	_team_option.disabled = not preparing
	_class_option.disabled = not preparing
	_seed_spin.editable = preparing
	_save_button.disabled = not preparing
	_map_editor_button.disabled = not preparing or _map_editor != null
	for button in _pve_buttons:
		button.disabled = not preparing or _map_editor != null or _pve_tool != null
	_load_button.disabled = false


func _update_controls() -> void:
	_refresh_controls()


func _refresh_info() -> void:
	if _selected_label == null:
		return
	if data.is_empty():
		_selected_label.text = "尚未加载配置。"
		return
	if _selected_id.is_empty():
		_selected_label.text = "未选择单位。\n左键点击单位选中；再点空格移动。"
		return
	var unit := _find_selected_unit()
	if unit.is_empty():
		_selected_label.text = "已选择 %s（当前快照中不存在）。" % _selected_id
		return
	var class_id := String(unit.get("class_id", ""))
	var class_index := CLASS_IDS.find(class_id)
	var class_label := class_id
	if class_index >= 0:
		class_label = String(CLASS_LABELS[class_index])
	var team := String(unit.get("team", ""))
	var team_index := TEAM_IDS.find(team)
	var team_name := team
	if team_index >= 0:
		team_name = String(TEAM_LABELS[team_index])
	var definition: Dictionary = {}
	var classes: Dictionary = data.get("classes", {})
	if classes.has(class_id):
		var raw_definition = classes[class_id]
		if typeof(raw_definition) == TYPE_DICTIONARY:
			definition = raw_definition
	var hp := float(unit.get("hp", definition.get("hp", 0.0)))
	var max_hp := float(unit.get("max_hp", definition.get("hp", 0.0)))
	var target := String(unit.get("target_id", ""))
	if target.is_empty():
		target = "无"
	var unit_phase := String(unit.get("phase", "idle"))
	if phase == "preparing":
		unit_phase = "preparing"
	var position: Vector2 = unit.get("position", Vector2.ZERO)
	var cell := _cell_of(position)
	var lines: Array[String] = [
		"ID：%s" % _selected_id,
		"阵营：%s" % team_name,
		"职业：%s（%s）" % [class_label, class_id],
		"生命：%.0f / %.0f" % [hp, max_hp],
		"目标：%s" % target,
		"阶段：%s" % unit_phase,
		"格子：(%d, %d)" % [cell.x, cell.y]
	]
	_selected_label.text = _join_text(lines, "\n")


func _find_selected_unit() -> Dictionary:
	if phase == "preparing":
		var placements: Array = data.get("placements", [])
		for raw_placement in placements:
			var placement: Dictionary = raw_placement
			if String(placement.get("id", "")) == _selected_id:
				return placement
	var units: Array = snapshot.get("units", [])
	for raw_unit in units:
		var unit: Dictionary = raw_unit
		if String(unit.get("id", "")) == _selected_id:
			return unit
	return {}


func _refresh_diagnostics() -> void:
	if _diagnostics_label == null:
		return
	var queued := 0
	var prefill := PREFILL_TICKS
	var capacity := CAPACITY_TICKS
	var underflow := 0
	var budget := 0
	if player != null and phase != "preparing":
		var stats: Dictionary = player.get_stats()
		var producer: Dictionary = stats.get("producer", {})
		queued = int(producer.get("queued_ticks", 0))
		prefill = int(producer.get("prefill_ticks", PREFILL_TICKS))
		capacity = int(producer.get("capacity_ticks", CAPACITY_TICKS))
		underflow = int(stats.get("underflow_count", 0))
		budget = int(stats.get("budget_limited_calls", 0))
	var lines: Array[String] = [
		"帧率：%d FPS" % Engine.get_frames_per_second(),
		"显示：%.2f s · tick %d" % [float(snapshot.get("time", 0.0)), int(snapshot.get("tick", 0))],
		"队列：%d 个包 · 预填充 %d / 容量 %d" % [queued, prefill, capacity],
		"欠载：%d 次 · 单次预算限制：%d 次" % [underflow, budget],
		_advance_stats_text(),
		"耗时口径：消费者 advance，不含后台核心"
	]
	_diagnostics_label.text = _join_text(lines, "\n")


func _refresh_events() -> void:
	if _events_label == null:
		return
	if _events.is_empty():
		_events_label.text = "（尚无事件）"
	else:
		_events_label.text = _join_text(_events, "\n")


func _record_advance_sample(microseconds: int) -> void:
	_advance_us.append(maxi(0, microseconds))
	while _advance_us.size() > ADVANCE_SAMPLE_LIMIT:
		_advance_us.pop_front()


func _advance_stats_text() -> String:
	if _advance_us.is_empty():
		return "消费者耗时（最近 120 次）：—"
	var values: Array[int] = []
	for sample in _advance_us:
		values.append(sample)
	values.sort()
	var total := 0
	for value in values:
		total += value
	var mean := int(round(float(total) / float(values.size())))
	var p95_index := clampi(int(ceil(float(values.size()) * 0.95)) - 1, 0, values.size() - 1)
	return "消费者耗时（最近 120 次）：均值 %d µs · P95 %d µs · 最大 %d µs" % [
		mean,
		values[p95_index],
		values[values.size() - 1]
	]


func _refresh_board() -> void:
	if board == null:
		return
	if phase == "preparing" and not data.is_empty():
		board.call("set_classes", data.get("classes", {}))
	board.call(
		"set_view",
		data.get("map", {}),
		snapshot,
		data.get("placements", []),
		phase == "preparing",
		_selected_id
	)


func _update_preset_selection(path: String) -> void:
	_preset_index = -1
	for index in PRESETS.size():
		if String(PRESETS[index]["path"]) == path:
			_preset_index = index
			break
	if _preset_index >= 0:
		_preset_option.select(_preset_index)
	else:
		_preset_option.select(PRESETS.size())
	var note := ""
	if _preset_index >= 0:
		note = String(PRESETS[_preset_index]["note"])
	else:
		note = "外部配置：%s" % path.get_file()
	if _is_stress_fixture():
		note = "压力配置：100000 HP / 0 伤害，仅用于性能观察。"
	_preset_note_label.text = note


func _is_stress_fixture() -> bool:
	var classes: Dictionary = data.get("classes", {})
	for class_id in classes.keys():
		var raw_definition = classes[class_id]
		if typeof(raw_definition) != TYPE_DICTIONARY:
			continue
		var definition: Dictionary = raw_definition
		if float(definition.get("hp", 0.0)) >= 100000.0 and absf(float(definition.get("damage", 0.0))) <= 1e-9:
			return true
	return false


func _result_text(value: String) -> String:
	match value:
		"red":
			return "红方胜利"
		"blue":
			return "蓝方胜利"
		"draw":
			return "平局"
		_:
			return "已结束" if value.is_empty() else value


func _show_errors(messages: Array) -> void:
	if _error_label == null:
		return
	var text := _join_text(messages, "\n")
	_error_label.text = text
	_error_label.visible = not text.is_empty()
	if not text.is_empty():
		_set_action("操作失败")


func _clear_errors() -> void:
	if _error_label == null:
		return
	_error_label.text = ""
	_error_label.visible = false


func _one_error(message: String) -> Array[String]:
	var errors: Array[String] = [message]
	return errors


func _set_action(message: String) -> void:
	_action_text = message
	if _action_label != null:
		_action_label.text = message


func _join_text(items: Array, separator: String) -> String:
	var output := ""
	for index in items.size():
		if index > 0:
			output += separator
		output += String(items[index])
	return output


## The editor is a detached draft; only a validated Apply replaces the lab data.
func open_map_editor() -> Array[String]:
	if phase != "preparing":
		return ["请先重置战斗，再编辑地图"]
	if _map_editor != null: return []
	var map_size: Dictionary = data.get("map", {})
	if int(map_size.get("width", 0)) > 32 or int(map_size.get("height", 0)) > 32:
		var size_errors: Array[String] = ["此编辑器支持1–32格地图，当前地图不会被自动裁剪。"]
		_show_errors(size_errors)
		return size_errors
	_sync_seed_from_ui()
	var editor_script = load("res://tools/battle_lab/ui/map_editor.gd")
	if editor_script == null: return ["地图编辑器无法加载"]
	_map_editor = editor_script.new()
	_map_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_editor.z_index = 10
	_map_editor.apply_requested.connect(_on_editor_apply)
	_map_editor.back_requested.connect(close_map_editor)
	add_child(_map_editor)
	_map_editor.open_document(data)
	_main_panel.hide()
	_update_controls()
	return []

func close_map_editor() -> void:
	if _map_editor != null:
		_map_editor.queue_free()
		_map_editor = null
	if _main_panel != null: _main_panel.show()
	_update_controls()

func apply_map_document(document: Dictionary) -> Array[String]:
	var errors: Array[String] = Documents.validate_document(document)
	if not errors.is_empty():
		_show_errors(errors)
		return errors
	var normalized: Dictionary = Config.normalize(Documents.to_plain(document))
	_adopt_data(normalized.data)
	return []

func _on_editor_apply(document: Dictionary) -> void:
	if apply_map_document(document).is_empty(): close_map_editor()


## PvE tools own detached level documents; returning preserves the red/blue draft.
func open_pve_tool(editor: bool = false, version2: bool = false) -> Array[String]:
	if phase != "preparing" or _map_editor != null:
		return ["请先重置战斗并关闭地图编辑器，再打开 PvE 工具。"]
	if _pve_tool != null: return []
	var path := "res://tools/battle_lab/pve/pve_editor.gd" if editor else "res://tools/battle_lab/pve/pve_tester.gd"
	if version2:
		path = "res://tools/battle_lab/pve_v2/pve_v2_editor.gd" if editor else "res://tools/battle_lab/pve_v2/pve_v2_tester.gd"
	var script = load(path)
	if script == null:
		var errors: Array[String] = ["无法加载 PvE 工具，请查看日志。"]
		_show_errors(errors)
		return errors
	_sync_seed_from_ui()
	_pve_tool = script.new()
	_pve_tool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pve_tool.z_index = 20
	_pve_tool.back_requested.connect(close_pve_tool)
	_pve_closing = false
	add_child(_pve_tool)
	if _pve_tool.has_method("set_back_available"):
		_pve_tool.set_back_available(true)
	if editor:
		_pve_old_auto_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_on_pve_window_close)
	preload("res://scripts/views/tool_window.gd").configure(self, Vector2i(1280, 850), Vector2i(1150, 740))
	_main_panel.hide()
	_update_controls()
	return []


func close_pve_tool() -> void:
	if get_window().close_requested.is_connected(_on_pve_window_close):
		get_window().close_requested.disconnect(_on_pve_window_close)
		get_tree().auto_accept_quit = _pve_old_auto_quit
	if _pve_tool != null:
		remove_child(_pve_tool)
		_pve_tool.queue_free()
		_pve_tool = null
	if _pve_closing:
		get_tree().quit()
		return
	get_window().title = "战斗测试台 · v28 + 地图编辑"
	_main_panel.show()
	_update_controls()


func _on_pve_window_close() -> void:
	if _pve_tool != null and _pve_tool.has_method("request_back"):
		_pve_closing = true
		_pve_tool.request_back()
		var waiting := false
		if _pve_tool != null:
			for dialog in _pve_tool.find_children("*", "ConfirmationDialog", true, false):
				if dialog.visible:
					waiting = true
					dialog.canceled.connect(func(): _pve_closing = false, CONNECT_ONE_SHOT)
		if not waiting: _pve_closing = false
