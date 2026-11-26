@tool
extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
## Scene strip composition. Seasonal background and facility textures are replaceable.
const TOP := 32.0
const RAIL := 30.0
const TAB_WIDTH := 98.0
const TAB_COUNT := 2
signal clock_updated(minute: int)
signal storehouse_requested
signal dock_snap_requested
signal npc_clicked(npc_id: String)
const Calendar = preload("res://scripts/views/camp_calendar.gd")
const ProceduralBuildings = preload("res://scripts/views/camp_buildings_procedural.gd")
const ProceduralFacilities = preload("res://scripts/views/camp_facilities_procedural.gd")
const CampVillagers = preload("res://scripts/views/camp_villagers.gd")
const CampBuildingFx = preload("res://scripts/views/camp_building_fx.gd")
const CampAmbientAudio = preload("res://scripts/views/camp_ambient_audio.gd")
const BUILDING_SHADER = preload("res://assets/ui/shaders/camp_building.gdshader")
const BACKDROP_SHADER = preload("res://assets/ui/shaders/camp_backdrop.gdshader")
signal environment_changed(conditions: Dictionary)
const DAY_CYCLE_SECONDS := Calendar.CYCLE
const FACILITY_STAGGER := {
	"pvp": 0.0,
	"forge": 0.25,
	"achievements": 0.50,
	"roster": 0.75,
	"camp": 1.0,
}
const STREETLAMP_SLOTS := [0.020, 0.218, 0.412, 0.598, 0.792]
var calendar := Calendar.new()
var weather := preload("res://scripts/views/camp_weather_transition.gd").new()
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")
const FoliageShader = preload("res://assets/ui/shaders/camp_foliage.gdshader")
var thunder_enabled := true
var ambient_audio_enabled := true
var ambient_audio: Node
var temperature := 0.0
var wind := 0.0
var current_minute := 480.0
var foliage: Array[TextureRect] = []
var conditions := {}
var phenomena := {}
var phenomena_vec := Vector4.ZERO
var celestial := {}
var celestial_vec := Vector4(0.5, 0.72, 0.25, -0.5)
var climate_blessing := {}
var active_festival_id := ""
var active_event_id := ""
var active_term_decor := ""
const MINUTES_PER_DAY := 1440
const STARTING_GAME_SECONDS := 400.0
var game_seconds := STARTING_GAME_SECONDS
var _clock_synced := false
var clock_offset_seconds := 0.0
var preview_minute := -1
## 顶栏仅展示有库存的资源，按内容收紧；窄窗口使用两行。
const RESOURCES := [
	{"key": "gold", "icon": "coin", "tip": "金币 · 招募、升级与营火扩建", "color": "gold"},
	{"key": "wood", "icon": "wood", "tip": "木材 · 通用建材与神射手强化", "color": "wood"},
	{"key": "iron", "icon": "iron", "tip": "铁锭 · 铁卫强化与营火扩建", "color": "iron"},
	{"key": "hide", "icon": "hide", "tip": "兽皮 · 刺客强化", "color": "wood"},
	{"key": "dust", "icon": "dust", "tip": "晶尘 · 法师强化", "color": "metals"},
	{"key": "ash", "icon": "ash", "tip": "圣灰 · 圣骑强化", "color": "iron"},
	{"key": "amber", "icon": "amber", "tip": "琥珀脂 · 统帅强化", "color": "gold"},
	{"key": "metals", "icon": "metal", "tip": "秘银 · 突破与觉醒，星台每 12 小时凝 1 枚", "color": "metals"},
]
## 顶栏底是米色羊皮纸（#eee6cc），数字必须是深色才看得见。
## 之前 iron 借用了 UI.INK —— 那是深色主题的浅米白 #e8dfcc，压在米色底上几乎完全隐形。
## 所有资源沿用场景里 Gold / Wood 的深色文字，保证羊皮纸底上的对比度。
const RESOURCE_COLORS := {
	"gold": Color("a56632"),
	"wood": Color("3c7865"),
	"iron": Color("454a52"),
	"metals": Color("3f5a72"),
}
const BASE_RESOURCES := {"gold": true, "wood": true}
var refs := {}
var nav := {}
var background_texture: Texture2D
var daylight := Vector3.ZERO
var scenery: Control
var foreground_scenery: Control
var building_fx: Control
var villagers: Control
var streetlamps_layer: Control
var streetlamps: Array[TextureRect] = []
var streetlamp_pack := {}
var contact_shadow_material: ShaderMaterial
var ground_light_receivers: Array[Control] = []
var ground_light_sources: Array[TextureRect] = []
var resource_width := 524.0
var resource_dividers: Array[Rect2] = []
var camp_progress_fraction := 0.0
var camp_upgrade_ready := false
var expedition_active := false
var expedition_settled := false
var expedition_fraction := -1.0
var active_page := ""
var _camp_plaque_rect := Rect2()
var _almanac_plaque_rect := Rect2()
var _resource_strip_rect := Rect2()
var _resources_hovered := false

func set_active_page(key: String) -> void:
	if active_page == key:
		return
	active_page = key
	for facility_key in ["roster", "camp", "achievements"]:
		if nav.has(facility_key):
			var btn: Control = nav[facility_key]
			btn.self_modulate = Color(1.08, 1.04, 0.96) if facility_key == key else Color.WHITE
	queue_redraw()

func set_camp_upgrade_ready(ready: bool) -> void:
	if camp_upgrade_ready == ready:
		return
	camp_upgrade_ready = ready
	queue_redraw()

func is_resource_strip_point(point: Vector2) -> bool:
	return _resource_strip_rect.has_area() and _resource_strip_rect.has_point(point)

func _ready() -> void:
	set_process(false)
	focus_mode = Control.FOCUS_CLICK
	refs = Bindings.collect(self, "dock_ref")
	nav = Bindings.collect(self, "dock_nav")
	scenery = $Scenery
	foreground_scenery = $ForegroundScenery
	_upgrade_contact_shadows()
	_mount_building_fx()
	_mount_streetlamps()
	_mount_villagers()
	ambient_audio = CampAmbientAudio.new()
	ambient_audio.name = "AmbientAudio"
	add_child(ambient_audio)
	ground_light_receivers.assign([
		scenery.get_node("GrassGround"),
		scenery.get_node("Path"),
		scenery.get_node("LeafPiles"),
	])
	if foreground_scenery != null and foreground_scenery.has_node("MossRock01"):
		var rock: TextureRect = foreground_scenery.get_node("MossRock01")
		var rock_mat := ShaderMaterial.new()
		rock_mat.shader = BACKDROP_SHADER
		rock_mat.set_shader_parameter("receive_ground_light", true)
		rock.material = rock_mat
		ground_light_receivers.append(rock)
	for art in find_children("*", "TextureRect", true, false):
		if art.name == "TownLantern":
			continue
		if art.texture is AnimatedTexture and art.material is ShaderMaterial and art.material.shader == FoliageShader:
			foliage.append(art)
		if art.material is ShaderMaterial and art.material.shader == FoliageShader and not ground_light_receivers.has(art):
			ground_light_receivers.append(art)
		if (art.get_meta("camp_artwork", false) or art.has_meta("ground_light")) and not ground_light_receivers.has(art):
			ground_light_receivers.append(art)
		if art.has_meta("ground_light") and not ground_light_sources.has(art):
			ground_light_sources.append(art)
	_ensure_extra_resources()
	if has_node("Forge/Plaque"):
		# Forge building remains visible as living smithy scenery; hide its unclickable plaque.
		$Forge/Plaque.visible = false
	_style_chrome()
	if not Engine.is_editor_hint():
		calendar.origin = 0
		$DaylightTimer.timeout.connect(_sync_daylight)
		$DaylightTimer.start()
		_sync_daylight()
	for button in [nav.codex, nav.expedition, refs.camp_shortcut, nav.almanac, nav.settings, refs.compact_dock, refs.hide_dock, refs.quit]:
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.button_down.connect(queue_redraw)
		button.button_up.connect(queue_redraw)
		if button.toggle_mode:
			button.toggled.connect(func(_pressed): queue_redraw())
	mouse_exited.connect(func():
		if _resources_hovered:
			_resources_hovered = false
			queue_redraw())
	resized.connect(arrange)
	arrange()


func _upgrade_contact_shadows() -> void:
	contact_shadow_material = ShaderMaterial.new()
	contact_shadow_material.shader = BACKDROP_SHADER
	contact_shadow_material.set_shader_parameter("contact_shadow", true)
	for node in find_children("ContactShadow", "ColorRect", true, false):
		node.material = contact_shadow_material


func _mount_building_fx() -> void:
	if is_instance_valid(building_fx):
		return
	var layer: Control = CampBuildingFx.new()
	layer.name = "CampBuildingFx"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.offset_left = RAIL
	layer.offset_top = 32.0
	layer.offset_right = -RAIL
	layer.offset_bottom = -1.0
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_meta("camp_fx_motion", true)
	add_child(layer)
	if has_node("Atmosphere"):
		move_child(layer, $Atmosphere.get_index())
	building_fx = layer


func _mount_streetlamps() -> void:
	if foreground_scenery == null:
		return
	# Retire legacy single illustrated TownLantern in favor of 5 crisp procedural pixel-art streetlamps.
	if foreground_scenery.has_node("TownLantern"):
		foreground_scenery.get_node("TownLantern").hide()
	if not is_instance_valid(streetlamps_layer):
		streetlamps_layer = Control.new()
		streetlamps_layer.name = "StreetLamps"
		streetlamps_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		streetlamps_layer.offset_left = RAIL
		streetlamps_layer.offset_top = 32.0
		streetlamps_layer.offset_right = -RAIL
		streetlamps_layer.offset_bottom = -1.0
		streetlamps_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		streetlamps_layer.clip_contents = true
		add_child(streetlamps_layer)
		if has_node("Atmosphere"):
			move_child(streetlamps_layer, $Atmosphere.get_index())
	streetlamps.clear()
	streetlamp_pack = ProceduralBuildings.streetlamp_pack(maxi(1, headquarters_level))
	for i in STREETLAMP_SLOTS.size():
		var lamp := TextureRect.new()
		lamp.name = "StreetLamp%d" % i
		lamp.texture = streetlamp_pack.texture
		lamp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lamp.stretch_mode = TextureRect.STRETCH_SCALE
		lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lamp.set_meta("ground_light", Vector4(0.5, 0.94, 3.6, 1.15))
		lamp.set_meta("camp_streetlamp", true)
		lamp.set_meta("camp_shader_motion", true)
		var mat := ShaderMaterial.new()
		mat.shader = BUILDING_SHADER
		mat.set_shader_parameter("preserve_base_color", true)
		mat.set_shader_parameter("is_streetlamp", 1.0)
		mat.set_shader_parameter("use_procedural_roof", bool(streetlamp_pack.get("has_roof", false)))
		if streetlamp_pack.get("roof_mask") != null:
			mat.set_shader_parameter("roof_mask", streetlamp_pack.roof_mask)
		mat.set_shader_parameter("use_procedural_light", bool(streetlamp_pack.get("has_light", false)))
		if streetlamp_pack.get("light_mask") != null:
			mat.set_shader_parameter("light_mask", streetlamp_pack.light_mask)
		lamp.material = mat
		var shadow := ColorRect.new()
		shadow.name = "ContactShadow"
		shadow.show_behind_parent = true
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shadow.color = Color(0.14, 0.12, 0.10, 0.28)
		shadow.material = contact_shadow_material
		lamp.add_child(shadow)
		streetlamps_layer.add_child(lamp)
		streetlamps.append(lamp)

