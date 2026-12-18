class_name CampCompanionBadge
extends Control
## Main Dock top-bar companion medallion (22x22 pixel avatar + optional sky-ink name on wide screens).
## Shows married Spouse (crimson-gold red-knot rim + gift-ready gold dot) or highest-bond confidant (Lv.3+).
## Silent at rest; triggers restrained smoky-ink highlight whispers on rare fish, victory, weather shift, or late night.

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const NpcSprites = preload("res://scripts/views/camp/neighbors/camp_npc_sprites.gd")
const GameText = preload("res://scripts/contracts/game_text.gd")

signal clicked
signal hover_entered
signal hover_exited

var npc_id := ""
var npc_name := ""
var is_spouse := false
var spouse_gift_ready := false
var bond_level := 0
var has_gift_fish := false
var best_fish_id := ""
var compact_only := false
var motion_enabled := true
var suppress_whisper := false

var _hovered := false
var _elapsed := 0.0
var _blink_timer := 3.6
var _blink_open := true
var _react_timer := 0.0
var _whisper_text := ""
var _whisper_life := 0.0
var _whisper_dur := 3.4
var _hearts: Array[Dictionary] = []
var _last_weather := -1
var _last_night_day := -1


func _ready() -> void:
	name = "CompanionBadge"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = false
	mouse_entered.connect(func():
		_hovered = true
		hover_entered.emit()
		queue_redraw())
	mouse_exited.connect(func():
		_hovered = false
		hover_exited.emit()
		queue_redraw())
	set_meta("camp_fx_motion", true)
	MotionGuard.bind(self, _sync_process)


func _needs_process() -> bool:
	return has_companion() and (motion_enabled or _react_timer > 0.0 or not _whisper_text.is_empty() or not _hearts.is_empty())


func _sync_process() -> void:
	MotionGuard.sync(self, _needs_process())


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_blink_open = true
		_hearts.clear()
	_sync_process()
	queue_redraw()


func apply_state(info: Dictionary) -> void:
	var next_id := String(info.get("npc_id", ""))
	if next_id != npc_id:
		_whisper_text = ""
		_whisper_life = 0.0
		_react_timer = 0.0
		_hearts.clear()
	npc_id = next_id
	npc_name = String(info.get("npc_name", ""))
	is_spouse = bool(info.get("is_spouse", false))
	spouse_gift_ready = bool(info.get("spouse_gift_ready", false))
	bond_level = int(info.get("bond_level", 0))
	has_gift_fish = bool(info.get("has_gift_fish", false))
	best_fish_id = String(info.get("best_fish_id", ""))
	accessibility_name = ("%s %s" % [GameText.camp_ui("camp_companion.ribbon.visit"), npc_name]).strip_edges()
	_sync_process()
	queue_redraw()


func has_companion() -> bool:
	return not npc_id.is_empty()


func preferred_width() -> float:
	if compact_only or npc_name.is_empty():
		return 22.0
	var font := ThemeDB.fallback_font
	var tw := ceilf(UI.Typography.text_width(font, npc_name, 12)) if font != null else 28.0
	return clampf(22.0 + tw + 6.0, 48.0, 92.0)


func show_whisper(text: String, heart := false, duration := 3.4) -> void:
	var cleaned := text.strip_edges()
	if cleaned.is_empty() or not has_companion():
		return
	_whisper_text = cleaned
	_whisper_life = 0.0
	_whisper_dur = maxf(1.5, duration)
	if heart:
		trigger_reaction()
	_sync_process()
	queue_redraw()


func trigger_reaction() -> void:
	_react_timer = 1.25
	if not motion_enabled:
		_sync_process()
		queue_redraw()
		return
	for i in 3:
		_hearts.append({
			"x": 11.0 + float(i - 1) * 5.0,
			"y": 4.0 - float(i % 2) * 2.0,
			"vy": -14.0 - float(i) * 3.0,
			"life": 0.0,
			"max_life": 0.95 + float(i) * 0.14,
		})
	_sync_process()
	queue_redraw()


