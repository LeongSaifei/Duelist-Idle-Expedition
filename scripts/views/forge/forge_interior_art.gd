@tool
extends RefCounted
## High-craft 560x350 Forge Workshop interior compositor ("锻造坊室内").
## Composites live seasonal & daylight exterior sky behind transparent clerestory lattice cutouts
## with offline-crafted pixel art (smithy_base.png + camp-tier upgrade overlays), rendered at exact
## 2x TEXTURE_FILTER_NEAREST on the fixed 1120x700 canvas.

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const W := 560
const H := 350
const Calendar := preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")

const BASE_TEX: Texture2D = preload("res://assets/forge/interior/smithy_base.png")
const TIER_MID_TEX: Texture2D = preload("res://assets/forge/interior/smithy_tier_mid.png")
const TIER_HIGH_TEX: Texture2D = preload("res://assets/forge/interior/smithy_tier_high.png")
const OIL_BOTTLES_ATLAS: Texture2D = preload("res://assets/forge/interior/oil_bottles_atlas.png")
const CLOSEUP_TEX := {
	"smelt": preload("res://assets/forge/closeup/closeup_smelt.png"),
	"inscriptions": preload("res://assets/forge/closeup/closeup_inscriptions.png"),
	"doctrines": preload("res://assets/forge/closeup/closeup_doctrines.png"),
	"oils": preload("res://assets/forge/closeup/closeup_oils.png"),
}


static func closeup_texture(station_key: String) -> Texture2D:
	return CLOSEUP_TEX.get(station_key, CLOSEUP_TEX["smelt"])

static var _cache := {}
static var _src_imgs := {}
static var _oil_bottle_cache := {}


static func base_texture(tier: int, day_bucket := 0, season := 0, moon_phase := 0.5) -> ImageTexture:
	var t := clampi(tier, 0, 4)
	var db := clampi(day_bucket, 0, 2) # 0 = day, 1 = dusk/dawn, 2 = night
	var s := clampi(season, 0, 3)
	var mp := fposmod(moon_phase, 1.0)
	var mp_q := (roundi(mp * 8.0) % 8) if db == 2 else 0
	var key := "%d_%d_%d_%d" % [t, db, s, mp_q]
	if _cache.has(key):
		return _cache[key]
	var img := _compose(t, db, s, mp)
	var tex := ImageTexture.create_from_image(img)
	if _cache.size() > 32:
		_cache.clear()
	_cache[key] = tex
	return tex


static func oil_bottle_texture(index: int) -> AtlasTexture:
	var idx := clampi(index, 0, 3)
	if _oil_bottle_cache.has(idx):
		return _oil_bottle_cache[idx]
	var at := AtlasTexture.new()
	at.atlas = OIL_BOTTLES_ATLAS
	at.region = Rect2(idx * 32, 0, 32, 48)
	_oil_bottle_cache[idx] = at
	return at


static func _img_of(key: String, tex: Texture2D) -> Image:
	if _src_imgs.has(key):
		return _src_imgs[key]
	var img: Image = tex.get_image()
	if img != null and img.get_format() != Image.FORMAT_RGBA8:
		img = img.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	_src_imgs[key] = img
	return img


static func _compose(tier: int, db: int, season: int, moon_phase: float) -> Image:
	var canvas := Image.create(W, H, false, Image.FORMAT_RGBA8)
	canvas.fill(Color("22160f"))
	# 1. Paint live daylight/twilight/night sky + seasonal foliage tips behind the two clerestory window cutouts!
	for wx in [194, 396]:
		_paint_window_sky(canvas, wx, 75, 76, 38, db, season, moon_phase)
	# 2. Blit offline-crafted high-craft smithy interior on top
	var base := _img_of("base", BASE_TEX)
	if base != null:
		canvas.blend_rect(base, Rect2i(0, 0, W, H), Vector2i.ZERO)
	# 3. Blit camp-tier progressive smithy furnishings (Camp Lv.5+ mid, Lv.8+ high)
	if tier >= 2:
		var mid := _img_of("mid", TIER_MID_TEX)
		if mid != null:
			canvas.blend_rect(mid, Rect2i(0, 0, W, H), Vector2i.ZERO)
	if tier >= 3:
		var hi := _img_of("high", TIER_HIGH_TEX)
		if hi != null:
			canvas.blend_rect(hi, Rect2i(0, 0, W, H), Vector2i.ZERO)
	return canvas


static func _paint_window_sky(img: Image, x: int, y: int, w: int, h: int, db: int, season: int, moon_phase: float) -> void:
	var top_c := Color("6fa4bd") if db == 0 else (Color("52436b") if db == 1 else Color("111b33"))
	var mid_c := Color("b0d2d9") if db == 0 else (Color("b8736c") if db == 1 else Color("1c2c4d"))
	var bot_c := Color("e6f0e6") if db == 0 else (Color("f0ad70") if db == 1 else Color("2b3e63"))
	for row in range(h):
		var frac := float(row) / float(maxi(1, h - 1))
		var c := top_c.lerp(mid_c, frac * 2.0) if frac < 0.5 else mid_c.lerp(bot_c, (frac - 0.5) * 2.0)
		img.fill_rect(Rect2i(x, y + row, w, 1), c)
	# Night stars + moon crescent in right window
	if db == 2:
		for st in [Vector2i(10, 7), Vector2i(28, 12), Vector2i(52, 6), Vector2i(64, 14)]:
			if st.x < w and st.y < h:
				img.set_pixel(x + st.x, y + st.y, Color("fff6d6"))
		if x > 300:
			var mx := x + 56
			var my := y + 12
			for dy in range(-4, 5):
				for dx in range(-4, 5):
					if dx * dx + dy * dy <= 16:
						var lit := Calendar.moon_lit_at(float(dx) / 4.0, float(dy) / 4.0, moon_phase)
						if lit > 0.05:
							img.set_pixel(mx + dx, my + dy, Color("fff6d4"))
	InteriorStage.mark_window(img, Rect2i(x, y, w, h), true)
	# Soft distant pine/sakura/maple ridge silhouettes peeking into lower clerestory panes
	var ridge := Color("5e7c66") if season == 0 else (Color("486b52") if season == 1 else (Color("9e543a") if season == 2 else Color("9db1bd")))
	if db == 1:
		ridge = ridge.lerp(Color("4a3236"), 0.45)
	elif db == 2:
		ridge = ridge.lerp(Color("162238"), 0.68)
	for dx in range(w):
		var hill := int(7.0 + sin(float(dx + x) * 0.11) * 3.5 + cos(float(dx) * 0.06) * 2.0)
		img.fill_rect(Rect2i(x + dx, y + h - hill, 1, hill), ridge)
	InteriorStage.mark_window(img, Rect2i(x, y, w, h))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
	_src_imgs.clear()
	_oil_bottle_cache.clear()
