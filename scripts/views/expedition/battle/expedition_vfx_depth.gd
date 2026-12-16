extends RefCounted
## Combat Presentation 3.0 Depth, Optics & Visual Storytelling (View-only, zero battle_core impact).
## Drives:
## - Restrained Ukiyo-e tapered Calligraphy Slash Ribbons (matched to combo swing direction)
## - Curved projectile history ribbon trails & airborne ground shadows (2.5D flight height)
## - Independent additive CombatBloom optical halo layer (child of CombatOverlay, zero light-slot usage)
## - Environmental hit interactions: expanding pixel water ripples & ground air-blast leaf/dust gusts
## - Boss/heavy windup Danger Glint + ground ink-cinnabar telegraph ring
## - Persistent 0.85s elemental hit residual particles (fire embers, ice rime, electric arcs, toxin bubbles)
## - Guard / Parry / Shell deflection pixel stamps ("挡" / "反" / "御") & ink-ash dissolve motes.

const MAX_RIBBONS := 14
const MAX_RIPPLES := 16
const MAX_GUSTS := 20
const MAX_SEALS := 10
const MAX_ASH_MOTES := 32
const MAX_STATUS_UNITS := 18
const MAX_BLOOM_SPOTS := 24
const STATUS_DURATION := 0.85
const DANGER_GLINT_THRESHOLD := 0.58

const STATUS_TINTS := {
	"fire": Color("#f58d42", 0.52),
	"ice": Color("#94daf7", 0.52),
	"electric": Color("#bceeff", 0.48),
	"toxin": Color("#8fd162", 0.48),
	"arcane": Color("#be94f5", 0.44),
}

const ELEMENT_POPUP_COLORS := {
	"fire": Color("#ffbe78"),
	"ice": Color("#c2eeff"),
	"electric": Color("#e0f6ff"),
	"toxin": Color("#c2eb92"),
	"arcane": Color("#dec2ff"),
}

var slash_ribbons: Array[Dictionary] = []
var water_ripples: Array[Dictionary] = []
var air_gusts: Array[Dictionary] = []
var guard_seals: Array[Dictionary] = []
var ash_motes: Array[Dictionary] = []
var status_residuals: Dictionary = {}
var danger_glint_fired: Dictionary = {}
var dissolve_audio_fired: Dictionary = {}
var _seed := 31
static var _bloom_tex: ImageTexture


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_bloom_tex = null


static func _soft_bloom_texture() -> ImageTexture:
	if _bloom_tex == null:
		var sz := 64
		var img := Image.create_empty(sz, sz, false, Image.FORMAT_RGBA8)
		var half := float(sz) * 0.5
		for y in sz:
			for x in sz:
				var dx := (float(x) + 0.5 - half) / half
				var dy := (float(y) + 0.5 - half) / half
				var d2 := dx * dx + dy * dy
				if d2 >= 1.0:
					continue
				var edge := 1.0 - smoothstep(0.10, 1.0, sqrt(d2))
				var gauss := exp(-d2 * 4.4) * edge
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(gauss, 0.0, 1.0)))
		_bloom_tex = ImageTexture.create_from_image(img)
	return _bloom_tex


func clear() -> void:
	slash_ribbons.clear()
	water_ripples.clear()
	air_gusts.clear()
	guard_seals.clear()
	ash_motes.clear()
	status_residuals.clear()
	danger_glint_fired.clear()
	dissolve_audio_fired.clear()


func on_motion_disabled(_host: Control = null) -> void:
	slash_ribbons.clear()
	water_ripples.clear()
	air_gusts.clear()
	guard_seals.clear()
	ash_motes.clear()
	status_residuals.clear()
	danger_glint_fired.clear()


func erase_unit(id: String) -> void:
	status_residuals.erase(id)
	danger_glint_fired.erase(id)
	dissolve_audio_fired.erase(id)


func status_tint_for(id: String) -> Color:
	var rec: Variant = status_residuals.get(id, null)
	if not (rec is Dictionary):
		return Color(0.0, 0.0, 0.0, 0.0)
	var d: Dictionary = rec
	var dur := maxf(0.01, float(d.get("duration", STATUS_DURATION)))
	var age := float(d.get("age", 0.0))
	var fade := 1.0 - smoothstep(0.35, 1.0, clampf(age / dur, 0.0, 1.0))
	var base: Color = d.get("tint", Color(0.0, 0.0, 0.0, 0.0))
	return Color(base.r, base.g, base.b, base.a * fade)


static func popup_element_color(material: String) -> Color:
	return ELEMENT_POPUP_COLORS.get(material, Color(0.0, 0.0, 0.0, 0.0))


