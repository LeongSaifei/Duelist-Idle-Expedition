extends VBoxContainer
## Presentation only: economic rules, availability and progression belong to the model.
const ResourceText = preload("res://scripts/views/resource_text.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const LevelBadge = preload("res://scripts/views/level_badge.gd")
const Data = preload("res://scripts/models/game_data.gd")
@onready var content: VBoxContainer = $Scroll/Content
@onready var materials: HFlowContainer = $Scroll/Content/Lower/Store/Body/Materials
@onready var visitors: VBoxContainer = $Scroll/Content/Lower/Visitors/Body/Rows
@onready var swap: Button = $Scroll/Content/Lower/Visitors/Body/Header/Swap
@onready var visitor_status: Label = $Scroll/Content/Lower/Visitors/Body/Status
@onready var overview: VBoxContainer = $Top/Overview/Body/Info
@onready var expansion: VBoxContainer = $Top/Expansion/Body
@onready var art: Control = $Top/Overview/Body/Art
var material_signature := ""
var cost_signature := ""
var motion_enabled := true
var _arranging := false
var _last_snapshot := {}
var level_badge: HBoxContainer
var next_badge: HBoxContainer
var training_badge: HBoxContainer
var result_label: Label
var result_timer: Timer
var _capacity_tweens: Array[Tween] = []

func _ready() -> void:
	$Top/Overview.add_theme_stylebox_override("panel",UI.ornament("eee8d8","c4b89c",10))
	$Top/Expansion.add_theme_stylebox_override("panel",UI.ornament("f4eddd","b7a384",10))
	materials.resized.connect(_fit_materials)
	$Scroll.resized.connect(_arrange)
	resized.connect(_arrange)
	for label in [overview.get_node("Boundary"), overview.get_node("CampIncome"), overview.get_node("CampTimer"), expansion.get_node("Benefit")]:
		label.mouse_filter = Control.MOUSE_FILTER_PASS
	level_badge = LevelBadge.new()
	overview.get_node("Identity").add_child(level_badge)
	UI.Typography.apply(level_badge.number,&"heading")
	var transition := HBoxContainer.new()
	transition.name = "LevelTransition"
	transition.add_theme_constant_override("separation",8)
	expansion.add_child(transition)
	expansion.move_child(transition,expansion.get_node("NextLevel").get_index()+1)
	next_badge = LevelBadge.new()
	transition.add_child(next_badge)
	UI.Typography.apply(next_badge.number,&"heading")
	UI.Typography.apply(next_badge.suffix,&"heading")
	training_badge = LevelBadge.new()
	$Capacity/Training/Body.add_child(training_badge)
	$Capacity/Training/Body/Value.hide()
	for tile in $Capacity.get_children():
		# Reuse the scene's paper panel, matching the surrounding sections.
		var style: StyleBox = tile.get_theme_stylebox("panel").duplicate()
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		tile.add_theme_stylebox_override("panel",style)
		tile.get_node("Body").add_theme_constant_override("separation",8)
		var caption: RichTextLabel = tile.get_node("Body/Caption")
		caption.apply_role(&"body")
		caption.add_theme_color_override("default_color",UI.INK)
		UI.Typography.apply(tile.get_node("Body/Value"),&"heading")
		_focusable(tile)
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		for child in tile.find_children("*","Control",true,false):child.mouse_filter=Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(training_badge.number,&"heading")
	training_badge.number.add_theme_color_override("font_color",UI.INK)
	result_label = Label.new()
	result_label.name = "UpgradeResult"
	result_label.theme_type_variation = "CaptionLabel"
	result_label.add_theme_color_override("font_color",UI.GREEN)
	result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_label.hide()
	art.add_child(result_label)
	result_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	result_timer = Timer.new()
	result_timer.one_shot = true
	result_timer.wait_time = 3.0
	add_child(result_timer)
	result_timer.timeout.connect(result_label.hide)
	UI.button_icon(expansion.get_node("Expedition"),"map",18)
	_arrange.call_deferred()

func present(snapshot: Dictionary) -> void:
	var camp: Dictionary = snapshot.camp
	var level := int(camp.level)
	var ceiling := int(snapshot.get("camp_cap",level))
	var capped := bool(snapshot.get("camp_at_cap",false))
	var completed := bool(snapshot.get("camp_at_maximum",false))
	art.set_level(level)
	level_badge.set_level(level)
	next_badge.set_level(level,"→ %d" % (level+1))
	overview.get_node("Eyebrow").text = art.stage_name()
	$Scroll/Content/Lower/Visitors.visible = not snapshot.get("lobby",[]).is_empty()
	overview.get_node("Identity/CampTitle").text = "本阵"
	var frontier: Dictionary = snapshot.get("camp_frontier", {})
	var region_name := str(frontier.get("name", ""))
	var region_progress := int(frontier.get("progress", snapshot.get("progress", 0)))
	var progress_text := "进度 %d/%d · 追随者 %d/%d" % [region_progress,snapshot.get("progress_full",0),snapshot.get("followers",0),snapshot.get("duel_followers",0)]
	var boundary: Label = overview.get_node("Boundary")
	boundary.text = "%s · 扩建上限 %d 级" % [region_name,ceiling] if not region_name.is_empty() else "本境可筑至 %d 级" % ceiling
	var gate_hint := "通关区域决斗可提高本阵扩建上限。" if bool(frontier.get("can_raise_cap", true)) else "当前内容最高可扩建至 %d 级。" % ceiling
	boundary.tooltip_text = (region_name + " · " if not region_name.is_empty() else "") + progress_text + "\n" + gate_hint
	overview.get_node("Identity").tooltip_text = boundary.tooltip_text
	overview.get_node("Income/Gold/Amount").text = "+%d" % roundi(float(camp.gold_per_tick)*3600.0/float(camp.period))
	overview.get_node("Income/Wood/Amount").text = "+%d" % roundi(float(camp.wood_per_tick)*3600.0/float(camp.period))
	var timing := "每 %d 秒自动入库：金币 +%d · 木材 +%d。关闭管理窗口仍持续产出。" % [camp.period,camp.gold_per_tick,camp.wood_per_tick]
	overview.get_node("CampIncome").tooltip_text = timing
	overview.get_node("CampTimer").tooltip_text = timing
	expansion.get_node("NextLevel").text = "营建已全部完成" if completed else "本境已筑成" if capped else "Lv.%d → %d" % [level,level+1]
	expansion.get_node("NextLevel").visible = capped
	expansion.get_node("LevelTransition").visible = not capped
	_present_costs(snapshot,capped)
	var benefit: Label = expansion.get_node("Benefit")
	benefit.text = "当前修习上限 %d 级" % snapshot.level_cap if completed else "通关本境决斗，开放下一段扩建" if capped else " · ".join(_upgrade_benefits(snapshot))
	if capped and not completed and not region_name.is_empty():
		benefit.text = "通关「%s」决斗后继续扩建\n%s" % [region_name,progress_text]
	benefit.tooltip_text = ("当前每轮：金币 +%d · 木材 +%d" % [camp.gold_per_tick,camp.wood_per_tick] if completed else "扩建后每轮：金币 +%d · 木材 +%d" % [camp.get("next_gold_per_tick",camp.gold_per_tick),camp.get("next_wood_per_tick",camp.wood_per_tick)]) + "\n" + boundary.tooltip_text
	expansion.get_node("CampUpgrade").text = "本境扩建已满" if capped else "扩建本阵"
	expansion.get_node("CampUpgrade").visible = not capped
	expansion.get_node("Expedition").visible = capped
	expansion.get_node("Expedition").text = "查看远征" if completed else "前往远征"
	_present_capacity(snapshot)
	_present_visitors_status(snapshot)
	_present_result(snapshot)
	_last_snapshot = {"camp":{"level":level},"run_seed":snapshot.get("run_seed",0)}
	for key in ["level_cap","party_limit","roster_limit","job_limit"]:_last_snapshot[key]=snapshot.get(key,0)
	_arrange()

func _upgrade_benefits(snapshot: Dictionary) -> PackedStringArray:
	var camp: Dictionary = snapshot.camp
	var parts := PackedStringArray()
	if int(camp.get("next_level_cap",snapshot.level_cap))>int(snapshot.level_cap):
		parts.append("修习上限 %d→%d" % [snapshot.level_cap,camp.next_level_cap])
	# Read existing progression functions; the view never owns or changes a capacity curve.
	for entry in [["出征席位","party_limit",Data.party_cap(int(camp.level)+1)],["旅团名额","roster_limit",Data.roster_cap(int(camp.level)+1)],["职业种类","job_limit",Data.job_cap(int(camp.level)+1)]]:
		if int(entry[2])>int(snapshot.get(entry[1],entry[2])):
			parts.append("%s %d→%d" % [entry[0],snapshot[entry[1]],entry[2]])
	for entry in [["金币","gold_per_tick","next_gold_per_tick"],["木材","wood_per_tick","next_wood_per_tick"]]:
		var current := int(camp.get(entry[1],0))
		var after := int(camp.get(entry[2],current))
		if after>current:
			parts.append("%s时产 %d→%d" % [entry[0],roundi(current*3600.0/float(camp.period)),roundi(after*3600.0/float(camp.period))])
	return parts

func _present_costs(snapshot: Dictionary,capped: bool) -> void:
	var camp: Dictionary = snapshot.camp
	var costs: HFlowContainer = expansion.get_node("Costs")
	costs.visible = not capped
	var signature := JSON.stringify([camp.upgrade,snapshot.get("gold",0),snapshot.get("wood",0),snapshot.get("iron",0)])
	if signature != cost_signature:
		cost_signature = signature
		for key in ["gold","wood","iron"]:
			var amount := int(camp.upgrade.get(key,0))
			var stock := int(snapshot.get(key,0))
			var chip: HBoxContainer = costs.get_node_or_null(key)
			if chip == null:
				chip = _resource("coin" if key=="gold" else key,"","",true)
				chip.name = key
				_focusable(chip)
				costs.add_child(chip)
			var label: Label = chip.get_child(1)
			label.text = _number(amount)
			label.add_theme_color_override("font_color",UI.INK if stock>=amount else UI.ORANGE)
			chip.tooltip_text = "%s：现有 %s / 所需 %s" % [ResourceText.NAMES[key],_number(stock),_number(amount)]
	var reason: RichTextLabel = expansion.get_node("CampReason")
	var action: Dictionary = camp.action
	var missing := {}
	for key in ["gold","wood","iron"]:
		var gap := int(camp.upgrade.get(key,0))-int(snapshot.get(key,0))
		if gap>0:missing[key]=_number(gap)
	if not capped and not missing.is_empty():reason.set_amounts(missing,"还差 ")
	else:reason.set_description(str(action.get("reason","")))
	reason.tooltip_text = str(action.get("reason",""))
	reason.visible = not capped and not bool(action.get("ok",false))

func _present_capacity(snapshot: Dictionary) -> void:
	var capacity := {"Training":"Lv.%d" % snapshot.level_cap,"Party":"%d/%d" % [snapshot.party.size(),snapshot.party_limit],"Roster":"%d/%d" % [snapshot.roster_count,snapshot.roster_limit],"Jobs":"%d/%d" % [snapshot.get("job_count",0),snapshot.job_limit]}
	training_badge.set_level(int(snapshot.level_cap))
	for key in capacity:
		$Capacity.get_node(key+"/Body/Value").text = capacity[key]
	var limits := {"Party":[snapshot.party.size(),snapshot.party_limit,"party_next_camp"],"Roster":[snapshot.roster_count,snapshot.roster_limit,"roster_next_camp"],"Jobs":[snapshot.get("job_count",0),snapshot.job_limit,"job_next_camp"]}
	for key in limits:
		var entry: Array = limits[key]
		var full := int(entry[0])>=int(entry[1])
		var tile: Control = $Capacity.get_node(key)
		var caption: RichTextLabel = tile.get_node("Body/Caption")
		var title: String = {"Party":"出征席位","Roster":"旅团名额","Jobs":"职业种类"}[key]
		caption.set_description(title)
		tile.get_node("Body/Value").add_theme_color_override("font_color",UI.ORANGE if full else UI.INK)
		tile.tooltip_text = title + (" · 已满\n" if full else "\n") + _next(int(snapshot.get(entry[2],-1)))
		if key=="Party":tile.tooltip_text += "\n编队费用 %d / %d · 在居所调整编队" % [snapshot.get("party_cost",0),snapshot.get("party_budget",0)]
	$Capacity/Training.tooltip_text = "当前修习上限 %d 级 · 扩建本阵提高上限" % snapshot.level_cap

func _present_visitors_status(snapshot: Dictionary) -> void:
	var parts := PackedStringArray()
	if int(snapshot.roster_count)>=int(snapshot.roster_limit):
		parts.append("旅团已满 %d/%d" % [snapshot.roster_count,snapshot.roster_limit])
		var next_level := int(snapshot.get("roster_next_camp",-1))
		parts.append("本阵 %d 级增加名额" % next_level if next_level>0 else "已开放全部名额")
	elif int(snapshot.get("gold",0))<int(snapshot.get("recruit_cost",0)):
		parts.append("招募还差 %s 金币" % _number(int(snapshot.recruit_cost)-int(snapshot.get("gold",0))))
	visitor_status.text = " · ".join(parts)
	visitor_status.visible = not parts.is_empty()
	visitor_status.add_theme_color_override("font_color",UI.ORANGE)
	visitor_status.mouse_filter = Control.MOUSE_FILTER_PASS
	visitor_status.tooltip_text = visitor_status.text + "\n刷新只改变未招募来访者的天赋，不增加旅团名额。"

func _present_result(snapshot: Dictionary) -> void:
	if _last_snapshot.is_empty():return
	var previous := int(_last_snapshot.camp.level)
	var level := int(snapshot.camp.level)
	if level<previous or snapshot.get("run_seed",0)!=_last_snapshot.get("run_seed",0):
		result_label.hide()
		result_timer.stop()
		return
	if level<=previous:return
	# Initial fixtures, restored saves and background state jumps are not purchases.
	if level!=previous+1 or not is_visible_in_tree():
		result_label.hide()
		return
	var parts := PackedStringArray(["本阵升至 %d 级" % level])
	for entry in [["level_cap","修习上限"],["party_limit","出征席位"],["roster_limit","旅团名额"],["job_limit","职业容量"]]:
		var delta := int(snapshot.get(entry[0],0))-int(_last_snapshot.get(entry[0],0))
		if delta>0:parts.append("%s +%d" % [entry[1],delta])
	result_label.tooltip_text = " · ".join(parts)
	result_label.text = parts[0] if size.y<360 else result_label.tooltip_text
	result_label.show()
	result_timer.start()
	if motion_enabled and is_visible_in_tree():
		for entry in [["Training","level_cap"],["Party","party_limit"],["Roster","roster_limit"],["Jobs","job_limit"]]:
			if int(snapshot.get(entry[1],0))<=int(_last_snapshot.get(entry[1],0)):continue
			var tile: Control = $Capacity.get_node(entry[0])
			tile.self_modulate = Color("cddbbd")
			var tween := create_tween()
			tween.tween_property(tile,"self_modulate",Color.WHITE,0.4)
			_capacity_tweens.append(tween)
	_capacity_tweens = _capacity_tweens.filter(func(tween):return tween.is_running())

func update_progress(progress: Dictionary) -> void:
	overview.get_node("CampProgress").value = float(progress.get("fraction",0))*100.0
	var seconds := ceili(maxf(0.0,float(progress.get("remaining",0))))
	overview.get_node("CampTimer").text = "自动入库 · %d 秒后" % seconds if seconds>0 else "自动入库 · 即将入库"

func _next(level: int) -> String:
	return "本阵 %d 级开放下一档" % level if level>0 else "已开放全部名额"

func present_materials(snapshot: Dictionary) -> void:
	var entries: Array = snapshot.get("material_rows",[]).duplicate(true)
	# A required, empty stock remains visible even when its production line is absent.
	if int(snapshot.get("camp",{}).get("upgrade",{}).get("iron",0))>int(snapshot.get("iron",0)) and not entries.any(func(entry):return str(entry.id)=="iron"):
		entries.append({"id":"iron","name":"铁锭","amount":snapshot.get("iron",0),"income":0,"period":1,"note":"本阵扩建材料 · 当前未开启产出"})
	entries.append({"id":"metal","name":"秘银","amount":snapshot.get("metals",0),"income":0,"period":43200,"remaining":ceili(float(snapshot.get("metal_remaining",0))/60.0),"cap":snapshot.get("metal_cap",3)})
	var signature := JSON.stringify(entries)
	if signature==material_signature:return
	material_signature = signature
	var ids := PackedStringArray()
	for entry in entries:
		var id := str(entry.id)
		ids.append(id)
		var tile: PanelContainer = materials.get_node_or_null(id)
		if tile==null:
			tile = _material_tile(id,str(entry.name))
			materials.add_child(tile)
		materials.move_child(tile,ids.size()-1)
		var amount: Label = tile.get_node("Body/Heading/Amount")
		amount.text = ResourceText.compact_amount(int(entry.amount))+" / %d" % int(entry.cap) if id=="metal" else ResourceText.compact_amount(int(entry.amount))
		var rate: Label = tile.get_node("Body/Rate")
		if id=="metal":
			rate.text = "已凝满" if int(entry.amount)>=int(entry.cap) else "%.1f 小时后" % (float(entry.remaining)/60.0) if int(entry.remaining)>=60 else "%d 分钟后" % int(entry.remaining)
		else:
			# Use the model's supplied rate verbatim. Economy inconsistencies are handled separately.
			rate.text = "+%d / %d 秒" % [entry.income,entry.period] if int(entry.income)>0 else "未开启产出"
			rate.tooltip_text = "招募对应类别的成员后开启产出，已有库存仍可使用。" if int(entry.income)<=0 else rate.text
			rate.mouse_filter = Control.MOUSE_FILTER_PASS
		tile.tooltip_text = "星台每 12 小时凝结 1 枚，最多 %d 枚" % int(snapshot.get("metal_cap",3)) if id=="metal" else str(entry.get("note",""))
		tile.tooltip_text = "%s · 持有 %s\n%s\n%s" % [entry.name,_number(int(entry.amount)),rate.text,tile.tooltip_text]
	for tile in materials.get_children():
		if not ids.has(str(tile.name)):
			materials.remove_child(tile)
			tile.queue_free()
	_fit_materials.call_deferred()

func _material_tile(id: String, title: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.name = id
	_focusable(tile)
	tile.custom_minimum_size = Vector2(130,52)
	tile.add_theme_stylebox_override("panel",UI.ornament("f1ebdc","d9ceba",7))
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation",1)
	tile.add_child(body)
	var heading := _resource(UI.resource_symbol(id),title,"",true)
	heading.name = "Heading"
	UI.Typography.apply(heading.get_child(1),&"caption")
	heading.get_child(1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(heading)
	var amount := Label.new()
	amount.name = "Amount"
	amount.theme_type_variation = "SectionLabel"
	heading.add_child(amount)
	var rate := Label.new()
	rate.name = "Rate"
	rate.theme_type_variation = "CaptionLabel"
	body.add_child(rate)
	return tile

func _fit_materials() -> void:
	if materials.size.x<=0:return
	var count := clampi(floori((materials.size.x+6.0)/136.0),1,7)
	var width := floorf((materials.size.x-6.0*(count-1))/count)
	for tile in materials.get_children():tile.custom_minimum_size.x=maxf(130,width)

func _number(value: int) -> String:
	return ResourceText._exact_amount(value)

func _focusable(control: Control) -> void:
	control.focus_mode = Control.FOCUS_ALL
	control.focus_entered.connect(control.queue_redraw)
	control.focus_exited.connect(control.queue_redraw)
	control.draw.connect(func():
		if control.has_focus():control.draw_rect(Rect2(Vector2.ZERO,control.size).grow(1),Color("947957"),false,1))

func _resource(symbol: String, value: String, caption: String, available: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	var icon := TextureRect.new()
	icon.texture = UI.icon(symbol)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(18,18)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = value
	label.theme_type_variation = "BodyLabel"
	label.add_theme_color_override("font_color",UI.INK if available else UI.ORANGE)
	row.add_child(label)
	if not caption.is_empty():
		var text := Label.new()
		text.theme_type_variation = "CaptionLabel"
		text.text = caption
		row.add_child(text)
	return row

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	art.set_motion_enabled(enabled)
	preload("res://scripts/views/camp_texture_motion.gd").apply(self,enabled)
	if not enabled:
		for tween in _capacity_tweens:tween.kill()
		_capacity_tweens.clear()
		for tile in $Capacity.get_children():tile.self_modulate=Color.WHITE

func _arrange() -> void:
	if not is_node_ready() or _arranging:return
	_arranging = true
	var short := size.y<360
	var top := $Top
	top.get_node("Overview").custom_minimum_size.x = 380 if size.x>=800 else 300
	top.get_node("Expansion").custom_minimum_size.x = 290
	# Clamp to the viewport during a resize; the old scroll width may still be large.
	var lower_width := maxf(300,minf(size.x,get_viewport().get_visible_rect().size.x-32)-12)
	$Scroll/Content/Lower/Store.custom_minimum_size.x = lower_width if short else 360 if size.x>=900 else 300
	$Scroll/Content/Lower/Visitors.custom_minimum_size.x = lower_width if short else 330
	$Scroll/Content/Lower/Store/Body/Offline.visible = not short
	overview.add_theme_constant_override("separation",2 if short else 6)
	expansion.add_theme_constant_override("separation",2 if short else 6)
	for key in ["Eyebrow","Boundary"]:overview.get_node(key).visible=not short
	expansion.get_node("Heading").visible=not short
	art.custom_minimum_size = Vector2(100,84) if short else Vector2(190,170)
	if result_label.visible:result_label.text=result_label.tooltip_text.split(" · ")[0] if short else result_label.tooltip_text
	overview.get_node("CampProgress").visible = not short
	for panel in [$Top/Overview,$Top/Expansion]:
		var style: StyleBox = panel.get_theme_stylebox("panel")
		style.content_margin_top = 6 if short else 10
		style.content_margin_bottom = 6 if short else 10
	for key in ["Gold","Wood"]:
		var group: BoxContainer = overview.get_node("Income/"+key)
		group.vertical = not short
		group.add_theme_constant_override("separation",4 if short else 2)
		var caption: RichTextLabel = group.get_node("Caption")
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.custom_minimum_size.x = 54 if short else 0
		UI.Typography.apply(group.get_node("Amount"),&"section" if short else &"display")
	UI.Typography.apply(next_badge.number,&"section" if short else &"heading")
	UI.Typography.apply(next_badge.suffix,&"section" if short else &"heading")
	for chip in expansion.get_node("Costs").get_children():UI.Typography.apply(chip.get_child(1),&"caption" if short else &"body")
	$Top.add_theme_constant_override("h_separation",8)
	$Scroll/Content/Lower.add_theme_constant_override("h_separation",8)
	materials.add_theme_constant_override("h_separation",6)
	materials.add_theme_constant_override("v_separation",6)
	_arranging = false
