extends "res://scripts/views/character_browser.gd"
## Interactive roster specialization. Shared components own presentation;
## GameView/GameController own recruitment, growth, equipment and party commands.

var compact_search_row: HBoxContainer
var upper_display: HBoxContainer
var info_rail: VBoxContainer
var compact_info: Label
var sizing_info := false
var animation_menu: PopupMenu
var stat_rows: Array[HBoxContainer] = []
signal deployed_selected(id: String)
signal deployment_requested(id: String, deployed: bool)
@onready var lineup: VBoxContainer = $Index/Content/Header/PartyLineup

func _ready() -> void:
	super._ready()
	index_view.roster_drag_enabled = true
	_build_display()
	lineup.reparent(portrait_view.get_node("Content"))
	portrait_view.get_node("Content").move_child(lineup, portrait_view.stage.get_index() + 1)
	lineup.deployment_requested.connect(func(id, deployed): deployment_requested.emit(id, deployed))
	index_view.recall_requested.connect(func(id): deployment_requested.emit(id, false))
	_style_journal()
	filter = $Index/Content/Filters/Filter
	filter.fit_to_longest_item = false
	filter.clip_text = true
	compact_search_row = HBoxContainer.new()
	compact_search_row.name = "CompactSearch"
	compact_search_row.add_theme_constant_override("separation",4)
	index_view.get_node("Content").add_child(compact_search_row)
	index_view.get_node("Content").move_child(compact_search_row,2)
	compact_search_row.hide()
	lineup.character_selected.connect(func(id): deployed_selected.emit(id))

func adapt_layout() -> void:
	super.adapt_layout()
	if is_node_ready():
		var compact := size.y < 340
		if compact_search_row != null:
			var filters: Control = index_view.get_node("Content/Filters")
			compact_search_row.visible = compact
			filters.visible = not compact
			if compact and search.get_parent() != compact_search_row:
				search.reparent(compact_search_row)
				filter.reparent(compact_search_row)
				search.custom_minimum_size.x = 70
				search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				filter.custom_minimum_size.x = 64
			elif not compact and search.get_parent() == compact_search_row:
				search.reparent(index_view.get_node("Content"))
				index_view.get_node("Content").move_child(search,2)
				filter.reparent(filters)
				search.custom_minimum_size.x = 0
				filter.custom_minimum_size.x = 0
		portrait_view.get_node("Content/ActionRow").hide()
		portrait_view.navigation.hide()
		portrait_view.animation_info.hide()
		portrait_view.subtitle.visible = not compact
		portrait_view.badge.show()
		portrait_view.title.theme_type_variation = "CaptionLabel" if compact else "SectionLabel"
		info_rail.custom_minimum_size.x = 52 if compact else 78
		compact_info.visible = compact
		_sync_compact_info()
		lineup.summary.text = "上阵  %d / %d" % [lineup.members.size(),lineup.capacity]
		lineup.summary.tooltip_text = "拖入角色卡上阵，拖回名录撤下；立即生效。"
		lineup.set_card_height(60 if compact else 104)
		lineup.slots.visible = true
		for row in stat_rows:
			row.get_node("Caption").visible = journal_view.size.x >= 300

func _style_journal() -> void:
	var content := journal_view.content
	content.add_theme_constant_override("separation", 9)
	var attributes := GridContainer.new()
	attributes.name = "Attributes"
	attributes.columns = 2
	attributes.add_theme_constant_override("h_separation", 6)
	attributes.add_theme_constant_override("v_separation", 6)
	content.add_child(attributes)
	content.move_child(attributes, 2)
	for name in ["HpRow", "AtkRow", "DefRow", "IntervalRow"]:
		var row: HBoxContainer = content.get_node(name)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", preload("res://scripts/views/ui_theme.gd").ornament("ebe6d7", "d4cbb6", 6))
		attributes.add_child(panel)
		row.reparent(panel)
		stat_rows.append(row)
		row.tooltip_text = row.get_node("Caption").text
		row.get_node("Caption").text = "间隔" if name == "IntervalRow" else row.get_node("Caption").text
		row.custom_minimum_size.y = 28
		row.add_theme_constant_override("separation", 4)
		row.get_node("Caption").theme_type_variation = "CaptionLabel"
		row.get_node("Value").theme_type_variation = "SectionLabel"
	for name in ["Skill", "Training/Preview", "Training/Reason", "Equipment/Preview", "Equipment/Reason"]:
		var text: Label = content.get_node(name)
		text.theme_type_variation = "CaptionLabel"
		text.add_theme_constant_override("line_spacing", 4)
	for name in ["Seal", "SkillHeading", "Training/Title", "Equipment/Title"]:
		content.get_node(name).theme_type_variation = "SectionLabel"
	portrait_view.size_flags_stretch_ratio = 1.45
	journal_view.size_flags_stretch_ratio = 1.0

