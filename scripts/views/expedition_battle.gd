extends Control
## 远征战斗的小战场：把 point_circle 战斗内核的 snapshot 画成地图 + 单位贴图 + 血条。
##
## 只读快照，不参与任何规则判定——谁打谁、伤害多少全在战斗核心里。
## 单位用美术目录里的 SpriteFrames（和居所、图鉴同一套资源），
## 按 snapshot 里的 phase 切 idle / run / attack1 / death。

const Library = preload("res://scripts/views/character_library.gd")
const ArtRenderer = preload("res://scripts/battle_art/board_art_renderer.gd")
const ArtLayout = preload("res://scripts/battle_art/board_art_layout.gd")
const ArtConfig = preload("res://scripts/battle_art/board_art_config.gd")
const Effects = preload("res://scripts/battle_art/board_art_effects.gd")
var _art = ArtRenderer.new()
var _art_clock := 0.0
var _effects: Node2D
var _motion_enabled:=true
signal wave_arrived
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
const MIN_ZOOM := 0.65
const MAX_ZOOM := 3.0
const HOME_ZOOM := 2.25
var view_zoom := HOME_ZOOM
var view_pan := Vector2.ZERO
var camera_enabled := true
var _panning := false
var _camera_map_key := ""
var _last_view_size := Vector2.ZERO
var _home_center := Vector2.ZERO
var _camera_touched := false

func _ready() -> void:
	clip_contents=true
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false
	focus_mode=Control.FOCUS_CLICK
	get_window().focus_exited.connect(_cancel_pan)
	_effects=Effects.new();add_child(_effects);_effects.setup(self,_art)
	_effects.motion_override=_motion_enabled
	_effects.actor_light_changed.connect(_set_actor_light)
	_actors=Node2D.new();_actors.name="Actors";_actors.y_sort_enabled=true
	add_child(_actors)
	var overlay:=CombatOverlay.new();overlay.view=self;overlay.name="CombatOverlay"
	add_child(overlay);_overlay=overlay

func set_motion_enabled(value: bool) -> void:
	_motion_enabled=value
	if not value:_arrival_remaining = 0.0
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

func reset_camera() -> void:
	_camera_touched=false
	_frame_combat()
	_cancel_pan();_refresh_camera()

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
	else:_home_center=bounds.get_center()-Vector2(0,.35)
	var base:=_base_board_rect();var cell:=base.size.x/maxi(1,_cols)
	if not first:
		var area:=bounds.size+Vector2(3.2,3.8)
		view_zoom=clampf(minf(HOME_ZOOM,minf(size.x/(area.x*cell),size.y/(area.y*cell))),MIN_ZOOM,MAX_ZOOM)
	view_pan=size*.5-(base.position+_home_center*cell-(base.get_center()))*view_zoom-base.get_center()
	if not first:
		# Spend spare vertical room on the northern architecture while retaining fighter scale.
		var board:=_board_rect();var scaled_cell:=board.size.x/maxi(1,_cols)
		var dressing := str(ArtConfig.settings(snapshot.get("map", {})).dressing)
		var top: float = {"zen": -3.2, "woodland": -2.65, "fortress": -2.7, "minimal": -2.2}.get(dressing, -4.6)
		var desired:=maxf(0.0,16.0-(board.position.y+top*scaled_cell))
		var spare:=maxf(0.0,size.y-24.0-(board.position.y+bounds.end.y*scaled_cell))
		view_pan.y+=minf(desired,spare)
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
	mouse_default_cursor_shape=Control.CURSOR_ARROW

func _get_tooltip(at: Vector2) -> String:
	if snapshot.is_empty():return tooltip_text
	var cell:=ArtLayout.cell_at(_board_rect(),Vector2i(_cols,_rows),at)
	var hint:=ArtConfig.station_hint(snapshot.map,cell)
	return tooltip_text if hint.is_empty() else hint

