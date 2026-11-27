extends "res://scripts/contracts/gameplay_module.gd"
## Deterministic simulation with no scene-tree or rendering dependencies.
const Data = preload("res://scripts/models/game_data.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Codex = preload("res://scripts/models/codex.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const BagShop = preload("res://scripts/models/bag_shop.gd")
const CampHub = preload("res://scripts/models/camp_hub.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ArchiveActionsRef = preload("res://scripts/models/actions/archive_actions.gd")
const NpcActionsRef = preload("res://scripts/models/actions/npc_actions.gd")
const ForgeActionsRef = preload("res://scripts/models/actions/forge_actions.gd")
const BagShopActionsRef = preload("res://scripts/models/actions/bag_shop_actions.gd")
const RosterActionsRef = preload("res://scripts/models/actions/roster_actions.gd")
const CampActionsRef = preload("res://scripts/models/actions/camp_actions.gd")
signal hit(side: String, index: int, amount: int, skill: bool)

var action_registry: ActionRegistry
var state: Dictionary = Data.starting_state()
var _expedition_party_locks: Dictionary = {}
var allies: Array = []
var enemies: Array = []
var running := false
var battle_started := false
var speed := 1
var rest := 0.0
var camp_clock := 0.0
## 专属料的周期余数（单位：营地周期）。材料比金币/木材慢，余数留下来避免取整丢产量。
var material_carry := 0
var combat_clock := 0.0
## 纯正向「时令天时」实时加成（默认空字典 = 1.0x，保证所有隔离单元测试零扰动）。
var climate_blessing := {}
var camp_calendar_context := {}
var _last_expedition_spoils_seq := 0
var _last_expedition_spoils := {}
var _blessing_gold_carry := 0.0
var _blessing_wood_carry := 0.0
var _blessing_mat_carry := 0.0
var status := "等待远征准备"
var recent_loot := "整装出发，旅途总有新的发现。"
var ledger := EconomyLedger.new()
## 营历一日 = 现实 20 分钟（与 CampCalendar.CYCLE 保持一致），用于按营历日记录每日产出。
const CAMP_DAY_SECONDS := 1200
const MAX_DAILY_LOGS := 365
const DAILY_LOG_FIELDS := ["gold", "wood", "iron", "hide", "dust", "ash", "amber", "metals", "offline_s", "battles"]

func _init(start_immediately := false, registry: ActionRegistry = null) -> void:
	action_registry = registry if registry != null else ActionRegistry.new()
	_register_default_actions(action_registry)
	# The interface shell stays idle. Legacy simulation tests can explicitly opt in.
	if start_immediately:
		begin_battle()


func _ledger(direction: String, channel: String, gold: int, wood: int, note := "", count := true) -> void:
	ledger.record(direction, channel, gold, wood, note, count)


func stop_battle() -> void:
	running = false
	battle_started = false
	allies.clear()
	enemies.clear()
	rest = 0.0
	combat_clock = 0.0
	status = "等待远征准备"
	changed.emit()

func member_by_id(id: String) -> Dictionary:
	for member in state.roster:
		if member.id == id:
			return member
	return {}


## 槽位 →「这局这个人是谁」。职业、数值、立绘都从这里取；
## 直接写 hero_of(slot_id) 会拿到"同名职业模板"，随机化之后就是错的。
func hero_of(id: String) -> Dictionary:
	return Data.slot_hero(state.get("slots", {}), id)


## 槽位 → 这局的职业 id。所有按职业查表的地方（解锁规则、专精、战斗职业）都用它。
func archetype_of(id: String) -> String:
	return Data.archetype_of_slot(state.get("slots", {}), id)


func recruit_discount_rate() -> float:
	return clampf(float(climate_blessing.get("recruit_discount", 0.0)), 0.0, 0.25)


func effective_recruit_cost(roster_size := -1) -> int:
	var n: int = roster_size if roster_size >= 0 else int(state.roster.size())
	var base_cost := Data.recruit_cost(n)
	var disc := recruit_discount_rate()
	if disc <= 0.0001:
		return base_cost
	return maxi(1, roundi(float(base_cost) * (1.0 - disc)))


## 大厅里还没入队的人（界面用来列"这批新人"）。
func lobby() -> Array:
	var rows: Array = []
	var rec_cost := effective_recruit_cost()
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		if not member_by_id(id).is_empty():
			continue
		var hero := hero_of(id)
		var talent := talent_of(id)
		rows.append({"id": id, "hero": hero, "archetype": String(hero.get("archetype", id)),
			"talent": {"hp": float(talent.get("hp", 1.0)), "atk": float(talent.get("atk", 1.0)),
				"spd": float(talent.get("spd", 1.0))},
			"talent_tiers": _talent_tiers_of(talent),
			"talent_attempt": int(talent.get("attempt", 0)),
			"cost": rec_cost,
			"unlocked": bool(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).ok),
			"unlock_text": String(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).text)})
	return rows


func _talent_tiers_of(talent: Dictionary) -> Dictionary:
	var tiers := {}
	for key in Data.TALENT_KEYS:
		tiers[key] = Data.talent_tier(float(talent.get(key, 1.0)))
	return tiers


## 材料：木材存在 state.wood（v1 起就有这个字段，不动它），
## 其余五种放在 state.materials 里，旧存档缺这个字段时按 0 处理。
func material_amount(mat_id: String) -> int:
	if mat_id == "wood":
		return int(state.wood)
	return int(state.get("materials", {}).get(mat_id, 0))


func _add_material(mat_id: String, amount: int) -> void:
	if amount <= 0:
		return
	if mat_id == "wood":
		state.wood = int(state.wood) + amount
		return
	if not state.has("materials"):
		state["materials"] = {}
	state.materials[mat_id] = material_amount(mat_id) + amount


func _spend_material(mat_id: String, amount: int) -> bool:
	if material_amount(mat_id) < amount:
		return false
	if mat_id == "wood":
		state.wood = int(state.wood) - amount
	else:
		state.materials[mat_id] = material_amount(mat_id) - amount
	return true


## 职业锁：条件是单调量，所以这里是纯派生查询，不写存档。
func hero_unlocked(id: String) -> bool:
	return bool(Data.unlock_state(archetype_of(id), state.roster, int(state.camp)).ok)


func party_cap() -> int:
	return Data.party_cap(int(state.camp))


func party_key(team := 0) -> String:
	return PartyRosterRules.party_key(team)


func party_of(team := 0) -> Array:
	return PartyRosterRules.party_of(state, team)


func _team_from_parts(parts: PackedStringArray, index: int) -> int:
	if parts.size() <= index:
		return 0
	var raw := String(parts[index])
	if not raw.is_valid_int():
		return 0
	return clampi(int(raw), 0, Data.EXPEDITION_TEAMS - 1)


func available_members(team := 0) -> Array:
	return PartyRosterRules.available_members(state, team)


func expedition_party_locked(team: int) -> bool:
	return _expedition_party_locks.has(team)


func set_expedition_party_locked(team: int, locked: bool) -> void:
	if locked == expedition_party_locked(team):
		return
	if locked:
		_expedition_party_locks[team] = true
	else:
		_expedition_party_locks.erase(team)
	changed.emit()


func member_expedition_locked(member_id: String) -> bool:
	if member_id.is_empty():
		return false
	for team in Data.EXPEDITION_TEAMS:
		if expedition_party_locked(team) and party_of(team).has(member_id):
			return true
	return false


func combat_mods_for(member_id: String, team := -1) -> Dictionary:
	return ForgeWorkshop.combat_mods_for(state, member_id, archetype_of(member_id), team)


func can_join(team: int, id: String, slot := -1) -> Dictionary:
	return PartyRosterRules.can_join(self, team, id, slot)


func _team_label(team: int) -> String:
	return PartyRosterRules.team_label(team)


func party_cost_of(team := 0) -> int:
	return PartyRosterRules.party_cost_of(self, team)


func teams_snapshot() -> Array:
	return PartyRosterRules.teams_snapshot(self)


func roster_cap() -> int:
	return Data.roster_cap(int(state.camp))


func job_cap() -> int:
	return Data.job_cap(int(state.camp))


func party_cost(extra := "") -> int:
	return PartyRosterRules.party_cost(self, extra)


func party_budget() -> int:
	return Data.party_budget(int(state.camp))


## 营火天花板：由"已通关区域数"决定（state.unlocked 就是通关区域数）。
func camp_cap() -> int:
	return Data.camp_cap(int(state.unlocked))


func camp_at_cap() -> bool:
	return int(state.camp) >= camp_cap()


## The last authored region has no subsequent duel that can raise this ceiling.
func camp_at_maximum() -> bool:
	return camp_at_cap() and int(state.unlocked) >= Data.REGIONS.size() - 1


## Camp construction follows the furthest unlocked region, including during replays.
func camp_frontier() -> Dictionary:
	var index := clampi(int(state.unlocked), 0, Data.REGIONS.size() - 1)
	return {"index": index, "name": str(Data.REGIONS[index].name),
		"progress": region_progress(index), "can_raise_cap": index < Data.REGIONS.size() - 1}


## 区域进度：可刷胜场，满 PROGRESS_FULL 才解锁该区域的决斗。
func region_progress(region := -1) -> int:
	var index := int(state.region) if region < 0 else region
	return int(state.get("progress", {}).get(str(index), 0))


## 追随者 = 首次通关过的关卡数。往回刷旧关不会涨，所以"刷第一关刷出 Boss"不成立。
func followers() -> int:
	return (state.get("cleared", []) as Array).size()


func duel_ready() -> bool:
	return region_progress() >= Data.PROGRESS_FULL and followers() >= Data.DUEL_FOLLOWERS


func talent_free_ready(now := 0) -> bool:
	var stamp := now if now > 0 else int(Time.get_unix_time_from_system())
	return stamp - int(state.get("talent_free_at", 0)) >= Data.TALENT_FREE_PERIOD


func job_count(extra := "") -> int:
	## 一职业一人，所以职业数就是人数；extra 用来"假如再招一个"地试算。
	var jobs: Array[String] = []
	for member in state.roster:
		var job := String(hero_of(String(member.id)).job)
		if not jobs.has(job):
			jobs.append(job)
	if not extra.is_empty() and not jobs.has(String(hero_of(extra).job)):
		jobs.append(String(hero_of(extra).job))
	return jobs.size()


## 未拥有 + 条件没满足 = 锁定。已拥有的角色永远算解锁（防止撤下队伍后被锁回去）。
func hero_locked(id: String) -> bool:
	return member_by_id(id).is_empty() and not hero_unlocked(id)

func begin_battle() -> void:
	if not battle_started:
		running = true
	battle_started = true
	# 决斗（第 5 关）要进度满 + 追随者够；存档或外部直接改 stage 时在这里兜底。
	if int(state.stage) >= Data.DUEL_STAGE and not duel_ready():
		state.stage = Data.DUEL_STAGE - 1
	allies.clear()
	enemies.clear()
	combat_clock = 0.0
	var charm := CampNpcs.active_charm(state, journey_day())
	var atk_bonus := float(charm.get("combat_atk_bonus", 0.0))
	for id in state.party:
		var member := member_by_id(id)
		var unit := Data.stats(member, combat_mods_for(String(id), 0))
		if atk_bonus > 0.0:
			unit["atk"] = maxi(int(unit.atk) + 1, int(round(float(unit.atk) * (1.0 + atk_bonus))))
		unit.merge({"id": id, "health": unit.hp, "timer": 0.3 + allies.size() * 0.15, "turns": 0})
		allies.append(unit)
	var region: Dictionary = Data.REGIONS[int(state.region)]
	var boss: bool = int(state.stage) == 5
	var scale_factor: float = 1.0 + (int(state.stage) - 1) * 0.25
	for i in range(1 if boss else 3):
		var hp := int(float(region.hp) * scale_factor * (3.5 if boss else 1.0))
		enemies.append({"id": "boss" if boss else "slime", "hp": hp, "health": hp,
			"atk": int(float(region.atk) * scale_factor * (1.6 if boss else 1.0)),
			"def": int(state.region) * 3 + int(state.stage), "timer": 1.0 + i * 0.35,
			"interval": 1.7, "turns": 0})
	status = "首领挑战" if boss else "远征进行中"
	rest = 0.0
	changed.emit()

func set_climate_blessing(blessing: Dictionary) -> void:
	climate_blessing = blessing.duplicate() if blessing is Dictionary else {}


func set_camp_calendar_context(ctx: Dictionary) -> void:
	camp_calendar_context = ctx.duplicate(true) if ctx is Dictionary else {}


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	# 游戏时刻跟随真实在线时长推进（每 20 分钟为营历 1 日）。
	var prev_day := journey_day()
	state["game_seconds"] = float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)) + delta
	var day_changed := journey_day() != prev_day
	# Camp production follows real elapsed time, not the battle speed setting.
	camp_clock += delta
	var fb := CampNpcs.faction_blessings(state)
	var charm := CampNpcs.active_charm(state, journey_day())
	var ksb := CampNpcs.Keepsakes.total_bonuses(state)
	var curb: Dictionary = BagShop.curio_display_bonuses(state).bonuses
	var bond_mult := CampNpcs.bond_blessing_mult(state) + float(charm.get("camp_prod_bonus", 0.0)) + float(ksb.get("camp_prod", 0.0)) + float(curb.get("camp_prod", 0.0))
	var gold_mult := maxf(1.0, float(climate_blessing.get("gold_mult", 1.0))) * bond_mult
	var wood_mult := maxf(1.0, float(climate_blessing.get("wood_mult", 1.0))) * bond_mult
	var mat_mult := maxf(1.0, float(climate_blessing.get("material_mult", 1.0))) * ForgeWorkshop.specialty_material_mult(state) * (1.0 + float(fb.get("mat_bonus", 0.0)) + float(ksb.get("mat_prod", 0.0)) + float(curb.get("mat_prod", 0.0)))
	var metal_mult := maxf(1.0, float(climate_blessing.get("metal_mult", 1.0))) * (1.0 + float(fb.get("metal_bonus", 0.0)) + float(charm.get("metal_speed_bonus", 0.0)) + float(ksb.get("metal_speed", 0.0)))
	if camp_clock >= Data.CAMP_PERIOD:
		var periods := int(camp_clock / Data.CAMP_PERIOD)
		camp_clock -= periods * Data.CAMP_PERIOD
		var base_gold := periods * Data.camp_gold(int(state.camp))
		var base_wood := periods * Data.camp_wood(int(state.camp))
		_blessing_gold_carry += float(base_gold) * (gold_mult - 1.0)
		_blessing_wood_carry += float(base_wood) * (wood_mult - 1.0)
		var bonus_gold := floori(_blessing_gold_carry)
		var bonus_wood := floori(_blessing_wood_carry)
		_blessing_gold_carry -= float(bonus_gold)
		_blessing_wood_carry -= float(bonus_wood)
		var tick_gold := base_gold + bonus_gold
		var tick_wood := base_wood + bonus_wood
		state.gold += tick_gold
		state.wood += tick_wood
		_ledger("in", "camp", tick_gold, tick_wood, "营地 %d 跳" % periods)
		var daily_tick := {"gold": tick_gold, "wood": tick_wood}
		# 专属料：招到谁才产谁那条线。周期比金币/木材慢（每 3 个周期结算一次），
		# 余数留在 material_carry 里，所以长时间挂机不会因为取整丢产量。
		# 木材已经在上面加过了，这里跳过。
		_blessing_mat_carry += float(periods) * mat_mult
		var eff_periods := floori(_blessing_mat_carry)
		_blessing_mat_carry -= float(eff_periods)
		material_carry += eff_periods
		var mat_steps := int(material_carry / Data.MATERIAL_EVERY_N_CAMP_TICKS)
		material_carry -= mat_steps * Data.MATERIAL_EVERY_N_CAMP_TICKS
		if mat_steps > 0:
			for mat_id in Data.material_lines(state.roster, int(state.camp)):
				if String(mat_id) == "wood":
					continue
				var mat_gain := mat_steps * int(Data.material_income(String(mat_id), int(state.camp)))
				_add_material(String(mat_id), mat_gain)
				daily_tick[String(mat_id)] = int(daily_tick.get(String(mat_id), 0)) + mat_gain
		_record_daily_gain(daily_tick)
		_check_achievements()
		changed.emit()
	elif day_changed:
		_check_achievements()
		changed.emit()
	_advance_metals(delta * metal_mult)
	if not running or not battle_started:
		return
	var remaining := minf(delta, 60.0) * speed
	while remaining > 0.0:
		var step := minf(remaining, 0.05)
		remaining -= step
		_step_battle(step)

