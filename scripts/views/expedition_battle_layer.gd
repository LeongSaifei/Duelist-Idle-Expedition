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

const UI = preload("res://scripts/views/ui_theme.gd")
const Battle = preload("res://scripts/views/expedition_battle.gd")
const Library = preload("res://scripts/views/character_library.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const WALNUT_TEX = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

const HUD_IVORY := Color("fff2d6")
const HUD_INK := Color("241c15")
const TRACK_INK := Color("564a3d")
const WAVE_CN := ["壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖", "拾"]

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
var pause_scrim: ColorRect
var wave_banner: Control
var _wave_banner_tween: Tween
var wave_pause_banner: PanelContainer
var wave_pause_label: Label
var pause_banner: PanelContainer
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
var settle_stats_row: HBoxContainer
var settle_note: Label
var settle_hint: Label
var settle_actions: HBoxContainer
var settle_map_button: Button
var settle_team_button: Button
var settle_retry_button: Button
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
		draw_rect(Rect2(0.0, y + 1.0, w, h + 1.0), Color("1e1711", 0.54))
		draw_rect(Rect2(0.0, y, w, h), Color("2b231c", 0.76))
		var split := roundf(w * ally_share)
		if split > 0.0:
			draw_rect(Rect2(0.0, y, split, h), Color("bf4834"))
			draw_rect(Rect2(0.0, y, split, 2.0), Color("e0715b"))
		if split < w:
			var enemy_base := Color("8b6b38") if is_duel else Color("456c86")
			var enemy_top := Color("d9b263") if is_duel else Color("6c96b2")
			draw_rect(Rect2(split, y, w - split, h), enemy_base)
			draw_rect(Rect2(split, y, w - split, 2.0), enemy_top)
		# 左右雕铜端扣
		draw_rect(Rect2(-1.0, y - 1.0, 3.0, h + 2.0), Color("684e2e"))
		draw_rect(Rect2(0.0, y, 2.0, h), Color("ebd095"))
		draw_rect(Rect2(w - 2.0, y - 1.0, 3.0, h + 2.0), Color("684e2e"))
		draw_rect(Rect2(w - 2.0, y, 2.0, h), Color("ebd095"))
		if ally_share > 0.01 and ally_share < 0.99:
			var glow := 2.0 + roundf(spark_heat * 2.0)
			draw_rect(Rect2(split - glow * 0.5, y - 1.0, glow, h + 2.0), Color("ffd97d", 0.78 + spark_heat * 0.22))
			draw_rect(Rect2(split - 1.0, y, 2.0, h), Color("fff9e3"))


class AllyToken extends Button:
	## 左下极简我方微缩命牌：图鉴同源 30x30 像素栖境像 + 4px 玉绿/残血朱红细血条 + 悬停聚焦战场 + 点击跟镜。
	signal hovered_changed(unit_id: String, entered: bool)
	signal focus_requested(unit_id: String)
	var unit_id := ""
	var visual_id := ""
	var ratio := 1.0
	var echo := 1.0
	var _hold := 0.0
	var _hit_flash := 0.0
	var alive := true
	var _habitat := TextureRect.new()
	var _actor := PixelActor.new()
	var _overlay := Control.new()

	func _init(library: Library, uid: String, vis: String) -> void:
		unit_id = uid
		visual_id = vis
		custom_minimum_size = Vector2(34, 40)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		var norm := StyleBoxFlat.new()
		norm.bg_color = Color("3a3026", 0.78)
		norm.set_border_width_all(0)
		norm.set_corner_radius_all(3)
		norm.shadow_size = 3
		norm.shadow_offset = Vector2(0, 2)
		norm.shadow_color = Color(0.05, 0.04, 0.03, 0.32)
		var hov := norm.duplicate() as StyleBoxFlat
		hov.bg_color = Color("524436", 0.94)
		for st in ["normal", "disabled"]:
			add_theme_stylebox_override(st, norm)
		for st in ["hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, hov)

		var group := vis.get_slice("/", 1)
		_habitat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_habitat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_habitat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_habitat.stretch_mode = TextureRect.STRETCH_SCALE
		_habitat.position = Vector2(3, 3)
		_habitat.size = Vector2(28, 27)
		_habitat.texture = Habitat.card_texture(group, not vis.begins_with("Monsters/"), false, false)
		add_child(_habitat)

		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(3, 3)
		_actor.size = Vector2(28, 27)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.25
		_actor.ground_ratio = 0.84
		_actor.set_visual(library, vis)
		_actor.set_motion_enabled(false)
		add_child(_actor)

		_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_overlay.draw.connect(_draw_overlay)
		add_child(_overlay)

		mouse_entered.connect(func():
			modulate.a = 1.0 if alive else 0.78
			hovered_changed.emit(unit_id, true)
			_overlay.queue_redraw())
		mouse_exited.connect(func():
			modulate.a = 0.88 if alive else 0.64
			hovered_changed.emit(unit_id, false)
			_overlay.queue_redraw())
		pressed.connect(func(): focus_requested.emit(unit_id))
		modulate.a = 0.88
		set_process(false)

	func update_unit(hp: float, max_hp: float, display_name: String, motion: bool) -> void:
		var next_ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var next_alive := hp > 0.0
		if next_ratio < ratio - 0.001:
			_hold = 0.18
			if motion:
				_hit_flash = 0.20
			set_process(true)
		elif next_ratio > ratio:
			echo = next_ratio
			_hold = 0.0
		ratio = next_ratio
		alive = next_alive
		tooltip_text = ("%s · 生命 %d / %d（点击跟镜）" % [display_name, maxi(0, roundi(hp)), maxi(1, roundi(max_hp))]) if alive else ("%s · 已阵亡" % display_name)
		var dim := Color.WHITE if alive else Color(0.56, 0.52, 0.48, 0.64)
		_habitat.modulate = dim
		_actor.modulate = dim
		modulate.a = (1.0 if is_hovered() else 0.88) if alive else 0.64
		_overlay.queue_redraw()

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
		var bar := Rect2(3.0, 33.0, 28.0, 4.0)
		_overlay.draw_rect(bar, Color("2a221b", 0.88))
		if alive:
			var echo_w := roundf(bar.size.x * echo)
			var fill_w := clampf(roundf(bar.size.x * ratio), 1.0, bar.size.x)
			if echo_w > fill_w:
				_overlay.draw_rect(Rect2(bar.position.x + fill_w, bar.position.y, echo_w - fill_w, bar.size.y), Color("ecdab2", 0.90))
			var fill_col := Color("c75442") if ratio <= 0.25 else (Color("d6a04a") if ratio <= 0.50 else Color("6eb082"))
			_overlay.draw_rect(Rect2(bar.position.x, bar.position.y, fill_w, bar.size.y), fill_col)
			_overlay.draw_rect(Rect2(bar.position.x, bar.position.y, fill_w, 1.0), fill_col.lightened(0.24))
		else:
			_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x, 1.0)), Color("6a5e52", 0.65))
			_overlay.draw_rect(Rect2(25.0, 5.0, 4.0, 2.0), Color("8d3629", 0.78))
		if _hit_flash > 0.0:
			var a := clampf(_hit_flash / 0.20, 0.0, 1.0)
			_overlay.draw_rect(Rect2(1.0, 1.0, size.x - 2.0, 2.0), Color("fff1d0", a * 0.92))
			_overlay.draw_rect(Rect2(1.0, size.y - 3.0, size.x - 2.0, 2.0), Color("e06a52", a * 0.85))
		elif is_hovered():
			_overlay.draw_rect(Rect2(4.0, 0.0, size.x - 8.0, 2.0), Color("e5be69", 0.92))


