extends PanelContainer
## 远征页「和纸行装签浮层」：
## 取代原生灰框 PopupMenu，贴右下行军布囊正上方轻盈浮现：
## - 与药油签同源的竹木卷轴杆、暖米和纸纤维、队色丝绳结与火漆小印；
## - 竖排 3 件行军物资（测风羽 / 救伤药包 / 花见食盒），显示可用余量与预备/撤下钮；
## - 仅在开战实际消耗测风羽探明本关后，于底部展开「本关已探明部署」波次与出生格坐标。

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const UIIcons = preload("res://scripts/views/shared/ui_icons.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const HudSpecs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const WASHI_TEX = preload("res://assets/ui/textures/washi_paper.png")
const WALNUT_TEX = preload("res://assets/ui/textures/walnut_grain.png")

signal supply_use_requested(payload: String)
signal sound_requested(kind: String, volume_db: float)
signal closed

const TEAM_COLORS: Array[Color] = [Color("b43726"), Color("2e5673")]
const SLIP_WIDTH := 368.0
const ITEM_DEFS := [
	{"id": "wind_reading_feather", "field": "scout"},
	{"id": "field_medkit", "field": "medkit"},
	{"id": "hanami_bento", "field": "bento"},
]

var _selected_team := 0
var _motion_enabled := true
var _open_tween: Tween
var _last_anchor: Control

var team_icon: TextureRect
var title_label: Label
var sub_label: Label
var rows_box: VBoxContainer
var scout_box: VBoxContainer


func _init() -> void:
	name = "ExpeditionSupplySlip"
	visible = false
	clip_contents = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(SLIP_WIDTH, 0)
	var sheet_pad := StyleBoxEmpty.new()
	sheet_pad.content_margin_left = 14.0
	sheet_pad.content_margin_right = 14.0
	sheet_pad.content_margin_top = 18.0
	sheet_pad.content_margin_bottom = 16.0
	add_theme_stylebox_override("panel", sheet_pad)
	draw.connect(_draw_slip_chrome)
	_build()


func _draw_slip_chrome() -> void:
	var s := size
	if s.x < 24.0 or s.y < 36.0:
		return
	var paper_rect := Rect2(2.0, 6.0, s.x - 4.0, s.y - 11.0)
	draw_rect(Rect2(paper_rect.position + Vector2(2.0, 5.0), paper_rect.size), Color(0.08, 0.05, 0.02, 0.28))
	draw_rect(Rect2(paper_rect.position + Vector2(1.0, 2.0), paper_rect.size), Color(0.10, 0.07, 0.04, 0.16))
	draw_rect(paper_rect, Color("f3ead5", 0.98))
	draw_texture_rect(WASHI_TEX, paper_rect, true, Color(0.95, 0.89, 0.74, 0.48))
	draw_rect(Rect2(paper_rect.position.x, paper_rect.position.y, paper_rect.size.x, 3.0), Color(0.10, 0.06, 0.03, 0.20))
	draw_rect(Rect2(paper_rect.position.x + 8.0, paper_rect.position.y + 5.0, paper_rect.size.x - 16.0, 1.0), Color("b89254", 0.44))
	draw_rect(Rect2(paper_rect.position.x + 8.0, paper_rect.end.y - 4.0, paper_rect.size.x - 16.0, 1.0), Color("b89254", 0.44))
	HudSpecs.draw_wood_roller_h(self, -5.0, 0.0, s.x + 10.0, 7.0, 6.0, true)
	var knot_col: Color = TEAM_COLORS[clampi(_selected_team, 0, TEAM_COLORS.size() - 1)]
	var mid_x := roundf(s.x * 0.5)
	draw_rect(Rect2(mid_x - 4.0, -1.0, 8.0, 8.5), knot_col)
	draw_rect(Rect2(mid_x - 2.0, 0.0, 4.0, 2.0), knot_col.lightened(0.32))
	HudSpecs.draw_wood_roller_h(self, -1.0, s.y - 5.5, s.x + 2.0, 5.0, 4.0, true)
	HudSpecs.draw_wax_seal(self, Vector2(s.x - 14.0, s.y - 12.0), 4.2)


func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)

	var head := HBoxContainer.new()
	head.set_meta("ui_text_icon_row", false)
	head.add_theme_constant_override("separation", 7)
	col.add_child(head)

	team_icon = UI.texture_rect(UIIcons.team_banner(0, 20), 20)
	team_icon.custom_minimum_size = Vector2(20, 20)
	head.add_child(team_icon)

	title_label = Label.new()
	UI.Typography.apply(title_label, &"heading", 13)
	title_label.add_theme_color_override("font_color", UI.INK)
	UI.set_copy(title_label, GameText.interface("expedition_supplies.slip_title"))
	head.add_child(title_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)

	sub_label = Label.new()
	UI.Typography.apply(sub_label, &"caption", 11)
	sub_label.add_theme_color_override("font_color", UI.MUTED)
	UI.set_copy(sub_label, GameText.interface("expedition_supplies.slip_sub"))
	head.add_child(sub_label)

	var rule_top := ColorRect.new()
	rule_top.color = Color("9c8668", 0.22)
	rule_top.custom_minimum_size = Vector2(0, 1)
	rule_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule_top)

	rows_box = VBoxContainer.new()
	rows_box.name = "SupplySlipRows"
	rows_box.add_theme_constant_override("separation", 5)
	col.add_child(rows_box)

	scout_box = VBoxContainer.new()
	scout_box.name = "SupplyScoutIntel"
	scout_box.visible = false
	scout_box.add_theme_constant_override("separation", 3)
	col.add_child(scout_box)


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled


func open_above(anchor: Control, supplies: Dictionary, team_index: int, locked := false) -> void:
	_last_anchor = anchor
	_selected_team = team_index
	refresh(supplies, team_index, locked)
	visible = true
	reset_size()
	call_deferred("_position_above", anchor)
	if _motion_enabled:
		modulate.a = 0.0
		_open_tween = TweenSlots.restart_tween(self, &"open_tween")
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 1.0
	queue_redraw()


func _position_above(anchor: Control) -> void:
	if not visible or anchor == null or not is_instance_valid(anchor):
		return
	reset_size()
	var sz := get_combined_minimum_size()
	sz.x = maxf(SLIP_WIDTH, sz.x)
	size = sz
	var parent_ctrl := get_parent() as Control
	var bounds := Rect2(Vector2.ZERO, parent_ctrl.size if parent_ctrl != null and parent_ctrl.size.x > 100.0 else Vector2(1120.0, 700.0))
	var anchor_local := Rect2(anchor.global_position - (parent_ctrl.global_position if parent_ctrl != null else Vector2.ZERO), anchor.size)
	position = HoverPlacement.place(anchor_local, sz, bounds.grow(-HoverPlacement.MARGIN), 8.0)


func refresh(supplies: Dictionary, team_index: int, locked := false) -> void:
	_selected_team = team_index
	team_icon.texture = UIIcons.team_banner(team_index, 20)
	UI.set_copy(title_label, "%s%s" % [Glossary.team_name(team_index), GameText.interface("expedition_supplies.slip_title")])
	for c in rows_box.get_children():
		rows_box.remove_child(c)
		c.queue_free()
	for c in scout_box.get_children():
		scout_box.remove_child(c)
		c.queue_free()
	var stage_id := String(supplies.get("stage_id", ""))
	var owned: Dictionary = supplies.get("owned", {})
	var available: Dictionary = supplies.get("available", owned)
	for def in ITEM_DEFS:
		var item_id := String(def.id)
		var active := bool(supplies.get(String(def.field), false))
		var avail_qty := int(available.get(item_id, int(owned.get(item_id, 0))))
		var festival_blocked := item_id == "hanami_bento" and not active and not bool(supplies.get("festival", false))
		var row := _build_row(item_id, stage_id, active, avail_qty, festival_blocked, locked)
		rows_box.add_child(row)
	var scouted := bool(supplies.get("scouted", false))
	var waves: Array = supplies.get("scout_waves", []) if scouted else []
	scout_box.visible = not waves.is_empty()
	if not waves.is_empty():
		var div := ColorRect.new()
		div.color = Color("9c8668", 0.28)
		div.custom_minimum_size = Vector2(0, 1)
		scout_box.add_child(div)
		var hdr := Label.new()
		UI.Typography.apply(hdr, &"heading", 12)
		hdr.add_theme_color_override("font_color", UI.SEAL)
		UI.set_copy(hdr, GameText.interface("expedition_supplies.scout_revealed"))
		scout_box.add_child(hdr)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.custom_minimum_size = Vector2(0, mini(148, 34 + waves.size() * 44))
		scout_box.add_child(scroll)
		var wlist := VBoxContainer.new()
		wlist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wlist.add_theme_constant_override("separation", 2)
		scroll.add_child(wlist)
		for wave_raw in waves:
			var wave: Dictionary = wave_raw
			var wl := Label.new()
			UI.Typography.apply(wl, &"caption", 11)
			wl.add_theme_color_override("font_color", UI.INK)
			UI.set_copy(wl, GameText.interface("expedition_supplies.scout_wave") % int(wave.get("wave", 0)))
			wlist.add_child(wl)
			for enemy_raw in wave.get("enemies", []):
				var enemy: Dictionary = enemy_raw
				var cells: Array[String] = []
				for cell in enemy.get("cells", []):
					cells.append("(%d,%d)" % [int(cell.x), int(cell.y)])
				var el := Label.new()
				UI.Typography.apply(el, &"caption", 11)
				el.add_theme_color_override("font_color", UI.MUTED)
				el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				UI.set_copy(el, GameText.interface("expedition_supplies.scout_enemy") % [String(enemy.get("name", "")), int(enemy.get("quantity", 0)), "、".join(cells)])
				wlist.add_child(el)
	if visible and _last_anchor != null:
		call_deferred("_position_above", _last_anchor)
	queue_redraw()


