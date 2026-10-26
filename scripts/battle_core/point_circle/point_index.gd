extends RefCounted

## W1 static point-clearance broadphase (2026-10-24).
##
## A conservative CLOSED-CELL candidate index over the immutable
## graph["inflated_rects"] list.  It answers exactly one question faster:
## "which inflated wall rectangles could possibly contain this point under the
## strict-interior predicate?"  The index never decides legality; it only
## narrows the candidate list, and the caller still applies the original
## _point_inside_rect_strict expression to the query point itself.
##
## Conservative inclusion rule.  Cell (i, j) covers the CLOSED rectangle
## [lo_x, hi_x] x [lo_y, hi_y] (the last row/column is clipped to bounds.end).
## It lists every wall rectangle R for which SOME point of that closed cell can
## satisfy the strict test:
##     p.x > R.position.x + tolerance and p.x < R.end.x - tolerance   (same y)
## The necessary conditions are
##     hi_x > R.position.x + tolerance and lo_x < R.end.x - tolerance
## and the rectangle is bucketed into every cell satisfying them.  The
## thresholds are widened by INCLUSION_MARGIN so double/float32 rounding of the
## rectangle arithmetic can only ADD candidates, never drop one.  This also
## covers merged-wall seams and points exactly on cell/rectangle edges, where
## touching must stay legal.  Consecutive cells share their boundary coordinate,
## so any query point belongs to a cell whose closed interval contains it.
##
## No coordinate quantization of RESULTS happens: the query point is passed
## unchanged to the exact predicate.  Cell size only trades build memory and
## candidate tests against bucket fan-out.
##
## Memory is two PackedInt32Array buffers (cell offsets + rectangle indices),
## so a query needs no allocation and no copy.  Lists preserve the ORIGINAL
## rectangle order because build fills them by ascending rectangle index.

const CELL_SIZE := 1.0
## Extra slack on every strict-interior threshold when bucketing.  Over-
## inclusion costs a predicate test; under-inclusion would change results.
const INCLUSION_MARGIN := 1e-4

var _origin := Vector2.ZERO
var _end := Vector2.ZERO
var _cell := CELL_SIZE
var _cols := 0
var _rows := 0
## Cell c owns _items[_offsets[c] .. _offsets[c + 1]).
var _offsets := PackedInt32Array()
var _items := PackedInt32Array()
var _rect_count := 0
var _build_us := 0
var _bytes := 0
var _queries := 0
var _rect_tests := 0
var _fallback_queries := 0


## Build the index once, after the graph's bounds and inflated rectangles are
## final.  An empty/degenerate rectangle list or bounds produces an EMPTY index
## (all zero spans), which the caller treats as "fall back to the full scan".
func build(rects: Array, bounds: Rect2, tolerance: float) -> void:
	var started := Time.get_ticks_usec()
	_origin = bounds.position
	_end = bounds.end
	_cell = CELL_SIZE
	_cols = 0
	_rows = 0
	_offsets = PackedInt32Array()
	_items = PackedInt32Array()
	_queries = 0
	_rect_tests = 0
	_fallback_queries = 0
	_rect_count = rects.size()
	var width := _end.x - _origin.x
	var height := _end.y - _origin.y
	if _rect_count <= 0 or width <= 0.0 or height <= 0.0:
		_build_us = Time.get_ticks_usec() - started
		_bytes = 0
		return
	_cols = maxi(1, int(ceil(width / _cell)))
	_rows = maxi(1, int(ceil(height / _cell)))
	var cells := _cols * _rows
	var counts := PackedInt32Array()
	counts.resize(cells)
	counts.fill(0)
	# Pass 1: count cell memberships in original rectangle order.
	var rect_index := 0
	while rect_index < _rect_count:
		var cell_rect: Rect2 = rects[rect_index]
		var span := _rect_cell_span(cell_rect, tolerance)
		if span.x >= 0:
			var row := span.y
			while row <= span.w:
				var base := row * _cols
				var col := span.x
				while col <= span.z:
					counts[base + col] += 1
					col += 1
				row += 1
		rect_index += 1
	# Prefix sum into per-cell offsets.
	_offsets.resize(cells + 1)
	_offsets[0] = 0
	var cell_index := 0
	while cell_index < cells:
		_offsets[cell_index + 1] = _offsets[cell_index] + counts[cell_index]
		cell_index += 1
	# Pass 2: fill by ascending rectangle index, so every cell list keeps the
	# original scan order.  The cursor copy is build-time only.
	var cursor := PackedInt32Array()
	cursor.resize(cells)
	cell_index = 0
	while cell_index < cells:
		cursor[cell_index] = _offsets[cell_index]
		cell_index += 1
	_items.resize(_offsets[cells])
	rect_index = 0
	while rect_index < _rect_count:
		var cell_rect: Rect2 = rects[rect_index]
		var span := _rect_cell_span(cell_rect, tolerance)
		if span.x >= 0:
			var row := span.y
			while row <= span.w:
				var base := row * _cols
				var col := span.x
				while col <= span.z:
					var cursor_index := base + col
					_items[cursor[cursor_index]] = rect_index
					cursor[cursor_index] += 1
					col += 1
				row += 1
		rect_index += 1
	_bytes = (_offsets.size() + _items.size()) * 4
	_build_us = Time.get_ticks_usec() - started


