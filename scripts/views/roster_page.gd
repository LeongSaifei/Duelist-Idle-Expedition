extends "res://scripts/views/character_browser.gd"
## Interactive roster specialization. Shared components own presentation;
## GameView/GameController own recruitment, growth, equipment and party commands.

var compact_search_row: HBoxContainer
var upper_display: VBoxContainer
var info_rail: VBoxContainer
var level_badge := preload("res://scripts/views/level_badge.gd").new()
var sizing_info := false
var stat_rows: Array[HBoxContainer] = []
var journal_tabs: TabBar
var growth_scroll: ScrollContainer
var equipment_scroll: ScrollContainer
var training_footer: VBoxContainer
var equipment_footer: VBoxContainer
var growth_readout: Label
var equipment_readout: Label
var training_cost: ResourceText
var equipment_cost: ResourceText
var material_source: Button
var feedback_label: Label
var feedback_timer: Timer
var feedback_sound: AudioStreamPlayer
var feedback_tween: Tween
var compact_stack: VBoxContainer
var identity_header: HBoxContainer
var growth_stats: GridContainer
var equipment_stats: GridContainer
const ResourceText=preload("res://scripts/views/resource_text.gd")
var balance: ResourceText
var growth_data: Dictionary={}
var gold_stock:=0
const UI=preload("res://scripts/views/ui_theme.gd")
const Data=preload("res://scripts/models/game_data.gd")
signal material_source_requested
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
	journal_view.resized.connect(_fit_dossier)
	_build_growth_tabs()
	character_presented.connect(_reset_dossier_scroll)
	filter = $Index/Content/Filters/Filter
	compact_search_row = HBoxContainer.new()
	compact_search_row.name = "SearchRow"
	compact_search_row.add_theme_constant_override("separation",6)
	index_view.get_node("Content").add_child(compact_search_row)
	index_view.get_node("Content").move_child(compact_search_row,2)
	search.reparent(compact_search_row)
	filter.reparent(compact_search_row)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size.x = 40
	search.placeholder_text = "搜索名称 / 类别"
	index_view.get_node("Content/Filters").hide()
	lineup.get_node("Header/Hint").hide()
	lineup.summary.add_theme_color_override("font_color", UI.INK)
	var reset: Button = $EmptySelection/Message/Reset
	reset.text = "清除搜索"
	$EmptySelection/Message/Hint.text = "试试其他名称，或切换名录范围。"
	compact_stack = VBoxContainer.new()
	compact_stack.name = "CompactMembers"
	compact_stack.add_theme_constant_override("separation",6)
	add_child(compact_stack)
	compact_stack.hide()
	_build_feedback()
	lineup.character_selected.connect(func(id): deployed_selected.emit(id))

func adapt_layout() -> void:
	# Capture focus before hiding either parent; hiding it already releases focus.
	var focused_filter: Control
	if is_instance_valid(search) and search.has_focus(): focused_filter = search
	elif is_instance_valid(filter) and filter.has_focus(): focused_filter = filter
	super.adapt_layout()
	if is_node_ready():
		var compact := size.y < 340
		_set_compact_composition(compact)
		index_view.compact_list = compact
		index_view.adapt(size.x < 900)
		index_view._resize_cards()
		search.placeholder_text = "搜索" if compact else "搜索名称 / 类别"
		search.tooltip_text = "搜索正式名称、类别或英文 ID"
		portrait_view.get_node("Content/ActionRow").hide()
		portrait_view.navigation.hide()
		portrait_view.animation_info.hide()
		portrait_view.subtitle.visible = not compact
		portrait_view.badge.show()
		portrait_view.title.theme_type_variation = "SectionLabel"
		info_rail.custom_minimum_size.x = 0
		_sync_identity()
		lineup.summary.text = "上阵  %d / %d" % [lineup.members.size(),lineup.capacity]
		_sync_lineup_hint()
		lineup.set_card_height(48 if compact else 84)
		lineup.slots.visible = true
		for row in stat_rows:row.get_node("Caption").show()
		journal_view.content.get_node("Seal").visible=not compact
		_fit_dossier()
		portrait_view.preview.max_display_size=Vector2(240,260) if not compact else Vector2(128,100)
		portrait_view.preview.arrange()
		journal_view.get_node("Body").add_theme_constant_override("separation",4 if compact else 8)
		if journal_tabs!=null:
			for state in ["tab_selected","tab_unselected","tab_hovered","tab_disabled"]:
				var tab_style: StyleBoxFlat=journal_tabs.get_theme_stylebox(state)
				tab_style.content_margin_top=3 if compact else 6
				tab_style.content_margin_bottom=3 if compact else 6
			_show_growth_tab(journal_tabs.current_tab)
		if is_instance_valid(focused_filter) and not focused_filter.has_focus():
			focused_filter.grab_focus.call_deferred()

