extends VBoxContainer
## Shrine Ema Rack collection: hanging hinoki plaques on a wooden temple rack + sculpted tally progress bar.
const OverlayScroll = preload("res://scripts/views/overlay_scroll_container.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
const Card = preload("res://scripts/views/achievement_card.gd")
const Data = preload("res://scripts/models/game_data.gd")
const CATEGORY_ICONS := {
	0: preload("res://assets/ui/icons/frames/achievement_categories/achievement_all.png"),
	1: preload("res://assets/ui/icons/frames/achievement_categories/achievement_camp.png"),
	2: preload("res://assets/ui/icons/frames/achievement_categories/achievement_training.png"),
	3: preload("res://assets/ui/icons/frames/achievement_categories/achievement_journey.png"),
	4: preload("res://assets/ui/icons/frames/achievement_categories/achievement_secret.png"),
	5: preload("res://assets/ui/icons/frames/achievement_categories/achievement_almanac.png"),
}
const MAX_GRID_COLUMNS := 5

signal claim_requested(id: String)
signal sound_requested(kind: String)

var summary: Label
var progress_caption: Label
var stage_label: Label
var overall: ProgressBar
var progress_box: HBoxContainer
var pad_r: Control
var scroll: ScrollContainer
var rack_host: MarginContainer
var sections: GridContainer
var empty: Label
var tabs: HFlowContainer
var cards := {}
var stage_boxes := {}
var grid_spacers: Array[Control] = []
var latest := {}
var motion_enabled := true
var selected_stage := 0
var shrine_theme := false
var overall_track: StyleBoxFlat
var overall_fill: StyleBoxFlat

var _vfx_overlay: Control
var _daylight := Vector3.ZERO
var _public_complete := false
var _keyboard_nav_active := false
var _pending_ids := {}
var _has_pending_claimable := false
var _progress_hovered := false
var _pending_clock := 0.0
var _pending_pulse := 0.5
var _pending_jump_cursor := -1
var _bar_visual_ratio := 0.0
var _bar_target_ratio := 0.0
var _bar_pulse := 0.0
var _bar_tween: Tween
var _stage_tween: Tween
var _particles: Array[Dictionary] = []
var _popups: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 20261126
	add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	header.name = "AchievementHeader"
	header.add_theme_constant_override("separation", 12)
	add_child(header)

	# Left sculpted shrine tally plaque (borderless warm carved wood tablet + miniature ema crest + recessed lacquer gauge).
	var progress := HBoxContainer.new()
	progress.name = "PublicProgress"
	progress.add_theme_constant_override("separation", 10)
	progress.custom_minimum_size = Vector2(0, 36)
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress.mouse_filter = Control.MOUSE_FILTER_STOP
	progress.tooltip_text = "公开成就完成度；秘闻单独记录。达成后可在卡片上领取奖励。"
	progress.draw.connect(_draw_progress_tray)
	progress.gui_input.connect(_on_progress_box_input)
	progress.mouse_entered.connect(func():
		_progress_hovered = true
		progress.queue_redraw())
	progress.mouse_exited.connect(func():
		_progress_hovered = false
		progress.queue_redraw())
	progress_box = progress
	header.add_child(progress)

	var pad_l := Control.new()
	pad_l.custom_minimum_size = Vector2(22, 0)
	pad_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_child(pad_l)

	progress_caption = Label.new()
	progress_caption.text = "功绩录"
	UI.Typography.apply(progress_caption, &"caption")
	progress_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_child(progress_caption)

	overall = ProgressBar.new()
	overall.custom_minimum_size = Vector2(188, 13)
	overall.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	overall.show_percentage = false
	overall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overall_track = StyleBoxFlat.new()
	overall_track.bg_color = Color("261b13")
	overall_track.set_corner_radius_all(4)
	overall_track.set_border_width_all(0)
	overall_fill = StyleBoxFlat.new()
	overall_fill.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	overall.add_theme_stylebox_override("background", overall_track)
	overall.add_theme_stylebox_override("fill", overall_fill)
	overall.draw.connect(_draw_overall_bar)
	progress.add_child(overall)

	summary = Label.new()
	summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.Typography.apply(summary, &"section")
	summary.tooltip_text = "公开成就完成度；秘闻单独记录。达成后可在卡片上领取奖励。"
	progress.add_child(summary)

	pad_r = Control.new()
	pad_r.custom_minimum_size = Vector2(6, 0)
	pad_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.add_child(pad_r)

	stage_label = Label.new()
	stage_label.name = "StageCaption"
	stage_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stage_label.custom_minimum_size = Vector2(0, 0)
	stage_label.clip_text = false
	stage_label.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.Typography.apply(stage_label, &"caption")
	header.add_child(stage_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(spacer)

	tabs = HFlowContainer.new()
	tabs.name = "CategoryTabs"
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 4)
	tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(tabs)
	_add_stage(0, "全部", "")
	for stage in Data.ACHIEVEMENT_STAGES:
		_add_stage(int(stage.id), str(stage.name), str(stage.note))
	tabs.custom_minimum_size.x = 8 * maxi(0, tabs.get_child_count() - 1)
	for button in tabs.get_children():
		tabs.custom_minimum_size.x += button.get_combined_minimum_size().x

	# Scrolling wooden Shrine Ema Rack (绘马挂架) synced directly to every row of plaques.
	scroll = OverlayScroll.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = true
	add_child(scroll)

	rack_host = MarginContainer.new()
	rack_host.name = "EmaRack"
	rack_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rack_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rack_host.add_theme_constant_override("margin_left", 18)
	rack_host.add_theme_constant_override("margin_right", 18)
	rack_host.add_theme_constant_override("margin_top", 28)
	rack_host.add_theme_constant_override("margin_bottom", 16)
	rack_host.draw.connect(_draw_ema_rack)
	scroll.add_child(rack_host)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rack_host.add_child(content)

	sections = GridContainer.new()
	sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sections.add_theme_constant_override("h_separation", 10)
	sections.add_theme_constant_override("v_separation", 16)
	sections.sort_children.connect(rack_host.queue_redraw)
	content.add_child(sections)

	for i in MAX_GRID_COLUMNS:
		var grid_spacer := Control.new()
		grid_spacer.name = "GridSpacer%d" % i
		grid_spacer.set_meta("grid_spacer", true)
		grid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid_spacer.focus_mode = Control.FOCUS_NONE
		grid_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid_spacer.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid_spacer.custom_minimum_size = Vector2(220, 0)
		grid_spacer.visible = false
		sections.add_child(grid_spacer)
		grid_spacers.append(grid_spacer)

	empty = Label.new()
	empty.text = "暂无符合条件的成就"
	empty.hide()
	content.add_child(empty)

	# Page-level VFX overlay rendered above the scroll area (floating reward pills & celebration embers).
	_vfx_overlay = Control.new()
	_vfx_overlay.name = "ClaimVfxOverlay"
	_vfx_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vfx_overlay.clip_contents = true
	_vfx_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_vfx_overlay.draw.connect(_draw_vfx_overlay)
	add_child(_vfx_overlay)

	scroll.resized.connect(_apply_columns)
	scroll.get_v_scroll_bar().value_changed.connect(_on_scroll_changed)
	scroll.get_v_scroll_bar().changed.connect(_on_scroll_changed)
	sort_children.connect(_sync_vfx_overlay_bounds)
	resized.connect(_on_resized)
	visibility_changed.connect(_on_visibility_changed)
	get_window().visibility_changed.connect(_on_visibility_changed)
	set_process(false)
	set_shrine_theme(shrine_theme)


func _input(event: InputEvent) -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not get_window().visible:
		return
	if event is InputEventMouseButton and event.pressed:
		_set_keyboard_nav_active(false)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return
		if event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_END]:
			_set_keyboard_nav_active(true)
		elif not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed:
			if event.keycode in [KEY_Q, KEY_BRACKETLEFT]:
				_step_stage(-1)
				get_viewport().set_input_as_handled()
			elif event.keycode in [KEY_E, KEY_BRACKETRIGHT]:
				_step_stage(1)
				get_viewport().set_input_as_handled()


