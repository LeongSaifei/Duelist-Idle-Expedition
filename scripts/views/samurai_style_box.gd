@tool
extends StyleBox
## Borderless Japanese material & directional lighting renderer (washi paper, hinoki/cedar wood, vermilion lacquer).
## Depth comes from soft cast shadows, recessed inner AO, subtle organic grain, and overhead rim-light — never harsh borders.
@export_enum("panel", "window", "button", "primary", "field", "card", "focus", "plaque", "seal", "tab") var kind := "panel"
@export var bg_color := Color("f2ead7")
@export var border_color := Color("8b6b49")
@export var accent_color := Color("9e4232")
@export var eave_color := Color("5e4530")
@export var style_variant := ""
@export var sunken := false
@export var selected := false
const GOLD := Color("d6b87b")
const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX: Texture2D = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX: Texture2D = preload("res://assets/ui/samurai/textures/bamboo_grain.png")

func _rect(canvas: RID, rect: Rect2, color: Color) -> void:
	if color.a > 0.0 and rect.size.x > 0.0 and rect.size.y > 0.0:
		RenderingServer.canvas_item_add_rect(canvas, rect, color)

func _draw_tiled_texture(canvas: RID, rect: Rect2, tex: Texture2D, tint := Color.WHITE) -> void:
	if tex == null or rect.size.x < 4.0 or rect.size.y < 4.0 or tint.a <= 0.0:
		return
	var tw := float(tex.get_width())
	var th := float(tex.get_height())
	if tw < 1.0 or th < 1.0:
		return
	var rid := tex.get_rid()
	var y := rect.position.y
	while y < rect.end.y:
		var ch := minf(th, rect.end.y - y)
		var x := rect.position.x
		while x < rect.end.x:
			var cw := minf(tw, rect.end.x - x)
			RenderingServer.canvas_item_add_texture_rect_region(
				canvas,
				Rect2(x, y, cw, ch),
				rid,
				Rect2(0.0, 0.0, cw, ch),
				tint,
				false
			)
			x += tw
		y += th

