extends RefCounted
## 商铺实景特写案台精绘渲染层：
## 组合 16 张 2× 整数近邻像素实景贴图（assets/shop/closeup/*.png）与实时弹簧微物理部位：
## - 暖帘微风摆动、挂 5 铜钱招财福铃本体旋摆 + 二阶滞后流苏
## - 满墙三层厚杉木多宝格（14 品一屏）+ 牛皮防尘封纸火漆印
## - 蓝染刺子绣包袱布波纹 + 阻尼摇摆黄铜雕花天平 + 刺绣冗余小钱袋
## - 行商彩旗木货车车厢 + 3 座独立木格展龛
## - 前景杉木老柜台 + 摇曳案头蜡烛 + 活态铃子与拨珠算盘 + 黑漆莳绘托盘 + 掀盖吸金锻铁钱箱

const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Typography = preload("res://scripts/views/shared/widgets/typography.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const ResourceText = preload("res://scripts/views/shared/widgets/resource_text.gd")
const CampNpcSprites = preload("res://scripts/views/camp/neighbors/camp_npc_sprites.gd")
const HoverPlacement = preload("res://scripts/views/shared/widgets/hover_placement.gd")

const TEX_COUNTER: Texture2D = preload("res://assets/shop/closeup/closeup_counter.png")
const TEX_DAILY_STALL: Texture2D = preload("res://assets/shop/closeup/closeup_daily_stall.png")
const TEX_STAPLES_CABINET: Texture2D = preload("res://assets/shop/closeup/closeup_staples_cabinet.png")
const TEX_SELL_DESK: Texture2D = preload("res://assets/shop/closeup/closeup_sell_desk.png")
const TEX_CARAVAN_CART: Texture2D = preload("res://assets/shop/closeup/closeup_caravan_cart.png")

const TEX_LACQUER_TRAY: Texture2D = preload("res://assets/shop/closeup/prop_lacquer_tray.png")
const TEX_ZENIBAKO: Texture2D = preload("res://assets/shop/closeup/prop_zenibako.png")
const TEX_ZENIBAKO_LID: Texture2D = preload("res://assets/shop/closeup/prop_zenibako_lid.png")
const TEX_SUZU_BELL: Texture2D = preload("res://assets/shop/closeup/prop_suzu_bell.png")
const TEX_SCALE_PILLAR: Texture2D = preload("res://assets/shop/closeup/prop_scale_pillar.png")
const TEX_CURIO_POUCH: Texture2D = preload("res://assets/shop/closeup/prop_curio_pouch.png")
const TEX_ABACUS: Texture2D = preload("res://assets/shop/closeup/prop_abacus.png")

const TEX_EDGE_DAILY: Texture2D = preload("res://assets/shop/closeup/prop_edge_daily.png")
const TEX_EDGE_STAPLES: Texture2D = preload("res://assets/shop/closeup/prop_edge_staples.png")
const TEX_EDGE_SELL: Texture2D = preload("res://assets/shop/closeup/prop_edge_sell.png")
const TEX_EDGE_CARAVAN: Texture2D = preload("res://assets/shop/closeup/prop_edge_caravan.png")


static func draw_stage(h: Control) -> void:
	if h._canvas == null or h.station.is_empty():
		return
	var c: Control = h._canvas
	var vw: float = h.size.x if h.size.x > 100.0 else 1120.0
	var vh: float = h.size.y if h.size.y > 100.0 else 700.0

	# 1. Edge-peeking real handcrafted adjacent fixtures (hidden diegetic navigation)
	_draw_edge_peeks(h, c)

	# 2. Quiet carved cedar gold purse tally beneath top-left Courtyard pass
	_draw_gold_purse(h, c)

	# 3. Main handcrafted 2x pixel-art physical fixture for the active close-up station
	match String(h.station):
		"daily":
			_draw_daily_stall(h, c)
		"staples":
			_draw_staples_cabinet(h, c)
		"sell":
			_draw_sell_desk(h, c)
		"caravan":
			_draw_caravan_cart(h, c)

	# 4. Foreground cedar merchant counter: candle + living Suzuko + Abacus + Maki-e Tray + Animated Zenibako
	_draw_foreground_counter(h, c, vw, vh)

	# 5. Velocity-tilted dragged physical item hovering in midair with elevation drop-shadow
	if h._dragging and not h._drag_slot.is_empty():
		_draw_dragged_item(h, c)

	# 6. Celebration VFX: parabolic coins, golden sparkles, cloth wrap shimmer, ink-bleed Hanko stamp
	_draw_celebration_fx(h, c)


static func _draw_gold_purse(h: Control, c: Control) -> void:
	var gold := int(h._shop.get("gold", h._snapshot.get("gold", 0)))
	var pos := Vector2(24.0, 62.0) if h._embedded_in_camp else Vector2(24.0, 64.0)
	var txt := ResourceText.compact_amount(gold)
	var fnt := Typography.HEADING
	var gtex := UIIcons.texture_at("gold", 16, &"dark")
	var content_w := Typography.icon_text_width(fnt, txt, 14, gtex) if fnt != null else 56.0
	var w := ceilf(content_w) + 22.0
	var ph := 28.0
	var r := Rect2(pos, Vector2(w, ph))
	c.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0.03, 0.02, 0.01, 0.44))
	c.draw_rect(r, Color("2a1b12eb"))
	c.draw_rect(Rect2(r.position.x + 2.0, r.position.y, r.size.x - 4.0, 2.0), Color("e2bf79", 0.45 + float(h._purse_flash) * 0.48))
	c.draw_rect(Rect2(r.position.x + 2.0, r.end.y - 1.5, r.size.x - 4.0, 1.5), Color("160e08", 0.85))
	c.draw_circle(Vector2(r.end.x - 5.0, r.get_center().y), 1.5, Color("d4ad60", 0.72))
	if float(h._purse_flash) > 0.02:
		ShopCraftChrome.draw_soft_glow(c, r.get_center(), 34.0, Color(1.0, 0.86, 0.44, 0.36 * float(h._purse_flash)))
	if fnt != null:
		Typography.draw_icon_text(c, fnt, Vector2(pos.x + 10.0, pos.y + 19.5), txt, 14, Color("fae098"), gtex)


static func _edge_label(st: String) -> String:
	match st:
		"daily":
			return GameText.shop_bag_ui("shop_closeup.edge_daily")
		"staples":
			return GameText.shop_bag_ui("shop_closeup.edge_staples")
		"sell":
			return GameText.shop_bag_ui("shop_closeup.edge_sell")
		"caravan":
			return GameText.shop_bag_ui("shop_closeup.edge_caravan")
	return ""


static func _edge_texture(st: String) -> Texture2D:
	match st:
		"daily":
			return TEX_EDGE_DAILY
		"staples":
			return TEX_EDGE_STAPLES
		"sell":
			return TEX_EDGE_SELL
		"caravan":
			return TEX_EDGE_CARAVAN
	return TEX_EDGE_STAPLES


static func _draw_edge_peeks(h: Control, c: Control) -> void:
	for side: String in ["left", "right"]:
		var is_l: bool = (side == "left")
		var st: String = String(h._peek_left_station) if is_l else String(h._peek_right_station)
		if st.is_empty():
			continue
		var r: Rect2 = h._peek_left_rect if is_l else h._peek_right_rect
		var hov: bool = (String(h._hover_zone) == ("peek_" + side))
		var slide := (10.0 if hov else 0.0) * (1.0 if is_l else -1.0)
		var pr := Rect2(r.position.x + (-10.0 if is_l else 10.0) + slide, r.position.y, 68.0, 290.0)
		c.draw_rect(Rect2(pr.position + Vector2(3.0 if is_l else -3.0, 5.0), pr.size), Color(0.03, 0.02, 0.01, 0.45))
		var etex := _edge_texture(st)
		var tint := Color(1.12, 1.09, 1.04) if hov else Color(0.92, 0.89, 0.85, 0.94)
		if etex != null:
			c.draw_texture_rect(etex, pr, false, tint)
		# Crisp golden directional chevron glint on inner edge
		var ch_x := (pr.end.x - 10.0) if is_l else (pr.position.x + 10.0)
		var ch_y := pr.get_center().y
		var ch_dir := -1.0 if is_l else 1.0
		var ch_col := Color("fce398", 0.92 if hov else 0.44)
		c.draw_line(Vector2(ch_x - ch_dir * 4.0, ch_y - 7.0), Vector2(ch_x + ch_dir * 3.0, ch_y), ch_col, 2.0, true)
		c.draw_line(Vector2(ch_x - ch_dir * 4.0, ch_y + 7.0), Vector2(ch_x + ch_dir * 3.0, ch_y), ch_col, 2.0, true)

		# Hand-drawn cedar hover slip clamped safely via HoverPlacement (within shop stage whitelist)
		if hov:
			var lbl := _edge_label(st)
			var fnt := Typography.CAPTION
			if fnt != null and not lbl.is_empty():
				var tw := Typography.text_width(fnt, lbl, 12)
				var ext := Vector2(ceilf(tw) + 20.0, 28.0)
				var vw: float = h.size.x if h.size.x > 100.0 else 1120.0
				var vh: float = h.size.y if h.size.y > 100.0 else 700.0
				var bounds := Rect2(12.0, 12.0, vw - 24.0, vh - 24.0)
				var sx := clampf((pr.end.x + 10.0) if is_l else (pr.position.x - ext.x - 10.0), bounds.position.x, bounds.end.x - ext.x)
				var sr := Rect2(Vector2(sx, clampf(pr.get_center().y - ext.y * 0.5, bounds.position.y, bounds.end.y - ext.y)), ext)
				if not bounds.encloses(sr):
					sr.position = HoverPlacement.place(pr, ext, bounds)
				c.draw_rect(Rect2(sr.position + Vector2(2, 3), sr.size), Color(0.04, 0.02, 0.01, 0.48))
				c.draw_rect(sr, Color("2e1f15f2"))
				c.draw_rect(Rect2(sr.position.x + 2.0, sr.position.y, sr.size.x - 4.0, 2.0), Color("e3c27d", 0.72))
				Typography.draw_text(c, fnt, Vector2(sr.position.x + 10.0, sr.position.y + 18.0), lbl, 12, Color("f8ebd0"))


