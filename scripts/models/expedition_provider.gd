extends "res://scripts/contracts/expedition_module.gd"
## 远征模块的实现：把 Expedition（战斗模型）接到界面的准备流程上。
##
## 它是「养成的队伍」和「战斗核心」之间唯一的粘合层：
## - 地图：把 3 个关卡摆成地图上的 3 个点，点一下就选中
## - 出发：拿当前编队和存档里的成员数值调 Expedition.begin()
## - 推进：由 main 每帧调用 tick()，按固定步长推进模拟
## - 结算：胜利后调 model.grant_expedition_reward()，然后自动接着刷
##
## ── 并发挂机（多开）──────────────────────────────────────────────────────────
## 一个"挂机位"就是一支队伍守着一关反复刷。位子数量由旅团人数决定
## （见 `Data.idle_slots`）：每 2 名成员多开一个，所以多练角色是有回报的。
##
## 三条硬约束，都是"玩家能一眼看懂"的那种：
## 1. **一个成员不能同时出现在两个挂机里** —— 想多开就得练人，不能拆一个人当两队用；
## 2. 每个位子各自过派遣槽位与费用预算，人多不等于自动多开得起来；
## 3. 位子之间**互不干扰**：各有一份 Expedition 实例，1 号位换关不会把 2 号位的仗打掉。
##
## ── 刷关的默认行为 ─────────────────────────────────────────────────────────
## 打完一场**默认继续刷同一关**，只有「这一关是第一次通过」才默认推进到下一关。
## 以前是反过来的（默认推进、自动重复还是关着的），结果挂机刷材料必须每 45 秒回来点一次，
## "挂机"名不副实。现在点一次「出发」就等于接管了这个位子：赢、输都自己接着打。
##
## 这一层不写任何战斗规则，也不改数值公式。

const Expedition = preload("res://scripts/models/expedition.gd")
const Squad = preload("res://scripts/models/idle_squad.gd")
const Data = preload("res://scripts/models/game_data.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")

## 地图上五个关卡点的归一化坐标（0..1，相对地图区域）。
## 一张地图 = 一个区域，所以钉子只有 5 个；跨区域靠主界面的地图切换，不靠一张图上摆 15 个点。
const PINS := [Vector2(0.22, 0.62), Vector2(0.38, 0.38), Vector2(0.55, 0.58),
	Vector2(0.72, 0.34), Vector2(0.86, 0.56)]

## 一场打完停多久再自动开下一场（也用作结算面板的停留时间）。
## 4 秒：够读完"赢了/输了 + 掉了多少"，又短到不打断挂机的连续性。
const REPEAT_DELAY := 4.0
## 战斗快照推送频率（每帧推太浪费，20Hz 足够看清楚）。
const PUSH_INTERVAL := 1.0 / 20.0
## 标签栏刷新频率。波次号每几秒才变一次，没必要每帧重建按钮。
const TAB_INTERVAL := 0.25

var model: RefCounted
## 所有挂机位。数量随旅团人数变化（招到人立刻多一个空位）。
var _squads: Array = []
## 当前"摊在屏幕上"的那个位子。其余位子在后台照常推进，只是不渲染。
var _active := 0
var _push_clock := 0.0
var _tab_clock := 0.0
var _seed := 1
## 新建挂机位的默认自动开关。真正的开关在每个位子上（`squad.auto`），
## 这个值只是"新位子出生时该是什么样"。
var _auto_default := true
## 编队分配与标签栏的签名：签名没变就跳过重算 / 不重建按钮。
var _assign_signature := ""
var _tab_signature := ""
## 上一帧推给界面的是不是"空面板"（回地图）。空闲时靠它避免 20Hz 重复推送。
var _panel_empty := true


func _init(game_model: RefCounted) -> void:
	model = game_model
	_ensure_squads()


## ── 对外暴露的两个"当前位子"别名 ───────────────────────────────────────────
## 单挂机时代的调用方（测试、旧代码）认的是 `provider.run` 与 `provider.stage_index`。
## 多开之后它们依然成立，含义是"屏幕上这个位子"，不用把所有调用点都改一遍。
var run: RefCounted:
	get:
		return _active_squad().run

