extends RefCounted
## Pure CanvasItem rendering and nameplate layout helpers extracted from ResidenceHallStage.

const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const Contract = preload("res://scripts/contracts/residence_contract.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const PLAQUE_FONT: Font = UI.Typography.PLAQUE
const ZABUTON_OWNED: Texture2D = preload("res://assets/residence/interior/zabuton_owned.png")
const ZABUTON_GUEST: Texture2D = preload("res://assets/ui/textures/zabuton_guest.png")
const INK := Color("241b15")
const WOOD_DEEP := Color("3b291c")
const WOOD_MID := Color("7a573b")
const VERMILION := Color("a83f2e")
const VERMILION_HI := Color("cc5640")
const GOLD := Color("d9ad52")
const GOLD_HI := Color("f7dc8d")


static func _draw_floor_markers(host: Control) -> void:
	if not is_instance_valid(host._markers_layer) or host.size.x < 10.0 or host.size.y < 10.0:
		return
	var room_r = host._room_camera_rect()
	var tier = host._tier()
	var night = clampf(host.daylight.x, 0.0, 1.0)

	# 1. Hanging Chōchin lanterns + subtle pixel steam / incense wisps (shader supplies smooth radial pools)
	_draw_live_props(host, room_r, tier, night)

	# 2. Architectural Wooden Floor Title Plaque ("楼层匾额") mounted directly onto the back wall!
	_draw_wall_floor_plaque(host, room_r, tier, night)

	# 3. Pixel-aligned contact shadows & selection tatami seal highlights UNDER standing actors!
	_draw_actor_floor_markers(host)
	_draw_empty_floor_whisper(host, room_r)

	# 4. Under-actor golden magic rings & rising light pillars for active Level-Up / Forge!
	_draw_celebration_underlay(host)


static func _draw_empty_floor_whisper(host: Control, room_r: Rect2) -> void:
	if host.current_floor <= 0 or host.current_floor >= host.floors.size():
		return
	var info: Dictionary = host.floors[host.current_floor]
	var entries: Array = info.get("entries", [])
	if not entries.is_empty() or not bool(info.get("is_owned_floor", false)):
		return
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	var font_title = host.get_theme_font("font", "SectionLabel")
	if font_caption == null:
		return
	var hfont: Font = font_title if font_title != null else font_caption
	var raw_title = String(info.get("title", host._floor_title_for(host.current_floor)))
	var room_name = CopyFormat.split_meta(raw_title, true, 1)[-1]
	if room_name.is_empty():
		room_name = GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.room_name")
	var headline = GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.headline") % room_name
	var subline := GameText.residence_ui("residence_hall_stage.draw_empty_floor_whisper.subline")
	var head_fs := 15
	var sub_fs := 12
	var hw = UI.Typography.text_width(hfont, headline, head_fs)
	var sw = UI.Typography.text_width(font_caption, subline, sub_fs)
	var seal_sz := 5.0
	var seal_gap := 8.0
	var row1_w = seal_sz + seal_gap + hw
	var card_w = roundf(clampf(maxf(row1_w, sw) + 56.0, 272.0, maxf(272.0, host._active_hall_width() - 48.0)))
	var card_h := 74.0
	# Anchor squarely to the geometric center of the tatami mat (x=32..428 -> 230, y=190..315 -> 252)
	var tatami_cx := room_r.position.x + room_r.size.x * (230.0 / 560.0)
	var tatami_cy := room_r.position.y + room_r.size.y * (252.0 / 350.0)
	var hall_w = host._active_hall_width()
	var cx = roundf(clampf(tatami_cx, card_w * 0.5 + 16.0, maxf(card_w * 0.5 + 16.0, hall_w - card_w * 0.5 - 16.0)))
	var cy = roundf(clampf(tatami_cy, card_h * 0.5 + 16.0, maxf(card_h * 0.5 + 16.0, host.size.y - card_h * 0.5 - 16.0)))
	var r = Rect2(roundf(cx - card_w * 0.5), roundf(cy - card_h * 0.5), card_w, card_h)

	var night = clampf(host.daylight.x, 0.0, 1.0)
	# Warm lantern-tinted handmade washi slip: preserves >= 6.5:1 espresso ink contrast at dawn, noon, dusk, and midnight.
	var paper_bg = Color("f6edd8f4").lerp(Color("e8dac0f0"), night * 0.72)
	var top_hi = Color(1.0, 0.99, 0.94, lerpf(0.84, 0.52, night))
	var bot_lip = Color(0.42, 0.30, 0.18, lerpf(0.28, 0.40, night))
	var rule_c = Color(0.54, 0.42, 0.28, 0.26)
	var head_c = Color("2b2016")
	var sub_c = Color("52402e")

	# Soft two-layer ambient occlusion shadow onto tatami (zero outer borders)
	host._markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y + 4.0, r.size.x - 2.0, r.size.y), Color(0.09, 0.06, 0.03, 0.12))
	host._markers_layer.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 2.0, r.size.x - 1.0, r.size.y), Color(0.08, 0.05, 0.03, 0.19))
	# Borderless handmade warm-washi slip with stepped 2px corners
	host._markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, r.size.y), paper_bg)
	host._markers_layer.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, r.size.y - 2.0), paper_bg)
	host._markers_layer.draw_rect(Rect2(r.position.x, r.position.y + 2.0, r.size.x, r.size.y - 4.0), paper_bg)
	host._markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 1.0), top_hi)
	host._markers_layer.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), bot_lip)

	# Row 1: Vermilion seal accent + room heading
	var row1_x = roundf(cx - row1_w * 0.5)
	var head_mid_y = r.position.y + 23.0
	var head_base_y = roundf(head_mid_y + (hfont.get_ascent(head_fs) - hfont.get_descent(head_fs)) * 0.5)
	host._markers_layer.draw_rect(Rect2(row1_x, roundf(head_mid_y - seal_sz * 0.5), seal_sz, seal_sz), VERMILION)
	UI.Typography.draw_text(host._markers_layer, hfont, Vector2(row1_x + seal_sz + seal_gap, head_base_y), headline, head_fs, head_c)

	# Subtle centered hairline divider
	var rule_y = roundf(r.position.y + 39.0)
	host._markers_layer.draw_rect(Rect2(r.position.x + 28.0, rule_y, r.size.x - 56.0, 1.0), rule_c)

	# Row 2: Crisp invitation copy
	var sub_mid_y = r.position.y + 55.0
	var sub_base_y = roundf(sub_mid_y + (font_caption.get_ascent(sub_fs) - font_caption.get_descent(sub_fs)) * 0.5)
	UI.Typography.draw_text(host._markers_layer, font_caption, Vector2(roundf(cx - sw * 0.5), sub_base_y), subline, sub_fs, sub_c)


