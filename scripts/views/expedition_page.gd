extends VBoxContainer
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const BattleLayer = preload("res://scripts/views/expedition_battle_layer.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
## UI-only preparation surface. The PvE owner supplies selections and validates start.
signal stage_selection_requested
signal team_selection_requested
signal start_requested
signal expand_requested
signal codex_requested
signal stage_location_requested(id: String)
signal abort_requested
## 结算面板上的「返回地图 / 重玩 / 下一关」，原样转给 provider。
signal settle_action_requested(action: String)
## 点了某个挂机标签。只换"看哪一个"，不打断任何一场战斗。
signal squad_selected(index: int)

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
## 战场层与维护横幅都是"后接进来的东西"：位图场景里没有它们，
## 所以在运行时挂上去，组员改 `expedition_preparation.tscn` 不会跟我们冲突。
var battle_layer: Control
var maintenance_banner: PanelContainer
var maintenance_mode := false
## 挂机标签栏：多个挂机位同时存在，但**屏幕上永远只摊开一个**，
## 其余折成标签排在上面，点一下就换过来（像浏览器标签页，而不是开好几个窗口）。
var tab_bar: HBoxContainer
var _tab_buttons: Array = []
var _tab_signature := ""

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
	_build_tabs()
	_build_maintenance()
	_build_battle_layer()
	resized.connect(_arrange)
	_arrange()
	_refresh_buttons()

## 标签栏常驻在整页最上面（维护横幅会插到它前面）。
## 只有一个挂机位时整条都收起来 —— 一个标签的"标签栏"是纯噪音。
func _build_tabs() -> void:
	tab_bar = HBoxContainer.new()
	tab_bar.name = "IdleTabs"
	tab_bar.add_theme_constant_override("separation", 4)
	tab_bar.visible = false
	full_view.add_child(tab_bar)
	full_view.move_child(tab_bar, 0)


## 挂机标签：每到一层就重建 / 更新按钮。内容没变就不动，
## 否则每 0.25 秒重建一次按钮会一直在抢焦点。
func set_squads(rows: Array, active: int) -> void:
	if tab_bar == null:
		return
	var signature := str(active)
	for row in rows:
		signature += "|%s;%s;%s" % [row.title, row.state, row.auto]
	if signature == _tab_signature:
		return
	_tab_signature = signature
	tab_bar.visible = rows.size() > 1
	while _tab_buttons.size() > rows.size():
		var extra: Button = _tab_buttons.pop_back()
		tab_bar.remove_child(extra)
		extra.queue_free()
	for i in range(rows.size()):
		var row: Dictionary = rows[i]
		var button: Button
		if i < _tab_buttons.size():
			button = _tab_buttons[i]
		else:
			button = _make_tab_button(i)
			_tab_buttons.append(button)
			tab_bar.add_child(button)
		button.text = "%s · %s" % [String(row.title), String(row.state)]
		button.button_pressed = i == active
		button.tooltip_text = "%s\n出战：%s\n已刷 %d 胜 / %d 负" % [
			String(row.stage), String(row.members), int(row.wins), int(row.losses)]


func _make_tab_button(index: int) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.custom_minimum_size = Vector2(0, 30)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(func(): _on_tab_pressed(index))
	return button


## 点标签：先把"只有一个按下"这件事在本层摆平，再通知 provider。
## 不这么做的话，点当前标签（provider 认为没变化、不回声）会留下两个同时按下的标签。
func _on_tab_pressed(index: int) -> void:
	for i in range(_tab_buttons.size()):
		var button: Button = _tab_buttons[i]
		button.set_pressed_no_signal(i == index)
	squad_selected.emit(index)

## 战场层盖在地图上（与 MapView 同一父节点、排在它后面）。
func _build_battle_layer() -> void:
	battle_layer = BattleLayer.new()
	battle_layer.visible = false
	map_view.get_parent().add_child(battle_layer)
	battle_layer.abort_requested.connect(func(): abort_requested.emit())
	battle_layer.settle_action.connect(func(action): settle_action_requested.emit(action))

func _arrange() -> void:
	preparation_row.vertical = size.x < 700

func set_map(texture: Texture2D, locations: Array, selected_id := "") -> void:
	map_view.set_map(texture, locations, selected_id)

## 战斗帧：空字典 = 回到地图，非空 = 把镜头交给战场层。
func set_battle(snapshot: Dictionary) -> void:
	if battle_layer == null:
		return
	var running := not snapshot.is_empty()
	battle_layer.set_snapshot(snapshot)
	map_view.visible = not running
	# 打起来的时候"选择关卡 / 选择队伍 / 出发"这三行没有意义，藏掉省得误点。
	if preparation_row != null:
		preparation_row.visible = not running


## 维护期横幅：只解释"为什么打不了"，不改任何按钮状态——
## 按钮由 `set_provider_available(false)` 统一禁用，两边职责分开。
func _build_maintenance() -> void:
	maintenance_banner = PanelContainer.new()
	maintenance_banner.visible = false
	maintenance_banner.add_theme_stylebox_override("panel", UI.ornament("fdf3e2", "c9a25e", 10))
	full_view.add_child(maintenance_banner)
	full_view.move_child(maintenance_banner, 0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	maintenance_banner.add_child(column)
	var title := Label.new()
	title.text = "远征暂未开放"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", UI.ORANGE)
	column.add_child(title)
	var body := Label.new()
	body.text = "关卡暂未开放，可先查看角色图鉴或管理旅团。"
	body.add_theme_font_size_override("font_size", 12)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(body)


func set_maintenance(enabled: bool) -> void:
	maintenance_mode = enabled
	_refresh_maintenance_layout()
	if maintenance_banner != null:
		maintenance_banner.visible = enabled
	# 维护期把整块地图收起来：留一个空荡荡的"暂无可选关卡"框，看起来像坏了。
	# 只在 provider 真的没绑定时才收——widget 级测试会手动 set_provider_available(true)，
	# 那时候应该照常显示地图。
	if enabled and not provider_available:
		status.text = "远征暂未开放。"
		status.add_theme_color_override("font_color", UI.ORANGE)
		map_view.visible = false
	elif not enabled:
		map_view.visible = true

func _refresh_maintenance_layout() -> void:
	var unavailable := maintenance_mode and not provider_available
	status.visible = not unavailable
	map_view.get_parent().custom_minimum_size.y = 56 if unavailable else 96


func set_provider_available(available: bool) -> void:
	provider_available = available
	_refresh_maintenance_layout()
	map_view.set_available(available)
	if not available:
		set_map(null, [])
		set_battle({})
		reset_preparation()
		if tab_bar != null:
			tab_bar.visible = false
			_tab_signature = ""
	else:
		map_view.visible = true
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
