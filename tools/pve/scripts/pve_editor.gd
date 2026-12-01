extends Control
## PvE 关卡编辑器。
##
## 由 Codex 提供的 tools/pve/scenes/pve_editor.tscn 挂载本脚本；所有子节点都在代码里动态创建，
## 因此不依赖场景中的任何固定节点名（只依赖自身是 Control）。
##
## 数据层 tools/pve/scripts/pve_level.gd 与预览 UI tools/pve/scripts/pve_tester.gd 都按契约惰性加载：
## 文件不存在时编辑器其余部分照常构建，只有校验 / 保存 / 打开 / 预览降级并给出可见原因。
## 本脚本绝不创建、写入或修改那两个文件，也绝不访问真实玩家存档：
## 唯一的写盘路径是用户通过 JSON 文件对话框显式选择、再交给数据层 save_level() 的路径。
##
## 棋盘复用 tools/battle_lab/legacy/board_view.gd 的公开 API：
## configure / set_placements / set_battle_snapshot / set_debug_enabled / set_editable /
## add_effect / clear_effects，以及信号 cell_clicked(cell, button) / unit_dragged(unit_id, cell)。

const BoardViewScript = preload("res://tools/battle_lab/legacy/board_view.gd")

const LEVEL_PATH := "res://tools/pve/scripts/pve_level.gd"
const TESTER_PATH := "res://tools/pve/scripts/pve_tester.gd"

const SCHEMA_VERSION := 1
const MAP_MIN := 1
const MAP_MAX := 32
const MAX_UNITS_MIN := 1
const MAX_UNITS_MAX := 12
const REVIVES_MIN := 0
const REVIVES_MAX := 20
const TIMEOUT_MAX := 3600.0
const REVIVE_DELAY_MAX := 3600.0
const MAX_ENEMIES := 512
const SEED_LIMIT := 9007199254740991
const MAX_VISIBLE_ERRORS := 24
const MAX_DIALOG_ERRORS := 30

## 与 BoardView.PADDING 一致：棋盘几何只由 board.size、padding 与地图尺寸决定，
## 拖动绘制需要把鼠标坐标换算成格子，因此这里镜像同一套公式（不调用对方私有成员）。
const BOARD_PADDING := 8.0

const CLASS_ORDER := ["tank", "warrior", "mage", "archer"]
const CLASS_NAMES := {
	"tank": "坦克 tank",
	"warrior": "战士 warrior",
	"mage": "法师 mage",
	"archer": "射手 archer",
}

## 与 BattleConfig.classes() 同形的职业默认数值（仅用于「新增模板 / 重置数值」的起点）。
## 谁更权威？pve_level.validate() 才是权威，这里只是避免新模板一出生就缺字段。
const DEFAULT_STATS := {
	"tank": {
		"hp": 300.0, "damage": 12.0, "attack_interval": 1.2, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "move_speed": 1.5, "radius": 0.3, "projectile_speed": 0.0, "aoe_radius": 0.0,
	},
	"warrior": {
		"hp": 180.0, "damage": 30.0, "attack_interval": 1.2, "range": 0.15, "windup": 0.0,
		"backswing": 0.15, "move_speed": 1.5, "radius": 0.3, "projectile_speed": 0.0, "aoe_radius": 0.0,
	},
	"mage": {
		"hp": 100.0, "damage": 35.0, "attack_interval": 1.8, "range": 2.5, "windup": 0.3,
		"backswing": 0.2, "move_speed": 1.5, "radius": 0.3, "projectile_speed": 5.0, "aoe_radius": 0.8,
	},
	"archer": {
		"hp": 100.0, "damage": 28.0, "attack_interval": 1.2, "range": 3.5, "windup": 0.2,
		"backswing": 0.15, "move_speed": 1.5, "radius": 0.3, "projectile_speed": 7.0, "aoe_radius": 0.0,
	},
}

const STAT_SPECS := [
	{"key": "hp", "label": "生命 hp", "min": 0.0, "max": 99999.0},
	{"key": "damage", "label": "伤害 damage", "min": 0.0, "max": 99999.0},
	{"key": "attack_interval", "label": "攻击间隔 attack_interval", "min": 0.01, "max": 20.0},
	{"key": "range", "label": "射程 range", "min": 0.0, "max": 20.0},
	{"key": "windup", "label": "前摇 windup", "min": 0.0, "max": 20.0},
	{"key": "backswing", "label": "后摇 backswing", "min": 0.0, "max": 20.0},
	{"key": "move_speed", "label": "移速 move_speed", "min": 0.01, "max": 20.0},
	{"key": "radius", "label": "半径 radius", "min": 0.01, "max": 0.5},
	{"key": "projectile_speed", "label": "弹速 projectile_speed", "min": 0.0, "max": 50.0},
	{"key": "aoe_radius", "label": "AOE 半径 aoe_radius", "min": 0.0, "max": 20.0},
]

const RULE_DEFAULTS := {
	"max_units": 4,
	"timeout": 120.0,
	"revives": 2,
	"revive_delay": 5.0,
	"default_seed": 0,
}

const RULE_SPECS := [
	{"key": "max_units", "label": "最大上阵 max_units", "int": true, "min": 1.0, "max": 12.0},
	{"key": "timeout", "label": "时限 timeout（秒）", "int": false, "min": 0.01, "max": 3600.0},
	{"key": "revives", "label": "复活次数 revives", "int": true, "min": 0.0, "max": 20.0},
	{"key": "revive_delay", "label": "复活延迟 revive_delay（秒）", "int": false, "min": 0.0, "max": 3600.0},
	{"key": "default_seed", "label": "默认种子 default_seed", "int": true, "min": -SEED_LIMIT, "max": SEED_LIMIT},
]

const TEXT_COLOR_TITLE := Color("e8eef5")
const TEXT_COLOR_BODY := Color("c9d6e2")
const TEXT_COLOR_MUTED := Color("8fa3b8")
const TEXT_COLOR_LABEL := Color("9fb0c2")
const TEXT_COLOR_WARN := Color("ffb454")
const TEXT_COLOR_ERROR := Color("ff7b72")
const TEXT_COLOR_OK := Color("6dd36d")
const TEXT_COLOR_ACCENT := Color("ffd166")

## 惰性加载的数据层脚本（GDScript 资源，静态 API 从这里调用）。
var _level_api = null
var _level_methods: Array = []
var _api_error := ""
var _fallback_used := false

## 惰性加载的 Tester UI 脚本。
var _tester_script = null
var _tester = null

var _doc: Dictionary = {}
var _current_path := ""
var _dirty := false
var _using_fallback := false
var _syncing := false
var _validation_scheduled := false
var _validation_ok := false
var _notices: Array[String] = []

var _selected_template_id := ""
var _selected_spawn: Dictionary = {}

var _painting := false
var _paint_value := 1
var _paint_last_cell := Vector2i(-1, -1)

var _dialogs: Array = []
var _file_dialog: FileDialog = null
var _file_mode := "open"

var _root: HBoxContainer = null
var _board = null
var _board_hint: Label = null
var _board_footer: Label = null
var _form_scroll: ScrollContainer = null
var _form_box: VBoxContainer = null

var _title_label: Label = null
var _dirty_label: Label = null
var _path_label: Label = null
var _status_label: Label = null
var _banner_row: HBoxContainer = null
var _banner_label: Label = null
var _api_retry_button: Button = null
var _notice_label: Label = null
var _validation_label: Label = null

var _new_button: Button = null
var _open_button: Button = null
var _save_button: Button = null
var _save_as_button: Button = null
var _preview_button: Button = null
var _preview_hint: Label = null

var _meta_section: VBoxContainer = null
var _rules_section: VBoxContainer = null
var _map_section: VBoxContainer = null
var _template_section: VBoxContainer = null
var _spawn_section: VBoxContainer = null

var _id_edit: LineEdit = null
var _name_edit: LineEdit = null
var _desc_edit: TextEdit = null
var _width_spin: SpinBox = null
var _height_spin: SpinBox = null
var _map_hint: Label = null

var _previous_auto_quit := true
var _handles_window_close := false
var _seed_rule_edit: LineEdit = null
var _rule_numeric: Array = []
var _stat_numeric: Array = []
var _spawn_numeric: Array = []

var _template_option: OptionButton = null
var _template_id_edit: LineEdit = null
var _class_option: OptionButton = null
var _template_refs_label: Label = null

var _spawn_rows: Array = []
var _row_style_normal: StyleBoxFlat = null
var _row_style_selected: StyleBoxFlat = null
var _template_rebuild_pending := false
var _spawn_rebuild_pending := false

var _pending_resize := Vector2i(0, 0)


# --------------------------------------------------------------------------
# 生命周期
# --------------------------------------------------------------------------

func _enter_tree() -> void:
	preload("res://scripts/views/shared/shell/tool_window.gd").configure(self, Vector2i(1600, 900))


func _ready() -> void:
	get_window().title = "PvE 关卡编辑器"
	if get_parent() == get_tree().root:
		_previous_auto_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_on_window_close_requested)
		_handles_window_close = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_data_layer()
	_load_tester_script()
	_build_ui()
	if _doc.is_empty():
		_do_new_document()
	else:
		_rebuild_form()
		_refresh_board()
		_refresh_titles()
		_schedule_validation()
	_apply_readiness()


func _exit_tree() -> void:
	if _handles_window_close:
		var window := get_window()
		if window.close_requested.is_connected(_on_window_close_requested):
			window.close_requested.disconnect(_on_window_close_requested)
		get_tree().auto_accept_quit = _previous_auto_quit


func _on_window_close_requested() -> void:
	if _dialog_open(): return
	var was_dirty := _dirty
	var before := _doc.duplicate(true)
	var pending_errors := _flush_pending_edits()
	_dirty = was_dirty or not pending_errors.is_empty() or _doc != before
	if _dirty:
		_ask_confirm("关闭编辑器？", "当前关卡有未保存的修改。取消后可先保存，再关闭。", "放弃修改并关闭", func(): get_tree().quit())
	else:
		get_tree().quit()


# 绘制（点击 / 拖动）在 GUI 之前拿到鼠标事件：BoardView 只在松开时发 cell_clicked，
# 连续拖动不产生信号，所以绘制必须在 _input 里跟踪，棋盘自己的信号只做补充。
func _input(event: InputEvent) -> void:
	if not _can_paint():
		return
	if event is InputEventMouseButton:
		var button_event := event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if button_event.pressed:
			var cell := _board_cell_at(button_event.position)
			if not _cell_in_map(cell) or _is_selected_spawn_cell(cell):
				_painting = false
				return
			_painting = true
			_paint_value = 0 if _deployment_at(cell) == 1 else 1
			_paint_last_cell = cell
			_paint_cell(cell, _paint_value)
		else:
			_painting = false
			_paint_last_cell = Vector2i(-1, -1)
		return
	if event is InputEventMouseMotion and _painting:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_painting = false
			return
		var cell := _board_cell_at(motion.position)
		if not _cell_in_map(cell):
			return
		_paint_stroke(_paint_last_cell, cell, _paint_value)
		_paint_last_cell = cell


func _can_paint() -> bool:
	if not _ui_ready():
		return false
	if _tester != null and is_instance_valid(_tester):
		return false
	if _root == null or not _root.visible:
		return false
	if _dialog_open():
		return false
	return _cell_in_map(Vector2i(0, 0))


func _ui_ready() -> bool:
	return _form_box != null and is_instance_valid(_form_box)


# --------------------------------------------------------------------------
# 惰性数据层 / Tester
# --------------------------------------------------------------------------

