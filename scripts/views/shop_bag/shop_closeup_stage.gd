extends Control
## 商铺全画幅实景特写案台（1120 × 700）：
## 彻底取代旧版右侧 696px 深木表单面板与顶部文字标签条，直接在实景器物上完成交易：
## - 特惠摊（daily）：绀青暖帘 + 绯红毛毡长案 + 4 漆座实物 + 挂 5 枚铜钱的物理黄铜招财福铃
## - 百货架（staples）：满墙三层厚杉木多宝格（5+5+4 共 14 品一屏全览，零滚动条）+ 未解锁牛皮封纸火漆印
## - 寄售柜（sell）：左半蓝染刺子绣包袱布（布角翻页）+ 右半实时阻尼摇摆物理黄铜天平 + 按需清冗余小钱袋
## - 行商车（caravan）：集市日彩旗木货车车厢 + 3 件大比例限量货
## 支持「实物拖拽 + 器物轻点」双轨交互、滚轮调份数、边缘相邻实景器物直切、巴掌大手抄和纸便签与铃子活态陪伴。

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")
const CampNpcSprites = preload("res://scripts/views/camp/camp_npc_sprites.gd")
const ForgeButtons = preload("res://scripts/views/forge/forge_craft_buttons.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const ShopCloseupDraw = preload("res://scripts/views/shop_bag/shop_closeup_draw.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/textures/walnut_grain.png")
const BAMBOO_TEX: Texture2D = preload("res://assets/ui/textures/bamboo_grain.png")
const CLOSEUP_SHADER: Shader = preload("res://assets/shop/shaders/shop_closeup.gdshader")

signal shop_action_requested(action: String, payload: String)
signal station_switch_requested(station_key: String)
signal close_requested()
signal proprietor_clicked()
signal sound_requested(kind: String)

const SELL_PAGE_SIZE := 9
const DRAG_THRESHOLD := 8.0

# State
var station := ""
var motion_enabled := true
var daylight := Vector3.ZERO
var _snapshot: Dictionary = {}
var _shop: Dictionary = {}
var _camp_hub: Dictionary = {}
var _caravan_active := false
var _embedded_in_camp := false

# Selection & quantity state
var sel_daily_slot := 0
var sel_staple_id := ""
var staple_qty := 1
var sel_sell_key := ""
var sell_qty := 1
var sell_page := 0
var sel_caravan_idx := 0
var _has_picked_item := false
var _clear_curios_armed := false

# Live layout hitboxes (computed for current 1120x700 viewport)
var _item_slots: Array[Dictionary] = [] # [{rect, kind, key, idx, row, locked, sold, icon_tex, price_text, ...}]
var _tray_rect := Rect2()
var _note_rect := Rect2()
var _coinbox_rect := Rect2()
var _osuzu_rect := Rect2()
var _bell_rect := Rect2()
var _order_tag_rect := Rect2()
var _order_popover: PanelContainer
var _order_popover_list: VBoxContainer
var _scale_left_pan_rect := Rect2()
var _scale_right_pan_rect := Rect2()
var _curio_pouch_rect := Rect2()
var _cloth_corner_rect := Rect2()
var _peek_left_rect := Rect2()
var _peek_right_rect := Rect2()
var _peek_left_station := ""
var _peek_right_station := ""
var _fixture_bounds := Rect2()

# Pointer & drag state
var _hover_slot_idx := -1
var _hover_zone := "" # "", "tray", "coinbox", "osuzu", "bell", "scale_right", "curio_pouch", "cloth_corner", "peek_left", "peek_right"
var _press_active := false
var _press_pos := Vector2.ZERO
var _press_slot_idx := -1
var _press_on_bell := false
var _bell_pull_px := 0.0
var _dragging := false
var _drag_pos := Vector2.ZERO
var _drag_slot: Dictionary = {}

# Physics & living animation state
var _time := 0.0
var _open_t := 0.0
var _cursor_pos := Vector2(560.0, 350.0)
var _cursor_active := 0.0
var _bell_angle := 0.0
var _bell_vel := 0.0
var _tassel_angle := 0.0
var _tassel_vel := 0.0
var _scale_angle := 0.0
var _scale_target_angle := 0.0
var _scale_vel := 0.0
var _coinbox_shake := 0.0
var _coinbox_lid_open := 0.0
var _tray_bounce := 0.0
var _tray_bounce_vel := 0.0
var _drag_prev_pos := Vector2.ZERO
var _drag_tilt := 0.0
var _drag_tilt_vel := 0.0
var _drag_lift := 0.0
var _cloth_ripple := 0.0
var _cloth_ripple_pos := Vector2(320.0, 270.0)
var _abacus_flick := 0.0
var _osuzu_mood := "idle" # "idle", "look", "happy", "shake", "bell"
var _osuzu_mood_timer := 0.0
var _osuzu_bubble: Dictionary = {} # {text, heart, life, max_life}
var _coins_fx: Array[Dictionary] = [] # [{from, to, t, dur, arc}]
var _wrap_fx: Array[Dictionary] = [] # [{pos, t, dur}]
var _sparkles_fx: Array[Dictionary] = [] # [{pos, vel, t, dur, col, sz}]
var _stamp_fx: Dictionary = {} # {glyph, pos, t, dur}
var _purse_flash := 0.0
var _deal_counter := 0

# Embedded compact palm-sized washi appraisal note (real nodes for crisp RichText icons + accessible seal button)
var _note_panel: PanelContainer
var _note_title: Label
var _note_owned: Label
var _note_desc: ResourceText
var _note_reason: ResourceText
var _note_qty_row: HBoxContainer
var _note_seal_btn: Button
var _primary_cb: Callable = Callable()
var _primary_enabled := false
var _primary_reason := ""
var _primary_block_kind := "" # "", "sold", "locked", "full", "shortage"
var _primary_price_text := ""

# Canvas & GPU candle/sunbeam lighting overlay
var _canvas: Control
var _light_overlay: ColorRect
var _light_mat: ShaderMaterial


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_canvas = Control.new()
	_canvas.name = "CloseupCanvas"
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_stage)
	add_child(_canvas)

	_light_overlay = ColorRect.new()
	_light_overlay.name = "CloseupLightOverlay"
	_light_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_light_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light_overlay.color = Color.WHITE
	_light_mat = ShaderMaterial.new()
	_light_mat.shader = CLOSEUP_SHADER
	_light_overlay.material = _light_mat
	add_child(_light_overlay)
	_sync_light_uniforms()

	_build_washi_note()
	resized.connect(_relayout)
	mouse_exited.connect(_on_mouse_exited)
	MotionGuard.bind(self, _sync_motion)
	_sync_motion()


func _build_washi_note() -> void:
	_note_panel = PanelContainer.new()
	_note_panel.name = "WashiAppraisalNote"
	_note_panel.visible = false
	_note_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_note_panel.add_theme_stylebox_override("panel", UI.padded_ornament("f6eedb", "d8caa8", 13.0, 9.0, "panel", false, "washi_inlay"))
	_note_panel.draw.connect(_draw_note_surface)
	add_child(_note_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	_note_panel.add_child(col)

	# Row 1: Title + Owned count + Bamboo Quantity Tallies
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	col.add_child(hdr)

	_note_title = Label.new()
	_note_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_title.clip_text = true
	Typography.apply(_note_title, &"heading")
	_note_title.add_theme_font_size_override("font_size", 14)
	_note_title.add_theme_color_override("font_color", UI.INK)
	hdr.add_child(_note_title)

	_note_owned = Label.new()
	Typography.apply(_note_owned, &"caption")
	_note_owned.add_theme_font_size_override("font_size", 11)
	_note_owned.add_theme_color_override("font_color", UI.MUTED)
	hdr.add_child(_note_owned)

	_note_qty_row = HBoxContainer.new()
	_note_qty_row.add_theme_constant_override("separation", 4)
	hdr.add_child(_note_qty_row)

	# Row 2: Single concise hand-copied description with inline resource icons
	_note_desc = ResourceText.description_label("", UI.MUTED, 12)
	_note_desc.name = "OfferDescription"
	_note_desc.role = &"body"
	_note_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_note_desc)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(0, 1)
	rule.color = Color(0.54, 0.44, 0.30, 0.24)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(rule)

	# Row 3: Shortage/Block reason (left) + Tactile Carved Seal Button (right)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	col.add_child(foot)

	_note_reason = ResourceText.description_label("", Color("a83b28"), 11)
	_note_reason.name = "NoteReason"
	_note_reason.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_reason.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(_note_reason)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(spacer)

	_note_seal_btn = Button.new()
	_note_seal_btn.name = "PrimarySeal"
	_note_seal_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_note_seal_btn.set_meta("ui_custom_audio", true)
	ForgeButtons.style_forge_seal(_note_seal_btn, Vector2(158, 36))
	_note_seal_btn.add_theme_font_size_override("font_size", 13)
	UI.set_icon_surface(_note_seal_btn, &"dark")
	_note_seal_btn.pressed.connect(execute_primary)
	foot.add_child(_note_seal_btn)

	# Hand-copied washi popover for Merchant Order Tag (daily stall)
	_order_popover = PanelContainer.new()
	_order_popover.name = "MerchantOrderSlip"
	_order_popover.visible = false
	_order_popover.z_index = 25
	UI.set_panel_style(_order_popover, UI.padded_ornament("f6eedc", "c9b896", 12.0, 10.0, "panel", false, "washi_inlay"))
	_order_popover.draw.connect(func():
		var s := _order_popover.size
		if s.x > 16.0 and s.y > 16.0:
			UI.draw_washi_grain(_order_popover, Rect2(Vector2.ZERO, s), 0.24, Color(1.0, 0.98, 0.92))
			_order_popover.draw_rect(Rect2(0.0, 0.0, s.x, 3.0), Color("8c3626")))
	add_child(_order_popover)
	_order_popover_list = VBoxContainer.new()
	UI.set_spacing(_order_popover_list, 6)
	_order_popover.add_child(_order_popover_list)


