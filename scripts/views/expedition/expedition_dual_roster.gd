extends Control
## 远征舆图「和纸双营点将卷」（极简拖拽版 · 实时自动保存）：
## - 卡片零多余按钮、卷首无「完成」键（任何调整立即生效持久化，点卷外空白或 Esc/T 收起）；
## - 全角色支持跨营自由拖拽（甲 ↔ 乙 ↔ 备战），拖至另一角色席位一步原位互换，拖出营地松手即退备战；
## - 保留零视觉负担顺手捷径：双击备战角色快速入当前队、右键营内角色退回备战、卷首轻巧「甲 ↔ 乙」整队互换；
## - 严格遵循无外描边暖米和纸视觉与 MVC 只读快照规范。

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal assign_requested(hero_id: String, target_team: int, target_slot: int)
signal swap_teams_requested
signal team_focus_requested(team: int)
signal closed
signal sound_requested(kind: String, volume_db: float)

const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const UIMotion = preload("res://scripts/views/shared/ui_motion.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const MapChrome = preload("res://scripts/views/expedition/expedition_map_chrome.gd")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

const TEAM_COLORS: Array[Color] = [Color("b43726"), Color("2e5673")]
const TEAM_TINTS: Array[Color] = [Color("efe6d2"), Color("e6ecec")]

var _library: Library
var _motion_enabled := true
var _projection: Dictionary = {}
var _selected_team := 0
var _render_sig := ""
var _drag_hero_id := ""
var _drag_src_team := -2
var _drag_card: HeroTile
var _drag_underlay: HeroTile
var _drag_grab := Vector2.ZERO
var _drag_cursor := Vector2.ZERO
var _drag_lift := 0.0
var _drag_released := false
var _open_tween: Tween
var _feedback_tween: Tween

var veil: ColorRect
var scroll_panel: PanelContainer
var swap_button: Button
var close_button: Button
var feedback_label: Label
var camp_panels: Array[PanelContainer] = []
var camp_slots_rows: Array[HBoxContainer] = []
var camp_meta_labels: Array[Label] = []
var camp_active_badges: Array[Label] = []
var camp_lock_overlays: Array[Control] = []
var camp_drop_overlays: Array[Control] = []
var reserve_panel: PanelContainer
var reserve_count_label: Label
var inspect_strip_label: Label
var reserve_row: HBoxContainer
var reserve_empty_label: Label
var reserve_drop_overlay: Control


class HeroTile extends PanelContainer:
	## 零按钮暖和纸角色棋子：等级/费用 + 像素立绘 + 名字/职业；主操作纯拖拽（跨营直调/互换/拖出离营），辅以双击入营/右键退回。
	signal quick_assign_active(hero_id: String)
	signal quick_remove(hero_id: String)
	signal hovered_member(hero_id: String, entered: bool)
	signal drag_started(grab: Vector2)
	signal dropped_on_tile(dragged_id: String, target_team: int, target_slot: int)

	var hero_id := ""
	var team_index := -1 # 0=甲, 1=乙, -1=备战
	var slot_index := -1
	var locked := false
	var motion_enabled := true
	var _drop_hovered := false
	var _can_accept_drop := false
	var _actor: PixelActor
	var _drop_overlay: Control
	var _eval_drop: Callable

	func _init(
		library: Library,
		entry: Dictionary,
		p_team: int,
		p_slot: int,
		p_locked: bool,
		p_motion: bool,
		eval_drop: Callable
	) -> void:
		hero_id = String(entry.get("id", ""))
		team_index = p_team
		slot_index = p_slot
		locked = p_locked
		motion_enabled = p_motion
		_eval_drop = eval_drop

		custom_minimum_size = Vector2(78, 108)
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_ARROW if locked else Control.CURSOR_POINTING_HAND

		var box := UI.flat_box({
			"bg_color": Color("faf5e8") if not locked else Color("eee8db", 0.88),
			"corner_radius_top_left": 3, "corner_radius_top_right": 3,
			"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
			"shadow_size": 4,
			"shadow_offset": Vector2(0, 2),
			"shadow_color": Color(0.14, 0.10, 0.06, 0.16),
			"content_margin_left": 4,
			"content_margin_right": 4,
			"content_margin_top": 4,
			"content_margin_bottom": 4,
		})
		add_theme_stylebox_override("panel", box)
		draw.connect(_draw_tile_chrome)

		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 2)
		add_child(col)

		# 顶行：左上等级 + 右上费用
		var top_row := HBoxContainer.new()
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(top_row)

		var lv_lbl := Label.new()
		lv_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lv_lbl.text = "Lv.%d" % int(entry.get("level", 1))
		UI.Typography.apply(lv_lbl, &"caption")
		lv_lbl.add_theme_font_size_override("font_size", 9)
		lv_lbl.add_theme_color_override("font_color", UI.MUTED)
		top_row.add_child(lv_lbl)

		var sp := Control.new()
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(sp)

		var cost_lbl := Label.new()
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cost_lbl.text = GameText.battle_ui("expedition_dual_roster.init.cost_lbl_text") % int(entry.get("cost", 1))
		UI.Typography.apply(cost_lbl, &"caption")
		cost_lbl.add_theme_font_size_override("font_size", 9)
		cost_lbl.add_theme_color_override("font_color", Color("8f6328"))
		top_row.add_child(cost_lbl)

		# 中间像素立绘龛（营内与备战席统一 54px 高与细腻倍率，比例饱满统一）
		var stage := Control.new()
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.custom_minimum_size = Vector2(68, 54)
		stage.draw.connect(func():
			var s := stage.size
			stage.draw_rect(Rect2(Vector2.ZERO, s), Color("f1e8d3", 0.85))
			stage.draw_rect(Rect2(0.0, s.y * 0.68, s.x, s.y * 0.32), Color("e5d8bc", 0.65))
			stage.draw_rect(Rect2(14.0, s.y - 5.0, s.x - 28.0, 2.5), Color(0.22, 0.16, 0.10, 0.22)))
		col.add_child(stage)

		_actor = PixelActor.new()
		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.125
		_actor.ground_ratio = 0.90
		_actor.set_visual(library, String(entry.get("visual", "")))
		_actor.set_motion_enabled(false)
		if locked:
			_actor.modulate = Color(0.84, 0.80, 0.75, 0.88)
		stage.add_child(_actor)

		# 角色名 + 职业（无任何底部按钮，版面清朗如木刻将棋）
		var name_lbl := Label.new()
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.text = String(entry.get("name", hero_id))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UI.Typography.apply(name_lbl, &"heading")
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", UI.INK)
		col.add_child(name_lbl)

		var job_lbl := Label.new()
		job_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		job_lbl.text = String(entry.get("job", ""))
		job_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.Typography.apply(job_lbl, &"caption")
		job_lbl.add_theme_font_size_override("font_size", 9)
		job_lbl.add_theme_color_override("font_color", UI.MUTED)
		col.add_child(job_lbl)

		var stats: Dictionary = entry.get("stats", {})
		var power := int(entry.get("power", 0))
		var action_hint := GameText.battle_ui("expedition_dual_roster.init.action_hint") if team_index >= 0 else GameText.battle_ui("expedition_dual_roster.init")
		tooltip_text = GameText.tooltips("expedition_dual_roster.init.tooltip_text") % [
			String(entry.get("name", hero_id)),
			int(entry.get("level", 1)),
			String(entry.get("job", "")),
			int(entry.get("cost", 1)),
			power,
			roundi(float(stats.get("hp", 0.0))),
			roundi(float(stats.get("atk", 0.0))),
			roundi(float(stats.get("def", 0.0))),
			GameText.battle_ui("expedition_dual_roster.init_2") if locked else action_hint,
		]

		_drop_overlay = Control.new()
		_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_drop_overlay.draw.connect(_draw_drop_overlay)
		add_child(_drop_overlay)

		mouse_entered.connect(func():
			if not locked and _actor != null:
				_actor.set_motion_enabled(motion_enabled)
			hovered_member.emit(hero_id, true))
		mouse_exited.connect(func():
			if _actor != null:
				_actor.set_motion_enabled(false)
			_clear_drop()
			hovered_member.emit(hero_id, false))

	func _draw_tile_chrome() -> void:
		var s := size
		if s.x < 10.0 or s.y < 10.0:
			return
		draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.36))
		if team_index >= 0 and team_index < TEAM_COLORS.size():
			var brow: Color = TEAM_COLORS[team_index]
			draw_rect(Rect2(0.0, 0.0, s.x, 2.5), brow if not locked else brow.lerp(Color("8a8175"), 0.5))
		else:
			draw_rect(Rect2(0.0, 0.0, s.x, 1.5), Color(1.0, 0.99, 0.94, 0.80))

	func _draw_drop_overlay() -> void:
		if not _drop_hovered or _drop_overlay == null:
			return
		var s := _drop_overlay.size
		var col := Color("e8b954") if _can_accept_drop else Color("c45440")
		_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(col.r, col.g, col.b, 0.22))
		_drop_overlay.draw_rect(Rect2(0.0, 0.0, s.x, 2.5), Color(col.r, col.g, col.b, 0.95))
		_drop_overlay.draw_rect(Rect2(0.0, s.y - 2.5, s.x, 2.5), Color(col.r, col.g, col.b, 0.95))
		if _can_accept_drop and team_index < 0:
			return
		var cue := GameText.battle_ui("expedition_dual_roster.draw_drop_overlay.cue") if _can_accept_drop else GameText.battle_ui("expedition_dual_roster.draw_drop_overlay.cue_2")
		var cw := UI.Typography.CAPTION.get_string_size(cue, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pill := Rect2(roundf((s.x - cw - 10.0) * 0.5), roundf(s.y * 0.36), cw + 10.0, 16.0)
		_drop_overlay.draw_rect(pill, Color("261d15", 0.86))
		_drop_overlay.draw_string(UI.Typography.CAPTION, Vector2(pill.position.x + 5.0, pill.position.y + 12.0), cue, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fff3d4"))

	func _clear_drop() -> void:
		if _drop_hovered:
			_drop_hovered = false
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if locked or not event is InputEventMouseButton or not event.pressed:
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and team_index >= 0:
			quick_remove.emit(hero_id)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.double_click and team_index == -1:
			quick_assign_active.emit(hero_id)
			accept_event()

	func _get_drag_data(at: Vector2) -> Variant:
		if locked or hero_id.is_empty():
			return null
		drag_started.emit(at)
		return {"kind": "dual_roster_hero", "id": hero_id, "src_team": team_index, "src_slot": slot_index}

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_drop()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if not data is Dictionary or String(data.get("kind", "")) != "dual_roster_hero":
			_clear_drop()
			return false
		var dragged_id := String(data.get("id", ""))
		if dragged_id.is_empty() or dragged_id == hero_id:
			_clear_drop()
			return false
		var target_t := team_index
		var target_s := slot_index if team_index >= 0 else -1
		var check: Dictionary = _eval_drop.call(dragged_id, target_t, target_s)
		_can_accept_drop = bool(check.get("ok", false))
		_drop_hovered = true
		if _drop_overlay != null:
			_drop_overlay.queue_redraw()
		return _can_accept_drop

	func _drop_data(_at: Vector2, data: Variant) -> void:
		var ok := _can_drop_data(_at, data)
		_clear_drop()
		if ok and data is Dictionary:
			dropped_on_tile.emit(String(data.get("id", "")), team_index, slot_index if team_index >= 0 else -1)


class EmptySlotTile extends PanelContainer:
	## 营地空席位（支持拖拽直接落位入营；超过当前营火人数上限的槽位优雅呈现「待扩建」暗纹）。
	signal dropped_on_slot(dragged_id: String, target_team: int, target_slot: int)

	var team_index := 0
	var slot_index := 0
	var unlocked := true
	var team_locked := false
	var _eval_drop: Callable
	var _drop_hovered := false
	var _can_accept := false
	var _overlay: Control

	func _init(p_team: int, p_slot: int, p_unlocked: bool, p_locked: bool, eval_drop: Callable) -> void:
		team_index = p_team
		slot_index = p_slot
		unlocked = p_unlocked
		team_locked = p_locked
		_eval_drop = eval_drop
		custom_minimum_size = Vector2(78, 108)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var box := UI.make_box(Color("e7dec9", 0.72) if unlocked else Color("ded6c3", 0.44), Color.TRANSPARENT, 3)
		add_theme_stylebox_override("panel", box)
		tooltip_text = (GameText.tooltips("expedition_dual_roster.init.tooltip_text_2") % Glossary.team_name(team_index)) if (unlocked and not team_locked) else (GameText.tooltips("expedition_dual_roster.init.tooltip_text_3") % (slot_index + 1) if not unlocked else GameText.tooltips("expedition_dual_roster.init.tooltip_text_4") % Glossary.team_name(team_index))
		_overlay = Control.new()
		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.draw.connect(_draw_slot)
		add_child(_overlay)
		mouse_exited.connect(_clear_drop)

	func _draw_slot() -> void:
		var s := _overlay.size
		var cx := roundf(s.x * 0.5)
		var cy := roundf(s.y * 0.5)
		var num: String = preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS[slot_index] if slot_index < preload("res://scripts/views/expedition/expedition_page_specs.gd").SLOT_NUMERALS.size() else str(slot_index + 1)
		if unlocked:
			_overlay.draw_rect(Rect2(8.0, 8.0, s.x - 16.0, 1.0), Color(0.36, 0.28, 0.18, 0.14))
			_overlay.draw_rect(Rect2(8.0, s.y - 9.0, s.x - 16.0, 1.0), Color(0.36, 0.28, 0.18, 0.14))
			var nw := UI.Typography.DISPLAY.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			_overlay.draw_string(UI.Typography.DISPLAY, Vector2(roundf(cx - nw * 0.5), cy + 6.0), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("9a886f", 0.50))
		else:
			var lock_txt := GameText.battle_ui("expedition_dual_roster.draw_slot.lock_txt")
			var lw := UI.Typography.CAPTION.get_string_size(lock_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			_overlay.draw_string(UI.Typography.CAPTION, Vector2(roundf(cx - lw * 0.5), cy + 4.0), lock_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("988c7b", 0.58))
		if _drop_hovered:
			var col: Color = TEAM_COLORS[team_index] if _can_accept else Color("c45440")
			_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(col.r, col.g, col.b, 0.20))
			_overlay.draw_rect(Rect2(0.0, 0.0, s.x, 2.5), Color(col.r, col.g, col.b, 0.92))
			_overlay.draw_rect(Rect2(0.0, s.y - 2.5, s.x, 2.5), Color(col.r, col.g, col.b, 0.92))

	func _clear_drop() -> void:
		if _drop_hovered:
			_drop_hovered = false
			_overlay.queue_redraw()

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if not unlocked or team_locked or not data is Dictionary or String(data.get("kind", "")) != "dual_roster_hero":
			_clear_drop()
			return false
		var check: Dictionary = _eval_drop.call(String(data.get("id", "")), team_index, -1)
		_can_accept = bool(check.get("ok", false))
		_drop_hovered = true
		_overlay.queue_redraw()
		return _can_accept

	func _drop_data(_at: Vector2, data: Variant) -> void:
		var ok := _can_drop_data(_at, data)
		_clear_drop()
		if ok and data is Dictionary:
			dropped_on_slot.emit(String(data.get("id", "")), team_index, -1)


class CampDropZone extends PanelContainer:
	## 整座营地或备战席的宽容落区，拖到任意空白处也能丝滑落位。
	signal dropped_on_zone(dragged_id: String, target_team: int)
	var target_team := 0
	var eval_drop: Callable

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if not data is Dictionary or String(data.get("kind", "")) != "dual_roster_hero":
			return false
		var check: Dictionary = eval_drop.call(String(data.get("id", "")), target_team, -1)
		return bool(check.get("ok", false))

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if _can_drop_data(_at, data) and data is Dictionary:
			dropped_on_zone.emit(String(data.get("id", "")), target_team)


func _init(library: Library = null) -> void:
	_library = library if library != null else Library.new(true)
	name = "ExpeditionDualRoster"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func _build() -> void:
	veil = ColorRect.new()
	veil.name = "DualRosterVeil"
	veil.color = Color(0.11, 0.08, 0.05, 0.30)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(veil)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	scroll_panel = PanelContainer.new()
	scroll_panel.name = "DualRosterScroll"
	scroll_panel.custom_minimum_size = Vector2(920, 408)
	scroll_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var sheet := UI.flat_box({
		"bg_color": Color("f6f0e2"),
		"corner_radius_top_left": 5, "corner_radius_top_right": 5,
		"corner_radius_bottom_left": 5, "corner_radius_bottom_right": 5,
		"shadow_size": 20,
		"shadow_offset": Vector2(0, 8),
		"shadow_color": Color(0.10, 0.07, 0.04, 0.28),
		"content_margin_left": 20,
		"content_margin_right": 20,
		"content_margin_top": 15,
		"content_margin_bottom": 15,
	})
	scroll_panel.add_theme_stylebox_override("panel", sheet)
	scroll_panel.draw.connect(func():
		var s := scroll_panel.size
		if s.x < 40.0 or s.y < 40.0:
			return
		scroll_panel.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.44))
		var half := roundf(s.x * 0.5)
		scroll_panel.draw_rect(Rect2(0.0, 0.0, half, 3.0), TEAM_COLORS[0])
		scroll_panel.draw_rect(Rect2(half, 0.0, s.x - half, 3.0), TEAM_COLORS[1])
		scroll_panel.draw_rect(Rect2(0.0, 3.0, s.x, 1.0), Color(1.0, 0.99, 0.95, 0.78))
		scroll_panel.draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(0.36, 0.27, 0.16, 0.14)))
	center.add_child(scroll_panel)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 12)
	scroll_panel.add_child(root_col)

	# 1. 极简卷首：标题 + 拖拽提示 + 反馈轻字 + 唯一轻巧「甲↔乙」互换 + 静默自动保存提示（无「完成」键）
	var head_row := HBoxContainer.new()
	head_row.add_theme_constant_override("separation", 10)
	root_col.add_child(head_row)

	var title_lbl := Label.new()
	title_lbl.text = GameText.battle_ui("expedition_formation_presenter.build_team_picker.roster_pack")
	UI.Typography.apply(title_lbl, &"display")
	title_lbl.add_theme_font_size_override("font_size", 19)
	title_lbl.add_theme_color_override("font_color", UI.INK)
	head_row.add_child(title_lbl)

	var head_sp := Control.new()
	head_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_row.add_child(head_sp)

	feedback_label = Label.new()
	feedback_label.visible = false
	feedback_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.Typography.apply(feedback_label, &"caption")
	feedback_label.add_theme_font_size_override("font_size", 11)
	feedback_label.add_theme_color_override("font_color", UI.SEAL)
	head_row.add_child(feedback_label)

	swap_button = Button.new()
	swap_button.name = "DualRosterSwapButton"
	swap_button.text = GameText.battle_ui("expedition_dual_roster.build.swap_button_text")
	swap_button.custom_minimum_size = Vector2(74, 26)
	swap_button.focus_mode = Control.FOCUS_NONE
	swap_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_cedar_slip_button(swap_button, 10.0, 4.0)
	swap_button.add_theme_font_size_override("font_size", 11)
	swap_button.pressed.connect(func():
		sound_requested.emit("wood", -15.0)
		swap_teams_requested.emit())
	head_row.add_child(swap_button)

	close_button = Button.new()
	close_button.name = "DualRosterCloseButton"
	close_button.text = "×"
	close_button.custom_minimum_size = Vector2(26, 26)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.tooltip_text = GameText.tooltips("expedition_dual_roster.build.close_button")
	UI.Typography.apply(close_button, &"heading")
	close_button.add_theme_font_size_override("font_size", 16)
	close_button.add_theme_color_override("font_color", UI.MUTED)
	close_button.add_theme_color_override("font_hover_color", UI.INK)
	close_button.add_theme_color_override("font_pressed_color", UI.SEAL)
	var cn := UI.make_box(Color("e8dec8", 0.55), Color.TRANSPARENT, 3)
	var ch := UI.make_box(Color("dfd2b5", 0.92), Color.TRANSPARENT, 3)
	close_button.add_theme_stylebox_override("normal", cn)
	close_button.add_theme_stylebox_override("hover", ch)
	close_button.add_theme_stylebox_override("pressed", ch)
	close_button.add_theme_stylebox_override("focus", ch)
	close_button.pressed.connect(func():
		sound_requested.emit("paper", -18.0)
		close())
	head_row.add_child(close_button)

	var rule1 := ColorRect.new()
	rule1.color = Color("9c8668", 0.20)
	rule1.custom_minimum_size = Vector2(0, 1)
	rule1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_col.add_child(rule1)

	# 2. 中部：左「朱红甲队营」 | 右「靛蓝乙队营」并行并列
	var camps_row := HBoxContainer.new()
	camps_row.add_theme_constant_override("separation", 14)
	camps_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_col.add_child(camps_row)

	camp_panels.clear()
	camp_slots_rows.clear()
	camp_meta_labels.clear()
	camp_active_badges.clear()
	camp_lock_overlays.clear()
	camp_drop_overlays.clear()
	for t_idx in Data.EXPEDITION_TEAMS:
		var camp := CampDropZone.new()
		camp.name = "DualCamp_%d" % t_idx
		camp.target_team = t_idx
		camp.eval_drop = Callable(self, "_eval_local_assign")
		camp.dropped_on_zone.connect(func(hid: String, dst_t: int): _emit_assign(hid, dst_t, -1))
		camp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cbox := UI.flat_box({
			"bg_color": TEAM_TINTS[t_idx],
			"corner_radius_top_left": 4, "corner_radius_top_right": 4,
			"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
			"content_margin_left": 12,
			"content_margin_right": 12,
			"content_margin_top": 10,
			"content_margin_bottom": 26,
		})
		camp.add_theme_stylebox_override("panel", cbox)
		var team_i := t_idx
		camp.draw.connect(func():
			var cs := camp.size
			if cs.x < 20.0 or cs.y < 20.0:
				return
			camp.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, cs), true, Color(0.96, 0.92, 0.80, 0.30))
			camp.draw_rect(Rect2(0.0, 0.0, cs.x, 3.0), TEAM_COLORS[team_i])
			camp.draw_rect(Rect2(0.0, 3.0, cs.x, 1.5), Color(0.24, 0.18, 0.12, 0.07)))
		camps_row.add_child(camp)
		camp_panels.append(camp)

		var ccol := VBoxContainer.new()
		ccol.add_theme_constant_override("separation", 10)
		camp.add_child(ccol)

		var chead := HBoxContainer.new()
		chead.add_theme_constant_override("separation", 6)
		ccol.add_child(chead)

		var banner_btn := Button.new()
		banner_btn.focus_mode = Control.FOCUS_NONE
		banner_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		banner_btn.tooltip_text = GameText.tooltips("expedition_dual_roster.build.banner_btn") % Glossary.team_name(t_idx)
		banner_btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		var bhov := UI.make_box(Color("dfd3b8", 0.45), Color.TRANSPARENT, 3)
		banner_btn.add_theme_stylebox_override("hover", bhov)
		banner_btn.add_theme_stylebox_override("pressed", bhov)
		banner_btn.pressed.connect(func():
			sound_requested.emit("paper", -17.0)
			team_focus_requested.emit(team_i))
		var brow_in := HBoxContainer.new()
		brow_in.mouse_filter = Control.MOUSE_FILTER_IGNORE
		brow_in.add_theme_constant_override("separation", 5)
		banner_btn.add_child(brow_in)
		var bicon := UI.texture_rect(MapChrome.team_banner_texture(t_idx, true), 20)
		bicon.custom_minimum_size = Vector2(20, 20)
		brow_in.add_child(bicon)
		var bname := Label.new()
		bname.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bname.text = Glossary.team_name(t_idx)
		UI.Typography.apply(bname, &"heading")
		bname.add_theme_font_size_override("font_size", 14)
		bname.add_theme_color_override("font_color", TEAM_COLORS[t_idx])
		brow_in.add_child(bname)
		banner_btn.custom_minimum_size = Vector2(62, 24)
		chead.add_child(banner_btn)

		var act_badge := Label.new()
		act_badge.text = GameText.battle_ui("expedition_dual_roster.build.act_badge_text")
		act_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.Typography.apply(act_badge, &"caption")
		act_badge.add_theme_font_size_override("font_size", 10)
		act_badge.add_theme_color_override("font_color", Color("faf4e6"))
		var badge_box := UI.flat_box({
			"bg_color": TEAM_COLORS[t_idx],
			"corner_radius_top_left": 2,
			"corner_radius_top_right": 2,
			"corner_radius_bottom_left": 2,
			"corner_radius_bottom_right": 2,
			"content_margin_left": 5,
			"content_margin_right": 5,
			"content_margin_top": 1,
			"content_margin_bottom": 1,
		})
		act_badge.add_theme_stylebox_override("normal", badge_box)
		chead.add_child(act_badge)
		camp_active_badges.append(act_badge)

		var csp := Control.new()
		csp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chead.add_child(csp)

		var meta_lbl := Label.new()
		meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.Typography.apply(meta_lbl, &"caption")
		meta_lbl.add_theme_font_size_override("font_size", 11)
		meta_lbl.add_theme_color_override("font_color", Color("5c4d3b"))
		chead.add_child(meta_lbl)
		camp_meta_labels.append(meta_lbl)

		var slots_row := HBoxContainer.new()
		slots_row.name = "CampSlots_%d" % t_idx
		slots_row.alignment = BoxContainer.ALIGNMENT_CENTER
		slots_row.add_theme_constant_override("separation", 7)
		ccol.add_child(slots_row)
		camp_slots_rows.append(slots_row)

		var drop_ov := Control.new()
		drop_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drop_ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		drop_ov.draw.connect(func(): _draw_camp_drag_guide(drop_ov, team_i))
		camp.add_child(drop_ov)
		camp_drop_overlays.append(drop_ov)

		var lock_ov := Control.new()
		lock_ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lock_ov.visible = false
		lock_ov.draw.connect(func():
			var ls := lock_ov.size
			lock_ov.draw_rect(Rect2(-12.0, -10.0, ls.x + 24.0, ls.y + 36.0), Color("ede6d8", 0.28))
			var txt := GameText.battle_ui("expedition_dual_roster.build.txt")
			var tw := UI.Typography.CAPTION.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var pr := Rect2(roundf((ls.x - tw - 18.0) * 0.5), ls.y + 4.0, tw + 18.0, 18.0)
			lock_ov.draw_rect(pr, Color("2b2118", 0.84))
			lock_ov.draw_string(UI.Typography.CAPTION, Vector2(pr.position.x + 9.0, pr.position.y + 13.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("faf0d7")))
		camp.add_child(lock_ov)
		camp_lock_overlays.append(lock_ov)

	# 3. 底部：旅团备战席（无边框暖沙内凹展台 + 悬停实时属性条）
	var res_zone := CampDropZone.new()
	res_zone.name = "DualReserveZone"
	res_zone.target_team = -1
	res_zone.eval_drop = Callable(self, "_eval_local_assign")
	res_zone.dropped_on_zone.connect(func(hid: String, _dst: int): _emit_assign(hid, -1, -1))
	res_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_zone.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var rbox := UI.flat_box({
		"bg_color": Color("ede4cf", 0.90),
		"corner_radius_top_left": 4, "corner_radius_top_right": 4,
		"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
		"content_margin_left": 14,
		"content_margin_right": 14,
		"content_margin_top": 10,
		"content_margin_bottom": 10,
	})
	res_zone.add_theme_stylebox_override("panel", rbox)
	res_zone.draw.connect(func():
		var rs := res_zone.size
		if rs.x > 16.0 and rs.y > 16.0:
			res_zone.draw_rect(Rect2(0.0, 0.0, rs.x, 1.5), Color(0.24, 0.18, 0.12, 0.08)))
	root_col.add_child(res_zone)
	reserve_panel = res_zone

	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 8)
	res_zone.add_child(rcol)

	var rhead := HBoxContainer.new()
	rhead.add_theme_constant_override("separation", 10)
	rcol.add_child(rhead)

	var rtitle := Label.new()
	rtitle.text = Glossary.RESERVE_SEAT
	UI.Typography.apply(rtitle, &"heading")
	rtitle.add_theme_font_size_override("font_size", 13)
	rtitle.add_theme_color_override("font_color", UI.INK)
	rhead.add_child(rtitle)

	reserve_count_label = Label.new()
	UI.Typography.apply(reserve_count_label, &"caption")
	reserve_count_label.add_theme_font_size_override("font_size", 11)
	reserve_count_label.add_theme_color_override("font_color", UI.MUTED)
	rhead.add_child(reserve_count_label)

	var rsp := Control.new()
	rsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rhead.add_child(rsp)

	inspect_strip_label = Label.new()
	inspect_strip_label.text = ""
	UI.Typography.apply(inspect_strip_label, &"caption")
	inspect_strip_label.add_theme_font_size_override("font_size", 11)
	inspect_strip_label.add_theme_color_override("font_color", Color("66543f"))
	rhead.add_child(inspect_strip_label)

	var scroller := ScrollContainer.new()
	scroller.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroller.custom_minimum_size = Vector2(0, 114)
	scroller.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rcol.add_child(scroller)

	var rwrap := HBoxContainer.new()
	rwrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rwrap.add_theme_constant_override("separation", 8)
	scroller.add_child(rwrap)

	reserve_row = HBoxContainer.new()
	reserve_row.name = "DualReserveRow"
	reserve_row.add_theme_constant_override("separation", 8)
	rwrap.add_child(reserve_row)

	reserve_empty_label = Label.new()
	reserve_empty_label.text = GameText.battle_ui("expedition_dual_roster.build.reserve_empty_label_text")
	reserve_empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reserve_empty_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reserve_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.Typography.apply(reserve_empty_label, &"caption")
	reserve_empty_label.add_theme_font_size_override("font_size", 12)
	reserve_empty_label.add_theme_color_override("font_color", UI.MUTED)
	reserve_empty_label.visible = false
	rwrap.add_child(reserve_empty_label)

	reserve_drop_overlay = Control.new()
	reserve_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reserve_drop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reserve_drop_overlay.draw.connect(_draw_reserve_drag_guide)
	res_zone.add_child(reserve_drop_overlay)


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if not enabled and is_instance_valid(_drag_card):
		if _drag_hero_id.is_empty():
			_clear_drag_card()
		else:
			UIMotion.kill_tween(_drag_card)
			_drag_card.scale = Vector2.ONE
			_set_drag_lift(0.0)


