extends VBoxContainer
## UI-only preparation surface. The PvE owner supplies selections and validates start.
const UI = preload("res://scripts/views/ui_theme.gd")
const Map = preload("res://scripts/views/expedition_map.gd")
const Battle = preload("res://scripts/views/expedition_battle.gd")
signal stage_selection_requested
signal team_selection_requested
signal start_requested
signal expand_requested
signal codex_requested
signal stage_location_requested(id: String)
signal abort_requested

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
var battle_view: Control
var hud: VBoxContainer
var wave_label: Label
var wave_bar: ProgressBar
var abort_button: Button
var settle_scrim: ColorRect
var settle_panel: PanelContainer
var settle_title: Label
var settle_detail: Label
var settle_loot: Label
var settle_note: Label
var settle_hint: Label
var codex_button: Button
var preparation_row: BoxContainer

func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	full_view = VBoxContainer.new()
	full_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(full_view)
	var map_host := Control.new()
	map_host.custom_minimum_size.y = 96
	map_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	full_view.add_child(map_host)
	map_view = Map.new()
	map_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_view.location_requested.connect(func(id): stage_location_requested.emit(id))
	map_host.add_child(map_view)
	# 战斗层盖在地图上：出发后藏地图、显示小战场，打完再换回来。
	battle_view = Battle.new()
	battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view.visible = false
	battle_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_host.add_child(battle_view)
	_build_hud(map_host)
	_build_settlement(map_host)
	codex_button = _button("敌人图鉴", func(): codex_requested.emit())
	codex_button.icon = UI.icon("book")
	codex_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	codex_button.offset_left = -132
	codex_button.offset_right = -10
	codex_button.offset_top = 10
	codex_button.offset_bottom = 44
	map_host.add_child(codex_button)
	preparation_row = BoxContainer.new()
	full_view.add_child(preparation_row)
	var stage := _panel(preparation_row)
	var stage_row := HBoxContainer.new()
	stage.add_child(stage_row)
	stage_summary = _label("尚未选择关卡", 13)
	stage_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_row.add_child(stage_summary)
	stage_button = _button("选择关卡", func(): stage_selection_requested.emit())
	stage_row.add_child(stage_button)
	var team := _panel(preparation_row)
	var team_row := HBoxContainer.new()
	team.add_child(team_row)
	team_summary = _label("尚未选择队伍", 13)
	team_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_row.add_child(team_summary)
	team_button = _button("选择队伍", func(): team_selection_requested.emit())
	team_row.add_child(team_button)
	start_button = _button("出发", _request_start)
	start_button.custom_minimum_size.x = 88
	UI.primary(start_button)
	preparation_row.add_child(start_button)
	status = _label("远征功能暂未开放。", 12)
	status.add_theme_color_override("font_color", UI.MUTED)
	full_view.add_child(status)
	compact_view = VBoxContainer.new()
	compact_view.visible = false
	add_child(compact_view)
	compact_view.add_child(_label("远征尚未开始", 22))
	compact_view.add_child(_button("展开地图", func(): expand_requested.emit()))
	resized.connect(_arrange)
	_arrange()
	_refresh_buttons()

func _arrange() -> void:
	preparation_row.vertical = size.x < 700


## 波次 HUD：贴在战场左上角，回答"现在打到第几波、这一关还剩多少"。
## 进度是「已完成波 + 本波已用时间 / 单波时限」，所以条一直往前走，不会卡住。
func _build_hud(host: Control) -> void:
	hud = VBoxContainer.new()
	hud.z_index = 2
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	host.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud.offset_left = 12
	hud.offset_top = 12
	wave_label = _label("第 1/3 波", 13)
	wave_label.add_theme_color_override("font_color", UI.INK)
	hud.add_child(wave_label)
	wave_bar = ProgressBar.new()
	wave_bar.custom_minimum_size = Vector2(190, 10)
	wave_bar.max_value = 100.0
	wave_bar.value = 0.0
	wave_bar.show_percentage = false
	wave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_bar.add_theme_stylebox_override("background", UI.box("d9d2bb", "8b7765", 2, 0))
	wave_bar.add_theme_stylebox_override("fill", UI.box("54866c", "3c6752", 2, 0))
	hud.add_child(wave_bar)
	# 打一半想换关是常态：给一个明确的出口，别让人只能等它自己打完。
	abort_button = _button("返回地图", func(): abort_requested.emit())
	abort_button.custom_minimum_size = Vector2(96, 26)
	abort_button.tooltip_text = "中止本次远征（不发奖励），回到地图改选关卡"
	abort_button.add_theme_font_size_override("font_size", 12)
	hud.add_child(abort_button)


