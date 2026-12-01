extends Control
## Codex 9.0「书斋博物志」全套隐藏式拟物交互层：
## 1. Whisper 淡墨悬停低语（零系统 tooltip_text，1~2 字淡墨微浮）
## 2. 左上角木格行灯（暖夜烛光 ⇄ 窗边日光，像素动态烛火）
## 3. 左下角黄铜放大镜（拾起 / 放下，104px 圆形黄铜镜框内 4× NEAREST 标本近赏 + 拓片暗纹线索）
## 4. 书脊垂坠朱丝书签带（向下轻拉回弹直达本卷推荐条目）
## 5. CodexRubbingOverlay（未录石碑拓片按住轻拭浮现墨粉与淡淡手书线索，1.6s 后复归沉静）

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const DeskArt = preload("res://scripts/views/codex/codex_desk_art.gd")

signal lantern_toggled(lit: bool)
signal loupe_toggled(active: bool)
signal ribbon_pulled()
signal seal_box_pressed()
signal sound_requested(kind: String)

const LENS_SIZE := 104.0
const LENS_RADIUS := 52.0

var lantern_lit := true
var loupe_active := false
var motion_enabled := true
var season_idx := 0
var loupe_pos := Vector2(780.0, 220.0)
var loupe_inspect_fn: Callable = Callable()

var ribbon_pull_px := 0.0
var _ribbon_dragging := false
var _ribbon_drag_start_y := 0.0
var _ribbon_hovered := false

var _lantern_btn: Button
var _loupe_btn: Button
var _ribbon_btn: Button
var _seal_box_btn: Button
var _lantern_hovered := false
var _loupe_hovered := false
var _seal_box_hovered := false
var _seal_dip_t := 0.0
var _lens_glint_t := 0.0
var _flame_elapsed := 0.0

var _lens_root: Control
var _lens_mask: TextureRect
var _lens_content: Control
var _lens_chrome: Control
static var _circle_mask_tex: ImageTexture = null

var _whisper_text := ""
var _whisper_pos := Vector2.ZERO
var _whisper_alpha := 0.0


