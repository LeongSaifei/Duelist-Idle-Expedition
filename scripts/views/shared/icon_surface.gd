extends RefCounted
## Single-source dual-surface pixel icon adapter.
## Keeps one canonical 24x24 (imported 48x48) SVG + 16-frame PNG source on disk and derives
## crisp dark-surface variants at runtime with global texture caching:
##   - &"light"      : Original warm-washi icon (zero transform, pass-through)
##   - &"dark_ivory" : 4-step warm ivory / maki-e gold embossed ramp for system/control glyphs
##   - &"dark_color" : Mineral hue shadow-lift + softened umber edge + luminance-adaptive warm micro-backlight
##   - &"dark"       : Semantic auto-routing (&"dark_ivory" for system/control glyphs, &"dark_color" for objects)

const SURFACE_LIGHT := &"light"
const SURFACE_DARK := &"dark"
const SURFACE_DARK_IVORY := &"dark_ivory"
const SURFACE_DARK_COLOR := &"dark_color"

## System, control, and directional action glyphs that render as clean ivory/maki-e inlays on dark surfaces.
## Concrete illustrated objects (resources/*, camp/*, combat/*, book, map, start) keep &"dark_color" by default.
const DARK_IVORY_SYMBOLS := {
	"settings": true,
	"save": true,
	"move": true,
	"eye": true,
	"exit": true,
	"compact": true,
	"restore": true,
	"reset": true,
	"help": true,
	"lock": true,
	"history": true,
	"display": true,
	"pin": true,
	"motion": true,
	"tools": true,
	"folder": true,
	"close": true,
	"confirm": true,
	"play": true,
	"pause": true,
	"previous": true,
	"next": true,
	"room": true,
	"join": true,
	"search": true,
	"replay": true,
	"back": true,
	"retry": true,
	"retreat": true,
	"audio": true,
	"mute": true,
	"export": true,
	"import": true,
	"fast_forward": true,
}

## Warm ivory / maki-e gold embossed tones for &"dark_ivory" mode.
## Wide 4-step luminance ladder (0.97 -> 0.88 -> 0.70 -> 0.51) preserves internal
## pixel-art parts (e.g. folder tab, lock body, eye iris, document badge) without flat blobs.
const IVORY_HIGHLIGHT := Color(0.996, 0.976, 0.918, 1.0)  # #fef9ea
const IVORY_BRIGHT := Color(0.941, 0.882, 0.745, 1.0)     # #f0e1be
const IVORY_MID := Color(0.796, 0.698, 0.514, 1.0)        # #cbb283
const IVORY_LOW := Color(0.608, 0.494, 0.329, 1.0)        # #9b7e54
const IVORY_INNER_INK := Color(0.188, 0.137, 0.098, 0.92) # Crisp warm espresso for interior eyes/holes/grooves
const IVORY_SHADOW_SE := Color(0.060, 0.044, 0.030, 0.48) # Subtle grounding drop-shadow (bottom/right rim)
const IVORY_SHADOW_NW := Color(0.075, 0.056, 0.038, 0.22) # Soft top/left edge separation

## Warm umber base and rice-paper micro-backlight tint for &"dark_color" mode.
const SOFT_UMBER := Color(0.245, 0.188, 0.141, 1.0)      # #3f3024 softened from dead-black #2e231b
const HALO_IVORY := Color(0.992, 0.953, 0.863, 1.0)      # Warm rice-paper bounce light

static var static_cache := {}


static func resolve_surface(symbol: String, surface: StringName) -> StringName:
	if surface == &"" or surface == SURFACE_LIGHT:
		return SURFACE_LIGHT
	if surface == SURFACE_DARK:
		return SURFACE_DARK_IVORY if DARK_IVORY_SYMBOLS.has(symbol) else SURFACE_DARK_COLOR
	if surface == SURFACE_DARK_IVORY or surface == SURFACE_DARK_COLOR:
		return surface
	return SURFACE_LIGHT


static func get_icon(symbol: String, base_texture: Texture2D, surface: StringName) -> Texture2D:
	if base_texture == null:
		return null
	var resolved := resolve_surface(symbol, surface)
	if resolved == SURFACE_LIGHT:
		return base_texture
	var cache_key := "%s::%s" % [symbol, String(resolved)]
	if static_cache.has(cache_key):
		return static_cache[cache_key]
	var tex := transform_texture(symbol, base_texture, resolved)
	static_cache[cache_key] = tex
	return tex


static func transform_texture(symbol: String, base_texture: Texture2D, surface: StringName) -> Texture2D:
	if base_texture == null:
		return null
	var resolved := resolve_surface(symbol, surface)
	if resolved == SURFACE_LIGHT:
		return base_texture
	var src := base_texture.get_image()
	if src == null or src.is_empty():
		return base_texture
	var img := transform_image(src, resolved)
	img.fix_alpha_edges()
	var out := ImageTexture.create_from_image(img)
	if not symbol.is_empty():
		out.set_meta("samurai_symbol", symbol)
	out.set_meta("icon_surface", resolved)
	if not base_texture.resource_path.is_empty():
		out.set_meta("source_resource_path", base_texture.resource_path)
	return out


