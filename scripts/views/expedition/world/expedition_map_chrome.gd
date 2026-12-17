extends RefCounted
class_name ExpeditionMapChrome
## 远征舆图专属像素纹章与军旗图章生成器（零外部图片依赖，整数倍近邻采样）。
## 包含：十章地域风貌像素章印（18×18）、前沿红旗小标（12×12）与双队军旗徽章（22×22）。

const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
const Biomes = preload("res://scripts/views/expedition/world/expedition_biomes.gd")

static var _crest_cache: Dictionary = {}
static var _team_cache: Dictionary = {}
static var _frontier_cache: Dictionary = {}


static func _hline(img: Image, x0: int, x1: int, y: int, col: Color) -> void:
	for px in range(mini(x0, x1), maxi(x0, x1) + 1):
		PixelPainter.pixel(img, px, y, col)


static func _vline(img: Image, x: int, y0: int, y1: int, col: Color) -> void:
	for py in range(mini(y0, y1), maxi(y0, y1) + 1):
		PixelPainter.pixel(img, x, py, col)


static func region_colors(region_index: int) -> Dictionary:
	var cat := Biomes.catalogue()
	if cat.is_empty():
		return {
			"sky_top": Color("8fa6a8"),
			"sky_bot": Color("c4ccba"),
			"hill": Color("7d8e81"),
			"deep": Color("454d49"),
		}
	var entry: Dictionary = cat[maxi(0, region_index) % cat.size()]
	var sky: Array = entry.get("sky", ["8fa6a8", "c4ccba"])
	var pal: Array = entry.get("palette", ["7d8e81", "92947b", "454d49"])
	return {
		"sky_top": Color(str(sky[0])) if sky.size() > 0 else Color("8fa6a8"),
		"sky_bot": Color(str(sky[1])) if sky.size() > 1 else Color("c4ccba"),
		"hill": Color(str(pal[0])) if pal.size() > 0 else Color("7d8e81"),
		"mid": Color(str(pal[1])) if pal.size() > 1 else Color("92947b"),
		"deep": Color(str(pal[2])) if pal.size() > 2 else Color("454d49"),
	}


