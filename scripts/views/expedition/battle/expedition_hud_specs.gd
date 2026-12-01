extends RefCounted
## Material and typography constants shared by the battle HUD and report.

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Art = preload("res://scripts/battle_art/board_art_config.gd")
const WALNUT_TEX = preload("res://assets/ui/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/textures/washi_paper.png")
const BAMBOO_TEX = preload("res://assets/ui/textures/bamboo_grain.png")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const TOP_STRIP_INSET := 10.0
const BATTLE_HUD_WIDTH := 368.0
const TOP_STRIP_HEIGHT := 44.0
const TOP_STRIP_BOTTOM := TOP_STRIP_INSET + TOP_STRIP_HEIGHT
const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")

# Pigment for each battlefield recipe. The active lighting supplies the surface tint.
const BATTLE_PIGMENTS := {
	"art_shrine": Color("b08a5b"), "art_overgrown": Color("718358"),
	"art_spring_shrine": Color("c5818d"), "art_summer_grove": Color("60946b"),
	"art_autumn_court": Color("b46645"), "art_winter_shrine": Color("889fae"),
	"art_moonlit_shrine": Color("626d9a"), "art_mist_valley": Color("a28bb0"),
	"art_reed_marsh": Color("548b83"), "art_fungal_karst": Color("418d79"),
	"art_crystal_depths": Color("548cbb"), "art_frost_forest": Color("65a29d"),
	"art_snow_pass": Color("819fbf"), "art_basalt_rift": Color("8c6258"),
	"art_ashen_fortress": Color("907179"), "art_river_sanctuary": Color("749b91"),
	"art_crescent_dunes": Color("c39756"), "art_tide_pools": Color("5395ae"),
	"art_cinder_caldera": Color("b16843"), "art_wind_steppe": Color("91a46c"),
	"art_salt_pan": Color("a7ad9d"), "art_shingle_inlet": Color("85969a"),
	"art_obsidian_flow": Color("716886"), "art_hay_meadow": Color("bf9d53"),
	"art_lotus_backwater": Color("789765"), "art_fossil_quarry": Color("ae9079"),
	"art_paper_yard": Color("b6a094"), "art_tea_terraces": Color("809b58"),
	"art_glacial_cirque": Color("76a9bd"), "art_kiln_yard": Color("b57760"),
}


static func battle_palette(map_data: Dictionary) -> Dictionary:
	var art := Art.settings(map_data)
	var render: Dictionary = Art.Library.recipe(art.theme).get("render", {})
	var profile: String = art.effects.profile
	var lighting: Dictionary = render.get("lighting", {}).get(profile, {})
	var ambient := Color.from_string(lighting.get("ambient", ""), Color("e9dfcf"))
	var key := Color.from_string(lighting.get("key", ""), Color("ffdeaf"))
	var pigment: Color = BATTLE_PIGMENTS.get(art.theme, ambient)
	var tone := pigment.lerp(ambient.lerp(key, 0.25), 0.18)
	var dark: bool = profile == "night" or bool(render.get("cave_haze", false))
	var paper := Color("25272b").lerp(tone.darkened(0.61), 0.72) if dark else Color("fff8eb").lerp(tone.lightened(0.48), 0.48)
	var ink := Color("f9f3e8").lerp(tone.lightened(0.60), 0.14) if dark else Color("251e19").lerp(tone.darkened(0.54), 0.27)
	return {
		"dark": dark,
		"bg": Color(paper, 0.95),
		"ink": ink,
		"muted": ink.lerp(paper, 0.36),
		"accent": tone.lightened(0.38) if dark else tone.darkened(0.32),
		"hover": Color(paper.lerp(tone, 0.18), 0.88),
		"chip_active": Color(paper.lerp(tone, 0.27), 0.94),
		"washi_tint": Color(paper.lightened(0.43), 0.12 if dark else 0.30),
		"top_hi": Color(paper.lightened(0.5), 0.34 if dark else 0.82),
		"bottom_shade": Color(paper.darkened(0.52), 0.34 if dark else 0.22),
		"shadow": Color(tone.darkened(0.82), 0.42 if dark else 0.20),
	}


## 统一和风拟物绘制原语：供舆图章牌、军情卷轴、兵符名札与双轴捷报绘卷共用，保持木纹、鎏金、朱穗与铆钉色阶单源一致。

static func draw_chamfer_wood_panel(canvas: CanvasItem, rect: Rect2, fill_col: Color, dark_wood: bool,
		chamfer: float = 3.0, rivets: bool = true, bevel_col: Color = Color.TRANSPARENT) -> void:
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	if w < 12.0 or h < 12.0:
		return
	var c := minf(chamfer, minf(w * 0.25, h * 0.25))
	var poly := PackedVector2Array([
		Vector2(x + c, y), Vector2(x + w - c, y),
		Vector2(x + w, y + c), Vector2(x + w, y + h - c),
		Vector2(x + w - c, y + h), Vector2(x + c, y + h),
		Vector2(x, y + h - c), Vector2(x, y + c),
	])
	canvas.draw_colored_polygon(poly, fill_col)
	var grain_rect := Rect2(x + 2.0, y + 2.0, w - 4.0, h - 5.0)
	if dark_wood:
		canvas.draw_texture_rect(WALNUT_TEX, grain_rect, true, Color(0.88, 0.74, 0.58, 0.28))
	else:
		canvas.draw_texture_rect(BAMBOO_TEX, grain_rect, true, Color(0.92, 0.84, 0.68, 0.52))
	var hi_col := bevel_col if bevel_col.a > 0.01 else (Color("cfa65e", 0.36) if dark_wood else Color(1.0, 0.97, 0.88, 0.52))
	canvas.draw_rect(Rect2(x + 1.0, y + c + 1.0, 1.5, h - (c + 1.0) * 2.0), hi_col)
	canvas.draw_rect(Rect2(x + w - 2.0, y + c + 1.0, 2.0, h - (c + 1.0) * 2.0), Color(0.06, 0.03, 0.01, 0.48) if dark_wood else Color("7a5b38", 0.40))
	canvas.draw_rect(Rect2(x + 2.0, y + h - 3.5, w - 4.0, 3.5), Color(0.06, 0.03, 0.01, 0.68) if dark_wood else Color("7a5b38", 0.62))
	if rivets:
		var rv_col := Color("d2a85f", 0.80) if dark_wood else Color("8a6a41", 0.70)
		for pt in [
			Vector2(x + 4.0, y + 5.0), Vector2(x + w - 6.0, y + 5.0),
			Vector2(x + 4.0, y + h - 7.0), Vector2(x + w - 6.0, y + h - 7.0),
		]:
			canvas.draw_rect(Rect2(pt, Vector2(2.0, 2.0)), rv_col)


