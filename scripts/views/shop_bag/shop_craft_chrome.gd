class_name ShopCraftChrome
extends RefCounted
## 商铺与行囊专属和风拟物器物组件库（零生硬外描边、实木/和纸/染布材质光影 + 减动效严守）。
## 提供：
## - NorenValance：特惠摊绀青暖帘檐 + 竹竿 + 微风轻摆
## - DailyPedestalTile：绯红毛毡陈列台座 + 红绳垂挂折价木札 + 售罄朱砂方印
## - ShelfGoodsTile：实木百货架层板陈列品 + 层板前缘和纸价牌 + 悬停微浮
## - BrassBalanceScale：回收寄售柜实时黄铜天平（左托器物、右托小判金）
## - LuckyBellButton：手摇招财福铃「招来新货」器物按钮
## - HankoStampFx：购/售/刷新即时朱砂落印动效
## - PaulowniaCubbyCell：行囊凹刻桐木多宝格 + 锦缎袱纱座垫 + 木刻计数角牌
## - ArtifactShowcaseStage：行囊黑漆绒垫器物展台 + 暖光束 + 竖排品级印

const MotionGuard = preload("res://scripts/views/shared/rendering/motion_guard.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const ResourceText = preload("res://scripts/views/shared/widgets/resource_text.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/textures/walnut_grain.png")
const BAMBOO_TEX: Texture2D = preload("res://assets/ui/textures/bamboo_grain.png")

static var _glow_tex: ImageTexture = null


static func soft_glow_texture() -> Texture2D:
	if _glow_tex != null:
		return _glow_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex


static func draw_soft_glow(ctrl: CanvasItem, center: Vector2, radius: float, col: Color) -> void:
	var tex := soft_glow_texture()
	if tex == null or radius <= 1.0:
		return
	ctrl.draw_texture_rect(tex, Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)), false, col)


static func fukusa_tint(rarity: String) -> Color:
	match rarity:
		"uncommon":
			return Color("4c6b53") # Bamboo sage silk
		"rare":
			return Color("365273") # Aizome indigo silk
		"epic":
			return Color("7d342b") # Urushi crimson silk
		"legendary":
			return Color("9e6e1f") # Imperial gold brocade silk
		_:
			return Color("665542") # Natural woven hemp


static func style_empty_button(btn: Button) -> void:
	var empty := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", empty)
	btn.add_theme_stylebox_override("hover", empty)
	btn.add_theme_stylebox_override("pressed", empty)
	btn.add_theme_stylebox_override("disabled", empty)
	btn.add_theme_stylebox_override("focus", empty)
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## ── 1. 特惠摊：绀青染布暖帘檐（竹竿 + 5 幅垂布 + 家纹圆章 + 微风呼吸）───────────────
class NorenValance extends Control:
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _t := 0.0
	var _redraw_clock := MotionGuard.RedrawClock.new()
	static var GLYPHS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/shop_bag_ui.json").data["shop_craft_chrome.glyphs"])

	func _init() -> void:
		custom_minimum_size = Vector2(0, 46)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _ready() -> void:
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		set_process(motion_enabled and MotionGuard.visible(self))

	func _process(delta: float) -> void:
		if motion_enabled:
			_t += delta
			if _redraw_clock.step(delta):
				queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0:
			return
		var font: Font = Typography.PLAQUE
		# Soft shadow cast on stall top beneath the noren
		draw_rect(Rect2(10.0, h - 7.0, w - 20.0, 7.0), Color(0.06, 0.03, 0.02, 0.34))
		# Bamboo cross-pole with antique brass end-caps
		draw_rect(Rect2(6.0, 5.0, w - 12.0, 6.0), Color("7b5a34"))
		draw_rect(Rect2(6.0, 5.0, w - 12.0, 2.0), Color("bfa06b", 0.85))
		draw_rect(Rect2(6.0, 10.0, w - 12.0, 1.0), Color("362414"))
		# Bamboo nodes
		for nx in [w * 0.25, w * 0.50, w * 0.75]:
			draw_rect(Rect2(nx - 1.0, 4.0, 3.0, 8.0), Color("51391f"))
			draw_rect(Rect2(nx, 4.0, 1.0, 8.0), Color("d4b680", 0.6))
		# Brass end-caps
		draw_rect(Rect2(2.0, 4.0, 6.0, 8.0), Color("b89149"))
		draw_rect(Rect2(w - 8.0, 4.0, 6.0, 8.0), Color("b89149"))

		# Five indigo aizome linen flaps with stitched hem & hand-dyed medallions
		var count := GLYPHS.size()
		var gap := 6.0
		var pad_x := 16.0
		var flap_w := (w - pad_x * 2.0 - gap * float(count - 1)) / float(count)
		for i in count:
			var fx := pad_x + float(i) * (flap_w + gap)
			var sway := sin(_t * 1.65 + float(i) * 0.75) * 1.4 if motion_enabled else 0.0
			# Hemp rod loops
			for lx in [fx + 14.0, fx + flap_w - 18.0]:
				draw_rect(Rect2(lx, 3.0, 4.0, 9.0), Color("d9cbb0"))
				draw_rect(Rect2(lx + 1.0, 3.0, 1.0, 9.0), Color("f5ecd9", 0.7))
			# Flap cloth polygon (subtle breeze sway at bottom edge)
			var pts := PackedVector2Array([
				Vector2(fx, 10.0),
				Vector2(fx + flap_w, 10.0),
				Vector2(fx + flap_w + sway, h - 4.0),
				Vector2(fx + sway, h - 4.0),
			])
			draw_colored_polygon(pts, Color("293c57"))
			# Subtle fabric fold catchlight & right shadow
			draw_line(Vector2(fx + 3.0, 11.0), Vector2(fx + 3.0 + sway, h - 5.0), Color("46648b", 0.55), 2.0)
			draw_line(Vector2(fx + flap_w - 2.0, 11.0), Vector2(fx + flap_w - 2.0 + sway, h - 5.0), Color("192638", 0.65), 2.0)
			# Stitched bottom border line
			draw_line(Vector2(fx + 3.0 + sway, h - 7.0), Vector2(fx + flap_w - 3.0 + sway, h - 7.0), Color("d4c4a4", 0.35), 1.0)
			# Dyed circular crest ring + kanji glyph
			var cx := fx + flap_w * 0.5 + sway * 0.55
			var cy := 25.0
			draw_arc(Vector2(cx, cy), 10.5, 0.0, TAU, 24, Color("efe4cd", 0.85), 1.4, true)
			if font != null:
				var g: String = GLYPHS[i]
				var gsz := Typography.text_size(font, g, 12)
				Typography.draw_text(self, font, Vector2(cx - gsz.x * 0.5, cy + 4.5), g, 12, Color("f6ebd6"))