func _shape(rect: Rect2, cut: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var c := minf(cut, minf(rect.size.x, rect.size.y) / 3.0)
	return PackedVector2Array([
		Vector2(x + c, y), Vector2(r - c, y),
		Vector2(r, y + c), Vector2(r, b - c),
		Vector2(r - c, b), Vector2(x + c, b),
		Vector2(x, b - c), Vector2(x, y + c),
	])

func _tab_shape(rect: Rect2, cut: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var c := minf(cut, minf(rect.size.x, rect.size.y) / 3.0)
	return PackedVector2Array([
		Vector2(x + c, y), Vector2(r - c, y),
		Vector2(r, y + c), Vector2(r, b),
		Vector2(x, b), Vector2(x, y + c),
	])

func _draw_brass_stud(canvas: RID, pt: Vector2, sz := 2.0) -> void:
	var stud := Color("d9ad52")
	var gleam := Color("f7dc8d")
	var shadow := Color(0.06, 0.03, 0.01, 0.55)
	_rect(canvas, Rect2(pt + Vector2(0.0, 1.0), Vector2(sz, sz)), shadow)
	_rect(canvas, Rect2(pt, Vector2(sz, sz)), stud)
	_rect(canvas, Rect2(pt, Vector2(1.0, 1.0)), gleam)

func _draw_brass_studs(canvas: RID, rect: Rect2, inset := 4.0, sz := 2.0) -> void:
	if rect.size.x < inset * 2.0 + sz * 2.0 + 4.0 or rect.size.y < inset * 2.0 + sz * 2.0 + 4.0:
		return
	for pt in [
		Vector2(rect.position.x + inset, rect.position.y + inset),
		Vector2(rect.end.x - inset - sz, rect.position.y + inset),
		Vector2(rect.position.x + inset, rect.end.y - inset - sz),
		Vector2(rect.end.x - inset - sz, rect.end.y - inset - sz),
	]:
		_draw_brass_stud(canvas, pt, sz)

func _draw_side_brass_pins(canvas: RID, rect: Rect2, inset_x := 3.5, sz := 2.0) -> void:
	if content_margin_left < 10.0 or rect.size.x < inset_x * 2.0 + sz * 2.0 + 16.0 or rect.size.y < sz + 8.0:
		return
	var cy := floorf(rect.position.y + (rect.size.y - sz) * 0.5)
	_draw_brass_stud(canvas, Vector2(rect.position.x + inset_x, cy), sz)
	_draw_brass_stud(canvas, Vector2(rect.end.x - inset_x - sz, cy), sz)

func _draw_walnut_grain(canvas: RID, rect: Rect2, dense := false) -> void:
	var w := rect.size.x
	var h := rect.size.y
	if w < 18.0 or h < 12.0:
		return
	_draw_tiled_texture(canvas, rect.grow(-1.0), WALNUT_TEX, Color(1.0, 1.0, 1.0, 0.92 if dense else 0.78))

func _fill(canvas: RID, points: PackedVector2Array, color: Color) -> void:
	if color.a > 0.0:
		RenderingServer.canvas_item_add_polygon(canvas, points, PackedColorArray([color]))

func _fill_gradient(canvas: RID, points: PackedVector2Array, rect: Rect2, top_color: Color, bottom_color: Color) -> void:
	if top_color.a <= 0.0 and bottom_color.a <= 0.0:
		return
	var h := maxf(rect.size.y, 1.0)
	var colors := PackedColorArray()
	colors.resize(points.size())
	for i in points.size():
		var t := clampf((points[i].y - rect.position.y) / h, 0.0, 1.0)
		colors[i] = top_color.lerp(bottom_color, t)
	RenderingServer.canvas_item_add_polygon(canvas, points, colors)

func _stroke(canvas: RID, points: PackedVector2Array, color: Color, width := 1.0) -> void:
	if color.a <= 0.0:
		return
	var closed := points.duplicate()
	closed.append(points[0])
	RenderingServer.canvas_item_add_polyline(canvas, closed, PackedColorArray([color]), width, false)

func _line(canvas: RID, a: Vector2, b: Vector2, color: Color, width := 1.0) -> void:
	if color.a > 0.0:
		RenderingServer.canvas_item_add_line(canvas, a, b, color, width, false)

## Soft multi-layer ambient occlusion drop shadow creating physical elevation without borders.
func _draw_soft_shadow(canvas: RID, rect: Rect2, strength := 1.0, radius := 2.0) -> void:
	if rect.size.x < 10.0 or rect.size.y < 10.0 or strength <= 0.0:
		return
	var s1 := Rect2(rect.position + Vector2(0.0, 1.5), rect.size)
	var s2 := Rect2(rect.position + Vector2(-0.5, 3.0), rect.size + Vector2(1.0, 1.0))
	var s3 := Rect2(rect.position + Vector2(-1.0, 5.0), rect.size + Vector2(2.0, 1.5))
	_fill(canvas, _shape(s3, radius + 1.0), Color(0.08, 0.06, 0.04, 0.055 * strength))
	_fill(canvas, _shape(s2, radius + 0.5), Color(0.09, 0.06, 0.04, 0.095 * strength))
	_fill(canvas, _shape(s1, radius), Color(0.10, 0.07, 0.04, 0.14 * strength))

## Subtle organic handmade washi paper fiber texture or brushed wood grain for tactile immersion.
func _draw_material_grain(canvas: RID, rect: Rect2, is_dark: bool) -> void:
	var w := rect.size.x
	var h := rect.size.y
	if w < 24.0 or h < 14.0:
		return
	if is_dark:
		_draw_tiled_texture(canvas, rect.grow(-1.0), WALNUT_TEX, Color(1.0, 1.0, 1.0, 0.70))
	else:
		_draw_tiled_texture(canvas, rect.grow(-1.0), WASHI_TEX, Color(1.0, 1.0, 1.0, 0.88))

## Borderless elevated surface: cast shadow + directional top-down light wash + top catch-light + material grain.
func _draw_elevated_surface(canvas: RID, rect: Rect2, fill_col: Color, radius := 2.0, shadow_strength := 0.85, grain := true, thickness := 0.0) -> void:
	var is_dark := fill_col.get_luminance() < 0.45
	if fill_col.a > 0.35 and shadow_strength > 0.0:
		_draw_soft_shadow(canvas, rect, shadow_strength, radius)
	var shape := _shape(rect, radius)
	var top_col := fill_col.lightened(0.055 if is_dark else 0.032)
	var bot_col := fill_col.darkened(0.08 if is_dark else 0.038)
	_fill_gradient(canvas, shape, rect, top_col, bot_col)
	if grain:
		_draw_material_grain(canvas, rect, is_dark)
	# Subtle overhead rim catch-light along top edge (pure lighting, no border).
	var rim_top := Color(0.95, 0.86, 0.68, 0.16) if is_dark else Color(1.0, 0.99, 0.95, 0.62)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y, maxf(0.0, rect.size.x - radius * 2.0), 1.0), rim_top)
	# Subtle lower thickness bevel catching underside shade.
	if thickness > 0.0 and rect.size.y >= 16.0:
		var lip_col := Color(0.05, 0.03, 0.02, 0.36) if is_dark else Color(0.32, 0.23, 0.14, 0.17)
		_rect(canvas, Rect2(rect.position.x + radius, rect.end.y - thickness, maxf(0.0, rect.size.x - radius * 2.0), thickness), lip_col)
	else:
		var shade_bot := Color(0.04, 0.02, 0.01, 0.24) if is_dark else Color(0.34, 0.25, 0.16, 0.11)
		_rect(canvas, Rect2(rect.position.x + radius, rect.end.y - 1.0, maxf(0.0, rect.size.x - radius * 2.0), 1.0), shade_bot)

