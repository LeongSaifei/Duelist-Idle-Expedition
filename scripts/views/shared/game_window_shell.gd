class_name GameWindowShell
extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Dock/floating/concealed window transitions, mouse passthrough polygons, floating status bar, and management page chrome.
## Stateless collaborator operating on GameView (zero RefCounted back-references).

const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ResourceText = preload("res://scripts/views/shared/resource_text.gd")


static func set_compact(view: Control, enabled: bool) -> void:
	if view.modal != null and view.modal.visible:
		return
	if view.window_mode.concealed:
		set_concealed(view, false)
	if enabled:
		view._return_to_camp()
	view.refs.dock.visible = not enabled
	view.floating_status.visible = enabled
	view.window_mode.set_compact(enabled)
	sync_dock_mode(view)
	update_floating(view)
	focus_dock(view)


static func sync_dock_mode(view: Control) -> void:
	view.refs.dock.visible = not view.window_mode.compact and not view.window_mode.concealed
	view.floating_status.visible = view.window_mode.compact and not view.window_mode.concealed
	var floating_shadow := view.get_node_or_null("FloatingShadow")
	if floating_shadow != null:
		floating_shadow.visible = view.floating_status.visible
	var blocker: Control = view.refs.get("dock_blocker")
	if is_instance_valid(blocker):
		if view.floating_status.visible:
			var pad: Vector4i = view.window_mode.Layout.FLOATING_SHADOW
			blocker.offset_left = float(pad.x)
			blocker.offset_top = float(pad.y)
			blocker.offset_right = -float(pad.z)
			blocker.offset_bottom = -float(pad.w)
		else:
			blocker.offset_left = 0.0
			blocker.offset_top = 0.0
			blocker.offset_right = 0.0
			blocker.offset_bottom = 0.0
	view.refs.restore_dock.visible = view.window_mode.concealed
	view._sync_audio_context()
	view.call_deferred("_sync_window_shape")


static func set_concealed(view: Control, enabled: bool) -> void:
	if view.modal != null and view.modal.visible:
		return
	if enabled:
		view._return_to_camp()
	view.window_mode.set_concealed(enabled)
	sync_dock_mode(view)
	focus_dock(view)


static func rect_window_polygon(window: Window, logical_rect: Rect2) -> PackedVector2Array:
	var viewport_size := Vector2(window.size)
	var canvas_size := Vector2(window.content_scale_size)
	if canvas_size.x <= 0.0 or canvas_size.y <= 0.0 or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return PackedVector2Array()
	var scale := minf(viewport_size.x / canvas_size.x, viewport_size.y / canvas_size.y)
	var origin := (viewport_size - canvas_size * scale) / 2.0
	var p0 := origin + logical_rect.position * scale
	var p1 := origin + logical_rect.end * scale
	return PackedVector2Array([Vector2(p0.x, p0.y), Vector2(p1.x, p0.y), Vector2(p1.x, p1.y), Vector2(p0.x, p1.y)])


