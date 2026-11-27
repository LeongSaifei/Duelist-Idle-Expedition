class_name ForgeCraftChrome
extends RefCounted
## 兵装锻坊专属精巧和风匠造组件库（504px 中幅克制器物台 · 零生硬外描边 · 零啰嗦文案）。
## 全部按钮内置 ui_custom_audio 元数据防双响，柔光灯晕复用 ShopCraftChrome.draw_soft_glow()。
## - InscriptionRackTile：黑漆铁钉刀铭托格（38×38 像素铭印 + 铜钉阶标 + 佩戴朱印）
## - NewForgeAnvilTile：「＋ 新铸」铁砧锻印格（消除顶栏双页签）
## - SmeltFlowBridge：双坩埚炭火流道（投入源料 ⇄ 炉火熔槽 ⇄ 炼出目标 + 实时存量变化）
## - DoctrineScrollRoller：木轴与蓝染轴头饰条（上下包裹展开的兵装图卷）
## - DoctrineScrollRow：带像素工坊徽记、5 枚铜钉与行内「现效 → 下阶」直显的研造卷行
## - OilShelfBay / OilShelfBottleTile：厚杉木药油层板 + 铜釜暖光 + 釉陶油瓶座
## - WarBannerOilTile：双队出征军旗一键涂抹牌（含胜场圆珠 + 零存瓶现熬涂抹）

const UI = preload("res://scripts/views/ui_theme.gd")
const Typography = preload("res://scripts/views/typography.gd")
const ResourceText = preload("res://scripts/views/resource_text.gd")
const ForgeButtons = preload("res://scripts/views/forge_craft_buttons.gd")

const WALNUT_TEX: Texture2D = preload("res://assets/ui/samurai/textures/walnut_grain.png")
const WASHI_TEX: Texture2D = preload("res://assets/ui/samurai/textures/washi_paper.png")


static func inscription_icon_id(recipe_id: String) -> String:
	var key := "ins_" + recipe_id
	if ItemIcons.SLOTS.has(key):
		return key
	return "ins_ironwall"


