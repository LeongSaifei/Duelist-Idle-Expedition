extends Control
## 图鉴 5.1 · 16-bit 和风浮世绘像素生态绘景引擎（全手绘整数像素画布，零糊图拼贴）：
## - 彻底弃用拉伸模糊的远征切片，以像素级 Bayer 2×2 抖动天色、多层山峦远景、
##   精细和风建筑/自然风物（幽竹古泽、残月石塔、星渊浮碑、赤岳熔岩、白壁瓦塀、枫林古道、古社月台、竹庭夜雾、町家暖廊、工匠格子窗、神社鸟居、缘侧暖阳）
##   与透视地面纹理，为魔物、人物、邻里三卷分别绘制「左页袖珍画片（112×94）」与「右页阔幅剧场（224×108 @ 2× NEAREST）」。
## - 中央 50% 舞台始终保持清净开阔，风物分列左右翼构图，与前景 2× 整数像素角色 1:1 像素密度融为一体。

const InteriorStage = preload("res://scripts/views/shared/rendering/interior_stage_base.gd")
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const STAGE_W := 224
const STAGE_H := 108
const CARD_W := 112
const CARD_H := 94

const INK := Color("221812")
const BAYER2 := [
	[0, 2],
	[3, 1],
]

static var _stage_cache := {}
static var _card_cache := {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_caches)


static func clear_caches() -> void:
	_stage_cache.clear()
	_card_cache.clear()

var lineage := "Swamp"
var is_human := false
var masked := false
var upcoming := false
var craft_tier := "collected" # unseen | sketch | collected | boss | upcoming
var variant_seed := 0
var motion_enabled := true
var daylight := Vector3.ZERO
var _elapsed := 0.0
var _accum := 0.0
var _flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	queue_redraw()


func configure(group_key: String, human := false, is_masked := false, is_upcoming := false, tier := "", seed_val := 0) -> void:
	var resolved_tier := tier
	if resolved_tier.is_empty():
		resolved_tier = "unseen" if is_masked else ("upcoming" if is_upcoming else "collected")
	if lineage == group_key and is_human == human and masked == is_masked and upcoming == is_upcoming and craft_tier == resolved_tier and variant_seed == seed_val:
		return
	lineage = group_key
	is_human = human
	masked = is_masked
	upcoming = is_upcoming
	craft_tier = resolved_tier
	variant_seed = seed_val
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled)


func set_daylight(value: Vector3) -> void:
	if daylight.distance_squared_to(value) > 0.0004:
		daylight = value
		queue_redraw()


func pulse_signature() -> void:
	_flash = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or not is_visible_in_tree():
		return
	var needs_tick := motion_enabled and craft_tier != "unseen"
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.8)
		needs_tick = true
	if not needs_tick:
		return
	_elapsed += delta
	_accum += delta
	if _accum >= 0.06 or _flash > 0.0:
		_accum = 0.0
		queue_redraw()


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return
	var db := InteriorStage.day_bucket(daylight, 0.45, 0.35)
	var tex := stage_texture(lineage, is_human, masked, upcoming, craft_tier, variant_seed, db)
	if tex != null:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false)

	var w := size.x
	var h := size.y
	var gy := floorf(h * 0.80)

	# 活态像素微粒（对齐 2px 整数像素网格，与 2× 背景密度严丝合缝）
	if craft_tier != "unseen":
		var pal := _palette_for(lineage, is_human, db)
		var part_c: Color = pal.particle
		var count := 10 if craft_tier == "boss" else 7
		for i in range(count):
			var base_x := fmod(float(i * 63 + variant_seed * 29 + 20), maxf(24.0, w - 32.0)) + 16.0
			var phase := _elapsed * (0.72 + float(i % 3) * 0.25) + float(i) * 1.57
			var px_x := floorf((base_x + sin(phase) * (10.0 if is_human else 7.0)) * 0.5) * 2.0
			var px_y := 0.0
			if lineage in ["Inferno", "Abyssal", "Undead"]:
				var spd := 16.0 if lineage == "Inferno" else 9.5
				px_y = fmod(gy - 8.0 - (_elapsed * (spd + float(i % 3) * 4.0) + float(i * 29)), maxf(22.0, gy - 16.0))
				if px_y < 10.0:
					px_y += gy - 18.0
			elif is_human and not lineage.begins_with("Town"):
				px_y = fmod(float(12 + i * 25) + _elapsed * (9.5 + float(i % 3) * 3.0), maxf(22.0, gy - 12.0)) + 6.0
			else:
				px_y = fmod(float(16 + i * 21 + variant_seed * 9), maxf(18.0, gy - 26.0)) + cos(phase * 1.1) * 5.0
			px_y = floorf(px_y * 0.5) * 2.0
			var twinkle := 0.52 + 0.40 * sin(phase * 1.35)
			var pc := Color("f6da86") if (craft_tier == "boss" and i % 2 == 0) else part_c
			if is_human and not lineage.begins_with("Town") and i % 3 == 0:
				pc = Color("f4bec8")
			var sz := 2.0 if i % 2 == 0 else 4.0
			if lineage in ["Undead", "Swamp"] and i % 3 == 0:
				draw_rect(Rect2(px_x - 2.0, px_y - 2.0, sz + 4.0, sz + 4.0), Color(pc.r, pc.g, pc.b, twinkle * 0.16))
			draw_rect(Rect2(px_x, px_y, 2.0, 2.0), Color(pc.r, pc.g, pc.b, twinkle * 0.85))

	# 试招脉冲水纹涟漪
	if _flash > 0.02:
		var sh_center := Vector2(w * 0.5, floorf(h * 0.85))
		var rip_t := 1.0 - _flash
		var rip_rx := w * (0.11 + rip_t * 0.16)
		var rip_ry := maxf(4.0, h * (0.025 + rip_t * 0.04))
		var rip_pts := PackedVector2Array()
		for k in range(25):
			var ang := TAU * float(k) / 24.0
			rip_pts.append(sh_center + Vector2(cos(ang) * rip_rx, sin(ang) * rip_ry))
		var rip_col := Color("e2b964", _flash * 0.48) if craft_tier == "boss" else Color("8b7557", _flash * 0.36)
		draw_polyline(rip_pts, rip_col, 1.5, true)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.94, 0.78, _flash * 0.12))


static func stage_texture(group_key: String, human := false, is_masked := false, is_upcoming := false, tier := "", seed_val := 0, day_bucket := 0) -> ImageTexture:
	var resolved_tier := tier if not tier.is_empty() else ("unseen" if is_masked else ("upcoming" if is_upcoming else "collected"))
	var v := posmod(seed_val, 4)
	var key := "st|%s|%d|%s|%d|%d" % [group_key, 1 if human else 0, resolved_tier, v, day_bucket]
	if _stage_cache.has(key):
		return _stage_cache[key]
	var img := _render_diorama(STAGE_W, STAGE_H, group_key, human, resolved_tier, v, day_bucket, false)
	var tex := ImageTexture.create_from_image(img)
	_stage_cache[key] = tex
	return tex


static func card_texture(group_key: String, human := false, is_masked := false, is_upcoming := false, tier := "", seed_val := 0) -> ImageTexture:
	var resolved_tier := tier if not tier.is_empty() else ("unseen" if is_masked else ("upcoming" if is_upcoming else "collected"))
	var v := posmod(seed_val, 4)
	var key := "cd|%s|%d|%s|%d" % [group_key, 1 if human else 0, resolved_tier, v]
	if _card_cache.has(key):
		return _card_cache[key]
	var img := _render_diorama(CARD_W, CARD_H, group_key, human, resolved_tier, v, 0, true)
	var tex := ImageTexture.create_from_image(img)
	_card_cache[key] = tex
	return tex


# ── 低级像素绘图原语（全程整数像素，零抗锯齿发虚） ──

static func neighbor_habitat_key(group_id: String) -> String:
	match group_id:
		"artisan":
			return "Town_Craft"
		"elder":
			return "Town_Shrine"
		"pet":
			return "Town_Pet"
		_:
			return "Town_Inn"