## 18×18 像素十章山川风貌微缩章印（用于左上角卷签与展开十章画卷印谱）。
static func region_crest_texture(region_index: int, unlocked := true) -> ImageTexture:
	var idx := maxi(0, region_index) % Biomes.catalogue().size()
	var key := "%d_%d" % [idx, 1 if unlocked else 0]
	if _crest_cache.has(key):
		return _crest_cache[key]
	var W := 18
	var H := 18
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cols := region_colors(idx)
	var sky_t: Color = cols.sky_top
	var sky_b: Color = cols.sky_bot
	var hill: Color = cols.hill
	var deep: Color = cols.deep
	if not unlocked:
		sky_t = Color("c9c0ad")
		sky_b = Color("dfd6c2")
		hill = Color("a69b88")
		deep = Color("7b7060")

	# 圆角和纸山川微缩地景底色（1px 圆切角，无外线框）
	for y in H:
		var t := float(y) / float(H - 1)
		var bg := sky_t.lerp(sky_b, clampf(t * 1.25, 0.0, 1.0))
		for x in W:
			if (x == 0 or x == W - 1) and (y == 0 or y == H - 1):
				continue
			if y >= 13:
				PixelPainter.pixel(img, x, y, hill.lerp(deep, 0.25 if y < 15 else 0.55))
			elif y == 12 and (x % 3 != 1):
				PixelPainter.pixel(img, x, y, hill)
			else:
				PixelPainter.pixel(img, x, y, bg)
	# 顶部淡云光
	_hline(img, 2, 15, 1, sky_b.lightened(0.20))

	var ink := deep.darkened(0.28) if unlocked else Color("6e6456")
	var accent := Color("b63826") if unlocked else Color("8b7f6c")
	var gold := Color("e2bc6b") if unlocked else Color("b4a894")
	var mist := Color("f4ecd8") if unlocked else Color("e5dcc8")

	match idx:
		0:
			# 风语林地：朱红鸟居 + 飘枫
			_hline(img, 3, 14, 5, accent)
			_hline(img, 4, 13, 6, accent.darkened(0.15))
			_hline(img, 4, 13, 8, accent)
			_vline(img, 6, 6, 13, accent)
			_vline(img, 11, 6, 13, accent)
			PixelPainter.pixel(img, 6, 13, ink); PixelPainter.pixel(img, 11, 13, ink)
			PixelPainter.pixel(img, 8, 7, ink); PixelPainter.pixel(img, 9, 7, ink)
			PixelPainter.pixel(img, 14, 9, Color("d45a34") if unlocked else ink)
			PixelPainter.pixel(img, 3, 10, Color("d45a34") if unlocked else ink)
		1:
			# 琥珀荒原：落日 + 琥珀断岩
			PixelPainter.rect(img, 11, 3, 4, 4, gold)
			PixelPainter.pixel(img, 12, 4, mist)
			for x in range(3, 12):
				var top_y := 13 - mini(6, mini(x - 2, 12 - x) + 1)
				_vline(img, x, top_y, 13, Color("b48448") if unlocked else hill)
			_vline(img, 6, 7, 13, Color("d3a664") if unlocked else mist)
			_vline(img, 9, 8, 13, ink)
		2:
			# 暮色遗迹：残月 + 三重石塔
			PixelPainter.rect(img, 12, 3, 3, 3, gold)
			PixelPainter.pixel(img, 13, 3, sky_t); PixelPainter.pixel(img, 14, 4, sky_t)
			_hline(img, 5, 11, 12, ink)
			PixelPainter.rect(img, 6, 9, 5, 3, Color("6c6b78") if unlocked else hill)
			_hline(img, 4, 12, 9, ink)
			PixelPainter.rect(img, 7, 6, 3, 3, Color("858394") if unlocked else mist)
			_hline(img, 5, 11, 6, ink)
			PixelPainter.pixel(img, 8, 4, ink); PixelPainter.pixel(img, 8, 5, ink)
		3:
			# 苍苇泽地：摇曳芦苇 + 水波纹
			for rx in [5, 8, 12]:
				_vline(img, rx, 6, 13, Color("3c5947") if unlocked else ink)
				PixelPainter.pixel(img, rx + 1, 5, Color("c7b383") if unlocked else mist)
				PixelPainter.pixel(img, rx + 1, 6, Color("b39a68") if unlocked else ink)
			_hline(img, 3, 7, 14, mist)
			_hline(img, 9, 14, 15, mist)
		4:
			# 幽菌岩窟：荧青大菇 + 孢子点
			PixelPainter.rect(img, 8, 9, 2, 5, mist)
			_hline(img, 5, 12, 8, Color("3b8274") if unlocked else ink)
			_hline(img, 4, 13, 7, Color("4fa38f") if unlocked else hill)
			_hline(img, 6, 11, 6, Color("72c7b1") if unlocked else mist)
			PixelPainter.pixel(img, 7, 7, mist); PixelPainter.pixel(img, 10, 7, mist)
			PixelPainter.pixel(img, 4, 4, gold); PixelPainter.pixel(img, 13, 5, gold); PixelPainter.pixel(img, 14, 10, gold)
		5:
			# 苍晶深窟：棱晶簇
			var c_hi := Color("8ad0e8") if unlocked else mist
			var c_mid := Color("4f89a8") if unlocked else hill
			PixelPainter.rect(img, 7, 5, 4, 9, c_mid)
			_vline(img, 8, 4, 13, c_hi)
			PixelPainter.pixel(img, 9, 4, c_hi)
			PixelPainter.rect(img, 4, 8, 3, 6, c_mid.darkened(0.15))
			_vline(img, 5, 7, 13, c_hi)
			PixelPainter.rect(img, 11, 7, 3, 7, c_mid.darkened(0.15))
			_vline(img, 12, 6, 13, c_hi)
		6:
			# 霜枝寒林：覆雪苍松
			var pine := Color("3b5752") if unlocked else ink
			_vline(img, 8, 11, 14, ink); _vline(img, 9, 11, 14, ink)
			_hline(img, 4, 13, 11, pine); _hline(img, 5, 12, 10, mist)
			_hline(img, 5, 12, 9, pine); _hline(img, 6, 11, 8, mist)
			_hline(img, 6, 11, 7, pine); _hline(img, 7, 10, 6, mist)
			_hline(img, 7, 10, 5, pine); PixelPainter.pixel(img, 8, 4, mist); PixelPainter.pixel(img, 9, 4, mist)
		7:
			# 寂雪群岭：双峰雪山
			var peak := Color("596e7a") if unlocked else ink
			for y in range(5, 14):
				var half := y - 4
				_hline(img, maxi(2, 7 - half), mini(12, 7 + half), y, mist if y <= 8 else peak)
			for y in range(7, 14):
				var half2 := y - 6
				_hline(img, maxi(8, 13 - half2), mini(15, 13 + half2), y, mist if y <= 9 else peak.darkened(0.12))
		8:
			# 玄岩裂谷：玄武绝壁 + 熔岩裂隙
			var rock := Color("3b3c3f") if unlocked else ink
			var lava := Color("e46a32") if unlocked else mist
			PixelPainter.rect(img, 2, 5, 5, 9, rock)
			PixelPainter.rect(img, 11, 5, 5, 9, rock)
			_vline(img, 8, 6, 14, lava)
			_vline(img, 9, 7, 14, gold)
			PixelPainter.pixel(img, 7, 11, lava); PixelPainter.pixel(img, 10, 9, lava)
			PixelPainter.pixel(img, 8, 4, gold); PixelPainter.pixel(img, 10, 5, lava)
		9:
			# 灰烬古垒：古堡雉堞 + 余烬火光
			var stone := Color("494a4c") if unlocked else ink
			PixelPainter.rect(img, 4, 7, 10, 7, stone)
			PixelPainter.rect(img, 4, 5, 2, 2, stone)
			PixelPainter.rect(img, 8, 5, 2, 2, stone)
			PixelPainter.rect(img, 12, 5, 2, 2, stone)
			PixelPainter.rect(img, 7, 10, 4, 4, ink)
			PixelPainter.rect(img, 8, 11, 2, 3, Color("d9552d") if unlocked else mist)
			PixelPainter.pixel(img, 9, 11, gold)
			PixelPainter.pixel(img, 5, 3, Color("d9552d") if unlocked else mist)
			PixelPainter.pixel(img, 13, 3, gold)

	var tex := ImageTexture.create_from_image(img)
	_crest_cache[key] = tex
	return tex


