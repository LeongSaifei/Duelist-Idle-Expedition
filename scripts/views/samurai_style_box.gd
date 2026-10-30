@tool
extends StyleBox
## Warm paper bevels and quiet hairline edges stay inside existing margins.
## Building hit areas continue using StyleBoxEmpty.
@export_enum("panel", "window", "button", "primary", "field", "card", "focus", "plaque") var kind := "panel"
@export var bg_color := Color("eee4cc")
@export var border_color := Color("927653")
@export var accent_color := Color("a34e39")
@export var selected := false
const GOLD := Color("c5aa76")

func _shape(rect: Rect2, cut: float) -> PackedVector2Array:
	var x := rect.position.x
	var y := rect.position.y
	var r := rect.end.x
	var b := rect.end.y
	var c := minf(cut, minf(rect.size.x, rect.size.y) / 3.0)
	return PackedVector2Array([Vector2(x + c, y), Vector2(r - c, y), Vector2(r, y + c), Vector2(r, b - c), Vector2(r - c, b), Vector2(x + c, b), Vector2(x, b - c), Vector2(x, y + c)])

func _fill(canvas: RID, points: PackedVector2Array, color: Color) -> void:
	if color.a > 0:
		RenderingServer.canvas_item_add_polygon(canvas, points, PackedColorArray([color]))

func _stroke(canvas: RID, points: PackedVector2Array, color: Color) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	RenderingServer.canvas_item_add_polyline(canvas, closed, PackedColorArray([color]), 1.0, false)

func _line(canvas: RID, a: Vector2, b: Vector2, color: Color) -> void:
	RenderingServer.canvas_item_add_line(canvas, a, b, color, 1.0, false)

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 4 or rect.size.y < 4 or (bg_color.a == 0 and border_color.a == 0):
		return
	var large := kind == "window"
	var panel := kind == "panel"
	var cut := 6.0 if large else 2.0
	var shape := _shape(rect.grow(-0.5), cut)
	if kind == "focus":
		_stroke(canvas, _shape(rect.grow(-1.5), 2), accent_color)
		return
	if large:
		# Soft layered paper edges: warm shadow, pale bevel, a single fine rule.
		_fill(canvas, shape, Color("b7a58a"))
		_stroke(canvas, shape, Color("aa987e"))
		_fill(canvas, _shape(rect.grow(-1.5), 5), Color("f6edda"))
		_fill(canvas, _shape(rect.grow(-4), 3), bg_color)
		_stroke(canvas, _shape(rect.grow(-4.5), 3), Color("cfbea0"))
		_line(canvas, rect.position + Vector2(8, 2), Vector2(rect.end.x - 8, rect.position.y + 2), Color("fff8e8"))
		return
	_fill(canvas, shape, bg_color)
	_stroke(canvas, shape, border_color)
	if kind == "plaque":
		_line(canvas, rect.position + Vector2(3, 1.5), Vector2(rect.end.x - 3, rect.position.y + 1.5), bg_color.lightened(0.22))
		_line(canvas, Vector2(rect.position.x + 3, rect.end.y - 1.5), rect.end - Vector2(3, 1.5), border_color.darkened(0.08))
		for row in [5.0, 10.0, 14.0]:
			if row < rect.size.y - 2:
				_line(canvas, rect.position + Vector2(5 + row, row), Vector2(rect.end.x - 8, rect.position.y + row), Color(0.42, 0.31, 0.18, 0.045))
		return
	if panel:
		# One hairline and a soft top light replace repeated metal fittings.
		_line(canvas, rect.position + Vector2(2, 1.5), Vector2(rect.end.x - 2, rect.position.y + 1.5), Color(1, 0.98, 0.91, 0.55))
		return
	if kind in ["button", "primary", "card"]:
		var light := GOLD if kind == "primary" else bg_color.lightened(0.24)
		_line(canvas, rect.position + Vector2(3, 1.5), Vector2(rect.end.x - 3, rect.position.y + 1.5), light)
		_line(canvas, Vector2(rect.position.x + 3, rect.end.y - 1.5), rect.end - Vector2(3, 1.5), border_color.darkened(0.16))
		if selected:
			_fill(canvas, PackedVector2Array([rect.position + Vector2(1, 2), rect.position + Vector2(4, 2), Vector2(rect.position.x + 4, rect.end.y - 2), Vector2(rect.position.x + 1, rect.end.y - 2)]), accent_color)
