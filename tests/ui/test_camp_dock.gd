extends RefCounted
const CalendarForTest = preload("res://scripts/views/camp_calendar.gd")
const Dock = preload("res://scenes/camp/camp_dock.tscn")

func run(tree: SceneTree, check: Callable) -> void:
	var dock := Dock.instantiate()
	tree.root.add_child(dock)
	dock.size = Vector2(1280, 160)
	dock.arrange()
	var day: Vector3 = dock.daylight_at(0.0)
	var dusk: Vector3 = dock.daylight_at(300.0)
	var night: Vector3 = dock.daylight_at(600.0)
	var dawn: Vector3 = dock.daylight_at(900.0)
	check.call(day.is_equal_approx(Vector3.ZERO) and night.is_equal_approx(Vector3(1, 0, 0)) and dock.daylight_at(1200.0).is_equal_approx(day), "camp reaches midnight at ten minutes and returns to daytime at twenty")
	check.call(is_equal_approx(dusk.x, dawn.x) and dusk.y > 0.9 and dawn.y > 0.9 and dusk.z > 0.99 and dawn.z < -0.99, "twilight changes the direction of light between dusk and dawn")
	var now := Time.get_unix_time_from_system()
	check.call(not dock.get_node("DaylightTimer").is_stopped() and dock.daylight.distance_to(dock.daylight_at(now)) < 0.02, "newly opened camp starts in the current wall-clock phase")
	check.call(dock.daylight_at(now + 600.0 + 7 * dock.DAY_CYCLE_SECONDS).is_equal_approx(dock.daylight_at(now + 600.0)), "offline time advances the camp through complete cycles")
	var calendar = dock.calendar
	var first: int = calendar.date_number(calendar.parse_date("2028-02-29"))
	check.call(calendar.conditions(first).season == 3 and calendar.conditions(first + 1).season == 0 and calendar.conditions(first + 1).date == "2028-03-01", "camp leap day advances into spring")
	check.call(calendar.cycle_day(599.9) == 0 and calendar.cycle_day(600) == 1 and calendar.cycle_day(600 + 1200 * 21) == 22, "camp dates advance at midnight including complete offline days")
	check.call(calendar.conditions(first) == CalendarForTest.new().conditions(first), "daily weather is reproducible after restarting")
	var forecasts := CalendarForTest.WEATHERS
	var total := Vector4i.ZERO
	for forecast in forecasts:
		total += forecast.odds
	check.call(total == Vector4i(100, 100, 100, 100), "daily weather weights cover exactly one hundred percent of each season")
	var seen := {}
	for day_offset in range(365 * 12):
		seen[calendar.conditions(first + day_offset).weather] = true
	check.call(seen.size() == forecasts.size(), "every weather type can be reached through the automatic calendar")
	var reference_wind: float = calendar.wind_at(first, 130.0)
	calendar.weather_override = 6
	check.call(calendar.wind_at(first, 130.0) == reference_wind and CalendarForTest.new().wind_at(first, 130.0) == reference_wind, "wind cycles independently of the forecast and is reproducible after reopening")
	calendar.weather_override = -1
	_test_falling_leaves(dock, check)
	_test_weather_transition(check)
	_test_snow_transition(check)
	_test_temperature(check)
	var electrical_state: Vector3 = dock.weather.storm
	dock.weather.storm = Vector3(0.39, 0.0, 1.0)
	dock.set_thunder_enabled(true)
	var thunder = dock.get_node("Thunder")
	check.call(thunder.is_processing() and thunder.strength == 1.0, "storm electricity starts the shared flash and thunder clock")
	dock.set_thunder_enabled(false)
	check.call(not thunder.is_processing() and not thunder.playing and dock.weather.storm.z == 1.0, "disabling thunder cancels flash and rumble without changing the forecast")
	dock.weather.storm = electrical_state
	dock.set_thunder_enabled(true)
	var initial_conditions: Dictionary = dock.conditions.duplicate()
	dock._sync_daylight(now + 12 * calendar.CYCLE)
	check.call(dock.conditions.day == initial_conditions.day + 12, "the running camp calendar catches up twelve offline days in one update")
	dock._sync_daylight(now)
	dock.preview_clock(0)
	dock._sync_daylight(now + calendar.CYCLE)
	check.call(dock.conditions == initial_conditions and dock.daylight.x > 0.99, "holding the time slider preserves the selected date even across midnight")
	dock.resume_clock()
	check.call(dock.conditions == initial_conditions, "setting midnight edits the time without skipping a calendar date")
	var inn: ShaderMaterial = dock.get_node("Roster/Inn").material
	var atlas: Image = inn.get_shader_parameter("window_atlas").get_image()
	var inn_tile: int = inn.get_shader_parameter("window_tile")
	var roofs: Image = inn.get_shader_parameter("roof_atlas").get_image()
	var tile: int = inn.get_shader_parameter("roof_tile")
	var origin := Vector2i(tile % 8 * 320, tile / 8 * 240)
	var upper_roof := roofs.get_pixelv(origin + Vector2i(160, 30))
	var below_eave := roofs.get_pixelv(origin + Vector2i(160, 60))
	check.call(upper_roof.r > 0.9 and upper_roof.g < 0.5 and below_eave.r < 0.01 and below_eave.g > 0.5, "inn roof snow stays above the windows and runoff starts below the eave")
	check.call(dock.get_node("Pvp/PalisadeGate").material.get_shader_parameter("roof_tile") == 48 and dock.get_node("Forge/Cart").material.get_shader_parameter("roof_tile") == -1, "weather masks distinguish roofs from uncovered props")
	var all_lanterns_lit := true
	for uv in [Vector2(0.20, 0.30), Vector2(0.78, 0.30), Vector2(0.13, 0.69), Vector2(0.85, 0.69)]:
		all_lanterns_lit = all_lanterns_lit and _mask_at(atlas, inn_tile, uv).r > 0.8
	check.call(all_lanterns_lit, "the inn light mask covers all four hanging lanterns")
	var near_wall := _mask_at(atlas, inn_tile, Vector2(0.20, 0.36))
	var farther_wall := _mask_at(atlas, inn_tile, Vector2(0.20, 0.42))
	check.call(near_wall.r < 0.01 and near_wall.g > farther_wall.g and farther_wall.g > 0.06, "lantern spill fades across the wall while the wall remains outside the emitting pane")
	dock.set_headquarters_level(39)
	check.call(dock.get_node("Camp/ThatchHouse").material.get_shader_parameter("roof_tile") == 38, "upgrading the headquarters switches its weather surfaces with its artwork")
	var tower_tile: int = dock.get_node("Camp/ThatchHouse").material.get_shader_parameter("window_tile")
	check.call(_mask_at(atlas, tower_tile, Vector2(0.5, 0.45)).r > 0.8 and _mask_at(atlas, tower_tile, Vector2(0.5, 0.80)).r > 0.8 and _mask_at(atlas, tower_tile, Vector2(0.3, 0.3)).r < 0.01, "the upgraded headquarters lights upper and lower windows and keeps exterior pixels clear")
	# Facility lighting changes material state, never building geometry or input.
	var facility: Button = dock.nav.roster
	var art: TextureRect = facility.art_nodes()[0]
	var authored_position := art.position
	var authored_size := art.size
	facility.set_motion_enabled(false)
	facility.grab_focus()
	check.call(facility.hover_amount == 1.0 and art.material.get_shader_parameter("hover_amount") == 1.0, "keyboard focus highlights the whole building even with reduced motion")
	facility.button_down.emit()
	check.call(facility.press_amount == 0.0, "reduced motion suppresses building press animation")
	facility.release_focus()
	facility.set_motion_enabled(true)
	facility.grab_focus()
	await tree.create_timer(0.2).timeout
	check.call(facility.hover_amount > 0.99 and art.position == authored_position and art.size == authored_size, "facility hover settles without shifting art or its hit area")
	facility.button_down.emit()
	check.call(facility.press_amount == 1.0 and dock.nav.camp.press_amount == 0.0, "press feedback lights only the targeted facility")
	facility.set_motion_enabled(false)
	check.call(facility.press_amount == 0.0, "reducing motion immediately cancels an in-flight building flash")
	facility.release_focus()
	dock.set_motion_enabled(false)
	check.call(dock.get_node("Atmosphere").material.get_shader_parameter("motion_enabled") == 0.0 and dock.scenery.get_node("Sky").material.get_shader_parameter("motion_enabled") == 0.0, "reduced motion freezes clouds, foliage and drifting particles")
	check.call(dock.foreground_scenery.visible and dock.get_node("Atmosphere").mouse_filter == Control.MOUSE_FILTER_IGNORE, "foreground details remain visible while the atmosphere passes input through")
	dock.set_motion_enabled(true)
	facility.set_motion_enabled(true)
	for width in [800, 1280, 1920]:
		dock.size.x = width
		dock.arrange()
		var inn_art: TextureRect = dock.get_node("Roster/Inn")
		var path_lights: PackedVector4Array = dock.scenery.get_node("Path").material.get_shader_parameter("ground_lights")
		var inn_light := path_lights[dock.ground_light_sources.find(inn_art)]
		check.call(is_equal_approx(inn_light.x, inn_art.get_global_rect().get_center().x) and path_lights == dock.get_node("Roster/Barracks").material.get_shader_parameter("ground_lights"), "ground and nearby buildings receive the same light at the inn's resized position")
		for entry in dock.RESOURCES:
			var label: Label = dock.refs[entry.key]
			var icon: TextureRect = dock.refs[entry.key + "_icon"]
			if not label.visible:continue
			check.call(label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER and is_equal_approx(label.position.y + label.size.y / 2, icon.position.y + icon.size.y / 2), "resource value and icon share their vertical centre: " + entry.key)
	var motion := preload("res://scripts/views/ui_motion.gd").new()
	dock.add_child(motion)
	motion.configure(dock, func(): return false)
	for tab in [dock.refs.home, dock.nav.expedition]:
		tab.grab_focus()
		motion._hover(tab)
		motion._press(tab)
		check.call(not tab.has_meta("ui_motion_effect"), "shaped navigation uses its own polygon highlight without rectangular feedback")
		check.call(tab.get_meta("ui_icon_player").playing, "shaped navigation still animates its icon")
		tab.release_focus()
	dock.queue_free()
	await tree.process_frame

