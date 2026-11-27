extends Control
## 远征战场层：极限纯净战势拉锯条 + 静默悬停控条 + 无缝干刷水墨波次带 + 五拍电影感双轴凯旋捷报绘卷。
##
## 五拍结算分镜与极致零重复：
## 1) 战场升起金色凯旋光柱与暖金光屑；
## 2) 左右双胡桃木卷轴由中央向两侧真实推开和纸卷面（clip_contents 真实展卷，绝不拉伸文字）；
## 3) 唯一实体朱泥/墨泥大印（「胜」「惨」「败」）1.85× 砸落盖印，触发卷轴微震、飞墨微粒与木印清音（去掉重复大字「胜利」）；
## 4) 活体像素队员在木台依次挥刃致意，MVP 头顶垂落金穗「殊勋」签并呈现输出数字滚数；
## 5) 战利品木盘随落印轻弹浮现。

signal abort_requested
signal pause_toggled
signal speed_requested(speed: float)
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

const UI = preload("res://scripts/views/ui_theme.gd")
const Battle = preload("res://scripts/views/expedition_battle.gd")
const Library = preload("res://scripts/views/character_library.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")
const BAMBOO_TEX = preload("res://assets/ui/samurai/textures/bamboo_grain.png")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE

const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")
const WAVE_CN := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]

class MistTex:
	static var _cache: Dictionary = {}

	static func get_tex(key: String, rgb: Color, peak_alpha: float, core_stop: float = 0.42) -> GradientTexture2D:
		if _cache.has(key):
			return _cache[key] as GradientTexture2D
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, core_stop, lerpf(core_stop, 1.0, 0.52), 1.0])
		grad.colors = PackedColorArray([
			Color(rgb.r, rgb.g, rgb.b, peak_alpha),
			Color(rgb.r, rgb.g, rgb.b, peak_alpha * 0.86),
			Color(rgb.r, rgb.g, rgb.b, peak_alpha * 0.28),
			Color(rgb.r, rgb.g, rgb.b, 0.0),
		])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 64
		_cache[key] = tex
		return tex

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
var reset_cam_button: Button
var reset_cam_sep: ColorRect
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


class FieldStandard extends Control:
	## 微型战旗锚标（兼作顶沿拖拽视觉提示）
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(2, 3), Vector2(12, 3), Vector2(12, 20),
			Vector2(7, 17), Vector2(2, 21)]), Color("2b221b", 0.72))
		draw_colored_polygon(PackedVector2Array([Vector2(3, 2), Vector2(11, 2), Vector2(11, 18),
			Vector2(7, 15.5), Vector2(3, 19)]), Color("a84031"))
		draw_rect(Rect2(4, 3, 2, 12), Color("cb5d49"))
		draw_colored_polygon(PackedVector2Array([Vector2(7, 6), Vector2(9.5, 9), Vector2(7, 12), Vector2(4.5, 9)]), Color("efd5a2"))
		draw_rect(Rect2(1, 1, 12, 2), Color("544232"))
		draw_rect(Rect2(2, 1, 10, 1), Color("dfbe87"))


class TugOfWarBar extends Control:
	## 顶栏智能双态条：普通波次为 6px 战势拉锯条（朱砂 vs 靛青）；首领现身时自然演变为 8px 鎏金朱砂首领镇压长血条（含 50%/25% 刻度与白影削血）。
	var ally_share := 0.5
	var spark_heat := 0.0
	var is_duel := false
	var boss_mode := false
	var boss_ratio := 1.0
	var _boss_echo := 1.0
	var _boss_hold := 0.0
	var _clock := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(340, 10)

	func set_momentum(ally_hp: float, enemy_hp: float, duel: bool) -> void:
		var total := ally_hp + enemy_hp
		var next_share := clampf(ally_hp / total, 0.0, 1.0) if total > 0.01 else 0.5
		if absf(next_share - ally_share) > 0.008:
			spark_heat = 1.0
		ally_share = next_share
		is_duel = duel
		queue_redraw()

	func set_boss_health(active: bool, hp: float, max_hp: float) -> void:
		var was_boss := boss_mode
		boss_mode = active and max_hp > 0.01
		if not boss_mode:
			_boss_echo = 1.0
			_boss_hold = 0.0
			boss_ratio = 1.0
			queue_redraw()
			return
		var next := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		if not was_boss:
			_boss_echo = next
			_boss_hold = 0.0
		elif next < boss_ratio - 0.001:
			_boss_hold = 0.18
			spark_heat = 1.0
		elif next > boss_ratio:
			_boss_echo = next
			_boss_hold = 0.0
		boss_ratio = next
		queue_redraw()

	func _process(delta: float) -> void:
		_clock += delta
		var dirty := false
		if spark_heat > 0.0:
			spark_heat = maxf(0.0, spark_heat - delta * 2.8)
			dirty = true
		if boss_mode:
			if _boss_hold > 0.0:
				_boss_hold = maxf(0.0, _boss_hold - delta)
			elif _boss_echo > boss_ratio:
				_boss_echo = move_toward(_boss_echo, boss_ratio, delta * 0.55)
				dirty = true
			if boss_ratio <= 0.25 and boss_ratio > 0.0:
				dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		var w := roundf(size.x)
		if w < 24.0:
			return
		if boss_mode:
			var h := 8.0
			var y := 1.0
			draw_rect(Rect2(0.0, y + 1.0, w, h + 1.0), Color("19120d", 0.68))
			draw_rect(Rect2(0.0, y, w, h), Color("261c16", 0.88))
			var echo_w := roundf(w * _boss_echo)
			var fill_w := roundf(w * boss_ratio)
			if echo_w > fill_w:
				draw_rect(Rect2(fill_w, y, echo_w - fill_w, h), Color("ebd9b2", 0.90))
			if fill_w > 0.0:
				var enraged := boss_ratio <= 0.25
				var pulse := 0.5 + 0.5 * sin(_clock * 7.0)
				var base_col := Color("c9422e").lerp(Color("e66745"), 0.25 * pulse) if enraged else Color("a83628")
				var top_col := Color("f6a37a") if enraged else Color("de6a54")
				draw_rect(Rect2(0.0, y, fill_w, h), base_col)
				draw_rect(Rect2(0.0, y, fill_w, 2.0), top_col)
				draw_rect(Rect2(0.0, y + h - 1.0, fill_w, 1.0), Color("681f16", 0.85))
			# Carved 50% & 25% bronze phase threshold notches
			for frac in [0.25, 0.50]:
				var nx := roundf(w * frac)
				draw_rect(Rect2(nx, y, 1.0, h), Color("241811", 0.65))
				draw_rect(Rect2(nx + 1.0, y, 1.0, 2.0), Color("ebd095", 0.55))
			# Forged gilded caps
			draw_rect(Rect2(-1.0, y - 1.0, 3.0, h + 2.0), Color("5e4526"))
			draw_rect(Rect2(0.0, y, 2.0, h), Color("f2d58f"))
			draw_rect(Rect2(w - 2.0, y - 1.0, 3.0, h + 2.0), Color("5e4526"))
			draw_rect(Rect2(w - 2.0, y, 2.0, h), Color("f2d58f"))
			if fill_w > 2.0 and spark_heat > 0.05:
				draw_rect(Rect2(fill_w - 1.0, y - 1.0, 2.0, h + 2.0), Color("fff3cc", spark_heat * 0.92))
			return
		var h := 6.0
		var y := 2.0
		# 浅砂麻布内凹底轨（轻盈融入浅和纸顶栏，告别黑条）
		draw_rect(Rect2(0.0, y, w, h), Color("dcd0b4", 0.92))
		draw_rect(Rect2(0.0, y, w, 1.0), Color("9a8668", 0.36))
		var split := roundf(w * ally_share)
		if split > 0.0:
			draw_rect(Rect2(0.0, y, split, h), Color("ba4634"))
			draw_rect(Rect2(0.0, y, split, 2.0), Color("dc6e58"))
		if split < w:
			var enemy_base := Color("9a743b") if is_duel else Color("4c748c")
			var enemy_top := Color("d6b267") if is_duel else Color("729cb4")
			draw_rect(Rect2(split, y, w - split, h), enemy_base)
			draw_rect(Rect2(split, y, w - split, 2.0), enemy_top)
		# 左右小雕铜端扣
		draw_rect(Rect2(0.0, y - 0.5, 2.0, h + 1.0), Color("9e7a42"))
		draw_rect(Rect2(w - 2.0, y - 0.5, 2.0, h + 1.0), Color("9e7a42"))
		if ally_share > 0.01 and ally_share < 0.99:
			var glow := 2.0 + roundf(spark_heat * 2.0)
			draw_rect(Rect2(split - glow * 0.5, y - 1.0, glow, h + 2.0), Color("f5cc74", 0.85 + spark_heat * 0.15))
			draw_rect(Rect2(split - 1.0, y, 2.0, h), Color("fff9e3"))