func on_environment_tick(day: int, weather_id: int, minute: float) -> void:
	if not has_companion() or not visible:
		_last_weather = weather_id
		return
	if _last_weather >= 0 and weather_id != _last_weather:
		# Highlight weather shifts (clear <-> rain/snow/storm) with a gentle whisper.
		var was_precip := _last_weather in [2, 4, 5, 7, 8, 9, 10, 11, 14, 15, 16, 17, 20, 21, 22, 23, 24, 26]
		var now_precip := weather_id in [2, 4, 5, 7, 8, 9, 10, 11, 14, 15, 16, 17, 20, 21, 22, 23, 24, 26]
		if was_precip != now_precip:
			show_whisper(GameText.camp_ui("camp_companion.whisper.spouse_weather" if is_spouse else "camp_companion.whisper.friend_weather"), false, 3.2)
	_last_weather = weather_id
	var m := fposmod(minute, 1440.0)
	if (m >= 1380.0 or m < 180.0) and _last_night_day != day:
		_last_night_day = day
		if _whisper_text.is_empty():
			show_whisper(GameText.camp_ui("camp_companion.whisper.spouse_night" if is_spouse else "camp_companion.whisper.friend_night"), is_spouse, 3.4)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			clicked.emit()
			accept_event()


func _process(delta: float) -> void:
	if not MotionGuard.visible(self) or not _needs_process():
		set_process(false)
		return
	var dt := minf(delta, 0.05)
	if motion_enabled:
		_elapsed += dt
	var dirty := false
	if motion_enabled:
		_blink_timer -= dt
		if _blink_timer <= 0.0:
			_blink_open = not _blink_open
			_blink_timer = 0.14 if not _blink_open else (3.6 + fmod(_elapsed * 1.7, 2.2))
			dirty = true
	if _react_timer > 0.0:
		_react_timer = maxf(0.0, _react_timer - dt)
		dirty = true
	if not _whisper_text.is_empty():
		_whisper_life += dt
		if _whisper_life >= _whisper_dur:
			_whisper_text = ""
			_whisper_life = 0.0
		dirty = true
	for i in range(_hearts.size() - 1, -1, -1):
		dirty = true
		var h: Dictionary = _hearts[i]
		h["life"] = float(h.life) + dt
		h["y"] = float(h.y) + float(h.vy) * dt
		if float(h.life) >= float(h.max_life):
			_hearts.remove_at(i)
	if is_spouse and spouse_gift_ready and motion_enabled and fmod(_elapsed, 0.25) < dt:
		dirty = true
	if dirty:
		queue_redraw()
	if not _needs_process():
		set_process(false)


