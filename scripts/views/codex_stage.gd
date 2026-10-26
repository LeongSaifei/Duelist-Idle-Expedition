extends PanelContainer
## Code-native paper and faded scenery; shared by every almanac entry.
const SHRINE := preload("res://assets/animations/backgrounds/textures/far/shrine_island.tres")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var area := size
	if area.x < 1 or area.y < 1:
		return
	# Sparse fixed fibers avoid animated noise or a full-screen bitmap.
	for index in range(90):
		var point := Vector2(fmod(index * 79.0 + 13, area.x), fmod(index * 47.0 + 7, area.y))
		draw_line(point, point + Vector2(2 + index % 5, 0), Color(0.4, 0.33, 0.22, 0.07))
	var radius := minf(area.x, area.y) * 0.22
	draw_circle(Vector2(area.x * 0.68, area.y * 0.31), radius, Color(0.62, 0.24, 0.18, 0.13))
	var width := area.x * 0.88
	var height := width / 2.025
	draw_texture_rect(SHRINE, Rect2(Vector2(area.x * 0.06, area.y * 0.64 - height * 0.5), Vector2(width, height)), false, Color(0.43, 0.42, 0.32, 0.18))
	for index in range(4):
		var y := area.y * 0.79 + index * 5
		draw_line(Vector2(area.x * 0.18 + index * 7, y), Vector2(area.x * 0.82 - index * 6, y), Color(0.47, 0.39, 0.25, 0.1))
	for point in [Vector2(5, 5), Vector2(area.x - 5, 5), Vector2(5, area.y - 5), area - Vector2(5, 5)]:
		draw_circle(point, 1.0, Color("a58a63"))
