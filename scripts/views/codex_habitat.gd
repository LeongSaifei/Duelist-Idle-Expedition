extends Control
## 系谱专属像素和风栖境渲染器：整数网格 NEAREST 像素美术，支持卡片静态缓存与详录活态微生态动效。
## 严格采用和风矿彩色板与昼夜色温微调，零外部临时贴图依赖。

const CARD_W := 60
const CARD_H := 56
const STAGE_W := 160
const STAGE_H := 92

static var _card_cache := {}

var lineage := "Swamp"
var is_human := false
var masked := false
var upcoming := false
var motion_enabled := true
var daylight := Vector3.ZERO
var _elapsed := 0.0
var _accum := 0.0
var _flash := 0.0
var _buf := PackedByteArray()
var _tex: ImageTexture
var _dirty := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_buf.resize(STAGE_W * STAGE_H * 4)
	_dirty = true
	queue_redraw()


func configure(group_key: String, human := false, is_masked := false, is_upcoming := false) -> void:
	if lineage == group_key and is_human == human and masked == is_masked and upcoming == is_upcoming and _tex != null:
		return
	lineage = group_key
	is_human = human
	masked = is_masked
	upcoming = is_upcoming
	_dirty = true
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	set_process(enabled)


func set_daylight(value: Vector3) -> void:
	if daylight.distance_squared_to(value) > 0.0004:
		daylight = value
		_dirty = true
		queue_redraw()


func pulse_signature() -> void:
	_flash = 1.0
	_dirty = true
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or not is_visible_in_tree():
		return
	var needs_tick := motion_enabled and not masked
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 2.8)
		needs_tick = true
	if not needs_tick:
		return
	_elapsed += delta
	_accum += delta
	if _accum >= 0.095 or _flash > 0.0:
		_accum = 0.0
		_dirty = true
		queue_redraw()


func _draw() -> void:
	if size.x < 4.0 or size.y < 4.0:
		return
	if _dirty or _tex == null:
		_render_habitat(_buf, STAGE_W, STAGE_H, lineage, is_human, masked, upcoming, _elapsed, daylight, _flash)
		var img := Image.create_from_data(STAGE_W, STAGE_H, false, Image.FORMAT_RGBA8, _buf)
		if _tex == null:
			_tex = ImageTexture.create_from_image(img)
		else:
			_tex.update(img)
		_dirty = false
	draw_texture_rect(_tex, Rect2(Vector2.ZERO, size), false)
	# 极克制的微凹观察窗内影与底部暖反光，零显性描边。
	draw_rect(Rect2(0.0, 0.0, size.x, 3.0), Color(0.14, 0.10, 0.06, 0.16))
	draw_rect(Rect2(0.0, 0.0, 2.0, size.y), Color(0.14, 0.10, 0.06, 0.08))
	draw_rect(Rect2(0.0, size.y - 1.0, size.x, 1.0), Color(1.0, 0.97, 0.90, 0.42))
	if _flash > 0.02:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.94, 0.78, _flash * 0.16))


static func card_texture(group_key: String, human := false, is_masked := false, is_upcoming := false) -> ImageTexture:
	var cache_key := "%s|%s|%s|%s" % [group_key, str(human), str(is_masked), str(is_upcoming)]
	if _card_cache.has(cache_key):
		return _card_cache[cache_key]
	var buf := PackedByteArray()
	buf.resize(CARD_W * CARD_H * 4)
	_render_habitat(buf, CARD_W, CARD_H, group_key, human, is_masked, is_upcoming, 0.0, Vector3.ZERO, 0.0)
	var img := Image.create_from_data(CARD_W, CARD_H, false, Image.FORMAT_RGBA8, buf)
	var tex := ImageTexture.create_from_image(img)
	_card_cache[cache_key] = tex
	return tex


