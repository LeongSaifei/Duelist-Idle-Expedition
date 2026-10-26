extends SceneTree
const Data = preload("res://scripts/models/game_data.gd")
const Model = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const WindowLayout = preload("res://scripts/views/window_layout.gd")
const Framework = preload("res://tests/test_framework.gd")
const SceneTests = preload("res://tests/test_ui_scenes.gd")
const ActiveStyleTests = preload("res://tests/test_active_sprite_style.gd")
const TypographyTests = preload("res://tests/test_typography.gd")
const PreviewTests = preload("res://tests/test_character_previews.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: " + description)

func advance(model: RefCounted, seconds: float) -> void:
	for i in range(int(seconds * 20)):
		model.tick(0.05)

func _run() -> void:
	_test_window_layout()
	_test_idle_start()
	_test_economy()
	_test_combat()
	_test_party()
	_test_offline()
	_test_saves()
	Framework.new().run(self, check)
	await PreviewTests.new().run(self, check)
	await SceneTests.new().run(self, check)
	TypographyTests.new().run(self, check)
	ActiveStyleTests.new().run(self, check)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(failures)

func _test_window_layout() -> void:
	# Work areas exclude taskbars; negative origins cover displays left/above primary.
	for usable in [Rect2i(0, 0, 800, 560), Rect2i(0, 0, 1024, 728), Rect2i(0, 0, 1366, 728), Rect2i(0, 0, 1920, 1040), Rect2i(0, 0, 2560, 1400), Rect2i(0, 0, 3840, 2080), Rect2i(0, 0, 3440, 1400), Rect2i(0, 0, 5120, 1400), Rect2i(60, 40, 1860, 1040), Rect2i(-1080, -300, 1080, 1880), Rect2i(-2560, 40, 2560, 1400)]:
		for scale in [1.0, 1.25, 1.5, 2.0]:
			var plan := WindowLayout.plan(usable, scale)
			var fits: bool = usable.encloses(plan.dock) and usable.encloses(plan.management) and usable.encloses(plan.map) and usable.encloses(plan.dialog) and usable.encloses(plan.floating) and usable.encloses(plan.concealed)
			var accessible: bool = plan.management.size.x / plan.scale >= 759 and plan.management.size.y / plan.scale >= 299
			check(fits and accessible and plan.management.end.y < plan.dock.position.y, "window layout fits %s at %d%% without overlapping dock" % [usable, scale * 100])
			check(plan.dock.position.x == usable.position.x and plan.dock.end == usable.end, "camp spans the full usable width and touches the bottom at %s / %d%%" % [usable, scale * 100])
			check(plan.dock_canvas == Vector2i(1280, 160) and absf(float(plan.dock.size.x) / 8.0 - plan.dock.size.y) <= 0.5, "camp retains its fixed 8:1 ratio across displays and DPI at %s / %d%%" % [usable, scale * 100])
			var uniform := true
			for fraction in [0.85, 0.7, 0.5]:
				var reduced := WindowLayout.plan(usable, scale, true, fraction)
				uniform = uniform and reduced.dock_canvas == plan.dock_canvas and usable.encloses(reduced.dock)
				uniform = uniform and absf(reduced.dock.size.x - plan.dock.size.x * fraction) <= 1 and absf(reduced.dock.size.y - plan.dock.size.y * fraction) <= 1
				uniform = uniform and reduced.dock.end.y == usable.end.y and absi(reduced.dock.get_center().x - usable.get_center().x) <= 1
			check(uniform, "manual camp sizing preserves the composition and scales both axes at %s / %d%%" % [usable, scale * 100])
	var native := WindowLayout.plan(Rect2i(0, 0, 1920, 1040), 1.0)
	var retina := WindowLayout.plan(Rect2i(0, 0, 3840, 2080), 2.0)
	check(retina.management.size == native.management.size * 2 and retina.dock.size == native.dock.size * 2, "4K 200% preserves logical text and button sizes")
	check(native.floating.size == Vector2i(360, 208) and retina.floating.size == native.floating.size * 2, "floating window keeps notification-sized logical dimensions at high DPI")
	var other := WindowLayout.plan(Rect2i(-1280, 0, 1280, 984), 1.5, false)
	check(other.management_bounds.end.y > other.dock.position.y, "independent monitor does not reserve space for another monitor's dock")
	var recovered := WindowLayout.clamp_position(Vector2i(-1900, -400), Vector2i(1000, 500), Rect2i(0, 40, 1366, 688))
	check(Rect2i(0, 40, 1366, 688).encloses(Rect2i(recovered, Vector2i(1000, 500))), "lost monitor position recovers inside remaining work area")