class CodexRubbingOverlay extends Control:
	signal sound_requested(kind: String)

	var masked := false
	var clue_text := ""
	var motion_enabled := true
	var reveal_level := 0.0
	var _dragging := false
	var _last_emit_ms := -1000
	var _particles: Array = []
	var _burst_pos := Vector2.ZERO

	func _init() -> void:
		name = "RubbingDustOverlay"
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func configure(is_masked: bool, clue: String = "") -> void:
		masked = is_masked
		clue_text = clue.strip_edges()
		reveal_level = 0.0
		_dragging = false
		_particles.clear()
		mouse_filter = Control.MOUSE_FILTER_PASS if masked else Control.MOUSE_FILTER_IGNORE
		visible = masked
		set_process(masked)
		queue_redraw()

	func trigger_rub_burst(local_pos: Vector2, emit_audio := true) -> void:
		if not masked:
			return
		_burst_pos = local_pos
		reveal_level = minf(1.0, reveal_level + 0.45)
		if motion_enabled:
			for i in range(6):
				var ang := float(i) * TAU / 6.0 + randf() * 0.6
				var spd := randf_range(12.0, 34.0)
				_particles.append({
					"pos": local_pos + Vector2(randf_range(-8.0, 8.0), randf_range(-6.0, 6.0)),
					"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 10.0),
					"life": 1.0,
					"size": 2.0 if (i % 2 == 0) else 3.0,
				})
		if emit_audio:
			var now := Time.get_ticks_msec()
			if now - _last_emit_ms >= 150:
				_last_emit_ms = now
				sound_requested.emit("rubbing_dust")
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not masked:
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				_dragging = mb.pressed
				if mb.pressed:
					trigger_rub_burst(mb.position, true)
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			if mm.relative.length() >= 3.0:
				trigger_rub_burst(mm.position, true)

	func _process(delta: float) -> void:
		if not masked:
			set_process(false)
			return
		var dirty := false
		if not _dragging and reveal_level > 0.0:
			reveal_level = maxf(0.0, reveal_level - delta / 1.6)
			dirty = true
		if not _particles.is_empty():
			var kept: Array = []
			for p in _particles:
				p["life"] = float(p["life"]) - delta * 1.35
				if float(p["life"]) > 0.0:
					p["pos"] = Vector2(p["pos"]) + Vector2(p["vel"]) * delta
					p["vel"] = Vector2(p["vel"]) * 0.92 + Vector2(0.0, 8.0) * delta
					kept.append(p)
			_particles = kept
			dirty = true
		if dirty:
			queue_redraw()

	func _draw() -> void:
		if not masked:
			return
		var s := size
		if s.x < 24.0 or s.y < 24.0:
			return
		# Soft stone-rubbing ink mist veil that clears briefly under the user's brush.
		if reveal_level > 0.02:
			var c := _burst_pos if _burst_pos != Vector2.ZERO else s * 0.5
			draw_circle(c, 64.0, Color(0.99, 0.94, 0.82, 0.16 * reveal_level))
			draw_circle(c, 34.0, Color(1.00, 0.96, 0.86, 0.12 * reveal_level))
			if not clue_text.is_empty():
				var f := Typography.CAPTION
				var show_str := clue_text if clue_text.length() <= 22 else clue_text.substr(0, 21) + "…"
				var tw := Typography.text_width(f, show_str, 11)
				var vis_a := smoothstep(0.0, 0.42, reveal_level)
				var bx := 24.0
				var by := 26.0
				var slip_r := Rect2(bx - 10.0, by - 13.0, tw + 20.0, 19.0)
				draw_rect(slip_r, Color("f7efde", 0.94 * vis_a))
				draw_line(Vector2(slip_r.position.x + 3.0, slip_r.position.y), Vector2(slip_r.end.x - 3.0, slip_r.position.y), Color("9a7748", 0.48 * vis_a), 1.0)
				draw_line(Vector2(slip_r.position.x + 3.0, slip_r.end.y), Vector2(slip_r.end.x - 3.0, slip_r.end.y), Color("9a7748", 0.48 * vis_a), 1.0)
				Typography.draw_text(self, f, Vector2(bx, by), show_str, 11, Color("4f361b", 0.98 * vis_a))
		# Drifting ink-rubbing dust specks (2× pixel charcoal & warm ochre dust).
		for i in range(_particles.size()):
			var p: Dictionary = _particles[i]
			var pos: Vector2 = p["pos"]
			var life := clampf(float(p["life"]), 0.0, 1.0)
			var sz := float(p["size"])
			var col := Color("433528", life * 0.58) if (i % 3 != 0) else Color("8c7250", life * 0.46)
			draw_rect(Rect2(roundf(pos.x), roundf(pos.y), sz, sz), col)


static func _get_circle_mask() -> ImageTexture:
	if _circle_mask_tex != null:
		return _circle_mask_tex
	var sz := int(LENS_SIZE)
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := (float(sz) - 1.0) * 0.5
	var r := c - 5.0
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) - c, float(y) - c).length()
			if d <= r:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
	_circle_mask_tex = ImageTexture.create_from_image(img)
	return _circle_mask_tex