func _set_keyboard_nav_active(active: bool) -> void:
	if _keyboard_nav_active == active:
		return
	_keyboard_nav_active = active
	for card in cards.values():
		card.panel.set_keyboard_focus_visible(active)


func _step_stage(delta: int) -> void:
	var order: Array[int] = [0]
	for stage in Data.ACHIEVEMENT_STAGES:
		order.append(int(stage.id))
	var current := order.find(selected_stage)
	var next_idx := posmod((current if current >= 0 else 0) + delta, order.size())
	select_stage(order[next_idx], true)
	if _keyboard_nav_active:
		var ordered := _visible_cards_in_order()
		if not ordered.is_empty():
			ordered[0].panel.grab_focus()


func set_environment(new_daylight: Vector3) -> void:
	if _daylight.is_equal_approx(new_daylight):
		return
	_daylight = new_daylight
	if is_instance_valid(rack_host):
		rack_host.queue_redraw()
	if is_instance_valid(progress_box):
		progress_box.queue_redraw()
	if is_instance_valid(overall):
		overall.queue_redraw()


func _on_resized() -> void:
	_apply_columns()
	_sync_vfx_overlay_bounds()


func _on_scroll_changed(_v: float = 0.0) -> void:
	if is_instance_valid(_vfx_overlay):
		_vfx_overlay.queue_redraw()


func _on_progress_box_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _has_pending_claimable:
		sound_requested.emit("ema_tap")
		show_pending_reward(true)


func _sync_vfx_overlay_bounds() -> void:
	if _vfx_overlay != null:
		_vfx_overlay.position = Vector2.ZERO
		_vfx_overlay.size = size
		_vfx_overlay.queue_redraw()


func _on_visibility_changed() -> void:
	if not is_inside_tree() or not is_visible_in_tree() or not get_window().visible:
		_clear_vfx()
	_sync_processing()


func _sync_processing() -> void:
	var active := is_inside_tree() and is_visible_in_tree() and get_window().visible and motion_enabled and (_has_pending_claimable or not _particles.is_empty() or not _popups.is_empty())
	set_process(active)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if _has_pending_claimable:
		_pending_clock += dt
		var pulse := 0.5 + 0.5 * sin(_pending_clock * 2.8)
		_pending_pulse = pulse
		for card in cards.values():
			if card.panel.visible and card.panel.pending_state and not card.panel.claim_blocked_state:
				card.panel.set_pending_pulse(pulse)
		if is_instance_valid(progress_box):
			progress_box.queue_redraw()
		for stage_id in stage_boxes:
			if stage_id != 0 and stage_id != selected_stage and int(stage_boxes[stage_id].get("pending", 0)) > 0:
				stage_boxes[stage_id].button.queue_redraw()
	if not _particles.is_empty() or not _popups.is_empty():
		var alive_p: Array[Dictionary] = []
		for p in _particles:
			p.life = float(p.life) + dt
			if float(p.life) < float(p.max_life):
				var vel := Vector2(p.vel)
				vel.x += sin(_pending_clock * 8.0 + float(p.swirl)) * 18.0 * dt
				vel.y *= (1.0 - 1.1 * dt)
				p.vel = vel
				p.pos = Vector2(p.pos) + vel * dt
				alive_p.append(p)
		_particles = alive_p

		var alive_pop: Array[Dictionary] = []
		for pop in _popups:
			pop.life = float(pop.life) + dt
			if float(pop.life) < float(pop.max_life):
				alive_pop.append(pop)
		_popups = alive_pop
		if is_instance_valid(_vfx_overlay):
			_vfx_overlay.queue_redraw()
	_sync_processing()