func _gui_input(event: InputEvent) -> void:
	if not camera_enabled or snapshot.is_empty():return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_MIDDLE:
			_panning=event.pressed
			mouse_default_cursor_shape=Control.CURSOR_DRAG if _panning else Control.CURSOR_ARROW
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction:=1.0 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.0
			var amount:=absf(event.factor) if not is_zero_approx(event.factor) else 1.0
			zoom_at(pow(1.12,direction*minf(amount,4.0)),event.position)
			accept_event()

func _input(event: InputEvent) -> void:
	if not _panning:return
	if not is_visible_in_tree() or not camera_enabled:_cancel_pan();return
	if event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			pan_by(event.relative);get_viewport().set_input_as_handled()
		else:_cancel_pan()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_MIDDLE and not event.pressed:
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
const BAR_BACK := Color("252c2b")
const BAR_FRAME := Color("605446")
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
var _hit_lives: Dictionary = {}
var _snapshot_age := 0.0
var _health_trails: Dictionary = {}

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
## 体型属于造型，和阵营/首领身份无关；宽度上限防止扁长动物被放大。
const FIGURE_CELLS := 1.07
## A 50px authored body occupies the standard combat cell; padding and weapons do not set its scale.
const AUTHORED_BODY_RULER := 50.0
const VISUAL_CELLS := {
	"Monsters/Swamp/Infiltrator": 0.26,
	"Monsters/Undead/Scout": 0.40,
	"Monsters/Void/Colossus": 1.15,
	"Monsters/Swamp/FungalGiant": 1.25,
	"Monsters/Swamp/Basilisk": 1.25,
	"Monsters/Void/RiftColossus": 1.25,
}
const VISUAL_WIDTHS := {
	"Monsters/Swamp/Infiltrator": 0.55,
	"Monsters/Undead/Scout": 0.65,
}
const VISUAL_CELLS_DEFAULT := 1.0
const BOSS_FRAME := Color("b7995c")
## 攻击动作至少占住这么久。纯 1 帧的动作（或帧率标得很高）不会一闪就没。
const ATTACK_MIN_HOLD := 0.30


func set_snapshot(value: Dictionary) -> void:
	snapshot = value
	_snapshot_age = 0.0
	var map_data: Dictionary = snapshot.get("map", {})
	_cols = int(map_data.get("width", _cols))
	_rows = int(map_data.get("height", _rows))
	var map_key:=str(map_data.get("id",""))+":"+str(_cols)+":"+str(_rows)
	var wave_key := map_key + ":" + str(value.get("stage_id", ""))
	var wave := int(value.get("wave", 0))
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
	if map_key!=_camera_map_key:
		_camera_map_key=map_key;view_zoom=HOME_ZOOM;view_pan=Vector2.ZERO
		_camera_touched=false;_frame_combat()
		_cancel_pan();camera_changed.emit(view_zoom)
	_swings = snapshot.get("swings", {})
	_sync_sprites()
	# 同一命中在多个快照里保留余晖，只在首次出现或寿命回升时触发闪光。
	var observed: Dictionary = {}
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary:continue
		var target:=String(hit.get("target_id", ""))
		var key:=String(hit.get("source_id", ""))+":"+target+":"+str(hit.get("position",Vector2.ZERO))
		var life:=float(hit.get("life",0.0))
		if not target.is_empty() and _sprites.has(target) and life>0.0:
			if not _hit_lives.has(key) or life > float(_hit_lives[key]) + .0001:
				_flash[target] = FLASH_LIFE
				_sprites[target].set_meta("impact_direction", _hit_direction(hit))
			observed[key]=life
	_hit_lives=observed
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary:continue
		var id:=_unit_key(unit)
		var ratio:=clampf(float(unit.get("hp",0.0))/maxf(1.0,float(unit.get("max_hp",1.0))),0.0,1.0)
		var trail: Dictionary=_health_trails.get(id,{"current":ratio,"echo":ratio,"hold":0.0})
		if ratio<float(trail.current):trail.hold=.20
		elif ratio>float(trail.current):trail.echo=ratio;trail.hold=0.0
		trail.current=ratio;_health_trails[id]=trail
	_apply_tint()
	queue_redraw()
	if is_instance_valid(_overlay):_overlay.queue_redraw()


