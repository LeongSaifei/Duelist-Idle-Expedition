extends Control
## PvE v2 standalone scene host: normal tester window and editor window.
## Same behaviour as tools/battle_lab/pve/scene_host.gd, but the tool scripts are
## loaded dynamically so a not-yet-delivered editor script shows a visible error
## instead of crashing the launcher.

@export var editor_mode := false

const TESTER_PATH := "res://tools/battle_lab/pve_v2/pve_v2_tester.gd"
const EDITOR_PATH := "res://tools/battle_lab/pve_v2/pve_v2_editor.gd"
const TESTER_SCENE := "res://tools/battle_lab/pve_v2/main.tscn"
const MENU_SCENE := "res://tools/battle_lab/main.tscn"

var _tool: Control = null
var _closing := false
var _previous_auto_quit := true
var _fallback: Control = null


func _enter_tree() -> void:
	preload("res://scripts/views/shared/shell/tool_window.gd").configure(self, Vector2i(1280, 850), Vector2i(1150, 740))


func _ready() -> void:
	var path := EDITOR_PATH if editor_mode else TESTER_PATH
	if not ResourceLoader.exists(path):
		_build_fallback("无法加载 PvE v2 %s：%s 不存在。请确认文件已交付后重试。" % [
			"编辑器" if editor_mode else "测试器",
			path,
		])
		return
	var loaded = load(path)
	if not (loaded is Script) or not (loaded as Script).can_instantiate():
		_build_fallback("无法加载 PvE v2 %s：%s 不存在、解析失败或不可实例化。请确认文件已交付后重试。" % [
			"编辑器" if editor_mode else "测试器",
			path,
		])
		return
	var instance = (loaded as Script).new()
	if not (instance is Control):
		if instance is Node:
			(instance as Node).free()
		_build_fallback("PvE v2 %s脚本没有返回 Control：%s" % [
			"编辑器" if editor_mode else "测试器",
			path,
		])
		return
	_tool = instance as Control
	_tool.name = "PveV2Tool"
	_tool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _tool.has_signal("back_requested"):
		_build_fallback("PvE v2 %s缺少 back_requested 信号：%s" % [
			"编辑器" if editor_mode else "测试器",
			path,
		])
		_tool.queue_free()
		_tool = null
		return
	_tool.back_requested.connect(_on_back)
	add_child(_tool)
	if _tool.has_method("set_back_available"):
		_tool.set_back_available(true)
	if editor_mode:
		_previous_auto_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		if not get_window().close_requested.is_connected(_on_close_requested):
			get_window().close_requested.connect(_on_close_requested)


func _exit_tree() -> void:
	if editor_mode:
		get_tree().auto_accept_quit = _previous_auto_quit
		if get_window().close_requested.is_connected(_on_close_requested):
			get_window().close_requested.disconnect(_on_close_requested)


## Visible, non-crashing failure screen for a missing/broken tool script.
func _build_fallback(message: String) -> void:
	var center := CenterContainer.new()
	center.name = "LoadErrorScreen"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.name = "LoadErrorBox"
	column.add_theme_constant_override("separation", 12)
	center.add_child(column)
	var label := Label.new()
	label.name = "LoadErrorLabel"
	label.text = message
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(720.0, 0.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	var back := Button.new()
	back.name = "LoadErrorBackButton"
	back.text = "返回 PvE v2 测试器" if editor_mode else "返回战斗台"
	back.pressed.connect(_on_back)
	column.add_child(back)
	_fallback = center


func _on_close_requested() -> void:
	_closing = true
	if _tool == null:
		get_tree().quit()
		return
	_tool.request_back()
	var waiting := false
	for dialog in _tool.find_children("*", "ConfirmationDialog", true, false):
		if dialog.visible:
			waiting = true
			dialog.canceled.connect(func(): _closing = false, CONNECT_ONE_SHOT)
	if not waiting:
		_closing = false


func _on_back() -> void:
	if _closing:
		get_tree().quit()
	else:
		get_tree().change_scene_to_file(TESTER_SCENE if editor_mode else MENU_SCENE)