static func sync_window_shape(view: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if is_instance_valid(view.management_window) and view.management_window.visible:
		var mpad: Vector4i = view.window_mode.Layout.MANAGEMENT_SHADOW
		var mrect := Rect2(Vector2(mpad.x, mpad.y), Vector2(view.window_mode.Layout.MANAGEMENT_SIZE))
		view.management_window.mouse_passthrough_polygon = rect_window_polygon(view.management_window, mrect)
	if view.window_mode.concealed:
		view.get_window().mouse_passthrough_polygon = PackedVector2Array()
		return
	if view.window_mode.compact:
		var fpad: Vector4i = view.window_mode.Layout.FLOATING_SHADOW
		var frect := Rect2(Vector2(fpad.x, fpad.y), Vector2(view.window_mode.Layout.FLOATING_SIZE))
		view.get_window().mouse_passthrough_polygon = rect_window_polygon(view.get_window(), frect)
		return
	view.camp_dock.arrange()
	var polygon: PackedVector2Array = view.camp_dock.window_polygon()
	var viewport_size := Vector2(view.get_window().size)
	var canvas_size := Vector2(view.get_window().content_scale_size)
	var scale := minf(viewport_size.x / canvas_size.x, viewport_size.y / canvas_size.y)
	var origin := (viewport_size - canvas_size * scale) / 2.0
	for index in range(polygon.size()):
		polygon[index] = origin + polygon[index] * scale
	view.get_window().mouse_passthrough_polygon = polygon


static func focus_dock(view: Control) -> void:
	if view.window_mode.is_hidden_to_tray():
		return
	if view.window_mode.concealed:
		view.refs.restore_dock.grab_focus()
	elif view.window_mode.compact:
		view.floating_status.expand_button.grab_focus()
	else:
		if is_instance_valid(view.camp_dock):
			view.camp_dock.grab_focus()


static func update_floating(view: Control) -> void:
	var camp: Dictionary = view.presentation.camp
	if view.window_mode.compact and is_instance_valid(view.camp_dock):
		var dock: Control = view.camp_dock
		view._services().pages.apply_environment("floating_status", {
			"daylight": dock.daylight, "season": dock.conditions.get("season", 0),
			"weather": dock.conditions.get("weather", 0), "snow_depth": dock.weather.snow_depth.y,
			"camp_level": camp.get("level", 1),
		})
	var teams: Array = view.presentation.get("teams", [])
	var first: Dictionary = teams[0] if teams.size() > 0 else {}
	var second: Dictionary = teams[1] if teams.size() > 1 else {}
	var party_label := "%s %d/%d" % [
		Glossary.team_name(0),
		int(first.get("count", view.presentation.party.size())),
		int(first.get("cap", view.presentation.party_limit)),
	]
	if not second.is_empty():
		party_label = CopyFormat.meta(party_label, "%s %d/%d" % [Glossary.team_name(1), int(second.get("count", 0)), int(second.get("cap", 0))])
	view.floating_status.set_camp_status(
		party_label,
		GameText.interface("game_window_shell.update_floating") % [ResourceText.compact_amount(int(view.presentation.gold)), ResourceText.compact_amount(int(view.presentation.wood))],
		view.camp_progress.fraction,
		GameText.interface("game_window_shell.update_floating_2") % ceili(maxf(0.0, float(view.camp_progress.remaining))),
		GameText.interface("game_window_shell.update_floating") % [ResourceText._exact_amount(int(view.presentation.gold)), ResourceText._exact_amount(int(view.presentation.wood))],
		GameText.interface("game_window_shell.update_floating_3") % [camp.gold_per_tick, camp.wood_per_tick]
	)
	view.floating_status.heading.tooltip_text = CopyCatalog.HELP["floating_cost_tip_fmt"] % [
		Glossary.team_name(0), int(first.get("cost", 0)), int(first.get("budget", 0)),
		Glossary.team_name(1), int(second.get("cost", 0)), int(second.get("budget", 0))]


static func get_chrome_frame(cache: Dictionary, key: String, map_open: bool, shrine_open: bool, settings_open: bool, camp_open: bool, almanac_open: bool) -> StyleBox:
	var cache_key := "map" if map_open else ("shrine" if shrine_open else ("settings" if settings_open else ("camp" if camp_open else ("almanac" if almanac_open else ("edge" if key in ["codex", "forge", "bag", "shop"] else ("roster" if key == "roster" else ("pvp" if key == "pvp" else "default")))))))
	if cache.has(cache_key):
		return cache[cache_key]
	var frame := preload("res://assets/ui/samurai/frame.tres").duplicate()
	if map_open:
		frame.style_variant = "scroll_dark"
		frame.bg_color = Color("2b231b")
		frame.border_color = Color("6b563c")
		frame.content_margin_left = 0.0
		frame.content_margin_right = 0.0
		frame.content_margin_bottom = 0.0
		frame.content_margin_top = 0.0
	elif shrine_open:
		frame.style_variant = "wood_board"
		frame.bg_color = Color("463729")
		frame.border_color = Color("7b6244")
		frame.content_margin_left = 10.0
		frame.content_margin_right = 10.0
		frame.content_margin_top = 10.0
		frame.content_margin_bottom = 10.0
	elif settings_open or camp_open or key in ["codex", "forge", "bag", "shop"]:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	elif almanac_open:
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 10.0)
		frame.content_margin_top = 8.0
	elif key == "roster":
		frame.style_variant = "ledger"
		frame.bg_color = Color("ede4cf")
		frame.eave_color = Color("4e3e31")
		frame.border_color = Color("927858")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 0.0)
	else:
		frame.style_variant = "ledger"
		frame.bg_color = Color("e7ddc6") if key == "pvp" else Color("ece3ce")
		frame.eave_color = Color("5a3b30") if key == "pvp" else Color("574332")
		frame.border_color = Color("927858")
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			frame.set_content_margin(side, 10.0)
	cache[cache_key] = frame
	return frame


static func apply_page_chrome(view: Control, key: String, in_battle := false) -> void:
	var almanac_open := key == "almanac"
	var camp_open := key == "camp"
	var map_open := key == "expedition" and not in_battle
	var shrine_open := key == "achievements"
	var settings_open := key == "settings"
	view.refs.management.self_modulate.a = 0.0 if (almanac_open or camp_open) else 1.0
	if view.refs.has("camp_backdrop"):
		var hide_backdrop: bool = camp_open and view.pages.camp.has_method("is_full_interior_open") and bool(view.pages.camp.is_full_interior_open())
		view.refs.camp_backdrop.visible = camp_open and not hide_backdrop
	if view.refs.has("window_drag_strip"):
		view.refs.window_drag_strip.visible = not in_battle
	if in_battle:
		view.refs.management.add_theme_stylebox_override("panel", view._empty_chrome_box)
		return
	var frame := get_chrome_frame(view._chrome_frames, key, map_open, shrine_open, settings_open, camp_open, almanac_open)
	view.refs.management.add_theme_stylebox_override("panel", frame)
	if view.achievement_page != null and view.achievement_page.has_method("set_shrine_theme"):
		view.achievement_page.set_shrine_theme(shrine_open)
	if view.refs.has("toast") and is_instance_valid(view.refs.toast):
		view.refs.toast.hide()
