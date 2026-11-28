extends RefCounted
## 「岁时卷」时令浮世绘景窗、锋面像素印章与微动粒子舞台（Codex 8.0）
## 全部像素资产以整数倍近邻采样（TEXTURE_FILTER_NEAREST）绘制，风格与地志卷/器物卷一脉相承：
##   - 224×98 逻辑像素时令景窗（2× 展呈 448×196），依所选天象/锋面/节气/节庆自动切替天光、山影与物候氛围
##   - 24×24 五大季候锋面木版像素印章（与主线 AlmanacArt.spell_stamp_texture 100% 同步）
##   - 轻量可停帧时令粒子舞台（流萤、樱吹雪、细雨、飞雪、星光、当令金晕）

const AlmanacArt = preload("res://scripts/views/almanac_art.gd")
const SolarStamps = preload("res://scripts/views/almanac_solar_stamps.gd")
const AlmanacCatalog = preload("res://scripts/models/codex_almanac_catalog.gd")

const STAGE_W := 224
const STAGE_H := 98

static var _cache: Dictionary = {}


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height() or col.a <= 0.0:
		return
	if col.a >= 0.999:
		img.set_pixel(x, y, col)
		return
	var dst := img.get_pixel(x, y)
	var out_a := col.a + dst.a * (1.0 - col.a)
	if out_a <= 0.0001:
		return
	var rgb := (Color(col.r, col.g, col.b) * col.a + Color(dst.r, dst.g, dst.b) * dst.a * (1.0 - col.a)) / out_a
	img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))


static func _rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			_px(img, x, y, col)


