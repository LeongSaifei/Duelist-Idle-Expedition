extends RefCounted
## W1 exact deterministic wall merger for the square prototype.
##
## Each '#' character in `rows` is one blocked 1x1 cell. `merge` returns
## positive-integer Rect2s that cover exactly those cells, without overlap or
## filling non-wall holes. Wall geometry is block-only: no EPS, clipping or
## gameplay rules live here.
##
## The algorithm takes each row's maximal '#' run and extends the matching run
## from the previous row only when its x interval is identical. That yields
## deterministic n x m, n x 1 and 1 x m rectangles in O(width * height); a
## globally minimal rectangle decomposition is not required by the contract.


## Merge the blocked ('#') cells of `rows` into exact integer rectangles.
## Missing or non-string rows/cells are treated as unblocked. Cells outside
## `width` x `height` are ignored.
static func merge(rows: Array, width: int, height: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var columns: int = maxi(width, 0)
	var lines: int = maxi(height, 0)
	if columns == 0 or lines == 0 or rows.is_empty():
		return out

	var rows_to_read: int = mini(lines, rows.size())
	# start x -> [end x, index in out] for runs extendable from the last row.
	var previous: Dictionary = {}

	for y in range(rows_to_read):
		var line: String = _row_text(rows[y])
		var line_length: int = mini(columns, line.length())
		var current: Dictionary = {}
		var x: int = 0

		while x < line_length:
			if line[x] != "#":
				x += 1
				continue

			var start: int = x
			while x < line_length and line[x] == "#":
				x += 1

			var rect_index: int = -1
			if previous.has(start):
				var prior: Array = previous[start]
				if int(prior[0]) == x:
					rect_index = int(prior[1])

			if rect_index >= 0:
				var grown: Rect2 = out[rect_index]
				grown.size.y += 1.0
				out[rect_index] = grown
			else:
				rect_index = out.size()
				out.append(Rect2(float(start), float(y), float(x - start), 1.0))

			current[start] = [x, rect_index]

		previous = current

	return out


static func _row_text(raw: Variant) -> String:
	if typeof(raw) == TYPE_STRING:
		return raw
	return ""
