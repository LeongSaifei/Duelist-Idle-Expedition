extends RefCounted
## 区域胜场、首通记录、决斗准入与营地战斗的关卡推进。
const Data = preload("res://scripts/models/game_data.gd")

enum DuelGate { READY, NEED_PROGRESS, NEED_FOLLOWERS }


## 区域进度：可刷胜场，满 PROGRESS_FULL 才解锁该区域的决斗。
static func region_progress(state: Dictionary, region := -1) -> int:
	var index := int(state.region) if region < 0 else region
	return int(state.get("progress", {}).get(str(index), 0))


## 追随者 = 首次通关过的关卡数。往回刷旧关不会涨，所以"刷第一关刷出 Boss"不成立。
static func followers(state: Dictionary) -> int:
	return (state.get("cleared", []) as Array).size()


static func duel_gate(state: Dictionary, region := -1) -> DuelGate:
	if region_progress(state, region) < Data.PROGRESS_FULL:
		return DuelGate.NEED_PROGRESS
	if followers(state) < Data.DUEL_FOLLOWERS:
		return DuelGate.NEED_FOLLOWERS
	return DuelGate.READY


static func normalize_stage(state: Dictionary) -> void:
	if int(state.stage) >= Data.DUEL_STAGE and duel_gate(state) != DuelGate.READY:
		state.stage = Data.DUEL_STAGE - 1


## 胜利记账：进度按胜场算（可重复刷同一关），「已通关」只在首次通关时 +1。
## 「已通关」同时就是追随者的来源，所以一笔账写两处：progress（可刷胜场）与 cleared（首通）。
static func record_clear(state: Dictionary, region: int, stage: int) -> void:
	if not state.get("progress", null) is Dictionary:
		state["progress"] = {}
	var key := str(region)
	state.progress[key] = mini(Data.PROGRESS_FULL, int(state.progress.get(key, 0)) + 1)
	if not state.get("cleared", null) is Array:
		state["cleared"] = []
	var mark := Data.stage_id(region, stage)
	if not state.cleared.has(mark):
		state.cleared.append(mark)


static func unlock_next_region(state: Dictionary, region: int, stage: int) -> void:
	if stage == Data.DUEL_STAGE and region < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), region + 1)


static func advance_after_camp_win(state: Dictionary, region: int, stage: int) -> void:
	unlock_next_region(state, region, stage)
	if state.auto_advance:
		if stage < Data.STAGES_PER_REGION - 1 or (stage == Data.STAGES_PER_REGION - 1 and duel_gate(state) == DuelGate.READY):
			state.stage += 1
		elif stage == Data.DUEL_STAGE and region < Data.REGIONS.size() - 1:
			state.region += 1
			state.stage = 1
