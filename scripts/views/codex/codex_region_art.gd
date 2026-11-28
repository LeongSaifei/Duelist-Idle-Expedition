extends Control
## 「地志卷」十大远征地域名所图会 · 16-bit 浮世绘像素风景画引擎（Codex 6.0）
## 10 幅一域一景原生整数像素木版画（左页 120×52 横幅贴画 / 右页 224×112 2× NEAREST 阔幅画窗），
## 支持三阶工艺（未至古籍水墨舆图拓影 / 已抵淡彩名所初稿 / 踏破全彩泥金霞纹）与地域活态微粒。

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const InteriorStage = preload("res://scripts/views/shared/interior_stage_base.gd")
const PixelPainter = preload("res://scripts/views/shared/pixel_painter.gd")
const STAGE_W := 224
const STAGE_H := 112
const CARD_W := 120
const CARD_H := 52

const REGION_LORE := [
	{"note": "青竹古杉掩映林间木桥，溪声终日不绝，林深处常有孢雾浮起。", "quote": "风过林梢，十里皆闻松竹私语。"},
	{"note": "赭黄台地绵延如阶，秋芒摇曳于赤土古道，商旅常在碑石下歇脚。", "quote": "夕照洒满琥珀坡，石像影长过百步。"},
	{"note": "暮紫天光下断壁残柱林立，虚空符文在古坛石缝间隐隐浮沉。", "quote": "残碑无字，星坠之夜方见旧痕。"},
	{"note": "浅碧芦泽水雾弥漫，半沉朱鸟居立于浅滩，夜来常现点点泽萤。", "quote": "踏苇而行，水下九影随波游弋。"},
	{"note": "幽暗岩穹下荧光毒菌丛生，洞泉映照碧蓝伞盖，空气湿冷微甜。", "quote": "不持火把亦明，皆是巨菌幽光。"},
	{"note": "深邃地隙中万千苍晶拔地而起，星光沿棱面折射，清鸣如磬。", "quote": "一敲晶柱，余音绕谷三息不散。"},
	{"note": "白桦寒松尽覆冰凌，石灯笼孤明于雪径，林间静得只闻落霜。", "quote": "枯枝凝霜处，常有旧魂借灯而行。"},
	{"note": "素雪连峰直入寒云，古石雪关横扼隘口，朔风卷旗猎猎作响。", "quote": "过此石关，山后唯有无尽素白。"},
	{"note": "玄黑柱状岩壁劈开大地，熔岩金河奔涌谷底，热浪挟火星扶摇。", "quote": "脚下玄岩炙手，谷底日夜如昼。"},
	{"note": "残破黑瓦古垒俯瞰灰原，余烬随晚风飘落，远望犹见昔日雄关。", "quote": "垒石虽焚，战旗灰影犹指前路。"},
]

const REGION_PARTICLES := [
	{"color": Color("9cc985", 0.65), "dir": Vector2(8.0, 5.0), "count": 9},   # 0 风语林地：飞叶
	{"color": Color("e6bd70", 0.55), "dir": Vector2(14.0, -2.0), "count": 9}, # 1 琥珀荒原：金尘
	{"color": Color("c7b4f5", 0.68), "dir": Vector2(2.0, -7.0), "count": 10}, # 2 暮色遗迹：星尘
	{"color": Color("d9f28d", 0.72), "dir": Vector2(4.0, -4.0), "count": 10}, # 3 苍苇泽地：泽萤
	{"color": Color("7fe3d0", 0.65), "dir": Vector2(2.0, -8.0), "count": 11}, # 4 幽菌岩窟：孢光
	{"color": Color("a6e0ff", 0.72), "dir": Vector2(1.0, -5.0), "count": 10}, # 5 苍晶深窟：晶芒
	{"color": Color("e6f4fa", 0.68), "dir": Vector2(-5.0, 10.0), "count": 11},# 6 霜枝寒林：细雪
	{"color": Color("f5fbff", 0.78), "dir": Vector2(-12.0, 14.0), "count": 13},# 7 寂雪群岭：飞雪
	{"color": Color("ff9e4a", 0.78), "dir": Vector2(3.0, -14.0), "count": 12},# 8 玄岩裂谷：火星
	{"color": Color("f28b5a", 0.70), "dir": Vector2(10.0, -9.0), "count": 12},# 9 灰烬古垒：余烬
]

static var _stage_cache: Dictionary = {}
static var _card_cache: Dictionary = {}


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_caches)


static func clear_caches() -> void:
	_stage_cache.clear()
	_card_cache.clear()

var region_index := 0
var tier := "unvisited"
var daylight := Vector3.ZERO
var motion_enabled := true
var _elapsed := 0.0
var _pulse := 0.0
var _tex: ImageTexture


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func configure(idx: int, state_tier: String) -> void:
	region_index = clampi(idx, 0, 9)
	tier = state_tier
	_rebuild_texture()
	_sync_process()
	queue_redraw()


func set_daylight(value: Vector3) -> void:
	var prev_bucket := InteriorStage.day_bucket(daylight, 0.45, 0.35)
	daylight = value
	if InteriorStage.day_bucket(daylight, 0.45, 0.35) != prev_bucket:
		_rebuild_texture()
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_process()
	queue_redraw()


func pulse_breeze() -> void:
	_pulse = 1.0
	_sync_process()
	queue_redraw()


func _rebuild_texture() -> void:
	_tex = stage_texture(region_index, tier, InteriorStage.day_bucket(daylight, 0.45, 0.35))


func _sync_process() -> void:
	var active := motion_enabled and tier != "unvisited"
	MotionGuard.sync(self, active or _pulse > 0.01)