## ── 2. 特惠摊：绯红毛毡陈列台座 + 红绳折价木札 + 售罄「完売」朱砂方印 ──────────────
class DailyPedestalTile extends MotionGuard.HoverButton:
	var item_name := ""
	var season_tag := ""
	var icon_tex: Texture2D
	var price := 0
	var orig_price := 0
	var discount_pct := 0
	var remaining := 1
	var stock := 1
	var rarity := "common"
	var is_selected := false
	var _sway_t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(154, 178)
		ShopCraftChrome.style_empty_button(self)

	func _hover_target() -> float:
		return 1.0 if (is_hovered() or is_selected) else 0.0

	func _process(delta: float) -> void:
		var next := lerpf(_hover_t, _hover_target(), minf(1.0, delta * 14.0))
		if absf(next - _hover_t) > 0.002 or is_hovered():
			_hover_t = next
			_sway_t += delta * (4.2 if is_hovered() else 1.2)
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0:
			return
		var sold_out := remaining <= 0
		var lift := _hover_t * 3.5 if (motion_enabled and not sold_out) else (2.0 if is_selected and not sold_out else 0.0)
		var rar_col := ItemIcons.rarity_color(rarity)

		# 1. Warm soft lantern halo behind selected / hovered artifact on crimson felt
		if is_selected or _hover_t > 0.05:
			var glow_a := (0.42 if is_selected else 0.24 * _hover_t)
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 58.0), 58.0, Color(1.0, 0.90, 0.62, glow_a))

		# 2. Black-lacquer octagonal/rounded display pedestal sitting on crimson felt
		var ped_y := 86.0
		# Pedestal shadow on felt
		draw_rect(Rect2(24.0, ped_y + 10.0, w - 48.0, 7.0), Color(0.18, 0.04, 0.03, 0.52))
		# Pedestal body & gold rim
		draw_rect(Rect2(26.0, ped_y, w - 52.0, 12.0), Color("281b14"))
		draw_rect(Rect2(22.0, ped_y - 3.0, w - 44.0, 5.0), Color("3c281c"))
		draw_rect(Rect2(23.0, ped_y - 3.0, w - 46.0, 1.5), Color("d9b266", 0.85 if is_selected else 0.52))
		# Soft silk mat on pedestal top tinted by rarity
		var mat_c := ShopCraftChrome.fukusa_tint(rarity)
		draw_rect(Rect2(30.0, ped_y - 1.5, w - 60.0, 3.0), mat_c.lightened(0.18))

		# 3. Grounded contact shadow + crisp 56x56 pixel artifact icon
		var sh_w := lerpf(38.0, 30.0, _hover_t)
		draw_rect(Rect2(w * 0.5 - sh_w * 0.5, ped_y - 4.0, sh_w, 4.0), Color(0.08, 0.03, 0.02, 0.45))
		if icon_tex != null:
			var ico_sz := 56.0
			var ico_pos := Vector2(roundf((w - ico_sz) * 0.5), roundf(28.0 - lift))
			var tint := Color(0.65, 0.62, 0.58, 0.55) if sold_out else Color.WHITE
			draw_texture_rect(icon_tex, Rect2(ico_pos, Vector2(ico_sz, ico_sz)), false, tint)

		# 4. Hanging Cedar Wooden Discount Tag (top-right, tied with red braided cord)
		if discount_pct > 0 and not sold_out:
			var sway_x := sin(_sway_t) * 2.2 if (motion_enabled and is_hovered()) else 0.0
			var anchor := Vector2(w - 28.0, 4.0)
			var tag_top := Vector2(w - 28.0 + sway_x, 14.0)
			draw_line(anchor, tag_top, Color("d95344"), 1.6)
			draw_circle(anchor, 2.0, Color("e6c077"))
			var tag_r := Rect2(tag_top.x - 21.0, tag_top.y, 42.0, 20.0)
			# Shadow + Hinoki wood tag
			draw_rect(Rect2(tag_r.position + Vector2(1.5, 2.0), tag_r.size), Color(0.12, 0.03, 0.02, 0.42))
			draw_rect(tag_r, Color("e9d5ab"))
			draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 2.0), Color("faf0d7"))
			draw_rect(Rect2(tag_r.position.x, tag_r.position.y + 3.0, 3.0, tag_r.size.y - 6.0), UI.SEAL)
			var f_cap: Font = Typography.HEADING
			if f_cap != null:
				var dtxt := "-%d%%" % discount_pct
				var dsz := Typography.text_size(f_cap, dtxt, 11)
				Typography.draw_text(self, f_cap, Vector2(tag_r.get_center().x - dsz.x * 0.5 + 1.0, tag_r.position.y + 14.0), dtxt, 11, UI.SEAL)

		# 4b. Optional Seasonal Tag pill at top-left (春令 / 夏令 / 秋令 / 冬令)
		if not season_tag.is_empty() and not sold_out:
			var f_s: Font = Typography.CAPTION
			if f_s != null:
				var s_sz := Typography.text_size(f_s, season_tag, 10)
				var s_r := Rect2(8.0, 12.0, s_sz.x + 10.0, 18.0)
				draw_rect(s_r, Color("4a2e19", 0.92))
				draw_rect(Rect2(s_r.position.x, s_r.position.y, s_r.size.x, 1.5), Color("e6c077", 0.85))
				Typography.draw_text(self, f_s, Vector2(s_r.position.x + 5.0, s_r.position.y + 13.0), season_tag, 10, Color("fae4ad"))

		# 5. Pinned Washi Price Slip directly below the lacquer pedestal
		var slip_r := Rect2(8.0, 108.0, w - 16.0, h - 114.0)
		draw_rect(Rect2(slip_r.position + Vector2(0.0, 3.0), slip_r.size), Color(0.14, 0.03, 0.02, 0.42))
		var slip_bg := Color("fbf5e6") if is_selected else (Color("e8dec8") if sold_out else Color("f2e8d2"))
		draw_rect(slip_r, slip_bg)
		UI.draw_washi_grain(self, slip_r, 0.22, Color(1.0, 0.98, 0.92))
		# Brass tack pin at top center of price slip
		draw_circle(Vector2(slip_r.get_center().x, slip_r.position.y + 5.0), 2.5, Color("b89149"))
		draw_circle(Vector2(slip_r.get_center().x - 0.6, slip_r.position.y + 4.4), 1.0, Color("f6e0a8"))
		# Top selection vermilion/rarity brush bar (zero full outline!)
		if is_selected:
			draw_rect(Rect2(slip_r.position.x, slip_r.position.y, slip_r.size.x, 3.0), rar_col)
			draw_rect(Rect2(slip_r.position.x, slip_r.end.y - 2.0, slip_r.size.x, 2.0), Color("b89149", 0.55))

		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		if fh != null:
			Typography.draw_centered_caption(self, Vector2(slip_r.get_center().x, slip_r.position.y + 24.0), slip_r.size.x - 8.0, fh, item_name, 12, UI.MUTED if sold_out else UI.INK)
		if fc != null:
			var price_pos := Vector2(slip_r.get_center().x, slip_r.position.y + 42.0)
			if sold_out:
				var sold := GameText.shop_bag_ui("shop_page.fill_caravan_stall.btn_txt")
				Typography.draw_text(self, fc, price_pos - Vector2(Typography.text_width(fc, sold, 12) * 0.5, 0), sold, 12, UI.MUTED)
			else:
				ShopCraftChrome.draw_gold_amount(self, price_pos, fc, GameText.shop_bag_ui("shop_craft_chrome.draw.p_txt") % price, 12, UI.SEAL)
			var s_txt := (GameText.shop_bag_ui("shop_craft_chrome.draw.s_txt") % [orig_price, remaining, stock]) if not sold_out else GameText.shop_bag_ui("shop_craft_chrome.draw.s_txt_2")
			var ssz := Typography.text_size(fc, s_txt, 10)
			Typography.draw_text(self, fc, Vector2(slip_r.get_center().x - ssz.x * 0.5, slip_r.position.y + 57.0), s_txt, 10, UI.MUTED)

		# 6. Hand-stamped vermilion square Hanko seal ("完売") when sold out
		if sold_out:
			var sr := Rect2(w * 0.5 - 24.0, 36.0, 48.0, 44.0)
			draw_rect(sr, Color(0.75, 0.22, 0.17, 0.16))
			draw_rect(sr, Color(0.75, 0.22, 0.17, 0.85), false, 2.2)
			if fh != null:
				var st := GameText.shop_bag_ui("shop_craft_chrome.draw.st")
				var st_sz := Typography.text_size(fh, st, 16)
				Typography.draw_text(self, fh, Vector2(sr.get_center().x - st_sz.x * 0.5, sr.get_center().y + 6.0), st, 16, Color(0.76, 0.20, 0.15, 0.92))


