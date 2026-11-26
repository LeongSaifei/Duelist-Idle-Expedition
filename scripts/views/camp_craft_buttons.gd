class_name CampCraftButtons
extends RefCounted
## Bespoke Japanese pixel-craft button & seal artifact renderer strictly for CampPage.
## Restrained subtraction discipline: one craft signifier per control, zero outer wireframe borders,
## stepped pixel wood/washi/cinnabar materiality, cast AO shadows, and top directional highlights.

const Typography = preload("res://scripts/views/typography.gd")


class CraftButtonBox extends StyleBox:
	var kind := "eave_tag"
	var state := "normal" # "normal" | "hover" | "pressed" | "disabled"
	var active := false

	func _draw(to_canvas_item: RID, rect: Rect2) -> void:
		var r := Rect2(rect.position.floor(), rect.size.floor())
		if r.size.x < 8.0 or r.size.y < 8.0:
			return
		match kind:
			"hanko_seal":
				_draw_hanko_seal(to_canvas_item, r)
			"teahouse_seal":
				_draw_teahouse_seal(to_canvas_item, r)
			"expedition_edict":
				_draw_expedition_edict(to_canvas_item, r)
			"eave_tag":
				_draw_eave_tag(to_canvas_item, r)
			"return_pass":
				_draw_return_pass(to_canvas_item, r)
			"ledger_tag":
				_draw_ledger_tag(to_canvas_item, r)
			"refresh_tag":
				_draw_refresh_tag(to_canvas_item, r)
			"cap_plaque":
				_draw_cap_plaque(to_canvas_item, r)
			"blueprint_scroll":
				_draw_blueprint_scroll(to_canvas_item, r)
			"wood_redirect":
				_draw_wood_redirect(to_canvas_item, r)
			_:
				_draw_eave_tag(to_canvas_item, r)

	static func _stepped_rect(ci: RID, r: Rect2, col: Color, step := 2.0) -> void:
		if r.size.x <= step * 2.0 or r.size.y <= step * 2.0:
			RenderingServer.canvas_item_add_rect(ci, r, col)
			return
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + step, r.position.y, r.size.x - step * 2.0, r.size.y), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, r.position.y + step, r.size.x, r.size.y - step * 2.0), col)

	static func _draw_carved_corners(ci: RID, r: Rect2, col: Color, inset := 5.0, arm := 5.0) -> void:
		var x0 := r.position.x + inset
		var y0 := r.position.y + inset
		var x1 := r.end.x - inset
		var y1 := r.end.y - inset
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y0, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y0, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.5, y0, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - 1.5, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x0, y1 - arm, 1.5, arm), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - arm, y1 - 1.5, arm, 1.5), col)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x1 - 1.5, y1 - arm, 1.5, arm), col)

	static func _draw_subtle_grain(ci: RID, r: Rect2, col: Color) -> void:
		# Ultra-restrained 4-speck paper-fiber texture inside stamped cinnabar ink
		for pt in [Vector2(0.18, 0.28), Vector2(0.36, 0.74), Vector2(0.68, 0.24), Vector2(0.82, 0.68)]:
			var px := floorf(r.position.x + r.size.x * pt.x)
			var py := floorf(r.position.y + r.size.y * pt.y)
			RenderingServer.canvas_item_add_rect(ci, Rect2(px, py, 2.0, 2.0), col)

	func _draw_hanko_seal(ci: RID, r: Rect2) -> void:
		# Pure centered hand-carved vermilion hanko stamp ("手雕朱文落款印") directly on handmade washi scroll
		if state == "disabled":
			# "未蘸印泥" — calm dry recessed impression blending seamlessly into washi paper
			var dr := Rect2(r.position + Vector2(0.0, 1.0), r.size - Vector2(0.0, 2.0))
			_stepped_rect(ci, dr, Color("e6dac2"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(dr.position.x + 2.0, dr.position.y, dr.size.x - 4.0, 1.5), Color(0.36, 0.28, 0.18, 0.14))
			RenderingServer.canvas_item_add_rect(ci, Rect2(dr.position.x + 2.0, dr.end.y - 1.5, dr.size.x - 4.0, 1.5), Color(1.0, 0.99, 0.94, 0.56))
			_draw_carved_corners(ci, dr, Color(0.56, 0.46, 0.34, 0.34), 5.0, 5.0)
			return

		var dy := 2.0 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		var sr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "hover":
			_stepped_rect(ci, sr.grow(2.0), Color(0.84, 0.32, 0.20, 0.14), 3.0)
		elif state == "pressed":
			_stepped_rect(ci, sr.grow(3.0), Color(0.68, 0.20, 0.14, 0.18), 4.0)
		else:
			_stepped_rect(ci, Rect2(sr.position + Vector2(0.0, 2.0), sr.size), Color(0.32, 0.14, 0.08, 0.22), 2.0)

		var base_c := Color("a83627") if state == "normal" else (Color("be4230") if state == "hover" else Color("85271b"))
		_stepped_rect(ci, sr, base_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color(0.98, 0.78, 0.62, 0.24 if state == "hover" else 0.16))
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.end.y - 2.0, sr.size.x - 4.0, 2.0), Color(0.28, 0.08, 0.05, 0.28))
		_draw_subtle_grain(ci, sr, Color(0.96, 0.92, 0.82, 0.12))
		_draw_carved_corners(ci, sr, Color(0.98, 0.92, 0.78, 0.38 if state == "hover" else 0.28), 5.0, 5.0)

	func _draw_teahouse_seal(ci: RID, r: Rect2) -> void:
		# Centered cinnabar contract seal with whisper-fine Mizuhiki silk threads on dark walnut folder
		var mid_y := floorf(r.position.y + r.size.y * 0.5)
		var cord_w := 14.0
		var seal_r := Rect2(r.position.x + cord_w, r.position.y, r.size.x - cord_w * 2.0, r.size.y - 2.0)

		if state == "disabled":
			RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 3.0, mid_y - 0.5, cord_w - 3.0, 1.5), Color("594230"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.end.x, mid_y - 0.5, cord_w - 3.0, 1.5), Color("594230"))
			_stepped_rect(ci, seal_r, Color("2e2016"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.position.x + 2.0, seal_r.position.y, seal_r.size.x - 4.0, 1.5), Color(0.06, 0.04, 0.02, 0.32))
			_draw_carved_corners(ci, seal_r, Color(0.55, 0.43, 0.31, 0.26), 4.0, 4.0)
			return

		var dy := 2.0 if state == "pressed" else 0.0
		seal_r.position.y += dy
		var cord_y := mid_y + dy * 0.5
		# Whisper-thin 1.5px crimson & hairline gold silk Mizuhiki threads (zero chunky gold blocks!)
		var c_red := Color("c24532") if state == "hover" else Color("9e3526")
		var c_gold := Color("e6c26e") if state == "hover" else Color("bd9242")
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 3.0, cord_y - 1.5, cord_w - 2.0, 1.5), c_red)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 6.0, cord_y + 1.0, cord_w - 5.0, 1.0), c_gold)
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.end.x - 1.0, cord_y - 1.5, cord_w - 2.0, 1.5), c_red)
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.end.x - 1.0, cord_y + 1.0, cord_w - 5.0, 1.0), c_gold)
		# Tiny 2x4 silk knot dots gripping left & right flanks of the seal
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.position.x - 2.0, cord_y - 2.0, 2.0, 4.0), c_gold)
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.end.x, cord_y - 2.0, 2.0, 4.0), c_gold)

		if state == "hover":
			_stepped_rect(ci, seal_r.grow(2.0), Color(0.95, 0.46, 0.28, 0.14), 3.0)
		elif state == "pressed":
			_stepped_rect(ci, seal_r.grow(2.0), Color(0.75, 0.24, 0.16, 0.20), 3.0)
		else:
			_stepped_rect(ci, Rect2(seal_r.position + Vector2(0.0, 2.0), seal_r.size), Color(0.05, 0.02, 0.01, 0.40), 2.0)

		var base_c := Color("a63627") if state == "normal" else (Color("be4331") if state == "hover" else Color("82261a"))
		_stepped_rect(ci, seal_r, base_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.position.x + 2.0, seal_r.position.y, seal_r.size.x - 4.0, 1.5), Color(0.98, 0.80, 0.62, 0.22))
		RenderingServer.canvas_item_add_rect(ci, Rect2(seal_r.position.x + 2.0, seal_r.end.y - 2.0, seal_r.size.x - 4.0, 2.0), Color(0.22, 0.06, 0.04, 0.36))
		_draw_subtle_grain(ci, seal_r, Color(0.96, 0.91, 0.80, 0.11))
		_draw_carved_corners(ci, seal_r, Color(0.98, 0.92, 0.78, 0.32), 4.0, 4.0)

	func _draw_expedition_edict(ci: RID, r: Rect2) -> void:
		var dy := 2.0 if state == "pressed" else 0.0
		var sr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		_stepped_rect(ci, Rect2(sr.position + Vector2(0.0, 2.0), sr.size), Color(0.18, 0.13, 0.08, 0.24), 2.0)
		var base_c := Color("38291e") if state == "normal" else (Color("4e3929") if state == "hover" else Color("291d14"))
		_stepped_rect(ci, sr, base_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 6.0, sr.position.y + 6.0, 2.5, sr.size.y - 12.0), Color("b0422f"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color(0.96, 0.85, 0.64, 0.24 if state == "hover" else 0.14))

	func _draw_eave_tag(ci: RID, r: Rect2) -> void:
		# Hanging wooden estate name-tag ("檐下悬木名札") suspended from overhead cedar rail
		var drop := 4.0 if active else 2.0
		if state == "pressed":
			drop += 1.5
		var tag_h := r.size.y - 6.0
		var tr := Rect2(r.position.x, r.position.y + drop, r.size.x, tag_h)
		var cx := floorf(r.position.x + r.size.x * 0.5)

		if active:
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 1.0, r.position.y, 2.0, drop + 1.0), Color("c44732"))
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 2.0, r.position.y + 1.0, 4.0, 2.0), Color("d9b057"))

		_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.36), 2.0)
		var wood_c := Color("4b3524f5") if active else (Color("3f2c1ef0") if state == "normal" else (Color("563e2bf8") if state == "hover" else Color("332318fa")))
		_stepped_rect(ci, tr, wood_c, 2.0)
		if active:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 3.5), Color("b0402d"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.0), Color(0.98, 0.82, 0.62, 0.38))
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 1.5, tr.position.y + 1.0, 3.0, 1.5), Color("f5dc8e"))
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.96, 0.85, 0.62, 0.28 if state == "hover" else 0.14))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.08, 0.05, 0.02, 0.36))

	func _draw_return_pass(ci: RID, r: Rect2) -> void:
		# Pure left-chamfered cedar gate-pass ("左削归庭木札") — silhouette alone conveys return direction, zero redundant icon!
		var dy := 1.5 if state == "pressed" else 0.0
		var pr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		var tip := 7.0
		var poly := PackedVector2Array([
			Vector2(pr.position.x + tip, pr.position.y),
			Vector2(pr.end.x - 2.0, pr.position.y),
			Vector2(pr.end.x, pr.position.y + 2.0),
			Vector2(pr.end.x, pr.end.y - 2.0),
			Vector2(pr.end.x - 2.0, pr.end.y),
			Vector2(pr.position.x + tip, pr.end.y),
			Vector2(pr.position.x, floorf(pr.position.y + pr.size.y * 0.5)),
		])
		var sh := PackedVector2Array()
		for pt in poly:
			sh.append(pt + Vector2(0.0, 2.0))
		RenderingServer.canvas_item_add_polygon(ci, sh, PackedColorArray([Color(0.05, 0.03, 0.01, 0.34)]))
		var wood_c := Color("412e20f2") if state == "normal" else (Color("59402cf8") if state == "hover" else Color("332318fa"))
		RenderingServer.canvas_item_add_polygon(ci, poly, PackedColorArray([wood_c]))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + tip, pr.position.y, pr.size.x - tip - 2.0, 1.5), Color(0.96, 0.85, 0.62, 0.30 if state == "hover" else 0.16))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + tip, pr.end.y - 2.0, pr.size.x - tip - 2.0, 2.0), Color(0.07, 0.04, 0.02, 0.36))

	func _draw_ledger_tag(ci: RID, r: Rect2) -> void:
		# Japanese stab-bound washi ledger tag ("和缀书脊账簿札") — spine itself is the sole icon!
		var dy := 1.5 if state == "pressed" else (1.0 if active else 0.0)
		var tr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.34), 2.0)
		var wood_c := Color("4c3625f5") if active else (Color("3f2c1ef0") if state == "normal" else (Color("563e2bf8") if state == "hover" else Color("332318fa")))
		_stepped_rect(ci, tr, wood_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y + 2.0, 5.0, tr.size.y - 4.0), Color("d6c7a9"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 1.0, tr.position.y + 7.0, 6.0, 1.5), Color("b88d42"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 1.0, tr.end.y - 9.0, 6.0, 1.5), Color("b88d42"))
		if active:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 7.0, tr.position.y, tr.size.x - 9.0, 3.0), Color("b0402d"))
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 7.0, tr.position.y, tr.size.x - 9.0, 1.5), Color(0.96, 0.85, 0.62, 0.28 if state == "hover" else 0.14))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.07, 0.04, 0.02, 0.36))

	func _draw_refresh_tag(ci: RID, r: Rect2) -> void:
		# Clean stepped dark-cedar tag letting the single refresh icon breathe with zero extra ring clutter
		var dy := 1.5 if state == "pressed" else 0.0
		var tr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state != "disabled":
			_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.34), 2.0)
		var wood_c := Color("33251bd8") if state == "disabled" else (Color("412e20f2") if state == "normal" else (Color("58402cf8") if state == "hover" else Color("332318fa")))
		_stepped_rect(ci, tr, wood_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.96, 0.85, 0.62, 0.28 if state == "hover" else 0.14))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.07, 0.04, 0.02, 0.34))

	func _draw_cap_plaque(ci: RID, r: Rect2) -> void:
		# Matching clean stepped cedar inlay for Tea House roster counter ("3/6" / "4/4 ›") — zero old 4-corner-dot clutter!
		var tr := Rect2(r.position, r.size - Vector2(0.0, 2.0))
		_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.32), 2.0)
		var wood_c := Color("563e2bf8") if state == "hover" else Color("3f2c1ef0")
		_stepped_rect(ci, tr, wood_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.96, 0.85, 0.62, 0.28 if state == "hover" else 0.14))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.07, 0.04, 0.02, 0.34))

	func _draw_blueprint_scroll(ci: RID, r: Rect2) -> void:
		var dy := 1.5 if state == "pressed" else 0.0
		var sr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		_stepped_rect(ci, Rect2(sr.position + Vector2(0.0, 2.0), sr.size), Color(0.04, 0.03, 0.02, 0.38), 2.0)
		if not active:
			var body_r := Rect2(sr.position.x + 8.0, sr.position.y + 1.0, sr.size.x - 8.0, sr.size.y - 2.0)
			var bp_c := Color("1a3559f5") if state == "normal" else (Color("244878fa") if state == "hover" else Color("132642fa"))
			_stepped_rect(ci, body_r, bp_c, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(body_r.position.x + 2.0, body_r.position.y, body_r.size.x - 4.0, 1.5), Color(0.72, 0.91, 1.0, 0.32 if state == "hover" else 0.20))
			var tube := Rect2(sr.position.x + 1.0, sr.position.y, 8.0, sr.size.y)
			RenderingServer.canvas_item_add_rect(ci, tube, Color("10223b"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tube.position.x + 1.0, tube.position.y + 1.0, 5.0, tube.size.y - 2.0), Color("284d7d"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tube.position.x + 2.0, tube.position.y + 1.0, 2.0, tube.size.y - 2.0), Color("5888bf"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tube.position.x + 2.0, sr.position.y - 1.5, 4.0, 2.0), Color("d9ad52"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tube.position.x + 2.0, sr.end.y - 0.5, 4.0, 2.0), Color("d9ad52"))
		else:
			var wood_c := Color("4a3322f5") if state == "normal" else (Color("61432dfa") if state == "hover" else Color("382619fa"))
			_stepped_rect(ci, sr, wood_c, 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 1.5), Color(0.98, 0.86, 0.56, 0.36 if state == "hover" else 0.22))
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.end.y - 2.0, sr.size.x - 4.0, 2.0), Color(0.08, 0.05, 0.02, 0.38))
			var lx := sr.position.x + 10.0
			var ly := floorf(sr.position.y + (sr.size.y - 10.0) * 0.5)
			RenderingServer.canvas_item_add_rect(ci, Rect2(lx - 2.0, ly - 1.0, 10.0, 12.0), Color(0.98, 0.78, 0.34, 0.20))
			RenderingServer.canvas_item_add_rect(ci, Rect2(lx + 1.0, ly - 1.0, 4.0, 1.5), Color("291c12"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(lx, ly + 0.5, 6.0, 9.0), Color("f5c869"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(lx + 1.5, ly + 2.0, 3.0, 6.0), Color("fff4cf"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(lx + 1.0, ly + 9.5, 4.0, 1.5), Color("291c12"))

	func _draw_wood_redirect(ci: RID, r: Rect2) -> void:
		var dy := 1.5 if state == "pressed" else 0.0
		var pr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		var tip := 8.0
		var poly := PackedVector2Array([
			Vector2(pr.position.x + 2.0, pr.position.y),
			Vector2(pr.end.x - tip, pr.position.y),
			Vector2(pr.end.x, floorf(pr.position.y + pr.size.y * 0.5)),
			Vector2(pr.end.x - tip, pr.end.y),
			Vector2(pr.position.x + 2.0, pr.end.y),
			Vector2(pr.position.x, pr.end.y - 2.0),
			Vector2(pr.position.x, pr.position.y + 2.0),
		])
		var sh := PackedVector2Array()
		for pt in poly:
			sh.append(pt + Vector2(0.0, 2.0))
		RenderingServer.canvas_item_add_polygon(ci, sh, PackedColorArray([Color(0.04, 0.02, 0.01, 0.40)]))
		var wood_c := Color("543925") if state == "normal" else (Color("6e4b32") if state == "hover" else Color("3d291a"))
		RenderingServer.canvas_item_add_polygon(ci, poly, PackedColorArray([wood_c]))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - tip - 2.0, 1.5), Color(0.96, 0.84, 0.58, 0.32 if state == "hover" else 0.20))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.end.y - 2.0, pr.size.x - tip - 2.0, 2.0), Color(0.06, 0.03, 0.01, 0.38))


