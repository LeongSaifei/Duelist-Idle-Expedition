class_name CampCraftButtons
extends RefCounted
## Bespoke Japanese pixel-craft button & seal artifact renderer strictly for CampPage.
## Restrained subtraction discipline: one craft signifier per control, zero outer wireframe borders,
## stepped pixel wood/washi/cinnabar materiality, cast AO shadows, and top directional highlights.

const Typography = preload("res://scripts/views/shared/typography.gd")
const UI_THEME_PATH := "res://scripts/views/shared/ui_theme.gd"


static func _set_dark_icon_surface(btn: Button) -> void:
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ui_theme := load(UI_THEME_PATH)
	if ui_theme != null:
		ui_theme.set_icon_surface(btn, &"dark")


const TEAHOUSE_SEAL_INSET := 14.0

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
			"room_charm":
				_draw_room_charm(to_canvas_item, r)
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
			"tea_poke_tag":
				_draw_tea_poke_tag(to_canvas_item, r)
			"gift_furoshiki":
				_draw_gift_furoshiki(to_canvas_item, r)
			"moment_ema":
				_draw_moment_ema(to_canvas_item, r)
			"codex_booklet":
				_draw_codex_booklet(to_canvas_item, r)
			"play_bamboo":
				_draw_play_bamboo(to_canvas_item, r)
			"favor_slip":
				_draw_favor_slip(to_canvas_item, r)
			"tea_gather_tag":
				_draw_tea_gather_tag(to_canvas_item, r)
			"tile_bamboo_play":
				_draw_tile_bamboo_play(to_canvas_item, r)
			"tile_furoshiki_gift":
				_draw_tile_furoshiki_gift(to_canvas_item, r)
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
			# "未蘸印泥" — calm dry recessed impression blending seamlessly into washi paper (exact same y anchor as active seal)
			var dr := Rect2(r.position, r.size - Vector2(0.0, 2.0))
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
		var cord_w := TEAHOUSE_SEAL_INSET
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

	func _draw_room_charm(ci: RID, r: Rect2) -> void:
		# Sculpted Japanese 5-sided gabled hanging wooden charm ("切妻悬木器物札") for icon-first room switcher!
		var drop := 5.0 if active else 3.0
		if state == "pressed":
			drop += 1.5
		var top_y := r.position.y + drop
		var bot_y := r.end.y - 2.0
		var lx := r.position.x + 2.0
		var rx := r.end.x - 2.0
		var cx := floorf((lx + rx) * 0.5)
		var roof_h := 6.0

		# Braided silk/hemp hanging cord connecting overhead cedar beam to charm apex eyelet
		var cord_c := Color("c94933") if active else Color("d8c094")
		RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 1.0, r.position.y, 2.0, drop + 2.0), cord_c)
		if active:
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 2.5, r.position.y + 1.0, 5.0, 2.0), Color("e6c26e"))

		# 5-sided gabled Edo wooden charm silhouette (chamfered roof shoulders + solid cedar tablet)
		var poly := PackedVector2Array([
			Vector2(cx, top_y),
			Vector2(rx, top_y + roof_h),
			Vector2(rx, bot_y - 2.0),
			Vector2(rx - 2.0, bot_y),
			Vector2(lx + 2.0, bot_y),
			Vector2(lx, bot_y - 2.0),
			Vector2(lx, top_y + roof_h),
		])
		var sh := PackedVector2Array()
		for pt in poly:
			sh.append(pt + Vector2(0.0, 2.5))
		RenderingServer.canvas_item_add_polygon(ci, sh, PackedColorArray([Color(0.05, 0.03, 0.01, 0.44)]))

		var wood_c := Color("563c27f8") if active else (Color("3e2b1df2") if state == "normal" else (Color("573f2bf8") if state == "hover" else Color("302116fa")))
		RenderingServer.canvas_item_add_polygon(ci, poly, PackedColorArray([wood_c]))

		# Subtle carved vertical wood grain & warm inset lacquer recess behind the pixel icon
		var inset_r := Rect2(lx + 3.0, top_y + roof_h + 2.0, (rx - lx) - 6.0, (bot_y - top_y - roof_h) - 6.0)
		if inset_r.size.x > 6.0 and inset_r.size.y > 6.0:
			var rec_c := Color("69492ef0") if active else (Color("483222d8") if state == "hover" else Color("332317c8"))
			RenderingServer.canvas_item_add_rect(ci, inset_r, rec_c)
			RenderingServer.canvas_item_add_rect(ci, Rect2(inset_r.position.x, inset_r.position.y, inset_r.size.x, 1.0), Color(0.98, 0.86, 0.62, 0.22 if active else 0.10))

		# Gabled vermilion lacquer crown when active; warm sunlit bevel when idle/hover
		if active:
			var roof_poly := PackedVector2Array([
				Vector2(cx, top_y),
				Vector2(rx, top_y + roof_h),
				Vector2(rx, top_y + roof_h + 2.5),
				Vector2(cx, top_y + 2.5),
				Vector2(lx, top_y + roof_h + 2.5),
				Vector2(lx, top_y + roof_h),
			])
			RenderingServer.canvas_item_add_polygon(ci, roof_poly, PackedColorArray([Color("b8402d")]))
		else:
			var rim_c := Color(0.96, 0.84, 0.60, 0.34 if state == "hover" else 0.18)
			RenderingServer.canvas_item_add_line(ci, Vector2(lx + 1.0, top_y + roof_h), Vector2(cx, top_y + 0.5), rim_c, 1.5)
			RenderingServer.canvas_item_add_line(ci, Vector2(cx, top_y + 0.5), Vector2(rx - 1.0, top_y + roof_h), rim_c, 1.5)

		# Drilled brass eyelet ring at apex + bottom cedar thickness bevel
		RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 1.5, top_y + 3.0, 3.0, 3.0), Color("d9b057") if (active or state == "hover") else Color("a88446"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 0.5, top_y + 4.0, 1.0, 1.0), Color("24170e"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(lx + 2.0, bot_y - 2.0, (rx - lx) - 4.0, 2.0), Color(0.08, 0.05, 0.02, 0.42))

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

	func _draw_tea_poke_tag(ci: RID, r: Rect2) -> void:
		# Notched cedar tea-house fuda ("茶事木札") with a pine-green braided silk tassel for free playful pokes
		var dy := 1.5 if state == "pressed" else (-0.5 if state == "hover" else 0.0)
		var tr := Rect2(r.position.x + 8.0, r.position.y + dy, r.size.x - 16.0, r.size.y - 2.0)
		var mid_y := floorf(tr.position.y + tr.size.y * 0.5)
		# Delicate moss-jade silk cord holding the cedar tag on left & right flanks
		var cord_c := Color("6fa06b") if state == "hover" else Color("547a52")
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x + 2.0, mid_y - 1.0, 7.0, 2.0), cord_c)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.end.x - 1.0, mid_y - 1.0, 7.0, 2.0), cord_c)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x - 1.0, mid_y - 2.0, 2.0, 4.0), Color("d9ad52"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.end.x - 1.0, mid_y - 2.0, 2.0, 4.0), Color("d9ad52"))
		# Cast shadow + stepped cedar plaque
		_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.05, 0.03, 0.01, 0.36), 2.0)
		var wood_c := Color("4e3725") if state == "normal" else (Color("634731") if state == "hover" else Color("3a281b"))
		_stepped_rect(ci, tr, wood_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.96, 0.86, 0.64, 0.28 if state == "hover" else 0.16))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.08, 0.05, 0.02, 0.38))
		_draw_carved_corners(ci, tr, Color(0.86, 0.74, 0.50, 0.26), 4.0, 4.0)

	func _draw_gift_furoshiki(ci: RID, r: Rect2) -> void:
		# Folded handmade washi gift parcel ("风吕敷礼帖") wrapped with a Mizuhiki silk band & optional Daily Wish origami Noshi
		var dy := 1.5 if state == "pressed" else (-0.5 if state == "hover" else 0.0)
		var pr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			_stepped_rect(ci, pr, Color("dfd3ba"), 2.0)
			# Quiet faded vertical ribbon track
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 8.0, pr.position.y + 2.0, 3.0, pr.size.y - 4.0), Color("b8a78b"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 1.5), Color(0.36, 0.28, 0.18, 0.12))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.end.y - 1.5, pr.size.x - 4.0, 1.5), Color(1.0, 0.99, 0.94, 0.48))
			return
		# Subtle soft paper shadow
		if state == "hover":
			_stepped_rect(ci, pr.grow(1.5), Color(0.84, 0.62, 0.24, 0.18 if active else 0.10), 2.0)
		else:
			_stepped_rect(ci, Rect2(pr.position + Vector2(0.0, 2.0), pr.size), Color(0.24, 0.17, 0.10, 0.22), 2.0)
		var paper_c := Color("f8efd8") if active else Color("ece1c9")
		if state == "hover":
			paper_c = Color("fff7e3") if active else Color("f6ecd6")
		elif state == "pressed":
			paper_c = Color("e8dcc2") if active else Color("dfd2b8")
		_stepped_rect(ci, pr, paper_c, 2.0)
		# Top sunlit paper lip & bottom warm fold shadow
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 1.5), Color(1.0, 0.98, 0.92, 0.72))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.end.y - 2.0, pr.size.x - 4.0, 2.0), Color(0.55, 0.44, 0.30, 0.24))
		# Left vertical Mizuhiki silk gift ribbon (crimson + gold filament + woven center knot)
		var rib_x := pr.position.x + 8.0
		var rib_red := Color("c24330") if active else Color("a34636")
		var rib_gold := Color("e2b34f") if active else Color("c4974b")
		RenderingServer.canvas_item_add_rect(ci, Rect2(rib_x, pr.position.y + 1.0, 3.0, pr.size.y - 2.0), rib_red)
		RenderingServer.canvas_item_add_rect(ci, Rect2(rib_x + 3.5, pr.position.y + 1.0, 1.5, pr.size.y - 2.0), rib_gold)
		var ky := floorf(pr.position.y + pr.size.y * 0.5)
		RenderingServer.canvas_item_add_rect(ci, Rect2(rib_x - 1.0, ky - 2.5, 7.0, 5.0), rib_gold)
		RenderingServer.canvas_item_add_rect(ci, Rect2(rib_x + 0.5, ky - 1.5, 4.0, 3.0), rib_red)
		# Daily Wish ceremonial origami Noshi (熨斗) corner fold on upper-right!
		if active:
			var nx := pr.end.x - 14.0
			var ny := pr.position.y + 2.0
			var tri := PackedVector2Array([
				Vector2(nx, ny),
				Vector2(pr.end.x - 2.0, ny),
				Vector2(pr.end.x - 2.0, ny + 12.0),
			])
			RenderingServer.canvas_item_add_polygon(ci, tri, PackedColorArray([Color("c4422f")]))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.end.x - 8.0, ny + 3.0, 4.0, 4.0), Color("f7dc8e"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 2.0), Color(0.88, 0.67, 0.25, 0.55))

	func _draw_moment_ema(ci: RID, r: Rect2) -> void:
		# Stepped-pixel pentagonal Japanese Wooden Ema Votive Plaque ("天时绘马札") for rare weather/festival moments!
		var dy := 1.5 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		var peak_h := 9.0
		var er := Rect2(r.position.x, r.position.y + dy, r.size.x, r.size.y - 2.0)
		var cx := floorf(er.position.x + er.size.x * 0.5)
		var poly := PackedVector2Array([
			Vector2(cx, er.position.y),
			Vector2(er.end.x - 2.0, er.position.y + peak_h),
			Vector2(er.end.x, er.position.y + peak_h + 2.0),
			Vector2(er.end.x, er.end.y - 2.0),
			Vector2(er.end.x - 2.0, er.end.y),
			Vector2(er.position.x + 2.0, er.end.y),
			Vector2(er.position.x, er.end.y - 2.0),
			Vector2(er.position.x, er.position.y + peak_h + 2.0),
			Vector2(er.position.x + 2.0, er.position.y + peak_h),
		])
		if state != "disabled":
			var sh := PackedVector2Array()
			for pt in poly:
				sh.append(pt + Vector2(0.0, 2.0))
			RenderingServer.canvas_item_add_polygon(ci, sh, PackedColorArray([Color(0.10, 0.08, 0.06, 0.28)]))
		var base_c := Color("2e4057") if state == "normal" else (Color("3a5270") if state == "hover" else (Color("223042") if state == "pressed" else Color("cdc3ae")))
		RenderingServer.canvas_item_add_polygon(ci, poly, PackedColorArray([base_c]))
		if state != "disabled":
			# Warm painted twilight horizon glow along bottom edge of the Ema board
			RenderingServer.canvas_item_add_rect(ci, Rect2(er.position.x + 3.0, er.end.y - 6.0, er.size.x - 6.0, 4.0), Color(0.88, 0.65, 0.34, 0.22 if state == "hover" else 0.15))
			# Miniature painted celestials/cloud flecks flanking the Ema inscription
			var my := floorf(er.position.y + peak_h + (er.size.y - peak_h) * 0.5)
			RenderingServer.canvas_item_add_rect(ci, Rect2(er.position.x + 12.0, my - 3.0, 4.0, 4.0), Color(0.97, 0.84, 0.50, 0.72))
			RenderingServer.canvas_item_add_rect(ci, Rect2(er.position.x + 14.0, my - 3.0, 2.0, 3.0), base_c)
			RenderingServer.canvas_item_add_rect(ci, Rect2(er.end.x - 16.0, my - 2.0, 2.0, 2.0), Color(0.97, 0.84, 0.50, 0.65))
			RenderingServer.canvas_item_add_rect(ci, Rect2(er.end.x - 13.0, my + 1.0, 2.0, 2.0), Color(0.94, 0.68, 0.48, 0.55))
			# Golden painted roof ridge trim
			RenderingServer.canvas_item_add_line(ci, Vector2(er.position.x + 3.0, er.position.y + peak_h + 0.5), Vector2(cx, er.position.y + 1.0), Color(0.95, 0.80, 0.45, 0.68 if state == "hover" else 0.46), 1.5)
			RenderingServer.canvas_item_add_line(ci, Vector2(cx, er.position.y + 1.0), Vector2(er.end.x - 3.0, er.position.y + peak_h + 0.5), Color(0.95, 0.80, 0.45, 0.68 if state == "hover" else 0.46), 1.5)
			# Braided vermilion shrine hanging knot at the Ema apex hole
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 2.0, er.position.y + 4.0, 4.0, 3.0), Color("182230"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 5.0, er.position.y + 3.0, 10.0, 2.0), Color("cc4835"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 1.0, er.position.y + 2.0, 2.0, 4.0), Color("f5d27a"))
			_draw_carved_corners(ci, Rect2(er.position.x, er.position.y + peak_h, er.size.x, er.size.y - peak_h), Color(0.95, 0.84, 0.56, 0.28), 4.0, 4.0)
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(cx - 2.0, er.position.y + 4.0, 4.0, 3.0), Color("9e9078"))

	func _draw_codex_booklet(ci: RID, r: Rect2) -> void:
		# Miniature stab-bound Japanese washi booklet tag ("邻里和缀小册") for the footer Codex link
		var dy := 1.0 if state == "pressed" else 0.0
		var br := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 1.0))
		if state == "hover" or state == "pressed":
			_stepped_rect(ci, br, Color("563d29f2") if state == "hover" else Color("332318f8"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 2.0, br.position.y, br.size.x - 4.0, 1.0), Color(0.96, 0.84, 0.56, 0.34))
		else:
			_stepped_rect(ci, br, Color("432e1fd4"), 2.0)
		# Tiny stab-bound washi book spine with two gold silk bindings on the left
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 3.0, br.position.y + 3.0, 4.5, br.size.y - 6.0), Color("e6d7ba"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 2.0, br.position.y + 6.0, 6.0, 1.5), Color("c49742"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 2.0, br.end.y - 8.0, 6.0, 1.5), Color("c49742"))

	func _draw_play_bamboo(ci: RID, r: Rect2) -> void:
		# Jade-bamboo game counter slip ("雅玩青竹签") with twin carved bamboo node bands
		var dy := 1.5 if state == "pressed" else (-0.5 if state == "hover" else 0.0)
		var br := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			_stepped_rect(ci, br, Color("dfd4bc"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 12.0, br.position.y + 3.0, 2.0, br.size.y - 6.0), Color("bcae94"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(br.end.x - 14.0, br.position.y + 3.0, 2.0, br.size.y - 6.0), Color("bcae94"))
			return
		_stepped_rect(ci, Rect2(br.position + Vector2(0.0, 2.0), br.size), Color(0.14, 0.22, 0.14, 0.28), 2.0)
		var base_c := Color("46664f") if state == "normal" else (Color("567c60") if state == "hover" else Color("364f3d"))
		_stepped_rect(ci, br, base_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 2.0, br.position.y, br.size.x - 4.0, 1.5), Color(0.84, 0.96, 0.80, 0.34 if state == "hover" else 0.22))
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 2.0, br.end.y - 2.0, br.size.x - 4.0, 2.0), Color(0.14, 0.24, 0.16, 0.38))
		# Twin bamboo joint ridges (竹节) & tiny golden flower accent
		var node_c := Color("7ca678") if state == "hover" else Color("648a62")
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 11.0, br.position.y + 2.0, 2.0, br.size.y - 4.0), node_c)
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.end.x - 13.0, br.position.y + 2.0, 2.0, br.size.y - 4.0), node_c)
		var cy := floorf(br.position.y + br.size.y * 0.5)
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position.x + 4.5, cy - 1.5, 3.0, 3.0), Color("f5da8e"))

	func _draw_favor_slip(ci: RID, r: Rect2) -> void:
		# Pale cedar errand slip tied with an indigo hemp cord ("靛绳托付木签") for daily neighbor barter favors
		var dy := 1.5 if state == "pressed" else (-0.5 if state == "hover" else 0.0)
		var sr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			_stepped_rect(ci, sr, Color("ddd2ba"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 7.0, sr.position.y + 2.0, 3.0, sr.size.y - 4.0), Color("969fa8"))
			return
		_stepped_rect(ci, Rect2(sr.position + Vector2(0.0, 2.0), sr.size), Color(0.18, 0.16, 0.12, 0.24), 2.0)
		var paper_c := Color("e9e6da") if state == "normal" else (Color("f4f1e6") if state == "hover" else Color("dad6c8"))
		_stepped_rect(ci, sr, paper_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 2.0), Color(0.32, 0.46, 0.64, 0.50 if state == "hover" else 0.34))
		# Indigo hemp cord tie on left edge + subtle brass eyelet
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 7.0, sr.position.y + 2.0, 3.5, sr.size.y - 4.0), Color("365273"))
		var cy := floorf(sr.position.y + sr.size.y * 0.5)
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 5.5, cy - 2.5, 6.5, 5.0), Color("293f59"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(sr.position.x + 7.5, cy - 1.0, 2.5, 2.0), Color("e6c26e"))

	func _draw_tea_gather_tag(ci: RID, r: Rect2) -> void:
		# Floating dark-cedar tea-kettle gathering plaque ("围炉煮茶木札") with glowing brazier dot
		var dy := 1.5 if state == "pressed" else (-0.5 if state == "hover" else 0.0)
		var tr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state != "disabled":
			_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.04, 0.02, 0.01, 0.40), 2.0)
		var wood_c := Color("33241ad6") if state == "disabled" else (Color("483121f2") if state == "normal" else (Color("5e412cfa") if state == "hover" else Color("362418fa")))
		_stepped_rect(ci, tr, wood_c, 2.0)
		if state != "disabled":
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.98, 0.82, 0.50, 0.38 if state == "hover" else 0.24))
			var cy := floorf(tr.position.y + tr.size.y * 0.5)
			# Miniature cast-iron teapot & ember dot on the left margin
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 9.0, cy - 3.0, 7.0, 6.0), Color("282426"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 10.0, cy - 4.0, 5.0, 1.5), Color("6e686b"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 16.0, cy - 1.5, 2.0, 2.0), Color("282426"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 10.0, cy + 3.5, 5.0, 2.0), Color("ff9e42"))
		else:
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.0), Color(0.84, 0.72, 0.52, 0.14))

	func _draw_tile_bamboo_play(ci: RID, r: Rect2) -> void:
		# Square-ish Carved Pale-Bamboo Game Tile ("青竹雅玩格") — cohesive warm bamboo-washi harmony
		var dy := 1.5 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		var tr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			_stepped_rect(ci, tr, Color("e3d8c1"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 4.0), Color("b8b5a0"))
			return
		_stepped_rect(ci, Rect2(tr.position + Vector2(0.0, 2.0), tr.size), Color(0.20, 0.24, 0.16, 0.20), 2.0)
		var body_c := Color("e5ebd9") if state == "normal" else (Color("eff5e4") if state == "hover" else Color("d6dec8"))
		_stepped_rect(ci, tr, body_c, 2.0)
		# Calm bamboo-jade top cap & carved joint line
		var cap_c := Color("4f6e55") if state == "normal" else (Color("5e8265") if state == "hover" else Color("3e5743"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 5.0), cap_c)
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.position.y, tr.size.x - 4.0, 1.5), Color(0.84, 0.96, 0.80, 0.34))
		# Twin subtle vertical bamboo grain veins & golden flower dot
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 7.0, tr.position.y + 8.0, 1.5, tr.size.y - 13.0), Color(0.46, 0.58, 0.44, 0.28))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.end.x - 8.5, tr.position.y + 8.0, 1.5, tr.size.y - 13.0), Color(0.46, 0.58, 0.44, 0.28))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 6.0, tr.position.y + 1.5, 3.0, 2.0), Color("f5dc8e"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(tr.position.x + 2.0, tr.end.y - 2.0, tr.size.x - 4.0, 2.0), Color(0.32, 0.42, 0.30, 0.26))

	func _draw_tile_furoshiki_gift(ci: RID, r: Rect2) -> void:
		# Square-ish Folded Washi Furoshiki Gift Parcel ("水引风吕敷赠礼包") with optional Daily Wish origami Noshi corner!
		var dy := 1.5 if state == "pressed" else (-1.0 if state == "hover" else 0.0)
		var pr := Rect2(r.position + Vector2(0.0, dy), r.size - Vector2(0.0, 2.0))
		if state == "disabled":
			_stepped_rect(ci, pr, Color("e3d8c1"), 2.0)
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 8.0, pr.position.y + 2.0, 2.5, pr.size.y - 4.0), Color("c4b49a"))
			return
		if state == "hover" and active:
			_stepped_rect(ci, pr.grow(1.5), Color(0.88, 0.65, 0.24, 0.22), 2.0)
		else:
			_stepped_rect(ci, Rect2(pr.position + Vector2(0.0, 2.0), pr.size), Color(0.24, 0.17, 0.10, 0.20), 2.0)
		var paper_c := Color("f8efd8") if active else Color("eee3cb")
		if state == "hover":
			paper_c = Color("fff7e3") if active else Color("f7eed9")
		elif state == "pressed":
			paper_c = Color("e8dcc0") if active else Color("dfd3b8")
		_stepped_rect(ci, pr, paper_c, 2.0)
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 1.5), Color(1.0, 0.98, 0.92, 0.78))
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.end.y - 2.0, pr.size.x - 4.0, 2.0), Color(0.55, 0.44, 0.30, 0.24))
		# Delicate Mizuhiki vertical crimson+gold ribbon + bottom cross-filament + woven knot
		var rx := pr.position.x + 7.0
		var ry := pr.end.y - 9.0
		var rib_red := Color("c24330") if active else Color("a34636")
		var rib_gold := Color("e2b34f") if active else Color("c4974b")
		RenderingServer.canvas_item_add_rect(ci, Rect2(rx, pr.position.y + 1.0, 2.5, pr.size.y - 2.0), rib_red)
		RenderingServer.canvas_item_add_rect(ci, Rect2(rx + 2.5, pr.position.y + 1.0, 1.0, pr.size.y - 2.0), rib_gold)
		RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 1.0, ry, pr.size.x - 2.0, 1.5), Color(rib_gold.r, rib_gold.g, rib_gold.b, 0.52))
		RenderingServer.canvas_item_add_rect(ci, Rect2(rx - 1.5, ry - 2.0, 6.0, 5.0), rib_gold)
		RenderingServer.canvas_item_add_rect(ci, Rect2(rx, ry - 1.0, 3.0, 3.0), rib_red)
		# Daily Wish ceremonial folded Noshi (熨斗纸) origami corner in upper-right!
		if active:
			var nx := pr.end.x - 16.0
			var ny := pr.position.y + 1.5
			var tri := PackedVector2Array([
				Vector2(nx, ny),
				Vector2(pr.end.x - 1.5, ny),
				Vector2(pr.end.x - 1.5, ny + 14.0),
			])
			RenderingServer.canvas_item_add_polygon(ci, tri, PackedColorArray([Color("c4422f")]))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.end.x - 9.0, ny + 3.0, 4.0, 4.0), Color("f7dc8e"))
			RenderingServer.canvas_item_add_rect(ci, Rect2(pr.position.x + 2.0, pr.position.y, pr.size.x - 4.0, 2.0), Color(0.88, 0.67, 0.25, 0.58))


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
	_apply_boxes(btn, "hanko_seal", 22.0, 5.0, 22.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fbf3e0"))
	btn.add_theme_color_override("font_disabled_color", Color("7a6b58"))
	btn.set_meta("camp_button_kind", "hanko_seal")


static func style_teahouse_seal(btn: Button) -> void:
	btn.icon = null
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 15)
	_apply_boxes(btn, "teahouse_seal", 24.0, 5.0, 24.0, 7.0)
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
	_apply_boxes(btn, "expedition_edict", 20.0, 5.0, 18.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("f7ecd4"))
	_set_dark_icon_surface(btn)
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


