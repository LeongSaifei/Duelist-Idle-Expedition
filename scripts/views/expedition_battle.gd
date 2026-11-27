extends Control
## 远征战斗的小战场：把 point_circle 战斗内核的 snapshot 画成地图 + 单位贴图 + 血条。
##
## 只读快照，不参与任何规则判定——谁打谁、伤害多少全在战斗核心里。
## 单位用美术目录里的 SpriteFrames（和居所、图鉴同一套资源），
## 按 snapshot 里的 phase 切 idle / run / attack1 / death。

const Library = preload("res://scripts/views/character_library.gd")
const UI = preload("res://scripts/views/ui_theme.gd")
const ArtRenderer = preload("res://scripts/battle_art/board_art_renderer.gd")
const ArtLayout = preload("res://scripts/battle_art/board_art_layout.gd")
const ArtConfig = preload("res://scripts/battle_art/board_art_config.gd")
const Effects = preload("res://scripts/battle_art/board_art_effects.gd")
const NavTerrain = preload("res://scripts/battle_core/point_circle/terrain.gd")
const HurtGeo = preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
var _art = ArtRenderer.new()
var _art_clock := 0.0
var _effects: Node2D
var _motion_enabled:=true
signal wave_arrived
signal sfx_requested(kind: String, volume_db: float)
var _arrival_marks: Array[Vector2] = []
var _arrival_remaining := 0.0
var _arrival_surface := ""
var _wave_key := ""
var _last_wave := -1
var _actor_key := Vector3.ZERO
var _light_elevation := 1.0
var _scene_ambient := Vector3.ONE
var _frost_edge := 0.0
const ARRIVAL_LIFE := .48
signal camera_changed(zoom: float)
signal deployment_drop_requested(hero_id: String, cell: Vector2i)
signal bench_drop_requested(hero_id: String, cell: Vector2i)
signal deployment_recall_requested(hero_id: String)
signal deployment_feedback(reason: String)
signal follow_unit_changed(unit_id: String)
signal hovered_unit_changed(unit_id: String)
signal pinned_unit_changed(unit_id: String)
const MIN_ZOOM := 0.65
const MAX_ZOOM := 3.0
const HOME_ZOOM := 2.25
var view_zoom := HOME_ZOOM
var view_pan := Vector2.ZERO
var camera_enabled := true
var _panning := false
var _pan_button := MOUSE_BUTTON_NONE
var _left_drag_pending := false
var _left_drag_origin := Vector2.ZERO
var _hovered_unit_id := ""
var _focused_unit_id := ""
var _follow_unit_id := ""
var _pinned_unit_id := ""
var _focus_tween: Tween
var _camera_map_key := ""
var _last_phase := ""
var _last_view_size := Vector2.ZERO
var _home_center := Vector2.ZERO
var _camera_touched := false
## 战前布阵拖拽态（仅 phase == "deploy" 生效，交战态绝不干扰镜头）。
var _dragging_unit_id := ""
var _dragging_hero_id := ""
var _dragging_class_id := ""
var _dragging_can_fixed := false
var _dragging_range := 1.2
var _dragging_origin_cell := Vector2i(-1, -1)
var _drag_screen_pos := Vector2.ZERO
var _drag_hover_cell := Vector2i(-1, -1)
## 从底部纯备战席拖入棋盘时的实时预览态。
var _bench_drag: Dictionary = {}
var _settlement_actors_hidden := false
var _actors_fade_tween: Tween
## 悬停角色移动路径预览（只读复用点圆内核 Terrain 寻路与 Hurt 射程几何，零模拟副作用）。
var _nav_terrain = null
var _nav_map_key := ""
var _path_cache_key := ""
var _path_cache: Dictionary = {}

func set_actors_visibility_for_settlement(hidden: bool, animate: bool = true) -> void:
	_settlement_actors_hidden = hidden
	if _actors_fade_tween != null:
		_actors_fade_tween.kill()
		_actors_fade_tween = null
	var target := 0.0 if hidden else 1.0
	if animate and _motion_enabled and is_inside_tree():
		_actors_fade_tween = create_tween()
		if is_instance_valid(_actors):
			_actors_fade_tween.tween_property(_actors, "modulate:a", target, 0.20)
		if is_instance_valid(_overlay):
			_actors_fade_tween.parallel().tween_property(_overlay, "modulate:a", target, 0.20)
	else:
		if is_instance_valid(_actors):
			_actors.modulate.a = target
		if is_instance_valid(_overlay):
			_overlay.modulate.a = target
	queue_redraw()

func _ready() -> void:
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	focus_mode=Control.FOCUS_CLICK
	get_window().focus_exited.connect(_cancel_pan)
	mouse_exited.connect(_on_mouse_exited)
	_effects=Effects.new();add_child(_effects);_effects.setup(self,_art)
	_effects.motion_override=_motion_enabled
	_effects.actor_light_changed.connect(_set_actor_light)
	_actors=Node2D.new();_actors.name="Actors";_actors.y_sort_enabled=true
	add_child(_actors)
	var overlay:=CombatOverlay.new();overlay.view=self;overlay.name="CombatOverlay"
	add_child(overlay);_overlay=overlay

func set_motion_enabled(value: bool) -> void:
	_motion_enabled=value
	if not value:
		_arrival_remaining = 0.0
		_popups.clear()
		_death_bursts.clear()
		_slash_arcs.clear()
		_scorch_marks.clear()
		_step_dust.clear()
		_finisher_rings.clear()
		_finisher_slowmo = 0.0
		_recoil.clear()
		_hitstop_remaining = 0.0
		_set_hitstop_pause(false)
		_shake_amp = 0.0
		_shake_offset = Vector2.ZERO
		if is_instance_valid(_actors):
			_actors.position = Vector2.ZERO
		if is_instance_valid(_overlay):
			_overlay.position = Vector2.ZERO
	if is_instance_valid(_effects):_effects.motion_override=value
	_apply_tint()
	if is_instance_valid(_overlay):_overlay.queue_redraw()

func _base_board_rect() -> Rect2:
	var settings:=ArtConfig.settings(snapshot.get("map",{}))
	return ArtLayout.fitted(size,Vector2i(_cols,_rows),bool(settings.perimeter),1.0,Vector2.ZERO,settings.edge_style=="floating")

func _board_rect() -> Rect2:
	var base:=_base_board_rect()
	return Rect2(base.get_center()+view_pan-base.size*view_zoom*.5,base.size*view_zoom)

func set_camera_enabled(value: bool) -> void:
	camera_enabled=value
	if not value:_cancel_pan()

func is_deploying() -> bool:
	return String(snapshot.get("phase", "")) == "deploy"


func reset_camera() -> void:
	if _focus_tween != null:
		_focus_tween.kill()
		_focus_tween = null
	_set_follow_unit("")
	_camera_touched = false
	if is_deploying():
		_frame_deployment()
	else:
		_frame_combat()
	_cancel_pan();_refresh_camera()

func is_camera_offset() -> bool:
	return _camera_touched or not _follow_unit_id.is_empty()

func set_focused_unit(id: String) -> void:
	if _focused_unit_id == id:
		return
	_focused_unit_id = id
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _set_hovered_unit(id: String) -> void:
	if _hovered_unit_id == id:
		return
	_hovered_unit_id = id
	hovered_unit_changed.emit(id)
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func set_pinned_unit(id: String) -> void:
	if _pinned_unit_id == id:
		return
	_pinned_unit_id = id
	pinned_unit_changed.emit(id)
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func get_pinned_unit() -> String:
	return _pinned_unit_id


func get_hovered_unit() -> String:
	return _hovered_unit_id


func _set_follow_unit(id: String) -> void:
	if _follow_unit_id == id:
		return
	_follow_unit_id = id
	follow_unit_changed.emit(id)


func focus_unit(id: String) -> void:
	if not camera_enabled or snapshot.is_empty() or not _sprites.has(id) or is_deploying():
		return
	# 再次点击已在跟镜中的队员：柔和解除跟镜并取消同目标定格
	if _follow_unit_id == id:
		_set_follow_unit("")
		if _pinned_unit_id == id:
			set_pinned_unit("")
		queue_redraw()
		return
	var sprite: AnimatedSprite2D = _sprites[id]
	if not is_instance_valid(sprite):
		return
	_set_follow_unit(id)
	set_pinned_unit(id)
	_camera_touched = true
	var target_delta := size * 0.5 - sprite.position
	if target_delta.length_squared() < 4.0:
		queue_redraw()
		return
	if _focus_tween != null:
		_focus_tween.kill()
		_focus_tween = null
	var target_pan := view_pan + target_delta
	if _motion_enabled and is_visible_in_tree():
		_focus_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_focus_tween.tween_method(func(p: Vector2):
			view_pan = p
			_clamp_camera()
			_refresh_camera(), view_pan, target_pan, 0.22)
	else:
		view_pan = target_pan
		_clamp_camera()
		_refresh_camera()


## 布阵态黄金全景居中构图：完整呈现 10×8 棋盘，底部为纯备战席留出洁净空间避免遮挡。
func _frame_deployment() -> void:
	view_zoom = 1.0
	view_pan = Vector2.ZERO
	if snapshot.is_empty() or size.x < 2 or size.y < 2:
		return
	var base := _base_board_rect()
	var cell := base.size.x / float(maxi(1, _cols))
	if cell <= 0.01:
		return
	var avail_w := maxf(120.0, size.x - 108.0)
	var avail_h := maxf(100.0, size.y - 208.0)
	var fit_w := avail_w / (float(_cols) * cell)
	var fit_h := avail_h / (float(_rows) * cell)
	view_zoom = clampf(minf(fit_w, fit_h) * 0.96, MIN_ZOOM, 1.85)
	_home_center = Vector2(float(_cols) * 0.5, float(_rows) * 0.5)
	var target_screen_center := Vector2(size.x * 0.5, size.y * 0.448)
	view_pan = target_screen_center - (base.position + _home_center * cell - base.get_center()) * view_zoom - base.get_center()
	_clamp_camera()


func _frame_combat() -> void:
	view_zoom=HOME_ZOOM;view_pan=Vector2.ZERO
	if snapshot.is_empty() or size.x<2 or size.y<2:return
	var bounds:=Rect2();var first:=true
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary or float(unit.get("hp",0))<=0:continue
		var point: Vector2=unit.get("position",Vector2.ZERO)
		if first:bounds=Rect2(point,Vector2(.01,.01));first=false
		else:bounds=bounds.expand(point)
	if first:_home_center=Vector2(_cols,_rows)*.5
	else:_home_center=bounds.get_center()-Vector2(0,.18)
	var base:=_base_board_rect();var cell:=base.size.x/maxi(1,_cols)
	if not first:
		var area:=bounds.size+Vector2(3.6,4.0)
		view_zoom=clampf(minf(HOME_ZOOM,minf(size.x/(area.x*cell),size.y/(area.y*cell))),MIN_ZOOM,MAX_ZOOM)
	# 真正居中收正交锋焦点，不再过度下推压向底边命牌区
	var target_center := Vector2(size.x * 0.5, size.y * 0.515)
	view_pan = target_center - (base.position + _home_center * cell - base.get_center()) * view_zoom - base.get_center()
	_clamp_camera()

func zoom_at(factor: float,at: Vector2) -> void:
	if not camera_enabled or snapshot.is_empty():return
	_camera_touched=true
	var previous:=_board_rect()
	var next:=clampf(view_zoom*factor,MIN_ZOOM,MAX_ZOOM)
	var ratio:=next/view_zoom
	view_zoom=next
	# Keep the exact world point under the cursor while scaling the whole arena.
	view_pan=at-(at-previous.position)*ratio+previous.size*ratio*.5-_base_board_rect().get_center()
	_clamp_camera();_refresh_camera()

func pan_by(delta: Vector2) -> void:
	if not camera_enabled or snapshot.is_empty():return
	_set_follow_unit("")
	_camera_touched=true
	view_pan+=delta
	_clamp_camera();_refresh_camera()

func _clamp_camera() -> void:
	# Keep at least a small patch of battlefield in reach, even at maximum zoom.
	var bounds:=_board_rect()
	var reach:=size.min(Vector2(96,96))*.5
	if bounds.end.x<reach.x:view_pan.x+=reach.x-bounds.end.x
	elif bounds.position.x>size.x-reach.x:view_pan.x-=bounds.position.x-(size.x-reach.x)
	if bounds.end.y<reach.y:view_pan.y+=reach.y-bounds.end.y
	elif bounds.position.y>size.y-reach.y:view_pan.y-=bounds.position.y-(size.y-reach.y)

func _refresh_camera() -> void:
	_sync_sprites()
	if is_instance_valid(_effects) and not snapshot.is_empty():_effects.sync(snapshot.get("map",{}),_board_rect(),"art")
	queue_redraw()
	if is_instance_valid(_overlay):_overlay.queue_redraw()
	camera_changed.emit(view_zoom)

func _cancel_pan() -> void:
	_panning=false
	_pan_button = MOUSE_BUTTON_NONE
	_left_drag_pending = false
	_cancel_deploy_drag()
	mouse_default_cursor_shape=Control.CURSOR_ARROW


func _cancel_deploy_drag() -> void:
	var dirty := not _dragging_unit_id.is_empty() or not _bench_drag.is_empty()
	_dragging_unit_id = ""
	_dragging_hero_id = ""
	_dragging_class_id = ""
	_dragging_can_fixed = false
	_dragging_origin_cell = Vector2i(-1, -1)
	_drag_hover_cell = Vector2i(-1, -1)
	_bench_drag = {}
	if not dirty:
		return
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_sync_sprites()
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()


func _on_mouse_exited() -> void:
	if _dragging_unit_id.is_empty() and not _hovered_unit_id.is_empty():
		_path_cache_key = ""
		_path_cache.clear()
		_set_hovered_unit("")


func _unit_at(at: Vector2, red_only := false) -> Dictionary:
	if snapshot.is_empty():
		return {}
	var best: Dictionary = {}
	var best_dist := 1e9
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		if red_only and String(unit.get("team", "")) != "red":
			continue
		var id := _unit_key(unit)
		var sprite: AnimatedSprite2D = _sprites.get(id)
		var foot := sprite.position if sprite != null else _board_rect().position + (unit.get("position", Vector2.ZERO) as Vector2) * _cell_size()
		var h := maxf(26.0, _head_height(id))
		var w := clampf(h * 0.72, 22.0, 64.0)
		var hit_rect := Rect2(foot - Vector2(w * 0.5, h), Vector2(w, h + 6.0))
		if hit_rect.has_point(at):
			var d := at.distance_squared_to(hit_rect.get_center())
			if d < best_dist:
				best_dist = d
				best = unit
	# 若未直接点中立绘矩形，按所在格宽容命中任意存活单位（含敌方小体型魔物），令战前与战中悬停预览路径更跟手
	if best.is_empty():
		var hit_cell := ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), at)
		var cell_best_dist := 1e9
		for unit in snapshot.get("units", []):
			if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
				continue
			if red_only and String(unit.get("team", "")) != "red":
				continue
			var pos: Vector2 = unit.get("position", Vector2.ZERO)
			if Vector2i(floori(pos.x), floori(pos.y)) == hit_cell:
				var center_px := _board_rect().position + pos * _cell_size()
				var d := at.distance_squared_to(center_px)
				if d < cell_best_dist:
					cell_best_dist = d
					best = unit
	return best

func _get_tooltip(at: Vector2) -> String:
	if snapshot.is_empty():return tooltip_text
	if not _dragging_unit_id.is_empty():
		return ""
	# 悬停单位时由右下角和纸信息卡承接完整读数，避免原生灰框与卡片打架
	var unit := _unit_at(at)
	if not unit.is_empty():
		return ""
	var cell:=ArtLayout.cell_at(_board_rect(),Vector2i(_cols,_rows),at)
	if is_deploying():
		var map_data: Dictionary = snapshot.get("map", {})
		var t := ArtConfig.terrain(map_data, cell)
		var dep := ArtRenderer.deployment(map_data, cell)
		if t == "F" and dep == "1":
			return "远程高台 · 弓手与法师可驻守固定射击"
		if dep == "1":
			return "我方部署区 · 拖入队员排兵布阵"
	var hint:=ArtConfig.station_hint(snapshot.map,cell)
	return tooltip_text if hint.is_empty() else hint


func _deploy_hover_state(cell: Vector2i) -> Dictionary:
	if snapshot.is_empty():
		return {"valid": false, "swap": false, "recall": false, "reason": ""}
	var map_data: Dictionary = snapshot.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return {"valid": false, "swap": false, "recall": true, "reason": ""}
	var t := ArtConfig.terrain(map_data, cell)
	if ArtRenderer.deployment(map_data, cell) != "1":
		return {"valid": false, "swap": false, "recall": true, "reason": ""}
	if t == "#":
		return {"valid": false, "swap": false, "recall": false, "reason": "此处为障碍地形"}
	if t == "F" and not _dragging_can_fixed:
		return {"valid": false, "swap": false, "recall": false, "reason": "仅远程（弓手/法师）可驻守高台"}
	var swap := false
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or String(unit.get("team", "")) != "red":
			continue
		if _unit_key(unit) == _dragging_unit_id:
			continue
		var pos: Vector2 = unit.get("position", Vector2.ZERO)
		var ucell := Vector2i(floori(pos.x), floori(pos.y))
		if ucell == cell:
			var origin_t := ArtConfig.terrain(map_data, _dragging_origin_cell)
			if origin_t == "F" and not bool(unit.get("can_fixed", false)):
				return {"valid": false, "swap": false, "recall": false, "reason": "仅远程（弓手/法师）可驻守高台"}
			swap = true
			break
	return {"valid": true, "swap": swap, "recall": false, "reason": ""}