func _step_battle(delta: float) -> void:
	if rest > 0.0:
		rest -= delta
		if rest <= 0.0:
			begin_battle()
		return
	combat_clock += delta
	for i in range(allies.size()):
		var unit: Dictionary = allies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer > 0:
			continue
		unit.timer += float(unit.interval)
		unit.turns += 1
		var target := _first_alive(enemies)
		if target < 0:
			break
		var special: bool = int(unit.turns) % (3 if unit.id in ["cleric", "mage", "warden"] else 4) == 0
		if special and unit.id == "cleric":
			var weakest := i
			for j in range(allies.size()):
				if allies[j].health > 0 and float(allies[j].health) / allies[j].hp < float(allies[weakest].health) / allies[weakest].hp:
					weakest = j
			var amount := mini(int(unit.atk) * 3, int(allies[weakest].hp - allies[weakest].health))
			allies[weakest].health += amount
			hit.emit("allies", weakest, -amount, true)
		elif special and unit.id == "mage":
			for j in range(enemies.size()):
				if enemies[j].health > 0:
					_damage(enemies, j, int(unit.atk) * 2, "enemies", true)
		else:
			var multiplier := (3 if unit.id == "rogue" else 2) if special else 1
			_damage(enemies, target, int(unit.atk) * multiplier, "enemies", special)
			if special and unit.id == "warden":
				var healing := mini(45, int(unit.hp - unit.health))
				unit.health += healing
				hit.emit("allies", i, -healing, true)
	if _first_alive(enemies) < 0:
		_win()
		return
	for i in range(enemies.size()):
		var unit: Dictionary = enemies[i]
		if unit.health <= 0:
			continue
		unit.timer -= delta
		if unit.timer <= 0:
			unit.timer += float(unit.interval)
			unit.turns += 1
			var target := _first_alive(allies)
			if target >= 0:
				_damage(allies, target, int(unit.atk), "allies", false)
	if _first_alive(allies) < 0 or combat_clock >= 120.0:
		status = "休整中 · 8 秒后再出发"
		rest = 8.0
		message.emit(CopyCatalog.FEEDBACK["retreat_safe"])
		changed.emit()

func _damage(team: Array, index: int, attack: int, side: String, special: bool) -> void:
	var amount := maxi(1, attack - int(team[index].def))
	team[index].health = maxi(0, int(team[index].health) - amount)
	hit.emit(side, index, amount, special)

func _first_alive(team: Array) -> int:
	for i in range(team.size()):
		if team[i].health > 0:
			return i
	return -1

## 胜利记账：进度按胜场算（可重复刷同一关），「已通关」只在首次通关时 +1。
## 「已通关」同时就是追随者的来源，所以一笔账写两处：progress（可刷胜场）与 cleared（首通）。
func _record_clear(region: int, stage: int) -> void:
	if not state.get("progress", null) is Dictionary:
		state["progress"] = {}
	var key := str(region)
	state.progress[key] = mini(Data.PROGRESS_FULL, int(state.progress.get(key, 0)) + 1)
	if not state.get("cleared", null) is Array:
		state["cleared"] = []
	var mark := Data.stage_id(region, stage)
	if not state.cleared.has(mark):
		state.cleared.append(mark)


func _win() -> void:
	var region := int(state.region)
	var stage := int(state.stage)
	var boss: bool = stage == Data.DUEL_STAGE
	var payout: Dictionary = Data.stage_reward(region, stage)
	# 首通要在记进度之前判断：记完之后这一关就不算"新"了。
	var first: bool = not (state.get("cleared", []) as Array).has(Data.stage_id(region, stage))
	var gold := int(payout.gold)
	var wood := int(payout.wood)
	state.gold += gold
	state.wood += wood
	_ledger("in", "stage", gold, wood, "%s %d-%d%s" % [String(Data.REGIONS[region].name),
		region + 1, stage, " 首通" if first else " 重复刷"])
	# 区域决斗的首通额外给一枚秘银 —— 和远征那条线是同一个口径，不另算一份。
	var metals_before := int(state.metals)
	if int(payout.metals) > 0 and first:
		state.metals = mini(int(Data.METAL_CAP), int(state.metals) + int(payout.metals))
	var gained_metals := maxi(0, int(state.metals) - metals_before)
	_record_daily_gain({"gold": gold, "wood": wood, "metals": gained_metals, "battles": 1})
	state.wins += 1
	_record_clear(region, stage)
	recent_loot = "战斗胜利！  +%d 金币  +%d 木材" % [gold, wood]
	message.emit(recent_loot)
	status = "胜利 · 整理战利品"
	rest = 3.0
	if boss and region < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), region + 1)
	if state.auto_advance:
		if stage < Data.STAGES_PER_REGION - 1 or (stage == Data.STAGES_PER_REGION - 1 and duel_ready()):
			state.stage += 1
		elif boss and region < Data.REGIONS.size() - 1:
			state.region += 1
			state.stage = 1
	_check_achievements()
	changed.emit()

func expedition_cleared(stage_id: String) -> bool:
	## 这一关是否已经通关过（决定发首通奖励还是重复刷的小额奖励）。
	return state.get("cleared", []).has(Data.canonical_stage_id(stage_id))


## 远征结算：加资源、记进度与首通，不碰自动战斗的关卡指针。
## 关卡线（远征）与营地挂机是两条产出线，奖励结构不同：
## 营地挂机稳定全额，远征首通有大奖、重复刷打折、决斗关首通还给秘银。
##
## 返回实际入账的数量与秘银溢出量，供战报和状态提示统一使用。
##
## `mutual` = 这一关是"同归于尽"打下来的（双方全灭，但对面确实清空了）。
## 它和普通胜利同价发奖 —— 结果一样，过程更惨，没道理少给；
## 但要在存档里留一个数，否则"以同归于尽通关"这件事过后就再也读不出来了。
func grant_expedition_reward(gold: int, wood: int, metals := 0, region := 0, stage := 1,
		mutual := false) -> Dictionary:
	var first_duel: bool = stage == Data.DUEL_STAGE and not (state.get("cleared", []) as Array).has(Data.stage_id(region, stage))
	_record_clear(region, stage)
	CampNpcs.record_news(state, "duel" if first_duel else "expedition", journey_day())
	# Expedition duels open the next chapter exactly as the existing _win path.
	if stage == Data.DUEL_STAGE and region < Data.REGIONS.size() - 1:
		state.unlocked = maxi(int(state.unlocked), region + 1)
	# 4-Faction Elder & Pet warmth + active daily Send-off Omamori charm bonuses (zero effect when no Lv.3 friends/charm)
	var fb := CampNpcs.faction_blessings(state)
	var charm := CampNpcs.active_charm(state, journey_day())
	var inv := BagShop.ensure_inventory(state)
	var bag_charms: Dictionary = inv.charms
	var fortune_used := false
	var fortune_mult := 1.0
	if int(bag_charms.get("fortune_wins", 0)) > 0:
		fortune_used = true
		bag_charms["fortune_wins"] = maxi(0, int(bag_charms.fortune_wins) - 1)
		fortune_mult = 1.0 + BagShop.FORTUNE_CHARM_BONUS
	var edict_used := false
	var bonus_mat := ""
	if int(bag_charms.get("edict_wins", 0)) > 0:
		edict_used = true
		bag_charms["edict_wins"] = maxi(0, int(bag_charms.edict_wins) - 1)
		bonus_mat = BagShop.roll_edict_bonus_material(state, region, stage)
		_add_material(bonus_mat, BagShop.EDICT_EXTRA_MATS)
	var dropped_curio := BagShop.roll_expedition_curio(state, region, stage, edict_used)
	var dropped_curio_name := ""
	var curio_is_new := false
	if not dropped_curio.is_empty():
		var was_known := (inv.discovered as Array).has(dropped_curio)
		if BagShop.add_item(state, dropped_curio, 1) > 0:
			curio_is_new = not was_known
			var istats: Dictionary = inv.stats
			istats["curios_found"] = int(istats.get("curios_found", 0)) + 1
			dropped_curio_name = String(BagShop.item_def(dropped_curio).get("name", dropped_curio))
	var ksb := CampNpcs.Keepsakes.total_bonuses(state)
	var ks_loot := 1.0 + float(ksb.get("expedition_loot", 0.0))
	var g_mult := (1.0 + float(fb.get("expedition_gold_bonus", 0.0))) * float(charm.get("expedition_gold_mult", 1.0)) * fortune_mult * ks_loot
	var w_mult := float(charm.get("expedition_wood_mult", 1.0)) * fortune_mult * ks_loot
	var final_gold := int(round(float(maxi(0, gold)) * g_mult)) if g_mult > 1.001 else maxi(0, gold)
	var final_wood := int(round(float(maxi(0, wood)) * w_mult)) if w_mult > 1.001 else maxi(0, wood)
	state.gold = int(state.gold) + final_gold
	state.wood = int(state.wood) + final_wood
	_ledger("in", "expedition", final_gold, final_wood, "远征 %d-%d" % [region + 1, stage])
	var metals_before := int(state.metals)
	if metals > 0:
		# 秘银受星台上限约束，溢出的部分不发（和星台自然产出同一套规则）。
		state.metals = mini(int(Data.METAL_CAP), int(state.metals) + metals)
	var received_metals := maxi(0, int(state.metals) - metals_before)
	var overflow := maxi(0, metals) - received_metals
	var scavenged_mat := ""
	var bonus_mat_n := int(charm.get("expedition_bonus_mat", 0))
	var pet_chance := minf(0.80, float(fb.get("scavenge_chance", 0.0)) + float(ksb.get("scavenge_chance", 0.0)))
	if bonus_mat_n > 0 or (pet_chance > 0.001 and posmod(int(state.wins) * 17 + region * 7 + stage * 3, 100) < int(round(pet_chance * 100.0))):
		var mat_pool := ["iron", "hide", "dust", "ash", "amber"]
		scavenged_mat = String(mat_pool[posmod(int(state.wins) + region * 3 + stage, mat_pool.size())])
		_add_material(scavenged_mat, maxi(1, bonus_mat_n))
	var daily_rec := {"gold": final_gold, "wood": final_wood, "metals": received_metals, "battles": 1}
	if not bonus_mat.is_empty():
		daily_rec[bonus_mat] = int(daily_rec.get(bonus_mat, 0)) + BagShop.EDICT_EXTRA_MATS
	_record_daily_gain(daily_rec)
	if mutual:
		state["mutual_wins"] = int(state.get("mutual_wins", 0)) + 1
	Codex.sync_from_progress(state, true)
	var parts: Array[String] = ["+%d 金币" % final_gold, "+%d 木材" % final_wood]
	if received_metals > 0:
		parts.append("+%d 秘银" % received_metals)
	if not scavenged_mat.is_empty():
		parts.append("+%d %s" % [maxi(1, bonus_mat_n), Data.material_name(scavenged_mat)])
	if overflow > 0:
		parts.append("秘银已满（%d 枚未入账）" % overflow)
	if fortune_used:
		parts.append("招财御守 +35%")
	if not bonus_mat.is_empty():
		parts.append("寻珍军令 +%d %s" % [BagShop.EDICT_EXTRA_MATS, Data.material_name(bonus_mat)])
	if not dropped_curio_name.is_empty():
		parts.append("拾得珍玩·%s" % dropped_curio_name)
	recent_loot = ("惨胜！  " if mutual else "远征胜利！  ") + "  ".join(parts)
	_last_expedition_spoils_seq += 1
	_last_expedition_spoils = {
		"gold": maxi(0, gold),
		"wood": maxi(0, wood),
		"metals": received_metals,
		"region": region,
		"stage": stage,
		"curio_id": dropped_curio,
		"curio_name": dropped_curio_name,
		"curio_is_new": curio_is_new,
	}
	message.emit(recent_loot)
	_check_achievements()
	changed.emit()
	return {
		"gold": final_gold,
		"wood": final_wood,
		"metals": received_metals,
		"metals_overflow": overflow,
		"scavenged_mat": scavenged_mat,
		"curio_id": dropped_curio,
		"curio_name": dropped_curio_name,
		"curio_is_new": curio_is_new,
		"bonus_mat": bonus_mat,
		"fortune_used": fortune_used,
		"edict_used": edict_used,
	}


func upgrade(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.level) >= Data.level_cap(int(state.camp)):
		return false
	var cost := Data.level_cost(member)
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	member.level += 1
	_ledger("out", "level", cost, 0, "%s → Lv.%d" % [hero_of(id).name, member.level])
	_refresh_stats(id)
	_check_achievements()
	if int(member.level) >= Data.level_cap(int(state.camp)):
		message.emit("%s 升至 Lv.%d，已到当前营火允许的上限（扩建营火可继续提升）。" % [hero_of(id).name, member.level])
	else:
		message.emit("%s 升至 Lv.%d" % [hero_of(id).name, member.level])
	changed.emit()
	return true

func _effective_forge_gold_cost(member: Dictionary) -> int:
	var base := ForgeWorkshop.gear_gold_cost_for(state, member)
	var fb := CampNpcs.faction_blessings(state)
	var charm := CampNpcs.active_charm(state, journey_day())
	var ksb := CampNpcs.Keepsakes.total_bonuses(state)
	var disc := minf(0.45, float(fb.get("forge_discount", 0.0)) + float(charm.get("forge_discount_extra", 0.0)) + float(ksb.get("forge_discount", 0.0)))
	if disc <= 0.0:
		return base
	return maxi(1, int(round(float(base) * (1.0 - disc))))