## ── 3. 常备百货架：实木层板单品位（器物稳坐杉木层板 + 前缘钉挂和纸价牌）────────────
class ShelfGoodsTile extends MotionGuard.HoverButton:
	var item_name := ""
	var icon_tex: Texture2D
	var price := 0
	var owned := 0
	var unlocked := true
	var camp_req := 1
	var rarity := "common"
	var is_selected := false

	func _init() -> void:
		custom_minimum_size = Vector2(102, 134)
		ShopCraftChrome.style_empty_button(self)

	func _hover_target() -> float:
		return 1.0 if (is_hovered() or is_selected) else 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0:
			return
		var shelf_y := 74.0
		var lift := _hover_t * 3.0 if (motion_enabled and unlocked) else (1.5 if is_selected and unlocked else 0.0)

		# 1. Warm soft lantern alcove spotlight behind hovered/selected item
		if is_selected or _hover_t > 0.05:
			var a := 0.44 if is_selected else 0.24 * _hover_t
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 44.0), 48.0, Color(1.0, 0.89, 0.62, a))

		# 2. Grounded elliptical contact shadow right on the wooden shelf plank
		var sh_w := lerpf(36.0, 28.0, _hover_t)
		draw_rect(Rect2(w * 0.5 - sh_w * 0.5, shelf_y - 3.0, sh_w, 4.0), Color(0.08, 0.04, 0.02, 0.48))

		# 3. Crisp 50x50 nearest pixel artifact sitting on the cedar shelf
		if icon_tex != null:
			var ico_sz := 50.0
			var pos := Vector2(roundf((w - ico_sz) * 0.5), roundf(shelf_y - ico_sz - 2.0 - lift))
			var tint := Color(0.65, 0.62, 0.58, 0.48) if not unlocked else Color.WHITE
			draw_texture_rect(icon_tex, Rect2(pos, Vector2(ico_sz, ico_sz)), false, tint)

		# 4. Hanging Handmade Washi Price Tag pinned to front face of the wooden shelf plank!
		var tag_r := Rect2(5.0, shelf_y + 7.0, w - 10.0, h - shelf_y - 11.0)
		# Soft cast shadow onto lower back wall
		draw_rect(Rect2(tag_r.position + Vector2(0.0, 2.5), tag_r.size), Color(0.06, 0.03, 0.01, 0.42))
		var tag_bg := Color("fcf6e8") if is_selected else (Color("ded3bd") if not unlocked else Color("efe4cd"))
		draw_rect(tag_r, tag_bg)
		UI.draw_washi_grain(self, tag_r, 0.20, Color(1.0, 0.98, 0.92))
		# Brass tack pin at top center
		draw_circle(Vector2(tag_r.get_center().x, tag_r.position.y + 4.0), 2.1, Color("b89149"))
		if is_selected:
			draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 2.5), ItemIcons.rarity_color(rarity))
		else:
			draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 1.0), Color(1.0, 0.99, 0.94, 0.72))

		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		if fh != null:
			Typography.draw_centered_caption(self, Vector2(tag_r.get_center().x, tag_r.position.y + 20.0), tag_r.size.x - 8.0, fh, item_name, 11, UI.MUTED if not unlocked else UI.INK)
		if fc != null:
			var price_pos := Vector2(tag_r.get_center().x, tag_r.position.y + 34.0)
			if not unlocked:
				var requirement := GameText.shop_bag_ui("shop_craft_chrome.draw.p_txt_2") % camp_req
				var requirement_width := Typography.text_width(fc, requirement, 11)
				Typography.draw_text(self, fc, price_pos - Vector2(requirement_width * 0.5, 0), requirement, 11, UI.MUTED)
			else:
				ShopCraftChrome.draw_gold_amount(self, price_pos, fc, GameText.shop_bag_ui("shop_craft_chrome.draw.p_txt_3") % price, 11, UI.SEAL)
				var o_txt := GameText.shop_bag_ui("shop_craft_chrome.draw.o_txt") % owned
				var osz := Typography.text_size(fc, o_txt, 9)
				Typography.draw_text(self, fc, Vector2(tag_r.get_center().x - osz.x * 0.5, tag_r.position.y + 46.0), o_txt, 9, UI.MUTED)