var stage_index: int:
	get:
		return _active_squad().stage_index
	set(value):
		_active_squad().stage_index = value

## 打完是否自动继续。读的是当前位子，写的时候**所有位子一起改** ——
## 界面上它是"挂机开关"这一个概念，没有"1 号位自动、2 号位手动"这种状态。
var auto_repeat: bool:
	get:
		return _active_squad().auto
	set(value):
		_auto_default = value
		for squad in _squads:
			squad.auto = value


func is_available() -> bool:
	return true


## 现在有几个挂机位。
func squad_count() -> int:
	_sync()
	return _squads.size()


## 当前正在显示的位子下标。
func active_index() -> int:
	_sync()
	return _active


## 切标签：只换"看哪一个"，不动任何一个位子的战斗。
func select_squad(value: int) -> void:
	_sync()
	if value < 0 or value >= _squads.size() or value == _active:
		return
	_active = value
	_push_clock = 0.0
	_emit_map()
	_emit_preparation()
	_emit_active_battle(true)
	_emit_tabs(true)


## 标签栏数据。界面只负责画，不做任何判断。
func squads() -> Array:
	_sync()
	var rows: Array = []
	for squad in _squads:
		rows.append(_squad_row(squad))
	return rows


## ── 准备面板 ────────────────────────────────────────────────────────────────
func preparation() -> Dictionary:
	_sync()
	var squad = _active_squad()
	var team := _team_text(squad)
	if squad.stage_index < 0:
		return {"stage": "尚未选择关卡", "team": team, "valid": false,
			"reason": "在地图上点一处关卡。"}
	var cleared: bool = model.expedition_cleared(Expedition.stage_id_at(squad.stage_index))
	var payout: Dictionary = Expedition.reward_for(squad.stage_index, not cleared)
	var region := Expedition.region_of(squad.stage_index)
	var stage := Expedition.stage_of(squad.stage_index)
	var reward_text := "首通 %d 金币 / %d 木材" % [int(payout.gold), int(payout.wood)]
	if int(payout.metals) > 0:
		reward_text += " + %d 秘银" % int(payout.metals)
	if cleared:
		# 已经通关过：首通那一档已经领走了，这里只说"再打能给多少"，免得和结算面板打架。
		reward_text = "已通关 · 再战 %d 金币 / %d 木材" % [int(payout.gold), int(payout.wood)]
	var stage_text := "%s · 第 %d 关 %s · %d 波 · %s" % [
		String(Data.REGIONS[region].name), stage, Expedition.stage_name_at(squad.stage_index),
		Expedition.wave_count(squad.stage_index), reward_text]
	if squad.run.active():
		return {"stage": stage_text, "team": team, "valid": false, "reason": "远征进行中……"}
	var gate := _stage_gate(squad.stage_index)
	if not bool(gate.ok):
		# 关卡锁着时也要把"刚才发生了什么"带上：玩家中止了一场再点下一个钉子，
		# 只看到"先通关第 1 关"会以为按钮没反应。
		var blocked := String(gate.reason)
		if not squad.result_text.is_empty():
			blocked = squad.result_text + "  " + blocked
		return {"stage": stage_text, "team": team, "valid": false, "reason": blocked}
	if not squad.result_text.is_empty():
		return {"stage": stage_text, "team": team, "valid": not squad.party.is_empty(),
			"reason": squad.result_text}
	var ready := "编队里没有人，先去旅团安排成员。"
	if not squad.party.is_empty():
		ready = "确认后点「出发」：这个位子会一直刷这一关，首通才自动推进。" + _slot_hint()
	return {"stage": stage_text, "team": team, "valid": not squad.party.is_empty(),
		"reason": ready}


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
			return {"ok": false, "reason": "先通关第 %d 关「%s」。" % [
				stage - 1, Expedition.stage_name_at(index - 1)]}
	return {"ok": true, "reason": ""}


