@tool
extends Control
const Bindings = preload("res://scripts/views/scene_bindings.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
## Scene strip composition. Seasonal background and facility textures are replaceable.
const TOP := 32.0
const RAIL := 36.0
const TAB_WIDTH := 104.0
signal clock_updated(minute: int)
const Calendar = preload("res://scripts/views/camp_calendar.gd")
signal environment_changed(conditions: Dictionary)
const DAY_CYCLE_SECONDS := Calendar.CYCLE
var calendar := Calendar.new()
var weather := preload("res://scripts/views/camp_weather_transition.gd").new()
const TextureMotion = preload("res://scripts/views/camp_texture_motion.gd")
const FoliageShader = preload("res://assets/ui/shaders/camp_foliage.gdshader")
var thunder_enabled := true
var temperature := 0.0
var wind := 0.0
var foliage: Array[TextureRect] = []
var conditions := {}
const MINUTES_PER_DAY := 1440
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
var refs := {}
var nav := {}
var background_texture: Texture2D
var daylight := Vector3.ZERO
var scenery: Control
var foreground_scenery: Control
var ground_light_receivers: Array[Control] = []
var ground_light_sources: Array[TextureRect] = []
var resource_width := 524.0

func _ready() -> void:
	set_process(false)
	refs = Bindings.collect(self, "dock_ref")
	nav = Bindings.collect(self, "dock_nav")
	scenery = $Scenery
	foreground_scenery = $ForegroundScenery
	ground_light_receivers.assign([scenery.get_node("GrassGround"), scenery.get_node("Path")])
	for art in find_children("*", "TextureRect", true, false):
		if art.texture is AnimatedTexture and art.material is ShaderMaterial and art.material.shader == FoliageShader:
			foliage.append(art)
		if art.get_meta("camp_artwork", false) or art.has_meta("ground_light"):
			ground_light_receivers.append(art)
		if art.has_meta("ground_light"):
			ground_light_sources.append(art)
	_ensure_extra_resources()
	_style_chrome()
	if not Engine.is_editor_hint():
		calendar.origin = Calendar.date_number(Time.get_date_dict_from_system()) - Calendar.cycle_day(Time.get_unix_time_from_system())
		$DaylightTimer.timeout.connect(_sync_daylight)
		$DaylightTimer.start()
		_sync_daylight()
	for button in [refs.home, nav.expedition]:
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.toggled.connect(func(_pressed): queue_redraw())
	resized.connect(arrange)
	arrange()

## X is darkness, Y is twilight and Z is the direction of the low sun.
static func daylight_at(seconds: float) -> Vector3:
	var angle := fposmod(seconds, DAY_CYCLE_SECONDS) * TAU / DAY_CYCLE_SECONDS
	var darkness := (1.0 - cos(angle)) * 0.5
	var twilight := 1.0 - smoothstep(0.0, 0.46, absf(darkness - 0.48))
	return Vector3(darkness, twilight, sin(angle))

# The existing cycle starts at noon. The settings control uses midnight as zero.
static func _phase_for_minute(minute: int) -> float:
	return (float(minute) / MINUTES_PER_DAY - 0.5) * DAY_CYCLE_SECONDS

func restore_environment(values: Dictionary) -> void:
	var stored: Variant = values.get("camp_environment", {})
	var state: Dictionary = stored if stored is Dictionary else {}
	var offset: Variant = values.get("camp_clock_offset", 0.0)
	preview_minute = -1
	clock_offset_seconds = 0.0
	if (offset is float or offset is int) and is_finite(float(offset)):
		clock_offset_seconds = fposmod(float(offset), DAY_CYCLE_SECONDS)
	var cycle := Calendar.cycle_day(Time.get_unix_time_from_system() + clock_offset_seconds)
	var origin: Variant = state.get("origin")
	calendar.origin = Calendar.date_number(Time.get_date_dict_from_system()) - cycle
	if origin is int and absi(origin) < 10000000:
		calendar.origin = origin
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
	_sync_daylight(Time.get_unix_time_from_system(), false, saved if saved is Dictionary else {})
	scenery.get_node("FallingLeaves").restore(state.get("leaf_piles"), conditions.day, calendar.season_override >= 0)

func _read_override(state: Dictionary, key: String, count: int) -> int:
	var selection: Variant = state.get(key, -1)
	return selection if selection is int and selection >= -1 and selection < count and state.get("developer", false) == true else -1

func refresh_environment() -> void:
	_sync_daylight(Time.get_unix_time_from_system(), true)

func set_calendar_date(date: Dictionary) -> void:
	calendar.origin = Calendar.date_number(date) - Calendar.cycle_day(Time.get_unix_time_from_system() + clock_offset_seconds)
	refresh_environment()

func preview_clock(minute: int) -> void:
	preview_minute = clampi(minute, 0, MINUTES_PER_DAY - 1)
	_sync_daylight()

func resume_clock() -> void:
	var phase := _phase_for_minute(preview_minute)
	var now := Time.get_unix_time_from_system()
	var selected_day := int(conditions.day)
	clock_offset_seconds = fposmod(phase - now, DAY_CYCLE_SECONDS)
	calendar.origin = selected_day - Calendar.cycle_day(now + clock_offset_seconds)
	preview_minute = -1
	_sync_daylight()

func _process(_delta: float) -> void:
	var now := Time.get_unix_time_from_system()
	if preview_minute < 0 and calendar.origin + Calendar.cycle_day(now + clock_offset_seconds) != conditions.day:
		_sync_daylight(now)
	else:
		_update_weather(now)

func set_thunder_enabled(enabled: bool) -> void:
	thunder_enabled = enabled
	$Thunder.set_strength(weather.storm.z if enabled else 0.0)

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
	set_process(weather.active)

func _update_wind(value: float) -> void:
	wind = value
	RenderingServer.global_shader_parameter_set(&"camp_wind", value)
	scenery.get_node("FallingLeaves").set_conditions(conditions.season, value)
	for plant in foliage:
		var speed := absf(value) * 1.6
		if plant.get_meta("camp_wind_speed", -1.0) != speed:
			plant.set_meta("camp_wind_speed", speed)
			TextureMotion.configure_texture(plant, plant.get_meta("camp_motion_enabled", true))
			plant.texture.speed_scale = speed

func set_motion_enabled(enabled: bool) -> void:
	TextureMotion.apply(self, enabled)
	scenery.get_node("FallingLeaves").set_motion_enabled(enabled)

func _sync_daylight(now := Time.get_unix_time_from_system(), manual := false, saved: Dictionary = {}) -> void:
	# An absolute UTC clock keeps the same phase across sleep, exits and reloads.
	var seconds := now + clock_offset_seconds
	var day := calendar.origin + Calendar.cycle_day(seconds)
	if preview_minute >= 0:
		day = conditions.get("day", day)
	if manual or conditions.get("day") != day:
		var previous_day: int = conditions.get("day", day + 1)
		conditions = calendar.conditions(day)
		var forecast: int = conditions.weather
		var rates := calendar.precipitation(forecast)
		if manual:
			weather.sample(now)
			_set_thermal_clock(conditions.season)
			weather.change_to(forecast, now, rates)
		else:
			_resume_weather(previous_day, day, now, saved)
		environment_changed.emit(conditions)
	if weather.held_minute != preview_minute or weather.clock_offset != clock_offset_seconds:
		weather.sample(now)
		_set_thermal_clock(conditions.season)
	_update_weather(now)
	temperature = weather.temperature_at(now)
	var phase := fposmod(seconds, DAY_CYCLE_SECONDS)
	# Absolute Unix timestamps have sub-microsecond rounding at minute boundaries.
	var minute := floori((phase / DAY_CYCLE_SECONDS + 0.5) * MINUTES_PER_DAY + 0.000001) % MINUTES_PER_DAY
	if preview_minute >= 0:
		minute = preview_minute
		phase = _phase_for_minute(minute)
	_update_wind(calendar.wind_at(day, minute))
	daylight = daylight_at(phase)
	clock_updated.emit(minute)
	RenderingServer.global_shader_parameter_set(&"camp_daylight", daylight)
	if background_texture != null:
		queue_redraw()

func _set_thermal_clock(season: int) -> void:
	weather.held_temperature = calendar.overrides.get("temperature", NAN)
	weather.season = season
	weather.held_minute = preview_minute
	weather.clock_offset = clock_offset_seconds

func _resume_weather(previous_day: int, day: int, now: float, saved: Dictionary) -> void:
	var midnight := (Calendar.cycle_day(now + clock_offset_seconds) - 0.5) * DAY_CYCLE_SECONDS - clock_offset_seconds
	# Each uninterrupted forecast spans a complete warm and cold phase.
	# Reconstruct the two preceding days when there is no recent checkpoint.
	var first := day - 2
	# With a pinned frost, yesterday's daytime thaw no longer clears older ice.
	if calendar.overrides.get("temperature", 1) <= 0:
		first = mini(first, previous_day)
		var tick: Variant = saved.get("surface_tick")
		if tick is int and tick >= 0 and tick <= now:
			var checkpoint_day := calendar.origin + Calendar.cycle_day(float(tick) + clock_offset_seconds)
			if saved.get("day") == checkpoint_day:
				first = mini(first, checkpoint_day)
	var continuing := previous_day >= first and previous_day < day
	if continuing:
		first = previous_day
	elif saved.get("day") is int and saved.day >= first and saved.day <= day:
		first = saved.day
	var state := calendar.conditions(first)
	var rates := calendar.precipitation(state.weather)
	var start := midnight - (day - first) * DAY_CYCLE_SECONDS
	_set_thermal_clock(state.season)
	if not continuing:
		var until := minf(now, start + DAY_CYCLE_SECONDS)
		if not weather.restore(saved, first, state.weather, until, rates):
			weather.settle(state.weather, rates, start)
	if is_finite(weather.held_temperature) and calendar.weather_override >= 0:
		# A pinned forecast and temperature use identical surface physics across midnight.
		_set_thermal_clock(conditions.season)
		return
	for next_day in range(first + 1, day + 1):
		start += DAY_CYCLE_SECONDS
		weather.sample(start)
		state = calendar.conditions(next_day)
		_set_thermal_clock(state.season)
		weather.change_to(state.weather, start, calendar.precipitation(state.weather))

## 同时提供 game_ref 与 dock_ref，供界面绑定和资源变化反馈使用。
func _ensure_extra_resources() -> void:
	for entry in RESOURCES:
		var key := String(entry.key)
		var icon_key := String(key) + "_icon"
		if refs.has(key) and refs.has(icon_key):
			continue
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
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rect.tooltip_text = String(entry.tip)
		rect.set_meta("dock_ref", icon_key)
		rect.set_meta("game_ref", icon_key)
		add_child(rect)
		refs[icon_key] = rect

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	resource_width = minf(524, (size.x - TAB_WIDTH * 2) / 2 - 12)
	_arrange_resources()
	_arrange_headquarters()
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

func _update_ground_lights() -> void:
	var lights := PackedVector4Array()
	for source in ground_light_sources:
		if not source.visible or not source.get_rect().has_area():
			continue
		# Foot of the lit part in sprite UV, radius relative to its width, intensity.
		var projection: Vector4 = source.get_meta("ground_light")
		var bounds := source.get_global_rect()
		var center := bounds.position + bounds.size * Vector2(projection.x, projection.y)
		lights.append(Vector4(center.x, center.y + 3.0, bounds.size.x * projection.z, projection.w))
	var count := mini(lights.size(), 8)
	lights.resize(8) # Fixed shader array shared by terrain and nearby buildings.
	for receiver in ground_light_receivers:
		receiver.material.set_shader_parameter("light_count", count)
		receiver.material.set_shader_parameter("ground_lights", lights)

## Pack icon and amount as a vertically centered unit; wrap inside the header.
func _arrange_resources() -> void:
	var available := minf(524, (size.x - TAB_WIDTH * 2) / 2 - 12)
	var rows: Array = [[]]
	var widths: Array[float] = [0.0]
	for entry in RESOURCES:
		var key := String(entry.key)
		var label: Label = refs[key]
		var rect: TextureRect = refs[key + "_icon"]
		if not label.visible:
			continue
		label.add_theme_font_size_override("font_size", 12)
		var text_width := ceilf(label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
		var width := 16.0 + 3.0 + text_width + 10.0
		if widths[-1] + width > available and not rows[-1].is_empty():
			rows.append([])
			widths.append(0.0)
		rows[-1].append({"label": label, "icon": rect, "width": width, "text_width": text_width})
		widths[-1] += width
	resource_width = widths.max()
	for row_index in rows.size():
		var left: float = size.x - widths[row_index]
		var height := TOP / rows.size()
		var center_y := height * (row_index + 0.5)
		for item in rows[row_index]:
			var label: Label = item.label
			var rect: TextureRect = item.icon
			rect.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			rect.position = Vector2(left + 4, center_y - 8)
			rect.size = Vector2(16, 16)
			label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			label.mouse_filter = Control.MOUSE_FILTER_PASS
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = Vector2(left + 23, center_y - height / 2)
			label.size = Vector2(item.text_width, height)
			left += item.width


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
		var hint := "%s\n持有：%s" % [entry.tip, exact]
		label.tooltip_text = hint
		refs[key + "_icon"].tooltip_text = hint
	_arrange_resources()
	queue_redraw()

## 库存概览允许省略低位；向下取整，避免显示超过实际持有量。
## 价格等需要精确数值的界面继续使用各自的格式。
static func compact_amount(value: int) -> String:
	return preload("res://scripts/views/resource_text.gd").compact_amount(value)


func set_background(texture: Texture2D) -> void:
	background_texture = texture
	if is_instance_valid(scenery):
		scenery.visible = texture == null
	if is_instance_valid(foreground_scenery):
		foreground_scenery.visible = texture == null
	queue_redraw()

func window_polygon() -> PackedVector2Array:
	# The continuous paper header and its native input region share one outline.
	var w := size.x
	return PackedVector2Array([Vector2(2, 0), Vector2(w - 2, 0), Vector2(w, 2), Vector2(w, size.y), Vector2(0, size.y), Vector2(0, 2)])

func _style_chrome() -> void:
	for button in [refs.home, nav.expedition]:
		for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			button.add_theme_color_override(state, Color("493e31"))
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation", 8)
	for button in [refs.compact_dock, refs.save, refs.hide_dock, refs.dock_drag, nav.settings, refs.quit]:
		# Large input targets remain; only the visual chrome becomes lighter.
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", UI.ornament("f8f0da", "d0bd96", 4, "button"))
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, UI.ornament("dcc8a3", "b29b72", 4, "button"))
		button.add_theme_stylebox_override("focus", UI.ornament("00000000", "a5794e", 4, "focus"))
		button.add_theme_constant_override("icon_max_width", 17)

func _draw() -> void:
	if refs.is_empty() or size.x < 1:
		return
	var w := size.x
	var h := size.y
	var scene := Rect2(0, TOP, w, h - TOP)
	if background_texture != null:
		var extent := background_texture.get_size()
		var factor := maxf(scene.size.x / extent.x, scene.size.y / extent.y)
		var crop := scene.size / factor
		var tint := Color.WHITE.lerp(Color(0.33, 0.42, 0.64), daylight.x)
		tint *= Color.WHITE.lerp(Color(1.1, 0.84, 0.73), daylight.y)
		draw_texture_rect_region(background_texture, scene, Rect2(Vector2((extent.x - crop.x) / 2, extent.y - crop.y), crop), tint)
	else:
		draw_rect(scene, Color("d8e9e5"))
	# One quiet paper surround replaces the stacked raised control frames.
	draw_rect(Rect2(0, 0, w, TOP), Color("eee8d8"))
	draw_line(Vector2(2, 1), Vector2(w - 2, 1), Color("faf5e8"))
	draw_line(Vector2(0, TOP - 1), Vector2(w, TOP - 1), Color("b9ad91"))
	for x in [0.0, w - RAIL]:
		draw_rect(Rect2(x, TOP, RAIL, h - TOP), Color("e7dfca"))
		for index in [1, 2]:
			var y: float = TOP + (h - TOP) * index / 3.0
			draw_line(Vector2(x + 10, y), Vector2(x + RAIL - 10, y), Color("c9b995"))
	draw_line(Vector2(RAIL - 1, TOP), Vector2(RAIL - 1, h), Color("baae91"))
	draw_line(Vector2(w - RAIL, TOP), Vector2(w - RAIL, h), Color("baae91"))
	draw_line(Vector2(0, h - 1), Vector2(w, h - 1), Color("b6a887"))
	# Compact navigation reads like two labels on a single wooden rail.
	for i in range(2):
		var button: Button = refs.home if i == 0 else nav.expedition
		var selected := button.button_pressed
		var hovered := button.is_hovered() or button.has_focus()
		var x := w / 2 - TAB_WIDTH + TAB_WIDTH * i
		if selected or hovered:
			draw_style_box(UI.ornament("e1cfab" if selected else "f7efdd", "c6b18b", 0, "button"), Rect2(x + 4, 4, TAB_WIDTH - 8, TOP - 8))
		if selected:
			draw_line(Vector2(x + 18, TOP - 4), Vector2(x + TAB_WIDTH - 18, TOP - 4), Color("985e45"), 2.0)
		elif hovered:
			draw_line(Vector2(x + 22, TOP - 4), Vector2(x + TAB_WIDTH - 22, TOP - 4), Color("b4a17d"))

var headquarters_level := 0
var headquarters_bounds := Rect2()
func set_headquarters_level(level: int) -> void:
	level = clampi(level,1,39)
	if headquarters_level == level: return
	headquarters_level = level
	$CampBadge/Level.set_level(level)
	var building: TextureRect = $Camp/ThatchHouse
	building.texture = load("res://assets/backgrounds/frames/camp_levels/level_%02d.png"%level)
	building.material.set_shader_parameter("roof_tile", level - 1)
	building.material.set_shader_parameter("window_tile", level - 1)
	headquarters_bounds = Rect2(building.texture.get_image().get_used_rect())
	building.stretch_mode = TextureRect.STRETCH_SCALE
	building.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	building.tooltip_text = "本阵 Lv.%d"%level
	$Camp/TeaHouse.hide()
	_arrange_headquarters()
	_update_ground_lights()

func _arrange_headquarters() -> void:
	if headquarters_bounds.size.x <= 0 or headquarters_bounds.size.y <= 0:
		return
	var entrance: Button = $Camp
	var building: TextureRect = $Camp/ThatchHouse
	# Match the forge and pavilion foundations, twenty pixels above the plaque edge.
	# Fit visible architecture, not the transparent 512x448 authoring canvas.
	var ground := entrance.size.y - 20.0
	var available := Vector2(minf(160.0, entrance.size.x - 24.0), minf(100.0, ground - 4.0))
	if available.x <= 0 or available.y <= 0:
		return
	var fit := minf(available.x / headquarters_bounds.size.x, available.y / headquarters_bounds.size.y)
	building.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	building.size = Vector2(512,448) * fit
	building.position = Vector2(entrance.size.x * 0.5,ground) - Vector2(256,416) * fit
	var visible_rect := Rect2(headquarters_bounds.position * fit,headquarters_bounds.size * fit)
	building.set_meta("camp_visible_rect",visible_rect)
	# Expanded headquarters occupy the old bench space; keep props clear of the wall.
	var bench: TextureRect = $Camp/ParasolBench
	var bench_left := building.position.x + visible_rect.end.x + 6.0
	bench.visible = bench_left + bench.size.x <= entrance.size.x - 6.0
	if bench.visible:
		bench.position.x = bench_left
	for shadow_name in ["SoftShadow","ContactShadow"]:
		var shadow: ColorRect = building.get_node(shadow_name)
		shadow.position = Vector2(visible_rect.position.x + visible_rect.size.x * 0.08,416.0 * fit)
		shadow.size = Vector2(visible_rect.size.x * 0.84,1.0)
