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
## 仅测试期的数值覆盖层，正式版连同设置页那一块一起删。
const Tuning = preload("res://scripts/models/tuning.gd")
const SmokeTest = preload("res://tests/ui/ui_smoke.gd")
@onready var view: GameView = $GameView
var controller: GameController
var expedition_controller: ExpeditionController
var expedition_provider: ExpeditionProvider
var _smoke_mode := false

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
	# 数值编辑器落盘的覆盖值必须在**读档之前**应用：等级上限、价格、产出都是
	# 边读边算的，等存档读进来再改就晚了（旧档可能已经被默认上限夹过一次）。
	# 这是测试期的一条旁路，正式版删掉 tuning.gd 时这一行跟着删。
	##
	## 冒烟测试**不读**那份覆盖值（`apply_saved = false`）：它是开发试玩时自己存下的，
	## 渗进断言里会导致"同一个 commit 在不同机器上红得不一样"。参数表照样建 ——
	## 设置页那一段还要断言它挂上了。
	Tuning.ensure_loaded(not smoke)
	_smoke_mode = smoke
	var storage := SaveStore.new("user://ui_smoke_%d.json" % Time.get_ticks_usec()) if smoke else SaveStore.new()
	var preferences := Preferences.new("user://ui_smoke_settings.cfg") if smoke else Preferences.new()
	controller = GameController.new(Model.new(), storage, preferences)
	if not smoke:
		controller.load_progress()
	view.render(controller.model.snapshot())
	controller.attach_view(view, not smoke)
	controller.exit_requested.connect(func(): get_tree().quit())
	expedition_controller = ExpeditionController.new(expedition, floating_status)
	controller.session_reset.connect(expedition_controller.reset_session)
	# 远征入口：provider 一绑上，地图上的三个关卡点就活了，
	# 战斗模型也由下面的 _process 按帧推进。开关见 GameData.EXPEDITION_ENABLED。
	if Data.EXPEDITION_ENABLED:
		expedition_provider = ExpeditionProvider.new(controller.model)
		bind_expedition(expedition_provider)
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
	if _smoke_mode:
		_cleanup_smoke_files()


## 冒烟测试的硬上限。测试脚本一旦在某处抛错中断（协程再也不会回来 quit），
## 进程就会带着**真实窗口**一直挂着：屏幕上留一个点了没反应、也关不掉的"游戏"，
## 还会在任务管理器里以 Godot 这个名字混在一堆进程里，根本认不出来。
## 所以到点必须自己收尾 —— 宁可测试报失败，也不能留下一个僵尸窗口。
const SMOKE_TIMEOUT := 300.0


func _run_smoke() -> void:
	var watchdog := get_tree().create_timer(SMOKE_TIMEOUT, true, false, true)
	watchdog.timeout.connect(func():
		push_error("UI_SMOKE_TIMEOUT: 超过 %d 秒仍未结束，强制退出以免留下僵尸窗口" % int(SMOKE_TIMEOUT))
		get_tree().quit(1))
	await SmokeTest.new().run(self)


## 清理这一次冒烟测试自己写出来的临时存档。
## 只删 `ui_smoke_` 前缀的**存档**：
## - 玩家的 expedition_v1.json / interface_settings.cfg 用的是另外两个名字，一个字都不碰；
## - `ui_smoke_settings.cfg` 也以 ui_smoke_ 开头，但它是**跨次复用**的窗口设置，
##   删掉会让下一次从默认几何开始，鼠标点击目标全偏 —— 必须留下。
func _cleanup_smoke_files() -> void:
	for file in DirAccess.get_files_at("user://"):
		var name := String(file)
		if name.begins_with("ui_smoke_") and not name.ends_with(".cfg"):
			DirAccess.remove_absolute("user://" + name)
