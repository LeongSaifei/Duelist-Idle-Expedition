class_name ForgeCloseupTables
extends RefCounted
## 锻造坊近景交互台面容器：材料熔炉（SmeltTable）、工坊技艺（ScrollTable）与战备药油（CauldronTable）。
## 刀铭铁砧与 50 人悬纸点将簿拆分于 ForgeAnvilTable（forge_anvil_table.gd），
## 四座台面统一继承 ForgeCloseupBase（forge_closeup_base.gd），共享公开接口与实时光影管线。

const Data = preload("res://scripts/models/game_data.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const UIIcons = preload("res://scripts/views/shared/ui_icons.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")
const ForgeButtons = preload("res://scripts/views/forge/forge_craft_buttons.gd")
const InteriorArt = preload("res://scripts/views/forge/forge_interior_art.gd")
const ShopCraftChrome = preload("res://scripts/views/shop_bag/shop_craft_chrome.gd")


## ── 1. 材料熔炉特写台（竹料篓拖拽/点选 + 拉动箱式木风箱 + 熔液导流 + 铸铁锭模 + 铜尺刻度）──
class SmeltTable extends ForgeCloseupBase:
	signal source_selected(mat_id: String)
	signal target_selected(mat_id: String)
	signal pair_selected(from_id: String, to_id: String)
	signal swap_requested
	signal batch_selected(index: int)
	signal smelt_triggered
	signal doctrine_jump_requested

	var _from_mat := "wood"
	var _to_mat := "iron"
	var _from_amt := 0
	var _to_amt := 0
	var _from_stock := 0
	var _to_stock := 0
	var _can_smelt := false
	var _batch_index := 0
	var _smelt_level := 0
	var _materials := {}

	var _baskets := {}
	var _molds := {}
	var _batch_buttons: Array[Button] = []
	var _bellows_btn: Button
	var _swap_btn: Button
	var _doc_link: Button
	var _focus_slip: PanelContainer
	var _cost_row: HBoxContainer
	var _output_lbl: ResourceText
	var _reason_lbl: Label

	# Tactile bellows pull & molten pour state
	var _bellows_pull := 0.0
	var _bellows_holding := false
	var _pour_t := 0.0
	var _dragging_mat := ""
	var _drag_origin := Vector2.ZERO
	var _drag_pos := Vector2.ZERO
	var _drag_active := false

	# Compatibility field read by regression tests (`forge.body_host.get_child(0).to_amt`)
	var to_amt: int:
		get:
			return _to_amt

	func _init() -> void:
		_setup_stage("smelt", 0)
		_build_table()

	func get_primary_control() -> Button:
		return _bellows_btn

	func get_cost_row() -> HBoxContainer:
		return _cost_row

	func get_output_label() -> ResourceText:
		return _output_lbl

	func reset_transient_state() -> void:
		_bellows_holding = false
		_dragging_mat = ""
		_drag_active = false
		_heat_level = 0.35
		if _fx_layer != null:
			_fx_layer.queue_redraw()

	func _build_table() -> void:
		# Left 6 Woven Bamboo Baskets (exact 2x coordinates over closeup_smelt.png)
		var basket_coords := [
			Vector2(44, 152), Vector2(204, 152),
			Vector2(44, 280), Vector2(204, 280),
			Vector2(44, 408), Vector2(204, 408),
		]
		for i in ForgeWorkshop.SMELT_MATERIALS.size():
			var mat_id: String = ForgeWorkshop.SMELT_MATERIALS[i]
			var pos: Vector2 = basket_coords[i]
			var btn := Button.new()
			btn.name = "SmeltSrc_" + mat_id
			btn.position = pos
			btn.size = Vector2(148, 104)
			prep_hit_button(btn)
			var mid := mat_id
			btn.draw.connect(func(): _draw_basket_cell(btn, mid, true))
			btn.gui_input.connect(func(ev: InputEvent): _on_basket_gui_input(ev, mid, btn))
			btn.mouse_entered.connect(func():
				sound_requested.emit("hall_hover")
				btn.queue_redraw())
			btn.mouse_exited.connect(func(): btn.queue_redraw())
			add_child(btn)
			_baskets[mat_id] = btn

		# Right 6 Cast-Iron Ingot Molds (exact 2x coordinates over closeup_smelt.png)
		var mold_coords := [
			Vector2(768, 152), Vector2(928, 152),
			Vector2(768, 280), Vector2(928, 280),
			Vector2(768, 408), Vector2(928, 408),
		]
		for i in ForgeWorkshop.SMELT_MATERIALS.size():
			var mat_id: String = ForgeWorkshop.SMELT_MATERIALS[i]
			var pos: Vector2 = mold_coords[i]
			var btn := Button.new()
			btn.name = "SmeltDst_" + mat_id
			btn.position = pos
			btn.size = Vector2(148, 104)
			prep_hit_button(btn)
			var mid := mat_id
			btn.draw.connect(func(): _draw_basket_cell(btn, mid, false))
			btn.pressed.connect(func():
				sound_requested.emit("anvil_tink")
				target_selected.emit(mid))
			btn.mouse_entered.connect(func():
				sound_requested.emit("hall_hover")
				btn.queue_redraw())
			btn.mouse_exited.connect(func(): btn.queue_redraw())
			add_child(btn)
			_molds[mat_id] = btn

		# Quiet Brass Swap Ring mounted on furnace upper lintel (x=540..580, y=166..206)
		_swap_btn = Button.new()
		_swap_btn.name = "SmeltSwapRing"
		_swap_btn.position = Vector2(540, 166)
		_swap_btn.size = Vector2(40, 40)
		prep_hit_button(_swap_btn)
		_swap_btn.draw.connect(_draw_swap_ring)
		_swap_btn.pressed.connect(func():
			sound_requested.emit("wood")
			swap_requested.emit())
		add_child(_swap_btn)

		# Quiet engraved refining-level jump aligned flush right on furnace brick lintel
		_doc_link = Button.new()
		_doc_link.name = "SmeltRefineLink"
		_doc_link.position = Vector2(598, 90)
		_doc_link.size = Vector2(114, 24)
		_doc_link.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		prep_hit_button(_doc_link)
		Typography.apply(_doc_link, &"caption")
		_doc_link.add_theme_font_size_override("font_size", 11)
		_doc_link.add_theme_color_override("font_color", Color("f2d08b"))
		_doc_link.add_theme_color_override("font_hover_color", Color("fff4cf"))
		_doc_link.pressed.connect(func(): doctrine_jump_requested.emit())
		add_child(_doc_link)

		# Interactive Wooden Box Bellows + Pullable Handle (x=408..750, y=428..572)
		_bellows_btn = Button.new()
		_bellows_btn.name = "BellowsHandle"
		_bellows_btn.position = Vector2(408, 428)
		_bellows_btn.size = Vector2(342, 144)
		prep_hit_button(_bellows_btn)
		_bellows_btn.draw.connect(_draw_bellows_overlay)
		_bellows_btn.button_down.connect(_on_bellows_down)
		_bellows_btn.button_up.connect(_on_bellows_up)
		_bellows_btn.pressed.connect(_on_bellows_pressed)
		_bellows_btn.mouse_entered.connect(func():
			_sync_focus_slip_visibility()
			_bellows_btn.queue_redraw())
		_bellows_btn.mouse_exited.connect(func():
			_bellows_holding = false
			_sync_focus_slip_visibility()
			_bellows_btn.queue_redraw())
		add_child(_bellows_btn)

		# Embedded Brass Batch Slide Ruler (x=400..720, y=608..654) — preserves SmeltBatch* names
		var ruler_row := HBoxContainer.new()
		ruler_row.name = "BrassBatchRuler"
		ruler_row.position = Vector2(400, 608)
		ruler_row.size = Vector2(320, 46)
		ruler_row.alignment = BoxContainer.ALIGNMENT_CENTER
		ruler_row.add_theme_constant_override("separation", 6)
		add_child(ruler_row)

		var options := ForgeWorkshop.SMELT_BATCH_OPTIONS
		for index in range(options.size() + 1):
			var is_max := index == options.size()
			var nb := Button.new()
			nb.name = "SmeltBatchMax" if is_max else "SmeltBatch%d" % options[index]
			UI.set_copy(nb, GameText.forge_ui("forge_page.fill_smelt_bench.max") if is_max else CopyFormat.amount_compact(int(options[index])).to_lower())
			nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nb.custom_minimum_size = Vector2(0, 34)
			prep_hit_button(nb)
			for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
				nb.add_theme_color_override(st, Color(0, 0, 0, 0))
			var idx := index
			nb.draw.connect(func(): _draw_brass_peg(nb, _batch_index == idx))
			nb.pressed.connect(func():
				sound_requested.emit("focus_tick")
				batch_selected.emit(idx))
			ruler_row.add_child(nb)
			_batch_buttons.append(nb)

		# Diegetic Compact Cost & Output Slip aligned flush with left bamboo baskets (x=44..352)
		_focus_slip = make_focus_slip_panel(true)
		_focus_slip.name = "SmeltFocusSlip"
		_focus_slip.position = Vector2(44, 574)
		_focus_slip.custom_minimum_size = Vector2(308, 72)
		add_child(_focus_slip)

		var scol := VBoxContainer.new()
		scol.alignment = BoxContainer.ALIGNMENT_CENTER
		scol.add_theme_constant_override("separation", 5)
		_focus_slip.add_child(scol)

		_cost_row = HBoxContainer.new()
		_cost_row.name = "SmeltCostRow"
		_cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_cost_row.add_theme_constant_override("separation", 12)
		scol.add_child(_cost_row)

		_output_lbl = ResourceText.new()
		_output_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_output_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		_output_lbl.set_icon_surface(&"dark")
		_output_lbl.add_theme_font_size_override("normal_font_size", 12)
		_output_lbl.add_theme_color_override("default_color", Color("a8dba0"))
		scol.add_child(_output_lbl)

		_reason_lbl = Label.new()
		_reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(_reason_lbl, &"caption")
		_reason_lbl.add_theme_font_size_override("font_size", 11)
		_reason_lbl.add_theme_color_override("font_color", COST_SHORTAGE_COLOR)
		_reason_lbl.visible = false
		scol.add_child(_reason_lbl)

	func present_state(data: Dictionary) -> void:
		_from_mat = String(data.from_mat)
		_to_mat = String(data.to_mat)
		_from_amt = int(data.in_amt)
		_to_amt = int(data.out_amt)
		_from_stock = int(data.have_from)
		_to_stock = int(data.have_to)
		_can_smelt = bool(data.can_smelt)
		_batch_index = int(data.batch_index)
		_smelt_level = int(data.smelt_level)
		_materials = data.materials

		UI.set_copy(_doc_link, GameText.forge_ui("forge_page.fill_smelt_bench.doc_link_text") % _smelt_level)
		for b in _batch_buttons:
			b.queue_redraw()
		for mid in _baskets:
			(_baskets[mid] as Control).queue_redraw()
		for mid in _molds:
			(_molds[mid] as Control).queue_redraw()

		var req_in := int(data.req_in)
		var req_gold := int(data.req_gold)
		var have_gold := int(data.have_gold)
		fill_cost_row(_cost_row, {_from_mat: req_in, "gold": req_gold}, {_from_mat: _from_stock, "gold": have_gold}, true, true)
		var out_copy := GameText.forge_ui("forge_page.fill_smelt_bench.output", true) % [CopyFormat.amount_exact(_to_amt), CopyFormat.resource_icon(_to_mat)]
		_output_lbl.set_description(ResourceText.mark_amounts(out_copy))
		var reason := String(data.reason)
		UI.set_copy(_reason_lbl, reason)
		_reason_lbl.visible = not reason.is_empty()
		_bellows_btn.disabled = not _can_smelt
		_bellows_btn.queue_redraw()
		_sync_focus_slip_visibility()
		if _fx_layer != null:
			_fx_layer.queue_redraw()

	func fire_smelt_fx() -> void:
		_pour_t = 1.0 if motion_enabled else 0.0
		trigger_impact(4.2, 1.0)
		spawn_ring(Vector2(560, 300), 96.0, Color("ffbe4f", 0.85), 0.42)
		if _molds.has(_to_mat):
			var mb: Control = _molds[_to_mat]
			spawn_ring(mb.position + mb.size * 0.5, 58.0, Color("9de899", 0.90), 0.48)
		spawn_burst(Vector2(560, 290), 22, [Color("fff4c2"), Color("ffbe4f"), Color("eb6a24")], 140.0, 70.0, 220.0)
		spawn_burst(Vector2(920, 600), 12, [Color("e6f0f5", 0.72), Color("bfd4e0", 0.52)], -65.0, 24.0, 72.0, -PI * 0.85, -PI * 0.15, 7.0)
		sound_requested.emit("furnace_bellows")
		sound_requested.emit("molten_pour")
		if motion_enabled and is_inside_tree():
			get_tree().create_timer(0.18).timeout.connect(func():
				if is_inside_tree():
					sound_requested.emit("quench_hiss"))

	func _sync_focus_slip_visibility() -> void:
		if _focus_slip != null:
			_focus_slip.modulate.a = 1.0 if (_bellows_btn.is_hovered() or _bellows_holding or not _can_smelt) else 0.88

	func _on_basket_gui_input(ev: InputEvent, mid: String, btn: Button) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				_dragging_mat = mid
				_drag_origin = btn.position + mb.position
				_drag_pos = _drag_origin
				_drag_active = false
			else:
				if _drag_active and _dragging_mat == mid:
					_finish_basket_drop(mid, btn.position + mb.position)
				else:
					sound_requested.emit("wood")
					source_selected.emit(mid)
				_dragging_mat = ""
				_drag_active = false
				_heat_level = 0.35
				if _fx_layer != null:
					_fx_layer.queue_redraw()
		elif ev is InputEventMouseMotion and _dragging_mat == mid:
			var cur := btn.position + (ev as InputEventMouseMotion).position
			_drag_pos = cur
			if cur.distance_to(_drag_origin) > 10.0:
				_drag_active = true
				var in_hearth := Rect2(430, 170, 260, 250).has_point(cur)
				_heat_level = 0.95 if in_hearth else 0.50
				if _fx_layer != null:
					_fx_layer.queue_redraw()

	func _finish_basket_drop(mid: String, pos: Vector2) -> void:
		# Dropped into furnace mouth -> select source & pump!
		if Rect2(420, 160, 280, 260).has_point(pos):
			if _from_mat != mid:
				source_selected.emit(mid)
			sound_requested.emit("hearth_crackle")
			if _can_smelt:
				smelt_triggered.emit()
			return
		# Dropped onto a right ingot mold -> atomically set source & target without double-swapping!
		for dst_id in _molds:
			var mbtn: Button = _molds[dst_id]
			if Rect2(mbtn.position, mbtn.size).has_point(pos):
				if dst_id != mid:
					pair_selected.emit(mid, dst_id)
					sound_requested.emit("anvil_tink")
				else:
					source_selected.emit(mid)
					sound_requested.emit("wood")
				return
		source_selected.emit(mid)
		sound_requested.emit("wood")

	func _on_bellows_down() -> void:
		if not _can_smelt:
			sound_requested.emit("locked_thud")
			return
		_bellows_holding = true
		sound_requested.emit("bellows_draw")
		set_process(true)

	func _on_bellows_up() -> void:
		_bellows_holding = false

	func _on_bellows_pressed() -> void:
		_bellows_holding = false
		if _can_smelt:
			smelt_triggered.emit()
		else:
			sound_requested.emit("locked_thud")

	func _tick_table(dt: float) -> void:
		var target_pull := 1.0 if _bellows_holding else (0.18 if _bellows_btn.is_hovered() and _can_smelt else 0.0)
		var next_pull := lerpf(_bellows_pull, target_pull, minf(1.0, dt * (8.5 if _bellows_holding else 16.0)))
		if absf(next_pull - _bellows_pull) > 0.002:
			_bellows_pull = next_pull
			_heat_level = 0.35 + _bellows_pull * 0.65
			_bellows_btn.queue_redraw()
		if _pour_t > 0.0:
			_pour_t = maxf(0.0, _pour_t - dt * 1.45)

	func _draw_basket_cell(btn: Button, mid: String, is_source: bool) -> void:
		var w := btn.size.x
		var h := btn.size.y
		var selected := (_from_mat == mid) if is_source else (_to_mat == mid)
		var hov := btn.is_hovered()
		var drag_over := (not is_source) and _drag_active and _dragging_mat != mid and Rect2(btn.position, btn.size).has_point(_drag_pos)
		var accent := Color("e86a30") if is_source else Color("7ac278")
		if selected or hov or drag_over:
			ShopCraftChrome.draw_soft_glow(btn, Vector2(w * 0.5, h * 0.44), 56.0, Color(accent.r, accent.g, accent.b, 0.42 if (selected or drag_over) else 0.16))
		if selected or drag_over:
			btn.draw_rect(Rect2(10.0, 10.0, w - 20.0, 3.0), accent)
		var tex: Texture2D = UIIcons.item_at(mid, 32)
		if tex != null:
			var lift := 3.0 if (selected or hov or drag_over) else 0.0
			btn.draw_texture_rect(tex, Rect2(roundf((w - 40.0) * 0.5), roundf(18.0 - lift), 40.0, 40.0), false)
		var amt := int(_materials.get(mid, 0))
		var fc := Typography.CAPTION
		if fc != null:
			var num_s := CopyFormat.amount_compact(amt)
			var nsz := Typography.text_size(fc, num_s, 12)
			var col := Color("fff2cf") if selected else Color("d8c4a0")
			Typography.draw_text(btn, fc, Vector2(roundf((w - nsz.x) * 0.5), h - 14.0), num_s, 12, col)
			if not is_source and selected and _to_amt > 0:
				var gain_s := "+%s" % CopyFormat.amount_compact(_to_amt)
				var gsz := Typography.text_size(fc, gain_s, 11)
				Typography.draw_text(btn, fc, Vector2(roundf(w - gsz.x - 10.0), 25.0), gain_s, 11, Color("9de899"))

	func _draw_swap_ring() -> void:
		var hov := _swap_btn.is_hovered()
		var c := _swap_btn.size * 0.5
		var gc := Color("ffe8a6") if hov else Color("d6b268")
		_swap_btn.draw_circle(c, 16.0, Color("2e1d12ee") if not hov else Color("4a2f1d"))
		_swap_btn.draw_arc(c, 15.0, 0.0, TAU, 24, Color("d4a44a", 0.90 if hov else 0.55), 1.5, true)
		_swap_btn.draw_line(c + Vector2(-7.0, -3.5), c + Vector2(6.5, -3.5), gc, 1.8)
		_swap_btn.draw_line(c + Vector2(3.0, -7.0), c + Vector2(7.0, -3.5), gc, 1.8)
		_swap_btn.draw_line(c + Vector2(3.0, 0.0), c + Vector2(7.0, -3.5), gc, 1.8)
		_swap_btn.draw_line(c + Vector2(7.0, 3.5), c + Vector2(-6.5, 3.5), gc, 1.8)
		_swap_btn.draw_line(c + Vector2(-3.0, 0.0), c + Vector2(-7.0, 3.5), gc, 1.8)
		_swap_btn.draw_line(c + Vector2(-3.0, 7.0), c + Vector2(-7.0, 3.5), gc, 1.8)

	func _draw_bellows_overlay() -> void:
		var pull_px := roundf(_bellows_pull * 34.0)
		var rod_x := 272.0
		var rod_y := 64.0
		var rod_w := 28.0 + pull_px
		_bellows_btn.draw_rect(Rect2(rod_x, rod_y + 16.0, rod_w + 14.0, 6.0), Color(0.05, 0.02, 0.01, 0.42))
		_bellows_btn.draw_rect(Rect2(rod_x, rod_y, rod_w, 12.0), Color("36353d"))
		_bellows_btn.draw_rect(Rect2(rod_x, rod_y + 2.0, rod_w, 3.0), Color("7d808f"))
		var hx := rod_x + rod_w - 2.0
		var grip_col := Color("a83a28") if _can_smelt else Color("54453a")
		if _bellows_btn.is_hovered() and _can_smelt:
			grip_col = Color("c94a34")
			ShopCraftChrome.draw_soft_glow(_bellows_btn, Vector2(hx + 8.0, rod_y + 6.0), 34.0, Color(1.0, 0.62, 0.28, 0.36))
		_bellows_btn.draw_rect(Rect2(hx, rod_y - 16.0, 14.0, 44.0), Color("24160e"))
		_bellows_btn.draw_rect(Rect2(hx + 2.0, rod_y - 14.0, 10.0, 40.0), grip_col)
		_bellows_btn.draw_rect(Rect2(hx + 3.0, rod_y - 12.0, 3.0, 36.0), grip_col.lightened(0.28))
		var fh := Typography.HEADING
		if fh != null:
			var label := Glossary.verb("smelt") if _can_smelt else CopyFormat.amount_compact(_to_amt)
			var lsz := Typography.text_size(fh, label, 15)
			var col := Color("fff0cc") if (_can_smelt and (_bellows_btn.is_hovered() or _bellows_holding)) else (Color("e8d2a8", 0.88) if _can_smelt else Color("9e8970", 0.60))
			Typography.draw_text(_bellows_btn, fh, Vector2(roundf(138.0 - lsz.x * 0.5), 78.0), label, 15, col)

	func _draw_brass_peg(btn: Button, active: bool) -> void:
		var w := btn.size.x
		var h := btn.size.y
		var hov := btn.is_hovered()
		if active:
			btn.draw_rect(Rect2(1.0, 3.0, w - 2.0, h - 4.0), Color(0.06, 0.03, 0.01, 0.45))
			btn.draw_rect(Rect2(1.0, 2.0, w - 2.0, h - 6.0), Color("e3bd68"))
			btn.draw_rect(Rect2(3.0, 2.0, w - 6.0, 2.5), Color("fff2c4"))
		else:
			var bg := Color("593d27") if hov else Color("382518")
			btn.draw_rect(Rect2(2.0, 4.0, w - 4.0, h - 8.0), bg)
			btn.draw_rect(Rect2(4.0, 4.0, w - 8.0, 1.5), Color("c49a52", 0.55 if hov else 0.28))
		var fc := Typography.CAPTION
		if fc != null:
			var t := btn.text
			var tsz := Typography.text_size(fc, t, 11)
			var col := Color("24160c") if active else (Color("fff3cf") if hov else Color("e8d2a6"))
			Typography.draw_text(btn, fc, Vector2(roundf((w - tsz.x) * 0.5), roundf(h * 0.5 + 3.5)), t, 11, col)

	func _draw_table_fx(canvas: Control) -> void:
		if _pour_t > 0.01:
			var flow_w := lerpf(0.0, 128.0, minf(1.0, (1.0 - _pour_t) * 3.5))
			var alpha := minf(1.0, _pour_t * 2.2)
			canvas.draw_rect(Rect2(656.0, 326.0, flow_w, 10.0), Color(1.0, 0.52, 0.14, 0.85 * alpha))
			canvas.draw_rect(Rect2(656.0, 328.0, flow_w, 4.0), Color(1.0, 0.94, 0.68, 0.95 * alpha))
		var ft: Texture2D = UIIcons.item_at(_from_mat, 24)
		var tt: Texture2D = UIIcons.item_at(_to_mat, 24)
		if ft != null:
			canvas.draw_texture_rect(ft, Rect2(494.0, 276.0, 24.0, 24.0), false, Color(1.0, 0.92, 0.80, 0.88))
		if tt != null:
			canvas.draw_texture_rect(tt, Rect2(598.0, 276.0, 24.0, 24.0), false, Color(1.0, 0.95, 0.84, 0.88))
		if _drag_active and not _dragging_mat.is_empty():
			if Rect2(430, 170, 260, 250).has_point(_drag_pos):
				ShopCraftChrome.draw_soft_glow(canvas, Vector2(560, 300), 110.0, Color(1.0, 0.65, 0.24, 0.34))
			var dtex: Texture2D = UIIcons.item_at(_dragging_mat, 32)
			if dtex != null:
				ShopCraftChrome.draw_soft_glow(canvas, _drag_pos, 32.0, Color(1.0, 0.62, 0.22, 0.38))
				canvas.draw_texture_rect(dtex, Rect2(_drag_pos - Vector2(20, 20), Vector2(40, 40)), false)


## ── 3. 工坊技艺案台特写（蓝轴宣纸秘传长卷 + 黄铜镇纸耗材 + 右下朱泥印盒实体落印）────
class ScrollTable extends ForgeCloseupBase:
	signal doctrine_selected(doctrine_id: String)
	signal research_triggered

	const DOCTRINE_ICONS := {
		"tempering": "forge",
		"smelting": "smelt",
		"engraving": "inscription",
		"provisions": "oil",
	}

	var _docs: Array = []
	var _selected_id := "tempering"
	var _can_research := false
	var _is_maxed := false
	var _stamp_label := ""
	var _stamp_press_t := 0.0

	var _scroll_rows_box: VBoxContainer
	var _stamp_btn: Button
	var _cost_row: HBoxContainer
	var _reason_lbl: Label
	var _maxed_bar_lbl: Label

	func _init() -> void:
		_setup_stage("doctrines", 2)
		_build_table()

	func get_primary_control() -> Button:
		return _stamp_btn

	func get_cost_row() -> HBoxContainer:
		return _cost_row

	func _build_table() -> void:
		_scroll_rows_box = VBoxContainer.new()
		_scroll_rows_box.name = "ScrollMasterworkBands"
		_scroll_rows_box.position = Vector2(154, 156)
		_scroll_rows_box.size = Vector2(812, 372)
		_scroll_rows_box.add_theme_constant_override("separation", 8)
		add_child(_scroll_rows_box)

		# Cost icons centered pixel-perfectly on the cast-bronze paperweight bar (x=464..720, y=624..656)
		var cost_wrap := VBoxContainer.new()
		cost_wrap.position = Vector2(464, 622)
		cost_wrap.size = Vector2(256, 36)
		cost_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
		cost_wrap.add_theme_constant_override("separation", 2)
		add_child(cost_wrap)

		_cost_row = HBoxContainer.new()
		_cost_row.name = "ScrollCostRow"
		_cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_cost_row.add_theme_constant_override("separation", 14)
		cost_wrap.add_child(_cost_row)

		_maxed_bar_lbl = Label.new()
		_maxed_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(_maxed_bar_lbl, &"caption")
		_maxed_bar_lbl.add_theme_font_size_override("font_size", 11)
		_maxed_bar_lbl.add_theme_color_override("font_color", Color("2b1e14"))
		UI.set_copy(_maxed_bar_lbl, GameText.forge_ui("forge_page.fill_doctrines_scroll_2"))
		_maxed_bar_lbl.visible = false
		cost_wrap.add_child(_maxed_bar_lbl)

		_reason_lbl = Label.new()
		_reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(_reason_lbl, &"caption")
		_reason_lbl.add_theme_font_size_override("font_size", 11)
		_reason_lbl.add_theme_color_override("font_color", COST_SHORTAGE_COLOR)
		_reason_lbl.visible = false
		cost_wrap.add_child(_reason_lbl)

		# Bottom-Right Open Porcelain Vermilion Seal Box & Boxwood Stamp (x=886..1056, y=584..686)
		_stamp_btn = Button.new()
		_stamp_btn.name = "ScrollHankoStamp"
		_stamp_btn.position = Vector2(886, 584)
		_stamp_btn.size = Vector2(170, 102)
		prep_hit_button(_stamp_btn)
		_stamp_btn.draw.connect(_draw_stamp_box)
		_stamp_btn.pressed.connect(func():
			if _can_research:
				research_triggered.emit()
			else:
				sound_requested.emit("locked_thud"))
		_stamp_btn.mouse_entered.connect(func(): _stamp_btn.queue_redraw())
		_stamp_btn.mouse_exited.connect(func(): _stamp_btn.queue_redraw())
		add_child(_stamp_btn)

	func fire_stamp_fx() -> void:
		_stamp_press_t = 1.0 if motion_enabled else 0.0
		trigger_impact(2.5, 1.0)
		spawn_ring(Vector2(971, 635), 68.0, Color("d94a36", 0.90), 0.42)
		spawn_burst(Vector2(968, 634), 16, [Color("f5d27a"), Color("d94a36"), Color("fff2c4")], -48.0, 28.0, 95.0)
		sound_requested.emit("recruit_seal")

	func present_state(data: Dictionary) -> void:
		_docs = data.docs
		_selected_id = String(data.selected_id)
		_can_research = bool(data.can_research)
		_stamp_label = String(data.stamp_label)
		_is_maxed = (data.costs as Dictionary).is_empty()

		for child in _scroll_rows_box.get_children():
			_scroll_rows_box.remove_child(child)
			child.queue_free()

		for doc in _docs:
			var did := String(doc.id)
			var is_sel := (did == _selected_id)
			var lv := int(doc.level)
			var max_lv := int(doc.max_level)
			var btn := Button.new()
			btn.name = "ScrollDoc_" + did
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.custom_minimum_size = Vector2(0, 96 if (is_sel and lv < max_lv) else 80)
			prep_hit_button(btn)
			var nm := String(doc.name)
			var sum_t := String(doc.summary)
			var next_t := String(doc.next_summary)
			var icon_k: String = String(DOCTRINE_ICONS.get(did, "forge"))
			btn.draw.connect(func(): _draw_scroll_band(btn, icon_k, nm, lv, max_lv, sum_t, next_t, is_sel))
			btn.pressed.connect(func():
				if is_sel and _can_research:
					research_triggered.emit()
				else:
					sound_requested.emit("ink_brush")
					doctrine_selected.emit(did))
			_scroll_rows_box.add_child(btn)

		fill_cost_row(_cost_row, data.costs, data.stock, false, false)
		_maxed_bar_lbl.visible = _is_maxed
		var reason := String(data.reason)
		UI.set_copy(_reason_lbl, reason)
		_reason_lbl.visible = not reason.is_empty() and not _is_maxed
		_stamp_btn.disabled = not _can_research
		_stamp_btn.queue_redraw()

	func _tick_table(dt: float) -> void:
		if _stamp_press_t > 0.0:
			_stamp_press_t = maxf(0.0, _stamp_press_t - dt * 3.8)
			_stamp_btn.queue_redraw()

	func _draw_scroll_band(btn: Button, icon_k: String, nm: String, lv: int, max_lv: int, sum_t: String, next_t: String, is_sel: bool) -> void:
		var w := btn.size.x
		var h := btn.size.y
		var hov := btn.is_hovered()
		if is_sel:
			btn.draw_rect(Rect2(0.0, 2.0, w, h - 4.0), Color("f7efdd", 0.88))
			btn.draw_rect(Rect2(0.0, 8.0, 4.0, h - 16.0), Color("a83223"))
		elif hov:
			btn.draw_rect(Rect2(0.0, 2.0, w, h - 4.0), Color("e8dac0", 0.45))
		btn.draw_rect(Rect2(14.0, h - 1.5, w - 28.0, 1.0), Color(0.42, 0.30, 0.20, 0.18))
		var ico: Texture2D = UIIcons.texture_at(icon_k, 24, &"light_color")
		if ico != null:
			btn.draw_texture_rect(ico, Rect2(22.0, roundf((h - 24.0) * 0.5), 24.0, 24.0), false)
		var fh := Typography.HEADING
		var fc := Typography.CAPTION
		if fh != null:
			var name_w := Typography.draw_text(btn, fh, Vector2(68.0, 30.0), nm, 16, UI.INK)
			Typography.draw_level(btn, Vector2(68.0 + name_w + float(Typography.field_gap(16)), 30.0), lv, 15, UI.INK)
		ForgeButtons.draw_brass_rivets(btn, Vector2(w - 92.0, 20.0), lv, max_lv, 12.0, 7.0)
		if fc != null:
			Typography.draw_text(btn, fc, Vector2(68.0, 54.0), sum_t, 12, Color("5c4a38"))
			if is_sel and lv < max_lv and not next_t.is_empty():
				Typography.draw_text(btn, fc, Vector2(68.0, 76.0), "→ " + next_t, 12, UI.GREEN)
		if lv >= max_lv:
			var sc := Vector2(w - 134.0, h * 0.5)
			btn.draw_circle(sc, 14.0, Color("a83223", 0.82))
			if fc != null:
				Typography.draw_text(btn, fc, Vector2(sc.x - 6.0, sc.y + 4.5), "满", 11, Color("faf0d8"))

	func _draw_stamp_box() -> void:
		var w := _stamp_btn.size.x
		var h := _stamp_btn.size.y
		var hov := _stamp_btn.is_hovered()
		var press_dy := sin(_stamp_press_t * PI) * 8.0 if _stamp_press_t > 0.0 else (-2.0 if (hov and _can_research) else 0.0)
		if hov and _can_research:
			ShopCraftChrome.draw_soft_glow(_stamp_btn, Vector2(w * 0.5, h * 0.5), 54.0, Color(0.95, 0.36, 0.22, 0.34))
		var r := Rect2(24.0, 26.0 + press_dy, w - 48.0, 48.0)
		_stamp_btn.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(0.05, 0.02, 0.01, 0.45))
		var bg := Color("a83223") if _can_research else Color("4a382c")
		if hov and _can_research:
			bg = Color("c4422f")
		_stamp_btn.draw_rect(r, bg)
		_stamp_btn.draw_rect(Rect2(r.position.x + 2, r.position.y, r.size.x - 4, 2), Color(1.0, 0.85, 0.65, 0.32))
		var fh := Typography.HEADING
		if fh != null:
			var lsz := Typography.text_size(fh, _stamp_label, 14)
			Typography.draw_text(_stamp_btn, fh, Vector2(roundf(r.get_center().x - lsz.x * 0.5), r.get_center().y + 5.0), _stamp_label, 14, Color("fff3d4") if _can_research else Color("9e8d7b"))


