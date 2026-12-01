extends RefCounted
## Runtime character animation state machine & presentation layer (Animation System V2).
## Drives hit stagger, dormant guard/dash clips, procedural locomotion/windup/victory motion,
## afterimage ghost trails, forged gear tier visual accents, and boss presence aura.
## Strictly presentation-only: zero impact on battle_core simulation.

const MotionContract = preload("res://scripts/contracts/character_motion_contract.gd")
const MovingSprite = preload("res://scripts/views/expedition/battle/expedition_moving_sprite.gd")

const MAX_AFTERIMAGES := 18
const MAX_GEAR_GLINTS := 18
const AFTERIMAGE_LIFE := 0.24
const HIT_COOLDOWN := 0.42
const HIT_HOLD_LIGHT := 0.15
const HIT_HOLD_HEAVY := 0.20
const GUARD_HOLD := 0.22
const DASH_HOLD := 0.24
const DASH_COOLDOWN := 1.85
const DASH_ENGAGE_MIN_DIST := 1.45

## Per-unit runtime presentation state
var stagger_hold: Dictionary = {}
var stagger_cooldown: Dictionary = {}
var dash_hold: Dictionary = {}
var dash_cooldown: Dictionary = {}
var afterimage_cooldown: Dictionary = {}
var afterimages: Array[Dictionary] = []
var gear_glints: Array[Dictionary] = []
var guard_arcs: Array[Dictionary] = []


func clear() -> void:
	stagger_hold.clear()
	stagger_cooldown.clear()
	dash_hold.clear()
	dash_cooldown.clear()
	afterimage_cooldown.clear()
	afterimages.clear()
	gear_glints.clear()
	guard_arcs.clear()


func erase_unit(id: String) -> void:
	stagger_hold.erase(id)
	stagger_cooldown.erase(id)
	dash_hold.erase(id)
	dash_cooldown.erase(id)
	afterimage_cooldown.erase(id)


func on_motion_disabled(host: Control = null) -> void:
	stagger_hold.clear()
	dash_hold.clear()
	afterimages.clear()
	gear_glints.clear()
	guard_arcs.clear()
	if host == null:
		return
	for sprite: AnimatedSprite2D in host._sprites.values():
		if sprite is MovingSprite:
			(sprite as MovingSprite).reset_motion_timers()


func advance(host: Control, delta: float) -> void:
	for id: String in host._sprites.keys():
		var sprite: AnimatedSprite2D = host._sprites[id]
		if sprite is MovingSprite:
			(sprite as MovingSprite).advance_motion(delta)
	for id: String in stagger_cooldown.keys():
		var left := float(stagger_cooldown[id]) - delta
		if left <= 0.0:
			stagger_cooldown.erase(id)
		else:
			stagger_cooldown[id] = left
	for id: String in dash_cooldown.keys():
		var left := float(dash_cooldown[id]) - delta
		if left <= 0.0:
			dash_cooldown.erase(id)
		else:
			dash_cooldown[id] = left
	for id: String in afterimage_cooldown.keys():
		var left := float(afterimage_cooldown[id]) - delta
		if left <= 0.0:
			afterimage_cooldown.erase(id)
		else:
			afterimage_cooldown[id] = left
	for id: String in stagger_hold.keys():
		var entry: Dictionary = stagger_hold[id]
		entry["remaining"] = float(entry.get("remaining", 0.0)) - delta
		if float(entry["remaining"]) <= 0.0:
			stagger_hold.erase(id)
	for id: String in dash_hold.keys():
		var entry: Dictionary = dash_hold[id]
		entry["remaining"] = float(entry.get("remaining", 0.0)) - delta
		if float(entry["remaining"]) <= 0.0:
			dash_hold.erase(id)
		elif host._motion_enabled and host._sprites.has(id):
			var sprite: AnimatedSprite2D = host._sprites[id]
			var visual := String(sprite.get_meta("visual", ""))
			var spec := MotionContract.afterimage_spec(visual)
			if bool(spec.get("enabled", false)) and bool(spec.get("on_dash", false)):
				_try_spawn_afterimage(host, id, sprite, Color(String(spec.get("tint", "#9fb4c7"))), false)
	for i in range(afterimages.size() - 1, -1, -1):
		afterimages[i]["age"] = float(afterimages[i].get("age", 0.0)) + delta
		if float(afterimages[i]["age"]) >= float(afterimages[i].get("duration", AFTERIMAGE_LIFE)):
			afterimages.remove_at(i)
	for i in range(gear_glints.size() - 1, -1, -1):
		gear_glints[i]["age"] = float(gear_glints[i].get("age", 0.0)) + delta
		if float(gear_glints[i]["age"]) >= float(gear_glints[i].get("duration", 0.24)):
			gear_glints.remove_at(i)
	for i in range(guard_arcs.size() - 1, -1, -1):
		guard_arcs[i]["age"] = float(guard_arcs[i].get("age", 0.0)) + delta
		if float(guard_arcs[i]["age"]) >= float(guard_arcs[i].get("duration", 0.20)):
			guard_arcs.remove_at(i)


