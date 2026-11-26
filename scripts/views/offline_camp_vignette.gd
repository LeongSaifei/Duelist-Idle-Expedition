extends Control
## Full-bleed living 16-bit Edo campfire postcard ("归营围炉") for the Offline Receipt.
## Mirrors real-time sky/dusk/night/season/snow, actual Camp HQ tier silhouette,
## YOUR actual party heroes warming around the hearth, a dynamic loot cart or steaming tea kettle,
## interactive fire-stoking sparks & hero greetings, and an Ukiyo-e woodblock title cartouche ("题签").

signal drag_requested
signal stoke_requested

const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const UI = preload("res://scripts/views/ui_theme.gd")

const REACTION_PREFERRED := [
	"attack1", "attack", "cast", "block", "parry", "heal", "drink", "flagplant", "toss",
]

var daylight := Vector3(0.18, 0.55, 0.0)
var season := 0
var camp_level := 1
var snow_depth := 0.0
var weather_id := 0
var journey_day := 1
var has_rewards := true
var has_rare_loot := false
var loot_count := 0
var motion_enabled := true
var elapsed := 0.0

var _library: RefCounted
var _party_visuals: Array[String] = []
var _actors_host: Control
var _actor_nodes: Array[Control] = []
var _actor_hops: Array[float] = [0.0, 0.0, 0.0]
var _actor_rects: Array[Rect2] = [Rect2(), Rect2(), Rect2()]
var _fg_layer: Control
var _cartouche: PanelContainer
var _cartouche_stamp: Label
var _cartouche_text: Label

var _fire_pos := Vector2.ZERO
var _fire_stoke := 0.0
var _burst_sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_MOVE
	_rng.seed = 20261127

	_actors_host = Control.new()
	_actors_host.name = "CampfireParty"
	_actors_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_actors_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actors_host.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_actors_host)

	for i in 3:
		var preview: Control = PixelActor.new()
		preview.name = "CampfireHero%d" % i
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview.clip_contents = false
		preview.preserve_relative_size = false
		preview.focus_idle_camera = true
		preview.keep_idle_scale = true
		preview.max_display_size = Vector2(54, 42)
		preview.ground_ratio = 0.90
		preview.scale_step = 0.5
		preview.visible = false
		preview.actor.animation_finished.connect(_on_actor_anim_finished.bind(preview))
		_actors_host.add_child(preview)
		_actor_nodes.append(preview)

	_fg_layer = Control.new()
	_fg_layer.name = "AtmosphereForeground"
	_fg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fg_layer.draw.connect(_draw_foreground)
	add_child(_fg_layer)

	_build_cartouche()

	resized.connect(_layout_party)
	visibility_changed.connect(_sync_process)
	get_window().visibility_changed.connect(_sync_process)
	_sync_process()


func _build_cartouche() -> void:
	# Authentic Ukiyo-e woodblock title slip ("浮世绘题签") tucked in upper-left sky
	_cartouche = PanelContainer.new()
	_cartouche.name = "WoodblockCartouche"
	_cartouche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartouche.position = Vector2(14.0, 10.0)
	var slip := StyleBoxFlat.new()
	slip.bg_color = Color("f6efe0f0")
	slip.border_color = Color("a83b2b68")
	slip.set_border_width_all(1)
	slip.set_corner_radius_all(1)
	slip.shadow_color = Color(0.08, 0.05, 0.03, 0.26)
	slip.shadow_size = 4
	slip.shadow_offset = Vector2(0, 2)
	slip.content_margin_left = 5.0
	slip.content_margin_right = 9.0
	slip.content_margin_top = 3.0
	slip.content_margin_bottom = 3.0
	_cartouche.add_theme_stylebox_override("panel", slip)
	add_child(_cartouche)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	_cartouche.add_child(row)

	# Tiny vermilion square Hanko stamp ("归")
	_cartouche_stamp = Label.new()
	_cartouche_stamp.name = "HankoStamp"
	_cartouche_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartouche_stamp.text = "归"
	_cartouche_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartouche_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cartouche_stamp.custom_minimum_size = Vector2(18, 18)
	_cartouche_stamp.add_theme_font_size_override("font_size", 11)
	_cartouche_stamp.add_theme_color_override("font_color", Color("faf2e1"))
	var stamp_bg := StyleBoxFlat.new()
	stamp_bg.bg_color = Color("a83b2b")
	stamp_bg.set_border_width_all(0)
	stamp_bg.set_corner_radius_all(1)
	stamp_bg.content_margin_left = 2.0
	stamp_bg.content_margin_right = 2.0
	stamp_bg.content_margin_top = 0.0
	stamp_bg.content_margin_bottom = 0.0
	_cartouche_stamp.add_theme_stylebox_override("normal", stamp_bg)
	row.add_child(_cartouche_stamp)

	_cartouche_text = Label.new()
	_cartouche_text.name = "CartoucheText"
	_cartouche_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartouche_text.add_theme_font_size_override("font_size", 12)
	_cartouche_text.add_theme_color_override("font_color", Color("342920"))
	row.add_child(_cartouche_text)
	_refresh_cartouche_text()


func _refresh_cartouche_text() -> void:
	if not is_instance_valid(_cartouche_text):
		return
	var season_ch: String = ["春", "夏", "秋", "冬"][clampi(season, 0, 3)]
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var phase_ch := "夜" if dark >= 0.45 else ("暮" if dusk >= 0.30 else ("雪" if snow_depth > 0.35 or season == 3 else "昼"))
	if season == 3 and snow_depth > 0.25 and dark < 0.45:
		phase_ch = "雪"
	elif season == 0 and dark < 0.25 and dusk < 0.30:
		phase_ch = "晓"
	_cartouche_text.text = "%s%s归营 · 第 %d 日" % [season_ch, phase_ch, maxi(1, journey_day)]


