extends Button
## A landmark is the button. Its footprint never moves with hover or animation.
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const INK=preload("res://assets/expedition/shaders/expedition_landmark.gdshader")
const SHADOW = preload("res://assets/expedition/shaders/expedition_shadow.gdshader")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const KINDS=["outpost","pass","supply","camp","duel"]
const METADATA := "res://assets/icons/expedition/landmarks/landmarks.json"
const CELL_SIZE := 192.0
const NATIVE_FOOT := Vector2(96, 176)
signal double_clicked
static var _hit_atlases := {}
var hit_image: Image
static var top_y_cache: Dictionary = {}
static var definitions: Dictionary = {}
static var stage_landmarks: Dictionary = {}
static var regional_landmarks: Dictionary = {}
var entry: Dictionary={}
var battle_team := -1
var battle_flag: Texture2D
var outline_selected := false:
	set(value):
		outline_selected = value
		_update_outline()
var pointer_inside := false
var selected:=false
var frontier:=false
var ordinal:=1
var illustration: TextureRect
var cast_shadow: TextureRect
var stamp_overlay: Control
var shadow_material := ShaderMaterial.new()
var motion_enabled := true
var environment_clock := 0.0
var world_x := 0.0
var world_y := 0.0
var region_index := 0
var region_night := 0.0
var feedback_tween: Tween
var press_tween: Tween
var feedback_target := -1.0
var emphasis := 0.0:
	set(value):
		emphasis = value
		ink_material.set_shader_parameter("emphasis", value)
		if illustration != null:
			illustration.position.y = art_rect.position.y - roundf(emphasis * 3.0)
		queue_redraw()
		if stamp_overlay != null:
			stamp_overlay.queue_redraw()
var press_amount := 0.0:
	set(value):
		press_amount = value
		ink_material.set_shader_parameter("press_amount", value)
		queue_redraw()
var ink_material:=ShaderMaterial.new()
var art_rect:=Rect2()
var interaction_held:=false
var _rendered_id := ""
var _rendered_size := 0
func _get_minimum_size() -> Vector2:return Vector2.ZERO

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
		if not disabled and selected:
			double_clicked.emit()
			accept_event()
func _ready() -> void:
	set_meta("ui_custom_feedback",true)
	toggle_mode=true
	# Native Button text is retained for accessibility and keyboard semantics;
	# the floating caption owns layout, so hidden text must not widen the art.
	clip_text=true
	button_down.connect(_begin_press)
	button_up.connect(func():interaction_held=false)
	if definitions.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(METADATA))
		if parsed is Dictionary:
			definitions = parsed
			for key in definitions:
				var item: Dictionary = definitions[key]
				stage_landmarks[str(item.get("stage_id", ""))] = key
				regional_landmarks[str(item.get("region_index", 0)) + ":" + str(item.get("landmark_kind", ""))] = key
	for style in ["normal","hover","pressed","hover_pressed","disabled","focus"]:add_theme_stylebox_override(style,StyleBoxEmpty.new())
	for color in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_disabled_color","font_focus_color","font_outline_color"]:add_theme_color_override(color,Color.TRANSPARENT)
	cast_shadow = TextureRect.new()
	cast_shadow.name = "LandmarkShadow"
	cast_shadow.show_behind_parent = true
	cast_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cast_shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cast_shadow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shadow_material.shader = SHADOW
	cast_shadow.material = shadow_material
	add_child(cast_shadow)
	illustration=TextureRect.new();illustration.name="LandmarkArt"
	illustration.mouse_filter=Control.MOUSE_FILTER_IGNORE
	illustration.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	illustration.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ink_material.shader=INK;illustration.material=ink_material
	add_child(illustration)
	stamp_overlay = Control.new()
	stamp_overlay.name = "StampOverlay"
	stamp_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stamp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp_overlay.draw.connect(_draw_stamp_overlay)
	add_child(stamp_overlay)
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:event.connect(refresh_art)
	resized.connect(refresh_art)
	visibility_changed.connect(_sync_feedback)
	refresh_art()
