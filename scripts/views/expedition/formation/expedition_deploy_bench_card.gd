extends Button
## Deployment bench portrait and drag payload.
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Library = preload("res://scripts/views/shared/characters/character_library.gd")
const PixelActor = preload("res://scripts/views/shared/characters/pixel_actor.gd")
const HOVER_OUTLINE = preload("res://assets/expedition/shaders/deploy_bench_outline.gdshader")

## 关卡内底部当前队点将单牌（仅列当前队伍成员：在阵暖光可点选定位/拖移换位，暂撤微沉可点按或拖回上阵）。
signal quick_deploy_requested(hero_id: String)
signal fixed_requested(hero_id: String)
signal locate_requested(hero_id: String)
var hero_id := ""
var class_id := "warrior"
var can_fixed := false
var atk_range := 1.2
var is_deployed := true
var _can_quick_deploy := false
var _stage := Control.new()
var _actor := PixelActor.new()
var _name_tag := Label.new()
var _motion_enabled := true
var _outline: ShaderMaterial

func _init(library: Library, entry: Dictionary, motion: bool) -> void:
	hero_id = str(entry.get("id", ""))
	class_id = str(entry.get("class_id", "warrior"))
	can_fixed = bool(entry.get("can_fixed", false))
	atk_range = float(entry.get("range", 1.2))
	is_deployed = bool(entry.get("deployed", false))
	_can_quick_deploy = bool(entry.get("can_quick_deploy", false))
	_motion_enabled = motion
	var blocked: bool = entry.get("deploy_targets", []).is_empty() and not is_deployed
	custom_minimum_size = Vector2(68, 84)
	focus_mode = Control.FOCUS_NONE
	disabled = blocked
	set_meta("ui_custom_feedback", true)
	mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN if blocked else Control.CURSOR_POINTING_HAND
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]:
		add_theme_stylebox_override(st, empty)

	var vis := str(entry.get("visual", ""))
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.position = Vector2(0, 0)
	_stage.size = Vector2(68, 84)
	_stage.draw.connect(func():
		var s := _stage.size
		var cx := s.x * 0.5
		# 微凹暗胡桃木嵌槽与在阵暖光提灯底晕
		var niche_rect := Rect2(5.0, 56.0, s.x - 10.0, 22.0)
		var niche_col := Color(0.14, 0.09, 0.04, 0.56) if is_deployed else Color(0.09, 0.06, 0.03, 0.34)
		_stage.draw_rect(niche_rect, niche_col)
		var top_rim := Color("dca84e", 0.72) if is_deployed else Color("8f6e49", 0.32 if not blocked else 0.16)
		_stage.draw_rect(Rect2(niche_rect.position.x + 2.0, niche_rect.position.y, niche_rect.size.x - 4.0, 1.5 if is_deployed else 1.0), top_rim)
		if is_hovered() and not blocked:
			var hov_tex := _get_halo_texture("bench_hover", Color("f8df9c"), 0.46, 0.28)
			_stage.draw_texture_rect(hov_tex, Rect2(cx - 32.0, 8.0, 64.0, 56.0), false)
			_stage.draw_rect(Rect2(niche_rect.position.x + 4.0, niche_rect.position.y, niche_rect.size.x - 8.0, 2.0), Color("ffe399", 0.88))
		elif is_deployed:
			var lit_tex := _get_halo_texture("bench_deployed", Color("f5cb78"), 0.26, 0.24)
			_stage.draw_texture_rect(lit_tex, Rect2(cx - 30.0, 9.0, 60.0, 54.0), false)
		else:
			var halo_tex := _get_halo_texture("bench_halo_staged", Color("d8ccb6"), 0.12, 0.22)
			_stage.draw_texture_rect(halo_tex, Rect2(cx - 26.0, 12.0, 52.0, 48.0), false)
		# 在阵朱金圆印微标 / 暂撤古铜虚线微槽（一眼辨识在阵 vs 案台待命，零多余文字）
		if is_deployed:
			_stage.draw_rect(Rect2(cx - 3.0, 54.5, 6.0, 3.0), Color("d69d3c"))
			_stage.draw_rect(Rect2(cx - 2.0, 55.0, 4.0, 1.5), Color("ffebad"))
		elif not blocked:
			for dx in [-14.0, -6.0, 2.0, 10.0]:
				_stage.draw_rect(Rect2(cx + dx, 55.0, 4.0, 1.5), Color("b89868", 0.52))
		# 落在漆案台面上的柔和脚底墨影
		var sh_w := 32.0
		_stage.draw_rect(Rect2((s.x - sh_w) * 0.5, 57.0, sh_w, 3.0), Color(0.05, 0.03, 0.01, 0.52 if is_deployed else 0.28)))
	add_child(_stage)

	# 清晰大像素立绘（在阵全彩精神抖擞，暂撤柔和收敛等待点将）
	_actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actor.position = Vector2(1, 0)
	_actor.size = Vector2(66, 62)
	_actor.focus_idle_camera = true
	_actor.preserve_relative_size = false
	_actor.scale_step = 0.25
	_actor.ground_ratio = 0.94
	_actor.set_visual(library, vis)
	_actor.set_motion_enabled(false)
	_actor.modulate = Color.WHITE if is_deployed else Color(0.84, 0.80, 0.74, 0.78)
	if blocked:
		_actor.actor.material = _blocked_portrait_material()
	else:
		_outline = ShaderMaterial.new()
		_outline.shader = HOVER_OUTLINE
		_outline.set_shader_parameter("pixel_step", minf(2.0, library.pixel_density(vis)))
		_actor.actor.frame_changed.connect(_sync_outline_frame)
	add_child(_actor)

	# 备战席单卡只显示立绘和木栏短名
	var hname := str(entry.get("name", hero_id))
	UI.set_copy(_name_tag, hname)
	_name_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_tag.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_tag.position = Vector2(2, 62)
	_name_tag.size = Vector2(64, 18)
	UI.Typography.apply(_name_tag, &"caption", 11)
	UI.set_ink(_name_tag, Color("f7ecd4") if is_deployed else Color("bfa98b"))
	_name_tag.add_theme_color_override("font_shadow_color", Color(0.06, 0.03, 0.01, 0.76))
	_name_tag.add_theme_constant_override("shadow_offset_x", 0)
	_name_tag.add_theme_constant_override("shadow_offset_y", 1)
	add_child(_name_tag)
	if entry.get("toggle_fixed", false) or entry.get("fixed", false):
		var hold := Button.new()
		hold.disabled = not entry.get("toggle_fixed", false)
		hold.position = Vector2(34, 0)
		hold.size = Vector2(34, 20)
		UI.Typography.apply(hold, &"caption", 11)
		UI.set_copy(hold, GameText.battle_ui("expedition_provider.hold") if entry.get("fixed", false) else GameText.battle_ui("expedition_provider.follow"))
		hold.pressed.connect(func(): fixed_requested.emit(hero_id))
		add_child(hold)

	if not blocked:
		mouse_entered.connect(func():
			_actor.actor.material = _outline
			_actor.modulate = Color.WHITE
			_sync_outline_frame()
			_actor.set_motion_enabled(_motion_enabled)
			_stage.queue_redraw())
		mouse_exited.connect(func():
			_actor.actor.material = null
			_actor.modulate = Color.WHITE if is_deployed else Color(0.84, 0.80, 0.74, 0.78)
			_actor.set_motion_enabled(false)
			_stage.queue_redraw())

