extends RefCounted
## Compose AI-authored actors with fixed building art. All positions are source pixels.
const Paths = preload("res://scripts/backgrounds/background_paths.gd")
const FRAME_COUNT := 48
var actors := {}

func prepare() -> void:
	for role in ["traveler", "smith", "merchant", "visitor", "guard", "worker"]:
		var source := Image.load_from_file(Paths.SOURCE + "town-life/" + role + ".png")
		var poses: Array = []
		var max_height := 1
		# The generator left a slightly wider gap between rows than a strict half split.
		var divider := roundi(source.get_height() * 0.525)
		for i in 8:
			var left := roundi((i % 4) * source.get_width() / 4.0)
			var right := roundi(((i % 4) + 1) * source.get_width() / 4.0)
			var top := 0 if i < 4 else divider
			var bottom := divider if i < 4 else source.get_height()
			var tile := source.get_region(Rect2i(left, top, right - left, bottom - top))
			_clean_alpha(tile)
			var used := tile.get_used_rect()
			var baseline := used.end.y
			# A lowered bucket can extend below the shoes; anchor the worker by his feet.
			if role == "worker":
				baseline = tile.get_region(Rect2i(0, 0, int(tile.get_width() * 0.60), tile.get_height())).get_used_rect().end.y
			var total := 0.0
			var weight := 0.0
			for y in range(maxi(used.position.y, baseline - 28), baseline):
				for x in tile.get_width():
					if role == "worker" and x > tile.get_width() * 0.60:
						continue
					var alpha := tile.get_pixel(x, y).a
					total += x * alpha
					weight += alpha
			var center := total / maxf(1.0, weight)
			poses.append({"image": tile.get_region(used), "anchor": Vector2(center - used.position.x, baseline - used.position.y)})
			max_height = maxi(max_height, used.size.y)
		actors[role] = {"poses": poses, "height": max_height}
		print("TOWN_NPC_READY %s: 8 poses" % role)
	# A walking guard uses the civilian stride with the guard's ochre work jacket.
	var walking: Dictionary = actors.traveler.duplicate(true)
	for pose in walking.poses:
		var image: Image = pose.image.duplicate() as Image
		for y in image.get_height():
			for x in image.get_width():
				var c := image.get_pixel(x, y)
				if c.a > 0 and c.b > c.r * 1.10 and c.b > c.g * 1.04:
					var shade := maxf(c.r, maxf(c.g, c.b))
					image.set_pixel(x, y, Color(shade * 1.25, shade * 0.85, shade * 0.37, c.a))
		pose.image = image
	actors.guard_walk = walking

func compose(baselines: Array[Image], spec: Dictionary) -> Array[Image]:
	var frames: Array[Image] = []
	for i in FRAME_COUNT:
		var base: Image = baselines[i % baselines.size()]
		var frame := base.duplicate() as Image
		_render(frame, base, spec, (i + int(spec.get("phase_offset", 0))) % FRAME_COUNT)
		frames.append(frame)
	return frames

