@tool
extends Control
## Full-screen interactive 3-building pixel-art Camp Courtyard:
## - Left: 5-tier Procedural Kura Storehouse (土藏库房) with openable vault doors, glowing vents & lanterns
## - Center: 5-tier Procedural Main Headquarters Hall (本阵主殿, Lv.1..39) with sliding shoji doors, wind-swaying
##   lanterns & banners, hearth glow, chimney smoke, seasonal trim, and carpentry upgrade FX
## - Right: 5-tier Procedural Recruitment Tea Pavilion (招贤茶寮) with glowing shoji, tea hearth, signboard & lanterns
## All three buildings share unified CampPage-space day/dusk/evening/late-night lighting & synchronized upgrades.

const ProceduralBuildings = preload("res://scripts/views/camp_buildings_procedural.gd")
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const LIGHT := preload("res://assets/ui/shaders/camp_overview.gdshader")
const ROOF_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/roofs.png")
const WINDOW_ATLAS = preload("res://assets/backgrounds/frames/camp_lighting/windows.png")

var level := 0
var preview_level := 0 # > 0 shows a next-tier architecture blueprint in the Main Hall studio
var blueprint_active := false:
	set(value):
		if blueprint_active != value:
			blueprint_active = value
			_sync_hover_materials()
			_request_redraw()
var elapsed := 0.0
var motion_enabled := true
var upgrade_flash := 0.0
var build_anim := 0.0
var daylight := Vector3.ZERO
var season := 0
var wind := 0.0
var minute := -1.0
var weather_id := 0
var rain_rate := 0.0
var snow_rate := 0.0
var storm := Vector3.ZERO
var solo_hall_mode := false:
	set(value):
		if solo_hall_mode != value:
			solo_hall_mode = value
			_arrange()
			_request_redraw()
var center_shift_x := 0.0:
	set(value):
		center_shift_x = value
		_arrange()
var hovered_zone := "":
	set(value):
		if hovered_zone != value:
			hovered_zone = value
			_sync_hover_materials()
			_arrange()
			_request_redraw()

var hq_pack := {}
var store_pack := {}
var recruit_pack := {}
var blueprint_ghost_house: TextureRect
var storehouse_sprite: TextureRect
var recruit_sprite: TextureRect
var foreground_overlay: Control
var _door_open_amount := 0.0
var _cart_phase := 0.15
var _applied_store_key := ""
var _applied_recruit_key := ""
var _hover_weights := {"expansion": 0.0, "store": 0.0, "visitors": 0.0}
var _lantern_pulse := [0.0, 0.0]
var _basin_ripple := 0.0


func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	resized.connect(_arrange)

	# Dual-layer ghost silhouette behind Main Hall for comparing current tier vs next-tier blueprint!
	blueprint_ghost_house = TextureRect.new()
	blueprint_ghost_house.name = "BlueprintGhostHouse"
	blueprint_ghost_house.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	blueprint_ghost_house.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	blueprint_ghost_house.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	blueprint_ghost_house.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blueprint_ghost_house.visible = false
	var ghost_mat := ShaderMaterial.new()
	ghost_mat.shader = LIGHT
	ghost_mat.set_shader_parameter("window_tile", -1)
	ghost_mat.set_shader_parameter("roof_tile", -1)
	ghost_mat.set_shader_parameter("blueprint_mode", 1.0)
	ghost_mat.set_shader_parameter("sprite_size", Vector2(ProceduralBuildings.HQ_W, ProceduralBuildings.HQ_H))
	blueprint_ghost_house.material = ghost_mat
	blueprint_ghost_house.modulate = Color(0.60, 0.82, 1.0, 0.28)
	add_child(blueprint_ghost_house)
	move_child(blueprint_ghost_house, $House.get_index())

	# Center Building: Main Headquarters Hall (本阵主殿)
	var hq_mat := ShaderMaterial.new()
	hq_mat.shader = LIGHT
	hq_mat.set_shader_parameter("roof_atlas", ROOF_ATLAS)
	hq_mat.set_shader_parameter("window_atlas", WINDOW_ATLAS)
	hq_mat.set_shader_parameter("sprite_size", Vector2(ProceduralBuildings.HQ_W, ProceduralBuildings.HQ_H))
	$House.material = hq_mat
	$House.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# Left Building: 5-Tier Procedural Kura Storehouse (土藏库房)
	storehouse_sprite = TextureRect.new()
	storehouse_sprite.name = "Storehouse"
	storehouse_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	storehouse_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	storehouse_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	storehouse_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var store_mat := ShaderMaterial.new()
	store_mat.shader = LIGHT
	store_mat.set_shader_parameter("window_tile", -1)
	store_mat.set_shader_parameter("roof_tile", -1)
	store_mat.set_shader_parameter("sprite_size", Vector2(ProceduralBuildings.STORE_W, ProceduralBuildings.STORE_H))
	storehouse_sprite.material = store_mat
	add_child(storehouse_sprite)

	# Right Building: 5-Tier Procedural Recruitment Tea Pavilion (招贤茶寮)
	recruit_sprite = TextureRect.new()
	recruit_sprite.name = "RecruitHall"
	recruit_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	recruit_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	recruit_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	recruit_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rec_mat := ShaderMaterial.new()
	rec_mat.shader = LIGHT
	rec_mat.set_shader_parameter("window_tile", -1)
	rec_mat.set_shader_parameter("roof_tile", -1)
	rec_mat.set_shader_parameter("sprite_size", Vector2(ProceduralBuildings.RECRUIT_W, ProceduralBuildings.RECRUIT_H))
	recruit_sprite.material = rec_mat
	add_child(recruit_sprite)

	# Foreground overlay drawn ABOVE the 3 buildings so hanging lanterns, swaying noren,
	# sliding doors, smoke, construction FX & courtyard weather render cleanly in front!
	foreground_overlay = Control.new()
	foreground_overlay.name = "ForegroundOverlay"
	foreground_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foreground_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	foreground_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foreground_overlay.draw.connect(_draw_foreground_overlay)
	add_child(foreground_overlay)

	visibility_changed.connect(_sync_process)
	get_window().visibility_changed.connect(_sync_process)
	set_level(1)
	_sync_process()
	_arrange()


func floor_y() -> float:
	var ratio := 0.77 if solo_hall_mode else 0.80
	return floorf((size.y * ratio) / 4.0) * 4.0


func center_x() -> float:
	return floorf((size.x * 0.50 + center_shift_x) / 2.0) * 2.0


func house_rect() -> Rect2:
	var house: Control = $House
	return Rect2(house.position, house.size)


func depot_rect() -> Rect2:
	var fy := floor_y()
	var house: Control = $House
	var w := clampf(size.x * 0.22, 180.0, 240.0)
	var h := floorf(w * float(ProceduralBuildings.STORE_H) / float(ProceduralBuildings.STORE_W))
	var gy_ratio := float(store_pack.get("ground_y", 81)) / float(ProceduralBuildings.STORE_H)
	var dx := floorf(clampf(house.position.x - w - 18.0, 22.0, maxf(22.0, size.x * 0.055)) / 2.0) * 2.0
	return Rect2(dx, floorf(fy - h * gy_ratio + 2.0), w, h)


func recruit_rect() -> Rect2:
	var fy := floor_y()
	var house: Control = $House
	var w := clampf(size.x * 0.24, 192.0, 256.0)
	var h := floorf(w * float(ProceduralBuildings.RECRUIT_H) / float(ProceduralBuildings.RECRUIT_W))
	var gy_ratio := float(recruit_pack.get("ground_y", 81)) / float(ProceduralBuildings.RECRUIT_H)
	var rx := floorf(clampf(house.position.x + house.size.x + 18.0, size.x - w - 22.0, maxf(size.x - w - 22.0, house.position.x + house.size.x + 14.0)) / 2.0) * 2.0
	rx = minf(rx, size.x - w - 22.0)
	return Rect2(rx, floorf(fy - h * gy_ratio + 2.0), w, h)


func visitors_anchor() -> Vector2:
	# Position visitors cleanly on the gravel slightly in front of the right tea house veranda
	# so they stay clear of hanging eave lanterns, vertical signboard, and the lower plaque.
	var rr := recruit_rect()
	return Vector2(rr.position.x + rr.size.x * 0.16, floor_y() + 6.0)


