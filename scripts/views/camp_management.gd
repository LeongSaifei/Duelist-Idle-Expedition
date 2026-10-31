extends VBoxContainer
## Presentation-only camp overview. Actions still flow through GameView/Controller.
const UI = preload("res://scripts/views/ui_theme.gd")
@onready var content: VBoxContainer = $Scroll/Content
@onready var materials: HFlowContainer = $Scroll/Content/Lower/Store/Body/Materials
@onready var visitors: VBoxContainer = $Scroll/Content/Lower/Visitors/Body/Rows
@onready var swap: Button = $Scroll/Content/Lower/Visitors/Body/Header/Swap
@onready var overview: VBoxContainer = $Scroll/Content/Top/Overview/Body/Info
@onready var expansion: VBoxContainer = $Scroll/Content/Top/Expansion/Body
var material_signature := ""
var cost_signature := ""

func _ready() -> void:
	$Scroll/Content/Top/Overview.add_theme_stylebox_override("panel",UI.ornament("e0e7d6","b5c0a9",14))
	$Scroll/Content/JournalToggle.pressed.connect(func():
		$Scroll/Content/History.visible = not $Scroll/Content/History.visible
		$Scroll/Content/JournalToggle.text = "旅途手记  －" if $Scroll/Content/History.visible else "旅途手记  ＋")

func present(snapshot: Dictionary) -> void:
	var camp: Dictionary = snapshot.camp
	var level := int(camp.level)
	var ceiling := int(snapshot.get("camp_cap",level))
	var capped := bool(snapshot.get("camp_at_cap",false))
	overview.get_node("CampTitle").text = "营火 Lv.%d" % level
	overview.get_node("Boundary").text = "本境可筑至 Lv.%d" % ceiling
	overview.get_node("Boundary").tooltip_text = "区域进度 %d/%d · 追随者 %d/%d\n通关区域决斗可提高营火天花板。" % [snapshot.get("progress",0),snapshot.get("progress_full",0),snapshot.get("followers",0),snapshot.get("duel_followers",0)]
	overview.get_node("Income/Gold/Amount").text = "+%d" % roundi(float(camp.gold_per_tick)*3600.0/float(camp.period))
	overview.get_node("Income/Wood/Amount").text = "+%d" % roundi(float(camp.wood_per_tick)*3600.0/float(camp.period))
	overview.get_node("CampIncome").text = "每 %d 秒自动入库" % int(camp.period)
	overview.get_node("CampIncome").tooltip_text = "每轮金币 +%d · 木材 +%d。关闭管理窗口仍持续产出。" % [camp.gold_per_tick,camp.wood_per_tick]
	expansion.get_node("NextLevel").text = "本境已筑成" if capped else "Lv.%d  →  %d" % [level,level+1]
	var costs: HFlowContainer = expansion.get_node("Costs")
	costs.visible = not capped
	var signature := JSON.stringify([camp.upgrade,snapshot.get("gold",0),snapshot.get("wood",0),snapshot.get("iron",0)])
	var lacks_resources := false
	for key in ["gold","wood","iron"]:
		lacks_resources = lacks_resources or int(snapshot.get(key,0)) < int(camp.upgrade.get(key,0))
	if signature != cost_signature:
		cost_signature = signature
		for node in costs.get_children():
			costs.remove_child(node)
			node.queue_free()
		for key in ["gold","wood","iron"]:
			var amount := int(camp.upgrade.get(key,0))
			var stock := int(snapshot.get(key,0))
			var chip := _resource("coin" if key=="gold" else key,str(amount),"",stock >= amount)
			chip.tooltip_text = "现有 %d / 所需 %d" % [stock,amount]
			costs.add_child(chip)
	expansion.get_node("Benefit").text = "通关本境决斗，开放下一段扩建" if capped else "修习上限  Lv.%d → %d" % [snapshot.level_cap,camp.get("next_level_cap",snapshot.level_cap)]
	expansion.get_node("CampUpgrade").text = "本境扩建已满" if capped else "扩建营火"
	var reason: Label = expansion.get_node("CampReason")
	var action: Dictionary = camp.action
	reason.text = "资源就绪" if bool(action.get("ok",false)) else "等待决斗通关" if capped else "物资不足 · 查看上方费用" if lacks_resources else str(action.get("reason",""))
	reason.tooltip_text = str(action.get("reason",""))
	var capacity := {"Training":"Lv.%d" % snapshot.level_cap,"Party":"%d / %d" % [snapshot.party.size(),snapshot.party_limit],"Roster":"%d / %d" % [snapshot.roster_count,snapshot.roster_limit],"Jobs":"%d / %d" % [snapshot.get("job_count",0),snapshot.job_limit]}
	for key in capacity:
		$Scroll/Content/Capacity.get_node(key+"/Body/Value").text = capacity[key]
	$Scroll/Content/Capacity/Party.tooltip_text = "编队费用 %d / %d\n%s" % [snapshot.get("party_cost",0),snapshot.get("party_budget",0),_next(snapshot.get("party_next_camp",-1))]
	$Scroll/Content/Capacity/Roster.tooltip_text = _next(snapshot.get("roster_next_camp",-1))
	$Scroll/Content/Capacity/Jobs.tooltip_text = _next(snapshot.get("job_next_camp",-1))
	expansion.get_node("Benefit").tooltip_text = "扩建后每轮：金币 +%d · 木材 +%d" % [camp.get("next_gold_per_tick",camp.gold_per_tick),camp.get("next_wood_per_tick",camp.wood_per_tick)]

