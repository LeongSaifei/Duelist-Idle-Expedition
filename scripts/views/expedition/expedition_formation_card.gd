extends RefCounted
## Slot card for expedition formation.


const UI = preload("res://scripts/views/shared/ui_theme.gd")
const Formation = preload("res://scripts/views/expedition/expedition_formation.gd")












static var SLOT_ROLES := Specs.SLOT_ROLES


static var SLOT_NUMERALS := Specs.SLOT_NUMERALS


const Specs = preload("res://scripts/views/expedition/expedition_page_specs.gd")


class DeploymentCard extends Formation.Portrait:
	var shelf: PanelContainer
	var slot_index := 0
	var slot_role := ""
	var lane_tag := Label.new()
	var _drop_hovered := false
	var _invite_glow := false
	var _drop_overlay: Control
	var _dragging_member_id := ""
	var _drag_preview_box: Control
	var _drag_release_hint: Label
	signal member_dropped(id: String)
	signal right_clicked(id: String)
	signal drag_removed(id: String)

	func _init() -> void:
		super()
		var ink := UI.flat_box({
			"bg_color": Color("2e2217", 0.78),
			"corner_radius_bottom_right": 2,
			"content_margin_left": 3,
			"content_margin_right": 3,
		})
		status.add_theme_stylebox_override("normal", ink)
		var letters := LabelSettings.new()
		letters.font = Typography.ACTION
		letters.font_size = 10
		letters.font_color = Color("f6e8cb")
		status.label_settings = letters
		status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
		lane_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lane_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lane_settings := LabelSettings.new()
		lane_settings.font = Typography.CAPTION
		lane_settings.font_size = 10
		lane_settings.font_color = Color("7e6a50")
		lane_tag.label_settings = lane_settings
		surface.add_child(lane_tag)
		_drop_overlay = Control.new()
		_drop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_drop_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_drop_overlay.draw.connect(_draw_drop_glow)
		add_child(_drop_overlay)
		mouse_entered.connect(func(): preview.set_motion_enabled(motion_enabled))
		mouse_exited.connect(func():
			preview.set_motion_enabled(false)
			_clear_drop_hover())
		set_process(false)

	func _process(_delta: float) -> void:
		if _dragging_member_id.is_empty():
			set_process(false)
			return
		if is_instance_valid(_drag_preview_box) and is_instance_valid(_drag_release_hint):
			var mouse_pos := get_viewport().get_mouse_position()
			var tray_rect := _party_tray_rect()
			var outside := not tray_rect.has_point(mouse_pos)
			_drag_preview_box.modulate.a = 0.62 if outside else 0.96
			_drag_release_hint.visible = outside

	func _party_tray_rect() -> Rect2:
		var parent_ctrl := get_parent() as Control
		if parent_ctrl != null:
			return parent_ctrl.get_global_rect().grow(10.0)
		return get_global_rect().grow(10.0)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			_clear_drop_hover()
			set_process(false)
			_drag_preview_box = null
			_drag_release_hint = null
			if not _dragging_member_id.is_empty():
				var dragged_id := _dragging_member_id
				_dragging_member_id = ""
				var vp := get_viewport()
				if vp != null and not vp.gui_is_drag_successful():
					var mouse_pos := vp.get_mouse_position()
					# Dropping outside the bottom slot tray onto open map/blank space naturally removes the hero!
					if not _party_tray_rect().has_point(mouse_pos):
						drag_removed.emit(dragged_id)

	func _clear_drop_hover() -> void:
		if _drop_hovered:
			_drop_hovered = false
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()

	func set_invite_glow(active: bool) -> void:
		if _invite_glow != active:
			_invite_glow = active
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()

	func _draw_drop_glow() -> void:
		if (not _drop_hovered and not _invite_glow) or _drop_overlay == null:
			return
		var s := _drop_overlay.size
		if s.x < 8.0 or s.y < 8.0:
			return
		if _drop_hovered:
			# Luminous gilded groove highlight when dragging a warrior tally directly over this slot.
			_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color("f5cf7c", 0.28))
			_drop_overlay.draw_rect(Rect2(0.0, 0.0, s.x, 2.5), Color("f7d788", 0.96))
			_drop_overlay.draw_rect(Rect2(0.0, s.y - 2.5, s.x, 2.5), Color("f7d788", 0.96))
		elif _invite_glow:
			# Soft warm amber invitation glow showing where a dragged/selected reserve hero can slot in.
			_drop_overlay.draw_rect(Rect2(Vector2.ZERO, s), Color("f2cb74", 0.14))
			_drop_overlay.draw_rect(Rect2(3.0, 0.0, s.x - 6.0, 2.0), Color("f0c970", 0.78))
			_drop_overlay.draw_rect(Rect2(3.0, s.y - 2.0, s.x - 6.0, 2.0), Color("f0c970", 0.78))

	func _apply_tally_surface() -> void:
		var filled := not member_id.is_empty()
		var box := StyleBoxFlat.new()
		box.set_border_width_all(0)
		box.set_corner_radius_all(3)
		if filled:
			box.bg_color = Color("faf4e5")
			box.shadow_size = 3
			box.shadow_offset = Vector2(0, 2)
			box.shadow_color = Color(0.16, 0.12, 0.07, 0.16)
		else:
			box.bg_color = Color("e3d7bd")
		paper.add_theme_stylebox_override("panel", box)
		shadow.visible = filled
		caption.add_theme_color_override("font_color", Color("8a7658"))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if not disabled and not member_id.is_empty():
				right_clicked.emit(member_id)
				accept_event()

	func _arrange() -> void:
		super._arrange()
		_apply_tally_surface()
		status.visible = not member_id.is_empty() and not status.text.is_empty()
		if status.visible:
			status.position = cover.position - Vector2.ONE
			status.reset_size()
		lane_tag.visible = false
		preview.set_motion_enabled(motion_enabled and is_hovered())

	func _get_drag_data(_position: Vector2) -> Variant:
		if disabled or member_id.is_empty():
			return null
		_dragging_member_id = member_id
		if preview.actor.sprite_frames != null:
			var frame_tex := preview.actor.sprite_frames.get_frame_texture(preview.action, preview.actor.frame)
			if frame_tex != null:
				var wrap := VBoxContainer.new()
				wrap.alignment = BoxContainer.ALIGNMENT_CENTER
				wrap.add_theme_constant_override("separation", 2)
				var image := TextureRect.new()
				image.texture = frame_tex
				image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				image.custom_minimum_size = drag_preview_size
				wrap.add_child(image)
				var hint := Label.new()
				hint.text = GameText.battle_ui("expedition_formation_card.get_drag_data.hint_text")
				hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				Typography.apply(hint, &"caption")
				hint.add_theme_font_size_override("font_size", 11)
				hint.add_theme_color_override("font_color", Color("faf2df"))
				var pill := UI.flat_box({
					"bg_color": Color("3a2b1e", 0.84),
					"corner_radius_top_left": 2,
					"corner_radius_top_right": 2,
					"corner_radius_bottom_left": 2,
					"corner_radius_bottom_right": 2,
					"content_margin_left": 5,
					"content_margin_right": 5,
					"content_margin_top": 1,
					"content_margin_bottom": 1,
				})
				hint.add_theme_stylebox_override("normal", pill)
				hint.visible = false
				wrap.add_child(hint)
				_drag_preview_box = wrap
				_drag_release_hint = hint
				set_drag_preview(wrap)
				set_process(true)
		return {"kind": "roster_member", "source": "slot", "id": member_id, "slot": slot_index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		if disabled or not data is Dictionary or data.get("kind") != "roster_member":
			_clear_drop_hover()
			return false
		var src := str(data.get("source", ""))
		var ok := false
		if src == "roster":
			ok = shelf != null and shelf.is_visible_in_tree()
		elif src == "slot":
			ok = int(data.get("slot", -1)) != slot_index
		if ok != _drop_hovered:
			_drop_hovered = ok
			if _drop_overlay != null:
				_drop_overlay.queue_redraw()
		return ok

	func _drop_data(at: Vector2, data: Variant) -> void:
		var ok := _can_drop_data(at, data)
		_clear_drop_hover()
		if ok:
			member_dropped.emit(str(data.id))
