extends "res://scripts/views/shared/interior_stage_base.gd"
## 商铺全幅活态室内舞台（560×350 离线像素画卷 + GPU 量化灯火着色器 + 实机铃子像素角色）。
## 全景零常驻黑底浮牌，悬停器物/掌柜仅浮出单行杉木名札；展开右侧货帖时平滑平移并无缝延展墙面与石板地。

const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const HoverPlacement = preload("res://scripts/views/shared/hover_placement.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const ShopArt = preload("res://scripts/views/shop_bag/shop_interior_art.gd")
const CampNpcSprites = preload("res://scripts/views/camp/camp_npc_sprites.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")

const SHOP_SHADER: Shader = preload("res://assets/shop/shaders/shop_interior.gdshader")
const CART_RECT := Rect2(82, 252, 96, 72)
const BASE_W := 560.0
const BASE_H := 350.0

signal station_clicked(station_key: String)
signal proprietor_clicked()
signal empty_clicked()

static var HOTSPOTS := {
	"caravan": {"rect": CART_RECT, "label": Glossary.shop_station_name("caravan")},
	"daily": {"rect": Rect2(28, 114, 152, 134), "label": GameText.shop_bag_ui("shop_stage.hotspots.daily.label"), "anchor_x": 0.19},
	"proprietor": {"rect": Rect2(236, 152, 76, 62), "label": Glossary.npc_display("innkeeper_osuzu"), "anchor_x": 0.49},
	"sell": {"rect": Rect2(196, 198, 166, 66), "label": GameText.shop_bag_ui("shop_stage.hotspots.sell.label"), "anchor_x": 0.50},
	"staples": {"rect": Rect2(384, 72, 148, 174), "label": GameText.shop_bag_ui("shop_stage.hotspots.staples.label"), "anchor_x": 0.82},
}

var motion_enabled := true
var camp_level := 1
var daylight := Vector3(0.05, 0.08, 0.2)
var season := 0
var moon_phase := 0.5

var _time := 0.0
var _pan_x := 0.0
var _pan_target := 0.0
var _pan_y := 0.0
var _pan_y_target := 0.0
var _cam_zoom := 1.0
var _cam_zoom_target := 1.0
var _focus_dim := 0.0
var _focus_dim_target := 0.0
var _pan_tween: Tween
var _hover_key := ""
var _active_station := ""
var _fx_flash := 0.0
var _fx_pos := Vector2(280, 195)
var _fx_col := Color("f6dc8b")
var _osuzu_react_timer := 0.0
var _osuzu_mood := ""
var _caravan_active := false
var _quick_menu_open := false
var _bubble: Dictionary = {} # {text, heart, life, max_life}
var _popup: Dictionary = {} # {text, negative, life, max_life}

var _backdrop: TextureRect
var _shader_mat: ShaderMaterial
var _overlay: Control
var _hover_slip: PanelContainer
var _hover_lbl: Label


func _ready() -> void:
	configure_stage()
	_build_layers()
	mouse_exited.connect(_set_hover_key.bind(""))
	_refresh_art()
	MotionGuard.bind(self, _sync_stage_motion)


func _build_layers() -> void:
	_backdrop = make_backdrop("ShopBackdrop", SHOP_SHADER)
	_shader_mat = _backdrop.material as ShaderMaterial
	add_child(_backdrop)

	_overlay = make_overlay("ShopOverlay", _draw_overlay)
	add_child(_overlay)

	_hover_slip = PanelContainer.new()
	_hover_slip.name = "HoverCedarSlip"
	_hover_slip.visible = false
	_hover_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UI.flat_box({
		"bg_color": Color(0.18, 0.12, 0.08, 0.90),
		"shadow_color": Color(0.06, 0.04, 0.02, 0.36),
		"shadow_size": 5,
		"shadow_offset": Vector2(0, 2),
		"content_margin_left": 10,
		"content_margin_right": 10,
		"content_margin_top": 4,
		"content_margin_bottom": 4,
	})
	_hover_slip.add_theme_stylebox_override("panel", sb)
	_hover_lbl = Label.new()
	Typography.apply(_hover_lbl, &"caption")
	_hover_lbl.add_theme_color_override("font_color", Color("f7ecd6"))
	_hover_slip.add_child(_hover_lbl)
	add_child(_hover_slip)

	resized.connect(_layout_backdrop)
	_layout_backdrop()


func apply_snapshot(shop_snap: Dictionary, caravan_active := false) -> void:
	if _caravan_active != caravan_active:
		_caravan_active = caravan_active
		if not caravan_active and _hover_key == "caravan":
			_set_hover_key("")
		_overlay.queue_redraw()
	var nxt_camp := maxi(1, int(shop_snap.get("camp", 1)))
	if nxt_camp != camp_level:
		camp_level = nxt_camp
		_refresh_art()
	_update_shader_uniforms()


func set_environment(dl: Vector3, s_idx := -1, mp := -1.0) -> void:
	daylight = dl
	if s_idx >= 0:
		season = s_idx
	if mp >= 0.0:
		moon_phase = mp
	_refresh_art()
	_update_shader_uniforms()


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	_sync_stage_motion()
	_update_shader_uniforms()
	if _overlay != null:
		_overlay.queue_redraw()


func trigger_fx(station_key: String, gold_accent := true) -> void:
	var hs: Dictionary = HOTSPOTS.get(station_key, HOTSPOTS["sell"])
	var r: Rect2 = hs.rect
	_fx_pos = r.get_center()
	_fx_col = Color("f6dc8b") if gold_accent else Color("96cfb0")
	_fx_flash = 1.0 if motion_enabled else 0.0
	if station_key == "proprietor" or gold_accent:
		_osuzu_react_timer = 1.15 if motion_enabled else 0.0
	if _overlay != null:
		_overlay.queue_redraw()


func set_quick_menu_open(open: bool) -> void:
	if _quick_menu_open == open:
		return
	_quick_menu_open = open
	if _overlay != null:
		_overlay.queue_redraw()


func proprietor_anchor_pos() -> Vector2:
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var sx := vw / BASE_W
	var sy := vh / BASE_H
	# Anchor cleanly so CampNpcQuickMenu floats 12px above Osuzu's head (top ~308) with zero overlap
	return Vector2(roundf(_pan_target + 266.0 * sx), roundf(180.0 * sy))


func show_proprietor_bubble(text: String, is_heart := false, popup_text := "", negative := false) -> void:
	if not text.is_empty():
		_bubble = {"text": text, "heart": is_heart, "life": 0.0, "max_life": 4.2}
	if not popup_text.is_empty():
		_popup = {"text": popup_text, "negative": negative, "life": 0.0, "max_life": 2.1}
	_osuzu_react_timer = 1.25 if motion_enabled else 0.0
	_sync_stage_motion()
	if _overlay != null:
		_overlay.queue_redraw()


func current_bubble_text() -> String:
	return String(_bubble.get("text", ""))


func set_drawer_focus(station_key: String, _drawer_w := 0.0) -> void:
	_active_station = station_key
	_set_hover_key("")
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var next_zoom := 1.0
	var next_pan_x := 0.0
	var next_pan_y := 0.0
	var next_dim := 0.0
	if not station_key.is_empty():
		next_dim = 1.0
		var focus_base := Vector2(280.0, 185.0)
		match station_key:
			"daily":
				next_zoom = 1.34
				focus_base = Vector2(128.0, 178.0)
			"staples":
				next_zoom = 1.34
				focus_base = Vector2(436.0, 168.0)
			"sell":
				next_zoom = 1.36
				focus_base = Vector2(276.0, 194.0)
			"caravan":
				next_zoom = 1.30
				focus_base = Vector2(158.0, 242.0)
			_:
				next_zoom = 1.30
		var sx := vw / BASE_W
		var sy := vh / BASE_H
		next_pan_x = clampf(vw * 0.5 - focus_base.x * sx * next_zoom, vw * (1.0 - next_zoom) - 18.0, 18.0)
		next_pan_y = clampf(vh * 0.46 - focus_base.y * sy * next_zoom, vh * (1.0 - next_zoom) - 12.0, 12.0)
	_cam_zoom_target = next_zoom
	_pan_target = next_pan_x
	_pan_y_target = next_pan_y
	_focus_dim_target = next_dim
	if _pan_tween != null:
		_pan_tween.kill()
		_pan_tween = null
	if motion_enabled and is_inside_tree():
		var start_z := _cam_zoom
		var start_x := _pan_x
		var start_y := _pan_y
		var start_d := _focus_dim
		_pan_tween = TweenSlots.restart_tween(self, &"pan_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_pan_tween.tween_method(func(t: float):
			_cam_zoom = lerpf(start_z, _cam_zoom_target, t)
			_pan_x = lerpf(start_x, _pan_target, t)
			_pan_y = lerpf(start_y, _pan_y_target, t)
			_focus_dim = lerpf(start_d, _focus_dim_target, t)
			_layout_backdrop()
			if _overlay != null:
				_overlay.queue_redraw()
			queue_redraw(), 0.0, 1.0, 0.26)
	else:
		_cam_zoom = _cam_zoom_target
		_pan_x = _pan_target
		_pan_y = _pan_y_target
		_focus_dim = _focus_dim_target
		_layout_backdrop()
		if _overlay != null:
			_overlay.queue_redraw()
		queue_redraw()


func trigger_osuzu_mood(mood: String, bubble_text := "", is_heart := false) -> void:
	_osuzu_mood = mood
	_osuzu_react_timer = (1.15 if mood in ["happy", "bell"] else 0.72) if motion_enabled else 0.0
	if not bubble_text.is_empty():
		_bubble = {"text": bubble_text, "heart": is_heart, "life": 0.0, "max_life": 3.4}
	_sync_stage_motion()
	if _overlay != null:
		_overlay.queue_redraw()


func _set_pan_x(val: float) -> void:
	_pan_x = val
	_layout_backdrop()
	if _overlay != null:
		_overlay.queue_redraw()
	queue_redraw()


func _layout_backdrop() -> void:
	if _backdrop == null:
		return
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	_backdrop.position = Vector2(roundf(_pan_x), roundf(_pan_y))
	_backdrop.size = Vector2(roundf(vw * _cam_zoom), roundf(vh * _cam_zoom))
	_sync_hover_slip()


func _refresh_art() -> void:
	if _backdrop == null:
		return
	_backdrop.texture = ShopArt.compose(level_tier(camp_level, SHOP_UPGRADES), daylight, season, moon_phase)


func _update_shader_uniforms() -> void:
	if _shader_mat == null:
		return
	_shader_mat.set_shader_parameter("time_sec", _time)
	_shader_mat.set_shader_parameter("night_weight", clampf(daylight.x, 0.0, 1.0))
	_shader_mat.set_shader_parameter("dusk_weight", clampf(daylight.y, 0.0, 1.0))
	_shader_mat.set_shader_parameter("motion_enabled", 1.0 if motion_enabled else 0.0)
	_shader_mat.set_shader_parameter("tier_mid", 1.0 if level_tier(camp_level, SHOP_UPGRADES) >= 1 else 0.0)


func _sync_stage_motion() -> void:
	MotionGuard.sync(self, motion_enabled or not _bubble.is_empty() or not _popup.is_empty() or _fx_flash > 0.0 or _osuzu_react_timer > 0.0)


func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	var dirty := false
	if motion_enabled:
		_time += dt
		_update_shader_uniforms()
		if _fx_flash > 0.0:
			_fx_flash = maxf(0.0, _fx_flash - dt * 2.2)
		if _osuzu_react_timer > 0.0:
			_osuzu_react_timer = maxf(0.0, _osuzu_react_timer - dt)
		dirty = true
	else:
		if _fx_flash > 0.0:
			_fx_flash = 0.0
			dirty = true
		if _osuzu_react_timer > 0.0:
			_osuzu_react_timer = 0.0
			dirty = true
	if not _bubble.is_empty():
		_bubble["life"] = float(_bubble["life"]) + dt
		if float(_bubble["life"]) >= float(_bubble["max_life"]):
			_bubble = {}
		dirty = true
	if not _popup.is_empty():
		_popup["life"] = float(_popup["life"]) + dt
		if float(_popup["life"]) >= float(_popup["max_life"]):
			_popup = {}
		dirty = true
	if dirty and _overlay != null:
		_overlay.queue_redraw()
	if not motion_enabled:
		_sync_stage_motion()


func _draw() -> void:
	# Seamless horizontal wall/wainscot/flagstone continuation when panned left/right
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var night := clampf(daylight.x, 0.0, 1.0)
	var mult := Color.WHITE.lerp(Color(0.56, 0.62, 0.76), night * 0.65)
	draw_rect(Rect2(0, 0, vw, vh * (64.0 / BASE_H)), Color("362418") * mult)
	draw_rect(Rect2(0, vh * (64.0 / BASE_H), vw, vh * (128.0 / BASE_H)), Color("c2b397") * mult)
	draw_rect(Rect2(0, vh * (192.0 / BASE_H), vw, vh * (42.0 / BASE_H)), Color("63442d") * mult)
	draw_rect(Rect2(0, vh * (234.0 / BASE_H), vw, vh * (116.0 / BASE_H)), Color("4d433b") * mult)


func _to_screen_rect(base_r: Rect2) -> Rect2:
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var sx := (vw / BASE_W) * _cam_zoom
	var sy := (vh / BASE_H) * _cam_zoom
	return Rect2(
		_pan_x + base_r.position.x * sx,
		_pan_y + base_r.position.y * sy,
		base_r.size.x * sx,
		base_r.size.y * sy
	)


func _draw_overlay() -> void:
	var vw := size.x if size.x > 100.0 else 1120.0
	var vh := size.y if size.y > 100.0 else 700.0
	var sx := (vw / BASE_W) * _cam_zoom
	var sy := (vh / BASE_H) * _cam_zoom

	# Draw live crisp NEAREST Innkeeper Osuzu ("铃子 · 商铺掌柜") standing cleanly behind the abacus counter
	var pose := "idle_0"
	if _osuzu_react_timer > 0.01:
		pose = "react"
	elif motion_enabled:
		var blink_cycle := fposmod(_time + 1.4, 4.3)
		if blink_cycle < 0.14:
			pose = "blink"
		elif fposmod(_time, 1.8) >= 0.9:
			pose = "idle_1"
	var tex: Texture2D = CampNpcSprites.get_texture("innkeeper_osuzu", pose)
	var osuzu_cx := roundf(_pan_x + 266.0 * sx)
	var osuzu_top := roundf(_pan_y + 164.0 * sy)
	if tex != null:
		var px_scale := maxf(2.0, roundf(minf(sx, sy) * 1.5))
		var sprite_w := float(tex.get_width()) * px_scale
		var sprite_h := float(tex.get_height()) * px_scale
		var react_hop := -px_scale if (_osuzu_react_timer > 0.01 and int(_osuzu_react_timer * 12.0) % 2 == 0) else 0.0
		var pos := Vector2(roundf(osuzu_cx - sprite_w * 0.5), roundf(osuzu_top + react_hop))
		var tint := Color.WHITE.lerp(Color(0.84, 0.86, 0.94), clampf(daylight.x, 0.0, 1.0) * 0.45)
		if _hover_key == "proprietor":
			tint = Color(minf(1.12, tint.r * 1.08), minf(1.10, tint.g * 1.06), minf(1.06, tint.b * 1.02), 1.0)
		_overlay.draw_texture_rect(tex, Rect2(pos, Vector2(sprite_w, sprite_h)), false, tint)
		var counter_dark := clampf(daylight.x, 0.0, 1.0) * 0.5
		var rim_r := Rect2(roundf(_pan_x + 194.0 * sx), roundf(_pan_y + 206.0 * sy), roundf(172.0 * sx), roundf(12.0 * sy))
		_overlay.draw_rect(rim_r, Color("6d4c33").lerp(Color("413227"), counter_dark))
		_overlay.draw_rect(Rect2(rim_r.position.x, rim_r.position.y, rim_r.size.x, 2.0), Color("c9b99c", 0.55))
		var front_r := Rect2(roundf(_pan_x + 198.0 * sx), roundf(_pan_y + 218.0 * sy), roundf(164.0 * sx), roundf(14.0 * sy))
		_overlay.draw_rect(front_r, Color("5a3e29").lerp(Color("34271e"), counter_dark))

	if _caravan_active:
		_draw_merchant_cart(pose if pose != "react" else "idle_0")

	# Warm candlelit depth-of-field backdrop veil when zoomed into a real physical closeup tabletop
	if _focus_dim > 0.01:
		var night_w := clampf(daylight.x, 0.0, 1.0)
		var veil_c := Color(0.14, 0.09, 0.05, 0.34 * _focus_dim).lerp(Color(0.06, 0.07, 0.11, 0.62 * _focus_dim), night_w)
		_overlay.draw_rect(Rect2(0.0, 0.0, vw, vh), veil_c)
		# Soft warm lantern spotlight glow blooming over the close-up tabletop
		var flicker := (1.0 + 0.03 * sin(_time * 2.8) + 0.02 * sin(_time * 6.1)) if motion_enabled else 1.0
		var glow_col := Color(1.0, 0.78, 0.42, (0.14 + 0.08 * night_w) * _focus_dim * flicker)
		ShopCraftChrome.draw_soft_glow(_overlay, Vector2(vw * 0.50, vh * 0.36), vw * 0.42, glow_col)
		# Gentle drifting golden lantern motes when motion is enabled
		if motion_enabled:
			for mi in range(12):
				var seed_f := float(mi) * 1.73
				var mx := fposmod(seed_f * 137.0 + _time * (6.0 + float(mi % 3) * 3.0), vw)
				var my := fposmod(seed_f * 91.0 - _time * (4.0 + float(mi % 4) * 2.0), vh * 0.78) + 40.0
				var pulse := (0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 1.8 + seed_f * 4.0))) * _focus_dim
				_overlay.draw_rect(Rect2(floorf(mx), floorf(my), 2.0, 2.0), Color(1.0, 0.90, 0.66, 0.36 * pulse))

	# Gentle coin/purchase sparkle burst
	if _fx_flash > 0.01:
		var center := Vector2(_pan_x + _fx_pos.x * sx, _pan_y + _fx_pos.y * sy)
		var r := (1.0 - _fx_flash) * 44.0 + 8.0
		for i in range(6):
			var ang := float(i) * TAU / 6.0 + (1.0 - _fx_flash) * 0.8
			var pt := center + Vector2(cos(ang), sin(ang) * 0.65) * r
			_overlay.draw_rect(Rect2(pt - Vector2(2, 2), Vector2(4, 4)), Color(_fx_col.r, _fx_col.g, _fx_col.b, _fx_flash))

	# Handmade stepped-pixel washi speech bubble + rising reward popup above Osuzu (or above QuickMenu when open)
	var cfont := Typography.CAPTION
	if cfont != null:
		var bubble_anchor_y := (148.0 if _quick_menu_open else osuzu_top - 30.0)
		if not _bubble.is_empty():
			var life := float(_bubble.get("life", 0.0))
			var max_life := maxf(0.1, float(_bubble.get("max_life", 4.2)))
			var fade := 1.0 if not motion_enabled else (minf(1.0, (life + 0.16) * 6.0) * clampf((max_life - life) * 2.2, 0.0, 1.0))
			if fade > 0.02:
				var txt := String(_bubble.get("text", ""))
				var tw := Typography.text_width(cfont, txt, 11)
				var bw := tw + 22.0
				var bh := 24.0
				var bx := clampf(floorf(osuzu_cx - bw * 0.5), 14.0, maxf(14.0, vw - bw - 14.0))
				var by := clampf(floorf(bubble_anchor_y), 52.0, vh - bh - 16.0)
				var paper_c := Color(0.96, 0.93, 0.85, 0.97 * fade)
				_overlay.draw_rect(Rect2(bx + 2.0, by + 3.0, bw - 2.0, bh), Color(0.08, 0.05, 0.03, 0.24 * fade))
				_overlay.draw_rect(Rect2(bx + 2.0, by, bw - 4.0, bh), paper_c)
				_overlay.draw_rect(Rect2(bx, by + 2.0, bw, bh - 4.0), paper_c)
				var tx := clampf(floorf(osuzu_cx), bx + 10.0, bx + bw - 10.0)
				_overlay.draw_rect(Rect2(tx - 3.0, by + bh, 6.0, 2.0), paper_c)
				_overlay.draw_rect(Rect2(tx - 1.5, by + bh + 2.0, 3.0, 2.0), paper_c)
				var seal_c := Color(0.70, 0.24, 0.18, 0.94 * fade) if bool(_bubble.get("heart", false)) else Color(0.78, 0.58, 0.26, 0.90 * fade)
				_overlay.draw_rect(Rect2(bx + 6.0, by + 9.5, 4.5, 4.5), seal_c)
				Typography.draw_text(_overlay, cfont, Vector2(bx + 15.0, by + 16.0), txt, 11, Color(0.20, 0.16, 0.12, fade))
		if not _popup.is_empty():
			var plife := float(_popup.get("life", 0.0))
			var pml := maxf(0.1, float(_popup.get("max_life", 2.1)))
			var pt := clampf(plife / pml, 0.0, 1.0)
			var pa := 1.0 if not motion_enabled else clampf((1.0 - pt) * 2.0, 0.0, 1.0)
			var ptxt := String(_popup.get("text", ""))
			var ptw := Typography.text_width(cfont, ptxt, 11)
			var ppx := clampf(floorf(osuzu_cx - ptw * 0.5), 14.0, maxf(14.0, vw - ptw - 14.0))
			var ppy := clampf(floorf(bubble_anchor_y - 12.0 - (pt * 20.0 if motion_enabled else 0.0)), 36.0, vh - 20.0)
			var pcol := Color(0.95, 0.44, 0.36, pa) if bool(_popup.get("negative", false)) else Color(0.98, 0.87, 0.52, pa)
			Typography.draw_text(_overlay, cfont, Vector2(ppx + 1.0, ppy + 1.0), ptxt, 11, Color(0.08, 0.04, 0.02, 0.85 * pa))
			Typography.draw_text(_overlay, cfont, Vector2(ppx, ppy), ptxt, 11, pcol)