## Spawns a restrained Ukiyo-e tapered crescent slash ribbon aligned to the attacker's combo swing direction.
func spawn_slash_ribbon(
	host: Control,
	world_center: Vector2,
	facing_dir: Vector2,
	cut_dir: Vector2,
	material: String,
	pigment: Color,
	heavy: bool,
	is_boss: bool,
	combo_idx: int = 1
) -> void:
	if not host._motion_enabled or host.snapshot.get("paused", false) or not host.is_visible_in_tree():
		return
	var dir := facing_dir.normalized() if not facing_dir.is_zero_approx() else Vector2.RIGHT
	var base_angle := dir.angle()
	# Alternate upper-cut / downward-cleave / horizontal sweep by combo index
	var sweep_dir := -1.0 if (combo_idx % 2 == 0) else 1.0
	if dir.x < 0.0:
		sweep_dir = -sweep_dir
	var cut_bias := clampf(cut_dir.normalized().y, -0.55, 0.55) if not cut_dir.is_zero_approx() else 0.0
	var arc_span := (1.88 if is_boss else (1.62 if heavy else 1.38)) * sweep_dir
	var start_angle := base_angle - arc_span * 0.52 + cut_bias * 0.35
	var radius := 0.72 if is_boss else (0.58 if heavy else 0.46)
	var max_width := 0.16 if is_boss else (0.125 if heavy else 0.095)
	_seed = (_seed * 29 + 17) % 9973
	slash_ribbons.append({
		"world": world_center,
		"start_angle": start_angle,
		"arc_span": arc_span,
		"radius": radius,
		"max_width": max_width,
		"color": pigment,
		"material": material,
		"heavy": heavy or is_boss,
		"age": 0.0,
		"duration": 0.165 if (heavy or is_boss) else 0.130,
		"seed": _seed,
	})
	while slash_ribbons.size() > MAX_RIBBONS:
		slash_ribbons.remove_at(0)


## Registers elemental residual visual state, water ripples, ground air-blast gusts, and guard pixel seals on hit.
func register_hit(
	host: Control,
	target_id: String,
	foot_world: Vector2,
	incoming: Vector2,
	material: String,
	pigment: Color,
	heavy: bool,
	is_boss: bool,
	guard_clip: String
) -> void:
	if not host._motion_enabled or host.snapshot.get("paused", false) or not host.is_visible_in_tree():
		return
	var dir := incoming.normalized() if not incoming.is_zero_approx() else Vector2.RIGHT

	# 1. Elemental residual state on struck target (0.85s embers / frost rime / sparks / toxin bubbles)
	if not target_id.is_empty() and guard_clip.is_empty() and STATUS_TINTS.has(material):
		_seed = (_seed * 37 + 11) % 9973
		status_residuals[target_id] = {
			"kind": material,
			"tint": STATUS_TINTS[material],
			"color": pigment,
			"age": 0.0,
			"duration": STATUS_DURATION,
			"seed": _seed,
		}
		while status_residuals.size() > MAX_STATUS_UNITS:
			status_residuals.erase(status_residuals.keys()[0])

	# 2. Guard / Parry / Shell deflection pixel seal (CopyCatalog: battle_ui.json)
	if not guard_clip.is_empty():
		var glyph := GameText.battle_ui("expedition_vfx_depth.seal_guard")
		var fill := Color("#546a78")
		var rim := Color("#dbe7ee")
		if guard_clip == "parry":
			glyph = GameText.battle_ui("expedition_vfx_depth.seal_parry")
			fill = Color("#b8862d")
			rim = Color("#fff4c4")
		elif guard_clip in ["shell_guard", "shield"]:
			glyph = GameText.battle_ui("expedition_vfx_depth.seal_shell")
			fill = Color("#3e7570")
			rim = Color("#d2f0e6")
		guard_seals.append({
			"target_id": target_id,
			"world": foot_world,
			"glyph": glyph,
			"fill": fill,
			"rim": rim,
			"side": -1.0 if dir.x >= 0.0 else 1.0,
			"age": 0.0,
			"duration": 0.44,
		})
		while guard_seals.size() > MAX_SEALS:
			guard_seals.remove_at(0)

	# 3. Environmental interaction: water ripples on wet/water tiles, air-blast gusts on heavy dry impacts
	var surface: String = host._impact_surfaces.get(Vector2i(foot_world.floor()), "dust")
	if surface in ["water", "wet"]:
		spawn_water_ripple(foot_world, 0.82 if (heavy or is_boss) else 0.52, heavy or is_boss)
	elif heavy or is_boss:
		_spawn_air_gust(foot_world, dir, surface, 6 if is_boss else 4)