func map_presentation() -> Dictionary:
	_sync()
	# 一张地图 = 一个区域：只摆当前区域的 5 关。
	var region := clampi(int(model.state.region), 0, Data.REGIONS.size() - 1)
	var squad = _active_squad()
	var entries: Array = []
	var first_index := Expedition.stage_index(region, 1)
	for offset in Data.STAGES_PER_REGION:
		var i := first_index + offset
		var stage := Expedition.stage_of(i)
		var pin: Vector2 = PINS[offset] if offset < PINS.size() else Vector2(0.5, 0.5)
		var cleared: bool = model.expedition_cleared(Expedition.stage_id_at(i))
		var gate := _stage_gate(i)
		var note := String(Expedition.template_of(i).get("desc", ""))
		if cleared:
			note += " · 已通关"
		if not bool(gate.ok):
			note = String(gate.reason)
		# 别的位子正守在哪一关：一眼看出"这块地已经有人在了"，不用点进去试。
		var idlers := _idlers_on(i)
		if idlers > 0:
			note += " · %d 处挂机中" % idlers
		var entry := {"id": Expedition.stage_id_at(i), "label": Expedition.stage_name_at(i),
			"position": pin, "available": not squad.run.active() and bool(gate.ok),
			"reason": note, "cleared": cleared, "duel": stage == Data.DUEL_STAGE,
			"stage": stage}
		if i == squad.stage_index:
			entry["reason"] = note + " · 已选中"
		entries.append(entry)
	return {"texture": null, "locations": entries,
		"selected_id": Expedition.stage_id_at(squad.stage_index) if squad.stage_index >= 0 else "",
		"region": region, "region_name": String(Data.REGIONS[region].name)}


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
	for index in Expedition.total_stages():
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
	_sync()
	var squad = _active_squad()
	# 打一半直接换关：先静默丢掉当前这场（不发奖励），再切到新关。
	# 注意只中止**这个位子**，后台那几个位子照常打。
	var interrupted: bool = squad.run.active()
	if interrupted:
		squad.reset_run()
		squad.result_text = "已中止上一场远征（不发奖励），可以换个关卡重新出发。"
		_clear_panel()
	squad.stage_index = index
	# 还没选过关的位子跟着走：一次点钉子，把几个挂机都指到同一关，
	# 剩下的按需在各个标签里单独改（想分头刷不同关时再点一次）。
	for other in _squads:
		if other != squad and other.stage_index < 0 and not other.run.active():
			other.stage_index = index
	# 换了关就取消"刚才那场首通带来的自动推进"，否则下一次自动开打会跳到你没选的那一关。
	squad.repeat_clock = 0.0
	squad.pending_next = -1
	squad.last = {}
	if not interrupted:
		squad.result_text = ""
	_emit_map()
	_emit_preparation()
	_emit_tabs(true)


func request_team_selection() -> void:
	# 编队复用旅团那一套流程，远征这边只负责把话说准。
	# 界面层会把玩家直接切到旅团页，所以这句话必须写"已经切过去了"；
	# 以前写的是「到居所里调整」——居所这个页名早就不存在了。
	var data := preparation()
	var which := "1 号位" if _active == 0 else "%d 号位" % (_active + 1)
	preparation_changed.emit(str(data.stage), str(data.team), bool(data.valid),
		"编队沿用旅团的出阵名单（%s 就用这一队），已切到旅团页；调好回来点「出发」即可。" % which)


func request_start() -> void:
	_sync()
	var squad = _active_squad()
	if squad.stage_index < 0 or squad.run.active():
		return
	if squad.party.is_empty():
		_emit_preparation()
		return
	var gate := _stage_gate(squad.stage_index)
	if not bool(gate.ok):
		squad.result_text = String(gate.reason)
		_emit_preparation()
		return
	# 「出发」= 接管这个位子：从这一场起，赢输都自己接着打。
	squad.auto = true
	_auto_default = true
	if not _start(squad):
		_emit_preparation()
		return
	_push_clock = 0.0
	_emit_active_battle()
	_emit_preparation()
	_emit_tabs(true)


