@tool
extends StyleBox
## Scalable lacquer edges and metal corner fittings. Decoration stays in the
## existing content margins; building hit areas continue using StyleBoxEmpty.
@export_enum("panel", "window", "button", "primary", "field", "card", "focus") var kind := "panel"
@export var bg_color := Color("eee4cc")
@export var border_color := Color("927653")
@export var accent_color := Color("a34e39")
@export var selected := false
const GOLD := Color("c5aa76")
const LIGHT := Color("f6e8c7")
const INK := Color("574336")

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

func _diamond(canvas: RID, center: Vector2, radius: float, color: Color) -> void:
	_fill(canvas, PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)

func _fitting(canvas: RID, origin: Vector2, direction: Vector2, extent: float) -> void:
	var local := [Vector2(0, 4), Vector2(4, 0), Vector2(extent, 0), Vector2(extent, 3), Vector2(6, 3), Vector2(3, 6), Vector2(3, extent), Vector2(0, extent)]
	var points := PackedVector2Array()
	for point in local:
		points.append(origin + point * direction)
	_fill(canvas, points, accent_color.darkened(0.18))
	_stroke(canvas, points, GOLD)
	_diamond(canvas, origin + Vector2(5, 5) * direction, 1.5, LIGHT)
	_line(canvas, origin + Vector2(8, 1.5) * direction, origin + Vector2(extent - 2, 1.5) * direction, LIGHT)
	_line(canvas, origin + Vector2(1.5, 8) * direction, origin + Vector2(1.5, extent - 2) * direction, LIGHT)

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x < 4 or rect.size.y < 4:
		return
	var large := kind == "window"
	var panel := large or kind == "panel"
	var cut := 6.0 if large else (4.0 if panel else 3.0)
	var edge := rect.grow(-0.5)
	var shape := _shape(edge, cut)
	_fill(canvas, shape, bg_color)
	_stroke(canvas, shape, border_color.darkened(0.35))
	if kind == "focus":
		_stroke(canvas, _shape(rect.grow(-1.5), cut), accent_color)
		return
	# A bright outer bevel and darker lower edge give a shallow lacquer relief.
	_stroke(canvas, _shape(rect.grow(-1.5), maxf(1, cut - 1)), GOLD if kind == "primary" else border_color.lightened(0.25))
	var inset := 6.0 if large else (3.0 if panel else 2.5)
	if rect.size.x > inset * 2 + 4 and rect.size.y > inset * 2 + 4:
		_stroke(canvas, _shape(rect.grow(-inset), 2.0), GOLD if kind == "primary" else border_color.lightened(0.35))
		if panel:
			_stroke(canvas, _shape(rect.grow(-inset - 1), 1.0), LIGHT.darkened(0.04))
	var bottom := rect.end.y - 2.5
	_line(canvas, Vector2(rect.position.x + cut, bottom), Vector2(rect.end.x - cut, bottom), border_color.darkened(0.22))
	if panel:
		var extent := 14.0 if large else minf(7.0, get_margin(SIDE_LEFT) - 1)
		if extent >= 6 and rect.size.x > extent * 3 and rect.size.y > extent * 3:
			for entry in [[rect.position + Vector2(2.5, 2.5), Vector2.ONE], [Vector2(rect.end.x - 2.5, rect.position.y + 2.5), Vector2(-1, 1)], [rect.end - Vector2(2.5, 2.5), Vector2(-1, -1)], [Vector2(rect.position.x + 2.5, rect.end.y - 2.5), Vector2(1, -1)]]:
				_fitting(canvas, entry[0], entry[1], extent)
		if large and rect.size.x > 180:
			var crest := Vector2(rect.get_center().x, rect.position.y + 7)
			_line(canvas, crest + Vector2(-31, 0), crest + Vector2(-8, 0), GOLD)
			_line(canvas, crest + Vector2(8, 0), crest + Vector2(31, 0), GOLD)
			_diamond(canvas, crest, 4, accent_color)
			_diamond(canvas, crest, 1.5, LIGHT)
	elif kind in ["button", "primary", "card"]:
		# Small corner pins sit outside the label/icon area, even at 28px height.
		var pin := GOLD if kind == "primary" else border_color.darkened(0.08)
		_diamond(canvas, rect.position + Vector2(3.5, 3.5), 1, pin)
		_diamond(canvas, rect.end - Vector2(3.5, 3.5), 1, pin)
		if selected:
			_line(canvas, rect.position + Vector2(2, 6), Vector2(rect.position.x + 2, rect.end.y - 6), accent_color)
