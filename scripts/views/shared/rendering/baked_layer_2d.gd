class_name BakedLayer2D
extends TextureRect
## GPU static-layer baker using Godot's SubViewport (UPDATE_ONCE).
## Re-renders its internal Control canvas only when size or cache_key changes,
## turning 100+ procedural _draw() calls into a single cached GPU texture blit.

var draw_callback: Callable = Callable()
var _viewport: SubViewport
var _canvas: Control
var _last_key: String = ""
var _last_size: Vector2i = Vector2i.ZERO
var _bake_count: int = 0


func _init(callback: Callable = Callable()) -> void:
	draw_callback = callback
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	_viewport = CanvasBatchUtils.create_static_viewport(Vector2i(16, 16), true)
	_viewport.name = "BakeViewport"
	_canvas = Control.new()
	_canvas.name = "BakeCanvas"
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_on_canvas_draw)
	_viewport.add_child(_canvas)
	add_child(_viewport)
	texture = _viewport.get_texture()


func _on_canvas_draw() -> void:
	if draw_callback.is_valid():
		draw_callback.call(_canvas)


func sync_bake(target_size: Vector2i, cache_key: String) -> bool:
	var clamped := Vector2i(maxi(2, target_size.x), maxi(2, target_size.y))
	if clamped == _last_size and cache_key == _last_key:
		return false
	_last_size = clamped
	_last_key = cache_key
	_viewport.size = clamped
	_canvas.size = Vector2(clamped)
	_canvas.queue_redraw()
	CanvasBatchUtils.request_viewport_rebake(_viewport)
	_bake_count += 1
	return true


func invalidate() -> void:
	_last_key = ""


func bake_count() -> int:
	return _bake_count
