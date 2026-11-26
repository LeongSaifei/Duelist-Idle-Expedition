extends Button
## A landmark is the button. Its footprint never moves with hover or animation.
const ATLAS=preload("res://assets/ui/icons/frames/expedition/expedition_landmarks.png")
const INK=preload("res://assets/ui/shaders/expedition_landmark.gdshader")
const SHADOW = preload("res://assets/ui/shaders/expedition_shadow.gdshader")
const NORMAL=preload("res://assets/backgrounds/frames/expedition/layers/landmarks_normal.png")
const UI = preload("res://scripts/views/ui_theme.gd")
const KINDS=["outpost","pass","supply","camp","duel"]
const METADATA := "res://assets/ui/icons/frames/expedition/landmarks.json"
const CELL_SIZE := 192.0
const NATIVE_FOOT := Vector2(96, 176)
signal double_clicked
static var hit_image: Image
static var definitions: Dictionary = {}
static var stage_landmarks: Dictionary = {}
static var regional_landmarks: Dictionary = {}
var entry: Dictionary={}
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
var feedback_tween: Tween
var press_tween: Tween
var feedback_target := -1.0
var emphasis := 0.0:
	set(value):
		emphasis = value
		ink_material.set_shader_parameter("emphasis", value)
		queue_redraw()
var press_amount := 0.0:
	set(value):
		press_amount = value
		ink_material.set_shader_parameter("press_amount", value)
		queue_redraw()
var ink_material:=ShaderMaterial.new()
var art_rect:=Rect2()
var interaction_held:=false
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
	if hit_image == null:
		hit_image = ATLAS.get_image()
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
	ink_material.set_shader_parameter("normal_texture",NORMAL)
	add_child(illustration)
	stamp_overlay = Control.new()
	stamp_overlay.name = "StampOverlay"
	stamp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp_overlay.draw.connect(_draw_stamp_overlay)
	add_child(stamp_overlay)
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:event.connect(refresh_art)
	resized.connect(refresh_art)
	visibility_changed.connect(_sync_feedback)
	refresh_art()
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

static func artwork_scale(width: float) -> float:
	return .5 if width >= 90.0 else 1.0 / 6.0

func foot() -> Vector2:
	return Vector2(size.x * .5, NATIVE_FOOT.y * artwork_scale(size.x))

func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):return false
	if point.y >= foot().y - 1 or hit_image == null or not art_rect.has_point(point):return true
	# Gateways and open tent doors remain part of the destination, while the
	# transparent outside corners still let neighboring landmarks receive input.
	if absf(point.x-size.x*.5)<art_rect.size.x*.24 and point.y>art_rect.size.y*.38:return true
	var region := atlas_region()
	var pixel := (point - art_rect.position) / art_rect.size * region.size
	var texel := Vector2i(region.position + pixel)
	return hit_image.get_pixel(texel.x, texel.y).a > .10

func refresh_art() -> void:
	if illustration==null:return
	var region := atlas_region()
	if not illustration.texture is AtlasTexture or illustration.texture.region!=region:
		var tile:=AtlasTexture.new();tile.atlas=ATLAS;tile.region=region;tile.filter_clip=true
		illustration.texture=tile
		cast_shadow.texture=tile
	var extent := CELL_SIZE * artwork_scale(size.x)
	art_rect = Rect2((size.x - extent) * .5, 0, extent, extent)
	illustration.position=art_rect.position;illustration.size=art_rect.size
	ink_material.set_shader_parameter("locked",1.0 if disabled else 0.0)
	ink_material.set_shader_parameter("selected",1.0 if selected else 0.0)
	cast_shadow.position = art_rect.position
	cast_shadow.size = art_rect.size
	shadow_material.set_shader_parameter("ground_y", NATIVE_FOOT.y * artwork_scale(size.x))
	shadow_material.set_shader_parameter("extent", extent)
	shadow_material.set_shader_parameter("opacity", .16 if disabled else .40)
	shadow_material.set_shader_parameter("world_foot",Vector2(world_x,world_y))
	ink_material.set_shader_parameter("world_foot",Vector2(world_x,world_y))
	ink_material.set_shader_parameter("art_scale",artwork_scale(size.x))
	var atlas_size := ATLAS.get_size()
	ink_material.set_shader_parameter("atlas_rect", Vector4(region.position.x / atlas_size.x, region.position.y / atlas_size.y, region.size.x / atlas_size.x, region.size.y / atlas_size.y))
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
	var target := 1.0 if active and (is_hovered() or has_focus()) else .55 if active and selected else 0.0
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
	feedback_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	feedback_tween.tween_property(self, "emphasis", target, .16)

func _begin_press() -> void:
	interaction_held = true
	if not motion_enabled or disabled:return
	if press_tween != null:press_tween.kill()
	press_amount = 1.0
	press_tween = create_tween()
	press_tween.tween_property(self, "press_amount", 0.0, .24)

func seal_color() -> Color:
	if disabled:return Color("929080")
	return Color("493f31") if selected else Color("686656")

func caption_position() -> Vector2:
	var lift := sin(environment_clock * 1.4 + world_x * .003) * .8 if motion_enabled else 0.0
	return Vector2(0, art_rect.end.y + 13 - emphasis * 2.0 + lift)

