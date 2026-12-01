extends RefCounted
## Combat Impact Presentation 2.0 (View-only, zero battle_core simulation impact).
## Drives:
## - 3-beat pixel impact starbursts (ivory core -> directional/elemental ring -> brief body scar)
## - Gravity-driven bouncing debris particles in board space
## - Persistent wave-long low-contrast battle scars (scorch, crack, frost, stain, embedded arrows)
## - Two-stage elemental hit flash color (white-hot onset -> material/elemental hue)
## - Hitstop local target jitter, strong-contrast woodblock kill-flash backdrop, shockwaves & micro-zoom punch

const MAX_BURSTS := 18
const MAX_DEBRIS := 36
const MAX_SCARS := 28
const MAX_SHOCKWAVES := 6
const FLASH_STAGE1_SECONDS := 0.038
const COMBO_WINDOW_SECONDS := 2.2

const MATERIAL_COLORS := {
	"fire": Color("#ff9852"),
	"ice": Color("#a6e3ff"),
	"electric": Color("#d4f2ff"),
	"toxin": Color("#a4de76"),
	"water": Color("#82d4d8"),
	"arcane": Color("#c8a2ff"),
	"blade": Color("#ffe2a4"),
	"shaft": Color("#e8d4ac"),
	"metal": Color("#e6edf2"),
	"blunt": Color("#e2c295"),
	"claw": Color("#f0cbb0"),
	"guard": Color("#f5dc8c"),
}

var impact_bursts: Array[Dictionary] = []
var debris: Array[Dictionary] = []
var battle_scars: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var flash_meta: Dictionary = {}
var hitstop_jitter: Dictionary = {}

## Strong-contrast woodblock kill-flash ("一闪打击帧") state
var impact_flash_age := 0.0
var impact_flash_duration := 0.0
var impact_flash_dim := 0.0
var impact_flash_kill := false
var impact_flash_world := Vector2.ZERO
var impact_flash_cut := Vector2.RIGHT

## Presentation-only micro-zoom punch (never mutates view_zoom / view_pan)
var zoom_punch := 0.0
var _zoom_punch_vel := 0.0

## Short-window combat intensity tracker for subtle audio pitch tension
var combo_hits := 0
var _combo_timer := 0.0
var _seed_counter := 17


func clear() -> void:
	impact_bursts.clear()
	debris.clear()
	battle_scars.clear()
	shockwaves.clear()
	flash_meta.clear()
	hitstop_jitter.clear()
	impact_flash_age = 0.0
	impact_flash_duration = 0.0
	impact_flash_dim = 0.0
	impact_flash_kill = false
	zoom_punch = 0.0
	_zoom_punch_vel = 0.0
	combo_hits = 0
	_combo_timer = 0.0


func on_motion_disabled(_host: Control = null) -> void:
	impact_bursts.clear()
	debris.clear()
	shockwaves.clear()
	hitstop_jitter.clear()
	impact_flash_age = 0.0
	impact_flash_duration = 0.0
	impact_flash_dim = 0.0
	impact_flash_kill = false
	zoom_punch = 0.0
	_zoom_punch_vel = 0.0


func erase_unit(id: String) -> void:
	flash_meta.erase(id)
	hitstop_jitter.erase(id)


func material_flash_color(material: String, fallback: Color = Color("#ffe6b5")) -> Color:
	if MATERIAL_COLORS.has(material):
		return MATERIAL_COLORS[material]
	return fallback


## Two-stage elemental hit flash: Stage 1 (0..38ms) white-hot ivory, Stage 2 material/element hue.
func flash_color_for(id: String) -> Color:
	var rec: Variant = flash_meta.get(id, null)
	if not (rec is Dictionary):
		return Color(1.0, 0.94, 0.82, 1.0)
	var d: Dictionary = rec
	var base_col: Color = d.get("color", Color(1.0, 0.94, 0.82, 1.0))
	var age := float(d.get("age", 0.0))
	var stage := smoothstep(0.015, FLASH_STAGE1_SECONDS + 0.032, age)
	var onset := Color(1.0, 0.985, 0.92, 1.0).lerp(base_col, 0.24)
	return onset.lerp(base_col, stage)


