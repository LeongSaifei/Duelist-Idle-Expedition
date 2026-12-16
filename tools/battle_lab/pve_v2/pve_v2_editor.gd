extends Control

const PriestBoss := preload("res://tools/battle_lab/pve_v2/priest_boss.gd")
const TankBoss := preload("res://tools/battle_lab/pve_v2/tank_boss.gd")
const MageBoss := preload("res://tools/battle_lab/pve_v2/mage_boss.gd")
const WarriorBoss := preload("res://tools/battle_lab/pve_v2/warrior_boss.gd")

## PvE v2 关卡编辑器（schema 2）。
##
## 契约见 .local/tasks/pve_v2_20261028/API.md 第 6 节与 TASK_F.md：
##   * 地形/部署画笔、每波敌人放置（波内不同格、可跨波复用、不得落在部署区）、
##     模板编辑（职业 + 10 个标量，含全数值预览）、规则、波次增删/上下移动/改名、
##     JSON 载入/保存。
##   * 保存、载入、预览前都跑 v2_level.validate（含部署互斥与对角缝）；不静默修复。
##   * 载入/保存失败事务性保留当前文档。
##   * 脏草稿返回/关闭需确认丢弃；预览只对“已保存且此后未修改”的文档开放。
##
## 本脚本只编辑关卡文档，不编辑我方阵容：编辑器预览一律传空 placements（[]），
## 不伪造玩家单位。

signal back_requested

const V2Level := preload("res://tools/battle_lab/pve_v2/v2_level.gd")
const BATTLE_CONFIG := preload("res://tools/battle_lab/pve_v2/compat_config.gd")
const BoardView := preload("res://tools/battle_lab/pve_v2/board_view.gd")
const ToolTheme := preload("res://tools/battle_lab/pve_v2/tool_theme.gd")

const TERRAIN_CHARS := [".", "#"]
const TERRAIN_LABELS := {
	".": "地面 .",
	"#": "障碍 #",
}
const DEPLOYMENT_VALUES := ["0", "1"]
const DEPLOYMENT_LABELS := {
	"0": "0 非部署格",
	"1": "1 玩家部署格",
}
const BRUSHES := ["terrain", "deployment", "enemy", "fixed_enemy"]
const BRUSH_LABELS := ["地形", "部署区", "敌兵", "切换敌人固定"]
const CLASS_LABELS := {
	"tank": "坦克",
	"warrior": "战士",
	"mage": "法师",
	"archer": "射手",
}
const STAT_LABELS := {
	"hp": "生命 hp",
	"damage": "伤害 damage",
	"attack_interval": "攻击间隔 attack_interval",
	"range": "射程 range",
	"windup": "前摇 windup",
	"backswing": "后摇 backswing",
	"move_speed": "移动速度 move_speed",
	"radius": "受击半径 radius",
	"projectile_speed": "弹速 projectile_speed",
	"aoe_radius": "范围半径 aoe_radius",
}
const HEADER_FIELDS := ["id", "name", "description"]
const RULE_FIELDS := ["max_units", "timeout", "default_seed"]
const MAX_MESSAGES := 200
const PREVIEW_SCRIPT_PATH := "res://tools/battle_lab/pve_v2/pve_v2_preview.gd"
const DEFAULT_SAVE_NAME := "pve_v2_level.json"

# --------------------------------------------------------------------------
# 文档状态
# --------------------------------------------------------------------------

var _document: Dictionary = {}
var _dirty := false
var _document_path := ""
var _saved_signature := ""
var _wave_index := 0
var _brush := "terrain"
var _terrain_brush := "."
var _deployment_brush := "1"
var _selected_template := ""
var _messages: Array[String] = []
var _status_text := ""
var _updating := false
var _preview_overlay: Control = null

# 控件
var _title_label: Label = null
var _board: Control = null
var _brush_option: OptionButton = null
var _terrain_option: OptionButton = null
var _deployment_option: OptionButton = null
var _enemy_template_option: OptionButton = null
var _brush_hint_label: Label = null
var _path_label: Label = null
var _meta_id_edit: LineEdit = null
var _meta_name_edit: LineEdit = null
var _meta_description_edit: LineEdit = null
var _rules_max_units: SpinBox = null
var _rules_timeout: SpinBox = null
var _seed_edit: LineEdit = null
var _wave_option: OptionButton = null
var _wave_name_edit: LineEdit = null
var _wave_info_label: Label = null
var _wave_up_button: Button = null
var _wave_down_button: Button = null
var _wave_remove_button: Button = null
var _template_edit_option: OptionButton = null
var _template_class_option: OptionButton = null
var _stats_preview_label: Label = null
var _stat_spins: Dictionary = {}
var _message_view: RichTextLabel = null
var _preview_button: Button = null
var _back_button: Button = null
var _validate_button: Button = null
var _discard_dialog: ConfirmationDialog = null
var _open_dialog: FileDialog = null
var _save_dialog: FileDialog = null


# --------------------------------------------------------------------------
# 生命周期
# --------------------------------------------------------------------------

func _ready() -> void:
	ToolTheme.apply(self)
	_build_ui()
	if _document.is_empty():
		_adopt_document(V2Level.default_level(), "", false, "已载入默认关卡 v2_starter（尚未保存到文件）")
	else:
		_refresh_all()


func _exit_tree() -> void:
	close_intel_preview()


# --------------------------------------------------------------------------
# 冻结公开 API（API.md §6）
# --------------------------------------------------------------------------

func get_document() -> Dictionary:
	return _document.duplicate(true)


## 用内存文档替换当前文档。校验失败返回错误并保持旧文档（事务性）。
func load_document(level: Dictionary) -> Array[String]:
	var errors := V2Level.validate(level)
	if not errors.is_empty():
		_report_errors(errors)
		_refresh_all()
		return errors
	_adopt_document(level, "", false, "已载入内存文档（尚未保存到文件；保存后才可预览情报）")
	return []


## 校验后写盘。失败时当前文档与脏标记完全不变。
func try_save(path: String) -> Array[String]:
	var errors: Array[String] = []
	if path.strip_edges().is_empty():
		errors.append("保存路径不能为空")
		_report_errors(errors)
		return errors
	var document_errors := V2Level.validate(_document)
	if not document_errors.is_empty():
		_report_errors(document_errors)
		return document_errors
	var save_errors := V2Level.save_level(path, _document)
	if not save_errors.is_empty():
		_report_errors(save_errors)
		return save_errors
	_document_path = path
	_saved_signature = _signature()
	_dirty = false
	_push_message("✓ 已保存到 %s" % path)
	_refresh_preview_button()
	return []


## 读盘 + 校验后替换当前文档。失败时保留旧文档（事务性）。
func open_path(path: String) -> Array[String]:
	var result := V2Level.load_level(path)
	var errors: Array[String] = []
	for message in result.get("errors", []):
		errors.append(String(message))
	if not errors.is_empty():
		_report_errors(errors)
		return errors
	_adopt_document(result["level"], path, true, "✓ 已打开 %s" % path)
	return []


func request_back() -> void:
	if not _dirty:
		back_requested.emit()
		return
	_show_discard_dialog()


func is_dirty() -> bool:
	return _dirty


## 只有“文件保存成功且此后未修改且当前文档合法”才可预览情报。
func can_preview_intel() -> bool:
	if _dirty or _saved_signature.is_empty():
		return false
	if _signature() != _saved_signature:
		return false
	return V2Level.validate(_document).is_empty()


# --------------------------------------------------------------------------
# 编辑器扩展 API（UI/测试使用，不属于冻结契约）
# --------------------------------------------------------------------------

func has_pending_discard_confirmation() -> bool:
	return _discard_dialog != null and _discard_dialog.visible