func _process(delta: float) -> void:
	_snapshot_age += delta
	_arrival_remaining = maxf(0.0, _arrival_remaining - delta)
	if _motion_enabled:_art_clock += delta
	if snapshot.is_empty():return
	# Smooth snapshot cadence in the view only. Large teleports and resize snap in _place.
	for id in _sprite_targets:
		if not _sprites.has(id):continue
		var sprite: AnimatedSprite2D=_sprites[id]
		sprite.position=sprite.position.lerp(_sprite_targets[id],1.0-exp(-delta*24.0))
	for trail in _health_trails.values():
		trail.hold=maxf(0.0,float(trail.hold)-delta)
		if float(trail.hold)<=0.0:trail.echo=move_toward(float(trail.echo),float(trail.current),delta*.8)
	for id in _flash.keys():
		_flash[id]=float(_flash[id])-delta
		if float(_flash[id])<=0.0:_flash.erase(id)
	for id in _fade.keys():_fade[id]=maxf(0.0,float(_fade[id])-delta*1.8)
	for id in _attack_hold.keys():
		_attack_hold[id]=float(_attack_hold[id])-delta
		if float(_attack_hold[id])<=0.0:_attack_hold.erase(id)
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
		sprite.modulate=tint
		if sprite.material is ShaderMaterial:
			var flash := clampf(float(_flash.get(id, 0.0)) / FLASH_LIFE, 0.0, 1.0)
			sprite.material.set_shader_parameter("hit_flash", flash if _motion_enabled else flash * .35)
			var direction: Vector2 = sprite.get_meta("impact_direction", Vector2.ZERO)
			# Rotate about the planted foot, leaving pathfinding and camera coordinates intact.
			sprite.rotation = direction.x * sin((1.0 - flash) * PI * 1.6) * flash * .24 if _motion_enabled else 0.0


func clear() -> void:
	snapshot = {}
	_wave_key = ""
	_last_wave = -1
	_arrival_remaining = 0.0
	_arrival_marks.clear()
	view_zoom=HOME_ZOOM;view_pan=Vector2.ZERO;_camera_map_key="";_cancel_pan()
	_camera_touched=false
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
	_attack_hold.clear()
	_figures.clear();_sprite_targets.clear();_health_trails.clear();_hit_lives.clear()
	if is_instance_valid(_overlay):_overlay.queue_redraw()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		if _last_view_size.x>0.0 and _last_view_size.y>0.0:view_pan*=size/_last_view_size
		_last_view_size=size
		if not _camera_touched:_frame_combat()
		_clamp_camera();_refresh_camera()
	elif what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():_cancel_pan()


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
	if not _sprite_targets.has(id) or resized or sprite.position.distance_to(target)>cell.y*2.0:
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
	var figure:=maxf(1.0,bounds.size.y)
	var factor:=cell.y*FIGURE_CELLS*visual_cells(visual)/figure
	var anchor:=Vector2(bounds.get_center().x,bounds.end.y)
	var definition: Dictionary=_library.entries.get(visual,{})
	# Humans share a readable combat height regardless of their source-art ruler.
	# Monster rulers preserve the deliberately different creature sizes.
	var authored_height:=float(definition.get("logical_body_height",0.0)) if visual.begins_with("Monsters/") else 0.0
	var authored_pivot: Array=definition.get("logical_pivot",[])
	if authored_height>0.0 and authored_pivot.size()==2:
		var density:=_library.pixel_density(visual)
		factor=cell.y*FIGURE_CELLS*visual_cells(visual)/(authored_height*density)
		figure=authored_height*density
		anchor=Vector2(float(authored_pivot[0]),float(authored_pivot[1]))*density
	else:
		factor=minf(factor,cell.x*float(VISUAL_WIDTHS.get(visual,1.3))/maxf(1.0,bounds.size.x))
	sprite.scale=Vector2.ONE*factor
	_figures[id]=figure
	sprite.set_meta("head_height",maxf(0.0,anchor.y-bounds.position.y)*factor)
	sprite.flip_h=String(unit.get("team","red"))=="blue"
	var facing_target:=String(unit.get("target_id",""))
	if _sprite_targets.has(facing_target):
		var difference: float=(_sprite_targets[facing_target] as Vector2).x-target.x
		if absf(difference)>cell.x*.08:sprite.flip_h=difference<0.0
	# Idle art defines the grounded pivot; action canvases keep their authored motion.
	# Mirroring the anchor as well as the texture avoids horizontal foot sliding.
	if sprite.flip_h:anchor.x=canvas_size.x-anchor.x
	sprite.offset=canvas_size*.5-anchor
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