## 强化只吃**该角色自己的那条材料线**：守卫吃铁锭、游侠吃木材、法师吃晶尘……
## 所以"多招一个职业"不只是多一个人，还多一条产出线，强化不再全挤在木头上。
func forge(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or int(member.gear) >= Data.MAX_GEAR:
		return false
	var mat_id := Data.forge_material(member)
	var amount := Data.forge_amount(member)
	var gold_cost := _effective_forge_gold_cost(member)
	# 强化是"金币 + 该成员自己的材料线"两项一起付，缺哪项都买不了。
	if int(state.gold) < gold_cost:
		return false
	if not _spend_material(mat_id, amount):
		return false
	state.gold -= gold_cost
	member.gear += 1
	# 强化付的是"金币 + 该成员自己的材料线"。材料线里只有游侠那条是木材，
	# 所以这里要跟着记木材；以前固定写 0，账本上"木材支出"就漏了游侠这一条。
	_ledger("out", "forge", gold_cost, amount if mat_id == "wood" else 0, "%s 强化 +%d（%s ×%d）" % [
		hero_of(id).name, member.gear, Data.material_name(mat_id), amount])
	_refresh_stats(id)
	_check_achievements()
	message.emit("%s 的装备强化至 +%d（消耗 %d 金币 · %d %s）" % [
		hero_of(id).name, member.gear, gold_cost, amount, Data.material_name(mat_id)])
	changed.emit()
	return true

func _refresh_stats(id: String) -> void:
	for unit in allies:
		if unit.id == id:
			var updated := Data.stats(member_by_id(id), combat_mods_for(id, 0))
			var alive: bool = unit.health > 0
			unit.health = mini(int(updated.hp), int(unit.health) + int(updated.hp - unit.hp)) if alive else 0
			unit.merge(updated, true)


## ── 兵装锻坊动作实现（熔炉转料 / 刀铭铭刻 / 军械研造 / 战备油膏）──────────────
func _missing_workshop_resources(gold_need: int, mats: Dictionary) -> String:
	var missing: Array[String] = []
	if gold_need > 0 and int(state.gold) < gold_need:
		missing.append("金币 %d" % (gold_need - int(state.gold)))
	for mat_key in mats:
		var need := int(mats[mat_key])
		if need <= 0:
			continue
		var have := material_amount(String(mat_key))
		if have < need:
			missing.append("%s %d" % [Data.material_name(String(mat_key)), need - have])
	return ("还差 " + " / ".join(missing)) if not missing.is_empty() else ""


func _spend_workshop_resources(gold_need: int, mats: Dictionary, note: String) -> bool:
	if int(state.gold) < gold_need:
		return false
	for mat_key in mats:
		if material_amount(String(mat_key)) < int(mats[mat_key]):
			return false
	var wood_spent := int(mats.get("wood", 0))
	for mat_key in mats:
		var need := int(mats[mat_key])
		if need > 0:
			_spend_material(String(mat_key), need)
	state.gold -= gold_need
	if gold_need > 0 or wood_spent > 0:
		_ledger("out", "workshop", gold_need, wood_spent, note)
	return true


func forge_smelt(from_mat: String, to_mat: String, batches := 1) -> bool:
	var quote := ForgeWorkshop.smelt_quote(state, from_mat, to_mat, batches)
	if not bool(quote.ok):
		return false
	var mats := {from_mat: int(quote.input)}
	if not _spend_workshop_resources(int(quote.gold), mats, "材料转化 %s → %s ×%d" % [Data.material_name(from_mat), Data.material_name(to_mat), int(quote.output)]):
		return false
	_add_material(to_mat, int(quote.output))
	if to_mat == "wood":
		_ledger("in", "workshop", 0, int(quote.output), "熔炉产出木材 ×%d" % int(quote.output))
	var block := ForgeWorkshop.ensure_state(state)
	block.stats["smelts"] = int(block.stats.get("smelts", 0)) + 1
	_check_achievements()
	message.emit("材料转化完成：%d %s → %d %s" % [int(quote.input), Data.material_name(from_mat), int(quote.output), Data.material_name(to_mat)])
	changed.emit()
	return true


func forge_craft_inscription(kind: String) -> bool:
	var block := ForgeWorkshop.ensure_state(state)
	var cost := ForgeWorkshop.inscription_cost(state, kind, 1)
	if cost.is_empty() or int(state.camp) < int(cost.camp) or (block.inscriptions as Array).size() >= ForgeWorkshop.MAX_INSCRIPTIONS:
		return false
	var def := ForgeWorkshop.inscription_def(kind)
	if not _spend_workshop_resources(int(cost.gold), cost.mats, "打造刀铭 %s·Ⅰ" % String(def.name)):
		return false
	var tempered := bool(cost.get("tempered", false))
	if tempered:
		var inv_t := BagShop.ensure_inventory(state)
		inv_t.charms["temper_ready"] = maxi(0, int((inv_t.charms as Dictionary).get("temper_ready", 0)) - 1)
	var uid := int(block.get("next_uid", 1))
	block["next_uid"] = uid + 1
	var entry := {"uid": uid, "kind": kind, "tier": 1, "owner": ""}
	(block.inscriptions as Array).append(entry)
	block.stats["inscriptions_forged"] = int(block.stats.get("inscriptions_forged", 0)) + 1
	_check_achievements()
	message.emit("已打造刀铭「%s」。" % ForgeWorkshop.inscription_label(entry))
	changed.emit()
	return true


func forge_upgrade_inscription(uid: int) -> bool:
	var item := ForgeWorkshop.inscription_by_uid(state, uid)
	if item.is_empty():
		return false
	var owner := String(item.get("owner", ""))
	if not owner.is_empty() and member_expedition_locked(owner):
		return false
	var cur_tier := int(item.get("tier", 1))
	if cur_tier >= ForgeWorkshop.MAX_INSCRIPTION_TIER:
		return false
	var next_tier := cur_tier + 1
	var cost := ForgeWorkshop.inscription_cost(state, String(item.kind), next_tier)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	if not _spend_workshop_resources(int(cost.gold), cost.mats, "刀铭升阶 %s → %d阶" % [ForgeWorkshop.inscription_label(item), next_tier]):
		return false
	var tempered := bool(cost.get("tempered", false))
	if tempered:
		var inv_u := BagShop.ensure_inventory(state)
		inv_u.charms["temper_ready"] = maxi(0, int((inv_u.charms as Dictionary).get("temper_ready", 0)) - 1)
	item["tier"] = next_tier
	if not owner.is_empty():
		_refresh_stats(owner)
	message.emit("刀铭已升阶：「%s」" % ForgeWorkshop.inscription_label(item))
	changed.emit()
	return true


func forge_equip_inscription(uid: int, member_id: String) -> bool:
	var item := ForgeWorkshop.inscription_by_uid(state, uid)
	if item.is_empty():
		return false
	var prev_owner := String(item.get("owner", ""))
	if not prev_owner.is_empty() and member_expedition_locked(prev_owner):
		return false
	if not member_id.is_empty():
		if member_by_id(member_id).is_empty() or member_expedition_locked(member_id):
			return false
		var existing := ForgeWorkshop.inscription_of_member(state, member_id)
		if not existing.is_empty() and int(existing.uid) != uid:
			existing["owner"] = ""
	item["owner"] = member_id
	if not prev_owner.is_empty():
		_refresh_stats(prev_owner)
	if not member_id.is_empty():
		_refresh_stats(member_id)
		_check_achievements()
		message.emit("已为 %s 装备「%s」。" % [String(hero_of(member_id).name), ForgeWorkshop.inscription_label(item)])
	else:
		message.emit("已卸下「%s」。" % ForgeWorkshop.inscription_label(item))
	changed.emit()
	return true


func forge_salvage_inscription(uid: int) -> bool:
	var block := ForgeWorkshop.ensure_state(state)
	var list: Array = block.inscriptions
	for i in list.size():
		if int(list[i].get("uid", 0)) != uid:
			continue
		if not String(list[i].get("owner", "")).is_empty():
			return false
		var item: Dictionary = list[i]
		var label := ForgeWorkshop.inscription_label(item)
		var back := ForgeWorkshop.inscription_salvage_yield(state, item)
		list.remove_at(i)
		var parts: Array[String] = []
		for mk in back:
			var amt := int(back[mk])
			if amt > 0:
				_add_material(String(mk), amt)
				parts.append("%s +%d" % [Data.material_name(String(mk)), amt])
		if int(back.get("wood", 0)) > 0:
			_ledger("in", "workshop", 0, int(back.wood), "拆解刀铭 %s 返料" % label)
		message.emit("已拆解「%s」，返还 %s。" % [label, "、".join(parts)])
		changed.emit()
		return true
	return false


func forge_research(doctrine_id: String) -> bool:
	var block := ForgeWorkshop.ensure_state(state)
	var lv := ForgeWorkshop.doctrine_level(state, doctrine_id)
	var cost := ForgeWorkshop.doctrine_cost(state, doctrine_id, lv)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	var def := ForgeWorkshop.doctrine_def(doctrine_id)
	if not _spend_workshop_resources(int(cost.gold), cost.mats, "工坊技艺 %s Lv.%d" % [String(def.name), lv + 1]):
		return false
	block.doctrines[doctrine_id] = lv + 1
	for member in state.roster:
		_refresh_stats(String(member.id))
	_check_achievements()
	message.emit("「%s」升至 Lv.%d（%s）" % [String(def.name), lv + 1, ForgeWorkshop.doctrine_summary_text(doctrine_id, lv + 1)])
	changed.emit()
	return true


func forge_brew_oil(oil_id: String) -> bool:
	var block := ForgeWorkshop.ensure_state(state)
	var cost := ForgeWorkshop.oil_cost(state, oil_id)
	if cost.is_empty() or int(state.camp) < int(cost.camp):
		return false
	var stock := int(block.oils.get(oil_id, 0))
	if stock >= ForgeWorkshop.OIL_STOCK_CAP:
		return false
	var def := ForgeWorkshop.oil_def(oil_id)
	if not _spend_workshop_resources(int(cost.gold), cost.mats, "制作药油 %s" % String(def.name)):
		return false
	block.oils[oil_id] = stock + 1
	block.stats["oils_brewed"] = int(block.stats.get("oils_brewed", 0)) + 1
	message.emit("已制作「%s」1 瓶（库存 %d/%d）。" % [String(def.name), stock + 1, ForgeWorkshop.OIL_STOCK_CAP])
	changed.emit()
	return true


func _camp_hub_context() -> Dictionary:
	return CampHub.resolve_calendar_context(journey_day(), camp_calendar_context)


func camp_caravan_buy(offer_id: String) -> bool:
	var ctx := _camp_hub_context()
	var day_num := int(ctx.day)
	if not CampHub.is_caravan_active(ctx):
		return false
	var offer := CampHub.find_caravan_offer(state, day_num, true, offer_id)
	if offer.is_empty() or bool(offer.get("bought", false)):
		return false
	var cost_b: Dictionary = offer.get("cost", {})
	var rew_b: Dictionary = offer.get("reward", {})
	var gold_need := int(cost_b.get("gold", 0))
	var mat_costs := {}
	for k in cost_b:
		if String(k) != "gold" and int(cost_b[k]) > 0:
			mat_costs[String(k)] = int(cost_b[k])
	if not _missing_workshop_resources(gold_need, mat_costs).is_empty():
		return false
	if int(rew_b.get("metals", 0)) > 0 and int(state.metals) + int(rew_b.metals) > Data.METAL_CAP:
		return false
	var oil_id := String(rew_b.get("oil_id", ""))
	if not oil_id.is_empty():
		var fblock := ForgeWorkshop.ensure_state(state)
		if int(fblock.oils.get(oil_id, 0)) + int(rew_b.get("oil_qty", 1)) > ForgeWorkshop.OIL_STOCK_CAP:
			return false
	if not _spend_workshop_resources(gold_need, mat_costs, "行商集市 · %s" % String(offer.title)):
		return false
	var daily_gain := {}
	for k in rew_b:
		var ks := String(k)
		var amt := int(rew_b[k])
		if ks == "gold" and amt > 0:
			state.gold = int(state.gold) + amt
			daily_gain["gold"] = amt
		elif ks == "wood" and amt > 0:
			state.wood = int(state.wood) + amt
			daily_gain["wood"] = amt
		elif ks == "metals" and amt > 0:
			state.metals = mini(Data.METAL_CAP, int(state.metals) + amt)
			daily_gain["metals"] = amt
		elif ks in CampHub.SPECIALTY_MATS and amt > 0:
			_add_material(ks, amt)
			daily_gain[ks] = amt
	if not oil_id.is_empty():
		var fblock := ForgeWorkshop.ensure_state(state)
		fblock.oils[oil_id] = mini(ForgeWorkshop.OIL_STOCK_CAP, int(fblock.oils.get(oil_id, 0)) + int(rew_b.get("oil_qty", 1)))
	if not daily_gain.is_empty():
		_record_daily_gain(daily_gain, day_num)
	var hub := CampHub.ensure_state(state)
	if int(hub.get("caravan_day", 0)) != day_num:
		hub["caravan_day"] = day_num
		hub["caravan_bought"] = []
	var bought: Array = hub["caravan_bought"]
	if not bought.has(offer_id):
		bought.append(offer_id)
	message.emit("行商成交：%s（获得 %s）" % [String(offer.title), String(offer.reward_text)])
	changed.emit()
	return true


func camp_festival_ritual(occasion_id: String) -> Dictionary:
	var ctx := _camp_hub_context()
	var day_num := int(ctx.day)
	var active_oc := String(ctx.occasion_id)
	var target_oc := occasion_id if not occasion_id.is_empty() else active_oc
	if target_oc.is_empty() or target_oc != active_oc:
		return {"ok": false}
	var spec := CampHub.ritual_spec(target_oc, int(state.camp))
	if spec.is_empty() or CampHub.ritual_claimed_today(state, day_num, target_oc):
		return {"ok": false}
	var rew: Dictionary = spec.get("reward", {})
	var metals_add := int(rew.get("metals", 0))
	if metals_add > 0 and int(state.metals) + metals_add > Data.METAL_CAP:
		return {"ok": false}
	var daily_gain := {}
	var g_add := int(rew.get("gold", 0))
	var w_add := int(rew.get("wood", 0))
	if g_add > 0:
		state.gold = int(state.gold) + g_add
		daily_gain["gold"] = g_add
	if w_add > 0:
		state.wood = int(state.wood) + w_add
		daily_gain["wood"] = w_add
	if metals_add > 0:
		state.metals = mini(Data.METAL_CAP, int(state.metals) + metals_add)
		daily_gain["metals"] = metals_add
	for mk: String in CampHub.SPECIALTY_MATS:
		var m_add := int(rew.get(mk, 0))
		if m_add > 0:
			_add_material(mk, m_add)
			daily_gain[mk] = m_add
	var s_item_id := String(rew.get("item_id", ""))
	var s_item_qty := int(rew.get("item_qty", 0))
	if not s_item_id.is_empty() and s_item_qty > 0:
		BagShop.add_item(state, s_item_id, s_item_qty)
	if g_add > 0 or w_add > 0:
		_ledger("in", "camp", g_add, w_add, "节庆祈福 · %s" % String(spec.title))
	if not daily_gain.is_empty():
		_record_daily_gain(daily_gain, day_num)
	var hub := CampHub.ensure_state(state)
	hub["ritual_day"] = day_num
	hub["ritual_id"] = target_oc
	_check_achievements()
	message.emit("%s · 获得 %s" % [String(spec.title), String(spec.reward_text)])
	changed.emit()
	return {"ok": true, "ritual_id": target_oc, "title": String(spec.title), "reward_text": String(spec.reward_text)}


func forge_apply_oil(oil_id: String, team: int) -> bool:
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	if expedition_party_locked(idx):
		return false
	var block := ForgeWorkshop.ensure_state(state)
	var stock := int(block.oils.get(oil_id, 0))
	if stock <= 0 or ForgeWorkshop.oil_def(oil_id).is_empty():
		return false
	block.oils[oil_id] = stock - 1
	var charges := ForgeWorkshop.oil_charges_per_bottle(state)
	block.team_oils[idx] = {"id": oil_id, "charges": charges}
	var def := ForgeWorkshop.oil_def(oil_id)
	message.emit("已为%s涂抹「%s」，接下来 %d 场远征胜利生效。" % [_team_label(idx), String(def.name), charges])
	changed.emit()
	return true


func forge_brew_and_apply_oil(oil_id: String, team: int) -> bool:
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	if expedition_party_locked(idx):
		return false
	var cost := ForgeWorkshop.oil_cost(state, oil_id)
	var def := ForgeWorkshop.oil_def(oil_id)
	if cost.is_empty() or def.is_empty() or int(state.camp) < int(cost.camp):
		return false
	if not _spend_workshop_resources(int(cost.gold), cost.mats, "制作并涂抹 %s" % String(def.name)):
		return false
	var block := ForgeWorkshop.ensure_state(state)
	block.stats["oils_brewed"] = int(block.stats.get("oils_brewed", 0)) + 1
	var charges := ForgeWorkshop.oil_charges_per_bottle(state)
	block.team_oils[idx] = {"id": oil_id, "charges": charges}
	message.emit("已制作并涂抹「%s」给%s（余 %d 场远征胜利）。" % [String(def.name), _team_label(idx), charges])
	changed.emit()
	return true


## 仅在远征胜利结算时由 ExpeditionProvider 调用；失败、超时与中途撤退绝不扣次。
func consume_team_oil(team: int) -> Dictionary:
	var idx := clampi(team, 0, Data.EXPEDITION_TEAMS - 1)
	var block := ForgeWorkshop.ensure_state(state)
	var entry: Dictionary = block.team_oils[idx] if idx < block.team_oils.size() and block.team_oils[idx] is Dictionary else {"id": "", "charges": 0}
	var oid := String(entry.get("id", ""))
	var charges := int(entry.get("charges", 0))
	if oid.is_empty() or charges <= 0 or ForgeWorkshop.oil_def(oid).is_empty():
		return {}
	var name := String(ForgeWorkshop.oil_def(oid).name)
	var inv_o := BagShop.ensure_inventory(state)
	var drum_w := int((inv_o.charms as Dictionary).get("drum_wins", 0))
	if drum_w > 0:
		inv_o.charms["drum_wins"] = drum_w - 1
		block.stats["oil_wins"] = int(block.stats.get("oil_wins", 0)) + 1
		_check_achievements()
		changed.emit()
		return {"id": oid, "name": name, "remaining": charges, "drum_protected": true, "drum_remaining": drum_w - 1}
	var remaining := charges - 1
	if remaining <= 0:
		block.team_oils[idx] = {"id": "", "charges": 0}
	else:
		block.team_oils[idx] = {"id": oid, "charges": remaining}
	block.stats["oil_wins"] = int(block.stats.get("oil_wins", 0)) + 1
	_check_achievements()
	changed.emit()
	return {"id": oid, "name": name, "remaining": remaining, "drum_protected": false}


## ── 随身行囊与万屋商铺动作实现 ─────────────────────────────────────────────────
func bag_use(item_id: String, target := "") -> Dictionary:
	var def := BagShop.item_def(item_id)
	if def.is_empty():
		return {"ok": false, "reason": "找不到这件行囊物品"}
	if BagShop.item_qty(state, item_id) <= 0:
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["item_missing"]}
	var use_kind := String(def.use_kind)
	var inv := BagShop.ensure_inventory(state)
	var istats: Dictionary = inv.stats
	match use_kind:
		"open_wood":
			var batch := clampi(int(target) if target.is_valid_int() else 1, 1, BagShop.item_qty(state, item_id))
			var gain := BagShop.wood_bundle_amount(int(state.camp)) * batch
			BagShop.remove_item(state, item_id, batch)
			state.wood = int(state.wood) + gain
			_ledger("in", "shop", 0, gain, "拆封 %s ×%d" % [String(def.name), batch])
			istats["used_total"] = int(istats.get("used_total", 0)) + batch
			var note := "拆封「%s」×%d，获木材 +%d。" % [String(def.name), batch, gain]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"open_mats":
			var batch := clampi(int(target) if target.is_valid_int() else 1, 1, BagShop.item_qty(state, item_id))
			var each := 4 * batch
			BagShop.remove_item(state, item_id, batch)
			for mk: String in ["iron", "hide", "dust", "ash", "amber"]:
				_add_material(mk, each)
			istats["used_total"] = int(istats.get("used_total", 0)) + batch
			var note := "开启「%s」×%d，五系专属材料各 +%d。" % [String(def.name), batch, each]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"camp_harvest":
			BagShop.remove_item(state, item_id, 1)
			var periods := int(floor(float(BagShop.SANDGLASS_SECONDS) / Data.CAMP_PERIOD))
			var camp := maxi(1, int(state.camp))
			var ksb_sg := CampNpcs.Keepsakes.total_bonuses(state)
			var curb_sg: Dictionary = BagShop.curio_display_bonuses(state).bonuses
			var sg_mult := 1.0 + float(ksb_sg.get("sandglass_bonus", 0.0)) + float(curb_sg.get("sandglass_bonus", 0.0))
			var blessing := (CampNpcs.bond_blessing_mult(state) + float(ksb_sg.get("camp_prod", 0.0)) + float(curb_sg.get("camp_prod", 0.0))) * sg_mult
			var g_gain := int(round(float(periods * Data.camp_gold(camp)) * blessing))
			var w_gain := int(round(float(periods * Data.camp_wood(camp)) * blessing))
			state.gold = int(state.gold) + g_gain
			state.wood = int(state.wood) + w_gain
			_ledger("in", "camp", g_gain, w_gain, "翻转时之沙漏（30 分钟）")
			var mat_ticks := int(floor(float(periods) / float(Data.MATERIAL_EVERY_N_CAMP_TICKS)))
			var mat_mult := ForgeWorkshop.specialty_material_mult(state) * (1.0 + float(ksb_sg.get("mat_prod", 0.0)) + float(curb_sg.get("mat_prod", 0.0))) * sg_mult
			var m_parts: Array[String] = []
			var lines: Dictionary = Data.material_lines(state.roster, camp)
			for mid in lines:
				if String(mid) == "wood":
					continue
				var inc := int(lines[mid])
				if inc > 0 and mat_ticks > 0:
					var m_amt := maxi(1, int(round(float(inc * mat_ticks) * mat_mult)))
					_add_material(String(mid), m_amt)
					m_parts.append("%s +%d" % [Data.material_name(String(mid)), m_amt])
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var tail := (" · " + "、".join(m_parts)) if not m_parts.is_empty() else ""
			var note := "翻转「时之沙漏」：金币 +%d · 木材 +%d%s。" % [g_gain, w_gain, tail]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"charm_fortune":
			var charms: Dictionary = inv.charms
			if int(charms.get("fortune_wins", 0)) >= BagShop.MAX_CHARM_WINS:
				return {"ok": false, "reason": CopyCatalog.FEEDBACK["fortune_cap_fmt"] % BagShop.MAX_CHARM_WINS}
			BagShop.remove_item(state, item_id, 1)
			charms["fortune_wins"] = mini(BagShop.MAX_CHARM_WINS, int(charms.get("fortune_wins", 0)) + BagShop.FORTUNE_CHARM_WINS)
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var note := CopyCatalog.FEEDBACK["fortune_omamori_fmt"] % int(charms.fortune_wins)
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"charm_edict":
			var charms: Dictionary = inv.charms
			if int(charms.get("edict_wins", 0)) >= BagShop.MAX_CHARM_WINS:
				return {"ok": false, "reason": "寻珍军令悬令次数已达上限（%d 场）" % BagShop.MAX_CHARM_WINS}
			BagShop.remove_item(state, item_id, 1)
			charms["edict_wins"] = mini(BagShop.MAX_CHARM_WINS, int(charms.get("edict_wins", 0)) + BagShop.EDICT_CHARM_WINS)
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var note := CopyCatalog.FEEDBACK["swift_edict_fmt"] % int(charms.edict_wins)
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"reroll_hero":
			var member := member_by_id(target)
			if member.is_empty():
				return {"ok": false, "reason": "请先选择一位已招募成员"}
			if member_expedition_locked(target):
				return {"ok": false, "reason": CopyCatalog.FEEDBACK["reroll_busy"]}
			BagShop.remove_item(state, item_id, 1)
			var entry := talent_of(target)
			var attempt := int(entry.get("attempt", 0)) + 1
			var rolled := Data.roll_talent(_talent_salt(target), attempt, int(state.camp))
			entry["attempt"] = attempt
			entry["hp"] = float(rolled.hp)
			entry["atk"] = float(rolled.atk)
			entry["spd"] = float(rolled.spd)
			member["talent"] = {"hp": float(rolled.hp), "atk": float(rolled.atk), "spd": float(rolled.spd)}
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var hname := String(hero_of(target).get("name", target))
			var note := "以「洗练木符」重塑 %s 天赋（体 %.2f / 力 %.2f / 敏 %.2f）。" % [hname, float(rolled.hp), float(rolled.atk), float(rolled.spd)]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"gift_npc":
			var npc := CampNpcs.npc_of(target)
			if npc.is_empty():
				return {"ok": false, "reason": "请选择一位营地邻里"}
			if not CampNpcs.is_unlocked(target, int(state.camp)):
				return {"ok": false, "reason": "营地扩建至 Lv.%d 后结识此邻里" % int(npc.unlock_camp)}
			BagShop.remove_item(state, item_id, 1)
			var row := CampNpcs.entry_row(state, target)
			row["met"] = true
			var gain := int(def.get("bond_gain", 30))
			var in_season_gift := false
			if int(def.get("artisan_bond_gain", 0)) > 0 and BagShop.is_artisan_npc(target):
				gain = int(def.artisan_bond_gain)
			elif int(def.get("season", -1)) >= 0 and int(def.get("season", -1)) == BagShop.current_season_for_state(state) and int(def.get("season_bond_gain", 0)) > 0:
				gain = int(def.season_bond_gain)
				in_season_gift = true
			var b_mult := 1.0 + float(CampNpcs.Keepsakes.total_bonuses(state).get("bond_gain", 0.0)) + float((BagShop.curio_display_bonuses(state).bonuses as Dictionary).get("bond_gain", 0.0))
			if b_mult > 1.001:
				gain = int(round(float(gain) * b_mult))
			var before_lv := CampNpcs.bond_level_for(int(row.get("bond", 0)))
			row["bond"] = mini(9999, int(row.get("bond", 0)) + gain)
			row["gifts"] = int(row.get("gifts", 0)) + 1
			CampNpcs.ensure_state(state).entries[target] = row
			var after_lv := CampNpcs.bond_level_for(int(row.bond))
			Codex.sync_from_progress(state, true)
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var ks_hint := CopyCatalog.FEEDBACK["gift_can_claim_keepsake"] if (after_lv >= CampNpcs.Keepsakes.REQUIRED_BOND_LEVEL and CampNpcs.Keepsakes.can_claim_for(state, target, after_lv)) else ""
			var lv_note := ("（升至 Lv.%d %s%s）" % [after_lv, CampNpcs.bond_title(after_lv), ks_hint]) if after_lv > before_lv else ("（当令好礼！）" if in_season_gift else "")
			var note := CopyCatalog.FEEDBACK["gift_sent_fmt"] % [String(def.name), String(npc.name), gain, lv_note]
			_check_achievements()
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"seasonal_brew":
			BagShop.remove_item(state, item_id, 1)
			var periods := int(floor(1200.0 / Data.CAMP_PERIOD))
			var camp := maxi(1, int(state.camp))
			var ksb_br := CampNpcs.Keepsakes.total_bonuses(state)
			var curb_br: Dictionary = BagShop.curio_display_bonuses(state).bonuses
			var blessing := (CampNpcs.bond_blessing_mult(state) + float(ksb_br.get("camp_prod", 0.0)) + float(curb_br.get("camp_prod", 0.0))) * (1.0 + float(ksb_br.get("sandglass_bonus", 0.0)) + float(curb_br.get("sandglass_bonus", 0.0)))
			var g_gain := int(round(float(periods * Data.camp_gold(camp)) * blessing))
			var w_gain := int(round(float(periods * Data.camp_wood(camp)) * blessing))
			state.gold = int(state.gold) + g_gain
			state.wood = int(state.wood) + w_gain
			_ledger("in", "camp", g_gain, w_gain, "桂花秋酿（20 分钟）")
			var charms: Dictionary = inv.charms
			var f_before := int(charms.get("fortune_wins", 0))
			charms["fortune_wins"] = mini(BagShop.MAX_CHARM_WINS, f_before + 2)
			var f_added := int(charms.fortune_wins) - f_before
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var charm_note := (" · 招财御守 +%d 场" % f_added) if f_added > 0 else ""
			var note := "温饮「%s」：金币 +%d · 木材 +%d%s。" % [String(def.name), g_gain, w_gain, charm_note]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"seasonal_hearth":
			BagShop.remove_item(state, item_id, 1)
			var camp := maxi(1, int(state.camp))
			var w_gain := maxi(24, int(round(float(BagShop.wood_bundle_amount(camp)) * 0.5)))
			state.wood = int(state.wood) + w_gain
			var mats := ["iron", "hide", "dust", "ash", "amber"]
			var m_idx := absi(int(state.get("seed", 0)) + int(istats.get("used_total", 0)) * 7 + journey_day()) % mats.size()
			var mat_a: String = mats[m_idx]
			var mat_b: String = mats[(m_idx + 2) % mats.size()]
			_add_material(mat_a, 3)
			_add_material(mat_b, 3)
			_ledger("in", "camp", 0, w_gain, "柚香炭包暖炉")
			var charms: Dictionary = inv.charms
			var e_before := int(charms.get("edict_wins", 0))
			charms["edict_wins"] = mini(BagShop.MAX_CHARM_WINS, e_before + 2)
			var e_added := int(charms.edict_wins) - e_before
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var edict_note := (" · 寻珍军令 +%d 场" % e_added) if e_added > 0 else ""
			var note := "添炭暖炉「%s」：木材 +%d · %s/%s 各 +3%s。" % [String(def.name), w_gain, Data.material_name(mat_a), Data.material_name(mat_b), edict_note]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"temper_forge":
			var charms_t: Dictionary = inv.charms
			if int(charms_t.get("temper_ready", 0)) >= BagShop.MAX_TEMPER_STACK:
				return {"ok": false, "reason": "淬锋玉砂已叠满上限（%d 次）" % BagShop.MAX_TEMPER_STACK}
			BagShop.remove_item(state, item_id, 1)
			charms_t["temper_ready"] = mini(BagShop.MAX_TEMPER_STACK, int(charms_t.get("temper_ready", 0)) + 1)
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var note := "已将「淬锋玉砂」撒入锻炉，余 %d 次刀铭铸造/升阶材料减半。" % int(charms_t.temper_ready)
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
		"weather_pray":
			var weather_tag := "sunny"
			var batch := 1
			var have_w := BagShop.item_qty(state, item_id)
			if target.is_valid_int():
				batch = clampi(int(target), 1, have_w)
			elif target.contains(":"):
				weather_tag = target.get_slice(":", 0).strip_edges().to_lower()
				var b_str := target.get_slice(":", 1).strip_edges()
				batch = clampi(int(b_str) if b_str.is_valid_int() else 1, 1, have_w)
			elif not target.is_empty():
				weather_tag = target.strip_edges().to_lower()
			BagShop.remove_item(state, item_id, batch)
			var g_add := 0
			var w_add := 0
			var mat_grants := {}
			var w_label := "晴风之候"
			if weather_tag in ["rain", "storm", "drizzle", "typhoon", "shower", "plum_rain"]:
				w_label = "风雨淬炉之候"
				g_add = 14 * batch
				mat_grants = {"iron": 2 * batch, "ash": 2 * batch}
			elif weather_tag in ["snow", "fog", "frost", "blizzard", "sleet", "cold_snap", "mist"]:
				w_label = "雪雾凝晶之候"
				g_add = 16 * batch
				mat_grants = {"dust": 2 * batch, "amber": 2 * batch}
			else:
				w_label = "晴风采木之候"
				g_add = 14 * batch
				w_add = 16 * batch
				mat_grants = {"hide": 2 * batch}
			state.gold = int(state.gold) + g_add
			if w_add > 0:
				state.wood = int(state.wood) + w_add
			var grant_parts: Array[String] = ["金币 +%d" % g_add]
			if w_add > 0:
				grant_parts.append("木材 +%d" % w_add)
			for mk in mat_grants:
				var ma := int(mat_grants[mk])
				_add_material(String(mk), ma)
				grant_parts.append("%s +%d" % [Data.material_name(String(mk)), ma])
			_ledger("in", "camp", g_add, w_add, "祈候线香 ×%d（%s）" % [batch, w_label])
			istats["used_total"] = int(istats.get("used_total", 0)) + batch
			var note := "燃起「祈候线香」×%d（%s）：%s。" % [batch, w_label, " · ".join(grant_parts)]
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note, "weather_label": w_label}
		"recruit_lobby":
			var slots: Dictionary = state.get("slots", {})
			var taken: Array = []
			var open_slots: Array = []
			for slot_id in Data.SLOTS:
				var sid := String(slot_id)
				if member_by_id(sid).is_empty():
					open_slots.append(sid)
				else:
					taken.append(Data.slot_name(slots, sid))
			if open_slots.is_empty():
				return {"ok": false, "reason": "大厅已无空余待招募席位"}
			BagShop.remove_item(state, item_id, 1)
			var names := Data.roll_names(_next_lobby_seed(), open_slots.size(), taken)
			state["lobby_rolled"] = int(state.get("lobby_rolled", 0)) + 1
			var featured_slot := String(open_slots[0])
			var featured_name := ""
			for i in open_slots.size():
				var sid := String(open_slots[i])
				var entry: Dictionary = slots.get(sid, {}).duplicate(true)
				entry["archetype"] = Data.archetype_of_slot(slots, sid)
				entry["visual"] = Data.visual_of_slot(slots, sid)
				if i < names.size():
					entry["name"] = String(names[i])
				slots[sid] = entry
				var eff_camp := maxi(int(state.camp), 6) if sid == featured_slot else int(state.camp)
				var rolled := Data.roll_talent(_talent_salt(sid), 0, eff_camp)
				if sid == featured_slot:
					featured_name = Data.visual_name(String(entry.get("visual", "")), String(hero_of(sid).get("name", sid)))
					var peak := maxf(float(rolled.hp), maxf(float(rolled.atk), float(rolled.spd)))
					if peak < 1.119:
						var pick_k: String = Data.TALENT_KEYS[absi(int(state.get("lobby_rolled", 1)) + int(state.get("seed", 0))) % Data.TALENT_KEYS.size()]
						rolled[pick_k] = 1.12
				state.talents[sid] = {"attempt": 0}
				state.talents[sid].merge(rolled, true)
			state["slots"] = slots
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var note := CopyCatalog.FEEDBACK["recruit_invite_used_fmt"] % featured_name
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note, "featured_slot": featured_slot, "featured_name": featured_name}
		"charm_drum":
			var charms_d: Dictionary = inv.charms
			if int(charms_d.get("drum_wins", 0)) >= BagShop.MAX_CHARM_WINS:
				return {"ok": false, "reason": "军阵鼓令余次已达上限（%d 场）" % BagShop.MAX_CHARM_WINS}
			BagShop.remove_item(state, item_id, 1)
			charms_d["drum_wins"] = mini(BagShop.MAX_CHARM_WINS, int(charms_d.get("drum_wins", 0)) + BagShop.DRUM_CHARM_WINS)
			istats["used_total"] = int(istats.get("used_total", 0)) + 1
			var note := CopyCatalog.FEEDBACK["war_drum_used_fmt"] % int(charms_d.drum_wins)
			message.emit(note)
			changed.emit()
			return {"ok": true, "note": note}
	return {"ok": false, "reason": CopyCatalog.FEEDBACK["item_not_usable"]}

