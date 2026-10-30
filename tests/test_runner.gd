extends SceneTree
const Data = preload("res://scripts/models/game_data.gd")
const Model = preload("res://scripts/models/game_model.gd")
const SaveStore = preload("res://scripts/services/save_store.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")
const Achievements = preload("res://scripts/models/achievements.gd")
const Expedition = preload("res://scripts/models/expedition.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const BattleConfig = preload("res://scripts/battle_core/point_circle/config.gd")
## 我方角色面板的底子（stat_mapper 走的这张表），和上面那张内核表是两份。
const PlayerConfig = preload("res://scripts/battle_core/battle_config.gd")
## 测试期数值编辑器。正式版删掉它时，这一行和 _test_tuning 一起删。
const Tuning = preload("res://scripts/models/tuning.gd")
const Provider = preload("res://scripts/models/expedition_provider.gd")
const WindowLayout = preload("res://scripts/views/window_layout.gd")
const Framework = preload("res://tests/test_framework.gd")
const AchievementArtTests = preload("res://tests/ui/test_achievement_art.gd")
const IconTests = preload("res://tests/ui/test_icon_animations.gd")
const MotionTests = preload("res://tests/ui/test_ui_motion.gd")
const SceneTests = preload("res://tests/ui/test_ui_scenes.gd")
const HDAssetTests = preload("res://tests/sprites/test_hd_sprite_assets.gd")
const ActiveStyleTests = preload("res://tests/sprites/test_active_sprite_style.gd")
const TypographyTests = preload("res://tests/ui/test_typography.gd")
const PreviewTests = preload("res://tests/ui/test_character_previews.gd")
const ResidentTests = preload("res://tests/ui/test_camp_residents.gd")
const BattleView = preload("res://scripts/views/expedition_battle.gd")
const GrowthPanels = preload("res://tests/ui/test_growth_panels.gd")
const LobbyTests = preload("res://tests/gameplay/test_lobby.gd")
var failures := 0
var checks := 0
## 只跑某一组：`-- --only identity`（`--only=identity` 也行）。空串 = 全跑。
## 它只决定"跑哪些"，不改任何一条断言 —— 全量仍是提交前的唯一门禁。
var only := ""
## 同步用例表：[标签, 函数名]。标签要能一眼读出"这一组在守什么"，
## 因为 `--only` 就是按它筛的：identity / economy / expedition / battle / …
const SYNC_TESTS := [
	["window_layout", "_test_window_layout"],
	["idle_start", "_test_idle_start"],
	["economy", "_test_economy"],
	["economy", "_test_economy_test_mode"],
	["economy", "_test_economy_pollution"],
	["economy", "_test_economy_camp_output"],
	["combat", "_test_combat"],
	["party", "_test_party"],
	["offline", "_test_offline"],
	["growth", "_test_growth"],
	["economy_balance", "_test_economy_balance"],
	["walls", "_test_walls"],
	["prices", "_test_prices"],
	["unlocks", "_test_unlocks"],
	["slots_repair", "_test_slots_repair"],
	["materials", "_test_materials"],
	["talent", "_test_talent"],
	["art_binding", "_test_art_binding"],
	["achievements", "_test_achievements"],
	["migration", "_test_migration"],
	["expedition", "_test_expedition"],
	["expedition_ladder", "_test_expedition_ladder"],
	["battle_sync", "_test_battle_sync"],
	["battle_feedback", "_test_battle_feedback"],
	["battle_animation", "_test_battle_animation"],
	["expedition_payout", "_test_expedition_payout"],
	["expedition_abort", "_test_expedition_abort"],
	["identity", "_test_party_identity"],
	["idle_squads", "_test_idle_squads"],
	["saves", "_test_saves"],
	["gear_items", "_test_gear_items"],
	["tuning", "_test_tuning"],
]

## 阶梯标定用的养成档位：每档是 (等级, 强化)。
## 把两个轴合并成一个"成本序号"，才能比较"这一关比上一关贵多少"。
const LADDER_TIERS := [[1, 0], [5, 0], [10, 2], [14, 5], [17, 8], [20, 10], [26, 10], [35, 10]]

func _initialize() -> void:
	only = _arg_value("--only")
	call_deferred("_run")


## 读 `-- --only xxx`。写成独立函数是为了让 `_initialize` 保持两行。
func _arg_value(flag: String) -> String:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		var arg := String(args[i])
		if arg.begins_with(flag + "="):
			return arg.substr(flag.length() + 1)
		if arg == flag and i + 1 < args.size():
			return String(args[i + 1])
	return ""


## 这个组要不要跑。空筛选 = 全跑；否则按标签包含匹配（`--only expedition` 会跑
## expedition / expedition_ladder / expedition_payout / expedition_abort 四组）。
func _wants(tag: String) -> bool:
	return only.is_empty() or tag.find(only) >= 0

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: " + description)

func advance(model: RefCounted, seconds: float) -> void:
	for i in range(int(seconds * 20)):
		model.tick(0.05)

func _run() -> void:
	print("TESTS: start%s" % ("" if only.is_empty() else " (only=%s)" % only))
	for entry in SYNC_TESTS:
		var tag := String(entry[0])
		if _wants(tag):
			call(String(entry[1]))
	if _wants("framework"):
		Framework.new().run(self, check)
	# 界面那一批要 await，写不进上面的表里；它们统一挂在 "ui" 这个标签下。
	if _wants("ui"):
		await PreviewTests.new().run(self, check)
		await SceneTests.new().run(self, check)
		await LobbyTests.new().run(self, check)
		await GrowthPanels.new().run(self, check)
		await ResidentTests.new().run(self, check)
		await MotionTests.new().run(self, check)
		AchievementArtTests.new().run(self, check)
		await IconTests.new().run(self, check)
		TypographyTests.new().run(self, check)
		ActiveStyleTests.new().run(self, check)
		HDAssetTests.new().run(self, check)
	# 单测同样会在 user:// 里建临时存档；跑完自己收拾，别让它们越攒越多。
	for file in DirAccess.get_files_at("user://"):
		var name := String(file)
		if name.begins_with("unit_test_") or name.begins_with("unit_achievement_") or name.begins_with("unit_talent_"):
			DirAccess.remove_absolute("user://" + name)
	print("RESULT: %d checks, %d failures" % [checks, failures])
	quit(failures)

func _test_window_layout() -> void:
	# Work areas exclude taskbars; negative origins cover displays left/above primary.
	for usable in [Rect2i(0, 0, 800, 560), Rect2i(0, 0, 1024, 728), Rect2i(0, 0, 1366, 728), Rect2i(0, 0, 1920, 1040), Rect2i(0, 0, 2560, 1400), Rect2i(0, 0, 3840, 2080), Rect2i(0, 0, 3440, 1400), Rect2i(0, 0, 5120, 1400), Rect2i(60, 40, 1860, 1040), Rect2i(-1080, -300, 1080, 1880), Rect2i(-2560, 40, 2560, 1400)]:
		for scale in [1.0, 1.25, 1.5, 2.0]:
			var plan := WindowLayout.plan(usable, scale)
			var fits: bool = usable.encloses(plan.dock) and usable.encloses(plan.management) and usable.encloses(plan.map) and usable.encloses(plan.dialog) and usable.encloses(plan.floating) and usable.encloses(plan.concealed)
			var accessible: bool = plan.management.size.x / plan.scale >= 759 and plan.management.size.y / plan.scale >= 299
			check(fits and accessible and plan.management.end.y < plan.dock.position.y, "window layout fits %s at %d%% without overlapping dock" % [usable, scale * 100])
			check(plan.dock.position.x == usable.position.x and plan.dock.end == usable.end, "camp spans the full usable width and touches the bottom at %s / %d%%" % [usable, scale * 100])
			check(plan.dock_canvas == Vector2i(1280, 160) and absf(float(plan.dock.size.x) / 8.0 - plan.dock.size.y) <= 0.5, "camp retains its fixed 8:1 ratio across displays and DPI at %s / %d%%" % [usable, scale * 100])
			var uniform := true
			for fraction in [0.85, 0.7, 0.5]:
				var reduced := WindowLayout.plan(usable, scale, true, fraction)
				uniform = uniform and reduced.dock_canvas == plan.dock_canvas and usable.encloses(reduced.dock)
				uniform = uniform and absf(reduced.dock.size.x - plan.dock.size.x * fraction) <= 1 and absf(reduced.dock.size.y - plan.dock.size.y * fraction) <= 1
				uniform = uniform and reduced.dock.end.y == usable.end.y and absi(reduced.dock.get_center().x - usable.get_center().x) <= 1
			check(uniform, "manual camp sizing preserves the composition and scales both axes at %s / %d%%" % [usable, scale * 100])
	var native := WindowLayout.plan(Rect2i(0, 0, 1920, 1040), 1.0)
	var retina := WindowLayout.plan(Rect2i(0, 0, 3840, 2080), 2.0)
	check(retina.management.size == native.management.size * 2 and retina.dock.size == native.dock.size * 2, "4K 200% preserves logical text and button sizes")
	check(native.floating.size == Vector2i(360, 208) and retina.floating.size == native.floating.size * 2, "floating window keeps notification-sized logical dimensions at high DPI")
	var other := WindowLayout.plan(Rect2i(-1280, 0, 1280, 984), 1.5, false)
	check(other.management_bounds.end.y > other.dock.position.y, "independent monitor does not reserve space for another monitor's dock")
	var recovered := WindowLayout.clamp_position(Vector2i(-1900, -400), Vector2i(1000, 500), Rect2i(0, 40, 1366, 688))
	check(Rect2i(0, 40, 1366, 688).encloses(Rect2i(recovered, Vector2i(1000, 500))), "lost monitor position recovers inside remaining work area")

func _test_idle_start() -> void:
	var model := Model.new()
	check(not model.running and not model.battle_started and model.allies.is_empty() and model.enemies.is_empty(), "default model waits for explicit expedition start")
	model.state.stage = 4
	model.state.wins = 7
	model.state.gold = 1000
	var restored := Model.new()
	restored.state = model.state.duplicate(true)
	restored.tick(Data.CAMP_PERIOD)
	check(restored.state.stage == 4 and restored.state.wins == 7 and restored.combat_clock == 0, "loading progress and waiting cannot advance combat")
	check(restored.state.gold == 1000 + Data.camp_gold(1), "idle camp still produces without combat rewards")
	check(restored.select_region(0) and not restored.battle_started, "selecting a region does not start an idle battle")
	# 法师挂在"露米 Lv.8 ＋ 营火 Lv.4"后面（见 Data.UNLOCKS），这里把门槛推上去。
	restored.member_by_id("cleric").level = 8
	restored.state.camp = 4
	restored.recruit("mage")
	check(restored.toggle_party("mage") and not restored.battle_started and restored.enemies.is_empty(), "editing roster does not initialize battle")
	restored.running = true
	advance(restored, 10)
	check(restored.state.wins == 7 and restored.combat_clock == 0, "running flag alone cannot bypass preparation")
	restored.begin_battle()
	check(restored.battle_started and restored.running and not restored.enemies.is_empty(), "explicit battle entry initializes legacy simulation")
	restored.stop_battle()
	advance(restored, 10)
	check(not restored.battle_started and not restored.running and restored.enemies.is_empty() and restored.state.wins == 7, "stop clears battle without changing saved progression")

func _test_economy() -> void:
	var model := Model.new(true)
	# 价格整体乘了 PRICE_SCALE（见 Data），开局那点金币不够升一级，先补足。
	model.state.gold = Data.level_cost({"id": "knight", "level": 1}) + 500
	var previous: int = model.state.gold
	check(model.upgrade("knight"), "upgrade succeeds with sufficient gold")
	check(model.state.gold == previous - Data.level_cost({"id": "knight", "level": 1}) and model.member_by_id("knight").level == 2, "upgrade charges exact cost once")
	model.state.gold = 0
	var before: Dictionary = model.state.duplicate(true)
	check(not model.upgrade("ranger") and model.state == before, "unaffordable upgrade leaves state unchanged")
	var wood_cost := Data.forge_amount({"id": "ranger", "gear": 0})
	var gold_cost := Data.forge_gold_cost({"id": "ranger", "gear": 0})
	model.state.wood = wood_cost
	model.state.gold = gold_cost
	check(model.forge("ranger") and model.state.wood == 0 and model.state.gold == 0,
		"forge spends wood and gold at exact balance")
	model.state.gold = 1000
	check(not model.forge("ranger") and model.member_by_id("ranger").gear == 1,
		"forge rejects insufficient materials even with gold")
	model.state.wood = 1000
	model.state.gold = gold_cost - 1
	check(not model.forge("ranger") and model.member_by_id("ranger").gear == 1,
		"forge rejects insufficient gold even with materials")
	# 招募改成刺客（工会锁在"莱恩 Lv.5"后面）；法师要走露米 Lv.8，会把下面营火用例的起手等级弄脏。
	# 刺客是第 4 种职业，所以营火得先到 Lv.4（职业容量 3 → 4），招完再退回去测扩建价目。
	model.member_by_id("knight").level = 5
	model.state.camp = 4
	model.state.gold = Data.recruit_cost(3)
	check(model.recruit("rogue") and model.state.gold == 0, "recruit spends the advertised amount")
	check(not model.recruit("rogue") and model.state.roster.size() == 4, "duplicate recruitment rejected")
	check(not model.recruit("unknown"), "unknown class rejected")
	model.state.camp = 1
	model.state.gold = Data.camp_upgrade_gold(1)
	model.state.wood = Data.camp_upgrade_wood(1)
	model.state.materials.iron = Data.camp_upgrade_iron(1)
	check(model.upgrade_camp() and model.state.camp == 2 and model.state.gold == 0 and model.state.wood == 0 and model.material_amount("iron") == 0,
		"camp upgrade charges gold, wood and iron")
	model.state.gold = 100000000
	model.state.wood = 100000000
	model.state.materials.iron = 100000000
	# 等级硬墙跟着营火走：营火推到很高时，上限撞到绝对上限 MAX_LEVEL。
	model.state.camp = 60
	model.member_by_id("knight").level = Data.level_cap(60)
	model.member_by_id("knight").gear = Data.MAX_GEAR
	check(not model.upgrade("knight") and not model.forge("knight"), "level and gear caps enforced")
	# 营火天花板挂在区域进度上：一分钱都不缺，只要没通关区域就一级都扩不了。
	model.state.gold = 100000000
	model.state.wood = 100000000
	model.state.materials.iron = 100000000
	model.state.camp = Data.camp_cap(0)
	check(model.camp_at_cap() and not model.upgrade_camp(),
		"camp ceiling: a full purse cannot push past the region's ceiling")
	check(String(model.availability("camp").reason).contains("通关"),
		"camp ceiling: the refusal names the cure (clear the region) instead of quoting a price")
	# 通关一个区域，天花板抬一档，同一笔钱立刻又能花了。
	model.state.unlocked = 1
	check(not model.camp_at_cap() and model.upgrade_camp() and model.state.camp == Data.camp_cap(0) + 1,
		"camp ceiling: clearing a region lifts the ceiling by one step")

func _test_combat() -> void:
	var model := Model.new(true)
	model.state.auto_advance = false
	advance(model, 35)
	check(model.state.wins >= 1 and model.state.gold > Data.starting_state().gold, "starter team wins and gains loot")
	check(model.state.stage == 1 and model.state.region == 0, "farming repeats same stage")
	model.running = false
	var health: int = model.allies[0].health
	var gold: int = model.state.gold
	# 从干净的周期起点开始数，否则前面几十秒的余量会混进下面的"两跳"里。
	# 多给 1 秒：advance 是 6000 次 0.05 累加，浮点误差会让"正好 300 秒"差一点点。
	model.camp_clock = 0.0
	advance(model, Data.CAMP_PERIOD * 2.0 + 1.0)
	check(model.allies[0].health == health, "pause stops combat")
	check(model.state.gold == gold + Data.camp_gold(int(model.state.camp)) * 2, "camp produces while combat paused")
	var faster := Model.new(true)
	var normal := Model.new(true)
	faster.speed = 2
	normal.running = false
	faster.running = false
	advance(faster, 10)
	advance(normal, 10)
	check(faster.state.gold == normal.state.gold, "battle speed does not multiply passive production")
	model = Model.new(true)
	for member in model.state.roster:
		member.level = 30
	# 区域决斗的门槛：进度满 + 追随者够。追随者只来自首次通关，所以这里直接铺一份"前 3 关都通过"的记录。
	model.state.progress = {"0": Data.PROGRESS_FULL}
	model.state.cleared = ["r1_s1", "r1_s2", "r1_s3"]
	model.state.stage = Data.DUEL_STAGE
	check(model.duel_ready(), "the region duel unlocks only with a full bar and enough followers")
	model.begin_battle()
	advance(model, 10)
	check(model.state.unlocked >= 1 and model.state.region >= 1, "boss victory unlocks and advances region")
	check(not model.select_region(3) and not model.select_region(-1), "invalid regions rejected")
	# 门槛没到就别把人丢进决斗：开场拦回第 4 关，而不是让玩家白打一场必败的首领战。
	var gated := Model.new()
	gated.state.stage = Data.DUEL_STAGE
	gated.begin_battle()
	check(gated.state.stage == Data.DUEL_STAGE - 1, "an unqualified duel falls back to the last challenge stage")
	model = Model.new(true)
	check(not model.select_region(1), "locked regions rejected")
	model.state.region = 2
	model.state.unlocked = 2
	model.state.stage = 5
	model.state.party = ["ranger"]
	model.begin_battle()
	var saw_retreat := false
	for i in range(1200):
		model.tick(0.05)
		if model.rest > 3:
			saw_retreat = true
			break
	check(saw_retreat and model.state.wins == 0 and model.state.gold >= Data.starting_state().gold, "defeat preserves resources and enters recovery")
	advance(model, 8.5)
	check(model.allies[0].health > 0, "party revives automatically after retreat")
	var healer := Model.new(true)
	# 开局只派 2 人（营火 Lv.1 的派遣上限），这里显式把露米换进来再测治疗。
	healer.state.party = ["knight", "cleric"]
	healer.begin_battle()
	healer.allies[0].health = 30
	healer.allies[1].turns = 2
	healer.allies[1].timer = 0
	healer.tick(0.05)
	check(healer.allies[0].health > 30, "cleric heals the weakest living teammate")
	var mage := Model.new(true)
	mage.state.gold = 1000
	mage.member_by_id("cleric").level = 8
	mage.state.camp = 4
	mage.recruit("mage")
	mage.toggle_party("mage")
	mage.begin_battle()
	mage.allies[2].turns = 2
	mage.allies[2].timer = 0
	mage.tick(0.05)
	check(mage.enemies[1].health < mage.enemies[1].hp and mage.enemies[2].health < mage.enemies[2].hp, "mage skill damages multiple enemies")

func _test_party() -> void:
	var model := Model.new(true)
	model.state.gold = 10000
	# 开局编队 2 人（营火 Lv.1 的上限）：先拆到只剩 1 人，再验证"不能拆空"。
	check(model.toggle_party("ranger") and model.state.party.size() == 1, "can remove members")
	check(not model.toggle_party("knight"), "cannot remove last member")
	check(not model.toggle_party("mage"), "cannot deploy an unowned hero")
	check(model.toggle_party("cleric") and model.state.party.size() == 2, "camp 1 allows a second member")
	check(not model.toggle_party("ranger") and model.state.party.size() == 2,
		"camp 1 caps the party at two")

	# 三条容量曲线：派遣 2→3→4（封顶 4）、招募 4→5→6、职业 4→5→6。
	check(Data.party_cap(1) == 2 and Data.party_cap(4) == 3 and Data.party_cap(8) == 4 and Data.party_cap(99) == 4,
		"party capacity steps 2 -> 3 -> 4 with camp, never past 4")
	check(Data.roster_cap(1) == 4 and Data.roster_cap(6) == 5 and Data.roster_cap(12) == 6,
		"roster capacity steps 4 -> 5 -> 6 with camp")
	# 职业上限必须**不低于**人数上限：开局三个成员已经把 3 种职业占满，
	# 底数留在 3 就等于"大厅里的人一个都招不进来"。
	check(Data.job_cap(1) == 4 and Data.job_cap(4) == 5 and Data.job_cap(8) == 6,
		"job capacity steps 4 -> 5 -> 6 with camp")
	check(Data.job_cap(1) >= Data.roster_cap(1) and Data.job_cap(12) >= Data.roster_cap(12),
		"job capacity never gates tighter than the roster itself")
	model.state.camp = 3
	check(not model.toggle_party("ranger") and model.state.party.size() == 2,
		"camp 3 still caps the party at two")
	model.state.camp = 4
	check(model.toggle_party("ranger") and model.state.party.size() == 3, "camp 4 unlocks a third slot")

	# 法师与刺客各自的解锁门槛；刺客是第 5 种职业，要营火 Lv.8 才装得下。
	model.member_by_id("knight").level = 5
	model.member_by_id("cleric").level = 8
	model.state.gold = 100000
	model.state.camp = 8
	model.recruit("mage")
	model.recruit("rogue")
	check(model.roster_cap() == 5 and model.state.roster.size() == 5, "camp 8 lets the roster grow to five")
	check(model.toggle_party("mage") and model.state.party.size() == 4, "can deploy fourth member")
	check(not model.toggle_party("rogue") and model.state.party.size() == 4, "party limit enforced")

	# 招募上限要自己说出来：旅团满员时原因必须是"旅团已满"，而不是含糊地怪金币。
	var gated := Model.new()
	gated.state.gold = 100000
	gated.state.roster.append({"id": "mage", "archetype": "mage", "level": 1, "gear": 0,
		"broken": false, "awakened": false, "spec": "",
		"talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}})
	var reason := String(gated.availability("recruit", "rogue").reason)
	check(reason.contains("旅团已满"), "roster cap explains itself instead of hiding behind gold")

func _test_offline() -> void:
	var model := Model.new(true)
	model.state.last_seen = 1000
	# 周期改成 150 秒之后，"离线多久 = 几跳"必须一律从 Data.CAMP_PERIOD 推，
	# 不许再写死 30 —— 这条测试以前就是这么写死的，改周期时它第一个红。
	var two_ticks := int(Data.CAMP_PERIOD * 2.0)
	var result := model.apply_offline(1000 + two_ticks)
	check(result.gold == Data.camp_gold(1) * 2 and result.wood == Data.camp_wood(1) * 2, "two camp periods of offline time yield two ticks")
	check(model.apply_offline(1000 + two_ticks).gold == 0, "same timestamp cannot grant rewards twice")
	model.state.last_seen = 2000
	check(model.apply_offline(1000).gold == 0, "clock rollback never removes currency")
	check(model.apply_offline(2000).gold == 0, "clock rollback cannot re-award an elapsed interval")
	model.state.last_seen = 1000
	result = model.apply_offline(1000 + 86400)
	check(result.seconds == 28800 and result.gold == Data.camp_gold(1) * int(28800.0 / Data.CAMP_PERIOD), "offline rewards capped at eight hours")
	check(model.state.wins == 0, "offline rewards do not invent combat wins")

func _test_growth() -> void:
	# 1) 首级升级：扣费与属性变化
	var model := Model.new()
	model.state.gold = 5000
	model.state.wood = 5000
	var before := Data.stats({"id": "knight", "level": 1, "gear": 0})
	var upgraded: bool = model.upgrade("knight")
	check(upgraded, "growth: first upgrade succeeds")
	check(int(model.state.gold) == 5000 - Data.level_cost({"id": "knight", "level": 1}), "growth: the first upgrade charges exactly one level")
	var after := Data.stats({"id": "knight", "level": 2, "gear": 0})
	check(int(after.hp) == 231 and int(after.hp) > int(before.hp), "growth: level 2 raises hp 210 -> 231")
	check(int(after.def) == 8, "growth: armor grows 0.8 per level")

	# 2) 资源不足时不能升级，余额与等级都不变
	var poor := Model.new()
	poor.state.gold = Data.level_cost({"id": "knight", "level": 1}) - 1
	var blocked: Dictionary = poor.availability("upgrade", "knight")
	check(not blocked.ok and String(blocked.reason).begins_with("还差"), "growth: insufficient gold reports shortage")
	check(not poor.upgrade("knight") and int(poor.member_by_id("knight").level) == 1, "growth: failed upgrade changes nothing")

	# 3) v2：职业斜率决定满级差异，成本为指数
	var knight_max: float = float(Data.stats({"id": "knight", "level": 20, "gear": 0}).hp) / 210.0
	var mage_max: float = float(Data.stats({"id": "mage", "level": 20, "gear": 0}).hp) / 105.0
	check(knight_max > mage_max * 1.8, "growth: tank outgrows mage in hp by design (%.2f vs %.2f)" % [knight_max, mage_max])
	var knight_atk: float = float(Data.stats({"id": "knight", "level": 20, "gear": 0}).atk) / 15.0
	var mage_atk: float = float(Data.stats({"id": "mage", "level": 20, "gear": 0}).atk) / 30.0
	check(mage_atk > knight_atk * 1.8, "growth: mage outgrows tank in attack by design (%.2f vs %.2f)" % [mage_atk, knight_atk])
	check(Data.level_cost({"id": "rogue", "level": 20}) > Data.level_cost({"id": "rogue", "level": 10}) * 3,
		"growth: level cost is exponential, not linear")

	# 4) 等级是"指数墙 + 硬墙"：硬墙挂营火（营火 Lv.+5），封顶 MAX_LEVEL
	var gated := Model.new()
	gated.state.gold = 100000
	check(Data.level_cap(1) == 6 and Data.level_cap(10) == 15 and Data.level_cap(200) == Data.MAX_LEVEL,
		"growth: level cap follows the camp (+5) and stops at the absolute ceiling")
	gated.member_by_id("knight").level = 6
	var capped: Dictionary = gated.availability("upgrade", "knight")
	check(not capped.ok and String(capped.reason).contains("扩建营火"),
		"growth: the camp wall names its own cure instead of saying 'max level'")
	gated.state.camp = 10
	check(gated.availability("upgrade", "knight").ok, "growth: raising the camp re-opens the same upgrade")

	# 4b) 突破与专精：秘银驱动
	var rising := Model.new()
	rising.state.gold = 100000
	rising.member_by_id("knight").level = 4
	check(not rising.availability("breakthrough", "knight").ok, "growth: breakthrough needs level 5")
	rising.member_by_id("knight").level = 5
	check(String(rising.availability("breakthrough", "knight").reason).contains("秘银"),
		"growth: breakthrough is gated by metal, not gold")
	rising.state.metals = 1
	check(rising.breakthrough("knight") and rising.member_by_id("knight").broken,
		"growth: breakthrough consumes metal and unlocks spec")
	check(int(rising.state.metals) == 0, "growth: breakthrough spends exactly one metal")
	check(rising.availability("spec", "knight@bulwark").ok, "growth: spec becomes available after breakthrough")
	check(rising.specialize("knight", "bulwark"), "growth: spec choice applies")
	var tank_plain := int(Data.stats({"id": "knight", "level": 10, "gear": 0}).hp)
	var tank_bulwark := int(Data.stats({"id": "knight", "level": 10, "gear": 0, "spec": "bulwark"}).hp)
	check(tank_bulwark > tank_plain, "growth: bulwark raises hp (%d -> %d)" % [tank_plain, tank_bulwark])
	var sniper := StatMapper.definition("ranger", {"id": "ranger", "level": 10, "gear": 0, "spec": "sniper"})
	check(is_equal_approx(float(sniper.range), 4.5),
		"growth: ranger sniper extends range to 4.5 (4.2 + one hurt radius)")
	var flame := StatMapper.definition("mage", {"id": "mage", "level": 10, "gear": 0, "spec": "flame"})
	check(is_equal_approx(float(flame.aoe_radius), 1.1), "growth: mage flame widens splash to 1.1")

	# 5) 强化：吃的是该角色自己的材料线（刺客 = 兽皮），花费指数增长，每 2 级缩短攻击间隔
	var forged := Model.new()
	forged.state.wood = 5000
	forged.state.gold = 5000
	forged.state.roster.append({"id": "rogue", "level": 1, "gear": 0, "broken": false, "awakened": false, "spec": ""})
	forged.state.materials.hide = 5000
	var interval_before := float(Data.stats({"id": "rogue", "level": 1, "gear": 0}).interval)
	check(forged.forge("rogue") and forged.forge("rogue"), "growth: two forges succeed")
	check(int(forged.material_amount("hide")) == 5000 - Data.forge_amount({"id": "rogue", "gear": 0}) - Data.forge_amount({"id": "rogue", "gear": 1}),
		"growth: rogue pays its own hide line for both forges, not wood")
	check(int(forged.state.wood) == 5000, "growth: a non-ranger's forge never touches wood")
	check(int(forged.state.gold) == 5000 - Data.forge_gold_cost({"id": "rogue", "gear": 0}) - Data.forge_gold_cost({"id": "rogue", "gear": 1}),
		"growth: forging charges gold on top of the material line")
	var interval_after := float(Data.stats({"id": "rogue", "level": 1, "gear": 2}).interval)
	check(interval_after < interval_before and is_equal_approx(interval_after, 1.15),
		"growth: gear +2 shortens attack interval to 1.15s")

	# 6) 存档往返后成长状态不变
	var exported: Dictionary = forged.export_state()
	var restored := Model.new()
	restored.restore_state(exported)
	check(int(restored.member_by_id("rogue").gear) == 2, "growth: restore keeps forge level")
	check(Data.stats(restored.member_by_id("rogue")) == Data.stats({"id": "rogue", "level": 1, "gear": 2}),
		"growth: restore reproduces the same stats")

	# 7) 属性映射：1 级 0 强化必须与战斗基准完全一致
	var baseline: Dictionary = StatMapper.baseline("tank")
	var mapped: Dictionary = StatMapper.definition("knight", {"id": "knight", "level": 1, "gear": 0})
	check(mapped == baseline, "growth: level 1 mapping equals the battle baseline")
	var maxed: Dictionary = StatMapper.definition("knight", {"id": "knight", "level": 20, "gear": 10})
	check(float(maxed.hp) > float(baseline.hp) * 5.0, "growth: maxed knight exceeds 5x baseline hp")
	check(is_equal_approx(float(maxed.range), float(baseline.range)),
		"growth: range stays a class constant, never grows")
	check(StatMapper.battle_class("cleric") == "mage", "growth: cleric borrows the mage behaviour template")


## 职业锁 **已停用**（2026-10-28）：大厅曾经刷出三个全是"未解锁"的职业，
## 一个都招不了，而"换一批"只换名字不换职业，玩家刷一百次还是那三张灰卡。
##
## 这组断言现在守两件事：
## 1) 没有任何职业会被锁住 —— 大厅里出现的人一定招得动；
## 2) 六个槽位的职业永远是一个排列 —— 重复职业会让旅团按立绘建卡时互相顶掉
##    （表现就是编队条上有人灰着、旅团名单少一个人）。
func _test_unlocks() -> void:
	var model := Model.new()
	for hero in Data.HEROES:
		var id := String(hero.id)
		check(model.hero_unlocked(id) and not model.hero_locked(id),
			"recruit: %s is recruitable from the start" % id)
	var blocked := 0
	for row in model.lobby():
		if not bool(row.get("unlocked", true)):
			blocked += 1
	check(blocked == 0, "recruit: every candidate in the lobby is actually recruitable")
	var seen := {}
	var unique := true
	for slot_id in Data.SLOTS:
		var archetype := model.archetype_of(String(slot_id))
		unique = unique and not seen.has(archetype)
		seen[archetype] = true
	check(unique and seen.size() == Data.SLOTS.size(),
		"recruit: the six slots always hold six different archetypes")
	# 只剩两道真门：营火名额与金币。
	model.state.gold = Data.recruit_cost(model.state.roster.size())
	check(model.recruit("mage"), "recruit: an unowned archetype can be recruited with enough gold")
	model.state.gold = 0
	check(not model.recruit("rogue"), "recruit: gold is still a real gate")
	var snap: Dictionary = model.snapshot()
	var leftovers := 0
	for row in snap.members.values():
		if not bool(row.unlocked) or not String(row.unlock_text).is_empty():
			leftovers += 1
	check(leftovers == 0, "snapshot: no member carries a leftover unlock requirement")


## 槽位纠错与"换一批"的边界。
##
## 背景：refresh_lobby 曾经重掷**职业**，掷出过"两个槽位同职业"的脏档。
## 旅团界面是按立绘建卡的，重复职业会互相顶掉 —— 表现就是编队条上有人灰着、
## 旅团名单少一个人（露米那个 bug）。这组断言把这个回归钉死。
func _test_slots_repair() -> void:
	var model := Model.new()
	var member_ids: Array = []
	for member in model.state.roster:
		member_ids.append(String(member.id))
	var open: Array = []
	for slot_id in Data.SLOTS:
		if not member_ids.has(String(slot_id)):
			open.append(String(slot_id))
	var broken: Dictionary = (model.state.slots as Dictionary).duplicate(true)
	# 造脏：把两个没入队的槽位改成和成员一样的职业。
	broken[open[0]]["archetype"] = model.archetype_of(String(member_ids[0]))
	broken[open[1]]["archetype"] = model.archetype_of(String(member_ids[1]))
	var dirty: Dictionary = model.state.duplicate(true)
	dirty["slots"] = broken

	var restored := Model.new()
	restored.restore_state(dirty)
	var seen := {}
	for slot_id in Data.SLOTS:
		seen[String(restored.archetype_of(String(slot_id)))] = true
	check(seen.size() == Data.SLOTS.size(),
		"slots: loading a corrupted save repairs the archetypes back into a permutation")
	var kept := true
	for member_id in member_ids:
		kept = kept and restored.archetype_of(String(member_id)) == model.archetype_of(String(member_id))
	check(kept, "slots: repairing never changes an existing member's archetype")

	# 换一批：只换名字与天赋，职业一个都不许动。
	var before := {}
	for slot_id in Data.SLOTS:
		before[String(slot_id)] = restored.archetype_of(String(slot_id))
	restored.state.gold = Data.LOBBY_REFRESH_COST + 10
	check(restored.refresh_lobby(), "lobby: a refresh goes through")
	var stable := true
	for slot_id in Data.SLOTS:
		stable = stable and String(before[String(slot_id)]) == restored.archetype_of(String(slot_id))
	check(stable, "lobby: 换一批 rerolls names and talents only, never archetypes")
	var names := {}
	var clashes := 0
	for slot_id in Data.SLOTS:
		var name := Data.slot_name(restored.state.slots, String(slot_id))
		if names.has(name):
			clashes += 1
		names[name] = true
	check(clashes == 0, "lobby: a refresh never hands out a name someone else already has")


## 天赋：离散档位、三项独立、随人固定、档位受营火门槛、刷新收费、入队锁定、乘在最终倍率上。
func _test_talent() -> void:
	# 1) 离散：任何一次 roll 都必须正好落在某一档的倍率上，不存在档内小数。
	#    这是"档位化"的全部意义——界面能说"这是出众档"，玩家读得懂。
	var grid := {}
	for tier in Data.TALENT_TIERS:
		grid[float(tier.mult)] = true
	var on_grid := true
	for hero in Data.HEROES:
		for attempt in range(150):
			var talent := Data.roll_talent(String(hero.id), attempt, 10)
			for key in Data.TALENT_KEYS:
				on_grid = on_grid and grid.has(float(talent[key]))
	check(on_grid, "talent: every roll lands exactly on a tier, never between two")

	# 2) 随人：同一 (hero_id, attempt) 永远得到同一组倍率。
	var first := Data.roll_talent("ranger", 3, 10)
	var second := Data.roll_talent("ranger", 3, 10)
	check(first == second, "talent: the same hero and attempt always roll the same numbers")
	check(Data.roll_talent("ranger", 4, 10) != first, "talent: refreshing rolls a different set")
	check(Data.roll_talent("mage", 3, 10) != first, "talent: different heroes get different rolls")

	# 3) 营火门槛：档位进池子是分级的，营火不够时高档位**根本抽不到**。
	check(Data.talent_pool(1).size() == 2 and Data.talent_pool(3).size() == 3
		and Data.talent_pool(6).size() == 4 and Data.talent_pool(10).size() == 5,
		"talent: each camp milestone widens the draw pool by one tier")
	var capped := true
	for hero in Data.HEROES:
		for attempt in range(300):
			var talent := Data.roll_talent(String(hero.id), attempt, 1)
			for key in Data.TALENT_KEYS:
				capped = capped and float(talent[key]) <= float(Data.TALENT_TIERS[1].mult) + 0.001
	check(capped, "talent: a level-1 camp physically cannot roll above 普通")
	var gate: Dictionary = Data.next_talent_gate(1)
	check(int(gate.get("camp", 0)) == 3, "talent: the UI can name the next camp needed for a better tier")
	check(Data.next_talent_gate(10).is_empty(), "talent: at camp 10 the whole staircase is open")

	# 4) 保底：三项全落偏弱会让人觉得"这个角色废了"，所以至少抬一项到普通。
	var all_weak := 0
	for hero in Data.HEROES:
		for attempt in range(400):
			var talent := Data.roll_talent(String(hero.id), attempt, 1)
			var weak := 0
			for key in Data.TALENT_KEYS:
				if float(talent[key]) < 1.0:
					weak += 1
			if weak == 3:
				all_weak += 1
	check(all_weak == 0, "talent: the floor stops a hero from rolling three 偏弱 stats")

	# 5) 分布形状：档位频率是严格阶梯，出众以上稀少但不是不存在。
	var counts := {}
	var samples := 0
	for hero in Data.HEROES:
		for attempt in range(600):
			var talent := Data.roll_talent(String(hero.id), attempt, 10)
			for key in Data.TALENT_KEYS:
				var id := Data.talent_tier_id(float(talent[key]))
				counts[id] = int(counts.get(id, 0)) + 1
				samples += 1
	var plain_rate := float(int(counts.get("plain", 0))) / float(samples)
	var rare_rate := float(int(counts.get("great", 0)) + int(counts.get("peerless", 0))) / float(samples)
	check(int(counts.get("weak", 0)) > int(counts.get("plain", 0))
		and int(counts.get("plain", 0)) > int(counts.get("good", 0))
		and int(counts.get("good", 0)) > int(counts.get("great", 0))
		and int(counts.get("great", 0)) > int(counts.get("peerless", 0)),
		"talent: tier frequency is a strict staircase, each tier rarer than the one below")
	check(plain_rate >= 0.28 and plain_rate <= 0.50,
		"talent: most single stats sit on 普通 (got %.0f%%)" % (plain_rate * 100.0))
	check(rare_rate >= 0.03 and rare_rate <= 0.14,
		"talent: 出众 and above stay a real but small surprise (got %.1f%%)" % (rare_rate * 100.0))

	# 6) 刷新与锁定：每天第一次免费，之后 20 金币；入队后锁死。
	var model := Model.new()
	model.state.talent_free_at = 0
	var mage_before := model.talent_of("mage").duplicate(true)
	model.state.gold = 100
	var attempt_before := model.talent_attempt("mage")
	check(model.talent_free_ready(), "talent: a fresh save has its daily free reroll in hand")
	check(model.refresh_talent("mage") and int(model.state.gold) == 100 and not model.talent_free_ready(),
		"talent: the daily free reroll costs nothing and is consumed")
	check(model.talent_attempt("mage") == attempt_before + 1, "talent: a refresh counts as one more attempt")
	check(model.talent_of("mage") != mage_before, "talent: a refresh replaces the three multipliers")
	check(model.refresh_talent("mage") and int(model.state.gold) == 100 - Data.TALENT_REFRESH_COST,
		"talent: the second reroll that day costs exactly the configured gold")
	model.state.gold = 0
	check(not model.refresh_talent("mage"), "talent: a paid refresh needs gold")
	model.state.gold = 100
	check(not model.refresh_talent("knight"), "talent: a recruited member is locked in for good")
	check(not model.availability("talent", "knight").ok, "talent: the action reports why a locked member cannot reroll")

	# 7) 费用：天赋档位进费用，所以"带最强的四个"不再是唯一解。
	var plain_row := {"id": "knight", "talent": {"hp": 1.00, "atk": 1.00, "spd": 1.00}}
	var peerless_row := {"id": "knight", "talent": {"hp": 1.18, "atk": 1.00, "spd": 1.00}}
	check(Data.member_cost(plain_row) == int(Data.HERO_COST.knight),
		"talent: a plain member costs exactly the class base")
	check(Data.member_cost(peerless_row) == int(Data.HERO_COST.knight) + int(Data.TALENT_COST_BONUS.peerless),
		"talent: a 绝世 member costs more to field, which is the point of the budget")

	# 8) 高等级同样乘天赋：倍率是相对值，不会被等级稀释。
	var plain := {"id": "ranger", "level": 20, "gear": 0,
		"talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}}
	var gifted := {"id": "ranger", "level": 20, "gear": 0,
		"talent": {"hp": 1.12, "atk": 1.12, "spd": 1.05}}
	var plain_mult: Dictionary = Data.growth_multipliers(plain)
	var gifted_mult: Dictionary = Data.growth_multipliers(gifted)
	check(is_equal_approx(float(gifted_mult.hp), float(plain_mult.hp) * 1.12),
		"talent: hp multiplies the final growth, so Lv.20 keeps the full 12%")
	check(is_equal_approx(float(gifted_mult.damage), float(plain_mult.damage) * 1.12),
		"talent: damage multiplies the final growth at any level")
	check(float(gifted_mult.interval) < float(plain_mult.interval),
		"talent: a higher agility stat shortens the attack interval")

	# 9) 存档往返保留天赋表与成员倍率。
	var store := SaveStore.new("user://unit_talent_%d.json" % Time.get_ticks_usec())
	check(store.write(model.state) == OK, "talent: a save carrying talents writes")
	var reloaded := store.read()
	var reloaded_mage: Dictionary = reloaded.get("talents", {}).get("mage", {})
	check(is_equal_approx(float(reloaded_mage.get("hp", 0.0)), float(model.state.talents.mage.hp))
		and int(reloaded_mage.get("attempt", -1)) == int(model.state.talents.mage.attempt),
		"talent: the unrecruited talent table round-trips")
	check(float(reloaded.roster[0].talent.hp) == float(model.state.roster[0].talent.hp),
		"talent: a recruited member's multipliers round-trip")
	check(int(reloaded.get("talent_free_at", -1)) == int(model.state.talent_free_at),
		"talent: the daily free reroll timer round-trips")
	DirAccess.remove_absolute(store.path)
	for suffix in [".bak", ".tmp"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(store.path + suffix)


## 材料：木材是营地通用工料，其余五种只喂一个职业，而且只有招到那个职业才产出。
func _test_materials() -> void:
	var model := Model.new()
	# 专属料比金币/木材慢：营地每 30 秒结算一次，专属料每 3 次才产一份（= 90 秒）。
	model.tick(Data.CAMP_PERIOD)
	check(int(model.material_amount("iron")) == 0, "material: the guard's line waits for its own slower cycle")
	model.tick(Data.CAMP_PERIOD * 2.0)
	check(int(model.material_amount("iron")) == 1, "material: the guard's line produces iron once the guard is on the roster")
	check(int(model.material_amount("ash")) == 1, "material: the priest's line produces ash")
	for mat_id in ["hide", "dust", "amber"]:
		check(int(model.material_amount(mat_id)) == 0, "material: %s stays at zero while nobody of that class is hired" % mat_id)
	check(int(model.state.wood) == Data.starting_state().wood + 3 * Data.camp_wood(1), "material: wood still comes from the camp itself")

	# 各吃各的线：游侠吃木材，守卫吃铁锭，互不挪用。
	model.state.wood = 1000
	model.state.materials.iron = 1000
	model.state.gold = 1000
	var wood_row := {"id": "ranger", "gear": 0}
	var iron_row := {"id": "knight", "gear": 0}
	var wood_need := Data.forge_amount(wood_row)
	var gold_need := Data.forge_gold_cost(wood_row)
	check(model.forge("ranger") and int(model.state.wood) == 1000 - wood_need, "material: the ranger pays wood")
	check(int(model.state.gold) == 1000 - gold_need, "material: forging also charges gold")
	check(model.forge("knight") and int(model.material_amount("iron")) == 1000 - Data.forge_amount(iron_row),
		"material: the guard pays iron, not wood")
	check(int(model.state.wood) == 1000 - wood_need, "material: forging the guard leaves the ranger's wood alone")
	check(int(model.state.gold) == 1000 - gold_need * 2, "material: gold is charged per forge regardless of the line")

	# 招到刺客才开始产兽皮：解锁一个职业 = 打通一条材料线。
	# 刺客是第 4 种职业，营火要先到 Lv.4；测完把营火退回 Lv.1，好让下面的扩建价目从 Lv.1 起算。
	model.member_by_id("knight").level = 5
	model.state.camp = 4
	model.state.gold = 1000
	model.recruit("rogue")
	model.tick(Data.CAMP_PERIOD * 3.0)
	check(int(model.material_amount("hide")) == 1, "material: hiring the assassin starts the hide line")

	# 营火扩建也从 Lv.2 起要铁锭
	model.state.camp = 1
	model.state.gold = 1000
	model.state.wood = 1000
	model.state.materials.iron = 0
	check(not model.upgrade_camp(), "material: camp expansion refuses without the guard's iron")
	model.state.materials.iron = Data.camp_upgrade_iron(1)
	check(model.upgrade_camp(), "material: camp expansion proceeds once the iron is there")

	# 存档：材料是后加字段，缺失按 0 处理，不会判成损坏
	var exported: Dictionary = model.export_state()
	var restored := Model.new()
	restored.restore_state(exported)
	check(int(restored.material_amount("iron")) == int(model.material_amount("iron")), "material: round-trip keeps the counts")
	var legacy := exported.duplicate(true)
	legacy.erase("materials")
	var validated: Dictionary = SaveStore.validate(legacy)
	check(not validated.is_empty() and int(validated.materials.iron) == 0,
		"material: a save written before materials existed still loads")

## 玩法与美术的接缝守卫：界面上成员是靠 hero.visual_id 绑到 catalog.json 的卡面上的。
## 这一条以前没人守，合并 main 之后 6 个角色全都没了 visual_id，界面上属性表全是「—」、
## 「已编队」列表空着、突破/专精/觉醒三个按钮根本点不进去，但所有测试都是绿的。
func _test_art_binding() -> void:
	var raw := FileAccess.get_file_as_string("res://assets/animations/characters/catalog.json")
	var parsed: Variant = JSON.parse_string(raw)
	check(parsed is Dictionary, "art: catalog.json 可解析")
	if not parsed is Dictionary:
		return
	var catalog: Dictionary = parsed
	var visuals := {}
	for role in catalog.get("roles", []):
		visuals[str(role.id)] = true
	check(visuals.size() > 0, "art: 美术目录里至少有一个角色")
	var used := {}
	for hero in Data.HEROES:
		var id := String(hero.id)
		var visual_id := Data.visual_of(id)
		check(not visual_id.is_empty() and visuals.has(visual_id), "art: %s 的 visual_id 指向存在的美术资源（%s）" % [id, visual_id])
		check(not used.has(visual_id), "art: %s 的 visual_id 没有被别的角色占用（%s）" % [id, visual_id])
		used[visual_id] = true
	check(used.size() == Data.HEROES.size(), "art: 每个角色都有独立的美术绑定")


func _test_achievements() -> void:
	var model := Model.new()
	check(model.state.achievements.is_empty(), "achievement: a fresh crew starts with none unlocked")
	model.state.gold = 200000
	model.state.wood = 200000
	model.state.materials.iron = 200000
	model.state.camp = 10
	for i in range(4):
		model.execute("upgrade", "knight")
	check(model.state.achievements.has("level_5"), "achievement: reaching level 5 unlocks the milestone")
	var unique := {}
	for id in model.state.achievements:
		unique[id] = true
	check(unique.size() == model.state.achievements.size(), "achievement: unlocked list never duplicates an id")
	var before_count: int = model.state.achievements.size()
	model.execute("upgrade", "knight")
	check(model.state.achievements.size() >= before_count, "achievement: further progress keeps earlier unlocks")
	check(model.state.achievements.has("camp_10"), "achievement: camp level 10 recognised on the next check")

	for i in range(5):
		model.execute("forge", "knight")
	check(model.state.achievements.has("gear_5"), "achievement: gear +5 unlocks")

	# all_level_10 不能在队伍参差时误会解锁
	var mixed := Model.new()
	check(not Achievements.evaluate(mixed.state).any(func(row): return row.id == "all_level_10" and row.done),
		"achievement: all-members milestone stays locked while levels differ")

	var spent := Data.starting_state()
	spent.gold = 0
	spent.achievements = ["gold_10000"]
	check(Achievements.evaluate(spent).any(func(row): return row.id == "gold_10000" and row.done),
		"achievement: spending gold never relocks an earned milestone")
	check(Achievements.newly_unlocked(spent, spent.achievements).is_empty(),
		"achievement: retained unlocks cannot emit duplicate notifications")

	# 未知 id 不能写进存档
	var tampered := Data.starting_state()
	tampered.achievements = ["level_5", "not_a_real_achievement"]
	check(SaveStore.validate(tampered).is_empty(), "achievement: unknown ids are rejected by the save validator")

	# 每条成就都必须写明阶段与奖励：以后加一条忘了写 reward，这里先红。
	var missing: Array[String] = []
	var stages := {}
	for entry in Data.ACHIEVEMENT_STAGES:
		stages[int(entry.id)] = true
	for entry in Data.ACHIEVEMENTS:
		var id := String(entry.id)
		if not stages.has(int(entry.get("stage", 0))) or Achievements.reward_text(id).is_empty():
			missing.append(id)
	check(missing.is_empty(), "achievement: every entry sits in a stage and pays a reward (%s)" % ", ".join(missing))
	check(not Data.ACHIEVEMENT_STAGES.is_empty(), "achievement: the ladder declares its stages")

	# 奖励真的入账，而且只入一次。
	var paid := Model.new()
	paid.state.gold = 0
	paid.state.wood = 0
	paid.state.camp = 5
	paid._check_achievements()
	var camp_reward := Achievements.reward_of("camp_5")
	var want_wood := int(camp_reward.get("wood", 0))
	var want_gold := int(camp_reward.get("gold", 0))
	check(paid.state.achievements.has("camp_5"), "achievement: the camp milestone unlocks")
	check(int(paid.state.wood) == want_wood and int(paid.state.gold) == want_gold,
		"achievement: the unlock pays its reward straight into the purse")
	paid._check_achievements()
	check(int(paid.state.wood) == want_wood and int(paid.state.gold) == want_gold,
		"achievement: re-checking never pays the same reward twice")
	# 秘银奖励受星台上限约束，不能靠成就绕过 3 枚的存量上限。
	var capped := Model.new()
	capped.state.metals = Data.METAL_CAP
	capped.state.roster = capped.state.roster.duplicate(true)
	for member in capped.state.roster:
		member.level = 10
	capped._check_achievements()
	check(int(capped.state.metals) == Data.METAL_CAP,
		"achievement: a metal reward cannot push past the star-platform cap")

	# ── 秘闻（隐藏成就）────────────────────────────────────────────────────
	# 一条判定一个"反常识"的玩法状态。这里逐条构造最小可判定状态：
	# 既验"该成立的成立"，也验"差一点点不成立"（否则以后谁把阈值写错都没人发现）。
	var secret_state := func() -> Dictionary:
		var state: Dictionary = Data.starting_state()
		state.roster = state.roster.duplicate(true)
		return state
	var secret_done := func(state: Dictionary, id: String) -> bool:
		for row in Achievements.evaluate(state):
			if String(row.id) == id:
				return bool(row.done)
		return false
	var public_count := 0
	var secret_count := 0
	for entry in Data.ACHIEVEMENTS:
		if bool(entry.get("hidden", false)):
			secret_count += 1
		else:
			public_count += 1
	var fresh_snap: Dictionary = Model.new().achievement_snapshot()
	check(int(fresh_snap.total) == public_count and int(fresh_snap.secret_total) == secret_count,
		"achievement: the book counts public milestones and secrets separately (%d + %d)" % [
			int(fresh_snap.total), int(fresh_snap.secret_total)])
	check(int(fresh_snap.secret_unlocked) == 0,
		"achievement: a fresh crew has found none of the secrets")
	check(secret_count >= 6, "achievement: the secret shelf is actually stocked")

	# 遮蔽：未解锁的秘闻连名字、描述、奖励都不给看。
	# （这里不用跨行 lambda：GDScript 的匿名函数不支持在参数里换行续写，
	#   写成单行会超长，索性摊成一个循环。）
	var masked: Array = Achievements.evaluate(Data.starting_state()).filter(func(row): return bool(row.hidden))
	var masked_ok: bool = masked.size() == secret_count
	for row in masked:
		masked_ok = masked_ok and String(row.name) == "？？？" and String(row.desc) == "做到之后才会显现" \
			and String(row.reward_text).is_empty() and not bool(row.done)
	check(masked_ok, "achievement: locked secrets show a question mark, not the answer")

	var lone: Dictionary = secret_state.call()
	lone.party = ["knight"]
	lone.cleared = ["r1_s1", "r1_s2", "r1_s3"]
	check(secret_done.call(lone, "lone_wolf"), "achievement: solo three clears unlocks 独行客")
	var paired: Dictionary = secret_state.call()
	paired.party = ["knight", "ranger"]
	paired.cleared = ["r1_s1", "r1_s2", "r1_s3"]
	check(not secret_done.call(paired, "lone_wolf"), "achievement: a two-person party never counts as solo")

	var bare: Dictionary = secret_state.call()
	bare.cleared = [Data.stage_id(0, Data.DUEL_STAGE)]
	check(secret_done.call(bare, "bare_hands"), "achievement: clearing a duel without gear unlocks 赤手空拳")
	var armed: Dictionary = secret_state.call()
	armed.cleared = [Data.stage_id(0, Data.DUEL_STAGE)]
	armed.roster[0].gear = 1
	check(not secret_done.call(armed, "bare_hands"), "achievement: a single forged piece breaks the bare-handed run")

	var even: Dictionary = secret_state.call()
	even.roster.append({"id": "mage", "archetype": "mage", "level": 5, "gear": 0,
		"broken": false, "awakened": false, "spec": ""})
	for member in even.roster:
		member.level = 5
	check(secret_done.call(even, "even_keel"), "achievement: four members on the exact same level unlock 步调一致")
	even.roster[0].level = 6
	check(not secret_done.call(even, "even_keel"), "achievement: one level of drift breaks 步调一致")

	var carried: Dictionary = secret_state.call()
	carried.roster[0].level = 15
	for index in range(1, carried.roster.size()):
		carried.roster[index].level = 5
	check(secret_done.call(carried, "carry"), "achievement: a ten-level lead unlocks 一人成军")
	carried.roster[0].level = 14
	check(not secret_done.call(carried, "carry"), "achievement: nine levels ahead is not a carry")

	var hoard: Dictionary = secret_state.call()
	hoard.wood = 60
	for entry in Data.MATERIALS:
		if String(entry.id) != "wood":
			hoard.materials[String(entry.id)] = 60
	check(secret_done.call(hoard, "hoarder"), "achievement: sixty of every material unlocks 仓廪实")
	hoard.materials["iron"] = 59
	check(not secret_done.call(hoard, "hoarder"), "achievement: one spent line breaks 仓廪实")

	var lucky: Dictionary = secret_state.call()
	lucky.lobby_rolled = 25
	check(secret_done.call(lucky, "gambler"), "achievement: twenty-five rerolls unlock 手气不错")
	lucky.lobby_rolled = 24
	check(not secret_done.call(lucky, "gambler"), "achievement: twenty-four rerolls is not enough")

	var woke: Dictionary = secret_state.call()
	woke.roster[0].awakened = true
	check(secret_done.call(woke, "awakened"), "achievement: an awakened member unlocks 破茧")

	var swept: Dictionary = secret_state.call()
	for region in Data.REGIONS.size():
		for stage in range(1, Data.STAGES_PER_REGION + 1):
			swept.cleared.append(Data.stage_id(region, stage))
	check(secret_done.call(swept, "all_clear"), "achievement: every stage of every region unlocks 走遍三境")
	swept.cleared.pop_back()
	check(not secret_done.call(swept, "all_clear"), "achievement: one missing stage keeps 走遍三境 locked")

	# 同归于尽：判定只看存档里有没有"换家"记录，记录本身由远征结算写。
	var mutual_state: Dictionary = secret_state.call()
	check(not secret_done.call(mutual_state, "mutual"), "achievement: 同归于尽 stays locked before any mutual finish")
	mutual_state.mutual_wins = 1
	check(secret_done.call(mutual_state, "mutual"), "achievement: one mutual finish unlocks 同归于尽")

	# 结算口径：内核把"和"拆成超时/全灭两种，远征只认后者算过。
	check(Expedition.wave_outcome("red", "") == "victory", "expedition: a clean win is a win")
	check(Expedition.wave_outcome("draw", "wipe") == "mutual",
		"expedition: both sides wiped in the same moment still clears the wave")
	check(Expedition.wave_outcome("draw", "timeout") == "defeat",
		"expedition: running out of time is still a loss")
	check(Expedition.wave_outcome("blue", "") == "defeat",
		"expedition: getting wiped alone is a loss")

	# 结算时写进存档并换掉战报文案；奖励一分不少。
	var mutual_model := Model.new()
	mutual_model.state.gold = 0
	mutual_model.state.wood = 0
	mutual_model.grant_expedition_reward(100, 50, 0, 0, 1, true)
	check(int(mutual_model.state.mutual_wins) == 1 and String(mutual_model.recent_loot).begins_with("惨胜"),
		"expedition: a mutual finish is recorded and reported as a costly win")
	# 结算会顺手重算成就：这条战报本身就解锁「同归于尽」，所以金币里含它的奖励。
	var mutual_reward := Achievements.reward_of("mutual")
	check(int(mutual_model.state.gold) == 100 + int(mutual_reward.get("gold", 0))
		and int(mutual_model.state.wood) == 50,
		"expedition: a mutual finish pays the stage reward like any other win")
	check(mutual_model.state.achievements.has("mutual"),
		"achievement: the mutual finish unlocks 同归于尽 on the spot")
	mutual_model.grant_expedition_reward(100, 50, 0, 0, 1, false)
	check(int(mutual_model.state.mutual_wins) == 1 and String(mutual_model.recent_loot).begins_with("远征胜利"),
		"expedition: a normal win never bumps the mutual counter")

	# 解锁之后不再遮蔽；而且"已经解锁过"这件事本身够用（条件不再成立也不回退）。
	var revealed: Dictionary = secret_state.call()
	revealed.achievements = ["gambler"]
	var shown: Dictionary = Achievements.evaluate(revealed).filter(func(row): return String(row.id) == "gambler")[0]
	check(String(shown.name) == "手气不错" and not String(shown.reward_text).is_empty() and bool(shown.done),
		"achievement: an unlocked secret reveals its name and reward for good")

	# 秘闻照常发奖，且只发一次。
	var secret_paid := Model.new()
	secret_paid.state.gold = 0
	secret_paid.state.wood = 0
	secret_paid.state.lobby_rolled = 25
	secret_paid._check_achievements()
	var lucky_reward := Achievements.reward_of("gambler")
	check(secret_paid.state.achievements.has("gambler")
		and int(secret_paid.state.wood) == int(lucky_reward.get("wood", 0)),
		"achievement: a secret pays its reward like any other")
	secret_paid._check_achievements()
	check(int(secret_paid.state.wood) == int(lucky_reward.get("wood", 0)),
		"achievement: a secret never pays twice")

	# 存档往返保留成就；旧存档缺少该字段时按未达成处理
	var store := SaveStore.new("user://unit_achievement_%d.json" % Time.get_ticks_usec())
	check(store.write(model.state) == OK, "achievement: save with achievements writes")
	var reloaded := store.read()
	check(reloaded.achievements == model.state.achievements, "achievement: round-trip keeps unlocked ids")
	var legacy := Data.starting_state()
	legacy.erase("achievements")
	check(not SaveStore.validate(legacy).is_empty(), "achievement: legacy save without the field still loads")
	DirAccess.remove_absolute(store.path)
	for suffix in [".bak", ".tmp"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(store.path + suffix)


func _test_migration() -> void:
	var legacy := {"version": 1, "gold": 500, "wood": 50, "camp": 3, "region": 0, "unlocked": 0,
		"stage": 1, "wins": 2, "roster": [{"id": "knight", "level": 25, "gear": 4},
		{"id": "ranger", "level": 50, "gear": 10}], "party": ["knight"], "auto_advance": true,
		"last_seen": 1000}
	var migrated := SaveStore.validate(legacy)
	check(not migrated.is_empty(), "migration: a v1 save still loads")
	check(int(migrated.version) == SaveStore.CURRENT_VERSION,
		"migration: the save is upgraded to the current version")
	check(int(migrated.roster[0].level) == 10 and int(migrated.roster[1].level) == 20,
		"migration: level 25 and 50 rescale to 10 and 20")
	check(int(migrated.roster[1].gear) == 10, "migration: gear is preserved")
	check(migrated.roster[0].has("spec") and not bool(migrated.roster[0].broken),
		"migration: spec fields default to unbroken so the metal cost still applies")
	check(int(migrated.metals) == 0 and float(migrated.metal_clock) == 0.0, "migration: metals start at zero")
	check(int(migrated.gold) == 500 and int(migrated.camp) == 3, "migration: resources and camp survive unchanged")
	# v6：装备物品化。老档的 gear 原样留着（它现在表示"武器"），
	# 共用盔甲是新加的一件，按 0 级入档 —— 不白送，也不回收。
	check(int(migrated.get("armor_gear", -1)) == 0 and int(migrated.roster[1].gear) == 10,
		"migration: the shared armor starts at zero while the old gear becomes the weapon")
	# v4 的两个新字段由迁移补零，老档不会因为"没有区域进度"被判损坏。
	check(migrated.progress is Dictionary and migrated.progress.is_empty(),
		"migration: region progress starts empty instead of failing the load")
	check(int(migrated.talent_free_at) == 0, "migration: the daily free reroll is available on an old save")
	# 营火天花板不夹老档：v1 档的营火 Lv.3 原样保留，而不是被新规则往下削。
	check(int(migrated.camp) == 3 and int(migrated.roster[1].level) == 20,
		"migration: the new ceiling never shrinks a legacy save")

	# 未来版本仍然受保护
	var future := legacy.duplicate(true)
	future.version = 9
	check(SaveStore.validate(future).is_empty(), "migration: unknown future versions are still rejected")


func _test_expedition() -> void:
	var state := Data.starting_state()
	# 第 1 关是"开局就能打"的那一关：2 人 Lv.1 的起始队伍打得过（阶梯见 _test_expedition_ladder）。
	# 这里用标准的 3 人阵容走完整流程，测的是关卡本身而不是阵容门槛。
	var crew := ["knight", "ranger", "cleric"]
	var battle := Expedition.new()
	# 关卡表是「5 个模板 × 3 个区域」算出来的，不是手写数组。
	check(Expedition.total_stages() == Data.REGIONS.size() * Data.STAGES_PER_REGION
		and Expedition.stage_list().size() == 15,
		"expedition: 3 regions x 5 stages generate 15 stages")
	check(Expedition.stage_id_at(0) == "r1_s1" and Expedition.stage_id_at(14) == "r3_s5",
		"expedition: stage ids encode region and stage")
	check(Expedition.index_of_id("r2_s3") == Data.STAGES_PER_REGION + 2
		and Expedition.region_of(7) == 1 and Expedition.stage_of(7) == 3,
		"expedition: region/stage round-trip through the linear index")
	check(Expedition.is_duel(Expedition.stage_index(0, Data.DUEL_STAGE))
		and not Expedition.is_duel(0),
		"expedition: only the fifth stage of a region is a duel")
	check(not battle.active(), "expedition: nothing runs before an explicit start")
	check(not battle.begin(99, crew, state.roster, 1).is_empty(), "expedition: unknown stage is rejected")
	check(not battle.begin(0, [], state.roster, 1).is_empty(), "expedition: empty party is rejected")
	check(battle.begin(0, crew, state.roster, 7).is_empty(), "expedition: a valid start reports no errors")
	check(battle.active(), "expedition: the simulation becomes active after start")
	var guard := 0
	while battle.active() and guard < 60 * 60:
		battle.tick(1.0 / 60.0)
		guard += 1
	var snap: Dictionary = battle.snapshot()
	check(not battle.active() and String(snap.result) == "victory",
		"expedition: a fresh party clears stage 1")
	check(float(snap.elapsed) > 0.0 and float(snap.elapsed) <= Expedition.WAVE_SECONDS * Expedition.wave_count(0),
		"expedition: no single wave runs past the 30-second deadline")
	check(int(snap.wave) == Expedition.wave_count(0) - 1 and int(snap.waves) == Expedition.wave_count(0),
		"expedition: clearing a stage walks through every wave")
	check(float(snap.elapsed) >= 20.0, "expedition: a stage occupies tens of seconds, not a few")
	var red_alive := 0
	for unit in snap.units:
		if String(unit.team) == "red" and float(unit.hp) > 0.0:
			red_alive += 1
	check(red_alive > 0, "expedition: the winner still has standing units")

	# 同一份 seed 必须复现同一结果
	var again := Expedition.new()
	again.begin(0, crew, state.roster, 7)
	var again_guard := 0
	while again.active() and again_guard < 60 * 60:
		again.tick(1.0 / 60.0)
		again_guard += 1
	check(String(again.snapshot().result) == String(snap.result), "expedition: same seed reproduces the outcome")

	# 奖励结构：首通 > 重复刷；秘银只出现在区域决斗的首通上（这是和营地挂机最明确的结构差异）。
	var duel := Expedition.stage_index(0, Data.DUEL_STAGE)
	var first: Dictionary = Expedition.reward_for(duel, true)
	var repeat: Dictionary = Expedition.reward_for(duel, false)
	check(int(first.gold) > int(repeat.gold) and int(first.wood) > int(repeat.wood),
		"expedition: a first clear pays more than a repeat run")
	check(int(first.metals) == Data.DUEL_METALS and int(repeat.metals) == 0,
		"expedition: only a duel's first clear ships the metal bounty")
	check(int(Expedition.reward_for(0, true).metals) == 0,
		"expedition: the challenge stages never pay metal, no matter how often they are cleared")
	check(int(Expedition.stage_list()[duel].repeat.gold) == int(repeat.gold),
		"expedition: the map advertises the reduced repeat payout")
	# 奖励只有一份口径：自动战斗和远征都从 Data.stage_reward() 取，不存在第二份手抄的数字。
	check(int(Expedition.reward_for(Expedition.stage_index(0, 2), true).gold)
		== int(Data.stage_reward(0, 2).gold),
		"expedition: stage payouts come from the single shared table")


## 关卡阶梯的三条硬性质（比钉住七个魔法数字稳得多）：
## 1) 第一关开局就能过 —— 否则玩家第一次点"出发"就吃败仗；
## 2) 同一区域内，后面的关要的养成不比前面少（不允许白送的关）；
## 3) **每个区域的最后一关，必须在该区域自己能练到的等级上限之内打得过** ——
##    否则推图会死锁：打不过 → 拿不到营火天花板 → 练不上去 → 更打不过。
##
## 敌血会随队伍等级一起涨（LEVEL_HP_STEP），所以（3）不能靠"多练几级"绕过，
## 一旦有人调了波次里的 hp/dmg 或者营火天花板，这里会立刻报出来。
func _test_expedition_ladder() -> void:
	var starting := ["knight", "ranger"]
	check(_clear(Expedition.stage_index(0, 1), starting, 1, 0),
		"ladder: the 2-person starting party clears the first stage without levelling")
	var four := ["knight", "ranger", "cleric", "mage"]
	var walls: Array = []
	for region in Data.REGIONS.size():
		var row: Array[int] = []
		for stage in range(1, Data.STAGES_PER_REGION + 1):
			row.append(_wall(Expedition.stage_index(region, stage), four))
		walls.append(row)
		var rising := true
		for i in range(1, row.size()):
			rising = rising and row[i] >= row[i - 1]
		check(rising, "ladder: region %d's stages never get easier going forward %s" % [region + 1, str(row)])
		check(row[row.size() - 1] > row[0],
			"ladder: region %d's duel is a real step past its first stage" % (region + 1))
	# 3) 每个区域的收束关都要在"该区域营火天花板允许的等级"内打得过。
	for region in Data.REGIONS.size():
		var reach := Data.level_cap(Data.camp_cap(region))
		var duel := Expedition.stage_index(region, Data.DUEL_STAGE)
		check(_clear(duel, four, reach, Data.MAX_GEAR),
			"ladder: region %d's duel is clearable at Lv.%d, the ceiling its own camp allows" % [region + 1, reach])
	# 3b) **最少人也要有出路**。营火 Lv.1~3 的派遣上限只有 2 人，而决斗是
	#    "4 打 1"、按满编制标定的血量，2 人队伍在等级硬墙上本来会卡死：
	#    打不完 → 输 → 拿不到营火天花板 → 练不上去 → 更打不完。
	#    所以强化拉满时必须能收尾。这是"第 5 关在硬墙上也过不了"那次真事故的回归测试：
	#    病根是首领单波沿用了杂兵的 30 秒时限（3~4 只杂兵 12~20 秒打完），
	#    血量却是杂兵的 4~5 倍 —— 玩家输在秒表上，不是输在数值上。
	var pair := ["knight", "ranger"]
	for region in Data.REGIONS.size():
		var reach := Data.level_cap(Data.camp_cap(region))
		var duel := Expedition.stage_index(region, Data.DUEL_STAGE)
		check(_clear(duel, pair, reach, Data.MAX_GEAR),
			"ladder: a 2-person party can still close region %d at Lv.%d with maxed gear" % [region + 1, reach])
	# 3c) 首领波必须比普通波长。长得跟杂兵一样长的首领波 = 被秒表判负。
	var duel_index := Expedition.stage_index(0, Data.DUEL_STAGE)
	check(Expedition.wave_limit(duel_index) > Expedition.wave_limit(0),
		"ladder: the duel wave gets more clock than a normal wave")
	# 3d) 首领的造型不能落回杂兵。它和杂兵是同一个战斗职业（tank），
	#     共用造型的话玩家从外观上分不出"这只是厚皮前排"还是"这一区的收束"。
	var boss_art := Expedition.boss_visual(duel_index)
	check(not boss_art.is_empty() and not Expedition.ENEMY_VISUALS.values().has(boss_art),
		"ladder: the duel leader wears a silhouette no regular enemy uses")
	# 相邻区域的收束关必须是递增的，不然"换区域"没有意义。
	var monotone := true
	for region in range(1, Data.REGIONS.size()):
		monotone = monotone and walls[region][Data.STAGES_PER_REGION - 1] > walls[region - 1][Data.STAGES_PER_REGION - 1]
	check(monotone, "ladder: each region's duel sits above the previous region's")


## 这一关在指定阵容下"最低要什么档位"，返回档位序号（越大越贵）。
## 用序号而不是等级，是为了把"等级 + 强化"两个轴当成一个成本轴来比较。
func _wall(index: int, crew: Array) -> int:
	for tier in range(LADDER_TIERS.size()):
		if _clear(index, crew, int(LADDER_TIERS[tier][0]), int(LADDER_TIERS[tier][1])):
			return tier
	return LADDER_TIERS.size()


## 用指定阵容 / 等级 / 强化打一关，返回是否胜利。
##
## 装备物品化之后，"强化档位"有两轴：每个人手上的武器 + 全队共用的盔甲。
## 这里把同一档位同时喂给两边 —— 玩家真练起来也是两条一起走（盔甲比武器便宜一档，
## 所以这样喂只会略微高估成本，不会低估，拿它测"门槛"是安全的）。
func _clear(stage: int, crew: Array, level: int, gear := 0, seed := 11) -> bool:
	var roster: Array = Data.starting_state().roster.duplicate(true)
	for member in roster:
		member["level"] = level
		member["gear"] = gear
	var battle := Expedition.new()
	if not battle.begin(stage, crew, roster, seed, gear).is_empty():
		return false
	var guard := 0
	while battle.active() and guard < 60 * 120:
		battle.tick(1.0 / 60.0)
		guard += 1
	return String(battle.snapshot().result) == "victory"


## 经济测试模式：资源补满 + 收支记账，而且**不能污染存档**。
##
## 这一条守的不是玩法，是"评测工具本身可信"：
## 如果记账漏了某条线，或者开关跟着存档跑，那用它的读数去调数值就是错的。
func _test_economy_test_mode() -> void:
	var model := Model.new()
	check(not model.test_mode and model.economy_log_path().is_empty(), "test mode starts off and writes nothing")
	model.set_test_mode(true)
	check(model.test_mode, "test mode can be switched on")
	check(int(model.state.gold) == Model.TEST_STOCK and int(model.state.wood) == Model.TEST_STOCK,
		"test mode stocks gold and wood")
	check(model.material_amount("iron") == Model.TEST_MATERIAL_STOCK, "test mode stocks the material lines")
	check(int(model.economy.in_gold) == 0, "the opening stock is not counted as earned income")
	# 一笔支出：升级要真的扣钱，并且记进账单。
	var before_gold := int(model.state.gold)
	check(model.upgrade("knight"), "test mode still allows levelling")
	check(int(model.state.gold) == before_gold - Data.level_cost({"id": "knight", "level": 1}),
		"test mode still charges for real")
	check(int(model.economy.out_gold) == Data.level_cost({"id": "knight", "level": 1}),
		"the ledger records what was spent")
	# 一笔收入：营地跳一次。
	# 断言按**渠道**读，不按总账：测试补满的资源会顺带满足「仓廪实」这类资源型秘闻，
	# 它的奖励也记在 in_gold 上，拿总账当"营地收入"会跟着漂。渠道口径才是这条要验的东西。
	var before_in := int(model.economy_channel("camp").in_gold)
	model.camp_clock = 0.0
	model.tick(Data.CAMP_PERIOD)
	check(int(model.economy_channel("camp").in_gold) == before_in + Data.camp_gold(int(model.state.camp)),
		"the ledger records camp income")
	check(int(model.economy.entries) >= 2, "every event lands as one ledger row")
	# 账本要能分渠道回答"营地到底赚了多少"：总净额在测试模式下必然为负
	# （花的是补满的资源），只有分列到渠道才能看出营地本身是正收益。
	var camp := model.economy_channel("camp")
	check(int(camp.in_gold) == Data.camp_gold(int(model.state.camp)),
		"economy: camp income is booked under its own channel")
	var body: String = model.economy_summary()
	check(body.contains("营地挂机") and body.contains("总支出"),
		"economy: the summary separates camp income from spending")
	check(body.contains("产出不变"),
		"economy: the summary says so when the next camp level does not raise output")
	# 文件确实写出来了，而且首行是表头
	var path := model.economy_log_path()
	check(FileAccess.file_exists(path), "the ledger is written to a real file")
	var text := FileAccess.get_file_as_string(path)
	check(text.begins_with("时间,方向,渠道"), "the ledger file carries a header row")
	check(text.count("\n") >= 3, "the ledger file keeps every row")
	# 关掉之后不再记账，但账面保留
	var frozen := int(model.economy.entries)
	model.set_test_mode(false)
	model.upgrade("ranger")
	check(not model.test_mode and int(model.economy.entries) == frozen,
		"switching test mode off stops logging")
	# 开关不进存档：换一个模型读回来的存档里没有它
	var saved: Dictionary = model.export_state()
	check(not saved.has("test_mode") and not saved.has("economy"),
		"the test switch never leaks into the save file")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# 关掉测试只**还原资产**：补满的金币/木材/材料放回开启前的数量，
	# 但测试期间的购买、升级、成就都保留 —— 那是真做过的操作，撤销它们只会更糟。
	# 以前只清账面不清资源，关掉之后金币还是 999,999,999。
	var back := Model.new()
	back.state.gold = 27
	back.state.wood = 5
	var gold_before := int(back.state.gold)
	var wood_before := int(back.state.wood)
	var level_before: int = int(back.member_by_id("knight").level)
	back.set_test_mode(true)
	back.tick(Data.CAMP_PERIOD)
	check(back.state.achievements.has("gold_10000"),
		"economy: achievements keep working normally while testing")
	back.upgrade("knight")
	back.set_test_mode(false)
	check(int(back.state.gold) == gold_before and int(back.state.wood) == wood_before,
		"economy: closing the test gives the purse back as it found it (%d/%d)" % [
			int(back.state.gold), int(back.state.wood)])
	check(back.material_amount("iron") == 0,
		"economy: closing the test also empties the stuffed material lines")
	check(int(back.member_by_id("knight").level) == level_before + 1,
		"economy: upgrades bought while testing are kept, not rolled back")
	check(back.state.achievements.has("gold_10000"),
		"economy: milestones unlocked while testing stay unlocked")
	check(back.economy_summary().contains("营地挂机"),
		"economy: the ledger survives the rollback so the run can still be read")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(back.economy_log_path()))


## 脏档清洗。旧版本在测试期间照常写盘，于是 999,999,999 金币连同假成就
## 一起进了 expedition_v1.json。**只修"关闭时还原"对那种档没有用**：
## 关闭测试还原到的是那份脏档本身，玩家看到的数字纹丝不动（这就是用户实测的现象）。
## 所以读档时要认出来并洗回去。
func _test_economy_pollution() -> void:
	var clean := Model.new()
	check(clean.test_pollution().is_empty() and clean.repair_test_pollution().is_empty(),
		"economy: a normal save is never mistaken for a polluted one")

	var dirty := Model.new()
	dirty.state.gold = Model.TEST_STOCK + 9
	dirty.state.wood = Model.TEST_STOCK + 309
	dirty.state.camp = 5
	var materials: Dictionary = dirty.state.materials
	for entry in Data.MATERIALS:
		materials[String(entry.id)] = Model.TEST_MATERIAL_STOCK
	dirty.state["materials"] = materials
	dirty.state.achievements = ["gold_10000", "camp_5"]
	var found: Dictionary = dirty.test_pollution()
	check(not found.is_empty() and int(found.get("materials", 0)) == Data.MATERIALS.size(),
		"economy: a save stuffed with test stock is recognised as polluted")
	var fixed: Dictionary = dirty.repair_test_pollution()
	check(int(dirty.state.gold) == 9 and int(dirty.state.wood) == 309,
		"economy: repairing subtracts exactly the test stock and keeps the residue (%d/%d)" % [
			int(dirty.state.gold), int(dirty.state.wood)])
	check(dirty.material_amount("iron") == 0 and int(fixed.get("materials", 0)) == Data.MATERIALS.size(),
		"economy: repairing empties the stuffed material lines")
	check(not dirty.state.achievements.has("gold_10000") and int(fixed.get("dropped", 0)) == 1,
		"economy: repairing drops the milestone the stuffed purse unlocked")
	check(dirty.state.achievements.has("camp_5"),
		"economy: repairing keeps milestones the real progress still earns")
	check(dirty.test_pollution().is_empty(),
		"economy: a repaired save passes the pollution check afterwards")


## 经济测试的"实际营地生产"口径（用户要求以 2 人小队为基准实测）。
## 只测营地这一条线：补满资源但一分钱不花，跑满一小时真实 tick，
## 账本上营地渠道的入账必须等于 Data 算出来的产量，分渠道净额必须为正。
## 这条是"营地净收益为什么是负的"的回归——负的是**总净额**（支出来自养成），
## 营地自己永远是正的，除非产量真的掉了。
func _test_economy_camp_output() -> void:
	var model := Model.new()
	check(model.state.party.size() == 2, "economy: the calibration case is a two-person party")
	model.set_test_mode(true)
	var ticks := int(3600.0 / Data.CAMP_PERIOD)
	var want_gold := ticks * Data.camp_gold(int(model.state.camp))
	var want_wood := ticks * Data.camp_wood(int(model.state.camp))
	model.camp_clock = 0.0
	for i in range(int(3600.0 / 0.05)):
		model.tick(0.05)
	var camp := model.economy_channel("camp")
	check(int(camp.in_gold) == want_gold and int(camp.in_wood) == want_wood,
		"economy: one idle hour books exactly %d gold / %d wood on the camp channel (got %d / %d)" % [
			want_gold, want_wood, int(camp.in_gold), int(camp.in_wood)])
	check(int(camp.out_gold) == 0 and int(camp.out_wood) == 0,
		"economy: idling only ever books camp income, never camp spending")
	var hourly := model.camp_hourly()
	check(absf(float(hourly.gold) - float(want_gold)) < 1.0
		and absf(float(hourly.wood) - float(want_wood)) < 1.0,
		"economy: the hourly readout matches what an hour actually pays")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(model.economy_log_path()))


## 经济自洽性：四条资源线的"吃满时间"必须落在同一个量级。
## 以前出现过两种失衡：强化只吃材料（金币不参与）、材料 1 小时吃满而金币要 35 小时
## （材料线等于不存在）。这里用解析口径（营火参考水位 + 在线速率）守住比例。
##
## 营火 Lv.10 是现在的参考水位（觉醒门槛那一档）：既能招满 5 人、派 4 人上阵，
## 又还没进入营火价格的指数区，拿它统一比较，读数才有意义。
func _test_economy_balance() -> void:
	var ref_camp := 10
	var levels := 0
	# 等级按"练到当前的觉醒门槛"算：曲线收紧后 Lv.10 就是旧 Lv.20 的花费水位。
	for level in range(1, Data.AWAKEN_LEVEL):
		levels += Data.level_cost({"id": "knight", "level": level})
	var recruits := 0
	for i in range(3):
		recruits += Data.recruit_cost(3 + i)
	var camp_gold := 0
	var camp_wood := 0
	var camp_iron := 0
	for camp in range(1, ref_camp):
		camp_gold += Data.camp_upgrade_gold(camp)
		camp_wood += Data.camp_upgrade_wood(camp)
		camp_iron += Data.camp_upgrade_iron(camp)
	var forge_gold := 0
	var forge_wood := 0
	var forge_spec := 0
	var forge_iron := 0
	for gear in Data.MAX_GEAR:
		forge_gold += Data.forge_gold_cost({"id": "knight", "gear": gear}) * 6
		forge_wood += Data.forge_cost({"id": "ranger", "gear": gear})
		forge_spec += Data.forge_amount({"id": "knight", "gear": gear})
		forge_iron += Data.forge_amount({"id": "knight", "gear": gear})
	var needs := {
		"gold": float(levels * 6 + recruits + camp_gold + forge_gold),
		"wood": float(camp_wood + forge_wood),
		"iron": float(camp_iron + forge_iron),
		"spec": float(forge_spec),
	}
	# 营火参考水位的在线速率：跟着营地周期走，不写死秒数。
	var camp_ticks_per_hour := 3600.0 / Data.CAMP_PERIOD
	var rates := {
		"gold": float(Data.camp_gold(ref_camp)) * camp_ticks_per_hour,
		"wood": float(Data.camp_wood(ref_camp)) * camp_ticks_per_hour,
		"iron": float(Data.material_income("iron", ref_camp)) * camp_ticks_per_hour / float(Data.MATERIAL_EVERY_N_CAMP_TICKS),
		"spec": float(Data.material_income("amber", ref_camp)) * camp_ticks_per_hour / float(Data.MATERIAL_EVERY_N_CAMP_TICKS),
	}
	var slowest := 0.0
	var fastest := 1e9
	for key in needs.keys():
		var hours: float = float(needs[key]) / maxf(1.0, float(rates[key]))
		slowest = maxf(slowest, hours)
		fastest = minf(fastest, hours)
		# 带子的上下限跟着**整体节奏**走：营地周期 30→150 秒、关卡掉落 ÷5 是同一次调整，
		# 所有线的"吃满时间"同比 ×5，所以这条带子也从 4~90 挪到 20~450。
		# 它守的是"没有任何一条线离谱到没人能玩完 / 十分钟就吃穿"，不是某个具体小时数。
		check(hours >= 20.0 and hours <= 450.0,
			"economy: %s takes a sane %.0f hours to exhaust" % [key, hours])
	# 任何一条线都不许比其他线快 8 倍以上，否则那条线的资源就没有意义。
	check(slowest / maxf(0.01, fastest) <= 8.0,
		"economy: resource lines stay within 8x of each other (fastest %.0f h, slowest %.0f h)" % [fastest, slowest])
	check(float(needs.gold) > float(needs.wood) + float(needs.iron),
		"economy: gold remains the main axis, materials are the secondary gates")
	# 成就奖励是**补贴**，不是主收入：全部 15 条加起来不能超过总需求的 35%，
	# 否则"挂机/刷关"就没有意义了。改奖励数值时这条会先红。
	var reward_gold := 0
	var reward_wood := 0
	for entry in Data.ACHIEVEMENTS:
		var reward: Dictionary = entry.get("reward", {})
		reward_gold += int(reward.get("gold", 0))
		reward_wood += int(reward.get("wood", 0))
	check(float(reward_gold) <= float(needs.gold) * 0.35,
		"economy: achievement rewards stay a subsidy, not the main income (%d of %d gold)" % [
			reward_gold, int(needs.gold)])
	check(float(reward_wood) <= float(needs.wood) * 0.35,
		"economy: achievement rewards stay a subsidy on wood too (%d of %d)" % [
			reward_wood, int(needs.wood)])


## 两条墙的形状（v3 标定）：
## - 角色升级底数 1.6：仍然是指数墙，但前半段看得见进展（1→10 级累计 790 金币）；
## - 营火扩建底数 1.7：营火是主轴消费，Lv.10 之前还算温和，之后每一级都明显更贵。
func _test_walls() -> void:
	# 0) 底数本身：用户明确要求"等级底数别接近 2、营火底数抬到 1.6~2 之间"。
	var level_ratio := float(Data.level_cost({"id": "knight", "level": 10})) / float(Data.level_cost({"id": "knight", "level": 9}))
	check(level_ratio > 1.45 and level_ratio < 1.75,
		"walls: the level curve compounds at about 1.6x per level (%.2fx)" % level_ratio)
	check(Data.CAMP_UPGRADE_RATE >= 1.6 and Data.CAMP_UPGRADE_RATE <= 2.0,
		"walls: camp compounding sits inside the requested 1.6~2.0 band (%.2fx)" % Data.CAMP_UPGRADE_RATE)
	# 1) 角色练到觉醒门槛（Lv.10）的累计票价：设计目标是 790 金币 × PRICE_SCALE，容差 ±5%。
	var level_target := 790.0 * float(Data.PRICE_SCALE)
	var new_total := 0
	for level in range(1, Data.AWAKEN_LEVEL):
		new_total += Data.level_cost({"id": "knight", "level": level})
	check(absf(float(new_total) / level_target - 1.0) <= 0.05,
		"walls: levelling one member to Lv.10 costs about %d gold (%d)" % [int(level_target), new_total])
	# 2) 仍然是指数墙：第 10 级的单级价必须是第 1 级的几十倍以上。
	check(Data.level_cost({"id": "knight", "level": 10}) > Data.level_cost({"id": "knight", "level": 1}) * 30,
		"walls: the level curve still compounds, it is not a flat slope")
	# 3) 营火 Lv.1→10 的金币总量：设计目标 3,360 × PRICE_SCALE（主轴消费）。
	var camp_target := 3360.0 * float(Data.PRICE_SCALE)
	var camp_total := 0
	for camp in range(1, 10):
		camp_total += Data.camp_upgrade_gold(camp)
	check(absf(float(camp_total) / camp_target - 1.0) <= 0.05,
		"walls: camp Lv.1→10 costs about %d gold (%d)" % [int(camp_target), camp_total])
	check(Data.camp_upgrade_gold(40) > Data.camp_upgrade_gold(20) * 10,
		"walls: camp cost keeps climbing past the soft wall (%d at Lv.40)" % Data.camp_upgrade_gold(40))
	# 4) 三档资源同比收紧：木材跟着金币走（约一半），铁锭恒为金币的 1/30。
	# 取整之后两条线不可能分毫不差（13,500 的一半 6,750 就不合规），
	# 所以这里守的是"木柴不会单独卡人"——偏差在 5% 以内。
	var ratio_ok := true
	var worst := 0.0
	for camp in [1, 5, 12, 20, 33, 45]:
		var gold := Data.camp_upgrade_gold(camp)
		var off := absf(float(Data.camp_upgrade_wood(camp) * 2 - gold) / float(maxi(1, gold)))
		worst = maxf(worst, off)
		ratio_ok = ratio_ok and off <= 0.05
	check(ratio_ok, "walls: wood always tracks gold at about half, so no line gates alone (off by %.1f%%)" % (worst * 100.0))
	# 5) 容量台阶与门槛：开局 2 人 / 4 人 / 4 职业，突破 5 觉醒 10。
	check(Data.party_cap(1) == 2 and Data.roster_cap(1) == 4 and Data.job_cap(1) == 4,
		"walls: a level-1 camp can only field two, hire four and hold four jobs")
	check(Data.BREAK_LEVEL == 5 and Data.AWAKEN_LEVEL == 10,
		"walls: milestones followed the halved level scale")


## 价格整齐化（用户口径）：
## - 最高位 1：最多三位有效数字，第三位必须是 0 或 5；
## - 最高位 2~4：最多两位有效数字；
## - 最高位 ≥5：最多两位有效数字，且末位为偶数。
##
## 这里不只测 `Data.price()` 这个函数，还要把**游戏里真会出现的每一个价**都过一遍 ——
## 取整口径写在成本函数里，将来谁新加一条成本线忘了套 `price()`，这条会先红。
func _test_prices() -> void:
	var bad: Array[String] = []
	for n in range(10, 200000, 337):
		var rounded := Data.price(n)
		if not _price_is_tidy(rounded):
			bad.append("%d -> %d" % [n, rounded])
	check(bad.is_empty(), "prices: every rounded value keeps its significant digits (%s)" % [bad.slice(0, 6)])

	var real: Array[String] = []
	for level in range(1, 51):
		var member := {"id": "knight", "archetype": "knight", "level": level, "gear": 0}
		for pair in [["level", Data.level_cost(member)], ["forge", Data.forge_gold_cost(member)],
			["amount", Data.forge_amount(member)]]:
			if not _price_is_tidy(int(pair[1])):
				real.append("%s@%d=%d" % [pair[0], level, int(pair[1])])
	for camp in range(1, 41):
		for pair in [["camp_gold", Data.camp_upgrade_gold(camp)], ["camp_wood", Data.camp_upgrade_wood(camp)],
			["camp_iron", Data.camp_upgrade_iron(camp)]]:
			if not _price_is_tidy(int(pair[1])):
				real.append("%s@%d=%d" % [pair[0], camp, int(pair[1])])
	for size in range(3, 14):
		if not _price_is_tidy(Data.recruit_cost(size)):
			real.append("recruit@%d=%d" % [size, Data.recruit_cost(size)])
	check(real.is_empty(), "prices: every cost the game actually charges is tidy (%s)" % [real.slice(0, 6)])

	# 木材必须跟着金币走（约一半）。两条线各自取整后不可能分毫不差，
	# 所以容差按比例给 —— 要守的是"木材不会单独卡人"，不是小数点。
	var drift := 0.0
	for camp in range(1, 41):
		var gold := Data.camp_upgrade_gold(camp)
		drift = maxf(drift, absf(float(Data.camp_upgrade_wood(camp) * 2 - gold) / float(maxi(1, gold))))
	check(drift <= 0.05, "prices: wood still tracks the rounded gold at about half (off by %.1f%%)" % (drift * 100.0))


## 一个整数符不符合价格口径。个位数与 1~9 直接通过（"保留几位"对它们没有意义）。
func _price_is_tidy(value: int) -> bool:
	var text := str(absi(value))
	var digits: Array = []
	for i in text.length():
		digits.append(int(text.substr(i, 1)))
	if digits.size() == 1:
		return true
	if digits.size() == 2:
		# 两位数最多两位有效数字，只剩"最高位 ≥5 时末位为偶数"这一条能管。
		return int(digits[0]) < 5 or int(digits[1]) % 2 == 0
	var lead := int(digits[0])
	if lead == 1:
		if int(digits[2]) != 0 and int(digits[2]) != 5:
			return false
		for i in range(3, digits.size()):
			if int(digits[i]) != 0:
				return false
		return true
	for i in range(2, digits.size()):
		if int(digits[i]) != 0:
			return false
	if lead >= 5:
		return int(digits[1]) % 2 == 0
	return true



## 只留最能回归的几条：地图格式合法、单单位数值覆盖、固定位限制、墙与部署带互斥、超时判和。
func _test_battle_sync() -> void:
	var maps_ok := true
	for i in Expedition.stage_list().size():
		if not BattleConfig.validate_map(Expedition.map_of(i)).is_empty():
			maps_ok = false
	check(maps_ok, "sync: every stage ships a legal point-circle map")

	var classes: Dictionary = BattleConfig.classes()
	var twin = Sim.new()
	var twin_errors: Array[String] = twin.start(Expedition.map_of(0).duplicate(true), [
		{"id": "a", "team": "red", "class_id": "warrior", "position": Vector2(0.5, 2.5),
			"definition": {"hp": 100.0}},
		{"id": "b", "team": "red", "class_id": "warrior", "position": Vector2(1.5, 2.5),
			"definition": {"hp": 400.0}},
		{"id": "c", "team": "blue", "class_id": "warrior", "position": Vector2(8.5, 2.5)}],
		classes, {"random_seed": 1})
	check(twin_errors.is_empty(), "sync: same-class units accept per-placement stats")
	var hp_by_id := {}
	for unit in twin.snapshot().units:
		hp_by_id[String(unit.id)] = float(unit.hp)
	check(is_equal_approx(float(hp_by_id.get("a", 0.0)), 100.0)
		and is_equal_approx(float(hp_by_id.get("b", 0.0)), 400.0),
		"sync: a placement definition overrides the class stats per unit")

	# 固定位（F 格）：只允许法师与射手，站上去就不再移动。
	var fixed_map := {"id": "fx", "name": "固定位", "width": 4, "height": 1,
		"deployment": ["1002"], "terrain": ["F..."]}
	var blue_probe := {"id": "b", "team": "blue", "class_id": "warrior", "position": Vector2(3.5, 0.5)}
	var probe = Sim.new()
	check(not probe.start(fixed_map, [
		{"id": "a", "team": "red", "class_id": "warrior", "position": Vector2(0.5, 0.5)},
		blue_probe], classes).is_empty(),
		"sync: a fixed cell rejects melee units")
	check(probe.start(fixed_map, [
		{"id": "a", "team": "red", "class_id": "archer", "position": Vector2(0.5, 0.5)},
		blue_probe], classes).is_empty(),
		"sync: a fixed cell accepts an archer")

	# 墙格不允许同时是可部署格。
	check(not BattleConfig.validate_map({"id": "w", "name": "墙", "width": 3, "height": 1,
		"deployment": ["111"], "terrain": ["#.."]}).is_empty(),
		"sync: a wall cell may not double as a deployment cell")

	# 内核的 timeout 到点判和（result = "draw"）；远征把"没赢"一律按失败处理。
	var timed = Sim.new()
	timed.start(Expedition.map_of(0).duplicate(true), [
		{"id": "a", "team": "red", "class_id": "tank", "position": Vector2(0.5, 2.5)},
		{"id": "b", "team": "blue", "class_id": "tank", "position": Vector2(8.5, 5.5)}],
		classes, {"timeout": 0.5})
	var timed_guard := 0
	while timed.get_status() == "running" and timed_guard < 600:
		timed.step()
		timed_guard += 1
	check(String(timed.get_result()) == "draw", "sync: the core's timeout resolves the match as a draw")


## 界面只能照着快照画东西：快照里没有弹道，屏幕上的远程攻击就"看起来什么也没发生"；
## 没有命中余晖，近战砍上去也看不出打中了。这两样都是"攻击动画没效果"的直接成因，
## 所以在这里钉住契约 —— 内核改了事件名而界面没跟上时，这里会立刻报出来。
func _test_battle_feedback() -> void:
	var state := Data.starting_state()
	# 近战 + 弓箭 + 火球三种攻击形态齐全，才测得到三条反馈路径。
	var crew := ["knight", "ranger", "mage"]
	var battle := Expedition.new()
	check(battle.begin(0, crew, state.roster, 5).is_empty(), "feedback: a mixed party starts a stage")
	var saw_projectile := false
	var saw_melee := false
	var saw_ranged := false
	var saw_targeted := false
	var life_ok := true
	# 出手流水号：每出手一次号就变大，界面靠"号变了"整段播放攻击动作。
	var swing_hits: Dictionary = {}
	var swing_ids: Dictionary = {}
	var swing_ok := true
	var guard := 0
	while battle.active() and guard < 60 * 60:
		battle.tick(1.0 / 60.0)
		guard += 1
		var snap: Dictionary = battle.snapshot()
		if not snap.has("hit_life"):
			life_ok = false
		if not (snap.get("projectiles", []) as Array).is_empty():
			saw_projectile = true
		for hit in snap.get("hits", []):
			if float(hit.get("life", 0.0)) <= 0.0:
				life_ok = false
			var kind := String(hit.get("kind", ""))
			saw_melee = saw_melee or kind == "melee"
			saw_ranged = saw_ranged or kind == "arrow" or kind == "fireball"
			saw_targeted = saw_targeted or not String(hit.get("target_id", "")).is_empty()
		var swings: Dictionary = snap.get("swings", {})
		for id in swings:
			if String(id).is_empty():
				swing_ok = false
				continue
			var serial := int(swings[id])
			if serial <= 0:
				swing_ok = false
			if serial > int(swing_hits.get(id, 0)):
				swing_hits[id] = serial
				swing_ids[id] = int(swing_ids.get(id, 0)) + 1
	check(saw_projectile, "feedback: ranged shots reach the snapshot as projectiles the view can draw")
	check(saw_melee, "feedback: melee hits are reported instead of being dropped")
	check(saw_ranged, "feedback: projectile impacts keep their own kind, so the view can vary the spark")
	check(saw_targeted, "feedback: a hit names who it landed on, so that unit can flash")
	check(life_ok, "feedback: every hit carries a positive lifetime and the view is told how long it lasts")
	check(swing_ok, "feedback: every swing is filed under a real unit id with a positive serial")
	# 关键是"出手能被独立观察到"：近战职业的 windup 是 0、后摇 0.15 秒，
	# 而美术的攻击动作有 0.4~1.6 秒，界面靠 phase 根本抓不到这一刀。
	var repeated := false
	for id in swing_ids:
		if int(swing_ids[id]) >= 2:
			repeated = true
	check(repeated, "feedback: the same unit's swing serial advances, so every attack replays the animation")

	# 最后一击打完，余晖还得继续走完 —— 否则胜利画面上会留着一条永远不散的刀光。
	var tail := Expedition.new()
	tail.begin(0, ["knight", "ranger", "cleric"], state.roster, 7)
	var tail_guard := 0
	while tail.active() and tail_guard < 60 * 60:
		tail.tick(1.0 / 60.0)
		tail_guard += 1
	for _i in range(30):
		tail.tick(1.0 / 60.0)
	check((tail.snapshot().get("hits", []) as Array).is_empty(),
		"feedback: the hit trail finishes after the battle ends, not frozen on the victory screen")


## "有些角色出手时屏幕上什么也没有" —— 这条用假 SpriteFrames 直接驱动播放决策，
## 不依赖真实帧推进，所以能把「近战 windup=0、后摇 0.15 秒而美术动作 0.4~1.6 秒」这个
## 必然丢失动作的场景钉成回归用例。
func _test_battle_animation() -> void:
	# add_frame 收 null 贴图会直接失败（帧数不涨），所以造一张 1x1 的空贴图充数。
	var blank := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	var frames := SpriteFrames.new()
	for name in [&"idle", &"run", &"walk", &"death"]:
		frames.add_animation(name)
		frames.set_animation_loop(name, name != &"death")
	for name in [&"attack1", &"attack2", &"attack3"]:
		frames.add_animation(name)
		frames.set_animation_loop(name, false)
		# 照抄真实美术的规格：4 帧 @10fps = 0.4 秒。
		frames.set_animation_speed(name, 10.0)
		for _extra in range(4):
			frames.add_frame(name, blank)
	var view = BattleView.new()
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	view._sprites["p0"] = sprite
	view._tints["p0"] = Color.WHITE

	view._play(sprite, "p0", {"phase": "idle", "hp": 10.0})
	check(String(view._actions["p0"]) == "idle", "animation: a waiting unit shows its idle loop")

	# 关键用例：出手事件到达时 phase 已经走到 cooldown（近战的后摇只有 0.15 秒），
	# 旧写法只认 windup/backswing，这一刀会整个丢掉。
	view._swings = {"p0": 1}
	view._play(sprite, "p0", {"phase": "cooldown", "hp": 10.0})
	check(String(view._actions["p0"]) == "attack1",
		"animation: a swing plays even though the phase already moved on to cooldown")

	# 一刀没演完不许切走：下一帧内核可能已经让他走起来或站着。
	view._play(sprite, "p0", {"phase": "moving", "hp": 10.0})
	check(String(view._actions["p0"]) == "attack1",
		"animation: an unfinished swing is not cut off by moving or idling")
	check(is_equal_approx(float(view._attack_hold.get("p0", 0.0)), 0.4),
		"animation: the hold covers the clip's own length (0.4s for a 4-frame attack)")

	# 演完了就该回到该有的状态，不能一直卡在攻击动作上。
	view._attack_hold.erase("p0")
	view._play(sprite, "p0", {"phase": "moving", "hp": 10.0})
	check(String(view._actions["p0"]) == "run", "animation: movement resumes once the swing is over")

	# 第二次出手换下一套，连续攻击不会每刀一个样。
	view._swings = {"p0": 2}
	view._play(sprite, "p0", {"phase": "backswing", "hp": 10.0})
	check(String(view._actions["p0"]) == "attack2",
		"animation: consecutive swings rotate through attack1/2/3")

	# 只有一套攻击动作的角色永远播它自己，不会因为轮换而空转。
	var single := AnimatedSprite2D.new()
	var single_frames := SpriteFrames.new()
	single_frames.add_animation(&"idle")
	single_frames.add_animation(&"attack")
	single_frames.set_animation_loop(&"attack", false)
	single.sprite_frames = single_frames
	view._sprites["e00"] = single
	view._tints["e00"] = Color.WHITE
	for serial in [1, 2, 3, 4]:
		view._swings["e00"] = serial
		view._play(single, "e00", {"phase": "idle", "hp": 10.0})
	check(String(view._actions["e00"]) == "attack",
		"animation: a single-attack monster keeps swinging its only attack clip")

	# 阵亡切成死亡动作，且只播一次。
	view._play(sprite, "p0", {"phase": "dead", "hp": 0.0})
	check(String(view._actions["p0"]) == "death", "animation: a dying unit switches to its death clip")
	view._finished["p0"] = true
	var before_name := String(sprite.animation)
	view._play(sprite, "p0", {"phase": "dead", "hp": 0.0})
	check(String(sprite.animation) == before_name and view._finished.has("p0"),
		"animation: a finished death clip is not restarted every frame")

	# 没有死亡帧的怪物（虚空法师只有 attack/idle）：淡出，别原样站着装活人。
	var mute := AnimatedSprite2D.new()
	var mute_frames := SpriteFrames.new()
	mute_frames.add_animation(&"idle")
	mute_frames.add_animation(&"attack")
	mute.sprite_frames = mute_frames
	view._play(mute, "e01", {"phase": "dead", "hp": 0.0})
	check(float(view._fade.get("e01", 0.0)) > 0.0,
		"animation: a monster without a death clip fades out instead of standing there alive")

	# 换波次时同一个 id 会满血回来：淡出与连击序号要复位，否则它会凭空消失、或者永远只播 attack1。
	view._play(sprite, "p0", {"phase": "idle", "hp": 10.0})
	view._place(sprite, {"id": "p0", "team": "red", "hp": 10.0, "position": Vector2(1.0, 1.0),
		"body_size": Vector2(0.6, 0.6)}, Vector2(60.0, 60.0))
	check(not view._was_dead.has("p0") and not view._fade.has("p0"),
		"animation: a revived unit comes back fully opaque instead of staying faded")
	view.free()


func _test_expedition_payout() -> void:
	# 首通 / 重复刷两条路径各跑一次完整战斗，确认存档记录与到账金额都对得上。
	var model := Model.new()
	var provider = Provider.new(model)
	provider.auto_repeat = false
	provider._seed = 7
	var first_stage := Expedition.stage_id_at(0)
	# 3 人阵容：见 _test_expedition 里的说明（第 1 关按 3 人调）。
	model.state.camp = 8
	model.state.party = ["knight", "ranger", "cleric"]
	provider.request_stage(first_stage)
	check(provider.stage_index == 0, "provider: selecting a stage by id lands on it")
	check(not model.expedition_cleared(first_stage), "provider: a fresh save has not cleared the stage yet")
	var gold_before := int(model.state.gold)
	var metals_before := int(model.state.metals)
	var pushed: Array = []
	provider.battle_changed.connect(func(snap): pushed.append(snap))
	provider.request_start()
	var guard := 0
	while provider.run.active() and guard < 60 * 400:
		provider.tick(1.0 / 60.0)
		guard += 1
	var first_gain := int(model.state.gold) - gold_before
	check(model.expedition_cleared(first_stage), "provider: a win records the stage as cleared")
	check(first_gain == int(Expedition.reward_for(0, true).gold),
		"provider: the first clear pays the full payout")
	check(int(model.state.metals) == metals_before,
		"provider: a challenge stage never pays metal, even on its first clear")
	check(model.followers() == 1 and model.region_progress(0) == 1,
		"provider: a first clear feeds both the follower count and the region bar")
	# 结算面板要的数据必须随快照一起推给界面，界面自己不算奖励。
	var last: Dictionary = pushed[-1] if not pushed.is_empty() else {}
	var settlement: Dictionary = last.get("settlement", {})
	check(not settlement.is_empty() and bool(settlement.get("won", false)),
		"provider: the verdict ships a settlement payload for the UI")
	check(bool(settlement.get("first_clear", false)),
		"provider: the settlement payload marks a first clear")
	check(float(last.get("progress", 0.0)) == 1.0, "provider: a finished run reports a full progress bar")

	# 第二轮：同一关、同一 seed，但存档里已记通关，所以只发重复档奖励。
	gold_before = int(model.state.gold)
	metals_before = int(model.state.metals)
	provider._seed = 7
	provider.request_start()
	guard = 0
	while provider.run.active() and guard < 60 * 400:
		provider.tick(1.0 / 60.0)
		guard += 1
	var repeat_gain := int(model.state.gold) - gold_before
	check(repeat_gain == int(Expedition.reward_for(0, false).gold),
		"provider: a repeat win pays the reduced payout")
	check(repeat_gain > 0 and repeat_gain < first_gain, "provider: repeating is worth less than the first clear")
	check(int(model.state.metals) == metals_before, "provider: repeating never pays metal again")
	check(provider.preparation().stage.contains("已通关"),
		"provider: the preparation line switches to the repeat payout once a stage is cleared")

	# 决斗关的两道门：区域进度满 + 追随者够。理由要指名道姓是"进度"还是"追随者"。
	var duel_id := Expedition.stage_id_at(Expedition.stage_index(0, Data.DUEL_STAGE))
	provider.request_stage(duel_id)
	var prep: Dictionary = provider.preparation()
	check(not bool(prep.valid) and String(prep.reason).contains("进度"),
		"provider: an unfinished progress bar blocks the duel, and says so")
	model.state.progress = {"0": Data.PROGRESS_FULL}
	check(not bool(prep.valid) and String(provider.preparation().reason).contains("追随者"),
		"provider: a full bar without followers still blocks the duel")
	model.state.cleared = ["r1_s1", "r1_s2", "r1_s3"]
	check(bool(provider.preparation().valid),
		"provider: the duel opens once the bar and the followers are both there")
	# 决斗的奖励口径：三倍 + 一枚秘银，且秘银只在首通出现。
	var duel_first: Dictionary = Data.stage_payout(0, Data.DUEL_STAGE, true)
	var duel_repeat: Dictionary = Data.stage_payout(0, Data.DUEL_STAGE, false)
	check(int(duel_first.metals) == Data.DUEL_METALS and int(duel_repeat.metals) == 0,
		"provider: the duel pays its metal bounty once, never on repeats")


func _test_expedition_abort() -> void:
	# 打一半想换关是常态：中止要干净（不给奖励、不写通关记录、能立刻重开）。
	var model := Model.new()
	var provider = Provider.new(model)
	provider.auto_repeat = false
	# 3 人阵容：见 _test_expedition 里的说明（第 1 关按 3 人调）。
	model.state.camp = 8
	model.state.party = ["knight", "ranger", "cleric"]
	provider.request_stage(Expedition.stage_id_at(0))
	var gold := int(model.state.gold)
	provider.request_start()
	for i in range(60 * 3):
		provider.tick(1.0 / 60.0)
	check(provider.run.active(), "abort: the run is still live after a few seconds")
	check(provider.abort_run(), "abort: stopping a live run reports that something was stopped")
	check(not provider.run.active(), "abort: the interrupted run is gone")
	check(int(model.state.gold) == gold and not model.expedition_cleared(Expedition.stage_id_at(0)),
		"abort: an interrupted run pays nothing and does not count as cleared")
	check(not provider.abort_run(), "abort: aborting again has nothing left to stop")
	# 直接改选另一关：旧的那场必须被丢掉，不能两个 run 叠着跑
	# 3 人阵容：见 _test_expedition 里的说明（第 1 关按 3 人调）。
	model.state.camp = 8
	model.state.party = ["knight", "ranger", "cleric"]
	provider.request_stage(Expedition.stage_id_at(0))
	provider.request_start()
	for i in range(60 * 2):
		provider.tick(1.0 / 60.0)
	provider.request_stage(Expedition.stage_id_at(1))
	check(not provider.run.active() and provider.stage_index == 1,
		"abort: picking another stage mid-run stops the old run first")
	check(provider.preparation().reason.contains("中止"), "abort: the player is told why the run ended early")


## 并行挂机：槽位规则、成员互斥、标签切换、以及"打完默认刷同一关"这条口径。
func _test_party_identity() -> void:
	# ── 不变量：名单上写的人 = 战场上打的人 ────────────────────────────────
	#
	# 线上真出过的事故（2026-10-30，玩家截图）：存档把**槽位**和**职业**分开存
	# （槽位 knight → 统领/埃德加，槽位 ranger → 法师/莱恩），而队伍名单里存的是槽位 id。
	# 战场把槽位 id 当职业用，于是"莱恩·法师"在战场上被当成**游侠**打：
	# 立绘换成弓手、射程 3.8 而不是 2.8、出手间隔 1.05 而不是 1.9。
	# 因为上阵人数一个不差，从界面上完全看不出来 —— 只有对着职业看才会发现。
	#
	# 这一组断言**不看流程跑不跑得通**，只钉三条逻辑：
	#   ① 上阵人数 = 名单人数，名单外的人一个都不许上场；
	#   ② 每个单位的职业 / 立绘 / 数值 = 他**自己 archetype** 的那一套；
	#   ③ 同一件事在「名册卡片」和「战场」两处必须给出同一个答案。
	var model := Model.new()
	model.state.camp = 8
	model.state.slots = {
		"knight": {"archetype": "warden", "name": "埃德加"},
		"ranger": {"archetype": "mage", "name": "莱恩"},
		"cleric": {"archetype": "rogue", "name": "凯恩"},
	}
	var plain_talent := {"hp": 1.0, "atk": 1.0, "spd": 1.0}
	model.state.roster = [
		{"id": "knight", "archetype": "warden", "level": 1, "gear": 0, "broken": false,
			"awakened": false, "spec": "", "talent": plain_talent},
		{"id": "ranger", "archetype": "mage", "level": 1, "gear": 0, "broken": false,
			"awakened": false, "spec": "", "talent": plain_talent},
		{"id": "cleric", "archetype": "rogue", "level": 1, "gear": 0, "broken": false,
			"awakened": false, "spec": "", "talent": plain_talent},
	]
	model.state.party = ["knight", "ranger"]
	var run := Expedition.new()
	var errors: Array = run.begin(0, model.state.party, model.state.roster, 7, 0)
	check(errors.is_empty(), "identity: the listed party can start the first stage at all")
	var allies: Array = []
	for unit in run.snapshot().get("units", []):
		if String(unit.get("team", "")) == "red":
			allies.append(unit)
	check(allies.size() == model.state.party.size(),
		"identity: exactly as many units enter the field as the party lists (%d of %d)" % [
			allies.size(), model.state.party.size()])
	# 名单外的凯恩（槽位 cleric / 刺客）绝不许出现在战场上 —— 这就是玩家截图里那只"没上阵却在打"的单位。
	var intruder := false
	for unit in allies:
		if String(unit.get("visual", "")) == Data.visual_of("rogue"):
			intruder = true
	check(not intruder, "identity: a member who is not in the party never shows up on the field")
	# 单位的职业与立绘，一律取成员自己的 archetype（不是槽位号）。
	for i in allies.size():
		var slot_id := String(model.state.party[i])
		var member: Dictionary = model.state.roster[i]
		var archetype := StatMapper.archetype_of(slot_id, member)
		var unit: Dictionary = allies[i]
		check(String(unit.get("class_id", "")) == StatMapper.battle_class(archetype),
			"identity: slot %s fights as %s, not as the slot id" % [slot_id, archetype])
		check(String(unit.get("visual", "")) == Data.visual_of(archetype),
			"identity: slot %s is drawn with the %s artwork" % [slot_id, archetype])
	# 数值也是同一个来源：法师射程 2.5 格、游侠 3.5 格（都是 `Data.HEROES` 的口径，
	# 战斗定义会再补一个受击半径），拿错了一开打就露。
	var mage_row: Dictionary = StatMapper.definition("ranger", model.state.roster[1], 0)
	var mage_base: Dictionary = StatMapper.baseline("mage")
	var archer_base: Dictionary = StatMapper.baseline("archer")
	var mage_reach := float(Data.hero("mage").range) + StatMapper.HURT_RADIUS
	var archer_reach := float(Data.hero("ranger").range) + StatMapper.HURT_RADIUS
	check(is_equal_approx(float(mage_row.range), snappedf(mage_reach, 0.01)) and mage_reach < archer_reach,
		"identity: a slot holding a mage is given the mage's range (%.2f), not the archer's (%.2f)" % [
			mage_reach, archer_reach])
	check(is_equal_approx(float(mage_row.attack_interval), float(mage_base.attack_interval))
		and not is_equal_approx(float(mage_base.attack_interval), float(archer_base.attack_interval)),
		"identity: a slot holding a mage keeps the mage's attack interval")
	check(is_equal_approx(float(mage_row.damage), float(mage_base.damage)),
		"identity: a slot holding a mage keeps the mage's damage template")
	# ③ 跨层一致：名册卡片上的职业/立绘，必须和战场算出来的一模一样。
	var cards: Dictionary = model.snapshot().get("members", {})
	for i in allies.size():
		var slot_id := String(model.state.party[i])
		var card: Dictionary = cards.get(slot_id, {})
		var hero_row: Dictionary = card.get("hero", {})
		check(not hero_row.is_empty() and String(card.get("battle_class", "")) == String(allies[i].get("class_id", "")),
			"identity: the roster card and the battlefield agree on %s's battle class" % slot_id)
		check(String(hero_row.get("visual_id", "")) == String(allies[i].get("visual", "")),
			"identity: the roster card and the battlefield agree on %s's artwork" % slot_id)
	# 旧存档兜底：成员没有 archetype 时，"槽位号即职业"，行为与随机化之前完全一致。
	var legacy := Expedition.new()
	legacy.begin(0, ["knight"], [{"id": "knight", "level": 1, "gear": 0, "broken": false,
		"awakened": false, "spec": "", "talent": plain_talent}], 3, 0)
	var legacy_visual := ""
	for unit in legacy.snapshot().get("units", []):
		if String(unit.get("team", "")) == "red":
			legacy_visual = String(unit.get("visual", ""))
	check(legacy_visual == Data.visual_of("knight"),
		"identity: a member without archetype still falls back to the slot id")


func _test_idle_squads() -> void:
	# 槽位规则本身是纯函数，先钉死它：每 2 人一档，最少 1 个、最多 IDLE_SLOTS_LIMIT 个。
	check(Data.idle_slots(3) == 1 and Data.idle_slots(4) == 2 and Data.idle_slots(6) == 3,
		"idle: every two members buy one more idle slot")
	check(Data.idle_slots(0) == 1 and Data.idle_slots(99) == Data.IDLE_SLOTS_LIMIT,
		"idle: the slot count is clamped to one at the bottom and to the cap at the top")
	check(Data.next_idle_slot_gap(3) == 1 and Data.next_idle_slot_gap(6) == -1,
		"idle: the hint names exactly how many more members unlock the next slot")

	# 4 个人 = 2 个挂机位。**没有人同时站在两个位子里**，1 号位永远跟着旅团页的出征名单。
	var model := Model.new()
	model.state.camp = 8
	model.state.party = ["knight", "ranger", "cleric"]
	model.state.roster.append({"id": "mage", "archetype": "mage", "level": 1, "gear": 0,
		"broken": false, "awakened": false, "spec": "",
		"talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}})
	var provider = Provider.new(model)
	check(provider.squad_count() == 2, "idle: four members open a second idle slot")
	var rows: Array = provider.squads()
	var lead: Array = rows[0].ids
	var second: Array = rows[1].ids
	check(not lead.is_empty() and not second.is_empty(), "idle: both slots get a party to work with")
	var shared := 0
	for id in lead:
		if second.has(id):
			shared += 1
	check(shared == 0, "idle: a member never stands in two idle squads at once")
	check(lead == model.state.party, "idle: the first slot always mirrors the party picked in the roster page")
	check(not second.has("knight"), "idle: the auto-filled slot only takes members nobody else claimed")

	# 1 号位开工，切到 2 号标签再切回来：后台那一场必须继续走，不许被归零。
	provider.select_squad(0)
	provider._seed = 7
	provider.request_stage(Expedition.stage_id_at(0))
	provider.request_start()
	check(provider.run.active(), "idle: 出发 starts the fight on the current tab")
	for i in range(60 * 2):
		provider.tick(1.0 / 60.0)
	var before := float(provider.run.snapshot().get("elapsed", 0.0))
	provider.select_squad(1)
	for i in range(60 * 2):
		provider.tick(1.0 / 60.0)
	provider.select_squad(0)
	var after := float(provider.run.snapshot().get("elapsed", 0.0))
	check(provider.run.active() and after > before,
		"idle: a background slot keeps fighting while another tab is on screen")
	check(provider.stage_index == 0, "idle: switching tabs does not move the slot to another stage")

	# 首通：打完自动推进到下一关（这是唯一会前进的情况）。
	var pushed: Array = []
	provider.battle_changed.connect(func(snap): pushed.append(snap))
	var guard := 0
	while provider.run.active() and guard < 60 * 400:
		provider.tick(1.0 / 60.0)
		guard += 1
	check(model.expedition_cleared(Expedition.stage_id_at(0)), "idle: the first clear is recorded")
	var settlement: Dictionary = {}
	if not pushed.is_empty():
		settlement = pushed[-1].get("settlement", {})
	check(bool(settlement.get("advance", false)) and not String(settlement.get("advance_label", "")).is_empty(),
		"idle: the settlement announces the walk-on after a first clear")
	# 战后小憩 4 秒后自己开下一场，落点是首通推进上去的那一关。
	for i in range(60 * 5):
		provider.tick(1.0 / 60.0)
	check(provider.stage_index == 1 and provider.run.active(),
		"idle: a first clear walks on to the next stage by itself")

	# 回到已经通关的第 1 关再打一场：重复刷**不许**往前走。
	provider._seed = 7
	provider.request_stage(Expedition.stage_id_at(0))
	provider.request_start()
	guard = 0
	while provider.run.active() and guard < 60 * 400:
		provider.tick(1.0 / 60.0)
		guard += 1
	check(provider.stage_index == 0, "idle: a repeat win never walks on — it keeps farming the same stage")
	settlement = {}
	if not pushed.is_empty():
		settlement = pushed[-1].get("settlement", {})
	check(not bool(settlement.get("advance", false)),
		"idle: the settlement says outright that it will stay on this stage")
	for i in range(60 * 6):
		provider.tick(1.0 / 60.0)
	check(provider.stage_index == 0 and provider.run.active(),
		"idle: after the break the very same stage starts again")

	# 「返回地图」= 暂停，不是"等 4 秒又自己开起来"。
	check(provider.abort_run(), "idle: abort stops a live fight")
	for i in range(60 * 8):
		provider.tick(1.0 / 60.0)
	check(not provider.run.active() and provider.stage_index == 0,
		"idle: an aborted slot stays stopped instead of restarting itself")
	check(provider.preparation().reason.contains("中止") or provider.preparation().reason.contains("出发"),
		"idle: a stopped slot tells the player how to start it again")


func _test_saves() -> void:
	var state := Data.starting_state()
	check(not SaveStore.validate(state).is_empty(), "valid initial state accepted")
	check(SaveStore.validate({}).is_empty() and SaveStore.validate(null).is_empty(), "missing and invalid JSON rejected")
	var bad := state.duplicate(true)
	bad.gold = -1
	check(SaveStore.validate(bad).is_empty(), "negative resources rejected")
	bad = state.duplicate(true)
	bad.roster[0].level = 1.5
	check(SaveStore.validate(bad).is_empty(), "fractional levels rejected")
	bad = state.duplicate(true)
	bad.party = ["knight", "knight"]
	check(SaveStore.validate(bad).is_empty(), "duplicate deployed heroes rejected")
	bad = state.duplicate(true)
	bad.party = ["mage"]
	check(SaveStore.validate(bad).is_empty(), "save cannot deploy unowned hero")
	bad = state.duplicate(true)
	bad.region = 2
	check(SaveStore.validate(bad).is_empty(), "save cannot select locked region")
	# 远征「已通关」列表：形状要合法，但不要求 id 一定在今天的关卡表里（以后会加关卡）。
	bad = state.duplicate(true)
	bad.cleared = ["r1_s1", "r9_s9"]
	check(SaveStore.validate(bad).cleared.size() == 2, "cleared stages survive validation, including future stage ids")
	bad = state.duplicate(true)
	bad.cleared = ["r1_s1", "r1_s1"]
	check(SaveStore.validate(bad).is_empty(), "duplicate cleared ids are rejected")
	bad = state.duplicate(true)
	bad.cleared = [1]
	check(SaveStore.validate(bad).is_empty(), "non-string cleared ids are rejected")
	bad = state.duplicate(true)
	bad.erase("cleared")
	check(SaveStore.validate(bad).cleared.is_empty(), "a save from before the field existed loads as nothing cleared")
	var store := SaveStore.new("user://unit_test_%d.json" % Time.get_ticks_usec())
	check(store.write(state) == OK, "save write succeeds")
	var loaded := store.read()
	check(loaded.roster == state.roster and loaded.gold == state.gold, "JSON round-trip preserves progress")
	state.gold = 12345
	check(store.write(state) == OK and store.read().gold == 12345, "save atomically replaces prior file")
	var file := FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	check(store.read().gold == Data.starting_state().gold and not store.warning.is_empty(), "corrupt main save recovers validated backup")
	DirAccess.remove_absolute(store.path)
	check(store.read().gold == Data.starting_state().gold, "missing main save recovers validated backup")
	file = FileAccess.open(store.path, FileAccess.WRITE)
	file.store_string('{"version":%d}' % (SaveStore.CURRENT_VERSION + 1))
	file.close()
	check(store.read().is_empty() and not store.writable and store.write(state) != OK, "future-version save is protected from overwrite")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(store.path + suffix):
			DirAccess.remove_absolute(store.path + suffix)


## 装备物品化：一把职业武器 + 一件共用盔甲。
##
## 这一组守的是那次改动的三条承诺：
## 1. 每个职业**恰好**有一把自己的白纸武器，材料线跟着职业走（不是另抄一份）；
## 2. 武器只管攻击与出手节奏，**一点生命都不给** —— 生命归等级与天赋；
## 3. 盔甲给的是**固定值减伤**（不是比例），而且永远最少扣 1 点。
func _test_gear_items() -> void:
	# 1) 表本身：六个职业一把，名字都有，材料线跟 HEROES 对齐。
	var complete := true
	var materials_ok := true
	for slot_id in Data.SLOTS:
		var id := String(slot_id)
		var weapon: Dictionary = Data.weapon(id)
		complete = complete and not weapon.is_empty() and not String(weapon.name).is_empty() \
			and not String(weapon.id).is_empty()
		materials_ok = materials_ok and String(weapon.material) == Data.material_of(id)
	check(complete, "gear: every class owns one named white-paper weapon")
	check(materials_ok, "gear: a weapon's material line is the class's own, not a second copy")
	check(Data.WEAPONS.size() == Data.HEROES.size(),
		"gear: the weapon table has exactly one entry per class, no spares")
	check(not Data.armor_name().is_empty() and Data.armor_forge_material() == "wood",
		"gear: the single shared armor exists and is paid in the camp's generic wood")
	check(Data.weapon("knight").name != Data.weapon("warden").name,
		"gear: two classes never share one weapon name")

	# 2) 武器不加生命；盔甲不加攻击。两条成长轴必须互相不越界。
	var bare := {"id": "knight", "archetype": "knight", "level": 1, "gear": 0, "spec": "",
		"talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}}
	var honed := bare.duplicate(true)
	honed.gear = Data.MAX_GEAR
	check(int(Data.stats(honed, 0).hp) == int(Data.stats(bare, 0).hp),
		"gear: a weapon never adds hp — that is the armor's job now")
	check(int(Data.stats(honed, 0).atk) > int(Data.stats(bare, 0).atk),
		"gear: a weapon raises attack")
	check(float(Data.stats(honed, 0).interval) < float(Data.stats(bare, 0).interval),
		"gear: a weapon shortens the swing interval")
	check(int(Data.stats(bare, Data.MAX_GEAR).atk) == int(Data.stats(bare, 0).atk),
		"gear: the armor never touches attack")
	check(float(Data.stats(bare, 0).toughness) == 0.0,
		"gear: an un-upgraded armor gives no damage reduction at all")
	check(Data.armor_toughness(Data.MAX_GEAR) > Data.armor_toughness(5) * 2.0,
		"gear: toughness grows faster than linearly so late upgrades still matter")
	var shared := {"id": "mage", "archetype": "mage", "level": 1, "gear": 0, "spec": "",
		"talent": {"hp": 1.0, "atk": 1.0, "spd": 1.0}}
	check(float(Data.stats(shared, 6).toughness) == float(Data.stats(bare, 6).toughness),
		"gear: one armor level means the same toughness for every class (it is one shared item)")

	# 3) 内核：按固定值减伤，最少 1 点。
	var plain := _toughness_hits(0.0)
	var plated := _toughness_hits(8.0)
	var over := _toughness_hits(999.0)
	check(not plain.is_empty() and not plated.is_empty(),
		"gear: the probe fight actually lands hits (%d / %d)" % [plain.size(), plated.size()])
	var all_plain_20 := true
	for amount in plain:
		all_plain_20 = all_plain_20 and is_equal_approx(float(amount), 20.0)
	check(all_plain_20, "gear: with no armor a 20-damage hit takes the full 20")
	var all_plated_12 := true
	for amount in plated:
		all_plated_12 = all_plated_12 and is_equal_approx(float(amount), 12.0)
	check(all_plated_12, "gear: toughness 8 shaves a flat 8 off every 20-damage hit")
	var all_over_1 := true
	for amount in over:
		all_over_1 = all_over_1 and is_equal_approx(float(amount), 1.0)
	check(all_over_1, "gear: toughness never immunises — every hit still costs at least 1 hp")

	# 4) 远征把盔甲等级真的带进了战场：同样的队伍，带甲的一方能多扛几下。
	var roster: Array = Data.starting_state().roster.duplicate(true)
	for member in roster:
		member["level"] = 10
		member["gear"] = 0
	var armored := Expedition.new()
	check(armored.begin(Expedition.stage_index(0, 3), ["knight", "ranger"], roster, 11,
		Data.MAX_GEAR).is_empty(), "gear: a run accepts the shared armor level")
	var found := false
	for unit in armored.snapshot().units:
		if String(unit.get("team", "")) == "red" and int(unit.get("id", "").substr(1)) == 0:
			found = float(unit.get("toughness", 0.0)) > 0.0
	check(found, "gear: the player's units enter the battle carrying the armor's toughness")

	# 5) 模型层：盔甲强化是**全局**的，一次付费全队受益，且存档里只有一个等级。
	var model := Model.new()
	model.state.gold = 100000
	model.state.wood = 100000
	var gear_before := int(model.state.armor_gear)
	var gold_before := int(model.state.gold)
	var wood_before := int(model.state.wood)
	check(model.forge_armor(), "gear: the shared armor can be upgraded")
	check(int(model.state.armor_gear) == gear_before + 1,
		"gear: one armor upgrade raises exactly one shared level")
	check(int(model.state.gold) == gold_before - Data.armor_forge_gold_cost(gear_before)
		and int(model.state.wood) == wood_before - Data.armor_forge_amount(gear_before),
		"gear: armor charges wood and gold exactly once")
	var everyone := true
	for member in model.state.roster:
		everyone = everyone and int(member.gear) == 0
	check(everyone, "gear: upgrading the armor never touches anyone's weapon")
	check(int(model.export_state().armor_gear) == gear_before + 1,
		"gear: the armor level round-trips through the save")
	# 营火/成就之外的第四条墙：盔甲练满之后不能再买。
	model.state.armor_gear = Data.MAX_GEAR
	var capped: Dictionary = model.availability("forge_armor", "")
	check(not capped.ok and String(capped.reason).contains("顶"),
		"gear: a maxed armor reports that it is maxed instead of hiding behind gold")
	check(not model.forge_armor(), "gear: a maxed armor cannot be upgraded past the ceiling")


## 造一场"只有一个攻方、一个受方"的探针战斗，返回受方吃到的每一下伤害。
## 受方血量给到 10 万，是为了让它活到超时，把整场里的每一下都收齐。
## 站位沿用关卡 1 的合法部署格：红方在左、蓝方在右，双方走过去对砍。
func _toughness_hits(toughness: float) -> Array:
	var classes: Dictionary = BattleConfig.classes()
	var probe = Sim.new()
	var errors: Array[String] = probe.start(Expedition.map_of(0).duplicate(true), [
		{"id": "a", "team": "red", "class_id": "tank", "position": Vector2(0.5, 2.5),
			"definition": {"hp": 100000.0, "damage": 0.0, "toughness": toughness}},
		{"id": "b", "team": "blue", "class_id": "warrior", "position": Vector2(8.5, 2.5),
			"definition": {"hp": 100000.0, "damage": 20.0}}],
		classes, {"timeout": 20.0})
	if not errors.is_empty():
		return []
	var amounts: Array = []
	var guard := 0
	while String(probe.get_status()) == "running" and guard < 2000:
		probe.step()
		guard += 1
		for event in probe.drain_events():
			if String(event.get("type", "")) == "damage" \
				and String(event.get("target_id", "")) == "a":
				amounts.append(float(event.get("amount", 0.0)))
	return amounts


## 数值编辑器（设置 → 开发测试）。它改的是**全局静态变量**，所以这组用例
## 进去先 reset、出来也 reset —— 漏一处还原，后面所有价格/上限断言都会跟着漂。
func _test_tuning() -> void:
	# 不读 user://tuning.json：那是我自己试玩时存的覆盖值，读进来再 reset 只是多绕一圈，
	# 而且万一 reset 有漏项，整个套件就会跟着那台机器上的存档飘。冒烟同理（见 main.gd）。
	Tuning.ensure_loaded(false)
	Tuning.reset_all()

	var total: int = Tuning.rows().size()
	check(total >= 60, "tuning: the editor exposes the growth numbers (%d params)" % total)
	var keys := {}
	var groups := {}
	var well_formed := true
	for row in Tuning.rows():
		keys[String(row.key)] = true
		groups[String(row.group)] = true
		well_formed = well_formed and row.get("get") is Callable and row.get("set") is Callable \
			and float(row.min) <= float(row.max) and not String(row.label).is_empty()
	check(keys.size() == total and well_formed,
		"tuning: every parameter has a unique key, a label and a readable range")
	check(groups.size() == Tuning.GROUPS.size(),
		"tuning: parameters fill all %d declared sections" % Tuning.GROUPS.size())

	# 1) 硬墙：改底数，角色等级上限立刻跟着变（营火 Lv.4 → 6）
	var shipped_wall: int = Data.level_cap(4)
	Tuning.set_value("level_cap_base", 2)
	check(Data.level_cap(4) == 6, "tuning: the hard wall follows the edited base (camp 4 -> Lv.6)")
	check(Tuning.is_overridden("level_cap_base") and int(Tuning.default_of("level_cap_base")) == 5,
		"tuning: an edited row is flagged while its default stays on record")
	Tuning.set_value("level_cap_base", 5)
	check(Data.level_cap(4) == shipped_wall, "tuning: putting the base back restores the shipped wall")

	# 2) 价格曲线：升级底价、强化底价都走调参表
	var level_cost: int = Data.level_cost({"level": 3})
	Tuning.set_value("level_cost_base", 70)
	check(Data.level_cost({"level": 3}) > level_cost * 5,
		"tuning: level prices follow the edited base (70 vs 7 = 10x)")
	Tuning.set_value("level_cost_base", 7)
	check(Data.level_cost({"level": 3}) == level_cost, "tuning: level prices return to normal with the base")

	# 3) 营火产出：每级产金率
	var camp_gold: int = Data.camp_gold(10)
	Tuning.set_value("camp_gold_per_level", 0.5)
	check(Data.camp_gold(10) == 5, "tuning: camp income follows the edited per-level rate")
	Tuning.set_value("camp_gold_per_level", 0.15)
	check(Data.camp_gold(10) == camp_gold, "tuning: camp income returns with the rate")

	# 4) 营火上限：一个大关卡都没打通的玩家，上限就是底数
	Tuning.set_value("camp_cap_base", 4)
	check(Data.camp_cap(0) == 4 and Data.camp_cap(1) == 4 + Data.CAMP_CAP_STEP,
		"tuning: the camp ceiling follows the edited base and keeps its per-region step")

	# 5) 区域掉落：改完立刻影响 stage_reward（两条线取的是同一份数据）
	Tuning.set_value("region0_gold", 99)
	check(int(Data.REGIONS[0].gold) == 99 and int(Data.stage_reward(0, 1).gold) == 99,
		"tuning: region loot feeds stage rewards straight away")
	Tuning.set_value("region0_gold", 8)

	# 6) 职业数值：我方与内核是两张表，各改各的
	Tuning.set_value("我方_tank_hp", 999.0)
	Tuning.set_value("内核_tank_hp", 888.0)
	check(is_equal_approx(float(PlayerConfig.classes()["tank"]["hp"]), 999.0)
		and is_equal_approx(float(BattleConfig.classes()["tank"]["hp"]), 888.0),
		"tuning: player and core class tables are edited independently")

	# 7) 非法输入与越界：不静默写 0，也不许超出声明范围
	check(Tuning.parse_text(Tuning.entry("max_level"), "abc") == null
		and Tuning.parse_text(Tuning.entry("max_level"), "") == null,
		"tuning: non-numeric input is rejected instead of becoming 0")
	check(Tuning.parse_text(Tuning.entry("max_level"), "1234") == 500,
		"tuning: typed input is clamped to the declared maximum")
	Tuning.set_value("max_level", 99999)
	check(Data.MAX_LEVEL == 500, "tuning: out-of-range writes are clamped the same way")
	check(Tuning.set_value("no_such_param", 1) == null, "tuning: unknown keys are ignored")

	# 8) 落盘与还原。先清一次覆盖表：上面那些 set 就算改回了原值也还挂在覆盖表上，
	#    不清的话存下去的条数不是 2 —— 这正是"改回原值"和"没改过"的区别。
	var path := "user://unit_tuning.json"
	Tuning.reset_all()
	Tuning.set_value("camp_cap_base", 4)
	Tuning.set_value("level_cap_base", 2)
	check(Tuning.save_to(path), "tuning: overrides are written to a separate file")
	Tuning.reset_all()
	check(int(Data.CAMP_CAP_BASE) == 12 and Data.level_cap(4) == 9,
		"tuning: reset puts the shipped values back before reloading")
	var applied: int = Tuning.load_from(path)
	check(applied == 2 and int(Data.CAMP_CAP_BASE) == 4 and Data.level_cap(4) == 6,
		"tuning: saved overrides come back exactly (%d applied)" % applied)

	# 9) 收尾：全部还原，连临时文件一起删掉 —— 后面的用例依赖默认数值
	Tuning.reset_all()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(int(Data.MAX_LEVEL) == 40 and int(Data.CAMP_CAP_BASE) == 12
		and is_equal_approx(float(PlayerConfig.classes()["tank"]["hp"]), 300.0),
		"tuning: the whole game is back on shipped numbers after the checks")
	check(Tuning.overridden_count() == 0, "tuning: no override survives the test")
