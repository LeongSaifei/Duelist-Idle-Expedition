extends VBoxContainer
## Opening receipt. The model has already paid every reward; this view never pays.
const ResourceText = preload("res://scripts/views/resource_text.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const ORDER := ["gold","wood","iron","hide","dust","ash","amber","metals"]
@onready var duration: Label = $Summary/Duration
@onready var status: Label = $Summary/Status
@onready var gold: Label = $Rewards/Gold/Content/Amount
@onready var wood: Label = $Rewards/Wood/Content/Amount
@onready var rewards: GridContainer = $Rewards
@onready var note: Label = $Note
var entries: Array[Dictionary] = []
var cards := {}
var motion_enabled := true
var intro_playing := false
var _intro: Tween
var _receipt_key := ""
var _last_animated_key := ""

func _ready() -> void:
	cards = {"gold":$Rewards/Gold,"wood":$Rewards/Wood}
	for key in cards:_style_card(cards[key])
	rewards.resized.connect(_arrange_cards)
	visibility_changed.connect(_sync_visibility)
	get_window().visibility_changed.connect(_sync_visibility)
	status.mouse_filter = Control.MOUSE_FILTER_PASS
	status.add_theme_color_override("font_color",UI.GREEN)
	note.add_theme_color_override("font_color",UI.MUTED)
	duration.add_theme_color_override("font_color",UI.MUTED)

func present(reward: Dictionary) -> void:
	finish_animation()
	var seconds := maxi(0,int(reward.get("seconds",0)))
	entries.clear()
	if seconds>=5:entries=_read_entries(reward)
	_receipt_key = JSON.stringify([seconds,entries])
	var hours := seconds/3600
	var minutes := (seconds%3600)/60
	duration.text = "离线 %d 小时 %d 分" % [hours,minutes] if hours>0 else "离线 %d 分 %d 秒" % [minutes,seconds%60]
	var has_rewards := not entries.is_empty()
	status.text = "已自动入账" if has_rewards else "暂无收益"
	status.add_theme_color_override("font_color",UI.GREEN if has_rewards else UI.MUTED)
	status.tooltip_text = "收益已计入余额，查看记录不会重复领取。" if has_rewards else "当前没有新增的可结算产出。"
	$Welcome/Message.text = "欢迎归来，营地已备好收获" if has_rewards else "欢迎归来，旅程仍在继续"
	note.text = "营地在你离开时仍在运转。\n离线产出已入库，最多结算 8 小时。" if has_rewards else "暂时没有新增产出。\n离开一段时间后，营地会为你积累收获。"
	if has_rewards and seconds>=8*3600:note.text="已按 8 小时结算上限入库。\n旅团正在等待下一段旅程。"
	rewards.visible = has_rewards
	$Empty.visible = not has_rewards
	rewards.columns = 1 if entries.size()==1 else 2 if entries.size()<=4 else 3 if entries.size()<=6 else 4
	for card in cards.values():card.hide()
	gold.text = "+0"
	wood.text = "+0"
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var key := str(entry.id)
		if not cards.has(key):
			cards[key] = _create_card(entry)
			rewards.add_child(cards[key])
		var card: PanelContainer = cards[key]
		rewards.move_child(card,index)
		card.show()
		card.get_node("Content/Caption/Name").text = str(entry.name)
		card.get_node("Content/Amount").text = _entry_text(entry)
		card.tooltip_text = str(entry.get("raw","")) if entry.has("raw") else "%s +%s" % [entry.name,_number(int(entry.amount))]
		card.get_node("Content/Amount").tooltip_text = card.tooltip_text
		UI.Typography.apply(card.get_node("Content/Amount"),&"heading" if entries.size()>6 else &"display")
	if not has_rewards:_last_animated_key=""
	_arrange_cards.call_deferred()

func _read_entries(reward: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var amounts := {"gold":maxi(0,int(reward.get("gold",0))),"wood":maxi(0,int(reward.get("wood",0))),"metals":maxi(0,int(reward.get("metals",0)))}
	var other: Array[Dictionary] = []
	for value in reward.get("materials",[]):
		var raw := str(value).strip_edges()
		if raw.is_empty():continue
		var text := raw.replace("＋","+")
		var split := text.rfind("+")
		var amount_text := text.substr(split+1).strip_edges().replace(",","") if split>=0 else ""
		if split>=0 and amount_text.is_valid_int():
			var amount := maxi(0,int(amount_text))
			var name := text.substr(0,split).strip_edges()
			var known: Variant = ResourceText.NAMES.find_key(name)
			if known!=null:amounts[known]=int(amounts.get(known,0))+amount
			elif amount>0:other.append({"id":"extra_%d"%other.size(),"name":name,"amount":amount,"icon":"reward"})
		else:
			# Preserve an unfamiliar future payload instead of silently losing a reward.
			other.append({"id":"extra_%d"%other.size(),"name":"其他收获","amount":0,"icon":"reward","raw":raw})
	for key in ORDER:
		if int(amounts.get(key,0))>0:
			result.append({"id":key,"name":ResourceText.NAMES[key],"amount":int(amounts[key]),"icon":UI.resource_symbol(key)})
	result.append_array(other)
	return result

func preferred_canvas_size() -> Vector2i:
	return Vector2i(480,320) if entries.size()<=2 else Vector2i(560,400) if entries.size()<=8 else Vector2i(560,440)

func _create_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = str(entry.id).capitalize()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation",2)
	card.add_child(content)
	var caption := HBoxContainer.new()
	caption.name = "Caption"
	caption.add_theme_constant_override("separation",6)
	content.add_child(caption)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(20,20)
	icon.texture = UI.icon(str(entry.icon))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_child(icon)
	var title := Label.new()
	title.name = "Name"
	title.theme_type_variation = "CaptionLabel"
	caption.add_child(title)
	var amount := Label.new()
	amount.name = "Amount"
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if entry.has("raw"):amount.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(amount)
	_style_card(card)
	return card

func _style_card(card: PanelContainer) -> void:
	var paper: StyleBox = preload("res://assets/ui/samurai/paper_12.tres").duplicate()
	paper.content_margin_left=12;paper.content_margin_right=12
	paper.content_margin_top=6;paper.content_margin_bottom=6
	card.add_theme_stylebox_override("panel",paper)
	card.focus_mode = Control.FOCUS_ALL
	card.focus_entered.connect(card.queue_redraw)
	card.focus_exited.connect(card.queue_redraw)
	card.draw.connect(func():
		if card.has_focus():card.draw_rect(Rect2(Vector2.ZERO,card.size).grow(1),Color("947957"),false,1))
	card.get_node("Content/Caption/Name").add_theme_color_override("font_color",UI.MUTED)
	UI.Typography.apply(card.get_node("Content/Caption/Name"),&"body")

func _arrange_cards() -> void:
	# Ignore the previous dialog's column minimums when its canvas changes.
	var available := minf(size.x,maxf(0,get_window().get_visible_rect().size.x-64))
	var width := maxf(0,available-8*(rewards.columns-1))/rewards.columns
	for entry in entries:
		var card: PanelContainer = cards[str(entry.id)]
		card.custom_minimum_size.x = floorf(width)

func play_intro() -> void:
	if entries.is_empty() or _receipt_key==_last_animated_key:return
	_last_animated_key=_receipt_key
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:return
	finish_animation()
	intro_playing=true
	_intro=create_tween().set_parallel(true)
	for index in entries.size():
		var entry: Dictionary = entries[index]
		var card: PanelContainer = cards[str(entry.id)]
		card.self_modulate=Color(1,1,1,0)
		if not entry.has("raw"):card.get_node("Content/Amount").text="+0"
		_intro.tween_property(card,"self_modulate",Color.WHITE,0.24).set_delay(index*0.045)
		if not entry.has("raw"):
			_intro.tween_method(_count_amount.bind(entry),0.0,1.0,0.64).set_delay(0.08+index*0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_intro.tween_callback(_play_icon.bind(card.get_node("Content/Caption/Icon"))).set_delay(0.05+index*0.045)
	_intro.finished.connect(_intro_finished)

func _play_icon(icon: TextureRect) -> void:
	if motion_enabled and icon.has_meta("ui_icon_player"):icon.get_meta("ui_icon_player").play()

func _count_amount(progress: float,entry: Dictionary) -> void:
	var total := int(entry.amount)
	var amount := total if progress>=1.0 else mini(total,maxi(0,roundi(float(total)*progress)))
	cards[str(entry.id)].get_node("Content/Amount").text="+"+_display_amount(amount)

func _intro_finished() -> void:
	_intro=null
	finish_animation()

func finish_animation() -> void:
	if _intro!=null:_intro.kill();_intro=null
	intro_playing=false
	for entry in entries:
		if not cards.has(str(entry.id)):continue
		var card: PanelContainer = cards[str(entry.id)]
		card.self_modulate=Color.WHITE
		card.get_node("Content/Amount").text=_entry_text(entry)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled=enabled
	if not enabled:finish_animation()

func _sync_visibility() -> void:
	if not is_visible_in_tree() or not get_window().visible:finish_animation()

func _entry_text(entry: Dictionary) -> String:
	return str(entry.raw) if entry.has("raw") else "+"+_display_amount(int(entry.amount))

func _display_amount(value: int) -> String:
	return ResourceText.compact_amount(value) if value>=1000000 else _number(value)

func _number(value: int) -> String:
	return ResourceText._exact_amount(maxi(0,value))