func _ready() -> void:
	MotionGuard.bind(self, _sync_process)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	_elapsed += dt
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - dt * 2.1)
	if not motion_enabled and _pulse <= 0.01:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	if _tex != null:
		draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
	if tier != "unvisited":
		var pspec: Dictionary = REGION_PARTICLES[region_index]
		var col: Color = pspec.color
		if tier == "visited":
			col.a *= 0.55
		var dir: Vector2 = pspec.dir
		var cnt: int = int(pspec.count)
		for i in cnt:
			var fi := float(i)
			var u0 := fposmod(0.09 + fi * 0.618 + _elapsed * dir.x * 0.0022, 1.0)
			var v0 := fposmod(0.14 + fi * 0.371 + _elapsed * dir.y * 0.0028, 0.86)
			var sway := sin(_elapsed * 1.4 + fi * 2.1) * 4.0
			var px := floorf((u0 * size.x + sway) * 0.5) * 2.0
			var py := floorf(v0 * size.y * 0.5) * 2.0
			var tw := 0.55 + 0.45 * sin(_elapsed * 2.4 + fi * 1.9)
			draw_rect(Rect2(px, py, 2.0, 2.0), Color(col.r, col.g, col.b, col.a * tw))
	if _pulse > 0.01:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.96, 0.84, _pulse * 0.10))


static func stage_texture(idx: int, state_tier: String, day_bucket := 0) -> ImageTexture:
	var r := clampi(idx, 0, 9)
	var key := "rst|%d|%s|%d" % [r, state_tier, day_bucket]
	if _stage_cache.has(key):
		return _stage_cache[key]
	var img := _render_landscape(STAGE_W, STAGE_H, r, state_tier, day_bucket, false)
	var tex := ImageTexture.create_from_image(img)
	_stage_cache[key] = tex
	return tex


static func card_texture(idx: int, state_tier: String) -> ImageTexture:
	var r := clampi(idx, 0, 9)
	var key := "rcd|%d|%s" % [r, state_tier]
	if _card_cache.has(key):
		return _card_cache[key]
	var img := _render_landscape(CARD_W, CARD_H, r, state_tier, 0, true)
	var tex := ImageTexture.create_from_image(img)
	_card_cache[key] = tex
	return tex


# ── 低级整数像素原语（平滑色带 + 零噪点） ──

static func _hline(img: Image, x0: int, x1: int, y: int, col: Color) -> void:
	PixelPainter.tint_rect(img, mini(x0, x1), y, absi(x1 - x0) + 1, 1, col)


static func _vline(img: Image, x: int, y0: int, y1: int, col: Color) -> void:
	PixelPainter.tint_rect(img, x, mini(y0, y1), 1, absi(y1 - y0) + 1, col)


static func _bokashi(img: Image, x0: int, y0: int, w: int, h: int, stops: Array) -> void:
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
		var c0 := _sample(stops, float(bi) / float(bands) * float(n - 1))
		var c1 := _sample(stops, float(bi + 1) / float(bands) * float(n - 1))
		if frac < 0.84:
			PixelPainter.tint_rect(img, x0, py, w, 1, c0)
		else:
			var even := (py & 1) == 0
			PixelPainter.alternating_row(img, x0, py, w, c1 if even else c0, c0 if even else c1)


static func _sample(stops: Array, t: float) -> Color:
	var n := stops.size()
	var idx := clampi(int(floorf(t)), 0, n - 2)
	var a: Color = stops[idx]
	var b: Color = stops[idx + 1]
	return a.lerp(b, clampf(t - float(idx), 0.0, 1.0))


static func _ridge(img: Image, w: int, gy: int, base_h: int, amp: int, freq: float, phase: float, col: Color, rim: Color) -> void:
	for x in range(w):
		var u := float(x) / float(maxi(1, w))
		var h1 := sin(u * TAU * freq + phase) * float(amp) * 0.65
		var h2 := cos(u * TAU * (freq * 2.2) + phase * 1.4) * float(amp) * 0.35
		var top_y := clampi(gy - base_h - int(roundf(h1 + h2)), 6, gy)
		if top_y < gy:
			_vline(img, x, top_y, gy, col)
			PixelPainter.tint_pixel(img, x, top_y, rim)