## 这张贴图占几格高。**唯一入口**：任何地方想改体型都得经过它，
## 所以"同一张贴图两种大小"在结构上就不可能发生。
func visual_cells(visual: String) -> float:
	var authored:=float(_library.entries.get(visual,{}).get("logical_body_height",0.0))
	if visual.begins_with("Monsters/") and authored>0.0:return maxf(authored/AUTHORED_BODY_RULER,float(VISUAL_CELLS.get(visual,0.0)))
	return float(VISUAL_CELLS.get(visual, VISUAL_CELLS_DEFAULT))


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
		_was_dead[id] = true
		_play_once(sprite, id, _first_animation(sprite, [&"death", &"fall", &"idle"]))
		# 少数怪物（比如虚空法师）只有 attack/idle 两套动作，没有死亡帧。
		# 让它原地淡出，总比死了还站着像活人强。
		if not sprite.sprite_frames.has_animation(&"death") and not _fade.has(id):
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
	if phase == "moving":
		wanted = _first_animation(sprite, [&"run", &"walk", &"runfast", &"move", &"float", &"hover", &"fly", &"crawl", &"slither", &"idle"])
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
			var radius:=maxf(2.0,cell.x*.065)
			for i in range(4,0,-1):
				canvas.draw_circle(from-step*radius*i*.65,radius*(1.0-float(i)*.13),Color(1.0,.63,.24,.12))
			canvas.draw_circle(from,radius*1.8,Color(1.0,.70,.30,.14))
			canvas.draw_circle(from,radius,Color(1.0,.84,.46,.95))
			canvas.draw_circle(from,radius*.45,Color(1.0,.98,.88))
		else:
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

func _hit_direction(hit: Dictionary) -> Vector2:
	var source := String(hit.get("source_id", ""))
	if _sprite_targets.has(source):
		var contact: Vector2 = hit.get("position", Vector2.ZERO)
		var point := _board_rect().position + contact * _cell_size()
		var delta: Vector2 = point - _sprite_targets[source]
		if delta.length_squared() > .01:
			return delta.normalized()
	return Vector2.RIGHT