func _set_compact_composition(compact: bool) -> void:
	if compact_stack==null:return
	if compact:
		compact_stack.show()
		move_child(compact_stack,0)
		if index_view.get_parent()!=compact_stack:index_view.reparent(compact_stack)
		index_view.size_flags_vertical=Control.SIZE_EXPAND_FILL
		if lineup.get_parent()!=compact_stack:lineup.reparent(compact_stack)
		if identity_header.get_parent()!=journal_view.get_node("Body"):
			identity_header.reparent(journal_view.get_node("Body"))
			journal_view.get_node("Body").move_child(identity_header,0)
		portrait_view.hide()
	else:
		if index_view.get_parent()!=self:
			index_view.reparent(self)
			move_child(index_view,0)
		if lineup.get_parent()!=portrait_view.get_node("Content"):
			lineup.reparent(portrait_view.get_node("Content"))
			portrait_view.get_node("Content").move_child(lineup,1)
		if identity_header.get_parent()!=upper_display:
			identity_header.reparent(upper_display)
			upper_display.move_child(identity_header,0)
		compact_stack.hide()
		portrait_view.show()

func set_has_results(value: bool) -> void:
	super.set_has_results(value)
	if is_instance_valid(lineup):lineup.visible=value

func _style_journal() -> void:
	var content := journal_view.content
	content.add_theme_constant_override("separation", 6)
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
		row.tooltip_text = "护甲成长在战斗中折算为有效生命，不是直接减去同等伤害。" if name=="DefRow" else row.get_node("Caption").text
		panel.tooltip_text = row.tooltip_text
		row.get_node("Caption").text = "间隔" if name == "IntervalRow" else row.get_node("Caption").text
		row.custom_minimum_size.y = 28
		row.add_theme_constant_override("separation", 4)
		row.get_node("Caption").theme_type_variation = "CaptionLabel"
		row.get_node("Value").theme_type_variation = "SectionLabel"
	for name in ["Training/Preview", "Training/Reason", "Equipment/Preview", "Equipment/Reason"]:
		var text = content.get_node(name)
		text.theme_type_variation = "CaptionLabel"
		text.add_theme_constant_override("line_spacing", 4)
	for name in ["Seal", "SkillHeading", "Training/Title", "Equipment/Title"]:
		content.get_node(name).theme_type_variation = "SectionLabel"
	journal_view.scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	journal_view.scroll.follow_focus=true
	journal_view.content.get_node("Skill").max_lines_visible=0
	portrait_view.size_flags_stretch_ratio = 1.0
	journal_view.size_flags_stretch_ratio = 1.35

func _fit_dossier() -> void:
	if journal_view.content.has_node("Attributes"):
		journal_view.content.get_node("Attributes").columns=1 if journal_view.size.x<270 else 2