func _init() -> void:
	name = "CodexInteractiveLayer"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# 1. Upper-left desk andon lantern hotspot.
	_lantern_btn = _make_hotspot("DeskLanternButton")
	_lantern_btn.mouse_entered.connect(func():
		_lantern_hovered = true
		show_whisper(_lantern_btn.get_global_rect().position + Vector2(52.0, 26.0), GameText.codex_ui("codex_v9.whisper.lantern_off" if lantern_lit else "codex_v9.whisper.lantern_on"))
		queue_redraw()
	)
	_lantern_btn.mouse_exited.connect(func():
		_lantern_hovered = false
		hide_whisper()
		queue_redraw()
	)
	_lantern_btn.pressed.connect(func():
		toggle_lantern(true)
	)
	add_child(_lantern_btn)

	# 2. Lower-left brass magnifying loupe hotspot.
	_loupe_btn = _make_hotspot("DeskLoupeButton")
	_loupe_btn.mouse_entered.connect(func():
		_loupe_hovered = true
		show_whisper(_loupe_btn.get_global_rect().position + Vector2(54.0, 24.0), GameText.codex_ui("codex_v9.whisper.loupe_put" if loupe_active else "codex_v9.whisper.loupe_pick"))
		queue_redraw()
	)
	_loupe_btn.mouse_exited.connect(func():
		_loupe_hovered = false
		hide_whisper()
		queue_redraw()
	)
	_loupe_btn.pressed.connect(func():
		set_loupe_active(not loupe_active, true)
	)
	add_child(_loupe_btn)

	# 3. Spine-bottom pullable silk ribbon hotspot.
	_ribbon_btn = _make_hotspot("SilkRibbonButton")
	_ribbon_btn.mouse_entered.connect(func():
		_ribbon_hovered = true
		show_whisper(_ribbon_btn.get_global_rect().get_center() + Vector2(36.0, 0.0), GameText.codex_ui("codex_v9.whisper.ribbon"))
	)
	_ribbon_btn.mouse_exited.connect(func():
		_ribbon_hovered = false
		hide_whisper()
	)
	_ribbon_btn.gui_input.connect(_on_ribbon_gui_input)
	add_child(_ribbon_btn)

	# 3b. Bottom-right antique celadon vermilion seal-paste box hotspot (钤印).
	_seal_box_btn = _make_hotspot("DeskSealBoxButton")
	_seal_box_btn.mouse_entered.connect(func():
		_seal_box_hovered = true
		show_whisper(_seal_box_btn.get_global_rect().position + Vector2(-24.0, 18.0), GameText.codex_ui("codex_v9.whisper.seal_box"))
		queue_redraw()
	)
	_seal_box_btn.mouse_exited.connect(func():
		_seal_box_hovered = false
		hide_whisper()
		queue_redraw()
	)
	_seal_box_btn.pressed.connect(func():
		trigger_seal_dip(true)
	)
	add_child(_seal_box_btn)

	# 4. Active circular 4× NEAREST brass magnifying loupe overlay.
	_lens_root = Control.new()
	_lens_root.name = "BrassLoupeLens"
	_lens_root.size = Vector2(LENS_SIZE, LENS_SIZE)
	_lens_root.pivot_offset = Vector2(LENS_RADIUS, LENS_RADIUS)
	_lens_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_root.visible = false
	_lens_root.z_index = 20
	add_child(_lens_root)

	_lens_mask = TextureRect.new()
	_lens_mask.name = "LensCircleMask"
	_lens_mask.texture = _get_circle_mask()
	_lens_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lens_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	_lens_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_root.add_child(_lens_mask)

	_lens_content = Control.new()
	_lens_content.name = "LensMagnifiedContent"
	_lens_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lens_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_content.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lens_content.draw.connect(_draw_lens_content)
	_lens_mask.add_child(_lens_content)

	_lens_chrome = Control.new()
	_lens_chrome.name = "LensBrassChrome"
	_lens_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lens_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_chrome.draw.connect(_draw_lens_chrome)
	_lens_root.add_child(_lens_chrome)
	visibility_changed.connect(_sync_process)
	set_process(false)


static func _make_hotspot(node_name: String) -> Button:
	var btn := Button.new()
	btn.name = node_name
	UI.set_copy(btn, "")
	btn.flat = true
	btn.set_meta("ui_custom_feedback", true)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("focus", UI.focus_ring())
	return btn


func get_lantern_button() -> Button:
	return _lantern_btn


func get_loupe_button() -> Button:
	return _loupe_btn


func get_ribbon_button() -> Button:
	return _ribbon_btn


func get_seal_box_button() -> Button:
	return _seal_box_btn