## 12×12 前沿朱旗像素小标（清晰直觉，用于左上角「前沿」定位钮）。
static func frontier_flag_texture(active := true) -> ImageTexture:
	var key := "1" if active else "0"
	if _frontier_cache.has(key):
		return _frontier_cache[key]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pole := Color("4f3c2a") if active else Color("857662")
	var flag := Color("b43625") if active else Color("998a74")
	var hi := Color("e49a6b") if active else Color("bfb29c")
	_vline(img, 3, 2, 10, pole)
	PixelPainter.pixel(img, 3, 1, Color("c9a45c") if active else pole)
	PixelPainter.rect(img, 4, 2, 6, 5, flag)
	PixelPainter.pixel(img, 10, 3, flag); PixelPainter.pixel(img, 10, 4, flag)
	PixelPainter.pixel(img, 9, 6, Color(0, 0, 0, 0))
	_hline(img, 4, 8, 3, hi)
	_hline(img, 2, 4, 10, pole)
	var tex := ImageTexture.create_from_image(img)
	_frontier_cache[key] = tex
	return tex


## 22×22 双队武士军旗/指物像素图章：
## 甲队为朱红方旗，乙队为靛金燕尾旗。
static func team_banner_color(team_index: int) -> Color:
	return Color("b33526") if team_index == 0 else Color("2e5673")


