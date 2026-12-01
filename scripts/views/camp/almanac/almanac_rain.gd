extends Control
## Near-field rain. Each streak ends exactly where its splash begins, on a live UI edge.
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const Calendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const FAN := [-1.0, 0.13, 0.90]
var cards: Array[Control] = []
var eaves: Array[Control] = []
var page: ScrollContainer
var close_button: Button
var intensity := 0.0
var wind := 0.0
var motion_enabled := true
var elapsed := 0.0

var _redraw_clock := MotionGuard.RedrawClock.new()

func _ready() -> void:
	MotionGuard.bind(self, _sync_playback)

func set_conditions(rate: float, direction: float) -> void:
	intensity = clampf(rate / Calendar.MAX_RAIN, 0.0, 1.0)
	wind = direction
	_sync_playback()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_playback()

func _sync_playback() -> void:
	MotionGuard.sync(self, motion_enabled and intensity > 0.001)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed += delta * lerpf(0.35, 1.0, sqrt(intensity))
	if _redraw_clock.step(delta):
		queue_redraw()

func _draw() -> void:
	if not is_processing() or page == null:
		return
	var viewport_area := Rect2(Vector2.ZERO, size)
	var to_local_space := get_global_transform().affine_inverse()
	var page_area: Rect2 = viewport_area.intersection(to_local_space * page.get_global_rect())
	if page.has_method("hero_plaque_global_rect"):
		var plaque_global: Rect2 = page.hero_plaque_global_rect()
		if plaque_global.has_area():
			var plaque_rect: Rect2 = to_local_space * plaque_global
			if plaque_rect.position.y >= page_area.position.y - 0.5 and plaque_rect.position.y < page_area.end.y:
				var p_start := maxf(plaque_rect.position.x + 6.0, page_area.position.x)
				var p_end := minf(plaque_rect.end.x - 6.0, page_area.end.x)
				if p_end > p_start:
					_draw_edge(p_start, p_end, plaque_rect.position.y, 9001, true)
	for i in cards.size():
		var card := cards[i]
		if not card.is_visible_in_tree() or (card is Label and card.text.is_empty()):
			continue
		var rect: Rect2 = to_local_space * card.get_global_rect()
		var clip := viewport_area if card == close_button else page_area
		if rect.position.y < clip.position.y - 0.5 or rect.position.y >= clip.end.y:
			continue
		var start := maxf(rect.position.x + 4, clip.position.x)
		var end := minf(rect.end.x - 4, clip.end.x)
		if end > start:
			var is_eave := eaves.is_empty() or eaves.has(card)
			_draw_edge(start, end, rect.position.y, i, is_eave)

func _draw_edge(left: float, right: float, y: float, id: int, is_eave: bool) -> void:
	var spacing := 52.0 if is_eave else 82.0
	var lanes := maxi(1, ceili((right - left) / spacing))
	for lane in lanes:
		var seed_value := posmod(hash(Vector2i(id, lane)), 65521)
		var period := (0.62 if is_eave else 0.92) * (0.85 + (seed_value % 17) * 0.025)
		var time := elapsed + seed_value * 0.037
		var cycle := floori(time / period)
		var sequence := posmod(hash(Vector2i(cycle, seed_value)), 65521)
		var threshold := float(sequence % 101) / 101.0
		var density := intensity * (1.12 if is_eave else 0.42)
		var opacity := smoothstep(threshold, threshold + 0.12, density)
		if opacity <= 0.0:
			continue
		var along := (lane + 0.08 + 0.84 * float(sequence % 503) / 503.0) / lanes
		var hit := Vector2(lerpf(left, right, along), y)
		var age := fposmod(time, period) - period * 0.60
		var speed := 295.0 + 240.0 * intensity
		var velocity := Vector2(wind * speed * 0.65, speed)
		if age < 0:
			var head := hit + velocity * age
			var trail := velocity.normalized() * ((10.0 + 12.0 * intensity) if is_eave else (6.0 + 5.0 * intensity))
			var streak_color := Color(0.84, 0.93, 0.98, (0.42 + 0.24 * intensity) * opacity) if is_eave else Color(0.42, 0.57, 0.67, (0.18 + 0.12 * intensity) * opacity)
			draw_line(head - trail, head, streak_color, 1.15 if is_eave else 0.9, true)
		elif age < 0.24:
			_draw_splash(hit, age / 0.24, sequence, opacity, is_eave)

func _draw_splash(hit: Vector2, phase: float, sequence: int, opacity: float, is_eave: bool) -> void:
	var ink := Color(0.88, 0.96, 1.0, (1.0 - phase) * opacity * 0.94) if is_eave else Color(0.38, 0.54, 0.64, (1.0 - phase) * opacity * 0.42)
	var scale := 1.0 if is_eave else 0.68
	var spread := (7.0 + sequence % 6) * (0.65 + intensity * 0.55) * scale
	var radius := 1.0 + spread * phase * 0.7
	draw_line(hit - Vector2(radius, 0), hit + Vector2(radius, 0), ink, 1.2 if is_eave else 0.9, true)
	for i in 3:
		var vx: float = FAN[i]
		var height := (4.0 + ((sequence >> (i * 2)) % 6)) * (0.6 + 0.65 * intensity) * scale
		var offset := Vector2((vx * spread + wind * 2.0) * phase, -4.0 * height * phase * (1.0 - phase))
		var tangent := Vector2(vx * spread, -4.0 * height * (1.0 - 2.0 * phase)).normalized()
		draw_line(hit + offset - tangent * (1.8 * scale), hit + offset, ink, 1.15 if is_eave else 0.85, true)
		draw_circle(hit + offset, lerpf(1.25, 0.65, phase) * scale, ink, true, -1, true)