func set_camp_context(new_daylight: Vector3, new_season: int, new_level: int, new_snow := 0.0, new_weather := 0) -> void:
	daylight = new_daylight
	season = clampi(new_season, 0, 3)
	camp_level = clampi(new_level, 1, 39)
	snow_depth = clampf(new_snow, 0.0, 1.0)
	weather_id = new_weather
	_refresh_cartouche_text()
	_update_actor_lighting()
	_redraw_all()


func set_party_context(library: RefCounted, visuals: Array[String], new_day := 1) -> void:
	_library = library
	journey_day = maxi(1, new_day)
	_party_visuals.clear()
	for vid in visuals:
		var s := str(vid)
		if not s.is_empty() and _library != null and _library.entries.has(s):
			_party_visuals.append(s)
		if _party_visuals.size() >= 3:
			break
	for i in 3:
		var node: Control = _actor_nodes[i]
		if i < _party_visuals.size() and _library != null:
			node.visible = true
			node.set_visual(_library, _party_visuals[i])
			node.set_motion_enabled(motion_enabled)
		else:
			node.visible = false
	_refresh_cartouche_text()
	_layout_party()
	_update_actor_lighting()
	_redraw_all()


func set_loot_state(rewards_present: bool, rare_present := false, count := 0) -> void:
	has_rewards = rewards_present
	has_rare_loot = rare_present
	loot_count = count
	_redraw_all()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		_fire_stoke = 0.0
		_burst_sparks.clear()
		for i in 3:
			_actor_hops[i] = 0.0
	for node in _actor_nodes:
		if is_instance_valid(node):
			node.set_motion_enabled(enabled)
	_sync_process()
	_redraw_all()


func _sync_process() -> void:
	set_process(motion_enabled and is_visible_in_tree() and get_window().visible)


func _redraw_all() -> void:
	queue_redraw()
	if is_instance_valid(_fg_layer):
		_fg_layer.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var pos: Vector2 = event.position
		# Click near the campfire -> stoke the flames & release a burst of golden sparks!
		if _fire_pos != Vector2.ZERO and pos.distance_to(_fire_pos + Vector2(0, -6)) <= 28.0:
			_stoke_fire()
			accept_event()
			return
		# Click a party hero -> friendly hop / greeting!
		for i in _party_visuals.size():
			if _actor_rects[i].has_point(pos):
				_greet_hero(i)
				accept_event()
				return
		# Drag anywhere else on the sky/landscape to move the postcard window
		drag_requested.emit()
		accept_event()


func _stoke_fire() -> void:
	_fire_stoke = 1.0
	stoke_requested.emit()
	if motion_enabled:
		for _k in 11:
			_burst_sparks.append({
				"x": _fire_pos.x + _rng.randf_range(-10.0, 10.0),
				"y": _fire_pos.y - _rng.randf_range(4.0, 12.0),
				"vx": _rng.randf_range(-18.0, 18.0),
				"vy": _rng.randf_range(-58.0, -24.0),
				"age": 0.0,
				"life": _rng.randf_range(0.55, 1.05),
			})
	_redraw_all()


func _greet_hero(index: int) -> void:
	if index < 0 or index >= _actor_nodes.size() or not _actor_nodes[index].visible:
		return
	_actor_hops[index] = 1.0
	var node: Control = _actor_nodes[index]
	if motion_enabled and _library != null and index < _party_visuals.size():
		var frames: SpriteFrames = _library.frames(_party_visuals[index])
		if frames != null:
			for act in REACTION_PREFERRED:
				if frames.has_animation(StringName(act)):
					node.play_action(StringName(act))
					break
	_redraw_all()


func _on_actor_anim_finished(preview: Control) -> void:
	if _library == null or not is_instance_valid(preview):
		return
	var vid: String = preview.visual_id
	if not vid.is_empty():
		var idle: StringName = _library.default_action(vid)
		if preview.action != idle:
			preview.play_action(idle)


func _layout_party() -> void:
	var s := size
	if s.x < 60.0 or s.y < 40.0:
		return
	var p := 2.0
	var ground_y := _ground_y()
	var actor_h := 54.0
	var actor_w := 64.0
	# Hero 0: left of campfire facing right; Hero 1: right of campfire facing left; Hero 2: near HQ veranda
	var slots := [
		{"x": s.x * 0.21, "y": ground_y + 14.0, "flip": false},
		{"x": s.x * 0.41, "y": ground_y + 14.0, "flip": true},
		{"x": s.x * 0.82, "y": ground_y + 8.0, "flip": true},
	]
	for i in 3:
		var node: Control = _actor_nodes[i]
		if not is_instance_valid(node):
			continue
		var slot: Dictionary = slots[i]
		var hop_px := sin(_actor_hops[i] * PI) * 8.0 if _actor_hops[i] > 0.0 else 0.0
		var fx := floorf(float(slot.x) / p) * p
		var fy := floorf((float(slot.y) - hop_px) / p) * p
		node.size = Vector2(actor_w, actor_h)
		node.position = Vector2(fx - actor_w * 0.5, fy - actor_h * 0.90)
		node.actor.flip_h = bool(slot.flip)
		node.arrange()
		_actor_rects[i] = Rect2(fx - 18.0, fy - 42.0, 36.0, 44.0)


