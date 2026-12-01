class_name CampManagementCanvas
extends RefCounted
## Procedural CanvasItem painting for CampManagement: shoji transition veil, cedar veranda deck,
## turned-walnut scroll rollers, bamboo water-clock, and scroll completion seal stamp.
## Stateless static renderer operating on host: Control (zero RefCounted back-references).

const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")


static func draw_transition_veil(host: Control) -> void:
	var veil: Control = host.transition_veil
	if not is_instance_valid(veil) or not veil.visible or host.size.x < 40.0:
		return
	var p: float = host._shoji_progress
	var cover := p * 2.0 if p <= 0.5 else (1.0 - p) * 2.0
	if String(host._shoji_mode) == "room_slide_left" or String(host._shoji_mode) == "room_slide_right":
		var dir := float(host._shoji_direction)
		var x_pos: float = lerpf(host.size.x * dir, 0.0, p * 2.0) if p <= 0.5 else lerpf(0.0, -host.size.x * dir, (p - 0.5) * 2.0)
		draw_shoji_panel(veil, Rect2(x_pos, 0.0, host.size.x, host.size.y), 0.96)
	else:
		var half := host.size.x * 0.5 * clampf(cover, 0.0, 1.0)
		if half > 2.0:
			draw_shoji_panel(veil, Rect2(0.0, 0.0, half, host.size.y), 0.96)
			draw_shoji_panel(veil, Rect2(host.size.x - half, 0.0, half, host.size.y), 0.96)


static func draw_shoji_panel(canvas: Control, r: Rect2, alpha: float) -> void:
	if r.size.x <= 1.0 or r.size.y <= 1.0:
		return
	canvas.draw_rect(r, Color(0.28, 0.19, 0.13, alpha))
	var inner := r.grow(-8.0)
	if inner.size.x > 4.0 and inner.size.y > 4.0:
		canvas.draw_rect(inner, Color(0.95, 0.91, 0.81, alpha * 0.95))
		var gx := inner.position.x + 56.0
		while gx < inner.end.x - 16.0:
			canvas.draw_rect(Rect2(gx, inner.position.y, 3.0, inner.size.y), Color(0.45, 0.32, 0.21, alpha * 0.72))
			gx += 56.0
		var gy := inner.position.y + 56.0
		while gy < inner.end.y - 16.0:
			canvas.draw_rect(Rect2(inner.position.x, gy, inner.size.x, 3.0), Color(0.45, 0.32, 0.21, alpha * 0.72))
			gy += 56.0


static func draw_veranda_deck(host: Control) -> void:
	var c: Control = host.veranda_dock
	if not is_instance_valid(c):
		return
	var s := c.size
	if s.x < 40.0 or s.y < 20.0:
		return
	c.draw_rect(Rect2(0.0, -4.0, s.x, 4.0), Color(0.05, 0.03, 0.01, 0.34))
	c.draw_rect(Rect2(0.0, 0.0, s.x, 6.0), Color("291b11"))
	c.draw_rect(Rect2(0.0, 1.0, s.x, 2.0), Color("6e4d34"))
	c.draw_rect(Rect2(0.0, 6.0, s.x, s.y - 6.0), Color("402c1d"))
	c.draw_rect(Rect2(0.0, 6.0, s.x, 3.0), Color("2e1f14"))
	for py in [24.0, 44.0]:
		c.draw_rect(Rect2(0.0, py, s.x, 2.0), Color("2b1c12"))
		c.draw_rect(Rect2(0.0, py + 2.0, s.x, 1.0), Color(0.76, 0.56, 0.38, 0.14))
	for i in range(1, 14):
		var bx := floorf(s.x * float(i) / 14.0)
		var shift := (float(i) - 7.0) * 3.0
		c.draw_line(Vector2(bx, 6.0), Vector2(bx + shift, s.y), Color(0.11, 0.07, 0.04, 0.42), 1.5)
		c.draw_rect(Rect2(bx - 3.0, 11.0, 2.0, 2.0), Color("1f140d"))
		c.draw_rect(Rect2(bx + 2.0, 11.0, 2.0, 2.0), Color("1f140d"))
	if bool(host._veranda_yield_hovered):
		c.draw_rect(Rect2(14.0, 13.0, 224.0, 36.0), Color(0.24, 0.16, 0.09, 0.62))
		c.draw_rect(Rect2(14.0, 13.0, 224.0, 1.5), Color(0.96, 0.80, 0.50, 0.44))
	# Quiet recessed wooden seasonal / caravan / partner tally centered on the broad cedar veranda
	var snap: Dictionary = host._full_snapshot if host.get("_full_snapshot") is Dictionary else {}
	var hub: Dictionary = snap.get("camp_hub", {}) if snap.get("camp_hub") is Dictionary else {}
	var npcs_d: Dictionary = snap.get("camp_npcs", {}) if snap.get("camp_npcs") is Dictionary else {}
	var parts: PackedStringArray = []
	var occ_name := String(hub.get("occasion_name", "")).strip_edges()
	if not occ_name.is_empty():
		parts.append(GameText.camp_ui("camp_management_canvas.veranda.occasion") % occ_name)
	elif bool(hub.get("caravan_active", false)):
		parts.append(GameText.camp_ui("camp_management_canvas.veranda.caravan_now"))
	else:
		var nxt := int(hub.get("caravan_next_days", 0))
		if nxt > 0:
			parts.append(GameText.camp_ui("camp_management_canvas.veranda.caravan_in") % nxt)
	var sp_name := String(npcs_d.get("spouse_name", "")).strip_edges()
	if not sp_name.is_empty():
		parts.append(GameText.camp_ui("camp_management_canvas.veranda.spouse") % sp_name)
	var font := Typography.CAPTION
	if font != null and not parts.is_empty() and s.x >= 720.0:
		var copy := CopyFormat.join_meta(parts)
		var tw := Typography.text_width(font, copy, 11)
		var pw := minf(tw + 26.0, 360.0)
		var pr := Rect2(floorf((s.x - pw) * 0.5), 18.0, pw, 26.0)
		c.draw_rect(pr, Color(0.16, 0.10, 0.06, 0.44))
		c.draw_rect(Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 1.0), Color(0.86, 0.72, 0.48, 0.24))
		c.draw_rect(Rect2(pr.position.x + 2.0, pr.end.y - 1.0, pr.size.x - 4.0, 1.0), Color(0.06, 0.03, 0.02, 0.40))
		Typography.draw_centered_caption(c, Vector2(pr.get_center().x, pr.position.y + 17.0), pr.size.x - 16.0, font, copy, 11, Color("e6d4b3"))


