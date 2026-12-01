extends PanelContainer
## 远征页悬浮导航/队签：地图态使用浅和纸浮托，战场态统一切换为与右上控条同源的深木微透材质。
##
## 这里只是视图开关：点哪个标签由页面决定显示哪一队的快照，
## 标签本身不碰 provider、不碰运行态。所以它天生不会"点一下把战斗重置了"。
signal view_requested(index: int)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const WALNUT_TEX = preload("res://assets/ui/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/textures/washi_paper.png")

var buttons := {}
var _group := ButtonGroup.new()
var _row := HBoxContainer.new()
var _in_battle := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_row.add_theme_constant_override("separation", 4)
	add_child(_row)
	draw.connect(_draw_surface)
	set_battle_style(false)
	set_tab(-1, GameText.battle_ui("expedition_team_tabs.ready"), false)
	select(-1)


func set_battle_style(in_battle: bool) -> void:
	_in_battle = in_battle
	if in_battle:
		# 战场态改由 _draw_surface 亲手绘制左削尖木过所牌（单键）或锻铁包钉深杉木阵牌（双队签），彻底去现代方框
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 14 if buttons.size() <= 1 else 10
		empty.content_margin_right = 12 if buttons.size() <= 1 else 10
		empty.content_margin_top = 4
		empty.content_margin_bottom = 6
		add_theme_stylebox_override("panel", empty)
	else:
		var box := UI.flat_box({
			"corner_radius_top_left": 3, "corner_radius_top_right": 3,
			"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
			"bg_color": Color("f4ecd9", 0.92),
			"shadow_size": 6,
			"shadow_offset": Vector2(0, 2),
			"shadow_color": Color(0.14, 0.10, 0.06, 0.18),
			"content_margin_left": 8,
			"content_margin_right": 8,
			"content_margin_top": 3,
			"content_margin_bottom": 3,
		})
		add_theme_stylebox_override("panel", box)
	for index in buttons:
		_skin_button(buttons[index])
	queue_redraw()


func _draw_surface() -> void:
	if size.x < 10.0 or size.y < 10.0:
		return
	if _in_battle:
		var body := Rect2(Vector2.ZERO, Vector2(floorf(size.x), maxf(10.0, floorf(size.y) - 2.0)))
		if buttons.size() <= 1:
			# 温润浅桧木左削归途通行札（与本阵 return_pass 质感 100% 同源，清透零黑盒）
			var tip := 8.0
			var poly := PackedVector2Array([
				Vector2(body.position.x + tip, body.position.y),
				Vector2(body.end.x - 2.0, body.position.y),
				Vector2(body.end.x, body.position.y + 2.0),
				Vector2(body.end.x, body.end.y - 2.0),
				Vector2(body.end.x - 2.0, body.end.y),
				Vector2(body.position.x + tip, body.end.y),
				Vector2(body.position.x, floorf(body.position.y + body.size.y * 0.5)),
			])
			var sh := PackedVector2Array()
			for pt in poly:
				sh.append(pt + Vector2(0.0, 2.0))
			draw_colored_polygon(sh, Color(0.14, 0.10, 0.06, 0.24))
			draw_colored_polygon(poly, Color("f3ead6f0"))
			draw_texture_rect(WASHI_TEX, Rect2(body.position + Vector2(tip, 1.0), Vector2(maxf(4.0, body.size.x - tip - 2.0), maxf(4.0, body.size.y - 2.0))), true, Color(0.96, 0.92, 0.80, 0.42))
			draw_rect(Rect2(body.position.x + tip, body.position.y, maxf(0.0, body.size.x - tip - 2.0), 1.5), Color(1.0, 0.99, 0.94, 0.82))
			draw_rect(Rect2(body.position.x + tip, body.end.y - 2.0, maxf(0.0, body.size.x - tip - 2.0), 2.0), Color(0.36, 0.27, 0.16, 0.22))
			# 右端一枚清雅穿绳孔
			var ry := floorf(body.position.y + body.size.y * 0.5)
			draw_rect(Rect2(body.end.x - 7.0, ry - 1.5, 3.0, 3.0), Color("8c7455", 0.55))
		else:
			# 双队并行：清雅浅桧和纸队签条
			var step := 2.0
			draw_rect(Rect2(step, 2.0, body.size.x - step * 2.0, body.size.y), Color(0.14, 0.10, 0.06, 0.22))
			draw_rect(Rect2(0.0, step + 2.0, body.size.x, body.size.y - step * 2.0), Color(0.14, 0.10, 0.06, 0.22))
			draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, body.size.y), Color("f4ecd9f2"))
			draw_rect(Rect2(0.0, step, body.size.x, body.size.y - step * 2.0), Color("f4ecd9f2"))
			draw_texture_rect(WASHI_TEX, body.grow(-2.0), true, Color(0.96, 0.92, 0.80, 0.42))
			draw_rect(Rect2(2.0, 0.0, body.size.x - 4.0, 1.5), Color(1.0, 0.99, 0.94, 0.80))
			draw_rect(Rect2(2.0, body.end.y - 2.0, body.size.x - 4.0, 2.0), Color(0.36, 0.27, 0.16, 0.20))
	else:
		draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, size), true, Color(0.96, 0.92, 0.80, 0.36))
		draw_rect(Rect2(3.0, 0.0, size.x - 6.0, 1.0), Color(1.0, 0.99, 0.94, 0.72))


func _skin_button(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size = Vector2(0, 24)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", UI.Typography.HEADING)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("outline_size", 0)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 6
	empty.content_margin_right = 6
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	var hover := UI.flat_box({
		"bg_color": Color("dfd0b0", 0.65) if _in_battle else Color("dccfb4", 0.55),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": 6, "content_margin_right": 6,
		"content_margin_top": 2, "content_margin_bottom": 2,
	})
	var pressed := UI.flat_box({
		"bg_color": Color("d8c59e", 0.82) if _in_battle else Color("d8c59e", 0.80),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": 6, "content_margin_right": 6,
		"content_margin_top": 2, "content_margin_bottom": 2,
	})
	if _in_battle:
		button.add_theme_color_override("font_color", Color("3b2e22"))
		for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(st, Color("221810"))
		button.add_theme_color_override("font_pressed_color", Color("9e3d2d"))
	else:
		button.add_theme_color_override("font_color", Color("5e4b36"))
		for st in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(st, Color("291d13"))
		button.add_theme_color_override("font_pressed_color", Color("9c3828"))
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)


## 建/更新一个标签。`badge` 表示"这一队有新战报，而你正在看别的"。
func set_tab(index: int, text: String, badge: bool) -> void:
	var button: Button = buttons.get(index)
	if button == null:
		button = Button.new()
		button.toggle_mode = true
		button.button_group = _group
		_skin_button(button)
		button.pressed.connect(func(): view_requested.emit(index))
		_row.add_child(button)
		buttons[index] = button
	UI.set_copy(button, text + ("！" if badge else ""))


## 只留下还在的标签（队伍撤退 / 结算返回地图后，它的标签就该消失）。
func drop_extra(keep: Array) -> void:
	for index in buttons.keys():
		if keep.has(index):
			continue
		var button: Button = buttons[index]
		buttons.erase(index)
		_row.remove_child(button)
		button.queue_free()


func select(index: int) -> void:
	for k in buttons:
		var btn: Button = buttons[k]
		if is_instance_valid(btn):
			btn.set_pressed_no_signal(k == index)


func has_index(index: int) -> bool:
	return buttons.has(index)