func _test_weather_transition(check: Callable) -> void:
	var blend := preload("res://scripts/views/camp_weather_transition.gd").new()
	blend.settle(0)
	blend.change_to(6, 100.0)
	blend.sample(104.0)
	check.call(blend.sky.x > 0.3 and blend.sky.y == 0 and blend.wetness == 0, "a dry camp clouds over before the first rain")
	blend.sample(108.0)
	var drizzle := blend.sky.y
	blend.change_to(6, 110.0)
	blend.sample(115.0)
	check.call(drizzle > 0 and drizzle < 1 and blend.sky.y > drizzle and blend.sky.y < 2.65 and blend.wetness > 0, "rain builds from drizzle and starts filling puddles without resetting the same forecast")
	var before := blend.sky
	var wet_before := blend.wetness
	blend.change_to(8, 115.0)
	blend.sample(115.0)
	check.call(blend.sky.is_equal_approx(before) and is_equal_approx(blend.wetness, wet_before), "an interrupted shower starts turning to hail from the visible conditions")
	blend.sample(120.0)
	check.call(blend.storm.y > 0 and blend.storm.y < 1 and blend.sky.y < before.y, "hail fades in while rain fades out")
	blend.settle(6)
	blend.change_to(0, 200.0)
	blend.sample(210.0)
	check.call(blend.sky.y == 0 and blend.sky.x > 0 and blend.wetness > 0.95, "rain stops while clouds and standing water still remain")
	var saved := blend.snapshot(100)
	blend.sample(235.0)
	var reopened := preload("res://scripts/views/camp_weather_transition.gd").new()
	check.call(reopened.restore(saved, 100, 0, 235.0) and is_equal_approx(reopened.wetness, blend.wetness) and reopened.wetness > 0 and reopened.wetness < 0.5, "reopening during drying preserves the elapsed wall-clock time")
	blend.sample(260.0)
	check.call(not blend.active and blend.wetness == 0 and blend.sky == Vector3.ZERO, "the path eventually dries completely")