func _bind_pack_masks(mat: ShaderMaterial, pack: Dictionary) -> void:
	var has_roof := bool(pack.get("has_roof", false))
	mat.set_shader_parameter("use_procedural_roof", has_roof)
	if has_roof and pack.get("roof_mask") != null:
		mat.set_shader_parameter("roof_mask", pack.roof_mask)
	var has_light := bool(pack.get("has_light", false))
	mat.set_shader_parameter("use_procedural_light", has_light)
	if has_light and pack.get("light_mask") != null:
		mat.set_shader_parameter("light_mask", pack.light_mask)


func _current_schedule(stagger := 0.85) -> Dictionary:
	if minute >= 0.0:
		return Calendar.night_schedule(minute, stagger)
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var lamp := maxf(smoothstep(0.32, 0.80, dark), clampf(dusk * 0.65, 0.0, 1.0))
	return {
		"window_lit": lamp,
		"plaque_lamp": lamp,
		"street_lamp": lamp,
		"forge_hearth": 1.0,
		"late_night": 0.0,
		"phase": "evening" if lamp > 0.3 else "day",
	}


func _effective_lantern_lit(plaque_lamp: float) -> float:
	var dusk := clampf(daylight.y, 0.0, 1.0)
	return maxf(plaque_lamp, clampf(dusk * 0.72, 0.0, 1.0))


func _effective_night_air() -> float:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	return maxf(smoothstep(0.22, 0.76, dark), clampf(dusk * 0.55, 0.0, 1.0))


func _request_redraw() -> void:
	queue_redraw()
	if is_instance_valid(foreground_overlay):
		foreground_overlay.queue_redraw()


func _sync_hover_materials() -> void:
	var shown := _display_level()
	var hq_sched := _current_schedule(0.95)
	var store_sched := _current_schedule(0.55)
	var rec_sched := _current_schedule(0.80)
	var severe := Calendar.is_severe_weather(weather_id, rain_rate, snow_rate, storm, wind)
	var is_late := String(hq_sched.phase) == "late_night"
	var dusk_glow := clampf(daylight.y * 0.60, 0.0, 1.0)

	# Keep hover weights crisp when reduced-motion is enabled or immediately on change.
	if not motion_enabled:
		for k in _hover_weights:
			_hover_weights[k] = 1.0 if hovered_zone == k else 0.0

	if $House.material is ShaderMaterial:
		var hq_win := maxf(float(hq_sched.window_lit), dusk_glow if not is_late else 0.0)
		var hq_plq := _effective_lantern_lit(float(hq_sched.plaque_lamp))
		$House.material.set_shader_parameter("window_lit", hq_win)
		$House.material.set_shader_parameter("plaque_lit", hq_plq)
		$House.material.set_shader_parameter("hearth_lit", 0.0)
		$House.material.set_shader_parameter("hover_amount", float(_hover_weights["expansion"]))
		$House.material.set_shader_parameter("blueprint_mode", 1.0 if (blueprint_active and solo_hall_mode) else 0.0)

	if storehouse_sprite != null:
		var cart_near := _cart_phase > 0.78 and not solo_hall_mode and not severe and not is_late
		var door_open := hovered_zone == "store" or cart_near
		var s_key := "%d_%d" % [ProceduralBuildings.stage_tier(shown), 1 if door_open else 0]
		if s_key != _applied_store_key:
			_applied_store_key = s_key
			store_pack = ProceduralBuildings.storehouse_pack(door_open, shown)
			storehouse_sprite.texture = store_pack.texture
			if storehouse_sprite.material is ShaderMaterial:
				_bind_pack_masks(storehouse_sprite.material, store_pack)
		if storehouse_sprite.material is ShaderMaterial:
			var s_late := String(store_sched.phase) == "late_night"
			var s_win := 1.0 if door_open else maxf(float(store_sched.window_lit), dusk_glow if not s_late else 0.0)
			var s_plq := _effective_lantern_lit(float(store_sched.plaque_lamp))
			storehouse_sprite.material.set_shader_parameter("hover_amount", float(_hover_weights["store"]))
			storehouse_sprite.material.set_shader_parameter("window_lit", s_win)
			storehouse_sprite.material.set_shader_parameter("plaque_lit", s_plq)
			storehouse_sprite.material.set_shader_parameter("hearth_lit", 0.0)

	if recruit_sprite != null:
		var r_key := "%d_day" % ProceduralBuildings.stage_tier(shown)
		if r_key != _applied_recruit_key:
			_applied_recruit_key = r_key
			recruit_pack = ProceduralBuildings.recruit_hall_pack(false, shown)
			recruit_sprite.texture = recruit_pack.texture
			if recruit_sprite.material is ShaderMaterial:
				_bind_pack_masks(recruit_sprite.material, recruit_pack)
		if recruit_sprite.material is ShaderMaterial:
			var r_late := String(rec_sched.phase) == "late_night"
			var r_win_base := maxf(float(rec_sched.window_lit), dusk_glow if not r_late else 0.0)
			var r_win := maxf(r_win_base, 0.78 if hovered_zone == "visitors" else 0.0)
			var r_plq := _effective_lantern_lit(float(rec_sched.plaque_lamp))
			# Simmering tea brazier flickers warmly in evening and banks to gentle crimson ember at late night.
			var r_hearth := 0.16 if r_late else maxf(0.82 * r_win_base, 0.45 if hovered_zone == "visitors" else 0.0)
			recruit_sprite.material.set_shader_parameter("hover_amount", float(_hover_weights["visitors"]))
			recruit_sprite.material.set_shader_parameter("window_lit", r_win)
			recruit_sprite.material.set_shader_parameter("plaque_lit", r_plq)
			recruit_sprite.material.set_shader_parameter("hearth_lit", r_hearth)


func _arrange() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var house: Control = $House
	var max_w := minf(size.x * (0.46 if not solo_hall_mode else 0.54), 440.0)
	var max_h := minf(size.y * 0.72, 384.0)
	var cw := float(ProceduralBuildings.HQ_W)
	var ch := float(ProceduralBuildings.HQ_H)
	var gy := float(hq_pack.get("ground_y", 130))
	var factor := minf(max_w / cw, max_h / ch)
	var hq_lift := -2.0 * float(_hover_weights["expansion"]) if not solo_hall_mode else 0.0
	house.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	house.size = (Vector2(cw, ch) * factor).floor()
	house.position = (Vector2(center_x(), floor_y() + hq_lift) - Vector2(cw * 0.5, gy) * factor).floor()

	if blueprint_ghost_house != null:
		var show_ghost := solo_hall_mode and blueprint_active and preview_level > level
		blueprint_ghost_house.visible = show_ghost
		if show_ghost:
			var cur_pack := ProceduralBuildings.headquarters_pack(maxi(1, level))
			blueprint_ghost_house.texture = cur_pack.texture
			var cur_gy := float(cur_pack.get("ground_y", 130))
			blueprint_ghost_house.size = house.size
			blueprint_ghost_house.position = (Vector2(center_x(), floor_y()) - Vector2(cw * 0.5, cur_gy) * factor).floor()

	var depot := depot_rect()
	if storehouse_sprite != null:
		storehouse_sprite.visible = not solo_hall_mode and depot.position.x >= 8.0 and depot.end.x <= house.position.x + 28.0
		storehouse_sprite.position = depot.position + Vector2(0.0, -2.0 * float(_hover_weights["store"]))
		storehouse_sprite.size = depot.size
	var rec := recruit_rect()
	if recruit_sprite != null:
		recruit_sprite.visible = not solo_hall_mode and rec.position.x >= house.position.x + house.size.x - 28.0 and rec.end.x <= size.x - 6.0
		recruit_sprite.position = rec.position + Vector2(0.0, -2.0 * float(_hover_weights["visitors"]))
		recruit_sprite.size = rec.size
	_request_redraw()


func stage_name() -> String:
	return ProceduralBuildings.stage_name(_display_level())


func _display_level() -> int:
	return preview_level if preview_level >= 1 else maxi(1, level)


func set_preview_level(value: int) -> void:
	var next_val := clampi(value, 0, 39)
	if preview_level != next_val:
		preview_level = next_val
		_apply_hq_texture()


