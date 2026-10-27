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
@export var stones: Texture2D:
	set(value):
		stones = value
		queue_redraw()
@export var shoots: Texture2D:
	set(value):
		shoots = value
		queue_redraw()
# Texture, normalized horizontal position, ground offset, maximum drawing size.
# These belong behind the entrances so furniture cannot cover a doorway.
@export var furnishings: Array = []:
	set(value):
		furnishings = value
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
	# A continuous foothill silhouette connects the valleys between the asset peaks.
	var skyline := PackedVector2Array([Vector2(0, ground)])
	for point in [[0.0, 0.45], [0.06, 0.38], [0.15, 0.43], [0.23, 0.32],
		[0.34, 0.41], [0.43, 0.30], [0.52, 0.38], [0.64, 0.28],
		[0.73, 0.36], [0.84, 0.32], [0.93, 0.40], [1.0, 0.34]]:
		skyline.append(Vector2(floorf(size.x * point[0]), floorf(size.y * point[1])))
	skyline.append(Vector2(size.x, ground))
	draw_colored_polygon(skyline, Color("b4cac7"))
	# Broad, overlapping slopes extend off both edges; their flat bases are buried.
	for ridge in [[-0.06, 0.73], [0.08, 0.81], [0.225, 0.66], [0.36, 0.78],
		[0.50, 0.70], [0.64, 0.80], [0.78, 0.68], [0.92, 0.76], [1.06, 0.71]]:
		_stamp(terrain[2], Vector2(size.x * ridge[0], ground + 15), room * Vector2(1.0, ridge[1]), ridge[0] > 0.5)
	# One snow peak, one waterfall and a distant settlement make readable landmarks.
	_stamp(distant[0], Vector2(size.x * 0.725, ground + 7), room * Vector2(1.2, 0.96))
	_stamp(distant[1], Vector2(size.x * 0.275, ground + 18), room * Vector2(0.95, 0.78))
	_stamp(landmarks[1], Vector2(size.x * 0.510, ground + 13), room * Vector2(0.85, 0.88))
	_stamp(distant[2], Vector2(size.x * 0.60, ground + 17), room * Vector2(0.9, 0.48))
	_stamp(landmarks[0], Vector2(size.x * 0.193, ground + 18), room * Vector2(0.8, 0.88))
	_stamp(landmarks[2], Vector2(size.x * 0.94, ground + 16), room * Vector2(0.72, 0.60))
	_stamp(terrain[1], Vector2(size.x * 0.317, ground + 18), room * Vector2(0.76, 0.83))
	_stamp(landmarks[3], Vector2(size.x * 0.934, ground + 17), room * Vector2(0.66, 0.64))

func _draw_grove(ground: float) -> void:
	if grove.size() < 2:
		return
	# Softer, smaller trees connect distant landmarks to the foreground buildings.
	var trees := [[0.027, 1, 0.68], [0.242, 0, 0.72], [0.28, 1, 0.60],
		[0.457, 1, 0.76], [0.558, 0, 0.59], [0.752, 2, 0.66], [0.806, 1, 0.88]]
	for item in trees:
		if item[1] >= grove.size():
			continue
		_stamp(grove[item[1]], Vector2(size.x * item[0], ground - 6), Vector2(size.y * 0.94, size.y * item[2]), item[0] > 0.5, Color(1, 1, 1, 0.76))

func _draw_watercourse(ground: float) -> void:
	# The mill wheel and bridge share a shallow stream behind the main footpath.
	var bank := PackedVector2Array()
	for point in [[0.493, -11], [0.511, -14], [0.532, -10], [0.55, -12],
		[0.565, -8], [0.558, -1], [0.535, 1], [0.515, -2], [0.498, -1]]:
		bank.append(Vector2(floorf(size.x * point[0]), ground + point[1]))
	draw_colored_polygon(bank, Color("81988e"))
	var water := PackedVector2Array()
	for point in [[0.497, -9], [0.513, -11], [0.532, -7], [0.55, -9],
		[0.56, -7], [0.554, -3], [0.535, -2], [0.516, -5], [0.501, -4]]:
		water.append(Vector2(floorf(size.x * point[0]), ground + point[1]))
	draw_colored_polygon(water, Color("a4c5bd"))
	for ripple in [[0.508, -8, 9], [0.535, -5, 12], [0.55, -6, 6]]:
		draw_rect(Rect2(floorf(size.x * ripple[0]), ground + ripple[1], ripple[2], 1), Color("c6d9cb"))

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
	_draw_watercourse(ground)
	_draw_grove(ground)
	# Different silhouettes and heights leave openings between the building groups.
	_stamp(tree, Vector2(size.x * 0.057, ground + 1), Vector2(size.y * 1.12, size.y * 0.96))
	_stamp(plum, Vector2(size.x * 0.752, ground - 5), Vector2(size.y * 0.65, size.y * 0.49), true)
	_stamp(bamboo, Vector2(size.x * 0.983, ground + 5), Vector2(size.y * 0.4, size.y * 0.66))
	_stamp(tree, Vector2(size.x * 0.798, ground - 4), Vector2(size.y * 0.73, size.y * 0.57), true)
	var scale_factor := size.y / 124.0
	for furnishing in furnishings:
		_stamp(furnishing[0], Vector2(size.x * furnishing[1], ground + furnishing[2] * scale_factor), furnishing[3] * scale_factor)

func _draw_foreground() -> void:
	var foot := ground_level()
	var scale_factor := minf(size.y / 146.0, 1.4)
	# Ground accents follow the garden, work yard and rest area, leaving doors clear.
	var clusters := [
		[0.018, rock, 30.0, 17.0], [0.034, grass, 24.0, 18.0],
		[0.104, flowers, 29.0, 15.0], [0.261, leaves, 34.0, 12.0],
		[0.297, grass, 20.0, 16.0], [0.455, leaves, 30.0, 11.0],
		[0.478, stones, 25.0, 13.0], [0.558, rock, 30.0, 18.0], [0.566, grass, 20.0, 16.0],
		[0.778, flowers, 29.0, 15.0], [0.797, rock, 25.0, 14.0],
		[0.951, grass, 24.0, 18.0], [0.974, shoots, 21.0, 22.0], [0.985, grass, 30.0, 22.0],
	]
	for i in clusters.size():
		var item: Array = clusters[i]
		_stamp(item[1], Vector2(size.x * item[0], foot + 1 + (i % 3)), Vector2(item[2], item[3]) * scale_factor, i % 4 == 0)
