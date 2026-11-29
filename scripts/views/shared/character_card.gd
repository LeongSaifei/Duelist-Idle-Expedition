extends Button
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## Input stays on the fixed button; its independent paper surface lifts above it.
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const Typography = preload("res://scripts/views/shared/typography.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
const PixelActor = preload("res://scripts/views/shared/pixel_actor.gd")
const STOCK = preload("res://assets/ui/materials/floating_card_stock.gdshader")
const SHADOW = preload("res://assets/ui/materials/floating_card_shadow.gdshader")
const COVER_ASPECT := 3.0 / 4.0
var surface := Control.new()
var paper := Panel.new()
var shadow := ColorRect.new()
var cover := preload("res://scripts/views/shared/character_card_cover.gd").new()
var member_id := ""
var cover_id := ""
var owned := false
var drag_preview_size := Vector2(64, 80)
var recall_target: Control
var preview := PixelActor.new()
var caption := Label.new()
var status := Label.new()
var compact_layout := false
var selection_mark := ColorRect.new()
var level_badge := preload("res://scripts/views/shared/level_badge.gd").new()
var stock_material := ShaderMaterial.new()
var art_material := ShaderMaterial.new()
var shadow_material := ShaderMaterial.new()
var motion_enabled := true
var state_tween: Tween
var last_active := -1
var pointer := Vector2.ZERO:
	set(value):
		pointer = value
		_apply_surface()
var elevation := 0.0:
	set(value):
		elevation = value
		_apply_surface()

func _init() -> void:
	custom_minimum_size = Vector2(64, 94)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	toggle_mode = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("ui_custom_feedback",true)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stock_material.shader = STOCK
	art_material.shader = STOCK
	art_material.set_shader_parameter("paper_strength",0.24)
	shadow_material.shader = SHADOW
	shadow.material = shadow_material
	paper.material = stock_material
	cover.material = art_material
	add_child(shadow)
	add_child(surface)
	surface.add_child(paper)
	selection_mark.color = Color("8c553e")
	selection_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_mark.hide()
	surface.add_child(selection_mark)
	cover.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.clip_contents = true
	surface.add_child(cover)
	surface.add_child(preview)
	for label in [caption, status]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		Typography.apply(label, &"caption")
		surface.add_child(label)
	surface.add_child(level_badge)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	status.minimum_size_changed.connect(_arrange)
	caption.minimum_size_changed.connect(_arrange)
	apply_codex_skin()
	resized.connect(_arrange)
	set_process(false)

func _ready() -> void:
	for event in [mouse_entered,mouse_exited,focus_entered,focus_exited]:
		event.connect(_sync_state)
	toggled.connect(func(_pressed): _sync_state())
	draw.connect(_sync_state)
	visibility_changed.connect(_sync_state)
	_arrange()
	_sync_state()

func set_status(value: String) -> void:
	status.text = value
	# Content refresh must not depend on a font's minimum-size change.
	_arrange()

func set_compact_layout(value: bool) -> void:
	if compact_layout == value:return
	compact_layout = value
	_arrange()

func _arrange() -> void:
	surface.size = size
	surface.pivot_offset = size*0.5
	var body := Rect2(Vector2(4,6),(size-Vector2(8,8)).max(Vector2.ONE))
	paper.position = body.position
	paper.size = body.size
	shadow.position = body.position-Vector2(12,12)
	shadow.size = body.size+Vector2(24,24)
	stock_material.set_shader_parameter("extent",body.size)
	shadow_material.set_shader_parameter("card_size",body.size)
	var top := 24.0 if not status.text.is_empty() else 9.0
	var art_width := maxf(1.0, minf(size.x-12, (size.y-top-21)*COVER_ASPECT))
	preview.position = Vector2(6,top)
	preview.size = Vector2(size.x-12,size.y-top-21).max(Vector2.ONE)
	preview.arrange()
	cover.position = Vector2((size.x-art_width)*0.5,top)
	cover.size = Vector2(art_width,art_width/COVER_ASPECT)
	cover.modulate = preview.modulate
	art_material.set_shader_parameter("extent",cover.size)
	caption.position = Vector2(5,size.y-20)
	caption.size = Vector2(size.x-10,17)
	var caption_font: Font=caption.get_theme_font("font")
	var caption_size:=12
	while caption_size>10 and caption_font.get_string_size(caption.text,HORIZONTAL_ALIGNMENT_LEFT,-1,caption_size).x>caption.size.x:
		caption_size-=1
	if caption.get_theme_font_size("font_size")!=caption_size:caption.add_theme_font_size_override("font_size",caption_size)
	level_badge.visible = status.text.begins_with(CopyFormat.LEVEL_PREFIX)
	status.visible = not level_badge.visible
	if level_badge.visible:
		var pieces := CopyFormat.split_meta(status.text.trim_prefix(CopyFormat.LEVEL_PREFIX), true, 1)
		level_badge.set_ink(status.get_theme_color("font_color"))
		level_badge.set_level(int(pieces[0]), pieces[1] if pieces.size() > 1 else "")
		level_badge.position = Vector2(7, 6)
		level_badge.size = Vector2(size.x - 14, 18)
	status.position = Vector2(7,8)
	status.size = Vector2(size.x-14,15)
	var status_size:=12
	while status_size>10 and status.get_theme_font("font").get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status_size).x>status.size.x:status_size-=1
	if status.get_theme_font_size("font_size")!=status_size:status.add_theme_font_size_override("font_size",status_size)
	if compact_layout:
		cover.position = Vector2(7, 6)
		cover.size = Vector2(26,34)
		preview.position = cover.position
		preview.size = cover.size
		caption.position = Vector2(40,22)
		caption.size = Vector2(maxf(1,size.x-46),18)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		caption.add_theme_font_size_override("font_size",12)
		status.position = Vector2(40,4)
		status.size = Vector2(maxf(1,size.x-46),18)
		level_badge.position = status.position
		level_badge.size = status.size
	else:
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_material.set_shader_parameter("extent",cover.size)
	selection_mark.position = body.position
	selection_mark.size = Vector2(2,body.size.y)
	_apply_surface()

