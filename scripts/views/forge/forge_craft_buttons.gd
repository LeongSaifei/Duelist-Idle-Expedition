class_name ForgeCraftButtons
extends RefCounted
## Bespoke Japanese pixel-craft button, stamp & smithy artifact renderer for ForgePage ("锻造坊").
## Zero outer wireframes: stepped 2px wood/washi/iron/cinnabar materiality, cast AO shadows,
## embossed brass rivets, and top directional highlights matching CampCraftButtons & Residence Hall.

const Typography = preload("res://scripts/views/shared/typography.gd")


class ForgeBox extends StyleBox:
	var kind := "smithy_plaque"
	var state := "normal" # "normal" | "hover" | "pressed" | "disabled"
	var active := false
	var accent := Color("a83928")
	var equipped := false

	func _draw(ci: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position.floor(), rect.size.floor())
		if r.size.x < 6.0 or r.size.y < 6.0:
			return
		match kind:
			"forge_seal":
				_draw_forge_seal(ci, r)
			"folio_tab":
				_draw_folio_tab(ci, r)
			"medallion_tile":
				_draw_medallion_tile(ci, r)
			"hero_slip":
				_draw_hero_slip(ci, r)
			"crucible_well":
				_draw_crucible_well(ci, r)
			"swap_glyph":
				_draw_swap_glyph(ci, r)
			"bamboo_notch":
				_draw_bamboo_notch(ci, r)
			"material_cell":
				_draw_material_cell(ci, r)
			"doctrine_slip":
				_draw_doctrine_slip(ci, r)
			"oil_flask_tile":
				_draw_oil_flask_tile(ci, r)
			"team_banner_tile":
				_draw_team_banner_tile(ci, r)
			"quiet_salvage":
				_draw_quiet_salvage(ci, r)
			_:
				_draw_medallion_tile(ci, r)

	static func _stepped(ci: RID, r: Rect2, col: Color, step := 2.0) -> void:
		if r.size.x <= step * 2.0 or r.size.y <= step * 2.0:
			RenderingServer.canvas_item_add_rect(ci, r, col)
			return
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + step, r.position.y, r.size.x - step * 2.0, r.size.y), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.position.y + step, r.size.x, r.size.y - step * 2.0), col)

	static func _corners(ci: RID, r: Rect2, col: Color, inset := 4.5, arm := 4.5) -> void:
		var x0 := r.position.x + inset
		var y0 := r.position.y + inset
		var x1 := r.end.x - inset
		var y1 := r.end.y - inset
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y0, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.5, y0, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - 1.5, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - arm, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y1 - 1.5, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.5, y1 - arm, 1.5, arm), col)

	func _draw_forge_seal(ci: RID, r: Rect2) -> void:
		# Hand-carved cinnabar smithy hanko stamp on dark walnut action ledge (fixed vertical baseline!)
		var sr := Rect2(r.position, r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			# Dry recessed stamp ("未蘸印泥") blending calmly into walnut ledge
			_stepped(ci, sr, Color("2e2016"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color(0.05, 0.03, 0.02, 0.34))
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.end.y - 1.5, sr.size.x - 4.0, 1.5), Color(0.76, 0.62, 0.44, 0.14))
			_corners(ci, sr, Color(0.62, 0.49, 0.35, 0.28), 4.5, 4.5)
			return
		var dy := 2.0 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		sr.position.y += dy
		if state == "hover":
			_stepped(ci, sr.grow(2.0), Color(0.95, 0.42, 0.24, 0.16), 3.0)
		elif state == "pressed":
			_stepped(ci, sr.grow(2.0), Color(0.75, 0.22, 0.14, 0.22), 3.0)
		else:
			_stepped(ci, Rect2(sr.position + Vector2(0.0, 2.0), sr.size), Color(0.05, 0.02, 0.01, 0.44), 2.0)
		var base_c := Color("a83626") if state == "normal" else (Color("c24330") if state == "hover" else Color("85261a"))
		_stepped(ci, sr, base_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color(0.98, 0.80, 0.62, 0.26 if state == "hover" else 0.18))
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.end.y - 2.0, sr.size.x - 4.0, 2.0), Color(0.24, 0.06, 0.04, 0.36))
		# Subtle 4-speck paper/ink texture inside stamp
		for pt in [Vector2(0.18, 0.30), Vector2(0.38, 0.72), Vector2(0.68, 0.26), Vector2(0.82, 0.68)]:
			RenderingServer.canvas_item_add_rect(ci, Rect2(floorf(sr.position.x + sr.size.x * pt.x), floorf(sr.position.y + sr.size.y * pt.y), 2.0, 2.0), Color(0.96, 0.91, 0.80, 0.11))
		_corners(ci, sr, Color(0.98, 0.92, 0.78, 0.36 if state == "hover" else 0.26), 4.5, 4.5)

	func _draw_folio_tab(ci: RID, r: Rect2) -> void:
		var tr := Rect2(r.position.x, r.position.y + (0.0 if active else 2.0), r.size.x, r.size.y - (0.0 if active else 2.0))
		var bg := Color("f3ebd7") if active else (Color("5c422d") if state == "hover" else Color("493322"))
		_stepped(ci, tr, bg, 2.0)
		if active:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 2.0), Color("a83928"))
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.0), Color(0.96, 0.86, 0.68, 0.16))

	func _draw_medallion_tile(ci: RID, r: Rect2) -> void:
		var dy := 1.0 if state == "pressed" else 0.0
		var tr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 1.0))
		if active:
			_stepped(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.22, 0.14, 0.08, 0.22), 2.0)
			_stepped(ci, tr, Color("fbf4e4"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 2.5), accent)
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 1.5, tr.size.x - 4.0, 1.5), Color(0.56, 0.42, 0.24, 0.26))
		else:
			var bg := Color("ede3cd") if state == "hover" else Color("e5d9bf")
			_stepped(ci, tr, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(1.0, 0.98, 0.92, 0.56))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 1.5, tr.size.x - 4.0, 1.5), Color(0.32, 0.24, 0.14, 0.14))
		# Tiny physical cinnabar pin at top-right if currently equipped on a hero!
		if equipped:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.end.x - 8.0, tr.position.y + 5.0, 4.0, 4.0), Color("a83928"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.end.x - 7.0, tr.position.y + 6.0, 1.5, 1.5), Color("fce0c2"))

	func _draw_hero_slip(ci: RID, r: Rect2) -> void:
		var sr := Rect2(r.position, r.size)
		if state == "disabled":
			_stepped(ci, sr, Color("ddd2bc"), 2.0)
			return
		if active:
			_stepped(ci, Rect2(sr.position + Vector2(0.0, 1.5), sr.size), Color(0.24, 0.12, 0.06, 0.24), 2.0)
			_stepped(ci, sr, Color("4a3222"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color("e6b85c", 0.65))
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 5.0, sr.position.y + sr.size.y * 0.5 - 2.0, 4.0, 4.0), Color("d9553b"))
		else:
			var bg := Color("efe5d0") if state == "hover" else Color("e5d9bf")
			_stepped(ci, sr, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.65))
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.end.y - 1.5, sr.size.x - 4.0, 1.5), Color(0.32, 0.24, 0.14, 0.14))

	func _draw_crucible_well(ci: RID, r: Rect2) -> void:
		# Recessed cast-iron crucible / ingot-mold well on washi surface
		if active:
			_stepped(ci, Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.36, 0.16, 0.08, 0.22), 2.0)
			_stepped(ci, r, Color("fbf3e2"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 2.5), accent)
		else:
			var bg := Color("ece1ca") if state == "hover" else Color("e4d7bc")
			_stepped(ci, r, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color(0.28, 0.20, 0.12, 0.15))
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), Color(1.0, 0.98, 0.92, 0.50))

	func _draw_swap_glyph(ci: RID, r: Rect2) -> void:
		var bg := Color("e4d6b8") if state == "hover" else (Color("d8c8a6") if state == "pressed" else Color(0, 0, 0, 0))
		if bg.a > 0.01:
			_stepped(ci, r, bg, 2.0)

	func _draw_bamboo_notch(ci: RID, r: Rect2) -> void:
		if active:
			_stepped(ci, r, Color("4a3222"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.5), Color("e6b85c", 0.55))
		else:
			var bg := Color("ece2cb") if state == "hover" else Color("e2d5ba")
			_stepped(ci, r, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.end.y - 1.0, r.size.x - 4.0, 1.0), Color(0.32, 0.24, 0.14, 0.14))

	func _draw_material_cell(ci: RID, r: Rect2) -> void:
		if state == "disabled":
			_stepped(ci, r, Color("ded3bc"), 2.0)
			return
		if active:
			_stepped(ci, Rect2(r.position + Vector2(0.0, 1.5), r.size), Color(0.32, 0.16, 0.08, 0.20), 2.0)
			_stepped(ci, r, Color("fbf4e4"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.end.y - 2.0, r.size.x - 4.0, 2.0), accent)
		else:
			var bg := Color("efe5cf") if state == "hover" else Color("e6dac1")
			_stepped(ci, r, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.58))

	func _draw_doctrine_slip(ci: RID, r: Rect2) -> void:
		if active:
			_stepped(ci, Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.20, 0.14, 0.08, 0.18), 2.0)
			_stepped(ci, r, Color("fbf4e4"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.position.y + 3.0, 3.0, r.size.y - 6.0), Color("a83928"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.80))
		else:
			var bg := Color("efe5cf") if state == "hover" else Color("e6dac1")
			_stepped(ci, r, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.end.y - 1.0, r.size.x - 4.0, 1.0), Color(0.30, 0.22, 0.14, 0.12))

	func _draw_oil_flask_tile(ci: RID, r: Rect2) -> void:
		# Recessed cedar apothecary cubby holding a physical 32x48 glazed oil flask
		if active:
			_stepped(ci, Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.24, 0.14, 0.08, 0.24), 2.0)
			_stepped(ci, r, Color("3b271a"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 2.5), accent)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 3.0, r.end.y - 4.0, r.size.x - 6.0, 3.0), Color("69492f"))
		else:
			var bg := Color("4f3624") if state == "hover" else Color("432e1f")
			_stepped(ci, r, bg, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 3.0, r.end.y - 4.0, r.size.x - 6.0, 3.0), Color("5c3f28"))

	func _draw_team_banner_tile(ci: RID, r: Rect2) -> void:
		if state == "disabled":
			_stepped(ci, r, Color("e2d7c2"), 2.0)
			return
		var bg := Color("faf3e2") if (state == "hover" or active) else Color("eae0ca")
		if active:
			_stepped(ci, Rect2(r.position + Vector2(0.0, 1.5), r.size), Color(0.20, 0.14, 0.08, 0.18), 2.0)
		_stepped(ci, r, bg, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, r.end.y - 2.0, r.size.x - 4.0, 2.0), accent if (active or state == "hover") else Color(0.45, 0.36, 0.26, 0.22))

	func _draw_quiet_salvage(ci: RID, r: Rect2) -> void:
		if active:
			_stepped(ci, r, Color("8f2c1f"), 2.0)
		elif state == "hover":
			_stepped(ci, r, Color(0.96, 0.88, 0.76, 0.12), 2.0)