func _update_actor_lighting() -> void:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	# Warm hearth bounce keeps party heroes clearly readable even on midnight skies!
	for i in 3:
		var node: Control = _actor_nodes[i]
		if not is_instance_valid(node):
			continue
		var near_fire := 1.0 if i < 2 else 0.55
		var base := Color.WHITE.lerp(Color(1.06, 0.90, 0.78), dusk * 0.42)
		base = base.lerp(Color(0.76, 0.80, 0.92).lerp(Color(1.04, 0.88, 0.68), near_fire * 0.58), dark * 0.72)
		node.modulate = base


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	if _fire_stoke > 0.0:
		_fire_stoke = maxf(0.0, _fire_stoke - dt * 1.45)
	var hop_dirty := false
	for i in 3:
		if _actor_hops[i] > 0.0:
			_actor_hops[i] = maxf(0.0, _actor_hops[i] - dt * 2.8)
			hop_dirty = true
	if hop_dirty:
		_layout_party()
	var idx := _burst_sparks.size() - 1
	while idx >= 0:
		var sp: Dictionary = _burst_sparks[idx]
		sp.age = float(sp.age) + dt
		sp.x = float(sp.x) + float(sp.vx) * dt
		sp.y = float(sp.y) + float(sp.vy) * dt
		sp.vy = float(sp.vy) + 18.0 * dt
		if float(sp.age) >= float(sp.life):
			_burst_sparks.remove_at(idx)
		idx -= 1
	_redraw_all()


func _ground_y() -> float:
	var p := 2.0
	return floorf((size.y * 0.76) / p) * p


func _tint(col: Color, dark: float, dusk: float) -> Color:
	var out := col.lerp(col * Color(1.08, 0.82, 0.68), dusk * 0.68)
	out = out.lerp(out * Color(0.32, 0.41, 0.60) + Color(0.015, 0.025, 0.05), dark * 0.84)
	out.a = col.a
	return out


func _tier() -> int:
	if camp_level >= 30:
		return 4
	if camp_level >= 20:
		return 3
	if camp_level >= 10:
		return 2
	if camp_level >= 4:
		return 1
	return 0


