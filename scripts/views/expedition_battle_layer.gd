extends Control
## 远征战场层：地图之上的一块覆盖层，负责"打起来之后"的所有显示。
##
## 为什么单独一个文件：远征页本身由组员的场景驱动（`expedition_preparation.tscn`
## 绑定按钮与文案），战场是后来接进来的东西，塞进那一页会让两边的改动互相打架。
## 这里只做加法——远征页在 `_ready()` 里挂一个实例上去，其余代码不用改。
## 关掉远征（`Data.EXPEDITION_ENABLED`）时这一层不会被创建。

signal abort_requested
## 结算面板上的三个选择：map / retry / next。由页面转给 provider。
signal settle_action(action: String)

const UI = preload("res://scripts/views/ui_theme.gd")
const Battle = preload("res://scripts/views/expedition_battle.gd")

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
var settle_actions: HBoxContainer
var settle_map_button: Button
var settle_retry_button: Button
var settle_next_button: Button

func _ready() -> void:
	# 层本身不吃鼠标：只有 HUD 上的按钮该被点到，其余穿透给下面的地图。
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view = Battle.new()
	battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view.visible = false
	battle_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(battle_view)
	_build_hud()
	_build_settlement()


## 空字典 = 回到地图；非空 = 显示这一帧战场。
func set_snapshot(snapshot: Dictionary) -> void:
	visible = not snapshot.is_empty()
	if snapshot.is_empty():
		battle_view.visible = false
		battle_view.clear()
		hud.visible = false
		settle_scrim.visible = false
		settle_panel.visible = false
		return
	battle_view.visible = true
	battle_view.set_snapshot(snapshot)
	_update_hud(snapshot)


func clear() -> void:
	set_snapshot({})


## 波次 HUD：贴在战场左上角，回答"现在打到第几波、这一关还剩多少"。
## 进度是「已完成波 + 本波已用时间 / 单波时限」，所以条一直往前走，不会卡住。
func _build_hud() -> void:
	hud = VBoxContainer.new()
	hud.z_index = 2
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	add_child(hud)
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
	wave_bar.add_theme_stylebox_override("background", preload("res://assets/ui/samurai/progress_track.tres"))
	wave_bar.add_theme_stylebox_override("fill", preload("res://assets/ui/samurai/progress_fill.tres"))
	hud.add_child(wave_bar)
	# 打一半想换关是常态：给一个明确的出口，别让人只能等它自己打完。
	abort_button = _button("返回地图", func(): abort_requested.emit())
	UI.button_icon(abort_button, "previous", 16)
	abort_button.custom_minimum_size = Vector2(96, 26)
	abort_button.tooltip_text = "中止本次远征（不发奖励），回到地图改选关卡"
	abort_button.add_theme_font_size_override("font_size", 12)
	hud.add_child(abort_button)


## 结算面板：一场打完（胜负都算）盖在战场中央，停 REPEAT_DELAY 秒后自动收起。
func _build_settlement() -> void:
	# 压一层半透明底：结算要像"弹窗"，不然面板和底下的角色糊在一起看不清。
	settle_scrim = ColorRect.new()
	settle_scrim.color = Color(0.10, 0.16, 0.14, 0.38)
	settle_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_scrim.visible = false
	# 单位精灵带了 z_index（我方 1 / 敌方 0），不加层高就会被自己的兵卒穿透。
	settle_scrim.z_index = 2
	add_child(settle_scrim)
	settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settle_panel = PanelContainer.new()
	settle_panel.z_index = 3
	settle_panel.visible = false
	# 面板上有按钮了，必须主动吃鼠标：IGNORE 会让点击穿到下面的地图，
	# 结算时点到"重玩"说不定顺带把地图上的钉子也点了。
	settle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settle_panel.add_theme_stylebox_override("panel", UI.ornament("eee4cc", "b6a17c", 14))
	add_child(settle_panel)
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
	# 三个出口。以前的结算只有一行"4 秒后自动再战"，玩家既看不清战报，
	# 也回不到地图重新选关 —— 打完一场就被锁在这一关上。
	settle_actions = HBoxContainer.new()
	settle_actions.alignment = BoxContainer.ALIGNMENT_CENTER
	settle_actions.add_theme_constant_override("separation", 6)
	column.add_child(settle_actions)
	settle_map_button = _button("返回地图", func(): settle_action.emit("map"))
	UI.button_icon(settle_map_button, "map", 16)
	settle_map_button.tooltip_text = "收起战报，回到地图重新选关。"
	settle_actions.add_child(settle_map_button)
	settle_retry_button = _button("重玩", func(): settle_action.emit("retry"))
	UI.button_icon(settle_retry_button, "repeat", 16)
	settle_retry_button.tooltip_text = "再打一遍这一关。已通关的关卡就是刷关，奖励按重复挑战结算。"
	settle_actions.add_child(settle_retry_button)
	settle_next_button = _button("下一关", func(): settle_action.emit("next"))
	UI.button_icon(settle_next_button, "next", 16)
	settle_next_button.tooltip_text = "直接开下一关。"
	settle_actions.add_child(settle_next_button)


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
	var mutual := bool(data.get("mutual", false))
	settle_title.text = "远征胜利" if won else "远征失利"
	if mutual:
		settle_title.text = "惨胜 · 同归于尽"
	settle_title.add_theme_color_override("font_color", UI.GREEN if won else UI.ORANGE)
	settle_detail.text = "挂机 %d · %s · 打到第 %d/%d 波 · %d 秒" % [
		int(data.get("idle", 1)), str(data.get("stage", "")), int(data.get("wave", 0)),
		int(data.get("waves", 0)), int(data.get("seconds", 0))]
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
	# 挂机时的结算不是"停在这里等你想"，而是一段战后小憩：
	# 倒计时结束自己接着打，而且**默认还是这一关**，只有首通才往前走一格。
	var delay := int(round(float(data.get("delay", 0.0))))
	var auto := bool(data.get("auto", false))
	if auto and delay > 0:
		if bool(data.get("advance", false)):
			settle_hint.text = "%d 秒后自动推进到「%s」（首通）" % [
				delay, str(data.get("advance_label", ""))]
		else:
			settle_hint.text = "%d 秒后自动再刷这一关" % delay
	else:
		settle_hint.text = "挂机已暂停 —— 选一个出口继续。"
	# 「下一关」只在赢了、而且下面那关真的打得开时出现；
	# 打完区域最后一关时它必须消失，否则就是一个点了没反应的按钮。
	var has_next := bool(data.get("has_next", false))
	settle_next_button.visible = has_next
	var next_label := String(data.get("next_label", ""))
	settle_next_button.tooltip_text = ("直接开下一关：%s" % next_label) if not next_label.is_empty() \
		else "直接开下一关。"
	settle_retry_button.text = "重玩 · 刷关" if bool(data.get("cleared_before", false)) else "重玩"


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button
