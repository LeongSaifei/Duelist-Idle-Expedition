class_name AppServices
extends RefCounted
## Explicit, non-Autoload service container assembled at the composition root (main.gd).
## Supports tree-scoped lookup via AppServices.of(node) and stackable test scopes so
## headless unit tests stay 100% isolated without global singleton leaks.

const META_KEY := &"app_services"

var bus: AppEventBus
var audio: AudioService
var input: InputRouter
var pages: PageRegistry
var actions: ActionRegistry
var notifications: NotificationService
var logger: GameLogger
var workers: WorkerService
var _engine_logger_bridge: EngineLoggerBridge
var _custom_monitors: Array[StringName] = []
var _last_snapshot_ms: float = 0.0

static var _test_scopes: Array[AppServices] = []


func _init() -> void:
	bus = AppEventBus.new()
	audio = AudioService.new(bus)
	input = InputRouter.new()
	pages = PageRegistry.new(bus)
	actions = ActionRegistry.new(bus)
	notifications = NotificationService.new(bus)
	logger = GameLogger.new(bus)
	workers = WorkerService.new(logger)


func attach_engine_logger() -> bool:
	if _engine_logger_bridge == null:
		_engine_logger_bridge = EngineLoggerBridge.new(logger)
	return _engine_logger_bridge.attach()


func detach_engine_logger() -> void:
	if _engine_logger_bridge != null:
		_engine_logger_bridge.detach()
		_engine_logger_bridge = null


func enable_session_logging(dir_path := "user://logs") -> Error:
	if logger == null:
		return ERR_UNAVAILABLE
	var err := logger.enable_file_logging(dir_path)
	if err == OK:
		var dump_path := dir_path.path_join("last_error_bundle.json")
		logger.auto_error_callback = func(trigger_entry: Dictionary) -> void:
			export_diagnostic_bundle(dump_path, {"trigger": "auto_error", "error_event": trigger_entry})
	return err


static func install(root_node: Node, services: AppServices) -> void:
	if is_instance_valid(root_node):
		root_node.set_meta(META_KEY, services)


static func uninstall(root_node: Node) -> void:
	if is_instance_valid(root_node) and root_node.has_meta(META_KEY):
		root_node.remove_meta(META_KEY)


static func push_test_scope(services: AppServices) -> void:
	_test_scopes.append(services)


static func pop_test_scope() -> void:
	if not _test_scopes.is_empty():
		_test_scopes.pop_back()


static func of(node: Node = null) -> AppServices:
	var cursor := node
	while is_instance_valid(cursor):
		if cursor.has_meta(META_KEY):
			var found: Variant = cursor.get_meta(META_KEY)
			if found is AppServices:
				return found
		cursor = cursor.get_parent()
	if not _test_scopes.is_empty():
		return _test_scopes[_test_scopes.size() - 1]
	return null


static func engine_metrics() -> Dictionary:
	var raw_mem: Dictionary = OS.get_memory_info()
	var os_mem := {
		"physical_mb": snappedf(float(raw_mem.get("physical", 0)) / 1048576.0, 0.1),
		"free_mb": snappedf(float(raw_mem.get("free", 0)) / 1048576.0, 0.1),
		"available_mb": snappedf(float(raw_mem.get("available", 0)) / 1048576.0, 0.1),
		"stack_mb": snappedf(float(raw_mem.get("stack", 0)) / 1048576.0, 0.01),
	}
	return {
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.01),
		"draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"video_mem_mb": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01),
		"static_mem_mb": snappedf(float(OS.get_static_memory_usage()) / 1048576.0, 0.01),
		"os_memory": os_mem,
		"object_count": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"orphan_node_count": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"low_processor_mode": OS.low_processor_usage_mode,
	}


func record_snapshot_ms(ms: float) -> void:
	_last_snapshot_ms = maxf(0.0, ms)


func install_performance_monitors(providers: Dictionary = {}) -> int:
	uninstall_performance_monitors()
	var cache_reg := preload("res://scripts/services/cache_registry.gd")
	var specs: Dictionary = {
		&"expedition/snapshot_last_ms": providers.get("snapshot_ms", func() -> float: return _last_snapshot_ms),
		&"expedition/battle_buffer_depth": providers.get("battle_buffer_depth", func() -> int: return 0),
		&"expedition/cache_registries": func() -> int: return cache_reg.registered_count(),
		&"expedition/audio_active_voices": providers.get("audio_active_voices", func() -> int: return 0),
		&"expedition/recent_error_count": func() -> int: return logger.recent_errors(64).size() if logger != null else 0,
	}
	for monitor_id: StringName in specs.keys():
		if Performance.has_custom_monitor(monitor_id):
			Performance.remove_custom_monitor(monitor_id)
		var cb: Callable = specs[monitor_id]
		if cb.is_valid():
			Performance.add_custom_monitor(monitor_id, cb)
			_custom_monitors.append(monitor_id)
	return _custom_monitors.size()


func uninstall_performance_monitors() -> void:
	for monitor_id: StringName in _custom_monitors:
		if Performance.has_custom_monitor(monitor_id):
			Performance.remove_custom_monitor(monitor_id)
	_custom_monitors.clear()


func custom_monitor_ids() -> Array[StringName]:
	return _custom_monitors.duplicate()


func export_diagnostic_bundle(path: String, extra: Dictionary = {}) -> Error:
	if logger == null:
		return ERR_UNAVAILABLE
	var ctx := {
		"active_page": bus.last_page if bus != null else "",
		"motion_enabled": bus.last_motion_enabled if bus != null else true,
		"audio": audio.export_preferences() if audio != null else {},
		"audio_dsp": audio.dsp_state() if audio != null else {},
		"workers": workers.stats() if workers != null else {},
		"engine_metrics": engine_metrics(),
		"registered_pages": pages.keys() if pages != null else [],
		"action_domains": actions.registered_domains() if actions != null else {},
		"recent_notifications": notifications.history(24) if notifications != null else [],
		"engine_logger_attached": _engine_logger_bridge != null and _engine_logger_bridge.is_attached(),
		"save_version": preload("res://scripts/services/save_format.gd").CURRENT_VERSION,
	}
	ctx.merge(extra, true)
	return logger.export_diagnostic_json(path, ctx)


func dispose() -> void:
	uninstall_performance_monitors()
	detach_engine_logger()
	if workers != null:
		workers.dispose()
	if notifications != null:
		notifications.clear_presenters()
		notifications.clear_history()
	if logger != null:
		logger.dispose()
	if pages != null:
		pages.clear()
	if input != null:
		input.clear()
	if bus != null:
		bus.clear_all()