func _build_growth_tabs() -> void:
	var body:=journal_view.get_node("Body")
	journal_tabs=TabBar.new();journal_tabs.name="DossierTabs"
	for caption in ["概览","成长","兵装"]:journal_tabs.add_tab(caption)
	journal_tabs.tab_alignment=TabBar.ALIGNMENT_CENTER
	for key in ["font_selected_color","font_hovered_color"]:journal_tabs.add_theme_color_override(key,Color("493e31"))
	journal_tabs.add_theme_color_override("font_unselected_color",Color("776e5d"))
	journal_tabs.add_theme_color_override("font_disabled_color",Color("a39a88"))
	for key in ["tab_selected","tab_unselected","tab_hovered","tab_disabled"]:
		var style:=StyleBoxFlat.new();style.bg_color=Color("eee6d5") if key=="tab_selected" else Color.TRANSPARENT
		style.border_width_bottom=2 if key=="tab_selected" else 0;style.border_color=Color("934e3c")
		style.content_margin_left=12;style.content_margin_right=12;style.content_margin_top=6;style.content_margin_bottom=6
		journal_tabs.add_theme_stylebox_override(key,style)
	body.add_child(journal_tabs);body.move_child(journal_tabs,0)
	var pages: Array[ScrollContainer]=[]
	for caption in ["GrowthDetails","EquipmentDetails"]:
		var page:=ScrollContainer.new();page.name=caption;page.size_flags_vertical=Control.SIZE_EXPAND_FILL
		page.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		var text:=Label.new();text.theme_type_variation="BodyLabel";text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		text.size_flags_horizontal=Control.SIZE_EXPAND_FILL;text.add_theme_constant_override("line_spacing",4)
		var column:=VBoxContainer.new();column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",12);page.add_child(column);column.add_child(text)
		var grid:=GridContainer.new();grid.columns=3;grid.add_theme_constant_override("v_separation",12)
		grid.add_theme_constant_override("h_separation",12);column.add_child(grid)
		for i in range(15):
			var label:=Label.new();label.theme_type_variation="CaptionLabel" if i<3 else "BodyLabel"
			label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if i%3>0:label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			if i>2 and i%3==2:label.add_theme_color_override("font_color",Color("526448"))
			grid.add_child(label)
		var context:=Label.new();context.name="Context";context.theme_type_variation="CaptionLabel"
		context.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;context.add_theme_color_override("font_color",preload("res://scripts/views/ui_theme.gd").MUTED)
		column.add_child(context)
		context.tooltip_text="详细战技见概览；强化使用当前成员对应的职业物资。"
		context.mouse_filter=Control.MOUSE_FILTER_PASS
		body.add_child(page);body.move_child(page,journal_view.scroll.get_index()+pages.size()+1)
		pages.append(page)
	growth_scroll=pages[0];equipment_scroll=pages[1]
	growth_readout=growth_scroll.get_child(0).get_child(0);equipment_readout=equipment_scroll.get_child(0).get_child(0)
	growth_stats=growth_scroll.get_child(0).get_child(1);equipment_stats=equipment_scroll.get_child(0).get_child(1)
	var equipment_heading:=HBoxContainer.new()
	equipment_heading.add_theme_constant_override("separation",6)
	equipment_scroll.get_child(0).add_child(equipment_heading)
	equipment_scroll.get_child(0).move_child(equipment_heading,0)
	var equipment_icon:=TextureRect.new()
	equipment_icon.texture=UI.icon("armor");equipment_icon.custom_minimum_size=Vector2(18,18)
	equipment_icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;equipment_icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	equipment_icon.size_flags_vertical=Control.SIZE_SHRINK_CENTER;equipment_icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	equipment_heading.add_child(equipment_icon);equipment_readout.reparent(equipment_heading)
	var divider:=HSeparator.new();journal_view.actions.add_child(divider)
	balance=ResourceText.new();balance.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	journal_view.actions.add_child(balance)
	training_footer=VBoxContainer.new();equipment_footer=VBoxContainer.new()
	journal_view.actions.add_child(training_footer);journal_view.actions.add_child(equipment_footer)
	var training:=journal_view.content.get_node("Training")
	var equipment:=journal_view.content.get_node("Equipment")
	training.reparent(training_footer);equipment.reparent(equipment_footer)
	training_cost = training.get_node("Preview")
	equipment_cost = equipment.get_node("Preview")
	material_source = Button.new()
	material_source.name = "MaterialSource"
	material_source.theme_type_variation = "CaptionQuietButton"
	material_source.alignment = HORIZONTAL_ALIGNMENT_LEFT
	material_source.pressed.connect(func(): material_source_requested.emit())
	equipment_scroll.get_child(0).add_child(material_source)
	material_source.hide()
	for group in [training,equipment]:
		group.get_node("Rule").hide()
		group.get_node("Action").custom_minimum_size.y=32
		group.get_node("Preview").max_lines_visible=0
		group.get_node("Reason").max_lines_visible=0
	journal_view.actions.show()
	journal_tabs.tab_changed.connect(_show_growth_tab)
	_show_growth_tab(0)