class AllyToken extends Button:
	## 左下我方队伍命牌（清爽实战版）：64×74 暖和纸浮牌 + 像素立绘 + 短名 + 血条与数值 + 受击瞬红闪 + 阵亡灰标 + 点击跟镜定格。
	signal hovered_changed(unit_id: String, entered: bool)
	signal focus_requested(unit_id: String)
	var unit_id := ""
	var visual_id := ""
	var ratio := 1.0
	var echo := 1.0
	var _hold := 0.0
	var _hit_flash := 0.0
	var alive := true
	var following := false
	var _display_name := ""
	var _hp_val := 0
	var _max_hp_val := 1
	var _habitat := TextureRect.new()
	var _actor := PixelActor.new()
	var _overlay := Control.new()

	func _init(library: Library, uid: String, vis: String) -> void:
		unit_id = uid
		visual_id = vis
		custom_minimum_size = Vector2(64, 74)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		var norm := StyleBoxFlat.new()
		norm.bg_color = Color("f6efe0", 0.94)
		norm.set_border_width_all(0)
		norm.set_corner_radius_all(3)
		norm.shadow_size = 6
		norm.shadow_offset = Vector2(0, 2)
		norm.shadow_color = Color(0.14, 0.10, 0.06, 0.22)
		var hov := norm.duplicate() as StyleBoxFlat
		hov.bg_color = Color("fcf7eb", 0.98)
		hov.shadow_size = 8
		for st in ["normal", "disabled"]:
			add_theme_stylebox_override(st, norm)
		for st in ["hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, hov)

		# 高对比净和纸衬底 + 柔和脚底投影，避免杂乱背景吞没小尺寸像素角色轮廓
		_habitat.visible = false
		var stage := Control.new()
		stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stage.position = Vector2(4, 3)
		stage.size = Vector2(56, 39)
		stage.draw.connect(func():
			var st_s := stage.size
			stage.draw_rect(Rect2(Vector2.ZERO, st_s), Color("f2ead6"))
			stage.draw_rect(Rect2(0.0, st_s.y * 0.64, st_s.x, st_s.y * 0.36), Color("e5d8bd", 0.72))
			stage.draw_rect(Rect2(0.0, 0.0, st_s.x, 1.0), Color(1.0, 0.99, 0.94, 0.84))
			stage.draw_rect(Rect2(13.0, st_s.y - 6.0, st_s.x - 26.0, 3.0), Color(0.24, 0.18, 0.12, 0.22)))
		add_child(stage)

		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(5, 1)
		_actor.size = Vector2(54, 41)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.25
		_actor.ground_ratio = 0.90
		_actor.set_visual(library, vis)
		_actor.set_motion_enabled(false)
		add_child(_actor)

		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.draw.connect(_draw_overlay)
		add_child(_overlay)

		mouse_entered.connect(func():
			modulate.a = 1.0 if alive else 0.80
			hovered_changed.emit(unit_id, true)
			_overlay.queue_redraw())
		mouse_exited.connect(func():
			modulate.a = 0.92 if alive else 0.68
			hovered_changed.emit(unit_id, false)
			_overlay.queue_redraw())
		pressed.connect(func(): focus_requested.emit(unit_id))
		modulate.a = 0.92
		set_process(false)

	func update_unit(hp: float, max_hp: float, display_name: String, motion: bool) -> void:
		var next_ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var next_alive := hp > 0.0
		if next_ratio < ratio - 0.001:
			_hold = 0.18
			if motion:
				_hit_flash = 0.28
			set_process(true)
		elif next_ratio > ratio:
			echo = next_ratio
			_hold = 0.0
		ratio = next_ratio
		alive = next_alive
		_display_name = display_name
		_hp_val = maxi(0, roundi(hp))
		_max_hp_val = maxi(1, roundi(max_hp))
		_refresh_tooltip()
		var dim := Color.WHITE if alive else Color(0.54, 0.50, 0.46, 0.62)
		_habitat.modulate = dim
		_actor.modulate = dim
		modulate.a = (1.0 if (is_hovered() or following) else 0.92) if alive else 0.68
		_overlay.queue_redraw()

	func set_following(active: bool) -> void:
		if following == active:
			return
		following = active
		_refresh_tooltip()
		modulate.a = (1.0 if (is_hovered() or following) else 0.92) if alive else 0.68
		_overlay.queue_redraw()

	func _refresh_tooltip() -> void:
		if not alive:
			tooltip_text = "%s · 已阵亡" % _display_name
		elif following:
			tooltip_text = "%s · 生命 %d / %d（跟镜定格中，点击取消）" % [_display_name, _hp_val, _max_hp_val]
		else:
			tooltip_text = "%s · 生命 %d / %d（点击跟镜并定格信息卡）" % [_display_name, _hp_val, _max_hp_val]

	func _process(delta: float) -> void:
		var dirty := false
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			dirty = true
		if _hold > 0.0:
			_hold = maxf(0.0, _hold - delta)
		elif echo > ratio:
			echo = move_toward(echo, ratio, delta * 0.75)
			dirty = true
		if dirty:
			_overlay.queue_redraw()
		if _hit_flash <= 0.0 and echo <= ratio + 0.001:
			set_process(false)

	func _draw_overlay() -> void:
		var w := size.x
		# 角色短名（居中于立绘下方）
		var name_font := UI.Typography.CAPTION
		var shown_name := _display_name.left(4) if _display_name.length() > 4 else _display_name
		var nw := name_font.get_string_size(shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var name_col := UI.INK if alive else Color("7b7063")
		_overlay.draw_string(name_font, Vector2(roundf((w - nw) * 0.5), 52.5), shown_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, name_col)

		# 5px 血条（含淡金削血残影）
		var bar := Rect2(4.0, 56.0, w - 8.0, 5.0)
		_overlay.draw_rect(bar, Color("2a221b", 0.86))
		if alive:
			var echo_w := roundf(bar.size.x * echo)
			var fill_w := clampf(roundf(bar.size.x * ratio), 1.0, bar.size.x)
			if echo_w > fill_w:
				_overlay.draw_rect(Rect2(bar.position.x + fill_w, bar.position.y, echo_w - fill_w, bar.size.y), Color("ecdab2", 0.90))
			var fill_col := Color("c75442") if ratio <= 0.25 else (Color("d6a04a") if ratio <= 0.50 else Color("5ea676"))
			_overlay.draw_rect(Rect2(bar.position.x, bar.position.y, fill_w, bar.size.y), fill_col)
			_overlay.draw_rect(Rect2(bar.position.x, bar.position.y, fill_w, 1.0), fill_col.lightened(0.24))
		else:
			_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x, 1.0)), Color("6a5e52", 0.65))
			# 右上角克制朱墨阵亡小印
			_overlay.draw_rect(Rect2(w - 15.0, 4.0, 11.0, 11.0), Color("8d3629", 0.88))
			_overlay.draw_string(UI.Typography.CAPTION, Vector2(w - 13.5, 13.0), "亡", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("faf2df"))

		# 血量数字（底行等宽清晰读数）
		var hp_txt := ("%d/%d" % [_hp_val, _max_hp_val]) if alive else "已阵亡"
		var hp_col := (Color("a83b2b") if ratio <= 0.25 else UI.MUTED) if alive else UI.SEAL
		var hw := name_font.get_string_size(hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
		_overlay.draw_string(name_font, Vector2(roundf((w - hw) * 0.5), 71.0), hp_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, hp_col)

		# 受击瞬红闪反馈
		if _hit_flash > 0.0:
			var a := clampf(_hit_flash / 0.28, 0.0, 1.0)
			_overlay.draw_rect(Rect2(Vector2.ZERO, size), Color("c9422e", a * 0.24))
			_overlay.draw_rect(Rect2(2.0, 0.0, w - 4.0, 2.5), Color("e65a42", a * 0.94))
			_overlay.draw_rect(Rect2(2.0, size.y - 2.5, w - 4.0, 2.5), Color("e65a42", a * 0.88))
		elif following:
			_overlay.draw_rect(Rect2(4.0, 0.0, w - 8.0, 2.5), Color("c48f38", 0.96))
		elif is_hovered():
			_overlay.draw_rect(Rect2(6.0, 0.0, w - 12.0, 2.0), Color("d6a44e", 0.90))


class UnitInspectCard extends PanelContainer:
	## 右下角和纸浮笺单位信息卡（悬停即现 · 左键定格实时追踪 · 零外描边，靠色眉与柔和 AO 投影塑形）。
	const CLASS_CN := {
		"tank": "重卫",
		"warrior": "近卫",
		"archer": "弓手",
		"mage": "术师",
	}
	var _library: Library
	var _team := "red"
	var _is_boss := false
	var _visual_id := ""
	var _hp_ratio := 1.0
	var _hp_echo := 1.0
	var _alive := true
	var _pinned := false
	var _actor := PixelActor.new()
	var _name_label := Label.new()
	var _role_label := Label.new()
	var _pin_label := Label.new()
	var _hp_bar := Control.new()
	var _hp_num := Label.new()
	var _stats_label := Label.new()
	var _status_label := Label.new()

	func _init(library: Library) -> void:
		_library = library
		name = "UnitInspectCard"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(268, 106)
		visible = false
		modulate.a = 0.0
		var box := StyleBoxFlat.new()
		box.bg_color = Color("f6f0e2", 0.95)
		box.set_border_width_all(0)
		box.set_corner_radius_all(4)
		box.shadow_size = 12
		box.shadow_offset = Vector2(0, 3)
		box.shadow_color = Color(0.14, 0.10, 0.06, 0.24)
		box.content_margin_left = 10
		box.content_margin_right = 12
		box.content_margin_top = 10
		box.content_margin_bottom = 9
		add_theme_stylebox_override("panel", box)
		draw.connect(_draw_card_bg)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		add_child(row)

		# 左侧内凹暖沙肖像龛
		var alcove := Control.new()
		alcove.mouse_filter = Control.MOUSE_FILTER_IGNORE
		alcove.custom_minimum_size = Vector2(58, 76)
		alcove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		alcove.draw.connect(func():
			var s := alcove.size
			alcove.draw_rect(Rect2(Vector2.ZERO, s), Color("ede4cf"))
			alcove.draw_rect(Rect2(0.0, s.y * 0.68, s.x, s.y * 0.32), Color("e2d4b5", 0.72))
			alcove.draw_rect(Rect2(0.0, 0.0, s.x, 1.5), Color(0.24, 0.18, 0.12, 0.08))
			alcove.draw_rect(Rect2(10.0, s.y - 8.0, s.x - 20.0, 3.0), Color(0.22, 0.16, 0.10, 0.22)))
		row.add_child(alcove)

		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(2, 4)
		_actor.size = Vector2(54, 68)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.25
		_actor.ground_ratio = 0.90
		_actor.set_motion_enabled(false)
		alcove.add_child(_actor)

		# 右侧四行紧凑战况信息
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 4)
		row.add_child(col)

		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_theme_constant_override("separation", 6)
		col.add_child(head)

		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_name_label, &"heading")
		_name_label.add_theme_font_size_override("font_size", 13)
		_name_label.add_theme_color_override("font_color", UI.INK)
		head.add_child(_name_label)

		_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_role_label, &"caption")
		_role_label.add_theme_font_size_override("font_size", 10)
		_role_label.add_theme_color_override("font_color", UI.MUTED)
		_role_label.size_flags_vertical = Control.SIZE_SHRINK_END
		head.add_child(_role_label)

		var hsp := Control.new()
		hsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hsp)

		_pin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pin_label.text = "定格"
		UI.Typography.apply(_pin_label, &"caption")
		_pin_label.add_theme_font_size_override("font_size", 10)
		_pin_label.add_theme_color_override("font_color", UI.SEAL)
		_pin_label.visible = false
		head.add_child(_pin_label)

		# 血条 + 等宽数值
		var hp_row := HBoxContainer.new()
		hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_theme_constant_override("separation", 7)
		col.add_child(hp_row)

		_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bar.custom_minimum_size = Vector2(88, 12)
		_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_hp_bar.draw.connect(_draw_hp_bar)
		hp_row.add_child(_hp_bar)

		_hp_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_hp_num, &"caption")
		_hp_num.add_theme_font_size_override("font_size", 10)
		_hp_num.add_theme_color_override("font_color", UI.INK)
		hp_row.add_child(_hp_num)

		# 核心战斗四维（攻 / 射 / 隔 / 范围）
		_stats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_stats_label, &"caption")
		_stats_label.add_theme_font_size_override("font_size", 10)
		_stats_label.add_theme_color_override("font_color", Color("4a3d2f"))
		col.add_child(_stats_label)

		# 实时目标 / 行动状态 / 取消定格提示
		_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		UI.Typography.apply(_status_label, &"caption")
		_status_label.add_theme_font_size_override("font_size", 10)
		_status_label.add_theme_color_override("font_color", UI.MUTED)
		col.add_child(_status_label)

	func _draw_card_bg() -> void:
		var s := size
		if s.x < 20.0 or s.y < 20.0:
			return
		draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.42))
		var brow := Color("c48f38") if _is_boss else (Color("a83b2b") if _team == "red" else Color("3e6c88"))
		draw_rect(Rect2(0.0, 0.0, s.x, 3.0), brow)
		draw_rect(Rect2(0.0, 3.0, s.x, 1.0), Color(1.0, 0.99, 0.95, 0.78))
		draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(0.36, 0.27, 0.16, 0.14))

	func _draw_hp_bar() -> void:
		var w := roundf(_hp_bar.size.x)
		if w < 12.0:
			return
		var h := 6.0
		var y := roundf((_hp_bar.size.y - h) * 0.5)
		_hp_bar.draw_rect(Rect2(0.0, y, w, h), Color("2b231b", 0.84))
		if not _alive:
			return
		var echo_w := roundf(w * _hp_echo)
		var fill_w := clampf(roundf(w * _hp_ratio), 1.0, w)
		if echo_w > fill_w:
			_hp_bar.draw_rect(Rect2(fill_w, y, echo_w - fill_w, h), Color("ecdab2", 0.90))
		var col: Color
		if _is_boss:
			col = Color("c9422e") if _hp_ratio <= 0.25 else Color("c48a34")
		elif _team == "red":
			col = Color("c75442") if _hp_ratio <= 0.25 else (Color("d6a04a") if _hp_ratio <= 0.50 else Color("5ea676"))
		else:
			col = Color("4c7894")
		_hp_bar.draw_rect(Rect2(0.0, y, fill_w, h), col)
		_hp_bar.draw_rect(Rect2(0.0, y, fill_w, 1.0), col.lightened(0.24))

	func update_unit(unit: Dictionary, display_name: String, target_name: String, pinned: bool, deploying: bool) -> void:
		var next_vis := str(unit.get("visual", ""))
		var next_team := str(unit.get("team", "red"))
		var next_boss := bool(unit.get("boss", false))
		var hp := maxf(0.0, float(unit.get("hp", 0.0)))
		var max_hp := maxf(1.0, float(unit.get("max_hp", 1.0)))
		var next_ratio := clampf(hp / max_hp, 0.0, 1.0)
		var same_unit := (next_vis == _visual_id and next_team == _team and _name_label.text == display_name)
		if not same_unit or next_ratio > _hp_ratio:
			_hp_echo = next_ratio
		elif next_ratio < _hp_ratio:
			_hp_echo = lerpf(_hp_echo, next_ratio, 0.22)
		_hp_ratio = next_ratio
		_alive = hp > 0.0
		_team = next_team
		_is_boss = next_boss
		_pinned = pinned
		if next_vis != _visual_id and not next_vis.is_empty():
			_visual_id = next_vis
			_actor.set_visual(_library, next_vis)
		_actor.modulate = Color.WHITE if _alive else Color(0.56, 0.52, 0.48, 0.65)
		_name_label.text = display_name
		var cid := str(unit.get("class_id", "warrior"))
		var class_cn := String(CLASS_CN.get(cid, cid))
		if _team == "red":
			var lv := int(unit.get("level", 0))
			var job := str(unit.get("job", ""))
			if job.is_empty():
				job = class_cn
			_role_label.text = ("Lv.%d · %s" % [lv, job]) if lv > 0 else job
		elif _is_boss:
			_role_label.text = "区域首领"
		else:
			_role_label.text = "敌方 · %s" % class_cn
		_pin_label.visible = pinned
		_hp_num.text = ("%d / %d" % [roundi(hp), roundi(max_hp)]) if _alive else "已阵亡"
		_hp_num.add_theme_color_override("font_color", UI.SEAL if (not _alive or (_team == "red" and _hp_ratio <= 0.25)) else UI.INK)
		var dmg := float(unit.get("damage", 0.0))
		var rng := float(unit.get("range", 0.0))
		var itv := float(unit.get("attack_interval", 0.0))
		var aoe := float(unit.get("aoe_radius", 0.0))
		var stat_parts: PackedStringArray = PackedStringArray()
		if dmg > 0.0:
			stat_parts.append("攻 %d" % roundi(dmg))
		if rng > 0.0:
			stat_parts.append("射 %.1f" % rng)
		if itv > 0.0:
			stat_parts.append("隔 %.1fs" % itv)
		if aoe > 0.1:
			stat_parts.append("范围")
		_stats_label.text = " · ".join(stat_parts)
		if not _alive:
			_status_label.text = "本波阵亡"
		elif deploying:
			if _team == "red":
				var fixed_tag := "可驻高台 · " if bool(unit.get("can_fixed", false)) else ""
				_status_label.text = "%s拖曳换位 · 右键撤下" % fixed_tag
			else:
				_status_label.text = "第 1 波敌阵 · 点空地恢复" if pinned else "第 1 波敌阵 · 左键定格"
		else:
			var ph := str(unit.get("phase", "idle"))
			var act := "待命警戒"
			if not target_name.is_empty():
				if ph == "moving":
					act = "行军 → %s" % target_name
				elif ph in ["windup", "backswing", "cooldown"]:
					act = "交锋 → %s" % target_name
				else:
					act = "锁定 → %s" % target_name
			elif bool(unit.get("fixed", false)):
				act = "高台警戒"
			_status_label.text = ("%s · Esc 取消" % act) if pinned else act
		queue_redraw()
		_hp_bar.queue_redraw()


class DeployBenchCard extends Button:
	## 关卡内底部纯备战席单卡（高对比净和纸衬底 + 清晰大像素立绘 + 角色短名 + 原生拖入棋盘/双击快登）。
	signal quick_deploy_requested(hero_id: String)
	var hero_id := ""
	var class_id := "warrior"
	var can_fixed := false
	var atk_range := 1.2
	var busy_label := ""
	var _stage := Control.new()
	var _actor := PixelActor.new()
	var _level_tag := Label.new()
	var _name_tag := Label.new()
	var _motion_enabled := true

	func _init(library: Library, entry: Dictionary, motion: bool) -> void:
		hero_id = str(entry.get("id", ""))
		class_id = str(entry.get("class_id", "warrior"))
		can_fixed = bool(entry.get("can_fixed", false))
		atk_range = float(entry.get("range", 1.2))
		busy_label = str(entry.get("busy_label", ""))
		_motion_enabled = motion
		var busy := not busy_label.is_empty()
		custom_minimum_size = Vector2(68, 84)
		focus_mode = Control.FOCUS_NONE
		disabled = busy
		mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if busy else Control.CURSOR_POINTING_HAND
		# 完全去框：备战英雄直接无框立于天然浅桧木点将长栏的开阔空气中，辅以柔和晨光背晕确保暗色地形上轮廓一眼清晰
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, empty)

		var vis := str(entry.get("visual", ""))
		_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.position = Vector2(0, 0)
		_stage.size = Vector2(68, 84)
		_stage.draw.connect(func():
			var s := _stage.size
			var cx := s.x * 0.5
			# 极克制柔和日影分离（无发光光晕感，仅令暗衣角色在溪水上保持清晰剪影）
			var halo_tex := MistTex.get_tex("bench_halo_busy" if busy else "bench_halo", Color("f7f0de"), 0.14 if busy else 0.20, 0.22)
			_stage.draw_texture_rect(halo_tex, Rect2(cx - 28.0, 10.0, 56.0, 52.0), false)
			if is_hovered() and not busy:
				var hov_tex := MistTex.get_tex("bench_hover", Color("f8df9c"), 0.36, 0.30)
				_stage.draw_texture_rect(hov_tex, Rect2(cx - 32.0, 8.0, 64.0, 56.0), false)
				_stage.draw_rect(Rect2(10.0, 60.0, s.x - 20.0, 2.0), Color("c48a3a", 0.82))
			# 落在桧木长栏台面上的柔和脚底墨影
			var sh_w := 30.0
			_stage.draw_rect(Rect2((s.x - sh_w) * 0.5, 57.0, sh_w, 3.0), Color(0.20, 0.14, 0.08, 0.30 if not busy else 0.18)))
		add_child(_stage)

		# 清晰大像素立绘（直接站在长栏之上，无白底方框遮挡实景）
		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(1, 0)
		_actor.size = Vector2(66, 62)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.25
		_actor.ground_ratio = 0.94
		_actor.set_visual(library, vis)
		_actor.set_motion_enabled(false)
		if busy:
			_actor.modulate = Color(0.68, 0.64, 0.58, 0.76)
		add_child(_actor)

		# 等级移入悬停提示，备战席单卡只留纯净立绘 + 木栏上的深墨短名
		var hlv := int(entry.get("level", 1))
		_level_tag.visible = false

		var hname := str(entry.get("name", hero_id))
		var hjob := str(entry.get("job", ""))
		var hcost := int(entry.get("cost", 0))
		_name_tag.text = busy_label if busy else hname
		_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name_tag.position = Vector2(2, 62)
		_name_tag.size = Vector2(64, 18)
		UI.Typography.apply(_name_tag, &"caption")
		_name_tag.add_theme_font_size_override("font_size", 11)
		_name_tag.add_theme_color_override("font_color", Color("8a765c") if busy else UI.INK)
		add_child(_name_tag)

		if busy:
			tooltip_text = "%s · Lv.%d（%s）· 已在%s" % [hname, hlv, hjob, busy_label]
		else:
			var fixed_txt := " · 可驻高台" if can_fixed else ""
			tooltip_text = "%s · Lv.%d（%s）· 费 %d%s\n拖入红区上阵 · 双击快捷入阵" % [hname, hlv, hjob, hcost, fixed_txt]

		mouse_entered.connect(func():
			if not busy:
				_actor.set_motion_enabled(_motion_enabled)
				_stage.queue_redraw())
		mouse_exited.connect(func():
			_actor.set_motion_enabled(false)
			_stage.queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if disabled:
			return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
			quick_deploy_requested.emit(hero_id)
			accept_event()

	func _get_drag_data(_at: Vector2) -> Variant:
		if disabled or hero_id.is_empty():
			return null
		if _actor.actor.sprite_frames != null:
			var tex := _actor.actor.sprite_frames.get_frame_texture(_actor.action, _actor.actor.frame)
			if tex != null:
				var img := TextureRect.new()
				img.texture = tex
				img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				img.custom_minimum_size = Vector2(44, 44)
				set_drag_preview(img)
		return {
			"kind": "bench_hero",
			"hero_id": hero_id,
			"class_id": class_id,
			"can_fixed": can_fixed,
			"range": atk_range,
		}


class WaveBanner extends Control:
	## 素雅日本和风宣纸短册波次签（明朝体 + 暖米和纸 + 左右朱砂细竖线，零武侠云雾）
	var text := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if text.is_empty() or size.x < 80.0:
			return
		var w := size.x
		var h := size.y
		var cx := roundf(w * 0.5)
		var cy := roundf(h * 0.5)
		var font := UI.Typography.DISPLAY
		var fsize := 15
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var slip_w := roundf(clampf(tw + 52.0, 132.0, w * 0.42))
		var slip_h := 28.0
		var r := Rect2(roundf(cx - slip_w * 0.5), roundf(cy - slip_h * 0.5), slip_w, slip_h)

		# 柔和落地 AO 投影 + 暖米和纸短册底面（无外框线）
		draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.14, 0.10, 0.06, 0.20))
		draw_rect(r, Color("f6f0e2", 0.94))
		draw_texture_rect(WASHI_TEX, r, true, Color(0.96, 0.92, 0.80, 0.38))
		draw_rect(Rect2(r.position, Vector2(r.size.x, 1.0)), Color(1.0, 0.99, 0.95, 0.86))
		draw_rect(Rect2(r.position.x, r.end.y - 1.5, r.size.x, 1.5), Color(0.36, 0.27, 0.16, 0.16))
		# 左右克制 2px 朱砂短竖记号（传统和风短册收边）
		draw_rect(Rect2(r.position.x + 10.0, r.position.y + 8.0, 2.0, slip_h - 16.0), Color("a83b2b", 0.84))
		draw_rect(Rect2(r.end.x - 12.0, r.position.y + 8.0, 2.0, slip_h - 16.0), Color("a83b2b", 0.84))

		var at := Vector2(roundf(cx - tw * 0.5), roundf(cy + 5.5))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, UI.INK)


