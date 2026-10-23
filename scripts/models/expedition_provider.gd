extends "res://scripts/contracts/expedition_module.gd"
## 远征模块的实现：把 Expedition（战斗模型）接到界面的准备流程上。
##
## 它是「养成的队伍」和「战斗核心」之间唯一的粘合层：
## - 地图：把 3 个关卡摆成地图上的 3 个点，点一下就选中
## - 出发：拿当前编队和存档里的成员数值调 Expedition.begin()
## - 推进：由 main 每帧调用 tick()，按固定步长推进模拟
## - 结算：胜利后调 model.grant_expedition_reward()，然后自动再打一遍（挂机）
##
## 这一层不写任何战斗规则，也不改数值公式。

const Expedition = preload("res://scripts/models/expedition.gd")
const Data = preload("res://scripts/models/game_data.gd")

## 地图上三个关卡点的归一化坐标（0..1，相对地图区域）。
const PINS := [Vector2(0.26, 0.34), Vector2(0.50, 0.62), Vector2(0.74, 0.40)]

## 胜利后停多久再自动开下一轮（也用作结算面板的停留时间）。0 表示不自动重复。
const REPEAT_DELAY := 4.0
## 战斗快照推送频率（每帧推太浪费，20Hz 足够看清楚）。
const PUSH_INTERVAL := 1.0 / 20.0

var model: RefCounted
var run := Expedition.new()
var stage_index := -1
var auto_repeat := true
var _push_clock := 0.0
var _repeat_clock := 0.0
var _result_text := ""
var _seed := 1


func _init(game_model: RefCounted) -> void:
	model = game_model


func is_available() -> bool:
	return true


func preparation() -> Dictionary:
	var team := _team_text()
	if stage_index < 0:
		return {"stage": "尚未选择关卡", "team": team, "valid": false,
			"reason": "在地图上点一处关卡。"}
	var stage: Dictionary = Expedition.STAGES[stage_index]
	var cleared: bool = model.expedition_cleared(String(stage.id))
	var payout: Dictionary = Expedition.reward_for(stage_index, not cleared)
	var reward_text := "首通奖励 %d 金币 / %d 木材 + %d 秘银" % [
		int(payout.gold), int(payout.wood), int(payout.metals)]
	if cleared:
		# 已经通关过：首通那一档已经领走了，这里只说"再打能给多少"，免得和结算面板打架。
		reward_text = "已通关 · 再战 %d 金币 / %d 木材" % [int(payout.gold), int(payout.wood)]
	var stage_text := "%s · %d 波 · %s" % [
		String(stage.name), Expedition.wave_count(stage_index), reward_text]
	if run.active():
		return {"stage": stage_text, "team": team, "valid": false, "reason": "远征进行中……"}
	if _result_text.is_empty():
		return {"stage": stage_text, "team": team, "valid": not _party_ids().is_empty(),
			"reason": "确认后点「出发」。" if not _party_ids().is_empty() else "编队里没有人，先去居所安排成员。"}
	return {"stage": stage_text, "team": team, "valid": not _party_ids().is_empty(),
		"reason": _result_text}


func map_presentation() -> Dictionary:
	var entries: Array = []
	var rows := Expedition.stage_list()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var pin: Vector2 = PINS[i] if i < PINS.size() else Vector2(0.5, 0.5)
		var entry := {"id": String(row.id), "label": String(row.name), "position": pin,
			"available": not run.active(), "reason": String(row.desc)}
		# 地图上要能一眼看出哪几关已经拿下（首通奖励没了，只剩重复档）。
		if model.expedition_cleared(String(row.id)):
			entry["reason"] = String(row.desc) + " · 已通关"
		if i == stage_index:
			entry["reason"] = String(row.desc) + " · 已选中"
		entries.append(entry)
	return {"texture": null, "locations": entries,
		"selected_id": String(Expedition.STAGES[stage_index].id) if stage_index >= 0 else ""}


func request_stage_selection() -> void:
	# 没有独立的关卡弹窗：地图上的钉子就是选择器。这里只把提示刷新一下，
	# 不重发 map_changed（否则会把任何外部注入的地图顶掉）。
	_emit_preparation()


func request_stage(id: String) -> void:
	# 只认自己关卡表里的 id。页面测试/外部会注入假地图，认不出来的 id 直接忽略，
	# 免得用真数据把别人的地图顶掉。
	for i in Expedition.STAGES.size():
		if String(Expedition.STAGES[i].id) != id:
			continue
		# 打一半直接换关：先静默丢掉当前这场（不发奖励），再切到新关。
		var interrupted: bool = run.active() or _repeat_clock > 0.0
		if interrupted:
			_stop()
			_result_text = "已中止上一场远征（不发奖励），可以换个关卡重新出发。"
			activity_cleared.emit()
			battle_changed.emit({})
		stage_index = i
		if not interrupted:
			_result_text = ""
		_emit_map()
		_emit_preparation()
		return


func request_team_selection() -> void:
	# 编队复用居所的那套流程，远征这边只负责说明去哪里改。
	var data := preparation()
	preparation_changed.emit(str(data.stage), str(data.team), bool(data.valid),
		"编队到「居所」里调整，远征沿用当前编队。")


func request_start() -> void:
	if stage_index < 0 or run.active():
		return
	var party := _party_ids()
	if party.is_empty():
		_emit_preparation()
		return
	var errors := run.begin(stage_index, party, model.state.roster, _seed)
	_seed += 1
	if not errors.is_empty():
		_result_text = String(errors[0])
		_emit_preparation()
		return
	_result_text = ""
	_push_clock = 0.0
	_repeat_clock = 0.0
	activity_changed.emit(_stage_name() + " · 第 1/%d 波" % Expedition.wave_count(stage_index), "远征进行中", 0.0)
	battle_changed.emit(run.snapshot())
	_emit_preparation()


