extends RefCounted
## Publication, interpolation and light selection for one battle view. Positions are in board cells.

const Held := preload("res://data/expedition/held_lights.json")
const MAX_LIGHTS := 6
const FLIGHT_BLEND := 0.045
const MOVE_ACTIONS := [&"run", &"walk", &"runfast", &"run_fast", &"move", &"float", &"hover", &"fly", &"crawl", &"slither"]
# Reach in cells, flight intensity, impact intensity.
const PRESETS := {
	"fire": Vector3(1.65, 0.36, 0.72),
	"burst": Vector3(1.75, 0.0, 0.68),
	"electric": Vector3(1.4, 0.28, 0.62),
	"arcane": Vector3(1.25, 0.22, 0.48),
}

var tracks := {}
var shots: Array[Dictionary] = []
var launch_flashes: Array[Dictionary] = []
var bursts: Dictionary = {}
var lights: Array[Dictionary] = []
var positions := PackedVector4Array()
var colors := PackedVector4Array()


func _init() -> void:
	positions.resize(MAX_LIGHTS + 1)
	colors.resize(MAX_LIGHTS)


func clear() -> void:
	tracks.clear()
	shots.clear()
	launch_flashes.clear()
	bursts.clear()
	lights.clear()


func publish(host: Control, projectiles: Array) -> void:
	var live := {}
	var cell: Vector2 = host._cell_size()
	for projectile: Dictionary in projectiles:
		var id: String = projectile.get("id", "")
		if id.is_empty():
			continue
		var target: Vector2 = projectile.position
		var release_idx := int(projectile.get("release_index", 0))
		var track: Dictionary = tracks.get(id, {})
		if track.is_empty() or int(track.get("release_index", -1)) != release_idx:
			var art: Dictionary = host._projectile_art.resolve(host, projectile)
			var action: StringName = host._projectile_art.attack(projectile.get("source_visual", ""), projectile.get("release_index", 1))
			var source: AnimatedSprite2D = host._sprites.get(projectile.get("source_id", ""))
			var socket := _socket(host, source, action, true, art)
			var launch_raw: Vector2 = projectile.get("launch_position", target)
			var launch_pos: Vector2 = host._grounded_position(launch_raw, launch_raw)
			if source != null:
				var sprite_board: Vector2 = (source.position - host._board_rect().position) / cell
				if sprite_board.distance_squared_to(launch_pos) <= 0.65:
					launch_pos = sprite_board
			track = {"start": launch_pos, "target": target, "release_index": release_idx,
				"age": 0.0, "flight_age": 0.0, "art": art, "socket": socket, "history": []}
			if not art.is_empty():
				var dest: Vector2 = projectile.get("destination", target)
				var aim := (dest - launch_pos) * cell
				if aim.is_zero_approx():
					aim = Vector2.LEFT if (source != null and source.flip_h) else Vector2.RIGHT
				var muzzle_world := launch_pos + Vector2(socket.x, socket.y)
				if socket == Vector2.ZERO:
					var fallback_h := maxf(cell.y * 0.32, host._head_height(projectile.get("source_id", "")) - host.unit_height(projectile.get("source_id", "")) * 0.38)
					muzzle_world = launch_pos + Vector2(signf(aim.x) * 0.28, -fallback_h / maxf(1.0, cell.y))
				launch_flashes.append({
					"world": muzzle_world,
					"direction": aim.normalized(),
					"art": art,
					"age": 0.0,
					"duration": 0.22,
				})
				if launch_flashes.size() > 24:
					launch_flashes.remove_at(0)
		elif track.target != target:
			track.start = _position(track)
			track.target = target
			track.age = 0.0
		live[id] = track
	tracks = live


func impact(key: Variant, hit: Dictionary, art: Dictionary, contact: Vector2, lift: float) -> void:
	var preset := profile(art)
	if preset.z <= 0.0 or bursts.has(key):
		return
	var heavy: bool = hit.get("heavy", false)
	var area := float(hit.get("aoe_radius", 0.0))
	bursts[key] = {"point":contact,"height":lift,"age":0.0,"color":art.color,
		"reach":maxf(preset.x, area + 0.55) * (1.12 if heavy else 1.0),
		"power":preset.z * (1.0 if heavy else 0.78),"duration":0.50 if heavy or area > 0.0 else 0.33}


func melee_impact(key: Variant, hit: Dictionary, effect: String, pigment: Color, contact: Vector2, lift: float) -> void:
	if bursts.has(key):
		return
	var heavy := bool(hit.get("heavy", false))
	var preset := Vector3.ZERO
	var color := pigment
	var duration := 0.24
	if effect == "ember":
		preset = PRESETS["fire"]
		color = Color("#f59b4d").lerp(pigment, 0.35)
		duration = 0.36 if heavy else 0.26
	elif effect == "spectral":
		preset = PRESETS["arcane"]
		color = Color("#9bb7e8").lerp(pigment, 0.40)
		duration = 0.32 if heavy else 0.24
	elif heavy:
		preset = Vector3(1.18, 0.0, 0.44)
		color = Color("#f3d299").lerp(pigment, 0.45)
		duration = 0.24
	if preset.z <= 0.0:
		return
	bursts[key] = {"point": contact, "height": lift, "age": 0.0, "color": color,
		"reach": preset.x * (1.08 if heavy else 0.88),
		"power": preset.z * (0.95 if heavy else 0.62), "duration": duration}


