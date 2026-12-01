extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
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
		custom_minimum_size = Vector2(280, 10)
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
		var h := 5.0
		var y := 2.5
		# 鎏金竹节战势丝线（柔墨底影 + 暗木底轨 + 朱砂/靛青双向拉锯 + 古铜竹节扣 + 金锋交汇珠）
		draw_rect(Rect2(-2.0, y + 1.0, w + 4.0, h + 2.0), Color(0.08, 0.05, 0.02, 0.36))
		draw_rect(Rect2(0.0, y, w, h), Color("2b2119", 0.78))
		var split := roundf(w * ally_share)
		if split > 0.0:
			draw_rect(Rect2(0.0, y, split, h), Color("b8402e"))
			draw_rect(Rect2(0.0, y, split, 1.5), Color("e2745c"))
		if split < w:
			var enemy_base := Color("9c7338") if is_duel else Color("436b84")
			var enemy_top := Color("deb76a") if is_duel else Color("6e9ab6")
			draw_rect(Rect2(split, y, w - split, h), enemy_base)
			draw_rect(Rect2(split, y, w - split, 1.5), enemy_top)
		# 细微竹节暗刻刻度
		for frac in [0.25, 0.50, 0.75]:
			var nx := roundf(w * frac)
			draw_rect(Rect2(nx, y, 1.0, h), Color(0.10, 0.06, 0.03, 0.36))
		# 左右鎏金竹节端扣
		draw_rect(Rect2(-2.0, y - 1.0, 3.0, h + 2.0), Color("593f1f"))
		draw_rect(Rect2(-1.0, y - 0.5, 2.0, h + 1.0), Color("ebcb82"))
		draw_rect(Rect2(w - 1.0, y - 1.0, 3.0, h + 2.0), Color("593f1f"))
		draw_rect(Rect2(w - 1.0, y - 0.5, 2.0, h + 1.0), Color("ebcb82"))
		if ally_share > 0.01 and ally_share < 0.99:
			var glow := 3.0 + roundf(spark_heat * 2.5)
			draw_rect(Rect2(split - glow * 0.5, y - 1.5, glow, h + 3.0), Color("f5cc74", 0.88 + spark_heat * 0.12))
			draw_rect(Rect2(split - 1.0, y - 0.5, 2.0, h + 1.0), Color("fff9e3"))