func combo_pitch_multiplier() -> float:
	if combo_hits <= 1:
		return 1.0
	return 1.0 + minf(0.055, float(combo_hits - 1) * 0.0085)


func register_hit(
	host: Control,
	target_id: String,
	contact_world: Vector2,
	foot_world: Vector2,
	incoming: Vector2,
	cut: Vector2,
	material: String,
	pigment: Color,
	heavy: bool,
	is_boss_source: bool,
	guarded: bool,
	proj_style: String = ""
) -> void:
	_combo_timer = COMBO_WINDOW_SECONDS
	combo_hits = mini(12, combo_hits + 1)
	var mat_key := "guard" if guarded else material
	var hue := material_flash_color(mat_key, pigment)
	if not target_id.is_empty():
		flash_meta[target_id] = {"color": hue, "age": 0.0}
	if not host._motion_enabled or host.snapshot.get("paused", false) or not host.is_visible_in_tree():
		return
	var dir := incoming.normalized() if not incoming.is_zero_approx() else Vector2.RIGHT
	var slash_dir := cut.normalized() if not cut.is_zero_approx() else dir
	_seed_counter = (_seed_counter * 31 + 19) % 9973

	# 1. Three-beat pixel impact starburst
	impact_bursts.append({
		"world": contact_world,
		"dir": dir,
		"cut": slash_dir,
		"material": mat_key,
		"color": hue,
		"heavy": heavy or is_boss_source,
		"guarded": guarded,
		"age": 0.0,
		"duration": 0.30 if (heavy or is_boss_source) else (0.24 if guarded else 0.20),
		"seed": _seed_counter,
	})
	while impact_bursts.size() > MAX_BURSTS:
		impact_bursts.remove_at(0)

	# 2. Gravity-driven bouncing debris (on heavy, elemental, boss, or guard impacts)
	if heavy or is_boss_source or guarded or material in ["fire", "ice", "electric", "toxin", "blunt"]:
		var count := 6 if is_boss_source else (5 if heavy else 3)
		var lift := maxf(0.14, foot_world.y - contact_world.y)
		_spawn_debris(contact_world.x, foot_world.y, lift, dir, hue, mat_key, count)

	# 3. Wave-long persistent battle scars
	_maybe_spawn_scar(host, foot_world, dir, mat_key, heavy, is_boss_source, proj_style)

	# 4. Hitstop local target jitter registration (active during hitstop window)
	if (heavy or is_boss_source) and not target_id.is_empty():
		hitstop_jitter[target_id] = {
			"dir": dir,
			"amp": 2.3 if is_boss_source else 1.65,
			"phase": 0.0,
		}

	# 5. Boss Heavy strong-contrast focus flash + shockwave + micro-zoom punch
	if heavy and is_boss_source:
		trigger_impact_flash(contact_world, slash_dir, false)
		spawn_shockwave(foot_world, hue, 0.92, false)
		trigger_zoom_punch(0.018)
	elif heavy:
		trigger_zoom_punch(0.010)


func register_death(host: Control, unit: Dictionary, foot_world: Vector2, is_finisher: bool) -> void:
	if not host._motion_enabled or host.snapshot.get("paused", false) or not host.is_visible_in_tree():
		return
	var is_boss := bool(unit.get("boss", false))
	var team := String(unit.get("team", "blue"))
	var stain_col := Color("#46384a") if is_boss else (Color("#523a32") if team == "red" else Color("#36424a"))
	_append_scar({"kind": "stain", "world": foot_world, "color": stain_col, "radius": 0.42 if is_boss else 0.28, "angle": float(_seed_counter % 13) * 0.48, "age": 0.0})
	_spawn_debris(foot_world.x, foot_world.y, 0.34, Vector2.UP, Color("#f2cf7c") if is_boss else Color("#9e8c78"), "metal" if is_boss else "blunt", 6 if is_boss else 4)
	if is_finisher or is_boss:
		var focus := foot_world - Vector2(0.0, 0.38)
		var cut := Vector2(0.86, -0.51).normalized()
		trigger_impact_flash(focus, cut, true)
		spawn_shockwave(foot_world, Color("#f5d98c") if is_boss else Color("#e6cfa0"), 1.32 if is_boss else 0.98, true)
		trigger_zoom_punch(0.028 if is_boss else 0.022)


