extends PanelContainer
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const Bindings = preload("res://scripts/views/shared/scene_bindings.gd")
const LevelBadge = preload("res://scripts/views/shared/level_badge.gd")
const TeamStatus = preload("res://scripts/contracts/expedition_team_status.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")
const FloatingReminders = preload("res://scripts/contracts/floating_reminders.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
## Desktop companion mini-widget ("案头微景卡片", 360x160).
## Features a full-bleed 36px living pixel camp horizon banner, hover-reveal quiet utility strip
## (Hide-to-Tray / Settings / Quit), direct clickable Lv/Weather/Stock jumps, whole-card drag
## + double-click expand, and restrained airy washi actions. Never adds dynamic child Controls.

signal drag_requested
signal expand_requested
signal hide_requested
signal camp_requested
signal almanac_requested
signal storehouse_requested
signal expedition_requested
signal settings_requested
signal quit_requested

var drag_handle: Button
var camp_button: Button
var almanac_button: Button
var utility_strip: PanelContainer
var hide_button: Button
var settings_button: Button
var quit_button: Button
var heading_row: HBoxContainer
var heading: Label
var reminder_label: Label
var team_a_caption: Label
var team_b_caption: Label
var level_label: LevelBadge
var season_icon: Control
var weather_icon: Control
var progress: ProgressBar
var progress_label: Label
var yield_amounts: RichTextLabel
var resources: RichTextLabel
var expand_button: Button
var expedition_button: Button

var _team_captions: Array[Label] = []
var _team_kinds: Array[int] = [TeamStatus.Kind.IDLE, TeamStatus.Kind.IDLE]
var _reminder_snapshot: Dictionary = {}
var _reminders: Dictionary[String, String] = {}

# Live camp environment mirrored into the full-bleed 36px top micro-horizon banner
var env_daylight := Vector3.ZERO
var env_season := 0
var env_weather := 0
var env_snow_depth := 0.0
var env_camp_level := 1

var _utility_glass: StyleBoxFlat
var _card_hovered := false
var _resources_hovered := false
var _utility_alpha := 0.16
var _utility_tween: Tween


func _ready() -> void:
	var nodes := Bindings.collect(self, "floating_ref")
	for key in nodes:
		set(key, nodes[key])

	level_label.set_number_size(12)
	level_label.set_ink(Color(0.243, 0.2, 0.157))
	_team_captions.assign([team_a_caption, team_b_caption])
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	reminder_label.resized.connect(_update_reminder_label)
	_update_reminder_label()
	_style_controls()
	_wire_interactions()
	_sync_env_badges()
	_sync_utility_visibility(true)


func _style_controls() -> void:
	var camp_fill := StyleBoxFlat.new()
	camp_fill.bg_color = Color("526d4a")
	camp_fill.border_width_top = 1
	camp_fill.border_color = Color(0.58, 0.72, 0.53, 0.72)
	camp_fill.set_corner_radius_all(2)
	progress.add_theme_stylebox_override("fill", camp_fill)

	# Frosted warm-washi pill behind hover-revealed top-right utility trio (crisp on any sky!)
	_utility_glass = StyleBoxFlat.new()
	_utility_glass.bg_color = Color("f6efe0e8")
	_utility_glass.set_border_width_all(0)
	_utility_glass.set_corner_radius_all(3)
	_utility_glass.shadow_color = Color(0.08, 0.05, 0.03, 0.18)
	_utility_glass.shadow_size = 3
	_utility_glass.shadow_offset = Vector2(0, 1)
	_utility_glass.content_margin_left = 3.0
	_utility_glass.content_margin_right = 3.0
	_utility_glass.content_margin_top = 1.0
	_utility_glass.content_margin_bottom = 1.0
	if is_instance_valid(utility_strip):
		utility_strip.add_theme_stylebox_override("panel", _utility_glass)

	for btn in [hide_button, settings_button, quit_button, drag_handle]:
		if btn == null:
			continue
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
		btn.add_theme_stylebox_override("hover", UI.ornament("faf4e6", "b59e7c", 2, "button"))
		btn.add_theme_stylebox_override("pressed", UI.ornament("e5dbc3", "7a6347", 2, "button", "", true))
		btn.add_theme_stylebox_override("focus", UI.ornament("00000000", "9e4232", 2, "focus"))
	if is_instance_valid(quit_button):
		quit_button.add_theme_stylebox_override("hover", UI.ornament("f6e3dd", "c37c6b", 2, "button"))
		quit_button.add_theme_stylebox_override("pressed", UI.ornament("a64636", "782f23", 2, "primary"))

	# Light, restrained washi footer buttons (zero heavy solid red bricks on a 360px desk companion!)
	_style_washi_action(expedition_button, false)
	_style_washi_action(expand_button, true)


func _style_washi_action(button: Button, warm_accent: bool) -> void:
	if button == null:
		return
	var norm_bg := Color("f2e4dc") if warm_accent else Color("eee5d2")
	var hov_bg := Color("9e4232") if warm_accent else Color("faf4e6")
	var prs_bg := Color("843426") if warm_accent else Color("e3d8c0")
	var norm_ink := Color("943728") if warm_accent else Color("3e3328")
	var hov_ink := Color("fbf4e4") if warm_accent else Color("2f251c")

	var mk := func(bg: Color, shadow_a: float, top_hi: float) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.set_border_width_all(0)
		sb.border_width_top = 1
		sb.border_color = Color(1.0, 0.99, 0.96, top_hi)
		sb.set_corner_radius_all(3)
		sb.shadow_color = Color(0.14, 0.10, 0.05, shadow_a)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(0, 1)
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		return sb

	button.add_theme_stylebox_override("normal", mk.call(norm_bg, 0.10, 0.72))
	button.add_theme_stylebox_override("hover", mk.call(hov_bg, 0.14, 0.25 if warm_accent else 0.90))
	button.add_theme_stylebox_override("pressed", mk.call(prs_bg, 0.04, 0.12))
	button.add_theme_stylebox_override("hover_pressed", mk.call(prs_bg, 0.04, 0.12))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", norm_ink)
	button.add_theme_color_override("font_focus_color", norm_ink)
	button.add_theme_color_override("font_hover_color", hov_ink)
	button.add_theme_color_override("font_pressed_color", hov_ink)
	button.add_theme_color_override("font_hover_pressed_color", hov_ink)


func _wire_interactions() -> void:
	# Whole-card drag + double-click unfold back to full camp
	gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.double_click:
				expand_requested.emit()
			else:
				drag_requested.emit())
	if is_instance_valid(drag_handle):
		drag_handle.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				drag_requested.emit())

	# Hover-reveal quiet utility strip across the entire card & child buttons
	var watch_hover := func(ctrl: Control):
		if ctrl == null:
			return
		ctrl.mouse_entered.connect(_on_card_hover_changed)
		ctrl.mouse_exited.connect(_on_card_hover_changed)
		ctrl.focus_entered.connect(_on_card_hover_changed)
		ctrl.focus_exited.connect(_on_card_hover_changed)
	for ctrl in [self, camp_button, almanac_button, hide_button, settings_button, quit_button, resources, expedition_button, expand_button]:
		watch_hover.call(ctrl)

	for redraw_btn in [camp_button, almanac_button, expedition_button]:
		if redraw_btn != null:
			redraw_btn.mouse_entered.connect(queue_redraw)
			redraw_btn.mouse_exited.connect(queue_redraw)
			redraw_btn.focus_entered.connect(queue_redraw)
			redraw_btn.focus_exited.connect(queue_redraw)

	if is_instance_valid(camp_button):
		camp_button.pressed.connect(func(): camp_requested.emit())
	if is_instance_valid(almanac_button):
		almanac_button.pressed.connect(func(): almanac_requested.emit())
	if is_instance_valid(hide_button):
		hide_button.pressed.connect(func(): hide_requested.emit())
	if is_instance_valid(settings_button):
		settings_button.pressed.connect(func(): settings_requested.emit())
	if is_instance_valid(quit_button):
		quit_button.pressed.connect(func(): quit_requested.emit())
	if is_instance_valid(expand_button):
		expand_button.pressed.connect(func(): expand_requested.emit())
	if is_instance_valid(expedition_button):
		expedition_button.pressed.connect(func(): expedition_requested.emit())
		expedition_button.draw.connect(_draw_expedition_pip)

	# Direct clickable bottom-left resource readout -> Camp Storehouse!
	if is_instance_valid(resources):
		resources.mouse_filter = Control.MOUSE_FILTER_STOP
		resources.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		resources.mouse_entered.connect(func():
			_resources_hovered = true
			queue_redraw())
		resources.mouse_exited.connect(func():
			_resources_hovered = false
			queue_redraw())
		resources.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				storehouse_requested.emit()
				resources.accept_event())


