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
@export var war_order_disabled_bottom_inset := 2.0
const GOLD := Color("d6b87b")
const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX: Texture2D = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX: Texture2D = preload("res://assets/ui/samurai/textures/bamboo_grain.png")
## Global :focus-visible gate — mouse clicks never leave stray focus outlines; keyboard navigation reveals them cleanly.
static var keyboard_focus_visible := false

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
	var rim := Color("7a5a26")
	var stud := Color("d9ad52")
	var gleam := Color("fff1bf")
	var shadow := Color(0.05, 0.025, 0.01, 0.58)
	_rect(canvas, Rect2(pt + Vector2(0.0, 1.0), Vector2(sz, sz)), shadow)
	_rect(canvas, Rect2(pt, Vector2(sz, sz)), rim)
	if sz >= 2.0:
		_rect(canvas, Rect2(pt, Vector2(sz - 0.5, sz - 0.5)), stud)
	else:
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

## Soft 4-layer warm-umber ambient occlusion drop shadow creating physical elevation without borders.
func _draw_soft_shadow(canvas: RID, rect: Rect2, strength := 1.0, radius := 2.0) -> void:
	if rect.size.x < 10.0 or rect.size.y < 10.0 or strength <= 0.0:
		return
	var s1 := Rect2(rect.position + Vector2(0.0, 1.0), rect.size)
	var s2 := Rect2(rect.position + Vector2(-0.5, 2.5), rect.size + Vector2(1.0, 0.5))
	var s3 := Rect2(rect.position + Vector2(-1.2, 4.5), rect.size + Vector2(2.4, 1.2))
	var s4 := Rect2(rect.position + Vector2(-2.0, 6.8), rect.size + Vector2(4.0, 2.0))
	_fill(canvas, _shape(s4, radius + 1.5), Color(0.07, 0.045, 0.025, 0.032 * strength))
	_fill(canvas, _shape(s3, radius + 1.0), Color(0.075, 0.05, 0.03, 0.058 * strength))
	_fill(canvas, _shape(s2, radius + 0.5), Color(0.085, 0.055, 0.032, 0.095 * strength))
	_fill(canvas, _shape(s1, radius), Color(0.095, 0.062, 0.035, 0.145 * strength))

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

