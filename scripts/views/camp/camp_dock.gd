@tool
extends Control
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const Bindings = preload("res://scripts/views/shared/scene_bindings.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
## Scene strip composition. Seasonal background and facility textures are replaceable.
const TOP := 32.0
const RAIL := 0.0
const TAB_WIDTH := 96.0
const TAB_COUNT := 2
const UTILITY_BTN_SIZE := 24.0
const UTILITY_GAP := 4.0
const UTILITY_PAD := 2.0
const UTILITY_MARGIN_R := 10.0
const RIBBON_Y := 26.0
const RIBBON_HEIGHT := preload("res://scripts/views/shared/sky_hover_ribbon.gd").ACTION_HEIGHT
signal clock_updated(minute: int)
signal storehouse_requested
signal expedition_team_requested(team: int)
signal dock_snap_requested
signal npc_clicked(npc_id: String)
signal npc_quick_greet_requested(npc_id: String)
signal weather_prayer_changed(mode: String, target_day: int)
signal occasion_changed(festival_id: String, event_id: String)
signal scenery_audio_requested(kind: String)
const Calendar = preload("res://scripts/views/camp/camp_calendar.gd")
const AlmanacArt = preload("res://scripts/views/camp/almanac_art.gd")
const ProceduralBuildings = preload("res://scripts/views/camp/camp_buildings_procedural.gd")
const ProceduralFacilities = preload("res://scripts/views/camp/camp_facilities_procedural.gd")
const CampVillagers = preload("res://scripts/views/camp/camp_villagers.gd")
const CampBuildingFx = preload("res://scripts/views/camp/camp_building_fx.gd")
const CampTactileFx = preload("res://scripts/views/camp/camp_tactile_fx.gd")
const CampLivingFx = preload("res://scripts/views/camp/camp_living_fx.gd")
const CampAmbientAudio = preload("res://scripts/views/camp/camp_ambient_audio.gd")
const SkyRibbon = preload("res://scripts/views/shared/sky_hover_ribbon.gd")
const TeamStatus = preload("res://scripts/contracts/expedition_team_status.gd")
const ExpeditionCaption = preload("res://scripts/views/camp/camp_expedition_caption.gd")
const TopbarRibbons = preload("res://scripts/views/camp/camp_topbar_ribbons.gd")
const BUILDING_SHADER = preload("res://assets/camp/shaders/camp_building.gdshader")
const BACKDROP_SHADER = preload("res://assets/camp/shaders/camp_backdrop.gdshader")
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
var weather := preload("res://scripts/views/camp/camp_weather_transition.gd").new()
const TextureMotion = preload("res://scripts/views/camp/camp_texture_motion.gd")
const FoliageShader = preload("res://assets/camp/shaders/camp_foliage.gdshader")
var thunder_enabled := true
var precipitation_enabled := true
var seasonal_particles_enabled := true
var festival_decor_enabled := true
var daylight_mode := "cycle"
var ambient_audio_enabled := true
var ambient_audio: Node
var living_fx: Control
var _streetlamp_lit := PackedFloat32Array()
var _unlocked_achievements := 0
var temperature := 0.0
var wind := 0.0
var current_minute := 480.0
var foliage: Array[TextureRect] = []
var conditions := {}
var phenomena := {}
var phenomena_vec := Vector4.ZERO
var phenomena_ext := Vector4.ZERO
var _intraday_weather := -1
var celestial := {}
var celestial_vec := Vector4(0.5, 0.72, 0.25, -0.5)
var climate_blessing := {}
var _gameplay_calendar := {}
var active_festival_id := ""
var active_event_id := ""
var active_term_decor := ""
const MINUTES_PER_DAY := 1440
const STARTING_GAME_SECONDS := 400.0
var game_seconds := STARTING_GAME_SECONDS
var _clock_synced := false
var _ambient_weather_wait := 0.0
var clock_offset_seconds := 0.0
var preview_minute := -1
## 顶栏仅展示基础货币，其余高级资材由悬停展开的第二行呈现；术语与顺序统一取自 UI.Resources / Glossary。
var RESOURCES: Array[Dictionary] = UI.Resources.entries()
const BASE_RESOURCES := UI.Resources.BASE_KEYS
var refs := {}
var nav := {}
var background_texture: Texture2D
var daylight := Vector3.ZERO
var scenery: Control
const WeatherMotion = preload("res://scripts/views/shared/motion_guard.gd")
var _weather_motion_enabled := true
var _weather_sample_clock := 0.0
const WEATHER_SAMPLE_INTERVAL := 1.0 / 15.0
var foreground_scenery: Control
var building_fx: Control
var tactile_fx: Control
var teru_bozu_hit: Control
var villagers: Control
var streetlamps_layer: Control
var sky_chrome_layer: Control
var outer_rim_layer: Control
var _last_chime_poke_ms := -1000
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
var expedition_failed := false
var _expedition_team_fighting := [false, false]
var _expedition_team_failed := [false, false]
var _expedition_caption: ExpeditionCaption
var active_page := ""
var _camp_plaque_rect := Rect2()
var _almanac_plaque_rect := Rect2()
var _resource_strip_rect := Rect2()
var _utility_strip_rect := Rect2()
var _resources_hovered := false
var _dock_hovered := false
var _utility_alpha := 0.88
var _utility_tween: Tween
var _occasion_pill: PanelContainer
var _occasion_pill_style: StyleBoxFlat
var _occasion_badge_icon: TextureRect
var _occasion_badge_label: Label
var _climate_full_text := ""
var _climate_compact_text := ""
var _topbar_ribbons: CampTopbarRibbons
var _materials_popup: PanelContainer
var _materials_rows: Dictionary = {}
var _materials_stocked_count := 0
var _materials_mithril_full := false
var _system_menu_btn: Button
var _system_popup: PanelContainer
var _canopy_expand := 0.0

func set_active_page(key: String) -> void:
	if active_page == key:
		return
	active_page = key
	for facility_key in ["roster", "forge", "camp", "achievements", "pvp"]:
		if nav.has(facility_key):
			var btn: Control = nav[facility_key]
			if btn.get("window_active") != null:
				btn.window_active = (facility_key == key)
			btn.self_modulate = Color.WHITE
	_sync_utility_visibility(false)
	queue_redraw()

func set_camp_upgrade_ready(ready: bool) -> void:
	if camp_upgrade_ready == ready:
		return
	camp_upgrade_ready = ready
	_sync_facility_attentions_visuals()
	queue_redraw()

var _neighbor_wish_ready := false
var _achievement_claim_ready := false

func set_facility_attentions(camp_upgrade: bool, neighbor_wish: bool, achievement_ready: bool) -> void:
	var changed := camp_upgrade_ready != camp_upgrade or _neighbor_wish_ready != neighbor_wish or _achievement_claim_ready != achievement_ready
	camp_upgrade_ready = camp_upgrade
	_neighbor_wish_ready = neighbor_wish
	_achievement_claim_ready = achievement_ready
	if changed:
		_sync_facility_attentions_visuals()
		queue_redraw()

func _sync_facility_attentions_visuals() -> void:
	if nav.has("camp") and nav.camp.has_method("set_attention"):
		if camp_upgrade_ready:
			nav.camp.set_attention(true, Color("e66248"))
		elif _neighbor_wish_ready:
			nav.camp.set_attention(true, Color("e8b95a"))
		else:
			nav.camp.set_attention(false)
	if nav.has("achievements") and nav.achievements.has_method("set_attention"):
		nav.achievements.set_attention(_achievement_claim_ready, Color("e8b95a"))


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
	_mount_tactile_fx()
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
		rock_mat.set_shader_parameter("ground_decoration", true)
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
	_mount_teru_bozu_hit()
	_mount_sky_layers()
	_style_chrome()
	draw.connect(_sync_overlay_redraws)
	if not Engine.is_editor_hint():
		calendar.origin = 0
		$DaylightTimer.timeout.connect(_sync_daylight)
		WeatherMotion.bind(self, _sync_weather_visibility, false)
		$DaylightTimer.start()
		_sync_daylight()
	for button in [nav.get("bag"), nav.codex, nav.expedition, refs.camp_shortcut, nav.almanac, nav.settings, refs.compact_dock, refs.hide_dock, refs.quit, _system_menu_btn]:
		if not is_instance_valid(button):
			continue
		button.mouse_entered.connect(_on_dock_hover_changed)
		button.mouse_exited.connect(_on_dock_hover_changed)
		button.focus_entered.connect(_on_dock_hover_changed)
		button.focus_exited.connect(_on_dock_hover_changed)
		button.mouse_entered.connect(queue_redraw)
		button.mouse_exited.connect(queue_redraw)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		button.button_down.connect(queue_redraw)
		button.button_up.connect(queue_redraw)
		if button.toggle_mode:
			button.toggled.connect(func(_pressed): queue_redraw())
	for fkey in ["roster", "forge", "camp", "achievements", "pvp"]:
		if nav.has(fkey):
			nav[fkey].mouse_entered.connect(_on_dock_hover_changed)
			nav[fkey].mouse_exited.connect(_on_dock_hover_changed)
	mouse_entered.connect(_on_dock_hover_changed)
	mouse_exited.connect(func():
		if _resources_hovered:
			_resources_hovered = false
			_sync_resource_colors()
			queue_redraw()
		_on_dock_hover_changed())
	_sync_utility_visibility(true)
	resized.connect(arrange)
	arrange()


func _sync_overlay_redraws() -> void:
	if is_instance_valid(sky_chrome_layer):
		sky_chrome_layer.queue_redraw()
	if is_instance_valid(outer_rim_layer):
		outer_rim_layer.queue_redraw()


func _mount_sky_layers() -> void:
	if not is_instance_valid(sky_chrome_layer):
		sky_chrome_layer = Control.new()
		sky_chrome_layer.name = "SkyChrome"
		sky_chrome_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sky_chrome_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky_chrome_layer.draw.connect(_draw_sky_chrome)
		add_child(sky_chrome_layer)
	# Place SkyChrome above full-bleed Scenery, buildings, Atmosphere, ForegroundScenery & FrameShadow.
	move_child(sky_chrome_layer, get_child_count() - 1)
	var top_controls: Array[Node] = []
	for node_name in ["Home", "Bag", "Codex", "Expedition", "CampShortcut", "CampBadge", "Almanac", "CompactDock", "Save", "HideDock", "DockDrag", "Settings", "Quit"]:
		if has_node(node_name):
			top_controls.append(get_node(node_name))
	for entry in RESOURCES:
		var k := String(entry.key)
		if refs.has(k + "_icon") and is_instance_valid(refs[k + "_icon"]):
			top_controls.append(refs[k + "_icon"])
		if refs.has(k) and is_instance_valid(refs[k]):
			top_controls.append(refs[k])
	if is_instance_valid(_system_menu_btn):
		top_controls.append(_system_menu_btn)
	if is_instance_valid(_materials_popup):
		top_controls.append(_materials_popup)
	if is_instance_valid(_system_popup):
		top_controls.append(_system_popup)
	if is_instance_valid(_topbar_ribbons):
		top_controls.append(_topbar_ribbons.expedition_ribbon)
	for ctrl in top_controls:
		move_child(ctrl, get_child_count() - 1)
	if not is_instance_valid(outer_rim_layer):
		outer_rim_layer = Control.new()
		outer_rim_layer.name = "OuterRim"
		outer_rim_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		outer_rim_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		outer_rim_layer.draw.connect(_draw_outer_rim)
		add_child(outer_rim_layer)
	move_child(outer_rim_layer, get_child_count() - 1)


func _on_dock_hover_changed() -> void:
	var over := false
	var det := get_global_transform_with_canvas().determinant()
	if not is_zero_approx(det):
		over = Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
	for btn in [refs.get("compact_dock"), _system_menu_btn]:
		if is_instance_valid(btn) and (btn.is_hovered() or (btn.has_focus() and UI.is_keyboard_focus_visible())):
			over = true
			break
	if over != _dock_hovered:
		_dock_hovered = over
		_sync_utility_visibility(false)


func _sync_utility_visibility(instant := false) -> void:
	var pop_open := is_instance_valid(_system_popup) and _system_popup.visible
	var revealed := _dock_hovered or active_page == "settings" or pop_open
	var target := 1.0 if revealed else 0.88
	if _utility_tween != null:
		_utility_tween.kill()
		_utility_tween = null
	if instant or not is_inside_tree() or Engine.is_editor_hint():
		_set_utility_alpha(target)
		return
	_utility_tween = TweenSlots.restart_tween(self, &"utility_tween")
	_utility_tween.tween_method(_set_utility_alpha, _utility_alpha, target, 0.14 if revealed else 0.20).set_trans(Tween.TRANS_SINE)


func _set_utility_alpha(value: float) -> void:
	_utility_alpha = clampf(value, 0.0, 1.0)
	var pop_open := is_instance_valid(_system_popup) and _system_popup.visible
	for btn in [refs.get("compact_dock"), _system_menu_btn]:
		if is_instance_valid(btn):
			var bright: bool = btn.is_hovered() or (btn.has_focus() and UI.is_keyboard_focus_visible()) or (btn == _system_menu_btn and (active_page == "settings" or pop_open))
			btn.modulate = Color(1.0, 1.0, 1.0, 1.0 if bright else _utility_alpha)
	if is_instance_valid(sky_chrome_layer):
		sky_chrome_layer.queue_redraw()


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
	layer.offset_top = 0.0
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
## When sunrise_min & sunset_min are provided (> 0), warps the diurnal curve to match real seasonal day length
## (summer ~14.3h long day vs winter ~9.7h short day) while keeping noon=0.0, midnight=1.0, and peak twilight at sunrise/sunset.
static func daylight_at(seconds: float, sunrise_min := -1.0, sunset_min := -1.0) -> Vector3:
	var angle := fposmod(seconds, DAY_CYCLE_SECONDS) * TAU / DAY_CYCLE_SECONDS
	if sunrise_min > 60.0 and sunset_min > sunrise_min + 120.0 and sunset_min < 1380.0:
		var m := fposmod((seconds / DAY_CYCLE_SECONDS + 0.5) * 1440.0, 1440.0)
		var half_day_am := maxf(60.0, 720.0 - sunrise_min)
		var half_day_pm := maxf(60.0, sunset_min - 720.0)
		if m >= sunrise_min and m <= 720.0:
			angle = -PI * 0.5 * (720.0 - m) / half_day_am
		elif m > 720.0 and m <= sunset_min:
			angle = PI * 0.5 * (m - 720.0) / half_day_pm
		elif m > sunset_min:
			angle = PI * 0.5 + PI * 0.5 * (m - sunset_min) / maxf(60.0, 1440.0 - sunset_min)
		else:
			angle = -PI + PI * 0.5 * m / sunrise_min
	var darkness := (1.0 - cos(angle)) * 0.5
	var twilight := 1.0 - smoothstep(0.0, 0.46, absf(darkness - 0.48))
	return Vector3(darkness, twilight, sin(angle))

# The existing cycle starts at noon. The settings control uses midnight as zero.
static func _phase_for_minute(minute: int) -> float:
	return (float(minute) / MINUTES_PER_DAY - 0.5) * DAY_CYCLE_SECONDS

func set_game_clock(seconds: float, gameplay_calendar: Dictionary = {}) -> void:
	var calendar_changed := _gameplay_calendar != gameplay_calendar
	_gameplay_calendar = gameplay_calendar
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
	if first_sync or moved or calendar_changed or next_day != day_before:
		_sync_daylight(-1.0, false, {}, gameplay_calendar)


func advance_game_clock(delta: float) -> void:
	if delta <= 0.0 or not _clock_synced:
		return
	var prev_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	game_seconds += delta
	var curr_day := Calendar.game_day(maxf(0.0, game_seconds + clock_offset_seconds))
	if preview_minute < 0 and curr_day != prev_day:
		_sync_daylight()
	elif not is_processing() and weather.active and is_instance_valid(ambient_audio) and ambient_audio.has_audible_space():
		_ambient_weather_wait -= delta
		if _ambient_weather_wait <= 0.0:
			_ambient_weather_wait = 0.5
			weather.sample(Time.get_unix_time_from_system())
			_sync_ambient_conditions()


func restore_environment(values: Dictionary) -> void:
	var stored: Variant = values.get("camp_environment", {})
	var state: Dictionary = stored if stored is Dictionary else {}
	preview_minute = -1
	calendar.apply_gameplay_settings(values)
	clock_offset_seconds = calendar.clock_offset_seconds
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

func _process(delta: float) -> void:
	_weather_sample_clock += delta
	var effective := maxf(0.0, game_seconds + clock_offset_seconds)
	if preview_minute < 0 and maxi(1, Calendar.game_day(effective) + calendar.origin) != conditions.get("day", 1):
		_sync_daylight()
	elif _weather_sample_clock >= WEATHER_SAMPLE_INTERVAL:
		_weather_sample_clock = fposmod(_weather_sample_clock, WEATHER_SAMPLE_INTERVAL)
		_update_weather(Time.get_unix_time_from_system())

func set_thunder_enabled(enabled: bool) -> void:
	thunder_enabled = enabled; $Thunder.set_strength(weather.storm.z if enabled else 0.0)
func set_precipitation_enabled(enabled: bool) -> void:
	precipitation_enabled = enabled; _update_weather(Time.get_unix_time_from_system())
func set_seasonal_particles_enabled(enabled: bool) -> void:
	seasonal_particles_enabled = enabled
	if is_instance_valid(scenery):
		var fl := scenery.get_node("FallingLeaves")
		fl.visible = enabled; fl.set_motion_enabled(_weather_motion_enabled and enabled)
		scenery.get_node("LeafPiles").visible = enabled

func set_festival_decor_enabled(enabled: bool) -> void:
	festival_decor_enabled = enabled
	if is_instance_valid(building_fx): building_fx.decor_enabled = enabled; building_fx.queue_redraw()
func set_daylight_mode(mode: String) -> void:
	daylight_mode = mode if mode in ["cycle", "realtime", "day", "night"] else "cycle"
	_sync_daylight()
func set_villager_bubbles_enabled(enabled: bool) -> void:
	if not is_instance_valid(villagers): return
	villagers.bubbles_enabled = enabled; villagers.queue_redraw()
	if not enabled: villagers.speech_bubbles.clear()

func set_ambient_audio_enabled(enabled: bool) -> void:
	ambient_audio_enabled = enabled
	if is_instance_valid(ambient_audio):
		ambient_audio.set_enabled(enabled)
		if enabled:
			_sync_ambient_conditions()

func _sync_ambient_conditions() -> void:
	if is_instance_valid(ambient_audio):
		ambient_audio.set_conditions(weather.rates.x, wind, int(conditions.get("season", 0)), daylight.x,
			weather.rates.y, weather.storm.y, active_festival_id, active_event_id, active_term_decor, temperature,
			int(conditions.get("weather", 0)))


func _sync_weather_visibility() -> void:
	if WeatherMotion.visible(self) and not conditions.is_empty():
		_sync_daylight()
	else:
		set_process(false)


func _update_weather(now: float) -> void:
	weather.sample(now)
	_sync_ambient_conditions()
	var dock_visible := WeatherMotion.visible(self)
	if dock_visible:
		scenery.get_node("FallingLeaves").set_surface(weather.wetness + weather.ice, weather.snow_depth.y)
		var cur_w := int(conditions.get("weather", 0))
		if $Thunder.has_method("set_mode"):
			$Thunder.set_mode("winter_muffled" if cur_w == 26 else ("distant_heat" if cur_w == 27 else "sharp"))
		var thunder_str := maxf(weather.storm.z, 0.28 if cur_w == 27 else 0.0) if thunder_enabled else 0.0
		$Thunder.set_strength(thunder_str)
	RenderingServer.global_shader_parameter_set(&"camp_precipitation", weather.rates if precipitation_enabled else Vector2.ZERO)
	RenderingServer.global_shader_parameter_set(&"camp_storm", weather.storm if thunder_enabled else Vector3(weather.storm.x, weather.storm.y, 0.0))
	RenderingServer.global_shader_parameter_set(&"camp_wetness", weather.wetness if precipitation_enabled else 0.0)
	RenderingServer.global_shader_parameter_set(&"camp_ice", Vector2(weather.ice, weather.crust) if precipitation_enabled else Vector2.ZERO)
	RenderingServer.global_shader_parameter_set(&"camp_roof_drip", weather.roof_drip if precipitation_enabled else 0.0)
	RenderingServer.global_shader_parameter_set(&"camp_snow_depth", weather.snow_depth if precipitation_enabled else Vector2.ZERO)
	RenderingServer.global_shader_parameter_set(&"camp_climate", Vector4(conditions.season, weather.sky.x, weather.sky.y, weather.sky.z))
	if dock_visible:
		_sync_facility_lighting()
	set_process(weather.active and dock_visible and _weather_motion_enabled)

func _update_wind(value: float) -> void:
	wind = value
	RenderingServer.global_shader_parameter_set(&"camp_wind", value)
	if not WeatherMotion.visible(self):
		return
	scenery.get_node("FallingLeaves").set_conditions(conditions.season, value)
	_sync_villagers_env()
	for plant in foliage:
		var speed := absf(value) * 1.6
		if plant.get_meta("camp_wind_speed", -1.0) != speed:
			plant.set_meta("camp_wind_speed", speed)
			TextureMotion.configure_texture(plant, plant.get_meta("camp_motion_enabled", true))
			plant.texture.speed_scale = speed

func set_motion_enabled(enabled: bool) -> void:
	_weather_motion_enabled = enabled
	_expedition_caption.set_playing(expedition_active and enabled)
	WeatherMotion.sync(self, weather.active and enabled)
	if is_instance_valid(ambient_audio):
		ambient_audio.set_ornaments(enabled)
	TextureMotion.apply(self, enabled)
	if is_instance_valid(scenery) and scenery.has_method("set_motion_enabled"):
		scenery.set_motion_enabled(enabled)
	scenery.get_node("FallingLeaves").set_motion_enabled(enabled and seasonal_particles_enabled)
	if is_instance_valid(building_fx):
		building_fx.set_motion_enabled(enabled)
	if is_instance_valid(tactile_fx):
		tactile_fx.set_motion_enabled(enabled)
	if is_instance_valid(villagers):
		villagers.set_motion_enabled(enabled)

func _sync_daylight(explicit_game_seconds := -1.0, manual := false, saved: Dictionary = {}, daily: Dictionary = {}) -> void:
	var wall_now := Time.get_unix_time_from_system()
	var base_seconds := explicit_game_seconds if explicit_game_seconds >= 0.0 else game_seconds
	var effective_seconds := maxf(0.0, base_seconds + clock_offset_seconds)
	var day := maxi(1, Calendar.game_day(effective_seconds) + calendar.origin)
	if preview_minute >= 0 and not manual:
		day = int(conditions.get("day", day))
	var has_model_day: bool = daily.get("day") == day
	var env_dirty: bool = manual or int(conditions.get("day", -1)) != day or (has_model_day and conditions != daily)
	if env_dirty:
		var previous_day: int = int(conditions.get("day", day + 1))
		calendar.clear_expired_prayer(day)
		conditions = daily if has_model_day else calendar.conditions(day)
		_sync_teru_bozu_visual()
		var forecast: int = int(conditions.weather)
		var rates := calendar.precipitation(forecast)
		if manual:
			weather.sample(wall_now)
			_set_thermal_clock(int(conditions.season), effective_seconds, wall_now, day, forecast, wind)
			weather.change_to(forecast, wall_now, rates)
		else:
			_resume_weather(previous_day, day, wall_now, effective_seconds, saved)
	var day_frac := fposmod(effective_seconds, DAY_CYCLE_SECONDS) / DAY_CYCLE_SECONDS
	var minute := floori(day_frac * MINUTES_PER_DAY + 0.000001) % MINUTES_PER_DAY
	var phase := fposmod((day_frac - 0.5) * DAY_CYCLE_SECONDS, DAY_CYCLE_SECONDS)
	if preview_minute >= 0:
		minute = preview_minute
		phase = _phase_for_minute(minute)
	elif daylight_mode != "cycle":
		minute = CampLivingFx.resolve_daylight_minute(daylight_mode, minute)
		phase = _phase_for_minute(minute)
	current_minute = float(minute)
	var season: int = int(conditions.season)
	var base_weather := int(conditions.weather)
	var eff_weather := base_weather
	if calendar.weather_override < 0 and preview_minute < 0 and not calendar.overrides.has("rain") and not calendar.overrides.has("snow"):
		eff_weather = Calendar.intraday_weather_at(day, base_weather, season, current_minute)
		if _intraday_weather != eff_weather and not env_dirty:
			_intraday_weather = eff_weather
			weather.change_to(eff_weather, wall_now, calendar.precipitation(eff_weather))
	else:
		_intraday_weather = base_weather
	var sun_sr := float(conditions.get("sunrise", -1.0))
	var sun_ss := float(conditions.get("sunset", -1.0))
	# Compute intraday microclimate BEFORE weather.sample() so real afternoon showers drive live rain & surface wetness!
	var intra_pre := Calendar.intraday_profile(day, eff_weather, season, current_minute)
	if calendar.weather_override < 0 and not calendar.overrides.has("rain") and not calendar.overrides.has("snow"):
		var sh_str := float(intra_pre.get("shower_strength", 0.0))
		weather.intraday_rain = sh_str * 1.18
		weather.intraday_cloud = sh_str * 0.36
	else:
		weather.intraday_rain = 0.0
		weather.intraday_cloud = 0.0
	var raw_wind := calendar.wind_at(day, minute)
	_update_wind(raw_wind if calendar.overrides.has("wind") else Calendar.effective_wind_for_weather(raw_wind, eff_weather))
	var desired_thermal_offset := effective_seconds - wall_now - DAY_CYCLE_SECONDS * 0.5
	if weather.held_minute != preview_minute or not is_equal_approx(weather.clock_offset, desired_thermal_offset):
		weather.sample(wall_now)
	_set_thermal_clock(season, effective_seconds, wall_now, day, eff_weather, wind)
	_update_weather(wall_now)
	temperature = weather.temperature_at(wall_now)
	var term_name: String = String(conditions.get("solar_term_name", ""))
	var hh := (minute / 60) % 24
	var mm := minute % 60
	var season_char: String = String(Calendar.SEASONS[season]).left(1)
	_climate_full_text = CopyFormat.meta("%s %d°C" % [season_char, roundi(temperature)], "%02d:%02d" % [hh, mm])
	_climate_compact_text = CopyFormat.meta(season_char, "%02d:%02d" % [hh, mm])
	var weather_name: String = Calendar.WEATHERS[eff_weather].name
	var dock_visible := WeatherMotion.visible(self)
	if dock_visible:
		$Almanac/Summary/SeasonIcon.season = season
		$Almanac/Summary/SeasonIcon.visible = false
		UI.set_copy($Almanac/Summary/Temperature, _climate_full_text)
		$Almanac/Summary/WeatherIcon.weather = eff_weather
		UI.set_copy($Almanac/Summary/Forecast, weather_name)
		$Almanac/Summary/Forecast.visible = false
	daylight = daylight_at(phase, sun_sr, sun_ss)
	celestial = Calendar.celestial_at(day, season, current_minute)
	celestial_vec = celestial.vector
	var prev_fest := active_festival_id
	var prev_ev := active_event_id
	active_festival_id = String(conditions.get("festival_id", ""))
	active_event_id = String(conditions.get("special_event_id", ""))
	active_term_decor = String(conditions.get("solar_term_decor", ""))
	if active_festival_id != prev_fest or active_event_id != prev_ev:
		occasion_changed.emit(active_festival_id, active_event_id)
	phenomena = Calendar.phenomena_at(day, season, eff_weather, current_minute, wind, temperature, daylight.x)
	phenomena_vec = phenomena.vector
	var phenomena_ext_vec: Vector4 = phenomena.get("ext_vector", Vector4.ZERO)
	var micro_vec: Vector4 = phenomena.get("microclimate_vector", Vector4(Calendar.season_progress_at(day, current_minute), 0.0, 0.0, 0.0))
	# Also surface a natural post-rain rainbow (+ faint secondary rainbow) whenever rain clears in daytime while ground stays damp.
	if eff_weather in [0, 1] and weather.wetness >= 0.14 and weather.rates.x <= 0.35 and weather.target_rates.x < 0.12 and daylight.x < 0.58:
		var wet_rb := clampf(smoothstep(0.14, 0.45, weather.wetness) * (1.0 - smoothstep(0.32, 0.58, daylight.x)), 0.0, 1.0)
		phenomena_vec.x = maxf(phenomena_vec.x, wet_rb)
		phenomena_ext_vec.z = maxf(phenomena_ext_vec.z, smoothstep(0.50, 0.92, phenomena_vec.x) * 0.85)
	phenomena_ext = phenomena_ext_vec
	if is_instance_valid(living_fx) and living_fx.has_method("sync_weather_ecology"):
		living_fx.sync_weather_ecology(eff_weather, season, daylight, wind, temperature, weather.wetness, weather.snow_depth.x, weather.frost)
	climate_blessing = conditions.blessing
	var occ_name := String(conditions.get("occasion_name", ""))
	var moon_name: String = String(conditions.get("moon_name", GameText.camp_ui("camp_dock.sync_daylight.string")))
	var occ_acc := ("，%s" % occ_name) if not occ_name.is_empty() else ""
	if dock_visible:
		nav.almanac.accessibility_name = GameText.camp_ui("camp_dock.sync_daylight.nav_almanac_accessibility_name") % [Calendar.SEASONS[season], term_name, occ_acc, moon_name, weather_name, temperature]
		$Almanac/Summary/WeatherIcon.night = daylight.x >= 0.5
		_sync_occasion_badge()
		_arrange_top_left()
	RenderingServer.global_shader_parameter_set(&"camp_daylight", daylight)
	RenderingServer.global_shader_parameter_set(&"camp_moon", Vector2(float(conditions.get("moon_phase", 0.5)), float(conditions.get("moon_illumination", 1.0))))
	RenderingServer.global_shader_parameter_set(&"camp_phenomena", phenomena_vec)
	RenderingServer.global_shader_parameter_set(&"camp_phenomena_ext", phenomena_ext_vec)
	RenderingServer.global_shader_parameter_set(&"camp_microclimate", micro_vec)
	RenderingServer.global_shader_parameter_set(&"camp_celestial", celestial_vec)
	var intra_dict: Dictionary = phenomena.get("intraday", {})
	var eff_frost := maxf(weather.frost, float(intra_dict.get("frost_now", 0.0)) * 0.65)
	RenderingServer.global_shader_parameter_set(&"camp_frost", clampf(eff_frost, 0.0, 1.0))
	var intra_mist: float = float(intra_dict.get("mist_boost", 0.0))
	if intra_mist > 0.01 and calendar.weather_override < 0:
		RenderingServer.global_shader_parameter_set(&"camp_climate", Vector4(conditions.season, weather.sky.x, weather.sky.y, clampf(weather.sky.z + intra_mist, 0.0, 2.0)))
	_sync_ambient_conditions()
	RenderingServer.global_shader_parameter_set(&"camp_night_schedule", Calendar.night_schedule_vec4(current_minute, 0.5, sun_sr, sun_ss))
	if dock_visible:
		_sync_facility_lighting()
	if env_dirty:
		environment_changed.emit(conditions)
	clock_updated.emit(minute)
	if dock_visible:
		queue_redraw()

func _sync_villagers_env(snap := false) -> void:
	var eff_frost := maxf(weather.frost, float((phenomena.get("intraday", {}) as Dictionary).get("frost_now", 0.0)) * 0.65)
	var s_prog := float(phenomena.get("season_progress", Calendar.season_progress_at(int(conditions.get("day", 1)), current_minute)))
	var rime_val := float(phenomena.get("rime_glaze", 0.0))
	var afterglow_val := float(phenomena.get("afterglow", 0.0))
	var dust_val := float(phenomena.get("dust_haze", 0.0))
	var flash_val := 0.0
	if has_node("Thunder") and weather.storm.z > 0.0:
		var thunder_node := $Thunder
		if thunder_node != null and float(thunder_node.strength) > 0.0:
			var lt_age := float(thunder_node.age)
			flash_val = clampf(smoothstep(0.0, 0.06, lt_age) * (1.0 - smoothstep(0.08, 0.42, lt_age)) * weather.storm.z, 0.0, 1.0)
	if is_instance_valid(scenery) and scenery.has_method("set_environment"):
		scenery.set_environment(
			daylight, int(conditions.get("season", 0)), weather.sky.x, weather.snow_depth.y, wind,
			s_prog, weather.wetness, eff_frost, rime_val, weather.rates.x, phenomena_vec.z, afterglow_val, flash_val, dust_val
		)
	if is_instance_valid(scenery) and scenery.has_node("FallingLeaves"):
		var fl := scenery.get_node("FallingLeaves")
		if fl.has_method("set_weather_detail"):
			fl.set_weather_detail(weather.rates.x, weather.storm.y, int(conditions.get("weather", 0)), s_prog)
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
			weather.sky.z,
			phenomena_ext
		)
	if is_instance_valid(building_fx):
		if building_fx.has_method("set_occasion"):
			building_fx.set_occasion(active_festival_id, active_event_id, active_term_decor)
		building_fx.set_environment(
			daylight, wind, int(conditions.get("season", 0)), current_minute,
			weather.rates.x, weather.storm, phenomena_vec,
			eff_frost, int(conditions.get("weather", 0)),
			float(conditions.get("sunrise", -1.0)), float(conditions.get("sunset", -1.0)),
			temperature
		)


