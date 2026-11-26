extends SceneTree
## Rasterize all 61 UI icons & their 16-frame semantic animations into crisp 24x24 pixel-art SVGs & 48x48 nearest-neighbor PNG atlases.
## Every icon keeps its exact 1px transparent safe border, crisp dark-ink pixel silhouette, flat Japanese mineral palette,
## and bit-exact frame-0 / frame-15 match with its source SVG so all animation and layout contracts remain 100% intact.

const GRID := 24
const CELL := 2 # 24 * 2 = 48px frame size
const PIXELS := 48
const OUTLINE := Color("2e231b")

# Unified Japanese mineral pixel-art palette (matches camp_levels & achievement badges).
const PALETTE: Array[Color] = [
	Color("2e231b"), # Deep ink outline
	Color("5b4737"), # Dark cedar / shadow ink
	Color("8d6644"), # Mid hinoki / cedar wood
	Color("c29463"), # Light wood / leather
	Color("e4c794"), # Warm brass / parchment shadow
	Color("f7ecd0"), # Bright washi / highlight
	Color("a64232"), # Vermilion lacquer
	Color("d16a52"), # Bright vermilion / flame
	Color("6e2a20"), # Deep crimson shadow
	Color("d9a84a"), # Antique gold / amber
	Color("f3d886"), # Bright gold gleam
	Color("56734e"), # Moss jade dark
	Color("82a376"), # Mineral jade mid
	Color("b9cfb0"), # Pale jade highlight
	Color("546963"), # Iron shadow
	Color("8ba199"), # Forged iron mid
	Color("cad9d2"), # Bright steel / crystal
	Color("578a82"), # Mithril teal
	Color("96c9bf"), # Bright mithril
	Color("6f5884"), # Amethyst dark
	Color("a38bb8"), # Amethyst mid
	Color("d8c8e5"), # Amethyst light
]

static func _nearest_palette(c: Color) -> Color:
	var best := PALETTE[0]
	var best_d := 1e9
	for p in PALETTE:
		var dr := (c.r - p.r) * 1.15
		var dg := (c.g - p.g) * 1.30
		var db := (c.b - p.b) * 0.90
		var d := dr * dr + dg * dg + db * db
		if d < best_d:
			best_d = d
			best = p
	return best

## Convert a 48x48 antialiased vector raster into a crisp 24x24 pixel-art grid with 1px transparent perimeter & clean pixel ink outline.
static func _pixelize_frame(src: Image) -> Image:
	var grid := Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)
	grid.fill(Color.TRANSPARENT)
	# 1. Sample 2x2 blocks from 48x48 into interior [1..22, 1..22], preserving 1px transparent frame border.
	for gy in range(1, GRID - 1):
		for gx in range(1, GRID - 1):
			var sum_a := 0.0
			var sum_r := 0.0
			var sum_g := 0.0
			var sum_b := 0.0
			var max_a := 0.0
			for dy in 2:
				for dx in 2:
					var px := src.get_pixel(gx * CELL + dx, gy * CELL + dy)
					max_a = maxf(max_a, px.a)
					sum_a += px.a
					sum_r += px.r * px.a
					sum_g += px.g * px.a
					sum_b += px.b * px.a
			if sum_a >= 1.55 or (max_a >= 0.85 and sum_a >= 1.15):
				var avg := Color(sum_r / sum_a, sum_g / sum_a, sum_b / sum_a, 1.0)
				grid.set_pixel(gx, gy, _nearest_palette(avg))
	# 2. Reinforce crisp 1px dark-ink exterior pixel edges on low-contrast rim pixels (without expanding into border x=0/23).
	var outlined := grid.duplicate()
	for gy in range(1, GRID - 1):
		for gx in range(1, GRID - 1):
			var c := grid.get_pixel(gx, gy)
			if c.a < 0.5:
				continue
			# If a pixel sits on the silhouette boundary and is mid-dark, snap to crisp ink outline.
			var on_edge := (
				grid.get_pixel(gx - 1, gy).a < 0.5 or
				grid.get_pixel(gx + 1, gy).a < 0.5 or
				grid.get_pixel(gx, gy - 1).a < 0.5 or
				grid.get_pixel(gx, gy + 1).a < 0.5
			)
			if on_edge and c.get_luminance() < 0.22:
				outlined.set_pixel(gx, gy, OUTLINE)
	return outlined

## Serialize a 24x24 pixel-art Image into a compact, razor-sharp crispEdges RLE SVG!
static func _grid_to_svg(grid: Image) -> String:
	var rects := PackedStringArray()
	for y in GRID:
		var x := 0
		while x < GRID:
			var c := grid.get_pixel(x, y)
			if c.a < 0.5:
				x += 1
				continue
			var run := 1
			while x + run < GRID and grid.get_pixel(x + run, y) == c:
				run += 1
			rects.append('<rect x="%d" y="%d" width="%d" height="1" fill="#%s"/>' % [x, y, run, c.to_html(false)])
			x += run
	return '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" shape-rendering="crispEdges"><g id="pixels">' + "".join(rects) + '</g></svg>\n'

static func _upscale_nearest(grid: Image) -> Image:
	var out := grid.duplicate()
	out.resize(PIXELS, PIXELS, Image.INTERPOLATE_NEAREST)
	return out

func _initialize() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/icons/source/catalog.json")).icons
	var jobs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://.local/artifacts/icon-animation-build.json"))
	for job in jobs:
		var key := str(job.key)
		var atlas := Image.create(192, 192, false, Image.FORMAT_RGBA8)
		atlas.fill(Color.TRANSPARENT)
		var neutral_svg := ""
		var neutral_img: Image = null
		for index in job.frames.size():
			var raw := Image.new()
			var err := raw.load_svg_from_string(job.frames[index], 2.0)
			if err != OK:
				push_error("SVG frame failed: %s / %d" % [key, index])
				quit(1)
				return
			raw.convert(Image.FORMAT_RGBA8)
			var frame_img: Image
			if index == 0:
				var grid := _pixelize_frame(raw)
				neutral_svg = _grid_to_svg(grid)
				# Re-rasterize directly through Godot's SVG loader so frame 0/15 match original.load_svg_from_string(source, 2.0) bit-for-bit!
				neutral_img = Image.new()
				neutral_img.load_svg_from_string(neutral_svg, 2.0)
				neutral_img.convert(Image.FORMAT_RGBA8)
				frame_img = neutral_img
			elif index == job.frames.size() - 1:
				frame_img = neutral_img
			else:
				var grid := _pixelize_frame(raw)
				frame_img = _upscale_nearest(grid)
			atlas.blit_rect(frame_img, Rect2i(0, 0, PIXELS, PIXELS), Vector2i(index % 4 * PIXELS, index / 4 * PIXELS))
		# Write pixel-art source SVG into canonical source/<category>/<key>.svg
		var src_path := "res://assets/ui/icons/source/" + str(catalog[key].source)
		var f := FileAccess.open(src_path, FileAccess.WRITE)
		f.store_string(neutral_svg)
		f.close()
		# Write 4x4 pixel-art 16-frame atlas PNG into canonical frames/<category>/<key>.png
		DirAccess.make_dir_recursive_absolute(str(job.atlas).get_base_dir())
		var save_err := atlas.save_png(job.atlas)
		if save_err != OK:
			push_error("Atlas save failed: %s" % key)
			quit(save_err)
			return
	print("Compiled ", jobs.size(), " crisp 24x24 pixel-art UI icons + 16-frame pixel atlases")
	quit()