func update(host: Control, delta: float) -> void:
	shots.clear()
	lights.clear()
	var cell: Vector2 = host._cell_size()
	for key in bursts.keys():
		var burst: Dictionary = bursts[key]
		burst.age = float(burst.age) + delta
		if burst.age >= burst.duration:
			bursts.erase(key)
			continue
		var age: float = burst.age
		var envelope := 1.0 - smoothstep(0.035, float(burst.duration), age)
		var spread := lerpf(0.52, 1.0, smoothstep(0.0, 0.20, age))
		if not host._motion_enabled:
			envelope = 0.26
			spread = 0.75
		_add(burst.point, burst.height, burst.reach * spread, burst.color, burst.power * envelope, 2)
	for i in range(launch_flashes.size() - 1, -1, -1):
		var flash: Dictionary = launch_flashes[i]
		flash.age = float(flash.age) + delta
		if flash.age >= float(flash.duration):
			launch_flashes.remove_at(i)
	for projectile: Dictionary in host.snapshot.get("projectiles", []):
		var track: Dictionary = tracks.get(projectile.get("id", ""), {})
		if track.is_empty():
			continue
		track.age = minf(FLIGHT_BLEND, float(track.age) + delta)
		track.flight_age = float(track.get("flight_age", 0.0)) + delta
		var position: Vector2 = _position(track) if host._motion_enabled else track.target
		var art: Dictionary = track.art
		var pose: Dictionary = host.VfxCanvas.projectile_pose(host, projectile, position, art, cell, track.socket)
		pose.art = art
		pose.id = projectile.get("id", "")
		pose.flight_age = track.flight_age
		pose["ground_world"] = position
		var hist: Array = track.get("history", [])
		var head_world := Vector2(pose.head.x / maxf(1.0, cell.x), pose.head.y / maxf(1.0, cell.y))
		if hist.is_empty() or (hist.back() as Vector2).distance_squared_to(head_world) >= 0.0036:
			hist.append(head_world)
			while hist.size() > 6:
				hist.remove_at(0)
			track["history"] = hist
		pose["history"] = hist
		shots.append(pose)
		var emission := profile(art)
		_add(Vector2(pose.head.x / cell.x, position.y), pose.height, emission.x, art.get("color", Color.WHITE),
			emission.y * (1.0 if host._motion_enabled else 0.35), 1)
	for unit: Dictionary in host.snapshot.get("units", []):
		var id: String = unit.get("id", "")
		var sprite: AnimatedSprite2D = host._sprites.get(id)
		if sprite == null or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		var action := sprite.animation
		var moving := action in MOVE_ACTIONS
		var windup := unit.has("windup_progress")
		if action != &"idle" and not windup and not moving:
			continue
		var socket_action: StringName = &"idle" if (moving and not Held.data.get(sprite.get_meta("visual", ""), {}).has(String(action))) else action
		var socket := _socket(host, sprite, socket_action, moving and socket_action == &"idle")
		if socket == Vector2.ZERO:
			continue
		var visual: String = sprite.get_meta("visual", "")
		var shot_action: StringName = host._projectile_art.attack(visual, 1) if (action == &"idle" or moving) else action
		var art: Dictionary = host._projectile_art.art_for_action(visual, shot_action)
		var emission := profile(art)
		var light_color: Color = art.get("color", Color.WHITE)
		if emission == Vector3.ZERO:
			var melee_rec: Dictionary = host.VfxCanvas.melee_art(visual, shot_action)
			if not melee_rec.is_empty():
				var eff := String(melee_rec.get("effect", ""))
				if eff == "ember" or visual in ["Monsters/Inferno/PitLord", "Monsters/Inferno/BrimstoneDemon"]:
					emission = PRESETS["fire"]
				elif eff in ["spectral", "glint", "bash", "sweep", "chop"]:
					emission = PRESETS["arcane"]
				light_color = Color(melee_rec.get("pigment", "#edba83"))
		var foot: Vector2 = (sprite.position - host._board_rect().position) / cell
		var pose_gain := 0.78 if windup else (0.38 if moving else 0.32)
		_add(foot + Vector2(socket.x, 0), -socket.y, emission.x * 0.78, light_color,
			emission.y * pose_gain * (1.0 if host._motion_enabled else 0.35), 0)
	lights.sort_custom(_stronger)
	if lights.size() > MAX_LIGHTS:
		lights.resize(MAX_LIGHTS)
	var minimum := Vector2.INF
	var maximum := -Vector2.INF
	for i in lights.size():
		var light: Dictionary = lights[i]
		var point: Vector2 = light.point
		var reach: float = light.reach
		var spread := Vector2.ONE * reach
		minimum = minimum.min(point - spread)
		maximum = maximum.max(point + spread)
		positions[i] = Vector4(point.x, point.y, light.height, 1.0 / (reach * reach))
		colors[i] = Vector4(light.color.r * light.power, light.color.g * light.power, light.color.b * light.power, 0.0)
	if not lights.is_empty():
		positions[MAX_LIGHTS] = Vector4(minimum.x, minimum.y, maximum.x, maximum.y)


