extends Control
## Full-bleed living 16-bit Edo Campfire Courtyard ("全画幅沉浸围炉夜话") for the Offline Receipt.
## Spans the entire dialog canvas: seasonal twilight/night/day/snow sky, distant Mt. Fuji & 3-tier pagoda,
## white-plaster courtyard wall, glowing stone lantern, actual tiered Camp HQ, YOUR party heroes + Shiba Inu pet
## warming around the hearth, dynamic overflowing gold-chest cart + overhead chōchin lantern garland on bountiful
## returns (4h+ or rare Mithril), interactive fire-stoking / hero greetings / pet hops, and a hearth-lit dark
## walnut veranda foreground that anchors the hanging hemp-rope hinoki harvest plaques cleanly.

signal drag_requested
signal stoke_requested

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const BakedLayer2DScript = preload("res://scripts/views/shared/baked_layer_2d.gd")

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
var is_bountiful := false
var loot_count := 0
var motion_enabled := true
var elapsed := 0.0

var _library: RefCounted
var _party_visuals: Array[String] = []
var _actors_host: Control
var _sky_bake: TextureRect
var _actor_nodes: Array[Control] = []
var _actor_hops: Array[float] = [0.0, 0.0, 0.0]
var _actor_rects: Array[Rect2] = [Rect2(), Rect2(), Rect2()]
var _spouse_id := ""
var _spouse_portrait: Control
var _spouse_rect := Rect2()
var _fg_layer: Control
var _cartouche: PanelContainer
var _cartouche_stamp: Label
var _cartouche_text: Label

var _fire_pos := Vector2.ZERO
var _pet_pos := Vector2.ZERO
var _pet_hop := 0.0
var _pet_heart_timer := 0.0
var _fire_stoke := 0.0
var _burst_sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 20261127

	_sky_bake = BakedLayer2DScript.new(_draw_baked_sky)
	_sky_bake.name = "BakedSky"
	_sky_bake.show_behind_parent = true
	_sky_bake.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_sky_bake)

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
		preview.max_display_size = Vector2(56, 44)
		preview.ground_ratio = 0.90
		preview.scale_step = 0.5
		preview.visible = false
		preview.actor.animation_finished.connect(_on_actor_anim_finished.bind(preview))
		_actors_host.add_child(preview)
		_actor_nodes.append(preview)

	_spouse_portrait = NpcPortrait.new()
	_spouse_portrait.name = "CampfireSpouse"
	_spouse_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spouse_portrait.visible = false
	_spouse_portrait.set_motion_enabled(motion_enabled)
	_actors_host.add_child(_spouse_portrait)

	_fg_layer = Control.new()
	_fg_layer.name = "AtmosphereForeground"
	_fg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fg_layer.draw.connect(_draw_foreground)
	add_child(_fg_layer)

	_build_cartouche()

	resized.connect(_layout_party)
	MotionGuard.bind(self, _sync_process, false)
	_sync_process()


func _build_cartouche() -> void:
	# Borderless Ukiyo-e woodblock title slip ("浮世绘题签") tucked cleanly in upper-left sky
	_cartouche = PanelContainer.new()
	_cartouche.name = "WoodblockCartouche"
	_cartouche.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartouche.position = Vector2(12.0, 10.0)
	var slip := UI.flat_box({
		"bg_color": Color("f4ead6eb"),
		"border_width_top": 1,
		"border_color": Color("fffaf0c4"),
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"shadow_color": Color(0.06, 0.04, 0.02, 0.34),
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 5.0,
		"content_margin_right": 10.0,
		"content_margin_top": 3.0,
		"content_margin_bottom": 3.0,
	})
	_cartouche.add_theme_stylebox_override("panel", slip)
	add_child(_cartouche)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	_cartouche.add_child(row)

	# Carved vermilion square Hanko stamp ("归" / "丰")
	_cartouche_stamp = Label.new()
	_cartouche_stamp.name = "HankoStamp"
	_cartouche_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.set_copy(_cartouche_stamp, GameText.camp_ui("offline_camp_vignette.build_cartouche.cartouche_stamp_text"))
	_cartouche_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartouche_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cartouche_stamp.custom_minimum_size = Vector2(18, 18)
	UI.Typography.apply(_cartouche_stamp, &"heading")
	_cartouche_stamp.add_theme_font_size_override("font_size", 11)
	_cartouche_stamp.add_theme_color_override("font_color", Color("fbf3e2"))
	var stamp_bg := UI.flat_box({
		"bg_color": Color("a63626"),
		"corner_radius_top_left": 1, "corner_radius_top_right": 1,
		"corner_radius_bottom_left": 1, "corner_radius_bottom_right": 1,
		"content_margin_left": 2.0,
		"content_margin_right": 2.0,
		"content_margin_top": 0.0,
		"content_margin_bottom": 0.0,
	})
	_cartouche_stamp.add_theme_stylebox_override("normal", stamp_bg)
	row.add_child(_cartouche_stamp)

	_cartouche_text = Label.new()
	_cartouche_text.name = "CartoucheText"
	_cartouche_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(_cartouche_text, &"heading")
	_cartouche_text.add_theme_font_size_override("font_size", 12)
	_cartouche_text.add_theme_color_override("font_color", Color("33261b"))
	row.add_child(_cartouche_text)
	_refresh_cartouche_text()