func _draw_progress_tray() -> void:
	if progress_box == null:
		return
	var s := progress_box.size
	if s.x < 40.0 or s.y < 16.0:
		return
	# Sculpted borderless warm sandalwood tally tablet with soft elevation shadow & directional catch-light.
	var box := StyleBoxFlat.new()
	var hover_lift := _progress_hovered and _has_pending_claimable
	box.bg_color = (Color("614a35") if hover_lift else Color("513d2c")) if shrine_theme else (Color("f5ebd7") if hover_lift else Color("ece1cb"))
	box.set_border_width_all(0)
	box.border_width_top = 1
	box.border_color = Color(0.98, 0.88, 0.68, (0.38 if hover_lift else 0.24) if shrine_theme else (0.90 if hover_lift else 0.72))
	box.shadow_size = 7 if hover_lift else 5
	box.shadow_offset = Vector2(0, 3 if hover_lift else 2)
	box.shadow_color = Color(0.06, 0.04, 0.02, 0.34 if shrine_theme else 0.16)
	box.set_corner_radius_all(6)
	progress_box.draw_style_box(box, Rect2(Vector2.ZERO, s))
	# Miniature pixel-crisp hanging Ema crest emblem on the left side of the tally tablet.
	var cx := 15.0
	var cy := s.y * 0.5 + 1.0
	if _has_pending_claimable:
		var glow := _pending_pulse if motion_enabled else 0.6
		progress_box.draw_circle(Vector2(cx, cy), 8.5 + glow * 2.2, Color(0.98, 0.80, 0.38, 0.14 + 0.14 * glow))
	if _bar_pulse > 0.01:
		progress_box.draw_circle(Vector2(cx, cy), 9.5 + (1.0 - _bar_pulse) * 4.0, Color(0.96, 0.78, 0.42, 0.28 * _bar_pulse))
	var ema_pts := PackedVector2Array([
		Vector2(cx, cy - 8.5),
		Vector2(cx + 7.5, cy - 3.5),
		Vector2(cx + 6.5, cy + 7.5),
		Vector2(cx - 6.5, cy + 7.5),
		Vector2(cx - 7.5, cy - 3.5),
	])
	progress_box.draw_colored_polygon(ema_pts, Color("efe3c7") if shrine_theme else Color("a84934"))
	progress_box.draw_circle(Vector2(cx, cy - 5.2), 1.4, Color("b84430") if shrine_theme else Color("f6e8c8"))
	progress_box.draw_rect(Rect2(cx - 2.5, cy - 0.5, 5.0, 4.5), Color("b84430") if shrine_theme else Color("f6e8c8"))

	# Dedicated gilded vermilion "满" completion seal on the right side once all 15 public achievements are unlocked.
	if _public_complete:
		var sx := s.x - 15.0
		var sy := s.y * 0.5
		var seal_r := Rect2(sx - 7.0, sy - 7.0, 14.0, 14.0)
		progress_box.draw_rect(seal_r, Color("a63c2b"), true)
		progress_box.draw_rect(seal_r, Color("e8bf68", 0.85), false, 1.0)
		var font: Font = Typography.SECTION
		var glyph := "满"
		var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		progress_box.draw_string(font, Vector2(sx - tw * 0.5, sy + 3.4), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fbf0d2"))


func _draw_overall_bar() -> void:
	if overall == null:
		return
	var s := overall.size
	if s.x < 20.0 or s.y < 6.0:
		return
	var ratio := clampf(_bar_visual_ratio if motion_enabled else (float(overall.value) / maxf(1.0, float(overall.max_value))), 0.0, 1.0)
	# Recessed carved timber channel: soft top inner AO + warm bottom rim catch-light.
	overall.draw_rect(Rect2(2.0, 0.0, s.x - 4.0, 2.0), Color(0.03, 0.02, 0.01, 0.48 if shrine_theme else 0.18))
	overall.draw_rect(Rect2(2.0, s.y - 1.0, s.x - 4.0, 1.0), Color(0.94, 0.82, 0.60, 0.22 if shrine_theme else 0.58))
	# Rich multi-stop lacquer fill (vermilion -> warm persimmon -> gilded amber, or full gilded gold when 15/15).
	var inner_w := maxf(0.0, s.x - 4.0)
	var fill_w := floorf(inner_w * ratio)
	if fill_w >= 2.0:
		var c_left := Color("cf8a3a") if _public_complete else (Color("bd4931") if shrine_theme else Color("9e4430"))
		var c_mid := Color("ebc064") if _public_complete else (Color("df843d") if shrine_theme else Color("c97436"))
		var c_right := Color("fae29d") if _public_complete else (Color("f0be64") if shrine_theme else Color("df9f4a"))
		var mid_x := 2.0 + fill_w * 0.55
		overall.draw_polygon(
			PackedVector2Array([Vector2(2.0, 2.0), Vector2(mid_x, 2.0), Vector2(mid_x, s.y - 2.0), Vector2(2.0, s.y - 2.0)]),
			PackedColorArray([c_left, c_mid, c_mid.darkened(0.16), c_left.darkened(0.16)])
		)
		overall.draw_polygon(
			PackedVector2Array([Vector2(mid_x, 2.0), Vector2(2.0 + fill_w, 2.0), Vector2(2.0 + fill_w, s.y - 2.0), Vector2(mid_x, s.y - 2.0)]),
			PackedColorArray([c_mid, c_right, c_right.darkened(0.14), c_mid.darkened(0.16)])
		)
		overall.draw_rect(Rect2(2.0, 2.0, fill_w, 2.0), Color(1.0, 0.96, 0.82, 0.48 + 0.26 * _bar_pulse))
		if ratio > 0.02 and ratio < 0.99:
			overall.draw_rect(Rect2(maxf(2.0, 2.0 + fill_w - 2.5), 2.0, 2.5, s.y - 4.0), Color(1.0, 0.95, 0.76, 0.72 + 0.25 * _bar_pulse))
	for step_i in range(1, 5):
		var tx := floorf(2.0 + inner_w * float(step_i) / 5.0)
		var passed := (tx - 2.0) <= fill_w
		var tick_col := Color(1.0, 0.94, 0.76, 0.45) if passed else (Color(0.92, 0.78, 0.56, 0.16) if shrine_theme else Color(0.32, 0.24, 0.16, 0.22))
		overall.draw_rect(Rect2(tx, 2.0, 1.0, s.y - 4.0), tick_col)


func _draw_ema_rack() -> void:
	if rack_host == null or sections == null:
		return
	var s := rack_host.size
	var h := maxf(s.y, scroll.size.y)
	if s.x < 80.0 or h < 40.0:
		return

	var night := clampf(_daylight.x, 0.0, 1.0)
	var twilight := clampf(_daylight.y, 0.0, 1.0)

	# 1. Kyoto cedar shrine backboard subtly responding to camp daylight (bright sunlit wood -> dusk persimmon -> cozy night lantern indigo-walnut).
	var top_wall := Color("4c3a2a") if shrine_theme else Color("e1d7c3")
	var bot_wall := Color("392a1e") if shrine_theme else Color("d4c8b0")
	if shrine_theme:
		top_wall = top_wall.lerp(Color("5b3d28"), twilight * 0.45).lerp(Color("342922"), night * 0.42)
		bot_wall = bot_wall.lerp(Color("452c1e"), twilight * 0.40).lerp(Color("261d17"), night * 0.48)
	rack_host.draw_polygon(
		PackedVector2Array([Vector2(0.0, 0.0), Vector2(s.x, 0.0), Vector2(s.x, h), Vector2(0.0, h)]),
		PackedColorArray([top_wall, top_wall, bot_wall, bot_wall])
	)
	var slat_w := 74.0
	var sx := 14.0
	var slat_i := 0
	while sx < s.x - 14.0:
		var shade := Color(0.06, 0.04, 0.02, 0.055) if shrine_theme else Color(0.32, 0.24, 0.15, 0.025)
		var sheen := Color(0.98, 0.88, 0.68, 0.018) if shrine_theme else Color(1.0, 0.99, 0.94, 0.04)
		if slat_i % 2 == 0:
			rack_host.draw_rect(Rect2(sx, 0.0, minf(slat_w, s.x - 14.0 - sx), h), sheen)
		rack_host.draw_rect(Rect2(sx, 0.0, 1.0, h), shade)
		sx += slat_w
		slat_i += 1
	# Warm overhead shrine lantern wash (intensifies gently at dusk and night so upper plaques glow cozily).
	var wash_alpha := (0.11 + twilight * 0.07 + night * 0.10) if shrine_theme else 0.045
	var wash_col := Color(0.99, 0.78, 0.42).lerp(Color(0.98, 0.66, 0.34), twilight * 0.4)
	rack_host.draw_polygon(
		PackedVector2Array([Vector2(14.0, 0.0), Vector2(s.x - 14.0, 0.0), Vector2(s.x - 14.0, minf(h, 280.0)), Vector2(14.0, minf(h, 280.0))]),
		PackedColorArray([Color(wash_col, wash_alpha), Color(wash_col, wash_alpha), Color(wash_col, 0.0), Color(wash_col, 0.0)])
	)
	if shrine_theme and (night > 0.15 or twilight > 0.25):
		var pool_a := clampf(night * 0.14 + twilight * 0.08, 0.0, 0.16)
		for lx in [s.x * 0.28, s.x * 0.72]:
			rack_host.draw_circle(Vector2(lx, 56.0), 110.0, Color(1.0, 0.80, 0.44, pool_a * 0.45))
			rack_host.draw_circle(Vector2(lx, 46.0), 62.0, Color(1.0, 0.86, 0.56, pool_a * 0.55))

	# Rich warm walnut-cedar timber palette for beams, pillars, and cylindrical hanging rails.
	var wood_hi := Color("9a7753") if shrine_theme else Color("cdb794")
	var wood_mid := Color("6d5036") if shrine_theme else Color("b29872")
	var wood_lo := Color("432f1e") if shrine_theme else Color("8e7450")

	# 2. Architectural Shrine Eaves Lintel (笠木 + 贯木) at the top of the wooden Ema stand.
	var kasagi_h := 7.0
	var nuki_y := 10.0
	var nuki_h := 5.0
	var lintel_end := nuki_y + nuki_h
	rack_host.draw_rect(Rect2(0.0, lintel_end, s.x, 7.0), Color(0.05, 0.03, 0.02, 0.26))
	rack_host.draw_rect(Rect2(0.0, lintel_end + 7.0, s.x, 5.0), Color(0.05, 0.03, 0.02, 0.10))
	rack_host.draw_rect(Rect2(0.0, nuki_y, s.x, nuki_h), wood_mid)
	rack_host.draw_rect(Rect2(0.0, nuki_y, s.x, 1.5), wood_hi)
	rack_host.draw_rect(Rect2(0.0, nuki_y + nuki_h - 1.5, s.x, 1.5), wood_lo)
	rack_host.draw_rect(Rect2(0.0, kasagi_h, s.x, nuki_y - kasagi_h), Color(0.06, 0.04, 0.02, 0.36))
	rack_host.draw_rect(Rect2(0.0, 0.0, s.x, kasagi_h), wood_mid)
	rack_host.draw_rect(Rect2(0.0, 0.0, s.x, 2.0), wood_hi)
	rack_host.draw_rect(Rect2(0.0, kasagi_h - 2.0, s.x, 2.0), wood_lo)

	# 3. Dynamic per-row horizontal cylindrical cedar hanging rails (横挂木) + at most 1 grounded lower rail.
	var parent_ctrl: Control = sections.get_parent() as Control
	var grid_offset: Vector2 = sections.position + (parent_ctrl.position if parent_ctrl != null else Vector2.ZERO)
	var row_ys: Array[float] = []
	var peg_points: Array[Vector2] = []
	var card_h := 98.0
	for child in sections.get_children():
		if not child is Control or not child.visible or child.has_meta("grid_spacer"):
			continue
		var c: Control = child
		if c.size.y < 10.0:
			continue
		card_h = maxf(card_h, c.size.y)
		var top_y: float = grid_offset.y + c.position.y
		var matched := false
		for existing in row_ys:
			if absf(existing - top_y) < 8.0:
				matched = true
				break
		if not matched:
			row_ys.append(top_y)
		peg_points.append(Vector2(grid_offset.x + c.position.x + c.size.x * 0.5, top_y))

	row_ys.sort()
	var row_stride := card_h + float(sections.get_theme_constant("v_separation"))
	var active_count := row_ys.size()
	var all_rail_rows: Array[float] = row_ys.duplicate()
	if active_count == 0:
		var y0 := grid_offset.y
		if y0 < h - 42.0:
			all_rail_rows.append(y0)
		if y0 + row_stride < h - 42.0:
			all_rail_rows.append(y0 + row_stride)
	else:
		var trailing_y: float = all_rail_rows[all_rail_rows.size() - 1] + row_stride
		if trailing_y < h - 38.0:
			all_rail_rows.append(trailing_y)

	for idx in all_rail_rows.size():
		var row_y: float = all_rail_rows[idx]
		var is_trailing := idx >= active_count
		var rail_alpha := 0.52 if is_trailing else 1.0
		var rail_y := floorf(row_y - 4.0)
		var rail_h := 7.0
		rack_host.draw_rect(Rect2(10.0, rail_y + rail_h, s.x - 20.0, 5.0), Color(0.05, 0.03, 0.02, 0.28 * rail_alpha))
		rack_host.draw_rect(Rect2(10.0, rail_y + rail_h + 5.0, s.x - 20.0, 4.0), Color(0.05, 0.03, 0.02, 0.11 * rail_alpha))
		rack_host.draw_rect(Rect2(10.0, rail_y, s.x - 20.0, 2.0), Color(wood_hi, rail_alpha))
		rack_host.draw_rect(Rect2(10.0, rail_y + 2.0, s.x - 20.0, 3.0), Color(wood_mid, rail_alpha))
		rack_host.draw_rect(Rect2(10.0, rail_y + 5.0, s.x - 20.0, 2.0), Color(wood_lo, rail_alpha))

	# Carved brass hanging pegs (挂钉) centered on the rail right where each Ema cord loops over.
	for pt in peg_points:
		var py := floorf(pt.y - 1.5)
		rack_host.draw_circle(Vector2(pt.x, py + 1.5), 2.8, Color(0.05, 0.03, 0.02, 0.36))
		rack_host.draw_circle(Vector2(pt.x, py), 2.4, Color("c8a466") if shrine_theme else Color("7c6242"))
		rack_host.draw_circle(Vector2(pt.x - 0.5, py - 0.5), 1.0, Color("f6e3b4") if shrine_theme else Color("dfd0ad"))

	# 4. Left & right vertical cedar support pillars (立柱) + bottom timber sill (下框) grounding the Ema rack.
	var pillar_w := 12.0
	var sill_h := 9.0
	rack_host.draw_rect(Rect2(pillar_w, lintel_end, 6.0, h - lintel_end), Color(0.05, 0.03, 0.02, 0.22))
	rack_host.draw_rect(Rect2(s.x - pillar_w - 6.0, lintel_end, 6.0, h - lintel_end), Color(0.05, 0.03, 0.02, 0.22))
	rack_host.draw_rect(Rect2(0.0, h - sill_h, s.x, sill_h), wood_mid)
	rack_host.draw_rect(Rect2(0.0, h - sill_h, s.x, 2.0), wood_hi)
	rack_host.draw_rect(Rect2(0.0, h - 2.0, s.x, 2.0), wood_lo)
	rack_host.draw_rect(Rect2(0.0, kasagi_h, pillar_w, h - kasagi_h), wood_mid)
	rack_host.draw_rect(Rect2(0.0, kasagi_h, 2.5, h - kasagi_h), wood_lo)
	rack_host.draw_rect(Rect2(pillar_w - 2.5, kasagi_h, 2.5, h - kasagi_h), wood_hi)
	rack_host.draw_rect(Rect2(s.x - pillar_w, kasagi_h, pillar_w, h - kasagi_h), wood_mid)
	rack_host.draw_rect(Rect2(s.x - pillar_w, kasagi_h, 2.5, h - kasagi_h), wood_hi)
	rack_host.draw_rect(Rect2(s.x - 2.5, kasagi_h, 2.5, h - kasagi_h), wood_lo)
	var metal := Color("34271d") if shrine_theme else Color("5c4935")
	var stud := Color("dfb972") if shrine_theme else Color("e8d29c")
	for bx in [0.0, s.x - pillar_w]:
		rack_host.draw_rect(Rect2(bx, 0.0, pillar_w, kasagi_h), metal)
		rack_host.draw_circle(Vector2(bx + pillar_w * 0.5, kasagi_h * 0.5), 1.3, stud)
	for idx in all_rail_rows.size():
		var jy := floorf(all_rail_rows[idx] - 2.0)
		var ja := 0.52 if idx >= active_count else 1.0
		rack_host.draw_rect(Rect2(3.5, jy, 5.0, 3.0), Color(wood_lo, ja))
		rack_host.draw_rect(Rect2(s.x - 8.5, jy, 5.0, 3.0), Color(wood_lo, ja))


## Shrine wooden-tag (木札) category style: warm inlaid hinoki wood at rest, deep vermilion lacquer when active.
func _category_style(active: bool, hover: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("8d3626") if active else Color("f3e8d0") if hover else Color("e5d8bc")
	style.set_border_width_all(0)
	if active:
		style.border_width_bottom = 3
		style.border_color = Color("5a1e14")
	else:
		style.border_width_top = 1
		style.border_color = Color(1.0, 0.96, 0.86, 0.52)
	style.shadow_size = 3 if active else 2
	style.shadow_offset = Vector2(0, 1)
	style.shadow_color = Color(0.06, 0.04, 0.02, 0.34 if active else 0.24)
	style.set_corner_radius_all(3)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, 5)
	return style


func _add_stage(id: int, caption: String, note: String) -> void:
	var button := Button.new()
	button.theme_type_variation = "UtilityButton"
	button.toggle_mode = true
	button.name = "Category%d" % id
	button.set_meta("ui_custom_audio", true)
	button.clip_text = true
	button.custom_minimum_size = Vector2(40, 40)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.icon = CATEGORY_ICONS[id]
	button.expand_icon = true
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_constant_override("icon_max_width", 26)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, _category_style(state in ["pressed", "hover_pressed"], state in ["hover", "hover_pressed"]))
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Color("b28b4d")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(3)
	button.add_theme_stylebox_override("focus", focus)
	var title := caption.get_slice("·", 1).strip_edges() if caption.contains("·") else caption
	button.tooltip_text = "全部成就" if id == 0 else title + "\n" + note
	button.set_pressed_no_signal(id == 0)
	button.pressed.connect(func(): select_stage(id, true))
	button.draw.connect(_draw_category_tag_detail.bind(button, id))
	tabs.add_child(button)
	stage_boxes[id] = {"button": button, "caption": title, "note": note, "ids": [], "secret": id == 4, "pending": 0}


