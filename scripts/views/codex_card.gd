extends Button
## 极简清净贴裱标本片（Mounted Specimen Plate）：
## 零外描边手工和纸卡托 + 柔化像素栖境画窗 + NEAREST 活态像素主角 + 居中纯名。
## 去除压图大问号、重复「首领」字牌、底部挤占序号与杂乱角饰；未见以沉静暗墨剪影 +「未识」传达神秘感，首领仅以左上极细淡金菱印落款。
const Typography = preload("res://scripts/views/typography.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const PixelActor = preload("res://scripts/views/pixel_actor.gd")
const NpcPortrait = preload("res://scripts/views/camp_npc_portrait.gd")
const Habitat = preload("res://scripts/views/codex_habitat.gd")
const STOCK = preload("res://assets/ui/shaders/floating_card_stock.gdshader")
const SHADOW = preload("res://assets/ui/shaders/floating_card_shadow.gdshader")

const SILHOUETTE_TINT := Color(0.14, 0.12, 0.10, 0.84)
const UPCOMING_TINT := Color(0.76, 0.77, 0.78, 0.92)
const UNRECRUITED_TINT := Color(0.68, 0.71, 0.74, 0.96)
const SEEN_TINT := Color(0.95, 0.93, 0.90, 1.0)
const CN_DIGITS := ["", "壹", "贰", "叁", "肆", "伍", "陆", "柒", "捌", "玖"]

var entry_id := ""
var volume_id := "monsters"
var entry_state := "unseen"
var plate_index := 1
var is_boss_entry := false
var selected_card := false

var shadow := ColorRect.new()
var surface := Control.new()
var paper := Panel.new()
var habitat_rect := TextureRect.new()
var actor := PixelActor.new()
var npc_portrait := NpcPortrait.new()
var plate_craft := Control.new()
var state_tag := PanelContainer.new()
var state_label := Label.new()
var unread_stamp := PanelContainer.new()
var unread_label := Label.new()
var caption := Label.new()
var selected_bar := ColorRect.new()
var focus_frame := Panel.new()

var stock_material := ShaderMaterial.new()
var shadow_material := ShaderMaterial.new()

var motion_enabled := true
var state_tween: Tween
var last_active := -1
var _visual_loaded_id := ""
var _body_rect := Rect2()
var _stage_rect := Rect2()

var pointer := Vector2.ZERO:
	set(value):
		pointer = value
		_apply_surface()

var elevation := 0.0:
	set(value):
		elevation = value
		_apply_surface()


static func format_cn_serial(index: int) -> String:
	var n := clampi(index, 1, 99)
	if n < 10:
		return "零" + CN_DIGITS[n]
	var tens := n / 10
	var ones := n % 10
	if tens == 1:
		return "拾" + CN_DIGITS[ones]
	return CN_DIGITS[tens] + "拾" + CN_DIGITS[ones]


func _init() -> void:
	custom_minimum_size = Vector2(132, 152)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	set_meta("ui_custom_feedback", true)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

	stock_material.shader = STOCK
	shadow_material.shader = SHADOW

	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.material = shadow_material
	add_child(shadow)

	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)

	# 零外描边和纸本体
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.material = stock_material
	var paper_style := StyleBoxFlat.new()
	paper_style.bg_color = UI.PAPER_BASE
	paper_style.set_border_width_all(0)
	paper_style.set_corner_radius_all(3)
	paper_style.anti_aliasing = true
	paper.add_theme_stylebox_override("panel", paper_style)
	surface.add_child(paper)

	# 柔化像素栖境底板（整数网格 NEAREST）
	habitat_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	habitat_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	habitat_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	habitat_rect.stretch_mode = TextureRect.STRETCH_SCALE
	surface.add_child(habitat_rect)

	# 活态像素主角（常态静帧，悬停或选中时轻柔苏醒）
	actor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actor.preserve_relative_size = false
	actor.focus_idle_camera = true
	actor.scale_step = 0.25
	actor.ground_ratio = 0.84
	actor.set_motion_enabled(false)
	surface.add_child(actor)

	npc_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	npc_portrait.pixel_scale = 3.0
	npc_portrait.set_motion_enabled(false)
	npc_portrait.hide()
	surface.add_child(npc_portrait)

	# 极克制纸厚高光、微凹画窗内阴与首领淡金菱印
	plate_craft.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate_craft.draw.connect(_draw_plate_craft)
	surface.add_child(plate_craft)

	# 极简状态小标（仅用于非首领的已遭遇 / 待招募 / 未解锁，极低对比度）
	state_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Typography.apply(state_label, &"caption")
	state_label.add_theme_font_size_override("font_size", 10)
	state_tag.add_child(state_label)
	state_tag.hide()
	surface.add_child(state_tag)

	# 极克制朱泥未读小印
	unread_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp_style := StyleBoxFlat.new()
	stamp_style.bg_color = UI.SEAL
	stamp_style.set_border_width_all(0)
	stamp_style.set_corner_radius_all(2)
	stamp_style.content_margin_left = 4
	stamp_style.content_margin_right = 4
	stamp_style.content_margin_top = 0
	stamp_style.content_margin_bottom = 1
	unread_stamp.add_theme_stylebox_override("panel", stamp_style)
	unread_label.text = "新"
	unread_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Typography.apply(unread_label, &"caption")
	unread_label.add_theme_font_size_override("font_size", 9)
	unread_label.add_theme_color_override("font_color", UI.IVORY)
	unread_stamp.add_child(unread_label)
	unread_stamp.hide()
	surface.add_child(unread_stamp)

	# 底部纯居中名称（未见静默显示「未识」，彻底告别「？？？」「零伍」视觉拥挤）
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	Typography.apply(caption, &"caption")
	caption.add_theme_color_override("font_color", UI.INK)
	surface.add_child(caption)

	selected_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selected_bar.color = UI.SEAL
	selected_bar.hide()
	surface.add_child(selected_bar)

	focus_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var focus_style := StyleBoxFlat.new()
	focus_style.bg_color = Color.TRANSPARENT
	focus_style.border_color = UI.SEAL
	focus_style.set_border_width_all(2)
	focus_style.set_corner_radius_all(3)
	focus_frame.add_theme_stylebox_override("panel", focus_style)
	focus_frame.hide()
	surface.add_child(focus_frame)

	resized.connect(_arrange)
	set_process(false)