func set_pointer_inside(value: bool) -> void:
	if pointer_inside == value:
		return
	pointer_inside = value
	_update_outline()

func _update_outline() -> void:
	ink_material.set_shader_parameter("outlined", outline_selected or pointer_inside)

func landmark_kind() -> String:
	var kind:=str(entry.get("landmark_kind",""))
	if KINDS.has(kind):return kind
	return "duel" if entry.get("duel",false) else KINDS[posmod(ordinal-1,KINDS.size())]
func landmark_id() -> String:
	var requested := str(entry.get("landmark_id", entry.get("id", "")))
	if stage_landmarks.has(requested):return str(stage_landmarks[requested])
	if definitions.has(requested):return requested
	var regional := str(entry.get("region_index", 0)) + ":" + landmark_kind()
	var fallback := "expedition_" + landmark_kind()
	return str(regional_landmarks.get(regional, fallback))

func atlas_region() -> Rect2:
	var fallback := [KINDS.find(landmark_kind()) * 192, 0, 192, 192]
	var rect: Array = definitions.get(landmark_id(), {}).get("region", fallback)
	return Rect2(rect[0], rect[1], rect[2], rect[3])

func atlas_slot() -> int:
	var region := atlas_region()
	return int(region.position.y / CELL_SIZE) * 5 + int(region.position.x / CELL_SIZE)

static func display_size(width: float) -> int:
	return 121 if width >= 90.0 else 32


static func artwork_scale(width: float) -> float:
	return display_size(width) / CELL_SIZE

func foot() -> Vector2:
	return Vector2(size.x * .5, NATIVE_FOOT.y * artwork_scale(size.x))

func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):return false
	if point.y >= foot().y - 1 or hit_image == null or not art_rect.has_point(point):return true
	# Gateways and open tent doors remain part of the destination, while the
	# transparent outside corners still let neighboring landmarks receive input.
	if absf(point.x-size.x*.5)<art_rect.size.x*.24 and point.y>art_rect.size.y*.38:return true
	var region: Rect2 = illustration.texture.region
	var pixel := point - art_rect.position
	var texel := Vector2i(region.position + pixel)
	return hit_image.get_pixel(texel.x, texel.y).a > .10

func refresh_art() -> void:
	if illustration==null:return
	var assignment: Dictionary = entry.get("assignment", {})
	battle_team = int(assignment.team) if assignment.get("state") == "battle" else -1
	battle_flag = UIIcons.team_banner(battle_team, 32) if battle_team >= 0 else null
	var extent := display_size(size.x)
	var id := landmark_id()
	if id != _rendered_id or extent != _rendered_size:
		var tile := UIIcons.texture_at("expedition/" + id, extent) as AtlasTexture
		illustration.texture = tile
		cast_shadow.texture = tile
		_rendered_id = id
		_rendered_size = extent
		if not _hit_atlases.has(extent):
			_hit_atlases[extent] = tile.atlas.get_image()
		hit_image = _hit_atlases[extent]
		var region := tile.region
		var atlas_size := tile.atlas.get_size()
		var foot_pixel := NATIVE_FOOT * artwork_scale(size.x)
		ink_material.set_shader_parameter("normal_texture", UIIcons.landmark_normals(extent))
		ink_material.set_shader_parameter("local_foot", foot_pixel)
		ink_material.set_shader_parameter("atlas_rect", Vector4(region.position.x / atlas_size.x, region.position.y / atlas_size.y, region.size.x / atlas_size.x, region.size.y / atlas_size.y))
	art_rect = Rect2((size.x - extent) * .5, 0, extent, extent)
	illustration.position = Vector2(art_rect.position.x, art_rect.position.y - roundf(emphasis * 3.0))
	illustration.size = art_rect.size
	ink_material.set_shader_parameter("locked",1.0 if disabled else 0.0)
	ink_material.set_shader_parameter("selected",1.0 if selected else 0.0)
	cast_shadow.position = art_rect.position
	cast_shadow.size = art_rect.size
	shadow_material.set_shader_parameter("ground_y", NATIVE_FOOT.y * artwork_scale(size.x))
	shadow_material.set_shader_parameter("extent", extent)
	shadow_material.set_shader_parameter("opacity", .16 if disabled else .40)
	shadow_material.set_shader_parameter("world_foot",Vector2(world_x,world_y))
	ink_material.set_shader_parameter("world_foot",Vector2(world_x,world_y))
	ink_material.set_shader_parameter("world_x", world_x)
	ink_material.set_shader_parameter("foliage", landmark_id() == "expedition_duel")
	_sync_feedback()
	queue_redraw()
	if stamp_overlay != null:
		stamp_overlay.queue_redraw()