func _draw_category_tag_detail(button: Button, stage_id: int) -> void:
	var s := button.size
	if s.x < 18.0 or s.y < 18.0:
		return
	var active := button.button_pressed
	# Carved wooden-tag eyelet stud & soft horizontal timber grain inside each category tag.
	var cx := s.x * 0.5
	button.draw_circle(Vector2(cx, 4.0), 1.4, Color("3c2b1e", 0.55 if active else 0.38))
	button.draw_circle(Vector2(cx, 3.7), 0.7, Color("e6c88a", 0.45 if active else 0.55))
	var grain_col := Color(0.24, 0.16, 0.08, 0.08) if not active else Color(1.0, 0.88, 0.74, 0.07)
	button.draw_line(Vector2(5.0, s.y * 0.34), Vector2(s.x - 5.0, s.y * 0.34), grain_col, 1.0)
	button.draw_line(Vector2(7.0, s.y * 0.72), Vector2(s.x - 7.0, s.y * 0.72), grain_col, 1.0)
	if stage_id == 0 or active or not stage_boxes.has(stage_id):
		return
	var pending_count := int(stage_boxes[stage_id].get("pending", 0))
	if pending_count <= 0:
		return
	var pt := Vector2(s.x - 7.5, 7.5)
	var pulse := _pending_pulse if motion_enabled else 0.5
	if motion_enabled:
		button.draw_circle(pt, 3.7 + 1.1 * pulse, Color("d85438", 0.18 * pulse))
	button.draw_circle(pt, 3.3, Color("eadec4"))
	button.draw_circle(pt, 2.5, Color("c13e28"))
	button.draw_circle(pt + Vector2(-0.7, -0.7), 0.8, Color("ffd9b3", 0.78))