static func _pal_for(r: int, db: int) -> Dictionary:
	var p: Dictionary = {}
	match r:
		0: # 风语林地
			p = {"sky": [Color("6b948a"), Color("8fb5a6"), Color("bdd4bf"), Color("e3ebd4")], "orb": Color("fff5d1"),
				"far": Color("5f857b"), "mid": Color("3f6957"), "g_hi": Color("82a375"), "g_lo": Color("536e4b"),
				"acc": Color("478791"), "wood": Color("694c36"), "leaf": Color("3b6e49"), "leaf_hi": Color("7ab06f")}
		1: # 琥珀荒原
			p = {"sky": [Color("7a8ba1"), Color("b59b7d"), Color("dfb785"), Color("f5dab0")], "orb": Color("fff1c2"),
				"far": Color("967a5f"), "mid": Color("78583e"), "g_hi": Color("cfa265"), "g_lo": Color("94683b"),
				"acc": Color("e0b25a"), "wood": Color("5e422e"), "leaf": Color("b87b35"), "leaf_hi": Color("e8b861")}
		2: # 暮色遗迹
			p = {"sky": [Color("373054"), Color("574978"), Color("876b99"), Color("bfa0b8")], "orb": Color("f0e2ff"),
				"far": Color("4a3d66"), "mid": Color("332a4a"), "g_hi": Color("6b627d"), "g_lo": Color("453f54"),
				"acc": Color("b896f2"), "wood": Color("524d5e"), "leaf": Color("75698c"), "leaf_hi": Color("a696c4")}
		3: # 苍苇泽地
			p = {"sky": [Color("697d78"), Color("8a9e95"), Color("b5c4b8"), Color("dce3d5")], "orb": Color("f7f2d7"),
				"far": Color("596e67"), "mid": Color("42574f"), "g_hi": Color("6b8272"), "g_lo": Color("4a5e53"),
				"acc": Color("9e4232"), "wood": Color("544335"), "leaf": Color("547056"), "leaf_hi": Color("8aa682")}
		4: # 幽菌岩窟
			p = {"sky": [Color("263038"), Color("34444d"), Color("475d66"), Color("5f7a80")], "orb": Color("7ef0dc"),
				"far": Color("2a363d"), "mid": Color("1f2a30"), "g_hi": Color("4b5e5c"), "g_lo": Color("313d3d"),
				"acc": Color("4fd1c5"), "wood": Color("6e5a46"), "leaf": Color("3ca69b"), "leaf_hi": Color("8cf2e1")}
		5: # 苍晶深窟
			p = {"sky": [Color("202c42"), Color("2e4161"), Color("466087"), Color("6987ad")], "orb": Color("c7ebff"),
				"far": Color("273752"), "mid": Color("1d2940"), "g_hi": Color("4f6482"), "g_lo": Color("32425c"),
				"acc": Color("78c8ff"), "wood": Color("3c4c69"), "leaf": Color("5796d6"), "leaf_hi": Color("bce6ff")}
		6: # 霜枝寒林
			p = {"sky": [Color("576d7d"), Color("7a93a3"), Color("acc2cf"), Color("dce8ed")], "orb": Color("f5fbff"),
				"far": Color("657c8a"), "mid": Color("4a5e6b"), "g_hi": Color("c2d4de"), "g_lo": Color("8da3b0"),
				"acc": Color("f5c878"), "wood": Color("524a46"), "leaf": Color("68858c"), "leaf_hi": Color("e8f4f8")}
		7: # 寂雪群岭
			p = {"sky": [Color("4b6482"), Color("708ca8"), Color("a4bcd1"), Color("dde9f2")], "orb": Color("fff9e8"),
				"far": Color("6e859c"), "mid": Color("51687d"), "g_hi": Color("dfe8f0"), "g_lo": Color("a6b8c9"),
				"acc": Color("a83f2e"), "wood": Color("574b44"), "leaf": Color("f5f9fc"), "leaf_hi": Color("ffffff")}
		8: # 玄岩裂谷
			p = {"sky": [Color("3b2726"), Color("5e362c"), Color("8f4c35"), Color("c77444")], "orb": Color("ffd485"),
				"far": Color("45312f"), "mid": Color("2e2222"), "g_hi": Color("594c48"), "g_lo": Color("38302e"),
				"acc": Color("ff7a2e"), "wood": Color("332a29"), "leaf": Color("ff9e40"), "leaf_hi": Color("ffe38a")}
		_: # 9 灰烬古垒
			p = {"sky": [Color("383033"), Color("5c4544"), Color("8c5f51"), Color("bd856b")], "orb": Color("f7c494"),
				"far": Color("4a3e3f"), "mid": Color("332b2d"), "g_hi": Color("695d59"), "g_lo": Color("473f3d"),
				"acc": Color("c94b34"), "wood": Color("2b2626"), "leaf": Color("7d6f6a"), "leaf_hi": Color("f0a375")}
	if db == 1 and r not in [4, 5, 8]:
		var sky_out: Array = []
		for c: Color in p.sky:
			sky_out.append(c.lerp(Color("e69d6e"), 0.22))
		p["sky"] = sky_out
	elif db == 2 and r not in [2, 4, 5, 8]:
		var sky_out: Array = []
		for c: Color in p.sky:
			sky_out.append(c.lerp(Color("2c3c5c"), 0.34))
		p["sky"] = sky_out
		p["g_hi"] = (p.g_hi as Color).lerp(Color("3c4a63"), 0.28)
	return p


static func _render_landscape(w: int, h: int, r: int, state_tier: String, db: int, is_card: bool) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gy := int(floorf(float(h) * (0.74 if is_card else 0.72)))

	# 1. 未至态：古籍水墨山河舆图拓影（绝不剧透色彩，保持水墨雅韵）
	if state_tier == "unvisited":
		_bokashi(img, 0, 0, w, h, [Color("e6dcc8"), Color("ece3d0"), Color("f1e9d8")])
		_ridge(img, w, gy, int(float(h) * 0.24), int(float(h) * 0.14), 1.2 + float(r % 3) * 0.35, float(r) * 1.1, Color("dbd0ba"), Color("cfc2a9"))
		_ridge(img, w, gy, int(float(h) * 0.12), int(float(h) * 0.08), 1.8, float(r) * 1.7 + 0.6, Color("d2c6ae"), Color("c4b79c"))
		_hline(img, 8, w - 9, gy, Color("baa98e"))
		# 古舆图水纹虚线与四隅拓角
		for rx in range(14, w - 18, 12):
			_hline(img, rx, rx + 5, gy + (4 if is_card else 8), Color("c9bba1"))
		var m := 4 if is_card else 7
		var ln := 4 if is_card else 6
		var cc := Color("b0a186")
		_hline(img, m, m + ln, m, cc)
		_vline(img, m, m, m + ln, cc)
		_hline(img, w - 1 - m - ln, w - 1 - m, m, cc)
		_vline(img, w - 1 - m, m, m + ln, cc)
		_hline(img, m, m + ln, h - 1 - m, cc)
		_vline(img, m, h - 1 - m - ln, h - 1 - m, cc)
		_hline(img, w - 1 - m - ln, w - 1 - m, h - 1 - m, cc)
		_vline(img, w - 1 - m, h - 1 - m - ln, h - 1 - m, cc)
		_frame_recess(img, w, h)
		return img

	var p := _pal_for(r, db)
	var sky: Array = p.sky
	_bokashi(img, 0, 0, w, gy, sky)

	# 2. 日月光轮与流云（溶洞类改画洞穹微光）
	var orb_x := int(float(w) * (0.26 if r % 2 == 0 else 0.74))
	var orb_y := int(float(gy) * 0.28)
	var orb_r := 4 if is_card else 8
	if r not in [4, 5]:
		PixelPainter.tint_circle(img, orb_x, orb_y, orb_r + (2 if is_card else 3), Color((p.orb as Color).r, (p.orb as Color).g, (p.orb as Color).b, 0.25))
		PixelPainter.tint_circle(img, orb_x, orb_y, orb_r, p.orb)
		if r == 2:
			PixelPainter.tint_circle(img, orb_x + (2 if is_card else 3), orb_y - 1, orb_r - 1, sky[0])
		# 浮世绘流云条
		var cw := 22 if is_card else 44
		PixelPainter.tint_rect(img, w - orb_x - cw / 2, orb_y + (2 if is_card else 5), cw, 2 if is_card else 3, Color((p.orb as Color).r, (p.orb as Color).g, (p.orb as Color).b, 0.45))

	# 3. 远景与中景山峦 / 岩穹
	if r == 7: # 寂雪群岭：巍峨双雪峰
		_snow_peak(img, int(float(w) * 0.36), gy, 24 if is_card else 48, 36 if is_card else 68, p.far, p.leaf)
		_snow_peak(img, int(float(w) * 0.70), gy, 20 if is_card else 42, 32 if is_card else 60, p.mid, p.leaf_hi)
	else:
		_ridge(img, w, gy, int(float(gy) * 0.34), int(float(gy) * 0.16), 1.15, float(r) * 0.9, p.far, (p.far as Color).lightened(0.08))
		PixelPainter.tint_rect(img, 0, gy - (4 if is_card else 8), w, 4 if is_card else 8, Color((sky[3] as Color).r, (sky[3] as Color).g, (sky[3] as Color).b, 0.26))
		_ridge(img, w, gy, int(float(gy) * 0.18), int(float(gy) * 0.10), 1.75, float(r) * 1.4 + 0.5, p.mid, (p.mid as Color).lightened(0.06))

	# 4. 透视地面层
	_hline(img, 0, w - 1, gy, p.g_hi)
	_bokashi(img, 0, gy + 1, w, h - gy - 1, [p.g_hi, p.g_lo])

	# 5. 十域专属地标像素风景画（一域一景）
	_draw_region_landmark(img, w, h, gy, r, p, is_card)

	# 6. 已抵淡彩初稿 / 踏破泥金霞纹
	if state_tier == "visited":
		_tint_paper(img, Color("f3ecdb"), 0.40)
	elif state_tier == "cleared":
		var g1 := Color("d6ad5a", 0.42)
		var g2 := Color("fae6a8", 0.50)
		var kw := int(float(w) * (0.24 if is_card else 0.20))
		PixelPainter.tint_rect(img, 5, 5, kw, 2 if is_card else 3, g1)
		_hline(img, 7, 5 + kw - 3, 4 if not is_card else 5, g2)
		PixelPainter.tint_rect(img, w - kw - 5, 9 if not is_card else 7, kw, 2 if is_card else 3, g1)

	_frame_recess(img, w, h)
	return img


