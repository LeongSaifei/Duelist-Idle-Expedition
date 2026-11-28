extends Control
## Preserve the portrait's head when a compact card must crop the illustration.
var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
func _ready() -> void:
	resized.connect(queue_redraw)
func _draw() -> void:
	if texture == null or size.x < 1 or size.y < 1:
		return
	var source := texture.get_size()
	var factor := maxf(size.x/source.x,size.y/source.y)
	var crop := size/factor
	draw_texture_rect_region(texture,Rect2(Vector2.ZERO,size),Rect2(Vector2((source.x-crop.x)/2,0),crop))
