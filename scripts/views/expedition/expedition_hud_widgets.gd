extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Reusable battle HUD controls.


const UI = preload("res://scripts/views/shared/ui_theme.gd")


const Library = preload("res://scripts/views/shared/character_library.gd")


const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")


const Specs = preload("res://scripts/views/expedition/expedition_hud_specs.gd")
const WALNUT_TEX = Specs.WALNUT_TEX


const WASHI_TEX = Specs.WASHI_TEX


const BAMBOO_TEX = Specs.BAMBOO_TEX


const PLAQUE_FONT = Specs.PLAQUE_FONT


const HUD_IVORY = Specs.HUD_IVORY


const HUD_INK = Specs.HUD_INK


const TRACK_INK = Specs.TRACK_INK


static var WAVE_CN := Specs.WAVE_CN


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
	const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
	var motion_enabled := true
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
		MotionGuard.bind(self, _sync_motion)

	func _sync_motion() -> void:
		var boss_moving := boss_mode and (_boss_echo > boss_ratio or (boss_ratio > 0.0 and boss_ratio <= 0.25))
		MotionGuard.sync(self, motion_enabled and (spark_heat > 0.0 or boss_moving))

	func set_motion_enabled(enabled: bool) -> void:
		motion_enabled = enabled
		if not enabled:
			spark_heat = 0.0
			_boss_hold = 0.0
			_boss_echo = boss_ratio
		_sync_motion()
		queue_redraw()

	func set_momentum(ally_hp: float, enemy_hp: float, duel: bool) -> void:
		var total := ally_hp + enemy_hp
		var next_share := clampf(ally_hp / total, 0.0, 1.0) if total > 0.01 else 0.5
		if motion_enabled and absf(next_share - ally_share) > 0.008:
			spark_heat = 1.0
		ally_share = next_share
		is_duel = duel
		_sync_motion()
		queue_redraw()

	func set_boss_health(active: bool, hp: float, max_hp: float) -> void:
		var was_boss := boss_mode
		boss_mode = active and max_hp > 0.01
		if not boss_mode:
			_boss_echo = 1.0
			_boss_hold = 0.0
			boss_ratio = 1.0
			_sync_motion()
			queue_redraw()
			return
		var next := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		if not was_boss or not motion_enabled:
			_boss_echo = next
			_boss_hold = 0.0
		elif next < boss_ratio - 0.001:
			_boss_hold = 0.18
			spark_heat = 1.0
		elif next > boss_ratio:
			_boss_echo = next
			_boss_hold = 0.0
		boss_ratio = next
		_sync_motion()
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
		_sync_motion()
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
	var _actor := PixelActor.new()
	var _overlay := Control.new()

	func _init(library: Library, uid: String, vis: String) -> void:
		unit_id = uid
		visual_id = vis
		custom_minimum_size = Vector2(64, 74)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		var norm := UI.flat_box({
			"bg_color": Color("f6efe0", 0.94),
			"corner_radius_top_left": 3, "corner_radius_top_right": 3,
			"corner_radius_bottom_left": 3, "corner_radius_bottom_right": 3,
			"shadow_size": 6,
			"shadow_offset": Vector2(0, 2),
			"shadow_color": Color(0.14, 0.10, 0.06, 0.22),
		})
		var hov := norm.duplicate() as StyleBoxFlat
		hov.bg_color = Color("fcf7eb", 0.98)
		hov.shadow_size = 8
		for st in ["normal", "disabled"]:
			add_theme_stylebox_override(st, norm)
		for st in ["hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, hov)

		# 高对比净和纸衬底 + 柔和脚底投影，避免杂乱背景吞没小尺寸像素角色轮廓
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
		var dim := Color.WHITE if alive else Color(0.54, 0.50, 0.46, 0.62)
		_actor.modulate = dim
		modulate.a = (1.0 if (is_hovered() or following) else 0.92) if alive else 0.68
		_overlay.queue_redraw()

	func set_following(active: bool) -> void:
		if following == active:
			return
		following = active
		modulate.a = (1.0 if (is_hovered() or following) else 0.92) if alive else 0.68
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
			_overlay.draw_string(UI.Typography.CAPTION, Vector2(w - 13.5, 13.0), GameText.battle_ui("expedition_hud_widgets.draw_overlay"), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("faf2df"))

		# 血量数字（底行等宽清晰读数）
		var hp_txt := ("%d/%d" % [_hp_val, _max_hp_val]) if alive else GameText.battle_ui("expedition_hud_widgets.draw_overlay.hp_txt")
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
	static var CLASS_CN: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_hud_widgets.class_cn"])
	## 右下角和纸浮笺单位信息卡（左键定格实时追踪 · 零外描边，靠色眉与柔和 AO 投影塑形）。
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
	var _level_badge := preload("res://scripts/views/shared/level_badge.gd").new()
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
		var box := UI.flat_box({
			"bg_color": Color("f6f0e2", 0.95),
			"corner_radius_top_left": 4, "corner_radius_top_right": 4,
			"corner_radius_bottom_left": 4, "corner_radius_bottom_right": 4,
			"shadow_size": 12,
			"shadow_offset": Vector2(0, 3),
			"shadow_color": Color(0.14, 0.10, 0.06, 0.24),
			"content_margin_left": 10,
			"content_margin_right": 12,
			"content_margin_top": 10,
			"content_margin_bottom": 9,
		})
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
		_level_badge.set_number_size(12)
		_level_badge.set_ink(UI.MUTED)
		_level_badge.hide()
		head.add_child(_level_badge)

		var hsp := Control.new()
		hsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hsp)

		_pin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pin_label.text = GameText.battle_ui("expedition_hud_widgets.init.pin_label_text")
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
		var lv := int(unit.get("level", 0))
		_level_badge.visible = _team == "red" and lv > 0
		_role_label.visible = not _level_badge.visible
		if _team == "red":
			var job := str(unit.get("job", ""))
			if job.is_empty():
				job = class_cn
			if _level_badge.visible:
				_level_badge.set_level(lv, job)
			else:
				_role_label.text = job
		elif _is_boss:
			_role_label.text = GameText.battle_ui("expedition_hud_widgets.update_unit.role_label_text")
		else:
			_role_label.text = GameText.battle_ui("expedition_hud_widgets.update_unit.role_label_text_2") % class_cn
		_pin_label.visible = pinned
		_hp_num.text = ("%d / %d" % [roundi(hp), roundi(max_hp)]) if _alive else GameText.battle_ui("expedition_hud_widgets.draw_overlay.hp_txt")
		_hp_num.add_theme_color_override("font_color", UI.SEAL if (not _alive or (_team == "red" and _hp_ratio <= 0.25)) else UI.INK)
		var dmg := float(unit.get("damage", 0.0))
		var rng := float(unit.get("range", 0.0))
		var itv := float(unit.get("attack_interval", 0.0))
		var aoe := float(unit.get("aoe_radius", 0.0))
		var stat_parts: PackedStringArray = PackedStringArray()
		if dmg > 0.0:
			stat_parts.append(GameText.battle_ui("expedition_hud_widgets.update_unit") % roundi(dmg))
		if rng > 0.0:
			stat_parts.append(GameText.battle_ui("expedition_hud_widgets.update_unit_2") % rng)
		if itv > 0.0:
			stat_parts.append(GameText.battle_ui("expedition_hud_widgets.update_unit_3") % itv)
		if aoe > 0.1:
			stat_parts.append(GameText.battle_ui("expedition_hud_widgets.update_unit_4"))
		_stats_label.text = CopyFormat.join_meta(stat_parts)
		if not _alive:
			_status_label.text = GameText.battle_ui("expedition_hud_widgets.update_unit.status_label_text")
		elif deploying:
			if _team == "red":
				var fixed_tag := GameText.battle_ui("expedition_hud_widgets.update_unit.fixed_tag") if bool(unit.get("can_fixed", false)) else ""
				_status_label.text = GameText.battle_ui("expedition_hud_widgets.update_unit.status_label_text_2") % fixed_tag
			else:
				_status_label.text = GameText.battle_ui("expedition_hud_widgets.update_unit.status_label_text_3") if pinned else GameText.battle_ui("expedition_hud_widgets.update_unit.status_label_text_4")
		else:
			var ph := str(unit.get("phase", "idle"))
			var act := GameText.battle_ui("expedition_hud_widgets.update_unit.act")
			if not target_name.is_empty():
				if ph == "moving":
					act = GameText.battle_ui("expedition_hud_widgets.update_unit.act_2") % target_name
				elif ph in ["windup", "backswing", "cooldown"]:
					act = GameText.battle_ui("expedition_hud_widgets.update_unit.act_3") % target_name
				else:
					act = GameText.battle_ui("expedition_hud_widgets.update_unit.act_4") % target_name
			elif bool(unit.get("fixed", false)):
				act = GameText.battle_ui("expedition_hud_widgets.update_unit.act_5")
			_status_label.text = (GameText.battle_ui("expedition_hud_widgets.update_unit.status_label_text_5") % act) if pinned else act
		queue_redraw()
		_hp_bar.queue_redraw()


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