func spawn_water_ripple(world: Vector2, max_radius: float, double_ring: bool = true) -> void:
	water_ripples.append({
		"world": world,
		"max_radius": max_radius,
		"double": double_ring,
		"age": 0.0,
		"duration": 0.56 if double_ring else 0.44,
	})
	while water_ripples.size() > MAX_RIPPLES:
		water_ripples.remove_at(0)


func _spawn_air_gust(world: Vector2, dir: Vector2, surface: String, count: int) -> void:
	var col := Color("#d8e6ea") if surface == "snow" else (Color("#7e945d") if surface == "dust" else Color("#b8a07a"))
	for i in count:
		_seed = (_seed * 31 + 19 + i * 5) % 9973
		var ang := dir.angle() + (float(i) / maxf(1.0, float(count - 1)) - 0.5) * 1.9 + float(_seed % 7 - 3) * 0.06
		var vel := Vector2.from_angle(ang) * (1.2 + float((_seed / 5) % 6) * 0.22)
		air_gusts.append({
			"x": world.x,
			"y": world.y,
			"z": 0.05 + float(i % 3) * 0.05,
			"vx": vel.x,
			"vy": vel.y * 0.48,
			"vz": 0.72 + float(i % 3) * 0.18,
			"color": col.lightened(0.22) if i % 2 == 0 else col.darkened(0.18),
			"age": 0.0,
			"duration": 0.36 + float(i % 3) * 0.05,
		})
	while air_gusts.size() > MAX_GUSTS:
		air_gusts.remove_at(0)


## Spawns drifting Japanese ink-ash motes while a fallen unit dissolves via actor.gdshader.
func emit_dissolve_motes(host: Control, id: String, foot_world: Vector2, is_boss: bool, progress: float) -> bool:
	var first_trigger := false
	if is_boss and not dissolve_audio_fired.has(id):
		dissolve_audio_fired[id] = true
		first_trigger = true
	if not host._motion_enabled or progress <= 0.02 or progress >= 0.96:
		return first_trigger
	var rate := 2 if is_boss else 1
	if ash_motes.size() >= MAX_ASH_MOTES:
		return first_trigger
	for i in rate:
		_seed = (_seed * 41 + 7 + i * 13) % 9973
		var ox := (float(_seed % 20) / 20.0 - 0.5) * (0.62 if is_boss else 0.38)
		var oy := -float((_seed / 7) % 16) / 16.0 * (0.72 if is_boss else 0.48)
		var col := Color("#f2c268") if (is_boss and i == 0) else (Color("#cf5a32") if i == 0 else Color("#2a221d"))
		ash_motes.append({
			"world": foot_world + Vector2(ox, oy),
			"vx": 0.28 + float(_seed % 7) * 0.06,
			"vy": -0.65 - float((_seed / 11) % 6) * 0.12,
			"color": col,
			"size": 2.5 if is_boss else 2.0,
			"age": 0.0,
			"duration": 0.42 + float(i % 2) * 0.12,
		})
	while ash_motes.size() > MAX_ASH_MOTES:
		ash_motes.remove_at(0)
	return first_trigger


## Polls units for Boss danger-glint telegraph onset; returns array of world positions that crossed threshold this tick.
func poll_danger_glints(host: Control) -> Array[Vector2]:
	var triggered: Array[Vector2] = []
	if not host._motion_enabled or host.snapshot.get("finished", false):
		danger_glint_fired.clear()
		return triggered
	var active_ids := {}
	for unit in host.snapshot.get("units", []):
		if not (unit is Dictionary) or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		if not bool(unit.get("boss", false)):
			continue
		var id: String = host._unit_key(unit)
		if unit.has("windup_progress"):
			var wp := float(unit.get("windup_progress", 0.0))
			if wp >= DANGER_GLINT_THRESHOLD:
				active_ids[id] = true
				if not danger_glint_fired.has(id):
					danger_glint_fired[id] = true
					triggered.append(unit.get("position", Vector2.ZERO))
	for id: String in danger_glint_fired.keys():
		if not active_ids.has(id):
			danger_glint_fired.erase(id)
	return triggered