func _draw_note_surface() -> void:
	var s := _note_panel.size
	if s.x < 24.0 or s.y < 24.0:
		return
	UI.draw_washi_grain(_note_panel, Rect2(Vector2.ZERO, s), 0.24, Color(1.0, 0.98, 0.92))
	# Subtle hand-folded top-right washi dog-ear & quiet vermilion merchant watermark at bottom-left
	var ear := PackedVector2Array([Vector2(s.x - 11.0, 0.0), Vector2(s.x, 11.0), Vector2(s.x - 11.0, 11.0)])
	_note_panel.draw_colored_polygon(ear, Color("e3d6b8"))
	if _note_reason == null or not _note_reason.visible:
		var sr := Rect2(14.0, s.y - 36.0, 24.0, 24.0)
		_note_panel.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.07))
		_note_panel.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.28), false, 1.2)
		var fh: Font = Typography.HEADING
		if fh != null:
			var glyph := GameText.shop_bag_ui("shop_page.fill_sell_counter_2") if station == "sell" else GameText.shop_bag_ui("shop_page.fill_daily_stall_2")
			var gw := Typography.text_width(fh, glyph, 11)
			Typography.draw_text(_note_panel, fh, Vector2(sr.get_center().x - gw * 0.5, sr.position.y + 16.0), glyph, 11, Color(0.74, 0.22, 0.16, 0.38))


## ── Public API ───────────────────────────────────────────────────────────────
func set_embedded_in_camp(embedded: bool) -> void:
	_embedded_in_camp = embedded
	_relayout()


func set_environment(dl: Vector3) -> void:
	daylight = dl
	_sync_light_uniforms()
	_queue_redraw_all()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_bell_angle = 0.0
		_bell_vel = 0.0
		_tassel_angle = 0.0
		_tassel_vel = 0.0
		_scale_angle = _scale_target_angle
		_scale_vel = 0.0
		_coinbox_shake = 0.0
		_coinbox_lid_open = 0.0
		_tray_bounce = 0.0
		_tray_bounce_vel = 0.0
		_drag_tilt = 0.0
		_drag_tilt_vel = 0.0
		_drag_lift = 0.0
		_cloth_ripple = 0.0
		_abacus_flick = 0.0
		_coins_fx.clear()
		_wrap_fx.clear()
		_sparkles_fx.clear()
		_stamp_fx = {}
		_purse_flash = 0.0
	_sync_light_uniforms()
	_sync_motion()
	_queue_redraw_all()


func open_station(next_station: String, snapshot: Dictionary, caravan_active: bool) -> void:
	var changed := (station != next_station)
	station = next_station
	_caravan_active = caravan_active
	_snapshot = snapshot
	_shop = snapshot.get("shop", {})
	_camp_hub = snapshot.get("camp_hub", {})
	_clear_curios_armed = false
	_close_order_popover()
	_cancel_drag()
	if changed:
		_has_picked_item = true
		_open_t = 0.0 if motion_enabled else 1.0
		_scale_angle = 0.0
		_scale_vel = 0.0
		if station == "sell":
			sell_page = 0
	visible = not station.is_empty()
	_rebuild_data_and_note()
	_sync_motion()
	_queue_redraw_all()


func refresh(snapshot: Dictionary, caravan_active: bool) -> void:
	_snapshot = snapshot
	_shop = snapshot.get("shop", {})
	_camp_hub = snapshot.get("camp_hub", {})
	_caravan_active = caravan_active
	if not visible or station.is_empty():
		return
	_rebuild_data_and_note()
	_queue_redraw_all()


func close_stage() -> void:
	station = ""
	visible = false
	_cancel_drag()
	_clear_curios_armed = false
	_close_order_popover()
	_note_panel.visible = false
	_sync_motion()


func set_open_progress(t: float) -> void:
	_open_t = clampf(t, 0.0, 1.0)
	modulate.a = clampf(_open_t * 1.35, 0.0, 1.0)
	_sync_light_uniforms()
	_queue_redraw_all()


func show_osuzu_speech(line: String, is_heart := false) -> void:
	if line.is_empty():
		return
	_osuzu_bubble = {"text": line, "heart": is_heart, "life": 0.0, "max_life": 3.4}
	_sync_motion()
	_queue_redraw_all()


func is_dragging() -> bool:
	return _dragging


func cancel_drag() -> void:
	_cancel_drag()
	_queue_redraw_all()


func osuzu_anchor_pos() -> Vector2:
	return _osuzu_rect.get_center() if _osuzu_rect.size.x > 1.0 else Vector2(180.0, 560.0)


func has_scrollbar() -> bool:
	return false


func can_execute_primary() -> bool:
	return _primary_enabled and _primary_cb.is_valid()


func primary_seal_button() -> Button:
	return _note_seal_btn


func primary_seal_source_text() -> String:
	return _primary_price_text


func note_reason_label() -> ResourceText:
	return _note_reason


func offer_description_label() -> ResourceText:
	return _note_desc


func item_slot_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for slot: Dictionary in _item_slots:
		out.append(slot.rect)
	return out


func get_active_station() -> String:
	return station


func get_selected_key() -> String:
	match station:
		"daily":
			return str(sel_daily_slot)
		"staples":
			return sel_staple_id
		"sell":
			return sel_sell_key
		"caravan":
			return str(sel_caravan_idx)
	return ""


func tray_drop_rect() -> Rect2:
	return _scale_left_pan_rect if station == "sell" else _tray_rect


func scale_left_pan_rect() -> Rect2:
	return _scale_left_pan_rect


func scale_right_pan_rect() -> Rect2:
	return _scale_right_pan_rect


func curio_pouch_rect() -> Rect2:
	return _curio_pouch_rect


func coinbox_rect() -> Rect2:
	return _coinbox_rect


func bell_hit_rect() -> Rect2:
	return _bell_rect


func play_deal_preview_fx(glyph := "", swing_bell := false) -> void:
	var g := glyph if not glyph.is_empty() else GameText.shop_bag_ui("shop_closeup.buy_stamp")
	_celebrate_buy(_tray_rect.get_center(), g)
	if swing_bell and motion_enabled:
		_bell_vel = 8.0


func peek_rects() -> Dictionary:
	return {
		"left": {"station": _peek_left_station, "rect": _peek_left_rect},
		"right": {"station": _peek_right_station, "rect": _peek_right_rect},
	}


func execute_primary() -> void:
	if _primary_enabled and _primary_cb.is_valid():
		_primary_cb.call()
	else:
		_trigger_shortage_feedback(_primary_block_kind)