static func _draw_live_props(host: Control, room_r: Rect2, tier: int, night: float) -> void:
	var rx := room_r.position.x
	var ry := room_r.position.y
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0

	var lantern_xs: Array = [112.0, 408.0] if host.current_floor == 0 else ([184.0, 338.0] if host.current_floor == 1 else [156.0, 358.0])
	for li in range(lantern_xs.size()):
		var is_hov_l = host.hovered_prop == ("lantern_%d" % li)
		_draw_hanging_lantern(host, Vector2(rx + float(lantern_xs[li]) * sx, ry + 44.0 * sy), night, tier >= 3, host._lantern_angle[li], is_hov_l)

	if host.current_floor == 0:
		# Rising kettle steam wisps above the cast-iron tetsubin
		var hearth_p := Vector2(rx + 414.0 * sx, ry + 140.0 * sy)
		for i in range(4):
			var phase = fposmod(host.elapsed * 0.55 + float(i) * 0.25, 1.0) if host.motion_enabled else float(i) * 0.25
			var sp = Vector2(hearth_p.x + sin(phase * TAU + float(i)) * 4.5, hearth_p.y - phase * 30.0)
			var sa = sin(phase * PI) * (0.32 + host._hibachi_flare * 0.28)
			host._markers_layer.draw_rect(Rect2(roundf(sp.x), roundf(sp.y), 3.0, 3.0), Color(0.96, 0.95, 0.90, sa))
		# Katana blade steel-gleam flash when clicked or softly glinting on hover
		if host._katana_gleam > 0.02:
			var gx = lerpf(56.0, 108.0, 1.0 - host._katana_gleam)
			host._markers_layer.draw_rect(Rect2(roundf(rx + gx * sx), roundf(ry + 141.0 * sy), 8.0 * sx, 16.0 * sy), Color(1.0, 0.97, 0.84, host._katana_gleam * 0.65))
		elif host.hovered_prop == "katana":
			host._markers_layer.draw_rect(Rect2(roundf(rx + 66.0 * sx), roundf(ry + 153.0 * sy), 20.0 * sx, 2.0 * sy), Color(1.0, 0.95, 0.78, 0.50))
		if host.hovered_prop == "hibachi":
			host._markers_layer.draw_rect(Rect2(roundf(rx + 404.0 * sx), roundf(ry + 156.0 * sy), 20.0 * sx, 4.0 * sy), Color(1.0, 0.72, 0.28, 0.35))
	elif host.current_floor == 1:
		var inc_p := Vector2(rx + 80.0 * sx, ry + 142.0 * sy)
		for i in range(3):
			var phase = fposmod(host.elapsed * 0.42 + float(i) * 0.33, 1.0) if host.motion_enabled else float(i) * 0.33
			var sp = Vector2(inc_p.x + sin(phase * TAU + float(i)) * 3.0, inc_p.y - phase * 26.0)
			host._markers_layer.draw_rect(Rect2(roundf(sp.x), roundf(sp.y), 3.0, 3.0), Color(0.90, 0.93, 0.96, sin(phase * PI) * 0.26))

	# Interactive prop-click steam / incense curls
	for w in host._prop_wisps:
		var frac := float(w.life) / maxf(0.01, float(w.max_life))
		var wc: Color = w.color
		wc.a *= sin(frac * PI)
		var wp := Vector2(w.pos)
		var wsz := float(w.size)
		host._markers_layer.draw_rect(Rect2(roundf(wp.x), roundf(wp.y), wsz, wsz), wc)


static func _draw_hanging_lantern(host: Control, anchor: Vector2, night: float, gilded: bool, extra_angle := 0.0, hovered := false) -> void:
	var idle_sway = sin(host.elapsed * 1.45 + anchor.x * 0.02) * 1.6 if host.motion_enabled else 0.0
	var sway = roundf(idle_sway + clampf(extra_angle * 6.5, -10.0, 10.0))
	var p = Vector2(roundf(anchor.x + sway), roundf(anchor.y + 14.0))
	host._markers_layer.draw_line(Vector2(roundf(anchor.x), roundf(anchor.y)), Vector2(p.x, p.y), INK, 2.0, false)
	var cap_c := GOLD if gilded else WOOD_DEEP
	var cap_hi := GOLD_HI if gilded else WOOD_MID
	var paper_c := Color("f7da8e").lerp(Color("ffbe59"), night * 0.45)
	var paper_hi := Color("fff4cc").lerp(Color("ffe08a"), night * 0.35)
	if hovered:
		host._markers_layer.draw_rect(Rect2(p.x - 11.0, p.y - 2.0, 22.0, 30.0), Color(1.0, 0.86, 0.48, 0.22))
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 2.0, 16.0, 26.0), Color(0.08, 0.05, 0.03, 0.22))
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y, 16.0, 4.0), cap_c)
	host._markers_layer.draw_rect(Rect2(p.x - 7.0, p.y, 14.0, 1.0), cap_hi)
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 4.0, 16.0, 18.0), paper_c)
	host._markers_layer.draw_rect(Rect2(p.x - 4.0, p.y + 4.0, 8.0, 18.0), paper_hi)
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 8.0, 16.0, 2.0), VERMILION)
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 16.0, 16.0, 2.0), VERMILION)
	host._markers_layer.draw_rect(Rect2(p.x - 8.0, p.y + 22.0, 16.0, 4.0), cap_c)
	# Subtle bottom silk tassel hanging below lantern
	host._markers_layer.draw_rect(Rect2(p.x - 1.0, p.y + 26.0, 2.0, 5.0), VERMILION)
	host._markers_layer.draw_rect(Rect2(p.x - 1.0, p.y + 26.0, 2.0, 2.0), GOLD)


static func wall_plaque_rect(host: Control) -> Rect2:
	var room_r = host._room_camera_rect()
	var sx = room_r.size.x / 560.0
	var sy = room_r.size.y / 350.0
	var cx_px = 258.0 if host.current_floor == 0 else (262.0 if host.current_floor == 1 else 266.0)
	var ph := 46.0
	var font_plaque: Font = PLAQUE_FONT if PLAQUE_FONT != null else host.get_theme_font("font", "SectionLabel")
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	if font_plaque == null:
		font_plaque = ThemeDB.fallback_font
	if font_caption == null:
		font_caption = font_plaque
	var info = host.floor_info(host.current_floor)
	var title = String(info.get("title", host._floor_title_for(host.current_floor)))
	var sub_tag = "" if bool(info.get("is_owned_floor", false)) else GameText.residence_ui("residence_hall_stage.wall_plaque_rect.sub_tag")
	var content_w := 92.0
	if font_plaque != null:
		var title_w = UI.Typography.text_width(font_plaque, title, 21)
		var sub_w = UI.Typography.text_width(font_caption, sub_tag, 11) if (not sub_tag.is_empty() and font_caption != null) else 0.0
		content_w = title_w + ((8.0 + sub_w) if not sub_tag.is_empty() else 0.0)
	var pw := roundf(clampf(content_w + 46.0, 140.0, 240.0))
	var px = roundf(room_r.position.x + cx_px * sx - pw * 0.5)
	var py = roundf(room_r.position.y + 37.0 * sy)
	return Rect2(px, py, pw, ph)