static func _make(kind: String, st: String, pad_x: float, pad_y: float, active := false, accent := Color("a83928"), equipped := false, pad_b := -1.0) -> ForgeBox:
	var b := ForgeBox.new()
	b.kind = kind
	b.state = st
	b.active = active
	b.accent = accent
	b.equipped = equipped
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y if pad_b < 0.0 else pad_b
	return b


static func _apply(btn: Button, kind: String, pad_x: float, pad_y: float, active := false, accent := Color("a83928"), equipped := false, pad_b := -1.0) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_meta("ui_custom_audio", true)
	btn.add_theme_stylebox_override("normal", _make(kind, "normal", pad_x, pad_y, active, accent, equipped, pad_b))
	btn.add_theme_stylebox_override("hover", _make(kind, "hover", pad_x, pad_y, active, accent, equipped, pad_b))
	btn.add_theme_stylebox_override("pressed", _make(kind, "pressed", pad_x, pad_y, active, accent, equipped, pad_b))
	btn.add_theme_stylebox_override("hover_pressed", _make(kind, "hover", pad_x, pad_y, active, accent, equipped, pad_b))
	btn.add_theme_stylebox_override("focus", _make(kind, "hover", pad_x, pad_y, active, accent, equipped, pad_b))
	btn.add_theme_stylebox_override("disabled", _make(kind, "disabled", pad_x, pad_y, active, accent, equipped, pad_b))