static func draw_main_hall_scroll_rollers(host: Control) -> void:
	var c: Control = host.drawer
	if not is_instance_valid(c):
		return
	var s := c.size
	if s.x < 80.0 or s.y < 80.0:
		return
	var sheet_l := 14.0
	var sheet_r := s.x - 14.0
	var sheet_w := sheet_r - sheet_l
	var sheet_t := 14.0
	var sheet_b := s.y - 14.0
	var sheet_h := sheet_b - sheet_t
	c.draw_rect(Rect2(sheet_l + 3.0, sheet_t + 6.0, sheet_w, sheet_h), Color(0.05, 0.03, 0.01, 0.34))
	c.draw_rect(Rect2(sheet_l + 1.0, sheet_t + 3.0, sheet_w, sheet_h), Color(0.06, 0.04, 0.02, 0.24))
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, sheet_h), Color("f4ecd9"))
	c.draw_rect(Rect2(sheet_l, sheet_t, 5.0, sheet_h), Color(0.72, 0.63, 0.48, 0.20))
	c.draw_rect(Rect2(sheet_r - 5.0, sheet_t, 5.0, sheet_h), Color(0.72, 0.63, 0.48, 0.20))
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, 8.0), Color(0.28, 0.20, 0.12, 0.16))
	c.draw_rect(Rect2(sheet_l, sheet_t, sheet_w, 3.0), Color(0.18, 0.12, 0.07, 0.22))
	c.draw_rect(Rect2(sheet_l, sheet_b - 8.0, sheet_w, 8.0), Color(0.28, 0.20, 0.12, 0.15))
	c.draw_rect(Rect2(sheet_l, sheet_b - 3.0, sheet_w, 3.0), Color(0.18, 0.12, 0.07, 0.22))
	c.draw_rect(Rect2(sheet_l, sheet_t + 2.0, sheet_w, 3.0), Color("8c6645"))
	c.draw_rect(Rect2(sheet_l, sheet_b - 5.0, sheet_w, 3.0), Color("8c6645"))
	for ry in [4.0, s.y - 18.0]:
		c.draw_rect(Rect2(2.0, ry + 13.0, s.x - 4.0, 4.0), Color(0.05, 0.03, 0.01, 0.36))
		c.draw_rect(Rect2(6.0, ry, s.x - 12.0, 14.0), Color("2b1c12"))
		c.draw_rect(Rect2(7.0, ry + 1.0, s.x - 14.0, 11.0), Color("4a3220"))
		c.draw_rect(Rect2(7.0, ry + 2.0, s.x - 14.0, 3.0), Color("7d5739"))
		c.draw_rect(Rect2(7.0, ry + 3.0, s.x - 14.0, 1.0), Color("a87b54"))
		for kx in [0.0, s.x - 9.0]:
			c.draw_rect(Rect2(kx, ry + 1.0, 9.0, 12.0), Color("6e4e1c"))
			c.draw_rect(Rect2(kx + 1.0, ry + 2.0, 7.0, 9.0), Color("c99b42"))
			c.draw_rect(Rect2(kx + 1.0, ry + 3.0, 7.0, 2.5), Color("f7dc8d"))