func _ensure_occasion_badge() -> void:
	if is_instance_valid(_occasion_pill) or not has_node("Almanac/Summary"):
		return
	var summary_row: HBoxContainer = $Almanac/Summary
	summary_row.add_theme_constant_override("separation", 6)
	if has_node("Almanac/Summary/WeatherIcon"):
		var wi: Control = $Almanac/Summary/WeatherIcon
		wi.custom_minimum_size = Vector2(16, 16)
		wi.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		summary_row.move_child(wi, 0)
	if has_node("Almanac/Summary/Temperature"):
		var tl: Label = $Almanac/Summary/Temperature
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if has_node("Almanac/Summary/SeasonIcon"):
		$Almanac/Summary/SeasonIcon.visible = false
	if has_node("Almanac/Summary/Forecast"):
		$Almanac/Summary/Forecast.visible = false

	_occasion_pill = PanelContainer.new()
	_occasion_pill.name = "OccasionPill"
	_occasion_pill.visible = false
	_occasion_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_occasion_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_occasion_pill_style = StyleBoxFlat.new()
	_occasion_pill_style.bg_color = Color(0.66, 0.24, 0.18, 0.24)
	_occasion_pill_style.set_border_width_all(0)
	_occasion_pill_style.set_corner_radius_all(4)
	_occasion_pill_style.corner_detail = 4
	_occasion_pill_style.content_margin_left = 5.0
	_occasion_pill_style.content_margin_right = 6.0
	_occasion_pill_style.content_margin_top = 1.0
	_occasion_pill_style.content_margin_bottom = 1.0
	_occasion_pill.add_theme_stylebox_override("panel", _occasion_pill_style)
	summary_row.add_child(_occasion_pill)

	var pill_row := HBoxContainer.new()
	pill_row.name = "Row"
	pill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_theme_constant_override("separation", 4)
	_occasion_pill.add_child(pill_row)

	_occasion_badge_icon = UI.icon_rect("", 14, &"light", true)
	_occasion_badge_icon.name = "OccasionIcon"
	pill_row.add_child(_occasion_badge_icon)

	_occasion_badge_label = Label.new()
	_occasion_badge_label.name = "OccasionName"
	_occasion_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_occasion_badge_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_occasion_badge_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_occasion_badge_label.theme_type_variation = "CaptionLabel"
	UI.apply_sky_ink(_occasion_badge_label, UI.SKY_INK, 11, 0.36, 0.72)
	pill_row.add_child(_occasion_badge_label)