func _reset_dossier_scroll() -> void:
	for page in [journal_scroll, growth_scroll, equipment_scroll]:
		page.scroll_vertical = 0

func present_growth(data: Dictionary,gold: int) -> void:
	if journal_tabs==null:return
	var previous := growth_data
	growth_data=data
	gold_stock=gold
	var owned:=bool(data.get("owned",false))
	journal_tabs.set_tab_disabled(1,not owned)
	journal_tabs.set_tab_disabled(2,not owned)
	if not owned and journal_tabs.current_tab!=0:journal_tabs.current_tab=0
	var amounts: Dictionary={"gold":gold}
	if owned:amounts[str(data.get("material","wood"))]=int(data.get("material_have",0))
	balance.set_amounts(amounts)
	if data.is_empty():
		growth_readout.text="该角色尚未接入养成。";equipment_readout.text="加入旅团后可管理兵装。"
	else:
		var level:=int(data.get("member",{}).get("level",1))
		growth_readout.text="等级 %d → %d"%[level,level+1] if owned and not data.get("level_at_limit",false) else "%d 级 · 已达修习上限"%level if owned else "招募后开放修习"
		equipment_readout.text="%s兵装 · +%d"%[str(data.get("hero",{}).get("job","职业")),int(data.get("member",{}).get("gear",0))]
	if growth_scroll.get_child(0).has_node("Context"):
		growth_scroll.get_child(0).get_node("Context").text="修习上限 %d 级"%int(data.get("level_cap",1))
		equipment_scroll.get_child(0).get_node("Context").text="使用%s · 强化与成员绑定"%str(ResourceText.NAMES.get(str(data.get("material","wood")),"木材"))
	_present_stat_grid(growth_stats,data,"level_growth");_present_stat_grid(equipment_stats,data,"gear_growth")
	_show_growth_tab(journal_tabs.current_tab)
	_sync_lineup_hint()
	_present_growth_feedback(previous,data)

func _sync_lineup_hint() -> void:
	lineup.summary.tooltip_text="拖入角色卡上阵，拖回名录撤下；立即生效。"
	if lineup.capacity>0 and lineup.members.size()>=lineup.capacity:
		lineup.summary.tooltip_text+="\n当前最多派出 %d 人，撤下一名后可调整。"%lineup.capacity
	else:
		var offer: Dictionary=growth_data.get("actions",{}).get("party",{})
		if not offer.get("ok",true):lineup.summary.tooltip_text+="\n"+str(offer.get("reason",""))

