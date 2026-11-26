extends "res://scripts/contracts/expedition_module.gd"
## 远征模块的实现：把 Expedition（战斗模型）接到界面的准备流程上。
##
## 它是「养成的队伍」和「战斗核心」之间唯一的粘合层：
## - 地图：全部已登记关卡组成一条可继续扩展的路线；点选地标准备出征
## - 出发：拿当前编队和存档里的成员数值调 Expedition.begin()
## - 推进：由 main 每帧调用 tick()，按固定步长推进模拟
## - 结算：胜利后调 model.grant_expedition_reward()，然后自动再打一遍（挂机）
##
## 这一层不写任何战斗规则，也不改数值公式。

const Expedition = preload("res://scripts/models/expedition.gd")
const Data = preload("res://scripts/models/game_data.gd")
const Codex = preload("res://scripts/models/codex.gd")
const Names = preload("res://scripts/models/character_names.gd")

const LANDMARKS := ["outpost", "pass", "supply", "camp"]

## 结算面板停留多久再自动继续。这是挂机循环的节拍，不要按"够不够读战报"来调 ——
## 想读战报的玩家会点面板上的按钮，不想读的玩家被卡住才是真问题。
const REPEAT_DELAY := 5.0
## 战斗快照推送频率（每帧推太浪费，20Hz 足够看清楚）。
const PUSH_INTERVAL := 1.0 / 20.0

var model: RefCounted
## 这是第几队（0 = 一队，1 = 二队）。两队各有一个 provider 实例：
## 运行态（run / 关卡 / 倒计时 / 随机种子）天然彼此独立，不需要再搞一个多槽大对象。
var team := 0
## 同场的其他队伍，只用来回答"这一关是不是别人在打"。由 main 在构造完之后挂上。
var peers: Array = []
var run := Expedition.new()
var stage_index := -1
## 结算之后自动继续 —— 挂机游戏的默认行为，不等玩家点按钮：
## - 第一次打通某一关：自动进入下一关；
## - 重复通关（刷关）或打输：自动重开这一关。
## 面板上的「返回地图 / 整备旅团 / 重玩 / 下一关」依然有效，点任何一个都会立刻取消倒计时。
var auto_repeat := true
var paused := false
var playback_speed := 1.0
## 这一次结算该"进下一关"还是"重开这一关"，在 _settle 里定死，倒计时结束时照它执行。
var _settle_advance := false
## 最近一次的结算快照：倒计时要把剩余秒数补进去推给界面，不能只发一次就冻在 5。
var _last_snap: Dictionary = {}
var _countdown_shown := -1
var _push_clock := 0.0
var _repeat_clock := 0.0
var _combat_roster: Array = []
var _result_text := ""
## 玩家在"正在作战/正在结算倒计时"的时候去点别的关卡，这里记一句"为什么没换"。
## 只在被拒的那一下写，玩家做出正当动作（撤退、结算、真的换了关）就清掉。
var _blocked_hint := ""
var _seed := 1
var _run_codex_seen: Array[String] = []
var _run_codex_defeated: Array[String] = []


func _init(game_model: RefCounted, team_index := 0) -> void:
	model = game_model
	team = team_index


## 这一关现在归谁——只有"正在打或有战报在看"的队才算占用。
## 空转的队不算，否则玩家点完一关、队伍还站在地图上，那一关就永远锁着了。
func occupied_by(index: int) -> int:
	for peer in peers:
		if peer == null or peer == self:
			continue
		if int(peer.stage_index) != index:
			continue
		if peer.run.active() or float(peer._repeat_clock) > 0.0:
			return int(peer.team)
	return -1


func is_available() -> bool:
	return true


