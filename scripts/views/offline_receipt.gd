extends VBoxContainer
## Opening receipt ("归营围炉 · 旅团手札"). The model has already paid every reward; this view never pays.
## Pairs a full-bleed living campfire postcard diorama with mineral-wash Edo loot medallions & vermilion seal.
const ResourceText = preload("res://scripts/views/resource_text.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const CampVignette = preload("res://scripts/views/offline_camp_vignette.gd")
const ORDER := ["gold","wood","iron","hide","dust","ash","amber","metals"]

## Mineral pigment halo & ink accents per resource — replaces sterile BI dashboard KPI cards!
const MINERAL_HALO := {
	"gold": Color("d6a03b"),
	"wood": Color("6c8a56"),
	"iron": Color("657485"),
	"hide": Color("b3714e"),
	"dust": Color("866ba1"),
	"ash": Color("798d7c"),
	"amber": Color("d48e39"),
	"metals": Color("3f8c8a"),
}
const MINERAL_INK := {
	"gold": Color("7d4d19"),
	"metals": Color("2a6164"),
}

@onready var duration: Label = $Summary/Duration
@onready var status: Label = $Summary/Status
@onready var gold: Label = $Rewards/Gold/Content/Amount
@onready var wood: Label = $Rewards/Wood/Content/Amount
@onready var rewards: GridContainer = $Rewards
@onready var note: Label = $Note

var vignette: Control
var _divider: Control
var entries: Array[Dictionary] = []
var cards := {}
var _hovered_card := ""
var motion_enabled := true
var intro_playing := false
var _intro: Tween
var _receipt_key := ""
var _last_animated_key := ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_theme_constant_override("separation", 6)

	# Create the full-bleed campfire diorama (ConfirmationDialog mounts it edge-to-edge in Postcard mode)
	vignette = CampVignette.new()
	vignette.name = "CampVignette"
	vignette.custom_minimum_size = Vector2(0, 140)
	vignette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(vignette)
	move_child(vignette, 0)

	# Delicate tapered sumi-e ink hairline separating the travelogue summary from the loot medallions
	_divider = Control.new()
	_divider.name = "SumiRule"
	_divider.custom_minimum_size = Vector2(0, 6)
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_divider.draw.connect(_draw_sumi_rule)
	add_child(_divider)
	move_child(_divider, $Summary.get_index() + 1)

	$Welcome.visible = false
	$Empty/Icon.visible = false
	$Empty.custom_minimum_size = Vector2(0, 52)
	$Empty.alignment = BoxContainer.ALIGNMENT_CENTER
	$Empty/Message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$Empty/Message.add_theme_color_override("font_color", Color("736656"))
	$Empty/Message.add_theme_font_size_override("font_size", 14)

	cards = {"gold":$Rewards/Gold,"wood":$Rewards/Wood}
	for key in cards:_style_card(cards[key], key)
	rewards.resized.connect(_arrange_cards)
	visibility_changed.connect(_sync_visibility)
	get_window().visibility_changed.connect(_sync_visibility)
	status.mouse_filter = Control.MOUSE_FILTER_PASS
	status.add_theme_color_override("font_color", Color("9c3526"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Color("877967"))
	duration.add_theme_color_override("font_color", Color("66594a"))


func _draw_sumi_rule() -> void:
	if not is_instance_valid(_divider):
		return
	var s := _divider.size
	if s.x < 20.0:
		return
	var y := floorf(s.y * 0.5)
	var steps := 12
	for i in steps:
		var u := (float(i) + 0.5) / float(steps)
		var taper := sin(u * PI)
		var x0 := s.x * (float(i) / float(steps))
		var w0 := ceilf(s.x / float(steps)) + 0.5
		_divider.draw_rect(Rect2(x0, y, w0, 1.0), Color(0.42, 0.34, 0.24, 0.22 * taper))
	# Tiny centered ink diamond jewel
	var cx := floorf(s.x * 0.5)
	var pts := PackedVector2Array([
		Vector2(cx, y - 2.0), Vector2(cx + 3.0, y + 0.5),
		Vector2(cx, y + 3.0), Vector2(cx - 3.0, y + 0.5),
	])
	_divider.draw_colored_polygon(pts, Color(0.66, 0.24, 0.17, 0.45))


func set_camp_context(new_daylight: Vector3, new_season: int, new_level: int, new_snow := 0.0, new_weather := 0) -> void:
	if is_instance_valid(vignette):
		vignette.set_camp_context(new_daylight, new_season, new_level, new_snow, new_weather)


func set_party_context(library: RefCounted, visuals: Array[String], journey_day := 1) -> void:
	if is_instance_valid(vignette) and vignette.has_method("set_party_context"):
		vignette.set_party_context(library, visuals, journey_day)


func present(reward: Dictionary) -> void:
	finish_animation()
	var seconds := maxi(0,int(reward.get("seconds",0)))
	entries.clear()
	if seconds>=5:entries=_read_entries(reward)
	_receipt_key = JSON.stringify([seconds,entries])
	var hours := seconds/3600
	var minutes := (seconds%3600)/60
	duration.text = "离营 %d 时 %d 分" % [hours,minutes] if hours>0 else ("离营 %d 分 %d 秒" % [minutes,seconds%60] if seconds>=5 else "刚刚启程")
	var has_rewards := not entries.is_empty()
	var has_rare := false
	for e in entries:
		if str(e.id) == "metals":
			has_rare = true
			break

	# Hand-stamped Edo vermilion Hanko seal ("库房朱印") instead of a SaaS green status badge!
	status.text = "已自动入账" if has_rewards else "暂无收益"
	status.add_theme_color_override("font_color", Color("9e3727") if has_rewards else Color("756858"))
	status.add_theme_font_size_override("font_size", 11)
	var seal_box := StyleBoxFlat.new()
	seal_box.bg_color = Color(0.66, 0.23, 0.17, 0.05) if has_rewards else Color(0.45, 0.39, 0.31, 0.04)
	seal_box.border_color = Color(0.66, 0.23, 0.17, 0.54) if has_rewards else Color(0.45, 0.39, 0.31, 0.36)
	seal_box.set_border_width_all(1)
	seal_box.set_corner_radius_all(1)
	seal_box.content_margin_left = 7.0
	seal_box.content_margin_right = 7.0
	seal_box.content_margin_top = 1.0
	seal_box.content_margin_bottom = 1.0
	status.add_theme_stylebox_override("normal", seal_box)
	status.tooltip_text = "收益已计入余额，查看记录不会重复领取。" if has_rewards else "当前没有新增的可结算产出。"

	# Restrained note: stay silent unless the 8-hour settlement cap was reached.
	var capped := has_rewards and seconds >= 8 * 3600
	note.text = "已达 8 小时结算上限" if capped else ""
	note.visible = capped
	$Empty/Message.text = "营火未熄，静候收获"
	if is_instance_valid(vignette):
		vignette.custom_minimum_size.y = 114.0 if entries.size() > 4 else (142.0 if has_rewards else 164.0)
		if vignette.has_method("set_loot_state"):
			vignette.set_loot_state(has_rewards, has_rare, entries.size())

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
		var amt_lbl: Label = card.get_node("Content/Amount")
		amt_lbl.text = _entry_text(entry)
		card.tooltip_text = str(entry.get("raw","")) if entry.has("raw") else "%s +%s" % [entry.name,_number(int(entry.amount))]
		amt_lbl.tooltip_text = card.tooltip_text
		UI.Typography.apply(amt_lbl, &"heading" if entries.size() > 6 else &"display")
		if entries.size() > 6:
			amt_lbl.add_theme_font_size_override("font_size", 16)
		else:
			amt_lbl.add_theme_font_size_override("font_size", 19)
		amt_lbl.add_theme_color_override("font_color", MINERAL_INK.get(key, UI.INK))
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
			other.append({"id":"extra_%d"%other.size(),"name":"其他收获","amount":0,"icon":"reward","raw":raw})
	for key in ORDER:
		if int(amounts.get(key,0))>0:
			result.append({"id":key,"name":ResourceText.NAMES[key],"amount":int(amounts[key]),"icon":UI.resource_symbol(key)})
	result.append_array(other)
	return result


func preferred_canvas_size() -> Vector2i:
	return Vector2i(500, 384) if entries.size() <= 2 else (Vector2i(528, 412) if entries.size() <= 4 else Vector2i(560, 440))


func _create_card(entry: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	var key := str(entry.id)
	card.name = key.capitalize()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var content := VBoxContainer.new()
	content.name = "Content"
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 1)
	card.add_child(content)
	var caption := VBoxContainer.new()
	caption.name = "Caption"
	caption.alignment = BoxContainer.ALIGNMENT_CENTER
	caption.add_theme_constant_override("separation", 2)
	content.add_child(caption)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.texture = UI.icon(str(entry.icon))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_child(icon)
	var title := Label.new()
	title.name = "Name"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.theme_type_variation = "CaptionLabel"
	caption.add_child(title)
	var amount := Label.new()
	amount.name = "Amount"
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if entry.has("raw"):amount.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(amount)
	_style_card(card, key)
	return card


func _style_card(card: PanelContainer, key: String) -> void:
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.set_meta("resource_key", key)
	# Transparent handmade paper specimen — ZERO gray rounded BI KPI rectangles!
	var open_tray := StyleBoxEmpty.new()
	open_tray.content_margin_left = 4.0
	open_tray.content_margin_right = 4.0
	open_tray.content_margin_top = 6.0
	open_tray.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", open_tray)
	card.focus_mode = Control.FOCUS_ALL
	card.mouse_entered.connect(func():
		_hovered_card = key
		card.queue_redraw())
	card.mouse_exited.connect(func():
		if _hovered_card == key:
			_hovered_card = ""
		card.queue_redraw())
	card.focus_entered.connect(card.queue_redraw)
	card.focus_exited.connect(card.queue_redraw)
	card.draw.connect(_draw_loot_medallion.bind(card, key))
	var name_lbl: Label = card.get_node("Content/Caption/Name")
	var amt_lbl: Label = card.get_node("Content/Amount")
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.add_theme_color_override("font_color", Color("7a6d5c"))
	name_lbl.add_theme_font_size_override("font_size", 11)
	amt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amt_lbl.add_theme_color_override("font_color", MINERAL_INK.get(key, UI.INK))


func _draw_loot_medallion(card: PanelContainer, key: String) -> void:
	var s := card.size
	if s.x < 24.0 or s.y < 24.0:
		return
	var hovered := _hovered_card == key
	var halo_col: Color = MINERAL_HALO.get(key, Color("b89660"))
	var cx := floorf(s.x * 0.5)
	var icon_cy := 19.0

	# Soft warm ink-wash highlight only on hover (feels tactile, never boxy)
	if hovered:
		card.draw_rect(Rect2(2.0, 2.0, s.x - 4.0, s.y - 4.0), Color(halo_col.r, halo_col.g, halo_col.b, 0.08))

	# Hand-painted mineral watercolor halo behind the 26px pixel artifact icon
	var r_outer := 17.0 if hovered else 15.5
	card.draw_circle(Vector2(cx, icon_cy), r_outer, Color(halo_col.r, halo_col.g, halo_col.b, 0.16 if hovered else 0.13))
	card.draw_circle(Vector2(cx, icon_cy), 11.0, Color(halo_col.r, halo_col.g, halo_col.b, 0.11))

	# Special subtle starlight sparkles around rare Mythril (秘银) or Gold (金币)
	if key == "metals":
		card.draw_rect(Rect2(cx + 13.0, icon_cy - 12.0, 2.0, 2.0), Color(0.28, 0.65, 0.64, 0.72))
		card.draw_rect(Rect2(cx - 15.0, icon_cy - 9.0, 2.0, 2.0), Color(0.28, 0.65, 0.64, 0.50))
	elif key == "gold":
		card.draw_rect(Rect2(cx + 13.0, icon_cy - 11.0, 2.0, 2.0), Color(0.84, 0.61, 0.22, 0.68))

	# Whisper-thin specimen flourish line under the tally
	var fw := minf(s.x * 0.42, 34.0)
	card.draw_rect(Rect2(cx - fw * 0.5, s.y - 2.0, fw, 1.0), Color(halo_col.r, halo_col.g, halo_col.b, 0.34 if hovered else 0.18))

	if card.has_focus():
		card.draw_rect(Rect2(Vector2.ZERO, s).grow(-1), Color("947957"), false, 1.0)


func _arrange_cards() -> void:
	var available := minf(size.x,maxf(0,get_window().get_visible_rect().size.x-72))
	var width := maxf(0,available-6*(rewards.columns-1))/rewards.columns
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
	if is_instance_valid(vignette):
		vignette.set_motion_enabled(enabled)
	if not enabled:finish_animation()


func _sync_visibility() -> void:
	if not is_visible_in_tree() or not get_window().visible:finish_animation()


func _entry_text(entry: Dictionary) -> String:
	return str(entry.raw) if entry.has("raw") else "+"+_display_amount(int(entry.amount))


func _display_amount(value: int) -> String:
	return ResourceText.compact_amount(value) if value>=1000000 else _number(value)


func _number(value: int) -> String:
	return ResourceText._exact_amount(maxi(0,value))