func _present_stat_grid(grid: GridContainer,data: Dictionary,delta_key: String) -> void:
	var stats: Dictionary=data.get("stats",{})
	var next_member: Dictionary=data.get("display_member",{}).duplicate(true)
	var capped:=bool(data.get("level_at_limit" if delta_key=="level_growth" else "gear_at_limit",false))
	var next_stats:=stats
	if not next_member.is_empty() and not capped:
		var field: String="level" if delta_key=="level_growth" else "gear"
		next_member[field]=int(next_member.get(field,0))+1
		next_stats=Data.stats(next_member)
	var values: Array = ["属性", "当前", "强化后" if delta_key=="gear_growth" else "升级后"]
	var changes: Array[bool] = []
	for stat in [["hp","生命"],["atk","攻击"],["def","防御"],["interval","间隔"]]:
		var key: String = stat[0]
		var current := float(stats.get(key,0))
		var after := float(next_stats.get(key,0))
		var gain := snappedf(after-current,0.01)
		var timed := key=="interval"
		var before_text := "%.2f 秒"%current if timed else str(int(current))
		var after_text := "%.2f"%after if timed else str(int(after))
		var changed := not is_zero_approx(gain)
		var delta_text := (("快%.2f"%absf(gain) if gain<0 else "慢%.2f"%gain) if timed else "%+d"%int(gain)) if changed else "不变"
		values.append_array([stat[1],before_text if not data.is_empty() else "—",(after_text+"  "+delta_text) if not data.is_empty() and not capped else "—"])
		changes.append(changed and not capped)
	for i in values.size():grid.get_child(i).text=values[i]
	for row in range(1,5):
		var label: Label=grid.get_child(row*3+2)
		label.add_theme_color_override("font_color",UI.GREEN if changes[row-1] else UI.MUTED)
		label.tooltip_text="本次不改变该属性" if not changes[row-1] else "强化后攻击间隔更短，出手更快" if row==4 else "操作后的实际属性与本次增量"
		label.mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(9).mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(12).mouse_filter=Control.MOUSE_FILTER_PASS
	grid.get_child(9).tooltip_text="护甲成长在战斗中折算为有效生命，不是直接减去同等伤害。"
	grid.get_child(12).tooltip_text="攻击间隔以秒计，越短出手越快。"

func _show_growth_tab(index: int) -> void:
	journal_view.scroll.visible=index==0
	growth_scroll.visible=index==1;equipment_scroll.visible=index==2
	training_footer.visible=index!=2
	equipment_footer.visible=index==2 and bool(growth_data.get("owned",false))
	var compact:=size.y<340
	var training_parent: Node = growth_scroll.get_child(0) if index==1 else training_footer.get_child(0)
	if training_cost.get_parent()!=training_parent:training_cost.reparent(training_parent)
	if training_parent==training_footer.get_child(0):training_parent.move_child(training_cost,1)
	if equipment_cost.get_parent()!=equipment_scroll.get_child(0):equipment_cost.reparent(equipment_scroll.get_child(0))
	equipment_scroll.get_child(0).move_child(material_source,equipment_scroll.get_child(0).get_child_count()-1)
	for page in [growth_scroll,equipment_scroll]:
		var column: VBoxContainer=page.get_child(0)
		column.get_child(0).visible=not compact
		if column.has_node("Context"):column.get_node("Context").visible=not compact
		column.add_theme_constant_override("separation",0 if compact else 18)
		var grid: GridContainer=growth_stats if page==growth_scroll else equipment_stats
		grid.add_theme_constant_override("v_separation",1 if compact else 12)
		for cell_index in grid.get_child_count():
			UI.Typography.apply(grid.get_child(cell_index),&"caption" if compact or cell_index<3 else &"body")
	growth_stats.get_child(0).text="%d 级"%int(growth_data.get("member",{}).get("level",1)) if compact and not growth_data.is_empty() else "属性"
	equipment_stats.get_child(0).text="兵装 +%d"%int(growth_data.get("member",{}).get("gear",0)) if compact and not growth_data.is_empty() else "属性"
	balance.hide()
	for footer in [training_footer,equipment_footer]:
		var group: VBoxContainer=footer.get_child(0)
		group.get_node("Title").hide()
		for key in ["Reason"]:
			var label=group.get_node(key)
			if key=="Reason":
				label.max_lines_visible=0
				label.visible=not label.text.is_empty()
	training_cost.show()
	_refresh_action_costs()