static func _snow_peak(img: Image, cx: int, gy: int, ph: int, hb: int, body_c: Color, snow_c: Color) -> void:
	for dy in range(ph):
		var frac := float(dy) / float(maxi(1, ph))
		var hw := int(lerpf(2.0, float(hb), pow(frac, 1.25)))
		var py := gy - ph + dy
		for dx in range(-hw, hw + 1):
			var u := float(dx) / float(maxi(1, hw))
			var edge := 0.42 + 0.12 * cos(u * PI * 3.0)
			var c := snow_c if frac < edge else body_c
			if dx > hw / 4:
				c = c.darkened(0.09)
			PixelPainter.tint_pixel(img, cx + dx, py, c)


static func _pine_tree(img: Image, cx: int, base_y: int, th: int, rw: int, trunk_c: Color, dark_c: Color, mid_c: Color, hi_c: Color) -> void:
	# 传统浮世绘层叠古杉 / 寒松（三层锯齿状松针枝冠，告别扁平圆饼）
	PixelPainter.tint_rect(img, cx - 1, base_y - th / 2, 3, th / 2 + 1, trunk_c)
	_vline(img, cx - 1, base_y - th / 2, base_y, trunk_c.lightened(0.14))
	var tiers := 4
	for t in tiers:
		var frac := float(t) / float(tiers)
		var ty := base_y - th + int(float(th) * (0.04 + frac * 0.62))
		var tier_h := maxi(4, int(float(th) * 0.28))
		var half_w := maxi(3, int(float(rw) * (0.40 + frac * 0.65)))
		for dy in range(tier_h):
			var p := float(dy) / float(maxi(1, tier_h - 1))
			var hw := maxi(1, int(lerpf(1.0, float(half_w), p)))
			for dx in range(-hw, hw + 1):
				var c := hi_c if (dx < 0 and dy <= tier_h / 2) else (dark_c if dx > hw / 3 else mid_c)
				PixelPainter.tint_pixel(img, cx + dx, ty + dy, c)


static func _bamboo(img: Image, x: int, base_y: int, bh: int, stem_c: Color, node_c: Color, leaf_c: Color, hi_c: Color) -> void:
	var seg := maxi(4, bh / 5)
	for dy in range(bh):
		var py := base_y - dy
		var col := node_c if (dy % seg == 0) else stem_c
		PixelPainter.tint_pixel(img, x, py, col)
		PixelPainter.tint_pixel(img, x + 1, py, col.darkened(0.14))
		if dy > bh / 3 and dy % seg == 1:
			var side := -1 if ((dy / seg) % 2 == 0) else 1
			for k in range(1, 6):
				PixelPainter.tint_pixel(img, x + side * k, py - 1 + k / 3, hi_c if k <= 2 else leaf_c)
				if k <= 4:
					PixelPainter.tint_pixel(img, x + side * (k + 1), py + k / 2, leaf_c)


static func _crystal_spire(img: Image, cx: int, base_y: int, sh: int, hw: int, tilt: float, dark_c: Color, mid_c: Color, hi_c: Color) -> void:
	# 尖棱六面体水晶簇（带斜面反光与顶峰尖晶）
	var tip_h := maxi(4, sh / 4)
	for dy in range(sh):
		var py := base_y - dy
		var shift := int(roundf(float(dy) * tilt))
		var cur_hw := hw
		if dy > sh - tip_h:
			var tf := float(sh - dy) / float(maxi(1, tip_h))
			cur_hw = maxi(0, int(roundf(float(hw) * tf)))
		for dx in range(-cur_hw, cur_hw + 1):
			var c := hi_c if dx <= -cur_hw / 3 else (dark_c if dx >= cur_hw / 3 else mid_c)
			PixelPainter.tint_pixel(img, cx + shift + dx, py, c)
	PixelPainter.tint_pixel(img, cx + int(roundf(float(sh) * tilt)), base_y - sh, Color("ffffff"))


