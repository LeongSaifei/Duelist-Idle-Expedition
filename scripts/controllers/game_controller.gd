extends RefCounted
## Coordinates injected gameplay, view and storage; owns no gameplay formulas.
const Actions = preload("res://scripts/controllers/game_actions.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
signal exit_requested
signal session_reset
var model: RefCounted
var saves: RefCounted
var preferences: RefCounted
var actions: RefCounted
var services: AppServices
var view: Control
var offline_reward := {}
var save_clock := 0.0
var restoring_preferences := false
## 读档时洗过脏档的话，留一句话给界面（attach_view 时播出去）。
var pollution_notice := ""

func _init(gameplay: RefCounted, storage: RefCounted, display_storage: RefCounted, app_services: AppServices = null) -> void:
	model = gameplay
	saves = storage
	preferences = display_storage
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
			pollution_notice = ("检测到存档残留经济测试的补给库存（金币 %s · 木材 %s），已扣回测试补给并重算成就。现在是 金币 %s · 木材 %s。" % [
				_grouped(int(fixed.get("gold", 0))), _grouped(int(fixed.get("wood", 0))),
				_grouped(int(model.state.gold)), _grouped(int(model.state.wood))])
		offline_reward = model.apply_offline(int(Time.get_unix_time_from_system()))


## 千分位。统一委托 CopyFormat，只在给玩家看的文案里用，数值本身不经过它。
func _grouped(value: int) -> String:
	return CopyFormat.amount_exact(value, true)

func attach_view(value: Control, load_preferences := true) -> void:
	if is_instance_valid(view):
		dispose()
	view = value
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
	if view.get("camp_dock") != null and model.has_method("set_climate_blessing"):
		var sync_blessing := func(_arg = null):
			if is_instance_valid(view) and view.get("camp_dock") != null:
				var prev_disc: float = float(model.recruit_discount_rate()) if model.has_method("recruit_discount_rate") else 0.0
				var prev_oc := String(model.camp_calendar_context.get("occasion_id", "")) if "camp_calendar_context" in model else ""
				model.set_climate_blessing(view.camp_dock.climate_blessing)
				if model.has_method("set_camp_calendar_context") and view.camp_dock.get("conditions") is Dictionary:
					var cond: Dictionary = view.camp_dock.conditions
					var ctx := {
						"day": int(cond.get("day", model.journey_day())),
						"festival_id": String(cond.get("festival_id", "")),
						"special_event_id": String(cond.get("special_event_id", "")),
						"occasion_id": String(cond.get("occasion_id", "")),
						"occasion_name": String(cond.get("occasion_name", "")),
						"occasion_kind": String(cond.get("occasion_kind", "")),
						"blessing": view.camp_dock.climate_blessing.duplicate(true) if view.camp_dock.climate_blessing is Dictionary else {},
					}
					model.set_camp_calendar_context(ctx)
				var next_disc: float = float(model.recruit_discount_rate()) if model.has_method("recruit_discount_rate") else 0.0
				var next_oc := String(model.camp_calendar_context.get("occasion_id", "")) if "camp_calendar_context" in model else ""
				if not is_equal_approx(prev_disc, next_disc) or prev_oc != next_oc:
					refresh()
		view.camp_dock.environment_changed.connect(sync_blessing)
		view.camp_dock.clock_updated.connect(sync_blessing)
		sync_blessing.call()
	model.changed.connect(refresh)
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
	view.show_message("点击营地设施进行管理；从远征入口准备出发。")
	if not saves.warning.is_empty():
		view.show_message(saves.warning)
	elif int(offline_reward.get("seconds", 0)) >= 60:
		view.show_offline()
	# 洗过脏档要说出来：玩家刚看到过 9.99 亿，突然变成几十，必须知道发生了什么。
	if not pollution_notice.is_empty():
		view.show_message(pollution_notice)
		pollution_notice = ""

func refresh() -> void:
	if is_instance_valid(view):
		view.render(model.snapshot())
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
	var result: Dictionary = actions.perform(action, id)
	if result.ok:
		save(false)
	else:
		view.show_message(result.reason)
	refresh()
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
	save_clock += delta
	if save_clock >= 10.0:
		save_clock = 0.0
		save(false)

func save(explicit: bool) -> bool:
	if _is_economy_test_active():
		if explicit:
			view.show_message("经济测试期间不写存档；关闭测试后会恢复到开启前的进度。")
		view.set_save_status("经济测试中 · 不写存档", false)
		return false
	var result: Error = saves.write(model.export_state())
	var status := "保存失败 · 请检查磁盘或存档版本" if result != OK else "已保存 " + Time.get_time_string_from_system()
	if explicit:
		if result == OK:
			view.show_message("旅团进度已保存。")
		else:
			view.show_message(saves.warning if not saves.writable else "保存失败，当前进度仍在内存中。错误码：%d" % result)
	view.set_save_status(status, result != OK)
	return result == OK

func repair_test_pollution() -> void:
	if not ("ledger" in model and model.ledger != null):
		view.show_message("当前版本不支持清理测试补给。")
		return
	if _is_economy_test_active():
		view.show_message("先关闭经济测试再清理：测试开着的时候资源本来就是补满的。")
		return
	var fixed: Dictionary = model.ledger.repair_pollution(model)
	if fixed.is_empty():
		view.show_message("当前存档里没有测试补给的痕迹，不需要清理。")
		return
	var saved := save(false)
	view.show_message("已清理测试补给：金币 %s · 木材 %s，%d 项材料归零，%d 条成就不再成立。现在是 金币 %s · 木材 %s。%s" % [
		_grouped(int(fixed.get("gold", 0))), _grouped(int(fixed.get("wood", 0))),
		int(fixed.get("materials", 0)), int(fixed.get("dropped", 0)),
		_grouped(int(model.state.gold)), _grouped(int(model.state.wood)),
		"已写入存档。" if saved else "存档写入失败，本次运行仍然有效。"])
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
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = true
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message("新旅团已建立，等待远征准备。旧进度已独立备份，可从设置里的「恢复重置前的进度」取回。")


## 恢复最近一次重置前的进度。失败时什么都不改——恢复本身不该变成第二次事故。
func restore_backup() -> void:
	var result: Dictionary = saves.restore_latest()
	if not bool(result.ok):
		view.show_message(String(result.reason))
		return
	model.restore_state(result.state)
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message("已恢复重置前的进度（备份 %s）。" % String(result.file).get_file())


## 导出当前正式进度为独立 JSON 文件（测试模式下阻止导出，避免导出污染数据）。
func export_save_to_path(dest_path: String) -> bool:
	if _is_economy_test_active():
		view.show_message("经济测试期间不导出存档；请先关闭经济测试再导出正式进度。")
		return false
	if not saves.has_method("export_to_file"):
		view.show_message("当前存储后端不支持导出存档。")
		return false
	var err: Error = saves.export_to_file(model.export_state(), dest_path)
	if err == OK:
		view.show_message("已导出旅团存档至 %s。" % dest_path.get_file())
		return true
	view.show_message("导出存档失败（错误码 %d），请检查目标路径权限。" % err)
	return false


## 从外部 JSON 文件导入存档：覆盖前自动将当前进度留存为重置备份，校验失败则完全不动当前进度。
func import_save_from_path(src_path: String) -> bool:
	if not saves.has_method("import_from_file"):
		view.show_message("当前存储后端不支持导入存档。")
		return false
	if _is_economy_test_active():
		set_economy_test(false)
	var result: Dictionary = saves.import_from_file(src_path, model.export_state())
	if not bool(result.ok):
		view.show_message(String(result.reason))
		return false
	model.restore_state(result.state)
	offline_reward = {}
	if is_instance_valid(view) and view.has_method("prepare_session_reset"):
		view.prepare_session_reset()
	session_reset.emit()
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if "backup_info" in view and saves.has_method("latest_reset_backup_info"):
		view.backup_info = saves.latest_reset_backup_info()
	refresh()
	view.reset_session()
	view.show_message("已导入旅团存档（%s），原进度已自动留存为旧档备份。" % src_path.get_file())
	return true

func save_preferences(values: Dictionary) -> void:
	if not restoring_preferences and preferences.write(values) != OK:
		view.show_message("显示设置保存失败，本次运行仍然有效。")

func request_quit() -> void:
	if view.has_active_dialog():
		view.focus_dialog()
		return
	save_preferences(view.get_preferences())
	if save(false):
		exit_requested.emit()
	else:
		view.show_modal("保存失败，仍要退出？", "最新进度尚未写入磁盘。取消后可以重试保存。", "仍然退出", func(): exit_requested.emit(), true)

func dispose() -> void:
	if model.changed.is_connected(refresh):
		model.changed.disconnect(refresh)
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