func _bench_hover_state(cell: Vector2i, data: Dictionary) -> Dictionary:
	if snapshot.is_empty() or data.is_empty():
		return {"valid": false, "swap": false, "reason": ""}
	var map_data: Dictionary = snapshot.get("map", {})
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return {"valid": false, "swap": false, "reason": "请拖入左侧我方红区"}
	var t := ArtConfig.terrain(map_data, cell)
	if t == "#":
		return {"valid": false, "swap": false, "reason": "此处为障碍地形"}
	if ArtRenderer.deployment(map_data, cell) != "1":
		return {"valid": false, "swap": false, "reason": "请拖入左侧我方红区"}
	var can_f := bool(data.get("can_fixed", false))
	if t == "F" and not can_f:
		return {"valid": false, "swap": false, "reason": "仅远程（弓手/法师）可驻守高台"}
	var swap := false
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or String(unit.get("team", "")) != "red":
			continue
		var pos: Vector2 = unit.get("position", Vector2.ZERO)
		if Vector2i(floori(pos.x), floori(pos.y)) == cell:
			swap = true
			break
	return {"valid": true, "swap": swap, "reason": ""}


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if not is_deploying() or not data is Dictionary or String(data.get("kind", "")) != "bench_hero":
		if not _bench_drag.is_empty():
			_bench_drag = {}
			queue_redraw()
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
		return false
	_bench_drag = data
	_drag_screen_pos = at
	_drag_hover_cell = ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), at)
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()
	return true


func _drop_data(at: Vector2, data: Variant) -> void:
	if not is_deploying() or not data is Dictionary or String(data.get("kind", "")) != "bench_hero":
		_bench_drag = {}
		return
	var target_cell := ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), at)
	var state := _bench_hover_state(target_cell, data)
	var hero_id := String(data.get("hero_id", ""))
	_bench_drag = {}
	_drag_hover_cell = Vector2i(-1, -1)
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()
	if bool(state.valid) and not hero_id.is_empty():
		sfx_requested.emit("wood", -15.0)
		bench_drop_requested.emit(hero_id, target_cell)
	else:
		var reason := String(state.reason)
		if not reason.is_empty():
			deployment_feedback.emit(reason)


func _gui_input(event: InputEvent) -> void:
	if not camera_enabled or snapshot.is_empty():return
	if event is InputEventMouseButton:
		if is_deploying() and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var ally := _unit_at(event.position, true)
				if not ally.is_empty():
					_dragging_unit_id = _unit_key(ally)
					_dragging_hero_id = str(ally.get("hero_id", _dragging_unit_id))
					_dragging_class_id = str(ally.get("class_id", "warrior"))
					_dragging_can_fixed = bool(ally.get("can_fixed", _dragging_class_id in ["archer", "mage"]))
					_dragging_range = float(ally.get("range", 1.2))
					var upos: Vector2 = ally.get("position", Vector2.ZERO)
					_dragging_origin_cell = Vector2i(floori(upos.x), floori(upos.y))
					_drag_screen_pos = event.position
					_drag_hover_cell = ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), event.position)
					mouse_default_cursor_shape = Control.CURSOR_DRAG
					sfx_requested.emit("paper", -18.0)
					queue_redraw()
					if is_instance_valid(_overlay):
						_overlay.queue_redraw()
					accept_event()
					return
				var clicked_any := _unit_at(event.position, false)
				if not clicked_any.is_empty():
					var cid := _unit_key(clicked_any)
					sfx_requested.emit("paper", -18.0)
					set_pinned_unit("" if _pinned_unit_id == cid else cid)
					accept_event()
					return
				elif not _pinned_unit_id.is_empty():
					set_pinned_unit("")
					accept_event()
					return
			else:
				if not _dragging_unit_id.is_empty():
					_finish_deploy_drag(event.position)
					accept_event()
					return
		elif not is_deploying() and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var clicked := _unit_at(event.position, false)
			if not clicked.is_empty():
				var uid := _unit_key(clicked)
				sfx_requested.emit("paper", -18.0)
				set_pinned_unit("" if _pinned_unit_id == uid else uid)
				accept_event()
				return
			elif not _pinned_unit_id.is_empty():
				set_pinned_unit("")
				accept_event()
				return
		if is_deploying() and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			var ally_rc := _unit_at(event.position, true)
			if not ally_rc.is_empty():
				var recall_id := str(ally_rc.get("hero_id", ""))
				if not recall_id.is_empty():
					sfx_requested.emit("wood", -16.0)
					deployment_recall_requested.emit(recall_id)
					accept_event()
					return
		if event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			_panning=event.pressed
			_pan_button = event.button_index if event.pressed else MOUSE_BUTTON_NONE
			mouse_default_cursor_shape=Control.CURSOR_DRAG if _panning else Control.CURSOR_ARROW
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction:=1.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0
			var amount:=absf(event.factor) if not is_zero_approx(event.factor) else 1.0
			zoom_at(pow(1.12,direction*minf(amount,4.0)),event.position)
			accept_event()
	elif event is InputEventPanGesture:
		pan_by(-event.delta * 24.0)
		accept_event()
	elif event is InputEventMouseMotion:
		if not _dragging_unit_id.is_empty():
			_drag_screen_pos = event.position
			_drag_hover_cell = ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), event.position)
			if _sprites.has(_dragging_unit_id):
				var sp: AnimatedSprite2D = _sprites[_dragging_unit_id]
				sp.position = _drag_screen_pos - Vector2(0.0, 8.0)
			queue_redraw()
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()
			accept_event()
			return
		if not _panning:
			var u := _unit_at(event.position)
			var next_id := _unit_key(u) if not u.is_empty() else ""
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not next_id.is_empty() else Control.CURSOR_ARROW
			_set_hovered_unit(next_id)


func _finish_deploy_drag(release_pos: Vector2) -> void:
	var dragged_id := _dragging_unit_id
	var hero_id := _dragging_hero_id
	var origin_cell := _dragging_origin_cell
	var target_cell := ArtLayout.cell_at(_board_rect(), Vector2i(_cols, _rows), release_pos)
	var state := _deploy_hover_state(target_cell)
	_cancel_deploy_drag()
	if target_cell == origin_cell:
		if not dragged_id.is_empty():
			set_pinned_unit("" if _pinned_unit_id == dragged_id else dragged_id)
		return
	if bool(state.valid):
		sfx_requested.emit("wood", -15.0)
		deployment_drop_requested.emit(hero_id, target_cell)
	elif bool(state.get("recall", false)):
		sfx_requested.emit("wood", -16.0)
		deployment_recall_requested.emit(hero_id)
	else:
		var reason := String(state.reason)
		if not reason.is_empty():
			deployment_feedback.emit(reason)


func _input(event: InputEvent) -> void:
	if not _dragging_unit_id.is_empty():
		if not is_visible_in_tree() or not is_deploying():
			_cancel_deploy_drag()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			var local_ev := make_input_local(event)
			var local_pos: Vector2 = local_ev.position if local_ev is InputEventMouse else _drag_screen_pos
			_finish_deploy_drag(local_pos)
			get_viewport().set_input_as_handled()
			return
	if not _panning:
		return
	if not is_visible_in_tree() or not camera_enabled:
		_cancel_pan()
		return
	if event is InputEventMouseMotion:
		var mask := MOUSE_BUTTON_MASK_MIDDLE if _pan_button == MOUSE_BUTTON_MIDDLE else MOUSE_BUTTON_MASK_RIGHT
		if event.button_mask & mask:
			pan_by(event.relative);get_viewport().set_input_as_handled()
		else:_cancel_pan()
	elif event is InputEventMouseButton and event.button_index == _pan_button and not event.pressed:
		_cancel_pan();get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if camera_enabled and is_visible_in_tree() and not snapshot.is_empty() and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_F:
		reset_camera();get_viewport().set_input_as_handled()

const GRID := Color("cdd7c9")
const FLOOR := Color("dfe7dc")
const WALL := Color("8d8878")
const WALL_EDGE := Color("635f52")
const FIXED_FLOOR := Color("efe7cd")
const DEPLOY_RED_FLOOR := Color("f4e0da")
const DEPLOY_BLUE_FLOOR := Color("dce6f3")
const RED_TINT := Color(1.0, 0.97, 0.91)
const BLUE_TINT := Color(0.91, 0.96, 1.0)
const FALLBACK_RED := Color("b4553f")
const FALLBACK_BLUE := Color("4a6f8c")

## 玉绿 / 灰蓝细血条：在暖纸和深木上保持可读，避免荧光色厚边框。
const BAR_ALLY := Color("78b58a")
const BAR_ENEMY := Color("80a9c0")
const BAR_MID := Color("d6a354")
const BAR_LOW := Color("c76551")
const HIT_BAR_SECONDS := 1.2
const BAR_BACK := Color("252c2b")
const BAR_FRAME := Color("605446")
const Hurt = preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const ActorShader = preload("res://assets/shaders/battle/actor.gdshader")

class CombatOverlay:
	extends Node2D
	var view: Control
	func _draw() -> void:
		view._draw_combat_overlay(self)

var _actors: Node2D
var _overlay: Node2D
var _figure_bounds: Dictionary = {}
var _sprite_targets: Dictionary = {}
var _hit_marks: Dictionary = {}
var _spell_targets: Dictionary = {}
var _impact_silhouette := preload("res://scripts/battle_art/impact_silhouette.gd").new()
var _snapshot_age := 0.0
var _health_trails: Dictionary = {}
## 战斗爽感反馈（纯视觉与音效，绝不修改 view_pan / view_zoom 或游戏数值）
var _popups: Array = []
var _popup_seen: Dictionary = {}
var _death_bursts: Array = []
var _slash_arcs: Array = []
var _scorch_marks: Array = []
var _step_dust: Array = []
var _finisher_rings: Array = []
var _finisher_slowmo := 0.0
var _recoil: Dictionary = {}
var _step_cooldown: Dictionary = {}
var _hitstop_remaining := 0.0
var _hitstop_active := false
var _shake_amp := 0.0
var _shake_phase := 0.0
var _shake_offset := Vector2.ZERO
var _finisher_flash := 0.0
const POPUP_STAGGER := [-38.0, 34.0, -18.0, 44.0, 14.0, -30.0]
const POPUP_Y_STAGGER := [0.0, -16.0, -32.0, -9.0, -25.0, -40.0]
const MAX_POPUPS := 6

var snapshot: Dictionary = {}
var _cols := 10
var _rows := 8
## 美术目录用**全量**（gallery）那一份，不是只含九个怪的精简版。
## 首领（Leaders/决斗关）要一张"一眼看出是大家伙"的造型，精简版里九个怪
## 全是杂兵脸，凑不出来 —— 那正是"首领和小怪长得一模一样"的由来。
## gallery 是当前人类与魔物的全量美术目录，
## 居所与图鉴早就在用它，这里跟着用不会引入新的资源依赖。
var _library := Library.new(true)
## 每个单位实际用的可见高度（像素），配合 sprite.scale 就能算出屏幕高度。
## 只给 unit_height() 用（"首领必须比杂兵大"这类断言需要它，目视之外没有别的口径）。
var _figures: Dictionary = {}
var _sprites: Dictionary = {}
var _actions: Dictionary = {}
## 每个单位的晨光基础染色。独立材质叠加受击闪光，透明度负责阵亡淡出。
var _tints: Dictionary = {}
## 已经播完的一次性动作（死亡）：快照每帧都会重来一次，
## 不看这个标记就会把播完的死亡动画每帧 restart 一遍，看起来像在循环播放。
var _finished: Dictionary = {}
## 连击序号：有 attack1/2/3 的角色按次数轮换，连续出手才不会像在原地抽搐。
var _combo: Dictionary = {}
## 已经见过的最新出手流水号（见 Expedition._swings）。号变大了 = 这是新的一刀。
var _swing_seen: Dictionary = {}
## 当前快照里的出手流水号表。
var _swings: Dictionary = {}
## 受击闪白的剩余时间（秒）。由命中的"余晖"驱动，不依赖快照频率。
var _flash: Dictionary = {}
## 没有死亡动画的角色（少数怪物只有 attack/idle）在阵亡时淡出，别站着装活人。
var _fade: Dictionary = {}
## 上一帧还是死的（hp <= 0）。下一波同一个 id 会带着满血回来，
## 靠这个标记区分"刚复活"与"一直活着"——前者要清掉淡出与连击序号。
var _was_dead: Dictionary = {}
var _final_falls: Dictionary = {}
var _fall_occluders: Dictionary = {}
var _final_age := 0.0
var _final_emphasis_end := 0.0
## 这一刀还占着多久（真实秒）。**不问 AnimatedSprite2D 播完没有**：
## 贴图被隐藏、被暂停、或节点不在树里时 is_playing() 都会变，
## 动作就会被提前切走 —— 那是同一类"看不见攻击"的老毛病换个入口复发。
var _attack_hold: Dictionary = {}

## 一次出招在时间上跨 windup → backswing → cooldown 三个阶段。
## 美术资源里 attack 是非循环的，通常 4 帧 @10fps ≈ 0.4 秒，而近战职业的
## windup 是 0、后摇只有 0.15 秒：只按 phase 切动画的话，出招会在第一两帧就被切回 idle，
## 玩家什么都看不到 —— "攻击动画没做出来效果"就是这么来的。
## 所以出招不靠 phase，靠 Expedition 送来的出手流水号，一次播满整段。
const ATTACK_CANDIDATES: Array[StringName] = [&"attack1", &"attack2", &"attack3", &"attack"]
const FLASH_LIFE := 0.16
## 全战场统一像素密度标尺：50 逻辑像素高对应 FIGURE_CELLS 格，人类与魔物共享同一颗粒粗细与真实高矮差。
const FIGURE_CELLS := 1.07
const AUTHORED_BODY_RULER := 50.0
const VISUAL_CELLS_DEFAULT := 1.0
const BOSS_FRAME := Color("b7995c")
## 攻击动作至少占住这么久。纯 1 帧的动作（或帧率标得很高）不会一闪就没。
const ATTACK_MIN_HOLD := 0.30


func set_snapshot(value: Dictionary) -> void:
	var same_ending: bool = (value.get("finished", false) and snapshot.get("finished", false)
		and value.get("stage_id") == snapshot.get("stage_id") and value.get("elapsed") == snapshot.get("elapsed"))
	snapshot = value
	if value.get("settlement", {}).is_empty():
		_final_falls.clear()
		_fall_occluders.clear()
	if not same_ending:
		_snapshot_age = 0.0
	var map_data: Dictionary = snapshot.get("map", {})
	_cols = int(map_data.get("width", _cols))
	_rows = int(map_data.get("height", _rows))
	var map_key:=str(map_data.get("id",""))+":"+str(_cols)+":"+str(_rows)
	var wave_key := map_key + ":" + str(value.get("stage_id", ""))
	var wave := int(value.get("wave", 0))
	if wave_key != _wave_key or wave != _last_wave:
		_health_trails.clear()
		_hit_marks.clear()
		_popups.clear()
		_death_bursts.clear()
		_slash_arcs.clear()
		_scorch_marks.clear()
		_step_dust.clear()
		_finisher_rings.clear()
		_finisher_slowmo = 0.0
		_recoil.clear()
		_hitstop_remaining = 0.0
		_set_hitstop_pause(false)
		_shake_amp = 0.0
		_shake_offset = Vector2.ZERO
	if wave_key != _wave_key or wave < _last_wave or value.get("finished", false):
		_arrival_remaining = 0.0
	elif _motion_enabled and wave > _last_wave:
		var settings := ArtConfig.settings(map_data)
		_arrival_surface = "snow" if settings.ground_cover == "frost" else ("wet" if ArtConfig.is_marsh_island(settings) else "dust")
		_arrival_marks.clear()
		for unit in value.get("units", []):
			if unit is Dictionary and unit.get("team") == "blue" and float(unit.get("hp", 0)) > 0:
				_arrival_marks.append(unit.position)
		_arrival_remaining = ARRIVAL_LIFE
		wave_arrived.emit()
	_last_wave = wave
	_wave_key = wave_key
	var next_phase := String(value.get("phase", "combat"))
	var phase_changed := next_phase != _last_phase
	var prev_phase := _last_phase
	_last_phase = next_phase
	if next_phase != "deploy" and not _dragging_unit_id.is_empty():
		_cancel_deploy_drag()
	if map_key != _camera_map_key:
		_camera_map_key = map_key
		view_zoom = HOME_ZOOM
		view_pan = Vector2.ZERO
		_camera_touched = false
		_set_follow_unit("")
		if next_phase == "deploy":
			_frame_deployment()
		else:
			_frame_combat()
		_cancel_pan()
		camera_changed.emit(view_zoom)
	elif phase_changed and not _camera_touched:
		if next_phase == "deploy":
			_set_follow_unit("")
			_frame_deployment()
			camera_changed.emit(view_zoom)
		elif prev_phase == "deploy":
			var start_zoom := view_zoom
			var start_pan := view_pan
			_frame_combat()
			var end_zoom := view_zoom
			var end_pan := view_pan
			if _motion_enabled and is_visible_in_tree():
				view_zoom = start_zoom
				view_pan = start_pan
				if _focus_tween != null:
					_focus_tween.kill()
				_focus_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_focus_tween.tween_method(func(t: float):
					view_zoom = lerpf(start_zoom, end_zoom, t)
					view_pan = start_pan.lerp(end_pan, t)
					_clamp_camera()
					_refresh_camera(), 0.0, 1.0, 0.30)
			else:
				camera_changed.emit(view_zoom)
	_swings = snapshot.get("swings", {})
	_sync_sprites()
	# 同一命中在多个快照里保留余晖，只在首次出现或寿命回升时触发闪光。
	var observed: Dictionary = {}
	var fresh_hits := {}
	_spell_targets.clear()
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary:continue
		var target:=String(hit.get("target_id", ""))
		var key = _hit_key(hit)
		var life:=float(hit.get("life",0.0))
		if life<=0.0:continue
		if hit.get("kind") == "fireball":
			var fb_key: Variant = _hit_key(hit)
			if not _hit_marks.has(fb_key):
				_add_shake(3.6)
				_trigger_hitstop(0.036)
				sfx_requested.emit("fireball_boom", -16.0)
				_spawn_scorch(hit.get("position", Vector2.ZERO), float(hit.get("aoe_radius", 1.1)))
			observed[fb_key] = {"life": life, "fireball": true}
			for recipient in hit.get("recipients", []):
				var previous: Dictionary = _spell_targets.get(recipient, {})
				if life > float(previous.get("life", 0.0)):
					_spell_targets[recipient] = hit
			continue
		var mark: Dictionary=_hit_marks.get(key,{})
		if mark.is_empty() or life>float(mark.life)+.0001:
			var incoming:=_hit_direction(hit)
			var source: AnimatedSprite2D=_sprites.get(str(hit.get("source_id","")))
			var cool: bool = _tints.get(str(hit.get("source_id","")),RED_TINT)==BLUE_TINT
			var cut := _swing_tangent(source,incoming)
			mark={"incoming":incoming,"cut":cut,"cool":cool}
			if not target.is_empty():
				fresh_hits[target] = true
				var hkind := String(hit.get("kind", "melee"))
				if _sprites.has(target):
					_flash[target] = FLASH_LIFE
					_sprites[target].set_meta("impact_direction",incoming)
					_sprites[target].material.set_shader_parameter("impact_from",-incoming)
					# Directional hit knockback recoil (visual-only, springs back smoothly).
					_recoil[target] = incoming * (6.5 if hkind == "melee" else 4.2)
				if hkind == "melee":
					_spawn_slash_arc(target, hit.get("position", Vector2.ZERO), incoming, cut, cool)
					sfx_requested.emit("blade_hit", -21.0)
				else:
					sfx_requested.emit("arrow_hit", -22.0)
		mark.life=life
		observed[key]=mark
	_hit_marks=observed
	var live_trails := {}
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary:continue
		var id:=_unit_key(unit)
		var ratio:=clampf(float(unit.get("hp",0.0))/maxf(1.0,float(unit.get("max_hp",1.0))),0.0,1.0)
		var trail: Dictionary=_health_trails.get(id,{"current":ratio,"echo":ratio,"hold":0.0,"hit_time":0.0})
		if ratio<float(trail.current) or fresh_hits.has(id):
			trail.hit_time=HIT_BAR_SECONDS
		elif float(trail.current)<=0.0:
			trail.hit_time=0.0
		if ratio<float(trail.current):trail.hold=.20
		elif ratio>float(trail.current):trail.echo=ratio;trail.hold=0.0
		trail.current=ratio;live_trails[id]=trail
	_health_trails=live_trails
	_ingest_damage_popups(value)
	_apply_tint()
	queue_redraw()
	if is_instance_valid(_overlay):_overlay.queue_redraw()