func _test_snow_transition(check: Callable) -> void:
	var mixed := preload("res://scripts/views/camp_weather_transition.gd").new()
	mixed.settle(0)
	var amounts := Vector2(1.1, 1.6)
	mixed.change_to(0, 100.0, amounts)
	mixed.sample(124.0)
	check.call(mixed.rates == amounts and mixed.wetness > 0 and mixed.snow_depth.y > 0, "rain and snow accumulate water and snow simultaneously even on a clear forecast")
	var restored := preload("res://scripts/views/camp_weather_transition.gd").new()
	check.call(restored.restore(mixed.snapshot(1), 1, 0, 124.0, amounts) and restored.rates == amounts and restored.snow_depth == mixed.snow_depth, "mixed precipitation resumes with both rates and surface accumulation intact")
	var blend := preload("res://scripts/views/camp_weather_transition.gd").new()
	blend.settle(0)
	blend.change_to(11, 100.0)
	blend.sample(108.0)
	check.call(blend.sky.y < 0.0 and blend.sky.y > -1.0 and blend.snow_depth == Vector2.ZERO, "the first flakes precede accumulation on both surfaces")
	blend.sample(122.0)
	var dusting := blend.snow_depth
	check.call(dusting.x > dusting.y and dusting.y > 0.0 and dusting.x < 0.5, "roofs collect snow sooner than the path")
	blend.sample(160.0)
	var packed := blend.snow_depth
	check.call(packed.is_equal_approx(Vector2.ONE) and packed.y > dusting.y, "heavy snowfall builds a deep layer after airborne snow reaches full strength")
	blend.change_to(0, 200.0)
	blend.sample(210.0)
	check.call(blend.sky.y == 0.0 and blend.snow_depth == packed, "snow remains on both surfaces when the last flakes stop")
	check.call(blend.roof_drip == 0.0 and blend.wetness == 0.0, "freshly settled snow has no runoff before thaw")
	blend.sample(240.0)
	check.call(blend.roof_drip > 0.9 and blend.wetness > 0.1 and blend.sky.y == 0.0, "melting snow feeds eave drops and standing water in dry weather")
	var saved := blend.snapshot(17)
	blend.sample(275.0)
	var reopened := preload("res://scripts/views/camp_weather_transition.gd").new()
	check.call(reopened.restore(saved, 17, 0, 275.0) and reopened.snow_depth == blend.snow_depth and blend.snow_depth.x == 0.0 and blend.snow_depth.y > 0.0, "offline melting clears roofs before the remaining ground snow")
	check.call(reopened.roof_drip == 0.0 and reopened.wetness == blend.wetness, "the eaves stop dripping while meltwater remains on the ground after reopening")
	var remnant := blend.snow_depth
	blend.change_to(4, 275.0)
	blend.sample(275.0)
	check.call(blend.snow_depth == remnant, "a second snowfall keeps the remaining ground snow")
	blend.sample(345.0)
	check.call(blend.snow_depth.y > remnant.y and blend.snow_depth.y < packed.y, "steady light snow produces a thinner cover than heavy snow")
	reopened.sample(305.0)
	var puddle := reopened.wetness
	check.call(reopened.snow_depth == Vector2.ZERO and puddle > 0.5 and reopened.active, "exposed puddles outlast the last ground snow")
	reopened.sample(335.0)
	check.call(reopened.wetness > 0.0 and reopened.wetness < puddle, "meltwater puddles gradually shrink after the thaw")
	reopened.sample(365.0)
	check.call(reopened.wetness == 0.0 and not reopened.active, "the ground dries completely after melting")
	var interrupted := preload("res://scripts/views/camp_weather_transition.gd").new()
	interrupted.restore(saved, 17, 0, 240.0)
	var flow := interrupted.roof_drip
	var water := interrupted.wetness
	interrupted.change_to(6, 240.0)
	var rain_save := interrupted.snapshot(17)
	reopened.restore(rain_save, 17, 6, 240.0)
	check.call(is_equal_approx(reopened.roof_drip, flow) and is_equal_approx(reopened.wetness, water), "switching to rain and reopening mid-thaw preserves the visible runoff")
	# Legacy saves stored the surfaces at the start of the transition.
	saved.erase("surface_tick")
	saved.erase("ice")
	saved.erase("crust")
	saved.erase("drip")
	saved.erase("snow")
	saved.wet = 0.0
	check.call(reopened.restore(saved, 17, 0, 275.0) and reopened.snow_depth == remnant, "old in-progress preferences reconstruct snow from their starting precipitation")

