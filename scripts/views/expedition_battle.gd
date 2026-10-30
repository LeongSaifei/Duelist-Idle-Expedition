extends Control
## 远征战斗的小战场：把 point_circle 战斗内核的 snapshot 画成地图 + 单位贴图 + 血条。
##
## 只读快照，不参与任何规则判定——谁打谁、伤害多少全在战斗核心里。
## 单位用美术目录里的 SpriteFrames（和居所、图鉴同一套资源），
## 按 snapshot 里的 phase 切 idle / run / attack1 / death。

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

## ── 血条配色 ────────────────────────────────────────────────────────────────
## 战斗地图是淡米色/淡灰绿（`FLOOR` / `GRID` 都在 0.85 亮度以上），
## 原来我方用 `UI.GREEN`（"526448"，一支深橄榄绿）—— 在淡底上几乎是灰的，
## 敌人那条是 "7f97a8" 的灰蓝，两条挤在一起根本分不出谁是谁。
##
## 现在这四条统一按"亮 + 高饱和"取值：HSV 的 S ≥ 0.75、V ≥ 0.85，
## 同时槽底压到 V ≤ 0.15 —— 亮色压在近黑底上，扫一眼就能看清长度。
## 这条口径有用例守着（test_character_previews 里量 HSV），改暗了会先红。
const BAR_ALLY := Color("22dd5e")
const BAR_ENEMY := Color("3b8cff")
const BAR_MID := Color("ffb020")
const BAR_LOW := Color("ff3b30")
const BAR_BACK := Color("191610")
const BAR_FRAME := Color("0f0d09")

var snapshot: Dictionary = {}
var _cols := 10
var _rows := 8
## 美术目录用**全量**（gallery）那一份，不是只含九个怪的精简版。
## 首领（Leaders/决斗关）要一张"一眼看出是大家伙"的造型，精简版里九个怪
## 全是杂兵脸，凑不出来 —— 那正是"首领和小怪长得一模一样"的由来。
## gallery 是全量目录的超集（Humans/Monsters/Familiars 都在），
## 居所与图鉴早就在用它，这里跟着用不会引入新的资源依赖。
var _library := Library.new(true)
## 每个造型"人物实际占多高"（像素）的缓存，见 _figure_height()。
var _figure_heights: Dictionary = {}
## 每个单位实际用的可见高度（像素），配合 sprite.scale 就能算出屏幕高度。
## 只给 unit_height() 用（"首领必须比杂兵大"这类断言需要它，目视之外没有别的口径）。
var _figures: Dictionary = {}
var _sprites: Dictionary = {}
var _actions: Dictionary = {}
## 每个单位的基础染色（红/蓝阵营）。受击闪白是在它上面叠加的，所以必须留底。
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
## 一个人物在战场上占几格高 —— 基准值。
##
## 以前这里走的是"人类类目最高的那张立绘 = 1 格"的标尺，然后用同一把尺子去量怪物。
## 结果体型完全由**原画本身画多大**决定：FungalGiant 的设计高度是最高人类的 0.66 倍、
## 杂兵 VoidMage 只有 0.31 倍，于是首领在屏幕上比玩家高出一倍多，玩家反而像个小点。
##
## 世界观（用户口径）是：玩家操控的只是一个人，他靠天赋、强化、等级突破变强，
## 所以**人物画得小是对的**，怪物没有任何理由比他大一圈。
## 于是改成：每个单位都按自己的可见立绘高度归一化，乘上它**这张贴图**的体型系数
## （见 VISUAL_CELLS），原画的分辨率差异（pixel_density）不再能决定"谁看起来更大"。
const FIGURE_CELLS := 0.5
## 贴图 → 体型系数。**同一种贴图在战场上只允许有一种大小**（用户明确要求），
## 所以这张表只按 `visual` 查，不看 boss 标记、不看阵营、不看波次。
##
## 首领为什么还能一眼认出来：它用的是专属造型（expedition.gd 的 BOSS_VISUALS，
## FungalGiant / Basilisk / RiftColossus），这三个本身就是"大家伙"，
## 在表里给的是大一号的值；再加亮金外框 + 更宽的血条。
## 换句话说，**体型是素材属性，不是这场战斗里的角色**。
const VISUAL_CELLS := {
	"Monsters/Void/Colossus": 1.15,
	"Monsters/Swamp/FungalGiant": 1.25,
	"Monsters/Swamp/Basilisk": 1.25,
	"Monsters/Void/RiftColossus": 1.25,
}
const VISUAL_CELLS_DEFAULT := 1.0
## 首领血条的金色描边。杂兵是近黑描边 + 阵营色填充，
## 首领靠这一圈亮金在满屏单位里被一眼挑出来。
const BOSS_FRAME := Color("ffc93c")
## 顶部留给背景板的高度比例。这是 2.5D 的伪装手法：逻辑仍然是平面格子，
## 但画面上方留一条不带格线的空带，日后把战斗场景背景板（远景 / 地平线 / 天光）
## 贴进去，格子才有"立在地上"的纵深。所以网格能用的高度只有剩下的 80%。
##
## 注意它让网格**少用一截高度**：横向仍然是铺满的（见 `_cell_size()`），
## 这条空带是**故意**留的，不是布局漏算。HUD（波次条、返回按钮）本来就贴在左上角，
## 正好落在这条带子里。
const TOP_RESERVE := 0.20
## 攻击动作至少占住这么久。纯 1 帧的动作（或帧率标得很高）不会一闪就没。
const ATTACK_MIN_HOLD := 0.30