func select_stage(id: int, interactive := false) -> void:
	var changed := selected_stage != id
	selected_stage = id
	for stage in stage_boxes:
		stage_boxes[stage].button.set_pressed_no_signal(stage == id)
		stage_boxes[stage].button.queue_redraw()
	if interactive:
		sound_requested.emit("ema_tap")
	_apply_filter(true, interactive and changed)
	_update_stage_header(interactive and changed)


func show_pending_reward(cycle := false) -> void:
	var pending_list: Array[String] = []
	for row in latest.get("rows", []):
		if row.get("pending", false) and str(row.get("claim_reason", "")).is_empty():
			pending_list.append(str(row.id))
	if pending_list.is_empty():
		for row in latest.get("rows", []):
			if row.get("pending", false):
				pending_list.append(str(row.id))
	if pending_list.is_empty():
		_pending_jump_cursor = -1
		return
	_pending_jump_cursor = (_pending_jump_cursor + 1) % pending_list.size() if cycle else 0
	var target_id := pending_list[_pending_jump_cursor]
	select_stage(0)
	var panel: Control = cards[target_id].panel
	scroll.ensure_control_visible.call_deferred(panel)
	panel.play_wake_sway.call_deferred()


func render(data: Dictionary) -> void:
	if data == latest:
		return
	var initial := latest.is_empty()
	latest = data.duplicate(true)
	var unlocked := int(data.get("unlocked", 0))
	var total := maxi(1, int(data.get("total", 0)))
	var was_public_complete := _public_complete
	_public_complete = unlocked >= total and total > 0
	if pad_r != null:
		pad_r.custom_minimum_size.x = 26.0 if _public_complete else 6.0
	summary.text = "%d/%d" % [unlocked, int(data.get("total", 0))]
	overall.max_value = total
	overall.value = unlocked
	var prev_ratio := _bar_target_ratio
	_bar_target_ratio = clampf(float(unlocked) / float(total), 0.0, 1.0)
	if initial or not motion_enabled or not is_visible_in_tree():
		_bar_visual_ratio = _bar_target_ratio
	elif _bar_target_ratio != prev_ratio:
		_animate_overall_bar(_bar_target_ratio)

	var window := get_window() if is_inside_tree() else null
	var focus_owner: Control = window.gui_get_focus_owner() if window != null else null

	var newly_claimed_rows: Array[Dictionary] = []
	var newly_unlocked_count := 0
	var next_pending := {}
	_has_pending_claimable = false

	for row in data.get("rows", []):
		var id := str(row.id)
		if not cards.has(id):
			_build_card(row)
		var card: Dictionary = cards[id]
		var was_done: bool = card.badge.unlocked
		var was_pending: bool = bool(_pending_ids.get(id, false))
		var masked := bool(row.get("hidden", false)) and not bool(row.done)
		var pending := bool(row.get("pending", false))
		var claimed := bool(row.get("claimed", false))
		if pending:
			next_pending[id] = true
		var reason := str(row.get("claim_reason", ""))
		var claim_blocked := pending and not reason.is_empty()
		if pending and not claim_blocked:
			_has_pending_claimable = true

		card.title.text = str(row.name)
		card.description.text = str(row.desc)
		card.badge.configure(id, bool(row.done), bool(row.get("hidden", false)))

		card.claim.visible = pending
		card.claim.disabled = claim_blocked
		card.claim.mouse_filter = Control.MOUSE_FILTER_IGNORE if claim_blocked else Control.MOUSE_FILTER_STOP
		card.claim.text = "秘银已满" if claim_blocked else "领取"
		card.claim.tooltip_text = reason if claim_blocked else "领取%s的奖励" % row.name
		if pending:
			card.status.text = "待领取"
		elif claimed:
			card.status.text = "已领取"
		elif masked:
			card.status.text = "尚未发现"
		elif row.done:
			card.status.text = "已达成"
		else:
			card.status.text = "%d / %d" % [int(row.progress), int(row.goal)]

		# 4-state Ema typography hierarchy:
		# - Masked secret: blind wood plaque with centered "?" seal only.
		# - Claimed keepsake: centered title + description + top-right hanko seal (reward/status tucked in tooltip).
		# - Pending claim: reward + vermilion claim seal button own the bottom strip (no redundant full bar).
		# - In progress: calm reward preview + flush-right progress counter + fine progress bar.
		var keepsake := claimed
		card.column.visible = not masked
		card.column.alignment = BoxContainer.ALIGNMENT_CENTER if keepsake else BoxContainer.ALIGNMENT_BEGIN
		card.column.add_theme_constant_override("separation", 4 if keepsake else (3 if pending else 2))
		card.title.visible = not masked
		card.description.visible = not masked
		card.spacer.visible = not masked and not keepsake
		card.footer.visible = not masked and not keepsake
		card.reward.visible = not masked and not keepsake
		card.status.visible = not pending and not masked and not keepsake
		card.bar.visible = not masked and not claimed and not pending

		var status_font: Font = card.status.get_theme_font("font")
		card.status.custom_minimum_size.x = maxf(32.0, ceilf(status_font.get_string_size(card.status.text, HORIZONTAL_ALIGNMENT_RIGHT, -1, card.status.get_theme_font_size("font_size")).x) + 2.0)
		if claimed:
			card.status.add_theme_color_override("font_color", Color("667c5e"))
			card.title.add_theme_color_override("font_color", UI.INK)
			card.description.add_theme_color_override("font_color", Color("6b5d4c"))
			card.reward.add_theme_color_override("default_color", Color("6b7862"))
		elif pending:
			card.status.add_theme_color_override("font_color", Color("7a6d5c") if claim_blocked else UI.GREEN)
			card.title.add_theme_color_override("font_color", UI.INK)
			card.description.add_theme_color_override("font_color", Color("6d5e4b"))
			card.reward.add_theme_color_override("default_color", Color("7a6d5c") if claim_blocked else Color("3f6e42"))
		elif masked:
			card.status.add_theme_color_override("font_color", Color("8a7c69"))
			card.title.add_theme_color_override("font_color", Color("6a5d4c"))
			card.description.add_theme_color_override("font_color", Color("867967"))
			card.reward.add_theme_color_override("default_color", UI.MUTED)
		else:
			card.status.add_theme_color_override("font_color", Color("7c6d59"))
			card.title.add_theme_color_override("font_color", UI.INK)
			card.description.add_theme_color_override("font_color", UI.MUTED)
			card.reward.add_theme_color_override("default_color", Color("736552"))

		card.reward.set_value(str(row.get("reward_text", "")))
		card.bar.max_value = row.goal
		card.bar.value = row.goal if row.done else row.progress
		if claimed:
			card.fill.bg_color = Color("7b9c71", 0.52)
		elif row.done:
			card.fill.bg_color = Color("6b9464")
		else:
			card.fill.bg_color = Color("c4924a")
		card.panel.set_earned(bool(row.done), masked, pending, claim_blocked, bool(row.get("hidden", false)))
		if masked:
			card.panel.tooltip_text = "秘闻 · 尚未发现\n达成特定条件后显现"
		else:
			var block_note := "\n" + reason if claim_blocked else ""
			card.panel.tooltip_text = str(row.name) + "\n" + str(row.desc) + ("\n奖励 · " + card.reward.source_text if not card.reward.source_text.is_empty() else "") + "\n" + card.status.text + block_note

		if not initial:
			if was_pending and claimed:
				newly_claimed_rows.append(row)
			elif bool(row.done) and not was_done:
				newly_unlocked_count += 1
				card.badge.celebrate()
				card.panel.play_tap_sway()

	_pending_ids = next_pending
	_update_stage_counts()
	_apply_filter()
	_apply_columns()
	_update_stage_header(false)

	if not initial:
		var claimed_had_focus := false
		var last_claimed_panel: Control = null
		for claimed_row in newly_claimed_rows:
			var cid := str(claimed_row.id)
			var card: Dictionary = cards[cid]
			if focus_owner != null and (focus_owner == card.panel or card.panel.is_ancestor_of(focus_owner)):
				claimed_had_focus = true
			last_claimed_panel = card.panel
			card.badge.celebrate()
			card.panel.play_claim_animation()
			var reward_dict: Dictionary = claimed_row.get("reward", {})
			_spawn_claim_vfx(card.panel, str(claimed_row.get("reward_text", "")), reward_dict, bool(claimed_row.get("hidden", false)) or int(reward_dict.get("metals", 0)) > 0)
		if not newly_claimed_rows.is_empty() and _public_complete and (not was_public_complete or not _has_pending_claimable):
			sound_requested.emit("milestone_chime")
		if not newly_claimed_rows.is_empty() or newly_unlocked_count > 0:
			_pulse_overall_bar()
		if claimed_had_focus:
			_advance_focus_after_claim(last_claimed_panel)

	if not _has_pending_claimable:
		for card in cards.values():
			card.panel.set_pending_pulse(0.0)
	_sync_processing()
	overall.queue_redraw()
	progress_box.queue_redraw()