func set_environment_time(value: float) -> void:
	environment_clock = value
	ink_material.set_shader_parameter("clock_seconds", value)
	queue_redraw()
	if stamp_overlay != null:
		stamp_overlay.queue_redraw()

func set_motion_enabled(value: bool) -> void:
	if motion_enabled == value:return
	motion_enabled = value
	feedback_target = -1.0
	_sync_feedback()

func _sync_feedback() -> void:
	var active := not disabled and is_visible_in_tree()
	var kb_foc := has_focus() and UI.is_keyboard_focus_visible()
	var target := 1.0 if active and (is_hovered() or kb_foc) else .55 if active and selected else 0.0
	if not motion_enabled or not is_visible_in_tree():
		if feedback_tween != null:feedback_tween.kill()
		if press_tween != null:press_tween.kill()
		feedback_target = target
		emphasis = target
		press_amount = 0.0
		return
	if is_equal_approx(target, feedback_target):return
	feedback_target = target
	if feedback_tween != null:feedback_tween.kill()
	feedback_tween = TweenSlots.restart_tween(self, &"feedback_tween").set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	feedback_tween.tween_property(self, "emphasis", target, .16)

func _begin_press() -> void:
	interaction_held = true
	if not motion_enabled or disabled:return
	if press_tween != null:press_tween.kill()
	press_amount = 1.0
	press_tween = TweenSlots.restart_tween(self, &"press_tween")
	press_tween.tween_property(self, "press_amount", 0.0, .24)

func seal_color() -> Color:
	if disabled:return Color("929080")
	return Color("493f31") if selected else Color("686656")

func caption_position() -> Vector2:
	var lift := sin(environment_clock * 1.4 + world_x * .003) * .5 if motion_enabled else 0.0
	return Vector2(0, foot().y + 18.0 - emphasis * 1.5 + lift)