## ── 4. 常备百货架：带实木横隔板与木托榫的层板容器 ─────────────────────────────────
class CedarShelfBay extends Control:
	var title_text := ""
	var items_box: HBoxContainer

	func _init(p_title := "") -> void:
		title_text = p_title
		custom_minimum_size = Vector2(0, 168)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

		items_box = HBoxContainer.new()
		items_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		items_box.offset_left = 14
		items_box.offset_right = -14
		items_box.offset_top = 26
		items_box.offset_bottom = -4
		items_box.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.set_spacing(items_box, 6)
		add_child(items_box)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0:
			return
		# Recessed cedar cabinet back-wall with warm top shadow & wood plank joints
		draw_rect(Rect2(0.0, 0.0, w, h), Color("2b1d14"))
		draw_texture_rect(WALNUT_TEX, Rect2(0.0, 0.0, w, h), true, Color(0.85, 0.72, 0.56, 0.22))
		for vx in range(64, int(w), 64):
			draw_line(Vector2(float(vx), 0.0), Vector2(float(vx), h), Color(0.10, 0.06, 0.03, 0.42), 1.0)
		# Soft top-cavity AO shadow
		draw_rect(Rect2(0.0, 0.0, w, 14.0), Color(0.06, 0.03, 0.02, 0.42))

		# Carved wooden section plaque pinned at top-left of bay
		var pl_w := 124.0
		var pl_r := Rect2(14.0, 4.0, pl_w, 20.0)
		draw_rect(Rect2(pl_r.position + Vector2(0.0, 2.0), pl_r.size), Color(0.05, 0.02, 0.01, 0.45))
		draw_rect(pl_r, Color("4a3221"))
		draw_rect(Rect2(pl_r.position.x, pl_r.position.y, pl_r.size.x, 1.0), Color("a9855a", 0.65))
		draw_circle(Vector2(pl_r.position.x + 7.0, pl_r.get_center().y), 1.8, Color("d4b068"))
		draw_circle(Vector2(pl_r.end.x - 7.0, pl_r.get_center().y), 1.8, Color("d4b068"))
		var fh: Font = Typography.HEADING
		if fh != null:
			var tsz := Typography.text_size(fh, title_text, 11)
			Typography.draw_text(self, fh, Vector2(pl_r.get_center().x - tsz.x * 0.5, pl_r.position.y + 14.0), title_text, 11, Color("f2e3c6"))

		# Thick 3D-beveled Horizontal Cedar Shelf Plank (items sit right at y = 26 + 74 = 100!)
		var plank_y := 98.0
		# Deep cast shadow under plank
		draw_rect(Rect2(6.0, plank_y + 11.0, w - 12.0, 11.0), Color(0.05, 0.02, 0.01, 0.46))
		# Top sunlit surface of wooden shelf
		draw_rect(Rect2(6.0, plank_y - 4.0, w - 12.0, 5.0), Color("8c6340"))
		draw_rect(Rect2(6.0, plank_y - 4.0, w - 12.0, 1.5), Color("cfa978", 0.72))
		# Front wood face of wooden shelf
		draw_rect(Rect2(4.0, plank_y + 1.0, w - 8.0, 10.0), Color("5e4028"))
		draw_rect(Rect2(4.0, plank_y + 10.0, w - 8.0, 1.5), Color("2b1b10"))
		# Left & right carved cedar corbel brackets
		for bx in [10.0, w - 22.0]:
			draw_rect(Rect2(bx, plank_y + 11.0, 12.0, 12.0), Color("4a311e"))
			draw_rect(Rect2(bx + 1.0, plank_y + 11.0, 2.0, 11.0), Color("8a6443", 0.45))


