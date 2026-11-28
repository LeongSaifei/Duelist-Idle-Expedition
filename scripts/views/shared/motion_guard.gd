extends RefCounted
## Visible canvas items inside native windows need both visibility signals.


static func bind(item: CanvasItem, sync: Callable, update_now := true) -> void:
	item.visibility_changed.connect(sync)
	var window := item.get_window()
	if window != null:
		window.visibility_changed.connect(sync)
	if update_now:
		sync.call()


static func visible(item: CanvasItem) -> bool:
	if not item.is_inside_tree() or not item.is_visible_in_tree():
		return false
	var window := item.get_window()
	return window == null or window.visible


static func sync(item: CanvasItem, playing: bool) -> void:
	item.set_process(playing and visible(item))


class RedrawClock:
	var _interval: float
	var _elapsed := 0.0

	func _init(fps := 15.0) -> void:
		_interval = 1.0 / maxf(1.0, fps)

	func step(delta: float) -> bool:
		_elapsed += delta
		if _elapsed + 0.000001 < _interval:
			return false
		_elapsed = maxf(0.0, fmod(_elapsed + 0.000001, _interval) - 0.000001)
		return true

	func reset() -> void:
		_elapsed = 0.0


class HoverButton extends Button:
	var motion_enabled := true:
		set(value):
			motion_enabled = value
			_sync_playback()
			queue_redraw()
	var _hover_t := 0.0

	func _ready() -> void:
		visibility_changed.connect(_sync_playback)
		get_window().visibility_changed.connect(_sync_playback)
		mouse_entered.connect(_update_hover)
		mouse_exited.connect(_update_hover)
		_sync_playback()

	func _sync_playback() -> void:
		if not motion_enabled:
			_hover_t = _hover_target()
		set_process(motion_enabled and is_inside_tree() and is_visible_in_tree() and get_window().visible)

	func _hover_target() -> float:
		return 1.0 if is_hovered() and not disabled else 0.0

	func _update_hover() -> void:
		if not motion_enabled:
			_hover_t = _hover_target()
			queue_redraw()

	func _process(delta: float) -> void:
		var next := lerpf(_hover_t, _hover_target(), minf(1.0, delta * 14.0))
		if absf(next - _hover_t) > 0.002:
			_hover_t = next
			queue_redraw()
