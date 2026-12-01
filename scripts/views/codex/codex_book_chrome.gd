extends RefCounted
## 和装线装《图鉴》物理书帧绘制器（Codex 5.0）：
## 集中承接胡桃木书案、5 层 AO 阴影、布面硬壳书衣、宣纸切口叠厚、昼夜灯晕纸面、
## 阻尼弹簧朱丝书签带、中缝曲面书脊折影、方向性翻页掠影与弹性翻页折角绘制。

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const WALNUT_TEX = preload("res://assets/ui/textures/walnut_grain.png")


static func draw_hanging_ribbon(
	canvas: Control,
	b: Rect2,
	sx: float,
	ribbon_angle: float,
	pull_px := 0.0
) -> void:
	if canvas == null or b.size.x < 120.0:
		return
	var rib_w := 13.0
	var rib_h := 28.0 + clampf(pull_px, 0.0, 24.0)
	var anchor := Vector2(sx, b.end.y + 2.0)
	var cos_a := cos(ribbon_angle)
	var sin_a := sin(ribbon_angle)
	var rot := func(local: Vector2) -> Vector2:
		return anchor + Vector2(local.x * cos_a - local.y * sin_a, local.x * sin_a + local.y * cos_a)
	var hw := rib_w * 0.5
	var rib_pts := PackedVector2Array([
		rot.call(Vector2(-hw, 0.0)),
		rot.call(Vector2(hw, 0.0)),
		rot.call(Vector2(hw, rib_h)),
		rot.call(Vector2(0.0, rib_h - 6.0)),
		rot.call(Vector2(-hw, rib_h)),
	])
	var sh_off := Vector2(2.4, 2.4 + pull_px * 0.08)
	var rib_sh := PackedVector2Array([
		rib_pts[0] + sh_off,
		rib_pts[1] + sh_off,
		rib_pts[2] + sh_off,
		rib_pts[3] + sh_off,
		rib_pts[4] + sh_off,
	])
	canvas.draw_colored_polygon(rib_sh, Color(0.04, 0.02, 0.01, 0.36))
	canvas.draw_colored_polygon(rib_pts, Color("963b2d"))
	canvas.draw_line(rot.call(Vector2(-hw + 2.0, 0.0)), rot.call(Vector2(-hw + 2.0, rib_h - 3.0)), Color("dcb872", 0.42), 1.0)
	canvas.draw_line(rot.call(Vector2(hw - 2.0, 0.0)), rot.call(Vector2(hw - 2.0, rib_h - 3.0)), Color("dcb872", 0.42), 1.0)