class ScrollRoller extends Control:
	## 绘卷左右胡桃实木卷轴（叠加 walnut_grain + 鎏金铜轴头）
	var is_right := false

	func _init(right_side: bool = false) -> void:
		is_right = right_side
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(18, 0)
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func _draw() -> void:
		var h := size.y
		if h < 20.0:
			return
		var rx := 2.0 if not is_right else 4.0
		draw_rect(Rect2(rx + (11.0 if not is_right else -3.0), 6.0, 4.0, h - 12.0), Color(0.10, 0.07, 0.04, 0.26))
		draw_rect(Rect2(rx, 6.0, 12.0, h - 12.0), Color("4a3524"))
		draw_texture_rect(WALNUT_TEX, Rect2(rx, 6.0, 12.0, h - 12.0), true, Color(1.0, 0.92, 0.80, 0.30))
		draw_rect(Rect2(rx + 2.0, 6.0, 4.0, h - 12.0), Color("866444", 0.72))
		draw_rect(Rect2(rx + 3.0, 6.0, 1.0, h - 12.0), Color("ba9466", 0.72))
		draw_rect(Rect2(rx + 9.0, 6.0, 3.0, h - 12.0), Color("2b1d13", 0.75))
		for cap_y in [0.0, h - 8.0]:
			draw_rect(Rect2(rx - 1.0, cap_y, 14.0, 8.0), Color("3c2b1d"))
			draw_rect(Rect2(rx, cap_y + 1.0, 12.0, 6.0), Color("c49b56"))
			draw_rect(Rect2(rx + 2.0, cap_y + 1.0, 4.0, 6.0), Color("f2d692"))
			draw_rect(Rect2(rx + 1.0, cap_y + 2.0, 10.0, 1.0), Color("fff2c6", 0.75))


class TriumphBanner extends Control:
	## 素雅日本和风明朝体题签 + 20×20 传统方朱印（嵌于手抄和纸战报笺眉首，零毛笔字与武侠云雾）
	var glyph := "胜"
	var headline := "凯 旋"
	var mood := "victory" # "victory" | "mutual" | "defeat"
	var banner_reveal := 1.0
	var title_drop := 1.0
	var chop_stamp := 1.0
	var _motion := true
	var _clock := 0.0
	var _burst_age := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(138, 34)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func configure(new_glyph: String, new_headline: String, new_mood: String, motion: bool) -> void:
		glyph = new_glyph
		headline = new_headline
		mood = new_mood
		_motion = motion
		var tw := UI.Typography.DISPLAY.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		custom_minimum_size = Vector2(roundf(tw + 36.0), 34.0)
		set_process(false)
		queue_redraw()

	func set_motion_enabled(enabled: bool) -> void:
		_motion = enabled
		queue_redraw()

	func prepare_entrance() -> void:
		banner_reveal = 1.0
		title_drop = 0.0
		chop_stamp = 0.0
		_burst_age = 1.0
		queue_redraw()

	func snap_final() -> void:
		banner_reveal = 1.0
		title_drop = 1.0
		chop_stamp = 1.0
		_burst_age = 1.0
		queue_redraw()

	func trigger_burst() -> void:
		_burst_age = 0.0
		queue_redraw()

	func _draw() -> void:
		var is_win := mood == "victory"
		var is_mutual := mood == "mutual"
		var fsize := 24
		var font := UI.Typography.DISPLAY
		var tw := font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x

		# 1. 日本和风明朝体题名（「首 捷」/「凯 旋」/「惨 胜」/「败 北」）
		var td := clampf(title_drop, 0.0, 1.0)
		if td > 0.01:
			var ink := UI.INK if (is_win or is_mutual) else Color("4a433b")
			var col := Color(ink.r, ink.g, ink.b, td)
			var y_off := lerpf(4.0, 0.0, td)
			draw_string(font, Vector2(0.0, roundf(25.0 + y_off)), headline, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)

		# 2. 题名右侧一枚 20×20 传统日本和风御朱印（落纸盖印微缩弹，零夸张火星）
		var cs := clampf(chop_stamp, 0.0, 1.0)
		if cs > 0.01:
			var chop_cx := roundf(tw + 19.0)
			var chop_cy := 17.0
			var c_scale := lerpf(1.52, 1.0, cs)
			var c_alpha := clampf(cs * 1.45, 0.0, 1.0)
			var chop_col := Color("a83b2b", 0.92 * c_alpha) if is_win else (Color("966434", 0.88 * c_alpha) if is_mutual else Color("7c7266", 0.84 * c_alpha))
			draw_set_transform(Vector2(chop_cx, chop_cy), -0.04, Vector2.ONE * c_scale)
			# 像素倒角朱印外体 + 细白留边（传统木刻落款章）
			draw_rect(Rect2(-9.0, -10.0, 18.0, 20.0), chop_col)
			draw_rect(Rect2(-10.0, -9.0, 20.0, 18.0), chop_col)
			draw_rect(Rect2(-8.0, -8.0, 16.0, 1.0), Color("f6f0e2", 0.34 * c_alpha))
			draw_rect(Rect2(-8.0, 7.0, 16.0, 1.0), Color("f6f0e2", 0.34 * c_alpha))
			draw_rect(Rect2(-8.0, -8.0, 1.0, 16.0), Color("f6f0e2", 0.34 * c_alpha))
			draw_rect(Rect2(7.0, -8.0, 1.0, 16.0), Color("f6f0e2", 0.34 * c_alpha))
			var gw := UI.Typography.HEADING.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(UI.Typography.HEADING, Vector2(roundf(-gw * 0.5), 4.0), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("faf4e6", c_alpha))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class TriumphBackdrop extends Control:
	## 素雅日本和风凯旋背景：仅轻柔飘落的像素淡绯樱瓣与微金箔（彻底去除武侠光柱与爆炸礼花）
	var _clock := 0.0
	var active := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		visible = false

	func set_active(value: bool) -> void:
		active = value
		visible = value
		set_process(value)
		queue_redraw()

	func trigger_celebration_burst() -> void:
		pass

	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()

	func _draw() -> void:
		if not active or size.x < 100.0 or size.y < 100.0:
			return
		# 14 枚轻缓斜飘的淡绯樱瓣与素金箔（侘寂克制，衬托中央和纸捷报笺）
		for i in 14:
			var fi := float(i)
			var fall_speed := 16.0 + fmod(fi * 5.7, 14.0)
			var y := fmod(fi * 59.0 + _clock * fall_speed, size.y + 24.0) - 12.0
			var drift := sin(_clock * 1.15 + fi * 1.7) * 22.0 + _clock * 8.0
			var x := fmod(fi * 113.0 + drift + size.x * 2.0, size.x)
			var edge_fade := sin(clampf(y / maxf(1.0, size.y), 0.0, 1.0) * PI)
			var col := Color("ebb9b2", 0.62 * edge_fade) if i % 3 != 0 else Color("e5c782", 0.54 * edge_fade)
			var sz := Vector2(4, 2) if i % 2 == 0 else Vector2(3, 3)
			draw_rect(Rect2(roundf(x), roundf(y), sz.x, sz.y), col)


class SquadPlinth extends Control:
	## 凯旋像素小队木台单席：活体像素队员挥刃致意 + 胜时 MVP「殊勋」金签 / 败时主承「主承」青铜签 + 滚数输出刻字
	var actor: PixelActor
	var hero_name := ""
	var dmg := 0
	var display_dmg := 0
	var taken := 0
	var fallen := -1
	var is_mvp := false
	var is_tank := false
	var _roll_tween: Tween
	var _salute_played := false
	var _hop_y := 0.0
	var _mvp_clock := 0.0
	var _motion_on := true

	func _init(library: Library, entry: Dictionary, mvp: bool, motion_enabled: bool, tank: bool = false, shared_scale: float = 0.85) -> void:
		hero_name = str(entry.get("name", ""))
		dmg = roundi(float(entry.get("damage_dealt", 0.0)))
		display_dmg = dmg
		taken = roundi(float(entry.get("damage_taken", 0.0)))
		fallen = int(entry.get("fallen_wave", -1))
		is_mvp = mvp
		is_tank = tank and not mvp
		_motion_on = motion_enabled
		custom_minimum_size = Vector2(128, 152)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tooltip_text = "%s · 输出 %d · 承伤 %d%s" % [hero_name, dmg, taken, (" · 第%d波阵亡" % fallen) if fallen > 0 else ""]

		var visual := str(entry.get("visual", ""))
		if not visual.is_empty():
			var probe := PixelActor.new()
			probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			probe.clip_contents = false
			probe.position = Vector2(11, 12)
			probe.size = Vector2(106, 86)
			probe.custom_minimum_size = Vector2(106, 86)
			probe.focus_idle_camera = true
			probe.preserve_relative_size = false
			probe.uniform_pixel_scale = shared_scale
			probe.ground_ratio = 0.96
			probe.set_visual(library, visual)
			if probe.actor.sprite_frames != null:
				actor = probe
				actor.set_motion_enabled(motion_enabled and fallen < 0)
				if fallen > 0:
					actor.modulate = Color(0.62, 0.56, 0.50, 0.72)
				add_child(actor)
				actor.arrange.call_deferred()
			else:
				probe.free()
		resized.connect(_center_actor)
		set_process(is_mvp and _motion_on)

	func _process(delta: float) -> void:
		_mvp_clock += delta
		queue_redraw()

	func prepare_entrance() -> void:
		modulate.a = 0.0
		_hop_y = 12.0
		display_dmg = 0
		_center_actor()
		queue_redraw()

	func play_triumph_beat(delay: float, celebrate: bool) -> void:
		if _roll_tween != null:
			_roll_tween.kill()
		prepare_entrance()
		_roll_tween = create_tween()
		if delay > 0.0:
			_roll_tween.tween_interval(delay)
		_roll_tween.tween_property(self, "modulate:a", 1.0, 0.16)
		_roll_tween.parallel().tween_method(_set_hop_y, 12.0, -4.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_roll_tween.tween_method(_set_hop_y, -4.0, 0.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if celebrate and fallen < 0 and actor != null and actor.actor.sprite_frames != null:
			_roll_tween.tween_callback(_trigger_salute)
		_roll_tween.parallel().tween_method(_set_display_dmg, 0, dmg, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	func finish_immediately() -> void:
		if _roll_tween != null:
			_roll_tween.kill()
			_roll_tween = null
		modulate.a = 1.0
		_hop_y = 0.0
		display_dmg = dmg
		_center_actor()
		queue_redraw()

	func _set_hop_y(val: float) -> void:
		_hop_y = val
		_center_actor()

	func _set_display_dmg(val: int) -> void:
		display_dmg = val
		queue_redraw()

	func _trigger_salute() -> void:
		if _salute_played or actor == null or actor.actor.sprite_frames == null:
			return
		_salute_played = true
		var frames := actor.actor.sprite_frames
		for cand: StringName in [&"attack1", &"attack", &"attack2"]:
			if frames.has_animation(cand):
				actor.play_action(cand)
				var span := clampf(float(frames.get_frame_count(cand)) / maxf(1.0, frames.get_animation_speed(cand)), 0.28, 0.75)
				var back := create_tween()
				back.tween_interval(span)
				back.tween_callback(func():
					if is_instance_valid(actor):
						actor.play_action(actor.library.default_action(actor.visual_id)))
				return

	func _center_actor() -> void:
		if actor != null:
			actor.position = Vector2(roundf((size.x - actor.size.x) * 0.5), 12.0 + roundf(_hop_y))
			actor.arrange()

	func _draw() -> void:
		var cx := roundf(size.x * 0.5)
		var base_y := 95.0
		# 和风极致克制：MVP 仅保留头顶一枚 5×5 像素素金菱星，彻底去除发亮圆光与旋转粒子
		if is_mvp:
			var sy_star := 6.0
			draw_rect(Rect2(cx - 1.0, sy_star - 2.0, 2.0, 5.0), Color("c48f38"))
			draw_rect(Rect2(cx - 2.0, sy_star - 1.0, 5.0, 2.0), Color("c48f38"))
			draw_rect(Rect2(cx - 1.0, sy_star - 1.0, 2.0, 2.0), Color("f7e4b0"))
		if actor == null:
			draw_rect(Rect2(cx - 14.0, 50.0, 28.0, 38.0), Color("d9c8a6") if fallen < 0 else Color("cfc4b2"))
			draw_rect(Rect2(cx - 12.0, 52.0, 24.0, 2.0), Color("a83b2b") if is_mvp else Color("7b5e3f"))
			var initial := hero_name.left(1) if not hero_name.is_empty() else "勇"
			var iw := UI.Typography.HEADING.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(UI.Typography.HEADING, Vector2(roundf(cx - iw * 0.5), 74.0), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.INK)
		# 落在床之间桧木地台上的柔和脚底影
		draw_rect(Rect2(cx - 18.0, base_y - 1.0, 36.0, 3.0), Color(0.24, 0.16, 0.08, 0.24 if fallen < 0 else 0.14))
		# 姓名与极简双行战报（输出 + 承伤）清爽排于木阶下方和纸区，保留最大留白
		var name_w := UI.Typography.HEADING.get_string_size(hero_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(UI.Typography.HEADING, Vector2(roundf(cx - name_w * 0.5), base_y + 20.0), hero_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.INK if fallen < 0 else Color("736858"))
		var dmg_txt := ("输出 %d" % display_dmg) if fallen < 0 else ("第%d波倒 · 输%d" % [fallen, display_dmg])
		var dmg_col := UI.SEAL if fallen > 0 else (Color("8c5e24") if is_mvp else UI.INK)
		var dmg_w := UI.Typography.CAPTION.get_string_size(dmg_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(UI.Typography.CAPTION, Vector2(roundf(cx - dmg_w * 0.5), base_y + 34.0), dmg_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, dmg_col)
		var taken_txt := "承伤 %d" % taken
		var taken_col := Color("5a6a70") if is_tank else UI.MUTED
		var taken_w := UI.Typography.CAPTION.get_string_size(taken_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(UI.Typography.CAPTION, Vector2(roundf(cx - taken_w * 0.5), base_y + 47.0), taken_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, taken_col)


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
	battle_view.camera_changed.connect(func(_z): _sync_camera_reset_visibility())
	_build_settlement()
	visibility_changed.connect(_check_ending_visibility)
	get_window().visibility_changed.connect(_check_ending_visibility)
	set_process(true)


func is_deploying() -> bool:
	return _is_deploying


func _on_follow_unit_changed(unit_id: String) -> void:
	for uid in _ally_tokens:
		var tok: AllyToken = _ally_tokens[uid]
		if is_instance_valid(tok):
			tok.set_following(String(uid) == unit_id)
	_sync_camera_reset_visibility()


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
		_deploy_feedback_tween = create_tween()
		_deploy_feedback_tween.tween_interval(1.35)
		_deploy_feedback_tween.tween_property(deploy_feedback_pill, "modulate:a", 0.0, 0.28)
		_deploy_feedback_tween.tween_callback(func():
			if is_instance_valid(deploy_feedback_pill):
				deploy_feedback_pill.visible = false)


func _process(delta: float) -> void:
	if _retreat_armed:
		_retreat_arm_timer -= delta
		if _retreat_arm_timer <= 0.0:
			_disarm_retreat()


func _disarm_retreat() -> void:
	_retreat_armed = false
	_retreat_arm_timer = 0.0
	if abort_button != null:
		abort_button.text = "撤退"
		abort_button.tooltip_text = "中止本次远征（轻点两次确认防误触）"
		_style_hud_action(abort_button)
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
		if abort_button != null:
			abort_button.text = "确认撤退"
			abort_button.tooltip_text = "再次点击以确认中止本次远征"
			var armed_box := StyleBoxFlat.new()
			armed_box.bg_color = Color("9e3426", 0.86)
			armed_box.set_border_width_all(0)
			armed_box.set_corner_radius_all(2)
			armed_box.content_margin_left = 7
			armed_box.content_margin_right = 7
			armed_box.content_margin_top = 2
			armed_box.content_margin_bottom = 2
			abort_button.add_theme_stylebox_override("normal", armed_box)
			abort_button.add_theme_stylebox_override("hover", armed_box)
			abort_button.add_theme_stylebox_override("focus", armed_box)
			abort_button.add_theme_color_override("font_color", Color("fff1d8"))
			_sync_controls_alpha()
		return
	_disarm_retreat()
	abort_requested.emit()


func _input(event: InputEvent) -> void:
	if not visible or not is_visible_in_tree():
		return
	# Tap-to-skip settlement unroll animation cleanly!
	if _settling and _ending_tween != null:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (
				event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]):
			_finish_ending()
			get_viewport().set_input_as_handled()
			return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	# 任何战斗或布阵态下若已定格单位信息卡，Esc 优先取消定格，不误关窗口或撤出布阵
	if event.keycode == KEY_ESCAPE and not _settling and battle_view != null and battle_view.has_method("get_pinned_unit") and not String(battle_view.get_pinned_unit()).is_empty():
		battle_view.set_pinned_unit("")
		sound_requested.emit("paper", -18.0)
		get_viewport().set_input_as_handled()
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
		elif event.keycode == KEY_ESCAPE:
			deployment_cancel_requested.emit()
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
		if controls_bar != null:
			controls_bar.visible = false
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


func _whisper_pill() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f6efe0", 0.90)
	box.set_border_width_all(0)
	box.set_corner_radius_all(3)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 2)
	box.shadow_color = Color(0.14, 0.10, 0.06, 0.18)
	box.content_margin_left = 10
	box.content_margin_right = 10
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	return box


func _style_walnut_slab(panel: PanelContainer, pad_x := 10.0, pad_top := 4.0, pad_bot := 6.0, _depth := 2.0, with_pins := true, alpha := 0.95) -> void:
	# 复古像素阶梯「锻铁包钉深杉木阵牌」（与本阵木札体系同源，去现代玻璃/塑料光泽）
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = pad_x
	empty.content_margin_right = pad_x
	empty.content_margin_top = pad_top
	empty.content_margin_bottom = pad_bot
	panel.add_theme_stylebox_override("panel", empty)
	panel.draw.connect(func():
		var s := panel.size.floor()
		if s.x < 12.0 or s.y < 12.0:
			return
		var body := Rect2(Vector2.ZERO, Vector2(s.x, maxf(8.0, s.y - 2.0)))
		var step := 2.0
		# 与本阵、历书同源的清雅暖和纸浮札（柔和落地影 + 手抄和纸肌理 + 日光顶沿，零暗黑厚盒与铁皮铆钉）
		panel.draw_rect(Rect2(step, 2.0, body.size.x - step * 2.0, body.size.y), Color(0.14, 0.10, 0.06, 0.22))
		panel.draw_rect(Rect2(0.0, step + 2.0, body.size.x, body.size.y - step * 2.0), Color(0.14, 0.10, 0.06, 0.22))
		var top_p := Color("f6efe0", alpha)
		var bot_p := Color("ebe0c7", alpha)
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, body.size.y), bot_p)
		panel.draw_rect(Rect2(0.0, step, body.size.x, body.size.y - step * 2.0), bot_p)
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, floorf(body.size.y * 0.58)), top_p)
		panel.draw_rect(Rect2(0.0, step, body.size.x, maxf(0.0, floorf(body.size.y * 0.58) - step)), top_p)
		panel.draw_texture_rect(WASHI_TEX, body.grow(-2.0), true, Color(0.96, 0.92, 0.80, 0.40))
		panel.draw_rect(Rect2(step, 0.0, body.size.x - step * 2.0, 1.5), Color(1.0, 0.99, 0.94, 0.82))
		panel.draw_rect(Rect2(step, body.end.y - 2.0, body.size.x - step * 2.0, 2.0), Color(0.36, 0.27, 0.16, 0.20)))