func open(projection: Dictionary, selected_team: int) -> void:
	_selected_team = clampi(selected_team, 0, Data.EXPEDITION_TEAMS - 1)
	_render_sig = ""
	present(projection, _selected_team)
	visible = true
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	if _motion_enabled and is_inside_tree():
		modulate.a = 0.0
		_open_tween = TweenSlots.restart_tween(self, &"open_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_open_tween.tween_property(self, "modulate:a", 1.0, 0.14)
	else:
		modulate.a = 1.0


func close() -> void:
	if not visible:
		return
	_cancel_drag_card()
	if _open_tween != null:
		_open_tween.kill()
		_open_tween = null
	visible = false
	closed.emit()


func show_feedback(text: String) -> void:
	if feedback_label == null or text.is_empty():
		return
	feedback_label.text = text
	feedback_label.visible = true
	feedback_label.modulate.a = 1.0
	if _feedback_tween != null:
		_feedback_tween.kill()
		_feedback_tween = null
	if _motion_enabled and is_inside_tree():
		_feedback_tween = TweenSlots.restart_tween(self, &"feedback_tween")
		_feedback_tween.tween_interval(1.8)
		_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.30)
		_feedback_tween.tween_callback(func():
			if is_instance_valid(feedback_label):
				feedback_label.visible = false)