func _test_temperature(check: Callable) -> void:
	var winter_night := CalendarForTest.temperature_at(3, 240)
	var winter_day := CalendarForTest.temperature_at(3, 960)
	check.call(winter_night < 0 and winter_day > 0 and CalendarForTest.temperature_at(1, 240) > winter_day, "the winter day crosses freezing and even summer nights are warmer")
	var weather := preload("res://scripts/views/camp_weather_transition.gd").new()
	weather.season = 3
	weather.held_minute = 240
	weather.settle(11, Vector2(1.5, 2.6))
	weather.change_to(0, 100)
	weather.sample(400)
	check.call(weather.snow_depth == Vector2.ONE and weather.crust == 1.0 and weather.ice > 0.6 and weather.wetness == 0 and weather.roof_drip == 0, "snow holds and develops a crust in frost, puddles freeze and the eaves stay dry")
	var frozen := weather.snapshot(20)
	weather.held_minute = 960
	weather.sample(435)
	var cool_snow := weather.snow_depth
	check.call(weather.ice < frozen.ice and weather.wetness > 0 and weather.roof_drip > 0, "a winter afternoon thaws ice into puddles and restarts eave runoff in the same forecast")
	var warm := preload("res://scripts/views/camp_weather_transition.gd").new()
	warm.season = 1
	warm.held_minute = 960
	warm.restore(frozen, 20, 0, 435)
	check.call(warm.snow_depth.y < cool_snow.y and warm.ice == 0, "equal time in summer warmth melts more snow and ice")
	warm.sample(475)
	var reopened := preload("res://scripts/views/camp_weather_transition.gd").new()
	reopened.season = warm.season
	reopened.held_minute = warm.held_minute
	reopened.restore(frozen, 20, 0, 475)
	check.call(warm.snow_depth == reopened.snow_depth and warm.wetness == reopened.wetness and warm.ice == reopened.ice, "offline and incremental thermal updates agree")
	warm.change_to(11, 500)
	warm.sample(570)
	check.call(warm.snow_depth == Vector2.ZERO and warm.wetness > 0 and warm.roof_drip > 0, "snow falling onto hot surfaces turns directly into runoff")
	warm.change_to(0, 580)
	warm.sample(800)
	warm.season = 3
	warm.held_minute = 240
	warm.sample(1000)
	check.call(warm.ice == 0 and warm.wetness == 0 and warm.crust == 0, "a cold dry camp cannot produce ice without water or snow")