func bag_display_curio(item_id: String) -> Dictionary:
	if not BagShop.is_curio_id(item_id) or BagShop.item_qty(state, item_id) <= 0:
		return {"ok": false, "reason": "行囊中无此风雅珍玩可陈设"}
	var inv := BagShop.ensure_inventory(state)
	var disp: Array = []
	for cid in BagShop.displayed_curio_ids(state):
		disp.append(cid)
	var def := BagShop.item_def(item_id)
	var cname := String(def.get("name", item_id))
	var displayed_now := false
	if disp.has(item_id):
		disp.erase(item_id)
		displayed_now = false
	else:
		if disp.size() >= BagShop.MAX_DISPLAYED_CURIOS:
			return {"ok": false, "reason": "床之间已陈设满 %d 件，请先取下一件" % BagShop.MAX_DISPLAYED_CURIOS}
		disp.append(item_id)
		displayed_now = true
	inv["displayed_curios"] = disp
	var note := ("已将「%s」陈设于床之间，增益即刻生效。" % cname) if displayed_now else ("已将「%s」从床之间取下收回桐木匣。" % cname)
	message.emit(note)
	changed.emit()
	return {"ok": true, "item_id": item_id, "displayed": displayed_now, "note": note}


func bag_toggle_lock(item_id: String) -> Dictionary:
	if not BagShop.is_known_item(item_id) or BagShop.item_qty(state, item_id) <= 0:
		return {"ok": false, "reason": "行囊中找不到此件器物"}
	var inv := BagShop.ensure_inventory(state)
	var locked: Array = inv.locked_items
	var cname := String(BagShop.item_def(item_id).get("name", item_id))
	var locked_now := false
	if locked.has(item_id):
		locked.erase(item_id)
		locked_now = false
	else:
		locked.append(item_id)
		locked_now = true
	var note := ("已锁定珍藏「%s」，万屋寄售与批量清仓将自动跳过。" % cname) if locked_now else ("已解除「%s」珍藏锁定。" % cname)
	message.emit(note)
	changed.emit()
	return {"ok": true, "item_id": item_id, "locked": locked_now, "note": note}