class AllyToken extends Button:
	## 左下我方立式桧木将棋命札（64×76）：实木纹理与漆眉顶帽 + 受击水平微震与朱红闪 + 阵亡木色暗沉微倾 + 跟镜暖金提灯底光。
	signal hovered_changed(unit_id: String, entered: bool)
	signal focus_requested(unit_id: String)
	signal damaged(unit_id: String)
	var unit_id := ""
	var visual_id := ""
	var ratio := 1.0
	var echo := 1.0
	var _hold := 0.0
	var _hit_flash := 0.0
	var _tremor_t := 0.0
	var _motion_on := true
	var alive := true
	var following := false
	var _display_name := ""
	var _hp_val := 0
	var _max_hp_val := 1
	var _actor := PixelActor.new()
	var _stage := Control.new()
	var _overlay := Control.new()

	func _init(library: Library, uid: String, vis: String) -> void:
		unit_id = uid
		visual_id = vis
		custom_minimum_size = Vector2(64, 76)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		clip_contents = false
		set_meta("ui_custom_feedback", true)
		var empty := StyleBoxEmpty.new()
		for st in ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, empty)
		draw.connect(_draw_shogi_tablet)

		# 内嵌暖旧桧木雕槽肖像龛（微凹暗边 + 温润纸色背托 + 底部落地影，彻底去除发白塑料感）
		_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.position = Vector2(5, 6)
		_stage.size = Vector2(54, 36)
		_stage.draw.connect(func():
			var st_s := _stage.size
			var alcove_col := Color("eadcc0") if alive else Color("cfc7b7")
			var floor_col := Color("d5be95", 0.82) if alive else Color("beb5a4", 0.72)
			_stage.draw_rect(Rect2(Vector2.ZERO, st_s), alcove_col)
			_stage.draw_rect(Rect2(0.0, st_s.y * 0.64, st_s.x, st_s.y * 0.36), floor_col)
			# 内凹木槽上沿暗影与下沿受光
			_stage.draw_rect(Rect2(0.0, 0.0, st_s.x, 1.5), Color(0.24, 0.15, 0.08, 0.32))
			_stage.draw_rect(Rect2(0.0, 0.0, 1.0, st_s.y), Color(0.24, 0.15, 0.08, 0.18))
			_stage.draw_rect(Rect2(0.0, st_s.y - 1.0, st_s.x, 1.0), Color(1.0, 0.96, 0.86, 0.48))
			_stage.draw_rect(Rect2(12.0, st_s.y - 6.0, st_s.x - 24.0, 3.0), Color(0.18, 0.11, 0.05, 0.32 if alive else 0.14)))
		add_child(_stage)

		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(5, 3)
		_actor.size = Vector2(54, 40)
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
			queue_redraw()
			_overlay.queue_redraw())
		mouse_exited.connect(func():
			modulate.a = 0.94 if alive else 0.70
			hovered_changed.emit(unit_id, false)
			queue_redraw()
			_overlay.queue_redraw())
		pressed.connect(func(): focus_requested.emit(unit_id))
		modulate.a = 0.94
		set_process(false)

	func _draw_shogi_tablet() -> void:
		var w := size.x
		var h := size.y
		var jitter_x := (sin(_tremor_t * 58.0) * 3.0 * (_tremor_t / 0.24)) if (_tremor_t > 0.0 and _motion_on) else 0.0
		var lift_y := -2.0 if (is_hovered() and alive) else 0.0
		var tilt := -0.045 if not alive else 0.0
		if absf(tilt) > 0.001 or absf(jitter_x) > 0.01 or absf(lift_y) > 0.01:
			draw_set_transform(Vector2(w * 0.5 + jitter_x, h * 0.8 + lift_y), tilt, Vector2.ONE)
			var off := Vector2(-w * 0.5, -h * 0.8)
			_draw_tablet_body(off, w, h)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			_draw_tablet_body(Vector2.ZERO, w, h)

	func _draw_tablet_body(off: Vector2, w: float, h: float) -> void:
		# 柔和接地投影与跟镜暖金提灯底光
		if following and alive:
			draw_rect(Rect2(off.x - 3.0, off.y + h - 7.0, w + 6.0, 10.0), Color("f2b84b", 0.38))
			draw_rect(Rect2(off.x + 2.0, off.y + h - 3.0, w - 4.0, 5.0), Color("ffe6a0", 0.48))
		draw_rect(Rect2(off.x + 2.0, off.y + h - 1.0, w - 4.0, 5.0), Color(0.06, 0.03, 0.01, 0.38))

		# 五角精雕陈年桧木将棋命札（温润古木色 + 立体切角厚度 + BAMBOO_TEX 细木纹 + 漆色顶眉）
		var crown := PackedVector2Array([
			off + Vector2(w * 0.5, 0.0),
			off + Vector2(w - 2.0, 4.0),
			off + Vector2(w, h - 2.0),
			off + Vector2(w - 2.0, h),
			off + Vector2(2.0, h),
			off + Vector2(0.0, h - 2.0),
			off + Vector2(2.0, 4.0),
		])
		var wood_base := Color("dfcaa3", 0.97) if alive else Color("bfb6a5", 0.88)
		if is_hovered() and alive:
			wood_base = Color("ebd8b3", 0.99)
		draw_colored_polygon(crown, wood_base)
		draw_texture_rect(BAMBOO_TEX, Rect2(off + Vector2(2.0, 4.0), Vector2(w - 4.0, h - 7.0)), true, Color(0.92, 0.84, 0.68, 0.54 if alive else 0.28))
		# 左侧受光切角 + 右侧与底部深胡桃木立面厚边
		draw_rect(Rect2(off.x + 1.0, off.y + 6.0, 1.5, h - 10.0), Color(1.0, 0.96, 0.86, 0.48 if alive else 0.20))
		draw_rect(Rect2(off.x + w - 2.0, off.y + 6.0, 2.0, h - 8.0), Color("7a5b38", 0.42 if alive else 0.24))
		draw_rect(Rect2(off.x + 2.0, off.y + h - 3.5, w - 4.0, 3.5), Color("7a5b38", 0.64 if alive else 0.36))
		var brow_col := Color("d6a03b") if following else (Color("943a2a") if alive else Color("6e6457"))
		var brow := PackedVector2Array([
			off + Vector2(w * 0.5, 0.0),
			off + Vector2(w - 3.0, 4.0),
			off + Vector2(w - 3.0, 6.0),
			off + Vector2(3.0, 6.0),
			off + Vector2(3.0, 4.0),
		])
		draw_colored_polygon(brow, brow_col)
		draw_rect(Rect2(off.x + 6.0, off.y + 6.0, w - 12.0, 1.0), Color(1.0, 0.96, 0.86, 0.58))

	func update_unit(hp: float, max_hp: float, display_name: String, motion: bool) -> void:
		_motion_on = motion
		var next_ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		var next_alive := hp > 0.0
		if next_ratio < ratio - 0.001:
			_hold = 0.18
			if motion:
				_hit_flash = 0.28
				_tremor_t = 0.24
			damaged.emit(unit_id)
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
		modulate.a = (1.0 if (is_hovered() or following) else 0.94) if alive else 0.70
		queue_redraw()
		_stage.queue_redraw()
		_overlay.queue_redraw()

	func set_motion_enabled(enabled: bool) -> void:
		_motion_on = enabled
		if not enabled:
			_hit_flash = 0.0
			_tremor_t = 0.0
			_hold = 0.0
			echo = ratio
			_stage.position.x = 5.0
			_actor.position.x = 5.0
			set_process(false)
			queue_redraw()
			_overlay.queue_redraw()

	func set_following(active: bool) -> void:
		if following == active:
			return
		following = active
		modulate.a = (1.0 if (is_hovered() or following) else 0.94) if alive else 0.70
		queue_redraw()
		_overlay.queue_redraw()

	func _process(delta: float) -> void:
		var dirty := false
		if _hit_flash > 0.0:
			_hit_flash = maxf(0.0, _hit_flash - delta)
			dirty = true
		if _tremor_t > 0.0:
			_tremor_t = maxf(0.0, _tremor_t - delta)
			var jx := (sin(_tremor_t * 58.0) * 2.5 * (_tremor_t / 0.24)) if _motion_on else 0.0
			_stage.position.x = 5.0 + jx
			_actor.position.x = 5.0 + jx
			dirty = true
		elif _stage.position.x != 5.0:
			_stage.position.x = 5.0
			_actor.position.x = 5.0
		if _hold > 0.0:
			_hold = maxf(0.0, _hold - delta)
		elif echo > ratio:
			echo = move_toward(echo, ratio, delta * 0.75)
			dirty = true
		if dirty:
			queue_redraw()
			_overlay.queue_redraw()
		if _hit_flash <= 0.0 and _tremor_t <= 0.0 and echo <= ratio + 0.001:
			_stage.position.x = 5.0
			_actor.position.x = 5.0
			set_process(false)

	func _draw_overlay() -> void:
		var w := size.x
		# 角色短名（11px 遵循中文最小字号规范，按字形度量光学居中于肖像下方桧木面）
		var name_font := UI.Typography.CAPTION
		var shown_name := _display_name.left(4) if _display_name.length() > 4 else _display_name
		var nsz := UI.Typography.text_size(name_font, shown_name, 11)
		var nasc := name_font.get_ascent(11)
		var ndesc := name_font.get_descent(11)
		var name_col := UI.INK if alive else Color("756a5d")
		UI.Typography.draw_text(_overlay, name_font, Vector2(roundf((w - nsz.x) * 0.5), roundf(49.5 + (nasc - ndesc) * 0.5)), shown_name, 11, name_col)

		# 5px 血条（含淡金削血残影）
		var bar := Rect2(5.0, 56.5, w - 10.0, 5.0)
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

		# 血量数字（10px 等宽数字 / 阵亡中文 11px，严守字号下限规范）
		var hp_txt := ("%d/%d" % [_hp_val, _max_hp_val]) if alive else GameText.battle_ui("expedition_hud_widgets.draw_overlay.hp_txt")
		var hp_size := 10 if alive else 11
		var hp_col := (Color("a83b2b") if ratio <= 0.25 else UI.MUTED) if alive else UI.SEAL
		var hsz := UI.Typography.text_size(name_font, hp_txt, hp_size)
		var hasc := name_font.get_ascent(hp_size)
		var hdesc := name_font.get_descent(hp_size)
		UI.Typography.draw_text(_overlay, name_font, Vector2(roundf((w - hsz.x) * 0.5), roundf(68.0 + (hasc - hdesc) * 0.5)), hp_txt, hp_size, hp_col)

		# 受击瞬红墨闪
		if _hit_flash > 0.0:
			var a := clampf(_hit_flash / 0.28, 0.0, 1.0)
			_overlay.draw_rect(Rect2(2.0, 4.0, w - 4.0, size.y - 6.0), Color("c9422e", a * 0.28))
			_overlay.draw_rect(Rect2(4.0, size.y - 3.0, w - 8.0, 2.5), Color("e65a42", a * 0.92))