static func _dither_grad(img: Image, x0: int, y0: int, w: int, h: int, stops: Array) -> void:
	# 浮世绘「ぼかし」木版叠色：大面积保持清透平涂色带，仅在色阶交界 2px 处落轻点抖动，彻底消除满屏棋盘格噪点
	var n := stops.size()
	if n < 2 or h <= 0 or w <= 0:
		return
	var bands := (n - 1) * 2
	for dy in range(h):
		var py := y0 + dy
		if py < 0 or py >= img.get_height():
			continue
		var pos := float(dy) / float(maxi(1, h - 1)) * float(bands)
		var bi := mini(bands - 1, int(floorf(pos)))
		var frac := pos - float(bi)
		var t0 := float(bi) / float(bands) * float(n - 1)
		var t1 := float(bi + 1) / float(bands) * float(n - 1)
		var c0 := _sample_stops(stops, t0)
		var c1 := _sample_stops(stops, t1)
		# 仅在每条色带最后 18% 处做极克制的 1px 隔点过渡，其余 82% 纯净平涂
		if frac < 0.82:
			PixelPainter.tint_rect(img, x0, py, w, 1, c0)
		else:
			var edge_f := (frac - 0.82) / 0.18
			var even := (py & 1) == 0
			if edge_f >= 0.65 and even:
				PixelPainter.rect(img, x0, py, w, 1, c1)
			else:
				var use_next := edge_f >= 0.65 or even
				PixelPainter.alternating_row(img, x0, py, w, c1 if use_next else c0, c0 if use_next else c1)


static func _sample_stops(stops: Array, t: float) -> Color:
	var n := stops.size()
	var idx := clampi(int(floorf(t)), 0, n - 2)
	var f := clampf(t - float(idx), 0.0, 1.0)
	var a: Color = stops[idx]
	var b: Color = stops[idx + 1]
	return a.lerp(b, f)


static func _vline(img: Image, x: int, y0: int, y1: int, col: Color) -> void:
	PixelPainter.tint_rect(img, x, mini(y0, y1), 1, absi(y1 - y0) + 1, col)


static func _hline(img: Image, x0: int, x1: int, y: int, col: Color) -> void:
	PixelPainter.tint_rect(img, mini(x0, x1), y, absi(x1 - x0) + 1, 1, col)


static func _draw_mountain_ridge(img: Image, w: int, gy: int, base_h: int, amp: int, freq: float, phase: float, col_fill: Color, col_rim: Color, pine_crest := false) -> void:
	for x in range(w):
		var u := float(x) / float(maxi(1, w))
		var h1 := sin(u * TAU * freq + phase) * float(amp) * 0.62
		var h2 := sin(u * TAU * (freq * 2.1) + phase * 1.7 + 0.8) * float(amp) * 0.28
		var h3 := cos(u * TAU * (freq * 4.3) + phase * 0.5) * float(amp) * 0.10
		var top_y := gy - base_h - int(roundf(h1 + h2 + h3))
		top_y = clampi(top_y, 6, gy)
		if top_y < gy:
			PixelPainter.tint_pixel(img, x, top_y, col_rim)
			_vline(img, x, top_y + 1, gy, col_fill)
			if pine_crest and ((x + int(phase * 10.0)) % 5 == 0) and top_y > 10:
				PixelPainter.tint_pixel(img, x, top_y - 1, col_fill)
				if (x % 10 == 0):
					PixelPainter.tint_pixel(img, x, top_y - 2, col_fill)


static func _draw_clouds(img: Image, w: int, max_y: int, col_hi: Color, col_lo: Color, seed_val: int, is_card: bool) -> void:
	var n := 2 if is_card else 4
	for i in range(n):
		var cw := (18 if is_card else 32) + ((seed_val * 7 + i * 11) % 14)
		var cx := int(float(w) * (0.14 + float(i) * (0.58 if is_card else 0.24))) + ((seed_val * 13) % 12) - 6
		var cy := 12 + ((i * 11 + seed_val * 5) % maxi(8, max_y - 18))
		PixelPainter.tint_rect(img, cx, cy, cw, 2, col_hi)
		PixelPainter.tint_rect(img, cx + 3, cy - 1, cw - 6, 1, col_hi)
		PixelPainter.tint_rect(img, cx - 2, cy + 2, cw + 4, 2, col_lo)


# ── 和风浮世绘色板（全系谱手工校准：明快通透、与暖米和纸与暗墨精灵绝配） ──

