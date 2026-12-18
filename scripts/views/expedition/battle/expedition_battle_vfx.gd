extends RefCounted
## Renders impacts, damage labels, spells and battle transitions.


const ProjectileArt = preload("res://scripts/battle_art/projectile_art.gd")
const CharacterFoley = preload("res://scripts/views/shared/audio/character_foley.gd")
const MeleeArt = preload("res://data/expedition/melee_art.json")
const BoardLayout = preload("res://scripts/battle_art/board_art_layout.gd")
const Specs = preload("res://scripts/views/expedition/battle/expedition_battle_specs.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const ARRIVAL_LIFE = Specs.ARRIVAL_LIFE
const BAR_BACK = Specs.BAR_BACK
const Hurt = preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const POPUP_STAGGER = Specs.POPUP_STAGGER
const POPUP_Y_STAGGER = Specs.POPUP_Y_STAGGER
const MAX_POPUPS = Specs.MAX_POPUPS
const SWING_ANGLES := {
	"Humans/Knight/Bulwark": {&"attack1":.68,&"attack2":-.65,&"attack3":.98},
	"Humans/Knight/Crusader": {&"attack1":-.54,&"attack2":.88},
	"Humans/Knight/Paladin": {&"attack1":-.58,&"attack2":.92},
	"Humans/Knight/Inquisitor": {&"attack":.84},
	"Humans/Knight/Cavalry": {&"attack":.76},
	"Humans/Knight/Commander": {&"attack1":-.52,&"attack2":0.0},
	"Humans/Samurai/Blademaster": {&"attack1":-.48,&"attack2":.74},
	"Humans/Samurai/SwordSaint": {&"attack1":-.62,&"attack2":0.0,&"attack3":.94},
	"Humans/Samurai/Warlord": {&"attack1":.82,&"attack2":-.50,&"attack3":.96},
	"Humans/Samurai/Kensei": {&"attack1":-.56,&"attack2":.86},
	"Humans/Samurai/Berserker": {&"attack1":.88,&"attack2":-.58,&"attack3":.70},
	"Humans/Samurai/Executioner": {&"attack1":.92,&"attack2":-.48,&"attack3":.66,&"attack4":1.04},
	"Humans/Samurai/Spellblade": {&"attack1":-.64,&"attack2":.76},
	"Humans/Samurai/Ronin": {&"attack1":0.0,&"attack2":-.62},
	"Humans/Assassin/Assassin": {&"attack1":-.70,&"attack2":.86},
	"Humans/Assassin/Duelist": {&"attack1":-.52,&"attack2":0.0},
	"Humans/Assassin/Shinobi": {&"attack1":-.66,&"attack2":.74},
	"Humans/Knight/Banneret": {&"attack1":0.0,&"attack2":-.48},
	"Humans/Assassin/Rogue": {&"attack3":.80},
	"Humans/Assassin/ShadowBlade": {&"attack1":0.0,&"attack2":-.63},
	"Humans/Assassin/Nightstalker": {&"attack1":-.72,&"attack2":.78},
	"Humans/Assassin/PhantomThief": {&"attack":-.58},
	"Humans/Monk/TigerClaw": {&"attack1":.64,&"attack2":-.58},
	"Monsters/Undead/DreadKnight": {&"attack1":.79,&"attack2":.24},
	"Monsters/Undead/BoneReaper": {&"attack1":-.64},
	"Monsters/Undead/Abomination": {&"attack1":.86,&"attack2":-.46},
	"Monsters/Undead/Banshee": {&"attack1":-.52,&"attack2":.62},
	"Monsters/Undead/Wraith": {&"attack":-.56},
	"Monsters/Swamp/MireFiend": {&"attack":.78},
	"Monsters/Void/RiftStalker": {&"attack1":-.68},
	"Monsters/Clockwork/SawbladeScamp": {&"attack":.42},
	"Monsters/Abyssal/DrownedCaptain": {&"attack":-.52},
	"Monsters/Inferno/BrimstoneDemon": {&"attack1":.84,&"attack2":-.54},
	"Monsters/Inferno/PitLord": {&"attack":.72,&"attack2":-.42},
	"Monsters/Void/RiftColossus": {&"attack":.86,&"attack2":-.68},
	"Monsters/Swamp/FungalGiant": {&"attack":.88,&"attack2":-.36}
}


# Fixed, uneven directions make overlapping hits readable without random flicker.
const DEBRIS_DIRECTIONS := [
	Vector2(-.92, -.14), Vector2(.77, -.44), Vector2(.14, .68),
	Vector2(-.54, .41), Vector2(.48, .24), Vector2(.23, -.67),
]
static var _dust_brush: ImageTexture


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_dust_brush = null


static func _ground_brush() -> ImageTexture:
	if _dust_brush == null:
		var noise := FastNoiseLite.new()
		noise.seed = 247
		noise.frequency = .095
		var image := Image.create_empty(48, 32, false, Image.FORMAT_RGBA8)
		for y in image.get_height():
			for x in image.get_width():
				var uv := Vector2((x + .5) / 24.0 - 1.0, (y + .5) / 16.0 - 1.0)
				var grain := noise.get_noise_2d(x, y)
				var edge := 1.0 - smoothstep(.18, .99, uv.length() + .30 * grain)
				var alpha := edge * clampf(.58 + .67 * grain, .14, 1.0)
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		_dust_brush = ImageTexture.create_from_image(image)
	return _dust_brush


static func _draw_ground_patch(canvas: CanvasItem, center: Vector2, size: Vector2, pigment: Color) -> void:
	canvas.draw_texture_rect(_ground_brush(), Rect2((center - size * .5).round(), size), false, pigment)


static func _add_shake(host: Control, strength: float) -> void:
	if not host._motion_enabled:
		return
	host._shake_amp = minf(5.5, maxf(host._shake_amp, strength))


static func _trigger_hitstop(host: Control, seconds: float) -> void:
	if not host._motion_enabled or host.snapshot.get("finished", false):
		return
	host._hitstop_remaining = maxf(host._hitstop_remaining, seconds)
	_set_hitstop_pause(host, true)


static func _target_sprite_speed(host: Control) -> float:
	if host._hitstop_active or bool(host.snapshot.get("paused", false)):
		return 0.0
	if host._motion_enabled and host._finisher_slowmo > 0.0 and not bool(host.snapshot.get("finished", false)):
		return 0.30
	return 1.0


static func _sync_sprite_speeds(host: Control) -> void:
	var target := _target_sprite_speed(host)
	for sprite: AnimatedSprite2D in host._sprites.values():
		if is_instance_valid(sprite) and not is_equal_approx(sprite.speed_scale, target):
			sprite.speed_scale = target


static func _set_hitstop_pause(host: Control, paused: bool) -> void:
	host._hitstop_active = paused
	_sync_sprite_speeds(host)


const PARTICLE_GROUP_LIMIT := 24
const PARTICLE_LIMIT := 96
const STEP_COLORS := {"dust": Color("#a89a82"), "wet": Color("#81b7b1"), "snow": Color("#e1edf0")}


static func _queue_particles(host: Control, queue: Array, effect: Dictionary) -> void:
	var groups := 0
	var particles := 0
	for active: Array in [host._step_dust, host._impact_particles, host._death_bursts]:
		groups += active.size()
		for item: Dictionary in active:
			particles += int(item.count)
	while groups >= PARTICLE_GROUP_LIMIT or particles + int(effect.count) > PARTICLE_LIMIT:
		var evict: Array = host._step_dust
		var index := 0 if not evict.is_empty() else -1
		if index < 0 and int(effect.priority) > 0:
			evict = host._impact_particles
			for i in evict.size():
				if evict[i].priority < effect.priority:
					index = i
					break
		if index < 0:
			return
		particles -= int(evict[index].count)
		evict.remove_at(index)
		groups -= 1
	queue.append(effect)


static func spawn_step(host: Control, id: String, foot: Vector2, direction: Vector2) -> void:
	if not _particles_enabled(host) or host._step_cooldown.has(id):
		return
	host._step_cooldown[id] = .24
	var world: Vector2 = (foot - host._board_rect().position) / host._cell_size()
	_queue_particles(host, host._step_dust, {"world": world, "direction": -direction,
		"color": STEP_COLORS[host._step_surface], "surface": host._step_surface,
		"age": 0.0, "duration": .23, "count": 2, "priority": 0})


static func melee_art(visual: String, action: StringName) -> Dictionary:
	var record: Dictionary = MeleeArt.data.get(visual, {})
	return record.get("actions", {}).get(String(action), record)


static func melee_sound(src_visual: String, melee_effect: String) -> String:
	match melee_effect:
		"ember": return "ember_impact"
		"venom": return CharacterFoley.cue(src_visual, "impact_acid")
		"spectral": return CharacterFoley.cue(src_visual, "impact_ghost")
		"splash": return CharacterFoley.cue(src_visual, "impact_water")
		"steam": return CharacterFoley.cue(src_visual, "impact_steam")
		"gust": return CharacterFoley.cue(src_visual, "impact_air")
		"punch": return CharacterFoley.cue(src_visual, "impact_drum")
		"bash": return CharacterFoley.cue(src_visual, "impact_stone")
		"pinch": return CharacterFoley.cue(src_visual, "impact_shell")
		"rake", "pounce": return CharacterFoley.cue(src_visual, "impact_bone")
	return ""


# Resolve only audio metadata. Loading projectile artwork here would stall wave entry.
static func wave_sounds(units: Array, landings: Dictionary) -> Array:
	var cues := {}
	var seen := {}
	for unit: Dictionary in units:
		var visual := String(unit.get("visual", ""))
		if visual.is_empty() or seen.has(visual):
			continue
		seen[visual] = true
		var shot: Dictionary = ProjectileArt.Catalog.data.get(visual, {})
		var attacks: Dictionary = ProjectileArt.BasicAttacks.data.get(visual, {})
		for action in attacks:
			cues[CharacterFoley.cue(visual, action)] = true
			var recipe := melee_art(visual, action)
			cues[melee_sound(visual, recipe.get("effect", ""))] = true
			if not shot.is_empty():
				var variant: Dictionary = shot.get("actions", {}).get(action, shot)
				cues[ProjectileArt.impact_sound(visual, variant.style)] = true
		for cue in landings.get(visual, {}).values():
			cues[cue] = true
	cues.erase("")
	return cues.keys()


static func melee_material(effect: String) -> String:
	match effect:
		"thrust": return "shaft"
		"bash", "punch", "gust", "steam": return "blunt"
		"rake", "pounce", "pinch", "spectral": return "claw"
		"splash": return "water"
		"ember": return "fire"
		"venom": return "toxin"
	return "blade"


static func contact_color(kind: String, standard: Color) -> Color:
	match kind:
		"blunt": return Color("#c2a17b")
		"claw": return Color("#dfc6ab")
		"fire": return Color("#f0914f")
	return standard


static func contact_shape(kind: String) -> String:
	match kind:
		"blunt": return "cloud"
		"claw", "fire": return "wisp"
		"blade", "shaft": return "shard"
	return ""


static func react(host: Control, id: String, direction: Vector2, heavy: bool, material: String, cut := Vector2.ZERO) -> void:
	var sprite: AnimatedSprite2D = host._sprites.get(id)
	if sprite == null:
		return
	var previous: Dictionary = host._reactions.get(id, {})
	if not heavy and previous.get("heavy", false) and previous.age < 0.08:
		return
	host._flash[id] = Specs.FLASH_LIFE * (0.90 if heavy else 0.52)
	sprite.material.set_shader_parameter("impact_from", -direction)
	if not host._motion_enabled:
		return
	var mass := clampf(host.unit_height(id) / (host._cell_size().y * 0.62), 0.72, 2.55)
	var blunt := material in ["blunt", "claw"]
	var lean := direction
	if heavy and material == "blade" and not cut.is_zero_approx():
		lean = direction.lerp(cut if cut.dot(direction) >= 0.0 else -cut, .42).normalized()
	host._reactions[id] = {"direction":direction,"lean":lean,"age":0.0,"duration":0.23 if heavy else 0.115,
		"force":(0.27 if heavy else 0.07) / pow(mass, 1.5), "heavy":heavy, "blunt":blunt,
		"squash":(0.14 if heavy else 0.034) / mass if blunt else (0.034 if heavy else 0.010) / mass}


static func spawn_impact(host: Control, hit: Dictionary, world: Vector2, direction: Vector2, color: Color, shape := "") -> void:
	if not _particles_enabled(host):
		return
	var heavy := bool(hit.get("heavy", false))
	_queue_particles(host, host._impact_particles, {"world": world, "direction": direction,
		"color": color, "shape": shape,
		"age": 0.0, "duration": .24 if heavy else .15,
		"count": 6 if heavy else 3, "priority": int(heavy)})


static func _particles_enabled(host: Control) -> bool:
	return host._motion_enabled and not host.snapshot.get("paused", false) and host.is_visible_in_tree()


static func apply_impact_camera(host: Control) -> void:
	var priority: int = host._impact_camera_rank
	if priority == 0 or not _particles_enabled(host):
		return
	if host._impact_camera_cooldown > 0.0 and priority <= host._shake_rank:
		return
	host._impact_camera_cooldown = .18
	host._shake_rank = priority
	host._shake_direction = host._impact_camera_direction
	host._shake_phase = 0.0
	var strength := 1.25 + .52 * clampf(host._impact_camera_weight, 0.0, 2.0)
	_add_shake(host, 4.2 if priority == 3 else (3.25 if priority == 2 else strength))
	var stop := .038 if priority == 3 else (.030 if priority == 2 else .018)
	_trigger_hitstop(host, stop / clampf(float(host.snapshot.get("playback_speed", 1.0)), 1.0, 2.0))


static func offer_impact_camera(host: Control, rank: int, weight: float, direction: Vector2) -> void:
	if rank < host._impact_camera_rank or (rank == host._impact_camera_rank and weight <= host._impact_camera_weight):
		return
	host._impact_camera_rank = rank
	host._impact_camera_weight = weight
	host._impact_camera_direction = direction if not direction.is_zero_approx() else Vector2.DOWN


static func spawn_ground_impact(host: Control, world: Vector2, direction: Vector2, radius: float, burns: bool) -> void:
	if not _particles_enabled(host):
		return
	var surface: String = host._impact_surfaces.get(Vector2i(world.floor()), "dust")
	var ash := burns and surface not in ["water", "wet"]
	var duration := 1.6 if ash else (.55 if surface in ["water", "wet"] else .32)
	host._ground_impacts.append({"world":world, "direction":direction, "surface":surface,
		"radius":clampf(radius, .19, .56), "ash":ash, "age":0.0, "duration":duration})
	if host._ground_impacts.size() > 8:
		host._ground_impacts.remove_at(0)


static func _ingest_damage_popups(host: Control, value: Dictionary) -> void:
	if not value.get("settlement", {}).is_empty():
		host._popups.clear()
		return
	var raw: Array = value.get("damage_popups", [])
	if raw.is_empty():
		return
	var unit_by_id: Dictionary = {}
	for unit in value.get("units", []):
		if unit is Dictionary:
			unit_by_id[host._unit_key(unit)] = unit
	var active_on_target: Dictionary = {}
	for existing in host._popups:
		var tid  := String(existing.get("target_id", ""))
		active_on_target[tid] = int(active_on_target.get(tid, 0)) + 1
	for item in raw:
		if not item is Dictionary:
			continue
		var serial  := int(item.get("serial", 0))
		if serial <= 0 or host._popup_seen.has(serial):
			continue
		host._popup_seen[serial] = true
		if host._popup_seen.size() > 160:
			var keys  = host._popup_seen.keys()
			for k in keys.slice(0, 60):
				host._popup_seen.erase(k)
		var target_id  := String(item.get("target_id", ""))
		var target_unit: Dictionary = unit_by_id.get(target_id, {})
		var amount  := float(item.get("amount", 0.0))
		if amount < 0.5:
			continue
		var max_hp  := maxf(1.0, float(target_unit.get("max_hp", 100.0)))
		var kind  := String(item.get("kind", "melee"))
		var lethal  := bool(item.get("lethal", false))
		var is_boss  := bool(target_unit.get("boss", false))
		var heavy  := lethal or amount >= max_hp * 0.24 or (is_boss and amount >= max_hp * 0.055)
		var ally_hit  := String(target_unit.get("team", "")) == "red"
		if not host._motion_enabled:
			continue
		# Merge rapid light hits on the same target within 0.18s to keep the battlefield visually clean!
		if not heavy and not lethal:
			var merged  := false
			for existing in host._popups:
				if String(existing.get("target_id", "")) == target_id and not bool(existing.get("heavy", false)) and not bool(existing.get("lethal", false)) and float(existing.get("age", 1.0)) < 0.18:
					existing["amount"] = int(existing.get("amount", 0)) + maxi(1, roundi(amount))
					existing["age"] = minf(float(existing.age), 0.0)
					merged = true
					break
			if merged:
				continue
		var raw_world: Vector2 = target_unit.get("position", item.get("position", Vector2.ZERO))
		var world_pos: Vector2 = host._grounded_position(raw_world, raw_world)
		var slot_idx  := int(active_on_target.get(target_id, 0))
		active_on_target[target_id] = slot_idx + 1
		var lane  := (serial + slot_idx) % POPUP_STAGGER.size()
		var drift_x: float = POPUP_STAGGER[lane]
		var drift_y: float = POPUP_Y_STAGGER[slot_idx % POPUP_Y_STAGGER.size()]
		for existing in host._popups:
			if String(existing.get("target_id", "")) == target_id and float(existing.get("age", 1.0)) < 0.28:
				if absf(float(existing.get("drift_x", 0.0)) - drift_x) < 28.0 and absf(float(existing.get("drift_y", 0.0)) - drift_y) < 16.0:
					drift_y -= 17.0
					drift_x += 16.0 if drift_x >= 0.0 else -16.0
		var mat_tag := ""
		var hit_rec: Variant = host._vfx_depth.status_residuals.get(target_id, null)
		if hit_rec is Dictionary:
			mat_tag = String((hit_rec as Dictionary).get("kind", ""))
		host._popups.append({
			"target_id": target_id,
			"world": world_pos,
			"amount": maxi(1, roundi(amount)),
			"heavy": heavy,
			"lethal": lethal,
			"kind": kind,
			"material": mat_tag,
			"ally_hit": ally_hit,
			"age": -.036 if heavy else -.022,
			"duration": 0.72 if lethal else (0.56 if heavy else 0.42),
			"drift_x": drift_x,
			"drift_y": drift_y,
		})
		if host._popups.size() > MAX_POPUPS:
			host._popups.remove_at(0)


static func _spawn_death_burst(host: Control, unit: Dictionary) -> void:
	if not _particles_enabled(host):
		return
	var is_boss  := bool(unit.get("boss", false))
	var raw_pos: Vector2 = unit.get("position", Vector2.ZERO)
	var pos: Vector2 = host._grounded_position(raw_pos, raw_pos)
	var id  = host._unit_key(unit)
	_queue_particles(host, host._death_bursts, {
		"world": pos,
		"age": 0.0,
		"duration": .42 if is_boss else .28,
		"boss": is_boss,
		"team": String(unit.get("team", "blue")),
		"seed": abs(id.hash()) % 997,
		"count": 6 if is_boss else 4,
		"priority": 2 if is_boss else 1,
	})
	# Keep the finisher one tier above a heavy attack.
	var team  := String(unit.get("team", "blue"))
	if team == "blue":
		var enemies_left  := 0
		for u in host.snapshot.get("units", []):
			if u is Dictionary and String(u.get("team", "")) == "blue" and float(u.get("hp", 0.0)) > 0.0:
				enemies_left += 1
		if (is_boss or enemies_left == 0) and host._finisher_rings.is_empty():
			offer_impact_camera(host, 3, 2.0 if is_boss else 1.0, Vector2.DOWN)
			host._finisher_rings.append({
				"world": pos,
				"age": 0.0,
				"duration": 0.49 if is_boss else 0.40,
				"boss": is_boss,
			})
			host._finisher_flash = 0.12 if is_boss else 0.07
			if not host.snapshot.get("finished", false):
				host._finisher_slowmo = 0.14
			host._impact_polish.register_death(host, unit, pos, true)
			host._play_combat_sound("finisher_zing", -16.0 if is_boss else -17.5, pos)
			return
	host._impact_polish.register_death(host, unit, pos, false)


static func projectile_pose(host: Control, projectile: Dictionary, position: Vector2, art: Dictionary, cell: Vector2, socket: Vector2) -> Dictionary:
	var target: Dictionary = host._combat_units.get(projectile.get("target_id", ""), {})
	var area: bool = projectile.get("kind", "arrow") == "fireball"
	var destination: Vector2 = target.get("position", position) if not area else projectile.get("destination", position)
	var launch: Vector2 = projectile.get("launch_position", position)
	var remaining := position.distance_to(destination)
	var progress := clampf(launch.distance_to(position) / maxf(.01, launch.distance_to(destination)), 0.0, 1.0)
	var start_weight := 1.0 - smoothstep(0.0, 0.32, progress)
	var delta := (destination - position) * cell
	var direction := delta.normalized() if not delta.is_zero_approx() else Vector2.RIGHT
	var source: String = projectile.get("source_id", "")
	var release_height := maxf(cell.y * .32, host._head_height(source) - host.unit_height(source) * .38)
	if socket != Vector2.ZERO:
		release_height = -socket.y * cell.y
	var head := position * cell
	if area or art.get("style") == "trap":
		var lift := release_height * (1.0 - progress)
		if host._motion_enabled:
			lift += cell.y * .24 * sin(PI * progress)
		head.y -= lift
		direction = (direction + Vector2.DOWN * release_height / maxf(cell.x, launch.distance_to(destination) * cell.x)).normalized()
	else:
		head.y -= release_height
		if not target.is_empty() and remaining > 0.0:
			var fraction := Hurt.swept_hit_fraction(position, destination, target)
			var travel := delta.length() * (fraction if is_finite(fraction) else 1.0)
			var contact := _body_contact(host, String(target.id), destination * cell, direction, cell, remaining < 1.15)
			head = head.lerp(contact - direction * travel, progress)
	head.x += socket.x * cell.x * start_weight
	return {"head":head, "direction":direction, "height":maxf(0.0, position.y - head.y / cell.y),
		"fallback":"flame" if area else "arrow"}


static func _draw_projectiles(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	var origin: Vector2 = host._board_rect().position
	var pscale := ProjectileArt.world_pixel_scale(cell.y)
	for flash: Dictionary in host._combat_light.launch_flashes:
		var center: Vector2 = (flash.world as Vector2) * cell
		ProjectileArt.draw_launch(canvas, flash.art, center, flash.direction, cell.y,
			float(flash.age), float(flash.duration), origin, host._motion_enabled, pscale)
	for shot: Dictionary in host._combat_light.shots:
		var art: Dictionary = shot.art
		var head: Vector2 = shot.head
		var direction: Vector2 = shot.direction
		if art.is_empty():
			var flame: bool = shot.fallback == "flame"
			art = {"style":shot.fallback, "shape":"wisp" if flame else "arrow",
				"color":Color("#edaa61") if flame else Color("#d2c4a3")}
		var emission: Vector3 = host.CombatLight.profile(art)
		if emission.y > 0.0:
			var glow := clampf(cell.x * .30, 9.0, 24.0)
			_draw_ground_patch(canvas, head, Vector2(glow, glow * .85),
				Color(art.color, emission.y * (.32 if host._motion_enabled else .12)))
		var anim_time := float(shot.get("flight_age", host._art_clock))
		ProjectileArt.draw_flight(canvas, art, head, direction, cell.y, anim_time, origin, host._motion_enabled, pscale)


static func _hit_key(host: Control, hit: Dictionary) -> Variant:
	if hit.has("serial"):return hit.serial
	return [hit.get("kind","melee"),hit.get("source_id",""),hit.get("target_id",""),hit.get("position",Vector2.ZERO)]


static func _swing_tangent(host: Control, source: AnimatedSprite2D, incoming: Vector2, action := &"") -> Vector2:
	if source == null:
		return incoming
	if action == &"":
		action = source.animation
	var angles: Dictionary = SWING_ANGLES.get(source.get_meta("visual", ""), {})
	if not angles.has(action):
		return incoming
	# The frame mirrors horizontally even when two fighters approach diagonally.
	var tangent  := Vector2.from_angle(float(angles[action]))
	if source.flip_h:
		tangent.x = -tangent.x
	return tangent


static func _body_contact(host: Control, target: String, foot: Vector2, incoming: Vector2, cell: Vector2, sample_frame: bool=true) -> Vector2:
	var sprite: AnimatedSprite2D=host._sprites.get(target)
	var height :=cell.y*.62
	var width :=height*.54
	var head :=height
	if sprite!=null:
		var bounds: Rect2=host._figure_bounds.get(sprite.get_meta("visual"),Rect2())
		head=host._head_height(target)
		height=clampf(bounds.size.y*sprite.scale.y,1.0,maxf(1.0,host.unit_height(target)*1.25))
		width=clampf(bounds.size.x*sprite.scale.x*.62,height*.30,height*1.35)
		foot=sprite.position-host._board_rect().position
	var center :=foot+Vector2(0,-head+height*.52)
	var radii :=Vector2(maxf(1.,width*.5),maxf(1.,height*.31))
	var reach :=1./maxf(.0001,(incoming/radii).length())
	if sprite!=null and sample_frame:
		var origin =host._board_rect().position
		return host._impact_silhouette.edge(sprite,origin+center,incoming,reach*1.14)-origin
	return center-incoming*reach


static func melee_contact(host: Control, source: AnimatedSprite2D, action: StringName,
		recipe: Dictionary, target: String, fallback: Vector2, incoming: Vector2, cell: Vector2) -> Vector2:
	if source == null or not recipe.has("anchor") or not source.sprite_frames.has_animation(action):
		return fallback
	var frame := ProjectileArt.contact_frame(String(source.get_meta("visual", "")), action)
	var texture := source.sprite_frames.get_frame_texture(action, frame)
	var defender: AnimatedSprite2D = host._sprites.get(target)
	if texture == null or defender == null:
		return fallback
	var uv := Vector2(float(recipe.anchor[0]), float(recipe.anchor[1]))
	if source.flip_h:
		uv.x = 1.0 - uv.x
	var board_origin: Vector2 = host._board_rect().position
	var point := source.transform * (source.offset + (uv - Vector2(.5, .5)) * texture.get_size()) - board_origin
	var side := incoming.orthogonal()
	var body_height: float = host.unit_height(target)
	var adjustment := clampf((point - fallback).dot(side), -body_height * .18, body_height * .18)
	var aim := board_origin + fallback + incoming * body_height * .18 + side * adjustment
	var contact: Vector2 = host._impact_silhouette.edge(defender, aim, incoming, maxf(cell.y * .07, body_height * .31)) - board_origin
	# Keep near misses in the defender's visible body when the combat hitbox is broader than the art.
	return contact if contact.distance_to(fallback) < body_height * .42 else fallback


static func projectile_approach(host: Control, hit: Dictionary, contact: Vector2, direction: Vector2) -> Vector2:
	var id: String = hit.get("projectile_id", "")
	if id.is_empty():
		return direction
	var cell: Vector2 = host._cell_size()
	for shot: Dictionary in host._combat_light.shots:
		if shot.id != id:
			continue
		var delta: Vector2 = contact * cell - shot.head
		if delta.length() > cell.x * .04 and delta.normalized().dot(direction) > .25:
			return delta.normalized()
		break
	return direction


static func _hit_direction(host: Control, hit: Dictionary) -> Vector2:
	var incoming: Vector2=hit.get("incoming",Vector2.ZERO)
	if not incoming.is_zero_approx():return incoming.normalized()
	var source  := String(hit.get("source_id", ""))
	if host._sprite_targets.has(source):
		var contact: Vector2 = hit.get("position", Vector2.ZERO)
		var point  = host._board_rect().position + contact * host._cell_size()
		var delta: Vector2 = point - host._sprite_targets[source]
		if delta.length_squared() > .01:
			return delta.normalized()
	var actor: AnimatedSprite2D=host._sprites.get(source)
	return Vector2.LEFT if actor!=null and actor.flip_h else Vector2.RIGHT


## A stepped pixel slash stroke aligned to integer screen coordinates.
static func _impact_stroke(canvas: CanvasItem, start: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var s  := start.round()
	var t  := tip.round()
	var dir  := t - s
	if dir.length_squared() < 0.01:
		canvas.draw_rect(Rect2(s, Vector2(2, 2)), color)
		return
	var normal  := (dir.normalized().orthogonal() * maxf(1.0, roundf(width))).round()
	var shoulder  := s.lerp(t, .28).round()
	canvas.draw_colored_polygon(PackedVector2Array([s, (shoulder + normal).round(), t, (shoulder - normal).round()]), color)


static func _spell_remaining(host: Control, hit: Dictionary) -> float:
	var duration  := float(hit.get("duration", .50 if hit.get("kind") == "fireball" else host.snapshot.get("hit_life", .26)))
	var mark: Dictionary = host._hit_marks.get(_hit_key(host, hit), {})
	var age := float(mark.get("age", duration - float(hit.life) + host._snapshot_age))
	return clampf(1.0 - age / maxf(.01, duration), 0.0, 1.0)


static func _draw_contact(canvas: CanvasItem, center: Vector2, direction: Vector2, kind: String,
		color: Color, fade: float, extent: float, motion: bool) -> void:
	var age := 1.0 - fade
	var ink := Color(color.darkened(.63), fade * 0.72)
	var tint := Color(color, fade)
	var span := extent * (0.82 + (0.37 if motion else 0.0) * age)
	var bright := Color(color.lightened(.54), fade)
	var across := direction.orthogonal()
	if not motion:
		canvas.draw_rect(Rect2(center.round() - Vector2(2, 1), Vector2(4, 2)), bright)
		return
	match kind:
		"blade":
			var start := -1.02 + age * 0.88 + direction.angle()
			var end := start + 1.4
			var pivot := center - direction * span * .68
			canvas.draw_arc(pivot, span * .75, start, end, 7, ink, 4.0)
			canvas.draw_arc(pivot, span * .75, start + .1, end, 7, tint, 2.0)
		"shaft", "metal":
			_impact_stroke(canvas, center - direction * span, center, 2.1, ink)
			for sign_value: float in [-1.0, 1.0]:
				_impact_stroke(canvas, center, center + (across * sign_value - direction * .52) * span * .74, 1.0, bright)
		"blunt", "claw":
			var floor := center + Vector2(0, extent * .54)
			_draw_ground_patch(canvas, floor + direction * age * span * .40, Vector2(span * 2.1, span * .67),
				Color(color, fade * .64))
			if kind == "claw":
				for slip: float in [-.33, 0.0, .33]:
					var start := center + across * span * slip
					_impact_stroke(canvas, start - direction * span * .64, start + direction * span * .23, 1.1, tint)
		"fire":
			if age < 0.20:
				canvas.draw_circle(center, span * .44 * (1.0 - age * 2.5), bright)
			for i in 5:
				var ray := Vector2.from_angle(float(i) * TAU / 5.0 + .16)
				var tip := center + ray * span * smoothstep(0.0, .65, age)
				_impact_stroke(canvas, tip - ray * span * .31, tip, maxf(1.0, span * .12 * fade), tint)
			_draw_ground_patch(canvas, center, Vector2(span * 2.0, span * .74), Color(color.darkened(.24), fade * .52))
		"ice", "electric":
			for i in 5:
				var ray := Vector2.from_angle(float(i) * TAU / 5.0 + .34)
				var tip := center + ray * span * (0.48 + age * .5)
				_impact_stroke(canvas, center.lerp(tip, .46), tip, 1.9 if kind == "ice" else 1.0, tint)
		"water", "toxin", "arcane":
			var spill := span * lerpf(.45, 1.0, smoothstep(0.0, .75, age))
			_draw_ground_patch(canvas, center + direction * spill * .30, Vector2(spill * 2.3, spill * .86),
				Color(color, fade * .66))
	if age < 0.28:
		canvas.draw_rect(Rect2(center.round() - Vector2.ONE, Vector2(3.0, 3.0)), bright)


static func _draw_area_impact(canvas: CanvasItem, center: Vector2, reach: float, kind: String,
		color: Color, fade: float, motion: bool, rotation: float) -> void:
	var age := 1.0 - fade
	var spread := 1.0 - (1.0 - age) * (1.0 - age)
	var ground_color := color.darkened(.28) if kind != "water" else color.lerp(Color("#c7d7d2"), .24)
	var footprint := reach * (lerpf(.47, 1.05, spread) if motion else .87)
	_draw_ground_patch(canvas, center, Vector2(footprint * 2.05, footprint * .86),
		Color(ground_color, fade * (.62 if motion else .48)))
	if not motion:
		canvas.draw_rect(Rect2(center.round() - Vector2(2, 1), Vector2(4, 2)), Color(color.lightened(.40), fade))
		return
	var bright := Color(color.lightened(.59), fade)
	if kind == "fire" and age < .28:
		var heat := (1.0 - age / .28) * fade
		_draw_ground_patch(canvas, center - Vector2(0, reach * .12), Vector2(footprint, footprint * .69), Color(bright, heat))
		canvas.draw_rect(Rect2(center - Vector2(3, 2), Vector2(6, 3)), Color("#ffe9bd", heat))
	for i in DEBRIS_DIRECTIONS.size():
		var direction: Vector2 = DEBRIS_DIRECTIONS[i].rotated(rotation)
		var floor := (center + direction * Vector2(1, .56) * reach * (.12 + spread * .77)).round()
		var loft := reach * (0.13 + float(i % 3) * .05) * sin(PI * age)
		match kind:
			"toxin":
				var drift := floor + Vector2(4.0 + reach * .12, -loft) * age
				_draw_ground_patch(canvas, drift, Vector2(reach * .80, reach * .45) * (0.55 + age), Color(color, fade * .57))
			"water":
				var tail := floor - direction * Vector2(1, .40) * reach * .16
				_impact_stroke(canvas, tail, floor - Vector2(0, loft), 1.0, Color(bright, fade * .76))
				if i % 2 == 0:
					_draw_ground_patch(canvas, floor, Vector2(reach * .36, reach * .12), Color(bright, fade * .68))
			"ice", "electric":
				var tip := floor - Vector2(direction.x * reach * .07, loft + reach * .09)
				_impact_stroke(canvas, floor, tip, 2.0 if kind == "ice" else 1.0, bright)
			_:
				var tip := floor - Vector2(0, loft * (1.25 if kind == "fire" else .85))
				_impact_stroke(canvas, tip - direction * reach * .13, tip, 1.0, Color(bright, fade * (.85 if i % 2 == 0 else .56)))


static func _draw_melee_accent(canvas: CanvasItem, center: Vector2, face: Vector2, cut: Vector2,
		effect: String, pigment: Color, fade: float, extent: float) -> void:
	var phase := 1.0 - fade
	var side := face.orthogonal()
	var light := Color(pigment.lightened(.45), fade)
	var span := extent * (.66 + phase * .48)
	match effect:
		"glint", "double", "chop", "spectral":
			var edge := cut
			if effect == "chop" and absf(edge.y) < .32:
				edge = Vector2(face.x * .52, .85).normalized()
			var tip := center + edge * span * phase * .45
			_impact_stroke(canvas, tip - edge * span, tip + edge * span * .54,
				2.6 if effect == "chop" else 1.4, light)
			if effect in ["double", "spectral"]:
				var echo := tip + edge.orthogonal() * span * (.27 + phase * .24)
				_impact_stroke(canvas, echo - edge * span * .65, echo + edge * span * .58, 1.0, Color(pigment, fade * .69))
		"thrust":
			_impact_stroke(canvas, center - face * span * 1.45, center + face * span * .58, 1.25, light)
		"bash", "punch", "gust", "steam":
			var bed := center + (Vector2.DOWN * .40 if effect in ["bash", "punch"] else Vector2.UP * phase * .72) * span
			var stretch := 2.4 if effect in ["bash", "gust"] else 1.3
			_draw_ground_patch(canvas, bed + face * phase * span, Vector2(span * stretch, span * .64), Color(pigment, fade * .80))
			if effect in ["bash", "punch"]:
				_impact_stroke(canvas, center - face * span * .53, center + face * span * .36, 2.0, light)
		"pounce", "pinch", "splash", "ember", "venom":
			for sign_value: float in [-1.0, 1.0]:
				var spread := side * sign_value * span * (.42 + phase * .49)
				var lift := Vector2.UP * sin(PI * phase) * span * (.92 if effect == "splash" else .44)
				var tip := center + spread + lift + face * phase * span * .72
				var root := center + spread * .42 - face * span * (.58 if effect == "pounce" else .22)
				_impact_stroke(canvas, root, tip, 1.9 if effect == "pinch" else 1.2, light)


static func _draw_spell_ground(host: Control, cell: Vector2) -> void:
	var origin  = host._board_rect().position
	for hit in host.snapshot.get("hits", []):
		if not hit is Dictionary or hit.get("kind") != "fireball":
			continue
		if not host._hit_marks.has(_hit_key(host, hit)):
			continue
		var fade  = _spell_remaining(host, hit)
		if fade <= 0.0:
			continue
		var center: Vector2 = origin + hit.position * cell
		var reach  := maxf(0., float(hit.get("aoe_radius", 0.0))) * cell.x
		var art: Dictionary = host._hit_marks.get(host._hit_key(hit), {}).get("art", {})
		var color: Color = art.get("pigment", art.get("color", Color("#edaa61")))
		var material: String = art.get("contact", "fire")
		var rotation := float(posmod(int(hit.get("serial", 0)), 9)) * .34
		_draw_area_impact(host, center, maxf(reach, cell.x * .28), material, color, fade, host._motion_enabled, rotation)
		if host._motion_enabled:
			ProjectileArt.draw_breakup(host, art, center, Vector2.RIGHT, clampf(reach * .36, 4.0, 18.0), fade, true)
		if art.has("impact"):
			var pscale := ProjectileArt.world_pixel_scale(cell.y)
			var extent := clampf(reach * .62, cell.x * .28, cell.x * .58)
			ProjectileArt.draw_frame(host, art, "impact", center - Vector2(0, cell.y * 0.12), extent,
				0.0, 1.0 - fade, host._shake_offset, fade, pscale)



static func _draw_hits(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	var life  := maxf(.01, float(host.snapshot.get("hit_life", .26)))
	for hit in host.snapshot.get("hits", []):
		if not hit is Dictionary:continue
		var target  := String(hit.get("target_id", ""))
		var center: Vector2 = hit.get("position", Vector2.ZERO) * cell
		var kind  := String(hit.get("kind", "melee"))
		if kind == "fireball":continue
		var mark: Dictionary=host._hit_marks.get(_hit_key(host, hit),{})
		if mark.is_empty():continue
		var ratio := clampf(1.0 - float(mark.age) / life, 0.0, 1.0)
		if ratio <= 0.0:continue
		var direction: Vector2=mark.incoming
		center = (mark.contact as Vector2) * cell if mark.has("contact") else _body_contact(host, target,center,direction,cell)
		var art: Dictionary = mark.get("art", {})
		var material: String = mark.get("material", "blade" if kind == "melee" else "shaft")
		var color: Color = mark.get("pigment", art.get("pigment", contact_color(material, Color("#d4e7e9") if mark.cool else Color("#ffe6b5"))))
		var effect: String = mark.get("melee_effect", "")
		var tangent: Vector2 = mark.cut if material in ["blade", "claw"] else direction
		var extent := clampf(cell.x * (0.25 if hit.get("heavy", false) else 0.16), 5.0, 20.0)
		var pscale := ProjectileArt.world_pixel_scale(cell.y)
		if host._motion_enabled and float(mark.get("contact_age", 1.0)) < .022 and art.get("style") in ["arrow", "bolt", "spear", "needle", "tracer"]:
			ProjectileArt.draw_terminal(canvas, art, center, mark.get("approach", direction), cell.y,
				host._art_clock, host._board_rect().position, pscale)
		if not host._motion_enabled or effect not in ["glint", "double", "chop", "spectral", "bash", "punch", "gust", "steam"]:
			_draw_contact(canvas, center, tangent, material, color, ratio, extent, host._motion_enabled)
		if host._motion_enabled and not effect.is_empty():
			_draw_melee_accent(canvas, center, direction, tangent, effect, color, ratio, extent)
		if not art.is_empty():
			ProjectileArt.draw_impact(canvas, art, center, extent, ratio, host._motion_enabled, host._board_rect().position, direction, pscale)



static func _draw_combat_overlay(host: Control, canvas: CanvasItem) -> void:
	var batch: ParticleBatch2D = host._vfx_particle_batch if is_instance_valid(host._vfx_particle_batch) else null
	if host.snapshot.is_empty():
		if batch != null:
			batch.clear_instances()
		return
	var cell =host._cell_size()
	var board_pos: Vector2 = host._board_rect().position
	if batch != null:
		batch.position = board_pos
		batch.begin()
	canvas.draw_set_transform(board_pos)
	if not host.snapshot.get("finished", false):
		_draw_projectiles(host, canvas,cell)
	_draw_hits(host, canvas,cell)
	_draw_impact_particles(host, canvas, cell, batch)
	host._vfx_depth.draw_overlay_depth(host, canvas, cell)
	host._impact_polish.draw_overlay_impacts(host, canvas, cell)
	host._actor_motion.draw_overlay_layer(host, canvas, cell)
	var placed: Array=[]
	var units_with_bars: Array=[]
	for unit in host.snapshot.get("units",[]):
		if not unit is Dictionary or float(unit.get("hp",0.0))<=0.0:continue
		if host._show_health_bar(unit):
			units_with_bars.append(unit)
		else:
			var at =(host._head_anchor(unit,cell)-Vector2(2,4)).round()
			host._draw_faction_seal(canvas,at,str(unit.get("team","red")))
	# Quiet markers stay at their own heads. Only visible bars compete for space.
	units_with_bars.sort_custom(func(a,b):return host._unit_key(a)<host._unit_key(b))
	for unit in units_with_bars:
		var bar =host._place_bar(unit,cell,placed)
		var anchor =host._head_anchor(unit,cell).round()
		if anchor.y-bar.end.y>4.0:
			canvas.draw_rect(Rect2(Vector2(anchor.x,bar.end.y),Vector2(1,anchor.y-bar.end.y)),Color(BAR_BACK,.32))
		host._draw_health_bar(canvas,unit,bar)
		# Anchor each ember to its own allocated lane, even at identical foot positions.
		var id  = host._unit_key(unit)
		if host._spell_targets.has(id):
			var heat  = _spell_remaining(host, host._spell_targets[id])
			if heat > 0.0:
				var end  := Vector2(bar.end.x + 1., bar.position.y - 1.)
				var hit: Dictionary = host._spell_targets[id]
				var art: Dictionary = host._hit_marks.get(host._hit_key(hit), {}).get("art", {})
				var pigment: Color = art.get("color", Color("#efa35d"))
				canvas.draw_rect(Rect2(end,Vector2(4,4)),Color(pigment.darkened(.55),heat))
				canvas.draw_rect(Rect2(end + Vector2(1,-1),Vector2(2,4)),Color(pigment,heat))
				canvas.draw_rect(Rect2(end + Vector2(2,-2),Vector2(1,2)),Color(pigment.lightened(.55),heat))
	_draw_death_bursts(host, canvas, cell, batch)
	if batch != null:
		batch.commit()
	_draw_finisher_burst(host, canvas, cell)
	_draw_damage_popups(host, canvas, cell)
	_draw_heals(host, canvas, cell)
	if host.is_deploying():
		host._draw_deployment_overlay(canvas, cell)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_vignette(host, canvas)


static func impact_surfaces(plan: Dictionary) -> Dictionary:
	var surfaces := {}
	for tile: Dictionary in plan.floor:
		if String(tile.id).begins_with("ground/cedar"):
			surfaces[tile.cell] = "wood"
	for cell: Vector2i in plan.visual_wet:
		surfaces[cell] = "water"
		if not plan.ferry.is_empty():
			for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var bank := cell + side
				if not plan.visual_wet.has(bank) and not surfaces.has(bank):
					surfaces[bank] = "wet"
	for bridge: Dictionary in plan.bridges:
		var wood := BoardLayout.bridge_uses_wood(bridge.style, not plan.ferry.is_empty())
		for cell: Vector2i in bridge.cells:
			surfaces[cell] = ("wood" if bridge.horizontal else "wood_vertical") if wood else "dust"
	return surfaces


static func _draw_ground_impacts(host: Control, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	var origin: Vector2 = host._board_rect().position
	for mark: Dictionary in host._ground_impacts:
		var age: float = mark.age
		var fade := 1.0 - smoothstep(.06, mark.duration, age)
		var center: Vector2 = (origin + mark.world * cell).round()
		var radius: float = mark.radius * cell.x
		if mark.ash:
			var char_extent := Vector2(radius * 1.62, radius * .58)
			_draw_ground_patch(host, center, char_extent, Color("#26180f", fade * .69))
			if age > .08 and age < .74:
				var ember := smoothstep(.08,.22,age) * (1.0 - smoothstep(.36,.74,age))
				for i in 3:
					var drift := Vector2(float(i - 1) * radius * .31, -age * radius * .45)
					host.draw_rect(Rect2((center + drift).round(), Vector2(2,1)), Color("#e59b56", ember * (.53 + .12 * i)))
		var wet: bool = mark.surface in ["water", "wet"]
		var wood: bool = mark.surface in ["wood", "wood_vertical"]
		var duration := .46 if wet else .28
		var progress := clampf(age / duration, 0.0, 1.0)
		if progress >= 1.0:
			continue
		var pigment: Color = Color("#b6d2c1") if wet else (Color("#c2ab83") if wood else STEP_COLORS.get(host._step_surface, STEP_COLORS.dust))
		pigment.a = (1.0 - progress) * .81
		var axis := Vector2.DOWN if mark.surface == "wood_vertical" else Vector2.RIGHT
		var approach: Vector2 = mark.direction
		_draw_ground_patch(host, center, Vector2(radius * (1.0 + progress), radius * .42), Color(pigment, pigment.a * .58))
		for i in 4:
			var ray: Vector2 = DEBRIS_DIRECTIONS[i]
			var drift := (ray + approach * .50) * Vector2(1.0, .48)
			if wood:
				drift = axis * ray.x + axis.orthogonal() * ray.y * .22
			var loft := sin(PI * progress) * radius * (.62 if wet else .31)
			var tip := center + drift * radius * (.25 + progress * .85) - Vector2(0, loft)
			var tail := Vector2(0.11, -.19) if wet else -drift * .24
			_impact_stroke(host, tip + tail * radius, tip, 1.0, pigment)


static func _draw_step_dust(host: Control, cell: Vector2) -> void:
	var origin: Vector2 = host._board_rect().position
	for puff: Dictionary in host._step_dust:
		var t := float(puff.age) / float(puff.duration)
		var foot: Vector2 = origin + puff.world * cell
		var back: Vector2 = puff.direction
		var pigment := Color(puff.color, (1.0-t)*.72)
		for i in 2:
			var lift := 2.0 + t * (7.0 if puff.surface == "wet" else 4.0)
			var point := (foot + back * (3.0 + i * 3.0 + t * 9.0) - Vector2(0,lift)).round()
			var shape := Vector2(2,3) if puff.surface == "wet" else Vector2(3-i,2)
			host.draw_rect(Rect2(point,shape),pigment)


static func _draw_impact_particles(host: Control, canvas: CanvasItem, cell: Vector2, batch: ParticleBatch2D = null) -> void:
	for burst: Dictionary in host._impact_particles:
		var t := float(burst.age) / float(burst.duration)
		var origin: Vector2 = burst.world * cell
		var direction: Vector2 = burst.direction
		var n: int = burst.count
		var pixel := clampf(roundf(cell.x / 45.0),1.0,3.0)
		for i in n:
			var ray := Vector2.RIGHT.rotated(float(i)*TAU/n) if direction.is_zero_approx() else direction.rotated((float(i)/(n-1)-.5)*1.4)
			var point := (origin + ray * (2.0+t*cell.x*(.18 if n==3 else .32)) + Vector2.DOWN*t*t*3.0).round()
			var pigment := Color(burst.color,1.0-t)
			match burst.shape:
				"arc", "shard":
					canvas.draw_line(point,point-ray*pixel*3.0,pigment,pixel)
				"drop", "ring", "clock":
					canvas.draw_line(point, point + Vector2(2.0, -pixel - t * 2.0), pigment, pixel)
				"cloud", "wisp":
					canvas.draw_circle(point,pixel*(1.0+t),Color(pigment,pigment.a*.65))
				_:
					if batch != null:
						batch.push_quad(point + Vector2.ONE * (pixel * 0.5), Vector2.ONE * pixel, pigment)
					else:
						canvas.draw_rect(Rect2(point,Vector2.ONE*pixel),pigment)


static func _draw_death_bursts(host: Control, canvas: CanvasItem, cell: Vector2, batch: ParticleBatch2D = null) -> void:
	if not host._motion_enabled or host._death_bursts.is_empty():
		return
	var pixel  := maxf(2.0, roundf(cell.x / 24.0))
	for burst in host._death_bursts:
		var age  := float(burst.get("age", 0.0))
		var dur  := maxf(0.01, float(burst.get("duration", 0.36)))
		var t  := clampf(age / dur, 0.0, 1.0)
		var fade  := 1.0 - smoothstep(0.35, 1.0, t)
		if fade <= 0.01:
			continue
		var origin: Vector2 = (burst.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.28)
		var is_boss  := bool(burst.get("boss", false))
		var count: int = burst.count
		var seed_val  := int(burst.get("seed", 13))
		var ember  := Color("f5cc74", fade) if is_boss else (Color("c85c44", fade) if String(burst.get("team", "blue")) == "red" else Color("85a9bd", fade))
		for i in count:
			var angle  := (float(i) / float(count)) * TAU + float((seed_val + i * 31) % 19) * 0.06
			var speed  := (24.0 + float((seed_val + i * 17) % 14)) * (1.45 if is_boss else 0.95)
			var vx  := cos(angle) * speed
			var vy  := sin(angle) * speed * 0.72 - 18.0
			var p  := origin + Vector2(vx * t, vy * t + 36.0 * t * t)
			var col  := ember if i % 3 == 0 else (Color("2c221b", fade * 0.92) if i % 2 == 0 else Color("8b7964", fade * 0.85))
			var sz  := pixel * (1.3 if is_boss and i % 3 == 0 else 1.0)
			if batch != null:
				batch.push_quad(p.round() + Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz), col)
			else:
				canvas.draw_rect(Rect2(p.round(), Vector2(sz, sz)), col)


static func _draw_finisher_burst(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled:
		return
	for burst: Dictionary in host._finisher_rings:
		var t := clampf(float(burst.age) / maxf(0.01, float(burst.duration)), 0.0, 1.0)
		var center: Vector2 = burst.world * cell
		var extent := cell.x * (1.38 if burst.boss else .84)
		var color := Color("#e7b783") if burst.boss else Color("#bc9b73")
		_draw_area_impact(canvas, center, extent, "blunt", color, 1.0 - t, true, .21)


static func _draw_heals(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	var lanes := {}
	for heal: Dictionary in host.snapshot.get("heals", []):
		var duration := maxf(0.01, float(heal.duration))
		var t := clampf(1.0 - float(heal.life) / duration, 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.6, 1.0, t)
		var lane := int(lanes.get(heal.target_id, 0))
		lanes[heal.target_id] = lane + 1
		var foot: Vector2 = heal.position * cell
		var rise := t * cell.y * 0.45 if host._motion_enabled else 0.0
		var at := (foot + Vector2(4, -0.72 * cell.y - rise - lane * 14)).round()
		var ink := Color("96ffbc", alpha)
		var shadow := Color("103a32", alpha)
		var amount := str(roundi(float(heal.amount))) if float(heal.amount) >= 1.0 else "<1"
		for delta: Vector2 in [Vector2.DOWN, Vector2.ZERO]:
			var color := shadow if delta == Vector2.DOWN else ink
			canvas.draw_rect(Rect2(at + delta + Vector2(-3, -5), Vector2(8, 2)), color)
			canvas.draw_rect(Rect2(at + delta + Vector2(0, -8), Vector2(2, 8)), color)
			UI.Typography.draw_text(canvas, UI.Typography.ACTION, at + delta + Vector2(7, 0), amount, 12, color)


static func _draw_damage_popups(host: Control, canvas: CanvasItem, cell: Vector2) -> void:
	if not host._motion_enabled or host._popups.is_empty():
		return
	var board_origin  = host._board_rect().position
	var font  := UI.Typography.ACTION
	var bold_font  := UI.Typography.HEADING
	var items: Array[Dictionary] = []
	for p in host._popups:
		var age  := float(p.get("age", 0.0))
		if age < 0.0:
			continue
		var dur  := maxf(0.01, float(p.get("duration", 0.56)))
		var t  := clampf(age / dur, 0.0, 1.0)
		var alpha  := 1.0 - smoothstep(0.58, 1.0, t)
		if alpha <= 0.02:
			continue
		var target_id  := String(p.get("target_id", ""))
		var base_pos: Vector2
		if host._sprites.has(target_id):
			base_pos = (host._sprites[target_id] as AnimatedSprite2D).position - board_origin - Vector2(0.0, maxf(20.0, host._head_height(target_id) + 8.0))
		else:
			base_pos = (p.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.72)
		var lethal  := bool(p.get("lethal", false))
		var heavy  := bool(p.get("heavy", false)) or lethal
		var ally_hit  := bool(p.get("ally_hit", false))
		var rise  := (1.0 - pow(1.0 - t, 3.0)) * (36.0 if lethal else (30.0 if heavy else 22.0))
		var drift_x  := float(p.get("drift_x", 0.0)) * (0.55 + 0.45 * t)
		var drift_y  := float(p.get("drift_y", 0.0))
		var amt  := int(p.get("amount", 1))
		var text  := ("-%d" % amt) if ally_hit else str(amt)
		var punch  := roundi((4.5 if lethal else 3.5) * maxf(0.0, 1.0 - t / 0.16)) if heavy else 0
		var fsize  := (16 + punch) if lethal else ((14 + punch) if heavy else 11)
		var used_font  := bold_font if (heavy or lethal) else font
		var tw  := UI.Typography.text_width(used_font, text, fsize)
		var badge_w  := 16.0 if (lethal and not ally_hit) else 0.0
		var box_w  := tw + badge_w + 4.0
		var box_h  := float(fsize) + 4.0
		var at  := (base_pos + Vector2(drift_x - (tw + badge_w) * 0.5, -rise + drift_y)).round()
		var priority  := (300 if lethal else (200 if heavy else 100)) + roundi((1.0 - t) * 50.0)
		items.append({
			"at": at,
			"tw": tw,
			"box_w": box_w,
			"box_h": box_h,
			"text": text,
			"fsize": fsize,
			"font": used_font,
			"heavy": heavy,
			"lethal": lethal,
			"ally_hit": ally_hit,
			"material": String(p.get("material", "")),
			"t": t,
			"alpha": alpha,
			"priority": priority,
		})
	# 全局屏幕空间防重叠排布：按优先级（终结击杀 > 重击 > 普通）依次定锚，碰撞者向斜上方让位，彻底消除重叠堆字
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.priority) > int(b.priority))
	var placed: Array[Rect2] = []
	for item in items:
		var at: Vector2 = item.at
		var bw: float = item.box_w
		var bh: float = item.box_h
		var rect  := Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
		for _step in 6:
			var hit_other  := false
			for other in placed:
				if rect.intersects(other):
					hit_other = true
					# 优先向上方让出整行高度；若横向贴近中心则轻推半格错峰
					var nudge_x  := 0.0
					if absf(rect.get_center().x - other.get_center().x) < bw * 0.45:
						nudge_x = 12.0 if (rect.get_center().x >= other.get_center().x) else -12.0
					at = Vector2(at.x + nudge_x, minf(at.y, other.position.y - 3.0)).round()
					rect = Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
					break
			if not hit_other:
				break
		placed.append(rect)
		item["at"] = at

	# 低优先级先画、终结击杀与重击最后浮于最上层
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		var at: Vector2 = item.at
		var tw: float = item.tw
		var text: String = item.text
		var fsize: int = item.fsize
		var used_font: Font = item.font
		var heavy: bool = item.heavy
		var lethal: bool = item.lethal
		var ally_hit: bool = item.ally_hit
		var t: float = item.t
		var alpha: float = item.alpha
		var vis_a  := alpha if (heavy or lethal) else alpha * 0.88
		var fill: Color
		var elem_col: Color = host._vfx_depth.popup_element_color(String(item.get("material", "")))
		if ally_hit:
			fill = Color("ff9d82", vis_a) if heavy else Color("f3947a", vis_a)
		elif lethal:
			fill = Color("fff0a8", vis_a)
		elif elem_col.a > 0.0:
			fill = Color(elem_col.lightened(0.12) if heavy else elem_col, vis_a)
		elif heavy:
			fill = Color("ffe484", vis_a)
		else:
			fill = Color("fff7e3", vis_a)
		var shadow  := Color("201610", vis_a * 0.94)
		# 重击/击杀瞬时两侧 2x2 像素星芒
		if heavy and t < 0.26:
			var spark_a  := (1.0 - t / 0.26) * alpha
			var spread  := roundf(4.0 + t * 24.0)
			var spark_col  := Color("ffcb78", spark_a) if lethal else Color("fff2bd", spark_a)
			canvas.draw_rect(Rect2(at + Vector2(-spread, -float(fsize) * 0.62), Vector2(2, 2)), spark_col)
			canvas.draw_rect(Rect2(at + Vector2(tw + spread - 2.0, -float(fsize) * 0.36), Vector2(2, 2)), Color("f2a858", spark_a))
		UI.Typography.draw_text(canvas, used_font, at + Vector2(1, 0), text, fsize, shadow)
		UI.Typography.draw_text(canvas, used_font, at + Vector2(-1, 0), text, fsize, shadow)
		UI.Typography.draw_text(canvas, used_font, at + Vector2(0, 1), text, fsize, shadow)
		UI.Typography.draw_text(canvas, used_font, at + Vector2(0, -1), text, fsize, shadow)
		UI.Typography.draw_text(canvas, used_font, at, text, fsize, fill)
		# 对敌终结击杀：数字右侧落一枚克制朱砂像素小印「破」
		if lethal and not ally_hit:
			var bx  := roundf(at.x + tw + 3.0)
			var by  := roundf(at.y - 12.0)
			canvas.draw_rect(Rect2(bx, by + 1.0, 13.0, 13.0), Color("1f140d", vis_a * 0.45))
			canvas.draw_rect(Rect2(bx, by, 13.0, 13.0), Color("b83c2b", vis_a * 0.94))
			canvas.draw_rect(Rect2(bx + 1.0, by + 1.0, 11.0, 1.0), Color("f4d79e", vis_a * 0.45))
			UI.Typography.draw_text(canvas, bold_font, Vector2(bx + 2.0, by + 10.5), GameText.battle_ui("expedition_battle_vfx.draw_damage_popups"), 9, Color("fff5dc", vis_a))


static func _draw_vignette(host: Control, canvas: CanvasItem) -> void:
	var w  := host.size.x
	var h  := host.size.y
	if w < 100.0 or h < 100.0:
		return
	# 移除四周生硬黑框暗角，保持浮世绘战场边缘通透；仅保留首领/终结击破瞬时的柔金脉冲。
	if host._motion_enabled and host._finisher_flash > 0.0:
		var fa  := clampf(host._finisher_flash / 0.12, 0.0, 1.0) * 0.18
		canvas.draw_rect(Rect2(0.0, 0.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, h - 14.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))
		canvas.draw_rect(Rect2(w - 14.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))


static func _draw_arrivals(host: Control, cell: Vector2) -> void:
	if host._arrival_remaining <= 0.0:return
	var fade  = host._arrival_remaining / ARRIVAL_LIFE
	var age  = 1.0 - fade
	var board  = host._board_rect()
	for mark in host._arrival_marks:
		var foot  = board.position + mark * cell + host._shake_offset
		var scale  := cell.x / 48.0
		if host._arrival_surface == "wet":
			host.draw_set_transform_matrix(Transform2D.IDENTITY)
			_draw_ground_patch(host, foot, Vector2(18.0 + age * 18.0, 6.0 + age * 4.0) * scale,
				Color("#b9c7c0", fade * .68))
			for i in 3:
				var splash: Vector2 = foot + Vector2((i - 1.1) * (3.0 + age * 8.0), -age * (4.0 + i * 2.0)) * scale
				host.draw_rect(Rect2(splash.round(), Vector2(2, 2) * scale), Color("#d6e2db", fade * .70))
		else:
			host.draw_set_transform(foot, 0, Vector2.ONE * scale)
			var color  := Color("d9e2df") if host._arrival_surface == "snow" else Color("988772")
			for i in 4:
				var drift  := Vector2((i - 1.5) * (3.0 + 4.0 * age), -sin(age * PI) * (i % 2 + 1) * 2)
				host.draw_rect(Rect2(drift.round(), Vector2(3,2)), Color(color, fade * .82))
	host.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_wave_pause(host: Control, cell: Vector2) -> void:
	if not bool(host.snapshot.get("wave_pause", false)):
		return
	var board  = host._board_rect()
	var pulse  := (0.5 + 0.5 * sin(host._art_clock * 5.0)) if host._motion_enabled else 0.5
	var rim_w  := clampf(roundf(cell.x * 0.56), 14.0, 34.0)
	var rim_h  := clampf(roundf(cell.y * 0.16), 4.0, 9.0)
	var rise  := roundf(pulse * 4.0)
	for unit in host.snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		if String(unit.get("team", "")) != "red":
			continue
		var foot  = (board.position + host._unit_center(unit, cell)).round()
		host.draw_rect(Rect2(foot - Vector2(rim_w * 0.5, rim_h * 0.5), Vector2(rim_w, rim_h)), Color(0.45, 0.76, 0.54, 0.24 + 0.14 * pulse))
		var cross_at  = foot - Vector2(0.0, roundf(cell.y * 0.45) + rise)
		host.draw_rect(Rect2(cross_at + Vector2(-2, -1), Vector2(5, 2)), Color("9ee2aa", 0.85))
		host.draw_rect(Rect2(cross_at + Vector2(-1, -2), Vector2(2, 5)), Color("9ee2aa", 0.85))


static func draw_foreground(host: Control, canvas: CanvasItem) -> void:
	var plan: Dictionary = host._foreground_plan
	if plan.is_empty() or plan.ferry.is_empty():
		return
	var rect: Rect2 = host._board_rect()
	var cell: float = host._cell_size().x
	for bridge: Dictionary in plan.bridges:
		if not bridge.horizontal or bridge.style == "stone":
			continue
		var center: Vector2 = rect.position + bridge.at * cell
		var half_span := (float(bridge.span) * .5 + .13) * cell
		var cover := Rect2(center + Vector2(-half_span,.14*cell),Vector2(half_span*2.0,.23*cell))
		if not cover.intersects(Rect2(Vector2.ZERO,host.size)):
			continue
		var opacity := _foreground_opacity(host, cover, center.y + cell*.34)
		var tint: Color = host._combat_light.tint_near(bridge.at + Vector2(0.0, .25), .20)
		host.ArtRenderer.Layout.Ferry.near_rail(canvas, center, cell, int(bridge.span), opacity, tint)
	# Only a few low shore clusters can cross the action layer. Their roots remain attached to the bank.
	var drawn := 0
	for reed: Dictionary in plan.ferry.reeds:
		var foot: Vector2 = rect.position + (reed.at + Vector2(.10,.20)) * cell
		var cover := Rect2(foot - Vector2(.21,.27)*cell,Vector2(.42,.31)*cell)
		if not cover.intersects(Rect2(Vector2.ZERO,host.size)):
			continue
		var opacity := _foreground_opacity(host, cover, foot.y)
		var tint: Color = host._combat_light.tint_near((foot - rect.position) / cell, .10)
		host.ArtRenderer.Layout.Ferry.near_reeds(canvas, foot, cell, int(reed.seed), opacity, tint)
		drawn += 1
		if drawn >= 8:
			break


static func _foreground_opacity(host: Control, cover: Rect2, root_y: float) -> float:
	for id: String in host._sprites:
		var sprite: AnimatedSprite2D = host._sprites[id]
		var foot := sprite.position
		var height: float = host._head_height(id)
		var width: float = maxf(6.0,height*.52)
		var body := Rect2(foot - Vector2(width*.5,height),Vector2(width,height))
		if not cover.intersects(body):
			continue
		# A unit in front stays in front. Actors behind can lose their boots, but keep face and hands.
		var protected := Rect2(body.position-Vector2(8.0,9.0),Vector2(width+16.0,height*.77+9.0))
		if foot.y > root_y or cover.intersects(protected) or host._attack_hold.has(id) or host._flash.has(id):
			return .14
	return .86
