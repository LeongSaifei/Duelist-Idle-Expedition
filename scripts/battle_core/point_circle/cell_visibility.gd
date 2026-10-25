extends RefCounted
## Conservative closed-cell certificates for SOURCE -> navigation vertex only.
## Unknown=0; visible=1; blocked=2. Never interpolate or sample for classification.

const EPS := 1e-5
var states := PackedByteArray()
var _width := 0
var _height := 0
var _divisions := 1
var _nx := 0
var _ny := 0
var _count := 0
var _build_us := 0
var _clear_count := 0
var _blocked_count := 0
var _unknown_count := 0
var _clear_guard := 1e-6

func configure(width: int, height: int, vertices: Array, clear_rects: Array, divisions: int = 1) -> void:
	var started := Time.get_ticks_usec()
	_width = maxi(width, 0)
	_height = maxi(height, 0)
	_divisions = clampi(divisions, 1, 4)
	_nx = _width * _divisions
	_ny = _height * _divisions
	_count = vertices.size()
	states.resize(_nx * _ny * _count)
	states.fill(0)
	_clear_count = 0
	_blocked_count = 0
	_unknown_count = 0
	# Greater than float32 coordinate arithmetic noise on supported small maps.
	# On large coordinates the test becomes more conservative, never less.
	_clear_guard = maxf(1e-6, float(maxi(width, height)) * 4.0 / 8388608.0)
	for y in range(_ny):
		for x in range(_nx):
			var x0 := float(x) / _divisions
			var y0 := float(y) / _divisions
			var x1 := float(x + 1) / _divisions
			var y1 := float(y + 1) / _divisions
			var corners := PackedVector2Array([Vector2(x0,y0),Vector2(x1,y0),Vector2(x1,y1),Vector2(x0,y1)])
			var offset := (y * _nx + x) * _count
			for i in range(_count):
				var v: Vector2 = vertices[i]
				var state := 0
				if is_finite(v.x) and is_finite(v.y) and v.x >= 0.0 and v.y >= 0.0 and v.x <= _width and v.y <= _height:
					state = _classify(v,corners,x0,y0,x1,y1,clear_rects)
				states[offset+i] = state
				if state == 1:
					_clear_count += 1
				elif state == 2:
					_blocked_count += 1
				else:
					_unknown_count += 1
	_build_us = Time.get_ticks_usec() - started

func row_offset(source: Vector2) -> int:
	if _nx <= 0 or _ny <= 0 or _count == 0 or not is_finite(source.x) or not is_finite(source.y):
		return -1
	if source.x < 0.0 or source.y < 0.0 or source.x > _width or source.y > _height:
		return -1
	var x := mini(int(floor(source.x * _divisions)), _nx - 1)
	var y := mini(int(floor(source.y * _divisions)), _ny - 1)
	return (y * _nx + x) * _count

func stats() -> Dictionary:
	return {"build_us":_build_us,"bytes":states.size(),"cells":_nx*_ny,"vertices":_count,"divisions":_divisions,"clear":_clear_count,"blocked":_blocked_count,"unknown":_unknown_count,"clear_guard":_clear_guard}

func _classify(v: Vector2, corners: PackedVector2Array, x0: float, y0: float, x1: float, y1: float, rects: Array) -> int:
	var fan_points := corners.duplicate()
	fan_points.append(v)
	var hull: PackedVector2Array = Geometry2D.convex_hull(fan_points)
	var unknown := false
	for raw in rects:
		var rect: Rect2 = raw
		# A single common interior cross-section is a certificate for ALL rays.
		if _blocks_cell(v,corners,x0,y0,x1,y1,rect):
			return 2
		if not unknown and _fan_may_hit(hull,v,x0,y0,x1,y1,rect):
			unknown = true
	return 0 if unknown else 1

func _blocks_cell(v: Vector2, corners: PackedVector2Array, x0: float, y0: float, x1: float, y1: float, r: Rect2) -> bool:
	# rect is ALREADY EPS-shrunk. Extra guard covers the oracle's near-parallel
	# EPS branch and numeric error. All rays cross a fixed strict interior plane.
	var guard := maxf(4.0 * EPS, _clear_guard * 4.0)
	var lx: float = r.position.x + guard
	var hx: float = r.end.x - guard
	var ly: float = r.position.y + guard
	var hy: float = r.end.y - guard
	if lx >= hx or ly >= hy:
		return false
	var cx: float = (lx + hx) * 0.5
	if (v.x < cx - guard and x0 > cx + guard) or (v.x > cx + guard and x1 < cx - guard):
		var all_inside := true
		for p in corners:
			# Scalar double operations; do not reconstruct float32 intersection points.
			var hit: float = v.y + (cx - v.x) * (p.y - v.y) / (p.x - v.x)
			if hit <= ly or hit >= hy:
				all_inside = false
				break
		if all_inside:
			return true
	var cy: float = (ly + hy) * 0.5
	if (v.y < cy - guard and y0 > cy + guard) or (v.y > cy + guard and y1 < cy - guard):
		var all_inside := true
		for p in corners:
			var hit: float = v.x + (cy - v.y) * (p.x - v.x) / (p.y - v.y)
			if hit <= lx or hit >= hx:
				all_inside = false
				break
		if all_inside:
			return true
	return false

func _fan_may_hit(hull: PackedVector2Array, v: Vector2, x0: float, y0: float, x1: float, y1: float, r: Rect2) -> bool:
	# union_{p in cell} segment(v,p) = convex_hull(v,cell).
	# A separating axis between that hull and an ENLARGED wall proves clear.
	var lx: float = r.position.x - _clear_guard
	var hx: float = r.end.x + _clear_guard
	var ly: float = r.position.y - _clear_guard
	var hy: float = r.end.y + _clear_guard
	if maxf(v.x,x1) < lx or minf(v.x,x0) > hx or maxf(v.y,y1) < ly or minf(v.y,y0) > hy:
		return false
	for i in range(hull.size()-1):
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[i+1]
		var nx: float = -(b.y-a.y)
		var ny: float = b.x-a.x
		if nx == 0.0 and ny == 0.0:
			continue
		var fan_min := INF
		var fan_max := -INF
		for p in hull:
			var projection: float = p.x*nx + p.y*ny
			fan_min = minf(fan_min,projection)
			fan_max = maxf(fan_max,projection)
		var r_min: float = (lx if nx >= 0.0 else hx)*nx + (ly if ny >= 0.0 else hy)*ny
		var r_max: float = (hx if nx >= 0.0 else lx)*nx + (hy if ny >= 0.0 else ly)*ny
		var rounding_guard := (absf(nx)+absf(ny)+1.0)*1e-10
		if fan_max < r_min-rounding_guard or fan_min > r_max+rounding_guard:
			return false
	return true