func trigger_bell_restock() -> bool:
	if station != "daily":
		return false
	var restock: Dictionary = _shop.get("restock", {})
	if not bool(restock.get("ok", false)):
		var used := int(restock.get("used", 0))
		var max_n := maxi(1, int(restock.get("max", 5)))
		_trigger_shortage_feedback("sold" if used >= max_n else "shortage")
		return false
	_bell_vel = 14.0 if motion_enabled else 0.0
	_osuzu_mood = "bell"
	_osuzu_mood_timer = 1.15 if motion_enabled else 0.0
	show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_bell"), true)
	_trigger_stamp(GameText.shop_bag_ui("shop_page.fill_daily_stall_3"), _bell_rect.get_center())
	sound_requested.emit("lucky_bell")
	shop_action_requested.emit("shop_restock", "")
	_sync_motion()
	return true


func adjust_quantity(step: int) -> bool:
	if step == 0 or station.is_empty():
		return false
	if station == "staples":
		var next_q := 5 if (step > 0 and staple_qty == 1) else (1 if (step < 0 and staple_qty == 5) else staple_qty)
		if next_q != staple_qty:
			staple_qty = next_q
			_flick_abacus()
			_rebuild_data_and_note()
			return true
	elif station == "sell":
		var sel := _current_sell_row()
		if sel.is_empty():
			return false
		var max_q := maxi(1, int(sel.qty))
		var opts: Array[int] = [1]
		if max_q >= 5:
			opts.append(5)
		if max_q > 1 and not opts.has(max_q):
			opts.append(max_q)
		var cur_i := opts.find(sell_qty)
		if cur_i < 0:
			cur_i = 0
		var next_i := clampi(cur_i + (1 if step > 0 else -1), 0, opts.size() - 1)
		if opts[next_i] != sell_qty:
			sell_qty = opts[next_i]
			_flick_abacus()
			_impulse_scale(0.18 if step > 0 else -0.14)
			_rebuild_data_and_note()
			return true
	return false


func select_staple(item_id: String) -> void:
	sel_staple_id = item_id
	_has_picked_item = true
	_rebuild_data_and_note()


func select_daily_slot(slot_idx: int) -> void:
	sel_daily_slot = slot_idx
	_has_picked_item = true
	_rebuild_data_and_note()


func select_sell_key(key: String) -> void:
	sel_sell_key = key
	sell_qty = 1
	_has_picked_item = true
	_rebuild_data_and_note()


## ── Motion & Physics Loop ────────────────────────────────────────────────────
func _sync_light_uniforms() -> void:
	if _light_mat == null:
		return
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	_light_mat.set_shader_parameter("time_sec", _time)
	_light_mat.set_shader_parameter("night_weight", clampf(daylight.x, 0.0, 1.0))
	_light_mat.set_shader_parameter("dusk_weight", clampf(daylight.y, 0.0, 1.0))
	_light_mat.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
	_light_mat.set_shader_parameter("cursor_uv", Vector2(clampf(_cursor_pos.x / vw, 0.0, 1.0), clampf(_cursor_pos.y / vh, 0.0, 1.0)))
	_light_mat.set_shader_parameter("cursor_active", _cursor_active)
	_light_mat.set_shader_parameter("intensity", clampf(_open_t, 0.0, 1.0))


func _has_active_fx() -> bool:
	return (
		absf(_bell_angle) > 0.004 or absf(_bell_vel) > 0.004
		or absf(_tassel_angle) > 0.004 or absf(_tassel_vel) > 0.004
		or absf(_scale_angle - _scale_target_angle) > 0.003 or absf(_scale_vel) > 0.003
		or absf(_tray_bounce) > 0.003 or absf(_tray_bounce_vel) > 0.004
		or absf(_drag_tilt) > 0.004 or absf(_drag_tilt_vel) > 0.004
		or _coinbox_shake > 0.005 or _coinbox_lid_open > 0.005
		or _cloth_ripple > 0.005 or _abacus_flick > 0.005 or _osuzu_mood_timer > 0.005
		or not _osuzu_bubble.is_empty() or not _coins_fx.is_empty() or not _wrap_fx.is_empty()
		or not _sparkles_fx.is_empty() or not _stamp_fx.is_empty() or _purse_flash > 0.005 or _dragging
	)


func _sync_motion() -> void:
	var active := visible and (motion_enabled or _has_active_fx())
	MotionGuard.sync(self, active)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if motion_enabled:
		_time += dt
		# Hanging brass bell damped pendulum + second-order lagging silk tassel pendulum
		var bell_acc := -62.0 * _bell_angle - 4.2 * _bell_vel
		_bell_vel += bell_acc * dt
		_bell_angle = clampf(_bell_angle + _bell_vel * dt, -0.58, 0.58)
		if absf(_bell_angle) < 0.002 and absf(_bell_vel) < 0.01:
			_bell_angle = 0.0
			_bell_vel = 0.0
		var tassel_target := _bell_angle * 1.45 - _bell_vel * 0.06
		var tas_acc := 42.0 * (tassel_target - _tassel_angle) - 5.0 * _tassel_vel
		_tassel_vel += tas_acc * dt
		_tassel_angle = clampf(_tassel_angle + _tassel_vel * dt, -0.85, 0.85)
		if absf(_tassel_angle - tassel_target) < 0.002 and absf(_tassel_vel) < 0.01:
			_tassel_angle = tassel_target
			_tassel_vel = 0.0

		# Brass balance scale damped spring
		var sc_acc := 46.0 * (_scale_target_angle - _scale_angle) - 5.6 * _scale_vel
		_scale_vel += sc_acc * dt
		_scale_angle = clampf(_scale_angle + _scale_vel * dt, -0.34, 0.34)
		if absf(_scale_angle - _scale_target_angle) < 0.0015 and absf(_scale_vel) < 0.005:
			_scale_angle = _scale_target_angle
			_scale_vel = 0.0

		# Lacquer tray elastic cushion bounce (squash & stretch)
		var tb_acc := -140.0 * _tray_bounce - 11.5 * _tray_bounce_vel
		_tray_bounce_vel += tb_acc * dt
		_tray_bounce = clampf(_tray_bounce + _tray_bounce_vel * dt, -0.25, 0.35)
		if absf(_tray_bounce) < 0.002 and absf(_tray_bounce_vel) < 0.01:
			_tray_bounce = 0.0
			_tray_bounce_vel = 0.0

		# Dragged item velocity-driven pendulum inertia tilt & elastic lift
		if _dragging:
			var vel_x := clampf((_drag_pos.x - _drag_prev_pos.x) / maxf(0.008, dt), -900.0, 900.0)
			_drag_prev_pos = _drag_pos
			var target_tilt := clampf(-vel_x * 0.00055, -0.36, 0.36)
			var dt_acc := 92.0 * (target_tilt - _drag_tilt) - 9.5 * _drag_tilt_vel
			_drag_tilt_vel += dt_acc * dt
			_drag_tilt = clampf(_drag_tilt + _drag_tilt_vel * dt, -0.42, 0.42)
			_drag_lift = minf(1.0, _drag_lift + dt * 9.0)
		else:
			_drag_tilt = lerpf(_drag_tilt, 0.0, minf(1.0, dt * 14.0))
			_drag_tilt_vel = 0.0
			_drag_lift = maxf(0.0, _drag_lift - dt * 10.0)

		_coinbox_shake = maxf(0.0, _coinbox_shake - dt * 3.8)
		_coinbox_lid_open = maxf(0.0, _coinbox_lid_open - dt * 2.1)
		_cloth_ripple = maxf(0.0, _cloth_ripple - dt * 2.4)
		_abacus_flick = maxf(0.0, _abacus_flick - dt * 3.2)
		_purse_flash = maxf(0.0, _purse_flash - dt * 2.4)
		if _osuzu_mood_timer > 0.0:
			_osuzu_mood_timer = maxf(0.0, _osuzu_mood_timer - dt)
			if _osuzu_mood_timer <= 0.0:
				_osuzu_mood = "idle"
		# Update coin cascade arcs + spawn micro gold dust on arrival
		for i in range(_coins_fx.size() - 1, -1, -1):
			var c: Dictionary = _coins_fx[i]
			c["t"] = float(c["t"]) + dt
			if float(c["t"]) >= float(c["dur"]):
				_spawn_sparkles(c["to"], 3, Color("ffe594"))
				_coins_fx.remove_at(i)
		# Update cloth wrap bursts
		for i in range(_wrap_fx.size() - 1, -1, -1):
			var w: Dictionary = _wrap_fx[i]
			w["t"] = float(w["t"]) + dt
			if float(w["t"]) >= float(w["dur"]):
				_wrap_fx.remove_at(i)
		# Update golden dust sparkles
		for i in range(_sparkles_fx.size() - 1, -1, -1):
			var sp: Dictionary = _sparkles_fx[i]
			sp["t"] = float(sp["t"]) + dt
			sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * dt
			sp["vel"] = (sp["vel"] as Vector2) * (1.0 - minf(0.9, dt * 3.8)) + Vector2(0.0, 26.0) * dt
			if float(sp["t"]) >= float(sp["dur"]):
				_sparkles_fx.remove_at(i)
		# Update vermilion stamp
		if not _stamp_fx.is_empty():
			_stamp_fx["t"] = float(_stamp_fx["t"]) + dt
			if float(_stamp_fx["t"]) >= float(_stamp_fx["dur"]):
				_stamp_fx = {}
	if not _osuzu_bubble.is_empty():
		_osuzu_bubble["life"] = float(_osuzu_bubble["life"]) + dt
		if float(_osuzu_bubble["life"]) >= float(_osuzu_bubble["max_life"]):
			_osuzu_bubble = {}
	_sync_light_uniforms()
	_queue_redraw_all()
	if not motion_enabled and not _has_active_fx():
		_sync_motion()


