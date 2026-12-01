@tool
extends RefCounted
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const HoverPlacement = preload("res://scripts/views/shared/widgets/hover_placement.gd")
const PixelPainter = preload("res://scripts/views/shared/rendering/pixel_painter.gd")
## High-craft 2x NEAREST non-rectangular physical Japanese Tea-House artifact sprite library.
## Every interactive control on the Lacquer Tea Table & Veranda is a bespoke free-shaped object
## (zero rectangular button chrome!):
## - seal_hanko: round ceramic cinnabar inkpad box + turned walnut seal stamp (greet)
## - teacup_poke: celadon ceramic teacup on walnut saucer with steam (post-cap playful poke)
## - omikuji_box: slanted octagonal cedar fortune-stick cylinder with peeking bamboo sticks (play)
## - furoshiki_bundle: plump knotted diamond cloth gift parcel with bunny-ear top knot & Noshi tag (gift / wish)
## - favor_scroll: rolled handmade washi scroll on walnut rods tied with indigo hemp bow (daily favor)
## - ema_plaque: real pentagonal hanging shrine wooden plaque with live painted sky/rainbow/moon/snow art (moment)
## - codex_book: miniature stab-bound Japanese washi booklet with silk stitching (codex jump)
## - brazier_kettle: glowing clay charcoal brazier + cast-iron Nambu teapot (camp-wide tea gathering)

const Glossary = preload("res://scripts/contracts/glossary.gd")

const INK := Color("241913")
const WOOD_DK := Color("3b271a")
const WOOD := Color("63432c")
const WOOD_HI := Color("8f6443")
const CEDAR := Color("b88b58")
const CEDAR_HI := Color("d9b27e")
const CEDAR_DK := Color("7d5934")
const WASHI := Color("f5eedc")
const WASHI_HI := Color("fffaf0")
const WASHI_SH := Color("d8ccb2")
const SEAL_DK := Color("82241a")
const SEAL := Color("b83c2c")
const SEAL_HI := Color("e05e48")
const GOLD_DK := Color("9e7328")
const GOLD := Color("deb250")
const GOLD_HI := Color("fae294")
const INDIGO_DK := Color("203247")
const INDIGO := Color("365273")
const INDIGO_HI := Color("567ca6")
const CELADON_DK := Color("42695e")
const CELADON := Color("6c9c8c")
const CELADON_HI := Color("a2cfc0")
const TEA_GREEN := Color("7ca35d")
const BAMBOO_DK := Color("4e6b48")
const BAMBOO := Color("7b9c6b")
const BAMBOO_HI := Color("b0cc99")
const IRON_DK := Color("262429")
const IRON := Color("403d45")
const IRON_HI := Color("6d6875")
const CLAY_DK := Color("6e3f2c")
const CLAY := Color("9c5d42")
const CLAY_HI := Color("c48060")
const EMBER := Color("ff8e36")
const EMBER_HI := Color("ffe17d")

static var _cache := {}


static func get_texture(kind: String, variant := "normal") -> ImageTexture:
	var key := "%s|%s" % [kind, variant]
	if _cache.has(key):
		return _cache[key]
	var img: Image
	match kind:
		"seal_hanko":
			img = _draw_seal_hanko(variant)
		"teacup_poke":
			img = _draw_teacup_poke(variant)
		"omikuji_box":
			img = _draw_omikuji_box(variant)
		"furoshiki_bundle":
			img = _draw_furoshiki_bundle(variant)
		"favor_scroll":
			img = _draw_favor_scroll(variant)
		"ema_plaque":
			img = _draw_ema_plaque(variant)
		"codex_book":
			img = _draw_codex_book(variant)
		"brazier_kettle":
			img = _draw_brazier_kettle(variant)
		"wake_bell":
			img = _draw_wake_bell(variant)
		"sake_cup":
			img = _draw_sake_cup(variant)
		"craft_lesson":
			img = _draw_craft_lesson(variant)
		"rumor_fan":
			img = _draw_rumor_fan(variant)
		"omamori_charm":
			img = _draw_omamori_charm(variant)
		"keepsake_box":
			img = _draw_keepsake_box(variant)
		"romance_fan":
			img = _draw_romance_fan(variant)
		"red_knot":
			img = _draw_red_knot(variant)
		"spouse_box":
			img = _draw_spouse_box(variant)
		"festival_lantern":
			img = _draw_festival_lantern(variant)
		"stroll_parasol":
			img = _draw_stroll_parasol(variant)
		"birthday_mochi":
			img = _draw_birthday_mochi(variant)
		"story_scroll":
			img = _draw_story_scroll(variant)
		_:
			img = _draw_teacup_poke("normal")
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func get_cost_icon(kind: String) -> ImageTexture:
	var key := "cost_icon|" + kind
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"tea":
			# Miniature celadon teacup with jade sencha surface & 1px rising steam
			PixelPainter.pixel(img, 5, 1, Color("b8dfd0"))
			PixelPainter.pixel(img, 7, 0, Color("d8efe5"))
			PixelPainter.rect(img, 2, 3, 8, 7, INK)
			PixelPainter.rect(img, 3, 4, 6, 5, CELADON)
			PixelPainter.rect(img, 3, 4, 2, 4, CELADON_HI)
			PixelPainter.rect(img, 7, 5, 2, 4, CELADON_DK)
			PixelPainter.rect(img, 3, 4, 6, 1, TEA_GREEN)
			PixelPainter.rect(img, 4, 10, 4, 1, WOOD_DK)
		"bond":
			# Miniature cracked vermilion heart for wake bond penalty
			PixelPainter.rect(img, 2, 2, 3, 3, SEAL_HI)
			PixelPainter.rect(img, 7, 2, 3, 3, SEAL)
			PixelPainter.rect(img, 1, 3, 10, 3, SEAL)
			PixelPainter.rect(img, 2, 6, 8, 2, SEAL)
			PixelPainter.rect(img, 4, 8, 4, 2, SEAL_DK)
			PixelPainter.rect(img, 5, 10, 2, 1, SEAL_DK)
			PixelPainter.pixel(img, 3, 3, WASHI_HI)
			# Crisp zig-zag crack down center
			PixelPainter.pixel(img, 6, 3, INK)
			PixelPainter.pixel(img, 5, 5, INK)
			PixelPainter.pixel(img, 6, 7, INK)
			PixelPainter.pixel(img, 5, 8, INK)
		_:
			PixelPainter.ellipse(img, 6, 6, 4, 4, GOLD)
			PixelPainter.ellipse(img, 5, 5, 2, 2, GOLD_HI)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Keep exact quantities beside their icons, with one row per possible reward.
static func draw_action_slip(
	canvas: CanvasItem, anchor: Rect2,
	detail_text: String, cost_items: Array, font: Font,
	reward_text := "", reward_amounts: Dictionary = {}, reward_options: Dictionary = {}
) -> void:
	if font == null:
		return
	var font_size := 11
	var entries: Array[Dictionary] = []
	for label: String in [detail_text.strip_edges(), reward_text]:
		if not label.is_empty():
			entries.append({"text": label, "column": true})
	_append_resource_entries(entries, _reward_items(reward_amounts), true, font_size)
	var is_short := _append_resource_entries(entries, cost_items, false, font_size)
	var rows: Array = [entries] if not entries.is_empty() else []
	for outcome: String in ["good", "great"]:
		var rewards := _reward_items(reward_options.get(outcome, {}))
		if rewards.is_empty():
			continue
		var title := GameText.npc_interactions("hover.reward_good" if outcome == "good" else "hover.reward_great")
		var row: Array[Dictionary] = [{"text": title, "column": true}]
		_append_resource_entries(row, rewards, true, font_size)
		rows.append(row)
	if rows.is_empty():
		return
	var pad_x := 9.0
	var row_height := 20.0
	var width := 0.0
	for row: Array in rows:
		var row_width := 0.0
		for i in row.size():
			var item: Dictionary = row[i]
			item.width = Typography.icon_text_width(font, item.text, font_size, item.get("icon"))
			row_width += item.width + (0.0 if i == 0 else (12.0 if item.column else 7.0))
		width = maxf(width, row_width)
	var bw := ceilf(2.0 * pad_x + width)
	var bh := 2.0 + row_height * rows.size()
	var placement := HoverPlacement.for_canvas(canvas, anchor, Vector2(bw, bh + 2.0))
	var bx := placement.x
	var by := placement.y
	var paper := Color("f5eedbf8")
	var accent := Color("b84c3b") if is_short else Color("7c9e92")
	canvas.draw_rect(Rect2(bx + 1.0, by + 2.0, bw - 2.0, bh), Color(0.05, 0.03, 0.01, 0.24))
	canvas.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper)
	canvas.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper)
	canvas.draw_rect(Rect2(bx + 3.0, by, bw - 6.0, 1.5), accent)
	for row_index in rows.size():
		var row: Array = rows[row_index]
		var row_y := by + row_height * row_index
		var cur_x := bx + pad_x
		for i in row.size():
			var item: Dictionary = row[i]
			if i > 0:
				if item.column:
					canvas.draw_rect(Rect2(floorf(cur_x + 6.0), row_y + 5.0, 1.0, 12.0), Color(0.45, 0.37, 0.28, 0.28))
				cur_x += 12.0 if item.column else 7.0
			Typography.draw_icon_text(canvas, font, Vector2(cur_x, row_y + 15.0),
				item.text, font_size, item.get("color", INK), item.get("icon"))
			cur_x += float(item.width)


static func _reward_items(amounts: Dictionary) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for resource: String in Glossary.RESOURCE_ORDER:
		var quantity := int(amounts.get(resource, 0))
		if quantity > 0:
			items.append({"kind": resource, "amount": quantity})
	return items