static func _make_box(kind: String, state: String, pad_l: float, pad_t: float, pad_r: float, pad_b: float, active := false) -> CraftButtonBox:
	var box := CraftButtonBox.new()
	box.kind = kind
	box.state = state
	box.active = active
	var press_shift := 2.0 if state == "pressed" else 0.0
	box.content_margin_left = pad_l
	box.content_margin_right = pad_r
	box.content_margin_top = pad_t + press_shift
	box.content_margin_bottom = maxf(1.0, pad_b - press_shift * 0.5)
	return box


static func _apply_boxes(btn: Button, kind: String, pad_l: float, pad_t: float, pad_r: float, pad_b: float, active := false) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", _make_box(kind, "normal", pad_l, pad_t, pad_r, pad_b, active))
	btn.add_theme_stylebox_override("hover", _make_box(kind, "hover", pad_l, pad_t, pad_r, pad_b, active))
	btn.add_theme_stylebox_override("pressed", _make_box(kind, "pressed", pad_l, pad_t, pad_r, pad_b, active))
	btn.add_theme_stylebox_override("hover_pressed", _make_box(kind, "pressed", pad_l, pad_t, pad_r, pad_b, active))
	btn.add_theme_stylebox_override("disabled", _make_box(kind, "disabled", pad_l, pad_t, pad_r, pad_b, active))