func preparation() -> Dictionary:
	var team := _team_text()
	if stage_index < 0:
		return {"stage": "尚未选择关卡", "team": team, "valid": false,
			"reason": "在地图上点一处关卡。"}
	var cleared: bool = model.expedition_cleared(Expedition.stage_id_at(stage_index))
	var payout: Dictionary = Expedition.reward_for(stage_index, not cleared)
	var region := Expedition.region_of(stage_index)
	var reward_text := "首通 %d 金币 / %d 木材" % [int(payout.gold), int(payout.wood)]
	if int(payout.metals) > 0:
		reward_text += " + %d 秘银" % int(payout.metals)
	if cleared:
		# 已经通关过：首通那一档已经领走了，这里只说"再打能给多少"，免得和结算面板打架。
		reward_text = "已通关，再战可得 %d 金币和 %d 木材" % [int(payout.gold), int(payout.wood)]
	var stage_text := "%s（%s）\n本关共 %d 波敌人\n%s" % [
		Expedition.stage_name_at(stage_index), String(Data.REGIONS[region].name),
		Expedition.wave_count(stage_index), reward_text]
	if run.active():
		return {"stage": stage_text, "team": team, "valid": false,
			"reason": _blocked_hint if not _blocked_hint.is_empty() else "远征进行中……"}
	# 上一场刚打完、倒计时还没走完时也拦住换关：那几秒里这一队仍然"占着"这一关。
	if not _blocked_hint.is_empty():
		return {"stage": stage_text, "team": team, "valid": false, "reason": _blocked_hint}
	var gate := _stage_gate(stage_index)
	if not bool(gate.ok):
		# 关卡锁着时也要把"刚才发生了什么"带上：玩家中止了一场再点下一个钉子，
		# 只看到"先通关第 1 关"会以为按钮没反应。
		var blocked := String(gate.reason)
		if not _result_text.is_empty():
			blocked = _result_text + "  " + blocked
		return {"stage": stage_text, "team": team, "valid": false, "reason": blocked}
	if _result_text.is_empty():
		return {"stage": stage_text, "team": team, "valid": not _party_ids().is_empty(),
			"reason": "确认后点「出发」。" if not _party_ids().is_empty() else "编队里没有人，请先点「编队」安排成员。"}
	return {"stage": stage_text, "team": team, "valid": not _party_ids().is_empty(),
		"reason": _result_text}


## 一关能不能打。两套门，对应两种关卡：
## - 挑战关卡（1~4）：前一关必须首通 —— 这是"一条阶梯"的形状；
## - 区域决斗（5）：**不看前一关**，只看「本区域进度满 + 追随者够」。
##
## 决斗故意不挂"前一关"这条：如果挂上，追随者在数学上就不再是约束
## （打到这里必然已首通 4 关，追随者必然 ≥ 4），那道门就是摆设。
## 不挂之后两道门都真的会咬人：把第 1 关刷四遍能凑满进度，但只有一个追随者，
## 决斗还是锁着 —— "原地刷钱刷出 Boss"这条路被堵死。
func _stage_gate(index: int) -> Dictionary:
	if index < 0 or index >= Expedition.total_stages():
		return {"ok": false, "reason": "没有这一关"}
	# 一关同时只归一队。同一帧两队结算会把首通判给先结算的那队，
	# 后结算的立刻变"重复档"，玩家会觉得第一次打凭什么打折。
	var busy := occupied_by(index)
	if busy >= 0:
		return {"ok": false, "reason": "%s正在此关作战。" % ("一队" if busy == 0 else "二队")}
	var region := Expedition.region_of(index)
	if region > int(model.state.unlocked):
		return {"ok": false, "reason": "先完成前一区域的决斗，开启「%s」。" % String(Data.REGIONS[region].name)}
	var stage := Expedition.stage_of(index)
	if stage == Data.DUEL_STAGE:
		var progress: int = model.region_progress(Expedition.region_of(index))
		if progress < Data.PROGRESS_FULL:
			return {"ok": false, "reason": "区域进度 %d/%d：把这一区域的挑战关卡多打几场。" % [
				progress, Data.PROGRESS_FULL]}
		if model.followers() < Data.DUEL_FOLLOWERS:
			return {"ok": false, "reason": "追随者 %d/%d：首次通关新的关卡才会有人加入。" % [
				model.followers(), Data.DUEL_FOLLOWERS]}
		return {"ok": true, "reason": ""}
	if stage > 1:
		var previous := Expedition.stage_id_at(index - 1)
		if not model.expedition_cleared(previous):
			return {"ok": false, "reason": "先通关%s。" % Expedition.stage_name_at(index - 1)}
	return {"ok": true, "reason": ""}