func bag_mark_seen(item_id := "") -> Dictionary:
	if BagShop.mark_item_seen(state, item_id):
		changed.emit()
	return {"ok": true}



func shop_buy_daily(slot_idx: int) -> bool:
	var offers := BagShop.ensure_daily_offers(state, journey_day())
	if slot_idx < 0 or slot_idx >= offers.size():
		return false
	var row: Dictionary = offers[slot_idx]
	if int(row.bought) >= int(row.stock):
		return false
	var price := BagShop.buy_price_of(state, int(row.base_price), int(row.discount_pct))
	if int(state.gold) < price:
		return false
	var kind := String(row.kind)
	var tid := String(row.target_id)
	var qty := int(row.qty)
	var label := tid
	if kind == "material":
		if tid == "wood":
			state.wood = int(state.wood) + qty
		else:
			_add_material(tid, qty)
		label = "%s ×%d" % [Data.material_name(tid), qty]
	elif kind == "oil":
		var fblock := ForgeWorkshop.ensure_state(state)
		var cur_oil := int((fblock.oils as Dictionary).get(tid, 0))
		if cur_oil >= ForgeWorkshop.OIL_STOCK_CAP:
			return false
		fblock.oils[tid] = mini(ForgeWorkshop.OIL_STOCK_CAP, cur_oil + qty)
		label = String(ForgeWorkshop.oil_def(tid).get("name", tid))
	else:
		if BagShop.item_qty(state, tid) >= BagShop.MAX_STACK:
			return false
		BagShop.add_item(state, tid, qty)
		label = String(BagShop.item_def(tid).get("name", tid))
	state.gold = int(state.gold) - price
	row["bought"] = int(row.bought) + 1
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["bought_total"] = int(stats.get("bought_total", 0)) + 1
	stats["gold_spent"] = int(stats.get("gold_spent", 0)) + price
	_ledger("out", "shop", price, 0, "万屋特惠：%s" % label)
	_check_achievements()
	message.emit("万屋购入特惠「%s」（花费 %d 金币）。" % [label, price])
	changed.emit()
	return true


func shop_buy_staple(item_id: String, qty := 1) -> bool:
	var def := BagShop.item_def(item_id)
	if def.is_empty() or not bool(def.get("staple", false)):
		return false
	if int(state.camp) < int(def.camp):
		return false
	var count := clampi(qty, 1, 10)
	var cur := BagShop.item_qty(state, item_id)
	if cur + count > BagShop.MAX_STACK:
		return false
	var total := BagShop.item_buy_price(state, item_id, 0) * count
	if int(state.gold) < total:
		return false
	state.gold = int(state.gold) - total
	BagShop.add_item(state, item_id, count)
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["bought_total"] = int(stats.get("bought_total", 0)) + count
	stats["gold_spent"] = int(stats.get("gold_spent", 0)) + total
	_ledger("out", "shop", total, 0, "万屋常备：%s ×%d" % [String(def.name), count])
	message.emit("万屋购入「%s」×%d（花费 %d 金币）。" % [String(def.name), count, total])
	changed.emit()
	return true


func shop_restock() -> bool:
	var sh := BagShop.ensure_shop(state)
	var day_n := journey_day()
	BagShop.ensure_daily_offers(state, day_n)
	if int(sh.get("restock_count", 0)) >= BagShop.MAX_DAILY_RESTOCKS:
		return false
	var cost := BagShop.restock_cost(state)
	if int(state.gold) < cost:
		return false
	state.gold = int(state.gold) - cost
	BagShop.reroll_daily_offers(state, day_n)
	_ledger("out", "shop", cost, 0, "万屋招来新货")
	message.emit("阿铃摇铃招来一批新货，今日特惠已刷新（花费 %d 金币）。" % cost)
	changed.emit()
	return true


func shop_sell_item(item_id: String, qty := 1) -> bool:
	var def := BagShop.item_def(item_id)
	if def.is_empty():
		return false
	var chk := BagShop.can_sell_item_qty(state, item_id, 1)
	if not bool(chk.ok):
		return false
	var count := clampi(qty, 1, int(chk.max_qty))
	if count <= 0:
		return false
	var payout := BagShop.item_sell_price(state, item_id) * count
	BagShop.remove_item(state, item_id, count)
	state.gold = int(state.gold) + payout
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["sold_total"] = int(stats.get("sold_total", 0)) + count
	stats["gold_earned"] = int(stats.get("gold_earned", 0)) + payout
	_ledger("in", "shop", payout, 0, "万屋寄售：%s ×%d" % [String(def.name), count])
	message.emit(CopyCatalog.FEEDBACK["sell_item_fmt"] % [String(def.name), count, payout])
	changed.emit()
	return true


func shop_sell_material(mat_id: String, qty := 1) -> bool:
	if not BagShop.MATERIAL_SELL_BASE.has(mat_id):
		return false
	var have := int(state.wood) if mat_id == "wood" else material_amount(mat_id)
	var count := clampi(qty, 1, have)
	if have <= 0 or count <= 0:
		return false
	var payout := BagShop.material_sell_price(state, mat_id) * count
	if mat_id == "wood":
		state.wood = int(state.wood) - count
	else:
		_add_material(mat_id, -count)
	state.gold = int(state.gold) + payout
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["sold_total"] = int(stats.get("sold_total", 0)) + count
	stats["gold_earned"] = int(stats.get("gold_earned", 0)) + payout
	_ledger("in", "shop", payout, 0, "万屋回收：%s ×%d" % [Data.material_name(mat_id), count])
	message.emit("万屋回收「%s」×%d，入账 +%d 金币。" % [Data.material_name(mat_id), count, payout])
	changed.emit()
	return true


func shop_sell_inscription(uid: int) -> bool:
	var item := ForgeWorkshop.inscription_by_uid(state, uid)
	if item.is_empty() or not String(item.get("owner", "")).is_empty():
		return false
	var tier := int(item.tier)
	var kind := String(item.kind)
	var name := String(ForgeWorkshop.inscription_def(kind).get("name", kind))
	var payout := BagShop.inscription_sell_price(state, tier)
	var fblock := ForgeWorkshop.ensure_state(state)
	var list: Array = fblock.inscriptions
	for i in list.size():
		if int(list[i].uid) == uid:
			list.remove_at(i)
			break
	state.gold = int(state.gold) + payout
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["sold_total"] = int(stats.get("sold_total", 0)) + 1
	stats["gold_earned"] = int(stats.get("gold_earned", 0)) + payout
	_ledger("in", "shop", payout, 0, "万屋寄售刀铭：%s" % name)
	message.emit(CopyCatalog.FEEDBACK["sell_inscription_fmt"] % [name, payout])
	changed.emit()
	return true


func shop_sell_curios_all() -> bool:
	var total_sold := 0
	var total_gold := 0
	for entry: Dictionary in BagShop.curio_defs():
		var iid := String(entry.id)
		if BagShop.is_item_locked(state, iid):
			continue
		var have := BagShop.item_qty(state, iid)
		if have > 1:
			var excess := have - 1
			var payout := BagShop.item_sell_price(state, iid) * excess
			BagShop.remove_item(state, iid, excess)
			total_sold += excess
			total_gold += payout
	if total_sold <= 0:
		return false
	state.gold = int(state.gold) + total_gold
	var sh := BagShop.ensure_shop(state)
	var stats: Dictionary = sh.stats
	stats["sold_total"] = int(stats.get("sold_total", 0)) + total_sold
	stats["gold_earned"] = int(stats.get("gold_earned", 0)) + total_gold
	_ledger("in", "shop", total_gold, 0, CopyCatalog.FEEDBACK["sell_batch_short_fmt"] % total_sold)
	message.emit(CopyCatalog.FEEDBACK["shop_batch_sold_fmt"] % [total_sold, total_gold])
	changed.emit()
	return true

func recruit(id: String) -> bool:
	if hero_of(id).is_empty() or not member_by_id(id).is_empty():
		return false
	if hero_locked(id):
		return false
	if state.roster.size() >= roster_cap() or job_count(id) > job_cap():
		return false
	var cost := effective_recruit_cost()
	if int(state.gold) < cost:
		return false
	state.gold -= cost
	var disc := recruit_discount_rate()
	var disc_suffix := ("（%s -%d%%）" % [String(climate_blessing.get("title", "时令微折")), roundi(disc * 100.0)]) if disc > 0.005 else ""
	_ledger("out", "recruit", cost, 0, "招募 %s（%s）%s" % [String(hero_of(id).get("name", id)),
		String(hero_of(id).get("job", "")), disc_suffix])
	var talent := talent_of(id)
	# 天赋随人：把这张待招募表上的天赋焊进成员本身，之后不能再刷新。
	# archetype 必须跟着成员走：招募之后这个人就"定型"了，换大厅也不会变职业。
	state.roster.append({"id": id, "archetype": archetype_of(id), "level": 1, "gear": 0,
		"broken": false, "awakened": false, "spec": "",
		"talent": {"hp": float(talent.hp), "atk": float(talent.atk), "spd": float(talent.spd)}})
	var mat_id := Data.material_of(archetype_of(id))
	Codex.record_human_recruited(state, Data.visual_of(archetype_of(id)), true)
	CampNpcs.record_news(state, "recruit", journey_day())
	_check_achievements()
	message.emit(CopyCatalog.FEEDBACK["member_joined_fmt"] % [hero_of(id).name, Data.material_name(mat_id)])
	changed.emit()
	return true


