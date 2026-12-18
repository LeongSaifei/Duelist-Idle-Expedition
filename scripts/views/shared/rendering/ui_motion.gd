extends Node
## Finite event-driven tweens. No animation polling, input delays or transforms.
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const IconPlayer = preload("res://scripts/views/shared/icons/icon_animation_player.gd")
const UI = preload("res://scripts/views/shared/widgets/ui_theme.gd")
const Feedback = preload("res://scripts/views/shared/widgets/ui_button_feedback.gd")
const ACTIVE_FPS := 60
const IDLE_FPS := 30
const LOW_POWER_SLEEP_USEC := 33333
var _active_fps := ACTIVE_FPS
var _runtime_limit := ACTIVE_FPS
var _concealed := false
var _low_power_active := false
var enabled := true
var _shader_time := 0.0
var audio: Node
var host: Control
var ui_open: Callable
var idle_timer: Timer
var effects: Array[WeakRef] = []
var icon_players: Array[WeakRef] = []
var fades := {}

static func kill_tween(owner: Node, slot: StringName = &"default") -> void:
	TweenSlots.kill_tween(owner, slot)


static func restart_tween(owner: Node, slot: StringName = &"default") -> Tween:
	return TweenSlots.restart_tween(owner, slot)


func configure(root: Control, open_predicate: Callable) -> void:
	host = root
	ui_open = open_predicate
	idle_timer = Timer.new()
	idle_timer.one_shot = true
	idle_timer.wait_time = 0.4
	idle_timer.timeout.connect(_settle_framerate)
	add_child(idle_timer)
	_scan(host)
	get_tree().node_added.connect(_node_added)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if UI.is_keyboard_focus_visible():
			UI.set_keyboard_focus_visible(false)
			_redraw_focus_owners()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_TAB, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
			if not UI.is_keyboard_focus_visible():
				UI.set_keyboard_focus_visible(true)
				_redraw_focus_owners()

func _redraw_focus_owners() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var owners: Array[Control] = []
	var root_owner := tree.root.gui_get_focus_owner()
	if is_instance_valid(root_owner):
		owners.append(root_owner)
	if is_instance_valid(host):
		for child in host.find_children("*", "Window", true, false):
			var win := child as Window
			if is_instance_valid(win):
				var w_owner := win.gui_get_focus_owner()
				if is_instance_valid(w_owner) and not owners.has(w_owner):
					owners.append(w_owner)
	for ctrl in owners:
		ctrl.queue_redraw()
		if ctrl is BaseButton:
			_hover(ctrl as BaseButton)

func _scan(node: Node) -> void:
	if node is BaseButton:
		_bind(node)
	elif node is TextureRect or node is LineEdit:
		_bind_icon(node)
	elif node is HBoxContainer:
		UI.Typography.bind_icon_row(node)
	for child in node.get_children():
		_scan(child)

func _node_added(node: Node) -> void:
	if not is_instance_valid(host) or not host.is_ancestor_of(node):
		return
	if node is BaseButton:
		call_deferred("_bind_by_id", node.get_instance_id())
	elif node is TextureRect or node is LineEdit:
		call_deferred("_bind_icon_by_id", node.get_instance_id())
	elif node is HBoxContainer:
		UI.Typography.bind_icon_row(node)


func _bind_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is BaseButton:
		_bind(obj as BaseButton)


func _bind_icon_by_id(instance_id: int) -> void:
	var obj := instance_from_id(instance_id)
	if is_instance_valid(obj) and obj is Control:
		_bind_icon(obj as Control)