func _on_card_hover_changed() -> void:
	var over := false
	var det := get_global_transform_with_canvas().determinant()
	if not is_zero_approx(det):
		over = Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
	for btn in [hide_button, settings_button, quit_button]:
		if is_instance_valid(btn) and (btn.is_hovered() or (btn.has_focus() and UI.is_keyboard_focus_visible())):
			over = true
			break
	if over != _card_hovered:
		_card_hovered = over
		_sync_utility_visibility(false)
		queue_redraw()


func _sync_utility_visibility(instant := false) -> void:
	if not is_instance_valid(utility_strip):
		return
	var target := 1.0 if _card_hovered else 0.16
	if _utility_tween != null:
		_utility_tween.kill()
		_utility_tween = null
	if instant or not is_inside_tree():
		_utility_alpha = target
		utility_strip.modulate = Color(1, 1, 1, target)
		return
	_utility_tween = TweenSlots.restart_tween(self, &"utility_tween")
	_utility_tween.tween_property(utility_strip, "modulate:a", target, 0.14 if _card_hovered else 0.22).set_trans(Tween.TRANS_SINE)


func apply_environment_context(env: Dictionary) -> void:
	set_environment(env.daylight, int(env.season), int(env.weather), float(env.snow_depth), int(env.camp_level))


func set_environment(daylight: Vector3, season: int, weather: int, snow_depth := 0.0, camp_level := 0) -> void:
	var s := clampi(season, 0, 3)
	var w := maxi(0, weather)
	var sn := clampf(snow_depth, 0.0, 1.0)
	var lvl := camp_level if camp_level > 0 else env_camp_level
	if not env_daylight.is_equal_approx(daylight) or env_season != s or env_weather != w or not is_equal_approx(env_snow_depth, sn) or env_camp_level != lvl:
		env_daylight = daylight
		env_season = s
		env_weather = w
		env_snow_depth = sn
		env_camp_level = lvl
		_sync_env_badges()
		queue_redraw()