func _style_hud_action(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 24
	button.add_theme_font_override("font", UI.Typography.HEADING)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_color_override("font_color", UI.INK)
	button.add_theme_constant_override("shadow_offset_x", 0)
	button.add_theme_constant_override("shadow_offset_y", 0)
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color("1f1710"))
	button.add_theme_color_override("font_pressed_color", UI.SEAL)
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 7
	empty.content_margin_right = 7
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	button.add_theme_stylebox_override("normal", empty)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("dfd0b0", 0.62)
	hover.set_border_width_all(0)
	hover.set_corner_radius_all(2)
	hover.content_margin_left = 7
	hover.content_margin_right = 7
	hover.content_margin_top = 2
	hover.content_margin_bottom = 2
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("d5c199", 0.82)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	UI.set_icon_surface(button, &"light")


func _build_hud() -> void:
	hud = PanelContainer.new()
	hud.z_index = 2
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	# 轻透暖和纸顶部浮签（彻底替代厚重黑褐矩形顶条）
	var hud_pill := StyleBoxFlat.new()
	hud_pill.bg_color = Color("f5eee0", 0.88)
	hud_pill.set_border_width_all(0)
	hud_pill.set_corner_radius_all(3)
	hud_pill.shadow_size = 6
	hud_pill.shadow_offset = Vector2(0, 2)
	hud_pill.shadow_color = Color(0.14, 0.10, 0.06, 0.18)
	hud_pill.content_margin_left = 12
	hud_pill.content_margin_right = 12
	hud_pill.content_margin_top = 4
	hud_pill.content_margin_bottom = 5
	hud.add_theme_stylebox_override("panel", hud_pill)
	hud.draw.connect(func():
		var hs := hud.size
		if hs.x < 10.0 or hs.y < 10.0:
			return
		hud.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, hs), true, Color(0.96, 0.92, 0.80, 0.42))
		hud.draw_rect(Rect2(2.0, 0.0, hs.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.82))
		hud.draw_rect(Rect2(2.0, hs.y - 1.5, hs.x - 4.0, 1.5), Color(0.36, 0.27, 0.16, 0.18)))
	hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hud.offset_left = -164
	hud.offset_right = 164
	hud.offset_top = 10
	hud.offset_bottom = 48
	add_child(hud)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 3)
	hud.add_child(col)

	var caption_row := HBoxContainer.new()
	caption_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.alignment = BoxContainer.ALIGNMENT_CENTER
	caption_row.add_theme_constant_override("separation", 10)
	col.add_child(caption_row)

	var standard := FieldStandard.new()
	standard.custom_minimum_size = Vector2(14, 21)
	standard.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	standard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(standard)

	stage_label = _paper_label("远征", 14, UI.INK)
	stage_label.add_theme_font_override("font", UI.Typography.HEADING)
	stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(stage_label)

	team_label = _paper_label("", 11, UI.SEAL)
	team_label.mouse_filter = Control.MOUSE_FILTER_PASS
	team_label.visible = false
	caption_row.add_child(team_label)

	wave_label = _paper_label("第 1/3 波", 11, UI.MUTED)
	wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(wave_label)

	battle_detail = _paper_label("00:00", 11, UI.SEAL)
	caption_row.add_child(battle_detail)

	tug_of_war_bar = TugOfWarBar.new()
	tug_of_war_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(tug_of_war_bar)

	wave_bar = ProgressBar.new()
	wave_bar.custom_minimum_size = Vector2(280, 2)
	wave_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_bar.show_percentage = false
	wave_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_track = StyleBoxFlat.new()
	_wave_track.bg_color = Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55)
	_wave_track.set_corner_radius_all(1)
	_wave_fill = StyleBoxFlat.new()
	_wave_fill.bg_color = Color("e0c28a", 0.90)
	_wave_fill.set_corner_radius_all(1)
	wave_bar.add_theme_stylebox_override("background", _wave_track)
	wave_bar.add_theme_stylebox_override("fill", _wave_fill)
	col.add_child(wave_bar)

	roster_label = _hud_label("", 10, Color("e6d8bd"))
	roster_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_label.mouse_filter = Control.MOUSE_FILTER_PASS
	roster_label.visible = false
	col.add_child(roster_label)

	battle_notice = _paper_label("", 12, UI.INK)
	battle_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	battle_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_notice.add_theme_stylebox_override("normal", _whisper_pill())
	battle_notice.hide()
	battle_notice.z_index = 4
	add_child(battle_notice)
	battle_notice.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	battle_notice.offset_left = 240
	battle_notice.offset_right = -240
	battle_notice.offset_top = 52
	battle_notice.offset_bottom = 78

	controls_bar = PanelContainer.new()
	controls_bar.z_index = 2
	controls_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_walnut_slab(controls_bar, 10.0, 3.0, 6.0, 3.5, true, 0.90)
	controls_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls_bar.offset_left = -176
	controls_bar.offset_right = -14
	controls_bar.offset_top = 10
	controls_bar.offset_bottom = 43
	controls_bar.modulate.a = 0.92
	controls_bar.mouse_entered.connect(func(): _controls_hovered = true; _sync_controls_alpha())
	controls_bar.mouse_exited.connect(func(): _controls_hovered = false; _sync_controls_alpha())
	add_child(controls_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	controls_bar.add_child(btn_row)

	reset_cam_button = Button.new()
	reset_cam_button.text = "复位"
	reset_cam_button.tooltip_text = "重置视角（F）"
	_style_hud_action(reset_cam_button)
	reset_cam_button.visible = false
	reset_cam_button.pressed.connect(func(): battle_view.reset_camera())
	btn_row.add_child(reset_cam_button)

	reset_cam_sep = ColorRect.new()
	reset_cam_sep.color = Color("cfa969", 0.35)
	reset_cam_sep.custom_minimum_size = Vector2(2, 2)
	reset_cam_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	reset_cam_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reset_cam_sep.visible = false
	btn_row.add_child(reset_cam_sep)

	speed_button = Button.new()
	speed_button.text = "1×"
	speed_button.tooltip_text = "倍速 1× / 2×（X）"
	_style_hud_action(speed_button)
	speed_button.pressed.connect(func(): speed_requested.emit(1.0 if _current_speed >= 1.5 else 2.0))
	btn_row.add_child(speed_button)

	var sep1 := ColorRect.new()
	sep1.color = Color("cfa969", 0.35)
	sep1.custom_minimum_size = Vector2(2, 2)
	sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_row.add_child(sep1)

	pause_button = Button.new()
	pause_button.text = "暂停"
	pause_button.tooltip_text = "暂停 / 继续（Space）"
	_style_hud_action(pause_button)
	pause_button.pressed.connect(func(): pause_toggled.emit())
	btn_row.add_child(pause_button)

	var sep2 := ColorRect.new()
	sep2.color = Color("cfa969", 0.35)
	sep2.custom_minimum_size = Vector2(2, 2)
	sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn_row.add_child(sep2)

	abort_button = Button.new()
	abort_button.text = "撤退"
	abort_button.tooltip_text = "中止本次远征（轻点两次确认防误触）"
	UI.button_icon(abort_button, "retreat", 16)
	_style_hud_action(abort_button)
	abort_button.pressed.connect(_on_abort_pressed)
	btn_row.add_child(abort_button)

	for btn: Button in [reset_cam_button, speed_button, pause_button, abort_button]:
		btn.mouse_entered.connect(func(): _controls_hovered = true; _sync_controls_alpha())
		btn.mouse_exited.connect(func(): _controls_hovered = false; _sync_controls_alpha())
		btn.focus_entered.connect(func(): _controls_focused = true; _sync_controls_alpha())
		btn.focus_exited.connect(func(): _controls_focused = false; _sync_controls_alpha())

	# 左下我方队伍命牌条（清爽实战版：64×74 暖和纸浮牌，点击跟镜并定格右下信息卡）
	var ally_dock := MarginContainer.new()
	ally_dock.name = "AllySquadDock"
	ally_dock.z_index = 2
	ally_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ally_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ally_dock.offset_left = 14
	ally_dock.offset_bottom = -12
	ally_dock.offset_top = -88
	ally_dock.offset_right = 460
	add_child(ally_dock)
	ally_strip = HBoxContainer.new()
	ally_strip.name = "AllySquadStrip"
	ally_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ally_strip.add_theme_constant_override("separation", 8)
	ally_strip.visible = false
	ally_dock.add_child(ally_strip)

	# 右下角和纸浮笺单位信息卡（悬停即现 · 左键定格实时追踪 · 布阵态自动抬升避让开战按钮）
	unit_inspect_card = UnitInspectCard.new(_library)
	unit_inspect_card.z_index = 3
	unit_inspect_card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	unit_inspect_card.offset_left = -282
	unit_inspect_card.offset_right = -14
	unit_inspect_card.offset_top = -118
	unit_inspect_card.offset_bottom = -12
	add_child(unit_inspect_card)

	# 可观察暂歇态氛围层：仅极淡暖墨压色，绝不拦截鼠标（暂停期间可自由悬停单位、缩放与拖镜观战）
	pause_scrim = ColorRect.new()
	pause_scrim.z_index = 1
	pause_scrim.color = Color("1b140e", 0.10)
	pause_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_scrim.visible = false
	add_child(pause_scrim)

	wave_banner = WaveBanner.new()
	wave_banner.z_index = 3
	wave_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	wave_banner.offset_left = 180
	wave_banner.offset_right = -180
	wave_banner.offset_top = 64
	wave_banner.offset_bottom = 104
	add_child(wave_banner)

	wave_pause_banner = PanelContainer.new()
	wave_pause_banner.z_index = 2
	wave_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wave_pause_banner.add_theme_stylebox_override("panel", _whisper_pill())
	wave_pause_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	wave_pause_banner.offset_left = -74
	wave_pause_banner.offset_right = 74
	wave_pause_banner.offset_top = 54
	wave_pause_banner.offset_bottom = 80
	wave_pause_banner.visible = false
	add_child(wave_pause_banner)
	wave_pause_label = _paper_label("整备迎敌", 11, Color("3c6b4a"))
	wave_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_pause_banner.add_child(wave_pause_label)

	# 可观察暂歇浮条：立体胡桃木双键座「继续 · 调阵」
	pause_banner = PanelContainer.new()
	pause_banner.z_index = 3
	pause_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_walnut_slab(pause_banner, 12.0, 5.0, 8.0, 4.0, true, 0.95)
	pause_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pause_banner.offset_left = -82
	pause_banner.offset_right = 82
	pause_banner.offset_top = -54
	pause_banner.offset_bottom = -16
	pause_banner.visible = false
	add_child(pause_banner)
	var pause_row := HBoxContainer.new()
	pause_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_row.add_theme_constant_override("separation", 8)
	pause_banner.add_child(pause_row)
	pause_resume_button = Button.new()
	pause_resume_button.text = "继续"
	pause_resume_button.tooltip_text = "继续战斗（Space）"
	_style_hud_action(pause_resume_button)
	pause_resume_button.add_theme_color_override("font_color", UI.SEAL)
	pause_resume_button.pressed.connect(func(): pause_toggled.emit())
	pause_row.add_child(pause_resume_button)
	var pause_div2 := ColorRect.new()
	pause_div2.color = Color("8b7252", 0.36)
	pause_div2.custom_minimum_size = Vector2(2, 2)
	pause_div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_row.add_child(pause_div2)
	pause_redeploy_button = Button.new()
	pause_redeploy_button.text = "调阵"
	pause_redeploy_button.tooltip_text = "返回本关战前布阵"
	_style_hud_action(pause_redeploy_button)
	pause_redeploy_button.pressed.connect(func(): redeploy_requested.emit())
	pause_row.add_child(pause_redeploy_button)

	# 战前排兵布阵底部浮控（左：浅桧木简「重置」 | 中：天然浅桧木点将长栏 | 右：手雕朱泥军印「开战」）
	deploy_dock = MarginContainer.new()
	deploy_dock.name = "DeployBarDock"
	deploy_dock.z_index = 3
	deploy_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	deploy_dock.offset_left = 18
	deploy_dock.offset_right = -18
	deploy_dock.offset_top = -110
	deploy_dock.offset_bottom = -12
	deploy_dock.visible = false
	add_child(deploy_dock)
	var deploy_row := HBoxContainer.new()
	deploy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_row.add_theme_constant_override("separation", 12)
	deploy_dock.add_child(deploy_row)
	var reset_inner := HBoxContainer.new()
	reset_inner.size_flags_vertical = Control.SIZE_SHRINK_END
	reset_inner.add_theme_constant_override("separation", 8)
	deploy_row.add_child(reset_inner)
	deploy_reset_button = Button.new()
	deploy_reset_button.text = "重置"
	deploy_reset_button.tooltip_text = "恢复该地形默认站位"
	deploy_reset_button.custom_minimum_size = Vector2(68, 34)
	deploy_reset_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_cedar_slip_button(deploy_reset_button, 16.0, 6.0)
	deploy_reset_button.pressed.connect(func():
		sound_requested.emit("paper", -16.0)
		deployment_reset_requested.emit())
	reset_inner.add_child(deploy_reset_button)
	deploy_hint_label = _hud_label("", 11, Color("f0d79a"))
	deploy_hint_label.visible = false
	reset_inner.add_child(deploy_hint_label)
	var left_spacer := Control.new()
	left_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_row.add_child(left_spacer)

	# 居中天然浅桧木点将长栏：上方完全透明让备战英雄直接站在开阔实景空气中，仅底部绘制温润浅桧木台栏与柔和落地影！
	deploy_bench_panel = PanelContainer.new()
	deploy_bench_panel.name = "DeployBenchTray"
	deploy_bench_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	deploy_bench_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	var rail_margin := StyleBoxEmpty.new()
	rail_margin.content_margin_left = 18.0
	rail_margin.content_margin_right = 18.0
	rail_margin.content_margin_top = 0.0
	rail_margin.content_margin_bottom = 4.0
	deploy_bench_panel.add_theme_stylebox_override("panel", rail_margin)
	deploy_bench_panel.draw.connect(func():
		var s := deploy_bench_panel.size
		if s.x < 40.0 or s.y < 28.0:
			return
		var plank_y := s.y - 26.0
		var plank_h := 22.0
		# 柔和落地影
		deploy_bench_panel.draw_rect(Rect2(6.0, plank_y + plank_h, s.x - 12.0, 4.0), Color(0.10, 0.07, 0.04, 0.24))
		# 浅桧木横板台面与木纹立面（与本阵檐廊同源质感）
		deploy_bench_panel.draw_rect(Rect2(4.0, plank_y, s.x - 8.0, 5.0), Color("f2e6cc", 0.94))
		deploy_bench_panel.draw_rect(Rect2(2.0, plank_y + 5.0, s.x - 4.0, plank_h - 5.0), Color("e5d4b0", 0.94))
		deploy_bench_panel.draw_texture_rect(BAMBOO_TEX, Rect2(4.0, plank_y + 1.0, s.x - 8.0, plank_h - 2.0), true, Color(1.0, 0.96, 0.88, 0.52))
		deploy_bench_panel.draw_rect(Rect2(6.0, plank_y, s.x - 12.0, 1.5), Color(1.0, 0.99, 0.95, 0.85))
		deploy_bench_panel.draw_rect(Rect2(4.0, plank_y + plank_h - 2.0, s.x - 8.0, 2.0), Color("8d6e47", 0.42))
		# 左右浅雕木榫端头
		deploy_bench_panel.draw_rect(Rect2(0.0, plank_y + 2.0, 4.0, plank_h - 3.0), Color("b8986b", 0.92))
		deploy_bench_panel.draw_rect(Rect2(s.x - 4.0, plank_y + 2.0, 4.0, plank_h - 3.0), Color("b8986b", 0.92)))
	deploy_row.add_child(deploy_bench_panel)
	var bench_shell := HBoxContainer.new()
	bench_shell.alignment = BoxContainer.ALIGNMENT_CENTER
	bench_shell.add_theme_constant_override("separation", 8)
	deploy_bench_panel.add_child(bench_shell)
	deploy_budget_label = _paper_label("", 10, Color("6c573f"))
	deploy_budget_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deploy_budget_label.size_flags_vertical = Control.SIZE_SHRINK_END
	deploy_budget_label.custom_minimum_size = Vector2(0, 22)
	deploy_budget_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deploy_budget_label.mouse_filter = Control.MOUSE_FILTER_PASS
	deploy_budget_label.visible = false
	bench_shell.add_child(deploy_budget_label)
	deploy_bench_row = HBoxContainer.new()
	deploy_bench_row.name = "DeployBenchRow"
	deploy_bench_row.add_theme_constant_override("separation", 8)
	bench_shell.add_child(deploy_bench_row)
	deploy_bench_empty = _paper_label("全员在阵", 11, UI.MUTED)
	deploy_bench_empty.size_flags_vertical = Control.SIZE_SHRINK_END
	deploy_bench_empty.custom_minimum_size = Vector2(0, 22)
	deploy_bench_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	deploy_bench_empty.tooltip_text = "拖出红区或右键角色可退回备战席"
	deploy_bench_empty.mouse_filter = Control.MOUSE_FILTER_PASS
	deploy_bench_empty.visible = false
	bench_shell.add_child(deploy_bench_empty)

	var right_spacer := Control.new()
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deploy_row.add_child(right_spacer)
	deploy_start_button = Button.new()
	deploy_start_button.name = "DeployStartButton"
	deploy_start_button.text = "开战"
	deploy_start_button.tooltip_text = "按当前阵型开战（Enter）"
	deploy_start_button.custom_minimum_size = Vector2(130, 46)
	deploy_start_button.size_flags_vertical = Control.SIZE_SHRINK_END
	deploy_start_button.add_theme_font_size_override("font_size", 15)
	deploy_start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.button_icon(deploy_start_button, "start", 18)
	UI.style_war_order_button(deploy_start_button, "vermilion", 24.0, 8.0)
	deploy_start_button.pressed.connect(func():
		sound_requested.emit("wood", -14.0)
		deployment_confirm_requested.emit())
	deploy_row.add_child(deploy_start_button)

	# 战前非法落格轻提示条（无弹窗打断）
	deploy_feedback_pill = PanelContainer.new()
	deploy_feedback_pill.z_index = 4
	deploy_feedback_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deploy_feedback_pill.add_theme_stylebox_override("panel", _whisper_pill())
	deploy_feedback_pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	deploy_feedback_pill.offset_left = -150
	deploy_feedback_pill.offset_right = 150
	deploy_feedback_pill.offset_top = -134
	deploy_feedback_pill.offset_bottom = -108
	deploy_feedback_pill.visible = false
	add_child(deploy_feedback_pill)
	deploy_feedback_label = _paper_label("", 11, UI.SEAL)
	deploy_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deploy_feedback_pill.add_child(deploy_feedback_label)

	hud.visible = false
	controls_bar.visible = false
	abort_button.visible = false


func _sync_camera_reset_visibility() -> void:
	if reset_cam_button == null or reset_cam_sep == null or battle_view == null:
		return
	var moved: bool = battle_view.has_method("is_camera_offset") and battle_view.is_camera_offset()
	reset_cam_button.visible = moved
	reset_cam_sep.visible = moved
	if controls_bar != null:
		controls_bar.offset_left = -232 if moved else -176


func _clear_ally_strip() -> void:
	_ally_tokens.clear()
	if ally_strip != null:
		for child in ally_strip.get_children():
			child.queue_free()
		ally_strip.visible = false


func _sync_ally_strip(units: Array, live: bool) -> void:
	if ally_strip == null:
		return
	if not live:
		ally_strip.visible = false
		return
	var allies: Array[Dictionary] = []
	for u in units:
		if u is Dictionary and String(u.get("team", "")) == "red":
			allies.append(u)
	ally_strip.visible = not allies.is_empty()
	if allies.is_empty():
		return
	var seen_ids := {}
	for u in allies:
		var uid := str(u.get("id", ""))
		var vis := str(u.get("visual", ""))
		if uid.is_empty() or vis.is_empty():
			continue
		seen_ids[uid] = true
		var tok: AllyToken = _ally_tokens.get(uid)
		if tok == null or not is_instance_valid(tok) or tok.visual_id != vis:
			if tok != null and is_instance_valid(tok):
				tok.queue_free()
			tok = AllyToken.new(_library, uid, vis)
			tok.hovered_changed.connect(func(id: String, entered: bool):
				_token_hovered_id = id if entered else ("" if _token_hovered_id == id else _token_hovered_id)
				if battle_view != null and battle_view.has_method("set_focused_unit"):
					battle_view.set_focused_unit(id if entered else "")
				_refresh_inspect_card())
			tok.focus_requested.connect(func(id: String):
				if battle_view != null and battle_view.has_method("focus_unit"):
					battle_view.focus_unit(id))
			ally_strip.add_child(tok)
			_ally_tokens[uid] = tok
		var uname := _resolve_unit_name(u, _last_snapshot)
		tok.update_unit(float(u.get("hp", 0.0)), float(u.get("max_hp", 1.0)), uname, _motion_enabled)
	for stale_id in _ally_tokens.keys():
		if not seen_ids.has(stale_id):
			var stale: Node = _ally_tokens[stale_id]
			if is_instance_valid(stale):
				stale.queue_free()
			_ally_tokens.erase(stale_id)


func _resolve_unit_name(unit: Dictionary, snap: Dictionary) -> String:
	var uname := str(unit.get("name", ""))
	if uname.is_empty():
		var ally_names: Dictionary = snap.get("ally_names", {})
		uname = str(ally_names.get(str(unit.get("id", "")), ""))
	if uname.is_empty() and bool(unit.get("boss", false)):
		uname = str(snap.get("boss_title", ""))
	if uname.is_empty():
		uname = _library.title(str(unit.get("visual", "")))
	return uname


func _hide_inspect_card(immediate := false) -> void:
	if unit_inspect_card == null:
		return
	_inspect_visible = false
	if _inspect_tween != null:
		_inspect_tween.kill()
		_inspect_tween = null
	if immediate or not _motion_enabled or not is_inside_tree():
		unit_inspect_card.visible = false
		unit_inspect_card.modulate.a = 0.0
		return
	_inspect_tween = create_tween()
	_inspect_tween.tween_property(unit_inspect_card, "modulate:a", 0.0, 0.10)
	_inspect_tween.tween_callback(func():
		if is_instance_valid(unit_inspect_card) and not _inspect_visible:
			unit_inspect_card.visible = false)


func _refresh_inspect_card() -> void:
	if unit_inspect_card == null or _last_snapshot.is_empty() or _settling:
		_hide_inspect_card(true)
		return
	var settlement: Dictionary = _last_snapshot.get("settlement", {})
	if not settlement.is_empty():
		_hide_inspect_card(true)
		return
	var units: Array = _last_snapshot.get("units", [])
	if units.is_empty():
		_hide_inspect_card(true)
		return
	var by_id := {}
	for u in units:
		if u is Dictionary:
			by_id[str(u.get("id", ""))] = u
	var pinned_id := String(battle_view.get_pinned_unit()) if (battle_view != null and battle_view.has_method("get_pinned_unit")) else ""
	if not pinned_id.is_empty() and not by_id.has(pinned_id):
		if battle_view != null and battle_view.has_method("set_pinned_unit"):
			battle_view.set_pinned_unit("")
		pinned_id = ""
	var hover_id := _token_hovered_id
	if hover_id.is_empty() and battle_view != null and battle_view.has_method("get_hovered_unit"):
		hover_id = String(battle_view.get_hovered_unit())
	var target_id := hover_id if (not hover_id.is_empty() and by_id.has(hover_id)) else pinned_id
	if target_id.is_empty() or not by_id.has(target_id):
		_hide_inspect_card(false)
		return
	var unit: Dictionary = by_id[target_id]
	var uname := _resolve_unit_name(unit, _last_snapshot)
	var foe_id := str(unit.get("target_id", ""))
	var foe_name := _resolve_unit_name(by_id[foe_id], _last_snapshot) if by_id.has(foe_id) else ""
	var is_pinned := (target_id == pinned_id)
	# 布阵态自动抬升至「开战」按钮上方，战斗态贴合右下角留白区，零遮挡
	if _is_deploying:
		unit_inspect_card.offset_bottom = -70
		unit_inspect_card.offset_top = -176
	else:
		unit_inspect_card.offset_bottom = -12
		unit_inspect_card.offset_top = -118
	(unit_inspect_card as UnitInspectCard).update_unit(unit, uname, foe_name, is_pinned, _is_deploying)
	if not _inspect_visible:
		_inspect_visible = true
		if _inspect_tween != null:
			_inspect_tween.kill()
			_inspect_tween = null
		unit_inspect_card.visible = true
		if _motion_enabled and is_inside_tree():
			_inspect_tween = create_tween()
			_inspect_tween.tween_property(unit_inspect_card, "modulate:a", 1.0, 0.12)
		else:
			unit_inspect_card.modulate.a = 1.0


func _sync_controls_alpha() -> void:
	if controls_bar == null:
		return
	var active := _controls_hovered or _controls_focused or _is_paused or _current_speed >= 1.5 or _retreat_armed
	var target := 1.0 if active else 0.82
	if _controls_tween != null:
		_controls_tween.kill()
		_controls_tween = null
	if not _motion_enabled or not is_inside_tree():
		controls_bar.modulate.a = target
		return
	_controls_tween = create_tween()
	_controls_tween.tween_property(controls_bar, "modulate:a", target, 0.16)

func _reset_wave_highlight() -> void:
	if _wave_tween != null:
		_wave_tween.kill()
		_wave_tween = null
	_wave_track.bg_color = Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55)