func set_snapshot(value: Dictionary) -> void:
	snapshot = value
	var map_data: Dictionary = snapshot.get("map", {})
	_cols = int(map_data.get("width", _cols))
	_rows = int(map_data.get("height", _rows))
	_swings = snapshot.get("swings", {})
	_sync_sprites()
	# 命中余晖 → 受击闪白。内核的 hit 只在那一帧存在，界面靠这点寿命把它变成"看得见的一下"。
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary:
			continue
		var target := String(hit.get("target_id", ""))
		if not target.is_empty() and _sprites.has(target):
			_flash[target] = FLASH_LIFE
	queue_redraw()


func _process(delta: float) -> void:
	if _flash.is_empty() and _fade.is_empty() and _attack_hold.is_empty():
		return
	for id in _flash.keys():
		_flash[id] = float(_flash[id]) - delta
		if float(_flash[id]) <= 0.0:
			_flash.erase(id)
	for id in _fade.keys():
		_fade[id] = float(_fade[id]) - delta * 1.8
		if float(_fade[id]) <= 0.0:
			_fade[id] = 0.0
	for id in _attack_hold.keys():
		_attack_hold[id] = float(_attack_hold[id]) - delta
		if float(_attack_hold[id]) <= 0.0:
			_attack_hold.erase(id)
	_apply_tint()
	queue_redraw()


## 染色 = 阵营底色 → 受击时闪白 → 阵亡淡出。
func _apply_tint() -> void:
	for id in _sprites:
		var sprite: AnimatedSprite2D = _sprites[id]
		var base: Color = _tints.get(id, Color.WHITE)
		var flash := clampf(float(_flash.get(id, 0.0)) / FLASH_LIFE, 0.0, 1.0)
		var tint := base.lerp(Color(1.0, 0.97, 0.90), flash * 0.85)
		tint.a = clampf(float(_fade.get(id, 1.0)), 0.0, 1.0)
		sprite.modulate = tint


func clear() -> void:
	snapshot = {}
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
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		# 格子边长与网格原点都是从 size 现算的，所以窗口一变整张图都得重画。
		_sync_sprites()
		queue_redraw()


func _sync_sprites() -> void:
	var cell := _cell_size()
	var origin := _map_origin()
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
		_place(sprite, unit, cell, origin)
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
	var tint := BLUE_TINT if String(unit.get("team", "red")) == "blue" else RED_TINT
	sprite.modulate = tint
	_tints[String(unit.get("id", ""))] = tint
	return sprite


