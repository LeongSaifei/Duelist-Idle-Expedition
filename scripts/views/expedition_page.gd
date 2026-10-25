extends VBoxContainer
const Bindings = preload("res://scripts/views/scene_bindings.gd")
## UI-only preparation surface. The PvE owner supplies selections and validates start.
signal stage_selection_requested
signal team_selection_requested
signal start_requested
signal expand_requested
signal codex_requested
signal stage_location_requested(id: String)

var stage_button: Button
var team_button: Button
var start_button: Button
var stage_summary: Label
var team_summary: Label
var status: Label
var full_view: VBoxContainer
var compact_view: VBoxContainer
var provider_available := false
var selection_valid := false
var map_view: Control
var codex_button: Button
var preparation_row: BoxContainer

func _ready() -> void:
	var nodes := Bindings.collect(self, "expedition_ref")
	for key in nodes:
		set(key, nodes[key])
	map_view.location_requested.connect(func(id): stage_location_requested.emit(id))
	codex_button.pressed.connect(func(): codex_requested.emit())
	stage_button.pressed.connect(func(): stage_selection_requested.emit())
	team_button.pressed.connect(func(): team_selection_requested.emit())
	start_button.pressed.connect(_request_start)
	compact_view.get_node("Button").pressed.connect(func(): expand_requested.emit())
	resized.connect(_arrange)
	_arrange()
	_refresh_buttons()

func _arrange() -> void:
	preparation_row.vertical = size.x < 700

func set_map(texture: Texture2D, locations: Array, selected_id := "") -> void:
	map_view.set_map(texture, locations, selected_id)

func set_provider_available(available: bool) -> void:
	provider_available = available
	map_view.set_available(available)
	if not available:
		set_map(null, [])
		reset_preparation()
	_refresh_buttons()

func set_preparation(stage_text: String, team_text: String, valid: bool, reason: String) -> void:
	# Only display the module's projection; this view does not choose IDs or rules.
	stage_summary.text = stage_text
	team_summary.text = team_text
	selection_valid = valid
	status.text = reason
	_refresh_buttons()

func reset_preparation() -> void:
	set_preparation("尚未选择关卡", "尚未选择队伍", false, "请选择关卡和队伍。" if provider_available else "远征功能暂未开放。")

func set_compact(enabled: bool) -> void:
	full_view.visible = not enabled
	compact_view.visible = enabled

func _refresh_buttons() -> void:
	stage_button.disabled = not provider_available
	team_button.disabled = not provider_available
	start_button.disabled = not provider_available or not selection_valid
	stage_button.tooltip_text = "" if provider_available else "关卡选择暂未开放"
	team_button.tooltip_text = "" if provider_available else "队伍选择暂未开放"
	start_button.tooltip_text = "" if not start_button.disabled else status.text

func _request_start() -> void:
	if not provider_available or not selection_valid:
		return
	# One request per validation. The module decides whether/when to allow retry.
	selection_valid = false
	_refresh_buttons()
	start_requested.emit()