func layout_props(book_rect: Rect2, spine_x: float) -> void:
	var sx := size.x / DeskArt.LOGICAL_W if size.x > 10.0 else 1.0
	var sy := size.y / DeskArt.LOGICAL_H if size.y > 10.0 else 1.0
	_lantern_btn.position = Vector2(DeskArt.LANTERN_RECT.position.x * sx, DeskArt.LANTERN_RECT.position.y * sy)
	_lantern_btn.size = Vector2(DeskArt.LANTERN_RECT.size.x * sx, DeskArt.LANTERN_RECT.size.y * sy)
	_loupe_btn.position = Vector2(DeskArt.LOUPE_RECT.position.x * sx, DeskArt.LOUPE_RECT.position.y * sy)
	_loupe_btn.size = Vector2(DeskArt.LOUPE_RECT.size.x * sx, DeskArt.LOUPE_RECT.size.y * sy)
	_seal_box_btn.position = Vector2(DeskArt.SEAL_BOX_RECT.position.x * sx, DeskArt.SEAL_BOX_RECT.position.y * sy)
	_seal_box_btn.size = Vector2(DeskArt.SEAL_BOX_RECT.size.x * sx, DeskArt.SEAL_BOX_RECT.size.y * sy)
	_ribbon_btn.position = Vector2(spine_x - 18.0, book_rect.end.y - 4.0)
	_ribbon_btn.size = Vector2(36.0, 44.0)
	_sync_process()
	queue_redraw()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	if not enabled:
		_seal_dip_t = 0.0
		_lens_glint_t = 0.0
		_lens_root.scale = Vector2.ONE
	_sync_process()
	queue_redraw()


func set_season(idx: int) -> void:
	var s := posmod(idx, 4)
	if season_idx == s:
		return
	season_idx = s
	queue_redraw()


func _sync_process() -> void:
	var need := is_visible_in_tree() and ((motion_enabled and lantern_lit) or loupe_active)
	set_process(need)


func trigger_seal_dip(emit_audio := true) -> void:
	if emit_audio:
		sound_requested.emit("seal_dip")
	if motion_enabled and is_visible_in_tree():
		_seal_dip_t = 1.0
		var tw := TweenSlots.restart_tween(self, &"seal_dip").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float):
			_seal_dip_t = v
			queue_redraw(), 1.0, 0.0, 0.28)
	seal_box_pressed.emit()
	queue_redraw()


func toggle_lantern(emit_audio := true) -> void:
	lantern_lit = not lantern_lit
	if emit_audio:
		sound_requested.emit("lantern_flick")
	if _lantern_hovered:
		show_whisper(_lantern_btn.get_global_rect().position + Vector2(52.0, 26.0), GameText.codex_ui("codex_v9.whisper.lantern_off" if lantern_lit else "codex_v9.whisper.lantern_on"))
	lantern_toggled.emit(lantern_lit)
	_sync_process()
	queue_redraw()


func set_loupe_active(active: bool, emit_audio := true) -> void:
	if loupe_active == active:
		return
	loupe_active = active
	_lens_root.visible = loupe_active
	if loupe_active:
		var mp := get_local_mouse_position()
		if Rect2(Vector2.ZERO, size).has_point(mp) and mp != Vector2.ZERO:
			loupe_pos = mp
		_position_lens()
		if motion_enabled and is_visible_in_tree():
			_lens_root.scale = Vector2(0.84, 0.84)
			_lens_glint_t = 1.0
			var tw := TweenSlots.restart_tween(_lens_root, &"loupe_pop").set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_lens_root, "scale", Vector2.ONE, 0.16)
			tw.parallel().tween_method(func(v: float):
				_lens_glint_t = v
				_lens_chrome.queue_redraw(), 1.0, 0.0, 0.26)
		else:
			_lens_root.scale = Vector2.ONE
			_lens_glint_t = 0.0
	if emit_audio:
		sound_requested.emit("loupe_pick" if loupe_active else "loupe_put")
	loupe_toggled.emit(loupe_active)
	_sync_process()
	queue_redraw()


func set_loupe_position(local_pos: Vector2) -> void:
	loupe_pos = local_pos
	_position_lens()


func _position_lens() -> void:
	if not loupe_active:
		return
	_lens_root.position = loupe_pos - Vector2(LENS_RADIUS, LENS_RADIUS)
	_lens_content.queue_redraw()
	_lens_chrome.queue_redraw()


