extends SceneTree
## Isolated editor-only launcher. The normal game never loads these test shortcuts.

const CLASS_MODEL := preload("res://scripts/models/roster/five_class_model.gd")
const Provider := preload("res://scripts/models/expedition/expedition_provider.gd")
const KEYS := {&"trial_reset": KEY_F6, &"trial_slower": KEY_F7, &"trial_faster": KEY_F8}
const RATES := [1, 2, 5, 10, 30, 60, 300, 600, 3600]
const BATTLE_RATE := 10
const BATTLE_STEP := 0.05 # At 2x local playback this is six simulation frames.
var _index := 0
var _shown_rate := 1


func _initialize() -> void:
	var core := OS.get_environment("DUELIST_BATTLE_CORE")
	var directory := OS.get_user_data_dir().replace("\\", "/").to_lower()
	if not OS.has_feature("editor") or OS.get_environment("DUELIST_BATTLE_TEST") != "1" \
			or core not in ["v2", "legacy"] or not directory.contains("/duelist-expedition-stage51/" + core + "/"):
		push_error("Run launch-expedition-test.cmd with an isolated test profile.")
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
	root.window_input.connect(_on_input.bind(root))
	current_scene.controller.session_reset.connect(_reset_speed)
	process_frame.connect(_advance_frame)


func _reset_speed() -> void:
	_index = 0
	_shown_rate = 1


func _on_input(event: InputEvent, window: Window) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.get_modifiers_mask() != 0: return
	var router: InputRouter = current_scene.services.input
	if router.is_text_input_focused(window) or current_scene.view.has_active_dialog(): return
	for action: StringName in KEYS:
		if not router.match_action(event, action): continue
		window.set_input_as_handled()
		var controller: RefCounted = current_scene.controller
		if not controller.saves.writable or not controller.model.state.has("five_class"):
			_reset_speed()
			controller.view.show_message(GameText.five_class("trial.unavailable"))
			return
		match action:
			&"trial_reset": _reset_speed()
			&"trial_slower": _index = maxi(0, _index - 1)
			&"trial_faster": _index = mini(RATES.size() - 1, _index + 1)
		_show_speed(effective_rate(RATES[_index], current_scene.expedition_providers, current_scene.expedition_controller))
		return


func _show_speed(rate: int) -> void:
	_shown_rate = rate
	var message := GameText.five_class("trial.speed") % rate
	if rate != RATES[_index]:
		message = GameText.five_class("trial.combat") % [rate, RATES[_index]]
	current_scene.view.show_message(message)


func _advance_frame() -> void:
	if _index == 0 or current_scene == null or paused: return
	var controller: RefCounted = current_scene.controller
	if not controller.saves.writable or not controller.model.state.has("five_class"):
		_reset_speed()
		controller.view.show_message(GameText.five_class("trial.unavailable"))
		return
	var teams: Array = current_scene.expedition_providers
	var teaching: RefCounted = current_scene.expedition_controller
	var rate := effective_rate(RATES[_index], teams, teaching)
	if rate != _shown_rate: _show_speed(rate)
	advance_extra(controller.model, root.get_process_delta_time(), rate, teams, teaching,
		current_scene.view.camp_dock.advance_game_clock)


static func _in_battle(teams: Array, teaching: RefCounted) -> bool:
	if teaching != null and teaching.training_active(): return true
	for team: Provider in teams:
		if team.team_phase() in [Provider.TeamPhase.BATTLE, Provider.TeamPhase.COUNTDOWN]: return true
	return false


static func effective_rate(requested: int, teams: Array, teaching: RefCounted = null) -> int:
	if requested not in RATES: return 1
	return mini(requested, BATTLE_RATE) if _in_battle(teams, teaching) else requested


## The main scene still runs its ordinary 1x frame. Add only the extra gameplay time.
## Keep input, animations, save debounce, window layout and real offline timestamps independent.
static func advance_extra(model: CLASS_MODEL, delta: float, rate: int, teams: Array,
		teaching: RefCounted = null, camp: Callable = Callable()) -> float:
	if not model.use_camp_clock or not model.state.has("five_class") or not is_finite(delta) or delta <= 0.0:
		return 0.0
	rate = effective_rate(rate, teams, teaching)
	if rate == 1: return 0.0
	var fighting := _in_battle(teams, teaching)
	var remaining := delta * (rate - 1)
	var advanced := 0.0
	# Bound work per rendered frame, never settle unseen battles or replay a backlog after F6.
	var steps := 10 if fighting else 240
	model.begin_change_batch()
	for _i in steps:
		if remaining <= 0.0000001: break
		var step := minf(remaining, BATTLE_STEP if fighting else 1.0)
		if fighting and not _buffered(teams, teaching, step + delta): break
		if camp.is_valid(): camp.call(step)
		model.tick(step)
		if fighting:
			for team: Provider in teams: team.tick(step)
			if teaching != null: teaching.advance_training(step)
		remaining -= step
		advanced += step
	model.end_change_batch()
	return advanced


static func _buffered(teams: Array, teaching: RefCounted, seconds: float) -> bool:
	for team: Provider in teams:
		if team.run.active() and not team.paused and not team.run.has_playback_time(seconds * team.playback_speed):
			return false
	return teaching == null or teaching.training_buffered(seconds)