## ── 5. 回收寄售柜：实时黄铜天平（左托选中器物，右托小判金，随估价优雅倾角）───────────
class BrassBalanceScale extends Control:
	var item_tex: Texture2D
	var payout := 0
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _tilt := 0.0
	var _target_tilt := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(246, 118)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_appraisal(tex: Texture2D, gold_val: int) -> void:
		item_tex = tex
		payout = gold_val
		# Gently dip the right coin pan when high-value curio/bundle is weighed
		_target_tilt = clampf((float(gold_val) - 80.0) / 480.0, -0.09, 0.14) if gold_val > 0 else 0.0
		_sync_playback()
		queue_redraw()

	func _ready() -> void:
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		if not motion_enabled:
			_tilt = _target_tilt
		set_process(motion_enabled and MotionGuard.visible(self) and absf(_tilt - _target_tilt) > 0.001)

	func _process(delta: float) -> void:
		if motion_enabled and absf(_tilt - _target_tilt) > 0.001:
			_tilt = lerpf(_tilt, _target_tilt, minf(1.0, delta * 7.0))
			_sync_playback()
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0:
			return
		# Indigo ledger cloth backdrop with soft brass-lit lantern vignette
		draw_rect(Rect2(0.0, 0.0, w, h), Color("223247"))
		ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 52.0), 96.0, Color(0.95, 0.82, 0.52, 0.20))
		# Brass corner studs on cloth mat
		for pt in [Vector2(7, 7), Vector2(w - 7, 7), Vector2(7, h - 7), Vector2(w - 7, h - 7)]:
			draw_circle(pt, 2.0, Color("c8a156", 0.72))

		var cx := w * 0.5
		var base_y := h - 18.0
		# Scale base & ornate pillar
		draw_rect(Rect2(cx - 28.0, base_y + 4.0, 56.0, 6.0), Color(0.05, 0.08, 0.12, 0.55))
		draw_rect(Rect2(cx - 24.0, base_y, 48.0, 6.0), Color("8c682b"))
		draw_rect(Rect2(cx - 22.0, base_y, 44.0, 2.0), Color("e6c57a"))
		draw_rect(Rect2(cx - 14.0, base_y - 5.0, 28.0, 5.0), Color("a8813b"))
		draw_rect(Rect2(cx - 3.0, 22.0, 6.0, base_y - 26.0), Color("b89044"))
		draw_rect(Rect2(cx - 1.5, 22.0, 2.0, base_y - 26.0), Color("f2d791", 0.8))
		# Top brass finial
		draw_circle(Vector2(cx, 19.0), 5.0, Color("d4ae5e"))
		draw_circle(Vector2(cx - 1.2, 17.8), 1.8, Color("fff0c2"))

		# Tilted horizontal balance beam
		var pivot := Vector2(cx, 26.0)
		var arm := 64.0
		var dy := sin(_tilt) * arm
		var dx := cos(_tilt) * arm
		var left_tip := pivot + Vector2(-dx, -dy)
		var right_tip := pivot + Vector2(dx, dy)
		draw_line(left_tip, right_tip, Color("7d5c24"), 4.2, true)
		draw_line(left_tip + Vector2(0, -1), right_tip + Vector2(0, -1), Color("f0d285"), 1.6, true)
		draw_circle(pivot, 3.6, Color("f5dc98"))

		# Left Pan (Artifact)
		var l_pan_y := left_tip.y + 44.0
		draw_line(left_tip, Vector2(left_tip.x - 19.0, l_pan_y), Color("d4b064", 0.85), 1.2)
		draw_line(left_tip, Vector2(left_tip.x + 19.0, l_pan_y), Color("d4b064", 0.85), 1.2)
		draw_rect(Rect2(left_tip.x - 24.0, l_pan_y, 48.0, 5.0), Color("b89044"))
		draw_rect(Rect2(left_tip.x - 20.0, l_pan_y + 5.0, 40.0, 3.0), Color("7d5c24"))
		if item_tex != null:
			draw_texture_rect(item_tex, Rect2(roundf(left_tip.x - 18.0), roundf(l_pan_y - 34.0), 36.0, 36.0), false)

		# Right Pan (Stacked Gold Koban Coins proportional to payout)
		var r_pan_y := right_tip.y + 44.0
		draw_line(right_tip, Vector2(right_tip.x - 19.0, r_pan_y), Color("d4b064", 0.85), 1.2)
		draw_line(right_tip, Vector2(right_tip.x + 19.0, r_pan_y), Color("d4b064", 0.85), 1.2)
		draw_rect(Rect2(right_tip.x - 24.0, r_pan_y, 48.0, 5.0), Color("b89044"))
		draw_rect(Rect2(right_tip.x - 20.0, r_pan_y + 5.0, 40.0, 3.0), Color("7d5c24"))
		var coins := clampi(1 + int(payout / 75), 1, 5) if payout > 0 else 0
		for ci in coins:
			var col_off := -8.0 if (ci % 2 == 0) else 7.0
			var row_off := float(ci / 2) * 5.0
			var cy := r_pan_y - 4.0 - row_off
			draw_rect(Rect2(right_tip.x + col_off - 7.0, cy, 14.0, 4.0), Color("c48f2b"))
			draw_rect(Rect2(right_tip.x + col_off - 6.0, cy - 1.0, 12.0, 2.0), Color("fae193"))

		# Engraved brass valuation caption below base
		var fc: Font = Typography.CAPTION
		if fc != null:
			if payout > 0:
				var value := GameText.shop_bag_ui("shop_craft_chrome.draw.vtxt") % ResourceText.compact_amount(payout)
				ShopCraftChrome.draw_gold_amount(self, Vector2(cx, h - 3.0), fc, value, 11, Color("f4dca0"), &"dark")
			else:
				var value := GameText.shop_bag_ui("shop_craft_chrome.draw.vtxt_2")
				var width := Typography.text_width(fc, value, 11)
				Typography.draw_text(self, fc, Vector2(cx - width * 0.5, h - 3.0), value, 11, Color("f4dca0"))


## ── 6. 手摇招财福铃「招来新货」按钮 ───────────────────────────────────────────────
class LuckyBellButton extends Button:
	var cost_text := ""
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _shake := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(142, 38)
		ShopCraftChrome.style_empty_button(self)
		mouse_entered.connect(func():
			if not disabled and motion_enabled:
				_shake = 1.0
				_sync_playback())

	func ring() -> void:
		if motion_enabled:
			_shake = 1.6
			_sync_playback()

	func _ready() -> void:
		var amount := ResourceText.description_label(cost_text, Color("e6c57c") if not disabled else Color("857664"))
		amount.set_icon_surface(&"dark")
		add_child(amount)
		amount.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		amount.offset_left = 34.0
		amount.offset_right = -2.0
		amount.offset_top = 21.0
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		if not motion_enabled:
			_shake = 0.0
		set_process(motion_enabled and MotionGuard.visible(self) and _shake > 0.01)

	func _process(delta: float) -> void:
		if _shake > 0.01:
			_shake = maxf(0.0, _shake - delta * 2.8)
			_sync_playback()
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bg := Color("4f3827") if not disabled else Color("33251b")
		if is_hovered() and not disabled:
			bg = Color("624631")
		draw_rect(Rect2(0.0, 2.0, w, h - 2.0), Color(0.05, 0.02, 0.01, 0.36))
		draw_rect(Rect2(0.0, 0.0, w, h - 2.0), bg)
		draw_rect(Rect2(2.0, 0.0, w - 4.0, 1.5), Color("d6b272", 0.55 if not disabled else 0.18))
		# Brass Suzu Bell on left (sways cleanly when hovered/rung)
		var sw := sin(_shake * 22.0) * _shake * 2.4 if motion_enabled else 0.0
		var bx := 20.0 + sw
		var by := h * 0.5 - 1.0
		# Red braided tassel cord
		draw_line(Vector2(20.0, 6.0), Vector2(bx, by - 5.0), Color("c94538"), 1.8)
		# Brass bell sphere
		var bell_c := Color("d6a84c") if not disabled else Color("7d6a4c")
		draw_circle(Vector2(bx, by), 7.0, bell_c)
		draw_circle(Vector2(bx - 2.0, by - 2.0), 2.2, Color("fae8b4", 0.85 if not disabled else 0.35))
		draw_line(Vector2(bx - 5.0, by + 1.5), Vector2(bx + 5.0, by + 1.5), Color("523714"), 1.6)
		draw_circle(Vector2(bx, by + 2.0), 1.6, Color("3b240c"))

		var fh: Font = Typography.HEADING
		var ink := Color("f5e7cc") if not disabled else Color("9e8e79")
		if fh != null:
			Typography.draw_text(self, fh, Vector2(34.0, 17.0), GameText.shop_bag_ui("shop_craft_chrome.draw"), 12, ink)


