extends Control
## 远征战斗的小战场：把 point_circle 战斗内核的 snapshot 画成地图 + 单位贴图 + 血条。
##
## 只读快照，不参与任何规则判定——谁打谁、伤害多少全在战斗核心里。
## 单位用美术目录里的 SpriteFrames（和居所、图鉴同一套资源），
## 按 snapshot 里的 phase 切 idle / run / attack1 / death。

const UI = preload("res://scripts/views/ui_theme.gd")
const Library = preload("res://scripts/views/character_library.gd")

const GRID := Color("cdd7c9")
const FLOOR := Color("dfe7dc")
const WALL := Color("8d8878")
const WALL_EDGE := Color("635f52")
const FIXED_FLOOR := Color("efe7cd")
const DEPLOY_RED_FLOOR := Color("f4e0da")
const DEPLOY_BLUE_FLOOR := Color("dce6f3")
const RED_TINT := Color(1.0, 0.86, 0.82)
const BLUE_TINT := Color(0.78, 0.86, 0.96)
const FALLBACK_RED := Color("b4553f")
const FALLBACK_BLUE := Color("4a6f8c")

var snapshot: Dictionary = {}
var _cols := 10
var _rows := 8
var _library := Library.new()
var _sprites: Dictionary = {}
var _actions: Dictionary = {}
## 已经播完的一次性动作（死亡）：快照每帧都会重来一次，
## 不看这个标记就会把播完的死亡动画每帧 restart 一遍，看起来像在循环播放。
var _finished: Dictionary = {}


func set_snapshot(value: Dictionary) -> void:
	snapshot = value
	var map_data: Dictionary = snapshot.get("map", {})
	_cols = int(map_data.get("width", _cols))
	_rows = int(map_data.get("height", _rows))
	_sync_sprites()
	queue_redraw()


func clear() -> void:
	snapshot = {}
	for id in _sprites.keys():
		var sprite: AnimatedSprite2D = _sprites[id]
		sprite.queue_free()
	_sprites.clear()
	_actions.clear()
	_finished.clear()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		_sync_sprites()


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
		if sprite == null:
			sprite = _make_sprite(unit)
			if sprite == null:
				continue
			_sprites[id] = sprite
			add_child(sprite)
		_place(sprite, unit, cell)
		_play(sprite, id, unit)
	for id in _sprites.keys():
		if seen.has(id):
			continue
		var stale: AnimatedSprite2D = _sprites[id]
		stale.queue_free()
		_sprites.erase(id)
		_actions.erase(id)
		_finished.erase(id)


func _make_sprite(unit: Dictionary) -> AnimatedSprite2D:
	var visual := String(unit.get("visual", ""))
	var frames := _library.frames(visual) if not visual.is_empty() else null
	if frames == null:
		return null
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 敌方整体压一点冷色，红蓝阵营一眼分得开（不改原图资源）。
	sprite.modulate = BLUE_TINT if String(unit.get("team", "red")) == "blue" else RED_TINT
	return sprite


func _place(sprite: AnimatedSprite2D, unit: Dictionary, cell: Vector2) -> void:
	var position: Vector2 = unit.get("position", Vector2.ZERO)
	sprite.position = Vector2(position.x * cell.x, position.y * cell.y)
	var frames := sprite.sprite_frames
	var names := frames.get_animation_names()
	var action: StringName = &"idle" if frames.has_animation(&"idle") else StringName(names[0])
	var texture := frames.get_frame_texture(action, 0)
	var height := float(texture.get_height()) if texture != null else float(cell.y)
	var target := cell.y * 1.45
	sprite.scale = Vector2.ONE * (target / maxf(1.0, height))
	sprite.flip_h = String(unit.get("team", "red")) == "blue"
	sprite.z_index = 1 if String(unit.get("team", "red")) == "red" else 0


## phase → 动画名。美术目录里不同角色的动作命名不统一：
## 有人有 attack1/attack2，有人只有 attack；怪物的行走叫 walk 或 run。
func _play(sprite: AnimatedSprite2D, id: String, unit: Dictionary) -> void:
	var phase := String(unit.get("phase", "idle"))
	var hp := float(unit.get("hp", 0.0))
	var dying := hp <= 0.0 or phase == "dead"
	var wanted := &"idle"
	if dying:
		wanted = _first_animation(sprite, [&"death", &"fall", &"idle"])
	elif phase == "windup":
		wanted = _first_animation(sprite, [&"attack1", &"attack", &"attack2", &"idle"])
	elif phase == "moving":
		wanted = _first_animation(sprite, [&"run", &"walk", &"idle"])
	else:
		wanted = _first_animation(sprite, [&"idle", &"run"])
	var current := String(_actions.get(id, ""))
	if current == String(wanted):
		# 同一个动作：循环动作接着放，一次性动作（死亡）已经停住了就别再重启。
		if sprite.is_playing() or _finished.has(id):
			return
	_actions[id] = wanted
	_finished.erase(id)
	# 死亡只演一次：播完停在最后一帧（美术资源里 death 本身就是非循环的）。
	# 兜底再记一个标记，避免内核换帧/换波次时同一个动作被重播。
	if not sprite.sprite_frames.get_animation_loop(wanted):
		sprite.animation_finished.connect(_mark_finished.bind(id, sprite), CONNECT_ONE_SHOT)
	sprite.play(wanted)