func _test_falling_leaves(dock: Control, check: Callable) -> void:
	var emitter = dock.get_node("Scenery/FallingLeaves")
	emitter.random.seed = 713
	var calendar = dock.calendar
	calendar.season_override = 2
	calendar.overrides = {"wind": 0, "direction": 1}
	dock.refresh_environment()
	for frame in 180:
		emitter._process(1.0 / 60.0)
	var calm_count: int = emitter.leaves.size()
	calendar.overrides.wind = 100
	dock.refresh_environment()
	for frame in 180:
		emitter._process(1.0 / 60.0)
	check.call(calm_count <= 2 and emitter.leaves.size() > 20, "autumn gusts release more leaves than still air")
	emitter._release_leaf()
	var leaf = emitter.leaves.back()
	var before: float = leaf.offset.x
	for frame in 20:
		emitter._process(1.0 / 60.0)
	check.call(leaf.offset.x > before, "a rightward wind carries a falling leaf to the right")
	calendar.overrides.direction = 0
	dock.refresh_environment()
	for frame in 70:
		emitter._process(1.0 / 60.0)
	check.call(leaf.velocity.x < 0, "reversing the wind redirects leaves already in flight")
	dock.set_motion_enabled(false)
	check.call(not emitter.visible and not emitter.is_processing(), "reduced motion stops airborne leaves")
	dock.set_motion_enabled(true)
	_test_leaf_piles(emitter, check)
	calendar.season_override = 3
	dock.refresh_environment()
	emitter.set_conditions(3, 0.0)
	emitter._process(3.0)
	check.call(emitter.leaves.is_empty() and emitter.piles.count(0) < emitter.CELLS, "winter trees stop shedding leaves while autumn piles remain on the ground")
	_test_leaf_pile_weather(dock, emitter, check)
	calendar.season_override = -1
	calendar.overrides.clear()
	dock.refresh_environment()