func _test_idle_start() -> void:
	var model := Model.new()
	check(not model.running and not model.battle_started and model.allies.is_empty() and model.enemies.is_empty(), "default model waits for explicit expedition start")
	model.state.stage = 4
	model.state.wins = 7
	model.state.gold = 1000
	var restored := Model.new()
	restored.state = model.state.duplicate(true)
	restored.tick(30.0)
	check(restored.state.stage == 4 and restored.state.wins == 7 and restored.combat_clock == 0, "loading progress and waiting cannot advance combat")
	check(restored.state.gold == 1018, "idle camp still produces without combat rewards")
	check(restored.select_region(0) and not restored.battle_started, "selecting a region does not start an idle battle")
	restored.recruit("mage")
	check(restored.toggle_party("mage") and not restored.battle_started and restored.enemies.is_empty(), "editing roster does not initialize battle")
	restored.running = true
	advance(restored, 10)
	check(restored.state.wins == 7 and restored.combat_clock == 0, "running flag alone cannot bypass preparation")
	restored.begin_battle()
	check(restored.battle_started and restored.running and not restored.enemies.is_empty(), "explicit battle entry initializes legacy simulation")
	restored.stop_battle()
	advance(restored, 10)
	check(not restored.battle_started and not restored.running and restored.enemies.is_empty() and restored.state.wins == 7, "stop clears battle without changing saved progression")

func _test_economy() -> void:
	var model := Model.new(true)
	var previous: int = model.state.gold
	check(model.upgrade("knight"), "upgrade succeeds with sufficient gold")
	check(model.state.gold == previous - 60 and model.member_by_id("knight").level == 2, "upgrade charges exact cost once")
	model.state.gold = 0
	var before: Dictionary = model.state.duplicate(true)
	check(not model.upgrade("ranger") and model.state == before, "unaffordable upgrade leaves state unchanged")
	model.state.wood = 12
	check(model.forge("ranger") and model.state.wood == 0, "forge spends wood at exact balance")
	check(not model.forge("ranger") and model.member_by_id("ranger").gear == 1, "forge rejects insufficient materials")
	model.state.gold = 180
	check(model.recruit("mage") and model.state.gold == 0, "recruit spends the advertised amount")
	check(not model.recruit("mage") and model.state.roster.size() == 4, "duplicate recruitment rejected")
	check(not model.recruit("unknown"), "unknown class rejected")
	model.state.gold = 120
	model.state.wood = 20
	check(model.upgrade_camp() and model.state.camp == 2 and model.state.gold == 0 and model.state.wood == 0, "camp upgrade charges both currencies")
	model.state.gold = 100000
	model.state.wood = 100000
	model.member_by_id("knight").level = Data.MAX_LEVEL
	model.member_by_id("knight").gear = Data.MAX_GEAR
	model.state.camp = Data.MAX_CAMP
	check(not model.upgrade("knight") and not model.forge("knight") and not model.upgrade_camp(), "growth caps enforced")

func _test_combat() -> void:
	var model := Model.new(true)
	model.state.auto_advance = false
	advance(model, 35)
	check(model.state.wins >= 1 and model.state.gold > 160, "starter team wins and gains loot")
	check(model.state.stage == 1 and model.state.region == 0, "farming repeats same stage")
	model.running = false
	var health: int = model.allies[0].health
	var gold: int = model.state.gold
	advance(model, 10)
	check(model.allies[0].health == health, "pause stops combat")
	check(model.state.gold == gold + int(model.state.camp) * 6, "camp produces while combat paused")
	var faster := Model.new(true)
	var normal := Model.new(true)
	faster.speed = 2
	normal.running = false
	faster.running = false
	advance(faster, 10)
	advance(normal, 10)
	check(faster.state.gold == normal.state.gold, "battle speed does not multiply passive production")
	model = Model.new(true)
	for member in model.state.roster:
		member.level = 30
	model.state.stage = 5
	model.begin_battle()
	advance(model, 10)
	check(model.state.unlocked >= 1 and model.state.region >= 1, "boss victory unlocks and advances region")
	check(not model.select_region(3) and not model.select_region(-1), "invalid regions rejected")
	model = Model.new(true)
	check(not model.select_region(1), "locked regions rejected")
	model.state.region = 2
	model.state.unlocked = 2
	model.state.stage = 5
	model.state.party = ["ranger"]
	model.begin_battle()
	var saw_retreat := false
	for i in range(1200):
		model.tick(0.05)
		if model.rest > 3:
			saw_retreat = true
			break
	check(saw_retreat and model.state.wins == 0 and model.state.gold >= 160, "defeat preserves resources and enters recovery")
	advance(model, 8.5)
	check(model.allies[0].health > 0, "party revives automatically after retreat")
	var healer := Model.new(true)
	healer.allies[0].health = 30
	healer.allies[2].turns = 2
	healer.allies[2].timer = 0
	healer.tick(0.05)
	check(healer.allies[0].health > 30, "cleric heals the weakest living teammate")
	var mage := Model.new(true)
	mage.state.gold = 1000
	mage.recruit("mage")
	mage.toggle_party("mage")
	mage.allies[3].turns = 2
	mage.allies[3].timer = 0
	mage.tick(0.05)
	check(mage.enemies[1].health < mage.enemies[1].hp and mage.enemies[2].health < mage.enemies[2].hp, "mage skill damages multiple enemies")