## Triggered on a fresh non-lethal hit against target `id`.
## Priority invariant: never interrupts dying, windup, or an active attack swing.
## Returns the guard clip name ("block"/"parry"/"shield"/"shell_guard") if a guard triggered, else "".
func on_hit(host: Control, id: String, unit: Dictionary, heavy: bool, incoming: Vector2) -> String:
	if not host._motion_enabled:
		return ""
	if unit.is_empty() or float(unit.get("hp", 0.0)) <= 0.0 or String(unit.get("phase", "")) == "dead":
		return ""
	if host._was_dead.has(id) or host._attack_hold.has(id) or unit.has("windup_progress"):
		return ""
	if stagger_cooldown.has(id) or stagger_hold.has(id):
		return ""
	var sprite: AnimatedSprite2D = host._sprites.get(id)
	if sprite == null or sprite.sprite_frames == null:
		return ""
	var visual := String(sprite.get_meta("visual", unit.get("visual", "")))
	var frames := sprite.sprite_frames
	var guard := MotionContract.guard_clip(visual, frames)
	var hit := MotionContract.hit_clip(visual, frames)
	var hp_ratio := float(unit.get("hp", 1.0)) / maxf(1.0, float(unit.get("max_hp", 1.0)))
	if guard != &"" and (not heavy or hp_ratio > 0.35):
		dash_hold.erase(id)
		stagger_hold[id] = {"clip": guard, "remaining": GUARD_HOLD, "kind": "guard"}
		stagger_cooldown[id] = HIT_COOLDOWN
		var world_pos: Vector2 = host._grounded_position(unit.get("position", Vector2.ZERO), unit.get("position", Vector2.ZERO))
		var face := -incoming.normalized() if not incoming.is_zero_approx() else (Vector2.LEFT if sprite.flip_h else Vector2.RIGHT)
		guard_arcs.append({
			"world": world_pos,
			"dir": face,
			"color": Color("#e4cc92") if String(unit.get("team", "red")) == "red" else Color("#95c7d9"),
			"age": 0.0,
			"duration": 0.20,
		})
		if guard_arcs.size() > 8:
			guard_arcs.remove_at(0)
		host._actions[id] = guard
		host._finished.erase(id)
		sprite.play(guard)
		return String(guard)
	if hit != &"":
		dash_hold.erase(id)
		stagger_hold[id] = {"clip": hit, "remaining": HIT_HOLD_HEAVY if heavy else HIT_HOLD_LIGHT, "kind": "hit"}
		stagger_cooldown[id] = HIT_COOLDOWN
		host._actions[id] = hit
		host._finished.erase(id)
		sprite.play(hit)
	return ""


## Triggered on an attack release swing. Handles afterimage bursts and forged gear glints.
func on_swing(host: Control, id: String, sprite: AnimatedSprite2D, unit: Dictionary, swing_anim: StringName) -> void:
	stagger_hold.erase(id)
	dash_hold.erase(id)
	if not host._motion_enabled or sprite == null:
		return
	var visual := String(sprite.get_meta("visual", unit.get("visual", "")))
	var gear_level := int(unit.get("gear_level", 0))
	var is_boss := bool(unit.get("boss", false))
	var spec := MotionContract.afterimage_spec(visual)
	var heavy_swing := is_boss or swing_anim in [&"attack2", &"attack3", &"attack4"]
	var spawn_gold := gear_level >= 10 and String(unit.get("team", "")) == "red"
	if spawn_gold:
		_spawn_afterimage_burst(host, sprite, Color("#e8c876"), 2, true)
	elif bool(spec.get("enabled", false)) and bool(spec.get("on_swing", false)):
		if not bool(spec.get("heavy_only", false)) or heavy_swing:
			var count := clampi(int(spec.get("count", 2)), 1, 3)
			_spawn_afterimage_burst(host, sprite, Color(String(spec.get("tint", "#c9d4db"))), mini(count, 2), false)
	if gear_level >= 4 and String(unit.get("team", "")) == "red":
		_spawn_gear_glint(host, sprite, visual, unit, gear_level)