## Borderless recessed tray/inlay: tonal step + smooth 3-step inner top AO shadow + gentle lower catch-light.
func _draw_recessed_surface(canvas: RID, rect: Rect2, fill_col: Color, radius := 2.0) -> void:
	var is_dark := fill_col.get_luminance() < 0.45
	var shape := _shape(rect, radius)
	var top_col := fill_col.darkened(0.048)
	var bot_col := fill_col.lightened(0.024)
	_fill_gradient(canvas, shape, rect, top_col, bot_col)
	# Smooth 3-step inner ambient occlusion shadow beneath the upper rim & whisper side depth.
	var ao_1 := Color(0.04, 0.02, 0.01, 0.28) if is_dark else Color(0.26, 0.18, 0.10, 0.145)
	var ao_2 := Color(0.04, 0.02, 0.01, 0.13) if is_dark else Color(0.26, 0.18, 0.10, 0.072)
	var ao_3 := Color(0.04, 0.02, 0.01, 0.055) if is_dark else Color(0.26, 0.18, 0.10, 0.032)
	var span_w := maxf(0.0, rect.size.x - radius * 2.0)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y, span_w, 1.5), ao_1)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y + 1.5, span_w, 1.5), ao_2)
	_rect(canvas, Rect2(rect.position.x + radius, rect.position.y + 3.0, span_w, 1.5), ao_3)
	if rect.size.y >= 16.0:
		var side_ao := Color(0.04, 0.02, 0.01, 0.10) if is_dark else Color(0.28, 0.20, 0.12, 0.045)
		_rect(canvas, Rect2(rect.position.x, rect.position.y + radius, 1.0, maxf(0.0, rect.size.y - radius * 2.0)), side_ao)
		_rect(canvas, Rect2(rect.end.x - 1.0, rect.position.y + radius, 1.0, maxf(0.0, rect.size.y - radius * 2.0)), side_ao)
	# Whisper-soft lower lip catch-light.
	var catch_bot := Color(0.92, 0.82, 0.62, 0.13) if is_dark else Color(1.0, 0.99, 0.94, 0.60)
	_rect(canvas, Rect2(rect.position.x + radius, rect.end.y - 1.0, span_w, 1.0), catch_bot)

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 4.0 or rect.size.y < 4.0 or (bg_color.a == 0.0 and border_color.a == 0.0):
		return
	if kind == "focus":
		if not keyboard_focus_visible:
			return
		var ring_c := border_color if border_color.a > 0.05 else accent_color
		_stroke(canvas, _shape(rect.grow(-1.0), 2.0), Color(ring_c, 0.82), 1.5)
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
		elif style_variant == "tab_hover":
			_fill_gradient(canvas, _shape(rect, 2.5), rect, Color(0.97, 0.94, 0.87, 0.88), Color(0.93, 0.89, 0.80, 0.78))
			_rect(canvas, Rect2(rect.position.x + 2.5, rect.position.y, maxf(0.0, rect.size.x - 5.0), 1.0), Color(1.0, 0.99, 0.95, 0.72))
			_rect(canvas, Rect2(rect.position.x + 8.0, rect.end.y - 2.0, maxf(4.0, rect.size.x - 16.0), 2.0), Color(accent_color, 0.34))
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
	# Japanese notched wood-fuda ledger bookmark (和风折耳木签): 45° chamfered shoulders.
	var cut := minf(6.0, rect.size.x * 0.16)
	if selected:
		var shape := _tab_shape(rect, cut)
		var shadow_r := Rect2(rect.position + Vector2(-1.0, 1.0), rect.size + Vector2(2.0, 0.0))
		_fill(canvas, _tab_shape(shadow_r, cut + 0.5), Color(0.05, 0.03, 0.01, 0.26))
		_fill_gradient(canvas, shape, rect, bg_color.lightened(0.035), bg_color)
		# Vermilion lacquer crest inlaid across the chamfered crown + delicate gold-leaf underline
		var crest_x := rect.position.x + cut
		var crest_w := maxf(0.0, rect.size.x - cut * 2.0)
		_rect(canvas, Rect2(crest_x, rect.position.y, crest_w, 3.0), accent_color)
		_rect(canvas, Rect2(crest_x + 1.0, rect.position.y, maxf(0.0, crest_w - 2.0), 1.0), Color(1.0, 0.88, 0.72, 0.36))
		_rect(canvas, Rect2(crest_x, rect.position.y + 3.0, crest_w, 1.0), Color(0.86, 0.69, 0.36, 0.42))
		# Soft inner side depth ticks along the paper fold
		_rect(canvas, Rect2(rect.position.x, rect.position.y + cut, 1.0, maxf(0.0, rect.size.y - cut)), Color(0.58, 0.46, 0.32, 0.20))
		_rect(canvas, Rect2(rect.end.x - 1.0, rect.position.y + cut, 1.0, maxf(0.0, rect.size.y - cut)), Color(0.58, 0.46, 0.32, 0.20))
		return
	var r := Rect2(rect.position.x, rect.position.y + 3.0, rect.size.x, maxf(4.0, rect.size.y - 3.0))
	var sub_cut := minf(5.0, r.size.x * 0.14)
	var shape := _tab_shape(r, sub_cut)
	_fill_gradient(canvas, shape, r, bg_color.lightened(0.06), bg_color.darkened(0.11))
	_draw_walnut_grain(canvas, r, true)
	var rim_a := 0.08 if sunken else 0.28
	_rect(canvas, Rect2(r.position.x + sub_cut, r.position.y, maxf(0.0, r.size.x - sub_cut * 2.0), 1.0), Color(0.95, 0.84, 0.64, rim_a))
	# Tiny centered brass fuda pinhole on interactive unselected wooden bookmark
	if not sunken and r.size.x >= 28.0:
		var cx := floorf(r.position.x + r.size.x * 0.5)
		_rect(canvas, Rect2(cx - 1.0, r.position.y + 2.5, 2.0, 2.0), Color(0.85, 0.68, 0.38, 0.55))
	_rect(canvas, Rect2(r.position.x, r.end.y - 2.0, r.size.x, 2.0), Color(0.04, 0.02, 0.01, 0.38))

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
	if style_variant == "tooltip":
		# Refined Edo smoked-ebony lacquer tooltip slip: crisp contrast over both light washi paper & dark courtyard/sky.
		_draw_soft_shadow(canvas, rect, 1.35, 3.0)
		var tshape := _shape(rect, 3.0)
		_fill_gradient(canvas, tshape, rect, Color(0.125, 0.102, 0.084, 0.96), Color(0.086, 0.070, 0.058, 0.96))
		_stroke(canvas, _shape(rect.grow(-0.5), 2.5), Color(0.84, 0.73, 0.52, 0.30), 1.0)
		_rect(canvas, Rect2(rect.position.x + 3.0, rect.position.y + 1.0, maxf(0.0, rect.size.x - 6.0), 1.0), Color(1.0, 0.96, 0.88, 0.20))
		if rect.size.y >= 16.0:
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y + 5.0, 2.0, maxf(4.0, rect.size.y - 10.0)), Color(0.82, 0.42, 0.29, 0.85))
		return
	if style_variant == "folio" or style_variant == "chest" or style_variant == "tally":
		_draw_elevated_surface(canvas, rect, bg_color, 2.5, 0.72, true, 1.5)
		return
	_draw_elevated_surface(canvas, rect, bg_color, 2.0, 0.60, true, 1.0)