func _draw() -> void:
	var s := size
	if s.x < 60.0 or s.y < 40.0:
		return
	var p := 2.0
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var t := elapsed if motion_enabled else 0.0
	var ground_y := _ground_y()
	var snow := clampf(snow_depth + (0.42 if season == 3 else 0.0), 0.0, 1.0)
	var tier := _tier()

	# 1. Stepped pixel sky bands synced to real-time season & luminous twilight
	var sky_top_day: Color = [Color("5c888d"), Color("42768a"), Color("6e6864"), Color("556d80")][season]
	var sky_mid_day: Color = [Color("88aaa3"), Color("6e9ca6"), Color("9f8b73"), Color("7e939f")][season]
	var sky_bot_day: Color = [Color("c8ccb4"), Color("aac6b5"), Color("d7be98"), Color("b6c1c6")][season]

	var sky_top := sky_top_day.lerp(Color("3c4461"), dusk * 0.85).lerp(Color("18243c"), dark * 0.92)
	var sky_mid := sky_mid_day.lerp(Color("7b5d68"), dusk * 0.82).lerp(Color("253754"), dark * 0.90)
	var sky_bot := sky_bot_day.lerp(Color("dc9358"), dusk * 0.84).lerp(Color("364a6a"), dark * 0.86)

	var bands := 16
	var band_h := maxf(p, ceilf(ground_y / float(bands) / p) * p)
	for b in bands:
		var tb := float(b) / float(bands - 1)
		var col := sky_top.lerp(sky_mid, tb * 2.0) if tb < 0.5 else sky_mid.lerp(sky_bot, (tb - 0.5) * 2.0)
		var y0 := float(b) * band_h
		var y1 := ground_y if b == bands - 1 else minf(ground_y, y0 + band_h)
		if y1 > y0:
			draw_rect(Rect2(0.0, y0, s.x, y1 - y0), col)

	# 2. Celestial body (crisp pixel moon + stars at night, soft sun + drifting clouds by day)
	if dark >= 0.42:
		var star_a := smoothstep(0.42, 0.82, dark) * 0.90
		var mx := floorf((s.x * 0.42) / p) * p
		var my := floorf((ground_y * 0.28) / p) * p
		for idx in 18:
			var fx := fposmod(sin(float(idx) * 23.7 + 1.1) * 43758.5, 1.0)
			var fy := fposmod(sin(float(idx) * 41.3 + 2.7) * 19381.4, 1.0)
			var sx := floorf((s.x * (0.06 + fx * 0.88)) / p) * p
			var sy := floorf((ground_y * (0.08 + fy * 0.52)) / p) * p
			if Vector2(sx - mx, sy - my).length() < 18.0:
				continue
			var tw := 0.55 + 0.45 * sin(t * 2.1 + float(idx) * 1.9) if motion_enabled else 0.84
			draw_rect(Rect2(sx, sy, p, p), Color(0.98, 0.96, 0.86, star_a * tw))
		draw_circle(Vector2(mx, my), 18.0, Color(0.95, 0.92, 0.78, star_a * 0.08))
		draw_circle(Vector2(mx, my), 11.0, Color(0.95, 0.92, 0.78, star_a * 0.14))
		draw_rect(Rect2(mx - 4.0, my - 6.0, 8.0, 12.0), Color(0.99, 0.95, 0.82, star_a))
		draw_rect(Rect2(mx - 6.0, my - 4.0, 12.0, 8.0), Color(0.99, 0.95, 0.82, star_a))
		draw_rect(Rect2(mx - 2.0, my - 4.0, 4.0, 4.0), Color(0.86, 0.81, 0.66, star_a * 0.60))
	else:
		var sun_a := clampf(1.0 - dark * 1.8, 0.0, 1.0)
		var sx := floorf((s.x * 0.42) / p) * p
		var sy := floorf((ground_y * (0.48 if dusk > 0.35 else 0.28)) / p) * p
		var sun_col := Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.78, 0.48), dusk)
		draw_circle(Vector2(sx, sy), 18.0, Color(sun_col.r, sun_col.g, sun_col.b, 0.09 * sun_a))
		draw_circle(Vector2(sx, sy), 11.0, Color(sun_col.r, sun_col.g, sun_col.b, 0.16 * sun_a))
		draw_rect(Rect2(sx - 6.0, sy - 4.0, 12.0, 8.0), Color(sun_col.r, sun_col.g, sun_col.b, 0.88 * sun_a))
		draw_rect(Rect2(sx - 4.0, sy - 6.0, 8.0, 12.0), Color(sun_col.r, sun_col.g, sun_col.b, 0.88 * sun_a))

	# Quiet drifting pixel clouds
	var cloud_c := Color("ece7d6").lerp(Color("e6a277"), dusk * 0.68).lerp(Color("334461"), dark * 0.85)
	cloud_c.a = 0.44 if dark < 0.45 else 0.28
	var drift := fposmod(t * 2.2, s.x + 80.0)
	for cl in [Vector2(0.28, 0.24), Vector2(0.78, 0.18)]:
		var cx := floorf((fposmod(s.x * cl.x + drift, s.x + 64.0) - 32.0) / p) * p
		var cy := floorf((ground_y * cl.y) / p) * p
		draw_rect(Rect2(cx + 4.0, cy, 18.0, p), cloud_c)
		draw_rect(Rect2(cx, cy + p, 26.0, p), cloud_c)
		draw_rect(Rect2(cx + 2.0, cy + p * 2.0, 20.0, p), Color(cloud_c.r, cloud_c.g, cloud_c.b, cloud_c.a * 0.70))

	# 3. Borderless atmospheric Mount Fuji & layered cedar ridge
	var fuji_c := sky_bot.lerp(_tint(Color("5b707d"), dark, dusk), 0.44)
	var fuji_snow := sky_bot.lerp(_tint(Color("ebeef0"), dark, dusk), 0.74)
	var fx := floorf((s.x * 0.34) / p) * p
	var fh := minf(ground_y * 0.56, 54.0)
	var rows := int(fh / p)
	for r in rows:
		var frac := float(r) / float(maxi(1, rows))
		var half_w := floorf((4.0 + frac * frac * 78.0 + frac * 22.0) / p) * p
		var ry := ground_y - fh + float(r) * p
		draw_rect(Rect2(fx - half_w, ry, half_w * 2.0, p), fuji_c)
		if frac < 0.30:
			var sw := maxf(p * 2.0, half_w * (0.85 if frac < 0.20 else 0.55))
			draw_rect(Rect2(fx - sw, ry, sw * 2.0, p), fuji_snow)

	var ridge_c := sky_bot.lerp(_tint(Color("3f534a"), dark, dusk), 0.58)
	var rx := 0.0
	while rx < s.x:
		var u := rx / maxf(s.x, 1.0)
		var rh := floorf((14.0 + sin(u * TAU * 1.9 + 0.5) * 7.0 + cos(u * TAU * 4.3) * 3.0) / p) * p
		draw_rect(Rect2(rx, ground_y - rh, p, rh), ridge_c)
		rx += p

	# 4. Ground plane: seasonal meadow grass + warm packed courtyard gravel + stepping stones
	var grass_day: Color = [Color("647b50"), Color("4f6c44"), Color("866d46"), Color("778489")][season]
	var grass_c := _tint(grass_day, dark, dusk)
	var earth_top := _tint(Color("8a775d"), dark, dusk)
	var earth_bot := _tint(Color("685844"), dark, dusk)
	if snow > 0.12:
		var snow_g := _tint(Color("dde6ec"), dark, dusk)
		grass_c = grass_c.lerp(snow_g, snow * 0.80)
		earth_top = earth_top.lerp(snow_g.darkened(0.06), snow * 0.68)
		earth_bot = earth_bot.lerp(snow_g.darkened(0.14), snow * 0.54)
	draw_rect(Rect2(0.0, ground_y - 2.0, s.x, 6.0), grass_c)
	draw_rect(Rect2(0.0, ground_y + 4.0, s.x, maxf(4.0, (s.y - ground_y) * 0.45)), earth_top)
	draw_rect(Rect2(0.0, ground_y + 4.0 + maxf(4.0, (s.y - ground_y) * 0.45), s.x, s.y), earth_bot)

	# Quiet stepping flagstones leading between HQ and hearth
	var stone_p := _tint(Color("a39782"), dark, dusk)
	for st in [0.47, 0.52, 0.57, 0.62]:
		var sx := floorf((s.x * st) / p) * p
		draw_rect(Rect2(sx, ground_y + 10.0, 10.0, 4.0), Color(stone_p.r, stone_p.g, stone_p.b, 0.55))

	# 5. Your Actual Camp Headquarters Silhouette (right-of-center focal anchor) + Chimney Smoke
	var hq_cx := floorf((s.x * 0.68) / p) * p
	_draw_hq_silhouette(hq_cx, ground_y + 2.0, tier, dark, dusk, snow, t)

	# 6. Dynamic Supply Handcart (brimming with loot when has_rewards) OR Quiet Steaming Kettle
	var fire_x := floorf((s.x * 0.315) / p) * p
	var fire_y := ground_y + 12.0
	_fire_pos = Vector2(fire_x, fire_y)
	if has_rewards:
		_draw_loot_cart(floorf((s.x * 0.51) / p) * p, ground_y + 12.0, dark, dusk, t)

	# 7. Campfire hearth, organic radial firelight & Hero contact shadows (drawn beneath PixelActors!)
	_draw_campfire(fire_x, fire_y, dark, dusk, t)
	if not has_rewards:
		_draw_tea_kettle(fire_x, fire_y, dark, dusk, t)
	_draw_party_shadows(s, ground_y, dark, dusk)