func show_whisper(global_pos: Vector2, text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty():
		hide_whisper()
		return
	_whisper_text = clean
	_whisper_pos = global_pos - global_position
	if not motion_enabled or not is_visible_in_tree():
		_whisper_alpha = 1.0
		queue_redraw()
		return
	var tw := TweenSlots.restart_tween(self, &"whisper_fade").set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		_whisper_alpha = v
		queue_redraw(),
		_whisper_alpha, 1.0, 0.14)


func hide_whisper() -> void:
	TweenSlots.kill_tween(self, &"whisper_fade")
	_whisper_alpha = 0.0
	_whisper_text = ""
	queue_redraw()


func _on_ribbon_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_ribbon_dragging = true
				_ribbon_drag_start_y = mb.global_position.y
			elif _ribbon_dragging:
				_ribbon_dragging = false
				var pulled := ribbon_pull_px >= 6.0 or absf(mb.global_position.y - _ribbon_drag_start_y) < 6.0
				_release_ribbon(pulled)
	elif event is InputEventMouseMotion and _ribbon_dragging:
		var mm := event as InputEventMouseMotion
		ribbon_pull_px = clampf(mm.global_position.y - _ribbon_drag_start_y, 0.0, 22.0)


func trigger_ribbon_pull(emit_audio := true) -> void:
	ribbon_pull_px = 14.0
	_release_ribbon(true, emit_audio)


func _release_ribbon(fire_jump: bool, emit_audio := true) -> void:
	if motion_enabled and is_visible_in_tree():
		var tw := TweenSlots.restart_tween(self, &"ribbon_snap").set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): ribbon_pull_px = v, ribbon_pull_px, 0.0, 0.34)
	else:
		ribbon_pull_px = 0.0
	if fire_jump:
		if emit_audio:
			sound_requested.emit("ribbon_pull")
		ribbon_pulled.emit()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not loupe_active:
		return
	if event is InputEventMouseMotion:
		loupe_pos = get_local_mouse_position()
		_position_lens()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			set_loupe_active(false, true)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if motion_enabled:
		_flame_elapsed += delta
		if lantern_lit:
			queue_redraw()
	if loupe_active:
		_lens_content.queue_redraw()