func _next(level: int) -> String:
	return "营火 Lv.%d 开放下一档" % level if level > 0 else "已开放全部名额"

func present_materials(snapshot: Dictionary) -> void:
	var entries: Array = snapshot.get("material_rows",[]).duplicate(true)
	entries.append({"id":"metal","name":"秘银","amount":snapshot.get("metals",0),"income":0,"period":43200,"remaining":ceili(float(snapshot.get("metal_remaining",0))/60.0),"cap":snapshot.get("metal_cap",3)})
	var signature := JSON.stringify(entries)
	if signature == material_signature:
		return
	material_signature = signature
	for node in materials.get_children():
		materials.remove_child(node)
		node.queue_free()
	for entry in entries:
		var symbol: String = {"wood":"wood","iron":"iron","metal":"metal"}.get(str(entry.id),"forge")
		var value := "%d / %d" % [entry.amount,snapshot.get("metal_cap",3)] if str(entry.id)=="metal" else str(entry.amount)
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(90,56)
		tile.add_theme_stylebox_override("panel",UI.ornament("f1ebdc","d0c5af",8))
		var column := VBoxContainer.new()
		tile.add_child(column)
		column.add_child(_resource(symbol,value,str(entry.name),true))
		var rate := Label.new()
		rate.theme_type_variation = "CaptionLabel"
		if str(entry.id)=="metal":
			rate.text = "已凝满" if int(entry.amount)>=int(entry.cap) else "%.1f小时后" % (float(entry.remaining)/60.0) if int(entry.remaining)>=60 else "%d分钟后" % int(entry.remaining)
		else:
			rate.text = "+%d / %d秒" % [entry.income,entry.period]
		column.add_child(rate)
		tile.tooltip_text = "星台每 12 小时凝结 1 枚，最多 %d 枚" % int(snapshot.get("metal_cap",3)) if str(entry.id)=="metal" else str(entry.get("note",""))
		materials.add_child(tile)

func _resource(symbol: String, value: String, caption: String, available: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",5)
	var icon := TextureRect.new()
	icon.texture = UI.icon(symbol)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(16,16)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := Label.new()
	label.text = value
	label.theme_type_variation = "SectionLabel"
	label.add_theme_color_override("font_color",UI.INK if available else UI.ORANGE)
	row.add_child(label)
	if not caption.is_empty():
		var text := Label.new()
		text.theme_type_variation = "CaptionLabel"
		text.text = caption
		row.add_child(text)
	return row

func set_motion_enabled(enabled: bool) -> void:
	preload("res://scripts/views/camp_texture_motion.gd").apply(self,enabled)
