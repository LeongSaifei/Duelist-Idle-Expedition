extends Control
## 远征战斗的小战场：把 point_circle 战斗内核的 snapshot 画成地图 + 单位贴图 + 血条。
##
## 只读快照，不参与任何规则判定——谁打谁、伤害多少全在战斗核心里。
## 单位用美术目录里的 SpriteFrames（和居所、图鉴同一套资源），
## 按 snapshot 里的 phase 切 idle / run / attack1 / death。

const CharacterFoley := preload("res://scripts/views/shared/character_foley.gd")
const TweenSlots = preload("res://scripts/views/shared/tween_slots.gd")
const BattleAudio := preload("res://scripts/views/shared/ui_audio.gd")
const VfxCanvas = preload("res://scripts/views/expedition/expedition_battle_vfx.gd")
const MotionGuard = preload("res://scripts/views/shared/motion_guard.gd")
const UnitCanvas = preload("res://scripts/views/expedition/expedition_unit_canvas.gd")
const DeploymentPresenter = preload("res://scripts/views/expedition/expedition_deployment_presenter.gd")
const Specs = preload("res://scripts/views/expedition/expedition_battle_specs.gd")
const Library = preload("res://scripts/views/shared/character_library.gd")
const UI = preload("res://scripts/views/shared/ui_theme.gd")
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
signal sfx_requested(kind: String, volume_db: float, side: int)
var _arrival_marks: Array[Vector2] = []
var _arrival_remaining := 0.0
var _arrival_surface := ""
var _wave_key := ""
var _last_wave := -1
var _actor_key := Vector3.ZERO
var _light_elevation := 1.0
var _scene_ambient := Vector3.ONE
var _frost_edge := 0.0
const ARRIVAL_LIFE = Specs.ARRIVAL_LIFE
signal camera_changed(zoom: float)
signal deployment_drop_requested(hero_id: String, cell: Vector2i)
signal bench_drop_requested(hero_id: String, cell: Vector2i)
signal deployment_recall_requested(hero_id: String)
signal deployment_feedback(reason: String)
signal follow_unit_changed(unit_id: String)
signal pinned_unit_changed(unit_id: String)
const MIN_ZOOM = Specs.MIN_ZOOM
const MAX_ZOOM = Specs.MAX_ZOOM
const HOME_ZOOM = Specs.HOME_ZOOM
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
		_actors_fade_tween = TweenSlots.restart_tween(self, &"actors_fade_tween")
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
	MotionGuard.bind(self, _sync_playback)