## 真正开一场。返回 false 时 `squad.result_text` 里已经写好原因。
func _start(squad) -> bool:
	if squad.run.active():
		return false
	if squad.stage_index < 0 or squad.party.is_empty():
		squad.result_text = "编队里没有人，先去旅团安排成员。"
		return false
	var gate := _stage_gate(squad.stage_index)
	if not bool(gate.ok):
		squad.result_text = String(gate.reason)
		return false
	squad.seed = _seed
	_seed += 1
	var errors: Array = squad.run.begin(squad.stage_index, squad.party, model.state.roster,
		squad.seed, int(model.state.get("armor_gear", 0)))
	if not errors.is_empty():
		squad.result_text = String(errors[0])
		return false
	squad.result_text = ""
	squad.repeat_clock = 0.0
	squad.last = {}
	return true


## 由 main 每帧调用。**所有**位子都在这里推进，只有当前位子往界面上推画面。
func tick(delta: float) -> void:
	_sync()
	for squad in _squads:
		_tick_squad(squad, delta)
	_push_clock += delta
	if _push_clock >= PUSH_INTERVAL:
		_push_clock = 0.0
		_emit_active_battle()
	_tab_clock += delta
	if _tab_clock >= TAB_INTERVAL:
		_tab_clock = 0.0
		_emit_tabs()


func _tick_squad(squad, delta: float) -> void:
	if squad.run.active():
		squad.run.tick(delta)
		var snap: Dictionary = squad.run.snapshot()
		if not bool(snap.get("finished", false)):
			return
		_settle(squad, snap)
		return
	if squad.repeat_clock <= 0.0:
		return
	if not squad.auto:
		return
	squad.repeat_clock -= delta
	if squad.repeat_clock > 0.0:
		return
	squad.repeat_clock = 0.0
	# 首通那一场把 pending_next 填成了下一关；其余情况（重复刷 / 打输）就是 -1，原地再来。
	if squad.pending_next >= 0 and bool(_stage_gate(squad.pending_next).get("ok", false)):
		squad.stage_index = squad.pending_next
	squad.pending_next = -1
	_start(squad)
	if squad == _active_squad():
		_push_clock = 0.0
		_emit_map()
		_emit_preparation()


## 中止正在进行的远征：丢掉这一场、不发奖励、立刻回地图，可以直接改选别的关。
## 挂机游戏里"打一半想换关"是常态，所以不留惩罚，也不做二次确认。
func abort_run() -> bool:
	_sync()
	var squad = _active_squad()
	var running: bool = squad.run.active()
	if not running and squad.repeat_clock <= 0.0 and squad.last.is_empty():
		return false
	squad.reset_run()
	# 玩家亲手按了"返回地图"，就是不想再连打了：停掉这个位子的自动开关，
	# 免得 4 秒后它自己又开起来 —— 那正是"按钮点了没用"的观感。
	squad.auto = false
	squad.result_text = "已中止上一场远征（不发奖励），可以换个关卡重新出发。"
	_clear_panel()
	_emit_map()
	_emit_preparation()
	_emit_tabs(true)
	return running


## 收尾：停掉自动重复并回到地图（结算展示结束后走这里）。
func return_to_map() -> void:
	var squad = _active_squad()
	squad.repeat_clock = 0.0
	_clear_panel()


## ── 结算面板上的三个按钮 ────────────────────────────────────────────────────
## 结算面板停在这里等玩家选：挂机中它是"战后小憩"，到点自己接着打；
## 玩家一旦点了按钮，就以他点的为准。
func settle_map() -> void:
	# 「返回地图」= 暂停这个位子。挂机中按它，就等于把自动开关关掉。
	var squad = _active_squad()
	squad.repeat_clock = 0.0
	squad.auto = false
	squad.pending_next = -1
	squad.last = {}
	squad.result_text = "挂机已暂停。点「出发」继续刷这一关。"
	_clear_panel()
	_emit_map()
	_emit_preparation()
	_emit_tabs(true)


## 重玩当前关。已经通关的关卡照样能打（就是"刷关"），奖励按重复挑战的折扣结算。
func settle_retry() -> void:
	_sync()
	var squad = _active_squad()
	squad.reset_run()
	if squad.stage_index < 0:
		_clear_panel()
		return
	squad.auto = true
	_start(squad)
	_push_clock = 0.0
	_emit_active_battle()
	_emit_preparation()
	_emit_tabs(true)