func _draw_tactile_button(canvas: RID, rect: Rect2, is_lacquer: bool) -> void:
	if style_variant == "quiet_hover":
		var qshape := _shape(rect, 3.0)
		_fill_gradient(canvas, qshape, rect, Color(0.56, 0.42, 0.25, 0.14), Color(0.56, 0.42, 0.25, 0.09))
		_stroke(canvas, _shape(rect.grow(-0.5), 2.5), Color(0.64, 0.48, 0.28, 0.28), 1.0)
		_rect(canvas, Rect2(rect.position.x + 3.0, rect.position.y + 0.5, maxf(0.0, rect.size.x - 6.0), 1.0), Color(1.0, 0.98, 0.92, 0.52))
		return
	if style_variant == "check_hover":
		_fill(canvas, _shape(rect, 4.0), Color(0.56, 0.42, 0.25, 0.10))
		_rect(canvas, Rect2(rect.position.x + 4.0, rect.position.y + 0.5, maxf(0.0, rect.size.x - 8.0), 1.0), Color(1.0, 0.98, 0.92, 0.42))
		return
	var pressed := sunken or style_variant == "pressed"
	var hovered := style_variant == "button_hover"
	if not pressed:
		_draw_elevated_surface(canvas, rect, bg_color, 2.0, (1.02 if hovered else 0.92) if is_lacquer else (0.90 if hovered else 0.70), not is_lacquer, 2.0)
		if hovered and not is_lacquer:
			_stroke(canvas, _shape(rect.grow(-0.5), 2.0), Color(border_color.r, border_color.g, border_color.b, 0.46), 1.0)
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y + 0.5, maxf(0.0, rect.size.x - 4.0), 1.5), Color(1.0, 0.99, 0.94, 0.78))
		# Authentic satin urushi lacquer meniscus along upper bevel of vermilion seals (restrained, zero plastic gloss).
		if is_lacquer and rect.size.y >= 18.0:
			var span := maxf(0.0, rect.size.x - 4.0)
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y + 0.5, span, 1.5), Color(1.0, 0.91, 0.76, 0.30 if hovered else 0.22))
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.position.y + 2.0, span, maxf(2.0, rect.size.y * 0.24)), Color(1.0, 0.94, 0.82, 0.12 if hovered else 0.085))
			_rect(canvas, Rect2(rect.position.x + 2.0, rect.end.y - 2.5, span, 1.0), Color(0.18, 0.04, 0.02, 0.24))
	else:
		var pressed_rect := Rect2(rect.position + Vector2(0.0, 1.0), Vector2(rect.size.x, maxf(4.0, rect.size.y - 1.0)))
		_draw_recessed_surface(canvas, pressed_rect, bg_color.darkened(0.065), 2.0)
		if not is_lacquer:
			_draw_material_grain(canvas, pressed_rect, pressed_rect.size.x > 24.0 and bg_color.get_luminance() < 0.45)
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


func _stepped_pixel_rect(canvas: RID, r: Rect2, col: Color, step := 2.0) -> void:
	if col.a <= 0.0 or r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var rr := Rect2(r.position.floor(), r.size.floor())
	if rr.size.x <= step * 2.0 or rr.size.y <= step * 2.0:
		_rect(canvas, rr, col)
		return
	_rect(canvas, Rect2(rr.position.x + step, rr.position.y, rr.size.x - step * 2.0, rr.size.y), col)
	_rect(canvas, Rect2(rr.position.x, rr.position.y + step, rr.size.x, rr.size.y - step * 2.0), col)