func _draw_merchant_cart(pose: String) -> void:
	var tint := Color.WHITE.lerp(Color("aeb9cb"), clampf(daylight.x, 0.0, 1.0) * 0.6)
	var origin := CART_RECT.position
	var pole := origin + Vector2(85, 4)
	_overlay.draw_rect(_to_screen_rect(Rect2(pole, Vector2(2, 42))), Color("ad804c") * tint)
	var flag := _to_screen_rect(Rect2(pole - Vector2(22, 0), Vector2(22, 12)))
	_overlay.draw_rect(flag, Color("994e37") * tint)
	var font_size := maxi(1, roundi(flag.size.y * 0.66))
	var label_y := flag.get_center().y + (Typography.PLAQUE.get_ascent(font_size) - Typography.PLAQUE.get_descent(font_size)) * 0.5
	var label_text: String = HOTSPOTS.caravan.label
	var label_width := Typography.text_width(Typography.PLAQUE, label_text, font_size)
	var label_x := flag.get_center().x - label_width * 0.5
	Typography.draw_text(_overlay, Typography.PLAQUE, Vector2(roundf(label_x), roundf(label_y)),
		label_text, font_size, Color("ffebc0") * tint)
	_overlay.draw_texture_rect(ShopArt.handcart_texture(), _to_screen_rect(Rect2(origin + Vector2(33, 23), Vector2(63, 45))), false, tint)
	var trader := CampNpcSprites.market_trader_texture(pose)
	_overlay.draw_texture_rect(trader, _to_screen_rect(Rect2(origin + Vector2(-2, 10), Vector2(42, 54))), false, tint)