## Borderless recessed tray/inlay: tonal step + soft inner top AO shadow + gentle lower catch-light.
func _draw_recessed_surface(canvas: RID, rect: Rect2, fill_col: Color, radius := 2.0) -> void:
	var is_dark := fill_col.get_luminance() < 0.45
	var shape := _shape(rect, radius)
	var top_col := fill_col.darkened(0.045)
	var bot_col := fill_col.lightened(0.022)
	_fill_gradient(canvas, shape, rect, top_col, bot_col)
	# Soft 2-step inner ambient occlusion shadow beneath the upper rim.
	var ao_1 := Color(0.04, 0.02, 0.01, 0.26) if is_dark else Color(0.28, 0.20, 0.12, 0.13)
	var ao_2 := Color(0.04, 0.02, 0.01, 0.11) if is_dark else Color(0.28, 0.20, 0.12, 0.055)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y, maxf(0.0, rect.size.x - radius * 2.0), 1.5), ao_1)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y + 1.5, maxf(0.0, rect.size.x - radius * 2.0), 1.5), ao_2)
	# Whisper-soft lower lip catch-light.
	var catch_bot := Color(0.92, 0.82, 0.62, 0.11) if is_dark else Color(1.0, 0.99, 0.94, 0.56)
	_rect(canvas, Rect2(rect.position.x + radius, rect.end.y - 1.0, maxf(0.0, rect.size.x - radius * 2.0), 1.0), catch_bot)

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 4.0 or rect.size.y < 4.0 or (bg_color.a == 0.0 and border_color.a == 0.0):
		return
	if kind == "focus":
		_stroke(canvas, _shape(rect.grow(-1.0), 2.0), Color(accent_color, 0.78), 1.5)
		return
	if style_variant in ["wood_seal_ledge", "wood_seal_pressed", "wood_seal_disabled"]:
		_draw_wood_seal_button(canvas, rect)
		return
	if style_variant in ["war_order", "war_order_hover", "war_order_pressed", "war_order_disabled"]:
		_draw_war_order_tally(canvas, rect)
		return
	if style_variant in ["cedar_slip", "cedar_slip_hover", "cedar_slip_pressed", "cedar_slip_disabled"]:
		_draw_cedar_slip(canvas, rect)
		return
	if style_variant in ["brass_clasp", "brass_clasp_hover", "brass_clasp_open"]:
		_draw_brass_clasp(canvas, rect)
		return
	if style_variant == "pixel_button" or kind == "button":
		_draw_tactile_button(canvas, rect, false)
		return
	if style_variant == "pixel_seal" or kind == "primary" or kind == "seal":
		_draw_tactile_button(canvas, rect, true)
		return
	if style_variant == "pixel_plaque" or kind == "plaque":
		_draw_elevated_surface(canvas, rect, bg_color, 2.0, 0.95, true, 1.5)
		return
	if kind == "window":
		_draw_window(canvas, rect)
		return
	if kind == "panel":
		_draw_panel(canvas, rect)
		return
	if kind == "tab":
		if style_variant == "wood_tab":
			_draw_wood_tab(canvas, rect)
			return
		if selected or sunken:
			_draw_elevated_surface(canvas, rect, bg_color, 2.0, 0.45, false, 0.0)
			if style_variant == "vertical":
				_rect(canvas, Rect2(rect.position.x, rect.position.y + 4.0, 3.0, maxf(4.0, rect.size.y - 8.0)), accent_color)
			else:
				_rect(canvas, Rect2(rect.position.x + 4.0, rect.end.y - 2.5, maxf(4.0, rect.size.x - 8.0), 2.5), accent_color)
		elif bg_color.a > 0.02:
			_fill(canvas, _shape(rect, 2.0), bg_color)
		return
	if kind == "card":
		_draw_elevated_surface(canvas, rect, bg_color, 2.5, 0.75, true, 1.5)
		if selected:
			_rect(canvas, Rect2(rect.position.x, rect.position.y + 4.0, 3.0, maxf(4.0, rect.size.y - 8.0)), accent_color)
		return
	# Recessed input field ("field" etc.) — zero outer border, soft inner AO shadow; focused state gets a clean bottom vermilion ink rule.
	_draw_recessed_surface(canvas, rect, bg_color, 2.0)
	if selected:
		_rect(canvas, Rect2(rect.position.x + 3.0, rect.end.y - 2.0, maxf(4.0, rect.size.x - 6.0), 2.0), accent_color)