## ── 4. 战备药油铜釜特写台（杉木药架 + 实时变色沸腾铜釜 + 火门铁牌 + 拖瓶倾倒军旗）──
class CauldronTable extends ForgeCloseupBase:
	signal oil_selected(oil_id: String)
	signal brew_triggered
	signal apply_team_triggered(team_idx: int, brew_direct: bool)

	var _oils: Array = []
	var _team_oils: Array = []
	var _selected_id := "whetstone"
	var _selected_oil := {}
	var _can_brew := false
	var _bottle_btns := {}
	var _banner_btns: Array[Button] = []
	var _firebox_btn: Button
	var _effect_lbl: Label
	var _cost_row: HBoxContainer
	var _reason_lbl: Label

	var _bubbles: Array[Dictionary] = []
	var _dragging_oil_idx := -1
	var _dragging_oil_id := ""
	var _drag_origin := Vector2.ZERO
	var _drag_pos := Vector2.ZERO
	var _drag_active := false
	var _pour_banner_idx := -1
	var _pour_anim_t := 0.0

	func _init() -> void:
		_setup_stage("oils", 3)
		for i in range(9):
			_bubbles.append({
				"rx": _rng.randf_range(-0.78, 0.78),
				"ry": _rng.randf_range(-0.62, 0.62),
				"phase": _rng.randf_range(0.0, 1.0),
				"spd": _rng.randf_range(0.45, 0.95),
				"rad": _rng.randf_range(3.5, 8.5),
			})
		_build_table()

	func get_primary_control() -> Button:
		return _firebox_btn

	func get_cost_row() -> HBoxContainer:
		return _cost_row

	func reset_transient_state() -> void:
		_dragging_oil_idx = -1
		_dragging_oil_id = ""
		_drag_active = false
		if _fx_layer != null:
			_fx_layer.queue_redraw()

	func _build_table() -> void:
		var cubby_xs := [123.0, 350.0, 574.0, 797.0]
		for i in range(4):
			var btn := Button.new()
			btn.name = "OilShelfCubby_%d" % i
			btn.position = Vector2(cubby_xs[i], 76.0)
			btn.size = Vector2(204.0, 188.0)
			prep_hit_button(btn)
			var idx := i
			btn.draw.connect(func(): _draw_bottle_cubby(btn, idx))
			btn.gui_input.connect(func(ev: InputEvent): _on_bottle_gui_input(ev, idx, btn))
			add_child(btn)
			_bottle_btns[i] = btn

		_firebox_btn = Button.new()
		_firebox_btn.name = "CauldronFirebox"
		_firebox_btn.position = Vector2(444, 428)
		_firebox_btn.size = Vector2(232, 88)
		prep_hit_button(_firebox_btn)
		_firebox_btn.draw.connect(_draw_firebox_overlay)
		_firebox_btn.pressed.connect(func():
			if _can_brew:
				brew_triggered.emit()
			else:
				sound_requested.emit("locked_thud"))
		_firebox_btn.mouse_entered.connect(func(): _firebox_btn.queue_redraw())
		_firebox_btn.mouse_exited.connect(func(): _firebox_btn.queue_redraw())
		add_child(_firebox_btn)

		var slip := make_focus_slip_panel(true)
		slip.position = Vector2(738, 268)
		slip.custom_minimum_size = Vector2(304, 72)
		add_child(slip)
		var scol := VBoxContainer.new()
		scol.alignment = BoxContainer.ALIGNMENT_CENTER
		scol.add_theme_constant_override("separation", 5)
		slip.add_child(scol)

		_effect_lbl = Label.new()
		_effect_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(_effect_lbl, &"heading")
		_effect_lbl.add_theme_font_size_override("font_size", 13)
		_effect_lbl.add_theme_color_override("font_color", Color("faf0d8"))
		scol.add_child(_effect_lbl)

		_cost_row = HBoxContainer.new()
		_cost_row.name = "OilCostRow"
		_cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
		_cost_row.add_theme_constant_override("separation", 12)
		scol.add_child(_cost_row)

		_reason_lbl = Label.new()
		_reason_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		Typography.apply(_reason_lbl, &"caption")
		_reason_lbl.add_theme_font_size_override("font_size", 11)
		_reason_lbl.add_theme_color_override("font_color", COST_SHORTAGE_COLOR)
		_reason_lbl.visible = false
		scol.add_child(_reason_lbl)

		var banner_xs := [108.0, 576.0]
		for t in Data.EXPEDITION_TEAMS:
			var b := Button.new()
			b.name = "WarBanner_%d" % t
			b.position = Vector2(banner_xs[t], 544.0)
			b.size = Vector2(436.0, 116.0)
			prep_hit_button(b)
			var tidx := t
			b.draw.connect(func(): _draw_war_banner(b, tidx))
			b.pressed.connect(func(): _trigger_banner(tidx))
			b.mouse_entered.connect(func(): b.queue_redraw())
			b.mouse_exited.connect(func(): b.queue_redraw())
			add_child(b)
			_banner_btns.append(b)

	func fire_brew_fx() -> void:
		trigger_impact(3.0, 1.0)
		spawn_ring(Vector2(560, 332), 108.0, _oil_tint.lightened(0.40), 0.48)
		spawn_burst(Vector2(560, 332), 22, [_oil_tint.lightened(0.32), Color("fff0c2"), _oil_tint], -90.0, 35.0, 115.0, -PI * 0.88, -PI * 0.12, 6.0)
		sound_requested.emit("oil_brew")

	func fire_pour_fx(team_idx: int) -> void:
		_pour_banner_idx = team_idx
		_pour_anim_t = 1.0 if motion_enabled else 0.0
		trigger_impact(2.5, 0.85)
		var bx := 326.0 if team_idx == 0 else 794.0
		spawn_ring(Vector2(bx, 602), 84.0, _oil_tint.lightened(0.38), 0.44)
		spawn_burst(Vector2(bx, 588), 20, [_oil_tint.lightened(0.35), _oil_tint, Color("fff3cc")], 160.0, 45.0, 130.0)
		sound_requested.emit("oil_pour")

	func present_state(data: Dictionary) -> void:
		_oils = data.oils
		_team_oils = data.team_oils
		_selected_id = String(data.selected_id)
		_selected_oil = data.selected_oil
		_can_brew = bool(data.can_brew)
		if not _selected_oil.is_empty():
			_oil_tint = Color(String(_selected_oil.get("accent", "c25036")))
			UI.set_copy(_effect_lbl, CopyFormat.join_meta([String(_selected_oil.name), String(_selected_oil.effect_text), "%d 胜" % int(_selected_oil.charges)]))
		fill_cost_row(_cost_row, data.costs, data.stock, true, false)
		var reason := String(data.reason)
		UI.set_copy(_reason_lbl, reason)
		_reason_lbl.visible = not reason.is_empty()
		for i in _bottle_btns:
			(_bottle_btns[i] as Control).queue_redraw()
		for b in _banner_btns:
			b.queue_redraw()
		_firebox_btn.disabled = not _can_brew
		_firebox_btn.queue_redraw()

	func _trigger_banner(team_idx: int) -> void:
		if _selected_oil.is_empty():
			return
		var apply_offers: Array = _selected_oil.get("apply_actions", [])
		var a_ok := team_idx < apply_offers.size() and bool(apply_offers[team_idx].ok)
		var stock_n := int(_selected_oil.stock)
		var to: Dictionary = _team_oils[team_idx] if team_idx < _team_oils.size() else {}
		var locked := bool(to.get("locked", false))
		var brew_direct := (not a_ok) and stock_n <= 0 and (not locked) and _can_brew
		if a_ok or brew_direct:
			apply_team_triggered.emit(team_idx, brew_direct)
		else:
			sound_requested.emit("locked_thud")

	func _on_bottle_gui_input(ev: InputEvent, idx: int, btn: Button) -> void:
		if idx >= _oils.size():
			return
		var oil: Dictionary = _oils[idx]
		var oid := String(oil.id)
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := ev as InputEventMouseButton
			if mb.pressed:
				_dragging_oil_idx = idx
				_dragging_oil_id = oid
				_drag_origin = btn.position + mb.position
				_drag_pos = _drag_origin
				_drag_active = false
				if _selected_id != oid:
					sound_requested.emit("cork_pop")
					oil_selected.emit(oid)
			else:
				if _drag_active and _dragging_oil_id == oid:
					var drop_p := btn.position + mb.position
					for t in _banner_btns.size():
						var b: Button = _banner_btns[t]
						if Rect2(b.position, b.size).has_point(drop_p):
							_trigger_banner(t)
							break
				_dragging_oil_idx = -1
				_dragging_oil_id = ""
				_drag_active = false
				if _fx_layer != null:
					_fx_layer.queue_redraw()
		elif ev is InputEventMouseMotion and _dragging_oil_id == oid:
			var cur := btn.position + (ev as InputEventMouseMotion).position
			_drag_pos = cur
			if cur.distance_to(_drag_origin) > 12.0:
				_drag_active = true
				for b in _banner_btns:
					b.queue_redraw()
				if _fx_layer != null:
					_fx_layer.queue_redraw()

	func _tick_table(dt: float) -> void:
		if _pour_anim_t > 0.0:
			_pour_anim_t = maxf(0.0, _pour_anim_t - dt * 2.2)

	func _draw_bottle_cubby(btn: Button, idx: int) -> void:
		if idx >= _oils.size():
			return
		var oil: Dictionary = _oils[idx]
		var oid := String(oil.id)
		var is_sel := (oid == _selected_id)
		var hov := btn.is_hovered()
		var stock := int(oil.stock)
		var acc := Color(String(oil.get("accent", "c25036")))
		var w := btn.size.x
		var shelf_y := 152.0
		var lift := 5.0 if (is_sel or hov) else 0.0
		if is_sel or hov:
			ShopCraftChrome.draw_soft_glow(btn, Vector2(w * 0.5, 92.0), 62.0, Color(acc.r, acc.g, acc.b, 0.42 if is_sel else 0.22))
		btn.draw_rect(Rect2(w * 0.5 - 26.0, shelf_y - 4.0, 52.0, 6.0), Color(0.05, 0.02, 0.01, 0.48))
		var btex: Texture2D = InteriorArt.oil_bottle_texture(idx)
		if btex != null:
			var tint := Color.WHITE if stock > 0 or is_sel else Color(0.76, 0.72, 0.68, 0.78)
			btn.draw_texture_rect(btex, Rect2(roundf(w * 0.5 - 32.0), roundf(shelf_y - 96.0 - lift), 64.0, 96.0), false, tint)
		var tag_r := Rect2(w * 0.5 - 46.0, shelf_y + 4.0, 92.0, 30.0)
		btn.draw_rect(Rect2(tag_r.position + Vector2(0, 2), tag_r.size), Color(0.05, 0.02, 0.01, 0.42))
		btn.draw_rect(tag_r, Color("fcf4e4") if is_sel else Color("e8dcc2"))
		if is_sel:
			btn.draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 3.0), acc)
		var fc := Typography.CAPTION
		if fc != null:
			var label := "%s  %s" % [String(oil.name).left(2), ("×%d" % stock) if stock > 0 else "—"]
			var lsz := Typography.text_size(fc, label, 11)
			Typography.draw_text(btn, fc, Vector2(roundf(tag_r.get_center().x - lsz.x * 0.5), tag_r.position.y + 19.0), label, 11, UI.INK)

	func _draw_firebox_overlay() -> void:
		var w := _firebox_btn.size.x
		var h := _firebox_btn.size.y
		var hov := _firebox_btn.is_hovered()
		if hov and _can_brew:
			ShopCraftChrome.draw_soft_glow(_firebox_btn, Vector2(w * 0.5, h * 0.5), 56.0, Color(1.0, 0.56, 0.20, 0.36))
		var fh := Typography.HEADING
		if fh != null:
			var txt := CopyFormat.join_meta(["添火熬制", "+1"]) if _can_brew else "资材不足"
			var tsz := Typography.text_size(fh, txt, 12)
			var plate_w := maxf(tsz.x + 22.0, 108.0)
			var pr := Rect2(roundf((w - plate_w) * 0.5), h - 24.0, plate_w, 22.0)
			_firebox_btn.draw_rect(pr, Color(0.08, 0.04, 0.02, 0.84))
			_firebox_btn.draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 1.5), Color("e8b25a", 0.58 if _can_brew else 0.22))
			var col := Color("fff4cf") if (_can_brew and hov) else (Color("f7dc9c") if _can_brew else Color("b59b84", 0.72))
			Typography.draw_text(_firebox_btn, fh, Vector2(roundf((w - tsz.x) * 0.5), h - 9.0), txt, 12, col)

	func _draw_war_banner(btn: Button, team_idx: int) -> void:
		var w := btn.size.x
		var h := btn.size.y
		var to: Dictionary = _team_oils[team_idx] if team_idx < _team_oils.size() else {}
		var active_name := String(to.get("name", ""))
		var charges := int(to.get("charges", 0))
		var has_oil := not active_name.is_empty() and charges > 0
		var locked := bool(to.get("locked", false))
		var apply_offers: Array = _selected_oil.get("apply_actions", [])
		var can_apply := team_idx < apply_offers.size() and bool(apply_offers[team_idx].ok)
		var stock_n := int(_selected_oil.get("stock", 0))
		var brew_direct := (not can_apply) and stock_n <= 0 and (not locked) and _can_brew
		var interactive := can_apply or brew_direct
		var hov := btn.is_hovered() and interactive
		var drag_over := _drag_active and interactive and Rect2(btn.position, btn.size).has_point(_drag_pos)

		var acc := Color("b8432e") if team_idx == 0 else Color("3c648f")
		var cloth := Color("f8f1e2") if (hov or drag_over) else (Color("f0e5ce") if has_oil else Color("e3d6bc"))
		if locked:
			cloth = Color("cec3ae")
		btn.draw_rect(Rect2(6.0, 8.0, w - 12.0, h - 14.0), cloth)
		btn.draw_rect(Rect2(6.0, 8.0, 6.0, h - 14.0), acc if not locked else Color("8a7c6c"))
		if has_oil or drag_over:
			ShopCraftChrome.draw_soft_glow(btn, Vector2(w * 0.5, h * 0.5), 110.0, Color(_oil_tint.r, _oil_tint.g, _oil_tint.b, 0.24 if drag_over else 0.12))
		var btex: Texture2D = MapChrome.team_banner_texture(team_idx, true)
		if btex != null:
			btn.draw_texture_rect(btex, Rect2(26.0, roundf((h - 40.0) * 0.5), 40.0, 40.0), false)
		var fh := Typography.HEADING
		var fc := Typography.CAPTION
		if fh != null:
			var base_name := String(to.get("label", Glossary.team_name(team_idx)))
			var tlbl := CopyFormat.join_meta([base_name, "远征中"]) if locked else base_name
			Typography.draw_text(btn, fh, Vector2(82.0, 46.0), tlbl, 16, UI.INK if not locked else UI.MUTED)
		if fc != null:
			var sub := ""
			if has_oil:
				sub = CopyFormat.join_meta([active_name.left(2), "余 %d 胜" % charges])
			elif drag_over:
				sub = "松手倾倒涂抹"
			elif can_apply:
				sub = "涂抹药油"
			elif brew_direct:
				sub = "现煮并涂抹"
			else:
				sub = "远征中" if locked else "材料不足"
			var scol := UI.GREEN if has_oil else (UI.SEAL if (brew_direct or drag_over) else UI.MUTED)
			Typography.draw_text(btn, fc, Vector2(82.0, 74.0), sub, 12, scol)
		var max_pips := clampi(maxi(int(_selected_oil.get("charges", 3)), charges), 3, 5)
		var start_x := w - 28.0 - float(max_pips - 1) * 18.0
		var cy := h * 0.5
		for pi in max_pips:
			var px := start_x + float(pi) * 18.0
			var lit := has_oil and pi < charges
			btn.draw_circle(Vector2(px, cy), 6.0, Color("437846") if lit else Color(0.52, 0.45, 0.36, 0.28))
			if lit:
				btn.draw_circle(Vector2(px - 1.8, cy - 1.8), 2.0, Color("d8f5c9"))

	func _draw_table_fx(canvas: Control) -> void:
		var center := Vector2(560.0, 330.0)
		var rx := 124.0
		var ry := 22.0
		var pts := PackedVector2Array()
		for i in 28:
			var a := float(i) / 28.0 * TAU
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		canvas.draw_colored_polygon(pts, _oil_tint.darkened(0.18))
		var pts2 := PackedVector2Array()
		for i in 24:
			var a := float(i) / 24.0 * TAU
			pts2.append(center + Vector2(cos(a) * (rx * 0.72), sin(a) * (ry * 0.65)))
		canvas.draw_colored_polygon(pts2, _oil_tint.lightened(0.16))
		if motion_enabled:
			for b in _bubbles:
				var f := fposmod(_clock * float(b.spd) + float(b.phase), 1.0)
				var bx := center.x + float(b.rx) * rx * 0.78
				var by := center.y + float(b.ry) * ry * 0.65
				var rad := float(b.rad) * sin(f * PI)
				if rad > 0.8:
					canvas.draw_arc(Vector2(bx, by), rad, 0.0, TAU, 12, _oil_tint.lightened(0.55), 1.4, true)
			for s in 4:
				var sf := fposmod(_clock * 0.36 + float(s) * 0.25, 1.0)
				var sx := center.x + float(s - 1.5) * 44.0 + sin(_clock * 2.0 + float(s)) * 10.0
				var sy := center.y - 8.0 - sf * 56.0
				canvas.draw_rect(Rect2(sx - 10.0, sy, 20.0, 5.0), Color(_oil_tint.lightened(0.55).r, _oil_tint.lightened(0.55).g, _oil_tint.lightened(0.55).b, sin(sf * PI) * 0.30))
		if _drag_active and _dragging_oil_idx >= 0:
			var btex: Texture2D = InteriorArt.oil_bottle_texture(_dragging_oil_idx)
			if btex != null:
				canvas.draw_set_transform(_drag_pos, -0.72, Vector2.ONE)
				canvas.draw_texture_rect(btex, Rect2(-26.0, -39.0, 52.0, 78.0), false)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				for b in _banner_btns:
					if Rect2(b.position, b.size).has_point(_drag_pos):
						for d in 3:
							var df := fposmod(_clock * 4.2 + float(d) * 0.33, 1.0)
							canvas.draw_circle(_drag_pos + Vector2(-20.0, 14.0 + df * 36.0), 3.5 * (1.0 - df * 0.4), _oil_tint.lightened(0.35))
						break