func present(projection: Dictionary, selected_team: int) -> void:
	_projection = projection
	_selected_team = clampi(selected_team, 0, Data.EXPEDITION_TEAMS - 1)
	if projection.is_empty():
		return
	var teams: Array = projection.get("teams", [])
	var members: Dictionary = projection.get("members", {})
	var cap := maxi(1, int(projection.get("party_limit", 5)))
	var budget := maxi(1, int(projection.get("party_budget", 20)))

	var sig := JSON.stringify([teams, cap, budget, _selected_team, _motion_enabled, members.keys().size()])
	var owned_sig: Array = []
	for id in members:
		var m: Dictionary = members[id]
		if bool(m.get("owned", false)):
			owned_sig.append([id, int((m.get("member", {}) as Dictionary).get("level", 1)), int(m.get("cost", 1)), int(m.get("power", 0))])
	sig += JSON.stringify(owned_sig)
	if sig == _render_sig:
		return
	_render_sig = sig

	var team_ids: Array = [[], []]
	var team_locked: Array[bool] = [false, false]
	var team_costs: Array[int] = [0, 0]
	for t in Data.EXPEDITION_TEAMS:
		if t < teams.size() and teams[t] is Dictionary:
			var row: Dictionary = teams[t]
			team_ids[t] = (row.get("ids", []) as Array).duplicate()
			team_locked[t] = bool(row.get("locked", false))
			team_costs[t] = int(row.get("cost", 0))
		elif t == 0:
			team_ids[0] = (projection.get("party", []) as Array).duplicate()
			team_costs[0] = int(projection.get("party_cost", 0))

	var swap_ok := (not team_locked[0]) and (not team_locked[1]) and (not (team_ids[1] as Array).is_empty())
	swap_button.disabled = not swap_ok
	if team_locked[0]:
		swap_button.tooltip_text = GameText.tooltips("expedition_dual_roster.present.swap_button") % Glossary.team_name(0)
	elif team_locked[1]:
		swap_button.tooltip_text = GameText.tooltips("expedition_dual_roster.present.swap_button") % Glossary.team_name(1)
	elif (team_ids[1] as Array).is_empty():
		swap_button.tooltip_text = GameText.tooltips("expedition_dual_roster.present.swap_button_2") % Glossary.team_name(1)
	else:
		swap_button.tooltip_text = GameText.tooltips("expedition_dual_roster.present.swap_button_3") % [Glossary.team_name(0), Glossary.team_name(1)]

	var in_any_team := {}
	for t in Data.EXPEDITION_TEAMS:
		var ids: Array = team_ids[t]
		var total_power := 0
		for raw_id in ids:
			var sid := String(raw_id)
			in_any_team[sid] = t
			if members.has(sid):
				total_power += int((members[sid] as Dictionary).get("power", 0))
		camp_active_badges[t].visible = (t == _selected_team)
		camp_lock_overlays[t].visible = team_locked[t]
		camp_meta_labels[t].text = GameText.battle_ui("expedition_dual_roster.present.text") % [ids.size(), cap, team_costs[t], budget, total_power]

		var srow := camp_slots_rows[t]
		for child in srow.get_children():
			srow.remove_child(child)
			child.queue_free()
		for slot_i in Data.PARTY_LIMIT:
			if slot_i < ids.size():
				var hid := String(ids[slot_i])
				var entry := _member_entry(hid)
				if not entry.is_empty():
					var tile := HeroTile.new(
						_library,
						entry,
						t,
						slot_i,
						team_locked[t],
						_motion_enabled,
						Callable(self, "_eval_local_assign")
					)
					_wire_tile(tile)
					srow.add_child(tile)
					continue
			var empty_slot := EmptySlotTile.new(t, slot_i, slot_i < cap, team_locked[t], Callable(self, "_eval_local_assign"))
			empty_slot.dropped_on_slot.connect(func(drag_id: String, dst_t: int, dst_s: int): _emit_assign(drag_id, dst_t, dst_s))
			srow.add_child(empty_slot)

	var reserve_entries: Array[Dictionary] = []
	for id in members:
		var sid := String(id)
		var m: Dictionary = members[id]
		if not bool(m.get("owned", false)) or in_any_team.has(sid):
			continue
		reserve_entries.append(_member_entry(sid))
	reserve_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.level) != int(b.level):
			return int(a.level) > int(b.level)
		return int(a.power) > int(b.power))

	for child in reserve_row.get_children():
		reserve_row.remove_child(child)
		child.queue_free()
	for entry in reserve_entries:
		var tile := HeroTile.new(
			_library,
			entry,
			-1,
			-1,
			false,
			_motion_enabled,
			Callable(self, "_eval_local_assign")
		)
		_wire_tile(tile)
		reserve_row.add_child(tile)
	reserve_empty_label.visible = reserve_entries.is_empty()
	reserve_count_label.text = (GameText.battle_ui("expedition_dual_roster.present.reserve_count_label_text") % reserve_entries.size()) if not reserve_entries.is_empty() else ""