static func _append_resource_entries(entries: Array[Dictionary], items: Array, is_reward: bool, font_size: int) -> bool:
	var first := true
	var is_short := false
	for item in items:
		if not item is Dictionary or int(item.get("amount", 0)) <= 0:
			continue
		var kind := String(item.kind)
		if kind != "tea" and not Glossary.is_known_resource(kind):
			continue
		var affordable := bool(item.get("affordable", true))
		var texture := UIIcons.text_texture("camp/tea" if kind == "tea" else kind, font_size)
		is_short = is_short or not affordable
		entries.append({
			"text": ("+%d" if is_reward else "−%d") % int(item.amount),
			"icon": texture, "column": first, "color": INK if affordable else SEAL,
		})
		first = false
	return is_short


## Draws 6 understated matte celadon Tea-Spirit dots inlaid along a dark-walnut rim.
## Returns the enclosing Rect2 so parent controls can show a clean `茶兴 X/6` hover cue.
static func draw_tea_spirit_beads(
	canvas: CanvasItem,
	right_x: float,
	center_y: float,
	remaining: int,
	max_count := 6
) -> Rect2:
	var count := maxi(1, max_count)
	var step := 11.0
	var total_w := float(count - 1) * step + 8.0
	var start_x := floorf(right_x - total_w + 4.0)
	var cy := floorf(center_y)
	# Subtle recessed walnut groove (matte, low-contrast)
	var ch_rect := Rect2(start_x - 6.0, cy - 5.0, total_w + 12.0, 10.0)
	canvas.draw_rect(Rect2(ch_rect.position.x + 2.0, ch_rect.position.y, ch_rect.size.x - 4.0, ch_rect.size.y), Color(0.09, 0.06, 0.03, 0.45))
	for i in range(count):
		var bx := floorf(start_x + float(i) * step)
		var pt := Vector2(bx, cy)
		if i < remaining:
			# Understated matte celadon bead
			canvas.draw_circle(pt, 3.0, Color("5a7d72"))
			canvas.draw_circle(pt, 2.2, Color("84aba0"))
			canvas.draw_circle(pt + Vector2(-0.6, -0.6), 0.9, Color("c4e0d6", 0.85))
		else:
			# Quiet empty walnut dimple
			canvas.draw_circle(pt, 2.2, Color(0.24, 0.17, 0.12, 0.55))
	return ch_rect