func _queue_redraw_all() -> void:
	if _canvas != null:
		_canvas.queue_redraw()
	if _note_panel != null:
		_note_panel.queue_redraw()


## ── Data & Layout Builder ────────────────────────────────────────────────────
func _ordered_stations() -> Array[String]:
	var arr: Array[String] = ["daily", "sell", "staples"]
	if _caravan_active:
		arr.push_front("caravan")
	return arr


func _relayout() -> void:
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0

	# Edge peek rects for seamless diegetic adjacent-station navigation
	var order := _ordered_stations()
	var idx := order.find(station)
	_peek_left_station = ""
	_peek_right_station = ""
	if idx >= 0 and order.size() > 1:
		_peek_left_station = order[posmod(idx - 1, order.size())]
		_peek_right_station = order[posmod(idx + 1, order.size())]
	_peek_left_rect = Rect2(0.0, 146.0, 68.0, 290.0)
	_peek_right_rect = Rect2(vw - 68.0, 146.0, 68.0, 290.0)

	# Foreground wooden counter zones
	_osuzu_rect = Rect2(106.0, 496.0, 118.0, 148.0)
	_tray_rect = Rect2(318.0, 512.0, 158.0, 138.0)
	_note_rect = Rect2(502.0, 514.0, 376.0, 134.0)
	_coinbox_rect = Rect2(906.0, 524.0, 110.0, 116.0)
	_bell_rect = Rect2(918.0, 82.0, 106.0, 292.0)
	_order_tag_rect = Rect2(914.0, 386.0, 108.0, 76.0)
	_scale_left_pan_rect = Rect2(598.0, 224.0, 156.0, 150.0)
	_scale_right_pan_rect = Rect2(818.0, 224.0, 156.0, 150.0)
	_curio_pouch_rect = Rect2(914.0, 366.0, 92.0, 84.0)
	_cloth_corner_rect = Rect2(448.0, 408.0, 96.0, 60.0)

	match station:
		"daily":
			_fixture_bounds = Rect2(92.0, 66.0, 944.0, 412.0)
		"staples":
			_fixture_bounds = Rect2(96.0, 66.0, 928.0, 412.0)
		"sell":
			_fixture_bounds = Rect2(92.0, 74.0, 936.0, 404.0)
		"caravan":
			_fixture_bounds = Rect2(118.0, 86.0, 884.0, 392.0)
		_:
			_fixture_bounds = Rect2(96.0, 72.0, 928.0, 404.0)

	if _note_panel != null:
		_note_panel.position = _note_rect.position
		_note_panel.size = _note_rect.size
		_note_panel.custom_minimum_size = _note_rect.size


func _rebuild_data_and_note() -> void:
	_relayout()
	_item_slots.clear()
	_primary_cb = Callable()
	_primary_enabled = false
	_primary_reason = ""
	_primary_price_text = ""

	if station.is_empty():
		if _note_panel != null:
			_note_panel.visible = false
		return

	match station:
		"daily":
			_populate_daily()
		"staples":
			_populate_staples()
		"sell":
			_populate_sell()
		"caravan":
			_populate_caravan()
	_queue_redraw_all()


func _clear_qty_buttons() -> void:
	for c in _note_qty_row.get_children():
		_note_qty_row.remove_child(c)
		c.queue_free()


func _set_note_content(title: String, owned_txt: String, desc_rt: String, seal_label: String, enabled: bool, reason: String, cb: Callable, block_kind := "") -> void:
	_note_panel.visible = true
	UI.set_copy(_note_title, title)
	UI.set_copy(_note_owned, owned_txt)
	_note_owned.visible = not owned_txt.is_empty()
	_note_desc.set_description(desc_rt)
	_note_desc.visible = not desc_rt.is_empty()

	_primary_enabled = enabled
	_primary_cb = cb if enabled else Callable()
	_primary_reason = reason
	_primary_block_kind = "" if enabled else block_kind
	_primary_price_text = seal_label

	_note_seal_btn.accessibility_name = UI.Glossary.resolve_copy(seal_label)
	UI.set_copy(_note_seal_btn, seal_label)
	_note_seal_btn.disabled = not enabled

	var show_reason := (not enabled) and not reason.is_empty()
	_note_reason.visible = show_reason
	if show_reason:
		_note_reason.set_description(ResourceText.mark_amounts(reason))


func _populate_daily() -> void:
	_clear_qty_buttons()
	var offers: Array = _shop.get("daily", [])
	if offers.is_empty():
		_note_panel.visible = false
		return
	sel_daily_slot = clampi(sel_daily_slot, 0, offers.size() - 1)
	var start_x := 134.0
	var gap := 190.0
	for i in offers.size():
		var row: Dictionary = offers[i]
		var cx := start_x + float(i) * gap + 82.0
		var r := Rect2(cx - 76.0, 174.0, 152.0, 240.0)
		_item_slots.append({
			"rect": r,
			"item_center": Vector2(cx, 286.0),
			"kind": "daily",
			"idx": i,
			"key": str(i),
			"row": row,
			"locked": false,
			"sold": int(row.remaining) <= 0,
			"icon_tex": UIIcons.texture_at(ItemIcons.id_for(String(row.icon_id)), 56),
			"price": int(row.price),
			"discount_pct": int(row.discount_pct),
			"remaining": int(row.remaining),
			"stock": int(row.stock),
			"rarity": String(row.get("rarity", "common")),
			"selected": i == sel_daily_slot,
		})

	var cur: Dictionary = offers[sel_daily_slot]
	var act: Dictionary = cur.action
	var desc := CopyCatalog.item_desc_for_rich_text(String(cur.target_id), String(cur.desc))
	var slot_i := sel_daily_slot
	var price := int(cur.price)
	var seal_txt := GameText.shop_bag_ui("shop_page.fill_daily_stall", true) % price
	var rem_txt := "%d/%d" % [int(cur.remaining), int(cur.stock)]
	var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
	var blk := ""
	if not bool(act.ok):
		blk = "sold" if int(cur.remaining) <= 0 else ("shortage" if gold < price else "full")
	_set_note_content(String(cur.name), rem_txt, desc, seal_txt, bool(act.ok), String(act.reason), func():
		_execute_daily_buy(slot_i), blk)


func _execute_daily_buy(slot_i: int) -> void:
	var offers: Array = _shop.get("daily", [])
	if slot_i < 0 or slot_i >= offers.size():
		return
	var row: Dictionary = offers[slot_i]
	var act: Dictionary = row.action
	if not bool(act.ok):
		var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
		var blk := "sold" if int(row.remaining) <= 0 else ("shortage" if gold < int(row.price) else "full")
		_trigger_shortage_feedback(blk)
		return
	_celebrate_buy(_tray_rect.get_center(), GameText.shop_bag_ui("shop_closeup.buy_stamp"))
	shop_action_requested.emit("shop_buy_daily", str(slot_i))


func _populate_staples() -> void:
	_clear_qty_buttons()
	var staples: Array = _shop.get("staples", [])
	if staples.is_empty():
		_note_panel.visible = false
		return

	var supplies: Array[Dictionary] = []
	var gifts: Array[Dictionary] = []
	var sel_row: Dictionary = {}
	for r_raw in staples:
		var r: Dictionary = r_raw
		if String(r.id) == sel_staple_id:
			sel_row = r
		if String(r.get("category", "")) == "gifts":
			gifts.append(r)
		else:
			supplies.append(r)
	if sel_row.is_empty():
		sel_row = staples[0]
		sel_staple_id = String(sel_row.id)

	var rows_data: Array = [
		supplies.slice(0, mini(5, supplies.size())),
		supplies.slice(5) if supplies.size() > 5 else [],
		gifts,
	]
	var row_ys := [88.0, 214.0, 340.0]
	for ri in rows_data.size():
		var group: Array = rows_data[ri]
		if group.is_empty():
			continue
		var count := group.size()
		var shelf_x0 := 178.0
		var shelf_w := 818.0
		var cell_w := shelf_w / float(maxi(5, count))
		var offset_x := (shelf_w - cell_w * float(count)) * 0.5
		for ci in count:
			var r: Dictionary = group[ci]
			var rid := String(r.id)
			var cx := shelf_x0 + offset_x + (float(ci) + 0.5) * cell_w
			var y0: float = row_ys[ri]
			var rect := Rect2(cx - 64.0, y0, 128.0, 114.0)
			_item_slots.append({
				"rect": rect,
				"item_center": Vector2(cx, y0 + 50.0),
				"kind": "staples",
				"idx": _item_slots.size(),
				"key": rid,
				"row": r,
				"locked": not bool(r.unlocked),
				"sold": false,
				"camp_req": int(r.camp),
				"icon_tex": UIIcons.texture_at(ItemIcons.id_for(String(r.icon_id)), 50),
				"price": int(r.price),
				"owned": int(r.owned),
				"rarity": String(r.get("rarity", "common")),
				"selected": rid == sel_staple_id,
			})

	# Bamboo quantity tallies (×1 / ×5) embedded cleanly on the palm washi note
	for bv in sel_row.quotes:
		var qv := int(bv)
		var nb := Button.new()
		UI.set_copy(nb, "×%d" % qv)
		nb.set_meta("ui_custom_audio", true)
		ForgeButtons.style_bamboo_notch(nb, staple_qty == qv)
		nb.pressed.connect(func():
			if staple_qty != qv:
				staple_qty = qv
				_flick_abacus()
				_rebuild_data_and_note())
		_note_qty_row.add_child(nb)

	var quote: Dictionary = sel_row.quotes[staple_qty]
	var total := int(quote.gold_cost)
	var sid := String(sel_row.id)
	var sq := staple_qty
	var desc := CopyCatalog.item_desc_for_rich_text(sid, String(sel_row.desc))
	var owned_str := GameText.shop_bag_ui("shop_closeup.owned") % int(sel_row.owned)
	var seal_txt := GameText.shop_bag_ui("shop_page.fill_staples_shelves", true) % total
	var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
	var blk := ""
	if not bool(quote.ok):
		blk = "locked" if not bool(sel_row.unlocked) else ("shortage" if gold < total else "full")
	_set_note_content(String(sel_row.name), owned_str, desc, seal_txt, bool(quote.ok), String(quote.reason), func():
		_execute_staple_buy(sid, sq), blk)


func _execute_staple_buy(sid: String, sq: int) -> void:
	for r_raw in _shop.get("staples", []):
		var r: Dictionary = r_raw
		if String(r.id) == sid:
			if not bool(r.unlocked):
				sound_requested.emit("paper")
				_osuzu_mood = "shake"
				_osuzu_mood_timer = 0.85 if motion_enabled else 0.0
				show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_locked"), false)
				return
			var q: Dictionary = r.quotes.get(sq, r.quotes.get(1, {}))
			if not bool(q.get("ok", false)):
				var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
				var blk := "shortage" if gold < int(q.get("gold_cost", 0)) else "full"
				_trigger_shortage_feedback(blk)
				return
			_celebrate_buy(_tray_rect.get_center(), GameText.shop_bag_ui("shop_closeup.buy_stamp"))
			shop_action_requested.emit("shop_buy_staple", "%s@%d" % [sid, sq])
			return


func _current_sell_row() -> Dictionary:
	var rows: Array = _shop.get("sell_rows", [])
	for r_raw in rows:
		var r: Dictionary = r_raw
		if String(r.key) == sel_sell_key:
			return r
	return rows[0] if not rows.is_empty() else {}


func _populate_sell() -> void:
	_clear_qty_buttons()
	var rows: Array = _shop.get("sell_rows", [])
	if rows.is_empty():
		sel_sell_key = ""
		sell_qty = 1
		sell_page = 0
		_scale_target_angle = 0.0
		if not motion_enabled:
			_scale_angle = 0.0
		_set_note_content(
			GameText.shop_bag_ui("shop_page.fill_sell_counter"),
			"",
			CopyCatalog.SHOP["sell_empty"],
			GameText.shop_bag_ui("shop_page.fill_sell_counter"),
			false,
			"",
			Callable(),
			"sold"
		)
		return

	var total_pages := maxi(1, int(ceil(float(rows.size()) / float(SELL_PAGE_SIZE))))
	sell_page = clampi(sell_page, 0, total_pages - 1)

	var sel_row := _current_sell_row()
	sel_sell_key = String(sel_row.key)
	var max_q := maxi(1, int(sel_row.qty))
	sell_qty = clampi(sell_qty, 1, max_q)
	var payout := int(sel_row.unit_price) * sell_qty

	# Target brass scale tilt angle based on appraisal value (heavier gold leans right pan gently down, or item down)
	_scale_target_angle = clampf(0.05 + log(float(maxi(1, payout))) * 0.026, 0.06, 0.20)
	if not motion_enabled:
		_scale_angle = _scale_target_angle

	# Populate 3x3 items spread cleanly on left indigo furoshiki cloth
	var start_i := sell_page * SELL_PAGE_SIZE
	var end_i := mini(rows.size(), start_i + SELL_PAGE_SIZE)
	var cloth_x0 := 124.0
	var cloth_y0 := 112.0
	var col_w := 134.0
	var row_h := 114.0
	for i in range(start_i, end_i):
		var local_i := i - start_i
		var r: Dictionary = rows[i]
		var rkey := String(r.key)
		var col_i := local_i % 3
		var row_i := int(local_i / 3)
		var cx := cloth_x0 + (float(col_i) + 0.5) * col_w
		var cy := cloth_y0 + (float(row_i) + 0.5) * row_h
		var rect := Rect2(cx - 56.0, cy - 48.0, 112.0, 98.0)
		_item_slots.append({
			"rect": rect,
			"item_center": Vector2(cx, cy - 6.0),
			"kind": "sell",
			"idx": i,
			"key": rkey,
			"row": r,
			"locked": false,
			"sold": false,
			"icon_tex": UIIcons.texture_at(ItemIcons.id_for(String(r.icon_id)), 50),
			"price": int(r.unit_price),
			"qty": int(r.qty),
			"rarity": String(r.get("rarity", "common")),
			"selected": rkey == sel_sell_key,
		})

	# Quantity bamboo tallies on the Daifukucho washi note
	if max_q > 1:
		var opts: Array[int] = [1]
		if max_q >= 5:
			opts.append(5)
		if max_q > 1 and not opts.has(max_q):
			opts.append(max_q)
		for qv: int in opts:
			var nb := Button.new()
			var lbl := (GameText.shop_bag_ui("shop_closeup.sell_all_short") % qv) if (qv == max_q and qv != 1 and qv != 5) else ("×%d" % qv)
			UI.set_copy(nb, lbl)
			nb.set_meta("ui_custom_audio", true)
			ForgeButtons.style_bamboo_notch(nb, sell_qty == qv)
			var pick := qv
			nb.pressed.connect(func():
				if sell_qty != pick:
					sell_qty = pick
					_flick_abacus()
					_impulse_scale(0.16)
					_rebuild_data_and_note())
			_note_qty_row.add_child(nb)

	var prop: Dictionary = _shop.get("proprietor", {})
	var bonus_pct := int(prop.get("sell_bonus_pct", 0))
	var bonus_txt := (GameText.shop_bag_ui("shop_page.fill_sell_counter_4") % bonus_pct) if bonus_pct > 0 else ""
	var desc_txt := GameText.shop_bag_ui("bag_page.append_provenance_rows.val_txt_5", true) % [int(sel_row.unit_price), bonus_txt]
	var owned_txt := GameText.shop_bag_ui("shop_closeup.owned") % max_q
	var kind := String(sel_row.kind)
	var rid := String(sel_row.id)
	var ruid := int(sel_row.get("uid", 0))
	var osuzu_note := String(sel_row.get("osuzu_note", ""))
	var sq := sell_qty
	var seal_txt := GameText.shop_bag_ui("shop_page.fill_sell_counter_5", true) % payout
	_set_note_content(String(sel_row.name), owned_txt, desc_txt, seal_txt, true, "", func():
		_execute_sell(kind, rid, ruid, sq, osuzu_note))


