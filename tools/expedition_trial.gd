extends SceneTree
## Isolated editor-only launcher. The normal game never loads these test shortcuts.

const CLASS_MODEL := preload("res://scripts/models/roster/five_class_model.gd")
const COPY := preload("res://scripts/contracts/copy_format.gd")
const KEYS := {&"trial_hour": KEY_F6, &"trial_day": KEY_F7, &"trial_month": KEY_F8}
const HOURS := {&"trial_hour": 1, &"trial_day": 10, &"trial_month": 300}


func _initialize() -> void:
	var core := OS.get_environment("DUELIST_BATTLE_CORE")
	var directory := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if not OS.has_feature("editor") or OS.get_environment("DUELIST_BATTLE_TEST") != "1" \
			or core not in ["v2", "legacy"] or not directory.contains("/duelist-expedition-stage51/" + core + "/"):
		push_error("Run tools/launch-expedition-test.cmd with an isolated test profile.")
		quit(1)
		return
	call_deferred("_open_trial", core)


func _open_trial(core: String) -> void:
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		quit(1)
		return
	await scene_changed
	if current_scene.controller.saves.path != "user://battle_test_%s.json" % core:
		quit(1)
		return
	for action: StringName in KEYS:
		var event := InputEventKey.new()
		event.keycode = KEYS[action]
		if not InputMap.has_action(action): InputMap.add_action(action)
		InputMap.action_add_event(action, event)
	var window: Window = current_scene.view.management_window
	window.window_input.connect(_on_input.bind(window))


func _on_input(event: InputEvent, window: Window) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.get_modifiers_mask() != 0: return
	var router: InputRouter = current_scene.services.input
	if router.is_text_input_focused(window) or current_scene.view.has_active_dialog(): return
	for action: StringName in KEYS:
		if not router.match_action(event, action): continue
		window.set_input_as_handled()
		var controller: RefCounted = current_scene.controller
		if not controller.saves.writable or not controller.model.state.has("five_class"):
			controller.view.show_message(GameText.five_class("trial.unavailable"))
			return
		var hours := int(HOURS[action])
		var result := advance(controller.model, hours)
		var gains := {"gold": result.gold, "wood": result.wood}
		gains[controller.model.state.five_class.gather] = result.gathered
		var xp := GameText.five_class("trial.xp") % int(result.xp) if result.xp > 0 else GameText.five_class("trial.first")
		controller.view.show_message(GameText.five_class("trial.receipt") % [hours, COPY.resource_bundle(gains), xp])
		return


## Keep real calendar, daily budgets, repeat counts, stage clears and last_seen untouched.
static func advance(model: CLASS_MODEL, hours: int) -> Dictionary:
	if not HOURS.values().has(hours) or not model.state.has("five_class"): return {}
	model.begin_change_batch()
	var gains := model._credit_production(hours * 3600.0)
	model.notify_changed()
	model.end_change_batch()
	return gains
