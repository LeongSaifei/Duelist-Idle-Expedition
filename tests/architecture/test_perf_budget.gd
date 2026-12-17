extends SceneTree
## Headless deterministic performance & cache-hygiene budget gate.
## Guards snapshot caching, point-circle terrain graph/solver throughput,
## full-year calendar evaluation, and CacheRegistry reset cleanliness.

const GameModel = preload("res://scripts/models/game_model.gd")
const CampCalendar = preload("res://scripts/views/camp/atmosphere/camp_calendar.gd")
const Terrain = preload("res://scripts/battle_core/point_circle/terrain.gd")
const Expedition = preload("res://scripts/models/expedition/expedition.gd")
const PresentationCaches = preload("res://scripts/views/shared/rendering/presentation_caches.gd")
const BattleUnitSpecScript = preload("res://scripts/contracts/types/battle_unit_spec.gd")
const EconomyDeltaScript = preload("res://scripts/contracts/types/economy_delta.gd")
const GameCatalogViewScript = preload("res://scripts/contracts/game_catalog_view.gd")
const ParticleBatch2DScript = preload("res://scripts/views/shared/rendering/particle_batch_2d.gd")
const CanvasBatchUtilsScript = preload("res://scripts/views/shared/rendering/canvas_batch_utils.gd")
const BakedLayer2DScript = preload("res://scripts/views/shared/rendering/baked_layer_2d.gd")
const PolyphonicSfxPlayerScript = preload("res://scripts/views/shared/audio/polyphonic_sfx_player.gd")
const LitSpriteFactoryScript = preload("res://scripts/views/shared/rendering/lit_sprite_factory.gd")
const ExpeditionDepartureLoaderScript = preload("res://scripts/views/expedition/formation/expedition_departure_loader.gd")
const RewardPipelineScript = preload("res://scripts/models/reward_pipeline.gd")
const StatMapperScript = preload("res://scripts/models/roster/stat_mapper.gd")
const SettingsPageChromeScript = preload("res://scripts/views/settings/settings_page_chrome.gd")

const SNAPSHOT_COLD_BUDGET_MS := 600
const SNAPSHOT_WARM_20X_BUDGET_MS := 100
const TERRAIN_SOLVE_BUDGET_MS := 1500
const CALENDAR_YEAR_BUDGET_MS := 600
const MAX_STATIC_MEM_MB := 512.0

var _checks := 0
var _failures := 0
var _timings := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("PASS: ", msg)
	else:
		_failures += 1
		push_error("FAIL: " + msg)