static func style_forge_seal(btn: Button, minimum_size := Vector2(168, 40)) -> void:
	Typography.apply(btn, &"heading")
	btn.add_theme_font_size_override("font_size", 15)
	_apply(btn, "forge_seal", 22.0, 7.0, false, Color("a83928"), false, 9.0)
	btn.add_theme_color_override("font_color", Color("fdf3df"))
	btn.add_theme_color_override("font_hover_color", Color("fff9ec"))
	btn.add_theme_color_override("font_pressed_color", Color("f2dfc0"))
	btn.add_theme_color_override("font_disabled_color", Color("96826c"))
	btn.custom_minimum_size = minimum_size


static func style_folio_tab(btn: Button, active: bool) -> void:
	Typography.apply(btn, &"heading")
	btn.add_theme_font_size_override("font_size", 13)
	_apply(btn, "folio_tab", 18.0, 6.0, active)
	btn.add_theme_color_override("font_color", Color("34291f") if active else Color("d8c5a5"))
	btn.add_theme_color_override("font_hover_color", Color("34291f") if active else Color("f9e9c8"))
	btn.add_theme_color_override("font_pressed_color", Color("34291f"))
	btn.custom_minimum_size = Vector2(88, 30)


static func style_medallion_tile(btn: Button, selected: bool, accent := Color("a83928"), equipped := false) -> void:
	Typography.apply(btn, &"heading")
	btn.add_theme_font_size_override("font_size", 12)
	_apply(btn, "medallion_tile", 8.0, 7.0, selected, accent, equipped)
	btn.add_theme_color_override("font_color", Color("2d2118") if selected else Color("4d3d2e"))
	btn.add_theme_color_override("font_hover_color", Color("2d2118"))
	btn.add_theme_color_override("font_pressed_color", Color("2d2118"))