class WaveBanner extends Control:
	## 无缝有机干刷水墨波次横幅（多边形自然收锋 + 细金丝 + 微型朱砂引首印，彻底消除竖条切痕）
	var text := ""

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		if text.is_empty() or size.x < 80.0:
			return
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.5
		var font := UI.Typography.DISPLAY
		var fsize := 18
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var half_core := clampf(tw * 0.5 + 34.0, 88.0, w * 0.36)
		var half_tip := minf(w * 0.48, half_core + 68.0)

		# 三层无缝横扫笔墨多边形（完全平滑无垂直切缝）
		var outer := PackedVector2Array([
			Vector2(cx - half_tip, cy + 1.0),
			Vector2(cx - half_core, cy - 14.0),
			Vector2(cx + half_core, cy - 13.0),
			Vector2(cx + half_tip, cy - 1.0),
			Vector2(cx + half_core, cy + 14.0),
			Vector2(cx - half_core, cy + 13.0),
		])
		draw_colored_polygon(outer, Color("1f1610", 0.44))
		var core := PackedVector2Array([
			Vector2(cx - half_tip * 0.86, cy),
			Vector2(cx - half_core * 0.92, cy - 12.0),
			Vector2(cx + half_core * 0.92, cy - 12.0),
			Vector2(cx + half_tip * 0.86, cy),
			Vector2(cx + half_core * 0.92, cy + 12.0),
			Vector2(cx - half_core * 0.92, cy + 12.0),
		])
		draw_colored_polygon(core, Color("201711", 0.78))
		# 水平飞白金丝细锋
		draw_line(Vector2(cx - half_core * 0.95, cy - 11.0), Vector2(cx + half_core * 0.95, cy - 11.0), Color("e2be79", 0.56), 1.0)
		draw_line(Vector2(cx - half_core * 0.85, cy + 11.0), Vector2(cx + half_core * 0.85, cy + 11.0), Color("e2be79", 0.44), 1.0)

		# 两侧朱砂引首菱印
		var mark_off := tw * 0.5 + 16.0
		for s in [-1.0, 1.0]:
			var mx := roundf(cx + s * mark_off)
			var my := roundf(cy)
			draw_rect(Rect2(mx - 2.0, my - 2.0, 4.0, 4.0), Color("bf4432", 0.94))
			draw_rect(Rect2(mx - 1.0, my - 1.0, 2.0, 2.0), Color("f6da9c", 0.88))

		var at := Vector2(roundf(cx - tw * 0.5), roundf(cy + 6.5))
		draw_string(font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("120c08", 0.92))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("fff3d4"))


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


class CinnabarSeal extends Control:
	## 唯一核心实体朱泥/墨泥大印（「胜」/「惨」/「败」，带盖印动态飞墨微粒迸溅）
	var glyph := "胜"
	var seal_color := Color("a83a2b")
	var ink_splatter := false
	var _burst_age := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(62, 62)
		pivot_offset = Vector2(31, 31)

	func configure(new_glyph: String, new_color: Color, splatter: bool = true) -> void:
		glyph = new_glyph
		seal_color = new_color
		ink_splatter = splatter
		queue_redraw()

	func trigger_burst() -> void:
		_burst_age = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_burst_age += delta
		if _burst_age >= 0.48:
			set_process(false)
		queue_redraw()

	func _draw() -> void:
		var s := size
		var paper := Color("f4ecd9")
		var cx := roundf(s.x * 0.5)
		var cy := roundf(s.y * 0.5)
		# Crisp 2px-grid chamfered pixel cinnabar chop (古雅八角像素朱印 — 无生硬双细线电脑方框)
		var r := 24.0
		draw_rect(Rect2(cx - r + 4.0, cy - r, (r - 4.0) * 2.0, r * 2.0), seal_color)
		draw_rect(Rect2(cx - r, cy - r + 4.0, r * 2.0, (r - 4.0) * 2.0), seal_color)
		draw_rect(Rect2(cx - r + 2.0, cy - r + 2.0, (r - 2.0) * 2.0, (r - 2.0) * 2.0), seal_color)
		# Subtle inner darker lacquer rim along lower-right + hand-worn paper grain pixels.
		var deep := seal_color.darkened(0.22)
		draw_rect(Rect2(cx - r + 4.0, cy + r - 2.0, (r - 4.0) * 2.0, 2.0), deep)
		draw_rect(Rect2(cx + r - 2.0, cy - r + 4.0, 2.0, (r - 4.0) * 2.0), deep)
		draw_rect(Rect2(cx - r + 2.0, cy - 10.0, 2.0, 2.0), paper)
		draw_rect(Rect2(cx + r - 4.0, cy + 8.0, 2.0, 2.0), paper)
		draw_rect(Rect2(cx - 8.0, cy + r - 4.0, 2.0, 2.0), paper)
		draw_rect(Rect2(cx + 10.0, cy - r + 2.0, 2.0, 2.0), paper)
		# 静态印泥余点
		if ink_splatter:
			for pt in [Vector2(3, 9), Vector2(s.x - 5, 13), Vector2(8, s.y - 5), Vector2(s.x - 7, s.y - 6)]:
				draw_rect(Rect2(pt, Vector2(2, 2)), Color(seal_color.r, seal_color.g, seal_color.b, 0.50))
		# 动态砸印朱墨迸溅微粒
		if _burst_age < 0.45:
			var t := _burst_age / 0.45
			var fade := 1.0 - t
			var center := s * 0.5
			for i in 8:
				var a := float(i) * (TAU / 8.0) + 0.35
				var p := center + Vector2.from_angle(a) * (24.0 + t * 18.0)
				draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(seal_color.r, seal_color.g, seal_color.b, fade * 0.85))
		var font := UI.Typography.DISPLAY
		var fsize := 28
		var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		draw_string(font, Vector2(roundf((s.x - tw) * 0.5), roundf(s.y * 0.67)), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color("fcf4e4"))