func _sync_playback() -> void:
	set_process(MotionGuard.visible(self) and not snapshot.is_empty())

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
		_focus_tween = TweenSlots.restart_tween(self, &"focus_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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
	DeploymentPresenter._cancel_deploy_drag(self)


func _on_mouse_exited() -> void:
	if _dragging_unit_id.is_empty() and not _hovered_unit_id.is_empty():
		_path_cache_key = ""
		_path_cache.clear()
		_set_hovered_unit("")


func _deploy_hover_state(cell: Vector2i) -> Dictionary:
	return DeploymentPresenter._deploy_hover_state(self, cell)


func _bench_hover_state(cell: Vector2i, data: Dictionary) -> Dictionary:
	return DeploymentPresenter._bench_hover_state(self, cell, data)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return DeploymentPresenter._can_drop_data(self, at, data)


func _drop_data(at: Vector2, data: Variant) -> void:
	DeploymentPresenter._drop_data(self, at, data)


func _gui_input(event: InputEvent) -> void:
	DeploymentPresenter._gui_input(self, event)


func _input(event: InputEvent) -> void:
	DeploymentPresenter._input(self, event)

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
const FALLBACK_RED = Specs.FALLBACK_RED
const FALLBACK_BLUE = Specs.FALLBACK_BLUE

## 玉绿 / 灰蓝细血条：在暖纸和深木上保持可读，避免荧光色厚边框。
const BAR_ALLY = Specs.BAR_ALLY
const BAR_ENEMY = Specs.BAR_ENEMY
const BAR_MID = Specs.BAR_MID
const BAR_LOW = Specs.BAR_LOW
const HIT_BAR_SECONDS = Specs.HIT_BAR_SECONDS
const BAR_BACK = Specs.BAR_BACK
const BAR_FRAME = Specs.BAR_FRAME
const Hurt = preload("res://scripts/battle_core/point_circle/hurt_geometry.gd")
const ActorShader = preload("res://assets/battle/shaders/actor.gdshader")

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
var _audio_unit_states := {}
var _combat_cues: Array[Dictionary] = []
var _collecting_combat_cues := false
var _release_cues := {}
var _bridge_surfaces := {}
var _step_surface := "step_soil"
const SPECIAL_LANDINGS := {
	"Humans/Ranger/Ballista": {"attack": "bolt_impact", "attack1": "bolt_impact", "attack2": "bolt_impact", "attack3": "bolt_impact"},
	"Monsters/Undead/Lich": {"frost_cast": "ice_impact"},
	"Monsters/Inferno/Hellhound": {"flame_breath": "ember_impact"},
}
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
const POPUP_STAGGER = Specs.POPUP_STAGGER
const POPUP_Y_STAGGER = Specs.POPUP_Y_STAGGER
const MAX_POPUPS = Specs.MAX_POPUPS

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
const ATTACK_CANDIDATES = Specs.ATTACK_CANDIDATES
const FLASH_LIFE = Specs.FLASH_LIFE
## 全战场统一像素密度标尺：50 逻辑像素高对应 FIGURE_CELLS 格，人类与魔物共享同一颗粒粗细与真实高矮差。
const FIGURE_CELLS = Specs.FIGURE_CELLS
const AUTHORED_BODY_RULER = Specs.AUTHORED_BODY_RULER
const VISUAL_CELLS_DEFAULT = Specs.VISUAL_CELLS_DEFAULT
const BOSS_FRAME = Specs.BOSS_FRAME
## 攻击动作至少占住这么久。纯 1 帧的动作（或帧率标得很高）不会一闪就没。
const ATTACK_MIN_HOLD = Specs.ATTACK_MIN_HOLD


func set_snapshot(value: Dictionary) -> void:
	var same_ending: bool = (value.get("finished", false) and snapshot.get("finished", false)
		and value.get("stage_id") == snapshot.get("stage_id") and value.get("elapsed") == snapshot.get("elapsed"))
	snapshot = value
	_sync_playback()
	if value.get("settlement", {}).is_empty():
		_final_falls.clear()
		_fall_occluders.clear()
	if not same_ending:
		_snapshot_age = 0.0
	var map_data: Dictionary = snapshot.get("map", {})
	_cols = int(map_data.get("width", _cols))
	_rows = int(map_data.get("height", _rows))
	var map_key:=str(map_data.get("id",""))+":"+str(_cols)+":"+str(_rows)
	var wave_key := map_key + ":" + str(value.get("stage_id", "")) + ":" + str(value.get("team", 0))
	var wave := int(value.get("wave", 0))
	var same_wave := wave_key == _wave_key and wave == _last_wave
	if not same_wave:
		_release_cues.clear()
		_index_step_surfaces(map_data, int(value.get("region", -1)))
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
				_focus_tween = TweenSlots.restart_tween(self, &"focus_tween").set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
				_focus_tween.tween_method(func(t: float):
					view_zoom = lerpf(start_zoom, end_zoom, t)
					view_pan = start_pan.lerp(end_pan, t)
					_clamp_camera()
					_refresh_camera(), 0.0, 1.0, 0.30)
			else:
				camera_changed.emit(view_zoom)
	_collecting_combat_cues = true
	_swings = snapshot.get("swings", {})
	_sync_sprites()
	var units_by_id := {}
	var next_audio_states := {}
	var audible: bool = same_wave and next_phase == "combat" and not value.get("paused", false) and value.get("settlement", {}).is_empty() and _combat_audio_visible()
	for unit in value.get("units", []):
		var id := _unit_key(unit)
		units_by_id[id] = unit
		var state := {"animation": _actions.get(id, &""), "phase": unit.get("phase", ""), "alive": float(unit.get("hp", 0)) > 0, "windup": unit.get("phase") == "windup", "swing": int(_swings.get(id, 0))}
		if audible and _audio_unit_states.has(id):
			_play_unit_transition(unit, _audio_unit_states[id], state)
		next_audio_states[id] = state
	_audio_unit_states = next_audio_states
	# 同一命中在多个快照里保留余晖，只在首次出现或寿命回升时触发闪光。
	var observed: Dictionary = {}
	var fresh_hits := {}
	var damage_by_contact := {}
	for damage in snapshot.get("damage_popups", []):
		if damage is Dictionary and int(damage.get("release_tick", -1)) >= 0:
			damage_by_contact[_impact_contact(damage)] = damage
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
				var cue := _landing_cue(hit, "fireball_boom")
				var empty_ground: bool = hit.has("recipients") and hit.recipients.is_empty()
				_play_combat_sound("ground_puff" if empty_ground else cue, -28.0 if empty_ground else -18.0, hit.get("position", Vector2.INF))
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
				_play_impact(hit, units_by_id, damage_by_contact.get(_impact_contact(hit), {}))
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
	_flush_combat_cues()
	_apply_tint()
	queue_redraw()
	if is_instance_valid(_overlay):_overlay.queue_redraw()


func _impact_contact(event: Dictionary) -> String:
	return "%s/%s/%d" % [event.get("source_id", ""), event.get("target_id", ""), int(event.get("release_tick", -1))]


func _play_impact(hit: Dictionary, units: Dictionary, damage: Dictionary) -> void:
	var target: Dictionary = units.get(hit.get("target_id", ""), {})
	var source: Dictionary = units.get(hit.get("source_id", ""), {})
	var melee: bool = hit.get("kind", "melee") == "melee"
	var armored: bool = target.get("class_id") == "tank"
	var ordinary := ("armor_hit" if armored else "blade_hit") if melee else "arrow_hit"
	var cue := _landing_cue(hit, ordinary)
	var db := -23.0 if melee else -24.0
	var fraction := float(damage.get("amount", 0.0)) / maxf(1.0, float(target.get("max_hp", 100.0)))
	var heavy := bool(damage.get("lethal", false)) or fraction >= (0.055 if target.get("boss", false) else 0.24)
	if heavy:
		if cue == ordinary:
			cue = "boss_impact" if source.get("boss", false) else "heavy_hit"
		db = -17.5 if source.get("boss", false) else -19.0
	_play_combat_sound(cue, db, target.get("position", hit.get("position", Vector2.INF)))


func _flush_combat_cues() -> void:
	_collecting_combat_cues = false
	_combat_cues.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority == b.priority:
			return a.db > b.db
		return a.priority > b.priority)
	for cue in _combat_cues:
		sfx_requested.emit(cue.kind, cue.db, cue.side)
	_combat_cues.clear()


