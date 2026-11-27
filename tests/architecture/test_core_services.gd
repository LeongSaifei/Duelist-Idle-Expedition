extends SceneTree
## Automated unit tests for core architectural services:
## AppServices, AppEventBus, AudioService + 5-bus AudioBusLayout,
## InputActions + InputRouter Esc stack, PageContract + PageRegistry, and ActionRegistry.

const Model = preload("res://scripts/models/game_model.gd")
const Preferences = preload("res://scripts/services/preferences_store.gd")
const UiAudio = preload("res://scripts/views/ui_audio.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const UIMotion = preload("res://scripts/views/ui_motion.gd")
const WindowShadow = preload("res://scripts/views/window_shadow.gd")
const BoardArtRenderer = preload("res://scripts/battle_art/board_art_renderer.gd")

var checks := 0
var failures := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_app_services_scoping()
	_test_audio_service_and_buses()
	_test_input_actions_and_router()
	_test_page_registry_and_event_bus()
	_test_action_registry_and_model_compat()
	_test_notification_service_and_logger()
	_test_engineering_primitives_and_hygiene()
	print("CORE_SERVICES_TEST_COMPLETE checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_app_services_scoping() -> void:
	var host := Node.new()
	var child := Node.new()
	var leaf := Node.new()
	host.add_child(child)
	child.add_child(leaf)
	root.add_child(host)

	var svc := AppServices.new()
	AppServices.install(host, svc)
	check(AppServices.of(leaf) == svc, "AppServices.of(leaf) resolves ancestor container without Autoloads")
	check(AppServices.of(host) == svc, "AppServices.of(host) resolves self")

	var isolated := Node.new()
	root.add_child(isolated)
	check(AppServices.of(isolated) == null, "isolated node without scope returns null")

	var scoped := AppServices.new()
	AppServices.push_test_scope(scoped)
	check(AppServices.of(isolated) == scoped, "push_test_scope provides isolated test fallback")
	check(AppServices.of(leaf) == svc, "ancestor-installed AppServices takes priority over test scope")
	AppServices.pop_test_scope()
	check(AppServices.of(isolated) == null, "pop_test_scope cleanly restores null")

	AppServices.uninstall(host)
	check(AppServices.of(leaf) == null, "uninstall removes metadata cleanly")
	svc.dispose()
	scoped.dispose()
	host.free()
	isolated.free()


func _test_audio_service_and_buses() -> void:
	var svc := AppServices.new()
	for bus_name in AudioService.ALL_BUSES:
		var idx := AudioServer.get_bus_index(bus_name)
		check(idx >= 0, "AudioBusLayout bus exists: " + String(bus_name))
		if bus_name != AudioService.BUS_MASTER and idx >= 0:
			check(AudioServer.get_bus_send(idx) == AudioService.BUS_MASTER, "bus routes to Master: " + String(bus_name))

	var ua := UiAudio.new()
	root.add_child(ua)
	svc.audio.bind_backends(ua)

	svc.audio.apply_preferences({
		"master_volume": 80,
		"ui_volume": 65,
		"sfx_volume": 75,
		"ambient_volume": 50,
		"bgm_volume": 40,
		"ui_sfx_enabled": true,
		"ambient_audio_enabled": true,
	})
	var exported := svc.audio.export_preferences()
	check(exported.master_volume == 80 and exported.ui_volume == 65 and exported.sfx_volume == 75 and exported.ambient_volume == 50 and exported.bgm_volume == 40, "AudioService applies and exports 5-bus volumes")

	svc.audio.duck_ambient(-8.0)
	var amb_idx := AudioServer.get_bus_index(AudioService.BUS_AMBIENT)
	var expected_ducked := linear_to_db(0.5) - 8.0
	check(is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), expected_ducked), "AudioService ambient duck applies exact dB offset")
	svc.audio.clear_ambient_duck()
	check(is_equal_approx(AudioServer.get_bus_volume_db(amb_idx), linear_to_db(0.5)), "AudioService clear_ambient_duck restores base dB")

	ua.clear_requested_log()
	svc.bus.emit_audio(AudioService.DOMAIN_FORGE, "forge_anvil")
	check(ua.last_requested_kind == "forge_anvil", "AppEventBus.audio_requested routes through AudioService -> UiAudio.play_domain")
	svc.audio.set_ui_sfx_enabled(false)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioService.BUS_UI)), "disabling ui_sfx mutes UI bus")
	svc.audio.set_ui_sfx_enabled(true)

	# PreferencesStore preserves new per-bus volume keys while still rejecting unknown keys
	var prefs_path := "user://core_services_prefs_%d.cfg" % OS.get_process_id()
	var store := Preferences.new(prefs_path)
	check(store.write({"master_volume": 70, "ui_volume": 60, "sfx_volume": 55, "ambient_volume": 45, "bgm_volume": 35, "injected_bad": 999}) == OK, "PreferencesStore writes per-bus volume keys")
	var loaded := store.read()
	check(int(loaded.get("ui_volume", -1)) == 60 and int(loaded.get("bgm_volume", -1)) == 35 and not loaded.has("injected_bad"), "PreferencesStore reloads per-bus keys and enforces whitelist")
	DirAccess.remove_absolute(prefs_path)

	# Reset buses to 100% unmuted so other tests aren't affected
	svc.audio.apply_preferences(Preferences.defaults())
	svc.dispose()
	ua.free()


