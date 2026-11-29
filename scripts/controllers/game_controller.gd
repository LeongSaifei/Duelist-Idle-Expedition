extends RefCounted
## Coordinates injected gameplay, view and storage; owns no gameplay formulas.
const GameModelScript = preload("res://scripts/models/game_model.gd")
const Actions = preload("res://scripts/controllers/game_actions.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
signal exit_requested
signal session_reset
var model: RefCounted
var saves: RefCounted
var preferences: RefCounted
var actions: RefCounted
var services: AppServices
var _injected_services: AppServices
var view: Control
var offline_reward := {}
const SAVE_DELAY := 1.5
const SAVE_MAX_WAIT := 10.0
var _save_dirty := false
var _save_delay := 0.0
var _save_deadline := 0.0
var restoring_preferences := false
var _action_depth := 0
var _refresh_pending := false
## 读档时洗过脏档的话，留一句话给界面（attach_view 时播出去）。
var pollution_notice := ""

func _init(gameplay: RefCounted, storage: RefCounted, display_storage: RefCounted, app_services: AppServices = null) -> void:
	model = gameplay
	saves = storage
	preferences = display_storage
	_injected_services = app_services
	services = app_services
	actions = Actions.new(model)

func load_progress() -> void:
	var restored: Dictionary = saves.read()
	if not restored.is_empty():
		model.restore_state(restored)
		# 旧版本在测试期间照常写盘，存档里可能躺着 9.99 亿金币。
		# 那种档不洗回来，玩家会一直卡在"钱花不完、关掉测试也没变化"的状态里 ——
		# 因为关闭测试是把这份脏档还原成它自己。
		# 读档时顺手修，并且立刻落盘，免得下次打开又是一遍。
		var fixed: Dictionary = model.ledger.repair_pollution(model) if "ledger" in model and model.ledger != null else {}
		if not fixed.is_empty():
			saves.write(model.export_state())
			pollution_notice = (GameText.interface("game_controller.load_progress.pollution_notice") % [
				_grouped(int(fixed.get("gold", 0))), _grouped(int(fixed.get("wood", 0))),
				_grouped(int(model.state.gold)), _grouped(int(model.state.wood))])
		offline_reward = model.apply_offline(int(Time.get_unix_time_from_system()))
		if int(offline_reward.get("seconds", 0)) > 0:
			_queue_save()


## 千分位。统一委托 CopyFormat，只在给玩家看的文案里用，数值本身不经过它。
func _grouped(value: int) -> String:
	return CopyFormat.amount_exact(value, true)

func attach_view(value: Control, load_preferences := true) -> void:
	if is_instance_valid(view):
		dispose()
	view = value
	services = _injected_services if _injected_services != null else AppServices.of(view)
	if services != null and view.has_method("bind_services"):
		view.bind_services(services)
	view.action_requested.connect(request_action)
	view.save_requested.connect(save.bind(true))
	view.new_game_requested.connect(new_game)
	view.restore_requested.connect(restore_backup)
	view.quit_requested.connect(request_quit)
	view.preferences_changed.connect(save_preferences)
	view.economy_test_requested.connect(set_economy_test)
	view.economy_repair_requested.connect(repair_test_pollution)
	if view.has_signal("export_save_requested"):
		view.export_save_requested.connect(export_save_to_path)
	if view.has_signal("import_save_requested"):
		view.import_save_requested.connect(import_save_from_path)
	if services != null and model.has_method("set_climate_blessing"):
		services.bus.environment_changed.connect(_on_environment_changed)
		_on_environment_changed(services.bus.last_environment)
	model.changed.connect(_on_model_changed)
	model.message.connect(view.show_message)
	view.offline_reward = offline_reward.duplicate(true)
	# 只有真的存在重置备份时才让"恢复"按钮亮起来，免得玩家点了才被告知没有备份。
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	if load_preferences:
		restoring_preferences = true
		var stored: Dictionary = preferences.read()
		view.apply_preferences(stored)
		restoring_preferences = false
		# Anchor the first camp date even if the player never edits a setting.
		if not stored.has("camp_environment"):
			save_preferences(view.get_preferences())
	refresh()
	view.show_message(GameText.interface("game_controller.attach_view"))
	if not saves.warning.is_empty():
		view.show_message(saves.warning)
	elif int(offline_reward.get("seconds", 0)) >= 60:
		view.show_offline()
	# 洗过脏档要说出来：玩家刚看到过 9.99 亿，突然变成几十，必须知道发生了什么。
	if not pollution_notice.is_empty():
		view.show_message(pollution_notice)
		pollution_notice = ""

func _on_environment_changed(env: Dictionary) -> void:
	var ctx: Dictionary = env.get("calendar_context", {})
	if ctx.is_empty():
		return
	var blessing: Dictionary = ctx.get("blessing", {})
	var prev_discount: float = model.recruit_discount_rate() if model.has_method("recruit_discount_rate") else 0.0
	var prev_occasion := String(model.camp_calendar_context.get("occasion_id", "")) if "camp_calendar_context" in model else ""
	model.set_climate_blessing(blessing)
	if model.has_method("set_camp_calendar_context"):
		var calendar := ctx.duplicate()
		if int(calendar.day) < 1:
			calendar.day = model.journey_day()
		model.set_camp_calendar_context(calendar)
	var next_discount: float = model.recruit_discount_rate() if model.has_method("recruit_discount_rate") else 0.0
	var next_occasion := String(model.camp_calendar_context.get("occasion_id", "")) if "camp_calendar_context" in model else ""
	if not is_equal_approx(prev_discount, next_discount) or prev_occasion != next_occasion:
		refresh()


func _on_model_changed() -> void:
	if _action_depth == 0:
		_queue_save()
	refresh()


func refresh() -> void:
	if _action_depth > 0:
		_refresh_pending = true
		return
	_refresh_pending = false
	if is_instance_valid(view):
		var snapshot: Dictionary = model.snapshot()
		# Other model scripts can supply projections outside the standard domains.
		if model.get_script() == GameModelScript and view.has_method("render_model_snapshot"):
			view.render_model_snapshot(snapshot, model.snapshot_revisions())
		else:
			view.render(snapshot)
		view.update_progress(model.progress())


func _is_economy_test_active() -> bool:
	return "ledger" in model and model.ledger != null and bool(model.ledger.test_mode)


## 经济测试开关。**不写存档**：它是一场测试的旁路，不该跟着进度留下来。
## 关掉进程再打开就是关闭状态，这样"测试时把资源刷满"不会污染正式存档的读数。
func set_economy_test(enabled: bool) -> void:
	if "ledger" in model and model.ledger != null:
		model.ledger.set_test_mode(model, enabled)
	refresh()

func request_action(action: String, id: String) -> void:
	if view.has_active_dialog():
		return
	perform(action, id)

func perform(action: String, id: String) -> Dictionary:
	# Revalidate every command at execution, including immediate drag/drop changes.
	_action_depth += 1
	var result: Dictionary = actions.perform(action, id)
	_action_depth -= 1
	# A changed signal used to present the state before saving. Keep that order,
	# but render the completed command only once, including nested changes.
	var refreshed := _action_depth == 0 and _refresh_pending
	if refreshed:
		refresh()
	if result.ok:
		_queue_save(true)
	else:
		view.show_message(result.reason)
	if not refreshed:
		refresh()
	if result.ok and is_instance_valid(view) and view.has_method("play_action_success"):
		view.play_action_success(action, id)
	if result.ok and action == "npc_interact":
		if services != null and services.bus != null:
			services.bus.emit_npc_feedback(result)
		if is_instance_valid(view) and view.has_method("show_npc_interaction_result"):
			view.show_npc_interaction_result(result)
	return result

func tick(delta: float) -> void:
	view.tick_display(delta)
	model.tick(delta)
	view.update_progress(model.progress())
	if not _save_dirty or _is_economy_test_active():
		return
	_save_delay -= delta
	_save_deadline -= delta
	if _save_delay <= 0.000001 or _save_deadline <= 0.000001:
		save(false)


func _queue_save(debounce := false) -> void:
	if _is_economy_test_active():
		return
	if not _save_dirty:
		_save_dirty = true
		_save_delay = SAVE_DELAY
		_save_deadline = SAVE_MAX_WAIT
	elif debounce:
		_save_delay = SAVE_DELAY


func _clear_pending_save() -> void:
	_save_dirty = false
	_save_delay = 0.0
	_save_deadline = 0.0


func flush_pending_save() -> void:
	if _save_dirty and not _is_economy_test_active() and is_instance_valid(view):
		save(false)


func save(explicit: bool) -> bool:
	if _is_economy_test_active():
		if explicit:
			view.show_message(GameText.interface("game_controller.save"))
		view.set_save_status(GameText.interface("game_controller.save_2"), false)
		return false
	var result: Error = saves.write(model.export_state())
	if result == OK:
		_clear_pending_save()
	else:
		_save_dirty = true
		_save_delay = SAVE_MAX_WAIT
		_save_deadline = SAVE_MAX_WAIT
	if result != OK and services != null:
		var phase := String(saves.get("last_write_phase")) if "last_write_phase" in saves else ""
		services.logger.warn(&"save", "Save write failed", {"error": int(result), "manual": explicit, "phase": phase})
	var status := GameText.interface("game_controller.save.status") if result != OK else GameText.interface("game_controller.save_3") + Time.get_time_string_from_system()
	if explicit:
		if result == OK:
			view.show_message(GameText.interface("game_controller.save_4"))
		else:
			view.show_message(saves.warning if not saves.writable else GameText.interface("game_controller.save_5") % result)
	view.set_save_status(status, result != OK)
	return result == OK

func repair_test_pollution() -> void:
	if not ("ledger" in model and model.ledger != null):
		view.show_message(GameText.interface("game_controller.repair_test_pollution"))
		return
	if _is_economy_test_active():
		view.show_message(GameText.interface("game_controller.repair_test_pollution_2"))
		return
	var fixed: Dictionary = model.ledger.repair_pollution(model)
	if fixed.is_empty():
		view.show_message(GameText.interface("game_controller.repair_test_pollution_3"))
		return
	var saved := save(false)
	view.show_message(GameText.interface("game_controller.repair_test_pollution_4") % [
		_grouped(int(fixed.get("gold", 0))), _grouped(int(fixed.get("wood", 0))),
		int(fixed.get("materials", 0)), int(fixed.get("dropped", 0)),
		_grouped(int(model.state.gold)), _grouped(int(model.state.wood)),
		GameText.interface("game_controller.repair_test_pollution_5") if saved else GameText.interface("game_controller.repair_test_pollution_6")])
	refresh()


func new_game() -> void:
	if _is_economy_test_active():
		set_economy_test(false)
	var initial: Dictionary = model.initial_state()
	var result: Error = saves.replace_with_backup(model.export_state(), initial)
	if result != OK:
		view.show_message(saves.warning)
		return
	model.restore_state(initial)
	_clear_pending_save()
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = true
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message(GameText.interface("game_controller.new_game"))


## 恢复最近一次重置前的进度。失败时什么都不改——恢复本身不该变成第二次事故。
func restore_backup() -> void:
	var result: Dictionary = saves.restore_latest()
	if not bool(result.ok):
		view.show_message(String(result.reason))
		return
	model.restore_state(result.state)
	_clear_pending_save()
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message(GameText.interface("game_controller.restore_backup") % String(result.file).get_file())


## 导出当前正式进度为独立 JSON 文件（测试模式下阻止导出，避免导出污染数据）。
func export_save_to_path(dest_path: String) -> bool:
	if _is_economy_test_active():
		view.show_message(GameText.interface("game_controller.export_save_to_path"))
		return false
	if not saves.has_method("export_to_file"):
		view.show_message(GameText.interface("game_controller.export_save_to_path_2"))
		return false
	var err: Error = saves.export_to_file(model.export_state(), dest_path)
	if err == OK:
		view.show_message(GameText.interface("game_controller.export_save_to_path_3") % dest_path.get_file())
		return true
	view.show_message(GameText.interface("game_controller.export_save_to_path_4") % err)
	return false


## 从外部 JSON 文件导入存档：覆盖前自动将当前进度留存为重置备份，校验失败则完全不动当前进度。
func import_save_from_path(src_path: String) -> bool:
	if not saves.has_method("import_from_file"):
		view.show_message(GameText.interface("game_controller.import_save_from_path"))
		return false
	if _is_economy_test_active():
		set_economy_test(false)
	var result: Dictionary = saves.import_from_file(src_path, model.export_state())
	if not bool(result.ok):
		view.show_message(String(result.reason))
		return false
	model.restore_state(result.state)
	_clear_pending_save()
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message(GameText.interface("game_controller.import_save_from_path_2") % src_path.get_file())
	return true

func save_preferences(values: Dictionary) -> void:
	if not restoring_preferences and preferences.write(values) != OK:
		view.show_message(GameText.interface("game_controller.save_preferences"))

func request_quit() -> void:
	if view.has_active_dialog():
		view.focus_dialog()
		return
	save_preferences(view.get_preferences())
	if save(false):
		exit_requested.emit()
	else:
		view.show_modal(GameText.interface("game_controller.request_quit"), GameText.interface("game_controller.request_quit_2"), GameText.interface("game_controller.request_quit_3"), func(): exit_requested.emit(), true)

func dispose() -> void:
	if services != null and services.bus.environment_changed.is_connected(_on_environment_changed):
		services.bus.environment_changed.disconnect(_on_environment_changed)
	if model.changed.is_connected(_on_model_changed):
		model.changed.disconnect(_on_model_changed)
	if is_instance_valid(view):
		if model.message.is_connected(view.show_message):
			model.message.disconnect(view.show_message)
		for pair in [[view.action_requested, request_action], [view.save_requested, save.bind(true)],
			[view.new_game_requested, new_game], [view.restore_requested, restore_backup],
			[view.quit_requested, request_quit],
			[view.preferences_changed, save_preferences],
			[view.economy_test_requested, set_economy_test],
			[view.economy_repair_requested, repair_test_pollution]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
		if view.has_signal("export_save_requested") and view.export_save_requested.is_connected(export_save_to_path):
			view.export_save_requested.disconnect(export_save_to_path)
		if view.has_signal("import_save_requested") and view.import_save_requested.is_connected(import_save_from_path):
			view.import_save_requested.disconnect(import_save_from_path)
	view = null
