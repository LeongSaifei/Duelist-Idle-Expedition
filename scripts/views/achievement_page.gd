extends VBoxContainer
## One dense, responsive collection. Stages are filters rather than empty rows.
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
const Card = preload("res://scripts/views/achievement_card.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CATEGORY_ICONS := {
 0:preload("res://assets/ui/icons/frames/achievement_categories/achievement_all.png"),
 1:preload("res://assets/ui/icons/frames/achievement_categories/achievement_camp.png"),
 2:preload("res://assets/ui/icons/frames/achievement_categories/achievement_training.png"),
 3:preload("res://assets/ui/icons/frames/achievement_categories/achievement_journey.png"),
 4:preload("res://assets/ui/icons/frames/achievement_categories/achievement_secret.png")}
signal claim_requested(id: String)

var summary: Label
var overall: ProgressBar
var scroll: ScrollContainer
var sections: GridContainer
var empty: Label
var tabs: HFlowContainer
var cards := {}
var stage_boxes := {}
var latest := {}
var motion_enabled := true
var selected_stage := 0

func _ready() -> void:
	add_theme_constant_override("separation",8)
	var header := HBoxContainer.new()
	header.name="AchievementHeader"
	header.add_theme_constant_override("separation",12)
	add_child(header)
	var progress:=HBoxContainer.new()
	progress.name="PublicProgress";progress.add_theme_constant_override("separation",10)
	progress.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(progress)
	overall = ProgressBar.new()
	overall.custom_minimum_size = Vector2(132,8)
	overall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overall.show_percentage = false
	overall.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var track:=StyleBoxFlat.new();track.bg_color=Color("d8cdb7");track.set_corner_radius_all(2)
	var fill:=StyleBoxFlat.new();fill.bg_color=Color("9c553e");fill.set_corner_radius_all(2)
	overall.add_theme_stylebox_override("background",track);overall.add_theme_stylebox_override("fill",fill)
	progress.add_child(overall)
	summary = Label.new()
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.Typography.apply(summary,&"body")
	summary.tooltip_text = "公开成就完成度；秘闻单独记录。达成后可在卡片上领取奖励。"
	progress.add_child(summary)
	var spacer:=Control.new();spacer.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	tabs = HFlowContainer.new();tabs.name="CategoryTabs"
	tabs.add_theme_constant_override("h_separation",8)
	tabs.add_theme_constant_override("v_separation",4)
	tabs.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	header.add_child(tabs)
	_add_stage(0,"全部","")
	for stage in Data.ACHIEVEMENT_STAGES:
		_add_stage(int(stage.id),str(stage.name),str(stage.note))
	tabs.custom_minimum_size.x = 8*maxi(0,tabs.get_child_count()-1)
	for button in tabs.get_children():tabs.custom_minimum_size.x+=button.get_combined_minimum_size().x
	scroll = OverlayScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Allow the viewport to shrink below the previous grid minimum, then reflow.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side,8)
	scroll.add_child(margin)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(content)
	sections = GridContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("h_separation",12)
	sections.add_theme_constant_override("v_separation",12)
	content.add_child(sections)
	empty = Label.new()
	empty.text = "暂无符合条件的成就"
	empty.hide()
	content.add_child(empty)
	scroll.resized.connect(_apply_columns)
	resized.connect(_apply_columns)

func _category_style(active: bool,hover: bool=false) -> StyleBoxFlat:
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("96503d") if active else Color("e4d8c0") if hover else Color("f0e7d5")
	style.border_color=Color("d6b46e") if active else Color("c0ad86")
	style.set_border_width_all(1);style.border_width_bottom=3 if active else 1
	style.set_corner_radius_all(3)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:style.set_content_margin(side,5)
	return style

func _add_stage(id: int, caption: String, note: String) -> void:
	var button := Button.new()
	button.theme_type_variation = "UtilityButton"
	button.toggle_mode = true
	button.name="Category%d"%id
	button.clip_text=true
	button.custom_minimum_size = Vector2(40,40)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon=CATEGORY_ICONS[id];button.expand_icon=true
	button.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_constant_override("icon_max_width",26)
	for state in ["normal","hover","pressed","hover_pressed"]:
		button.add_theme_stylebox_override(state,_category_style(state in ["pressed","hover_pressed"],state in ["hover","hover_pressed"]))
	var focus:=StyleBoxFlat.new();focus.bg_color=Color.TRANSPARENT
	focus.border_color=Color("b28b4d");focus.set_border_width_all(2);focus.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus",focus)
	var title := caption.get_slice("·",1).strip_edges() if caption.contains("·") else caption
	button.tooltip_text = "全部成就" if id==0 else title+"\n"+note
	button.set_pressed_no_signal(id==0)
	button.pressed.connect(func(): select_stage(id))
	tabs.add_child(button)
	stage_boxes[id] = {"button":button,"caption":title,"note":note,"ids":[],"secret":id==4}

func select_stage(id: int) -> void:
	selected_stage = id
	for stage in stage_boxes:
		stage_boxes[stage].button.set_pressed_no_signal(stage==id)
	_apply_filter(true)

func show_pending_reward() -> void:
	for row in latest.get("rows", []):
		if row.get("pending", false):
			select_stage(0)
			scroll.ensure_control_visible.call_deferred(cards[row.id].panel)
			return