func _draw_floating_caption(active: bool) -> void:
	var font: Font = UI.Typography.HEADING
	var title := str(entry.get("label", ""))
	var is_duel := landmark_kind() == "duel"
	var cleared := bool(entry.get("cleared", false)) and not disabled
	var font_size := 13 if active else 12
	var text_w := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var seal_pad := 11.0 if cleared else 0.0
	var pad_x := 8.0 if active else 7.0
	var pill_w := roundf(text_w + seal_pad + pad_x * 2.0)
	var pill_h := 20.0 if active else 18.0
	var baseline_y := roundf(caption_position().y)
	var pill_x := roundf((size.x - pill_w) * 0.5)
	var pill_y := roundf(baseline_y - pill_h + 4.0)
	var dark_bg := region_night >= 0.48

	# Frameless miniature washi / lacquer nameplate pill (zero wireframe border)
	# with soft AO shadow so every stage label reads effortlessly over any terrain.
	var bg: Color
	var ink: Color
	var is_volcanic := region_index in [8, 9]
	var is_fungal := region_index == 4
	if dark_bg:
		if is_volcanic:
			bg = Color("362620", 0.94) if active else (Color("291d19", 0.88) if not disabled else Color("211815", 0.72))
		elif is_fungal:
			bg = Color("1f3836", 0.94) if active else (Color("172b2a", 0.88) if not disabled else Color("142322", 0.72))
		else:
			bg = Color("24304a", 0.94) if active else (Color("1a2336", 0.86) if not disabled else Color("171f2e", 0.70))
		ink = Color("ffd97d") if (is_duel or selected) else (Color("fff6e0") if active else (Color("e8dfd0") if not disabled else Color("8e97aa")))
	else:
		bg = Color("fbf6e8", 0.96) if active else (Color("f5eee0", 0.90) if not disabled else Color("e9e2d2", 0.78))
		ink = Color("992b1e") if (is_duel and active) else (Color("241a12") if active else (Color("6e2b1f") if is_duel else (Color("35291f") if not disabled else Color("776e60"))))

	if battle_team >= 0:
		bg = Color("fbf4e3")
		ink = ExpeditionMapChrome.team_banner_color(battle_team)

	# Soft layered AO drop shadow + crisp chamfered-corner pixel slip (no outer line stroke)
	draw_rect(Rect2(pill_x + 1.0, pill_y + 2.0, pill_w, pill_h), Color(0.06, 0.05, 0.06, 0.30 if dark_bg else 0.18))
	draw_rect(Rect2(pill_x + 1.0, pill_y, pill_w - 2.0, pill_h), bg)
	draw_rect(Rect2(pill_x, pill_y + 1.0, pill_w, pill_h - 2.0), bg)
	# Subtle top paper highlight / selected accent brow
	if selected:
		var brow := (Color("f2c668") if dark_bg else Color("b83c28")) if not is_duel else (Color("ffba52") if dark_bg else Color("b42c1e"))
		draw_rect(Rect2(pill_x + 1.0, pill_y, pill_w - 2.0, 2.0), brow)
	elif is_duel and not disabled:
		draw_rect(Rect2(pill_x + 1.0, pill_y, pill_w - 2.0, 2.0), Color("d99842", 0.85))
	else:
		draw_rect(Rect2(pill_x + 2.0, pill_y, pill_w - 4.0, 1.0), Color(1.0, 0.99, 0.94, 0.14 if dark_bg else 0.72))

	var text_x := roundf(pill_x + pad_x + seal_pad)
	var text_y := roundf(pill_y + pill_h * 0.5 + float(font_size) * 0.36)
	if cleared:
		var seal_center := Vector2(roundf(pill_x + pad_x + 3.0), roundf(pill_y + pill_h * 0.5))
		_draw_caption_cleared_seal(seal_center, bg)
	draw_string(font, Vector2(text_x, text_y), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)

	if has_focus() and UI.is_keyboard_focus_visible():
		var center := Vector2(size.x * .5, pill_y + pill_h + 4.0)
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -2), center + Vector2(2, 0), center + Vector2(0, 2), center + Vector2(-2, 0)]), Color("f2c86c") if dark_bg else Color("a83426"))

func _draw_caption_cleared_seal(center: Vector2, halo: Color) -> void:
	# Minimalist 7x7 pixel-native vermilion round scroll dot (丸朱印) beside the stage name,
	# keeping all 50 miniature pixel landmarks 100% unobstructed and visually airy.
	var cx := roundf(center.x)
	var cy := roundf(center.y)
	# Soft antique-washi halo matching the calligraphy text halo.
	draw_rect(Rect2(cx - 4.0, cy - 2.0, 9.0, 5.0), halo)
	draw_rect(Rect2(cx - 2.0, cy - 4.0, 5.0, 9.0), halo)
	draw_rect(Rect2(cx - 3.0, cy - 3.0, 7.0, 7.0), halo)
	# Subtle 1px drop shadow.
	draw_rect(Rect2(cx - 2.0, cy - 1.0, 5.0, 5.0), Color(0.18, 0.12, 0.07, 0.16))
	# Crisp 7x7 pixel bevelled cinnabar seal.
	var cinnabar := Color("b43726", 0.94)
	draw_rect(Rect2(cx - 3.0, cy - 1.0, 7.0, 3.0), cinnabar)
	draw_rect(Rect2(cx - 1.0, cy - 3.0, 3.0, 7.0), cinnabar)
	draw_rect(Rect2(cx - 2.0, cy - 2.0, 5.0, 5.0), cinnabar)
	# Deeper lacquer rim along lower-right edge + tiny carved antique-ivory core dot.
	var deep := Color("8d2719", 0.88)
	draw_rect(Rect2(cx - 1.0, cy + 2.0, 3.0, 1.0), deep)
	draw_rect(Rect2(cx + 2.0, cy - 1.0, 1.0, 3.0), deep)
	draw_rect(Rect2(cx, cy, 1.0, 1.0), Color("f6ead0", 0.92))