func _play_combat_sound(kind: String, db: float, position := Vector2.INF) -> void:
	if _combat_audio_visible() and snapshot.get("settlement", {}).is_empty():
		var side := _sound_side(position)
		if _collecting_combat_cues:
			_combat_cues.append({"kind": kind, "db": db, "side": side, "priority": BattleAudio.battle_priority(kind)})
		else:
			sfx_requested.emit(kind, db, side)


func _combat_audio_visible() -> bool:
	return MotionGuard.visible(self) and (DisplayServer.get_name() == "headless" or get_window().mode != Window.MODE_MINIMIZED)


func _sound_side(position: Vector2) -> int:
	if not position.is_finite() or size.x <= 0.0:
		return 0
	var screen_x := _board_rect().position.x + position.x * _cell_size().x
	var relative := screen_x / size.x
	if relative < 0.42:
		return -1
	return 1 if relative > 0.58 else 0


func _play_unit_transition(unit: Dictionary, prior: Dictionary, state: Dictionary) -> void:
	if not prior.alive:
		return
	var position: Vector2 = unit.get("position", Vector2.INF)
	var boss := bool(unit.get("boss", false))
	if not state.alive:
		if boss:
			_play_combat_sound("boss_down", -15.5, position)
		elif unit.get("team") == "red":
			_play_combat_sound("ally_down", -17.0, position)
		else:
			_play_combat_sound("unit_down", -25.0, position)
		return
	if boss and state.windup and not prior.windup:
		_play_combat_sound("boss_windup", -19.0, position)
	if state.swing <= prior.swing:
		if state.phase == "moving" and prior.phase != "moving" and _grounded_movement(state.animation) \
			and (boss or unit.get("class_id") == "tank" or float(unit.get("move_speed", 1.0)) >= 1.35):
			_play_ground_step(position)
		return
	var action := String(_actions.get(_unit_key(unit), "attack"))
	var visual := String(unit.get("visual", ""))
	var release_tick := int(snapshot.get("swing_ticks", {}).get(_unit_key(unit), -1))
	_record_landing(_unit_key(unit), release_tick, visual, action)
	var kind := CharacterFoley.cue(String(unit.get("visual", "")), "attack" if action == "idle" or action.is_empty() else action)
	if not kind.is_empty():
		if boss and unit.get("class_id") in ["warrior", "tank"]:
			_play_combat_sound("boss_windup", -19.0, position)
		_play_combat_sound(kind, -22.0 if action in ["attack", "attack1", "idle", ""] else -19.0, position)
		return
	match unit.get("class_id"):
		"archer": _play_combat_sound("bow_release", -19.0, position)
		"mage": _play_combat_sound("flame_cast", -20.0, position)
		"tank", "warrior":
			if boss:
				# Melee releases immediately. Accent contact instead of anticipating it.
				_play_combat_sound("boss_windup", -19.0, position)
			else:
				_play_combat_sound("blade_sweep", -23.0, position)