static func style_hanko_seal(btn: Button) -> void:
	btn.icon = null
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 16)
	_apply_boxes(btn, "hanko_seal", 22.0, 5.0, 22.0, 6.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fbf3e0"))
	btn.add_theme_color_override("font_disabled_color", Color("7a6b58"))
	btn.set_meta("camp_button_kind", "hanko_seal")


static func style_teahouse_seal(btn: Button) -> void:
	btn.icon = null
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 15)
	_apply_boxes(btn, "teahouse_seal", 24.0, 5.0, 24.0, 6.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fbf3e0"))
	btn.add_theme_color_override("font_disabled_color", Color("9e8b74"))
	btn.set_meta("camp_button_kind", "teahouse_seal")


static func style_wood_redirect(btn: Button) -> void:
	btn.icon = null
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 14)
	_apply_boxes(btn, "wood_redirect", 18.0, 5.0, 22.0, 6.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fae5ad"))
	btn.add_theme_color_override("font_disabled_color", Color("9e8b74"))
	btn.set_meta("camp_button_kind", "wood_redirect")


static func style_expedition_edict(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 15)
	_apply_boxes(btn, "expedition_edict", 20.0, 5.0, 18.0, 6.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("f7ecd4"))
	btn.add_theme_color_override("icon_normal_color", Color("f2d58f"))
	btn.add_theme_color_override("icon_hover_color", Color("fff0be"))
	btn.set_meta("camp_button_kind", "expedition_edict")


static func style_eave_tag(btn: Button, active: bool) -> void:
	btn.add_theme_font_size_override("font_size", 12)
	var top_pad := 9.0 if active else 6.0
	var bot_pad := 4.0 if active else 7.0
	_apply_boxes(btn, "eave_tag", 12.0, top_pad, 12.0, bot_pad, active)
	btn.add_theme_color_override("font_color", Color("fae6b2") if active else Color("f2e8d2"))
	btn.add_theme_color_override("font_hover_color", Color("fff3cc"))
	btn.add_theme_color_override("font_pressed_color", Color("f5dc8e"))
	btn.set_meta("camp_button_kind", "eave_tag")


static func style_return_pass(btn: Button) -> void:
	btn.icon = null
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "return_pass", 16.0, 4.0, 12.0, 5.0)
	btn.add_theme_color_override("font_color", Color("f5ebd6"))
	btn.add_theme_color_override("font_hover_color", Color("fae29c"))
	btn.add_theme_color_override("font_pressed_color", Color("f4d88c"))
	btn.set_meta("camp_button_kind", "return_pass")