func map_presentation() -> Dictionary:
	# The route follows the complete catalogue; adding regions/stages extends it.
	var focus_index := stage_index if stage_index >= 0 else _next_playable()
	var current_region := clampi(Expedition.region_of(focus_index) if focus_index >= 0 else int(model.state.region), 0, Data.REGIONS.size() - 1)
	var entries: Array = []
	for i in Expedition.total_stages():
		var region := Expedition.region_of(i)
		var stage := Expedition.stage_of(i)
		var cleared: bool = model.expedition_cleared(Expedition.stage_id_at(i))
		var gate := _stage_gate(i)
		var busy := occupied_by(i)
		var note := String(Expedition.template_of(i).get("desc", ""))
		if cleared:
			note += "\n已通关"
		if not bool(gate.ok):
			note = String(gate.reason)
		var entry := {"id": Expedition.stage_id_at(i), "label": Expedition.stage_name_at(i),
			"route_index": i, "route_focus": i == focus_index,
			"landmark_id": Expedition.stage_id_at(i),
			"landmark_kind": "duel" if stage == Data.DUEL_STAGE else LANDMARKS[(stage-1)%LANDMARKS.size()],
			"available": not run.active() and bool(gate.ok),
			# 哪一队正在打这一关。界面只负责画，不自己拼队名。
			"busy_team": busy, "busy_label": "" if busy < 0 else ("一队" if busy == 0 else "二队"),
			"reason": note, "cleared": cleared, "duel": stage == Data.DUEL_STAGE,
			"stage": stage,
			"region_name": String(Data.REGIONS[region].name), "region_index": region,
			"region_color": Color(Data.REGIONS[region].color),
			"waves": Expedition.wave_count(i), "description": String(Expedition.template_of(i).get("desc","")),
			"terrain_name": String(Expedition.map_of(i).get("name","")),
			"reward": Expedition.reward_for(i,not cleared)}
		var enemy_visuals: Array[String]=[]
		for wave in Expedition.template_of(i).get("waves",[]):
			for enemy in wave.get("enemies",[]):
				var visual: String=Expedition.boss_visual(i) if enemy.get("boss",false) else str(Expedition.ENEMY_VISUALS.get(str(enemy.get("class_id","")),""))
				if not visual.is_empty() and not enemy_visuals.has(visual):enemy_visuals.append(visual)
		entry["enemy_visuals"]=enemy_visuals
		entry["enemy_entries"]=Codex.stage_monster_entries(i)
		entries.append(entry)
	return {"texture": null, "locations": entries,
		"selected_id": Expedition.stage_id_at(stage_index) if stage_index >= 0 else "",
		"region": current_region, "region_name": String(Data.REGIONS[current_region].name)}


func request_stage_selection() -> void:
	# 地图上的钉子才是手选入口；这个按钮负责"别让我挑，直接给下一关"。
	# 以前这里什么都不做，玩家点下去毫无反应，看起来就是个空按钮。
	var next := _next_playable()
	if next < 0:
		_emit_preparation()
		return
	request_stage(Expedition.stage_id_at(next))


## 下一关 = 按顺序第一个"已解锁且还没通关"的关卡；全通了就停在最后一关。
func _next_playable() -> int:
	var fallback := -1
	# Continue the selected chapter (or the save's chapter on first opening).
	var region := Expedition.region_of(stage_index) if stage_index>=0 else clampi(int(model.state.region), 0, Data.REGIONS.size() - 1)
	var first := Expedition.stage_index(region, 1)
	var duel_cleared: bool=model.expedition_cleared(Expedition.stage_id_at(Expedition.stage_index(region,Data.DUEL_STAGE)))
	var end:=Expedition.total_stages() if duel_cleared else first+Data.STAGES_PER_REGION
	for index in range(first, end):
		if not bool(_stage_gate(index).get("ok", false)):
			continue
		fallback = index
		if not model.expedition_cleared(Expedition.stage_id_at(index)):
			return index
	return fallback