static func style_room_charm(btn: Button, active: bool) -> void:
	var top_pad := 12.0 if active else 10.0
	var bot_pad := 5.0 if active else 7.0
	_apply_boxes(btn, "room_charm", 8.0, top_pad, 8.0, bot_pad, active)
	btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	btn.add_theme_color_override("icon_normal_color", Color("fff6de") if active else Color("e6d6b8"))
	btn.add_theme_color_override("icon_hover_color", Color("ffffff"))
	btn.add_theme_color_override("icon_pressed_color", Color("fae4aa"))
	btn.add_theme_color_override("icon_hover_pressed_color", Color("ffffff"))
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
	_set_dark_icon_surface(btn)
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


static func style_tea_poke_tag(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 13)
	_apply_boxes(btn, "tea_poke_tag", 20.0, 5.0, 20.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("f5ebd6") if st != "font_hover_color" else Color("fae29c"))
	btn.add_theme_color_override("font_disabled_color", Color("8f7d67"))
	btn.set_meta("camp_button_kind", "tea_poke_tag")


static func style_gift_furoshiki(btn: Button, is_wish := false) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "gift_furoshiki", 20.0, 6.0, 14.0, 8.0, is_wish)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("342519"))
	btn.add_theme_color_override("font_disabled_color", Color("7d6e5b"))
	btn.add_theme_color_override("icon_normal_color", Color.WHITE)
	btn.add_theme_color_override("icon_hover_color", Color.WHITE)
	btn.add_theme_color_override("icon_disabled_color", Color(1.0, 1.0, 1.0, 0.50))
	btn.set_meta("camp_button_kind", "gift_furoshiki")