static func _draw_wall_floor_plaque(host: Control, room_r: Rect2, tier: int, night: float) -> void:
	var font_plaque: Font = PLAQUE_FONT if PLAQUE_FONT != null else host.get_theme_font("font", "SectionLabel")
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	if font_plaque == null:
		font_plaque = ThemeDB.fallback_font
	if font_caption == null:
		font_caption = font_plaque
	if font_plaque == null:
		return

	var info = host.floor_info(host.current_floor)
	var title = String(info.get("title", host._floor_title_for(host.current_floor)))
	var is_owned_fl = bool(info.get("is_owned_floor", false))
	var sub_tag = "" if is_owned_fl else GameText.residence_ui("residence_hall_stage.wall_plaque_rect.sub_tag")

	var sy := room_r.size.y / 350.0
	var rect := wall_plaque_rect(host)
	var title_fs := 21
	var sub_fs := 11
	var title_w = UI.Typography.text_width(font_plaque, title, title_fs)
	var sub_w = UI.Typography.text_width(font_caption, sub_tag, sub_fs) if not sub_tag.is_empty() else 0.0
	var gap = 8.0 if not sub_tag.is_empty() else 0.0

	# 1. Two wrought-iron hanging brackets anchoring the Gaku plaque into the ceiling tie-beam
	var hook_col := Color("241a13").lerp(Color("16100c"), night * 0.5)
	for hx in [rect.position.x + 18.0, rect.end.x - 22.0]:
		host._markers_layer.draw_rect(Rect2(roundf(hx), roundf(rect.position.y - 5.0 * sy), 4.0, roundf(6.0 * sy)), hook_col)
		host._markers_layer.draw_rect(Rect2(roundf(hx + 1.0), roundf(rect.position.y - 4.0 * sy), 2.0, 2.0), GOLD.lerp(WOOD_MID, night * 0.3))

	# 2. Soft wall drop shadow (AO depth onto plaster/transom behind the wooden plaque)
	host._markers_layer.draw_rect(Rect2(rect.position + Vector2(2.0, 4.0), rect.size), Color(0.06, 0.04, 0.02, 0.28))
	host._markers_layer.draw_rect(Rect2(rect.position + Vector2(1.0, 2.0), rect.size), Color(0.06, 0.04, 0.02, 0.20))

	# 3. Carved walnut outer plaque frame & recessed hinoki/lacquer writing board (zero outer wireframe!)
	var frame_c := Color("4a3322").lerp(Color("2d2018"), night * 0.45)
	var frame_hi = (GOLD_HI.lerp(Color("d9ad52"), 0.35) if host.hovered_plaque else Color("8c6645")).lerp(Color("594230"), night * (0.20 if host.hovered_plaque else 0.45))
	var frame_lo := Color("261911").lerp(Color("140d09"), night * 0.45)
	var inner_base := Color("3b281b") if tier >= 2 else Color("543b27")
	if tier >= 4:
		inner_base = Color("2e1f16")
	var inner_c := inner_base.lerp(Color("221812"), night * 0.42)
	if host.hovered_plaque:
		inner_c = inner_c.lightened(0.10)
	var inner_hi := inner_c.lightened(0.09)

	host._markers_layer.draw_rect(rect, frame_c)
	host._markers_layer.draw_rect(Rect2(rect.position, Vector2(rect.size.x, 2.0)), frame_hi)
	host._markers_layer.draw_rect(Rect2(rect.position.x, rect.end.y - 2.0, rect.size.x, 2.0), frame_lo)
	var inner := rect.grow(-4.0)
	host._markers_layer.draw_rect(inner, inner_c)
	host._markers_layer.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 1.5)), Color(0.08, 0.05, 0.03, 0.38))
	host._markers_layer.draw_rect(Rect2(inner.position.x, inner.end.y - 1.5, inner.size.x, 1.5), inner_hi)

	# Brass corner studs on carved wooden frame
	var stud_c = (GOLD_HI if (tier >= 3 or host.hovered_plaque) else GOLD).lerp(Color("b38e46"), night * 0.35)
	for pt in [
		rect.position + Vector2(3.0, 3.0),
		Vector2(rect.end.x - 5.0, rect.position.y + 3.0),
		Vector2(rect.position.x + 3.0, rect.end.y - 5.0),
		rect.end - Vector2(5.0, 5.0),
	]:
		host._markers_layer.draw_rect(Rect2(Vector2(pt), Vector2(2.0, 2.0)), stud_c)

	# 4. Clean centered gilded brush calligraphy title + floor status tag; quiet floor pips appear ONLY on hover
	var content_w = title_w + gap + sub_w
	var cursor_x = roundf(inner.position.x + (inner.size.x - content_w) * 0.5)
	var mid_y = inner.get_center().y - (3.0 if (host.hovered_plaque and host.floors.size() > 1) else 0.0)
	var title_base_y = roundf(mid_y + (font_plaque.get_ascent(title_fs) - font_plaque.get_descent(title_fs)) * 0.5)

	var title_col = (Color("fff1be") if host.hovered_plaque else (Color("f8e09e") if tier >= 2 else Color("f6e6c2"))).lerp(Color("e8d29c"), night * 0.20)
	UI.Typography.draw_text(host._markers_layer, font_plaque, Vector2(cursor_x + 1.0, title_base_y + 1.0), title, title_fs, Color(0.06, 0.03, 0.02, 0.68))
	UI.Typography.draw_text(host._markers_layer, font_plaque, Vector2(cursor_x, title_base_y), title, title_fs, title_col)
	if not sub_tag.is_empty():
		cursor_x += title_w + gap
		var sub_col := Color("d6c3a4").lerp(Color("b09e82"), night * 0.25)
		UI.Typography.draw_text(host._markers_layer, font_caption, Vector2(cursor_x, mid_y + float(sub_fs) * 0.36), sub_tag, sub_fs, sub_col)
	if host.hovered_plaque and host.floors.size() > 1:
		var n = host.floors.size()
		var pip_w := 4.0
		var pip_gap := 5.0
		var total_w = float(n) * pip_w + float(n - 1) * pip_gap
		var px0 = roundf(inner.get_center().x - total_w * 0.5)
		var py := roundf(inner.end.y - 5.0)
		for fi in range(n):
			var is_cur = fi == host.current_floor
			var pc = GOLD_HI if is_cur else Color("b59b78", 0.52)
			host._markers_layer.draw_rect(Rect2(px0 + float(fi) * (pip_w + pip_gap), py, pip_w, 3.0 if is_cur else 2.0), pc)


static func _floor_light_slant(host: Control) -> Dictionary:
	var night = clampf(host.daylight.x, 0.0, 1.0)
	var twilight = clampf(host.daylight.y, 0.0, 1.0)
	# Match doorway/window light slant without calling GLES3-unsupported global_shader_parameter_get.
	var day_slant = lerpf(0.08, 0.14, twilight)
	var night_slant = lerpf(-0.07, 0.09, clampf(host.moon_phase, 0.0, 1.0))
	var slant = lerpf(day_slant, night_slant, night)
	var strength = lerpf(lerpf(0.95, 1.10, twilight), 0.62, night)
	return {"slant": slant, "strength": strength}


static func _actor_shadow_skew(host: Control, nx: float, slant: float) -> float:
	# Strong diagonal cast shadow sweeping cleanly out past the nameplate across the sunlit tatami mat
	var radial := clampf((nx - 0.46) * 0.36, -0.14, 0.14)
	var base := signf(slant) * lerpf(0.76, 1.02, clampf(absf(slant) / 0.14, 0.0, 1.0))
	if absf(slant) < 0.01:
		base = 0.76
	return clampf(base + radial, -1.12, 1.12)