func _draw_hemp_seal_on(canvas: CanvasItem, at: Vector2, width: float) -> void:
	# Crossed hemp-cord lashing + small dark-iron wax tag sealing a locked wooden shogi piece.
	var half := roundf(width * 0.30)
	var cy := roundf(at.y - 24.0)
	var rope := Color("bfa77e", 0.90)
	var rope_dark := Color("4f3e2b", 0.92)
	canvas.draw_line(Vector2(at.x - half, cy - 9.0), Vector2(at.x + half, cy + 7.0), rope_dark, 3.0)
	canvas.draw_line(Vector2(at.x - half, cy - 9.0), Vector2(at.x + half, cy + 7.0), rope, 1.4)
	canvas.draw_line(Vector2(at.x + half, cy - 9.0), Vector2(at.x - half, cy + 7.0), rope_dark, 3.0)
	canvas.draw_line(Vector2(at.x + half, cy - 9.0), Vector2(at.x - half, cy + 7.0), rope, 1.4)
	canvas.draw_rect(Rect2(at.x - 4.0, cy - 5.0, 8.0, 9.0), Color("3c3026"))
	canvas.draw_rect(Rect2(at.x - 3.0, cy - 4.0, 6.0, 7.0), Color("6e5d4a"))
	canvas.draw_rect(Rect2(at.x - 1.0, cy - 2.0, 2.0, 3.0), Color("d9c294"))

func _artwork_top_local_y() -> float:
	var lid := "%s/%d" % [_rendered_id, _rendered_size]
	if not top_y_cache.has(lid):
		var best_y := roundi(48 * artwork_scale(size.x))
		if hit_image != null:
			var reg: Rect2 = illustration.texture.region
			var rx := int(reg.position.x)
			var ry := int(reg.position.y)
			var found := false
			for py in range(int(reg.size.y)):
				for px in range(int(reg.size.x)):
					if hit_image.get_pixel(rx + px, ry + py).a > 0.25:
						best_y = py
						found = true
						break
				if found:
					break
		top_y_cache[lid] = best_y
	return art_rect.position.y + float(top_y_cache[lid]) - roundf(emphasis * 3.0)