func _draw() -> void:
	# 1. Animated pixel candle flame inside upper-left andon desk lantern.
	var lr := _lantern_btn.get_rect()
	if lr.size.x > 10.0 and lr.size.y > 10.0:
		var cx := roundf(lr.position.x + lr.size.x * 0.45)
		var cy := roundf(lr.position.y + lr.size.y * 0.48)
		if lantern_lit:
			var sway := sin(_flame_elapsed * 4.8) * 1.4 if motion_enabled else 0.0
			var pulse := 0.92 + 0.08 * sin(_flame_elapsed * 7.2) if motion_enabled else 1.0
			var hover_boost := 1.15 if _lantern_hovered else 1.0
			# Warm shoji inner glow.
			draw_circle(Vector2(cx, cy), 17.0 * pulse * hover_boost, Color(1.0, 0.78, 0.34, 0.28))
			draw_circle(Vector2(cx, cy), 9.0 * pulse, Color(1.0, 0.91, 0.56, 0.44))
			# 2× pixel flame core.
			draw_rect(Rect2(roundf(cx - 2.0 + sway * 0.4), roundf(cy - 6.0), 4.0, 8.0), Color("ffcf68", 0.95))
			draw_rect(Rect2(roundf(cx - 1.0 + sway * 0.7), roundf(cy - 8.0), 2.0, 4.0), Color("fff6d2", 0.96))
			draw_rect(Rect2(roundf(cx - 1.0), roundf(cy + 2.0), 2.0, 4.0), Color("533622", 0.90))
		else:
			# Dim cool unlit rice-paper shadow inside chamber when lantern is off.
			draw_rect(Rect2(lr.position.x + 8.0, lr.position.y + 14.0, lr.size.x - 16.0, lr.size.y - 30.0), Color(0.10, 0.12, 0.16, 0.36))

	# 2. Resting 2× brass magnifying loupe on lower-left leather desk mat (hidden while picked up).
	if not loupe_active:
		var pr := _loupe_btn.get_rect()
		if pr.size.x > 10.0 and pr.size.y > 10.0:
			var lift := -2.5 if _loupe_hovered else 0.0
			var tex := DeskArt.get_resting_loupe_texture()
			draw_texture_rect(tex, Rect2(Vector2(roundf(pr.position.x), roundf(pr.position.y + lift)), Vector2(46.0, 112.0)), false)

	# 2b. Seasonal walnut still-life token resting on right desk margin (2× NEAREST).
	var sx := size.x / DeskArt.LOGICAL_W if size.x > 10.0 else 1.0
	var sy := size.y / DeskArt.LOGICAL_H if size.y > 10.0 else 1.0
	var st_tex := DeskArt.get_season_token_texture(season_idx)
	if st_tex != null:
		var tr := Rect2(
			roundf(DeskArt.SEASON_TOKEN_RECT.position.x * sx),
			roundf(DeskArt.SEASON_TOKEN_RECT.position.y * sy),
			roundf(DeskArt.SEASON_TOKEN_RECT.size.x * sx),
			roundf(DeskArt.SEASON_TOKEN_RECT.size.y * sy)
		)
		draw_texture_rect(st_tex, tr, false)

	# 2c. Subtle hover shimmer & vermilion dip pulse on bottom-right porcelain seal box.
	var sr := _seal_box_btn.get_rect()
	if sr.size.x > 10.0 and (_seal_box_hovered or _seal_dip_t > 0.02):
		var sc := Vector2(sr.position.x + sr.size.x * 0.54, sr.position.y + sr.size.y * 0.54)
		if _seal_box_hovered:
			draw_arc(sc, 21.0, 0.0, TAU, 24, Color("e6c87d", 0.36), 1.5, true)
		if _seal_dip_t > 0.02:
			draw_circle(sc, 16.0 + (1.0 - _seal_dip_t) * 8.0, Color("b84432", 0.24 * _seal_dip_t))

	# 3. Whisper-soft 1–2 char calligraphy ink label (never OS gray tooltip!).
	if _whisper_alpha > 0.02 and not _whisper_text.is_empty():
		var f := Typography.CAPTION
		var tw := Typography.text_width(f, _whisper_text, 11)
		var wx := clampf(roundf(_whisper_pos.x - tw * 0.5), 8.0, maxf(8.0, size.x - tw - 12.0))
		var wy := clampf(roundf(_whisper_pos.y), 16.0, maxf(16.0, size.y - 10.0))
		var bg_rect := Rect2(wx - 6.0, wy - 12.0, tw + 12.0, 17.0)
		draw_rect(bg_rect, Color("f6eedc", 0.88 * _whisper_alpha))
		Typography.draw_text(self, f, Vector2(wx, wy), _whisper_text, 11, Color("3b2e22", 0.92 * _whisper_alpha))