static func _draw_actor_cast_shadows(host: Control) -> void:
	if not is_instance_valid(host._shadows_layer) or host.size.x < 10.0 or host.size.y < 10.0:
		return
	var light := _floor_light_slant(host)
	var slant := float(light.slant)
	var light_str := float(light.strength)
	var night = clampf(host.daylight.x, 0.0, 1.0)
	if host._shadow_material != null:
		var day_tint := Color(0.17, 0.11, 0.08, 1.0)
		var night_tint := Color(0.06, 0.08, 0.16, 1.0)
		host._shadow_material.set_shader_parameter("shadow_tint", day_tint.lerp(night_tint, night * 0.85))
	var hall_w = host._active_hall_width()
	for node in host._actor_nodes:
		if not node.visible or node.actor.sprite_frames == null:
			continue
		var vid := String(node.visual_id)
		if not host._actor_foot_points.has(vid):
			continue
		var sf: SpriteFrames = node.actor.sprite_frames
		var anim: StringName = node.actor.animation
		if not sf.has_animation(anim) or sf.get_frame_count(anim) <= 0:
			continue
		var fi := clampi(int(node.actor.frame), 0, sf.get_frame_count(anim) - 1)
		var tex: Texture2D = sf.get_frame_texture(anim, fi)
		if tex == null:
			continue
		var foot: Vector2 = host._actor_foot_points[vid]
		var is_back = bool(host._actor_is_back.get(vid, false))
		var hop_lift = absf(float(host._actor_hop_y.get(vid, 0.0)))
		var hop_fade = clampf(1.0 - hop_lift / 28.0, 0.45, 1.0)
		var sx: float = node.actor.scale.x * (-1.0 if node.actor.flip_h else 1.0)
		var sy: float = node.actor.scale.y
		var nx = foot.x / maxf(1.0, hall_w)
		var skew_x = _actor_shadow_skew(host, nx, slant)
		var squash_y = (0.26 if is_back else 0.22) * (1.0 - hop_lift * 0.008)
		var origin := Vector2(roundf(foot.x), roundf(foot.y + 1.0))

		# Two-pass pixel-art cast silhouette: soft outer penumbra + crisp readable inner umbra!
		var base_alpha = (0.37 if is_back else 0.43) * light_str * hop_fade
		var penumbra_xform := Transform2D(
			Vector2(sx * 1.04, 0.0),
			Vector2(-sy * skew_x * 1.12, -sy * squash_y * 1.12),
			origin + Vector2(signf(skew_x) * 3.0, 1.0)
		)
		host._shadows_layer.draw_set_transform_matrix(penumbra_xform)
		host._shadows_layer.draw_texture(tex, node.actor.offset, Color(1.0, 1.0, 1.0, base_alpha * 0.38))

		var umbra_xform := Transform2D(
			Vector2(sx, 0.0),
			Vector2(-sy * skew_x * 0.94, -sy * squash_y * 0.92),
			origin
		)
		host._shadows_layer.draw_set_transform_matrix(umbra_xform)
		host._shadows_layer.draw_texture(tex, node.actor.offset, Color(1.0, 1.0, 1.0, base_alpha * 0.72))
	host._shadows_layer.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _draw_actor_floor_markers(host: Control) -> void:
	for vid in host._actor_foot_points:
		var vid_s := String(vid)
		var foot: Vector2 = host._actor_foot_points[vid]
		var entry: Dictionary = host._actor_entries.get(vid_s, {})
		var is_sel: bool = vid_s == host.selected_visual and host.drawer_open
		var is_hov: bool = vid_s == host.hovered_visual
		var is_owned := bool(entry.get("owned", false))

		var fx := roundf(foot.x)
		var fy := roundf(foot.y)
		var is_back = bool(host._actor_is_back.get(vid_s, false))
		var mat_scale = 0.88 if is_back else 1.0
		var mat_w = roundf((76.0 if is_owned else 66.0) * mat_scale)
		var mat_h = roundf((24.0 if is_owned else 20.0) * mat_scale)

		# Layered 3D floor AO shadow directly beneath cushion (crisper in front row for tactile foreground lift)
		var ao_outer_a = 0.14 if is_back else 0.19
		var ao_inner_a = 0.24 if is_back else 0.30
		host._markers_layer.draw_rect(Rect2(roundf(fx - mat_w * 0.54), roundf(fy - mat_h * 0.24 + 3.0), roundf(mat_w * 1.08), roundf(mat_h * 0.78)), Color(0.08, 0.05, 0.03, ao_outer_a))
		host._markers_layer.draw_rect(Rect2(roundf(fx - mat_w * 0.48), roundf(fy - mat_h * 0.18 + 2.0), roundf(mat_w * 0.96), roundf(mat_h * 0.66)), Color(0.07, 0.04, 0.02, ao_inner_a))

		var hov_t = (1.0 if is_hov else 0.0) if not host.motion_enabled else float(host._actor_hover_t.get(vid_s, 1.0 if is_hov else 0.0))
		var highlight_t = maxf(host._seal_pulse if is_sel else 0.0, hov_t)
		if is_sel or highlight_t > 0.02:
			var pulse = host._seal_pulse if is_sel else hov_t
			var hw = mat_w + (10.0 if is_sel else lerpf(2.0, 7.0, hov_t))
			var hh = mat_h + (4.0 if is_sel else lerpf(1.0, 4.0, hov_t))
			var glow_a = (0.36 if is_sel else 0.24 * hov_t) * (0.45 + 0.55 * pulse)
			# Soft warm lantern-gold underglow framing the floor cushion
			host._markers_layer.draw_rect(Rect2(fx - hw * 0.5 - 4.0, fy - hh * 0.5 - 1.0, hw + 8.0, hh + 4.0), Color(0.95, 0.78, 0.36, glow_a * 0.42))
			host._markers_layer.draw_rect(Rect2(fx - hw * 0.5, fy - hh * 0.5 + 1.0, hw, hh), Color(0.98, 0.86, 0.52, glow_a * 0.85))
			# Tactile stepped corner brackets
			var mk := VERMILION_HI if is_sel else GOLD
			mk.a = (0.88 if is_sel else 0.70 * hov_t)
			var x0 = roundf(fx - hw * 0.5)
			var y0 = roundf(fy - hh * 0.5 + 1.0)
			var x1 = roundf(fx + hw * 0.5)
			var y1 = roundf(fy + hh * 0.5 + 1.0)
			for cx in [x0, x1 - 6.0]:
				host._markers_layer.draw_rect(Rect2(cx, y0, 6.0, 2.0), mk)
				host._markers_layer.draw_rect(Rect2(cx, y1 - 2.0, 6.0, 2.0), mk)
			for cy in [y0, y1 - 4.0]:
				host._markers_layer.draw_rect(Rect2(x0, cy, 2.0, 4.0), mk)
				host._markers_layer.draw_rect(Rect2(x1 - 2.0, cy, 2.0, 4.0), mk)

		# High-craft pixel brocade zabuton (owned) or braided straw enza mat (guest)
		var mat_tex: Texture2D = ZABUTON_OWNED if is_owned else ZABUTON_GUEST
		if mat_tex != null:
			var mat_rect = Rect2(roundf(fx - mat_w * 0.5), roundf(fy - mat_h * 0.44), mat_w, mat_h)
			var tint = Color(1.08, 1.04, 0.96, 1.0) if (is_sel or is_hov) else (Color(0.88, 0.86, 0.83, 1.0) if is_back else Color.WHITE)
			host._markers_layer.draw_texture_rect(mat_tex, mat_rect, false, tint)
		# Crisp two-step contact shadow directly beneath character boots onto cushion
		var boot_w = roundf(36.0 * mat_scale)
		host._markers_layer.draw_rect(Rect2(fx - boot_w * 0.5, fy - 2.0, boot_w, 5.0), Color(0.08, 0.05, 0.03, 0.24 if is_back else 0.30))
		host._markers_layer.draw_rect(Rect2(fx - boot_w * 0.36, fy - 1.0, roundf(boot_w * 0.72), 3.0), Color(0.05, 0.03, 0.02, 0.36 if is_back else 0.44))


static func _draw_celebration_underlay(host: Control) -> void:
	for c in host._celebrations:
		var vid := String(c.visual_id)
		if not host._actor_foot_points.has(vid):
			continue
		var foot: Vector2 = host._actor_foot_points[vid]
		var t := float(c.time)
		var dur := float(c.duration)
		var p := clampf(t / dur, 0.0, 1.0)
		var is_lvl := String(c.kind) == "level_up"

		if host.motion_enabled:
			var dim_a := sin(minf(p * 1.4, 1.0) * PI) * 0.22
			if dim_a > 0.01:
				host._markers_layer.draw_rect(Rect2(Vector2.ZERO, host.size), Color(0.12, 0.08, 0.05, dim_a))

		var ring_r := lerpf(16.0, 68.0, ease(minf(p * 1.6, 1.0), 0.4))
		var ring_a := (1.0 - p) * 0.85
		host._markers_layer.draw_set_transform(foot + Vector2(0.0, 2.0), 0.0, Vector2(1.0, 0.34))
		var outer_c := GOLD_HI if is_lvl else Color("ffaa4a")
		outer_c.a = ring_a
		host._markers_layer.draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 32, outer_c, 3.5)
		var inner_c := VERMILION_HI if is_lvl else Color("e0edf5")
		inner_c.a = ring_a * 0.75
		host._markers_layer.draw_arc(Vector2.ZERO, ring_r * 0.68, 0.0, TAU, 28, inner_c, 2.0)
		host._markers_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var col_a := sin(minf(p * 1.5, 1.0) * PI) * (0.34 if is_lvl else 0.28)
		var col_w := lerpf(46.0, 74.0, p)
		var col_h := 160.0 + p * 80.0
		var beam := GOLD_HI if is_lvl else Color("ff9e42")
		beam.a = col_a
		host._markers_layer.draw_rect(Rect2(foot.x - col_w * 0.5, foot.y - col_h, col_w, col_h + 6.0), beam)
		var core := Color(1.0, 0.97, 0.86, col_a * 1.3)
		host._markers_layer.draw_rect(Rect2(foot.x - col_w * 0.22, foot.y - col_h * 0.9, col_w * 0.44, col_h * 0.9 + 4.0), core)