func _sync_env_badges() -> void:
	if is_instance_valid(season_icon):
		season_icon.season = env_season
	if is_instance_valid(weather_icon):
		weather_icon.weather = env_weather
		weather_icon.night = env_daylight.x >= 0.5
	if is_instance_valid(level_label):
		level_label.set_level(env_camp_level)
	if is_instance_valid(camp_button):
		camp_button.custom_minimum_size.x = 58.0 if env_camp_level >= 10 else 52.0


func set_camp_status(resource_text: String, fraction: float, caption: String, yield_text: String = "") -> void:
	if yield_amounts.source_text != yield_text:
		yield_amounts.set_value(yield_text)
	yield_amounts.visible = not yield_text.is_empty()
	if resources.source_text != resource_text:
		resources.set_value(resource_text)
		if _resources_hovered:
			queue_redraw()
	progress.value = clampf(fraction, 0.0, 1.0) * 100.0
	if progress_label.text != caption:
		progress_label.text = caption


func present_reminders(snapshot: Dictionary) -> void:
	_reminder_snapshot = snapshot
	var entries := FloatingReminders.collect(snapshot, _team_kinds.count(TeamStatus.Kind.FAILED))
	if _reminders == entries:
		return
	_reminders = entries
	_update_reminder_label()


func _update_reminder_label() -> void:
	if _reminders.is_empty():
		reminder_label.text = GameText.interface("floating_status.reminders.idle")
		return
	var font := reminder_label.get_theme_font("font")
	var font_size := reminder_label.get_theme_font_size("font_size")
	var caption := ""
	for entry: String in _reminders.values():
		var candidate := CopyFormat.meta(caption, entry)
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > reminder_label.size.x:
			break
		caption = candidate
	reminder_label.text = caption