## 下一关：按顺序取"下一关"，打不了（没解锁 / 已经到底）就退回地图，
## 免得按钮点下去什么都不发生 —— 那正是玩家嘴里说的"虚假按钮"。
func settle_next() -> void:
	_sync()
	var squad = _active_squad()
	var next: int = squad.stage_index + 1
	squad.reset_run()
	if next < 0 or next >= Expedition.total_stages() or not bool(_stage_gate(next).get("ok", false)):
		_clear_panel()
		_emit_map()
		_emit_preparation()
		return
	squad.stage_index = next
	squad.auto = true
	squad.result_text = ""
	_start(squad)
	_push_clock = 0.0
	_emit_map()
	_emit_preparation()
	_emit_active_battle()
	_emit_tabs(true)


func reset_session() -> void:
	_squads.clear()
	_active = 0
	_assign_signature = ""
	_tab_signature = ""
	_ensure_squads()
	_clear_panel()
	_emit_map()
	_emit_preparation()
	_emit_tabs(true)


## ── 结算 ────────────────────────────────────────────────────────────────────
## 一场打完：发奖、判定"要不要往前走"、然后交给结算面板。
##
## **刷关默认行为就写在这里**：`pending_next` 只在「赢了 AND 这一关是首通 AND 下一关打得开」
## 时才被填上，其余一律 -1（原地继续刷）。所以挂机刷材料的日常是
## "点一次出发，之后它自己一直刷这一关"，而不是每场都要玩家点一次"下一关"。
func _settle(squad, snap: Dictionary) -> void:
	var won := String(snap.get("result", "")) == "victory"
	var seconds := float(snap.get("elapsed", 0.0))
	var region := Expedition.region_of(squad.stage_index)
	var stage := Expedition.stage_of(squad.stage_index)
	var stage_id := Expedition.stage_id_at(squad.stage_index)
	# 首通判定放在发奖之前：拿到 payout 之后 grant 会把这一关写进「已通关」。
	var first: bool = won and not model.expedition_cleared(stage_id)
	var payout: Dictionary = Expedition.reward_for(squad.stage_index, first)
	# 同归于尽也算赢（对面清空了），但要把代价带到结算文案里。
	var mutual := won and bool(snap.get("mutual", false))
	if won:
		squad.wins += 1
		model.grant_expedition_reward(int(payout.gold), int(payout.wood),
			int(payout.metals), region, stage, mutual)
		var loot := "+%d 金币 +%d 木材" % [int(payout.gold), int(payout.wood)]
		if int(payout.metals) > 0:
			loot += " +%d 秘银" % int(payout.metals)
		if mutual:
			squad.result_text = "惨胜！双方同归于尽，这一关还是被拿下来了。%s  （%d 秒）" % [
				loot, int(round(seconds))]
		else:
			squad.result_text = "胜利！%s  （%d 秒，%s）" % [
				_stage_name_of(squad), int(round(seconds)), loot]
	else:
		squad.losses += 1
		# 输要输得明白：超时（人还在、血没打完）和全灭（被打光）该补的东西不一样。
		# 以前两种情况都写"先去居所提升等级"，玩家照着点进去也不知道点哪一栏。
		var why := String(snap.get("defeat_reason", ""))
		var advice := "先去旅团提升等级，或者换一关。"
		if why == "timeout":
			advice = "时限内没打完 —— 补输出（等级 / 武器强化）比补血管用，或多带一个人。"
		elif why == "wipe":
			advice = "队伍被打光了 —— 补生命（等级 / 防具强化）或换个前排，或多带一个人。"
		squad.result_text = "未能通过 %s（%d 秒）。%s" % [
			_stage_name_of(squad), int(round(seconds)), advice]
	# 默认继续的落点：首通往前走，其余原地刷。
	var advance := -1
	if won and first:
		var candidate: int = squad.stage_index + 1
		if candidate < Expedition.total_stages() and bool(_stage_gate(candidate).get("ok", false)):
			advance = candidate
	squad.pending_next = advance
	squad.repeat_clock = REPEAT_DELAY if squad.auto else 0.0
	var next_index: int = squad.stage_index + 1
	var has_next: bool = next_index < Expedition.total_stages() \
		and bool(_stage_gate(next_index).get("ok", false))
	snap["progress"] = 1.0
	snap["settlement"] = {"won": won, "stage": _stage_name_of(squad), "stage_id": stage_id,
		"mutual": mutual, "idle": squad.index + 1,
		"waves": int(snap.get("waves", 0)), "wave": int(snap.get("wave", 0)) + 1,
		"seconds": int(round(seconds)), "gold": int(payout.gold), "wood": int(payout.wood),
		"metals": int(payout.metals), "first_clear": first, "auto": squad.auto,
		# 「重玩」在已经通关的关卡上就是刷关，按钮文案要跟着变。
		"cleared_before": (not first) if won else model.expedition_cleared(stage_id),
		"duel": stage == Data.DUEL_STAGE, "rate": Data.REPEAT_RATE,
		# 打完这一场之后会自动去干的那件事：继续刷同一关 / 推进到下一关 / 停在这里。
		"advance": advance >= 0,
		"advance_label": Expedition.stage_name_at(advance) if advance >= 0 else "",
		# 「下一关」只在打赢、且下面那关真的打得开时才给。
		"has_next": won and has_next,
		"next_label": Expedition.stage_name_at(next_index) if has_next else "",
		"delay": int(ceil(squad.repeat_clock)), "reason": squad.result_text}
	squad.last = snap
	if squad == _active_squad():
		_emit_active_battle()
		activity_changed.emit("%s · 挂机 %d · 战后小憩" % [_stage_name_of(squad), squad.index + 1],
			"远征进行中", 1.0)
		_emit_map()
		_emit_preparation()
	_emit_tabs(true)