static func draw_desk_and_book(
	canvas: Control,
	size: Vector2,
	b: Rect2,
	sx: float,
	daylight: Vector3,
	ribbon_angle: float
) -> void:
	if size.x < 120.0 or size.y < 120.0:
		return
	var is_dusk := smoothstep(-0.15, 0.15, daylight.z)
	var twi := clampf(daylight.y, 0.0, 1.0)
	var dusk := clampf(twi * 0.16, 0.0, 0.18)
	var night := clampf(daylight.x * 0.18, 0.0, 0.20)

	# ── 1. 温润深胡桃木书案底面（纯粹木纹光影，与桌面主条同频晨昏夜光） ──
	var twi_desk := Color("3b2a1e").lerp(Color("422a1b"), is_dusk)
	var desk_base := Color("332419").lerp(twi_desk, dusk * 1.4).lerp(Color("201b19"), night * 1.35)
	canvas.draw_rect(Rect2(Vector2.ZERO, size), desk_base)
	if WALNUT_TEX != null:
		canvas.draw_texture_rect(WALNUT_TEX, Rect2(Vector2.ZERO, size), true, Color(1.0, 0.96, 0.90, 0.28))
	# 书案上方自然天光 / 晨曦暮色 / 夜灯漫射 + 1px 窗壳顶部天光微沿 + 四周柔和暗角
	var sky_wash := Color(0.98, 0.90, 0.74).lerp(Color(1.0, 0.78, 0.50), twi * is_dusk).lerp(Color(0.68, 0.78, 0.96), clampf(daylight.x, 0.0, 1.0) * 0.75)
	canvas.draw_rect(Rect2(0.0, 0.0, size.x, 86.0), Color(sky_wash.r, sky_wash.g, sky_wash.b, 0.045 + dusk * 0.22 + night * 0.14))
	canvas.draw_rect(Rect2(2.0, 0.0, maxf(0.0, size.x - 4.0), 1.0), Color(sky_wash.r, sky_wash.g, sky_wash.b, 0.14 + twi * 0.10 + night * 0.10))
	canvas.draw_rect(Rect2(0.0, size.y - 44.0, size.x, 44.0), Color(0.06, 0.04, 0.02, 0.26))
	canvas.draw_rect(Rect2(0.0, 0.0, 28.0, size.y), Color(0.06, 0.04, 0.02, 0.18))
	canvas.draw_rect(Rect2(size.x - 28.0, 0.0, 28.0, size.y), Color(0.06, 0.04, 0.02, 0.20))

	# ── 2. 书册落在书案上的多层柔和 AO 阴影 ──
	var cover := b.grow_individual(12.0, 7.0, 12.0, 11.0)
	for i in range(5):
		var expand := float(5 - i) * 3.2
		var off := Vector2(1.5, 4.0 + float(5 - i) * 1.4)
		var r := Rect2(cover.position - Vector2(expand, expand * 0.5) + off, cover.size + Vector2(expand * 2.0, expand * 1.3))
		canvas.draw_rect(r, Color(0.04, 0.02, 0.01, 0.085))

	# ── 3. 硬壳和装布面书衣（深靛墨褐，顶边 1px 受光，零硬描边） ──
	var cloth_col := Color("2d2825").lerp(Color("222023"), night)
	canvas.draw_rect(cover, cloth_col)
	canvas.draw_rect(Rect2(cover.position.x + 1.0, cover.position.y, cover.size.x - 2.0, 1.0), Color(0.72, 0.64, 0.52, 0.18))
	canvas.draw_rect(Rect2(cover.position.x, cover.end.y - 2.0, cover.size.x, 2.0), Color(0.07, 0.05, 0.03, 0.42))
	var corner_gold := Color("a88952", 0.22)
	canvas.draw_rect(Rect2(cover.position.x + 2.0, cover.position.y + 2.0, 10.0, 1.0), corner_gold)
	canvas.draw_rect(Rect2(cover.position.x + 2.0, cover.position.y + 2.0, 1.0, 10.0), corner_gold)
	canvas.draw_rect(Rect2(cover.end.x - 12.0, cover.position.y + 2.0, 10.0, 1.0), corner_gold)
	canvas.draw_rect(Rect2(cover.end.x - 3.0, cover.position.y + 2.0, 1.0, 10.0), corner_gold)

	# ── 4. 左右及底缘书页切口叠厚（手工宣纸侧切纹理） ──
	var stack_w := 8.0
	var stack_b := 6.0
	canvas.draw_rect(Rect2(b.position.x - stack_w, b.position.y + 2.0, stack_w, b.size.y + stack_b - 2.0), Color("dcd1ba"))
	for k in range(4):
		var lx := b.position.x - stack_w + float(k) * 2.0
		canvas.draw_rect(Rect2(lx, b.position.y + 2.0, 1.0, b.size.y + stack_b - 3.0), Color(0.32, 0.25, 0.17, 0.18 - float(k) * 0.03))
	canvas.draw_rect(Rect2(b.end.x, b.position.y + 2.0, stack_w, b.size.y + stack_b - 2.0), Color("dfd4be"))
	for k in range(4):
		var rx := b.end.x + 1.0 + float(k) * 2.0
		canvas.draw_rect(Rect2(rx, b.position.y + 2.0, 1.0, b.size.y + stack_b - 3.0), Color(0.32, 0.25, 0.17, 0.16 - float(k) * 0.02))
	canvas.draw_rect(Rect2(b.position.x - stack_w + 1.0, b.end.y, b.size.x + stack_w * 2.0 - 2.0, stack_b), Color("d4c7ae"))
	for k in range(3):
		var by := b.end.y + 1.5 + float(k) * 1.8
		canvas.draw_rect(Rect2(b.position.x - 6.0, by, b.size.x + 12.0, 0.8), Color(0.28, 0.21, 0.14, 0.18))

	# ── 5. 垂落于书案的朱丝书签带（紧贴书脊下缘，±3.5° 阻尼轻摆） ──
	var rib_w := 13.0
	var rib_h := 28.0
	var anchor := Vector2(sx, b.end.y + 2.0)
	var cos_a := cos(ribbon_angle)
	var sin_a := sin(ribbon_angle)
	var rot := func(local: Vector2) -> Vector2:
		return anchor + Vector2(local.x * cos_a - local.y * sin_a, local.x * sin_a + local.y * cos_a)
	var hw := rib_w * 0.5
	var rib_pts := PackedVector2Array([
		rot.call(Vector2(-hw, 0.0)),
		rot.call(Vector2(hw, 0.0)),
		rot.call(Vector2(hw, rib_h)),
		rot.call(Vector2(0.0, rib_h - 6.0)),
		rot.call(Vector2(-hw, rib_h)),
	])
	var sh_off := Vector2(2.2, 2.2)
	var rib_sh := PackedVector2Array([
		rib_pts[0] + sh_off,
		rib_pts[1] + sh_off,
		rib_pts[2] + sh_off,
		rib_pts[3] + sh_off,
		rib_pts[4] + sh_off,
	])
	canvas.draw_colored_polygon(rib_sh, Color(0.04, 0.02, 0.01, 0.34))
	canvas.draw_colored_polygon(rib_pts, Color("963b2d"))
	canvas.draw_line(rot.call(Vector2(-hw + 2.0, 0.0)), rot.call(Vector2(-hw + 2.0, rib_h - 3.0)), Color("dcb872", 0.38), 1.0)
	canvas.draw_line(rot.call(Vector2(hw - 2.0, 0.0)), rot.call(Vector2(hw - 2.0, rib_h - 3.0)), Color("dcb872", 0.38), 1.0)

	# ── 6. 摊开的左右宣纸主面（暖米手工和纸 + 晨昏昼夜微色温 + 多层案头行灯光晕） ──
	var twi_page := Color("f8eee0").lerp(Color("f7e6cc"), is_dusk)
	var page_col := Color("f4eddc").lerp(twi_page, dusk * 1.45).lerp(Color("e6dfd2"), night * 1.25)
	canvas.draw_rect(b, page_col)
	UI.draw_washi_grain(canvas, b, 0.36, Color(1.0, 0.99, 0.95))
	# 柔和的纸面多层自然漫射光（右上至左下温润行灯光池，赋予宣纸呼吸质感）
	var lamp_center := Vector2(b.end.x - b.size.x * 0.24, b.position.y + b.size.y * 0.22)
	var lamp_alpha := 0.032 + dusk * 0.24 + night * 0.28
	canvas.draw_circle(lamp_center, b.size.y * 0.62, Color(1.0, 0.91, 0.72, lamp_alpha * 0.55))
	canvas.draw_circle(lamp_center, b.size.y * 0.38, Color(1.0, 0.94, 0.78, lamp_alpha * 0.65))
	canvas.draw_rect(Rect2(b.position.x, b.position.y, b.size.x, 1.5), Color(1.0, 0.99, 0.95, 0.85))
	canvas.draw_rect(Rect2(b.position.x, b.position.y, 12.0, b.size.y), Color(0.45, 0.37, 0.26, 0.045))
	canvas.draw_rect(Rect2(b.end.x - 12.0, b.position.y, 12.0, b.size.y), Color(0.45, 0.37, 0.26, 0.045))
	canvas.draw_rect(Rect2(b.position.x, b.end.y - 10.0, b.size.x, 10.0), Color(0.38, 0.30, 0.20, 0.035))