func advance(delta: float) -> void:
	for i in range(slash_ribbons.size() - 1, -1, -1):
		slash_ribbons[i]["age"] = float(slash_ribbons[i].get("age", 0.0)) + delta
		if float(slash_ribbons[i]["age"]) >= float(slash_ribbons[i].get("duration", 0.14)):
			slash_ribbons.remove_at(i)
	for i in range(water_ripples.size() - 1, -1, -1):
		water_ripples[i]["age"] = float(water_ripples[i].get("age", 0.0)) + delta
		if float(water_ripples[i]["age"]) >= float(water_ripples[i].get("duration", 0.50)):
			water_ripples.remove_at(i)
	for i in range(air_gusts.size() - 1, -1, -1):
		var g: Dictionary = air_gusts[i]
		g["age"] = float(g.get("age", 0.0)) + delta
		if float(g["age"]) >= float(g.get("duration", 0.40)):
			air_gusts.remove_at(i)
			continue
		g["x"] = float(g["x"]) + float(g["vx"]) * delta
		g["y"] = float(g["y"]) + float(g["vy"]) * delta
		g["vz"] = float(g["vz"]) - 2.6 * delta
		g["z"] = maxf(0.0, float(g["z"]) + float(g["vz"]) * delta)
		g["vx"] = float(g["vx"]) * maxf(0.0, 1.0 - delta * 2.2)
		g["vy"] = float(g["vy"]) * maxf(0.0, 1.0 - delta * 2.2)
	for i in range(guard_seals.size() - 1, -1, -1):
		guard_seals[i]["age"] = float(guard_seals[i].get("age", 0.0)) + delta
		if float(guard_seals[i]["age"]) >= float(guard_seals[i].get("duration", 0.44)):
			guard_seals.remove_at(i)
	for i in range(ash_motes.size() - 1, -1, -1):
		var m: Dictionary = ash_motes[i]
		m["age"] = float(m.get("age", 0.0)) + delta
		if float(m["age"]) >= float(m.get("duration", 0.46)):
			ash_motes.remove_at(i)
			continue
		var w: Vector2 = m["world"]
		m["world"] = w + Vector2(float(m["vx"]) * delta, float(m["vy"]) * delta)
	for id: String in status_residuals.keys():
		var rec: Dictionary = status_residuals[id]
		rec["age"] = float(rec.get("age", 0.0)) + delta
		if float(rec["age"]) >= float(rec.get("duration", STATUS_DURATION)):
			status_residuals.erase(id)


## Draws water ripples, airborne projectile ground shadows, and boss danger ground telegraph rings (BEFORE actors).
func draw_ground_depth(host: Control, cell: Vector2) -> void:
	var origin: Vector2 = host._board_rect().position
	var world_xform: Transform2D = host.world_draw_transform()

	# 1. Expanding pixel water ripples on wet/water impacts
	if host._motion_enabled:
		for rip: Dictionary in water_ripples:
			var dur := maxf(0.01, float(rip.get("duration", 0.50)))
			var t := clampf(float(rip.get("age", 0.0)) / dur, 0.0, 1.0)
			var ease_t := 1.0 - pow(1.0 - t, 2.0)
			var fade := 1.0 - smoothstep(0.30, 1.0, t)
			if fade <= 0.02:
				continue
			var center: Vector2 = origin + (rip.get("world", Vector2.ZERO) as Vector2) * cell
			var rad := float(rip.get("max_radius", 0.65)) * cell.x * (0.20 + 0.80 * ease_t)
			host.draw_set_transform_matrix(world_xform * Transform2D(0.0, Vector2(1.0, 0.38), 0.0, center))
			host.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color("#20343a", fade * 0.42), 2.8, true)
			host.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 20, Color("#d4edf0", fade * 0.78), 1.4, true)
			if bool(rip.get("double", false)) and t > 0.16:
				var r2 := rad * 0.62
				host.draw_arc(Vector2.ZERO, r2, 0.0, TAU, 16, Color("#e4f6f8", fade * 0.60), 1.1, true)

	# 2. Airborne projectile ground shadows (sells true 2.5D arc height!)
	if not host.snapshot.get("finished", false):
		for shot: Dictionary in host._combat_light.shots:
			var lift := float(shot.get("height", 0.0))
			if lift <= 0.03:
				continue
			var gw: Vector2 = shot.get("ground_world", Vector2.ZERO)
			if gw == Vector2.ZERO:
				continue
			var gpos: Vector2 = origin + gw * cell
			var h_factor := clampf(1.0 - lift * 0.42, 0.38, 1.0)
			var rx := clampf(cell.x * 0.12 * h_factor, 2.5, 8.0)
			var ry := maxf(1.2, rx * 0.38)
			var alpha := clampf(0.32 * h_factor, 0.10, 0.34)
			host.draw_set_transform_matrix(world_xform * Transform2D(0.0, Vector2(rx, ry), 0.0, gpos))
			host.draw_circle(Vector2.ZERO, 1.0, Color("#15110e", alpha))

	# 3. Boss windup ground ink-cinnabar danger telegraph ring
	if host._motion_enabled and not host.snapshot.get("finished", false):
		for unit in host.snapshot.get("units", []):
			if not (unit is Dictionary) or not bool(unit.get("boss", false)):
				continue
			if float(unit.get("hp", 0.0)) <= 0.0 or not unit.has("windup_progress"):
				continue
			var wp := float(unit.get("windup_progress", 0.0))
			if wp < DANGER_GLINT_THRESHOLD:
				continue
			var k := smoothstep(DANGER_GLINT_THRESHOLD, 1.0, wp)
			var id: String = host._unit_key(unit)
			var sprite: AnimatedSprite2D = host._sprites.get(id)
			var foot: Vector2 = sprite.position if sprite != null else origin + Vector2(host._grounded_position(unit.get("position", Vector2.ZERO), unit.get("position", Vector2.ZERO))) * cell
			var rad := cell.x * lerpf(0.86, 0.56, k)
			var a := 0.28 + 0.46 * k
			host.draw_set_transform_matrix(world_xform * Transform2D(0.0, Vector2(1.0, 0.38), 0.0, foot + Vector2(0.0, cell.y * 0.02)))
			for seg in 6:
				var a0: float = float(host._art_clock) * 1.4 + float(seg) * (TAU / 6.0)
				host.draw_arc(Vector2.ZERO, rad, a0, a0 + 0.56, 6, Color("#241410", a * 0.62), 3.2, true)
				host.draw_arc(Vector2.ZERO, rad, a0 + 0.03, a0 + 0.53, 6, Color("#d45238", a * 0.90), 1.6, true)

	host.draw_set_transform_matrix(world_xform)