func request_stage(id: String) -> void:
	# 只认自己关卡表里的 id。页面测试/外部会注入假地图，认不出来的 id 直接忽略，
	# 免得用真数据把别人的地图顶掉。
	var index := Expedition.index_of_id(id)
	if index < 0:
		return
	# **正在打（或正在结算倒计时）的队不许换个关卡重开。**
	# 以前这里会静默中止当前这场再切过去，于是"手滑点错一个钉子"= 这一队被拽到别的关，
	# 前面打的进度白扔。退出战斗只留两条正当出口：点这一队标签里的撤退，或关掉整个关卡界面。
	if run.active() or _repeat_clock > 0.0:
		_blocked_hint = "%s正在%s作战 —— 想换关卡，先到「%s」标签里撤退。" % [
			_team_label(), _stage_name(), _team_label()]
		_emit_map()
		_emit_preparation()
		return
	_blocked_hint = ""
	stage_index = index
	_result_text = ""
	_emit_map()
	_emit_preparation()


func request_team_selection() -> void:
	_emit_preparation()


func request_start() -> void:
	if stage_index < 0 or run.active() or _repeat_clock > 0.0:
		return
	var party := _party_ids()
	if party.is_empty():
		_emit_preparation()
		return
	var gate := _stage_gate(stage_index)
	if not bool(gate.ok):
		_result_text = String(gate.reason)
		_emit_preparation()
		return
	var errors := run.begin(stage_index, party, model.state.roster, _seed)
	_seed += 1
	if not errors.is_empty():
		_result_text = String(errors[0])
		_emit_preparation()
		return
	_result_text = ""
	paused = false
	_blocked_hint = ""
	_push_clock = 0.0
	_clear_countdown()
	_run_codex_seen.clear()
	_run_codex_defeated.clear()
	_sync_codex_events()
	activity_changed.emit(_stage_name() + " · 第 1/%d 波" % Expedition.wave_count(stage_index), "远征进行中", 0.0)
	_combat_roster = roster_line()
	model.set_expedition_party_locked(team, true)
	var opening := _decorate_snapshot(run.snapshot())
	battle_changed.emit(opening)
	# 开战之后必须重推一次地图：这一关（以及"这一队的其他关"）从此不可点。
	# 漏了这一步，界面上的钉子还亮着，玩家一点就会走进 request_stage —— 那正是
	# "一队被手滑点走"的由来。（2026-11-25 用户报的就是这个。）
	_emit_map()
	_emit_preparation()

func set_paused(value: bool) -> void:
	if paused == value:
		return
	paused = value
	if run.active():
		battle_changed.emit(_decorate_snapshot(run.snapshot()))

func toggle_pause() -> void:
	set_paused(not paused)

func set_playback_speed(speed: float) -> void:
	var clamped := 2.0 if speed >= 1.5 else 1.0
	if is_equal_approx(playback_speed, clamped):
		return
	playback_speed = clamped
	if run.active():
		battle_changed.emit(_decorate_snapshot(run.snapshot()))

func _decorate_snapshot(snap: Dictionary) -> Dictionary:
	if snap.is_empty():
		return snap
	snap["progress"] = _fraction(snap)
	snap["paused"] = paused
	snap["playback_speed"] = playback_speed
	var names := {}
	var stats: Dictionary = snap.get("unit_stats", {})
	for unit_id in stats:
		var entry: Dictionary = stats[unit_id]
		var hero_id := String(entry.get("hero_id", ""))
		if not hero_id.is_empty():
			names[String(unit_id)] = String(model.hero_of(hero_id).get("name", hero_id))
	if not names.is_empty():
		snap["ally_names"] = names
	_decorate(snap)
	return snap

## 由 main 每帧调用。
func tick(delta: float) -> void:
	if not run.active():
		if _repeat_clock > 0.0:
			_repeat_clock -= delta
			if _repeat_clock <= 0.0:
				_finish_countdown()
			else:
				_publish_countdown()
		return
	if paused:
		return
	var scaled := delta * clampf(playback_speed, 1.0, 2.0)
	run.tick(scaled)
	_sync_codex_events()
	var snap := _decorate_snapshot(run.snapshot())
	var progress := float(snap.progress)
	activity_changed.emit(_stage_name() + " · 第 %d/%d 波" % [int(snap.wave) + 1, int(snap.waves)],
		"远征进行中", progress)
	_push_clock += delta
	if _push_clock >= PUSH_INTERVAL:
		_push_clock = 0.0
		battle_changed.emit(snap)
	if not bool(snap.get("finished", false)):
		return
	_settle(snap)


