extends VBoxContainer
const UI = preload("res://scripts/views/ui_theme.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
var summary: Label
var overall: ProgressBar
var filter: OptionButton
var grid: GridContainer
var cards := {}
var latest := {}
var motion_enabled := true

func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	add_child(header)
	summary = Label.new()
	UI.Typography.apply(summary, &"section")
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(summary)
	filter = OptionButton.new()
	for caption in ["全部成就", "未解锁", "已解锁"]:
		filter.add_item(caption)
	filter.item_selected.connect(func(_index): _apply_filter())
	header.add_child(filter)
	overall = ProgressBar.new()
	overall.custom_minimum_size.y = 10
	overall.show_percentage = false
	add_child(overall)
	var hint := Label.new()
	hint.text = "每一步成长，都值得铭记。解锁永久保留，成就不附加战力。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(hint, &"caption")
	hint.add_theme_color_override("font_color", UI.MUTED)
	add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	resized.connect(func(): grid.columns = 1 if size.x < 620 else 2)

func render(data: Dictionary) -> void:
	if data == latest:
		return
	latest = data.duplicate(true)
	summary.text = "旅途成就   %d / %d" % [int(data.get("unlocked", 0)), int(data.get("total", 0))]
	overall.max_value = maxi(1, int(data.get("total", 0)))
	overall.value = int(data.get("unlocked", 0))
	for row in data.get("rows", []):
		var id := str(row.id)
		if not cards.has(id):
			_build_card(row)
		var card: Dictionary = cards[id]
		var was_done: bool = card.badge.unlocked
		card.badge.configure(id, bool(row.done))
		if bool(row.done) and not was_done:
			card.badge.celebrate()
		card.status.text = "已解锁" if row.done else "未解锁 · %d / %d" % [int(row.progress), int(row.goal)]
		card.status.add_theme_color_override("font_color", UI.GREEN if row.done else UI.MUTED)
		card.bar.max_value = row.goal
		card.bar.value = row.goal if row.done else row.progress
		card.panel.add_theme_stylebox_override("panel", UI.ornament("eee4cc" if row.done else "e0d5be", "b39055" if row.done else "b6a17c", 10))
	_apply_filter()

func _build_card(row: Dictionary) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(panel)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	panel.add_child(line)
	var badge := Badge.new()
	badge.set_motion_enabled(motion_enabled)
	line.add_child(badge)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(column)
	var title := Label.new()
	title.text = row.name
	UI.Typography.apply(title, &"heading")
	column.add_child(title)
	var description := Label.new()
	description.text = row.desc
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(description, &"caption")
	column.add_child(description)
	var status := Label.new()
	UI.Typography.apply(status, &"caption")
	column.add_child(status)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 6
	bar.show_percentage = false
	column.add_child(bar)
	cards[str(row.id)] = {"panel": panel, "badge": badge, "status": status, "bar": bar}

func _apply_filter() -> void:
	for card in cards.values():
		card.panel.visible = filter.selected == 0 or (filter.selected == 2) == card.badge.unlocked

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for card in cards.values():
		card.badge.set_motion_enabled(enabled)