## ── 1. Daily Crimson-Felt Stall + 5 Breathing Noren + Hanging 5-Coin Bell ───
static func _draw_daily_stall(h: Control, c: Control) -> void:
	var table_r := Rect2(108.0, 86.0, 796.0, 392.0)
	if TEX_DAILY_STALL != null:
		c.draw_texture_rect(TEX_DAILY_STALL, table_r, false)

	# Overhead bamboo pole + 5 breathing indigo Aizome Noren flaps
	var pole_y := 92.0
	c.draw_rect(Rect2(table_r.position.x - 8.0, pole_y + 2.0, table_r.size.x + 16.0, 7.0), Color(0.04, 0.02, 0.01, 0.42))
	c.draw_rect(Rect2(table_r.position.x - 10.0, pole_y, table_r.size.x + 20.0, 7.0), Color("70522b"))
	c.draw_rect(Rect2(table_r.position.x - 10.0, pole_y, table_r.size.x + 20.0, 2.0), Color("d9b870", 0.78))
	for jx in range(int(table_r.position.x) + 60, int(table_r.end.x) - 40, 148):
		c.draw_rect(Rect2(float(jx), pole_y - 1.0, 4.0, 9.0), Color("4f361a"))
		c.draw_rect(Rect2(float(jx) + 1.0, pole_y, 2.0, 2.0), Color("edd08a", 0.8))

	var glyphs := ShopCraftChrome.NorenValance.GLYPHS
	var flap_cnt := 5
	var gap := 8.0
	var flap_w := (table_r.size.x - 28.0 - gap * float(flap_cnt - 1)) / float(flap_cnt)
	var pfont: Font = Typography.PLAQUE if Typography.PLAQUE != null else Typography.HEADING
	for fi in flap_cnt:
		var sway := (sin(float(h._time) * 1.45 + float(fi) * 0.65) * 2.4) if h.motion_enabled else 0.0
		var fx := table_r.position.x + 14.0 + float(fi) * (flap_w + gap)
		var fy := pole_y + 7.0
		var fh := 54.0
		# Soft cast shadow behind noren flap
		var spoly := PackedVector2Array([
			Vector2(fx + 2, fy + 4), Vector2(fx + flap_w + 2, fy + 4),
			Vector2(fx + flap_w + sway + 3, fy + fh + 6), Vector2(fx + sway + 3, fy + fh + 6),
		])
		c.draw_colored_polygon(spoly, Color(0.05, 0.01, 0.01, 0.34))
		var poly := PackedVector2Array([
			Vector2(fx, fy), Vector2(fx + flap_w, fy),
			Vector2(fx + flap_w + sway, fy + fh), Vector2(fx + sway, fy + fh),
		])
		c.draw_colored_polygon(poly, Color("233854"))
		# Indigo hem & hanging cloth loops on bamboo rod
		for lx in [fx + 16.0, fx + flap_w * 0.5, fx + flap_w - 16.0]:
			c.draw_rect(Rect2(lx - 2.5, pole_y - 1.0, 5.0, 9.0), Color("e6d7b8", 0.85))
		c.draw_line(Vector2(fx + 2.0, fy + 2.0), Vector2(fx + flap_w - 2.0, fy + 2.0), Color("466891", 0.60), 1.5)
		c.draw_line(Vector2(fx + sway + 4.0, fy + fh - 4.0), Vector2(fx + flap_w + sway - 4.0, fy + fh - 4.0), Color("e5d4b0", 0.34), 1.2)
		var gcx := fx + flap_w * 0.5 + sway * 0.5
		var gcy := fy + fh * 0.52
		c.draw_arc(Vector2(gcx, gcy), 13.5, 0.0, TAU, 24, Color("f0e2c0", 0.58), 1.4, true)
		if pfont != null and fi < glyphs.size():
			var gl := String(glyphs[fi])
			var gw := Typography.text_width(pfont, gl, 15)
			Typography.draw_text(c, pfont, Vector2(gcx - gw * 0.5, gcy + 5.5), gl, 15, Color("f8eed4", 0.94))

	# Draw 4 physical lacquer pedestals + crisp items + hanging red-cord discount tags + tiny tied price tags
	for i in h._item_slots.size():
		var slot: Dictionary = h._item_slots[i]
		var ic: Vector2 = slot.item_center
		var sel := bool(slot.selected)
		var hov: bool = (int(h._hover_slot_idx) == i)
		var sold := bool(slot.sold)
		var is_dragged_src: bool = (h._dragging and String(h._drag_slot.get("key", "")) == String(slot.key) and String(h._drag_slot.get("kind", "")) == "daily")

		# Red-cord swinging discount kraft tag hung cleanly from under the indigo Noren hem
		if int(slot.discount_pct) > 0 and not sold:
			var tag_x := ic.x + 42.0
			var tag_y := ic.y - 58.0
			var t_sway := (sin(float(h._time) * 2.2 + float(i) * 1.1) * 1.8) if h.motion_enabled else 0.0
			c.draw_line(Vector2(tag_x, 150.0), Vector2(tag_x + t_sway, tag_y), Color("d96b52", 0.86), 1.4)
			var tr := Rect2(tag_x - 21.0 + t_sway, tag_y, 42.0, 20.0)
			c.draw_rect(Rect2(tr.position + Vector2(1.5, 2.5), tr.size), Color(0.05, 0.02, 0.01, 0.38))
			c.draw_rect(tr, Color("f4e6c8"))
			c.draw_rect(Rect2(tr.position.x, tr.position.y, tr.size.x, 2.5), Color("c44734"))
			c.draw_circle(Vector2(tr.get_center().x, tr.position.y + 3.0), 1.5, Color("a63020"))
			var cf := Typography.CAPTION
			if cf != null:
				var dt := "−%d%%" % int(slot.discount_pct)
				var dw := Typography.text_width(cf, dt, 10)
				Typography.draw_text(c, cf, Vector2(tr.get_center().x - dw * 0.5, tr.position.y + 15.0), dt, 10, Color("a63020"))

		# Handcrafted lacquered pedestal resting solidly on the carved wooden ledge (y=318)
		var ped_r := Rect2(ic.x - 58.0, ic.y + 24.0, 116.0, 18.0)
		c.draw_rect(Rect2(ped_r.position + Vector2(2, 4), ped_r.size), Color(0.05, 0.02, 0.01, 0.48))
		c.draw_rect(ped_r, Color("241610"))
		c.draw_rect(Rect2(ped_r.position.x + 3.0, ped_r.position.y, ped_r.size.x - 6.0, 4.0), ShopCraftChrome.fukusa_tint(String(slot.rarity)).lightened(0.22 if (sel or hov) else 0.0))
		c.draw_rect(Rect2(ped_r.position.x + 2.0, ped_r.end.y - 2.0, ped_r.size.x - 4.0, 2.0), Color("e0b968", 0.82 if sel else 0.36))
		# Tiny golden lacquer corner brackets on pedestal
		c.draw_rect(Rect2(ped_r.position.x + 2.0, ped_r.position.y + 4.0, 3.0, 10.0), Color("c49642", 0.45))
		c.draw_rect(Rect2(ped_r.end.x - 5.0, ped_r.position.y + 4.0, 3.0, 10.0), Color("c49642", 0.45))

		# Warm candlelight halo when hovered or selected
		if (sel or hov) and not sold:
			ShopCraftChrome.draw_soft_glow(c, ic - Vector2(0, 4), 56.0, Color(1.0, 0.86, 0.54, 0.38 if sel else 0.24))

		# Crisp pixel item sitting on pedestal (registered 56px artwork)
		var lift := (-5.0 if (hov or sel) else 0.0) + (sin(float(h._time) * 2.1 + float(i)) * 1.5 if (h.motion_enabled and sel and not sold) else 0.0)
		var itex: Texture2D = slot.icon_tex
		if itex != null:
			var alpha := 0.28 if is_dragged_src else (0.38 if sold else 1.0)
			c.draw_rect(Rect2(ic.x - 22.0, ic.y + 22.0, 44.0, 5.0), Color(0.05, 0.02, 0.01, 0.40 * alpha))
			c.draw_texture_rect(itex, Rect2(ic.x - 28.0, ic.y - 32.0 + lift, 56.0, 56.0), false, Color(1, 1, 1, alpha))

		if sold:
			var sr := Rect2(ic.x - 20.0, ic.y - 16.0, 40.0, 40.0)
			c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.20))
			c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.82), false, 2.0)
			var hf := Typography.HEADING
			if hf != null:
				var sg := GameText.shop_bag_ui("shop_closeup.sold_stamp")
				var sw := Typography.text_width(hf, sg, 18)
				Typography.draw_text(c, hf, Vector2(sr.get_center().x - sw * 0.5, sr.get_center().y + 6.5), sg, 18, Color("d44634"))
		else:
			_draw_tiny_price_tag(h, c, Vector2(ic.x, ped_r.end.y + 24.0), int(slot.price), sel or hov, int(slot.remaining), int(slot.stock))

	_draw_hanging_lucky_bell(h, c)
	_draw_merchant_order_tag(h, c)


