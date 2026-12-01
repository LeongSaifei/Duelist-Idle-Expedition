extends Node2D
## Pure-scenery living ecosystem, volumetric light & extreme regional weather layer.
## Elevates all 10 chapters with unmistakable environmental immersion:
## - Ch0 Forest: warm diagonal sunbeams + gliding cranes
## - Ch1 Highland: warm amber harvest wind ribbons + gliding cranes
## - Ch2 Ruins: silver moonbeams + glowing floating river lanterns
## - Ch3 Marsh (EXTREME): torrential storm-gust sheets + periodic pixel sky lightning + dense water splash rings
## - Ch4 Fungal (EXTREME): pulsing emerald-teal cavern shafts + glowing bioluminescent miasma pools
## - Ch5 Crystal (EXTREME): shimmering cyan-violet prismatic light curtains
## - Ch7 Snow Peaks (EXTREME): howling diagonal whiteout blizzard wind-ribbons + hot-spring steam plumes
## - Ch8 Basalt & Ch9 Ashen Fort (EXTREME): rising magma heat-columns, billowing smoke plumes & firestorm wind-streaks
var view: Control

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 127.1 + salt * 311.7) * 43758.5453, 1.0)

func _draw_light_shafts(w: float, h: float, time: float, r_idx: int, weight: float) -> void:
	if weight < 0.05:
		return
	var is_cavern := r_idx in [4, 5]
	var is_moon := r_idx == 2
	var col: Color
	if r_idx == 0:
		col = Color(1.0, 0.96, 0.80, 0.11 * weight)
	elif r_idx == 1:
		col = Color(1.0, 0.84, 0.50, 0.125 * weight)
	elif r_idx == 2:
		col = Color(0.76, 0.88, 1.0, 0.085 * weight)
	elif r_idx == 4:
		col = Color(0.36, 0.98, 0.84, 0.15 * weight)
	elif r_idx == 5:
		col = Color(0.56, 0.86, 1.0, 0.16 * weight)
	else:
		return
	var shaft_count := 4 if (is_cavern or r_idx == 0) else 3
	for i in shaft_count:
		var base_x := (0.14 + float(i) * (0.24 if shaft_count == 4 else 0.28)) * w
		var sway := sin(time * 0.24 + float(i) * 1.9) * 12.0
		var top_x := base_x + sway - fposmod(view.scroll_offset * 0.08, w * 0.35) + w * 0.10
		var top_w := 34.0 + float(i % 2) * 20.0
		var bot_shift := -110.0 if is_moon else (85.0 if is_cavern else 150.0)
		var bot_w := top_w * (2.3 if is_cavern else 2.6)
		var bot_y := h * (0.82 if is_cavern else 0.72)
		var pulse := 0.76 + 0.24 * sin(time * (0.85 if is_cavern else 0.45) + float(i) * 2.1)
		var c_top := Color(col.r, col.g, col.b, col.a * pulse)
		var c_bot := Color(col.r, col.g, col.b, 0.0)
		var pts := PackedVector2Array([
			Vector2(top_x, 0.0),
			Vector2(top_x + top_w, 0.0),
			Vector2(top_x + bot_shift + bot_w, bot_y),
			Vector2(top_x + bot_shift, bot_y),
		])
		draw_polygon(pts, PackedColorArray([c_top, c_top, c_bot, c_bot]))