func _sync_occasion_badge() -> void:
	_ensure_occasion_badge()
	if not is_instance_valid(_occasion_pill):
		return
	var occ_name := String(conditions.get("occasion_name", ""))
	var is_fest := not active_festival_id.is_empty()
	var is_ev := not active_event_id.is_empty()
	var show_badge := (is_fest or is_ev) and not occ_name.is_empty()
	_occasion_pill.visible = show_badge
	_occasion_badge_icon.visible = show_badge
	_occasion_badge_label.visible = show_badge
	if not show_badge:
		UI.set_copy(_occasion_badge_label, "")
		return
	UI.set_copy(_occasion_badge_label, occ_name)
	var occ_id := active_festival_id if is_fest else active_event_id
	_occasion_badge_icon.texture = AlmanacArt.calendar_icon_texture(occ_id, 14)
	var spec: Dictionary = Calendar.festival_by_id(active_festival_id) if is_fest else Calendar.special_event_by_id(active_event_id)
	var tint := Color(String(spec.get("color", "b53a2a" if is_fest else "45648a")))
	var veil := tint.darkened(0.28 if is_fest else 0.32)
	veil.a = 0.24 if is_fest else 0.22
	_occasion_pill_style.bg_color = veil
	_occasion_badge_label.add_theme_color_override("font_color", Color("f6efe0"))