func _render(frame: Image, base: Image, spec: Dictionary, tick: int) -> void:
	var mode: String = spec.mode
	var phase := TAU * tick / FRAME_COUNT
	if mode == "lantern":
		_lantern(frame, tick)
		return
	var opening := _opening(tick)
	if spec.has("door"):
		_slide_door(frame, base, _box(spec.door), opening, spec.get("door_style", "slide") == "gate")
	if spec.has("curtain"):
		var lift := maxf(0.0, 1.0 - absf(tick - 9.0) / 5.0) + maxf(0.0, 1.0 - absf(tick - 38.0) / 5.0)
		_lift_curtain(frame, base, _box(spec.curtain), lift)
	if mode == "draw_water":
		_bucket(frame, base, _box(spec.bucket), phase)
	var foot := Vector2(spec.foot[0], spec.foot[1])
	var pose := 0
	var visible := true
	var flip: bool = spec.get("flip", false)
	var opacity := 1.0
	var indoor := false
	var role: String = spec.actor
	match mode:
		"doorway", "patrol":
			if tick < 7 or tick >= 43:
				visible = false
			elif tick < 18:
				if mode == "patrol":
					role = "guard_walk"
				var walk := float(tick - 7) / 10.0
				foot = foot.lerp(Vector2(spec.destination[0], spec.destination[1]), walk)
				pose = (tick - 7) % 8
				flip = float(spec.destination[0]) < float(spec.foot[0])
				opacity = minf(1.0, (tick - 6) / 3.0)
				indoor = tick < 10
			elif tick < 27:
				foot = Vector2(spec.destination[0], spec.destination[1])
				pose = 0 if mode == "doorway" else clampi((tick - 18) / 2, 0, 7)
				flip = float(spec.destination[0]) < float(spec.foot[0])
			elif tick < 40:
				if mode == "patrol":
					role = "guard_walk"
				var walk := float(tick - 27) / 12.0
				foot = Vector2(spec.destination[0], spec.destination[1]).lerp(foot, walk)
				pose = (tick - 27) % 8
				flip = float(spec.destination[0]) > float(spec.foot[0])
				opacity = minf(1.0, (40 - tick) / 3.0)
				indoor = tick >= 37
			else:
				visible = false
		"hammer":
			pose = tick % 8 if tick < 32 else 0
		"serve", "pray":
			# Hold the neutral pose before and after a single deliberate gesture.
			pose = clampi((tick - 8) / 4, 0, 7)
		"draw_water":
			pose = (tick / 3) % 8
		"carry":
			var offset := (1.0 - cos(phase)) * 0.5
			foot = foot.lerp(Vector2(spec.destination[0], spec.destination[1]), offset)
			pose = [0, 5, 6, 7][(tick / 2) % 4] if tick < 32 else clampi((tick - 32) / 2, 0, 7)
			flip = tick >= 24
		"lookout":
			pose = clampi((tick - 8) / 4, 0, 7)
			foot.x += roundf(sin(phase) * 2.0)
	if visible:
		var foreground := frame.duplicate() as Image if spec.has("curtain") else base
		var mask := _box(spec.activity_mask) if spec.has("activity_mask") and (mode == "lookout" or indoor) else Rect2i(Vector2i.ZERO, frame.get_size())
		_stamp(frame, role, pose, foot, spec.height, flip, opacity, mask)
		for values in spec.get("occluders", []):
			if mode != "doorway" or indoor:
				var rect := _box(values)
				frame.blit_rect(foreground, rect, rect.position)
	if mode == "hammer" and tick < 32 and tick % 8 in [4, 5]:
		for n in 3:
			var p := Vector2i(234 - n * 5, 220 - n * 4 - (tick % 2) * 3)
			frame.fill_rect(Rect2i(p, Vector2i(2, 2)), Color("edb353"))

func _opening(tick: int) -> float:
	if tick < 3 or tick >= 45:
		return 0.0
	if tick < 7:
		return float(tick - 3) / 4.0
	if tick < 39:
		return 1.0
	return clampf((45.0 - tick) / 6.0, 0, 1)

func _box(values: Array) -> Rect2i:
	return Rect2i(int(values[0]), int(values[1]), int(values[2]), int(values[3]))

func _slide_door(frame: Image, base: Image, rect: Rect2i, openness: float, gate := false) -> void:
	if openness <= 0:
		return
	if gate:
		# An outdoor gate opens onto the scenery, retaining the panel silhouette.
		frame.fill_rect(rect, Color.TRANSPARENT)
		var half := rect.size.x / 2
		var width := maxi(2, roundi(half * (1.0 - openness * 0.94)))
		for side in 2:
			var leaf := base.get_region(Rect2i(rect.position + Vector2i(side * half, 0), Vector2i(half, rect.size.y)))
			leaf.resize(width, rect.size.y, Image.INTERPOLATE_NEAREST)
			var x := rect.position.x if side == 0 else rect.end.x - width
			frame.blit_rect(leaf, Rect2i(Vector2i.ZERO, leaf.get_size()), Vector2i(x, rect.position.y))
		return
	frame.fill_rect(rect, Color("1a1917"))
	var amount := roundi(rect.size.x * openness * 0.84)
	var visible_width := rect.size.x - amount
	if visible_width > 0:
		# Slide the original panel inside its jamb, preserving its original pixel art.
		frame.blit_rect(base, Rect2i(rect.position, Vector2i(visible_width, rect.size.y)), rect.position + Vector2i(amount, 0))

func _bucket(frame: Image, base: Image, rect: Rect2i, phase: float) -> void:
	var offset := roundi((1.0 - cos(phase)) * 4.0)
	frame.fill_rect(rect.grow_individual(0, 0, 0, 8), Color("181815"))
	frame.blit_rect(base, rect, rect.position + Vector2i(0, offset))
	frame.fill_rect(Rect2i(rect.position.x + rect.size.x / 2, rect.position.y - 5, 2, offset + 7), Color("78654a"))