class TriumphBackdrop extends Control:
	## 第一拍凯旋仪式背景：柔和金色凯旋天光柱 + 向上缓缓升腾的金箔微粒（仅胜利且开启动态时可见）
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

	func _process(delta: float) -> void:
		_clock += delta
		queue_redraw()

	func _draw() -> void:
		if not active or size.x < 100.0 or size.y < 100.0:
			return
		var cx := size.x * 0.5
		# 柔和双层金色凯旋光柱（克制透亮，绝不刺眼）
		var pulse := 0.88 + 0.12 * sin(_clock * 2.2)
		var beam := PackedVector2Array([
			Vector2(cx - 120.0, 0.0),
			Vector2(cx + 120.0, 0.0),
			Vector2(cx + 280.0, size.y * 0.72),
			Vector2(cx - 280.0, size.y * 0.72),
		])
		draw_colored_polygon(beam, Color("f6d98c", 0.065 * pulse))
		var inner_beam := PackedVector2Array([
			Vector2(cx - 52.0, 0.0),
			Vector2(cx + 52.0, 0.0),
			Vector2(cx + 140.0, size.y * 0.68),
			Vector2(cx - 140.0, size.y * 0.68),
		])
		draw_colored_polygon(inner_beam, Color("fff0be", 0.075 * pulse))
		# 向上轻浮的金箔与朱砂火星
		for i in 20:
			var fi := float(i)
			var speed := 22.0 + fmod(fi * 8.1, 18.0)
			var rise := fmod(fi * 43.0 + _clock * speed, size.y * 0.72)
			var y := size.y * 0.76 - rise
			var x := cx + (fmod(fi * 97.0, 560.0) - 280.0) + sin(_clock * 1.5 + fi) * 14.0
			var fade := sin(clampf(rise / (size.y * 0.72), 0.0, 1.0) * PI)
			var col := Color("f6d481", 0.74 * fade) if i % 3 != 0 else Color("df6b4e", 0.62 * fade)
			var sz := Vector2(3, 2) if i % 2 == 0 else Vector2(2, 3)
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

	func _init(library: Library, entry: Dictionary, mvp: bool, motion_enabled: bool, tank: bool = false) -> void:
		hero_name = str(entry.get("name", ""))
		dmg = roundi(float(entry.get("damage_dealt", 0.0)))
		display_dmg = dmg
		taken = roundi(float(entry.get("damage_taken", 0.0)))
		fallen = int(entry.get("fallen_wave", -1))
		is_mvp = mvp
		is_tank = tank and not mvp
		custom_minimum_size = Vector2(118, 102)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tooltip_text = "%s · 输出 %d · 承伤 %d%s" % [hero_name, dmg, taken, (" · 第%d波阵亡" % fallen) if fallen > 0 else ""]

		var visual := str(entry.get("visual", ""))
		if not visual.is_empty():
			var probe := PixelActor.new()
			probe.mouse_filter = Control.MOUSE_FILTER_IGNORE
			probe.position = Vector2(21, 8)
			probe.size = Vector2(76, 54)
			probe.custom_minimum_size = Vector2(76, 54)
			probe.max_display_size = Vector2(54, 46)
			probe.focus_idle_camera = true
			probe.preserve_relative_size = false
			probe.scale_step = 0.25
			probe.ground_ratio = 0.92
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

	func play_triumph_beat(delay: float, celebrate: bool) -> void:
		if _roll_tween != null:
			_roll_tween.kill()
		display_dmg = 0
		queue_redraw()
		_roll_tween = create_tween()
		if delay > 0.0:
			_roll_tween.tween_interval(delay)
		if celebrate and fallen < 0 and actor != null and actor.actor.sprite_frames != null:
			_roll_tween.tween_callback(_trigger_salute)
		_roll_tween.tween_method(_set_display_dmg, 0, dmg, 0.36).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)

	func finish_immediately() -> void:
		if _roll_tween != null:
			_roll_tween.kill()
			_roll_tween = null
		display_dmg = dmg
		queue_redraw()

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
			actor.position = Vector2(roundf((size.x - actor.size.x) * 0.5), 8.0)
			actor.arrange()

	func _draw() -> void:
		var cx := roundf(size.x * 0.5)
		var base_y := 61.0
		# MVP 背后温暖淡金光环（克制柔和，凸显头筹荣誉感）
		if is_mvp:
			draw_circle(Vector2(cx, 38.0), 26.0, Color("e8bf68", 0.18))
			draw_circle(Vector2(cx, 38.0), 17.0, Color("f6df9e", 0.24))
			var tag := "殊勋"
			var tw := UI.Typography.HEADING.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var pw := roundf(tw + 12.0)
			var px := roundf(cx - pw * 0.5)
			draw_rect(Rect2(px, 0.0, pw, 13.0), Color("b03c2a"))
			draw_rect(Rect2(px + 1.0, 0.0, pw - 2.0, 1.0), Color("f5d282"))
			draw_rect(Rect2(px + 1.0, 12.0, pw - 2.0, 1.0), Color("7a261a"))
			draw_string(UI.Typography.HEADING, Vector2(px + 6.0, 10.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fff4d6"))
		elif is_tank:
			var tag := "主承"
			var tw := UI.Typography.HEADING.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
			var pw := roundf(tw + 12.0)
			var px := roundf(cx - pw * 0.5)
			draw_rect(Rect2(px, 0.0, pw, 13.0), Color("6d5a46"))
			draw_rect(Rect2(px + 1.0, 0.0, pw - 2.0, 1.0), Color("c4ab84"))
			draw_string(UI.Typography.HEADING, Vector2(px + 6.0, 10.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f6ebd4"))
		if actor == null:
			draw_rect(Rect2(cx - 14.0, 22.0, 28.0, 32.0), Color("d9c8a6") if fallen < 0 else Color("cfc4b2"))
			draw_rect(Rect2(cx - 12.0, 24.0, 24.0, 2.0), Color("b0422e") if is_mvp else Color("7b5e3f"))
			var initial := hero_name.left(1) if not hero_name.is_empty() else "勇"
			var iw := UI.Typography.HEADING.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(UI.Typography.HEADING, Vector2(roundf(cx - iw * 0.5), 44.0), initial, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.INK)
		# 桧木凯旋底座
		draw_rect(Rect2(cx - 32.0, base_y + 5.0, 64.0, 4.0), Color(0.18, 0.12, 0.07, 0.20))
		draw_rect(Rect2(cx - 28.0, base_y, 56.0, 6.0), Color("674c35") if fallen < 0 else Color("7a7064"))
		draw_rect(Rect2(cx - 26.0, base_y, 52.0, 2.0), Color("d6ad62") if is_mvp else (Color("a27f58") if fallen < 0 else Color("9e9487")))
		# 工整分层居中排版：上行纯粹姓名，下行克制战绩数值（不再把名字与数字混排参差）
		var name_w := UI.Typography.HEADING.get_string_size(hero_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(UI.Typography.HEADING, Vector2(roundf(cx - name_w * 0.5), base_y + 19.0), hero_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.INK if fallen < 0 else UI.MUTED)
		var sub_txt := ("第%d波阵亡" % fallen) if fallen > 0 else ("输出 %d" % display_dmg)
		var sub_col := UI.SEAL if fallen > 0 else UI.MUTED
		var sub_w := UI.Typography.CAPTION.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(UI.Typography.CAPTION, Vector2(roundf(cx - sub_w * 0.5), base_y + 33.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, sub_col)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view = Battle.new()
	battle_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_view.visible = false
	battle_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(battle_view)
	battle_view.sfx_requested.connect(func(kind: String, vol: float): sound_requested.emit(kind, vol))
	_build_hud()
	battle_view.wave_arrived.connect(_on_wave_arrived)
	battle_view.camera_changed.connect(func(_z): _sync_camera_reset_visibility())
	_build_settlement()
	visibility_changed.connect(_check_ending_visibility)
	get_window().visibility_changed.connect(_check_ending_visibility)
	set_process(true)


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
	if hud != null and hud.visible and not _settling:
		if event.keycode == KEY_SPACE:
			pause_toggled.emit()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_X:
			speed_requested.emit(1.0 if _current_speed >= 1.5 else 2.0)
			get_viewport().set_input_as_handled()


func set_snapshot(snapshot: Dictionary) -> void:
	visible = not snapshot.is_empty()
	if snapshot.is_empty():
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
	if not enabled:
		_reset_wave_highlight()
		_hide_wave_banner()
		if settle_sparks is TriumphBackdrop:
			(settle_sparks as TriumphBackdrop).set_active(false)


func clear() -> void:
	set_snapshot({})


func _whisper_pill() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.14, 0.11, 0.08, 0.48)
	box.set_border_width_all(0)
	box.set_corner_radius_all(3)
	box.content_margin_left = 7
	box.content_margin_right = 8
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box


func _style_hud_action(button: Button) -> void:
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.custom_minimum_size.y = 24
	button.add_theme_font_override("font", UI.Typography.HEADING)
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_color_override("font_color", Color("efe2ca"))
	for state in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, HUD_IVORY)
	button.add_theme_color_override("font_pressed_color", Color("e4ba82"))
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 6
	empty.content_margin_right = 6
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	button.add_theme_stylebox_override("normal", empty)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.96, 0.89, 0.74, 0.18)
	hover.set_border_width_all(0)
	hover.set_corner_radius_all(2)
	hover.content_margin_left = 6
	hover.content_margin_right = 6
	hover.content_margin_top = 2
	hover.content_margin_bottom = 2
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("focus", hover)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.86, 0.68, 0.42, 0.30)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)


func _build_hud() -> void:
	hud = PanelContainer.new()
	hud.z_index = 2
	hud.mouse_filter = Control.MOUSE_FILTER_STOP
	var empty_hud := StyleBoxEmpty.new()
	empty_hud.content_margin_left = 8
	empty_hud.content_margin_right = 8
	empty_hud.content_margin_top = 4
	empty_hud.content_margin_bottom = 4
	hud.add_theme_stylebox_override("panel", empty_hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	hud.offset_left = -210
	hud.offset_right = 210
	hud.offset_top = 6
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

	stage_label = _hud_label("远征", 14, HUD_IVORY)
	stage_label.add_theme_font_override("font", UI.Typography.HEADING)
	stage_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(stage_label)

	team_label = _hud_label("", 11, Color("f6d487"))
	team_label.mouse_filter = Control.MOUSE_FILTER_PASS
	team_label.visible = false
	caption_row.add_child(team_label)

	wave_label = _hud_label("第 1/3 波", 11, Color("ebdcb9"))
	wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(wave_label)

	battle_detail = _hud_label("00:00", 11, Color("ebdcb9"))
	caption_row.add_child(battle_detail)

	tug_of_war_bar = TugOfWarBar.new()
	tug_of_war_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(tug_of_war_bar)

	wave_bar = ProgressBar.new()
	wave_bar.custom_minimum_size = Vector2(340, 2)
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

	battle_notice = _hud_label("", 12, HUD_IVORY)
	battle_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	battle_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle_notice.add_theme_stylebox_override("normal", UI.padded_ornament("2c1f16de", "8c6645", 14.0, 4.0, "panel", false, "wood_plaque"))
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
	var wood_pill := StyleBoxFlat.new()
	wood_pill.bg_color = Color("261d15", 0.62)
	wood_pill.set_border_width_all(0)
	wood_pill.set_corner_radius_all(3)
	wood_pill.shadow_size = 3
	wood_pill.shadow_offset = Vector2(0, 1)
	wood_pill.shadow_color = Color(0.05, 0.03, 0.02, 0.22)
	wood_pill.content_margin_left = 8
	wood_pill.content_margin_right = 8
	wood_pill.content_margin_top = 3
	wood_pill.content_margin_bottom = 3
	controls_bar.add_theme_stylebox_override("panel", wood_pill)
	controls_bar.draw.connect(func():
		var cs := controls_bar.size
		if cs.x < 10.0 or cs.y < 10.0:
			return
		controls_bar.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, cs), true, Color(1.0, 0.92, 0.80, 0.22))
		controls_bar.draw_rect(Rect2(0, 0, cs.x, 1), Color("70543a", 0.65)))
	controls_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	controls_bar.offset_left = -224
	controls_bar.offset_right = -12
	controls_bar.offset_top = 10
	controls_bar.offset_bottom = 40
	controls_bar.modulate.a = 0.56
	controls_bar.mouse_entered.connect(func(): _controls_hovered = true; _sync_controls_alpha())
	controls_bar.mouse_exited.connect(func(): _controls_hovered = false; _sync_controls_alpha())
	add_child(controls_bar)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	controls_bar.add_child(btn_row)

	reset_cam_button = Button.new()
	reset_cam_button.text = "复位"
	reset_cam_button.tooltip_text = "恢复默认战场视角（快捷键 F）"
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
	speed_button.tooltip_text = "切换 1× / 2× 倍速（快捷键 X，按 F 重置视角）"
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
	pause_button.tooltip_text = "暂停或继续当前战斗（快捷键 Space）"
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
	UI.button_icon(abort_button, "retreat", 15)
	_style_hud_action(abort_button)
	abort_button.pressed.connect(_on_abort_pressed)
	btn_row.add_child(abort_button)

	for btn: Button in [reset_cam_button, speed_button, pause_button, abort_button]:
		btn.mouse_entered.connect(func(): _controls_hovered = true; _sync_controls_alpha())
		btn.mouse_exited.connect(func(): _controls_hovered = false; _sync_controls_alpha())
		btn.focus_entered.connect(func(): _controls_focused = true; _sync_controls_alpha())
		btn.focus_exited.connect(func(): _controls_focused = false; _sync_controls_alpha())

	# 左下极简我方微缩命牌条（无厚重底板、无文字噪音，点击聚焦对应队员）
	var ally_dock := MarginContainer.new()
	ally_dock.name = "AllySquadDock"
	ally_dock.z_index = 2
	ally_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ally_dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ally_dock.offset_left = 14
	ally_dock.offset_bottom = -12
	ally_dock.offset_top = -56
	ally_dock.offset_right = 280
	add_child(ally_dock)
	ally_strip = HBoxContainer.new()
	ally_strip.name = "AllySquadStrip"
	ally_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ally_strip.add_theme_constant_override("separation", 6)
	ally_strip.visible = false
	ally_dock.add_child(ally_strip)

	# 暂停轻暖墨暗纱（点击暗纱直接继续战斗）
	pause_scrim = ColorRect.new()
	pause_scrim.z_index = 1
	pause_scrim.color = Color("1b140e", 0.24)
	pause_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_scrim.visible = false
	pause_scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			pause_toggled.emit()
			get_viewport().set_input_as_handled())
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
	wave_pause_banner.offset_left = -125
	wave_pause_banner.offset_right = 125
	wave_pause_banner.offset_top = 54
	wave_pause_banner.offset_bottom = 80
	wave_pause_banner.visible = false
	add_child(wave_pause_banner)
	wave_pause_label = _hud_label("休整回满 · 迎战下波", 11, Color("b4e5be"))
	wave_pause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_pause_banner.add_child(wave_pause_label)

	pause_banner = PanelContainer.new()
	pause_banner.z_index = 2
	pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_banner.add_theme_stylebox_override("panel", _whisper_pill())
	pause_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pause_banner.offset_left = -114
	pause_banner.offset_right = 114
	pause_banner.offset_top = -46
	pause_banner.offset_bottom = -20
	pause_banner.visible = false
	add_child(pause_banner)
	var pause_lbl := _hud_label("暂歇 · 点击或按空格继续", 11, Color("f6dfab"))
	pause_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_banner.add_child(pause_lbl)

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
		controls_bar.offset_left = -276 if moved else -224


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
				if battle_view != null and battle_view.has_method("set_focused_unit"):
					battle_view.set_focused_unit(id if entered else ""))
			tok.focus_requested.connect(func(id: String):
				if battle_view != null and battle_view.has_method("focus_unit"):
					battle_view.focus_unit(id))
			ally_strip.add_child(tok)
			_ally_tokens[uid] = tok
		var uname := str(u.get("name", ""))
		if uname.is_empty():
			uname = _library.title(vis)
		tok.update_unit(float(u.get("hp", 0.0)), float(u.get("max_hp", 1.0)), uname, _motion_enabled)
	for stale_id in _ally_tokens.keys():
		if not seen_ids.has(stale_id):
			var stale: Node = _ally_tokens[stale_id]
			if is_instance_valid(stale):
				stale.queue_free()
			_ally_tokens.erase(stale_id)