func set_occasion_override(fest_id: String, ev_id: String) -> void:
	calendar.festival_override = fest_id
	calendar.event_override = ev_id
	refresh_environment()


func trigger_festival_celebration(occ_id := "") -> void:
	var occ := occ_id if not occ_id.is_empty() else (active_festival_id if not active_festival_id.is_empty() else active_event_id)
	if is_instance_valid(building_fx): building_fx.trigger_celebration_burst(occ, 4.5)
	if is_instance_valid(ambient_audio): ambient_audio.trigger_festival_burst(occ)
	CampLivingFx.cheer_villagers(villagers, "upgrade")

func trigger_milestone_celebration(kind: String) -> void:
	CampLivingFx.cheer_villagers(villagers, kind)
	if is_instance_valid(living_fx):
		var cr: Rect2 = building_fx.facility_layouts.get("camp", {}).get("rect", Rect2(size.x * 0.45, size.y * 0.4, 90.0, 70.0)) if is_instance_valid(building_fx) else Rect2(size.x * 0.45, size.y * 0.4, 90.0, 70.0)
		living_fx.emit_milestone_celebration(kind, cr.get_center().x, cr.end.y, size.x)

func set_growth_progress(camp_lv: int, unlocked_ach: int) -> void:
	_unlocked_achievements = maxi(0, unlocked_ach)
	if is_instance_valid(building_fx): building_fx.set_growth_tier(CampLivingFx.growth_tier(camp_lv, _unlocked_achievements))

func _sync_facility_lighting() -> void:
	var sun_sr := float(conditions.get("sunrise", -1.0))
	var sun_ss := float(conditions.get("sunset", -1.0))
	var sched_global := Calendar.night_schedule(current_minute, 0.5, sun_sr, sun_ss)
	RenderingServer.global_shader_parameter_set(&"camp_night_schedule", Vector4(
		float(sched_global.window_lit), float(sched_global.plaque_lamp),
		float(sched_global.street_lamp), float(sched_global.forge_hearth)))
	for key in ["roster", "forge", "camp", "achievements", "pvp"]:
		if nav.has(key) and nav[key].has_method("set_environment_light"):
			var s := Calendar.night_schedule(current_minute, float(FACILITY_STAGGER.get(key, 0.5)), sun_sr, sun_ss)
			nav[key].set_environment_light(daylight, weather.sky.x, float(s.window_lit), float(s.plaque_lamp), float(s.forge_hearth))
	CampLivingFx.sync_dock_lamps(self, sun_sr, sun_ss, Calendar)
	_sync_villagers_env()
	_update_ground_lights()
	_sync_resource_colors()
	queue_redraw()

func set_camp_progress(fraction: float) -> void:
	var bar_width := maxf(0.0, _camp_plaque_rect.size.x - 12.0)
	var prev_frac := camp_progress_fraction
	var previous := _camp_progress_pixels(camp_progress_fraction, bar_width)
	camp_progress_fraction = clampf(fraction, 0.0, 1.0)
	if prev_frac > 0.85 and camp_progress_fraction < 0.20 and is_instance_valid(living_fx) and is_instance_valid(building_fx) and is_visible_in_tree():
		var cr: Rect2 = building_fx.facility_layouts.get("camp", {}).get("rect", Rect2(size.x * 0.45, size.y * 0.4, 90.0, 70.0))
		living_fx.emit_production_motes(Vector2(cr.get_center().x, float(building_fx.facility_layouts.get("camp", {}).get("eave_y", cr.position.y + 24.0))), false)
	if previous != _camp_progress_pixels(camp_progress_fraction, bar_width):
		queue_redraw()


static func _camp_progress_pixels(fraction: float, width: float) -> int:
	return maxi(2, roundi(width * fraction)) if fraction > 0.0 else 0

func set_expedition_team_status(team: int, snapshot: Dictionary) -> void:
	if team < 0 or team >= _expedition_team_fighting.size():
		return
	_topbar_ribbons.set_team_status(team, snapshot)
	_expedition_team_fighting[team] = TeamStatus.is_fighting(snapshot)
	_expedition_team_failed[team] = TeamStatus.kind(snapshot) == TeamStatus.Kind.FAILED
	var active := _expedition_team_fighting.has(true)
	var failed := _expedition_team_failed.has(true)
	if active != expedition_active:
		expedition_active = active
		_expedition_caption.set_playing(active and _weather_motion_enabled)
	if failed != expedition_failed:
		expedition_failed = failed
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
			UI.apply_sky_ink(label, UI.SKY_INK, 12)
			label.set_meta("dock_ref", key)
			label.set_meta("game_ref", key)
			label.visible = BASE_RESOURCES.has(key)
			add_child(label)
			refs[key] = label
			var rect := UI.icon_rect(String(entry.icon), 16, &"light", false)
			rect.name = key.capitalize() + "Icon"
			rect.set_meta("dock_ref", icon_key)
			rect.set_meta("game_ref", icon_key)
			rect.visible = BASE_RESOURCES.has(key)
			add_child(rect)
			refs[icon_key] = rect
		for ctrl in [refs[key], refs[icon_key]]:
			if not ctrl.has_meta("_storehouse_wired"):
				ctrl.set_meta("_storehouse_wired", true)
				ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
				SkyRibbon.set_cursor_safe(ctrl, Control.CURSOR_POINTING_HAND)
				ctrl.mouse_entered.connect(func():
					_resources_hovered = true
					_sync_resource_colors()
					_on_dock_hover_changed()
					_open_materials_ribbon()
					queue_redraw())
				ctrl.mouse_exited.connect(func():
					var det := get_global_transform_with_canvas().determinant()
					if is_zero_approx(det) or not is_resource_strip_point(get_local_mouse_position()):
						_resources_hovered = false
						_sync_resource_colors()
						queue_redraw()
					_schedule_ribbon_close_check()
					_on_dock_hover_changed())
				ctrl.gui_input.connect(func(event: InputEvent):
					if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
						close_ribbons()
						storehouse_requested.emit()
						ctrl.accept_event())
	_ensure_topbar_ribbons()