class UnitInspectCard extends PanelContainer:
	static var CLASS_CN: Dictionary = Glossary.resolve_copy_data(preload("res://data/copy/labels/battle_ui.json").data["expedition_hud_widgets.class_cn"])
	## 右下角和纸浮笺单位信息卡（左键定格实时追踪 · 零外描边，靠色眉与柔和 AO 投影塑形）。
	var _library: Library
	var _team := "red"
	var _is_boss := false
	var _visual_id := ""
	var _hp_ratio := 1.0
	var _hp_echo := 1.0
	var _alive := true
	var _actor := PixelActor.new()
	var _name_label := Label.new()
	var _role_label := Label.new()
	var _level_badge := preload("res://scripts/views/shared/level_badge.gd").new()
	var _hp_bar := Control.new()
	var _hp_num := Label.new()
	var _stat_values: Array[Label] = []
	var _stat_icons: Array[TextureRect] = []
	var _splash_label := Label.new()
	var _alcove: Control
	var _dark_surface := false
	var _card_bg_col := Color("f4ede0", 0.94)
	var _card_ink := UI.INK
	var _card_muted := UI.MUTED

	func _init(library: Library) -> void:
		_library = library
		name = "UnitInspectCard"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(276, 102)
		visible = false
		modulate.a = 0.0
		var tally_pad := StyleBoxEmpty.new()
		tally_pad.content_margin_left = 12
		tally_pad.content_margin_right = 13
		tally_pad.content_margin_top = 11
		tally_pad.content_margin_bottom = 11
		add_theme_stylebox_override("panel", tally_pad)
		draw.connect(_draw_card_bg)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 10)
		add_child(row)

		# 左侧内凹木雕肖像龛（与左下将棋命札同宗：微凹木槽 + 木质承台 + 柔和落影）
		var alcove := Control.new()
		_alcove = alcove
		alcove.mouse_filter = Control.MOUSE_FILTER_IGNORE
		alcove.custom_minimum_size = Vector2(58, 72)
		alcove.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		alcove.draw.connect(func():
			var s := alcove.size
			var dark_tone := _dark_surface or _team != "red"
			var base_c := Color("1c1510") if dark_tone else Color("cbb48a")
			var floor_c := Color("2e2219", 0.88) if dark_tone else Color("bfa373", 0.85)
			alcove.draw_rect(Rect2(Vector2.ZERO, s), base_c)
			alcove.draw_rect(Rect2(0.0, s.y * 0.68, s.x, s.y * 0.32), floor_c)
			alcove.draw_rect(Rect2(0.0, 0.0, s.x, 2.0), Color(0.08, 0.05, 0.02, 0.42 if dark_tone else 0.28))
			alcove.draw_rect(Rect2(0.0, 0.0, 1.5, s.y), Color(0.08, 0.05, 0.02, 0.28 if dark_tone else 0.18))
			alcove.draw_rect(Rect2(0.0, s.y - 1.0, s.x, 1.0), Color("cfa65e", 0.42) if dark_tone else Color(1.0, 0.96, 0.86, 0.54))
			alcove.draw_rect(Rect2(10.0, s.y - 8.0, s.x - 20.0, 3.0), Color(0.05, 0.03, 0.01, 0.44 if dark_tone else 0.30)))
		row.add_child(alcove)

		_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_actor.position = Vector2(2, 3)
		_actor.size = Vector2(54, 65)
		_actor.focus_idle_camera = true
		_actor.preserve_relative_size = false
		_actor.scale_step = 0.25
		_actor.ground_ratio = 0.90
		_actor.set_motion_enabled(false)
		alcove.add_child(_actor)

		# 右侧角色、血量与属性读数
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 5)
		row.add_child(col)

		var head := HBoxContainer.new()
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_theme_constant_override("separation", UI.Typography.field_gap(13))
		col.add_child(head)

		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_name_label, &"heading")
		_name_label.add_theme_font_size_override("font_size", 13)
		_name_label.add_theme_color_override("font_color", UI.INK)
		head.add_child(_name_label)

		_role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_role_label, &"caption")
		_role_label.add_theme_font_size_override("font_size", 11)
		_role_label.add_theme_color_override("font_color", UI.MUTED)
		_role_label.size_flags_vertical = Control.SIZE_SHRINK_END
		head.add_child(_role_label)
		_level_badge.set_number_size(12)
		_level_badge.set_ink(UI.MUTED)
		_level_badge.hide()
		head.add_child(_level_badge)

		# 竹节刻度血槽 + 等宽数值
		var hp_row := HBoxContainer.new()
		hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hp_row.add_theme_constant_override("separation", 7)
		col.add_child(hp_row)

		_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hp_bar.custom_minimum_size = Vector2(92, 12)
		_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_hp_bar.draw.connect(_draw_hp_bar)
		hp_row.add_child(_hp_bar)

		_hp_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.Typography.apply(_hp_num, &"caption")
		_hp_num.add_theme_font_size_override("font_size", 11)
		_hp_num.add_theme_color_override("font_color", UI.INK)
		hp_row.add_child(_hp_num)

		var stats := HBoxContainer.new()
		stats.name = "CombatStats"
		stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats.add_theme_constant_override("separation", UI.Typography.field_gap(11))
		col.add_child(stats)
		for symbol in ["weapon", "combat/range", "speed"]:
			var entry := HBoxContainer.new()
			entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
			entry.add_theme_constant_override("separation", UI.Typography.inline_gap(11))
			var ic := UI.icon_rect(symbol, 14)
			ic.set_meta("stat_symbol", symbol)
			entry.add_child(ic)
			_stat_icons.append(ic)
			var value := Label.new()
			_style_stat_value(value)
			entry.add_child(value)
			stats.add_child(entry)
			_stat_values.append(value)
		_style_stat_value(_splash_label)
		UI.set_copy(_splash_label, GameText.battle_ui("expedition_hud_widgets.update_unit_4"))
		stats.add_child(_splash_label)

	func _sync_tally_ink() -> void:
		var dark_tone := _dark_surface or _team != "red"
		_card_ink = Color("f6ecd6") if dark_tone else Color("2b1e14")
		_card_muted = Color("c9b698") if dark_tone else Color("634e38")
		_name_label.add_theme_color_override("font_color", _card_ink)
		_role_label.add_theme_color_override("font_color", _card_muted)
		_level_badge.set_ink(_card_muted)
		var stat_col := Color("eadcc2") if dark_tone else Color("3c2d1e")
		for lbl in _stat_values:
			lbl.add_theme_color_override("font_color", stat_col)
		_splash_label.add_theme_color_override("font_color", stat_col)
		var surf := &"dark" if dark_tone else &"light"
		for ic in _stat_icons:
			var sym := String(ic.get_meta("stat_symbol", ""))
			if not sym.is_empty():
				ic.texture = UIIcons.texture_at(sym, 14, surf)
		if _alcove != null:
			_alcove.queue_redraw()

	func set_palette(palette: Dictionary) -> void:
		var dark_ui := bool(palette.get("dark", false))
		var bg_c: Color = Color(palette.get("bg", Color("f4ede0")))
		_dark_surface = dark_ui or bg_c.get_luminance() < 0.35
		_sync_tally_ink()
		queue_redraw()

	func _style_stat_value(label: Label) -> void:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.Typography.apply(label, &"caption")
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", Color("3c2d1e"))

	func _set_stat(index: int, value: String, caption: String) -> void:
		var label := _stat_values[index]
		label.get_parent().visible = not value.is_empty()
		if label.text != value:
			UI.set_copy(label, value)
			label.accessibility_name = "%s %s" % [caption, value]

	func _draw_card_bg() -> void:
		var s := size
		if s.x < 24.0 or s.y < 24.0:
			return
		var is_enemy := _team != "red"
		var dark_tone := _dark_surface or is_enemy
		# 1. 柔和接地投影
		draw_rect(Rect2(3.0, 4.0, s.x - 2.0, s.y - 1.0), Color(0.05, 0.03, 0.01, 0.42 if dark_tone else 0.30))
		# 2. 切角木牌主体 + 木纹 + 立面厚边 + 四角古铜铆钉（共用 Specs 原语）
		var wood_col := Color("2b2022", 0.96) if is_enemy else (Color("2e221a", 0.96) if _dark_surface else Color("dfcaa3", 0.97))
		Specs.draw_chamfer_wood_panel(self, Rect2(Vector2.ZERO, s), wood_col, dark_tone, 3.0, true)
		# 3. 顶部漆眉（首领鎏金 / 我方朱漆 / 敌方暗绯）
		var brow := Color("d6a03b") if _is_boss else (Color("a83b2b") if not is_enemy else Color("9e3228"))
		draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 2.5), brow)
		draw_rect(Rect2(5.0, 2.5, s.x - 10.0, 1.0), Color("cfa65e", 0.44) if dark_tone else Color(1.0, 0.97, 0.88, 0.64))

	func _draw_hp_bar() -> void:
		var w := roundf(_hp_bar.size.x)
		if w < 12.0:
			return
		var h := 7.0
		var y := roundf((_hp_bar.size.y - h) * 0.5)
		# 深胡桃凹槽血道
		_hp_bar.draw_rect(Rect2(0.0, y, w, h), Color("1f1812", 0.88))
		_hp_bar.draw_rect(Rect2(0.0, y + h, w, 1.0), Color(1.0, 0.96, 0.86, 0.24))
		if not _alive:
			return
		var echo_w := roundf(w * _hp_echo)
		var fill_w := clampf(roundf(w * _hp_ratio), 1.0, w)
		if echo_w > fill_w:
			_hp_bar.draw_rect(Rect2(fill_w, y + 1.0, echo_w - fill_w, h - 2.0), Color("ecdab2", 0.90))
		var col: Color
		if _is_boss:
			col = Color("c9422e") if _hp_ratio <= 0.25 else Color("d1983d")
		elif _team == "red":
			col = Color("c75442") if _hp_ratio <= 0.25 else (Color("d6a04a") if _hp_ratio <= 0.50 else Color("5ea676"))
		else:
			col = Color("c2493b")
		_hp_bar.draw_rect(Rect2(0.0, y + 1.0, fill_w, h - 2.0), col)
		_hp_bar.draw_rect(Rect2(0.0, y + 1.0, fill_w, 1.0), col.lightened(0.28))
		# 极细竹节刻度（4 等分微雕竹节）
		for seg in [1, 2, 3]:
			var sx := roundf(w * float(seg) * 0.25)
			_hp_bar.draw_rect(Rect2(sx, y, 1.0, h), Color(0.10, 0.06, 0.03, 0.45))

	func update_unit(unit: Dictionary, display_name: String) -> void:
		var next_vis := str(unit.get("visual", ""))
		var next_team := str(unit.get("team", "red"))
		var next_boss := bool(unit.get("boss", false))
		var hp := maxf(0.0, float(unit.get("hp", 0.0)))
		var max_hp := maxf(1.0, float(unit.get("max_hp", 1.0)))
		var next_ratio := clampf(hp / max_hp, 0.0, 1.0)
		var team_changed := next_team != _team
		var same_unit := (next_vis == _visual_id and not team_changed and _name_label.text == display_name)
		if not same_unit or next_ratio > _hp_ratio:
			_hp_echo = next_ratio
		elif next_ratio < _hp_ratio:
			_hp_echo = lerpf(_hp_echo, next_ratio, 0.22)
		_hp_ratio = next_ratio
		_alive = hp > 0.0
		_team = next_team
		_is_boss = next_boss
		if team_changed:
			_sync_tally_ink()
		if next_vis != _visual_id and not next_vis.is_empty():
			_visual_id = next_vis
			_actor.set_visual(_library, next_vis)
		_actor.modulate = Color.WHITE if _alive else Color(0.56, 0.52, 0.48, 0.65)
		UI.set_copy(_name_label, display_name)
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
				UI.set_copy(_role_label, job)
		elif _is_boss:
			UI.set_copy(_role_label, GameText.battle_ui("expedition_hud_widgets.update_unit.role_label_text"))
		else:
			UI.set_copy(_role_label, GameText.battle_ui("expedition_hud_widgets.update_unit.role_label_text_2") % class_cn)
		UI.set_copy(_hp_num, CopyFormat.ratio(roundi(hp), roundi(max_hp)) if _alive else GameText.battle_ui("expedition_hud_widgets.draw_overlay.hp_txt"))
		var dark_tone := _dark_surface or _team != "red"
		var low_hp_col := Color("f0826c") if dark_tone else UI.SEAL
		_hp_num.add_theme_color_override("font_color", low_hp_col if (not _alive or (_team == "red" and _hp_ratio <= 0.25)) else _card_ink)
		var dmg := float(unit.get("damage", 0.0))
		var rng := float(unit.get("range", 0.0))
		var itv := float(unit.get("attack_interval", 0.0))
		_set_stat(0, str(roundi(dmg)) if dmg > 0.0 else "", Glossary.stat_name("atk"))
		_set_stat(1, "%.1f" % rng if rng > 0.0 else "", Glossary.stat_name("range"))
		_set_stat(2, GameText.battle_ui("expedition_hud_widgets.attack_interval_seconds") % itv if itv > 0.0 else "",
			GameText.battle_ui("expedition_hud_widgets.attack_interval_name"))
		_splash_label.visible = float(unit.get("aoe_radius", 0.0)) > 0.1
		queue_redraw()
		_hp_bar.queue_redraw()