func _wire_tile(tile: HeroTile) -> void:
	tile.quick_assign_active.connect(func(hid: String): _emit_assign(hid, _selected_team, -1))
	tile.quick_remove.connect(func(hid: String): _emit_assign(hid, -1, -1))
	tile.hovered_member.connect(_on_member_hovered)
	tile.drag_started.connect(_lift_drag_card.bind(tile))
	tile.dropped_on_tile.connect(func(drag_id: String, dst_t: int, dst_s: int): _emit_assign(drag_id, dst_t, dst_s))


func _ready() -> void:
	set_process_input(false)


func _input(event: InputEvent) -> void:
	if _drag_hero_id.is_empty():
		return
	if event is InputEventMouseMotion:
		_drag_cursor = get_global_transform_with_canvas().affine_inverse() * event.position
		_set_drag_lift(_drag_lift)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drag_released = true
		_drag_cursor = get_global_transform_with_canvas().affine_inverse() * event.position
		_set_drag_lift(_drag_lift)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and not _drag_hero_id.is_empty():
		_finish_drag_card()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and is_node_ready() and not is_visible_in_tree():
		_cancel_drag_card()


func _lift_drag_card(grab: Vector2, tile: HeroTile) -> void:
	_clear_drag_card()
	_drag_hero_id = tile.hero_id
	_drag_src_team = tile.team_index
	_drag_released = false
	_drag_grab = grab
	_drag_cursor = get_local_mouse_position()
	_drag_card = HeroTile.new(_library, _member_entry(tile.hero_id), tile.team_index, tile.slot_index,
		false, false, Callable())
	_drag_card.name = "DragCard"
	_drag_card.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_drag_card.tooltip_text = ""
	add_child(_drag_card)
	_drag_card.size = tile.size
	_drag_card.pivot_offset = grab
	_drag_underlay = tile
	_drag_underlay.modulate.a = 0.28
	_set_drag_lift(0.0)
	set_process_input(true)
	_redraw_drag_guides()
	if _motion_enabled:
		var shadow := _drag_card.get_theme_stylebox("panel") as StyleBoxFlat
		shadow.shadow_size = 10
		shadow.shadow_offset = Vector2(0, 6)
		var lift := UIMotion.restart_tween(_drag_card).set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		lift.tween_property(_drag_card, "scale", Vector2.ONE * 1.06, 0.12)
		lift.tween_method(_set_drag_lift, 0.0, 7.0, 0.12)


