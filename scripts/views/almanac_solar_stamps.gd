extends RefCounted
## 二十四节气专属 24×24 圆形和纹木版画物候像素章（「天圆地方」：圆形节气章与方形天象/节庆御朱印相映）。
## 全程整数像素 NEAREST 近邻采样，一节一画，已历着四季矿彩与版画纸齿肌理，未历呈古宣盲压凹印，当令落朱砂金环。

static var _cache: Dictionary = {}

const SEASON_RING_COLORS := [
	Color("a64253"), # 春 · 梅茜
	Color("396b4d"), # 夏 · 竹青
	Color("b05a28"), # 秋 · 柿赭
	Color("3e6282"), # 冬 · 黛蓝
]
const CURRENT_RING_COLOR := Color("9e3b2b")
const CURRENT_GOLD_GLINT := Color("d9a848")


static func _px(img: Image, x: int, y: int, col: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if col.a <= 0.0:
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


static func _line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	var cx := x0
	var cy := y0
	while true:
		_px(img, cx, cy, col)
		if cx == x1 and cy == y1:
			break
		var e2 := err * 2
		if e2 > -dy:
			err -= dy
			cx += sx
		if e2 < dx:
			err += dx
			cy += sy


static func _hash2(x: int, y: int, seed_val: int) -> float:
	var h := posmod(hash(Vector3i(x, y, seed_val)), 10000)
	return float(h) / 10000.0


## 16×16 精致和风折页签小徽：is_terms = true 为圆形四季节气微章，false 为方形御朱印微章
static func mini_icon_texture(term_index: int, is_terms := true) -> ImageTexture:
	var idx := clampi(term_index, 0, 23)
	var s_idx := idx / 6
	var key := "mini_%d_%d" % [1 if is_terms else 0, s_idx]
	if _cache.has(key):
		return _cache[key]

	var W := 16
	var H := 16
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ring_col: Color = SEASON_RING_COLORS[s_idx]
	var seal_red := Color("9e3b2b")
	var gold := Color("d9a848")
	var paper := Color("fbf4e4")

	if is_terms:
		# 圆形节气微章（外环四季色 + 内心季节物候微纹：梅/荷/枫/雪）
		for y in H:
			for x in W:
				var d := Vector2(float(x) + 0.5 - 8.0, float(y) + 0.5 - 8.0).length()
				if d <= 7.2 and d >= 5.7:
					_px(img, x, y, ring_col)
				elif d < 5.7:
					_px(img, x, y, paper)
		match s_idx:
			0: # 春：五瓣红梅
				for pt in [Vector2i(8, 5), Vector2i(10, 7), Vector2i(9, 10), Vector2i(6, 10), Vector2i(5, 7)]:
					_rect(img, pt.x, pt.y, 2, 2, Color("c45468"))
				_rect(img, 7, 7, 2, 2, gold)
			1: # 夏：翠竹团扇 / 晴阳
				_disc(img, 8.0, 7.5, 3.2, Color("48845d"))
				_px(img, 7, 6, Color("a6d29c"))
				_rect(img, 7, 10, 2, 3, Color("6e4e35"))
			2: # 秋：红枫 / 柿月
				_disc(img, 8.0, 8.0, 2.8, Color("c8612b"))
				_px(img, 7, 6, Color("f0b464"))
				_rect(img, 7, 4, 2, 1, Color("4b6b45"))
			_: # 冬：六出雪晶
				_line(img, 8, 4, 8, 12, Color("4a7a9e"))
				_line(img, 4, 8, 12, 8, Color("4a7a9e"))
				_line(img, 5, 5, 11, 11, Color("7baac9"))
				_line(img, 11, 5, 5, 11, Color("7baac9"))
				_px(img, 8, 8, paper)
	else:
		# 方形御朱印微章（用于节气页返回风物节庆页签）
		_rect(img, 2, 2, 12, 12, paper)
		for i in range(2, 14):
			_px(img, i, 2, seal_red)
			_px(img, i, 13, seal_red)
			_px(img, 2, i, seal_red)
			_px(img, 13, i, seal_red)
		# 微型朱色鸟居纹
		_rect(img, 4, 5, 8, 1, seal_red)
		_rect(img, 5, 7, 6, 1, seal_red)
		_rect(img, 5, 5, 1, 6, seal_red)
		_rect(img, 10, 5, 1, 6, seal_red)
		_px(img, 8, 6, gold)

	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## 24×24 圆形二十四节气物候像素章（一节一画）
static func stamp_texture(term_index: int, collected: bool, is_current := false) -> ImageTexture:
	var idx := clampi(term_index, 0, 23)
	var lit := collected or is_current
	var key := "solar_%d_%d_%d" % [idx, 1 if lit else 0, 1 if is_current else 0]
	if _cache.has(key):
		return _cache[key]

	var W := 24
	var H := 24
	var mask := Image.create(W, H, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 0))

	var s_idx := idx / 6
	var ring_col: Color = CURRENT_RING_COLOR if is_current else SEASON_RING_COLORS[s_idx]

	# 1. 手刻圆形和纹印环（外径 10.7，与方形天象/节庆印形成「天圆地方」形态呼应，含微刻断口）
	for y in H:
		for x in W:
			var d := Vector2(float(x) + 0.5 - 12.0, float(y) + 0.5 - 12.0).length()
			if d <= 11.1 and d >= 9.75:
				if _hash2(x, y, 409 + idx * 13) > 0.10:
					_px(mask, x, y, ring_col)
			elif is_current and d <= 9.6 and d >= 8.75:
				# 当令节气额外落一道极克制的金箔内圈微光
				if ((x + y) & 1) == 0:
					_px(mask, x, y, CURRENT_GOLD_GLINT)

	# 2. 二十四节气专属矿彩物候像素画（全在圆环内径 <= 8.6 内构图）
	var c_ink := Color("3b2f26")
	var c_wood := Color("694c36")
	var c_seal := Color("a83f2e")
	var c_pink := Color("cf6a7d")
	var c_pink_hi := Color("f0b4be")
	var c_leaf := Color("4b7a53")
	var c_leaf_hi := Color("7fa872")
	var c_gold := Color("cf9838")
	var c_gold_hi := Color("f2d784")
	var c_sky := Color("5586a6")
	var c_ice := Color("7cb0c9")
	var c_ice_hi := Color("dff2f8")
	var c_amber := Color("c96a2e")
	var c_paper := Color("f8f1e1")

	match idx:
		0: # 立春：红梅初绽
			_line(mask, 5, 17, 16, 8, c_wood)
			_line(mask, 11, 12, 17, 13, c_wood)
			for f in [Vector2i(9, 10), Vector2i(14, 8), Vector2i(16, 13), Vector2i(7, 14)]:
				_disc(mask, float(f.x), float(f.y), 1.8, c_pink)
				_px(mask, f.x, f.y, c_gold_hi)
			_px(mask, 12, 16, c_ice)
		1: # 雨水：细雨润芽
			for r in [[7, 6], [11, 5], [15, 6], [9, 10], [14, 10]]:
				_line(mask, int(r[0]), int(r[1]), int(r[0]) - 1, int(r[1]) + 2, c_sky)
			_rect(mask, 6, 17, 12, 2, c_wood)
			_line(mask, 12, 17, 12, 13, c_leaf)
			_rect(mask, 9, 13, 3, 2, c_leaf_hi)
			_rect(mask, 13, 12, 3, 2, c_leaf)
		2: # 惊蛰：春雷桃花
			# 金色春雷折电
			_line(mask, 12, 5, 9, 11, c_gold)
			_line(mask, 9, 11, 13, 11, c_gold_hi)
			_line(mask, 13, 11, 10, 17, c_gold)
			# 两朵粉桃
			_disc(mask, 16.5, 14.0, 2.0, c_pink)
			_px(mask, 16, 14, c_pink_hi)
			_disc(mask, 7.5, 15.0, 1.5, c_pink)
		3: # 春分：昼夜均分（红日弦月 + 振翅玄鸟）
			_disc(mask, 8.2, 9.0, 2.3, c_seal)
			_px(mask, 7, 8, c_gold_hi)
			# 弯弯上弦月（逐像素镂空，避免变成圆点）
			for my in range(6, 13):
				for mx in range(13, 19):
					var d_out := Vector2(float(mx) + 0.5 - 15.2, float(my) + 0.5 - 9.0).length()
					var d_cut := Vector2(float(mx) + 0.5 - 16.6, float(my) + 0.5 - 8.4).length()
					if d_out <= 2.4 and d_cut > 1.85:
						_px(mask, mx, my, c_gold)
			# 掠空展翅玄鸟（优雅双翼 + 燕尾）
			_line(mask, 6, 14, 11, 16, c_ink)
			_line(mask, 13, 16, 18, 13, c_ink)
			_rect(mask, 10, 15, 4, 2, c_ink)
			_line(mask, 11, 17, 9, 18, c_ink)
			_line(mask, 13, 17, 15, 18, c_ink)
		4: # 清明：纸鸢飘摇
			# 菱形彩鸢
			_line(mask, 12, 5, 16, 9, c_seal)
			_line(mask, 16, 9, 12, 13, c_seal)
			_line(mask, 12, 13, 8, 9, c_seal)
			_line(mask, 8, 9, 12, 5, c_seal)
			_rect(mask, 10, 8, 4, 3, c_gold_hi)
			_line(mask, 12, 6, 12, 12, c_wood)
			_line(mask, 9, 9, 15, 9, c_wood)
			# 飘带
			_line(mask, 12, 13, 14, 16, c_sky)
			_line(mask, 14, 16, 11, 19, c_pink)
		5: # 谷雨：春茶甘霖
			# 青瓷茶盏
			_rect(mask, 7, 13, 10, 5, c_leaf)
			_rect(mask, 8, 13, 8, 1, c_leaf_hi)
			_rect(mask, 8, 18, 8, 1, c_ink)
			# 袅袅茶烟与两片新芽
			_line(mask, 10, 11, 11, 7, c_ice)
			_line(mask, 14, 11, 13, 6, c_ice)
			_rect(mask, 6, 9, 2, 2, c_leaf_hi)
			_rect(mask, 16, 9, 2, 2, c_leaf_hi)
		6: # 立夏：玻璃风铃
			_line(mask, 12, 4, 12, 6, c_ink)
			_disc(mask, 12.0, 9.0, 3.2, c_sky)
			_rect(mask, 9, 10, 6, 2, c_ice_hi)
			_px(mask, 10, 8, c_paper)
			# 朱色风铃短册
			_line(mask, 12, 12, 12, 14, c_ink)
			_rect(mask, 11, 14, 3, 5, c_seal)
			_px(mask, 12, 15, c_gold_hi)
		7: # 小满：金黄麦穗
			_line(mask, 12, 19, 12, 6, c_gold)
			for ry in [7, 10, 13]:
				_rect(mask, 9, ry, 2, 2, c_gold_hi)
				_rect(mask, 13, ry + 1, 2, 2, c_gold)
			_line(mask, 12, 17, 8, 14, c_leaf)
			_line(mask, 12, 17, 16, 14, c_leaf)
		8: # 芒种：青梅时雨
			_line(mask, 6, 9, 17, 8, c_wood)
			_disc(mask, 10.0, 12.5, 2.4, c_leaf)
			_px(mask, 9, 11, c_leaf_hi)
			_disc(mask, 15.0, 13.5, 2.2, c_leaf_hi)
			_px(mask, 14, 12, c_paper)
			# 时雨斜线
			_line(mask, 7, 15, 6, 17, c_sky)
			_line(mask, 12, 16, 11, 18, c_sky)
			_line(mask, 17, 16, 16, 18, c_sky)
		9: # 夏至：烈阳和风团扇
			_disc(mask, 12.0, 10.0, 3.8, c_seal)
			_disc(mask, 12.0, 9.5, 2.2, c_gold_hi)
			_rect(mask, 11, 14, 2, 5, c_wood)
			_line(mask, 12, 14, 9, 12, c_wood)
			_line(mask, 12, 14, 15, 12, c_wood)
			_line(mask, 10, 13, 14, 13, c_wood)
		10: # 小暑：碧荷粉莲
			# 碧绿荷叶
			_rect(mask, 6, 15, 12, 3, c_leaf)
			_rect(mask, 8, 14, 8, 1, c_leaf_hi)
			# 粉荷花瓣
			_rect(mask, 11, 8, 2, 6, c_pink)
			_rect(mask, 9, 10, 2, 4, c_pink_hi)
			_rect(mask, 13, 10, 2, 4, c_pink_hi)
			_rect(mask, 7, 12, 2, 2, c_pink)
			_rect(mask, 15, 12, 2, 2, c_pink)
		11: # 大暑：腐草为萤
			# 夏夜芦苇与点点流萤
			_line(mask, 7, 19, 8, 11, c_leaf)
			_line(mask, 11, 19, 12, 12, c_leaf)
			_line(mask, 16, 19, 15, 11, c_leaf)
			for fp in [Vector2i(8, 8), Vector2i(14, 7), Vector2i(11, 10), Vector2i(16, 13), Vector2i(7, 13)]:
				_px(mask, fp.x, fp.y, c_gold_hi)
				_px(mask, fp.x + 1, fp.y, c_gold)
		12: # 立秋：一叶知秋（斜飘银杏金叶 + 清风弧）
			# 银杏扇形金叶
			_line(mask, 11, 15, 8, 9, c_amber)
			_line(mask, 11, 15, 16, 9, c_amber)
			_disc(mask, 12.0, 10.0, 3.2, c_gold)
			_disc(mask, 11.5, 9.5, 2.0, c_gold_hi)
			mask.set_pixel(12, 7, Color(0, 0, 0, 0))
			mask.set_pixel(12, 8, Color(0, 0, 0, 0))
			_line(mask, 11, 15, 13, 18, c_wood)
			# 凉风微弧
			_line(mask, 6, 16, 9, 16, c_sky)
			_line(mask, 15, 16, 18, 15, c_sky)
		13: # 处暑：秋鹰搏空
			# 展翅高飞之鹰 + 远山
			_line(mask, 6, 9, 11, 11, c_ink)
			_line(mask, 12, 11, 18, 8, c_ink)
			_rect(mask, 10, 10, 4, 2, c_wood)
			_line(mask, 5, 17, 10, 14, c_amber)
			_line(mask, 10, 14, 15, 16, c_amber)
			_line(mask, 15, 16, 19, 14, c_amber)
		14: # 白露：晨露凝苇
			_line(mask, 6, 18, 16, 10, c_leaf)
			_line(mask, 10, 18, 17, 14, c_leaf_hi)
			# 晶莹白露水滴
			_disc(mask, 11.5, 10.5, 2.6, c_ice)
			_px(mask, 11, 7, c_ice)
			_px(mask, 10, 9, c_ice_hi)
			_px(mask, 11, 10, c_paper)
		15: # 秋分：红柿映月
			_disc(mask, 15.0, 8.5, 2.5, c_gold_hi)
			_disc(mask, 10.5, 14.0, 3.6, c_amber)
			_px(mask, 9, 12, c_gold_hi)
			_rect(mask, 9, 10, 3, 1, c_leaf)
			_px(mask, 10, 9, c_wood)
		16: # 寒露：秋日黄菊
			for pt in [Vector2i(12, 7), Vector2i(15, 9), Vector2i(16, 12), Vector2i(14, 15), Vector2i(10, 15), Vector2i(8, 12), Vector2i(9, 9)]:
				_disc(mask, float(pt.x), float(pt.y), 1.4, c_gold)
			_disc(mask, 12.0, 11.5, 2.2, c_gold_hi)
			_px(mask, 12, 11, c_amber)
			_line(mask, 12, 15, 12, 19, c_leaf)
		17: # 霜降：霜叶红枫
			_line(mask, 12, 18, 12, 7, c_seal)
			_line(mask, 12, 14, 7, 10, c_seal)
			_line(mask, 12, 14, 17, 10, c_seal)
			_line(mask, 12, 15, 8, 15, c_amber)
			_line(mask, 12, 15, 16, 15, c_amber)
			_disc(mask, 12.0, 12.0, 2.5, c_seal)
			_px(mask, 12, 7, c_ice_hi)
			_px(mask, 7, 10, c_ice_hi)
			_px(mask, 17, 10, c_ice_hi)
		18: # 立冬：暖红炭火盆
			_rect(mask, 7, 13, 10, 5, c_ink)
			_rect(mask, 8, 14, 8, 3, c_wood)
			# 暖红炭火与火苗
			_rect(mask, 8, 11, 8, 2, c_seal)
			_rect(mask, 10, 9, 4, 2, c_amber)
			_rect(mask, 11, 7, 2, 2, c_gold_hi)
		19: # 小雪：六出雪晶
			_line(mask, 12, 6, 12, 18, c_sky)
			_line(mask, 6, 12, 18, 12, c_sky)
			_line(mask, 8, 8, 16, 16, c_ice)
			_line(mask, 16, 8, 8, 16, c_ice)
			for pt in [Vector2i(12, 7), Vector2i(12, 17), Vector2i(7, 12), Vector2i(17, 12)]:
				_px(mask, pt.x, pt.y, c_ice_hi)
			_disc(mask, 12.0, 12.0, 1.4, c_paper)
		20: # 大雪：积雪青松
			_rect(mask, 11, 14, 2, 5, c_wood)
			# 三层雪松
			_rect(mask, 7, 13, 10, 2, c_leaf)
			_rect(mask, 8, 12, 8, 1, c_ice_hi)
			_rect(mask, 8, 10, 8, 2, c_leaf)
			_rect(mask, 9, 9, 6, 1, c_ice_hi)
			_rect(mask, 10, 7, 4, 2, c_leaf)
			_rect(mask, 11, 6, 2, 1, c_paper)
		21: # 冬至：温润柚子汤
			# 木盆汤面
			_rect(mask, 6, 13, 12, 5, c_wood)
			_rect(mask, 7, 13, 10, 2, c_ice)
			# 金黄柚子浮于汤面 + 热气
			_disc(mask, 12.0, 13.0, 2.4, c_gold)
			_px(mask, 11, 12, c_gold_hi)
			_px(mask, 12, 10, c_leaf)
			_line(mask, 8, 10, 9, 7, c_ice_hi)
			_line(mask, 15, 10, 16, 7, c_ice_hi)
		22: # 小寒：檐下冰凌
			_rect(mask, 6, 6, 12, 2, c_wood)
			for ic in [[7, 6], [10, 9], [13, 7], [16, 5]]:
				var ix := int(ic[0])
				var ilen := int(ic[1])
				_line(mask, ix, 8, ix, 8 + ilen, c_ice)
				_line(mask, ix + 1, 8, ix + 1, 8 + ilen - 2, c_ice_hi)
		_: # 大寒：雪映腊梅
			_line(mask, 6, 17, 17, 9, c_ink)
			for fl in [Vector2i(9, 14), Vector2i(13, 11), Vector2i(16, 9), Vector2i(11, 8)]:
				_disc(mask, float(fl.x), float(fl.y), 1.6, c_gold)
				_px(mask, fl.x, fl.y, c_gold_hi)
			_px(mask, 7, 10, c_ice_hi)
			_px(mask, 15, 15, c_ice_hi)

	# 3. 统一版画纸齿肌理 / 古宣盲压凹印输出（与 AlmanacArt 方形御朱印工艺完全一致）
	var out := Image.create(W, H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if lit:
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.01:
					continue
				var tooth := _hash2(x, y, 733 + idx * 31)
				if tooth < 0.08:
					c.a *= 0.65
				elif tooth > 0.92:
					c = c.darkened(0.07)
				out.set_pixel(x, y, c)
	else:
		var recess := Color(0.38, 0.31, 0.22, 0.24)
		var rim_hi := Color(1.0, 0.98, 0.92, 0.42)
		for y in H:
			for x in W:
				var c := mask.get_pixel(x, y)
				if c.a <= 0.05:
					continue
				_px(out, x, y, Color(recess.r, recess.g, recess.b, recess.a * c.a))
				if x + 1 < W and y + 1 < H and mask.get_pixel(x + 1, y + 1).a <= 0.05:
					_px(out, x + 1, y + 1, rim_hi)

	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex
