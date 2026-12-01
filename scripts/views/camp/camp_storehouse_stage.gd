extends "res://scripts/views/shared/interior_stage_base.gd"
## Full-bleed 1120x700 skeuomorphic Japanese Kura Storehouse ("土藏库房") stage:
## - 560x350 pure-code procedural pixel Kura interior (2x nearest-neighbor) with real-time daylight/weather shader
## - 8 physical storage bays (gold coffer + 6 material racks + mithril celestial pedestal) with dynamic stacked props
## - Dimly lit empty bays for unproduced zero-stock materials
## - Animated wooden supply handcart & pixel courier rolling across cedar floorboards
## - Delivery bounce, warm alcove flash & floating "+N" popups rising directly above each bay's wooden tally plaque

signal shelf_selected(resource_id: String)
signal empty_clicked
signal doorway_exit_requested
signal bay_hovered(resource_id: String)
signal cart_interacted

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const InteriorArt = preload("res://scripts/views/camp/storehouse_interior_art.gd")
const InteriorShader = preload("res://assets/camp/storehouse/storehouse_interior.gdshader")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const GOODS_ATLAS: Texture2D = preload("res://assets/camp/storehouse/storehouse_goods_atlas.png")
const HANDCART_TEX: Texture2D = preload("res://assets/camp/storehouse/storehouse_handcart.png")

const GOODS_ROW := {
	"gold": 0,
	"wood": 1,
	"iron": 2,
	"hide": 3,
	"dust": 4,
	"ash": 5,
	"amber": 6,
	"metal": 7,
}
const GOODS_CELL_W := 96.0
const GOODS_CELL_H := 48.0

static var BAYS := [
	{"id": "gold", "label": GameText.camp_ui("camp_storehouse_stage.bays.gold.label"), "col": Color("d8a43e"), "hi": Color("f9e08e"), "dark": Color("8f5c1a")},
	{"id": "wood", "label": GameText.camp_ui("camp_storehouse_stage.bays.wood.label"), "col": Color("8e613a"), "hi": Color("c89d65"), "dark": Color("543720")},
	{"id": "iron", "label": GameText.camp_ui("camp_storehouse_stage.bays.iron.label"), "col": Color("7d8d98"), "hi": Color("b8c8d2"), "dark": Color("46525a")},
	{"id": "hide", "label": GameText.camp_ui("camp_storehouse_stage.bays.hide.label"), "col": Color("9b663f"), "hi": Color("c99264"), "dark": Color("613c21")},
	{"id": "dust", "label": GameText.camp_ui("camp_storehouse_stage.bays.dust.label"), "col": Color("6886c9"), "hi": Color("b5cdfa"), "dark": Color("394b75")},
	{"id": "ash", "label": GameText.camp_ui("camp_storehouse_stage.bays.ash.label"), "col": Color("b8b0a2"), "hi": Color("e8e2d6"), "dark": Color("6e675c")},
	{"id": "amber", "label": GameText.camp_ui("camp_storehouse_stage.bays.amber.label"), "col": Color("cc8528"), "hi": Color("f5c56b"), "dark": Color("7a4912")},
	{"id": "metal", "label": GameText.camp_ui("camp_storehouse_stage.bays.metal.label"), "col": Color("74a6c9"), "hi": Color("caeaff"), "dark": Color("385b75")},
]

var motion_enabled := true
var elapsed := 0.0
var daylight := Vector3.ZERO
var season := 0
var camp_level := 1
var progress_fraction := 0.0
var _last_progress := -1.0
var focused_id := ""
var stocks := {}
var incomes := {}
var _shortage_bays := {}
var metal_cap := 3
var metal_remaining := 0.0
var _shelf_bounce := {}
var _popups: Array[Dictionary] = []
var _door_flash := 0.0
var _focus_strength := 0.0
var _focus_uv := Vector2(0.5, 0.5)
var _doorway_hovered := false
var _cart_hovered := false
var _cart_jostle := 0.0
var _cart_dust: Array[Dictionary] = []
var _spoils_crate_timer := 0.0

var _backdrop: TextureRect
var _backdrop_material: ShaderMaterial
var _dynamic_layer: Control
var _applied_art_key := ""


func _init() -> void:
	configure_stage()
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