static func _banner_rect(image: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	var scale := image.get_width() / 22.0
	var start := Vector2i((Vector2(x, y) * scale).round())
	var end := Vector2i((Vector2(x + width, y + height) * scale).round())
	image.fill_rect(Rect2i(start, (end - start).max(Vector2i.ONE)), color)


static func team_banner_texture(team_index: int, active: bool, size_px := 22) -> ImageTexture:
	var key := Vector3i(team_index, int(active), size_px)
	if _team_cache.has(key):
		return _team_cache[key]
	var img := Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var pole := Color("3d2b1c") if active else Color("776550")
	var pole_hi := Color("694e35") if active else Color("94836c")
	var finial := Color("d9b25f") if active else Color("a9987e")

	if team_index == 0:
		# 甲队：朱红方旗
		var body := team_banner_color(team_index) if active else Color("9e8a73")
		var shade := Color("882419") if active else Color("83715c")
		var hi := Color("d45b44") if active else Color("b4a28b")
		var crest := Color("faf2df") if active else Color("efe6d2")

		# 旗杆与横挑杆
		_banner_rect(img, 5, 3, 1, 17, pole)
		_banner_rect(img, 6, 4, 1, 16, pole_hi)
		_banner_rect(img, 4, 19, 4, 1, pole)
		_banner_rect(img, 5, 1, 2, 2, finial)
		_banner_rect(img, 6, 4, 12, 1, pole)

		# 主旗布面（微微飘逸的像素边缘）
		_banner_rect(img, 7, 5, 10, 11, body)
		_banner_rect(img, 17, 6, 1, 10, shade)
		_banner_rect(img, 7, 15, 10, 1, shade)
		_banner_rect(img, 7, 5, 10, 1, hi)
		# 挂绳耳扣
		_banner_rect(img, 8, 4, 1, 1, finial); _banner_rect(img, 12, 4, 1, 1, finial); _banner_rect(img, 16, 4, 1, 1, finial)

		# 「甲」的中竖伸出外框底部。
		_banner_rect(img, 9, 7, 1, 5, crest)
		_banner_rect(img, 15, 7, 1, 5, crest)
		_banner_rect(img, 9, 7, 7, 1, crest)
		_banner_rect(img, 9, 9, 7, 1, crest)
		_banner_rect(img, 9, 11, 7, 1, crest)
		_banner_rect(img, 12, 7, 1, 7, crest)
	else:
		# 乙队：靛金燕尾旗
		var body := team_banner_color(team_index) if active else Color("8b877c")
		var shade := Color("1f3c54") if active else Color("737065")
		var hi := Color("4c7b9b") if active else Color("a39f93")
		var crest := Color("f3dca4") if active else Color("ece4d2")

		# 旗杆与横挑杆
		_banner_rect(img, 5, 3, 1, 17, pole)
		_banner_rect(img, 6, 4, 1, 16, pole_hi)
		_banner_rect(img, 4, 19, 4, 1, pole)
		_banner_rect(img, 5, 1, 2, 2, finial)
		_banner_rect(img, 6, 4, 12, 1, pole)

		# 燕尾旗面（下方 V 形缺口）
		_banner_rect(img, 7, 5, 10, 9, body)
		_banner_rect(img, 17, 6, 1, 9, shade)
		_banner_rect(img, 7, 5, 10, 1, hi)
		# 左侧燕尾
		_banner_rect(img, 7, 14, 4, 2, body)
		_banner_rect(img, 7, 16, 2, 1, shade)
		# 右侧燕尾
		_banner_rect(img, 13, 14, 4, 2, body)
		_banner_rect(img, 15, 16, 2, 1, shade)
		# 挂绳耳扣
		_banner_rect(img, 8, 4, 1, 1, finial); _banner_rect(img, 12, 4, 1, 1, finial); _banner_rect(img, 16, 4, 1, 1, finial)

		# 「乙」的折笔从上横向左下，末端向上收钩。
		_banner_rect(img, 9, 7, 7, 1, crest)
		_banner_rect(img, 13, 8, 2, 1, crest)
		_banner_rect(img, 12, 9, 2, 1, crest)
		_banner_rect(img, 11, 10, 2, 1, crest)
		_banner_rect(img, 10, 11, 1, 2, crest)
		_banner_rect(img, 10, 12, 6, 1, crest)
		_banner_rect(img, 15, 11, 1, 2, crest)

	var tex := ImageTexture.create_from_image(img)
	_team_cache[key] = tex
	return tex


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_crest_cache.clear()
	_team_cache.clear()
	_frontier_cache.clear()