## X is darkness, Y is twilight and Z is the direction of the low sun.
static func daylight_at(seconds: float) -> Vector3:
	var angle := fposmod(seconds, DAY_CYCLE_SECONDS) * TAU / DAY_CYCLE_SECONDS
	var darkness := (1.0 - cos(angle)) * 0.5
	var twilight := 1.0 - smoothstep(0.0, 0.46, absf(darkness - 0.48))
	return Vector3(darkness, twilight, sin(angle))

# The existing cycle starts at noon. The settings control uses midnight as zero.
static func _phase_for_minute(minute: int) -> float:
	return (float(minute) / MINUTES_PER_DAY - 0.5) * DAY_CYCLE_SECONDS

func set_game_clock(seconds: float) -> void:
	var clamped := maxf(0.0, seconds)
	var day_before := int(conditions.get("day", -1))
	var first_sync := not _clock_synced
	var moved := absf(clamped - game_seconds) >= 0.25
	game_seconds = clamped
	_clock_synced = true
	var base_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	if calendar.origin != 0 and base_day + calendar.origin < 1:
		# Heal legacy or out-of-range offsets instead of locking the player on Day 1 forever.
		calendar.origin = 0
	var next_day := maxi(1, base_day + calendar.origin)
	if first_sync or moved or next_day != day_before:
		_sync_daylight()


func advance_game_clock(delta: float) -> void:
	if delta <= 0.0 or not _clock_synced:
		return
	var prev_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	game_seconds += delta
	var curr_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	if preview_minute < 0 and curr_day != prev_day:
		_sync_daylight()


func restore_environment(values: Dictionary) -> void:
	var stored: Variant = values.get("camp_environment", {})
	var state: Dictionary = stored if stored is Dictionary else {}
	var offset: Variant = values.get("camp_clock_offset", 0.0)
	preview_minute = -1
	clock_offset_seconds = 0.0
	if (offset is float or offset is int) and is_finite(float(offset)):
		clock_offset_seconds = fposmod(float(offset), DAY_CYCLE_SECONDS)
	calendar.origin = 0
	var origin: Variant = state.get("origin")
	var cal_ver := int(state.get("calendar_version", 1))
	var valid_origin: bool = state.get("developer", false) == true and origin is int and absi(int(origin)) <= 120000
	if cal_ver < 2 and origin is int and origin < -1000:
		# Legacy Unix-epoch origins (around -1.47M) would clamp every advancing day to Day 1.
		valid_origin = false
	if valid_origin:
		calendar.origin = int(origin)
	calendar.season_override = _read_override(state, "season", Calendar.SEASONS.size())
	calendar.weather_override = _read_override(state, "weather", Calendar.WEATHERS.size())
	calendar.overrides.clear()
	var overrides: Variant = state.get("overrides", {})
	if overrides is Dictionary and state.get("developer", false) == true:
		for key in ["wind", "direction", "rain", "snow", "temperature"]:
			var value: Variant = overrides.get(key)
			var low := -20 if key == "temperature" else 0
			var high := 40 if key == "temperature" else (1 if key == "direction" else 100)
			if value is int and value >= low and value <= high:
				calendar.overrides[key] = value
	conditions = {}
	var saved: Variant = state.get("transition", {})
	_sync_daylight(-1.0, false, saved if saved is Dictionary else {})
	scenery.get_node("FallingLeaves").restore(state.get("leaf_piles"), conditions.day, calendar.season_override >= 0)

func _read_override(state: Dictionary, key: String, count: int) -> int:
	var selection: Variant = state.get(key, -1)
	return selection if selection is int and selection >= -1 and selection < count and state.get("developer", false) == true else -1

func refresh_environment() -> void:
	_sync_daylight(-1.0, true)

func set_calendar_date(date: Dictionary) -> void:
	var target_day := Calendar.date_number(date)
	var base_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	calendar.origin = target_day - base_day
	refresh_environment()

func preview_clock(minute: int) -> void:
	preview_minute = clampi(minute, 0, MINUTES_PER_DAY - 1)
	_sync_daylight()

func resume_clock() -> void:
	var target_frac := float(preview_minute) / float(MINUTES_PER_DAY)
	var selected_day := int(conditions.get("day", 1))
	clock_offset_seconds = fposmod(target_frac * DAY_CYCLE_SECONDS - game_seconds, DAY_CYCLE_SECONDS)
	var effective := maxf(0.0, game_seconds + clock_offset_seconds)
	calendar.origin = selected_day - Calendar.game_day(effective)
	preview_minute = -1
	_sync_daylight()

func _process(_delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	var effective := maxf(0.0, game_seconds + clock_offset_seconds)
	if preview_minute < 0 and maxi(1, Calendar.game_day(effective) + calendar.origin) != conditions.get("day", 1):
		_sync_daylight()
	else:
		_update_weather(now)

func set_thunder_enabled(enabled: bool) -> void:
	thunder_enabled = enabled
	$Thunder.set_strength(weather.storm.z if enabled else 0.0)

func set_ambient_audio_enabled(enabled: bool) -> void:
	ambient_audio_enabled = enabled
	if is_instance_valid(ambient_audio):
		ambient_audio.set_enabled(enabled)
		if enabled:
			ambient_audio.set_conditions(weather.rates.x, wind, int(conditions.get("season", 0)), daylight.x, weather.rates.y)

func _update_weather(now: float) -> void:
	weather.sample(now)
	scenery.get_node("FallingLeaves").set_surface(weather.wetness + weather.ice, weather.snow_depth.y)
	$Thunder.set_strength(weather.storm.z if thunder_enabled else 0.0)
	RenderingServer.global_shader_parameter_set(&"camp_precipitation", weather.rates)
	RenderingServer.global_shader_parameter_set(&"camp_storm", weather.storm)
	RenderingServer.global_shader_parameter_set(&"camp_wetness", weather.wetness)
	RenderingServer.global_shader_parameter_set(&"camp_ice", Vector2(weather.ice, weather.crust))
	RenderingServer.global_shader_parameter_set(&"camp_roof_drip", weather.roof_drip)
	RenderingServer.global_shader_parameter_set(&"camp_snow_depth", weather.snow_depth)
	RenderingServer.global_shader_parameter_set(&"camp_climate", Vector4(conditions.season, weather.sky.x, weather.sky.y, weather.sky.z))
	_sync_facility_lighting()
	set_process(weather.active)

func _update_wind(value: float) -> void:
	wind = value
	RenderingServer.global_shader_parameter_set(&"camp_wind", value)
	scenery.get_node("FallingLeaves").set_conditions(conditions.season, value)
	_sync_villagers_env()
	for plant in foliage:
		var speed := absf(value) * 1.6
		if plant.get_meta("camp_wind_speed", -1.0) != speed:
			plant.set_meta("camp_wind_speed", speed)
			TextureMotion.configure_texture(plant, plant.get_meta("camp_motion_enabled", true))
			plant.texture.speed_scale = speed

func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)
	if is_instance_valid(scenery) and scenery.has_method("set_motion_enabled"):
		scenery.set_motion_enabled(enabled)
	scenery.get_node("FallingLeaves").set_motion_enabled(enabled)
	if is_instance_valid(building_fx):
		building_fx.set_motion_enabled(enabled)
	if is_instance_valid(villagers):
		villagers.set_motion_enabled(enabled)

