extends RefCounted
## Revalidated blocking-rectangle hints; the cache NEVER stores a visibility bool.
const Geometry := preload("res://scripts/battle_core/point_circle/geometry.gd")
const EPS := 1e-5
var _width := 0
var _height := 0
var _vertices: Array = []
var _valid := PackedByteArray()
var _rects: Array = []
var _lo_x := PackedFloat64Array()
var _lo_y := PackedFloat64Array()
var _hi_x := PackedFloat64Array()
var _hi_y := PackedFloat64Array()
var _hints := PackedInt32Array()
var _hint_hits := 0
var _hint_misses := 0
var _full_scans := 0
var _exact_tests := 0
var _queries := 0

func configure(width: int,height: int,vertices: Array,clear_rects: Array) -> void:
	_width=maxi(width,0)
	_height=maxi(height,0)
	_vertices=vertices.duplicate()
	_rects=clear_rects.duplicate()
	_lo_x.resize(_rects.size()); _lo_y.resize(_rects.size())
	_hi_x.resize(_rects.size()); _hi_y.resize(_rects.size())
	for j in range(_rects.size()):
		var rect: Rect2 = _rects[j]
		_lo_x[j] = rect.position.x; _lo_y[j] = rect.position.y
		_hi_x[j] = rect.end.x; _hi_y[j] = rect.end.y
	_hints.resize(_width*_height*_vertices.size())
	_hints.fill(-1)
	_valid.resize(_vertices.size())
	for i in range(_vertices.size()):
		var v: Vector2 = _vertices[i]
		_valid[i]=int(is_finite(v.x) and is_finite(v.y) and v.x >= -EPS and v.y >= -EPS and v.x <= _width+EPS and v.y <= _height+EPS)
	_hint_hits=0
	_hint_misses=0
	_full_scans=0
	_exact_tests=0
	_queries=0

func row_offset(source:Vector2) -> int:
	if _width<=0 or _height<=0 or _vertices.is_empty() or not is_finite(source.x) or not is_finite(source.y):
		return -1
	if source.x<0.0 or source.y<0.0 or source.x>_width or source.y>_height:
		return -1
	return (mini(int(floor(source.y)),_height-1)*_width+mini(int(floor(source.x)),_width-1))*_vertices.size()

func clear(source:Vector2,vertex_index:int,row:int) -> bool:
	_queries+=1
	if _valid[vertex_index]==0:
		return false
	var b:Vector2=_vertices[vertex_index]
	var min_x:=minf(source.x,b.x)
	var max_x:=maxf(source.x,b.x)
	var min_y:=minf(source.y,b.y)
	var max_y:=maxf(source.y,b.y)
	var slot:=row+vertex_index
	var hint:=int(_hints[slot])
	if hint>=0:
		var rect:Rect2=_rects[hint]
		if max_x>_lo_x[hint] and min_x<_hi_x[hint] and max_y>_lo_y[hint] and min_y<_hi_y[hint]:
			_exact_tests+=1
			if Geometry.segment_hits_open_rect(source,b,rect):
				_hint_hits+=1
				return false
		_hint_misses+=1
	_full_scans+=1
	for i in range(_rects.size()):
		if i==hint:
			continue
		var rect:Rect2=_rects[i]
		if max_x<=_lo_x[i] or min_x>=_hi_x[i] or max_y<=_lo_y[i] or min_y>=_hi_y[i]:
			continue
		_exact_tests+=1
		if Geometry.segment_hits_open_rect(source,b,rect):
			_hints[slot]=i
			return false
	_hints[slot]=-1
	return true

func stats() -> Dictionary:
	return {"queries":_queries,"hint_hits":_hint_hits,"hint_misses":_hint_misses,"full_scans":_full_scans,"exact_tests":_exact_tests,"bytes":_hints.size()*4+_valid.size(),"slots":_hints.size(),"wall_scalar_bytes":32*_rects.size()}


## Same source and table row for the whole ascending vertex pass. The output
## buffers are populated locally and returned once (Packed arrays use COW).
func attach_batch(source: Vector2, row: int, states: PackedByteArray, cell_row: int) -> Dictionary:
	var count := _vertices.size()
	var direct_dist := PackedFloat64Array()
	direct_dist.resize(count); direct_dist.fill(INF)
	var direct_first := PackedInt32Array()
	direct_first.resize(count); direct_first.fill(-1)
	var any := false
	# v26: visible vertices appended in this same ascending index pass.
	var starts: Array[int] = []
	var proven_clear := 0
	var proven_blocked := 0
	var fallback := 0
	for index in range(count):
		var b: Vector2 = _vertices[index]
		var state := int(states[cell_row + index]) if cell_row >= 0 else 0
		if state == 2:
			proven_blocked += 1
			continue
		var visible := state == 1
		if visible:
			proven_clear += 1
		else:
			fallback += 1
			_queries += 1
			if _valid[index] == 0:
				continue
			var min_x := minf(source.x,b.x)
			var max_x := maxf(source.x,b.x)
			var min_y := minf(source.y,b.y)
			var max_y := maxf(source.y,b.y)
			var slot := row + index
			var hint := int(_hints[slot])
			var hint_blocked := false
			if hint >= 0:
				var rect: Rect2 = _rects[hint]
				if max_x>_lo_x[hint] and min_x<_hi_x[hint] and max_y>_lo_y[hint] and min_y<_hi_y[hint]:
					_exact_tests += 1
					if Geometry.segment_hits_open_rect(source,b,rect):
						_hint_hits += 1
						hint_blocked = true
				if hint_blocked:
					continue
				_hint_misses += 1
			_full_scans += 1
			visible = true
			for i in range(_rects.size()):
				if i == hint:
					continue
				var rect: Rect2 = _rects[i]
				if max_x<=_lo_x[i] or min_x>=_hi_x[i] or max_y<=_lo_y[i] or min_y>=_hi_y[i]:
					continue
				_exact_tests += 1
				if Geometry.segment_hits_open_rect(source,b,rect):
					_hints[slot] = i
					visible = false
					break
			if visible:
				_hints[slot] = -1
		if visible:
			direct_dist[index] = source.distance_to(b)
			direct_first[index] = index
			starts.append(index)
			any = true
	return {"dist":direct_dist,"first":direct_first,"any":any,"starts":starts,
		"proven_clear":proven_clear,"proven_blocked":proven_blocked,"fallback":fallback}