func _set_drag_lift(height: float) -> void:
	_drag_lift = height
	_drag_card.position = _drag_cursor - _drag_grab - Vector2(0.0, height)


func _finish_drag_card() -> void:
	var hero_id := _drag_hero_id
	var source_team := _drag_src_team
	_drag_hero_id = ""
	_drag_src_team = -2
	set_process_input(false)
	_redraw_drag_guides()
	if _drag_released and source_team >= 0 and not get_viewport().gui_is_drag_successful():
		var mouse := get_global_transform() * _drag_cursor
		if not camp_panels.any(func(camp: Control): return camp.get_global_rect().grow(8.0).has_point(mouse)):
			_emit_assign(hero_id, -1, -1)
	if not _motion_enabled or not is_visible_in_tree():
		_clear_drag_card()
		return
	if is_instance_valid(_drag_card):
		UIMotion.kill_tween(_drag_card)
		_land_drag_card.call_deferred(hero_id, _drag_card)


func _land_drag_card(hero_id: String, card: HeroTile) -> void:
	# The controller may replace the original tile during the drop. Wait for the new layout.
	await get_tree().process_frame
	if not is_instance_valid(card) or card != _drag_card or not _drag_hero_id.is_empty():
		return
	var destination: HeroTile
	for row in camp_slots_rows + [reserve_row]:
		for tile in row.get_children():
			if tile is HeroTile and tile.hero_id == hero_id:
				destination = tile
				break
		if destination != null:
			break
	if destination == null:
		_clear_drag_card()
		return
	if is_instance_valid(_drag_underlay):
		_drag_underlay.modulate.a = 1.0
	_drag_underlay = destination
	destination.modulate.a = 0.0
	var target := get_global_transform().affine_inverse() * destination.get_global_rect().position
	var landing := UIMotion.restart_tween(card).set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	landing.tween_property(card, "position", target, 0.18)
	landing.tween_property(card, "scale", Vector2.ONE, 0.18)
	landing.finished.connect(_clear_drag_card)