## 倒计时在走的时候，只在"显示的整数"变化时补推一次 ——
## 结算面板上那行「N 秒后自动…」要真的在递减，否则玩家看到的是一个冻住的 5。
func _publish_countdown() -> void:
	if _last_snap.is_empty():
		return
	var shown := int(ceilf(_repeat_clock))
	if shown == _countdown_shown:
		return
	_countdown_shown = shown
	var settlement: Dictionary = _last_snap.get("settlement", {})
	if settlement.is_empty():
		return
	settlement["countdown"] = shown
	battle_changed.emit(_last_snap)


## 倒计时结束：首通就往下走，其余（刷关、打输、已经到最后一关）都重开这一关。
##
## "首通但下一关打不开" 也走重开：决斗没解锁时往下走会撞门，
## 与其把玩家踢回地图，不如让挂机继续在能打的那一关转。
func _finish_countdown() -> void:
	_repeat_clock = 0.0
	if not auto_repeat or stage_index < 0:
		return_to_map()
		return
	var next := stage_index + 1
	if _settle_advance and next < Expedition.total_stages() and bool(_stage_gate(next).get("ok", false)):
		settle_next()
		return
	settle_retry()


## 中止正在进行的远征：丢掉这一场、不发奖励、立刻回地图，可以直接改选别的关。
## 挂机游戏里"打一半想换关"是常态，所以不留惩罚，也不做二次确认。
func abort_run() -> bool:
	var running: bool = run.active()
	if not running and _repeat_clock <= 0.0:
		return false
	_stop()
	_blocked_hint = ""
	_result_text = "已中止上一场远征（不发奖励），可以换个关卡重新出发。"
	activity_cleared.emit()
	battle_changed.emit({})
	_emit_map()
	_emit_preparation()
	return true


## 只重置运行态，不发信号（abort / 换关两条路共用）。
func _stop() -> void:
	run = Expedition.new()
	paused = false
	_clear_countdown()
	_combat_roster.clear()
	model.set_expedition_party_locked(team, false)


## 收尾：停掉自动重复并回到地图（结算展示结束后走这里）。
func return_to_map() -> void:
	if run.active():
		return
	_stop()
	_blocked_hint = ""
	battle_changed.emit({})
	_emit_map()
	_emit_preparation()


## 清掉倒计时与上一次的结算快照。任何"离开结算面板"的路径都要经过这里，
## 否则残留的快照会在下一轮战斗里冒出来（表现为战报闪一下又消失）。
func _clear_countdown() -> void:
	_repeat_clock = 0.0
	_settle_advance = false
	_countdown_shown = -1
	_last_snap = {}


## ── 结算面板上的出口 ────────────────────────────────────────────────────────
## 面板会自己倒计时（见 _finish_countdown），但这几个按钮永远优先：
## 点下去第一件事就是取消倒计时，免得"点完还自动开一场"。
func settle_map() -> void:
	return_to_map()


## 重玩当前关。已经通关的关卡照样能打（就是"刷关"），奖励按重复挑战的折扣结算。
func settle_retry() -> void:
	if run.active():
		return
	_clear_countdown()
	if stage_index < 0:
		return_to_map()
		return
	_restart_after_settlement()


## 下一关：按顺序取"下一关"，打不了（没解锁 / 已经到底）就退回地图，
## 免得按钮点下去什么都不发生 —— 那正是玩家嘴里说的"虚假按钮"。
func settle_next() -> void:
	if run.active():
		return
	_clear_countdown()
	var next := stage_index + 1
	if next < 0 or next >= Expedition.total_stages() or not bool(_stage_gate(next).get("ok", false)):
		return_to_map()
		return
	stage_index = next
	_result_text = ""
	_emit_map()
	_emit_preparation()
	_restart_after_settlement()


func _restart_after_settlement() -> void:
	request_start()
	if not run.active():
		return_to_map()


func reset_session() -> void:
	_stop()
	stage_index = -1
	paused = false
	playback_speed = 1.0
	_result_text = ""
	_blocked_hint = ""
	activity_cleared.emit()
	battle_changed.emit({})
	_emit_map()
	_emit_preparation()