func _lift_curtain(frame: Image, base: Image, rect: Rect2i, amount: float) -> void:
	if amount <= 0:
		return
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var ink := base.get_pixel(x, y)
			if ink.a > 0.9 and ink.b > ink.r * 1.08 and ink.b > ink.g * 1.015:
				frame.set_pixel(x, y, Color("171b18"))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var ink := base.get_pixel(x, y)
			if ink.a <= 0.9 or ink.b <= ink.r * 1.08 or ink.b <= ink.g * 1.015:
				continue
			var across := float(x - rect.position.x) / rect.size.x
			var down := float(y - rect.position.y) / rect.size.y
			var shift := roundi(8.0 * amount * sin(PI * across) * down * down)
			frame.set_pixel(x, y - shift, ink)

func _stamp(frame: Image, role: String, pose: int, foot: Vector2, height: float, flip: bool, opacity: float, mask: Rect2i) -> void:
	var model: Dictionary = actors[role]
	var data: Dictionary = model.poses[pose]
	var image: Image = data.image.duplicate() as Image
	var factor := height / float(model.height)
	# Quantize through a three-pixel grid to match the existing chunky architecture.
	var logical := Vector2i(maxi(1, roundi(image.get_width() * factor / 3.0)), maxi(1, roundi(image.get_height() * factor / 3.0)))
	image.resize(logical.x, logical.y, Image.INTERPOLATE_NEAREST)
	image.resize(logical.x * 3, logical.y * 3, Image.INTERPOLATE_NEAREST)
	var anchor: Vector2 = data.anchor * factor
	if flip:
		image.flip_x()
		anchor.x = image.get_width() - anchor.x
	var position := Vector2i((foot - anchor).round())
	for y in image.get_height():
		for x in image.get_width():
			var point := position + Vector2i(x, y)
			if not mask.has_point(point) or not Rect2i(Vector2i.ZERO, frame.get_size()).has_point(point):
				continue
			var ink := image.get_pixel(x, y)
			if ink.a <= 0:
				continue
			ink.a *= opacity
			frame.set_pixelv(point, frame.get_pixelv(point).blend(ink))

func _lantern(frame: Image, tick: int) -> void:
	var phase := TAU * tick / FRAME_COUNT
	# Moths orbit around the lamp chamber; the original stone pedestal never moves.
	for n in 2:
		var angle := phase + n * PI
		var point := Vector2i(roundi(51 + cos(angle) * (31 + n * 4)), roundi(72 + sin(angle * 2) * 18))
		var color := Color("e1c47d") if tick % 4 < 2 else Color("c6b391")
		frame.fill_rect(Rect2i(point, Vector2i(2, 2)), color)
		frame.fill_rect(Rect2i(point + Vector2i(-2 if tick % 2 == 0 else 2, -1), Vector2i(2, 1)), Color("c4c0a6"))

func _clean_alpha(image: Image) -> void:
	var w := image.get_width()
	var h := image.get_height()
	for y in h:
		for x in w:
			var c := image.get_pixel(x, y)
			c.a = 1.0 if c.a >= 0.70 else 0.0
			image.set_pixel(x, y, c)
	var visited := PackedByteArray()
	visited.resize(w * h)
	var components: Array = []
	var biggest := 0
	for y in h:
		for x in w:
			var start := y * w + x
			if visited[start] or image.get_pixel(x, y).a == 0:
				continue
			var queue := PackedInt32Array([start])
			visited[start] = 1
			var read := 0
			while read < queue.size():
				var point: int = queue[read]
				read += 1
				var px := point % w
				var py := point / w
				for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var next: Vector2i = Vector2i(px, py) + step
					if next.x < 0 or next.y < 0 or next.x >= w or next.y >= h:
						continue
					var key: int = next.y * w + next.x
					if not visited[key] and image.get_pixelv(next).a > 0:
						visited[key] = 1
						queue.append(key)
			biggest = maxi(biggest, queue.size())
			components.append(queue)
	for component in components:
		if component.size() >= maxi(16, int(biggest * 0.005)):
			continue
		for pixel in component:
			image.set_pixel(pixel % w, pixel / w, Color.TRANSPARENT)