func set_back_available(available: bool) -> void:
	if _back_button != null:
		_back_button.visible = available


func get_status_text() -> String:
	return _status_text


func get_document_path() -> String:
	return _document_path


func set_wave_index(index: int) -> void:
	var waves := _waves()
	if index < 0 or index >= waves.size():
		return
	_wave_index = index
	_refresh_waves()
	_refresh_board()


func get_wave_index() -> int:
	return _wave_index


func get_wave_count() -> int:
	return _waves().size()


func set_brush(mode: String) -> void:
	if not BRUSHES.has(mode):
		return
	_brush = mode
	if _brush_option != null:
		_updating = true
		_brush_option.select(maxi(BRUSHES.find(mode), 0))
		_updating = false
	_refresh_brush_hint()


func get_brush() -> String:
	return _brush


func set_terrain_brush(char: String) -> void:
	if not TERRAIN_CHARS.has(char):
		return
	_terrain_brush = char
	if _terrain_option != null:
		_updating = true
		_terrain_option.select(maxi(TERRAIN_CHARS.find(char), 0))
		_updating = false
	_refresh_brush_hint()


func get_terrain_brush() -> String:
	return _terrain_brush


func set_deployment_brush(value: String) -> void:
	if not DEPLOYMENT_VALUES.has(value):
		return
	_deployment_brush = value
	if _deployment_option != null:
		_updating = true
		_deployment_option.select(maxi(DEPLOYMENT_VALUES.find(value), 0))
		_updating = false
	_refresh_brush_hint()


func get_deployment_brush() -> String:
	return _deployment_brush


func set_selected_template(template_id: String) -> void:
	if not _templates().has(template_id):
		return
	_selected_template = template_id
	_refresh_templates()


func get_selected_template() -> String:
	return _selected_template


## 编辑单个地形字符；非法（对角缝、障碍压在部署格等）立即拒绝并保持文档。
func paint_terrain(cell: Vector2i, char: String) -> Array[String]:
	if not TERRAIN_CHARS.has(char):
		return _fail("地形只能是 . / # 之一，实际为 \"%s\"" % char)
	if not _cell_in_bounds(cell):
		return _fail("格 %s 超出棋盘范围" % _cell_text(cell))
	var doc := _document.duplicate(true)
	var map_data: Dictionary = doc.get("map", {})
	var rows: Array = map_data.get("terrain", [])
	var row := String(rows[cell.y])
	rows[cell.y] = row.substr(0, cell.x) + char + row.substr(cell.x + 1)
	map_data["terrain"] = rows
	doc["map"] = map_data
	return _apply_change(doc, "地形 %s -> %s" % [_cell_text(cell), TERRAIN_LABELS.get(char, char)])


## 编辑单个部署格 0/1；把敌人所在格改成 1 会被全波次互斥规则拒绝。
func paint_deployment(cell: Vector2i, value: String) -> Array[String]:
	if not DEPLOYMENT_VALUES.has(value):
		return _fail("部署格只能是字符 0 或 1，实际为 \"%s\"" % value)
	if not _cell_in_bounds(cell):
		return _fail("格 %s 超出棋盘范围" % _cell_text(cell))
	var doc := _document.duplicate(true)
	var map_data: Dictionary = doc.get("map", {})
	var rows: Array = map_data.get("deployment", [])
	var row := String(rows[cell.y])
	rows[cell.y] = row.substr(0, cell.x) + value + row.substr(cell.x + 1)
	map_data["deployment"] = rows
	doc["map"] = map_data
	return _apply_change(doc, "部署区 %s -> %s" % [_cell_text(cell), DEPLOYMENT_LABELS.get(value, value)])


## 在当前（或指定）波放置一名敌人。空 template_id 表示使用左侧选中的模板。
func place_enemy(wave_index: int, cell: Vector2i, template_id: String = "") -> Array[String]:
	var waves := _waves()
	if wave_index < 0 or wave_index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [wave_index + 1, waves.size()])
	var templates := _templates()
	var chosen := template_id if not template_id.is_empty() else _selected_template
	if chosen.is_empty() or not templates.has(chosen):
		return _fail("第%d波：敌人模板 \"%s\" 不存在" % [wave_index + 1, chosen])
	if not _cell_in_bounds(cell):
		return _fail("第%d波：格 %s 超出棋盘范围" % [wave_index + 1, _cell_text(cell)])
	var label := _wave_label(wave_index)
	if _deployment_at(cell) == "1":
		return _fail("%s：格 %s 在玩家部署区内（deployment=\"1\"）。整个部署区必须与所有波次的敌人格互斥，不能放置敌人。" % [label, _cell_text(cell)])
	if _terrain_at(cell) == "#":
		return _fail("%s：格 %s 是障碍格 #，不能放置敌人。" % [label, _cell_text(cell)])
	for enemy in _as_array(waves[wave_index].get("enemies", [])):
		if _cell_from_array(_as_dict(enemy).get("cell", [])) == cell:
			return _fail("%s：格 %s 已有敌人。同一波内每格只能有一名敌人，同一格可以跨波复用。" % [label, _cell_text(cell)])
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var wave: Dictionary = doc_waves[wave_index]
	var enemies: Array = wave.get("enemies", [])
	enemies.append({"id": _next_enemy_id(doc), "template_id": chosen, "cell": [cell.x, cell.y]})
	wave["enemies"] = enemies
	doc_waves[wave_index] = wave
	doc["waves"] = doc_waves
	return _apply_change(doc, "%s：在格 %s 放置敌人（模板 %s）" % [label, _cell_text(cell), chosen])


## 删除某波某格的敌人。空格的删除是无声 no-op；删除最后一名敌人会被校验拒绝。
func remove_enemy(wave_index: int, cell: Vector2i) -> Array[String]:
	var waves := _waves()
	if wave_index < 0 or wave_index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [wave_index + 1, waves.size()])
	var enemies: Array = waves[wave_index].get("enemies", [])
	var found := -1
	for index in enemies.size():
		if _cell_from_array(_as_dict(enemies[index]).get("cell", [])) == cell:
			found = index
			break
	if found < 0:
		_set_status("%s：格 %s 没有敌人，无需删除。" % [_wave_label(wave_index), _cell_text(cell)])
		return []
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var wave: Dictionary = doc_waves[wave_index]
	var doc_enemies: Array = wave.get("enemies", [])
	doc_enemies.remove_at(found)
	wave["enemies"] = doc_enemies
	doc_waves[wave_index] = wave
	doc["waves"] = doc_waves
	return _apply_change(doc, "%s：已删除格 %s 的敌人（%s）" % [_wave_label(wave_index), _cell_text(cell), String(_as_dict(enemies[found]).get("id", ""))])


## 按 id 把敌人移动到另一格（拖动）。非法目标格由校验拒绝。
func move_enemy(wave_index: int, enemy_id: String, cell: Vector2i) -> Array[String]:
	var waves := _waves()
	if wave_index < 0 or wave_index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [wave_index + 1, waves.size()])
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var wave: Dictionary = doc_waves[wave_index]
	var enemies: Array = wave.get("enemies", [])
	var found := -1
	for index in enemies.size():
		if String(_as_dict(enemies[index]).get("id", "")) == enemy_id:
			found = index
			break
	if found < 0:
		return _fail("%s：没有 id 为 \"%s\" 的敌人" % [_wave_label(wave_index), enemy_id])
	var enemy: Dictionary = enemies[found]
	enemy["cell"] = [cell.x, cell.y]
	enemies[found] = enemy
	wave["enemies"] = enemies
	doc_waves[wave_index] = wave
	doc["waves"] = doc_waves
	return _apply_change(doc, "%s：敌人 %s 移动到格 %s" % [_wave_label(wave_index), enemy_id, _cell_text(cell)])