func _sync_daylight(explicit_game_seconds := -1.0, manual := false, saved: Dictionary = {}) -> void:
	var wall_now := Time.get_unix_time_from_system()
	var base_seconds := explicit_game_seconds if explicit_game_seconds >= 0.0 else game_seconds
	var effective_seconds := maxf(0.0, base_seconds + clock_offset_seconds)
	var day := maxi(1, Calendar.game_day(effective_seconds) + calendar.origin)
	if preview_minute >= 0 and not manual:
		day = int(conditions.get("day", day))
	if manual or conditions.get("day") != day:
		var previous_day: int = int(conditions.get("day", day + 1))
		conditions = calendar.conditions(day)
		var forecast: int = int(conditions.weather)
		var rates := calendar.precipitation(forecast)
		if manual:
			weather.sample(wall_now)
			_set_thermal_clock(int(conditions.season), effective_seconds, wall_now, day, forecast, wind)
			weather.change_to(forecast, wall_now, rates)
		else:
			_resume_weather(previous_day, day, wall_now, effective_seconds, saved)
		environment_changed.emit(conditions)
	var day_frac := fposmod(effective_seconds, DAY_CYCLE_SECONDS) / DAY_CYCLE_SECONDS
	var minute := floori(day_frac * MINUTES_PER_DAY + 0.000001) % MINUTES_PER_DAY
	var phase := fposmod((day_frac - 0.5) * DAY_CYCLE_SECONDS, DAY_CYCLE_SECONDS)
	if preview_minute >= 0:
		minute = preview_minute
		phase = _phase_for_minute(minute)
	current_minute = float(minute)
	_update_wind(calendar.wind_at(day, minute))
	var desired_thermal_offset := effective_seconds - wall_now - DAY_CYCLE_SECONDS * 0.5
	if weather.held_minute != preview_minute or not is_equal_approx(weather.clock_offset, desired_thermal_offset):
		weather.sample(wall_now)
	_set_thermal_clock(int(conditions.season), effective_seconds, wall_now, day, int(conditions.weather), wind)
	_update_weather(wall_now)
	temperature = weather.temperature_at(wall_now)
	var season: int = int(conditions.season)
	var term_name: String = String(conditions.get("solar_term_name", ""))
	var hh := (minute / 60) % 24
	var mm := minute % 60
	var summary := "%s %d°C · %02d:%02d" % [Calendar.SEASONS[season].left(1), roundi(temperature), hh, mm]
	var weather_name: String = Calendar.WEATHERS[int(conditions.weather)].name
	$Almanac/Summary/SeasonIcon.season = season
	$Almanac/Summary/Temperature.text = summary
	$Almanac/Summary/WeatherIcon.weather = int(conditions.weather)
	$Almanac/Summary/Forecast.text = weather_name
	var feels := Calendar.feels_like_at(temperature, wind, int(conditions.weather))
	var moon_name: String = String(conditions.get("moon_name", "满月"))
	daylight = daylight_at(phase)
	celestial = Calendar.celestial_at(day, season, current_minute)
	celestial_vec = celestial.vector
	active_festival_id = String(conditions.get("festival_id", ""))
	active_event_id = String(conditions.get("special_event_id", ""))
	active_term_decor = String(conditions.get("solar_term_decor", ""))
	phenomena = Calendar.phenomena_at(day, season, int(conditions.weather), current_minute, wind, temperature, daylight.x)
	phenomena_vec = phenomena.vector
	# Also surface a natural post-rain rainbow whenever rain clears in daytime while ground stays damp.
	if int(conditions.weather) in [0, 1] and weather.wetness >= 0.14 and weather.rates.x <= 0.35 and weather.target_rates.x < 0.12 and daylight.x < 0.58:
		var wet_rb := clampf(smoothstep(0.14, 0.45, weather.wetness) * (1.0 - smoothstep(0.32, 0.58, daylight.x)), 0.0, 1.0)
		phenomena_vec.x = maxf(phenomena_vec.x, wet_rb)
	climate_blessing = Calendar.climate_blessing_at(day, season, int(conditions.weather), current_minute, active_festival_id, active_event_id)
	var extra_hint := ""
	var occ_name := String(conditions.get("occasion_name", ""))
	if not occ_name.is_empty():
		var occ_prefix := "节庆" if String(conditions.get("occasion_kind", "")) == "festival" else "事件"
		extra_hint += "\n%s：%s" % [occ_prefix, occ_name]
	var bl_title := String(climate_blessing.get("title", ""))
	if not bl_title.is_empty():
		extra_hint += "\n天时：%s（%s）" % [bl_title, String(climate_blessing.get("short", ""))]
	var ph_tag := String(phenomena.get("highlight_tag", ""))
	if not ph_tag.is_empty():
		extra_hint += " · %s" % ph_tag
	var occ_acc := ("，%s" % occ_name) if not occ_name.is_empty() else ""
	nav.almanac.accessibility_name = "营地历书，%s %s%s，%s，%s，%.1f°C" % [Calendar.SEASONS[season], term_name, occ_acc, moon_name, weather_name, temperature]
	nav.almanac.tooltip_text = "%s · %s · %s\n气温 %.1f°C（体感 %.1f°C） · %s%s" % [String(conditions.get("date_label", "")), term_name, moon_name, temperature, feels, weather_name, extra_hint]
	$Almanac/Summary/WeatherIcon.night = daylight.x >= 0.5
	_arrange_top_left()
	clock_updated.emit(minute)
	RenderingServer.global_shader_parameter_set(&"camp_daylight", daylight)
	RenderingServer.global_shader_parameter_set(&"camp_moon", Vector2(float(conditions.get("moon_phase", 0.5)), float(conditions.get("moon_illumination", 1.0))))
	RenderingServer.global_shader_parameter_set(&"camp_phenomena", phenomena_vec)
	RenderingServer.global_shader_parameter_set(&"camp_celestial", celestial_vec)
	var intra_dict: Dictionary = phenomena.get("intraday", {})
	var eff_frost := maxf(weather.frost, float(intra_dict.get("frost_now", 0.0)) * 0.65)
	RenderingServer.global_shader_parameter_set(&"camp_frost", clampf(eff_frost, 0.0, 1.0))
	var intra_mist: float = float(intra_dict.get("mist_boost", 0.0))
	if intra_mist > 0.01 and calendar.weather_override < 0:
		RenderingServer.global_shader_parameter_set(&"camp_climate", Vector4(conditions.season, weather.sky.x, weather.sky.y, clampf(weather.sky.z + intra_mist, 0.0, 2.0)))
	if is_instance_valid(ambient_audio):
		ambient_audio.set_conditions(weather.rates.x, wind, season, daylight.x, weather.rates.y)
	RenderingServer.global_shader_parameter_set(&"camp_night_schedule", Calendar.night_schedule_vec4(current_minute, 0.5))
	_sync_facility_lighting()
	queue_redraw()

func _sync_villagers_env(snap := false) -> void:
	if is_instance_valid(scenery) and scenery.has_method("set_environment"):
		scenery.set_environment(daylight, int(conditions.get("season", 0)), weather.sky.x, weather.snow_depth.y, wind)
	if is_instance_valid(villagers):
		if villagers.has_method("set_occasion"):
			villagers.set_occasion(active_festival_id, active_event_id, active_term_decor)
		villagers.set_environment(
			daylight,
			wind,
			current_minute,
			int(conditions.get("season", 0)),
			int(conditions.get("weather", 0)),
			weather.rates.x,
			weather.rates.y,
			weather.target_rates.x,
			weather.target_rates.y,
			weather.storm,
			weather.snow_depth.y,
			weather.wetness,
			temperature,
			snap,
			phenomena_vec,
			float(conditions.get("moon_illumination", 0.5)),
			weather.sky.x,
			weather.sky.z
		)
	if is_instance_valid(building_fx):
		if building_fx.has_method("set_occasion"):
			building_fx.set_occasion(active_festival_id, active_event_id, active_term_decor)
		building_fx.set_environment(daylight, wind, int(conditions.get("season", 0)), current_minute, weather.rates.x, weather.storm, phenomena_vec)


func set_occasion_override(fest_id: String, ev_id: String) -> void:
	calendar.festival_override = fest_id
	calendar.event_override = ev_id
	refresh_environment()

func _sync_facility_lighting() -> void:
	var sched_global := Calendar.night_schedule(current_minute, 0.5)
	RenderingServer.global_shader_parameter_set(&"camp_night_schedule", Vector4(
		float(sched_global.window_lit),
		float(sched_global.plaque_lamp),
		float(sched_global.street_lamp),
		float(sched_global.forge_hearth)
	))
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		if nav.has(key) and nav[key].has_method("set_environment_light"):
			var s := Calendar.night_schedule(current_minute, float(FACILITY_STAGGER.get(key, 0.5)))
			nav[key].set_environment_light(daylight, weather.sky.x, float(s.window_lit), float(s.plaque_lamp), float(s.forge_hearth))
	for lamp in streetlamps:
		if lamp.material is ShaderMaterial:
			lamp.material.set_shader_parameter("window_lit", 0.0)
			lamp.material.set_shader_parameter("plaque_lit", float(sched_global.street_lamp))
			lamp.material.set_shader_parameter("hearth_lit", 0.0)
	_sync_villagers_env()
	_update_ground_lights()

func set_camp_progress(fraction: float, remaining := 0.0, yield_hint := "") -> void:
	var clamped := clampf(fraction, 0.0, 1.0)
	if not is_equal_approx(camp_progress_fraction, clamped):
		camp_progress_fraction = clamped
		queue_redraw()
	if refs.has("camp_shortcut"):
		var seconds := ceili(maxf(0.0, remaining))
		if yield_hint.is_empty():
			refs.camp_shortcut.tooltip_text = "打开本阵 · 下次产出 %d 秒" % seconds if seconds > 0 else "打开本阵"
		else:
			refs.camp_shortcut.tooltip_text = "打开本阵\n下次产出 %d 秒 · %s" % [seconds, yield_hint]

func set_expedition_status(active: bool, settled: bool, fraction := -1.0, hint := "") -> void:
	var measured := clampf(fraction, 0.0, 1.0) if active and is_finite(fraction) and fraction >= 0.0 else -1.0
	var changed := expedition_active != active or expedition_settled != settled or not is_equal_approx(expedition_fraction, measured)
	expedition_active = active
	expedition_settled = settled and not active
	expedition_fraction = measured
	if nav.has("expedition"):
		if expedition_active:
			nav.expedition.tooltip_text = "远征进行中 · %s" % hint if not hint.is_empty() else "远征进行中"
		elif expedition_settled:
			nav.expedition.tooltip_text = "远征已结束，点击查看战果"
		else:
			nav.expedition.tooltip_text = "远征地图"
	if changed:
		queue_redraw()

func _set_thermal_clock(season: int, effective_seconds := game_seconds + clock_offset_seconds, wall_now := Time.get_unix_time_from_system(), day_num := -1, forecast_id := -1, wind_val := 0.0) -> void:
	weather.held_temperature = calendar.overrides.get("temperature", NAN)
	weather.season = season
	weather.day = day_num if day_num >= 1 else int(conditions.get("day", 1))
	weather.weather_id = forecast_id if forecast_id >= 0 else int(conditions.get("weather", 0))
	weather.wind_strength = wind_val
	weather.held_minute = preview_minute
	weather.clock_offset = effective_seconds - wall_now - DAY_CYCLE_SECONDS * 0.5