## ── 位子的创建与编队 ────────────────────────────────────────────────────────
func _active_squad():
	return _squads[clampi(_active, 0, _squads.size() - 1)]


## 人数变了就补位 / 收位，并在需要时重排编队。
## 每帧都会被调（tick 的第一行），所以这里只做常数级的工作，
## 真正花钱的那部分（战力排序）由 `_assign_signature` 挡住。
func _sync() -> void:
	_ensure_squads()
	var signature := _roster_signature()
	if signature == _assign_signature:
		return
	_assign_signature = signature
	_assign_parties()


## 已经有人选过的关卡（取编号最小的那个）。新开出来的位子跟它走，
## 所以"选一次关、开 N 个挂机"只点一次钉子；想分头刷再逐个改。
func _first_chosen_stage() -> int:
	for squad in _squads:
		if squad.stage_index >= 0:
			return squad.stage_index
	return -1


func _ensure_squads() -> void:
	if model == null:
		return
	var count: int = model.idle_slots()
	while _squads.size() < count:
		var squad = Squad.new()
		squad.index = _squads.size()
		squad.auto = _auto_default
		# 新位子不自己挑关：先沿用"已经有人选过的那个"，都没有就留空等玩家点钉子。
		# 之所以不自动挑最前沿：新号一进来就被塞进一场仗，玩家会以为游戏替他做了决定。
		squad.stage_index = _first_chosen_stage()
		_squads.append(squad)
		_assign_signature = ""
	while _squads.size() > count:
		_squads.pop_back()
		_assign_signature = ""
	_active = clampi(_active, 0, _squads.size() - 1)


## 编队分配。规则只有两条，但必须同时成立：
## 1. 1 号位永远跟着**旅团页的出征名单**（`state.party`）—— 那边选谁，这边就是谁；
## 2. 其余位子按战力从高到低挑**还没被占用的**成员，各过各的费用预算。
## 所以"一个成员不能同时出现在两个挂机里"是结构上保证的，不是靠界面拦。
func _assign_parties() -> void:
	if _squads.is_empty():
		return
	var used := {}
	var lead = _squads[0]
	if lead.run.active():
		for id in lead.party:
			used[String(id)] = true
	else:
		var clean: Array = []
		for id in model.state.party:
			var key := String(id)
			if _in_roster(key) and not used.has(key):
				clean.append(key)
				used[key] = true
		lead.party = clean
	for i in range(1, _squads.size()):
		var squad = _squads[i]
		if squad.run.active():
			for id in squad.party:
				used[String(id)] = true
			continue
		squad.party = _auto_party(used)


