extends RefCounted
## Pixel-art primitives for replacement, source-over, and opaque-paper tinting.

static func blend_pixel(img: Image, x: int, y: int, col: Color) -> void:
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

static func blend_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	if col.a >= 0.999:
		img.fill_rect(Rect2i(x0, y0, w, h), col)
		return
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			blend_pixel(img, x, y, col)

static func blend_disc(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var x0 := floori(cx - r)
	var x1 := ceili(cx + r)
	var y0 := floori(cy - r)
	var y1 := ceili(cy + r)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(float(x) + 0.5 - cx, float(y) + 0.5 - cy).length()
			if d <= r:
				blend_pixel(img, x, y, col)

static func pixel(img: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
		img.set_pixel(x, y, color)


static func rect(img: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	img.fill_rect(Rect2i(x, y, width, height), color)


static func ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, color: Color) -> void:
	var radius_x := float(maxi(1, rx))
	var radius_y := float(maxi(1, ry))
	for y in range(cy - ry, cy + ry + 1):
		var dy := float(y - cy) / radius_y
		var half_width := mini(rx, ceili(radius_x * sqrt(maxf(0.0, 1.0 - dy * dy))))
		var dx := float(half_width) / radius_x
		if dx * dx + dy * dy > 1.0:
			half_width -= 1
		rect(img, cx - half_width, y, half_width * 2 + 1, 1, color)


static func tint_pixel(img: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	if color.a >= 0.995:
		img.set_pixel(x, y, Color(color.r, color.g, color.b, 1.0))
	elif color.a > 0.01:
		img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color(color.r, color.g, color.b, 1.0), color.a))


static func tint_rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	var area := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var opaque := Color(color.r, color.g, color.b, 1.0)
	if color.a >= 0.995:
		img.fill_rect(area, opaque)
	elif color.a > 0.01:
		for py in range(area.position.y, area.end.y):
			for px in range(area.position.x, area.end.x):
				img.set_pixel(px, py, img.get_pixel(px, py).lerp(opaque, color.a))


static func tint_circle(img: Image, cx: int, cy: int, radius: int, color: Color) -> void:
	var squared := radius * radius
	for dy in range(-radius, radius + 1):
		var half_width := floori(sqrt(float(squared - dy * dy)))
		tint_rect(img, cx - half_width, cy + dy, half_width * 2 + 1, 1, color)


static func tint_ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, color: Color) -> void:
	if rx <= 0 or ry <= 0:
		return
	var rx_squared := float(rx * rx)
	var ry_squared := float(ry * ry)
	for dy in range(-ry, ry + 1):
		var y_fraction := float(dy * dy) / ry_squared
		var half_width := mini(rx, ceili(float(rx) * sqrt(maxf(0.0, 1.0 - y_fraction))))
		if float(half_width * half_width) / rx_squared + y_fraction > 1.0:
			half_width -= 1
		tint_rect(img, cx - half_width, cy + dy, half_width * 2 + 1, 1, color)


static func hash_sample(x: int, y: int, seed_value: int) -> float:
	return float(posmod(hash(Vector3i(x, y, seed_value)), 10000)) / 10000.0


## Copies a repeating two-color scanline using the Image format's native color quantization.
static func alternating_row(img: Image, x: int, y: int, width: int, even: Color, odd: Color) -> void:
	var first := maxi(0, x)
	var span := mini(img.get_width(), x + width) - first
	if span <= 0 or y < 0 or y >= img.get_height():
		return
	var pair := Image.create_empty(2, 1, false, img.get_format())
	var starts_even := (first & 1) == 0
	pair.set_pixel(0, 0, even if starts_even else odd)
	pair.set_pixel(1, 0, odd if starts_even else even)
	var pixels := pair.get_data()
	var bytes_per_pixel := pixels.size() / 2
	var required := span * bytes_per_pixel
	while pixels.size() < required:
		pixels.append_array(pixels)
	pixels.resize(required)
	var row := Image.create_from_data(span, 1, false, img.get_format(), pixels)
	img.blit_rect(row, Rect2i(0, 0, span, 1), Vector2i(first, y))
