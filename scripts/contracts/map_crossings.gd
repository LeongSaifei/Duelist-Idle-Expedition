extends RefCounted
## Optional map crossing contract shared by core navigation and presentation.
## Entries with kind=="bridge" narrow the walkable corridor inside each bridge
## cell to [BRIDGE_CORRIDOR_MIN, BRIDGE_CORRIDOR_MAX] along the cross-bridge
## axis so simulated trajectories stay on the painted bridge deck, while
## map.visual remains strictly presentation-only.

# Shared walkable cross-axis band inside a bridge cell [0, 1].
# Matches painted plank/stone deck surfaces across fieldwork and marsh_ferry
# themes (excluding top railings and bottom drop-skirts) while keeping the
# deployment center (0.5) strictly clear.
const BRIDGE_CORRIDOR_MIN := 0.28
const BRIDGE_CORRIDOR_MAX := 0.64

static func _integer(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)==floor(float(value))

static func _terrain(map: Dictionary, cell: Vector2i) -> String:
	if not Rect2i(0,0,int(map.width),int(map.height)).has_point(cell):return ""
	var rows=map.get("terrain",[])
	if rows is Array and rows.is_empty():return "."
	if not rows is Array or cell.y>=rows.size() or not rows[cell.y] is String or cell.x>=rows[cell.y].length():return ""
	return rows[cell.y][cell.x]

# Call with validated entries (the file decoder bounds the span before allocating).
static func cells_of(entry: Dictionary) -> Array[Vector2i]:
	var first:=Vector2i(int(entry.cell[0]),int(entry.cell[1]))
	var step:=Vector2i.RIGHT if entry.direction=="horizontal" else Vector2i.DOWN
	var cells: Array[Vector2i]=[]
	for i in int(entry.get("span",1)):cells.append(first+step*i)
	return cells

static func decode(map: Dictionary, errors: Array[String]) -> Array[Dictionary]:
	var entries: Array[Dictionary]=[]
	var occupied: Dictionary={}
	if not map.crossings is Array:
		errors.append(GameText.interface("map_crossings.decode"))
		return entries
	for entry in map.crossings:
		if not entry is Dictionary or entry.get("kind") not in ["bridge","land"] or entry.get("direction") not in ["horizontal","vertical"]:
			errors.append(GameText.interface("map_crossings.decode_2"))
			continue
		var coord=entry.get("cell")
		var span=entry.get("span",1)
		var horizontal: bool=entry.direction=="horizontal"
		var limit:=int(map.width if horizontal else map.height)
		if not coord is Array or coord.size()!=2 or not _integer(coord[0]) or not _integer(coord[1]) or not _integer(span) or span<1 or span>limit:
			errors.append(GameText.interface("map_crossings.decode_3"))
			continue
		if coord[0]<0 or coord[1]<0 or coord[0]>=map.width or coord[1]>=map.height:
			errors.append(GameText.interface("map_crossings.decode_4"))
			continue
		for name in entry:
			if name not in ["kind","cell","direction","span"]:errors.append(GameText.interface("map_crossings.decode_5")+str(name))
		var cells:=cells_of(entry)
		for cell in cells:
			if _terrain(map,cell)!="." or occupied.has(cell):
				errors.append(GameText.interface("map_crossings.decode_6")%cell)
				break
		for cell in cells:occupied[cell]=true
		entries.append({"kind":entry.kind,"cells":cells,"horizontal":horizontal})
	# Ambiguous or invalid annotations must never produce a partial deck.
	if not errors.is_empty():entries.clear()
	return entries

# Conservative legacy signature: a one-cell opening in a single-cell straight stream.
# Both arms must reach opposing map edges, without bends, branches, pools or a second cut.
static func _open_arm(map: Dictionary, start: Vector2i, along: Vector2i, across: Vector2i) -> bool:
	var cell:=start+along
	var length:=0
	while _terrain(map,cell)=="#":
		if _terrain(map,cell-across)!="." or _terrain(map,cell+across)!=".":return false
		length+=1
		cell+=along
	return length>=2 and _terrain(map,cell)==""

static func legacy_axis(map: Dictionary, cell: Vector2i) -> Vector2i:
	for flow: Vector2i in [Vector2i.DOWN,Vector2i.RIGHT]:
		var across:=Vector2i(flow.y,flow.x)
		if _terrain(map,cell-flow)!="#" or _terrain(map,cell+flow)!="#":continue
		if _terrain(map,cell-across)!="." or _terrain(map,cell+across)!=".":continue
		if _open_arm(map,cell,flow,across) and _open_arm(map,cell,-flow,across):return across
	return Vector2i.ZERO


## Returns obstacle rectangles for explicit map.crossings bridges that narrow
## each bridge span to [BRIDGE_CORRIDOR_MIN, BRIDGE_CORRIDOR_MAX] across its
## width and seal seams against adjacent '#' water walls without blocking any
## walkable land cells.
static func bridge_guardrail_rects(map: Dictionary) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not map.has("crossings"):
		return rects
	var errors: Array[String] = []
	var entries := decode(map, errors)
	if not errors.is_empty():
		return rects
	for entry in entries:
		if entry.kind != "bridge":
			continue
		var cells: Array[Vector2i] = entry.cells
		if cells.is_empty():
			continue
		var first: Vector2i = cells[0]
		var span := float(cells.size())
		if entry.horizontal:
			var y := float(first.y)
			rects.append(Rect2(float(first.x), y, span, BRIDGE_CORRIDOR_MIN))
			rects.append(Rect2(float(first.x), y + BRIDGE_CORRIDOR_MAX, span, 1.0 - BRIDGE_CORRIDOR_MAX))
			# Seal the horizontal seam where each bridge cell touches '#' water above or below
			# by overlapping the already-blocked water cell (uses existing cell grid lines).
			for cell in cells:
				if _terrain(map, cell + Vector2i.UP) == "#":
					rects.append(Rect2(float(cell.x), float(cell.y) - 1.0, 1.0, 1.0 + BRIDGE_CORRIDOR_MIN))
				if _terrain(map, cell + Vector2i.DOWN) == "#":
					rects.append(Rect2(float(cell.x), float(cell.y) + BRIDGE_CORRIDOR_MAX, 1.0, 2.0 - BRIDGE_CORRIDOR_MAX))
		else:
			var x := float(first.x)
			rects.append(Rect2(x, float(first.y), BRIDGE_CORRIDOR_MIN, span))
			rects.append(Rect2(x + BRIDGE_CORRIDOR_MAX, float(first.y), 1.0 - BRIDGE_CORRIDOR_MAX, span))
			for cell in cells:
				if _terrain(map, cell + Vector2i.LEFT) == "#":
					rects.append(Rect2(float(cell.x) - 1.0, float(cell.y), 1.0 + BRIDGE_CORRIDOR_MIN, 1.0))
				if _terrain(map, cell + Vector2i.RIGHT) == "#":
					rects.append(Rect2(float(cell.x) + BRIDGE_CORRIDOR_MAX, float(cell.y), 2.0 - BRIDGE_CORRIDOR_MAX, 1.0))
	return rects