func _ready() -> void:
	_backdrop = make_backdrop("KuraBackdrop", InteriorShader)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop_material = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_dynamic_layer = make_overlay("KuraGoodsLayer", _draw_dynamic_scene)
	add_child(_dynamic_layer)

	MotionGuard.bind(self, _sync_process, false)
	mouse_exited.connect(clear_hover_state)
	_refresh_backdrop_art()
	_sync_shader_uniforms()
	_sync_process()


func clear_hover_state() -> void:
	var dirty := _doorway_hovered or _cart_hovered or not focused_id.is_empty()
	_doorway_hovered = false
	_cart_hovered = false
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	if not focused_id.is_empty():
		set_focused_resource("")
	elif dirty:
		_redraw_all()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		_door_flash = 0.0
		_cart_jostle = 0.0
		_cart_dust.clear()
		_spoils_crate_timer = 0.0
		_shelf_bounce.clear()
		_popups.clear()
		_focus_strength = 1.0 if not focused_id.is_empty() else 0.0
	_sync_shader_uniforms()
	_sync_process()
	_redraw_all()


func reset_session() -> void:
	stocks.clear()
	_last_progress = 0.0
	_spoils_crate_timer = 0.0
	_popups.clear()
	_shelf_bounce.clear()
	_cart_dust.clear()
	_cart_jostle = 0.0
	_door_flash = 0.0
	_sync_process()
	_redraw_all()


func set_environment(new_daylight: Vector3, new_season := -1, new_level := -1) -> void:
	var changed := not daylight.is_equal_approx(new_daylight)
	daylight = new_daylight
	if new_season >= 0 and season != clampi(new_season, 0, 3):
		season = clampi(new_season, 0, 3)
		changed = true
	if new_level >= 1 and camp_level != clampi(new_level, 1, 39):
		camp_level = clampi(new_level, 1, 39)
		changed = true
	if changed:
		_refresh_backdrop_art()
		_sync_shader_uniforms()
		_redraw_all()


func set_focused_resource(res_id: String) -> void:
	if focused_id != res_id:
		focused_id = res_id
		if not res_id.is_empty():
			var idx := _bay_index(res_id)
			if idx >= 0 and size.x > 10.0 and size.y > 10.0:
				var r := _bay_alcove_rect(idx)
				_focus_uv = r.get_center() / size
		if not motion_enabled:
			_focus_strength = 1.0 if not focused_id.is_empty() else 0.0
			_sync_shader_uniforms()
		bay_hovered.emit(focused_id)
		_redraw_all()


func update_progress(fraction: float) -> void:
	var clamped := clampf(fraction, 0.0, 1.0)
	if _last_progress > 0.72 and clamped < 0.25 and motion_enabled and is_visible_in_tree():
		_trigger_delivery_burst()
	_last_progress = clamped
	progress_fraction = clamped
	_redraw_all()


func present(snapshot: Dictionary) -> void:
	var prev_stocks := stocks.duplicate()
	var camp: Dictionary = snapshot.get("camp", {})
	var lvl := clampi(int(camp.get("level", camp_level)), 1, 39)
	if lvl != camp_level:
		camp_level = lvl
		_refresh_backdrop_art()

	stocks["gold"] = int(snapshot.get("gold", 0))
	stocks["wood"] = int(snapshot.get("wood", 0))
	stocks["metal"] = int(snapshot.get("metals", 0))
	incomes.clear()
	incomes["gold"] = int(camp.get("gold_per_tick", 0))
	incomes["wood"] = int(camp.get("wood_per_tick", 0))
	for spec in Data.MATERIALS:
		var mid := String(spec.id)
		if mid != "wood":
			stocks[mid] = int(snapshot.get(mid, 0))
			incomes[mid] = 0
	for row in snapshot.get("material_rows", []):
		var id := String(row.get("id", ""))
		if id.is_empty():
			continue
		stocks[id] = int(row.get("amount", 0))
		incomes[id] = int(row.get("income", 0))
	metal_cap = maxi(1, int(snapshot.get("metal_cap", 3)))
	metal_remaining = float(snapshot.get("metal_remaining", 0.0))
	_shortage_bays.clear()
	var camp_action: Dictionary = camp.get("action", {}) if camp.get("action") is Dictionary else {}
	var action_code := String(camp_action.get("code", ""))
	var at_cap := action_code == "camp.expansion_complete" or action_code == "camp.expansion_frontier" or bool(snapshot.get("camp_at_cap", false))
	var upgrade: Dictionary = camp.get("upgrade", {}) if camp.get("upgrade") is Dictionary else {}
	if not at_cap and not upgrade.is_empty():
		for req_id in ["gold", "wood", "iron"]:
			var need := int(upgrade.get(req_id, 0))
			if need > int(stocks.get(req_id, 0)):
				_shortage_bays[req_id] = need - int(stocks.get(req_id, 0))

	if motion_enabled and is_visible_in_tree() and not prev_stocks.is_empty():
		var delivered := {}
		for key in ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metal"]:
			var delta := int(stocks.get(key, 0)) - int(prev_stocks.get(key, 0))
			if delta > 0:
				delivered[key] = delta
		if not delivered.is_empty():
			_spawn_delivery_feedback(delivered)
	_redraw_all()