## A tapered stroke has an ink edge against pale ground and a light core at night.
func _impact_stroke(canvas: CanvasItem, start: Vector2, tip: Vector2, width: float, color: Color) -> void:
	var normal := (tip - start).normalized().orthogonal() * width
	var shoulder := start.lerp(tip, .27)
	canvas.draw_colored_polygon(PackedVector2Array([start, shoulder + normal, tip, shoulder - normal]), color)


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
		if kind != "fireball":
			var sprite: AnimatedSprite2D = _sprites.get(target)
			if sprite != null:
				var drawn := sprite.position - _board_rect().position
				if drawn.distance_to(center) < cell.x * .65:
					center = drawn
			center.y -= maxf(cell.y * .15, unit_height(target) * .45)
		var direction := _hit_direction(hit)
		var ivory := Color("fff1cc", ratio)
		if not _motion_enabled:
			canvas.draw_circle(center, clampf(cell.x * .055, 2.0, 4.0), ivory)
			continue
		var reach := cell.x * (.15 + .21 * age)
		match kind:
			"fireball":
				var radius := cell.x * clampf(float(hit.get("aoe_radius", .6)), .3, 2.0) * (.24 + .76 * age)
				canvas.draw_circle(center, radius, Color("d77a38", .15 * ratio))
				canvas.draw_arc(center, radius, 0, TAU, 32, Color("e4aa68", ratio), 1.6, true)
				for i in range(7):
					var ray := Vector2.from_angle(i * TAU / 7 + .3)
					_impact_stroke(canvas, center + ray * radius * .48, center + ray * radius * 1.12, cell.x * .03 * ratio, ivory)
			"melee":
				var cut := direction.rotated(-.62)
				var start := center - cut * reach * .88
				var tip := center + cut * reach * 1.38
				_impact_stroke(canvas, start, tip, cell.x * .067, Color("663b31", ratio * .86))
				_impact_stroke(canvas, start, tip, cell.x * .038, ivory)
			_:
				_impact_stroke(canvas, center - direction * reach * .62, center + direction * reach, cell.x * .032, ivory)
		if kind != "fireball":
			if age < .46:
				var pixel := maxf(1.0, roundf(cell.x / 34.0))
				var at := center.round()
				canvas.draw_rect(Rect2(at - Vector2.ONE * pixel * 2, Vector2.ONE * pixel * 4), Color("634936", ratio))
				canvas.draw_rect(Rect2(at - Vector2(pixel, 2 * pixel), Vector2(2, 4) * pixel), ivory)
				canvas.draw_rect(Rect2(at - Vector2(2 * pixel, pixel), Vector2(4, 2) * pixel), ivory)
			for angle in [-1.06, .72]:
				var ray := direction.rotated(angle)
				var start := center + ray * reach * (.25 + age)
				_impact_stroke(canvas, start, start + ray * reach * .55, cell.x * .027, Color("eab877", ratio))


func _draw_combat_overlay(canvas: CanvasItem) -> void:
	if snapshot.is_empty():return
	var cell:=_cell_size()
	canvas.draw_set_transform(_board_rect().position)
	_draw_projectiles(canvas,cell)
	_draw_hits(canvas,cell)
	var placed: Array=[]
	var units: Array=[]
	for unit in snapshot.get("units",[]):
		if unit is Dictionary and float(unit.get("hp",0.0))>0.0:units.append(unit)
	units.sort_custom(func(a,b):return _unit_key(a)<_unit_key(b))
	for unit in units:
		var bar:=_place_bar(unit,cell,placed)
		var center:=_unit_center(unit,cell)
		if visual_cells(str(unit.get("visual","")))<.6:
			var cue:=BAR_ENEMY if str(unit.get("team","red"))=="blue" else BAR_ALLY
			var reach:=maxf(4.0,cell.x*.12)
			canvas.draw_line(center+Vector2(-reach,1),center+Vector2(0,4),Color(cue,.65),1.2,true)
			canvas.draw_line(center+Vector2(0,4),center+Vector2(reach,1),Color(cue,.65),1.2,true)
		var head_y:=center.y-_head_height(_unit_key(unit))-cell.y*.1
		if head_y-bar.end.y>6.0:
			canvas.draw_line(Vector2(bar.get_center().x,bar.end.y),Vector2(center.x,head_y),Color(.32,.37,.34,.4),.7,true)
		var ratio:=clampf(float(unit.get("hp",0.0))/maxf(1.0,float(unit.get("max_hp",1.0))),0.0,1.0)
		var boss:=bool(unit.get("boss",false))
		canvas.draw_rect(bar.grow(1.0),BOSS_FRAME if boss else Color(BAR_FRAME,.85))
		canvas.draw_rect(bar,BAR_BACK)
		var echo:=float(_health_trails.get(_unit_key(unit),{}).get("echo",ratio))
		canvas.draw_rect(Rect2(bar.position,Vector2(bar.size.x*echo,bar.size.y)),Color("bca77b"))
		var fill:=bar_fill(String(unit.get("team","red")),ratio)
		canvas.draw_rect(Rect2(bar.position,Vector2(bar.size.x*ratio,bar.size.y)),fill)
		canvas.draw_line(bar.position,bar.position+Vector2(bar.size.x*ratio,0),Color(1.0,.96,.85,.28),1.0)
		# Small faction seal retains team identity even when a low-health fill turns red.
		var seal:=BAR_ALLY if String(unit.get("team","red"))=="red" else BAR_ENEMY
		var at := bar.position + Vector2(-5, floorf(bar.size.y * .5) - 2)
		if unit.get("team", "red") == "red":
			canvas.draw_rect(Rect2(at, Vector2(4, 4)), BAR_BACK)
			canvas.draw_rect(Rect2(at + Vector2.ONE, Vector2(2, 2)), seal)
		else:
			canvas.draw_colored_polygon(PackedVector2Array([at, at + Vector2(5,2), at + Vector2(0,5)]), BAR_BACK)
			canvas.draw_line(at + Vector2(1,2), at + Vector2(3,2), seal, 2)
	canvas.draw_set_transform_matrix(Transform2D.IDENTITY)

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