func _resume_weather(previous_day: int, day: int, now: float, effective_seconds: float, saved: Dictionary) -> void:
	var day_elapsed := fposmod(effective_seconds, DAY_CYCLE_SECONDS)
	var midnight := now - day_elapsed
	# Each uninterrupted forecast spans a complete warm and cold phase.
	# Reconstruct the two preceding days when there is no recent checkpoint.
	var first := maxi(1, day - 2)
	if calendar.overrides.get("temperature", 1) <= 0:
		first = maxi(1, mini(first, previous_day))
		var tick: Variant = saved.get("surface_tick")
		if tick is int and tick >= 0 and tick <= now and saved.get("day") is int:
			var saved_day := int(saved.get("day"))
			if saved_day >= 1 and saved_day <= day:
				first = mini(first, saved_day)
	var continuing := previous_day >= first and previous_day < day
	if continuing:
		first = previous_day
	elif saved.get("day") is int and int(saved.day) >= first and int(saved.day) <= day:
		first = int(saved.day)
	var state := calendar.conditions(first)
	var rates := calendar.precipitation(int(state.weather))
	var start := midnight - (day - first) * DAY_CYCLE_SECONDS
	_set_thermal_clock(state.season, effective_seconds, start, int(state.day), int(state.weather), wind)
	if not continuing:
		var until := minf(now, start + DAY_CYCLE_SECONDS)
		if not weather.restore(saved, first, state.weather, until, rates):
			weather.settle(state.weather, rates, start)
	if is_finite(weather.held_temperature) and calendar.weather_override >= 0:
		# A pinned forecast and temperature use identical surface physics across midnight.
		_set_thermal_clock(conditions.season, effective_seconds, now, day, int(conditions.weather), wind)
		return
	for next_day in range(first + 1, day + 1):
		start += DAY_CYCLE_SECONDS
		weather.sample(start)
		state = calendar.conditions(next_day)
		_set_thermal_clock(state.season, effective_seconds, start, int(state.day), int(state.weather), wind)
		weather.change_to(state.weather, start, calendar.precipitation(state.weather))

## 同时提供 game_ref 与 dock_ref，供界面绑定和资源变化反馈使用。
func _ensure_extra_resources() -> void:
	for entry in RESOURCES:
		var key := String(entry.key)
		var icon_key := String(key) + "_icon"
		if not (refs.has(key) and refs.has(icon_key)):
			var label := Label.new()
			label.name = key.capitalize()
			label.theme_type_variation = "CaptionLabel"
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			label.add_theme_color_override("font_color", RESOURCE_COLORS[String(entry.color)])
			label.add_theme_font_size_override("font_size", 12)
			label.tooltip_text = String(entry.tip)
			label.set_meta("dock_ref", key)
			label.set_meta("game_ref", key)
			add_child(label)
			refs[key] = label
			var rect := TextureRect.new()
			rect.name = key.capitalize() + "Icon"
			rect.texture = UI.icon(String(entry.icon))
			rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			rect.tooltip_text = String(entry.tip)
			rect.set_meta("dock_ref", icon_key)
			rect.set_meta("game_ref", icon_key)
			add_child(rect)
			refs[icon_key] = rect
		for ctrl in [refs[key], refs[icon_key]]:
			if not ctrl.has_meta("_storehouse_wired"):
				ctrl.set_meta("_storehouse_wired", true)
				ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
				ctrl.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
				ctrl.mouse_entered.connect(func():
					_resources_hovered = true
					queue_redraw())
				ctrl.mouse_exited.connect(func():
					var det := get_global_transform_with_canvas().determinant()
					if is_zero_approx(det) or not is_resource_strip_point(get_local_mouse_position()):
						_resources_hovered = false
						queue_redraw())
				ctrl.gui_input.connect(func(event: InputEvent):
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						storehouse_requested.emit()
						ctrl.accept_event())

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	resource_width = minf(524, (size.x - TAB_WIDTH * TAB_COUNT) / 2 - 12)
	_arrange_top_left()
	_arrange_resources()
	_arrange_headquarters()
	_arrange_streetlamps()
	_update_ground_lights()
	var canopies := Vector3(
		scenery.get_node("CherryTree01").get_global_rect().get_center().x,
		scenery.get_node("MapleTree01").get_global_rect().get_center().x,
		scenery.get_node("Ginkgo02").get_global_rect().get_center().x)
	for terrain in [scenery.get_node("GrassGround"), scenery.get_node("Path")]:
		terrain.material.set_shader_parameter("canopy_centers", canopies)
	if has_node("Atmosphere"):
		$Atmosphere.material.set_shader_parameter("extent", $Atmosphere.size)
	queue_redraw()


func _arrange_top_left() -> void:
	if not has_node("CampBadge") or not has_node("CampShortcut") or not has_node("Almanac"):
		return
	var badge_box: HBoxContainer = $CampBadge
	var caption: Label = $CampBadge/Caption
	var level_node: Control = $CampBadge/Level
	badge_box.position = Vector2(8.0, 0.0)
	badge_box.size.y = TOP
	var cap_w := ceilf(caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x)
	var lv_w := maxf(34.0, level_node.get_combined_minimum_size().x)
	var camp_w := clampf(4.0 + cap_w + 5.0 + lv_w + 18.0, 86.0, 118.0)
	var camp_btn: Button = $CampShortcut
	camp_btn.position = Vector2(4.0, 3.0)
	camp_btn.size = Vector2(camp_w, TOP - 6.0)
	_camp_plaque_rect = Rect2(camp_btn.position, camp_btn.size)

	var almanac_btn: Button = $Almanac
	var temp_lbl: Label = $Almanac/Summary/Temperature
	var forecast_lbl: Label = $Almanac/Summary/Forecast
	var temp_w := ceilf(temp_lbl.get_theme_font("font").get_string_size(temp_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, temp_lbl.get_theme_font_size("font_size")).x)
	var fore_w := ceilf(forecast_lbl.get_theme_font("font").get_string_size(forecast_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, forecast_lbl.get_theme_font_size("font_size")).x)
	var ax := _camp_plaque_rect.end.x + 8.0
	var max_right := size.x * 0.5 - TAB_WIDTH - 10.0
	var ideal_w := 8.0 + 16.0 + 5.0 + temp_w + 6.0 + 17.0 + 5.0 + fore_w + 18.0
	var aw := clampf(ideal_w, 120.0, maxf(120.0, max_right - ax))
	almanac_btn.position = Vector2(ax, 3.0)
	almanac_btn.size = Vector2(aw, TOP - 6.0)
	_almanac_plaque_rect = Rect2(almanac_btn.position, almanac_btn.size)


func _facility_visual_span(facility_name: String, origin_x: float) -> Vector2:
	if not has_node(facility_name):
		return Vector2(-1.0, -1.0)
	var btn: Button = get_node(facility_name)
	var min_x := 1e9
	var max_x := -1e9
	for node in btn.art_nodes():
		var art: TextureRect = node
		if not art.visible:
			continue
		var vis: Rect2 = art.get_meta("camp_visible_rect", Rect2(Vector2.ZERO, art.size))
		if vis.size.x <= 0.0:
			continue
		var gx: float = btn.position.x + art.position.x + vis.position.x - origin_x
		min_x = minf(min_x, gx)
		max_x = maxf(max_x, gx + vis.size.x)
	if min_x >= max_x:
		return Vector2(-1.0, -1.0)
	return Vector2(min_x, max_x)


func _arrange_streetlamps() -> void:
	if foreground_scenery == null or streetlamps.is_empty():
		return
	var fg_size := foreground_scenery.size
	if fg_size.x < 120.0 or fg_size.y < 40.0:
		return
	var canvas_sz := Vector2(streetlamp_pack.get("canvas_size", Vector2i(20, 44)))
	var gy := float(streetlamp_pack.get("ground_y", 41))
	var lamp_h := clampf(fg_size.y * 0.28, 30.0, 38.0)
	var fit := lamp_h / maxf(canvas_sz.y, 1.0)
	var lamp_size := (canvas_sz * fit).round()
	var ground_y := fg_size.y - 21.0
	var layer_origin_x := streetlamps_layer.position.x if is_instance_valid(streetlamps_layer) else 36.0
	var spans := [
		_facility_visual_span("Roster", layer_origin_x),
		_facility_visual_span("Forge", layer_origin_x),
		_facility_visual_span("Camp", layer_origin_x),
		_facility_visual_span("Achievements", layer_origin_x),
		_facility_visual_span("Pvp", layer_origin_x),
	]
	var fx_lamps: Array[Vector2] = []
	for i in streetlamps.size():
		var lamp := streetlamps[i]
		var fallback_x := fg_size.x * float(STREETLAMP_SLOTS[i])
		var anchor_x := fallback_x
		if i == 0:
			if spans[0].x > 0.0:
				anchor_x = clampf(spans[0].x - lamp_size.x * 0.85, 14.0, maxf(14.0, spans[0].x - 8.0))
		elif i >= 1 and i <= 4:
			var left_span: Vector2 = spans[i - 1]
			var right_span: Vector2 = spans[i]
			if left_span.y > 0.0 and right_span.x > left_span.y + 8.0:
				anchor_x = (left_span.y + right_span.x) * 0.5
		anchor_x = roundf(clampf(anchor_x, 12.0, fg_size.x - 12.0))
		lamp.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		lamp.size = lamp_size
		lamp.position = Vector2(anchor_x - lamp_size.x * 0.5, ground_y - gy * fit).round()
		if lamp.has_node("ContactShadow"):
			var sh: ColorRect = lamp.get_node("ContactShadow")
			sh.position = Vector2(lamp_size.x * 0.16, gy * fit - 1.0)
			sh.size = Vector2(lamp_size.x * 0.68, 3.0)
		fx_lamps.append(lamp.position + Vector2(lamp_size.x * 0.5, lamp_size.y * 0.25))
	if is_instance_valid(building_fx):
		building_fx.set_light_anchors(fx_lamps, _plaque_fx_anchors())
	if is_instance_valid(villagers):
		villagers.set_lamp_positions(fx_lamps)


func _plaque_fx_anchors() -> Array[Vector2]:
	var pts: Array[Vector2] = []
	if not is_instance_valid(building_fx):
		return pts
	var origin := building_fx.global_position
	for node_path in ["Roster/Inn", "Forge/Forge", "Camp/ThatchHouse", "Achievements/GoldenPavilion", "Pvp/PalisadeGate"]:
		if not has_node(node_path):
			continue
		var art: TextureRect = get_node(node_path)
		if not art.visible or not art.get_rect().has_area():
			continue
		var r := art.get_global_rect()
		var pack: Dictionary = facility_packs.get(node_path, {})
		if pack.has("plaque_pos") and pack.has("canvas_size"):
			var p_pos := Vector2(pack.plaque_pos)
			var c_sz := Vector2(pack.canvas_size)
			if c_sz.x > 0.0 and c_sz.y > 0.0:
				var px := r.position.x + p_pos.x * r.size.x / c_sz.x - origin.x
				var py := r.position.y + (p_pos.y + 2.0) * r.size.y / c_sz.y - origin.y
				pts.append(Vector2(px, py))
				continue
		var local_pt := Vector2(r.position.x + r.size.x * 0.5, r.position.y + r.size.y * 0.68) - origin
		pts.append(local_pt)
	return pts