static func draw_gold_amount(canvas: CanvasItem, at: Vector2, font: Font, amount: String, font_size: int, ink: Color, surface := &"light") -> void:
	var icon := UIIcons.text_texture("gold", font_size, surface)
	var left := floorf(at.x - Typography.icon_text_width(font, amount, font_size, icon) * 0.5)
	Typography.draw_icon_text(canvas, font, Vector2(left, at.y), amount, font_size, ink, icon)


## ── 7. 购/售/刷新即时朱砂落印动效 ─────────────────────────────────────────────────
class HankoStampFx extends Control:
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _glyph := GameText.shop_bag_ui("shop_page.fill_daily_stall_2")
	var _t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func trigger(glyph: String) -> void:
		if not motion_enabled:
			return
		_glyph = glyph
		_t = 1.0
		visible = true
		queue_redraw()

	func _ready() -> void:
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		if not motion_enabled:
			_t = 0.0
			hide()
		set_process(motion_enabled and MotionGuard.visible(self) and _t > 0.0)

	func _process(delta: float) -> void:
		if _t > 0.0:
			_t = maxf(0.0, _t - delta * 1.45)
			if _t <= 0.0:
				visible = false
			queue_redraw()

	func _draw() -> void:
		if _t <= 0.01:
			return
		var alpha := clampf(_t * 1.4, 0.0, 1.0)
		var sc := 1.0 + maxf(0.0, (_t - 0.72) * 1.8)
		var sz := 52.0 * sc
		var c := size * 0.5
		var r := Rect2(c.x - sz * 0.5, c.y - sz * 0.5, sz, sz)
		draw_rect(r, Color(0.75, 0.19, 0.14, 0.18 * alpha))
		draw_rect(r, Color(0.75, 0.19, 0.14, 0.88 * alpha), false, 3.0)
		var fh: Font = Typography.HEADING
		if fh != null:
			var fsz := int(roundf(24.0 * sc))
			var gsz := Typography.text_size(fh, _glyph, fsz)
			Typography.draw_text(self, fh, Vector2(c.x - gsz.x * 0.5, c.y + float(fsz) * 0.36), _glyph, fsz, Color(0.78, 0.18, 0.14, 0.94 * alpha))