static func transform_image(src: Image, resolved: StringName) -> Image:
	var img := src.duplicate() as Image
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if resolved == SURFACE_DARK_IVORY:
		return _transform_dark_ivory(img)
	if resolved == SURFACE_DARK_COLOR:
		return _transform_dark_color(img)
	return img


static func _luma(c: Color) -> float:
	return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b


static func _is_ink_outline(c: Color) -> bool:
	if c.a < 0.5:
		return false
	var lum := _luma(c)
	var chroma := maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))
	return lum < 0.215 and chroma < 0.125


static func _transform_dark_ivory(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color.TRANSPARENT)

	# Icons are compiled at 2x (48x48 from 24x24 grid), so logical pixel step is 2 when >= 32px.
	var step := 2 if (w >= 32 and h >= 32) else 1

	# Pass 1: Measure fill luminance range so each icon maps cleanly across the 4-step ivory ramp.
	var min_lum := 1.0
	var max_lum := 0.0
	var fill_count := 0
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a >= 0.5 and not _is_ink_outline(c):
				var lum := _luma(c)
				min_lum = minf(min_lum, lum)
				max_lum = maxf(max_lum, lum)
				fill_count += 1

	var lum_span := maxf(0.14, max_lum - min_lum)

	# Pass 2: Map fills to crisp embossed warm ivory, and classify dark-ink pixels into
	# exterior outline (soft grounding shadow) vs interior crease/pupil vs stroke-only body.
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.04:
				continue
			if not _is_ink_outline(c):
				var t := clampf((_luma(c) - min_lum) / lum_span, 0.0, 1.0)
				# Quantize gently into 4 tactile pixel-art ivory/maki-e steps so shading stays crisp.
				var mapped: Color
				if t >= 0.74:
					mapped = IVORY_HIGHLIGHT
				elif t >= 0.44:
					mapped = IVORY_BRIGHT
				elif t >= 0.18:
					mapped = IVORY_MID
				else:
					mapped = IVORY_LOW
				mapped.a = c.a
				out.set_pixel(x, y, mapped)
			else:
				# Inspect 4-connected logical neighbors to decide role of this ink pixel.
				var touches_transparent := false
				var touches_fill := false
				var fill_neighbors := 0
				var fill_above_or_left := false
				var dirs: Array[Vector2i] = [Vector2i(-step, 0), Vector2i(step, 0), Vector2i(0, -step), Vector2i(0, step)]
				for d: Vector2i in dirs:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx < 0 or nx >= w or ny < 0 or ny >= h:
						touches_transparent = true
						continue
					var nc := src.get_pixel(nx, ny)
					if nc.a < 0.5:
						touches_transparent = true
					elif not _is_ink_outline(nc):
						touches_fill = true
						fill_neighbors += 1
						if d.x < 0 or d.y < 0:
							fill_above_or_left = true

				if fill_count == 0:
					# Fallback for purely dark-ink silhouettes: render directly as bright ivory.
					out.set_pixel(x, y, Color(IVORY_BRIGHT.r, IVORY_BRIGHT.g, IVORY_BRIGHT.b, c.a))
				elif (not touches_transparent and touches_fill) or fill_neighbors >= 3:
					# Interior ink line/pupil/groove surrounded by opaque pixels: keep crisp warm espresso.
					out.set_pixel(x, y, Color(IVORY_INNER_INK.r, IVORY_INNER_INK.g, IVORY_INNER_INK.b, IVORY_INNER_INK.a * c.a))
				elif touches_fill:
					# Exterior 1px dark outline wrapping an ivory fill: turn into subtle directional grounding shadow.
					var sh := IVORY_SHADOW_SE if fill_above_or_left else IVORY_SHADOW_NW
					out.set_pixel(x, y, Color(sh.r, sh.g, sh.b, sh.a * c.a))
				else:
					# Thin ink-only stroke (not touching fill): check diagonal fill neighbors before deciding.
					var diag_fill := false
					var diag_dirs: Array[Vector2i] = [Vector2i(-step, -step), Vector2i(step, -step), Vector2i(-step, step), Vector2i(step, step)]
					for dd: Vector2i in diag_dirs:
						var dx: int = x + dd.x
						var dy: int = y + dd.y
						if dx >= 0 and dx < w and dy >= 0 and dy < h:
							var dc := src.get_pixel(dx, dy)
							if dc.a >= 0.5 and not _is_ink_outline(dc):
								diag_fill = true
								break
					if diag_fill:
						# Corner pixel of outer outline: very light grounding corner shadow.
						out.set_pixel(x, y, Color(IVORY_SHADOW_NW.r, IVORY_SHADOW_NW.g, IVORY_SHADOW_NW.b, IVORY_SHADOW_NW.a * 0.75 * c.a))
					else:
						# Standalone dark detail stroke (e.g. needle / fine stem): elevate to antique ivory.
						out.set_pixel(x, y, Color(IVORY_LOW.r, IVORY_LOW.g, IVORY_LOW.b, c.a))

	return out


