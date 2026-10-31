extends RefCounted
const Model = preload("res://scripts/models/game_model.gd")
const Actions = preload("res://scripts/controllers/game_actions.gd")
const Controller = preload("res://scripts/controllers/game_controller.gd")
const ExpeditionController = preload("res://scripts/controllers/expedition_controller.gd")
const ExpeditionPage = preload("res://scenes/ui/components/expedition_preparation.tscn")
const FloatingStatus = preload("res://scenes/ui/windows/floating_status.tscn")

class StubGameplay extends "res://scripts/contracts/gameplay_module.gd":
	var calls := 0
	func snapshot() -> Dictionary:
		return {"source": "teammate"}
	func availability(_action: String, _id := "") -> Dictionary:
		return {"ok": true, "reason": "", "cost": 777}
	func execute(_action: String, _id := "") -> Dictionary:
		calls += 1
		changed.emit()
		return {"ok": true, "reason": "", "cost": 777}
	func export_state() -> Dictionary:
		return {"calls": calls}
	func initial_state() -> Dictionary:
		return {"calls": 0}
	func restore_state(value: Dictionary) -> void:
		calls = value.calls

class StubStorage extends RefCounted:
	var writable := true
	var warning := ""
	var saved := {}
	var reset_backup := ""
	func write(value: Dictionary) -> Error:
		if not writable:
			return ERR_CANT_CREATE
		saved = value.duplicate(true)
		return OK
	func replace_with_backup(_previous: Dictionary, initial: Dictionary) -> Error:
		return write(initial)
	## 重置备份接口：桩里只需要回答"有没有备份可恢复"。
	func latest_reset_backup() -> String:
		return reset_backup
	func restore_latest() -> Dictionary:
		if reset_backup.is_empty():
			return {}
		return {"ok": true, "state": saved.duplicate(true)}

class StubView extends Control:
	signal action_requested(action: String, id: String)
	signal save_requested
	signal new_game_requested
	signal restore_requested
	signal quit_requested
	signal preferences_changed(values: Dictionary)
	signal economy_test_requested(enabled: bool)
	signal economy_repair_requested
	var modal := Control.new()
	var offline_reward := {}
	var received := {}
	var pending := Callable()
	var save_failed := false
	var restore_available := false
	func _init() -> void:
		modal.visible = false
		add_child(modal)
	func render(value: Dictionary) -> void:
		received = value
	func update_progress(_value: Dictionary) -> void:
		pass
	func show_message(_text: String) -> void:
		pass
	func set_save_status(_text: String, failed: bool) -> void:
		save_failed = failed
	func get_preferences() -> Dictionary:
		return {}
	func show_modal(_title: String, _body: String, _accept: String, callback: Callable, _cancel: bool) -> void:
		modal.visible = true
		pending = callback
	func has_active_dialog() -> bool:
		return modal.visible
	func focus_dialog() -> void:
		pass
	func reset_session() -> void:
		pass

class StubExpedition extends "res://scripts/contracts/expedition_module.gd":
	var starts := 0
	var resets := 0
	var selected := ""
	func is_available() -> bool:
		return true
	func preparation() -> Dictionary:
		return {"stage": "成员提供的关卡", "team": "队伍 A", "valid": true, "reason": "已准备"}
	func request_start() -> void:
		starts += 1
	func map_presentation() -> Dictionary:
		return {"texture": null, "locations": [
			{"id": "test-open", "label": "Test stage", "position": Vector2(0.25, 0.75), "available": true},
			{"id": "test-locked", "position": Vector2(0.8, 0.2), "available": false}], "selected_id": selected}
	func request_stage(id: String) -> void:
		selected = id
		var data := map_presentation()
		map_changed.emit(data.texture, data.locations, selected)
	func reset_session() -> void:
		resets += 1

func run(tree: SceneTree, check: Callable) -> void:
	_test_snapshots(check)
	_test_injection(check)
	_test_expedition(tree, check)

func _test_snapshots(check: Callable) -> void:
	var model := Model.new()
	var data := model.snapshot()
	data.members.knight.member.level = 999
	data.catalog[0].name = "edited"
	data.party.clear()
	check.call(model.member_by_id("knight").level == 1 and model.state.party.size() == 2 and model.snapshot().catalog[0].name != "edited", "view snapshots cannot mutate model state or configuration")
	var exported := model.export_state()
	exported.gold = 0
	check.call(model.state.gold == model.initial_state().gold, "save export cannot mutate live progression")
	var actions := Actions.new(model)
	check.call(actions.availability("upgrade", "knight").cost == model.availability("upgrade", "knight").cost, "action queries use gameplay module costs")
	model.state.gold = 0
	check.call(not actions.perform("upgrade", "knight").ok and model.member_by_id("knight").level == 1, "stale availability cannot bypass model validation")
	var saved := model.initial_state()
	model.begin_battle()
	model.restore_state(saved)
	saved.party.clear()
	check.call(not model.running and model.allies.is_empty() and model.state.party.size() == 2, "restoring state is isolated and never starts combat")