## Evaluates active stagger/guard or engage-dash override clip during UnitCanvas._play().
## Returns empty StringName when normal locomotion/idle should run.
func resolve_override_clip(host: Control, sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> StringName:
	if not host._motion_enabled:
		stagger_hold.erase(id)
		dash_hold.erase(id)
		return &""
	if stagger_hold.has(id):
		var clip: StringName = stagger_hold[id].get("clip", &"")
		if clip != &"" and sprite.sprite_frames.has_animation(clip):
			return clip
		stagger_hold.erase(id)
	var phase := String(unit.get("phase", "idle"))
	if phase == "moving" and not host.snapshot.get("finished", false):
		var actor := sprite as MovingSprite
		if actor != null and actor.vertical_sign == 0 and actor.moved:
			if dash_hold.has(id):
				var dclip: StringName = dash_hold[id].get("clip", &"")
				if dclip != &"" and sprite.sprite_frames.has_animation(dclip):
					return dclip
				dash_hold.erase(id)
			elif not dash_cooldown.has(id):
				var visual := String(sprite.get_meta("visual", unit.get("visual", "")))
				var dclip := MotionContract.dash_clip(visual, sprite.sprite_frames)
				if dclip != &"" and _should_trigger_engage_dash(host, unit):
					dash_hold[id] = {"clip": dclip, "remaining": DASH_HOLD}
					dash_cooldown[id] = DASH_COOLDOWN
					var spec := MotionContract.afterimage_spec(visual)
					_spawn_afterimage_burst(host, sprite, Color(String(spec.get("tint", "#95adc2"))), 2, false)
					return dclip
	else:
		dash_hold.erase(id)
	return &""


func _should_trigger_engage_dash(host: Control, unit: Dictionary) -> bool:
	var target_id := String(unit.get("target_id", ""))
	if target_id.is_empty():
		return false
	var target: Dictionary = host._combat_units.get(target_id, {})
	if target.is_empty():
		for candidate in host.snapshot.get("units", []):
			if candidate is Dictionary and String(candidate.get("id", "")) == target_id:
				target = candidate
				break
	if target.is_empty() or float(target.get("hp", 0.0)) <= 0.0:
		return false
	var pos: Vector2 = unit.get("position", Vector2.ZERO)
	var tpos: Vector2 = target.get("position", Vector2.ZERO)
	return absf(tpos.x - pos.x) >= DASH_ENGAGE_MIN_DIST


## Applies deterministic initial idle frame phase offset so squad members never breathe in lockstep.
func apply_idle_desync(host: Control, sprite: AnimatedSprite2D, id: String, action: StringName) -> void:
	if not host._motion_enabled or action != &"idle":
		return
	var actor := sprite as MovingSprite
	if actor == null or actor.idle_desync_applied:
		return
	actor.idle_desync_applied = true
	var frames := sprite.sprite_frames
	if frames == null or not frames.has_animation(action):
		return
	var count := frames.get_frame_count(action)
	if count <= 1:
		return
	var h: int = absi(id.hash())
	var start_frame: int = h % count
	var start_progress: float = float((h / count) % 10) * 0.1
	sprite.set_frame_and_progress(start_frame, start_progress)


## Computes orthogonal shader uniforms (`motion_pose` and `turn_squeeze`) for each actor.
func apply_shader_motion(host: Control, sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> void:
	if not (sprite.material is ShaderMaterial):
		return
	var mat := sprite.material as ShaderMaterial
	var pose := Vector3.ZERO
	var squeeze := 1.0
	if host._motion_enabled and not host._was_dead.has(id) and float(unit.get("hp", 1.0)) > 0.0:
		var visual := String(sprite.get_meta("visual", unit.get("visual", "")))
		var loco := MotionContract.locomotion_spec(visual)
		var actor := sprite as MovingSprite
		if actor != null:
			var lp := actor.compute_locomotion_pose(
				float(loco.get("lean", 1.0)),
				float(loco.get("brake_squash", 1.0)),
				float(loco.get("turn_snap", 1.0))
			)
			pose += lp.pose as Vector3
			squeeze = float(lp.turn_squeeze)
		var facing := -1.0 if sprite.flip_h else 1.0
		# Windup anticipation crouch + micro-tremor for committed attacks
		if unit.has("windup_progress") and not host.snapshot.get("finished", false):
			var wp := float(unit.get("windup_progress", 0.0))
			if wp > 0.50:
				var k := smoothstep(0.50, 1.0, wp)
				var wspec := MotionContract.windup_spec(visual)
				var tremor_scale := float(wspec.get("tremor", 0.85)) * (1.35 if bool(unit.get("boss", false)) else 1.0)
				pose.x -= facing * 0.052 * k
				pose.z += 0.056 * k
				pose.x += sin(host._art_clock * 54.0 + float(posmod(id.hash(), 17))) * 0.014 * tremor_scale * k
		# Guard stance firm brace
		if stagger_hold.has(id) and String(stagger_hold[id].get("kind", "")) == "guard":
			pose.z += 0.045
			pose.x -= facing * 0.028
		# Subtle victory / wave-pause celebratory breath for surviving allies
		var celebrating := bool(host.snapshot.get("wave_pause", false)) or (bool(host.snapshot.get("finished", false)) and String(host.snapshot.get("result", "")) == "victory")
		if celebrating and String(unit.get("team", "")) == "red":
			var phase_seed := float(posmod(id.hash(), 19)) * 0.33
			var breath := 0.5 + 0.5 * sin(host._art_clock * 4.4 + phase_seed)
			pose.z -= 0.028 * breath
	if pose != sprite.get_meta("motion_pose", Vector3.ZERO):
		sprite.set_meta("motion_pose", pose)
		mat.set_shader_parameter("motion_pose", pose)
	if not is_equal_approx(squeeze, float(sprite.get_meta("turn_squeeze", 1.0))):
		sprite.set_meta("turn_squeeze", squeeze)
		mat.set_shader_parameter("turn_squeeze", squeeze)


func _try_spawn_afterimage(host: Control, id: String, sprite: AnimatedSprite2D, tint: Color, gear_gold: bool) -> void:
	if afterimage_cooldown.has(id):
		return
	afterimage_cooldown[id] = 0.045
	_append_afterimage(host, sprite, tint, Vector2.ZERO, gear_gold)


func _spawn_afterimage_burst(host: Control, sprite: AnimatedSprite2D, tint: Color, count: int, gear_gold: bool) -> void:
	var dir_x := 1.0 if sprite.flip_h else -1.0
	var cell_x := maxf(1.0, host._cell_size().x)
	for i in count:
		var trail_offset := Vector2(dir_x * cell_x * (0.14 + float(i) * 0.16), 0.0)
		_append_afterimage(host, sprite, tint, trail_offset, gear_gold)


func _append_afterimage(host: Control, sprite: AnimatedSprite2D, tint: Color, screen_offset: Vector2, gear_gold: bool) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(sprite.animation):
		return
	var tex := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	var board_origin: Vector2 = host._board_rect().position
	var cell: Vector2 = host._cell_size()
	if cell.x <= 0.01 or cell.y <= 0.01:
		return
	var world_pos := (sprite.position + screen_offset - board_origin) / cell
	afterimages.append({
		"texture": tex,
		"world": world_pos,
		"offset": sprite.offset,
		"scale": sprite.scale,
		"flip_h": sprite.flip_h,
		"rotation": sprite.rotation,
		"tint": tint,
		"age": 0.0,
		"duration": AFTERIMAGE_LIFE * (1.15 if gear_gold else 1.0),
		"gear_gold": gear_gold,
	})
	while afterimages.size() > MAX_AFTERIMAGES:
		afterimages.remove_at(0)


func _spawn_gear_glint(host: Control, sprite: AnimatedSprite2D, visual: String, unit: Dictionary, gear_level: int) -> void:
	var cell: Vector2 = host._cell_size()
	var origin: Vector2 = host._board_rect().position
	if cell.x <= 0.01 or cell.y <= 0.01:
		return
	var world_foot := (sprite.position - origin) / cell
	var sock := MotionContract.weapon_socket(visual, sprite.flip_h)
	var world_socket := world_foot + sock
	var facing := Vector2.LEFT if sprite.flip_h else Vector2.RIGHT
	var color := Color("#f5dc8c") if gear_level >= 10 else (Color("#ecd088") if gear_level >= 7 else Color("#dce6eb"))
	var count := 5 if gear_level >= 10 else (4 if gear_level >= 7 else 3)
	gear_glints.append({
		"world": world_socket,
		"dir": facing,
		"color": color,
		"accent": Color("#9ce0b9") if gear_level >= 10 else Color("#fff4d2"),
		"count": count,
		"age": 0.0,
		"duration": 0.28 if gear_level >= 10 else 0.22,
		"seed": absi(String(unit.get("id", "")).hash() + gear_level * 37) % 97,
	})
	while gear_glints.size() > MAX_GEAR_GLINTS:
		gear_glints.remove_at(0)


## Draws Boss Presence Auras & Afterimage Ghost Trails on the ground/behind-actors layer (`expedition_battle._draw`).
func draw_ground_layer(host: Control, cell: Vector2) -> void:
	var origin: Vector2 = host._board_rect().position
	_draw_boss_auras(host, origin, cell)
	_draw_afterimages(host, origin, cell)


func _draw_boss_auras(host: Control, origin: Vector2, cell: Vector2) -> void:
	var clock: float = host._art_clock if host._motion_enabled else 0.0
	var world_xform: Transform2D = host.world_draw_transform()
	for unit in host.snapshot.get("units", []):
		if not (unit is Dictionary) or not bool(unit.get("boss", false)):
			continue
		if float(unit.get("hp", 0.0)) <= 0.0 or String(unit.get("phase", "")) == "dead":
			continue
		var id: String = host._unit_key(unit)
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		var foot: Vector2 = sprite.position if sprite != null else origin + Vector2(host._grounded_position(unit.get("position", Vector2.ZERO), unit.get("position", Vector2.ZERO))) * cell
		var pulse := 0.5 + 0.5 * sin(clock * 2.6)
		var radius := clampf(cell.x * 0.48, 16.0, 42.0) * (1.0 + (0.045 * pulse if host._motion_enabled else 0.0))
		var alpha := 0.36 + 0.16 * pulse
		var gold := Color("#d8b468", alpha)
		var indigo := Color("#3a3248", alpha * 0.78)
		host.draw_set_transform_matrix(world_xform * Transform2D(0.0, Vector2(1.0, 0.36), 0.0, foot + Vector2(0.0, cell.y * 0.03)))
		# Soft dark-ink grounded seal beneath the gold strokes so it reads on bright snow/paper too.
		host.draw_arc(Vector2.ZERO, radius * 1.03, 0.0, TAU, 24, indigo, 3.6, true)
		var spin := clock * 0.42
		for seg in 4:
			var a0 := spin + float(seg) * (TAU * 0.25) + 0.14
			var a1 := a0 + TAU * 0.18
			host.draw_arc(Vector2.ZERO, radius, a0, a1, 8, gold, 1.8, true)
		host.draw_arc(Vector2.ZERO, radius * 0.72, -spin * 0.7, -spin * 0.7 + TAU * 0.82, 18, Color("#e8cf8e", alpha * 0.58), 1.2, true)
		host.draw_set_transform_matrix(world_xform)
		if host._motion_enabled:
			var pixel := clampf(roundf(cell.x / 42.0), 1.5, 3.0)
			for i in 4:
				var phase := fposmod(clock * 0.58 + float(i) * 0.25, 1.0)
				var angle := float(i) * (TAU * 0.25) + clock * 0.7
				var ex := cos(angle) * radius * 0.85
				var ey := -phase * cell.y * 0.72 + sin(angle) * radius * 0.22
				var ea := sin(PI * phase) * 0.68
				var col := Color("#f2d58a", ea) if i % 2 == 0 else Color("#b094d4", ea * 0.85)
				host.draw_rect(Rect2((foot + Vector2(ex, ey)).round(), Vector2(pixel, pixel)), col)


func _draw_afterimages(host: Control, origin: Vector2, cell: Vector2) -> void:
	if not host._motion_enabled or afterimages.is_empty():
		return
	var world_xform: Transform2D = host.world_draw_transform()
	for ghost: Dictionary in afterimages:
		var dur := maxf(0.01, float(ghost.get("duration", AFTERIMAGE_LIFE)))
		var t := clampf(float(ghost.get("age", 0.0)) / dur, 0.0, 1.0)
		var fade := pow(1.0 - t, 1.35)
		if fade <= 0.02:
			continue
		var tex: Texture2D = ghost.get("texture")
		if tex == null:
			continue
		var pos: Vector2 = origin + (ghost.get("world", Vector2.ZERO) as Vector2) * cell
		var sc: Vector2 = ghost.get("scale", Vector2.ONE)
		var rot := float(ghost.get("rotation", 0.0))
		var off: Vector2 = ghost.get("offset", Vector2.ZERO)
		var flip := bool(ghost.get("flip_h", false))
		var base_tint: Color = ghost.get("tint", Color("#a8bcc9"))
		var max_a := 0.58 if bool(ghost.get("gear_gold", false)) else 0.48
		var col := Color(base_tint.r, base_tint.g, base_tint.b, fade * max_a)
		var extent := tex.get_size()
		var draw_scale := Vector2(-sc.x if flip else sc.x, sc.y)
		var draw_off := Vector2(-off.x if flip else off.x, off.y)
		var rect := Rect2(draw_off - extent * 0.5, extent)
		host.draw_set_transform_matrix(world_xform * Transform2D(rot, draw_scale, 0.0, pos))
		host.draw_texture_rect(tex, rect, false, col)
	host.draw_set_transform_matrix(world_xform)


## Draws Windup Anticipation Rings, Forged Gear Weapon Shimmer/Glints, and Guard Deflect Arcs on CombatOverlay.
func draw_overlay_layer(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	var origin: Vector2 = host._board_rect().position
	var clock: float = host._art_clock if host._motion_enabled else 0.0
	var pixel := clampf(roundf(cell.x / 40.0), 1.5, 3.0)
	for unit in host.snapshot.get("units", []):
		if not (unit is Dictionary) or float(unit.get("hp", 0.0)) <= 0.0 or String(unit.get("phase", "")) == "dead":
			continue
		var id: String = host._unit_key(unit)
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		if sprite == null:
			continue
		var visual := String(sprite.get_meta("visual", unit.get("visual", "")))
		var foot_local := sprite.position - origin
		var sock := MotionContract.weapon_socket(visual, sprite.flip_h)
		var sock_local := foot_local + sock * cell
		# 1. Windup anticipation converging charge ring
		if host._motion_enabled and unit.has("windup_progress") and not host.snapshot.get("finished", false):
			var wp := float(unit.get("windup_progress", 0.0))
			if wp > 0.55:
				var k := smoothstep(0.55, 1.0, wp)
				var wspec := MotionContract.windup_spec(visual)
				var is_boss := bool(unit.get("boss", false))
				var base_col := Color(String(wspec.get("color", "#e4d2a4")))
				var ring_r := lerpf(cell.x * (0.34 if is_boss else 0.24), cell.x * (0.09 if is_boss else 0.06), k)
				var alpha := (0.28 + 0.54 * k) * (1.0 - 0.20 * maxf(0.0, k - 0.85) / 0.15)
				canvas.draw_arc(sock_local, ring_r, 0.0, TAU, 16, Color("#2a221c", alpha * 0.55), 3.0 if is_boss else 2.2)
				canvas.draw_arc(sock_local, ring_r, k * 1.4, k * 1.4 + TAU * 0.72, 14, Color(base_col, alpha), 1.8 if is_boss else 1.3)
				if is_boss or k > 0.82:
					var star := pixel * (2.2 if is_boss else 1.4) * k
					var bright := Color(base_col.lightened(0.45), alpha)
					canvas.draw_line(sock_local + Vector2(-star, 0.0), sock_local + Vector2(star, 0.0), bright, pixel * 0.75)
					canvas.draw_line(sock_local + Vector2(0.0, -star), sock_local + Vector2(0.0, star), bright, pixel * 0.75)
		# 2. Forged gear weapon shimmer (gear >= 7 for red-team allies)
		var gear_level := int(unit.get("gear_level", 0))
		if gear_level >= 7 and String(unit.get("team", "")) == "red":
			var shimmer_phase := 0.5 + 0.5 * sin(clock * 4.8 + float(posmod(id.hash(), 23)) * 0.27)
			var is_max := gear_level >= 10
			var gleam_col := Color("#f5dd8f", 0.62 + 0.34 * shimmer_phase) if is_max else Color("#e6cb82", 0.48 + 0.30 * shimmer_phase)
			var arm := pixel * ((2.1 + 0.8 * shimmer_phase) if is_max else (1.5 + 0.5 * shimmer_phase))
			var p := sock_local.round()
			canvas.draw_rect(Rect2(p - Vector2(pixel, pixel), Vector2(pixel * 2.0, pixel * 2.0)), Color("#2b2118", gleam_col.a * 0.48))
			canvas.draw_line(p + Vector2(-arm, 0.0), p + Vector2(arm, 0.0), gleam_col, maxf(1.0, pixel * 0.65))
			canvas.draw_line(p + Vector2(0.0, -arm), p + Vector2(0.0, arm), gleam_col, maxf(1.0, pixel * 0.65))
			canvas.draw_rect(Rect2(p - Vector2(pixel * 0.5, pixel * 0.5), Vector2(pixel, pixel)), Color("#fff7dc", gleam_col.a))
			if is_max:
				var jade := Color("#9be0b7", 0.55 * shimmer_phase + 0.15)
				var diag := arm * 0.72
				canvas.draw_line(p + Vector2(-diag, -diag), p + Vector2(diag, diag), jade, 1.1)
				canvas.draw_line(p + Vector2(-diag, diag), p + Vector2(diag, -diag), jade, 1.1)
	# 3. Guard deflect arcs
	if host._motion_enabled:
		for arc: Dictionary in guard_arcs:
			var t := clampf(float(arc.get("age", 0.0)) / maxf(0.01, float(arc.get("duration", 0.20))), 0.0, 1.0)
			var fade := 1.0 - t
			var center := (arc.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.40)
			var dir: Vector2 = arc.get("dir", Vector2.RIGHT)
			var col: Color = arc.get("color", Color("#e4cc92"))
			var rad := cell.x * (0.26 + 0.08 * t)
			var ang := dir.angle()
			canvas.draw_arc(center + dir * cell.x * 0.10, rad, ang - 0.82, ang + 0.82, 9, Color("#2c241d", fade * 0.75), 3.6)
			canvas.draw_arc(center + dir * cell.x * 0.10, rad, ang - 0.76, ang + 0.76, 9, Color(col, fade * 0.92), 1.8)
	# 4. Tempered gear swing glint particles (gear >= 4)
	if host._motion_enabled:
		for glint: Dictionary in gear_glints:
			var t := clampf(float(glint.get("age", 0.0)) / maxf(0.01, float(glint.get("duration", 0.22))), 0.0, 1.0)
			var fade := 1.0 - t
			var base_pos := (glint.get("world", Vector2.ZERO) as Vector2) * cell
			var dir: Vector2 = glint.get("dir", Vector2.RIGHT)
			var col: Color = glint.get("color", Color("#ece0b8"))
			var accent: Color = glint.get("accent", Color("#fff6dc"))
			var n := int(glint.get("count", 3))
			var seed_v := int(glint.get("seed", 11))
			for i in n:
				var spread := (float(i) / maxf(1.0, float(n - 1)) - 0.5) * 1.55 + float((seed_v + i * 7) % 5 - 2) * 0.06
				var ray := dir.rotated(spread)
				var dist := cell.x * (0.06 + t * (0.24 + float(i % 2) * 0.08))
				var pt := (base_pos + ray * dist + Vector2(0.0, -t * 5.0 + t * t * 7.0)).round()
				var pcol := accent if i % 2 == 0 else col
				canvas.draw_rect(Rect2(pt, Vector2(pixel, pixel)), Color(pcol, fade * 0.92))