static func _fit_nameplate(host: Control, font: Font, hero_name: String, is_owned: bool, level: int, max_pill_w: float) -> Dictionary:
	if is_owned:
		for spec in [[12, 13, 7.0, 20.0], [11, 12, 5.0, 14.0], [10, 11, 4.0, 8.0]]:
			var name_fs: int = spec[0]
			var num_fs: int = spec[1]
			var sep_gap: float = spec[2]
			var outer_pad: float = spec[3]
			var name_w := UI.Typography.text_width(font, hero_name, name_fs)
			var total_w := name_w + sep_gap + UI.Typography.level_width(level, num_fs)
			if total_w + outer_pad <= max_pill_w:
				return {
					"structured": true,
					"text": CopyFormat.meta(hero_name, CopyFormat.level(level)),
					"name": hero_name,
					"font_size": name_fs,
					"name_w": name_w,
					"level": level,
					"num_fs": num_fs,
					"sep_gap": sep_gap,
					"text_w": total_w,
					"pill_w": roundf(clampf(total_w + outer_pad, minf(74.0, max_pill_w), max_pill_w)),
				}
	var candidates: Array[String] = [hero_name]
	var full_w := UI.Typography.text_width(font, candidates[0], 12)
	if full_w + 20.0 <= max_pill_w:
		return {"structured": false, "text": candidates[0], "font_size": 12, "text_w": full_w, "pill_w": roundf(maxf(62.0, full_w + 20.0))}
	var min_fs := Contract.NAMEPLATE_MIN_FONT_PX
	for fsize in [11, min_fs]:
		var pad_x := 14.0 if fsize >= 11 else 10.0
		for cand in candidates:
			var cw := UI.Typography.text_width(font, cand, fsize)
			if cw + pad_x <= max_pill_w:
				return {"structured": false, "text": cand, "font_size": fsize, "text_w": cw, "pill_w": roundf(cw + pad_x)}
	var fallback := candidates[candidates.size() - 1]
	var max_text_w := maxf(16.0, max_pill_w - 8.0)
	var trimmed := fallback
	while trimmed.length() > 1 and UI.Typography.text_width(font, trimmed + "…", min_fs) > max_text_w:
		trimmed = trimmed.substr(0, trimmed.length() - 1)
	if trimmed != fallback:
		trimmed += "…"
	var tw := UI.Typography.text_width(font, trimmed, min_fs)
	return {"structured": false, "text": trimmed, "font_size": min_fs, "text_w": tw, "pill_w": minf(max_pill_w, roundf(tw + 8.0))}


static func compute_nameplate_layouts(host: Control) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	if font_caption == null:
		font_caption = ThemeDB.fallback_font
	if font_caption == null or host._actor_foot_points.is_empty():
		return out
	var hall_w = host._active_hall_width()
	var pill_h := 22.0
	var base_y_off := 11.0
	var rows := {true: [], false: []}
	for vid in host._actor_foot_points:
		var vid_s := String(vid)
		var foot: Vector2 = host._actor_foot_points[vid]
		var entry: Dictionary = host._actor_entries.get(vid_s, {})
		var hero_name := String(entry.get("name", ""))
		if hero_name.is_empty():
			continue
		var is_sel: bool = vid_s == host.selected_visual and host.drawer_open
		var is_hov: bool = vid_s == host.hovered_visual
		var is_owned := bool(entry.get("owned", false))
		# Quiet multi-floor catalog: hide resting nameplates on 2F+ guest floors until hovered or selected.
		if not is_owned and not is_sel and not is_hov:
			continue
		var lvl := int(entry.get("level", 1))
		var min_dx = float(host._actor_col_pitch.get(vid_s, hall_w * 0.24))
		var max_pill_w = clampf(floorf(min_dx - 4.0), 40.0, maxf(40.0, hall_w - 8.0))
		var fit = _fit_nameplate(host, font_caption, hero_name, is_owned, lvl, max_pill_w)
		var pill_w = float(fit.pill_w)
		var lift = -2.0 * host._seal_pulse if is_sel else 0.0
		if vid_s == host._select_bounce_vid and host._select_bounce > 0.01 and host.motion_enabled:
			lift -= sin(host._select_bounce * PI) * 3.0
		var py = roundf(foot.y + base_y_off + lift)
		var px = clampf(roundf(foot.x - pill_w * 0.5), 4.0, maxf(4.0, hall_w - 4.0 - pill_w))
		var is_back = bool(host._actor_is_back.get(vid_s, false))
		var row_item = fit.duplicate()
		row_item["vid"] = vid_s
		row_item["foot_x"] = foot.x
		row_item["rect"] = Rect2(px, py, pill_w, pill_h)
		row_item["is_sel"] = is_sel
		row_item["is_hov"] = is_hov
		row_item["is_owned"] = is_owned
		row_item["is_back"] = is_back
		rows[is_back].append(row_item)
	for row_key in [true, false]:
		var row_items: Array = rows[row_key]
		row_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.foot_x) < float(b.foot_x))
		for i in range(1, row_items.size()):
			var prev_r: Rect2 = row_items[i - 1].rect
			var curr_r: Rect2 = row_items[i].rect
			if curr_r.position.x < prev_r.end.x + 3.0:
				curr_r.position.x = prev_r.end.x + 3.0
				row_items[i].rect = curr_r
		for i in range(row_items.size() - 1, -1, -1):
			var r: Rect2 = row_items[i].rect
			var max_end = hall_w - 4.0 if i == row_items.size() - 1 else (Rect2(row_items[i + 1].rect).position.x - 3.0)
			if r.end.x > max_end:
				r.position.x = maxf(4.0, max_end - r.size.x)
				row_items[i].rect = r
		for item in row_items:
			out.append(item)
	return out


static func actor_nameplate_rects(host: Control) -> Dictionary:
	var rects := {}
	for item in compute_nameplate_layouts(host):
		rects[String(item.vid)] = Rect2(item.rect)
	return rects


static func _draw_back_row_nameplates(host: Control) -> void:
	if not is_instance_valid(host._back_plates_layer):
		return
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	if font_caption == null:
		return
	for item in compute_nameplate_layouts(host):
		if bool(item.get("is_back", false)) and not bool(item.is_sel) and not bool(item.is_hov):
			_draw_nameplate_item(host, host._back_plates_layer, item, font_caption)


static func _draw_nameplate_item(host: Control, canvas: Control, item: Dictionary, font_caption: Font) -> void:
	var pill: Rect2 = item.rect
	var is_sel := bool(item.is_sel)
	var is_hov := bool(item.is_hov)
	var tag_text := String(item.text)
	var fsize := int(item.font_size)
	var tw := float(item.text_w)

	var wood_bg := Color("4f3421fa") if is_sel else (Color("452e1df5") if is_hov else Color("342317ee"))
	var top_rim := Color("f5d57d", 0.78) if is_sel else (Color("e3be76", 0.56) if is_hov else Color("a8835a", 0.34))
	var bot_lip := Color(0.05, 0.03, 0.01, 0.55 if (is_sel or is_hov) else 0.42)
	# Soft AO drop shadow onto tatami
	canvas.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y + 2.0, pill.size.x - 1.0, pill.size.y), Color(0.06, 0.03, 0.01, 0.28 if (is_sel or is_hov) else 0.18))
	# High-contrast opaque carved walnut slip
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.position.y, pill.size.x - 4.0, pill.size.y), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x + 1.0, pill.position.y + 1.0, pill.size.x - 2.0, pill.size.y - 2.0), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x, pill.position.y + 2.0, pill.size.x, pill.size.y - 4.0), wood_bg)
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.position.y, pill.size.x - 4.0, 1.0), top_rim)
	canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.end.y - 1.0, pill.size.x - 4.0, 1.0), bot_lip)
	# Active selection vermilion lacquer seal stripe along bottom bevel
	if is_sel:
		canvas.draw_rect(Rect2(pill.position.x + 2.0, pill.end.y - 2.0, (pill.size.x - 4.0) * maxf(0.25, host._seal_pulse), 2.0), VERMILION_HI)

	var shadow_c := Color(0.05, 0.03, 0.01, 0.72)
	var mid_y := pill.position.y + (pill.size.y - (1.0 if is_sel else 0.0)) * 0.5
	if bool(item.get("structured", false)):
		var num_fs := int(item.num_fs)
		var cur_x := roundf(pill.position.x + maxf(4.0, (pill.size.x - tw) * 0.5))
		var name_col := Color("fff8e6") if (is_sel or is_hov) else Color("f8eed6")
		var name_y := roundf(mid_y + (font_caption.get_ascent(fsize) - font_caption.get_descent(fsize)) * 0.5)
		UI.Typography.draw_text(canvas, font_caption, Vector2(cur_x + 0.5, name_y + 1.0), String(item.name), fsize, shadow_c)
		UI.Typography.draw_text(canvas, font_caption, Vector2(cur_x, name_y), String(item.name), fsize, name_col)
		cur_x += float(item.name_w) + float(item.sep_gap)
		var font := UI.Typography.level_font()
		var num_y := roundf(mid_y + (font.get_ascent(num_fs) - font.get_descent(num_fs)) * 0.5)
		UI.Typography.draw_level(canvas, Vector2(cur_x + 0.5, num_y + 1.0), int(item.level), num_fs, shadow_c)
		UI.Typography.draw_level(canvas, Vector2(cur_x, num_y), int(item.level), num_fs, name_col)
	else:
		var text_col := Color("ffefb8") if is_sel else (Color("faf0d7") if is_hov else Color("e8d9bc", 0.92))
		var tx := roundf(pill.position.x + maxf(4.0, (pill.size.x - tw) * 0.5))
		var ty := roundf(mid_y + (font_caption.get_ascent(fsize) - font_caption.get_descent(fsize)) * 0.5)
		UI.Typography.draw_text(canvas, font_caption, Vector2(tx + 0.5, ty + 1.0), tag_text, fsize, shadow_c)
		UI.Typography.draw_text(canvas, font_caption, Vector2(tx, ty), tag_text, fsize, text_col)