static func profile(art: Dictionary) -> Vector3:
	return PRESETS.get(art.get("emission", ""), Vector3.ZERO)


static func _position(track: Dictionary) -> Vector2:
	return Vector2(track.start).lerp(track.target, float(track.age) / FLIGHT_BLEND)


static func _socket(host: Control, sprite: AnimatedSprite2D, action: StringName, release := false, art := {}) -> Vector2:
	if sprite == null:
		return Vector2.ZERO
	var visual: String = sprite.get_meta("visual", "")
	var height: float = host.unit_height(sprite.get_meta("unit_id", "")) / host._cell_size().y
	var entry: Array = Held.data.get(visual, {}).get(String(action), [])
	if not entry.is_empty():
		if not release and (sprite.frame < int(entry[0]) or sprite.frame > int(entry[1])):
			return Vector2.ZERO
		var anchor := Vector2(float(entry[2]), float(entry[3]))
		if entry.size() == 6:
			var progress := 1.0 if release else clampf(
				(float(sprite.frame - int(entry[0])) + sprite.frame_progress) / maxf(1.0, float(entry[1]) - float(entry[0])), 0.0, 1.0)
			anchor = anchor.lerp(Vector2(float(entry[4]), float(entry[5])), progress)
		anchor.x *= -1.0 if sprite.flip_h else 1.0
		return anchor * height
	if release:
		var muzzle: Array = art.get("muzzle", [])
		if muzzle.size() == 2:
			var anchor := Vector2(float(muzzle[0]), float(muzzle[1]))
			anchor.x *= -1.0 if sprite.flip_h else 1.0
			return anchor * height
	return Vector2.ZERO


func _add(point: Vector2, height: float, reach: float, color: Color, power: float, priority: int) -> void:
	if power > 0.004:
		lights.append({"point":point,"height":height,"reach":reach,
			"color":color,"power":power,"priority":priority})


static func _stronger(a: Dictionary, b: Dictionary) -> bool:
	return a.power > b.power if a.priority == b.priority else a.priority > b.priority


func tint_near(point: Vector2, altitude: float) -> Color:
	var tint := Color.BLACK
	for light in lights:
		var strength := _weight(light, point, altitude)
		tint.r += light.color.r * strength
		tint.g += light.color.g * strength
		tint.b += light.color.b * strength
	return Color(minf(0.40, tint.r), minf(0.40, tint.g), minf(0.40, tint.b))


func apply_actor(host: Control, sprite: AnimatedSprite2D, id: String, cell: Vector2, origin: Vector2) -> void:
	var point := (sprite.position - origin) / cell
	var altitude: float = host.unit_height(id) * 0.60 / cell.y
	var strongest := Vector2.ZERO
	var first: Dictionary = {}
	var second: Dictionary = {}
	for light in lights:
		var weight := _weight(light, point, altitude)
		if weight > strongest.x:
			second = first
			strongest.y = strongest.x
			first = light
			strongest.x = weight
		elif weight > strongest.y:
			second = light
			strongest.y = weight
	if strongest == Vector2.ZERO and not sprite.has_meta("combat_light"):
		return
	sprite.set_meta("combat_light", strongest.length_squared() > 0.0)
	if strongest == Vector2.ZERO:
		sprite.remove_meta("combat_light")
	var front := _actor_sample(first, strongest.x, point, altitude)
	var back := _actor_sample(second, strongest.y, point, altitude)
	var material: ShaderMaterial = sprite.material
	material.set_shader_parameter("combat_color_0", front.color)
	material.set_shader_parameter("combat_color_1", back.color)
	material.set_shader_parameter("combat_directions", Vector4(front.direction.x, front.direction.y, back.direction.x, back.direction.y))


static func _weight(light: Dictionary, point: Vector2, altitude: float) -> float:
	var offset: Vector2 = light.point - point
	var z := (float(light.height) - altitude) * 0.65
	var dist_sq := offset.length_squared() + z * z
	var reach: float = light.reach
	if dist_sq >= reach * reach:
		return 0.0
	var fade := 1.0 - dist_sq / (reach * reach)
	return fade * fade * float(light.power)


static func _actor_sample(light: Dictionary, strength: float, point: Vector2, altitude: float) -> Dictionary:
	if light.is_empty():
		return {"color":Vector3.ZERO, "direction":Vector2.ZERO}
	var hue: Color = light.color
	var offset: Vector2 = light.point - point
	return {"color":Vector3(hue.r, hue.g, hue.b) * strength,
		"direction":Vector2(offset.x, offset.y - float(light.height) + altitude).normalized()}


func shadow_shift(point: Vector2) -> Vector2:
	var displacement := Vector2.ZERO
	var best := 0.0
	for light in lights:
		var weight := _weight(light, point, 0.0)
		if weight > best:
			best = weight
			displacement = (point - Vector2(light.point)).normalized() * minf(0.20, weight * .43)
	return displacement
