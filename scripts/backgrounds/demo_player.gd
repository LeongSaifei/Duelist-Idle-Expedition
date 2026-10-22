extends CharacterBody2D

@export var speed := 320.0
@export var max_x := 5904.0
var controls_enabled := true
@onready var sprite: AnimatedSprite2D = $Visual


func _ready() -> void:
	for action in {"background_left": [KEY_A, KEY_LEFT], "background_right": [KEY_D, KEY_RIGHT], "background_jump": [KEY_SPACE]}:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for code in {"background_left": [KEY_A, KEY_LEFT], "background_right": [KEY_D, KEY_RIGHT], "background_jump": [KEY_SPACE]}[action]:
				var event := InputEventKey.new()
				event.physical_keycode = code
				InputMap.action_add_event(action, event)
	# The original animation canvas contains padding. Anchor the visible idle feet.
	var texture := sprite.sprite_frames.get_frame_texture("idle", 0)
	var used := texture.get_image().get_used_rect()
	sprite.position.y = (texture.get_height() / 2.0 - used.end.y) * sprite.scale.y


func _physics_process(delta: float) -> void:
	var axis := Input.get_axis("background_left", "background_right") if controls_enabled else 0.0
	velocity.x = axis * speed
	if not is_on_floor():
		velocity.y += 1350.0 * delta
	elif controls_enabled and Input.is_action_just_pressed("background_jump"):
		velocity.y = -500.0
	move_and_slide()
	position.x = clampf(position.x, 96.0, max_x)
	if axis != 0.0:
		sprite.flip_h = axis < 0.0
	var animation := "idle"
	if not is_on_floor():
		animation = "jump" if velocity.y < 0 else "fall"
	elif absf(axis) > 0.0:
		animation = "run"
	if sprite.animation != animation:
		sprite.play(animation)