func _draw_window(canvas: RID, rect: Rect2) -> void:
	if style_variant == "wood_board":
		# Warm dark walnut shrine ema wall — soft directional top lighting & wood grain, no border.
		_draw_elevated_surface(canvas, rect, bg_color, 3.0, 0.0, true, 0.0)
		var plank_y: float = rect.position.y + 72.0
		while plank_y < rect.end.y - 16.0:
			_rect(canvas, Rect2(rect.position.x + 8.0, plank_y, rect.size.x - 16.0, 1.0), Color(0.08, 0.05, 0.03, 0.14))
			plank_y += 76.0
		return
	if style_variant == "scroll_dark":
		_draw_elevated_surface(canvas, rect, bg_color, 3.0, 0.0, true, 0.0)
		return
	# Default / "ledger": warm tactile handmade washi paper sheet, zero outer stroke.
	_draw_elevated_surface(canvas, rect, bg_color, 3.0, 0.0, true, 0.0)

func _draw_wood_tab(canvas: RID, rect: Rect2) -> void:
	if selected:
		var shape := _tab_shape(rect, 2.5)
		_fill(canvas, _tab_shape(Rect2(rect.position + Vector2(-1.0, 1.0), rect.size + Vector2(2.0, 0.0)), 3.0), Color(0.05, 0.03, 0.01, 0.24))
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.035), bg_color)
		# Vermilion lacquer crest along the top of the active mortise wooden tag.
		_rect(canvas, Rect2(rect.position.x + 2.5, rect.position.y, maxf(0.0, rect.size.x - 5.0), 2.5), accent_color)
		_rect(canvas, Rect2(rect.position.x + 3.0, rect.position.y, maxf(0.0, rect.size.x - 6.0), 1.0), Color(1.0, 0.85, 0.72, 0.32))
		return
	var r := Rect2(rect.position.x, rect.position.y + 2.0, rect.size.x, maxf(4.0, rect.size.y - 2.0))
	var shape := _tab_shape(r, 2.0)
	_fill_gradient(canvas, shape, r, bg_color.lightened(0.05), bg_color.darkened(0.10))
	var rim_a := 0.08 if sunken else 0.22
	_rect(canvas, Rect2(r.position.x + 2.0, r.position.y, maxf(0.0, r.size.x - 4.0), 1.0), Color(0.95, 0.84, 0.64, rim_a))
	_rect(canvas, Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), Color(0.04, 0.02, 0.01, 0.34))