func _ensure_topbar_ribbons() -> void:
	if is_instance_valid(_topbar_ribbons):
		return
	_topbar_ribbons = TopbarRibbons.new()
	_topbar_ribbons.name = "TopbarRibbons"
	add_child(_topbar_ribbons)
	_topbar_ribbons.setup(
		self,
		RESOURCES,
		BASE_RESOURCES,
		nav,
		refs,
		RIBBON_Y,
		RIBBON_HEIGHT,
		UTILITY_MARGIN_R,
		func() -> Rect2: return _resource_strip_rect,
		func() -> Rect2: return _utility_strip_rect,
		is_resource_strip_point,
		func() -> String: return active_page,
		func() -> float: return _expedition_caption.right_edge()
	)
	_topbar_ribbons.canopy_changed.connect(func(v: float):
		_canopy_expand = v
		if is_instance_valid(sky_chrome_layer):
			sky_chrome_layer.queue_redraw())
	_topbar_ribbons.storehouse_requested.connect(func(): storehouse_requested.emit())
	_topbar_ribbons.expedition_team_requested.connect(expedition_team_requested.emit)
	_topbar_ribbons.utility_visibility_changed.connect(func(active: bool): _sync_utility_visibility(active))
	_topbar_ribbons.chrome_dirty.connect(func():
		if is_instance_valid(sky_chrome_layer):
			sky_chrome_layer.queue_redraw())
	_materials_popup = _topbar_ribbons.materials_ribbon
	_materials_rows = _topbar_ribbons.materials_rows
	_system_menu_btn = _topbar_ribbons.system_menu_btn
	_system_popup = _topbar_ribbons.system_ribbon


func _schedule_ribbon_close_check() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.schedule_close_check()


func close_ribbons() -> bool:
	return is_instance_valid(_topbar_ribbons) and _topbar_ribbons.close_all()



func _arrange_ribbons() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.arrange()


func _open_materials_ribbon() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.open_materials()


func _toggle_materials_popup() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.toggle_materials()


func _open_system_ribbon() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.open_system()


func _toggle_system_popup() -> void:
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.toggle_system()

func arrange() -> void:
	if refs.is_empty() or size.x < 400 or size.y < 128:
		return
	_arrange_utility_strip()
	resource_width = minf(524, (size.x - TAB_WIDTH * TAB_COUNT) / 2 - _utility_strip_rect.size.x - 24.0)
	_arrange_top_left()
	_arrange_center_tabs()
	_arrange_resources()
	_arrange_ribbons()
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


func _arrange_center_tabs() -> void:
	if not nav.has("codex") or not nav.has("expedition"):
		return
	var cx := roundf(size.x * 0.5)
	var rail_left := cx - TAB_WIDTH
	var top_tabs: Array[Button] = []
	if nav.has("bag") and is_instance_valid(nav.bag):
		top_tabs.append(nav.bag)
	top_tabs.append(nav.codex)
	top_tabs.append(nav.expedition)
	var seg_w := (TAB_WIDTH * 2.0) / float(top_tabs.size())
	for i in range(top_tabs.size()):
		var btn: Button = top_tabs[i]
		btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		var x0 := roundf(rail_left + seg_w * float(i))
		var x1 := roundf(rail_left + seg_w * float(i + 1))
		var bw := x1 - x0
		btn.position = Vector2(x0, 4.0)
		btn.size = Vector2(bw, 24.0)
		# Center the icon and caption together inside each tab.
		var font := btn.get_theme_font("font")
		var text_w := ceilf(UI.Typography.text_width(font, btn.text, 12)) if font != null else 24.0
		var icon_gap := UI.Typography.inline_gap(12)
		var content_w := 14.0 + icon_gap + text_w
		var pad_x := maxf(4.0, floorf((bw - content_w) * 0.5))
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var sb := btn.get_theme_stylebox(st)
			if sb is StyleBoxEmpty:
				sb.content_margin_left = pad_x
				sb.content_margin_right = pad_x
				sb.content_margin_top = 0.0
				sb.content_margin_bottom = 0.0
		if btn == nav.expedition:
			_expedition_caption.position.x = pad_x + 14.0 + icon_gap
			_expedition_caption.arrange()


func _arrange_utility_strip() -> void:
	var visible_btns: Array[Button] = []
	for b in [refs.get("compact_dock"), _system_menu_btn]:
		if is_instance_valid(b):
			b.visible = true
			visible_btns.append(b)
	if visible_btns.is_empty():
		_utility_strip_rect = Rect2()
		return
	var total_w := float(visible_btns.size()) * UTILITY_BTN_SIZE + float(maxi(0, visible_btns.size() - 1)) * UTILITY_GAP + UTILITY_PAD * 2.0
	var strip_h := UTILITY_BTN_SIZE
	var sx := roundf(size.x - UTILITY_MARGIN_R - total_w)
	var sy := 4.0
	_utility_strip_rect = Rect2(sx, sy, total_w, strip_h)
	var x := sx + UTILITY_PAD
	for b in visible_btns:
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		b.custom_minimum_size = Vector2(UTILITY_BTN_SIZE, UTILITY_BTN_SIZE)
		b.position = Vector2(x, sy)
		b.size = Vector2(UTILITY_BTN_SIZE, UTILITY_BTN_SIZE)
		x += UTILITY_BTN_SIZE + UTILITY_GAP
	# Keep legacy action buttons mounted inside the top-right utility zone (hidden visually, accessible to smoke tests & menu forwarding).
	var anchor_x := _system_menu_btn.position.x if is_instance_valid(_system_menu_btn) else sx
	for hidden_b in [refs.get("hide_dock"), refs.get("save"), nav.get("settings"), refs.get("quit")]:
		if is_instance_valid(hidden_b):
			hidden_b.visible = false
			hidden_b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			hidden_b.position = Vector2(anchor_x, sy)
			hidden_b.size = Vector2(UTILITY_BTN_SIZE, UTILITY_BTN_SIZE)


func _arrange_top_left() -> void:
	if not has_node("CampBadge") or not has_node("CampShortcut") or not has_node("Almanac"):
		return
	var badge_box: HBoxContainer = $CampBadge
	var caption: Label = $CampBadge/Caption
	var level_node: Control = $CampBadge/Level
	caption.visible = false
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption.position = Vector2(0.0, roundf((TOP - caption.size.y) * 0.5))
	level_node.custom_minimum_size.y = 24.0
	badge_box.position = Vector2(8.0, 0.0)
	badge_box.size.y = TOP
	var lv_w := maxf(42.0, level_node.get_combined_minimum_size().x)
	var camp_w := clampf(lv_w + 10.0, 48.0, 82.0)
	var camp_btn: Button = $CampShortcut
	camp_btn.position = Vector2(5.0, 4.0)
	camp_btn.size = Vector2(camp_w, 24.0)
	_camp_plaque_rect = Rect2(camp_btn.position, camp_btn.size)

	var almanac_btn: Button = $Almanac
	var temp_lbl: Label = $Almanac/Summary/Temperature
	var ax := _camp_plaque_rect.end.x + 12.0
	var max_right := size.x * 0.5 - TAB_WIDTH - 8.0
	var avail_w := maxf(104.0, max_right - ax)
	var t_font := temp_lbl.get_theme_font("font")
	var t_size := temp_lbl.get_theme_font_size("font_size")
	var full_temp_w := ceilf(UI.Typography.text_width(t_font, _climate_full_text if not _climate_full_text.is_empty() else temp_lbl.text, t_size))
	var compact_temp_w := ceilf(UI.Typography.text_width(t_font, _climate_compact_text if not _climate_compact_text.is_empty() else temp_lbl.text, t_size))
	var base_chrome_w := 6.0 + 16.0 + 6.0 + 10.0
	var chosen_temp := _climate_full_text if not _climate_full_text.is_empty() else temp_lbl.text
	var chosen_temp_w := full_temp_w
	var occ_extra := 0.0

	if is_instance_valid(_occasion_pill) and _occasion_pill.visible and is_instance_valid(_occasion_badge_label):
		var o_font := _occasion_badge_label.get_theme_font("font")
		var o_size := _occasion_badge_label.get_theme_font_size("font_size")
		var occ_width := ceilf(UI.Typography.text_width(o_font, _occasion_badge_label.text, o_size))
		occ_extra = 6.0 + 5.0 + 14.0 + 4.0 + 6.0 + occ_width
		if base_chrome_w + full_temp_w + occ_extra > avail_w:
			chosen_temp = _climate_compact_text if not _climate_compact_text.is_empty() else chosen_temp
			chosen_temp_w = compact_temp_w

	if not chosen_temp.is_empty():
		UI.set_copy(temp_lbl, chosen_temp)
	var ideal_w := base_chrome_w + chosen_temp_w + occ_extra
	var aw := clampf(ideal_w, 96.0, avail_w)
	almanac_btn.position = Vector2(ax, 4.0)
	almanac_btn.size = Vector2(aw, 24.0)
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
	var v_lamps: Array[Vector2] = []
	var fx_lamps: Array[Vector2] = []
	var lamp_to_fx := (streetlamps_layer.position - building_fx.position) if (is_instance_valid(streetlamps_layer) and is_instance_valid(building_fx)) else Vector2(0.0, 32.0)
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
		var local_head := lamp.position + Vector2(lamp_size.x * 0.5, lamp_size.y * 0.25)
		v_lamps.append(local_head)
		fx_lamps.append(local_head + lamp_to_fx)
	if is_instance_valid(building_fx):
		building_fx.set_light_anchors(fx_lamps, _plaque_fx_anchors())
	if is_instance_valid(villagers):
		villagers.set_lamp_positions(v_lamps)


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
		"Shop": return "shop"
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

## Pack icon and amount as a vertically centered unit; sit cleanly to the left of the top-right utility strip.
func _arrange_resources() -> void:
	var right_anchor := _utility_strip_rect.position.x - 14.0 if _utility_strip_rect.has_area() else (size.x - 14.0)
	var min_left := size.x * 0.5 + TAB_WIDTH + 8.0
	var available := maxf(96.0, minf(360.0, right_anchor - min_left))
	var compact := available < 160.0
	var font_sz := 11 if compact else 12
	var icon_gap := UI.Typography.inline_gap(font_sz)
	var item_pad := UI.Typography.field_gap(font_sz)
	var rows: Array = [[]]
	var widths: Array[float] = [0.0]
	for entry in RESOURCES:
		var key := String(entry.key)
		if not BASE_RESOURCES.has(key):
			continue
		var label: Label = refs[key]
		var rect: TextureRect = refs[key + "_icon"]
		if not label.visible:
			continue
		label.add_theme_font_size_override("font_size", font_sz)
		UI.Typography.fit_label_icon(rect, label)
		var text_width := ceilf(UI.Typography.text_width(label.get_theme_font("font"), label.text, font_sz))
		var width := font_sz + icon_gap + text_width + item_pad
		if widths[-1] + width > available and not rows[-1].is_empty():
			rows.append([])
			widths.append(0.0)
		rows[-1].append({"label": label, "icon": rect, "width": width, "text_width": text_width})
		widths[-1] += width
	resource_width = float(widths.max())
	resource_dividers.clear()
	var strip_top := 0.0 if rows.size() > 1 else 4.0
	var strip_h := TOP if rows.size() > 1 else 24.0
	var visual_left := 1e9
	var visual_right := -1e9
	for row_index in rows.size():
		var row_items: Array = rows[row_index]
		var trimmed_w := maxf(0.0, widths[row_index] - (item_pad if not row_items.is_empty() else 0.0))
		var left: float = maxf(min_left, right_anchor - trimmed_w - 4.0)
		var height := strip_h / rows.size()
		var center_y := strip_top + height * (row_index + 0.5)
		for item in row_items:
			var label: Label = item.label
			var rect: TextureRect = item.icon
			rect.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			rect.position = Vector2(left, clampf(center_y - font_sz * 0.5, 0.0, TOP - font_sz))
			rect.size = Vector2.ONE * font_sz
			SkyRibbon.set_cursor_safe(rect, Control.CURSOR_POINTING_HAND)
			label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			label.mouse_filter = Control.MOUSE_FILTER_STOP
			SkyRibbon.set_cursor_safe(label, Control.CURSOR_POINTING_HAND)
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var lbl_h := maxf(height, label.get_combined_minimum_size().y)
			label.position = Vector2(left + font_sz + icon_gap, center_y - lbl_h * 0.5)
			label.size = Vector2(item.text_width, lbl_h)
			visual_left = minf(visual_left, rect.position.x)
			visual_right = maxf(visual_right, label.position.x + label.size.x)
			left += item.width
	if visual_right > visual_left:
		_resource_strip_rect = Rect2(maxf(min_left, visual_left - 5.0), strip_top, (visual_right - maxf(min_left, visual_left - 5.0)) + 6.0, strip_h)
	else:
		_resource_strip_rect = Rect2()
	_sync_resource_colors()