func set_header(field: String, text: String) -> Array[String]:
	if not HEADER_FIELDS.has(field):
		return _fail("关卡头字段只能是 id / name / description，实际为 \"%s\"" % field)
	var doc := _document.duplicate(true)
	doc[field] = text
	return _apply_change(doc, "关卡 %s 已更新" % field)


func set_rule(key: String, value: Variant) -> Array[String]:
	if not RULE_FIELDS.has(key):
		return _fail("规则字段只能是 max_units / timeout / default_seed，实际为 \"%s\"" % key)
	var doc := _document.duplicate(true)
	var rules: Dictionary = doc.get("rules", {})
	match key:
		"max_units":
			rules["max_units"] = int(round(float(value)))
		"timeout":
			rules["timeout"] = float(value)
		"default_seed":
			rules["default_seed"] = int(round(float(value)))
	doc["rules"] = rules
	return _apply_change(doc, "规则 %s 已更新为 %s" % [key, _value_text(value)])


func set_template_class(template_id: String, class_id: String) -> Array[String]:
	var templates := _templates()
	if not templates.has(template_id):
		return _fail("模板 \"%s\" 不存在" % template_id)
	var doc := _document.duplicate(true)
	var template: Dictionary = doc["enemy_templates"][template_id]
	template["class_id"] = class_id
	doc["enemy_templates"][template_id] = template
	return _apply_change(doc, "模板 %s 职业 -> %s" % [template_id, class_id])


func set_template_stat(template_id: String, field: String, value: float) -> Array[String]:
	var templates := _templates()
	if not templates.has(template_id):
		return _fail("模板 \"%s\" 不存在" % template_id)
	if not BATTLE_CONFIG.class_fields().has(field):
		return _fail("未知统计字段 \"%s\"（只允许 %s）" % [field, ", ".join(BATTLE_CONFIG.class_fields())])
	var doc := _document.duplicate(true)
	var template: Dictionary = doc["enemy_templates"][template_id]
	var stats: Dictionary = template.get("stats", {})
	stats[field] = float(value)
	template["stats"] = stats
	doc["enemy_templates"][template_id] = template
	return _apply_change(doc, "模板 %s.%s = %s" % [template_id, field, _num(value)])


## 模板全数值预览（含职业默认补齐值与派生值）。
func get_template_stats_text(template_id: String) -> String:
	var templates := _templates()
	if not templates.has(template_id):
		return "模板 \"%s\" 不存在" % template_id
	var template := _as_dict(templates[template_id])
	var class_id := String(template.get("class_id", ""))
	var stats := V2Level.template_stats(_document, template_id)
	if stats.is_empty():
		return "模板 \"%s\" 的职业 \"%s\" 未知，无法计算默认数值" % [template_id, class_id]
	var lines: Array[String] = []
	var display_name := String(template.get("name", ""))
	if display_name.is_empty():
		display_name = template_id
	if template.get("boss") == PriestBoss.PROFILE:
		return "%s · 生命 %s\n%s" % [display_name, _num(float(stats["hp"])), PriestBoss.summary()]
	if template.get("boss") == MageBoss.PROFILE:
		return "%s · 生命 %s\n%s" % [display_name, _num(float(stats["hp"])), MageBoss.summary(template)]
	if template.get("boss") == WarriorBoss.PROFILE:
		return "%s · 生命 %s\n%s" % [display_name, _num(float(stats["hp"])), WarriorBoss.SUMMARY]
	if template.get("boss") == "artillery":
		var artillery := preload("res://tools/battle_lab/pve_v2/artillery_boss.gd")
		return "%s · 生命 %s\n%s" % [display_name, _num(float(stats["hp"])), artillery.SUMMARY]
	lines.append("%s（%s，职业 %s / %s）" % [display_name, template_id, class_id, CLASS_LABELS.get(class_id, class_id)])
	for field in BATTLE_CONFIG.class_fields():
		lines.append("    %s = %s" % [STAT_LABELS.get(field, field), _num(float(stats.get(field, 0.0)))])
	var radius := float(stats.get("radius", 0.0))
	var interval := float(stats.get("attack_interval", 0.0))
	var damage := float(stats.get("damage", 0.0))
	var dps := 0.0
	if interval > 0.0:
		dps = damage / interval
	lines.append("    受击半径（只影响受击/绘制，不参与寻路）= %s" % _num(radius))
	lines.append("    绘制直径 = %s" % _num(radius * 2.0))
	lines.append("    每秒伤害 ≈ %s" % _num(dps))
	lines.append("    射程语义 = 攻击者中心到目标受击边缘")
	var description := String(template.get("description", ""))
	if not description.is_empty():
		lines.append("    说明：%s" % description)
	return "\n".join(lines)


func add_wave() -> Array[String]:
	var doc := _document.duplicate(true)
	var waves: Array = doc.get("waves", [])
	if waves.size() >= V2Level.MAX_WAVES:
		return _fail("波次数量已达上限 %d" % V2Level.MAX_WAVES)
	var template_id := _first_template_id(doc)
	if template_id.is_empty():
		return _fail("至少需要一个敌人模板才能新增波次")
	var cell := _first_placeable_cell(doc)
	if cell.x < 0:
		return _fail("没有可放置敌人的格子：整个部署区都不能放敌人，请先调整部署区或地形")
	var wave_number := waves.size() + 1
	waves.append({
		"id": _next_wave_id(doc),
		"name": "第%d波" % wave_number,
		"enemies": [{"id": _next_enemy_id(doc), "template_id": template_id, "cell": [cell.x, cell.y]}],
	})
	doc["waves"] = waves
	var result := _apply_change(doc, "已新增第%d波（默认在 %s 放置 1 名敌人，可在右侧改名或调整）" % [wave_number, _cell_text(cell)])
	if result.is_empty():
		_wave_index = waves.size() - 1
		_refresh_waves()
		_refresh_board()
	return result


func remove_wave(index: int) -> Array[String]:
	var waves := _waves()
	if index < 0 or index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [index + 1, waves.size()])
	if waves.size() <= 1:
		return _fail("至少需要保留一波：不能删除最后一波")
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var removed_name := String(_as_dict(doc_waves[index]).get("name", ""))
	doc_waves.remove_at(index)
	doc["waves"] = doc_waves
	var suffix := ""
	if not removed_name.is_empty():
		suffix = "（%s）" % removed_name
	var result := _apply_change(doc, "已删除第%d波%s" % [index + 1, suffix])
	if result.is_empty():
		_wave_index = clampi(_wave_index, 0, maxi(doc_waves.size() - 1, 0))
		_refresh_waves()
		_refresh_board()
	return result


func move_wave(index: int, delta: int) -> Array[String]:
	var waves := _waves()
	var target := index + delta
	if index < 0 or index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [index + 1, waves.size()])
	if target < 0 or target >= waves.size():
		return _fail("第%d波无法移动到第%d位：超出波次范围" % [index + 1, target + 1])
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var moved: Dictionary = doc_waves[index]
	doc_waves.remove_at(index)
	doc_waves.insert(target, moved)
	doc["waves"] = doc_waves
	var result := _apply_change(doc, "第%d波已移动到第%d位" % [index + 1, target + 1])
	if result.is_empty():
		if _wave_index == index:
			_wave_index = target
		elif _wave_index == target:
			_wave_index = index
		_refresh_waves()
		_refresh_board()
	return result


func set_wave_name(index: int, text: String) -> Array[String]:
	var waves := _waves()
	if index < 0 or index >= waves.size():
		return _fail("第%d波不存在（当前共 %d 波）" % [index + 1, waves.size()])
	var doc := _document.duplicate(true)
	var doc_waves: Array = doc["waves"]
	var wave: Dictionary = doc_waves[index]
	wave["name"] = text
	doc_waves[index] = wave
	doc["waves"] = doc_waves
	return _apply_change(doc, "第%d波改名为 \"%s\"" % [index + 1, text])