func _highlight_wave() -> void:
	_reset_wave_highlight()
	_wave_track.bg_color = Color("d8a95d")
	_wave_tween = create_tween()
	_wave_tween.tween_property(_wave_track, "bg_color", Color(TRACK_INK.r, TRACK_INK.g, TRACK_INK.b, 0.55), 0.48)


func _on_wave_arrived() -> void:
	_highlight_wave()


func _hide_wave_banner() -> void:
	if _wave_banner_tween != null:
		_wave_banner_tween.kill()
		_wave_banner_tween = null
	if wave_banner != null:
		wave_banner.visible = false
		wave_banner.modulate.a = 0.0


func _show_wave_banner(caption: String) -> void:
	if wave_banner == null or not _motion_enabled or caption.is_empty():
		return
	_hide_wave_banner()
	sound_requested.emit("wave_drum", -17.0)
	(wave_banner as WaveBanner).text = caption
	wave_banner.visible = true
	wave_banner.modulate.a = 0.0
	wave_banner.queue_redraw()
	_wave_banner_tween = create_tween()
	_wave_banner_tween.tween_property(wave_banner, "modulate:a", 1.0, 0.14)
	_wave_banner_tween.tween_interval(0.48)
	_wave_banner_tween.tween_property(wave_banner, "modulate:a", 0.0, 0.25)
	_wave_banner_tween.tween_callback(func(): wave_banner.visible = false)