## Candidate span for a query point: x = first item position, y = one past the
## last.  (-1, -1) means "outside the indexed map bounds (including the EPS
## border), no usable index, or degenerate build: use the original full scan".
## The point is NOT modified or quantized; only its cell is looked up.
func cell_span(point: Vector2) -> Vector2i:
	_queries += 1
	if _cols <= 0 or _rows <= 0:
		_fallback_queries += 1
		return Vector2i(-1, -1)
	if point.x < _origin.x or point.x > _end.x:
		_fallback_queries += 1
		return Vector2i(-1, -1)
	if point.y < _origin.y or point.y > _end.y:
		_fallback_queries += 1
		return Vector2i(-1, -1)
	var col := clampi(int(floor((point.x - _origin.x) / _cell)), 0, _cols - 1)
	var row := clampi(int(floor((point.y - _origin.y) / _cell)), 0, _rows - 1)
	var index := row * _cols + col
	return Vector2i(_offsets[index], _offsets[index + 1])


## Original rectangle index at a candidate position.  Counts one local strict
## predicate test so the stats expose the real work, not the offered span.
func item_index(position: int) -> int:
	_rect_tests += 1
	return _items[position]


func stats() -> Dictionary:
	return {
		"build_us": _build_us,
		"bytes": _bytes,
		"queries": _queries,
		"rect_tests": _rect_tests,
		"fallback_queries": _fallback_queries,
		"cells": _cols * _rows,
		"items": _items.size(),
		"rects": _rect_count,
		"cell_size": _cell
	}


## Cell range [first_col, first_row, last_col, last_row] (inclusive) whose
## closed intervals can contain a point that is strictly inside `rect` with
## `tolerance`.  (-1, -1, -1, -1) means no cell can.  All comparisons are
## conservative: thresholds are widened by INCLUSION_MARGIN and the last
## cell's high edge is bounds.end (not the padded grid edge).
func _rect_cell_span(rect: Rect2, tolerance: float) -> Vector4i:
	var low_x := rect.position.x + tolerance - INCLUSION_MARGIN
	var high_x := rect.end.x - tolerance + INCLUSION_MARGIN
	var low_y := rect.position.y + tolerance - INCLUSION_MARGIN
	var high_y := rect.end.y - tolerance + INCLUSION_MARGIN
	# No point p in [origin, end] can satisfy p > low or p < high.
	if low_x >= _end.x or high_x <= _origin.x:
		return Vector4i(-1, -1, -1, -1)
	if low_y >= _end.y or high_y <= _origin.y:
		return Vector4i(-1, -1, -1, -1)
	var first_col := int(floor((low_x - _origin.x) / _cell))
	var last_col := int(ceil((high_x - _origin.x) / _cell)) - 1
	var first_row := int(floor((low_y - _origin.y) / _cell))
	var last_row := int(ceil((high_y - _origin.y) / _cell)) - 1
	first_col = clampi(first_col, 0, _cols - 1)
	last_col = clampi(last_col, 0, _cols - 1)
	first_row = clampi(first_row, 0, _rows - 1)
	last_row = clampi(last_row, 0, _rows - 1)
	if last_col < first_col or last_row < first_row:
		return Vector4i(-1, -1, -1, -1)
	return Vector4i(first_col, first_row, last_col, last_row)