func _draw_stamp_overlay() -> void:
	if illustration == null or stamp_overlay == null:
		return
	var at := foot()
	var scale := artwork_scale(size.x)
	var contact_width := CELL_SIZE * scale * 0.64
	var bob := sin(environment_clock * 2.6 + world_x * 0.01) * 1.5 if motion_enabled else 0.0
	var dark_bg := region_night >= 0.48
	var top_y := _artwork_top_local_y()
	if battle_flag != null:
		var opacity := 0.75 + 0.25 * cos(environment_clock * PI) if motion_enabled else 1.0
		var bounds := Rect2(Vector2(at.x - 16, top_y - 34).round(), Vector2(32, 32))
		stamp_overlay.draw_texture_rect(battle_flag, bounds, false, Color(1, 1, 1, opacity))
		return
	if selected and not disabled:
		# Clean breathing pixel-art downward pointer chevron hugging neatly above this landmark's roof
		var px := roundf(at.x)
		var py := roundf(maxf(2.0, top_y - 12.0) + bob)
		var rim := Color("1f1812", 0.85) if not dark_bg else Color("0d1322", 0.90)
		var fill := Color("c43b29") if not dark_bg else Color("f6c85e")
		var hi := Color("ffe6a0")
		stamp_overlay.draw_rect(Rect2(px - 5.0, py - 1.0, 11.0, 3.0), rim)
		stamp_overlay.draw_rect(Rect2(px - 3.0, py + 2.0, 7.0, 2.0), rim)
		stamp_overlay.draw_rect(Rect2(px - 1.0, py + 4.0, 3.0, 2.0), rim)
		stamp_overlay.draw_rect(Rect2(px - 4.0, py, 9.0, 2.0), fill)
		stamp_overlay.draw_rect(Rect2(px - 2.0, py + 2.0, 5.0, 2.0), fill)
		stamp_overlay.draw_rect(Rect2(px, py + 4.0, 1.0, 1.0), fill)
		stamp_overlay.draw_rect(Rect2(px - 3.0, py, 7.0, 1.0), hi)
	elif landmark_kind() == "duel" and not disabled:
		# Subtle carved gold duel-boss crown emblem above boss landmarks
		var cx := roundf(at.x)
		var cy := roundf(maxf(4.0, top_y - 9.0))
		_draw_duel_crest_on(stamp_overlay, Vector2(cx, cy))
	if frontier and not disabled and not bool(entry.get("cleared", false)):
		# Planted fluttering vermilion campaign flag beside the active frontier landmark
		var flag_x := roundf(at.x + contact_width * 0.46)
		var flag_y := roundf(at.y - 56.0 + bob * 0.8)
		stamp_overlay.draw_rect(Rect2(flag_x, flag_y, 2, 24), Color("3c2b1d"))
		stamp_overlay.draw_rect(Rect2(flag_x - 1, flag_y - 2, 4, 2), Color("f2cf7e"))
		stamp_overlay.draw_colored_polygon(PackedVector2Array([
			Vector2(flag_x + 2, flag_y),
			Vector2(flag_x + 16, flag_y + 4),
			Vector2(flag_x + 2, flag_y + 11)
		]), Color("c43a28"))
		stamp_overlay.draw_rect(Rect2(flag_x + 2, flag_y + 3, 6, 2), Color("f7d990"))
	if not bool(entry.get("available", false)):
		_draw_hemp_seal_on(stamp_overlay, at, contact_width)

func _draw_duel_crest_on(canvas: CanvasItem, center: Vector2) -> void:
	var ink := Color("2e231b")
	var gold := Color("f0cb75") if not disabled else Color("b4ad99")
	canvas.draw_rect(Rect2(center + Vector2(-4, 2), Vector2(9, 3)), ink)
	canvas.draw_rect(Rect2(center + Vector2(-3, 3), Vector2(7, 1)), gold)
	for dx in [-3, 0, 3]:
		var tip_h := 3 if dx == 0 else 2
		canvas.draw_rect(Rect2(center + Vector2(dx - 1, -tip_h + 1), Vector2(3, tip_h + 1)), ink)
		canvas.draw_rect(Rect2(center + Vector2(dx, -tip_h + 2), Vector2(1, tip_h)), gold)

