extends VBoxContainer
## 成就册：按**阶段**分节展示，每节一个标题 + 一组卡片。
##
## 分节不是装饰：阶段内的成就按顺序刚好构成一条引导链（见 game_data.ACHIEVEMENT_STAGES），
## 玩家照着一节一节往下做，就不需要另外读说明书。每节标题右边给出这一段的完成度。
const UI = preload("res://scripts/views/ui_theme.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
var summary: Label
var overall: ProgressBar
var filter: OptionButton
var sections: VBoxContainer
var cards := {}
## 阶段 id → {"box": VBoxContainer, "grid": GridContainer, "count": Label, "ids": Array}
var stage_boxes := {}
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
	hint.text = "每一步成长，都值得铭记。解锁即发放奖励，成就本身不附加战力。"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(hint, &"caption")
	hint.add_theme_color_override("font_color", UI.MUTED)
	add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	sections = VBoxContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("separation", 14)
	scroll.add_child(sections)
	resized.connect(_apply_columns)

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
		var masked := bool(row.get("hidden", false)) and not bool(row.done)
		# 卡片是**建一次、改多次**的：名字和描述必须每次回写，
		# 否则一条秘闻在锁定状态下建出来的卡，解锁之后会永远停在「？？？」上。
		card.title.text = String(row.name)
		card.description.text = String(row.desc)
		card.badge.configure(id, bool(row.done), bool(row.get("hidden", false)))
		if bool(row.done) and not was_done:
			card.badge.celebrate()
		card.status.text = "尚未发现" if masked else ("已解锁" if row.done else "未解锁 · %d / %d" % [int(row.progress), int(row.goal)])
		card.status.add_theme_color_override("font_color", UI.GREEN if row.done else UI.MUTED)
		# 秘闻没解锁时不摆奖励和进度条：奖励文案等于把答案写在题面上。
		card.reward.visible = not masked
		card.bar.visible = not masked
		card.reward.text = ("奖励 · " + String(row.get("reward_text", ""))) if not String(row.get("reward_text", "")).is_empty() else "奖励 · 无"
		card.bar.max_value = row.goal
		card.bar.value = row.goal if row.done else row.progress
		card.panel.add_theme_stylebox_override("panel", UI.ornament("eee4cc" if row.done else "e0d5be", "b39055" if row.done else "b6a17c", 10))
	_update_stage_counts()
	_apply_filter()

## 每节标题右侧的完成度：这一阶段解锁了几条。
## 秘闻那一节只写「已发现 N」——把总数亮出来等于提前告诉玩家"还有 8 个彩蛋"，
## 少一点已知、多一点发现感，才对得起"隐藏"两个字。
func _update_stage_counts() -> void:
	for stage in stage_boxes.keys():
		var box: Dictionary = stage_boxes[stage]
		var done := 0
		for id in box.ids:
			if cards.has(id) and cards[id].badge.unlocked:
				done += 1
		box.count.text = ("已发现 %d" % done) if bool(box.get("secret", false)) else "%d / %d" % [done, box.ids.size()]

func _stage_box(stage: int) -> Dictionary:
	if stage_boxes.has(stage):
		return stage_boxes[stage]
	var info := Data.achievement_stage(stage)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	sections.add_child(box)
	var line := HBoxContainer.new()
	box.add_child(line)
	var title := Label.new()
	title.text = String(info.name)
	UI.Typography.apply(title, &"section")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var count := Label.new()
	UI.Typography.apply(count, &"caption")
	count.add_theme_color_override("font_color", UI.MUTED)
	line.add_child(count)
	var note := Label.new()
	note.text = String(info.get("note", ""))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(note, &"caption")
	note.add_theme_color_override("font_color", UI.MUTED)
	box.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	stage_boxes[stage] = {"box": box, "grid": grid, "count": count, "ids": [], "secret": false}
	_apply_columns()
	return stage_boxes[stage]

func _build_card(row: Dictionary) -> void:
	var stage := int(row.get("stage", 1))
	var box := _stage_box(stage)
	# 这一节里只要出现一条隐藏成就，整节的完成度就改成「已发现 N」。
	if bool(row.get("hidden", false)):
		box["secret"] = true
	box.ids.append(str(row.id))
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.grid.add_child(panel)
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
	var reward := Label.new()
	var reward_text := String(row.get("reward_text", ""))
	# 奖励写在进度条上面：玩家在"还没拿到"的时候就看得到解锁后会得到什么。
	reward.text = ("奖励 · " + reward_text) if not reward_text.is_empty() else "奖励 · 无"
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.Typography.apply(reward, &"caption")
	reward.add_theme_color_override("font_color", UI.GREEN if not reward_text.is_empty() else UI.MUTED)
	column.add_child(reward)
	var status := Label.new()
	UI.Typography.apply(status, &"caption")
	column.add_child(status)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 6
	bar.show_percentage = false
	column.add_child(bar)
	cards[str(row.id)] = {"panel": panel, "badge": badge, "status": status, "bar": bar,
		"reward": reward, "title": title, "description": description}

func _apply_filter() -> void:
	for card in cards.values():
		card.panel.visible = filter.selected == 0 or (filter.selected == 2) == card.badge.unlocked
	# 整段都被筛掉时把这一节（含标题）一起收起来，避免留下一排空标题。
	for stage in stage_boxes.keys():
		var box: Dictionary = stage_boxes[stage]
		var visible_cards := 0
		for id in box.ids:
			if cards.has(id) and cards[id].panel.visible:
				visible_cards += 1
		box.box.visible = visible_cards > 0

func _apply_columns() -> void:
	var columns := 1 if size.x < 620 else 2
	for stage in stage_boxes.keys():
		stage_boxes[stage].grid.columns = columns

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for card in cards.values():
		card.badge.set_motion_enabled(enabled)