func _settle(snap: Dictionary) -> void:
	var won := String(snap.get("result", "")) == "victory"
	var seconds := float(snap.get("elapsed", 0.0))
	var region := Expedition.region_of(stage_index)
	var stage := Expedition.stage_of(stage_index)
	var stage_id := Expedition.stage_id_at(stage_index)
	# 首通判定放在发奖之前：拿到 payout 之后 grant 会把这一关写进「已通关」。
	var first: bool = won and not model.expedition_cleared(stage_id)
	var payout: Dictionary = Expedition.reward_for(stage_index, first)
	# 同归于尽也算赢（对面清空了），但要把代价带到结算文案里。
	var mutual := won and bool(snap.get("mutual", false))
	var unlocked_before := int(model.state.unlocked)
	var followers_before := int(model.followers())
	var unlock_notice := ""
	if won:
		var credited: Dictionary = model.grant_expedition_reward(int(payout.gold), int(payout.wood),
			int(payout.metals), region, stage, mutual)
		payout.merge(credited, true)
		if int(model.state.unlocked) > unlocked_before and int(model.state.unlocked) < Data.REGIONS.size():
			unlock_notice = "已解锁新章节「%s」" % String(Data.REGIONS[int(model.state.unlocked)].name)
		elif int(model.followers()) > followers_before:
			unlock_notice = "旅团追随者 +%d" % (int(model.followers()) - followers_before)
		elif first and stage_index + 1 < Expedition.total_stages() and bool(_stage_gate(stage_index + 1).get("ok", false)):
			unlock_notice = "已开启「%s」" % Expedition.stage_name_at(stage_index + 1)
		var loot := "+%d 金币 +%d 木材" % [int(payout.gold), int(payout.wood)]
		if int(payout.metals) > 0:
			loot += " +%d 秘银" % int(payout.metals)
		if int(payout.get("metals_overflow", 0)) > 0:
			loot += "（秘银已满，超出部分未入账）"
		if mutual:
			_result_text = "惨胜！双方同归于尽，这一关还是被拿下来了。%s  （%d 秒）%s" % [
				loot, int(round(seconds)),
				"  " + ("即将自动再打一轮。" if auto_repeat else "可以重玩或继续下一关。")]
		else:
			_result_text = "胜利！%s  （%d 秒，%s）%s" % [
				_stage_name(), int(round(seconds)), loot,
				"  " + ("即将自动再打一轮。" if auto_repeat else "可以重玩或继续下一关。")]
	else:
		# 输要输得明白：超时（人还在、血没打完）和全灭（被打光）该补的东西不一样。
		# 以前两种情况都写"先去居所提升等级"，玩家照着点进去也不知道点哪一栏。
		var why := String(snap.get("defeat_reason", ""))
		var advice := "先去居所提升等级，或者换一关。"
		if why == "timeout":
			advice = "时限内没打完 —— 补输出（等级 / 武器强化）比补血管用，或多带一个人。"
		elif why == "wipe":
			advice = "队伍被打光了 —— 补生命（等级 / 防具强化）或换个前排，或多带一个人。"
		_result_text = "未能通过 %s（%d 秒）。%s" % [_stage_name(), int(round(seconds)), advice]
	# 结算面板的数据：界面只负责显示，奖励口径全在这一层算完。
	var raw_stats: Dictionary = snap.get("unit_stats", {})
	var keys := raw_stats.keys()
	keys.sort()
	var unit_stats: Array[Dictionary] = []
	for key in keys:
		var entry: Dictionary = raw_stats[key].duplicate()
		var hero_id := String(entry.get("hero_id", ""))
		entry["name"] = String(model.hero_of(hero_id).get("name", hero_id))
		unit_stats.append(entry)
	var next_index := stage_index + 1
	var has_next := next_index < Expedition.total_stages() and bool(_stage_gate(next_index).get("ok", false))
	var codex_updates: Array = []
	for visual in _run_codex_defeated:
		codex_updates.append({"id": visual, "name": Names.title(visual), "kind": "defeated"})
	for visual in _run_codex_seen:
		if not _run_codex_defeated.has(visual):
			codex_updates.append({"id": visual, "name": Names.title(visual), "kind": "seen"})
	snap["settlement"] = {"won": won, "stage": _stage_name(), "stage_id": stage_id,
		"mutual": mutual, "defeat_reason": str(snap.get("defeat_reason", "")),
		"waves": int(snap.get("waves", 0)), "wave": int(snap.get("wave", 0)) + 1,
		"seconds": int(round(seconds)), "gold": int(payout.gold), "wood": int(payout.wood),
		"metals": int(payout.metals), "metals_overflow": int(payout.get("metals_overflow", 0)),
		"first_clear": first, "auto": auto_repeat,
		"unlock_notice": unlock_notice, "unit_stats": unit_stats,
		# 面板标题要写清是哪一队打下来的；两队并行时"胜利"两个字不够。
		"team": team, "team_label": _team_label(),
		# 「重玩」在已经通关的关卡上就是刷关，按钮文案要跟着变。
		"cleared_before": (not first) if won else model.expedition_cleared(stage_id),
		"duel": stage == Data.DUEL_STAGE, "rate": Data.REPEAT_RATE,
		# 「下一关」只在打赢、且下面那关真的打得开时才给。
		"has_next": won and has_next,
		"next_label": Expedition.stage_name_at(next_index) if has_next else "",
		"codex_new": codex_updates,
		# 倒计时结束后的去向：首通进下一关，其余重开这一关。界面据此写清"自动去哪"。
		"auto_next": won and first and has_next,
		"delay": REPEAT_DELAY, "countdown": int(ceilf(REPEAT_DELAY)),
		"reason": _result_text}
	_last_snap = snap
	_settle_advance = won and first and has_next
	_countdown_shown = int(ceilf(REPEAT_DELAY))
	_repeat_clock = REPEAT_DELAY if auto_repeat else 0.0
	model.set_expedition_party_locked(team, _repeat_clock > 0.0)
	activity_cleared.emit()
	battle_changed.emit(snap)
	_emit_map()
	_emit_preparation()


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
	return Expedition.stage_name_at(stage_index)


