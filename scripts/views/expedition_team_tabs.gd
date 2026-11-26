extends HBoxContainer
## 远征页顶部的标签行：第一个固定是「地图」，之后每个**有战场**的队伍一个。
##
## 这里只是视图开关：点哪个标签由页面决定显示哪一队的快照，
## 标签本身不碰 provider、不碰运行态。所以它天生不会"点一下把战斗重置了"。
signal view_requested(index: int)

const UI = preload("res://scripts/views/ui_theme.gd")

var buttons := {}
var _group := ButtonGroup.new()


func _ready() -> void:
	add_theme_constant_override("separation", 2)
	custom_minimum_size.y = 22
	set_tab(-1, "地图", false, "回到地图，选择关卡")
	select(-1)


## 建/更新一个标签。`badge` 表示"这一队有新战报，而你正在看别的"。
func set_tab(index: int, text: String, badge: bool, tooltip: String) -> void:
	var button: Button = buttons.get(index)
	if button == null:
		button = Button.new()
		button.toggle_mode = true
		button.button_group = _group
		button.theme_type_variation = &"TabButton"
		button.custom_minimum_size = Vector2(0, 22)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 11)
		button.pressed.connect(func(): view_requested.emit(index))
		add_child(button)
		buttons[index] = button
	button.text = text + ("！" if badge else "")
	button.tooltip_text = tooltip


## 只留下还在的标签（队伍撤退 / 结算返回地图后，它的标签就该消失）。
func drop_extra(keep: Array) -> void:
	for index in buttons.keys():
		if keep.has(index):
			continue
		var button: Button = buttons[index]
		buttons.erase(index)
		remove_child(button)
		button.queue_free()


func select(index: int) -> void:
	if buttons.has(index):
		buttons[index].set_pressed_no_signal(true)


func has_index(index: int) -> bool:
	return buttons.has(index)