## 按战力挑一队人：人数不超派遣槽位、费用不超预算、跳过已被占用的成员。
func _auto_party(used: Dictionary) -> Array:
	var picks: Array = []
	var cap: int = model.party_cap()
	var budget: int = model.party_budget()
	var spent := 0
	for row in _ranked_members():
		if picks.size() >= cap:
			break
		var id := String(row.id)
		if used.has(id):
			continue
		var cost := int(row.cost)
		# 预算装不下就跳过这个人，继续看下一个更便宜的 —— 直接 break 会让
		# 一队人被一个天才成员堵死（他一个人就吃掉全部预算）。
		if spent + cost > budget:
			continue
		picks.append(id)
		spent += cost
		used[id] = true
	return picks


func _ranked_members() -> Array:
	var rows: Array = []
	var armor := int(model.state.get("armor_gear", 0))
	for member in model.state.roster:
		var id := String(member.get("id", ""))
		if id.is_empty():
			continue
		rows.append({"id": id, "cost": Data.member_cost(member),
			"power": StatMapper.power(id, member, armor)})
	rows.sort_custom(_stronger_first)
	return rows


static func _stronger_first(a: Dictionary, b: Dictionary) -> bool:
	if int(a.power) == int(b.power):
		return String(a.id) < String(b.id)
	return int(a.power) > int(b.power)


func _roster_signature() -> String:
	var parts: Array[String] = [str(model.state.party), str(model.party_cap()),
		str(model.party_budget()), str(model.idle_slots())]
	for member in model.state.roster:
		parts.append("%s:%d:%d" % [String(member.get("id", "")), int(member.get("level", 1)),
			int(member.get("gear", 0))])
	return "|".join(parts)


func _in_roster(id: String) -> bool:
	for member in model.state.roster:
		if String(member.get("id", "")) == id:
			return true
	return false


func _team_of(id: String) -> Dictionary:
	for member in model.state.roster:
		if String(member.get("id", "")) == id:
			return member
	return {}


## ── 界面数据 ────────────────────────────────────────────────────────────────
func _squad_row(squad) -> Dictionary:
	var stage_text := "未选关"
	if squad.stage_index >= 0:
		stage_text = "%s · 第 %d 关" % [
			String(Data.REGIONS[Expedition.region_of(squad.stage_index)].name),
			Expedition.stage_of(squad.stage_index)]
	var state_text := "空闲"
	if squad.run.active():
		var snap: Dictionary = squad.run.snapshot()
		state_text = "打第 %d/%d 波" % [int(snap.get("wave", 0)) + 1,
			maxi(1, int(snap.get("waves", 1)))]
	elif squad.repeat_clock > 0.0:
		state_text = "%d 秒后继续" % int(ceil(squad.repeat_clock))
	elif not squad.auto:
		state_text = "已暂停"
	return {"index": squad.index, "title": "挂机 %d" % (squad.index + 1),
		"stage": stage_text, "state": state_text, "busy": squad.run.active(),
		"auto": squad.auto, "active": squad.index == _active,
		"members": _names_of(squad.party), "ids": squad.party.duplicate(),
		"wins": squad.wins, "losses": squad.losses}


func _names_of(ids: Array) -> String:
	var names: Array[String] = []
	for id in ids:
		var hero: Dictionary = model.hero_of(String(id))
		if hero.is_empty():
			continue
		names.append(String(hero.name))
	return " / ".join(names)


func _idlers_on(index: int) -> int:
	var count := 0
	for squad in _squads:
		if squad.stage_index == index and (squad.run.active() or squad.repeat_clock > 0.0):
			count += 1
	return count


## 槽位说明：这是玩家唯一需要知道的规则，所以直接写在准备面板上。
func _slot_hint() -> String:
	var slots: int = _squads.size()
	var size: int = model.state.roster.size()
	var gap: int = Data.next_idle_slot_gap(size)
	var tail := ""
	if gap > 0:
		tail = "；再招 %d 人可开第 %d 个挂机" % [gap, slots + 1]
	return "  当前 %d 个挂机位（%d 人，每 %d 人一档%s）。" % [
		slots, size, Data.IDLE_MEMBERS_PER_SLOT, tail]