func _test_party() -> void:
	var model := Model.new(true)
	model.state.gold = 10000
	check(model.toggle_party("ranger") and model.toggle_party("cleric"), "can remove members")
	check(not model.toggle_party("knight"), "cannot remove last member")
	check(not model.toggle_party("mage"), "cannot deploy an unowned hero")
	model.toggle_party("ranger")
	model.toggle_party("cleric")
	model.recruit("mage")
	model.recruit("rogue")
	check(model.toggle_party("mage") and model.state.party.size() == 4, "can deploy fourth member")
	check(not model.toggle_party("rogue") and model.state.party.size() == 4, "party limit enforced")

func _test_offline() -> void:
	var model := Model.new(true)
	model.state.last_seen = 1000
	var result := model.apply_offline(1060)
	check(result.gold == 36 and result.wood == 12, "60 offline seconds yields 12 camp ticks")
	check(model.apply_offline(1060).gold == 0, "same timestamp cannot grant rewards twice")
	model.state.last_seen = 2000
	check(model.apply_offline(1000).gold == 0, "clock rollback never removes currency")
	check(model.apply_offline(2000).gold == 0, "clock rollback cannot re-award an elapsed interval")
	model.state.last_seen = 1000
	result = model.apply_offline(1000 + 86400)
	check(result.seconds == 28800 and result.gold == 17280, "offline rewards capped at eight hours")
	check(model.state.wins == 0, "offline rewards do not invent combat wins")

func _test_saves() -> void:
	var state := Data.starting_state()
	check(not SaveStore.validate(state).is_empty(), "valid initial state accepted")
	check(SaveStore.validate({}).is_empty() and SaveStore.validate(null).is_empty(), "missing and invalid JSON rejected")
	var bad := state.duplicate(true)
	bad.gold = -1
	check(SaveStore.validate(bad).is_empty(), "negative resources rejected")
	bad = state.duplicate(true)
	bad.roster[0].level = 1.5
	check(SaveStore.validate(bad).is_empty(), "fractional levels rejected")
	bad = state.duplicate(true)
	bad.party = ["knight", "knight"]
	check(SaveStore.validate(bad).is_empty(), "duplicate deployed heroes rejected")
	bad = state.duplicate(true)
	bad.party = ["mage"]
	check(SaveStore.validate(bad).is_empty(), "save cannot deploy unowned hero")
	bad = state.duplicate(true)
	bad.region = 2
	check(SaveStore.validate(bad).is_empty(), "save cannot select locked region")
	var store := SaveStore.new("user://unit_test_%d.json" % Time.get_ticks_usec())
	check(store.write(state) == OK, "save write succeeds")
	var loaded := store.read()
	check(loaded.roster == state.roster and loaded.gold == state.gold, "JSON round-trip preserves progress")
	state.gold = 12345
	check(store.write(state) == OK and store.read().gold == 12345, "save atomically replaces prior file")
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(store.read().gold == 160 and not store.warning.is_empty(), "corrupt main save recovers validated backup")
	DirAccess.remove_absolute(store.path)
	check(store.read().gold == 160, "missing main save recovers validated backup")
	file = FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string('{"version":2}')
	file.close()
	check(store.read().is_empty() and not store.writable and store.write(state) != OK, "future-version save is protected from overwrite")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(store.path + suffix)