func _bay_index(res_id: String) -> int:
	for i in BAYS.size():
		if String(BAYS[i].id) == res_id:
			return i
	return -1


func _art_to_screen_rect(ax: float, ay: float, aw: float, ah: float) -> Rect2:
	var sx := size.x / float(InteriorArt.W)
	var sy := size.y / float(InteriorArt.H)
	return Rect2(floorf(ax * sx), floorf(ay * sy), floorf(aw * sx), floorf(ah * sy))


func _bay_alcove_rect(index: int) -> Rect2:
	var col_i := index % 4
	var row_i := index / 4
	var ax := float(InteriorArt.BAY_COL_X[col_i])
	var ay := float(InteriorArt.BAY_ROW_TOP_Y[row_i])
	return _art_to_screen_rect(ax, ay, float(InteriorArt.BAY_COL_W), float(InteriorArt.BAY_SHELF_H))


func doorway_rect() -> Rect2:
	return _art_to_screen_rect(16.0, 74.0, 70.0, 200.0)


func handcart_rect() -> Rect2:
	if size.x < 120.0 or size.y < 100.0:
		return Rect2()
	var sx := size.x / float(InteriorArt.W)
	var sy := size.y / float(InteriorArt.H)
	var wheel_y := floorf(320.0 * sy)
	var start_x := floorf(42.0 * sx)
	var end_x := floorf(488.0 * sx)
	var travel := progress_fraction if motion_enabled else 0.42
	if motion_enabled and _last_progress < 0.0:
		travel = fposmod(elapsed * 0.11, 1.0)
	var cx := floorf(lerpf(start_x, end_x, travel) / 2.0) * 2.0
	return Rect2(floorf(cx - 42.0), floorf(wheel_y - 62.0), 96.0, 72.0)


func jostle_cart() -> void:
	if motion_enabled:
		_cart_jostle = 1.0
		var cr := handcart_rect()
		var base := Vector2(cr.position.x + 28.0, cr.end.y - 6.0)
		for i in range(6):
			var spread := float(i - 2) * 8.0
			_cart_dust.append({
				"pos": base + Vector2(spread, -float(i % 2) * 4.0),
				"vel": Vector2(-18.0 + float(i) * 7.0, -24.0 - float(i % 3) * 10.0),
				"age": 0.0,
				"life": 0.48 + float(i % 2) * 0.14,
				"size": 4.0 if i % 2 == 0 else 2.0,
			})
		if _cart_dust.size() > 16:
			_cart_dust = _cart_dust.slice(_cart_dust.size() - 16)
	_redraw_all()


func bay_rect(res_id: String) -> Rect2:
	var idx := _bay_index(res_id)
	if idx < 0:
		return Rect2()
	var col_i := idx % 4
	var row_i := idx / 4
	var ax := float(InteriorArt.BAY_COL_X[col_i])
	var ay := float(InteriorArt.BAY_ROW_TOP_Y[row_i])
	return _art_to_screen_rect(ax, ay, float(InteriorArt.BAY_COL_W), float(InteriorArt.BAY_SHELF_H + InteriorArt.BAY_FASCIA_H))


func plaque_rect(res_id: String) -> Rect2:
	var idx := _bay_index(res_id)
	if idx < 0:
		return Rect2(0.0, 0.0, 184.0, 48.0)
	var col_i := idx % 4
	var row_i := idx / 4
	var ax := float(InteriorArt.BAY_COL_X[col_i]) + 7.0
	var ay := float(InteriorArt.BAY_ROW_TOP_Y[row_i] + InteriorArt.BAY_SHELF_H) + 6.0
	return _art_to_screen_rect(ax, ay, float(InteriorArt.BAY_COL_W) - 14.0, float(InteriorArt.BAY_FASCIA_H) - 12.0)