static func style_hero_slip(btn: Button, equipped: bool, locked := false) -> void:
	Typography.apply(btn, &"caption")
	_apply(btn, "hero_slip", 12.0 if equipped else 10.0, 5.0, equipped)
	btn.add_theme_color_override("font_color", Color("fbf0d6") if equipped else Color("3a2d21"))
	btn.add_theme_color_override("font_hover_color", Color("fff7e3") if equipped else Color("241a12"))
	btn.add_theme_color_override("font_disabled_color", Color("968878"))
	btn.disabled = locked


static func style_crucible_well(btn: Button, active: bool, accent := Color("c44a32")) -> void:
	Typography.apply(btn, &"heading")
	btn.add_theme_font_size_override("font_size", 13)
	_apply(btn, "crucible_well", 10.0, 8.0, active, accent)
	btn.add_theme_color_override("font_color", Color("2d2118"))
	btn.add_theme_color_override("font_hover_color", Color("2d2118"))


static func style_swap_glyph(btn: Button) -> void:
	Typography.apply(btn, &"heading")
	btn.add_theme_font_size_override("font_size", 15)
	_apply(btn, "swap_glyph", 6.0, 4.0)
	btn.add_theme_color_override("font_color", Color("7a5a3a"))
	btn.add_theme_color_override("font_hover_color", Color("a83928"))
	btn.custom_minimum_size = Vector2(30, 30)


static func style_bamboo_notch(btn: Button, active: bool) -> void:
	Typography.apply(btn, &"caption")
	_apply(btn, "bamboo_notch", 10.0, 4.0, active)
	btn.add_theme_color_override("font_color", Color("fbf0d6") if active else Color("4d3d2e"))
	btn.add_theme_color_override("font_hover_color", Color("fff7e3") if active else Color("2d2118"))


static func style_material_cell(btn: Button, selected: bool, accent := Color("c44a32")) -> void:
	Typography.apply(btn, &"caption")
	_apply(btn, "material_cell", 8.0, 6.0, selected, accent)
	btn.add_theme_color_override("font_color", Color("2d2118"))
	btn.add_theme_color_override("font_hover_color", Color("2d2118"))
	btn.add_theme_color_override("font_disabled_color", Color("9e907e"))


static func style_doctrine_slip(btn: Button, selected: bool) -> void:
	_apply(btn, "doctrine_slip", 10.0, 8.0, selected)


static func style_oil_flask_tile(btn: Button, selected: bool, accent := Color("c44a32")) -> void:
	_apply(btn, "oil_flask_tile", 4.0, 6.0, selected, accent)


static func style_team_banner_tile(btn: Button, team_idx: int, has_oil: bool) -> void:
	var acc := Color("b43726") if team_idx == 0 else Color("2e5673")
	_apply(btn, "team_banner_tile", 8.0, 6.0, has_oil, acc)


static func style_salvage(btn: Button, armed: bool) -> void:
	if armed:
		style_forge_seal(btn, Vector2.ZERO)
		return
	btn.remove_theme_color_override("font_pressed_color")
	style_quiet_salvage(btn, false)


static func style_quiet_salvage(btn: Button, armed: bool) -> void:
	Typography.apply(btn, &"caption")
	btn.add_theme_font_size_override("font_size", 11)
	_apply(btn, "quiet_salvage", 8.0, 5.0, armed)
	btn.add_theme_color_override("font_color", Color("fdf3df") if armed else Color("c9b393"))
	btn.add_theme_color_override("font_hover_color", Color("fff9ec") if armed else Color("f2cb8c"))
	btn.add_theme_color_override("font_disabled_color", Color("695a4b"))


## Reusable miniature embossed brass rivets strip (e.g. 3 rivets for Inscription Tier I–III, 5 for Doctrine Lv.0–5)
static func draw_brass_rivets(canvas: Control, pos: Vector2, filled: int, total: int, dot_sz := 6.0, gap := 4.0) -> void:
	for i in range(total):
		var x := pos.x + float(i) * (dot_sz + gap)
		var y := pos.y
		if i < filled:
			canvas.draw_rect(Rect2(x, y, dot_sz, dot_sz), Color("6e4b1c"))
			canvas.draw_rect(Rect2(x + 1.0, y + 1.0, dot_sz - 2.0, dot_sz - 2.0), Color("d9a843"))
			canvas.draw_rect(Rect2(x + 1.0, y + 1.0, 2.0, 2.0), Color("fff1b5"))
		else:
			canvas.draw_rect(Rect2(x, y, dot_sz, dot_sz), Color("b5a488"))
			canvas.draw_rect(Rect2(x + 1.0, y + 1.0, dot_sz - 2.0, dot_sz - 2.0), Color("d4c7ac"))