func _advance_focus_after_claim(fallback_panel: Control) -> void:
	for card in _visible_cards_in_order():
		if card.panel.pending_state and not card.panel.claim_blocked_state:
			card.panel.grab_focus()
			scroll.ensure_control_visible.call_deferred(card.panel)
			return
	if is_instance_valid(fallback_panel) and fallback_panel.visible:
		fallback_panel.grab_focus()


func _animate_overall_bar(target: float) -> void:
	if _bar_tween != null:
		_bar_tween.kill()
	_bar_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bar_tween.tween_method(func(v: float):
		_bar_visual_ratio = v
		overall.queue_redraw(), _bar_visual_ratio, target, 0.38)


func _pulse_overall_bar() -> void:
	if not motion_enabled or not is_visible_in_tree():
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		_bar_pulse = v
		progress_box.queue_redraw()
		overall.queue_redraw(), 1.0, 0.0, 0.55)


func _spawn_claim_vfx(panel: Control, reward_text: String, reward: Dictionary, special: bool) -> void:
	if not motion_enabled or not is_visible_in_tree() or not get_window().visible:
		return
	_sync_vfx_overlay_bounds()
	var local_rect := get_global_transform().affine_inverse() * panel.get_global_rect()
	var origin := local_rect.position + Vector2(local_rect.size.x * 0.5, local_rect.size.y * 0.42)
	var entries: Array[Dictionary] = []
	for key in ["gold", "wood", "metals"]:
		var amount := int(reward.get(key, 0))
		if amount > 0:
			var label_name := str({"gold": "金币", "wood": "木材", "metals": "秘银"}.get(key, key))
			entries.append({
				"icon": UI.icon(UI.resource_symbol(key)),
				"text": "%s +%d" % [label_name, amount],
			})
	if not entries.is_empty() or not reward_text.is_empty():
		_popups.append({
			"entries": entries,
			"fallback": reward_text.replace("×", "+"),
			"origin": Vector2(local_rect.position.x + local_rect.size.x * 0.56, maxf(68.0, local_rect.position.y + 18.0)),
			"life": 0.0,
			"max_life": 0.92,
			"special": special,
		})
	var count := 16 if special else 12
	for i in count:
		var angle := -PI * 0.5 + _rng.randf_range(-1.25, 1.25)
		var speed := _rng.randf_range(38.0, 118.0)
		var col := Color("f7dc8d") if i % 3 == 0 else (Color("e06348") if i % 3 == 1 else Color("9ed18b"))
		if special and i % 3 == 2:
			col = Color("a9d6ee")
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-local_rect.size.x * 0.34, local_rect.size.x * 0.34), _rng.randf_range(-16.0, 14.0)),
			"vel": Vector2(cos(angle) * speed, sin(angle) * speed - 18.0),
			"life": 0.0,
			"max_life": _rng.randf_range(0.45, 0.85),
			"size": _rng.randf_range(2.2, 4.0),
			"color": col,
			"swirl": _rng.randf_range(-3.0, 3.0),
		})
	_vfx_overlay.queue_redraw()
	_sync_processing()