static func _px(buf: PackedByteArray, w: int, h: int, x: int, y: int, c: Color) -> void:
	if x < 0 or x >= w or y < 0 or y >= h or c.a <= 0.004:
		return
	var idx := (y * w + x) * 4
	if c.a >= 0.996:
		buf[idx] = clampi(int(c.r * 255.0 + 0.5), 0, 255)
		buf[idx + 1] = clampi(int(c.g * 255.0 + 0.5), 0, 255)
		buf[idx + 2] = clampi(int(c.b * 255.0 + 0.5), 0, 255)
		buf[idx + 3] = 255
	else:
		var a := c.a
		var inv := 1.0 - a
		buf[idx] = clampi(int(float(buf[idx]) * inv + c.r * 255.0 * a + 0.5), 0, 255)
		buf[idx + 1] = clampi(int(float(buf[idx + 1]) * inv + c.g * 255.0 * a + 0.5), 0, 255)
		buf[idx + 2] = clampi(int(float(buf[idx + 2]) * inv + c.b * 255.0 * a + 0.5), 0, 255)
		buf[idx + 3] = 255


static func _rect(buf: PackedByteArray, w: int, h: int, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(maxi(0, y0), mini(h - 1, y1) + 1):
		for x in range(maxi(0, x0), mini(w - 1, x1) + 1):
			_px(buf, w, h, x, y, c)


static func _circle(buf: PackedByteArray, w: int, h: int, cx: int, cy: int, r: int, c: Color) -> void:
	var r2 := r * r
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r2:
				_px(buf, w, h, x, y, c)


static func _ring(buf: PackedByteArray, w: int, h: int, cx: int, cy: int, r: int, c: Color, dashed := false, phase := 0.0) -> void:
	for deg in range(0, 360, 6):
		if dashed and ((deg / 12 + int(phase * 2.0)) % 2 == 0):
			continue
		var rad := deg_to_rad(float(deg))
		var x := cx + roundi(cos(rad) * float(r))
		var y := cy + roundi(sin(rad) * float(r) * 0.85)
		_px(buf, w, h, x, y, c)


static func _palette_for(group_key: String, human: bool) -> Dictionary:
	if human:
		match group_key:
			"Mage", "Alchemist":
				return {"sky_top": Color("dfd6c1"), "sky_bot": Color("efe5ce"), "far": Color("c5baa0"),
					"mid": Color("b3a184"), "ground": Color("d9ccb0"), "ground_hi": Color("e7dcc2"),
					"accent": Color("b8833c"), "particle": Color("e8b96a")}
			"Assassin", "Archer":
				return {"sky_top": Color("ccd4c9"), "sky_bot": Color("e4e2cf"), "far": Color("aeb9aa"),
					"mid": Color("8d9b89"), "ground": Color("d4ceb8"), "ground_hi": Color("e3ddc8"),
					"accent": Color("5f7458"), "particle": Color("b8ccb0")}
			_:
				return {"sky_top": Color("dfd6c2"), "sky_bot": Color("f1e8d3"), "far": Color("c7bba1"),
					"mid": Color("a9987d"), "ground": Color("dfd3b8"), "ground_hi": Color("ece1c8"),
					"accent": Color("9e4232"), "particle": Color("e6c89a")}
	match group_key:
		"Swamp":
			return {"sky_top": Color("c5cfc0"), "sky_bot": Color("e2e3ce"), "far": Color("9baa94"),
				"mid": Color("778971"), "ground": Color("c8cbb2"), "ground_hi": Color("d8dac2"),
				"accent": Color("5c7557"), "particle": Color("eff2c8")}
		"Undead":
			return {"sky_top": Color("bfc6cf"), "sky_bot": Color("dcdcd5"), "far": Color("9aa3ae"),
				"mid": Color("747f8a"), "ground": Color("c9cbc4"), "ground_hi": Color("d9dad3"),
				"accent": Color("587a7b"), "particle": Color("8fd6cc")}
		"Void":
			return {"sky_top": Color("c2bed0"), "sky_bot": Color("dfd8e0"), "far": Color("9c93ad"),
				"mid": Color("796f8c"), "ground": Color("ccc5d2"), "ground_hi": Color("dcd6e0"),
				"accent": Color("6e548a"), "particle": Color("cdb8ea")}
		"Inferno":
			return {"sky_top": Color("d8c3b3"), "sky_bot": Color("ecdbc8"), "far": Color("b5937e"),
				"mid": Color("8d6754"), "ground": Color("d6c0aa"), "ground_hi": Color("e4d0bc"),
				"accent": Color("b85137"), "particle": Color("f0a35c")}
		"Abyssal":
			return {"sky_top": Color("b9cbd0"), "sky_bot": Color("dae3de"), "far": Color("8ea8b0"),
				"mid": Color("64838d"), "ground": Color("c2d2d0"), "ground_hi": Color("d3e0de"),
				"accent": Color("476c78"), "particle": Color("eef6f4")}
		"Clockwork":
			return {"sky_top": Color("dbd0ba"), "sky_bot": Color("efe5ce"), "far": Color("baa989"),
				"mid": Color("947e5c"), "ground": Color("dad0b8"), "ground_hi": Color("e8dec8"),
				"accent": Color("9c743a"), "particle": Color("e6c478")}
		_:
			return {"sky_top": Color("d8d1bf"), "sky_bot": Color("ece4d0"), "far": Color("b6ab94"),
				"mid": Color("948772"), "ground": Color("d9cfb8"), "ground_hi": Color("e7dec9"),
				"accent": Color("8b6b49"), "particle": Color("e5d4af")}


static func _render_habitat(buf: PackedByteArray, w: int, h: int, group_key: String, human: bool, is_masked: bool, is_upcoming: bool, t: float, dl: Vector3, flash: float) -> void:
	var pal := _palette_for(group_key, human)
	var sky_top: Color = pal.sky_top
	var sky_bot: Color = pal.sky_bot
	var far_c: Color = pal.far
	var mid_c: Color = pal.mid
	var ground_c: Color = pal.ground
	var ground_hi: Color = pal.ground_hi
	var accent_c: Color = pal.accent
	var part_c: Color = pal.particle

	if is_masked:
		sky_top = Color("cbc4b4")
		sky_bot = Color("dad3c3")
		far_c = Color("b6ae9d")
		mid_c = Color("9c9382")
		ground_c = Color("bfb7a6")
		ground_hi = Color("cbc4b4")
	elif is_upcoming:
		sky_top = sky_top.lerp(Color("d6cfc0"), 0.42)
		sky_bot = sky_bot.lerp(Color("e6dfd0"), 0.42)
		far_c = far_c.lerp(Color("b8b0a0"), 0.45)
		mid_c = mid_c.lerp(Color("9d9586"), 0.45)
		ground_c = ground_c.lerp(Color("d5cdbd"), 0.42)
		ground_hi = ground_hi.lerp(Color("e2dacb"), 0.42)
	elif w <= CARD_W:
		# 小卡片栖境整体柔化降饱和，让像素主角一眼跳出、降低整面标本墙视觉负担
		var wash := Color("ece3d0")
		sky_top = sky_top.lerp(wash, 0.28)
		sky_bot = sky_bot.lerp(Color("f3ebda"), 0.26)
		far_c = far_c.lerp(wash, 0.34)
		mid_c = mid_c.lerp(wash, 0.32)
		ground_c = ground_c.lerp(Color("e3dac6"), 0.28)
		ground_hi = ground_hi.lerp(Color("ede5d3"), 0.28)

	# 昼夜色温克制穿透
	var dusk := clampf(dl.y * 0.14, 0.0, 0.16)
	var night := clampf(dl.x * 0.14, 0.0, 0.16)
	if dusk > 0.001:
		sky_top = sky_top.lerp(Color("d6b59a"), dusk)
		sky_bot = sky_bot.lerp(Color("efd5b6"), dusk)
	if night > 0.001:
		sky_top = sky_top.lerp(Color("7d8aa0"), night)
		sky_bot = sky_bot.lerp(Color("b6beca"), night)

	var ground_y := int(round(float(h) * 0.78))

	# 1. 阶梯和纸天色渐变（3-4 阶克制像素色带）
	for y in range(ground_y):
		var band := floorf((float(y) / float(maxi(1, ground_y))) * 5.0) / 4.0
		var col := sky_top.lerp(sky_bot, band)
		if flash > 0.01:
			col = col.lerp(Color("faf2dd"), flash * 0.32)
		for x in range(w):
			_px(buf, w, h, x, y, col)

	# 2. 远山轮廓（和风淡墨坡线）
	for x in range(w):
		var nx := float(x) / float(w)
		var ridge := int(round(float(ground_y) - float(h) * (0.14 + 0.09 * sin(nx * PI * 1.65 + 0.6) + 0.05 * cos(nx * PI * 3.4))))
		for y in range(maxi(0, ridge), ground_y):
			_px(buf, w, h, x, y, far_c)

	# 3. 栖境特征中景元素（整数像素绘意）
	if human:
		_draw_human_engawa(buf, w, h, ground_y, mid_c, accent_c, sky_bot, group_key)
	else:
		match group_key:
			"Swamp":
				_draw_swamp(buf, w, h, ground_y, mid_c, accent_c)
			"Undead":
				_draw_undead(buf, w, h, ground_y, mid_c, sky_bot)
			"Void":
				_draw_void(buf, w, h, ground_y, mid_c, accent_c, t)
			"Inferno":
				_draw_inferno(buf, w, h, ground_y, mid_c, accent_c)
			"Abyssal":
				_draw_abyssal(buf, w, h, ground_y, mid_c, far_c)
			"Clockwork":
				_draw_clockwork(buf, w, h, ground_y, mid_c, accent_c, t)

	# 4. 地面踏台（柔和明度沉降 + 1px 顶沿受光 + 柔和足底阴影椭圆）
	_rect(buf, w, h, 0, ground_y, w - 1, ground_y, ground_hi)
	_rect(buf, w, h, 0, ground_y + 1, w - 1, h - 1, ground_c)
	var shadow_y := mini(h - 3, ground_y + int(round(float(h - ground_y) * 0.34)))
	var shadow_rx := maxi(8, int(round(float(w) * 0.16)))
	var shadow_col := Color(0.18, 0.15, 0.11, 0.16)
	for dy in range(-1, 2):
		var span := shadow_rx - absi(dy) * 3
		for dx in range(-span, span + 1):
			_px(buf, w, h, w / 2 + dx, shadow_y + dy, shadow_col)

	# 5. 活态微生态像素浮尘（仅非未见态）
	if not is_masked and w >= STAGE_W:
		for i in range(7):
			var seed_x := float((i * 29 + 13) % (w - 16) + 8)
			var drift := sin(t * (0.9 + float(i % 3) * 0.35) + float(i) * 1.7) * 4.0
			var px_x := int(round(seed_x + drift))
			var py_f := 0.0
			if group_key in ["Inferno", "Abyssal"]:
				py_f = fmod(float(ground_y - 4) - (t * (8.0 + float(i % 3) * 3.0) + float(i * 15)), float(ground_y - 10))
				if py_f < 6.0:
					py_f += float(ground_y - 12)
			else:
				py_f = float(14 + (i * 11) % maxi(12, ground_y - 22)) + cos(t * 1.1 + float(i)) * 3.0
			var px_y := int(round(py_f))
			var col := Color(part_c.r, part_c.g, part_c.b, 0.72)
			_px(buf, w, h, px_x, px_y, col)
			if i % 3 == 0:
				_px(buf, w, h, px_x + 1, px_y, Color(part_c.r, part_c.g, part_c.b, 0.38))


static func _draw_human_engawa(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, accent_c: Color, light_c: Color, group_key: String) -> void:
	# 远景障子格与和风廊柱（极克制低对比度，不抢像素主角）
	var beam_y := maxi(5, int(round(float(gy) * 0.20)))
	_rect(buf, w, h, 0, beam_y, w - 1, beam_y + 1, Color(mid_c.r, mid_c.g, mid_c.b, 0.36))
	var col_l := int(round(float(w) * 0.12))
	var col_r := w - col_l - 2
	_rect(buf, w, h, col_l, beam_y, col_l + 1, gy - 1, Color(mid_c.r, mid_c.g, mid_c.b, 0.44))
	_rect(buf, w, h, col_r, beam_y, col_r + 1, gy - 1, Color(mid_c.r, mid_c.g, mid_c.b, 0.44))
	# 淡雅远景吊灯或上翘朱色鸟居
	if group_key in ["Mage", "Alchemist"]:
		var lx := col_l + 7
		var ly := beam_y + 5
		_rect(buf, w, h, lx, beam_y + 2, lx, ly - 1, Color(mid_c.r, mid_c.g, mid_c.b, 0.55))
		_rect(buf, w, h, lx - 2, ly, lx + 2, ly + 5, Color(accent_c.r, accent_c.g, accent_c.b, 0.62))
		_rect(buf, w, h, lx - 1, ly + 1, lx + 1, ly + 4, Color(light_c.r, light_c.g, light_c.b, 0.90))
	else:
		var tx := int(round(float(w) * 0.77))
		var tw := maxi(10, int(round(float(w) * 0.14)))
		var ty := maxi(beam_y + 6, gy - int(round(float(h) * 0.34)))
		var torii := Color(accent_c.r, accent_c.g, accent_c.b, 0.44)
		# 笠木微翘两端
		_px(buf, w, h, tx - tw / 2 - 2, ty - 1, torii)
		_px(buf, w, h, tx + tw / 2 + 2, ty - 1, torii)
		_rect(buf, w, h, tx - tw / 2 - 1, ty, tx + tw / 2 + 1, ty + 1, torii)
		_rect(buf, w, h, tx - tw / 2 + 1, ty + 4, tx + tw / 2 - 1, ty + 4, torii)
		_rect(buf, w, h, tx - tw / 3, ty + 1, tx - tw / 3 + 1, gy - 1, torii)
		_rect(buf, w, h, tx + tw / 3 - 1, ty + 1, tx + tw / 3, gy - 1, torii)


static func _draw_swamp(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, accent_c: Color) -> void:
	# 远雾淡带
	_rect(buf, w, h, 0, gy - 7, w - 1, gy - 2, Color(0.92, 0.94, 0.87, 0.24))
	# 柔和竹林（细竹干 + 斜垂竹叶簇，避免生硬横杠）
	var stalks := [
		[int(round(float(w) * 0.12)), 4, 1],
		[int(round(float(w) * 0.20)), 10, 1],
		[int(round(float(w) * 0.81)), 8, -1],
		[int(round(float(w) * 0.89)), 3, -1]
	]
	var stalk_c := Color(mid_c.r, mid_c.g, mid_c.b, 0.46)
	var node_c := Color(accent_c.r, accent_c.g, accent_c.b, 0.50)
	var leaf_c := Color(accent_c.r, accent_c.g, accent_c.b, 0.36)
	for entry in stalks:
		var bx: int = entry[0]
		var top_y: int = entry[1]
		var dir: int = entry[2]
		_rect(buf, w, h, bx, top_y, bx, gy - 1, stalk_c)
		if w >= STAGE_W:
			_rect(buf, w, h, bx + 1, top_y + 4, bx + 1, gy - 1, Color(mid_c.r, mid_c.g, mid_c.b, 0.24))
		var step := 11 if w >= STAGE_W else 9
		for ny in range(top_y + 5, gy - 6, step):
			_px(buf, w, h, bx, ny, node_c)
			# 斜向竹叶小簇
			_px(buf, w, h, bx + dir * 1, ny - 1, leaf_c)
			_px(buf, w, h, bx + dir * 2, ny - 2, leaf_c)
			_px(buf, w, h, bx + dir * 3, ny - 2, leaf_c)
			_px(buf, w, h, bx + dir * 2, ny, leaf_c)
			_px(buf, w, h, bx + dir * 4, ny - 1, Color(leaf_c.r, leaf_c.g, leaf_c.b, 0.24))
	# 水岸细苇草
	for gx in [int(round(float(w) * 0.27)), int(round(float(w) * 0.72))]:
		_rect(buf, w, h, gx, gy - 4, gx, gy - 1, Color(accent_c.r, accent_c.g, accent_c.b, 0.55))
		_px(buf, w, h, gx + 1, gy - 5, Color(accent_c.r, accent_c.g, accent_c.b, 0.40))
		_rect(buf, w, h, gx + 2, gy - 3, gx + 2, gy - 1, stalk_c)


static func _draw_undead(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, light_c: Color) -> void:
	# 朦胧冷月与薄云
	var mx := int(round(float(w) * 0.76))
	var my := int(round(float(h) * 0.23))
	var mr := maxi(5, int(round(float(h) * 0.11)))
	_circle(buf, w, h, mx, my, mr + 3, Color(light_c.r, light_c.g, light_c.b, 0.22))
	_circle(buf, w, h, mx, my, mr + 1, Color(light_c.r, light_c.g, light_c.b, 0.36))
	_circle(buf, w, h, mx, my, mr, Color("f3f0e4"))
	# 左侧斜曲枯柳枝与微弱青灯火（自然弧线，告别硬直横杆）
	var tx := int(round(float(w) * 0.13))
	var trunk_top := gy - int(round(float(h) * 0.44))
	var trunk_c := Color(mid_c.r, mid_c.g, mid_c.b, 0.54)
	for y in range(trunk_top, gy):
		var frac := float(y - trunk_top) / float(maxi(1, gy - trunk_top))
		var bend := int(round(sin(frac * PI * 0.85) * 2.0))
		var thick := 2 if frac > 0.55 else 1
		_rect(buf, w, h, tx + bend, y, tx + bend + thick - 1, y, trunk_c)
	# 弧形挑枝与垂丝
	var by := trunk_top + 4
	for dx in range(1, maxi(7, w / 10)):
		var cy := by - int(round(sin(float(dx) * 0.28) * 2.5)) + int(dx / 5)
		_px(buf, w, h, tx + dx, cy, trunk_c)
		if dx % 3 == 0:
			_rect(buf, w, h, tx + dx, cy + 1, tx + dx, cy + 4, Color(mid_c.r, mid_c.g, mid_c.b, 0.34))
	# 幽青鬼火点缀
	var wx := tx + maxi(6, w / 12)
	var wy := by + 6
	_px(buf, w, h, wx, wy, Color("9ce0d5"))
	_px(buf, w, h, wx, wy - 1, Color(0.61, 0.88, 0.84, 0.45))


static func _draw_void(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, accent_c: Color, t: float) -> void:
	# 淡墨虚空星轮与点星
	var cx := w / 2
	var cy := int(round(float(gy) * 0.50))
	var r := maxi(10, int(round(float(gy) * 0.36)))
	_ring(buf, w, h, cx, cy, r, Color(accent_c.r, accent_c.g, accent_c.b, 0.34), true, t)
	if w >= STAGE_W:
		_ring(buf, w, h, cx, cy, r - 6, Color(mid_c.r, mid_c.g, mid_c.b, 0.24), false, 0.0)
	for i in range(6):
		var sx := (i * 23 + 11) % (w - 10) + 5
		var sy := (i * 13 + 7) % maxi(10, gy - 14) + 5
		_px(buf, w, h, sx, sy, Color("f5eefb"))


static func _draw_inferno(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, accent_c: Color) -> void:
	# 两侧玄武岩尖峰 + 地平炉火余晖
	for peak in [[0.14, 0.38], [0.85, 0.34]]:
		var px: int = int(round(float(w) * float(peak[0])))
		var ph: int = int(round(float(h) * float(peak[1])))
		for dy in range(ph):
			var half_w := int(round(float(dy) * 0.42)) + 1
			_rect(buf, w, h, px - half_w, gy - ph + dy, px + half_w, gy - ph + dy, Color(mid_c.r, mid_c.g, mid_c.b, 0.55))
	_rect(buf, w, h, 0, gy - 3, w - 1, gy - 1, Color(accent_c.r, accent_c.g, accent_c.b, 0.24))


static func _draw_abyssal(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, far_c: Color) -> void:
	# 和风青海波像素纹
	var step := maxi(10, w / 8)
	var wy := gy - 5
	for i in range(w / step + 2):
		var cx := i * step
		_ring(buf, w, h, cx, wy + 2, step / 2, Color(mid_c.r, mid_c.g, mid_c.b, 0.34))
		_ring(buf, w, h, cx + step / 2, wy - 2, step / 2, Color(far_c.r, far_c.g, far_c.b, 0.28))


static func _draw_clockwork(buf: PackedByteArray, w: int, h: int, gy: int, mid_c: Color, accent_c: Color, t: float) -> void:
	# 淡黄铜齿轮剪影
	var cx1 := int(round(float(w) * 0.22))
	var cy1 := int(round(float(gy) * 0.46))
	var r1 := maxi(7, int(round(float(h) * 0.16)))
	_ring(buf, w, h, cx1, cy1, r1, Color(accent_c.r, accent_c.g, accent_c.b, 0.34), true, t * 0.8)
	_ring(buf, w, h, cx1, cy1, maxi(3, r1 / 2), Color(mid_c.r, mid_c.g, mid_c.b, 0.28))
	var cx2 := int(round(float(w) * 0.78))
	var cy2 := int(round(float(gy) * 0.38))
	var r2 := maxi(6, int(round(float(h) * 0.13)))
	_ring(buf, w, h, cx2, cy2, r2, Color(accent_c.r, accent_c.g, accent_c.b, 0.30), true, -t * 1.1)