## 由 main 每帧调用。
func tick(delta: float) -> void:
	if not run.active():
		if _repeat_clock > 0.0:
			_repeat_clock -= delta
			if _repeat_clock <= 0.0:
				if auto_repeat and stage_index >= 0:
					request_start()
				else:
					return_to_map()
		return
	run.tick(delta)
	var snap := run.snapshot()
	var progress := _fraction(snap)
	snap["progress"] = progress
	activity_changed.emit(_stage_name() + " · 第 %d/%d 波" % [int(snap.wave) + 1, int(snap.waves)],
		"远征进行中", progress)
	_push_clock += delta
	if _push_clock >= PUSH_INTERVAL:
		_push_clock = 0.0
		battle_changed.emit(snap)
	if not bool(snap.get("finished", false)):
		return
	_settle(snap)


## 中止正在进行的远征：丢掉这一场、不发奖励、立刻回地图，可以直接改选别的关。
## 挂机游戏里"打一半想换关"是常态，所以不留惩罚，也不做二次确认。
func abort_run() -> bool:
	var running: bool = run.active()
	if not running and _repeat_clock <= 0.0:
		return false
	_stop()
	_result_text = "已中止上一场远征（不发奖励），可以换个关卡重新出发。"
	activity_cleared.emit()
	battle_changed.emit({})
	_emit_map()
	_emit_preparation()
	return running


## 只重置运行态，不发信号（abort / 换关两条路共用）。
func _stop() -> void:
	run = Expedition.new()
	_repeat_clock = 0.0


## 收尾：停掉自动重复并回到地图（结算展示结束后走这里）。
func return_to_map() -> void:
	_repeat_clock = 0.0
	battle_changed.emit({})


func reset_session() -> void:
	run = Expedition.new()
	stage_index = -1
	_result_text = ""
	_repeat_clock = 0.0
	activity_cleared.emit()
	battle_changed.emit({})
	_emit_map()
	_emit_preparation()


func _settle(snap: Dictionary) -> void:
	var won := String(snap.get("result", "")) == "victory"
	var seconds := float(snap.get("elapsed", 0.0))
	var stage_id := String(snap.get("stage_id", ""))
	# 首通判定放在发奖之前：拿到 payout 之后 grant 会把这一关写进「已通关」。
	var first: bool = won and not model.expedition_cleared(stage_id)
	var payout: Dictionary = Expedition.reward_for(stage_index, first)
	if won:
		model.grant_expedition_reward(int(payout.gold), int(payout.wood),
			int(payout.metals), stage_id)
		var loot := "+%d 金币 +%d 木材" % [int(payout.gold), int(payout.wood)]
		if int(payout.metals) > 0:
			loot += " +%d 秘银" % int(payout.metals)
		_result_text = "胜利！%s  （%d 秒，%s）%s" % [
			_stage_name(), int(round(seconds)), loot,
			"  即将自动再打一轮。" if auto_repeat else ""]
	else:
		_result_text = "未能通过 %s（%d 秒）。先去居所提升等级，或者换一关。" % [
			_stage_name(), int(round(seconds))]
	# 结算面板的数据：界面只负责显示，奖励口径全在这一层算完。
	snap["settlement"] = {"won": won, "stage": _stage_name(), "stage_id": stage_id,
		"waves": int(snap.get("waves", 0)), "wave": int(snap.get("wave", 0)) + 1,
		"seconds": int(round(seconds)), "gold": int(payout.gold), "wood": int(payout.wood),
		"metals": int(payout.metals), "first_clear": first, "auto": auto_repeat,
		"rate": Expedition.REPEAT_RATE,
		"delay": REPEAT_DELAY, "reason": _result_text}
	activity_cleared.emit()
	battle_changed.emit(snap)
	_emit_preparation()
	# 不论胜负都留一点时间看结算：赢就自动下一轮，输就退回地图让人去养成。
	_repeat_clock = REPEAT_DELAY


## 整关进度 0..1：已完成的波 + 本波在单波时限内走了多少。
func _fraction(snap: Dictionary) -> float:
	if bool(snap.get("finished", false)):
		return 1.0
	var waves := maxi(1, int(snap.get("waves", 1)))
	var wave := clampi(int(snap.get("wave", 0)), 0, waves - 1)
	var limit := maxf(1.0, float(snap.get("wave_seconds", 1.0)))
	var within := clampf(float(snap.get("wave_elapsed", 0.0)) / limit, 0.0, 0.99)
	return clampf((float(wave) + within) / float(waves), 0.0, 1.0)


func _stage_name() -> String:
	if stage_index < 0:
		return "远征"
	return String(Expedition.STAGES[stage_index].name)


func _party_ids() -> Array:
	var party: Array = []
	for id in model.state.party:
		party.append(String(id))
	return party


func _team_text() -> String:
	var names: Array[String] = []
	for id in _party_ids():
		var hero: Dictionary = Data.hero(String(id))
		if hero.is_empty():
			continue
		names.append("%s(%s)" % [String(hero.name), String(hero.job)])
	if names.is_empty():
		return "尚未选择队伍"
	return "出战 %d 人：%s" % [names.size(), " / ".join(names)]


func _emit_map() -> void:
	var data := map_presentation()
	map_changed.emit(data.texture, data.locations, str(data.selected_id))


func _emit_preparation() -> void:
	var data := preparation()
	preparation_changed.emit(str(data.stage), str(data.team), bool(data.valid), str(data.reason))