static func _setup_craft_button(btn: Button) -> void:
	ShopCraftChrome.style_empty_button(btn)
	btn.set_meta("ui_custom_audio", true)
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## ── 1. 刀铭刃架：黑漆铁钉像素铭印托格 ─────────────────────────────────────────────
class InscriptionRackTile extends Button:
	var title_text := ""
	var sub_text := ""
	var icon_tex: Texture2D
	var accent := Color("a83928")
	var tier := 1
	var equipped := false
	var is_selected := false
	var motion_enabled := true
	var _hover_t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(106, 86)
		ForgeCraftChrome._setup_craft_button(self)

	func _process(delta: float) -> void:
		var target := 1.0 if (is_hovered() or is_selected) else 0.0
		if motion_enabled:
			var nxt := lerpf(_hover_t, target, minf(1.0, delta * 14.0))
			if absf(nxt - _hover_t) > 0.002:
				_hover_t = nxt
				queue_redraw()
		elif absf(_hover_t - target) > 0.001:
			_hover_t = target
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var lift := _hover_t * 2.2 if motion_enabled else (1.5 if is_selected else 0.0)

		# Dark-lacquer rack niche vs lifted warm washi specimen slip when selected
		if is_selected:
			draw_rect(Rect2(0.0, 2.0, w, h - 2.0), Color(0.05, 0.03, 0.02, 0.42))
			draw_rect(Rect2(0.0, 0.0, w, h - 2.0), Color("f7efdd"))
			draw_texture_rect(WASHI_TEX, Rect2(0.0, 0.0, w, h - 2.0), true, Color(1.0, 0.98, 0.92, 0.22))
			draw_rect(Rect2(0.0, 0.0, w, 3.0), accent)
		else:
			var bg := Color("2b1e15").lerp(Color("3a291d"), _hover_t * 0.7)
			draw_rect(Rect2(0.0, 0.0, w, h), bg)
			draw_rect(Rect2(0.0, 0.0, w, 3.5), Color(0.07, 0.04, 0.02, 0.55))
			draw_rect(Rect2(0.0, h - 1.5, w, 1.5), Color("8c6848", 0.34))

		# Subtle warm ember halo on hover/select
		if is_selected or _hover_t > 0.06:
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 34.0), 34.0, Color(accent.r, accent.g, accent.b, 0.24 if is_selected else 0.14 * _hover_t))

		# Wooden blade-rest plinth + soft contact shadow
		var rest_y := 52.0
		draw_rect(Rect2(16.0, rest_y, w - 32.0, 5.0), Color("4d3624") if not is_selected else Color("d6c3a1"))
		draw_rect(Rect2(18.0, rest_y, w - 36.0, 1.5), Color(accent.r, accent.g, accent.b, 0.65))
		var sh_w := lerpf(30.0, 24.0, _hover_t)
		draw_rect(Rect2(w * 0.5 - sh_w * 0.5, rest_y - 2.0, sh_w, 3.0), Color(0.06, 0.03, 0.02, 0.38))

		# Crisp 38x38 nearest pixel medallion icon
		if icon_tex != null:
			var sz := 38.0
			draw_texture_rect(icon_tex, Rect2(roundf((w - sz) * 0.5), roundf(12.0 - lift), sz, sz), false)

		# Top-left tier rivets (1..3 tiny brass studs, only when tier > 0)
		if tier > 0:
			for ti in range(3):
				var rx := 7.0 + float(ti) * 6.5
				var ry := 7.0
				var lit := ti < tier
				var c := Color("d4a44a") if lit else Color(0.55, 0.45, 0.35, 0.28)
				draw_rect(Rect2(rx, ry, 4.0, 4.0), c)

		# Top-right circular vermilion "装" seal when currently equipped on a hero
		var fc: Font = Typography.CAPTION
		if equipped:
			var sc := Vector2(w - 13.0, 13.0)
			draw_circle(sc, 8.0, Color("b23828"))
			if fc != null:
				var esz := fc.get_string_size("装", HORIZONTAL_ALIGNMENT_CENTER, -1, 9)
				draw_string(fc, Vector2(sc.x - esz.x * 0.5, sc.y + 3.2), "装", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fbf0da"))

		# Centered title along lower wood bar
		if fc != null:
			var nsz := fc.get_string_size(title_text, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
			draw_string(fc, Vector2(w * 0.5 - nsz.x * 0.5, h - 10.0), title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.INK if is_selected else Color("efe2c9"))


## ── 2. 刀铭刃架末格：「＋ 新铸」铁砧锻印格 ─────────────────────────────────────────
class NewForgeAnvilTile extends Button:
	var motion_enabled := true
	var _hover_t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(106, 86)
		ForgeCraftChrome._setup_craft_button(self)

	func _process(delta: float) -> void:
		var target := 1.0 if (is_hovered() and not disabled) else 0.0
		if motion_enabled:
			var nxt := lerpf(_hover_t, target, minf(1.0, delta * 14.0))
			if absf(nxt - _hover_t) > 0.002:
				_hover_t = nxt
				queue_redraw()
		elif absf(_hover_t - target) > 0.001:
			_hover_t = target
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bg := Color("231912").lerp(Color("3a2619"), _hover_t * 0.85)
		draw_rect(Rect2(0.0, 0.0, w, h), bg)
		# Subtle ember forge glow behind plus anvil mark
		if not disabled:
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 34.0), 34.0, Color(0.95, 0.52, 0.24, 0.14 + _hover_t * 0.22))
		# Brass corner notches (recessed forge stamp frame, no harsh full outline)
		var cc := Color("d4a44a", 0.45 + _hover_t * 0.40) if not disabled else Color("6e5c4a", 0.30)
		for pt in [Vector2(6, 6), Vector2(w - 10, 6), Vector2(6, h - 10), Vector2(w - 10, h - 10)]:
			draw_rect(Rect2(pt, Vector2(4, 1.5)), cc)
			draw_rect(Rect2(pt, Vector2(1.5, 4)), cc)
		# Crisp brass "+" mark
		var cx := w * 0.5
		var cy := 34.0
		draw_rect(Rect2(cx - 10.0, cy - 1.5, 20.0, 3.0), cc.lightened(0.18))
		draw_rect(Rect2(cx - 1.5, cy - 10.0, 3.0, 20.0), cc.lightened(0.18))
		var fc: Font = Typography.CAPTION
		if fc != null:
			var t := "打造" if not disabled else "已满"
			var tsz := fc.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
			draw_string(fc, Vector2(cx - tsz.x * 0.5, h - 12.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("f0d49a") if not disabled else Color("8a7865"))


## ── 3. 红砖熔炉：双坩埚炭火流道（投入源料 → 熔火槽/对调 → 炼出目标）────────────────
class SmeltFlowBridge extends Control:
	var from_name := ""
	var from_tex: Texture2D
	var from_amt := 0
	var from_stock := 0
	var to_name := ""
	var to_tex: Texture2D
	var to_amt := 0
	var to_stock := 0
	var motion_enabled := true
	var swap_btn: Button
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(0, 72)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

		swap_btn = Button.new()
		swap_btn.text = ""
		swap_btn.tooltip_text = "交换消耗与产出"
		ForgeCraftChrome._setup_craft_button(swap_btn)
		swap_btn.custom_minimum_size = Vector2(32, 32)
		swap_btn.set_anchors_preset(Control.PRESET_CENTER)
		swap_btn.offset_left = -16
		swap_btn.offset_right = 16
		swap_btn.offset_top = -16
		swap_btn.offset_bottom = 16
		swap_btn.draw.connect(func():
			var c := swap_btn.size * 0.5
			var hov := swap_btn.is_hovered()
			var bg := Color("4f3522") if hov else Color("332116")
			var gold_c := Color("fff2c6") if hov else Color("f2d288")
			swap_btn.draw_circle(c + Vector2(0, 1.5), 14.5, Color(0.05, 0.02, 0.01, 0.52))
			swap_btn.draw_circle(c, 14.0, bg)
			swap_btn.draw_arc(c, 13.5, 0.0, TAU, 24, Color("d4a44a", 0.90 if hov else 0.62), 1.4, true)
			# Crisp custom-drawn pixel-craft double swap arrows (→ top, ← bottom)
			swap_btn.draw_line(c + Vector2(-6.5, -3.5), c + Vector2(6.0, -3.5), gold_c, 1.8)
			swap_btn.draw_line(c + Vector2(3.0, -6.5), c + Vector2(6.5, -3.5), gold_c, 1.8)
			swap_btn.draw_line(c + Vector2(3.0, -0.5), c + Vector2(6.5, -3.5), gold_c, 1.8)
			swap_btn.draw_line(c + Vector2(6.5, 3.5), c + Vector2(-6.0, 3.5), gold_c, 1.8)
			swap_btn.draw_line(c + Vector2(-3.0, 0.5), c + Vector2(-6.5, 3.5), gold_c, 1.8)
			swap_btn.draw_line(c + Vector2(-3.0, 6.5), c + Vector2(-6.5, 3.5), gold_c, 1.8))
		add_child(swap_btn)

	func _process(delta: float) -> void:
		if motion_enabled and is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 120.0:
			return
		var mid_x := w * 0.5
		var well_w := (w - 64.0) * 0.5
		var left_r := Rect2(0.0, 2.0, well_w, h - 4.0)
		var right_r := Rect2(w - well_w, 2.0, well_w, h - 4.0)

		# Molten ember trough bridging Left Crucible -> Right Ingot Mold
		var ch_y := h * 0.5 - 4.0
		draw_rect(Rect2(left_r.end.x - 4.0, ch_y, 72.0, 8.0), Color("2b1911"))
		draw_rect(Rect2(left_r.end.x - 2.0, ch_y + 2.0, 68.0, 4.0), Color("d45b28", 0.72))
		# Moving molten ember beads when motion is enabled
		for i in 3:
			var frac := fmod((_t * 0.55 + float(i) * 0.33), 1.0) if motion_enabled else (0.2 + float(i) * 0.3)
			var sx := lerpf(left_r.end.x + 2.0, right_r.position.x - 6.0, frac)
			draw_rect(Rect2(sx, ch_y + 2.5, 5.0, 3.0), Color("ffd980", 0.90))

		# Left Cast-Iron Crucible (Source Material)
		_draw_well(left_r, Color("c44a32"), from_tex, "%s ×%d" % [from_name, from_amt],
			"%d → %d" % [from_stock, maxi(0, from_stock - from_amt)], from_stock >= from_amt)

		# Right Ingot Mold (Target Material)
		_draw_well(right_r, Color("4d7c4a"), to_tex, "%s ×%d" % [to_name, to_amt],
			"%d → %d" % [to_stock, to_stock + to_amt], true)

	func _draw_well(r: Rect2, accent: Color, tex: Texture2D, main_t: String, stock_t: String, enough: bool) -> void:
		# Recessed wrought-iron well on dark walnut
		draw_rect(Rect2(r.position + Vector2(0.0, 2.0), r.size), Color(0.05, 0.03, 0.02, 0.44))
		draw_rect(r, Color("2a1d15"))
		draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 2.5), accent)
		ShopCraftChrome.draw_soft_glow(self, Vector2(r.position.x + 28.0, r.get_center().y), 28.0, Color(accent.r, accent.g, accent.b, 0.22))
		if tex != null:
			draw_texture_rect(tex, Rect2(r.position.x + 12.0, roundf(r.get_center().y - 16.0), 32.0, 32.0), false)
		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		if fh != null:
			draw_string(fh, Vector2(r.position.x + 52.0, r.position.y + 30.0), main_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("faf0db") if enough else Color("f2a88a"))
		if fc != null:
			draw_string(fc, Vector2(r.position.x + 52.0, r.position.y + 50.0), stock_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("cbb694") if enough else Color("e88e72"))