func _hud_label(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", HUD_INK)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color("1f181295"))
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.add_theme_constant_override("shadow_offset_x", 0)
	return label


func _target_scroll_paper_width() -> float:
	return minf(496.0, maxf(360.0, size.x - 96.0))


## 日本和风「手抄和纸战报笺」（与 confirmation_dialog.gd / 历书 / 异闻图鉴 100% 同源）：
## 唯一整洁暖米和纸笺面 + 顶沿 3px 语义色眉 + 明朝体题名与方朱印 + 内嵌浅砂桧木床之间小队展台 + 紧凑收尾操作栏，
## 彻底告别零散漂浮碎片、武侠毛笔字与云雾特效。
func _build_settlement() -> void:
	settle_scrim = TextureRect.new()
	settle_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	settle_scrim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	settle_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_scrim.visible = false
	settle_scrim.z_index = 2
	add_child(settle_scrim)
	settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_settlement_veil(true)

	settle_sparks = TriumphBackdrop.new()
	settle_sparks.z_index = 2
	add_child(settle_sparks)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.z_index = 3
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 18
	margin.offset_right = -18
	margin.offset_top = 12
	margin.offset_bottom = -14

	settle_panel = PanelContainer.new()
	settle_panel.visible = false
	settle_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settle_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settle_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	margin.add_child(settle_panel)

	settle_scroll_clip = Control.new()
	settle_scroll_clip.clip_contents = false
	settle_scroll_clip.mouse_filter = Control.MOUSE_FILTER_PASS
	settle_panel.add_child(settle_scroll_clip)

	# 唯一主和纸战报笺（零外描边，靠三层柔和 AO 投影 + 顶沿 3px 语义色眉 + 手抄和纸肌理塑形）
	settle_scroll_paper = PanelContainer.new()
	settle_scroll_paper.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	var sync_scroll_clip := func():
		if settle_scroll_clip == null or settle_scroll_paper == null:
			return
		var full_w := _target_scroll_paper_width()
		var min_sz := settle_scroll_paper.get_combined_minimum_size()
		var h := maxf(210.0, min_sz.y)
		settle_scroll_paper.size = Vector2(full_w, h)
		settle_scroll_paper.position = Vector2(roundf((settle_scroll_clip.size.x - full_w) * 0.5), 0.0)
		if not is_equal_approx(settle_scroll_clip.custom_minimum_size.y, h):
			settle_scroll_clip.custom_minimum_size.y = h
	settle_scroll_clip.resized.connect(sync_scroll_clip)
	settle_scroll_paper.minimum_size_changed.connect(sync_scroll_clip)
	var sheet_style := StyleBoxFlat.new()
	sheet_style.bg_color = Color("f6f0e2")
	sheet_style.set_border_width_all(0)
	sheet_style.set_corner_radius_all(4)
	sheet_style.shadow_size = 18
	sheet_style.shadow_offset = Vector2(0, 7)
	sheet_style.shadow_color = Color(0.12, 0.09, 0.06, 0.24)
	sheet_style.content_margin_left = 26.0
	sheet_style.content_margin_right = 26.0
	sheet_style.content_margin_top = 20.0
	sheet_style.content_margin_bottom = 18.0
	settle_scroll_paper.add_theme_stylebox_override("panel", sheet_style)
	settle_scroll_paper.draw.connect(func():
		var s := settle_scroll_paper.size
		if s.x < 40.0 or s.y < 40.0:
			return
		# 和纸纤维底纹 + 顶沿方向暖光 + 3px 语义色眉（胜利朱砂 / 失利素石）
		settle_scroll_paper.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.96, 0.92, 0.80, 0.42))
		var brow := Color("a83b2b") if _last_won else Color("7d7366")
		settle_scroll_paper.draw_rect(Rect2(0.0, 0.0, s.x, 3.0), brow)
		settle_scroll_paper.draw_rect(Rect2(0.0, 3.0, s.x, 1.0), Color(1.0, 0.99, 0.95, 0.72))
		settle_scroll_paper.draw_rect(Rect2(0.0, s.y - 2.0, s.x, 2.0), Color(0.36, 0.27, 0.16, 0.12)))
	settle_scroll_clip.add_child(settle_scroll_paper)

	settle_columns = BoxContainer.new()
	settle_columns.vertical = true
	settle_columns.add_theme_constant_override("separation", 12)
	settle_scroll_paper.add_child(settle_columns)

	# 1. 笺首单行秩序排版：左「明朝体题名 + 方朱印」 | 右「关卡 · 用时 · 解锁」
	var header_line := HBoxContainer.new()
	header_line.alignment = BoxContainer.ALIGNMENT_BEGIN
	header_line.add_theme_constant_override("separation", 8)
	settle_columns.add_child(header_line)

	settle_seal = TriumphBanner.new()
	header_line.add_child(settle_seal)

	var header_spacer := Control.new()
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_line.add_child(header_spacer)

	var meta_col := HBoxContainer.new()
	meta_col.alignment = BoxContainer.ALIGNMENT_END
	meta_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_theme_constant_override("separation", 8)
	header_line.add_child(meta_col)

	settle_title = _paper_label("", 12, UI.INK)
	settle_title.visible = false
	meta_col.add_child(settle_title)

	settle_stage = _paper_label("", 14, UI.INK)
	settle_stage.add_theme_font_override("font", UI.Typography.HEADING)
	settle_stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(settle_stage)

	settle_wave = _paper_label("", 12, UI.MUTED)
	settle_wave.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(settle_wave)

	settle_time = _paper_label("", 12, UI.MUTED)
	settle_time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_col.add_child(settle_time)

	settle_note = _paper_label("", 12, UI.SEAL)
	settle_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_note.mouse_filter = Control.MOUSE_FILTER_PASS
	meta_col.add_child(settle_note)

	settle_unlock = _paper_label("", 12, Color("56734b"))
	settle_unlock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_unlock.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	settle_unlock.visible = false
	meta_col.add_child(settle_unlock)

	settle_no_loot = _paper_label("未获奖励", 12, UI.MUTED)
	settle_no_loot.visible = false
	meta_col.add_child(settle_no_loot)

	# 眉首单细分割线（纯正日本版式秩序）
	var top_rule := ColorRect.new()
	top_rule.color = Color("9c8668", 0.22)
	top_rule.custom_minimum_size = Vector2(0, 1)
	top_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_columns.add_child(top_rule)

	# 2. 内嵌「床之间」浅砂桧木展台（纯净无杂物衬底，令原始比例像素英雄剪影一目了然）
	var dais_stage := PanelContainer.new()
	_settle_dais_stage = dais_stage
	dais_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var dais_pad := StyleBoxEmpty.new()
	dais_pad.content_margin_left = 12.0
	dais_pad.content_margin_right = 12.0
	dais_pad.content_margin_top = 4.0
	dais_pad.content_margin_bottom = 2.0
	dais_stage.add_theme_stylebox_override("panel", dais_pad)
	dais_stage.draw.connect(func():
		var ds := dais_stage.size
		if ds.x < 60.0 or ds.y < 104.0:
			return
		var wall_h := 101.0
		var win_tone := _last_won
		var alcove_bg := Color("ede4cf") if win_tone else Color("e6e0d2")
		var floor_top := Color("e2d2b3") if win_tone else Color("d6cec0")
		var floor_edge := Color("c6b08a", 0.55) if win_tone else Color("b4aa9a", 0.50)
		# 浅砂内凹床之间背景（仅明度沉降，零边框线）
		dais_stage.draw_rect(Rect2(0.0, 0.0, ds.x, wall_h), alcove_bg)
		dais_stage.draw_texture_rect(WASHI_TEX, Rect2(0.0, 0.0, ds.x, wall_h), true, Color(0.95, 0.90, 0.78, 0.28))
		# 顶部 2px 轻柔内凹影
		dais_stage.draw_rect(Rect2(0.0, 0.0, ds.x, 2.0), Color(0.24, 0.18, 0.12, 0.08))
		# 底部 12px 天然桧木地板带（精准承托小队双脚与落影）
		dais_stage.draw_rect(Rect2(0.0, wall_h - 12.0, ds.x, 12.0), floor_top)
		dais_stage.draw_texture_rect(BAMBOO_TEX, Rect2(0.0, wall_h - 12.0, ds.x, 12.0), true, Color(1.0, 0.96, 0.88, 0.42))
		dais_stage.draw_rect(Rect2(0.0, wall_h - 12.0, ds.x, 1.0), Color(1.0, 0.99, 0.95, 0.65))
		dais_stage.draw_rect(Rect2(0.0, wall_h - 1.0, ds.x, 1.0), floor_edge))
	settle_columns.add_child(dais_stage)

	settle_stats_row = HBoxContainer.new()
	settle_stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settle_stats_row.add_theme_constant_override("separation", 12)
	settle_stats_row.visible = false
	dais_stage.add_child(settle_stats_row)

	# 3. 战利品清爽单行（直接融于同一张和纸笺内，零盒中盒嵌套）
	settle_loot_tray = PanelContainer.new()
	settle_loot_tray.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var loot_box := StyleBoxFlat.new()
	loot_box.bg_color = Color("eee5d1", 0.78)
	loot_box.set_border_width_all(0)
	loot_box.set_corner_radius_all(3)
	loot_box.content_margin_left = 14
	loot_box.content_margin_right = 14
	loot_box.content_margin_top = 6
	loot_box.content_margin_bottom = 6
	settle_loot_tray.add_theme_stylebox_override("panel", loot_box)
	settle_columns.add_child(settle_loot_tray)

	settle_loot_row = HBoxContainer.new()
	settle_loot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settle_loot_row.add_theme_constant_override("separation", 12)
	settle_loot_tray.add_child(settle_loot_row)

	settle_loot = preload("res://scripts/views/resource_text.gd").new()
	settle_loot.role = &"section"
	settle_loot.icon_extent = 18
	settle_loot.show_resource_names = false
	settle_loot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settle_loot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_loot.autowrap_mode = TextServer.AUTOWRAP_OFF
	settle_loot.add_theme_color_override("default_color", UI.INK)
	settle_loot_row.add_child(settle_loot)

	settle_bonus_lbl = _paper_label("", 11, Color("8a5d24"))
	settle_bonus_lbl.visible = false
	settle_bonus_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_loot_row.add_child(settle_bonus_lbl)

	settle_curio_btn = Button.new()
	settle_curio_btn.name = "SettleCurioSlip"
	settle_curio_btn.visible = false
	settle_curio_btn.custom_minimum_size = Vector2(0, 30)
	settle_curio_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_curio_btn.focus_mode = Control.FOCUS_NONE
	settle_curio_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	settle_curio_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	settle_curio_btn.add_theme_constant_override("icon_max_width", 22)
	settle_curio_btn.add_theme_constant_override("h_separation", 6)
	settle_curio_btn.add_theme_font_override("font", UI.Typography.HEADING)
	settle_curio_btn.add_theme_font_size_override("font_size", 12)
	settle_curio_btn.add_theme_color_override("font_color", UI.SEAL)
	settle_curio_btn.add_theme_color_override("font_hover_color", UI.SEAL)
	settle_curio_btn.add_theme_color_override("font_pressed_color", UI.SEAL)
	var c_norm := StyleBoxFlat.new()
	c_norm.bg_color = Color("e7d9bc")
	c_norm.set_border_width_all(0)
	c_norm.set_corner_radius_all(3)
	c_norm.content_margin_left = 8.0
	c_norm.content_margin_right = 10.0
	c_norm.content_margin_top = 3.0
	c_norm.content_margin_bottom = 3.0
	var c_hov := c_norm.duplicate() as StyleBoxFlat
	c_hov.bg_color = Color("f7ecd4")
	settle_curio_btn.add_theme_stylebox_override("normal", c_norm)
	settle_curio_btn.add_theme_stylebox_override("hover", c_hov)
	settle_curio_btn.add_theme_stylebox_override("pressed", c_hov)
	settle_curio_btn.add_theme_stylebox_override("focus", c_hov)
	settle_curio_btn.pressed.connect(func():
		if not _settle_curio_id.is_empty():
			sound_requested.emit("paper", -14.0)
			bag_curio_requested.emit(_settle_curio_id))
	settle_loot_row.add_child(settle_curio_btn)


	# 底部分割细线
	var foot_rule := ColorRect.new()
	foot_rule.color = Color("9c8668", 0.20)
	foot_rule.custom_minimum_size = Vector2(0, 1)
	foot_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_columns.add_child(foot_rule)

	# 4. 笺尾操作行：左「静默新图鉴书签」 | 右「舆图 / 调阵 / 下一关（或再战・整备）」
	var foot_row := HBoxContainer.new()
	foot_row.alignment = BoxContainer.ALIGNMENT_END
	foot_row.add_theme_constant_override("separation", 8)
	settle_columns.add_child(foot_row)

	settle_codex_button = Button.new()
	settle_codex_button.name = "SettleCodexNotice"
	settle_codex_button.text = ""
	settle_codex_button.custom_minimum_size = Vector2(34, 34)
	settle_codex_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	settle_codex_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_codex_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	settle_codex_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button_icon(settle_codex_button, "book", 18)
	var codex_norm := StyleBoxFlat.new()
	codex_norm.bg_color = Color("ebe1cb")
	codex_norm.set_border_width_all(0)
	codex_norm.set_corner_radius_all(3)
	var codex_hov := codex_norm.duplicate() as StyleBoxFlat
	codex_hov.bg_color = Color("faf4e6")
	settle_codex_button.add_theme_stylebox_override("normal", codex_norm)
	settle_codex_button.add_theme_stylebox_override("hover", codex_hov)
	settle_codex_button.add_theme_stylebox_override("pressed", codex_hov)
	settle_codex_button.add_theme_stylebox_override("focus", codex_hov)
	var red_dot := Control.new()
	red_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	red_dot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	red_dot.draw.connect(func():
		var rs := red_dot.size
		red_dot.draw_rect(Rect2(rs.x - 9.0, 4.0, 5.0, 5.0), Color("a83b2b"))
		red_dot.draw_rect(Rect2(rs.x - 8.0, 5.0, 2.0, 2.0), Color("f8d6a8", 0.85)))
	settle_codex_button.add_child(red_dot)
	settle_codex_button.pressed.connect(func():
		if not _settle_codex_id.is_empty():
			codex_requested.emit(_settle_codex_id))
	settle_codex_button.hide()
	foot_row.add_child(settle_codex_button)

	settle_hint = _paper_label("", 11, UI.MUTED)
	settle_hint.visible = false
	foot_row.add_child(settle_hint)

	var foot_spacer := Control.new()
	foot_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_row.add_child(foot_spacer)

	settle_actions = HBoxContainer.new()
	settle_actions.size_flags_horizontal = Control.SIZE_SHRINK_END
	settle_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_actions.alignment = BoxContainer.ALIGNMENT_END
	settle_actions.add_theme_constant_override("separation", 8)
	foot_row.add_child(settle_actions)

	resized.connect(_arrange_settlement)
	settle_panel.resized.connect(_size_settlement_shade)
	_arrange_settlement()

	settle_map_button = _button("舆图", func(): settle_action.emit("map"))
	UI.button_icon(settle_map_button, "map", 16)
	settle_map_button.tooltip_text = "返回舆图（M）"
	settle_actions.add_child(settle_map_button)
	settle_team_button = _button("整备", func(): settle_action.emit("team"))
	UI.button_icon(settle_team_button, "party", 16)
	settle_team_button.tooltip_text = "前往居所升级或强化"
	settle_actions.add_child(settle_team_button)
	settle_redeploy_button = _button("调阵", func(): settle_action.emit("redeploy"))
	settle_redeploy_button.tooltip_text = "回到本关重新编队与布阵"
	settle_actions.add_child(settle_redeploy_button)
	settle_retry_button = _button("再战", func(): settle_action.emit("retry"))
	UI.button_icon(settle_retry_button, "retry", 16)
	settle_retry_button.tooltip_text = "再战本关（R）"
	settle_actions.add_child(settle_retry_button)
	settle_next_button = _button("下一关", func(): settle_action.emit("next"))
	UI.button_icon(settle_next_button, "next", 16)
	settle_next_button.tooltip_text = "进入下一关（Enter）"
	settle_actions.add_child(settle_next_button)