## 打开静态情报预览（只读）。空阵容可用：编辑器只编辑关卡，不伪造我方单位。
func open_intel_preview() -> Array[String]:
	var errors: Array[String] = []
	if not can_preview_intel():
		errors.append("情报预览只对“已保存且此后未修改”的关卡开放：请先保存，并停止修改后再打开。")
		_report_errors(errors)
		return errors
	close_intel_preview()
	var preview_script = load(PREVIEW_SCRIPT_PATH)
	if preview_script is Script:
		var instance = (preview_script as Script).new()
		if instance is Control and instance.has_method("set_context"):
			var preview_errors: Array = instance.set_context(_document.duplicate(true), [])
			var reported: Array[String] = []
			for message in preview_errors:
				reported.append(String(message))
			if reported.is_empty():
				_open_preview_overlay(instance as Control, "情报预览（只读静态信息）")
				_push_message("✓ 已打开情报预览：只读初始状态，不模拟未来。")
				return []
			if _only_empty_roster_error(reported):
				# 预览组件要求至少 1 名玩家。编辑器文档没有阵容，回退到内置的
				# 关卡静态情报（波次敌阵/模板全数值/规则），绝不伪造玩家单位。
				if instance is Node:
					(instance as Node).free()
				_open_document_intel_overlay()
				_push_message("✓ 已打开关卡静态情报（编辑器文档不含我方阵容，故不显示索敌/路线）。")
				return []
			if instance is Node:
				(instance as Node).free()
			_report_errors(reported)
			return reported
		if instance is Node:
			(instance as Node).free()
	_open_document_intel_overlay()
	_push_message("✓ 已打开关卡静态情报（预览组件不可用；仍只读展示文档）。")
	return []


func close_intel_preview() -> void:
	if _preview_overlay != null and is_instance_valid(_preview_overlay):
		_preview_overlay.queue_free()
	_preview_overlay = null


func is_preview_open() -> bool:
	return _preview_overlay != null and is_instance_valid(_preview_overlay)


# --------------------------------------------------------------------------
# 文档操作
# --------------------------------------------------------------------------

func _adopt_document(level: Dictionary, path: String, file_backed: bool, message: String) -> void:
	_document = _materialize(level)
	_wave_index = 0
	_dirty = false
	_document_path = path
	_saved_signature = _signature() if file_backed else ""
	_selected_template = _first_template_id(_document)
	_messages.clear()
	_refresh_all()
	if not message.is_empty():
		_push_message(message)


## 编辑器始终显式保存地形行：缺省地形（省略字段 = 全地面）在这里物化为 '.' 行。
func _materialize(level: Dictionary) -> Dictionary:
	var doc := V2Level.normalize(level)
	var map_data: Dictionary = doc.get("map", {})
	if not map_data.has("terrain"):
		var rows: Array = []
		var width := maxi(int(map_data.get("width", 0)), 0)
		var height := maxi(int(map_data.get("height", 0)), 0)
		for _row in height:
			rows.append(".".repeat(width))
		map_data["terrain"] = rows
		doc["map"] = map_data
	return doc


func _signature() -> String:
	return JSON.stringify(_document)


## 所有编辑的统一提交点：normalize + validate（含部署互斥与对角缝），失败回滚。
func _apply_change(candidate: Dictionary, message: String) -> Array[String]:
	var normalized := V2Level.normalize(candidate)
	var errors := V2Level.validate(normalized)
	if not errors.is_empty():
		_report_errors(errors)
		_refresh_all()
		return errors
	var before := _signature()
	_document = normalized
	if _signature() == before:
		_set_status("没有变化：%s" % message)
		return []
	_dirty = true
	_push_message("✓ " + message)
	_refresh_all()
	return []


func _fail(message: String) -> Array[String]:
	var errors: Array[String] = [message]
	_report_errors(errors)
	return errors


func _waves() -> Array:
	return _as_array(_document.get("waves", []))


func _templates() -> Dictionary:
	return _as_dict(_document.get("enemy_templates", {}))


func _wave_label(index: int) -> String:
	return "第%d波" % (index + 1)


func _template_ids() -> Array[String]:
	var ids: Array[String] = []
	var templates := _templates()
	for key in templates.keys():
		ids.append(String(key))
	ids.sort()
	return ids


func _first_template_id(document: Dictionary) -> String:
	var keys: Array = document.get("enemy_templates", {}).keys()
	if keys.is_empty():
		return ""
	keys.sort()
	return String(keys[0])


func _next_wave_id(document: Dictionary) -> String:
	var used := {}
	for wave in _as_array(document.get("waves", [])):
		used[String(_as_dict(wave).get("id", ""))] = true
	var candidate := 1
	while used.has("w%d" % candidate):
		candidate += 1
	return "w%d" % candidate


func _next_enemy_id(document: Dictionary) -> String:
	var highest := 0
	for wave in _as_array(document.get("waves", [])):
		for enemy in _as_array(_as_dict(wave).get("enemies", [])):
			var unit_id := String(_as_dict(enemy).get("id", ""))
			if not unit_id.begins_with("e"):
				continue
			var digits := unit_id.substr(1)
			if digits.is_empty() or not digits.is_valid_int():
				continue
			highest = maxi(highest, int(digits))
	return "e%d" % (highest + 1)


func _first_placeable_cell(document: Dictionary) -> Vector2i:
	var map_data := _as_dict(document.get("map", {}))
	var width := maxi(int(map_data.get("width", 0)), 0)
	var height := maxi(int(map_data.get("height", 0)), 0)
	for y in height:
		for x in width:
			var cell := Vector2i(x, y)
			if _map_deployment_at(map_data, cell) == "1":
				continue
			var terrain := _map_terrain_at(map_data, cell)
			if terrain == "#":
				continue
			return cell
	return Vector2i(-1, -1)


func _cell_in_bounds(cell: Vector2i) -> bool:
	var map_data := _as_dict(_document.get("map", {}))
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height


func _terrain_at(cell: Vector2i) -> String:
	return _map_terrain_at(_as_dict(_document.get("map", {})), cell)


func _deployment_at(cell: Vector2i) -> String:
	return _map_deployment_at(_as_dict(_document.get("map", {})), cell)


func _map_terrain_at(map_data: Dictionary, cell: Vector2i) -> String:
	var rows := _as_array(map_data.get("terrain", []))
	if cell.y < 0 or cell.y >= rows.size():
		return "."
	var line := String(rows[cell.y])
	if cell.x < 0 or cell.x >= line.length():
		return "."
	return line[cell.x]


func _map_deployment_at(map_data: Dictionary, cell: Vector2i) -> String:
	var rows := _as_array(map_data.get("deployment", []))
	if cell.y < 0 or cell.y >= rows.size():
		return "0"
	var line := String(rows[cell.y])
	if cell.x < 0 or cell.x >= line.length():
		return "0"
	return line[cell.x]


func _cell_from_array(value: Variant) -> Vector2i:
	if value is Array:
		var values: Array = value
		if values.size() == 2:
			return Vector2i(int(values[0]), int(values[1]))
	return Vector2i.ZERO


func _cell_text(cell: Vector2i) -> String:
	return "(%d,%d)（坐标从1开始）" % [cell.x + 1, cell.y + 1]


func _as_dict(value: Variant) -> Dictionary:
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func _as_array(value: Variant) -> Array:
	if typeof(value) == TYPE_ARRAY:
		return value
	return []


func _num(value: float) -> String:
	if not is_finite(value):
		return str(value)
	if absf(value - round(value)) < 0.000001:
		return str(roundi(value))
	var text := String.num(value, 3)
	text = text.rstrip("0").rstrip(".")
	return text