func _draw_wind_ribbons(w: float, h: float, time: float, r_idx: int, weight: float) -> void:
	if weight < 0.06:
		return
	# Sweeping visible wind-current ribbons for Autumn (Ch1), Storm (Ch3), Blizzard (Ch7), and Firestorm (Ch9)
	var count := 0
	var speed := 140.0
	var slope := 0.0
	var col := Color.WHITE
	match r_idx:
		1:
			count = 5
			speed = 115.0
			slope = 16.0
			col = Color(1.0, 0.88, 0.62, 0.16 * weight)
		3:
			count = 7
			speed = 240.0
			slope = 95.0
			col = Color(0.84, 0.94, 0.95, 0.14 * weight)
		7:
			count = 20
			speed = 420.0
			slope = 82.0
			col = Color(0.95, 0.98, 1.0, 0.42 * weight)
		8:
			count = 8
			speed = 140.0
			slope = -46.0
			col = Color(1.0, 0.62, 0.24, 0.22 * weight)
		9:
			count = 14
			speed = 240.0
			slope = -56.0
			col = Color(1.0, 0.48, 0.16, 0.30 * weight)
		_:
			return
	var dir := -1.0 if r_idx in [3, 7] else 1.0
	for i in count:
		var r1 := _hash(i, 121.0 + float(r_idx))
		var r2 := _hash(i, 137.0 + float(r_idx))
		var span := w + 280.0
		var rx := fposmod(r1 * span + dir * time * (speed * (0.75 + r2 * 0.55)), span) - 140.0
		var ry := h * (0.10 + r2 * 0.80) + sin(time * 2.2 + float(i) * 1.7) * 10.0
		var seg_len := (120.0 if r_idx == 7 else 80.0) + r1 * 130.0
		var pts := PackedVector2Array()
		for step in 5:
			var t := float(step) / 4.0
			var px := rx + dir * t * seg_len
			var py := ry + t * slope * 0.38 + sin(t * PI + float(i)) * 4.5
			pts.append(Vector2(px, py).round())
		if r_idx == 7:
			var sh_pts := PackedVector2Array()
			for pt in pts:
				sh_pts.append(pt + Vector2(0.0, 2.0))
			draw_polyline(sh_pts, Color(0.38, 0.46, 0.64, 0.24 * weight), 2.2 if i % 3 == 0 else 1.4, false)
		draw_polyline(pts, col, 2.6 if (r_idx == 7 and i % 3 == 0) else 1.5, false)

func _draw_storm_lightning(w: float, h: float, time: float, marsh_w: float) -> void:
	if marsh_w < 0.15:
		return
	# Synchronized with expedition_landscape.gdshader sheet-lightning pulse (~7s natural interval)
	var cycle := fposmod(time * 0.145, 1.0)
	var flash := exp(-pow((cycle - 0.12) * 38.0, 2.0)) + 0.65 * exp(-pow((cycle - 0.165) * 46.0, 2.0))
	if flash < 0.12:
		return
	var bolt_idx := int(floor(time * 0.145))
	var bx := w * (0.28 + _hash(bolt_idx, 211.0) * 0.44)
	var pts := PackedVector2Array()
	var y := 0.0
	var x := bx
	for seg in 8:
		pts.append(Vector2(x, y).round())
		y += h * 0.058
		x += (_hash(bolt_idx * 13 + seg, 223.0) - 0.48) * 34.0
	var a := clampf(flash * marsh_w, 0.0, 1.0)
	# Wide electric blue-white glow + crisp 2px pixel lightning core
	draw_polyline(pts, Color(0.68, 0.88, 1.0, 0.36 * a), 6.0, false)
	draw_polyline(pts, Color(0.96, 0.99, 1.0, 0.92 * a), 2.0, false)
	# Fork branch midway down
	var branch := PackedVector2Array([
		pts[3],
		(pts[3] + Vector2(22.0, 26.0)).round(),
		(pts[3] + Vector2(36.0, 52.0)).round(),
	])
	draw_polyline(branch, Color(0.84, 0.95, 1.0, 0.68 * a), 1.4, false)

