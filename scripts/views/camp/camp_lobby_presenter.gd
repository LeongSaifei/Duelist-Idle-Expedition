extends RefCounted
## Reconciles the recruit row controls against the camp page projection.

const ResourceTooltip = preload("res://scripts/views/shared/resource_tooltip.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const Data = preload("res://scripts/models/game_data.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")

static func present(host: Control, presentation: Dictionary) -> void:
	if host.visitors == null or presentation.is_empty():
		return
	var rows: Array = presentation.get("lobby", [])
	host.present_courtyard_visitors(rows)
	var cost := int(presentation.get("lobby_cost", Data.LOBBY_REFRESH_COST))
	var free := bool(presentation.get("lobby_free", false))
	var swap_state: Dictionary = presentation.get("lobby_refresh", {})
	if host.swap != null:
		host.swap.text = GameText.camp_ui("camp_lobby_presenter.present.host_swap_text") if free else GameText.camp_ui("camp_lobby_presenter.present.host_swap_text_2") % CopyFormat.amount_short_exact(cost)
		UI.button_icon(host.swap,"refresh",16)
		host._style_wood_plaque_button(host.swap, false)
		host.swap.disabled = rows.is_empty() or not bool(swap_state.get("ok", false))
		var tooltip := ResourceTooltip.mark_amounts(str(swap_state.get("reason", ""))) if not bool(swap_state.get("ok", false)) \
			else CopyCatalog.help_tooltip("lobby_refresh_tip_fmt") % CopyFormat.amount_short_exact(cost)
		if int(presentation.roster_count) >= int(presentation.roster_limit):
			tooltip += CopyCatalog.HELP["lobby_full_roster_note"]
		ResourceTooltip.assign(host.swap, tooltip)
	var signature := JSON.stringify(rows)
	if signature == host.lobby_signature:
		# Candidate identity can stay unchanged while money or capacity changes.
		for index in rows.size():
			var action: Button = host.visitors.get_child(index).get_child(-1)
			_update_lobby_action(presentation, action, rows[index], int(presentation.get("recruit_cost", 0)))
		return
	var previous_rows: Array = []
	if not host.lobby_signature.is_empty():previous_rows = JSON.parse_string(host.lobby_signature)
	var changed_talents := {}
	for entry in rows:
		for previous in previous_rows:
			if str(entry.id)==str(previous.id) and entry.get("talent_tiers",{})!=previous.get("talent_tiers",{}):
				changed_talents[str(entry.id)] = true
	host.lobby_signature = signature
	for child in host.visitors.get_children():
		host.visitors.remove_child(child)
		child.queue_free()
	if rows.is_empty():
		var empty := Label.new()
		empty.text = GameText.camp_ui("camp_lobby_presenter.present.empty_text")
		empty.theme_type_variation = "CaptionLabel"
		empty.add_theme_color_override("font_color", UI.MUTED)
		host.visitors.add_child(empty)
		return
	var recruit_cost := int(presentation.get("recruit_cost", 0))
	for entry in rows:
		var card := _lobby_card(host, presentation, entry, recruit_cost)
		host.visitors.add_child(card)
		if changed_talents.has(str(entry.id)):
			var talent: Label = card.get_node("Identity/Talents")
			var original_text := talent.text
			talent.add_theme_color_override("font_color", UI.GREEN)
			talent.text += GameText.camp_ui("camp_lobby_presenter.present")
			if host.lobby_motion != null:host.lobby_motion.pulse(talent)
			var clear_highlight := Timer.new()
			clear_highlight.one_shot = true
			clear_highlight.wait_time = 2.5
			talent.add_child(clear_highlight)
			clear_highlight.timeout.connect(func():
				talent.text=original_text
				talent.add_theme_color_override("font_color", Color("665746"))
				clear_highlight.queue_free())
			clear_highlight.start()
	if host.active_drawer == "visitors" and host.recruit_drawer_open and not host.selected_candidate_id.is_empty():
		host.select_candidate(host.selected_candidate_id, false)


## 一张新人卡：左边是"这个人是谁 + 天赋三档"，右边是招募按钮。
## 天赋写成三档的名字（普通/良好/出众），不写小数点 —— 档位是离散的，
## 玩家要能一眼看出"这个人体质出众"，而不是去比 1.05 和 1.12。
static func _lobby_card(host: Control, presentation: Dictionary, entry: Dictionary, cost: int) -> Control:
	var hero: Dictionary = entry.get("hero", {})
	var candidate_id := str(entry.id)
	var card := HBoxContainer.new()
	card.set_meta("candidate_id", candidate_id)
	card.set_meta("selected", host.selected_candidate_id == candidate_id)
	card.custom_minimum_size = Vector2(0, 76)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.add_theme_constant_override("separation", 10)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			host.select_candidate(candidate_id)
			if host.lobby_audio != null:
				host.lobby_audio.play("paper", -16.0))
	card.draw.connect(func():
		var r := Rect2(Vector2.ZERO, card.size.floor())
		if r.size.x > 12.0 and r.size.y > 12.0:
			var is_sel := bool(card.get_meta("selected", false))
			# Pure borderless recessed tatami washi seat with vermilion selection cushion!
			card.draw_rect(r, Color("efe4c9") if is_sel else Color("e4d9c2"))
			card.draw_rect(Rect2(0.0, 0.0, r.size.x, 2.0), Color(0.28, 0.20, 0.12, 0.11))
			card.draw_rect(Rect2(0.0, r.size.y - 1.0, r.size.x, 1.0), Color(1.0, 0.99, 0.94, 0.56))
			card.draw_rect(Rect2(0.0, 3.0, 4.0 if is_sel else 2.5, maxf(4.0, r.size.y - 6.0)), Color("9e4232") if is_sel else Color("a88e6b")))
	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(4, 0)
	spacer_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(spacer_l)
	var visual := str(hero.get("visual_id",""))
	var inspect := Button.new()
	inspect.name = "Inspect"
	inspect.theme_type_variation = "QuietButton"
	inspect.custom_minimum_size = Vector2(56, 68)
	inspect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inspect.tooltip_text = GameText.tooltips("camp_lobby_presenter.lobby_card.inspect") % [hero.get("name",""),hero.get("job","")]
	inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	inspect.pressed.connect(host.inspect_requested.emit.bind(candidate_id))
	card.add_child(inspect)
	var actor := preload("res://scripts/views/shared/pixel_actor.gd").new()
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actor.ground_ratio = 0.92
	actor.preserve_relative_size = true
	actor.focus_idle_camera = true
	actor.max_display_size = Vector2(52.0, 62.0)
	actor.scale_step = 0.5
	actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inspect.add_child(actor)
	if host.character_library != null and not visual.is_empty():
		actor.set_visual(host.character_library, visual)
		actor.set_motion_enabled(host.motion_enabled)
	var text := VBoxContainer.new()
	text.name = "Identity"
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	text.add_theme_constant_override("separation", 2)
	card.add_child(text)
	var title := Label.new()
	var hero_name := String(hero.get("name", "?"))
	var hero_job := String(hero.get("job", ""))
	title.text = CopyFormat.meta(hero_name, hero_job) if not hero_job.is_empty() and hero_job != hero_name else hero_name
	title.tooltip_text = GameText.tooltips("camp_lobby_presenter.title.format") % [hero_job, hero.get("role", "")]
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.theme_type_variation = "SectionLabel"
	title.add_theme_color_override("font_color", Color("34291f"))
	text.add_child(title)
	var member_data: Dictionary = presentation.get("members", {}).get(str(entry.id), {})
	var mat_name := str(member_data.get("material_name", ""))
	if not mat_name.is_empty():
		var yield_line := Label.new()
		yield_line.text = GameText.camp_ui("camp_lobby_presenter.lobby_card.yield_line_text") % mat_name
		yield_line.theme_type_variation = "CaptionLabel"
		yield_line.add_theme_color_override("font_color", Color("8a5222"))
		text.add_child(yield_line)
	var tiers: Dictionary = entry.get("talent_tiers", {})
	var talent := Label.new()
	talent.name = "Talents"
	talent.text = GameText.camp_ui("camp_lobby_presenter.lobby_card.talent_text") % [
		String(tiers.get("hp", "")), String(tiers.get("atk", "")), String(tiers.get("spd", ""))]
	talent.theme_type_variation = "CaptionLabel"
	talent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	talent.add_theme_constant_override("line_spacing", 4)
	talent.add_theme_color_override("font_color", Color("665746"))
	var highlights: Array[String] = []
	for key in ["hp","atk","spd"]:
		if str(tiers.get(key,GameText.camp_ui("camp_lobby_presenter.lobby_card"))) != "普通":
			highlights.append({"hp":GameText.camp_ui("camp_lobby_presenter.lobby_card.hp"),"atk":GameText.camp_ui("camp_lobby_presenter.lobby_card.atk"),"spd":GameText.camp_ui("camp_lobby_presenter.lobby_card.spd")}[key]+str(tiers[key]))
	talent.tooltip_text = talent.text
	talent.mouse_filter = Control.MOUSE_FILTER_PASS
	talent.text = CopyFormat.join_meta(highlights) if not highlights.is_empty() else GameText.camp_ui("camp_lobby_presenter.lobby_card.talent_text_2")
	text.add_child(talent)
	var availability := Label.new()
	availability.theme_type_variation = "CaptionLabel"
	availability.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	availability.add_theme_constant_override("line_spacing", 4)
	availability.add_theme_color_override("font_color", Color("b03f2c"))
	text.add_child(availability)
	var action := Button.new()
	action.name = "Recruit"
	action.set_meta("availability_label",availability)
	action.theme_type_variation = &"CaptionButton"
	action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	action.custom_minimum_size = Vector2(96, 32)
	action.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.button_icon(action,"coin",16)
	_update_lobby_action(presentation, action, entry, cost)
	# 招募就是普通的 recruit 动作，走的是同一条 _perform 通路，不另开一套规则。
	action.pressed.connect(func(): host.recruit_requested.emit(String(entry.get("id", ""))))
	card.add_child(action)
	return card