func _value_text(value: Variant) -> String:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return _num(float(value))
	return str(value)


func _only_empty_roster_error(errors: Array[String]) -> bool:
	for message in errors:
		if message.find("至少需要一名红方玩家单位") < 0:
			return false
	return not errors.is_empty()


# --------------------------------------------------------------------------
# 消息
# --------------------------------------------------------------------------

func _push_message(line: String) -> void:
	_messages.append(line)
	while _messages.size() > MAX_MESSAGES:
		_messages.pop_front()
	_status_text = line
	_refresh_messages()


func _set_status(line: String) -> void:
	_push_message("· " + line)


func _report_errors(errors: Array[String]) -> void:
	for message in errors:
		_push_message("✗ " + String(message))


func _refresh_messages() -> void:
	if _message_view == null:
		return
	_message_view.text = "\n".join(_messages)


# --------------------------------------------------------------------------
# UI 刷新
# --------------------------------------------------------------------------

func _refresh_all() -> void:
	_refresh_meta()
	_refresh_rules()
	_refresh_waves()
	_refresh_templates()
	_refresh_board()
	_refresh_preview_button()
	_refresh_messages()


func _refresh_meta() -> void:
	if _meta_id_edit == null:
		return
	_updating = true
	_meta_id_edit.text = String(_document.get("id", ""))
	_meta_name_edit.text = String(_document.get("name", ""))
	_meta_description_edit.text = String(_document.get("description", ""))
	_updating = false
	if _title_label != null:
		var name := String(_document.get("name", ""))
		var identifier := String(_document.get("id", ""))
		if name.is_empty():
			_title_label.text = "PvE v2 关卡编辑器 — %s" % identifier
		else:
			_title_label.text = "PvE v2 关卡编辑器 — %s（%s）" % [name, identifier]
	if _path_label != null:
		var path_text := "未保存到文件" if _document_path.is_empty() else _document_path
		var dirty_text := ""
		if _dirty:
			dirty_text = "（有未保存修改）"
		_path_label.text = "文件：%s%s" % [path_text, dirty_text]


func _refresh_rules() -> void:
	if _rules_max_units == null:
		return
	var rules := _as_dict(_document.get("rules", {}))
	_updating = true
	_rules_max_units.set_value_no_signal(float(int(rules.get("max_units", 4))))
	_rules_timeout.set_value_no_signal(float(rules.get("timeout", V2Level.DEFAULT_TIMEOUT)))
	_seed_edit.text = str(int(rules.get("default_seed", 0)))
	_updating = false


func _refresh_waves() -> void:
	if _wave_option == null:
		return
	var waves := _waves()
	_wave_index = clampi(_wave_index, 0, maxi(waves.size() - 1, 0))
	_updating = true
	_wave_option.clear()
	for index in waves.size():
		var wave := _as_dict(waves[index])
		_wave_option.add_item("第%d波 · %s" % [index + 1, String(wave.get("name", ""))], index)
	if not waves.is_empty():
		_wave_option.select(_wave_index)
		_wave_name_edit.text = String(_as_dict(waves[_wave_index]).get("name", ""))
	else:
		_wave_name_edit.text = ""
	_updating = false
	_wave_up_button.disabled = _wave_index <= 0
	_wave_down_button.disabled = _wave_index >= waves.size() - 1
	_wave_remove_button.disabled = waves.size() <= 1
	_wave_info_label.text = _wave_summary()


func _wave_summary() -> String:
	var waves := _waves()
	if waves.is_empty() or _wave_index >= waves.size():
		return "当前没有波次（至少要有一波、且每波至少一名敌人）。"
	var wave := _as_dict(waves[_wave_index])
	var enemies := _as_array(wave.get("enemies", []))
	var parts: Array[String] = []
	for enemy in enemies:
		var cell := _cell_from_array(_as_dict(enemy).get("cell", []))
		parts.append("%s %s→(%d,%d)" % [
			String(_as_dict(enemy).get("id", "")),
			String(_as_dict(enemy).get("template_id", "")),
			cell.x + 1,
			cell.y + 1,
		])
	return "本波敌人（%d，开波即全部存在）：%s" % [enemies.size(), "；".join(parts)]


func _refresh_templates() -> void:
	if _template_edit_option == null:
		return
	var ids := _template_ids()
	if ids.is_empty():
		_selected_template = ""
	elif not ids.has(_selected_template):
		_selected_template = ids[0]
	_updating = true
	_fill_template_option(_enemy_template_option, ids)
	_fill_template_option(_template_edit_option, ids)
	_updating = false
	_refresh_template_details()


func _fill_template_option(option: OptionButton, ids: Array[String]) -> void:
	if option == null:
		return
	option.clear()
	for index in ids.size():
		option.add_item(_template_label(ids[index]), index)
	if ids.is_empty():
		return
	option.select(maxi(ids.find(_selected_template), 0))


func _template_label(template_id: String) -> String:
	var template := _as_dict(_templates().get(template_id, {}))
	var class_id := String(template.get("class_id", ""))
	return "%s（%s）" % [template_id, CLASS_LABELS.get(class_id, class_id)]


func _refresh_template_details() -> void:
	if _template_class_option == null:
		return
	var templates := _templates()
	_updating = true
	_template_class_option.clear()
	var class_ids := BATTLE_CONFIG.class_ids()
	for index in class_ids.size():
		_template_class_option.add_item("%s（%s）" % [class_ids[index], CLASS_LABELS.get(class_ids[index], class_ids[index])], index)
	if _selected_template.is_empty() or not templates.has(_selected_template):
		for field in _stat_spins.keys():
			(_stat_spins[field] as SpinBox).editable = false
		_updating = false
		_stats_preview_label.text = "没有可编辑的敌人模板（schema 2 至少需要一个模板）。"
		return
	var template := _as_dict(templates[_selected_template])
	var class_id := String(template.get("class_id", ""))
	var is_boss: bool = template.has("boss")
	_template_class_option.disabled = is_boss
	_template_class_option.select(maxi(class_ids.find(class_id), 0))
	var stats := V2Level.template_stats(_document, _selected_template)
	for field in _stat_spins.keys():
		var spin: SpinBox = _stat_spins[field]
		spin.set_value_no_signal(float(stats.get(field, 0.0)))
		spin.editable = not is_boss or field == "hp" or (template.get("boss") == MageBoss.PROFILE and field in ["damage", "attack_interval", "aoe_radius", "projectile_speed"])
	_updating = false
	_stats_preview_label.text = get_template_stats_text(_selected_template)


func _refresh_board() -> void:
	if _board == null:
		return
	_board.configure(V2Level.map_for(_document))
	_board.set_placements(_board_placements())


func _board_placements() -> Array:
	var output: Array = []
	var waves := _waves()
	if _wave_index < 0 or _wave_index >= waves.size():
		return output
	for raw_enemy in V2Level.wave_enemies(_document, _wave_index):
		var enemy := _as_dict(raw_enemy)
		var stats := _as_dict(enemy.get("stats", {}))
		var cell: Vector2i = enemy.get("cell", Vector2i.ZERO)
		var position: Vector2 = enemy.get("position", Vector2.ZERO)
		if enemy.get("boss") in [MageBoss.PROFILE, TankBoss.PROFILE, PriestBoss.PROFILE]:
			var boss_size: Vector2 = stats.get("body_size", Vector2.ZERO)
			position = Vector2(cell) + boss_size * 0.5
		output.append({
			"id": String(enemy.get("id", "")),
			"team": "blue",
			"class_id": String(enemy.get("class_id", "")),
			"position": position,
			"mage_boss": enemy.get("boss") == MageBoss.PROFILE,
			"tank_boss": enemy.get("boss") == TankBoss.PROFILE,
			"priest_boss": enemy.get("boss") == PriestBoss.PROFILE,
			"warrior_boss": enemy.get("boss") == WarriorBoss.PROFILE,
			"radius": float(stats.get("hurt_radius", 0.3)),
			"body_size": stats.get("body_size", Vector2.ZERO),
			"hurt_shape": stats.get("hurt_shape", "circle"),
			"fixed": enemy.get("fixed", false),
		})
	return output


func _refresh_preview_button() -> void:
	if _preview_button == null:
		return
	_preview_button.disabled = not can_preview_intel()
	if _preview_button.disabled:
		_preview_button.tooltip_text = "情报预览只对“已保存且此后未修改”的关卡开放"
	else:
		_preview_button.tooltip_text = "打开只读静态情报：规则、每波敌阵、模板全数值"


func _refresh_brush_hint() -> void:
	if _brush_hint_label == null:
		return
	match _brush:
		"terrain":
			_brush_hint_label.text = "左键按当前地形值涂抹（# 是障碍）；对角缝与障碍压在部署格会被立刻拒绝。"
		"deployment":
			_brush_hint_label.text = "左键设置部署格 0/1。整个部署区必须与所有波次的敌人格互斥。"
		"enemy":
			_brush_hint_label.text = "左键在当前波放置选中模板的敌人（波内不同格）；右键删除；拖动移动。不得落在部署区。"
		"fixed_enemy":
			_brush_hint_label.text = "左键点击当前波的敌人，切换该敌人开战后是否原地待命。"
		_:
			_brush_hint_label.text = ""


# --------------------------------------------------------------------------
# UI 构建
# --------------------------------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.name = "EditorMargin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	add_child(margin)

	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation", 6)
	margin.add_child(root_box)

	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	root_box.add_child(top_bar)
	_title_label = Label.new()
	_title_label.add_theme_font_size_override("font_size", 17)
	_title_label.text = "PvE v2 关卡编辑器"
	top_bar.add_child(_title_label)
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(top_spacer)
	_new_button(top_bar, "打开 JSON…", _on_open_pressed)
	_new_button(top_bar, "保存", _on_save_pressed)
	_new_button(top_bar, "另存为…", _on_save_as_pressed)
	_validate_button = _new_button(top_bar, "校验", _on_validate_pressed)
	_preview_button = _new_button(top_bar, "情报预览", _on_preview_pressed)
	_back_button = _new_button(top_bar, "返回 PvE v2 测试器", _on_back_pressed)
	_preview_button.disabled = true

	var split := HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 8)
	root_box.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460.0, 0.0)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.45
	left.add_theme_constant_override("separation", 5)
	split.add_child(left)
	_build_left(left)

	var right_scroll := ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(430.0, 0.0)
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(right_scroll)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	right_scroll.add_child(right)
	_build_right(right)

	_message_view = RichTextLabel.new()
	_message_view.name = "EditorMessages"
	_message_view.custom_minimum_size = Vector2(0.0, 120.0)
	_message_view.bbcode_enabled = false
	_message_view.scroll_following = true
	_message_view.selection_enabled = true
	root_box.add_child(_message_view)

	_discard_dialog = ConfirmationDialog.new()
	_discard_dialog.name = "DiscardDraftDialog"
	_discard_dialog.title = "未保存的修改"
	_discard_dialog.dialog_text = "当前关卡有未保存的修改。\n确定丢弃这些修改并返回吗？"
	_discard_dialog.ok_button_text = "丢弃并返回"
	_discard_dialog.cancel_button_text = "继续编辑"
	_discard_dialog.confirmed.connect(_on_discard_confirmed)
	_discard_dialog.canceled.connect(_on_discard_canceled)
	_discard_dialog.visible = false
	add_child(_discard_dialog)


func _build_left(parent: VBoxContainer) -> void:
	var brush_bar := HBoxContainer.new()
	brush_bar.add_theme_constant_override("separation", 6)
	parent.add_child(brush_bar)
	var brush_label := Label.new()
	brush_label.text = "画笔"
	brush_bar.add_child(brush_label)
	_brush_option = OptionButton.new()
	for index in BRUSHES.size():
		_brush_option.add_item(BRUSH_LABELS[index], index)
	_brush_option.select(0)
	_brush_option.item_selected.connect(_on_brush_selected)
	brush_bar.add_child(_brush_option)

	_terrain_option = OptionButton.new()
	for index in TERRAIN_CHARS.size():
		_terrain_option.add_item(TERRAIN_LABELS[TERRAIN_CHARS[index]], index)
	_terrain_option.select(0)
	_terrain_option.item_selected.connect(_on_terrain_brush_selected)
	_terrain_option.tooltip_text = "地形画笔的字符"
	brush_bar.add_child(_terrain_option)

	_deployment_option = OptionButton.new()
	for index in DEPLOYMENT_VALUES.size():
		_deployment_option.add_item(DEPLOYMENT_LABELS[DEPLOYMENT_VALUES[index]], index)
	_deployment_option.select(1)
	_deployment_option.item_selected.connect(_on_deployment_brush_selected)
	_deployment_option.tooltip_text = "部署画笔的值"
	brush_bar.add_child(_deployment_option)

	_enemy_template_option = OptionButton.new()
	_enemy_template_option.item_selected.connect(_on_enemy_template_selected)
	_enemy_template_option.tooltip_text = "敌兵画笔使用的模板"
	_enemy_template_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brush_bar.add_child(_enemy_template_option)

	var board_panel := PanelContainer.new()
	board_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(board_panel)
	var board_box := VBoxContainer.new()
	board_panel.add_child(board_box)
	_board = BoardView.new()
	_board.name = "EditorBoard"
	_board.custom_minimum_size = Vector2(440.0, 430.0)
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board.set_editable(true)
	_board.cell_clicked.connect(_on_cell_clicked)
	_board.unit_dragged.connect(_on_unit_dragged)
	board_box.add_child(_board)
	_brush_hint_label = Label.new()
	_brush_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	board_box.add_child(_brush_hint_label)
	_refresh_brush_hint()