func _draw_gliding_cranes(w: float, h: float, time: float, region_mask: float, tint: Color) -> void:
	if region_mask < 0.15:
		return
	for flock in 3:
		var speed := 14.0 + float(flock) * 4.5
		var bx := fposmod(float(flock) * 340.0 + time * speed - view.scroll_offset * 0.12, w + 120.0) - 60.0
		var by := h * (0.12 + float(flock) * 0.075) + sin(time * 0.6 + float(flock) * 2.3) * 7.0
		var birds := 2 if flock != 1 else 3
		for b in birds:
			var px := roundf(bx - float(b) * 13.0)
			var py := roundf(by + float(b) * (5.0 if b % 2 == 1 else -4.0))
			var flap := sin(time * 3.8 + float(flock) * 1.7 + float(b) * 0.9)
			var wing_dy := -2.0 if flap > 0.25 else (1.0 if flap < -0.25 else 0.0)
			var c := Color(tint.r, tint.g, tint.b, tint.a * region_mask)
			var tip := Color(0.24, 0.22, 0.22, 0.68 * region_mask)
			draw_rect(Rect2(px - 1.0, py, 3.0, 1.0), c)
			draw_rect(Rect2(px - 3.0, py + wing_dy, 2.0, 1.0), c)
			draw_rect(Rect2(px + 2.0, py + wing_dy, 2.0, 1.0), c)
			draw_rect(Rect2(px - 4.0, py + wing_dy, 1.0, 1.0), tip)
			draw_rect(Rect2(px + 4.0, py + wing_dy, 1.0, 1.0), tip)

func _draw_floating_lanterns(w: float, h: float, time: float, ruins_w: float) -> void:
	if ruins_w < 0.08:
		return
	for i in 10:
		var r1 := _hash(i, 11.0)
		var r2 := _hash(i, 19.0)
		var lx: float = fposmod(r1 * (w + 60.0) + time * (6.0 + r2 * 4.0) - float(view.scroll_offset) * 0.86, w + 60.0) - 30.0
		var world_x: float = lx + float(view.scroll_offset)
		if view.biomes.dominant(world_x) != 2:
			continue
		var wave := sin((world_x / 768.0) * TAU + 0.4) * 20.0
		var ly := h * 0.68 + wave + (r2 - 0.5) * 18.0 + sin(time * 1.5 + float(i)) * 1.2
		var p := Vector2(lx, ly).round()
		var flicker := 0.82 + 0.18 * sin(time * 4.2 + float(i) * 2.1)
		draw_rect(Rect2(p + Vector2(-5, 2), Vector2(11, 2)), Color(1.0, 0.78, 0.34, 0.24 * flicker * ruins_w))
		draw_rect(Rect2(p + Vector2(-3, 4), Vector2(7, 2)), Color(1.0, 0.72, 0.28, 0.16 * flicker * ruins_w))
		draw_rect(Rect2(p + Vector2(-1, 7), Vector2(3, 1)), Color(1.0, 0.78, 0.34, 0.12 * flicker * ruins_w))
		draw_rect(Rect2(p + Vector2(-6, -6), Vector2(13, 11)), Color(1.0, 0.80, 0.36, 0.18 * flicker * ruins_w))
		draw_rect(Rect2(p + Vector2(-2, 0), Vector2(5, 1)), Color(0.28, 0.20, 0.14, 0.85 * ruins_w))
		draw_rect(Rect2(p + Vector2(-1, -3), Vector2(3, 3)), Color(1.0, 0.84, 0.42, 0.96 * ruins_w))
		draw_rect(Rect2(p + Vector2(0, -2), Vector2(1, 2)), Color(1.0, 0.98, 0.82, 0.99 * ruins_w))

