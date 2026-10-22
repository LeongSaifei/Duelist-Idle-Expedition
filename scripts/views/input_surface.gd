extends Control
## Keyboard events belong to the native window's viewport, not the dock viewport.
signal input_received(event: InputEvent, viewport: Viewport)

func _input(event: InputEvent) -> void:
	input_received.emit(event, get_viewport())