## ── 4. 军械图卷案：上下木轴与蓝染轴头饰条 ─────────────────────────────────────────
class DoctrineScrollRoller extends Control:
	var is_top := true

	func _init(p_top := true) -> void:
		is_top = p_top
		custom_minimum_size = Vector2(0, 12)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 40.0:
			return
		# Wooden roller shaft
		draw_rect(Rect2(14.0, 2.0, w - 28.0, h - 4.0), Color("6e4d32"))
		draw_rect(Rect2(14.0, 2.0, w - 28.0, 2.5), Color("b89162", 0.80))
		draw_rect(Rect2(14.0, h - 3.5, w - 28.0, 1.5), Color("2b1b10"))
		# Indigo lacquer scroll end-caps with gold pins
		for ex in [2.0, w - 16.0]:
			draw_rect(Rect2(ex, 0.5, 14.0, h - 1.0), Color("293d57"))
			draw_rect(Rect2(ex + 2.0, 2.0, 10.0, 2.0), Color("53739c", 0.65))
			draw_rect(Rect2(ex + 5.0, h * 0.5 - 1.5, 4.0, 3.0), Color("d6b268"))


## ── 5. 药油铜釜：厚杉木药油层板 + 铜釜暖光 ────────────────────────────────────────
class OilShelfBay extends Control:
	var bottles_box: HBoxContainer

	func _init() -> void:
		custom_minimum_size = Vector2(0, 124)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

		bottles_box = HBoxContainer.new()
		bottles_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		bottles_box.offset_left = 10
		bottles_box.offset_right = -10
		bottles_box.offset_top = 4
		bottles_box.offset_bottom = -4
		bottles_box.alignment = BoxContainer.ALIGNMENT_CENTER
		bottles_box.add_theme_constant_override("separation", 8)
		add_child(bottles_box)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 60.0:
			return
		# Recessed dark cedar apothecary backdrop + subtle warm copper-cauldron glow from below
		draw_rect(Rect2(0.0, 0.0, w, h), Color("291c13"))
		draw_texture_rect(WALNUT_TEX, Rect2(0.0, 0.0, w, h), true, Color(0.84, 0.70, 0.54, 0.20))
		ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, h - 8.0), 110.0, Color(0.95, 0.54, 0.24, 0.16))
		# Thick beveled horizontal wooden shelf plank at y = 70
		var py := 68.0
		draw_rect(Rect2(4.0, py + 9.0, w - 8.0, 9.0), Color(0.05, 0.02, 0.01, 0.44))
		draw_rect(Rect2(4.0, py - 3.0, w - 8.0, 4.0), Color("8c6340"))
		draw_rect(Rect2(4.0, py - 3.0, w - 8.0, 1.5), Color("cfa978", 0.70))
		draw_rect(Rect2(2.0, py + 1.0, w - 4.0, 8.0), Color("5e4028"))