func _test_input_actions_and_router() -> void:
	InputActions.reset_to_defaults()
	InputActions.ensure_registered()
	check(InputMap.has_action(InputActions.NAV_BACK) and InputMap.has_action(InputActions.NAV_BAG), "InputActions registers canonical InputMap actions")

	var esc_ev := InputEventKey.new()
	esc_ev.pressed = true
	esc_ev.keycode = KEY_ESCAPE
	check(InputActions.matches(esc_ev, InputActions.NAV_BACK), "InputActions matches default Escape -> nav_back")

	var k3 := InputEventKey.new()
	k3.pressed = true
	k3.keycode = KEY_3
	check(InputActions.matched_page_index(k3) == 2, "InputActions.matched_page_index resolves KEY_3 -> index 2")

	# Rebind & export/restore overrides
	check(InputActions.rebind(InputActions.NAV_BAG, [KEY_I]), "InputActions.rebind succeeds for registered action")
	var key_i := InputEventKey.new()
	key_i.pressed = true
	key_i.keycode = KEY_I
	check(InputActions.matches(key_i, InputActions.NAV_BAG), "rebound key matches nav_bag")
	var saved_overrides := InputActions.export_overrides()
	InputActions.reset_to_defaults()
	check(not InputActions.matches(key_i, InputActions.NAV_BAG), "reset_to_defaults clears rebind")
	InputActions.apply_overrides(saved_overrides)
	check(InputActions.matches(key_i, InputActions.NAV_BAG), "apply_overrides restores saved rebind")
	InputActions.reset_to_defaults()

	# Priority-ordered Esc stack
	var router := InputRouter.new()
	var trace: Array[String] = []
	var state := {"modal": true, "drawer": true, "window": true}
	router.register_back_handler(&"window", InputRouter.PRIORITY_WINDOW, func() -> bool:
		if state.window:
			state.window = false
			trace.append("window")
			return true
		return false, true)
	router.register_back_handler(&"drawer", InputRouter.PRIORITY_PAGE, func() -> bool:
		if state.drawer:
			state.drawer = false
			trace.append("drawer")
			return true
		return false)
	router.register_back_handler(&"modal", InputRouter.PRIORITY_MODAL, func() -> bool:
		if state.modal:
			state.modal = false
			trace.append("modal")
			return true
		return false)

	check(router.back_handler_order() == [&"modal", &"drawer", &"window"], "InputRouter orders back handlers strictly by priority")
	check(router.dispatch_back(true) and trace == ["modal"], "1st Esc consumes modal first")
	check(router.dispatch_back(true) and trace == ["modal", "drawer"], "2nd Esc consumes page drawer second")
	check(not router.dispatch_back(false), "right-click back (allow_close_window=false) does not close top window")
	check(router.dispatch_back(true) and trace == ["modal", "drawer", "window"], "3rd Esc closes window when allowed")
	router.clear()


