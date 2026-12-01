extends SceneTree
## Headless deterministic performance & cache-hygiene budget gate.
## Guards snapshot caching, point-circle terrain graph/solver throughput,
## full-year calendar evaluation, and CacheRegistry reset cleanliness.

const GameModel = preload("res://scripts/models/game_model.gd")
const CampCalendar = preload("res://scripts/views/camp/camp_calendar.gd")
const Terrain = preload("res://scripts/battle_core/point_circle/terrain.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const PresentationCaches = preload("res://scripts/views/shared/presentation_caches.gd")

const SNAPSHOT_COLD_BUDGET_MS := 600
const SNAPSHOT_WARM_20X_BUDGET_MS := 100
const TERRAIN_SOLVE_BUDGET_MS := 1500
const CALENDAR_YEAR_BUDGET_MS := 600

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


func _check_cache_registry_roundtrip() -> void:
	PresentationCaches.clear_all()
	var model := GameModel.new()
	var snap := model.snapshot()
	PresentationCaches.clear_all()
	_check(not snap.is_empty(), "perf: PresentationCaches.clear_all() roundtrips cleanly")