func _sync_resource_colors() -> void:
	for entry in RESOURCES:
		var key := String(entry.key)
		if not refs.has(key):
			continue
		UI.apply_sky_ink(refs[key], UI.SKY_INK_HOVER if _resources_hovered else UI.SKY_INK, -1, 0.38, 0.72)


func resource_amounts(snapshot: Dictionary) -> Dictionary:
	var amounts := {}
	for entry in RESOURCES:
		amounts[entry.key] = int(snapshot.get(entry.key, 0))
	for entry in snapshot.get("material_rows", []):
		if amounts.has(entry.id) and not snapshot.has(entry.id):
			amounts[entry.id] = int(entry.amount)
	return amounts

func present_resources(snapshot: Dictionary) -> void:
	if is_instance_valid(villagers) and villagers.has_method("set_wish_npcs"):
		var wish_ids: Array = snapshot.get("camp_npcs", {}).get("wish_ids", [])
		villagers.set_wish_npcs(wish_ids)
	var amounts := resource_amounts(snapshot)
	_materials_stocked_count = 0
	_materials_mithril_full = false
	var mat_cap := int(snapshot.get("metal_cap", 0))
	for entry in RESOURCES:
		var key := String(entry.key)
		var amount := int(amounts[key])
		var is_base := BASE_RESOURCES.has(key)
		var label: Label = refs[key]
		UI.set_copy(label, compact_amount(amount))
		if key == "metals":
			label.text += "/" + compact_amount(mat_cap)
			_materials_mithril_full = mat_cap > 0 and amount >= mat_cap
		if is_base:
			label.visible = amount > 0
			refs[key + "_icon"].visible = amount > 0
		else:
			# Fold all 6 advanced resources cleanly into the click-to-open Washi popover above Gold & Wood
			label.visible = false
			refs[key + "_icon"].visible = false
			if amount > 0:
				_materials_stocked_count += 1
			if is_instance_valid(_topbar_ribbons):
				_topbar_ribbons.update_material_row(key, label.text, amount)
	_arrange_resources()
	_arrange_ribbons()
	queue_redraw()

## 库存概览允许省略低位；向下取整，避免显示超过实际持有量。
## 价格等需要精确数值的界面继续使用各自的格式。
static func compact_amount(value: int) -> String:
	return UI.Resources.compact(value)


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
	if is_instance_valid(tactile_fx):
		tactile_fx.visible = texture == null
	if is_instance_valid(teru_bozu_hit):
		teru_bozu_hit.visible = texture == null
	if is_instance_valid(villagers):
		villagers.visible = texture == null
	queue_redraw()


func _mount_tactile_fx() -> void:
	if is_instance_valid(tactile_fx):
		return
	var layer: Control = CampTactileFx.new()
	layer.name = "CampTactileFx"
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.offset_left = RAIL
	layer.offset_top = 0.0
	layer.offset_right = -RAIL
	layer.offset_bottom = -1.0
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.set_meta("camp_fx_motion", true)
	add_child(layer)
	if has_node("Atmosphere"):
		move_child(layer, $Atmosphere.get_index())
	tactile_fx = layer
	living_fx = CampLivingFx.mount_on_dock(self, RAIL)


func _mount_teru_bozu_hit() -> void:
	if is_instance_valid(teru_bozu_hit):
		return
	var hit := Control.new()
	hit.name = "TeruBozuHit"
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	hit.set_meta("ui_custom_audio", true)
	hit.mouse_entered.connect(func():
		if is_instance_valid(building_fx) and building_fx.has_method("set_prayer_hovered"):
			building_fx.set_prayer_hovered(true)
		_on_dock_hover_changed())
	hit.mouse_exited.connect(func():
		if is_instance_valid(building_fx) and building_fx.has_method("set_prayer_hovered"):
			building_fx.set_prayer_hovered(false)
		_on_dock_hover_changed())
	hit.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			cycle_weather_prayer()
			hit.accept_event())
	add_child(hit)
	teru_bozu_hit = hit
	_sync_teru_bozu_visual()


func _sync_teru_bozu_hit() -> void:
	if not is_instance_valid(teru_bozu_hit) or not is_instance_valid(building_fx):
		return
	var r: Rect2 = building_fx.teru_hit_rect
	if r.has_area():
		teru_bozu_hit.position = building_fx.position + r.position
		teru_bozu_hit.size = r.size
		teru_bozu_hit.visible = background_texture == null
	else:
		teru_bozu_hit.visible = false


func _sync_teru_bozu_visual() -> void:
	var cur_day := int(conditions.get("day", 1))
	var active_mode := calendar.prayer_mode if (not calendar.prayer_mode.is_empty() and calendar.prayer_target_day >= cur_day) else ""
	if is_instance_valid(building_fx) and building_fx.has_method("set_prayer_mode"):
		building_fx.set_prayer_mode(active_mode)


func set_weather_prayer(mode: String) -> void:
	var day := maxi(1, int(conditions.get("day", 1)))
	calendar.set_weather_prayer(mode, day)
	_sync_teru_bozu_visual()
	if not conditions.is_empty():
		environment_changed.emit(conditions)
	weather_prayer_changed.emit(calendar.prayer_mode, calendar.prayer_target_day)


func cycle_weather_prayer() -> void:
	var cur := calendar.prayer_mode
	var next := "sunny" if cur.is_empty() else ("rainy" if cur == "sunny" else "")
	set_weather_prayer(next)


func _canopy_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if not is_instance_valid(scenery) or not is_instance_valid(tactile_fx):
		return out
	var origin := tactile_fx.global_position
	for tree_name in ["CherryTree01", "MapleTree01", "Ginkgo02"]:
		if not scenery.has_node(tree_name):
			continue
		var node: Control = scenery.get_node(tree_name) as Control
		if node == null or not node.visible:
			continue
		var gr := node.get_global_rect()
		if gr.size.x > 8.0 and gr.size.y > 8.0:
			out.append(Rect2(gr.position - origin, Vector2(gr.size.x, gr.size.y * 0.78)))
	return out


func brush_scenery_at(local_pos: Vector2, force := false) -> bool:
	if local_pos.y < TOP or not is_instance_valid(tactile_fx):
		return false
	var hit := false
	if is_instance_valid(building_fx) and building_fx.wind_chime_rect.has_area():
		var b_pos := local_pos - building_fx.position
		if building_fx.wind_chime_rect.has_point(b_pos):
			var now_ms := Time.get_ticks_msec()
			if force or now_ms - _last_chime_poke_ms >= 260:
				_last_chime_poke_ms = now_ms
				var impulse := 2.4 if b_pos.x >= building_fx.wind_chime_rect.get_center().x else -2.4
				building_fx.poke_wind_chime(impulse)
				scenery_audio_requested.emit("wind_chime")
				hit = true
	if tactile_fx.brush_at(local_pos - tactile_fx.position, int(conditions.get("season", 0)), wind, weather.wetness, weather.snow_depth.y, _canopy_rects(), force):
		hit = true
	return hit


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		close_ribbons()


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not is_visible_in_tree():
		return
	if is_instance_valid(_topbar_ribbons):
		_topbar_ribbons.dismiss_on_outside_click(event)
	if event is InputEventMouseMotion:
		var det := get_global_transform_with_canvas().determinant()
		if is_zero_approx(det):
			return
		var local_pos := get_local_mouse_position()
		if local_pos.x >= 0.0 and local_pos.x <= size.x and local_pos.y >= TOP and local_pos.y <= size.y:
			brush_scenery_at(local_pos, false)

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
			_sync_resource_colors()
			if over_res:
				_open_materials_ribbon()
			else:
				_schedule_ribbon_close_check()
			queue_redraw()
		var over_npc := ""
		if pos.y >= TOP and is_instance_valid(villagers):
			over_npc = villagers.pick_npc_at(pos - villagers.position)
			villagers.set_hovered_npc(over_npc)
		elif is_instance_valid(villagers):
			villagers.set_hovered_npc("")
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
				close_ribbons()
				storehouse_requested.emit()
				accept_event()
			elif event.double_click and pos.y < TOP:
				dock_snap_requested.emit()
				accept_event()
			elif pos.y >= TOP and CampLivingFx.handle_dock_click(self, pos, false):
				accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and pos.y >= TOP and CampLivingFx.handle_dock_click(self, pos, true):
			accept_event()