## 贴图摆到格子上。`origin` 是网格左上角（顶部背景板空带之后必须带偏移）。
## 缩放只用 `cell.y`——体型表量的是"占几格高"，而格子横向可能比纵向略宽
## （列宽铺满的代价，见 `_cell_size()`），拿 `x` 会把人拉胖。
func _place(sprite: AnimatedSprite2D, unit: Dictionary, cell: Vector2, origin := Vector2.ZERO) -> void:
	var position: Vector2 = unit.get("position", Vector2.ZERO)
	sprite.position = origin + Vector2(position.x * cell.x, position.y * cell.y)
	var frames := sprite.sprite_frames
	var names := frames.get_animation_names()
	var action: StringName = &"idle" if frames.has_animation(&"idle") else StringName(names[0])
	var texture := frames.get_frame_texture(action, 0)
	var figure := _figure_height(String(unit.get("visual", "")), action, texture)
	# 先决定"这个单位该占几格高"，再反算缩放。
	# 关键是**用他自己的立绘高度做分母**：谁的原画画得大，谁就被缩得更狠，
	# 最后屏幕上一样大的只有"同一张贴图"，体型表说了算。
	var cells := FIGURE_CELLS * visual_cells(String(unit.get("visual", "")))
	# 屏幕高 = 立绘像素高 × scale，所以"占几格"要拿**自己的立绘高度**做分母。
	# 用人类标尺做过分母就会把"原画画得大"直接变成"人物更大"，那正是怪物巨化的来源。
	sprite.scale = Vector2.ONE * (cell.y * cells / maxf(1.0, figure))
	_figures[String(unit.get("id", ""))] = figure
	sprite.flip_h = String(unit.get("team", "red")) == "blue"
	sprite.z_index = 1 if String(unit.get("team", "red")) == "red" else 0
	var id := String(unit.get("id", ""))
	if float(unit.get("hp", 1.0)) > 0.0 and _was_dead.has(id):
		# 换波次时同一个 id 会带着血回来：清掉上一波留下的淡出与连击序号，
		# 但**只在刚复活这一帧清**——每帧都清会让连击序号永远停在 1，attack2/3 播不出来。
		_was_dead.erase(id)
		_fade.erase(id)
		_combo.erase(id)
		_attack_hold.erase(id)


## phase → 动画名。美术目录里不同角色的动作命名不统一：
## 有人有 attack1/attack2/attack3，有人只有 attack；怪物的行走叫 walk 或 run。
## 这个造型"人物实际画到多高"（像素）。美术目录的 bounds() 会把该动作的每一帧
## 取不透明区域再合并，正好是"可见高度"；拿不到就退回贴图高（至少不会除零）。
## 结果按造型缓存：这里每个快照（20Hz）都会对每个单位调一次。
func _figure_height(visual: String, action: StringName, texture: Texture2D) -> float:
	if not visual.is_empty():
		if not _figure_heights.has(visual):
			var area := _library.bounds(visual, action)
			_figure_heights[visual] = area.size.y if area.has_area() else 0.0
		var used := float(_figure_heights[visual])
		if used > 0.0:
			return used
	return float(texture.get_height()) if texture != null else 1.0


## 这个单位在屏幕上有多高（像素）。"首领必须比同职业杂兵大"这件事
## 只看 scale 是比不出来的（各家立绘留白不同，缩放值和体型不是一回事），
## 必须先乘回可见高度。这是那条断言唯一的口径。
func unit_height(id: String) -> float:
	var sprite: AnimatedSprite2D = _sprites.get(id)
	if sprite == null:
		return 0.0
	return float(_figures.get(id, 0.0)) * sprite.scale.y


## 这张贴图占几格高。**唯一入口**：任何地方想改体型都得经过它，
## 所以"同一张贴图两种大小"在结构上就不可能发生。
func visual_cells(visual: String) -> float:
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
		if not sprite.sprite_frames.has_animation(&"death"):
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
		sprite.play(swing_anim)
		return
	# 这一刀还没演完就别切走：美术的攻击动作最长 1.6 秒（虚空巨像），
	# 内核的出手节奏不可能等它，但观感上必须让动作走完，否则永远是残影。
	if float(_attack_hold.get(id, 0.0)) > 0.0:
		return
	var wanted := &"idle"
	if phase == "moving":
		wanted = _first_animation(sprite, [&"run", &"walk", &"idle"])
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
	if not sprite.sprite_frames.get_animation_loop(wanted):
		sprite.animation_finished.connect(_mark_finished.bind(id, sprite), CONNECT_ONE_SHOT)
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
	if String(_actions.get(id, "")) == String(sprite.animation):
		_finished[id] = true