static func _palette_for(group_key: String, human: bool, db: int) -> Dictionary:
	var pal: Dictionary
	if group_key == "Town_Inn" or group_key == "Town":
		pal = {
			"sky": [Color("8cb4c2"), Color("c6dad8"), Color("ece5d0"), Color("f5ebd4")],
			"mtn_far": Color("8da69e"), "mtn_far_rim": Color("a5bdb2"),
			"mtn_mid": Color("65826c"), "mtn_mid_rim": Color("7d9c82"),
			"ground_hi": Color("dfd2b8"), "ground": Color("ccbc9e"), "ground_lo": Color("b5a283"),
			"orb": Color("fdf3d6"), "orb_halo": Color("f6e4bc"),
			"accent": Color("a63c2d"), "wood_dk": Color("473020"), "wood": Color("6e4c32"), "wood_hi": Color("966e4c"),
			"foliage_dk": Color("9c5263"), "foliage": Color("db8ea0"), "foliage_hi": Color("f5cbd6"),
			"particle": Color("f5d292"),
		}
	elif group_key == "Town_Craft":
		pal = {
			"sky": [Color("95a8b5"), Color("c9d3d4"), Color("e9dfd0"), Color("f3e8d4")],
			"mtn_far": Color("869499"), "mtn_far_rim": Color("9fadb0"),
			"mtn_mid": Color("63736b"), "mtn_mid_rim": Color("798c82"),
			"ground_hi": Color("cec3b2"), "ground": Color("b8ab98"), "ground_lo": Color("9c8e7a"),
			"orb": Color("fcefd0"), "orb_halo": Color("eedab0"),
			"accent": Color("d47c38"), "wood_dk": Color("3b271a"), "wood": Color("5e3f29"), "wood_hi": Color("855e40"),
			"foliage_dk": Color("3b593c"), "foliage": Color("587d52"), "foliage_hi": Color("7da372"),
			"particle": Color("f2bd6b"),
		}
	elif group_key == "Town_Shrine":
		pal = {
			"sky": [Color("82a5b8"), Color("bdd1d6"), Color("e8e3d2"), Color("f3ead7")],
			"mtn_far": Color("7f9996"), "mtn_far_rim": Color("99b3ad"),
			"mtn_mid": Color("4e6e58"), "mtn_mid_rim": Color("668a6e"),
			"ground_hi": Color("ddd3be"), "ground": Color("cac0a8"), "ground_lo": Color("b3a68c"),
			"orb": Color("fcf4da"), "orb_halo": Color("f2e4bf"),
			"accent": Color("b03b2c"), "wood_dk": Color("4a2d20"), "wood": Color("6e4532"), "wood_hi": Color("8f5f46"),
			"foliage_dk": Color("873222"), "foliage": Color("c75838"), "foliage_hi": Color("eb925b"),
			"particle": Color("f2a866"),
		}
	elif group_key == "Town_Pet":
		pal = {
			"sky": [Color("9ab8be"), Color("cde0d8"), Color("efe8d3"), Color("f7eed9")],
			"mtn_far": Color("91aa9e"), "mtn_far_rim": Color("a9c2b5"),
			"mtn_mid": Color("678566"), "mtn_mid_rim": Color("82a17e"),
			"ground_hi": Color("b88b5e"), "ground": Color("996e46"), "ground_lo": Color("7a5433"),
			"orb": Color("fff6db"), "orb_halo": Color("f8e7be"),
			"accent": Color("b03d2e"), "wood_dk": Color("4a311e"), "wood": Color("734e32"), "wood_hi": Color("9e724d"),
			"foliage_dk": Color("3b5e3b"), "foliage": Color("5e8755"), "foliage_hi": Color("89b078"),
			"particle": Color("fae09c"),
		}
	elif human:
		match group_key:
			"knight":
				pal = {
					"sky": [Color("7ea0b8"), Color("b8ced6"), Color("e8e1cc"), Color("f5ead2")],
					"mtn_far": Color("7f96a6"), "mtn_far_rim": Color("a6bbc7"),
					"mtn_mid": Color("577260"), "mtn_mid_rim": Color("718f78"),
					"ground_hi": Color("dfd4bc"), "ground": Color("ccc0a4"), "ground_lo": Color("b5a689"),
					"orb": Color("fff5d9"), "orb_halo": Color("f5e2b5"),
					"accent": Color("9e3d2d"), "wood_dk": Color("3b2a1e"), "wood": Color("5e4431"), "wood_hi": Color("856348"),
					"foliage_dk": Color("2a4731"), "foliage": Color("446b49"), "foliage_hi": Color("689167"),
					"particle": Color("f5d798"),
				}
			"ranger":
				pal = {
					"sky": [Color("8aa8b0"), Color("c4d4cc"), Color("eae2cc"), Color("f3e5c8")],
					"mtn_far": Color("7e948c"), "mtn_far_rim": Color("99afa6"),
					"mtn_mid": Color("596e52"), "mtn_mid_rim": Color("758c68"),
					"ground_hi": Color("cbb896"), "ground": Color("b59f7a"), "ground_lo": Color("947e5c"),
					"orb": Color("fcf1d4"), "orb_halo": Color("f0dbb0"),
					"accent": Color("b84c2e"), "wood_dk": Color("422c1d"), "wood": Color("66462e"), "wood_hi": Color("8c6443"),
					"foliage_dk": Color("822d1f"), "foliage": Color("c45433"), "foliage_hi": Color("e88e54"),
					"particle": Color("eb9e60"),
				}
			"mage":
				pal = {
					"sky": [Color("59698c"), Color("8694b0"), Color("c4c6d4"), Color("e0dbe0")],
					"mtn_far": Color("616c87"), "mtn_far_rim": Color("7d88a3"),
					"mtn_mid": Color("435166"), "mtn_mid_rim": Color("5b6c85"),
					"ground_hi": Color("bfb9b2"), "ground": Color("a69f98"), "ground_lo": Color("87807a"),
					"orb": Color("f4f1de"), "orb_halo": Color("d9d9cc"),
					"accent": Color("b03f30"), "wood_dk": Color("36282b"), "wood": Color("573f42"), "wood_hi": Color("7a5b5c"),
					"foliage_dk": Color("2a3d3d"), "foliage": Color("425e5c"), "foliage_hi": Color("628580"),
					"particle": Color("f4d58d"),
				}
			_: # Assassin & others
				pal = {
					"sky": [Color("6b8287"), Color("9cb0b0"), Color("cfd9d2"), Color("e3e8de")],
					"mtn_far": Color("677d7d"), "mtn_far_rim": Color("839997"),
					"mtn_mid": Color("445c54"), "mtn_mid_rim": Color("5c786d"),
					"ground_hi": Color("b8bfb8"), "ground": Color("9da69f"), "ground_lo": Color("7f8a82"),
					"orb": Color("f5f6e6"), "orb_halo": Color("dce3d5"),
					"accent": Color("8f3830"), "wood_dk": Color("2b3033"), "wood": Color("464e52"), "wood_hi": Color("687378"),
					"foliage_dk": Color("2d4738"), "foliage": Color("496e56"), "foliage_hi": Color("6f967a"),
					"particle": Color("d9ebcf"),
				}
	else:
		match group_key:
			"Swamp":
				pal = {
					"sky": [Color("789488"), Color("a7bfb0"), Color("d4dec9"), Color("e5ebd6")],
					"mtn_far": Color("6c8578"), "mtn_far_rim": Color("859e90"),
					"mtn_mid": Color("4b6656"), "mtn_mid_rim": Color("64826d"),
					"ground_hi": Color("9fb08b"), "ground": Color("829470"), "ground_lo": Color("5c7054"),
					"water": Color("6b8c82"), "water_hi": Color("a2bfb3"),
					"orb": Color("f4f5df"), "orb_halo": Color("dce6cc"),
					"accent": Color("52754a"), "wood_dk": Color("3d3326"), "wood": Color("5c4e3a"), "wood_hi": Color("7d6b52"),
					"foliage_dk": Color("324d39"), "foliage": Color("4e7052"), "foliage_hi": Color("789974"),
					"particle": Color("e9f5a8"),
				}
			"Undead":
				pal = {
					"sky": [Color("515e78"), Color("78869e"), Color("aeb8c7"), Color("d0d6de")],
					"mtn_far": Color("566278"), "mtn_far_rim": Color("717e96"),
					"mtn_mid": Color("3d4759"), "mtn_mid_rim": Color("546178"),
					"ground_hi": Color("a8aeb3"), "ground": Color("8e9499"), "ground_lo": Color("6f767d"),
					"orb": Color("f2f4e8"), "orb_halo": Color("cfd9df"),
					"accent": Color("7ab8ab"), "wood_dk": Color("2f333b"), "wood": Color("4a505c"), "wood_hi": Color("697180"),
					"foliage_dk": Color("38454f"), "foliage": Color("52636e"), "foliage_hi": Color("738791"),
					"particle": Color("a8e8d8"),
				}
			"Void":
				pal = {
					"sky": [Color("544875"), Color("7a6c9c"), Color("b0a4c7"), Color("d4cce0")],
					"mtn_far": Color("584c78"), "mtn_far_rim": Color("756799"),
					"mtn_mid": Color("3d3457"), "mtn_mid_rim": Color("594c7a"),
					"ground_hi": Color("a79eb8"), "ground": Color("8a809c"), "ground_lo": Color("69607a"),
					"orb": Color("f3ebff"), "orb_halo": Color("d2c2eb"),
					"accent": Color("a37ee0"), "wood_dk": Color("2b243d"), "wood": Color("42385c"), "wood_hi": Color("625485"),
					"foliage_dk": Color("3c3259"), "foliage": Color("5c4d85"), "foliage_hi": Color("8a75ba"),
					"particle": Color("e2c9ff"),
				}
			"Inferno":
				pal = {
					"sky": [Color("783d38"), Color("b05a46"), Color("db8b65"), Color("f0bc8d")],
					"mtn_far": Color("6e3d39"), "mtn_far_rim": Color("945448"),
					"mtn_mid": Color("472b2a"), "mtn_mid_rim": Color("693f3b"),
					"ground_hi": Color("735e58"), "ground": Color("594742"), "ground_lo": Color("3d302d"),
					"orb": Color("fce8bd"), "orb_halo": Color("f0b77d"),
					"accent": Color("eb7b38"), "wood_dk": Color("2e1e1d"), "wood": Color("4a312e"), "wood_hi": Color("6e4a44"),
					"foliage_dk": Color("4d2824"), "foliage": Color("783b30"), "foliage_hi": Color("b0583c"),
					"particle": Color("ffba6b"),
				}
			"Abyssal":
				pal = {
					"sky": [Color("3e6c78"), Color("63949c"), Color("9cc2c2"), Color("c8ded9")],
					"mtn_far": Color("3e6973"), "mtn_far_rim": Color("588791"),
					"mtn_mid": Color("2d525c"), "mtn_mid_rim": Color("426e78"),
					"ground_hi": Color("a8bdba"), "ground": Color("89a19e"), "ground_lo": Color("688280"),
					"orb": Color("e6faf5"), "orb_halo": Color("b5e0d9"),
					"accent": Color("5bc2b8"), "wood_dk": Color("223d45"), "wood": Color("355c66"), "wood_hi": Color("52838f"),
					"foliage_dk": Color("2a5459"), "foliage": Color("407a7d"), "foliage_hi": Color("68a6a3"),
					"particle": Color("b3f5eb"),
				}
			_: # Clockwork & fallback
				pal = {
					"sky": [Color("85725c"), Color("b39f84"), Color("d9cbb0"), Color("ebe0c8")],
					"mtn_far": Color("7a6854"), "mtn_far_rim": Color("96826b"),
					"mtn_mid": Color("5c4c3c"), "mtn_mid_rim": Color("786450"),
					"ground_hi": Color("c9b99d"), "ground": Color("b09e82"), "ground_lo": Color("8f7d62"),
					"orb": Color("fcf0d2"), "orb_halo": Color("e8d2a2"),
					"accent": Color("c79342"), "wood_dk": Color("3d2e20"), "wood": Color("5e4832"), "wood_hi": Color("876a4b"),
					"foliage_dk": Color("5c4830"), "foliage": Color("856b47"), "foliage_hi": Color("b59564"),
					"particle": Color("f2d085"),
				}
	# 昼夜色温微调（黄昏暖金、夜间月靛）
	if db == 1:
		var warm := Color("e8a674")
		var sky_out: Array[Color] = []
		for c: Color in pal.sky:
			sky_out.append(c.lerp(warm, 0.22))
		pal["sky"] = sky_out
	elif db == 2:
		var cool := Color("334466")
		var sky_out: Array[Color] = []
		for c: Color in pal.sky:
			sky_out.append(c.lerp(cool, 0.30))
		pal["sky"] = sky_out
		pal["ground_hi"] = (pal.ground_hi as Color).lerp(Color("455269"), 0.24)
		pal["ground"] = (pal.ground as Color).lerp(Color("364154"), 0.26)
	return pal