func trigger_impact_flash(focus_world: Vector2, cut_dir: Vector2, is_kill: bool) -> void:
	# Strong-contrast Japanese sword-flash ("强对比剑戟风"):
	# Finisher/Boss-kill: 38% woodblock ink backdrop dim + 1-frame ivory diagonal kill-slash gleam!
	# Boss heavy: 26% woodblock focus dim.
	var target_dim := 0.38 if is_kill else 0.26
	if impact_flash_duration > 0.0 and impact_flash_age < impact_flash_duration and impact_flash_dim > target_dim:
		return
	impact_flash_age = 0.0
	impact_flash_duration = 0.075 if is_kill else 0.048
	impact_flash_dim = target_dim
	impact_flash_kill = is_kill
	impact_flash_world = focus_world
	impact_flash_cut = cut_dir.normalized() if not cut_dir.is_zero_approx() else Vector2(0.86, -0.51).normalized()


func spawn_shockwave(world: Vector2, color: Color, max_radius: float, is_finisher: bool) -> void:
	shockwaves.append({
		"world": world,
		"color": color,
		"max_radius": max_radius,
		"finisher": is_finisher,
		"age": 0.0,
		"duration": 0.34 if is_finisher else 0.26,
	})
	while shockwaves.size() > MAX_SHOCKWAVES:
		shockwaves.remove_at(0)


func trigger_zoom_punch(impulse: float) -> void:
	zoom_punch = minf(0.032, maxf(zoom_punch, impulse))
	_zoom_punch_vel = maxf(_zoom_punch_vel, impulse * 2.2)


func _spawn_debris(wx: float, wy: float, height: float, dir: Vector2, color: Color, material: String, count: int) -> void:
	for i in count:
		_seed_counter = (_seed_counter * 37 + 13 + i * 7) % 9973
		var jitter_ang := (float(_seed_counter % 100) / 100.0 - 0.5) * 1.45
		var ray := dir.rotated(jitter_ang)
		var speed := 1.05 + float((_seed_counter / 7) % 10) * 0.16
		var vz := 1.45 + float((_seed_counter / 13) % 8) * 0.12
		var bright := color.lightened(0.45) if i % 2 == 0 else color
		var sz := 2.5 if (i == 0 or material in ["blunt", "ice"]) else 2.0
		debris.append({
			"x": wx,
			"y": wy,
			"z": maxf(0.06, height),
			"vx": ray.x * speed,
			"vy": ray.y * speed * 0.45,
			"vz": vz,
			"bounced": false,
			"color": bright,
			"dark": color.darkened(0.55),
			"size": sz,
			"age": 0.0,
			"duration": 0.52 + float(i % 3) * 0.07,
		})
	while debris.size() > MAX_DEBRIS:
		debris.remove_at(0)


func _maybe_spawn_scar(
	host: Control,
	foot_world: Vector2,
	dir: Vector2,
	material: String,
	heavy: bool,
	is_boss_source: bool,
	proj_style: String
) -> void:
	var surface: String = host._impact_surfaces.get(Vector2i(foot_world.floor()), "dust")
	if surface == "water":
		return
	if material == "fire":
		_append_scar({"kind": "scorch", "world": foot_world, "color": Color("#2a1b12"), "radius": 0.40 if heavy else 0.28, "angle": dir.angle(), "age": 0.0})
	elif material == "ice":
		_append_scar({"kind": "frost", "world": foot_world, "color": Color("#b4dce8"), "radius": 0.36 if heavy else 0.26, "angle": dir.angle(), "age": 0.0})
	elif material == "toxin" or material == "arcane":
		_append_scar({"kind": "stain", "world": foot_world, "color": Color("#4b6639") if material == "toxin" else Color("#463866"), "radius": 0.34 if heavy else 0.24, "angle": dir.angle(), "age": 0.0})
	elif (heavy or is_boss_source) and material in ["blunt", "blade", "metal"]:
		_append_scar({"kind": "crack", "world": foot_world, "color": Color("#2d241c"), "radius": 0.42 if is_boss_source else 0.30, "angle": dir.angle(), "age": 0.0})
	elif proj_style in ["arrow", "bolt", "spear"] and (_seed_counter % 3 == 0):
		var offset := Vector2(float((_seed_counter % 7) - 3) * 0.06, float(((_seed_counter / 7) % 5) - 2) * 0.04)
		_append_scar({"kind": "embedded_shaft", "world": foot_world + offset, "color": Color("#c8b18a") if proj_style == "arrow" else Color("#b5c2c8"), "radius": 0.22, "angle": dir.angle(), "age": 0.0})