func _draw_floating_caption(active: bool) -> void:
	var font: Font = UI.Typography.HEADING
	var title := str(entry.get("label", ""))
	var is_duel := landmark_kind() == "duel"
	var font_size := 15 if active else 12
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := caption_position() + Vector2((size.x - width) * .5, 0)
	# Sumi-ink calligraphy inked directly onto the bright warm washi lower scroll:
	# rich dark espresso/cinnabar letterforms with a soft antique-washi halo for crisp legibility.
	var ink := Color("8b2519") if is_duel and active else (Color("241a12") if active else (Color("6f2b1f") if is_duel else Color("3b2f24")))
	if disabled:
		ink = Color("766e60")
	var halo := Color("f7efda", 0.94 if active else 0.88)
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4 if active else 3, halo)
	draw_string(font, at + Vector2(0, 1.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0.18, 0.12, 0.07, 0.16))
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	if bool(entry.get("cleared", false)) and not disabled:
		var seal_center := Vector2(roundf(at.x - (9.0 if active else 8.0)), roundf(at.y - (5.5 if active else 4.5)))
		_draw_caption_cleared_seal(seal_center, halo)
	if has_focus():
		var center := Vector2(size.x * .5, at.y + 7)
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -2), center + Vector2(2, 0), center + Vector2(0, 2), center + Vector2(-2, 0)]), Color("a83426"))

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

func _draw_stamp_overlay() -> void:
	if illustration == null or stamp_overlay == null:
		return
	var at := foot()
	var scale := artwork_scale(size.x)
	var contact_width := CELL_SIZE * scale * 0.64
	var bob := sin(environment_clock * 2.4 + world_x * 0.01) * 1.2 if motion_enabled else 0.0
	if frontier and not disabled and not bool(entry.get("cleared", false)):
		# Planted fluttering vermilion campaign flag beside the active frontier piece!
		var flag_x := roundf(at.x + contact_width * 0.42)
		var flag_y := roundf(at.y - 54.0 + bob)
		stamp_overlay.draw_rect(Rect2(flag_x, flag_y, 2, 22), Color("3c2b1d"))
		stamp_overlay.draw_rect(Rect2(flag_x - 1, flag_y - 2, 4, 2), Color("f2cf7e"))
		stamp_overlay.draw_colored_polygon(PackedVector2Array([
			Vector2(flag_x + 2, flag_y),
			Vector2(flag_x + 15, flag_y + 4),
			Vector2(flag_x + 2, flag_y + 10)
		]), Color("b83b2a"))
		stamp_overlay.draw_rect(Rect2(flag_x + 2, flag_y + 3, 5, 2), Color("f7d990"))
	if not bool(entry.get("available", false)):
		_draw_hemp_seal_on(stamp_overlay, at, contact_width)

func _draw_duel_crest(center: Vector2) -> void:
	var ink := Color("2e231b")
	var gold := Color("f0cb75") if not disabled else Color("b4ad99")
	draw_rect(Rect2(center + Vector2(-4, 2), Vector2(9, 3)), ink)
	draw_rect(Rect2(center + Vector2(-3, 3), Vector2(7, 1)), gold)
	for dx in [-3, 0, 3]:
		var tip_h := 3 if dx == 0 else 2
		draw_rect(Rect2(center + Vector2(dx - 1, -tip_h + 1), Vector2(3, tip_h + 1)), ink)
		draw_rect(Rect2(center + Vector2(dx, -tip_h + 2), Vector2(1, tip_h)), gold)

func _draw_ground_seat(at: Vector2, width: float, active: bool) -> void:
	var half_w := roundf(width * 0.52)
	var base_y := roundf(at.y)
	# Natural soft layered earth contact shadow hugging the architectural base (no hard rectangular plinth!).
	draw_rect(Rect2(at.x - half_w - 3.0, base_y - 1.0, (half_w + 3.0) * 2.0, 4.0), Color(0.16, 0.12, 0.08, 0.14 if disabled else 0.22))
	draw_rect(Rect2(at.x - half_w + 2.0, base_y, (half_w - 2.0) * 2.0, 2.0), Color(0.12, 0.09, 0.06, 0.18 if disabled else 0.28))
	if selected:
		# Subtle cinnabar-gold ground glow ring beneath the chosen landmark destination.
		var glow_w := half_w + 5.0
		draw_rect(Rect2(at.x - glow_w, base_y - 2.0, glow_w * 2.0, 5.0), Color("b84432", 0.26))
		draw_rect(Rect2(at.x - half_w + 1.0, base_y + 1.0, (half_w - 1.0) * 2.0, 2.0), Color("b84432", 0.85))
		draw_rect(Rect2(at.x - half_w + 5.0, base_y + 1.0, (half_w - 5.0) * 2.0, 1.0), Color("f4d48c", 0.78))
	elif active and not disabled:
		var hover_w := half_w + 3.0
		draw_rect(Rect2(at.x - hover_w, base_y - 1.0, hover_w * 2.0, 4.0), Color("e5be6e", 0.24))
		draw_rect(Rect2(at.x - half_w + 4.0, base_y + 1.0, (half_w - 4.0) * 2.0, 1.5), Color("e5be6e", 0.75))

func _draw() -> void:
	if illustration==null:return
	var at := foot()
	var scale := artwork_scale(size.x)
	var contact_width:=CELL_SIZE*scale*.64
	var active := selected or (not disabled and (is_hovered() or has_focus()))
	if frontier and not disabled and not bool(entry.get("cleared", false)):
		var pulse := 0.18 + (0.12 * (0.5 + 0.5 * sin(environment_clock * 3.0)) if motion_enabled else 0.06)
		draw_rect(Rect2(at - Vector2(contact_width * .62, 2), Vector2(contact_width * 1.24, 5)), Color(.92, .68, .34, pulse))
	_draw_ground_seat(at, contact_width, active)
	_draw_floating_caption(active)