func _first_animation(sprite: AnimatedSprite2D, candidates: Array) -> StringName:
	for name in candidates:
		if sprite.sprite_frames.has_animation(name):
			return name
	return sprite.sprite_frames.get_animation_names()[0] if sprite.sprite_frames.get_animation_names().size() > 0 else &"idle"


## 一格多大：**列宽铺满整块场地**，行高吃掉剩余高度（但不超过列宽）。
##
## 以前是"取能塞进去的最大正方形"（`min(宽/列, 高/行)`），结果 10×6 的场地在宽屏里
## 只用到 6 成宽度，左右各空出两百多像素 —— 那不是"留白"，那是没铺完。
##
## 现在：横向一列都不留空，纵向把背景板带子下面那块全用掉。
## 于是格子在宽屏上是"宽略大于高"的，这不是被拉长，是 2.5D 地面的透视 ——
## 10 列铺满 + 20% 背景板带 + 严格正方形，三者在同一个窗口里数学上不可能同时成立，
## 只能牺牲"行高 = 列宽"这一条，而它恰好是最不要紧的那条（判定全在格子里算）。
## 窗口又高又窄时（高/行 ≥ 宽/列），行高会被钳回列宽，格子自动变回正方形。
func _cell_size() -> Vector2:
	var area := _grid_area()
	var width := maxf(1.0, area.size.x / float(maxi(1, _cols)))
	var height := maxf(1.0, area.size.y / float(maxi(1, _rows)))
	return Vector2(width, minf(height, width))


## 网格能用的区域：整块控件扣掉顶部那条给背景板留的空带。
## 位置从 `y = size.y * TOP_RESERVE` 开始，所以背景板永远在最上面、格子永远在它下面。
func _grid_area() -> Rect2:
	var top := maxf(0.0, size.y * TOP_RESERVE)
	return Rect2(0.0, top, maxf(1.0, size.x), maxf(1.0, maxf(0.0, size.y - top)))


## 地图左上角在控件里的位置：在可用区域里居中。
## 宽度通常已经铺满（列宽铺满），这一步只在**瘦高面板**下起作用 ——
## 那时行高被截回列宽，纵向会剩下一条，居中摆着比贴顶好看。
func _map_origin() -> Vector2:
	var cell := _cell_size()
	var board := Vector2(cell.x * float(maxi(0, _cols)), cell.y * float(maxi(0, _rows)))
	var area := _grid_area()
	return area.position + (area.size - board) * 0.5


## 地图：先铺部署带底色，再压墙与固定位。
## 墙只挡移动、不挡弹道，所以画成实心块而不是投影——单位是可以贴着它绕的。
## `origin` 是网格左上角：顶部空带 + 行高截顶之后，格子不再是 `column * cell` 这么简单，
## 所有落到屏幕上的点都必须过这一层偏移，漏一处整排格子就会错位。
func _draw_map(cell: Vector2, origin: Vector2) -> void:
	var map_data: Dictionary = snapshot.get("map", {})
	for row in _rows:
		var deployment := _row_of(map_data.get("deployment", []), row)
		for column in _cols:
			var rect := Rect2(origin + Vector2(column * cell.x, row * cell.y), cell)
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
			var rect := Rect2(origin + Vector2(column * cell.x, row * cell.y), cell)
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