func _draw_ground_seat(at: Vector2, width: float, active: bool) -> void:
	var is_duel := landmark_kind() == "duel"
	var half_w := roundf(width * (0.64 if is_duel else 0.58))
	var base_y := roundf(at.y)
	var dark_bg := region_night >= 0.48
	# Grounded 2-layer soft earth AO shadow beneath the stone stage dais
	var sh_a := 0.42 if dark_bg else (0.20 if disabled else 0.34)
	draw_rect(Rect2(at.x - half_w - 6.0, base_y + 1.0, (half_w + 6.0) * 2.0, 6.0), Color(0.05, 0.04, 0.05, sh_a * 0.65))
	draw_rect(Rect2(at.x - half_w - 3.0, base_y + 2.0, (half_w + 3.0) * 2.0, 5.0), Color(0.04, 0.03, 0.04, sh_a))

	# Carved pixel-stepped stone/timber stage dais so every stage reads unmistakably as a map monument
	var dais_top: Color
	var dais_side: Color
	var dais_hi: Color
	var is_volcanic := region_index in [8, 9]
	var is_fungal := region_index == 4
	if dark_bg:
		if is_volcanic:
			dais_top = Color("6b4f42") if not disabled else Color("4a3830")
			dais_side = Color("382620") if not disabled else Color("281c18")
			dais_hi = Color("e09d6b", 0.72) if not disabled else Color("7c6154", 0.42)
		elif is_fungal:
			dais_top = Color("466b68") if not disabled else Color("334c4a")
			dais_side = Color("213837") if not disabled else Color("192a29")
			dais_hi = Color("86d4c4", 0.72) if not disabled else Color("587a76", 0.42)
		else:
			dais_top = Color("556480") if not disabled else Color("3a4459")
			dais_side = Color("2a3448") if not disabled else Color("202838")
			dais_hi = Color("9ab0d4", 0.72) if not disabled else Color("63718a", 0.42)
	else:
		dais_top = Color("e8dec6") if not disabled else Color("cfc7b4")
		dais_side = Color("9e8f76") if not disabled else Color("8b8270")
		dais_hi = Color("fdf8eb", 0.90) if not disabled else Color("e5decb", 0.55)
	if is_duel and not disabled:
		dais_side = Color("8c3224") if not dark_bg else Color("7c3226")
		dais_hi = Color("f2c66d", 0.88)

	# Lower dais step (wide)
	draw_rect(Rect2(at.x - half_w - 2.0, base_y - 1.0, (half_w + 2.0) * 2.0, 5.0), dais_side)
	draw_rect(Rect2(at.x - half_w - 1.0, base_y - 2.0, (half_w + 1.0) * 2.0, 3.0), dais_top)
	# Upper dais bevel highlight
	draw_rect(Rect2(at.x - half_w + 2.0, base_y - 2.0, (half_w - 2.0) * 2.0, 1.0), dais_hi)

	# Selection / Hover / Duel glow halo hugging the dais
	if selected:
		var glow_w := half_w + 6.0
		var ring_col := Color("f5c85c", 0.42) if dark_bg else Color("c43e2a", 0.34)
		var bar_col := Color("ffe084", 0.96) if dark_bg else Color("c43a28", 0.92)
		draw_rect(Rect2(at.x - glow_w, base_y - 3.0, glow_w * 2.0, 8.0), ring_col)
		draw_rect(Rect2(at.x - half_w, base_y + 2.0, half_w * 2.0, 2.0), bar_col)
		draw_rect(Rect2(at.x - half_w + 6.0, base_y + 2.0, (half_w - 6.0) * 2.0, 1.0), Color("fff4c8", 0.92))
	elif active and not disabled:
		var hover_w := half_w + 4.0
		draw_rect(Rect2(at.x - hover_w, base_y - 2.0, hover_w * 2.0, 6.0), Color("f2cc78", 0.36 if dark_bg else 0.28))
		draw_rect(Rect2(at.x - half_w + 3.0, base_y + 2.0, (half_w - 3.0) * 2.0, 1.5), Color("f5cd6e", 0.90))

func _draw() -> void:
	if illustration==null:return
	var at := foot()
	var scale := artwork_scale(size.x)
	var contact_width:=CELL_SIZE*scale*.64
	var active := selected or (not disabled and (is_hovered() or (has_focus() and UI.is_keyboard_focus_visible())))
	if frontier and not disabled and not bool(entry.get("cleared", false)):
		var pulse := 0.18 + (0.12 * (0.5 + 0.5 * sin(environment_clock * 3.0)) if motion_enabled else 0.06)
		draw_rect(Rect2(at - Vector2(contact_width * .62, 2), Vector2(contact_width * 1.24, 5)), Color(.92, .68, .34, pulse))
	_draw_ground_seat(at, contact_width, active)
	_draw_floating_caption(active)


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_hit_atlases.clear()
	top_y_cache.clear()
	definitions.clear()
	stage_landmarks.clear()
	regional_landmarks.clear()