static func _trapezoid(img: Image, cx: int, base_y: int, th: int, top_hw: int, bot_hw: int, col: Color, hi_c: Color, lo_c: Color) -> void:
	for dy in range(th):
		var frac := float(dy) / float(maxi(1, th - 1))
		var hw := int(roundf(lerpf(float(top_hw), float(bot_hw), frac)))
		var py := base_y - th + dy
		_hline(img, cx - hw, cx + hw, py, col)
		PixelPainter.tint_pixel(img, cx - hw, py, hi_c)
		PixelPainter.tint_pixel(img, cx + hw, py, lo_c)


static func _draw_region_landmark(img: Image, w: int, h: int, gy: int, r: int, p: Dictionary, is_card: bool) -> void:
	var gh := h - gy
	var wood_c: Color = p.wood
	var leaf_c: Color = p.leaf
	var leaf_hi: Color = p.leaf_hi
	var acc_c: Color = p.acc
	var mid_c: Color = p.mid
	var far_c: Color = p.far
	match r:
		0: # 风语林地：清溪卵石 + 拱形朱栏木桥 + 层叠古杉与摇曳青竹
			PixelPainter.tint_ellipse(img, w / 2, gy + gh / 2 + 1, int(float(w) * 0.34), maxi(3, gh / 2 - 1), acc_c)
			_hline(img, w / 2 - w / 5, w / 2 + w / 6, gy + gh / 2 - 1, Color("b8e6e8", 0.78))
			_hline(img, w / 2 - w / 8, w / 2 + w / 4, gy + gh / 2 + 2, Color("d4f2f2", 0.55))
			# 溪岸苔石
			PixelPainter.tint_ellipse(img, w / 2 - (22 if is_card else 48), gy + 2, 4 if is_card else 7, 2 if is_card else 3, Color("5a6e63"))
			PixelPainter.tint_ellipse(img, w / 2 + (24 if is_card else 52), gy + 3, 3 if is_card else 6, 2 if is_card else 3, Color("5a6e63"))
			# 拱形林间木桥 + 桥柱朱顶
			var bw := 30 if is_card else 62
			var bx0 := w / 2 - bw / 2
			for dx in range(bw):
				var arch := int(roundf(sin(float(dx) / float(bw) * PI) * (5.0 if is_card else 10.0)))
				PixelPainter.tint_rect(img, bx0 + dx, gy - arch + 1, 1, 3 if is_card else 4, wood_c)
				PixelPainter.tint_pixel(img, bx0 + dx, gy - arch, wood_c.lightened(0.20))
				if dx % (6 if is_card else 10) == 0:
					var ph := 4 if is_card else 7
					_vline(img, bx0 + dx, gy - arch - ph, gy - arch + 1, wood_c.darkened(0.18))
					PixelPainter.tint_pixel(img, bx0 + dx, gy - arch - ph, Color("c4573d"))
			# 左侧层叠古杉 + 青竹簇，右侧错落杉竹
			_pine_tree(img, 14 if is_card else 26, gy + 2, 28 if is_card else 54, 9 if is_card else 18, wood_c, leaf_c.darkened(0.24), leaf_c, leaf_hi)
			_bamboo(img, 26 if is_card else 50, gy + 1, 24 if is_card else 48, Color("5a8f5e"), Color("38613d"), leaf_c, leaf_hi)
			_pine_tree(img, w - (16 if is_card else 30), gy + 2, 26 if is_card else 50, 8 if is_card else 17, wood_c, leaf_c.darkened(0.24), leaf_c, leaf_hi)
			_bamboo(img, w - (28 if is_card else 56), gy + 1, 22 if is_card else 42, Color("5a8f5e"), Color("38613d"), leaf_c, leaf_hi)
		1: # 琥珀荒原：阶梯红岩台地（地质层理）+ 古道地藏石碑 + 摇曳金芒草簇
			var mx := 24 if is_card else 48
			_trapezoid(img, mx, gy + 1, 16 if is_card else 32, 16 if is_card else 32, 24 if is_card else 48, mid_c, Color("b88b5a"), mid_c.darkened(0.22))
			_trapezoid(img, mx - (6 if is_card else 12), gy - (15 if is_card else 30), 6 if is_card else 11, 8 if is_card else 16, 13 if is_card else 26, Color("8a6547"), Color("cfa265"), mid_c)
			# 红岩横向层理纹
			_hline(img, mx - (18 if is_card else 36), mx + (16 if is_card else 32), gy - (8 if is_card else 16), Color("c49258", 0.55))
			_hline(img, mx - (20 if is_card else 40), mx + (18 if is_card else 36), gy - (4 if is_card else 8), Color("61432c", 0.55))
			# 古道石碑与笠帽
			var sx := int(float(w) * 0.66)
			_trapezoid(img, sx, gy + 2, 15 if is_card else 28, 3 if is_card else 5, 4 if is_card else 7, Color("8c7d6b"), Color("c7b8a3"), Color("5c5044"))
			PixelPainter.tint_rect(img, sx - (5 if is_card else 8), gy - (16 if is_card else 30), 10 if is_card else 17, 2 if is_card else 3, Color("706354"))
			_hline(img, sx - (4 if is_card else 7), sx + (4 if is_card else 7), gy - (17 if is_card else 31), Color("d9cbb6"))
			# 多瓣摇曳秋芒草
			for gx: int in [sx + (11 if is_card else 20), sx + (18 if is_card else 34), 10 if is_card else 18, w - (12 if is_card else 24)]:
				var gh_s := 9 if is_card else 18
				for dy in range(gh_s):
					var bend := (dy * dy) / (20 if is_card else 50)
					PixelPainter.tint_pixel(img, gx + bend, gy + 2 - dy, leaf_c)
				PixelPainter.tint_ellipse(img, gx + (2 if is_card else 5), gy + 1 - gh_s, 2 if is_card else 3, 2 if is_card else 4, leaf_hi)
		2: # 暮色遗迹：断折古石柱 + 落石 + 浮空棱面符文方尖碑与星环微粒
			for spec: Array in [[16 if is_card else 30, 18 if is_card else 36, 4 if is_card else 7],
				[31 if is_card else 58, 13 if is_card else 26, 4 if is_card else 6],
				[w - (22 if is_card else 42), 16 if is_card else 32, 4 if is_card else 7]]:
				var px := int(spec[0])
				var ph := int(spec[1])
				var pw := int(spec[2])
				PixelPainter.tint_rect(img, px - 1, gy - 1, pw + 2, 3, Color("3c364a"))
				PixelPainter.tint_rect(img, px, gy - ph, pw, ph, wood_c)
				_vline(img, px, gy - ph, gy, leaf_hi)
				_vline(img, px + pw - 1, gy - ph + 2, gy, Color("292336"))
				# 断折斜口
				PixelPainter.tint_rect(img, px + pw / 2, gy - ph, pw - pw / 2, 2 if is_card else 4, p.mid)
			# 倒塌碎石块
			PixelPainter.tint_rect(img, 24 if is_card else 44, gy + 1, 7 if is_card else 14, 3 if is_card else 5, Color("4a4359"))
			# 中央浮空棱面符文方尖碑
			var ox := w / 2 + (2 if is_card else 4)
			var oy := gy - (8 if is_card else 16)
			_crystal_spire(img, ox, oy, 18 if is_card else 36, 4 if is_card else 7, 0.0, Color("2b2342"), Color("433763"), Color("6c5b94"))
			_vline(img, ox, oy - (14 if is_card else 28), oy - (3 if is_card else 6), acc_c)
			PixelPainter.tint_rect(img, ox - 1, oy - (12 if is_card else 22), 3, 3, Color("f7edff"))
			# 浮空碑底投影与绕行碎晶
			PixelPainter.tint_ellipse(img, ox, gy + 3, 6 if is_card else 11, 2, Color("261f38", 0.55))
			PixelPainter.tint_rect(img, ox - (10 if is_card else 19), oy - (9 if is_card else 18), 2, 3, acc_c)
			PixelPainter.tint_rect(img, ox + (9 if is_card else 18), oy - (6 if is_card else 12), 2, 2, Color("e6d4ff"))
		3: # 苍苇泽地：镜面苇塘 + 翘檐半沉朱鸟居 + 水面倒影 + 蒲棒芦苇丛
			PixelPainter.tint_ellipse(img, w / 2, gy + gh / 2, int(float(w) * 0.43), maxi(3, gh / 2), Color("536e66"))
			_hline(img, w / 4, w * 3 / 4, gy + gh / 2 - 1, Color("9eb8b0", 0.65))
			var tx := w / 2 - (10 if is_card else 20)
			var tw := 20 if is_card else 38
			var th := 19 if is_card else 38
			# 水下浅朱倒影
			PixelPainter.tint_rect(img, tx + 3, gy + 2, 2 if is_card else 3, gh / 2, Color(acc_c.r, acc_c.g, acc_c.b, 0.34))
			PixelPainter.tint_rect(img, tx + tw - 5, gy + 2, 2 if is_card else 3, gh / 2, Color(acc_c.r, acc_c.g, acc_c.b, 0.34))
			# 朱鸟居主柱、双横梁与微翘黑瓦笠木
			PixelPainter.tint_rect(img, tx + 3, gy - th + 3, 2 if is_card else 3, th + 1, acc_c)
			PixelPainter.tint_rect(img, tx + tw - 5, gy - th + 3, 2 if is_card else 3, th + 1, acc_c)
			PixelPainter.tint_rect(img, tx, gy - th + 2, tw, 2 if is_card else 3, acc_c)
			_hline(img, tx - 2, tx + tw + 1, gy - th + 1, Color("2b211d"))
			PixelPainter.tint_pixel(img, tx - 2, gy - th, Color("2b211d"))
			PixelPainter.tint_pixel(img, tx + tw + 1, gy - th, Color("2b211d"))
			PixelPainter.tint_rect(img, tx + 2, gy - th + (6 if is_card else 11), tw - 4, 2, acc_c)
			PixelPainter.tint_rect(img, w / 2 - 1, gy - th + 4, 2 if is_card else 3, 3 if is_card else 6, Color("382a23"))
			# 两岸高大芦苇与香蒲
			for rx: int in [10 if is_card else 18, 16 if is_card else 30, 22 if is_card else 42, w - (12 if is_card else 22), w - (18 if is_card else 34), w - (24 if is_card else 46)]:
				var rh := (12 if is_card else 24) + (rx % 5)
				_vline(img, rx, gy - rh, gy + 3, leaf_c)
				if rx % 2 == 0:
					PixelPainter.tint_rect(img, rx - 1, gy - rh + 2, 3, 4 if is_card else 6, Color("6b4932"))
				else:
					PixelPainter.tint_pixel(img, rx + 1, gy - rh, leaf_hi)
		4: # 幽菌岩窟：尖锥钟乳石穹顶 + 曲茎斑点荧光巨菇群 + 洞底荧光浅池
			# 顶部尖锥钟乳石群
			for ix in range(6, w - 6, 12 if is_card else 18):
				var sl := 6 + (ix * 7) % (9 if is_card else 18)
				var sw := 3 if is_card else 5
				for dy in range(sl):
					var hw := maxi(0, int(lerpf(float(sw), 0.0, float(dy) / float(maxi(1, sl - 1)))))
					_hline(img, ix - hw, ix + hw, dy, Color("1a2329"))
			# 洞底荧光浅泉
			PixelPainter.tint_ellipse(img, w / 2, gy + gh / 2 + 1, w / 3, maxi(2, gh / 3), Color("2b5c5e"))
			_hline(img, w / 2 - w / 6, w / 2 + w / 6, gy + gh / 2 + 1, Color("7ef0dc", 0.55))
			# 主副荧光巨菇 + 底座小菌丛
			for m: Array in [[w / 2 - (12 if is_card else 26), 19 if is_card else 40, 12 if is_card else 24],
				[w / 2 + (14 if is_card else 32), 14 if is_card else 30, 9 if is_card else 18],
				[w / 2 - (26 if is_card else 56), 9 if is_card else 18, 5 if is_card else 10]]:
				var mx := int(m[0])
				var mh := int(m[1])
				var mr := int(m[2])
				# 微曲菌柄
				for dy in range(mh - 2):
					var curve := int(roundf(sin(float(dy) / float(mh) * PI) * (1.5 if is_card else 3.0)))
					PixelPainter.tint_rect(img, mx + curve - 2, gy - dy, 3 if is_card else 5, 1, Color("8a7c66"))
					PixelPainter.tint_pixel(img, mx + curve - 2, gy - dy, Color("b3a48b"))
				# 伞底发光褶皱与伞顶荧光斑点
				PixelPainter.tint_ellipse(img, mx, gy - mh + 6, mr - 1, maxi(2, mr / 4), Color("a6fff0", 0.72))
				PixelPainter.tint_ellipse(img, mx, gy - mh + 3, mr, maxi(4, mr / 2), leaf_c)
				PixelPainter.tint_ellipse(img, mx - 1, gy - mh + 1, mr - 2, maxi(2, mr / 3), acc_c)
				PixelPainter.tint_rect(img, mx - mr / 2, gy - mh, 2 if is_card else 4, 2, leaf_hi)
				PixelPainter.tint_rect(img, mx + mr / 4, gy - mh + 1, 2 if is_card else 3, 2, leaf_hi)
		5: # 苍晶深窟：斜向棱面巨型苍晶簇（主晶 + 侧斜晶 + 晶芒倒影）
			PixelPainter.tint_ellipse(img, w / 2, gy + 2, w / 3, maxi(3, gh / 3), Color("294163"))
			# 主晶簇与斜向生长侧晶（打破垂直方块感！）
			_crystal_spire(img, w / 2 - (16 if is_card else 34), gy + 1, 18 if is_card else 38, 4 if is_card else 7, -0.22, Color("2e568f"), leaf_c, leaf_hi)
			_crystal_spire(img, w / 2 - (6 if is_card else 12), gy + 1, 22 if is_card else 46, 5 if is_card else 9, -0.08, Color("2e568f"), leaf_c, leaf_hi)
			_crystal_spire(img, w / 2 + (2 if is_card else 4), gy + 2, 28 if is_card else 58, 6 if is_card else 11, 0.04, Color("315f9e"), acc_c, Color("e6f8ff"))
			_crystal_spire(img, w / 2 + (14 if is_card else 30), gy + 1, 20 if is_card else 42, 4 if is_card else 8, 0.20, Color("2e568f"), leaf_c, leaf_hi)
			_crystal_spire(img, w / 2 + (24 if is_card else 52), gy + 1, 13 if is_card else 28, 3 if is_card else 6, 0.30, Color("27497a"), leaf_c, leaf_hi)
			# 晶簇底部雾光
			PixelPainter.tint_ellipse(img, w / 2, gy + 1, 24 if is_card else 52, 3 if is_card else 5, Color("8fd6ff", 0.30))
		6: # 霜枝寒林：覆雪尖顶寒松林 + 经典雪见石灯笼（暖黄灯火光晕）
			_pine_tree(img, 14 if is_card else 26, gy + 2, 28 if is_card else 56, 9 if is_card else 18, wood_c, Color("48606b"), Color("7b96a3"), Color("eef7fa"))
			_pine_tree(img, 30 if is_card else 62, gy + 1, 22 if is_card else 44, 7 if is_card else 14, wood_c, Color("526b78"), Color("8ca6b3"), Color("eef7fa"))
			_pine_tree(img, w - (18 if is_card else 34), gy + 2, 26 if is_card else 52, 9 if is_card else 17, wood_c, Color("48606b"), Color("7b96a3"), Color("eef7fa"))
			# 雪见石灯笼（宽伞雪盖 + 暖火窗 + 柔和暖光晕）
			var lx := w / 2 + (4 if is_card else 8)
			PixelPainter.tint_circle(img, lx, gy - (10 if is_card else 18), 7 if is_card else 14, Color(acc_c.r, acc_c.g, acc_c.b, 0.22))
			PixelPainter.tint_rect(img, lx - (3 if is_card else 5), gy - 1, 6 if is_card else 10, 3, Color("6a757d"))
			PixelPainter.tint_rect(img, lx - (1 if is_card else 2), gy - (9 if is_card else 16), 3 if is_card else 5, 9 if is_card else 16, Color("77838c"))
			PixelPainter.tint_rect(img, lx - (3 if is_card else 5), gy - (13 if is_card else 23), 6 if is_card else 10, 4 if is_card else 7, Color("5e6970"))
			PixelPainter.tint_rect(img, lx - (2 if is_card else 3), gy - (12 if is_card else 21), 4 if is_card else 6, 3 if is_card else 5, acc_c)
			PixelPainter.tint_rect(img, lx - 1, gy - (11 if is_card else 20), 2, 2, Color("fff8db"))
			_trapezoid(img, lx, gy - (13 if is_card else 23), 4 if is_card else 7, 2 if is_card else 4, 6 if is_card else 12, Color("7c8b96"), Color("ffffff"), Color("5a6770"))
			_hline(img, lx - (5 if is_card else 10), lx + (5 if is_card else 10), gy - (16 if is_card else 28), Color("ffffff"))
		7: # 寂雪群岭：覆雪飞檐石关门（石垣斜座 + 瓦顶厚雪 + 双朱旗）
			var cx := w / 2
			var g_h := 13 if is_card else 25
			var top_hw := 14 if is_card else 28
			var bot_hw := 17 if is_card else 34
			# 石垣斜基座 + 拱形雪关门洞
			_trapezoid(img, cx, gy + 1, g_h, top_hw, bot_hw, Color("6c7a87"), Color("9aa9b8"), Color("4a5663"))
			PixelPainter.tint_rect(img, cx - (4 if is_card else 8), gy - (8 if is_card else 15), 8 if is_card else 16, 9 if is_card else 16, Color("29323b"))
			_hline(img, cx - (3 if is_card else 7), cx + (3 if is_card else 7), gy - (9 if is_card else 16), Color("29323b"))
			# 飞檐瓦顶与皑皑积雪
			_trapezoid(img, cx, gy - g_h + 1, 5 if is_card else 9, 9 if is_card else 18, 18 if is_card else 36, Color("3c4752"), Color("6c7b8a"), Color("283038"))
			_hline(img, cx - (17 if is_card else 34), cx + (17 if is_card else 34), gy - g_h - (2 if is_card else 4), Color("f5faff"))
			_hline(img, cx - (11 if is_card else 22), cx + (11 if is_card else 22), gy - g_h - (4 if is_card else 7), Color("ffffff"))
			# 猎猎双面朱色军旗
			for fx: int in [cx - (12 if is_card else 24), cx + (11 if is_card else 22)]:
				var fh := 9 if is_card else 17
				_vline(img, fx, gy - g_h - fh, gy - g_h, wood_c)
				PixelPainter.tint_rect(img, fx + 1, gy - g_h - fh, 5 if is_card else 10, 3 if is_card else 5, acc_c)
				PixelPainter.tint_rect(img, fx + (4 if is_card else 8), gy - g_h - fh + 1, 3 if is_card else 5, 2 if is_card else 3, acc_c.darkened(0.15))
		8: # 玄岩裂谷：阶梯玄武岩悬崖柱壁 + 蜿蜒炽热熔岩金河 + 龟裂地火
			for spec: Array in [[6, 22 if is_card else 46, 8 if is_card else 15],
				[15 if is_card else 26, 15 if is_card else 32, 6 if is_card else 12],
				[w - (14 if is_card else 28), 21 if is_card else 44, 8 if is_card else 15],
				[w - (23 if is_card else 44), 14 if is_card else 28, 6 if is_card else 12]]:
				var bx := int(spec[0])
				var bh := int(spec[1])
				var bw := int(spec[2])
				_trapezoid(img, bx + bw / 2, gy + 2, bh, bw / 2 - 1, bw / 2 + 1, wood_c, Color("634e49"), Color("1f1818"))
				_vline(img, bx + 2, gy - bh + 2, gy, Color("54403d"))
			# 蜿蜒熔岩金河 + 暗色冷却岩礁
			for py in range(gy + 1, h - 1):
				var frac := float(py - gy) / float(maxi(1, gh))
				var rx := w / 2 + int(sin(frac * 4.5) * (8.0 if is_card else 18.0))
				var rw := int(lerpf(4.0 if is_card else 8.0, 15.0 if is_card else 30.0, frac))
				PixelPainter.tint_rect(img, rx - rw / 2 - 1, py, rw + 2, 1, Color("b83e1d"))
				PixelPainter.tint_rect(img, rx - rw / 2, py, rw, 1, acc_c)
				PixelPainter.tint_rect(img, rx - rw / 4, py, maxi(2, rw / 2), 1, leaf_hi)
			# 焦土熔岩裂隙
			_hline(img, 14 if is_card else 28, 24 if is_card else 48, gy + (5 if is_card else 10), Color("ff6e26", 0.72))
			_hline(img, w - (26 if is_card else 52), w - (14 if is_card else 30), gy + (7 if is_card else 14), Color("ff6e26", 0.72))
		_: # 9 灰烬古垒：斜砌石垣基座 + 残破飞檐黑瓦天守阁 + 余烬城窗与焦旗
			var cx := w / 2
			# 斜砌石垣基座（ishigaki 砌石横纹）
			var base_h := 10 if is_card else 20
			_trapezoid(img, cx, gy + 1, base_h, 20 if is_card else 40, 25 if is_card else 50, Color("473f3d"), Color("6e615c"), Color("2b2525"))
			_hline(img, cx - (20 if is_card else 40), cx + (20 if is_card else 40), gy - base_h / 2, Color("332c2b"))
			# 二重天守阁主体与微翘黑瓦飞檐
			var body1_y := gy - base_h
			PixelPainter.tint_rect(img, cx - (13 if is_card else 26), body1_y - (8 if is_card else 16), 26 if is_card else 52, 9 if is_card else 17, Color("2e2829"))
			_trapezoid(img, cx, body1_y - (7 if is_card else 14), 4 if is_card else 7, 13 if is_card else 26, 19 if is_card else 38, Color("1f1b1c"), Color("4a4040"), Color("141112"))
			# 上层残顶（右角略缺，尽显历经战火之苍凉）
			var body2_y := body1_y - (11 if is_card else 21)
			PixelPainter.tint_rect(img, cx - (8 if is_card else 16), body2_y - (7 if is_card else 13), 15 if is_card else 30, 8 if is_card else 14, Color("2e2829"))
			_trapezoid(img, cx - 1, body2_y - (6 if is_card else 11), 4 if is_card else 7, 6 if is_card else 11, 13 if is_card else 26, Color("1f1b1c"), Color("524747"), Color("141112"))
			# 城窗微红余火与断旗
			PixelPainter.tint_rect(img, cx - 2, body1_y - (5 if is_card else 10), 4 if not is_card else 3, 4 if not is_card else 3, acc_c)
			PixelPainter.tint_pixel(img, cx - 1, body1_y - (4 if is_card else 9), leaf_hi)
			PixelPainter.tint_rect(img, cx + (6 if is_card else 12), body1_y - (5 if is_card else 10), 2 if not is_card else 1, 3 if not is_card else 2, acc_c)
			_vline(img, cx - (18 if is_card else 36), gy - (20 if is_card else 38), gy - base_h + 1, Color("211d1d"))
			PixelPainter.tint_rect(img, cx - (17 if is_card else 35), gy - (20 if is_card else 38), 4 if is_card else 8, 3 if is_card else 4, Color("8a3426"))


static func _tint_paper(img: Image, paper: Color, amount: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var m := Color(lerpf(c.r, l, 0.35), lerpf(c.g, l, 0.35), lerpf(c.b, l, 0.35), 1.0)
			img.set_pixel(x, y, m.lerp(paper, amount))


static func _frame_recess(img: Image, w: int, h: int) -> void:
	PixelPainter.tint_rect(img, 0, 0, w, 2, Color(0.14, 0.10, 0.06, 0.16))
	PixelPainter.tint_rect(img, 0, 0, 1, h, Color(0.14, 0.10, 0.06, 0.08))
	PixelPainter.tint_rect(img, 0, h - 1, w, 1, Color(1.0, 0.98, 0.92, 0.42))