class OilShelfBottleTile extends Button:
	var short_name := ""
	var bottle_tex: Texture2D
	var stock := 0
	var accent := Color("c44a32")
	var is_selected := false
	var motion_enabled := true
	var _hover_t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(106, 114)
		ForgeCraftChrome._setup_craft_button(self)

	func _process(delta: float) -> void:
		var target := 1.0 if (is_hovered() or is_selected) else 0.0
		if motion_enabled:
			var nxt := lerpf(_hover_t, target, minf(1.0, delta * 14.0))
			if absf(nxt - _hover_t) > 0.002:
				_hover_t = nxt
				queue_redraw()
		elif absf(_hover_t - target) > 0.001:
			_hover_t = target
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var shelf_y := 64.0
		var lift := _hover_t * 2.8 if motion_enabled else (1.5 if is_selected else 0.0)

		# Soft warm lantern spotlight behind selected/hovered bottle
		if is_selected or _hover_t > 0.06:
			ShopCraftChrome.draw_soft_glow(self, Vector2(w * 0.5, 36.0), 40.0, Color(accent.r, accent.g, accent.b, 0.36 if is_selected else 0.18 * _hover_t))

		# Grounded shadow right on the cedar plank
		var sh_w := lerpf(28.0, 22.0, _hover_t)
		draw_rect(Rect2(w * 0.5 - sh_w * 0.5, shelf_y - 2.0, sh_w, 3.5), Color(0.06, 0.03, 0.02, 0.48))

		# Bespoke 32x48 glazed ceramic pixel bottle sitting directly on the shelf
		if bottle_tex != null:
			var bw := 36.0
			var bh := 54.0
			draw_texture_rect(bottle_tex, Rect2(roundf((w - bw) * 0.5), roundf(shelf_y - bh + 2.0 - lift), bw, bh), false)

		# Pinned handmade Washi label tag on shelf front face
		var tag_r := Rect2(4.0, shelf_y + 8.0, w - 8.0, h - shelf_y - 12.0)
		draw_rect(Rect2(tag_r.position + Vector2(0.0, 2.0), tag_r.size), Color(0.06, 0.03, 0.01, 0.38))
		draw_rect(tag_r, Color("fcf5e6") if is_selected else Color("ece1ca"))
		draw_texture_rect(WASHI_TEX, tag_r, true, Color(1.0, 0.98, 0.92, 0.20))
		if is_selected:
			draw_rect(Rect2(tag_r.position.x, tag_r.position.y, tag_r.size.x, 2.5), accent)
		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		if fh != null:
			var nsz := fh.get_string_size(short_name, HORIZONTAL_ALIGNMENT_CENTER, -1, 12)
			draw_string(fh, Vector2(tag_r.get_center().x - nsz.x * 0.5, tag_r.position.y + 16.0), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UI.INK)
		if fc != null:
			var st := "×%d" % stock if stock > 0 else "—"
			var ssz := fc.get_string_size(st, HORIZONTAL_ALIGNMENT_CENTER, -1, 10)
			draw_string(fc, Vector2(tag_r.get_center().x - ssz.x * 0.5, tag_r.position.y + 30.0), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UI.GREEN if stock > 0 else UI.MUTED)


