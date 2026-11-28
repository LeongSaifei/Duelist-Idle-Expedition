extends RefCounted
## Optional map annotation. This describes existing walkable cells for presentation.
## The movement system reads terrain regardless of the presence of crossings.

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