# ── 主像素画布合成器（左页袖珍画片 & 右页阔幅剧场共用高精像素工艺，构图分区清晰） ──

static func _render_diorama(w: int, h: int, group_key: String, human: bool, tier: String, v: int, db: int, is_card: bool) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gy := int(floorf(float(h) * (0.80 if is_card else 0.78)))

	# 1. 未识态：「古籍石拓片」（纯像素 Bayer 抖动宣纸底 + 淡墨远山 + 古拓双线角印）
	if tier == "unseen":
		_dither_grad(img, 0, 0, w, h, [Color("e4dac6"), Color("eae1ce"), Color("f0e8d6")])
		_draw_mountain_ridge(img, w, gy, int(float(h) * 0.14), int(float(h) * 0.08), 1.3, 0.4 + float(v) * 0.8, Color("dcd2bd"), Color("d4c9b2"), false)
		PixelPainter.tint_circle(img, w / 2, int(float(h) * 0.46), mini(w, h) / 3, Color(0.54, 0.46, 0.36, 0.06))
		_hline(img, int(float(w) * 0.14), int(float(w) * 0.86), gy, Color("b8aa91"))
		# 古拓内角细线
		var m := 5 if is_card else 7
		var ln := 4 if is_card else 6
		var cc := Color("b4a68d")
		_hline(img, m, m + ln, m, cc)
		_vline(img, m, m, m + ln, cc)
		_hline(img, w - 1 - m - ln, w - 1 - m, m, cc)
		_vline(img, w - 1 - m, m, m + ln, cc)
		_hline(img, m, m + ln, h - 1 - m, cc)
		_vline(img, m, h - 1 - m - ln, h - 1 - m, cc)
		_hline(img, w - 1 - m - ln, w - 1 - m, h - 1 - m, cc)
		_vline(img, w - 1 - m, h - 1 - m - ln, h - 1 - m, cc)
		_draw_pixel_frame_recess(img, w, h)
		return img

	var pal := _palette_for(group_key, human, db)
	var sky: Array[Color] = []
	for c: Color in pal.sky:
		sky.append(c)

	# 2. 浮世绘 Bayer 抖动天色渐变
	_dither_grad(img, 0, 0, w, gy, sky)

	# 3. 像素日月轮与流云带（按变奏左右平衡）
	var orb_x := int(float(w) * (0.24 if (v % 2 == 0) else 0.76))
	var orb_y := int(float(gy) * (0.28 if is_card else 0.25))
	var orb_r := 5 if is_card else 9
	PixelPainter.tint_circle(img, orb_x, orb_y, orb_r + 3, Color(pal.orb_halo.r, pal.orb_halo.g, pal.orb_halo.b, 0.28))
	PixelPainter.tint_circle(img, orb_x, orb_y, orb_r, pal.orb)
	if group_key == "Void":
		# 虚空月蚀缺口
		PixelPainter.tint_circle(img, orb_x + (2 if is_card else 4), orb_y - 1, orb_r - 1, sky[0])
	_draw_clouds(img, w, gy - 12, Color(pal.orb.r, pal.orb.g, pal.orb.b, 0.58), Color(sky[2].r, sky[2].g, sky[2].b, 0.42), v, is_card)

	# 4. 双层远山与空气透视薄雾
	if group_key == "knight" and human:
		# 骑士卷远景富士山雪顶剪影
		_draw_fuji_peak(img, w, gy, pal.mtn_far, Color("f2f0e6"), v, is_card)
	else:
		_draw_mountain_ridge(img, w, gy, int(float(gy) * 0.28), int(float(gy) * 0.16), 1.15, float(v) * 1.1, pal.mtn_far, pal.mtn_far_rim, false)
	PixelPainter.tint_rect(img, 0, gy - 10, w, 10, Color(sky[3].r, sky[3].g, sky[3].b, 0.26))
	_draw_mountain_ridge(img, w, gy, int(float(gy) * 0.14), int(float(gy) * 0.10), 1.65, float(v) * 1.9 + 0.7, pal.mtn_mid, pal.mtn_mid_rim, group_key in ["Swamp", "knight", "ranger", "Town_Shrine", "Town_Inn", "Town"])
	PixelPainter.tint_rect(img, 0, gy - 4, w, 4, Color(sky[3].r, sky[3].g, sky[3].b, 0.24))

	# 4b. 中景空气透视退让（柔化中央人物身后的山脊对比度，使背景自然退后、人物立体浮出且零视觉负担）
	_apply_center_atmosphere(img, w, gy, sky[3], is_card)

	# 5. 透视地面层（顶沿受光、中景铺地、前景微压暗与细微石纹/板缝）
	_hline(img, 0, w - 1, gy, pal.ground_hi)
	_dither_grad(img, 0, gy + 1, w, h - gy - 1, [pal.ground_hi, pal.ground, pal.ground_lo])
	_draw_ground_detail(img, w, h, gy, group_key, human, pal, v, is_card)
	# 中央受光地面微提亮池（托出前景贴合足底的双层接地投影，不再写死固定宽度静态黑椭圆）
	_apply_stage_floor_pool(img, w, h, gy, is_card)

	# 6. 主题专属左右翼精细像素风物（严守中央留白区，绝不遮挡角色！）
	_draw_theme_props(img, w, h, gy, group_key, human, pal, v, db, is_card)

	# 7. 三阶纸本工艺叠色（初遇炭笔淡彩 / 传闻素宣 / 首领泥金霞纹）
	if tier == "sketch":
		_tint_toward_paper(img, Color("f3ecdb"), 0.50)
	elif tier == "upcoming":
		_tint_toward_paper(img, Color("ece4d2"), 0.40)
	elif tier == "boss":
		_draw_gold_kasumi(img, w, is_card)

	_draw_pixel_frame_recess(img, w, h)
	return img


static func _apply_center_atmosphere(img: Image, w: int, gy: int, haze_col: Color, is_card: bool) -> void:
	# 柔和的浮世绘中景薄雾退让：仅轻柔降低中央人物后方远山对比度，左右两翼景物保持清脆
	var cx := float(w) * 0.5
	var half_span := float(w) * (0.40 if is_card else 0.34)
	var max_blend := 0.24 if is_card else 0.28
	var y_start := int(float(gy) * 0.42)
	for py in range(y_start, gy):
		var vy := float(py - y_start) / float(maxi(1, gy - y_start))
		var v_weight := sin(vy * PI * 0.85)
		for px in range(w):
			var dx := absf(float(px) - cx) / half_span
			if dx >= 1.0:
				continue
			var h_weight := 1.0 - dx * dx
			var blend := max_blend * h_weight * v_weight
			if blend > 0.01:
				var dst := img.get_pixel(px, py)
				img.set_pixel(px, py, dst.lerp(haze_col, blend))


static func _apply_stage_floor_pool(img: Image, w: int, h: int, gy: int, is_card: bool) -> void:
	# 角色站立区域微暖受光地池（极克制 +6% 暖光，让前景角色与贴地阴影自然分离）
	var cx := float(w) * 0.5
	var cy := float(gy) + float(h - gy) * 0.48
	var rx := float(w) * (0.34 if is_card else 0.28)
	var ry := maxf(3.0, float(h - gy) * 0.42)
	var warm_light := Color("fff6e0")
	for py in range(gy + 1, h - 1):
		var dy := (float(py) - cy) / ry
		if absf(dy) >= 1.0:
			continue
		for px in range(w):
			var dx := (float(px) - cx) / rx
			var r2 := dx * dx + dy * dy
			if r2 >= 1.0:
				continue
			var w_pool := (1.0 - r2) * (0.07 if is_card else 0.09)
			var dst := img.get_pixel(px, py)
			img.set_pixel(px, py, dst.lerp(warm_light, w_pool))