static func draw_veranda_water_clock(host: Control) -> void:
	var c: Control = host.veranda_water_clock
	if not is_instance_valid(c):
		return
	var s := c.size
	if s.x < 60.0 or s.y < 16.0:
		return
	var bam_dp := Color("2e381e")
	var bam_dk := Color("4f6132")
	var bam_md := Color("72874c")
	var bam_hi := Color("a5b874")
	var trough_y := floorf(s.y * 0.5) - 6.0
	var tx := 26.0
	var tw := s.x - 32.0
	var th := 16.0
	c.draw_rect(Rect2(2.0, trough_y - 9.0, 22.0, 7.0), bam_dp)
	c.draw_rect(Rect2(3.0, trough_y - 8.0, 20.0, 5.0), bam_md)
	c.draw_rect(Rect2(3.0, trough_y - 8.0, 20.0, 1.5), bam_hi)
	var drop_y := trough_y - 2.0 + fposmod(float(host._veranda_elapsed) * 22.0, 7.0) if bool(host.motion_enabled) else trough_y + 1.0
	c.draw_rect(Rect2(21.0, floorf(drop_y / 2.0) * 2.0, 3.0, 3.0), Color("b8e6f7"))
	c.draw_rect(Rect2(tx, trough_y + th + 2.0, tw, 4.0), Color(0.05, 0.03, 0.01, 0.36))
	c.draw_rect(Rect2(tx - 1.0, trough_y - 1.0, tw + 2.0, th + 2.0), bam_dp)
	c.draw_rect(Rect2(tx, trough_y, tw, th), bam_dk)
	c.draw_rect(Rect2(tx, trough_y, tw, 3.0), bam_hi)
	c.draw_rect(Rect2(tx, trough_y + th - 2.0, tw, 2.0), bam_dp)
	var ch_x := tx + 5.0
	var ch_w := tw - 10.0
	c.draw_rect(Rect2(ch_x, trough_y + 4.0, ch_w, 8.0), Color("221a12"))
	var fill_w := floorf(ch_w * float(host._veranda_frac) / 2.0) * 2.0
	if fill_w > 0.0:
		var splash: float = float(host._veranda_splash)
		var water_c := Color("69a5bd").lerp(Color("f5cb6c"), splash * 0.85)
		var glint_c := Color("c8edfa").lerp(Color("fff6d1"), splash * 0.90)
		c.draw_rect(Rect2(ch_x, trough_y + 4.0, fill_w, 8.0), water_c)
		c.draw_rect(Rect2(ch_x, trough_y + 4.0, fill_w, 2.0), glint_c)
		c.draw_rect(Rect2(ch_x + maxf(0.0, fill_w - 2.0), trough_y + 4.0, 2.0, 8.0), glint_c)
	for q in [0.25, 0.50, 0.75]:
		var nx := floorf((ch_x + ch_w * q) / 2.0) * 2.0
		c.draw_rect(Rect2(nx, trough_y - 1.0, 2.0, th + 2.0), bam_dp)
		c.draw_rect(Rect2(nx + 2.0, trough_y, 1.5, th), bam_hi)
	var fulc_x := floorf((ch_x + ch_w * 0.5) / 2.0) * 2.0
	c.draw_rect(Rect2(fulc_x - 6.0, trough_y + th + 1.0, 14.0, 5.0), Color("291b12"))
	c.draw_rect(Rect2(fulc_x - 4.0, trough_y + th + 1.0, 10.0, 3.0), Color("704f35"))


static func draw_scroll_seal_stamp(host: Control) -> void:
	var c: Control = host._scroll_stamp_overlay
	if float(host._scroll_stamp_alpha) <= 0.01 or not is_instance_valid(c):
		return
	var a := clampf(float(host._scroll_stamp_alpha), 0.0, 1.0)
	var sz := 44.0
	var r := Rect2(c.size.x - sz - 14.0, 12.0, sz, sz)
	var col := Color(0.66, 0.22, 0.16, a * 0.86)
	c.draw_rect(r, col, false, 3.0)
	c.draw_rect(r.grow(-4.0), Color(col.r, col.g, col.b, a * 0.20))
	Typography.draw_text(c, Typography.HEADING, Vector2(r.position.x + 8.0, r.position.y + 29.0), GameText.camp_ui("camp_management.present.upgrade_btn_text_2"), 14, col)
