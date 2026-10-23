extends Control
## Composition root: choose implementations and connect the MVC objects.
const Model = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const Preferences = preload("res://scripts/services/preferences_store.gd")
const GameView = preload("res://scripts/views/game_view.gd")
const GameController = preload("res://scripts/controllers/game_controller.gd")
const ExpeditionController = preload("res://scripts/controllers/expedition_controller.gd")
const ExpeditionModule = preload("res://scripts/contracts/expedition_module.gd")
const ExpeditionProvider = preload("res://scripts/models/expedition_provider.gd")
const Data = preload("res://scripts/models/game_data.gd")
const SmokeTest = preload("res://tests/ui_smoke.gd")
var view := GameView.new()
var controller: GameController
var expedition_controller: ExpeditionController
var expedition_provider: ExpeditionProvider

# Keep the team's existing shell entry points while relocating implementation.
var expedition: VBoxContainer:
	get: return view.expedition
var floating_status: Control:
	get: return view.floating_status
var camp_dock: Control:
	get: return view.camp_dock
var nav: Dictionary:
	get: return view.nav
var actions: RefCounted:
	get: return controller.actions

func _ready() -> void:
	Engine.max_fps = 60
	var smoke := OS.get_cmdline_user_args().has("--smoke-test")
	var storage := SaveStore.new("user://ui_smoke_%d.json" % Time.get_ticks_usec()) if smoke else SaveStore.new()
	var preferences := Preferences.new("user://ui_smoke_settings.cfg") if smoke else Preferences.new()
	controller = GameController.new(Model.new(), storage, preferences)
	if not smoke:
		controller.load_progress()
	view.name = "GameView"
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.render(controller.model.snapshot())
	add_child(view)
	controller.attach_view(view, not smoke)
	controller.exit_requested.connect(func(): get_tree().quit())
	expedition_controller = ExpeditionController.new(expedition, floating_status)
	controller.session_reset.connect(expedition_controller.reset_session)
	# 远征这一版整体关闭：不绑定 provider，界面就停在"暂未开放"的禁用状态，
	# 也没有任何东西去 tick 战斗模型。关卡表、奖励表、首通记录都还在，
	# 把 GameData.EXPEDITION_ENABLED 改回 true 就能原样恢复。
	if Data.EXPEDITION_ENABLED:
		expedition_provider = ExpeditionProvider.new(controller.model)
		bind_expedition(expedition_provider)
	else:
		view.show_message("远征关卡暂停开放，等战斗内核合并完成后再恢复。")
	get_tree().auto_accept_quit = false
	if smoke:
		call_deferred("_run_smoke")

func bind_expedition(provider: ExpeditionModule) -> void:
	expedition_controller.bind_provider(provider)

func _process(delta: float) -> void:
	controller.tick(delta)
	if expedition_provider != null:
		expedition_provider.tick(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and controller != null:
		controller.request_quit()

func _exit_tree() -> void:
	if expedition_controller != null:
		expedition_controller.unbind_provider()
	if controller != null:
		controller.dispose()

func _run_smoke() -> void:
	await SmokeTest.new().run(self)