static func _draw_merchant_order_tag(h: Control, c: Control) -> void:
	var order: Dictionary = h._shop.get("order", {})
	var owned := int(h._shop.get("order_owned", 0))
	if owned <= 0 and order.is_empty():
		return
	var r: Rect2 = h._order_tag_rect
	var current := String(order.get("category", ""))
	var active := not current.is_empty()
	var hov: bool = String(h._hover_zone) == "order_tag" or h.is_order_popover_open()
	var lift := -3.0 if hov else 0.0
	var tr := Rect2(r.position.x + 8.0, r.position.y + 8.0 + lift, r.size.x - 16.0, r.size.y - 14.0)
	if hov or active:
		ShopCraftChrome.draw_soft_glow(c, tr.get_center(), 46.0, Color(1.0, 0.84, 0.46, 0.34 if active else 0.22))
	# Drop shadow + carved cedar merchant tally block (木札货签)
	c.draw_rect(Rect2(tr.position + Vector2(2.0, 4.0), tr.size), Color(0.04, 0.02, 0.01, 0.44))
	c.draw_rect(tr, Color("5a3b24") if active else (Color("4b321f") if hov else Color("3c2618")))
	c.draw_rect(Rect2(tr.position.x, tr.position.y, tr.size.x, 3.0), Color("d95238") if active else Color("cfa65a", 0.78))
	c.draw_rect(Rect2(tr.position.x, tr.end.y - 2.0, tr.size.x, 2.0), Color("23150c"))
	# Crimson suspension cord & brass eyelet at top center
	var pin := Vector2(tr.get_center().x, tr.position.y + 6.0)
	c.draw_line(Vector2(pin.x, tr.position.y - 5.0), pin, Color("b43c2a"), 2.0, true)
	c.draw_circle(pin, 2.4, Color("e6c274"))
	# Crisp 24px pixel icon of merchant_order_tag
	var itex := UIIcons.item_at("merchant_order_tag", 24, &"dark")
	if itex != null:
		c.draw_texture_rect(itex, Rect2(tr.get_center().x - 12.0, tr.position.y + 12.0, 24.0, 24.0), false)
	# Crisp bottom caption
	var cf := Typography.CAPTION
	if cf != null:
		var lbl := GameText.interface("expedition_supplies.order_chip_supplies") if current == "supplies" else (GameText.interface("expedition_supplies.order_chip_gifts") if current == "gifts" else GameText.interface("expedition_supplies.order_chip_none"))
		var tw := Typography.text_width(cf, lbl, 11)
		Typography.draw_text(c, cf, Vector2(tr.get_center().x - tw * 0.5, tr.end.y - 6.0), lbl, 11, Color("fae09c") if active else Color("efe0c2"))
		if owned > 0:
			var qt := "×%d" % owned
			var qw := Typography.text_width(cf, qt, 11)
			Typography.draw_text(c, cf, Vector2(tr.end.x - qw - 4.0, tr.position.y + 15.0), qt, 11, Color("e6cb94"))