static func draw_book_overlay(
	overlay: Control,
	b: Rect2,
	sx: float,
	show_chop: bool,
	show_curls: bool,
	turn_progress: float,
	turn_dir: int,
	curl_prev_t: float,
	curl_next_t: float,
	stamp_pulse := 0.0
) -> void:
	if overlay == null or b.size.x < 120.0:
		return

	# ── 1. 中央书脊折影 + 右页纸拱柔光带 ──
	var left_steps := 14
	for i in range(left_steps):
		var t := float(i + 1) / float(left_steps)
		var x0 := sx - 28.0 + float(i) * 2.0
		var alpha := t * t * 0.135
		overlay.draw_rect(Rect2(x0, b.position.y, 2.0, b.size.y), Color(0.18, 0.13, 0.08, alpha))

	var right_steps := 11
	for i in range(right_steps):
		var t := 1.0 - float(i) / float(right_steps)
		var x0 := sx + float(i) * 2.0
		var alpha := t * t * 0.125
		overlay.draw_rect(Rect2(x0, b.position.y, 2.0, b.size.y), Color(0.18, 0.13, 0.08, alpha))

	overlay.draw_rect(Rect2(sx - 1.0, b.position.y, 2.0, b.size.y), Color(0.16, 0.11, 0.07, 0.18))
	overlay.draw_rect(Rect2(sx + 10.0, b.position.y, 8.0, b.size.y), Color(1.0, 0.99, 0.94, 0.16))

	# 和装线装装订丝线微痕
	for fy in [0.14, 0.36, 0.64, 0.86]:
		var sy: float = b.position.y + b.size.y * float(fy)
		overlay.draw_line(Vector2(sx - 5.0, sy), Vector2(sx + 5.0, sy), Color(0.55, 0.45, 0.33, 0.24), 1.0)
		overlay.draw_line(Vector2(sx - 4.0, sy + 1.0), Vector2(sx + 4.0, sy + 1.0), Color(1.0, 0.97, 0.90, 0.34), 1.0)

	# ── 2. 右下淡朱落款小印「博物」（点击案头朱泥印盒时朱色微润加深并绽出轻晕） ──
	if show_chop:
		var sp := clampf(stamp_pulse, 0.0, 1.0)
		var chop := Rect2(b.end.x - 50.0, b.end.y - 44.0, 22.0, 22.0)
		if sp > 0.02:
			overlay.draw_rect(chop.grow(sp * 3.0), Color("9e4232", 0.14 * sp))
		var ink := Color("9e4232", lerpf(0.22, 0.82, sp))
		overlay.draw_rect(chop, Color("9e4232", 0.06 * sp))
		overlay.draw_rect(chop, ink, false, 1.0)
		var f := Typography.CAPTION
		Typography.draw_text(overlay, f, chop.position + Vector2(6.0, 10.0), GameText.codex_ui("codex_book_chrome.draw_book_overlay"), 9, ink)
		Typography.draw_text(overlay, f, chop.position + Vector2(6.0, 19.0), GameText.codex_ui("codex_book_chrome.draw_book_overlay_2"), 9, ink)

	# ── 3. 方向性宣纸翻页曲面掠影（带纸拱受光高光沿与柔和后掠暗影） ──
	if turn_progress > 0.005 and turn_progress < 0.995:
		var env := sin(PI * turn_progress)
		var rp_w := b.end.x - sx
		var sweep_x := lerpf(b.end.x, sx, turn_progress) if turn_dir >= 0 else lerpf(sx, b.end.x, turn_progress)
		var band_w := 68.0
		var shadow_dir := 1.0 if turn_dir >= 0 else -1.0
		for k in range(6):
			var frac := float(k) / 6.0
			var ox := sweep_x + shadow_dir * frac * band_w * 0.74
			var clamped_x := clampf(ox, sx, b.end.x - 2.0)
			var w_seg := minf(band_w * 0.15, b.end.x - clamped_x)
			if w_seg > 0.5:
				overlay.draw_rect(Rect2(clamped_x, b.position.y + 2.0, w_seg, b.size.y - 4.0), Color(0.16, 0.11, 0.06, env * (1.0 - frac) * (1.0 - frac) * 0.12))
		var hi_x := clampf(sweep_x - 10.0, sx, b.end.x - 18.0)
		overlay.draw_rect(Rect2(hi_x, b.position.y + 2.0, minf(18.0, rp_w), b.size.y - 4.0), Color(1.0, 0.985, 0.92, env * 0.30))
		overlay.draw_rect(Rect2(clampf(sweep_x - 2.0, sx, b.end.x - 2.0), b.position.y + 2.0, 2.0, b.size.y - 4.0), Color(1.0, 0.99, 0.95, env * 0.45))

	# ── 4. 可交互弹性宣纸翻页折角（支持悬停轻翘与拖拽深折卷页） ──
	if show_curls:
		var nt := clampf(curl_next_t, 0.0, 3.2)
		var c_size := lerpf(16.0, 25.0, minf(nt, 1.0)) + maxf(0.0, nt - 1.0) * 32.0
		var br := b.end
		overlay.draw_colored_polygon(PackedVector2Array([br, br - Vector2(c_size, 0.0), br - Vector2(0.0, c_size)]), Color("d4c6ab"))
		overlay.draw_colored_polygon(PackedVector2Array([
			br - Vector2(c_size + 4.0 + nt * 3.0, 0.0),
			br - Vector2(0.0, c_size + 4.0 + nt * 3.0),
			br - Vector2(c_size * 0.96, c_size * 0.96),
		]), Color(0.14, 0.10, 0.06, lerpf(0.085, 0.22, clampf(nt * 0.65, 0.0, 1.0))))
		overlay.draw_colored_polygon(PackedVector2Array([
			br - Vector2(c_size, 0.0),
			br - Vector2(0.0, c_size),
			br - Vector2(c_size * 0.84, c_size * 0.84),
		]), Color("f6eedc").lerp(Color("fdf8ec"), minf(1.0, nt)))
		overlay.draw_line(br - Vector2(c_size, 0.0), br - Vector2(0.0, c_size), Color(0.24, 0.18, 0.12, lerpf(0.15, 0.28, minf(1.0, nt))), 1.0)

		var pt := clampf(curl_prev_t, 0.0, 3.2)
		var l_size := lerpf(14.0, 24.0, minf(pt, 1.0)) + maxf(0.0, pt - 1.0) * 32.0
		var bl := Vector2(b.position.x, b.end.y)
		overlay.draw_colored_polygon(PackedVector2Array([bl, bl + Vector2(l_size, 0.0), bl - Vector2(0.0, l_size)]), Color("d4c6ab"))
		overlay.draw_colored_polygon(PackedVector2Array([
			bl + Vector2(l_size + 4.0 + pt * 3.0, 0.0),
			bl - Vector2(0.0, l_size + 4.0 + pt * 3.0),
			bl + Vector2(l_size * 0.96, -l_size * 0.96),
		]), Color(0.14, 0.10, 0.06, lerpf(0.08, 0.22, clampf(pt * 0.65, 0.0, 1.0))))
		overlay.draw_colored_polygon(PackedVector2Array([
			bl + Vector2(l_size, 0.0),
			bl - Vector2(0.0, l_size),
			bl + Vector2(l_size * 0.84, -l_size * 0.84),
		]), Color("f6eedc").lerp(Color("fdf8ec"), minf(1.0, pt)))
		overlay.draw_line(bl + Vector2(l_size, 0.0), bl - Vector2(0.0, l_size), Color(0.24, 0.18, 0.12, lerpf(0.14, 0.27, minf(1.0, pt))), 1.0)


