extends Control
## 远征战场层：地图之上的一块覆盖层，负责"打起来之后"的所有显示。
##
## 为什么单独一个文件：远征页本身由组员的场景驱动（`expedition_preparation.tscn`
## 绑定按钮与文案），战场是后来接进来的东西，塞进那一页会让两边的改动互相打架。
## 这里只做加法——远征页在 `_ready()` 里挂一个实例上去，其余代码不用改。
## 关掉远征（`Data.EXPEDITION_ENABLED`）时这一层不会被创建。

signal abort_requested
## 结算操作：map / team / retry / next。由控制器转给既有导航或 provider。
signal settle_action(action: String)

const UI = preload("res://scripts/views/ui_theme.gd")
const Battle = preload("res://scripts/views/expedition_battle.gd")

var battle_view: Control
var hud: PanelContainer
var stage_label: Label
## 关卡名旁边那一小块"一队 / 二队"。两支队伍可以同时在不同关卡上打，
## 顶部不写清楚是哪一队，玩家切过来只会看到"同一关有两个进度"的错觉。
var team_label: Label
## 第三行：这一场是哪几个人在打（只写名字 · 职业）。
var roster_label: Label
var battle_detail: Label
var wave_label: Label
var wave_bar: ProgressBar
var _wave_track: StyleBoxFlat
var _wave_tween: Tween
var abort_button: Button
var settle_scrim: ColorRect
var settle_panel: PanelContainer
var settle_title: Label
var settle_detail: Label
var settle_loot: RichTextLabel
var settle_note: Label
var settle_hint: Label
var settle_actions: HBoxContainer
var settle_map_button: Button
var settle_team_button: Button
var settle_retry_button: Button
var settle_next_button: Button

func _ready() -> void:
	# 层本身不吃鼠标：只有 HUD 上的按钮该被点到，其余穿透给下面的地图。
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view = Battle.new()
	battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view.visible = false
	battle_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(battle_view)
	_build_hud()
	battle_view.wave_arrived.connect(_highlight_wave)
	_build_settlement()


## 空字典 = 回到地图；非空 = 显示这一帧战场。
func set_snapshot(snapshot: Dictionary) -> void:
	visible = not snapshot.is_empty()
	if snapshot.is_empty():
		battle_view.visible = false
		battle_view.clear()
		_reset_wave_highlight()
		hud.visible = false
		abort_button.visible=false
		settle_scrim.visible = false
		settle_panel.visible = false
		return
	battle_view.visible = true
	battle_view.set_snapshot(snapshot)
	_update_hud(snapshot)


func set_motion_enabled(enabled: bool) -> void:
	battle_view.set_motion_enabled(enabled)
	if not enabled:_reset_wave_highlight()

func clear() -> void:
	set_snapshot({})


## Compact, screen-space controls stay fixed while the entire arena moves below.
func _hud_style() -> StyleBox:
	var panel := UI.ornament("eee4cce8", "b6a17c", 9)
	panel.content_margin_left = 12
	panel.content_margin_right = 12
	return panel

