extends Node2D
## Border-only feedback: never moves text, scales sprites or takes mouse input.
const Bindings = preload("res://scripts/views/scene_bindings.gd")
var button: BaseButton
var facility := false
var hover_amount := 0.0:
	set(value):
		hover_amount = value
		queue_redraw()
var click_amount := 0.0:
	set(value):
		click_amount = value
		queue_redraw()
var sweep := 0.0:
	set(value):
		sweep = value
		queue_redraw()
var hover_tween: Tween
var click_tween: Tween

func hover_to(active: bool) -> void:
	if hover_tween != null:
		hover_tween.kill()
	hover_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(self, "hover_amount", 1.0 if active else 0.0, 0.12 if active else 0.16)
	if active:
		sweep = 0.0
		hover_tween.parallel().tween_property(self, "sweep", 1.0, 0.22)

func click() -> void:
	if click_tween != null:
		click_tween.kill()
	click_amount = 1.0
	click_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	click_tween.tween_property(self, "click_amount", 0.0, 0.18)

func reset() -> void:
	if hover_tween != null:
		hover_tween.kill()
	if click_tween != null:
		click_tween.kill()
	hover_amount = 0.0
	click_amount = 0.0
	sweep = 0.0

func _draw() -> void:
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		return
	if maxf(hover_amount, click_amount) < 0.005:
		return
	var rect := target_rect()
	if rect.size.x < 6 or rect.size.y < 6:
		return
	var color := Color("d2af66")
	color.a = hover_amount * 0.7
	var leg := minf(8.0, rect.size.y / 3.0)
	for corner in [[rect.position, Vector2.ONE], [Vector2(rect.end.x, rect.position.y), Vector2(-1, 1)], [rect.end, Vector2(-1, -1)], [Vector2(rect.position.x, rect.end.y), Vector2(1, -1)]]:
		var origin: Vector2 = corner[0]
		var direction: Vector2 = corner[1]
		draw_line(origin + Vector2(0, leg) * direction, origin, color, 1.0, false)
		draw_line(origin, origin + Vector2(leg, 0) * direction, color, 1.0, false)
	if hover_amount > 0.01 and sweep < 0.99:
		var span := minf(26, rect.size.x * 0.25)
		var x := rect.position.x + leg + (rect.size.x - leg * 2 - span) * sweep
		draw_line(Vector2(x, rect.position.y), Vector2(x + span, rect.position.y), Color(0.97, 0.88, 0.65, hover_amount * (1.0 - sweep)), 1.0, false)
	if click_amount > 0.005:
		var flash := Color("f5d39b")
		flash.a = click_amount * 0.85
		draw_line(Vector2(rect.position.x + leg, rect.end.y), Vector2(rect.end.x - leg, rect.end.y), flash, 2.0, false)


func target_rect() -> Rect2:
	if facility:
		var plaque: Control = Bindings.collect(button, "facility_ref").get("plaque")
		if plaque != null:
			return (button.get_global_transform().affine_inverse() * plaque.get_global_transform() * Rect2(Vector2.ZERO, plaque.size)).grow(-2)
	return Rect2(Vector2.ONE * 2.5, button.size - Vector2.ONE * 5)