func _source_facility_key(source: TextureRect) -> String:
	var p := source.get_parent()
	if p == null:
		return ""
	match String(p.name):
		"Roster": return "roster"
		"Forge": return "forge"
		"Camp": return "camp"
		"Achievements": return "achievements"
		"Pvp": return "pvp"
	return ""


func _update_ground_lights() -> void:
	var lights := PackedVector4Array()
	var colors := PackedVector4Array()
	var sched_global := Calendar.night_schedule(current_minute, 0.5)
	var night_env := smoothstep(0.30, 0.78, daylight.x)
	for source in ground_light_sources:
		if not source.visible or not source.get_rect().has_area():
			continue
		var projection: Vector4 = source.get_meta("ground_light")
		var bounds := source.get_global_rect()
		var center := bounds.position + bounds.size * Vector2(projection.x, projection.y)
		var is_lamp := bool(source.get_meta("camp_streetlamp", false))
		var radius := bounds.size.x * projection.z
		var intensity := projection.w
		var rgb := Vector3(1.0, 0.74, 0.34)
		var live := 0.0
		if is_lamp:
			rgb = Vector3(1.0, 0.78, 0.36)
			live = float(sched_global.street_lamp) * night_env
			radius = maxf(radius, 58.0)
		else:
			var fkey := _source_facility_key(source)
			var s := Calendar.night_schedule(current_minute, float(FACILITY_STAGGER.get(fkey, 0.5)))
			var w_lit := float(s.window_lit)
			var p_lit := float(s.plaque_lamp)
			var h_lit := float(s.forge_hearth)
			if fkey == "forge":
				# Forge hearth warms the ground intensely in evening, shrinking to tiny dim red glow at late night!
				var evening_fire := clampf(w_lit * 0.75 + p_lit * 0.25, 0.0, 1.0)
				rgb = Vector3(0.75, 0.20, 0.06).lerp(Vector3(1.0, 0.52, 0.16), smoothstep(0.16, 0.6, h_lit))
				live = lerpf(0.24 * p_lit, 1.0, evening_fire) * night_env
				radius *= lerpf(0.58, 1.0, evening_fire)
			else:
				# Evening: full warm window + doorway spill. Late night: soft compact doorway plaque pool only!
				var full_mix := maxf(w_lit, 0.28 * p_lit)
				rgb = Vector3(1.0, 0.76, 0.36)
				live = full_mix * night_env
				radius *= lerpf(0.55, 1.0, w_lit)
		lights.append(Vector4(center.x, center.y + 3.0, radius, intensity))
		colors.append(Vector4(rgb.x, rgb.y, rgb.z, live))
	var count := mini(lights.size(), 16)
	lights.resize(16)
	colors.resize(16)
	for receiver in ground_light_receivers:
		if receiver.material is ShaderMaterial:
			receiver.material.set_shader_parameter("light_count", count)
			receiver.material.set_shader_parameter("ground_lights", lights)
			receiver.material.set_shader_parameter("ground_light_colors", colors)

## Pack icon and amount as a vertically centered unit; wrap inside the header.
func _arrange_resources() -> void:
	var available := minf(524, (size.x - TAB_WIDTH * TAB_COUNT) / 2 - 22)
	var rows: Array = [[]]
	var widths: Array[float] = [0.0]
	var row_has_base: Array[bool] = [false]
	var row_has_divider: Array[bool] = [false]
	const DIVIDER_GAP := 10.0
	for entry in RESOURCES:
		var key := String(entry.key)
		var label: Label = refs[key]
		var rect: TextureRect = refs[key + "_icon"]
		if not label.visible:
			continue
		label.add_theme_font_size_override("font_size", 12)
		var text_width := ceilf(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var width := 16.0 + 3.0 + text_width + 10.0
		var is_base := BASE_RESOURCES.has(key)
		var needs_divider := not is_base and row_has_base[-1] and not row_has_divider[-1]
		var extra := DIVIDER_GAP if needs_divider else 0.0
		if widths[-1] + width + extra > available and not rows[-1].is_empty():
			rows.append([])
			widths.append(0.0)
			row_has_base.append(false)
			row_has_divider.append(false)
			needs_divider = false
			extra = 0.0
		if needs_divider:
			row_has_divider[-1] = true
		if is_base:
			row_has_base[-1] = true
		rows[-1].append({"label": label, "icon": rect, "width": width, "text_width": text_width, "divider_before": needs_divider})
		widths[-1] += width + extra
	resource_width = widths.max()
	resource_dividers.clear()
	var right_pad := 14.0 if resource_width > 0.0 else 0.0
	for row_index in rows.size():
		var left: float = size.x - widths[row_index] - right_pad
		var height := TOP / rows.size()
		var center_y := height * (row_index + 0.5)
		for item in rows[row_index]:
			if item.divider_before:
				var div_h := minf(14.0, height - 4.0)
				resource_dividers.append(Rect2(roundf(left + 3.0), roundf(center_y - div_h * 0.5), 1.0, div_h))
				left += DIVIDER_GAP
			var label: Label = item.label
			var rect: TextureRect = item.icon
			rect.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			rect.position = Vector2(left + 4, center_y - 8)
			rect.size = Vector2(16, 16)
			label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			label.mouse_filter = Control.MOUSE_FILTER_STOP
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = Vector2(left + 23, center_y - height / 2)
			label.size = Vector2(item.text_width, height)
			left += item.width
	if resource_width > 0.0:
		var rx := maxf(size.x * 0.5 + TAB_WIDTH + 6.0, size.x - resource_width - right_pad - 4.0)
		_resource_strip_rect = Rect2(rx, 3.0, size.x - rx - 4.0, TOP - 6.0)
	else:
		_resource_strip_rect = Rect2()


func resource_amounts(snapshot: Dictionary) -> Dictionary:
	var amounts := {}
	for entry in RESOURCES:
		amounts[entry.key] = int(snapshot.get(entry.key, 0))
	for entry in snapshot.get("material_rows", []):
		if amounts.has(entry.id) and not snapshot.has(entry.id):
			amounts[entry.id] = int(entry.amount)
	return amounts

func present_resources(snapshot: Dictionary) -> void:
	var amounts := resource_amounts(snapshot)
	for entry in RESOURCES:
		var key := String(entry.key)
		var amount := int(amounts[key])
		var label: Label = refs[key]
		label.visible = amount > 0
		refs[key + "_icon"].visible = amount > 0
		label.text = compact_amount(amount)
		var exact := str(amount)
		if key == "metals":
			var cap := int(snapshot.get("metal_cap", 0))
			label.text += "/" + compact_amount(cap)
			exact += "/" + str(cap)
		var hint := "%s\n持有：%s · 点击进入土藏库房" % [entry.tip, exact]
		label.tooltip_text = hint
		refs[key + "_icon"].tooltip_text = hint
	_arrange_resources()
	queue_redraw()

## 库存概览允许省略低位；向下取整，避免显示超过实际持有量。
## 价格等需要精确数值的界面继续使用各自的格式。
static func compact_amount(value: int) -> String:
	return preload("res://scripts/views/resource_text.gd").compact_amount(value)


func _mount_villagers() -> void:
	if is_instance_valid(villagers):
		return
	var layer: Control = CampVillagers.new()
	layer.name = "CampVillagers"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.offset_left = RAIL
	layer.offset_top = 32.0
	layer.offset_right = -RAIL
	layer.offset_bottom = -1.0
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_meta("camp_fx_motion", true)
	add_child(layer)
	if has_node("Atmosphere"):
		move_child(layer, $Atmosphere.get_index())
	villagers = layer


func set_background(texture: Texture2D) -> void:
	background_texture = texture
	if is_instance_valid(scenery):
		scenery.visible = texture == null
	if is_instance_valid(foreground_scenery):
		foreground_scenery.visible = texture == null
	if is_instance_valid(streetlamps_layer):
		streetlamps_layer.visible = texture == null
	if is_instance_valid(building_fx):
		building_fx.visible = texture == null
	if is_instance_valid(villagers):
		villagers.visible = texture == null
	queue_redraw()

func window_polygon() -> PackedVector2Array:
	# The continuous paper header and its native input region share one outline.
	var w := size.x
	return PackedVector2Array([Vector2(2, 0), Vector2(w - 2, 0), Vector2(w, 2), Vector2(w, size.y), Vector2(0, size.y), Vector2(0, 2)])

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		var over_res := is_resource_strip_point(pos)
		if over_res != _resources_hovered:
			_resources_hovered = over_res
			queue_redraw()
		var over_npc := ""
		if pos.y >= TOP and is_instance_valid(villagers):
			over_npc = villagers.pick_npc_at(pos - villagers.position)
		if over_res or not over_npc.is_empty():
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		elif pos.y < TOP:
			mouse_default_cursor_shape = Control.CURSOR_MOVE
		else:
			mouse_default_cursor_shape = Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed:
		var pos: Vector2 = event.position
		if event.button_index == MOUSE_BUTTON_LEFT:
			if is_resource_strip_point(pos):
				storehouse_requested.emit()
				accept_event()
			elif event.double_click and pos.y < TOP:
				dock_snap_requested.emit()
				accept_event()
			elif pos.y >= TOP and is_instance_valid(villagers):
				var hit_npc: String = villagers.pick_npc_at(pos - villagers.position)
				if not hit_npc.is_empty():
					npc_clicked.emit(hit_npc)
					accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and pos.y >= TOP and is_instance_valid(villagers):
			var r_npc: String = villagers.pick_npc_at(pos - villagers.position, 24.0)
			if not r_npc.is_empty():
				npc_clicked.emit(r_npc)
				accept_event()

func _style_chrome() -> void:
	for button in [refs.home, nav.expedition, nav.codex]:
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Color("493e31"))
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation", 6)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Top-left plaques draw their own elevated warm-washi surfaces in _draw(); keep buttons clean & borderless
	for plaque_btn in [refs.camp_shortcut, nav.almanac]:
		for state in ["normal", "disabled", "hover", "pressed", "hover_pressed"]:
			plaque_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		plaque_btn.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 4, "focus"))
		plaque_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if has_node("CampBadge/Caption"):
		$CampBadge/Caption.add_theme_color_override("font_color", Color("4d4336"))
	for button in [refs.compact_dock, refs.save, refs.hide_dock, refs.dock_drag, nav.settings, refs.quit]:
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", UI.ornament("faf4e6", "b59e7c", 3, "button"))
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, UI.ornament("e5dbc3", "7a6347", 3, "button", "", true))
		button.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 3, "focus"))
		button.add_theme_constant_override("icon_max_width", 18)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	refs.quit.add_theme_stylebox_override("hover", UI.ornament("f6e3dd", "c37c6b", 3, "button"))
	for state in ["pressed", "hover_pressed"]:
		refs.quit.add_theme_stylebox_override(state, UI.ornament("a64636", "782f23", 3, "primary"))
	var rail_rest_alphas := {
		refs.compact_dock: 0.72,
		nav.settings: 0.72,
		refs.save: 0.56,
		refs.dock_drag: 0.56,
		refs.hide_dock: 0.52,
		refs.quit: 0.52,
	}
	for quiet in rail_rest_alphas:
		var rest_a: float = float(rail_rest_alphas[quiet])
		quiet.modulate = Color(1, 1, 1, rest_a)
		quiet.mouse_entered.connect(func(): quiet.modulate = Color.WHITE)
		quiet.mouse_exited.connect(func():
			if not quiet.has_focus():
				quiet.modulate = Color(1, 1, 1, rest_a))
		quiet.focus_entered.connect(func(): quiet.modulate = Color.WHITE)
		quiet.focus_exited.connect(func():
			if not quiet.is_hovered():
				quiet.modulate = Color(1, 1, 1, rest_a))