func set_environment(new_daylight: Vector3, new_season: int, new_wind := 0.0, new_minute := -1.0, new_weather_id := -1, new_rain := -1.0, new_snow := -1.0, new_storm := Vector3(-1, -1, -1)) -> void:
	var changed := not daylight.is_equal_approx(new_daylight) or season != clampi(new_season, 0, 3) or not is_equal_approx(wind, new_wind)
	if new_minute >= 0.0 and not is_equal_approx(minute, fposmod(new_minute, 1440.0)):
		minute = fposmod(new_minute, 1440.0)
		changed = true
	if new_weather_id >= 0 and weather_id != new_weather_id:
		weather_id = new_weather_id
		changed = true
	if new_rain >= 0.0 and not is_equal_approx(rain_rate, new_rain):
		rain_rate = new_rain
		changed = true
	if new_snow >= 0.0 and not is_equal_approx(snow_rate, new_snow):
		snow_rate = new_snow
		changed = true
	if new_storm.x >= 0.0 and not storm.is_equal_approx(new_storm):
		storm = new_storm
		changed = true
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	wind = new_wind
	if changed:
		_sync_hover_materials()
		_request_redraw()


func set_level(value: int) -> void:
	value = clampi(value, 1, 39)
	if level == value:
		return
	var previous := level
	level = value
	if preview_level > 0 and preview_level <= level:
		preview_level = 0
	_apply_hq_texture()
	if previous > 0 and level == previous + 1 and motion_enabled and is_visible_in_tree():
		upgrade_flash = 1.0
		build_anim = 1.0
	else:
		upgrade_flash = 0.0
		build_anim = 0.0
	_update_light()
	tooltip_text = "%s · Lv.%d\n点击本阵主殿进入营建" % [stage_name(), level]
	_request_redraw()


func trigger_upgrade_celebration() -> void:
	if not motion_enabled:
		return
	upgrade_flash = 1.0
	build_anim = 1.0
	_update_light()
	_request_redraw()


func _apply_hq_texture() -> void:
	var shown := _display_level()
	hq_pack = ProceduralBuildings.headquarters_pack(shown)
	$House.texture = hq_pack.texture
	$House.material.set_shader_parameter("roof_tile", shown - 1)
	$House.material.set_shader_parameter("window_tile", shown - 1)
	_bind_pack_masks($House.material, hq_pack)
	$House.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Force side buildings to refresh to the matching architectural tier
	_applied_store_key = ""
	_applied_recruit_key = ""
	_sync_hover_materials()
	_arrange()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		upgrade_flash = 0.0
		build_anim = 0.0
		_door_open_amount = 0.0
		_lantern_pulse = [0.0, 0.0]
		_basin_ripple = 0.0
		for k in _hover_weights:
			_hover_weights[k] = 1.0 if hovered_zone == k else 0.0
	_sync_hover_materials()
	_update_light()
	_sync_process()
	_arrange()
	_request_redraw()


