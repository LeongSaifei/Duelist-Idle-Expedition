extends Node2D
## Border-only feedback: never moves text, scales sprites or takes mouse input.
const TweenSlots = preload("res://scripts/views/shared/rendering/tween_slots.gd")
const Bindings = preload("res://scripts/views/shared/widgets/scene_bindings.gd")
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
	hover_tween = TweenSlots.restart_tween(self, &"hover_tween").set_trans(Tween.TRANS_EXPO if active else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hover_tween.tween_property(self, "hover_amount", 1.0 if active else 0.0, 0.085 if active else 0.13)
	if active:
		sweep = 0.0
		hover_tween.parallel().tween_property(self, "sweep", 1.0, 0.15)

func click() -> void:
	if click_tween != null:
		click_tween.kill()
	click_amount = 1.0
	click_tween = TweenSlots.restart_tween(self, &"click_tween").set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	click_tween.tween_property(self, "click_amount", 0.0, 0.12)

func reset() -> void:
	if hover_tween != null:
		hover_tween.kill()
	if click_tween != null:
		click_tween.kill()
	hover_amount = 0.0
	click_amount = 0.0
	sweep = 0.0

func _ready() -> void:
	var sheen := ShaderMaterial.new()
	sheen.shader = preload("res://assets/ui/materials/interaction_sheen.gdshader")
	material = sheen

func _draw() -> void:
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		return
	if maxf(hover_amount, click_amount) < 0.005:
		return
	var rect := target_rect()
	if rect.size.x < 6 or rect.size.y < 6:
		return
	var is_seal := button.theme_type_variation == &"PrimaryButton" or button.name == "ClaimReward"
	material.set_shader_parameter("extent", rect.size)
	material.set_shader_parameter("origin", rect.position)
	material.set_shader_parameter("hover_amount", hover_amount)
	material.set_shader_parameter("click_amount", click_amount)
	material.set_shader_parameter("sweep", sweep)
	material.set_shader_parameter("seal_mode", 1.0 if is_seal else 0.0)
	draw_rect(rect, Color.WHITE)


func target_rect() -> Rect2:
	if facility:
		var plaque: Control = Bindings.collect(button, "facility_ref").get("plaque")
		if plaque != null:
			return (button.get_global_transform().affine_inverse() * plaque.get_global_transform() * Rect2(Vector2.ZERO, plaque.size)).grow(-2)
	return Rect2(Vector2.ONE, button.size - Vector2(2.0, 2.0))
