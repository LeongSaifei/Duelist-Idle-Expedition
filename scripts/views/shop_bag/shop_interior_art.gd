extends RefCounted
## 万屋商铺室内 560×350 像素画卷合成器：
## 在离线像素底图（含透明木格高窗）后方动态合成昼夜四季天幕与明月，并按营火等级叠加进阶陈设层。

const TEX_BASE: Texture2D = preload("res://assets/ui/samurai/shop/yorozuya_base.png")
const TEX_MID: Texture2D = preload("res://assets/ui/samurai/shop/yorozuya_tier_mid.png")
const TEX_HIGH: Texture2D = preload("res://assets/ui/samurai/shop/yorozuya_tier_high.png")

const W := 560
const H := 350

static var _cache := {}


static func _sky_colors(season: int, night: float, dusk: float) -> Array[Color]:
	var day_top := Color("6f9fc9")
	var day_bot := Color("d9e7ec")
	match season:
		1:
			day_top = Color("558ec7")
			day_bot = Color("d8edf2")
		2:
			day_top = Color("6b8fb3")
			day_bot = Color("ebd9bc")
		3:
			day_top = Color("7b95ad")
			day_bot = Color("e2e8ed")
	var top := day_top.lerp(Color("a35b52"), dusk * 0.65).lerp(Color("1a243b"), night)
	var bot := day_bot.lerp(Color("f0ad72"), dusk * 0.75).lerp(Color("2b3c5c"), night)
	return [top, bot]


static func compose(tier: int, daylight: Vector3, season := 0, moon_phase := 0.5) -> ImageTexture:
	var n_q := int(round(clampf(daylight.x, 0.0, 1.0) * 8.0))
	var d_q := int(round(clampf(daylight.y, 0.0, 1.0) * 6.0))
	var m_q := int(round(clampf(moon_phase, 0.0, 1.0) * 4.0))
	var key := "%d_%d_%d_%d_%d" % [clampi(tier, 0, 2), clampi(season, 0, 3), n_q, d_q, m_q]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var night := float(n_q) / 8.0
	var dusk := float(d_q) / 6.0
	var sky := _sky_colors(season, night, dusk)

	# Fill the sky by row, then paint each ridge column below its silhouette.
	var win_boxes := [Rect2i(46, 70, 112, 46), Rect2i(212, 70, 136, 50)]
	var hill := Color("567054") if season != 2 else Color("8f6845")
	if season == 3:
		hill = Color("b6c4cf")
	hill = hill.lerp(Color("1c283a"), night * 0.72)
	for wb: Rect2i in win_boxes:
		for y in range(wb.position.y, wb.end.y):
			var t := clampf(float(y - wb.position.y) / float(wb.size.y), 0.0, 1.0)
			img.fill_rect(Rect2i(wb.position.x, y, wb.size.x, 1), sky[0].lerp(sky[1], t))
		for x in range(wb.position.x, wb.end.x):
			var ridge_h := wb.end.y - 8 - int(round(sin(float(x) * 0.055) * 4.0 + cos(float(x) * 0.13) * 2.0))
			img.fill_rect(Rect2i(x, ridge_h, 1, wb.end.y - ridge_h), hill)

	# Paint moon in center clerestory window at evening/night
	if night > 0.35:
		var mx := 292
		var my := 84
		var mr := 6.0
		var moon_col := Color("f7ecd0")
		for dy in range(-7, 8):
			for dx in range(-7, 8):
				if float(dx * dx + dy * dy) <= mr * mr:
					img.set_pixel(mx + dx, my + dy, moon_col)

	# Composite base shop interior + progressive Camp tier overlays
	var base_img := TEX_BASE.get_image()
	if base_img != null:
		img.blend_rect(base_img, Rect2i(0, 0, W, H), Vector2i.ZERO)
	if tier >= 1:
		var mid_img := TEX_MID.get_image()
		if mid_img != null:
			img.blend_rect(mid_img, Rect2i(0, 0, W, H), Vector2i.ZERO)
	if tier >= 2:
		var high_img := TEX_HIGH.get_image()
		if high_img != null:
			img.blend_rect(high_img, Rect2i(0, 0, W, H), Vector2i.ZERO)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