func _sync_controls_alpha() -> void:
	if controls_bar == null:
		return
	var active := _controls_hovered or _controls_focused or _is_paused or _current_speed >= 1.5 or _retreat_armed
	var target := 1.0 if active else 0.56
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
	return minf(684.0, maxf(320.0, size.x - 76.0))


## 五拍电影感双轴捷报绘卷 + 凯旋像素小队台座（真双轴推开不拉伸文字，唯一大印零重复）
func _build_settlement() -> void:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.78, 1.0])
	gradient.colors = PackedColorArray([Color("261d1400"), Color("261d1428"), Color("22191182"), Color("1c140eb2")])
	var shade := GradientTexture2D.new()
	shade.gradient = gradient
	shade.width = 4
	shade.height = 128
	shade.fill_to = Vector2.DOWN
	settle_scrim = TextureRect.new()
	settle_scrim.texture = shade
	settle_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	settle_scrim.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	settle_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settle_scrim.visible = false
	settle_scrim.z_index = 2
	add_child(settle_scrim)
	settle_scrim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)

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
	margin.offset_bottom = -14

	settle_panel = PanelContainer.new()
	settle_panel.visible = false
	settle_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settle_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	settle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settle_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	margin.add_child(settle_panel)

	var scroll_shell := HBoxContainer.new()
	scroll_shell.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll_shell.add_theme_constant_override("separation", 0)
	settle_panel.add_child(scroll_shell)

	scroll_shell.add_child(ScrollRoller.new(false))

	# 真实展卷裁剪容器：左右木轴随 custom_minimum_size.x 从中央平滑推开，文字零变形！
	settle_scroll_clip = PanelContainer.new()
	settle_scroll_clip.clip_contents = true
	settle_scroll_clip.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	scroll_shell.add_child(settle_scroll_clip)

	settle_scroll_paper = PanelContainer.new()
	settle_scroll_paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var paper_box := StyleBoxFlat.new()
	paper_box.bg_color = Color("f4ecd9")
	paper_box.set_border_width_all(0)
	paper_box.shadow_size = 10
	paper_box.shadow_offset = Vector2(0, 4)
	paper_box.shadow_color = Color(0.08, 0.05, 0.03, 0.36)
	paper_box.content_margin_left = 20
	paper_box.content_margin_right = 20
	paper_box.content_margin_top = 14
	paper_box.content_margin_bottom = 14
	settle_scroll_paper.add_theme_stylebox_override("panel", paper_box)
	settle_scroll_paper.draw.connect(func():
		var s := settle_scroll_paper.size
		if s.x < 30.0 or s.y < 30.0:
			return
		# 真实和纸纤维肌理 + 上下织锦绫边 + 左右卷轴内阴影
		settle_scroll_paper.draw_texture_rect(WASHI_TEX, Rect2(Vector2.ZERO, s), true, Color(0.95, 0.90, 0.78, 0.34))
		settle_scroll_paper.draw_rect(Rect2(0, 0, s.x, 4), Color("6a4f36"))
		settle_scroll_paper.draw_rect(Rect2(0, 4, s.x, 1), Color("d5b270", 0.72))
		settle_scroll_paper.draw_rect(Rect2(0, s.y - 4, s.x, 4), Color("6a4f36"))
		settle_scroll_paper.draw_rect(Rect2(0, s.y - 5, s.x, 1), Color("d5b270", 0.72))
		for step in 3:
			var a := (3 - step) * 0.055
			settle_scroll_paper.draw_rect(Rect2(float(step) * 3.0, 5.0, 3.0, s.y - 10.0), Color(0.18, 0.12, 0.07, a))
			settle_scroll_paper.draw_rect(Rect2(s.x - float(step + 1) * 3.0, 5.0, 3.0, s.y - 10.0), Color(0.18, 0.12, 0.07, a)))
	settle_scroll_clip.add_child(settle_scroll_paper)

	scroll_shell.add_child(ScrollRoller.new(true))

	settle_columns = BoxContainer.new()
	settle_columns.vertical = true
	settle_columns.add_theme_constant_override("separation", 10)
	settle_scroll_paper.add_child(settle_columns)

	# 顶部卷首行：左关次/状态摘要 + 右唯一核心实体朱泥大印（取消重复「胜利」大字！）
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 14)
	settle_columns.add_child(header_row)

	var report := VBoxContainer.new()
	report.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	report.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	report.add_theme_constant_override("separation", 4)
	header_row.add_child(report)

	# settle_title 保留节点供无障碍语义，视觉上不再与右侧朱泥大印重复显示胜负词
	settle_title = _paper_label("", 12, UI.INK)
	settle_title.visible = false
	report.add_child(settle_title)

	var title_line := HBoxContainer.new()
	title_line.add_theme_constant_override("separation", 10)
	report.add_child(title_line)
	settle_stage = _paper_label("", 20, UI.INK)
	settle_stage.add_theme_font_override("font", UI.Typography.DISPLAY)
	title_line.add_child(settle_stage)
	settle_note = _paper_label("", 12, UI.MUTED)
	settle_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_note.mouse_filter = Control.MOUSE_FILTER_PASS
	title_line.add_child(settle_note)
	settle_unlock = _paper_label("", 12, Color("3b6d4a"))
	settle_unlock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_unlock.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	settle_unlock.visible = false
	title_line.add_child(settle_unlock)

	var stats := HFlowContainer.new()
	stats.add_theme_constant_override("h_separation", 14)
	stats.add_theme_constant_override("v_separation", 2)
	report.add_child(stats)
	settle_wave = _paper_label("", 12, UI.MUTED)
	settle_time = _paper_label("", 12, UI.MUTED)
	settle_no_loot = _paper_label("未获奖励", 12, UI.MUTED)
	for label: Label in [settle_wave, settle_time, settle_no_loot]:
		stats.add_child(label)

	settle_seal = CinnabarSeal.new()
	settle_seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_row.add_child(settle_seal)

	# 卷面中央：活体凯旋像素小队台座
	settle_stats_row = HBoxContainer.new()
	settle_stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settle_stats_row.add_theme_constant_override("separation", 10)
	settle_stats_row.visible = false
	settle_columns.add_child(settle_stats_row)

	# 战利品实体木盘凹槽
	settle_loot_tray = PanelContainer.new()
	var loot_box := StyleBoxFlat.new()
	loot_box.bg_color = Color("e8dcc2")
	loot_box.set_border_width_all(0)
	loot_box.set_corner_radius_all(3)
	loot_box.content_margin_left = 12
	loot_box.content_margin_right = 12
	loot_box.content_margin_top = 6
	loot_box.content_margin_bottom = 6
	settle_loot_tray.add_theme_stylebox_override("panel", loot_box)
	settle_columns.add_child(settle_loot_tray)

	settle_loot = preload("res://scripts/views/resource_text.gd").new()
	settle_loot.role = &"section"
	settle_loot.icon_extent = 19
	settle_loot.show_resource_names = false
	settle_loot.add_theme_color_override("default_color", UI.INK)
	settle_loot_tray.add_child(settle_loot)

	settle_codex_button = Button.new()
	settle_codex_button.name = "SettleCodexNotice"
	settle_codex_button.theme_type_variation = &"CaptionQuietButton"
	settle_codex_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	settle_codex_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.button_icon(settle_codex_button, "book", 15)
	settle_codex_button.pressed.connect(func():
		if not _settle_codex_id.is_empty():
			codex_requested.emit(_settle_codex_id))
	settle_codex_button.hide()
	settle_columns.add_child(settle_codex_button)

	# 卷尾操作行
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 12)
	settle_columns.add_child(foot_row)

	settle_hint = _paper_label("", 12, Color("5a4b38"))
	settle_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settle_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot_row.add_child(settle_hint)

	settle_actions = HBoxContainer.new()
	settle_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settle_actions.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	settle_actions.alignment = BoxContainer.ALIGNMENT_END
	settle_actions.add_theme_constant_override("separation", 8)
	foot_row.add_child(settle_actions)

	resized.connect(_arrange_settlement)
	settle_panel.resized.connect(_size_settlement_shade)
	_arrange_settlement()

	settle_map_button = _button("返回地图", func(): settle_action.emit("map"))
	UI.button_icon(settle_map_button, "map", 16)
	settle_map_button.tooltip_text = "收起捷报，回到舆图重新选关。"
	settle_actions.add_child(settle_map_button)
	settle_team_button = _button("整备旅团", func(): settle_action.emit("team"))
	UI.button_icon(settle_team_button, "party", 16)
	settle_team_button.tooltip_text = "前往居所提升等级或强化兵装，或回远征调整编队后再重试。"
	settle_actions.add_child(settle_team_button)
	settle_retry_button = _button("重玩", func(): settle_action.emit("retry"))
	UI.button_icon(settle_retry_button, "retry", 16)
	settle_retry_button.tooltip_text = "再打一遍这一关。已通关的关卡按重复挑战结算奖励。"
	settle_actions.add_child(settle_retry_button)
	settle_next_button = _button("下一关", func(): settle_action.emit("next"))
	UI.button_icon(settle_next_button, "next", 16)
	settle_next_button.tooltip_text = "直接开下一关。"
	settle_actions.add_child(settle_next_button)