func _clear_drag_card() -> void:
	if is_instance_valid(_drag_underlay):
		_drag_underlay.modulate.a = 1.0
	_drag_underlay = null
	if is_instance_valid(_drag_card):
		UIMotion.kill_tween(_drag_card)
		_drag_card.hide()
		_drag_card.queue_free()
	_drag_card = null


func _cancel_drag_card() -> void:
	var was_dragging := not _drag_hero_id.is_empty()
	_drag_hero_id = ""
	_drag_src_team = -2
	set_process_input(false)
	_clear_drag_card()
	if was_dragging:
		_redraw_drag_guides()
		get_viewport().gui_cancel_drag()


func _emit_assign(hero_id: String, target_team: int, target_slot: int) -> void:
	var check := _eval_local_assign(hero_id, target_team, target_slot)
	if not bool(check.get("ok", false)):
		show_feedback(String(check.get("reason", GameText.battle_ui("expedition_dual_roster.emit_assign"))))
		sound_requested.emit("paper", -18.0)
		return
	sound_requested.emit("piece_set", -15.0)
	assign_requested.emit(hero_id, target_team, target_slot)


func _on_member_hovered(hero_id: String, entered: bool) -> void:
	if not entered or hero_id.is_empty():
		inspect_strip_label.text = ""
		return
	var e := _member_entry(hero_id)
	if e.is_empty():
		return
	var stats: Dictionary = e.get("stats", {})
	inspect_strip_label.text = GameText.battle_ui("expedition_dual_roster.on_member_hovered.inspect_strip_label_text") % [
		String(e.name), int(e.level),
		roundi(float(stats.get("hp", 0.0))),
		roundi(float(stats.get("atk", 0.0))),
		roundi(float(stats.get("def", 0.0))),
		int(e.power),
	]