func render(data: Dictionary) -> void:
	if data == latest:
		return
	var initial:=latest.is_empty()
	latest = data.duplicate(true)
	summary.text = "%d/%d" % [int(data.get("unlocked",0)),int(data.get("total",0))]
	overall.max_value = maxi(1,int(data.get("total",0)))
	overall.value = int(data.get("unlocked",0))
	for row in data.get("rows",[]):
		var id := str(row.id)
		if not cards.has(id):
			_build_card(row)
		var card: Dictionary = cards[id]
		var was_done: bool = card.badge.unlocked
		var masked := bool(row.get("hidden",false)) and not bool(row.done)
		card.title.text = str(row.name)
		card.description.text = str(row.desc)
		card.badge.configure(id,bool(row.done),bool(row.get("hidden",false)))
		if bool(row.done) and not was_done and not initial:
			card.badge.celebrate()
		var pending := bool(row.get("pending", false))
		var reason := str(row.get("claim_reason", ""))
		card.claim.visible = pending
		card.claim.disabled = not reason.is_empty()
		card.claim.text = "秘银已满" if card.claim.disabled else "领取"
		card.claim.tooltip_text = reason if card.claim.disabled else "领取%s的奖励" % row.name
		card.status.visible = not pending
		if pending:
			card.status.text = "待领取"
		elif row.get("claimed", false):
			card.status.text = "已领取"
		elif masked:
			card.status.text = "尚未发现"
		elif row.done:
			card.status.text = "已达成"
		else:
			card.status.text = "%d / %d" % [int(row.progress), int(row.goal)]
		var status_font: Font = card.status.get_theme_font("font")
		card.status.custom_minimum_size.x = maxf(48,ceilf(status_font.get_string_size(card.status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,card.status.get_theme_font_size("font_size")).x)+2)
		card.status.add_theme_color_override("font_color",UI.GREEN if row.done else UI.MUTED)
		card.reward.visible = not masked
		card.bar.visible = not masked
		card.reward.set_value(str(row.get("reward_text","")))
		card.bar.max_value = row.goal
		card.bar.value = row.goal if row.done else row.progress
		card.fill.bg_color = Color("9eac95" if row.done else "b69b6c")
		card.panel.set_earned(bool(row.done))
		card.panel.tooltip_text = str(row.name)+"\n"+str(row.desc)+("\n奖励 · "+card.reward.source_text if not masked and not card.reward.source_text.is_empty() else "")+"\n"+card.status.text
	_update_stage_counts()
	_apply_filter()
	_apply_columns()

func _update_stage_counts() -> void:
	for stage in stage_boxes:
		if stage==0:
			continue
		var box: Dictionary = stage_boxes[stage]
		var done := 0
		for id in box.ids:
			if cards[id].badge.unlocked:
				done += 1
		box.button.tooltip_text = box.caption+(" · 已发现 %d" % done if box.secret else " · 已达成 %d/%d" % [done,box.ids.size()])+"\n"+box.note

func _label(text: String, role: StringName) -> Label:
	var label := Label.new()
	label.text = text
	UI.Typography.apply(label,role)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _build_card(row: Dictionary) -> void:
	var stage := int(row.get("stage",1))
	stage_boxes[stage].ids.append(str(row.id))
	if bool(row.get("hidden",false)):
		stage_boxes[stage].secret = true
	var panel := Card.new()
	sections.add_child(panel)
	panel.set_motion_enabled(motion_enabled)
	var badge := Badge.new()
	badge.display_size = 48.0
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.set_motion_enabled(motion_enabled)
	panel.body.add_child(badge)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",3)
	panel.body.add_child(column)
	var title := _label(str(row.name),&"section")
	column.add_child(title)
	var description := _label(str(row.desc),&"caption")
	description.add_theme_color_override("font_color",UI.MUTED)
	column.add_child(description)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(footer)
	var reward := preload("res://scripts/views/resource_text.gd").new()
	reward.custom_minimum_size.x=30
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward.add_theme_color_override("default_color",UI.GREEN)
	footer.add_child(reward)
	var status := _label("",&"caption")
	status.custom_minimum_size.x = 55
	footer.add_child(status)
	var claim := Button.new()
	claim.name = "ClaimReward"
	claim.theme_type_variation = "PrimaryButton"
	UI.Typography.apply(claim, &"caption")
	var colors := {"normal":"914b3c", "hover":"a95742", "pressed":"783e32", "hover_pressed":"783e32", "disabled":"dfd9ca"}
	for state in colors:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(colors[state])
		style.set_corner_radius_all(3)
		style.content_margin_left = 6
		style.content_margin_right = 6
		claim.add_theme_stylebox_override(state, style)
	claim.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	claim.pressed.connect(claim_requested.emit.bind(str(row.id)))
	footer.add_child(claim)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 3
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("d8d4c8")
	var fill := StyleBoxFlat.new()
	bar.add_theme_stylebox_override("background",track)
	bar.add_theme_stylebox_override("fill",fill)
	column.add_child(bar)
	cards[str(row.id)] = {"panel":panel,"badge":badge,"status":status,"claim":claim,"bar":bar,"reward":reward,"title":title,"description":description,"fill":fill,"stage":stage}

func _apply_filter(reset_scroll := false) -> void:
	var found := false
	for card in cards.values():
		card.panel.visible = selected_stage==0 or card.stage==selected_stage
		found = found or card.panel.visible
	empty.visible = not found
	if reset_scroll:
		scroll.scroll_vertical = 0

func _apply_columns() -> void:
	if sections != null:
		var available := scroll.size.x - 16
		sections.columns = clampi(floori((available+12)/232.0),1,5)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for card in cards.values():
		card.badge.set_motion_enabled(enabled)
		card.panel.set_motion_enabled(enabled)