static func _draw_seal_hanko(variant: String) -> Image:
	# 38x34: Open round porcelain cinnabar inkpad box (left) + turned walnut seal stamp (right)
	var img := Image.create(38, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lift := -2 if variant == "hover" else (1 if variant == "pressed" else 0)
	var sh := Color(0.06, 0.03, 0.01, 0.34)

	# Ground shadows
	PixelPainter.ellipse(img, 14, 27, 10, 4, sh)
	PixelPainter.ellipse(img, 28, 28, 6, 3, sh)

	# 1. Round porcelain cinnabar inkpad box (印泥盒) on left
	PixelPainter.ellipse(img, 14, 24, 10, 5, INK)
	PixelPainter.ellipse(img, 14, 23, 9, 4, WASHI_SH)
	PixelPainter.ellipse(img, 14, 21, 10, 5, INK)
	PixelPainter.ellipse(img, 14, 20, 9, 4, WASHI)
	PixelPainter.ellipse(img, 14, 19, 8, 3, WASHI_HI)
	# Rich vermilion cinnabar ink cushion inside the porcelain bowl
	PixelPainter.ellipse(img, 14, 20, 7, 3, SEAL_DK)
	PixelPainter.ellipse(img, 14, 19, 6, 2, SEAL)
	PixelPainter.rect(img, 11, 18, 4, 1, SEAL_HI)
	# Subtle indigo porcelain floral rim band
	PixelPainter.rect(img, 8, 25, 3, 1, INDIGO)
	PixelPainter.rect(img, 13, 26, 3, 1, INDIGO)
	PixelPainter.rect(img, 18, 25, 3, 1, INDIGO)

	# 2. Turned walnut wooden round hanko seal (圆木朱漆雅印) poised on right
	var sy := 10 + lift
	# Carved stamp foot with fresh cinnabar ink sheen on bottom edge
	PixelPainter.rect(img, 23, sy + 12, 10, 5, INK)
	PixelPainter.rect(img, 24, sy + 13, 8, 3, WOOD)
	PixelPainter.rect(img, 24, sy + 13, 3, 3, WOOD_HI)
	PixelPainter.rect(img, 24, sy + 16, 8, 1, SEAL_HI if variant == "hover" else SEAL)
	# Brass neck ring
	PixelPainter.rect(img, 25, sy + 10, 6, 2, GOLD_DK)
	PixelPainter.rect(img, 26, sy + 10, 3, 2, GOLD_HI)
	# Turned walnut handle + crimson silk tassel
	PixelPainter.rect(img, 24, sy + 3, 8, 7, INK)
	PixelPainter.rect(img, 25, sy + 4, 6, 5, WOOD)
	PixelPainter.rect(img, 25, sy + 4, 2, 5, WOOD_HI)
	PixelPainter.rect(img, 26, sy + 2, 4, 2, WOOD_HI)
	# Tiny crimson cord tassel hanging from seal top
	PixelPainter.rect(img, 30, sy + 5, 3, 1, SEAL)
	PixelPainter.rect(img, 32, sy + 6, 2, 4, SEAL_HI)
	PixelPainter.pixel(img, 32, sy + 9, GOLD_HI)
	return img


static func _draw_teacup_poke(variant: String) -> Image:
	# 38x34: Handcrafted celadon Japanese teacup on carved walnut saucer (post-greet playful poke)
	var img := Image.create(38, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lift := -2 if variant == "hover" else (1 if variant == "pressed" else 0)
	PixelPainter.ellipse(img, 19, 28, 13, 4, Color(0.06, 0.03, 0.01, 0.34))

	# Carved dark-walnut leaf-shaped tea saucer (木茶托)
	var by := 24 + lift
	PixelPainter.ellipse(img, 19, by + 2, 13, 4, INK)
	PixelPainter.ellipse(img, 19, by + 1, 12, 3, WOOD_DK)
	PixelPainter.ellipse(img, 19, by, 11, 3, WOOD)
	PixelPainter.rect(img, 12, by - 1, 14, 1, WOOD_HI)

	# Round glazed celadon ceramic teacup (青瓷茶碗)
	PixelPainter.rect(img, 11, by - 10, 16, 10, INK)
	PixelPainter.rect(img, 12, by - 9, 14, 8, CELADON)
	PixelPainter.rect(img, 12, by - 9, 4, 7, CELADON_HI)
	PixelPainter.rect(img, 22, by - 8, 4, 7, CELADON_DK)
	PixelPainter.rect(img, 13, by - 2, 12, 2, CELADON_DK)
	# Rim & jade green sencha tea surface inside
	PixelPainter.ellipse(img, 19, by - 10, 8, 3, INK)
	PixelPainter.ellipse(img, 19, by - 10, 7, 2, WASHI)
	PixelPainter.ellipse(img, 19, by - 10, 5, 2, TEA_GREEN)
	PixelPainter.rect(img, 16, by - 11, 3, 1, BAMBOO_HI)
	# Delicate golden kintsugi seam on cup
	PixelPainter.pixel(img, 21, by - 7, GOLD_HI)
	PixelPainter.pixel(img, 20, by - 6, GOLD)
	PixelPainter.pixel(img, 20, by - 5, GOLD_HI)
	# Rising 1px steam wisps
	var sc := Color(1.0, 0.98, 0.92, 0.78 if variant == "hover" else 0.52)
	PixelPainter.pixel(img, 16, by - 14, sc)
	PixelPainter.pixel(img, 17, by - 16, sc)
	PixelPainter.pixel(img, 21, by - 15, sc)
	PixelPainter.pixel(img, 22, by - 17, sc)
	return img


static func _draw_omikuji_box(variant: String) -> Image:
	# 36x36: Slanted octagonal cedar Omikuji fortune cylinder with bamboo fortune sticks poking out!
	var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var done := variant == "disabled"
	var hover := variant == "hover"
	PixelPainter.ellipse(img, 18, 31, 10, 4, Color(0.06, 0.03, 0.01, 0.34))

	if done:
		# Quiet resting cylinder + folded white fortune slip tucked beside it
		PixelPainter.rect(img, 11, 12, 12, 18, INK)
		PixelPainter.rect(img, 12, 13, 10, 16, Color("8f7d64"))
		PixelPainter.rect(img, 12, 13, 3, 16, Color("b09e82"))
		PixelPainter.rect(img, 12, 19, 10, 4, WASHI_SH)
		# Folded lucky paper slip on right
		PixelPainter.rect(img, 22, 23, 8, 7, INK)
		PixelPainter.rect(img, 23, 24, 6, 5, WASHI)
		PixelPainter.rect(img, 25, 26, 2, 2, SEAL)
		return img

	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	var stick_pop := -3 if hover else 0

	# 3 bamboo fortune sticks poking playfully out of the top!
	# Left stick
	PixelPainter.rect(img, 13, 7 + lift, 2, 8, INK)
	PixelPainter.rect(img, 14, 7 + lift, 1, 7, CEDAR_HI)
	# Center lucky vermilion-tipped stick (pops upward on hover!)
	PixelPainter.rect(img, 17, 4 + lift + stick_pop, 3, 10, INK)
	PixelPainter.rect(img, 18, 5 + lift + stick_pop, 1, 9, GOLD_HI)
	PixelPainter.rect(img, 18, 4 + lift + stick_pop, 1, 3, SEAL_HI)
	# Right stick
	PixelPainter.rect(img, 22, 8 + lift, 2, 7, INK)
	PixelPainter.rect(img, 22, 8 + lift, 1, 6, CEDAR_HI)

	# Hexagonal cedar fortune cylinder (御神签筒) with angled facet shading
	var cy := 13 + lift
	PixelPainter.rect(img, 10, cy, 16, 17, INK)
	PixelPainter.rect(img, 11, cy + 1, 4, 15, CEDAR_HI)
	PixelPainter.rect(img, 15, cy + 1, 6, 15, CEDAR)
	PixelPainter.rect(img, 21, cy + 1, 4, 15, CEDAR_DK)
	# Top dark hole opening + wooden rim
	PixelPainter.ellipse(img, 18, cy + 1, 7, 2, INK)
	PixelPainter.ellipse(img, 18, cy + 1, 5, 1, WOOD_DK)
	# Shrine paper band wrapped around cylinder belly with vermilion seal mark
	PixelPainter.rect(img, 11, cy + 6, 14, 6, WASHI)
	PixelPainter.rect(img, 11, cy + 6, 14, 1, WASHI_HI)
	PixelPainter.rect(img, 11, cy + 11, 14, 1, WASHI_SH)
	PixelPainter.rect(img, 11, cy + 5, 14, 1, SEAL)
	PixelPainter.rect(img, 17, cy + 7, 3, 4, SEAL_HI)
	PixelPainter.pixel(img, 18, cy + 8, WASHI_HI)
	# Brass base rim
	PixelPainter.rect(img, 11, cy + 15, 14, 1, GOLD)
	return img


static func _draw_furoshiki_bundle(variant: String) -> Image:
	# 40x36: Plump cloth-wrapped Japanese Furoshiki gift parcel with bunny-ear top knot!
	# Variants: "normal", "hover", "pressed", "wish", "wish_hover", "disabled"
	var img := Image.create(40, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var is_wish := variant.begins_with("wish")
	var hover := variant.ends_with("hover")
	var disabled := variant == "disabled"
	PixelPainter.ellipse(img, 20, 31, 13, 4, Color(0.06, 0.03, 0.01, 0.34))

	if disabled:
		# Neatly folded empty cloth square after gift delivered
		PixelPainter.rect(img, 10, 20, 20, 10, INK)
		PixelPainter.rect(img, 11, 21, 18, 8, Color("c4b79d"))
		PixelPainter.rect(img, 11, 21, 18, 2, Color("dcd0b8"))
		PixelPainter.rect(img, 18, 23, 4, 4, Color("a87464"))
		return img

	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	var cloth_hi := SEAL_HI if is_wish else Color("e8d9b8")
	var cloth := SEAL if is_wish else Color("cfb990")
	var cloth_dk := SEAL_DK if is_wish else Color("9e845c")
	var accent_c := GOLD_HI if is_wish else SEAL
	var cy := 22 + lift

	# Perky Bunny-Ear Furoshiki Cloth Knot tied on top!
	# Left ear
	PixelPainter.rect(img, 12, cy - 15, 5, 6, INK)
	PixelPainter.rect(img, 13, cy - 14, 3, 4, cloth_hi)
	PixelPainter.pixel(img, 14, cy - 12, cloth)
	# Right ear
	PixelPainter.rect(img, 23, cy - 15, 5, 6, INK)
	PixelPainter.rect(img, 24, cy - 14, 3, 4, cloth_hi)
	PixelPainter.pixel(img, 25, cy - 12, cloth)
	# Center knot bridge
	PixelPainter.rect(img, 16, cy - 12, 8, 5, INK)
	PixelPainter.rect(img, 17, cy - 11, 6, 3, cloth_hi)
	PixelPainter.rect(img, 18, cy - 10, 4, 2, accent_c)

	# Plump rounded cloth parcel body (zero sharp rectangle!)
	PixelPainter.ellipse(img, 20, cy + 1, 13, 9, INK)
	PixelPainter.ellipse(img, 20, cy + 1, 12, 8, cloth)
	PixelPainter.ellipse(img, 17, cy - 2, 8, 5, cloth_hi)
	PixelPainter.ellipse(img, 23, cy + 4, 7, 4, cloth_dk)
	# Subtle diagonal cloth fold creases
	PixelPainter.rect(img, 11, cy - 1, 4, 1, cloth_dk)
	PixelPainter.rect(img, 25, cy - 1, 4, 1, cloth_dk)
	PixelPainter.rect(img, 14, cy + 6, 12, 1, cloth_dk)

	# Decorative Mizuhiki tie & front woven emblem medallion (where material icon nests cleanly!)
	PixelPainter.rect(img, 19, cy - 7, 2, 16, accent_c)
	PixelPainter.rect(img, 8, cy + 1, 24, 2, accent_c)
	PixelPainter.ellipse(img, 20, cy + 1, 6, 5, WASHI_SH)
	PixelPainter.ellipse(img, 20, cy, 5, 4, WASHI_HI)

	# Daily Wish fluttering golden-crimson Noshi silk tag tied to top-right ear!
	if is_wish:
		PixelPainter.rect(img, 27, cy - 13, 8, 8, INK)
		PixelPainter.rect(img, 28, cy - 12, 6, 6, GOLD_HI)
		PixelPainter.rect(img, 29, cy - 11, 4, 4, SEAL_HI)
		PixelPainter.rect(img, 30, cy - 10, 2, 2, GOLD_HI)
	return img


static func _draw_favor_scroll(variant: String) -> Image:
	# 38x34: Rolled handmade washi scroll on walnut wooden rods bound with an indigo hemp bow
	var img := Image.create(38, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var hover := variant == "hover"
	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	PixelPainter.ellipse(img, 19, 28, 13, 4, Color(0.06, 0.03, 0.01, 0.34))

	var cy := 18 + lift
	# Left & right turned walnut roller knobs (轴木)
	PixelPainter.rect(img, 4, cy - 3, 4, 8, INK)
	PixelPainter.rect(img, 5, cy - 2, 2, 6, GOLD if not disabled else WOOD)
	PixelPainter.rect(img, 30, cy - 3, 4, 8, INK)
	PixelPainter.rect(img, 31, cy - 2, 2, 6, GOLD if not disabled else WOOD)

	# Rolled cylindrical handmade washi scroll body
	var p_hi := WASHI_HI if not disabled else Color("dcd2bd")
	var p_md := WASHI if not disabled else Color("c9bea6")
	var p_sh := WASHI_SH if not disabled else Color("afa38c")
	PixelPainter.rect(img, 7, cy - 6, 24, 14, INK)
	PixelPainter.rect(img, 8, cy - 5, 22, 12, p_md)
	PixelPainter.rect(img, 8, cy - 5, 22, 3, p_hi)
	PixelPainter.rect(img, 8, cy + 4, 22, 3, p_sh)
	# Hover unfurls a crisp lower paper flap peeking out!
	if hover and not disabled:
		PixelPainter.rect(img, 10, cy + 7, 18, 4, INK)
		PixelPainter.rect(img, 11, cy + 7, 16, 3, WASHI_HI)
		PixelPainter.rect(img, 13, cy + 8, 12, 1, INDIGO_HI)

	# Indigo hemp cord wrap & hanging bow (靛青麻绳结)
	var cord := INDIGO if not disabled else Color("7c858f")
	var cord_hi := INDIGO_HI if not disabled else Color("98a1ab")
	PixelPainter.rect(img, 17, cy - 6, 4, 14, INK)
	PixelPainter.rect(img, 18, cy - 5, 2, 12, cord)
	PixelPainter.pixel(img, 18, cy - 4, cord_hi)
	# Bow loops
	PixelPainter.rect(img, 14, cy - 2, 4, 4, cord)
	PixelPainter.rect(img, 20, cy - 2, 4, 4, cord)
	PixelPainter.rect(img, 17, cy - 1, 4, 3, GOLD_HI if not disabled else WASHI_SH)
	# Tiny wax seal stamp when completed
	if disabled:
		PixelPainter.ellipse(img, 19, cy + 1, 3, 3, Color("9c5246"))
	return img


static func _draw_ema_plaque(variant: String) -> Image:
	# 40x38: Genuine hanging pentagonal cedar shrine Ema plaque with live miniature painted scene!
	# Variants: "rainbow", "fireflies", "full_moon", "blood_moon", "light_snow", "rain", "summer_sun", "occasion", "disabled"
	var img := Image.create(40, 38, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"

	# Red braided shrine cord looping down from top brass hook
	PixelPainter.rect(img, 19, 1, 2, 7, SEAL_HI if not disabled else Color("8c7d6b"))
	PixelPainter.rect(img, 17, 5, 6, 2, SEAL if not disabled else Color("7d6f5f"))
	PixelPainter.rect(img, 19, 4, 2, 2, GOLD_HI if not disabled else WASHI_SH)

	# Pentagonal cedar wooden board silhouette
	var wood_rim := CEDAR_DK if not disabled else Color("8c806d")
	var wood_hi := CEDAR_HI if not disabled else Color("b5a892")
	for y in range(7, 35):
		var inset := 0
		if y < 14:
			inset = (14 - y) * 2
		var x0 := 4 + inset
		var x1 := 35 - inset
		PixelPainter.pixel(img, x0 - 1, y, INK)
		PixelPainter.pixel(img, x1 + 1, y, INK)
		if y == 7 or y == 34:
			PixelPainter.rect(img, x0, y, x1 - x0 + 1, 1, INK)
		else:
			PixelPainter.rect(img, x0, y, x1 - x0 + 1, 1, wood_rim if (y == 8 or y == 33) else CEDAR)
			if y == 14:
				PixelPainter.rect(img, x0 + 1, y, x1 - x0 - 1, 1, wood_hi)
	# Inner painted art board (x = 7..32, y = 14..31)
	var sky_c := Color("2e445e") if not disabled else Color("bfb6a2")
	var bot_c := Color("4e664b") if not disabled else Color("a89f8b")
	PixelPainter.rect(img, 7, 14, 26, 18, sky_c)
	PixelPainter.rect(img, 7, 26, 26, 6, bot_c)

	# Hanging cord hole near apex
	PixelPainter.rect(img, 19, 9, 2, 2, INK)

	if not disabled:
		if variant.begins_with("rainbow"):
			# Painted 5-band rainbow over sunlit hills!
			PixelPainter.rect(img, 7, 14, 26, 12, Color("7cb0c9"))
			var rcols := [Color("e86b5e"), Color("f2bc5a"), Color("82cc7a"), Color("63a8db")]
			for i in range(rcols.size()):
				var rad := 10 - i
				for a in range(180):
					var rad_a := PI + float(a) * (PI / 180.0)
					var px := 20 + int(round(cos(rad_a) * float(rad)))
					var py := 26 + int(round(sin(rad_a) * float(rad * 0.85)))
					if px >= 7 and px <= 32 and py >= 14 and py <= 26:
						PixelPainter.pixel(img, px, py, rcols[i])
		elif variant.begins_with("blood_moon"):
			PixelPainter.rect(img, 7, 14, 26, 12, Color("261924"))
			PixelPainter.ellipse(img, 24, 20, 4, 4, SEAL_HI)
			PixelPainter.ellipse(img, 23, 19, 2, 2, Color("f59a7a"))
		elif variant.begins_with("full_moon"):
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1e2c45"))
			PixelPainter.ellipse(img, 24, 19, 4, 4, GOLD_HI)
			PixelPainter.pixel(img, 11, 17, WASHI_HI)
			PixelPainter.pixel(img, 15, 20, GOLD_HI)
		elif variant.begins_with("fireflies") or variant.begins_with("meteors"):
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1b2b3d"))
			for pt in [Vector2i(11, 18), Vector2i(16, 22), Vector2i(22, 17), Vector2i(28, 21), Vector2i(25, 24)]:
				PixelPainter.rect(img, pt.x, pt.y, 2, 2, Color("eef77e"))
		elif variant.begins_with("light_snow"):
			PixelPainter.rect(img, 7, 14, 26, 12, Color("8da8bd"))
			PixelPainter.rect(img, 7, 26, 26, 6, Color("e8f0f5"))
			for pt in [Vector2i(10, 17), Vector2i(15, 21), Vector2i(21, 16), Vector2i(27, 20), Vector2i(24, 24)]:
				PixelPainter.pixel(img, pt.x, pt.y, WASHI_HI)
		elif variant.begins_with("rain") or variant.begins_with("fog"):
			PixelPainter.rect(img, 7, 14, 26, 12, Color("5a7382"))
			for rx in [10, 15, 20, 25, 29]:
				PixelPainter.rect(img, rx, 16 + (rx % 3), 1, 5, Color("c4e1f0"))
		elif variant.contains("new_year") and not variant.contains("eve"):
			# 新年: rising vermilion sun + green bamboo Kadomatsu
			PixelPainter.rect(img, 7, 14, 26, 12, Color("f4d48e"))
			PixelPainter.ellipse(img, 20, 22, 5, 5, SEAL_HI)
			PixelPainter.rect(img, 9, 17, 4, 9, BAMBOO_DK)
			PixelPainter.rect(img, 10, 16, 2, 9, BAMBOO_HI)
			PixelPainter.rect(img, 27, 17, 4, 9, BAMBOO_DK)
			PixelPainter.rect(img, 28, 16, 2, 9, BAMBOO_HI)
		elif variant.contains("hanami"):
			# 花见: blooming pink sakura canopy + drifting petals
			PixelPainter.rect(img, 7, 14, 26, 12, Color("8ec4db"))
			PixelPainter.ellipse(img, 16, 18, 6, 4, Color("f4a6b8"))
			PixelPainter.ellipse(img, 24, 19, 6, 4, Color("ffd2de"))
			PixelPainter.rect(img, 19, 21, 2, 5, WOOD_DK)
			for pt in [Vector2i(11, 23), Vector2i(27, 23), Vector2i(15, 24)]:
				PixelPainter.pixel(img, pt.x, pt.y, Color("ffd6e0"))
		elif variant.contains("tanabata"):
			# 七夕: starry indigo night + bamboo + 5-color Tanzaku wish strips
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1f3252"))
			PixelPainter.rect(img, 10, 15, 20, 2, BAMBOO_HI)
			var cols := [SEAL_HI, GOLD_HI, BAMBOO_HI, Color("7cc6eb"), Color("d99ce6")]
			for i in range(5):
				PixelPainter.rect(img, 11 + i * 4, 17, 2, 6, cols[i])
		elif variant.contains("summer_matsuri"):
			# 夏祭: vibrant starburst fireworks over dark summer sky
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1a2238"))
			for dp in [Vector2i(0, -3), Vector2i(0, 3), Vector2i(-3, 0), Vector2i(3, 0), Vector2i(-2, -2), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2)]:
				PixelPainter.pixel(img, 15 + dp.x, 19 + dp.y, GOLD_HI)
				PixelPainter.pixel(img, 25 + dp.x, 20 + dp.y, SEAL_HI)
			PixelPainter.rect(img, 15, 19, 1, 1, WASHI_HI)
			PixelPainter.rect(img, 25, 20, 1, 1, GOLD_HI)
		elif variant.contains("mid_autumn"):
			# 中秋: golden full moon + pyramid of white Tsukimi dango
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1f2c4a"))
			PixelPainter.ellipse(img, 25, 18, 4, 4, GOLD_HI)
			PixelPainter.rect(img, 10, 23, 8, 2, WOOD_DK)
			PixelPainter.rect(img, 11, 21, 6, 2, WASHI_HI)
			PixelPainter.rect(img, 13, 19, 2, 2, WASHI_HI)
		elif variant.contains("halloween"):
			# 万圣: glowing carved Jack-o'-lantern under purple sky
			PixelPainter.rect(img, 7, 14, 26, 12, Color("2e1d42"))
			PixelPainter.ellipse(img, 20, 21, 6, 4, Color("e37224"))
			PixelPainter.rect(img, 19, 16, 2, 2, BAMBOO_DK)
			PixelPainter.pixel(img, 17, 20, GOLD_HI)
			PixelPainter.pixel(img, 22, 20, GOLD_HI)
			PixelPainter.rect(img, 18, 22, 4, 1, GOLD_HI)
		elif variant.contains("christmas"):
			# 圣诞: evergreen pine tree with golden star & crimson gift
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1d3247"))
			PixelPainter.rect(img, 19, 15, 2, 2, GOLD_HI)
			PixelPainter.rect(img, 17, 17, 6, 3, BAMBOO_DK)
			PixelPainter.rect(img, 15, 20, 10, 4, BAMBOO)
			PixelPainter.pixel(img, 18, 19, SEAL_HI)
			PixelPainter.pixel(img, 22, 21, GOLD_HI)
			PixelPainter.rect(img, 26, 21, 4, 4, SEAL_HI)
			PixelPainter.rect(img, 27, 21, 2, 4, GOLD_HI)
		elif variant.contains("new_years_eve") or variant.contains("bonfire_feast"):
			# 除夜 / 丰宴: roaring warm bonfire embers under winter night
			PixelPainter.rect(img, 7, 14, 26, 12, Color("241e2e"))
			PixelPainter.rect(img, 15, 23, 10, 2, WOOD_DK)
			PixelPainter.ellipse(img, 20, 21, 5, 3, SEAL_HI)
			PixelPainter.ellipse(img, 20, 20, 3, 2, GOLD_HI)
			PixelPainter.pixel(img, 18, 16, GOLD_HI)
			PixelPainter.pixel(img, 23, 17, EMBER_HI)
		elif variant.contains("caravan_market"):
			# 集市: striped crimson-cream merchant awning
			PixelPainter.rect(img, 7, 14, 26, 12, Color("72a4bd"))
			for sx in range(9, 30, 4):
				PixelPainter.rect(img, sx, 17, 2, 5, SEAL_HI)
				PixelPainter.rect(img, sx + 2, 17, 2, 5, WASHI_HI)
			PixelPainter.rect(img, 11, 22, 18, 3, WOOD)
		elif variant.contains("lantern_night"):
			# 天灯: glowing sky lanterns floating upward
			PixelPainter.rect(img, 7, 14, 26, 12, Color("1e233b"))
			for pt in [Vector2i(11, 17), Vector2i(19, 15), Vector2i(26, 18), Vector2i(15, 21), Vector2i(23, 22)]:
				PixelPainter.rect(img, pt.x, pt.y, 3, 4, SEAL_HI)
				PixelPainter.rect(img, pt.x + 1, pt.y + 1, 1, 2, GOLD_HI)
		elif variant.contains("starlight_watch"):
			# 观象: Milky Way diagonal band + bronze armillary sphere
			PixelPainter.rect(img, 7, 14, 26, 12, Color("162238"))
			for i in range(6):
				PixelPainter.pixel(img, 9 + i * 4, 23 - i, GOLD_HI)
				PixelPainter.pixel(img, 11 + i * 3, 21 - i, WASHI_HI)
			PixelPainter.ellipse(img, 25, 21, 3, 3, GOLD)
			PixelPainter.ellipse(img, 25, 21, 2, 2, Color("162238"))
		else:
			# Festive lantern / golden sun motif
			PixelPainter.rect(img, 7, 14, 26, 12, Color("5c3c4a"))
			PixelPainter.rect(img, 17, 16, 6, 8, SEAL_HI)
			PixelPainter.rect(img, 18, 17, 4, 6, GOLD_HI)
			PixelPainter.rect(img, 18, 15, 4, 1, INK)
			PixelPainter.rect(img, 18, 24, 4, 1, INK)
	return img


static func _draw_wake_bell(variant: String) -> Image:
	# 34x32: Sleepy midnight crescent moon + miniature bronze hand-bell (叫醒扣好感警示器物!)
	var img := Image.create(34, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hover := variant == "hover"
	var lift := -1 if hover else 0
	PixelPainter.ellipse(img, 17, 27, 10, 3, Color(0.06, 0.03, 0.01, 0.34))
	# Crescent midnight moon tucked behind left
	PixelPainter.ellipse(img, 11, 12 + lift, 5, 5, Color("8da4d4"))
	PixelPainter.ellipse(img, 13, 11 + lift, 4, 4, Color(0, 0, 0, 0))
	# Bronze bell on right-center (tilts/highlights red-gold on hover as warning!)
	var bc := SEAL_HI if hover else GOLD
	var bhi := GOLD_HI if hover else WASHI_HI
	PixelPainter.rect(img, 17, 9 + lift, 3, 4, WOOD_DK)
	PixelPainter.ellipse(img, 18, 18 + lift, 6, 6, INK)
	PixelPainter.ellipse(img, 18, 18 + lift, 5, 5, bc)
	PixelPainter.rect(img, 13, 21 + lift, 11, 3, INK)
	PixelPainter.rect(img, 14, 21 + lift, 9, 2, bc)
	PixelPainter.rect(img, 15, 14 + lift, 2, 4, bhi)
	PixelPainter.rect(img, 17, 24 + lift, 3, 2, GOLD_HI)
	return img


static func _draw_codex_book(variant: String) -> Image:
	# 32x30: Miniature Japanese stab-bound washi booklet (和缀小册《邻里卷》)
	var img := Image.create(32, 30, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var lift := -2 if variant == "hover" else (1 if variant == "pressed" else 0)
	PixelPainter.rect(img, 6, 25, 21, 3, Color(0.06, 0.03, 0.01, 0.34))

	var y0 := 5 + lift
	# Layered white paper block edge on bottom & right
	PixelPainter.rect(img, 6, y0 + 2, 20, 20, INK)
	PixelPainter.rect(img, 7, y0 + 18, 18, 3, WASHI_SH)
	PixelPainter.rect(img, 7, y0 + 19, 18, 1, WASHI_HI)
	# Indigo/walnut woven book cover
	var cov := INDIGO if variant != "hover" else INDIGO_HI
	PixelPainter.rect(img, 6, y0, 20, 19, INK)
	PixelPainter.rect(img, 7, y0 + 1, 18, 17, cov)
	PixelPainter.rect(img, 7, y0 + 1, 18, 2, INDIGO_HI)
	# Left stab-bound spine & 3 golden silk stitches (四目缀じ)
	PixelPainter.rect(img, 7, y0 + 1, 4, 17, INDIGO_DK)
	for sy in [y0 + 4, y0 + 9, y0 + 14]:
		PixelPainter.rect(img, 6, sy, 5, 1, GOLD_HI)
	# Vertical cream title slip (题签) on upper-left cover
	PixelPainter.rect(img, 14, y0 + 3, 5, 11, WASHI)
	PixelPainter.rect(img, 15, y0 + 4, 3, 9, WASHI_HI)
	PixelPainter.rect(img, 16, y0 + 5, 1, 3, INK)
	PixelPainter.rect(img, 16, y0 + 9, 1, 3, SEAL)
	# Curled corner peek on hover + dangling vermilion silk bookmark ribbon (breaks rectangular silhouette!)
	if variant == "hover":
		PixelPainter.rect(img, 21, y0 + 14, 4, 4, WASHI_HI)
		PixelPainter.pixel(img, 21, y0 + 14, WASHI_SH)
	# Dangling crimson silk bookmark peeking out bottom-right of pages
	PixelPainter.rect(img, 19, y0 + 21, 3, 4, INK)
	PixelPainter.rect(img, 20, y0 + 20, 1, 4, SEAL_HI)
	PixelPainter.pixel(img, 19, y0 + 24, SEAL)
	PixelPainter.pixel(img, 21, y0 + 24, SEAL_HI)
	return img


static func _draw_brazier_kettle(variant: String) -> Image:
	# 42x38: Glowing clay charcoal brazier (七轮/火鉢) + cast-iron Nambu teapot (南部铁瓶)!
	var img := Image.create(42, 38, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var hover := variant == "hover"
	PixelPainter.ellipse(img, 21, 33, 14, 4, Color(0.05, 0.03, 0.01, 0.42))

	# 1. Round glazed clay charcoal brazier (炭炉火鉢)
	PixelPainter.ellipse(img, 21, 29, 13, 6, INK)
	PixelPainter.rect(img, 9, 21, 24, 9, INK)
	PixelPainter.rect(img, 10, 22, 22, 7, CLAY if not disabled else Color("5c4c42"))
	PixelPainter.rect(img, 10, 22, 6, 7, CLAY_HI if not disabled else Color("756256"))
	PixelPainter.rect(img, 26, 22, 6, 7, CLAY_DK if not disabled else Color("453830"))
	# Decorative brass brazier rings
	PixelPainter.rect(img, 10, 24, 22, 1, GOLD_DK if not disabled else Color("6e6255"))
	# Glowing charcoal vent opening on front belly
	PixelPainter.rect(img, 16, 26, 10, 4, INK)
	if not disabled:
		PixelPainter.rect(img, 17, 27, 8, 2, SEAL_HI if not hover else EMBER)
		PixelPainter.rect(img, 19, 27, 4, 2, EMBER if not hover else EMBER_HI)
	else:
		PixelPainter.rect(img, 17, 27, 8, 2, Color("382f2b"))

	# Rim & glowing charcoal bed
	PixelPainter.ellipse(img, 21, 21, 12, 4, INK)
	PixelPainter.ellipse(img, 21, 21, 11, 3, CLAY_DK)
	if not disabled:
		PixelPainter.ellipse(img, 21, 21, 8, 2, EMBER if hover else SEAL_HI)
		PixelPainter.rect(img, 18, 20, 6, 1, EMBER_HI)

	# 2. Cast-Iron Nambu Teapot (南部铁瓶) perched on the brazier!
	var lift := -1 if hover else 0
	var ty := 16 + lift
	# Curved spout on left
	PixelPainter.rect(img, 7, ty - 2, 5, 3, INK)
	PixelPainter.rect(img, 8, ty - 1, 4, 2, IRON)
	PixelPainter.pixel(img, 8, ty - 2, IRON_HI)
	# Round hobnail cast-iron kettle body
	PixelPainter.ellipse(img, 21, ty + 1, 9, 6, INK)
	PixelPainter.ellipse(img, 21, ty + 1, 8, 5, IRON)
	PixelPainter.ellipse(img, 18, ty - 1, 4, 3, IRON_HI)
	PixelPainter.ellipse(img, 24, ty + 3, 4, 2, IRON_DK)
	# Hobnail texture dots
	for dx in [-4, 0, 4]:
		PixelPainter.pixel(img, 21 + dx, ty + 2, IRON_HI)
	# Lid & bronze finial knob
	PixelPainter.ellipse(img, 21, ty - 4, 5, 2, INK)
	PixelPainter.ellipse(img, 21, ty - 4, 4, 1, IRON_HI)
	PixelPainter.rect(img, 20, ty - 6, 2, 2, GOLD_HI)
	# Arched iron carrying handle
	PixelPainter.rect(img, 14, ty - 9, 14, 2, INK)
	PixelPainter.rect(img, 15, ty - 9, 12, 1, IRON_HI)
	PixelPainter.rect(img, 13, ty - 8, 2, 6, INK)
	PixelPainter.rect(img, 27, ty - 8, 2, 6, INK)
	return img


static func _draw_sake_cup(variant: String) -> Image:
	# 38x34: Glazed white porcelain Tokkuri carafe + shallow vermilion lacquer Sakazuki cup with gold rim!
	var img := Image.create(38, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var hover := variant == "hover"
	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	PixelPainter.ellipse(img, 13, 28, 8, 3, Color(0.06, 0.03, 0.01, 0.34))
	PixelPainter.ellipse(img, 25, 29, 9, 3, Color(0.06, 0.03, 0.01, 0.34))

	# 1. Porcelain Tokkuri carafe on left (白瓷青花德利)
	var ty := 8 + (0 if disabled else lift)
	var p_md := WASHI if not disabled else Color("c7bda8")
	var p_hi := WASHI_HI if not disabled else Color("ded5c2")
	var p_sh := WASHI_SH if not disabled else Color("a89e89")
	var band := INDIGO if not disabled else Color("77818c")
	# Narrow neck & lip
	PixelPainter.rect(img, 10, ty, 6, 3, INK)
	PixelPainter.rect(img, 11, ty + 1, 4, 2, p_hi)
	PixelPainter.rect(img, 11, ty + 3, 4, 4, INK)
	PixelPainter.rect(img, 12, ty + 3, 2, 4, band)
	# Plump rounded flask belly
	PixelPainter.ellipse(img, 13, ty + 13, 7, 7, INK)
	PixelPainter.ellipse(img, 13, ty + 13, 6, 6, p_md)
	PixelPainter.ellipse(img, 11, ty + 11, 3, 4, p_hi)
	PixelPainter.ellipse(img, 15, ty + 15, 3, 3, p_sh)
	# Indigo glazed decorative bands
	PixelPainter.rect(img, 8, ty + 13, 10, 2, band)
	PixelPainter.rect(img, 9, ty + 16, 8, 1, GOLD if not disabled else p_sh)

	# 2. Shallow vermilion lacquer Sakazuki cup on right (朱漆金边平酒盏)
	var cy := 22 + (0 if disabled else lift)
	var lac_hi := SEAL_HI if not disabled else Color("a8776e")
	var lac := SEAL if not disabled else Color("8c625a")
	var lac_dk := SEAL_DK if not disabled else Color("6b4942")
	var rim := GOLD_HI if not disabled else WASHI_SH
	# Pedestal foot
	PixelPainter.rect(img, 22, cy + 4, 6, 3, INK)
	PixelPainter.rect(img, 23, cy + 4, 4, 2, lac_dk)
	# Wide shallow saucer bowl
	PixelPainter.ellipse(img, 25, cy + 1, 9, 4, INK)
	PixelPainter.ellipse(img, 25, cy + 1, 8, 3, lac)
	PixelPainter.ellipse(img, 25, cy, 7, 2, lac_hi)
	# Gilded lacquer inner liquid gleam
	PixelPainter.ellipse(img, 25, cy, 5, 1, Color("fae8b4") if not disabled else p_sh)
	PixelPainter.rect(img, 19, cy - 2, 12, 1, rim)
	if hover and not disabled:
		PixelPainter.pixel(img, 29, cy - 4, GOLD_HI)
		PixelPainter.pixel(img, 31, cy - 3, WASHI_HI)
	return img


static func _draw_craft_lesson(variant: String) -> Image:
	# 38x34: Indigo-brocade secret craft manual + miniature wooden carpenter's brass L-square / practice blade!
	var img := Image.create(38, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var hover := variant == "hover"
	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	PixelPainter.ellipse(img, 19, 29, 13, 4, Color(0.06, 0.03, 0.01, 0.34))

	var cy := 18 + (0 if disabled else lift)
	# 1. Crossed miniature wooden practice blade / artisan cedar ruler angled behind
	var c_hi := CEDAR_HI if not disabled else Color("b3a58d")
	var c_md := CEDAR if not disabled else Color("8f816a")
	var g_hi := GOLD_HI if not disabled else WASHI_SH
	for i in range(18):
		var px := 7 + i
		var py := cy + 7 - int(round(float(i) * 0.65))
		PixelPainter.rect(img, px - 1, py - 1, 4, 4, INK)
		PixelPainter.rect(img, px, py, 2, 2, c_hi if i > 8 else c_md)
	# Brass hilt / corner ruler ferrule
	PixelPainter.rect(img, 22, cy - 6, 5, 4, INK)
	PixelPainter.rect(img, 23, cy - 5, 3, 2, g_hi)

	# 2. Half-unrolled secret scroll / dojo manual (秘传卷) resting foreground-right
	var cov := INDIGO if not disabled else Color("6f7a85")
	var cov_hi := INDIGO_HI if not disabled else Color("8b96a1")
	PixelPainter.rect(img, 13, cy - 4, 18, 14, INK)
	PixelPainter.rect(img, 14, cy - 3, 16, 12, WASHI if not disabled else Color("ccc2ac"))
	PixelPainter.rect(img, 14, cy - 3, 16, 2, WASHI_HI if not disabled else Color("ded5c2"))
	# Indigo silk roller end on left + ink brush strokes on paper
	PixelPainter.rect(img, 11, cy - 6, 5, 18, INK)
	PixelPainter.rect(img, 12, cy - 5, 3, 16, cov)
	PixelPainter.rect(img, 12, cy - 5, 1, 16, cov_hi)
	PixelPainter.rect(img, 12, cy - 6, 3, 2, g_hi)
	PixelPainter.rect(img, 12, cy + 10, 3, 2, g_hi)
	# Brushwork calligraphy strokes + tiny vermilion master stamp
	PixelPainter.rect(img, 18, cy, 9, 1, INK)
	PixelPainter.rect(img, 18, cy + 3, 7, 1, WOOD)
	PixelPainter.rect(img, 18, cy + 6, 5, 1, INK)
	PixelPainter.rect(img, 25, cy + 4, 3, 3, SEAL_HI if not disabled else Color("96746d"))
	return img


static func _draw_rumor_fan(variant: String) -> Image:
	# 40x34: Half-open gold-dusted Japanese folding fan (泥金桧木折扇) with crimson sun & swaying tassel!
	var img := Image.create(40, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var hover := variant == "hover"
	var lift := -2 if hover else (1 if variant == "pressed" else 0)
	PixelPainter.ellipse(img, 20, 29, 12, 4, Color(0.06, 0.03, 0.01, 0.34))

	var cy := 25 + (0 if disabled else lift)
	var paper_hi := WASHI_HI if not disabled else Color("d6ccb6")
	var paper := WASHI if not disabled else Color("bfb49d")
	var gold_c := GOLD if not disabled else Color("998f7a")
	var gold_hi := GOLD_HI if not disabled else Color("b8ae97")
	var sun_c := SEAL_HI if not disabled else Color("99766f")
	var rib_c := WOOD_DK if not disabled else Color("544a40")

	# Fan wedge arc (110-degree spread radiating upward from pivot (20, cy))
	for y in range(cy - 19, cy - 1):
		for x in range(4, 36):
			var dx := float(x - 20)
			var dy := float(cy - y)
			var dist := sqrt(dx * dx + dy * dy)
			if dist < 6.5 or dist > 18.5:
				continue
			var ang := absf(atan2(dx, dy))
			if ang > 0.96:
				continue
			if dist > 17.3 or dist < 7.6 or ang > 0.89:
				PixelPainter.pixel(img, x, y, INK)
			elif dist > 15.6:
				PixelPainter.pixel(img, x, y, gold_hi if (x + y) % 2 == 0 else gold_c)
			else:
				# Pleated fold shading every few degrees
				var fold := int(floor((atan2(dx, dy) + 1.0) * 5.0)) % 2
				PixelPainter.pixel(img, x, y, paper_hi if fold == 0 else paper)
	# Crimson rising sun & gold mist motif painted on fan leaf
	PixelPainter.ellipse(img, 20, cy - 12, 3, 3, sun_c)
	PixelPainter.rect(img, 12, cy - 10, 5, 1, gold_c)
	PixelPainter.rect(img, 24, cy - 13, 5, 1, gold_c)

	# Dark walnut fan ribs converging to brass rivet pivot
	for ang_step in [-0.72, -0.36, 0.0, 0.36, 0.72]:
		for r in range(2, 10):
			var rx := 20 + int(round(sin(ang_step) * float(r)))
			var ry := cy - int(round(cos(ang_step) * float(r)))
			PixelPainter.pixel(img, rx, ry, rib_c)
	PixelPainter.rect(img, 18, cy - 2, 4, 4, INK)
	PixelPainter.rect(img, 19, cy - 1, 2, 2, gold_hi)
	# Tiny celadon silk tassel hanging from pivot
	var tas := CELADON_HI if not disabled else Color("85918c")
	PixelPainter.rect(img, 21, cy + 1, 2, 4, INK)
	PixelPainter.rect(img, 22, cy + 1, 1, 4, tas)
	if hover and not disabled:
		PixelPainter.pixel(img, 23, cy + 4, CELADON)
	return img


static func _draw_omamori_charm(variant: String) -> Image:
	# 34x38: Hanging brocade Japanese Omamori lucky charm pouch with braided red-gold Agemaki knot!
	# Variant supports optional palette hexes "normal" or "b53e2e|f4d47c" (or "disabled").
	var img := Image.create(34, 38, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var disabled := variant == "disabled"
	var main_c := SEAL
	var trim_c := GOLD_HI
	if not disabled and variant.contains("|"):
		var parts := variant.split("|")
		if parts.size() >= 2:
			main_c = Color(String(parts[0]))
			trim_c = Color(String(parts[1]))
	elif disabled:
		main_c = Color("8c8070")
		trim_c = Color("bfb5a2")
	var main_hi := main_c.lightened(0.22)
	var main_dk := main_c.darkened(0.28)

	# 1. Braided silk hanging loop + ornamental Agemaki bow knot at top
	var cord := SEAL_HI if not disabled else Color("9e8f7e")
	PixelPainter.rect(img, 16, 1, 2, 6, cord)
	PixelPainter.rect(img, 14, 2, 6, 1, cord)
	# Agemaki knot wings
	PixelPainter.rect(img, 11, 6, 4, 3, INK)
	PixelPainter.rect(img, 12, 7, 2, 1, cord)
	PixelPainter.rect(img, 19, 6, 4, 3, INK)
	PixelPainter.rect(img, 20, 7, 2, 1, cord)
	PixelPainter.rect(img, 15, 6, 4, 4, INK)
	PixelPainter.rect(img, 16, 7, 2, 2, trim_c)

	# 2. Classic tapered brocade Omamori pouch silhouette (angled shoulders, rounded bottom!)
	for y in range(10, 33):
		var inset := 0
		if y < 14:
			inset = 14 - y
		elif y > 30:
			inset = y - 30
		var x0 := 8 + inset
		var x1 := 25 - inset
		PixelPainter.pixel(img, x0 - 1, y, INK)
		PixelPainter.pixel(img, x1 + 1, y, INK)
		if y == 10 or y == 32:
			PixelPainter.rect(img, x0, y, x1 - x0 + 1, 1, INK)
		else:
			PixelPainter.rect(img, x0, y, x1 - x0 + 1, 1, main_c)
			PixelPainter.rect(img, x0, y, 3, 1, main_hi)
			PixelPainter.rect(img, x1 - 2, y, 3, 1, main_dk)
	# Woven gold brocade diamond motif & central vertical cream title slip ("守")
	PixelPainter.rect(img, 9, 14, 16, 1, trim_c)
	PixelPainter.rect(img, 9, 29, 16, 1, trim_c)
	for py in [17, 21, 25]:
		PixelPainter.pixel(img, 10, py, trim_c)
		PixelPainter.pixel(img, 23, py, trim_c)
	PixelPainter.rect(img, 14, 16, 6, 12, WASHI if not disabled else Color("cfc6b2"))
	PixelPainter.rect(img, 15, 17, 4, 10, WASHI_HI if not disabled else Color("ded5c2"))
	# Tiny calligraphy brush glyph inside slip
	PixelPainter.rect(img, 16, 18, 2, 1, INK)
	PixelPainter.rect(img, 15, 20, 4, 1, INK)
	PixelPainter.rect(img, 16, 22, 2, 3, SEAL if not disabled else Color("85726a"))
	# Dangling golden silk tassel at bottom tip
	PixelPainter.rect(img, 16, 33, 2, 4, INK)
	PixelPainter.rect(img, 16, 33, 2, 3, trim_c)
	PixelPainter.pixel(img, 15, 36, cord)
	PixelPainter.pixel(img, 18, 36, cord)
	return img


static func _draw_keepsake_box(variant: String) -> Image:
	# 34x32: Handcrafted Paulownia keepsake box ("桐木礼匣") tied with crimson-gold Mizuhiki bow!
	# Offered at 0 cost when an NPC reaches Lv.5「营地挚友」; lid lifts subtly on hover revealing warm gold light.
	var img := Image.create(34, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hover := variant == "hover"
	var pressed := variant == "pressed"
	var disabled := variant == "disabled"
	var py := 1 if pressed else 0
	var lid_lift := -1 if (hover and not disabled) else 0

	var wood_hi := Color("f7ead0") if not disabled else Color("cfc7b8")
	var wood := Color("e6ce9e") if not disabled else Color("b3ab9c")
	var wood_mid := Color("c9aa74") if not disabled else Color("968e80")
	var wood_dk := Color("947447") if not disabled else Color("70695e")
	var rib := SEAL if not disabled else Color("8c7d72")
	var rib_hi := SEAL_HI if not disabled else Color("a39489")
	var gold := GOLD_HI if not disabled else Color("c4bca8")

	# 1. Grounded wooden box body (y = 14..28)
	PixelPainter.rect(img, 5, 14 + py, 24, 15, INK)
	PixelPainter.rect(img, 6, 15 + py, 22, 13, wood_mid)
	PixelPainter.rect(img, 6, 15 + py, 22, 2, wood_dk) # lid shadow lip
	PixelPainter.rect(img, 7, 17 + py, 16, 10, wood)
	PixelPainter.rect(img, 7, 17 + py, 3, 10, wood_hi)
	# Subtle horizontal wood grain streaks
	PixelPainter.rect(img, 9, 20 + py, 12, 1, wood_mid)
	PixelPainter.rect(img, 11, 24 + py, 10, 1, wood_mid)
	# Feet notches at bottom corners
	PixelPainter.rect(img, 7, 28 + py, 4, 2, INK)
	PixelPainter.rect(img, 23, 28 + py, 4, 2, INK)
	PixelPainter.rect(img, 8, 28 + py, 2, 1, wood_dk)
	PixelPainter.rect(img, 24, 28 + py, 2, 1, wood_dk)

	# Warm golden aura peeking from under lifted lid on hover
	if hover and not disabled:
		PixelPainter.rect(img, 6, 14 + py, 22, 2, Color("fff3bd"))
		PixelPainter.rect(img, 8, 15 + py, 18, 1, gold)

	# 2. Beveled Paulownia lid (y = 8..14 + lid_lift)
	var ly := 8 + py + lid_lift
	PixelPainter.rect(img, 4, ly, 26, 7, INK)
	PixelPainter.rect(img, 5, ly + 1, 24, 5, wood)
	PixelPainter.rect(img, 5, ly + 1, 24, 2, wood_hi)
	PixelPainter.rect(img, 5, ly + 5, 24, 1, wood_dk)
	# Vertical ribbon band across body & lid (crimson + gold Mizuhiki twin cords)
	PixelPainter.rect(img, 15, 15 + py, 4, 13, INK)
	PixelPainter.rect(img, 16, 15 + py, 1, 13, rib_hi)
	PixelPainter.rect(img, 17, 15 + py, 1, 13, gold)
	PixelPainter.rect(img, 15, ly, 4, 7, INK)
	PixelPainter.rect(img, 16, ly + 1, 1, 5, rib_hi)
	PixelPainter.rect(img, 17, ly + 1, 1, 5, gold)
	# Horizontal cord across box front
	PixelPainter.rect(img, 6, 21 + py, 22, 2, rib)
	PixelPainter.rect(img, 6, 22 + py, 22, 1, gold)

	# 3. Ornamental crimson-gold Mizuhiki bow knot on top of lid
	var ky := ly - 4
	PixelPainter.rect(img, 10, ky + 1, 5, 4, INK)
	PixelPainter.rect(img, 11, ky + 2, 3, 2, rib_hi)
	PixelPainter.pixel(img, 12, ky + 2, gold)
	PixelPainter.rect(img, 19, ky + 1, 5, 4, INK)
	PixelPainter.rect(img, 20, ky + 2, 3, 2, rib)
	PixelPainter.pixel(img, 21, ky + 2, gold)
	PixelPainter.rect(img, 15, ky + 1, 4, 4, INK)
	PixelPainter.rect(img, 16, ky + 2, 2, 2, gold)

	# 4. Tiny folded cream-gold Noshi etiquette slip at lid corner
	PixelPainter.rect(img, 22, ly + 2, 5, 4, INK)
	PixelPainter.rect(img, 23, ly + 3, 3, 2, WASHI_HI if not disabled else Color("d6cec0"))
	PixelPainter.pixel(img, 24, ly + 3, rib_hi)

	# Crisp twin gold sparkles on hover
	if hover and not disabled:
		PixelPainter.pixel(img, 6, ky + 1, Color("fff5c2"))
		PixelPainter.pixel(img, 28, ky + 2, gold)
	return img


static func _draw_romance_fan(variant: String) -> Image:
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var rose := Color("806864") if muted else Color("d65a6a")
	var rose_hi := Color("9c8682") if muted else Color("f598a4")
	var rose_dk := Color("594744") if muted else Color("9e3444")
	var trim := Color("9c8c78") if muted else GOLD_HI
	PixelPainter.ellipse(img, 22, 34, 12, 3, Color(0.05, 0.03, 0.02, 0.30))
	for r in range(8, 20):
		var span := int(round(float(r) * 0.92))
		for dx in range(-span, span + 1):
			var px := 22 + dx
			var py := 30 - r
			if px < 2 or px > 41 or py < 3 or py > 35:
				continue
			if abs(dx) == span or r == 19 or r == 8:
				img.set_pixel(px, py, INK)
			elif r >= 16:
				img.set_pixel(px, py, rose_hi)
			elif r >= 12:
				img.set_pixel(px, py, rose)
			else:
				img.set_pixel(px, py, rose_dk)
	for off in [-9, -4, 0, 4, 9]:
		img.fill_rect(Rect2i(22 + off, 16, 1, 12), trim)
	img.fill_rect(Rect2i(20, 27, 5, 6), INK)
	img.fill_rect(Rect2i(21, 28, 3, 4), WOOD_HI)
	img.set_pixel(22, 30, trim)
	return img


static func _draw_red_knot(variant: String) -> Image:
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var red := Color("7d6864") if muted else Color("c9382e")
	var red_hi := Color("9e8884") if muted else Color("f2685a")
	var gold := Color("9c8c78") if muted else GOLD_HI
	PixelPainter.ellipse(img, 22, 34, 13, 3, Color(0.05, 0.03, 0.02, 0.30))
	PixelPainter.ellipse(img, 16, 17, 7, 6, INK)
	PixelPainter.ellipse(img, 28, 17, 7, 6, INK)
	PixelPainter.ellipse(img, 16, 17, 6, 5, red)
	PixelPainter.ellipse(img, 28, 17, 6, 5, red)
	PixelPainter.ellipse(img, 16, 17, 2, 2, Color(0, 0, 0, 0))
	PixelPainter.ellipse(img, 28, 17, 2, 2, Color(0, 0, 0, 0))
	img.fill_rect(Rect2i(19, 13, 6, 8), INK)
	img.fill_rect(Rect2i(20, 14, 4, 6), gold)
	img.fill_rect(Rect2i(21, 15, 2, 4), red_hi)
	img.fill_rect(Rect2i(15, 22, 3, 10), INK)
	img.fill_rect(Rect2i(26, 22, 3, 10), INK)
	img.fill_rect(Rect2i(16, 22, 1, 9), red)
	img.fill_rect(Rect2i(27, 22, 1, 9), red)
	img.fill_rect(Rect2i(15, 30, 3, 4), gold)
	img.fill_rect(Rect2i(26, 30, 3, 4), gold)
	return img


static func _draw_spouse_box(variant: String) -> Image:
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var lacq := Color("6b5d56") if muted else Color("a83228")
	var lacq_hi := Color("8a7a72") if muted else Color("d95243")
	var gold := Color("9c8c78") if muted else GOLD_HI
	PixelPainter.ellipse(img, 22, 34, 14, 3, Color(0.05, 0.03, 0.02, 0.30))
	img.fill_rect(Rect2i(10, 12, 24, 21), INK)
	img.fill_rect(Rect2i(11, 13, 22, 19), lacq)
	img.fill_rect(Rect2i(11, 13, 22, 5), lacq_hi)
	img.fill_rect(Rect2i(11, 22, 22, 2), INK)
	img.fill_rect(Rect2i(20, 11, 4, 22), gold)
	img.fill_rect(Rect2i(17, 9, 10, 4), INK)
	img.fill_rect(Rect2i(18, 10, 8, 2), gold)
	return img


static func _draw_festival_lantern(variant: String) -> Image:
	# 44x40: Glowing Japanese festival paper lantern (祭典提灯) with dynamic festival palette & golden tassel
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var accent := Color("d94e34")
	var trim := Color("fae088")
	if not muted and variant.contains("|"):
		var parts := variant.split("|")
		if parts.size() >= 2 and parts[0].is_valid_html_color() and parts[1].is_valid_html_color():
			accent = Color(parts[0])
			trim = Color(parts[1])
	var body_c := Color("6e625a") if muted else accent
	var body_hi := Color("8a7c72") if muted else accent.lightened(0.28)
	var body_dk := Color("4f453f") if muted else accent.darkened(0.28)
	var gold_c := Color("9c8c78") if muted else trim
	PixelPainter.ellipse(img, 22, 36, 12, 3, Color(0.05, 0.03, 0.02, 0.30))
	if not muted:
		# Soft warm festive halo around lantern
		PixelPainter.ellipse(img, 22, 19, 15, 13, Color(trim.r, trim.g, trim.b, 0.18))
	# Hanging brass hook & top cap
	img.fill_rect(Rect2i(21, 2, 2, 5), INK)
	img.fill_rect(Rect2i(19, 3, 6, 2), gold_c)
	img.fill_rect(Rect2i(16, 6, 12, 4), INK)
	img.fill_rect(Rect2i(17, 7, 10, 2), WOOD_DK if muted else Color("3b2416"))
	img.fill_rect(Rect2i(18, 7, 8, 1), gold_c)
	# Ribbed paper lantern body
	PixelPainter.ellipse(img, 22, 19, 11, 10, INK)
	PixelPainter.ellipse(img, 22, 19, 10, 9, body_c)
	PixelPainter.ellipse(img, 22, 19, 6, 8, body_hi)
	PixelPainter.ellipse(img, 22, 19, 3, 5, WASHI_HI if not muted else Color("a89c90"))
	# Horizontal bamboo paper ribs
	for ry in [13, 17, 21, 25]:
		img.fill_rect(Rect2i(13, ry, 18, 1), Color(body_dk.r, body_dk.g, body_dk.b, 0.55))
	# Bottom lacquered collar & swaying tassel
	img.fill_rect(Rect2i(16, 28, 12, 3), INK)
	img.fill_rect(Rect2i(17, 29, 10, 1), gold_c)
	img.fill_rect(Rect2i(20, 31, 4, 6), INK)
	img.fill_rect(Rect2i(21, 31, 2, 5), gold_c)
	if not muted:
		img.set_pixel(8, 11, trim)
		img.set_pixel(35, 13, WASHI_HI)
		img.set_pixel(33, 27, trim)
	return img


static func _draw_stroll_parasol(variant: String) -> Image:
	# 44x40: Tilted handmade Japanese wagasa oiled-paper parasol (和风纸伞) for scenic camp strolls
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var canopy := Color("6c6862") if muted else CELADON
	var canopy_hi := Color("8c867d") if muted else CELADON_HI
	var canopy_dk := Color("4f4b46") if muted else CELADON_DK
	var rib_c := Color("9c9080") if muted else GOLD_HI
	PixelPainter.ellipse(img, 22, 35, 13, 3, Color(0.05, 0.03, 0.02, 0.28))
	# Bamboo handle shaft
	for i in range(18):
		var hx := 15 + int(round(float(i) * 0.45))
		var hy := 33 - i
		img.fill_rect(Rect2i(hx - 1, hy - 1, 3, 3), INK)
		img.set_pixel(hx, hy, WOOD_HI if not muted else Color("807468"))
	# Dome canopy with scalloped bamboo ribs
	PixelPainter.ellipse(img, 24, 17, 14, 9, INK)
	PixelPainter.ellipse(img, 24, 17, 13, 8, canopy)
	img.fill_rect(Rect2i(9, 19, 30, 10), Color(0, 0, 0, 0))
	# Scalloped bottom rim
	for sx in range(11, 37, 4):
		img.fill_rect(Rect2i(sx, 18, 4, 2), INK)
		img.fill_rect(Rect2i(sx + 1, 17, 2, 2), canopy_dk)
	# Highlight dome & center finial
	PixelPainter.ellipse(img, 22, 13, 7, 4, canopy_hi)
	for rx in [16, 20, 24, 28, 32]:
		img.fill_rect(Rect2i(rx, 11, 1, 7), Color(rib_c.r, rib_c.g, rib_c.b, 0.65))
	img.fill_rect(Rect2i(23, 6, 3, 4), INK)
	img.fill_rect(Rect2i(24, 7, 1, 2), rib_c)
	return img


static func _draw_birthday_mochi(variant: String) -> Image:
	# 44x40: Festive stacked pink-and-white birthday celebration mochi on cedar sanbo tray with golden blossom
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var hover := (variant == "hover")
	var lift := -2 if hover else 0
	var pink := Color("827574") if muted else Color("f08da0")
	var pink_hi := Color("9e908f") if muted else Color("ffc4d0")
	var cream := Color("999084") if muted else WASHI_HI
	var cream_sh := Color("7d7468") if muted else WASHI_SH
	var tray := Color("6e6258") if muted else CEDAR
	var tray_hi := Color("8c7d70") if muted else CEDAR_HI
	var gold_c := Color("9c8c78") if muted else GOLD_HI
	PixelPainter.ellipse(img, 22, 35, 14, 3, Color(0.05, 0.03, 0.02, 0.30))
	# Cedar wooden sanbo stand
	img.fill_rect(Rect2i(10, 26 + lift, 24, 4), INK)
	img.fill_rect(Rect2i(11, 27 + lift, 22, 2), tray_hi)
	img.fill_rect(Rect2i(15, 29 + lift, 14, 6), INK)
	img.fill_rect(Rect2i(16, 30 + lift, 12, 4), tray)
	img.fill_rect(Rect2i(20, 31 + lift, 4, 2), INK)
	# Bottom festive sakura pink mochi tier
	PixelPainter.ellipse(img, 22, 23 + lift, 11, 5, INK)
	PixelPainter.ellipse(img, 22, 23 + lift, 10, 4, pink)
	PixelPainter.ellipse(img, 20, 22 + lift, 7, 2, pink_hi)
	# Top snow-white mochi tier
	PixelPainter.ellipse(img, 22, 16 + lift, 8, 4, INK)
	PixelPainter.ellipse(img, 22, 16 + lift, 7, 3, cream)
	PixelPainter.ellipse(img, 23, 18 + lift, 6, 1, cream_sh)
	# Golden celebratory blossom & candle spark on top
	PixelPainter.ellipse(img, 22, 10 + lift, 4, 3, INK)
	PixelPainter.ellipse(img, 22, 10 + lift, 3, 2, gold_c)
	img.set_pixel(22, 9 + lift, SEAL_HI if not muted else Color("a38c84"))
	if not muted:
		img.set_pixel(9, 13 + lift, gold_c)
		img.set_pixel(34, 15 + lift, pink_hi)
	return img


static func _draw_story_scroll(variant: String) -> Image:
	# 44x40: Unrolled gilded emaki story scroll with twin crimson-tied walnut rollers & red hanko seal
	var img := Image.create(44, 40, false, Image.FORMAT_RGBA8)
	var muted := (variant == "disabled")
	var hover := (variant == "hover")
	var lift := -2 if hover else 0
	var paper := Color("9e9586") if muted else WASHI
	var paper_hi := Color("b8afa0") if muted else WASHI_HI
	var gold_c := Color("948874") if muted else GOLD_HI
	var seal_c := Color("7d635e") if muted else SEAL_HI
	var rod_c := Color("63574f") if muted else WOOD_HI
	PixelPainter.ellipse(img, 22, 35, 14, 3, Color(0.05, 0.03, 0.02, 0.30))
	# Top & bottom wooden rollers with gold end caps
	img.fill_rect(Rect2i(7, 8 + lift, 30, 5), INK)
	img.fill_rect(Rect2i(8, 9 + lift, 28, 3), rod_c)
	img.fill_rect(Rect2i(8, 9 + lift, 3, 3), gold_c)
	img.fill_rect(Rect2i(33, 9 + lift, 3, 3), gold_c)
	img.fill_rect(Rect2i(7, 27 + lift, 30, 5), INK)
	img.fill_rect(Rect2i(8, 28 + lift, 28, 3), rod_c)
	img.fill_rect(Rect2i(8, 28 + lift, 3, 3), gold_c)
	img.fill_rect(Rect2i(33, 28 + lift, 3, 3), gold_c)
	# Washi scroll sheet with gold borders
	img.fill_rect(Rect2i(10, 12 + lift, 24, 16), INK)
	img.fill_rect(Rect2i(11, 13 + lift, 22, 14), paper)
	img.fill_rect(Rect2i(11, 13 + lift, 2, 14), gold_c)
	img.fill_rect(Rect2i(31, 13 + lift, 2, 14), gold_c)
	img.fill_rect(Rect2i(13, 13 + lift, 18, 2), paper_hi)
	# Crisp vertical brushwork lines & crimson seal
	for bx in [27, 23, 19]:
		img.fill_rect(Rect2i(bx, 15 + lift, 1, 9), INK)
	img.fill_rect(Rect2i(14, 20 + lift, 4, 4), seal_c)
	img.set_pixel(15, 21 + lift, paper_hi)
	# Crimson ribbon knot above
	img.fill_rect(Rect2i(20, 4 + lift, 4, 5), INK)
	img.fill_rect(Rect2i(21, 5 + lift, 2, 3), seal_c)
	if hover and not muted:
		img.set_pixel(36, 7 + lift, gold_c)
		img.set_pixel(8, 25 + lift, gold_c)
	return img


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