static func _update_lobby_action(presentation: Dictionary, action: Button, entry: Dictionary, cost: int) -> void:
	var id := str(entry.get("id", ""))
	var offer: Dictionary = presentation.get("members", {}).get(id, {}).get("actions", {}).get("recruit", {})
	var unlocked := bool(entry.get("unlocked", false))
	action.text = GameText.camp_ui("camp_lobby_presenter.update_lobby_action.action_text") % CopyFormat.amount_short_exact(int(offer.get("cost", cost))) if unlocked else GameText.camp_ui("camp_lobby_presenter.update_lobby_action.action_text_2")
	action.disabled = not bool(offer.get("ok", false))
	if not action.disabled:
		UI.style_estate_seal_button(action, 10.0, 4.0)
	else:
		UI.style_estate_button(action, 10.0, 4.0)
	if action.disabled:
		action.tooltip_text = str(offer.get("reason", entry.get("unlock_text", GameText.tooltips("camp_lobby_presenter.update_lobby_action.action"))))
	else:
		action.tooltip_text = CopyCatalog.HELP["member_joined_tip_fmt"] % str(entry.get("hero", {}).get("name", ""))
	if action.has_meta("availability_label"):
		var explanation: Label = action.get_meta("availability_label")
		var shared_capacity := int(presentation.roster_count)>=int(presentation.roster_limit)
		var shared_gold := int(presentation.get("gold",0))<int(presentation.get("recruit_cost",0))
		explanation.text = action.tooltip_text.replace("营火",GameText.tooltips("camp_lobby_presenter.update_lobby_action.explanation_text"))
		explanation.visible = action.disabled and (not unlocked or (not shared_capacity and not shared_gold))