func _append_scar(scar: Dictionary) -> void:
	battle_scars.append(scar)
	while battle_scars.size() > MAX_SCARS:
		battle_scars.remove_at(0)


## Called even during hitstop frames so hitstop jitter, impact flash, and micro-zoom pulse stay alive!
func advance_hitstop_frame(delta: float) -> void:
	for id: String in hitstop_jitter.keys():
		var rec: Dictionary = hitstop_jitter[id]
		rec["phase"] = float(rec.get("phase", 0.0)) + delta * 185.0
	_advance_impact_flash(delta)
	_advance_zoom_punch(delta)


func clear_hitstop_jitter() -> void:
	hitstop_jitter.clear()


func jitter_offset_for(host: Control, id: String) -> Vector2:
	if not host._motion_enabled or not host._hitstop_active or not hitstop_jitter.has(id):
		return Vector2.ZERO
	var rec: Dictionary = hitstop_jitter[id]
	var dir: Vector2 = rec.get("dir", Vector2.RIGHT)
	var amp := float(rec.get("amp", 1.8))
	var phase := float(rec.get("phase", 0.0))
	var wave := 1.0 if sin(phase) >= 0.0 else -1.0
	var cross := dir.orthogonal() * (0.35 if cos(phase * 1.3) >= 0.0 else -0.35)
	return ((dir * wave + cross) * amp).round()


func advance(delta: float) -> void:
	if _combo_timer > 0.0:
		_combo_timer = maxf(0.0, _combo_timer - delta)
		if _combo_timer <= 0.0:
			combo_hits = 0
	for id: String in flash_meta.keys():
		var rec: Dictionary = flash_meta[id]
		rec["age"] = float(rec.get("age", 0.0)) + delta
		if float(rec["age"]) > 0.35:
			flash_meta.erase(id)
	for i in range(impact_bursts.size() - 1, -1, -1):
		impact_bursts[i]["age"] = float(impact_bursts[i].get("age", 0.0)) + delta
		if float(impact_bursts[i]["age"]) >= float(impact_bursts[i].get("duration", 0.22)):
			impact_bursts.remove_at(i)
	for i in range(debris.size() - 1, -1, -1):
		var p: Dictionary = debris[i]
		p["age"] = float(p.get("age", 0.0)) + delta
		if float(p["age"]) >= float(p.get("duration", 0.44)):
			debris.remove_at(i)
			continue
		var z := float(p.get("z", 0.0))
		var vz := float(p.get("vz", 0.0))
		var vx := float(p.get("vx", 0.0))
		var vy := float(p.get("vy", 0.0))
		if z > 0.0 or vz > 0.0:
			vz -= 14.5 * delta
			z += vz * delta
			p["x"] = float(p.get("x", 0.0)) + vx * delta
			p["y"] = float(p.get("y", 0.0)) + vy * delta
			if z <= 0.0:
				z = 0.0
				if not bool(p.get("bounced", false)) and absf(vz) > 0.45:
					vz = -vz * 0.44
					vx *= 0.62
					vy *= 0.62
					p["bounced"] = true
				else:
					vz = 0.0
					vx = 0.0
					vy = 0.0
			p["z"] = z
			p["vz"] = vz
			p["vx"] = vx
			p["vy"] = vy
	for scar: Dictionary in battle_scars:
		scar["age"] = float(scar.get("age", 0.0)) + delta
	for i in range(shockwaves.size() - 1, -1, -1):
		shockwaves[i]["age"] = float(shockwaves[i].get("age", 0.0)) + delta
		if float(shockwaves[i]["age"]) >= float(shockwaves[i].get("duration", 0.28)):
			shockwaves.remove_at(i)
	_advance_impact_flash(delta)
	_advance_zoom_punch(delta)