static func style_moment_ema(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 13)
	_apply_boxes(btn, "moment_ema", 20.0, 14.0, 20.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fae8bc") if st != "font_hover_color" else Color("fff7db"))
	btn.add_theme_color_override("font_disabled_color", Color("726554"))
	btn.set_meta("camp_button_kind", "moment_ema")


static func style_codex_booklet(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.CAPTION)
	btn.add_theme_font_size_override("font_size", 11)
	_apply_boxes(btn, "codex_booklet", 13.0, 4.0, 9.0, 5.0)
	btn.add_theme_color_override("font_color", Color("f5da93"))
	btn.add_theme_color_override("font_hover_color", Color("fff4cf"))
	btn.add_theme_color_override("font_pressed_color", Color("fae09c"))
	btn.set_meta("camp_button_kind", "codex_booklet")


static func style_play_bamboo(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "play_bamboo", 18.0, 5.0, 18.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("f6f2e2") if st != "font_hover_color" else Color("fff9e3"))
	btn.add_theme_color_override("font_disabled_color", Color("7e725e"))
	btn.set_meta("camp_button_kind", "play_bamboo")


static func style_favor_slip(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "favor_slip", 18.0, 5.0, 12.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("223042"))
	btn.add_theme_color_override("font_disabled_color", Color("7a7060"))
	btn.set_meta("camp_button_kind", "favor_slip")


static func style_tea_gather_tag(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.HEADING)
	btn.add_theme_font_size_override("font_size", 13)
	_apply_boxes(btn, "tea_gather_tag", 24.0, 5.0, 14.0, 7.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("fae4ad") if st != "font_hover_color" else Color("fff4cf"))
	btn.add_theme_color_override("font_disabled_color", Color("9c8b76"))
	btn.set_meta("camp_button_kind", "tea_gather_tag")


static func style_tile_bamboo_play(btn: Button) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "tile_bamboo_play", 10.0, 8.0, 10.0, 6.0)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("243828"))
	btn.add_theme_color_override("font_disabled_color", Color("7d725f"))
	btn.set_meta("camp_button_kind", "tile_bamboo_play")


