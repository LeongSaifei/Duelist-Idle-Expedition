extends RefCounted
## 养成战斗（远征）第一版：把养成的队伍丢进 2D 战斗核心，和电脑刷出来的敌人打一场。
##
## 复用 scripts/battle_core 的战斗模拟，不复制它的规则：
## 我们只负责「从养成状态生成双方单位」「关卡数据」「结算奖励」。
##
## 已知限制：战斗核心的 definitions 以职业为键（只认四个职业），
## 所以同一战斗职业的两个角色会共用数值（例如守卫与森卫同为 tank）。
## 等核心支持按单位自定义后再修。

const Data = preload("res://scripts/models/game_data.gd")
const Sim = preload("res://scripts/battle_core/battle_sim.gd")
const Config = preload("res://scripts/battle_core/battle_config.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")

const STEP := 1.0 / 60.0
const MAX_SECONDS := 90.0

## 部署字符：1 = 红方（我方），2 = 蓝方（敌方），0 = 不可部署。
const MAP := {"id": "camp_road", "name": "营地外道", "width": 10, "height": 8,
	"deployment": ["1110000222", "1110000222", "1110000222", "1110000222",
		"1110000222", "1110000222", "1110000222", "1110000222"]}

## 关卡表：位置写死，地图简陋没关系，重点是把流程跑通。
const STAGES := [
	{"id": "road_1", "name": "林道巡逻", "desc": "两名散兵", "reward": {"gold": 60, "wood": 12},
		"enemies": [{"class_id": "warrior", "cell": [8, 2]}, {"class_id": "warrior", "cell": [8, 4]}]},
	{"id": "road_2", "name": "隘口遭遇", "desc": "带一名重甲", "reward": {"gold": 110, "wood": 22},
		"enemies": [{"class_id": "tank", "cell": [8, 3]}, {"class_id": "warrior", "cell": [8, 1]},
			{"class_id": "archer", "cell": [9, 5]}]},
	{"id": "road_3", "name": "废墟守望", "desc": "带一名法师", "reward": {"gold": 180, "wood": 36},
		"enemies": [{"class_id": "tank", "cell": [8, 3]}, {"class_id": "mage", "cell": [9, 2]},
			{"class_id": "archer", "cell": [8, 1]}, {"class_id": "warrior", "cell": [7, 4]}]}
]

var _sim: RefCounted = null
var _stage := -1
var _elapsed := 0.0
var _accum := 0.0
var _finished := false
var _result := ""
var _events: Array = []


static func stage_list() -> Array:
	var rows: Array = []
	for i in STAGES.size():
		rows.append({"index": i, "id": String(STAGES[i].id), "name": String(STAGES[i].name),
			"desc": String(STAGES[i].desc), "reward": STAGES[i].reward,
			"enemies": STAGES[i].enemies.size()})
	return rows


func begin(stage_index: int, party: Array, roster: Array, random_seed := 0) -> Array[String]:
	var errors: Array[String] = []
	if stage_index < 0 or stage_index >= STAGES.size():
		errors.append("没有这一关")
		return errors
	if party.is_empty():
		errors.append("队伍里没有人")
		return errors
	var stage: Dictionary = STAGES[stage_index]
	var definitions := _definitions(party, roster)
	errors.append_array(Config.validate_classes(definitions))
	var placements: Array = []
	var slots := [Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 3), Vector2i(1, 3)]
	for i in mini(party.size(), slots.size()):
		var hero_id := String(party[i])
		var slot: Vector2i = slots[i]
		placements.append({"id": "p%d" % i, "team": "red",
			"class_id": StatMapper.battle_class(hero_id),
			"position": Vector2(float(slot.x) + 0.5, float(slot.y) + 0.5)})
	var index := 0
	for enemy in stage.enemies:
		var cell: Array = enemy.cell
		placements.append({"id": "e%d" % index, "team": "blue", "class_id": String(enemy.class_id),
			"position": Vector2(float(cell[0]) + 0.5, float(cell[1]) + 0.5)})
		index += 1
	if not errors.is_empty():
		return errors
	var sim: RefCounted = Sim.new()
	var started: Array[String] = sim.start(MAP.duplicate(true), placements, definitions,
		{"random_seed": random_seed})
	if started.is_empty():
		_sim = sim
		_stage = stage_index
		_elapsed = 0.0
		_accum = 0.0
		_finished = false
		_result = ""
		_events.clear()
	return started


func active() -> bool:
	return _sim != null and not _finished


func tick(delta: float) -> void:
	if _sim == null or _finished:
		return
	_accum += minf(delta, 0.25)
	while _accum >= STEP and not _finished:
		_accum -= STEP
		_sim.step()
		_elapsed += STEP
		_drain()
		if _sim.get_status() == "finished" or _elapsed >= MAX_SECONDS:
			_finished = true
			var raw_result := String(_sim.get_result()) if _sim.get_status() == "finished" else ""
			_result = "victory" if raw_result == "red" else ("defeat" if raw_result == "blue" else "")
	_events = _events.slice(maxi(0, _events.size() - 8))


func _drain() -> void:
	for event in _sim.drain_events():
		var kind := String(event.get("type", event.get("kind", "")))
		if kind in ["death", "result"]:
			_events.append(event)


func snapshot() -> Dictionary:
	if _sim == null:
		return {"active": false, "stage": _stage}
	var snap: Dictionary = _sim.snapshot()
	return {"active": active(), "stage": _stage, "elapsed": _elapsed,
		"timeout": MAX_SECONDS, "finished": _finished, "result": _result,
		"units": snap.get("units", []), "projectiles": snap.get("projectiles", []),
		"map": {"width": int(MAP.width), "height": int(MAP.height)},
		"reward": STAGES[_stage].reward if _stage >= 0 else {}}


## 把队伍翻译成战斗定义：每个职业取队伍里对应的角色数值。
## 同一职业多人时后者覆盖前者，v1 的限制。
func _definitions(party: Array, roster: Array) -> Dictionary:
	var definitions := Config.classes()
	for hero_id in party:
		var member := _member(roster, String(hero_id))
		if member.is_empty():
			continue
		var class_id := StatMapper.battle_class(String(hero_id))
		definitions[class_id] = StatMapper.definition(String(hero_id), member)
	return definitions


static func _member(roster: Array, id: String) -> Dictionary:
	for member in roster:
		if String(member.get("id", "")) == id:
			return member
	return {}