func _arrange_settlement() -> void:
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
		var h := maxf(180.0, settle_scroll_paper.get_combined_minimum_size().y)
		if settle_scroll_clip != null:
			if _unroll_tween == null or not _unroll_tween.is_running():
				settle_scroll_clip.custom_minimum_size.x = target_w
			settle_scroll_clip.custom_minimum_size.y = h
			settle_scroll_paper.size = Vector2(target_w, h)
			settle_scroll_paper.position = Vector2(roundf((settle_scroll_clip.size.x - target_w) * 0.5), 0.0)
	_size_settlement_shade()


func _apply_settlement_veil(won: bool) -> void:
	if settle_scrim == null:
		return
	var gradient := Gradient.new()
	if won:
		# 胜利：清淡和纸柔雾（令中央手抄和纸战报笺干净聚焦，四周战场透气温润）
		gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
		gradient.colors = PackedColorArray([Color("efe6d236"), Color("2a22193c"), Color("20191252")])
	else:
		# 败北：素雅淡墨微霭（静谧可读，不压黑战场）
		gradient.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
		gradient.colors = PackedColorArray([Color("221c1756"), Color("1e181366"), Color("18130f78")])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 4
	shade.height = 128
	shade.fill_to = Vector2.DOWN
	settle_scrim.texture = shade


func _size_settlement_shade() -> void:
	if settle_scrim != null:
		settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _sync_deploy_bench(snapshot: Dictionary) -> void:
	if deploy_bench_row == null:
		return
	var bench: Array = snapshot.get("bench_members", [])
	var cost := int(snapshot.get("party_cost", 0))
	var budget := int(snapshot.get("party_budget", 0))
	if deploy_budget_label != null:
		deploy_budget_label.visible = budget > 0
		deploy_budget_label.text = "%d/%d" % [cost, budget]
		deploy_budget_label.tooltip_text = "队伍费用 %d / %d" % [cost, budget]
	var sig := JSON.stringify([bench, _motion_enabled])
	if sig == _bench_sig:
		return
	_bench_sig = sig
	for child in deploy_bench_row.get_children():
		child.queue_free()
	for entry in bench:
		if not entry is Dictionary:
			continue
		var card := DeployBenchCard.new(_library, entry, _motion_enabled)
		card.quick_deploy_requested.connect(func(hid: String):
			sound_requested.emit("wood", -15.0)
			deployment_bench_quick_requested.emit(hid))
		deploy_bench_row.add_child(card)
	var has_bench := not bench.is_empty()
	deploy_bench_row.visible = has_bench
	if deploy_bench_empty != null:
		deploy_bench_empty.visible = not has_bench


func _update_hud(snapshot: Dictionary) -> void:
	var deploying := String(snapshot.get("phase", "")) == "deploy"
	_is_deploying = deploying
	var waves := maxi(1, int(snapshot.get("waves", 1)))
	var wave := clampi(int(snapshot.get("wave", 0)) + 1, 1, waves)
	var title := str(snapshot.get("stage_name", ""))
	if title.is_empty():
		title = str(snapshot.get("settlement", {}).get("stage", "")).split("·")[-1].strip_edges()
	stage_label.text = title if not title.is_empty() else str(snapshot.get("map", {}).get("name", "远征"))
	if deploying:
		if _settling:
			_reset_ending()
		_saw_combat = false
		_disarm_retreat()
		_hide_wave_banner()
		_update_roster(snapshot)
		var pcount := int(snapshot.get("party_count", 0))
		var pcap := int(snapshot.get("party_cap", 0))
		if pcap <= 0:
			var red_n := 0
			for u in snapshot.get("units", []):
				if u is Dictionary and String(u.get("team", "")) == "red":
					red_n += 1
			pcount = red_n
		wave_label.visible = pcap > 0
		wave_label.text = "%d/%d" % [pcount, pcap] if pcap > 0 else ""
		battle_detail.visible = false
		tug_of_war_bar.visible = false
		wave_bar.visible = false
		var deploy_half := 112.0 if (team_label != null and team_label.visible) else 86.0
		hud.offset_left = -deploy_half
		hud.offset_right = deploy_half
		hud.offset_bottom = 42
		hud.show()
		battle_view.set_camera_enabled(true)
		_sync_ally_strip([], false)
		if controls_bar != null:
			controls_bar.visible = false
		abort_button.visible = false
		if pause_banner != null:
			pause_banner.visible = false
		if pause_scrim != null:
			pause_scrim.visible = false
		if wave_pause_banner != null:
			wave_pause_banner.visible = false
		if deploy_dock != null:
			deploy_dock.visible = true
			var fixed_cells: Array = snapshot.get("fixed_cells", [])
			if deploy_hint_label != null:
				deploy_hint_label.visible = not fixed_cells.is_empty()
				deploy_hint_label.text = "高台 · 远程"
			if deploy_start_button != null:
				deploy_start_button.disabled = pcount <= 0
				deploy_start_button.tooltip_text = "请先从备战席拖入角色" if pcount <= 0 else "开战（Enter）"
			_sync_deploy_bench(snapshot)
		_refresh_inspect_card()
		return
	if deploy_dock != null:
		deploy_dock.visible = false
	if deploy_feedback_pill != null:
		deploy_feedback_pill.visible = false
	hud.offset_left = -164
	hud.offset_right = 164
	hud.offset_bottom = 48
	battle_detail.visible = true
	tug_of_war_bar.visible = true

	var ally_alive := 0
	var enemy_alive := 0
	var ally_hp := 0.0
	var enemy_hp := 0.0
	var has_boss := false
	var boss_hp := 0.0
	var boss_max_hp := 0.0
	for unit in snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var hp := maxf(0.0, float(unit.get("hp", 0.0)))
		var team := String(unit.get("team", "red"))
		if team == "red":
			ally_hp += hp
			if hp > 0.0:
				ally_alive += 1
		else:
			enemy_hp += hp
			if hp > 0.0:
				enemy_alive += 1
			if bool(unit.get("boss", false)):
				has_boss = true
				boss_hp += hp
				boss_max_hp += maxf(1.0, float(unit.get("max_hp", 1.0)))

	var boss_name := str(snapshot.get("boss_title", ""))
	var is_duel := bool(snapshot.get("duel", false)) or has_boss
	if is_duel and not boss_name.is_empty() and waves == 1:
		# Show the boss name cleanly once in the header (wave_banner announces "首 领 决 斗" without repeating the name!).
		wave_label.visible = true
		wave_label.text = boss_name
	elif waves <= 1:
		wave_label.visible = false
		wave_label.text = ""
	else:
		wave_label.visible = true
		wave_label.text = "%d/%d" % [wave, waves]

	if tug_of_war_bar is TugOfWarBar:
		var bar := tug_of_war_bar as TugOfWarBar
		bar.set_momentum(ally_hp, enemy_hp, is_duel)
		bar.set_boss_health(has_boss and boss_max_hp > 0.0, boss_hp, boss_max_hp)

	var wave_elapsed := float(snapshot.get("wave_elapsed", 0.0))
	var wave_seconds := float(snapshot.get("wave_seconds", 0.0))
	var wave_left := maxf(0.0, wave_seconds - wave_elapsed)
	var timeout_warn := wave_seconds > 0.0 and wave_left <= 5.0 and not bool(snapshot.get("wave_pause", false)) and not bool(snapshot.get("finished", false))
	# 平时隐藏跳动秒表减轻视线负担，仅临近单波超时最后 5 秒浮现倒计时预警
	battle_detail.visible = timeout_warn
	battle_detail.text = "%ds" % ceili(wave_left) if timeout_warn else ""
	battle_detail.add_theme_color_override("font_color", Color("f79f7c"))
	if _wave_fill != null:
		_wave_fill.bg_color = Color("d8684e") if timeout_warn else Color("e0c28a", 0.90)
	battle_detail.tooltip_text = "我方存活 %d 人\n敌方存活 %d 人" % [ally_alive, enemy_alive]
	battle_detail.mouse_filter = Control.MOUSE_FILTER_PASS

	var progress := float(snapshot.get("progress", 0.0))
	if bool(snapshot.get("finished", false)):
		progress = 1.0
	# Hide the thin wave progress bar on single-wave duels so only the boss bar sits cleanly at top!
	wave_bar.visible = waves > 1
	wave_bar.value = clampf(progress, 0.0, 1.0) * 100.0

	var settlement: Dictionary = snapshot.get("settlement", {})
	var live := settlement.is_empty()
	_update_roster(snapshot)
	battle_view.set_camera_enabled(live)
	_sync_ally_strip(snapshot.get("units", []), live)
	_sync_camera_reset_visibility()
	if speed_button != null and pause_button != null:
		_current_speed = float(snapshot.get("playback_speed", _current_speed))
		_is_paused = bool(snapshot.get("paused", false))
		speed_button.text = "2×" if _current_speed >= 1.5 else "1×"
		speed_button.add_theme_color_override("font_color", UI.SEAL if _current_speed >= 1.5 else UI.INK)
		pause_button.text = "继续" if _is_paused else "暂停"
		pause_button.add_theme_color_override("font_color", UI.SEAL if _is_paused else UI.INK)
		if pause_banner != null:
			pause_banner.visible = live and _is_paused
		if pause_scrim != null:
			pause_scrim.visible = live and _is_paused
		_sync_controls_alpha()
	# 暂停态由底中「继续 · 调阵」统一接管，收隐右上控条消除重复的第二个「继续」按钮
	if controls_bar != null:
		controls_bar.visible = live and not _is_paused
	abort_button.visible = live and not _is_paused

	if wave_pause_banner != null:
		var pausing_wave := live and bool(snapshot.get("wave_pause", false))
		wave_pause_banner.visible = pausing_wave
		if pausing_wave:
			wave_pause_label.text = "休整回满 · 迎战下波 (%.1fs)" % maxf(0.0, float(snapshot.get("wave_pause_remaining", 0.0)))

	var banner_key := "%s:%d" % [str(snapshot.get("stage_id", title)), wave]
	if live and not bool(snapshot.get("finished", false)) and not bool(snapshot.get("wave_pause", false)) and banner_key != _last_banner_key:
		_last_banner_key = banner_key
		if is_duel and not boss_name.is_empty():
			_show_wave_banner("首 领 决 斗")
		else:
			var cn: String = WAVE_CN[wave - 1] if wave - 1 < WAVE_CN.size() else str(wave)
			_show_wave_banner("第 %s 波" % cn)

	if live:
		if _settling:
			_reset_ending()
			_saw_combat = false
		hud.show()
		if not snapshot.get("finished", false) and not snapshot.get("units", []).is_empty():
			_saw_combat = is_visible_in_tree() and get_window().visible
		_refresh_inspect_card()
		return

	_hide_inspect_card(true)
	_show_settlement(settlement)
	if _settling:
		return
	_settling = true
	if not _saw_combat or not _motion_enabled or not is_visible_in_tree() or not get_window().visible:
		_finish_ending()
		return

	var fall_time: float = battle_view.mark_final_falls()
	var mourn: bool = not settlement.get("won", false) or settlement.get("mutual", false)
	var pause := maxf(0.22, minf(0.36, fall_time + 0.06))
	if mourn:
		pause = maxf(0.45, fall_time + 0.20)
	if settlement.get("defeat_reason") == "timeout" and fall_time <= 0.0:
		pause = 0.18
	_set_actions_enabled(false)
	settle_panel.modulate.a = 0.0
	settle_scrim.modulate.a = 0.0
	settle_actions.modulate.a = 0.0
	_ending_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ending_tween.tween_interval(pause)
	_ending_tween.tween_callback(_reveal_report)
	var reveal := 0.22 if mourn else 0.16
	_ending_tween.tween_property(settle_scrim, "modulate:a", 1.0, reveal)
	_ending_tween.parallel().tween_property(settle_panel, "modulate:a", 1.0, reveal)
	# 操作按钮随和纸战报笺同步轻快浮现，杜绝卷面已现而右下底栏空缺的错觉
	_ending_tween.parallel().tween_property(settle_actions, "modulate:a", 1.0, reveal).set_delay(0.06)
	_ending_tween.tween_callback(_finish_ending)


func _set_actions_enabled(enabled: bool) -> void:
	for button: Button in settle_actions.get_children():
		button.disabled = not enabled


func _trigger_scroll_shake() -> void:
	if settle_panel == null or not _motion_enabled:
		return
	if _shake_tween != null:
		_shake_tween.kill()
	var base_y := settle_panel.position.y
	_shake_tween = create_tween()
	_shake_tween.tween_property(settle_panel, "position:y", base_y + 4.0, 0.035)
	_shake_tween.tween_property(settle_panel, "position:y", base_y - 2.0, 0.045)
	_shake_tween.tween_property(settle_panel, "position:y", base_y, 0.05)