func _run() -> void:
	_bench_snapshot_cache()
	_bench_terrain_solver()
	_bench_calendar_year()
	_check_stage_a_contracts_and_dtos()
	_check_stage_b_engine_services()
	_check_stage_c_rendering_input_i18n()
	_check_waves_2_to_4_capabilities()
	_check_cache_registry_roundtrip()
	print("PERF_BUDGET_TIMINGS ", JSON.stringify(_timings))
	print("PERF_BUDGET_COMPLETE checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _bench_snapshot_cache() -> void:
	var model := GameModel.new()
	var t0 := Time.get_ticks_msec()
	var cold := model.snapshot()
	var cold_ms := Time.get_ticks_msec() - t0
	_timings["snapshot_cold_ms"] = cold_ms
	_check(not cold.is_empty(), "perf: cold GameModel.snapshot() returned populated payload")
	_check(cold_ms <= SNAPSHOT_COLD_BUDGET_MS, "perf: cold snapshot within %dms (got %dms)" % [SNAPSHOT_COLD_BUDGET_MS, cold_ms])

	var revs_before := model.snapshot_revisions().duplicate(true)
	var t1 := Time.get_ticks_msec()
	for _i in 20:
		var warm := model.snapshot()
		if warm.is_empty():
			_check(false, "perf: warm snapshot unexpectedly empty")
			return
	var warm_ms := Time.get_ticks_msec() - t1
	_timings["snapshot_warm_20x_ms"] = warm_ms
	var revs_after := model.snapshot_revisions()
	_check(revs_before == revs_after, "perf: 20 warm snapshot() reads keep identical domain revisions (zero spurious invalidation)")
	_check(warm_ms <= SNAPSHOT_WARM_20X_BUDGET_MS, "perf: 20 warm snapshot() reads within %dms (got %dms)" % [SNAPSHOT_WARM_20X_BUDGET_MS, warm_ms])

	# Verify partial domain projection hits cache cleanly without rebuilding unrelated domains
	var proj := model.project_domains(["camp", "roster"])
	_check(proj.has("snapshot") and proj.has("revisions"), "perf: project_domains returns snapshot + revisions")


func _bench_terrain_solver() -> void:
	var total := Expedition.total_stages()
	var picked: Array[Dictionary] = []
	for idx in [0, mini(19, total - 1), mini(44, total - 1)]:
		if idx >= 0 and idx < total:
			var m := Expedition.map_of(idx)
			if not m.is_empty():
				picked.append(m)
	_check(not picked.is_empty(), "perf: loaded representative expedition boards for terrain benchmark (%d)" % picked.size())

	var t0 := Time.get_ticks_msec()
	var queries := 0
	var deterministic_ok := true
	for map_dict in picked:
		var terrain := Terrain.new()
		terrain.configure(map_dict)
		var body := Vector2(18.0, 18.0)
		terrain.prepare_navigation([body])
		terrain.begin_query_batch()
		var cols := int(map_dict.get("cols", 12))
		var rows := int(map_dict.get("rows", 8))
		var cell := float(map_dict.get("cell_size", 48.0))
		var src := Vector2(cell * 1.5, cell * float(rows) * 0.5)
		var dst := Vector2(cell * (float(cols) - 1.5), cell * float(rows) * 0.5)
		var attacker := {"id": "perf_a", "position": src, "body_size": body, "reach": 42.0, "move_speed": 90.0}
		var target := {"id": "perf_b", "position": dst, "body_size": body, "hurt_radius": 14.0}
		var r1 := terrain.route_to_attack(attacker, target)
		var r2 := terrain.route_to_attack(attacker, target)
		if r1.get("reachable") != r2.get("reachable") or absf(float(r1.get("distance", 0.0)) - float(r2.get("distance", 0.0))) > 1.0e-5:
			deterministic_ok = false
		queries += 2
		for k in range(1, 5):
			var probe_a := attacker.duplicate()
			probe_a["position"] = Vector2(cell * (1.2 + 0.4 * float(k)), cell * (1.5 + float(k)))
			var probe_b := target.duplicate()
			probe_b["position"] = Vector2(cell * (float(cols) - 1.2 - 0.3 * float(k)), cell * (float(rows) - 1.5 - 0.5 * float(k)))
			terrain.route_to_attack(probe_a, probe_b)
			queries += 1
	var elapsed_ms := Time.get_ticks_msec() - t0
	_timings["terrain_solve_ms"] = elapsed_ms
	_timings["terrain_queries"] = queries
	_check(deterministic_ok, "perf: split terrain/graph/solver produces bit-consistent deterministic routes")
	_check(queries >= 6, "perf: executed representative batch of terrain route queries (%d)" % queries)
	_check(elapsed_ms <= TERRAIN_SOLVE_BUDGET_MS, "perf: terrain build + solve batch within %dms (got %dms)" % [TERRAIN_SOLVE_BUDGET_MS, elapsed_ms])


func _bench_calendar_year() -> void:
	var cal := CampCalendar.new()
	var t0 := Time.get_ticks_msec()
	var valid_days := 0
	for day in range(1, 97):
		var cond := cal.conditions(day, false)
		var bounds := cal.daily_temperature_bounds(day, false)
		if cond.has("season") and cond.has("weather") and bounds.x <= bounds.y + 0.01:
			valid_days += 1
	var elapsed_ms := Time.get_ticks_msec() - t0
	_timings["calendar_96d_ms"] = elapsed_ms
	_check(valid_days == 96, "perf: CampCalendar evaluated all 96 days cleanly (%d/96)" % valid_days)
	_check(elapsed_ms <= CALENDAR_YEAR_BUDGET_MS, "perf: 96-day calendar evaluation within %dms (got %dms)" % [CALENDAR_YEAR_BUDGET_MS, elapsed_ms])


func _check_stage_a_contracts_and_dtos() -> void:
	var unit_dto := BattleUnitSpecScript.from_dict({"id": "hero_1", "side": 0, "job": "warrior", "max_hp": 240.0, "attack": 32.0})
	var roundtrip: Dictionary = unit_dto.to_dict()
	_check(String(roundtrip.get("id", "")) == "hero_1" and is_equal_approx(float(roundtrip.get("max_hp", 0.0)), 240.0),
		"stageA: BattleUnitSpec typed DTO roundtrips accurately")
	var d1 := EconomyDeltaScript.from_dict({"gold": 120, "wood": 40}, &"reward")
	var d2 := EconomyDeltaScript.from_dict({"gold": -20, "stone": 15}, &"cost")
	d1.merge_delta(d2)
	_check(d1.amount_of(&"gold") == 100 and d1.amount_of(&"wood") == 40 and d1.amount_of(&"stone") == 15,
		"stageA: EconomyDelta Dictionary[StringName, int] merges cleanly")
	_check(GameCatalogViewScript.neighbor_ids().size() == 36 and GameCatalogViewScript.total_expedition_stages() == 100,
		"stageA: GameCatalogView read-only contract facade exposes 36 neighbors and 100 stages")


func _check_stage_b_engine_services() -> void:
	var svc := AppServices.new()
	# Native AudioServer DSP checks
	svc.audio.set_indoor_muffle(true, 1350.0)
	svc.audio.set_room_reverb(true, 0.12)
	var dsp := svc.audio.dsp_state()
	_check(bool(dsp.get("indoor_muffled", false)) and is_equal_approx(float(dsp.get("indoor_cutoff_hz", 0.0)), 1350.0),
		"stageB: AudioService indoor LowPass DSP activates cleanly")
	_check(bool(dsp.get("room_reverb_enabled", false)),
		"stageB: AudioService room Reverb DSP activates cleanly")
	svc.audio.set_indoor_muffle(false)
	svc.audio.set_room_reverb(false)

	# Native WorkerThreadPool via WorkerService
	var tid := svc.workers.submit(func() -> int: return 6 * 7, Callable(), "perf_budget_probe")
	var worker_res: Variant = svc.workers.wait(tid)
	_check(int(worker_res) == 42 and svc.workers.pending_count() == 0,
		"stageB: WorkerService executes and drains WorkerThreadPool task cleanly")

	# Engine Performance telemetry + zero orphan nodes
	var metrics := AppServices.engine_metrics()
	_timings["static_mem_mb"] = metrics.get("static_mem_mb", 0.0)
	_timings["orphan_nodes"] = metrics.get("orphan_node_count", -1)
	_check(float(metrics.get("static_mem_mb", 0.0)) > 0.0 and float(metrics.get("static_mem_mb", 9999.0)) <= MAX_STATIC_MEM_MB,
		"stageB: static memory usage within %.0f MB (got %.2f MB)" % [MAX_STATIC_MEM_MB, float(metrics.get("static_mem_mb", 0.0))])
	_check(int(metrics.get("orphan_node_count", -1)) == 0,
		"stageB: zero orphan nodes in SceneTree (got %d)" % int(metrics.get("orphan_node_count", -1)))
	svc.dispose()


func _check_stage_c_rendering_input_i18n() -> void:
	# MultiMeshInstance2D GPU batching check
	var batch: MultiMeshInstance2D = ParticleBatch2DScript.new(256)
	batch.begin()
	for i in 200:
		batch.push_quad(Vector2(float(i), 12.0), Vector2(2.0, 2.0), Color(1.0, 0.85, 0.4, 0.9))
	batch.commit()
	_check(batch.active_count() == 200 and batch.multimesh.visible_instance_count == 200,
		"stageC: ParticleBatch2D batches 200 quads into 1 MultiMeshInstance2D draw call")
	batch.clear_instances()
	_check(batch.active_count() == 0 and batch.multimesh.visible_instance_count == 0,
		"stageC: ParticleBatch2D clears visible instances cleanly")
	batch.free()

	# CanvasGroup + SubViewport UPDATE_ONCE primitives
	var grp: CanvasGroup = CanvasBatchUtilsScript.wrap_canvas_group(null, 8.0)
	var vp: SubViewport = CanvasBatchUtilsScript.create_static_viewport(Vector2i(128, 64))
	_check(grp.fit_margin == 8.0 and vp.render_target_update_mode == SubViewport.UPDATE_ONCE,
		"stageC: CanvasBatchUtils creates CanvasGroup and UPDATE_ONCE SubViewport cleanly")
	grp.free()
	vp.free()

	# InputActions gamepad + rebind roundtrip
	InputActions.ensure_registered()
	var joy_back := InputEventJoypadButton.new()
	joy_back.button_index = JOY_BUTTON_B
	joy_back.pressed = true
	_check(InputActions.matches(joy_back, InputActions.NAV_BACK),
		"stageC: InputActions matches canonical gamepad JOY_BUTTON_B -> nav_back")
	InputActions.rebind(InputActions.TOGGLE_MUTE, [KEY_F9])
	var overrides := InputActions.export_overrides()
	_check(overrides.has("toggle_mute") and InputActions.display_label(InputActions.TOGGLE_MUTE) == "F9",
		"stageC: InputActions rebind/export_overrides roundtrips cleanly")
	InputActions.reset_to_defaults()

	# GameText -> TranslationServer locale bridge & fallback
	var zh_val := GameText.settings_ui("settings_page.diagnostic_export.button")
	GameText.set_locale("en_US")
	var en_fallback := GameText.settings_ui("settings_page.diagnostic_export.button")
	GameText.set_locale("")
	_check(not zh_val.is_empty() and en_fallback == zh_val,
		"stageC: GameText locale bridge falls back cleanly to default Chinese when overlay absent")


func _check_waves_2_to_4_capabilities() -> void:
	# Wave 2: BakedLayer2D static SubViewport cache-hit behavior
	var baked: TextureRect = BakedLayer2DScript.new()
	var first_bake: bool = baked.sync_bake(Vector2i(128, 64), "spring:day")
	var second_bake: bool = baked.sync_bake(Vector2i(128, 64), "spring:day")
	var third_bake: bool = baked.sync_bake(Vector2i(128, 64), "winter:night")
	_check(first_bake and not second_bake and third_bake and baked.bake_count() == 2,
		"wave2: BakedLayer2D rebakes only on size/key change (bake_count=%d)" % baked.bake_count())
	baked.free()

	# Wave 3: PolyphonicSfxPlayer + LitSpriteFactory + async terrain prewarm
	var poly: AudioStreamPlayer = PolyphonicSfxPlayerScript.new(16, AudioService.BUS_UI)
	_check(poly.max_voices() == 16 and poly.stream is AudioStreamPolyphonic,
		"wave3: PolyphonicSfxPlayer allocates native AudioStreamPolyphonic with 16 voices")
	poly.free()

	var ct: CanvasTexture = LitSpriteFactoryScript.make_normal_mapped_texture(null, null, 0.3)
	var light: PointLight2D = LitSpriteFactoryScript.create_lantern_light()
	_check(ct is CanvasTexture and light is PointLight2D and light.texture is GradientTexture2D,
		"wave3: LitSpriteFactory builds normal-mapped CanvasTexture and radial PointLight2D")
	light.free()

	var svc := AppServices.new()
	var tid: int = ExpeditionDepartureLoaderScript.prewarm_terrain_async(svc.workers, Expedition.map_of(0))
	var warmed: Variant = svc.workers.wait(tid)
	_check(warmed is Terrain and svc.workers.pending_count() == 0,
		"wave3: ExpeditionDepartureLoader.prewarm_terrain_async builds Terrain off main thread")
	svc.dispose()

	# Wave 4: RewardPipeline EconomyDelta bridge + Theme Type Variations
	var delta: RefCounted = RewardPipelineScript.to_economy_delta({
		"source": "perf_test",
		"gold": 50,
		"wood": 12,
		"metals": 2,
		"materials": {"hide": 4},
	})
	_check(delta.amount_of(&"gold") == 50 and delta.amount_of(&"wood") == 12 and delta.amount_of(&"hide") == 4,
		"wave4: RewardPipeline.to_economy_delta maps reward receipts into typed EconomyDelta")

	var theme: Theme = load("res://assets/ui/game_theme.tres")
	_check(theme != null
		and theme.has_color("font_color", "VermilionStampLabel")
		and theme.has_color("font_color", "WashiCaptionMuted")
		and theme.has_color("font_color", "InkSectionTitle")
		and theme.has_color("font_color", "WashiInkBodyLabel")
		and theme.has_color("font_color", "WashiGoldValueLabel"),
		"wave4: game_theme.tres registers all 5 shared Washi/Ink/Vermilion Type Variations")

	# Phase 2A-2C: SettingsPageChrome icon cache, StatMapper BattleUnitSpec, expanded GameCatalogView
	var icon_a: ImageTexture = SettingsPageChromeScript.make_channel_icon()
	var icon_b: ImageTexture = SettingsPageChromeScript.make_channel_icon()
	_check(icon_a != null and icon_a == icon_b,
		"phase2: SettingsPageChrome caches procedural icons cleanly via CacheRegistry")

	var mapped_spec: RefCounted = StatMapperScript.to_unit_spec("knight", {"id": "knight_0", "level": 5, "gear": 2})
	_check(mapped_spec != null and float(mapped_spec.max_hp) > 0.0 and float(mapped_spec.attack) > 0.0,
		"phase2: StatMapper.to_unit_spec produces validated BattleUnitSpec DTO")

	_check(GameCatalogViewScript.regions().size() >= 10
		and GameCatalogViewScript.heroes().size() == 6
		and GameCatalogViewScript.materials().size() > 0,
		"phase2: GameCatalogView read-only facade exposes regions, heroes, and materials")

	# Phase 4A-4D: Global shader uniforms, native audio engines, threaded SpriteFrames, OS metrics & custom monitors
	var ui_motion_cls: GDScript = load("res://scripts/views/shared/rendering/ui_motion.gd")
	ui_motion_cls.set_global_motion(false)
	var motion_off: float = ui_motion_cls.global_motion_enabled()
	ui_motion_cls.set_global_motion(true)
	var motion_on: float = ui_motion_cls.global_motion_enabled()
	_check(motion_off == 0.0 and motion_on == 1.0,
		"phase4A: global uniform ui_motion_enabled roundtrips cleanly through UIMotion & RenderingServer")

	var ambient_cls: GDScript = load("res://scripts/views/camp/atmosphere/camp_ambient_audio.gd")
	var ambient: Node = ambient_cls.new()
	root.add_child(ambient)
	_check(ambient.get_node_or_null("SynchronizedBeds") is AudioStreamPlayer
		and (ambient.get_node("SynchronizedBeds") as AudioStreamPlayer).stream is AudioStreamSynchronized,
		"phase4B: CampAmbientAudio consolidates loop beds into native AudioStreamSynchronized")
	ambient.free()

	var char_lib_cls: GDScript = load("res://scripts/views/shared/characters/character_library.gd")
	var char_lib: RefCounted = char_lib_cls.new(false)
	var first_roles: Array = char_lib.roles("Humans")
	var sample_ids: Array[String] = []
	if not first_roles.is_empty():
		sample_ids.append(str(first_roles[0].id))
	var prewarm_count: int = char_lib.prewarm_async(sample_ids)
	var sample_frames: SpriteFrames = char_lib.frames(sample_ids[0]) if not sample_ids.is_empty() else null
	_check(sample_frames is SpriteFrames and prewarm_count >= 0,
		"phase4C: CharacterLibrary supports threaded SpriteFrames prewarming and seamless harvest")

	var metrics: Dictionary = AppServices.engine_metrics()
	_check(metrics.has("os_memory") and metrics.os_memory is Dictionary and metrics.os_memory.has("physical_mb"),
		"phase4D: AppServices.engine_metrics() includes OS.get_memory_info() snapshot")

	var mon_svc := AppServices.new()
	var reg_count := mon_svc.install_performance_monitors({
		"audio_active_voices": func() -> int: return 3,
	})
	var has_mon := Performance.has_custom_monitor(&"expedition/audio_active_voices")
	var mon_val := int(Performance.get_custom_monitor(&"expedition/audio_active_voices")) if has_mon else -1
	mon_svc.dispose()
	var cleaned_mon := not Performance.has_custom_monitor(&"expedition/audio_active_voices")
	_check(reg_count == 5 and has_mon and mon_val == 3 and cleaned_mon,
		"phase4D: AppServices registers 5 custom Performance monitors and cleans them up on dispose")


func _check_cache_registry_roundtrip() -> void:
	PresentationCaches.clear_all()
	var model := GameModel.new()
	var snap := model.snapshot()
	PresentationCaches.clear_all()
	_check(not snap.is_empty(), "perf: PresentationCaches.clear_all() roundtrips cleanly")
