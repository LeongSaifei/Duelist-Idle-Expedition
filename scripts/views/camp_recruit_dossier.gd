extends PanelContainer
## Zero-Duplication Lacquer Folding Dossier ("漆木折帖") for the Japanese Tea House ("招贤茶寮"):
## - Deletes duplicate hero portrait (the live standing candidate in the tea house IS the sole visual star)
## - Deletes duplicate "招贤帖" title & "入帐锁定" boilerplate
## - Presents each talent once via tactile ink-scale gauge + single concise readout ("+5%" / "标准" / "-3%")
## - Bottom physical vermilion square-seal stamp action button ("聘 · 150" / "满员" / "金币不足")

signal recruit_requested(hero_id: String)
signal expansion_requested
signal material_requested(resource_id: String)
signal cycle_requested(direction: int)
signal close_requested

const UI = preload("res://scripts/views/ui_theme.gd")
const ResourceText = preload("res://scripts/views/resource_text.gd")
const CraftButtons = preload("res://scripts/views/camp_craft_buttons.gd")

const INK := Color("34291f")
const SAND := Color("5e4e3d")
const MUTED := Color("756552")
const GOLD := Color("8d5424")
const ALERT := Color("b03f2c")
const GREEN := Color("466b43")
const IVORY := Color("fbf1dc")
const WARM_SUB := Color("d4bfa0")

var character_library: RefCounted
var motion_enabled := true
var current_id := ""
var _full_redirect := false
var _last_talents := {}
var _talent_flash_tweens: Array[Tween] = []

var _name_label: Label
var _role_label: Label
var _close_btn: Button
var _mat_pill: PanelContainer
var _material_icon: TextureRect
var _material_label: Label
var _mat_new_badge: Label
var _current_material_id := ""
var _stat_values := {}
var _talent_rows: VBoxContainer
var _recruit_btn: Button


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_requested.emit(-1)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_requested.emit(1)
			accept_event()