## ── 8. 行囊：凹刻桐木多宝格（内凹木影 + 锦缎袱纱座垫 + 木刻计数牌）─────────────
class PaulowniaCubbyCell extends MotionGuard.HoverButton:
	var item_name := ""
	var price_badge := ""
	var icon_tex: Texture2D
	var qty := 0
	var rarity := "common"
	var owner_str := ""
	var is_locked := false
	var is_unseen := false
	var is_selected := false
	var is_lifted := false
	var is_set_partner := false

	func _init() -> void:
		custom_minimum_size = Vector2(84, 102)
		ShopCraftChrome.style_empty_button(self)

	func _hover_target() -> float:
		return 1.0 if (is_hovered() or is_selected) else 0.0

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lift := _hover_t * 2.5 if motion_enabled else (1.5 if is_selected else 0.0)
		var rar_col := ItemIcons.rarity_color(rarity)

		# 1. Recessed Paulownia wooden cubby hole with warm-lit amber velvet & gold corner inlays when selected
		if is_selected:
			draw_rect(Rect2(0.0, 0.0, w, h), Color("402c1c"))
			draw_texture_rect(WALNUT_TEX, Rect2(0.0, 0.0, w, h), true, Color(0.92, 0.72, 0.48, 0.22))
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 38.0), w * 0.62, Color(1.0, 0.84, 0.44, 0.28))
			draw_rect(Rect2(0.0, 0.0, w, 2.5), Color("ecc570", 0.90))
			draw_rect(Rect2(0.0, 2.5, w, 1.5), Color(rar_col.r, rar_col.g, rar_col.b, 0.80))
			draw_rect(Rect2(0.0, h - 1.5, w, 1.5), Color("d6ad60", 0.50))
			# Delicate gold-inlaid corner ticks (金丝嵌角，融于箱木而非惨白方块)
			var gc := Color("f2cf7c", 0.85)
			for tk in [
				Rect2(3.0, 5.0, 7.0, 1.4), Rect2(3.0, 5.0, 1.4, 7.0),
				Rect2(w - 10.0, 5.0, 7.0, 1.4), Rect2(w - 4.4, 5.0, 1.4, 7.0),
				Rect2(3.0, h - 4.4, 7.0, 1.4), Rect2(3.0, h - 10.0, 1.4, 7.0),
				Rect2(w - 10.0, h - 4.4, 7.0, 1.4), Rect2(w - 4.4, h - 10.0, 1.4, 7.0),
			]:
				draw_rect(tk, gc)
		else:
			var cavity := Color("2a1d14").lerp(Color("38271b"), _hover_t * 0.65)
			draw_rect(Rect2(0.0, 0.0, w, h), cavity)
			# Inner recessed wood mortise shadows (top & left dark, bottom & right soft catchlight)
			draw_rect(Rect2(0.0, 0.0, w, 4.0), Color(0.07, 0.04, 0.02, 0.56))
			draw_rect(Rect2(0.0, 0.0, 3.0, h), Color(0.07, 0.04, 0.02, 0.44))
			draw_rect(Rect2(0.0, h - 1.5, w, 1.5), Color("8c6848", 0.34))
			draw_rect(Rect2(w - 1.5, 0.0, 1.5, h), Color("8c6848", 0.26))

		# 2. Woven Silk Fukusa Cushion (锦缎袱纱托垫) tinted subtly by item rarity
		var cushion_r := Rect2(14.0, 48.0, w - 28.0, 18.0)
		var fuk := ShopCraftChrome.fukusa_tint(rarity)
		var c_alpha := 0.90 if is_selected else 0.72
		draw_rect(Rect2(cushion_r.position + Vector2(0.0, 2.5), cushion_r.size), Color(0.04, 0.02, 0.01, 0.38))
		draw_rect(cushion_r, Color(fuk.r, fuk.g, fuk.b, c_alpha))
		draw_rect(Rect2(cushion_r.position.x + 2.0, cushion_r.position.y + 1.0, cushion_r.size.x - 4.0, 1.5), Color(1.0, 0.96, 0.85, 0.45 if is_selected else 0.25))
		# Subtle gold brocade dust dots for epic & legendary items
		if rarity in ["epic", "legendary"]:
			for gx in [cushion_r.position.x + 8.0, cushion_r.end.x - 10.0]:
				draw_rect(Rect2(gx, cushion_r.position.y + 6.0, 2.0, 2.0), Color("ffe694" if rarity == "legendary" else "f2d07e", 0.92))

		# 3. Grounded shadow + crisp 48x48 nearest pixel artifact icon (elevated gently when selected!)
		var sel_lift := 3.0 if is_selected else 0.0
		var sh_w := lerpf(34.0, 24.0, maxf(_hover_t, 0.7 if is_selected else 0.0))
		draw_rect(Rect2(w * 0.5 - sh_w * 0.5, 59.0, sh_w, 4.0), Color(0.04, 0.02, 0.01, 0.52 if is_selected else 0.42))
		if icon_tex != null:
			var ico_sz := 48.0
			var pos := Vector2(roundf((w - ico_sz) * 0.5), roundf(14.0 - lift - sel_lift))
			var alpha := 0.24 if is_lifted else (0.45 if qty <= 0 else 1.0)
			var tint := Color(1, 1, 1, alpha)
			draw_texture_rect(icon_tex, Rect2(pos, Vector2(ico_sz, ico_sz)), false, tint)

		# 4. Top-right Carved Wood Tally ("×N") or Circular "佩"/"陈" Seal + optional top-left price/lock/unseen badges
		var fc: Font = Typography.CAPTION
		var left_x := 5.0
		if not price_badge.is_empty() and fc != null:
			var psz := Typography.text_size(fc, price_badge, 10)
			var pr := Rect2(left_x, 5.0, psz.x + 25.0, 16.0)
			draw_rect(pr, Color(0.18, 0.11, 0.06, 0.92) if is_selected else Color(0.14, 0.09, 0.06, 0.86))
			ShopCraftChrome.draw_gold_amount(self, Vector2(pr.get_center().x, pr.position.y + 12.0), fc, price_badge, 10, Color("fae098") if is_selected else Color("f0c878"), &"dark")
			left_x = pr.end.x + 4.0
		if is_locked:
			# Crisp procedural antique-brass padlock pin (zero wireframe clutter)
			var lx := left_x + 2.0
			var ly := 6.0
			var lc := Color("f5cf78") if is_selected else Color("e0b868")
			draw_arc(Vector2(lx + 4.0, ly + 3.5), 2.6, PI, TAU, 8, lc, 1.4, false)
			draw_rect(Rect2(lx + 1.0, ly + 3.5, 6.0, 5.5), lc)
			draw_rect(Rect2(lx + 3.2, ly + 5.2, 1.6, 2.2), Color("2a1d14"))
			left_x += 12.0
		if is_unseen:
			# Crisp newly-acquired vermilion-gold dot
			var dc := Vector2(left_x + 4.0, 10.0)
			draw_circle(dc, 3.4, Color("d64532"))
			draw_circle(dc - Vector2(0.8, 0.8), 1.2, Color("fae0b0"))
			left_x += 10.0
		if is_set_partner and not is_selected:
			# Subtle antique-gold diamond inlay indicating curio set partner (zero text/wireframe)
			var pc := Vector2(left_x + 4.0, 10.0)
			draw_circle(pc, 5.2, Color("e8c468", 0.20))
			draw_colored_polygon(PackedVector2Array([
				pc + Vector2(0.0, -3.4), pc + Vector2(3.4, 0.0),
				pc + Vector2(0.0, 3.4), pc + Vector2(-3.4, 0.0),
			]), Color("e8c36a", 0.92))
			draw_circle(pc, 1.1, Color("fff3cc", 0.90))
		if not owner_str.is_empty():
			var sc := Vector2(w - 15.0, 15.0)
			var seal_glyph := GameText.shop_bag_ui("bag_page.build_item_controls_28") if owner_str == GameText.interface("bag_shop.snapshot_bag.owner") else GameText.shop_bag_ui("bag_page.build_keepsake_controls_3")
			var seal_bg := Color("a87728", 0.94) if owner_str == GameText.interface("bag_shop.snapshot_bag.owner") else Color(0.74, 0.21, 0.16, 0.92)
			draw_circle(sc, 9.0, seal_bg)
			if fc != null:
				var esz := Typography.text_size(fc, seal_glyph, 10)
				Typography.draw_text(self, fc, Vector2(sc.x - esz.x * 0.5, sc.y + 3.5), seal_glyph, 10, Color("faf0dc"))
		elif qty > 0 and fc != null:
			var q_txt := ResourceText.compact_amount(qty)
			var qsz := Typography.text_size(fc, q_txt, 10)
			var pill_w := maxf(22.0, qsz.x + 10.0)
			var pill_r := Rect2(w - pill_w - 5.0, 5.0, pill_w, 16.0)
			draw_rect(pill_r, Color("5a3d22", 0.92) if is_selected else Color(0.14, 0.09, 0.06, 0.85))
			Typography.draw_text(self, fc, Vector2(pill_r.get_center().x - qsz.x * 0.5, pill_r.position.y + 12.0), q_txt, 10, Color("fff0c4") if is_selected else Color("edd7ab"))

		# 5. Centered Item Short Name along lower wood rail
		if fc != null:
			Typography.draw_centered_caption(self, Vector2(w * 0.5, h - 10.0), w - 12.0, fc, item_name, 11, Color("fff2d4") if is_selected else Color("ede0c7"))