## 一次性动作播完了：记住它，等下一次真的切到别的动作时再清掉。
func _mark_finished(id: String, sprite: AnimatedSprite2D) -> void:
	if String(_actions.get(id, "")) == String(sprite.animation):
		_finished[id] = true


func _first_animation(sprite: AnimatedSprite2D, candidates: Array) -> StringName:
	for name in candidates:
		if sprite.sprite_frames.has_animation(name):
			return name
	return sprite.sprite_frames.get_animation_names()[0] if sprite.sprite_frames.get_animation_names().size() > 0 else &"idle"


func _cell_size() -> Vector2:
	return Vector2(maxf(1.0, size.x) / float(maxi(1, _cols)), maxf(1.0, size.y) / float(maxi(1, _rows)))


## 地图：先铺部署带底色，再压墙与固定位。
## 墙只挡移动、不挡弹道，所以画成实心块而不是投影——单位是可以贴着它绕的。
func _draw_map(cell: Vector2) -> void:
	var map_data: Dictionary = snapshot.get("map", {})
	for row in _rows:
		var deployment := _row_of(map_data.get("deployment", []), row)
		for column in _cols:
			var rect := Rect2(Vector2(column * cell.x, row * cell.y), cell)
			if column < deployment.length():
				var code := deployment[column]
				if code == "1":
					draw_rect(rect, DEPLOY_RED_FLOOR)
				elif code == "2":
					draw_rect(rect, DEPLOY_BLUE_FLOOR)
	for row in _rows:
		var terrain := _row_of(map_data.get("terrain", []), row)
		for column in _cols:
			if column >= terrain.length():
				continue
			var kind := terrain[column]
			var rect := Rect2(Vector2(column * cell.x, row * cell.y), cell)
			if kind == "#":
				draw_rect(rect, WALL)
				draw_rect(rect, WALL_EDGE, false, 2.0)
			elif kind == "F":
				# 固定位：只有法师与射手能站，站上去就不再移动。
				draw_rect(rect, FIXED_FLOOR)
				draw_rect(rect.grow(-cell.x * 0.22), WALL_EDGE, false, 1.0)


func _row_of(rows: Variant, index: int) -> String:
	if not rows is Array or index < 0 or index >= rows.size():
		return ""
	return String(rows[index])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FLOOR)
	var cell := _cell_size()
	_draw_map(cell)
	for x in range(_cols + 1):
		var px := x * cell.x
		draw_line(Vector2(px, 0.0), Vector2(px, cell.y * _rows), GRID, 1.0)
	for y in range(_rows + 1):
		var py := y * cell.y
		draw_line(Vector2(0.0, py), Vector2(cell.x * _cols, py), GRID, 1.0)
	for unit in snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var hp := float(unit.get("hp", 0.0))
		if hp <= 0.0:
			continue
		var max_hp := maxf(1.0, float(unit.get("max_hp", 1.0)))
		var position: Vector2 = unit.get("position", Vector2.ZERO)
		var center := Vector2(position.x * cell.x, position.y * cell.y)
		var width := cell.x * 0.7
		var bar := Rect2(center + Vector2(-width * 0.5, -cell.y * 0.62), Vector2(width, 4.0))
		draw_rect(bar, Color("6c6a5f"))
		draw_rect(Rect2(bar.position, Vector2(width * clampf(hp / max_hp, 0.0, 1.0), 4.0)),
			UI.GREEN if String(unit.get("team", "red")) == "red" else Color("7f97a8"))
		if _sprites.has(String(unit.get("id", ""))):
			continue
		# 没有对应美术资源的单位退回方块，至少还能看出战场局势。
		# body_size 是显示范围（也是矩形受击尺寸），不是移动体积。
		var body: Vector2 = unit.get("body_size", Vector2(0.6, 0.6))
		var half := Vector2(maxf(0.18, body.x) * 0.5 * cell.x, maxf(0.18, body.y) * 0.5 * cell.y)
		var box := Rect2(center - half, half * 2.0)
		draw_rect(box, FALLBACK_RED if String(unit.get("team", "red")) == "red" else FALLBACK_BLUE)
		draw_rect(box, Color("3d3a33"), false, 2.0)