func is_bay_inactive(res_id: String) -> bool:
	if res_id == "gold" or res_id == "wood" or res_id == "metal":
		return false
	return int(incomes.get(res_id, 0)) <= 0 and int(stocks.get(res_id, 0)) <= 0


func is_bay_shortage(res_id: String) -> bool:
	return _shortage_bays.has(res_id)


func _refresh_backdrop_art() -> void:
	if _backdrop == null:
		return
	var tier := ProceduralBuildings.stage_tier(camp_level)
	var db := 2 if daylight.x >= 0.58 else (1 if daylight.y >= 0.30 else 0)
	var key := "%d_%d_%d" % [tier, db, season]
	if key == _applied_art_key:
		return
	_applied_art_key = key
	_backdrop.texture = InteriorArt.get_texture(tier, db, season)


func _sync_shader_uniforms() -> void:
	if _backdrop_material == null:
		return
	_backdrop_material.set_shader_parameter("tier", float(ProceduralBuildings.stage_tier(camp_level)))
	_backdrop_material.set_shader_parameter("elapsed", elapsed)
	_backdrop_material.set_shader_parameter("motion_enabled", float(motion_enabled))
	_backdrop_material.set_shader_parameter("focus_uv", _focus_uv)
	_backdrop_material.set_shader_parameter("selection_strength", _focus_strength)
	_backdrop_material.set_shader_parameter("door_flash", _door_flash)


func _redraw_all() -> void:
	if is_instance_valid(_dynamic_layer):
		_dynamic_layer.queue_redraw()


func _trigger_delivery_burst() -> void:
	_door_flash = 1.0
	for key in ["gold", "wood"]:
		if int(incomes.get(key, 0)) > 0:
			_shelf_bounce[key] = 1.0


func _spawn_delivery_feedback(delivered: Dictionary) -> void:
	_door_flash = 1.0
	var idx := 0
	for key in delivered:
		_shelf_bounce[key] = 1.0
		var col := Color("f8e29c")
		for b in BAYS:
			if String(b.id) == String(key):
				col = b.hi
				break
		_popups.append({
			"id": String(key),
			"text": "+%d" % int(delivered[key]),
			"color": col,
			"age": -float(idx) * 0.08,
		})
		idx += 1
	if _popups.size() > 10:
		_popups = _popups.slice(_popups.size() - 10)


func trigger_delivery_popup(res_id: String, amount: int) -> void:
	if amount <= 0:
		return
	_spawn_delivery_feedback({res_id: amount})
	_redraw_all()


func trigger_expedition_spoils(spoils: Dictionary) -> void:
	if spoils.is_empty():
		return
	_spoils_crate_timer = 6.0
	jostle_cart()
	var delivered := {}
	for key in ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metal"]:
		var amt := int(spoils.get(key, 0))
		if amt > 0:
			delivered[key] = amt
	if not delivered.is_empty() and motion_enabled:
		_spawn_delivery_feedback(delivered)
	_redraw_all()


func jostle_bay(res_id: String) -> void:
	if res_id.is_empty():
		return
	if motion_enabled:
		_shelf_bounce[res_id] = 0.92
	_redraw_all()


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled)


