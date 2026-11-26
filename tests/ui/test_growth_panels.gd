extends RefCounted
## 养成面板的挂载点。
##
## 这两块是组员的新 UI 里没有的（他们删了工坊页、也没有天赋概念），
## 是我们这边"嫁接"上去的：天赋块插在旅团档案的属性行之后，材料栏挂在营地页顶部。
## 它们的挂载逻辑按"元数据/属性值"定位而不是按节点名，所以每次同步 main 之后
## 都可能悄悄挂空 —— 一旦挂空，玩家看到的就是"养成不见了"，而逻辑测试全绿。
## 所以这里按真实场景把它们钉住。

const Game = preload("res://scenes/ui/game_view.tscn")


func run(tree: SceneTree, check: Callable) -> void:
	var game := Game.instantiate()
	tree.root.add_child(game)
	await tree.process_frame

	var block: Node = game.talent_block
	check.call(block != null, "growth: the talent block is mounted at all")
	if block != null:
		check.call(game.pages.roster.is_ancestor_of(block),
			"growth: the talent block lives inside the roster page")
		var interval: Node = game.refs.stat_values.interval
		var rows: Node = game.refs.roster_browser.journal_view.content.get_node("Attributes")
		check.call(block.get_parent() == rows.get_parent(),
			"growth: the talent block shares the archive column with the attribute rows")
		check.call(block.get_index() == rows.get_index() + 1,
			"growth: the talent block follows the attribute rows and precedes the skill block")

	var strip: Node = game.forge_materials
	check.call(strip != null, "growth: the material strip is mounted at all")
	if strip != null:
		check.call(game.pages.camp.is_ancestor_of(strip),
			"growth: the material strip lives inside the camp page")

	# 装备只在居所的成员档案中管理，兵装建筑暂时没有独立页面。
	# 成就则在主分支合进来之后变成了独立的第六页（功绩阁），所以这里对总数只要求
	# "没有 forge、但有 achievements"，不再钉死 5 这个数字——页面增减是主分支的常态。
	check.call(not game.pages.has("forge") and game.pages.has("achievements"),
		"growth: the forge page is gone and equipment lives in the roster")
	var model = preload("res://scripts/models/game_model.gd").new()
	game.render(model.snapshot())
	game._navigate("roster")
	var hall = game.pages.roster.hall_stage
	check.call(hall != null and not game.refs.roster_browser.is_drawer_open(),
		"residence opens in panoramic Scheme A hall mode with right drawer closed until a hero is clicked")
	check.call(hall.floor_count() >= 3 and hall.floor_info(0).is_owned_floor and not hall.floor_info(1).is_owned_floor and hall.floor_info(1).entries.size() == 10,
		"residence floors prioritize recruited heroes on Floor 1 and place remaining heroes on upper floors at 10 per floor")
	hall.go_to_floor(1, false)
	check.call(hall.current_floor == 1, "residence supports climbing upstairs to browse upper-floor heroes")
	hall.go_to_floor(0, false)
	game._select_hero("knight")
	check.call(game.active_page == "roster" and game.refs.roster_browser.is_drawer_open() and game.refs.gear_panel.visible,
		"residence owns member management and opens the right attribute/upgrade drawer when a hero is selected")
	var lvl_before: int = model.member_by_id("knight").level
	model.state.gold = 99999
	model.upgrade("knight")
	game.render(model.snapshot())
	check.call(model.member_by_id("knight").level == lvl_before + 1 and hall.has_active_celebration(),
		"residence triggers dedicated on-character level-up celebration VFX when upgrading a hero")
	check.call(game.nav.forge.disabled and game.nav.forge.focus_mode == Control.FOCUS_NONE and game.nav.forge.visible and not game.nav.forge.get_node("Plaque").visible,
		"reserved smith building remains visible as living scenery without a dead plaque or focus")
	var selected: String=game.selected_hero
	var filter_index: int=game.roster_filter
	game._navigate("camp")
	game._navigate("forge")
	check.call(game.active_page == "camp" and game.selected_hero == selected and game.roster_filter == filter_index,
		"old equipment navigation cannot reopen residence or change its selection")
	game._return_to_camp()
	game.nav.forge.pressed.emit()
	check.call(not game.management_window.visible,
		"reserved smith entrance has no navigation callback even if its signal is emitted")
	model.state.camp = 8
	model.state.gold = 0
	model.state.wood = 0
	model.state.materials["iron"] = 0
	game.render(model.snapshot())
	game._navigate("camp")
	await tree.process_frame
	var page = game.pages.camp
	check.call(page.overview.get_node("Income/Gold/Amount").text == "+240" and game.refs.camp_upgrade.disabled, "camp overview: hourly income and expansion availability come from the model")
	var costs: HFlowContainer = page.expansion.get_node("Costs")
	var first_cost := costs.get_child(0)
	page.present(model.snapshot())
	check.call(costs.get_child_count() == 3 and costs.get_child(0) == first_cost and first_cost.tooltip_text.contains("现有 0"), "camp overview: unchanged costs keep stable controls and disclose exact shortages")
	check.call(not game.refs.has("history") and not page.has_node("Scroll/Content/JournalToggle"), "camp overview: retired journal is absent from saved and runtime UI")
	game.show_message("营地设计验证")
	check.call(game.events.back()=="营地设计验证", "camp overview: deleting the journal preserves ordinary notification delivery")
	var header: HBoxContainer = game.camp_dock.get_node("CampBadge")
	var badge = header.get_node("Level")
	game.set_save_status("保存失败", true)
	await tree.process_frame
	check.call(header.is_visible_in_tree() and badge.number.text == "8" and badge.stamp.text == "LV" and not header.is_ancestor_of(game.refs.toast), "camp level stays visible through activity and save feedback")
	var content: Rect2 = header.get_node("Caption").get_global_rect().merge(badge.get_global_rect())
	var left_inset: float = content.position.x - game.camp_dock.get_global_rect().position.x
	check.call(is_equal_approx(left_inset, 8.0) and absf(content.get_center().y - header.get_global_rect().get_center().y) <= 1, "camp caption has a small left margin and the level group stays vertically centered")
	model.state.camp = 12
	game.render(model.snapshot())
	check.call(badge.number.text == "12", "camp level stamp follows the model across a change to two digits")
	check.call(not costs.visible and game.refs.camp_upgrade.disabled and page.expansion.get_node("NextLevel").text == "本境已筑成", "camp overview: the region ceiling replaces costs with the actual progression gate")
	page.set_motion_enabled(false)
	var art = page.art
	check.call(not art.is_processing() and art.elapsed == 0 and art.get_node("House").material.get_shader_parameter("elapsed") == 0.0 and not page.storehouse_stage.is_processing(), "camp overview: reduced motion freezes building light, smoke, wind and storehouse transport")
	var matching_windows := true
	var matching_textures := true
	var tiers := {}
	var facility_textures := {
		"Roster/Inn": {},
		"Forge/Forge": {},
		"Camp/ThatchHouse": {},
		"Achievements/GoldenPavilion": {},
		"Pvp/PalisadeGate": {},
		"Pvp/Watchtower": {},
	}
	for level in range(1, 40):
		art.set_level(level)
		game.camp_dock.set_headquarters_level(level)
		var overview_tile: int = art.get_node("House").material.get_shader_parameter("window_tile")
		var dock_tile: int = game.camp_dock.get_node("Camp/ThatchHouse").material.get_shader_parameter("window_tile")
		matching_windows = matching_windows and overview_tile == level - 1 and dock_tile == overview_tile
		var overview_tex: Texture2D = art.get_node("House").texture
		var dock_tex: Texture2D = game.camp_dock.get_node("Camp/ThatchHouse").texture
		matching_textures = matching_textures and overview_tex != null and overview_tex == dock_tex
		tiers[art.stage_name()] = true
		if level in [1, 6, 12, 21, 30]:
			for path in facility_textures:
				var tex: Texture2D = game.camp_dock.get_node(path).texture
				if tex is ImageTexture:
					facility_textures[path][tex] = true
	check.call(tiers.size() == 5 and matching_textures, "camp overview: procedural headquarters generates all 5 architectural tiers and shares identical textures with CampDock across Lv.1..39")
	var all_five_evolve := true
	for path in facility_textures:
		all_five_evolve = all_five_evolve and facility_textures[path].size() == 5
	check.call(all_five_evolve, "camp dock: all 5 facilities render procedural pixel art and upgrade across all 5 tiers with headquarters level")
	var v_layer = game.camp_dock.villagers
	check.call(v_layer != null and v_layer.residents.size() >= 8 and v_layer.commuters.size() >= 8 and v_layer.mouse_filter == Control.MOUSE_FILTER_IGNORE, "camp dock: living miniature villagers dwell, work at facilities and commute between doorways without blocking input")
	var start_x: float = float(v_layer.commuters[0].x)
	for _step in range(30):
		v_layer._process(0.05)
	check.call(not is_equal_approx(float(v_layer.commuters[0].x), start_x) or String(v_layer.commuters[0].state) != "walk", "camp dock: commuting villagers actively walk and enter/exit facility doors over time")
	game.camp_dock.set_motion_enabled(false)
	check.call(not v_layer.is_processing(), "camp dock: reduced motion freezes villager simulation")
	game.camp_dock.set_motion_enabled(true)
	check.call(matching_windows, "dock and overview select the matching window mask at every headquarters level")
	check.call(art.get_node("House").texture.get_size() == Vector2(160, 140), "camp overview: procedural headquarters uses a fixed crisp pixel canvas and grounded baseline")
	check.call(art.storehouse_sprite != null and art.recruit_sprite != null, "camp courtyard mounts all three procedural buildings (main hall, storehouse, recruitment pavilion)")
	var store_tiers := {}
	var recruit_tiers := {}
	for lvl in [1, 6, 12, 21, 30]:
		art.set_level(lvl)
		store_tiers[art.storehouse_sprite.texture] = true
		recruit_tiers[art.recruit_sprite.texture] = true
	check.call(store_tiers.size() == 5 and recruit_tiers.size() == 5, "camp courtyard: left storehouse and right tea pavilion evolve across all 5 tiers synced to headquarters level")
	# Unified lighting & late-night lights-out across all 3 courtyard buildings
	art.set_environment(Vector3(0.85, 0.0, 0.0), 0, 0.0, 20.0 * 60.0)
	var eve_hq_w: float = art.get_node("House").material.get_shader_parameter("window_lit")
	var eve_st_w: float = art.storehouse_sprite.material.get_shader_parameter("window_lit")
	var eve_rc_w: float = art.recruit_sprite.material.get_shader_parameter("window_lit")
	check.call(eve_hq_w > 0.8 and eve_st_w > 0.8 and eve_rc_w > 0.8, "camp courtyard: evening lights illuminate windows across all three buildings")
	art.set_environment(Vector3(0.95, 0.0, 0.0), 0, 0.0, 1.5 * 60.0)
	var late_hq_w: float = art.get_node("House").material.get_shader_parameter("window_lit")
	var late_st_w: float = art.storehouse_sprite.material.get_shader_parameter("window_lit")
	var late_rc_w: float = art.recruit_sprite.material.get_shader_parameter("window_lit")
	var late_st_p: float = art.storehouse_sprite.material.get_shader_parameter("plaque_lit")
	var late_rc_p: float = art.recruit_sprite.material.get_shader_parameter("plaque_lit")
	check.call(late_hq_w <= 0.01 and late_st_w <= 0.01 and late_rc_w <= 0.01 and late_st_p > 0.8 and late_rc_p > 0.8, "camp courtyard: late-night lights-out extinguishes windows while keeping doorway plaques and lanterns warmly lit")
	page.open_drawer("store")
	check.call(page.back_to_courtyard_btn.visible and page.storehouse_stage.is_visible_in_tree() and not page.veranda_dock.visible and not game.refs.camp_backdrop.visible, "entering storehouse switches to full-bleed Kura interior and hides veranda bar and courtyard backdrop")
	page.set_ledger_open(true)
	check.call(page.ledger_popover.visible and page.handle_escape() and not page.ledger_popover.visible and page.active_drawer == "store", "nested Esc closes storehouse ledger popover before leaving the storehouse")
	page.open_drawer("visitors")
	check.call(page.teahouse_stage.is_visible_in_tree() and not page.recruit_drawer_open and page.selected_candidate_id.is_empty(), "entering recruitment tea house opens panoramically with no candidate pre-selected")
	var first_candidate: String = str(model.snapshot().lobby[0].id)
	page.select_candidate(first_candidate, false)
	check.call(page.recruit_drawer_open and page.recruit_dossier.is_visible_in_tree() and page.selected_candidate_id == first_candidate, "clicking a standing candidate slides open the dark-walnut 招贤帖 drawer")
	check.call(page.handle_escape() and not page.recruit_drawer_open and page.active_drawer == "visitors", "nested Esc closes the 招贤帖 drawer first while staying inside the tea house")
	check.call(page.handle_escape() and page.active_drawer.is_empty() and not page.back_to_courtyard_btn.visible and page.hotspots.visible and page.veranda_dock.visible, "second Esc returns to open courtyard with veranda bar and all three clickable buildings")

	var old: Dictionary = model.export_state()
	old.version = 6
	old.erase("created_at")
	old.erase("first_play_date")
	old.erase("game_seconds")
	old.erase("daily_logs")
	old.last_seen = int(Time.get_unix_time_from_system()) - 2460
	var store := preload("res://scripts/services/save_store.gd")
	var restored := store.validate(old)
	check.call(restored.created_at == old.last_seen and store.validate(restored).created_at == old.last_seen, "legacy journey age keeps its original migration anchor on reload")
	check.call(String(restored.get("first_play_date", "")).length() == 10 and restored.get("daily_logs") is Dictionary and float(restored.get("game_seconds", -1.0)) >= 0.0, "v6->v8 save migration initializes first_play_date, game_seconds and daily_logs")
	model.restore_state(restored)
	# 1) Offline 2460s (~2.05 camp days) advances game clock from Day 1 (400s) -> Day 3 (2860s)
	var offline_now := int(Time.get_unix_time_from_system())
	var offline_paid: Dictionary = model.apply_offline(offline_now)
	var logs_after_offline: Dictionary = model.state.get("daily_logs", {})
	var sum_gold := 0
	var sum_wood := 0
	for day_key in logs_after_offline:
		sum_gold += int(logs_after_offline[day_key].get("gold", 0))
		sum_wood += int(logs_after_offline[day_key].get("wood", 0))
	check.call(model.journey_day() == 3 and logs_after_offline.size() >= 2 and sum_gold == int(offline_paid.gold) and sum_wood == int(offline_paid.wood), "offline idle distributes produced resources cleanly across elapsed 20-min camp days")
	# 2) Verify 72h offline is strictly capped at 8h = exactly +24 calendar days
	var cap_model = preload("res://scripts/models/game_model.gd").new()
	var cap_start_day: int = cap_model.journey_day()
	var cap_t0 := int(cap_model.state.last_seen)
	cap_model.apply_offline(cap_t0 + 72 * 3600)
	check.call(cap_model.journey_day() == cap_start_day + 24, "offline time longer than 8 hours advances the game calendar by at most 24 days")
	var roundtrip := store.validate(model.export_state())
	check.call(not roundtrip.is_empty() and roundtrip.daily_logs.size() == logs_after_offline.size(), "daily_logs and game_seconds survive save validation round-trip")
	game.render(model.snapshot())
	# Set to Year 1 Winter Day 30 (day 120) so Next jumps cleanly to Year 2 Spring Day 1..30!
	game.camp_dock.set_calendar_date({"year": 1, "season": 3, "day": 30})
	game.management_window.size = Vector2i(1120, 700)
	game.nav.almanac.pressed.emit()
	await tree.process_frame
	var book = game.pages.almanac
	check.call(book.is_visible_in_tree() and book.get_node("Body/Cards/Details/Report/Content/Age").text == "建营第 3 天", "weather shortcut opens a calendar with earned journey age independent of developer date preview")
	check.call(book.sheet_badge_label.text.contains("试历"), "almanac marks simulated date preview clearly when calendar origin differs from real journey day")
	game.show_message("点击营地设施进行管理；从远征入口准备出发。")
	check.call(not game.refs.toast.visible, "opening almanac suppresses passive onboarding welcome banners over the sky panorama")
	game.show_message("保存失败，当前进度仍在内存中。")
	check.call(game.refs.toast.visible and game.refs.toast.offset_bottom < 0.0, "critical save/action feedback renders along the clean bottom margin without covering hero sky")
	game.refs.toast.hide()
	check.call(not book.get_v_scroll_bar().visible and book.get_global_rect().encloses(book.get_node("Body/Cards/Details/Report/Content/Age").get_global_rect()), "1120x700 almanac fits completely without vertical scrollbars or clipping")
	check.call(book.book_material != null and book.book_hardware != null and book.bookmark_hit != null and book.daylight_arc.temp_curve.size() == 25, "almanac mounts custom washi book shader, brass hardware, clickable silk bookmark, and 24-hour diurnal thermal curve")
	check.call(book.sheet_empty_box.visible and book.sheet_empty_art.texture != null, "empty day sheet renders a procedural pixel seasonal woodblock vignette")
	var winter_bounds: Vector2 = game.camp_dock.calendar.daily_temperature_bounds(120, true)
	var expected_range_text := "%d° ~ %d°C" % [roundi(winter_bounds.x), roundi(winter_bounds.y)]
	check.call(book.sheet_header_label.text.contains("大寒") and book.sheet_weather_sub.text.contains(expected_range_text), "day sheet displays the unified solar term and real daily temperature range")
	check.call(book.dates.size() == 30 and book.dates[29].text == "30" and book.dates[29].get_theme_stylebox("normal") == book.highlight, "each season has exactly 30 days with no weekday row and day 30 highlighted")
	var previous_weather: int = game.camp_dock.calendar.weather_override
	game.camp_dock.calendar.weather_override = 5
	game.camp_dock.refresh_environment()
	check.call(book.weather_icons[29].weather == 5 and book.get_node("Body/Hero/Weather/Icon").weather == 5 and game.camp_dock.get_node("Almanac/Summary/WeatherIcon").weather == 5, "same-day thunderstorm updates the dock, current report and today's tile")
	var natural_yesterday: Dictionary = game.camp_dock.calendar.conditions(game.camp_dock.conditions.day - 1, false)
	check.call(book.weather_icons[28].weather == natural_yesterday.weather, "other dates use the natural daily forecast")
	# Verify seasonal chronicle summary on Year 1 Spring (which has logged offline resources), then select Day 2
	var season_click := InputEventMouseButton.new()
	season_click.button_index = MOUSE_BUTTON_LEFT
	season_click.pressed = true
	book._on_season_tab_input(season_click, 0)
	check.call(book.season_summary_label.text.contains("金 +") and book.season_best_day_num >= 1, "browsing a season with recorded production shows its concise chronicle total in the nav bar")
	book._on_season_summary_input(season_click)
	check.call(book.selected_day_num == book.season_best_day_num, "clicking the seasonal chronicle summary jumps directly to the season's highest-yield day")
	book.show_today()
	book.select_day(2, true)
	check.call(book.sheet_num_label.text == "2" and book.sheet_resource_grid.visible and book.sheet_resource_grid.get_child_count() >= 2, "clicking a past day shows its tear-off sheet and logged daily resources")
	check.call(book.page_flip.active and book.page_flip.mode == "day_flip", "clicking another day triggers the tear-off page-flip animation")
	var rain = book.rain
	check.call(rain.size == game.refs.management_surface.size and rain.mouse_filter == Control.MOUSE_FILTER_IGNORE and rain.visible, "rain covers header and cards without intercepting clicks")
	check.call(rain.cards.has(book.dates[29]) and rain.cards.has(book.season_tabs[3]) and rain.cards.has(book.get_node("Body/Cards/Details/Wind")), "rain lands on actual date, tab and weather card controls")
	book.set_motion_enabled(false)
	check.call(book.sky.get_node("Air").material.get_shader_parameter("motion_enabled") == 0.0 and not book.rain.is_processing() and not book.page_flip.active, "reduced motion freezes sky precipitation, card splashes, and page-flip overlays")
	book.set_motion_enabled(true)
	book.get_node("Body/Cards/Month/Content/Nav/Next").pressed.emit()
	check.call(book.get_node("Body/Cards/Month/Content/Nav/Title").text == "第 2 年 · 春季" and game.camp_dock.conditions.date == "1-4-30", "browsing seasons leaves the camp clock untouched")
	check.call(book.page_flip.active and book.page_flip.mode == "month_next", "browsing to next season triggers the book page-turn animation")
	# Year 2 Spring Day 1..7 (indices 0..6) are +1..+7 forecast; Day 8 (index 7) is > +7 and veiled!
	check.call(book.weather_icons[0].visible and book.weather_icons[6].visible and not book.weather_icons[7].visible, "calendar predicts weather strictly for the next 7 days and veils distant dates beyond +7")
	check.call(book.season_tabs[0].modulate.a == 1.0 and book.season_tabs[3].modulate.a < 1.0 and book.get_node("Body/Hero/Date/SeasonIcon").season == 3, "browsing Year 2 Spring highlights spring while the live Winter report stays in winter")
	game.camp_dock.calendar.weather_override = previous_weather
	game.camp_dock.refresh_environment()
	book.get_node("Body/Cards/Month/Content/Nav/Today").pressed.emit()
	check.call(book.get_node("Body/Cards/Month/Content/Nav/Title").text == "第 1 年 · 冬季" and book.selected_day_num == game.camp_dock.conditions.day, "today returns to the current camp season and re-selects today")
	book._step_selected_day(1)
	check.call(book.selected_day_num == 121 and book.get_node("Body/Cards/Month/Content/Nav/Title").text == "第 2 年 · 春季", "keyboard arrow stepping crosses season boundaries cleanly")
	book._on_bookmark_input(season_click)
	check.call(book.selected_day_num == 120 and book.get_node("Body/Cards/Month/Content/Nav/Title").text == "第 1 年 · 冬季", "clicking the crimson silk bookmark returns immediately to today")
	# Lunar phase system verification (30-day synodic cycle aligned with seasons + global sync to 本阵/居所/历书/桌面条)
	var Cal := preload("res://scripts/views/camp_calendar.gd")
	var m1 := Cal.moon_phase_at(1)
	var m8 := Cal.moon_phase_at(8)
	var m15 := Cal.moon_phase_at(15)
	var m23 := Cal.moon_phase_at(23)
	check.call(is_equal_approx(float(m1.phase), 0.0) and is_equal_approx(float(m1.illumination), 0.0) and String(m1.name) == "新月" and bool(m1.is_key), "lunar cycle day 1 is exact New Moon (朔)")
	check.call(is_equal_approx(float(m8.phase), 0.25) and is_equal_approx(float(m8.illumination), 0.5) and String(m8.name) == "上弦月" and bool(m8.is_key), "lunar cycle day 8 is exact First Quarter (上弦月)")
	check.call(is_equal_approx(float(m15.phase), 0.5) and is_equal_approx(float(m15.illumination), 1.0) and String(m15.name) == "满月" and bool(m15.is_key), "lunar cycle day 15 is exact Full Moon (望)")
	check.call(is_equal_approx(float(m23.phase), 0.75) and is_equal_approx(float(m23.illumination), 0.5) and String(m23.name) == "下弦月" and bool(m23.is_key), "lunar cycle day 23 is exact Last Quarter (下弦月)")
	check.call(Cal.moon_lit_at(0.6, 0.0, 0.0) <= 0.0 and Cal.moon_lit_at(-0.6, 0.0, 0.0) <= 0.0 and Cal.moon_lit_at(0.6, 0.0, 0.25) > 0.0 and Cal.moon_lit_at(-0.6, 0.0, 0.25) < 0.0 and Cal.moon_lit_at(0.6, 0.0, 0.5) > 0.0 and Cal.moon_lit_at(-0.6, 0.0, 0.5) > 0.0 and Cal.moon_lit_at(-0.6, 0.0, 0.75) > 0.0 and Cal.moon_lit_at(0.6, 0.0, 0.75) < 0.0, "3D spherical lunar terminator illuminates the exact Northern Hemisphere limbs across all four cardinal phases")
	var key_moon_cells := 0
	for meta in book.cell_meta:
		if bool(meta.get("is_key_moon", false)):
			key_moon_cells += 1
	check.call(key_moon_cells == 4, "right almanac grid marks lunar phase glyphs discreetly on exactly the 4 key syzygy/quarter days")
	game.camp_dock.set_calendar_date({"year": 1, "season": 0, "day": 15})
	await tree.process_frame
	check.call(is_equal_approx(float(game.refs.camp_backdrop.moon_phase), 0.5) and is_equal_approx(float(game.pages.roster.hall_stage.moon_phase), 0.5) and is_equal_approx(float(book.daylight_arc.moon_phase), 0.5) and book.sheet_moon_label.text == "望 · 满月" and book.sheet_moon_icon.texture != null, "Full Moon on day 15 synchronizes identically across 本阵 courtyard backdrop, 居所 skylight, 历书 sundial, and DaySheet")
	game.camp_dock.set_calendar_date({"year": 1, "season": 0, "day": 8})
	await tree.process_frame
	check.call(is_equal_approx(float(game.refs.camp_backdrop.moon_phase), 0.25) and is_equal_approx(float(game.pages.roster.hall_stage.moon_phase), 0.25) and is_equal_approx(float(book.daylight_arc.moon_phase), 0.25) and book.sheet_moon_label.text == "上弦月", "changing date to day 8 updates moon shape across 本阵, 居所, and 历书 to First Quarter")
	# Climate v3: intraday microclimate, 4 phenomena (rainbow / fireflies / meteors / blood moon), pure-positive blessings, chronicle & ambient audio
	var ph_rb := Cal.phenomena_at(4, 0, 2, 16 * 60 + 40, 0.14, 14.0, 0.22)
	var ph_ff := Cal.phenomena_at(45, 1, 0, 22 * 60, 0.12, 22.0, 0.90)
	var ph_mt := Cal.phenomena_at(1, 0, 0, 22 * 60 + 30, 0.10, 8.0, 0.92)
	check.call(float(ph_rb.rainbow) > 0.3 and ph_rb.active_ids.has("rainbow"), "post-shower afternoon window triggers Rainbow phenomenon")
	check.call(float(ph_ff.fireflies) > 0.3 and float(ph_ff.blood_moon) > 0.3 and ph_ff.active_ids.has("blood_moon") and ph_ff.active_ids.has("fireflies"), "Year 1 Summer Day 15 clear night triggers both Blood Moon eclipse and Summer Fireflies")
	check.call(float(ph_mt.meteors) > 0.3 and ph_mt.active_ids.has("meteors"), "clear New Moon night triggers pixel Meteor Shower")
	var all_non_negative := true
	for check_day in range(1, 121):
		var c_d: Dictionary = game.camp_dock.calendar.conditions(check_day, false)
		var bl := Cal.climate_blessing_at(check_day, int(c_d.season), int(c_d.weather))
		if float(bl.gold_mult) < 1.0 or float(bl.wood_mult) < 1.0 or float(bl.metal_mult) < 1.0 or float(bl.material_mult) < 1.0:
			all_non_negative = false
			break
	var bm_bl := Cal.climate_blessing_at(45, 1, 0)
	var rw_bl := Cal.climate_blessing_at(4, 0, 2)
	check.call(all_non_negative and is_equal_approx(float(bm_bl.metal_mult), 1.25) and is_equal_approx(float(rw_bl.wood_mult), 1.12), "climate blessings are strictly pure-positive (>= 1.0x) with Blood Moon +25% mithril and Rain +12% wood")
	var bless_model = preload("res://scripts/models/game_model.gd").new()
	bless_model.set_climate_blessing(bm_bl)
	bless_model.tick(100.0)
	check.call(is_equal_approx(float(bless_model.state.metal_clock), 125.0), "GameModel applies pure-positive lunar mithril condensation acceleration cleanly when climate blessing is active")
	check.call(game.refs.has("ambient_audio") and game.camp_dock.ambient_audio != null and game.get_preferences().get("ambient_audio_enabled", false) == true, "natural ambient white-noise soundscape mounts with a persisted settings switch")
	check.call(book.get_node("Body/Cards/Month/Content/Footer").text.contains("风物 ") and book.get_global_rect().encloses(book.get_node("Body/Cards/Details/Report/Content/Age").get_global_rect()), "almanac surfaces the restrained 天象风物志 chronicle without vertical overflow at 1120x700")
	# Climate v4: 4 new special weathers (浓雾/寒霜/太阳雨/雨夹雪), strict astronomical solar & lunar geometry, and streamlined Almanac UX
	var sleet_rates := Cal.default_rates(16)
	var sunshower_ph := Cal.phenomena_at(40, 1, 15, 14 * 60, 0.12, 24.0, 0.12)
	var v4_all_positive := true
	for w_i in range(13, Cal.WEATHERS.size()):
		var b_v4 := Cal.climate_blessing_at(10, 2, w_i)
		if String(b_v4.title).is_empty() or float(b_v4.gold_mult) < 1.0 or float(b_v4.wood_mult) < 1.0 or float(b_v4.metal_mult) < 1.0 or float(b_v4.material_mult) < 1.0:
			v4_all_positive = false
	check.call(Cal.WEATHERS.size() >= 17 and String(Cal.WEATHERS[13].name) == "浓雾" and String(Cal.WEATHERS[14].name) == "寒霜" and String(Cal.WEATHERS[15].name) == "太阳雨" and String(Cal.WEATHERS[16].name) == "雨夹雪", "weather catalog appends 浓雾, 寒霜, 太阳雨, and 雨夹雪 cleanly at indices 13..16")
	check.call(sleet_rates.x > 0.5 and sleet_rates.y > 0.5 and float(sunshower_ph.rainbow) > 0.7 and v4_all_positive, "new weathers deliver mixed rain+snow sleet, sunshower rainbow, and pure-positive blessings")
	var sun_am := Cal.celestial_at(47, 1, 7 * 60 + 30)
	var sun_summer_noon := Cal.celestial_at(47, 1, 12 * 60)
	var sun_pm := Cal.celestial_at(47, 1, 16 * 60 + 30)
	var sun_winter_noon := Cal.celestial_at(107, 3, 12 * 60)
	check.call(float(sun_am.sun_x) < 0.30 and is_equal_approx(float(sun_summer_noon.sun_x), 0.5) and float(sun_pm.sun_x) > 0.70 and float(sun_summer_noon.sun_alt) > float(sun_winter_noon.sun_alt) + 0.30, "sun moves East->South->West across the day with summer noon strictly higher than winter noon")
	var moon_full_mid := Cal.celestial_at(15, 0, 0)
	var moon_q1_day := Cal.celestial_at(8, 0, 15 * 60)
	var moon_q1_late := Cal.celestial_at(8, 0, 3 * 60)
	var moon_q3_eve := Cal.celestial_at(23, 0, 21 * 60)
	var moon_q3_dawn := Cal.celestial_at(23, 0, 6 * 60)
	check.call(float(moon_full_mid.moon_alt) > 0.55 and float(moon_q1_day.moon_alt) > 0.30 and float(moon_q1_day.moon_day_vis) > 0.35 and float(moon_q1_late.moon_alt) < 0.0 and float(moon_q3_eve.moon_alt) < 0.0 and float(moon_q3_dawn.moon_alt) > 0.55, "moon obeys astronomical phase-lag rise/transit/set including clear-sky daytime quarter moon")
	book.show_today()
	var nav_today_btn: Button = book.get_node("Body/Cards/Month/Content/Nav/Today")
	check.call(not nav_today_btn.visible, "redundant Today button stays hidden when already viewing today")
	book.get_node("Body/Cards/Month/Content/Nav/Next").pressed.emit()
	check.call(nav_today_btn.visible and nav_today_btn.text == "回今日", "contextual 回今日 button appears automatically when browsing away from today")
	book.show_today()
	book.set_chronicle_open(true)
	await tree.process_frame
	check.call(book.chronicle_open and book.chronicle_overlay.visible and book.chronicle_grid.get_child_count() == Cal.PHENOMENA_CATALOG.size() and book.handle_escape() and not book.chronicle_open, "in-place 12-seal 天象风物志 stamp sheet unfolds inside the right folio and dismisses via Esc")
	# Festivals, 24 Solar Terms & Special Events full-stack checks
	var terms_complete := Cal.SOLAR_TERMS.size() == 24
	for ts: Dictionary in Cal.SOLAR_TERMS:
		if String(ts.get("phenology", "")).is_empty() or String(ts.get("custom", "")).is_empty() or String(ts.get("decor", "")).is_empty():
			terms_complete = false
			break
	var rw_xmas := Cal.real_world_festival_for_date({"month": 12, "day": 25})
	var rw_hw := Cal.real_world_festival_for_date({"month": 10, "day": 31})
	var cal_xmas := Cal.camp_festival_at(115) # Year 1 Winter Day 25
	check.call(Cal.FESTIVALS.size() == 8 and Cal.SPECIAL_EVENTS.size() == 4 and terms_complete, "calendar defines 8 seasonal festivals, 4 special events, and 24 solar terms with phenology, custom, and micro-decor")
	check.call(String(rw_xmas.get("id", "")) == "christmas" and String(rw_hw.get("id", "")) == "halloween" and String(cal_xmas.get("id", "")) == "christmas", "dual-track festival resolution matches both real-world Dec 25/Oct 31 and camp calendar Winter Day 25")
	var no_event_collision := true
	var seen_event_ids := {}
	for yd in range(1, 121):
		var f_y := Cal.camp_festival_at(yd)
		var e_y := Cal.camp_special_event_at(yd, -1, 0)
		if not f_y.is_empty() and not e_y.is_empty():
			no_event_collision = false
		if not e_y.is_empty():
			seen_event_ids[String(e_y.id)] = true
	check.call(no_event_collision and seen_event_ids.size() == 4, "special events cover all 4 event types across the camp year without ever colliding with major festival days")
	var xmas_bl := Cal.climate_blessing_at(115, 3, 4, 720.0, "christmas", "")
	var occ_positive := float(xmas_bl.gold_mult) >= 1.15 and float(xmas_bl.material_mult) >= 1.12
	for o_spec: Dictionary in Cal.OCCASIONS_CATALOG:
		var oid := String(o_spec.id)
		var is_f := String(o_spec.kind) == "festival"
		var obl := Cal.climate_blessing_at(10, 0, 0, 720.0, oid if is_f else "", "" if is_f else oid)
		if float(obl.gold_mult) < 1.0 or float(obl.wood_mult) < 1.0 or float(obl.metal_mult) < 1.0 or float(obl.material_mult) < 1.0:
			occ_positive = false
	check.call(occ_positive, "all 12 festival and special-event blessings stay strictly pure-positive (>= 1.0x) with Christmas bonuses")
	game.camp_dock.set_occasion_override("christmas", "")
	await tree.process_frame
	check.call(game.camp_dock.active_festival_id == "christmas" and game.camp_dock.building_fx.active_occasion() == "christmas" and game.camp_dock.villagers.active_occasion() == "christmas" and game.refs.camp_backdrop.festival_id == "christmas" and game.climate_chronicle.get("occasions", []).has("christmas"), "Christmas occasion synchronizes across CampDock, BuildingFx, Villagers, Courtyard backdrop, and chronicle")
	book.chronicle_tab = "occasions"
	book.set_chronicle_open(true)
	await tree.process_frame
	check.call(book.chronicle_grid.get_child_count() == Cal.OCCASIONS_CATALOG.size() and book.handle_escape(), "岁时御朱印帖 occasions tab displays all 12 handcrafted festival and event woodblock stamps and dismisses via Esc")
	# Integrated Codex 岁时卷 (Almanac Goshuincho inside Codex 2.0)
	book.codex_chronicle_requested.emit("")
	await tree.process_frame
	var codex = game.codex_page
	check.call(game.active_page == "codex" and codex.active_volume == "almanac" and codex.almanac_view.visible and codex.almanac_phenomena_grid.get_child_count() == Cal.PHENOMENA_CATALOG.size() and codex.almanac_occasions_grid.get_child_count() == Cal.OCCASIONS_CATALOG.size() and codex.origin_back_btn.visible and codex.origin_back_btn.text == "返回历书", "clicking the Almanac chronicle jumps into Codex 岁时卷 displaying 12 celestial + 12 festival stamps with 返回历书 return")
	codex.open_almanac_chronicle("terms", "almanac")
	await tree.process_frame
	check.call(codex.almanac_terms_section.visible and codex.almanac_terms_grid.get_child_count() == 24, "Codex 岁时卷 二十四节气 sub-tab renders all 24 solar terms with phenology and customs")
	check.call(codex.handle_escape() and game.active_page == "almanac", "Esc from Codex 岁时卷 opened from Almanac returns cleanly to Almanac")
	var occ_opt: OptionButton = game.pages.settings.occasion_options
	check.call(occ_opt != null and occ_opt.item_count == 1 + Cal.FESTIVALS.size() + Cal.SPECIAL_EVENTS.size(), "Settings developer mode mounts the 节庆/事件 preview dropdown covering Auto + 8 festivals + 4 events")
	game.camp_dock.set_occasion_override("", "")
	await tree.process_frame
	game.refs.camp_shortcut.pressed.emit()
	check.call(game.active_page == "camp" and game.pages.camp.is_visible_in_tree(), "camp level shortcut opens headquarters")
	check.call(not book.rain.visible and not book.sky.visible, "full-window weather leaves headquarters when the almanac closes")
	# Restrained interaction polish: click resource -> storehouse; click active dock entry -> close drawer then collapse window
	game.camp_dock.storehouse_requested.emit()
	check.call(game.active_page == "camp" and game.pages.camp.active_drawer == "store", "clicking a CampDock resource indicator jumps directly into the 本阵 storehouse")
	game.nav.camp.pressed.emit()
	check.call(game.management_window.visible and game.pages.camp.active_drawer.is_empty(), "clicking the already-open CampDock entry closes an open inner drawer first")
	game.nav.camp.pressed.emit()
	check.call(not game.management_window.visible, "clicking the already-open CampDock entry again collapses the management window back to camp")
	# FloatingStatus blank-area drag & double-click expand
	var status_dragged := [false]
	var status_expanded := [false]
	game.floating_status.drag_requested.connect(func(): status_dragged[0] = true)
	game.floating_status.expand_requested.connect(func(): status_expanded[0] = true)
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	game.floating_status.gui_input.emit(click_ev)
	var dbl_ev := InputEventMouseButton.new()
	dbl_ev.button_index = MOUSE_BUTTON_LEFT
	dbl_ev.pressed = true
	dbl_ev.double_click = true
	game.floating_status.gui_input.emit(dbl_ev)
	check.call(status_dragged[0] and status_expanded[0], "FloatingStatus card body supports blank-area dragging and double-click expand")
	# ResidenceHallStage wheel debounce prevents double-skipping floors on rapid wheel ticks
	hall.go_to_floor(0, false)
	hall._last_wheel_ms = 0
	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	hall._gui_input(wheel_up)
	hall._gui_input(wheel_up)
	check.call(hall.current_floor == 1, "ResidenceHallStage debounces rapid mouse-wheel ticks so one flick moves exactly one floor")
	game.queue_free()
	await tree.process_frame
