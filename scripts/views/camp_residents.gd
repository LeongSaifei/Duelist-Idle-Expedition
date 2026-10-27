@tool
extends Control
## Presentation only: owned members rest and patrol in front of camp buildings.
const Library = preload("res://scripts/views/character_library.gd")
@export var stations := PackedFloat32Array([0.22, 0.46, 0.62, 0.84, 0.09, 0.73])
@export var max_actor_size := Vector2(52, 42)
@export var patrol_radius := 24.0
var residents := {}
var library: Library
var motion_enabled := true
var ground_y := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visibility_changed.connect(_sync_playback)
	get_window().visibility_changed.connect(_sync_playback)
	resized.connect(arrange)
	_sync_playback()

func present(snapshot: Dictionary, source: Library) -> void:
	library = source
	var visible_ids: Array[String] = []
	for hero in snapshot.get("catalog", []):
		var id := str(hero.id)
		var appearance := str(hero.get("visual_id", ""))
		if not snapshot.get("members", {}).get(id, {}).get("owned", false):
			continue
		if not appearance.begins_with("Humans/") or not library.entries.has(appearance):
			continue
		var frames := library.frames(appearance)
		if frames == null or not frames.has_animation(&"idle") or visible_ids.size() >= stations.size():
			continue
		visible_ids.append(id)
		if residents.has(id) and residents[id].visual_id != appearance:
			_remove(id)
		if residents.has(id):
			if residents[id].slot != visible_ids.size() - 1:
				residents[id].slot = visible_ids.size() - 1
				_place(residents[id], true)
			continue # Resource counters refresh often; keep the actor's phase and position.
		var sprite := AnimatedSprite2D.new()
		sprite.name = id.to_pascal_case()
		sprite.centered = false
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.sprite_frames = frames
		add_child(sprite)
		var walk: StringName = &"walk" if frames.has_animation(&"walk") else &"run"
		if not frames.has_animation(walk):
			walk = &""
		var bounds := library.bounds(appearance, &"idle")
		if walk != &"":
			bounds = bounds.merge(library.bounds(appearance, walk))
		var index := visible_ids.size() - 1
		residents[id] = {"sprite": sprite, "visual_id": appearance, "walk": walk,
			"bounds": bounds, "slot": index, "x": 0.0, "target": 0.0,
			"direction": -1.0 if index % 2 else 1.0, "moving": false,
			"rest": 3.0 + index * 1.7, "speed": 28.0 if walk == &"walk" else 40.0}
		sprite.play(&"idle")
		_place(residents[id], true)
	for id in residents.keys():
		if id not in visible_ids:
			_remove(id)
	_sync_playback()
	queue_redraw()

func _remove(id: String) -> void:
	residents[id].sprite.free()
	residents.erase(id)

func set_ground(value: float) -> void:
	ground_y = value
	arrange()

func arrange() -> void:
	for resident in residents.values():
		_place(resident, true)
	queue_redraw()

func _range(resident: Dictionary) -> Vector2:
	var margin := max_actor_size.x / 2.0 + 2.0
	var centre := clampf(size.x * stations[resident.slot], margin, maxf(margin, size.x - margin))
	return Vector2(maxf(margin, centre - patrol_radius), minf(maxf(margin, size.x - margin), centre + patrol_radius))

func _place(resident: Dictionary, reset: bool) -> void:
	var sprite: AnimatedSprite2D = resident.sprite
	var bounds: Rect2 = resident.bounds
	var density := library.pixel_density(resident.visual_id)
	var reference := (bounds.size / density).max(Vector2.ONE)
	var fit := minf(max_actor_size.x / reference.x, max_actor_size.y / reference.y)
	var factor := floorf(fit) if fit >= 1 else 1.0 / ceilf(1.0 / maxf(fit, 0.001))
	sprite.scale = Vector2(resident.direction, 1.0) * factor / density
	sprite.offset = -Vector2(floorf(bounds.get_center().x), bounds.end.y)
	var limits := _range(resident)
	if reset:
		resident.x = (limits.x + limits.y) / 2.0
		resident.target = limits.y if resident.direction > 0 else limits.x
	sprite.position = Vector2(roundf(resident.x), roundf(ground_y))

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_playback()

func _sync_playback() -> void:
	var active := not Engine.is_editor_hint() and motion_enabled and is_visible_in_tree() and get_window().visible
	set_process(active and not residents.is_empty())
	for resident in residents.values():
		var sprite: AnimatedSprite2D = resident.sprite
		if active:
			sprite.play(resident.walk if resident.moving else &"idle")
		else:
			sprite.pause()

func _process(delta: float) -> void:
	for resident in residents.values():
		var sprite: AnimatedSprite2D = resident.sprite
		if resident.moving:
			resident.x = move_toward(resident.x, resident.target, resident.speed * delta)
			sprite.position.x = roundf(resident.x)
			if is_equal_approx(resident.x, resident.target):
				resident.moving = false
				resident.rest = 4.0 + resident.slot * 1.3
				sprite.play(&"idle")
			queue_redraw()
		else:
			resident.rest -= delta
			if resident.rest <= 0 and resident.walk != &"":
				var limits := _range(resident)
				resident.target = limits.y if resident.direction > 0 else limits.x
				if is_equal_approx(resident.x, resident.target):
					resident.direction *= -1
					resident.target = limits.y if resident.direction > 0 else limits.x
				resident.moving = true
				sprite.scale.x = absf(sprite.scale.x) * resident.direction
				sprite.play(resident.walk)

func _draw() -> void:
	for resident in residents.values():
		var foot: Vector2 = resident.sprite.position
		draw_rect(Rect2(foot + Vector2(-9, -1), Vector2(18, 2)), Color("4e5a402b"))
		draw_rect(Rect2(foot + Vector2(-6, -2), Vector2(12, 3)), Color("4e5a402b"))