func _sync_process() -> void:
	set_process(motion_enabled and is_visible_in_tree() and get_window().visible and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	elapsed += delta
	upgrade_flash = maxf(0.0, upgrade_flash - delta * 1.15)
	build_anim = maxf(0.0, build_anim - delta * 0.90)
	_lantern_pulse[0] = maxf(0.0, float(_lantern_pulse[0]) - delta * 1.45)
	_lantern_pulse[1] = maxf(0.0, float(_lantern_pulse[1]) - delta * 1.45)
	_basin_ripple = maxf(0.0, _basin_ripple - delta * 1.65)
	var target_door := 1.0 if (hovered_zone == "expansion" or solo_hall_mode) else 0.0
	_door_open_amount = move_toward(_door_open_amount, target_door, delta * 5.0)
	_cart_phase = fposmod(_cart_phase + delta * 0.095, 1.0)
	var hover_moved := false
	for k in _hover_weights:
		var tgt := 1.0 if hovered_zone == k else 0.0
		var next_w := move_toward(float(_hover_weights[k]), tgt, delta * 7.5)
		if not is_equal_approx(next_w, float(_hover_weights[k])):
			_hover_weights[k] = next_w
			hover_moved = true
	_sync_hover_materials()
	_update_light()
	if hover_moved:
		_arrange()
	else:
		_request_redraw()


func _update_light() -> void:
	for node in [$House, storehouse_sprite, recruit_sprite]:
		if node != null and node.material is ShaderMaterial:
			node.material.set_shader_parameter("motion_enabled", float(motion_enabled))
			node.material.set_shader_parameter("elapsed", elapsed)
			node.material.set_shader_parameter("upgrade_flash", upgrade_flash)


func _sprite_to_screen(sprite: Control, canvas_w: float, canvas_h: float, pt: Vector2) -> Vector2:
	return sprite.position + Vector2(
		pt.x * sprite.size.x / canvas_w,
		pt.y * sprite.size.y / canvas_h
	)


func _hq_to_screen(pt: Vector2) -> Vector2:
	return _sprite_to_screen($House, float(ProceduralBuildings.HQ_W), float(ProceduralBuildings.HQ_H), pt)


func _hq_scale() -> float:
	return $House.size.x / float(ProceduralBuildings.HQ_W)


func _draw_pixel_shadow(cx: float, y: float, half_w: float, alpha := 0.30) -> void:
	var col := Color(0.07, 0.05, 0.04, alpha)
	var hw := floorf(half_w / 2.0) * 2.0
	var sx := floorf(cx / 2.0) * 2.0
	var sy := floorf(y / 2.0) * 2.0
	draw_rect(Rect2(sx - hw, sy, hw * 2.0, 4.0), col)
	draw_rect(Rect2(sx - hw + 8.0, sy + 4.0, maxf(8.0, hw * 2.0 - 16.0), 4.0), Color(col.r, col.g, col.b, alpha * 0.65))


func _draw_soft_halo(canvas: Control, center: Vector2, radius: float, col: Color, strength: float) -> void:
	if strength <= 0.01 or radius <= 1.0:
		return
	const STEPS := 6
	for i in range(STEPS, 0, -1):
		var frac := float(i) / float(STEPS)
		var r := radius * frac
		var falloff := (1.0 - frac * 0.85) * (1.0 - frac * 0.85)
		canvas.draw_circle(center, r, Color(col.r, col.g, col.b, strength * (0.025 + 0.085 * falloff)))


func _draw_ground_light_pool(center: Vector2, rx: float, ry: float, strength: float) -> void:
	if strength <= 0.01:
		return
	for ring in [Vector3(1.0, 1.0, 0.10), Vector3(0.66, 0.68, 0.15), Vector3(0.36, 0.40, 0.20)]:
		var pts := PackedVector2Array()
		for st_i in 20:
			var ang := TAU * float(st_i) / 20.0
			pts.append(center + Vector2(cos(ang) * rx * ring.x, sin(ang) * ry * ring.y))
		draw_colored_polygon(pts, Color(1.0, 0.78, 0.36, strength * ring.z))


func _draw_hanging_lantern(ov: Control, anchor: Vector2, idx: int, lantern_lit: float, night_air: float, dark: float, t: float, hover_boost := 0.0, red_body := false) -> void:
	var swing := (sin(t * 2.3 + float(idx) * 1.4) * (1.8 + absf(wind) * 3.5) + wind * 2.6) if motion_enabled else 0.0
	var lp := anchor + Vector2(swing, 5.0)
	ov.draw_line(anchor, lp, Color("1f1713"), 2.0)
	var glow_strength := maxf(lantern_lit * night_air * 0.88, hover_boost * 0.45)
	if glow_strength > 0.04:
		var flick := (0.93 + 0.07 * sin(t * 3.5 + float(idx) * 1.9)) if motion_enabled else 0.96
		_draw_soft_halo(ov, lp + Vector2(0.0, 4.0), 21.0, Color(1.0, 0.78, 0.34), glow_strength * flick)
	ov.draw_rect(Rect2(lp.x - 4.0, lp.y - 1.0, 8.0, 10.0), Color("1f1713"))
	if red_body:
		var shell := Color("c94d38") if lantern_lit > 0.10 else Color("9e3d2d").darkened(dark * 0.40)
		var core := Color("fae19d") if lantern_lit > 0.10 else Color("dfd0b0").darkened(dark * 0.40)
		ov.draw_rect(Rect2(lp.x - 3.0, lp.y, 6.0, 8.0), shell)
		ov.draw_rect(Rect2(lp.x - 2.0, lp.y + 2.0, 4.0, 4.0), core)
	else:
		var body_c := Color("f8cf6c") if lantern_lit > 0.10 else Color("e5d5b3").darkened(dark * 0.40)
		ov.draw_rect(Rect2(lp.x - 3.0, lp.y, 6.0, 7.0), body_c)
		ov.draw_rect(Rect2(lp.x - 3.0, lp.y + 3.0, 6.0, 1.5), Color("a84030"))


func _draw() -> void:
	if size.x < 40.0 or size.y < 40.0:
		return
	var fy := floor_y()
	var cx := center_x()
	var house: Control = $House
	var dark := clampf(daylight.x, 0.0, 1.0)
	var hq_sched := _current_schedule(0.95)
	var store_sched := _current_schedule(0.55)
	var rec_sched := _current_schedule(0.80)
	var window_lit := float(hq_sched.window_lit)
	var lantern_lit := _effective_lantern_lit(float(hq_sched.plaque_lamp))
	var night_air := _effective_night_air()

	# 1. Architectural Blueprint Drafting Mat behind Main Hall when "蓝图" mode is active!
	if solo_hall_mode and blueprint_active:
		_draw_blueprint_mat(house, fy)
	else:
		# Stepped pixel contact shadows under all 3 buildings
		_draw_pixel_shadow(cx, fy - 1.0, house.size.x * 0.42, 0.34)
		if storehouse_sprite != null and storehouse_sprite.visible:
			_draw_pixel_shadow(storehouse_sprite.position.x + storehouse_sprite.size.x * 0.46, fy + 2.0, storehouse_sprite.size.x * 0.44, 0.32)
		if recruit_sprite != null and recruit_sprite.visible:
			_draw_pixel_shadow(recruit_sprite.position.x + recruit_sprite.size.x * 0.50, fy + 2.0, recruit_sprite.size.x * 0.44, 0.32)

	# 2. Natural borderless pixel stepping flagstones (飛石 / 延段石) — soft earth recess AO + bevelled granite, zero black box frames!
	var stone_ao := Color(0.11, 0.08, 0.05, 0.40)
	var stone_shade := Color("595349").darkened(dark * 0.42)
	var stone_face := Color("827968").darkened(dark * 0.38)
	var stone_hi := Color("ada38f").darkened(dark * 0.35)
	var moss_c := Color("4e6b42").darkened(dark * 0.50) if season != 3 else Color("cbd8e0").darkened(dark * 0.45)
	if not (solo_hall_mode and blueprint_active):
		# Main Hall entrance granite apron slabs (靴脱ぎ石) stepping gently onto the gravel
		for i in 3:
			var sw := floorf((40.0 + float(i) * 12.0) / 2.0) * 2.0
			var sx := floorf((cx - sw * 0.5) / 2.0) * 2.0
			var sy := fy + 5.0 + float(i) * 9.0
			draw_rect(Rect2(sx + 2.0, sy + 5.0, sw - 2.0, 3.0), stone_ao)
			draw_rect(Rect2(sx + 2.0, sy, sw - 4.0, 6.0), stone_shade)
			draw_rect(Rect2(sx, sy + 2.0, sw, 4.0), stone_shade)
			draw_rect(Rect2(sx + 2.0, sy, sw - 4.0, 4.0), stone_face)
			draw_rect(Rect2(sx + 4.0, sy, sw - 10.0, 2.0), stone_hi)
			if i == 1:
				draw_rect(Rect2(sx - 2.0, sy + 3.0, 4.0, 2.0), moss_c)
				draw_rect(Rect2(sx + sw - 2.0, sy + 3.0, 4.0, 2.0), moss_c)
	if not solo_hall_mode:
		# Organic curved garden stepping-stone trail linking Storehouse — Main Hall — Tea House
		var path_y := fy + 22.0
		var start_x := (storehouse_sprite.position.x + storehouse_sprite.size.x * 0.36) if storehouse_sprite.visible else 80.0
		var end_x := (recruit_sprite.position.x + recruit_sprite.size.x * 0.58) if recruit_sprite.visible else (size.x - 80.0)
		# Entrance landing flagstones in front of Storehouse & Tea House
		for landing_x in [start_x + 4.0, end_x - 24.0]:
			var lx := floorf(landing_x / 2.0) * 2.0
			var ly := fy + 10.0
			draw_rect(Rect2(lx + 2.0, ly + 5.0, 30.0, 3.0), stone_ao)
			draw_rect(Rect2(lx + 2.0, ly, 28.0, 6.0), stone_shade)
			draw_rect(Rect2(lx, ly + 2.0, 32.0, 4.0), stone_shade)
			draw_rect(Rect2(lx + 2.0, ly, 28.0, 4.0), stone_face)
			draw_rect(Rect2(lx + 4.0, ly, 20.0, 2.0), stone_hi)
		var sx := start_x
		var idx := 0
		var widths := [26.0, 18.0, 22.0, 28.0, 20.0]
		while sx < end_x - 16.0:
			var w: float = widths[idx % widths.size()]
			var u := clampf((sx - start_x) / maxf(1.0, end_x - start_x), 0.0, 1.0)
			# Subtle organic wave + stepping irregularity (never a mechanical dashed line)
			var curve_y := roundf(sin(u * PI * 2.0) * 1.5 + (2.0 if idx % 3 == 1 else (-1.0 if idx % 5 == 0 else 0.0))) * 2.0
			var sy := path_y + curve_y
			var st_h := 6.0 if idx % 3 != 2 else 4.0
			draw_rect(Rect2(sx + 2.0, sy + st_h - 1.0, w - 2.0, 3.0), stone_ao)
			draw_rect(Rect2(sx + 2.0, sy, w - 4.0, st_h), stone_shade)
			draw_rect(Rect2(sx, sy + 2.0, w, maxf(2.0, st_h - 2.0)), stone_shade)
			draw_rect(Rect2(sx + 2.0, sy, w - 4.0, maxf(2.0, st_h - 2.0)), stone_face)
			draw_rect(Rect2(sx + 4.0, sy, maxf(4.0, w - 10.0), 2.0), stone_hi)
			if idx % 4 == 1:
				draw_rect(Rect2(sx + w - 2.0, sy + st_h - 2.0, 4.0, 2.0), moss_c)
			elif idx % 5 == 3:
				draw_rect(Rect2(sx - 2.0, sy + st_h - 2.0, 4.0, 2.0), moss_c)
			sx += w + (12.0 if idx % 2 == 0 else 10.0)
			idx += 1

		# 2b. Courtyard Stone Lanterns (雪見石灯笼) & Mossy Stone Water Basin (蹲踞)
		var left_lan_x := floorf(lerpf(storehouse_sprite.position.x + storehouse_sprite.size.x, house.position.x, 0.52) / 2.0) * 2.0
		var right_lan_x := floorf(lerpf(house.position.x + house.size.x, recruit_sprite.position.x, 0.48) / 2.0) * 2.0
		_draw_stone_lantern(Vector2(left_lan_x, fy + 6.0), lantern_lit, night_air, dark, moss_c, float(_lantern_pulse[0]))
		_draw_stone_lantern(Vector2(right_lan_x, fy + 6.0), lantern_lit, night_air, dark, moss_c, float(_lantern_pulse[1]))
		_draw_tsukubai_basin(Vector2(left_lan_x - 36.0, fy + 10.0), dark, moss_c)

	# 3. Warm dusk/evening/late-night ground light pools cast onto courtyard gravel in front of ALL 3 buildings!
	if lantern_lit > 0.08 and night_air > 0.04 and not (solo_hall_mode and blueprint_active):
		var hq_scale := lerpf(0.62, 1.0, window_lit)
		var hq_strength := lantern_lit * night_air * lerpf(0.68, 1.15, window_lit)
		_draw_ground_light_pool(Vector2(cx, fy + 16.0), 118.0 * hq_scale, 22.0 * hq_scale, hq_strength)
		if storehouse_sprite != null and storehouse_sprite.visible:
			var sw := float(store_sched.window_lit)
			var s_plq := _effective_lantern_lit(float(store_sched.plaque_lamp))
			var scx := storehouse_sprite.position.x + storehouse_sprite.size.x * 0.38
			var s_strength := s_plq * night_air * lerpf(0.58, 0.96, sw)
			_draw_ground_light_pool(Vector2(scx, fy + 15.0), 74.0 * lerpf(0.68, 1.0, sw), 16.0, s_strength)
		if recruit_sprite != null and recruit_sprite.visible:
			var rw := float(rec_sched.window_lit)
			var r_plq := _effective_lantern_lit(float(rec_sched.plaque_lamp))
			var rcx := recruit_sprite.position.x + recruit_sprite.size.x * 0.50
			var r_strength := r_plq * night_air * lerpf(0.64, 1.08, rw)
			_draw_ground_light_pool(Vector2(rcx, fy + 15.0), 86.0 * lerpf(0.68, 1.0, rw), 18.0, r_strength)


func _draw_foreground_overlay() -> void:
	if not is_instance_valid(foreground_overlay) or size.x < 40.0 or size.y < 40.0:
		return
	var ov := foreground_overlay
	var p := 3.0
	var fy := floor_y()
	var cx := center_x()
	var house: Control = $House
	var sc := _hq_scale()
	var dark := clampf(daylight.x, 0.0, 1.0)
	var hq_sched := _current_schedule(0.95)
	var store_sched := _current_schedule(0.55)
	var rec_sched := _current_schedule(0.80)
	var window_lit := float(hq_sched.window_lit)
	var lantern_lit := _effective_lantern_lit(float(hq_sched.plaque_lamp))
	var night_air := _effective_night_air()
	var severe := Calendar.is_severe_weather(weather_id, rain_rate, snow_rate, storm, wind)
	var is_late := String(hq_sched.phase) == "late_night"
	var t := elapsed if motion_enabled else 0.0

	# 1. Architectural Blueprint Dimension Lines & Spec Callout when "蓝图" mode is active!
	if solo_hall_mode and blueprint_active:
		_draw_blueprint_annotations(ov, house, fy)
		return

	# 1b. Animated procedural components overlaid ABOVE the Main Hall
	if not hq_pack.is_empty():
		var dr: Rect2i = hq_pack.door_rect
		var door_pos := _hq_to_screen(Vector2(dr.position))
		var door_sz := Vector2(dr.size) * sc
		if _door_open_amount > 0.02:
			var open_px := floorf(_door_open_amount * door_sz.x * 0.34)
			var glow_strength := maxf(window_lit * 0.85, _door_open_amount * 0.95)
			var hearth_flicker := (0.90 + 0.10 * sin(t * 7.5)) if motion_enabled else 0.95
			ov.draw_rect(Rect2(door_pos, door_sz), Color("3c2414"))
			ov.draw_rect(Rect2(door_pos + Vector2(2.0, 2.0), door_sz - Vector2(4.0, 4.0)), Color(0.97, 0.72, 0.30, glow_strength * 0.85 * hearth_flicker))
			var half_w := door_sz.x * 0.5
			var leaf_w := maxf(4.0, half_w - open_px)
			for side in [0, 1]:
				var lx := door_pos.x if side == 0 else (door_pos.x + door_sz.x - leaf_w)
				ov.draw_rect(Rect2(lx, door_pos.y, leaf_w, door_sz.y), Color("1f1713"))
				if leaf_w > 3.0:
					ov.draw_rect(Rect2(lx + 1.5, door_pos.y + 1.5, leaf_w - 3.0, door_sz.y - 3.0), Color("f2d59a").lerp(Color("e8d6b2"), 1.0 - glow_strength * 0.5))

		# Swaying clan noren curtain hanging cleanly beneath HQ's doorway plaque
		var plaque_bot_y := _hq_to_screen(Vector2(hq_pack.get("plaque_pos", Vector2i(80, dr.position.y - 4))) + Vector2(0.0, 6.0)).y
		var noren_y := maxf(door_pos.y + 2.0, plaque_bot_y + 1.0)
		var noren_w := door_sz.x + 2.0
		var noren_h := maxf(7.0, 4.4 * sc)
		var sway_x := (sin(t * 2.6 + wind * 2.0) * (1.5 + absf(wind) * 3.5) + wind * 2.5) if motion_enabled else 0.0
		var noren_col := (Color("2e3d4f") if int(hq_pack.tier) < 2 else Color("8f3527")).lerp(Color("1e2736"), dark * 0.55)
		var crest_col := Color("e8cf91").lerp(Color("c9b07a"), dark * 0.42)
		var flaps := 3
		var fw := noren_w / float(flaps)
		for f_i in flaps:
			var fx := door_pos.x - 1.0 + float(f_i) * fw
			var tip_shift := sway_x * (0.8 + float(f_i) * 0.15)
			var flap_poly := PackedVector2Array([
				Vector2(fx + 1.0, noren_y),
				Vector2(fx + fw - 1.0, noren_y),
				Vector2(fx + fw - 1.0 + tip_shift, noren_y + noren_h),
				Vector2(fx + 1.0 + tip_shift, noren_y + noren_h),
			])
			ov.draw_colored_polygon(flap_poly, noren_col)
			ov.draw_rect(Rect2(fx + fw * 0.5 - 2.0 + tip_shift * 0.4, noren_y + noren_h * 0.4, 4.0, 3.0), crest_col)

		# HQ Wind-swaying hanging paper lanterns
		var lanterns: Array = hq_pack.lanterns
		for idx in lanterns.size():
			_draw_hanging_lantern(ov, _hq_to_screen(Vector2(lanterns[idx])), idx, lantern_lit, night_air, dark, t, float(_hover_weights["expansion"]), false)

		# Fluttering clan battle banners flanking higher-level halls
		var flags: Array = hq_pack.flags
		for idx in flags.size():
			var base := _hq_to_screen(Vector2(flags[idx]))
			var pole_h := 24.0 * sc
			ov.draw_rect(Rect2(base.x - 1.5, base.y - pole_h, 3.0, pole_h), Color("3e2b1d").darkened(dark * 0.45))
			ov.draw_rect(Rect2(base.x - 3.0, base.y - pole_h - 3.0, 6.0, 4.0), Color("d9af57").darkened(dark * 0.35))
			var fdir := 1.0 if wind >= -0.05 else -1.0
			var fw_b := 10.0 * sc
			var fh_b := 16.0 * sc
			var wave := (sin(t * 4.2 + float(idx)) * (2.0 + absf(wind) * 3.0)) if motion_enabled else 0.0
			var b_poly := PackedVector2Array([
				Vector2(base.x + fdir * 1.5, base.y - pole_h + 2.0),
				Vector2(base.x + fdir * (1.5 + fw_b), base.y - pole_h + 2.0 + wave * 0.3),
				Vector2(base.x + fdir * (1.5 + fw_b + wave * 0.4), base.y - pole_h + 2.0 + fh_b + wave),
				Vector2(base.x + fdir * 1.5, base.y - pole_h + 2.0 + fh_b),
			])
			var b_col := (Color("9e3d2d") if int(hq_pack.tier) >= 2 else Color("3a5166")).lerp(Color("222c3c"), dark * 0.55)
			ov.draw_colored_polygon(b_poly, b_col)
			ov.draw_rect(Rect2(base.x + fdir * (fw_b * 0.45), base.y - pole_h + fh_b * 0.42, 4.0, 4.0), Color("f2d896").darkened(dark * 0.35))

		# Stepped pixel chimney smoke drifting softly upward
		var smoke_origin := _hq_to_screen(Vector2(hq_pack.smoke_anchor))
		var smoke_col := Color(0.90, 0.87, 0.80) if dark < 0.5 else Color(0.68, 0.74, 0.84)
		var smoke_alpha := (0.14 if is_late else 0.26) * (1.35 if season == 3 else 1.0)
		for i in 4:
			var phase := fposmod(t * 0.085 + float(i) * 0.25, 1.0)
			var ox := floorf((smoke_origin.x + sin(phase * 4.0 + float(i)) * 6.0 + phase * (16.0 + wind * 20.0)) / p) * p
			var oy := floorf((smoke_origin.y - phase * size.y * 0.20) / p) * p
			var a := sin(phase * PI) * smoke_alpha
			var c := Color(smoke_col.r, smoke_col.g, smoke_col.b, a)
			ov.draw_rect(Rect2(ox, oy, p, p), c)
			if phase >= 0.40:
				ov.draw_rect(Rect2(ox - p, oy, p * 3.0, p), Color(c.r, c.g, c.b, a * 0.7))

	# 2. Animated Kura Storehouse Hanging Lanterns (left building — stays warmly lit evening & late night!)
	if storehouse_sprite != null and storehouse_sprite.visible and not store_pack.is_empty():
		var s_plq := _effective_lantern_lit(float(store_sched.plaque_lamp))
		var s_lanterns: Array = store_pack.get("lanterns", [])
		for idx in s_lanterns.size():
			var anchor := _sprite_to_screen(storehouse_sprite, float(ProceduralBuildings.STORE_W), float(ProceduralBuildings.STORE_H), Vector2(s_lanterns[idx]))
			_draw_hanging_lantern(ov, anchor, 10 + idx, s_plq, night_air, dark, t, float(_hover_weights["store"]), false)

	# 2b. Courtyard Stone Lanterns warm evening/late-night amber firebox halos!
	if not solo_hall_mode and lantern_lit > 0.08 and night_air > 0.04 and storehouse_sprite != null and recruit_sprite != null:
		var left_lan_x := floorf(lerpf(storehouse_sprite.position.x + storehouse_sprite.size.x, house.position.x, 0.52) / 2.0) * 2.0
		var right_lan_x := floorf(lerpf(house.position.x + house.size.x, recruit_sprite.position.x, 0.48) / 2.0) * 2.0
		var flick_s := (0.92 + 0.08 * sin(t * 3.1)) if motion_enabled else 0.96
		_draw_soft_halo(ov, Vector2(left_lan_x, fy - 17.0), 30.0, Color(1.0, 0.74, 0.30), lantern_lit * night_air * 0.92 * flick_s)
		_draw_soft_halo(ov, Vector2(right_lan_x, fy - 17.0), 30.0, Color(1.0, 0.74, 0.30), lantern_lit * night_air * 0.92 * flick_s)

	# 3. Animated Recruitment Tea Pavilion Hanging Lanterns (right building — warm crimson tea lanterns!)
	if recruit_sprite != null and recruit_sprite.visible and not recruit_pack.is_empty():
		var r_plq := _effective_lantern_lit(float(rec_sched.plaque_lamp))
		var r_lanterns: Array = recruit_pack.get("lanterns", [])
		for idx in r_lanterns.size():
			var anchor := _sprite_to_screen(recruit_sprite, float(ProceduralBuildings.RECRUIT_W), float(ProceduralBuildings.RECRUIT_H), Vector2(r_lanterns[idx]))
			_draw_hanging_lantern(ov, anchor, 20 + idx, r_plq, night_air, dark, t, float(_hover_weights["visitors"]), true)

	# 4. Live Courtyard Mini Resource Handcart rolling toward the Kura Storehouse
	if not solo_hall_mode and not severe and not is_late and storehouse_sprite != null and storehouse_sprite.visible:
		_draw_courtyard_cart(ov, fy + 22.0, cx - 20.0, storehouse_sprite.position.x + storehouse_sprite.size.x * 0.40)

	# 5. Crisp pixel ground selection brackets on hovered building
	if hovered_zone in ["expansion", "store", "visitors"] and not solo_hall_mode:
		var target_r := house_rect() if hovered_zone == "expansion" else (depot_rect() if hovered_zone == "store" else recruit_rect())
		var bx0 := floorf((target_r.position.x + target_r.size.x * 0.08) / 2.0) * 2.0
		var bx1 := floorf((target_r.position.x + target_r.size.x * 0.92) / 2.0) * 2.0
		var bc := Color(0.96, 0.82, 0.48, 0.88)
		ov.draw_rect(Rect2(bx0, fy + 3.0, 14.0, 2.0), bc)
		ov.draw_rect(Rect2(bx0, fy - 9.0, 2.0, 12.0), bc)
		ov.draw_rect(Rect2(bx1 - 14.0, fy + 3.0, 14.0, 2.0), bc)
		ov.draw_rect(Rect2(bx1 - 2.0, fy - 9.0, 2.0, 12.0), bc)

	# 6. Foreground courtyard rain/snow streaks falling in front of the buildings
	if rain_rate > 0.05:
		var drops := clampi(int(14.0 + rain_rate * 18.0), 12, 56)
		var rain_col := Color(0.78, 0.87, 0.95, clampf(0.22 + rain_rate * 0.12, 0.22, 0.50))
		var slant := wind * 14.0
		for i in drops:
			var rx := fposmod(sin(float(i) * 59.3 + 2.1) * 43758.5, 1.0)
			var ry := fposmod(sin(float(i) * 83.7 + 4.9) * 19381.4 + t * (1.35 + fposmod(float(i) * 0.19, 0.5)), 1.0)
			var x0 := fposmod(rx * size.x + ry * slant * 8.0, size.x)
			var y0 := ry * size.y
			ov.draw_line(Vector2(x0, y0), Vector2(x0 + slant * 0.35, y0 + 11.0 + rain_rate * 3.0), rain_col, 1.5)
	if snow_rate > 0.05:
		var flakes := clampi(int(16.0 + snow_rate * 20.0), 14, 62)
		var flake_col := Color(0.96, 0.98, 1.0, clampf(0.55 + snow_rate * 0.16, 0.55, 0.90))
		for i in flakes:
			var rx := fposmod(sin(float(i) * 37.9 + 6.7) * 43758.5, 1.0)
			var ry := fposmod(sin(float(i) * 61.3 + 3.1) * 19381.4 + t * (0.16 + fposmod(float(i) * 0.13, 0.12)), 1.0)
			var fx := floorf(fposmod(rx * size.x + sin(t * 1.4 + float(i)) * 12.0 + t * wind * 32.0, size.x) / 2.0) * 2.0
			var fy_s := floorf((ry * size.y) / 2.0) * 2.0
			var sz := 4.0 if (i % 4 == 0 and snow_rate > 1.2) else 2.0
			ov.draw_rect(Rect2(fx, fy_s, sz, sz), flake_col)

	# 7. Synchronized Carpentry Upgrade & Golden Embers sweeping across ALL 3 buildings simultaneously!
	if build_anim > 0.01:
		_draw_construction_fx(ov, house, fy, p, true)
		if storehouse_sprite != null and storehouse_sprite.visible:
			_draw_construction_fx(ov, storehouse_sprite, fy, p, false)
		if recruit_sprite != null and recruit_sprite.visible:
			_draw_construction_fx(ov, recruit_sprite, fy, p, false)


func _draw_courtyard_cart(canvas: Control, track_y: float, start_x: float, end_x: float) -> void:
	if start_x <= end_x + 40.0:
		return
	var t := _cart_phase if motion_enabled else 0.38
	var fade := smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.88, 1.0, t))
	if fade <= 0.01:
		return
	var cx := floorf(lerpf(start_x, end_x, t) / 2.0) * 2.0
	var bob := roundf(sin(elapsed * 14.0)) if motion_enabled else 0.0
	var ink := Color(0.12, 0.09, 0.07, fade)
	canvas.draw_rect(Rect2(cx - 12.0, track_y + 2.0, 28.0, 3.0), Color(0.07, 0.05, 0.03, 0.35 * fade))
	canvas.draw_rect(Rect2(cx - 10.0, track_y - 8.0 + bob, 18.0, 8.0), ink)
	canvas.draw_rect(Rect2(cx - 9.0, track_y - 7.0 + bob, 16.0, 6.0), Color(0.49, 0.35, 0.22, fade))
	canvas.draw_rect(Rect2(cx - 7.0, track_y - 11.0 + bob, 7.0, 4.0), Color(0.88, 0.68, 0.26, fade))
	canvas.draw_rect(Rect2(cx + 1.0, track_y - 10.0 + bob, 6.0, 3.0), Color(0.75, 0.56, 0.35, fade))
	canvas.draw_rect(Rect2(cx - 8.0, track_y - 2.0, 5.0, 5.0), ink)
	canvas.draw_rect(Rect2(cx + 1.0, track_y - 2.0, 5.0, 5.0), ink)
	canvas.draw_rect(Rect2(cx + 10.0, track_y - 12.0, 6.0, 12.0), Color(0.24, 0.32, 0.42, fade))
	canvas.draw_rect(Rect2(cx + 9.0, track_y - 16.0, 8.0, 3.0), Color(0.82, 0.68, 0.44, fade))