func _draw_marsh_ripples(w: float, h: float, time: float, marsh_w: float) -> void:
	if marsh_w < 0.08:
		return
	# Dense raindrop impact rings across the drenched marshland waters
	for i in 28:
		var r1 := _hash(i, 31.0)
		var r2 := _hash(i, 43.0)
		var cycle := fposmod(time * (0.75 + r2 * 0.45) + r1, 1.0)
		var rx: float = fposmod(r1 * (w + 40.0) - float(view.scroll_offset) * 0.92, w + 40.0) - 20.0
		var world_x: float = rx + float(view.scroll_offset)
		if view.biomes.dominant(world_x) != 3:
			continue
		var ry := h * (0.58 + r2 * 0.36)
		var rad := 2.0 + cycle * 11.0
		var a := (1.0 - cycle) * 0.42 * marsh_w
		var p := Vector2(rx, ry).round()
		draw_rect(Rect2(p.x - rad, p.y, rad * 2.0, 1.0), Color(0.88, 0.97, 0.96, a))
		if rad > 4.0:
			draw_rect(Rect2(p.x - rad * 0.65, p.y - 1.0, rad * 1.3, 1.0), Color(0.88, 0.97, 0.96, a * 0.70))
			draw_rect(Rect2(p.x - rad * 0.65, p.y + 1.0, rad * 1.3, 1.0), Color(0.88, 0.97, 0.96, a * 0.70))

func _draw_pixel_puff(center: Vector2, rad: float, col: Color) -> void:
	# Pixel-stepped smoke/steam puff matching our nearest-neighbor ukiyo-e scroll (no smooth circles!)
	var cx := roundf(center.x)
	var cy := roundf(center.y)
	var rw := roundf(rad * 1.35)
	var rh := roundf(rad * 0.75)
	draw_rect(Rect2(cx - rw, cy - rh * 0.5, rw * 2.0, rh), Color(col.r, col.g, col.b, col.a * 0.65))
	draw_rect(Rect2(cx - rw * 0.7, cy - rh, rw * 1.4, rh * 2.0), col)

func _draw_steam_and_fumaroles(w: float, h: float, time: float, snow_w: float, basalt_w: float, ashen_w: float) -> void:
	if snow_w >= 0.08:
		# Rising warm alpine hot-spring pixel steam wisps whipping in the blizzard
		for pool_i in 6:
			var r1 := _hash(pool_i, 61.0)
			var sx := fposmod((188.0 + float(pool_i) * 185.0) - view.scroll_offset, w + 80.0) - 40.0
			if view.biomes.dominant(sx + view.scroll_offset) != 7:
				continue
			var sy := h * (0.64 if pool_i % 2 == 0 else 0.80)
			for puff in 4:
				var age := fposmod(time * 0.28 + float(puff) * 0.25 + r1, 1.0)
				var px := roundf(sx - age * 32.0 + sin(age * 5.0 + float(puff) * 1.7) * 7.0)
				var py := roundf(sy - age * 46.0)
				var rad := 4.0 + age * 8.0
				var a := sin(age * PI) * 0.28 * snow_w
				_draw_pixel_puff(Vector2(px, py), rad, Color(0.98, 0.97, 0.99, a))
	var lava_w := clampf(basalt_w + ashen_w, 0.0, 1.0)
	if lava_w >= 0.08:
		# Pixel-stepped rising volcanic smoke & siege-fire plumes with glowing orange undersides!
		var vents := 10 if ashen_w > 0.3 else 8
		for vent in vents:
			var r1 := _hash(vent, 73.0)
			var sx := fposmod(r1 * (w + 60.0) - view.scroll_offset * 0.90, w + 60.0) - 30.0
			var reg: int = view.biomes.dominant(sx + view.scroll_offset)
			if reg != 8 and reg != 9:
				continue
			var sy := h * (0.72 + _hash(vent, 79.0) * 0.18)
			for puff in 4:
				var age := fposmod(time * 0.22 + float(puff) * 0.25 + r1, 1.0)
				var px := roundf(sx + sin(age * 4.5 + float(puff)) * 10.0 + age * 42.0)
				var py := roundf(sy - age * (86.0 if reg == 9 else 68.0))
				var rad := 5.0 + age * (14.0 if reg == 9 else 11.0)
				var a := sin(age * PI) * (0.26 if reg == 9 else 0.20) * lava_w
				var col := Color(1.0, 0.50, 0.16, a) if age < 0.34 else Color(0.18, 0.12, 0.14, a * 0.85)
				_draw_pixel_puff(Vector2(px, py), rad, col)