func _process(delta: float) -> void:
	elapsed += delta
	_door_flash = maxf(0.0, _door_flash - delta * 2.0)
	_cart_jostle = maxf(0.0, _cart_jostle - delta * 3.4)
	_spoils_crate_timer = maxf(0.0, _spoils_crate_timer - delta)
	var target_focus := 1.0 if not focused_id.is_empty() else 0.0
	_focus_strength = move_toward(_focus_strength, target_focus, delta * 5.0)
	for key in _shelf_bounce.keys():
		var v := maxf(0.0, float(_shelf_bounce[key]) - delta * 3.0)
		if v <= 0.001:
			_shelf_bounce.erase(key)
		else:
			_shelf_bounce[key] = v
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["age"] = float(_popups[i].age) + delta
		if float(_popups[i].age) > 1.45:
			_popups.remove_at(i)
	for i in range(_cart_dust.size() - 1, -1, -1):
		var d: Dictionary = _cart_dust[i]
		d["age"] = float(d.age) + delta
		d["pos"] = Vector2(d.pos) + Vector2(d.vel) * delta
		if float(d.age) >= float(d.life):
			_cart_dust.remove_at(i)
	_sync_shader_uniforms()
	_redraw_all()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var over_door := doorway_rect().has_point(mm.position)
		var over_cart := not over_door and handcart_rect().has_point(mm.position)
		var hit := ""
		if not over_door and not over_cart:
			for i in BAYS.size():
				var id := String(BAYS[i].id)
				if bay_rect(id).has_point(mm.position):
					hit = id
					break
		if _doorway_hovered != over_door or _cart_hovered != over_cart:
			_doorway_hovered = over_door
			_cart_hovered = over_cart
			_redraw_all()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (over_door or over_cart or not hit.is_empty()) else Control.CURSOR_ARROW
		set_focused_resource(hit)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if doorway_rect().has_point(mb.position):
				doorway_exit_requested.emit()
				return
			if handcart_rect().has_point(mb.position):
				jostle_cart()
				cart_interacted.emit()
				return
			for i in BAYS.size():
				var id := String(BAYS[i].id)
				if bay_rect(id).has_point(mb.position):
					set_focused_resource(id)
					jostle_bay(id)
					shelf_selected.emit(id)
					return
			empty_clicked.emit()


func _stock_tier(id: String, amount: int) -> int:
	if amount <= 0:
		return 0
	if id == "metal":
		return clampi(amount, 1, 3)
	if amount >= 500:
		return 4
	if amount >= 120:
		return 3
	if amount >= 25:
		return 2
	return 1


func _draw_dynamic_scene() -> void:
	if not is_instance_valid(_dynamic_layer) or size.x < 120.0 or size.y < 100.0:
		return
	var c := _dynamic_layer
	var sx := size.x / float(InteriorArt.W)
	var sy := size.y / float(InteriorArt.H)

	# 1. Dynamic 8 Physical Storage Bays (stacked pixel props + dim unproduced veils + delivery glow)
	for i in BAYS.size():
		var spec: Dictionary = BAYS[i]
		var id := String(spec.id)
		var r := _bay_alcove_rect(i)
		var amount := int(stocks.get(id, 0))
		var tier := _stock_tier(id, amount)
		var inactive := is_bay_inactive(id)
		var bounce := sin(clampf(float(_shelf_bounce.get(id, 0.0)), 0.0, 1.0) * PI) * 8.0
		var is_focused := focused_id == id

		if inactive:
			# Quiet dimly lit empty rack veil
			c.draw_rect(r, Color(0.06, 0.04, 0.03, 0.42))
		elif is_focused or bounce > 0.2:
			var glow_a := 0.22 if is_focused else minf(0.32, bounce * 0.04)
			c.draw_rect(Rect2(r.position + Vector2(4.0, 4.0), r.size - Vector2(8.0, 12.0)), Color(1.0, 0.86, 0.50, glow_a))

		var shelf_base := r.end.y - 10.0 * (sy / 2.0) - bounce
		_draw_bay_props(c, id, spec, r, shelf_base, tier, inactive)
		if _shortage_bays.has(id):
			_draw_shortage_stamp(c, r)

	# 2. Diegetic Kura Vault Doorway hover highlight & wooden exit plaque ("← 庭院")
	if _doorway_hovered:
		var dr := doorway_rect()
		var pulse_d := 0.82 + 0.18 * sin(elapsed * 4.2) if motion_enabled else 0.92
		c.draw_rect(dr, Color(1.0, 0.88, 0.56, 0.14 * pulse_d))
		c.draw_rect(Rect2(dr.position.x, dr.position.y, dr.size.x, 2.0), Color(0.98, 0.86, 0.52, 0.62 * pulse_d))
		var tag_w := 88.0
		var tag_h := 26.0
		var tx := floorf(dr.get_center().x - tag_w * 0.5)
		var ty := floorf(dr.position.y + dr.size.y * 0.42)
		var tr := Rect2(tx, ty, tag_w, tag_h)
		c.draw_rect(Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.42))
		c.draw_rect(tr, Color("3b291cf2"))
		c.draw_rect(Rect2(tr.position + Vector2(2.0, 2.0), tr.size - Vector2(4.0, 4.0)), Color("523825"))
		c.draw_rect(Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.98, 0.86, 0.54, 0.60))
		c.draw_rect(Rect2(tr.position.x + 4.0, tr.get_center().y - 1.0, 2.0, 2.0), Color("f5dc8e"))
		c.draw_rect(Rect2(tr.end.x - 6.0, tr.get_center().y - 1.0, 2.0, 2.0), Color("f5dc8e"))
		var tag_font: Font = Typography.CAPTION
		var tag_txt := GameText.camp_ui("camp_storehouse_stage.draw_dynamic_scene.tag_txt")
		var t_w := Typography.text_width(tag_font, tag_txt, 12)
		Typography.draw_text(c, tag_font, Vector2(tx + (tag_w - t_w) * 0.5, ty + 17.0), tag_txt, 12, Color("fae6b4"))

	# 3. Live Animated Wooden Supply Handcart & Pixel Courier rolling along floorboard track
	var track_y := floorf(320.0 * sy)
	var start_x := floorf(42.0 * sx)
	var end_x := floorf(488.0 * sx)
	_draw_transport_cart(c, track_y, start_x, end_x)

	# 3. Crisp floating "+N" delivery popups rising right above the receiving bay's wooden tally plaque!
	var pop_font: Font = Typography.SECTION
	for pop in _popups:
		var age := float(pop.age)
		if age < 0.0:
			continue
		var frac := clampf(age / 1.45, 0.0, 1.0)
		var pr := plaque_rect(String(pop.id))
		var px := pr.position.x + pr.size.x * 0.5
		var py := pr.position.y - 8.0 - frac * 34.0
		var a := 1.0 - smoothstep(0.55, 1.0, frac)
		var col: Color = pop.color
		col.a = a
		var text := String(pop.text)
		var tw := Typography.text_width(pop_font, text, 16)
		Typography.draw_text(c, pop_font, Vector2(px - tw * 0.5, py + 1.5), text, 16, Color(0.08, 0.05, 0.02, a * 0.85))
		Typography.draw_text(c, pop_font, Vector2(px - tw * 0.5, py), text, 16, col)


