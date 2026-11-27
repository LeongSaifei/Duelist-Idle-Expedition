extends Control
## Ultra-lightweight, 100% SILENT tactile weather micro-interaction layer for the desktop CampDock.
## Responds to gentle mouse brushing & clicks on natural scenery (never steals building/NPC clicks):
## - Brushing tree canopies scatters seasonal sakura petals / green leaves / maple & ginkgo leaves / snow puffs
## - Gliding over wet puddles sends delicate expanding 1px pixel water ripples across the path
## - Gliding over dry spring/autumn paths gently stirs a few fallen leaves
## Strictly silent so desktop idling/work is never interrupted, and freezes cleanly under reduced motion.

const MAX_PARTICLES := 48
const MAX_RIPPLES := 16

var motion_enabled := true
var _particles: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []
var _last_canopy_ms := -1000
var _last_ground_ms := -1000
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "CampTactileFx"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 202611
	set_process(false)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_particles.clear()
		_ripples.clear()
		set_process(false)
		queue_redraw()


func particle_count() -> int:
	return _particles.size()


func ripple_count() -> int:
	return _ripples.size()


func brush_at(pos: Vector2, season: int, wind: float, wetness: float, snow_depth: float, canopy_rects: Array[Rect2], force := false) -> bool:
	if not motion_enabled or size.x < 40.0 or size.y < 32.0:
		return false
	if pos.y < 32.0:
		return false
	var now_ms := Time.get_ticks_msec()
	var triggered := false

	# 1. Tree canopy brush -> scatter petals, leaves, or snow puffs
	if force or now_ms - _last_canopy_ms >= 150:
		for cr: Rect2 in canopy_rects:
			if cr.has_point(pos):
				_last_canopy_ms = now_ms
				_spawn_canopy_burst(pos, season, wind, snow_depth)
				triggered = true
				break

	# 2. Ground / road brush -> water puddle ripples when wet, or dry leaf swirl in spring/autumn
	if not triggered and pos.y >= size.y * 0.72 and (force or now_ms - _last_ground_ms >= 190):
		if wetness >= 0.12:
			_last_ground_ms = now_ms
			_spawn_ripple(pos)
			triggered = true
		elif (season == 0 or season == 2) and snow_depth < 0.20:
			_last_ground_ms = now_ms
			_spawn_ground_leaves(pos, season, wind)
			triggered = true

	if triggered:
		set_process(true)
		queue_redraw()
	return triggered


func _spawn_canopy_burst(origin: Vector2, season: int, wind: float, snow_depth: float) -> void:
	var is_snow := snow_depth >= 0.16 or season == 3
	var count := 7 if is_snow else 6
	for _i in count:
		if _particles.size() >= MAX_PARTICLES:
			_particles.pop_front()
		var col: Color
		if is_snow:
			col = Color("f4f8fc") if _rng.randf() > 0.25 else Color("dce8f2")
		elif season == 0:
			col = Color("f7c8d4") if _rng.randf() > 0.35 else Color("eba0b4")
		elif season == 1:
			col = Color("6b9c64") if _rng.randf() > 0.4 else Color("89b879")
		else:
			col = Color("d96134") if _rng.randf() > 0.45 else Color("e6b244")
		_particles.append({
			"x": origin.x + _rng.randf_range(-10.0, 10.0),
			"y": origin.y + _rng.randf_range(-6.0, 6.0),
			"vx": wind * 32.0 + _rng.randf_range(-14.0, 14.0),
			"vy": _rng.randf_range(12.0, 26.0) if is_snow else _rng.randf_range(8.0, 20.0),
			"age": 0.0,
			"life": _rng.randf_range(0.85, 1.45),
			"sz": 2.0 if is_snow else (2.5 if _rng.randf() > 0.5 else 2.0),
			"phase": _rng.randf_range(0.0, TAU),
			"snow": is_snow,
			"color": col,
		})


func _spawn_ground_leaves(origin: Vector2, season: int, wind: float) -> void:
	for _i in 4:
		if _particles.size() >= MAX_PARTICLES:
			_particles.pop_front()
		var col := Color("f2bfd0") if season == 0 else (Color("d45d32") if _rng.randf() > 0.45 else Color("dfa93d"))
		_particles.append({
			"x": origin.x + _rng.randf_range(-8.0, 8.0),
			"y": origin.y + _rng.randf_range(-3.0, 3.0),
			"vx": wind * 28.0 + _rng.randf_range(-16.0, 16.0),
			"vy": _rng.randf_range(-18.0, -8.0),
			"age": 0.0,
			"life": _rng.randf_range(0.55, 0.95),
			"sz": 2.0,
			"phase": _rng.randf_range(0.0, TAU),
			"snow": false,
			"gravity": 34.0,
			"color": col,
		})


func _spawn_ripple(origin: Vector2) -> void:
	if _ripples.size() >= MAX_RIPPLES:
		_ripples.pop_front()
	_ripples.append({
		"x": roundf(origin.x),
		"y": roundf(origin.y),
		"age": 0.0,
		"life": 0.65,
	})


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["age"] = float(p.age) + dt
		if float(p.age) >= float(p.life):
			_particles.remove_at(i)
			continue
		var grav := float(p.get("gravity", 6.0 if bool(p.snow) else 3.0))
		p["vy"] = float(p.vy) + grav * dt
		var flutter := sin(float(p.age) * 6.0 + float(p.phase)) * (8.0 if not bool(p.snow) else 4.0)
		p["x"] = float(p.x) + (float(p.vx) + flutter) * dt
		p["y"] = float(p.y) + float(p.vy) * dt
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["age"] = float(r.age) + dt
		if float(r.age) >= float(r.life):
			_ripples.remove_at(i)
	if _particles.is_empty() and _ripples.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	# 1. Crisp 1px expanding elliptical pixel water ripples
	for r: Dictionary in _ripples:
		var u := clampf(float(r.age) / maxf(0.05, float(r.life)), 0.0, 1.0)
		var fade := (1.0 - u) * (1.0 - u)
		var cx := float(r.x)
		var cy := float(r.y)
		var rx := 3.0 + u * 13.0
		var ry := 1.2 + u * 4.2
		_draw_pixel_ellipse(cx, cy, rx, ry, Color(0.84, 0.93, 0.98, 0.56 * fade))
		if u > 0.22:
			var u2 := (u - 0.22) / 0.78
			_draw_pixel_ellipse(cx, cy, 2.0 + u2 * 8.5, 0.8 + u2 * 2.8, Color(0.92, 0.97, 1.0, 0.38 * (1.0 - u2)))

	# 2. Drifting canopy petals / leaves / snow puffs
	for p: Dictionary in _particles:
		var u := clampf(float(p.age) / maxf(0.05, float(p.life)), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.65, 1.0, u)
		var col: Color = p.color
		col.a = fade * 0.90
		var sz := float(p.sz)
		draw_rect(Rect2(roundf(float(p.x)), roundf(float(p.y)), sz, sz if bool(p.snow) else maxf(1.5, sz * 0.75)), col)


func _draw_pixel_ellipse(cx: float, cy: float, rx: float, ry: float, col: Color) -> void:
	if col.a <= 0.02:
		return
	var segs := 16
	var prev := Vector2(roundf(cx + rx), roundf(cy))
	for i in range(1, segs + 1):
		var ang := TAU * float(i) / float(segs)
		var cur := Vector2(roundf(cx + cos(ang) * rx), roundf(cy + sin(ang) * ry))
		draw_line(prev, cur, col, 1.0)
		prev = cur