func _refresh_cartouche_text() -> void:
	if not is_instance_valid(_cartouche_text):
		return
	var season_ch: String = [GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.string"), GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.string_2"), GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.string_3"), GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.string_4")][clampi(season, 0, 3)]
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var phase_ch := GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.phase_ch") if dark >= 0.45 else (GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text") if dusk >= 0.30 else (GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text_2") if snow_depth > 0.35 or season == 3 else GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text_3")))
	if season == 3 and snow_depth > 0.25 and dark < 0.45:
		phase_ch = GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text_2")
	elif season == 0 and dark < 0.25 and dusk < 0.30:
		phase_ch = GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.phase_ch_2")
	var suffix := GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.suffix") if is_bountiful else ""
	UI.set_copy(_cartouche_text, GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.cartouche_text_text") % [season_ch, phase_ch, maxi(1, journey_day), suffix])
	if is_instance_valid(_cartouche_stamp):
		UI.set_copy(_cartouche_stamp, GameText.camp_ui("offline_camp_vignette.refresh_cartouche_text.cartouche_stamp_text") if is_bountiful else GameText.camp_ui("offline_camp_vignette.build_cartouche.cartouche_stamp_text"))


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


func set_spouse_context(new_spouse_id: String) -> void:
	_spouse_id = new_spouse_id
	if is_instance_valid(_spouse_portrait):
		if _spouse_id.is_empty():
			_spouse_portrait.visible = false
		else:
			_spouse_portrait.configure(_spouse_id, false, 1.15)
			_spouse_portrait.set_facing(-1)
			_spouse_portrait.set_motion_enabled(motion_enabled)
			_spouse_portrait.visible = true
	_layout_party()
	_update_actor_lighting()
	_redraw_all()


func set_loot_state(rewards_present: bool, rare_present := false, count := 0, bountiful := false) -> void:
	has_rewards = rewards_present
	has_rare_loot = rare_present
	loot_count = count
	is_bountiful = rewards_present and (bountiful or rare_present)
	_refresh_cartouche_text()
	_redraw_all()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		elapsed = 0.0
		_fire_stoke = 0.0
		_pet_hop = 0.0
		_pet_heart_timer = 0.0
		_burst_sparks.clear()
		for i in 3:
			_actor_hops[i] = 0.0
	for node in _actor_nodes:
		if is_instance_valid(node):
			node.set_motion_enabled(enabled)
	if is_instance_valid(_spouse_portrait):
		_spouse_portrait.set_motion_enabled(enabled)
	_sync_process()
	_redraw_all()


func _sync_process() -> void:
	MotionGuard.sync(self, motion_enabled)


func _redraw_all() -> void:
	queue_redraw()
	if is_instance_valid(_fg_layer):
		_fg_layer.queue_redraw()


func handle_courtyard_input(event: InputEvent, offset := Vector2.ZERO) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var pos: Vector2 = event.position + offset
		# Click the campfire -> stoke flames & burst golden sparks!
		if _fire_pos != Vector2.ZERO and pos.distance_to(_fire_pos + Vector2(0, -6)) <= 30.0:
			_stoke_fire()
			return true
		# Click the camp Shiba Inu pet -> playful hop & heart sparkle!
		if _pet_pos != Vector2.ZERO and pos.distance_to(_pet_pos + Vector2(0, -8)) <= 22.0:
			_pet_camp_dog()
			return true
		# Click spouse welcoming by the Main Hall threshold -> loving heart reaction!
		if not _spouse_id.is_empty() and _spouse_rect.has_point(pos):
			if is_instance_valid(_spouse_portrait):
				_spouse_portrait.trigger_reaction(true)
			stoke_requested.emit()
			return true
		# Click a party hero -> friendly hop / action greeting!
		for i in _party_visuals.size():
			if _actor_rects[i].has_point(pos):
				_greet_hero(i)
				return true
		# Drag anywhere else on the sky/landscape to move the window
		drag_requested.emit()
		return true
	return false


func _stoke_fire() -> void:
	_fire_stoke = 1.0
	stoke_requested.emit()
	if motion_enabled:
		for _k in 14:
			_burst_sparks.append({
				"x": _fire_pos.x + _rng.randf_range(-12.0, 12.0),
				"y": _fire_pos.y - _rng.randf_range(4.0, 12.0),
				"vx": _rng.randf_range(-22.0, 22.0),
				"vy": _rng.randf_range(-64.0, -24.0),
				"age": 0.0,
				"life": _rng.randf_range(0.55, 1.10),
			})
	_redraw_all()


func _pet_camp_dog() -> void:
	_pet_hop = 1.0
	_pet_heart_timer = 1.15
	stoke_requested.emit()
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


func _ground_y() -> float:
	var p := 2.0
	# Keep the courtyard horizon, hearth, heroes & Shiba Inu cleanly inside the upper unobstructed view
	# while the foreground smoothly transitions into the dark walnut veranda deck under the hanging plaques!
	var gy := clampf(size.y * 0.285, 112.0, 140.0)
	return floorf(gy / p) * p


func _layout_party() -> void:
	var s := size
	if s.x < 60.0 or s.y < 60.0:
		return
	var p := 2.0
	var ground_y := _ground_y()
	var actor_h := 54.0
	var actor_w := 64.0
	var slots := [
		{"x": s.x * 0.18, "y": ground_y + 18.0, "flip": false},
		{"x": s.x * 0.41, "y": ground_y + 18.0, "flip": true},
		{"x": s.x * 0.86, "y": ground_y + 12.0, "flip": true},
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
	if is_instance_valid(_spouse_portrait):
		if _spouse_id.is_empty():
			_spouse_rect = Rect2()
		else:
			var sx := floorf((s.x * 0.645) / p) * p
			var sy := floorf((ground_y + 16.0) / p) * p
			var sw := 42.0
			var sh := 50.0
			_spouse_portrait.size = Vector2(sw, sh)
			_spouse_portrait.position = Vector2(sx - sw * 0.5, sy - sh + 4.0)
			_spouse_rect = Rect2(sx - 18.0, sy - 44.0, 36.0, 46.0)


func _update_actor_lighting() -> void:
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	for i in 3:
		var node: Control = _actor_nodes[i]
		if not is_instance_valid(node):
			continue
		var near_fire := 1.0 if i < 2 else 0.58
		var base := Color.WHITE.lerp(Color(1.07, 0.91, 0.78), dusk * 0.42)
		base = base.lerp(Color(0.78, 0.82, 0.93).lerp(Color(1.06, 0.89, 0.68), near_fire * 0.62), dark * 0.70)
		node.modulate = base
	if is_instance_valid(_spouse_portrait):
		var sp_base := Color.WHITE.lerp(Color(1.06, 0.92, 0.80), dusk * 0.42)
		sp_base = sp_base.lerp(Color(0.84, 0.86, 0.94).lerp(Color(1.06, 0.90, 0.72), 0.72), dark * 0.64)
		_spouse_portrait.modulate = sp_base


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	if _fire_stoke > 0.0:
		_fire_stoke = maxf(0.0, _fire_stoke - dt * 1.45)
	if _pet_hop > 0.0:
		_pet_hop = maxf(0.0, _pet_hop - dt * 3.0)
	if _pet_heart_timer > 0.0:
		_pet_heart_timer = maxf(0.0, _pet_heart_timer - dt)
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


func _tint(col: Color, dark: float, dusk: float) -> Color:
	var out := col.lerp(col * Color(1.08, 0.82, 0.68), dusk * 0.66)
	out = out.lerp(out * Color(0.34, 0.43, 0.62) + Color(0.015, 0.025, 0.05), dark * 0.82)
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


func _is_rainy() -> bool:
	return weather_id in [2, 5, 6, 7, 9, 15, 16, 20, 23]


func _is_snowy() -> bool:
	return weather_id in [4, 11, 16, 22, 24, 26]


func _is_foggy() -> bool:
	return weather_id in [3, 13, 17, 21, 23, 25]


func _is_hail() -> bool:
	return weather_id in [8, 24]


func _is_stormy() -> bool:
	return weather_id in [5, 6, 9, 10, 22, 26, 27]


func _is_frosty() -> bool:
	return weather_id in [14, 17, 20, 22]


func _is_sunshower() -> bool:
	return weather_id == 15


func _draw_baked_sky(canvas: Control) -> void:
	var s := canvas.size
	if s.x < 60.0 or s.y < 60.0:
		return
	var p := 2.0
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var ground_y := _ground_y()
	var sky_top_day: Color = [Color("59868c"), Color("407488"), Color("6c6560"), Color("536b7e")][season]
	var sky_mid_day: Color = [Color("87a9a2"), Color("6c9aa4"), Color("9d8870"), Color("7c919e")][season]
	var sky_bot_day: Color = [Color("c9ccb3"), Color("a9c5b4"), Color("d7bd96"), Color("b5c0c5")][season]
	var sky_top := sky_top_day.lerp(Color("38405d"), dusk * 0.86).lerp(Color("152036"), dark * 0.92)
	var sky_mid := sky_mid_day.lerp(Color("7b5a66"), dusk * 0.82).lerp(Color("22334e"), dark * 0.90)
	var sky_bot := sky_bot_day.lerp(Color("de9154"), dusk * 0.84).lerp(Color("344766"), dark * 0.86)
	var bands := 18
	var band_h := maxf(p, ceilf(ground_y / float(bands) / p) * p)
	for b in bands:
		var tb := float(b) / float(bands - 1)
		var col := sky_top.lerp(sky_mid, tb * 2.0) if tb < 0.5 else sky_mid.lerp(sky_bot, (tb - 0.5) * 2.0)
		var y0 := float(b) * band_h
		var y1 := ground_y if b == bands - 1 else minf(ground_y, y0 + band_h)
		if y1 > y0:
			canvas.draw_rect(Rect2(0.0, y0, s.x, y1 - y0), col)


func _draw() -> void:
	var s := size
	if s.x < 60.0 or s.y < 60.0:
		return
	var p := 2.0
	var dark := clampf(daylight.x, 0.0, 1.0)
	var dusk := clampf(daylight.y, 0.0, 1.0)
	var t := elapsed if motion_enabled else 0.0
	var ground_y := _ground_y()
	var snow := clampf(snow_depth + (0.42 if season == 3 else 0.0), 0.0, 1.0)
	var tier := _tier()

	# 1. Stepped 18-band atmospheric Edo sky (GPU-baked via BakedLayer2D; rebaked only on size/season/daylight change)
	var sky_bot_day: Color = [Color("c9ccb3"), Color("a9c5b4"), Color("d7bd96"), Color("b5c0c5")][season]
	var sky_bot := sky_bot_day.lerp(Color("de9154"), dusk * 0.84).lerp(Color("344766"), dark * 0.86)
	if is_instance_valid(_sky_bake):
		var sky_key := "%d:%d:%d:%d" % [season, int(roundf(ground_y)), int(roundf(dark * 20.0)), int(roundf(dusk * 20.0))]
		_sky_bake.sync_bake(Vector2i(int(s.x), int(s.y)), sky_key)
	else:
		_draw_baked_sky(self)

	# 2. Celestial dome (stars + radiant pixel moon at night, soft golden sun & drifting clouds by day)
	if dark >= 0.40:
		var star_a := smoothstep(0.40, 0.80, dark) * 0.92
		var mx := floorf((s.x * 0.44) / p) * p
		var my := floorf((ground_y * 0.27) / p) * p
		for idx in 22:
			var fx := fposmod(sin(float(idx) * 23.7 + 1.1) * 43758.5, 1.0)
			var fy := fposmod(sin(float(idx) * 41.3 + 2.7) * 19381.4, 1.0)
			var sx := floorf((s.x * (0.05 + fx * 0.90)) / p) * p
			var sy := floorf((ground_y * (0.07 + fy * 0.54)) / p) * p
			if Vector2(sx - mx, sy - my).length() < 18.0:
				continue
			var tw := 0.52 + 0.48 * sin(t * 2.1 + float(idx) * 1.9) if motion_enabled else 0.85
			draw_rect(Rect2(sx, sy, p, p), Color(0.99, 0.96, 0.86, star_a * tw))
		draw_circle(Vector2(mx, my), 22.0, Color(0.96, 0.92, 0.76, star_a * 0.08))
		draw_circle(Vector2(mx, my), 12.0, Color(0.96, 0.92, 0.78, star_a * 0.16))
		draw_rect(Rect2(mx - 4.0, my - 6.0, 8.0, 12.0), Color(0.99, 0.95, 0.82, star_a))
		draw_rect(Rect2(mx - 6.0, my - 4.0, 12.0, 8.0), Color(0.99, 0.95, 0.82, star_a))
		draw_rect(Rect2(mx - 2.0, my - 4.0, 4.0, 4.0), Color(0.86, 0.81, 0.66, star_a * 0.55))
	else:
		var sun_a := clampf(1.0 - dark * 1.8, 0.0, 1.0)
		var sx := floorf((s.x * 0.44) / p) * p
		var sy := floorf((ground_y * (0.46 if dusk > 0.35 else 0.27)) / p) * p
		var sun_col := Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.76, 0.46), dusk)
		draw_circle(Vector2(sx, sy), 22.0, Color(sun_col.r, sun_col.g, sun_col.b, 0.10 * sun_a))
		draw_circle(Vector2(sx, sy), 12.0, Color(sun_col.r, sun_col.g, sun_col.b, 0.18 * sun_a))
		draw_rect(Rect2(sx - 6.0, sy - 4.0, 12.0, 8.0), Color(sun_col.r, sun_col.g, sun_col.b, 0.90 * sun_a))
		draw_rect(Rect2(sx - 4.0, sy - 6.0, 8.0, 12.0), Color(sun_col.r, sun_col.g, sun_col.b, 0.90 * sun_a))

	# Quiet layered drifting clouds
	var cloud_c := Color("ede8d7").lerp(Color("e8a175"), dusk * 0.70).lerp(Color("314360"), dark * 0.85)
	cloud_c.a = 0.46 if dark < 0.45 else 0.28
	var drift := fposmod(t * 2.0, s.x + 88.0)
	for cl in [Vector2(0.24, 0.22), Vector2(0.68, 0.16), Vector2(0.86, 0.34)]:
		var cx := floorf((fposmod(s.x * cl.x + drift, s.x + 72.0) - 36.0) / p) * p
		var cy := floorf((ground_y * cl.y) / p) * p
		draw_rect(Rect2(cx + 4.0, cy, 20.0, p), cloud_c)
		draw_rect(Rect2(cx, cy + p, 30.0, p), cloud_c)
		draw_rect(Rect2(cx + 2.0, cy + p * 2.0, 24.0, p), Color(cloud_c.r, cloud_c.g, cloud_c.b, cloud_c.a * 0.68))

	# 3. Atmospheric Mount Fuji, distant 3-tier pagoda & layered cedar hills
	var fuji_c := sky_bot.lerp(_tint(Color("586e7c"), dark, dusk), 0.45)
	var fuji_snow := sky_bot.lerp(_tint(Color("edf0f2"), dark, dusk), 0.76)
	var fx := floorf((s.x * 0.34) / p) * p
	var fh := minf(ground_y * 0.54, 62.0)
	var rows := int(fh / p)
	for r in rows:
		var frac := float(r) / float(maxi(1, rows))
		var half_w := floorf((4.0 + frac * frac * 86.0 + frac * 24.0) / p) * p
		var ry := ground_y - fh + float(r) * p
		draw_rect(Rect2(fx - half_w, ry, half_w * 2.0, p), fuji_c)
		if frac < 0.30:
			var sw := maxf(p * 2.0, half_w * (0.86 if frac < 0.20 else 0.54))
			draw_rect(Rect2(fx - sw, ry, sw * 2.0, p), fuji_snow)

	# Distant misty ridge + 3-tier Edo pagoda silhouette on the far right hill
	var ridge_c := sky_bot.lerp(_tint(Color("3c5148"), dark, dusk), 0.58)
	var rx := 0.0
	while rx < s.x:
		var u := rx / maxf(s.x, 1.0)
		var rh := floorf((16.0 + sin(u * TAU * 1.8 + 0.4) * 7.0 + cos(u * TAU * 4.1) * 3.0) / p) * p
		draw_rect(Rect2(rx, ground_y - rh, p, rh), ridge_c)
		rx += p
	_draw_distant_pagoda(floorf((s.x * 0.88) / p) * p, ground_y - 16.0, ridge_c.darkened(0.14), dark, dusk, t)

	# 4. Traditional Edo white-plaster & cedar courtyard fence (白壁瓦塀) anchoring the midground
	_draw_courtyard_wall(s, ground_y, dark, dusk, snow)

	# 5. Full-Bleed Courtyard Earth -> Warm Hearth-Lit Dark-Walnut Veranda Deck!
	# Upper courtyard strip (grass edge + warm gravel around campfire & HQ)
	var grass_day: Color = [Color("60784d"), Color("4c6a42"), Color("846b44"), Color("748288")][season]
	var grass_c := _tint(grass_day, dark, dusk)
	var earth_top := _tint(Color("806c52"), dark, dusk)
	var earth_mid := _tint(Color("5d4a37"), dark, dusk)
	if snow > 0.12:
		var snow_g := _tint(Color("dae4eb"), dark, dusk)
		grass_c = grass_c.lerp(snow_g, snow * 0.78)
		earth_top = earth_top.lerp(snow_g.darkened(0.08), snow * 0.62)
		earth_mid = earth_mid.lerp(snow_g.darkened(0.22), snow * 0.36)
	draw_rect(Rect2(0.0, ground_y - 2.0, s.x, 6.0), grass_c)
	draw_rect(Rect2(0.0, ground_y + 4.0, s.x, 22.0), earth_top)
	draw_rect(Rect2(0.0, ground_y + 26.0, s.x, 14.0), earth_mid)

	# Stepping flagstones leading from hearth to HQ veranda
	var stone_p := _tint(Color("a59882"), dark, dusk)
	for st in [0.46, 0.515, 0.57, 0.625]:
		var sx := floorf((s.x * st) / p) * p
		draw_rect(Rect2(sx, ground_y + 12.0, 12.0, 4.0), Color(stone_p.r, stone_p.g, stone_p.b, 0.56))

	# Lower foreground: rich dark-walnut courtyard veranda deck (where hemp-rope hinoki plaques float!)
	var deck_y := ground_y + 38.0
	var deck_h := maxf(24.0, s.y - deck_y)
	# Warm cedar curb beam separating gravel courtyard from foreground veranda deck
	var beam_hi := _tint(Color("6d4f36"), dark * 0.45, dusk * 0.40)
	var beam_lo := _tint(Color("3c2a1d"), dark * 0.45, dusk * 0.40)
	draw_rect(Rect2(0.0, deck_y - 2.0, s.x, 2.0), beam_hi)
	draw_rect(Rect2(0.0, deck_y, s.x, 4.0), beam_lo)
	# Stepped warm dark-walnut timber gradient + subtle plank join lines
	var deck_steps := 12
	for ds in deck_steps:
		var df := float(ds) / float(deck_steps - 1)
		var dc := Color("332419").lerp(Color("1c130d"), df)
		var y0 := deck_y + 4.0 + deck_h * (float(ds) / float(deck_steps))
		var y1 := deck_y + 4.0 + deck_h * (float(ds + 1) / float(deck_steps))
		draw_rect(Rect2(0.0, y0, s.x, ceilf(y1 - y0) + 1.0), dc)
	# Subtle horizontal timber deck seams
	var seam_y := deck_y + 22.0
	while seam_y < s.y - 8.0:
		draw_rect(Rect2(0.0, floorf(seam_y / p) * p, s.x, 1.0), Color(0.06, 0.04, 0.02, 0.28))
		draw_rect(Rect2(0.0, floorf(seam_y / p) * p + 1.0, s.x, 1.0), Color(0.62, 0.48, 0.32, 0.05))
		seam_y += 28.0

	# Warm radial campfire spill bathing the upper-center veranda deck behind the hanging hinoki plaques
	var fire_x := floorf((s.x * 0.30) / p) * p
	var fire_y := ground_y + 16.0
	_fire_pos = Vector2(fire_x, fire_y)
	var flick := 0.90 + 0.10 * sin(t * 7.2) + 0.05 * cos(t * 11.5) if motion_enabled else 0.96
	var boost := 1.0 + _fire_stoke * 0.45 + (0.18 if is_bountiful else 0.0)
	for spill in [Vector3(190.0, 96.0, 0.055), Vector3(120.0, 56.0, 0.085), Vector3(68.0, 32.0, 0.11)]:
		var pts := PackedVector2Array()
		for k in 22:
			var ang := TAU * float(k) / 22.0
			pts.append(Vector2(fire_x + cos(ang) * spill.x, deck_y + 26.0 + sin(ang) * spill.y))
		draw_colored_polygon(pts, Color(1.0, 0.66, 0.26, minf(0.28, spill.z * boost * flick)))

	# 6. Courtyard Architecture & Props: Stone Lantern, Tiered Main Hall, Firewood, Loot Cart / Kettle
	_draw_stone_lantern(floorf((s.x * 0.565) / p) * p, ground_y + 2.0, dark, dusk, snow, t)
	_draw_hq_silhouette(floorf((s.x * 0.72) / p) * p, ground_y + 4.0, tier, dark, dusk, snow, t)
	_draw_firewood_stack(floorf((s.x * 0.095) / p) * p, ground_y + 14.0, dark, dusk)

	if has_rewards:
		_draw_loot_cart(floorf((s.x * 0.50) / p) * p, ground_y + 16.0, dark, dusk, t)

	# 7. Campfire hearth, organic radial firelight, Shiba Inu pet & Hero shadows
	_draw_campfire(fire_x, fire_y, dark, dusk, t)
	if not has_rewards:
		_draw_tea_kettle(fire_x, fire_y, dark, dusk, t)
	_draw_party_shadows(s, ground_y)

	# Adorable Camp Shiba Inu pet warming happily beside the campfire!
	var pet_x := floorf((s.x * 0.245) / p) * p
	var pet_y := ground_y + 22.0
	_pet_pos = Vector2(pet_x, pet_y)
	_draw_shiba_pet(pet_x, pet_y, dark, dusk, t)