func _build_row(item_id: String, stage_id: String, active: bool, avail_qty: int, festival_blocked: bool, locked: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "SupplyRow_" + item_id
	var bg := Color("3b291d", 0.94) if active else Color("eadec6", 0.62)
	card.add_theme_stylebox_override("panel", UI.make_box(bg, Color.TRANSPARENT, 3, 0, 8.0, 6.0))
	if active:
		card.draw.connect(func():
			var s := card.size
			if s.x > 8.0 and s.y > 8.0:
				card.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, s), true, Color(1.0, 0.94, 0.84, 0.16))
				card.draw_rect(Rect2(0.0, 0.0, 3.0, s.y), Color("d99842")))
	var hb := HBoxContainer.new()
	hb.set_meta("ui_text_icon_row", false)
	hb.add_theme_constant_override("separation", 8)
	card.add_child(hb)

	var icon := UIIcons.make_texture_rect(UIIcons.item_at(item_id, 24, &"dark" if active else &"light"), 24)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(icon)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 1)
	hb.add_child(info)

	var name_l := Label.new()
	UI.Typography.apply(name_l, &"heading", 12)
	name_l.add_theme_color_override("font_color", Color("f7ebd2") if active else UI.INK)
	var item_name := String(Glossary.ITEMS.get(item_id, item_id))
	UI.set_copy(name_l, "%s ×%d" % [item_name, avail_qty] if not active else item_name)
	info.add_child(name_l)

	var sub := Label.new()
	UI.Typography.apply(sub, &"caption", 11)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_color_override("font_color", Color("e4caa0") if active else UI.MUTED)
	var prep_note := GameText.interface("expedition_supplies.prepared_wind_reading_feather")
	if item_id == "field_medkit":
		prep_note = GameText.interface("expedition_supplies.prepared_field_medkit")
	elif item_id == "hanami_bento":
		prep_note = GameText.interface("expedition_supplies.prepared_hanami_bento")
	if active and item_id == "wind_reading_feather":
		UI.set_copy(sub, GameText.interface("expedition_supplies.scout_pending"))
	elif active:
		UI.set_copy(sub, prep_note)
	elif festival_blocked:
		UI.set_copy(sub, GameText.interface("expedition_supplies.festival_required"))
	else:
		UI.set_copy(sub, prep_note)
	info.add_child(sub)

	var btn := Button.new()
	btn.name = "SupplyToggle_" + item_id
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.custom_minimum_size = Vector2(56, 26)
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_meta("ui_custom_audio", true)
	UI.style_cedar_slip_button(btn, 8.0, 3.0)
	btn.add_theme_font_size_override("font_size", 11)
	var btn_text := GameText.interface("expedition_supplies.slip_cancel") if active else (GameText.interface("expedition_supplies.slip_festival_only") if festival_blocked else GameText.interface("expedition_supplies.slip_prepare"))
	UI.set_copy(btn, btn_text)
	btn.disabled = locked or stage_id.is_empty() or (not active and (avail_qty <= 0 or festival_blocked))
	var target := "%s@%d:%s%s" % [item_id, _selected_team, stage_id, ":cancel" if active else ""]
	btn.pressed.connect(func():
		sound_requested.emit("wood" if active else "seal", -14.0)
		supply_use_requested.emit(target))
	hb.add_child(btn)
	return card


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()