func _load_data_layer() -> void:
	_level_api = null
	_level_methods = []
	_api_error = ""
	if not ResourceLoader.exists(LEVEL_PATH):
		_api_error = "数据层尚未就绪：%s 不存在（该文件由数据层 worker 提供，本编辑器不会创建它）。" % LEVEL_PATH
		return
	var script = load(LEVEL_PATH)
	if not (script is Script):
		_api_error = "数据层加载失败：%s 无法作为脚本载入。" % LEVEL_PATH
		return
	_level_api = script
	_level_methods = []
	var method_list = script.get_script_method_list()
	if method_list is Array:
		for entry in method_list:
			if entry is Dictionary:
				_level_methods.append(str(entry.get("name", "")))
	if not _api_has("validate") or not _api_has("normalize"):
		_api_error = "数据层 API 不完整：缺少 validate() / normalize()。"


func _load_tester_script() -> void:
	_tester_script = null
	if not ResourceLoader.exists(TESTER_PATH):
		return
	var script = load(TESTER_PATH)
	if script is Script and script.can_instantiate():
		_tester_script = script


func _api_has(method_name: String) -> bool:
	if _level_api == null:
		return false
	if _level_methods.is_empty():
		# 反射拿不到方法表时不假装缺 API，按契约直接调用（错误会以可见状态呈现）。
		return true
	if _level_methods.has(method_name):
		return true
	var script: Script = _level_api
	if script.has_script_method(method_name):
		return true
	return _level_api.has_method(method_name)


func _data_ready() -> bool:
	return _level_api != null and _api_has("validate") and _api_has("normalize")


func _apply_readiness() -> void:
	var ready := _data_ready()
	if _save_button != null and is_instance_valid(_save_button):
		_save_button.disabled = not ready
	if _save_as_button != null and is_instance_valid(_save_as_button):
		_save_as_button.disabled = not ready
	if _open_button != null and is_instance_valid(_open_button):
		_open_button.disabled = not _api_has("load_level")
	if _preview_button != null and is_instance_valid(_preview_button):
		_preview_button.disabled = _tester_script == null or not ready
	if _banner_row != null and is_instance_valid(_banner_row):
		_banner_row.visible = not ready
	if _banner_label != null and is_instance_valid(_banner_label):
		_banner_label.text = _api_error if not ready else ""
	if _preview_hint != null and is_instance_valid(_preview_hint):
		if _tester_script == null:
			_preview_hint.text = "预览不可用：%s 尚未就绪（Tester worker 提供该文件，本编辑器不会创建它）。" % TESTER_PATH
		elif not ready:
			_preview_hint.text = "预览不可用：需要数据层先就绪。"
		else:
			_preview_hint.text = "预览使用内存中的当前草稿，不写盘，返回后草稿保留。"


# --------------------------------------------------------------------------
# 契约公开 API
# --------------------------------------------------------------------------

## 校验成功才替换当前文档；失败返回错误且当前文档保持不变。
func load_document(level: Dictionary) -> Array[String]:
	var errors := _validate_level(level)
	if not errors.is_empty():
		return errors
	var normalized := _normalize_level(level)
	if normalized.is_empty():
		errors.append("数据层 normalize() 没有返回对象，当前文档未改变。")
		return errors
	var notices: Array[String] = []
	_merge_unknown_fields(level, normalized, notices, "")
	_using_fallback = false
	_current_path = ""
	_adopt_document(normalized, notices)
	_set_status("已载入合法关卡文档。", TEXT_COLOR_OK)
	return []


func get_document() -> Dictionary:
	return _doc.duplicate(true)


func try_save(path: String) -> Array[String]:
	var errors: Array[String] = []
	if not _data_ready():
		errors.append(_api_error if _api_error != "" else "数据层尚未就绪，无法保存。")
		return errors
	if not _api_has("save_level"):
		errors.append("数据层 API 不完整：缺少 save_level()，无法保存。")
		return errors
	var target := path.strip_edges()
	if target.is_empty():
		errors.append("保存路径不能为空。")
		return errors
	if not target.to_lower().ends_with(".json"):
		target = target + ".json"
	var form_errors := _flush_pending_edits()
	if not form_errors.is_empty():
		for message in form_errors:
			errors.append(message)
		return errors
	var result = _level_api.save_level(target, get_document())
	for message in _strings_from(result):
		errors.append(message)
	if errors.is_empty():
		_current_path = target
		_dirty = false
		_refresh_titles()
		_set_status("已保存：%s" % target, TEXT_COLOR_OK)
	else:
		_set_status("保存失败：详见下方校验错误或弹窗。", TEXT_COLOR_ERROR)
		_schedule_validation()
	return errors


func open_path(path: String) -> Array[String]:
	var errors: Array[String] = []
	if not _data_ready():
		errors.append(_api_error if _api_error != "" else "数据层尚未就绪，无法打开文件。")
		return errors
	if not _api_has("load_level"):
		errors.append("数据层 API 不完整：缺少 load_level()，无法打开文件。")
		return errors
	var target := path.strip_edges()
	if target.is_empty():
		errors.append("打开路径不能为空。")
		return errors
	var result = _level_api.load_level(target)
	if not (result is Dictionary):
		errors.append("数据层 load_level() 返回异常，当前文档已保留。")
		return errors
	var payload: Dictionary = result
	var load_errors := _strings_from(payload.get("errors", []))
	var level = payload.get("level", {})
	if not load_errors.is_empty():
		for message in load_errors:
			errors.append(message)
		errors.append("打开失败：当前文档已保留，未做任何改动。")
		return errors
	if not (level is Dictionary) or (level as Dictionary).is_empty():
		errors.append("打开失败：%s 没有可用关卡数据，当前文档已保留。" % target)
		return errors
	# 先成功加载成文档再改路径：load_document() 失败时当前文档与路径都保持原样。
	var load_result := load_document(level)
	if not load_result.is_empty():
		for message in load_result:
			errors.append(message)
		errors.append("打开后重新校验失败：当前文档已保留。")
		return errors
	_current_path = target
	_refresh_titles()
	_set_status("已打开：%s" % target, TEXT_COLOR_OK)
	return []


# --------------------------------------------------------------------------
# 文档生命周期
# --------------------------------------------------------------------------

func _default_document() -> Dictionary:
	_fallback_used = false
	if _data_ready() and _api_has("default_level"):
		var value = _level_api.default_level()
		if value is Dictionary:
			var candidate: Dictionary = value
			var candidate_errors := _validate_level(candidate)
			if candidate_errors.is_empty():
				var normalized := _normalize_level(candidate)
				if not normalized.is_empty():
					return normalized
		_fallback_used = true
		return _fallback_document()
	_fallback_used = true
	return _fallback_document()


## 数据层缺席时的本地兜底草稿：形状与契约 schema v1 一致，仅本地内存，不参与校验。
func _fallback_document() -> Dictionary:
	var rows: Array = []
	for _row_index in range(6):
		rows.append("11000000")
	var stats: Dictionary = DEFAULT_STATS["warrior"].duplicate(true)
	return {
		"schema_version": SCHEMA_VERSION,
		"id": "local_draft",
		"name": "本地草稿（数据层未就绪）",
		"description": "",
		"map": {"width": 8, "height": 6, "deployment": rows},
		"rules": {
			"max_units": RULE_DEFAULTS["max_units"],
			"timeout": RULE_DEFAULTS["timeout"],
			"revives": RULE_DEFAULTS["revives"],
			"revive_delay": RULE_DEFAULTS["revive_delay"],
			"default_seed": RULE_DEFAULTS["default_seed"],
		},
		"enemy_templates": {"enemy_1": {"class_id": "warrior", "stats": stats}},
		"spawns": [{
			"id": "spawn_1",
			"time": 5.0,
			"template_id": "enemy_1",
			"cell": [6, 3],
			"count": 1,
			"interval": 0.0,
			"wave": "wave_1",
		}],
	}


func _adopt_document(level: Dictionary, notices: Array) -> void:
	_syncing = true
	_doc = level.duplicate(true)
	_selected_spawn = {}
	_selected_template_id = ""
	_painting = false
	_paint_last_cell = Vector2i(-1, -1)
	_ensure_structure()
	_syncing = false
	_dirty = false
	_notices = []
	for message in notices:
		_notices.append(str(message))
	_refresh_notices()
	_rebuild_form()
	_refresh_board()
	_refresh_titles()
	_schedule_validation()


## 结构兜底：只补齐缺失的容器与契约默认值，不删除任何已有数据（尤其不删 spawn 记录）。
func _ensure_structure() -> void:
	if not _doc.has("schema_version"):
		_doc["schema_version"] = SCHEMA_VERSION
	if not (_doc.get("id") is String):
		_doc["id"] = str(_doc.get("id", ""))
	if not (_doc.get("name") is String):
		_doc["name"] = str(_doc.get("name", ""))
	if not (_doc.get("description") is String):
		_doc["description"] = str(_doc.get("description", ""))
	var map_data := _map_dict()
	if _int_number(map_data.get("width", 0), 0) <= 0:
		map_data["width"] = 8
	if _int_number(map_data.get("height", 0), 0) <= 0:
		map_data["height"] = 6
	map_data["deployment"] = _reshaped_deployment(
		_int_number(map_data.get("width", 8), 8),
		_int_number(map_data.get("height", 6), 6)
	)
	var rules := _rules_dict()
	for key in RULE_DEFAULTS.keys():
		if not rules.has(key):
			rules[key] = RULE_DEFAULTS[key]
	_templates()
	_spawns()


func _mark_dirty() -> void:
	if not _dirty:
		_dirty = true
		_refresh_titles()
	_schedule_validation()


func _refresh_titles() -> void:
	if _dirty_label != null and is_instance_valid(_dirty_label):
		_dirty_label.text = "● 有未保存修改" if _dirty else "✔ 无未保存修改"
		_dirty_label.add_theme_color_override("font_color", TEXT_COLOR_WARN if _dirty else TEXT_COLOR_OK)
	if _path_label != null and is_instance_valid(_path_label):
		var path_text := _current_path if _current_path != "" else "（尚未保存到文件）"
		_path_label.text = "文件：%s    ·    ID：%s    ·    名称：%s" % [
			path_text,
			str(_doc.get("id", "")),
			str(_doc.get("name", "")),
		]


func _refresh_notices() -> void:
	if _notice_label == null or not is_instance_valid(_notice_label):
		return
	if _notices.is_empty():
		_notice_label.visible = false
		_notice_label.text = ""
		return
	var lines := PackedStringArray()
	lines.append("未知字段提示（已原样保留，保存时会被数据层按字段路径报错）：")
	for message in _notices:
		lines.append("· %s" % str(message))
	_notice_label.text = "\n".join(lines)
	_notice_label.visible = true


func _schedule_validation() -> void:
	if _validation_scheduled:
		return
	_validation_scheduled = true
	call_deferred("_refresh_validation")