## ── 6. 药油铜釜：双队军旗一键涂抹牌（带胜场圆珠 + 现熬直涂态）───────────────────────
class WarBannerOilTile extends Button:
	var team_idx := 0
	var team_label := "甲队"
	var banner_tex: Texture2D
	var active_oil_name := ""
	var charges := 0
	var max_pips := 3
	var action_sub := ""
	var is_brew_direct := false
	var is_locked := false
	var motion_enabled := true
	var _hover_t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(214, 58)
		ForgeCraftChrome._setup_craft_button(self)

	func _process(delta: float) -> void:
		var target := 1.0 if (is_hovered() and not disabled) else 0.0
		if motion_enabled:
			var nxt := lerpf(_hover_t, target, minf(1.0, delta * 14.0))
			if absf(nxt - _hover_t) > 0.002:
				_hover_t = nxt
				queue_redraw()
		elif absf(_hover_t - target) > 0.001:
			_hover_t = target
			queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var has_oil := (not active_oil_name.is_empty()) and charges > 0
		var team_acc := Color("b8432e") if team_idx == 0 else Color("3c648f")
		var bg := Color("e2d7c2") if disabled else (Color("fbf5e6") if (has_oil or _hover_t > 0.1) else Color("ede2cb"))
		draw_rect(Rect2(0.0, 2.0, w, h - 2.0), Color(0.20, 0.14, 0.08, 0.18))
		draw_rect(Rect2(0.0, 0.0, w, h - 2.0), bg)
		draw_texture_rect(WASHI_TEX, Rect2(0.0, 0.0, w, h - 2.0), true, Color(1.0, 0.98, 0.92, 0.20))
		# Left vertical team banner accent stripe (zero outer wireframe!)
		draw_rect(Rect2(0.0, 4.0, 3.5, h - 10.0), team_acc if not disabled else Color("9e907e"))
		if _hover_t > 0.05 and not disabled:
			draw_rect(Rect2(4.0, h - 4.0, w - 8.0, 2.0), team_acc)

		# Team Pixel Banner Icon
		if banner_tex != null:
			draw_texture_rect(banner_tex, Rect2(12.0, roundf((h - 28.0) * 0.5), 26.0, 26.0), false)

		var fh: Font = Typography.HEADING
		var fc: Font = Typography.CAPTION
		if fh != null:
			var t_str := team_label + (" · 远征" if is_locked else "")
			draw_string(fh, Vector2(46.0, 24.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.INK if not disabled else UI.MUTED)
		if fc != null:
			var sub_c := UI.GREEN if has_oil else (UI.SEAL if is_brew_direct else UI.MUTED)
			draw_string(fc, Vector2(46.0, 42.0), action_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, sub_c)

		# Victory-Charge Beads (● ● ●) on the right side
		var pips := clampi(maxi(max_pips, charges), 3, 5)
		var start_x := w - 14.0 - float(pips - 1) * 11.0
		var cy := 22.0
		for pi in pips:
			var px := start_x + float(pi) * 11.0
			var lit := has_oil and pi < charges
			draw_circle(Vector2(px, cy), 3.6, Color("487a4a") if lit else Color(0.55, 0.48, 0.38, 0.25))
			if lit:
				draw_circle(Vector2(px - 1.0, cy - 1.0), 1.2, Color("d8f2c9"))