func _draw_water_glints(w: float, h: float, time: float) -> void:
	for i in 24:
		var r1 := _hash(i, 91.0)
		var r2 := _hash(i, 97.0)
		var gx := fposmod(r1 * (w + 40.0) - view.scroll_offset * 0.95, w + 40.0) - 20.0
		var reg: int = view.biomes.dominant(gx + view.scroll_offset)
		if reg == 1:
			continue
		var gy := h * (0.66 + r2 * 0.22)
		var shimmer := pow(0.5 + 0.5 * sin(time * (2.4 + r2 * 2.0) + float(i) * 3.7), 3.0)
		if shimmer < 0.25:
			continue
		var col: Color
		if reg == 4:
			col = Color(0.52, 1.0, 0.88, 0.52 * shimmer)
		elif reg == 5:
			col = Color(0.76, 0.94, 1.0, 0.54 * shimmer)
		elif reg == 8 or reg == 9:
			col = Color(1.0, 0.72, 0.26, 0.58 * shimmer)
		elif reg == 2:
			col = Color(0.86, 0.93, 1.0, 0.42 * shimmer)
		else:
			col = Color(1.0, 0.98, 0.90, 0.38 * shimmer)
		var p := Vector2(gx, gy).round()
		draw_rect(Rect2(p, Vector2(5.0 if i % 2 == 0 else 3.0, 1.0)), col)

func _draw() -> void:
	if view == null or view.background != null or view.locations.is_empty():
		return
	var w := view.size.x
	var h := view.size.y
	if w < 120.0 or h < 210.0:
		return
	var time: float = view._clock
	var center_x: float = float(view.scroll_offset) + w * 0.5
	var pair: Vector3 = view.biomes.pair(center_x)
	var r_a := int(pair.x)
	var r_b := int(pair.y)
	var mix_t := pair.z
	var w_a := 1.0 - mix_t
	var w_b := mix_t

	# 1. Volumetric diagonal sunbeams / moonbeams / cavern skylight shafts
	_draw_light_shafts(w, h, time, r_a, w_a)
	if r_b != r_a:
		_draw_light_shafts(w, h, time, r_b, w_b)

	# 2. Extreme wind-current ribbons (Autumn gust, Storm squall, Blizzard whiteout, Volcanic firestorm)
	_draw_wind_ribbons(w, h, time, r_a, w_a)
	if r_b != r_a:
		_draw_wind_ribbons(w, h, time, r_b, w_b)

	# 3. Distant gliding cranes in sunny/autumn/rainy skies (regions 0, 1, 3)
	var crane_w := (w_a if r_a in [0, 1, 3] else 0.0) + (w_b if (r_b != r_a and r_b in [0, 1, 3]) else 0.0)
	_draw_gliding_cranes(w, h, time, crane_w, Color(0.98, 0.97, 0.94, 0.86))

	# 4. Water glints, moonlit canal lanterns, storm lightning + ripples & extreme steam/smoke plumes
	_draw_water_glints(w, h, time)
	var ruins_w := (w_a if r_a == 2 else 0.0) + (w_b if (r_b != r_a and r_b == 2) else 0.0)
	_draw_floating_lanterns(w, h, time, ruins_w)
	var marsh_w := (w_a if r_a == 3 else 0.0) + (w_b if (r_b != r_a and r_b == 3) else 0.0)
	_draw_storm_lightning(w, h, time, marsh_w)
	_draw_marsh_ripples(w, h, time, marsh_w)
	var snow_w := (w_a if r_a == 7 else 0.0) + (w_b if (r_b != r_a and r_b == 7) else 0.0)
	var basalt_w := (w_a if r_a == 8 else 0.0) + (w_b if (r_b != r_a and r_b == 8) else 0.0)
	var ashen_w := (w_a if r_a == 9 else 0.0) + (w_b if (r_b != r_a and r_b == 9) else 0.0)
	_draw_steam_and_fumaroles(w, h, time, snow_w, basalt_w, ashen_w)