func _refresh_validation() -> void:
	_validation_scheduled = false
	_validation_ok = false
	if _validation_label == null or not is_instance_valid(_validation_label):
		return
	if not _data_ready():
		_validation_label.text = "无法校验：%s" % (_api_error if _api_error != "" else "数据层尚未就绪。")
		_validation_label.add_theme_color_override("font_color", TEXT_COLOR_WARN)
		return
	var errors := _validate_level(_doc)
	if errors.is_empty():
		_validation_ok = true
		_validation_label.text = "✔ 校验通过：可以保存，也可以一键预览。"
		_validation_label.add_theme_color_override("font_color", TEXT_COLOR_OK)
		return
	var lines := PackedStringArray()
	lines.append("✘ 校验错误 %d 条（数据层权威结果，越界/未知字段都在这里）：" % errors.size())
	var shown := mini(errors.size(), MAX_VISIBLE_ERRORS)
	for index in range(shown):
		lines.append("· %s" % str(errors[index]))
	if errors.size() > shown:
		lines.append("…另有 %d 条未在面板显示。" % (errors.size() - shown))
	_validation_label.text = "\n".join(lines)
	_validation_label.add_theme_color_override("font_color", TEXT_COLOR_ERROR)


func _validate_level(level: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not _data_ready():
		errors.append(_api_error if _api_error != "" else "数据层尚未就绪：%s" % LEVEL_PATH)
		return errors
	var result = _level_api.validate(level)
	if result is Array or result is PackedStringArray:
		for message in _strings_from(result):
			errors.append(message)
		return errors
	errors.append("数据层 validate() 返回了非字符串数组，无法判断校验结果。")
	return errors


func _normalize_level(level: Dictionary) -> Dictionary:
	if not _api_has("normalize"):
		return {}
	var value = _level_api.normalize(level)
	if value is Dictionary:
		var normalized: Dictionary = value
		return normalized.duplicate(true)
	return {}


# --------------------------------------------------------------------------
# 界面构建
# --------------------------------------------------------------------------

func _build_ui() -> void:
	if _root != null and is_instance_valid(_root):
		_root.queue_free()
	var root := HBoxContainer.new()
	root.name = "EditorRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 8.0
	root.offset_top = 8.0
	root.offset_right = -8.0
	root.offset_bottom = -8.0
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	_root = root

	var board_column := VBoxContainer.new()
	board_column.name = "BoardColumn"
	board_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_column.add_theme_constant_override("separation", 4)
	root.add_child(board_column)

	_board_hint = _add_label(
		board_column,
		"地图绘制：左键按下并拖动＝画可部署格（1），右键＝擦成 0；拖动蓝色单位＝移动选中的出怪记录；左键单击格子也会切换 0/1。",
		11,
		TEXT_COLOR_MUTED
	)
	_board_hint.name = "BoardHint"
	_board_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var board_frame := PanelContainer.new()
	board_frame.name = "BoardFrame"
	board_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_column.add_child(board_frame)

	_board = BoardViewScript.new()
	_board.name = "BoardView"
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.custom_minimum_size = Vector2(320.0, 320.0)
	board_frame.add_child(_board)
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.unit_dragged.connect(_on_unit_dragged)

	_board_footer = _add_label(board_column, "", 11, TEXT_COLOR_MUTED)
	_board_footer.name = "BoardFooter"
	_board_footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var scroll := ScrollContainer.new()
	scroll.name = "FormScroll"
	scroll.custom_minimum_size = Vector2(700.0, 0.0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_form_scroll = scroll

	var form := VBoxContainer.new()
	form.name = "FormBox"
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	scroll.add_child(form)
	_form_box = form

	var title_row := _add_row(form)
	_title_label = _add_label(title_row, "PvE 关卡编辑器", 18, TEXT_COLOR_TITLE)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dirty_label = _add_label(title_row, "✔ 无未保存修改", 12, TEXT_COLOR_OK)

	_path_label = _add_label(form, "", 11, TEXT_COLOR_MUTED)
	_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var toolbar := _add_row(form)
	_new_button = _make_button(toolbar, "新建", _on_new_pressed)
	_open_button = _make_button(toolbar, "打开…", _on_open_pressed)
	_save_button = _make_button(toolbar, "保存", _on_save_pressed)
	_save_as_button = _make_button(toolbar, "另存为…", _on_save_as_pressed)

	var preview_row := _add_row(form)
	_preview_button = _make_button(preview_row, "一键预览（PveTester）", _on_preview_pressed)
	_preview_hint = _add_label(preview_row, "", 11, TEXT_COLOR_MUTED)
	_preview_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_status_label = _add_label(form, "就绪。", 11, TEXT_COLOR_BODY)
	_status_label.name = "StatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_banner_row = _add_row(form)
	_banner_row.name = "DataLayerBanner"
	_banner_label = _add_label(_banner_row, "", 11, TEXT_COLOR_WARN)
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_api_retry_button = _make_button(_banner_row, "重试加载数据层", _on_retry_data_layer)

	_notice_label = _add_label(form, "", 11, TEXT_COLOR_WARN)
	_notice_label.name = "NoticeLabel"
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.visible = false

	form.add_child(HSeparator.new())
	_add_label(form, "校验（数据层权威结果）", 13, TEXT_COLOR_TITLE)
	_validation_label = _add_label(form, "", 11, TEXT_COLOR_LABEL)
	_validation_label.name = "ValidationLabel"
	_validation_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_meta_section = _make_section_host(form, "MetaSection")
	_rules_section = _make_section_host(form, "RulesSection")
	_map_section = _make_section_host(form, "MapSection")
	_template_section = _make_section_host(form, "TemplateSection")
	_spawn_section = _make_section_host(form, "SpawnSection")

	_row_style_normal = StyleBoxFlat.new()
	_row_style_normal.bg_color = Color(1.0, 1.0, 1.0, 0.04)
	_row_style_normal.set_content_margin_all(6.0)
	_row_style_normal.set_corner_radius_all(4)

	_row_style_selected = StyleBoxFlat.new()
	_row_style_selected.bg_color = Color(0.29, 0.53, 0.85, 0.22)
	_row_style_selected.border_color = Color(0.29, 0.53, 0.85, 0.95)
	_row_style_selected.set_border_width_all(2)
	_row_style_selected.set_content_margin_all(6.0)
	_row_style_selected.set_corner_radius_all(4)


func _make_section_host(parent: Node, node_name: String) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.name = node_name
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_constant_override("separation", 4)
	parent.add_child(section)
	return section


func _rebuild_form() -> void:
	if not _ui_ready():
		return
	_rebuild_meta_section()
	_rebuild_rules_section()
	_rebuild_map_section()
	_rebuild_template_section()
	_rebuild_spawn_section()


func _rebuild_meta_section() -> void:
	if _meta_section == null or not is_instance_valid(_meta_section):
		return
	_clear_children(_meta_section)
	_id_edit = null
	_name_edit = null
	_desc_edit = null
	_add_section_header(_meta_section, "元数据 metadata")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	_meta_section.add_child(grid)

	_add_label(grid, "关卡 ID id", 11, TEXT_COLOR_LABEL)
	_id_edit = LineEdit.new()
	_id_edit.text = str(_doc.get("id", ""))
	_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_id_edit.tooltip_text = "非空字符串，关卡标识"
	_id_edit.text_changed.connect(_on_id_changed)
	grid.add_child(_id_edit)

	_add_label(grid, "名称 name", 11, TEXT_COLOR_LABEL)
	_name_edit = LineEdit.new()
	_name_edit.text = str(_doc.get("name", ""))
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.tooltip_text = "非空字符串，显示名"
	_name_edit.text_changed.connect(_on_name_changed)
	grid.add_child(_name_edit)

	_add_label(grid, "描述 description（可选）", 11, TEXT_COLOR_LABEL)
	_desc_edit = TextEdit.new()
	_desc_edit.text = str(_doc.get("description", ""))
	_desc_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc_edit.custom_minimum_size = Vector2(0.0, 62.0)
	_desc_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_desc_edit.scroll_fit_content_height = false
	_desc_edit.text_changed.connect(_on_description_changed)
	grid.add_child(_desc_edit)


func _rebuild_rules_section() -> void:
	if _rules_section == null or not is_instance_valid(_rules_section):
		return
	_clear_children(_rules_section)
	_rule_numeric = []
	_add_section_header(_rules_section, "规则 rules")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	_rules_section.add_child(grid)
	var rules := _rules_dict()
	for spec in RULE_SPECS:
		var key := str(spec["key"])
		if key == "default_seed":
			_add_label(grid, str(spec["label"]), 11, TEXT_COLOR_LABEL)
			_seed_rule_edit = LineEdit.new()
			_seed_rule_edit.name = "DefaultSeedEdit"
			_seed_rule_edit.text = str(rules.get(key, 0))
			_seed_rule_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_seed_rule_edit.tooltip_text = "整数种子；使用文本框以完整保存大整数。"
			_seed_rule_edit.text_changed.connect(_on_seed_rule_changed)
			grid.add_child(_seed_rule_edit)
			continue
		var value := _numeric_value(rules.get(key, RULE_DEFAULTS[key]), float(RULE_DEFAULTS[key]))
		_add_number_field(
			grid,
			str(spec["label"]),
			key,
			value,
			bool(spec["int"]),
			float(spec["min"]),
			float(spec["max"]),
			_assign_rule.bind(key),
			_rule_numeric
		)


func _rebuild_map_section() -> void:
	if _map_section == null or not is_instance_valid(_map_section):
		return
	_clear_children(_map_section)
	_width_spin = null
	_height_spin = null
	_map_hint = null
	_add_section_header(_map_section, "地图 map")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	_map_section.add_child(grid)
	_width_spin = _add_number_field(
		grid, "宽度 width（%d..%d）" % [MAP_MIN, MAP_MAX], "map_width",
		float(_map_width()), true, float(MAP_MIN), float(MAP_MAX),
		_on_width_changed, []
	)
	_height_spin = _add_number_field(
		grid, "高度 height（%d..%d）" % [MAP_MIN, MAP_MAX], "map_height",
		float(_map_height()), true, float(MAP_MIN), float(MAP_MAX),
		_on_height_changed, []
	)
	_map_hint = _add_label(
		_map_section,
		"改尺寸不会静默删除任何 spawn 记录：若有越界记录或会被裁掉的已部署格，会弹出确认让你选择「保留记录」或「删除记录」。",
		11,
		TEXT_COLOR_MUTED
	)
	_map_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tool_row := _add_row(_map_section)
	_make_button(tool_row, "全部设为可部署（1）", _on_fill_deployment)
	_make_button(tool_row, "全部清为空（0）", _on_clear_deployment)


func _rebuild_template_section() -> void:
	_template_rebuild_pending = false
	if _template_section == null or not is_instance_valid(_template_section):
		return
	_clear_children(_template_section)
	_stat_numeric = []
	_template_option = null
	_template_id_edit = null
	_class_option = null
	_template_refs_label = null
	_add_section_header(_template_section, "敌兵模板 enemy_templates")
	var templates := _templates()
	var ids := _sorted_keys(templates)
	if ids.is_empty():
		_selected_template_id = ""
	elif not ids.has(_selected_template_id):
		_selected_template_id = str(ids[0])

	var pick_row := _add_row(_template_section)
	_template_option = OptionButton.new()
	_template_option.custom_minimum_size = Vector2(150.0, 0.0)
	for template_id in ids:
		_template_option.add_item(str(template_id))
	if not ids.is_empty():
		var selected := 0
		for index in range(ids.size()):
			if str(ids[index]) == _selected_template_id:
				selected = index
		_template_option.selected = selected
	_template_option.item_selected.connect(_on_template_option_selected)
	pick_row.add_child(_template_option)
	_make_button(pick_row, "新增模板", _on_add_template)
	_make_button(pick_row, "复制模板", _on_duplicate_template)
	_make_button(pick_row, "删除模板", _on_delete_template)

	if _selected_template_id == "":
		var empty_hint := _add_label(_template_section, "没有模板：请先「新增模板」。出怪记录的 template_id 必须引用一个存在的模板。", 11, TEXT_COLOR_WARN)
		empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return

	var record := _template_record(_selected_template_id)
	var id_row := _add_row(_template_section)
	_add_label(id_row, "模板 ID", 11, TEXT_COLOR_LABEL)
	_template_id_edit = LineEdit.new()
	_template_id_edit.text = _selected_template_id
	_template_id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_template_id_edit.tooltip_text = "回车或离开输入框后重命名，并同步更新引用它的 spawn 记录"
	_template_id_edit.text_submitted.connect(_on_template_id_submitted)
	_template_id_edit.focus_exited.connect(_on_template_id_focus_exited)
	id_row.add_child(_template_id_edit)

	var class_row := _add_row(_template_section)
	_add_label(class_row, "职业 class", 11, TEXT_COLOR_LABEL)
	_class_option = OptionButton.new()
	_class_option.custom_minimum_size = Vector2(150.0, 0.0)
	for class_id in CLASS_ORDER:
		_class_option.add_item(str(CLASS_NAMES.get(str(class_id), str(class_id))))
	var class_index := CLASS_ORDER.find(str(record.get("class_id", "")))
	_class_option.selected = class_index if class_index >= 0 else 0
	_class_option.item_selected.connect(_on_class_selected)
	class_row.add_child(_class_option)
	_make_button(class_row, "重置为职业默认数值", _on_reset_stats)

	_template_refs_label = _add_label(
		_template_section,
		"被 %d 条 spawn 引用。" % _template_reference_count(_selected_template_id),
		11,
		TEXT_COLOR_MUTED
	)
	_template_refs_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var stats := _template_stats(record)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	_template_section.add_child(grid)
	for spec in STAT_SPECS:
		var key := str(spec["key"])
		var value := _numeric_value(stats.get(key, 0.0), 0.0)
		_add_number_field(
			grid,
			str(spec["label"]),
			key,
			value,
			false,
			float(spec["min"]),
			float(spec["max"]),
			_assign_stat.bind(_selected_template_id, key),
			_stat_numeric
		)
	var stats_hint := _add_label(
		_template_section,
		"数值不会被强制取整：hp / damage 等可以填小数，最终以数据层 validate() 为准。",
		11,
		TEXT_COLOR_MUTED
	)
	stats_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _rebuild_spawn_section() -> void:
	_spawn_rebuild_pending = false
	if _spawn_section == null or not is_instance_valid(_spawn_section):
		return
	_clear_children(_spawn_section)
	_spawn_numeric = []
	_spawn_rows = []
	_add_section_header(_spawn_section, "敌人出怪表 spawns")
	var spawns := _spawns()
	# 记录被删掉/被 resize 丢弃后，选中项必须一起清掉，否则棋盘会继续显示不存在的预览。
	if not _selected_spawn.is_empty() and _spawn_index(_selected_spawn) < 0:
		_selected_spawn = {}
		_refresh_board()
	var toolbar := _add_row(_spawn_section)
	_add_label(toolbar, "共 %d 条" % spawns.size(), 12, TEXT_COLOR_BODY)
	_make_button(toolbar, "新增记录", _on_add_spawn)
	_make_button(toolbar, "按 time→id 排序", _on_sort_spawns)
	_make_button(toolbar, "取消选中", _on_clear_spawn_selection)

	var hint := _add_label(
		_spawn_section,
		"点「选中」或点任一字段即可在左侧棋盘看到该记录的蓝色单位预览；拖动那个蓝色单位可直接改 cell。",
		11,
		TEXT_COLOR_MUTED
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	if spawns.is_empty():
		var empty := _add_label(_spawn_section, "尚无出怪记录：点「新增记录」。契约要求至少安排一条敌人，否则校验失败。", 11, TEXT_COLOR_WARN)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	for index in range(spawns.size()):
		var record = spawns[index]
		if not (record is Dictionary):
			var broken := _add_label(
				_spawn_section,
				"第 %d 条记录不是 JSON 对象（已原样保留，请手工修正文件）。" % (index + 1),
				11,
				TEXT_COLOR_ERROR
			)
			broken.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			continue
		_build_spawn_row(_spawn_section, record, index)
	_refresh_spawn_highlight()


func _build_spawn_row(parent: VBoxContainer, record: Dictionary, index: int) -> void:
	var panel := PanelContainer.new()
	panel.name = "SpawnRow%d" % (index + 1)
	panel.add_theme_stylebox_override(
		"panel",
		_row_style_selected if is_same(record, _selected_spawn) else _row_style_normal
	)
	parent.add_child(panel)
	_spawn_rows.append({"record": record, "panel": panel})

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	column.add_child(head)
	var select_button := Button.new()
	select_button.text = "选中"
	select_button.custom_minimum_size = Vector2(52.0, 0.0)
	select_button.tooltip_text = "在棋盘上高亮这条记录（蓝色单位 + 选中环）"
	select_button.pressed.connect(_select_spawn.bind(record))
	head.add_child(select_button)
	var order_label := _add_label(head, "%d" % (index + 1), 11, TEXT_COLOR_MUTED)
	order_label.custom_minimum_size = Vector2(22.0, 0.0)
	var id_edit := LineEdit.new()
	id_edit.text = str(record.get("id", ""))
	id_edit.placeholder_text = "记录 id"
	id_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_edit.custom_minimum_size = Vector2(96.0, 0.0)
	id_edit.tooltip_text = "记录 ID：非空且唯一"
	id_edit.text_changed.connect(_on_spawn_id_changed.bind(record))
	id_edit.focus_entered.connect(_select_spawn.bind(record))
	head.add_child(id_edit)
	var duplicate_button := Button.new()
	duplicate_button.text = "复制"
	duplicate_button.pressed.connect(_on_duplicate_spawn.bind(record))
	head.add_child(duplicate_button)
	var delete_button := Button.new()
	delete_button.text = "删除"
	delete_button.pressed.connect(_on_delete_spawn.bind(record))
	head.add_child(delete_button)

	var spins: Array = []
	var grid_a := GridContainer.new()
	grid_a.columns = 4
	grid_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_a.add_theme_constant_override("h_separation", 6)
	column.add_child(grid_a)
	spins.append(_add_number_field(
		grid_a, "time（秒）", "spawn_time",
		_numeric_value(record.get("time", 0.0), 0.0), false, 0.0, TIMEOUT_MAX,
		_assign_spawn_number.bind(record, "time"), _spawn_numeric
	))
	_add_label(grid_a, "template", 11, TEXT_COLOR_LABEL)
	grid_a.add_child(_make_template_picker(record))
	var cell := _record_cell(record)
	spins.append(_add_number_field(
		grid_a, "cell x", "spawn_cell_x",
		float(cell.x), true, -1.0, float(MAP_MAX + 1),
		_assign_spawn_cell.bind(record, 0), _spawn_numeric
	))
	spins.append(_add_number_field(
		grid_a, "cell y", "spawn_cell_y",
		float(cell.y), true, -1.0, float(MAP_MAX + 1),
		_assign_spawn_cell.bind(record, 1), _spawn_numeric
	))

	var grid_b := GridContainer.new()
	grid_b.columns = 4
	grid_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_b.add_theme_constant_override("h_separation", 6)
	column.add_child(grid_b)
	spins.append(_add_number_field(
		grid_b, "count", "spawn_count",
		_numeric_value(record.get("count", 1), 1.0), true, 1.0, float(MAX_ENEMIES),
		_assign_spawn_number.bind(record, "count"), _spawn_numeric
	))
	spins.append(_add_number_field(
		grid_b, "interval（秒）", "spawn_interval",
		_numeric_value(record.get("interval", 0.0), 0.0), false, 0.0, TIMEOUT_MAX,
		_assign_spawn_number.bind(record, "interval"), _spawn_numeric
	))
	_add_label(grid_b, "wave（可选）", 11, TEXT_COLOR_LABEL)
	var wave_edit := LineEdit.new()
	wave_edit.text = str(record.get("wave", ""))
	wave_edit.placeholder_text = "留空＝不写这个字段"
	wave_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_edit.text_changed.connect(_on_spawn_wave_changed.bind(record))
	wave_edit.focus_entered.connect(_select_spawn.bind(record))
	grid_b.add_child(wave_edit)

	for spin in spins:
		if spin is SpinBox:
			var spin_box: SpinBox = spin
			spin_box.get_line_edit().focus_entered.connect(_select_spawn.bind(record))


func _make_template_picker(record: Dictionary) -> OptionButton:
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(110.0, 0.0)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ids := _sorted_keys(_templates())
	for template_id in ids:
		picker.add_item(str(template_id))
	var target := str(record.get("template_id", ""))
	if target != "" and not ids.has(target):
		# 悬空引用照原样显示，绝不悄悄改写记录
		picker.add_item(target)
	picker.selected = -1
	for index in range(picker.item_count):
		if picker.get_item_text(index) == target:
			picker.selected = index
			break
	picker.item_selected.connect(_on_spawn_template_selected.bind(record, picker))
	return picker


func _add_section_header(container: VBoxContainer, text: String) -> void:
	container.add_child(HSeparator.new())
	_add_label(container, text, 13, TEXT_COLOR_TITLE)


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
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


## 数值字段统一用 SpinBox + allow_greater/allow_lesser：不在这里做钳制，
## 让越界值照样进入文档，由数据层 validate() 给出字段级错误。
## step 为 0.01（整数项为 1），因此 hp / damage 等可以保留小数，绝不强制取整。
func _add_number_field(
	grid: Node,
	label_text: String,
	key: String,
	value: float,
	is_int: bool,
	minimum: float,
	maximum: float,
	assign: Callable,
	registry: Array
) -> SpinBox:
	var label := _add_label(grid, label_text, 11, TEXT_COLOR_LABEL)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spin := SpinBox.new()
	spin.name = "Num_%s" % key
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = 1.0 if is_int else 0.01
	spin.allow_greater = true
	spin.allow_lesser = true
	spin.custom_minimum_size = Vector2(112.0, 0.0)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.value = value
	spin.value_changed.connect(func(new_value: float) -> void:
		if _syncing:
			return
		var assigned = int(round(new_value)) if is_int else new_value
		assign.call(assigned)
	)
	spin.get_line_edit().text_changed.connect(func(_text: String): spin.set_meta("pve_typed",true))
	grid.add_child(spin)
	if registry is Array:
		registry.append({"label": label_text, "spin": spin, "assign": assign, "int": is_int})
	return spin


func _clear_children(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


# --------------------------------------------------------------------------
# 元数据 / 规则回调
# --------------------------------------------------------------------------

func _on_id_changed(text: String) -> void:
	if _syncing:
		return
	_doc["id"] = text
	_mark_dirty()
	_refresh_titles()


func _on_name_changed(text: String) -> void:
	if _syncing:
		return
	_doc["name"] = text
	_mark_dirty()
	_refresh_titles()


func _on_description_changed() -> void:
	if _syncing or _desc_edit == null or not is_instance_valid(_desc_edit):
		return
	_doc["description"] = _desc_edit.text
	_mark_dirty()


## Never round-trip a 53-bit integer through SpinBox formatting or to_float().
func _on_seed_rule_changed(text: String) -> void:
	if _syncing: return
	var value: Variant = text
	if text.is_valid_int():
		var parsed := text.to_int()
		var canonical := text.trim_prefix("+")
		var negative := canonical.begins_with("-")
		canonical = canonical.trim_prefix("-").lstrip("0")
		if canonical.is_empty(): canonical = "0"
		if negative and canonical != "0": canonical = "-" + canonical
		if str(parsed) == canonical and parsed <= SEED_LIMIT and parsed >= -SEED_LIMIT:
			value = parsed
	if _rules_dict().get("default_seed") != value:
		_assign_rule(value, "default_seed")


func _assign_rule(value, key: String) -> void:
	_rules_dict()[key] = value
	_mark_dirty()


# --------------------------------------------------------------------------
# 地图尺寸与部署绘制
# --------------------------------------------------------------------------

func _on_width_changed(value: float) -> void:
	if _syncing:
		return
	_request_resize(_int_number(value, _map_width()), _map_height())


func _on_height_changed(value: float) -> void:
	if _syncing:
		return
	_request_resize(_map_width(), _int_number(value, _map_height()))


func _request_resize(target_width: int, target_height: int) -> void:
	target_width = clampi(target_width, MAP_MIN, MAP_MAX)
	target_height = clampi(target_height, MAP_MIN, MAP_MAX)
	if target_width == _map_width() and target_height == _map_height():
		_refresh_dimension_fields()
		return
	var out_of_bounds := _out_of_bounds_spawns(target_width, target_height)
	var trimmed := _trimmed_deployment_cells(target_width, target_height)
	if out_of_bounds.is_empty() and trimmed == 0:
		_apply_resize(target_width, target_height, true)
		_set_status("地图尺寸已改为 %dx%d。" % [target_width, target_height], TEXT_COLOR_BODY)
		return
	_ask_resize(target_width, target_height, trimmed, out_of_bounds)


func _ask_resize(target_width: int, target_height: int, trimmed: int, out_of_bounds: Array) -> void:
	_pending_resize = Vector2i(target_width, target_height)
	var dialog := ConfirmationDialog.new()
	dialog.name = "ResizeConfirm"
	dialog.title = "改尺寸会失去部分内容，请选择"
	var lines := PackedStringArray()
	lines.append("把地图改为 %dx%d 后：" % [target_width, target_height])
	lines.append("· 会被裁掉的已部署格（1）：%d 个（地图变小，无法保留画面外的格子）" % trimmed)
	lines.append("· 越界（不在新地图内）的 spawn 记录：%d 条" % out_of_bounds.size())
	if not out_of_bounds.is_empty():
		var shown := mini(out_of_bounds.size(), 8)
		var names := PackedStringArray()
		for index in range(shown):
			names.append(str(out_of_bounds[index]))
		lines.append("  %s%s" % [", ".join(names), " …" if out_of_bounds.size() > shown else ""])
	lines.append("")
	lines.append("「保留越界记录」：记录原样留下，但会立刻变成校验错误（cell 越界），之后可手动改回。")
	lines.append("「删除越界记录」：真的把这些记录从文档里移除。")
	lines.append("「取消」：不改尺寸，当前文档原样保留。")
	dialog.dialog_text = "\n".join(lines)
	dialog.ok_button_text = "保留越界记录并应用"
	dialog.cancel_button_text = "取消"
	dialog.add_button("删除越界记录并应用", false, "drop")
	dialog.confirmed.connect(_apply_resize.bind(target_width, target_height, true))
	dialog.confirmed.connect(_free_dialog.bind(dialog))
	dialog.custom_action.connect(_on_resize_custom_action.bind(dialog))
	dialog.canceled.connect(_cancel_resize.bind(dialog))
	dialog.close_requested.connect(_cancel_resize.bind(dialog))
	_register_dialog(dialog)
	add_child(dialog)
	dialog.popup_centered(Vector2i(660, 300))


func _on_resize_custom_action(action: StringName, dialog: Node) -> void:
	if str(action) == "drop":
		_apply_resize(_pending_resize.x, _pending_resize.y, false)
	_free_dialog(dialog)


func _cancel_resize(dialog: Node) -> void:
	_refresh_dimension_fields()
	_free_dialog(dialog)


func _apply_resize(target_width: int, target_height: int, keep_out_of_bounds: bool) -> void:
	var map_data := _map_dict()
	map_data["width"] = target_width
	map_data["height"] = target_height
	map_data["deployment"] = _reshaped_deployment(target_width, target_height)
	var status_text := "地图尺寸已改为 %dx%d。" % [target_width, target_height]
	var status_color := TEXT_COLOR_BODY
	if not keep_out_of_bounds:
		var kept: Array = []
		var removed := 0
		for record in _spawns():
			if record is Dictionary:
				var cell := _record_cell(record)
				var outside := cell.x >= 0 and cell.y >= 0 and not _cell_in_map_size(cell, target_width, target_height)
				if outside:
					removed += 1
					if is_same(record, _selected_spawn):
						_selected_spawn = {}
					continue
			kept.append(record)
		_doc["spawns"] = kept
		if removed > 0:
			status_text = "已按你的选择删除 %d 条越界 spawn 记录，尺寸改为 %dx%d。" % [removed, target_width, target_height]
			status_color = TEXT_COLOR_WARN
	_syncing = true
	_refresh_dimension_fields()
	_syncing = false
	_mark_dirty()
	_refresh_board()
	_defer_spawn_rebuild()
	_set_status(status_text, status_color)


func _refresh_dimension_fields() -> void:
	var previous := _syncing
	_syncing = true
	if _width_spin != null and is_instance_valid(_width_spin):
		_width_spin.value = float(_map_width())
	if _height_spin != null and is_instance_valid(_height_spin):
		_height_spin.value = float(_map_height())
	_syncing = previous


func _on_fill_deployment() -> void:
	var width := _map_width()
	var rows: Array = []
	for _row_index in range(_map_height()):
		rows.append("1".repeat(width))
	_map_dict()["deployment"] = rows
	_mark_dirty()
	_refresh_board()
	_set_status("已把所有格子设为可部署（1）。", TEXT_COLOR_BODY)


func _on_clear_deployment() -> void:
	var rows: Array = []
	for _row_index in range(_map_height()):
		rows.append("0".repeat(_map_width()))
	_map_dict()["deployment"] = rows
	_mark_dirty()
	_refresh_board()
	_set_status("已把所有格子清为 0（校验会提示至少需要一个可部署格）。", TEXT_COLOR_WARN)


func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if _syncing or not _cell_in_map(cell):
		return
	if button == MOUSE_BUTTON_RIGHT:
		_paint_cell(cell, 0)
		return
	if _is_selected_spawn_cell(cell):
		return
	# 拖动时 _input 已经画过；这里只补“单击/松开格”那一次，且值相同就不重复改。
	if _deployment_at(cell) == _paint_value:
		return
	_paint_cell(cell, _paint_value)


func _on_unit_dragged(unit_id: String, cell: Vector2i) -> void:
	if _syncing or unit_id != "preview_spawn" or _selected_spawn.is_empty():
		return
	if not _cell_in_map(cell):
		return
	_selected_spawn["cell"] = [cell.x, cell.y]
	_mark_dirty()
	_refresh_board()
	_defer_spawn_rebuild()
	_set_status("已把选中的出怪记录移到 cell (%d,%d)。" % [cell.x, cell.y], TEXT_COLOR_BODY)


func _paint_stroke(from_cell: Vector2i, to_cell: Vector2i, value: int) -> void:
	if from_cell.x < 0 or from_cell.y < 0:
		_paint_cell(to_cell, value)
		return
	var steps := maxi(absi(to_cell.x - from_cell.x), absi(to_cell.y - from_cell.y))
	if steps <= 0:
		_paint_cell(to_cell, value)
		return
	for step in range(1, steps + 1):
		var ratio := float(step) / float(steps)
		var cell := Vector2i(
			roundi(lerpf(float(from_cell.x), float(to_cell.x), ratio)),
			roundi(lerpf(float(from_cell.y), float(to_cell.y), ratio))
		)
		_paint_cell(cell, value)


func _paint_cell(cell: Vector2i, value: int) -> void:
	if not _cell_in_map(cell):
		return
	if _deployment_at(cell) == value:
		return
	var map_data := _map_dict()
	var rows := _deployment_rows()
	while rows.size() <= cell.y:
		rows.append("")
	var row := str(rows[cell.y])
	while row.length() <= cell.x:
		row = row + "0"
	var updated := row.substr(0, cell.x) + str(value) + row.substr(cell.x + 1)
	rows[cell.y] = updated
	map_data["deployment"] = rows
	_mark_dirty()
	_refresh_board_map()


func _is_selected_spawn_cell(cell: Vector2i) -> bool:
	if _selected_spawn.is_empty():
		return false
	return _record_cell(_selected_spawn) == cell


func _on_add_spawn() -> void:
	var templates := _sorted_keys(_templates())
	var spawns := _spawns()
	var record := {
		"id": _unique_id(_spawn_ids(), "spawn_"),
		"time": _suggested_spawn_time(),
		"template_id": str(templates[0]) if not templates.is_empty() else "",
		"cell": [_map_width() - 1, int(_map_height() / 2)],
		"count": 1,
		"interval": 0.0,
	}
	spawns.append(record)
	_selected_spawn = record
	_mark_dirty()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("已新增出怪记录 %s。" % str(record["id"]), TEXT_COLOR_BODY)


func _on_duplicate_spawn(record: Dictionary) -> void:
	var index := _spawn_index(record)
	if index < 0:
		return
	var copy: Dictionary = record.duplicate(true)
	copy["id"] = _unique_id(_spawn_ids(), "spawn_")
	_spawns().insert(index + 1, copy)
	_selected_spawn = copy
	_mark_dirty()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("已复制记录为 %s。" % str(copy["id"]), TEXT_COLOR_BODY)


func _on_delete_spawn(record: Dictionary) -> void:
	var index := _spawn_index(record)
	if index < 0:
		return
	var removed_id := str(record.get("id", ""))
	_spawns().remove_at(index)
	if is_same(record, _selected_spawn):
		_selected_spawn = {}
	_mark_dirty()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("已删除记录 %s。" % removed_id, TEXT_COLOR_WARN)


func _on_sort_spawns() -> void:
	var spawns := _spawns()
	var decorated: Array = []
	for index in range(spawns.size()):
		var record = spawns[index]
		if not (record is Dictionary):
			continue
		var item: Dictionary = record
		decorated.append({
			"record": item,
			"index": index,
			"time": _numeric_value(item.get("time", 0.0), 0.0),
			"id": str(item.get("id", "")),
		})
	decorated.sort_custom(func(a, b) -> bool:
		var time_a := float(a["time"])
		var time_b := float(b["time"])
		if not is_equal_approx(time_a, time_b):
			return time_a < time_b
		var id_a := str(a["id"])
		var id_b := str(b["id"])
		if id_a != id_b:
			return id_a < id_b
		return int(a["index"]) < int(b["index"])
	)
	var sorted_spawns: Array = []
	for entry in decorated:
		sorted_spawns.append(entry["record"])
	# 非对象的异常条目原样追加，绝不静默丢弃
	for record in spawns:
		if not (record is Dictionary):
			sorted_spawns.append(record)
	_doc["spawns"] = sorted_spawns
	_mark_dirty()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("已按 time → id 排序（%d 条）。" % sorted_spawns.size(), TEXT_COLOR_BODY)


func _on_clear_spawn_selection() -> void:
	_selected_spawn = {}
	_refresh_spawn_highlight()
	_refresh_board()
	_set_status("已取消选中记录。", TEXT_COLOR_BODY)


func _select_spawn(record: Dictionary) -> void:
	if is_same(record, _selected_spawn):
		return
	_selected_spawn = record
	_refresh_spawn_highlight()
	_refresh_board()


func _refresh_spawn_highlight() -> void:
	for entry in _spawn_rows:
		if not (entry is Dictionary):
			continue
		var panel = entry.get("panel")
		if not is_instance_valid(panel):
			continue
		var panel_node: PanelContainer = panel
		var record = entry.get("record")
		var selected := record is Dictionary and is_same(record, _selected_spawn)
		panel_node.add_theme_stylebox_override("panel", _row_style_selected if selected else _row_style_normal)


func _on_spawn_id_changed(text: String, record: Dictionary) -> void:
	if _syncing:
		return
	record["id"] = text
	_mark_dirty()


func _on_spawn_wave_changed(text: String, record: Dictionary) -> void:
	if _syncing:
		return
	if text.strip_edges().is_empty():
		record.erase("wave")
	else:
		record["wave"] = text
	_mark_dirty()


func _on_spawn_template_selected(index: int, record: Dictionary, picker: OptionButton) -> void:
	if _syncing or not is_instance_valid(picker):
		return
	if index < 0 or index >= picker.item_count:
		return
	record["template_id"] = picker.get_item_text(index)
	_mark_dirty()
	_refresh_board()


func _assign_spawn_number(value, record: Dictionary, key: String) -> void:
	record[key] = value
	_mark_dirty()


func _assign_spawn_cell(value, record: Dictionary, axis: int) -> void:
	var cell := _record_cell(record)
	var x := cell.x
	var y := cell.y
	var rounded := _int_number(value, 0)
	if axis == 0:
		x = rounded
	else:
		y = rounded
	record["cell"] = [x, y]
	_mark_dirty()
	_refresh_board()


# --------------------------------------------------------------------------
# 模板回调
# --------------------------------------------------------------------------

func _on_template_option_selected(index: int) -> void:
	if _syncing:
		return
	if _template_option == null or not is_instance_valid(_template_option):
		return
	if index < 0 or index >= _template_option.item_count:
		return
	_selected_template_id = _template_option.get_item_text(index)
	_defer_template_rebuild()


func _on_add_template() -> void:
	var template_id := _unique_id(_sorted_keys(_templates()), "enemy_")
	var stats: Dictionary = DEFAULT_STATS["warrior"].duplicate(true)
	_templates()[template_id] = {"class_id": "warrior", "stats": stats}
	_selected_template_id = template_id
	_mark_dirty()
	_defer_template_rebuild()
	_defer_spawn_rebuild()
	_set_status("已新增模板 %s（职业 warrior，数值为职业默认）。" % template_id, TEXT_COLOR_BODY)


func _on_duplicate_template() -> void:
	var record := _template_record(_selected_template_id)
	if record.is_empty():
		return
	var template_id := _unique_id(_sorted_keys(_templates()), "enemy_")
	var copy: Dictionary = record.duplicate(true)
	_templates()[template_id] = copy
	_selected_template_id = template_id
	_mark_dirty()
	_defer_template_rebuild()
	_defer_spawn_rebuild()
	_set_status("已复制模板为 %s。" % template_id, TEXT_COLOR_BODY)


func _on_delete_template() -> void:
	if _selected_template_id == "":
		return
	var references := _template_reference_count(_selected_template_id)
	var dialog := ConfirmationDialog.new()
	dialog.name = "DeleteTemplateConfirm"
	dialog.title = "删除模板？"
	dialog.dialog_text = "模板 %s 正被 %d 条 spawn 引用。\n删除后这些记录的 template_id 会变成悬空引用，并立刻显示为校验错误（记录本身保留，不会消失）。" % [
		_selected_template_id,
		references,
	]
	dialog.ok_button_text = "删除模板"
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect(_do_delete_template)
	dialog.confirmed.connect(_free_dialog.bind(dialog))
	dialog.canceled.connect(_free_dialog.bind(dialog))
	dialog.close_requested.connect(_free_dialog.bind(dialog))
	_register_dialog(dialog)
	add_child(dialog)
	dialog.popup_centered(Vector2i(560, 240))


func _do_delete_template() -> void:
	var template_id := _selected_template_id
	var templates := _templates()
	if not templates.has(template_id):
		return
	templates.erase(template_id)
	_selected_template_id = ""
	_mark_dirty()
	_defer_template_rebuild()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("已删除模板 %s；引用它的 spawn 记录保留但会成为校验错误。" % template_id, TEXT_COLOR_WARN)


func _on_class_selected(index: int) -> void:
	if _syncing or index < 0 or index >= CLASS_ORDER.size():
		return
	var record := _template_record(_selected_template_id)
	if record.is_empty():
		return
	record["class_id"] = str(CLASS_ORDER[index])
	_mark_dirty()


func _on_reset_stats() -> void:
	var record := _template_record(_selected_template_id)
	if record.is_empty():
		return
	var class_id := str(record.get("class_id", "warrior"))
	if not DEFAULT_STATS.has(class_id):
		class_id = "warrior"
	record["stats"] = (DEFAULT_STATS[class_id] as Dictionary).duplicate(true)
	_mark_dirty()
	_defer_template_rebuild()
	_set_status("已把模板 %s 的数值重置为职业 %s 的默认值。" % [_selected_template_id, class_id], TEXT_COLOR_BODY)


func _assign_stat(value, template_id: String, key: String) -> void:
	var record := _template_record(template_id)
	if record.is_empty():
		return
	var stats = record.get("stats", null)
	if not (stats is Dictionary):
		stats = _default_stats(str(record.get("class_id", "warrior")))
		record["stats"] = stats
	var stats_dictionary: Dictionary = stats
	stats_dictionary[key] = value
	_mark_dirty()


func _on_template_id_submitted(text: String) -> void:
	var errors := _rename_template(_selected_template_id, text.strip_edges())
	if not errors.is_empty():
		_show_errors("模板 ID 未修改", errors)


func _on_template_id_focus_exited() -> void:
	if _template_id_edit == null or not is_instance_valid(_template_id_edit):
		return
	var typed := _template_id_edit.text.strip_edges()
	if typed == _selected_template_id:
		return
	var errors := _rename_template(_selected_template_id, typed)
	if not errors.is_empty():
		_show_errors("模板 ID 未修改", errors)


func _rename_template(old_id: String, new_id: String) -> Array[String]:
	var errors: Array[String] = []
	var templates := _templates()
	if old_id == "" or not templates.has(old_id):
		errors.append("当前模板不存在，无法重命名。")
		return errors
	if new_id.is_empty():
		errors.append("模板 ID 不能为空。")
		_refresh_template_id_field()
		return errors
	if new_id == old_id:
		return errors
	if templates.has(new_id):
		errors.append("模板 ID 已存在：%s" % new_id)
		_refresh_template_id_field()
		return errors
	templates[new_id] = templates[old_id]
	templates.erase(old_id)
	var updated := 0
	for record in _spawns():
		if record is Dictionary and str(record.get("template_id", "")) == old_id:
			record["template_id"] = new_id
			updated += 1
	_selected_template_id = new_id
	_mark_dirty()
	_defer_template_rebuild()
	_defer_spawn_rebuild()
	_refresh_board()
	_set_status("模板已重命名为 %s，并同步更新 %d 条 spawn 引用。" % [new_id, updated], TEXT_COLOR_BODY)
	return errors


func _refresh_template_id_field() -> void:
	if _template_id_edit == null or not is_instance_valid(_template_id_edit):
		return
	var previous := _syncing
	_syncing = true
	_template_id_edit.text = _selected_template_id
	_syncing = previous


func _defer_template_rebuild() -> void:
	if _template_rebuild_pending:
		return
	_template_rebuild_pending = true
	call_deferred("_rebuild_template_section")


func _defer_spawn_rebuild() -> void:
	if _spawn_rebuild_pending:
		return
	_spawn_rebuild_pending = true
	call_deferred("_rebuild_spawn_section")


# --------------------------------------------------------------------------
# 棋盘
# --------------------------------------------------------------------------

func _refresh_board() -> void:
	if _board == null or not is_instance_valid(_board):
		return
	_board.configure(_board_map())
	_board.set_battle_snapshot({})
	_board.set_debug_enabled(true)
	_board.set_editable(true)
	var placements := _preview_placements()
	_board.set_placements(placements)
	_board.set_selected_unit("preview_spawn" if not placements.is_empty() else "")
	_board.clear_effects()
	_refresh_board_footer()


## 绘制每一格都调用：只更新地图，不重建选中项（便宜且不会打断笔刷）。
func _refresh_board_map() -> void:
	if _board == null or not is_instance_valid(_board):
		return
	_board.configure(_board_map())
	_board.set_debug_enabled(true)
	_board.set_editable(true)


func _board_map() -> Dictionary:
	var width := _map_width()
	var height := _map_height()
	if _data_ready() and _api_has("map_for"):
		var value = _level_api.map_for(_doc)
		if value is Dictionary:
			var mapped: Dictionary = value
			var mapped_width := _int_number(mapped.get("width", 0), 0)
			var mapped_height := _int_number(mapped.get("height", 0), 0)
			if mapped_width > 0 and mapped_height > 0:
				return mapped
	return {
		"id": str(_doc.get("id", "")),
		"name": str(_doc.get("name", "")),
		"width": width,
		"height": height,
		"deployment": _reshaped_deployment(width, height),
	}


## 选中记录的蓝色单位预览（BoardView 用 placements 绘制红/蓝单位）。
func _preview_placements() -> Array:
	if _selected_spawn.is_empty():
		return []
	var cell := _record_cell(_selected_spawn)
	if cell.x < 0 or cell.y < 0:
		return []
	var template := _template_record(str(_selected_spawn.get("template_id", "")))
	var class_id := str(template.get("class_id", "warrior"))
	if class_id.is_empty():
		class_id = "warrior"
	return [{
		"id": "preview_spawn",
		"team": "blue",
		"class_id": class_id,
		"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
	}]


func _refresh_board_footer() -> void:
	if _board_footer == null or not is_instance_valid(_board_footer):
		return
	if _selected_spawn.is_empty():
		_board_footer.text = "未选中出怪记录：在右侧列表点「选中」即可在棋盘上看到蓝色单位预览。"
		return
	var cell := _record_cell(_selected_spawn)
	var wave := str(_selected_spawn.get("wave", ""))
	_board_footer.text = "选中：%s · time %s 秒 · 模板 %s · cell (%d,%d) · count %s · interval %s 秒%s" % [
		str(_selected_spawn.get("id", "")),
		_format_number(_numeric_value(_selected_spawn.get("time", 0.0), 0.0)),
		str(_selected_spawn.get("template_id", "")),
		cell.x,
		cell.y,
		_format_number(_numeric_value(_selected_spawn.get("count", 1), 1.0)),
		_format_number(_numeric_value(_selected_spawn.get("interval", 0.0), 0.0)),
		("" if wave == "" else " · wave %s" % wave),
	]


## 把鼠标位置换算成棋盘格。几何公式镜像 BoardView（PADDING + 居中 + 最小 cell=1）。
func _board_cell_at(point: Vector2) -> Vector2i:
	if _board == null or not is_instance_valid(_board):
		return Vector2i(-1, -1)
	var local: Vector2 = _board.get_global_transform_with_canvas().affine_inverse() * point
	var board_size_px: Vector2 = _board.size
	if local.x < 0.0 or local.y < 0.0 or local.x > board_size_px.x or local.y > board_size_px.y:
		return Vector2i(-1, -1)
	var width := _map_width()
	var height := _map_height()
	if width <= 0 or height <= 0:
		return Vector2i(-1, -1)
	var available_width := maxf(1.0, board_size_px.x - BOARD_PADDING * 2.0)
	var available_height := maxf(1.0, board_size_px.y - BOARD_PADDING * 2.0)
	var cell_size := maxf(1.0, minf(available_width / float(width), available_height / float(height)))
	var drawn := Vector2(float(width), float(height)) * cell_size
	var origin := (board_size_px - drawn) * 0.5
	var world := (local - origin) / cell_size
	return Vector2i(int(floor(world.x)), int(floor(world.y)))


# --------------------------------------------------------------------------
# 保存 / 打开 / 新建
# --------------------------------------------------------------------------

func _on_new_pressed() -> void:
	if _dirty:
		_ask_confirm(
			"放弃未保存的修改？",
			"新建关卡会丢弃当前文档里未保存的修改。",
			"放弃并新建",
			_do_new_document
		)
		return
	_do_new_document()


func _do_new_document() -> void:
	_fallback_used = false
	var document := _default_document()
	if document.is_empty():
		_set_status("无法创建默认关卡：数据层与本地兜底都不可用。", TEXT_COLOR_ERROR)
		return
	_adopt_document(document, [])
	_current_path = ""
	_using_fallback = _fallback_used
	_dirty = false
	_refresh_titles()
	if _fallback_used:
		_set_status("已新建本地兜底草稿：数据层尚未就绪，暂时无法校验 / 保存 / 打开 / 预览，其余界面可正常编辑。", TEXT_COLOR_WARN)
	else:
		_set_status("已新建默认关卡（尚未保存到文件）。", TEXT_COLOR_BODY)


func _on_open_pressed() -> void:
	_show_file_dialog("open")


func _on_save_pressed() -> void:
	if _current_path == "":
		_show_file_dialog("save")
		return
	_begin_save(_current_path)


func _on_save_as_pressed() -> void:
	_show_file_dialog("save")


func _show_file_dialog(mode: String) -> void:
	if not _data_ready():
		_set_status("数据层尚未就绪，无法读写文件。", TEXT_COLOR_WARN)
		return
	_file_mode = mode
	var dialog := _ensure_file_dialog()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE if mode == "open" else FileDialog.FILE_MODE_SAVE_FILE
	dialog.title = "打开 JSON 关卡文件" if mode == "open" else "保存为 JSON 关卡文件"
	if not _current_path.is_empty():
		dialog.current_path = _filesystem_path(_current_path)
	elif mode == "save":
		var suggested := str(_doc.get("id", "")).strip_edges()
		dialog.current_file = ("%s.json" % suggested) if not suggested.is_empty() else "level.json"
	dialog.popup_centered(Vector2i(820, 560))


## FileDialog 用 ACCESS_FILESYSTEM 浏览真实磁盘，res:// / user:// 需要先全局化。
func _filesystem_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


func _ensure_file_dialog() -> FileDialog:
	if _file_dialog != null and is_instance_valid(_file_dialog):
		return _file_dialog
	var dialog := FileDialog.new()
	dialog.name = "JsonFileDialog"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = false
	dialog.filters = PackedStringArray(["*.json ; JSON 关卡文件"])
	dialog.file_selected.connect(_on_file_selected)
	var levels_dir := ProjectSettings.globalize_path("res://data/pve/levels")
	var pve_dir := ProjectSettings.globalize_path("res://data/pve")
	if DirAccess.dir_exists_absolute(levels_dir):
		dialog.current_dir = levels_dir
	elif DirAccess.dir_exists_absolute(pve_dir):
		dialog.current_dir = pve_dir
	add_child(dialog)
	_file_dialog = dialog
	_register_dialog(dialog)
	return dialog


func _on_file_selected(path: String) -> void:
	if _file_mode == "open":
		_begin_open(path)
		return
	_begin_save(path)


func _begin_open(path: String) -> void:
	if _dirty:
		_ask_confirm(
			"放弃未保存的修改？",
			"打开 %s 会丢弃当前文档里未保存的修改。" % path,
			"放弃并打开",
			_do_open.bind(path)
		)
		return
	_do_open(path)


func _do_open(path: String) -> void:
	var errors := open_path(path)
	if errors.is_empty():
		_set_status("已打开：%s" % path, TEXT_COLOR_OK)
		return
	_set_status("打开失败：当前文档已保留。", TEXT_COLOR_ERROR)
	_show_errors("打开失败（当前文档已保留）", errors)


func _begin_save(path: String) -> void:
	var errors := try_save(path)
	if errors.is_empty():
		_show_info("保存成功", "已保存到：\n%s" % _current_path)
		return
	_set_status("保存失败：当前文档未写入磁盘。", TEXT_COLOR_ERROR)
	_show_errors("保存失败（未写入任何文件）", errors)


func _on_retry_data_layer() -> void:
	var was_ready := _data_ready()
	_load_data_layer()
	_load_tester_script()
	if _data_ready() and not was_ready and _using_fallback and not _dirty:
		_do_new_document()
	_apply_readiness()
	_refresh_validation()
	if not _data_ready():
		_set_status(_api_error, TEXT_COLOR_WARN)
		return
	_refresh_board()
	_set_status("数据层已就绪：可以校验 / 保存 / 打开。", TEXT_COLOR_OK)


# --------------------------------------------------------------------------
# 一键预览（PveTester，惰性加载）
# --------------------------------------------------------------------------

func _on_preview_pressed() -> void:
	if _tester_script == null:
		_load_tester_script()
		_apply_readiness()
	if _tester_script == null:
		_set_status("预览不可用：%s 不存在。" % TESTER_PATH, TEXT_COLOR_WARN)
		_show_info("预览不可用", "预览需要 %s（由 Tester worker 提供）。\n本编辑器不会创建这个文件，因此「一键预览」暂时置灰。" % TESTER_PATH)
		return
	if not _data_ready():
		_set_status("预览不可用：数据层尚未就绪。", TEXT_COLOR_WARN)
		return
	var form_errors := _flush_pending_edits()
	if not form_errors.is_empty():
		_show_errors("无法预览：先修正这些输入", form_errors)
		return
	var normalized := _normalized_document()
	if normalized.is_empty():
		return
	var instance = _tester_script.new()
	if not (instance is Control):
		if instance is Node:
			var stale_node: Node = instance
			stale_node.free()
		_set_status("预览不可用：pve_tester.gd 没有返回 Control。", TEXT_COLOR_ERROR)
		return
	var tester: Control = instance
	_tester = tester
	tester.name = "PveTesterPreview"
	# 直接挂在编辑器根下（不放进 _root），这样只隐藏编辑器内容，预览自己可见。
	add_child(tester)
	tester.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if tester.has_signal("back_requested"):
		tester.connect("back_requested", _on_tester_back)
	var level_errors: Array[String] = []
	if tester.has_method("set_level"):
		level_errors = _strings_from(tester.set_level(normalized))
	else:
		level_errors.append("pve_tester.gd 缺少 set_level(level)。")
	if not level_errors.is_empty():
		_show_errors("预览初始化失败（文档未保存，草稿保留）", level_errors)
		_destroy_tester()
		return
	_root.visible = false
	if _preview_hint != null and is_instance_valid(_preview_hint):
		_preview_hint.text = "预览中：编辑器已隐藏，点 Tester 的返回按钮回到编辑器（未保存草稿保留）。"
	_set_status("正在预览当前草稿（未写盘）。", TEXT_COLOR_BODY)


func _on_tester_back() -> void:
	get_window().title = "PvE 关卡编辑器"
	_destroy_tester()
	if _root != null and is_instance_valid(_root):
		_root.visible = true
	_refresh_board()
	_apply_readiness()
	_set_status("已从预览返回：未保存草稿仍然保留。", TEXT_COLOR_BODY)


func _destroy_tester() -> void:
	_painting = false
	if _tester != null and is_instance_valid(_tester):
		var tester: Node = _tester
		if tester.get_parent() == self:
			remove_child(tester)
		tester.queue_free()
	_tester = null


# --------------------------------------------------------------------------
# 表单提交（保存/预览前把输入框里的文字落到文档）
# --------------------------------------------------------------------------

func _flush_pending_edits() -> Array[String]:
	var errors: Array[String] = []
	for message in _flush_numeric_edits():
		errors.append(message)
	for message in _flush_text_edits():
		errors.append(message)
	for message in _flush_dimension_edits():
		errors.append(message)
	return errors


func _flush_numeric_edits() -> Array[String]:
	var errors: Array[String] = []
	var previous := _syncing
	_syncing = true
	for registry in [_rule_numeric, _stat_numeric, _spawn_numeric]:
		if not (registry is Array):
			continue
		var entries: Array = registry
		for entry in entries:
			if not (entry is Dictionary):
				continue
			var spin = entry.get("spin")
			if not is_instance_valid(spin):
				continue
			var spin_box: SpinBox = spin
			# Preserve source precision for untouched controls; SpinBox may display a rounded value.
			if not bool(spin_box.get_meta("pve_typed",false)): continue
			var label := str(entry.get("label", ""))
			var assign: Callable = entry.get("assign")
			var text := spin_box.get_line_edit().text.strip_edges()
			if text.is_empty():
				errors.append("「%s」不能为空。" % label)
				continue
			if not text.is_valid_float():
				errors.append("「%s」不是有效数字：%s" % [label, text])
				continue
			var parsed := text.to_float()
			if not is_finite(parsed):
				errors.append("「%s」不是有限数值：%s" % [label, text])
				continue
			if bool(entry.get("int", false)):
				if absf(parsed - round(parsed)) > 1e-9:
					errors.append("「%s」必须是整数：%s" % [label, text])
					continue
				assign.call(int(round(parsed)))
				continue
			assign.call(parsed)
	_syncing = previous
	return errors


func _flush_text_edits() -> Array[String]:
	var errors: Array[String] = []
	if is_instance_valid(_seed_rule_edit): _on_seed_rule_changed(_seed_rule_edit.text)
	if _name_edit != null and is_instance_valid(_name_edit):
		if str(_doc.get("name", "")) != _name_edit.text:
			_doc["name"] = _name_edit.text
			_mark_dirty()
	if _id_edit != null and is_instance_valid(_id_edit):
		if str(_doc.get("id", "")) != _id_edit.text:
			_doc["id"] = _id_edit.text
			_mark_dirty()
	if _desc_edit != null and is_instance_valid(_desc_edit):
		if str(_doc.get("description", "")) != _desc_edit.text:
			_doc["description"] = _desc_edit.text
			_mark_dirty()
	if _template_id_edit != null and is_instance_valid(_template_id_edit):
		var typed := _template_id_edit.text.strip_edges()
		if typed != _selected_template_id:
			for message in _rename_template(_selected_template_id, typed):
				errors.append(message)
	return errors


func _flush_dimension_edits() -> Array[String]:
	var errors: Array[String] = []
	if _width_spin != null and is_instance_valid(_width_spin):
		var typed_width := _width_spin.get_line_edit().text.strip_edges()
		if typed_width.is_valid_float():
			if _int_number(typed_width.to_float(), _map_width()) != _map_width():
				errors.append("「宽度 width」有未应用的输入：请先在输入框里按回车（改尺寸可能需要确认越界记录）。")
	if _height_spin != null and is_instance_valid(_height_spin):
		var typed_height := _height_spin.get_line_edit().text.strip_edges()
		if typed_height.is_valid_float():
			if _int_number(typed_height.to_float(), _map_height()) != _map_height():
				errors.append("「高度 height」有未应用的输入：请先在输入框里按回车（改尺寸可能需要确认越界记录）。")
	return errors


func _normalized_document() -> Dictionary:
	var errors := _validate_level(_doc)
	if not errors.is_empty():
		_show_errors("当前文档校验未通过（数据层权威结果）", errors)
		_set_status("校验未通过，无法预览。", TEXT_COLOR_ERROR)
		return {}
	var normalized := _normalize_level(_doc)
	if normalized.is_empty():
		_set_status("normalize() 没有返回对象，无法预览。", TEXT_COLOR_ERROR)
		return {}
	return normalized


# --------------------------------------------------------------------------
# 文档读写辅助
# --------------------------------------------------------------------------

func _map_dict() -> Dictionary:
	var value = _doc.get("map", null)
	if value is Dictionary:
		return value
	# 先落一个空 map 再补 deployment：_reshaped_deployment() 会回调 _map_dict()，
	# 顺序反了会无限递归（畸形文档 / 缺 map 的兜底路径）。
	var fresh := {"width": 8, "height": 6, "deployment": []}
	_doc["map"] = fresh
	fresh["deployment"] = _reshaped_deployment(8, 6)
	return fresh


func _rules_dict() -> Dictionary:
	var value = _doc.get("rules", null)
	if value is Dictionary:
		return value
	var fresh := {}
	for key in RULE_DEFAULTS.keys():
		fresh[key] = RULE_DEFAULTS[key]
	_doc["rules"] = fresh
	return fresh


func _templates() -> Dictionary:
	var value = _doc.get("enemy_templates", null)
	if value is Dictionary:
		return value
	var fresh := {}
	_doc["enemy_templates"] = fresh
	return fresh


func _spawns() -> Array:
	var value = _doc.get("spawns", null)
	if value is Array:
		return value
	var fresh: Array = []
	_doc["spawns"] = fresh
	return fresh


func _template_record(template_id: String) -> Dictionary:
	if template_id.is_empty():
		return {}
	var templates := _templates()
	var value = templates.get(template_id, null)
	if value is Dictionary:
		return value
	return {}


func _template_stats(record: Dictionary) -> Dictionary:
	var value = record.get("stats", null)
	if value is Dictionary:
		return value
	var fresh: Dictionary = _default_stats(str(record.get("class_id", "warrior")))
	record["stats"] = fresh
	return fresh


func _default_stats(class_id: String) -> Dictionary:
	var key := class_id
	if not DEFAULT_STATS.has(key):
		key = "warrior"
	return (DEFAULT_STATS[key] as Dictionary).duplicate(true)


func _map_width() -> int:
	return maxi(1, _int_number(_map_dict().get("width", 8), 8))


func _map_height() -> int:
	return maxi(1, _int_number(_map_dict().get("height", 6), 6))


func _deployment_rows() -> Array:
	var rows = _map_dict().get("deployment", null)
	if rows is Array:
		return rows
	if rows is PackedStringArray:
		var packed: PackedStringArray = rows
		var converted: Array = []
		for row in packed:
			converted.append(str(row))
		_map_dict()["deployment"] = converted
		return converted
	var fresh: Array = []
	_map_dict()["deployment"] = fresh
	return fresh


## 只做补 0 的整形；当地图变小时按新宽度截断（截断已部署格的后果由改尺寸对话框先行告知）。
func _reshaped_deployment(width: int, height: int) -> Array:
	var source: Array = _deployment_rows()
	var rows: Array = []
	for row_index in range(height):
		var row := ""
		if row_index < source.size():
			row = str(source[row_index])
		if row.length() > width:
			row = row.substr(0, width)
		while row.length() < width:
			row = row + "0"
		rows.append(row)
	return rows


func _deployment_at(cell: Vector2i) -> int:
	if not _cell_in_map(cell):
		return 0
	var rows := _deployment_rows()
	if cell.y >= rows.size():
		return 0
	var row := str(rows[cell.y])
	if cell.x >= row.length():
		return 0
	var symbol := row.substr(cell.x, 1)
	if not symbol.is_valid_int():
		return 0
	return int(symbol)


func _cell_in_map(cell: Vector2i) -> bool:
	return _cell_in_map_size(cell, _map_width(), _map_height())


func _cell_in_map_size(cell: Vector2i, width: int, height: int) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func _record_cell(record: Dictionary) -> Vector2i:
	var value = record.get("cell", null)
	if value is Array:
		var cell: Array = value
		if cell.size() >= 2:
			var x_value = cell[0]
			var y_value = cell[1]
			if (x_value is int or x_value is float) and (y_value is int or y_value is float):
				return Vector2i(_int_number(x_value, 0), _int_number(y_value, 0))
	return Vector2i(-1, -1)


func _spawn_index(record: Dictionary) -> int:
	var spawns := _spawns()
	for index in range(spawns.size()):
		if is_same(spawns[index], record):
			return index
	return -1


func _spawn_ids() -> Array:
	var ids: Array = []
	for record in _spawns():
		if record is Dictionary:
			ids.append(str(record.get("id", "")))
	return ids


func _unique_id(existing: Array, prefix: String) -> String:
	var index := 1
	while existing.has("%s%d" % [prefix, index]):
		index += 1
		if index > 100000:
			break
	return "%s%d" % [prefix, index]


func _suggested_spawn_time() -> float:
	var latest := 0.0
	for record in _spawns():
		if record is Dictionary:
			latest = maxf(latest, _numeric_value(record.get("time", 0.0), 0.0))
	return round(latest + 1.0)


func _template_reference_count(template_id: String) -> int:
	var count := 0
	for record in _spawns():
		if record is Dictionary and str(record.get("template_id", "")) == template_id:
			count += 1
	return count


func _out_of_bounds_spawns(width: int, height: int) -> Array:
	var out: Array = []
	for record in _spawns():
		if not (record is Dictionary):
			continue
		var cell := _record_cell(record)
		if cell.x < 0 or cell.y < 0:
			continue
		if cell.x < width and cell.y < height:
			continue
		out.append("%s（cell %d,%d）" % [str(record.get("id", "?")), cell.x, cell.y])
	return out


func _trimmed_deployment_cells(width: int, height: int) -> int:
	var count := 0
	var rows := _deployment_rows()
	for row_index in range(rows.size()):
		var row := str(rows[row_index])
		for column in range(row.length()):
			if row.substr(column, 1) != "1":
				continue
			if row_index >= height or column >= width:
				count += 1
	return count


## 未知字段绝不静默丢弃：把 validate 之后 normalize 可能忽略的键按字段路径搬回文档，
## 并把路径列在界面上；保存时数据层仍会按字段路径报错（错误可见，不是消失）。
func _merge_unknown_fields(source: Variant, target: Dictionary, notices: Array[String], path: String) -> void:
	if not (source is Dictionary):
		return
	var source_dictionary: Dictionary = source
	for key in source_dictionary.keys():
		var key_text := str(key)
		var field_path := key_text if path.is_empty() else "%s.%s" % [path, key_text]
		if not target.has(key):
			target[key] = source_dictionary[key]
			notices.append("保留未知字段 %s" % field_path)
			continue
		var source_value = source_dictionary[key]
		var target_value = target[key]
		if target_value is Dictionary and source_value is Dictionary:
			_merge_unknown_fields(source_value, target_value, notices, field_path)
		elif target_value is Array and source_value is Array:
			_merge_unknown_arrays(source_value, target_value, notices, field_path)


func _merge_unknown_arrays(source: Array, target: Array, notices: Array[String], path: String) -> void:
	for source_item in source:
		if not (source_item is Dictionary):
			continue
		var item_id := str(source_item.get("id", ""))
		if item_id.is_empty():
			continue
		for target_item in target:
			if target_item is Dictionary and str(target_item.get("id", "")) == item_id:
				_merge_unknown_fields(source_item, target_item, notices, "%s[%s]" % [path, item_id])
				break


# --------------------------------------------------------------------------
# 对话框与文本辅助
# --------------------------------------------------------------------------

func _register_dialog(dialog: Node) -> void:
	_dialogs.append(dialog)


func _dialog_open() -> bool:
	var alive: Array = []
	var opened := false
	for dialog in _dialogs:
		if not is_instance_valid(dialog):
			continue
		alive.append(dialog)
		var window: Window = dialog
		if window.visible:
			opened = true
	_dialogs = alive
	if _file_dialog != null and is_instance_valid(_file_dialog) and _file_dialog.visible:
		opened = true
	return opened


func _ask_confirm(title: String, text: String, ok_text: String, on_ok: Callable) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = title
	dialog.dialog_text = text
	dialog.ok_button_text = ok_text
	dialog.cancel_button_text = "取消"
	dialog.confirmed.connect(on_ok)
	dialog.confirmed.connect(_free_dialog.bind(dialog))
	dialog.canceled.connect(_free_dialog.bind(dialog))
	dialog.close_requested.connect(_free_dialog.bind(dialog))
	_register_dialog(dialog)
	add_child(dialog)
	dialog.popup_centered(Vector2i(600, 220))


func _show_errors(title: String, errors: Array) -> void:
	var lines := PackedStringArray()
	var total := errors.size()
	var shown := mini(total, MAX_DIALOG_ERRORS)
	for index in range(shown):
		lines.append("· %s" % str(errors[index]))
	if total > shown:
		lines.append("…另有 %d 条，详见右侧校验面板。" % (total - shown))
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = "\n".join(lines)
	dialog.ok_button_text = "知道了"
	dialog.confirmed.connect(_free_dialog.bind(dialog))
	dialog.close_requested.connect(_free_dialog.bind(dialog))
	_register_dialog(dialog)
	add_child(dialog)
	dialog.popup_centered(Vector2i(720, 320))


func _show_info(title: String, text: String) -> void:
	var dialog := AcceptDialog.new()
	dialog.title = title
	dialog.dialog_text = text
	dialog.ok_button_text = "好"
	dialog.confirmed.connect(_free_dialog.bind(dialog))
	dialog.close_requested.connect(_free_dialog.bind(dialog))
	_register_dialog(dialog)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 220))


func _free_dialog(dialog: Node) -> void:
	if dialog == null or not is_instance_valid(dialog):
		return
	if dialog.is_queued_for_deletion():
		return
	dialog.queue_free()


func _set_status(text: String, color: Color) -> void:
	if _status_label == null or not is_instance_valid(_status_label):
		return
	_status_label.text = text
	_status_label.add_theme_color_override("font_color", color)


func _strings_from(value: Variant) -> Array[String]:
	var out: Array[String] = []
	if value is Array:
		var items: Array = value
		for item in items:
			out.append(str(item))
		return out
	if value is PackedStringArray:
		var texts: PackedStringArray = value
		for item in texts:
			out.append(str(item))
		return out
	if value is String:
		var single: String = value
		if not single.is_empty():
			out.append(single)
	return out


func _sorted_keys(source: Dictionary) -> Array:
	var keys: Array = []
	for key in source.keys():
		keys.append(str(key))
	keys.sort()
	return keys


func _numeric_value(value: Variant, fallback: float) -> float:
	if value is int or value is float:
		var number := float(value)
		if is_finite(number):
			return number
	return fallback


func _int_number(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		var number := float(value)
		if is_finite(number):
			return int(round(number))
	return fallback


func _format_number(value: float) -> String:
	if not is_finite(value):
		return "0"
	if absf(value - round(value)) < 1e-9:
		return str(int(round(value)))
	var text := String.num(value, 4)
	if text.contains("."):
		text = text.rstrip("0")
		text = text.rstrip(".")
	if text.is_empty() or text == "-":
		return "0"
	return text