func _record_landing(source: String, tick: int, visual: String, action: String) -> void:
	var cue: String = SPECIAL_LANDINGS.get(visual, {}).get(action, "")
	if tick < 0 or cue.is_empty():
		return
	if _release_cues.size() >= 128:
		_release_cues.erase(_release_cues.keys()[0])
	_release_cues["%s:%d" % [source, tick]] = cue


func _landing_cue(hit: Dictionary, fallback: String) -> String:
	var source := String(hit.get("source_id", ""))
	return _release_cues.get("%s:%d" % [source, int(hit.get("release_tick", -1))], fallback)


func _index_step_surfaces(map_data: Dictionary, region: int) -> void:
	var art := ArtConfig.settings(map_data)
	_step_surface = "step_soil"
	if art.ground_cover == "frost" or region == 7:
		_step_surface = "step_snow"
	elif art.dressing == "marsh" or region == 3:
		_step_surface = "step_water"
	_bridge_surfaces.clear()
	for bridge in art.bridges:
		var cue := "step_stone" if bridge.style == "stone" else "step_bridge_wood"
		for cell in ArtConfig.bridge_cells(bridge):
			_bridge_surfaces[cell] = cue


func _grounded_movement(animation: StringName) -> bool:
	return animation in [&"run", &"walk", &"runfast", &"run_fast", &"move", &"crawl", &"slither"]


func _play_ground_step(position: Vector2) -> void:
	if position.is_finite():
		var cell := Vector2i(position.floor())
		_play_combat_sound(_bridge_surfaces.get(cell, _step_surface), -28.0, position)


func _add_shake(strength: float) -> void:
	VfxCanvas._add_shake(self, strength)


func _trigger_hitstop(seconds: float) -> void:
	VfxCanvas._trigger_hitstop(self, seconds)


func _set_hitstop_pause(paused: bool) -> void:
	VfxCanvas._set_hitstop_pause(self, paused)


func _spawn_slash_arc(target_id: String, world_pos: Vector2, incoming: Vector2, cut: Vector2, cool: bool) -> void:
	VfxCanvas._spawn_slash_arc(self, target_id, world_pos, incoming, cut, cool)