static func _draw_foreground_overlay(host: Control) -> void:
	if not is_instance_valid(host._vfx_overlay):
		return
	var font_caption = host.get_theme_font("font", "CaptionLabel")
	var font_title = host.get_theme_font("font", "SectionLabel")

	# 0. Warm golden lantern hover highlights & landing tags for upstairs / downstairs staircases + subtle prop glint
	var room_r = host._room_camera_rect()
	_draw_staircase_hover_highlight(host, room_r, font_title)
	_draw_prop_hover_glint(host, room_r)

	# 1. Foreground wooden nameplates (front-row + hovered/selected back-row popped cleanly above all actors)
	if font_caption != null:
		for item in compute_nameplate_layouts(host):
			if bool(item.get("is_back", false)) and not bool(item.is_sel) and not bool(item.is_hov):
				continue
			_draw_nameplate_item(host, host._vfx_overlay, item, font_caption)

	# 2. Bright pixel-art gold-leaf & sakura/ember celebration particles!
	for p in host._particles:
		var frac := float(p.life) / float(p.max_life)
		var c: Color = p.color
		c.a = (1.0 - frac) * 0.95
		var pos := Vector2(p.pos)
		var sz := float(p.size)
		host._vfx_overlay.draw_rect(Rect2(roundf(pos.x), roundf(pos.y), sz, sz), c)

	# 2b. Frameless wordless pixel micro-emotes for circadian & weather living rhythm
	_draw_life_emotes(host)

	# 3. Frameless Japanese gilded brush-calligraphy celebration callout (clamped safely inside active hall)
	var callout_font: Font = PLAQUE_FONT if PLAQUE_FONT != null else font_title
	var hall_w = host._active_hall_width()
	for c in host._celebrations:
		var vid := String(c.visual_id)
		if not host._actor_foot_points.has(vid) or callout_font == null:
			continue
		var foot: Vector2 = host._actor_foot_points[vid]
		var p := clampf(float(c.time) / float(c.duration), 0.0, 1.0)
		var is_lvl := String(c.kind) == "level_up"
		var lift := ease(p, 0.35) * 32.0
		var fade := 1.0 if p < 0.72 else (1.0 - (p - 0.72) / 0.28)
		var headline := String(c.headline)
		var subline := String(c.subline)
		var call_fs := 22
		var hw := UI.Typography.text_width(callout_font, headline, call_fs)
		var sw = UI.Typography.text_width(font_caption, subline, 11) if (not subline.is_empty() and font_caption != null) else 0.0
		var half_w = maxf(hw, sw) * 0.5
		var cx = clampf(foot.x, half_w + 12.0, maxf(half_w + 12.0, hall_w - half_w - 12.0))
		var call_pos = Vector2(roundf(cx), roundf(foot.y - 118.0 - lift))

		var halo_c := (GOLD_HI if is_lvl else Color("ffaa4a"))
		halo_c.a = 0.44 * fade
		host._vfx_overlay.draw_arc(call_pos + Vector2(0.0, -5.0), 18.0, 0.0, TAU, 24, halo_c, 1.6)
		var shadow_c := Color(0.08, 0.04, 0.02, 0.86 * fade)
		var gold_c := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, fade) if is_lvl else Color(1.0, 0.88, 0.62, fade)
		for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(0.0, 2.0)]:
			UI.Typography.draw_text(host._vfx_overlay, callout_font, Vector2(call_pos.x - hw * 0.5, call_pos.y) + off, headline, call_fs, shadow_c)
		UI.Typography.draw_text(host._vfx_overlay, callout_font, Vector2(call_pos.x - hw * 0.5, call_pos.y), headline, call_fs, gold_c)

		if not subline.is_empty() and font_caption != null:
			for off in [Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
				UI.Typography.draw_text(host._vfx_overlay, font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 17.0) + off, subline, 11, shadow_c)
			UI.Typography.draw_text(host._vfx_overlay, font_caption, Vector2(call_pos.x - sw * 0.5, call_pos.y + 17.0), subline, 11, Color(0.98, 0.95, 0.86, 0.98 * fade))


static func _draw_prop_hover_glint(host: Control, room_r: Rect2) -> void:
	# Hibachi, katana, and lanterns already draw bespoke form-fitting hover highlights in _draw_live_props().
	# Reserve this overlay exclusively for the 2F incense censer so props never double-highlight.
	if host.hovered_prop != "censer" or host.current_floor != 1 or room_r.size.x <= 1.0 or room_r.size.y <= 1.0:
		return
	var r = host._prop_rect_screen(room_r, 73.0, 145.0, 14.0, 6.0)
	if not r.has_area():
		return
	var pulse = (0.78 + 0.22 * sin(host.elapsed * 5.0)) if host.motion_enabled else 0.92
	host._vfx_overlay.draw_rect(r, Color(0.86, 0.94, 0.98, 0.28 * pulse))
	host._vfx_overlay.draw_rect(Rect2(r.position.x + 2.0, r.position.y, maxf(2.0, r.size.x - 4.0), 1.5), Color(0.96, 0.98, 1.0, 0.62 * pulse))