static func _transform_dark_color(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color.TRANSPARENT)

	var step := 2 if (w >= 32 and h >= 32) else 1

	# Pass 1: Lift dark/mid mineral tones while preserving authentic Japanese pigment hue,
	# and soften harsh #2e231b outlines into warm bronze-umber harmonized with adjacent fill.
	for y in h:
		for x in w:
			var c := src.get_pixel(x, y)
			if c.a < 0.04:
				continue
			if _is_ink_outline(c):
				var nr := 0.0
				var ng := 0.0
				var nb := 0.0
				var ncount := 0
				var ortho_step: Array[Vector2i] = [Vector2i(-step, 0), Vector2i(step, 0), Vector2i(0, -step), Vector2i(0, step)]
				for d: Vector2i in ortho_step:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						var nc := src.get_pixel(nx, ny)
						if nc.a >= 0.5 and not _is_ink_outline(nc):
							nr += nc.r
							ng += nc.g
							nb += nc.b
							ncount += 1
				var edge := SOFT_UMBER
				if ncount > 0:
					var avg := Color(nr / ncount, ng / ncount, nb / ncount, 1.0)
					edge = SOFT_UMBER.lerp(avg, 0.24)
				edge.a = c.a
				out.set_pixel(x, y, edge)
			else:
				var lum := _luma(c)
				# Smooth shadow-lift curve: dark pigments rise cleanly; bright highlights stay crisp.
				var lift := pow(1.0 - clampf(lum, 0.0, 1.0), 1.75) * 0.22
				var r := clampf(c.r + lift * (0.88 + 0.12 * c.r), 0.0, 1.0)
				var g := clampf(c.g + lift * (0.86 + 0.14 * c.g), 0.0, 1.0)
				var b := clampf(c.b + lift * (0.82 + 0.18 * c.b), 0.0, 1.0)
				# Gentle saturation recovery (+9%) so lifted shadows stay rich mineral pigment.
				var new_lum := 0.299 * r + 0.587 * g + 0.114 * b
				r = clampf(new_lum + (r - new_lum) * 1.09, 0.0, 1.0)
				g = clampf(new_lum + (g - new_lum) * 1.09, 0.0, 1.0)
				b = clampf(new_lum + (b - new_lum) * 1.09, 0.0, 1.0)
				out.set_pixel(x, y, Color(r, g, b, c.a))

	# Pass 2: Restrained luminance-adaptive warm-ivory micro-backlight inside the safe transparent border.
	# Strictly keeps outer 1px physical rim (x=0, w-1, y=0, h-1) completely transparent!
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			if src.get_pixel(x, y).a >= 0.04:
				continue
			# Check immediate 1px physical neighbors (4-connected & diagonal) for tight optical rim.
			var ortho_hit := false
			var diag_hit := false
			var adj_lum_sum := 0.0
			var adj_count := 0
			var ortho_1: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
			var diag_1: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
			for d: Vector2i in ortho_1:
				var nc := src.get_pixel(x + d.x, y + d.y)
				if nc.a >= 0.5:
					ortho_hit = true
					adj_lum_sum += _luma(nc)
					adj_count += 1
			if not ortho_hit:
				for dd: Vector2i in diag_1:
					var dc := src.get_pixel(x + dd.x, y + dd.y)
					if dc.a >= 0.5:
						diag_hit = true
						adj_lum_sum += _luma(dc)
						adj_count += 1
			if ortho_hit or diag_hit:
				var avg_lum := adj_lum_sum / float(maxi(1, adj_count))
				# Dark silhouettes get a slightly warmer/stronger separation rim; bright ones stay whisper-quiet.
				var darkness := clampf(1.0 - avg_lum * 1.25, 0.0, 1.0)
				var base_alpha := lerpf(0.20, 0.48, darkness) if ortho_hit else lerpf(0.08, 0.20, darkness)
				out.set_pixel(x, y, Color(HALO_IVORY.r, HALO_IVORY.g, HALO_IVORY.b, base_alpha))

	# Pass 3: Soft 2nd-ring feather strictly inside [2..w-3, 2..h-3] so micro-backlight feels like
	# natural warm ambient bounce rather than a hard cartoon white outline.
	var halo_ring := out.duplicate() as Image
	var ring_dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			if out.get_pixel(x, y).a > 0.01:
				continue
			var max_halo := 0.0
			for d: Vector2i in ring_dirs:
				var hc := out.get_pixel(x + d.x, y + d.y)
				# Only feather from Pass-2 translucent halo pixels, never from opaque body.
				if hc.a > 0.16 and hc.a < 0.65:
					max_halo = maxf(max_halo, hc.a)
			if max_halo > 0.0:
				halo_ring.set_pixel(x, y, Color(HALO_IVORY.r, HALO_IVORY.g, HALO_IVORY.b, max_halo * 0.24))

	return halo_ring


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	static_cache.clear()
