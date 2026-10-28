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


## Overlapping maximal-rectangle cover for strict-interior point collision.
## `merge` remains a disjoint cell partition; its rectangle interiors alone
## omit INTERNAL shared faces. A point on a grid edge needs both adjacent
## cells blocked, and a grid vertex needs all four. Each such 2x1 / 1x2 / 2x2
## neighborhood is contained in a maximal filled rectangle, so the union of
## these OPEN rectangle interiors is exactly the wall union's interior.
## Nothing expands into floor cells, so exposed wall faces stay touchable.
##
## Enumerate row intervals and their maximal common horizontal runs. A run
## is emitted only when it cannot extend up or down. Horizontal maximality
## already follows from the run. Work is O(height^2 * width), done ONCE at
## map configure; collision/visibility/cache hot paths remain unchanged.
static func collision_cover(rows: Array, width: int, height: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var columns := maxi(width, 0)
	var lines := maxi(height, 0)
	if columns == 0 or lines == 0 or rows.is_empty():
		return out
	var cells: Array[PackedByteArray] = []
	for y in range(lines):
		var row := PackedByteArray()
		row.resize(columns)
		row.fill(0)
		var text := _row_text(rows[y]) if y < rows.size() else ""
		for x in range(mini(text.length(), columns)):
			if text[x] == "#": row[x] = 1
		cells.append(row)
	for top in range(lines):
		var common := PackedByteArray()
		common.resize(columns)
		common.fill(1)
		for bottom in range(top, lines):
			var any_wall := false
			for x in range(columns):
				common[x] = common[x] & cells[bottom][x]
				any_wall = any_wall or common[x] != 0
			if not any_wall: break
			var x := 0
			while x < columns:
				if common[x] == 0:
					x += 1
					continue
				var left := x
				while x < columns and common[x] != 0: x += 1
				var extends_up := top > 0
				var extends_down := bottom + 1 < lines
				for col in range(left, x):
					if extends_up and cells[top - 1][col] == 0: extends_up = false
					if extends_down and cells[bottom + 1][col] == 0: extends_down = false
					if not extends_up and not extends_down: break
				if not extends_up and not extends_down:
					out.append(Rect2(float(left), float(top), float(x - left), float(bottom - top + 1)))
	return out


static func _row_text(raw: Variant) -> String:
	if typeof(raw) == TYPE_STRING:
		return raw
	return ""
