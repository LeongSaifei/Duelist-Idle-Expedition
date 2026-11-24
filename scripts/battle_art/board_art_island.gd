extends RefCounted
## A clipped apron and edge modules, entirely outside the logical battle rectangle.
const Art=preload("res://scripts/battle_art/board_art_config.gd")

static func build(map_data: Dictionary) -> Dictionary:
	var result:={"outline":PackedVector2Array(),"apron":[],"faces":[],"roots":[],"fragments":[],"ropes":[]}
	var settings:=Art.settings(map_data)
	if not settings.perimeter or settings.edge_style!="floating":return result
	var w:=float(map_data.width);var h:=float(map_data.height);var seed:=int(settings.seed)
	var corners:=[Vector2(-1.1,-1.05),Vector2(w+.65,-1.18),Vector2(w+1.3,-.3),Vector2(w+1.06,h+1.31),Vector2(w+.55,h+1.72),Vector2(-.72,h+1.86),Vector2(-1.33,h+1.10),Vector2(-1.08,-.4)]
	var marsh:=Art.is_marsh_island(settings) or not Art.field_theme(settings).is_empty()
	if marsh:
		corners=[Vector2(-.62,-1.22),Vector2(w+.54,-1.22),Vector2(w+1.02,-.73),Vector2(w+1.02,h+.94),Vector2(w+.47,h+1.48),Vector2(-.55,h+1.48),Vector2(-1.08,h+.92),Vector2(-1.08,-.75)]
	var phase:=float(posmod(seed,73))*.083
	var outline:=PackedVector2Array()
	var sides: Array[int]=[]
	for side in range(8):
		var a: Vector2=corners[side];var b: Vector2=corners[(side+1)%8]
		var count:=maxi(1,ceili(a.distance_to(b)))
		for step in range(count):
			var t:=float(step)/count
			var point:=a.lerp(b,t)
			# Shared endpoints prevent cracks; variation stays outside all gameplay cells.
			var bump:=sin(t*PI)*(.10+float(_noise(step,side,seed)%100)/550.0)
			if marsh:
				bump=sin(t*PI)*.045*sin(phase+t*TAU)
			var outward:=Vector2(b.y-a.y,a.x-b.x).normalized()
			point+=outward*bump
			outline.append(point);sides.append(side)
	result.outline=outline
	for y in range(-2,int(h)+3):
		for x in range(-2,int(w)+2):
			if x>=0 and x<w and y>=0 and y<h:continue
			var at:=Vector2(x,y)
			var square:=PackedVector2Array([at,at+Vector2.RIGHT,at+Vector2.ONE,at+Vector2.DOWN])
			for clipped in Geometry2D.intersect_polygons(outline,square):
				result.apron.append({"id":"ground/moss_%02d"%(_noise(x,y,seed)%4),"points":clipped,"cell":at})
	for i in range(outline.size()):
		var a: Vector2=outline[i];var b: Vector2=outline[(i+1)%outline.size()]
		var side:=sides[i]
		var da:=depth(a,w,h);var db:=depth(b,w,h)
		if marsh:
			da*=.86+.045*sin(a.x*1.57+phase)
			db*=.86+.045*sin(b.x*1.57+phase)
		var shift_a:=Vector2((w*.5-a.x)*.20,da)
		var shift_b:=Vector2((w*.5-b.x)*.20,db)
		var id:="island/front_%02d"%(_noise(i,side,seed)%6)
		var tint:=Color(.83,.85,.87)
		if side in [0,1,2,6,7] and not marsh:result.ropes.append({"a":a,"b":b})
		if side==0:
			id="island/lip_%02d"%(i%2);tint=Color(.82,.86,.87)
		elif side==1:id="island/corner_ne";tint=Color(.73,.79,.86)
		elif side==2:id="island/side_east";tint=Color(.73,.79,.86)
		elif side==6:id="island/side_west";tint=Color(.81,.85,.90)
		elif side==7:id="island/corner_nw";tint=Color(.81,.85,.90)
		elif side==3:id="island/corner_se"
		elif side==5:id="island/corner_sw"
		result.faces.append({"id":id,"points":PackedVector2Array([a,b,b+shift_b,a+shift_a]),"tint":tint,"side":side})

	return result