static func _draw_fuji_peak(img: Image, w: int, gy: int, body_c: Color, snow_c: Color, v: int, is_card: bool) -> void:
	var cx := int(float(w) * (0.66 if v % 2 == 0 else 0.34))
	var peak_h := 24 if is_card else 38
	var half_base := 40 if is_card else 66
	var top_w := 4 if is_card else 6
	var shade_c := body_c.darkened(0.10)
	var snow_sh := snow_c.darkened(0.10)
	for dy in range(peak_h):
		var frac := float(dy) / float(peak_h)
		var curve := pow(frac, 1.32)
		var hw := int(lerpf(float(top_w), float(half_base), curve))
		var py := gy - peak_h + dy
		for dx in range(-hw, hw + 1):
			# 浮世绘三条自然锯齿雪溪（无生硬棋盘格三角）
			var u := float(dx) / float(maxi(1, hw))
			var snow_edge := 0.27 + 0.11 * cos(u * PI * 3.0) + 0.04 * sin(u * PI * 5.0)
			if frac < snow_edge:
				PixelPainter.tint_pixel(img, cx + dx, py, snow_sh if dx > hw / 3 else snow_c)
			else:
				PixelPainter.tint_pixel(img, cx + dx, py, shade_c if dx > hw / 4 else body_c)


static func _draw_ground_detail(img: Image, w: int, h: int, gy: int, group_key: String, human: bool, pal: Dictionary, v: int, is_card: bool) -> void:
	var gh := h - gy
	if gh < 6:
		return
	if group_key == "Swamp":
		# 浅泽水洼与倒影高光
		var water: Color = pal.get("water", Color("6b8c82"))
		var water_hi: Color = pal.get("water_hi", Color("a2bfb3"))
		var px0 := 8 if (v % 2 == 0) else w - (36 if is_card else 68)
		var pw := 30 if is_card else 58
		PixelPainter.tint_ellipse(img, px0 + pw / 2, gy + gh / 2 + 1, pw / 2, maxi(2, gh / 3), water)
		_hline(img, px0 + 6, px0 + pw - 8, gy + gh / 2, water_hi)
		# 浮萍
		PixelPainter.tint_rect(img, px0 + 8, gy + gh / 2 + 1, 4, 2, pal.foliage)
		PixelPainter.tint_rect(img, px0 + pw - 14, gy + gh / 2 - 1, 3, 1, pal.foliage_hi)
	elif group_key == "Inferno":
		# 熔岩裂隙微光
		var lava: Color = pal.accent
		var y_mid := gy + gh / 2
		for k in range(2 if is_card else 4):
			var lx := 10 + k * (w / (2 if is_card else 4)) + (v * 5) % 9
			_hline(img, lx, lx + 8, y_mid + (k % 2) * 3, Color(lava.r, lava.g, lava.b, 0.72))
			_hline(img, lx + 2, lx + 6, y_mid + (k % 2) * 3, Color("ffe28a", 0.78))
	elif group_key == "Town_Pet":
		# 缘侧杉木廊板缝
		var plank_line := Color(pal.wood_dk.r, pal.wood_dk.g, pal.wood_dk.b, 0.36)
		for row in range(1, 4):
			var ry := gy + row * maxi(3, gh / 4)
			if ry < h - 1:
				_hline(img, 0, w - 1, ry, plank_line)
	elif group_key in ["Undead", "Void", "mage", "rogue", "Town_Craft"]:
		# 古石板路接缝
		var seam := Color(0.18, 0.16, 0.20, 0.22)
		var mid_y := gy + gh / 2
		_hline(img, 0, w - 1, mid_y, seam)
		var pitch := 18 if is_card else 26
		for sx in range(pitch / 2, w, pitch):
			_vline(img, sx, gy + 1, mid_y, seam)
			_vline(img, sx + pitch / 2, mid_y, h - 1, seam)
	else:
		# 和风枯山水 / 庭院砂石细纹与踏石
		var rake := Color(0.28, 0.22, 0.16, 0.11)
		for ry in range(gy + 4, h - 2, 4):
			_hline(img, 4, w - 5, ry, rake)
	# 左右角落点缀小草簇或小石块
	for sx in [6, w - 10]:
		PixelPainter.tint_rect(img, sx, gy - 1, 3, 2, pal.foliage_dk)
		PixelPainter.tint_pixel(img, sx + 1, gy - 2, pal.foliage)


static func _draw_theme_props(img: Image, w: int, h: int, gy: int, group_key: String, human: bool, pal: Dictionary, v: int, db: int, is_card: bool) -> void:
	var flip := (v % 2 == 1)
	if group_key == "Swamp":
		# 左右幽竹林 + 苔石 + 苇草
		_draw_bamboo_cluster(img, 10 if not flip else w - 22, gy, 34 if is_card else 54, pal)
		if not is_card:
			_draw_bamboo_cluster(img, w - 24 if not flip else 12, gy, 42, pal)
			_draw_moss_boulder(img, 36 if not flip else w - 50, gy + 1, 14, 9, pal)
		_draw_reeds(img, w - 16 if not flip else 8, gy + 2, 12 if is_card else 18, pal)
	elif group_key == "Undead":
		# 残破石鸟居 / 古墓石塔 + 枯柳枝
		var tx := (w - 28 if is_card else w - 46) if not flip else (8 if is_card else 14)
		_draw_stone_lantern_or_tomb(img, tx, gy, pal, true, db, is_card)
		_draw_gnarled_tree(img, (8 if not flip else w - 16), gy, 28 if is_card else 44, pal, false)
	elif group_key == "Void":
		# 浮空黑曜符文石碑 + 紫晶簇
		var mx := (12 if not flip else w - 22)
		_draw_floating_monolith(img, mx, gy - (24 if is_card else 34), 9 if is_card else 13, 20 if is_card else 30, pal)
		if not is_card:
			_draw_floating_monolith(img, w - 28 if not flip else 16, gy - 26, 10, 22, pal)
		_draw_crystal_cluster(img, (w - 18 if not flip else 10), gy + 1, pal, is_card)
	elif group_key == "Inferno":
		# 玄武岩火山尖峰 + 焦黑残鸟居
		_draw_volcanic_spire(img, 8 if not flip else w - 24, gy, 16 if is_card else 26, 30 if is_card else 48, pal)
		if not is_card:
			_draw_torii(img, w - 48 if not flip else 12, gy, 34, 38, pal.wood_dk, pal.wood, pal.wood_hi, true)
	elif group_key == "Abyssal":
		_draw_coral_arch(img, 8 if not flip else w - 24, gy, pal, is_card)
		if not is_card:
			_draw_coral_arch(img, w - 28 if not flip else 10, gy, pal, true)
	elif group_key == "Clockwork":
		_draw_brass_gear(img, 18 if not flip else w - 18, gy - (22 if is_card else 30), 10 if is_card else 15, pal)
		if not is_card:
			_draw_brass_gear(img, w - 24 if not flip else 24, gy - 20, 11, pal)
	elif group_key == "knight" and human:
		# 城垣石基白壁瓦塀 + 松枝
		_draw_castle_wall(img, 0 if not flip else w - (30 if is_card else 62), gy, 30 if is_card else 62, 22 if is_card else 32, pal)
		_draw_pine_bough(img, w - 16 if not flip else 14, gy, 28 if is_card else 44, pal)
	elif group_key == "ranger" and human:
		# 枫林古道 + 远方木制物见橹
		_draw_blossom_tree(img, 10 if not flip else w - 22, gy, 30 if is_card else 48, pal)
		if not is_card:
			_draw_watchtower(img, w - 38 if not flip else 16, gy, pal)
	elif group_key == "mage" and human:
		# 古社朱栏 + 点灯石灯笼
		_draw_stone_lantern_or_tomb(img, 14 if not flip else w - 24, gy, pal, false, maxi(1, db), is_card)
		_draw_torii(img, w - (32 if is_card else 50) if not flip else 10, gy, 24 if is_card else 38, 28 if is_card else 42, pal.accent, pal.accent.lightened(0.14), INK, false)
	elif group_key == "rogue" and human:
		# 夜雾竹庭 + 暖灯障子远檐
		_draw_bamboo_cluster(img, 10 if not flip else w - 20, gy, 34 if is_card else 52, pal)
		_draw_shoji_eave(img, w - (28 if is_card else 52) if not flip else 0, gy, 28 if is_card else 52, 24 if is_card else 36, pal, true)
	elif group_key in ["Town_Inn", "Town"]:
		# 町家暖檐 + 靛蓝暖帘 + 樱枝
		_draw_shoji_eave(img, 0 if not flip else w - (30 if is_card else 54), gy, 30 if is_card else 54, 24 if is_card else 38, pal, db >= 1)
		_draw_blossom_tree(img, w - 14 if not flip else 14, gy, 30 if is_card else 46, pal)
	elif group_key == "Town_Craft":
		# 工匠格子窗木坊 + 暖炉光 + 堆木
		_draw_shoji_eave(img, 0 if not flip else w - (30 if is_card else 56), gy, 30 if is_card else 56, 26 if is_card else 40, pal, true)
		_draw_pine_bough(img, w - 14 if not flip else 14, gy, 26 if is_card else 42, pal)
	elif group_key == "Town_Shrine":
		# 朱色鸟居 + 石灯笼 + 红枫
		_draw_torii(img, 8 if not flip else w - (34 if is_card else 48), gy, 26 if is_card else 38, 28 if is_card else 42, pal.accent, pal.accent.lightened(0.15), INK, false)
		_draw_stone_lantern_or_tomb(img, w - 20 if not flip else 14, gy, pal, false, db, is_card)
	elif group_key == "Town_Pet":
		# 庭院中景留白竹篱 + 绯毛毡床几（附抹茶碗与三色团子盘）+ 曲干庭木，中央完全舒朗烘托小宠物
		if is_card:
			_draw_bamboo_fence(img, 0, gy, 30, 11, pal)
			_draw_bamboo_fence(img, w - 30, gy, 30, 11, pal)
		else:
			_draw_bamboo_fence(img, 0, gy, 62, 15, pal)
			_draw_bamboo_fence(img, w - 62, gy, 62, 15, pal)
		_draw_blossom_tree(img, w - 18 if not flip else 18, gy - 2, 28 if is_card else 44, pal)
		if not is_card:
			# 绯毛毡床几（茶亭红毡长凳）+ 抹茶茶碗与茶点小碟
			var bx := 12 if not flip else w - 50
			PixelPainter.tint_rect(img, bx + 4, gy + 5, 3, 9, pal.wood_dk)
			PixelPainter.tint_rect(img, bx + 31, gy + 5, 3, 9, pal.wood_dk)
			_hline(img, bx + 4, bx + 33, gy + 11, pal.wood)
			PixelPainter.tint_rect(img, bx, gy + 1, 38, 6, pal.accent)
			_hline(img, bx, bx + 37, gy + 1, (pal.accent as Color).lightened(0.20))
			_hline(img, bx, bx + 37, gy + 6, (pal.accent as Color).darkened(0.24))
			# 茶碗与红白绿小团子
			PixelPainter.tint_rect(img, bx + 8, gy - 2, 5, 3, Color("e6e1d3"))
			_hline(img, bx + 9, bx + 11, gy - 2, Color("6c8c58"))
			PixelPainter.tint_rect(img, bx + 19, gy - 1, 9, 2, Color("5a4434"))
			PixelPainter.tint_pixel(img, bx + 21, gy - 2, Color("f0b4be"))
			PixelPainter.tint_pixel(img, bx + 23, gy - 2, Color("f5eedc"))
			PixelPainter.tint_pixel(img, bx + 25, gy - 2, Color("86ab68"))
			# 暖阳洒落缘侧的斜光斑
			PixelPainter.tint_rect(img, w / 2 - 22, gy + 3, 44, 4, Color("fff3d4", 0.16))