func _draw_construction_fx(canvas: Control, building: Control, fy: float, p: float, full_scaffold: bool) -> void:
	var a := clampf(build_anim, 0.0, 1.0)
	var bam_d := Color(0.42, 0.31, 0.19, a * (0.90 if full_scaffold else 0.78))
	var bam_m := Color(0.68, 0.55, 0.34, a * (0.90 if full_scaffold else 0.78))
	var bam_h := Color(0.84, 0.72, 0.48, a * (0.85 if full_scaffold else 0.72))
	var rope := Color(0.24, 0.16, 0.10, a * 0.95)
	# Compact pixel bamboo scaffolding hugging the building eaves
	var x0 := floorf((building.position.x + building.size.x * 0.16) / p) * p
	var x1 := floorf((building.position.x + building.size.x * 0.84) / p) * p
	var top_y := floorf((building.position.y + building.size.y * 0.46) / p) * p
	var pole_h := maxf(12.0, fy - top_y)
	for px_pole in [x0, x1 - p * 2.0]:
		canvas.draw_rect(Rect2(px_pole, top_y, p * 2.0, pole_h), bam_d)
		canvas.draw_rect(Rect2(px_pole, top_y, p, pole_h), bam_m)
		var ny := top_y + p * 4.0
		while ny < fy - p * 3.0:
			canvas.draw_rect(Rect2(px_pole, ny, p * 2.0, p), bam_h)
			ny += p * 6.0
	for frac in ([0.30, 0.66] if full_scaffold else [0.46]):
		var ry := floorf(lerpf(top_y, fy, frac) / p) * p
		canvas.draw_rect(Rect2(x0 - p, ry, (x1 - x0) + p * 2.0, p * 2.0), bam_d)
		canvas.draw_rect(Rect2(x0 - p, ry, (x1 - x0) + p * 2.0, p), bam_m)
		canvas.draw_rect(Rect2(x0 - p * 0.5, ry - p * 0.5, p * 3.0, p * 3.0), rope)
		canvas.draw_rect(Rect2(x1 - p * 2.5, ry - p * 0.5, p * 3.0, p * 3.0), rope)
	var spark_col := Color(0.98, 0.86, 0.48, a * 0.88)
	var cx := building.position.x + building.size.x * 0.5
	var count := 8 if full_scaffold else 5
	for i in count:
		var ang := TAU * float(i) / float(count) + (1.0 - a) * 0.55
		var dist := building.size.y * (0.20 + (1.0 - a) * 0.26)
		var rise := (1.0 - a) * 20.0
		var sp := Vector2(
			floorf((cx + cos(ang) * dist) / p) * p,
			floorf((fy - building.size.y * 0.36 + sin(ang) * dist * 0.45 - rise) / p) * p
		)
		canvas.draw_rect(Rect2(sp, Vector2(p, p)), spark_col)
		canvas.draw_rect(Rect2(sp - Vector2(p, 0.0), Vector2(p * 3.0, p)), Color(spark_col.r, spark_col.g, spark_col.b, a * 0.35))