## Draws curved projectile history trails, Ukiyo-e tapered slash ribbons, boss danger glints,
## elemental residual motes, air gusts, ash motes, and guard/parry pixel seals on CombatOverlay (board-local).
func draw_overlay_depth(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	var origin: Vector2 = host._board_rect().position
	var pixel := clampf(roundf(cell.x / 40.0), 1.5, 3.0)

	# 1. Curved projectile history trails
	if not host.snapshot.get("finished", false):
		for shot: Dictionary in host._combat_light.shots:
			var hist: Array = shot.get("history", [])
			if hist.size() < 2:
				continue
			var art: Dictionary = shot.get("art", {})
			var pigment: Color = art.get("pigment", art.get("color", Color("#e8c88c")))
			var n := hist.size()
			for i in range(n - 1):
				var frac := float(i + 1) / float(n)
				var p0: Vector2 = (hist[i] as Vector2) * cell
				var p1: Vector2 = (hist[i + 1] as Vector2) * cell
				var w := maxf(1.0, pixel * (0.45 + 1.05 * frac))
				canvas.draw_line(p0.round(), p1.round(), Color("#221a14", frac * 0.34), w + 1.4)
				canvas.draw_line(p0.round(), p1.round(), Color(pigment.lightened(0.28 * frac), frac * 0.72), w)

	# 2. Restrained Ukiyo-e tapered crescent slash ribbons
	for rib: Dictionary in slash_ribbons:
		var dur := maxf(0.01, float(rib.get("duration", 0.13)))
		var t := clampf(float(rib.get("age", 0.0)) / dur, 0.0, 1.0)
		var center: Vector2 = (rib.get("world", Vector2.ZERO) as Vector2) * cell
		var start_a := float(rib.get("start_angle", 0.0))
		var span := float(rib.get("arc_span", 1.4))
		var rad := float(rib.get("radius", 0.48)) * cell.x
		var max_w := float(rib.get("max_width", 0.10)) * cell.x
		var col: Color = rib.get("color", Color("#ffe4a8"))
		# Sweeps out rapidly (0..0.35), then retracts from tail to tip (0.35..1.0)
		var head_u := clampf(t / 0.35, 0.0, 1.0)
		var tail_u := smoothstep(0.18, 1.0, t)
		if head_u - tail_u <= 0.04:
			continue
		var fade := 1.0 - smoothstep(0.45, 1.0, t)
		var steps := 7
		var outer_pts := PackedVector2Array()
		var inner_pts := PackedVector2Array()
		var ink_outer := PackedVector2Array()
		for s in range(steps + 1):
			var u := lerpf(tail_u, head_u, float(s) / float(steps))
			var ang := start_a + span * u
			var dir_v := Vector2.from_angle(ang)
			# Tapered profile: razor-thin at tail, widest near leading blade edge, pointed at tip
			var local_u := float(s) / float(steps)
			var taper := sin(pow(local_u, 0.72) * PI)
			var w := maxf(1.2, max_w * taper * (0.45 + 0.55 * fade))
			# Keep subpixel arc points distinct as the ribbon retracts.
			outer_pts.append(center + dir_v * (rad + w * 0.45))
			inner_pts.append(center + dir_v * (rad - w * 0.75))
			ink_outer.append(center + dir_v * (rad + w * 0.45 + pixel * 0.9))
		var poly := PackedVector2Array()
		var ink_poly := PackedVector2Array()
		for s in range(steps + 1):
			poly.append(outer_pts[s])
			ink_poly.append(ink_outer[s])
		for s in range(steps, -1, -1):
			poly.append(inner_pts[s])
			ink_poly.append(inner_pts[s])
		canvas.draw_colored_polygon(ink_poly, Color("#221812", fade * 0.72))
		canvas.draw_colored_polygon(poly, Color(col, fade * 0.84))
		# Crisp ivory leading edge highlight along outer blade rim
		canvas.draw_polyline(outer_pts, Color("#fff8e6", fade * 0.96), maxf(1.2, pixel * 0.85), false)
		# 2 tangential ink-droplet flicks off the leading tip
		if t < 0.72:
			var tip_ang := start_a + span * head_u
			var tip_pt := center + Vector2.from_angle(tip_ang) * rad
			var tan_dir := Vector2.from_angle(tip_ang + (PI * 0.5 if span >= 0.0 else -PI * 0.5))
			for d in 2:
				var fpt := (tip_pt + tan_dir * (cell.x * (0.08 + float(d) * 0.08 + t * 0.18))).round()
				canvas.draw_rect(Rect2(fpt, Vector2(pixel, pixel)), Color("#fff4d8" if d == 0 else "#2a1e16", fade * 0.88))

	# 3. Ground air-blast leaf/dust gust motes
	for g: Dictionary in air_gusts:
		var dur := maxf(0.01, float(g.get("duration", 0.40)))
		var t := clampf(float(g.get("age", 0.0)) / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.45, 1.0, t)
		var pt := (Vector2(float(g["x"]), float(g["y"]) - float(g["z"])) * cell).round()
		var col: Color = g.get("color", Color("#b8a07a"))
		canvas.draw_rect(Rect2(pt, Vector2(pixel * 1.2, pixel * 0.8)), Color(col, fade * 0.86))

	# 4. Boss windup Danger Glint (sharp crimson-gold 4-point star at weapon/eye socket)
	if not host.snapshot.get("finished", false):
		for unit in host.snapshot.get("units", []):
			if not (unit is Dictionary) or not bool(unit.get("boss", false)):
				continue
			if float(unit.get("hp", 0.0)) <= 0.0 or not unit.has("windup_progress"):
				continue
			var wp := float(unit.get("windup_progress", 0.0))
			if wp < DANGER_GLINT_THRESHOLD:
				continue
			var k := smoothstep(DANGER_GLINT_THRESHOLD, 1.0, wp)
			var id: String = host._unit_key(unit)
			var sprite: AnimatedSprite2D = host._sprites.get(id)
			if sprite == null:
				continue
			var head_h: float = host._head_height(id)
			var face_x := -1.0 if sprite.flip_h else 1.0
			var glint_pos := (sprite.position - origin + Vector2(face_x * cell.x * 0.18, -head_h * 0.72)).round()
			var pulse := sin(k * PI)
			var arm := cell.x * (0.18 + 0.30 * pulse)
			var sub := arm * 0.55
			var a := 0.55 + 0.45 * pulse
			canvas.draw_line((glint_pos - Vector2(arm, 0.0)).round(), (glint_pos + Vector2(arm, 0.0)).round(), Color("#28120e", a * 0.82), pixel * 2.1)
			canvas.draw_line((glint_pos - Vector2(0.0, sub)).round(), (glint_pos + Vector2(0.0, sub)).round(), Color("#28120e", a * 0.82), pixel * 1.8)
			canvas.draw_line((glint_pos - Vector2(arm, 0.0)).round(), (glint_pos + Vector2(arm, 0.0)).round(), Color("#ff6b4a", a), pixel * 1.2)
			canvas.draw_line((glint_pos - Vector2(0.0, sub)).round(), (glint_pos + Vector2(0.0, sub)).round(), Color("#ffcf70", a), pixel * 1.0)
			canvas.draw_rect(Rect2((glint_pos - Vector2.ONE * pixel).round(), Vector2.ONE * pixel * 2.0), Color("#fffbe8", a))

	# 5. Persistent 0.85s elemental hit residual motes on affected units
	for id: String in status_residuals.keys():
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		if sprite == null:
			continue
		var rec: Dictionary = status_residuals[id]
		var dur := maxf(0.01, float(rec.get("duration", STATUS_DURATION)))
		var age := float(rec.get("age", 0.0))
		var t := clampf(age / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, t)
		var kind := String(rec.get("kind", "fire"))
		var sv := int(rec.get("seed", 13))
		var foot_local := sprite.position - origin
		var h: float = maxf(cell.y * 0.42, host._head_height(id))
		match kind:
			"fire":
				for i in 2:
					var ph := fposmod(age * 2.1 + float(i) * 0.5, 1.0)
					var px := sin(ph * TAU + float(sv + i)) * cell.x * 0.14
					var py := -h * (0.25 + ph * 0.75)
					var pt := (foot_local + Vector2(px, py)).round()
					canvas.draw_rect(Rect2(pt, Vector2(pixel, pixel)), Color("#ffad52" if ph < 0.6 else "#5a4d45", fade * sin(ph * PI) * 0.90))
			"ice":
				for i in 2:
					var ang := float(sv % 7) + float(i) * 2.6 + age * 1.4
					var pt := (foot_local + Vector2(cos(ang) * cell.x * 0.18, -h * (0.28 + float(i) * 0.34))).round()
					canvas.draw_rect(Rect2(pt, Vector2(pixel, pixel)), Color("#d6f4ff", fade * 0.85))
			"electric":
				if int(age * 24.0) % 2 == 0:
					var p0 := (foot_local + Vector2(-cell.x * 0.14, -h * 0.55)).round()
					var pm := (foot_local + Vector2(cell.x * 0.04, -h * 0.68)).round()
					var p1 := (foot_local + Vector2(cell.x * 0.16, -h * 0.44)).round()
					canvas.draw_polyline(PackedVector2Array([p0, pm, p1]), Color("#ddf6ff", fade * 0.92), 1.3)
			"toxin":
				for i in 2:
					var ph := fposmod(age * 1.6 + float(i) * 0.5, 1.0)
					var pt := (foot_local + Vector2((float(i) - 0.5) * cell.x * 0.20, -h * (0.20 + ph * 0.65))).round()
					canvas.draw_rect(Rect2(pt, Vector2(pixel, pixel)), Color("#a9e378", fade * sin(ph * PI) * 0.86))

	# 6. Drifting ink-ash dissolve motes
	for m: Dictionary in ash_motes:
		var dur := maxf(0.01, float(m.get("duration", 0.46)))
		var t := clampf(float(m.get("age", 0.0)) / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.45, 1.0, t)
		var pt := ((m.get("world", Vector2.ZERO) as Vector2) * cell).round()
		var sz := clampf(float(m.get("size", 2.0)) * (cell.x / 50.0), 1.5, 3.0)
		canvas.draw_rect(Rect2(pt, Vector2(sz, sz)), Color(m.get("color", Color("#2a221d")), fade * 0.92))

	# 7. Guard / Parry / Shell deflection pixel stamps ("挡" / "反" / "御")
	var bold_font: Font = host.VfxCanvas.UI.Typography.HEADING
	for seal: Dictionary in guard_seals:
		var dur := maxf(0.01, float(seal.get("duration", 0.44)))
		var t := clampf(float(seal.get("age", 0.0)) / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, t)
		if fade <= 0.02:
			continue
		var tid := String(seal.get("target_id", ""))
		var anchor: Vector2
		if host._sprites.has(tid):
			anchor = (host._sprites[tid] as AnimatedSprite2D).position - origin - Vector2(0.0, maxf(22.0, host._head_height(tid) * 0.98))
		else:
			anchor = (seal.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.65)
		var side := float(seal.get("side", 1.0))
		var pop := 1.0 - pow(1.0 - minf(1.0, t * 4.2), 3.0)
		var bx := roundf(anchor.x + side * (14.0 + 4.0 * pop) - 6.5)
		var by := roundf(anchor.y - 6.5 - t * 10.0)
		var fill: Color = seal.get("fill", Color("#546a78"))
		var rim: Color = seal.get("rim", Color("#dbe7ee"))
		canvas.draw_rect(Rect2(bx, by + 1.0, 13.0, 13.0), Color("#1f1610", fade * 0.50))
		canvas.draw_rect(Rect2(bx, by, 13.0, 13.0), Color(fill, fade * 0.95))
		canvas.draw_rect(Rect2(bx + 1.0, by + 1.0, 11.0, 1.0), Color(rim, fade * 0.58))
		host.VfxCanvas.UI.Typography.draw_text(canvas, bold_font, Vector2(bx + 2.0, by + 10.5), String(seal.get("glyph", GameText.interface("expedition_vfx.block_seal"))), 9, Color("#fff7e2", fade))


## Draws restrained additive optical bloom halos onto CombatBloom (child of CombatOverlay, BLEND_MODE_ADD).
func draw_bloom_layer(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	var spots := 0
	var origin: Vector2 = host._board_rect().position

	# 1. Kill-slash gleam optical bloom focal glow
	if host._impact_polish.impact_flash_kill and host._impact_polish.impact_flash_duration > 0.0:
		var kf := clampf(host._impact_polish.impact_flash_age / host._impact_polish.impact_flash_duration, 0.0, 1.0)
		if kf < 0.60:
			var kfade := (1.0 - smoothstep(0.18, 0.60, kf)) * 0.34
			var kpos: Vector2 = host._impact_polish.impact_flash_world * cell
			_draw_soft_halo(canvas, kpos, cell.x * 0.92, Color("#ffe3a2", kfade))
			spots += 1

	# 2. Three-beat starburst Beat-1 hot cores & guard parry blooms
	for burst: Dictionary in host._impact_polish.impact_bursts:
		if spots >= MAX_BLOOM_SPOTS:
			break
		var dur := maxf(0.01, float(burst.get("duration", 0.22)))
		var t := clampf(float(burst.get("age", 0.0)) / dur, 0.0, 1.0)
		if t >= 0.48:
			continue
		var fade := (1.0 - t / 0.48) * (0.28 if bool(burst.get("heavy", false)) else 0.19)
		var pos: Vector2 = (burst.get("world", Vector2.ZERO) as Vector2) * cell
		var col: Color = burst.get("color", Color("#ffe4a8"))
		var rad := cell.x * (0.48 if bool(burst.get("heavy", false)) else 0.30)
		_draw_soft_halo(canvas, pos, rad, Color(col, fade))
		spots += 1

	# 3. Emissive projectiles flight optical glow
	if not host.snapshot.get("finished", false):
		for shot: Dictionary in host._combat_light.shots:
			if spots >= MAX_BLOOM_SPOTS:
				break
			var art: Dictionary = shot.get("art", {})
			var emission: Vector3 = host.CombatLight.profile(art)
			if emission.y <= 0.05:
				continue
			var pos: Vector2 = shot.get("head", Vector2.ZERO)
			var col: Color = art.get("color", Color("#ffbc6e"))
			_draw_soft_halo(canvas, pos, cell.x * 0.34, Color(col, clampf(emission.y * 0.46, 0.08, 0.24)))
			spots += 1

	# 4. Boss danger glint bloom
	if not host.snapshot.get("finished", false):
		for unit in host.snapshot.get("units", []):
			if spots >= MAX_BLOOM_SPOTS:
				break
			if not (unit is Dictionary) or not bool(unit.get("boss", false)) or float(unit.get("hp", 0.0)) <= 0.0:
				continue
			if not unit.has("windup_progress"):
				continue
			var wp := float(unit.get("windup_progress", 0.0))
			if wp < DANGER_GLINT_THRESHOLD:
				continue
			var id: String = host._unit_key(unit)
			var sprite: AnimatedSprite2D = host._sprites.get(id)
			if sprite == null:
				continue
			var k := smoothstep(DANGER_GLINT_THRESHOLD, 1.0, wp)
			var face_x := -1.0 if sprite.flip_h else 1.0
			var gpos := sprite.position - origin + Vector2(face_x * cell.x * 0.18, -host._head_height(id) * 0.72)
			_draw_soft_halo(canvas, gpos, cell.x * (0.36 + 0.16 * sin(k * PI)), Color("#ff7e52", 0.26 * sin(k * PI)))
			spots += 1


static func _draw_soft_halo(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	if color.a <= 0.008 or radius <= 1.0:
		return
	var tex := _soft_bloom_texture()
	var c := center.round()
	var outer := radius * 1.28
	canvas.draw_texture_rect(tex, Rect2(c - Vector2.ONE * outer, Vector2.ONE * outer * 2.0), false, Color(color.r, color.g, color.b, color.a * 0.92))
	var inner := radius * 0.48
	canvas.draw_texture_rect(tex, Rect2(c - Vector2.ONE * inner, Vector2.ONE * inner * 2.0), false, Color(1.0, 0.96, 0.88, color.a * 0.78))