func _draw_panel(canvas: RID, rect: Rect2) -> void:
	if style_variant == "wood_drawer":
		# Handcrafted dark-walnut wooden mounting board with left cast shadow, rich walnut timber grain & 4 brass corner studs.
		for band in [[10.0, 0.07], [6.0, 0.12], [3.0, 0.18], [1.0, 0.24]]:
			var sw := float(band[0])
			_rect(canvas, Rect2(rect.position.x - sw, rect.position.y + 2.0, sw, maxf(0.0, rect.size.y - 2.0)), Color(0.04, 0.02, 0.01, float(band[1])))
		var shape := _shape(rect, 2.0)
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.06), bg_color.darkened(0.11))
		_draw_walnut_grain(canvas, rect, false)
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y, maxf(0.0, rect.size.x - 4.0), 1.5), Color(0.95, 0.84, 0.64, 0.26))
		_rect(canvas, Rect2(rect.position.x, rect.position.y + 2.0, 1.5, maxf(0.0, rect.size.y - 4.0)), Color(0.92, 0.78, 0.56, 0.20))
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.end.y - 2.0, maxf(0.0, rect.size.x - 4.0), 2.0), Color(0.04, 0.02, 0.01, 0.44))
		_draw_brass_studs(canvas, rect, 4.5, 2.5)
		return
	if style_variant == "wood_plaque":
		# Carved dark-walnut horizontal timber nameplate / shelf with recessed grained face & side brass mounting pins.
		_draw_soft_shadow(canvas, rect, 0.65, 2.0)
		var shape := _shape(rect, 2.0)
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.075), bg_color.darkened(0.12))
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y, maxf(0.0, rect.size.x - 4.0), 1.5), Color(0.96, 0.85, 0.65, 0.30))
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.end.y - 2.0, maxf(0.0, rect.size.x - 4.0), 2.0), Color(0.04, 0.02, 0.01, 0.48))
		if rect.size.x > 16.0 and rect.size.y > 14.0:
			var inner := rect.grow(-3.0)
			var inner_col := bg_color.darkened(0.16)
			_fill_gradient(canvas, _shape(inner, 1.5), inner, inner_col.darkened(0.03), inner_col.lightened(0.04))
			_draw_walnut_grain(canvas, inner, true)
			_rect(canvas, Rect2(inner.position.x + 1.0, inner.position.y, maxf(0.0, inner.size.x - 2.0), 1.5), Color(0.04, 0.02, 0.01, 0.42))
			_rect(canvas, Rect2(inner.position.x + 1.0, inner.end.y - 1.0, maxf(0.0, inner.size.x - 2.0), 1.0), Color(0.92, 0.80, 0.58, 0.16))
		_draw_side_brass_pins(canvas, rect, 3.5, 2.0)
		return
	if style_variant == "washi_inlay":
		# Recessed warm washi ledger sheet framed by deep inner wood-frame ambient occlusion shadows.
		var shape := _shape(rect, 2.0)
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.02), bg_color.darkened(0.035))
		_draw_material_grain(canvas, rect, false)
		var x0 := rect.position.x + 1.5
		var w0 := maxf(0.0, rect.size.x - 3.0)
		_rect(canvas, Rect2(x0, rect.position.y, w0, 2.0), Color(0.08, 0.05, 0.03, 0.22))
		_rect(canvas, Rect2(x0, rect.position.y + 2.0, w0, 2.0), Color(0.08, 0.05, 0.03, 0.10))
		_rect(canvas, Rect2(x0, rect.position.y + 4.0, w0, 2.0), Color(0.08, 0.05, 0.03, 0.045))
		_rect(canvas, Rect2(rect.position.x, rect.position.y + 2.0, 1.5, maxf(0.0, rect.size.y - 4.0)), Color(0.08, 0.05, 0.03, 0.15))
		_rect(canvas, Rect2(rect.position.x + 1.5, rect.position.y + 2.0, 1.5, maxf(0.0, rect.size.y - 4.0)), Color(0.08, 0.05, 0.03, 0.06))
		_rect(canvas, Rect2(rect.end.x - 1.5, rect.position.y + 2.0, 1.5, maxf(0.0, rect.size.y - 4.0)), Color(0.08, 0.05, 0.03, 0.15))
		_rect(canvas, Rect2(rect.end.x - 3.0, rect.position.y + 2.0, 1.5, maxf(0.0, rect.size.y - 4.0)), Color(0.08, 0.05, 0.03, 0.06))
		_rect(canvas, Rect2(x0, rect.end.y - 1.5, w0, 1.5), Color(1.0, 0.98, 0.92, 0.62))
		return
	if style_variant == "bamboo_slot":
		# Tactile recessed hinoki/bamboo inlay trough with true reed-weave texture & whisper-soft wood joinery (zero heavy bar/border).
		_draw_recessed_surface(canvas, rect, bg_color, 2.0)
		if rect.size.x > 20.0 and rect.size.y > 12.0:
			_draw_tiled_texture(canvas, rect.grow(-1.0), BAMBOO_TEX, Color(1.0, 1.0, 1.0, 0.84))
			# Delicate left & right recessed hinoki shadow ticks instead of a rigid form accent bar
			var tick_h := minf(6.0, maxf(2.0, rect.size.y - 12.0))
			var ty := floorf(rect.get_center().y - tick_h * 0.5)
			_rect(canvas, Rect2(rect.position.x + 2.0, ty, 1.5, tick_h), Color(border_color.r, border_color.g, border_color.b, 0.38))
			_rect(canvas, Rect2(rect.end.x - 3.5, ty, 1.5, tick_h), Color(border_color.r, border_color.g, border_color.b, 0.24))
		return
	if style_variant == "disabled":
		_draw_recessed_surface(canvas, rect, bg_color, 2.0)
		return
	if style_variant == "estate_card" or style_variant == "blueprint":
		# Floating handmade washi sheet hovering cleanly over the living courtyard with soft ambient shadow.
		_draw_elevated_surface(canvas, rect, bg_color, 2.5, 1.25, true, 2.0)
		return
	if style_variant == "estate_cubby" or style_variant == "cubby" or style_variant == "spine":
		# Recessed material tray separated purely by tonal value and soft top inner ambient shadow.
		_draw_recessed_surface(canvas, rect, bg_color, 2.0)
		return
	if style_variant == "folio" or style_variant == "chest" or style_variant == "tally":
		_draw_elevated_surface(canvas, rect, bg_color, 2.5, 0.72, true, 1.5)
		return
	_draw_elevated_surface(canvas, rect, bg_color, 2.0, 0.60, true, 1.0)

func _draw_tactile_button(canvas: RID, rect: Rect2, is_lacquer: bool) -> void:
	var pressed := sunken or style_variant == "pressed"
	if not pressed:
		_draw_elevated_surface(canvas, rect, bg_color, 2.0, 0.85 if is_lacquer else 0.65, false, 2.0)
		# Subtle sunlit sheen across the top third of vermilion lacquer seals.
		if is_lacquer and rect.size.y >= 20.0:
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y + 1.0, maxf(0.0, rect.size.x - 4.0), maxf(2.0, rect.size.y * 0.22)), Color(1.0, 0.94, 0.82, 0.08))
	else:
		var pressed_rect := Rect2(rect.position + Vector2(0.0, 1.0), Vector2(rect.size.x, maxf(4.0, rect.size.y - 1.0)))
		_draw_recessed_surface(canvas, pressed_rect, bg_color.darkened(0.06), 2.0)
	if selected:
		var mark_col := GOLD if is_lacquer else accent_color
		_rect(canvas, Rect2(rect.position.x, rect.position.y + 3.0, 3.0, maxf(4.0, rect.size.y - 6.0)), mark_col)