static func draw_stage_mount_corners(overlay: Control) -> void:
	if overlay == null:
		return
	var s := overlay.size
	if s.x < 40.0 or s.y < 40.0:
		return
	var c := 11.0
	var paper := Color("f4eddc")
	var edge := Color(0.32, 0.25, 0.17, 0.22)
	var corners := [
		[Vector2(0, 0), Vector2(c, 0), Vector2(0, c)],
		[Vector2(s.x, 0), Vector2(s.x - c, 0), Vector2(s.x, c)],
		[Vector2(0, s.y), Vector2(c, s.y), Vector2(0, s.y - c)],
		[Vector2(s.x, s.y), Vector2(s.x - c, s.y), Vector2(s.x, s.y - c)],
	]
	for pts in corners:
		overlay.draw_colored_polygon(PackedVector2Array(pts), paper)
		overlay.draw_line(pts[1], pts[2], edge, 1.0)


static func style_paper_tile(tile: Button, paper: Color, hover: Color, focus: StyleBox,
		margins := Vector4(-1, -1, -1, -1), shadow_size := 0, shadow_color := Color.TRANSPARENT) -> void:
	var properties := {
		"bg_color": paper,
		"corner_radius_top_left": 2, "corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2, "corner_radius_bottom_right": 2,
		"content_margin_left": margins.x, "content_margin_top": margins.y,
		"content_margin_right": margins.z, "content_margin_bottom": margins.w,
	}
	if shadow_size > 0:
		properties["shadow_size"] = shadow_size
		properties["shadow_color"] = shadow_color
		properties["shadow_offset"] = Vector2(0, 1)
	tile.add_theme_stylebox_override("normal", UI.flat_box(properties))
	properties["bg_color"] = hover
	var hot := UI.flat_box(properties)
	tile.add_theme_stylebox_override("hover", hot)
	tile.add_theme_stylebox_override("pressed", hot)
	tile.add_theme_stylebox_override("focus", focus)