# ── 精细 16-bit 像素建筑与自然风物绘制器 ──

static func _draw_bamboo_cluster(img: Image, x0: int, gy: int, height: int, pal: Dictionary) -> void:
	# 有机微斜错落幽竹丛 + 顶部层叠摇曳竹叶冠（告别生硬笔直梯子）
	var offsets := [0, 6, 13]
	var leans := [-1, 0, 1]
	for k in range(3):
		var bx := x0 + int(offsets[k])
		var bh := height - (k % 2) * 9 - (2 if k == 2 else 0)
		var lean := int(leans[k])
		var col: Color = pal.foliage if k == 1 else pal.foliage_dk
		var hi: Color = pal.foliage_hi
		for dy in range(bh + 1):
			var py := gy - dy
			var sx := bx + int(float(dy) / 22.0) * lean
			PixelPainter.tint_pixel(img, sx, py, col)
			PixelPainter.tint_pixel(img, sx + 1, py, hi if (k == 1 and dy % 9 != 0) else col)
			if dy > 4 and dy % 9 == 0:
				PixelPainter.tint_pixel(img, sx, py, hi)
				PixelPainter.tint_pixel(img, sx + 1, py, pal.foliage_dk)
		# 顶部自然舒展的竹叶小簇
		var top_x := bx + int(float(bh) / 22.0) * lean
		var top_y := gy - bh
		PixelPainter.tint_ellipse(img, top_x - 3, top_y + 3, 5, 2, pal.foliage_dk)
		PixelPainter.tint_ellipse(img, top_x + 4, top_y + 5, 6, 2, pal.foliage)
		_hline(img, top_x - 6, top_x + 1, top_y + 2, hi)
		_hline(img, top_x + 2, top_x + 8, top_y + 4, hi)
		PixelPainter.tint_ellipse(img, top_x - 2, top_y + 11, 5, 2, pal.foliage)
		PixelPainter.tint_pixel(img, top_x - 7, top_y + 12, pal.foliage_dk)
		PixelPainter.tint_pixel(img, top_x + 9, top_y + 6, pal.foliage_dk)


static func _draw_moss_boulder(img: Image, x0: int, gy: int, bw: int, bh: int, pal: Dictionary) -> void:
	# 接地苔石群（底座嵌地 + 侧面石理 + 顶部厚青苔）
	PixelPainter.tint_ellipse(img, x0 + bw / 2, gy - bh / 2 + 2, bw / 2 + 1, bh / 2, Color("484d48"))
	PixelPainter.tint_ellipse(img, x0 + bw / 2 - 1, gy - bh / 2 + 1, bw / 2 - 1, bh / 2 - 1, Color("6c736b"))
	PixelPainter.tint_rect(img, x0 + 1, gy + 1, bw - 1, 2, Color(0.14, 0.14, 0.12, 0.25))
	PixelPainter.tint_ellipse(img, x0 + bw / 2 - 1, gy - bh + 3, bw / 2 - 2, 2, pal.foliage)
	_hline(img, x0 + 3, x0 + bw - 5, gy - bh + 2, pal.foliage_hi)
	# 旁侧小伴石
	PixelPainter.tint_ellipse(img, x0 + bw + 2, gy, 3, 2, Color("5a6159"))
	PixelPainter.tint_pixel(img, x0 + bw + 1, gy - 1, pal.foliage)


static func _draw_reeds(img: Image, x0: int, gy: int, height: int, pal: Dictionary) -> void:
	for k in range(4):
		var rx := x0 + k * 3
		var rh := height - (k % 2) * 3
		_vline(img, rx, gy - rh, gy, pal.foliage_dk)
		PixelPainter.tint_rect(img, rx - 1, gy - rh, 2, 3, pal.wood)