func _arrange_settlement() -> void:
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
	if settle_scroll_clip != null and (_unroll_tween == null or not _unroll_tween.is_running()):
		settle_scroll_clip.custom_minimum_size.x = target_w
	_size_settlement_shade()


func _size_settlement_shade() -> void:
	settle_scrim.offset_top = -settle_panel.size.y - 72


func _update_hud(snapshot: Dictionary) -> void:
	var waves := maxi(1, int(snapshot.get("waves", 1)))
	var wave := clampi(int(snapshot.get("wave", 0)) + 1, 1, waves)
	var title := str(snapshot.get("stage_name", ""))
	if title.is_empty():
		title = str(snapshot.get("settlement", {}).get("stage", "")).split("·")[-1].strip_edges()
	stage_label.text = title if not title.is_empty() else str(snapshot.get("map", {}).get("name", "远征"))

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
		wave_label.text = "第 %d/%d 波" % [wave, waves]

	if tug_of_war_bar is TugOfWarBar:
		var bar := tug_of_war_bar as TugOfWarBar
		bar.set_momentum(ally_hp, enemy_hp, is_duel)
		bar.set_boss_health(has_boss and boss_max_hp > 0.0, boss_hp, boss_max_hp)

	var elapsed := int(snapshot.get("elapsed", 0.0))
	var wave_elapsed := float(snapshot.get("wave_elapsed", 0.0))
	var wave_seconds := float(snapshot.get("wave_seconds", 0.0))
	var timeout_warn := wave_seconds > 0.0 and (wave_seconds - wave_elapsed) <= 5.0 and not bool(snapshot.get("wave_pause", false)) and not bool(snapshot.get("finished", false))
	battle_detail.text = "%02d:%02d%s" % [elapsed / 60, elapsed % 60, " · 将超时" if timeout_warn else ""]
	battle_detail.add_theme_color_override("font_color", Color("f79f7c") if timeout_warn else Color("ebdcb9"))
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
	if controls_bar != null:
		controls_bar.visible = live
	abort_button.visible = live
	if speed_button != null and pause_button != null:
		_current_speed = float(snapshot.get("playback_speed", _current_speed))
		_is_paused = bool(snapshot.get("paused", false))
		speed_button.text = "2×" if _current_speed >= 1.5 else "1×"
		speed_button.add_theme_color_override("font_color", Color("f6d487") if _current_speed >= 1.5 else Color("efe2ca"))
		pause_button.text = "继续" if _is_paused else "暂停"
		pause_button.add_theme_color_override("font_color", Color("f49f7b") if _is_paused else Color("efe2ca"))
		if pause_banner != null:
			pause_banner.visible = live and _is_paused
		if pause_scrim != null:
			pause_scrim.visible = live and _is_paused
		_sync_controls_alpha()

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
		return

	_show_settlement(settlement)
	if _settling:
		return
	_settling = true
	if not _saw_combat or not _motion_enabled or not is_visible_in_tree() or not get_window().visible:
		_finish_ending()
		return

	var fall_time: float = battle_view.mark_final_falls()
	var mourn: bool = not settlement.get("won", false) or settlement.get("mutual", false)
	var pause := maxf(0.48, fall_time + 0.10)
	if mourn:
		pause = maxf(0.85, fall_time + 0.40)
	if settlement.get("defeat_reason") == "timeout" and fall_time <= 0.0:
		pause = 0.35
	_set_actions_enabled(false)
	settle_panel.modulate.a = 0.0
	settle_scrim.modulate.a = 0.0
	settle_actions.modulate.a = 0.0
	_ending_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_ending_tween.tween_interval(pause)
	_ending_tween.tween_callback(_reveal_report)
	var reveal := 0.38 if mourn else 0.24
	_ending_tween.tween_property(settle_scrim, "modulate:a", 1.0, reveal)
	_ending_tween.parallel().tween_property(settle_panel, "modulate:a", 1.0, reveal)
	_ending_tween.tween_interval(0.24 if mourn else 0.14)
	_ending_tween.tween_property(settle_actions, "modulate:a", 1.0, 0.18 if mourn else 0.14)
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
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
	if settle_sparks is TriumphBackdrop:
		(settle_sparks as TriumphBackdrop).set_active(_last_won and _motion_enabled)

	if _motion_enabled:
		# Beat 2: True clip-width horizontal unrolling from closed walnut spindles -> full scroll!
		if _unroll_tween != null:
			_unroll_tween.kill()
		settle_scroll_clip.custom_minimum_size.x = 24.0
		_unroll_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_unroll_tween.tween_property(settle_scroll_clip, "custom_minimum_size:x", target_w, 0.36)

		# Beat 3: Single iconic chop seal slams down with micro-shake, ink-splatter & Foley thud!
		if settle_seal != null:
			if _stamp_tween != null:
				_stamp_tween.kill()
			settle_seal.scale = Vector2(1.85, 1.85)
			settle_seal.modulate.a = 0.0
			_stamp_tween = create_tween()
			_stamp_tween.tween_interval(0.24)
			_stamp_tween.tween_property(settle_seal, "modulate:a", 1.0, 0.04)
			_stamp_tween.parallel().tween_property(settle_seal, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			_stamp_tween.tween_callback(func():
				sound_requested.emit("victory_stamp" if _last_won else "defeat_drum", -12.0 if _last_won else -15.0)
				_trigger_scroll_shake()
				if settle_seal is CinnabarSeal:
					(settle_seal as CinnabarSeal).trigger_burst())
			# Beat 5: Loot tray pops crisply right after seal lands!
			if settle_loot_tray != null and settle_loot_tray.visible:
				settle_loot_tray.modulate.a = 0.0
				_stamp_tween.tween_interval(0.06)
				_stamp_tween.tween_property(settle_loot_tray, "modulate:a", 1.0, 0.18)

		# Beat 4: Staggered squad victory weapon-salute + rolling damage counters!
		for i in settle_stats_row.get_child_count():
			var child := settle_stats_row.get_child(i)
			if child is SquadPlinth:
				(child as SquadPlinth).play_triumph_beat(0.26 + float(i) * 0.07, _last_won)
	else:
		settle_scroll_clip.custom_minimum_size.x = target_w
		if settle_seal != null:
			settle_seal.scale = Vector2.ONE
			settle_seal.modulate.a = 1.0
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
	var target_w := _target_scroll_paper_width()
	if settle_scroll_paper != null:
		settle_scroll_paper.custom_minimum_size.x = target_w
	if settle_scroll_clip != null:
		settle_scroll_clip.custom_minimum_size.x = target_w
	settle_panel.modulate.a = 1.0
	settle_scrim.modulate.a = 1.0
	settle_actions.modulate.a = 1.0
	if settle_seal != null:
		settle_seal.scale = Vector2.ONE
		settle_seal.modulate.a = 1.0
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
	if settle_sparks is TriumphBackdrop:
		(settle_sparks as TriumphBackdrop).set_active(false)


func _check_ending_visibility() -> void:
	if not is_visible_in_tree() or not get_window().visible:
		_saw_combat = false
		if _ending_tween != null:
			_finish_ending()


## 战场顶部"谁在打"那一行。
##
## 玩家在标签页之间切换时最容易失去的上下文就是"现在看的是哪一队、队伍里有谁"：
## 地图上只画钉子，战场里只画小人，两边的名字都对不上。所以这里把名字和职业写死
## 在 HUD 上 —— 换人不换关的时候，玩家能立刻看出对面那队换了阵容。
##
## 高度不够（窗口压到很矮）时退化成"参战 N 人"：一行五个人名折成三四行会把
## 战场盖掉一半，而那时候玩家更需要看见战场。完整名单留在 tooltip 里。
func _update_roster(snapshot: Dictionary) -> void:
	if roster_label == null:
		return
	var team := str(snapshot.get("team_label", ""))
	team_label.text = team
	team_label.visible = not team.is_empty()
	var rows: Array = snapshot.get("roster_line", [])
	if rows.is_empty():
		var fallback := str(snapshot.get("team", ""))
		roster_label.visible = not fallback.is_empty()
		roster_label.text = fallback
		roster_label.tooltip_text = fallback
		return
	roster_label.visible = true
	var names: Array[String] = []
	for row in rows:
		if not row is Dictionary:
			continue
		names.append("%s·%s" % [str(row.get("name", "")), str(row.get("job", ""))])
	var full := " / ".join(names)
	roster_label.tooltip_text = "%s参战 %d 人：\n%s" % [team, names.size(), full] if not team.is_empty() \
		else "参战 %d 人：\n%s" % [names.size(), full]
	if size.y < 320.0:
		roster_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		roster_label.text = "参战 %d 人" % names.size()
		return
	roster_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_label.text = "参战：" + full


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
	var mutual := won and bool(data.get("mutual", false))
	var first := bool(data.get("first_clear", false))
	var defeat_reason := str(data.get("defeat_reason", ""))
	var team := str(data.get("team_label", ""))
	settle_title.text = "惨胜" if mutual else ("胜利" if won else "失利")
	if settle_seal is CinnabarSeal:
		var seal_glyph := "惨" if mutual else ("胜" if won else "败")
		var seal_col := Color("94612b") if mutual else (Color("a83a2b") if won else Color("5c4f44"))
		(settle_seal as CinnabarSeal).configure(seal_glyph, seal_col, won)

	settle_stage.text = ("%s · %s" % [team, stage_label.text]) if not team.is_empty() else stage_label.text
	settle_wave.visible = int(data.get("waves", 0)) > 1
	settle_wave.text = "第 %d/%d 波" % [int(data.get("wave", 0)), int(data.get("waves", 0))]
	settle_time.text = "用时 %d 秒" % int(data.get("seconds", 0))
	# Losing obviously grants no loot — omit the redundant demoralizing "未获奖励" text!
	settle_no_loot.visible = false
	settle_loot.visible = won
	if settle_loot_tray != null:
		settle_loot_tray.visible = won
	var notice := str(data.get("unlock_notice", ""))
	settle_unlock.text = ("◆ " + notice) if not notice.is_empty() else ""
	settle_unlock.visible = won and not notice.is_empty()
	if won:
		var loot := "金币 +%d    木材 +%d" % [int(data.get("gold", 0)), int(data.get("wood", 0))]
		if int(data.get("metals", 0)) > 0:
			loot += "    秘银 +%d" % int(data.get("metals", 0))
		settle_loot.set_value(loot)
		if first:
			settle_note.text = "首次通关，秘银已达上限" if int(data.get("metals_overflow", 0)) > 0 else "首次通关"
		else:
			settle_note.text = "再战可得 %d%% 奖励" % int(round(float(data.get("rate", 1.0)) * 100.0))
	else:
		settle_note.text = {"timeout": "单波战斗超时", "wipe": "队伍全灭"}.get(defeat_reason, "队伍全灭或超出单波时限。")
	settle_note.tooltip_text = "秘银库存已满，本次 %d 枚额外秘银未能入账。" % int(data.metals_overflow) if int(data.get("metals_overflow", 0)) > 0 else settle_note.text
	var ustats: Array = data.get("unit_stats", [])
	_populate_settlement_stats(ustats, won)
	var delay := int(round(float(data.get("delay", 0.0))))
	var auto := bool(data.get("auto", false))
	# 倒计时走的是模型那边的钟，这里只显示它推过来的剩余秒数（缺省用总时长）。
	var left := int(data.get("countdown", delay))
	settle_hint.text = ""
	if auto:
		# 文案要说清"自动去哪"：首通进下一关，刷关原地重开 —— 两者差一步，写错会让人以为打丢了进度。
		settle_hint.text = ("%d 秒后自动进入下一关…" % left) if bool(data.get("auto_next", false)) \
			else ("%d 秒后自动再战这一关…" % left)
	if not won:
		# 输了照样自动重开，但要把"该补什么"一起说 —— 否则玩家只看到又开了一场。
		var advice := String({"timeout": "补输出或增加出战成员", "wipe": "补生存或调整前排"}.get(
			defeat_reason, _diagnose_defeat(defeat_reason, ustats)))
		settle_hint.text = ("%d 秒后自动再战这一关 · %s" % [left, advice]) if auto \
			else advice + "后再回来挑战。"
	settle_hint.visible = not settle_hint.text.is_empty()
	settle_team_button.visible = not won
	var has_next := bool(data.get("has_next", false))
	settle_next_button.visible = has_next
	var primary := settle_team_button
	var primary_tone := "cedar"
	if won:
		if first and has_next:
			primary = settle_next_button
			primary_tone = "vermilion"
		else:
			primary = settle_retry_button
			primary_tone = "bronze"
	_primary_settle_button = primary
	if primary.get_index() != settle_actions.get_child_count() - 1:
		settle_actions.move_child(primary, -1)
	for button: Button in [settle_retry_button, settle_next_button, settle_team_button, settle_map_button]:
		_style_settlement_action(button, button == primary, primary_tone if button == primary else "")
	var codex_new: Array = data.get("codex_new", [])
	_settle_codex_id = ""
	if not codex_new.is_empty():
		var names: Array[String] = []
		var any_defeated := false
		for entry in codex_new:
			if not entry is Dictionary:
				continue
			if _settle_codex_id.is_empty():
				_settle_codex_id = String(entry.get("id", ""))
			if String(entry.get("kind", "")) == "defeated":
				any_defeated = true
			var label := String(entry.get("name", ""))
			if not label.is_empty() and not names.has(label):
				names.append(label)
		var shown := "、".join(names.slice(0, 3))
		if names.size() > 3:
			shown += " 等 %d 种" % names.size()
		settle_codex_button.text = "%s：%s · 查看图鉴 →" % ["图鉴新收录" if any_defeated else "图鉴新遭遇", shown]
		settle_codex_button.tooltip_text = "打开异闻图鉴查看新记录的魔物详情"
		settle_codex_button.visible = not _settle_codex_id.is_empty()
	else:
		settle_codex_button.hide()
	var next_label := String(data.get("next_label", ""))
	settle_next_button.tooltip_text = ("直接开下一关：%s（快捷键 Enter）" % next_label) if not next_label.is_empty() else "直接开下一关（快捷键 Enter）"
	settle_retry_button.tooltip_text = "再打一遍这一关（快捷键 R）"
	settle_map_button.tooltip_text = "收起捷报，回到舆图选关（快捷键 M）"
	settle_retry_button.text = "再战本关" if bool(data.get("cleared_before", false)) else "重玩"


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
	for i in unit_stats.size():
		if not unit_stats[i] is Dictionary:
			continue
		var is_mvp := won and i == mvp_idx and peak_dmg > 0.0
		var is_tank := (not won) and i == tank_idx and peak_taken > 0.0
		var plinth := SquadPlinth.new(_library, unit_stats[i], is_mvp, _motion_enabled, is_tank)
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