func _bind(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.has_meta("ui_motion_bound"):
		return
	button.set_meta("ui_motion_bound", true)
	button.set_meta("ui_motion_icon_bind", _bind_icon)
	button.mouse_entered.connect(_hover.bind(button))
	button.mouse_exited.connect(_hover.bind(button))
	button.focus_entered.connect(_hover.bind(button))
	button.focus_exited.connect(_hover.bind(button))
	button.button_down.connect(_press.bind(button))
	button.draw.connect(_sync_effect.bind(button))
	if button is Button:
		UI.Icons.sync_button_font_size(button)
	_bind_icon(button)

func _bind_icon(control: Control) -> void:
	if not is_instance_valid(control) or control.has_meta("ui_icon_player") or control.get_meta("facility_ref", "") == "icon":
		return
	var property := ""
	var symbol := ""
	if control is Button:
		property = "icon"
		symbol = IconPlayer.symbol_for(control.icon)
		var facility_key := str(control.get_meta("dock_nav", ""))
		if facility_key in ["roster", "forge", "camp", "achievements", "pvp"]:
			property = "plaque_icon"
			symbol = IconPlayer.symbol_for(control.plaque_icon)
	elif control is TextureRect:
		property = "texture"
		symbol = IconPlayer.symbol_for(control.texture)
	elif control is LineEdit:
		if not control.has_meta("ui_input_icon_fit"):
			control.set_meta("ui_input_icon_fit", true)
			control.theme_changed.connect(UI.Typography.fit_input_icon.bind(control), CONNECT_DEFERRED)
		UI.Typography.fit_input_icon(control)
		property = "right_icon"
		symbol = IconPlayer.symbol_for(control.right_icon)
	if symbol.is_empty():
		return
	control.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var surface: StringName = StringName(control.get_meta("ui_icon_surface", &""))
	if surface == &"" and control is Button and control.theme_type_variation == &"PrimaryButton":
		surface = &"dark"
		control.set_meta("ui_icon_surface", surface)
	elif surface == &"":
		surface = &"light"
	var player := IconPlayer.new()
	var source: Texture2D = control.get(property)
	var extent := int(control.get_meta("ui_icon_size", source.get_meta("ui_icon_size", 0)))
	if source is RegisteredIcon:
		extent = source.size_px
	player.configure(control, property, symbol, surface, extent, bool(control.get_meta("ui_icon_text_sized", false)))
	player.set_enabled(enabled and not (control is BaseButton and control.disabled))
	control.set_meta("ui_icon_player", player)
	if surface != &"light":
		UI.set_icon_surface(control, surface)
	icon_players.append(weakref(player))
	if control is Button:
		_reserve_icon_space(control)
	else:
		# Small decorative icons pass clicks/scrolling to the original parent.
		if control is TextureRect and control.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
		control.mouse_entered.connect(_icon_hover.bind(control, true))
		control.mouse_exited.connect(_icon_hover.bind(control, false))

func _icon_hover(control: Control, active: bool) -> void:
	if not control.has_meta("ui_icon_player"):
		return
	var player = control.get_meta("ui_icon_player")
	player.set_enabled(enabled)
	if player.hover_to(active):
		wake(player.duration + 0.05)

func _play_icon(control: Control) -> void:
	if control.has_meta("ui_icon_player"):
		var player = control.get_meta("ui_icon_player")
		if player.play():
			wake(player.duration + 0.05)

func _reserve_icon_space(button: Button) -> void:
	if button.icon == null or button.text.is_empty() or button.get_meta("ui_allow_caption_trim",false):
		return
	if button.icon_alignment == HORIZONTAL_ALIGNMENT_CENTER and button.vertical_icon_alignment != VERTICAL_ALIGNMENT_CENTER:
		return
	if not button.has_meta("ui_icon_minimum_base"):
		button.set_meta("ui_icon_minimum_base", button.custom_minimum_size.x)
	var font := button.get_theme_font("font")
	var font_size := button.get_theme_font_size("font_size")
	var icon_width := button.get_theme_constant("icon_max_width")
	if icon_width <= 0:
		icon_width = int(button.icon.get_width())
	var caption := [button.text, font.get_instance_id(), font_size, icon_width]
	if button.get_meta("ui_icon_caption", []) == caption:
		return
	button.set_meta("ui_icon_caption", caption)
	var text_width := UI.Typography.text_width(font, button.text, font_size)
	var padding := button.get_theme_stylebox("normal").get_minimum_size().x
	var minimum := ceilf(text_width + padding + icon_width + button.get_theme_constant("h_separation"))
	button.custom_minimum_size.x = maxf(float(button.get_meta("ui_icon_minimum_base")), minimum)

func _owns_feedback(button: BaseButton) -> bool:
	return bool(button.get_meta("ui_custom_feedback",false)) or str(button.get_meta("dock_ref", "")) == "home" or str(button.get_meta("dock_nav", "")) in ["expedition", "codex"]

func _effect(button: BaseButton) -> Node2D:
	if button.has_meta("ui_motion_effect"):
		return button.get_meta("ui_motion_effect")
	var effect := Feedback.new()
	effect.name = "InteractionFeedback"
	effect.button = button
	effect.facility = str(button.get_meta("dock_nav", "")) in ["roster", "forge", "camp", "achievements", "pvp"]
	button.add_child(effect)
	button.set_meta("ui_motion_effect", effect)
	effects.append(weakref(effect))
	return effect

func _hover(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	var active := not button.disabled and button.is_visible_in_tree() and button.get_window().visible and (button.is_hovered() or (button.has_focus() and UI.is_keyboard_focus_visible()))
	if active:
		wake()
	if button.has_meta("ui_icon_player"):
		var player = button.get_meta("ui_icon_player")
		player.set_enabled(enabled and not button.disabled)
		if player.hover_to(active):
			wake(player.duration + 0.05)
	if enabled and not button.disabled and not _owns_feedback(button):
		_effect(button).hover_to(active)
	elif button.has_meta("ui_motion_effect"):
		button.get_meta("ui_motion_effect").reset()

func _press(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.disabled:
		return
	wake()
	if audio != null and audio.has_method("play") and not bool(button.get_meta("ui_custom_audio", false)):
		var is_primary := button.theme_type_variation == &"PrimaryButton" or button.name == "ClaimReward"
		audio.play("seal" if is_primary else "wood", -15.5 if is_primary else -17.5)
	if enabled:
		if not _owns_feedback(button):
			_effect(button).click()
		_play_icon(button)

func _sync_effect(button: BaseButton) -> void:
	if button.has_meta("ui_icon_player"):
		button.get_meta("ui_icon_player").set_enabled(enabled and not button.disabled)
	if button is Button:
		if UI.Icons.button_font_size_pending(button):
			UI.Icons.sync_button_font_size.call_deferred(button)
		_reserve_icon_space(button)
	if button.has_meta("ui_motion_effect"):
		var effect: Node2D = button.get_meta("ui_motion_effect")
		effect.visible = enabled and not button.disabled

var _background_silent := false
const BACKGROUND_FPS := 15

static func display_refresh_rate() -> float:
	if DisplayServer.get_name() == "headless":
		return 60.0
	var rate := DisplayServer.screen_get_refresh_rate()
	return rate if rate > 1.0 else 60.0


## The game can temporarily limit rendering without replacing player preferences.
func set_runtime_limit(limit: int) -> void:
	_runtime_limit = clampi(limit, 1, ACTIVE_FPS)
	_settle_framerate()


func set_fps_cap(cap: int) -> void:
	var refresh := display_refresh_rate()
	var aligned := clampi(cap, IDLE_FPS, ACTIVE_FPS)
	if aligned == ACTIVE_FPS and refresh >= 115.0:
		# On 120Hz/144Hz+ panels, 60 FPS is a clean integer divisor with low idle power.
		aligned = 60
	_active_fps = aligned
	_settle_framerate()

func set_background_silent(silent: bool) -> void:
	if _background_silent != silent:
		_background_silent = silent
		_sync_shader_clock_process()
		_settle_framerate()

func set_concealed(concealed: bool) -> void:
	if _concealed != concealed:
		_concealed = concealed
		_sync_shader_clock_process()
		_settle_framerate()

func is_low_power_active() -> bool:
	return _low_power_active

func _apply_low_power(active: bool) -> void:
	_low_power_active = active
	if DisplayServer.get_name() == "headless":
		return
	OS.low_processor_usage_mode = active
	if active:
		OS.low_processor_usage_mode_sleep_usec = LOW_POWER_SLEEP_USEC

func wake(duration := 0.4) -> void:
	if _background_silent or _concealed:
		return
	_apply_low_power(false)
	Engine.max_fps = mini(_runtime_limit, _active_fps)
	idle_timer.start(maxf(duration, idle_timer.time_left))

func _settle_framerate() -> void:
	if _background_silent or _concealed:
		Engine.max_fps = mini(_runtime_limit, BACKGROUND_FPS)
		_apply_low_power(true)
		return
	var open := ui_open.is_valid() and bool(ui_open.call())
	Engine.max_fps = mini(_runtime_limit, _active_fps if open else IDLE_FPS)
	_apply_low_power(not enabled and not open)

func _can_animate(control: CanvasItem) -> bool:
	return enabled and is_instance_valid(control) and control.is_visible_in_tree() and control.get_window().visible

func reveal(control: CanvasItem, duration := 0.13) -> void:
	if not _can_animate(control):
		return
	wake()
	var base := _cancel_fade(control)
	var start := base
	start.a *= 0.45
	_animate(control, base, start, duration)

func pulse(control: CanvasItem) -> void:
	if not _can_animate(control):
		return
	wake()
	_play_icon(control)
	var base := _cancel_fade(control)
	_animate(control, base, Color(base.r * 1.2, base.g * 1.15, base.b, base.a), 0.18)

func _cancel_fade(control: CanvasItem) -> Color:
	var id := control.get_instance_id()
	if not fades.has(id):
		return control.self_modulate
	var state: Dictionary = fades[id]
	state.tween.kill()
	control.self_modulate = state.base
	fades.erase(id)
	return state.base

func _animate(control: CanvasItem, base: Color, start: Color, duration: float) -> void:
	var id := control.get_instance_id()
	var tween := TweenSlots.restart_tween(control, &"fade").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	control.self_modulate = start
	fades[id] = {"node": weakref(control), "tween": tween, "base": base}
	if not control.has_meta("ui_motion_cleanup"):
		control.set_meta("ui_motion_cleanup", true)
		control.tree_exiting.connect(_cleanup_fade.bind(id))
	tween.tween_property(control, "self_modulate", base, duration)
	tween.finished.connect(func(): fades.erase(id))

func _cleanup_fade(id: int) -> void:
	if not fades.has(id):
		return
	var state: Dictionary = fades[id]
	state.tween.kill()
	var control: CanvasItem = state.node.get_ref()
	if is_instance_valid(control):
		control.self_modulate = state.base
	fades.erase(id)

static var _global_motion_enabled := 1.0


static func set_global_motion(value: bool) -> void:
	_global_motion_enabled = 1.0 if value else 0.0
	RenderingServer.global_shader_parameter_set(&"ui_motion_enabled", _global_motion_enabled)


static func global_motion_enabled() -> float:
	var v: Variant = RenderingServer.global_shader_parameter_get(&"ui_motion_enabled")
	return float(v) if (v is float or v is int) else _global_motion_enabled


func _ready() -> void:
	set_global_motion(enabled)
	_sync_shader_clock_process()


func _process(delta: float) -> void:
	if not enabled or _concealed or _background_silent:
		set_process(false)
		return
	_shader_time = fmod(_shader_time + delta, 86400.0)
	RenderingServer.global_shader_parameter_set(&"ui_shader_time", _shader_time)


func _sync_shader_clock_process() -> void:
	set_process(enabled and not _concealed and not _background_silent)


func set_enabled(value: bool) -> void:
	enabled = value
	set_global_motion(enabled)
	_sync_shader_clock_process()
	for entry in icon_players:
		var player = entry.get_ref()
		if is_instance_valid(player):
			var owner: Control = player.owner_ref.get_ref()
			player.set_enabled(enabled and is_instance_valid(owner) and not (owner is BaseButton and owner.disabled))
	if enabled:
		return
	for entry in effects:
		var effect: Node2D = entry.get_ref()
		if is_instance_valid(effect):
			effect.reset()
	for state in fades.values():
		state.tween.kill()
		var control: CanvasItem = state.node.get_ref()
		if is_instance_valid(control):
			control.self_modulate = state.base
	fades.clear()

func _exit_tree() -> void:
	set_enabled(false)
	set_global_motion(true)
	_apply_low_power(false)