func stone_lantern_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if solo_hall_mode or storehouse_sprite == null or recruit_sprite == null or not storehouse_sprite.visible or not recruit_sprite.visible:
		return out
	var house: Control = get_node_or_null("House")
	if house == null:
		return out
	var fy := floor_y()
	var left_lan_x := floorf(lerpf(storehouse_sprite.position.x + storehouse_sprite.size.x, house.position.x, 0.52) / 2.0) * 2.0
	var right_lan_x := floorf(lerpf(house.position.x + house.size.x, recruit_sprite.position.x, 0.48) / 2.0) * 2.0
	out.append(Rect2(left_lan_x - 16.0, fy - 34.0, 32.0, 44.0))
	out.append(Rect2(right_lan_x - 16.0, fy - 34.0, 32.0, 44.0))
	return out


func tsukubai_rect() -> Rect2:
	if solo_hall_mode or storehouse_sprite == null or not storehouse_sprite.visible:
		return Rect2()
	var house: Control = get_node_or_null("House")
	if house == null:
		return Rect2()
	var fy := floor_y()
	var left_lan_x := floorf(lerpf(storehouse_sprite.position.x + storehouse_sprite.size.x, house.position.x, 0.52) / 2.0) * 2.0
	var bx := left_lan_x - 36.0
	return Rect2(bx - 16.0, fy - 12.0, 34.0, 28.0)