func _add_shake(strength: float) -> void:
	if not _motion_enabled:
		return
	_shake_amp = minf(5.5, maxf(_shake_amp, strength))


func _trigger_hitstop(seconds: float) -> void:
	if not _motion_enabled or snapshot.get("finished", false):
		return
	_hitstop_remaining = maxf(_hitstop_remaining, seconds)
	_set_hitstop_pause(true)


func _set_hitstop_pause(paused: bool) -> void:
	if _hitstop_active == paused:
		return
	_hitstop_active = paused
	for sprite: AnimatedSprite2D in _sprites.values():
		if is_instance_valid(sprite):
			sprite.speed_scale = 0.0 if paused else 1.0


func _spawn_slash_arc(target_id: String, world_pos: Vector2, incoming: Vector2, cut: Vector2, cool: bool) -> void:
	if not _motion_enabled:
		return
	_slash_arcs.append({
		"target_id": target_id,
		"world": world_pos,
		"incoming": incoming,
		"cut": cut,
		"cool": cool,
		"age": 0.0,
		"duration": 0.22,
	})
	if _slash_arcs.size() > 14:
		_slash_arcs.remove_at(0)


func _spawn_scorch(world_pos: Vector2, radius: float) -> void:
	if not _motion_enabled:
		return
	_scorch_marks.append({
		"world": world_pos,
		"radius": maxf(0.55, radius),
		"age": 0.0,
		"duration": 2.6,
	})
	if _scorch_marks.size() > 8:
		_scorch_marks.remove_at(0)


func _ingest_damage_popups(value: Dictionary) -> void:
	if not value.get("settlement", {}).is_empty():
		_popups.clear()
		return
	if not _motion_enabled:
		return
	var raw: Array = value.get("damage_popups", [])
	if raw.is_empty():
		return
	var unit_by_id: Dictionary = {}
	for unit in value.get("units", []):
		if unit is Dictionary:
			unit_by_id[_unit_key(unit)] = unit
	var active_on_target: Dictionary = {}
	for existing in _popups:
		var tid := String(existing.get("target_id", ""))
		active_on_target[tid] = int(active_on_target.get(tid, 0)) + 1
	for item in raw:
		if not item is Dictionary:
			continue
		var serial := int(item.get("serial", 0))
		if serial <= 0 or _popup_seen.has(serial):
			continue
		_popup_seen[serial] = true
		if _popup_seen.size() > 160:
			var keys := _popup_seen.keys()
			for k in keys.slice(0, 60):
				_popup_seen.erase(k)
		var target_id := String(item.get("target_id", ""))
		var target_unit: Dictionary = unit_by_id.get(target_id, {})
		var amount := float(item.get("amount", 0.0))
		if amount < 0.5:
			continue
		var max_hp := maxf(1.0, float(target_unit.get("max_hp", 100.0)))
		var kind := String(item.get("kind", "melee"))
		var lethal := bool(item.get("lethal", false))
		var is_boss := bool(target_unit.get("boss", false))
		var heavy := lethal or kind == "fireball" or amount >= max_hp * 0.24 or (is_boss and amount >= max_hp * 0.055)
		var ally_hit := String(target_unit.get("team", "")) == "red"
		if heavy:
			_add_shake(2.8 if kind == "fireball" else 2.2)
			_trigger_hitstop(0.032)
			if kind != "fireball":
				sfx_requested.emit("heavy_hit", -18.0)
			if _sprites.has(target_id):
				var inc: Vector2 = _sprites[target_id].get_meta("impact_direction", Vector2.RIGHT)
				_recoil[target_id] = inc * 9.0
		# Merge rapid light hits on the same target within 0.18s to keep the battlefield visually clean!
		if not heavy and not lethal:
			var merged := false
			for existing in _popups:
				if String(existing.get("target_id", "")) == target_id and not bool(existing.get("heavy", false)) and not bool(existing.get("lethal", false)) and float(existing.get("age", 1.0)) < 0.18:
					existing["amount"] = int(existing.get("amount", 0)) + maxi(1, roundi(amount))
					existing["age"] = 0.0
					merged = true
					break
			if merged:
				continue
		var world_pos: Vector2 = target_unit.get("position", item.get("position", Vector2.ZERO))
		var slot_idx := int(active_on_target.get(target_id, 0))
		active_on_target[target_id] = slot_idx + 1
		var lane := (serial + slot_idx) % POPUP_STAGGER.size()
		var drift_x: float = POPUP_STAGGER[lane]
		var drift_y: float = POPUP_Y_STAGGER[slot_idx % POPUP_Y_STAGGER.size()]
		for existing in _popups:
			if String(existing.get("target_id", "")) == target_id and float(existing.get("age", 1.0)) < 0.28:
				if absf(float(existing.get("drift_x", 0.0)) - drift_x) < 28.0 and absf(float(existing.get("drift_y", 0.0)) - drift_y) < 16.0:
					drift_y -= 17.0
					drift_x += 16.0 if drift_x >= 0.0 else -16.0
		_popups.append({
			"target_id": target_id,
			"world": world_pos,
			"amount": maxi(1, roundi(amount)),
			"heavy": heavy,
			"lethal": lethal,
			"kind": kind,
			"ally_hit": ally_hit,
			"age": 0.0,
			"duration": 0.72 if lethal else (0.56 if heavy else 0.42),
			"drift_x": drift_x,
			"drift_y": drift_y,
		})
		if _popups.size() > MAX_POPUPS:
			_popups.remove_at(0)


func _spawn_death_burst(unit: Dictionary) -> void:
	if not _motion_enabled:
		return
	var is_boss := bool(unit.get("boss", false))
	var pos: Vector2 = unit.get("position", Vector2.ZERO)
	var id := _unit_key(unit)
	_death_bursts.append({
		"world": pos,
		"age": 0.0,
		"duration": 0.46 if is_boss else 0.36,
		"boss": is_boss,
		"team": String(unit.get("team", "blue")),
		"seed": abs(id.hash()) % 997,
	})
	_add_shake(4.8 if is_boss else 2.0)
	_trigger_hitstop(0.044 if is_boss else 0.028)
	sfx_requested.emit("unit_down", -16.0 if is_boss else -20.0)
	# Finisher dramatic shockwave ring & brief visual micro-slowmo when a boss or the final enemy falls!
	var team := String(unit.get("team", "blue"))
	if team == "blue":
		var enemies_left := 0
		for u in snapshot.get("units", []):
			if u is Dictionary and String(u.get("team", "")) == "blue" and float(u.get("hp", 0.0)) > 0.0:
				enemies_left += 1
		if is_boss or enemies_left == 0:
			_finisher_rings.append({
				"world": pos,
				"age": 0.0,
				"duration": 0.56 if is_boss else 0.42,
				"boss": is_boss,
			})
			_finisher_flash = 0.12 if is_boss else 0.07
			if not snapshot.get("finished", false):
				_finisher_slowmo = 0.14


func _process(delta: float) -> void:
	_snapshot_age += delta
	_arrival_remaining = maxf(0.0, _arrival_remaining - delta)
	if _motion_enabled:_art_clock += delta
	if snapshot.is_empty():return
	if not _final_falls.is_empty():
		_final_age += delta
		if _final_age >= _final_emphasis_end:
			_final_falls.clear()
			_fall_occluders.clear()
	if _motion_enabled and _hitstop_remaining > 0.0 and not snapshot.get("finished", false):
		_hitstop_remaining = maxf(0.0, _hitstop_remaining - delta)
		if _hitstop_remaining <= 0.0:
			_set_hitstop_pause(false)
		else:
			if _shake_amp > 0.12:
				_shake_phase += delta * 76.0
				_shake_offset = Vector2(roundf(sin(_shake_phase) * _shake_amp), roundf(cos(_shake_phase * 1.37) * _shake_amp * 0.7))
				if is_instance_valid(_actors):_actors.position = _shake_offset
				if is_instance_valid(_overlay):_overlay.position = _shake_offset
			_apply_tint()
			queue_redraw()
			if is_instance_valid(_overlay):_overlay.queue_redraw()
			return
	# Smooth snapshot cadence in the view only. Large teleports and resize snap in _place.
	for id in _sprite_targets:
		if not _sprites.has(id) or id == _dragging_unit_id:continue
		var sprite: AnimatedSprite2D=_sprites[id]
		sprite.position = sprite.position.lerp(_sprite_targets[id], 1.0 - exp(-delta * 24.0))
		var rec: Vector2 = _recoil.get(id, Vector2.ZERO)
		var base_off: Vector2 = sprite.get_meta("base_offset", sprite.offset)
		if not rec.is_zero_approx() and _motion_enabled:
			rec = rec.lerp(Vector2.ZERO, 1.0 - exp(-delta * 18.0))
			if rec.length_squared() < 0.04:
				_recoil.erase(id)
				rec = Vector2.ZERO
			else:
				_recoil[id] = rec
			var inv_scale := Vector2(1.0 / maxf(0.01, absf(sprite.scale.x)), 1.0 / maxf(0.01, absf(sprite.scale.y)))
			sprite.offset = base_off + rec * inv_scale
		else:
			sprite.offset = base_off
	# 持续柔滑跟镜（左下命牌点选后跟随目标移动，目标阵亡或手动拖镜自动解除）
	if not _follow_unit_id.is_empty() and camera_enabled and not _panning and not is_deploying() and (_focus_tween == null or not _focus_tween.is_running()):
		if _sprites.has(_follow_unit_id) and not _was_dead.has(_follow_unit_id):
			var fsp: AnimatedSprite2D = _sprites[_follow_unit_id]
			if is_instance_valid(fsp):
				var desired_delta := size * 0.5 - fsp.position
				if desired_delta.length_squared() > 4.0:
					view_pan += desired_delta * (1.0 - exp(-delta * 8.0))
					_clamp_camera()
					_sync_sprites()
					if is_instance_valid(_effects) and not snapshot.is_empty():
						_effects.sync(snapshot.get("map", {}), _board_rect(), "art")
		else:
			_set_follow_unit("")
	for trail in _health_trails.values():
		trail.hit_time=maxf(0.0,float(trail.hit_time)-delta)
		trail.hold=maxf(0.0,float(trail.hold)-delta)
		if float(trail.hold)<=0.0:trail.echo=move_toward(float(trail.echo),float(trail.current),delta*.8)
	for id in _flash.keys():
		_flash[id]=float(_flash[id])-delta
		if float(_flash[id])<=0.0:_flash.erase(id)
	for id in _fade.keys():_fade[id]=maxf(0.0,float(_fade[id])-delta*1.8)
	for i in range(_popups.size() - 1, -1, -1):
		_popups[i]["age"] = float(_popups[i]["age"]) + delta
		if float(_popups[i]["age"]) >= float(_popups[i]["duration"]):
			_popups.remove_at(i)
	for i in range(_death_bursts.size() - 1, -1, -1):
		_death_bursts[i]["age"] = float(_death_bursts[i]["age"]) + delta
		if float(_death_bursts[i]["age"]) >= float(_death_bursts[i]["duration"]):
			_death_bursts.remove_at(i)
	for i in range(_slash_arcs.size() - 1, -1, -1):
		_slash_arcs[i]["age"] = float(_slash_arcs[i]["age"]) + delta
		if float(_slash_arcs[i]["age"]) >= float(_slash_arcs[i]["duration"]):
			_slash_arcs.remove_at(i)
	for i in range(_scorch_marks.size() - 1, -1, -1):
		_scorch_marks[i]["age"] = float(_scorch_marks[i]["age"]) + delta
		if float(_scorch_marks[i]["age"]) >= float(_scorch_marks[i]["duration"]):
			_scorch_marks.remove_at(i)
	for i in range(_step_dust.size() - 1, -1, -1):
		_step_dust[i]["age"] = float(_step_dust[i]["age"]) + delta
		if float(_step_dust[i]["age"]) >= float(_step_dust[i]["duration"]):
			_step_dust.remove_at(i)
	for i in range(_finisher_rings.size() - 1, -1, -1):
		_finisher_rings[i]["age"] = float(_finisher_rings[i]["age"]) + delta
		if float(_finisher_rings[i]["age"]) >= float(_finisher_rings[i]["duration"]):
			_finisher_rings.remove_at(i)
	if _finisher_flash > 0.0:
		_finisher_flash = maxf(0.0, _finisher_flash - delta)
	if _finisher_slowmo > 0.0:
		_finisher_slowmo = maxf(0.0, _finisher_slowmo - delta)
		if not _hitstop_active:
			var sp := 0.30 if (_motion_enabled and _finisher_slowmo > 0.0 and not snapshot.get("finished", false)) else 1.0
			for sprite: AnimatedSprite2D in _sprites.values():
				if is_instance_valid(sprite):
					sprite.speed_scale = sp
	for sid in _step_cooldown.keys():
		_step_cooldown[sid] = float(_step_cooldown[sid]) - delta
		if float(_step_cooldown[sid]) <= 0.0:
			_step_cooldown.erase(sid)
	if _motion_enabled and _shake_amp > 0.12:
		_shake_amp = maxf(0.0, _shake_amp - delta * 18.0)
		_shake_phase += delta * 64.0
		_shake_offset = Vector2(roundf(sin(_shake_phase) * _shake_amp), roundf(cos(_shake_phase * 1.37) * _shake_amp * 0.7))
	else:
		_shake_amp = 0.0
		_shake_offset = Vector2.ZERO
	if is_instance_valid(_actors):
		_actors.position = _shake_offset
	if is_instance_valid(_overlay):
		_overlay.position = _shake_offset
	for id in _attack_hold.keys():
		_attack_hold[id]=float(_attack_hold[id])-delta
		if float(_attack_hold[id])<=0.0:
			_attack_hold.erase(id)
			if snapshot.get("finished", false) and not _was_dead.has(id) and _sprites.has(id):
				var sprite: AnimatedSprite2D = _sprites[id]
				_play_once(sprite, id, _first_animation(sprite, [&"idle", &"hover", &"float", &"fly"]))
	_apply_tint()
	queue_redraw()
	if is_instance_valid(_overlay):_overlay.queue_redraw()


func _set_actor_light(ambient: Vector3, frost: float, key: Vector3, elevation: float) -> void:
	_scene_ambient = ambient
	_frost_edge = frost
	_actor_key = key
	_light_elevation = elevation
	for sprite: AnimatedSprite2D in _sprites.values():
		_light_actor_material(sprite.material)