static func style_ledger_tag(btn: Button, active: bool) -> void:
	btn.icon = null
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "ledger_tag", 16.0, 4.0, 12.0, 5.0, active)
	btn.add_theme_color_override("font_color", Color("fae6b2") if active else Color("f5ebd6"))
	btn.add_theme_color_override("font_hover_color", Color("fae29c"))
	btn.add_theme_color_override("font_pressed_color", Color("f4d88c"))
	btn.set_meta("camp_button_kind", "ledger_tag")


static func style_refresh_tag(btn: Button) -> void:
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "refresh_tag", 11.0, 4.0, 11.0, 5.0)
	btn.add_theme_color_override("font_color", Color("f5ebd6"))
	btn.add_theme_color_override("font_hover_color", Color("fae29c"))
	btn.add_theme_color_override("font_pressed_color", Color("f4d88c"))
	btn.add_theme_color_override("font_disabled_color", Color("8a7865"))
	btn.add_theme_color_override("icon_normal_color", Color("ebd9b5"))
	btn.add_theme_color_override("icon_hover_color", Color("fae29c"))
	btn.add_theme_color_override("icon_disabled_color", Color("8a7865"))
	btn.set_meta("camp_button_kind", "refresh_tag")


static func style_cap_plaque(panel: PanelContainer, hovered := false) -> void:
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", _make_box("cap_plaque", "hover" if hovered else "normal", 10.0, 4.0, 10.0, 5.0))