func _test_leaf_piles(emitter: Node2D, check: Callable) -> void:
	emitter.restore({}, 100, false)
	emitter.set_surface(0.0, 0.0)
	emitter.set_conditions(2, 0.0)
	var width: float = emitter.get_parent().size.x
	for frame in 900:
		emitter._process(1.0 / 60.0)
	var stock := 0
	for count in emitter.piles:
		stock += count
	check.call(stock >= 3, "leaves settle and accumulate in calm air")
	emitter.leaves.clear()
	var settled: PackedByteArray = emitter.piles.duplicate()
	for frame in 360:
		emitter._advance_leaves(1.0 / 60.0, width)
	check.call(emitter.piles == settled, "settled leaves stay on the ground past their former fade time")
	var checkpoint: Dictionary = emitter.snapshot(100)
	emitter.restore(checkpoint, 101, false)
	check.call(emitter.piles == settled, "ground piles survive an in-season camp reload")
	for direction in [-1, 1]:
		emitter.piles.fill(0)
		var origin := 60
		emitter._deposit(origin, 2)
		emitter.set_conditions(2, direction)
		emitter._lift_leaf()
		var leaf = emitter.leaves[0]
		var start := float(leaf.offset.y)
		emitter._advance_leaves(0.05, width)
		check.call(emitter.piles[origin] == 0 and leaf.offset.y < start, "wind lifts an existing surface leaf out of the pile")
		for frame in 180:
			emitter._advance_leaves(1.0 / 60.0, width)
		var destination: int = emitter.piles.find(1)
		check.call(emitter.leaves.is_empty() and emitter.piles.count(1) == 1 and (destination - origin) * int(direction) > 0, "a lifted leaf lands in a new pile downwind")
	emitter.restore(checkpoint, 101, false)
	emitter.set_motion_enabled(false)
	check.call(emitter.ground.is_visible_in_tree() and emitter.piles == settled, "reduced motion leaves settled piles in place")
	emitter.set_motion_enabled(true)

func _test_leaf_pile_weather(dock: Control, emitter: Node2D, check: Callable) -> void:
	var previous = dock.weather
	var weather := preload("res://scripts/views/camp_weather_transition.gd").new()
	dock.weather = weather
	weather.held_temperature = 8.0
	weather.settle(0, Vector2.ZERO, 100.0)
	weather.change_to(6, 100.0)
	dock._update_weather(145.0)
	var wet_rate: float = emitter.lift_rate(1.0)
	weather.change_to(0, 145.0)
	dock._update_weather(156.0)
	check.call(wet_rate < 2.0 and emitter.lift_rate(0.65) == 0.0 and weather.rates.x == 0.0, "rain-soaked piles resist wind even after rain stops")
	dock._update_weather(176.0)
	var drying_rate: float = emitter.lift_rate(1.0)
	dock._update_weather(230.0)
	check.call(wet_rate < drying_rate and drying_rate < emitter.lift_rate(1.0) and is_equal_approx(emitter.lift_rate(1.0), 9.0), "wind pickup gradually returns as the ground dries")
	var original: PackedByteArray = emitter.piles.duplicate()
	emitter.set_conditions(3, 1.0)
	weather.held_temperature = -8.0
	weather.change_to(11, 230.0)
	dock._update_weather(259.0)
	var thin_snow: float = emitter.surface.y
	dock._update_weather(300.0)
	for attempt in 90:
		emitter._lift_leaf()
	check.call(thin_snow > 0 and thin_snow < emitter.surface.y and emitter.leaves.is_empty() and emitter.piles == original, "growing ground snow buries piles and prevents even strong wind from excavating them")
	var saved: Dictionary = emitter.snapshot(100)
	saved.erase("pigments")
	saved.season = 2
	emitter.restore(saved, 120, false)
	emitter.set_conditions(0, 1.0)
	weather.change_to(0, 300.0)
	weather.held_temperature = 16.0
	dock._update_weather(332.0)
	var melting: Vector2 = emitter.surface
	dock._update_weather(390.0)
	check.call(melting.y > emitter.surface.y and melting.y < 1 and melting.x > 0 and emitter.piles == original, "snowmelt gradually uncovers the same piles and leaves them damp")
	emitter._lift_leaf()
	check.call(emitter.leaves.size() == 1 and emitter.leaves[0].pigment == 2, "a thawed autumn leaf retains its colour in spring, including in an older save")
	dock.weather = previous

func _mask_at(atlas: Image, tile: int, uv: Vector2) -> Color:
	var extent := Vector2i(256, 224)
	var origin := Vector2i(tile % 8, tile / 8) * extent
	return atlas.get_pixelv(origin + Vector2i(uv * Vector2(extent)))
