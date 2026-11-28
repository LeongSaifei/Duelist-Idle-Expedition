extends PanelContainer
## 远征页「极简竖排和纸油笺浮层」：
## 彻底取代原生灰框下拉菜单，贴右下药油钮正上方轻盈浮现：
## - 无外描边暖米和纸 + 队色 3px 顶眉 + 柔和 AO 投影；
## - 竖排 4 款专属像素药瓶行（32×32 像素药瓶 + 药名 + 一句增益 + 库存/生效余场）；
## - 单击立即涂抹生效（自动保存），底行附「前往锻坊熬制 →」，点空白或 Esc 自动收起。

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal oil_apply_requested(oil_id: String, team: int)
signal forge_requested(station_key: String)
signal sound_requested(kind: String, volume_db: float)
signal closed

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const ItemIcons = preload("res://scripts/views/shared/item_icons.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

const TEAM_COLORS: Array[Color] = [Color("b43726"), Color("2e5673")]

var _selected_team := 0
var _motion_enabled := true
var _open_tween: Tween

var team_icon: TextureRect
var title_label: Label
var active_status_label: Label
var rows_box: VBoxContainer
var forge_link_button: Button


func _init() -> void:
	name = "ExpeditionOilSlip"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(296, 0)
	var sheet := UI.flat_box({
		"bg_color": Color("f6f0e2", 0.97),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"shadow_size": 14,
		"shadow_offset": Vector2(0, 5),
		"shadow_color": Color(0.10, 0.07, 0.04, 0.26),
		"content_margin_left": 12,
		"content_margin_right": 12,
		"content_margin_top": 12,
		"content_margin_bottom": 10,
	})
	add_theme_stylebox_override("panel", sheet)
	draw.connect(_draw_slip_chrome)
	_build()


func _draw_slip_chrome() -> void:
	var s := size
	if s.x < 24.0 or s.y < 24.0:
		return
	draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.44))
	var brow: Color = TEAM_COLORS[clampi(_selected_team, 0, TEAM_COLORS.size() - 1)]
	draw_rect(Rect2(0.0, 0.0, s.x, 3.0), brow)
	draw_rect(Rect2(0.0, 3.0, s.x, 1.0), Color(1.0, 0.99, 0.95, 0.78))
	draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(0.36, 0.27, 0.16, 0.14))


func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)

	team_icon = UI.texture_rect(MapChrome.team_banner_texture(0, true), 16)
	team_icon.custom_minimum_size = Vector2(16, 16)
	head.add_child(team_icon)

	title_label = Label.new()
	title_label.text = GameText.battle_ui("expedition_oil_popover.build.title_label_text")
	UI.Typography.apply(title_label, &"heading")
	title_label.add_theme_font_size_override("font_size", 13)
	title_label.add_theme_color_override("font_color", UI.INK)
	head.add_child(title_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	active_status_label = Label.new()
	active_status_label.text = ""
	active_status_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.Typography.apply(active_status_label, &"caption")
	active_status_label.add_theme_font_size_override("font_size", 10)
	active_status_label.add_theme_color_override("font_color", UI.MUTED)
	head.add_child(active_status_label)

	var rule_top := ColorRect.new()
	rule_top.color = Color("9c8668", 0.20)
	rule_top.custom_minimum_size = Vector2(0, 1)
	rule_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule_top)

	rows_box = VBoxContainer.new()
	rows_box.name = "OilSlipRows"
	rows_box.add_theme_constant_override("separation", 5)
	col.add_child(rows_box)

	var rule_bot := ColorRect.new()
	rule_bot.color = Color("9c8668", 0.18)
	rule_bot.custom_minimum_size = Vector2(0, 1)
	rule_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule_bot)

	forge_link_button = Button.new()
	forge_link_button.name = "OilSlipForgeButton"
	forge_link_button.text = GameText.battle_ui("expedition_oil_popover.build.forge_link_button_text")
	forge_link_button.focus_mode = Control.FOCUS_NONE
	forge_link_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	forge_link_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	forge_link_button.custom_minimum_size = Vector2(0, 24)
	UI.Typography.apply(forge_link_button, &"caption")
	forge_link_button.add_theme_font_size_override("font_size", 11)
	forge_link_button.add_theme_color_override("font_color", Color("6b563c"))
	forge_link_button.add_theme_color_override("font_hover_color", UI.INK)
	forge_link_button.add_theme_color_override("font_pressed_color", UI.SEAL)
	var fn := StyleBoxEmpty.new()
	var fh := UI.make_box(Color("e5d8bc", 0.56), Color.TRANSPARENT, 2)
	forge_link_button.add_theme_stylebox_override("normal", fn)
	forge_link_button.add_theme_stylebox_override("hover", fh)
	forge_link_button.add_theme_stylebox_override("pressed", fh)
	forge_link_button.add_theme_stylebox_override("focus", fh)
	forge_link_button.pressed.connect(func():
		close()
		forge_requested.emit("oils"))
	col.add_child(forge_link_button)


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled


func present(forge_snap: Dictionary, selected_team: int) -> void:
	_selected_team = clampi(selected_team, 0, TEAM_COLORS.size() - 1)
	team_icon.texture = MapChrome.team_banner_texture(_selected_team, true)
	var tname := Glossary.team_name(_selected_team)
	title_label.text = GameText.battle_ui("expedition_oil_popover.present.title_label_text") % tname
	title_label.add_theme_color_override("font_color", TEAM_COLORS[_selected_team])

	var team_oils: Array = forge_snap.get("team_oils", [])
	var cur: Dictionary = team_oils[_selected_team] if _selected_team < team_oils.size() else {}
	var active_id := String(cur.get("id", ""))
	var active_charges := int(cur.get("charges", 0))
	if not active_id.is_empty() and active_charges > 0:
		active_status_label.text = GameText.battle_ui("expedition_formation_presenter.refresh_team_oil_button.lbl_txt") % active_charges
		active_status_label.add_theme_color_override("font_color", UI.GREEN)
	else:
		active_status_label.text = ""

	for child in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()

	var oils: Array = forge_snap.get("oils", [])
	for raw in oils:
		if not raw is Dictionary:
			continue
		rows_box.add_child(_build_oil_row(raw, active_id, active_charges))
	queue_redraw()


