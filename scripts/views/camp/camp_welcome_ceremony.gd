@tool
extends Control
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
## Non-blocking Courtyard Entrance Ceremony ("新邻入营帖") triggered the first time the player
## returns to 本阵 Courtyard after upgrading camp to Lv.6 / Lv.12 / Lv.21 / Lv.30.
## - Newly unlocked 28x36 2x-NEAREST NPCs march smoothly in from the left stone path into a warm arc
## - Staggered bowed greetings, floating golden blossoms/confetti, & bottom Echizen Washi Welcome Card
## - Zero outer wireframe borders, fully clickable newcomer visits, Esc/click-away dismiss, respects motion_enabled

signal welcome_acknowledged(tier: int)
signal newcomer_visit_requested(npc_id: String, tier: int)

const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const NpcPortrait = preload("res://scripts/views/camp/camp_npc_portrait.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const WASHI_TEX = preload("res://assets/ui/samurai/textures/washi_paper.png")

const WOOD_DEEP := Color("2b1c12f4")
const WOOD_TOP := Color("493020")
const WASHI_BG := Color("f6eedbf8")
const INK := Color("34291f")
const MUTED := Color("6e5d4a")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("fae294")
const VERMILION := Color("b03f2c")

const ACK_FONT_SIZE := 11
const ACK_PADDING := 8.0

static var INTRO_LINES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/camp_ui.json").data["camp_welcome_ceremony.intro_lines"])

var is_active := false
var active_tier := 0
var motion_enabled := true
var elapsed := 0.0
var _env_context: Dictionary = {}
var _newcomers: Array[Dictionary] = [] # {npc_id, name, title, venue_name, start_x, target_x, y, arrive_t, reacted, portrait, card_rect}
var _particles: Array[Dictionary] = []
var _hovered_idx := -1
var _dismiss_rect := Rect2()
var _card_rect := Rect2()
var _dismiss_hovered := false
var _actors_host: Control
var _overlay: Control
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	MotionGuard.bind(self, _sync_process, false)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false
	_rng.seed = 20261201

	_actors_host = Control.new()
	_actors_host.name = "WelcomeActorsHost"
	_actors_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_actors_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_actors_host)

	_overlay = Control.new()
	_overlay.name = "WelcomeOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	resized.connect(_layout_ceremony)
	set_process(false)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	for n in _newcomers:
		var p: NpcPortrait = n.portrait
		if is_instance_valid(p):
			p.set_motion_enabled(enabled)
	if is_active and not enabled:
		elapsed = 3.2
		_particles.clear()
		_layout_ceremony()
	_sync_process()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func start_ceremony(tier: int, _snapshot: Dictionary = {}, env: Dictionary = {}) -> void:
	if tier <= 1:
		return
	var rows := CampNpcs.tier_unlocked_npcs(tier)
	if rows.is_empty():
		return
	_clear_actors()
	active_tier = tier
	is_active = true
	_env_context = env.duplicate()
	elapsed = 0.0 if motion_enabled else 3.2
	_hovered_idx = -1
	_dismiss_hovered = false
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

	var occ := String(_env_context.get("occasion", ""))
	var count := rows.size()
	for i in range(count):
		var meta: Dictionary = rows[i]
		var nid := String(meta.get("id", ""))
		var home_v := CampNpcs.home_venue_of(nid)
		var v_label := Glossary.camp_venue_name(home_v)
		var portrait := NpcPortrait.new()
		portrait.name = "WelcomeNpc_" + nid
		portrait.configure(nid, false, 2.0)
		portrait.set_motion_enabled(motion_enabled)
		portrait.set_occasion(occ)
		portrait.set_facing(1)
		_actors_host.add_child(portrait)

		var frac := (float(i) + 0.5) / float(maxi(1, count))
		var target_nx := lerpf(0.22, 0.78, frac)
		var target_ny := 0.725 if (i == 0 or i == count - 1) else 0.742
		_newcomers.append({
			"npc_id": nid,
			"name": String(meta.get("name", nid)),
			"title": String(meta.get("title", GameText.camp_ui("camp_welcome_ceremony.start_ceremony"))),
			"venue_name": v_label,
			"line": String(INTRO_LINES[i % INTRO_LINES.size()]),
			"target_nx": target_nx,
			"target_ny": target_ny,
			"arrive_t": 0.90 + float(i) * 0.24,
			"reacted": not motion_enabled,
			"portrait": portrait,
			"card_rect": Rect2(),
		})

	_particles.clear()
	if motion_enabled:
		for i in range(28):
			_particles.append({
				"x": _rng.randf_range(0.14, 0.86),
				"y": _rng.randf_range(0.18, 0.66),
				"vx": _rng.randf_range(-12.0, 22.0),
				"vy": _rng.randf_range(16.0, 38.0),
				"col": [GOLD_HI, Color("f4b8c8"), Color("fdf6e3"), Color("f5bd60")][i % 4],
				"size": 4.0 if i % 3 == 0 else 3.0,
				"phase": _rng.randf_range(0.0, TAU),
			})

	_layout_ceremony()
	_sync_process()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func dismiss_ceremony(emit_ack := true) -> void:
	if not is_active:
		return
	var tier_done := active_tier
	is_active = false
	active_tier = 0
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_particles.clear()
	_clear_actors()
	_sync_process()
	if emit_ack and tier_done > 1:
		welcome_acknowledged.emit(tier_done)