func _member_entry(hero_id: String) -> Dictionary:
	var members: Dictionary = _projection.get("members", {})
	if not members.has(hero_id):
		return {}
	var data: Dictionary = members[hero_id]
	var hero: Dictionary = data.get("hero", {})
	var member: Dictionary = data.get("member", {})
	return {
		"id": hero_id,
		"name": String(hero.get("name", hero_id)),
		"job": String(hero.get("job", "")),
		"visual": String(hero.get("visual_id", "")),
		"level": int(member.get("level", 1)),
		"cost": int(data.get("cost", 1)),
		"power": int(data.get("power", 0)),
		"stats": data.get("stats", {}),
		"spec_name": String(data.get("spec_name", "")),
	}


func _eval_local_assign(hero_id: String, target_team: int, target_slot := -1) -> Dictionary:
	var members: Dictionary = _projection.get("members", {})
	if not members.has(hero_id) or not bool((members[hero_id] as Dictionary).get("owned", false)):
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason")}
	var teams: Array = _projection.get("teams", [])
	var cap := maxi(1, int(_projection.get("party_limit", 5)))
	var budget := maxi(1, int(_projection.get("party_budget", 20)))
	var team_ids: Array = [[], []]
	var team_locked: Array[bool] = [false, false]
	var team_costs: Array[int] = [0, 0]
	for t in Data.EXPEDITION_TEAMS:
		if t < teams.size() and teams[t] is Dictionary:
			team_ids[t] = (teams[t].get("ids", []) as Array).duplicate()
			team_locked[t] = bool(teams[t].get("locked", false))
			team_costs[t] = int(teams[t].get("cost", 0))
	var src_team := -1
	for t in Data.EXPEDITION_TEAMS:
		if (team_ids[t] as Array).has(hero_id):
			src_team = t
			break
	if target_team == -1:
		if src_team < 0:
			return {"ok": true, "reason": ""}
		if team_locked[src_team]:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_2") % Glossary.team_name(src_team)}
		if src_team == 0 and (team_ids[0] as Array).size() <= 1:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_3") % Glossary.team_name(0)}
		return {"ok": true, "reason": ""}
	if target_team < 0 or target_team >= Data.EXPEDITION_TEAMS:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_4")}
	if target_slot >= cap:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_5")}
	if target_team == src_team:
		if team_locked[target_team]:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_2") % Glossary.team_name(target_team)}
		return {"ok": true, "reason": ""}
	if team_locked[target_team]:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_2") % Glossary.team_name(target_team)}
	var dst: Array = team_ids[target_team]
	var id_cost := int((members[hero_id] as Dictionary).get("cost", 1))
	if src_team < 0:
		var replacing := target_slot >= 0 and target_slot < dst.size()
		if not replacing and dst.size() >= cap:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_6") % [Glossary.team_name(target_team), cap]}
		var next_cost := team_costs[target_team] + id_cost
		if replacing:
			var occ_id := String(dst[target_slot])
			next_cost -= int((members.get(occ_id, {}) as Dictionary).get("cost", 0))
		if next_cost > budget:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_7") % [next_cost, budget]}
		return {"ok": true, "reason": ""}
	if team_locked[src_team]:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_2") % Glossary.team_name(src_team)}
	var swapping := target_slot >= 0 and target_slot < dst.size()
	if swapping:
		var occ_id := String(dst[target_slot])
		var occ_cost := int((members.get(occ_id, {}) as Dictionary).get("cost", 0))
		var new_src := team_costs[src_team] - id_cost + occ_cost
		var new_dst := team_costs[target_team] - occ_cost + id_cost
		if new_src > budget or new_dst > budget:
			return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_8")}
		return {"ok": true, "reason": ""}
	if src_team == 0 and (team_ids[0] as Array).size() <= 1:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_3") % Glossary.team_name(0)}
	if dst.size() >= cap:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_9") % Glossary.team_name(target_team)}
	var dst_next := team_costs[target_team] + id_cost
	if dst_next > budget:
		return {"ok": false, "reason": GameText.battle_ui("expedition_dual_roster.eval_local_assign.reason_7") % [dst_next, budget]}
	return {"ok": true, "reason": ""}