## 一帧战场快照：正在打就推实时帧，否则推"刚才那场的结算"，都没有就是空（回地图）。
func _panel_snapshot(squad) -> Dictionary:
	if squad.run.active():
		var live: Dictionary = squad.run.snapshot()
		live["progress"] = _fraction(live)
		live["squad"] = squad.index + 1
		return live
	if squad.last.is_empty():
		return {}
	var snap: Dictionary = squad.last.duplicate(true)
	var settlement: Dictionary = snap.get("settlement", {})
	if not settlement.is_empty():
		# 倒计时每帧都在走，所以读的时候现算，不写死进存档快照里。
		settlement["delay"] = int(ceil(maxf(0.0, squad.repeat_clock)))
		settlement["auto"] = squad.auto
		snap["settlement"] = settlement
	return snap


## 把画面收回地图（空快照）。所有"回地图"的出口都走这里，
## 顺便把 `_panel_empty` 记住，免得空闲时每 1/20 秒重推一次空帧。
func _clear_panel() -> void:
	_panel_empty = true
	battle_changed.emit({})
	activity_cleared.emit()


func _emit_active_battle(force := false) -> void:
	var squad = _active_squad()
	var panel := _panel_snapshot(squad)
	if panel.is_empty():
		# 空闲时不必每 1/20 秒推一次"回地图"：只在"刚打完/刚被收掉"那一帧推一次。
		# `force` 用来兜住"切标签"这种一次性事件 —— 从一场仗切到一个空闲位子时，
		# 上面那场仗的画面必须被收掉。
		if _panel_empty and not force:
			return
		_clear_panel()
		return
	_panel_empty = false
	battle_changed.emit(panel)
	if squad.run.active():
		activity_changed.emit("%s · 挂机 %d · 第 %d/%d 波" % [_stage_name_of(squad),
			squad.index + 1, int(panel.get("wave", 0)) + 1,
			maxi(1, int(panel.get("waves", 1)))],
			"远征进行中", float(panel.get("progress", 0.0)))
	else:
		activity_changed.emit("%s · 挂机 %d · 战后小憩" % [_stage_name_of(squad), squad.index + 1],
			"远征进行中", 1.0)


## 标签栏只在"看得出来的东西变了"时才推：波次号变了要刷，每帧都推就是白烧 CPU。
func _emit_tabs(force := false) -> void:
	var rows := squads()
	var signature := str(_active)
	for row in rows:
		signature += "|%s/%s/%s/%s/%s/%s" % [row.title, row.stage, row.state, row.auto,
			row.active, row.ids]
	if not force and signature == _tab_signature:
		return
	_tab_signature = signature
	squads_changed.emit(rows, _active)


## 整关进度 0..1：已完成的波 + 本波在单波时限内走了多少。
func _fraction(snap: Dictionary) -> float:
	if bool(snap.get("finished", false)):
		return 1.0
	var waves := maxi(1, int(snap.get("waves", 1)))
	var wave := clampi(int(snap.get("wave", 0)), 0, waves - 1)
	var limit := maxf(1.0, float(snap.get("wave_seconds", 1.0)))
	var within := clampf(float(snap.get("wave_elapsed", 0.0)) / limit, 0.0, 0.99)
	return clampf((float(wave) + within) / float(waves), 0.0, 1.0)


func _stage_name_of(squad) -> String:
	if squad.stage_index < 0:
		return "远征"
	return "%s · %s" % [String(Data.REGIONS[Expedition.region_of(squad.stage_index)].name),
		Expedition.stage_name_at(squad.stage_index)]


func _team_text(squad) -> String:
	var names := _names_of(squad.party)
	if names.is_empty():
		return "尚未选择队伍"
	return "出战 %d 人：%s（挂机 %d）" % [squad.party.size(), names, squad.index + 1]


func _emit_map() -> void:
	var data := map_presentation()
	map_changed.emit(data.texture, data.locations, str(data.selected_id))


func _emit_preparation() -> void:
	var data := preparation()
	preparation_changed.emit(str(data.stage), str(data.team), bool(data.valid), str(data.reason))