func _build_hud() -> void:
	hud=PanelContainer.new();hud.z_index=2;hud.mouse_filter=Control.MOUSE_FILTER_STOP
	hud.add_theme_stylebox_override("panel",_hud_style())
	add_child(hud)
	hud.position=Vector2(12,12)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",4);hud.add_child(column)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 7)
	column.add_child(heading)
	var crest := TextureRect.new()
	crest.texture = UI.icon("weapon")
	crest.custom_minimum_size = Vector2(19, 19)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_child(crest)
	stage_label = _hud_label("浮岛演武", 16)
	stage_label.add_theme_color_override("font_color", UI.INK)
	heading.add_child(stage_label)
	team_label = _hud_label("", 11)
	team_label.add_theme_color_override("font_color", UI.ORANGE)
	team_label.mouse_filter = Control.MOUSE_FILTER_PASS
	heading.add_child(team_label)
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",8);column.add_child(row)
	wave_label=_hud_label("第 1/3 波",11);wave_label.add_theme_color_override("font_color",UI.MUTED);row.add_child(wave_label)
	wave_bar=ProgressBar.new();wave_bar.custom_minimum_size=Vector2(84,3)
	wave_bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	wave_bar.max_value=100.0;wave_bar.show_percentage=false;wave_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_wave_track = StyleBoxFlat.new()
	_wave_track.bg_color = Color("cec4ac")
	_wave_track.set_corner_radius_all(1)
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("9e8661");fill.set_corner_radius_all(1)
	wave_bar.add_theme_stylebox_override("background",_wave_track);wave_bar.add_theme_stylebox_override("fill",fill)
	row.add_child(wave_bar)
	battle_detail=_hud_label("",11);battle_detail.add_theme_color_override("font_color",UI.MUTED);row.add_child(battle_detail)
	# 参战名单单独一行、允许折行：满编 5 个人用逗号串起来会有一百多像素，
	# 挤进上面那行会把波次条压成一条缝。定一个最小宽度让它自己换行，
	# HUD 宽度就稳在 250 上下，不会随队伍长度撑成一张横幅。
	roster_label = _hud_label("", 11)
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_label.custom_minimum_size = Vector2(236, 0)
	roster_label.size_flags_horizontal = Control.SIZE_FILL
	roster_label.add_theme_color_override("font_color", UI.MUTED)
	roster_label.mouse_filter = Control.MOUSE_FILTER_PASS
	column.add_child(roster_label)
	abort_button=_quiet_button("撤退",func():abort_requested.emit())
	UI.button_icon(abort_button,"retreat",13)
	abort_button.tooltip_text="中止本次远征，返回地图"
	abort_button.z_index=2;add_child(abort_button)
	abort_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	abort_button.offset_left=-106;abort_button.offset_right=-12;abort_button.offset_top=12;abort_button.offset_bottom=42
	hud.visible=false;abort_button.visible=false

func _reset_wave_highlight() -> void:
	if _wave_tween != null:
		_wave_tween.kill()
		_wave_tween = null
	_wave_track.bg_color = Color("cec4ac")

func _highlight_wave() -> void:
	_reset_wave_highlight()
	_wave_track.bg_color = Color("b78f4e")
	_wave_tween = create_tween()
	_wave_tween.tween_property(_wave_track, "bg_color", Color("cec4ac"), .48)

func _hud_label(text: String,font_size: int) -> Label:
	var label:=_label(text,font_size)
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	return label