func _execute_sell(kind: String, rid: String, ruid: int, sq: int, osuzu_note := "") -> void:
	_celebrate_sell()
	if not osuzu_note.is_empty():
		show_osuzu_speech(osuzu_note, true)
	if kind == "item":
		shop_action_requested.emit("shop_sell_item", "%s@%d" % [rid, sq])
	elif kind == "material":
		shop_action_requested.emit("shop_sell_material", "%s@%d" % [rid, sq])
	elif kind == "inscription":
		shop_action_requested.emit("shop_sell_inscription", str(ruid))
	elif kind == "fish":
		shop_action_requested.emit("forage_sell_fish", "%s@%d" % [rid, sq])


func _populate_caravan() -> void:
	_clear_qty_buttons()
	var offers: Array = _camp_hub.get("caravan_offers", [])
	if offers.is_empty():
		_set_note_content(
			GameText.shop_bag_ui("shop_page.fill_caravan_stall"),
			"",
			GameText.shop_bag_ui("shop_page.fill_caravan_stall_2"),
			GameText.shop_bag_ui("shop_page.fill_caravan_stall"),
			false,
			"",
			Callable()
		)
		return
	sel_caravan_idx = clampi(sel_caravan_idx, 0, offers.size() - 1)
	var start_x := 174.0
	var gap := 268.0
	for i in offers.size():
		var raw: Dictionary = offers[i]
		var reward: Dictionary = raw.reward
		var item_id: String
		var item_name: String
		var amount: int
		if reward.has("oil_id"):
			item_id = "oil_" + String(reward.oil_id)
			item_name = UI.Glossary.oil_name(String(reward.oil_id))
			amount = int(reward.oil_qty)
		else:
			var resource_id := String(reward.keys()[0])
			item_id = UI.resource_symbol(resource_id)
			item_name = UI.Glossary.resource_name(resource_id)
			amount = int(reward[resource_id])
		var cx := start_x + float(i) * gap + 112.0
		var r := Rect2(cx - 104.0, 146.0, 208.0, 274.0)
		_item_slots.append({
			"rect": r,
			"item_center": Vector2(cx, 266.0),
			"kind": "caravan",
			"idx": i,
			"key": String(raw.get("id", "")),
			"row": raw,
			"item_name": item_name,
			"amount": amount,
			"locked": false,
			"sold": bool(raw.get("bought", false)),
			"icon_tex": UIIcons.texture_at(ItemIcons.id_for(item_id), 68),
			"cost_bundle": raw.cost,
			"selected": i == sel_caravan_idx,
		})

	var cur: Dictionary = offers[sel_caravan_idx]
	var cur_id := String(cur.get("id", ""))
	var cur_bought := bool(cur.get("bought", false))
	var act: Dictionary = cur.get("action", {})
	var can_buy := (not cur_bought) and bool(act.get("ok", false))
	var bought_n := (_camp_hub.get("caravan_bought", []) as Array).size()
	var payment := CopyFormat.resource_bundle(cur.cost, CopyFormat.META_SPACE, false, false, "", true)
	var seal_txt := GameText.shop_bag_ui("shop_page.fill_caravan_stall.btn_txt") if cur_bought else (GameText.shop_bag_ui("shop_page.fill_caravan_stall_5") % payment)
	var prog_txt := "%d / %d" % [bought_n, offers.size()]
	var desc_txt := String(cur.get("subtitle", ""))
	var reason := "" if cur_bought else String(act.get("reason", ""))
	var blk := ""
	if not can_buy:
		var gold := int(_shop.get("gold", _snapshot.get("gold", 0)))
		var g_cost := int(cur.cost.get("gold", 0))
		blk = "sold" if cur_bought else ("shortage" if (g_cost > 0 and gold < g_cost) else "full")
	_set_note_content(String(cur.get("title", "")), prog_txt, desc_txt, seal_txt, can_buy, reason, func():
		_execute_caravan_buy(cur_id, can_buy, blk), blk)


func _execute_caravan_buy(cur_id: String, can_buy: bool, block_kind: String) -> void:
	if not can_buy:
		_trigger_shortage_feedback(block_kind)
		return
	var stamp_g := GameText.shop_bag_ui("shop_closeup.swap_stamp") if cur_id == "barter" else GameText.shop_bag_ui("shop_closeup.buy_stamp")
	_celebrate_buy(_tray_rect.get_center(), stamp_g)
	shop_action_requested.emit("camp_caravan_buy", cur_id)


## ── Tactile Effects & Audio Helpers ──────────────────────────────────────────
func _flick_abacus() -> void:
	_abacus_flick = 1.0 if motion_enabled else 0.0
	_osuzu_mood = "look"
	_osuzu_mood_timer = 0.55 if motion_enabled else 0.0
	sound_requested.emit("abacus_clack")
	_sync_motion()


func _impulse_scale(vel: float) -> void:
	if motion_enabled:
		_scale_vel += vel * 3.4
	sound_requested.emit("shop_scale_tip")
	_sync_motion()


func _trigger_stamp(glyph: String, pos: Vector2) -> void:
	if not motion_enabled:
		return
	_stamp_fx = {"glyph": glyph, "pos": pos, "t": 0.0, "dur": 0.62}
	_sync_motion()


func _spawn_coin_cascade(from_pos: Vector2, to_pos: Vector2, count := 5) -> void:
	if not motion_enabled:
		return
	for i in range(count):
		_coins_fx.append({
			"from": from_pos + Vector2(float(i - count / 2) * 5.0, float(i % 2) * 4.0),
			"to": to_pos + Vector2(float((i % 3) - 1) * 6.0, 0.0),
			"t": -float(i) * 0.045,
			"dur": 0.36,
			"arc": 56.0 + float(i % 3) * 14.0,
		})
	_purse_flash = 1.0
	_sync_motion()


func _spawn_sparkles(origin: Vector2, count := 8, col := Color("ffe694")) -> void:
	if not motion_enabled:
		return
	for i in range(count):
		var ang := (float(i) / float(maxi(1, count))) * TAU + fposmod(_time * 7.3 + float(i) * 1.7, 0.8)
		var spd := 34.0 + float((i * 19) % 44)
		_sparkles_fx.append({
			"pos": origin + Vector2(cos(ang) * 4.0, sin(ang) * 4.0),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 22.0),
			"t": 0.0,
			"dur": 0.34 + float(i % 3) * 0.09,
			"col": col,
			"sz": 2.0 + float(i % 2),
		})
	_sync_motion()


func _celebrate_buy(center: Vector2, stamp_glyph: String) -> void:
	_deal_counter += 1
	_osuzu_mood = "happy"
	_osuzu_mood_timer = 1.05 if motion_enabled else 0.0
	_abacus_flick = 1.0 if motion_enabled else 0.0
	if motion_enabled:
		_coinbox_lid_open = 1.0
		_tray_bounce_vel = 5.8
		_wrap_fx.append({"pos": center, "t": 0.0, "dur": 0.44})
		_spawn_sparkles(center, 10, Color("ffe594"))
	_spawn_coin_cascade(Vector2(66.0, 74.0), _coinbox_rect.position + Vector2(_coinbox_rect.size.x * 0.5, 16.0), 6)
	_trigger_stamp(stamp_glyph, center)
	sound_requested.emit("shop_coin_cascade")
	if _deal_counter % 2 == 1:
		var key := "shop_closeup.osuzu_deal_1" if (_deal_counter % 4 == 1) else "shop_closeup.osuzu_deal_2"
		show_osuzu_speech(GameText.shop_bag_ui(key), true)
	_sync_motion()