func _draw_vfx_overlay() -> void:
	if _vfx_overlay == null:
		return
	# Dynamic soft cedar vignette along scrollable top/bottom edges (disappears cleanly at rest/bounds).
	if is_instance_valid(scroll):
		var vbar := scroll.get_v_scroll_bar()
		var max_scroll := maxf(0.0, vbar.max_value - vbar.page)
		if max_scroll > 1.0 and scroll.size.x > 40.0 and scroll.size.y > 40.0:
			var top_a := clampf(vbar.value / 24.0, 0.0, 1.0)
			var bot_a := clampf((max_scroll - vbar.value) / 24.0, 0.0, 1.0)
			var fade_col := Color("2e2218") if shrine_theme else Color("cdc0a6")
			var fade_h := 22.0
			var x0 := scroll.position.x + 12.0
			var x1 := scroll.position.x + scroll.size.x - 12.0
			if top_a > 0.01:
				var y0 := scroll.position.y
				_vfx_overlay.draw_polygon(
					PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + fade_h), Vector2(x0, y0 + fade_h)]),
					PackedColorArray([Color(fade_col, 0.78 * top_a), Color(fade_col, 0.78 * top_a), Color(fade_col, 0.0), Color(fade_col, 0.0)])
				)
			if bot_a > 0.01:
				var y1 := scroll.position.y + scroll.size.y
				_vfx_overlay.draw_polygon(
					PackedVector2Array([Vector2(x0, y1 - fade_h), Vector2(x1, y1 - fade_h), Vector2(x1, y1), Vector2(x0, y1)]),
					PackedColorArray([Color(fade_col, 0.0), Color(fade_col, 0.0), Color(fade_col, 0.86 * bot_a), Color(fade_col, 0.86 * bot_a)])
				)
	for p in _particles:
		var u := clampf(float(p.life) / maxf(0.01, float(p.max_life)), 0.0, 1.0)
		var alpha := (1.0 - smoothstep(0.45, 1.0, u)) * minf(1.0, u * 8.0)
		var pos := Vector2(p.pos)
		var sz := float(p.size) * (1.0 - u * 0.35)
		var col := Color(Color(p.color), alpha)
		_vfx_overlay.draw_rect(Rect2(pos - Vector2.ONE * (sz * 0.5), Vector2.ONE * sz), col)
	for pop in _popups:
		var u := clampf(float(pop.life) / maxf(0.01, float(pop.max_life)), 0.0, 1.0)
		var ease_y := 1.0 - pow(1.0 - u, 3.0)
		var alpha := (1.0 - smoothstep(0.60, 1.0, u)) * minf(1.0, u * 7.0)
		var pos := Vector2(pop.origin) + Vector2(0.0, -26.0 * ease_y)
		var font: Font = Typography.SECTION
		var fsize := 13
		var entries: Array = pop.get("entries", [])
		var content_w := 0.0
		var content_h := float(font.get_height(fsize))
		if entries.is_empty():
			var fallback := str(pop.get("fallback", ""))
			content_w = font.get_string_size(fallback, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		else:
			for idx in entries.size():
				if idx > 0:
					content_w += 10.0
				var entry: Dictionary = entries[idx]
				content_w += 16.0 + 4.0 + font.get_string_size(str(entry.text), HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var pill := Rect2(pos.x - content_w * 0.5 - 10.0, pos.y - content_h * 0.5 - 4.0, content_w + 20.0, content_h + 8.0)
		_vfx_overlay.draw_rect(Rect2(pill.position + Vector2(0.0, 1.5), pill.size), Color(0.05, 0.03, 0.02, 0.34 * alpha))
		_vfx_overlay.draw_rect(pill, Color("3c2d20", 0.92 * alpha))
		_vfx_overlay.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y, pill.size.x - 2.0, 1.0), Color("f5dfa3", 0.55 * alpha))
		var text_col := Color("f7dc8d", alpha) if bool(pop.special) else Color("fbf2dc", alpha)
		var cx := pill.position.x + 10.0
		var cy := pill.position.y + pill.size.y * 0.5
		if entries.is_empty():
			var fallback := str(pop.get("fallback", ""))
			_vfx_overlay.draw_string(font, Vector2(cx, cy + fsize * 0.34), fallback, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
		else:
			for idx in entries.size():
				if idx > 0:
					cx += 10.0
				var entry: Dictionary = entries[idx]
				var tex: Texture2D = entry.icon
				if tex != null:
					_vfx_overlay.draw_texture_rect(tex, Rect2(floorf(cx), floorf(cy - 8.0), 16.0, 16.0), false, Color(1.0, 1.0, 1.0, alpha))
				cx += 20.0
				var txt := str(entry.text)
				_vfx_overlay.draw_string(font, Vector2(cx, cy + fsize * 0.34), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
				cx += font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x


func _clear_vfx() -> void:
	_particles.clear()
	_popups.clear()
	if _bar_tween != null:
		_bar_tween.kill()
		_bar_tween = null
	if _stage_tween != null:
		_stage_tween.kill()
		_stage_tween = null
	_bar_pulse = 0.0
	if is_instance_valid(_vfx_overlay):
		_vfx_overlay.queue_redraw()


func _update_stage_counts() -> void:
	var all_pending := 0
	for stage in stage_boxes:
		if stage == 0:
			continue
		var box: Dictionary = stage_boxes[stage]
		var done := 0
		var pend := 0
		for id in box.ids:
			if cards[id].badge.unlocked:
				done += 1
			if _pending_ids.has(id):
				pend += 1
		box.done = done
		box.pending = pend
		all_pending += pend
		var pend_note := " · 待领取 %d" % pend if pend > 0 else ""
		box.button.tooltip_text = box.caption + (" · 已发现 %d" % done if box.secret else " · 已达成 %d/%d" % [done, box.ids.size()]) + pend_note + "\n" + box.note
		box.button.queue_redraw()
	if stage_boxes.has(0):
		stage_boxes[0].pending = all_pending
		stage_boxes[0].button.tooltip_text = "全部成就" + (" · 待领取 %d" % all_pending if all_pending > 0 else "")
		stage_boxes[0].button.queue_redraw()
	if is_instance_valid(progress_box):
		progress_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if _has_pending_claimable else Control.CURSOR_ARROW
		progress_box.tooltip_text = ("公开成就完成度；另有 %d 项奖励待领取 · 点击定位" % all_pending) if _has_pending_claimable else "公开成就完成度；秘闻单独记录。达成后可在卡片上领取奖励。"
		progress_box.queue_redraw()


func _update_stage_header(animate := false) -> void:
	if stage_label == null:
		return
	var text := ""
	var tip := ""
	if selected_stage != 0 and stage_boxes.has(selected_stage):
		var box: Dictionary = stage_boxes[selected_stage]
		var caption := str(box.caption)
		if bool(box.get("secret", false)):
			var discovered := int(box.get("done", 0))
			text = "%s · 已识 %d 桩" % [caption, discovered] if discovered > 0 else caption
		else:
			text = caption
		tip = str(box.note)
	stage_label.text = text
	stage_label.tooltip_text = tip
	if animate and motion_enabled and is_visible_in_tree() and not text.is_empty():
		if _stage_tween != null:
			_stage_tween.kill()
		stage_label.self_modulate.a = 0.25
		_stage_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_stage_tween.tween_property(stage_label, "self_modulate:a", 1.0, 0.16)
	else:
		stage_label.self_modulate.a = 1.0


func _label(text: String, role: StringName) -> Label:
	var label := Label.new()
	label.text = text
	UI.Typography.apply(label, role)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_card(row: Dictionary) -> void:
	var id := str(row.id)
	var stage := int(row.get("stage", 1))
	stage_boxes[stage].ids.append(id)
	if bool(row.get("hidden", false)):
		stage_boxes[stage].secret = true
	var panel := Card.new()
	sections.add_child(panel)
	panel.set_motion_enabled(motion_enabled)
	panel.card_clicked.connect(_on_card_clicked.bind(id))
	panel.navigate_requested.connect(_on_card_navigate.bind(id))
	panel.hover_entered_audio.connect(func():
		if is_visible_in_tree():
			sound_requested.emit("ema_hover"))
	var badge := Badge.new()
	badge.display_size = 50.0
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.set_motion_enabled(motion_enabled)
	panel.badge_node = badge
	panel.set_keyboard_focus_visible(_keyboard_nav_active)
	panel.body.add_child(badge)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 2)
	panel.body.add_child(column)
	var title := _label(str(row.name), &"section")
	column.add_child(title)
	var description := _label(str(row.desc), &"caption")
	description.clip_text = false
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.max_lines_visible = 2
	description.add_theme_constant_override("line_spacing", 1)
	description.add_theme_color_override("font_color", UI.MUTED)
	column.add_child(description)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 6)
	column.add_child(footer)
	var reward := preload("res://scripts/views/resource_text.gd").new()
	reward.icon_extent = 15
	reward.autowrap_mode = TextServer.AUTOWRAP_OFF
	reward.max_lines_visible = 1
	reward.custom_minimum_size.x = 30
	reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reward.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reward.add_theme_color_override("default_color", UI.GREEN)
	footer.add_child(reward)
	var status := _label("", &"caption")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status.custom_minimum_size.x = 32
	footer.add_child(status)
	var claim := Button.new()
	claim.name = "ClaimReward"
	claim.theme_type_variation = "PrimaryButton"
	claim.set_meta("ui_custom_audio", true)
	claim.custom_minimum_size.y = 20
	claim.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.Typography.apply(claim, &"caption")
	UI.style_seal_button(claim, 9.0, 1.0, false)
	claim.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	claim.pressed.connect(_request_claim.bind(id))
	footer.add_child(claim)
	var bar := ProgressBar.new()
	bar.custom_minimum_size.y = 3
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("ddd4c2")
	track.set_corner_radius_all(1)
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(1)
	bar.add_theme_stylebox_override("background", track)
	bar.add_theme_stylebox_override("fill", fill)
	column.add_child(bar)
	cards[id] = {"panel": panel, "badge": badge, "column": column, "spacer": spacer, "footer": footer, "status": status, "claim": claim, "bar": bar, "reward": reward, "title": title, "description": description, "fill": fill, "stage": stage}


