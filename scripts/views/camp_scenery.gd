@tool
extends Control
## The two passes share assets; only the foreground pass sits in front of entrances.
@export var foreground_only := false:
	set(value):
		foreground_only = value
		queue_redraw()
@export var distant: Array[Texture2D] = []:
	set(value):
		distant = value
		queue_redraw()
@export var terrain: Array[Texture2D] = []:
	set(value):
		terrain = value
		queue_redraw()
@export var landmarks: Array[Texture2D] = []:
	set(value):
		landmarks = value
		queue_redraw()
@export var grove: Array[Texture2D] = []:
	set(value):
		grove = value
		queue_redraw()
@export var tree: Texture2D:
	set(value):
		tree = value
		queue_redraw()
@export var plum: Texture2D:
	set(value):
		plum = value
		queue_redraw()
@export var bamboo: Texture2D:
	set(value):
		bamboo = value
		queue_redraw()
@export var lantern: Texture2D:
	set(value):
		lantern = value
		queue_redraw()
@export var grass: Texture2D:
	set(value):
		grass = value
		queue_redraw()
@export var flowers: Texture2D:
	set(value):
		flowers = value
		queue_redraw()
@export var rock: Texture2D:
	set(value):
		rock = value
		queue_redraw()
@export var leaves: Texture2D:
	set(value):
		leaves = value
		queue_redraw()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	resized.connect(queue_redraw)

func ground_level() -> float:
	return size.y - 19.0

func _stamp(texture: Texture2D, foot: Vector2, room: Vector2, flip := false, tint := Color.WHITE) -> void:
	if texture == null:
		return
	var source := texture.get_size()
	# The ground anchor leaves less vertical space than the entire strip height.
	var fit := minf(room.x / source.x, minf(room.y, maxf(1, foot.y)) / source.y)
	var factor := floorf(fit) if fit >= 1.0 else 1.0 / ceilf(1.0 / maxf(fit, 0.001))
	var extent := (source * factor).floor()
	var origin := Vector2(floorf(foot.x - extent.x / 2), floorf(foot.y - extent.y))
	if flip:
		origin.x += extent.x
		extent.x = -extent.x
	draw_texture_rect(texture, Rect2(origin, extent), false, tint)

func _draw_distant(ground: float) -> void:
	if distant.size() < 3 or terrain.size() < 3 or landmarks.size() < 4:
		return
	var room := Vector2(minf(size.x * 0.36, size.y * 3.6), size.y)
	# Quiet low ridges join the landmarks; their cut bases stay below the ground.
	for ridge in [[0.02, 0.48], [0.35, 0.56], [0.61, 0.44], [0.94, 0.53]]:
		_stamp(terrain[2], Vector2(size.x * ridge[0], ground + size.y * 0.22), room * Vector2(1.0, ridge[1]), ridge[0] > 0.5)
	# Snow peak is unique. Smaller landmarks sit at different depths in front of it.
	_stamp(distant[0], Vector2(size.x * 0.715, ground + 2), room * Vector2(1.2, 0.96))
	_stamp(terrain[0], Vector2(size.x * 0.035, ground + 13), room * Vector2(0.8, 0.66))
	_stamp(distant[1], Vector2(size.x * 0.30, ground + 18), room * Vector2(0.8, 0.72))
	_stamp(landmarks[1], Vector2(size.x * 0.466, ground + 16), room * Vector2(0.8, 0.98))
	_stamp(distant[2], Vector2(size.x * 0.215, ground + 16), room * Vector2(0.8, 0.48))
	_stamp(landmarks[2], Vector2(size.x * 0.83, ground + 10), room * Vector2(0.68, 0.60))
	if size.x >= 1000:
		_stamp(landmarks[0], Vector2(size.x * 0.115, ground + 17), room * Vector2(0.8, 0.80))
		_stamp(terrain[1], Vector2(size.x * 0.579, ground + 22), room * Vector2(0.8, 0.64))
		_stamp(landmarks[3], Vector2(size.x * 0.955, ground + 18), room * Vector2(0.8, 0.69))
	if size.x >= 1800:
		_stamp(distant[2], Vector2(size.x * 0.66, ground + 20), room * Vector2(0.65, 0.44), true)

func _draw_grove(ground: float) -> void:
	if grove.size() < 2:
		return
	# Softer, smaller trees connect distant landmarks to the foreground buildings.
	var trees := [[0.268, 1, 0.56], [0.499, 0, 0.67], [0.795, 1, 0.73]]
	if size.x >= 1100:
		trees.append_array([[0.235, 0, 0.44], [0.532, 1, 0.47], [0.765, 0, 0.48], [0.94, 1, 0.43]])
	for item in trees:
		_stamp(grove[item[1]], Vector2(size.x * item[0], ground - 5), Vector2(size.y * 0.8, size.y * item[2]), item[0] > 0.5, Color(1, 1, 1, 0.74))

func _draw() -> void:
	if size.x < 1 or size.y < 1:
		return
	if foreground_only:
		_draw_foreground()
		return
	var ground := ground_level()
	draw_rect(Rect2(Vector2.ZERO, size), Color("c7e0e1"))
	_draw_distant(ground)
	# A shallow ground plane supports both rows of buildings above the path.
	draw_rect(Rect2(0, ground - 12, size.x, 16), Color("a6b58d"))
	draw_rect(Rect2(0, ground + 4, size.x, size.y - ground - 4), Color("d0bd92"))
	draw_rect(Rect2(0, size.y - 3, size.x, 3), Color("998768"))
	_draw_grove(ground)
	# Different silhouettes and heights leave openings between the building groups.
	_stamp(tree, Vector2(size.x * 0.057, ground + 1), Vector2(size.y * 1.12, size.y * 0.96))
	_stamp(plum, Vector2(size.x * 0.516, ground + 2), Vector2(size.y * 0.94, size.y * 0.77), true)
	_stamp(bamboo, Vector2(size.x * 0.983, ground + 5), Vector2(size.y * 0.4, size.y * 0.66))
	if size.x > 1100:
		_stamp(tree, Vector2(size.x * 0.79, ground), Vector2(size.y * 0.73, size.y * 0.57), true)
	_stamp(lantern, Vector2(size.x * 0.294, ground + 6), Vector2(size.y * 0.18, size.y * 0.37))

func _draw_foreground() -> void:
	var foot := ground_level()
	var scale_factor := minf(size.y / 146.0, 1.4)
	# Gaps protect the four entrance signs; small clusters do not form an even border.
	var clusters := [
		[0.008, grass, 33.0, 24.0], [0.031, rock, 29.0, 17.0],
		[0.071, flowers, 38.0, 19.0], [0.238, grass, 26.0, 19.0],
		[0.272, leaves, 43.0, 14.0], [0.313, grass, 27.0, 22.0],
		[0.467, rock, 30.0, 18.0], [0.494, flowers, 37.0, 18.0],
		[0.533, grass, 32.0, 23.0], [0.559, leaves, 31.0, 12.0],
		[0.739, grass, 27.0, 20.0], [0.779, rock, 35.0, 21.0],
		[0.804, flowers, 30.0, 15.0], [0.946, leaves, 36.0, 13.0],
		[0.972, grass, 35.0, 26.0], [0.998, rock, 44.0, 24.0],
	]
	for i in clusters.size():
		var item: Array = clusters[i]
		_stamp(item[1], Vector2(size.x * item[0], foot + 1 + (i % 3)), Vector2(item[2], item[3]) * scale_factor, i % 4 == 0)