## 弹道：箭矢是一小段带方向的线，火球是一团带光晕的橙球。
## 以前这里什么都不画 —— 游侠、法师、圣骑士和敌方的射手/法师出手时，
## 屏幕上只有"站了一下"，看不出攻击发生过。这正是"攻击动画没效果"的主体。
func _draw_projectiles(cell: Vector2, origin: Vector2) -> void:
	for projectile in snapshot.get("projectiles", []):
		if not projectile is Dictionary:
			continue
		var position: Vector2 = projectile.get("position", Vector2.ZERO)
		var destination: Vector2 = projectile.get("destination", position)
		var from := origin + Vector2(position.x * cell.x, position.y * cell.y)
		var to := origin + Vector2(destination.x * cell.x, destination.y * cell.y)
		var kind := String(projectile.get("kind", "arrow"))
		var ally := String(projectile.get("team", "red")) == "red"
		if kind == "fireball":
			var radius := maxf(2.5, cell.x * 0.10)
			draw_circle(from, radius * 2.0, Color(1.0, 0.70, 0.30, 0.20))
			draw_circle(from, radius, Color(1.0, 0.84, 0.46, 0.95))
			draw_circle(from, radius * 0.48, Color(1.0, 0.98, 0.88, 1.0))
		else:
			# 箭矢要够长才看得出方向，又不能长到糊住格子。
			var length := maxf(6.0, cell.x * 0.34)
			var heading := (to - from)
			var step := heading.normalized() if heading.length() > 0.001 else Vector2.RIGHT
			var shaft := Color("f6efdc") if ally else Color("d8e4f0")
			draw_line(from - step * length, from, shaft, maxf(1.5, cell.x * 0.05))
			draw_circle(from, maxf(1.2, cell.x * 0.035), shaft)


## 命中：近战是一道斜散开的刃光，远程是一个扩散的环。
## 余晖由战斗模型按真实时间衰减（见 Expedition.HIT_LIFE），这里只负责把 ratio 画成大小与透明度。
func _draw_hits(cell: Vector2, origin: Vector2) -> void:
	var life := maxf(0.01, float(snapshot.get("hit_life", 0.26)))
	for hit in snapshot.get("hits", []):
		if not hit is Dictionary:
			continue
		var position: Vector2 = hit.get("position", Vector2.ZERO)
		var center := origin + Vector2(position.x * cell.x, position.y * cell.y)
		var ratio := clampf(float(hit.get("life", 0.0)) / life, 0.0, 1.0)
		var grow := 1.0 - ratio
		if String(hit.get("kind", "melee")) == "melee":
			var reach := cell.x * (0.14 + 0.30 * grow)
			var alpha := 0.80 * ratio
			draw_line(center + Vector2(-reach, -reach * 0.5), center + Vector2(reach, reach * 0.5),
				Color(1.0, 0.95, 0.86, alpha), maxf(1.5, cell.x * 0.06))
			draw_line(center + Vector2(-reach * 0.5, reach * 0.9), center + Vector2(reach * 0.5, -reach * 0.9),
				Color(1.0, 0.95, 0.86, alpha * 0.65), maxf(1.0, cell.x * 0.04))
		else:
			var radius := cell.x * (0.08 + 0.26 * grow)
			draw_arc(center, radius, 0.0, TAU, 24, Color(1.0, 0.86, 0.55, 0.85 * ratio),
				maxf(1.5, cell.x * 0.05))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), FLOOR)
	var cell := _cell_size()
	var origin := _map_origin()
	var board := Rect2(origin, Vector2(cell.x * float(_cols), cell.y * float(_rows)))
	# 顶部这条空带（`_grid_area().position.y` 以上）到此为止什么都不画：
	# 它是留给背景板的位置。铺底色、画格线、摆单位全都不许越过去，
	# 否则日后的背景板会和格子糊在一起，纵深就又没了。
	_draw_map(cell, origin)
	for x in range(_cols + 1):
		var px := origin.x + x * cell.x
		draw_line(Vector2(px, board.position.y), Vector2(px, board.end.y), GRID, 1.0)
	for y in range(_rows + 1):
		var py := origin.y + y * cell.y
		draw_line(Vector2(board.position.x, py), Vector2(board.end.x, py), GRID, 1.0)
	# 弹道与命中都画在单位贴图之下（贴图是子节点，天然盖在上面），
	# 但它们在格子之间飞行/爆开，玩家照样看得见 —— 这里要的是"有东西飞过去"，不是精确遮挡。
	_draw_projectiles(cell, origin)
	_draw_hits(cell, origin)
	# 血条分两步：先统一排位，再画。
	# 原因是两个人并排（甚至几乎重叠）站着时，各自头顶那条会直接盖在一起，
	# 后画的把先画的挡掉，看起来就像某个人没有血条、或者两个人的血量混成一条。
	# 排位规则：默认挂在头顶，只要和已经排好的条在横竖两个方向都撞上，就整体抬一层。
	var bar_rects: Dictionary = {}
	var placed: Array = []
	for unit in snapshot.get("units", []):
		if not unit is Dictionary or float(unit.get("hp", 0.0)) <= 0.0:
			continue
		bar_rects[_unit_key(unit)] = _place_bar(unit, cell, placed, origin)
	for unit in snapshot.get("units", []):
		if not unit is Dictionary:
			continue
		var hp := float(unit.get("hp", 0.0))
		if hp <= 0.0:
			continue
		var max_hp := maxf(1.0, float(unit.get("max_hp", 1.0)))
		var position: Vector2 = unit.get("position", Vector2.ZERO)
		var center := origin + Vector2(position.x * cell.x, position.y * cell.y)
		var bar: Rect2 = bar_rects.get(_unit_key(unit), Rect2())
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		if bar.has_area():
			# 外框比底色大一圈：压在地形上也分得清边界，叠起来之后还负责把两条隔开。
			# 首领的外框换成亮金 —— 杂兵是近黑外框，玩家一眼就能挑出那个大家伙。
			var boss := bool(unit.get("boss", false))
			draw_rect(bar.grow(1.5), BOSS_FRAME if boss else BAR_FRAME)
			draw_rect(bar, BAR_BACK)
			# 低血变红：挂着自动战斗时，玩家扫一眼就知道谁快倒了。
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)),
				bar_fill(String(unit.get("team", "red")), ratio))
			if bar.size.y >= 4.0:
				draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, maxf(1.0, bar.size.y * 0.32))),
					Color(1.0, 1.0, 1.0, 0.42))
		if _sprites.has(_unit_key(unit)):
			continue
		# 没有对应美术资源的单位退回方块，至少还能看出战场局势。
		# body_size 是显示范围（也是矩形受击尺寸），不是移动体积。
		var body: Vector2 = unit.get("body_size", Vector2(0.6, 0.6))
		var half := Vector2(maxf(0.18, body.x) * 0.5 * cell.x, maxf(0.18, body.y) * 0.5 * cell.y)
		var box := Rect2(center - half, half * 2.0)
		draw_rect(box, FALLBACK_RED if String(unit.get("team", "red")) == "red" else FALLBACK_BLUE)
		draw_rect(box, Color("3d3a33"), false, 2.0)