func _draw_party_shadows(s: Vector2, ground_y: float, _dark: float, _dusk: float) -> void:
	var slots := [
		Vector2(s.x * 0.21, ground_y + 14.0),
		Vector2(s.x * 0.41, ground_y + 14.0),
		Vector2(s.x * 0.82, ground_y + 8.0),
	]
	for i in _party_visuals.size():
		if i >= slots.size():
			break
		var pos: Vector2 = slots[i]
		# Clean soft ground contact ellipse beneath each hero's feet
		var pts := PackedVector2Array()
		for k in 16:
			var ang := TAU * float(k) / 16.0
			pts.append(Vector2(pos.x + cos(ang) * 11.0, pos.y + 0.5 + sin(ang) * 3.0))
		draw_colored_polygon(pts, Color(0.06, 0.04, 0.03, 0.26))


func _draw_loot_cart(cx: float, gy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var wood_d := _tint(Color("523824"), dark * 0.7, dusk * 0.5)
	var wood_m := _tint(Color("7d5939"), dark * 0.7, dusk * 0.5)
	var iron_c := _tint(Color("5b6773"), dark * 0.7, dusk * 0.5)
	var gold_d := Color("b8832c").lerp(_tint(Color("b8832c"), dark, dusk), 0.35)
	var gold_h := Color("f5d26a")
	var sack_c := _tint(Color("cbb58b"), dark * 0.7, dusk * 0.5)

	# Ground shadow
	draw_rect(Rect2(cx - 18.0, gy + 2.0, 36.0, 4.0), Color(0.08, 0.05, 0.03, 0.30))

	# Stacked timber logs & reed treasure crate inside wooden handcart
	draw_rect(Rect2(cx - 14.0, gy - 14.0, 12.0, 6.0), wood_m)
	draw_rect(Rect2(cx - 12.0, gy - 16.0, 10.0, 4.0), wood_m.lightened(0.14))
	# Tied supply sack & gleaming gold coin pile
	draw_rect(Rect2(cx - 2.0, gy - 16.0, 10.0, 8.0), sack_c)
	draw_rect(Rect2(cx, gy - 18.0, 6.0, 2.0), wood_d)
	draw_rect(Rect2(cx + 4.0, gy - 14.0, 10.0, 6.0), gold_d)
	draw_rect(Rect2(cx + 6.0, gy - 16.0, 6.0, 4.0), gold_h)

	# Optional rare celadon star-crystal gleam when metals/rare loot is present
	if has_rare_loot:
		var pulse := 0.72 + 0.28 * sin(t * 3.6) if motion_enabled else 0.90
		draw_rect(Rect2(cx + 8.0, gy - 20.0, 4.0, 6.0), Color(0.50, 0.92, 0.88, pulse))
		draw_rect(Rect2(cx + 10.0, gy - 22.0, 2.0, 2.0), Color(0.92, 1.0, 0.98, pulse))

	# Wooden handcart frame & spoked wheel
	draw_rect(Rect2(cx - 16.0, gy - 10.0, 32.0, 8.0), wood_m)
	draw_rect(Rect2(cx - 16.0, gy - 10.0, 32.0, 2.0), wood_d)
	draw_rect(Rect2(cx - 16.0, gy - 4.0, 32.0, 2.0), wood_d)
	draw_rect(Rect2(cx - 22.0, gy - 8.0, 6.0, 2.0), wood_d)
	# Wheel
	draw_rect(Rect2(cx - 6.0, gy - 4.0, 10.0, 8.0), wood_d)
	draw_rect(Rect2(cx - 4.0, gy - 2.0, 6.0, 4.0), iron_c)
	draw_rect(Rect2(cx - 2.0, gy, 2.0, 2.0), gold_h)

	# Intermittent quiet 2px glint on gold pile
	var glint := sin(t * 2.8) if motion_enabled else 0.9
	if glint > 0.55:
		draw_rect(Rect2(cx + 8.0, gy - 16.0, p, p), Color(1.0, 0.98, 0.84, (glint - 0.55) * 2.0))


func _draw_tea_kettle(fx: float, fy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var iron := _tint(Color("343940"), dark * 0.5, dusk * 0.4)
	var pole := _tint(Color("4e3622"), dark * 0.6, dusk * 0.5)
	# Rustic wooden tripod + hanging iron tetsubin kettle
	draw_line(Vector2(fx - 12.0, fy + 2.0), Vector2(fx, fy - 22.0), pole, 2.0)
	draw_line(Vector2(fx + 12.0, fy + 2.0), Vector2(fx, fy - 22.0), pole, 2.0)
	draw_rect(Rect2(fx - 1.0, fy - 20.0, 2.0, 8.0), iron)
	draw_rect(Rect2(fx - 5.0, fy - 14.0, 10.0, 6.0), iron)
	draw_rect(Rect2(fx - 3.0, fy - 16.0, 6.0, 2.0), iron.lightened(0.18))
	# Gentle curling kettle steam wisps
	for i in 3:
		var ph := fposmod(t * 0.28 + float(i) * 0.33, 1.0)
		var sx := floorf((fx + sin(ph * 5.0 + float(i)) * 4.0) / p) * p
		var sy := floorf((fy - 18.0 - ph * 18.0) / p) * p
		draw_rect(Rect2(sx, sy, p, p), Color(0.95, 0.94, 0.90, sin(ph * PI) * 0.45))


func _draw_hq_silhouette(cx: float, gy: float, tier: int, dark: float, dusk: float, snow: float, t: float) -> void:
	var p := 2.0
	var tile_d := _tint(Color("333a42"), dark, dusk)
	var tile_m := _tint(Color("4b535d"), dark, dusk)
	var tile_h := _tint(Color("6d7682"), dark, dusk)
	var thatch_d := _tint(Color("6b5239"), dark, dusk)
	var thatch_m := _tint(Color("8c6d4c"), dark, dusk)
	var wood_d := _tint(Color("4e3927"), dark, dusk)
	var wood_m := _tint(Color("6e523a"), dark, dusk)
	var wall_c := _tint(Color("dfd4be"), dark, dusk)
	var stone_c := _tint(Color("66625a"), dark, dusk)
	var snow_c := _tint(Color("e8eff3"), dark, dusk)

	var win_lit := clampf(maxf(dark * 1.15, dusk * 0.85), 0.25, 1.0)
	var win_col := Color("f5cf73").lerp(Color("ffdf8e"), 0.5 + 0.5 * sin(t * 2.4) if motion_enabled else 0.5)
	win_col = _tint(Color("c9b998"), dark, dusk).lerp(win_col, win_lit)

	var body_w := 60.0 + float(tier) * 8.0
	var body_h := 22.0 + float(mini(tier, 2)) * 2.0
	var bx := floorf((cx - body_w * 0.5) / p) * p
	var by := gy - body_h

	draw_rect(Rect2(bx - 4.0, gy, body_w + 8.0, 4.0), Color(0.08, 0.05, 0.03, 0.28))
	if win_lit > 0.35:
		draw_rect(Rect2(cx - 22.0, gy + 2.0, 44.0, 2.0), Color(1.0, 0.78, 0.38, win_lit * 0.16))
		draw_rect(Rect2(cx - 12.0, gy + 2.0, 24.0, 4.0), Color(1.0, 0.80, 0.40, win_lit * 0.14))

	draw_rect(Rect2(bx, gy - 4.0, body_w, 4.0), stone_c)
	draw_rect(Rect2(bx + 2.0, by, body_w - 4.0, body_h - 4.0), wall_c if tier >= 1 else wood_m)
	for px_off in [2.0, body_w - 6.0, body_w * 0.34, body_w * 0.66 - 4.0]:
		draw_rect(Rect2(bx + floorf(px_off / p) * p, by, 4.0, body_h - 4.0), wood_d)

	var door_w := 14.0
	var door_h := 12.0
	draw_rect(Rect2(cx - door_w * 0.5, gy - 4.0 - door_h, door_w, door_h), wood_d)
	draw_rect(Rect2(cx - door_w * 0.5 + 2.0, gy - 2.0 - door_h, door_w - 4.0, door_h - 2.0), win_col)
	draw_rect(Rect2(cx - 1.0, gy - 2.0 - door_h, 2.0, door_h - 2.0), wood_d)
	var noren_c := _tint(Color("9c3b2c") if tier >= 2 else Color("34495e"), dark, dusk)
	draw_rect(Rect2(cx - 6.0, gy - 4.0 - door_h, 12.0, 4.0), noren_c)
	draw_rect(Rect2(bx + 8.0, gy - 12.0, 8.0, 6.0), win_col)
	draw_rect(Rect2(bx + body_w - 16.0, gy - 12.0, 8.0, 6.0), win_col)

	var roof_d := thatch_d if tier == 0 else tile_d
	var roof_m := thatch_m if tier == 0 else tile_m
	var roof_h := 14.0
	for r in int(roof_h / p):
		var inset := float(r) * 3.0
		var rw := maxf(18.0, (body_w + 14.0) - inset * 2.0)
		var rx := floorf((cx - rw * 0.5) / p) * p
		var ry := by + 2.0 - float(r) * p
		draw_rect(Rect2(rx, ry, rw, p), roof_d if r == 0 or r == int(roof_h / p) - 1 else roof_m)
		if snow > 0.16 and r >= int(roof_h / p) - 2:
			draw_rect(Rect2(rx + 2.0, ry, maxf(4.0, rw - 4.0), p), Color(snow_c.r, snow_c.g, snow_c.b, clampf(snow * 0.92, 0.0, 0.92)))

	var smoke_y := by - roof_h - 2.0
	if tier >= 2:
		var uw := body_w * 0.50
		var uh := 12.0
		var uy := by - roof_h - uh + 4.0
		draw_rect(Rect2(cx - uw * 0.5, uy, uw, uh), wall_c)
		draw_rect(Rect2(cx - 8.0, uy + 2.0, 16.0, 6.0), win_col)
		var ur_rows := 6
		for r in ur_rows:
			var rw := maxf(12.0, (uw + 12.0) - float(r) * 5.0)
			var ry := uy + 2.0 - float(r) * p
			draw_rect(Rect2(floorf((cx - rw * 0.5) / p) * p, ry, rw, p), tile_d if r == 0 else (tile_h if r == ur_rows - 1 else tile_m))
			if snow > 0.16 and r >= ur_rows - 2:
				draw_rect(Rect2(floorf((cx - rw * 0.5) / p) * p + 2.0, ry, maxf(4.0, rw - 4.0), p), snow_c)
		var peak_y := uy - float(ur_rows - 1) * p
		if tier >= 3:
			var gold := _tint(Color("d9ad52"), dark * 0.5, dusk * 0.5)
			draw_rect(Rect2(cx - 10.0, peak_y - 2.0, 4.0, 4.0), gold)
			draw_rect(Rect2(cx + 6.0, peak_y - 2.0, 4.0, 4.0), gold)
		smoke_y = peak_y - 2.0

	var smoke_c := Color(0.92, 0.89, 0.82) if dark < 0.5 else Color(0.68, 0.75, 0.86)
	for i in 4:
		var ph := fposmod(t * 0.14 + float(i) * 0.25, 1.0)
		var sx := floorf((cx + 12.0 + ph * 14.0 + sin(ph * 4.5 + float(i)) * 3.0) / p) * p
		var sy := floorf((smoke_y - ph * 24.0) / p) * p
		var a := sin(ph * PI) * 0.30
		draw_rect(Rect2(sx, sy, p * 2.0 if ph > 0.4 else p, p), Color(smoke_c.r, smoke_c.g, smoke_c.b, a))


func _draw_campfire(fx: float, fy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var flick := 0.88 + 0.12 * sin(t * 7.2) + 0.06 * cos(t * 11.5) if motion_enabled else 0.96
	var boost := 1.0 + _fire_stoke * 0.48
	var warm_boost := lerpf(0.62, 1.0, maxf(dark, dusk * 0.7)) * boost

	# Wide organic radial firelight pool wrapping both campfire & nearby party heroes
	for ring in [Vector3(56.0, 13.0, 0.07), Vector3(36.0, 9.0, 0.12), Vector3(18.0, 5.5, 0.20)]:
		var pts := PackedVector2Array()
		for k in 20:
			var ang := TAU * float(k) / 20.0
			pts.append(Vector2(fx + cos(ang) * ring.x, fy + 1.0 + sin(ang) * ring.y))
		draw_colored_polygon(pts, Color(1.0, 0.72, 0.28, minf(0.45, ring.z * warm_boost * flick)))
	for hring in [Vector2(24.0, 0.08), Vector2(13.0, 0.14)]:
		draw_circle(Vector2(fx, fy - 5.0), hring.x, Color(1.0, 0.74, 0.30, minf(0.45, hring.y * warm_boost * flick)))

	var stone := _tint(Color("5d574f"), dark * 0.6, dusk * 0.5)
	var log_c := _tint(Color("4c3220"), dark * 0.5, dusk * 0.4)
	draw_rect(Rect2(fx - 10.0, fy, 4.0, 4.0), stone)
	draw_rect(Rect2(fx + 6.0, fy, 4.0, 4.0), stone)
	draw_rect(Rect2(fx - 8.0, fy + 2.0, 16.0, 2.0), log_c)
	draw_rect(Rect2(fx - 6.0, fy, 12.0, 2.0), log_c.lightened(0.14))

	var tip_shift := roundf(sin(t * 9.0)) * p if motion_enabled else 0.0
	var flame_h := (12.0 if _fire_stoke > 0.25 else 10.0) if (not motion_enabled or sin(t * 6.5) >= -0.2) else 8.0
	draw_rect(Rect2(fx - 6.0, fy - 4.0, 12.0, 4.0), Color("c44327"))
	draw_rect(Rect2(fx - 4.0, fy - 8.0, 8.0, 6.0), Color("e8822e"))
	draw_rect(Rect2(fx - 2.0 + tip_shift * 0.5, fy - flame_h, 4.0, 4.0), Color("f5b642"))
	draw_rect(Rect2(fx - 2.0, fy - 4.0, 4.0, 4.0), Color("fff1b8"))


func _draw_foreground() -> void:
	var s := size
	if s.x < 60.0 or s.y < 40.0:
		return
	var p := 2.0
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var t := elapsed if motion_enabled else 0.0
	var ground_y := _ground_y()
	var snow := clampf(snow_depth + (0.42 if season == 3 else 0.0), 0.0, 1.0)

	# 1. Ambient rising ember sparks + interactive stoke burst sparks
	var fx := _fire_pos.x
	var fy := _fire_pos.y
	for i in 5:
		var ph := fposmod(t * 0.34 + float(i) * 0.21, 1.0)
		var ex := floorf((fx + sin(ph * 5.0 + float(i) * 2.1) * 9.0) / p) * p
		var ey := floorf((fy - 8.0 - ph * 46.0) / p) * p
		var ea := sin(ph * PI) * (0.88 if dark > 0.3 else 0.62)
		_fg_layer.draw_rect(Rect2(ex, ey, p, p), Color(1.0, 0.85, 0.44, ea))
	for sp in _burst_sparks:
		var frac := clampf(float(sp.age) / maxf(0.01, float(sp.life)), 0.0, 1.0)
		var sx := floorf(float(sp.x) / p) * p
		var sy := floorf(float(sp.y) / p) * p
		_fg_layer.draw_rect(Rect2(sx, sy, p, p), Color(1.0, 0.90, 0.52, (1.0 - frac) * 0.95))

	# 2. Framing seasonal tree boughs & drifting petals / fireflies / snow
	_draw_framing_boughs(s, ground_y, dark, dusk, snow, t)
	_draw_atmosphere(s, ground_y, dark, dusk, snow, t)

	# 3. Seamless woodblock print seam fading softly into the handmade washi postcard below
	var paper := Color("f6f0e2")
	_fg_layer.draw_rect(Rect2(0.0, s.y - 4.0, s.x, 2.0), Color(paper.r, paper.g, paper.b, 0.28))
	_fg_layer.draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(paper.r, paper.g, paper.b, 0.72))


func _draw_framing_boughs(s: Vector2, gy: float, dark: float, dusk: float, snow: float, t: float) -> void:
	var p := 2.0
	var bark := _tint(Color("453429"), dark, dusk)
	var sw := roundf(sin(t * 1.8) * 1.5) * p if motion_enabled else 0.0
	var c_d: Color
	var c_m: Color
	var c_h: Color
	if season == 0:
		c_d = _tint(Color("b67a85"), dark, dusk)
		c_m = _tint(Color("dda6b0"), dark, dusk)
		c_h = _tint(Color("f5d8dc"), dark, dusk)
	elif season == 1:
		c_d = _tint(Color("3f6142"), dark, dusk)
		c_m = _tint(Color("5c8457"), dark, dusk)
		c_h = _tint(Color("82a973"), dark, dusk)
	elif season == 2:
		c_d = _tint(Color("8a3829"), dark, dusk)
		c_m = _tint(Color("b85138"), dark, dusk)
		c_h = _tint(Color("de8852"), dark, dusk)
	else:
		c_d = _tint(Color("32463f"), dark, dusk)
		c_m = _tint(Color("496158"), dark, dusk)
		c_h = _tint(Color("d6e3ea"), dark, dusk)

	_fg_layer.draw_rect(Rect2(4.0, gy - 42.0, 6.0, 48.0), bark)
	_fg_layer.draw_rect(Rect2(10.0, gy - 36.0, 14.0, 4.0), bark)
	for puff in [Vector4(8.0 + sw, gy - 54.0, 18.0, 12.0), Vector4(28.0 + sw, gy - 44.0, 14.0, 8.0), Vector4(-2.0, gy - 38.0, 14.0, 10.0)]:
		_draw_puff(puff.x, puff.y, puff.z, puff.w, c_d, c_m, c_h, snow, dark, dusk)

	_fg_layer.draw_rect(Rect2(s.x - 10.0, gy - 38.0, 6.0, 44.0), bark)
	for puff in [Vector4(s.x - 10.0 + sw, gy - 50.0, 18.0, 12.0), Vector4(s.x - 28.0 + sw, gy - 40.0, 14.0, 8.0)]:
		_draw_puff(puff.x, puff.y, puff.z, puff.w, c_d, c_m, c_h, snow, dark, dusk)


func _draw_puff(cx: float, cy: float, rx: float, ry: float, c_d: Color, c_m: Color, c_h: Color, snow: float, dark: float, dusk: float) -> void:
	var p := 2.0
	var ox := floorf(cx / p) * p
	var oy := floorf(cy / p) * p
	var sy_n := maxi(2, int(ry / p))
	var sx_n := maxi(2, int(rx / p))
	var sc := _tint(Color("e8eff3"), dark, dusk)
	for iy in range(-sy_n, sy_n + 1):
		var ny := float(iy) / float(sy_n)
		var half_x := int(floorf(sqrt(maxf(0.0, 1.0 - ny * ny * 0.92)) * float(sx_n)))
		for ix in range(-half_x, half_x + 1):
			var nx := float(ix) / float(maxi(1, sx_n))
			var hval := absf(sin(float(ix * 17 + iy * 31)))
			if nx * nx + ny * ny > 0.82 and hval < 0.40:
				continue
			var col := c_d if ny > 0.24 else (c_h if (ny < -0.24 and hval > 0.28) else c_m)
			_fg_layer.draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), col)
			if snow > 0.20 and ny < -0.45 and hval > (0.72 - snow * 0.5):
				_fg_layer.draw_rect(Rect2(ox + float(ix) * p, oy + float(iy) * p, p, p), sc)