func _advance_impact_flash(delta: float) -> void:
	if impact_flash_duration <= 0.0:
		return
	impact_flash_age += delta
	if impact_flash_age >= impact_flash_duration:
		impact_flash_age = 0.0
		impact_flash_duration = 0.0
		impact_flash_dim = 0.0
		impact_flash_kill = false


func _advance_zoom_punch(delta: float) -> void:
	if zoom_punch <= 0.0001 and absf(_zoom_punch_vel) <= 0.0001:
		zoom_punch = 0.0
		_zoom_punch_vel = 0.0
		return
	# Critically damped spring back to 0.0 over ~0.18s
	var stiffness := 260.0
	var damping := 28.0
	var accel := -stiffness * zoom_punch - damping * _zoom_punch_vel
	_zoom_punch_vel += accel * delta
	zoom_punch = maxf(0.0, zoom_punch + _zoom_punch_vel * delta)
	if zoom_punch < 0.0003 and absf(_zoom_punch_vel) < 0.002:
		zoom_punch = 0.0
		_zoom_punch_vel = 0.0


func current_backdrop_dim() -> float:
	if impact_flash_duration <= 0.0:
		return 0.0
	var t := clampf(impact_flash_age / impact_flash_duration, 0.0, 1.0)
	if t < 0.35:
		return impact_flash_dim
	return impact_flash_dim * (1.0 - smoothstep(0.35, 1.0, t))


## Draws persistent wave-long battle scars on the ground layer (BEFORE shadows & actors).
func draw_ground_scars(host: Control, cell: Vector2) -> void:
	if battle_scars.is_empty():
		return
	var origin: Vector2 = host._board_rect().position
	var pixel := clampf(roundf(cell.x / 42.0), 1.5, 3.0)
	for scar: Dictionary in battle_scars:
		var world: Vector2 = scar.get("world", Vector2.ZERO)
		var center := (origin + world * cell).round()
		var radius := float(scar.get("radius", 0.30)) * cell.x
		var kind := String(scar.get("kind", "stain"))
		var col: Color = scar.get("color", Color("#352c26"))
		var angle := float(scar.get("angle", 0.0))
		var age := float(scar.get("age", 0.0))
		match kind:
			"scorch":
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 2.1, radius * 0.78), Color(col, 0.42))
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 1.15, radius * 0.42), Color("#1b120c", 0.36))
				if host._motion_enabled and age < 4.5:
					var glow := (1.0 - age / 4.5) * (0.45 + 0.35 * sin(host._art_clock * 5.2 + angle))
					host.draw_rect(Rect2((center + Vector2(pixel, -pixel * 0.5)).round(), Vector2(pixel, pixel)), Color("#e8934c", glow))
			"frost":
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 2.05, radius * 0.74), Color(col, 0.36))
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 1.15, radius * 0.42), Color("#e2f5fc", 0.26))
				for i in 4:
					var a := angle + float(i) * 1.48 + 0.3
					var len_scale := 0.72 if i % 2 == 0 else 0.46
					var tip := center + Vector2(cos(a), sin(a) * 0.46) * radius * len_scale
					var mid := center.lerp(tip, 0.52)
					host.draw_line(mid.round(), tip.round(), Color("#d2effa", 0.44), maxf(1.0, pixel * 0.65))
					host.draw_rect(Rect2(tip.round(), Vector2(pixel * 0.8, pixel * 0.8)), Color("#eefaff", 0.48))
			"crack":
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 1.4, radius * 0.52), Color("#2a221a", 0.24))
				for i in 5:
					var a := angle + float(i) * (TAU / 5.0) + 0.22
					var ray := Vector2(cos(a), sin(a) * 0.46)
					var mid := center + ray * radius * 0.48 + ray.orthogonal() * pixel
					var tip := center + ray * radius * (0.85 + float(i % 2) * 0.22)
					host.draw_line(center.round(), mid.round(), Color("#231b14", 0.58), maxf(1.0, pixel * 0.8))
					host.draw_line(mid.round(), tip.round(), Color("#3b3026", 0.44), maxf(1.0, pixel * 0.6))
			"stain":
				host.VfxCanvas._draw_ground_patch(host, center, Vector2(radius * 1.75, radius * 0.64), Color(col, 0.32))
			"embedded_shaft":
				var shaft_dir := Vector2(cos(angle), sin(angle) * 0.35).normalized()
				var tail := (center - shaft_dir * cell.x * 0.17 + Vector2(0.0, -cell.y * 0.12)).round()
				host.draw_line(center + Vector2(0.0, 1.0), (center - shaft_dir * cell.x * 0.11 + Vector2(0.0, 1.0)).round(), Color("#1f1812", 0.36), pixel)
				host.draw_line(center, tail, Color(col.darkened(0.25), 0.78), maxf(1.0, pixel * 0.75))
				host.draw_rect(Rect2(tail - Vector2(1.0, 1.0), Vector2(pixel, pixel)), Color("#e8dcc2", 0.72))