class DummyPage extends Node:
	signal sound_requested(kind: String)
	var motion_value := true
	var env_daylight := -1.0
	var escaped := false
	var reset_called := 0
	func set_motion_enabled(v: bool) -> void:
		motion_value = v
	func apply_environment_context(env: Dictionary) -> void:
		env_daylight = float(env.get("daylight", -1.0))
	func handle_escape() -> bool:
		escaped = true
		return true
	func reset_session() -> void:
		reset_called += 1


func _test_page_registry_and_event_bus() -> void:
	var svc := AppServices.new()
	var page := DummyPage.new()
	root.add_child(page)
	svc.pages.register("dummy", page, {"audio_domain": AudioService.DOMAIN_CAMP})

	var received_audio := []
	svc.bus.audio_requested.connect(func(d: StringName, k: String): received_audio.append([d, k]))
	page.sound_requested.emit("wood")
	check(received_audio.size() == 1 and received_audio[0][0] == AudioService.DOMAIN_CAMP and received_audio[0][1] == "wood", "PageRegistry forwards page sound_requested to AppEventBus with domain")

	var motion_hits := svc.pages.broadcast_motion(false)
	check(motion_hits == 1 and page.motion_value == false and svc.bus.last_motion_enabled == false, "PageRegistry.broadcast_motion fans out and emits AppEventBus.motion_changed")

	var env := {"daylight": 0.42, "season": 2}
	var env_hits := svc.pages.broadcast_environment(env)
	check(env_hits == 1 and is_equal_approx(page.env_daylight, 0.42) and is_equal_approx(float(svc.bus.last_environment.get("daylight", 0.0)), 0.42), "PageRegistry.broadcast_environment fans out and emits AppEventBus.environment_changed")

	check(svc.pages.dispatch_escape("dummy") and page.escaped, "PageRegistry.dispatch_escape delegates to active page")
	check(svc.pages.reset_all_sessions() == 1 and page.reset_called == 1, "PageRegistry.reset_all_sessions invokes reset_session on registered pages")

	svc.pages.clear()
	page.sound_requested.emit("wood")
	check(received_audio.size() == 1, "PageRegistry.clear disconnects sound_requested without leaking signals")

	svc.dispose()
	page.free()


func _test_action_registry_and_model_compat() -> void:
	var svc := AppServices.new()
	var model := Model.new(false, svc.actions)
	model.bind_services(svc)

	var domains := svc.actions.registered_domains()
	for expected_domain in ["archive", "npc", "forge", "bag_shop", "roster", "camp"]:
		check(domains.has(expected_domain), "ActionRegistry registers domain: " + expected_domain)
	check(svc.actions.domain_of("forge_smelt") == &"forge" and svc.actions.domain_of("shop_restock") == &"bag_shop" and svc.actions.domain_of("npc_interact") == &"npc" and svc.actions.domain_of("codex_read") == &"archive" and svc.actions.domain_of("upgrade") == &"roster" and svc.actions.domain_of("camp") == &"camp", "ActionRegistry maps all 6 domains cleanly")

	var emitted := []
	svc.bus.action_executed.connect(func(a: String, i: String, d: StringName, r: Dictionary):
		emitted.append({"action": a, "id": i, "domain": d, "ok": bool(r.get("ok", false))}))

	var avail := model.availability("bag_mark_seen", "")
	check(avail.ok, "ActionRegistry availability resolves bag_mark_seen")
	var res := model.execute("bag_mark_seen", "")
	check(res.ok and emitted.size() == 1 and emitted[0].action == "bag_mark_seen" and emitted[0].domain == &"bag_shop", "GameModel.execute routes domain action through ActionRegistry and emits AppEventBus.action_executed")

	# Verify extracted camp & roster domains + unknown action rejection
	var camp_avail := model.availability("camp", "")
	check(camp_avail.has("ok") and camp_avail.has("cost"), "CampActions preserves exact availability contract")
	var unknown := model.availability("nonexistent_action_xyz", "")
	check(not unknown.ok and unknown.reason == "暂不支持此操作", "unknown action cleanly returns standard rejection")

	svc.dispose()