func _draw_carved_inner_corners(canvas: RID, r: Rect2, col: Color, inset := 5.0, arm := 5.0) -> void:
	# 与本阵手雕朱文印同源的四隅内雕角纹（零外框、零暗黑铁皮包角）
	var x0 := r.position.x + inset
	var y0 := r.position.y + inset
	var x1 := r.end.x - inset
	var y1 := r.end.y - inset
	_rect(canvas, Rect2(x0, y0, arm, 1.5), col)
	_rect(canvas, Rect2(x0, y0, 1.5, arm), col)
	_rect(canvas, Rect2(x1 - arm, y0, arm, 1.5), col)
	_rect(canvas, Rect2(x1 - 1.5, y0, 1.5, arm), col)
	_rect(canvas, Rect2(x0, y1 - 1.5, arm, 1.5), col)
	_rect(canvas, Rect2(x0, y1 - arm, 1.5, arm), col)
	_rect(canvas, Rect2(x1 - arm, y1 - 1.5, arm, 1.5), col)
	_rect(canvas, Rect2(x1 - 1.5, y1 - arm, 1.5, arm), col)


## Hand-carved Japanese cinnabar/hinoki war-seal tally (温润手雕朱泥/暖杉木印):
## aligns 100% with CampCraftButtons hanko-seal warmth — natural woodgrain, carved inner corners,
## subtle paper-fiber texture, delicate left silk-cord hole & soft grounded AO shadow.
func _draw_war_order_tally(canvas: RID, rect: Rect2) -> void:
	var rr := Rect2(rect.position.floor(), rect.size.floor())
	if style_variant == "war_order_disabled":
		var dr := Rect2(rr.position, Vector2(rr.size.x, maxf(10.0, rr.size.y - war_order_disabled_bottom_inset)))
		_stepped_pixel_rect(canvas, dr, bg_color, 2.0)
		_draw_tiled_texture(canvas, dr.grow(-2.0), WASHI_TEX, Color(0.96, 0.92, 0.80, 0.42))
		_rect(canvas, Rect2(dr.position.x + 2.0, dr.position.y, maxf(0.0, dr.size.x - 4.0), 1.0), Color(0.34, 0.27, 0.19, 0.14))
		_rect(canvas, Rect2(dr.position.x + 2.0, dr.end.y - 1.5, maxf(0.0, dr.size.x - 4.0), 1.5), Color(1.0, 0.99, 0.94, 0.56))
		_draw_carved_inner_corners(canvas, dr, Color(0.56, 0.46, 0.34, 0.32), 5.0, 4.5)
		return

	var pressed := sunken or style_variant == "war_order_pressed"
	var hover := style_variant == "war_order_hover"
	var dy := 1.5 if pressed else (-1.0 if hover else 0.0)
	var body := Rect2(rr.position + Vector2(0.0, dy), Vector2(rr.size.x, maxf(12.0, rr.size.y - 2.5)))
	var mid_y := floorf(body.position.y + body.size.y * 0.5)

	# 1. 柔和暖褐落地投影（彻底去除生硬黑块影）
	if not pressed:
		_draw_soft_shadow(canvas, body, 0.95 if hover else 0.72, 2.0)

	# 2. 像素阶梯温润朱泥 / 暖杉木印体 + 有机木纹肌理
	var top_col := bg_color.lightened(0.07 if hover else (0.03 if not pressed else -0.05))
	var bot_col := bg_color.darkened(0.11 if not pressed else 0.16)
	_stepped_pixel_rect(canvas, body, bot_col, 2.0)
	_stepped_pixel_rect(canvas, Rect2(body.position, Vector2(body.size.x, floorf(body.size.y * 0.58))), top_col, 2.0)
	_draw_tiled_texture(canvas, body.grow(-2.0), WALNUT_TEX, Color(1.0, 0.95, 0.86, 0.38))

	# 3. 宣纸印泥微粒（与本阵手雕朱印完全同源）
	for pt in [Vector2(0.18, 0.28), Vector2(0.36, 0.74), Vector2(0.68, 0.24), Vector2(0.82, 0.68)]:
		var sx := floorf(body.position.x + body.size.x * pt.x)
		var sy := floorf(body.position.y + body.size.y * pt.y)
		_rect(canvas, Rect2(sx, sy, 2.0, 2.0), Color(0.98, 0.92, 0.78, 0.13))

	# 4. 顶沿温润日光高光 + 底沿柔和木厚（按下转为内凹顶影）
	if not pressed:
		_rect(canvas, Rect2(body.position.x + 3.0, body.position.y, maxf(0.0, body.size.x - 6.0), 1.5), Color(1.0, 0.94, 0.80, 0.34 if hover else 0.22))
		_rect(canvas, Rect2(body.position.x + 2.0, body.end.y - 2.0, maxf(0.0, body.size.x - 4.0), 2.0), Color(0.14, 0.06, 0.03, 0.34))
	else:
		_rect(canvas, Rect2(body.position.x + 2.0, body.position.y, maxf(0.0, body.size.x - 4.0), 2.0), Color(0.12, 0.05, 0.02, 0.36))
		_rect(canvas, Rect2(body.position.x + 2.0, body.end.y - 1.0, maxf(0.0, body.size.x - 4.0), 1.0), Color(0.98, 0.90, 0.74, 0.18))

	# 5. 四隅内雕暖金角纹（克制典雅，彻底淘汰暗黑铁皮包角与铆钉）
	var corner_col := Color(border_color.r, border_color.g, border_color.b, 0.76 if hover else 0.54)
	_draw_carved_inner_corners(canvas, body, corner_col, 4.5, 4.5)

	# 6. 左缘精巧穿孔细丝结（仅留一枚克制器物识别点）
	var hole_x := body.position.x + 8.0
	_rect(canvas, Rect2(hole_x, mid_y - 2.0, 2.5, 4.0), Color(0.16, 0.08, 0.05, 0.62))
	var thread_col := Color("f0d188") if hover else Color("d9b870")
	_rect(canvas, Rect2(body.position.x, mid_y - 1.0, 9.0, 2.0), thread_col)
	_rect(canvas, Rect2(body.position.x + 1.0, mid_y - 1.0, 6.0, 1.0), Color("fff3d4", 0.55))