func _draw() -> void:
	if snapshot.is_empty():
		if is_instance_valid(_effects):_effects.visible=false
		return
	var use_effects: bool=is_instance_valid(_effects) and _effects.sync(snapshot.get("map",{}),_board_rect(),"art")
	if not use_effects:
		draw_rect(Rect2(Vector2.ZERO,size),Color("E8DFC8"))
		_art.draw(self,snapshot.get("map",{}),_board_rect(),false,"art",_effects.clock if is_instance_valid(_effects) else _art_clock)
	var cell:=_cell_size()
	_draw_arrivals(cell)
	_draw_unit_shadows(cell)
	for unit in snapshot.get("units",[]):
		if not unit is Dictionary or _sprites.has(_unit_key(unit)) or float(unit.get("hp",0.0))<=0.0:continue
		var at:=_board_rect().position+_unit_center(unit,cell)
		draw_circle(at-Vector2(0,cell.y*.22),cell.y*.18,FALLBACK_RED if String(unit.get("team","red"))=="red" else FALLBACK_BLUE)
	if is_instance_valid(_overlay):_overlay.queue_redraw()

func _unit_key(unit: Dictionary) -> String:
	return String(unit.get("id",""))

## Compact bars track visible heads, including small animals; reserve their thin faction seal.
func _place_bar(unit: Dictionary,cell: Vector2,placed: Array) -> Rect2:
	var center:=_unit_center(unit,cell)
	var visual:=String(unit.get("visual",""))
	var small:=visual_cells(visual)<.6
	var boss:=bool(unit.get("boss",false))
	var width:=clampf(cell.x*(.86 if boss else (.38 if small else .58)),24.0 if boss else 18.0,64.0 if boss else 44.0)
	var height:=clampf(cell.y*.055,2.5,4.0)+(1.0 if boss else 0.0)
	var figure:=_head_height(_unit_key(unit))
	if figure<=0.0:figure=cell.y*FIGURE_CELLS*visual_cells(visual)
	var head:=center+Vector2(-width*.5,-figure-maxf(5.0,cell.y*.10)-height)
	var result:=Rect2(head.round(),Vector2(width,height).round())
	for level in range(placed.size()+1):
		var blocked:=false
		for other in placed:
			if (other as Rect2).grow_individual(5,2,2,2).intersects(result):blocked=true;break
		if not blocked:break
		result.position.y-=height+4.0
	placed.append(result)
	return result