func _celebrate_sell() -> void:
	_deal_counter += 1
	_osuzu_mood = "happy"
	_osuzu_mood_timer = 1.05 if motion_enabled else 0.0
	_abacus_flick = 1.0 if motion_enabled else 0.0
	_impulse_scale(-0.48)
	_spawn_coin_cascade(_scale_right_pan_rect.get_center(), Vector2(66.0, 74.0), 6)
	_spawn_sparkles(_scale_right_pan_rect.get_center(), 10, Color("ffea9c"))
	_trigger_stamp(GameText.shop_bag_ui("shop_closeup.sell_stamp"), _scale_right_pan_rect.get_center())
	sound_requested.emit("shop_coin_cascade")
	if _deal_counter % 2 == 1:
		var key := "shop_closeup.osuzu_sell_1" if (_deal_counter % 4 == 1) else "shop_closeup.osuzu_sell_2"
		show_osuzu_speech(GameText.shop_bag_ui(key), true)
	_sync_motion()


func _trigger_shortage_feedback(block_kind: String) -> void:
	_coinbox_shake = 1.0 if motion_enabled else 0.0
	_osuzu_mood = "shake"
	_osuzu_mood_timer = 0.85 if motion_enabled else 0.0
	sound_requested.emit("shop_shortage_knock")
	match block_kind:
		"sold":
			show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_sold"), false)
		"full":
			show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_full"), false)
		"locked":
			show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_locked"), false)
		_:
			show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_short"), false)
	_sync_motion()


## ── Input: Dual-Track Drag & Click + Wheel Quantity + Edge Peeks ─────────────
func _on_mouse_exited() -> void:
	_hover_slot_idx = -1
	_hover_zone = ""
	_cursor_active = 0.0
	SkyHoverRibbon.set_cursor_safe(self, Control.CURSOR_ARROW)
	_sync_light_uniforms()
	_queue_redraw_all()


func _cancel_drag() -> void:
	_press_active = false
	_press_slot_idx = -1
	_press_on_bell = false
	_bell_pull_px = 0.0
	_dragging = false
	_drag_slot = {}


func _hit_slot(pos: Vector2) -> int:
	for i in _item_slots.size():
		if (_item_slots[i].rect as Rect2).has_point(pos):
			return i
	return -1


func _hit_zone(pos: Vector2) -> String:
	if not _peek_left_station.is_empty() and _peek_left_rect.has_point(pos):
		return "peek_left"
	if not _peek_right_station.is_empty() and _peek_right_rect.has_point(pos):
		return "peek_right"
	if station == "daily" and _bell_rect.has_point(pos):
		return "bell"
	if station == "daily" and _has_order_tag() and _order_tag_rect.has_point(pos):
		return "order_tag"
	if station == "sell":
		if (int(_shop.get("dup_curio_count", 0)) + int(_shop.get("dup_trinket_count", 0))) > 0 and _curio_pouch_rect.has_point(pos):
			return "curio_pouch"
		if _sell_total_pages() > 1 and _cloth_corner_rect.has_point(pos):
			return "cloth_corner"
		if _scale_right_pan_rect.has_point(pos) and not _shop.get("sell_rows", []).is_empty():
			return "scale_right"
	else:
		if _tray_rect.has_point(pos):
			return "tray"
	if _coinbox_rect.has_point(pos):
		return "coinbox"
	if _osuzu_rect.has_point(pos):
		return "osuzu"
	return ""


func _sell_total_pages() -> int:
	var n := (_shop.get("sell_rows", []) as Array).size()
	return maxi(1, int(ceil(float(n) / float(SELL_PAGE_SIZE))))


func _gui_input(event: InputEvent) -> void:
	if not visible or station.is_empty():
		return

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var pos := mm.position
		_cursor_pos = pos
		_cursor_active = 1.0
		_sync_light_uniforms()
		if _press_on_bell:
			var pull := clampf(pos.y - _press_pos.y, 0.0, 28.0)
			_bell_pull_px = pull
			_bell_angle = clampf((pos.x - _bell_rect.get_center().x) * 0.004, -0.35, 0.35)
			_queue_redraw_all()
			accept_event()
			return
		if _press_active and _press_slot_idx >= 0 and _press_slot_idx < _item_slots.size():
			if not _dragging and pos.distance_to(_press_pos) >= DRAG_THRESHOLD:
				var slot: Dictionary = _item_slots[_press_slot_idx]
				if not bool(slot.locked) and not bool(slot.sold):
					_dragging = true
					_drag_slot = slot
					_drag_pos = pos
					_drag_prev_pos = pos
					_drag_tilt = 0.0
					_drag_tilt_vel = 0.0
					_drag_lift = 0.0 if motion_enabled else 1.0
					_osuzu_mood = "look"
					_osuzu_mood_timer = 1.5 if motion_enabled else 0.0
					sound_requested.emit("shop_pick")
					_sync_motion()
			if _dragging:
				_drag_pos = pos
				_queue_redraw_all()
				accept_event()
				return

		var next_slot := _hit_slot(pos)
		var next_zone := "" if next_slot >= 0 else _hit_zone(pos)
		if next_zone == "bell" and _hover_zone != "bell":
			if motion_enabled:
				_bell_vel += 4.2
			sound_requested.emit("shop_bell_brush")
			_sync_motion()
		if next_slot != _hover_slot_idx or next_zone != _hover_zone:
			_hover_slot_idx = next_slot
			_hover_zone = next_zone
			var interactive := (next_slot >= 0) or (not next_zone.is_empty())
			SkyHoverRibbon.set_cursor_safe(self, Control.CURSOR_POINTING_HAND if interactive else Control.CURSOR_ARROW)
			_queue_redraw_all()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var pos := mb.position
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var dir := 1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			if station == "sell" and Rect2(92.0, 82.0, 464.0, 400.0).has_point(pos) and _sell_total_pages() > 1:
				var next_p := posmod(sell_page - dir, _sell_total_pages())
				if next_p != sell_page:
					sell_page = next_p
					sound_requested.emit("shop_wrap_cloth")
					_rebuild_data_and_note()
					accept_event()
					return
			if adjust_quantity(dir):
				accept_event()
				return
			return

		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _dragging:
				_cancel_drag()
				_queue_redraw_all()
			elif _order_popover != null and _order_popover.visible:
				_close_order_popover()
			elif _clear_curios_armed:
				_clear_curios_armed = false
				_queue_redraw_all()
			else:
				close_requested.emit()
			accept_event()
			return

		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _order_popover != null and _order_popover.visible and not _order_popover.get_rect().has_point(pos) and not _order_tag_rect.has_point(pos):
					_close_order_popover()
				_press_pos = pos
				_press_active = true
				_press_slot_idx = _hit_slot(pos)
				_press_on_bell = (station == "daily" and _bell_rect.has_point(pos))
				if _press_slot_idx >= 0 or _press_on_bell:
					accept_event()
					return
				var z := _hit_zone(pos)
				if not z.is_empty():
					_handle_zone_click(z)
					_press_active = false
					accept_event()
					return
				# Clicking outside the physical fixture & counter returns cleanly to panoramic room
				if not _fixture_bounds.has_point(pos) and pos.y < 484.0:
					_press_active = false
					close_requested.emit()
					accept_event()
					return
			else:
				# Mouse released
				if _press_on_bell:
					_press_on_bell = false
					_bell_pull_px = 0.0
					trigger_bell_restock()
					_press_active = false
					accept_event()
					return
				if _dragging:
					_complete_drag_drop(pos)
					accept_event()
					return
				if _press_active and _press_slot_idx >= 0 and _press_slot_idx < _item_slots.size():
					_handle_slot_click(_press_slot_idx)
					_press_active = false
					_press_slot_idx = -1
					accept_event()
					return
				_cancel_drag()