static func style_tile_furoshiki_gift(btn: Button, is_wish := false) -> void:
	btn.add_theme_font_override("font", Typography.ACTION)
	btn.add_theme_font_size_override("font_size", 12)
	_apply_boxes(btn, "tile_furoshiki_gift", 14.0, 7.0, 10.0, 10.0, is_wish)
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(st, Color("342519"))
	btn.add_theme_color_override("font_disabled_color", Color("7d6e5b"))
	btn.set_meta("camp_button_kind", "tile_furoshiki_gift")


static func draw_eave_rail(canvas: Control) -> void:
	var s := canvas.size
	if s.x < 40.0 or s.y < 10.0:
		return
	var rx := -8.0
	var rw := s.x + 16.0
	# Sculpted overhead dark-cedar beam (桁梁) with carved bronze end-caps & cast drop shadow
	canvas.draw_rect(Rect2(rx + 2.0, 5.0, rw - 4.0, 3.0), Color(0.05, 0.03, 0.01, 0.38))
	canvas.draw_rect(Rect2(rx, 0.0, rw, 6.0), Color("281a10"))
	canvas.draw_rect(Rect2(rx + 3.0, 1.0, rw - 6.0, 3.0), Color("593c26"))
	canvas.draw_rect(Rect2(rx + 3.0, 1.0, rw - 6.0, 1.0), Color(0.92, 0.78, 0.54, 0.34))
	# Antique bronze end-cap clasps
	canvas.draw_rect(Rect2(rx, 0.5, 4.0, 5.0), Color("966e32"))
	canvas.draw_rect(Rect2(rx + 1.0, 1.5, 2.0, 2.0), Color("e6c26e"))
	canvas.draw_rect(Rect2(rx + rw - 4.0, 0.5, 4.0, 5.0), Color("966e32"))
	canvas.draw_rect(Rect2(rx + rw - 3.0, 1.5, 2.0, 2.0), Color("e6c26e"))