## ── 9. 行囊：黑漆绒垫器物展台（消除右侧鉴赏区空白的核心视觉主角）──────────────
class ArtifactShowcaseStage extends Control:
	var icon_tex: Texture2D
	var rarity := "common"
	var rarity_label := GameText.shop_bag_ui("bag_page.rebuild_detail")
	var stock_label := ""
	var effect_headline := ""
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _t := 0.0
	var _redraw_clock := MotionGuard.RedrawClock.new()

	func _init() -> void:
		custom_minimum_size = Vector2(0, 172)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_artifact(tex: Texture2D, p_rarity: String, p_rar_lbl: String, p_stock: String, p_headline := "") -> void:
		icon_tex = tex
		rarity = p_rarity
		rarity_label = p_rar_lbl
		stock_label = p_stock
		effect_headline = p_headline
		queue_redraw()

	func _ready() -> void:
		MotionGuard.bind(self, _sync_playback)

	func _sync_playback() -> void:
		set_process(motion_enabled and MotionGuard.visible(self))

	func _process(delta: float) -> void:
		if motion_enabled:
			_t += delta
			if _redraw_clock.step(delta):
				queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 80.0:
			return
		var bob := sin(_t * 2.1) * 1.8 if motion_enabled else 0.0
		var fuk := ShopCraftChrome.fukusa_tint(rarity)
		var rar_col := ItemIcons.rarity_color(rarity)

		# 1. Deep black-lacquer display alcove with warm recessed ceiling shadow
		draw_rect(Rect2(0.0, 0.0, w, h), Color("241912"))
		draw_texture_rect(WALNUT_TEX, Rect2(0.0, 0.0, w, h), true, Color(0.75, 0.60, 0.45, 0.24))
		# Soft radial overhead lantern light cone (zero hard circle edge!)
		ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 64.0), 96.0, Color(1.0, 0.89, 0.62, 0.28))
		ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 60.0), 50.0, Color(1.0, 0.94, 0.78, 0.24))
		# Antique brass corner inlays
		for pt in [Vector2(8, 8), Vector2(w - 8, 8), Vector2(8, h - 8), Vector2(w - 8, h - 8)]:
			draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Color("c49c54", 0.65))

		# 2. Raised lacquer display plinth + silk fukusa cushion
		var cx := w * 0.5
		var py := 108.0
		draw_rect(Rect2(cx - 58.0, py + 12.0, 116.0, 7.0), Color(0.04, 0.02, 0.01, 0.58))
		draw_rect(Rect2(cx - 52.0, py, 104.0, 14.0), Color("362418"))
		draw_rect(Rect2(cx - 56.0, py - 3.0, 112.0, 5.0), Color("4f3624"))
		draw_rect(Rect2(cx - 54.0, py - 3.0, 108.0, 1.5), Color("d9b368", 0.78))
		# Woven silk fukusa mat draped on plinth
		draw_rect(Rect2(cx - 42.0, py - 1.5, 84.0, 6.0), fuk)
		draw_rect(Rect2(cx - 40.0, py - 1.5, 80.0, 1.5), fuk.lightened(0.28))

		# 3. Grounded soft shadow + large 68x68 nearest pixel artifact
		draw_rect(Rect2(cx - 24.0, py - 5.0, 48.0, 5.0), Color(0.05, 0.02, 0.01, 0.50))
		if icon_tex != null:
			var sz := 68.0
			draw_texture_rect(icon_tex, Rect2(roundf(cx - sz * 0.5), roundf(34.0 + bob), sz, sz), false)

		# 4. Top-left Vertical Carved Grade Seal (e.g. "名品" / "珍品")
		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		var sr := Rect2(14.0, 14.0, 26.0, 46.0)
		draw_rect(sr, Color(rar_col.r, rar_col.g, rar_col.b, 0.22))
		draw_rect(sr, Color(rar_col.r, rar_col.g, rar_col.b, 0.85), false, 1.4)
		if fh != null and rarity_label.length() >= 2:
			Typography.draw_text(self, fh, Vector2(sr.position.x + 6.5, sr.position.y + 18.0), rarity_label.substr(0, 1), 12, Color("f7ecd6"))
			Typography.draw_text(self, fh, Vector2(sr.position.x + 6.5, sr.position.y + 37.0), rarity_label.substr(1, 1), 12, Color("f7ecd6"))

		# 5. Top-right Wooden Stock Tally Plaque
		if fc != null and not stock_label.is_empty():
			var ssz := Typography.text_size(fc, stock_label, 11)
			var pr := Rect2(w - ssz.x - 24.0, 14.0, ssz.x + 12.0, 22.0)
			draw_rect(pr, Color(0.10, 0.07, 0.04, 0.72))
			draw_rect(Rect2(pr.position.x, pr.position.y, pr.size.x, 1.0), Color("c49c54", 0.45))
			Typography.draw_text(self, fc, Vector2(pr.position.x + 6.0, pr.position.y + 15.0), stock_label, 11, Color("f0d79e"))

		# 6. Bottom Gold-Accent Effect Headline Banner
		if fh != null and not effect_headline.is_empty():
			var htxt := effect_headline
			var hsz := Typography.text_size(fh, htxt, 13)
			draw_rect(Rect2(12.0, h - 30.0, w - 24.0, 22.0), Color(0.10, 0.06, 0.04, 0.65))
			Typography.draw_text(self, fh, Vector2(cx - hsz.x * 0.5, h - 14.0), htxt, 13, Color("f4d899"))


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_glow_tex = null