func _test_notification_service_and_logger() -> void:
	var svc := AppServices.new()
	var shown_toasts: Array[Dictionary] = []
	var shown_slips: Array[String] = []
	svc.notifications.bind_presenters(
		func(text: String, level: StringName) -> void:
			shown_toasts.append({"text": text, "level": level}),
		func(title: String, _sub: String, _tex: Texture2D, _acc: Color, _dur: float) -> void:
			shown_slips.append(title)
	)

	check(svc.notifications.notify("保存失败：磁盘已满"), "NotificationService delivers critical message")
	check(shown_toasts.size() == 1 and shown_toasts[0].level == NotificationService.LEVEL_CRITICAL, "NotificationService auto-classifies critical level")
	check(not svc.notifications.notify("保存失败：磁盘已满"), "NotificationService deduplicates identical message within cooldown")
	check(svc.notifications.notify("已保存旅团进度", &"", "save_ok", 0), "dedupe_ms=0 allows immediate distinct delivery")
	check(svc.notifications.post_slip("春分", "昼夜均分"), "NotificationService posts seasonal slip")
	check(shown_slips == ["春分"] and svc.notifications.history().size() == 3, "NotificationService records toast & slip history ring")

	# GameLogger auto-traces bus notifications, navigation, and actions + exports diagnostic JSON
	svc.bus.emit_page_navigated("camp", "forge")
	svc.logger.warn(&"qa", "synthetic warning", {"step": 1})
	var nav_logs := svc.logger.entries(GameLogger.Level.INFO, &"navigation")
	check(nav_logs.size() == 1 and nav_logs[0].message == "camp -> forge", "GameLogger auto-traces page navigation events")
	var warn_logs := svc.logger.entries(GameLogger.Level.WARN, &"qa")
	check(warn_logs.size() == 1, "GameLogger filters by min_level and domain")

	var diag_path := "user://core_services_diag_%d.json" % OS.get_process_id()
	check(svc.export_diagnostic_bundle(diag_path, {"probe": "ok"}) == OK, "AppServices exports diagnostic JSON bundle")
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(diag_path))
	check(parsed.has("recent_logs") and parsed.has("context") and parsed.context.active_page == "forge" and parsed.context.probe == "ok", "diagnostic bundle preserves active page, context, and structured logs")
	DirAccess.remove_absolute(diag_path)

	svc.dispose()


func _test_engineering_primitives_and_hygiene() -> void:
	# CopyFormat single-source formatting
	check(CopyFormat.amount_exact(1234567, true) == "1,234,567" and CopyFormat.amount_exact(-4200, true) == "-4,200", "CopyFormat.amount_exact formats grouped ASCII integers")
	check(CopyFormat.amount_short_exact(82000) == "82k" and CopyFormat.amount_short_exact(12500) == "12.5k" and CopyFormat.amount_short_exact(3447055) == "3447055", "CopyFormat.amount_short_exact never invents rounded precision")

	# Unified Typography single source
	check(UI.Typography.PLAQUE != null and UI.Typography.NUMERAL_SERIF != null, "Typography exposes PLAQUE and NUMERAL_SERIF masters")

	# UI.make_box lightweight factory
	var box := UI.make_box(Color("faf4e6"), Color("927858"), 4, 1, 10.0, 6.0)
	check(box.border_width_left == 1 and box.corner_radius_top_left == 4 and is_equal_approx(box.content_margin_left, 10.0), "UI.make_box constructs configured StyleBoxFlat")

	# UIMotion safe tween restart / kill
	var dummy := Control.new()
	root.add_child(dummy)
	var t1 := UIMotion.restart_tween(dummy, &"probe")
	var t2 := UIMotion.restart_tween(dummy, &"probe")
	check(t1 != t2 and not t1.is_valid() and t2.is_valid(), "UIMotion.restart_tween kills prior tween in same slot before creating next")
	UIMotion.kill_tween(dummy, &"probe")
	check(not t2.is_valid(), "UIMotion.kill_tween cleanly terminates slot tween")
	dummy.free()

	# Static caches & cleanup
	var r1 := BoardArtRenderer.new()
	var r2 := BoardArtRenderer.new()
	check(r1._assets == r2._assets and not r1._assets.is_empty(), "BoardArtRenderer shares parsed manifest cache across instances")
	WindowShadow.clear_cache()

	# Non-runtime root folders protected by .gdignore
	for ignored_dir in ["archive", "docs", "outputs", "artifacts"]:
		check(FileAccess.file_exists("res://%s/.gdignore" % ignored_dir), "%s/.gdignore prevents Godot scanning and UID duplicates" % ignored_dir)