func handle_escape() -> bool:
	if is_active:
		dismiss_ceremony(true)
		return true
	return false


func _clear_actors() -> void:
	for n in _newcomers:
		var p: NpcPortrait = n.portrait
		if is_instance_valid(p):
			p.queue_free()
	_newcomers.clear()


func _sync_process() -> void:
	MotionGuard.sync(self, is_active and motion_enabled and not Engine.is_editor_hint())


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	elapsed += dt
	for n in _newcomers:
		if not bool(n.reacted) and elapsed >= float(n.arrive_t):
			n.reacted = true
			var p: NpcPortrait = n.portrait
			if is_instance_valid(p):
				p.trigger_reaction(true)
	var w := maxf(1.0, size.x)
	var h := maxf(1.0, size.y)
	for pt in _particles:
		pt["x"] = fposmod(float(pt["x"]) + (float(pt["vx"]) + sin(elapsed * 2.4 + float(pt["phase"])) * 10.0) * dt / w, 1.0)
		pt["y"] = fposmod(float(pt["y"]) + float(pt["vy"]) * dt / h, 0.82)
	_layout_ceremony()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _actor_foot(n: Dictionary) -> Vector2:
	var w := size.x if size.x > 40.0 else 1120.0
	var h := size.y if size.y > 40.0 else 700.0
	var target_x := float(n.target_nx) * w
	var start_x := -44.0
	var arrive_t := maxf(0.25, float(n.arrive_t))
	var walk_frac := clampf(elapsed / arrive_t, 0.0, 1.0) if motion_enabled else 1.0
	var ease_t := 1.0 - pow(1.0 - walk_frac, 3.0)
	var fx := floorf(lerpf(start_x, target_x, ease_t) / 2.0) * 2.0
	var hop := 0.0
	if motion_enabled and walk_frac < 1.0:
		hop = absf(sin(walk_frac * PI * 6.0)) * 4.0
	var fy := floorf((float(n.target_ny) * h - hop) / 2.0) * 2.0
	return Vector2(fx, fy)


func _layout_ceremony() -> void:
	if not is_active or size.x < 40.0 or size.y < 40.0:
		return
	var w := size.x
	var h := size.y
	for n in _newcomers:
		var foot := _actor_foot(n)
		var p: NpcPortrait = n.portrait
		if is_instance_valid(p):
			p.position = Vector2(foot.x - 32.0, foot.y - 70.0)
			p.size = Vector2(64.0, 76.0)
			p.set_facing(1)

	# Bottom Echizen Washi Welcome Card ("新邻入营帖")
	var cw := minf(780.0, w - 64.0)
	var ch := 124.0
	var card_slide := 0.0
	if motion_enabled:
		var ct := clampf((elapsed - 0.15) / 0.45, 0.0, 1.0)
		card_slide = pow(1.0 - ct, 3.0) * 34.0
	_card_rect = Rect2(floorf((w - cw) * 0.5), floorf(h - ch - 18.0 + card_slide), cw, ch)
	var ack_text := String(CopyCatalog.CAMP["welcome_ack"])
	var ack_width := ceilf(Typography.CAPTION.get_string_size(ack_text, HORIZONTAL_ALIGNMENT_LEFT, -1, ACK_FONT_SIZE).x) + ACK_PADDING * 2.0
	_dismiss_rect = Rect2(_card_rect.end.x - 14.0 - ack_width, _card_rect.position.y + 9.0, ack_width, 22.0)

	var count := maxi(1, _newcomers.size())
	var gap := 10.0
	var inner_w := _card_rect.size.x - 28.0
	var slip_w := floorf((inner_w - gap * float(count - 1)) / float(count))
	var slip_y := _card_rect.position.y + 48.0
	var slip_h := 62.0
	for i in range(_newcomers.size()):
		_newcomers[i]["card_rect"] = Rect2(_card_rect.position.x + 14.0 + float(i) * (slip_w + gap), slip_y, slip_w, slip_h)