func _ready() -> void:
	add_theme_stylebox_override("panel", UI.padded_ornament("3b291cf7", "8c6645", 10.0, 10.0, "panel", false, "wood_drawer"))

	var root_col := VBoxContainer.new()
	root_col.name = "DrawerColumn"
	root_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_col.add_theme_constant_override("separation", 8)
	add_child(root_col)

	# 1. Single-Frame Walnut Header directly on the outer lacquer folder (zero nested inner plaque box!)
	var header_pad := MarginContainer.new()
	header_pad.name = "HeaderPlaque"
	header_pad.add_theme_constant_override("margin_left", 6)
	header_pad.add_theme_constant_override("margin_right", 2)
	header_pad.add_theme_constant_override("margin_top", 2)
	header_pad.add_theme_constant_override("margin_bottom", 2)
	root_col.add_child(header_pad)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 8)
	header_pad.add_child(hdr_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	hdr_row.add_child(title_col)

	_name_label = Label.new()
	_name_label.name = "HeroName"
	_name_label.theme_type_variation = "HeadingLabel"
	_name_label.add_theme_font_size_override("font_size", 19)
	_name_label.add_theme_color_override("font_color", IVORY)
	title_col.add_child(_name_label)

	_role_label = Label.new()
	_role_label.name = "HeroRole"
	_role_label.theme_type_variation = "CaptionLabel"
	_role_label.add_theme_font_size_override("font_size", 12)
	_role_label.add_theme_color_override("font_color", WARM_SUB)
	title_col.add_child(_role_label)

	_close_btn = Button.new()
	_close_btn.name = "CloseDrawer"
	_close_btn.theme_type_variation = "CaptionLabel"
	_close_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_close_btn.custom_minimum_size = Vector2(26, 26)
	_close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.set_meta("ui_custom_audio", true)
	_close_btn.text = "×"
	_close_btn.tooltip_text = "收起（Esc）"
	_close_btn.add_theme_font_size_override("font_size", 15)
	CraftButtons.style_quiet_close(_close_btn)
	_close_btn.pressed.connect(func(): close_requested.emit())
	hdr_row.add_child(_close_btn)

	# 2. Recessed Warm Washi Inlay Sheet (Material Strip + 4 Stat Cells + 3 Ink-Scale Talent Bars)
	var inlay := PanelContainer.new()
	inlay.name = "WashiSheet"
	inlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inlay.add_theme_stylebox_override("panel", UI.padded_ornament("f3ebd7", "9c734b", 12.0, 11.0, "panel", false, "washi_inlay"))
	root_col.add_child(inlay)

	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	inlay.add_child(body)

	# 2a. Interactive Material Production Strip (click to jump straight to that shelf in Storehouse!)
	_mat_pill = PanelContainer.new()
	_mat_pill.name = "MaterialStrip"
	_mat_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_mat_pill.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mat_pill.add_theme_stylebox_override("panel", UI.padded_ornament("e7dbc3", "966e46", 10.0, 6.0, "panel", false, "bamboo_slot"))
	_mat_pill.mouse_entered.connect(func():
		_mat_pill.add_theme_stylebox_override("panel", UI.padded_ornament("efe4cc", "b08354", 10.0, 6.0, "panel", false, "bamboo_slot")))
	_mat_pill.mouse_exited.connect(func():
		_mat_pill.add_theme_stylebox_override("panel", UI.padded_ornament("e7dbc3", "966e46", 10.0, 6.0, "panel", false, "bamboo_slot")))
	_mat_pill.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not _current_material_id.is_empty():
			material_requested.emit(_current_material_id))
	body.add_child(_mat_pill)

	var mat_row := HBoxContainer.new()
	mat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_row.add_theme_constant_override("separation", 7)
	_mat_pill.add_child(mat_row)

	_material_icon = UI.icon_rect("", 18)
	mat_row.add_child(_material_icon)

	_material_label = Label.new()
	_material_label.theme_type_variation = "CaptionLabel"
	_material_label.add_theme_font_size_override("font_size", 12)
	_material_label.add_theme_color_override("font_color", GOLD)
	_material_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_material_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat_row.add_child(_material_label)

	_mat_new_badge = Label.new()
	_mat_new_badge.name = "NewProductionTag"
	_mat_new_badge.text = "新产"
	_mat_new_badge.theme_type_variation = "CaptionLabel"
	_mat_new_badge.add_theme_font_size_override("font_size", 11)
	_mat_new_badge.add_theme_color_override("font_color", Color("9e4232"))
	_mat_new_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat_new_badge.visible = false
	mat_row.add_child(_mat_new_badge)

	# 2b. 4 Compact Stat Cells (生命 / 攻击 / 防御 / 攻速)
	var stat_grid := GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 8)
	stat_grid.add_theme_constant_override("v_separation", 7)
	body.add_child(stat_grid)

	for spec in [
		{"key": "hp", "label": "生命", "icon": "health"},
		{"key": "atk", "label": "攻击", "icon": "weapon"},
		{"key": "def", "label": "护甲", "icon": "defense"},
		{"key": "spd", "label": "攻速", "icon": "speed"},
	]:
		var tile := PanelContainer.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.add_theme_stylebox_override("panel", UI.padded_ornament("e7dbc3", "966e46", 9.0, 5.0, "panel", false, "bamboo_slot"))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		tile.add_child(row)
		row.add_child(UI.icon_rect(String(spec.icon), 16))
		var cap := Label.new()
		cap.text = String(spec.label)
		cap.theme_type_variation = "CaptionLabel"
		cap.add_theme_color_override("font_color", SAND)
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(cap)
		var val := Label.new()
		val.theme_type_variation = "SectionLabel"
		val.add_theme_color_override("font_color", INK)
		row.add_child(val)
		_stat_values[String(spec.key)] = val
		stat_grid.add_child(tile)

	# 2c. 3 Tactile Ink-Scale Talent Bars (体质 / 力量 / 敏捷) — single concise readout per stat!
	var t_lbl := Label.new()
	t_lbl.text = "天赋"
	t_lbl.theme_type_variation = "SectionLabel"
	t_lbl.add_theme_color_override("font_color", UI.SEAL)
	t_lbl.tooltip_text = "招募后锁定"
	body.add_child(t_lbl)

	var talent_tray := PanelContainer.new()
	talent_tray.add_theme_stylebox_override("panel", UI.padded_ornament("e9dec6", "966e46", 10.0, 8.0, "panel", false, "bamboo_slot"))
	body.add_child(talent_tray)

	_talent_rows = VBoxContainer.new()
	_talent_rows.add_theme_constant_override("separation", 7)
	talent_tray.add_child(_talent_rows)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(spacer)

	# 3. Single-Frame Bottom Seal Area directly on the walnut folder (zero nested bottom ledge box!)
	var action_pad := MarginContainer.new()
	action_pad.name = "ActionLedge"
	action_pad.add_theme_constant_override("margin_top", 5)
	action_pad.add_theme_constant_override("margin_bottom", 1)
	root_col.add_child(action_pad)

	_recruit_btn = Button.new()
	_recruit_btn.name = "RecruitButton"
	_recruit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_recruit_btn.custom_minimum_size = Vector2(188, 40)
	_recruit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_recruit_btn.set_meta("ui_custom_feedback", true)
	_recruit_btn.set_meta("ui_custom_audio", true)
	CraftButtons.style_teahouse_seal(_recruit_btn)
	_recruit_btn.pressed.connect(func():
		if _full_redirect:
			expansion_requested.emit()
		elif not current_id.is_empty():
			recruit_requested.emit(current_id))
	action_pad.add_child(_recruit_btn)


