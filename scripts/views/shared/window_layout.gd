extends RefCounted
## Pure physical-pixel layout. Logical UI units stay independent of monitor DPI.
const DOCK_CANVAS := Vector2i(1280, 160)
const MANAGEMENT_SIZE := Vector2i(1120, 700)
const MANAGEMENT_SHADOW := Vector4i(16, 10, 16, 22) # left, top, right, bottom transparent shadow gutter
const MAP_SIZE := Vector2i(1120, 700)
const DIALOG_SIZE := Vector2i(560, 440)
const FLOATING_SIZE := Vector2i(360, 176)
const FLOATING_SHADOW := Vector4i(14, 10, 14, 18) # left, top, right, bottom transparent shadow gutter
const SHOWCASE_SIZE := Vector2i(388, 316)
const SHOWCASE_SHADOW := Vector4i(24, 16, 24, 28) # left, top, right, bottom transparent shadow gutter
const CONCEALED_SIZE := Vector2i(40, 40)

static func management_canvas_size() -> Vector2i:
	return MANAGEMENT_SIZE + Vector2i(MANAGEMENT_SHADOW.x + MANAGEMENT_SHADOW.z, MANAGEMENT_SHADOW.y + MANAGEMENT_SHADOW.w)

static func floating_canvas_size() -> Vector2i:
	return FLOATING_SIZE + Vector2i(FLOATING_SHADOW.x + FLOATING_SHADOW.z, FLOATING_SHADOW.y + FLOATING_SHADOW.w)

static func showcase_canvas_size() -> Vector2i:
	return SHOWCASE_SIZE + Vector2i(SHOWCASE_SHADOW.x + SHOWCASE_SHADOW.z, SHOWCASE_SHADOW.y + SHOWCASE_SHADOW.w)

static func plan(usable: Rect2i, requested_scale: float, reserve_dock := true, dock_fraction := 1.0) -> Dictionary:
	var scale := maxf(clampf(requested_scale, 0.75, 3.0), 0.1)
	var margin := maxi(1, roundi(12.0 * scale))
	var fraction := clampf(dock_fraction, 0.5, 1.0)
	# One authored 8:1 canvas on every monitor; width controls uniform scaling.
	var dock_canvas := DOCK_CANVAS
	var dock_scale := float(usable.size.x) / DOCK_CANVAS.x * fraction
	var dock_size := Vector2i(roundi(DOCK_CANVAS.x * dock_scale), roundi(DOCK_CANVAS.y * dock_scale))
	var dock := Rect2i(Vector2i(usable.position.x + (usable.size.x - dock_size.x) / 2, usable.end.y - dock_size.y), dock_size)
	var bounds := usable.grow(-margin)
	if reserve_dock:
		bounds.size.y = dock.position.y - margin - bounds.position.y
	# One single authored 1120x700 inner management canvas + transparent outer shadow gutter; uniform scaling absorbs smaller monitors.
	var management_canvas := management_canvas_size()
	var management_scale := maxf(0.1, minf(scale, minf(float(bounds.size.x) / management_canvas.x, float(bounds.size.y) / management_canvas.y)))
	var management_size := Vector2i(roundi(management_canvas.x * management_scale), roundi(management_canvas.y * management_scale))
	var map_size := management_size
	var dialog_size := Vector2i(mini(roundi(DIALOG_SIZE.x * scale), usable.size.x - margin * 2), mini(roundi(DIALOG_SIZE.y * scale), usable.size.y - margin * 2))
	var floating_canvas := floating_canvas_size()
	var floating_size := Vector2i(mini(roundi(floating_canvas.x * scale), usable.size.x - margin * 2), mini(roundi(floating_canvas.y * scale), usable.size.y - margin * 2))
	var showcase_canvas := showcase_canvas_size()
	var showcase_scale := maxf(0.1, minf(scale, minf(float(bounds.size.x) / showcase_canvas.x, float(bounds.size.y) / showcase_canvas.y)))
	var showcase_size := Vector2i(roundi(showcase_canvas.x * showcase_scale), roundi(showcase_canvas.y * showcase_scale))
	var showcase_origin := Vector2i(
		usable.position.x + (usable.size.x - showcase_size.x) / 2,
		maxi(usable.position.y + margin, usable.position.y + (usable.size.y - showcase_size.y) / 2 - roundi(usable.size.y * 0.03))
	)
	return {
		"scale": scale,
		"dock": dock,
		"dock_canvas": dock_canvas,
		"dock_scale": dock_scale,
		"management": Rect2i(bounds.position + (bounds.size - management_size) / 2, management_size),
		"management_canvas": management_canvas,
		"management_scale": management_scale,
		"map": Rect2i(bounds.position + (bounds.size - map_size) / 2, map_size),
		"management_bounds": bounds,
		"dialog": Rect2i(usable.position + (usable.size - dialog_size) / 2, dialog_size),
		"floating": Rect2i(usable.end - floating_size - Vector2i(margin, margin), floating_size),
		"floating_canvas": floating_canvas,
		"showcase": Rect2i(clamp_position(showcase_origin, showcase_size, bounds), showcase_size),
		"showcase_canvas": showcase_canvas,
		"showcase_scale": showcase_scale,
		"concealed": Rect2i(dock.position + Vector2i(0, dock.size.y - roundi(CONCEALED_SIZE.y * scale)), Vector2i(CONCEALED_SIZE * scale)),
	}

static func clamp_position(origin: Vector2i, window_size: Vector2i, usable: Rect2i) -> Vector2i:
	return Vector2i(clampi(origin.x, usable.position.x, maxi(usable.position.x, usable.end.x - window_size.x)), clampi(origin.y, usable.position.y, maxi(usable.position.y, usable.end.y - window_size.y)))