## Hand-cut notched Japanese hinoki wooden slip with hemp/crimson cord hole (手切穿孔桧木简牌).
func _draw_cedar_slip(canvas: RID, rect: Rect2) -> void:
	var rr := Rect2(rect.position.floor(), rect.size.floor())
	var pressed := sunken or style_variant == "cedar_slip_pressed"
	var hover := style_variant == "cedar_slip_hover"
	var disabled := style_variant == "cedar_slip_disabled"
	var dy := 1.5 if pressed else (-0.5 if hover else 0.0)
	var body := Rect2(rr.position + Vector2(0.0, dy), Vector2(rr.size.x, maxf(10.0, rr.size.y - 2.0)))
	var mid_y := floorf(body.position.y + body.size.y * 0.5)

	if not pressed and not disabled:
		_fill(canvas, _slip_shape(Rect2(body.position + Vector2(0.0, 2.0), body.size), 2.0, 5.0), Color(0.18, 0.12, 0.07, 0.24 if hover else 0.18))

	# 手削右斜角古桧木简（哑光竹木肌理，零现代塑料底边）
	var sh := _slip_shape(body, 2.0, 5.0)
	var top_col := bg_color.lightened(0.04 if hover else 0.015)
	var bot_col := bg_color.darkened(0.06 if not pressed else 0.10)
	_fill_gradient(canvas, sh, body, top_col, bot_col)
	_draw_tiled_texture(canvas, body.grow(-1.0), BAMBOO_TEX, Color(1.0, 0.96, 0.88, 0.68 if not disabled else 0.34))

	if not pressed:
		_rect(canvas, Rect2(body.position.x + 2.0, body.position.y, maxf(0.0, body.size.x - 7.0), 1.5), Color(1.0, 0.99, 0.94, 0.74 if hover else 0.54))
		_rect(canvas, Rect2(body.position.x + 2.0, body.end.y - 2.0, maxf(0.0, body.size.x - 7.0), 2.0), Color(0.32, 0.23, 0.14, 0.28))
	else:
		_rect(canvas, Rect2(body.position.x + 2.0, body.position.y, maxf(0.0, body.size.x - 7.0), 1.5), Color(0.28, 0.20, 0.12, 0.24))

	# 左侧穿孔麻绳/朱丝编结（手切古简特征细节）
	var hole_col := Color("4a3826") if not disabled else Color("9e927d")
	var cord_col := Color("a83c2c") if hover else (Color("7d6245") if not disabled else Color("b4a790"))
	_rect(canvas, Rect2(body.position.x + 5.0, mid_y - 1.5, 3.0, 3.0), hole_col)
	_rect(canvas, Rect2(body.position.x, mid_y - 1.0, 6.0, 2.0), cord_col)
	_rect(canvas, Rect2(body.position.x + 1.0, mid_y - 1.0, 2.0, 1.0), Color(0.95, 0.88, 0.72, 0.45 if not disabled else 0.2))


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