static func _draw_hanging_lucky_bell(h: Control, c: Control) -> void:
	var restock: Dictionary = h._shop.get("restock", {})
	var used := int(restock.get("used", 0))
	var max_n := maxi(1, int(restock.get("max", 5)))
	var rem := maxi(0, max_n - used)
	var cost := int(restock.get("cost", 0))
	var ok := bool(restock.get("ok", false))
	var hov: bool = (String(h._hover_zone) == "bell") or bool(h._press_on_bell)

	var anchor := Vector2((h._bell_rect as Rect2).get_center().x, 86.0)
	# Overhead carved cedar hook bracket
	c.draw_rect(Rect2(anchor.x - 36.0, 82.0, 72.0, 10.0), Color(0.04, 0.02, 0.01, 0.36))
	c.draw_rect(Rect2(anchor.x - 36.0, 80.0, 72.0, 10.0), Color("4f3622"))
	c.draw_rect(Rect2(anchor.x - 36.0, 80.0, 72.0, 2.0), Color("d4b06a", 0.72))
	c.draw_circle(Vector2(anchor.x, 89.0), 4.5, Color("c9a252"))
	c.draw_circle(Vector2(anchor.x - 1.0, 88.0), 1.8, Color("fff0b5"))

	var bell_ang := float(h._bell_angle)
	var cord_len := 134.0 + float(h._bell_pull_px)
	var bell_center := anchor + Vector2(sin(bell_ang) * cord_len, cos(bell_ang) * cord_len)
	var cord_end := bell_center - Vector2(sin(bell_ang) * 26.0, cos(bell_ang) * 26.0)

	# Braided crimson silk cord
	c.draw_line(anchor, cord_end, Color("8a291e"), 4.2, true)
	c.draw_line(anchor + Vector2(1.0, 0.0), cord_end + Vector2(1.0, 0.0), Color("df6d56", 0.72), 1.5, true)

	# 5 threaded antique square-hole copper coins along the cord representing remaining daily restocks
	for ci in range(max_n):
		var frac := 0.18 + float(ci) * 0.145
		var cp := anchor.lerp(cord_end, frac)
		var alive := ci < rem
		var coin_c := Color("dfa948") if alive else Color("4a3a2d", 0.52)
		var hi_c := Color("fff0b2") if alive else Color("665445", 0.32)
		c.draw_circle(cp + Vector2(1.5, 2.5), 7.0, Color(0.04, 0.02, 0.01, 0.40))
		c.draw_circle(cp, 7.0, Color("7d5518") if alive else Color("2c221a", 0.55))
		c.draw_circle(cp, 6.0, coin_c)
		c.draw_arc(cp, 4.8, -PI * 0.85, 0.2, 10, hi_c, 1.3, true)
		c.draw_rect(Rect2(cp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color("24170e"))

	# Warm candlelight bloom around sculpted brass suzu bell
	if hov or absf(float(h._bell_vel)) > 0.5:
		ShopCraftChrome.draw_soft_glow(c, bell_center, 52.0, Color(1.0, 0.86, 0.48, 0.42 if ok else 0.16))

	# Second-order lagging crimson silk tassel beneath the bell
	var tas_ang := float(h._tassel_angle)
	var tas_top := bell_center + Vector2(sin(bell_ang) * 28.0, cos(bell_ang) * 28.0)
	var tas_bot := tas_top + Vector2(sin(tas_ang) * 38.0, cos(tas_ang) * 38.0)
	c.draw_line(tas_top + Vector2(2, 2), tas_bot + Vector2(2, 2), Color(0.04, 0.02, 0.01, 0.35), 6.0, true)
	c.draw_line(tas_top, tas_bot, Color("a63426"), 6.0, true)
	c.draw_line(tas_top + Vector2(-1.2, 0), tas_bot + Vector2(-2.0, 0), Color("e6745c", 0.78), 1.8, true)
	c.draw_circle(tas_top, 4.5, Color("d4a448"))
	c.draw_circle(tas_top - Vector2(1, 1), 1.8, Color("fff0b2"))

	# Sculpted 2x pixel-art Brass Suzu Bell sprite rotated with pendulum angle
	if TEX_SUZU_BELL != null:
		var tint := (Color(1.08, 1.05, 0.98) if hov else Color.WHITE) if ok else Color(0.68, 0.62, 0.54, 0.88)
		c.draw_set_transform(bell_center, -bell_ang * 0.85, Vector2.ONE)
		c.draw_circle(Vector2(3.0, 6.0), 26.0, Color(0.04, 0.02, 0.01, 0.38))
		c.draw_texture_rect(TEX_SUZU_BELL, Rect2(-36.0, -40.0, 72.0, 76.0), false, tint)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Tiny hanging wooden price charm beneath tassel
	var charm_fnt := Typography.CAPTION
	if charm_fnt != null:
		var slip_txt := (GameText.shop_bag_ui("shop_closeup.bell_done")) if rem <= 0 else ("%d" % cost)
		var cw := 78.0 if rem <= 0 else (58.0 if not hov else 74.0)
		var sr := Rect2(tas_bot.x - cw * 0.5, tas_bot.y + 6.0, cw, 22.0)
		c.draw_rect(Rect2(sr.position + Vector2(1.5, 2.5), sr.size), Color(0.04, 0.02, 0.01, 0.42))
		c.draw_rect(sr, Color("f8efd8") if hov else Color("ecdfc4", 0.94))
		c.draw_rect(Rect2(sr.position.x, sr.position.y, sr.size.x, 2.0), Color("b84430"))
		if rem > 0:
			var gtex := UIIcons.texture_at("gold", 14, &"light")
			var iw := Typography.icon_text_width(charm_fnt, slip_txt, 11, gtex)
			Typography.draw_icon_text(c, charm_fnt, Vector2(sr.get_center().x - iw * 0.5, sr.position.y + 15.5), slip_txt, 11, UI.INK if ok else Color("a83b28"), gtex)
		else:
			var tw := Typography.text_width(charm_fnt, slip_txt, 10)
			Typography.draw_text(c, charm_fnt, Vector2(sr.get_center().x - tw * 0.5, sr.position.y + 15.0), slip_txt, 10, UI.MUTED)


## ── 2. Full-Wall 3-Tier Carved Cedar Cabinet (ALL 14 Items, ZERO Scrollbar!) ──
static func _draw_staples_cabinet(h: Control, c: Control) -> void:
	var cab := Rect2(96.0, 66.0, 928.0, 412.0)
	if TEX_STAPLES_CABINET != null:
		c.draw_texture_rect(TEX_STAPLES_CABINET, cab, false)

	# Carved wooden category labels seated on the 3 recessed left cabinet plaques
	var tier_labels: Array[String] = [
		GameText.shop_bag_ui("shop_closeup.shelf_supply"),
		GameText.shop_bag_ui("shop_closeup.shelf_relic"),
		GameText.shop_bag_ui("shop_closeup.shelf_gift"),
	]
	var cf := Typography.CAPTION
	var plaque_ys := [112.0, 232.0, 360.0]
	for ti in range(3):
		if cf != null:
			var ltxt := tier_labels[ti]
			var lw := Typography.text_width(cf, ltxt, 11)
			Typography.draw_text(c, cf, Vector2(152.0 - lw * 0.5, plaque_ys[ti] + 15.0), ltxt, 11, Color("e6d0a8"))

	# Draw all 14 items sitting directly on the 3 cedar shelves (ZERO white cards!)
	for i in h._item_slots.size():
		var slot: Dictionary = h._item_slots[i]
		var ic: Vector2 = slot.item_center
		var sel := bool(slot.selected)
		var hov: bool = (int(h._hover_slot_idx) == i)
		var locked := bool(slot.locked)
		var is_dragged_src: bool = (h._dragging and String(h._drag_slot.get("key", "")) == String(slot.key) and String(h._drag_slot.get("kind", "")) == "staples")

		if (sel or hov) and not locked:
			ShopCraftChrome.draw_soft_glow(c, ic, 46.0, Color(1.0, 0.87, 0.54, 0.38 if sel else 0.24))

		var lift := (-4.5 if (hov or sel) and not locked else 0.0)
		var itex: Texture2D = slot.icon_tex
		if itex != null:
			var alpha := 0.26 if is_dragged_src else (0.34 if locked else 1.0)
			c.draw_rect(Rect2(ic.x - 20.0, ic.y + 24.0, 40.0, 4.0), Color(0.03, 0.02, 0.01, 0.48 * alpha))
			c.draw_texture_rect(itex, Rect2(ic.x - 25.0, ic.y - 24.0 + lift, 50.0, 50.0), false, Color(1, 1, 1, alpha))

		if locked:
			# Translucent kraft dust-paper wrap + folded seam + embossed crimson wax seal "Lv N"
			var veil := Rect2(ic.x - 29.0, ic.y - 26.0, 58.0, 52.0)
			c.draw_rect(Rect2(veil.position + Vector2(1.5, 2.5), veil.size), Color(0.04, 0.02, 0.01, 0.34))
			c.draw_rect(veil, Color("d4c09c", 0.36))
			c.draw_rect(Rect2(veil.position.x, veil.position.y, veil.size.x, 12.0), Color("e6d4b2", 0.24))
			c.draw_line(Vector2(veil.position.x, veil.position.y + 12.0), Vector2(veil.end.x, veil.position.y + 12.0), Color("7d623e", 0.52), 1.2)
			var seal_c := Vector2(ic.x, ic.y + 6.0)
			c.draw_circle(seal_c + Vector2(1, 2), 13.5, Color(0.06, 0.02, 0.01, 0.42))
			c.draw_circle(seal_c, 13.5, Color("5c1c15", 0.94))
			c.draw_circle(seal_c - Vector2(0.5, 0.5), 11.5, Color("8a2d22", 0.94))
			c.draw_arc(seal_c, 9.5, -PI * 0.85, 0.1, 12, Color("d46b56", 0.50), 1.2, true)
			var camp_req := int(slot.camp_req)
			var lw := Typography.level_width(camp_req, 11)
			Typography.draw_level(c, Vector2(seal_c.x - lw * 0.5, seal_c.y + 4.0), camp_req, 11, Color("faebd0"))
		else:
			_draw_tiny_price_tag(h, c, Vector2(ic.x, ic.y + 52.0), int(slot.price), sel or hov, 0, 0)


## ── 3. Indigo Sashiko Furoshiki Cloth + Giant Sculpted Brass Balance Scale ──
static func _draw_sell_desk(h: Control, c: Control) -> void:
	var desk_r := Rect2(96.0, 82.0, 936.0, 396.0)
	if TEX_SELL_DESK != null:
		c.draw_texture_rect(TEX_SELL_DESK, desk_r, false)

	# Soft indigo cloth shimmer ripple on selection or page turn
	if float(h._cloth_ripple) > 0.02:
		var rp_f := 1.0 - float(h._cloth_ripple)
		var rr := 20.0 + rp_f * 52.0
		c.draw_arc(h._cloth_ripple_pos, rr, 0.0, TAU, 28, Color("d8e8fa", 0.36 * float(h._cloth_ripple)), 1.8, true)

	# Draw up to 9 sellable items resting directly on the indigo Sashiko furoshiki cloth
	var cf := Typography.CAPTION
	for i in h._item_slots.size():
		var slot: Dictionary = h._item_slots[i]
		var ic: Vector2 = slot.item_center
		var sel := bool(slot.selected)
		var hov: bool = (int(h._hover_slot_idx) == i)
		var is_dragged_src: bool = (h._dragging and String(h._drag_slot.get("key", "")) == String(slot.key) and String(h._drag_slot.get("kind", "")) == "sell")
		if sel or hov:
			ShopCraftChrome.draw_soft_glow(c, ic, 40.0, Color(0.98, 0.85, 0.52, 0.34 if sel else 0.20))
			c.draw_arc(ic, 28.0, 0.0, TAU, 28, Color("edd087", 0.68 if sel else 0.34), 1.6, true)
		var itex: Texture2D = slot.icon_tex
		if itex != null:
			var alpha := 0.28 if is_dragged_src else 1.0
			var lift := -4.5 if (hov or sel) else 0.0
			c.draw_rect(Rect2(ic.x - 18.0, ic.y + 22.0, 36.0, 4.0), Color(0.03, 0.04, 0.08, 0.48 * alpha))
			c.draw_texture_rect(itex, Rect2(ic.x - 25.0, ic.y - 25.0 + lift, 50.0, 50.0), false, Color(1, 1, 1, alpha))
		if cf != null:
			var qt := str(int(slot.qty))
			var qw := Typography.text_width(cf, qt, 10)
			var qr := Rect2(ic.x + 18.0, ic.y - 30.0, qw + 8.0, 15.0)
			c.draw_rect(qr, Color("101b29e2"))
			c.draw_rect(Rect2(qr.position.x, qr.position.y, qr.size.x, 1.0), Color("8cb0d4", 0.32))
			Typography.draw_text(c, cf, Vector2(qr.position.x + 4.0, qr.position.y + 11.5), qt, 10, Color("efe3cb"))
			var pt := "+%d" % int(slot.price)
			var gtex := UIIcons.texture_at("gold", 12, &"dark")
			var iw := Typography.icon_text_width(cf, pt, 10, gtex)
			Typography.draw_icon_text(c, cf, Vector2(ic.x - iw * 0.5, ic.y + 42.0), pt, 10, Color("fae091") if (sel or hov) else Color("cdd9e8", 0.88), gtex)

	# Folded cloth page-turn corner if more than 9 sellable items (ZERO scrollbar!)
	var cloth := Rect2(100.0, 86.0, 444.0, 382.0)
	var total_pages: int = h._sell_total_pages()
	if total_pages > 1:
		var cr: Rect2 = h._cloth_corner_rect
		var chov: bool = (String(h._hover_zone) == "cloth_corner")
		var lift := 6.0 if chov else 0.0
		var tri := PackedVector2Array([
			Vector2(cloth.end.x - 56.0 - lift, cloth.end.y),
			Vector2(cloth.end.x, cloth.end.y - 48.0 - lift),
			Vector2(cloth.end.x, cloth.end.y),
		])
		c.draw_colored_polygon(tri, Color("3c281c"))
		var fold := PackedVector2Array([
			Vector2(cloth.end.x - 56.0 - lift, cloth.end.y),
			Vector2(cloth.end.x, cloth.end.y - 48.0 - lift),
			Vector2(cloth.end.x - 42.0 - lift, cloth.end.y - 36.0 - lift),
		])
		c.draw_colored_polygon(fold, Color("496b94") if chov else Color("334f72"))
		if cf != null:
			var pg := GameText.shop_bag_ui("shop_closeup.page_turn") % [int(h.sell_page) + 1, total_pages]
			Typography.draw_text(c, cf, Vector2(cr.position.x + 12.0, cr.end.y - 10.0), pg, 10, Color("f8ebd0"))

	_draw_giant_brass_scale(h, c)

	var dup_cnt := int(h._shop.get("dup_curio_count", 0)) + int(h._shop.get("dup_trinket_count", 0))
	var dup_gold := int(h._shop.get("dup_curio_gold", 0)) + int(h._shop.get("dup_trinket_gold", 0))
	if dup_cnt > 0:
		_draw_curio_pouch(h, c, dup_gold)


static func _draw_giant_brass_scale(h: Control, c: Control) -> void:
	var panel_r := Rect2(568.0, 86.0, 456.0, 382.0)
	var cx := panel_r.get_center().x - 8.0
	var _base_y := panel_r.end.y - 26.0
	var pivot := Vector2(cx, panel_r.position.y + 82.0)
	var brass_dk := Color("6e4c17")
	var brass_md := Color("cc9c3f")
	var brass_hi := Color("fae294")
	var brass_sp := Color("fff6cf")

	# Sculpted 2x pixel-art turned antique brass pedestal & column
	if TEX_SCALE_PILLAR != null:
		c.draw_texture_rect(TEX_SCALE_PILLAR, Rect2(cx - 88.0, pivot.y - 42.0, 176.0, 308.0), false)

	# Tilting ornate brass balance beam with metallic specular line
	var sc_ang := float(h._scale_angle)
	var half_arm := 114.0
	var dx := cos(sc_ang) * half_arm
	var dy := sin(sc_ang) * half_arm
	var left_tip := pivot + Vector2(-dx, -dy)
	var right_tip := pivot + Vector2(dx, dy)
	c.draw_line(left_tip + Vector2(0, 3), right_tip + Vector2(0, 3), Color(0.03, 0.02, 0.01, 0.36), 6.0, true)
	c.draw_line(left_tip, right_tip, brass_dk, 6.5, true)
	c.draw_line(left_tip - Vector2(0, 0.5), right_tip - Vector2(0, 0.5), brass_md, 4.0, true)
	c.draw_line(left_tip - Vector2(0, 1.8), right_tip - Vector2(0, 1.8), brass_hi, 1.8, true)
	# End-hooks & central pointer needle
	for tip: Vector2 in [left_tip, right_tip]:
		c.draw_circle(tip, 4.5, brass_md)
		c.draw_circle(tip - Vector2(1, 1), 2.0, brass_sp)
	c.draw_circle(pivot, 8.0, brass_dk)
	c.draw_circle(pivot, 6.5, brass_hi)
	c.draw_circle(pivot - Vector2(1.5, 1.5), 2.5, brass_sp)

	# Hanging fine brass link chains & sculpted concave pans
	var chain_len := 106.0
	var lp := left_tip + Vector2(0.0, chain_len)
	var rp := right_tip + Vector2(0.0, chain_len)
	h._scale_left_pan_rect = Rect2(lp.x - 68.0, lp.y - 78.0, 136.0, 110.0)
	h._scale_right_pan_rect = Rect2(rp.x - 68.0, rp.y - 78.0, 136.0, 110.0)

	if h._dragging and String(h._drag_slot.get("kind", "")) == "sell" and (h._scale_left_pan_rect as Rect2).grow(36.0).has_point(h._drag_pos):
		ShopCraftChrome.draw_soft_glow(c, lp - Vector2(0, 18.0), 72.0, Color(1.0, 0.88, 0.52, 0.44))

	for tip_and_pan in [[left_tip, lp], [right_tip, rp]]:
		var tip: Vector2 = tip_and_pan[0]
		var pan: Vector2 = tip_and_pan[1]
		c.draw_line(tip, pan + Vector2(-47.0, 0.0), Color("dfc072", 0.84), 1.6, true)
		c.draw_line(tip, pan + Vector2(47.0, 0.0), Color("dfc072", 0.84), 1.6, true)
		c.draw_line(tip, pan + Vector2(0.0, -4.0), Color("b88d3a", 0.48), 1.2, true)
		# Sculpted brass bowl pan with shadow & golden specular lip
		var pan_sh := PackedVector2Array([
			pan + Vector2(-48.0, 4.0), pan + Vector2(48.0, 4.0),
			pan + Vector2(34.0, 18.0), pan + Vector2(-34.0, 18.0),
		])
		c.draw_colored_polygon(pan_sh, Color(0.03, 0.02, 0.01, 0.35))
		var pan_poly := PackedVector2Array([
			pan + Vector2(-52.0, 0.0), pan + Vector2(52.0, 0.0),
			pan + Vector2(38.0, 15.0), pan + Vector2(-38.0, 15.0),
		])
		c.draw_colored_polygon(pan_poly, brass_dk)
		var pan_in := PackedVector2Array([
			pan + Vector2(-48.0, 1.0), pan + Vector2(48.0, 1.0),
			pan + Vector2(35.0, 12.0), pan + Vector2(-35.0, 12.0),
		])
		c.draw_colored_polygon(pan_in, brass_md)
		c.draw_rect(Rect2(pan.x - 52.0, pan.y - 2.0, 104.0, 3.0), brass_hi)
		c.draw_rect(Rect2(pan.x - 36.0, pan.y - 2.0, 42.0, 1.5), brass_sp)

	var sel_row: Dictionary = h._current_sell_row()
	var cf := Typography.CAPTION
	if sel_row.is_empty():
		if cf != null:
			var eh := GameText.shop_bag_ui("shop_closeup.empty_scale")
			var ew := Typography.text_width(cf, eh, 11)
			Typography.draw_text(c, cf, Vector2(lp.x - ew * 0.5, lp.y - 22.0), eh, 11, Color("c4d0e0", 0.68))
		return

	var itex := UIIcons.texture_at(ItemIcons.id_for(String(sel_row.icon_id)), 50)
	if itex != null:
		c.draw_rect(Rect2(lp.x - 18.0, lp.y - 4.0, 36.0, 4.0), Color(0.06, 0.04, 0.02, 0.40))
		c.draw_texture_rect(itex, Rect2(lp.x - 25.0, lp.y - 50.0, 50.0, 50.0), false)
	if int(h.sell_qty) > 1 and cf != null:
		var qt := "×%d" % int(h.sell_qty)
		Typography.draw_text(c, cf, Vector2(lp.x + 22.0, lp.y - 10.0), qt, 11, Color("faeac8"))

	var payout := int(sel_row.unit_price) * int(h.sell_qty)
	var right_hov: bool = (String(h._hover_zone) == "scale_right")
	if right_hov:
		ShopCraftChrome.draw_soft_glow(c, rp - Vector2(0, 16.0), 58.0, Color(1.0, 0.87, 0.46, 0.40))
	# Gleaming stacked golden koban coins with gentle shimmer glint
	var stacks := clampi(int(ceil(log(float(maxi(2, payout))) * 1.4)), 2, 7)
	for si in range(stacks):
		var sx := rp.x - 24.0 + float(si % 4) * 14.0
		var sy := rp.y - 7.0 - float(int(si / 4)) * 9.0 - float(si % 2) * 3.0
		c.draw_rect(Rect2(sx - 8.0, sy, 16.0, 6.0), Color("8c5f17"))
		c.draw_rect(Rect2(sx - 7.0, sy, 14.0, 5.0), Color("c9922c"))
		c.draw_rect(Rect2(sx - 8.0, sy - 2.0, 16.0, 3.0), Color("fae18c"))
		if h.motion_enabled and (int(float(h._time) * 4.0) + si) % 7 == 0:
			c.draw_rect(Rect2(sx - 4.0, sy - 2.0, 6.0, 2.0), Color("fff9d6"))
	var fnt := Typography.HEADING
	if fnt != null:
		var ptxt := "+%d" % payout
		var gtex := UIIcons.texture_at("gold", 14, &"dark")
		var iw := Typography.icon_text_width(fnt, ptxt, 14, gtex)
		Typography.draw_icon_text(c, fnt, Vector2(rp.x - iw * 0.5, rp.y + 34.0), ptxt, 14, Color("fae091"), gtex)


static func _draw_curio_pouch(h: Control, c: Control, dup_gold: int) -> void:
	var r: Rect2 = h._curio_pouch_rect
	var hov: bool = (String(h._hover_zone) == "curio_pouch")
	var pc = r.get_center() - Vector2(0, 8.0)
	if hov or h._clear_curios_armed:
		ShopCraftChrome.draw_soft_glow(c, pc, 40.0, Color(1.0, 0.80, 0.44, 0.36))
	if TEX_CURIO_POUCH != null:
		var lift := -3.0 if hov else 0.0
		var tint := Color(1.14, 1.06, 0.96) if (hov or h._clear_curios_armed) else Color.WHITE
		c.draw_texture_rect(TEX_CURIO_POUCH, Rect2(pc.x - 30.0, pc.y - 32.0 + lift, 60.0, 62.0), false, tint)
	var cf := Typography.CAPTION
	if cf != null:
		var lbl := GameText.shop_bag_ui("shop_closeup.clear_curios_confirm") if h._clear_curios_armed else (GameText.shop_bag_ui("shop_closeup.clear_curios") % dup_gold)
		var lw := Typography.text_width(cf, lbl, 10)
		var tr := Rect2(r.get_center().x - lw * 0.5 - 7.0, r.end.y - 19.0, lw + 14.0, 18.0)
		c.draw_rect(tr, Color("8c271d") if h._clear_curios_armed else Color("291b12e8"))
		c.draw_rect(Rect2(tr.position.x, tr.position.y, tr.size.x, 1.5), Color("e6c278", 0.55))
		Typography.draw_text(c, cf, Vector2(tr.position.x + 7.0, tr.position.y + 13.0), lbl, 10, Color("fae5b4"))


## ── 4. Caravan Wooden Wagon Bed (Caravan Market Day Only) ───────────────────
static func _draw_caravan_cart(h: Control, c: Control) -> void:
	var cart := Rect2(118.0, 86.0, 884.0, 392.0)
	if TEX_CARAVAN_CART != null:
		c.draw_texture_rect(TEX_CARAVAN_CART, cart, false)

	# Small hanging crimson "行商" cloth pennant on top-left wooden post
	var pen := Rect2(cart.position.x + 24.0, cart.position.y - 10.0, 76.0, 28.0)
	c.draw_rect(Rect2(pen.position + Vector2(2, 3), pen.size), Color(0.04, 0.02, 0.01, 0.42))
	c.draw_rect(pen, Color("9e3d2b"))
	c.draw_rect(Rect2(pen.position.x, pen.position.y, pen.size.x, 2.5), Color("f0d284", 0.82))
	var pf: Font = Typography.PLAQUE if Typography.PLAQUE != null else Typography.HEADING
	if pf != null:
		var pl := UI.Glossary.shop_station_name("caravan")
		var pw := Typography.text_width(pf, pl, 14)
		Typography.draw_text(c, pf, Vector2(pen.get_center().x - pw * 0.5, pen.position.y + 19.0), pl, 14, Color("fff0cf"))

	var cf := Typography.CAPTION
	for i in h._item_slots.size():
		var slot: Dictionary = h._item_slots[i]
		var r: Rect2 = slot.rect
		var ic: Vector2 = slot.item_center
		var sel := bool(slot.selected)
		var hov: bool = (int(h._hover_slot_idx) == i)
		var sold := bool(slot.sold)
		var is_dragged_src: bool = (h._dragging and String(h._drag_slot.get("key", "")) == String(slot.key) and String(h._drag_slot.get("kind", "")) == "caravan")

		var niche := Rect2(r.position.x + 22.0, r.position.y + 20.0, r.size.x - 44.0, r.size.y - 34.0)
		if sel and not sold:
			c.draw_rect(niche, Color("8a3b2a", 0.44))
			c.draw_rect(Rect2(niche.position.x, niche.position.y, niche.size.x, 2.5), Color("f2d080", 0.82))
		if (sel or hov) and not sold:
			ShopCraftChrome.draw_soft_glow(c, ic, 62.0, Color(1.0, 0.87, 0.56, 0.36))

		var oid := String(slot.key)
		var tag_s := GameText.shop_bag_ui("shop_page.fill_caravan_stall.tag_l_text") if sold else (GameText.shop_bag_ui("shop_page.fill_caravan_stall.tag_l_text_2") if oid == "supply" else (GameText.shop_bag_ui("shop_page.fill_caravan_stall_3") if oid == "barter" else GameText.shop_bag_ui("shop_page.fill_caravan_stall_4")))
		if cf != null:
			Typography.draw_text(c, cf, Vector2(niche.position.x + 10.0, niche.position.y + 20.0), tag_s, 11, Color("fae8c0"))

		var itex: Texture2D = slot.icon_tex
		if itex != null:
			var alpha := 0.28 if is_dragged_src else (0.36 if sold else 1.0)
			var lift := -5.0 if ((hov or sel) and not sold) else 0.0
			c.draw_rect(Rect2(ic.x - 28.0, ic.y + 30.0, 56.0, 6.0), Color(0.04, 0.02, 0.01, 0.40 * alpha))
			c.draw_texture_rect(itex, Rect2(ic.x - 34.0, ic.y - 34.0 + lift, 68.0, 68.0), false, Color(1, 1, 1, alpha))
		if cf != null:
			var qtxt := CopyFormat.count(int(slot.amount))
			Typography.draw_text(c, cf, Vector2(ic.x + 38.0, ic.y + 28.0), qtxt, 13, Color("fff0d1"))
			var iname := String(slot.item_name)
			var nw := Typography.text_width(cf, iname, 12)
			Typography.draw_text(c, cf, Vector2(ic.x - nw * 0.5, niche.end.y - 46.0), iname, 12, Color("f8ebd0", 0.94 if not sold else 0.45))

		if not sold:
			var cost_d: Dictionary = slot.cost_bundle
			var c_keys := cost_d.keys()
			if not c_keys.is_empty():
				var ck := String(c_keys[0])
				var camt := int(cost_d[ck])
				_draw_tiny_resource_tag(h, c, Vector2(ic.x, niche.end.y - 20.0), ck, camt, sel or hov)
		else:
			var sr := Rect2(ic.x - 20.0, ic.y - 20.0, 40.0, 40.0)
			c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.20))
			c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.80), false, 2.0)
			var hf := Typography.HEADING
			if hf != null:
				var sg := GameText.shop_bag_ui("shop_closeup.sold_stamp")
				var sw := Typography.text_width(hf, sg, 18)
				Typography.draw_text(c, hf, Vector2(sr.get_center().x - sw * 0.5, sr.get_center().y + 6.5), sg, 18, Color("d44634"))