func hit_courtyard_prop(pos: Vector2) -> String:
	if solo_hall_mode:
		return ""
	if tsukubai_rect().has_point(pos):
		return "tsukubai"
	var lrects := stone_lantern_rects()
	for i in lrects.size():
		if lrects[i].has_point(pos):
			return "lantern_%d" % i
	return ""


func trigger_courtyard_prop(prop: String) -> void:
	if prop == "lantern_0":
		_lantern_pulse[0] = 1.0 if motion_enabled else 0.0
	elif prop == "lantern_1":
		_lantern_pulse[1] = 1.0 if motion_enabled else 0.0
	elif prop == "tsukubai":
		_basin_ripple = 1.0 if motion_enabled else 0.0
	_request_redraw()


func _draw_stone_lantern(base: Vector2, lantern_lit: float, night_air: float, dark: float, moss_c: Color, pulse := 0.0) -> void:
	var x := floorf(base.x / 2.0) * 2.0
	var y := floorf(base.y / 2.0) * 2.0
	var ink := Color("38342e").darkened(dark * 0.38)
	var st_dk := Color("595650").darkened(dark * 0.40)
	var st_md := Color("7d7870").darkened(dark * 0.36)
	var st_hi := Color("a8a296").darkened(dark * 0.32)
	var eff_lit := maxf(lantern_lit, pulse * 0.92)
	if (lantern_lit > 0.08 and night_air > 0.04) or pulse > 0.04:
		var pool_a := maxf(lantern_lit * night_air * 0.82, pulse * 0.65)
		_draw_ground_light_pool(Vector2(x, y + 4.0), 36.0 + pulse * 10.0, 10.0 + pulse * 3.0, pool_a)
	if pulse > 0.02:
		draw_circle(Vector2(x, y - 23.0), 14.0 + (1.0 - pulse) * 8.0, Color(1.0, 0.88, 0.48, pulse * 0.36))
	draw_rect(Rect2(x - 12.0, y + 2.0, 24.0, 4.0), Color(0.06, 0.04, 0.03, 0.36))
	draw_rect(Rect2(x - 10.0, y - 4.0, 20.0, 6.0), ink)
	draw_rect(Rect2(x - 8.0, y - 2.0, 16.0, 4.0), st_md)
	draw_rect(Rect2(x - 4.0, y - 18.0, 8.0, 14.0), ink)
	draw_rect(Rect2(x - 2.0, y - 18.0, 4.0, 14.0), st_md)
	draw_rect(Rect2(x - 2.0, y - 16.0, 2.0, 10.0), st_hi)
	draw_rect(Rect2(x - 8.0, y - 28.0, 16.0, 10.0), ink)
	draw_rect(Rect2(x - 6.0, y - 26.0, 12.0, 8.0), st_dk)
	var fire_c := Color("ffdb78") if eff_lit > 0.10 else Color("dfd5be").darkened(dark * 0.38)
	var core_c := Color("fff7d4") if eff_lit > 0.10 else Color("eee6d2").darkened(dark * 0.38)
	draw_rect(Rect2(x - 4.0, y - 26.0, 8.0, 6.0), fire_c)
	draw_rect(Rect2(x - 2.0, y - 24.0, 4.0, 4.0), core_c)
	draw_rect(Rect2(x - 14.0, y - 34.0, 28.0, 6.0), ink)
	draw_rect(Rect2(x - 12.0, y - 32.0, 24.0, 4.0), st_md)
	draw_rect(Rect2(x - 8.0, y - 36.0, 16.0, 4.0), ink)
	draw_rect(Rect2(x - 6.0, y - 34.0, 12.0, 4.0), st_hi)
	draw_rect(Rect2(x - 2.0, y - 38.0, 4.0, 4.0), st_hi)
	draw_rect(Rect2(x + 4.0, y - 34.0, 6.0, 2.0), moss_c)