func _style_chrome() -> void:
	var chrome_btns: Array = [refs.home, nav.expedition, nav.codex]
	if nav.has("bag"):
		chrome_btns.append(nav.bag)
	for button in chrome_btns:
		UI.apply_sky_ink(button, Color("f4ead6"), 12, 0.38, 0.78)
		button.add_theme_color_override("font_focus_color", Color("fff9ec"))
		button.add_theme_color_override("font_hover_color", Color("fff9ec"))
		button.add_theme_color_override("font_pressed_color", Color("ffe7b5"))
		button.add_theme_color_override("font_hover_pressed_color", Color("ffe7b5"))
		# Keep the icon and caption on the same text spacing as the rest of the UI.
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.expand_icon = true
		button.add_theme_constant_override("h_separation", UI.Typography.inline_gap(12))
		button.add_theme_constant_override("icon_max_width", 14)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		UI.set_icon_surface(button, &"dark")
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var pad := StyleBoxEmpty.new()
			pad.content_margin_left = 8.0
			pad.content_margin_right = 8.0
			button.add_theme_stylebox_override(st, pad)
	_expedition_caption = ExpeditionCaption.new()
	_expedition_caption.setup(nav.expedition)
	for entry in RESOURCES:
		var icon_key := String(entry.key) + "_icon"
		if refs.has(icon_key) and is_instance_valid(refs[icon_key]):
			UI.set_icon_surface(refs[icon_key], &"dark_color")
	# Top-left slips use pure floating sky ink at rest, blooming into smoky-ink glaze only on hover/active.
	for plaque_btn in [refs.camp_shortcut, nav.almanac]:
		for state in ["normal", "disabled", "hover", "pressed", "hover_pressed"]:
			plaque_btn.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		plaque_btn.add_theme_stylebox_override("focus", UI.ornament("00000000", "d9a95c", 4, "focus"))
		plaque_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if has_node("CampBadge/Caption"):
		UI.apply_sky_ink($CampBadge/Caption, Color("f2ead9"), -1, 0.36, 0.72)
	if has_node("CampBadge/Level") and $CampBadge/Level.has_method("set_sky_mode"):
		$CampBadge/Level.set_sky_mode(true)
	for lbl_path in ["Almanac/Summary/Temperature", "Almanac/Summary/Forecast"]:
		if has_node(lbl_path):
			UI.apply_sky_ink(get_node(lbl_path), UI.SKY_INK, -1, 0.36, 0.72)
	var util_hov := _make_sky_slip_box(Color(0.07, 0.065, 0.06, 0.42), Color(1.0, 0.96, 0.88, 0.24), 4)
	var util_prs := _make_sky_slip_box(Color(0.05, 0.045, 0.04, 0.56), Color(1.0, 0.96, 0.88, 0.28), 4)
	for button in [refs.compact_dock, _system_menu_btn, refs.save, refs.hide_dock, refs.dock_drag, nav.settings, refs.quit]:
		if not is_instance_valid(button):
			continue
		button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		button.add_theme_stylebox_override("hover", util_hov)
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, util_prs)
		button.add_theme_stylebox_override("focus", UI.ornament("00000000", "d9a95c", 2, "focus"))
		button.add_theme_constant_override("icon_max_width", 16)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		UI.set_icon_surface(button, &"dark_color")
func _draw_chevron_on(target: CanvasItem, cx: float, cy: float, col: Color) -> void:
	target.draw_line(Vector2(cx - 1.8, cy - 3.0), Vector2(cx + 1.2, cy), col, 1.25, true)
	target.draw_line(Vector2(cx + 1.2, cy), Vector2(cx - 1.8, cy + 3.0), col, 1.25, true)

func _make_sky_slip_box(bg: Color, top_sheen: Color, radius := 4) -> StyleBoxFlat:
	return UI.sky_slip(bg, top_sheen, radius)

func _draw_sky_slip(target: CanvasItem, rect: Rect2, hovered: bool, pressed: bool, active: bool, tint := Color(0.07, 0.08, 0.10), chevron := true) -> void:
	if not rect.has_area():
		return
	# Restrained sky-ink discipline: zero floating boxes or chevrons at rest; bloom smoky glaze only on hover/active/press.
	if not hovered and not pressed and not active:
		return
	var bg_a := 0.52 if pressed else (0.46 if active else 0.38)
	var bg := Color(tint.r, tint.g, tint.b, bg_a)
	var sheen_a := 0.28 if (hovered or active) else 0.16
	target.draw_style_box(_make_sky_slip_box(bg, Color(1.0, 0.96, 0.88, sheen_a), 4), rect)
	if active:
		target.draw_rect(Rect2(rect.position.x + 8.0, rect.end.y - 1.5, rect.size.x - 16.0, 1.5), Color("e27456"))
	if chevron and hovered:
		var chev_x := rect.end.x - 6.0
		var chev_col := Color("f2c97d")
		_draw_chevron_on(target, chev_x, rect.get_center().y, chev_col)

func _draw() -> void:
	if refs.is_empty() or size.x < 1:
		return
	var scene := Rect2(Vector2.ZERO, size)
	if background_texture != null:
		var extent := background_texture.get_size()
		var factor := maxf(scene.size.x / extent.x, scene.size.y / extent.y)
		var crop := scene.size / factor
		var tint := Color.WHITE.lerp(Color(0.33, 0.42, 0.64), daylight.x)
		tint *= Color.WHITE.lerp(Color(1.1, 0.84, 0.73), daylight.y)
		draw_texture_rect_region(background_texture, scene, Rect2(Vector2((extent.x - crop.x) / 2, extent.y - crop.y), crop), tint)
	else:
		draw_rect(scene, Color("eee8d8"))

func _draw_sky_hairline(target: CanvasItem, x: float) -> void:
	target.draw_rect(Rect2(roundf(x), 11.0, 1.0, 10.0), Color(0.96, 0.92, 0.84, 0.26))


func _draw_sky_chrome() -> void:
	if refs.is_empty() or size.x < 1 or not is_instance_valid(sky_chrome_layer):
		return
	var target := sky_chrome_layer
	var w := size.x
	var dark := clampf(daylight.x, 0.0, 1.0)

	# 0. Seamless atmospheric sky canopy fade — smoothly deepens from 1 row (36px) to 2 rows (72px) on hover with zero split boxes!
	var exp_f := _canopy_expand
	var veil_top := Color(0.04, 0.055, 0.085, lerpf(lerpf(0.46, 0.24, dark), lerpf(0.56, 0.34, dark), exp_f))
	var veil_mid := Color(0.04, 0.055, 0.085, lerpf(lerpf(0.20, 0.10, dark), lerpf(0.46, 0.28, dark), exp_f))
	var veil_row2 := Color(0.04, 0.055, 0.085, lerpf(0.0, lerpf(0.28, 0.16, dark), exp_f))
	var veil_clear := Color(0.04, 0.055, 0.085, 0.0)
	var y_mid := lerpf(20.0, 28.0, exp_f)
	var y_row2 := lerpf(36.0, 56.0, exp_f)
	var y_end := lerpf(36.0, 74.0, exp_f)
	target.draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, y_mid), Vector2(0, y_mid)]),
		PackedColorArray([veil_top, veil_top, veil_mid, veil_mid]))
	target.draw_polygon(
		PackedVector2Array([Vector2(0, y_mid), Vector2(w, y_mid), Vector2(w, y_row2), Vector2(0, y_row2)]),
		PackedColorArray([veil_mid, veil_mid, veil_row2, veil_row2]))
	if y_end > y_row2 + 0.5:
		target.draw_polygon(
			PackedVector2Array([Vector2(0, y_row2), Vector2(w, y_row2), Vector2(w, y_end), Vector2(0, y_end)]),
			PackedColorArray([veil_row2, veil_row2, veil_clear, veil_clear]))

	# 1. Upper-Left Floating Sky Ink: Camp Lv | Weather & Clock [Festival Seal]
	var kb_focus := UI.is_keyboard_focus_visible()
	var camp_btn: Button = refs.camp_shortcut
	var camp_hov := camp_btn.is_hovered() or (camp_btn.has_focus() and kb_focus)
	var camp_act := active_page == "camp"
	_draw_sky_slip(target, _camp_plaque_rect, camp_hov, camp_btn.button_pressed, camp_act, Color(0.07, 0.065, 0.06), false)
	if camp_progress_fraction > 0.0 and _camp_plaque_rect.has_area() and not camp_act:
		var bar_x := _camp_plaque_rect.position.x + 6.0
		var bar_w := _camp_plaque_rect.size.x - 12.0
		var bar_y := _camp_plaque_rect.end.y - 1.5
		target.draw_rect(Rect2(bar_x, bar_y, bar_w, 1.5), Color(1.0, 0.96, 0.88, 0.16))
		var fill_w := _camp_progress_pixels(camp_progress_fraction, bar_w)
		target.draw_rect(Rect2(bar_x, bar_y, fill_w, 1.5), Color("8cc07c"))
	if camp_upgrade_ready and _camp_plaque_rect.has_area():
		var dot := Vector2(_camp_plaque_rect.end.x - 2.5, _camp_plaque_rect.position.y + 4.0)
		target.draw_circle(dot, 3.2, Color(0.92, 0.36, 0.25, 0.32))
		target.draw_circle(dot, 2.0, Color("e66248"))

	var alm_btn: Button = nav.almanac
	var alm_hov := alm_btn.is_hovered() or (alm_btn.has_focus() and kb_focus)
	var alm_act := active_page == "almanac"
	_draw_sky_slip(target, _almanac_plaque_rect, alm_hov, alm_btn.button_pressed, alm_act, Color(0.07, 0.065, 0.06), false)
	if _camp_plaque_rect.has_area() and _almanac_plaque_rect.has_area():
		var sep_x := (_camp_plaque_rect.end.x + _almanac_plaque_rect.position.x) * 0.5
		_draw_sky_hairline(target, sep_x)

	# 2. Upper-Center Pure Frameless Sky-Ink Navigation: 行囊 | 图鉴 | 远征
	var top_tabs: Array[Button] = []
	if nav.has("bag") and is_instance_valid(nav.bag):
		top_tabs.append(nav.bag)
	top_tabs.append(nav.codex)
	top_tabs.append(nav.expedition)
	var exp_idx := top_tabs.size() - 1
	var rail_left := roundf(w * 0.5 - TAB_WIDTH)
	var seg_w := (TAB_WIDTH * 2.0) / float(top_tabs.size())
	for i in range(top_tabs.size()):
		var button: Button = top_tabs[i]
		var selected := button.button_pressed
		var hovered := button.is_hovered() or (button.has_focus() and kb_focus)
		var x := roundf(rail_left + seg_w * float(i))
		var bw := roundf(rail_left + seg_w * float(i + 1)) - x
		var seg_rect := Rect2(x + 2.0, 4.0, bw - 4.0, 24.0)
		if selected or hovered:
			var bg := Color(0.07, 0.065, 0.06, 0.40 if selected else 0.34)
			target.draw_style_box(_make_sky_slip_box(bg, Color(1.0, 0.96, 0.88, 0.22), 4), seg_rect)
		if i == exp_idx:
			if expedition_failed:
				var pip := Vector2(seg_rect.end.x - 5.5, seg_rect.position.y + 5.0)
				target.draw_circle(pip, 3.6, Color(0.92, 0.42, 0.28, 0.34))
				target.draw_circle(pip, 2.0, Color("e5704a"))
		elif selected:
			target.draw_rect(Rect2(seg_rect.position.x + 8.0, seg_rect.end.y - 2.0, seg_rect.size.x - 16.0, 2.0), Color("e86d4c"))
		elif hovered:
			target.draw_rect(Rect2(seg_rect.position.x + 10.0, seg_rect.end.y - 1.5, seg_rect.size.x - 20.0, 1.5), Color(0.96, 0.84, 0.60, 0.62))
	# Consistent whisper 1x10px vertical hairlines dividing the 3 center navigation items
	for sep_i in range(1, top_tabs.size()):
		var sep_x := roundf(rail_left + seg_w * float(sep_i))
		_draw_sky_hairline(target, sep_x)

	# 3. Upper-Right Economy Zone: Gold · Wood (hover seamlessly unfurls 2nd sky row!) | [Compact] [Settings]
	# Zero cutting box or red dividing line between Row 1 and Row 2 so both rows read as one natural canopy extension!
	var div_c := Color(0.96, 0.92, 0.84, 0.26)
	for div_rect in resource_dividers:
		target.draw_rect(div_rect, div_c)

	# Hairline separating Gold/Wood from the 2-glyph system strip
	if _utility_strip_rect.has_area():
		if _resource_strip_rect.has_area():
			_draw_sky_hairline(target, (_resource_strip_rect.end.x + _utility_strip_rect.position.x) * 0.5)
		var sys_open := is_instance_valid(_system_popup) and _system_popup.visible
		if is_instance_valid(_system_menu_btn) and active_page == "settings" and not sys_open:
			var sr := Rect2(_system_menu_btn.position, _system_menu_btn.size)
			target.draw_rect(Rect2(sr.position.x + 4.0, sr.end.y - 2.0, sr.size.x - 8.0, 2.0), Color("e86d4c"))