## ── 天赋 ──────────────────────────────────────────────────────────────────
## 天赋表 `state.talents[hero_id]` 是"这个人现在是什么天赋"的唯一真相；
## 成员身上的 `talent` 是招募那一刻的拷贝。已招募的人不能再刷新——
## 这就是"长期伴随角色"的落地方式：它只在招募前可变。
func talent_of(id: String) -> Dictionary:
	if not state.get("talents", null) is Dictionary:
		state["talents"] = {}
	if not state.talents.has(id):
		state.talents[id] = {"attempt": 0}
		state.talents[id].merge(Data.roll_talent(_talent_salt(id), 0, int(state.camp)), true)
	var entry: Dictionary = state.talents[id]
	# 旧存档迁移：老成员没有 talent 字段时，按天赋表补一份。
	var member := member_by_id(id)
	if not member.is_empty() and not member.has("talent"):
		member["talent"] = {"hp": float(entry.get("hp", 1.0)), "atk": float(entry.get("atk", 1.0)),
			"spd": float(entry.get("spd", 1.0))}
	return entry


func talent_attempt(id: String) -> int:
	return int(talent_of(id).get("attempt", 0))


func talent_locked(id: String) -> bool:
	return not member_by_id(id).is_empty()


## 刷新天赋：只对"还没招募"的人开放，10 金币一次。
## 花的是金币而不是秘银——秘银是突破/觉醒的唯一货币，不该被抽卡稀释。
func refresh_talent(id: String) -> bool:
	if hero_of(id).is_empty() or talent_locked(id):
		return false
	var now := int(Time.get_unix_time_from_system())
	var free := talent_free_ready(now)
	if not free and int(state.gold) < Data.TALENT_REFRESH_COST:
		return false
	var entry := talent_of(id)
	var attempt := int(entry.get("attempt", 0)) + 1
	if free:
		state["talent_free_at"] = now
	else:
		state.gold = int(state.gold) - Data.TALENT_REFRESH_COST
	# 抽的时候用当前营火：营火越高，候选池里才会出现更高的档位。
	var rolled := Data.roll_talent(_talent_salt(id), attempt, int(state.camp))
	rolled["attempt"] = attempt
	state.talents[id] = rolled
	message.emit("%s 的天赋重新测定（第 %d 次%s）。" % [
		hero_of(id).name, attempt, "，每日免费" if free else ""])
	changed.emit()
	return true


## 天赋种子里的本局 salt。和 Data.starting_state(seed) 用的是同一套口径，
## 所以"重置 → 新的一批人"之后，天赋一定跟上一局不一样。
func _talent_salt(id: String) -> String:
	var seed_value := int(state.get("seed", 0))
	if seed_value == 0:
		return id
	return Data.talent_salt(id, seed_value, int(state.get("lobby_rolled", 0)))


## 刷新大厅：**换一批人**。
##
## 只换还没入队的人——已经招募的人职业和天赋都定型了，否则"天赋跟随角色"
## 就变成"天赋跟随大厅"，玩家可以靠反复刷大厅把一个人洗成绝世。
## 一次刷新换整批（而不是一个个刷），所以价格按一次算，复用的是每日免费那套额度。
func refresh_lobby() -> bool:
	var now := int(Time.get_unix_time_from_system())
	var free := talent_free_ready(now)
	if not free and int(state.gold) < Data.LOBBY_REFRESH_COST:
		return false
	var slots: Dictionary = state.get("slots", {})
	# 新人不许和老队员重名：名字池 100+ 个，排除掉已入队的那几个之后
	# 掷出来的这几个才"看起来是另一批人"，而不是又来了一个莱恩。
	var taken: Array = []
	var open_slots: Array = []
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		if member_by_id(id).is_empty():
			open_slots.append(id)
		else:
			taken.append(Data.slot_name(slots, id))
	if open_slots.is_empty():
		return false
	var names := Data.roll_names(_next_lobby_seed(), open_slots.size(), taken)
	# 批次号要先推进：天赋的 salt 里掺的就是它，晚一步推就等于按旧批次掷。
	state["lobby_rolled"] = int(state.get("lobby_rolled", 0)) + 1
	var changed_any := false
	for i in open_slots.size():
		var id := String(open_slots[i])
		# **只换名字，不动职业和立绘**：职业是掷槽位时定下的（现在允许重复，
		# 但重复与否不该被"换一批"改变），立绘更是和槽位绑死的身份 ——
		# 换一批人只该换"这批人叫什么"。以前这里重掷了职业，掷出了脏档。
		var entry: Dictionary = slots.get(id, {}).duplicate(true)
		entry["archetype"] = Data.archetype_of_slot(slots, id)
		entry["visual"] = Data.visual_of_slot(slots, id)
		if i < names.size():
			entry["name"] = String(names[i])
		slots[id] = entry
		# 换人 = 天赋重来：旧人的天赋不该留给新人。次数从 0 起算。
		state.talents[id] = {"attempt": 0}
		state.talents[id].merge(Data.roll_talent(_talent_salt(id), 0, int(state.camp)), true)
		changed_any = true
	if not changed_any:
		return false
	state["slots"] = slots
	if free:
		state["talent_free_at"] = now
	else:
		state.gold = int(state.gold) - Data.LOBBY_REFRESH_COST
	message.emit(CopyCatalog.FEEDBACK["lobby_refreshed_fmt"] % (int(state["lobby_rolled"]) + 1))
	changed.emit()
	return true


## 每次刷大厅都要掷出真正不同的一批：拿时间戳 + 已刷次数当种子，
## 而不是拿固定值，否则第二次刷新跟第一次一模一样。
func _next_lobby_seed() -> int:
	var stamp := int(Time.get_unix_time_from_system())
	return absi((stamp * 2654435761 + int(state.get("lobby_rolled", 0)) * 40503) & 0x7FFFFFFF) + 1


## 秘银推进：12 小时 1 枚，存满 3 枚后停表，避免离线回来一次补发一堆。
func _advance_metals(delta: float) -> void:
	if delta <= 0.0:
		return
	if int(state.metals) >= Data.METAL_CAP:
		state.metal_clock = 0.0
		return
	state.metal_clock = float(state.metal_clock) + delta
	while float(state.metal_clock) >= float(Data.METAL_PERIOD) and int(state.metals) < Data.METAL_CAP:
		state.metal_clock = float(state.metal_clock) - float(Data.METAL_PERIOD)
		state.metals = int(state.metals) + 1
		_record_daily_gain({"metals": 1})
		message.emit("星台凝出一枚秘银（%d/%d）" % [int(state.metals), Data.METAL_CAP])
		_check_achievements()
		changed.emit()