func _ready() -> void:
	for event in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		event.connect(_sync_state)
	visibility_changed.connect(_sync_state)
	_arrange()
	_sync_state()


func configure(library: RefCounted, id: String, volume: String, title_text: String, state: String, is_boss: bool, unread: bool, tip: String, serial_num := 1, tag_override := "") -> void:
	entry_id = id
	volume_id = volume
	entry_state = state
	is_boss_entry = is_boss
	plate_index = maxi(1, serial_num)
	var is_neighbor := volume == "neighbors"
	var group := id.get_slice("/", 1) if not is_neighbor else "Town"
	var is_upcoming := state == "upcoming"
	var masked := state == "unseen" or (is_neighbor and is_upcoming)
	var is_human := volume == "humans" or is_neighbor

	habitat_rect.texture = Habitat.card_texture(group, is_human, masked, is_upcoming)
	if is_neighbor:
		actor.hide()
		npc_portrait.show()
		npc_portrait.configure(id, masked)
		_visual_loaded_id = ""
	else:
		npc_portrait.hide()
		actor.show()
		if _visual_loaded_id != id and library != null:
			actor.set_visual(library, id)
			_visual_loaded_id = id

	caption.text = "未识" if masked else title_text
	caption.add_theme_color_override("font_color", UI.FAINT if masked else (UI.MUTED if is_upcoming else UI.INK))
	unread_stamp.visible = unread and not masked
	tooltip_text = tip

	match state:
		"unseen":
			actor.modulate = SILHOUETTE_TINT
			_clear_tag()
		"seen":
			actor.modulate = SEEN_TINT
			if is_boss:
				_clear_tag()
			else:
				_set_tag("已遇", "e7dec9", "736552")
		"defeated":
			actor.modulate = Color.WHITE
			_clear_tag()
		"recruited":
			actor.modulate = Color.WHITE
			if not tag_override.is_empty():
				_set_tag(tag_override, "efe0b8", "7e4f1d")
			else:
				_clear_tag()
		"unrecruited":
			actor.modulate = UNRECRUITED_TINT
			_set_tag("待募", "e8e0cd", "766a58")
		"locked":
			actor.modulate = UNRECRUITED_TINT
			_set_tag("未启", "e5decd", "7d7160")
		_:
			actor.modulate = UPCOMING_TINT
			if not tag_override.is_empty():
				_set_tag(tag_override, "e5dcc7", "6a5c49")
			else:
				_clear_tag()

	_sync_actor_motion()
	plate_craft.queue_redraw()
	_arrange()


