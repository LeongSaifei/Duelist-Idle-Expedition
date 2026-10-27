extends PanelContainer
## A single FIFO avoids replacing simultaneous unlocks with the last message.
const UI = preload("res://scripts/views/ui_theme.gd")
const Badge = preload("res://scripts/views/achievement_badge.gd")
signal opened
var pending: Array[Dictionary] = []
var current := {}
var remaining := 0.0
var badge: Control
var caption: Label
var motion_enabled := true
var animation: Tween

func _ready() -> void:
	custom_minimum_size = Vector2(350, 88)
	add_theme_stylebox_override("panel", UI.ornament("f0e1b8", "b39055", 10))
	var row := HBoxContainer.new()
	add_child(row)
	badge = Badge.new()
	row.add_child(badge)
	var button := Button.new()
	button.flat = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(func(): opened.emit(); dismiss())
	row.add_child(button)
	caption = Label.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.Typography.apply(caption, &"body")
	var close := Button.new()
	UI.button_icon(close, "close", 16)
	close.tooltip_text = "收起提示"
	close.pressed.connect(dismiss)
	row.add_child(close)
	hide()
	set_process(false)

func enqueue(row: Dictionary) -> void:
	pending.append(row.duplicate(true))
	if current.is_empty():
		_next()

func _next() -> void:
	if pending.is_empty():
		current = {}
		hide()
		set_process(false)
		return
	current = pending.pop_front()
	badge.configure(str(current.id), true)
	badge.set_motion_enabled(motion_enabled)
	caption.text = "成就解锁\n%s\n点击查看成就册" % current.name
	remaining = 4.0
	show()
	set_process(true)
	badge.celebrate()
	if is_instance_valid(animation):
		animation.kill()
	modulate.a = 1.0
	if motion_enabled:
		modulate.a = 0.0
		animation = create_tween()
		animation.tween_property(self, "modulate:a", 1.0, 0.2)

func _process(delta: float) -> void:
	# Pause while concealed or while the player is reading/hovering the notice.
	if not is_visible_in_tree() or not get_window().visible:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if get_global_rect().has_point(get_global_mouse_position()) or (focus != null and is_ancestor_of(focus)):
		return
	remaining -= delta
	if remaining <= 0:
		dismiss()

func dismiss() -> void:
	_next()

func clear() -> void:
	pending.clear()
	if is_instance_valid(animation):
		animation.kill()
	modulate.a = 1.0
	_next()

func set_motion_enabled(enabled: bool) -> void:
	motion_enabled = enabled
	badge.set_motion_enabled(enabled)
	if not enabled and is_instance_valid(animation):
		animation.kill()
		modulate.a = 1.0