func _reveal_report() -> void:
	hud.hide()
	if controls_bar != null:
		controls_bar.hide()
	if ally_strip != null:
		ally_strip.hide()
	if pause_scrim != null:
		pause_scrim.hide()
	if wave_pause_banner != null:
		wave_pause_banner.hide()
	if pause_banner != null:
		pause_banner.hide()
	_disarm_retreat()
	_hide_wave_banner()
	settle_panel.show()
	settle_scrim.show()
	if battle_view != null and battle_view.has_method("set_actors_visibility_for_settlement"):
		battle_view.set_actors_visibility_for_settlement(true, true)
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
	_arrange_settlement()
	if settle_sparks is TriumphBackdrop:
		(settle_sparks as TriumphBackdrop).set_active(_last_won and _motion_enabled)

	if _motion_enabled:
		# Beat 2: 手抄和纸战报笺如障子轻缓浮现 + 明朝题名淡入 + 御朱印落纸盖印
		if _unroll_tween != null:
			_unroll_tween.kill()
		settle_scroll_clip.custom_minimum_size.x = target_w
		settle_scroll_paper.modulate.a = 0.0
		_unroll_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_unroll_tween.tween_property(settle_scroll_paper, "modulate:a", 1.0, 0.22)

		if settle_seal is TriumphBanner:
			var banner := settle_seal as TriumphBanner
			banner.prepare_entrance()
			if _stamp_tween != null:
				_stamp_tween.kill()
			_stamp_tween = create_tween()
			_stamp_tween.tween_method(func(v: float):
				banner.title_drop = v
				banner.queue_redraw(), 0.0, 1.0, 0.18).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_stamp_tween.tween_method(func(v: float):
				banner.chop_stamp = v
				banner.queue_redraw(), 0.0, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_stamp_tween.tween_callback(func():
				sound_requested.emit("victory_stamp" if _last_won else "defeat_drum", -14.0 if _last_won else -16.0)
				_trigger_scroll_shake())
			if settle_loot_tray != null and settle_loot_tray.visible:
				settle_loot_tray.modulate.a = 0.0
				_stamp_tween.tween_interval(0.08)
				_stamp_tween.tween_property(settle_loot_tray, "modulate:a", 1.0, 0.16)

		# Beat 3: 小队各席依序轻步登台 + 挥刃致意 + 输出滚数
		for i in settle_stats_row.get_child_count():
			var child := settle_stats_row.get_child(i)
			if child is SquadPlinth:
				(child as SquadPlinth).play_triumph_beat(0.14 + float(i) * 0.07, _last_won)
	else:
		settle_scroll_clip.custom_minimum_size.x = target_w
		if settle_seal is TriumphBanner:
			(settle_seal as TriumphBanner).snap_final()
		if settle_loot_tray != null:
			settle_loot_tray.modulate.a = 1.0
		for child in settle_stats_row.get_children():
			if child is SquadPlinth:
				(child as SquadPlinth).finish_immediately()


func _finish_ending() -> void:
	if _ending_tween != null:
		_ending_tween.kill()
		_ending_tween = null
	if _unroll_tween != null:
		_unroll_tween.kill()
		_unroll_tween = null
	if _stamp_tween != null:
		_stamp_tween.kill()
		_stamp_tween = null
	if _shake_tween != null:
		_shake_tween.kill()
		_shake_tween = null
	hud.hide()
	if controls_bar != null:
		controls_bar.hide()
	if ally_strip != null:
		ally_strip.hide()
	if pause_scrim != null:
		pause_scrim.hide()
	if wave_pause_banner != null:
		wave_pause_banner.hide()
	if pause_banner != null:
		pause_banner.hide()
	_disarm_retreat()
	_hide_wave_banner()
	settle_panel.show()
	settle_scrim.show()
	if battle_view != null and battle_view.has_method("set_actors_visibility_for_settlement"):
		battle_view.set_actors_visibility_for_settlement(true, false)
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
		settle_scroll_paper.modulate.a = 1.0
	if settle_scroll_clip != null:
		settle_scroll_clip.custom_minimum_size.x = target_w
	_arrange_settlement()
	settle_panel.modulate.a = 1.0
	settle_scrim.modulate.a = 1.0
	settle_actions.modulate.a = 1.0
	if settle_seal is TriumphBanner:
		(settle_seal as TriumphBanner).snap_final()
	if settle_loot_tray != null:
		settle_loot_tray.modulate.a = 1.0
	for child in settle_stats_row.get_children():
		if child is SquadPlinth:
			(child as SquadPlinth).finish_immediately()
	if settle_sparks is TriumphBackdrop:
		(settle_sparks as TriumphBackdrop).set_active(_last_won and _motion_enabled)
	_set_actions_enabled(true)
	_focus_settlement.call_deferred()


func _reset_ending() -> void:
	if _ending_tween != null:
		_ending_tween.kill()
		_ending_tween = null
	if _stamp_tween != null:
		_stamp_tween.kill()
		_stamp_tween = null
	if _unroll_tween != null:
		_unroll_tween.kill()
		_unroll_tween = null
	if _shake_tween != null:
		_shake_tween.kill()
		_shake_tween = null
	_settling = false
	settle_panel.hide()
	settle_scrim.hide()
	if battle_view != null and battle_view.has_method("set_actors_visibility_for_settlement"):
		battle_view.set_actors_visibility_for_settlement(false, false)
	if settle_sparks is TriumphBackdrop:
		(settle_sparks as TriumphBackdrop).set_active(false)


func _check_ending_visibility() -> void:
	if not is_visible_in_tree() or not get_window().visible:
		_saw_combat = false
		if _ending_tween != null:
			_finish_ending()


## 战场顶部精简队伍标识：单队作战时隐藏冗余队名，仅双队并行或二队出战时标示。
func _update_roster(snapshot: Dictionary) -> void:
	if roster_label != null:
		roster_label.visible = false
		roster_label.text = ""
	if team_label != null:
		var team := str(snapshot.get("team_label", ""))
		var show_team := bool(snapshot.get("dual_active", false)) and not team.is_empty()
		team_label.text = team if show_team else ""
		team_label.visible = show_team


## 玩家主动点开这一队的标签时，战报是"刚被打开"的：焦点应该落在它的主操作上。
## `_focus_settlement` 里那道 `is_ancestor_of` 守卫是给"战报自己冒出来"的场景用的
## （结算完成时玩家可能正在搜人名，不许被拽走），主动切换标签则要相反。
func focus_settlement() -> void:
	if not settle_panel.is_visible_in_tree() or not get_window().visible:
		return
	settle_map_button.grab_focus()


func _focus_settlement() -> void:
	if settle_map_button.disabled or not settle_panel.is_visible_in_tree() or not get_window().visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus == null or is_ancestor_of(focus):
		settle_map_button.grab_focus()


func _show_settlement(data: Dictionary) -> void:
	var won := bool(data.get("won", false))
	_last_won = won
	_apply_settlement_veil(won)
	if _settle_dais_stage != null:
		_settle_dais_stage.queue_redraw()
	var mutual := won and bool(data.get("mutual", false))
	var first := bool(data.get("first_clear", false))
	var defeat_reason := str(data.get("defeat_reason", ""))
	var team := str(data.get("team_label", ""))
	var show_team := (int(data.get("team", 0)) > 0 or (team_label != null and team_label.visible)) and not team.is_empty()
	settle_title.text = "惨胜" if mutual else ("胜利" if won else "失利")
	if settle_seal is TriumphBanner:
		var seal_glyph := "惨" if mutual else ("胜" if won else "败")
		var banner_headline := "惨 胜" if mutual else (("首 捷" if first else "凯 旋") if won else "败 北")
		var banner_mood := "mutual" if mutual else ("victory" if won else "defeat")
		(settle_seal as TriumphBanner).configure(seal_glyph, banner_headline, banner_mood, _motion_enabled)
	if settle_scroll_paper != null:
		settle_scroll_paper.queue_redraw()

	settle_stage.text = ("%s · %s" % [team, stage_label.text]) if show_team else stage_label.text
	# 胜利已通关不啰嗦重复显示 3/3；仅失利未打满波次时提示进度
	settle_wave.visible = (not won) and int(data.get("waves", 0)) > 1
	settle_wave.text = "%d/%d波" % [int(data.get("wave", 0)), int(data.get("waves", 0))]
	settle_time.text = "%ds" % int(data.get("seconds", 0))
	settle_no_loot.visible = false
	settle_loot.visible = won
	if settle_loot_tray != null:
		settle_loot_tray.visible = won
	var notice := str(data.get("unlock_notice", ""))
	settle_unlock.text = ("· " + notice) if not notice.is_empty() else ""
	settle_unlock.visible = won and not notice.is_empty()
	var ustats: Array = data.get("unit_stats", [])
	if won:
		var loot := "金币 +%d    木材 +%d" % [int(data.get("gold", 0)), int(data.get("wood", 0))]
		if int(data.get("metals", 0)) > 0:
			loot += "    秘银 +%d" % int(data.get("metals", 0))
		settle_loot.set_value(loot)
		var b_tags: Array[String] = []
		if bool(data.get("fortune_used", false)):
			b_tags.append("招财+35%")
		var b_mat := String(data.get("bonus_mat", ""))
		if not b_mat.is_empty():
			var DataRef = preload("res://scripts/models/game_data.gd")
			b_tags.append("寻珍+%s" % DataRef.material_name(b_mat))
		var oil_u: Dictionary = data.get("oil_used", {}) if data.get("oil_used") is Dictionary else {}
		if bool(oil_u.get("drum_protected", false)):
			b_tags.append("鼓令护油")
		if settle_bonus_lbl != null:
			settle_bonus_lbl.visible = not b_tags.is_empty()
			settle_bonus_lbl.text = " · ".join(b_tags)
		var cid := String(data.get("curio_id", ""))
		var cname := String(data.get("curio_name", ""))
		var cnew := bool(data.get("curio_is_new", false))
		_settle_curio_id = cid
		if settle_curio_btn != null:
			var has_curio := not cid.is_empty()
			settle_curio_btn.visible = has_curio
			if has_curio:
				settle_curio_btn.icon = UI.Icons.item(cid)
				settle_curio_btn.text = "%s%s" % [cname if not cname.is_empty() else cid, " · 新收录" if cnew else ""]
				settle_curio_btn.tooltip_text = "珍玩「%s」· 点击前往行囊" % (cname if not cname.is_empty() else cid)
		if first:
			settle_note.text = "首通 · 秘银满" if int(data.get("metals_overflow", 0)) > 0 else "首通"
		else:
			var pct := int(round(float(data.get("rate", 1.0)) * 100.0))
			settle_note.text = "再战收益 %d%%" % pct
	else:
		_settle_curio_id = ""
		if settle_bonus_lbl != null:
			settle_bonus_lbl.visible = false
		if settle_curio_btn != null:
			settle_curio_btn.visible = false
		settle_note.text = _diagnose_defeat(defeat_reason, ustats)
	# 首捷横批已明示首通且未溢出秘银时，不再在卷首重复露出「首通」二字（仍保留 text 供测试与悬停读取）
	var hide_dup_first := won and first and int(data.get("metals_overflow", 0)) <= 0
	settle_note.visible = (not settle_note.text.is_empty()) and (not hide_dup_first)
	if won and not first:
		var pct := int(round(float(data.get("rate", 1.0)) * 100.0))
		settle_note.tooltip_text = "已首通 · 重复挑战金木 %d%%，无秘银" % pct
	elif int(data.get("metals_overflow", 0)) > 0:
		settle_note.tooltip_text = "秘银库存已满，本次 %d 枚额外秘银未能入账。" % int(data.metals_overflow)
	else:
		settle_note.tooltip_text = settle_note.text
	_populate_settlement_stats(ustats, won)
	var delay := int(round(float(data.get("delay", 0.0))))
	var auto := bool(data.get("auto", false))
	var left := int(data.get("countdown", delay))
	# 自动倒计时直接并入主按钮，彻底取消左下角孤立小字
	settle_hint.text = ""
	settle_hint.visible = false
	# 底栏严格收敛至最多 3 枚极简短词按钮：
	# 失利：舆图 | 调阵 | 整备；胜利首通有下关：舆图 | 调阵 | 下一关；其余胜利：舆图 | 调阵 | 再战
	var has_next := bool(data.get("has_next", false))
	var primary := settle_team_button
	var primary_tone := "cedar"
	settle_map_button.visible = true
	if settle_redeploy_button != null:
		settle_redeploy_button.visible = true
	if won:
		settle_team_button.visible = false
		if first and has_next:
			settle_next_button.visible = true
			settle_retry_button.visible = false
			primary = settle_next_button
			primary_tone = "vermilion"
		else:
			settle_next_button.visible = false
			settle_retry_button.visible = true
			primary = settle_retry_button
			primary_tone = "bronze"
	else:
		settle_team_button.visible = true
		settle_next_button.visible = false
		settle_retry_button.visible = false
		primary = settle_team_button
		primary_tone = "cedar"
	_primary_settle_button = primary
	if primary.get_index() != settle_actions.get_child_count() - 1:
		settle_actions.move_child(primary, -1)
	for button: Button in [settle_retry_button, settle_redeploy_button, settle_next_button, settle_team_button, settle_map_button]:
		if button != null:
			_style_settlement_action(button, button == primary, primary_tone if button == primary else "")
	var codex_new: Array = data.get("codex_new", [])
	_settle_codex_id = ""
	if not codex_new.is_empty():
		var names: Array[String] = []
		for entry in codex_new:
			if not entry is Dictionary:
				continue
			if _settle_codex_id.is_empty():
				_settle_codex_id = String(entry.get("id", ""))
			var label := String(entry.get("name", ""))
			if not label.is_empty() and not names.has(label):
				names.append(label)
		var shown := names[0] if names.size() == 1 else ("%s等%d种" % [names[0], names.size()]) if not names.is_empty() else ""
		settle_codex_button.text = ""
		settle_codex_button.tooltip_text = "新图鉴 · %s（点击查看）" % shown
		settle_codex_button.visible = not _settle_codex_id.is_empty()
	else:
		settle_codex_button.hide()
	var next_label := String(data.get("next_label", ""))
	settle_next_button.tooltip_text = ("进入%s（Enter）" % next_label) if not next_label.is_empty() else "下一关（Enter）"
	settle_retry_button.tooltip_text = "再战本关（R）"
	settle_map_button.tooltip_text = "返回舆图（M）"
	settle_next_button.text = ("下一关 %ds" % left) if (auto and bool(data.get("auto_next", false))) else "下一关"
	settle_retry_button.text = ("再战 %ds" % left) if (auto and won and not bool(data.get("auto_next", false))) else "再战"


func _paper_label(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", color)
	return label


func _diagnose_defeat(defeat_reason: String, unit_stats: Array) -> String:
	if defeat_reason == "timeout":
		return "超时未破 · 可补输出"
	var earliest_wave := 999
	var earliest_name := ""
	for entry in unit_stats:
		if not entry is Dictionary:
			continue
		var fw := int(entry.get("fallen_wave", -1))
		if fw > 0 and fw < earliest_wave:
			earliest_wave = fw
			earliest_name = str(entry.get("name", ""))
	if not earliest_name.is_empty():
		return "第 %d 波失守 · %s先倒" % [earliest_wave, earliest_name]
	return "防线失守 · 可调前排"


func _populate_settlement_stats(unit_stats: Array, won: bool) -> void:
	if settle_stats_row == null:
		return
	for child in settle_stats_row.get_children():
		child.free()
	settle_stats_row.visible = not unit_stats.is_empty()
	if unit_stats.is_empty():
		return
	var peak_dmg := 0.0
	var mvp_idx := -1
	var peak_taken := 0.0
	var tank_idx := -1
	for i in unit_stats.size():
		if unit_stats[i] is Dictionary:
			var d := float(unit_stats[i].get("damage_dealt", 0.0))
			if d > peak_dmg:
				peak_dmg = d
				mvp_idx = i
			var tk := float(unit_stats[i].get("damage_taken", 0.0))
			if tk > peak_taken:
				peak_taken = tk
				tank_idx = i
	var visuals: Array = []
	for entry in unit_stats:
		if entry is Dictionary:
			visuals.append(str(entry.get("visual", "")))
	# 结算台座全队共用同一像素密度原画倍率（基准高度 96px 对应法师等高立绘，保证颗粒粗细与高矮差完全保真且在开阔实景中足够挺拔清晰）
	var shared_scale := PixelActor.shared_pixel_scale(_library, visuals, Vector2(98.0, 84.0), 96.0, 1.25, 0.45, 0.05)
	for i in unit_stats.size():
		if not unit_stats[i] is Dictionary:
			continue
		var is_mvp := won and i == mvp_idx and peak_dmg > 0.0
		var is_tank := (not won) and i == tank_idx and peak_taken > 0.0
		var plinth := SquadPlinth.new(_library, unit_stats[i], is_mvp, _motion_enabled, is_tank, shared_scale)
		settle_stats_row.add_child(plinth)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 32
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	return button


func _style_settlement_action(button: Button, primary: bool, tone: String = "vermilion") -> void:
	var key := "%s:%s" % [str(primary), tone]
	if button.has_meta("primary_action_key") and str(button.get_meta("primary_action_key")) == key:
		return
	button.set_meta("primary_action_key", key)
	if primary:
		button.custom_minimum_size = Vector2(114, 38)
		UI.style_war_order_button(button, tone if not tone.is_empty() else "vermilion", 20.0, 7.0)
		button.add_theme_font_size_override("font_size", 14)
	else:
		button.custom_minimum_size = Vector2(0, 34)
		UI.style_cedar_slip_button(button, 14.0, 6.0)
		button.add_theme_font_size_override("font_size", 13)