func _test_injection(check: Callable) -> void:
	var gameplay := StubGameplay.new()
	var storage := StubStorage.new()
	var view := StubView.new()
	var controller := Controller.new(gameplay, storage, StubStorage.new())
	controller.attach_view(view, false)
	check.call(view.received.source == "teammate" and controller.actions.availability("upgrade").cost == 777, "controller accepts an alternate gameplay module without prototype rules")
	view.action_requested.emit("upgrade", "custom-role")
	check.call(gameplay.calls == 1 and storage.saved.calls == 1, "view intention executes once through controller and persists the result")
	view.action_requested.emit("party", "custom-role")
	check.call(gameplay.calls == 2 and not view.pending.is_valid() and not view.modal.visible, "party command executes immediately without a confirmation dialog")
	check.call(storage.saved.calls == 2, "immediate party changes persist through the injected module")
	storage.writable = false
	var exits := [0]
	controller.exit_requested.connect(func(): exits[0] += 1)
	controller.request_quit()
	check.call(exits[0] == 0 and view.save_failed and view.pending.is_valid(), "save failure blocks exit and offers explicit confirmation")
	view.modal.visible = false
	view.pending = Callable()
	controller.new_game()
	check.call(gameplay.calls == 2, "failed reset keeps current gameplay state")
	storage.writable = true
	controller.new_game()
	check.call(gameplay.calls == 0 and storage.saved.calls == 0, "successful reset uses the module's initial state")
	controller.request_quit()
	check.call(exits[0] == 1, "successful save permits exit")
	controller.dispose()
	view.action_requested.emit("upgrade", "custom-role")
	check.call(gameplay.calls == 0 and gameplay.changed.get_connections().is_empty(), "controller disposal disconnects module and view")
	view.free()

func _test_expedition(tree: SceneTree, check: Callable) -> void:
	var page := ExpeditionPage.instantiate()
	var status := FloatingStatus.instantiate()
	tree.root.add_child(page)
	tree.root.add_child(status)
	var controller := ExpeditionController.new(page, status)
	check.call(page.start_button.disabled, "unbound expedition remains disabled")
	var first := StubExpedition.new()
	controller.bind_provider(first)
	controller.bind_provider(first)
	check.call(not page.start_button.disabled and page.stage_summary.text == "成员提供的关卡", "binding a provider displays its preparation without starting combat")
	check.call(page.map_view.markers.size() == 2 and page.map_view.markers[1].disabled, "map renders module locations and preserves locked-stage availability")
	page.map_view.markers[0].pressed.emit()
	check.call(first.selected == "test-open" and first.starts == 0 and page.map_view.markers[0].button_pressed, "choosing a map location reaches the provider and waits for its selection without starting combat")
	page.start_button.pressed.emit()
	page.start_button.pressed.emit()
	check.call(first.starts == 1 and page.start_button.disabled, "rebinding and repeated clicks cannot duplicate a start request")
	first.activity_changed.emit("进行中", "队友提供的进度", 0.25)
	check.call(status.progress.value == 25, "provider activity reaches the floating display")
	var second := StubExpedition.new()
	controller.bind_provider(second)
	first.map_changed.emit(null, [], "stale")
	check.call(page.map_view.markers.size() == 2 and page.map_view.selected_id.is_empty(), "replaced provider cannot overwrite the new module's map")
	first.preparation_changed.emit("过期结果", "过期队伍", true, "")
	first.activity_changed.emit("过期活动", "", 0.9)
	check.call(page.stage_summary.text == "成员提供的关卡" and status.activity.is_empty(), "replaced provider cannot overwrite current preparation or activity")
	controller.reset_session()
	check.call(second.resets == 1 and page.start_button.disabled, "new session resets the provider and invalidates preparation")
	controller.unbind_provider()
	check.call(page.map_view.markers.is_empty() and second.map_changed.get_connections().is_empty(), "detaching the provider clears map markers and disconnects map updates")
	check.call(page.stage_button.disabled and page.start_button.disabled and second.preparation_changed.get_connections().is_empty(), "detaching a provider disables entrances and disconnects callbacks")
	page.free()
	status.free()