func _draw_chevron(cx: float, cy: float, col: Color) -> void:
	draw_line(Vector2(cx - 2.0, cy - 3.5), Vector2(cx + 1.5, cy), col, 1.35, true)
	draw_line(Vector2(cx + 1.5, cy), Vector2(cx - 2.0, cy + 3.5), col, 1.35, true)

func _draw_washi_plaque(rect: Rect2, tint: Color, hovered: bool, pressed: bool, active: bool, dusk_weight: float) -> void:
	if not rect.has_area():
		return
	var base := tint.lerp(tint.darkened(0.06), dusk_weight)
	var face := base.darkened(0.05) if pressed else (base.lightened(0.04) if (hovered or active) else base)
	# Subtle lifted drop shadow (zero harsh outline!)
	if not pressed:
		draw_rect(Rect2(rect.position + Vector2(0.5, 1.5), rect.size), Color(0.14, 0.10, 0.05, 0.14 if (hovered or active) else 0.09))
	draw_rect(rect, face)
	# 1px warm paper catch-light on top edge + whisper soft bottom edge
	draw_rect(Rect2(rect.position.x + 1.0, rect.position.y, rect.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.88 if (hovered or active) else 0.68))
	draw_rect(Rect2(rect.position.x + 1.0, rect.end.y - 1.0, rect.size.x - 2.0, 1.0), Color(0.32, 0.25, 0.16, 0.10))
	# Crisp vermilion active bar along bottom when its page is open
	if active:
		draw_rect(Rect2(rect.position.x + 10.0, rect.end.y - 2.0, rect.size.x - 20.0, 2.0), Color("9e4232"))
	# Tactile › micro-chevron on right edge (nudges +1.5px right & warms vermilion on hover!)
	var chev_x := rect.end.x - 7.5 + (1.5 if hovered else 0.0)
	var chev_col := Color("9e4232") if (hovered or active) else Color("8f806b")
	_draw_chevron(chev_x, rect.get_center().y, chev_col)

func _draw() -> void:
	if refs.is_empty() or size.x < 1:
		return
	var w := size.x
	var h := size.y
	var dusk_weight := clampf(daylight.x * 0.72 + daylight.y * 0.12, 0.0, 0.78)
	var top_bg := Color("eee8d8").lerp(Color("e3d9c3"), dusk_weight)
	var rail_bg := Color("e9e1cd").lerp(Color("ddd2bb"), dusk_weight)
	var divider_color := Color("cfc2a4").lerp(Color("b8a98a"), dusk_weight)
	var scene := Rect2(0, TOP, w, h - TOP)
	if background_texture != null:
		var extent := background_texture.get_size()
		var factor := maxf(scene.size.x / extent.x, scene.size.y / extent.y)
		var crop := scene.size / factor
		var tint := Color.WHITE.lerp(Color(0.33, 0.42, 0.64), daylight.x)
		tint *= Color.WHITE.lerp(Color(1.1, 0.84, 0.73), daylight.y)
		draw_texture_rect_region(background_texture, scene, Rect2(Vector2((extent.x - crop.x) / 2, extent.y - crop.y), crop), tint)
	else:
		draw_rect(scene, top_bg)
	# One quiet borderless washi surround separated purely by tonal step and soft shadow.
	draw_rect(Rect2(0, 0, w, TOP), top_bg)
	draw_rect(Rect2(2, 1, w - 4, 1), Color("fbf6ea").lerp(Color("efe6d3"), dusk_weight))
	draw_rect(Rect2(0, TOP, w, 5), Color(0.10, 0.07, 0.04, 0.14))

	# 1. Evolved Top-Left Camp Level Plaque (unmistakably clickable + tiered badge + production bar + upgrade wax dot)
	var camp_btn: Button = refs.camp_shortcut
	var camp_hov := camp_btn.is_hovered() or camp_btn.has_focus()
	var camp_act := active_page == "camp"
	_draw_washi_plaque(_camp_plaque_rect, Color("f6f0e1"), camp_hov, camp_btn.button_pressed, camp_act, dusk_weight)
	if camp_progress_fraction > 0.0 and _camp_plaque_rect.has_area() and not camp_act:
		var bar_x := _camp_plaque_rect.position.x + 5.0
		var bar_w := _camp_plaque_rect.size.x - 16.0
		var bar_y := _camp_plaque_rect.end.y - 3.0
		draw_rect(Rect2(bar_x, bar_y, bar_w, 2.0), Color("dcd2b9").lerp(Color("c9bc9f"), dusk_weight))
		var fill_w := maxf(2.0, bar_w * camp_progress_fraction)
		draw_rect(Rect2(bar_x, bar_y, fill_w, 2.0), Color("56734b"))
		draw_rect(Rect2(bar_x, bar_y, fill_w, 1.0), Color("79996d"))
	if camp_upgrade_ready and _camp_plaque_rect.has_area():
		var dot := Vector2(_camp_plaque_rect.end.x - 3.0, _camp_plaque_rect.position.y + 3.0)
		draw_circle(dot, 3.6, Color("faf4e6"))
		draw_circle(dot, 2.4, Color("b83c2a"))

	# 2. Evolved Top-Left Almanac Weather Plaque (soft live seasonal/sky wash + › cue + celestial blessing glint)
	var alm_btn: Button = nav.almanac
	var alm_hov := alm_btn.is_hovered() or alm_btn.has_focus()
	var alm_act := active_page == "almanac"
	var season_idx := clampi(int(conditions.get("season", 0)), 0, 3)
	var season_washes := [Color("f7edf0"), Color("eef5f0"), Color("f7efe4"), Color("eef2f6")]
	var alm_tint: Color = season_washes[season_idx].lerp(Color("eceaf2"), clampf(daylight.x * 0.45, 0.0, 0.45))
	_draw_washi_plaque(_almanac_plaque_rect, alm_tint, alm_hov, alm_btn.button_pressed, alm_act, dusk_weight)
	var has_blessing := not String(climate_blessing.get("title", "")).is_empty() or not String(phenomena.get("highlight_tag", "")).is_empty()
	if has_blessing and _almanac_plaque_rect.has_area():
		var gp := Vector2(_almanac_plaque_rect.end.x - 3.5, _almanac_plaque_rect.position.y + 3.5)
		draw_circle(gp, 3.6, Color("faf4e6"))
		var gpts := PackedVector2Array([gp + Vector2(0, -2.8), gp + Vector2(2.8, 0), gp + Vector2(0, 2.8), gp + Vector2(-2.8, 0)])
		draw_colored_polygon(gpts, Color("cf9232"))

	# 3. Top-Right Resource Strip (airy & borderless at rest, whispers warm-washi pill + › cue on hover -> Storehouse!)
	if _resource_strip_rect.has_area() and _resources_hovered:
		draw_rect(Rect2(_resource_strip_rect.position + Vector2(0.5, 1.5), _resource_strip_rect.size), Color(0.14, 0.10, 0.05, 0.11))
		draw_rect(_resource_strip_rect, Color("faf4e6").lerp(Color("eee5cf"), dusk_weight))
		draw_rect(Rect2(_resource_strip_rect.position.x + 1.0, _resource_strip_rect.position.y, _resource_strip_rect.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.95, 0.85))
		_draw_chevron(_resource_strip_rect.end.x - 6.0, _resource_strip_rect.get_center().y, Color("9e4232"))
	for div_rect in resource_dividers:
		draw_rect(div_rect, Color(divider_color.r, divider_color.g, divider_color.b, 0.42))

	# 4. Slim 30px Symmetrical 2 + 2 Side Rails (left: Floating / Hide, right: Settings / Quit)
	for x in [0.0, w - RAIL]:
		draw_rect(Rect2(x, TOP, RAIL, h - TOP), rail_bg)
		var mid_y := roundf(TOP + (h - TOP) * 0.5)
		draw_rect(Rect2(x + 9.0, mid_y, RAIL - 18.0, 1.0), Color(divider_color.r, divider_color.g, divider_color.b, 0.34))
	# Highlight active Settings button cleanly as a compact raised washi medallion
	if active_page == "settings" and is_instance_valid(nav.settings):
		var sr := Rect2(nav.settings.position, nav.settings.size)
		draw_rect(Rect2(sr.position + Vector2(0.0, 1.5), sr.size), Color(0.15, 0.11, 0.06, 0.12))
		draw_rect(sr, Color("faf4e6").lerp(Color("eee5cf"), dusk_weight))
		draw_rect(Rect2(sr.position.x + 1.0, sr.position.y, sr.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.85))
		draw_rect(Rect2(sr.position.x, sr.position.y + 7.0, 2.0, sr.size.y - 14.0), Color("9e4232"))
	# Subtle inward ambient shade from the side rails onto the living camp strip
	draw_rect(Rect2(RAIL, TOP, 4, h - TOP), Color(0.10, 0.07, 0.04, 0.09))
	draw_rect(Rect2(w - RAIL - 4, TOP, 4, h - TOP), Color(0.10, 0.07, 0.04, 0.09))

	# 5. Symmetrical Dual Centerpiece Navigation: [图鉴] [战斗] (Codex replaces former Camp tab!)
	var top_tabs := [nav.codex, nav.expedition]
	var rail_left := w / 2.0 - TAB_WIDTH * TAB_COUNT / 2.0
	var any_tab_raised := false
	for i in range(top_tabs.size()):
		var button: Button = top_tabs[i]
		var selected := button.button_pressed
		var hovered := button.is_hovered() or button.has_focus()
		if selected or hovered:
			any_tab_raised = true
		var x := rail_left + TAB_WIDTH * i
		if selected or hovered:
			var tab_rect := Rect2(x + 4, 3, TAB_WIDTH - 8, TOP - 6)
			if selected:
				draw_rect(Rect2(tab_rect.position + Vector2(1, 2), tab_rect.size), Color(0.15, 0.11, 0.06, 0.12))
				draw_rect(tab_rect, Color("faf4e6").lerp(Color("efe6d2"), dusk_weight))
				draw_rect(Rect2(tab_rect.position.x + 1, tab_rect.position.y, tab_rect.size.x - 2, 1), Color(1.0, 0.99, 0.95, 0.85))
			else:
				draw_rect(tab_rect, Color("f6eedc").lerp(Color("e9dfc8"), dusk_weight))
		if i == 1 and expedition_active and expedition_fraction >= 0.0:
			var prog_x := x + 16.0
			var prog_w := TAB_WIDTH - 32.0
			draw_rect(Rect2(prog_x, TOP - 6, prog_w, 3.0), Color("d4c7ac"))
			draw_rect(Rect2(prog_x, TOP - 6, maxf(2.0, prog_w * expedition_fraction), 3.0), Color("b85137"))
		elif selected:
			draw_rect(Rect2(x + 20, TOP - 5, TAB_WIDTH - 40, 2.0), Color("9e4232"))
		elif hovered:
			draw_rect(Rect2(x + 24, TOP - 5, TAB_WIDTH - 48, 1.5), Color("b4a17d"))
		if i == 1 and (expedition_active or expedition_settled):
			var pip := Vector2(x + TAB_WIDTH - 13.0, 10.5)
			var halo := Color(0.76, 0.27, 0.19, 0.26) if expedition_settled else Color(0.80, 0.36, 0.24, 0.20)
			var rim := Color("f7df9d") if expedition_settled else Color("faf4e6")
			var core := Color("c24530") if expedition_settled else Color("cb5d3c")
			draw_circle(pip, 5.2, halo)
			draw_circle(pip, 3.4, rim)
			draw_circle(pip, 2.3, core)
	if not any_tab_raised:
		draw_rect(Rect2(roundf(w * 0.5), 9.0, 1.0, TOP - 18.0), Color(divider_color.r, divider_color.g, divider_color.b, 0.36))

	# 6. Whisper-crisp 1px warm-umber outer separation rim so the light washi dock never bleeds into bright desktop apps.
	var outer_rim := Color(0.16, 0.11, 0.07, 0.32)
	draw_rect(Rect2(2.0, 0.0, w - 4.0, 1.0), outer_rim)
	draw_rect(Rect2(1.0, 1.0, 1.0, 1.0), outer_rim)
	draw_rect(Rect2(w - 2.0, 1.0, 1.0, 1.0), outer_rim)
	draw_rect(Rect2(0.0, 2.0, 1.0, h - 2.0), outer_rim)
	draw_rect(Rect2(w - 1.0, 2.0, 1.0, h - 2.0), outer_rim)
	draw_rect(Rect2(1.0, h - 1.0, w - 2.0, 1.0), Color(0.14, 0.09, 0.06, 0.24))

