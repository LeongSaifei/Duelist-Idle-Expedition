extends AnimatedSprite2D
## Battle-only playback state. Positions and stride lengths are measured in board cells.

const Specs = preload("res://scripts/views/expedition/expedition_battle_specs.gd")
const MOVE_ACTIONS := [&"run", &"walk", &"runfast", &"run_fast", &"move", &"float", &"hover", &"fly", &"crawl", &"slither", &"idle"]
const GROUND_GAITS := [&"run", &"walk", &"runfast", &"run_fast", &"move", &"crawl", &"slither"]
const ENTER_VERTICAL := 0.25
const EXIT_VERTICAL := 0.45

var move_action: StringName
var ground_human := false
var ground_monster := false
var sparse_move := false
var stride_distance := 0.0
var step_frames: Array = []
var previous_board_position := Vector2.INF
var vertical_distance := 0.0
var vertical_sign := 0
var landed := false
var moved := false
var travel_direction := Vector2.ZERO
var layout_size := Vector2.ZERO
var dragged := false
var vertical_attack := false

func configure(visual: String) -> void:
	move_action = sprite_frames.get_animation_names()[0]
	for candidate: StringName in MOVE_ACTIONS:
		if sprite_frames.has_animation(candidate):
			move_action = candidate
			break
	ground_human = visual.begins_with("Humans/") and move_action in [&"run", &"walk", &"runfast", &"run_fast"] and sprite_frames.has_animation(&"idle")
	ground_monster = visual.begins_with("Monsters/") and move_action in GROUND_GAITS and sprite_frames.get_frame_count(move_action) > 1
	sparse_move = move_action == &"idle"
	step_frames = Specs.SHORT_STEPS.get(visual, [])

func track(board_position: Vector2, cell: Vector2, moving: bool, reset: bool) -> void:
	var travel := Vector2.ZERO if previous_board_position == Vector2.INF else board_position - previous_board_position
	previous_board_position = board_position
	landed = false
	moved = moving and not reset and not travel.is_zero_approx()
	if reset or not moving:
		stride_distance = 0.0
		vertical_sign = 0
		vertical_distance = 0.0
		return
	if not moved:
		return
	var screen := travel * cell
	var direction_before := travel_direction
	travel_direction = screen.normalized()
	if ground_monster or sparse_move:
		if direction_before.dot(travel_direction) < -0.5:
			stride_distance = 0.0
		var previous_stride := floori(stride_distance * 2.0)
		stride_distance += travel.length()
		landed = floori(stride_distance * 2.0) > previous_stride
	var threshold := EXIT_VERTICAL if vertical_sign else ENTER_VERTICAL
	if absf(screen.x) <= absf(screen.y) * threshold:
		var direction := int(signf(travel.y))
		if vertical_sign != direction:
			vertical_distance = 0.0
		var previous_step := floori(vertical_distance * 2.0)
		vertical_sign = direction
		vertical_distance += travel.length()
		if ground_human:
			landed = vertical_distance >= 1.0 and floori(vertical_distance * 2.0) > previous_step
	else:
		vertical_sign = 0
		vertical_distance = 0.0
		flip_h = screen.x < 0.0

func face_attack(unit: Dictionary, units: Array, cell: Vector2) -> void:
	vertical_attack = false
	var target_id: String = unit.get("target_id", "")
	if target_id.is_empty():
		return
	for target: Dictionary in units:
		if target.get("id") == target_id:
			var delta := (Vector2(target.position) - Vector2(unit.position)) * cell
			vertical_attack = absf(delta.x) <= maxf(cell.x * 0.08, absf(delta.y) * ENTER_VERTICAL)
			if not vertical_attack:
				flip_h = delta.x < 0.0
			return

func movement_animation() -> StringName:
	if ground_human and vertical_sign:
		if vertical_distance >= 1.0:
			if sprite_frames.has_animation(&"walk"):
				return &"walk"
			if not step_frames.is_empty():
				return move_action
		return &"idle"
	return move_action

func place_step(action: StringName) -> void:
	# Keep the existing textures and anchor. Only the travelled distance advances the feet.
	var walking := action == &"walk"
	var count := sprite_frames.get_frame_count(action) if walking else step_frames.size()
	var slot := mini(floori(fposmod(vertical_distance, 1.0) * count), count - 1)
	if animation != action:
		animation = action
	pause()
	set_frame_and_progress(slot if walking else int(step_frames[slot]), 0.0)


func sparse_stride_pose() -> Vector2:
	if not sparse_move or stride_distance <= 0.0:
		return Vector2.ZERO
	var phase := stride_distance * PI * 2.0
	var bob_px := -absf(sin(phase)) * 2.6
	var tilt_rad := sin(phase) * 0.042 * (-1.0 if flip_h else 1.0)
	return Vector2(bob_px, tilt_rad)


func place_monster_stride() -> void:
	if animation != move_action:
		animation = move_action
	var count := sprite_frames.get_frame_count(move_action)
	var frame_at_distance := fposmod(stride_distance, 1.0) * count
	pause()
	set_frame_and_progress(floori(frame_at_distance), fposmod(frame_at_distance, 1.0))