func set_selected(value: bool) -> void:
	if selected_card == value:
		return
	selected_card = value
	selected_bar.visible = value
	var style: StyleBoxFlat = paper.get_theme_stylebox("panel")
	if style != null:
		style.bg_color = UI.PAPER_RAISED if value else UI.PAPER_BASE
	last_active = -1
	plate_craft.queue_redraw()
	_sync_state()


func _draw_plate_craft() -> void:
	if _body_rect.size.x < 24.0 or _stage_rect.size.x < 16.0:
		return
	var b := _body_rect
	var s := _stage_rect

	# 1. 和纸卡托顶部 1px 暖受光 + 底部 2px 纸厚微暗
	plate_craft.draw_rect(Rect2(b.position.x + 2.0, b.position.y, b.size.x - 4.0, 1.0), Color(1.0, 0.99, 0.95, 0.76))
	plate_craft.draw_rect(Rect2(b.position.x + 2.0, b.end.y - 2.0, b.size.x - 4.0, 2.0), Color(0.24, 0.18, 0.12, 0.12))

	# 2. 画窗极柔和微凹内阴
	plate_craft.draw_rect(Rect2(s.position.x, s.position.y, s.size.x, 1.5), Color(0.18, 0.13, 0.08, 0.12))
	plate_craft.draw_rect(Rect2(s.position.x, s.end.y - 1.0, s.size.x, 1.0), Color(1.0, 0.98, 0.93, 0.44))

	# 3. 区域首领：仅在画窗左上角点一枚极克制的淡金菱印（替代 10 次重复的「首领」字牌）
	if is_boss_entry:
		var c := s.position + Vector2(9.0, 9.0)
		var r := 4.0
		var gold := Color("c49642", 0.88) if entry_state != "unseen" else Color("9e8554", 0.65)
		plate_craft.draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -r), c + Vector2(r, 0.0), c + Vector2(0.0, r), c + Vector2(-r, 0.0)
		]), gold)
		plate_craft.draw_rect(Rect2(c - Vector2(1.0, 1.5), Vector2(1.5, 1.5)), Color(1.0, 0.96, 0.82, 0.72))


func _clear_tag() -> void:
	state_label.text = ""
	state_tag.hide()


func _set_tag(text: String, bg: String, fg: String) -> void:
	state_label.text = text
	state_label.add_theme_color_override("font_color", Color(fg))
	var style := StyleBoxFlat.new()
	style.bg_color = Color(bg, 0.88)
	style.set_border_width_all(0)
	style.set_corner_radius_all(2)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 0
	style.content_margin_bottom = 1
	state_tag.add_theme_stylebox_override("panel", style)
	state_tag.visible = not text.is_empty()


func _sync_actor_motion() -> void:
	var live := motion_enabled and entry_state != "unseen" and not (volume_id == "neighbors" and entry_state == "upcoming") and is_visible_in_tree() and (is_hovered() or has_focus() or selected_card)
	actor.set_motion_enabled(live and volume_id != "neighbors")
	npc_portrait.set_motion_enabled(live and volume_id == "neighbors")