static func _draw_staircase_hover_highlight(host: Control, room_r: Rect2, font_title: Font) -> void:
	if host.hovered_stairs.is_empty() or room_r.size.x <= 1.0 or room_r.size.y <= 1.0:
		return
	var rx := room_r.position.x
	var ry := room_r.position.y
	var sx := room_r.size.x / 560.0
	var sy := room_r.size.y / 350.0
	var pulse = (0.86 + 0.14 * sin(host.elapsed * 5.2)) if host.motion_enabled else 0.96
	var wash_col = Color(1.0, 0.89, 0.54, 0.28 * pulse)
	var tread_wash = Color(1.0, 0.87, 0.48, 0.30 * pulse)
	var rim_col = Color(1.0, 0.96, 0.76, 0.88 * pulse)
	var jamb_col = Color(1.0, 0.86, 0.50, 0.62 * pulse)

	if host.hovered_stairs == "up" and host._stair_up_rect.has_area():
		# Upstairs shoji archway glow + timber jamb rims
		var portal := Rect2(rx + 502.0 * sx, ry + 51.0 * sy, 48.0 * sx, 69.0 * sy)
		host._vfx_overlay.draw_rect(portal, wash_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 498.0 * sx, ry + 46.0 * sy, 54.0 * sx, 2.0 * sy), jamb_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 498.0 * sx, ry + 46.0 * sy, 2.5 * sx, 74.0 * sy), jamb_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 549.5 * sx, ry + 46.0 * sy, 2.5 * sx, 74.0 * sy), jamb_col)
		# All 6 Kaidan-dansu treads gleam along their wooden nosing
		var steps := 6
		var step_h := 33
		var base_y := 320
		for s in range(steps):
			var sy_px := float(base_y - (s + 1) * step_h)
			var sx_px := float(442 + s * 12 - 4)
			var sw_px := float(550.0 - sx_px)
			host._vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, 8.0 * sy), tread_wash)
			host._vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, maxf(2.0, 2.0 * sy)), rim_col)
		# Diagonal wooden handrail catch-light riding the top bevel
		var p0 := Vector2(rx + 440.0 * sx, ry + float(base_y - step_h - 25) * sy)
		var p1 := Vector2(rx + 504.0 * sx, ry + float(base_y - steps * step_h - 25) * sy)
		host._vfx_overlay.draw_line(p0, p1, Color(1.0, 0.94, 0.68, 0.72 * pulse), maxf(1.5, 1.8 * sy), false)
		# Carved walnut directional plaque beside landing
		_draw_stair_directional_badge(host, 
			Vector2(rx + 496.0 * sx, clampf(ry + 68.0 * sy, 16.0, host.size.y - 44.0)),
			true,
			GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight") % (host.current_floor + 2),
			font_title,
			pulse
		)
	elif host.hovered_stairs == "down" and host._stair_down_rect.has_area():
		# Left descending stairwell glow + timber jamb rims
		var portal := Rect2(rx + 8.0 * sx, ry + 78.0 * sy, 40.0 * sx, 112.0 * sy)
		host._vfx_overlay.draw_rect(portal, wash_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 4.0 * sx, ry + 72.0 * sy, 48.0 * sx, 2.0 * sy), jamb_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 4.0 * sx, ry + 76.0 * sy, 2.5 * sx, 114.0 * sy), jamb_col)
		host._vfx_overlay.draw_rect(Rect2(rx + 48.0 * sx, ry + 76.0 * sy, 2.5 * sx, 114.0 * sy), jamb_col)
		for step_i in range(5):
			var sy_px := float(76 + 42 + step_i * 12)
			var sx_px := float(6 + 4 + step_i * 3)
			var sw_px := float(44 - 8 - step_i * 4)
			host._vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, 6.0 * sy), tread_wash)
			host._vfx_overlay.draw_rect(Rect2(rx + sx_px * sx, ry + sy_px * sy, sw_px * sx, maxf(2.0, 2.0 * sy)), rim_col)
		_draw_stair_directional_badge(host, 
			Vector2(rx + 58.0 * sx, clampf(ry + 84.0 * sy, 16.0, host.size.y - 44.0)),
			false,
			GameText.residence_ui("residence_hall_stage.draw_staircase_hover_highlight_2") % host.current_floor,
			font_title,
			pulse
		)


static func _draw_stair_directional_badge(host: Control, anchor: Vector2, align_right: bool, text: String, font_title: Font, pulse: float) -> void:
	if font_title == null:
		return
	var fs := 13
	var tw := UI.Typography.text_width(font_title, text, fs)
	var bw := roundf(tw + 22.0)
	var bh := 26.0
	var bx := (anchor.x - bw - 8.0) if align_right else (anchor.x + 6.0)
	bx = clampf(bx, 10.0, maxf(10.0, host._active_hall_width() - bw - 10.0))
	var pill := Rect2(roundf(bx), roundf(anchor.y), bw, bh)
	host._vfx_overlay.draw_rect(Rect2(pill.position + Vector2(1.0, 2.5), pill.size), Color(0.05, 0.03, 0.01, 0.28))
	host._vfx_overlay.draw_rect(pill, Color("3c281bf0"))
	host._vfx_overlay.draw_rect(Rect2(pill.position, Vector2(pill.size.x, 1.5)), Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.65 * pulse))
	host._vfx_overlay.draw_rect(Rect2(pill.position.x, pill.end.y - 1.5, pill.size.x, 1.5), Color(0.06, 0.03, 0.01, 0.48))
	var text_col := Color(GOLD_HI.r, GOLD_HI.g, GOLD_HI.b, 0.98)
	var base_y := roundf(pill.get_center().y + (font_title.get_ascent(fs) - font_title.get_descent(fs)) * 0.5)
	UI.Typography.draw_text(host._vfx_overlay, font_title, Vector2(pill.position.x + 11.0, base_y), text, fs, text_col)


static func _actor_head_anchor(host: Control, visual_id: String) -> Vector2:
	if not host._actor_foot_points.has(visual_id):
		return Vector2(-1.0, -1.0)
	var foot: Vector2 = host._actor_foot_points[visual_id]
	var hop_y = float(host._actor_hop_y.get(visual_id, 0.0))
	var node = host._actor_for_visual(visual_id)
	var head_h := 72.0
	var head_w := 34.0
	if node != null and is_instance_valid(node) and is_instance_valid(node.actor):
		var bounds: Rect2 = node.visible_bounds
		if host.library != null:
			var idle_b: Rect2 = host.library.bounds(visual_id, host.library.default_action(visual_id))
			if idle_b.has_area():
				bounds = idle_b
		if bounds.has_area():
			head_h = clampf(bounds.size.y * absf(float(node.actor.scale.y)), 46.0, 146.0)
			head_w = clampf(bounds.size.x * absf(float(node.actor.scale.x)), 24.0, 76.0)
	var hall_w = host._active_hall_width()
	var is_flipped: bool = node != null and is_instance_valid(node.actor) and (bool(node.actor.flip_h) or float(node.actor.scale.x) < 0.0)
	var side = -1.0 if (is_flipped or foot.x > hall_w - 58.0) else 1.0
	if foot.x < 58.0:
		side = 1.0
	var ax = clampf(foot.x + side * (head_w * 0.42 + 12.0), 22.0, maxf(22.0, hall_w - 22.0))
	var ay = clampf(foot.y + hop_y - head_h - 6.0, 56.0, maxf(56.0, host.size.y - 46.0))
	return Vector2(roundf(ax), roundf(ay))


static func _draw_life_emotes(host: Control) -> void:
	if host._life_emotes.is_empty() or not is_instance_valid(host._vfx_overlay):
		return
	var p := 2.0
	for em in host._life_emotes:
		var vid := String(em.get("visual_id", ""))
		if vid.is_empty() or host._has_celebration_for(vid) or not host._actor_foot_points.has(vid):
			continue
		var frac := clampf(float(em.life) / maxf(0.1, float(em.max_life)), 0.0, 1.0)
		var fade := minf(1.0, frac / 0.16) * (1.0 if frac < 0.72 else maxf(0.0, (1.0 - frac) / 0.28))
		if fade <= 0.02:
			continue
		var anchor := _actor_head_anchor(host, vid)
		if anchor.x < 0.0:
			continue
		var phase := float(em.get("phase", 0.0))
		var kind := String(em.get("kind", ""))
		match kind:
			Contract.EMOTE_ZZZ:
				_draw_px_emote_zzz(host, anchor, frac, fade, phase, p)
			Contract.EMOTE_TEA:
				_draw_px_emote_tea(host, anchor, frac, fade, phase, p)
			Contract.EMOTE_SPARK:
				_draw_px_emote_spark(host, anchor, frac, fade, phase, p)
			Contract.EMOTE_EMBER:
				_draw_px_emote_ember(host, anchor, frac, fade, phase, p)
			Contract.EMOTE_RAIN:
				_draw_px_emote_rain(host, anchor, frac, fade, phase, p)
			Contract.EMOTE_SNOW:
				_draw_px_emote_snow(host, anchor, frac, fade, phase, p)