func is_full_redirect() -> bool:
	return _full_redirect


func _style_wood_redirect_button(button: Button) -> void:
	CraftButtons.style_wood_redirect(button)


func _style_seal_stamp_button(button: Button) -> void:
	CraftButtons.style_teahouse_seal(button)


func set_character_library(source: RefCounted) -> void:
	character_library = source


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled


func present_candidate(snapshot: Dictionary, hero_id: String) -> void:
	var members: Dictionary = snapshot.get("members", {})
	var data: Dictionary = members.get(hero_id, {})
	if hero_id.is_empty() or data.is_empty() or bool(data.get("owned", false)):
		current_id = ""
		_full_redirect = false
		return

	var same_hero := (current_id == hero_id)
	var prev_t: Dictionary = _last_talents.get(hero_id, {}) if same_hero else {}
	current_id = hero_id
	var hero: Dictionary = data.get("hero", {})
	var stats: Dictionary = data.get("stats", {})
	var talent: Dictionary = data.get("talent", {})
	var recruit_cmd: Dictionary = data.get("actions", {}).get("recruit", {})

	var h_name := String(hero.get("name", "?"))
	var h_job := String(hero.get("job", ""))
	var h_role := String(hero.get("role", ""))
	_name_label.text = h_name
	_role_label.text = "%s · %s" % [h_job, h_role] if not h_role.is_empty() else h_job

	var mat_id := String(data.get("material", "wood"))
	var mat_name := String(data.get("material_name", "木材"))
	_current_material_id = mat_id
	_material_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_material_icon.texture = UI.icon(UI.resource_symbol(mat_id))
	_material_label.text = "产出 · %s" % mat_name
	var mat_stock := int(snapshot.get(mat_id, 0))
	var mat_income := 0
	var mat_period := 90
	for mrow in snapshot.get("material_rows", []):
		if String(mrow.get("id", "")) == mat_id:
			mat_stock = int(mrow.get("amount", mat_stock))
			mat_income = int(mrow.get("income", 0))
			mat_period = maxi(1, int(mrow.get("period", 90)))
			break
	if _mat_new_badge != null:
		_mat_new_badge.visible = (mat_id != "wood" and mat_income <= 0)
	if _mat_pill != null:
		var status_str := "未开启产出" if (mat_id != "wood" and mat_income <= 0) else ("每 %d 秒 +%d" % [mat_period, mat_income] if mat_income > 0 else "基础产出")
		_mat_pill.tooltip_text = "%s · 库存 %s（%s）\n点击前往库房" % [mat_name, ResourceText._exact_amount(mat_stock), status_str]

	_stat_values["hp"].text = str(int(stats.get("hp", 0)))
	_stat_values["atk"].text = str(int(stats.get("atk", 0)))
	_stat_values["def"].text = str(int(stats.get("def", 0)))
	_stat_values["spd"].text = "%.2f 秒" % float(stats.get("interval", 1.5))

	for tw in _talent_flash_tweens:
		if tw != null:
			tw.kill()
	_talent_flash_tweens.clear()
	for child in _talent_rows.get_children():
		child.queue_free()
	var next_t := {}
	for spec in [["hp", "体质"], ["atk", "力量"], ["spd", "敏捷"]]:
		var key: String = spec[0]
		var val := float(talent.get(key, 1.0))
		next_t[key] = val
		var changed := same_hero and prev_t.has(key) and not is_equal_approx(float(prev_t[key]), val)
		var row := HBoxContainer.new()
		row.name = "TalentRow_" + key
		row.add_theme_constant_override("separation", 8)

		var cap := Label.new()
		cap.text = spec[1]
		cap.theme_type_variation = "CaptionLabel"
		cap.add_theme_color_override("font_color", SAND)
		cap.custom_minimum_size = Vector2(36, 0)
		row.add_child(cap)

		# Tactile centered ink-scale gauge (0.85 .. 1.15, center tick = 1.00)
		var bar := Control.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(96, 10)
		var bar_col := _talent_color(val)
		bar.draw.connect(func():
			var bs := bar.size
			var cy := floorf(bs.y * 0.5)
			var mid_x := floorf(bs.x * 0.5)
			bar.draw_rect(Rect2(0.0, cy - 2.0, bs.x, 4.0), Color("d5c6a8"))
			bar.draw_rect(Rect2(mid_x - 1.0, cy - 4.0, 2.0, 8.0), Color("8a765c"))
			var delta_n := clampf((val - 1.0) / 0.15, -1.0, 1.0)
			if absf(delta_n) > 0.03:
				var fill_w := maxf(4.0, absf(delta_n) * (bs.x * 0.48))
				var fx := mid_x if delta_n > 0.0 else (mid_x - fill_w)
				bar.draw_rect(Rect2(fx, cy - 2.0, fill_w, 4.0), bar_col))
		row.add_child(bar)

		# ONE single crisp readout: "+5%" / "标准" / "-3%" (zero triple redundancy!)
		var pct := "%+.0f%%" % ((val - 1.0) * 100.0) if not is_equal_approx(val, 1.0) else "标准"
		var readout := Label.new()
		readout.text = pct
		readout.theme_type_variation = "CaptionLabel"
		readout.add_theme_color_override("font_color", bar_col)
		readout.custom_minimum_size = Vector2(44, 0)
		readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		readout.tooltip_text = "%s倍率 ×%.2f（招募后锁定）" % [spec[1], val]
		row.add_child(readout)
		_talent_rows.add_child(row)
		if changed and motion_enabled and is_visible_in_tree():
			row.modulate = Color(1.32, 1.18, 0.72, 1.0)
			var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(row, "modulate", Color.WHITE, 0.72)
			_talent_flash_tweens.append(tw)
	_last_talents[hero_id] = next_t

	var can_recruit := bool(recruit_cmd.get("ok", false))
	var reason := String(recruit_cmd.get("reason", ""))
	var gold_cost := int(recruit_cmd.get("cost", snapshot.get("recruit_cost", 0)))
	var base_cost := int(snapshot.get("recruit_base_cost", gold_cost))
	var disc_rate := float(snapshot.get("recruit_discount", 0.0))
	var disc_title := String(snapshot.get("recruit_discount_title", ""))
	var has_discount := disc_rate > 0.005 and gold_cost < base_cost
	var disc_note := ("（%s −%d%%，原价 %s 金）" % [
		disc_title if not disc_title.is_empty() else "时令折扣",
		roundi(disc_rate * 100.0),
		ResourceText._exact_amount(base_cost),
	]) if has_discount else ""
	var roster_full := int(snapshot.get("roster_count", 0)) >= int(snapshot.get("roster_limit", 0))
	var poor := int(snapshot.get("gold", 0)) < gold_cost

	_full_redirect = (not can_recruit) and roster_full
	if can_recruit:
		_style_seal_stamp_button(_recruit_btn)
		_recruit_btn.disabled = false
		_recruit_btn.text = ("招募 · %s 折" % ResourceText._exact_amount(gold_cost)) if has_discount else ("招募 · %s" % ResourceText._exact_amount(gold_cost))
		_recruit_btn.tooltip_text = "花费 %s 金币招募 %s%s（产出 %s）" % [ResourceText._exact_amount(gold_cost), h_name, disc_note, mat_name]
	elif _full_redirect:
		_style_wood_redirect_button(_recruit_btn)
		_recruit_btn.disabled = false
		_recruit_btn.icon = null
		_recruit_btn.text = "去扩建 ›"
		_recruit_btn.tooltip_text = "名额已满 · 前往主殿扩建"
	else:
		_style_seal_stamp_button(_recruit_btn)
		_recruit_btn.disabled = true
		_recruit_btn.icon = null
		if poor:
			var gap := maxi(1, gold_cost - int(snapshot.get("gold", 0)))
			_recruit_btn.text = "缺 %s 金" % ResourceText.compact_amount(gap)
		else:
			_recruit_btn.text = "暂不可招"
		_recruit_btn.tooltip_text = reason if not reason.is_empty() else _recruit_btn.text


static func _talent_color(value: float) -> Color:
	if value >= 1.12:
		return GOLD
	if value > 1.005:
		return GREEN
	if value < 0.995:
		return ALERT
	return MUTED