func _quiet_button(text: String,action: Callable) -> Button:
	var button:=Button.new();button.text=text;button.custom_minimum_size=Vector2(28,26)
	button.add_theme_font_size_override("font_size",12)
	button.add_theme_color_override("font_color",Color("514b3b"))
	button.add_theme_color_override("font_hover_color",Color("8f4232"))
	var quiet:=StyleBoxFlat.new();quiet.bg_color=Color("f1e7d3ed");quiet.set_corner_radius_all(4)
	quiet.content_margin_left=6;quiet.content_margin_right=6
	button.add_theme_stylebox_override("normal",quiet)
	button.add_theme_stylebox_override("disabled",quiet)
	button.add_theme_stylebox_override("focus",UI.ornament("00000000","a34e39",0,"focus"))
	var hover:=quiet.duplicate();hover.bg_color=Color("e0d4bb")
	button.add_theme_stylebox_override("hover",hover);button.add_theme_stylebox_override("pressed",hover)
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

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
	settle_detail.autowrap_mode = TextServer.AUTOWRAP_OFF
	settle_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settle_detail.add_theme_color_override("font_color", UI.MUTED)
	column.add_child(settle_detail)
	settle_loot = preload("res://scripts/views/resource_text.gd").new()
	settle_loot.role=&"section"
	settle_loot.icon_extent=22
	settle_loot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	settle_loot.add_theme_color_override("default_color", UI.ORANGE)
	column.add_child(settle_loot)
	settle_note = _label("", 12)
	settle_note.mouse_filter = Control.MOUSE_FILTER_PASS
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
	settle_team_button = _button("整备旅团", func(): settle_action.emit("team"))
	UI.button_icon(settle_team_button, "party", 16)
	settle_team_button.tooltip_text = "前往居所调整编队、提升等级或强化兵装，再回来重试。"
	settle_actions.add_child(settle_team_button)
	settle_retry_button = _button("重玩", func(): settle_action.emit("retry"))
	UI.button_icon(settle_retry_button, "retry", 16)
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
	var title := str(snapshot.get("stage_name", ""))
	if title.is_empty():
		title = str(snapshot.get("settlement", {}).get("stage", "")).split("·")[-1].strip_edges()
	stage_label.text = title if not title.is_empty() else str(snapshot.get("map", {}).get("name", "远征"))
	var ally:=0;var enemy:=0
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary or float(unit.get("hp",0.0))<=0.0:continue
		if String(unit.get("team","red"))=="red":ally+=1
		else:enemy+=1
	var elapsed:=int(snapshot.get("elapsed",0.0))
	battle_detail.text = "%02d:%02d" % [elapsed / 60, elapsed % 60]
	battle_detail.tooltip_text = "我方 %d · 敌方 %d" % [ally, enemy]
	battle_detail.mouse_filter = Control.MOUSE_FILTER_PASS
	var progress := float(snapshot.get("progress", 0.0))
	if bool(snapshot.get("finished", false)):
		progress = 1.0
	wave_bar.value = clampf(progress, 0.0, 1.0) * 100.0
	# 打完就把 HUD 让给结算面板，两个信息不在同一屏抢位置。
	var settlement: Dictionary = snapshot.get("settlement", {})
	var opening_settlement := not settlement.is_empty() and not settle_panel.visible
	hud.visible = settlement.is_empty()
	abort_button.visible=settlement.is_empty()
	_update_roster(snapshot)
	battle_view.set_camera_enabled(settlement.is_empty())
	settle_scrim.visible = not settlement.is_empty()
	settle_panel.visible = not settlement.is_empty()
	if not settlement.is_empty():
		_show_settlement(settlement)
		if opening_settlement:_focus_settlement.call_deferred()


## 战场顶部"谁在打"那一行。
##
## 玩家在标签页之间切换时最容易失去的上下文就是"现在看的是哪一队、队伍里有谁"：
## 地图上只画钉子，战场里只画小人，两边的名字都对不上。所以这里把名字和职业写死
## 在 HUD 上 —— 换人不换关的时候，玩家能立刻看出对面那队换了阵容。
##
## 高度不够（窗口压到很矮）时退化成"参战 N 人"：一行五个人名折成三四行会把
## 战场盖掉一半，而那时候玩家更需要看见战场。完整名单留在 tooltip 里。
func _update_roster(snapshot: Dictionary) -> void:
	if roster_label == null:
		return
	var team := str(snapshot.get("team_label", ""))
	team_label.text = team
	team_label.visible = not team.is_empty()
	var rows: Array = snapshot.get("roster_line", [])
	if rows.is_empty():
		var fallback := str(snapshot.get("team", ""))
		roster_label.visible = not fallback.is_empty()
		roster_label.text = fallback
		roster_label.tooltip_text = fallback
		return
	roster_label.visible = true
	var names: Array[String] = []
	for row in rows:
		if not row is Dictionary:
			continue
		names.append("%s·%s" % [str(row.get("name", "")), str(row.get("job", ""))])
	var full := " / ".join(names)
	roster_label.tooltip_text = "%s参战 %d 人：\n%s" % [team, names.size(), full] if not team.is_empty() \
		else "参战 %d 人：\n%s" % [names.size(), full]
	if size.y < 320.0:
		roster_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		roster_label.text = "参战 %d 人" % names.size()
		return
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_label.text = "参战：" + full