## Draws woodblock focus backdrop dim & expanding ground shockwaves (AFTER shadows, BEFORE actors!).
func draw_midground_accents(host: Control, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	var world_xform: Transform2D = host.world_draw_transform()
	var dim := current_backdrop_dim()
	if dim > 0.01:
		host.draw_set_transform_matrix(Transform2D.IDENTITY)
		host.draw_rect(Rect2(Vector2.ZERO, host.size), Color("#17110e", dim))
	if shockwaves.is_empty():
		host.draw_set_transform_matrix(world_xform)
		return
	var origin: Vector2 = host._board_rect().position
	for wave: Dictionary in shockwaves:
		var dur := maxf(0.01, float(wave.get("duration", 0.28)))
		var t := clampf(float(wave.get("age", 0.0)) / dur, 0.0, 1.0)
		var ease_t := 1.0 - pow(1.0 - t, 2.4)
		var fade := 1.0 - smoothstep(0.25, 1.0, t)
		if fade <= 0.01:
			continue
		var center: Vector2 = origin + (wave.get("world", Vector2.ZERO) as Vector2) * cell
		var rad := float(wave.get("max_radius", 0.95)) * cell.x * (0.18 + 0.82 * ease_t)
		var col: Color = wave.get("color", Color("#f0d494"))
		var finisher := bool(wave.get("finisher", false))
		host.draw_set_transform_matrix(world_xform * Transform2D(0.0, Vector2(1.0, 0.40), 0.0, center))
		host.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, Color("#241b14", fade * 0.65), 4.2 if finisher else 3.2, true)
		host.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 24, Color(col, fade * 0.88), 2.2 if finisher else 1.5, true)
		if finisher and t < 0.65:
			host.draw_arc(Vector2.ZERO, rad * 0.72, 0.0, TAU, 20, Color("#fff5dc", fade * 0.72), 1.3, true)
	host.draw_set_transform_matrix(world_xform)