func _refresh_action_costs() -> void:
	var owned:=bool(growth_data.get("owned",false))
	material_source.visible = owned and journal_tabs.current_tab==2 and int(growth_data.get("material_have",0))<int(growth_data.get("actions",{}).get("forge",{}).get("cost",0))
	material_source.text = "%s来源 · 查看营地产出"%str(ResourceText.NAMES.get(str(growth_data.get("material","wood")),"材料"))
	if not owned:return
	var stock: Dictionary={"gold":gold_stock,str(growth_data.get("material","wood")):int(growth_data.get("material_have",0))}
	for entry in [[training_footer,"upgrade","level_at_limit",training_cost],[equipment_footer,"forge","gear_at_limit",equipment_cost]]:
		var group: VBoxContainer=entry[0].get_child(0)
		var preview: ResourceText=entry[3]
		var offer: Dictionary=growth_data.get("actions",{}).get(entry[1],{})
		var capped:=bool(growth_data.get(entry[2],false))
		preview.visible=not capped
		if not capped:
			var costs: Dictionary={"gold":int(offer.get("cost",0))} if entry[1]=="upgrade" else {"gold":int(offer.get("gold_cost",0)),str(growth_data.get("material","wood")):int(offer.get("cost",0))}
			preview.set_costs(costs,stock)
		var reason: ResourceText=group.get_node("Reason")
		# Material shortages already sit beside their price; keep progression gates.
		reason.visible=not reason.source_text.is_empty() and not reason.source_text.begins_with("还差")
		group.get_node("Action").tooltip_text=preview.tooltip_text+("\n"+reason.source_text if reason.visible else "")

func _build_display() -> void:
	var content := portrait_view.get_node("Content")
	upper_display = VBoxContainer.new()
	upper_display.name = "CharacterDisplay"
	upper_display.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper_display.add_theme_constant_override("separation",8)
	content.add_child(upper_display)
	content.move_child(upper_display,0)
	identity_header = HBoxContainer.new()
	identity_header.add_theme_constant_override("separation",8)
	upper_display.add_child(identity_header)
	info_rail = VBoxContainer.new()
	info_rail.name = "CharacterInformation"
	info_rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_rail.add_theme_constant_override("separation",2)
	identity_header.add_child(info_rail)
	for label in [portrait_view.title,portrait_view.subtitle]:
		label.reparent(info_rail)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	info_rail.resized.connect(_sync_identity)
	portrait_view.subtitle.theme_type_variation = "CaptionLabel"
	var badges := HBoxContainer.new()
	badges.add_theme_constant_override("separation",2)
	identity_header.add_child(badges)
	badges.add_child(level_badge)
	portrait_view.badge.reparent(badges)
	badges.custom_minimum_size.x = 68
	portrait_view.badge.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	portrait_view.badge.theme_type_variation = "CaptionLabel"
	portrait_view.badge.add_theme_color_override("font_color",UI.GREEN)
	portrait_view.stage.reparent(upper_display)
	portrait_view.stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	portrait_view.stage.ground_ratio = 0.80
	portrait_view.stage.residence_mode = true
	portrait_view.stage.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	portrait_view.preview.ground_ratio = 0.80
	portrait_view.preview.scale_step = 0.25
	portrait_view.preview.focus_idle_camera = true
	portrait_view.preview.preserve_relative_size = true
	portrait_view.idle_only = true
	var actor_light := ShaderMaterial.new()
	actor_light.shader = preload("res://assets/ui/shaders/portrait_actor_light.gdshader")
	portrait_view.preview.actor.material = actor_light
	portrait_view.stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	portrait_view.stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_view.stage.focus_mode = Control.FOCUS_NONE
	portrait_view.stage.tooltip_text = ""
	portrait_view.get_node("Content/ActionRow").hide()
	portrait_view.navigation.hide()

func _sync_identity() -> void:
	if info_rail == null or sizing_info:return
	sizing_info = true
	portrait_view.subtitle.tooltip_text=portrait_view.subtitle.text
	portrait_view.title.tooltip_text=portrait_view.title.text+" · "+portrait_view.subtitle.text
	for label in [portrait_view.title,portrait_view.subtitle]:
		var font: Font=label.get_theme_font("font")
		var font_size: int=label.get_theme_font_size("font_size")
		var rows:=0
		for line in label.text.split("\n"):
			rows+=maxi(1,ceili(font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x/maxf(info_rail.size.x,80)))
		label.custom_minimum_size.y=ceilf(font.get_height(font_size)*rows)+2
	sizing_info = false