static func _disc(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	for y in range(floori(cy - r), ceili(cy + r) + 1):
		for x in range(floori(cx - r), ceili(cx + r) + 1):
			if Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length() <= r:
				_px(img, x, y, col)


static func _hash2(x: int, y: int, seed_val: int) -> float:
	var h := posmod(hash(Vector3i(x, y, seed_val)), 10000)
	return float(h) / 10000.0


## 统一 24×24 印章纹理分发（天象方印 / 锋面方印 / 节气圆章 / 节庆方印）
static func entry_stamp_texture(entry: Dictionary) -> ImageTexture:
	var cat := String(entry.get("category", ""))
	var eid := String(entry.get("id", ""))
	var collected := bool(entry.get("collected", false))
	var is_active := bool(entry.get("active", false))
	match cat:
		AlmanacCatalog.CAT_PHENOMENA:
			return AlmanacArt.phenomenon_stamp_texture(eid, collected or is_active)
		AlmanacCatalog.CAT_OCCASIONS:
			return AlmanacArt.occasion_stamp_texture(eid, collected or is_active)
		AlmanacCatalog.CAT_TERMS:
			return SolarStamps.stamp_texture(int(entry.get("index", 0)), collected, is_active)
		AlmanacCatalog.CAT_SPELLS:
			return spell_stamp_texture(eid, collected or is_active)
	return AlmanacArt.phenomenon_stamp_texture("rainbow", collected)


## 5 大季候锋面 24×24 木版画像素方印（工作树与主线共用，零依赖分叉）
static func spell_stamp_texture(spell_id: String, collected: bool) -> ImageTexture:
	var key := "codex_spell_24_%s_%d" % [spell_id, 1 if collected else 0]
	if _cache.has(key):
		return _cache[key]
	var W := 24
	var H := 24
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bg := Color("f5eedc") if collected else Color(0.76, 0.70, 0.58, 0.14)
	var ink := Color("8b7d69")
	var hi := Color("b0a18a")
	if collected:
		match spell_id:
			"sakura_blizzard":
				bg = Color("f6e4e8")
				ink = Color("b65570")
				hi = Color("f7b8c9")
			"plum_rain":
				bg = Color("e2ede8")
				ink = Color("3c6e5c")
				hi = Color("86bfa9")
			"typhoon_transit":
				bg = Color("e1e9f0")
				ink = Color("385978")
				hi = Color("8fb4d6")
			"autumn_chill":
				bg = Color("f2e6d8")
				ink = Color("a6572e")
				hi = Color("e3a85c")
			_:
				bg = Color("e4edf4")
				ink = Color("436888")
				hi = Color("b8d9f0")
	_rect(img, 3, 2, 18, 20, bg)
	_rect(img, 2, 3, 20, 18, bg)
	var rim := ink if collected else Color(ink.r, ink.g, ink.b, 0.45)
	_rect(img, 3, 2, 18, 1, rim)
	_rect(img, 3, 21, 18, 1, rim)
	_rect(img, 2, 3, 1, 18, rim)
	_rect(img, 21, 3, 1, 18, rim)

	var fg := ink if collected else Color(ink.r, ink.g, ink.b, 0.48)
	var acc := hi if collected else Color(hi.r, hi.g, hi.b, 0.35)
	match spell_id:
		"sakura_blizzard":
			for pt: Vector2i in [Vector2i(7, 8), Vector2i(13, 7), Vector2i(16, 12), Vector2i(9, 15), Vector2i(15, 17)]:
				_rect(img, pt.x, pt.y, 3, 2, fg)
				_px(img, pt.x + 1, pt.y, acc)
			for i in range(6):
				_px(img, 6 + i * 2, 18 - i, acc)
		"plum_rain":
			_disc(img, 10.0, 8.5, 3.2, fg)
			_disc(img, 14.5, 9.0, 2.8, fg)
			_rect(img, 8, 9, 9, 2, acc)
			for rx in [7, 11, 15]:
				_px(img, rx, 13, fg)
				_px(img, rx - 1, 15, fg)
				_px(img, rx - 2, 17, acc)
		"typhoon_transit":
			_disc(img, 12.0, 12.0, 5.5, acc)
			_disc(img, 12.0, 12.0, 3.6, fg)
			_disc(img, 12.0, 12.0, 1.5, bg)
			_rect(img, 6, 7, 7, 2, fg)
			_rect(img, 11, 15, 7, 2, fg)
		"autumn_chill":
			_disc(img, 10.0, 12.0, 4.0, fg)
			_rect(img, 8, 10, 4, 3, acc)
			_rect(img, 10, 15, 1, 4, fg)
			_rect(img, 16, 7, 1, 7, acc)
			_rect(img, 13, 10, 7, 1, acc)
			_px(img, 16, 10, fg)
		_:
			for row in range(6):
				_rect(img, 12 - row, 12 + row, row * 2 + 1, 1, fg if row >= 2 else acc)
			for sp: Vector2i in [Vector2i(7, 7), Vector2i(16, 8), Vector2i(11, 6), Vector2i(17, 13)]:
				_rect(img, sp.x, sp.y, 2, 2, acc)
				_px(img, sp.x, sp.y, fg)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 224×98 时令浮世绘景窗底图（已录/当令为清透矿彩景窗，未遇为沉静古宣拓纸景）
static func showcase_backdrop_texture(mood: String, season_idx: int, lit: bool) -> ImageTexture:
	var s := clampi(season_idx, 0, 3)
	var key := "alm_vista_%s_%d_%d" % [mood, s, 1 if lit else 0]
	if _cache.has(key):
		return _cache[key]

	var img := Image.create(STAGE_W, STAGE_H, false, Image.FORMAT_RGBA8)
	var is_night := mood in ["fireflies", "meteors", "blood_moon", "full_moon", "tanabata", "summer_matsuri", "mid_autumn", "halloween", "new_years_eve", "lantern_night", "starlight_watch"]

	var sky_top := Color("ece4d0")
	var sky_mid := Color("e4dac2")
	var sky_hor := Color("ddd0b4")
	var hill_far := Color("c6b9a0")
	var hill_near := Color("b1a288")

	if lit:
		if is_night:
			sky_top = Color("182338")
			sky_mid = Color("23334e")
			sky_hor = Color("364863")
			hill_far = Color("243146")
			hill_near = Color("1a2434")
			if mood == "blood_moon":
				sky_mid = Color("38232d")
				sky_hor = Color("5c3335")
				hill_far = Color("3a2228")
				hill_near = Color("26171d")
			elif mood == "halloween":
				sky_top = Color("1f192d")
				sky_mid = Color("352745")
				sky_hor = Color("5a3b48")
				hill_far = Color("2c1f35")
				hill_near = Color("1e1626")
			elif mood in ["summer_matsuri", "lantern_night", "new_years_eve"]:
				sky_hor = Color("4f3e44")
		else:
			match s:
				0: # 春：樱霞暖蓝
					sky_top = Color("86aac0")
					sky_mid = Color("c5d4d6")
					sky_hor = Color("f2e2d4")
					hill_far = Color("8a9e9a")
					hill_near = Color("62786a")
				1: # 夏：竹青碧空
					sky_top = Color("6299b8")
					sky_mid = Color("a2c8d2")
					sky_hor = Color("e6ebd8")
					hill_far = Color("6e9688")
					hill_near = Color("4a7360")
				2: # 秋：柿金澄宇
					sky_top = Color("7b9ab2")
					sky_mid = Color("c9c6b4")
					sky_hor = Color("f0d8b2")
					hill_far = Color("9c8168")
					hill_near = Color("7a533c")
				_: # 冬：雪青黛空
					sky_top = Color("7c94ab")
					sky_mid = Color("b7c7d4")
					sky_hor = Color("e6eaee")
					hill_far = Color("7b8e9e")
					hill_near = Color("566878")
			if mood in ["plum_rain", "thunder", "typhoon_transit", "dense_fog", "sleet"]:
				var storm_tint := Color("6e7e88") if mood in ["thunder", "typhoon_transit"] else Color("98a6a4")
				sky_top = sky_top.lerp(storm_tint, 0.56)
				sky_mid = sky_mid.lerp(storm_tint.lightened(0.12), 0.50)
				sky_hor = sky_hor.lerp(Color("d6deda"), 0.45)
			elif mood in ["sakura_blizzard", "hanami"]:
				sky_mid = Color("e6cfd4")
				sky_hor = Color("f8e9e2")
			elif mood in ["bonfire_feast", "autumn_chill"]:
				sky_hor = Color("ecc9a0")
			elif mood in ["frost", "winter_blizzard", "snow", "christmas"]:
				hill_near = hill_near.lerp(Color("d8e2ea"), 0.35)

	# 1. Bokashi 天空渐变 + 柔和和纸纹理抖动
	for y in STAGE_H:
		var v := float(y) / float(STAGE_H - 1)
		var c := sky_top.lerp(sky_mid, smoothstep(0.0, 0.55, v))
		c = c.lerp(sky_hor, smoothstep(0.45, 0.85, v))
		for x in STAGE_W:
			var n := (_hash2(x / 2, y / 2, 19) - 0.5) * 0.018
			img.set_pixel(x, y, Color(clampf(c.r + n, 0.0, 1.0), clampf(c.g + n, 0.0, 1.0), clampf(c.b + n, 0.0, 1.0), 1.0))

	# 2. 夜空星斗 / 特殊天体（仅已录/当令展示）
	if lit:
		if is_night:
			for i in 34:
				var sx := int(_hash2(i, 7, 311) * float(STAGE_W - 12)) + 6
				var sy := int(_hash2(i, 13, 311) * 58.0) + 5
				var br := _hash2(i, 29, 311)
				var sc := Color("fff5d8") if br > 0.6 else Color("c8def5")
				sc.a = 0.40 + br * 0.50
				_px(img, sx, sy, sc)
		if mood == "full_moon" or mood == "mid_autumn":
			_disc(img, 184.0, 24.0, 14.0, Color(0.98, 0.90, 0.64, 0.14))
			_disc(img, 184.0, 24.0, 8.5, Color("f6e3a8"))
			_disc(img, 182.5, 22.5, 5.5, Color("fff7db"))
		elif mood == "blood_moon":
			_disc(img, 184.0, 24.0, 15.0, Color(0.86, 0.30, 0.22, 0.18))
			_disc(img, 184.0, 24.0, 8.5, Color("c44230"))
			_disc(img, 182.5, 22.5, 5.5, Color("e86b4e"))
		elif mood == "rainbow" or mood == "sunshower":
			var rb_cols := [Color("e26658"), Color("e8a654"), Color("e8d66b"), Color("6fb57d"), Color("6297c7")]
			for b_i in rb_cols.size():
				var rad := 68.0 - float(b_i) * 1.8
				var rc: Color = rb_cols[b_i]
				rc.a = 0.44
				for deg_i in range(22, 158):
					var ang := deg_to_rad(float(deg_i))
					var rx := roundi(112.0 - cos(ang) * rad)
					var ry := roundi(78.0 - sin(ang) * rad * 0.78)
					if ry >= 5 and ry < 76:
						_px(img, rx, ry, rc)
		elif mood == "meteors":
			for m_spec in [[42, 16, 14], [164, 14, 18], [148, 28, 10]]:
				var mx := int(m_spec[0])
				var my := int(m_spec[1])
				var ml := int(m_spec[2])
				for k in ml:
					var a := 1.0 - float(k) / float(ml)
					_px(img, mx + k, my - k / 2, Color(1.0, 0.96, 0.82, a * 0.88))
		elif not is_night:
			# 柔和云霞霞带（霞雲）
			var cloud_c := Color(0.99, 0.97, 0.92, 0.32)
			for rib in [[18, 20, 44], [162, 24, 46], [34, 34, 34]]:
				var rx0 := int(rib[0])
				var ry0 := int(rib[1])
				var rw := int(rib[2])
				for dx in rw:
					var fade := sin(PI * float(dx) / float(maxi(1, rw - 1)))
					_px(img, rx0 + dx, ry0, Color(cloud_c.r, cloud_c.g, cloud_c.b, cloud_c.a * fade))
					if fade > 0.5:
						_px(img, rx0 + dx, ry0 + 1, Color(cloud_c.r, cloud_c.g, cloud_c.b, cloud_c.a * fade * 0.55))

	# 3. 远山叠嶂与近景树脊（中央微低以礼让居中 3× 朱印特写）
	for x in STAGE_W:
		var center_dip := exp(-pow((float(x) - 112.0) / 56.0, 2.0)) * 9.0
		var y_far := clampi(roundi(68.0 - sin(float(x) * 0.038 + 0.7) * 8.5 - cos(float(x) * 0.085) * 3.0 + center_dip), 46, STAGE_H - 12)
		for y in range(y_far, STAGE_H):
			var c := hill_far
			if y == y_far and lit:
				c = c.lightened(0.06)
			elif y > STAGE_H - 18:
				c = c.lerp(sky_hor, 0.22)
			_px(img, x, y, c)

	for x in STAGE_W:
		var center_dip := exp(-pow((float(x) - 112.0) / 62.0, 2.0)) * 6.5
		var y_near := clampi(roundi(80.0 - sin(float(x) * 0.045 + 2.1) * 5.2 + center_dip), 64, STAGE_H - 4)
		for y in range(y_near, STAGE_H):
			var c := hill_near
			if lit and (mood in ["snow", "winter_blizzard", "frost", "christmas"] or s == 3) and y <= y_near + 1:
				c = Color("eaf0f4") if not is_night else Color("8fa2b8")
			elif y == y_near:
				c = c.lightened(0.05)
			_px(img, x, y, c)

	# 4. 雾霭柔光（晨雾/浓雾/梅雨）
	if lit and mood in ["mist", "dense_fog", "plum_rain"]:
		var fog_a := 0.34 if mood == "dense_fog" else 0.22
		for y in range(56, STAGE_H):
			var v := float(y - 56) / float(STAGE_H - 56)
			for x in STAGE_W:
				_px(img, x, y, Color(0.93, 0.94, 0.91, fog_a * (0.4 + 0.6 * sin(v * PI))))

	# 5. 内嵌宣纸暗角微压（无外边框线）
	for x in STAGE_W:
		_px(img, x, 0, Color(0.16, 0.12, 0.08, 0.16))
		_px(img, x, STAGE_H - 1, Color(1.0, 0.98, 0.92, 0.32))

	var tex := ImageTexture.create_from_image(img)
	if _cache.size() > 96:
		_cache.clear()
	_cache[key] = tex
	return tex


## 右页「时令景窗 + 居中 3× 朱印特写 + 轻量时令粒子」活态舞台控件
class AlmanacShowcaseStage extends Control:
	signal stage_clicked()

	var entry: Dictionary = {}
	var motion_enabled := true
	var _elapsed := 0.0
	var _pulse := 0.0
	var _hovered := false
	var _backdrop_tex: Texture2D
	var _stamp_tex: Texture2D

	func _init() -> void:
		name = "AlmanacShowcaseStage"
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true
		set_process(false)
		mouse_entered.connect(func():
			_hovered = true
			queue_redraw())
		mouse_exited.connect(func():
			_hovered = false
			queue_redraw())

	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED:
			_sync_process()

	func configure(p_entry: Dictionary, p_backdrop: Texture2D, p_stamp: Texture2D) -> void:
		entry = p_entry
		_backdrop_tex = p_backdrop
		_stamp_tex = p_stamp
		_sync_process()
		queue_redraw()

	func set_motion(enabled: bool) -> void:
		motion_enabled = enabled
		_sync_process()
		queue_redraw()

	func trigger_pulse() -> void:
		_pulse = 1.0
		_sync_process()
		queue_redraw()

	func _sync_process() -> void:
		var lit := bool(entry.get("collected", false)) or bool(entry.get("active", false))
		var active := is_inside_tree() and is_visible_in_tree() and ((motion_enabled and lit) or _pulse > 0.01)
		set_process(active)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			stage_clicked.emit()
			accept_event()

	func _process(delta: float) -> void:
		var dt := minf(delta, 0.05)
		_elapsed += dt
		if _pulse > 0.0:
			_pulse = maxf(0.0, _pulse - dt * 2.2)
		if not motion_enabled and _pulse <= 0.01:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x < 40.0 or s.y < 40.0:
			return
		if _backdrop_tex != null:
			draw_texture_rect(_backdrop_tex, Rect2(Vector2.ZERO, s), false)

		var lit := bool(entry.get("collected", false)) or bool(entry.get("active", false))
		var is_active := bool(entry.get("active", false))
		var is_term := String(entry.get("category", "")) == AlmanacCatalog.CAT_TERMS
		var mood := String(entry.get("mood", ""))

		# 1. 轻量时令粒子（严格在背景与居中印章之间，克制低负担）
		if lit:
			_draw_ambient_particles(s, mood)

		# 2. 居中 3× 朱印展台托底（圆托配节气圆章，方托配天象/锋面/节庆方印）
		var cx := floorf(s.x * 0.5)
		var cy := floorf(s.y * 0.5)
		var float_y := sin(_elapsed * 1.9) * 1.5 if (motion_enabled and lit) else 0.0
		var stamp_sz := 72.0 # 24×24 @ 3× 严格整数像素倍
		var pulse_extra := _pulse * 6.0

		if lit:
			# 柔和光晕与轻压投影，让 3× 像素朱印清晰浮于景窗之上
			var glow_col := Color("d9a848", 0.24 + _pulse * 0.26) if is_active else Color(1.0, 0.97, 0.90, 0.16 + _pulse * 0.22)
			if is_term:
				draw_circle(Vector2(cx, cy + float_y + 3.0), 42.0, Color(0.08, 0.06, 0.04, 0.22))
				draw_circle(Vector2(cx, cy + float_y), 44.0 + pulse_extra, glow_col)
				draw_circle(Vector2(cx, cy + float_y), 39.0, Color("fbf5e6", 0.94))
			else:
				var pad := 43.0
				draw_rect(Rect2(cx - pad, cy + float_y - pad + 4.0, pad * 2.0, pad * 2.0), Color(0.08, 0.06, 0.04, 0.22))
				if _pulse > 0.01 or is_active:
					draw_rect(Rect2(cx - pad - 3.0 - pulse_extra * 0.5, cy + float_y - pad - 3.0 - pulse_extra * 0.5, (pad + 3.0) * 2.0 + pulse_extra, (pad + 3.0) * 2.0 + pulse_extra), glow_col)
				draw_rect(Rect2(cx - pad, cy + float_y - pad, pad * 2.0, pad * 2.0), Color("fbf5e6", 0.94))
				draw_rect(Rect2(cx - pad + 2.0, cy + float_y - pad, pad * 2.0 - 4.0, 1.5), Color(1.0, 0.99, 0.96, 0.85))
		else:
			# 未遇：宣纸盲压凹印底座
			if is_term:
				draw_circle(Vector2(cx, cy), 40.0, Color(0.46, 0.38, 0.28, 0.10))
			else:
				draw_rect(Rect2(cx - 42.0, cy - 42.0, 84.0, 84.0), Color(0.46, 0.38, 0.28, 0.09))

		if _stamp_tex != null:
			var dst := Rect2(floorf(cx - stamp_sz * 0.5), floorf(cy + float_y - stamp_sz * 0.5), stamp_sz, stamp_sz)
			var tint := Color.WHITE if lit else Color(0.84, 0.77, 0.66, 0.70)
			draw_texture_rect(_stamp_tex, dst, false, tint)

		# 悬停顶部极轻受光沿
		if _hovered:
			draw_rect(Rect2(14.0, 0.0, s.x - 28.0, 1.5), Color(1.0, 0.97, 0.88, 0.45))

	func _draw_ambient_particles(s: Vector2, mood: String) -> void:
		var t := _elapsed
		if mood == "fireflies" or mood == "lantern_night" or mood == "bonfire_feast":
			var col := Color("f5e276") if mood == "fireflies" else Color("f7b85a")
			for i in 12:
				var px := fposmod(float(i * 41 + 19) + sin(t * 0.8 + float(i)) * 12.0, s.x - 16.0) + 8.0
				var py := fposmod(float(i * 23 + 17) - (t * (10.0 if mood == "lantern_night" else 4.0)) + cos(t + float(i)) * 6.0, s.y - 16.0) + 8.0
				var a := 0.38 + 0.48 * (0.5 + 0.5 * sin(t * 2.6 + float(i) * 1.7))
				draw_rect(Rect2(floorf(px), floorf(py), 2.0, 2.0), Color(col.r, col.g, col.b, a))
		elif mood in ["sakura_blizzard", "hanami", "season_0"]:
			for i in 14:
				var px := fposmod(float(i * 37) + t * 18.0 + sin(t + float(i)) * 8.0, s.x)
				var py := fposmod(float(i * 19) + t * 14.0, s.y)
				draw_rect(Rect2(floorf(px), floorf(py), 3.0, 2.0), Color("f5c0ce", 0.68))
		elif mood in ["snow", "winter_blizzard", "frost", "christmas", "season_3"]:
			for i in 18:
				var px := fposmod(float(i * 29) + sin(t * 1.1 + float(i)) * 6.0, s.x)
				var py := fposmod(float(i * 17) + t * 16.0, s.y)
				draw_rect(Rect2(floorf(px), floorf(py), 2.0, 2.0), Color(0.96, 0.98, 1.0, 0.72))
		elif mood in ["plum_rain", "thunder", "typhoon_transit", "sunshower", "sleet"]:
			var slant := 12.0 if mood == "typhoon_transit" else 5.0
			var rcol := Color(0.96, 0.90, 0.66, 0.44) if mood == "sunshower" else Color(0.84, 0.92, 0.96, 0.44)
			for i in 16:
				var px := fposmod(float(i * 31) - t * slant * 3.0, s.x)
				var py := fposmod(float(i * 23) + t * 62.0, s.y)
				draw_line(Vector2(floorf(px), floorf(py)), Vector2(floorf(px - slant * 0.35), floorf(py + 7.0)), rcol, 1.0)
		elif mood in ["autumn_chill", "season_2"]:
			for i in 10:
				var px := fposmod(float(i * 47) + t * 14.0, s.x)
				var py := fposmod(float(i * 21) + t * 11.0 + sin(t + float(i)) * 4.0, s.y)
				draw_rect(Rect2(floorf(px), floorf(py), 3.0, 2.0), Color("d67438", 0.62))
		else:
			# 晴光微尘（极轻盈暖金浮光）
			for i in 8:
				var px := fposmod(float(i * 53 + 22) + sin(t * 0.5 + float(i)) * 8.0, s.x - 16.0) + 8.0
				var py := fposmod(float(i * 29 + 14) + cos(t * 0.4 + float(i)) * 5.0, s.y - 16.0) + 8.0
				draw_rect(Rect2(floorf(px), floorf(py), 2.0, 2.0), Color(1.0, 0.96, 0.84, 0.34))