## ── Shared Tiny Tied Price Tags ──────────────────────────────────────────────
static func _draw_tiny_price_tag(h: Control, c: Control, center: Vector2, price: int, lit: bool, remaining: int, stock: int) -> void:
	_draw_tiny_resource_tag(h, c, center, "gold", price, lit, remaining, stock)


static func _draw_tiny_resource_tag(_h: Control, c: Control, center: Vector2, res_id: String, amount: int, lit: bool, remaining := 0, stock := 0) -> void:
	var cf := Typography.CAPTION
	if cf == null:
		return
	var ptxt := str(amount)
	var icon_sym := UI.resource_symbol(res_id)
	var itex := UIIcons.texture_at(icon_sym, 14, &"light")
	var content_w := Typography.icon_text_width(cf, ptxt, 11, itex)
	var pip_w := (float(stock) * 7.0 + 4.0) if stock > 0 else 0.0
	var tw := maxf(54.0, ceilf(content_w) + pip_w + 14.0)
	var th := 21.0
	var r := Rect2(floorf(center.x - tw * 0.5), floorf(center.y - th * 0.5), tw, th)
	c.draw_rect(Rect2(r.position + Vector2(1.5, 2.5), r.size), Color(0.05, 0.02, 0.01, 0.38))
	c.draw_rect(r, Color("fbf3df") if lit else Color("ece0c6"))
	c.draw_rect(Rect2(r.position.x, r.end.y - 1.5, r.size.x, 1.5), Color("cbb996"))
	c.draw_circle(Vector2(r.get_center().x, r.position.y + 2.5), 1.6, Color("c49b4a"))
	var start_x := r.get_center().x - (content_w + pip_w) * 0.5
	Typography.draw_icon_text(c, cf, Vector2(start_x, r.position.y + 15.0), ptxt, 11, UI.INK, itex)
	if stock > 0:
		var px := start_x + content_w + 7.0
		var py := r.get_center().y
		for si in range(stock):
			var filled := si < remaining
			c.draw_circle(Vector2(px + float(si) * 7.0, py), 2.3, Color("b83c2a") if filled else Color("b5a68c", 0.55))


