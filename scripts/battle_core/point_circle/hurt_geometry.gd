extends RefCounted
## Hurt shapes never inflate navigation obstacles. All distances are world/grid units.
const EPS := 1.0e-5
static func shape_of(unit: Dictionary) -> String:
	return String(unit.get("hurt_shape", "circle"))
static func radius_of(unit: Dictionary) -> float:
	var raw = unit.get("hurt_radius", null)
	if typeof(raw)==TYPE_FLOAT or typeof(raw)==TYPE_INT:
		var value := float(raw)
		if is_finite(value) and value>0.0:return value
	var size = unit.get("body_size", Vector2(0.6,0.6))
	if typeof(size)==TYPE_VECTOR2:return maxf(0.0,minf(size.x,size.y)*0.5)
	return 0.3
static func half_of(unit: Dictionary) -> Vector2:
	if shape_of(unit)!="rect":return Vector2.ZERO
	var size = unit.get("body_size", Vector2(0.6,0.6))
	if typeof(size)==TYPE_VECTOR2:return Vector2(maxf(size.x,0.0),maxf(size.y,0.0))*0.5
	return Vector2(0.3,0.3)
static func attack_reach(unit: Dictionary, target: Dictionary) -> float:
	return maxf(float(unit.get("range",0.0)),0.0)+(radius_of(target) if shape_of(target)=="circle" else 0.0)
static func edge_distance(point: Vector2, target: Dictionary) -> float:
	var center: Vector2 = target["position"]
	if shape_of(target)=="circle":return maxf(0.0,point.distance_to(center)-radius_of(target))
	return sqrt(_box_distance_sq(point,center,half_of(target)))
static func can_attack(unit: Dictionary, target: Dictionary) -> bool:
	var first = unit.get("position", null)
	var second = target.get("position", null)
	if typeof(first)!=TYPE_VECTOR2 or typeof(second)!=TYPE_VECTOR2:return false
	if not _finite(first) or not _finite(second):return false
	var reach := attack_reach(unit,target)+EPS
	if shape_of(target)=="circle":return first.distance_squared_to(second)<=reach*reach
	return _box_distance_sq(first,second,half_of(target))<=reach*reach
static func area_hits(center: Vector2, radius: float, target: Dictionary) -> bool:
	var position: Vector2 = target["position"]
	var reach := maxf(0.0,radius)+EPS
	if shape_of(target)=="circle":
		reach+=radius_of(target)
		return center.distance_squared_to(position)<=reach*reach
	return _box_distance_sq(center,position,half_of(target))<=reach*reach
## Earliest segment contact, inclusive tangency; INF means no hit. Arrow is a point.
static func swept_hit_fraction(first: Vector2, second: Vector2, target: Dictionary) -> float:
	var center: Vector2 = target["position"]
	var delta := second-first
	if shape_of(target)=="circle":
		var radius := radius_of(target)+EPS
		# Scalar float arithmetic retains double precision between operations;
		# Vector2.dot/length_squared would round their intermediates to real_t.
		var ox := float(first.x)-float(center.x)
		var oy := float(first.y)-float(center.y)
		var dx := float(second.x)-float(first.x)
		var dy := float(second.y)-float(first.y)
		var c := ox*ox+oy*oy-radius*radius
		if c<=0.0:return 0.0
		var a := dx*dx+dy*dy
		if a<=1e-18:return INF
		var b := ox*dx+oy*dy
		if b>=0.0:return INF
		var disc := b*b-a*c
		var disc_slack := 1e-12*maxf(1.0,maxf(b*b,absf(a*c)))
		if disc < -disc_slack:return INF
		# Rationalized smaller root avoids cancellation just outside the circle.
		var denominator := -b+sqrt(maxf(0.0,disc))
		var root := c/denominator if denominator>0.0 else (-b)/a
		if root < -1e-9 or root > 1.0+1e-9:return INF
		return clampf(root,0.0,1.0)
	var half := half_of(target)+Vector2(EPS,EPS)
	var lo := 0.0
	var hi := 1.0
	for axis in range(2):
		var offset: float = first[axis]-center[axis]
		var movement: float = delta[axis]
		if absf(movement)<=1e-12:
			if absf(offset)>half[axis]:return INF
		else:
			var a: float = (-half[axis]-offset)/movement
			var b: float = (half[axis]-offset)/movement
			lo=maxf(lo,minf(a,b))
			hi=minf(hi,maxf(a,b))
			if lo>hi:return INF
	return clampf(lo,0.0,1.0)
static func _box_distance_sq(point: Vector2, center: Vector2, half: Vector2) -> float:
	var dx := maxf(absf(point.x-center.x)-half.x,0.0)
	var dy := maxf(absf(point.y-center.y)-half.y,0.0)
	return dx*dx+dy*dy
static func _finite(point: Vector2) -> bool:
	return is_finite(point.x) and is_finite(point.y)
