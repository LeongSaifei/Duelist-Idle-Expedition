extends RefCounted
## Pure physical-pixel layout. Logical UI units stay independent of monitor DPI.
const DOCK_HEIGHT := 184
const MANAGEMENT_SIZE := Vector2i(1120, 556)
const MAP_SIZE := Vector2i(1120, 700)
const DIALOG_SIZE := Vector2i(560, 440)
const FLOATING_SIZE := Vector2i(360, 208)
const CONCEALED_SIZE := Vector2i(40, 40)
const MIN_MANAGEMENT := Vector2i(760, 300)

static func plan(usable: Rect2i, requested_scale: float, reserve_dock := true, dock_fraction := 1.0) -> Dictionary:
	# Compact layouts and scrolling absorb small screens before reducing text scale.
	var scale := minf(clampf(requested_scale, 0.75, 3.0), minf(float(usable.size.x) / 784.0, float(usable.size.y) / 512.0))
	scale = maxf(scale, 0.1)
	var margin := maxi(1, roundi(12.0 * scale))
	var compact := usable.size.y / scale < 850.0 or usable.size.x / scale < 1100.0
	var dock_height := 152 if compact else DOCK_HEIGHT
	var fraction := clampf(dock_fraction, 0.5, 1.0)
	# Build one full-width composition for this monitor, then scale both axes.
	var dock_canvas := Vector2i(roundi(usable.size.x / scale), dock_height)
	var dock_size := Vector2i(roundi(usable.size.x * fraction), roundi(dock_height * scale * fraction))
	var dock := Rect2i(Vector2i(usable.position.x + (usable.size.x - dock_size.x) / 2, usable.end.y - dock_size.y), dock_size)
	var bounds := usable.grow(-margin)
	if reserve_dock:
		bounds.size.y = dock.position.y - margin - bounds.position.y
	var management_size := Vector2i(mini(roundi(MANAGEMENT_SIZE.x * scale), bounds.size.x), mini(roundi(MANAGEMENT_SIZE.y * scale), bounds.size.y))
	var map_size := Vector2i(mini(roundi(MAP_SIZE.x * scale), bounds.size.x), mini(roundi(MAP_SIZE.y * scale), bounds.size.y))
	var dialog_size := Vector2i(mini(roundi(DIALOG_SIZE.x * scale), usable.size.x - margin * 2), mini(roundi(DIALOG_SIZE.y * scale), usable.size.y - margin * 2))
	var floating_size := Vector2i(roundi(FLOATING_SIZE.x * scale), roundi(FLOATING_SIZE.y * scale))
	return {
		"scale": scale,
		"dock": dock,
		"dock_canvas": dock_canvas,
		"dock_scale": scale * fraction,
		"management": Rect2i(bounds.position + (bounds.size - management_size) / 2, management_size),
		"map": Rect2i(bounds.position + (bounds.size - map_size) / 2, map_size),
		"management_bounds": bounds,
		"dialog": Rect2i(usable.position + (usable.size - dialog_size) / 2, dialog_size),
		"floating": Rect2i(usable.end - floating_size - Vector2i(margin, margin), floating_size),
		"concealed": Rect2i(dock.position + Vector2i(0, dock.size.y - roundi(CONCEALED_SIZE.y * scale)), Vector2i(CONCEALED_SIZE * scale)),
	}

static func clamp_position(origin: Vector2i, window_size: Vector2i, usable: Rect2i) -> Vector2i:
	return Vector2i(clampi(origin.x, usable.position.x, maxi(usable.position.x, usable.end.x - window_size.x)), clampi(origin.y, usable.position.y, maxi(usable.position.y, usable.end.y - window_size.y)))
