extends Node2D
## Ground cells follow the width of the camp, including across window resizes.
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const CELLS := 120
const PILE_CAPACITY := 32
const CELL_PIXELS := 10
const PILE_HEIGHT := 16
class Leaf:
	var tree: Control
	var offset: Vector2
	var velocity: Vector2
	var phase: float
	var ground_origin_x: float
	var pigment: int
	var color: Color

	func position_in_camp(width: float) -> Vector2:
		return offset + (tree.position if tree else Vector2(ground_origin_x * width, 0.0))

@onready var trees: Array[Control] = [$"../CherryTree01", $"../MapleTree01", $"../Ginkgo02"]
@onready var ground: TextureRect = $"../LeafPiles"
var leaves: Array[Leaf] = []
var piles := PackedByteArray()
var pigments := PackedByteArray()
var pile_peaks := PackedFloat32Array()
var surface := Vector2.ZERO
var ground_image: Image
var ground_dirty := false
var wind := 0.0
var season := 0
var rain_rate := 0.0
var hail_rate := 0.0
var weather_id := 0
var season_progress := 0.5
var emission_credit := 0.0
var lift_credit := 0.0
var motion_enabled := true
var random := RandomNumberGenerator.new()

var _redraw_clock := MotionGuard.RedrawClock.new()

func _ready() -> void:
	piles.resize(CELLS)
	pigments.resize(CELLS * PILE_CAPACITY)
	pile_peaks.resize(CELLS)
	# Exported windows may not have laid out the bottom-anchored strip yet.
	ground.custom_minimum_size.y = PILE_HEIGHT
	var height := maxi(PILE_HEIGHT, roundi(ground.size.y))
	ground_image = Image.create_empty(CELLS * CELL_PIXELS, height, false, Image.FORMAT_RGBA8)
	ground.texture = ImageTexture.create_from_image(ground_image)
	MotionGuard.bind(self, _sync_processing)

func set_surface(moisture: float, snow_depth: float) -> void:
	var next := Vector2(clampf(moisture, 0.0, 1.0), clampf(snow_depth, 0.0, 1.0))
	if surface != next:
		surface = next
		ground.material.set_shader_parameter("surface", surface)

func set_conditions(new_season: int, new_wind: float) -> void:
	if season != new_season:
		leaves.clear()
		if season != 3 and new_season != 3 and surface.y == 0.0:
			_clear_ground()
		emission_credit = 0.0
		lift_credit = 0.0
		queue_redraw()
	season = new_season
	wind = new_wind
	_sync_processing()


func set_weather_detail(new_rain_rate: float, new_hail: float, new_weather_id: int, new_season_progress := 0.5) -> void:
	rain_rate = maxf(new_rain_rate, 0.0)
	hail_rate = clampf(new_hail, 0.0, 1.0)
	weather_id = new_weather_id
	season_progress = clampf(new_season_progress, 0.0, 1.0)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	visible = enabled
	_sync_processing()

func _sync_processing() -> void:
	set_process(motion_enabled and MotionGuard.visible(self) and (season != 3 or not leaves.is_empty() or piles.count(0) < CELLS))

func _process(delta: float) -> void:
	var strength := absf(wind)
	# Individual leaves occasionally fall in still air. Autumn gusts, spring sakura-blizzards (晴风),
	# and heavy rain / hail shake loose far more petals and leaves!
	var seasonal_rate := 1.0 if season == 2 else (0.62 if season == 0 else 0.16)
	if season == 0:
		# Peak cherry blossom shower in mid-spring (days 6..23), gentler during early buds / late hazakura.
		seasonal_rate *= lerpf(0.65, 1.35, sin(clampf(season_progress, 0.0, 1.0) * PI))
	elif season == 2:
		# Autumn leaf shedding intensifies from early autumn through late autumn while keeping a lively calm baseline.
		seasonal_rate *= lerpf(0.92, 1.38, smoothstep(0.12, 0.85, season_progress))
	var breezy_boost := (1.75 if weather_id == 18 else (1.28 if weather_id == 21 else 1.0)) if strength >= 0.25 else 1.0
	var rain_knockdown := 1.0 + clampf(rain_rate * 0.45 + hail_rate * 1.45, 0.0, 2.2)
	if season != 3:
		emission_credit += delta * seasonal_rate * breezy_boost * rain_knockdown * (0.45 + 9.0 * strength * strength)
	while emission_credit >= 1.0:
		_release_leaf()
		emission_credit -= 1.0
	var width: float = maxf(1.0, get_parent().size.x)
	lift_credit += delta * lift_rate(strength)
	while lift_credit >= 1.0:
		_lift_leaf()
		lift_credit -= 1.0
	_advance_leaves(delta, width)
	if not _redraw_clock.step(delta):
		return
	if ground_dirty:
		ground.texture.update(ground_image)
		ground_dirty = false
	queue_redraw()
	if season == 3 and leaves.is_empty():
		_sync_processing()