func _draw_outer_rim() -> void:
	if not is_instance_valid(outer_rim_layer):
		return
	var w := size.x
	var h := size.y
	if w < 12.0 or h < 12.0:
		return
	# Diurnal-synchronized 1px outer separation rim & whisper hairline glow tying CampDock to the management shell above.
	var night := clampf(daylight.x, 0.0, 1.0)
	var twi := clampf(daylight.y, 0.0, 1.0)
	var is_dusk := smoothstep(-0.15, 0.15, daylight.z)
	var outer_rim := Color(0.14, 0.10, 0.06, 0.34).lerp(Color(0.08, 0.09, 0.13, 0.44), night * 0.65)
	outer_rim_layer.draw_rect(Rect2(2.0, 0.0, w - 4.0, 1.0), outer_rim)
	outer_rim_layer.draw_rect(Rect2(1.0, 1.0, 1.0, 1.0), outer_rim)
	outer_rim_layer.draw_rect(Rect2(w - 2.0, 1.0, 1.0, 1.0), outer_rim)
	outer_rim_layer.draw_rect(Rect2(0.0, 2.0, 1.0, h - 2.0), outer_rim)
	outer_rim_layer.draw_rect(Rect2(w - 1.0, 2.0, 1.0, h - 2.0), outer_rim)
	outer_rim_layer.draw_rect(Rect2(1.0, h - 1.0, w - 2.0, 1.0), Color(0.12, 0.08, 0.05, 0.28))
	# Inner top atmospheric catch-light (sunlit ivory in day, apricot/persimmon at dawn/dusk, moonlit silver-indigo at night).
	var top_glow := Color(1.0, 0.97, 0.89, 0.12)
	var twi_glow := Color(1.0, 0.86, 0.68, 0.22).lerp(Color(1.0, 0.72, 0.42, 0.24), is_dusk)
	top_glow = top_glow.lerp(twi_glow, twi * 0.85)
	top_glow = top_glow.lerp(Color(0.72, 0.82, 0.98, 0.18), night * 0.82)
	outer_rim_layer.draw_rect(Rect2(3.0, 1.0, maxf(0.0, w - 6.0), 1.0), top_glow)
	# Subtle warm lower lantern bounce at dusk/night along the bottom road verge.
	var bot_warm := maxf(night * 0.14, twi * 0.09)
	if bot_warm > 0.01:
		outer_rim_layer.draw_rect(Rect2(3.0, h - 2.0, maxf(0.0, w - 6.0), 1.0), Color(1.0, 0.80, 0.44, bot_warm))

var headquarters_level := 0
var headquarters_bounds := Rect2()
var headquarters_pack := {}
var facility_packs := {}


func _apply_procedural_art(node_path: String, pack: Dictionary) -> void:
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
	$CampShortcut.accessibility_name = GameText.camp_ui("camp_dock.set_headquarters_level.campshortcut_accessibility_name") % level
	_arrange_top_left()

	# 1. 居所 (Roster): Inn + Barracks + StoneWell
	var inn_pack := ProceduralFacilities.roster_inn_pack(level)
	_apply_procedural_art("Roster/Inn", inn_pack)
	_apply_procedural_art("Roster/Barracks", ProceduralFacilities.roster_barracks_pack(level))
	_apply_procedural_art("Roster/StoneWell", ProceduralFacilities.roster_well_pack(level))

	# 2. 装备 (Forge): Smithy + Supply Cart + BarrelPile (clean open silhouette without dark ore shed)
	var forge_pack := ProceduralFacilities.forge_smithy_pack(level)
	_apply_procedural_art("Forge/Forge", forge_pack)
	_apply_procedural_art("Forge/Cart", ProceduralFacilities.forge_cart_pack(level))
	_apply_procedural_art("Forge/BarrelPile", ProceduralFacilities.forge_barrels_pack(level))

	# 3. 本阵 (Camp): Main Headquarters + ParasolBench
	var building: TextureRect = $Camp/ThatchHouse
	headquarters_pack = ProceduralBuildings.headquarters_pack(level)
	_apply_procedural_art("Camp/ThatchHouse", headquarters_pack)
	if building.material is ShaderMaterial:
		building.material.set_shader_parameter("roof_tile", level - 1)
	headquarters_bounds = Rect2(building.texture.get_image().get_used_rect())
	_apply_procedural_art("Camp/ParasolBench", ProceduralFacilities.camp_bench_pack(level))
	$Camp/TeaHouse.hide()

	# 4. 功绩阁 (Achievements): GoldenPavilion + VotiveBoard
	var pav_pack := ProceduralFacilities.achievements_pavilion_pack(level)
	_apply_procedural_art("Achievements/GoldenPavilion", pav_pack)
	_apply_procedural_art("Achievements/VotiveBoard", ProceduralFacilities.achievements_board_pack(level))

	# 5. 道场 (Pvp): PalisadeGate + Watchtower + Weapons + BarrelStack
	var gate_pack := ProceduralFacilities.pvp_gate_pack(level)
	_apply_procedural_art("Pvp/PalisadeGate", gate_pack)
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
	# Keep local adjustments relative to the calculated anchor across refreshes and resizes.
	var adjustment := art.position - Vector2(art.get_meta("camp_layout_origin", art.position))
	art.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	art.size = (canvas_sz * fit).round()
	var origin := (Vector2(anchor_x, ground_y) - Vector2(canvas_sz.x * 0.5, gy) * fit).round()
	art.set_meta("camp_layout_origin", origin)
	art.position = origin + adjustment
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
	var fx_origin := building_fx.position if is_instance_valid(building_fx) else Vector2.ZERO
	var fx_layouts := {}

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
		var r_local := Rect2(inn_rect.position + roster.position - fx_origin, inn_rect.size)
		fx_layouts["roster"] = {
			"rect": r_local,
			"ground_y": ground + roster.position.y - fx_origin.y,
			"eave_y": r_local.position.y + r_local.size.y * 0.56,
		}

	# 2. 装备 (Forge — stepped slightly forward for natural street depth; smithy + barrel + supply cart)
	var forge: Button = $Forge
	if forge.size.x > 0.0 and forge.size.y > 24.0:
		var w := forge.size.x
		var cx := w * 0.5
		var ground := forge.size.y - 19.0
		var smith_rect := _place_procedural_art("Forge/Forge", cx - 6.0, ground, Vector2(minf(118.0, w * 0.64), minf(97.0, ground - 4.0)))
		var barrel_rect := _place_procedural_art("Forge/BarrelPile", smith_rect.position.x - 10.0, ground + 1.0, Vector2(22.0, 19.0))
		$Forge/BarrelPile.visible = barrel_rect.size.x > 0.0 and barrel_rect.position.x >= 4.0
		var cart_rect := _place_procedural_art("Forge/Cart", smith_rect.end.x + 15.0, ground + 1.0, Vector2(36.0, 24.0))
		if has_node("Forge/Cart"):
			$Forge/Cart.visible = cart_rect.size.x > 0.0 and cart_rect.end.x <= w - 4.0
		var to_v := forge.position - v_origin
		var depot_pt := (Vector2(cart_rect.get_center().x, ground) if (has_node("Forge/Cart") and $Forge/Cart.visible) else Vector2(smith_rect.end.x + 12.0, ground)) + to_v
		v_anchors["forge"] = {
			"door": Vector2(smith_rect.get_center().x, ground) + to_v,
			"anvil": Vector2(smith_rect.position.x + smith_rect.size.x * 0.58, ground) + to_v,
			"depot": depot_pt,
			"chimney": Vector2(smith_rect.position.x + smith_rect.size.x * 0.20, smith_rect.position.y + 3.0) + to_v,
			"ground_y": ground + to_v.y,
		}
		var f_local := Rect2(smith_rect.position + forge.position - fx_origin, smith_rect.size)
		fx_layouts["forge"] = {"rect": f_local, "ground_y": ground + forge.position.y - fx_origin.y, "eave_y": f_local.position.y + f_local.size.y * 0.48}
		if is_instance_valid(building_fx) and building_fx.has_method("set_forge_anchor"):
			building_fx.set_forge_anchor(Vector2(smith_rect.position.x + smith_rect.size.x * 0.44, ground - 8.0) + forge.position - fx_origin)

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
		var c_anchor := {"door": Vector2(hq_rect.get_center().x, ground) + to_v, "chimney": smoke_v, "ground_y": ground + to_v.y}
		if $Camp/ParasolBench.visible:
			c_anchor["bench"] = Vector2(bench_rect.get_center().x, ground) + to_v
		v_anchors["camp"] = c_anchor
		var c_local := Rect2(hq_rect.position + camp.position - fx_origin, hq_rect.size)
		fx_layouts["camp"] = {"rect": c_local, "ground_y": ground + camp.position.y - fx_origin.y, "eave_y": c_local.position.y + c_local.size.y * 0.58}
		if is_instance_valid(building_fx):
			building_fx.set_hq_layout(headquarters_pack, Rect2(hq_node.position + camp.position - fx_origin, hq_node.size))
			_sync_teru_bozu_hit()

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
		var a_anchor := {"door": Vector2(pav_rect.position.x + pav_rect.size.x * 0.60, ground) + to_v, "ground_y": ground + to_v.y}
		if $Achievements/VotiveBoard.visible:
			a_anchor["board"] = Vector2(board_rect.get_center().x, ground) + to_v
		v_anchors["achievements"] = a_anchor
		var a_local := Rect2(pav_rect.position + ach.position - fx_origin, pav_rect.size)
		fx_layouts["achievements"] = {"rect": a_local, "ground_y": ground + ach.position.y - fx_origin.y, "eave_y": a_local.position.y + a_local.size.y * 0.55}

	# 5. 道场 (Pvp — stepped slightly forward opposite Forge for balanced settlement depth)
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
		var p_local := Rect2(gate_rect.position + pvp.position - fx_origin, gate_rect.size)
		fx_layouts["pvp"] = {"rect": p_local, "ground_y": ground + pvp.position.y - fx_origin.y, "eave_y": p_local.position.y + p_local.size.y * 0.54}

	if is_instance_valid(building_fx) and building_fx.has_method("set_facility_layouts") and not fx_layouts.is_empty():
		building_fx.set_facility_layouts(fx_layouts)
		_sync_teru_bozu_hit()
	if is_instance_valid(villagers) and not v_anchors.is_empty():
		villagers.configure(maxi(1, headquarters_level), v_anchors)
		_sync_villagers_env()