func _handle_slot_click(idx: int) -> void:
	var slot: Dictionary = _item_slots[idx]
	_clear_curios_armed = false
	if bool(slot.locked):
		sound_requested.emit("paper")
		_osuzu_mood = "shake"
		_osuzu_mood_timer = 0.85 if motion_enabled else 0.0
		show_osuzu_speech(GameText.shop_bag_ui("shop_closeup.osuzu_locked"), false)
		sel_staple_id = String(slot.key)
		_rebuild_data_and_note()
		return
	var kind := String(slot.kind)
	match kind:
		"daily":
			sel_daily_slot = int(slot.idx)
			sound_requested.emit("shop_place")
			if motion_enabled:
				_tray_bounce_vel = 4.6
				_spawn_sparkles(_tray_rect.get_center(), 5, Color("f7dc8d"))
			_flick_abacus()
			_rebuild_data_and_note()
		"staples":
			sel_staple_id = String(slot.key)
			sound_requested.emit("shop_place")
			if motion_enabled:
				_tray_bounce_vel = 4.6
				_spawn_sparkles(_tray_rect.get_center(), 5, Color("f7dc8d"))
			_flick_abacus()
			_rebuild_data_and_note()
		"sell":
			sel_sell_key = String(slot.key)
			sell_qty = 1
			sound_requested.emit("shop_place")
			if motion_enabled:
				_cloth_ripple = 1.0
				_cloth_ripple_pos = slot.item_center
			_impulse_scale(0.24)
			_rebuild_data_and_note()
		"caravan":
			sel_caravan_idx = int(slot.idx)
			sound_requested.emit("shop_place")
			if motion_enabled:
				_tray_bounce_vel = 4.6
				_spawn_sparkles(_tray_rect.get_center(), 5, Color("f7dc8d"))
			_flick_abacus()
			_rebuild_data_and_note()


func _complete_drag_drop(pos: Vector2) -> void:
	var slot := _drag_slot
	_cancel_drag()
	if slot.is_empty():
		_queue_redraw_all()
		return
	var kind := String(slot.kind)
	if kind == "sell":
		var on_left := _scale_left_pan_rect.grow(36.0).has_point(pos)
		var on_right := _scale_right_pan_rect.grow(32.0).has_point(pos) or _coinbox_rect.grow(24.0).has_point(pos)
		if on_left or on_right:
			var already_sel := (String(slot.key) == sel_sell_key)
			sel_sell_key = String(slot.key)
			if not already_sel:
				sell_qty = 1
			_rebuild_data_and_note()
			if on_right:
				execute_primary()
			else:
				_impulse_scale(0.32)
				sound_requested.emit("shop_place")
		else:
			sound_requested.emit("shop_place")
	else:
		var on_drop := _tray_rect.grow(42.0).has_point(pos) or _coinbox_rect.grow(28.0).has_point(pos) or _note_rect.has_point(pos)
		if on_drop:
			match kind:
				"daily":
					sel_daily_slot = int(slot.idx)
					_rebuild_data_and_note()
					execute_primary()
				"staples":
					sel_staple_id = String(slot.key)
					_rebuild_data_and_note()
					execute_primary()
				"caravan":
					sel_caravan_idx = int(slot.idx)
					_rebuild_data_and_note()
					execute_primary()
		else:
			sound_requested.emit("shop_place")
	_queue_redraw_all()


func _handle_zone_click(zone: String) -> void:
	match zone:
		"peek_left":
			if not _peek_left_station.is_empty():
				sound_requested.emit("shop_wrap_cloth")
				station_switch_requested.emit(_peek_left_station)
		"peek_right":
			if not _peek_right_station.is_empty():
				sound_requested.emit("shop_wrap_cloth")
				station_switch_requested.emit(_peek_right_station)
		"osuzu":
			proprietor_clicked.emit()
		"tray", "coinbox", "scale_right":
			execute_primary()
		"cloth_corner":
			var pages := _sell_total_pages()
			if pages > 1:
				sell_page = posmod(sell_page + 1, pages)
				sound_requested.emit("shop_wrap_cloth")
				_rebuild_data_and_note()
		"curio_pouch":
			if _clear_curios_armed:
				_clear_curios_armed = false
				_celebrate_sell()
				if int(_shop.get("dup_curio_count", 0)) > 0:
					shop_action_requested.emit("shop_sell_curios_all", "")
				if int(_shop.get("dup_trinket_count", 0)) > 0:
					shop_action_requested.emit("shop_sell_trinkets_all", "")
			else:
				_clear_curios_armed = true
				sound_requested.emit("abacus_clack")
				_queue_redraw_all()
		"order_tag":
			toggle_order_popover()


func _has_order_tag() -> bool:
	var order: Dictionary = _shop.get("order", {})
	return int(_shop.get("order_owned", 0)) > 0 or not order.is_empty()


func _close_order_popover() -> void:
	if _order_popover != null:
		_order_popover.visible = false


func is_order_popover_open() -> bool:
	return _order_popover != null and _order_popover.visible


func toggle_order_popover() -> void:
	if _order_popover == null or not _has_order_tag():
		return
	if _order_popover.visible:
		_close_order_popover()
		sound_requested.emit("paper")
		return
	_rebuild_order_popover()
	_order_popover.reset_size()
	var sz := _order_popover.get_combined_minimum_size()
	var bounds := Rect2(Vector2.ZERO, size if size.x > 100.0 else Vector2(1120.0, 700.0))
	var pos := HoverPlacement.place(_order_tag_rect, sz, bounds.grow(-HoverPlacement.MARGIN), 8.0)
	_order_popover.position = pos
	_order_popover.size = sz
	_order_popover.visible = true
	sound_requested.emit("paper")


func _rebuild_order_popover() -> void:
	for child in _order_popover_list.get_children():
		_order_popover_list.remove_child(child)
		child.queue_free()
	var order: Dictionary = _shop.get("order", {})
	var current := String(order.get("category", ""))
	var owned := int(_shop.get("order_owned", 0))
	var hdr := HBoxContainer.new()
	UI.set_spacing(hdr, 6)
	hdr.add_child(UI.icon_rect(ItemIcons.id_for("merchant_order_tag"), 18))
	var title := Label.new()
	title.theme_type_variation = &"InkSectionTitle"
	UI.set_copy(title, GameText.interface("expedition_supplies.order_slip_title") % owned)
	Typography.apply(title, &"heading", 13)
	hdr.add_child(title)
	_order_popover_list.add_child(hdr)
	var explain := Label.new()
	explain.theme_type_variation = &"CaptionLabel"
	explain.custom_minimum_size = Vector2(246, 0)
	explain.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.set_copy(explain, GameText.interface("expedition_supplies.order_slip_explain"))
	Typography.apply(explain, &"caption", 11)
	_order_popover_list.add_child(explain)
	for cat: String in ["supplies", "gifts"]:
		var btn := Button.new()
		btn.name = "OrderOption_" + cat
		btn.custom_minimum_size = Vector2(246, 30)
		UI.style_cedar_slip_button(btn, 10.0, 4.0)
		var opt_label := GameText.interface("expedition_supplies.order_menu_supplies") if cat == "supplies" else GameText.interface("expedition_supplies.order_menu_gifts")
		UI.set_copy(btn, opt_label)
		btn.disabled = owned <= 0 or current == cat
		var pick := cat
		btn.pressed.connect(func():
			_close_order_popover()
			_trigger_stamp(GameText.shop_bag_ui("shop_page.fill_daily_stall_2"), _order_tag_rect.get_center())
			sound_requested.emit("seal")
			shop_action_requested.emit("bag_use", "merchant_order_tag@" + pick))
		_order_popover_list.add_child(btn)
	if not current.is_empty():
		var cancel_btn := Button.new()
		cancel_btn.name = "OrderOption_cancel"
		cancel_btn.custom_minimum_size = Vector2(246, 28)
		UI.style_cedar_slip_button(cancel_btn, 10.0, 4.0)
		UI.set_copy(cancel_btn, GameText.interface("expedition_supplies.order_menu_cancel"))
		cancel_btn.pressed.connect(func():
			_close_order_popover()
			sound_requested.emit("wood")
			shop_action_requested.emit("bag_use", "merchant_order_tag@cancel"))
		_order_popover_list.add_child(cancel_btn)
	var note := Label.new()
	note.theme_type_variation = &"WashiCaptionMuted"
	note.custom_minimum_size = Vector2(246, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.set_copy(note, GameText.interface("expedition_supplies.order_menu_note"))
	Typography.apply(note, &"caption", 11)
	_order_popover_list.add_child(note)


## ── Master Diegetic Renderer (delegated to shop_closeup_draw.gd) ────────────
func _draw_stage() -> void:
	ShopCloseupDraw.draw_stage(self)