func _gui_input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventMouseMotion:
		var pos: Vector2 = event.position
		var next_hov := -1
		for i in range(_newcomers.size()):
			if (_newcomers[i].card_rect as Rect2).has_point(pos):
				next_hov = i
				break
		var next_dis := _dismiss_rect.has_point(pos)
		if next_hov != _hovered_idx or next_dis != _dismiss_hovered:
			_hovered_idx = next_hov
			_dismiss_hovered = next_dis
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (next_hov >= 0 or next_dis) else Control.CURSOR_ARROW
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var pos: Vector2 = mb.position
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dismiss_ceremony(true)
			accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if _dismiss_rect.has_point(pos):
				dismiss_ceremony(true)
				accept_event()
				return
			for i in range(_newcomers.size()):
				if (_newcomers[i].card_rect as Rect2).has_point(pos):
					var nid := String(_newcomers[i].npc_id)
					var t := active_tier
					dismiss_ceremony(true)
					newcomer_visit_requested.emit(nid, t)
					accept_event()
					return
			if not _card_rect.has_point(pos) and (not motion_enabled or elapsed >= 0.45):
				dismiss_ceremony(true)
				accept_event()
				return
		accept_event()


func _draw_overlay() -> void:
	if not is_active or size.x < 40.0 or size.y < 40.0:
		return
	var ov := _overlay
	var font := Typography.CAPTION
	var hfont := Typography.HEADING

	# Subtle warm twilight/dawn celebration vignette at bottom so newcomers & washi scroll pop with depth
	ov.draw_rect(Rect2(0.0, size.y * 0.62, size.x, size.y * 0.38), Color(0.08, 0.05, 0.02, 0.28))

	# Celebration blossoms & gold pixel confetti drifting overhead
	for pt in _particles:
		var px := floorf(float(pt["x"]) * size.x)
		var py := floorf(float(pt["y"]) * size.y)
		var sz := float(pt["size"])
		var col: Color = pt["col"]
		ov.draw_rect(Rect2(px, py, sz, sz), col)

	# Grounded golden arrival halos + staggered washi intro speech bubbles above arriving newcomers
	for i in range(_newcomers.size()):
		var n: Dictionary = _newcomers[i]
		var foot := _actor_foot(n)
		var arrived := not motion_enabled or elapsed >= float(n.arrive_t)
		ov.draw_rect(Rect2(foot.x - 16.0, foot.y - 2.0, 32.0, 4.0), Color(0.06, 0.03, 0.01, 0.30))
		if arrived:
			var pulse := 0.5 + 0.5 * sin(elapsed * 3.5 + float(i)) if motion_enabled else 0.75
			ov.draw_circle(foot + Vector2(0.0, -4.0), 22.0 + pulse * 4.0, Color(0.98, 0.84, 0.44, 0.24 * pulse))
			# Crisp 1-line Echizen washi greeting slip above head (staggered gracefully!)
			if font != null:
				var line := String(n.line)
				var tw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				var bw := tw + 20.0
				var bh := 22.0
				var bx := clampf(floorf(foot.x - bw * 0.5), 14.0, maxf(14.0, size.x - bw - 14.0))
				var by := floorf(foot.y - (84.0 if i % 2 == 0 else 112.0))
				ov.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.06, 0.03, 0.02, 0.24))
				ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), WASHI_BG)
				ov.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), WASHI_BG)
				ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, 1.5), GOLD_HI)
				ov.draw_rect(Rect2(foot.x - 2.5, by + bh, 5.0, 2.0), WASHI_BG)
				ov.draw_rect(Rect2(bx + 6.0, by + 8.5, 4.0, 4.0), VERMILION)
				ov.draw_string(font, Vector2(bx + 14.0, by + 15.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)

	# Bottom Echizen Washi & Dark-Walnut Scroll Card ("新邻入营帖") — zero outer wireframe borders!
	var cr := _card_rect
	ov.draw_rect(Rect2(cr.position + Vector2(4.0, 6.0), cr.size), Color(0.04, 0.02, 0.01, 0.46))
	ov.draw_rect(Rect2(cr.position.x + 3.0, cr.position.y, cr.size.x - 6.0, cr.size.y), WOOD_DEEP)
	ov.draw_rect(Rect2(cr.position.x, cr.position.y + 3.0, cr.size.x, cr.size.y - 6.0), WOOD_DEEP)
	# Sunlit walnut top chamfer + subtle gilded rim
	ov.draw_rect(Rect2(cr.position.x + 6.0, cr.position.y, cr.size.x - 12.0, 2.0), Color(0.98, 0.86, 0.56, 0.52))
	ov.draw_rect(Rect2(cr.position.x + 6.0, cr.position.y + 38.0, cr.size.x - 12.0, 1.0), Color(0.96, 0.84, 0.56, 0.18))

	var hdr := String(CopyCatalog.CAMP["welcome_title_fmt"]) % _newcomers.size()
	if hfont != null:
		ov.draw_string(hfont, Vector2(cr.position.x + 14.0, cr.position.y + 26.0), hdr, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("fbf1dc"))

	# Quiet wooden dismiss plaque ("知道了")
	var dr := _dismiss_rect
	var dbg := Color("634329") if _dismiss_hovered else Color("4a311e")
	ov.draw_rect(Rect2(dr.position.x + 2.0, dr.position.y, dr.size.x - 4.0, dr.size.y), dbg)
	ov.draw_rect(Rect2(dr.position.x, dr.position.y + 2.0, dr.size.x, dr.size.y - 4.0), dbg)
	ov.draw_rect(Rect2(dr.position.x + 3.0, dr.position.y, dr.size.x - 6.0, 1.5), GOLD_HI if _dismiss_hovered else GOLD)
	if font != null:
		var ack_baseline := dr.get_center().y + (font.get_ascent(ACK_FONT_SIZE) - font.get_descent(ACK_FONT_SIZE)) * 0.5
		ov.draw_string(font, Vector2(dr.position.x, roundf(ack_baseline)), CopyCatalog.CAMP["welcome_ack"], HORIZONTAL_ALIGNMENT_CENTER, dr.size.x, ACK_FONT_SIZE, Color("fff3d4"))

	# 4 Echizen Washi Newcomer Name Slips (click to visit directly!)
	for i in range(_newcomers.size()):
		var n: Dictionary = _newcomers[i]
		var sr: Rect2 = n.card_rect
		var hov := i == _hovered_idx
		var paper_col := Color("fff8e8") if hov else WASHI_BG
		ov.draw_rect(Rect2(sr.position + Vector2(1.0, 2.0), sr.size), Color(0.05, 0.03, 0.01, 0.34))
		ov.draw_rect(Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, sr.size.y), paper_col)
		ov.draw_rect(Rect2(sr.position.x, sr.position.y + 2.0, sr.size.x, sr.size.y - 4.0), paper_col)
		ov.draw_texture_rect(WASHI_TEX, sr, true, Color(0.96, 0.91, 0.80, 0.22))
		# Left vertical vermilion-gold accent bar (zero outer border!)
		ov.draw_rect(Rect2(sr.position.x, sr.position.y + 6.0, 3.0, sr.size.y - 12.0), VERMILION if hov else GOLD)
		if hfont != null:
			ov.draw_string(hfont, Vector2(sr.position.x + 12.0, sr.position.y + 22.0), String(n.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK)
		if font != null:
			ov.draw_string(font, Vector2(sr.position.x + 12.0, sr.position.y + 39.0), String(n.title), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
			var loc_txt := GameText.camp_ui("camp_welcome_ceremony.draw_overlay.loc_txt") % String(n.venue_name)
			ov.draw_string(font, Vector2(sr.position.x + 12.0, sr.position.y + 54.0), loc_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("8c5628") if hov else Color("7d6a54"))