static func _draw_px_cell(host: Control, origin: Vector2, gx: int, gy: int, p: float, col: Color, shadow_a := 0.52, shadow_col := Color(0.11, 0.08, 0.07)) -> void:
	var x := roundf(origin.x + float(gx) * p)
	var y := roundf(origin.y + float(gy) * p)
	if shadow_a > 0.01:
		var sc := Color(shadow_col.r, shadow_col.g, shadow_col.b, shadow_a * col.a)
		host._vfx_overlay.draw_rect(Rect2(x, y + p * 0.5, p, p), sc)
		host._vfx_overlay.draw_rect(Rect2(x + p * 0.5, y + p * 0.5, p, p), Color(sc.r, sc.g, sc.b, sc.a * 0.62))
	host._vfx_overlay.draw_rect(Rect2(x, y, p, p), col)


static func _draw_px_emote_zzz(host: Control, anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var specs := [
		{"delay": 0.00, "dx": -1.0, "dy": 4.0, "big": false},
		{"delay": 0.14, "dx": 7.0, "dy": -6.0, "big": false},
		{"delay": 0.28, "dx": 16.0, "dy": -17.0, "big": true},
	]
	var ink := Color(0.08, 0.11, 0.24)
	for s in specs:
		var u := clampf((frac - float(s.delay)) / maxf(0.15, 1.0 - float(s.delay)), 0.0, 1.0)
		if u <= 0.01:
			continue
		var a := fade * minf(1.0, u * 3.5) * (0.98 if bool(s.big) else 0.90)
		var drift = Vector2(sin(host.elapsed * 2.0 + phase + float(s.delay) * 5.0) * 2.0 + float(s.dx), -u * 11.0 + float(s.dy))
		var o = Vector2(roundf(anchor.x + drift.x), roundf(anchor.y + drift.y))
		var col := Color(0.86, 0.93, 1.0, a)
		if bool(s.big):
			for pt in [[0, 0], [1, 0], [2, 0], [3, 0], [2, 1], [1, 2], [0, 3], [1, 3], [2, 3], [3, 3]]:
				_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, col, 0.85, ink)
		else:
			for pt in [[0, 0], [1, 0], [2, 0], [1, 1], [0, 2], [1, 2], [2, 2]]:
				_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, col, 0.80, ink)


static func _draw_px_emote_tea(host: Control, anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var bob = sin(host.elapsed * 2.6 + phase) * 1.5 - frac * 3.0
	var o = Vector2(roundf(anchor.x - 5.0), roundf(anchor.y + 1.0 + bob))
	var cup := Color(0.46, 0.66, 0.56, 0.96 * fade)
	var cup_hi := Color(0.76, 0.88, 0.80, 0.98 * fade)
	var tea := Color(0.60, 0.36, 0.14, 0.96 * fade)
	var saucer := Color(0.30, 0.19, 0.11, 0.95 * fade)
	for gx in range(1, 5):
		_draw_px_cell(host, o, gx, 0, p, tea, 0.36)
	for gx in range(1, 5):
		_draw_px_cell(host, o, gx, 1, p, cup_hi if gx == 1 else cup, 0.44)
	for gx in range(1, 5):
		_draw_px_cell(host, o, gx, 2, p, cup, 0.48)
	for gx in range(0, 6):
		_draw_px_cell(host, o, gx, 3, p, saucer, 0.52)
	for si in range(2):
		var su = fposmod(host.elapsed * 0.75 + phase + float(si) * 0.5, 1.0)
		var sa = sin(su * PI) * 0.86 * fade
		var sx = (2 if si == 0 else 4) + int(roundf(sin(su * TAU) * 0.6))
		var sy = -1 - int(floorf(su * 3.2))
		_draw_px_cell(host, o, sx, sy, p, Color(0.99, 0.97, 0.90, sa), 0.38, Color(0.32, 0.24, 0.18))


static func _draw_px_emote_spark(host: Control, anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var pulse = 0.78 + 0.22 * sin(host.elapsed * 9.0 + phase)
	var o := Vector2(roundf(anchor.x - 2.0), roundf(anchor.y - 2.0 - frac * 6.0))
	var umber := Color(0.38, 0.21, 0.05)
	var core := Color(1.0, 0.98, 0.84, fade)
	var gold = Color(0.96, 0.72, 0.18, fade * pulse)
	var tip = Color(0.84, 0.54, 0.10, fade * 0.88 * pulse)
	_draw_px_cell(host, o, 0, 0, p, core, 0.68, umber)
	for pt in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, gold, 0.62, umber)
	if pulse > 0.74:
		for pt in [[-2, 0], [2, 0], [0, -2], [0, 2]]:
			_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, tip, 0.48, umber)
	var o2 := o + Vector2(8.0, -5.0)
	_draw_px_cell(host, o2, 0, 0, p, Color(0.98, 0.78, 0.26, fade * 0.90), 0.56, umber)


static func _draw_px_emote_ember(host: Control, anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var flick = sin(host.elapsed * 11.0 + phase)
	var o := Vector2(roundf(anchor.x - 3.0), roundf(anchor.y + 1.0 - frac * 4.0))
	var outer := Color(0.94, 0.38, 0.14, 0.95 * fade)
	var mid := Color(1.0, 0.72, 0.22, 0.98 * fade)
	var core := Color(1.0, 0.96, 0.78, 0.98 * fade)
	var tip_x = 2 if flick >= 0.0 else 1
	_draw_px_cell(host, o, tip_x, -1, p, outer, 0.42)
	for gx in range(1, 3):
		_draw_px_cell(host, o, gx, 0, p, outer, 0.42)
	_draw_px_cell(host, o, 0, 1, p, outer, 0.48)
	_draw_px_cell(host, o, 1, 1, p, mid, 0.40)
	_draw_px_cell(host, o, 2, 1, p, mid, 0.40)
	_draw_px_cell(host, o, 3, 1, p, outer, 0.48)
	_draw_px_cell(host, o, 1, 2, p, core, 0.48)
	_draw_px_cell(host, o, 2, 2, p, mid, 0.48)
	var su = fposmod(host.elapsed * 1.1 + phase, 1.0)
	_draw_px_cell(host, o, 2 if flick < 0.0 else 1, -2 - int(floorf(su * 2.5)), p, Color(1.0, 0.78, 0.30, sin(su * PI) * 0.90 * fade), 0.36)


static func _draw_px_emote_rain(host: Control, anchor: Vector2, _frac: float, fade: float, phase: float, p: float) -> void:
	var drop_c := Color(0.28, 0.58, 0.86, 0.95 * fade)
	var hi_c := Color(0.76, 0.92, 1.0, 0.98 * fade)
	var ink := Color(0.08, 0.18, 0.32)
	for i in range(2):
		var u = fposmod(host.elapsed * 1.35 + phase + float(i) * 0.5, 1.0)
		var a = sin(u * PI) * fade
		if a <= 0.04:
			continue
		var o = Vector2(roundf(anchor.x - 4.0 + float(i) * 7.0 - u * 2.0), roundf(anchor.y - 6.0 + u * 8.0))
		_draw_px_cell(host, o, 1, 0, p, Color(drop_c.r, drop_c.g, drop_c.b, a * 0.90), 0.58, ink)
		_draw_px_cell(host, o, 0, 1, p, Color(hi_c.r, hi_c.g, hi_c.b, a * 0.96), 0.60, ink)
		_draw_px_cell(host, o, 0, 2, p, Color(drop_c.r, drop_c.g, drop_c.b, a * 0.94), 0.60, ink)


static func _draw_px_emote_snow(host: Control, anchor: Vector2, frac: float, fade: float, phase: float, p: float) -> void:
	var sway = sin(host.elapsed * 2.2 + phase) * 3.0
	var o = Vector2(roundf(anchor.x - 2.0 + sway), roundf(anchor.y - 5.0 + frac * 7.0))
	var ink := Color(0.14, 0.24, 0.38)
	var core := Color(0.96, 0.99, 1.0, 0.98 * fade)
	var arm := Color(0.46, 0.72, 0.94, 0.95 * fade)
	_draw_px_cell(host, o, 0, 0, p, core, 0.70, ink)
	for pt in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
		_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, core, 0.64, ink)
	for pt in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		_draw_px_cell(host, o, int(pt[0]), int(pt[1]), p, arm, 0.58, ink)