func _spawn_scorch(world_pos: Vector2, radius: float) -> void:
	VfxCanvas._spawn_scorch(self, world_pos, radius)


func _ingest_damage_popups(value: Dictionary) -> void:
	VfxCanvas._ingest_damage_popups(self, value)


func _spawn_death_burst(unit: Dictionary) -> void:
	VfxCanvas._spawn_death_burst(self, unit)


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
	UnitCanvas._set_actor_light(self, ambient, frost, key, elevation)


func _apply_tint() -> void:
	UnitCanvas._apply_tint(self)


func clear() -> void:
	snapshot = {}
	_sync_playback()
	if is_instance_valid(_effects):
		_effects.sync({}, Rect2(), "art")
	_audio_unit_states.clear()
	_release_cues.clear()
	_bridge_surfaces.clear()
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
	UnitCanvas._sync_sprites(self)


func _make_sprite(unit: Dictionary) -> AnimatedSprite2D:
	return UnitCanvas._make_sprite(self, unit)


func _place(sprite: AnimatedSprite2D, unit: Dictionary, cell: Vector2) -> void:
	UnitCanvas._place(self, sprite, unit, cell)

## 这个单位在屏幕上有多高（像素）。"首领必须比同职业杂兵大"这件事
## 只看 scale 是比不出来的（各家立绘留白不同，缩放值和体型不是一回事），
## 必须先乘回可见高度。这是那条断言唯一的口径。
func unit_height(id: String) -> float:
	return UnitCanvas.unit_height(self, id)


func _head_height(id: String) -> float:
	return UnitCanvas._head_height(self, id)


## 这张贴图按全局同像素密度标尺占几格高（相对 AUTHORED_BODY_RULER = 50px）。
func visual_cells(visual: String) -> float:
	return UnitCanvas.visual_cells(self, visual)


## 血条填充色：阵营色为主，低血覆盖成琥珀/红。
## 抽成函数是为了让用例能直接量"够不够亮" —— 颜色藏在 _draw 里就没法守。
func bar_fill(team: String, ratio: float) -> Color:
	return UnitCanvas.bar_fill(self, team, ratio)