func lift_rate(strength: float) -> float:
	var threshold := lerpf(0.45, 0.86, surface.x)
	return 9.0 * smoothstep(threshold, 1.0, strength) * lerpf(1.0, 0.12, surface.x)

func _advance_leaves(delta: float, width: float) -> void:
	for i in range(leaves.size() - 1, -1, -1):
		var leaf := leaves[i]
		leaf.phase += delta * (3.0 + absf(wind) * 2.0)
		var drift := wind * 48.0 + sin(leaf.phase) * 6.0
		leaf.velocity.x = move_toward(leaf.velocity.x, drift, delta * 72.0)
		if leaf.tree == null:
			leaf.velocity.y += 58.0 * delta
		leaf.offset += leaf.velocity * delta
		var at := leaf.position_in_camp(width)
		if at.x < -width / CELLS or at.x > width + width / CELLS:
			leaves.remove_at(i)
			continue
		var cell := clampi(floori(at.x / width * CELLS), 0, CELLS - 1)
		if leaf.velocity.y > 0.0 and at.y >= _pile_surface(cell):
			_deposit(cell, leaf.pigment)
			leaves.remove_at(i)

func _deposit(cell: int, pigment: int) -> void:
	if piles[cell] < PILE_CAPACITY:
		pigments[cell * PILE_CAPACITY + piles[cell]] = pigment
		piles[cell] += 1
		_paint_cell(cell)
		return
	# Let a full mound widen locally. A saturated patch absorbs further landings.
	var downwind := -1 if wind < 0.0 else 1
	for distance in range(1, 3):
		for side in [downwind, -downwind]:
			var next := cell + distance * int(side)
			if next >= 0 and next < CELLS and piles[next] < PILE_CAPACITY:
				pigments[next * PILE_CAPACITY + piles[next]] = pigment
				piles[next] += 1
				_paint_cell(next)
				return

func _pile_surface(cell: int) -> float:
	return _ground_y(cell) - floorf(sqrt(float(piles[cell])))

func _ground_y(cell: int) -> float:
	var h := float(ground_image.get_height()) if ground_image != null else float(PILE_HEIGHT)
	var top := ground.position.y if ground != null else 95.0
	return top + h - 3.5 + 2.0 * sin(cell * 0.29)

func _lift_leaf() -> void:
	# Sample a loose surface leaf. The downwind boundary collects leaves until the wind turns.
	var candidates: Array[int] = []
	var edge := 0 if wind < 0.0 else CELLS - 1
	for cell in CELLS:
		if piles[cell] > 0 and cell != edge:
			candidates.append(cell)
	if candidates.is_empty():
		return
	var cell := candidates[random.randi_range(0, candidates.size() - 1)]
	# The highest leaf is the last to disappear under snow and the first to emerge.
	var buried := smoothstep(pile_peaks[cell] - 0.035, pile_peaks[cell] + 0.035, surface.y)
	if buried >= 1.0 or (buried > 0.0 and random.randf() < buried):
		return
	var leaf := Leaf.new()
	leaf.ground_origin_x = (cell + 0.5) / CELLS
	leaf.offset = Vector2(0.0, _pile_surface(cell) - 1.0)
	leaf.velocity = Vector2(wind * 36.0, -random.randf_range(25.0, 44.0) * absf(wind))
	leaf.phase = random.randf() * TAU
	leaf.pigment = pigments[cell * PILE_CAPACITY + piles[cell] - 1]
	leaf.color = _leaf_color(random.randf(), leaf.pigment).darkened(surface.x * 0.36)
	piles[cell] -= 1
	_paint_cell(cell)
	leaves.append(leaf)