var headquarters_level := 0
var headquarters_bounds := Rect2()
var headquarters_pack := {}
var facility_packs := {}


func _apply_procedural_art(node_path: String, pack: Dictionary, tip := "") -> void:
	if not has_node(node_path):
		return
	var art: TextureRect = get_node(node_path)
	art.texture = pack.texture
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if art.material is ShaderMaterial:
		art.material.set_shader_parameter("preserve_base_color", true)
		var has_roof := bool(pack.get("has_roof", false))
		art.material.set_shader_parameter("use_procedural_roof", has_roof)
		if has_roof and pack.get("roof_mask") != null:
			art.material.set_shader_parameter("roof_mask", pack.roof_mask)
		var has_light := bool(pack.get("has_light", false))
		art.material.set_shader_parameter("use_procedural_light", has_light)
		if has_light and pack.get("light_mask") != null:
			art.material.set_shader_parameter("light_mask", pack.light_mask)
	if not tip.is_empty():
		art.tooltip_text = tip
	facility_packs[node_path] = pack


func _refresh_streetlamp_art(level: int) -> void:
	streetlamp_pack = ProceduralBuildings.streetlamp_pack(level)
	for lamp in streetlamps:
		lamp.texture = streetlamp_pack.texture
		if lamp.material is ShaderMaterial:
			lamp.material.set_shader_parameter("use_procedural_roof", bool(streetlamp_pack.get("has_roof", false)))
			if streetlamp_pack.get("roof_mask") != null:
				lamp.material.set_shader_parameter("roof_mask", streetlamp_pack.roof_mask)
			lamp.material.set_shader_parameter("use_procedural_light", bool(streetlamp_pack.get("has_light", false)))
			if streetlamp_pack.get("light_mask") != null:
				lamp.material.set_shader_parameter("light_mask", streetlamp_pack.light_mask)


func set_headquarters_level(level: int) -> void:
	level = clampi(level, 1, 39)
	if headquarters_level == level:
		return
	headquarters_level = level
	$CampBadge/Level.set_level(level)
	$CampShortcut.accessibility_name = "营地 %d 级，打开本阵" % level
	_arrange_top_left()

	# 1. 居所 (Roster): Inn + Barracks + StoneWell
	var inn_pack := ProceduralFacilities.roster_inn_pack(level)
	_apply_procedural_art("Roster/Inn", inn_pack, "%s · Lv.%d" % [String(inn_pack.stage_name), level])
	_apply_procedural_art("Roster/Barracks", ProceduralFacilities.roster_barracks_pack(level))
	_apply_procedural_art("Roster/StoneWell", ProceduralFacilities.roster_well_pack(level))

	# 2. 兵装 (Forge): Smithy + Ore Depot + Cart + BarrelPile
	var forge_pack := ProceduralFacilities.forge_smithy_pack(level)
	_apply_procedural_art("Forge/Forge", forge_pack, "%s · Lv.%d" % [String(forge_pack.stage_name), level])
	_apply_procedural_art("Forge/GrainStore", ProceduralFacilities.forge_depot_pack(level))
	_apply_procedural_art("Forge/Cart", ProceduralFacilities.forge_cart_pack(level))
	_apply_procedural_art("Forge/BarrelPile", ProceduralFacilities.forge_barrels_pack(level))

	# 3. 本阵 (Camp): Main Headquarters + ParasolBench
	var building: TextureRect = $Camp/ThatchHouse
	headquarters_pack = ProceduralBuildings.headquarters_pack(level)
	_apply_procedural_art("Camp/ThatchHouse", headquarters_pack, "%s · Lv.%d" % [String(headquarters_pack.stage_name), level])
	if building.material is ShaderMaterial:
		building.material.set_shader_parameter("roof_tile", level - 1)
		building.material.set_shader_parameter("window_tile", level - 1)
	headquarters_bounds = Rect2(building.texture.get_image().get_used_rect())
	_apply_procedural_art("Camp/ParasolBench", ProceduralFacilities.camp_bench_pack(level))
	$Camp/TeaHouse.hide()

	# 4. 功绩阁 (Achievements): GoldenPavilion + VotiveBoard
	var pav_pack := ProceduralFacilities.achievements_pavilion_pack(level)
	_apply_procedural_art("Achievements/GoldenPavilion", pav_pack, "%s · Lv.%d" % [String(pav_pack.stage_name), level])
	_apply_procedural_art("Achievements/VotiveBoard", ProceduralFacilities.achievements_board_pack(level))

	# 5. 竞技场 (Pvp): PalisadeGate + Watchtower + Weapons + BarrelStack
	var gate_pack := ProceduralFacilities.pvp_gate_pack(level)
	_apply_procedural_art("Pvp/PalisadeGate", gate_pack, "%s · Lv.%d" % [String(gate_pack.stage_name), level])
	_apply_procedural_art("Pvp/Watchtower", ProceduralFacilities.pvp_tower_pack(level))
	_apply_procedural_art("Pvp/Weapons", ProceduralFacilities.pvp_weapons_pack(level))
	_apply_procedural_art("Pvp/BarrelStack", ProceduralFacilities.pvp_barrels_pack(level))

	_refresh_streetlamp_art(level)
	_arrange_headquarters()
	_arrange_streetlamps()
	_sync_facility_lighting()


func _place_procedural_art(node_path: String, anchor_x: float, ground_y: float, max_box: Vector2) -> Rect2:
	if not facility_packs.has(node_path) or not has_node(node_path):
		return Rect2()
	var art: TextureRect = get_node(node_path)
	var pack: Dictionary = facility_packs[node_path]
	var img: Image = pack.texture.get_image()
	var used := Rect2(img.get_used_rect())
	if used.size.x <= 0.0 or used.size.y <= 0.0 or max_box.x <= 0.0 or max_box.y <= 0.0:
		return Rect2()
	var canvas_sz := Vector2(pack.get("canvas_size", img.get_size()))
	var gy := float(pack.get("ground_y", int(used.end.y)))
	var raw_fit := minf(max_box.x / used.size.x, max_box.y / used.size.y)
	# Snap pixel-art scale to clean 1:1 when close so horizontal/vertical line widths stay crisp (zero mixels!).
	var fit := raw_fit
	if raw_fit >= 0.88 and raw_fit <= 1.12 and used.size.y <= max_box.y + 8.0 and used.size.x <= max_box.x + 8.0:
		fit = 1.0
	elif raw_fit >= 0.68 and raw_fit < 0.88:
		fit = 0.75 if (used.size.y * 0.75 <= max_box.y + 4.0 and used.size.x * 0.75 <= max_box.x + 4.0) else raw_fit
	art.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	art.size = (canvas_sz * fit).round()
	art.position = (Vector2(anchor_x, ground_y) - Vector2(canvas_sz.x * 0.5, gy) * fit).round()
	var vis := Rect2((used.position * fit).round(), (used.size * fit).round())
	art.set_meta("camp_visible_rect", vis)
	for shadow_name in ["SoftShadow", "ContactShadow"]:
		var sname := String(shadow_name)
		if art.has_node(sname):
			var shadow: ColorRect = art.get_node(sname)
			var is_soft: bool = sname == "SoftShadow"
			shadow.position = Vector2(
				roundf(vis.position.x - (2.0 if is_soft else 0.0) + vis.size.x * (0.02 if is_soft else 0.04)),
				roundf(gy * fit + (0.0 if is_soft else -1.5))
			)
			shadow.size = Vector2(
				roundf(vis.size.x * (1.02 if is_soft else 0.92)),
				2.0 if is_soft else 4.0
			)
	return Rect2(art.position + vis.position, vis.size)