## 玩家主动点开这一队的标签时，战报是"刚被打开"的：焦点应该落在它的主操作上。
## `_focus_settlement` 里那道 `is_ancestor_of` 守卫是给"战报自己冒出来"的场景用的
## （结算完成时玩家可能正在搜人名，不许被拽走），主动切换标签则要相反。
func focus_settlement() -> void:
	if not settle_panel.is_visible_in_tree() or not get_window().visible:
		return
	settle_map_button.grab_focus()


func _focus_settlement() -> void:
	if not settle_panel.is_visible_in_tree() or not get_window().visible:return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or is_ancestor_of(focus):
		settle_map_button.grab_focus()


func _show_settlement(data: Dictionary) -> void:
	var won := bool(data.get("won", false))
	var first := bool(data.get("first_clear", false))
	var defeat_reason := str(data.get("defeat_reason", ""))
	var team := str(data.get("team_label", ""))
	settle_title.text = "%s%s · %s" % [team + " · " if not team.is_empty() else "",
		stage_label.text, "胜利" if won else "失利"]
	settle_title.add_theme_color_override("font_color", UI.GREEN if won else UI.ORANGE)
	settle_detail.text = "第 %d/%d 波   ·   %d 秒" % [
		int(data.get("wave", 0)), int(data.get("waves", 0)), int(data.get("seconds", 0))]
	settle_loot.visible = won
	if won:
		var loot := "金币 +%d   木材 +%d" % [int(data.get("gold", 0)), int(data.get("wood", 0))]
		if int(data.get("metals", 0)) > 0:
			loot += "   秘银 +%d" % int(data.get("metals", 0))
		settle_loot.set_value(loot)
		if first:
			if int(data.get("metals_overflow", 0)) > 0:
				settle_note.text = "首次通关 · 秘银已达上限"
			elif int(data.get("metals", 0)) > 0:
				settle_note.text = "首次通关 · 额外秘银奖励"
			else:
				settle_note.text = "首次通关"
		else:
			settle_note.text = "重复挑战 · 奖励按 %d%% 结算" % int(round(float(data.get("rate", 1.0)) * 100.0))
	else:
		settle_note.text = {"timeout":"单波战斗超时", "wipe":"队伍全灭"}.get(defeat_reason, "队伍全灭或超出单波时限。")
	settle_note.tooltip_text = "秘银库存已满，本次 %d 枚额外秘银未能入账。" % int(data.metals_overflow) if int(data.get("metals_overflow", 0)) > 0 else settle_note.text
	var delay := int(round(float(data.get("delay", 0.0))))
	var auto := bool(data.get("auto", false))
	# 倒计时走的是模型那边的钟，这里只显示它推过来的剩余秒数（缺省用总时长）。
	var left := int(data.get("countdown", delay))
	settle_hint.text = ""
	if auto:
		# 文案要说清"自动去哪"：首通进下一关，刷关原地重开 —— 两者差一步，写错会让人以为打丢了进度。
		settle_hint.text = ("%d 秒后自动进入下一关…" % left) if bool(data.get("auto_next", false)) \
			else ("%d 秒后自动再战这一关…" % left)
	if not won:
		# 输了照样自动重开，但要把"该补什么"一起说 —— 否则玩家只看到又开了一场。
		var advice := String({"timeout":"补输出或增加出战成员", "wipe":"补生存或调整前排"}.get(
			defeat_reason, "先整备队伍"))
		settle_hint.text = ("%d 秒后自动再战这一关 · %s" % [left, advice]) if auto \
			else advice + "后再回来挑战。"
	settle_hint.visible = not settle_hint.text.is_empty()
	settle_team_button.visible = not won
	# 「下一关」只在赢了、而且下面那关真的打得开时出现；
	# 打完区域最后一关时它必须消失，否则就是一个点了没反应的按钮。
	var has_next := bool(data.get("has_next", false))
	settle_next_button.visible = has_next
	settle_next_button.theme_type_variation = &"PrimaryButton" if first and has_next else &""
	settle_retry_button.theme_type_variation = &"PrimaryButton" if won and not (first and has_next) else &""
	settle_team_button.theme_type_variation = &"PrimaryButton" if not won else &""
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
