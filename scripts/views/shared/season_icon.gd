@tool
extends Control
## Crisp 16x16 pixel-art seasonal emblems (Sakura / Sun / Maple / Snow) matching the unified pixel icon set.

var season := 0:
	set(value):
		if season != value:
			season = value
			queue_redraw()

const INK := Color("2e231b")

func _px(x: int, y: int, w: int, h: int, col: Color, u: float, o: Vector2) -> void:
	draw_rect(Rect2(o.x + float(x) * u, o.y + float(y) * u, float(w) * u, float(h) * u), col)

func _draw() -> void:
	var side := minf(size.x, size.y)
	var u := maxf(1.0, floorf(side / 16.0))
	if side < 16.0:
		u = side / 16.0
	var o := ((size - Vector2.ONE * (16.0 * u)) * 0.5).floor()
	match season:
		0:
			# Spring: 5-petal pixel sakura blossom
			var petal := Color("c97b8a")
			var hi := Color("f0bcc4")
			var core := Color("f3d886")
			_px(6, 1, 4, 4, INK, u, o)
			_px(1, 5, 14, 4, INK, u, o)
			_px(3, 9, 10, 5, INK, u, o)
			_px(7, 2, 2, 3, hi, u, o)
			_px(2, 6, 4, 2, hi, u, o)
			_px(10, 6, 4, 2, petal, u, o)
			_px(4, 9, 3, 4, petal, u, o)
			_px(9, 9, 3, 4, petal, u, o)
			_px(5, 5, 6, 5, petal, u, o)
			_px(7, 6, 2, 2, core, u, o)
		1:
			# Summer: pixel radiant sun
			var gold := Color("d49a3d")
			var hi := Color("f5df96")
			_px(7, 1, 2, 2, gold, u, o)
			_px(7, 13, 2, 2, gold, u, o)
			_px(1, 7, 2, 2, gold, u, o)
			_px(13, 7, 2, 2, gold, u, o)
			_px(3, 3, 1, 1, gold, u, o)
			_px(12, 3, 1, 1, gold, u, o)
			_px(3, 12, 1, 1, gold, u, o)
			_px(12, 12, 1, 1, gold, u, o)
			_px(6, 4, 4, 8, INK, u, o)
			_px(4, 6, 8, 4, INK, u, o)
			_px(5, 5, 6, 6, gold, u, o)
			_px(6, 6, 3, 2, hi, u, o)
		2:
			# Autumn: pixel crimson maple leaf
			var red := Color("b85337")
			var hi := Color("de7c52")
			var stem := Color("69462b")
			_px(7, 1, 2, 3, INK, u, o)
			_px(4, 3, 8, 3, INK, u, o)
			_px(2, 5, 12, 4, INK, u, o)
			_px(4, 9, 8, 3, INK, u, o)
			_px(7, 2, 2, 3, hi, u, o)
			_px(5, 4, 6, 2, hi, u, o)
			_px(3, 6, 10, 2, red, u, o)
			_px(5, 8, 6, 3, red, u, o)
			_px(6, 5, 3, 2, hi, u, o)
			_px(7, 11, 2, 4, stem, u, o)
		3:
			# Winter: pixel crystalline snowflake
			var ice := Color("5e8ca0")
			var hi := Color("b9dce6")
			_px(7, 1, 2, 14, ice, u, o)
			_px(1, 7, 14, 2, ice, u, o)
			_px(3, 3, 2, 2, ice, u, o)
			_px(11, 3, 2, 2, ice, u, o)
			_px(3, 11, 2, 2, ice, u, o)
			_px(11, 11, 2, 2, ice, u, o)
			_px(5, 5, 6, 6, ice, u, o)
			_px(6, 6, 4, 4, hi, u, o)
			_px(7, 2, 2, 12, hi, u, o)
			_px(2, 7, 12, 2, hi, u, o)
			_px(7, 7, 2, 2, Color("f7f3e6"), u, o)