func set_expedition_team_status(team: int, snapshot: Dictionary) -> void:
	if team < 0 or team >= _team_captions.size():
		return
	var kind := TeamStatus.kind(snapshot)
	var label := _team_captions[team]
	var caption := "" if kind == TeamStatus.Kind.IDLE else TeamStatus.label(snapshot)
	if _team_kinds[team] == kind and label.text == caption:
		return
	var defeat_changed := (_team_kinds[team] == TeamStatus.Kind.FAILED) != (kind == TeamStatus.Kind.FAILED)
	_team_kinds[team] = kind
	label.text = caption
	label.add_theme_color_override("font_color", UI.SEAL if kind == TeamStatus.Kind.FAILED else UI.INK)
	label.accessibility_name = CopyFormat.meta(Glossary.team_name(team), caption) if not caption.is_empty() else ""
	label.get_parent().visible = kind != TeamStatus.Kind.IDLE
	heading.visible = not _has_team_status()
	if defeat_changed:
		present_reminders(_reminder_snapshot)
	expedition_button.queue_redraw()
	queue_redraw()


func clear_team_status() -> void:
	for team in _team_captions.size():
		set_expedition_team_status(team, {})


func _has_team_status() -> bool:
	return _team_kinds.has(TeamStatus.Kind.STAGE) or _team_kinds.has(TeamStatus.Kind.FAILED)


func _draw_expedition_pip() -> void:
	if not is_instance_valid(expedition_button) or not _has_team_status():
		return
	var s := expedition_button.size
	var pip := Vector2(s.x - 5.0, 5.0)
	expedition_button.draw_circle(pip, 4.2, Color(0.76, 0.27, 0.19, 0.24))
	expedition_button.draw_circle(pip, 2.8, Color("faf4e6"))
	expedition_button.draw_circle(pip, 1.9, Color("b83c2a") if _team_kinds.has(TeamStatus.Kind.FAILED) else Color("cb5d3c"))