func _unit_key(unit: Dictionary) -> String:
	return String(unit.get("id", ""))


## 排一条血条的位置：默认挂在头顶，被占就往上抬一层。
## 最多抬四层 —— 六个单位挤在同一格也够用；抬到顶还要撞就只能叠着了。
## `origin` 缺省为零：用例只关心血条的**尺寸**（首领比杂兵宽/高），与网格偏移无关。
func _place_bar(unit: Dictionary, cell: Vector2, placed: Array, origin := Vector2.ZERO) -> Rect2:
	var position: Vector2 = unit.get("position", Vector2.ZERO)
	var center: Vector2 = origin + Vector2(position.x * cell.x, position.y * cell.y)
	# 首领的血条更宽更高：贴图放大了，头顶那条要是还按杂兵尺寸画，
	# 视觉上会像是"旁边有个小怪的血条飘在它头上"。
	var boss := bool(unit.get("boss", false))
	var width := cell.x * (1.05 if boss else 0.78)
	var bar_height := maxf(5.0, cell.y * (0.105 if boss else 0.075))
	var lift := bar_height + maxf(2.0, bar_height * 0.45)
	# 首领贴图更高，血条也得跟着抬高，否则会被自己的头挡住。
	var head := center + Vector2(-width * 0.5, -cell.y * (0.86 if boss else 0.66))
	var result := Rect2(head, Vector2(width, bar_height))
	for level in range(1, 5):
		var blocked := false
		for other in placed:
			if (other as Rect2).grow(2.0).intersects(result):
				blocked = true
				break
		if not blocked:
			break
		result.position.y = maxf(2.0, head.y - lift * float(level))
	placed.append(result)
	return result