## 结算面板：一场打完（胜负都算）盖在战场中央，停 REPEAT_DELAY 秒后自动收起。
func _build_settlement(host: Control) -> void:
	# 压一层半透明底：结算要像"弹窗"，不然面板和底下的角色糊在一起看不清。
	settle_scrim = ColorRect.new()
	settle_scrim.color = Color(0.10, 0.16, 0.14, 0.38)
	settle_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_scrim.visible = false
	# 单位精灵带了 z_index（我方 1 / 敌方 0），不加层高就会被自己的兵卒穿透。
	settle_scrim.z_index = 2
	host.add_child(settle_scrim)
	settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settle_panel = PanelContainer.new()
	settle_panel.z_index = 3
	settle_panel.visible = false
	settle_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_panel.add_theme_stylebox_override("panel", UI.box("fffcf1", "8b7765", 3, 14))
	host.add_child(settle_panel)
	settle_panel.set_anchors_preset(Control.PRESET_CENTER)
	settle_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	settle_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	for side in ["left", "right", "top", "bottom"]:
		settle_panel.set("offset_" + side, 0)
	settle_panel.custom_minimum_size.x = 260
	var column := VBoxContainer.new()
	settle_panel.add_child(column)
	settle_title = _label("远征胜利", 20)
	settle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(settle_title)
	settle_detail = _label("", 12)
	settle_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_detail.add_theme_color_override("font_color", UI.MUTED)
	column.add_child(settle_detail)
	settle_loot = _label("", 16)
	settle_loot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_loot.add_theme_color_override("font_color", UI.ORANGE)
	column.add_child(settle_loot)
	settle_note = _label("", 12)
	settle_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(settle_note)
	settle_hint = _label("", 11)
	settle_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_hint.add_theme_color_override("font_color", UI.MUTED)
	column.add_child(settle_hint)

func set_map(texture: Texture2D, locations: Array, selected_id := "") -> void:
	map_view.set_map(texture, locations, selected_id)


## 空字典 = 回到地图；非空 = 显示这一帧战场。
func set_battle(snapshot: Dictionary) -> void:
	var running := not snapshot.is_empty()
	battle_view.visible = running
	map_view.visible = not running
	if running:
		battle_view.set_snapshot(snapshot)
		_update_hud(snapshot)
	else:
		battle_view.clear()
		hud.visible = false
		settle_scrim.visible = false
		settle_panel.visible = false


func _update_hud(snapshot: Dictionary) -> void:
	var waves := maxi(1, int(snapshot.get("waves", 1)))
	var wave := clampi(int(snapshot.get("wave", 0)) + 1, 1, waves)
	wave_label.text = "第 %d/%d 波" % [wave, waves]
	var progress := float(snapshot.get("progress", 0.0))
	if bool(snapshot.get("finished", false)):
		progress = 1.0
	wave_bar.value = clampf(progress, 0.0, 1.0) * 100.0
	# 打完就把 HUD 让给结算面板，两个信息不在同一屏抢位置。
	var settlement: Dictionary = snapshot.get("settlement", {})
	hud.visible = settlement.is_empty()
	settle_scrim.visible = not settlement.is_empty()
	settle_panel.visible = not settlement.is_empty()
	if not settlement.is_empty():
		_show_settlement(settlement)


func _show_settlement(data: Dictionary) -> void:
	var won := bool(data.get("won", false))
	var first := bool(data.get("first_clear", false))
	settle_title.text = "远征胜利" if won else "远征失利"
	settle_title.add_theme_color_override("font_color", UI.GREEN if won else UI.ORANGE)
	settle_detail.text = "%s · 打到第 %d/%d 波 · %d 秒" % [
		str(data.get("stage", "")), int(data.get("wave", 0)), int(data.get("waves", 0)),
		int(data.get("seconds", 0))]
	settle_loot.visible = won
	if won:
		var loot := "+%d 金币   +%d 木材" % [int(data.get("gold", 0)), int(data.get("wood", 0))]
		if int(data.get("metals", 0)) > 0:
			loot += "   +%d 秘银" % int(data.get("metals", 0))
		settle_loot.text = loot
		if first:
			settle_note.text = "首次通关 · 额外秘银奖励"
		else:
			settle_note.text = "重复挑战 · 奖励按 %d%% 结算" % int(round(float(data.get("rate", 1.0)) * 100.0))
	else:
		settle_note.text = "队伍全灭或超出单波时限。"
	var delay := int(round(float(data.get("delay", 0.0))))
	settle_hint.text = ("%d 秒后自动再战" % delay) if bool(data.get("auto", true)) else "稍后自动返回地图"

func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _panel(parent: Node) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	return column

func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button

func set_provider_available(available: bool) -> void:
	provider_available = available
	map_view.set_available(available)
	if not available:
		set_map(null, [])
		set_battle({})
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