static func _draw_stone_lantern_or_tomb(img: Image, cx: int, gy: int, pal: Dictionary, is_tomb: bool, db: int, is_card: bool) -> void:
	var stone_dk := Color("4f5357")
	var stone_mid := Color("767b80")
	var stone_hi := Color("9fa4a8")
	if is_tomb:
		# 风化石塔/古碑
		PixelPainter.tint_rect(img, cx - 6, gy - 3, 12, 4, stone_dk)
		PixelPainter.tint_rect(img, cx - 5, gy - 4, 10, 2, stone_mid)
		var th := 16 if is_card else 22
		PixelPainter.tint_rect(img, cx - 4, gy - 4 - th, 8, th, stone_mid)
		_vline(img, cx - 4, gy - 4 - th, gy - 4, stone_hi)
		_vline(img, cx + 3, gy - 4 - th, gy - 4, stone_dk)
		PixelPainter.tint_rect(img, cx - 3, gy - 6 - th, 6, 2, stone_hi)
		# 苔藓点缀
		PixelPainter.tint_rect(img, cx - 4, gy - 6, 4, 2, pal.foliage)
	else:
		# 经典和风石灯笼（带暖灯芯）
		var h_col := 12 if is_card else 17
		PixelPainter.tint_rect(img, cx - 5, gy - 2, 10, 3, stone_dk)
		PixelPainter.tint_rect(img, cx - 2, gy - 2 - h_col, 4, h_col, stone_mid)
		_vline(img, cx - 2, gy - 2 - h_col, gy - 2, stone_hi)
		var box_y := gy - 2 - h_col - 6
		PixelPainter.tint_rect(img, cx - 4, box_y, 8, 6, stone_dk)
		var glow := Color("ffde85") if db >= 1 else Color("f5d284")
		PixelPainter.tint_rect(img, cx - 2, box_y + 1, 4, 4, glow)
		if db >= 1:
			PixelPainter.tint_circle(img, cx, box_y + 3, 7, Color(glow.r, glow.g, glow.b, 0.22))
		# 笠顶
		PixelPainter.tint_rect(img, cx - 7, box_y - 2, 14, 2, stone_mid)
		PixelPainter.tint_rect(img, cx - 5, box_y - 4, 10, 2, stone_hi)
		PixelPainter.tint_rect(img, cx - 2, box_y - 6, 4, 2, stone_hi)


static func _draw_gnarled_tree(img: Image, x0: int, gy: int, height: int, pal: Dictionary, leafy: bool) -> void:
	PixelPainter.tint_rect(img, x0, gy - height, 4, height + 1, pal.wood_dk)
	_vline(img, x0 + 1, gy - height, gy, pal.wood)
	_hline(img, x0 + 3, x0 + 14, gy - height + 4, pal.wood_dk)
	_hline(img, x0 - 6, x0, gy - height + 10, pal.wood_dk)
	if not leafy:
		for dx in [6, 10, 13]:
			_vline(img, x0 + dx, gy - height + 5, gy - height + 14, pal.foliage_dk)


static func _draw_floating_monolith(img: Image, x0: int, y0: int, mw: int, mh: int, pal: Dictionary) -> void:
	PixelPainter.tint_rect(img, x0, y0, mw, mh, pal.wood_dk)
	PixelPainter.tint_rect(img, x0 + 1, y0 + 1, mw - 2, mh - 2, pal.wood)
	_vline(img, x0 + 1, y0 + 1, y0 + mh - 2, pal.wood_hi)
	# 发光虚空符文
	var cx := x0 + mw / 2
	PixelPainter.tint_rect(img, cx - 1, y0 + 5, 2, 2, pal.accent)
	_vline(img, cx, y0 + 9, y0 + mh - 6, pal.accent)
	PixelPainter.tint_pixel(img, cx, y0 + 5, Color("f5ebff"))


static func _draw_crystal_cluster(img: Image, cx: int, gy: int, pal: Dictionary, is_card: bool) -> void:
	var ch := 10 if is_card else 15
	PixelPainter.tint_rect(img, cx - 2, gy - ch, 4, ch, pal.accent)
	_vline(img, cx - 2, gy - ch + 1, gy, Color("efe3ff"))
	PixelPainter.tint_rect(img, cx + 3, gy - ch + 4, 3, ch - 4, pal.foliage)
	PixelPainter.tint_rect(img, cx - 6, gy - ch + 5, 3, ch - 5, pal.foliage_hi)


static func _draw_volcanic_spire(img: Image, x0: int, gy: int, sw: int, sh: int, pal: Dictionary) -> void:
	for dy in range(sh):
		var frac := float(dy) / float(maxi(1, sh))
		var cur_w := maxi(2, int(lerpf(2.0, float(sw), frac)))
		var py := gy - sh + dy
		PixelPainter.tint_rect(img, x0, py, cur_w, 1, pal.wood_dk)
		if cur_w > 3:
			PixelPainter.tint_pixel(img, x0 + 1, py, pal.wood_hi)


static func _draw_torii(img: Image, x0: int, gy: int, tw: int, th: int, col: Color, hi: Color, top_c: Color, ruined: bool) -> void:
	var p1 := x0 + 5
	var p2 := x0 + tw - 8
	var top_y := gy - th
	# 双柱与石础
	PixelPainter.tint_rect(img, p1, top_y + 4, 3, th - 3, col)
	_vline(img, p1, top_y + 4, gy, hi)
	PixelPainter.tint_rect(img, p1 - 1, gy - 3, 5, 4, INK)
	var right_h := (th - 10) if ruined else (th - 3)
	PixelPainter.tint_rect(img, p2, gy - right_h, 3, right_h + 1, col)
	PixelPainter.tint_rect(img, p2 - 1, gy - 3, 5, 4, INK)
	# 贯木与笠木
	if not ruined:
		PixelPainter.tint_rect(img, x0 + 2, top_y + 8, tw - 4, 3, col)
		PixelPainter.tint_rect(img, x0, top_y + 2, tw, 3, col)
		_hline(img, x0 - 1, x0 + tw, top_y + 1, top_c)
		PixelPainter.tint_pixel(img, x0 - 1, top_y, top_c)
		PixelPainter.tint_pixel(img, x0 + tw, top_y, top_c)
		# 中央匾额
		PixelPainter.tint_rect(img, x0 + tw / 2 - 2, top_y + 4, 4, 5, INK)
	else:
		PixelPainter.tint_rect(img, x0 + 2, top_y + 8, tw * 2 / 3, 3, col)
		PixelPainter.tint_rect(img, x0, top_y + 3, tw * 2 / 3 + 2, 3, top_c)


static func _draw_castle_wall(img: Image, x0: int, gy: int, cw: int, ch: int, pal: Dictionary) -> void:
	var top_y := gy - ch
	# 飞檐黑瓦顶（微翘檐角 + 筒瓦明暗纹理）
	PixelPainter.tint_rect(img, x0 - 1, top_y + 1, cw + 3, 5, Color("2e3136"))
	_hline(img, x0 - 2, x0 + cw + 2, top_y, Color("565b63"))
	PixelPainter.tint_pixel(img, x0 + cw + 2, top_y - 1, Color("6b7078"))
	_hline(img, x0 - 1, x0 + cw + 1, top_y + 5, Color("1c1e22"))
	for tx in range(x0 + 2, x0 + cw + 1, 4):
		_vline(img, tx, top_y + 1, top_y + 4, Color("444950"))
	# 漆喰白壁（含檐下投影与窄箭窗）
	var wall_h := ch / 2
	PixelPainter.tint_rect(img, x0, top_y + 6, cw, wall_h, Color("efe7d6"))
	PixelPainter.tint_rect(img, x0, top_y + 6, cw, 2, Color("cfc4ae"))
	if cw >= 28:
		PixelPainter.tint_rect(img, x0 + cw / 2 - 2, top_y + 10, 4, 5, Color("3c3936"))
		_vline(img, x0 + cw / 2, top_y + 10, top_y + 14, Color("736a5e"))
	# 乱积石垣基座
	var base_y := top_y + 6 + wall_h
	PixelPainter.tint_rect(img, x0, base_y, cw, gy - base_y + 1, Color("847f75"))
	_hline(img, x0, x0 + cw - 1, base_y, Color("a19b90"))
	for sy in range(base_y + 3, gy, 4):
		_hline(img, x0, x0 + cw - 1, sy, Color("57544d"))
		for sx in range(x0 + ((sy / 4) % 2) * 5, x0 + cw, 9):
			_vline(img, sx, sy, mini(gy, sy + 4), Color("57544d"))
			PixelPainter.tint_pixel(img, sx + 1, sy + 1, Color("999489"))


static func _draw_pine_bough(img: Image, cx: int, gy: int, height: int, pal: Dictionary) -> void:
	# 曲干古松（微弯树干 + 错落三层云团松针，告别对称圣诞树）
	for dy in range(height - 9):
		var py := gy - dy
		var bend := int(roundf(sin(float(dy) / float(maxi(1, height)) * PI) * 2.5))
		PixelPainter.tint_rect(img, cx - 2 + bend, py, 4, 1, pal.wood_dk)
		PixelPainter.tint_pixel(img, cx - 1 + bend, py, pal.wood)
	# 左伸枝与主冠三层错落松云
	var puffs := [
		Vector4i(cx - 7, gy - height + 16, 10, 4),
		Vector4i(cx + 6, gy - height + 12, 11, 4),
		Vector4i(cx - 1, gy - height + 5, 11, 5),
	]
	for p: Vector4i in puffs:
		PixelPainter.tint_ellipse(img, p.x, p.y + 2, p.z, p.w, pal.foliage_dk)
		PixelPainter.tint_ellipse(img, p.x, p.y, p.z - 1, p.w - 1, pal.foliage)
		PixelPainter.tint_ellipse(img, p.x - 1, p.y - 1, p.z - 4, maxi(1, p.w - 2), pal.foliage_hi)