func _redraw_drag_guides() -> void:
	for ov in camp_drop_overlays:
		if is_instance_valid(ov):
			ov.queue_redraw()
	if is_instance_valid(reserve_drop_overlay):
		reserve_drop_overlay.queue_redraw()


func _draw_camp_drag_guide(ov: Control, team_idx: int) -> void:
	if _drag_hero_id.is_empty() or _drag_src_team == team_idx:
		return
	var s := ov.size
	var check := _eval_local_assign(_drag_hero_id, team_idx, -1)
	if bool(check.get("ok", false)):
		var col: Color = TEAM_COLORS[team_idx]
		ov.draw_rect(Rect2(Vector2.ZERO, s), Color(col.r, col.g, col.b, 0.08))
		return
	var tag := String(check.get("reason", ""))
	if not tag.is_empty():
		var tw := UI.Typography.CAPTION.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pr := Rect2(roundf((s.x - tw - 14.0) * 0.5), s.y - 22.0, tw + 14.0, 17.0)
		ov.draw_rect(pr, Color("3b3128", 0.82))
		ov.draw_string(UI.Typography.CAPTION, Vector2(pr.position.x + 7.0, pr.position.y + 12.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fff6e0"))


func _draw_reserve_drag_guide() -> void:
	if _drag_hero_id.is_empty() or _drag_src_team < 0 or reserve_drop_overlay == null:
		return
	var s := reserve_drop_overlay.size
	var check := _eval_local_assign(_drag_hero_id, -1, -1)
	if bool(check.get("ok", false)):
		var col := Color("7d684c")
		reserve_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color(col.r, col.g, col.b, 0.08))
		reserve_drop_overlay.draw_rect(Rect2(0.0, 0.0, s.x, 2.0), Color(col.r, col.g, col.b, 0.72))
		return
	var tag := String(check.get("reason", ""))
	if not tag.is_empty():
		var tw := UI.Typography.CAPTION.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pr := Rect2(roundf((s.x - tw - 14.0) * 0.5), s.y - 22.0, tw + 14.0, 17.0)
		reserve_drop_overlay.draw_rect(pr, Color("3c3024", 0.85))
		reserve_drop_overlay.draw_string(UI.Typography.CAPTION, Vector2(pr.position.x + 7.0, pr.position.y + 12.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("fff5dc"))
