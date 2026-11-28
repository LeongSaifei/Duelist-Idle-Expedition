extends Control
## 远征战场层：极限纯净战势拉锯条 + 静默悬停控条 + 无缝干刷水墨波次带 + 五拍电影感双轴凯旋捷报绘卷。
##
## 五拍结算分镜与极致零重复：
## 1) 战场升起金色凯旋光柱与暖金光屑；
## 2) 左右双胡桃木卷轴由中央向两侧真实推开和纸卷面（clip_contents 真实展卷，绝不拉伸文字）；
## 3) 唯一实体朱泥/墨泥大印（「胜」「惨」「败」）1.85× 砸落盖印，触发卷轴微震、飞墨微粒与木印清音（去掉重复大字「胜利」）；
## 4) 活体像素队员在木台依次挥刃致意，MVP 头顶垂落金穗「殊勋」签并呈现输出数字滚数；
## 5) 战利品木盘随落印轻弹浮现。

const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
signal abort_requested
signal pause_toggled
signal speed_requested(speed: float)
signal battle_view_requested(index: int)
signal settle_action(action: String)
signal sound_requested(kind: String, volume_db: float)
## 结算面板点击新收录魔物直达异闻图鉴。
signal codex_requested(visual_id: String)
## 结算面板点击拾得的风雅珍玩直达随身行囊。
signal bag_curio_requested(curio_id: String)
## 战前排兵布阵与暂停/结算一键调阵信号。
signal deployment_move_requested(hero_id: String, cell: Vector2i)
signal deployment_bench_drop_requested(hero_id: String, cell: Vector2i)
signal deployment_bench_quick_requested(hero_id: String)
signal deployment_recall_requested(hero_id: String)
signal deployment_reset_requested
signal deployment_confirm_requested
signal deployment_cancel_requested
signal redeploy_requested

