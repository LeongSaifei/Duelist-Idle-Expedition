@tool
extends Node2D

@export var length := 6000.0:
	set(value):
		length = value
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(0, 560, length, 180), Color("766c4e"))
	draw_rect(Rect2(0, 557, length, 9), Color("6d7854"))
	draw_rect(Rect2(0, 566, length, 26), Color("a99a75"))
	draw_rect(Rect2(0, 592, length, 68), Color("b7a782"))
	draw_rect(Rect2(0, 660, length, 80), Color("8c815f"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 32198
	for i in range(int(length / 20)):
		var x := rng.randf_range(0, length)
		var y := rng.randf_range(575, 700)
		var color := Color("cec19b") if i % 3 == 0 else Color("968a69")
		draw_rect(Rect2(x, y, rng.randf_range(4, 18), 3), color)
	for i in range(int(length / 22)):
		var x := i * 22.0 + rng.randf_range(0, 12)
		var tip := Vector2(x + 3, 551 - rng.randf_range(0, 6))
		draw_line(Vector2(x, 563), tip, Color("6a7952"), 2)