func _arrange() -> void:
	if size.x <= 1.0 or size.y <= 1.0:
		return
	surface.size = size
	surface.pivot_offset = size * 0.5
	var body := Rect2(Vector2(4, 4), (size - Vector2(8, 8)).max(Vector2.ONE))
	_body_rect = body
	paper.position = body.position
	paper.size = body.size
	plate_craft.position = Vector2.ZERO
	plate_craft.size = size
	selected_bar.position = Vector2(body.position.x + 16, body.end.y - 2.5)
	selected_bar.size = Vector2(maxf(1.0, body.size.x - 32.0), 2.5)
	focus_frame.position = body.position
	focus_frame.size = body.size
	shadow.position = body.position - Vector2(12, 12)
	shadow.size = body.size + Vector2(24, 24)
	stock_material.set_shader_parameter("extent", body.size)
	shadow_material.set_shader_parameter("card_size", body.size)

	var caption_height := 25.0
	var pad := 6.0
	var stage_rect := Rect2(
		body.position + Vector2(pad, pad),
		Vector2(maxf(1.0, body.size.x - pad * 2.0), maxf(1.0, body.size.y - pad * 2.0 - caption_height))
	)
	_stage_rect = stage_rect
	habitat_rect.position = stage_rect.position
	habitat_rect.size = stage_rect.size
	actor.position = stage_rect.position
	actor.size = stage_rect.size
	actor.arrange()
	npc_portrait.position = stage_rect.position
	npc_portrait.size = stage_rect.size

	var tag_size := state_tag.get_combined_minimum_size()
	state_tag.position = stage_rect.position + Vector2(4, 4)
	state_tag.size = tag_size

	var stamp_size := unread_stamp.get_combined_minimum_size()
	unread_stamp.position = Vector2(stage_rect.end.x - stamp_size.x - 4, stage_rect.position.y + 4)
	unread_stamp.size = stamp_size

	caption.position = Vector2(body.position.x + 6, body.end.y - caption_height - 1)
	caption.size = Vector2(maxf(1.0, body.size.x - 12), caption_height)
	var font: Font = caption.get_theme_font("font")
	var font_size := 12
	while font_size > 10 and font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > caption.size.x:
		font_size -= 1
	if caption.get_theme_font_size("font_size") != font_size:
		caption.add_theme_font_size_override("font_size", font_size)
	plate_craft.queue_redraw()
	_apply_surface()


func _sync_state() -> void:
	var hover := is_hovered() and is_visible_in_tree()
	var focused := has_focus() and is_visible_in_tree()
	focus_frame.visible = focused
	var active := not disabled and (hover or focused or selected_card)
	set_process(motion_enabled and hover and not disabled)
	_sync_actor_motion()
	var key := (1 if hover else 0) + (2 if focused else 0) + (4 if disabled else 0) + (8 if selected_card else 0)
	if key == last_active:
		return
	last_active = key
	if state_tween != null:
		state_tween.kill()
	var target := 0.78 if hover else (0.48 if selected_card else (0.35 if focused else 0.0))
	if not active:
		target = 0.0
	if motion_enabled and is_visible_in_tree():
		state_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		state_tween.tween_property(self, "elevation", target, 0.16)
		if not hover or disabled:
			state_tween.parallel().tween_property(self, "pointer", Vector2.ZERO, 0.16)
	else:
		elevation = target
		pointer = Vector2.ZERO


func _process(delta: float) -> void:
	var target := ((get_local_mouse_position() / size.max(Vector2.ONE)) - Vector2(0.5, 0.5)) * 2.0
	pointer = pointer.lerp(target.clamp(Vector2(-1, -1), Vector2.ONE), 1.0 - exp(-delta * 16.0))


func _apply_surface() -> void:
	surface.position = Vector2(0, -3.5 * elevation)
	surface.scale = Vector2(1.0 + 0.012 * elevation - absf(pointer.x) * 0.005, 1.0 + 0.012 * elevation - absf(pointer.y) * 0.007)
	surface.rotation = deg_to_rad(pointer.x * 1.1) if motion_enabled else 0.0
	stock_material.set_shader_parameter("elevation", elevation)
	stock_material.set_shader_parameter("light_pointer", pointer)
	shadow_material.set_shader_parameter("elevation", elevation)


func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	stock_material.set_shader_parameter("motion_enabled", 1.0 if enabled else 0.0)
	if not enabled:
		pointer = Vector2.ZERO
	_sync_actor_motion()
	last_active = -1
	_sync_state()


func _exit_tree() -> void:
	if state_tween != null:
		state_tween.kill()