func _build_right(parent: VBoxContainer) -> void:
	var meta := _add_section(parent, "关卡")
	_path_label = Label.new()
	_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta.add_child(_path_label)
	_meta_id_edit = _new_text_field("", _commit_meta_id)
	_add_form_row(meta, "关卡 id", _meta_id_edit)
	_meta_name_edit = _new_text_field("", _commit_meta_name)
	_add_form_row(meta, "名称 name", _meta_name_edit)
	_meta_description_edit = _new_text_field("", _commit_meta_description)
	_add_form_row(meta, "说明 description", _meta_description_edit)

	var rules := _add_section(parent, "规则")
	_rules_max_units = _new_spin(1.0, float(V2Level.MAX_UNITS_LIMIT), 1.0, 4.0)
	_rules_max_units.value_changed.connect(_on_max_units_changed)
	_add_form_row(rules, "人数上限", _rules_max_units)
	_rules_timeout = _new_spin(1.0, V2Level.MAX_TIMEOUT, 0.5, V2Level.DEFAULT_TIMEOUT)
	_rules_timeout.value_changed.connect(_on_timeout_changed)
	_add_form_row(rules, "总时限（秒）", _rules_timeout)
	_seed_edit = _new_text_field("", _commit_seed)
	_seed_edit.placeholder_text = "整数（允许负数）"
	_add_form_row(rules, "默认种子", _seed_edit)

	var waves := _add_section(parent, "波次")
	_wave_option = OptionButton.new()
	_wave_option.item_selected.connect(_on_wave_selected)
	_add_form_row(waves, "当前波次", _wave_option)
	var wave_buttons := HBoxContainer.new()
	wave_buttons.add_theme_constant_override("separation", 6)
	waves.add_child(wave_buttons)
	_wave_up_button = _new_button(wave_buttons, "上移", _on_wave_up)
	_wave_down_button = _new_button(wave_buttons, "下移", _on_wave_down)
	_new_button(wave_buttons, "新增波", _on_wave_add)
	_wave_remove_button = _new_button(wave_buttons, "删除波", _on_wave_remove)
	_wave_name_edit = _new_text_field("", _commit_wave_name)
	_add_form_row(waves, "波次名称", _wave_name_edit)
	_wave_info_label = Label.new()
	_wave_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	waves.add_child(_wave_info_label)

	var templates := _add_section(parent, "敌人模板")
	_template_edit_option = OptionButton.new()
	_template_edit_option.item_selected.connect(_on_template_edit_selected)
	_add_form_row(templates, "模板", _template_edit_option)
	_template_class_option = OptionButton.new()
	_template_class_option.item_selected.connect(_on_template_class_selected)
	_add_form_row(templates, "职业 class_id", _template_class_option)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	templates.add_child(grid)
	for field in BATTLE_CONFIG.class_fields():
		var label := Label.new()
		label.text = STAT_LABELS.get(field, field)
		grid.add_child(label)
		var spin := _new_stat_spin(field)
		_stat_spins[field] = spin
		spin.value_changed.connect(_on_template_stat_changed.bind(field))
		grid.add_child(spin)
	_stats_preview_label = Label.new()
	_stats_preview_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	templates.add_child(_stats_preview_label)
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "模板只允许 10 个标量；radius 只是受击/绘制尺寸，不参与寻路。缺省字段按职业默认值补齐。"
	templates.add_child(note)


func _add_section(parent: VBoxContainer, title: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 15)
	box.add_child(label)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	box.add_child(content)
	return content


func _add_form_row(parent: VBoxContainer, label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size = Vector2(110.0, 0.0)
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)


func _new_button(parent: Control, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(handler)
	parent.add_child(button)
	return button


func _new_spin(min_value: float, max_value: float, step: float, value: float) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = min_value
	spin.max_value = max_value
	spin.step = step
	spin.value = value
	spin.allow_greater = false
	spin.allow_lesser = false
	return spin


func _new_stat_spin(field: String) -> SpinBox:
	match field:
		"hp":
			return _new_spin(0.01, 100000.0, 0.01, 100.0)
		"damage":
			return _new_spin(0.0, 100000.0, 0.5, 10.0)
		"attack_interval":
			return _new_spin(0.01, 600.0, 0.01, 1.0)
		"range":
			return _new_spin(0.0, 64.0, 0.05, 1.0)
		"windup":
			return _new_spin(0.0, 600.0, 0.05, 0.0)
		"backswing":
			return _new_spin(0.0, 600.0, 0.05, 0.0)
		"move_speed":
			return _new_spin(0.01, 64.0, 0.01, 2.0)
		"radius":
			var spin := _new_spin(0.3, 0.3, 0.01, 0.3)
			spin.editable = false
			return spin
		"projectile_speed":
			return _new_spin(0.0, 64.0, 0.1, 0.0)
		"aoe_radius":
			return _new_spin(0.0, 32.0, 0.05, 0.0)
		_:
			return _new_spin(0.0, 100000.0, 0.01, 0.0)


func _new_text_field(value: String, handler: Callable) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	edit.text_submitted.connect(func(_text: String) -> void: handler.call())
	edit.focus_exited.connect(func() -> void: handler.call())
	return edit


# --------------------------------------------------------------------------
# 控件回调
# --------------------------------------------------------------------------

func _on_brush_selected(index: int) -> void:
	if _updating:
		return
	var item := _brush_option.get_item_id(index)
	if item >= 0 and item < BRUSHES.size():
		set_brush(BRUSHES[item])


func _on_terrain_brush_selected(index: int) -> void:
	if _updating:
		return
	var item := _terrain_option.get_item_id(index)
	if item >= 0 and item < TERRAIN_CHARS.size():
		set_terrain_brush(TERRAIN_CHARS[item])


func _on_deployment_brush_selected(index: int) -> void:
	if _updating:
		return
	var item := _deployment_option.get_item_id(index)
	if item >= 0 and item < DEPLOYMENT_VALUES.size():
		set_deployment_brush(DEPLOYMENT_VALUES[item])


func _on_enemy_template_selected(index: int) -> void:
	if _updating:
		return
	var ids := _template_ids()
	var item := _enemy_template_option.get_item_id(index)
	if item >= 0 and item < ids.size():
		_selected_template = ids[item]
		_refresh_templates()


func _on_template_edit_selected(index: int) -> void:
	if _updating:
		return
	var ids := _template_ids()
	var item := _template_edit_option.get_item_id(index)
	if item >= 0 and item < ids.size():
		_selected_template = ids[item]
		_refresh_templates()


func _on_template_class_selected(index: int) -> void:
	if _updating:
		return
	var class_ids := BATTLE_CONFIG.class_ids()
	var item := _template_class_option.get_item_id(index)
	if item >= 0 and item < class_ids.size() and not _selected_template.is_empty():
		set_template_class(_selected_template, class_ids[item])


func _on_template_stat_changed(value: float, field: String) -> void:
	if _updating:
		return
	if _selected_template.is_empty():
		return
	set_template_stat(_selected_template, field, value)


func _on_max_units_changed(value: float) -> void:
	if _updating:
		return
	set_rule("max_units", int(round(value)))


func _on_timeout_changed(value: float) -> void:
	if _updating:
		return
	set_rule("timeout", value)


func _commit_seed() -> void:
	if _updating:
		return
	var text := _seed_edit.text.strip_edges()
	if not text.is_valid_int():
		var seed_errors: Array[String] = ["默认种子必须是整数，实际为 \"%s\"" % text]
		_report_errors(seed_errors)
		_refresh_rules()
		return
	set_rule("default_seed", int(text))


func _commit_meta_id() -> void:
	if _updating:
		return
	set_header("id", _meta_id_edit.text)


func _commit_meta_name() -> void:
	if _updating:
		return
	set_header("name", _meta_name_edit.text)


func _commit_meta_description() -> void:
	if _updating:
		return
	set_header("description", _meta_description_edit.text)


func _on_wave_selected(index: int) -> void:
	if _updating:
		return
	set_wave_index(_wave_option.get_item_id(index))


func _commit_wave_name() -> void:
	if _updating:
		return
	set_wave_name(_wave_index, _wave_name_edit.text)


func _on_wave_up() -> void:
	move_wave(_wave_index, -1)


func _on_wave_down() -> void:
	move_wave(_wave_index, 1)


func _on_wave_add() -> void:
	add_wave()


func _on_wave_remove() -> void:
	remove_wave(_wave_index)


func _on_cell_clicked(cell: Vector2i, button: int) -> void:
	if button == MOUSE_BUTTON_RIGHT:
		if _brush == "enemy":
			remove_enemy(_wave_index, cell)
		return
	match _brush:
		"terrain":
			paint_terrain(cell, _terrain_brush)
		"deployment":
			paint_deployment(cell, _deployment_brush)
		"enemy":
			var waves := _waves()
			if _wave_index < 0 or _wave_index >= waves.size():
				_set_status("当前没有波次，无法放置敌人。")
				return
			var enemies: Array = _as_dict(waves[_wave_index]).get("enemies", [])
			var occupied := false
			for enemy in enemies:
				if _cell_from_array(_as_dict(enemy).get("cell", [])) == cell:
					occupied = true
					break
			if occupied:
				_set_status("格 %s 已有敌人：右键删除，或直接拖动该敌人移动到别处。" % _cell_text(cell))
				return
			place_enemy(_wave_index, cell, _selected_template)
		"fixed_enemy":
			_toggle_enemy_fixed(cell)
		_:
			pass


func _toggle_enemy_fixed(cell: Vector2i) -> void:
	var doc := _document.duplicate(true)
	var waves: Array = doc.get("waves", [])
	if _wave_index < 0 or _wave_index >= waves.size():
		return
	for enemy in waves[_wave_index].get("enemies", []):
		if _cell_from_array(enemy.get("cell", [])) != cell:
			continue
		enemy["fixed"] = not bool(enemy.get("fixed", false))
		_apply_change(doc, "敌人 %s：%s" % [enemy["id"], "固定" if enemy["fixed"] else "可移动"])
		return
	_set_status("该格没有敌人可切换固定。")


func _on_unit_dragged(unit_id: String, cell: Vector2i) -> void:
	var waves := _waves()
	if _wave_index < 0 or _wave_index >= waves.size():
		return
	var enemies: Array = _as_dict(waves[_wave_index]).get("enemies", [])
	for enemy in enemies:
		if String(_as_dict(enemy).get("id", "")) == unit_id:
			move_enemy(_wave_index, unit_id, cell)
			return
	_set_status("只显示当前波次的敌人，无法拖动 \"%s\"。" % unit_id)


func _on_validate_pressed() -> void:
	var errors := V2Level.validate(_document)
	if errors.is_empty():
		var waves := _waves()
		var enemies := 0
		for wave in waves:
			enemies += _as_array(_as_dict(wave).get("enemies", [])).size()
		_push_message("✓ 文档校验通过：%d 波、%d 名敌人、%d 个模板。" % [waves.size(), enemies, _templates().size()])
		return
	_report_errors(errors)


func _on_preview_pressed() -> void:
	open_intel_preview()


func _on_open_pressed() -> void:
	_ensure_open_dialog().popup_centered_ratio(0.72)


func _on_save_pressed() -> void:
	if _document_path.strip_edges().is_empty():
		_ensure_save_dialog().popup_centered_ratio(0.72)
		return
	try_save(_document_path)


func _on_save_as_pressed() -> void:
	_ensure_save_dialog().popup_centered_ratio(0.72)


func _on_back_pressed() -> void:
	request_back()


func _on_discard_confirmed() -> void:
	if _discard_dialog != null:
		_discard_dialog.hide()
	_dirty = false
	back_requested.emit()


func _on_discard_canceled() -> void:
	if _discard_dialog != null:
		_discard_dialog.hide()


func _show_discard_dialog() -> void:
	if _discard_dialog == null:
		_dirty = false
		back_requested.emit()
		return
	_discard_dialog.popup_centered(Vector2i(520, 190))


func _on_open_file_selected(path: String) -> void:
	open_path(path)


func _on_save_file_selected(path: String) -> void:
	try_save(path)


func _ensure_open_dialog() -> FileDialog:
	if _open_dialog == null:
		_open_dialog = FileDialog.new()
		_open_dialog.name = "OpenLevelDialog"
		_open_dialog.title = "打开 schema 2 关卡 JSON"
		_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_open_dialog.filters = PackedStringArray(["*.json ; schema 2 关卡"])
		_open_dialog.use_native_dialog = false
		_open_dialog.size = Vector2i(880, 560)
		_open_dialog.file_selected.connect(_on_open_file_selected)
		add_child(_open_dialog)
	return _open_dialog


func _ensure_save_dialog() -> FileDialog:
	if _save_dialog == null:
		_save_dialog = FileDialog.new()
		_save_dialog.name = "SaveLevelDialog"
		_save_dialog.title = "保存 schema 2 关卡 JSON"
		_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
		_save_dialog.filters = PackedStringArray(["*.json ; schema 2 关卡"])
		_save_dialog.use_native_dialog = false
		_save_dialog.size = Vector2i(880, 560)
		_save_dialog.current_file = DEFAULT_SAVE_NAME
		_save_dialog.file_selected.connect(_on_save_file_selected)
		add_child(_save_dialog)
	return _save_dialog


# --------------------------------------------------------------------------
# 预览覆盖层
# --------------------------------------------------------------------------

func _open_preview_overlay(control: Control, title: String) -> void:
	var overlay := PanelContainer.new()
	overlay.name = "IntelPreviewOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	overlay.add_child(box)
	var bar := HBoxContainer.new()
	box.add_child(bar)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 16)
	bar.add_child(label)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var close := Button.new()
	close.text = "关闭预览"
	close.pressed.connect(close_intel_preview)
	bar.add_child(close)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(control)
	if control.has_signal("back_requested"):
		control.connect("back_requested", close_intel_preview)
	_preview_overlay = overlay