## Carved urushi-walnut action plaque inlaid flush into dark walnut ledges (zero harsh borders or boxed icon dividers).
func _draw_wood_seal_button(canvas: RID, rect: Rect2) -> void:
	if style_variant == "wood_seal_disabled":
		_draw_recessed_surface(canvas, rect, bg_color, 2.0)
		_draw_walnut_grain(canvas, rect, true)
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.end.y - 1.0, maxf(0.0, rect.size.x - 4.0), 1.0), Color(0.88, 0.76, 0.56, 0.12))
		_rect(canvas, Rect2(rect.position.x + 6.0, floorf(rect.get_center().y - 1.0), 2.0, 2.0), Color(0.45, 0.36, 0.27, 0.50))
		_rect(canvas, Rect2(rect.end.x - 8.0, floorf(rect.get_center().y - 1.0), 2.0, 2.0), Color(0.45, 0.36, 0.27, 0.50))
		return
	var pressed := sunken or style_variant == "wood_seal_pressed"
	if not pressed:
		# Subtle dark mortise shadow collar beneath the inlaid wood plaque
		_rect(canvas, Rect2(rect.position.x - 1.0, rect.position.y + 1.0, rect.size.x + 2.0, rect.size.y + 1.0), Color(0.05, 0.03, 0.02, 0.38))
		var shape := _shape(rect, 2.0)
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.065), bg_color.darkened(0.11))
		_draw_walnut_grain(canvas, rect.grow(-1.0), false)
		# Overhead lantern rim catch-light + carved underside thickness lip
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y, maxf(0.0, rect.size.x - 4.0), 1.5), Color(border_color.r, border_color.g, border_color.b, 0.48))
		_rect(canvas, Rect2(rect.position.x + 2.0, rect.end.y - 2.0, maxf(0.0, rect.size.x - 4.0), 2.0), Color(0.04, 0.02, 0.01, 0.45))
		# Symmetrical forged brass end pins flanking the lacquered bar
		_rect(canvas, Rect2(rect.position.x + 6.0, floorf(rect.get_center().y - 1.0), 2.0, 2.0), Color(border_color.r, border_color.g, border_color.b, 0.82))
		_rect(canvas, Rect2(rect.end.x - 8.0, floorf(rect.get_center().y - 1.0), 2.0, 2.0), Color(border_color.r, border_color.g, border_color.b, 0.82))
	else:
		var sunken_r := Rect2(rect.position + Vector2(0.0, 1.0), Vector2(rect.size.x, maxf(6.0, rect.size.y - 1.0)))
		_draw_recessed_surface(canvas, sunken_r, bg_color.darkened(0.08), 2.0)
		_draw_walnut_grain(canvas, sunken_r, true)
		_rect(canvas, Rect2(sunken_r.position.x + 6.0, floorf(sunken_r.get_center().y - 1.0), 2.0, 2.0), Color(border_color.r, border_color.g, border_color.b, 0.65))
		_rect(canvas, Rect2(sunken_r.end.x - 8.0, floorf(sunken_r.get_center().y - 1.0), 2.0, 2.0), Color(border_color.r, border_color.g, border_color.b, 0.65))