static func _draw_blossom_tree(img: Image, cx: int, gy: int, height: int, pal: Dictionary) -> void:
	# 曲干繁花/红枫树（多簇有机云团冠 + 落英点缀，彻底告别棒棒糖圆球）
	for dy in range(height - 10):
		var py := gy - dy
		var bend := int(roundf(sin(float(dy) / float(maxi(1, height)) * 2.4) * 2.0))
		PixelPainter.tint_rect(img, cx - 2 + bend, py, 4, 1, pal.wood_dk)
		PixelPainter.tint_pixel(img, cx - 1 + bend, py, pal.wood)
	# 分叉枝桠
	_hline(img, cx - 6, cx + 1, gy - height + 15, pal.wood_dk)
	_hline(img, cx + 1, cx + 7, gy - height + 13, pal.wood_dk)
	# 五簇错落有机花叶云
	var clusters := [
		Vector3i(cx - 8, gy - height + 13, 7),
		Vector3i(cx + 7, gy - height + 12, 7),
		Vector3i(cx - 3, gy - height + 7, 8),
		Vector3i(cx + 4, gy - height + 6, 7),
		Vector3i(cx, gy - height + 3, 6),
	]
	for cl: Vector3i in clusters:
		PixelPainter.tint_ellipse(img, cl.x, cl.y + 2, cl.z + 1, cl.z - 2, pal.foliage_dk)
	for cl: Vector3i in clusters:
		PixelPainter.tint_ellipse(img, cl.x, cl.y, cl.z, cl.z - 2, pal.foliage)
	for cl: Vector3i in clusters:
		PixelPainter.tint_ellipse(img, cl.x - 1, cl.y - 2, maxi(2, cl.z - 3), maxi(2, cl.z - 4), pal.foliage_hi)
	# 地面零星落花/落叶
	PixelPainter.tint_pixel(img, cx - 9, gy + 2, pal.foliage_hi)
	PixelPainter.tint_pixel(img, cx + 6, gy + 3, pal.foliage)
	PixelPainter.tint_pixel(img, cx - 3, gy + 4, pal.foliage_hi)


static func _draw_watchtower(img: Image, x0: int, gy: int, pal: Dictionary) -> void:
	PixelPainter.tint_rect(img, x0 + 2, gy - 32, 2, 33, pal.wood_dk)
	PixelPainter.tint_rect(img, x0 + 14, gy - 32, 2, 33, pal.wood_dk)
	_hline(img, x0 + 2, x0 + 15, gy - 16, pal.wood)
	PixelPainter.tint_rect(img, x0, gy - 34, 18, 4, pal.wood)
	PixelPainter.tint_rect(img, x0 - 2, gy - 44, 22, 4, Color("323538"))
	PixelPainter.tint_rect(img, x0 + 2, gy - 46, 14, 2, Color("4d5257"))


static func _draw_shoji_eave(img: Image, x0: int, gy: int, ew: int, eh: int, pal: Dictionary, warm_glow: bool) -> void:
	var top_y := gy - eh
	# 瓦顶屋檐
	PixelPainter.tint_rect(img, x0, top_y, ew, 6, Color("302c2a"))
	_hline(img, x0, x0 + ew - 1, top_y + 1, Color("57504b"))
	# 杉木横梁与柱
	PixelPainter.tint_rect(img, x0, top_y + 6, ew, 3, pal.wood_dk)
	PixelPainter.tint_rect(img, x0 + 2, top_y + 9, ew - 4, eh - 8, pal.wood)
	# 障子格窗 / 格子窗
	var win_col := Color("f7d688") if warm_glow else Color("efe7d5")
	PixelPainter.tint_rect(img, x0 + 5, top_y + 11, ew - 10, eh - 14, win_col)
	for gx in range(x0 + 9, x0 + ew - 5, 5):
		_vline(img, gx, top_y + 11, gy - 3, pal.wood_dk)
	for gy_l in range(top_y + 15, gy - 3, 5):
		_hline(img, x0 + 5, x0 + ew - 6, gy_l, pal.wood_dk)
	# 靛蓝暖帘（町家屋檐）
	if ew >= 26:
		var noren_w := mini(18, ew - 10)
		var nx := x0 + 5
		PixelPainter.tint_rect(img, nx, top_y + 9, noren_w, 7, Color("344963"))
		_vline(img, nx + noren_w / 2, top_y + 11, top_y + 15, win_col)
		PixelPainter.tint_pixel(img, nx + 4, top_y + 12, Color("f0e8d5"))
		PixelPainter.tint_pixel(img, nx + noren_w - 5, top_y + 12, Color("f0e8d5"))


static func _draw_bamboo_fence(img: Image, x0: int, gy: int, fw: int, fh: int, pal: Dictionary) -> void:
	var top_y := gy - fh
	_hline(img, x0, x0 + fw - 1, top_y + 2, pal.wood)
	_hline(img, x0, x0 + fw - 1, gy - 3, pal.wood)
	for bx in range(x0 + 3, x0 + fw, 6):
		PixelPainter.tint_rect(img, bx, top_y, 2, fh, pal.wood_hi)
		_vline(img, bx + 1, top_y, gy, pal.wood)


static func _draw_coral_arch(img: Image, x0: int, gy: int, pal: Dictionary, is_card: bool) -> void:
	var h := 20 if is_card else 28
	PixelPainter.tint_rect(img, x0, gy - h, 4, h + 1, pal.foliage_dk)
	PixelPainter.tint_rect(img, x0 + 4, gy - h + 3, 7, 3, pal.foliage)
	PixelPainter.tint_rect(img, x0 + 10, gy - h + 6, 3, h - 5, pal.foliage_dk)
	PixelPainter.tint_pixel(img, x0 + 2, gy - h - 1, pal.accent)


static func _draw_brass_gear(img: Image, cx: int, cy: int, r: int, pal: Dictionary) -> void:
	PixelPainter.tint_circle(img, cx, cy, r, pal.wood)
	PixelPainter.tint_circle(img, cx, cy, r - 2, pal.accent)
	PixelPainter.tint_circle(img, cx, cy, maxi(2, r / 3), pal.wood_dk)
	for k in range(8):
		var ang := TAU * float(k) / 8.0
		var tx := cx + int(roundf(cos(ang) * float(r + 1)))
		var ty := cy + int(roundf(sin(ang) * float(r + 1)))
		PixelPainter.tint_rect(img, tx - 1, ty - 1, 2, 2, pal.accent)


static func _draw_gold_kasumi(img: Image, w: int, is_card: bool) -> void:
	var g1 := Color("d6ad5a", 0.42)
	var g2 := Color("fae6a8", 0.48)
	var cw := int(float(w) * (0.28 if is_card else 0.22))
	PixelPainter.tint_rect(img, 5, 6, cw, 3, g1)
	PixelPainter.tint_rect(img, 8, 5, cw - 6, 1, g2)
	PixelPainter.tint_rect(img, w - cw - 5, 10, cw, 3, g1)
	PixelPainter.tint_rect(img, w - cw - 2, 9, cw - 6, 1, g2)


static func _tint_toward_paper(img: Image, paper: Color, amount: float) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for y in range(ih):
		for x in range(iw):
			var c := img.get_pixel(x, y)
			var luma := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var muted := Color(lerpf(c.r, luma, 0.35), lerpf(c.g, luma, 0.35), lerpf(c.b, luma, 0.35), 1.0)
			img.set_pixel(x, y, muted.lerp(paper, amount))


static func _draw_pixel_frame_recess(img: Image, w: int, h: int) -> void:
	PixelPainter.tint_rect(img, 0, 0, w, 2, Color(0.14, 0.10, 0.06, 0.16))
	PixelPainter.tint_rect(img, 0, 0, 1, h, Color(0.14, 0.10, 0.06, 0.08))
	PixelPainter.tint_rect(img, 0, h - 1, w, 1, Color(1.0, 0.98, 0.92, 0.42))