func _build_display() -> void:
	var content := portrait_view.get_node("Content")
	upper_display = HBoxContainer.new()
	upper_display.name = "CharacterDisplay"
	upper_display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper_display.add_theme_constant_override("separation",8)
	content.add_child(upper_display)
	content.move_child(upper_display,0)
	info_rail = VBoxContainer.new()
	info_rail.name = "CharacterInformation"
	info_rail.custom_minimum_size.x = 78
	info_rail.add_theme_constant_override("separation",8)
	upper_display.add_child(info_rail)
	for label in [portrait_view.title,portrait_view.subtitle,portrait_view.badge]:
		label.reparent(info_rail)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	compact_info = Label.new()
	compact_info.theme_type_variation = "CaptionLabel"
	compact_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_rail.add_child(compact_info)
	for label in [portrait_view.title,portrait_view.subtitle,portrait_view.badge]:
		label.minimum_size_changed.connect(_sync_compact_info)
	portrait_view.stage.reparent(upper_display)
	portrait_view.stage.ground_ratio = 0.86
	portrait_view.stage.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	portrait_view.preview.ground_ratio = 0.86
	portrait_view.preview.scale_step = 0.25
	portrait_view.preview.focus_idle_camera = true
	var actor_light := ShaderMaterial.new()
	actor_light.shader = preload("res://assets/ui/shaders/portrait_actor_light.gdshader")
	portrait_view.preview.actor.material = actor_light
	portrait_view.stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_view.stage.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait_view.stage.focus_mode = Control.FOCUS_ALL
	portrait_view.stage.tooltip_text = "右键切换动作或暂停动画"
	portrait_view.get_node("Content/ActionRow").hide()
	portrait_view.navigation.hide()
	animation_menu = PopupMenu.new()
	animation_menu.name = "AnimationMenu"
	portrait_view.stage.add_child(animation_menu)
	portrait_view.stage.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			open_animation_menu())
	animation_menu.id_pressed.connect(_animation_menu_selected)

func _sync_compact_info() -> void:
	if compact_info == null or sizing_info:
		return
	sizing_info = true
	var lines := portrait_view.subtitle.text.split("\n",false)
	compact_info.text = lines[0]+"\n"+lines[-1] if lines.size()>1 else portrait_view.subtitle.text
	# Wrapped labels need an explicit line height inside the narrow information rail.
	for label in [portrait_view.title,portrait_view.subtitle,portrait_view.badge,compact_info]:
		var font: Font = label.get_theme_font("font")
		var font_size: int = label.get_theme_font_size("font_size")
		var rows := 0
		for line in label.text.split("\n"):
			rows += maxi(1,ceili(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x / maxf(info_rail.custom_minimum_size.x,1)))
		label.custom_minimum_size.y = ceilf(font.get_height(font_size)*rows + label.get_theme_constant("line_spacing")*maxi(rows-1,0))+2
	sizing_info = false

func open_animation_menu() -> void:
	animation_menu.clear()
	for index in portrait_view.action_picker.item_count:
		animation_menu.add_item(portrait_view.action_picker.get_item_text(index),index)
	animation_menu.add_separator()
	animation_menu.add_item("继续播放" if portrait_view.paused else "暂停播放",10000)
	animation_menu.position = Vector2i(get_global_mouse_position())
	animation_menu.popup()

func _animation_menu_selected(id: int) -> void:
	if id == 10000:
		portrait_view.paused = not portrait_view.paused
		portrait_view.sync_motion()
	elif id >= 0 and id < portrait_view.action_picker.item_count:
		portrait_view.action_picker.select(id)
		portrait_view.play_selected()

func set_motion_enabled(enabled: bool) -> void:
	super.set_motion_enabled(enabled)
	if is_instance_valid(lineup):
		lineup.set_motion_enabled(enabled)