## ── Foreground Cedar Counter: Candle + Suzuko + Abacus + Tray + Coin Box ────
static func _draw_foreground_counter(h: Control, c: Control, vw: float, vh: float) -> void:
	var counter_y := 484.0
	if TEX_COUNTER != null:
		c.draw_texture_rect(TEX_COUNTER, Rect2(0.0, counter_y, vw, vh - counter_y), false)
	# Live flickering warm halo on far-left beeswax tabletop candle (56, 536)
	var cflick := (1.0 + 0.14 * sin(float(h._time) * 7.4) + 0.08 * cos(float(h._time) * 13.1)) if h.motion_enabled else 1.0
	ShopCraftChrome.draw_soft_glow(c, Vector2(56.0, 534.0), 46.0 * cflick, Color(1.0, 0.78, 0.36, 0.24 * cflick))

	_draw_living_osuzu(h, c)
	if String(h.station) != "sell":
		_draw_lacquer_tray(h, c)
	_draw_coin_box(h, c)


static func _draw_living_osuzu(h: Control, c: Control) -> void:
	var pose := "idle_0"
	if String(h._osuzu_mood) in ["happy", "bell"] and float(h._osuzu_mood_timer) > 0.01:
		pose = "react"
	elif h.motion_enabled:
		var blink := fposmod(float(h._time) + 1.1, 4.1)
		if blink < 0.14:
			pose = "blink"
		elif fposmod(float(h._time), 1.9) >= 0.95:
			pose = "idle_1"
	var tex := CampNpcSprites.get_texture("innkeeper_osuzu", pose)
	var cx: float = (h._osuzu_rect as Rect2).get_center().x
	var base_top := 496.0
	ShopCraftChrome.draw_soft_glow(c, Vector2(cx, 560.0), 76.0, Color(1.0, 0.82, 0.48, 0.16))
	if tex != null:
		var sc := 4.0
		var sw := float(tex.get_width()) * sc
		var sh := float(tex.get_height()) * sc
		var hop := (-4.5 if (String(h._osuzu_mood) in ["happy", "bell"] and int(float(h._osuzu_mood_timer) * 12.0) % 2 == 0) else 0.0)
		var shake := (sin(float(h._osuzu_mood_timer) * 32.0) * 3.0) if (String(h._osuzu_mood) == "shake" and h.motion_enabled) else 0.0
		# Subtle gentle lean toward hovered/dragged item on the counter
		var lean := clampf(((h._cursor_pos as Vector2).x - cx) * 0.004, -2.5, 3.5) if (h.motion_enabled and float(h._cursor_active) > 0.1) else 0.0
		var pos := Vector2(roundf(cx - sw * 0.5 + shake + lean), roundf(base_top + hop))
		var tint := Color(1.08, 1.05, 1.0) if String(h._hover_zone) == "osuzu" else Color.WHITE
		c.draw_texture_rect(tex, Rect2(pos, Vector2(sw, sh)), false, tint)
		# Crisp cedar counter apron occlusion using a horizontal slice of TEX_COUNTER so grain blends seamlessly!
		if TEX_COUNTER != null:
			var occ := Rect2(cx - 72.0, 610.0, 144.0, 48.0)
			var src := Rect2(occ.position.x * 0.5, (occ.position.y - 484.0) * 0.5, occ.size.x * 0.5, occ.size.y * 0.5)
			c.draw_texture_rect_region(TEX_COUNTER, occ, src)

	# Carved rosewood Soroban frame + live flicking wooden beads
	var ab := Rect2(224.0, 554.0, 80.0, 52.0)
	if TEX_ABACUS != null:
		c.draw_texture_rect(TEX_ABACUS, ab, false)
	for col_i in range(5):
		var rx := ab.position.x + 14.0 + float(col_i) * 12.0
		var flick_off := (sin(float(h._abacus_flick) * PI + float(col_i) * 1.1) * 4.5) if (float(h._abacus_flick) > 0.01 and h.motion_enabled) else 0.0
		# Upper heaven bead
		c.draw_rect(Rect2(rx - 4.0, ab.position.y + 8.0 + clampf(flick_off, 0.0, 4.0), 8.0, 5.0), Color("cfa046"))
		c.draw_rect(Rect2(rx - 3.0, ab.position.y + 8.0 + clampf(flick_off, 0.0, 4.0), 6.0, 2.0), Color("fae194"))
		# Lower earth beads
		c.draw_rect(Rect2(rx - 4.0, ab.position.y + 27.0 - clampf(flick_off, 0.0, 5.0), 8.0, 5.0), Color("c49038"))
		c.draw_rect(Rect2(rx - 3.0, ab.position.y + 27.0 - clampf(flick_off, 0.0, 5.0), 6.0, 2.0), Color("f0cf73"))
		c.draw_rect(Rect2(rx - 4.0, ab.position.y + 34.0, 8.0, 5.0), Color("b5802d"))
		c.draw_rect(Rect2(rx - 3.0, ab.position.y + 34.0, 6.0, 2.0), Color("e3bc5e"))

	# Stepped-pixel washi speech bubble above Suzuko
	var cf := Typography.CAPTION
	if cf != null and not h._osuzu_bubble.is_empty():
		var life := float(h._osuzu_bubble.get("life", 0.0))
		var ml := maxf(0.1, float(h._osuzu_bubble.get("max_life", 3.4)))
		var fade := 1.0 if not h.motion_enabled else (minf(1.0, (life + 0.14) * 7.0) * clampf((ml - life) * 2.4, 0.0, 1.0))
		if fade > 0.02:
			var txt := String(h._osuzu_bubble.get("text", ""))
			var tw := Typography.text_width(cf, txt, 11)
			var bw := tw + 22.0
			var bh := 24.0
			var bx := clampf(floorf(cx - bw * 0.5 + 16.0), 16.0, 440.0)
			var by := 456.0
			var paper := Color(0.96, 0.93, 0.85, 0.97 * fade)
			c.draw_rect(Rect2(bx + 2, by + 3, bw - 2, bh), Color(0.06, 0.03, 0.01, 0.30 * fade))
			c.draw_rect(Rect2(bx + 2, by, bw - 4, bh), paper)
			c.draw_rect(Rect2(bx, by + 2, bw, bh - 4), paper)
			var sc := Color(0.74, 0.24, 0.18, 0.95 * fade) if bool(h._osuzu_bubble.get("heart", false)) else Color(0.76, 0.56, 0.26, 0.90 * fade)
			c.draw_rect(Rect2(bx + 6.0, by + 9.5, 4.5, 4.5), sc)
			Typography.draw_text(c, cf, Vector2(bx + 15.0, by + 16.0), txt, 11, Color(0.20, 0.16, 0.12, fade))