func breakthrough(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or bool(member.get("broken", false)):
		return false
	if int(member.level) < Data.BREAK_LEVEL or int(state.metals) < Data.METAL_PER_MILESTONE:
		return false
	state.metals = int(state.metals) - Data.METAL_PER_MILESTONE
	member["broken"] = true
	message.emit("%s 完成突破，可在两条专精中择一。" % hero_of(id).name)
	_check_achievements()
	changed.emit()
	return true


func awaken(id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or bool(member.get("awakened", false)) or not bool(member.get("broken", false)):
		return false
	if int(member.level) < Data.AWAKEN_LEVEL or int(state.metals) < Data.METAL_PER_MILESTONE:
		return false
	state.metals = int(state.metals) - Data.METAL_PER_MILESTONE
	member["awakened"] = true
	message.emit("%s 完成觉醒。" % hero_of(id).name)
	_check_achievements()
	changed.emit()
	return true


func specialize(id: String, spec_id: String) -> bool:
	var member := member_by_id(id)
	if member.is_empty() or not bool(member.get("broken", false)) or not String(member.get("spec", "")).is_empty():
		return false
	if Data.spec_of(archetype_of(id), spec_id).is_empty():
		return false
	member["spec"] = spec_id
	message.emit("%s 选择了专精：%s" % [hero_of(id).name, String(Data.spec_of(archetype_of(id), spec_id).name)])
	_check_achievements()
	changed.emit()
	return true

func toggle_party(id: String, team := 0) -> bool:
	if expedition_party_locked(team) or member_by_id(id).is_empty():
		return false
	var key := party_key(team)
	var mine: Array = state.get(key, [])
	if mine.has(id):
		# 一队必须留一个人（开局没有可出征的队伍等于把玩法锁死）；二队允许清空。
		if team == 0 and mine.size() <= 1:
			return false
		mine.erase(id)
	else:
		if not can_join(team, id).ok:
			return false
		mine.append(id)
	state[key] = mine
	_notify_party_changed(team)
	return true

func _notify_party_changed(team := 0) -> void:
	# 只影响这一队：营地那套旧战斗（uses state.party）只跟一队有关，
	# 改二队时不该把一队的战斗重开。
	if team == 0 and battle_started:
		begin_battle()
		message.emit(CopyCatalog.FEEDBACK["party_restarted"])
	else:
		changed.emit()
		message.emit(CopyCatalog.FEEDBACK["party_updated_fmt"] % _team_label(team))

func upgrade_camp() -> bool:
	if camp_at_cap():
		return false
	var before_party := party_cap()
	var before_roster := roster_cap()
	var before_cap := Data.level_cap(int(state.camp))
	var before_gold_tick := Data.camp_gold(int(state.camp))
	var before_wood_tick := Data.camp_wood(int(state.camp))
	var gold_cost := Data.camp_upgrade_gold(int(state.camp))
	var wood_cost := Data.camp_upgrade_wood(int(state.camp))
	var iron_cost := Data.camp_upgrade_iron(int(state.camp))
	if int(state.gold) < gold_cost or int(state.wood) < wood_cost or material_amount("iron") < iron_cost:
		return false
	state.gold -= gold_cost
	state.wood -= wood_cost
	_spend_material("iron", iron_cost)
	_ledger("out", "camp", gold_cost, wood_cost, "营火 → Lv.%d" % (int(state.camp) + 1))
	state.camp += 1
	CampNpcs.record_news(state, "camp", journey_day())
	_check_achievements()
	changed.emit()
	# 只报"这次真的变了"的东西，别每级都刷一遍同样的三行。
	var gains: Array[String] = []
	if Data.level_cap(int(state.camp)) > before_cap:
		gains.append("等级上限 Lv.%d" % Data.level_cap(int(state.camp)))
	if party_cap() > before_party:
		gains.append("可派 %d 人" % party_cap())
	if roster_cap() > before_roster:
		gains.append("可招募 %d 人" % roster_cap())
	var tail := ("提升：" + "、".join(gains) + "。") if not gains.is_empty() else ""
	# 产出是台阶式的（ceil 到整数）：有好几级只加容量、不加产量。
	# 那种时候必须直说"产出没变"，否则玩家会以为升级没生效 —— 经济测试里
	# "升了营火净收益还是负的"就是这么被误读成 bug 的。
	var after_gold_tick := Data.camp_gold(int(state.camp))
	var after_wood_tick := Data.camp_wood(int(state.camp))
	if after_gold_tick == before_gold_tick and after_wood_tick == before_wood_tick:
		message.emit("营地升级到 Lv.%d：产出不变（仍是每 %d 秒 %d 金币 / %d 木材），这一级加的是容量。%s" % [
			int(state.camp), int(Data.CAMP_PERIOD), after_gold_tick, after_wood_tick, tail])
	else:
		message.emit("营地升级！每 %d 秒产出 %d 金币和 %d 木材。%s" % [
			int(Data.CAMP_PERIOD), after_gold_tick, after_wood_tick, tail])
	return true

func select_region(index: int) -> bool:
	if index < 0 or index > int(state.unlocked) or index >= Data.REGIONS.size():
		return false
	state.region = index
	state.stage = 1
	if battle_started:
		begin_battle()
	else:
		changed.emit()
	return true

func apply_offline(now: int) -> Dictionary:
	var previous_seen := int(state.last_seen)
	# 挂机有收益时长上限 8 小时（28,800 秒 = 营历 24 日），游戏时刻仅随有收益时长推进。
	var seconds := clampi(now - previous_seen, 0, Data.OFFLINE_CAP_SECONDS)
	var before_game_s := float(state.get("game_seconds", Data.STARTING_DAY_SECONDS))
	var after_game_s := before_game_s + float(seconds)
	state["game_seconds"] = after_game_s
	var periods := int(seconds / Data.CAMP_PERIOD)
	var rewards := {"seconds": seconds, "gold": periods * Data.camp_gold(int(state.camp)),
		"wood": periods * Data.camp_wood(int(state.camp))}
	state.gold += rewards.gold
	state.wood += rewards.wood
	_ledger("in", "offline", int(rewards.gold), int(rewards.wood), "离线 %d 秒补发" % seconds)
	# 离线同样要补专属料，否则"挂一夜回来只多了木材"会让人以为职业材料停产了。
	# 专属料的周期比金币/木材慢，这里按同样的整数倍结算（不足一个周期的零头不计）。
	var gained: Array[String] = []
	var offline_totals := {"gold": int(rewards.gold), "wood": int(rewards.wood)}
	var eff_mat_periods := int(floor(float(periods) * ForgeWorkshop.specialty_material_mult(state)))
	var mat_steps := int(eff_mat_periods / Data.MATERIAL_EVERY_N_CAMP_TICKS)
	for mat_id in Data.material_lines(state.roster, int(state.camp)):
		if String(mat_id) == "wood":
			continue
		var gain := mat_steps * int(Data.material_income(String(mat_id), int(state.camp)))
		if gain <= 0:
			continue
		_add_material(String(mat_id), gain)
		offline_totals[String(mat_id)] = gain
		gained.append("%s +%d" % [Data.material_name(String(mat_id)), gain])
	rewards["materials"] = gained
	# 秘银按真实时长补，但受存量上限约束，不会一次补满。
	var metal_gain := mini(int(seconds / Data.METAL_PERIOD), Data.METAL_CAP - int(state.metals))
	metal_gain = maxi(0, metal_gain)
	state.metals = int(state.metals) + metal_gain
	rewards["metals"] = metal_gain
	if metal_gain > 0:
		offline_totals["metals"] = metal_gain
	if seconds > 0:
		_record_offline_daily_gains(before_game_s, after_game_s, offline_totals)
	state.last_seen = maxi(now, int(state.last_seen))
	_check_achievements()
	return rewards

func bind_services(app_services: AppServices) -> void:
	if app_services == null:
		return
	action_registry = app_services.actions
	_register_default_actions(action_registry)


static func _register_default_actions(registry: ActionRegistry) -> void:
	if registry == null:
		return
	ArchiveActionsRef.register(registry)
	NpcActionsRef.register(registry)
	ForgeActionsRef.register(registry)
	BagShopActionsRef.register(registry)
	RosterActionsRef.register(registry)
	CampActionsRef.register(registry)


func availability(action: String, id := "") -> Dictionary:
	if action_registry != null and action_registry.has_handler(action):
		return action_registry.availability(self, action, id)
	return {"ok": false, "reason": "暂不支持此操作", "cost": 0, "gold_cost": 0}


func execute(action: String, id := "") -> Dictionary:
	if action_registry != null and action_registry.has_handler(action):
		return action_registry.execute(self, action, id)
	return {"ok": false, "reason": "暂不支持此操作", "cost": 0, "gold_cost": 0}


func record_codex_encounter(visual_ids: Array) -> Array[String]:
	var fresh: Array[String] = []
	for visual in visual_ids:
		var id := String(visual)
		if Codex.record_monster_seen(state, id) and not fresh.has(id):
			fresh.append(id)
	if not fresh.is_empty():
		changed.emit()
	return fresh


func record_codex_defeat(visual_ids: Array) -> Array[String]:
	var fresh: Array[String] = []
	var touched := false
	for visual in visual_ids:
		var id := String(visual)
		if id.is_empty():
			continue
		touched = true
		if Codex.record_monster_defeated(state, id, 1) and not fresh.has(id):
			fresh.append(id)
	if touched:
		_check_achievements()
		changed.emit()
	return fresh


func mark_codex_read(volume: String, visual_id: String) -> bool:
	if Codex.mark_read(state, volume, visual_id):
		changed.emit()
		return true
	return false


func _missing_resources_reason(cost: Dictionary) -> String:
	var missing: Array[String] = []
	for res_key in cost:
		var need := int(cost[res_key])
		if need <= 0:
			continue
		var have := int(state.gold) if res_key == "gold" else (int(state.wood) if res_key == "wood" else material_amount(String(res_key)))
		if have < need:
			var res_label := "金币" if res_key == "gold" else ("木材" if res_key == "wood" else Data.material_name(String(res_key)))
			missing.append("%s %d" % [res_label, need - have])
	return ("还差 " + " / ".join(missing)) if not missing.is_empty() else ""


func _spend_resource_bundle(cost: Dictionary, ledger_reason: String) -> void:
	var spent_gold := 0
	var spent_wood := 0
	for res_key in cost:
		var need := int(cost[res_key])
		if need <= 0:
			continue
		if res_key == "gold":
			state.gold -= need
			spent_gold += need
		elif res_key == "wood":
			state.wood -= need
			spent_wood += need
		else:
			state.materials[res_key] = maxi(0, material_amount(String(res_key)) - need)
	if spent_gold > 0 or spent_wood > 0:
		_ledger("out", "npc", spent_gold, spent_wood, ledger_reason)


func _grant_resource_bundle(reward: Dictionary, ledger_reason: String) -> Array[String]:
	var parts: Array[String] = []
	var gained_gold := 0
	var gained_wood := 0
	for res_key in reward:
		var amt := int(reward[res_key])
		if amt <= 0:
			continue
		if res_key == "gold":
			state.gold += amt
			gained_gold += amt
			parts.append("金币 ×%d" % amt)
		elif res_key == "wood":
			state.wood += amt
			gained_wood += amt
			parts.append("木材 ×%d" % amt)
		else:
			_add_material(String(res_key), amt)
			parts.append("%s ×%d" % [Data.material_name(String(res_key)), amt])
	if gained_gold > 0 or gained_wood > 0:
		_ledger("in", "npc", gained_gold, gained_wood, ledger_reason)
	return parts


func bag_equip_keepsake(ks_id: String) -> Dictionary:
	var ks := CampNpcs.Keepsakes.keepsake_of_id(ks_id)
	if ks.is_empty() or not CampNpcs.Keepsakes.is_owned(state, ks_id):
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["keepsake_missing"]}
	var block := CampNpcs.ensure_state(state)
	var eq: Array = []
	for sid in CampNpcs.Keepsakes.equipped_ids(state):
		eq.append(sid)
	var equipped_now := false
	if eq.has(ks_id):
		eq.erase(ks_id)
		equipped_now = false
	else:
		if eq.size() >= CampNpcs.Keepsakes.MAX_EQUIPPED:
			return {"ok": false, "reason": "随身佩带已满 %d 件，请先卸下一件" % CampNpcs.Keepsakes.MAX_EQUIPPED}
		eq.append(ks_id)
		equipped_now = true
	block["equipped_keepsakes"] = eq
	var note := ("已随身佩带挚友信物「%s」" % String(ks.name)) if equipped_now else ("已卸下挚友信物「%s」" % String(ks.name))
	message.emit(note)
	changed.emit()
	return {"ok": true, "keepsake_id": ks_id, "equipped": equipped_now, "note": note}


func _spend_tea_spirit(amount: int) -> void:
	if amount <= 0:
		return
	var cur_day := journey_day()
	var block := CampNpcs.ensure_state(state)
	if int(block.get("tea_spirit_day", 1)) != cur_day:
		block["tea_spirit_day"] = cur_day
		block["tea_spirit_used"] = 0
	block["tea_spirit_used"] = clampi(int(block.get("tea_spirit_used", 0)) + amount, 0, CampNpcs.tea_spirit_max(state))


func _interact_npc(npc_id: String, raw_verb: String) -> Dictionary:
	var verb := raw_verb.get_slice(":", 0)
	if verb == "talk" or verb.is_empty():
		verb = "greet"
	var cur_day := journey_day()
	var block := CampNpcs.ensure_state(state)
	var bond_mult := 1.0 + float(CampNpcs.Keepsakes.total_bonuses(state).get("bond_gain", 0.0)) + float((BagShop.curio_display_bonuses(state).bonuses as Dictionary).get("bond_gain", 0.0))

	# Camp-wide Tea Gathering ("全廊围炉煮茶"): boosts every unlocked neighbor simultaneously 1x/camp-day!
	if verb == "tea_party":
		var tp_wood := CampNpcs.tea_party_wood_cost(state)
		var tp_bond := int(round(float(CampNpcs.TEA_PARTY_BOND) * bond_mult))
		_spend_tea_spirit(CampNpcs.TEA_PARTY_SPIRIT_COST)
		state.wood = maxi(0, int(state.wood) - tp_wood)
		_ledger("out", "npc", 0, tp_wood, "茶亭围炉煮茶雅集")
		block["tea_party_day"] = cur_day
		block["tea_parties"] = int(block.get("tea_parties", 0)) + 1
		var guests: Array[String] = []
		var leveled_guests: Array[String] = []
		for entry in CampNpcs.NPCS:
			var gid := String(entry.id)
			if not CampNpcs.is_unlocked(gid, int(state.camp)):
				continue
			var grow: Dictionary = CampNpcs.entry_row(state, gid).duplicate(true)
			var before_lvl := CampNpcs.bond_level_for(int(grow.get("bond", 0)))
			grow["met"] = true
			grow["bond"] = mini(9999, int(grow.get("bond", 0)) + tp_bond)
			grow["stories"] = int(grow.get("stories", 0)) + 1
			block.entries[gid] = grow
			Codex.record_neighbor_met(state, gid, true)
			guests.append(gid)
			if CampNpcs.bond_level_for(int(grow.bond)) > before_lvl:
				leveled_guests.append(gid)
		_check_achievements()
		changed.emit()
		return {
			"ok": true,
			"npc_id": "all",
			"verb": "tea_party",
			"raw_verb": "tea_party",
			"bond_delta": tp_bond,
			"guests": guests,
			"leveled_guests": leveled_guests,
			"leveled_up": not leveled_guests.is_empty(),
			"reward_text": "全廊 %d 位邻里情谊 +%d" % [guests.size(), tp_bond],
		}

	# Dual-NPC Live Social Dilemma ("双人茶话轻抉择"): backing one side gives +22 & gift, other pouts -3!
	if verb == "dilemma":
		var pair_id := raw_verb.get_slice(":", 1)
		var side := raw_verb.get_slice(":", 2)
		var pair := CampNpcs.social_pair_of(pair_id)
		if pair.is_empty():
			return {"ok": false}
		_spend_tea_spirit(1)
		if int(block.get("dilemma_day", 1)) != cur_day:
			block["dilemma_day"] = cur_day
			block["dilemmas_done"] = []
		var ddone: Array = block.get("dilemmas_done", [])
		if not ddone.has(pair_id):
			ddone.append(pair_id)
		block["dilemmas_done"] = ddone
		var spairs: Array = block.get("seen_pairs", [])
		if not spairs.has(pair_id):
			spairs.append(pair_id)
		block["seen_pairs"] = spairs
		var win_id := String(pair.a) if side == "a" else String(pair.b)
		var lose_id := String(pair.b) if side == "a" else String(pair.a)
		var wrow: Dictionary = CampNpcs.entry_row(state, win_id).duplicate(true)
		var lrow: Dictionary = CampNpcs.entry_row(state, lose_id).duplicate(true)
		var w_prev_lvl := CampNpcs.bond_level_for(int(wrow.get("bond", 0)))
		var d_win_bond := int(round(float(CampNpcs.DILEMMA_WIN_BOND) * bond_mult))
		wrow["met"] = true
		wrow["bond"] = mini(9999, int(wrow.get("bond", 0)) + d_win_bond)
		wrow["stories"] = int(wrow.get("stories", 0)) + 1
		var l_prev_bond := int(lrow.get("bond", 0))
		var actual_pout := mini(l_prev_bond, CampNpcs.DILEMMA_POUT_PENALTY)
		lrow["met"] = true
		lrow["bond"] = maxi(0, l_prev_bond - actual_pout)
		lrow["talks"] = int(lrow.get("talks", 0)) + 1
		block.entries[win_id] = wrow
		block.entries[lose_id] = lrow
		Codex.record_neighbor_met(state, win_id, true)
		Codex.record_neighbor_met(state, lose_id, true)
		var rew_dict: Dictionary = pair.get("reward_a", {}) if side == "a" else pair.get("reward_b", {})
		var win_npc := CampNpcs.npc_of(win_id)
		var d_parts := _grant_resource_bundle(rew_dict, "茶话评理谢礼 %s" % String(win_npc.get("name", "")))
		var win_line := String(pair.get("win_a", "")) if side == "a" else String(pair.get("win_b", ""))
		var lose_line := String(pair.get("pout_b", "")) if side == "a" else String(pair.get("pout_a", ""))
		var w_next_lvl := CampNpcs.bond_level_for(int(wrow.bond))
		_check_achievements()
		changed.emit()
		return {
			"ok": true,
			"npc_id": win_id,
			"partner_id": lose_id,
			"pair_id": pair_id,
			"verb": "dilemma",
			"raw_verb": raw_verb,
			"bond_delta": d_win_bond,
			"partner_delta": -actual_pout,
			"custom_line": win_line,
			"partner_line": lose_line,
			"play_great": true,
			"play_tag": String(pair.get("choice_a", "") if side == "a" else pair.get("choice_b", "")),
			"leveled_up": w_next_lvl > w_prev_lvl,
			"reward_text": "、".join(d_parts),
		}

	var npc := CampNpcs.npc_of(npc_id)
	if npc.is_empty():
		return {"ok": false}
	var moment_tag := raw_verb.get_slice(":", 1) if raw_verb.contains(":") else ""
	var row: Dictionary = CampNpcs.entry_row(state, npc_id).duplicate(true)
	var prev_met := bool(row.get("met", false))
	var prev_bond := int(row.get("bond", 0))
	var prev_level := CampNpcs.bond_level_for(prev_bond)
	var bond_delta := 0
	var already_counted := false
	var wish_hit := false
	var play_great := false
	var play_tag := ""
	var custom_line := ""
	var news_kind := ""
	var reward_parts: Array[String] = []
	if int(block.get("daily_tokens_day", 1)) != cur_day:
		block["daily_tokens_day"] = cur_day
		block["daily_tokens_used"] = 0

	if verb == "keepsake":
		var ks := CampNpcs.Keepsakes.keepsake_of_npc(npc_id)
		if ks.is_empty():
			return {"ok": false}
		var ks_id := String(ks.id)
		var owned_list: Array = block.get("keepsakes", [])
		if not owned_list.has(ks_id):
			owned_list.append(ks_id)
		block["keepsakes"] = owned_list
		play_great = true
		play_tag = String(ks.name)
		custom_line = String(ks.quote)
		reward_parts = ["挚友信物「%s」收入行囊" % String(ks.name)]
		row["stories"] = int(row.get("stories", 0)) + 1
		message.emit(CopyCatalog.FEEDBACK["keepsake_received_fmt"] % [String(npc.name), String(ks.name)])
	elif verb == "charm":
		_spend_tea_spirit(1)
		block["charm_day"] = cur_day
		block["charm_npc_id"] = npc_id
		var cspec := CampNpcs.charm_spec_of(npc_id)
		bond_delta = CampNpcs.CHARM_BOND_BONUS
		play_great = true
		play_tag = String(cspec.get("title", "送行御守"))
		custom_line = String(cspec.get("line", "带上这枚御守，愿今日一路顺遂！"))
		row["stories"] = int(row.get("stories", 0)) + 1
	elif verb == "gift":
		wish_hit = CampNpcs.has_daily_wish(npc_id, cur_day, int(state.camp))
		bond_delta = CampNpcs.WISH_GIFT_BOND if wish_hit else CampNpcs.GIFT_BOND
		_spend_resource_bundle(npc.get("gift_cost", {}), "赠礼 %s" % String(npc.name))
		row["gifts"] = int(row.get("gifts", 0)) + 1
		row["gift_day"] = cur_day
		if wish_hit:
			reward_parts = _grant_resource_bundle(npc.get("wish_reward", {}), "邻里心愿回礼 %s" % String(npc.name))
	elif verb == "play":
		_spend_tea_spirit(1)
		var prior_cnt := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_play_outcome(npc_id, cur_day, prior_cnt)
		play_great = bool(rolled.get("great", false))
		play_tag = String(rolled.get("tag", ""))
		custom_line = String(rolled.get("line", ""))
		bond_delta = int(rolled.get("bond", CampNpcs.PLAY_BOND_BASE))
		row["stories"] = int(row.get("stories", 0)) + 1
		row["play_day"] = cur_day
		reward_parts = _grant_resource_bundle(CampNpcs.scale_reward(rolled.get("reward", {}), CampNpcs.reward_mult_for("play", prev_level)), "邻里雅玩回礼 %s" % String(npc.name))
	elif verb == "favor":
		var fspec := CampNpcs.favor_spec_of(npc_id)
		_spend_resource_bundle(fspec.get("cost", {}), "邻里托付 %s" % String(npc.name))
		reward_parts = _grant_resource_bundle(fspec.get("reward", {}), "邻里托付谢礼 %s" % String(npc.name))
		bond_delta = CampNpcs.FAVOR_BOND
		row["gifts"] = int(row.get("gifts", 0)) + 1
		row["favor_day"] = cur_day
		block["favors_done"] = int(block.get("favors_done", 0)) + 1
		custom_line = String(fspec.get("reply", ""))
	elif verb == "moment":
		_spend_tea_spirit(1)
		bond_delta = CampNpcs.MOMENT_BOND
		row["stories"] = int(row.get("stories", 0)) + 1
		row["moment_day"] = cur_day
		row["moment_tag"] = moment_tag.substr(0, 32)
		reward_parts = _grant_resource_bundle(CampNpcs.scale_reward(CampNpcs.moment_reward_for(npc_id, moment_tag), CampNpcs.reward_mult_for("moment", prev_level)), "邻里共赏回礼 %s" % String(npc.name))
	elif verb == "toast":
		var tspec := CampNpcs.toast_spec_of(npc_id)
		_spend_tea_spirit(int(tspec.get("tea_cost", 1)))
		_spend_resource_bundle(tspec.get("cost", {}), "对酌小饮 %s" % String(npc.name))
		var prior_cnt := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_toast_outcome(npc_id, cur_day, prior_cnt)
		play_great = bool(rolled.get("great", false))
		play_tag = String(rolled.get("tag", ""))
		custom_line = String(rolled.get("line", ""))
		bond_delta = int(rolled.get("bond", CampNpcs.TOAST_BOND_BASE))
		row["stories"] = int(row.get("stories", 0)) + 1
		row["toast_day"] = cur_day
		reward_parts = _grant_resource_bundle(CampNpcs.scale_reward(rolled.get("reward", {}), CampNpcs.reward_mult_for("toast", prev_level)), "对酌回礼 %s" % String(npc.name))
	elif verb == "lesson":
		var lspec := CampNpcs.lesson_spec_of(npc_id)
		_spend_tea_spirit(int(lspec.get("tea_cost", 1)))
		_spend_resource_bundle(lspec.get("cost", {}), "请教技艺 %s" % String(npc.name))
		var prior_cnt := int(row.get("talks", 0)) + int(row.get("stories", 0))
		var rolled := CampNpcs.roll_lesson_outcome(npc_id, cur_day, prior_cnt)
		play_great = bool(rolled.get("great", false))
		play_tag = String(rolled.get("tag", ""))
		custom_line = String(rolled.get("line", ""))
		bond_delta = int(rolled.get("bond", CampNpcs.LESSON_BOND_BASE))
		row["stories"] = int(row.get("stories", 0)) + 1
		row["lesson_day"] = cur_day
		reward_parts = _grant_resource_bundle(CampNpcs.scale_reward(rolled.get("reward", {}), CampNpcs.reward_mult_for("lesson", prev_level)), "请教回礼 %s" % String(npc.name))
	elif verb == "rumor":
		var rspec := CampNpcs.rumor_spec_of(npc_id)
		_spend_resource_bundle(rspec.get("cost", {}), "打听风声 %s" % String(npc.name))
		if int(block.get("rumor_day", 1)) != cur_day:
			block["rumor_day"] = cur_day
			block["rumor_used"] = 0
		block["rumor_used"] = int(block.get("rumor_used", 0)) + 1
		var clue := CampNpcs.generate_rumor_line(state, int(state.camp), cur_day, npc_id)
		play_tag = String(clue.get("tag", "町街风声"))
		custom_line = String(clue.get("line", ""))
		bond_delta = CampNpcs.RUMOR_BOND
		row["talks"] = int(row.get("talks", 0)) + 1
		row["rumor_day"] = cur_day
	elif verb == "wake":
		var actual_loss := mini(prev_bond, CampNpcs.WAKE_BOND_PENALTY)
		bond_delta = -actual_loss
		row["wake_day"] = cur_day
		row["talks"] = int(row.get("talks", 0)) + 1
		custom_line = CampNpcs.sleep_grumble_line(npc_id)
	elif verb == "venue":
		var vspec := CampNpcs.venue_interaction_spec(npc_id, moment_tag)
		row["talks"] = int(row.get("talks", 0)) + 1
		play_tag = String(vspec.get("verb", "场所互动"))
		if int(row.get("venue_day", 0)) == cur_day:
			already_counted = true
			bond_delta = 0
			custom_line = String(vspec.get("repeat", ""))
		else:
			_spend_tea_spirit(1)
			bond_delta = int(vspec.get("bond", CampNpcs.VENUE_BOND))
			row["venue_day"] = cur_day
			row["venue_last"] = moment_tag.substr(0, 24)
			block["venue_visits"] = int(block.get("venue_visits", 0)) + 1
			custom_line = String(vspec.get("line", ""))
			reward_parts = _grant_resource_bundle(CampNpcs.scale_reward(vspec.get("reward", {}), CampNpcs.reward_mult_for("venue", prev_level)), "%s · %s" % [String(vspec.get("venue_label", "营地")), String(npc.name)])
	else:
		row["talks"] = int(row.get("talks", 0)) + 1
		if int(row.get("greet_day", 0)) == cur_day:
			already_counted = true
			bond_delta = 0
		else:
			_spend_tea_spirit(1)
			bond_delta = CampNpcs.GREET_BOND
			row["greet_day"] = cur_day
			news_kind = CampNpcs.news_today(state, cur_day)
			if int(block.get("daily_tokens_used", 0)) < CampNpcs.DAILY_TOKEN_CAP:
				block["daily_tokens_used"] = int(block.get("daily_tokens_used", 0)) + 1
				reward_parts = _grant_resource_bundle(npc.get("token_reward", {}), "邻里问好回礼 %s" % String(npc.name))

	if bond_delta > 0 and bond_mult > 1.001:
		bond_delta = int(round(float(bond_delta) * bond_mult))
	row["met"] = true
	row["bond"] = clampi(prev_bond + bond_delta, 0, 9999)
	block.entries[npc_id] = row
	var newly_met := not prev_met
	Codex.record_neighbor_met(state, npc_id, true)
	var next_level := CampNpcs.bond_level_for(int(row.bond))
	_check_achievements()
	changed.emit()
	return {
		"ok": true,
		"npc_id": npc_id,
		"verb": "wake" if verb == "wake" else ("wish_gift" if wish_hit else ("repeat" if already_counted else verb)),
		"raw_verb": verb,
		"woken": verb == "wake",
		"already_counted": already_counted,
		"wish_hit": wish_hit,
		"play_great": play_great,
		"play_tag": play_tag,
		"custom_line": custom_line,
		"moment_tag": moment_tag,
		"venue_id": moment_tag if verb == "venue" else "",
		"newly_met": newly_met,
		"bond_delta": bond_delta,
		"bond": int(row.bond),
		"bond_level": next_level,
		"bond_title": CampNpcs.bond_title(next_level),
		"leveled_up": next_level > prev_level,
		"reward_text": "、".join(reward_parts),
		"line_day": cur_day,
		"line_index": int(row.get("talks", 0)),
		"news_kind": news_kind,
	}


func _claim_codex_milestone(id: String) -> void:
	var milestone := Codex.milestone_of(id)
	if milestone.is_empty():
		return
	var codex_state := Codex.ensure_state(state)
	if not codex_state.claimed_milestones.has(id):
		codex_state.claimed_milestones.append(id)
	var reward: Dictionary = milestone.reward
	var gold := int(reward.get("gold", 0))
	var wood := int(reward.get("wood", 0))
	ledger.record_codex_claim(id)
	state.gold += gold
	state.wood += wood
	state.metals += int(reward.get("metals", 0))
	_ledger("in", "codex", gold, wood, "领取图鉴赏金 %s" % String(milestone.name))


func codex_snapshot() -> Dictionary:
	var data := Codex.snapshot(state)
	for row in data.milestones:
		if bool(row.pending):
			row["claim_reason"] = availability("claim_codex_milestone", String(row.id)).reason
	return data


## Unlocks are permanent. The pending list survives until the player collects each reward.
func _check_achievements() -> void:
	var fresh := Achievements.newly_unlocked(state, state.achievements)
	state.achievements.append_array(fresh)
	state.pending_achievement_rewards.append_array(fresh)

func _claim_achievement(id: String) -> void:
	var reward := Achievements.reward_of(id)
	var gold := int(reward.get("gold", 0))
	var wood := int(reward.get("wood", 0))
	state.pending_achievement_rewards.erase(id)
	ledger.record_reward_claim(id)
	state.gold += gold
	state.wood += wood
	var reward_metals := int(reward.get("metals", 0))
	state.metals += reward_metals
	_ledger("in", "achievement", gold, wood, "领取成就 %s" % Achievements.name_of(id))
	_record_daily_gain({"gold": gold, "wood": wood, "metals": reward_metals})

## 成就快照，遵循 AchievementContract（公开成就与秘闻分开计数，行字段统一规范化）。
func achievement_snapshot() -> Dictionary:
	return Achievements.build_snapshot(
		state,
		state.pending_achievement_rewards,
		func(id: String) -> String: return String(availability("claim_achievement", id).reason)
	)


## 按"当前状态真实达成的"重建成就列表，返回被剔掉的条数（供 EconomyLedger 清洗脏档调用）。
func _rebuild_achievements() -> int:
	var previous: Array = state.get("achievements", []).duplicate()
	state["achievements"] = []
	var keep: Array = []
	for row in Achievements.evaluate(state):
		if bool(row.unlocked):
			keep.append(String(row.id))
	state["achievements"] = keep
	state.pending_achievement_rewards = keep.filter(func(id): return not previous.has(id) or state.pending_achievement_rewards.has(id))
	var dropped := 0
	for id in previous:
		if not keep.has(id):
			dropped += 1
	return dropped


func export_state() -> Dictionary:
	return state.duplicate(true)


func initial_state() -> Dictionary:
	# 新的一局 = 新的一批人。reset 之后连"谁在这个旅团里"都换掉，
	# 天赋跟着换 —— 这才是"重置进度意味着一切回到初始状态"。
	return Data.starting_state(Data.new_run_seed())

func restore_state(value: Dictionary) -> void:
	state = value.duplicate(true)
	speed = 1
	camp_clock = 0.0
	# 材料周期余数不进存档，读档时清零，免得上一个档的半截周期串到新档里。
	material_carry = 0
	var member_ids: Array = []
	for member in state.get("roster", []):
		member_ids.append(String(member.get("id", "")))
	state["slots"] = Data.normalize_slots(state.get("slots", {}), member_ids)
	var claimed := {}
	for team in Data.EXPEDITION_TEAMS:
		var key := party_key(team)
		var kept: Array = []
		for raw_id in state.get(key, []):
			var sid := String(raw_id)
			if claimed.has(sid) or member_by_id(sid).is_empty():
				continue
			claimed[sid] = true
			kept.append(sid)
		var floor_size := 1 if team == 0 else 0
		while kept.size() > party_cap():
			kept.pop_back()
		while kept.size() > floor_size and PartyRosterRules.ids_cost(self, kept) > party_budget():
			kept.pop_back()
		if kept.size() < floor_size:
			for member in state.get("roster", []):
				var mid := String(member.get("id", ""))
				if not claimed.has(mid):
					claimed[mid] = true
					kept.append(mid)
					break
		state[key] = kept
	if int(state.stage) >= Data.DUEL_STAGE and not duel_ready():
		state.stage = Data.DUEL_STAGE - 1
	if not (state.get("first_play_date") is String and Data.is_valid_date_string(String(state.get("first_play_date")))):
		state["first_play_date"] = Data.date_string_from_unix(int(state.get("created_at", int(Time.get_unix_time_from_system()))))
	var raw_gs: Variant = state.get("game_seconds", null)
	if not (raw_gs is int or raw_gs is float) or not is_finite(float(raw_gs)) or float(raw_gs) < 0.0:
		state["game_seconds"] = Data.STARTING_DAY_SECONDS
	else:
		state["game_seconds"] = float(raw_gs)
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
	var forge_block := ForgeWorkshop.ensure_state(state)
	for entry in forge_block.inscriptions:
		var owner := String(entry.get("owner", ""))
		if not owner.is_empty() and member_by_id(owner).is_empty():
			entry["owner"] = ""
	Codex.sync_from_progress(state, false)
	stop_battle()
	ledger.on_state_restored(state)

func progress() -> Dictionary:
	return {"fraction": clampf(camp_clock / Data.CAMP_PERIOD, 0.0, 1.0), "remaining": maxf(0.0, Data.CAMP_PERIOD - camp_clock)}

func snapshot() -> Dictionary:
	return GameSnapshotBuilder.build(self)


## 当前营历日（1-based，由在线与有收益挂机累积的 game_seconds 决定，每 20 分钟 1 日）。
func journey_day() -> int:
	return day_at_game_seconds(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))


