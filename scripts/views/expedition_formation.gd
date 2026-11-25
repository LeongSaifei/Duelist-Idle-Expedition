extends PanelContainer
## The map and the drop targets stay interactive while the portrait shelf is open.
class Portrait extends "res://scripts/views/character_card.gd":
	var name_strip_height := 0.0

	func _arrange() -> void:
		super._arrange()
		var portrait_area := Vector2(size.x, size.y - name_strip_height)
		var width := maxf(1.0, minf(portrait_area.x - 10, (portrait_area.y - 10) * COVER_ASPECT))
		cover.size = Vector2(width, width / COVER_ASPECT)
		cover.position = (portrait_area - cover.size) / 2
		drag_preview_size = cover.size
		art_material.set_shader_parameter("extent", cover.size)
		caption.visible = member_id.is_empty()
		if caption.visible:
			caption.position = Vector2.ZERO
			caption.size = size
			caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.hide()
		level_badge.hide()

class ShelfPortrait extends Portrait:
	const NAME_HEIGHT := 16.0

	func _init() -> void:
		super()
		name_strip_height = NAME_HEIGHT
		var ink := StyleBoxFlat.new()
		ink.bg_color = Color("504735ed")
		ink.corner_radius_bottom_right = 2
		ink.content_margin_left = 2
		ink.content_margin_right = 2
		status.add_theme_stylebox_override("normal", ink)
		var letters := LabelSettings.new()
		letters.font = Typography.ACTION
		letters.font_size = 8
		letters.font_color = Color("fff5dc")
		status.label_settings = letters
		status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING

	func fit_slot(slot_size: Vector2) -> void:
		# Leave enough width for three Chinese characters at the compact size.
		custom_minimum_size = Vector2(maxf(40, slot_size.x), slot_size.y + NAME_HEIGHT)

	func _arrange() -> void:
		super._arrange()
		caption.show()
		caption.position = Vector2(2, cover.position.y + cover.size.y + 1)
		caption.size = Vector2(maxf(1, size.x - 4), NAME_HEIGHT)
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		status.visible = not status.text.is_empty()
		status.position = cover.position - Vector2.ONE
		status.reset_size()

const GAP := 4
var anchor_button: Button
var slots: GridContainer
var grid := GridContainer.new()
var portrait_size := Vector2.ZERO
var selected_id := ""
var motion_enabled := true

func _ready() -> void:
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f4ecd9")
	paper.border_color = Color("a18c68")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(4)
	paper.shadow_size = 3
	paper.shadow_color = Color(0.16, 0.13, 0.09, 0.30)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		paper.set_content_margin(side, GAP)
	add_theme_stylebox_override("panel", paper)
	add_child(grid)
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	hide()
	set_process(false)

func present(owned: Array, deployed: Array) -> void:
	while grid.get_child_count() > owned.size():
		grid.get_child(-1).free()
	for i in owned.size():
		var card: ShelfPortrait
		if i == grid.get_child_count():
			card = ShelfPortrait.new()
			card.fit_slot(portrait_size)
			card.owned = true
			card.set_meta("ui_allow_caption_trim", true)
			grid.add_child(card)
			card.set_motion_enabled(motion_enabled)
			card.pressed.connect(_select.bind(card))
		else:
			card = grid.get_child(i)
		var entry: Dictionary = owned[i]
		card.member_id = entry.id
		card.cover.texture = null
		card.set_cover(entry.visual)
		card.caption.text = entry.name
		# 已经被**另一队**带走的人：打上队伍角标并直接禁用。
		# 以前他和待命的人长得一模一样，点下去才被模型拒（"该成员已在一队"），
		# 玩家只能一个个试过去 —— 给空队编队时根本看不出谁真的能用。
		var busy := String(entry.get("busy", ""))
		card.disabled = not busy.is_empty()
		card.status.text = busy if not busy.is_empty() else "%d级" % entry.level
		var slot := deployed.find(entry.id)
		var where := "出征位 %d" % (slot + 1) if slot >= 0 else "待命"
		if not busy.is_empty():
			where = "已在%s · 先从那一队移出" % busy
		card.tooltip_text = "%s · %s · Lv.%d\n%s" % [entry.name, entry.job, entry.level, where]
		card.accessibility_name = card.tooltip_text.replace("\n", " · ")
		card._arrange()
	grid.columns = maxi(1, owned.size())
	clear_selection()

func set_portrait_size(value: Vector2) -> void:
	if value == portrait_size: return
	portrait_size = value
	for card in grid.get_children():
		card.fit_slot(value)

func open(button: Button, slot_grid: GridContainer) -> void:
	anchor_button = button
	slots = slot_grid
	clear_selection()
	show()
	_position_shelf()
	set_process(true)

func close() -> void:
	hide()
	set_process(false)
	clear_selection()

func clear_selection() -> void:
	selected_id = ""
	for card in grid.get_children():
		card.set_pressed_no_signal(false)

func _select(card: Portrait) -> void:
	var select := selected_id != card.member_id
	clear_selection()
	if select:
		selected_id = card.member_id
		card.set_pressed_no_signal(true)

func set_motion_enabled(value: bool) -> void:
	motion_enabled = value
	for card in grid.get_children():
		card.set_motion_enabled(value)

func _process(_delta: float) -> void:
	_position_shelf()

func _position_shelf() -> void:
	var host := get_parent() as Control
	reset_size()
	var left := anchor_button.global_position.x - host.global_position.x - GAP
	var above := minf(anchor_button.global_position.y, slots.global_position.y) - host.global_position.y - size.y - GAP
	position = Vector2(clampf(left, 0, maxf(0, host.size.x - size.x)), maxf(0, above))