func _party_ids() -> Array:
	var party: Array = []
	for id in model.party_of(team):
		party.append(String(id))
	return party


## 战场顶部那行"这一场谁在打"。职业按本局映射取 —— 队伍里存的是槽位号，
## 拿 id 当职业会显示成"knight 打 knight"，之前踩过一次。
func roster_line() -> Array:
	var rows: Array = []
	for id in _party_ids():
		var hero: Dictionary = model.hero_of(String(id))
		if hero.is_empty():
			continue
		rows.append({"id": String(id), "name": String(hero.name), "job": String(hero.job)})
	return rows


## 给战场快照盖上"这是哪一队、谁在打"。界面只读这三个字段，不再自己查模型。
func _decorate(snap: Dictionary) -> void:
	snap["team"] = team
	snap["team_label"] = _team_label()
	snap["roster_line"] = _combat_roster.duplicate(true)


func _team_text() -> String:
	var names: Array[String] = []
	for id in _party_ids():
		# 队伍里存的是槽位号，职业要按本局的映射取（谁是哪一行每局都在变）。
		var hero: Dictionary = model.hero_of(String(id))
		if hero.is_empty():
			continue
		names.append("%s(%s)" % [String(hero.name), String(hero.job)])
	if names.is_empty():
		return "%s：无可用队伍" % _team_label()
	return "%s · 出战 %d 人：%s" % [_team_label(), names.size(), " / ".join(names)]


func _team_label() -> String:
	return "一队" if team == 0 else "二队"

func _emit_map() -> void:
	var data := map_presentation()
	map_changed.emit(data.texture, data.locations, str(data.selected_id))


func _emit_preparation() -> void:
	var data := preparation()
	preparation_changed.emit(str(data.stage), str(data.team), bool(data.valid), str(data.reason))


func _sync_codex_events() -> void:
	if model == null or not model.has_method("record_codex_encounter"):
		return
	var batch: Dictionary = run.drain_codex_events()
	var seen: Array = batch.get("seen", [])
	var defeated: Array = batch.get("defeated", [])
	if not seen.is_empty():
		for id in model.record_codex_encounter(seen):
			if not _run_codex_seen.has(id):
				_run_codex_seen.append(id)
	if not defeated.is_empty():
		for id in model.record_codex_defeat(defeated):
			if not _run_codex_defeated.has(id):
				_run_codex_defeated.append(id)
