extends RefCounted
## 单个预览任务/整关帧流专属的导航预处理结果。只在所属后台线程中使用。
## 保存初次 prepare 后、任何查询前的静态快照；每波复制到独立 terrain。
## 不共享模拟器、目标/来源缓存、阻挡提示、点索引计数或可变 graph.last_attach。
const CellVisibility := preload("res://scripts/battle_core/point_circle/cell_visibility.gd")
const BlockerVisibility := preload("res://scripts/battle_core/point_circle/blocker_visibility.gd")
const PointIndex := preload("res://scripts/battle_core/point_circle/point_index.gd")
const CELL_FIELDS := ["states", "_width", "_height", "_divisions", "_nx", "_ny", "_count", "_build_us", "_clear_count", "_blocked_count", "_unknown_count", "_clear_guard"]
const BLOCKER_FIELDS := ["_width", "_height", "_vertices", "_valid", "_rects", "_lo_x", "_lo_y", "_hi_x", "_hi_y", "_hints"]
const INDEX_FIELDS := ["_origin", "_end", "_cell", "_cols", "_rows", "_offsets", "_items", "_rect_count", "_build_us", "_bytes"]
var _map: Dictionary = {}
var _options: Array = []
var _snapshot: Dictionary = {}
var builds := 0
var restores := 0
var restore_us := 0

func capture(terrain: RefCounted, map: Dictionary, options: Array) -> void:
	_map = map.duplicate(true)
	_options = options.duplicate()
	var graph: Dictionary = terrain.get("_point_graph").duplicate(true)
	# 调用点必须在 prepare 后、任何 probe/step 前，仍显式移除短期来源附件。
	graph["last_source_key"] = Vector2.ZERO
	graph["last_attach"] = {}
	_snapshot = {
		"graph": graph,
		"prepared": terrain.get("_prepared_keys").duplicate(true),
		"cells": _pack(terrain.get("_source_cells"), CELL_FIELDS),
		"blocker": _pack(terrain.get("_source_blocker"), BLOCKER_FIELDS),
		"index": _pack(terrain.get("_point_index"), INDEX_FIELDS),
		"cells_profile": terrain.get("_source_cells_profile"),
		"index_profile": terrain.get("_point_index_profile"),
		"profile_serial": terrain.get("_profile_serial"),
	}
	builds += 1

func restore(terrain: RefCounted, map: Dictionary, options: Array) -> bool:
	if _snapshot.is_empty() or map != _map or options != _options:
		return false
	var started := Time.get_ticks_usec()
	var graph: Dictionary = _snapshot.graph.duplicate(true)
	terrain.set("_point_graph", graph)
	terrain.set("_graphs", {terrain.call("_body_key", Vector2.ZERO): graph})
	terrain.set("_prepared_keys", _snapshot.prepared.duplicate(true))
	terrain.set("_profile_serial", int(_snapshot.profile_serial))
	terrain.set("_source_cells", _unpack(_snapshot.cells, CellVisibility))
	terrain.set("_source_blocker", _unpack(_snapshot.blocker, BlockerVisibility))
	terrain.set("_point_index", _unpack(_snapshot.index, PointIndex))
	terrain.set("_source_cells_profile", int(_snapshot.cells_profile))
	terrain.set("_point_index_profile", int(_snapshot.index_profile))
	restores += 1
	restore_us += Time.get_ticks_usec() - started
	return true

func stats() -> Dictionary:
	return {"builds": builds, "restores": restores, "restore_us": restore_us}

static func _copy(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY, TYPE_ARRAY:
			return value.duplicate(true)
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY:
			return value.duplicate()
	return value

static func _pack(object: Object, fields: Array) -> Dictionary:
	if object == null: return {}
	var state := {}
	for field in fields: state[field] = _copy(object.get(field))
	return state

static func _unpack(state: Dictionary, script: Script) -> Object:
	if state.is_empty(): return null
	var object = script.new()
	for field in state: object.set(field, _copy(state[field]))
	return object