func _draw_shortage_stamp(c: Control, r: Rect2) -> void:
	var tag := GameText.camp_ui("camp_storehouse_stage.shortage_tag")
	var f: Font = Typography.CAPTION
	var tw := Typography.text_width(f, tag, 11)
	var pw := floorf(tw + 12.0)
	var ph := 18.0
	var px := floorf(r.end.x - pw - 6.0)
	var py := floorf(r.position.y + 6.0)
	var tr := Rect2(px, py, pw, ph)
	c.draw_rect(Rect2(tr.position + Vector2(0.0, 1.5), tr.size), Color(0.05, 0.02, 0.01, 0.44))
	c.draw_rect(tr, Color("7e2820ea"))
	c.draw_rect(Rect2(tr.position.x + 1.0, tr.position.y, tr.size.x - 2.0, 1.0), Color(0.98, 0.78, 0.62, 0.42))
	Typography.draw_text(c, f, Vector2(px + 6.0, py + 13.0), tag, 11, Color("fdf0df"))


func _draw_bay_props(c: Control, id: String, _spec: Dictionary, r: Rect2, base_y: float, tier: int, _inactive: bool) -> void:
	if GOODS_ATLAS == null:
		return
	var row_idx: int = int(GOODS_ROW.get(id, -1))
	if row_idx < 0:
		return
	var cx := floorf((r.position.x + r.size.x * 0.5) / 2.0) * 2.0
	var by := floorf(base_y / 2.0) * 2.0
	var scale_f := clampf(r.size.x / 106.0, 1.0, 2.0)
	var draw_w := floorf(GOODS_CELL_W * scale_f)
	var draw_h := floorf(GOODS_CELL_H * scale_f)
	var dest := Rect2(floorf(cx - draw_w * 0.5), floorf(by - draw_h + 6.0 * (scale_f * 0.5)), draw_w, draw_h)

	if id == "metal":
		# Col 0 = clean carved slate pedestal (zero floating box!), Col 1 = 1 ingot, Col 2 = 3 ingots
		var col_idx: int = 0 if tier <= 0 else (1 if tier == 1 else 2)
		var src := Rect2(float(col_idx) * GOODS_CELL_W, float(row_idx) * GOODS_CELL_H, GOODS_CELL_W, GOODS_CELL_H)
		c.draw_texture_rect_region(GOODS_ATLAS, dest, src)
		# Physical 12-hour starlight condensation progress bar inlaid cleanly into the slate plinth
		var cond_frac := 1.0 if tier >= metal_cap else clampf(1.0 - metal_remaining / float(Data.METAL_PERIOD), 0.08, 1.0)
		var bar_w := 72.0
		var bar_x := floorf((cx - bar_w * 0.5) / 2.0) * 2.0
		var bar_y := floorf((by - 4.0) / 2.0) * 2.0
		c.draw_rect(Rect2(bar_x, bar_y, bar_w, 4.0), Color("192436"))
		c.draw_rect(Rect2(bar_x, bar_y, floorf((bar_w * cond_frac) / 2.0) * 2.0, 4.0), Color(0.56, 0.88, 1.0, 0.90))
		# Gentle breathing celestial azure rune pulse above/on pedestal
		var pulse := 0.72 + 0.28 * sin(elapsed * 2.6) if motion_enabled else 0.85
		if tier > 0:
			c.draw_circle(Vector2(cx, by - draw_h * 0.46), 18.0 * scale_f * 0.5, Color(0.58, 0.86, 1.0, 0.14 * pulse))
		else:
			c.draw_rect(Rect2(cx - 16.0, by - 12.0, 32.0, 2.0), Color(0.56, 0.80, 0.98, 0.34 * pulse))
		return

	if tier <= 0:
		# Quiet empty cedar shelf — zero stray dust dots or empty bracket clutter
		return

	var col_i: int = clampi(tier - 1, 0, 2)
	if tier >= 3:
		col_i = 2
	var src_r := Rect2(float(col_i) * GOODS_CELL_W, float(row_idx) * GOODS_CELL_H, GOODS_CELL_W, GOODS_CELL_H)
	c.draw_texture_rect_region(GOODS_ATLAS, dest, src_r)