func _draw_lens_content() -> void:
	if not loupe_active:
		return
	var bg := Color("f3ead7")
	var info := {}
	if loupe_inspect_fn.is_valid():
		var res = loupe_inspect_fn.call(loupe_pos)
		if res is Dictionary:
			info = res
	if info.has("bg_color") and info["bg_color"] is Color:
		bg = info["bg_color"]
	_lens_content.draw_rect(Rect2(Vector2.ZERO, Vector2(LENS_SIZE, LENS_SIZE)), bg)

	# Draw 4× NEAREST magnified specimen texture when cursor hovers over an inspectable stage.
	if info.has("texture") and info["texture"] is Texture2D:
		var tex: Texture2D = info["texture"]
		var region: Rect2 = info.get("region", Rect2(Vector2.ZERO, tex.get_size()))
		if region.size.x > 0.5 and region.size.y > 0.5:
			var stage_rect: Rect2 = info.get("stage_rect", Rect2(loupe_pos - Vector2(60, 60), Vector2(120, 120)))
			var rel := (loupe_pos - stage_rect.get_center())
			var zoom := float(info.get("zoom", 4.0))
			var draw_sz := region.size * zoom
			var center := Vector2(LENS_RADIUS, LENS_RADIUS) - rel * 1.45
			var dst := Rect2(center - draw_sz * 0.5, draw_sz)
			var mod: Color = info.get("modulate", Color.WHITE)
			if bool(info.get("flip_h", false)):
				dst.position.x += dst.size.x
				dst.size.x = -dst.size.x
			_lens_content.draw_texture_rect_region(tex, dst, region, mod)
	else:
		# Subtle magnified washi paper fiber lines when scanning text or blank paper.
		for i in range(6):
			var y := 14.0 + float(i) * 14.0
			_lens_content.draw_line(Vector2(10.0, y), Vector2(LENS_SIZE - 10.0, y), Color(0.54, 0.45, 0.34, 0.14), 1.0)

	# Subtle golden-ink secret hint inside lower lens arc when inspecting an unseen rubbing!
	var clue := String(info.get("clue", "")).strip_edges()
	if not clue.is_empty():
		var f := Typography.CAPTION
		var s := clue if clue.length() <= 9 else clue.substr(0, 8) + "…"
		var tw := Typography.text_width(f, s, 11)
		var cx := roundf((LENS_SIZE - tw) * 0.5)
		_lens_content.draw_rect(Rect2(cx - 5.0, LENS_SIZE - 27.0, tw + 10.0, 15.0), Color("282018", 0.76))
		Typography.draw_text(_lens_content, f, Vector2(cx, LENS_SIZE - 16.0), s, 11, Color("ebd08e", 0.96))


func _draw_lens_chrome() -> void:
	if not loupe_active:
		return
	var c := Vector2(LENS_RADIUS, LENS_RADIUS)
	# Soft drop shadow cast by the elevated brass magnifying glass onto the open folio.
	_lens_chrome.draw_arc(c + Vector2(3.0, 4.0), LENS_RADIUS - 3.5, 0.0, TAU, 36, Color(0.05, 0.03, 0.01, 0.34), 7.0, true)
	# Turned rosewood handle extending diagonally toward lower-right.
	var h0 := c + Vector2(34.0, 34.0)
	var h1 := c + Vector2(72.0, 72.0)
	_lens_chrome.draw_line(h0 + Vector2(3.0, 4.0), h1 + Vector2(3.0, 4.0), Color(0.05, 0.03, 0.01, 0.32), 11.0, true)
	_lens_chrome.draw_line(h0, h1, Color("4b271a"), 9.5, true)
	_lens_chrome.draw_line(h0 + Vector2(-1.5, 1.5), h1 + Vector2(-1.5, 1.5), Color("703d27"), 3.0, true)
	# Brass ferrule collar connecting ring & handle.
	_lens_chrome.draw_line(h0 - Vector2(2.0, 2.0), h0 + Vector2(8.0, 8.0), Color("c9a45c"), 10.5, true)
	# Antique brushed brass circular bezel + inner dark bevel + glass specular crescent.
	_lens_chrome.draw_arc(c, LENS_RADIUS - 3.0, 0.0, TAU, 40, Color("7e5f2c"), 6.0, true)
	_lens_chrome.draw_arc(c, LENS_RADIUS - 3.5, 0.0, TAU, 40, Color("c9a45c"), 3.5, true)
	_lens_chrome.draw_arc(c, LENS_RADIUS - 4.0, PI * 0.92, PI * 1.65, 24, Color("f0d893", 0.85), 2.0, true)
	_lens_chrome.draw_arc(c, LENS_RADIUS - 7.0, 0.0, TAU, 36, Color(0.14, 0.10, 0.06, 0.42), 1.5, true)
	_lens_chrome.draw_arc(c, LENS_RADIUS - 12.0, PI * 1.08, PI * 1.46, 16, Color(1.0, 0.99, 0.95, 0.46), 2.2, true)
	if _lens_glint_t > 0.02:
		var gx := lerpf(16.0, LENS_SIZE - 16.0, 1.0 - _lens_glint_t)
		_lens_chrome.draw_line(Vector2(gx - 12.0, 20.0), Vector2(gx + 12.0, LENS_SIZE - 20.0), Color(1.0, 0.98, 0.90, 0.34 * sin(PI * _lens_glint_t)), 6.0, true)


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_circle_mask_tex = null