func _draw_tsukubai_basin(base: Vector2, dark: float, moss_c: Color) -> void:
	var x := floorf(base.x / 2.0) * 2.0
	var y := floorf(base.y / 2.0) * 2.0
	var ink := Color("36332d").darkened(dark * 0.38)
	var st_md := Color("736e66").darkened(dark * 0.38)
	var st_hi := Color("9c968c").darkened(dark * 0.34)
	var bam := Color("697d48").darkened(dark * 0.42)
	var water := Color("7fa8b8").darkened(dark * 0.35)
	draw_rect(Rect2(x - 14.0, y + 2.0, 28.0, 4.0), Color(0.06, 0.04, 0.03, 0.32))
	draw_rect(Rect2(x - 12.0, y - 10.0, 24.0, 12.0), ink)
	draw_rect(Rect2(x - 10.0, y - 8.0, 20.0, 8.0), st_md)
	draw_rect(Rect2(x - 8.0, y - 8.0, 16.0, 2.0), st_hi)
	draw_rect(Rect2(x - 6.0, y - 8.0, 12.0, 4.0), water)
	var glint := 0.55 + 0.45 * sin(elapsed * 3.4) if motion_enabled else 0.75
	draw_rect(Rect2(x - 2.0, y - 8.0, 4.0, 2.0), Color(0.90, 0.97, 1.0, glint * 0.75))
	draw_rect(Rect2(x - 10.0, y - 2.0, 6.0, 2.0), moss_c)
	draw_rect(Rect2(x + 10.0, y - 20.0, 4.0, 18.0), ink)
	draw_rect(Rect2(x + 11.0, y - 19.0, 2.0, 16.0), bam)
	draw_rect(Rect2(x + 2.0, y - 16.0, 10.0, 4.0), ink)
	draw_rect(Rect2(x + 3.0, y - 15.0, 8.0, 2.0), bam.lightened(0.14))
	var drop_y := y - 12.0 + fposmod(elapsed * 18.0, 6.0) if motion_enabled else y - 10.0
	draw_rect(Rect2(x + 2.0, floorf(drop_y / 2.0) * 2.0, 2.0, 2.0), Color(0.84, 0.95, 1.0, 0.85))
	if _basin_ripple > 0.02:
		var prog := 1.0 - _basin_ripple
		var rw := floorf(6.0 + prog * 14.0)
		draw_rect(Rect2(x - rw * 0.5, y - 8.0, rw, 2.0), Color(0.88, 0.97, 1.0, _basin_ripple * 0.88))
		var sp_y := floorf(y - 10.0 - sin(prog * PI) * 8.0)
		draw_rect(Rect2(x - 4.0 - prog * 4.0, sp_y, 2.0, 2.0), Color(0.88, 0.97, 1.0, _basin_ripple * 0.80))
		draw_rect(Rect2(x + 4.0 + prog * 4.0, sp_y, 2.0, 2.0), Color(0.88, 0.97, 1.0, _basin_ripple * 0.80))


func blueprint_mat_rect() -> Rect2:
	var house: Control = get_node_or_null("House")
	if house == null or size.x < 40.0 or size.y < 40.0:
		return Rect2()
	var fy := floor_y()
	var mat_w := minf(size.x - 462.0, maxf(house.size.x + 128.0, 464.0))
	var mat_h := clampf(house.size.y + 118.0, 320.0, size.y - 124.0)
	var mx := floorf((center_x() - mat_w * 0.5) / 2.0) * 2.0
	var my := floorf(clampf(fy - mat_h + 46.0, 58.0, size.y - mat_h - 62.0) / 2.0) * 2.0
	return Rect2(mx, my, mat_w, mat_h)


func _draw_blueprint_mat(house: Control, fy: float) -> void:
	# Indigo architectural cyanotype drafting sheet ("靛青普请图") pinned with four brass tacks
	var mr := blueprint_mat_rect()
	if mr.size.x <= 1.0 or mr.size.y <= 1.0:
		return
	draw_rect(Rect2(mr.position + Vector2(0.0, 6.0), mr.size), Color(0.03, 0.05, 0.09, 0.42))
	draw_rect(mr, Color("13243b"))
	draw_rect(mr.grow(-4.0), Color("193152"))
	draw_rect(Rect2(mr.position.x + 4.0, mr.position.y, mr.size.x - 8.0, 1.5), Color(0.70, 0.88, 1.0, 0.25))
	var inner := mr.grow(-12.0)
	var gx := inner.position.x
	var gi := 0
	while gx <= inner.end.x:
		var a := 0.16 if gi % 2 == 0 else 0.07
		draw_line(Vector2(gx, inner.position.y), Vector2(gx, inner.end.y), Color(0.68, 0.90, 1.0, a), 1.0)
		gx += 16.0
		gi += 1
	var gy := inner.position.y
	var gj := 0
	while gy <= inner.end.y:
		var a := 0.16 if gj % 2 == 0 else 0.07
		draw_line(Vector2(inner.position.x, gy), Vector2(inner.end.x, gy), Color(0.68, 0.90, 1.0, a), 1.0)
		gy += 16.0
		gj += 1
	for corner in [
		Vector2(mr.position.x + 6.0, mr.position.y + 6.0),
		Vector2(mr.end.x - 9.0, mr.position.y + 6.0),
		Vector2(mr.position.x + 6.0, mr.end.y - 9.0),
		Vector2(mr.end.x - 9.0, mr.end.y - 9.0),
	]:
		draw_rect(Rect2(corner, Vector2(3.0, 3.0)), Color("d9ad52"))
	draw_line(Vector2(inner.position.x + 12.0, fy), Vector2(inner.end.x - 12.0, fy), Color(0.76, 0.93, 1.0, 0.56), 1.5)


func _draw_blueprint_annotations(ov: Control, house: Control, fy: float) -> void:
	var line_c := Color(0.80, 0.95, 1.0, 0.72)
	var hr := Rect2(house.position, house.size)
	var mr := blueprint_mat_rect()
	var mx := mr.position.x
	var my := mr.position.y
	var mat_w := mr.size.x
	var mat_h := mr.size.y
	# Subtle folded parchment crease shadow across the blueprint mat
	ov.draw_line(Vector2(mx + 12.0, my + mat_h * 0.5), Vector2(mx + mat_w - 12.0, my + mat_h * 0.5), Color(0.05, 0.11, 0.22, 0.32), 2.0)
	# Vertical dashed architectural symmetry centerline
	var cy_dash := my + 34.0
	while cy_dash < fy + 10.0:
		ov.draw_line(Vector2(center_x(), cy_dash), Vector2(center_x(), minf(fy + 10.0, cy_dash + 8.0)), Color(0.76, 0.92, 1.0, 0.32), 1.0)
		cy_dash += 14.0
	var top_y := hr.position.y + hr.size.y * 0.14
	var left_x := hr.position.x + hr.size.x * 0.08
	var right_x := hr.end.x - hr.size.x * 0.08
	var rx := left_x - 16.0
	ov.draw_line(Vector2(rx, top_y), Vector2(rx, fy), line_c, 1.0)
	ov.draw_line(Vector2(rx - 4.0, top_y), Vector2(rx + 6.0, top_y), line_c, 1.0)
	ov.draw_line(Vector2(rx - 4.0, fy), Vector2(rx + 6.0, fy), line_c, 1.0)
	var by := fy + 16.0
	ov.draw_line(Vector2(left_x, by), Vector2(right_x, by), line_c, 1.0)
	ov.draw_line(Vector2(left_x, by - 4.0), Vector2(left_x, by + 4.0), line_c, 1.0)
	ov.draw_line(Vector2(right_x, by - 4.0), Vector2(right_x, by + 4.0), line_c, 1.0)
	# Vermilion master-carpenter revision dots ("朱笔注点") highlighting elevated upper eaves when previewing next tier!
	if preview_level > level:
		var verm := Color(0.95, 0.38, 0.28, 0.90)
		for pt in [Vector2(hr.position.x + hr.size.x * 0.26, hr.position.y + hr.size.y * 0.26), Vector2(hr.position.x + hr.size.x * 0.74, hr.position.y + hr.size.y * 0.26)]:
			ov.draw_circle(pt, 5.0, Color(0.95, 0.38, 0.28, 0.24))
			ov.draw_circle(pt, 2.5, verm)
	var fnt: Font = preload("res://scripts/views/typography.gd").CAPTION
	var shown := _display_level()
	var stamp := "普请蓝图 · %s (Lv.%d)" % [ProceduralBuildings.stage_name(shown), shown]
	ov.draw_string(fnt, Vector2(mx + 20.0, my + 26.0), stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.88, 0.96, 1.0, 0.94))
	var scale_txt := "尺规 1:100 · 重檐对比" if preview_level > level else "尺规 1:100"
	var stw := fnt.get_string_size(scale_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	ov.draw_string(fnt, Vector2(mx + mat_w - stw - 20.0, my + 26.0), scale_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.74, 0.89, 0.98, 0.78))