## 空阵容回退：只展示关卡文档自身（规则、每波敌阵、模板全数值），绝不伪造玩家。
func _open_document_intel_overlay() -> void:
	close_intel_preview()
	var overlay := PanelContainer.new()
	overlay.name = "DocumentIntelOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	overlay.add_child(box)
	var bar := HBoxContainer.new()
	box.add_child(bar)
	var title := Label.new()
	title.text = "关卡静态情报（只读；编辑器文档不含我方阵容）"
	title.add_theme_font_size_override("font_size", 16)
	bar.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var close := Button.new()
	close.text = "关闭情报"
	close.pressed.connect(close_intel_preview)
	bar.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.text = _document_intel_text()
	column.add_child(body)
	_preview_overlay = overlay


func _document_intel_text() -> String:
	var lines: Array[String] = []
	lines.append("关卡：%s（id=%s）" % [String(_document.get("name", "")), String(_document.get("id", ""))])
	var description := String(_document.get("description", ""))
	if not description.is_empty():
		lines.append("说明：%s" % description)
	var rules := _as_dict(_document.get("rules", {}))
	lines.append("规则：人数上限 %d ｜ 总时限 %s 秒 ｜ 默认种子 %d" % [
		int(rules.get("max_units", 0)),
		_num(float(rules.get("timeout", 0.0))),
		int(rules.get("default_seed", 0)),
	])
	lines.append("")
	var waves := _waves()
	for index in waves.size():
		var wave := _as_dict(waves[index])
		var enemies := _as_array(wave.get("enemies", []))
		lines.append("【第%d波】%s（id=%s，敌人 %d 名，开波即全部存在）" % [
			index + 1,
			String(wave.get("name", "")),
			String(wave.get("id", "")),
			enemies.size(),
		])
		for enemy in V2Level.wave_enemies(_document, index):
			var info := _as_dict(enemy)
			var cell: Vector2i = info.get("cell", Vector2i.ZERO)
			var stats := _as_dict(info.get("stats", {}))
			lines.append("  · %s  %s（%s）于 %s ｜ 伤害 %s ｜ 射程 %s ｜ 间隔 %s ｜ 移速 %s ｜ 受击半径 %s" % [
				String(info.get("id", "")),
				String(info.get("template_id", "")),
				String(info.get("class_id", "")),
				_cell_text(cell),
				_num(float(stats.get("damage", 0.0))),
				_num(float(stats.get("range", 0.0))),
				_num(float(stats.get("attack_interval", 0.0))),
				_num(float(stats.get("move_speed", 0.0))),
				_num(float(stats.get("hurt_radius", 0.0))),
			])
		lines.append("")
	lines.append("【敌兵模板全数值】")
	for template_id in _template_ids():
		lines.append(get_template_stats_text(template_id))
		lines.append("")
	lines.append("说明：编辑器只编辑关卡文档，不编辑我方阵容；所以这里不显示我方单位、初始追击目标或路线。带上阵容后，请在测试器的“情报预览”里查看索敌与路线。")
	return "\n".join(lines)