static func style_quiet_close(btn: Button) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	btn.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	btn.add_theme_stylebox_override("hover", _make_box("refresh_tag", "hover", 4.0, 1.0, 4.0, 2.0))
	btn.add_theme_stylebox_override("pressed", _make_box("refresh_tag", "pressed", 4.0, 1.0, 4.0, 2.0))
	btn.add_theme_color_override("font_color", Color("d8c39f"))
	btn.add_theme_color_override("font_hover_color", Color("fae098"))


static func style_blueprint_tag(btn: Button, is_blueprint_active: bool) -> void:
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 13)
	_apply_boxes(btn, "blueprint_scroll", 22.0, 4.0, 14.0, 5.0, is_blueprint_active)
	if not is_blueprint_active:
		btn.add_theme_color_override("font_color", Color("e4f4ff"))
		btn.add_theme_color_override("font_hover_color", Color("ffffff"))
		btn.add_theme_color_override("font_pressed_color", Color("bae0ff"))
	else:
		btn.add_theme_color_override("font_color", Color("fbf1dc"))
		btn.add_theme_color_override("font_hover_color", Color("fae29c"))
		btn.add_theme_color_override("font_pressed_color", Color("f5d27a"))
	btn.set_meta("camp_button_kind", "blueprint_scroll")


static func draw_eave_rail(canvas: Control) -> void:
	var s := canvas.size
	if s.x < 40.0 or s.y < 10.0:
		return
	var rx := -6.0
	var rw := s.x + 12.0
	canvas.draw_rect(Rect2(rx + 1.0, 4.0, rw - 2.0, 3.0), Color(0.05, 0.03, 0.01, 0.34))
	canvas.draw_rect(Rect2(rx, 0.0, rw, 5.0), Color("2b1c12"))
	canvas.draw_rect(Rect2(rx + 2.0, 1.0, rw - 4.0, 2.5), Color("543925"))
	canvas.draw_rect(Rect2(rx + 2.0, 1.0, rw - 4.0, 1.0), Color(0.88, 0.72, 0.48, 0.30))
	canvas.draw_rect(Rect2(rx, 1.0, 3.0, 3.0), Color("c99b42"))
	canvas.draw_rect(Rect2(rx + rw - 3.0, 1.0, 3.0, 3.0), Color("c99b42"))