static func day_at_game_seconds(seconds: float) -> int:
	return 1 + floori(maxf(0.0, seconds) / float(CAMP_DAY_SECONDS) + 1.0e-6 / 1440.0)


func _record_daily_gain(gains: Dictionary, day_override := -1) -> void:
	if ledger.test_mode:
		return
	var day := day_override if day_override >= 1 else journey_day()
	_record_daily_gain_for_day(day, gains)


func _record_daily_gain_for_day(day: int, gains: Dictionary) -> void:
	if day < 1 or gains.is_empty():
		return
	var any_positive := false
	for key in DAILY_LOG_FIELDS:
		if int(gains.get(key, 0)) > 0:
			any_positive = true
			break
	if not any_positive:
		return
	if not state.get("daily_logs") is Dictionary:
		state["daily_logs"] = {}
	var logs: Dictionary = state["daily_logs"]
	var day_key := str(day)
	var entry: Dictionary = logs.get(day_key, {}) if logs.get(day_key) is Dictionary else {}
	for key in DAILY_LOG_FIELDS:
		var delta := int(gains.get(key, 0))
		if delta > 0:
			entry[key] = int(entry.get(key, 0)) + delta
	logs[day_key] = entry
	_prune_daily_logs()


## 将离线挂机期间（至多 8 小时 / 24 日）产生的资源按每个 20 分钟营历日覆盖时长精准分摊入账。
func _record_offline_daily_gains(start_game_s: float, end_game_s: float, totals: Dictionary) -> void:
	if ledger.test_mode or end_game_s <= start_game_s:
		return
	var start_day := day_at_game_seconds(start_game_s)
	var end_day := day_at_game_seconds(end_game_s - 0.0001)
	var spans: Array[Dictionary] = []
	var total_span := 0.0
	for day in range(start_day, end_day + 1):
		var seg_start := maxf(start_game_s, float((day - 1) * CAMP_DAY_SECONDS))
		var seg_end := minf(end_game_s, float(day * CAMP_DAY_SECONDS))
		var overlap := maxf(0.0, seg_end - seg_start)
		if overlap > 0.0001:
			spans.append({"day": day, "seconds": overlap})
			total_span += overlap
	if spans.is_empty() or total_span <= 0.0:
		return
	var per_day: Array[Dictionary] = []
	for span in spans:
		per_day.append({"offline_s": maxi(1, roundi(float(span.seconds)))})
	for key in totals:
		var total_amount := int(totals[key])
		if total_amount <= 0 or not DAILY_LOG_FIELDS.has(String(key)):
			continue
		var assigned := 0
		var remainders: Array[Dictionary] = []
		for i in spans.size():
			var exact := float(total_amount) * float(spans[i].seconds) / total_span
			var whole := floori(exact)
			if whole > 0:
				per_day[i][key] = whole
				assigned += whole
			remainders.append({"index": i, "frac": exact - float(whole)})
		var leftover := total_amount - assigned
		if leftover > 0:
			remainders.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				if not is_equal_approx(float(a.frac), float(b.frac)):
					return float(a.frac) > float(b.frac)
				return int(a.index) > int(b.index))
			for j in mini(leftover, remainders.size()):
				var idx := int(remainders[j].index)
				per_day[idx][key] = int(per_day[idx].get(key, 0)) + 1
	for i in spans.size():
		_record_daily_gain_for_day(int(spans[i].day), per_day[i])


func _prune_daily_logs() -> void:
	var logs: Variant = state.get("daily_logs")
	if not logs is Dictionary or logs.size() <= MAX_DAILY_LOGS:
		return
	var days: Array[int] = []
	for key in logs:
		if String(key).is_valid_int():
			days.append(int(key))
	days.sort()
	var remove_count := days.size() - MAX_DAILY_LOGS
	for i in range(maxi(0, remove_count)):
		logs.erase(str(days[i]))
