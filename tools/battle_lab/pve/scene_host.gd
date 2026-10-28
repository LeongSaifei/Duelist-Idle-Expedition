extends Control
## Standalone scene host: normal tool window and safe editor-close routing.
@export var editor_mode := false
var _tool: Control
var _closing := false
var _previous_auto_quit := true

func _enter_tree() -> void:
	preload("res://scripts/views/tool_window.gd").configure(self, Vector2i(1280, 850), Vector2i(1150, 740))

func _ready() -> void:
	var path := "res://tools/battle_lab/pve/pve_editor.gd" if editor_mode else "res://tools/battle_lab/pve/pve_tester.gd"
	var script = load(path)
	_tool = script.new()
	_tool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tool.back_requested.connect(_on_back)
	add_child(_tool)
	if _tool.has_method("set_back_available"): _tool.set_back_available(true)
	if editor_mode:
		_previous_auto_quit = get_tree().auto_accept_quit
		get_tree().auto_accept_quit = false
		get_window().close_requested.connect(_on_close_requested)

func _exit_tree() -> void:
	if editor_mode:
		get_tree().auto_accept_quit = _previous_auto_quit
		if get_window().close_requested.is_connected(_on_close_requested):
			get_window().close_requested.disconnect(_on_close_requested)

func _on_close_requested() -> void:
	_closing = true
	_tool.request_back()
	var waiting := false
	for dialog in _tool.find_children("*", "ConfirmationDialog", true, false):
		if dialog.visible:
			waiting = true
			dialog.canceled.connect(func(): _closing = false, CONNECT_ONE_SHOT)
	if not waiting: _closing = false

func _on_back() -> void:
	if _closing:
		get_tree().quit()
	else:
		get_tree().change_scene_to_file("res://tools/battle_lab/main.tscn")