func _hit_test(local_pos: Vector2) -> String:
	if _caravan_active and _to_screen_rect(CART_RECT).has_point(local_pos):
		return "caravan"
	# Check proprietor first (smaller target behind counter)
	for key: String in ["proprietor", "daily", "staples", "sell"]:
		var sr := _to_screen_rect((HOTSPOTS[key] as Dictionary).rect)
		if sr.has_point(local_pos):
			return key
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_set_hover_key(_hit_test((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var hit := _hit_test(mb.position)
			if hit == "proprietor":
				proprietor_clicked.emit()
				accept_event()
			elif not hit.is_empty():
				station_clicked.emit(hit)
				accept_event()
			else:
				empty_clicked.emit()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			empty_clicked.emit()
			accept_event()


func _set_hover_key(key: String) -> void:
	if key == _hover_key:
		return
	var proprietor_changed := key == "proprietor" or _hover_key == "proprietor"
	_hover_key = key
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not key.is_empty() else Control.CURSOR_ARROW
	_sync_hover_slip()
	if proprietor_changed:
		_overlay.queue_redraw()


func _sync_hover_slip() -> void:
	if _hover_slip == null:
		return
	if _hover_key.is_empty() or not HOTSPOTS.has(_hover_key):
		_hover_slip.visible = false
		return
	var hs: Dictionary = HOTSPOTS[_hover_key]
	if _hover_lbl.text != String(hs.label):
		UI.set_copy(_hover_lbl, String(hs.label))
		_hover_slip.reset_size()
	var hotspot := _to_screen_rect(hs.rect)
	var slip_size := _hover_slip.get_combined_minimum_size()
	_hover_slip.position = HoverPlacement.for_canvas(self, hotspot, slip_size)
	_hover_slip.visible = true
