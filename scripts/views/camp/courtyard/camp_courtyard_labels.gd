extends RefCounted
## Shared pixel-aligned name and status label painter for Camp Courtyard actors and structures.

const Typography = preload("res://scripts/views/shared/widgets/typography.gd")


static func draw_name(ov: Control, foot: Vector2, label_txt: String, asleep := false) -> void:
	var font := Typography.CAPTION
	var tw := Typography.text_width(font, label_txt, 11)
	var pw := tw + 16.0
	var px := clampf(floorf(foot.x - pw * 0.5), 10.0, maxf(10.0, ov.size.x - pw - 10.0))
	var pr := Rect2(px, floorf(foot.y + 4.0), pw, 18.0)
	ov.draw_rect(Rect2(pr.position + Vector2(0, 2), pr.size), Color(0.05, 0.03, 0.02, 0.24))
	ov.draw_rect(pr, Color("202536e8") if asleep else Color("302016e8"))
	ov.draw_rect(Rect2(pr.position.x + 2.0, pr.end.y - 1.5, pr.size.x - 4.0, 1.5), Color("7b9cd0", 0.75) if asleep else Color("d9ad52", 0.75))
	Typography.draw_text(ov, font, Vector2(pr.position.x + 8.0, pr.position.y + 13.0), label_txt, 11, Color("f7ecd4"))


static func draw_speech(ov: Control, foot: Vector2, txt: String, height: float, fade := 1.0, heart := false, avoid_rects: Array[Rect2] = []) -> void:
	var font := Typography.CAPTION
	var tw := Typography.text_width(font, txt, 11)
	var bw := tw + 22.0
	var bh := 24.0
	var bx := clampf(floorf(foot.x - bw * 0.5), 14.0, maxf(14.0, ov.size.x - bw - 14.0))
	var by := clampf(floorf(foot.y - height), 44.0, ov.size.y - bh - 16.0)
	var bubble_r := Rect2(bx, by, bw, bh)
	for ar in avoid_rects:
		var padded := ar.grow(4.0)
		if bubble_r.intersects(padded):
			var above_y := floorf(padded.position.y - bh - 4.0)
			if above_y >= 44.0:
				by = above_y
				bubble_r = Rect2(bx, by, bw, bh)
			else:
				var right_x := floorf(padded.end.x + 6.0)
				if right_x + bw <= ov.size.x - 14.0:
					bx = right_x
					bubble_r = Rect2(bx, by, bw, bh)
	var paper_c := Color(0.96, 0.93, 0.85, 0.97 * fade)
	ov.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.08, 0.05, 0.03, 0.24 * fade))
	ov.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper_c)
	ov.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper_c)
	var tx := clampf(floorf(foot.x), bx + 10.0, bx + bw - 10.0)
	ov.draw_rect(Rect2(tx - 3.0, by + bh, 6.0, 2.0), paper_c)
	ov.draw_rect(Rect2(tx - 1.5, by + bh + 2.0, 3.0, 2.0), paper_c)
	var seal_c := Color(0.70, 0.24, 0.18, 0.94 * fade) if heart else Color(0.78, 0.58, 0.26, 0.90 * fade)
	ov.draw_rect(Rect2(bx + 6.0, by + 9.5, 4.5, 4.5), seal_c)
	Typography.draw_text(ov, font, Vector2(bx + 15.0, by + 16.0), txt, 11, Color(0.20, 0.16, 0.12, fade))