static func depth(point: Vector2,w: float,h: float) -> float:
	var progress:=clampf((point.y+.9)/(h+2.7),0.0,1.0)
	var amount:=lerpf(.18,2.4,pow(progress,1.15))
	return amount+.04*sin((point.x+.65)*TAU/maxf(2.0,w+1.3))*progress

static func _noise(x: int,y: int,seed: int) -> int:
	return absi((x*73856093 ^ y*19349663 ^ seed*83492791)&0x7fffffff)

## Develop the surface strip and the exposed face along the same perimeter.
## Texture seams and outlet cuts are split once in board space, never per frame.
static func edge_sections(island: Dictionary, wet: Dictionary, dims: Vector2i, seed: int, marsh: bool) -> Array:
	var outline: PackedVector2Array = island.outline
	var sections: Array = []
	if outline.is_empty():return sections
	var inner := PackedVector2Array()
	var perimeter := 0.0
	for i in outline.size():
		var at := outline[i]
		var incoming := (at-outline[(i-1+outline.size())%outline.size()]).normalized()
		var outgoing := (outline[(i+1)%outline.size()]-at).normalized()
		var n := Vector2(-outgoing.y,outgoing.x)
		var bisector := (n + Vector2(-incoming.y,incoming.x)).normalized()
		inner.append(at + bisector * (.38 / maxf(.5,bisector.dot(n))))
		perimeter += at.distance_to(outline[(i+1)%outline.size()])
	var mouths: Array[Rect2] = []
	var pad := .5 if marsh else .24
	for c: Vector2i in wet:
		if c.y==0:mouths.append(Rect2(c.x-pad,-2,1+2*pad,2))
		if c.y==dims.y-1:mouths.append(Rect2(c.x-pad,dims.y,1+2*pad,2))
		if c.x==0:mouths.append(Rect2(-2,c.y-pad,2,1+2*pad))
		if c.x==dims.x-1:mouths.append(Rect2(dims.x,c.y-pad,2,1+2*pad))
	var scale := maxf(2,2*roundf(perimeter/16.0))/perimeter
	var u := posmod(seed,257)/257.0
	for i in outline.size():
		var face: Dictionary = island.faces[i]
		var j := (i+1)%outline.size()
		var a := outline[i]
		var b := outline[j]
		var du := a.distance_to(b)*scale
		var cuts: Array[float] = [0.0,1.0]
		if floorf(u+du)>floorf(u):
			cuts.append((floorf(u)+1.0-u)/du)
		var bounds := Rect2(a,Vector2.ZERO).expand(b).grow(.42)
		var openings: Array[Rect2] = []
		for mouth in mouths:
			if not mouth.intersects(bounds):continue
			openings.append(mouth)
			for axis in 2:
				var delta := b[axis]-a[axis]
				if absf(delta)<.00001:continue
				for edge: float in [mouth.position[axis]-.4,mouth.position[axis],mouth.end[axis],mouth.end[axis]+.4]:
					var t := (edge-a[axis])/delta
					if t>0.0 and t<1.0:cuts.append(t)
		cuts.sort()
		for k in range(cuts.size()-1):
			var left := clampf(cuts[k],0,1)
			var right := clampf(cuts[k+1],0,1)
			if right-left<.00001:continue
			var p := a.lerp(b,left)
			var q := a.lerp(b,right)
			var midpoint := (p+q)*.5
			var cap := PackedVector2Array()
			if not openings.any(func(box: Rect2):return box.has_point(midpoint)):
				var inset_p := inner[i].lerp(inner[j],left)
				var inset_q := inner[i].lerp(inner[j],right)
				for box in openings:
					# Let the dry cap thin out towards an outlet instead of ending in a square.
					var dp := p.distance_to(p.clamp(box.position,box.end))
					var dq := q.distance_to(q.clamp(box.position,box.end))
					inset_p = p.lerp(inset_p,smoothstep(0.0,.4,dp))
					inset_q = q.lerp(inset_q,smoothstep(0.0,.4,dq))
				cap = PackedVector2Array([inset_p,inset_q,q,p])
			var bottom_a: Vector2 = face.points[3]
			var bottom_b: Vector2 = face.points[2]
			sections.append({"wall":PackedVector2Array([p,q,bottom_a.lerp(bottom_b,right),bottom_a.lerp(bottom_b,left)]),
				"cap":cap,"u0":pingpong(u+du*left,1.0),"u1":pingpong(u+du*right,1.0),"tint":face.tint})
		u += du
	return sections