func _release_leaf() -> void:
	var leaf := Leaf.new()
	var tree_index := 0 if season == 0 else random.randi_range(0, trees.size() - 1)
	leaf.tree = trees[tree_index]
	leaf.offset = leaf.tree.size * Vector2(random.randf_range(0.26, 0.74), random.randf_range(0.16, 0.45))
	var canopy_bend: float = leaf.tree.material.get_shader_parameter("canopy_bend_pixels")
	leaf.offset.x += wind * (1.0 - leaf.offset.y / leaf.tree.size.y) * canopy_bend
	leaf.velocity = Vector2(wind * (24.0 if weather_id == 18 else 20.0), random.randf_range(9.0, 15.0) * (1.0 + clampf(rain_rate * 0.30 + hail_rate * 0.60, 0.0, 1.1)))
	leaf.phase = random.randf() * TAU
	leaf.pigment = 1 if (season == 0 and season_progress > 0.78 and random.randf() < 0.45) else season
	leaf.color = _leaf_color(random.randf(), leaf.pigment)
	leaves.append(leaf)

func _leaf_color(tint: float, pigment: int) -> Color:
	match pigment:
		0: return Color("#efb3b6").lerp(Color("#ffe0d4"), tint)
		1: return Color("#537143").lerp(Color("#94a452"), tint)
		_: return Color("#aa4f29").lerp(Color("#e8ad48"), tint)

func _paint_cell(cell: int) -> void:
	# Repaint just the changed pile. The entire ground strip costs one sprite to render.
	var left := cell * CELL_PIXELS
	ground_image.fill_rect(Rect2i(left, 0, CELL_PIXELS, ground_image.get_height()), Color.TRANSPARENT)
	var img_w := ground_image.get_width()
	var img_h := ground_image.get_height()
	if img_w < 3 or img_h < 2:
		return
	var base := clampf(_ground_y(cell) - ground.position.y, 1.0, float(img_h - 1))
	pile_peaks[cell] = 0.0
	for i in piles[cell]:
		var across := fposmod(cell * 0.39 + i * 0.618, 1.0)
		var height := sqrt(float(i)) * (1.0 - 0.76 * absf(2.0 * across - 1.0))
		var x := clampi(left + roundi(across * (CELL_PIXELS - 3)), 0, img_w - 3)
		var y := clampi(roundi(base - height), 1, img_h - 1)
		var tint := _leaf_color(fposmod(cell * 0.21 + i * 0.39, 1.0), pigments[cell * PILE_CAPACITY + i])
		# Alpha stores local burial depth. Zero is reserved for transparent terrain.
		tint.a = clampf((2.0 + base - y) / 10.0, 0.05, 1.0)
		ground_image.fill_rect(Rect2i(x, y, 3, 1), tint)
		tint.a = minf(1.0, tint.a + 0.1)
		ground_image.set_pixel(x + 1, y - 1, tint.lightened(0.15))
		pile_peaks[cell] = maxf(pile_peaks[cell], tint.a)
	ground_dirty = true

func snapshot(day: int) -> Dictionary:
	return {"season": season, "day": day, "piles": piles.duplicate(), "pigments": pigments.duplicate()}

func _clear_ground() -> void:
	piles.fill(0)
	pile_peaks.fill(0.0)
	ground_image.fill(Color.TRANSPARENT)
	ground.texture.update(ground_image)
	ground_dirty = false

func restore(saved: Variant, day: int, season_locked: bool) -> void:
	_clear_ground()
	leaves.clear()
	lift_credit = 0.0
	emission_credit = 0.0
	queue_redraw()
	if not saved is Dictionary or not saved.get("season") is int or not saved.get("day") is int:
		return
	var original: int = saved.season
	if original < 0 or original > 3:
		return
	var overwintered: bool = original == 2 and season == 0 and day > saved.day
	if original != season and original != 3 and season != 3 and not overwintered and surface.y == 0.0:
		return
	var max_age := 92 if original == season else (276 if overwintered else 184)
	if not season_locked and (day < saved.day or day - saved.day > max_age):
		return
	var stored: Variant = saved.get("piles")
	if stored is PackedByteArray and stored.size() == CELLS:
		var colors: Variant = saved.get("pigments")
		if colors is PackedByteArray and colors.size() == pigments.size():
			pigments = colors.duplicate()
		else:
			pigments.fill(clampi(original, 0, 2))
		for i in CELLS:
			piles[i] = mini(stored[i], PILE_CAPACITY)
			if piles[i] > 0:
				_paint_cell(i)
		ground.texture.update(ground_image)
		ground_dirty = false
		_sync_processing()

func _draw() -> void:
	for leaf in leaves:
		var at := leaf.position_in_camp(get_parent().size.x).round()
		var tint := leaf.color
		var tip := Vector2(1.0, signf(sin(leaf.phase)))
		draw_line(at - tip, at + tip, tint, 1.0)
		draw_rect(Rect2(at, Vector2.ONE), tint.lightened(0.16))