func _light_actor_material(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("scene_ambient", _scene_ambient)
	mat.set_shader_parameter("frost_edge", _frost_edge)
	mat.set_shader_parameter("actor_key", _actor_key)

func _apply_tint() -> void:
	for id in _sprites:
		var sprite: AnimatedSprite2D=_sprites[id]
		var tint: Color=_tints.get(id,Color.WHITE)
		tint.a=clampf(float(_fade.get(id,1.0)),0.0,1.0)
		if _motion_enabled and _fall_occluders.has(id):
			var duration: float = _fall_occluders[id]
			var soften := smoothstep(0., .10, _final_age) * (1. - smoothstep(duration, duration + .32, _final_age))
			tint.a *= 1.0 - .62 * soften
		sprite.modulate=tint
		if sprite.material is ShaderMaterial:
			var flash := clampf(float(_flash.get(id, 0.0)) / FLASH_LIFE, 0.0, 1.0)
			sprite.material.set_shader_parameter("hit_flash", flash if _motion_enabled else flash * .35)
			var heat := _spell_remaining(_spell_targets[id]) if _spell_targets.has(id) else 0.0
			sprite.material.set_shader_parameter("ember_rim", heat * (.45 if not _motion_enabled else 1.0))
			var direction: Vector2 = sprite.get_meta("impact_direction", Vector2.ZERO)
			# Rotate about the planted foot, leaving pathfinding and camera coordinates intact.
			sprite.rotation = direction.x * sin((1.0 - flash) * PI * 1.6) * flash * .24 if _motion_enabled else 0.0


func clear() -> void:
	snapshot = {}
	_wave_key = ""
	_last_wave = -1
	_arrival_remaining = 0.0
	_arrival_marks.clear()
	view_zoom=HOME_ZOOM;view_pan=Vector2.ZERO;_camera_map_key="";_last_phase="";_cancel_pan()
	_camera_touched=false
	_set_follow_unit("")
	for id in _sprites.keys():
		var sprite: AnimatedSprite2D = _sprites[id]
		sprite.queue_free()
	_sprites.clear()
	_actions.clear()
	_tints.clear()
	_finished.clear()
	_combo.clear()
	_swing_seen.clear()
	_swings.clear()
	_flash.clear()
	_fade.clear()
	_was_dead.clear()
	_final_falls.clear()
	_fall_occluders.clear()
	_attack_hold.clear()
	_figures.clear();_sprite_targets.clear();_health_trails.clear();_hit_marks.clear();_spell_targets.clear()
	_popups.clear();_popup_seen.clear();_death_bursts.clear()
	_slash_arcs.clear();_scorch_marks.clear();_step_dust.clear();_finisher_rings.clear();_finisher_slowmo = 0.0;_finisher_flash = 0.0;_recoil.clear();_step_cooldown.clear()
	_hovered_unit_id = "";_focused_unit_id = "";_pinned_unit_id = ""
	hovered_unit_changed.emit("")
	pinned_unit_changed.emit("")
	_path_cache_key = "";_path_cache.clear()
	if _focus_tween != null:_focus_tween.kill();_focus_tween = null
	_hitstop_remaining = 0.0;_set_hitstop_pause(false)
	_shake_amp = 0.0;_shake_offset = Vector2.ZERO
	if is_instance_valid(_actors):_actors.position = Vector2.ZERO
	if is_instance_valid(_overlay):_overlay.position = Vector2.ZERO
	_impact_silhouette.masks.clear()
	if is_instance_valid(_overlay):_overlay.queue_redraw()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		if _last_view_size.x>0.0 and _last_view_size.y>0.0:view_pan*=size/_last_view_size
		_last_view_size=size
		if not _camera_touched:
			if is_deploying():_frame_deployment()
			else:_frame_combat()
		_clamp_camera();_refresh_camera()
	elif what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():_cancel_pan()
	elif what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
		if not _bench_drag.is_empty():
			_bench_drag = {}
			_drag_hover_cell = Vector2i(-1, -1)
			queue_redraw()
			if is_instance_valid(_overlay):
				_overlay.queue_redraw()


func _sync_sprites() -> void:
	var cell := _cell_size()
	var seen := {}
	for unit in snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var id := String(unit.get("id", ""))
		if id.is_empty():
			continue
		seen[id] = true
		var sprite: AnimatedSprite2D = _sprites.get(id)
		if sprite!=null and String(sprite.get_meta("visual",""))!=String(unit.get("visual","")):
			sprite.queue_free();sprite=null
			for cache in [_sprites,_actions,_tints,_finished,_combo,_swing_seen,_flash,_fade,_was_dead,_attack_hold,_figures,_sprite_targets,_health_trails]:cache.erase(id)
		if sprite == null:
			sprite = _make_sprite(unit)
			if sprite == null:
				continue
			_sprites[id] = sprite
			if is_instance_valid(_actors):_actors.add_child(sprite)
			else:add_child(sprite)
		_place(sprite, unit, cell)
		_play(sprite, id, unit)
	for id in _sprites.keys():
		if seen.has(id):
			continue
		var stale: AnimatedSprite2D = _sprites[id]
		stale.queue_free()
		_sprites.erase(id)
		_actions.erase(id)
		_tints.erase(id)
		_finished.erase(id)
		_combo.erase(id)
		_swing_seen.erase(id)
		_flash.erase(id)
		_fade.erase(id)
		_was_dead.erase(id)
		_attack_hold.erase(id)
		_figures.erase(id);_sprite_targets.erase(id);_health_trails.erase(id)


func _make_sprite(unit: Dictionary) -> AnimatedSprite2D:
	var visual := String(unit.get("visual", ""))
	var frames := _library.frames(visual) if not visual.is_empty() else null
	if frames == null:
		return null
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.set_meta("visual",visual)
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader:=ShaderMaterial.new();shader.shader=ActorShader;sprite.material=shader
	_light_actor_material(shader)
	shader.set_shader_parameter("source_density",_library.pixel_density(visual))
	sprite.animation_finished.connect(_mark_finished.bind(_unit_key(unit), sprite))
	sprite.light_mask=0
	# 敌方整体压一点冷色，红蓝阵营一眼分得开（不改原图资源）。
	var tint := BLUE_TINT if String(unit.get("team", "red")) == "blue" else RED_TINT
	sprite.modulate = tint
	_tints[String(unit.get("id", ""))] = tint
	return sprite


func _place(sprite: AnimatedSprite2D, unit: Dictionary, cell: Vector2) -> void:
	var id:=_unit_key(unit)
	var position: Vector2=unit.get("position",Vector2.ZERO)
	var target:=_board_rect().position+position*cell
	var resized: bool=not is_equal_approx(float(sprite.get_meta("cell_size",0.0)),cell.y)
	var first_pose := not _sprite_targets.has(id)
	if id == _dragging_unit_id:
		sprite.position = _drag_screen_pos - Vector2(0.0, 8.0)
	elif first_pose or resized or sprite.position.distance_to(target)>cell.y*2.0:
		sprite.position=target
	_sprite_targets[id]=target
	sprite.set_meta("cell_size",cell.y)
	var visual:=String(unit.get("visual",""))
	var frames:=sprite.sprite_frames
	var action: StringName=&"idle" if frames.has_animation(&"idle") else StringName(frames.get_animation_names()[0])
	var texture:=frames.get_frame_texture(action,0) if frames.get_frame_count(action)>0 else null
	var canvas_size:=texture.get_size() if texture!=null else Vector2.ONE
	if not _figure_bounds.has(visual):_figure_bounds[visual]=_library.bounds(visual,action)
	var bounds: Rect2=_figure_bounds[visual]
	if not bounds.has_area():bounds=Rect2(Vector2.ZERO,canvas_size)
	# 全战场统一同像素密度原画标尺：所有人类与魔物共享同一逻辑像素缩放倍率，
	# 像素颗粒粗细全局一致，真实保留原图高矮差与体型对比。
	var density:=_library.pixel_density(visual)
	var factor:=(cell.y*FIGURE_CELLS/AUTHORED_BODY_RULER)/density
	var figure:=maxf(1.0,bounds.size.y)
	var anchor:=Vector2(bounds.get_center().x,bounds.end.y)
	var definition: Dictionary=_library.entries.get(visual,{})
	var authored_height:=float(definition.get("logical_body_height",0.0))
	var authored_pivot: Array=definition.get("logical_pivot",[])
	if authored_pivot.size()==2:
		anchor=Vector2(float(authored_pivot[0]),float(authored_pivot[1]))*density
	if authored_height>0.0:
		figure=authored_height*density
	sprite.scale=Vector2.ONE*factor
	_figures[id]=figure
	sprite.set_meta("head_height",maxf(0.0,anchor.y-bounds.position.y)*factor)
	# Death clears the simulation target. Keep the facing of the blow that landed.
	if first_pose or float(unit.get("hp", 1.0)) > 0.0:
		sprite.flip_h=String(unit.get("team","red"))=="blue"
		var facing_target:=String(unit.get("target_id",""))
		if _sprite_targets.has(facing_target):
			var difference: float=(_sprite_targets[facing_target] as Vector2).x-target.x
			if absf(difference)>cell.x*.08:sprite.flip_h=difference<0.0
	# Idle art defines the grounded pivot; action canvases keep their authored motion.
	# Mirroring the anchor as well as the texture avoids horizontal foot sliding.
	if sprite.flip_h:anchor.x=canvas_size.x-anchor.x
	var base_off := canvas_size * 0.5 - anchor
	sprite.set_meta("base_offset", base_off)
	var rec: Vector2 = _recoil.get(id, Vector2.ZERO)
	if _motion_enabled and not rec.is_zero_approx():
		var inv_scale := Vector2(1.0 / maxf(0.01, absf(sprite.scale.x)), 1.0 / maxf(0.01, absf(sprite.scale.y)))
		sprite.offset = base_off + rec * inv_scale
	else:
		sprite.offset = base_off
	sprite.z_index=0
	if float(unit.get("hp",1.0))>0.0 and _was_dead.has(id):
		_was_dead.erase(id);_fade.erase(id);_combo.erase(id);_attack_hold.erase(id)

## 这个单位在屏幕上有多高（像素）。"首领必须比同职业杂兵大"这件事
## 只看 scale 是比不出来的（各家立绘留白不同，缩放值和体型不是一回事），
## 必须先乘回可见高度。这是那条断言唯一的口径。
func unit_height(id: String) -> float:
	var sprite: AnimatedSprite2D = _sprites.get(id)
	if sprite == null:
		return 0.0
	return float(_figures.get(id, 0.0)) * sprite.scale.y


func _head_height(id: String) -> float:
	var sprite: AnimatedSprite2D=_sprites.get(id)
	return float(sprite.get_meta("head_height",unit_height(id))) if sprite!=null else unit_height(id)


## 这张贴图按全局同像素密度标尺占几格高（相对 AUTHORED_BODY_RULER = 50px）。
func visual_cells(visual: String) -> float:
	var definition: Dictionary=_library.entries.get(visual,{})
	var authored:=float(definition.get("logical_body_height",0.0))
	if authored>0.0:return authored/AUTHORED_BODY_RULER
	var density:=_library.pixel_density(visual)
	if not _figure_bounds.has(visual):
		var act:=_library.default_action(visual)
		if act!=&"":_figure_bounds[visual]=_library.bounds(visual,act)
	var bounds: Rect2=_figure_bounds.get(visual,Rect2())
	if bounds.has_area():return (bounds.size.y/density)/AUTHORED_BODY_RULER
	return VISUAL_CELLS_DEFAULT


## 血条填充色：阵营色为主，低血覆盖成琥珀/红。
## 抽成函数是为了让用例能直接量"够不够亮" —— 颜色藏在 _draw 里就没法守。
func bar_fill(team: String, ratio: float) -> Color:
	if ratio <= 0.25:
		return BAR_LOW
	if ratio <= 0.5:
		return BAR_MID
	return BAR_ALLY if team == "red" else BAR_ENEMY


func _play(sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> void:
	var phase := String(unit.get("phase", "idle"))
	var hp := float(unit.get("hp", 0.0))
	var dying := hp <= 0.0 or phase == "dead"
	if dying:
		if not _was_dead.has(id) and _sprites.has(id):
			_spawn_death_burst(unit)
		_was_dead[id] = true
		_play_once(sprite, id, _first_animation(sprite, [&"death", &"fall", &"idle"]))
		# 少数怪物（比如虚空法师）只有 attack/idle 两套动作，没有死亡帧。
		# 让它原地淡出，总比死了还站着像活人强。
		var has_landing_pose := sprite.animation == &"death" or (sprite.animation == &"fall" and not sprite.sprite_frames.get_animation_loop(&"fall"))
		if not has_landing_pose and not _fade.has(id):
			_fade[id] = 1.0
		return
	# 出招：认出手流水号，不看 phase。
	var swing := int(_swings.get(id, 0))
	if swing > int(_swing_seen.get(id, 0)):
		_swing_seen[id] = swing
		var swing_anim := _attack_animation(sprite, id)
		_actions[id] = swing_anim
		_finished.erase(id)
		_attack_hold[id] = _animation_span(sprite, swing_anim)
		if _motion_enabled:
			# Crisp forward attack lunge along facing direction (snaps back in _process).
			var dir_x := -1.0 if sprite.flip_h else 1.0
			_recoil[id] = Vector2(dir_x * (7.5 if bool(unit.get("boss", false)) else 5.5), -1.0)
		if sprite.material is ShaderMaterial:
			sprite.material.set_shader_parameter("ordinary_swing", 1.0 if swing_anim in ATTACK_CANDIDATES and not unit.get("boss", false) else 0.0)
		sprite.play(swing_anim)
		sprite.set_frame_and_progress(0, 0.0)
		return
	# 这一刀还没演完就别切走：美术的攻击动作最长 1.6 秒（虚空巨像），
	# 内核的出手节奏不可能等它，但观感上必须让动作走完，否则永远是残影。
	if float(_attack_hold.get(id, 0.0)) > 0.0:
		return
	var wanted := &"idle"
	if phase == "moving" and not snapshot.get("finished", false):
		wanted = _first_animation(sprite, [&"run", &"walk", &"runfast", &"move", &"float", &"hover", &"fly", &"crawl", &"slither", &"idle"])
		if _motion_enabled and not _step_cooldown.has(id) and _step_dust.size() < 24:
			_step_cooldown[id] = 0.24
			_step_dust.append({
				"world": unit.get("position", Vector2.ZERO),
				"facing": -1.0 if sprite.flip_h else 1.0,
				"age": 0.0,
				"duration": 0.30,
			})
	else:
		wanted = _first_animation(sprite, [&"idle", &"run", &"walk"])
	_play_once(sprite, id, wanted)


## 这个动作播完要多久。0 帧或帧率标成 0 的资源直接兜到最小占位时间。
func _animation_span(sprite: AnimatedSprite2D, name: StringName) -> float:
	var frames := sprite.sprite_frames
	if not frames.has_animation(name):
		return ATTACK_MIN_HOLD
	var speed := maxf(0.01, frames.get_animation_speed(name))
	return maxf(ATTACK_MIN_HOLD, float(frames.get_frame_count(name)) / speed)


## 切到某个动作。一次性动作（死亡）播完就停住，不重播。
func _play_once(sprite: AnimatedSprite2D, id: String, wanted: StringName) -> void:
	if String(_actions.get(id, "")) == String(wanted):
		# 同一个动作：循环动作接着放，一次性动作已经停住了就别再重启。
		if sprite.is_playing() or _finished.has(id):
			return
	_actions[id] = wanted
	_finished.erase(id)
	if sprite.material is ShaderMaterial:
		sprite.material.set_shader_parameter("ordinary_swing", 0.0)
	sprite.play(wanted)


## 这一次出招播哪一套。只有一套攻击动作的角色永远播它自己；
## 有 attack1/2/3 的角色按出手次数轮换，连续攻击才不会每刀都一样。
func _attack_animation(sprite: AnimatedSprite2D, id: String) -> StringName:
	var pool: Array[StringName] = []
	for candidate in ATTACK_CANDIDATES:
		if sprite.sprite_frames.has_animation(candidate):
			pool.append(candidate)
	if pool.is_empty():
		return _first_animation(sprite, [&"idle"])
	if pool.size() == 1:
		return pool[0]
	var combo := int(_combo.get(id, 0)) + 1
	_combo[id] = combo
	return pool[(combo - 1) % pool.size()]


## 一次性动作播完了：记住它，等下一次真的切到别的动作时再清掉。
func _mark_finished(id: String, sprite: AnimatedSprite2D) -> void:
	if _sprites.get(id) == sprite and String(_actions.get(id, "")) == String(sprite.animation):
		_finished[id] = true


# Measure the remaining authored frames from the pose actually on screen. Actors
# that finished dying earlier in this wave do not take part in the final beat.
func mark_final_falls() -> float:
	_final_falls.clear()
	_final_age = 0.0
	var longest := 0.0
	for id in _was_dead:
		var sprite: AnimatedSprite2D = _sprites[id]
		var seconds := float(_fade.get(id, 0.0)) / 1.8
		if sprite.animation in [&"death", &"fall"] and sprite.is_playing() and not sprite.sprite_frames.get_animation_loop(sprite.animation):
			var frames := sprite.sprite_frames
			var remaining := -sprite.frame_progress * frames.get_frame_duration(sprite.animation, sprite.frame)
			for frame in range(sprite.frame, frames.get_frame_count(sprite.animation)):
				remaining += frames.get_frame_duration(sprite.animation, frame)
			var fps := absf(sprite.get_playing_speed()) * frames.get_animation_speed(sprite.animation)
			if fps > 0.0:
				seconds = remaining / fps
		if seconds > .01:
			_final_falls[id] = seconds
			longest = maxf(seconds, longest)
	_final_emphasis_end = longest + .32
	_fall_occluders.clear()
	for fallen_id in _final_falls:
		var fallen: AnimatedSprite2D = _sprites[fallen_id]
		var body := _fall_body_rect(fallen_id)
		for id in _sprites:
			if _final_falls.has(id):
				continue
			var other: AnimatedSprite2D = _sprites[id]
			if other.position.y < fallen.position.y or (is_equal_approx(other.position.y, fallen.position.y) and other.get_index() < fallen.get_index()):
				continue
			var overlap := body.intersection(_fall_body_rect(id)).get_area()
			if overlap > body.get_area() * .10:
				_fall_occluders[id] = maxf(_fall_occluders.get(id, 0.0), _final_falls[fallen_id])
	return longest

func _fall_body_rect(id: String) -> Rect2:
	var sprite: AnimatedSprite2D = _sprites[id]
	var bounds: Rect2 = _figure_bounds[sprite.get_meta("visual")]
	var height := maxf(1., bounds.size.y * sprite.scale.y)
	var width := clampf(bounds.size.x * sprite.scale.x, height * .33, height * 1.25)
	return Rect2(sprite.position - Vector2(width * .5, _head_height(id)), Vector2(width, height))

func _draw_final_falls(cell: Vector2) -> void:
	if not _motion_enabled:
		return
	for id in _final_falls:
		var phase := _final_age / float(_final_falls[id])
		if phase >= 1.0 or not _sprites.has(id):
			continue
		var sprite: AnimatedSprite2D = _sprites[id]
		var radius := clampf(unit_height(id) * .40, cell.x * .20, cell.x * .47)
		var fade := (1.0 - smoothstep(.45, 1.0, phase)) * .85
		# Two short lit edges at the feet guide the eye without covering the body.
		draw_set_transform(sprite.position, 0., Vector2(1., .40))
		for angle: float in [.24, 2.14]:
			draw_arc(Vector2.ZERO, radius, angle, angle+.76, 6, Color("413a34", fade), 3.2, true)
			draw_arc(Vector2.ZERO, radius, angle, angle+.76, 6, Color("ead3a4", fade), 1.5, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _first_animation(sprite: AnimatedSprite2D, candidates: Array) -> StringName:
	for name in candidates:
		if sprite.sprite_frames.has_animation(name):
			return name
	return sprite.sprite_frames.get_animation_names()[0] if sprite.sprite_frames.get_animation_names().size() > 0 else &"idle"


func _cell_size() -> Vector2:
	return Vector2.ONE * (_board_rect().size.x / maxi(1,_cols))


## 正式远征与地图编辑器共用动态美术；碰撞仍由原战斗核心决定。
func _draw_map() -> void:
	_art.draw(self,snapshot.get("map",{}),_board_rect(),false,"art",_art_clock)


## Shadows are drawn below every actor. UI / impact accents are a separate sibling above actors.
func _unit_center(unit: Dictionary, cell: Vector2) -> Vector2:
	var id:=_unit_key(unit)
	if _sprites.has(id):return (_sprites[id] as AnimatedSprite2D).position-_board_rect().position
	return (unit.get("position",Vector2.ZERO) as Vector2)*cell

func _draw_unit_shadows(cell: Vector2) -> void:
	var origin:=_board_rect().position
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary:continue
		var id:=_unit_key(unit)
		var opacity:=float(_fade.get(id,1.0))
		if float(unit.get("hp",1.0))<=0.0:opacity*=.45
		var sprite: AnimatedSprite2D = _sprites.get(id)
		var foot:=sprite.position if sprite!=null else origin+(unit.get("position",Vector2.ZERO) as Vector2)*cell
		var radius:=cell.x*.24
		var contact:=1.0
		if sprite != null:
			var bounds: Rect2=_figure_bounds.get(sprite.get_meta("visual"),Rect2())
			var height: float=unit_height(id)
			radius=clampf(bounds.size.x*sprite.scale.x*.48,cell.x*.10,minf(height*.49,cell.x*.55))
			var hover:=maxf(0.,_head_height(id)-bounds.size.y*sprite.scale.y)
			contact=1.-.68*smoothstep(.015,.26,hover/cell.y)
			# Project the displayed frame about its grounded pivot, including recoil and facing.
			var frame:=sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
			if frame!=null and _actor_key.length_squared()>.0001:
				var cast:=clampf(.31/sqrt(_light_elevation),.24,.50)
				var projection:=Transform2D(Vector2.RIGHT,Vector2(-cast,-cast*.51),foot)
				var pose:=Transform2D(sprite.rotation,sprite.scale,0.,Vector2.ZERO)
				draw_set_transform_matrix(projection*pose)
				var extent:=frame.get_size()
				var facing:=Vector2(-1 if sprite.flip_h else 1,1)
				var frame_rect:=Rect2(sprite.offset-extent*.5,extent*facing)
				draw_texture_rect(frame,frame_rect,false,Color(.085,.10,.13,minf(.31,_actor_key.length()*.87)*opacity))
		# A short, dense contact at the boot and a softer ambient shadow on the ground.
		for i in 3:
			var spread:=1.-float(i)*.26
			draw_set_transform(foot+Vector2(radius*.10,cell.y*.022),0.,Vector2(radius*spread,maxf(1.,radius*.29)*spread))
			draw_circle(Vector2.ZERO,1.,Color(.09,.105,.12,(.075+i*.065)*opacity*contact))

	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_projectiles(canvas: CanvasItem,cell: Vector2) -> void:
	for projectile in snapshot.get("projectiles",[]):
		if not projectile is Dictionary:continue
		var position: Vector2=projectile.get("position",Vector2.ZERO)
		var destination: Vector2=projectile.get("destination",position)
		var from:=position*cell-Vector2(0,cell.y*.32)
		var to:=destination*cell-Vector2(0,cell.y*.32)
		var step: Vector2=(to-from).normalized() if to.distance_to(from)>.001 else Vector2.RIGHT
		if String(projectile.get("kind","arrow"))=="fireball":
			var ground := position * cell
			var remaining := position.distance_to(destination)
			var origin: Vector2 = projectile.get("launch_position", destination)
			var travel := origin.distance_to(destination)
			var source := str(projectile.get("source_id", ""))
			var release_height := maxf(cell.y * .32, _head_height(source) - unit_height(source) * .38)
			var airborne := clampf(remaining / maxf(.01, travel), 0., 1.) if travel > .01 else smoothstep(0., 1., remaining)
			var lift := release_height * airborne
			var slope := release_height
			if _motion_enabled:
				lift += cell.y * .24 * sin(PI * airborne)
				slope += cell.y * .24 * PI * cos(PI * airborne)
			var head := ground - Vector2.DOWN * lift
			var tangent := (step + Vector2.DOWN * slope / maxf(cell.x, travel * cell.x)).normalized()
			var radius := clampf(cell.x * .075, 2.4, 6.0)
			if _motion_enabled and not tangent.is_zero_approx():
				_impact_stroke(canvas, head - tangent * radius * 4.8, head, radius * .85, Color("b75a36", .78))
				_impact_stroke(canvas, head - tangent * radius * 2.9, head, radius * .57, Color("f8bb66"))
			canvas.draw_circle(head, radius, Color("ce793f"))
			canvas.draw_circle(head + tangent * radius * .2, radius * .65, Color("fff0c2"))
		else:
			var target:=str(projectile.get("target_id",""))
			for unit in snapshot.get("units",[]):
				if _unit_key(unit)!=target:continue
				var aim: Vector2=unit.position
				var flight:=aim-position
				if not flight.is_zero_approx():
					step=flight.normalized()
					var fraction:=Hurt.swept_hit_fraction(position,aim,unit)
					var remaining:=flight.length()*cell.x*(fraction if is_finite(fraction) else 1.)
					var contact:=_body_contact(target,aim*cell,step,cell,remaining<cell.x*1.15)
					var launch: Vector2=projectile.get("launch_position",position)
					var flown:=launch.distance_to(position)*cell.x
					var source:=str(projectile.get("source_id",""))
					var height:=_head_height(source)
					if height>0.:from=position*cell-Vector2(0,height-unit_height(source)*.37)
					var weight:=flown/maxf(.001,flown+remaining) if projectile.has("launch_position") else 1.-smoothstep(.15,1.15,remaining/cell.x)
					from=from.lerp(contact-step*remaining,weight)
				break
			var length := maxf(6.0, cell.x * .31)
			var tail := from - step * length
			var normal := step.orthogonal()
			var shaft := Color("f1d9a7") if String(projectile.get("team", "red")) == "red" else Color("c5dce5")
			canvas.draw_line(tail, from, Color("473c35"), 2.6, true)
			canvas.draw_line(tail, from, shaft, 1.1, true)
			canvas.draw_colored_polygon(PackedVector2Array([from + step * 2, from - step * length * .26 + normal * 2,
				from - step * length * .26 - normal * 2]), shaft)
			for side in [-1, 1]:
				canvas.draw_line(tail + step * 3.0, tail + normal * side * 2.0, shaft, 1.2, true)

func _hit_key(hit: Dictionary) -> Variant:
	if hit.has("serial"):return hit.serial
	return [hit.get("kind","melee"),hit.get("source_id",""),hit.get("target_id",""),hit.get("position",Vector2.ZERO)]

# Strike angles in facing-local space, read from each clip's release and follow-through.
# A forward lunge (including a creature's bite) uses the attack axis directly.
const SWING_ANGLES := {
	"Humans/Knight/Bulwark": {&"attack1":.68,&"attack2":-.65,&"attack3":.98},
	"Humans/Assassin/Assassin": {&"attack1":-.70,&"attack2":.86},
	"Humans/Knight/Commander": {&"attack1":-.52,&"attack2":0.0},
	"Humans/Assassin/ShadowBlade": {&"attack1":0.0,&"attack2":-.63},
	"Monsters/Undead/DreadKnight": {&"attack1":.79,&"attack2":.24},
	"Monsters/Inferno/PitLord": {&"attack":.72}
}

func _swing_tangent(source: AnimatedSprite2D, incoming: Vector2) -> Vector2:
	if source == null:
		return incoming
	var angles: Dictionary = SWING_ANGLES.get(source.get_meta("visual", ""), {})
	if not angles.has(source.animation):
		return incoming
	# The frame mirrors horizontally even when two fighters approach diagonally.
	var tangent := Vector2.from_angle(float(angles[source.animation]))
	if source.flip_h:
		tangent.x = -tangent.x
	return tangent

# The body envelope excludes distant weapon tips. Resolve the near side against
# the opaque pixels of the displayed frame, including facing, hover and recoil.
func _body_contact(target: String, foot: Vector2, incoming: Vector2, cell: Vector2, sample_frame: bool=true) -> Vector2:
	var sprite: AnimatedSprite2D=_sprites.get(target)
	var height:=cell.y*.62
	var width:=height*.54
	var head:=height
	if sprite!=null:
		var bounds: Rect2=_figure_bounds.get(sprite.get_meta("visual"),Rect2())
		head=_head_height(target)
		height=clampf(bounds.size.y*sprite.scale.y,1.0,maxf(1.0,unit_height(target)*1.25))
		width=clampf(bounds.size.x*sprite.scale.x*.62,height*.30,height*1.35)
		foot=sprite.position-_board_rect().position
	var center:=foot+Vector2(0,-head+height*.52)
	var radii:=Vector2(maxf(1.,width*.5),maxf(1.,height*.31))
	var reach:=1./maxf(.0001,(incoming/radii).length())
	if sprite!=null and sample_frame:
		var origin:=_board_rect().position
		return _impact_silhouette.edge(sprite,origin+center,incoming,reach*1.14)-origin
	return center-incoming*reach

func _hit_direction(hit: Dictionary) -> Vector2:
	var incoming: Vector2=hit.get("incoming",Vector2.ZERO)
	if not incoming.is_zero_approx():return incoming.normalized()
	var source := String(hit.get("source_id", ""))
	if _sprite_targets.has(source):
		var contact: Vector2 = hit.get("position", Vector2.ZERO)
		var point := _board_rect().position + contact * _cell_size()
		var delta: Vector2 = point - _sprite_targets[source]
		if delta.length_squared() > .01:
			return delta.normalized()
	var actor: AnimatedSprite2D=_sprites.get(source)
	return Vector2.LEFT if actor!=null and actor.flip_h else Vector2.RIGHT


## A stepped pixel slash stroke aligned to integer screen coordinates.
func _impact_stroke(canvas: CanvasItem, start: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var s := start.round()
	var t := tip.round()
	var dir := t - s
	if dir.length_squared() < 0.01:
		canvas.draw_rect(Rect2(s, Vector2(2, 2)), color)
		return
	var normal := (dir.normalized().orthogonal() * maxf(1.0, roundf(width))).round()
	var shoulder := s.lerp(t, .28).round()
	canvas.draw_colored_polygon(PackedVector2Array([s, (shoulder + normal).round(), t, (shoulder - normal).round()]), color)


func _spell_remaining(hit: Dictionary) -> float:
	var duration := float(hit.get("duration", snapshot.get("hit_life", .26)))
	return clampf((float(hit.life) - _snapshot_age) / maxf(.01, duration), 0., 1.)

# All ground marks use the fixed detonation point, including a clean miss.
func _draw_spell_ground(cell: Vector2) -> void:
	var origin := _board_rect().position
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary or hit.get("kind") != "fireball":
			continue
		var fade := _spell_remaining(hit)
		if fade <= 0.0:
			continue
		var center: Vector2 = origin + hit.position * cell
		var reach := maxf(0., float(hit.get("aoe_radius", 0.0))) * cell.x
		var pixel := clampf(roundf(cell.x / 45.), 1., 3.)
		var age := 1.0 - fade
		var spread := 1.0 - pow(1.0 - minf(age / .58, 1.), 2.) if _motion_enabled else 1.0
		var radius := reach * lerpf(.16, 1.0, spread)
		var heat := fade * (.68 if not _motion_enabled else 1.0)
		# Broken fire-front with a charred outer lip. Open spaces preserve terrain detail.
		if radius > pixel:
			for i in 7:
				var start := i * TAU / 7. + .10
				var end := start + (.67 if i % 2 == 0 else .49) * (1.0 - age * .36)
				draw_arc(center, radius, start, end, 8, Color("583c35", heat * .83), pixel * 2.8)
				draw_arc(center, radius, start, end, 8, Color("edaa61", heat), pixel * 1.45)
				draw_arc(center, radius, start, lerpf(start, end, .36), 4, Color("fff0bd", heat), pixel)
		# Three short streaks travel inside the front, then break into cooling embers.
		if _motion_enabled and reach > pixel * 4.0:
			for angle: float in [.48, 2.81, 4.37]:
				var ray := Vector2.from_angle(angle)
				var tip := center + ray * radius * .88
				var tail := tip - ray * minf(radius * .42, pixel * (1.2 + 5.0 * fade))
				_impact_stroke(self, tail, tip, pixel * .92, Color("e38b4d", heat))
		var coal := pixel * (1.8 + fade * 1.4)
		draw_polyline(PackedVector2Array([center + Vector2(-coal*2.,coal*.45), center,
			center + Vector2(coal*1.85,-coal*.6)]),Color("553b33",fade),pixel*2.)
		draw_rect(Rect2((center-Vector2(coal, pixel)).round(),Vector2(coal*2., pixel*2.)),Color("efab69",fade))
		draw_rect(Rect2(center.round(),Vector2(pixel,pixel)),Color("fff2c6",fade))

func _draw_hits(canvas: CanvasItem, cell: Vector2) -> void:
	var life := maxf(.01, float(snapshot.get("hit_life", .26)))
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary:continue
		var ratio := clampf((float(hit.get("life", 0.0)) - _snapshot_age) / life, 0.0, 1.0)
		if ratio <= 0.0:continue
		var age := 1.0 - ratio
		var target := String(hit.get("target_id", ""))
		var center: Vector2 = hit.get("position", Vector2.ZERO) * cell
		var kind := String(hit.get("kind", "melee"))
		if kind == "fireball":continue
		var mark: Dictionary=_hit_marks.get(_hit_key(hit),{})
		if mark.is_empty():continue
		var direction: Vector2=mark.incoming
		center=_body_contact(target,center,direction,cell)
		var ivory := Color("fff1cc", ratio)
		if not _motion_enabled:
			var r := clampf(roundf(cell.x * .05), 2.0, 4.0)
			var c := center.round()
			canvas.draw_rect(Rect2(c - Vector2(r, 1), Vector2(r * 2.0 + 1.0, 2.0)), ivory)
			canvas.draw_rect(Rect2(c - Vector2(1, r), Vector2(2.0, r * 2.0 + 1.0)), ivory)
			continue
		var unit_size:=unit_height(target)
		var span:=clampf(unit_size*.46,cell.x*.18,cell.x*.52) if unit_size>0 else cell.x*.32
		var metal:=Color("d4e7e9" if mark.cool else "ffe6b5",ratio)
		var dark:=Color("384a56" if mark.cool else "604333",ratio*.94)
		var pixel:=maxf(1.,roundf(cell.x/42.))
		if kind=="melee":
			var cut: Vector2=mark.cut
			# A short entry stroke points back to the attacker's side. The blade
			# then travels through the contact; its tail lifts away on recovery.
			var sweep:=smoothstep(.05,.86,age)
			var tip:=center+cut*span*(sweep*.90+.10)
			var tail:=center+cut*span*(sweep-.74)
			_impact_stroke(canvas,tail,tip,pixel*1.65,dark)
			_impact_stroke(canvas,tail,tip,pixel*.93,metal)
			if age<.32:
				_impact_stroke(canvas,center-direction*span*.57,center,pixel*.85,metal)
		else:
			# Leave a few pixels of shaft at the entry side before it disappears.
			var notch:=center+direction*pixel
			_impact_stroke(canvas,notch-direction*span*(.54-.30*age),notch,pixel*1.05,dark)
			_impact_stroke(canvas,notch-direction*span*(.52-.30*age),notch,pixel*.57,metal)
		if age<.38:
			canvas.draw_rect(Rect2(center.round()-Vector2.ONE*pixel,Vector2.ONE*pixel*2.),ivory)
		for angle in [-.66,.84]:
			var chip:=(-direction).rotated(angle)
			var root:=center+chip*span*(.05+.47*age)
			_impact_stroke(canvas,root,root+chip*span*(.23-.13*age),pixel*.78,metal)


func _draw_combat_overlay(canvas: CanvasItem) -> void:
	if snapshot.is_empty():return
	var cell:=_cell_size()
	canvas.draw_set_transform(_board_rect().position)
	if not snapshot.get("finished", false):
		_draw_projectiles(canvas,cell)
	_draw_hits(canvas,cell)
	_draw_slash_arcs(canvas, cell)
	var placed: Array=[]
	var units_with_bars: Array=[]
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary or float(unit.get("hp",0.0))<=0.0:continue
		if _show_health_bar(unit):
			units_with_bars.append(unit)
		else:
			var at:=(_head_anchor(unit,cell)-Vector2(2,4)).round()
			_draw_faction_seal(canvas,at,str(unit.get("team","red")))
	# Quiet markers stay at their own heads. Only visible bars compete for space.
	units_with_bars.sort_custom(func(a,b):return _unit_key(a)<_unit_key(b))
	for unit in units_with_bars:
		var bar:=_place_bar(unit,cell,placed)
		var anchor:=_head_anchor(unit,cell).round()
		if anchor.y-bar.end.y>4.0:
			canvas.draw_rect(Rect2(Vector2(anchor.x,bar.end.y),Vector2(1,anchor.y-bar.end.y)),Color(BAR_BACK,.32))
		_draw_health_bar(canvas,unit,bar)
		# Anchor each ember to its own allocated lane, even at identical foot positions.
		var id := _unit_key(unit)
		if _spell_targets.has(id):
			var heat := _spell_remaining(_spell_targets[id])
			if heat > 0.0:
				var end := Vector2(bar.end.x + 1., bar.position.y - 1.)
				canvas.draw_rect(Rect2(end,Vector2(4,4)),Color("644136",heat))
				canvas.draw_rect(Rect2(end + Vector2(1,-1),Vector2(2,4)),Color("efa35d",heat))
				canvas.draw_rect(Rect2(end + Vector2(2,-2),Vector2(1,2)),Color("ffe4a4",heat))
	_draw_death_bursts(canvas, cell)
	_draw_finisher_rings(canvas, cell)
	_draw_damage_popups(canvas, cell)
	if is_deploying():
		_draw_deployment_overlay(canvas, cell)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_vignette(canvas)


## 布阵态射程圈、朝向虚线与拖出下阵轻签（支持场上拖拽与底部纯备战席拖入）。
func _draw_deployment_overlay(canvas: CanvasItem, cell: Vector2) -> void:
	var focus_unit: Dictionary = {}
	var preview_world := Vector2.ZERO
	var valid_preview := true
	var show_recall := false
	var is_drag := false
	if not _bench_drag.is_empty():
		is_drag = true
		var bstate := _bench_hover_state(_drag_hover_cell, _bench_drag)
		valid_preview = bool(bstate.valid)
		if valid_preview:
			focus_unit = _bench_drag
			preview_world = Vector2(_drag_hover_cell) + Vector2(0.5, 0.5)
	elif not _dragging_unit_id.is_empty():
		is_drag = true
		for unit in snapshot.get("units", []):
			if unit is Dictionary and _unit_key(unit) == _dragging_unit_id:
				focus_unit = unit
				break
		var hstate := _deploy_hover_state(_drag_hover_cell)
		valid_preview = bool(hstate.valid)
		show_recall = bool(hstate.get("recall", false))
		preview_world = (Vector2(_drag_hover_cell) + Vector2(0.5, 0.5)) if valid_preview else (focus_unit.get("position", Vector2.ZERO) as Vector2)
	elif not _hovered_unit_id.is_empty():
		for unit in snapshot.get("units", []):
			if unit is Dictionary and _unit_key(unit) == _hovered_unit_id and float(unit.get("hp", 0.0)) > 0.0:
				focus_unit = unit
				preview_world = unit.get("position", Vector2.ZERO) as Vector2
				break
	if show_recall:
		var local_cur := _drag_screen_pos - _board_rect().position
		var tag := "松手下阵"
		var f := UI.Typography.CAPTION
		var tw := f.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var pill := Rect2(roundf(local_cur.x - tw * 0.5 - 10.0), roundf(local_cur.y + 8.0), roundf(tw + 20.0), 22.0)
		canvas.draw_rect(Rect2(pill.position + Vector2(1.0, 2.0), pill.size), Color(0.14, 0.10, 0.06, 0.24))
		canvas.draw_rect(pill, Color("f6efe0", 0.95))
		canvas.draw_rect(Rect2(pill.position, Vector2(pill.size.x, 1.5)), Color(1.0, 0.99, 0.95, 0.88))
		canvas.draw_rect(Rect2(pill.position.x, pill.end.y - 1.5, pill.size.x, 1.5), Color("b84432", 0.55))
		canvas.draw_string(f, Vector2(pill.position.x + 10.0, pill.position.y + 15.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("a63c2c"))
		return
	if focus_unit.is_empty():
		return
	var atk_range := float(focus_unit.get("range", 1.2))
	var is_enemy := String(focus_unit.get("team", "red")) == "blue"
	var is_ranged := bool(focus_unit.get("can_fixed", false)) or atk_range >= 2.2
	var center := (preview_world * cell).round()
	var radius := maxf(cell.x * 0.65, atk_range * cell.x)
	# 清雅和风半透射程晕 + 细腻圆弧虚线（彻底去除厚重黑方点）
	var wash_col := Color("4f89b0", 0.09) if is_enemy else (Color("e8c468", 0.11 if is_drag else 0.08) if is_ranged else Color("d86448", 0.10 if is_drag else 0.07))
	var arc_col := Color("7ab3d4", 0.68) if is_enemy else (Color("f5dc96", 0.86 if is_drag else 0.64) if is_ranged else Color("eba286", 0.82 if is_drag else 0.60))
	canvas.draw_circle(center, radius, wash_col)
	var segs := clampi(roundi(radius * 0.30), 20, 44)
	var step_a := TAU / float(segs)
	for i in segs:
		var a0 := float(i) * step_a
		var a1 := a0 + step_a * 0.56
		canvas.draw_arc(center, radius, a0, a1, 3, arc_col, 1.5, true)


func _draw_scorch_marks(cell: Vector2) -> void:
	if not _motion_enabled or _scorch_marks.is_empty():
		return
	var origin := _board_rect().position
	var px := maxf(2.0, roundf(cell.x / 24.0))
	for mark in _scorch_marks:
		var t := clampf(float(mark.get("age", 0.0)) / maxf(0.01, float(mark.get("duration", 2.6))), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.45, 1.0, t)
		if fade <= 0.01:
			continue
		var center: Vector2 = (origin + (mark.get("world", Vector2.ZERO) as Vector2) * cell).round()
		var rx := roundf(float(mark.get("radius", 0.8)) * cell.x * 0.56)
		var ry := roundf(rx * 0.42)
		# Organic 3-tier stepped pixel cinder scorch (lets stone masonry breathe through without looking boxy!).
		var outer_col := Color("1e1510", 0.22 * fade)
		var mid_col := Color("17100c", 0.28 * fade)
		var core_col := Color("120c09", 0.34 * fade)
		var sx1 := roundf(rx * 0.32)
		var sy1 := roundf(ry * 0.35)
		draw_rect(Rect2(center.x - rx + sx1, center.y - ry, (rx - sx1) * 2.0, ry * 2.0), outer_col)
		draw_rect(Rect2(center.x - rx, center.y - ry + sy1, rx * 2.0, (ry - sy1) * 2.0), outer_col)
		var mrx := roundf(rx * 0.72)
		var mry := roundf(ry * 0.70)
		draw_rect(Rect2(center.x - mrx + px, center.y - mry, (mrx - px) * 2.0, mry * 2.0), mid_col)
		draw_rect(Rect2(center.x - mrx, center.y - mry + px, mrx * 2.0, (mry - px) * 2.0), mid_col)
		var crx := roundf(rx * 0.42)
		var cry := roundf(ry * 0.40)
		draw_rect(Rect2(center.x - crx, center.y - cry, crx * 2.0, cry * 2.0), core_col)
		if t < 0.48:
			var ember_fade := (1.0 - t / 0.48) * 0.88
			for k in 5:
				var a := float(k) * 1.26 + 0.35
				var ep := (center + Vector2(cos(a) * rx * 0.52, sin(a) * ry * 0.52 - t * 14.0)).round()
				draw_rect(Rect2(ep, Vector2(px, px)), Color("f6b45c", ember_fade))


func _draw_unit_rings(cell: Vector2) -> void:
	var origin := _board_rect().position
	var px := maxf(2.0, roundf(cell.x / 28.0))
	var pulse := (0.5 + 0.5 * sin(_art_clock * 3.6)) if _motion_enabled else 0.5
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		var id := _unit_key(unit)
		var is_boss := bool(unit.get("boss", false))
		var is_pinned := (id == _pinned_unit_id)
		var is_focus := (id == _focused_unit_id or id == _hovered_unit_id or is_pinned)
		if not is_boss and not is_focus:
			continue
		var sprite: AnimatedSprite2D = _sprites.get(id)
		var foot := (sprite.position if sprite != null else origin + (unit.get("position", Vector2.ZERO) as Vector2) * cell).round()
		if is_boss:
			var ratio := clampf(float(unit.get("hp", 0.0)) / maxf(1.0, float(unit.get("max_hp", 1.0))), 0.0, 1.0)
			var enraged := ratio <= 0.30
			var rx := clampf(roundf(cell.x * 0.64), 20.0, 48.0)
			var ry := roundf(rx * 0.36)
			var ring_col := Color("d95b3c", 0.54 + 0.22 * pulse) if enraged else Color("d1a552", 0.44 + 0.18 * pulse)
			var dim_col := Color("2b1b12", 0.45)
			# Crisp stepped pixel octagonal boss aura ring around the boss's feet.
			for k in 12:
				var a := float(k) * (TAU / 12.0) + (_art_clock * 0.45 if _motion_enabled else 0.0)
				var pt := (foot + Vector2(cos(a) * rx, sin(a) * ry)).round()
				draw_rect(Rect2(pt + Vector2(0, 1), Vector2(px + 1.0, px)), dim_col)
				draw_rect(Rect2(pt, Vector2(px + (1.0 if k % 3 == 0 else 0.0), px)), ring_col)
		if is_focus:
			var team := str(unit.get("team", "red"))
			var rx := clampf(roundf(cell.x * (0.58 if is_boss else 0.40)), 14.0, 42.0)
			var ry := roundf(rx * 0.38)
			var hi_col := Color("f5d784", 0.88) if team == "red" else Color("9cd2e6", 0.86)
			for k in 10:
				var a := float(k) * (TAU / 10.0)
				var pt := (foot + Vector2(cos(a) * rx, sin(a) * ry)).round()
				draw_rect(Rect2(pt, Vector2(px, px)), hi_col)


func _ensure_nav_terrain() -> bool:
	var map_data: Dictionary = snapshot.get("map", {})
	if map_data.is_empty():
		return false
	var key := JSON.stringify([map_data.get("width", 0), map_data.get("height", 0), map_data.get("terrain", [])])
	if _nav_terrain != null and _nav_map_key == key:
		return true
	_nav_terrain = NavTerrain.new()
	_nav_terrain.configure(map_data)
	_nav_terrain.prepare_navigation([Vector2.ZERO])
	_nav_map_key = key
	_path_cache_key = ""
	_path_cache.clear()
	return true


## 只读计算指定单位（我方或敌方）当前的真实寻路移动轨迹，完全复用点圆战斗内核的 Terrain + Hurt 规则。
func movement_preview_for(unit_id: String, override_pos: Variant = null, override_unit: Dictionary = {}) -> Dictionary:
	if snapshot.is_empty() or snapshot.get("finished", false):
		return {"valid": false}
	if not _ensure_nav_terrain():
		return {"valid": false}
	var subject: Dictionary = {}
	if not override_unit.is_empty():
		subject = override_unit
	else:
		for u in snapshot.get("units", []):
			if u is Dictionary and _unit_key(u) == unit_id and float(u.get("hp", 0.0)) > 0.0:
				subject = u
				break
	if subject.is_empty():
		return {"valid": false}
	var team := String(subject.get("team", "red"))
	var start_pos: Vector2 = override_pos if (override_pos is Vector2) else (subject.get("position", Vector2.ZERO) as Vector2)
	var is_fixed: bool = bool(subject.get("fixed", false)) or bool(_nav_terrain.is_fixed(start_pos))
	var query_unit := {
		"id": unit_id,
		"team": team,
		"position": start_pos,
		"range": float(subject.get("range", 1.2)),
		"fixed": is_fixed,
		"move_speed": float(subject.get("move_speed", 1.0)),
		"hurt_shape": String(subject.get("hurt_shape", "circle")),
		"hurt_radius": float(subject.get("hurt_radius", 0.3)),
		"body_size": subject.get("body_size", Vector2(0.6, 0.6)),
		"hp": maxf(1.0, float(subject.get("hp", 100.0))),
	}
	var enemies: Array[Dictionary] = []
	var enemies_by_id: Dictionary = {}
	for u in snapshot.get("units", []):
		if not u is Dictionary or float(u.get("hp", 0.0)) <= 0.0:
			continue
		if String(u.get("team", "")) == team:
			continue
		enemies.append(u)
		enemies_by_id[_unit_key(u)] = u
	if enemies.is_empty():
		return {"valid": false}

	# 1. 交战态优先沿用战斗内核当前已锁定的存活目标（与实际行军方向严格一致）
	if not is_deploying() and override_pos == null:
		var locked_id := String(subject.get("target_id", ""))
		if not locked_id.is_empty() and enemies_by_id.has(locked_id):
			var locked: Dictionary = enemies_by_id[locked_id]
			var locked_pos: Vector2 = locked.get("position", Vector2.ZERO)
			if HurtGeo.can_attack(query_unit, locked):
				var empty_wp: Array[Vector2] = []
				return {
					"valid": true,
					"unit_id": unit_id,
					"team": team,
					"start": start_pos,
					"waypoints": empty_wp,
					"stop_pos": start_pos,
					"target_id": locked_id,
					"target_pos": locked_pos,
					"in_range": true,
					"fixed": is_fixed,
					"reachable": true,
				}
			if not is_fixed:
				var locked_route: Dictionary = _nav_terrain.route_to_attack(query_unit, locked)
				if bool(locked_route.get("reachable", false)):
					var wps: Array[Vector2] = _build_polyline(start_pos, locked_route.get("path", []))
					var stop_pt: Vector2 = wps[wps.size() - 1] if not wps.is_empty() else start_pos
					return {
						"valid": true,
						"unit_id": unit_id,
						"team": team,
						"start": start_pos,
						"waypoints": wps,
						"stop_pos": stop_pt,
						"target_id": locked_id,
						"target_pos": locked_pos,
						"in_range": false,
						"fixed": false,
						"reachable": true,
					}

	# 2. 战前布阵 / 拖拽预览 / 无锁敌时：按战斗核心索敌 B（先射程内最近边缘，再最短真实可达路径）求解
	var best_in_range: Dictionary = {}
	var best_in_range_edge := INF
	for other: Dictionary in enemies:
		if HurtGeo.can_attack(query_unit, other):
			var edge := HurtGeo.edge_distance(start_pos, other)
			if edge < best_in_range_edge:
				best_in_range_edge = edge
				best_in_range = other
	if not best_in_range.is_empty():
		var empty_wp2: Array[Vector2] = []
		return {
			"valid": true,
			"unit_id": unit_id,
			"team": team,
			"start": start_pos,
			"waypoints": empty_wp2,
			"stop_pos": start_pos,
			"target_id": _unit_key(best_in_range),
			"target_pos": best_in_range.get("position", Vector2.ZERO) as Vector2,
			"in_range": true,
			"fixed": is_fixed,
			"reachable": true,
		}

	if is_fixed:
		var nearest_fixed: Dictionary = {}
		var nearest_edge := INF
		for other: Dictionary in enemies:
			var edge := HurtGeo.edge_distance(start_pos, other)
			if edge < nearest_edge:
				nearest_edge = edge
				nearest_fixed = other
		var empty_wp3: Array[Vector2] = []
		return {
			"valid": not nearest_fixed.is_empty(),
			"unit_id": unit_id,
			"team": team,
			"start": start_pos,
			"waypoints": empty_wp3,
			"stop_pos": start_pos,
			"target_id": _unit_key(nearest_fixed) if not nearest_fixed.is_empty() else "",
			"target_pos": (nearest_fixed.get("position", Vector2.ZERO) as Vector2) if not nearest_fixed.is_empty() else start_pos,
			"in_range": false,
			"fixed": true,
			"reachable": false,
		}

	var best_target: Dictionary = {}
	var best_route: Dictionary = {}
	var best_dist := INF
	var best_edge := INF
	for other: Dictionary in enemies:
		var route: Dictionary = _nav_terrain.route_to_attack(query_unit, other)
		if not bool(route.get("reachable", false)):
			continue
		var dist := float(route.get("distance", INF))
		var edge := HurtGeo.edge_distance(start_pos, other)
		if dist < best_dist - 1e-4 or (absf(dist - best_dist) <= 1e-4 and edge < best_edge):
			best_dist = dist
			best_edge = edge
			best_target = other
			best_route = route
	if best_target.is_empty():
		return {"valid": false}
	var waypoints: Array[Vector2] = _build_polyline(start_pos, best_route.get("path", []))
	var stop_pos: Vector2 = waypoints[waypoints.size() - 1] if not waypoints.is_empty() else start_pos
	return {
		"valid": true,
		"unit_id": unit_id,
		"team": team,
		"start": start_pos,
		"waypoints": waypoints,
		"stop_pos": stop_pos,
		"target_id": _unit_key(best_target),
		"target_pos": best_target.get("position", Vector2.ZERO) as Vector2,
		"in_range": false,
		"fixed": false,
		"reachable": true,
	}


func _build_polyline(start_pos: Vector2, raw_path: Array) -> Array[Vector2]:
	var pts: Array[Vector2] = [start_pos]
	for item in raw_path:
		if item is Vector2:
			var pt: Vector2 = item
			if pts[pts.size() - 1].distance_squared_to(pt) > 1e-4:
				pts.append(pt)
	return pts if pts.size() >= 2 else ([] as Array[Vector2])


## 返回当前悬停或拖拽中的角色移动路径预览（带缓存，避免同帧重复寻路）。
func hover_movement_preview() -> Dictionary:
	if snapshot.is_empty() or snapshot.get("finished", false) or _settlement_actors_hidden:
		return {"valid": false}
	var target_id := ""
	var override_pos: Variant = null
	var override_unit: Dictionary = {}
	if is_deploying() and not _bench_drag.is_empty():
		var bstate := _bench_hover_state(_drag_hover_cell, _bench_drag)
		if not bool(bstate.valid):
			return {"valid": false}
		target_id = "__bench_drag__"
		override_pos = Vector2(_drag_hover_cell) + Vector2(0.5, 0.5)
		override_unit = {
			"id": target_id,
			"team": "red",
			"range": float(_bench_drag.get("range", 1.2)),
			"hp": 100.0,
		}
	elif is_deploying() and not _dragging_unit_id.is_empty():
		var hstate := _deploy_hover_state(_drag_hover_cell)
		if bool(hstate.get("recall", false)):
			return {"valid": false}
		target_id = _dragging_unit_id
		if bool(hstate.valid):
			override_pos = Vector2(_drag_hover_cell) + Vector2(0.5, 0.5)
	elif not _hovered_unit_id.is_empty():
		target_id = _hovered_unit_id
	elif not _focused_unit_id.is_empty():
		target_id = _focused_unit_id
	elif not _pinned_unit_id.is_empty():
		target_id = _pinned_unit_id
	if target_id.is_empty():
		return {"valid": false}

	var sig_parts: PackedStringArray = PackedStringArray([
		target_id,
		"D" if is_deploying() else str(int(snapshot.get("tick", -1))),
		str(override_pos) if override_pos is Vector2 else "",
	])
	for u in snapshot.get("units", []):
		if u is Dictionary and float(u.get("hp", 0.0)) > 0.0:
			var up: Vector2 = u.get("position", Vector2.ZERO)
			sig_parts.append("%s:%.2f,%.2f:%s" % [_unit_key(u), up.x, up.y, String(u.get("target_id", ""))])
	var cache_key := "|".join(sig_parts)
	if cache_key == _path_cache_key and not _path_cache.is_empty():
		return _path_cache
	_path_cache_key = cache_key
	_path_cache = movement_preview_for(target_id, override_pos, override_unit)
	return _path_cache


## 日本和风合战绘卷行军路径：柔墨半透朱砂/靛青丝带 + 圆润过桥倒角 + 轻缓流动方向箭标 + 二重丸落足环。
func _draw_hover_movement_path(cell: Vector2) -> void:
	var preview := hover_movement_preview()
	if not bool(preview.get("valid", false)):
		return
	var origin := _board_rect().position
	var team := String(preview.get("team", "red"))
	var is_ally := team == "red"
	var wash_col := Color("b83c2a", 0.26) if is_ally else Color("346a90", 0.28)
	var core_col := Color("dc5a40", 0.86) if is_ally else Color("63a3cc", 0.88)
	var chevron_col := Color("fff5da", 0.96) if is_ally else Color("edf7fc", 0.96)
	var shadow_col := Color("1b120c", 0.34) if is_ally else Color("0f1820", 0.38)
	var sight_col := Color("f5da94", 0.78) if is_ally else Color("a8d8f0", 0.78)

	var unit_id := String(preview.get("unit_id", ""))
	var target_id := String(preview.get("target_id", ""))
	var waypoints: Array = preview.get("waypoints", [])
	var target_world: Vector2 = preview.get("target_pos", Vector2.ZERO)
	var in_range := bool(preview.get("in_range", false))
	var is_fixed := bool(preview.get("fixed", false))

	# 交战态下起点/目标视觉锚点贴合当前平滑插值脚底，零抖动滞后
	var start_px := origin + (preview.get("start", Vector2.ZERO) as Vector2) * cell
	if not is_deploying() and _sprites.has(unit_id):
		start_px = (_sprites[unit_id] as AnimatedSprite2D).position
	var target_px := origin + target_world * cell
	if not is_deploying() and _sprites.has(target_id):
		target_px = (_sprites[target_id] as AnimatedSprite2D).position

	# 1. 平滑圆角和风丝带路径（彻底告别斑马条红白硬虚线）
	if waypoints.size() >= 2:
		var raw_pts: Array[Vector2] = [start_px]
		for i in range(1, waypoints.size()):
			var wp: Vector2 = waypoints[i]
			raw_pts.append(origin + wp * cell)
		var smooth_pts := _smooth_path_points(raw_pts, clampf(cell.x * 0.28, 8.0, 16.0))
		if smooth_pts.size() >= 2:
			var poly := PackedVector2Array(smooth_pts)
			var sh_poly := PackedVector2Array()
			sh_poly.resize(smooth_pts.size())
			for i in smooth_pts.size():
				sh_poly[i] = smooth_pts[i] + Vector2(0.0, 1.5)
			# 层 1：柔墨落地影 + 半透宽色带（像绘卷上的一笔淡彩行军带）
			draw_polyline(sh_poly, shadow_col, 4.0, true)
			draw_polyline(poly, wash_col, 7.5, true)
			# 层 2：纯净单色朱砂/靛青细主轴线
			draw_polyline(poly, core_col, 2.2, true)
			# 层 3：沿平滑曲线轻缓滑行的素雅方向箭标（›）
			var total_len := 0.0
			var seg_lens: Array[float] = []
			for i in range(smooth_pts.size() - 1):
				var sl := smooth_pts[i].distance_to(smooth_pts[i + 1])
				seg_lens.append(sl)
				total_len += sl
			if total_len >= 24.0:
				var spacing := 48.0
				var drift := fmod(_art_clock * 34.0, spacing) if _motion_enabled else spacing * 0.5
				var cursor := drift
				if cursor < 16.0:
					cursor += spacing * 0.5
				while cursor < total_len - 14.0:
					var sample := _sample_polyline(smooth_pts, seg_lens, cursor)
					var s_pos: Vector2 = sample.pos
					var s_dir: Vector2 = sample.dir
					var edge_fade := smoothstep(10.0, 26.0, cursor) * smoothstep(total_len - 8.0, total_len - 24.0, cursor)
					_draw_path_chevron(s_pos, s_dir, Color(chevron_col.r, chevron_col.g, chevron_col.b, chevron_col.a * edge_fade), Color(shadow_col.r, shadow_col.g, shadow_col.b, 0.58 * edge_fade))
					cursor += spacing

		# 层 4：停步接敌落足环（简洁日本二重丸椭圆 + 中心菱点）
		var stop_px: Vector2 = raw_pts[raw_pts.size() - 1]
		var rx := clampf(cell.x * 0.24, 8.0, 15.0)
		var ry := rx * 0.46
		_draw_ground_ellipse(stop_px, rx, ry, Color(wash_col.r, wash_col.g, wash_col.b, 0.24), core_col, 1.6)
		var d_pts := PackedVector2Array([
			stop_px + Vector2(0.0, -2.5),
			stop_px + Vector2(3.5, 0.0),
			stop_px + Vector2(0.0, 2.5),
			stop_px + Vector2(-3.5, 0.0),
		])
		draw_colored_polygon(d_pts, chevron_col)

		# 2. 停步位 → 锁定目标的细珠瞄准线（清晰区分「移动段」与「射程接敌段」）
		if stop_px.distance_to(target_px) > 14.0:
			_draw_dotted_sightline(stop_px, target_px, sight_col, shadow_col)
	elif (in_range or is_fixed) and not target_id.is_empty():
		if start_px.distance_to(target_px) > 10.0:
			var line_c := sight_col if in_range else Color(core_col.r, core_col.g, core_col.b, 0.48)
			_draw_dotted_sightline(start_px, target_px, line_c, shadow_col)

	# 3. 锁定目标脚下清雅二重椭圆环与四角细标，一眼锁定交锋对象
	if not target_id.is_empty():
		_draw_target_reticle(target_px, cell, wash_col, core_col, chevron_col, shadow_col)


func _smooth_path_points(pts: Array[Vector2], corner_radius: float) -> Array[Vector2]:
	if pts.size() <= 2:
		return pts
	var out: Array[Vector2] = [pts[0]]
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var ab := a - b
		var cb := c - b
		var len_ab := ab.length()
		var len_cb := cb.length()
		if len_ab < 2.0 or len_cb < 2.0:
			out.append(b)
			continue
		var r := minf(corner_radius, minf(len_ab, len_cb) * 0.40)
		var p_in := b + (ab / len_ab) * r
		var p_out := b + (cb / len_cb) * r
		for k in range(0, 5):
			var t := float(k) * 0.25
			var inv := 1.0 - t
			var q := inv * inv * p_in + 2.0 * inv * t * b + t * t * p_out
			if out[out.size() - 1].distance_squared_to(q) > 0.5:
				out.append(q)
	if out[out.size() - 1].distance_squared_to(pts[pts.size() - 1]) > 0.5:
		out.append(pts[pts.size() - 1])
	return out


func _sample_polyline(pts: Array[Vector2], seg_lens: Array[float], dist: float) -> Dictionary:
	var acc := 0.0
	for i in seg_lens.size():
		var sl: float = seg_lens[i]
		if sl <= 0.001:
			continue
		if acc + sl >= dist or i == seg_lens.size() - 1:
			var t := clampf((dist - acc) / sl, 0.0, 1.0)
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			return {"pos": a.lerp(b, t), "dir": (b - a) / sl}
		acc += sl
	return {"pos": pts[0], "dir": Vector2.RIGHT}


func _draw_ground_ellipse(center: Vector2, rx: float, ry: float, fill_col: Color, stroke_col: Color, stroke_w: float) -> void:
	var segs := 24
	var poly := PackedVector2Array()
	poly.resize(segs + 1)
	for i in segs + 1:
		var ang := float(i) * (TAU / float(segs))
		poly[i] = center + Vector2(cos(ang) * rx, sin(ang) * ry)
	if fill_col.a > 0.01:
		draw_colored_polygon(poly.slice(0, segs), fill_col)
	draw_polyline(poly, stroke_col, stroke_w, true)


func _draw_path_chevron(pos: Vector2, dir: Vector2, col: Color, shadow_col: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var tip := pos + dir * 4.5
	var left_pt := pos - dir * 2.5 + perp * 4.0
	var right_pt := pos - dir * 2.5 - perp * 4.0
	var sh_pts := PackedVector2Array([left_pt + Vector2(0.0, 1.0), tip + Vector2(0.0, 1.0), right_pt + Vector2(0.0, 1.0)])
	var fg_pts := PackedVector2Array([left_pt, tip, right_pt])
	draw_polyline(sh_pts, shadow_col, 2.8, true)
	draw_polyline(fg_pts, col, 1.8, true)


func _draw_dotted_sightline(from_px: Vector2, to_px: Vector2, col: Color, shadow_col: Color) -> void:
	var delta := to_px - from_px
	var dist := delta.length()
	if dist < 12.0:
		return
	var dir := delta / dist
	var step := 7.5
	var count := int(dist / step)
	for i in range(1, count):
		var pt := from_px + dir * (float(i) * step)
		draw_circle(pt + Vector2(0.0, 1.0), 1.7, shadow_col)
		draw_circle(pt, 1.4, col)


func _draw_target_reticle(foot: Vector2, cell: Vector2, wash_col: Color, core_col: Color, hi_col: Color, shadow_col: Color) -> void:
	var rx := clampf(cell.x * 0.30, 10.0, 19.0)
	var ry := rx * 0.46
	_draw_ground_ellipse(foot, rx, ry, Color(wash_col.r, wash_col.g, wash_col.b, 0.16), Color(core_col.r, core_col.g, core_col.b, 0.72), 1.4)
	var arm := clampf(cell.x * 0.08, 3.5, 5.5)
	for sx: float in [-1.0, 1.0]:
		var side_pt := foot + Vector2(sx * (rx + 2.5), 0.0)
		var inward := side_pt - Vector2(sx * arm, 0.0)
		draw_line(side_pt + Vector2(0.0, 1.0), inward + Vector2(0.0, 1.0), shadow_col, 2.4, true)
		draw_line(side_pt, inward, hi_col, 1.5, true)


func _draw_step_dust(cell: Vector2) -> void:
	if not _motion_enabled or _step_dust.is_empty():
		return
	var origin := _board_rect().position
	for puff in _step_dust:
		var t := clampf(float(puff.get("age", 0.0)) / maxf(0.01, float(puff.get("duration", 0.30))), 0.0, 1.0)
		var fade := (1.0 - t) * 0.58
		if fade <= 0.02:
			continue
		var foot: Vector2 = origin + (puff.get("world", Vector2.ZERO) as Vector2) * cell
		var back := -float(puff.get("facing", 1.0))
		var p1 := (foot + Vector2(back * (4.0 + t * 8.0), -2.0 - t * 5.0)).round()
		var p2 := (foot + Vector2(back * (7.0 + t * 11.0), -1.0 - t * 3.0)).round()
		draw_rect(Rect2(p1, Vector2(3, 2)), Color("c5b79c", fade))
		draw_rect(Rect2(p2, Vector2(2, 2)), Color("9c8f78", fade * 0.85))


func _draw_slash_arcs(canvas: CanvasItem, cell: Vector2) -> void:
	if not _motion_enabled or _slash_arcs.is_empty():
		return
	var board_origin := _board_rect().position
	var px := maxf(2.0, roundf(cell.x / 26.0))
	for arc in _slash_arcs:
		var t := clampf(float(arc.get("age", 0.0)) / maxf(0.01, float(arc.get("duration", 0.22))), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.28, 1.0, t)
		if fade <= 0.02:
			continue
		var target_id := String(arc.get("target_id", ""))
		var center: Vector2
		if _sprites.has(target_id):
			center = (_sprites[target_id] as AnimatedSprite2D).position - board_origin - Vector2(0.0, unit_height(target_id) * 0.48)
		else:
			center = (arc.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.42)
		var incoming: Vector2 = arc.get("incoming", Vector2.RIGHT)
		var cool := bool(arc.get("cool", false))
		var radius := clampf(cell.x * (0.34 + 0.14 * t), 14.0, 36.0)
		var base_angle := incoming.angle()
		var sweep := lerpf(-1.05, 1.05, minf(1.0, t * 1.45))
		var start_a := base_angle - 1.05
		var end_a := base_angle + sweep
		var rim_col := Color("dcf0f5", fade * 0.96) if cool else Color("fff5d1", fade * 0.98)
		var core_col := Color("6fa4b8", fade * 0.88) if cool else Color("efa94f", fade * 0.92)
		var shadow_col := Color("241a13", fade * 0.70)
		# Crisp integer-pixel stepped blade arc (100% harmonious with pixel sprites and masonry!).
		var steps := 10
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var a := lerpf(start_a, end_a, u)
			var pt := (center + Vector2.from_angle(a) * radius).round()
			var thick := px * (1.45 if u > 0.45 else 0.95)
			canvas.draw_rect(Rect2(pt + Vector2(0, 1), Vector2(thick + 1.0, thick + 1.0)), shadow_col)
			canvas.draw_rect(Rect2(pt, Vector2(thick, thick)), core_col)
			if u > 0.38:
				var tip_pt := (center + Vector2.from_angle(a) * (radius + px * 0.55)).round()
				canvas.draw_rect(Rect2(tip_pt, Vector2(px, px)), rim_col)
		# 4 kinetic 2x2 steel sparks flying off the blade contact
		for k in 4:
			var sa := base_angle + (float(k) - 1.5) * 0.52
			var sp := (center + Vector2.from_angle(sa) * (radius * 0.45 + t * 24.0)).round()
			canvas.draw_rect(Rect2(sp, Vector2(2, 2)), rim_col)


func _draw_death_bursts(canvas: CanvasItem, cell: Vector2) -> void:
	if not _motion_enabled or _death_bursts.is_empty():
		return
	var pixel := maxf(2.0, roundf(cell.x / 24.0))
	for burst in _death_bursts:
		var age := float(burst.get("age", 0.0))
		var dur := maxf(0.01, float(burst.get("duration", 0.36)))
		var t := clampf(age / dur, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.35, 1.0, t)
		if fade <= 0.01:
			continue
		var origin: Vector2 = (burst.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.28)
		var is_boss := bool(burst.get("boss", false))
		var count := 12 if is_boss else 7
		var seed_val := int(burst.get("seed", 13))
		var ember := Color("f5cc74", fade) if is_boss else (Color("c85c44", fade) if String(burst.get("team", "blue")) == "red" else Color("85a9bd", fade))
		for i in count:
			var angle := (float(i) / float(count)) * TAU + float((seed_val + i * 31) % 19) * 0.06
			var speed := (24.0 + float((seed_val + i * 17) % 14)) * (1.45 if is_boss else 0.95)
			var vx := cos(angle) * speed
			var vy := sin(angle) * speed * 0.72 - 18.0
			var p := origin + Vector2(vx * t, vy * t + 36.0 * t * t)
			var col := ember if i % 3 == 0 else (Color("2c221b", fade * 0.92) if i % 2 == 0 else Color("8b7964", fade * 0.85))
			var sz := pixel * (1.3 if is_boss and i % 3 == 0 else 1.0)
			canvas.draw_rect(Rect2(p.round(), Vector2(sz, sz)), col)


func _draw_finisher_rings(canvas: CanvasItem, cell: Vector2) -> void:
	if not _motion_enabled or _finisher_rings.is_empty():
		return
	var px := maxf(2.0, roundf(cell.x / 24.0))
	for ring in _finisher_rings:
		var t := clampf(float(ring.get("age", 0.0)) / maxf(0.01, float(ring.get("duration", 0.45))), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, t)
		if fade <= 0.02:
			continue
		var is_boss := bool(ring.get("boss", false))
		var center: Vector2 = ((ring.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.36)).round()
		var max_r := cell.x * (1.75 if is_boss else 1.15)
		var r := lerpf(6.0, max_r, 1.0 - pow(1.0 - t, 3.0))
		# Stepped pixel shockwave ring + 8 crisp pixel impact darts
		var count := 20 if is_boss else 14
		for k in count:
			var a := float(k) * (TAU / float(count))
			var pt := (center + Vector2.from_angle(a) * r).round()
			var inner := (center + Vector2.from_angle(a) * (r * 0.86)).round()
			canvas.draw_rect(Rect2(pt, Vector2(px + 1.0, px + 1.0)), Color("c84a34", fade * 0.82))
			canvas.draw_rect(Rect2(inner, Vector2(px, px)), Color("ffe8a6", fade * 0.94))
		if t < 0.48:
			var ray_fade := (1.0 - t / 0.48) * 0.88
			for k in 8:
				var a := float(k) * (TAU / 8.0) + 0.25
				var dir := Vector2.from_angle(a)
				var p0 := (center + dir * (r * 0.34)).round()
				var p1 := (center + dir * (r * 1.16)).round()
				_impact_stroke(canvas, p0, p1, px * 0.65, Color("fff3cc", ray_fade))


func _draw_damage_popups(canvas: CanvasItem, cell: Vector2) -> void:
	if not _motion_enabled or _popups.is_empty():
		return
	var board_origin := _board_rect().position
	var font := UI.Typography.ACTION
	var bold_font := UI.Typography.HEADING
	var items: Array[Dictionary] = []
	for p in _popups:
		var age := float(p.get("age", 0.0))
		var dur := maxf(0.01, float(p.get("duration", 0.56)))
		var t := clampf(age / dur, 0.0, 1.0)
		var alpha := 1.0 - smoothstep(0.58, 1.0, t)
		if alpha <= 0.02:
			continue
		var target_id := String(p.get("target_id", ""))
		var base_pos: Vector2
		if _sprites.has(target_id):
			base_pos = (_sprites[target_id] as AnimatedSprite2D).position - board_origin - Vector2(0.0, maxf(20.0, _head_height(target_id) + 8.0))
		else:
			base_pos = (p.get("world", Vector2.ZERO) as Vector2) * cell - Vector2(0.0, cell.y * 0.72)
		var lethal := bool(p.get("lethal", false))
		var heavy := bool(p.get("heavy", false)) or lethal
		var ally_hit := bool(p.get("ally_hit", false))
		var rise := (1.0 - pow(1.0 - t, 3.0)) * (36.0 if lethal else (30.0 if heavy else 22.0))
		var drift_x := float(p.get("drift_x", 0.0)) * (0.55 + 0.45 * t)
		var drift_y := float(p.get("drift_y", 0.0))
		var amt := int(p.get("amount", 1))
		var text := ("-%d" % amt) if ally_hit else str(amt)
		var punch := roundi((4.5 if lethal else 3.5) * maxf(0.0, 1.0 - t / 0.16)) if heavy else 0
		var fsize := (16 + punch) if lethal else ((14 + punch) if heavy else 11)
		var used_font := bold_font if (heavy or lethal) else font
		var tw := used_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var badge_w := 16.0 if (lethal and not ally_hit) else 0.0
		var box_w := tw + badge_w + 4.0
		var box_h := float(fsize) + 4.0
		var at := (base_pos + Vector2(drift_x - (tw + badge_w) * 0.5, -rise + drift_y)).round()
		var priority := (300 if lethal else (200 if heavy else 100)) + roundi((1.0 - t) * 50.0)
		items.append({
			"at": at,
			"tw": tw,
			"box_w": box_w,
			"box_h": box_h,
			"text": text,
			"fsize": fsize,
			"font": used_font,
			"heavy": heavy,
			"lethal": lethal,
			"ally_hit": ally_hit,
			"t": t,
			"alpha": alpha,
			"priority": priority,
		})
	# 全局屏幕空间防重叠排布：按优先级（终结击杀 > 重击 > 普通）依次定锚，碰撞者向斜上方让位，彻底消除重叠堆字
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.priority) > int(b.priority))
	var placed: Array[Rect2] = []
	for item in items:
		var at: Vector2 = item.at
		var bw: float = item.box_w
		var bh: float = item.box_h
		var rect := Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
		for _step in 6:
			var hit_other := false
			for other in placed:
				if rect.intersects(other):
					hit_other = true
					# 优先向上方让出整行高度；若横向贴近中心则轻推半格错峰
					var nudge_x := 0.0
					if absf(rect.get_center().x - other.get_center().x) < bw * 0.45:
						nudge_x = 12.0 if (rect.get_center().x >= other.get_center().x) else -12.0
					at = Vector2(at.x + nudge_x, minf(at.y, other.position.y - 3.0)).round()
					rect = Rect2(at.x - 2.0, at.y - bh + 2.0, bw + 4.0, bh + 2.0)
					break
			if not hit_other:
				break
		placed.append(rect)
		item["at"] = at

	# 低优先级先画、终结击杀与重击最后浮于最上层
	for i in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[i]
		var at: Vector2 = item.at
		var tw: float = item.tw
		var text: String = item.text
		var fsize: int = item.fsize
		var used_font: Font = item.font
		var heavy: bool = item.heavy
		var lethal: bool = item.lethal
		var ally_hit: bool = item.ally_hit
		var t: float = item.t
		var alpha: float = item.alpha
		var vis_a := alpha if (heavy or lethal) else alpha * 0.88
		var fill: Color
		if ally_hit:
			fill = Color("ff9d82", vis_a) if heavy else Color("f3947a", vis_a)
		elif lethal:
			fill = Color("fff0a8", vis_a)
		elif heavy:
			fill = Color("ffe484", vis_a)
		else:
			fill = Color("fff7e3", vis_a)
		var shadow := Color("201610", vis_a * 0.94)
		# 重击/击杀瞬时两侧 2x2 像素星芒
		if heavy and t < 0.26:
			var spark_a := (1.0 - t / 0.26) * alpha
			var spread := roundf(4.0 + t * 24.0)
			var spark_col := Color("ffcb78", spark_a) if lethal else Color("fff2bd", spark_a)
			canvas.draw_rect(Rect2(at + Vector2(-spread, -float(fsize) * 0.62), Vector2(2, 2)), spark_col)
			canvas.draw_rect(Rect2(at + Vector2(tw + spread - 2.0, -float(fsize) * 0.36), Vector2(2, 2)), Color("f2a858", spark_a))
		canvas.draw_string(used_font, at + Vector2(1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(-1, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(0, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at + Vector2(0, -1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, shadow)
		canvas.draw_string(used_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fill)
		# 对敌终结击杀：数字右侧落一枚克制朱砂像素小印「破」
		if lethal and not ally_hit:
			var bx := roundf(at.x + tw + 3.0)
			var by := roundf(at.y - 12.0)
			canvas.draw_rect(Rect2(bx, by + 1.0, 13.0, 13.0), Color("1f140d", vis_a * 0.45))
			canvas.draw_rect(Rect2(bx, by, 13.0, 13.0), Color("b83c2b", vis_a * 0.94))
			canvas.draw_rect(Rect2(bx + 1.0, by + 1.0, 11.0, 1.0), Color("f4d79e", vis_a * 0.45))
			canvas.draw_string(bold_font, Vector2(bx + 2.0, by + 10.5), "破", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("fff5dc", vis_a))


func _draw_vignette(canvas: CanvasItem) -> void:
	var w := size.x
	var h := size.y
	if w < 100.0 or h < 100.0:
		return
	# 移除四周生硬黑框暗角，保持浮世绘战场边缘通透；仅保留首领/终结击破瞬时的柔金脉冲。
	if _motion_enabled and _finisher_flash > 0.0:
		var fa := clampf(_finisher_flash / 0.12, 0.0, 1.0) * 0.18
		canvas.draw_rect(Rect2(0.0, 0.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, h - 14.0, w, 14.0), Color("ffe69a", fa))
		canvas.draw_rect(Rect2(0.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))
		canvas.draw_rect(Rect2(w - 14.0, 14.0, 14.0, h - 28.0), Color("ffe69a", fa * 0.8))

# Reserve the same lane throughout a hit. Only the ink inside it changes height,
# so a neighbour's label does not jump when a quiet wound becomes active again.
func _draw_health_bar(canvas: CanvasItem, unit: Dictionary, bar: Rect2) -> void:
	var trail: Dictionary = _health_trails[_unit_key(unit)]
	var ratio: float = trail.current
	var boss := bool(unit.get("boss",false))
	var stressed := boss or ratio<=.25 or float(trail.hit_time)>0.0
	var height := bar.size.y if stressed else 1.0
	var ink := Rect2(bar.position+Vector2(0,bar.size.y-height),Vector2(bar.size.x,height))
	var team := str(unit.get("team","red"))
	var color := bar_fill(team,ratio)
	var filled := clampi(roundi(ink.size.x*ratio),1,int(ink.size.x))
	var echo := clampi(roundi(ink.size.x*float(trail.echo)),filled,int(ink.size.x))

	canvas.draw_rect(Rect2(ink.position+Vector2.DOWN,ink.size),Color(BAR_BACK,.69))
	canvas.draw_rect(ink,Color(BAR_BACK,.83 if stressed else .58))
	if echo>filled:
		canvas.draw_rect(Rect2(ink.position+Vector2(filled,0),Vector2(echo-filled,height)),Color("c9b791"))
	canvas.draw_rect(Rect2(ink.position,Vector2(filled,height)),Color(color,1.0 if stressed else .88))
	if ratio<=.25:
		# A warm leading pixel keeps even the last sliver legible on dark ground.
		canvas.draw_rect(Rect2(ink.position+Vector2(filled-1,0),Vector2.ONE),Color("e19a7e"))
	if boss:
		# Gilt terminals remain legible even when only a sliver of HP survives.
		for x: float in [ink.position.x-2.0,ink.end.x+1.0]:
			canvas.draw_rect(Rect2(Vector2(x,ink.position.y-1),Vector2(1,height+2)),BOSS_FRAME)
		var cx := roundf(ink.get_center().x)
		var cy := ink.position.y - 4.0
		canvas.draw_rect(Rect2(Vector2(cx - 3.0, cy), Vector2(7, 3)), Color("2e231b", 0.78))
		canvas.draw_rect(Rect2(Vector2(cx - 2.0, cy + 1.0), Vector2(5, 1)), Color("f2cb72"))
		for dx in [-2.0, 0.0, 2.0]:
			canvas.draw_rect(Rect2(Vector2(cx + dx, cy), Vector2(1, 1)), Color("fff1c6"))
	if stressed or ratio<=.5:
		# The faction notch belongs to the stroke, leaving the foot silhouette clear.
		var seal:=BAR_ALLY if team=="red" else BAR_ENEMY
		var tip:=ink.position+Vector2(-2,height-1)
		canvas.draw_rect(Rect2(tip,Vector2(2,1)),seal)
		if team!="red":canvas.draw_rect(Rect2(tip+Vector2(1,-1),Vector2.ONE),seal)

func _show_health_bar(unit: Dictionary) -> bool:
	return (bool(unit.get("boss",false))
		or float(unit.get("hp",0.0)) < float(unit.get("max_hp",1.0))
		or float(_health_trails.get(_unit_key(unit),{}).get("hit_time",0.0)) > 0.0)

func _draw_faction_seal(canvas: CanvasItem, at: Vector2, team: String) -> void:
	var tint:=Color(BAR_ALLY if team=="red" else BAR_ENEMY,.78)
	var ink:=Color(BAR_BACK,.44)
	if team=="red":
		canvas.draw_rect(Rect2(at,Vector2(4,4)),ink)
		canvas.draw_rect(Rect2(at+Vector2.ONE,Vector2(2,2)),tint)
	else:
		canvas.draw_colored_polygon(PackedVector2Array([at,at+Vector2(5,2),at+Vector2(0,5)]),ink)
		canvas.draw_line(at+Vector2(1,2),at+Vector2(3,2),tint,2)

func _draw_arrivals(cell: Vector2) -> void:
	if _arrival_remaining <= 0.0:return
	var fade := _arrival_remaining / ARRIVAL_LIFE
	var age := 1.0 - fade
	var board := _board_rect()
	for mark in _arrival_marks:
		var foot := board.position + mark * cell
		var scale := cell.x / 48.0
		if _arrival_surface == "wet":
			draw_set_transform(foot, 0, Vector2(1, .38) * scale)
			draw_arc(Vector2.ZERO, 4 + age * 12, .15, PI * .92, 8, Color("acbcb0", fade * .75), 1.8)
			draw_arc(Vector2.ZERO, 3 + age * 9, PI * 1.14, PI * 1.85, 7, Color("475d59", fade * .85), 1.6)
		else:
			draw_set_transform(foot, 0, Vector2.ONE * scale)
			var color := Color("d9e2df") if _arrival_surface == "snow" else Color("988772")
			for i in 4:
				var drift := Vector2((i - 1.5) * (3.0 + 4.0 * age), -sin(age * PI) * (i % 2 + 1) * 2)
				draw_rect(Rect2(drift.round(), Vector2(3,2)), Color(color, fade * .82))
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_wave_pause(cell: Vector2) -> void:
	if not bool(snapshot.get("wave_pause", false)):
		return
	var board := _board_rect()
	var pulse := (0.5 + 0.5 * sin(_art_clock * 5.0)) if _motion_enabled else 0.5
	var rim_w := clampf(roundf(cell.x * 0.56), 14.0, 34.0)
	var rim_h := clampf(roundf(cell.y * 0.16), 4.0, 9.0)
	var rise := roundf(pulse * 4.0)
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		if String(unit.get("team", "")) != "red":
			continue
		var foot := (board.position + _unit_center(unit, cell)).round()
		draw_rect(Rect2(foot - Vector2(rim_w * 0.5, rim_h * 0.5), Vector2(rim_w, rim_h)), Color(0.45, 0.76, 0.54, 0.24 + 0.14 * pulse))
		var cross_at := foot - Vector2(0.0, roundf(cell.y * 0.45) + rise)
		draw_rect(Rect2(cross_at + Vector2(-2, -1), Vector2(5, 2)), Color("9ee2aa", 0.85))
		draw_rect(Rect2(cross_at + Vector2(-1, -2), Vector2(2, 5)), Color("9ee2aa", 0.85))

func _draw() -> void:
	if snapshot.is_empty():
		if is_instance_valid(_effects):_effects.visible=false
		return
	var use_effects: bool=is_instance_valid(_effects) and _effects.sync(snapshot.get("map",{}),_board_rect(),"art")
	if not use_effects:
		draw_rect(Rect2(Vector2.ZERO,size),Color("E8DFC8"))
		_art.draw(self,snapshot.get("map",{}),_board_rect(),false,"art",_effects.clock if is_instance_valid(_effects) else _art_clock)
	var cell:=_cell_size()
	if is_deploying():
		var occupied := {}
		for unit in snapshot.get("units", []):
			if unit is Dictionary and String(unit.get("team", "")) == "red":
				var upos: Vector2 = unit.get("position", Vector2.ZERO)
				occupied[Vector2i(floori(upos.x), floori(upos.y))] = true
		var any_drag := not _dragging_unit_id.is_empty() or not _bench_drag.is_empty()
		var drag_fixed := bool(_bench_drag.get("can_fixed", false)) if not _bench_drag.is_empty() else _dragging_can_fixed
		var hstate: Dictionary = {"valid": false, "swap": false}
		if not _bench_drag.is_empty():
			hstate = _bench_hover_state(_drag_hover_cell, _bench_drag)
		elif not _dragging_unit_id.is_empty():
			hstate = _deploy_hover_state(_drag_hover_cell)
		ArtRenderer.draw_deployment_zone(self, snapshot.get("map", {}), _board_rect(), _art_clock if _motion_enabled else 0.0, any_drag, drag_fixed, _drag_hover_cell, bool(hstate.valid), bool(hstate.swap), occupied)
	if not _settlement_actors_hidden:
		_draw_arrivals(cell)
		_draw_scorch_marks(cell)
		_draw_step_dust(cell)
		_draw_unit_shadows(cell)
		_draw_unit_rings(cell)
		_draw_hover_movement_path(cell)
		_draw_wave_pause(cell)
		_draw_spell_ground(cell)
		_draw_final_falls(cell)
		for unit in snapshot.get("units",[]):
			if not unit is Dictionary or _sprites.has(_unit_key(unit)) or float(unit.get("hp",0.0))<=0.0:continue
			var at:=_board_rect().position+_unit_center(unit,cell)
			draw_circle(at-Vector2(0,cell.y*.22),cell.y*.18,FALLBACK_RED if String(unit.get("team","red"))=="red" else FALLBACK_BLUE)
	if is_instance_valid(_overlay):_overlay.queue_redraw()

func _unit_key(unit: Dictionary) -> String:
	return String(unit.get("id",""))

func _head_anchor(unit: Dictionary,cell: Vector2) -> Vector2:
	var figure:=_head_height(_unit_key(unit))
	if figure<=0.0:figure=cell.y*FIGURE_CELLS*visual_cells(str(unit.get("visual","")))
	return _unit_center(unit,cell)-Vector2(0,figure+clampf(cell.y*.075,5.0,7.0))

## Compact bars track visible heads, including small animals; reserve their thin faction seal.
func _place_bar(unit: Dictionary,cell: Vector2,placed: Array) -> Rect2:
	var visual:=String(unit.get("visual",""))
	var small:=visual_cells(visual)<.6
	var boss:=bool(unit.get("boss",false))
	var width:=clampf(cell.x*(.72 if boss else (.28 if small else .47)),24.0 if boss else (11.0 if small else 16.0),50.0 if boss else 35.0)
	var height:=3.0 if boss else 2.0
	var head:=_head_anchor(unit,cell)-Vector2(width*.5,height)
	var result:=Rect2(head.round(),Vector2(width,height).round())
	for level in range(placed.size()+1):
		var next_bottom:=result.end.y
		for other: Rect2 in placed:
			# Include the faction notch, boss terminals and one pixel of clear space.
			if other.grow_individual(5,3,5,3).intersects(result):
				next_bottom=minf(next_bottom,other.position.y-3)
		if next_bottom==result.end.y:break
		result.position.y=next_bottom-result.size.y
	placed.append(result)
	return result