const ReportPresenter = preload("res://scripts/views/expedition/expedition_report_presenter.gd")
const HudSpecs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const Hud = preload("res://scripts/views/expedition/expedition_battle_hud.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const DeployBenchCard = preload("res://scripts/views/expedition/expedition_deploy_bench_card.gd")
const Battle = preload("res://scripts/views/expedition/expedition_battle.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex/codex_habitat.gd")
const Specs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const WALNUT_TEX = Specs.WALNUT_TEX
const WASHI_TEX = Specs.WASHI_TEX
const BAMBOO_TEX = Specs.BAMBOO_TEX
const PLAQUE_FONT = Specs.PLAQUE_FONT

const HUD_IVORY = Specs.HUD_IVORY
const HUD_INK = Specs.HUD_INK
const TRACK_INK = Specs.TRACK_INK
static var WAVE_CN := Specs.WAVE_CN

var battle_view: Control
var hud: PanelContainer
var stage_label: Label
var battle_notice: Label
## 关卡名旁边那一小块"一队 / 二队"。两支队伍可以同时在不同关卡上打，
## 顶部不写清楚是哪一队，玩家切过来只会看到"同一关有两个进度"的错觉。
var team_label: Label
## 参战名单（名字 · 职业），悬浮与小窗时可退化为人数提示。
var roster_label: Label
var battle_detail: Label
var wave_label: Label
var wave_bar: ProgressBar
var tug_of_war_bar: Control
var _wave_track: StyleBoxFlat
var _wave_fill: StyleBoxFlat
var _wave_tween: Tween
var controls_bar: PanelContainer
var command_menu_available := false
var map_button: Button
var command_team_buttons: Array[Button] = []
var reset_cam_button: Button
var speed_button: Button
var pause_button: Button
var abort_button: Button
var ally_strip: HBoxContainer
var _ally_tokens: Dictionary = {}
var unit_inspect_card: PanelContainer
var _inspect_tween: Tween
var _inspect_visible := false
var _token_hovered_id := ""
var _last_snapshot: Dictionary = {}
var pause_scrim: ColorRect
var wave_banner: Control
var _wave_banner_tween: Tween
var wave_pause_banner: PanelContainer
var wave_pause_label: Label
var pause_banner: PanelContainer
var pause_resume_button: Button
var pause_redeploy_button: Button
var deploy_dock: MarginContainer
var deploy_reset_button: Button
var deploy_start_button: Button
var deploy_hint_label: Label
var deploy_bench_panel: PanelContainer
var deploy_bench_row: HBoxContainer
var deploy_bench_empty: Label
var deploy_budget_label: Label
var _bench_sig := ""
var deploy_feedback_pill: PanelContainer
var deploy_feedback_label: Label
var _deploy_feedback_tween: Tween
var _is_deploying := false
var settle_scrim: TextureRect
var settle_sparks: Control
var settle_scroll_clip: Control
var settle_scroll_paper: PanelContainer
var settle_columns: BoxContainer
var settle_panel: PanelContainer
var settle_seal: Control
var settle_title: Label
var settle_stage: Label
var settle_wave: Label
var settle_time: Label
var settle_no_loot: Label
var settle_unlock: Label
var settle_loot: RichTextLabel
var settle_loot_tray: PanelContainer
var settle_loot_row: HBoxContainer
var settle_bonus_lbl: Label
var settle_curio_btn: Button
var _settle_curio_id := ""
var _settle_dais_stage: PanelContainer
var settle_stats_row: HBoxContainer
var settle_note: Label
var settle_hint: Label
var settle_actions: HBoxContainer
var settle_map_button: Button
var settle_team_button: Button
var settle_retry_button: Button
var settle_redeploy_button: Button
var settle_next_button: Button
var settle_codex_button: Button
var _settle_codex_id := ""
var _library := Library.new(true)
var _settling := false
var _saw_combat := false
var _last_won := false
var _ending_tween: Tween
var _stamp_tween: Tween
var _unroll_tween: Tween
var _shake_tween: Tween
var _controls_tween: Tween
var _motion_enabled := true
var _current_speed := 1.0
var _is_paused := false
var _controls_hovered := false
var _controls_focused := false
var _retreat_armed := false
var _retreat_arm_timer := 0.0
var _primary_settle_button: Button
var _last_banner_key := ""

const FieldStandard = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").FieldStandard
const TugOfWarBar = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").TugOfWarBar
const AllyToken = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").AllyToken
const UnitInspectCard = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").UnitInspectCard
const WaveBanner = preload("res://scripts/views/expedition/expedition_hud_widgets.gd").WaveBanner

const ScrollRoller = preload("res://scripts/views/expedition/expedition_report_canvas.gd").ScrollRoller
const TriumphBanner = preload("res://scripts/views/expedition/expedition_report_canvas.gd").TriumphBanner
const TriumphBackdrop = preload("res://scripts/views/expedition/expedition_report_canvas.gd").TriumphBackdrop
const SquadPlinth = preload("res://scripts/views/expedition/expedition_report_canvas.gd").SquadPlinth

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view = Battle.new()
	battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view.visible = false
	battle_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(battle_view)
	battle_view.sfx_requested.connect(func(kind: String, vol: float): sound_requested.emit(kind, vol))
	battle_view.deployment_drop_requested.connect(func(hero_id: String, cell: Vector2i): deployment_move_requested.emit(hero_id, cell))
	battle_view.bench_drop_requested.connect(func(hero_id: String, cell: Vector2i): deployment_bench_drop_requested.emit(hero_id, cell))
	battle_view.deployment_recall_requested.connect(func(hero_id: String): deployment_recall_requested.emit(hero_id))
	battle_view.deployment_feedback.connect(show_deployment_feedback)
	battle_view.follow_unit_changed.connect(_on_follow_unit_changed)
	battle_view.hovered_unit_changed.connect(func(_id: String): _refresh_inspect_card())
	battle_view.pinned_unit_changed.connect(func(_id: String): _refresh_inspect_card())
	_build_hud()
	battle_view.wave_arrived.connect(_on_wave_arrived)
	battle_view.camera_changed.connect(func(_z): _sync_camera_reset_state())
	_build_settlement()
	visibility_changed.connect(_check_ending_visibility)
	get_window().visibility_changed.connect(_check_ending_visibility)
	get_window().mouse_exited.connect(_set_command_menu_visible.bind(false))
	visibility_changed.connect(func():
		if not is_visible_in_tree():
			_set_command_menu_visible(false))
	set_process(false)


func is_deploying() -> bool:
	return _is_deploying


func _on_follow_unit_changed(unit_id: String) -> void:
	for uid in _ally_tokens:
		var tok: AllyToken = _ally_tokens[uid]
		if is_instance_valid(tok):
			tok.set_following(String(uid) == unit_id)
	_sync_camera_reset_state()


func show_deployment_feedback(reason: String) -> void:
	if deploy_feedback_pill == null or deploy_feedback_label == null or reason.is_empty():
		return
	if _deploy_feedback_tween != null:
		_deploy_feedback_tween.kill()
		_deploy_feedback_tween = null
	deploy_feedback_label.text = reason
	deploy_feedback_pill.visible = true
	deploy_feedback_pill.modulate.a = 1.0
	if _motion_enabled and is_inside_tree():
		_deploy_feedback_tween = TweenSlots.restart_tween(self, &"deploy_feedback_tween")
		_deploy_feedback_tween.tween_interval(1.35)
		_deploy_feedback_tween.tween_property(deploy_feedback_pill, "modulate:a", 0.0, 0.28)
		_deploy_feedback_tween.tween_callback(func():
			if is_instance_valid(deploy_feedback_pill):
				deploy_feedback_pill.visible = false)


func _process(delta: float) -> void:
	_retreat_arm_timer -= delta
	if _retreat_arm_timer <= 0.0:
		_disarm_retreat()


func _disarm_retreat() -> void:
	set_process(false)
	_retreat_armed = false
	_retreat_arm_timer = 0.0
	if abort_button != null:
		abort_button.text = GameText.battle_ui("expedition_provider.request_stage_4")
		abort_button.tooltip_text = GameText.tooltips("expedition_battle_hud.build_hud.host_abort_button")
		Hud._set_battle_control_ink(abort_button)
		_sync_controls_alpha()


func disarm_retreat_if_armed() -> bool:
	if not _retreat_armed:
		return false
	_disarm_retreat()
	sound_requested.emit("paper", -18.0)
	return true


func _on_abort_pressed() -> void:
	if not _retreat_armed:
		_retreat_armed = true
		_retreat_arm_timer = 2.5
		set_process(true)
		if abort_button != null:
			abort_button.text = GameText.battle_ui("expedition_battle_layer.on_abort_pressed.abort_button_text")
			abort_button.tooltip_text = ""
			Hud._set_battle_control_ink(abort_button, true)
			_sync_controls_alpha()
		return
	_disarm_retreat()
	abort_requested.emit()


func handle_keyboard_back() -> bool:
	if not is_visible_in_tree():
		return false
	if not _settling and battle_view != null and battle_view.has_method("get_pinned_unit") and not String(battle_view.get_pinned_unit()).is_empty():
		battle_view.set_pinned_unit("")
		sound_requested.emit("paper", -18.0)
		return true
	if _is_deploying:
		deployment_cancel_requested.emit()
		return true
	return false


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion and command_menu_available:
		var local_event := make_input_local(event) as InputEventMouseMotion
		var width := HudSpecs.COMMAND_TRAY_WIDTH
		var bottom := HudSpecs.COMMAND_TRAY_TOP
		if controls_bar.visible:
			bottom += HudSpecs.COMMAND_TRAY_HEIGHT
		var hover_region := Rect2((size.x - width) * 0.5, 0.0, width, bottom)
		_set_command_menu_visible(hover_region.has_point(local_event.position))
	# Tap-to-skip settlement unroll animation cleanly!
	if _settling and _ending_tween != null:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (
				event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
			_finish_ending()
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if settle_panel != null and settle_panel.visible and settle_map_button != null and not settle_map_button.disabled:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			var focus := get_viewport().gui_get_focus_owner()
			if focus is Button and settle_actions.is_ancestor_of(focus) and focus != settle_map_button:
				return
			if _primary_settle_button != null and _primary_settle_button.visible and not _primary_settle_button.disabled:
				_primary_settle_button.pressed.emit()
				get_viewport().set_input_as_handled()
				return
		elif event.keycode == KEY_R and settle_retry_button != null and settle_retry_button.visible and not settle_retry_button.disabled:
			settle_retry_button.pressed.emit()
			get_viewport().set_input_as_handled()
			return
		elif event.keycode == KEY_M and settle_map_button != null and settle_map_button.visible and not settle_map_button.disabled:
			settle_map_button.pressed.emit()
			get_viewport().set_input_as_handled()
			return
		return
	if _is_deploying:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if deploy_start_button == null or not deploy_start_button.disabled:
				deployment_confirm_requested.emit()
			get_viewport().set_input_as_handled()
			return
		return
	if hud != null and hud.visible and not _settling:
		if event.keycode == KEY_SPACE:
			pause_toggled.emit()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_X:
			speed_requested.emit(1.0 if _current_speed >= 1.5 else 2.0)
			get_viewport().set_input_as_handled()


func set_snapshot(snapshot: Dictionary) -> void:
	_last_snapshot = snapshot
	visible = not snapshot.is_empty()
	if snapshot.is_empty():
		_is_deploying = false
		_bench_sig = ""
		_token_hovered_id = ""
		_hide_inspect_card(true)
		_reset_ending()
		_disarm_retreat()
		_saw_combat = false
		_last_banner_key = ""
		battle_view.visible = false
		battle_view.clear()
		battle_notice.hide()
		_reset_wave_highlight()
		_hide_wave_banner()
		hud.visible = false
		command_menu_available = false
		_set_command_menu_visible(false)
		if deploy_dock != null:
			deploy_dock.visible = false
		if deploy_feedback_pill != null:
			deploy_feedback_pill.visible = false
		abort_button.visible = false
		_clear_ally_strip()
		if pause_scrim != null:
			pause_scrim.visible = false
		if wave_pause_banner != null:
			wave_pause_banner.visible = false
		if pause_banner != null:
			pause_banner.visible = false
		settle_scrim.visible = false
		settle_panel.visible = false
		if settle_sparks is TriumphBackdrop:
			(settle_sparks as TriumphBackdrop).set_active(false)
		return
	battle_view.visible = true
	battle_view.set_snapshot(snapshot)
	_update_hud(snapshot)


func set_motion_enabled(enabled: bool) -> void:
	_motion_enabled = enabled
	if not enabled and _ending_tween != null:
		_finish_ending()
	battle_view.set_motion_enabled(enabled)
	if settle_seal is TriumphBanner:
		(settle_seal as TriumphBanner).set_motion_enabled(enabled)
	if not enabled:
		_reset_wave_highlight()
		_hide_wave_banner()
		if settle_sparks is TriumphBackdrop:
			(settle_sparks as TriumphBackdrop).set_active(false)


func clear() -> void:
	set_snapshot({})


func _build_hud() -> void:
	Hud._build_hud(self)


func _sync_camera_reset_state() -> void:
	Hud._sync_camera_reset_state(self)


func _clear_ally_strip() -> void:
	Hud._clear_ally_strip(self)


func _hide_inspect_card(immediate := false) -> void:
	Hud._hide_inspect_card(self, immediate)


func _refresh_inspect_card() -> void:
	Hud._refresh_inspect_card(self)


func present_team_navigation(current_team: int, snapshots: Dictionary) -> void:
	Hud.present_team_navigation(self, current_team, snapshots)


func _set_command_menu_visible(show_menu: bool) -> void:
	if controls_bar == null or controls_bar.visible == show_menu:
		return
	controls_bar.visible = show_menu
	if not show_menu:
		_controls_hovered = false
		_controls_focused = false
		if _retreat_armed:
			_disarm_retreat()
	_sync_controls_alpha()
	var bottom := HudSpecs.COMMAND_TRAY_TOP + HudSpecs.COMMAND_TRAY_HEIGHT if show_menu else HudSpecs.TOP_STRIP_BOTTOM
	battle_notice.offset_top = bottom + 4
	battle_notice.offset_bottom = battle_notice.offset_top + 26
	wave_pause_banner.offset_top = bottom + 6
	wave_pause_banner.offset_bottom = wave_pause_banner.offset_top + 26
	wave_banner.offset_top = bottom + 12
	wave_banner.offset_bottom = wave_banner.offset_top + 40


func _sync_controls_alpha() -> void:
	Hud._sync_controls_alpha(self)

func _reset_wave_highlight() -> void:
	Hud._reset_wave_highlight(self)


func _on_wave_arrived() -> void:
	Hud._on_wave_arrived(self)


func _hide_wave_banner() -> void:
	Hud._hide_wave_banner(self)


## 日本和风「手抄和纸战报笺」（与 confirmation_dialog.gd / 历书 / 异闻图鉴 100% 同源）：
## 唯一整洁暖米和纸笺面 + 顶沿 3px 语义色眉 + 明朝体题名与方朱印 + 内嵌浅砂桧木床之间小队展台 + 紧凑收尾操作栏，
## 彻底告别零散漂浮碎片、武侠毛笔字与云雾特效。
func _build_settlement() -> void:
	ReportPresenter._build_settlement(self)


func _arrange_settlement() -> void:
	ReportPresenter._arrange_settlement(self)


func _size_settlement_shade() -> void:
	ReportPresenter._size_settlement_shade(self)


func _update_hud(snapshot: Dictionary) -> void:
	Hud._update_hud(self, snapshot)


func _set_actions_enabled(enabled: bool) -> void:
	ReportPresenter._set_actions_enabled(self, enabled)


func _reveal_report() -> void:
	ReportPresenter._reveal_report(self)


func _finish_ending() -> void:
	ReportPresenter._finish_ending(self)


func _reset_ending() -> void:
	ReportPresenter._reset_ending(self)


func _check_ending_visibility() -> void:
	ReportPresenter._check_ending_visibility(self)


## 玩家主动点开这一队的标签时，战报是"刚被打开"的：焦点应该落在它的主操作上。
## `_focus_settlement` 里那道 `is_ancestor_of` 守卫是给"战报自己冒出来"的场景用的
## （结算完成时玩家可能正在搜人名，不许被拽走），主动切换标签则要相反。
func focus_settlement() -> void:
	if not settle_panel.is_visible_in_tree() or not get_window().visible:
		return
	settle_map_button.grab_focus()


func _focus_settlement() -> void:
	ReportPresenter._focus_settlement(self)


func _show_settlement(data: Dictionary) -> void:
	ReportPresenter._show_settlement(self, data)


func _paper_label(text: String, font_size: int, color: Color) -> Label:
	return ReportPresenter._paper_label(self, text, font_size, color)


func _label(text: String, font_size: int) -> Label:
	return ReportPresenter._label(self, text, font_size)


func _button(text: String, callback: Callable) -> Button:
	return ReportPresenter._button(self, text, callback)