func _draw() -> void:
	if not has_companion():
		return
	var h := size.y
	if _hovered:
		draw_rect(Rect2(0.0, 0.0, size.x, h), Color(0.07, 0.065, 0.06, 0.34))
		draw_rect(Rect2(4.0, h - 1.5, size.x - 8.0, 1.5), Color("e8b95a" if is_spouse else "9dc4b2", 0.68))

	# Frameless 16x16 transparent pixel bust aligned to the exact topbar icon baseline (zero boxy frame!)
	var px := 3.0 if not compact_only else floorf((size.x - 16.0) * 0.5)
	var py := floorf((h - 16.0) * 0.5)

	var pose := "react" if _react_timer > 0.0 else ("blink" if not _blink_open else "idle_0")
	var tex := NpcSprites.get_texture(npc_id, pose)
	if tex != null:
		var tw := float(tex.get_width())
		var th := float(tex.get_height())
		var src_y := 3.0 if th <= 28.0 else 1.0
		var src := Rect2(maxf(0.0, (tw - 18.0) * 0.5), src_y, minf(18.0, tw), minf(18.0, th - src_y))
		# Soft 1px ink silhouette offset so transparent pixel hair/ribbon stays crisp on bright daylight sky
		draw_texture_rect_region(tex, Rect2(px, py + 1.0, 16.0, 16.0), src, Color(0.04, 0.03, 0.02, 0.42))
		draw_texture_rect_region(tex, Rect2(px, py, 16.0, 16.0), src)

	# Tiny 3x3 crimson-gold red-knot pixel accent tucked at lower-right when married
	if is_spouse:
		draw_rect(Rect2(px + 13.0, py + 13.0, 3.0, 3.0), Color("c93e30"))
		draw_rect(Rect2(px + 14.0, py + 14.0, 1.0, 1.0), Color("fae08c"))

	# Gentle gold pip when daily spouse handmade gift is ready to claim
	if is_spouse and spouse_gift_ready:
		var pulse := 0.72 + 0.28 * sin(_elapsed * 4.2) if motion_enabled else 1.0
		draw_circle(Vector2(px + 15.5, py + 1.0), 2.8, Color(0.98, 0.80, 0.36, 0.34 * pulse))
		draw_circle(Vector2(px + 15.5, py + 1.0), 1.6, Color("ffe382"))

	# Optional sky-ink companion name matching topbar 12px typography (collapses cleanly at 800px)
	if not compact_only and not npc_name.is_empty():
		var font := ThemeDB.fallback_font
		if font != null:
			var font_sz := 12
			var ty := roundf((h - font.get_height(font_sz)) * 0.5 + font.get_ascent(font_sz))
			UI.Typography.draw_text(self, font, Vector2(px + 20.0, ty + 1.0), npc_name, font_sz, Color(0.04, 0.03, 0.02, 0.72))
			UI.Typography.draw_text(self, font, Vector2(px + 20.0, ty), npc_name, font_sz, Color("ffe9c2") if is_spouse else UI.SKY_INK)

	# Tiny rising pixel hearts on pat / gift / joyful highlight
	for h_item: Dictionary in _hearts:
		var u := clampf(float(h_item.life) / maxf(0.1, float(h_item.max_life)), 0.0, 1.0)
		var ha := 1.0 - smoothstep(0.6, 1.0, u)
		var hx := roundf(float(h_item.x))
		var hy := roundf(float(h_item.y))
		var hc := Color(1.0, 0.62, 0.70, ha)
		draw_rect(Rect2(hx - 1.5, hy, 1.5, 1.5), hc)
		draw_rect(Rect2(hx + 0.5, hy, 1.5, 1.5), hc)
		draw_rect(Rect2(hx - 1.0, hy + 1.5, 2.5, 1.5), hc)
		draw_rect(Rect2(hx - 0.5, hy + 3.0, 1.5, 1.0), hc)

	# Restrained borderless smoky-ink highlight whisper below medallion (silent at rest)
	if not _whisper_text.is_empty() and not suppress_whisper:
		var font := ThemeDB.fallback_font
		if font != null:
			var a := 1.0
			if _whisper_life < 0.20:
				a = _whisper_life / 0.20
			elif _whisper_life > _whisper_dur - 0.55:
				a = clampf((_whisper_dur - _whisper_life) / 0.55, 0.0, 1.0)
			var fsz := 10
			var tw := ceilf(UI.Typography.text_width(font, _whisper_text, fsz))
			var bw := tw + 14.0
			var bh := 17.0
			var parent_w := (get_parent() as Control).size.x if get_parent() is Control else 1280.0
			var bx := clampf(roundf(size.x * 0.5 - bw * 0.5), 6.0 - position.x, maxf(6.0 - position.x, parent_w - position.x - bw - 6.0))
			var by := h + 3.0
			draw_rect(Rect2(bx, by, bw, bh), Color(0.08, 0.07, 0.06, 0.84 * a))
			draw_rect(Rect2(bx, by + 2.0, 2.0, bh - 4.0), Color("e8b95a" if is_spouse else "98b5a6", 0.92 * a))
			var ty := by + roundf((bh - font.get_height(fsz)) * 0.5 + font.get_ascent(fsz))
			UI.Typography.draw_text(self, font, Vector2(bx + 7.0, ty), _whisper_text, fsz, Color(UI.SKY_INK.r, UI.SKY_INK.g, UI.SKY_INK.b, a))
