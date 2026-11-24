extends RefCounted
## Visual drainage on the resolved wet footprint, including water under decks.
const SIDES := [Vector2i.DOWN, Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP]

static func build(wet: Dictionary, dims: Vector2i) -> Dictionary:
	var result := {"vectors":{}, "levels":{}, "outlets":{}}
	var bounds := Rect2i(Vector2i.ZERO,dims)
	var visited := {}
	for start: Vector2i in wet:
		if visited.has(start):continue
		var cells: Array[Vector2i] = [start]
		var mouths := {}
		visited[start] = true
		var i := 0
		while i < cells.size():
			var cell := cells[i]
			i += 1
			for dir: Vector2i in SIDES:
				var next := cell + dir
				if not bounds.has_point(next):
					if not mouths.has(dir):mouths[dir] = []
					mouths[dir].append(cell)
				elif wet.has(next) and not visited.has(next):
					visited[next] = true
					cells.append(next)
		_drain(cells,mouths,result)
	return result

static func _drain(cells: Array[Vector2i], mouths: Dictionary, result: Dictionary) -> void:
	if mouths.is_empty():
		for cell in cells:
			result.vectors[cell] = Vector2.ZERO
			result.levels[cell] = 0
		return
	# Layouts have no elevation. Prefer the front edge, then east, west and back.
	# For a U returning to a single side, leave the first disconnected opening as an inlet.
	var side: Vector2i
	for candidate: Vector2i in SIDES:
		if mouths.has(candidate):
			side = candidate
			break
	var ends: Array = mouths[side].duplicate()
	var axis := 0 if side.y else 1
	ends.sort_custom(func(a: Vector2i,b: Vector2i):return a[axis] < b[axis])
	var single_inlet := mouths.size()==1 and side in [Vector2i.UP,Vector2i.LEFT]
	if mouths.size()==1:
		for i in range(1,ends.size()):
			if ends[i][axis] > ends[i-1][axis]+1:
				single_inlet = false
				ends = ends.slice(i)
				break
	var queue: Array = ends.duplicate()
	var distance := {}
	for cell in ends:
		if not single_inlet:result.outlets[cell] = side
		distance[cell] = 0
	var i := 0
	var members := {}
	for cell in cells:members[cell] = true
	while i < queue.size():
		var cell: Vector2i = queue[i]
		i += 1
		for dir: Vector2i in SIDES:
			var next := cell+dir
			if members.has(next) and not distance.has(next):
				distance[next] = int(distance[cell])+1
				queue.append(next)
	for cell in cells:
		var level: int = distance[cell]
		var slope := Vector2.ZERO
		var descent := Vector2.ZERO
		for dir: Vector2i in SIDES:
			var next := cell+dir
			if distance.has(next):
				var drop := (level-int(distance[next]))*(-1 if single_inlet else 1)
				slope += Vector2(dir)*drop
				if drop>0:descent = Vector2(dir)
		if result.outlets.has(cell):
			slope += Vector2(side)*2
			descent = Vector2(side)
		elif single_inlet and level == 0:slope -= Vector2(side)
		elif slope.is_zero_approx():slope = descent
		result.vectors[cell] = slope.normalized()
		result.levels[cell] = level if single_inlet else -level

## Filtered premultiplied vector/potential field. Dry texels contribute zero weight.
## Extend each opening normally across the apron, exactly as its water mesh does.
static func texture_data(river: Dictionary, dims: Vector2i) -> Image:
	var image := Image.create(dims.x+4,dims.y+4,false,Image.FORMAT_RGBAF)
	image.fill(Color(0,0,0,0))
	var bounds := Rect2i(Vector2i.ZERO,dims)
	for cell: Vector2i in river.vectors:
		var v: Vector2 = river.vectors[cell]
		var level: int = river.levels[cell]
		var texel := cell+Vector2i(2,2)
		image.set_pixelv(texel,Color(v.x,v.y,level,1))
		for dir: Vector2i in SIDES:
			if bounds.has_point(cell+dir):continue
			var sign_flow := 1 if river.outlets.get(cell,Vector2i.ZERO)==dir else -1
			for step in [1,2]:
				image.set_pixelv(texel+dir*step,Color(dir.x*sign_flow,dir.y*sign_flow,level+step*sign_flow,1))
	return image

## Recover only the clipped water polygon edges that lie on the island silhouette.
## Endpoints share the lip exactly, including bevels and partial-width corner mouths.
static func falls(mouths: Array, faces: Array, outlets: Dictionary) -> Array:
	var strips := []
	for mouth in mouths:
		if outlets.get(mouth.cell,Vector2i.ZERO)!=mouth.dir:continue
		var polygon: PackedVector2Array = mouth.points
		for face: Dictionary in faces:
			var wall: PackedVector2Array = face.points
			var axis := wall[1]-wall[0]
			var normal := Vector2(axis.y,-axis.x).normalized()
			if normal.dot(Vector2(mouth.dir))<=.1:continue
			for i in polygon.size():
				var a := polygon[i]
				var b := polygon[(i+1)%polygon.size()]
				if a.distance_squared_to(b)<.000001:continue
				if Geometry2D.get_closest_point_to_segment(a,wall[0],wall[1]).distance_squared_to(a)>.0000001:continue
				if Geometry2D.get_closest_point_to_segment(b,wall[0],wall[1]).distance_squared_to(b)>.0000001:continue
				var base := PackedVector2Array()
				var shoulder := PackedVector2Array()
				for p in [a,b]:
					var t := clampf((Vector2(p)-wall[0]).dot(axis)/axis.length_squared(),0,1)
					var foot := wall[3].lerp(wall[2],t)
					var drop := maxf(.62,foot.y-p.y)*.97
					# Side outlets clear the overhang before dropping vertically.
					shoulder.append(Vector2(p)+Vector2(mouth.dir.x*.29,drop*.30))
					base.append(Vector2(p)+Vector2(mouth.dir.x*.41,drop))
				var u := Vector2.RIGHT if mouth.dir.y else Vector2.DOWN
				strips.append({"points":PackedVector2Array([a,b,base[1],base[0]]),"shoulder":shoulder,"u":Vector2(a.dot(u),b.dot(u)),"cell":mouth.cell,"dir":mouth.dir})
	# Interpolate true distance to the lip over each outlet apron polygon. Its
	# highlight can then reach the same top vertices used by the falling sheet.
	var lips := {}
	for strip in strips:
		if not lips.has(strip.cell):lips[strip.cell] = []
		lips[strip.cell].append(strip.points)
	for mouth in mouths:
		if not lips.has(mouth.cell) or outlets[mouth.cell]!=mouth.dir:continue
		var colors := PackedColorArray()
		for p in mouth.points:
			var distance := 2.
			for points: PackedVector2Array in lips[mouth.cell]:
				var near := Geometry2D.get_closest_point_to_segment(p,points[0],points[1])
				distance = minf(distance,near.distance_to(p))
			colors.append(Color(1,0,distance*.5,1))
		mouth.lip_colors = colors
	return strips