func _slip_shape(rect: Rect2, cut_l: float, cut_r: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var cl := minf(cut_l, minf(rect.size.x, rect.size.y) / 3.0)
	var cr := minf(cut_r, minf(rect.size.x, rect.size.y) / 3.0)
	return PackedVector2Array([
		Vector2(x + cl, y), Vector2(r - cr, y),
		Vector2(r, y + cr), Vector2(r, b - cr),
		Vector2(r - cr, b), Vector2(x + cl, b),
		Vector2(x, b - cl), Vector2(x, y + cl),
	])


## Chamfered octagonal samurai war-order wooden tally (战令木札):
## sculpted bevel corners, walnut-lacquer grain, inlaid forged-brass spine, twin rivets & diagonal hover sheen.
func _draw_war_order_tally(canvas: RID, rect: Rect2) -> void:
	var cut := minf(6.5, rect.size.y * 0.24)
	if style_variant == "war_order_disabled":
		var r_dis := rect
		var sh_dis := _shape(r_dis, cut)
		var is_light := bg_color.get_luminance() > 0.45
		_fill_gradient(canvas, sh_dis, r_dis, bg_color.lightened(0.02), bg_color.darkened(0.04))
		if is_light:
			_draw_tiled_texture(canvas, r_dis.grow(-2.0), WASHI_TEX, Color(0.96, 0.92, 0.80, 0.36))
			_rect(canvas, Rect2(r_dis.position.x + cut, r_dis.position.y, maxf(0.0, r_dis.size.x - cut * 2.0), 1.0), Color(1.0, 0.99, 0.94, 0.65))
		else:
			_draw_walnut_grain(canvas, r_dis.grow(-2.0), true)
		var cy_d := floorf(r_dis.get_center().y)
		_rect(canvas, Rect2(r_dis.position.x + 8.0, cy_d - 4.0, 2.0, 8.0), Color(border_color, 0.42))
		_rect(canvas, Rect2(r_dis.end.x - 10.0, cy_d - 1.0, 2.0, 2.0), Color(border_color, 0.42))
		return

	var pressed := sunken or style_variant == "war_order_pressed"
	var hover := style_variant == "war_order_hover"
	var r := Rect2(rect.position + Vector2(0.0, 2.0 if pressed else (-1.0 if hover else 0.0)), Vector2(rect.size.x, maxf(10.0, rect.size.y - (2.0 if pressed else 0.0))))
	if not pressed:
		# Multi-layer soft ambient cast shadow beneath the raised wooden order plaque.
		_fill(canvas, _shape(Rect2(r.position + Vector2(-1.0, 4.0), r.size + Vector2(2.0, 1.5)), cut + 1.0), Color(0.05, 0.03, 0.01, 0.16 if hover else 0.12))
		_fill(canvas, _shape(Rect2(r.position + Vector2(0.0, 2.0), r.size + Vector2(0.0, 1.0)), cut), Color(0.05, 0.03, 0.01, 0.30))
	var sh := _shape(r, cut)
	var top_col := bg_color.lightened(0.09 if hover else (0.04 if not pressed else -0.05))
	var bot_col := bg_color.darkened(0.14 if not pressed else 0.18)
	_fill_gradient(canvas, sh, r, top_col, bot_col)
	_draw_tiled_texture(canvas, r.grow(-2.0), WALNUT_TEX, Color(1.0, 0.94, 0.84, 0.42))

	# Diagonal warm sunlit sheen across upper-left lacquer face (more pronounced on hover).
	if not pressed and r.size.x > 48.0 and r.size.y > 18.0:
		var sheen_a := 0.15 if hover else 0.07
		var sx := r.position.x + cut + 8.0
		var sw := minf(44.0, r.size.x * 0.36)
		var sheen := PackedVector2Array([
			Vector2(sx, r.position.y + 1.0),
			Vector2(sx + sw, r.position.y + 1.0),
			Vector2(sx + sw - 12.0, r.end.y - 3.0),
			Vector2(sx - 12.0, r.end.y - 3.0),
		])
		_fill(canvas, sheen, Color(1.0, 0.93, 0.76, sheen_a))

	# Overhead specular rim catchlight + carved lower timber thickness lip.
	var rim_a := 0.62 if hover else (0.18 if pressed else 0.44)
	_rect(canvas, Rect2(r.position.x + cut, r.position.y, maxf(0.0, r.size.x - cut * 2.0), 1.5), Color(border_color.r, border_color.g, border_color.b, rim_a))
	if not pressed:
		_rect(canvas, Rect2(r.position.x + cut, r.end.y - 2.5, maxf(0.0, r.size.x - cut * 2.0), 2.5), Color(0.05, 0.02, 0.01, 0.46))
	else:
		_rect(canvas, Rect2(r.position.x + cut, r.position.y, maxf(0.0, r.size.x - cut * 2.0), 2.0), Color(0.04, 0.02, 0.01, 0.34))

	# Signature left inlaid forged-brass tally bar + right carved brass rivet stud.
	var bar_h := maxf(8.0, r.size.y - 14.0)
	var bar_y := floorf(r.get_center().y - bar_h * 0.5)
	_rect(canvas, Rect2(r.position.x + 8.0, bar_y + 1.0, 3.0, bar_h), Color(0.06, 0.03, 0.01, 0.44))
	_rect(canvas, Rect2(r.position.x + 8.0, bar_y, 2.5, bar_h), Color(border_color.r, border_color.g, border_color.b, 0.94 if hover else 0.78))
	_rect(canvas, Rect2(r.position.x + 8.0, bar_y, 1.0, bar_h), Color(1.0, 0.95, 0.80, 0.65 if hover else 0.42))
	var pin_y := floorf(r.get_center().y - 1.5)
	_draw_brass_stud(canvas, Vector2(r.end.x - 10.5, pin_y), 3.0)


## Asymmetric Japanese hinoki/bamboo wooden slip (浅桧木牍签) for restrained secondary settlement actions.
func _draw_cedar_slip(canvas: RID, rect: Rect2) -> void:
	var pressed := sunken or style_variant == "cedar_slip_pressed"
	var hover := style_variant == "cedar_slip_hover"
	var disabled := style_variant == "cedar_slip_disabled"
	var r := Rect2(rect.position + Vector2(0.0, 1.5 if pressed else 0.0), Vector2(rect.size.x, maxf(8.0, rect.size.y - (1.5 if pressed else 0.0))))
	if not pressed and not disabled:
		_fill(canvas, _slip_shape(Rect2(r.position + Vector2(0.0, 2.0), r.size), 2.0, 6.0), Color(0.14, 0.10, 0.06, 0.16 if hover else 0.12))
	var sh := _slip_shape(r, 2.0, 6.0)
	var top_col := bg_color.lightened(0.04 if hover else 0.02)
	var bot_col := bg_color.darkened(0.06 if not pressed else 0.09)
	_fill_gradient(canvas, sh, r, top_col, bot_col)
	_draw_tiled_texture(canvas, r.grow(-1.0), BAMBOO_TEX, Color(1.0, 0.97, 0.90, 0.58 if not disabled else 0.30))
	# Crisp overhead highlight + subtle timber underside lip.
	_rect(canvas, Rect2(r.position.x + 2.0, r.position.y, maxf(0.0, r.size.x - 8.0), 1.0), Color(1.0, 0.99, 0.94, 0.72 if hover else 0.52))
	if not pressed and not disabled:
		_rect(canvas, Rect2(r.position.x + 2.0, r.end.y - 2.0, maxf(0.0, r.size.x - 8.0), 2.0), Color(0.32, 0.23, 0.14, 0.22))
	# Delicate inlaid bamboo-cord binding notch along left spine.
	var notch_h := maxf(6.0, r.size.y - 12.0)
	var ny := floorf(r.get_center().y - notch_h * 0.5)
	_rect(canvas, Rect2(r.position.x + 3.0, ny, 2.0, notch_h), Color(accent_color.r, accent_color.g, accent_color.b, 0.72 if hover else (0.24 if disabled else 0.45)))


## Light antique-hinoki & forged-brass pull-ring chest clasp (浅桧黄铜拉环匣扣).
func _draw_brass_clasp(canvas: RID, rect: Rect2) -> void:
	var open := style_variant == "brass_clasp_open"
	var hover := style_variant == "brass_clasp_hover"
	var is_dark := bg_color.get_luminance() < 0.45
	var r := rect
	_fill(canvas, _shape(Rect2(r.position + Vector2(0.0, 2.0), r.size), 3.0), Color(0.14, 0.10, 0.06, 0.22 if not is_dark else 0.34))
	var sh := _shape(r, 3.0)
	var top_col := bg_color.lightened(0.05 if hover else 0.025)
	var bot_col := bg_color.darkened(0.08 if not is_dark else 0.12)
	_fill_gradient(canvas, sh, r, top_col, bot_col)
	if is_dark:
		_draw_walnut_grain(canvas, r.grow(-1.0), false)
	else:
		_draw_tiled_texture(canvas, r.grow(-1.0), BAMBOO_TEX, Color(1.0, 0.97, 0.90, 0.55))
	# Top catchlight + timber underside bevel.
	_rect(canvas, Rect2(r.position.x + 4.0, r.position.y, maxf(0.0, r.size.x - 8.0), 1.5), Color(1.0, 0.98, 0.92, 0.65) if not is_dark else Color(border_color.r, border_color.g, border_color.b, 0.68))
	_rect(canvas, Rect2(r.position.x + 3.0, r.end.y - 2.0, maxf(0.0, r.size.x - 6.0), 2.0), Color(0.28, 0.20, 0.12, 0.24 if not is_dark else 0.44))
	# Forged brass pull-ring mounted at top-center (flips upright with warm gleam when chest opens).
	var cx := floorf(r.get_center().x)
	var ry := floorf(r.position.y + (3.0 if open else 4.0))
	var ring_col := Color("f7dd94") if open else (Color("b88b3f") if hover else Color("9e783a"))
	_rect(canvas, Rect2(cx - 5.0, ry, 10.0, 2.0), ring_col)
	_rect(canvas, Rect2(cx - 5.0, ry + 2.0, 2.0, 3.0), ring_col)
	_rect(canvas, Rect2(cx + 3.0, ry + 2.0, 2.0, 3.0), ring_col)
	if not open:
		_rect(canvas, Rect2(cx - 4.0, ry + 4.0, 8.0, 1.5), Color(ring_col.r, ring_col.g, ring_col.b, 0.85))
	else:
		_rect(canvas, Rect2(cx - 2.0, ry - 1.0, 4.0, 2.0), Color("fff4d0"))