static func _draw_lacquer_tray(h: Control, c: Control) -> void:
	var tr: Rect2 = h._tray_rect
	var drag_over: bool = h._dragging and String(h._drag_slot.get("kind", "")) != "sell" and tr.grow(42.0).has_point(h._drag_pos)
	var hov: bool = (String(h._hover_zone) == "tray") or drag_over
	if TEX_LACQUER_TRAY != null:
		var tint := Color(1.12, 1.08, 1.02) if hov else Color.WHITE
		c.draw_texture_rect(TEX_LACQUER_TRAY, Rect2(tr.position - Vector2(3, 3), Vector2(164.0, 144.0)), false, tint)

	if drag_over:
		ShopCraftChrome.draw_soft_glow(c, tr.get_center(), 72.0, Color(1.0, 0.88, 0.52, 0.44))
		var cf := Typography.CAPTION
		if cf != null:
			var ht := GameText.shop_bag_ui("shop_closeup.drag_buy_hint")
			var hw := Typography.text_width(cf, ht, 11)
			Typography.draw_text(c, cf, Vector2(tr.get_center().x - hw * 0.5, tr.end.y - 12.0), ht, 11, Color("fae4a4"))
		return

	var sel_slot: Dictionary = {}
	for slot: Dictionary in h._item_slots:
		if bool(slot.selected):
			sel_slot = slot
			break
	if sel_slot.is_empty():
		var cf := Typography.CAPTION
		if cf != null:
			var et := GameText.shop_bag_ui("shop_closeup.empty_tray")
			var ew := Typography.text_width(cf, et, 11)
			Typography.draw_text(c, cf, Vector2(tr.get_center().x - ew * 0.5, tr.get_center().y + 4.0), et, 11, Color("d8c3a0", 0.58))
		return

	var itex: Texture2D = sel_slot.icon_tex
	if itex != null:
		var tc: Vector2 = tr.get_center()
		ShopCraftChrome.draw_soft_glow(c, tc, 50.0, Color(1.0, 0.86, 0.54, 0.28 if h._primary_enabled else 0.08))
		var alpha := 0.45 if (bool(sel_slot.locked) or bool(sel_slot.sold)) else 1.0
		var b := float(h._tray_bounce) if h.motion_enabled else 0.0
		var sx := 1.0 + b * 0.22
		var sy := 1.0 - b * 0.22
		c.draw_rect(Rect2(tc.x - 24.0 * sx, tc.y + 24.0, 48.0 * sx, 6.0), Color(0.05, 0.02, 0.01, 0.42 * alpha))
		c.draw_set_transform(tc + Vector2(0.0, -b * 10.0), 0.0, Vector2(sx, sy))
		c.draw_texture_rect(itex, Rect2(-32.0, -34.0, 64.0, 64.0), false, Color(1, 1, 1, alpha))
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_coin_box(h: Control, c: Control) -> void:
	var shake_x := (sin(float(h._coinbox_shake) * 36.0) * 5.0 * float(h._coinbox_shake)) if h.motion_enabled else 0.0
	var r := Rect2((h._coinbox_rect as Rect2).position + Vector2(shake_x, 0.0), (h._coinbox_rect as Rect2).size)
	var hov: bool = (String(h._hover_zone) == "coinbox")
	var lid_t := float(h._coinbox_lid_open) if h.motion_enabled else 0.0
	if lid_t > 0.02 or hov:
		ShopCraftChrome.draw_soft_glow(c, r.position + Vector2(r.size.x * 0.5, 16.0), 48.0, Color(1.0, 0.86, 0.46, 0.34 * maxf(lid_t, 0.45 if hov else 0.0)))
	var tint := Color(1.10, 1.06, 1.00) if hov else Color.WHITE
	if TEX_ZENIBAKO != null:
		c.draw_texture_rect(TEX_ZENIBAKO, Rect2(r.position - Vector2(3, 2), Vector2(116.0, 120.0)), false, tint)
	if TEX_ZENIBAKO_LID != null:
		# Lid sits sealed tight when closed, and physically lifts & tilts open to swallow gold coins!
		var lid_lift := -lid_t * 17.0
		var lid_tilt := -lid_t * 0.15
		var pivot := r.position + Vector2(6.0, 17.0 + lid_lift)
		c.draw_set_transform(pivot, lid_tilt, Vector2.ONE)
		c.draw_texture_rect(TEX_ZENIBAKO_LID, Rect2(-9.0, -16.0, 116.0, 30.0), false, tint)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_dragged_item(h: Control, c: Control) -> void:
	var itex: Texture2D = h._drag_slot.get("icon_tex", null)
	if itex == null:
		return
	var pos: Vector2 = h._drag_pos
	var lift_f := float(h._drag_lift) if h.motion_enabled else 1.0
	var tilt := float(h._drag_tilt) if h.motion_enabled else 0.0
	var sz := 66.0 + 10.0 * lift_f
	# Elevated ground shadow separating smoothly with pickup height
	var sh_off := Vector2(12.0 * lift_f, 30.0 + 8.0 * lift_f)
	c.draw_rect(Rect2(pos.x - 24.0 + sh_off.x, pos.y + sh_off.y, 48.0, 10.0), Color(0.03, 0.01, 0.01, 0.34))
	ShopCraftChrome.draw_soft_glow(c, pos, 50.0, Color(1.0, 0.88, 0.56, 0.32))
	c.draw_set_transform(pos - Vector2(0.0, 6.0 * lift_f), tilt, Vector2.ONE)
	c.draw_texture_rect(itex, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_celebration_fx(h: Control, c: Control) -> void:
	# 1. Parabolic golden koban coins tumbling between purse and coin box / scale
	for coin: Dictionary in h._coins_fx:
		var t := float(coin["t"])
		if t < 0.0:
			continue
		var frac := clampf(t / maxf(0.01, float(coin["dur"])), 0.0, 1.0)
		var from_p: Vector2 = coin["from"]
		var to_p: Vector2 = coin["to"]
		var arc := float(coin["arc"])
		var pos := from_p.lerp(to_p, frac) - Vector2(0.0, sin(frac * PI) * arc)
		var spin_w := 3.5 + 3.5 * absf(cos(frac * PI * 3.0))
		c.draw_circle(pos + Vector2(1.5, 2.5), 6.0, Color(0.05, 0.02, 0.01, 0.36))
		c.draw_rect(Rect2(pos.x - spin_w, pos.y - 6.0, spin_w * 2.0, 12.0), Color("c9922c"))
		c.draw_rect(Rect2(pos.x - spin_w * 0.7, pos.y - 5.0, spin_w * 1.4, 9.0), Color("fae18c"))
		c.draw_rect(Rect2(pos.x - 1.5, pos.y - 4.0, 2.5, 2.5), Color("fff9d6"))

	# 2. Golden dust sparkles bursting on drops & coin landings
	for sp: Dictionary in h._sparkles_fx:
		var frac := clampf(float(sp["t"]) / maxf(0.01, float(sp["dur"])), 0.0, 1.0)
		var a := (1.0 - frac) * 0.92
		var p: Vector2 = sp["pos"]
		var sz := float(sp["sz"]) * (1.15 - frac * 0.55)
		var col: Color = sp["col"]
		col.a = a
		c.draw_rect(Rect2(p.x - sz, p.y - sz * 0.4, sz * 2.0, sz * 0.8), col)
		c.draw_rect(Rect2(p.x - sz * 0.4, p.y - sz, sz * 0.8, sz * 2.0), col)

	# 3. Furoshiki cloth wrap golden sparkle rings
	for wf: Dictionary in h._wrap_fx:
		var frac := clampf(float(wf["t"]) / maxf(0.01, float(wf["dur"])), 0.0, 1.0)
		var pos: Vector2 = wf["pos"]
		var r := 22.0 + frac * 54.0
		var a := (1.0 - frac) * 0.74
		c.draw_arc(pos, r, 0.0, TAU, 28, Color(0.98, 0.86, 0.54, a), 2.2, true)
		c.draw_arc(pos, r * 0.72, 0.0, TAU, 20, Color(1.0, 0.94, 0.76, a * 0.6), 1.2, true)

	# 4. Crisp vermilion Hanko seal stamp with subtle outer ink-bleed halo
	if not h._stamp_fx.is_empty():
		var frac := clampf(float(h._stamp_fx["t"]) / maxf(0.01, float(h._stamp_fx["dur"])), 0.0, 1.0)
		var a := (1.0 - smoothstep(0.55, 1.0, frac)) * 0.92
		var sc := 1.28 - 0.28 * minf(1.0, frac * 5.2)
		var pos: Vector2 = h._stamp_fx["pos"]
		var sz := 46.0 * sc
		var sr := Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz))
		var bleed := sr.grow(3.0 + frac * 4.0)
		c.draw_rect(bleed, Color(0.76, 0.22, 0.16, 0.14 * a * (1.0 - frac * 0.5)), false, 1.5)
		c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.18 * a))
		c.draw_rect(sr, Color(0.74, 0.22, 0.16, 0.90 * a), false, 2.4)
		var hf := Typography.HEADING
		if hf != null:
			var g := String(h._stamp_fx["glyph"])
			var gw := Typography.text_width(hf, g, 20)
			Typography.draw_text(c, hf, Vector2(pos.x - gw * 0.5, pos.y + 7.5), g, 20, Color(0.86, 0.25, 0.18, a))