func _draw_atmosphere(s: Vector2, gy: float, dark: float, dusk: float, snow: float, t: float) -> void:
	var p := 2.0
	if snow > 0.22:
		for i in 16:
			var ph := fposmod(t * (0.14 + fposmod(float(i) * 0.03, 0.10)) + float(i) * 0.17, 1.0)
			var sx := floorf(fposmod(float(i) * 43.0 + sin(t * 1.4 + float(i)) * 8.0, s.x) / p) * p
			var sy := floorf((ph * s.y) / p) * p
			_fg_layer.draw_rect(Rect2(sx, sy, p, p), Color(0.95, 0.97, 1.0, sin(ph * PI) * 0.80))
	elif season == 0 or season == 2:
		var lc := Color("f5c4ce") if season == 0 else Color("df7540")
		lc = lc.lerp(Color("7b6478"), dark * 0.45)
		for i in 10:
			var ph := fposmod(t * 0.10 + float(i) * 0.19, 1.0)
			var lx := floorf(fposmod(float(i) * 67.0 + ph * 48.0 + sin(t * 2.0 + float(i)) * 10.0, s.x) / p) * p
			var ly := floorf((ph * (gy + 12.0)) / p) * p
			_fg_layer.draw_rect(Rect2(lx, ly, p * 2.0, p), Color(lc.r, lc.g, lc.b, sin(ph * PI) * 0.74))
	elif season == 1 and (dark > 0.25 or dusk > 0.25):
		for i in 10:
			var pulse := pow(maxf(0.0, 0.5 + 0.5 * sin(t * 2.4 + float(i) * 1.7)), 2.0) if motion_enabled else 0.72
			var fx := floorf((s.x * (0.12 + fposmod(float(i) * 0.19, 0.76)) + sin(t + float(i)) * 8.0) / p) * p
			var fy := floorf((gy - 16.0 + fposmod(float(i) * 9.0, 26.0)) / p) * p
			_fg_layer.draw_rect(Rect2(fx, fy, p, p), Color(0.95, 1.0, 0.65, pulse * 0.88))