func _sync_outline_frame() -> void:
	var sprite := _actor.actor
	if sprite.material != _outline or sprite.sprite_frames == null:
		return
	var frame := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) as AtlasTexture
	var bounds := Vector4(0.0, 0.0, 1.0, 1.0)
	if frame != null and frame.atlas != null:
		var atlas_size := frame.atlas.get_size()
		var start := frame.region.position / atlas_size
		var end := frame.region.end / atlas_size
		bounds = Vector4(start.x, start.y, end.x, end.y)
	_outline.set_shader_parameter("frame_uv", bounds)

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if is_deployed:
			locate_requested.emit(hero_id)
		elif event.double_click and _can_quick_deploy:
			quick_deploy_requested.emit(hero_id)
			accept_event()

func _get_drag_data(_at: Vector2) -> Variant:
	if disabled or hero_id.is_empty():
		return null
	if _actor.actor.sprite_frames != null:
		var tex := _actor.actor.sprite_frames.get_frame_texture(_actor.action, _actor.actor.frame)
		if tex != null:
			var img := TextureRect.new()
			img.texture = tex
			img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			img.custom_minimum_size = Vector2(44, 44)
			set_drag_preview(img)
	return {
		"kind": "bench_hero",
		"hero_id": hero_id,
		"class_id": class_id,
		"can_fixed": can_fixed,
		"range": atk_range,
	}


static var _cache: Dictionary = {}
static var _muted_material: ShaderMaterial


static func _blocked_portrait_material() -> ShaderMaterial:
	if _muted_material == null:
		_muted_material = ShaderMaterial.new()
		_muted_material.shader = HOVER_OUTLINE
		_muted_material.set_shader_parameter("muted", true)
	return _muted_material

static func _get_halo_texture(key: String, rgb: Color, peak_alpha: float, core_stop: float = 0.42) -> GradientTexture2D:
	if _cache.has(key):
		return _cache[key] as GradientTexture2D
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, core_stop, lerpf(core_stop, 1.0, 0.52), 1.0])
	grad.colors = PackedColorArray([
		Color(rgb.r, rgb.g, rgb.b, peak_alpha),
		Color(rgb.r, rgb.g, rgb.b, peak_alpha * 0.86),
		Color(rgb.r, rgb.g, rgb.b, peak_alpha * 0.28),
		Color(rgb.r, rgb.g, rgb.b, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 64
	_cache[key] = tex
	return tex


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_cache.clear()
	_muted_material = null