func _play(sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> void:
	UnitCanvas._play(self, sprite, id, unit)


## 切到某个动作。一次性动作（死亡）播完就停住，不重播。
func _play_once(sprite: AnimatedSprite2D, id: String, wanted: StringName) -> void:
	UnitCanvas._play_once(self, sprite, id, wanted)


## 一次性动作播完了：记住它，等下一次真的切到别的动作时再清掉。
func _mark_finished(id: String, sprite: AnimatedSprite2D) -> void:
	UnitCanvas._mark_finished(self, id, sprite)


# Measure the remaining authored frames from the pose actually on screen. Actors
# that finished dying earlier in this wave do not take part in the final beat.
func mark_final_falls() -> float:
	return UnitCanvas.mark_final_falls(self)


func _draw_final_falls(cell: Vector2) -> void:
	UnitCanvas._draw_final_falls(self, cell)

func _first_animation(sprite: AnimatedSprite2D, candidates: Array) -> StringName:
	return UnitCanvas._first_animation(self, sprite, candidates)


func _cell_size() -> Vector2:
	return Vector2.ONE * (_board_rect().size.x / maxi(1,_cols))


## 正式远征的动态美术由棋盘渲染器绘制；碰撞仍由原战斗核心决定。
func _draw_map() -> void:
	_art.draw(self,snapshot.get("map",{}),_board_rect(),false,"art",_art_clock)


## Shadows are drawn below every actor. UI / impact accents are a separate sibling above actors.
func _unit_center(unit: Dictionary, cell: Vector2) -> Vector2:
	return UnitCanvas._unit_center(self, unit, cell)

func _draw_unit_shadows(cell: Vector2) -> void:
	UnitCanvas._draw_unit_shadows(self, cell)

func _draw_projectiles(canvas: CanvasItem,cell: Vector2) -> void:
	VfxCanvas._draw_projectiles(self, canvas, cell)

func _hit_key(hit: Dictionary) -> Variant:
	return VfxCanvas._hit_key(self, hit)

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
	return VfxCanvas._swing_tangent(self, source, incoming)

# The body envelope excludes distant weapon tips. Resolve the near side against
# the opaque pixels of the displayed frame, including facing, hover and recoil.
func _body_contact(target: String, foot: Vector2, incoming: Vector2, cell: Vector2, sample_frame: bool=true) -> Vector2:
	return VfxCanvas._body_contact(self, target, foot, incoming, cell, sample_frame)

func _hit_direction(hit: Dictionary) -> Vector2:
	return VfxCanvas._hit_direction(self, hit)


func _spell_remaining(hit: Dictionary) -> float:
	return VfxCanvas._spell_remaining(self, hit)

# All ground marks use the fixed detonation point, including a clean miss.
func _draw_spell_ground(cell: Vector2) -> void:
	VfxCanvas._draw_spell_ground(self, cell)


func _draw_combat_overlay(canvas: CanvasItem) -> void:
	VfxCanvas._draw_combat_overlay(self, canvas)


## 布阵态射程圈、朝向虚线与拖出下阵轻签（支持场上拖拽与底部纯备战席拖入）。
func _draw_deployment_overlay(canvas: CanvasItem, cell: Vector2) -> void:
	DeploymentPresenter._draw_deployment_overlay(self, canvas, cell)


func _draw_scorch_marks(cell: Vector2) -> void:
	VfxCanvas._draw_scorch_marks(self, cell)


func _draw_unit_rings(cell: Vector2) -> void:
	UnitCanvas._draw_unit_rings(self, cell)


## 只读计算指定单位（我方或敌方）当前的真实寻路移动轨迹，完全复用点圆战斗内核的 Terrain + Hurt 规则。
func movement_preview_for(unit_id: String, override_pos: Variant = null, override_unit: Dictionary = {}) -> Dictionary:
	return DeploymentPresenter.movement_preview_for(self, unit_id, override_pos, override_unit)


## 返回当前悬停或拖拽中的角色移动路径预览（带缓存，避免同帧重复寻路）。
func hover_movement_preview() -> Dictionary:
	return DeploymentPresenter.hover_movement_preview(self)


## 日本和风合战绘卷行军路径：柔墨半透朱砂/靛青丝带 + 圆润过桥倒角 + 轻缓流动方向箭标 + 二重丸落足环。
func _draw_hover_movement_path(cell: Vector2) -> void:
	DeploymentPresenter._draw_hover_movement_path(self, cell)


func _draw_step_dust(cell: Vector2) -> void:
	VfxCanvas._draw_step_dust(self, cell)


# Reserve the same lane throughout a hit. Only the ink inside it changes height,
# so a neighbour's label does not jump when a quiet wound becomes active again.
func _draw_health_bar(canvas: CanvasItem, unit: Dictionary, bar: Rect2) -> void:
	UnitCanvas._draw_health_bar(self, canvas, unit, bar)

func _show_health_bar(unit: Dictionary) -> bool:
	return UnitCanvas._show_health_bar(self, unit)

func _draw_faction_seal(canvas: CanvasItem, at: Vector2, team: String) -> void:
	UnitCanvas._draw_faction_seal(self, canvas, at, team)

func _draw_arrivals(cell: Vector2) -> void:
	VfxCanvas._draw_arrivals(self, cell)

func _draw_wave_pause(cell: Vector2) -> void:
	VfxCanvas._draw_wave_pause(self, cell)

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
	return UnitCanvas._unit_key(self, unit)

func _head_anchor(unit: Dictionary,cell: Vector2) -> Vector2:
	return UnitCanvas._head_anchor(self, unit, cell)

## Compact bars track visible heads, including small animals; reserve their thin faction seal.
func _place_bar(unit: Dictionary,cell: Vector2,placed: Array) -> Rect2:
	return UnitCanvas._place_bar(self, unit, cell, placed)