func _draw_distant_pagoda(cx: float, gy: float, col: Color, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var lit := clampf(maxf(dark, dusk * 0.8), 0.0, 1.0)
	draw_rect(Rect2(cx - 2.0, gy - 28.0, 4.0, 28.0), col)
	for lvl in 3:
		var w := 18.0 - float(lvl) * 4.0
		var ry := gy - 8.0 - float(lvl) * 8.0
		draw_rect(Rect2(cx - w * 0.5, ry, w, p), col)
		draw_rect(Rect2(cx - (w - 4.0) * 0.5, ry - p, w - 4.0, p), col)
		if lit > 0.35:
			var glow := (0.65 + 0.35 * sin(t * 2.2 + float(lvl))) * lit if motion_enabled else 0.8 * lit
			draw_rect(Rect2(cx - 1.0, ry + p, 2.0, 2.0), Color(1.0, 0.82, 0.42, glow * 0.72))
	draw_rect(Rect2(cx - 1.0, gy - 34.0, 2.0, 6.0), col)


func _draw_courtyard_wall(s: Vector2, gy: float, dark: float, dusk: float, snow: float) -> void:
	var p := 2.0
	var plaster := _tint(Color("d6cab2"), dark, dusk)
	var timber := _tint(Color("4e3826"), dark, dusk)
	var tile := _tint(Color("343b44"), dark, dusk)
	var snow_c := _tint(Color("e6eef2"), dark, dusk)
	var wy := gy - 12.0
	# Continuous white-plaster waist wall behind the courtyard
	draw_rect(Rect2(0.0, wy, s.x, 12.0), plaster)
	draw_rect(Rect2(0.0, gy - 4.0, s.x, 4.0), _tint(Color("686158"), dark, dusk))
	draw_rect(Rect2(0.0, wy - 2.0, s.x, 4.0), tile)
	if snow > 0.20:
		draw_rect(Rect2(0.0, wy - 2.0, s.x, p), Color(snow_c.r, snow_c.g, snow_c.b, snow * 0.82))
	var px := 16.0
	while px < s.x:
		draw_rect(Rect2(floorf(px / p) * p, wy, 4.0, 12.0), timber)
		px += 44.0


func _draw_stone_lantern(cx: float, gy: float, dark: float, dusk: float, snow: float, t: float) -> void:
	var p := 2.0
	var st_d := _tint(Color("5d5a53"), dark, dusk)
	var st_m := _tint(Color("7d786e"), dark, dusk)
	var st_h := _tint(Color("9e988c"), dark, dusk)
	var lit := clampf(maxf(dark * 1.1, dusk * 0.9) + (0.25 if is_bountiful else 0.0), 0.35, 1.0)
	var flick := 0.85 + 0.15 * sin(t * 5.8 + 0.7) if motion_enabled else 0.95
	# Soft radial candle halo
	draw_circle(Vector2(cx, gy - 16.0), 18.0, Color(1.0, 0.78, 0.34, 0.11 * lit * flick))
	draw_circle(Vector2(cx, gy - 16.0), 9.0, Color(1.0, 0.84, 0.44, 0.20 * lit * flick))
	# Pedestal + pillar + firebox + curved stone cap
	draw_rect(Rect2(cx - 6.0, gy - 2.0, 12.0, 4.0), st_d)
	draw_rect(Rect2(cx - 2.0, gy - 12.0, 4.0, 10.0), st_m)
	draw_rect(Rect2(cx - 4.0, gy - 14.0, 8.0, 2.0), st_h)
	draw_rect(Rect2(cx - 4.0, gy - 20.0, 8.0, 6.0), st_d)
	draw_rect(Rect2(cx - 2.0, gy - 18.0, 4.0, 4.0), Color(1.0, 0.86, 0.48, lit * flick))
	draw_rect(Rect2(cx - 6.0, gy - 22.0, 12.0, 2.0), st_m)
	draw_rect(Rect2(cx - 4.0, gy - 24.0, 8.0, 2.0), st_h)
	draw_rect(Rect2(cx - 2.0, gy - 26.0, 4.0, 2.0), st_h)
	if snow > 0.20:
		draw_rect(Rect2(cx - 4.0, gy - 24.0, 8.0, p), Color(0.92, 0.95, 0.98, snow * 0.85))


func _draw_firewood_stack(cx: float, gy: float, dark: float, dusk: float) -> void:
	var bark := _tint(Color("4e3523"), dark * 0.65, dusk * 0.5)
	var cut := _tint(Color("c49d68"), dark * 0.65, dusk * 0.5)
	draw_rect(Rect2(cx - 10.0, gy + 2.0, 20.0, 4.0), Color(0.06, 0.04, 0.02, 0.28))
	for row in 2:
		var count := 3 - row
		for k in count:
			var lx := cx - float(count) * 3.0 + float(k) * 6.0
			var ly := gy - 4.0 - float(row) * 4.0
			draw_rect(Rect2(lx, ly, 6.0, 4.0), bark)
			draw_rect(Rect2(lx + 2.0, ly + 1.0, 2.0, 2.0), cut)


func _draw_shiba_pet(cx: float, gy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var hop := sin(_pet_hop * PI) * 7.0 if _pet_hop > 0.0 else 0.0
	var breath := 0.0 if not motion_enabled else (p * 0.5 if sin(t * 3.2) > 0.4 else 0.0)
	var by := floorf((gy - hop) / p) * p
	var fur := _tint(Color("d68a3e"), dark * 0.42, dusk * 0.35)
	var fur_d := _tint(Color("a86327"), dark * 0.45, dusk * 0.35)
	var cream := _tint(Color("f4e6cc"), dark * 0.40, dusk * 0.30)
	var scarf := Color("b43c2c")
	var ink := Color("2b1e16")

	# Soft ground shadow
	draw_rect(Rect2(cx - 8.0, gy + 1.0, 16.0, 3.0), Color(0.05, 0.03, 0.02, 0.32))
	# Curled wagging tail
	var wag := roundf(sin(t * 8.5)) * p if motion_enabled else 0.0
	draw_rect(Rect2(cx - 10.0, by - 8.0 + wag * 0.5, 4.0, 4.0), fur)
	draw_rect(Rect2(cx - 10.0, by - 10.0 + wag * 0.5, 2.0, 2.0), cream)
	# Sitting Shiba body & cream chest
	draw_rect(Rect2(cx - 6.0, by - 8.0, 12.0, 8.0), fur)
	draw_rect(Rect2(cx - 6.0, by - 4.0, 4.0, 4.0), fur_d)
	draw_rect(Rect2(cx + 2.0, by - 6.0, 4.0, 6.0), cream)
	# Little vermilion Edo bandana around neck!
	draw_rect(Rect2(cx - 2.0, by - 8.0, 8.0, 2.0), scarf)
	# Head + pointy ears facing the warm campfire
	var hy := by - 14.0 - breath
	draw_rect(Rect2(cx - 2.0, hy, 10.0, 6.0), fur)
	draw_rect(Rect2(cx + 4.0, hy + 2.0, 4.0, 4.0), cream)
	draw_rect(Rect2(cx - 2.0, hy - 2.0, 2.0, 2.0), fur_d)
	draw_rect(Rect2(cx + 4.0, hy - 2.0, 2.0, 2.0), fur_d)
	# Eye & tiny nose (blinks periodically)
	var blink := motion_enabled and fposmod(t, 4.2) > 4.05
	if not blink:
		draw_rect(Rect2(cx + 4.0, hy + 2.0, 2.0, 2.0), ink)
	draw_rect(Rect2(cx + 8.0, hy + 4.0, 2.0, 2.0), ink)
	# Paws
	draw_rect(Rect2(cx + 2.0, by - 2.0, 4.0, 2.0), cream)

	# Tiny warm pixel heart sparkle when clicked!
	if _pet_heart_timer > 0.0:
		var hf := 1.0 - clampf(_pet_heart_timer / 1.15, 0.0, 1.0)
		var h_y := floorf((hy - 6.0 - hf * 14.0) / p) * p
		var ha := sin((1.0 - hf) * PI)
		var hc := Color(0.95, 0.42, 0.34, ha)
		draw_rect(Rect2(cx + 1.0, h_y, 2.0, 2.0), hc)
		draw_rect(Rect2(cx + 5.0, h_y, 2.0, 2.0), hc)
		draw_rect(Rect2(cx + 1.0, h_y + 2.0, 6.0, 2.0), hc)
		draw_rect(Rect2(cx + 3.0, h_y + 4.0, 2.0, 2.0), hc)


func _draw_party_shadows(s: Vector2, ground_y: float) -> void:
	var slots := [
		Vector2(s.x * 0.18, ground_y + 18.0),
		Vector2(s.x * 0.41, ground_y + 18.0),
		Vector2(s.x * 0.86, ground_y + 12.0),
	]
	for i in _party_visuals.size():
		if i >= slots.size():
			break
		var pos: Vector2 = slots[i]
		var pts := PackedVector2Array()
		for k in 16:
			var ang := TAU * float(k) / 16.0
			pts.append(Vector2(pos.x + cos(ang) * 11.0, pos.y + 0.5 + sin(ang) * 3.0))
		draw_colored_polygon(pts, Color(0.05, 0.03, 0.02, 0.28))


func _draw_loot_cart(cx: float, gy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var wood_d := _tint(Color("523824"), dark * 0.65, dusk * 0.5)
	var wood_m := _tint(Color("7d5939"), dark * 0.65, dusk * 0.5)
	var iron_c := _tint(Color("5b6773"), dark * 0.65, dusk * 0.5)
	var gold_d := Color("b8832c").lerp(_tint(Color("b8832c"), dark, dusk), 0.30)
	var gold_h := Color("f8d972")
	var sack_c := _tint(Color("cbb58b"), dark * 0.65, dusk * 0.5)

	# Ground shadow
	draw_rect(Rect2(cx - 20.0, gy + 2.0, 40.0, 4.0), Color(0.06, 0.04, 0.02, 0.34))

	if is_bountiful:
		# Bountiful Celebration: overflowing double-stacked lacquered gold chests (千両箱) + crimson harvest flag!
		var lacq := Color("8c2d20")
		# Left & right lacquered treasure chests with brass bands
		draw_rect(Rect2(cx - 16.0, gy - 18.0, 14.0, 10.0), lacq)
		draw_rect(Rect2(cx - 16.0, gy - 14.0, 14.0, 2.0), gold_h)
		draw_rect(Rect2(cx - 10.0, gy - 18.0, 2.0, 10.0), gold_d)
		draw_rect(Rect2(cx - 2.0, gy - 22.0, 14.0, 12.0), wood_d)
		draw_rect(Rect2(cx, gy - 20.0, 10.0, 8.0), gold_d)
		draw_rect(Rect2(cx + 2.0, gy - 24.0, 8.0, 4.0), gold_h)
		# Overflowing coin mound on right
		draw_rect(Rect2(cx + 6.0, gy - 16.0, 12.0, 8.0), gold_d)
		draw_rect(Rect2(cx + 8.0, gy - 18.0, 8.0, 4.0), gold_h)
		# Tiny crimson celebration banneret planted on the cart
		var flag_w := roundf(sin(t * 4.5)) * p if motion_enabled else 0.0
		draw_rect(Rect2(cx - 14.0, gy - 32.0, 2.0, 16.0), wood_d)
		draw_rect(Rect2(cx - 12.0, gy - 32.0, 10.0, 6.0), Color("b83828"))
		draw_rect(Rect2(cx - 4.0, gy - 30.0 + flag_w * 0.5, 4.0, 4.0), Color("d64c38"))
		draw_rect(Rect2(cx - 10.0, gy - 30.0, 2.0, 2.0), gold_h)
	else:
		# Standard loaded supply handcart
		draw_rect(Rect2(cx - 14.0, gy - 14.0, 12.0, 6.0), wood_m)
		draw_rect(Rect2(cx - 12.0, gy - 16.0, 10.0, 4.0), wood_m.lightened(0.14))
		draw_rect(Rect2(cx - 2.0, gy - 16.0, 10.0, 8.0), sack_c)
		draw_rect(Rect2(cx, gy - 18.0, 6.0, 2.0), wood_d)
		draw_rect(Rect2(cx + 4.0, gy - 14.0, 10.0, 6.0), gold_d)
		draw_rect(Rect2(cx + 6.0, gy - 16.0, 6.0, 4.0), gold_h)

	# Rare celadon Mithril crystal cluster gleam
	if has_rare_loot:
		var pulse := 0.72 + 0.28 * sin(t * 3.8) if motion_enabled else 0.92
		draw_circle(Vector2(cx + 10.0, gy - 20.0), 10.0, Color(0.42, 0.92, 0.88, 0.18 * pulse))
		draw_rect(Rect2(cx + 8.0, gy - 22.0, 4.0, 8.0), Color(0.46, 0.90, 0.86, pulse))
		draw_rect(Rect2(cx + 10.0, gy - 26.0, 2.0, 4.0), Color(0.92, 1.0, 0.98, pulse))

	# Wooden handcart frame & spoked wheel
	draw_rect(Rect2(cx - 18.0, gy - 10.0, 36.0, 8.0), wood_m)
	draw_rect(Rect2(cx - 18.0, gy - 10.0, 36.0, 2.0), wood_d)
	draw_rect(Rect2(cx - 18.0, gy - 4.0, 36.0, 2.0), wood_d)
	draw_rect(Rect2(cx - 24.0, gy - 8.0, 6.0, 2.0), wood_d)
	draw_rect(Rect2(cx - 6.0, gy - 4.0, 10.0, 8.0), wood_d)
	draw_rect(Rect2(cx - 4.0, gy - 2.0, 6.0, 4.0), iron_c)
	draw_rect(Rect2(cx - 2.0, gy, 2.0, 2.0), gold_h)

	# Gleaming gold sparkles
	var glint := sin(t * 3.0) if motion_enabled else 0.9
	if glint > 0.45:
		draw_rect(Rect2(cx + 8.0, gy - 18.0, p, p), Color(1.0, 0.98, 0.84, (glint - 0.45) * 1.8))
	if is_bountiful and cos(t * 3.6 + 1.0) > 0.35:
		draw_rect(Rect2(cx + 2.0, gy - 24.0, p, p), Color(1.0, 0.96, 0.78, 0.90))


func _draw_tea_kettle(fx: float, fy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var iron := _tint(Color("343940"), dark * 0.5, dusk * 0.4)
	var pole := _tint(Color("4e3622"), dark * 0.6, dusk * 0.5)
	draw_line(Vector2(fx - 12.0, fy + 2.0), Vector2(fx, fy - 22.0), pole, 2.0)
	draw_line(Vector2(fx + 12.0, fy + 2.0), Vector2(fx, fy - 22.0), pole, 2.0)
	draw_rect(Rect2(fx - 1.0, fy - 20.0, 2.0, 8.0), iron)
	draw_rect(Rect2(fx - 5.0, fy - 14.0, 10.0, 6.0), iron)
	draw_rect(Rect2(fx - 3.0, fy - 16.0, 6.0, 2.0), iron.lightened(0.18))
	for i in 3:
		var ph := fposmod(t * 0.28 + float(i) * 0.33, 1.0)
		var sx := floorf((fx + sin(ph * 5.0 + float(i)) * 4.0) / p) * p
		var sy := floorf((fy - 18.0 - ph * 18.0) / p) * p
		draw_rect(Rect2(sx, sy, p, p), Color(0.95, 0.94, 0.90, sin(ph * PI) * 0.45))


func _draw_hq_silhouette(cx: float, gy: float, tier: int, dark: float, dusk: float, snow: float, t: float) -> void:
	var p := 2.0
	var tile_d := _tint(Color("303740"), dark, dusk)
	var tile_m := _tint(Color("48505a"), dark, dusk)
	var tile_h := _tint(Color("6a737f"), dark, dusk)
	var thatch_d := _tint(Color("6b5239"), dark, dusk)
	var thatch_m := _tint(Color("8c6d4c"), dark, dusk)
	var wood_d := _tint(Color("4a3524"), dark, dusk)
	var wood_m := _tint(Color("6d5139"), dark, dusk)
	var wall_c := _tint(Color("e2d7c1"), dark, dusk)
	var stone_c := _tint(Color("646058"), dark, dusk)
	var snow_c := _tint(Color("e8eff3"), dark, dusk)

	var win_lit := clampf(maxf(dark * 1.15, dusk * 0.88) + (0.20 if is_bountiful else 0.0), 0.30, 1.0)
	var win_col := Color("f7d074").lerp(Color("ffe294"), 0.5 + 0.5 * sin(t * 2.4) if motion_enabled else 0.5)
	win_col = _tint(Color("c9b998"), dark, dusk).lerp(win_col, win_lit)

	var body_w := 68.0 + float(tier) * 8.0
	var body_h := 24.0 + float(mini(tier, 2)) * 2.0
	var bx := floorf((cx - body_w * 0.5) / p) * p
	var by := gy - body_h

	draw_rect(Rect2(bx - 4.0, gy, body_w + 8.0, 4.0), Color(0.06, 0.04, 0.02, 0.30))
	if win_lit > 0.32:
		draw_rect(Rect2(cx - 26.0, gy + 2.0, 52.0, 2.0), Color(1.0, 0.78, 0.38, win_lit * 0.18))
		draw_rect(Rect2(cx - 14.0, gy + 2.0, 28.0, 4.0), Color(1.0, 0.82, 0.42, win_lit * 0.15))

	# Stone foundation & timber engawa veranda deck
	draw_rect(Rect2(bx, gy - 4.0, body_w, 4.0), stone_c)
	draw_rect(Rect2(bx - 2.0, gy - 6.0, body_w + 4.0, 2.0), wood_m)
	draw_rect(Rect2(bx + 2.0, by, body_w - 4.0, body_h - 6.0), wall_c if tier >= 1 else wood_m)
	for px_off in [2.0, body_w - 6.0, body_w * 0.33, body_w * 0.67 - 4.0]:
		draw_rect(Rect2(bx + floorf(px_off / p) * p, by, 4.0, body_h - 6.0), wood_d)

	# Glowing shoji doors + noren curtain + side shoji windows
	var door_w := 16.0
	var door_h := 14.0
	draw_rect(Rect2(cx - door_w * 0.5, gy - 6.0 - door_h, door_w, door_h), wood_d)
	draw_rect(Rect2(cx - door_w * 0.5 + 2.0, gy - 4.0 - door_h, door_w - 4.0, door_h - 2.0), win_col)
	draw_rect(Rect2(cx - 1.0, gy - 4.0 - door_h, 2.0, door_h - 2.0), wood_d)
	var noren_c := _tint(Color("a43b2c") if tier >= 2 or is_bountiful else Color("34495e"), dark, dusk)
	draw_rect(Rect2(cx - 7.0, gy - 6.0 - door_h, 14.0, 4.0), noren_c)
	draw_rect(Rect2(bx + 8.0, gy - 14.0, 10.0, 6.0), win_col)
	draw_rect(Rect2(bx + body_w - 18.0, gy - 14.0, 10.0, 6.0), win_col)

	# Swept tiled/thatched roof eaves with upturned corner tips
	var roof_d := thatch_d if tier == 0 else tile_d
	var roof_m := thatch_m if tier == 0 else tile_m
	var roof_h := 16.0
	var roof_rows := int(roof_h / p)
	for r in roof_rows:
		var inset := float(r) * 3.0
		var rw := maxf(20.0, (body_w + 18.0) - inset * 2.0)
		var rx := floorf((cx - rw * 0.5) / p) * p
		var ry := by + 2.0 - float(r) * p
		draw_rect(Rect2(rx, ry, rw, p), roof_d if r == 0 or r == roof_rows - 1 else roof_m)
		if r == 0:
			# Upturned Edo eave corners
			draw_rect(Rect2(rx - 2.0, ry - p, 4.0, p), roof_d)
			draw_rect(Rect2(rx + rw - 2.0, ry - p, 4.0, p), roof_d)
		if snow > 0.16 and r >= roof_rows - 2:
			draw_rect(Rect2(rx + 2.0, ry, maxf(4.0, rw - 4.0), p), Color(snow_c.r, snow_c.g, snow_c.b, clampf(snow * 0.92, 0.0, 0.92)))

	var smoke_y := by - roof_h - 2.0
	if tier >= 2:
		var uw := body_w * 0.48
		var uh := 12.0
		var uy := by - roof_h - uh + 4.0
		draw_rect(Rect2(cx - uw * 0.5, uy, uw, uh), wall_c)
		draw_rect(Rect2(cx - 8.0, uy + 2.0, 16.0, 6.0), win_col)
		var ur_rows := 6
		for r in ur_rows:
			var rw := maxf(12.0, (uw + 14.0) - float(r) * 5.0)
			var ry := uy + 2.0 - float(r) * p
			draw_rect(Rect2(floorf((cx - rw * 0.5) / p) * p, ry, rw, p), tile_d if r == 0 else (tile_h if r == ur_rows - 1 else tile_m))
			if snow > 0.16 and r >= ur_rows - 2:
				draw_rect(Rect2(floorf((cx - rw * 0.5) / p) * p + 2.0, ry, maxf(4.0, rw - 4.0), p), snow_c)
		var peak_y := uy - float(ur_rows - 1) * p
		if tier >= 3:
			var gold := _tint(Color("dfaf52"), dark * 0.45, dusk * 0.45)
			draw_rect(Rect2(cx - 10.0, peak_y - 2.0, 4.0, 4.0), gold)
			draw_rect(Rect2(cx + 6.0, peak_y - 2.0, 4.0, 4.0), gold)
		smoke_y = peak_y - 2.0

	var smoke_c := Color(0.92, 0.89, 0.82) if dark < 0.5 else Color(0.68, 0.76, 0.88)
	for i in 4:
		var ph := fposmod(t * 0.14 + float(i) * 0.25, 1.0)
		var sx := floorf((cx + 14.0 + ph * 14.0 + sin(ph * 4.5 + float(i)) * 3.0) / p) * p
		var sy := floorf((smoke_y - ph * 26.0) / p) * p
		var a := sin(ph * PI) * 0.30
		draw_rect(Rect2(sx, sy, p * 2.0 if ph > 0.4 else p, p), Color(smoke_c.r, smoke_c.g, smoke_c.b, a))


func _draw_campfire(fx: float, fy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var flick := 0.88 + 0.12 * sin(t * 7.2) + 0.06 * cos(t * 11.5) if motion_enabled else 0.96
	var boost := 1.0 + _fire_stoke * 0.50 + (0.14 if is_bountiful else 0.0)
	var warm_boost := lerpf(0.66, 1.0, maxf(dark, dusk * 0.72)) * boost

	for ring in [Vector3(64.0, 15.0, 0.08), Vector3(40.0, 10.0, 0.13), Vector3(20.0, 6.0, 0.22)]:
		var pts := PackedVector2Array()
		for k in 20:
			var ang := TAU * float(k) / 20.0
			pts.append(Vector2(fx + cos(ang) * ring.x, fy + 1.0 + sin(ang) * ring.y))
		draw_colored_polygon(pts, Color(1.0, 0.72, 0.28, minf(0.48, ring.z * warm_boost * flick)))
	for hring in [Vector2(28.0, 0.09), Vector2(14.0, 0.16)]:
		draw_circle(Vector2(fx, fy - 6.0), hring.x, Color(1.0, 0.76, 0.32, minf(0.46, hring.y * warm_boost * flick)))

	var stone := _tint(Color("5d574f"), dark * 0.55, dusk * 0.45)
	var log_c := _tint(Color("4c3220"), dark * 0.45, dusk * 0.35)
	draw_rect(Rect2(fx - 12.0, fy, 4.0, 4.0), stone)
	draw_rect(Rect2(fx + 8.0, fy, 4.0, 4.0), stone)
	draw_rect(Rect2(fx - 6.0, fy + 2.0, 12.0, 2.0), stone.darkened(0.16))
	draw_rect(Rect2(fx - 8.0, fy + 1.0, 16.0, 2.0), log_c)
	draw_rect(Rect2(fx - 6.0, fy - 1.0, 12.0, 2.0), log_c.lightened(0.14))

	var tip_shift := roundf(sin(t * 9.0)) * p if motion_enabled else 0.0
	var flame_h := (14.0 if (_fire_stoke > 0.25 or is_bountiful) else 10.0) if (not motion_enabled or sin(t * 6.5) >= -0.2) else 8.0
	draw_rect(Rect2(fx - 6.0, fy - 4.0, 12.0, 4.0), Color("c44327"))
	draw_rect(Rect2(fx - 4.0, fy - 8.0, 8.0, 6.0), Color("eb842e"))
	draw_rect(Rect2(fx - 2.0 + tip_shift * 0.5, fy - flame_h, 4.0, 4.0), Color("f7bc46"))
	draw_rect(Rect2(fx - 2.0, fy - 4.0, 4.0, 4.0), Color("fff4c2"))


func _draw_foreground() -> void:
	var s := size
	if s.x < 60.0 or s.y < 60.0:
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
	var ember_n := 9 if is_bountiful else 5
	for i in ember_n:
		var ph := fposmod(t * 0.34 + float(i) * (1.0 / float(ember_n)), 1.0)
		var ex := floorf((fx + sin(ph * 5.0 + float(i) * 2.1) * 11.0) / p) * p
		var ey := floorf((fy - 8.0 - ph * 56.0) / p) * p
		var ea := sin(ph * PI) * (0.90 if dark > 0.3 else 0.66)
		_fg_layer.draw_rect(Rect2(ex, ey, p, p), Color(1.0, 0.86, 0.44, ea))
	for sp in _burst_sparks:
		var frac := clampf(float(sp.age) / maxf(0.01, float(sp.life)), 0.0, 1.0)
		var sx := floorf(float(sp.x) / p) * p
		var sy := floorf(float(sp.y) / p) * p
		_fg_layer.draw_rect(Rect2(sx, sy, p, p), Color(1.0, 0.90, 0.52, (1.0 - frac) * 0.95))

	# 2. Framing seasonal tree boughs
	_draw_framing_boughs(s, ground_y, dark, dusk, snow, t)

	# 3. Bountiful Celebration Overhead Paper Lantern Garland (庭院灯笼串 — 4h+ or rare Mithril!)
	if is_bountiful:
		_draw_celebration_lanterns(s, ground_y, dark, dusk, t)

	# 4. Real-time Weather & Seasonal Atmospheric Particles (snow, rain, petals, fireflies)
	_draw_atmosphere(s, ground_y, dark, dusk, snow, t)


func _draw_celebration_lanterns(s: Vector2, gy: float, dark: float, dusk: float, t: float) -> void:
	var p := 2.0
	var x0 := 30.0
	var x1 := s.x - 30.0
	var span := x1 - x0
	if span < 120.0:
		return
	var y_anchor := clampf(gy * 0.30, 36.0, 44.0)
	var sag := 16.0
	var cord_col := _tint(Color("4a3524"), dark * 0.5, dusk * 0.4)
	var segs := 20
	for k in segs:
		var u0 := float(k) / float(segs)
		var u1 := float(k + 1) / float(segs)
		var p0 := Vector2(x0 + span * u0, y_anchor + 4.0 * sag * u0 * (1.0 - u0))
		var p1 := Vector2(x0 + span * u1, y_anchor + 4.0 * sag * u1 * (1.0 - u1))
		_fg_layer.draw_line(p0, p1, cord_col, 1.5)

	var count := 7
	for i in count:
		var u := (float(i) + 0.5) / float(count)
		var lx := floorf((x0 + span * u) / p) * p
		var ly := floorf((y_anchor + 4.0 * sag * u * (1.0 - u)) / p) * p
		if lx < 168.0 and ly < 38.0:
			continue
		var sway := roundf(sin(t * 2.1 + float(i) * 1.1) * 1.4) * p if motion_enabled else 0.0
		var warm := (i % 2) == 1
		var glow_a := (0.20 if (dark > 0.35 or dusk > 0.30) else 0.12) * (0.90 + 0.10 * sin(t * 3.8 + float(i)) if motion_enabled else 1.0)
		var halo_c := Color(1.0, 0.80, 0.36, glow_a) if warm else Color(1.0, 0.52, 0.32, glow_a)
		_fg_layer.draw_circle(Vector2(lx + sway, ly + 8.0), 14.0, halo_c)
		_fg_layer.draw_circle(Vector2(lx + sway, ly + 8.0), 8.0, Color(halo_c.r, halo_c.g, halo_c.b, glow_a * 1.4))
		# Cord + black cap + glowing chōchin lantern body + tassel
		_fg_layer.draw_rect(Rect2(lx, ly, p, 4.0), cord_col)
		_fg_layer.draw_rect(Rect2(lx - 2.0 + sway, ly + 4.0, 6.0, 2.0), Color("2c2018"))
		var body_c := Color("f2b850") if warm else Color("d64834")
		var core_c := Color("fff1b8") if warm else Color("ff9e68")
		_fg_layer.draw_rect(Rect2(lx - 4.0 + sway, ly + 6.0, 10.0, 8.0), body_c)
		_fg_layer.draw_rect(Rect2(lx - 2.0 + sway, ly + 8.0, 6.0, 4.0), core_c)
		_fg_layer.draw_rect(Rect2(lx - 2.0 + sway, ly + 14.0, 6.0, 2.0), Color("2c2018"))
		_fg_layer.draw_rect(Rect2(lx + sway, ly + 16.0, p, 3.0), Color("d4a448"))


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

	_fg_layer.draw_rect(Rect2(4.0, gy - 48.0, 6.0, 56.0), bark)
	_fg_layer.draw_rect(Rect2(10.0, gy - 40.0, 16.0, 4.0), bark)
	for puff in [Vector4(8.0 + sw, gy - 60.0, 20.0, 13.0), Vector4(30.0 + sw, gy - 48.0, 15.0, 9.0), Vector4(-2.0, gy - 42.0, 14.0, 10.0)]:
		_draw_puff(puff.x, puff.y, puff.z, puff.w, c_d, c_m, c_h, snow, dark, dusk)

	_fg_layer.draw_rect(Rect2(s.x - 10.0, gy - 44.0, 6.0, 52.0), bark)
	for puff in [Vector4(s.x - 10.0 + sw, gy - 56.0, 20.0, 13.0), Vector4(s.x - 30.0 + sw, gy - 44.0, 15.0, 9.0)]:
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
	var mult := 2 if is_bountiful else 1
	# Subtle drifting fog / dense fog / warm dust haze veil across courtyard
	if _is_foggy():
		var dense := weather_id == 13
		var dusty := weather_id == 21
		var mist_c := _tint(Color("d6ba8a") if dusty else Color("dce6eb"), dark, dusk)
		var bands := 5 if dense else 3
		for bi in bands:
			var fy := gy - 12.0 - float(bi) * (18.0 if dense else 22.0)
			var drift := sin(t * (0.28 if dusty else (0.22 + float(bi) * 0.06)) + float(bi) * 1.7) * (36.0 if dusty else 28.0) if motion_enabled else 0.0
			var a := (0.18 if dense else (0.14 if dusty else 0.10)) * (1.0 - float(bi) * 0.12)
			_fg_layer.draw_rect(Rect2(drift - 32.0, fy, s.x + 64.0, 20.0 if dense else 14.0), Color(mist_c.r, mist_c.g, mist_c.b, a))
	# Sunshower rainbow arc across upper sky
	if _is_sunshower() and dark < 0.45:
		var rc := Vector2(s.x * 0.56, gy + 30.0)
		var rcols := [Color("e87266", 0.24), Color("f2bd63", 0.24), Color("8ac482", 0.22), Color("6aa9d4", 0.22)]
		for ri in rcols.size():
			_fg_layer.draw_arc(rc, 128.0 - float(ri) * 3.5, PI * 1.12, PI * 1.88, 28, rcols[ri], 2.5)
	# Rain, heavy storm, sunshower, sleet, or freezing rain
	if _is_rainy():
		var heavy := _is_stormy()
		var freezing := weather_id == 20
		var rain_n := 36 if heavy else (18 if _is_sunshower() else 24)
		var rain_col := Color(0.96, 0.92, 0.78, 0.40) if _is_sunshower() else (Color(0.86, 0.96, 1.0, 0.48) if freezing else Color(0.76, 0.85, 0.94, (0.44 if heavy else 0.34) if dark > 0.4 else (0.52 if heavy else 0.42)))
		var slant := -7.0 if heavy else -4.0
		var streak_h := 13.0 if heavy else 10.0
		for i in rain_n:
			var ph := fposmod(t * (1.28 if heavy else 0.95) + float(i) * 0.11, 1.0)
			var rx := floorf(fposmod(float(i) * 31.0 + ph * slant * 9.0, s.x) / p) * p
			var ry := floorf((ph * (gy + 32.0)) / p) * p
			_fg_layer.draw_line(Vector2(rx, ry), Vector2(rx + slant, ry + streak_h), rain_col, 1.0)
	# Occasional quiet lightning sheet flash in thunderstorms / typhoons
	if _is_stormy() and motion_enabled:
		var pulse := fposmod(t * 0.27, 1.0)
		if pulse < 0.045:
			var flash := sin(pulse / 0.045 * PI) * 0.16
			_fg_layer.draw_rect(Rect2(0.0, 0.0, s.x, gy), Color(0.90, 0.95, 1.0, flash))
	# Hail pellets
	if _is_hail():
		var hail_col := Color(0.88, 0.96, 1.0, 0.76)
		for i in 22:
			var ph := fposmod(t * 1.45 + float(i) * 0.14, 1.0)
			var hx := floorf(fposmod(float(i) * 39.0 - ph * 26.0, s.x) / p) * p
			var hy := floorf((ph * (gy + 28.0)) / p) * p
			_fg_layer.draw_rect(Rect2(hx, hy, p * 1.5, p * 1.5), hail_col)
	# Snowfall / blizzard / winter sleet
	if _is_snowy() or snow > 0.22:
		var blizzard := weather_id == 11
		var snow_n := (28 if blizzard else 18) * mult
		for i in snow_n:
			var ph := fposmod(t * ((0.24 if blizzard else 0.13) + fposmod(float(i) * 0.03, 0.09)) + float(i) * 0.17, 1.0)
			var drift_x := (-ph * 48.0) if blizzard else (sin(t * 1.4 + float(i)) * 8.0)
			var sx := floorf(fposmod(float(i) * 43.0 + drift_x, s.x) / p) * p
			var sy := floorf((ph * (gy + 52.0)) / p) * p
			_fg_layer.draw_rect(Rect2(sx, sy, p, p), Color(0.95, 0.97, 1.0, sin(ph * PI) * 0.84))
	elif _is_frosty():
		for i in 18:
			var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 2.1 + float(i) * 1.9)) if motion_enabled else 0.72
			var fx := floorf((s.x * (0.05 + fposmod(float(i) * 0.19, 0.90))) / p) * p
			var fy := floorf((gy + 4.0 + fposmod(float(i) * 9.0, 26.0)) / p) * p
			_fg_layer.draw_rect(Rect2(fx, fy, p, p), Color(0.84, 0.95, 1.0, 0.68 * tw))
	elif not _is_rainy() and (season == 0 or season == 2):
		var lc := Color("f5c4ce") if season == 0 else Color("df7540")
		lc = lc.lerp(Color("8a6f82"), dark * 0.42)
		for i in 10 * mult:
			var ph := fposmod(t * 0.10 + float(i) * 0.19, 1.0)
			var lx := floorf(fposmod(float(i) * 67.0 + ph * 52.0 + sin(t * 2.0 + float(i)) * 10.0, s.x) / p) * p
			var ly := floorf((ph * (gy + 46.0)) / p) * p
			_fg_layer.draw_rect(Rect2(lx, ly, p * 2.0, p), Color(lc.r, lc.g, lc.b, sin(ph * PI) * 0.78))
	if not _is_stormy() and ((season == 1 and (dark > 0.22 or dusk > 0.22)) or is_bountiful):
		var ff_n := 14 if is_bountiful else 10
		for i in ff_n:
			var pulse := pow(maxf(0.0, 0.5 + 0.5 * sin(t * 2.4 + float(i) * 1.7)), 2.0) if motion_enabled else 0.74
			var fx := floorf((s.x * (0.08 + fposmod(float(i) * 0.17, 0.84)) + sin(t + float(i)) * 9.0) / p) * p
			var fy := floorf((gy - 22.0 + fposmod(float(i) * 11.0, 42.0)) / p) * p
			var fc := Color(1.0, 0.94, 0.54, pulse * 0.86) if is_bountiful else Color(0.95, 1.0, 0.65, pulse * 0.86)
			_fg_layer.draw_rect(Rect2(fx, fy, p, p), fc)