func _draw_chevron(cx: float, cy: float, col: Color) -> void:
	draw_line(Vector2(cx - 1.8, cy - 3.0), Vector2(cx + 1.2, cy), col, 1.25, true)
	draw_line(Vector2(cx + 1.2, cy), Vector2(cx - 1.8, cy + 3.0), col, 1.25, true)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 80.0 or h < 64.0:
		return
	var in_activity := _has_team_status()
	var banner_h := 36.0
	var paper := Color("f6f0e2")

	# 0. Handmade washi paper grain across the lower card body
	UI.draw_washi_grain(self, Rect2(0.0, banner_h, w, h - banner_h), 0.22)

	# 1. Full-bleed 36px Living Pixel Camp Micro-Horizon Banner!
	var dark := clampf(env_daylight.x, 0.0, 1.0)
	var dusk := clampf(env_daylight.y, 0.0, 1.0)
	var snow := clampf(env_snow_depth + (0.40 if env_season == 3 else 0.0), 0.0, 1.0)
	var sky_tops: Array[Color] = [Color("5f8b8e"), Color("44778b"), Color("6f6965"), Color("566e81")]
	var sky_bots: Array[Color] = [Color("c9ccb6"), Color("a9c5b4"), Color("d7be98"), Color("b7c2c7")]
	var top_c: Color = sky_tops[env_season].lerp(Color("414763"), dusk * 0.82).lerp(Color("19253e"), dark * 0.92)
	var bot_c: Color = sky_bots[env_season].lerp(Color("dc9257"), dusk * 0.82).lerp(Color("344968"), dark * 0.86)
	if in_activity:
		# Subtle warm sky tint while a team status is shown
		top_c = top_c.lerp(Color("452a2e"), 0.34)
		bot_c = bot_c.lerp(Color("c46945"), 0.30)

	var bands := 6
	var bh_band := banner_h / float(bands)
	for b in bands:
		var tb := float(b) / float(bands - 1)
		draw_rect(Rect2(0.0, float(b) * bh_band, w, ceilf(bh_band) + 0.5), top_c.lerp(bot_c, tb))

	# Pixel moon + stars (night) OR soft warm sun (day)
	if dark >= 0.44:
		var sa := smoothstep(0.44, 0.84, dark) * 0.90
		var mx := floorf((w * 0.40) / 2.0) * 2.0
		draw_circle(Vector2(mx, 10.0), 8.0, Color(0.95, 0.92, 0.78, sa * 0.14))
		draw_rect(Rect2(mx - 2.0, 8.0, 4.0, 4.0), Color(0.98, 0.95, 0.82, sa))
		for pt in [Vector2(0.32, 6), Vector2(0.48, 8), Vector2(0.57, 5), Vector2(0.68, 10), Vector2(0.75, 6)]:
			draw_rect(Rect2(floorf(w * pt.x / 2.0) * 2.0, pt.y, 2.0, 2.0), Color(0.95, 0.94, 0.86, sa * 0.72))
	else:
		var sx := floorf((w * 0.40) / 2.0) * 2.0
		var sun_c := Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.78, 0.48), dusk)
		draw_circle(Vector2(sx, 11.0), 8.0, Color(sun_c.r, sun_c.g, sun_c.b, 0.16))
		draw_rect(Rect2(sx - 2.0, 9.0, 4.0, 4.0), Color(sun_c.r, sun_c.g, sun_c.b, 0.86))

	# Borderless Mount Fuji & distant cedar ridge
	var fuji_c := bot_c.lerp(Color("5c717e").darkened(dark * 0.52), 0.46)
	var fuji_snow := bot_c.lerp(Color("edf1f4").darkened(dark * 0.42), 0.74)
	var fx := floorf((w * 0.48) / 2.0) * 2.0
	for r in 8:
		var frac := float(r) / 8.0
		var hw := floorf((2.0 + frac * frac * 28.0 + frac * 8.0) / 2.0) * 2.0
		var ry := banner_h - 18.0 + float(r) * 2.0
		draw_rect(Rect2(fx - hw, ry, hw * 2.0, 2.0), fuji_c)
		if r < 3:
			draw_rect(Rect2(fx - maxf(2.0, hw * 0.75), ry, maxf(4.0, hw * 1.5), 2.0), fuji_snow)

	var ridge_pal: Array[Color] = [Color("5a7357"), Color("496552"), Color("826b4b"), Color("647885")]
	var ridge_c: Color = bot_c.lerp(ridge_pal[env_season].darkened(dark * 0.55), 0.58)
	var rx := 0.0
	while rx < w:
		var u := rx / maxf(w, 1.0)
		var rh := floorf((6.0 + sin(u * TAU * 2.2 + 0.5) * 3.0) / 2.0) * 2.0
		draw_rect(Rect2(rx, banner_h - 4.0 - rh, 2.0, rh), ridge_c)
		rx += 2.0

	# Ground verge
	var ground_c: Color = Color("6b5d47").lerp(Color("d6e0e6"), snow * 0.65).darkened(dark * 0.50)
	draw_rect(Rect2(0.0, banner_h - 4.0, w, 4.0), ground_c)

	# Tiny living Campfire ember & miniature Tiered HQ silhouette (kept strictly inside banner_h!)
	var camp_x := floorf((w * 0.42) / 2.0) * 2.0
	draw_rect(Rect2(camp_x - 10.0, banner_h - 4.0, 20.0, 2.0), Color(1.0, 0.72, 0.28, 0.24 if dark > 0.3 else 0.14))
	draw_circle(Vector2(camp_x, banner_h - 7.0), 5.5, Color(1.0, 0.74, 0.30, 0.18 if dark > 0.3 else 0.11))
	draw_rect(Rect2(camp_x - 2.0, banner_h - 6.0, 4.0, 2.0), Color("e8822e"))
	draw_rect(Rect2(camp_x, banner_h - 8.0, 2.0, 2.0), Color("ffd875"))

	var hq_x := floorf((w * 0.60) / 2.0) * 2.0
	var hq_y := banner_h - 4.0
	var tile_c := Color("3b444f").darkened(dark * 0.45)
	var wall_c := Color("ddd2bc").darkened(dark * 0.52)
	var win_c := Color("f8d67a")
	draw_rect(Rect2(hq_x - 12.0, hq_y - 8.0, 24.0, 8.0), wall_c)
	draw_rect(Rect2(hq_x - 2.0, hq_y - 6.0, 4.0, 4.0), win_c)
	draw_rect(Rect2(hq_x - 8.0, hq_y - 6.0, 4.0, 2.0), win_c)
	draw_rect(Rect2(hq_x + 4.0, hq_y - 6.0, 4.0, 2.0), win_c)
	draw_rect(Rect2(hq_x - 16.0, hq_y - 10.0, 32.0, 2.0), tile_c)
	draw_rect(Rect2(hq_x - 12.0, hq_y - 12.0, 24.0, 2.0), tile_c)
	if env_camp_level >= 10:
		draw_rect(Rect2(hq_x - 8.0, hq_y - 16.0, 16.0, 4.0), wall_c)
		draw_rect(Rect2(hq_x - 2.0, hq_y - 14.0, 4.0, 2.0), win_c)
		draw_rect(Rect2(hq_x - 10.0, hq_y - 18.0, 20.0, 2.0), tile_c)
		if env_camp_level >= 20:
			draw_rect(Rect2(hq_x - 4.0, hq_y - 20.0, 8.0, 2.0), Color("d9ad52"))

	# Seasonal snow / sakura flecks across the horizon
	if snow > 0.25:
		for pt in [Vector2(0.36, 12), Vector2(0.52, 8), Vector2(0.66, 16), Vector2(0.76, 10)]:
			draw_rect(Rect2(floorf(w * pt.x), pt.y, 2.0, 2.0), Color(0.96, 0.98, 1.0, 0.78))
	elif env_season == 0:
		for pt in [Vector2(0.35, 14), Vector2(0.55, 10), Vector2(0.70, 16)]:
			draw_rect(Rect2(floorf(w * pt.x), pt.y, 2.0, 1.5), Color(0.97, 0.78, 0.83, 0.75))

	# Seamless 3px woodblock seam melting banner into warm washi paper below
	draw_rect(Rect2(0.0, banner_h - 2.0, w, 2.0), Color(paper.r, paper.g, paper.b, 0.55))
	draw_rect(Rect2(0.0, banner_h, w, 2.0), Color(0.14, 0.10, 0.06, 0.06))

	# 2. Frosted warm-washi clickable micro-tags for Top-Left Lv & Weather inside the sky banner!
	for item in [camp_button, almanac_button]:
		var btn: Button = item
		if not is_instance_valid(btn) or not btn.visible:
			continue
		var r := Rect2(btn.get_global_rect().position - global_position, btn.size)
		var hov: bool = btn.is_hovered() or (btn.has_focus() and UI.is_keyboard_focus_visible())
		draw_rect(Rect2(r.position + Vector2(0.0, 1.0), r.size), Color(0.08, 0.05, 0.03, 0.22))
		draw_rect(r, Color("fbf6ea") if hov else Color("f6efe0eb"))
		draw_rect(Rect2(r.position.x + 1.0, r.position.y, r.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.90))
		_draw_chevron(r.end.x - 5.5 + (1.0 if hov else 0.0), r.get_center().y, Color("9e4232") if hov else Color("8b7c68"))

	# 3. Left quiet bookmark status accent beside Heading
	var accent := Color("b04833") if in_activity else Color("526d4a")
	if is_instance_valid(heading_row):
		var hy := heading_row.get_global_rect().position.y - global_position.y
		draw_rect(Rect2(6.0, hy + 4.0, 2.5, 13.0), accent)

	# 4. Subtle footer hairline divider + hover highlight on clickable resource readout
	var footer_y := h - 40.0
	draw_rect(Rect2(14.0, footer_y, w - 28.0, 1.0), Color(0.45, 0.37, 0.27, 0.13))
	if _resources_hovered and is_instance_valid(resources) and not resources.source_text.is_empty():
		var rpos := resources.get_global_rect().position - global_position
		var padding := 5.0
		var content_width := minf(resources.get_content_width(), resources.size.x)
		var rr := Rect2(rpos.x - padding, rpos.y - 1.0, content_width + 2.0 * padding, resources.size.y + 2.0)
		draw_rect(Rect2(rr.position + Vector2(0.0, 1.0), rr.size), Color(0.14, 0.10, 0.05, 0.09))
		draw_rect(rr, Color("fbf6ea"))
		draw_rect(Rect2(rr.position.x + 1.0, rr.position.y, rr.size.x - 2.0, 1.0), Color(1.0, 0.99, 0.96, 0.88))


func finish_session_reset(_snapshot: Dictionary) -> void:
	clear_team_status()
