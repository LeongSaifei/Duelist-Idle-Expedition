extends RefCounted
## Publication, interpolation and light selection for one battle view. Positions are in board cells.

const Held := preload("res://data/expedition/held_lights.json")
const MAX_LIGHTS := 6
const FLIGHT_BLEND := 0.045
# Reach in cells, flight intensity, impact intensity.
const PRESETS := {
	"fire": Vector3(1.65, 0.36, 0.72),
	"burst": Vector3(1.75, 0.0, 0.68),
	"electric": Vector3(1.4, 0.28, 0.62),
	"arcane": Vector3(1.25, 0.22, 0.48),
}

var tracks := {}
var shots: Array[Dictionary] = []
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
	bursts.clear()
	lights.clear()


func publish(host: Control, projectiles: Array) -> void:
	var live := {}
	for projectile: Dictionary in projectiles:
		var id: String = projectile.get("id", "")
		if id.is_empty():
			continue
		var target: Vector2 = projectile.position
		var track: Dictionary = tracks.get(id, {})
		if track.is_empty():
			var art: Dictionary = host._projectile_art.resolve(host, projectile)
			var action: StringName = host._projectile_art.attack(projectile.get("source_visual", ""), projectile.get("release_index", 1))
			var source: AnimatedSprite2D = host._sprites.get(projectile.get("source_id", ""))
			var socket := _socket(host, source, action, true)
			track = {"start": projectile.get("launch_position", target), "target":target,
				"age":0.0, "art":art, "socket":socket}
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
	for projectile: Dictionary in host.snapshot.get("projectiles", []):
		var track: Dictionary = tracks.get(projectile.get("id", ""), {})
		if track.is_empty():
			continue
		track.age = minf(FLIGHT_BLEND, float(track.age) + delta)
		var position: Vector2 = _position(track) if host._motion_enabled else track.target
		var art: Dictionary = track.art
		var pose: Dictionary = host.VfxCanvas.projectile_pose(host, projectile, position, art, cell, track.socket)
		pose.art = art
		pose.id = projectile.get("id", "")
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
		if action != &"idle" and not unit.has("windup_progress"):
			continue
		var socket := _socket(host, sprite, action)
		if socket == Vector2.ZERO:
			continue
		var visual: String = sprite.get_meta("visual", "")
		var shot_action: StringName = host._projectile_art.attack(visual, 1) if action == &"idle" else action
		var art: Dictionary = host._projectile_art.art_for_action(visual, shot_action)
		var emission := profile(art)
		var foot: Vector2 = (sprite.position - host._board_rect().position) / cell
		_add(foot + Vector2(socket.x, 0), -socket.y, emission.x * 0.78, art.get("color", Color.WHITE),
			emission.y * (0.32 if action == &"idle" else 0.78) * (1.0 if host._motion_enabled else 0.35), 0)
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


static func _socket(host: Control, sprite: AnimatedSprite2D, action: StringName, release := false) -> Vector2:
	if sprite == null:
		return Vector2.ZERO
	var visual: String = sprite.get_meta("visual", "")
	var entry: Array = Held.data.get(visual, {}).get(String(action), [])
	if entry.is_empty() or (not release and (sprite.frame < int(entry[0]) or sprite.frame > int(entry[1]))):
		return Vector2.ZERO
	var height: float = host.unit_height(sprite.get_meta("unit_id", "")) / host._cell_size().y
	var anchor := Vector2(float(entry[2]), float(entry[3]))
	if entry.size() == 6:
		var progress := 1.0 if release else clampf(
			(float(sprite.frame - int(entry[0])) + sprite.frame_progress) / maxf(1.0, float(entry[1]) - float(entry[0])), 0.0, 1.0)
		anchor = anchor.lerp(Vector2(float(entry[4]), float(entry[5])), progress)
	anchor.x *= -1.0 if sprite.flip_h else 1.0
	return anchor * height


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