func _build_oil_row(entry: Dictionary, active_id: String, active_charges: int) -> Button:
	var oid := String(entry.get("id", ""))
	var oname := String(entry.get("name", oid))
	var eff := String(entry.get("effect_text", entry.get("subtitle", "")))
	var stock := int(entry.get("stock", 0))
	var accent := Color(String(entry.get("accent", "8f6b43")))
	var apply_offers: Array = entry.get("apply_actions", [])
	var offer: Dictionary = apply_offers[_selected_team] if _selected_team < apply_offers.size() and apply_offers[_selected_team] is Dictionary else {}
	var ok := bool(offer.get("ok", false))
	var reason := String(offer.get("reason", ""))
	var is_active := (oid == active_id and active_charges > 0)

	var btn := Button.new()
	btn.name = "OilRow_" + oid
	btn.custom_minimum_size = Vector2(272, 44)
	btn.focus_mode = Control.FOCUS_NONE
	btn.disabled = not ok
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if ok else Control.CURSOR_ARROW
	btn.tooltip_text = (GameText.tooltips("expedition_oil_popover.build_oil_row.btn") % [oname, stock, eff, Glossary.team_name(_selected_team)]) if ok else (GameText.tooltips("expedition_oil_popover.btn.format") % [oname, eff, reason if not reason.is_empty() else GameText.tooltips("expedition_oil_popover.build_oil_row.btn_2")])

	var norm := UI.flat_box({
		"bg_color": Color("edf1e3") if is_active else (Color("f0e7d4") if ok else Color("eee7d8", 0.62)),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 7,
		"content_margin_right": 9,
		"content_margin_top": 4,
		"content_margin_bottom": 4,
	})
	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = Color("faf4e6") if ok else norm.bg_color
	hov.shadow_size = 4 if ok else 0
	hov.shadow_offset = Vector2(0, 1)
	hov.shadow_color = Color(0.14, 0.10, 0.06, 0.14)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("disabled", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("focus", hov)

	btn.draw.connect(func():
		var bs := btn.size
		if bs.y < 10.0:
			return
		var bar_col := UI.GREEN if is_active else (accent if ok else accent.lerp(Color("9a9082"), 0.65))
		btn.draw_rect(Rect2(0.0, 5.0, 2.5, bs.y - 10.0), bar_col))

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.offset_top = 4
	row.offset_bottom = -4
	row.add_theme_constant_override("separation", 8)
	btn.add_child(row)

	# 左侧专属像素药瓶图章
	var flask_wrap := PanelContainer.new()
	flask_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flask_wrap.custom_minimum_size = Vector2(32, 32)
	flask_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fbox := UI.flat_box({
		"bg_color": Color("e5dac0") if ok or is_active else Color("e8e1d2", 0.72),
		"corner_radius_top_left": 3, "corner_radius_top_right": 3,
		"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
		"content_margin_left": 2,
		"content_margin_top": 2,
		"content_margin_right": 2,
		"content_margin_bottom": 2,
	})
	flask_wrap.add_theme_stylebox_override("panel", fbox)
	row.add_child(flask_wrap)

	var flask := TextureRect.new()
	flask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flask.texture = ItemIcons.texture("oil_" + oid)
	flask.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flask.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	flask.custom_minimum_size = Vector2(26, 26)
	flask.modulate = Color.WHITE if (ok or is_active) else Color(0.70, 0.66, 0.60, 0.72)
	flask_wrap.add_child(flask)

	# 中部：药名 + 生效标 + 一句增益
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 1)
	row.add_child(info)

	var top_line := HBoxContainer.new()
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.add_theme_constant_override("separation", 5)
	info.add_child(top_line)

	var name_lbl := Label.new()
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl.text = oname
	UI.Typography.apply(name_lbl, &"heading")
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", UI.INK if (ok or is_active) else Color("8a7e6e"))
	top_line.add_child(name_lbl)

	if is_active:
		var act_lbl := Label.new()
		act_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		act_lbl.text = GameText.battle_ui("expedition_oil_popover.build_oil_row.act_lbl_text")
		UI.Typography.apply(act_lbl, &"caption")
		act_lbl.add_theme_font_size_override("font_size", 9)
		act_lbl.add_theme_color_override("font_color", UI.GREEN)
		top_line.add_child(act_lbl)

	var eff_lbl := Label.new()
	eff_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eff_lbl.text = eff
	eff_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.Typography.apply(eff_lbl, &"caption")
	eff_lbl.add_theme_font_size_override("font_size", 10)
	eff_lbl.add_theme_color_override("font_color", UI.MUTED if (ok or is_active) else Color("9b9080"))
	info.add_child(eff_lbl)

	# 右侧：等宽库存数
	var stock_lbl := Label.new()
	stock_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stock_lbl.text = ("×%d" % stock) if stock > 0 else "0"
	stock_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.Typography.apply(stock_lbl, &"caption")
	stock_lbl.add_theme_font_size_override("font_size", 11)
	stock_lbl.add_theme_color_override("font_color", accent if stock > 0 else Color("a39888"))
	row.add_child(stock_lbl)

	btn.pressed.connect(func():
		sound_requested.emit("oil_apply", -15.0)
		oil_apply_requested.emit(oid, _selected_team)
		close())
	return btn


func open_above(anchor_ctrl: Control, forge_snap: Dictionary, selected_team: int) -> void:
	present(forge_snap, selected_team)
	visible = true
	reset_size()
	call_deferred("_place_above", anchor_ctrl)
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	if _motion_enabled and is_inside_tree():
		modulate.a = 0.0
		_open_tween = TweenSlots.restart_tween(self, &"open_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.12)
	else:
		modulate.a = 1.0


func _place_above(anchor_ctrl: Control) -> void:
	if not visible or not is_instance_valid(anchor_ctrl):
		return
	var parent_ctrl := get_parent() as Control
	if parent_ctrl == null:
		return
	reset_size()
	var sz := get_combined_minimum_size()
	size = Vector2(maxf(296.0, sz.x), sz.y)
	var p_rect := parent_ctrl.get_global_rect()
	var a_rect := anchor_ctrl.get_global_rect()
	var target_x := (a_rect.get_center().x - p_rect.position.x) - size.x * 0.5
	var max_x := maxf(12.0, p_rect.size.x - size.x - 16.0)
	var x := clampf(target_x, 12.0, max_x)
	var y := maxf(12.0, (a_rect.position.y - p_rect.position.y) - size.y - 10.0)
	position = Vector2(roundf(x), roundf(y))


func close() -> void:
	if not visible:
		return
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	visible = false
	closed.emit()