func _visible_cards_in_order() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for child in sections.get_children():
		if child.has_meta("grid_spacer") or not child is Control or not child.visible:
			continue
		for card in cards.values():
			if card.panel == child:
				out.append(card)
				break
	return out


func _on_card_navigate(dir: Vector2i, id: String) -> void:
	var ordered := _visible_cards_in_order()
	if ordered.is_empty():
		return
	var current_idx := -1
	for i in ordered.size():
		if ordered[i].panel == cards[id].panel:
			current_idx = i
			break
	if current_idx < 0:
		return
	var next_idx := current_idx
	var cols := maxi(1, sections.columns)
	if dir.x == -999:
		next_idx = 0
	elif dir.x == 999:
		next_idx = ordered.size() - 1
	elif dir.x != 0:
		next_idx = clampi(current_idx + dir.x, 0, ordered.size() - 1)
	elif dir.y != 0:
		var cand := current_idx + dir.y * cols
		if cand >= 0 and cand < ordered.size():
			next_idx = cand
		elif dir.y > 0 and current_idx / cols < (ordered.size() - 1) / cols:
			next_idx = ordered.size() - 1
	if next_idx != current_idx:
		_set_keyboard_nav_active(true)
		var target_panel: Control = ordered[next_idx].panel
		target_panel.grab_focus()
		scroll.ensure_control_visible(target_panel)
		sound_requested.emit("focus_tick")


func _request_claim(id: String) -> void:
	var special := false
	for row in latest.get("rows", []):
		if str(row.get("id", "")) == id:
			special = bool(row.get("hidden", false)) or int(row.get("reward", {}).get("metals", 0)) > 0
			break
	sound_requested.emit("claim_secret" if special else "claim_celebrate")
	claim_requested.emit(id)


func _on_card_clicked(id: String) -> void:
	if not cards.has(id):
		return
	var card: Dictionary = cards[id]
	if card.claim.visible:
		if not card.claim.disabled:
			_request_claim(id)
		else:
			card.panel.play_locked_shake()
			sound_requested.emit("locked_thud")
	else:
		card.panel.play_tap_sway()
		sound_requested.emit("ema_blind_tap" if card.panel.masked_state else "ema_tap")


func _sync_grid_spacers() -> void:
	if sections == null or grid_spacers.is_empty():
		return
	var visible_cards := 0
	for card in cards.values():
		if card.panel.visible:
			visible_cards += 1
	var cols := maxi(1, sections.columns)
	var need := maxi(0, cols - visible_cards) if visible_cards > 0 and visible_cards < cols else 0
	for i in grid_spacers.size():
		var sp := grid_spacers[i]
		sections.move_child(sp, -1)
		sp.visible = i < need


func _apply_filter(reset_scroll := false, play_reveal := false) -> void:
	var found := false
	var visible_index := 0
	for child in sections.get_children():
		if child.has_meta("grid_spacer"):
			continue
		if not child is Control:
			continue
		var matched_card := {}
		for card in cards.values():
			if card.panel == child:
				matched_card = card
				break
		if matched_card.is_empty():
			continue
		matched_card.panel.visible = selected_stage == 0 or matched_card.stage == selected_stage
		if matched_card.panel.visible:
			found = true
			if play_reveal and motion_enabled and is_visible_in_tree():
				var col_idx := visible_index % maxi(1, sections.columns)
				var row_idx := mini(3, visible_index / maxi(1, sections.columns))
				matched_card.panel.play_reveal(float(col_idx) * 0.022 + float(row_idx) * 0.018)
			else:
				matched_card.panel.surface.modulate.a = 1.0
				matched_card.panel._reveal_offset = 0.0
			visible_index += 1
	_sync_grid_spacers()
	empty.visible = not found
	if reset_scroll:
		scroll.scroll_vertical = 0
	if _vfx_overlay != null:
		_vfx_overlay.queue_redraw()
	if rack_host != null:
		rack_host.queue_redraw.call_deferred()


func _apply_columns() -> void:
	if sections != null:
		var available := scroll.size.x - 36
		sections.columns = clampi(floori((available + 10) / 230.0), 1, 5)
		_sync_grid_spacers()
	if progress_caption != null:
		progress_caption.visible = size.x >= 680.0
	if stage_label != null:
		stage_label.visible = size.x >= 780.0
	if overall != null:
		overall.custom_minimum_size.x = 188.0 if size.x >= 840.0 else 124.0
	if _vfx_overlay != null:
		_vfx_overlay.queue_redraw()
	if rack_host != null:
		rack_host.queue_redraw.call_deferred()


func set_shrine_theme(enabled: bool) -> void:
	shrine_theme = enabled
	if not is_node_ready():
		return
	if enabled:
		overall_track.bg_color = Color("241a13")
		progress_caption.add_theme_color_override("font_color", Color("d2c0a1"))
		summary.add_theme_color_override("font_color", Color("fbf1db"))
		if stage_label != null:
			stage_label.add_theme_color_override("font_color", Color("cbb897"))
		empty.add_theme_color_override("font_color", Color("e6d7b9"))
		if scroll != null and scroll.has_method("set_grabber_tint"):
			scroll.set_grabber_tint(Color("e5cfa1"), 0.50, 0.80)
	else:
		overall_track.bg_color = Color("d8cdb7")
		progress_caption.add_theme_color_override("font_color", UI.MUTED)
		summary.add_theme_color_override("font_color", UI.INK)
		if stage_label != null:
			stage_label.add_theme_color_override("font_color", UI.MUTED)
		empty.add_theme_color_override("font_color", UI.MUTED)
		if scroll != null and scroll.has_method("set_grabber_tint"):
			scroll.set_grabber_tint(Color("454039"), 0.48, 0.72)
	if progress_box != null:
		progress_box.queue_redraw()
	if overall != null:
		overall.queue_redraw()
	if rack_host != null:
		rack_host.queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_clear_vfx()
		_bar_visual_ratio = _bar_target_ratio
		for card in cards.values():
			card.panel.set_pending_pulse(0.0)
	for card in cards.values():
		card.panel.set_motion_enabled(enabled)
		card.badge.set_motion_enabled(enabled)
	_sync_processing()
	if is_instance_valid(overall):
		overall.queue_redraw()
	if is_instance_valid(progress_box):
		progress_box.queue_redraw()