## Draws 3-beat pixel impact starbursts, bouncing debris, and 1-frame kill-slash gleam on CombatOverlay (board-local coords).
func draw_overlay_impacts(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	var pixel := clampf(roundf(cell.x / 40.0), 1.5, 3.0)

	# 1. Three-beat pixel impact starbursts
	for burst: Dictionary in impact_bursts:
		var dur := maxf(0.01, float(burst.get("duration", 0.22)))
		var t := clampf(float(burst.get("age", 0.0)) / dur, 0.0, 1.0)
		var center := ((burst.get("world", Vector2.ZERO) as Vector2) * cell).round()
		var dir: Vector2 = burst.get("dir", Vector2.RIGHT)
		var cut: Vector2 = burst.get("cut", dir)
		var col: Color = burst.get("color", Color("#ffe4a8"))
		var heavy := bool(burst.get("heavy", false))
		var guarded := bool(burst.get("guarded", false))
		var mat := String(burst.get("material", "blade"))
		var span := cell.x * (0.34 if heavy else (0.28 if guarded else 0.21))

		# Beat 1 (0..0.30): Tapered 4-point pixel diamond starburst + dark ink backing (woodblock flash)
		if t < 0.30:
			var b1 := 1.0 - t / 0.30
			var arm := span * (0.58 + 0.56 * (1.0 - b1))
			var cross_a := cut.normalized()
			var cross_b := cross_a.orthogonal()
			var half_w := maxf(2.0, pixel * (1.8 if heavy else 1.25)) * (0.65 + 0.35 * b1)
			var short_arm := arm * (0.48 if heavy else 0.40)
			# Dark ink backing diamond
			var ink_a := PackedVector2Array([
				(center - cross_a * (arm + pixel)).round(),
				(center + cross_b * (half_w + 1.5)).round(),
				(center + cross_a * (arm + pixel)).round(),
				(center - cross_b * (half_w + 1.5)).round(),
			])
			canvas.draw_colored_polygon(ink_a, Color("#241a14", b1 * 0.85))
			# Primary ivory tapered slash diamond
			var poly_a := PackedVector2Array([
				(center - cross_a * arm).round(),
				(center + cross_b * half_w).round(),
				(center + cross_a * arm).round(),
				(center - cross_b * half_w).round(),
			])
			canvas.draw_colored_polygon(poly_a, Color("#fff9e6", b1))
			# Shorter perpendicular glint diamond
			var sub_w := maxf(1.2, half_w * 0.58)
			var poly_b := PackedVector2Array([
				(center - cross_b * short_arm).round(),
				(center + cross_a * sub_w).round(),
				(center + cross_b * short_arm).round(),
				(center - cross_a * sub_w).round(),
			])
			canvas.draw_colored_polygon(poly_b, Color(col.lightened(0.42), b1 * 0.95))
			# Crisp pixel spark flecks radiating off-axis
			var seed_ang := float(int(burst.get("seed", 7)) % 11) * 0.57
			for s in 3:
				var fang := seed_ang + float(s) * 2.09
				var fpt := (center + Vector2.from_angle(fang) * (arm * (0.55 + 0.35 * (1.0 - b1)))).round()
				canvas.draw_rect(Rect2(fpt, Vector2(pixel, pixel)), Color("#fff5d4", b1 * 0.92))

		# Beat 2 (0.12..0.76): Dynamic broken/crescent energy arcs (avoids uniform crosshair reticle)
		if t >= 0.12 and t < 0.76:
			var b2 := clampf((t - 0.12) / 0.64, 0.0, 1.0)
			var fade2 := 1.0 - b2
			var rad := span * (0.34 + 0.78 * (1.0 - pow(1.0 - b2, 2.0)))
			if guarded:
				var ang := (-dir).angle()
				canvas.draw_arc(center, rad, ang - 1.05, ang + 1.05, 10, Color("#292018", fade2 * 0.78), 3.8)
				canvas.draw_arc(center, rad, ang - 0.98, ang + 0.98, 10, Color("#fff2be", fade2 * 0.96), 2.0)
				canvas.draw_arc(center, rad * 0.74, ang - 0.65, ang + 0.65, 8, Color("#ffd878", fade2 * 0.75), 1.4)
			elif mat in ["fire", "ice", "electric", "toxin", "arcane"]:
				var base_a := cut.angle() + 0.35
				for seg in 3:
					var a0 := base_a + float(seg) * (TAU / 3.0)
					var arc_span := 1.18 - 0.25 * b2
					canvas.draw_arc(center, rad, a0, a0 + arc_span, 7, Color("#241b15", fade2 * 0.56), 3.2)
					canvas.draw_arc(center, rad, a0 + 0.04, a0 + arc_span - 0.04, 7, Color(col, fade2 * 0.88), 1.7)
			elif heavy:
				var base_a := cut.angle()
				canvas.draw_arc(center, rad, base_a - 1.05, base_a + 1.05, 9, Color("#241b15", fade2 * 0.55), 3.2)
				canvas.draw_arc(center, rad, base_a - 0.98, base_a + 0.98, 9, Color(col, fade2 * 0.90), 1.8)
				canvas.draw_arc(center, rad * 0.88, base_a + PI - 0.58, base_a + PI + 0.58, 7, Color(col.lightened(0.2), fade2 * 0.65), 1.4)

		# Beat 3 (0.22..1.0): Brief clinging body slash scar / elemental crack
		if t >= 0.20 and not guarded:
			var b3 := clampf((t - 0.20) / 0.80, 0.0, 1.0)
			var fade3 := 1.0 - b3
			var scar_len := span * (0.72 if heavy else 0.50)
			var s0 := (center - cut * scar_len * 0.55).round()
			var s1 := (center + cut * scar_len * 0.55).round()
			canvas.draw_line(s0 + Vector2(0.0, 1.0), s1 + Vector2(0.0, 1.0), Color("#231914", fade3 * 0.72), maxf(1.5, pixel * 1.1))
			canvas.draw_line(s0, s1, Color(col.lightened(0.25), fade3 * 0.82), maxf(1.0, pixel * 0.65))

	# 2. Gravity-driven bouncing debris
	for p: Dictionary in debris:
		var dur := maxf(0.01, float(p.get("duration", 0.44)))
		var t := clampf(float(p.get("age", 0.0)) / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.55, 1.0, t)
		if fade <= 0.02:
			continue
		var wx := float(p.get("x", 0.0))
		var wy := float(p.get("y", 0.0))
		var wz := float(p.get("z", 0.0))
		var ground_pt := (Vector2(wx, wy) * cell).round()
		var air_pt := (Vector2(wx, wy - wz) * cell).round()
		var sz := clampf(float(p.get("size", 2.0)) * (cell.x / 52.0), 1.5, 3.5)
		var col: Color = p.get("color", Color("#ffe4a8"))
		var dark: Color = p.get("dark", Color("#2a2018"))
		# Tiny ground shadow beneath airborne debris sells true 3D height!
		if wz > 0.03:
			canvas.draw_rect(Rect2(ground_pt, Vector2(sz, maxf(1.0, sz * 0.5))), Color("#1a1410", fade * 0.34))
		canvas.draw_rect(Rect2(air_pt + Vector2(0.0, 1.0), Vector2(sz, sz)), Color(dark, fade * 0.72))
		canvas.draw_rect(Rect2(air_pt, Vector2(sz, sz)), Color(col, fade * 0.95))

	# 3. 1-frame strong-contrast diagonal kill-slash gleam on Finisher / Boss Kill
	if impact_flash_kill and impact_flash_duration > 0.0:
		var kf := clampf(impact_flash_age / impact_flash_duration, 0.0, 1.0)
		if kf < 0.58:
			var kfade := 1.0 - smoothstep(0.22, 0.58, kf)
			var kcenter := (impact_flash_world * cell).round()
			var klen := cell.x * (1.35 + 0.55 * kf)
			var k0 := (kcenter - impact_flash_cut * klen * 0.5).round()
			var k1 := (kcenter + impact_flash_cut * klen * 0.5).round()
			var knorm := impact_flash_cut.orthogonal()
			var width := maxf(2.0, pixel * (2.2 * kfade))
			canvas.draw_line(k0, k1, Color("#1f1612", kfade * 0.85), width + 3.0)
			canvas.draw_colored_polygon(
				PackedVector2Array([k0, (kcenter + knorm * width).round(), k1, (kcenter - knorm * width).round()]),
				Color("#fff9e6", kfade)
			)
			# Crisp perpendicular glint at kill focal center
			var g_arm := cell.x * 0.38 * kfade
			canvas.draw_line((kcenter - knorm * g_arm).round(), (kcenter + knorm * g_arm).round(), Color("#ffe59e", kfade * 0.9), maxf(1.5, pixel))