func apply_codex_skin() -> void:
	status.add_theme_constant_override("outline_size",0)
	caption.add_theme_color_override("font_color",Color("493f31"))
	status.add_theme_color_override("font_color",Color("75644b"))
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var stock := UI.flat_box({
		"bg_color": Color("eee6d2"),
		"corner_radius_top_left": 2,
		"corner_radius_top_right": 2,
		"corner_radius_bottom_left": 2,
		"corner_radius_bottom_right": 2,
		"anti_aliasing": true,
	})
	paper.add_theme_stylebox_override("panel",stock)

func _sync_state() -> void:
	selection_mark.visible = button_pressed
	var hover := is_hovered() and is_visible_in_tree()
	var kb_foc := has_focus() and UI.is_keyboard_focus_visible()
	var active := not disabled and (button_pressed or hover or kb_foc)
	set_process(motion_enabled and hover and not disabled)
	var key := (1 if button_pressed else 0) + (2 if hover else 0) + (4 if kb_foc else 0) + (8 if disabled else 0)
	if key == last_active:
		return
	last_active = key
	if state_tween != null:
		state_tween.kill()
	var target := (0.6 if button_pressed else 0.35) if active else 0.0
	if motion_enabled and is_visible_in_tree():
		state_tween = TweenSlots.restart_tween(self, &"state_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		state_tween.tween_property(self,"elevation",target,0.18)
		if not hover or disabled:
			state_tween.parallel().tween_property(self,"pointer",Vector2.ZERO,0.18)
	else:
		elevation = target
		pointer = Vector2.ZERO

func _process(delta: float) -> void:
	var target := ((get_local_mouse_position()/size.max(Vector2.ONE))-Vector2(0.5,0.5))*2.0
	pointer = pointer.lerp(target.clamp(Vector2(-1,-1),Vector2.ONE),1.0-exp(-delta*16.0))

func _apply_surface() -> void:
	# A small visual-only foreshortening; root input geometry never moves.
	surface.position = Vector2(0,-3.5*elevation)
	surface.scale = Vector2(1.0+0.012*elevation-absf(pointer.x)*0.006,1.0+0.012*elevation-absf(pointer.y)*0.008)
	surface.rotation = deg_to_rad(pointer.x*1.15) if motion_enabled else 0.0
	for mat in [stock_material,art_material]:
		mat.set_shader_parameter("elevation",elevation)
		mat.set_shader_parameter("light_pointer",pointer)
	shadow_material.set_shader_parameter("elevation",elevation)

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	preview.set_motion_enabled(enabled)
	for mat in [stock_material,art_material]:
		mat.set_shader_parameter("motion_enabled",1.0 if enabled else 0.0)
	last_active = -1
	_sync_state()

func set_cover(_id: String) -> bool:
	cover.texture = null
	cover.hide()
	cover_id = ""
	preview.show()
	return false

func _get_drag_data(_position: Vector2) -> Variant:
	if disabled or not owned or member_id.is_empty():
		return null
	if recall_target != null and not bool(recall_target.get("roster_drag_enabled")):
		return null
	var image := TextureRect.new()
	if cover.texture != null:
		image.texture = cover.texture
	elif preview.actor.sprite_frames != null and preview.actor.sprite_frames.has_animation(preview.actor.animation):
		image.texture = preview.actor.sprite_frames.get_frame_texture(preview.actor.animation, preview.actor.frame)
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = drag_preview_size
	set_drag_preview(image)
	return {"kind":"roster_member","id":member_id,"visual":cover_id if not cover_id.is_empty() else preview.visual_id,"source":"roster"}

func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	return recall_target != null and recall_target.can_recall(data)
func _drop_data(_position: Vector2, data: Variant) -> void:
	if _can_drop_data(_position,data):
		recall_target.recall_requested.emit(str(data.id))

func _exit_tree() -> void:
	if state_tween != null:
		state_tween.kill()