static func draw_wood_roller_v(canvas: CanvasItem, x: float, y: float, h: float, width: float = 14.0, shadow_side: float = 1.0) -> void:
	if h < 16.0:
		return
	var sh_x := x + width if shadow_side > 0.0 else x - 4.0
	canvas.draw_rect(Rect2(sh_x, y + 8.0, 4.0, h - 12.0), Color(0.08, 0.05, 0.02, 0.24))
	canvas.draw_rect(Rect2(x, y, width, h), Color("463120"))
	canvas.draw_texture_rect(WALNUT_TEX, Rect2(x, y, width, h), true, Color(0.95, 0.84, 0.68, 0.34))
	canvas.draw_rect(Rect2(x + 2.0, y, maxf(2.0, width * 0.28), h), Color("886443", 0.72))
	canvas.draw_rect(Rect2(x + 3.0, y, 1.5, h), Color("c49c69", 0.68))
	canvas.draw_rect(Rect2(x + width - 4.0, y, 4.0, h), Color("24170e", 0.76))
	var cap_h := 8.0 if width >= 12.0 else 5.0
	for cap_y in [y - cap_h + 1.0, y + h - 1.0]:
		canvas.draw_rect(Rect2(x - 1.0, cap_y, width + 2.0, cap_h), Color("382618"))
		canvas.draw_rect(Rect2(x, cap_y + 1.0, width, cap_h - 2.0), Color("c9a057"))
		canvas.draw_rect(Rect2(x + 2.0, cap_y + 1.0, maxf(2.0, width * 0.35), cap_h - 2.0), Color("f4d996"))
		canvas.draw_rect(Rect2(x + 1.0, cap_y + 2.0, width - 2.0, 1.5), Color("fff4cb", 0.78))


static func draw_wood_roller_h(canvas: CanvasItem, x: float, y: float, w: float, height: float = 6.0, cap_w: float = 6.0, bamboo: bool = false) -> void:
	if w < 16.0:
		return
	var rod := Rect2(x, y, w, height)
	canvas.draw_rect(Rect2(rod.position + Vector2(1.0, 2.0), rod.size), Color(0.08, 0.05, 0.02, 0.26))
	canvas.draw_rect(rod, Color("493322"))
	canvas.draw_texture_rect(BAMBOO_TEX if bamboo else WALNUT_TEX, rod, true, Color(0.95, 0.86, 0.70, 0.36))
	canvas.draw_rect(Rect2(x + cap_w, y + 1.0, w - cap_w * 2.0, maxf(1.5, height * 0.28)), Color("946f48", 0.72))
	canvas.draw_rect(Rect2(x + cap_w, y + height - 1.5, w - cap_w * 2.0, 1.5), Color("24170e", 0.68))
	for cx in [x, x + w - cap_w]:
		canvas.draw_rect(Rect2(cx, y - 0.5, cap_w, height + 1.0), Color("3c2818"))
		canvas.draw_rect(Rect2(cx + 1.0, y + 0.5, cap_w - 2.0, height - 1.0), Color("c9a057"))
		canvas.draw_rect(Rect2(cx + 1.0, y + 1.5, cap_w - 2.0, 1.5), Color("f7df9d"))


static func draw_silk_tassel(canvas: CanvasItem, anchor: Vector2, cord_h: float = 6.0, fringe_h: float = 9.0) -> void:
	var tx := anchor.x
	var ty := anchor.y
	canvas.draw_rect(Rect2(tx, ty, 2.0, cord_h), Color("9e3022"))
	canvas.draw_rect(Rect2(tx - 1.0, ty + cord_h - 1.0, 4.0, 3.0), Color("d6a44e"))
	canvas.draw_rect(Rect2(tx - 1.5, ty + cord_h + 2.0, 5.0, fringe_h), Color("b03828", 0.94))
	canvas.draw_rect(Rect2(tx - 0.5, ty + cord_h + 3.0, 2.0, maxf(2.0, fringe_h - 3.0)), Color("df654c", 0.76))


static func draw_wax_seal(canvas: CanvasItem, center: Vector2, radius: float = 5.0) -> void:
	canvas.draw_circle(center + Vector2(0.0, 1.0), radius + 0.5, Color(0.14, 0.05, 0.03, 0.22))
	canvas.draw_circle(center, radius, Color("a93627", 0.88))
	canvas.draw_circle(center, radius * 0.68, Color("c44b38", 0.85))
	canvas.draw_rect(Rect2(center.x - 1.0, center.y - 1.0, 2.0, 2.0), Color("f2d59a", 0.78))