func set_motion_enabled(enabled: bool) -> void:
	super.set_motion_enabled(enabled)
	if not enabled and feedback_tween!=null:
		feedback_tween.kill()
		level_badge.modulate=Color.WHITE
		for grid in [growth_stats,equipment_stats]:
			for child in grid.get_children():child.self_modulate=Color.WHITE
	if is_instance_valid(lineup):
		lineup.set_motion_enabled(enabled)

func _build_feedback() -> void:
	feedback_label = Label.new()
	feedback_label.name = "GrowthFeedback"
	feedback_label.theme_type_variation = "CaptionLabel"
	feedback_label.add_theme_color_override("font_color",UI.GREEN)
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.hide()
	journal_view.actions.add_child(feedback_label)
	journal_view.actions.move_child(feedback_label,1)
	feedback_timer = Timer.new()
	feedback_timer.one_shot = true
	feedback_timer.wait_time = 2.2
	add_child(feedback_timer)
	feedback_timer.timeout.connect(func(): feedback_label.hide())
	feedback_sound = AudioStreamPlayer.new()
	feedback_sound.name = "GrowthSound"
	feedback_sound.volume_db = -28.0
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var samples := PackedByteArray()
	var count := 3087
	samples.resize(count*2)
	for index in count:
		var time := float(index)/stream.mix_rate
		var envelope := sin(PI*index/count)*exp(-time*24.0)
		var tone := sin(TAU*660.0*time)*0.65+sin(TAU*880.0*time)*0.35
		samples.encode_u16(index*2,int(tone*envelope*16000.0)&0xffff)
	stream.data = samples
	feedback_sound.stream = stream
	add_child(feedback_sound)

func _present_growth_feedback(before: Dictionary, after: Dictionary) -> void:
	if feedback_label==null:return
	if before.get("hero",{}).get("id","")!=after.get("hero",{}).get("id",""):
		feedback_label.hide()
		feedback_timer.stop()
		return
	var old_member: Dictionary=before.get("member",{})
	var new_member: Dictionary=after.get("member",{})
	if old_member.is_empty() or new_member.is_empty():return
	var upgraded := int(new_member.get("level",1))>int(old_member.get("level",1))
	var forged := int(new_member.get("gear",0))>int(old_member.get("gear",0))
	if not upgraded and not forged:return
	var parts: PackedStringArray=[]
	parts.append("升至 %d 级"%int(new_member.level) if upgraded else "兵装强化至 +%d"%int(new_member.gear))
	for stat in [["hp","生命"],["atk","攻击"],["def","防御"],["interval","间隔"]]:
		var delta:=snappedf(float(after.get("stats",{}).get(stat[0],0))-float(before.get("stats",{}).get(stat[0],0)),0.01)
		if is_zero_approx(delta):continue
		parts.append("%s %+.2f 秒"%[stat[1],delta] if stat[0]=="interval" else "%s %+d"%[stat[1],int(delta)])
	feedback_label.text=parts[0] if size.y<340 else " · ".join(parts)
	feedback_label.tooltip_text=" · ".join(parts)
	feedback_label.show()
	feedback_timer.start()
	if not is_visible_in_tree():return
	feedback_sound.play()
	if feedback_tween!=null:feedback_tween.kill()
	level_badge.modulate=Color.WHITE
	if motion_enabled:
		level_badge.modulate=Color("d2dfbd")
		feedback_tween=create_tween()
		feedback_tween.tween_property(level_badge,"modulate",Color.WHITE,0.24)
		var grid:=growth_stats if upgraded else equipment_stats
		var stat_keys := ["hp","atk","def","interval"]
		for row in range(1,5):
			var stat_key: String=stat_keys[row-1]
			if is_equal_approx(float(before.get("stats",{}).get(stat_key,0)),float(after.get("stats",{}).get(stat_key,0))):continue
			var cell: Label=grid.get_child(row*3+1)
			cell.self_modulate=Color("c4d4b5")
			feedback_tween.parallel().tween_property(cell,"self_modulate",Color.WHITE,0.24)
