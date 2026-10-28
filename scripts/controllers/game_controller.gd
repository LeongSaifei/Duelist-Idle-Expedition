extends RefCounted
## Coordinates injected gameplay, view and storage; owns no gameplay formulas.
const Actions = preload("res://scripts/controllers/game_actions.gd")
signal exit_requested
signal session_reset
var model: RefCounted
var saves: RefCounted
var preferences: RefCounted
var actions: RefCounted
var view: Control
var offline_reward := {}
var save_clock := 0.0
var restoring_preferences := false

func _init(gameplay: RefCounted, storage: RefCounted, display_storage: RefCounted) -> void:
	model = gameplay
	saves = storage
	preferences = display_storage
	actions = Actions.new(model)

func load_progress() -> void:
	var restored: Dictionary = saves.read()
	if not restored.is_empty():
		model.restore_state(restored)
		offline_reward = model.apply_offline(int(Time.get_unix_time_from_system()))

func attach_view(value: Control, load_preferences := true) -> void:
	if is_instance_valid(view):
		dispose()
	view = value
	if view.has_method("reset_achievement_notifications"):
		view.reset_achievement_notifications()
	view.action_requested.connect(request_action)
	view.save_requested.connect(save.bind(true))
	view.new_game_requested.connect(new_game)
	view.restore_requested.connect(restore_backup)
	view.quit_requested.connect(request_quit)
	view.preferences_changed.connect(save_preferences)
	view.economy_test_requested.connect(set_economy_test)
	model.changed.connect(refresh)
	model.message.connect(view.show_message)
	view.offline_reward = offline_reward.duplicate(true)
	# 只有真的存在重置备份时才让"恢复"按钮亮起来，免得玩家点了才被告知没有备份。
	view.restore_available = not saves.latest_reset_backup().is_empty()
	if load_preferences:
		restoring_preferences = true
		view.apply_preferences(preferences.read())
		restoring_preferences = false
	refresh()
	view.show_message("点击营地设施进行管理；从远征入口准备出发。")
	if not saves.warning.is_empty():
		view.show_message(saves.warning)
	elif int(offline_reward.get("seconds", 0)) >= 60:
		view.show_offline()

func refresh() -> void:
	if is_instance_valid(view):
		view.render(model.snapshot())
		view.update_progress(model.progress())


## 经济测试开关。**不写存档**：它是一场测试的旁路，不该跟着进度留下来。
## 关掉进程再打开就是关闭状态，这样"测试时把资源刷满"不会污染正式存档的读数。
func set_economy_test(enabled: bool) -> void:
	model.set_test_mode(enabled)
	refresh()

func request_action(action: String, id: String) -> void:
	if view.has_active_dialog():
		return
	if action == "party":
		var available: Dictionary = actions.availability(action, id)
		if not available.ok:
			view.show_message(available.reason)
			return
		view.show_modal("调整队伍配置？", "保存成员配置，不会开始远征。远征队伍需在准备流程中另行选择。", "确认调整", perform.bind(action, id), true)
	else:
		perform(action, id)

func perform(action: String, id: String) -> Dictionary:
	# Revalidate at execution, including after confirmation dialogs.
	var result: Dictionary = actions.perform(action, id)
	if result.ok:
		save(false)
	else:
		view.show_message(result.reason)
	refresh()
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
	var result: Error = saves.write(model.export_state())
	var status := "保存失败 · 请检查磁盘或存档版本" if result != OK else "已保存 " + Time.get_time_string_from_system()
	if explicit:
		if result == OK:
			view.show_message("旅团进度已保存。")
		else:
			view.show_message(saves.warning if not saves.writable else "保存失败，当前进度仍在内存中。错误码：%d" % result)
	view.set_save_status(status, result != OK)
	return result == OK

func new_game() -> void:
	var initial: Dictionary = model.initial_state()
	var result: Error = saves.replace_with_backup(model.export_state(), initial)
	if result != OK:
		view.show_message(saves.warning)
		return
	if view.has_method("reset_achievement_notifications"):
		view.reset_achievement_notifications()
	model.restore_state(initial)
	offline_reward = {}
	session_reset.emit()
	view.restore_available = true
	refresh()
	view.reset_session()
	view.show_message("新旅团已建立，等待远征准备。旧进度已独立备份，可从设置里的「恢复重置前的进度」取回。")


## 恢复最近一次重置前的进度。失败时什么都不改——恢复本身不该变成第二次事故。
func restore_backup() -> void:
	var result: Dictionary = saves.restore_latest()
	if not bool(result.ok):
		view.show_message(String(result.reason))
		return
	if view.has_method("reset_achievement_notifications"):
		view.reset_achievement_notifications()
	model.restore_state(result.state)
	offline_reward = {}
	session_reset.emit()
	view.restore_available = not saves.latest_reset_backup().is_empty()
	refresh()
	view.reset_session()
	view.show_message("已恢复重置前的进度（备份 %s）。" % String(result.file).get_file())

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
			[view.economy_test_requested, set_economy_test]]:
			if pair[0].is_connected(pair[1]):
				pair[0].disconnect(pair[1])
	view = null