func _draw_transport_cart(c: Control, wheel_y: float, start_x: float, end_x: float) -> void:
	var travel := progress_fraction if motion_enabled else 0.42
	if motion_enabled and _last_progress < 0.0:
		travel = fposmod(elapsed * 0.11, 1.0)
	var cx := floorf(lerpf(start_x, end_x, travel) / 2.0) * 2.0
	var bob := roundf(sin(elapsed * 12.0)) * 2.0 if motion_enabled else 0.0
	var hop := -roundf(sin(clampf(_cart_jostle, 0.0, 1.0) * PI) * 6.0)
	if HANDCART_TEX != null:
		var tw := 96.0
		var th := 72.0
		var dest := Rect2(floorf(cx - 42.0), floorf(wheel_y - th + 10.0 + bob + hop), tw, th)
		var tint := Color(1.08, 1.05, 0.96, 1.0) if (_cart_hovered or _cart_jostle > 0.05 or _spoils_crate_timer > 0.05) else Color.WHITE
		c.draw_texture_rect(HANDCART_TEX, dest, false, tint)
		if _spoils_crate_timer > 0.05:
			var crate_a := clampf(_spoils_crate_timer / 1.2, 0.0, 1.0)
			var gx := dest.position.x + 22.0
			var gy := dest.position.y + 12.0
			c.draw_rect(Rect2(gx, gy, 24.0, 14.0), Color(0.58, 0.36, 0.14, crate_a))
			c.draw_rect(Rect2(gx + 2.0, gy + 2.0, 20.0, 10.0), Color(0.92, 0.72, 0.28, crate_a))
			c.draw_rect(Rect2(gx + 6.0, gy + 5.0, 12.0, 4.0), Color(0.99, 0.92, 0.62, crate_a))

	# Subtle rolling dust puffs behind wheels + playful tap dust bursts
	if motion_enabled:
		for d in 3:
			var df := fposmod(elapsed * 1.3 + float(d) * 0.33, 1.0)
			var dx := cx - 18.0 - df * 24.0
			var dy := wheel_y + 4.0 - df * 8.0
			c.draw_rect(Rect2(dx, dy, 4.0, 4.0), Color(0.84, 0.78, 0.66, (1.0 - df) * 0.30))
		for p in _cart_dust:
			var frac := clampf(float(p.age) / maxf(0.01, float(p.life)), 0.0, 1.0)
			var pos: Vector2 = p.pos
			var sz := float(p.size)
			c.draw_rect(Rect2(floorf(pos.x / 2.0) * 2.0, floorf(pos.y / 2.0) * 2.0, sz, sz), Color(0.95, 0.88, 0.72, (1.0 - frac) * 0.65))