func _arrange_headquarters() -> void:
	if facility_packs.is_empty():
		return
	var v_origin := villagers.position if is_instance_valid(villagers) else Vector2(36.0, 32.0)
	var v_anchors := {}

	# 1. 居所 (Roster)
	var roster: Button = $Roster
	if roster.size.x > 0.0 and roster.size.y > 24.0:
		var w := roster.size.x
		var cx := w * 0.5
		var ground := roster.size.y - 20.0
		var s := clampf(w / 241.0, 0.62, 1.08)
		var inn_rect := _place_procedural_art("Roster/Inn", cx - 22.0 * s, ground, Vector2(minf(108.0, w * 0.50), minf(97.0, ground - 4.0)))
		var bar_rect := _place_procedural_art("Roster/Barracks", cx + 34.0 * s, ground - 3.0, Vector2(minf(90.0, w * 0.44), minf(62.0, ground - 10.0)))
		var well_x := maxf(inn_rect.end.x, bar_rect.end.x) - 4.0
		var well_rect := _place_procedural_art("Roster/StoneWell", well_x + 12.0, ground + 1.0, Vector2(28.0, 28.0))
		$Roster/StoneWell.visible = well_rect.size.x > 0.0 and well_rect.end.x <= w - 4.0
		var to_v := roster.position - v_origin
		var r_anchor := {
			"door": Vector2(inn_rect.get_center().x, ground) + to_v,
			"steam": Vector2(inn_rect.position.x + inn_rect.size.x * 0.72, inn_rect.position.y + inn_rect.size.y * 0.24) + to_v,
			"ground_y": ground + to_v.y,
		}
		if $Roster/StoneWell.visible:
			r_anchor["well"] = Vector2(well_rect.get_center().x, ground) + to_v
		v_anchors["roster"] = r_anchor

	# 2. 兵装 (Forge — stepped slightly forward for natural street depth)
	var forge: Button = $Forge
	if forge.size.x > 0.0 and forge.size.y > 24.0:
		var w := forge.size.x
		var cx := w * 0.5
		var ground := forge.size.y - 19.0
		var s := clampf(w / 241.0, 0.62, 1.08)
		var smith_rect := _place_procedural_art("Forge/Forge", cx - 18.0 * s, ground, Vector2(minf(118.0, w * 0.54), minf(97.0, ground - 4.0)))
		var depot_rect := _place_procedural_art("Forge/GrainStore", cx + 38.0 * s, ground - 3.0, Vector2(minf(66.0, w * 0.34), minf(60.0, ground - 10.0)))
		var cart_rect := _place_procedural_art("Forge/Cart", maxf(smith_rect.end.x, depot_rect.end.x) + 14.0, ground + 1.0, Vector2(40.0, 26.0))
		$Forge/Cart.visible = cart_rect.size.x > 0.0 and cart_rect.end.x <= w - 4.0
		var barrel_rect := _place_procedural_art("Forge/BarrelPile", smith_rect.position.x - 10.0, ground + 1.0, Vector2(22.0, 19.0))
		$Forge/BarrelPile.visible = barrel_rect.size.x > 0.0 and barrel_rect.position.x >= 4.0
		var to_v := forge.position - v_origin
		v_anchors["forge"] = {
			"door": Vector2(smith_rect.get_center().x, ground) + to_v,
			"anvil": Vector2(smith_rect.position.x + smith_rect.size.x * 0.58, ground) + to_v,
			"depot": Vector2(depot_rect.get_center().x, ground) + to_v,
			"chimney": Vector2(smith_rect.position.x + smith_rect.size.x * 0.20, smith_rect.position.y + 3.0) + to_v,
			"ground_y": ground + to_v.y,
		}
		if is_instance_valid(building_fx) and building_fx.has_method("set_forge_anchor"):
			var fx_origin := building_fx.position
			var hearth_pt := Vector2(smith_rect.position.x + smith_rect.size.x * 0.44, ground - 8.0) + forge.position - fx_origin
			building_fx.set_forge_anchor(hearth_pt)

	# 3. 本阵 (Camp — focal centerpiece recessed slightly back to anchor the settlement vista)
	var camp: Button = $Camp
	if camp.size.x > 0.0 and camp.size.y > 24.0 and headquarters_bounds.size.x > 0.0:
		var w := camp.size.x
		var cx := w * 0.5
		var ground := camp.size.y - 22.0
		var hq_rect := _place_procedural_art("Camp/ThatchHouse", cx, ground, Vector2(minf(154.0, w - 16.0), minf(97.0, ground - 3.0)))
		var bench_rect := _place_procedural_art("Camp/ParasolBench", hq_rect.end.x + 17.0, ground + 2.0, Vector2(36.0, 34.0))
		$Camp/ParasolBench.visible = bench_rect.size.x > 0.0 and bench_rect.end.x <= w - 4.0
		var to_v := camp.position - v_origin
		var hq_node: TextureRect = $Camp/ThatchHouse
		var hq_canvas := Vector2(headquarters_pack.get("canvas_size", Vector2i(160, 140)))
		var smoke_pt := Vector2(headquarters_pack.get("smoke_anchor", Vector2i(92, 46)))
		var smoke_v := hq_node.position + Vector2(smoke_pt.x * hq_node.size.x / maxf(hq_canvas.x, 1.0), smoke_pt.y * hq_node.size.y / maxf(hq_canvas.y, 1.0)) + to_v
		var c_anchor := {
			"door": Vector2(hq_rect.get_center().x, ground) + to_v,
			"chimney": smoke_v,
			"ground_y": ground + to_v.y,
		}
		if $Camp/ParasolBench.visible:
			c_anchor["bench"] = Vector2(bench_rect.get_center().x, ground) + to_v
		v_anchors["camp"] = c_anchor
		if is_instance_valid(building_fx):
			var fx_origin := building_fx.position
			var hq_local := Rect2(hq_node.position + camp.position - fx_origin, hq_node.size)
			building_fx.set_hq_layout(headquarters_pack, hq_local)

	# 4. 功绩阁 (Achievements — Vermilion & Gold Pagoda + Red Torii Gate)
	var ach: Button = $Achievements
	if ach.size.x > 0.0 and ach.size.y > 24.0:
		var w := ach.size.x
		var cx := w * 0.5
		var ground := ach.size.y - 20.0
		var s := clampf(w / 241.0, 0.62, 1.08)
		var pav_rect := _place_procedural_art("Achievements/GoldenPavilion", cx - 12.0 * s, ground, Vector2(minf(138.0, w * 0.66), minf(98.0, ground - 4.0)))
		var board_rect := _place_procedural_art("Achievements/VotiveBoard", pav_rect.end.x + 14.0, ground + 1.0, Vector2(34.0, 32.0))
		$Achievements/VotiveBoard.visible = board_rect.size.x > 0.0 and board_rect.end.x <= w - 4.0
		var to_v := ach.position - v_origin
		var a_anchor := {
			"door": Vector2(pav_rect.position.x + pav_rect.size.x * 0.60, ground) + to_v,
			"ground_y": ground + to_v.y,
		}
		if $Achievements/VotiveBoard.visible:
			a_anchor["board"] = Vector2(board_rect.get_center().x, ground) + to_v
		v_anchors["achievements"] = a_anchor

	# 5. 竞技场 (Pvp — stepped slightly forward opposite Forge for balanced settlement depth)
	var pvp: Button = $Pvp
	if pvp.size.x > 0.0 and pvp.size.y > 24.0:
		var w := pvp.size.x
		var cx := w * 0.5
		var ground := pvp.size.y - 19.0
		var s := clampf(w / 241.0, 0.62, 1.08)
		var gate_rect := _place_procedural_art("Pvp/PalisadeGate", cx - 18.0 * s, ground, Vector2(minf(124.0, w * 0.58), minf(88.0, ground - 5.0)))
		var tower_rect := _place_procedural_art("Pvp/Watchtower", cx + 46.0 * s, ground + 1.0, Vector2(minf(52.0, w * 0.28), minf(97.0, ground - 4.0)))
		var weap_rect := _place_procedural_art("Pvp/Weapons", tower_rect.end.x + 10.0, ground + 1.0, Vector2(24.0, 26.0))
		$Pvp/Weapons.visible = weap_rect.size.x > 0.0 and weap_rect.end.x <= w - 4.0
		var bstack_rect := _place_procedural_art("Pvp/BarrelStack", gate_rect.position.x - 10.0, ground + 1.0, Vector2(20.0, 20.0))
		$Pvp/BarrelStack.visible = bstack_rect.size.x > 0.0 and bstack_rect.position.x >= 4.0
		var to_v := pvp.position - v_origin
		v_anchors["pvp"] = {
			"door": Vector2(gate_rect.position.x + gate_rect.size.x * 0.52, ground) + to_v,
			"stage_cx": gate_rect.position.x + gate_rect.size.x * 0.53 + to_v.x,
			"stage_y": ground - 11.0 + to_v.y,
			"drum": Vector2(gate_rect.position.x + gate_rect.size.x * 0.16, ground) + to_v,
			"ground_y": ground + to_v.y,
		}

	if is_instance_valid(villagers) and not v_anchors.is_empty():
		villagers.configure(maxi(1, headquarters_level), v_anchors)
		_sync_villagers_env()
