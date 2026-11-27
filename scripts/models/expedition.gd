extends RefCounted
## 养成战斗（远征）：把养成的队伍丢进 2D 战斗核心，和电脑刷出来的敌人打一场。
##
## 战斗规则、地图格式、受击形状全部来自 scripts/battle_core/point_circle——
## 这里只负责「从养成状态生成双方单位」「关卡数据」「波次编排」「结算奖励」。
##
## 一关 = 若干波，波与波之间回满血再打下一波（"补给"）。
## 节奏按"屏幕上的秒数"来定：单波 30 秒上限、实际 12~20 秒打完，整关 45~65 秒。
## 时间靠**波数**堆，难度靠**敌方血量/伤害系数**调，两者互不干扰。
##
## 内核是 60Hz 定步，如果按真实时间推进，一波要 20 多秒，看着太磨。
## 所以内核按 BATTLE_TEMPO 倍速跑，而对外所有时间（HUD、进度条、结算秒数）
## 仍然是**真实秒数**——节奏变快，读数和上限都不变。
##
## 单单位数值：内核的 definitions 以职业为键（只认四个职业），同职业的敌我单位会
## 共用一套数值。远征给每个 placement 单独带一份 definition 覆盖职业数值
## （sim.gd 里标了 [PvE 扩展] 的那几行），所以同职业的两个己方角色、以及敌方的
## 逐关成长都不会互相污染。

const Data = preload("res://scripts/models/game_data.gd")
const Sim = preload("res://scripts/battle_core/point_circle/sim.gd")
const Config = preload("res://scripts/battle_core/point_circle/config.gd")
const StatMapper = preload("res://scripts/models/stat_mapper.gd")

const STEP := 1.0 / 60.0
## 内核推进倍速。战斗内核是按"一刀一刀"设计的，按真实时间跑一波要 20 秒以上，
## 玩家盯着看会觉得慢；这里把内核放大 1.6 倍速跑，屏幕上的手感就对了。
## 只影响内核步进的快慢，不影响任何数值——双方攻速、伤害、血量都是同一套。
const BATTLE_TEMPO := 1.6
## 单波硬上限，单位是**真实秒**：
## 换算成内核时间（× BATTLE_TEMPO）后作为 timeout 传下去，到点内核判和，
## 我们按"没赢就是输"处理。正常情况下 12~20 秒就打完了，这个上限只是兜底。
##
## 这是**默认值**，不是全局常数：模板里可以写 `"seconds"` 覆盖（区域决斗就写了 45）。
## 取值的唯一入口是 `wave_limit(stage_index)` —— 秒表、内核 timeout、进度条分母
## 都从它拿，别在这里直接引用 WAVE_SECONDS。
const WAVE_SECONDS := 30.0
## 波次之间的补给停顿（回满血的"喘息"）。
const WAVE_PAUSE := 1.2

## 区域之间的强弱差距取 REGIONS 基准值的**阻尼幂**，而不是原样相乘。
## 原样相乘会让第三个区域变成第一区域的 4.6 倍血，那不是"更难"，那是"换了个游戏"；
## 0.5 次幂之后差距落在 1.0 / 1.6 / 2.2 倍，正好是一轮区域养成能追上的量级。
const REGION_DAMP := 0.5

## 敌方数值随队伍平均等级成长：挂机游戏要的是"每关都打这么久"，
## 而不是"练高了之后 16 秒横扫"——那样关卡时间会随养成崩掉。
## 血量跟得紧（接近我方攻击成长），伤害跟得松（我方生命成长更快），
## 于是"等级越高，越站得住"，进度体现在能打更后面的关，而不是把前面的关刷更快。
const LEVEL_HP_STEP := 0.09
const LEVEL_DMG_STEP := 0.05

## 地图一律用内核的地图格式（point-circle-battle-v1）：
##   deployment → "1" 红方部署位 / "2" 蓝方部署位 / "0" 不可部署
##   terrain    → "." 地面 / "#" 墙（只挡移动，不挡弹道）/ "F" 固定远程位（只允许法师与射手）
## 省略 terrain 时整张图都是地面。墙格不允许同时是可部署格，这条由内核校验。
const LAYOUTS_PATH := "res://data/expedition/layouts.json"
static var _layouts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUTS_PATH))
static var MAPS: Dictionary = _read_maps(_layouts.maps)

static func _read_maps(entries: Dictionary) -> Dictionary:
	var maps := {}
	for id in entries:
		var errors: Array[String] = []
		var map_data := Config.normalize_map(entries[id],errors)
		if map_data.get("id") != id: errors.append("布局键与 map.id 不一致")
		if errors.is_empty(): maps[id] = map_data
		else: push_error("地图布局 %s：%s" % [id,"，".join(errors)])
	return maps

static func layout_id_at(index: int) -> String:
	if index < 0 or index >= total_stages(): return "camp_road"
	var slot := stage_of(index) - 1
	var id := stage_id_at(index)
	if _layouts.by_stage.has(id): return str(_layouts.by_stage[id])
	var old_key:="r%d_s%d"%[region_of(index)+1,slot+1]
	if _layouts.by_stage.has(old_key):return str(_layouts.by_stage[old_key])
	return str(_layouts.default_by_slot[slot]) if slot < _layouts.default_by_slot.size() else ""

## 每个区域复用五个关卡模板，并从 Data.REGIONS 读取区域系数。
## 一个区域 5 关（1~4 挑战关卡可无限刷，第 5 关是区域决斗），十个区域共 50 关。
## 这样调整节奏只要改模板，整条阶梯跟着动；加区域也不用再抄一遍波次。
##
## 模板里的 hp / dmg 是**相对职业基准的倍数**，只描述"这一关是什么形状"；
## 区域之间的强弱由 `_region_factor()` 从 Data.REGIONS 的表里推出来，不在这里写死。
## 挂机关卡的节奏是"血厚但打得慢"——所以 hp 系数远大于 dmg 系数。
const STAGE_TEMPLATES := [
	{"desc": "迎击三波散兵，约需 45 秒。", "scale": 1.0,
		"waves": [
			{"enemies": [{"class_id": "warrior", "cell": [8, 2], "hp": 2.0, "dmg": 0.22},
				{"class_id": "warrior", "cell": [8, 5], "hp": 2.0, "dmg": 0.22}]},
			{"enemies": [{"class_id": "warrior", "cell": [8, 1], "hp": 2.4, "dmg": 0.24},
				{"class_id": "archer", "cell": [9, 6], "hp": 2.2, "dmg": 0.20}]},
			{"enemies": [{"class_id": "warrior", "cell": [8, 3], "hp": 2.8, "dmg": 0.26},
				{"class_id": "archer", "cell": [9, 2], "hp": 2.6, "dmg": 0.22}]}]},
	{"desc": "三波混编部队将隔墙对射。", "scale": 1.0,
		"waves": [
			{"enemies": [{"class_id": "tank", "cell": [8, 3], "hp": 2.2, "dmg": 0.28},
				{"class_id": "warrior", "cell": [8, 1], "hp": 2.8, "dmg": 0.30}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 2], "hp": 2.4, "dmg": 0.30},
				{"class_id": "archer", "cell": [9, 5], "hp": 3.0, "dmg": 0.28}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 4], "hp": 2.6, "dmg": 0.32},
				{"class_id": "warrior", "cell": [8, 2], "hp": 3.2, "dmg": 0.34},
				{"class_id": "archer", "cell": [9, 1], "hp": 3.2, "dmg": 0.30}]}]},
	{"desc": "迎战三波重编部队，约需 55 秒。", "scale": 1.0,
		"waves": [
			{"enemies": [{"class_id": "tank", "cell": [8, 3], "hp": 2.4, "dmg": 0.34},
				{"class_id": "mage", "cell": [9, 2], "hp": 2.6, "dmg": 0.28},
				{"class_id": "warrior", "cell": [8, 5], "hp": 2.8, "dmg": 0.36}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 2], "hp": 2.6, "dmg": 0.36},
				{"class_id": "mage", "cell": [9, 4], "hp": 2.9, "dmg": 0.30},
				{"class_id": "archer", "cell": [9, 1], "hp": 3.0, "dmg": 0.36}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 4], "hp": 2.5, "dmg": 0.34},
				{"class_id": "mage", "cell": [9, 3], "hp": 2.8, "dmg": 0.28},
				{"class_id": "archer", "cell": [9, 5], "hp": 2.9, "dmg": 0.36},
				{"class_id": "warrior", "cell": [8, 1], "hp": 2.9, "dmg": 0.38}]}]},
	{"desc": "抵挡前锋营的四波攻势，约需 70 秒。", "scale": 1.0,
		"waves": [
			{"enemies": [{"class_id": "tank", "cell": [8, 3], "hp": 2.6, "dmg": 0.36},
				{"class_id": "warrior", "cell": [8, 1], "hp": 3.0, "dmg": 0.38},
				{"class_id": "archer", "cell": [9, 6], "hp": 2.8, "dmg": 0.34}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 2], "hp": 2.8, "dmg": 0.38},
				{"class_id": "mage", "cell": [9, 4], "hp": 3.0, "dmg": 0.32},
				{"class_id": "archer", "cell": [9, 1], "hp": 3.0, "dmg": 0.36}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 4], "hp": 3.0, "dmg": 0.40},
				{"class_id": "warrior", "cell": [8, 2], "hp": 3.2, "dmg": 0.42},
				{"class_id": "mage", "cell": [9, 3], "hp": 3.0, "dmg": 0.34}]},
			{"enemies": [{"class_id": "tank", "cell": [8, 3], "hp": 3.2, "dmg": 0.42},
				{"class_id": "warrior", "cell": [8, 5], "hp": 3.4, "dmg": 0.44},
				{"class_id": "archer", "cell": [9, 2], "hp": 3.2, "dmg": 0.38},
				{"class_id": "mage", "cell": [9, 6], "hp": 3.0, "dmg": 0.34}]}]},
	# 区域决斗：单波、四打一，敌方是一个血量极高的首领 + 两个护卫。
	# 只有一档奖励（首通给秘银），打完这一区域就结束了 —— 它是区域的收束，不是可刷的关。
	# 单波意味着"满血打一场"，比四波的第 4 关容易得多，所以数值必须明显抬上去，
	# 否则玩家会觉得"最后一关是白送的"，区域收束就没有分量。
	#
	# **首领波的时限比普通波长**（seconds 覆盖 WAVE_SECONDS）。30 秒那个上限是按
	# "3~4 只杂兵、12~20 秒打完"标定的；首领一条命就是杂兵的 4~5 倍血，拿同一个
	# 上限去卡它，玩家输的原因是"打不完"而不是"打不过"——两三个人的队伍在等级硬墙上
	# 卡死在第 5 关就是这么来的（满编制打赢只要 13 秒，2 人满级也差一大截）。
	# 45 秒不是把难度抹掉：首领血量仍然是杂兵的 3 倍以上，只是不再被秒表判负。
	# 首领本人由 `boss: true` 标记，造型走 BOSS_VISUALS，和杂兵长得不一样。
	{"desc": "首领决战只有一波，需要 3 名追随者。", "scale": 1.0, "duel": true,
		"seconds": 45.0,
		"waves": [
			{"enemies": [{"class_id": "tank", "cell": [8, 3], "hp": 11.0, "dmg": 0.72, "boss": true},
				{"class_id": "mage", "cell": [9, 2], "hp": 3.6, "dmg": 0.42},
				{"class_id": "archer", "cell": [9, 5], "hp": 3.6, "dmg": 0.44}]}]},
]

## 敌方职业 → 怪物造型（Monsters 目录下的九个之一）。
const ENEMY_VISUALS := {
	"warrior": "Monsters/Swamp/Infiltrator",
	"archer": "Monsters/Undead/Scout",
	"mage": "Monsters/Void/VoidMage",
	"tank": "Monsters/Void/Colossus",
}

## 区域首领按 Data.REGIONS 的路线顺序取造型。
##
## **必须和 ENEMY_VISUALS 里那四个造型全都不同**。决斗首领的战斗职业就是 tank，
## 和前面几关的 tank 杂兵同一个 class_id；两边共用造型的话，玩家从外观上分不出
## "这只是个厚皮前排"还是"这是这一区的收束"，会拿打杂兵的经验去接一个 11 倍血的怪，
## 然后当场团灭。造型是最便宜的难度提示，不该省。
const BOSS_VISUALS := [
	"Monsters/Swamp/FungalGiant",
	"Monsters/Swamp/Basilisk",
	"Monsters/Void/RiftColossus",
	"Monsters/Swamp/Hydra",
	"Monsters/Swamp/BogHag",
	"Monsters/Void/AstralDevourer",
	"Monsters/Undead/Banshee",
	"Monsters/Undead/DreadKnight",
	"Monsters/Inferno/MagmaColossus",
	"Monsters/Inferno/PitLord",
]

## 奖励结构（和营地挂机刻意做出区别）：
## - 营地挂机：每次胜利都给全额金币/木材，并推进区域/关卡指针 → 稳定、可预期的细水长流。
## - 远征：整关 45~70 秒，首通给满额 + 秘银（一次性大额），
##   之后重复刷只给 Data.REPEAT_RATE 的金币/木材、不再给秘银 → 鼓励往前推，而不是把第一关刷到天荒地老。
## 具体数字**不在这里写**：统一由 Data.stage_reward() 算，两条线才不会各给一个数。

## 我方五个上阵格（格心）。地图 10×8，前四席在第 3、5 行，第五席位于后排中间，
## 不然单位全挤在上半屏，下半屏空着像没画完。第 0~1 列必须是红方部署位。
const SLOTS := [Vector2i(0, 2), Vector2i(1, 2), Vector2i(0, 4), Vector2i(1, 4), Vector2i(0, 3)]

var _sim: RefCounted = null
var _stage := -1
var _wave := 0
var _elapsed := 0.0
var _wave_elapsed := 0.0
var _accum := 0.0
var _pause := 0.0
var _finished := false
var _result := ""
## 这一关是"同归于尽"打下来的：最后一波双方全灭，敌人的血条清空了，我方也躺平了。
## 它算胜利（对面没了，关就在那儿），但要在结算里说清楚代价，也是隐藏成就的判据。
var _mutual := false
var _party: Array = []
var _roster: Array = []
var _unit_mods: Dictionary = {}
var _slots: Dictionary = {}
var _custom_placements: Dictionary = {}
var _visuals: Dictionary = {}
## 这一波里哪些单位是首领（template 里带 boss: true 的那些）。
## 界面靠它把首领画得更大、血条换金色；结算和快照也用它。
var _bosses: Dictionary = {}
## 只读界面展示用单位属性缓存（攻 / 攻速 / 移速 / 范围 / 名字与职业），零侵入战斗内核。
var _unit_meta: Dictionary = {}
var _events: Array = []
## 最近的命中反馈（谁被谁打到了）。内核的 hit 事件是一次性的，
## 界面需要它停留几百毫秒才看得见，所以这里带一个会衰减的寿命。
## 不做"伤害数字"是刻意的：挂机游戏里数字会糊满屏幕，闪一下 + 火花足够读懂。
var _hits: Array = []
## 命中反馈在界面上停留多久（真实秒）。
const HIT_LIFE := 0.26
const SPELL_HIT_LIFE := 0.50
## 伤害跳字（克制像素数字）在界面上停留多久（真实秒）。
const DAMAGE_POPUP_LIFE := 0.58
var _damage_popups: Array = []
var _damage_serial := 0
## 每个人出手了多少次（单调递增的流水号），界面靠它判断"这是新的一刀"。
##
## 为什么不让界面自己看 phase：近战职业（tank/warrior）的 windup 是 0、后摇只有 0.15 秒，
## 而美术的攻击动作有 0.4~1.6 秒。界面若是"只在 windup/backswing 期间播攻击"，
## 动作刚开个头就被切回 idle，屏幕上几乎看不出他出手过 —— 这就是"攻击动画没效果"。
## 改成由内核的 attack 事件打一个递增的号，界面看到号变了就整段播完，与快照频率无关。
## 计数器**不随 begin() 归零**：同一次会话里号只会变大，界面就不会把旧号误判成新的一刀。
var _swings: Dictionary = {}
var _stats: Dictionary = {}
var _impact_serial := 0
var _swing_count: int = 0
## 本次战斗新遭遇/新击败的敌方造型队列，由 ExpeditionProvider 排空写入图鉴模型。
var _codex_seen: Array[String] = []
var _codex_defeated: Array[String] = []
## 敌人整体强度（不含关卡模板系数）。
## 波次改成"每波满血"之后，一关是一次 2~4 场独立的小战斗，而不是一条血打到底。
## 这两条常量把波次叠加的体量压回可打的范围，数值由标定矩阵反推。
const ENEMY_HP_TUNE := 0.72
const ENEMY_DMG_TUNE := 0.62
## 后续波次的敌人血量衰减系数：第 n 波实际血量 = 模板值 × 本系数^n。
const WAVE_HP_DECAY := 0.86


## ── 关卡索引 ────────────────────────────────────────────────────────────────
## 线性索引 = 区域 × 每区关数 + (关号 - 1)。关卡表是算出来的，不是数组，
## 所以外部只认 (region, stage) 或 id，别再按下标猜。
static func total_stages() -> int:
	return Data.REGIONS.size() * Data.STAGES_PER_REGION


static func stage_index(region: int, stage: int) -> int:
	return clampi(region, 0, Data.REGIONS.size() - 1) * Data.STAGES_PER_REGION + clampi(stage, 1, Data.STAGES_PER_REGION) - 1


static func region_of(index: int) -> int:
	return index / Data.STAGES_PER_REGION


static func stage_of(index: int) -> int:
	return index % Data.STAGES_PER_REGION + 1


static func template_of(index: int) -> Dictionary:
	if index < 0 or index >= total_stages():
		return {}
	var template: Dictionary = STAGE_TEMPLATES[stage_of(index) - 1].duplicate()
	template.map = layout_id_at(index)
	return template


static func stage_id_at(index: int) -> String:
	if index < 0 or index >= total_stages():
		return ""
	return Data.stage_id(region_of(index), stage_of(index))


static func stage_name_at(index: int) -> String:
	var number := index + 1
	if number < 1:return "远征"
	var digits := ["零", "一", "二", "三", "四", "五", "六", "七", "八", "九"]
	var numeral := str(number)
	if number < 10:
		numeral = digits[number]
	elif number < 100:
		numeral = (digits[number / 10] if number >= 20 else "") + "十" + (digits[number % 10] if number % 10 > 0 else "")
	return "第%s关" % numeral


static func is_duel(index: int) -> bool:
	return stage_of(index) == Data.DUEL_STAGE


static func index_of_id(id: String) -> int:
	id=Data.canonical_stage_id(id)
	for i in total_stages():
		if stage_id_at(i) == id:
			return i
	return -1


static func stage_list() -> Array:
	var rows: Array = []
	for i in total_stages():
		var template := template_of(i)
		var enemies := 0
		for wave in template.waves:
			enemies += wave.enemies.size()
		var region := region_of(i)
		var stage := stage_of(i)
		rows.append({"index": i, "id": stage_id_at(i), "name": stage_name_at(i),
			"desc": String(template.desc), "region": region, "stage": stage,
			"region_name": String(Data.REGIONS[region].name),
			"duel": is_duel(i), "reward": Data.stage_reward(region, stage),
			"repeat": reward_for(i, false),
			"waves": template.waves.size(), "enemies": enemies})
	return rows


## 结算用的实际到手奖励。first_clear 由存档里的「已通关」列表决定。
## 口径统一走 Data.stage_payout —— 自动战斗和远征拿的是同一份数字。
static func reward_for(stage_index: int, first_clear: bool) -> Dictionary:
	if stage_index < 0 or stage_index >= total_stages():
		return {"gold": 0, "wood": 0, "metals": 0, "first_clear": false}
	var payout := Data.stage_payout(region_of(stage_index), stage_of(stage_index), first_clear)
	payout["first_clear"] = first_clear
	return payout


static func wave_count(stage_index: int) -> int:
	var template := template_of(stage_index)
	if template.is_empty():
		return 0
	return template.waves.size()


## 某一关用的地图（内核格式：deployment + 可选 terrain）。
static func map_of(stage_index: int) -> Dictionary:
	var id := layout_id_at(stage_index)
	if not MAPS.has(id):
		push_error("远征关卡 %s 引用了未知地图布局 %s" % [stage_id_at(stage_index),id])
		return {}
	var source: Dictionary = MAPS[id]
	return preload("res://scripts/battle_art/board_art_library.gd").apply_to_map(source,stage_id_at(stage_index))


## 这一关的单波时限（**真实秒**）。默认 WAVE_SECONDS，模板可以覆盖。
## 首领波要单独放宽（见 STAGE_TEMPLATES 里"区域决斗"那段），
## 从"秒表"到"内核 timeout"到"界面进度条分母"三处都必须取同一个数，
## 所以口径只留这一个函数，别在别处再写 WAVE_SECONDS。
static func wave_limit(stage_index: int) -> float:
	if stage_index < 0 or stage_index >= total_stages():
		return WAVE_SECONDS
	return float(template_of(stage_index).get("seconds", WAVE_SECONDS))


## 这一关的首领造型（按区域取）。非决斗关返回空串。
static func boss_visual(stage_index: int) -> String:
	if stage_index < 0 or stage_index >= total_stages():
		return ""
	var region := clampi(region_of(stage_index), 0, BOSS_VISUALS.size() - 1)
	return String(BOSS_VISUALS[region])


## 这一关首领的名字。用 REGIONS 里已经写好的区域首领名
## （古树守望者 / 琥珀石像 / 星陨看守者），不在这里另起一套。
static func boss_title(stage_index: int) -> String:
	if stage_index < 0 or stage_index >= total_stages():
		return ""
	var region := clampi(region_of(stage_index), 0, Data.REGIONS.size() - 1)
	return String(Data.REGIONS[region].boss)



static func is_ranged_class(class_id: String) -> bool:
	return class_id == "archer" or class_id == "mage"


static func terrain_at(map_data: Dictionary, cell: Vector2i) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return ""
	var rows: Variant = map_data.get("terrain", [])
	if rows is Array and cell.y < (rows as Array).size():
		var row: Variant = (rows as Array)[cell.y]
		if row is String and cell.x < (row as String).length():
			return (row as String).substr(cell.x, 1)
	return "."


static func deployment_at(map_data: Dictionary, cell: Vector2i) -> String:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return "0"
	var rows: Variant = map_data.get("deployment", [])
	if rows is Array and cell.y < (rows as Array).size():
		var row: Variant = (rows as Array)[cell.y]
		if row is String and cell.x < (row as String).length():
			return (row as String).substr(cell.x, 1)
	return "0"


## 与 battle_core/point_circle/config.gd 完全一致的格点布阵合法性判定（单一真相源）。
static func is_cell_deployable(map_data: Dictionary, cell: Vector2i, class_id: String) -> Dictionary:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return {"ok": false, "reason": "超出战场边界"}
	var t := terrain_at(map_data, cell)
	if t == "#":
		return {"ok": false, "reason": "此处为障碍地形"}
	if deployment_at(map_data, cell) != "1":
		return {"ok": false, "reason": "仅可部署在左侧我方阵地"}
	if t == "F" and not is_ranged_class(class_id):
		return {"ok": false, "reason": "仅远程（弓手/法师）可驻守高台"}
	return {"ok": true, "reason": ""}


## 收集地图内所有红方合法部署格（all）与其中的远程高台格（fixed）。
static func deployable_cells(map_data: Dictionary) -> Dictionary:
	var width := int(map_data.get("width", 0))
	var height := int(map_data.get("height", 0))
	var all_cells: Array[Vector2i] = []
	var fixed_cells: Array[Vector2i] = []
	for y in height:
		for x in width:
			var c := Vector2i(x, y)
			var t := terrain_at(map_data, c)
			if t != "#" and deployment_at(map_data, c) == "1":
				all_cells.append(c)
				if t == "F":
					fixed_cells.append(c)
	return {"all": all_cells, "fixed": fixed_cells}


static func hero_archetype(hero_id: String, roster: Array, slots: Dictionary = {}) -> String:
	var member := _member(roster, hero_id)
	if not member.is_empty():
		return Data.archetype_of_member(member)
	if not slots.is_empty():
		return Data.archetype_of_slot(slots, hero_id)
	return Data.default_archetype(hero_id)


static func hero_class_id(hero_id: String, roster: Array, slots: Dictionary = {}) -> String:
	return StatMapper.battle_class(hero_archetype(hero_id, roster, slots))


## 按地形智能生成默认站位：远程优先落位红区高台或后排，近战落位前排中路，100% 合法不重叠。
static func smart_default_placements(map_data: Dictionary, party: Array, roster: Array, slots: Dictionary = {}) -> Dictionary:
	var out := {}
	var taken := {}
	var info := deployable_cells(map_data)
	var all_cells: Array[Vector2i] = info.all
	var fixed_cells: Array[Vector2i] = info.fixed
	if all_cells.is_empty():
		for i in mini(party.size(), SLOTS.size()):
			out[String(party[i])] = SLOTS[i]
		return out
	var center_y := float(int(map_data.get("height", 8))) * 0.5 - 0.5
	var melee_candidates: Array[Vector2i] = []
	var ranged_candidates: Array[Vector2i] = []
	for c in fixed_cells:
		ranged_candidates.append(c)
	var normal_cells: Array[Vector2i] = []
	for c in all_cells:
		if not fixed_cells.has(c):
			normal_cells.append(c)
	var front_sorted := normal_cells.duplicate()
	front_sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x != b.x:
			return a.x > b.x
		var da := absf(float(a.y) - center_y)
		var db := absf(float(b.y) - center_y)
		if not is_equal_approx(da, db):
			return da < db
		return a.y < b.y)
	melee_candidates.append_array(front_sorted)
	var back_sorted := normal_cells.duplicate()
	back_sorted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x != b.x:
			return a.x < b.x
		var da := absf(float(a.y) - center_y)
		var db := absf(float(b.y) - center_y)
		if not is_equal_approx(da, db):
			return da < db
		return a.y < b.y)
	ranged_candidates.append_array(back_sorted)
	for i in mini(party.size(), SLOTS.size()):
		var hid := String(party[i])
		var cid := hero_class_id(hid, roster, slots)
		var pool := ranged_candidates if is_ranged_class(cid) else melee_candidates
		var chosen := Vector2i(-1, -1)
		for cand in pool:
			if not taken.has(cand) and bool(is_cell_deployable(map_data, cand, cid).ok):
				chosen = cand
				break
		if chosen.x < 0:
			for cand in all_cells:
				if not taken.has(cand) and bool(is_cell_deployable(map_data, cand, cid).ok):
					chosen = cand
					break
		if chosen.x >= 0:
			out[hid] = chosen
			taken[chosen] = true
	return out


## 合并已保存阵型与默认阵型：保留合法且不冲突的记忆位置，为新增或失效队员自动补位。
static func resolve_placements(map_data: Dictionary, party: Array, roster: Array, slots: Dictionary = {}, saved: Dictionary = {}) -> Dictionary:
	var defaults := smart_default_placements(map_data, party, roster, slots)
	var out := {}
	var taken := {}
	var active_ids: Array[String] = []
	for i in mini(party.size(), SLOTS.size()):
		active_ids.append(String(party[i]))
	for hid in active_ids:
		if not saved.has(hid):
			continue
		var raw: Variant = saved[hid]
		var cell := Vector2i(-1, -1)
		if raw is Vector2i:
			cell = raw as Vector2i
		elif raw is Array and (raw as Array).size() == 2:
			cell = Vector2i(int(raw[0]), int(raw[1]))
		var cid := hero_class_id(hid, roster, slots)
		if cell.x >= 0 and not taken.has(cell) and bool(is_cell_deployable(map_data, cell, cid).ok):
			out[hid] = cell
			taken[cell] = true
	var info := deployable_cells(map_data)
	var all_cells: Array[Vector2i] = info.all
	for hid in active_ids:
		if out.has(hid):
			continue
		var cid := hero_class_id(hid, roster, slots)
		var pref: Vector2i = defaults.get(hid, Vector2i(-1, -1))
		if pref.x >= 0 and not taken.has(pref) and bool(is_cell_deployable(map_data, pref, cid).ok):
			out[hid] = pref
			taken[pref] = true
			continue
		for cand in all_cells:
			if not taken.has(cand) and bool(is_cell_deployable(map_data, cand, cid).ok):
				out[hid] = cand
				taken[cand] = true
				break
	return out


## 构造战前布阵态快照（与战斗态完全同构，额外标注 phase="deploy" 与可部署格清单）。
static func preview_deployment_snapshot(stage_index: int, party: Array, roster: Array, placements: Dictionary, slots: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var template := template_of(stage_index)
	if template.is_empty():
		return {}
	var map_data := map_of(stage_index).duplicate(true)
	var resolved := resolve_placements(map_data, party, roster, slots, placements)
	var units: Array = []
	var ally_names := {}
	var total_level := 0
	var count := 0
	for i in mini(party.size(), SLOTS.size()):
		var hid := String(party[i])
		var member := _member(roster, hid)
		if not member.is_empty():
			total_level += int(member.get("level", 1))
			count += 1
	if count == 0 and not roster.is_empty():
		for m in roster:
			if m is Dictionary:
				total_level += int(m.get("level", 1))
				count += 1
	var avg_level := float(total_level) / float(maxi(1, count))
	for i in mini(party.size(), SLOTS.size()):
		var hid := String(party[i])
		var member := _member(roster, hid)
		var arch := hero_archetype(hid, roster, slots)
		var cid := StatMapper.battle_class(arch)
		var def := StatMapper.definition(arch, member) if not member.is_empty() else StatMapper.baseline(cid)
		var cell: Vector2i = resolved.get(hid, SLOTS[i])
		var visual := Data.visual_of_slot(slots, hid) if not slots.is_empty() else Data.visual_of(arch)
		var hero_name := Data.visual_name(visual, String(Data.hero(arch).get("name", hid)))
		var job_name := String(Data.hero(arch).get("job", cid))
		var uid := "p%d" % i
		ally_names[uid] = hero_name
		units.append({
			"id": uid,
			"hero_id": hid,
			"name": hero_name,
			"job": job_name,
			"level": int(member.get("level", 1)) if not member.is_empty() else 1,
			"cost": Data.member_cost(member) if not member.is_empty() else 0,
			"team": "red",
			"class_id": cid,
			"visual": visual,
			"position": Vector2(float(cell.x) + 0.5, float(cell.y) + 0.5),
			"cell": cell,
			"hp": float(def.get("hp", 100.0)),
			"max_hp": float(def.get("hp", 100.0)),
			"damage": float(def.get("damage", 0.0)),
			"attack_interval": float(def.get("attack_interval", 1.0)),
			"move_speed": float(def.get("move_speed", 0.0)),
			"aoe_radius": float(def.get("aoe_radius", 0.0)),
			"range": float(def.get("range", 1.2)),
			"can_fixed": is_ranged_class(cid),
			"phase": "idle",
			"boss": false,
		})
	var waves_arr: Array = template.get("waves", [])
	if not waves_arr.is_empty():
		var first_wave: Dictionary = waves_arr[0]
		var order := 0
		for enemy in first_wave.get("enemies", []):
			var ecell: Array = enemy.cell
			var eid := "e%02d" % order
			var ecid := String(enemy.class_id)
			var edef := encounter_stats(stage_index, 0, enemy, avg_level)
			var is_boss := bool(enemy.get("boss", false))
			var evis := boss_visual(stage_index) if is_boss else String(ENEMY_VISUALS.get(ecid, ""))
			units.append({
				"id": eid,
				"name": boss_title(stage_index) if is_boss else "",
				"team": "blue",
				"class_id": ecid,
				"visual": evis,
				"position": Vector2(float(ecell[0]) + 0.5, float(ecell[1]) + 0.5),
				"cell": Vector2i(int(ecell[0]), int(ecell[1])),
				"hp": float(edef.get("hp", 100.0)),
				"max_hp": float(edef.get("hp", 100.0)),
				"damage": float(edef.get("damage", 0.0)),
				"attack_interval": float(edef.get("attack_interval", 1.0)),
				"move_speed": float(edef.get("move_speed", 0.0)),
				"aoe_radius": float(edef.get("aoe_radius", 0.0)),
				"range": float(edef.get("range", 1.2)),
				"phase": "idle",
				"boss": is_boss,
			})
			order += 1
	var cells_info := deployable_cells(map_data)
	var snap := {
		"phase": "deploy",
		"map": map_data,
		"units": units,
		"projectiles": [],
		"hits": [],
		"damage_popups": [],
		"swings": {},
		"stage_id": stage_id_at(stage_index),
		"stage_name": stage_name_at(stage_index),
		"wave": 0,
		"waves": wave_count(stage_index),
		"duel": stage_of(stage_index) == Data.DUEL_STAGE,
		"boss_title": boss_title(stage_index) if stage_of(stage_index) == Data.DUEL_STAGE else "",
		"elapsed": 0.0,
		"wave_elapsed": 0.0,
		"wave_seconds": wave_limit(stage_index),
		"finished": false,
		"ally_names": ally_names,
		"deploy_cells": cells_info.all,
		"fixed_cells": cells_info.fixed,
		"placements": resolved,
	}
	for k in extra:
		snap[k] = extra[k]
	return snap


func begin(stage_index: int, party: Array, roster: Array, random_seed := 0, custom_placements: Dictionary = {}, slots: Dictionary = {}, unit_mods: Dictionary = {}) -> Array[String]:
	var errors: Array[String] = []
	if stage_index < 0 or stage_index >= total_stages():
		errors.append("没有这一关")
		return errors
	if party.is_empty():
		errors.append("队伍里没有人")
		return errors
	var definitions := _definitions()
	errors.append_array(Config.validate_classes(definitions))
	errors.append_array(Config.validate_map(map_of(stage_index)))
	if not errors.is_empty():
		return errors
	_stage = stage_index
	_party = party.duplicate()
	_roster = roster
	_unit_mods = unit_mods.duplicate(true) if unit_mods is Dictionary else {}
	_slots = slots.duplicate(true)
	_custom_placements = resolve_placements(map_of(stage_index), _party, _roster, _slots, custom_placements) if not custom_placements.is_empty() else {}
	_wave = 0
	_elapsed = 0.0
	_wave_elapsed = 0.0
	_pause = 0.0
	_finished = false
	_result = ""
	_mutual = false
	_events.clear()
	_visuals.clear()
	_bosses.clear()
	_unit_meta.clear()
	_hits.clear()
	_damage_popups.clear()
	# 出手流水号清空、但计数器保留：新一轮的第一刀一定比上一轮见过的号大。
	_swings.clear()
	_stats.clear()
	_codex_seen.clear()
	_codex_defeated.clear()
	var started := _start_wave(0, random_seed)
	if not started.is_empty():
		_stage = -1
	return started


func active() -> bool:
	return _stage >= 0 and not _finished and (_sim != null or _pause > 0.0)


func drain_codex_events() -> Dictionary:
	var seen := _codex_seen.duplicate()
	var defeated := _codex_defeated.duplicate()
	_codex_seen.clear()
	_codex_defeated.clear()
	return {"seen": seen, "defeated": defeated}


func tick(delta: float) -> void:
	if _stage < 0:
		return
	var budget := minf(delta, 0.25)
	# 命中反馈按真实时间衰减：内核已经把它当瞬时事件抛出来了，
	# 界面要靠这点余晖才看得见"打到了"，否则每一帧都是一闪而过。
	#
	# 这一步必须排在 _finished 的提前返回之前：最后一击打死首领时会留下一条没走完的余晖，
	# 战斗一结束就不再 tick 的话，胜利画面上那颗火花会永远糊在那里。
	for i in range(_hits.size() - 1, -1, -1):
		_hits[i]["life"] = float(_hits[i]["life"]) - budget
		if float(_hits[i]["life"]) <= 0.0:
			_hits.remove_at(i)
	for i in range(_damage_popups.size() - 1, -1, -1):
		_damage_popups[i]["life"] = float(_damage_popups[i]["life"]) - budget
		if float(_damage_popups[i]["life"]) <= 0.0:
			_damage_popups.remove_at(i)
	if _finished:
		return
	_elapsed += budget
	if _pause > 0.0:
		_pause -= budget
		if _pause <= 0.0:
			_advance_wave()
		return
	if _sim == null:
		return
	# 对外的两个秒表都按真实时间走，只有内核按倍速吃时间。
	_wave_elapsed += budget
	_accum += budget * BATTLE_TEMPO
	while _accum >= STEP and not _finished:
		_accum -= STEP
		_sim.step()
		_drain()
		if _sim.get_status() != "finished":
			continue
		# 内核用 timeout 兜底单波时长，到点判和（result = "draw"）。
		# "和"其实有两种，必须分开看：
		# - 超时（draw_reason = "timeout"）：人还活着、血没打完 → 输；
		# - 双方全灭（draw_reason = "wipe"）：对面已经清空了，只是自己也躺下了 →
		#   这一波算过。玩家是拿命把这一关换下来的，判负等于否掉他唯一一次胜利。
		var outcome := wave_outcome(String(_sim.get_result()), String(_sim.get_draw_reason()))
		if outcome != "defeat":
			if _wave + 1 >= wave_count(_stage):
				# 最后一波靠同归于尽结束 → 整关记为"惨胜"，结算面板和隐藏成就都要用。
				_mutual = outcome == "mutual"
				_finish("victory")
			else:
				# 波与波之间我方**回满血**（见 _start_wave 里的说明）：
				# 一波打完就是一场独立的小战斗，只留一个补给停顿。
				_pause = WAVE_PAUSE
		else:
			_finish("defeat")
	_events = _events.slice(maxi(0, _events.size() - 8))


func _advance_wave() -> void:
	_wave += 1
	_wave_elapsed = 0.0
	var errors := _start_wave(_wave, 0)
	if not errors.is_empty():
		_finish("defeat")


func _finish(result: String) -> void:
	_finished = true
	_result = result


## 一波打完算赢还是算输。抽成纯函数是为了能被单测钉住 ——
## 这段判定藏在 tick 的循环里，靠模拟去撞"双方同一刻全灭"太不稳定。
##
## 返回值是 "victory" / "mutual" / "defeat"：
## - "red"：清空对面且自己活下来；
## - "draw" + "wipe"：双方全灭 —— **算过**。对面确实被清空了，
##   玩家是用最后一点血把这一关换下来的，判负等于否掉他唯一一次胜利；
## - "draw" + "timeout"：时间到、人还活着、血没打完 —— 输，和以前一致；
## - 其它（"blue" 等）：输。
static func wave_outcome(result: String, draw_reason: String) -> String:
	if result == "red":
		return "victory"
	if result == "draw" and draw_reason == "wipe":
		return "mutual"
	return "defeat"


func _start_wave(index: int, random_seed: int) -> Array[String]:
	var template := template_of(_stage)
	if template.is_empty():
		return ["没有这一关"]
	var wave: Dictionary = template.waves[index]
	var definitions := _definitions()
	_unit_meta.clear()
	var placements: Array = []
	for i in mini(_party.size(), SLOTS.size()):
		var hero_id := String(_party[i])
		var slot: Vector2i = _custom_placements.get(hero_id, SLOTS[i])
		var member := _member(_roster, hero_id)
		var arch := hero_archetype(hero_id, _roster, _slots)
		var cid := StatMapper.battle_class(arch)
		var unit := {"id": "p%d" % i, "team": "red",
			"class_id": cid,
			"position": Vector2(float(slot.x) + 0.5, float(slot.y) + 0.5)}
		# 同职业的两个角色（守卫/统领、法师/圣骑士）会共用 definitions 里的同一套数值，
		# 这里给每个单位单独带一份 definition，让两个人的数值各算各的。
		var udef: Dictionary = StatMapper.definition(arch, member, _unit_mods.get(hero_id, {})) if not member.is_empty() else StatMapper.baseline(cid)
		if not member.is_empty():
			unit["definition"] = udef
		var hero_visual := Data.visual_of_slot(_slots, hero_id) if not _slots.is_empty() else Data.visual_of(arch)
		var hero_name := Data.visual_name(hero_visual, String(Data.hero(arch).get("name", hero_id)))
		var job_name := String(Data.hero(arch).get("job", cid))
		_unit_meta["p%d" % i] = {
			"hero_id": hero_id,
			"name": hero_name,
			"job": job_name,
			"level": int(member.get("level", 1)) if not member.is_empty() else 1,
			"damage": float(udef.get("damage", 0.0)),
			"attack_interval": float(udef.get("attack_interval", 1.0)),
			"move_speed": float(udef.get("move_speed", 0.0)),
			"aoe_radius": float(udef.get("aoe_radius", 0.0)),
		}
		# 波与波之间我方**回满血**，阵亡的成员下一波重新上场。
		##
		# 以前（3d2dedea）是"残血带进下一波、阵亡不复活"，理由是"三波别变成同一个过程打三遍"。
		# 但那个规则是**单边**的：怪物每一波都是满血的新兵（上一波的全部阵亡），
		# 只有我方在掉血、在减员。结果一关的成败变成了"你有没有一管血连打三波"，
		# 而不是"你能不能清掉这三波"——用户口径是后者。
		##
		# 现在每一波都是独立的一场：双方满血开打，清掉这一波才进下一波。
		# "别打三遍"改由波次编排解决（每波的敌人配置/站位不同、后一波按 WAVE_HP_DECAY 略微减量），
		# 不再靠惩罚玩家的血量来制造推进感。
		var visual := Data.visual_of_slot(_slots, hero_id) if not _slots.is_empty() else (Data.visual_of(arch) if not member.is_empty() else Data.visual_of(hero_id))
		_visuals["p%d" % i] = visual
		if not _stats.has("p%d" % i):
			_stats["p%d" % i] = {
				"unit_id": "p%d" % i,
				"hero_id": hero_id,
				"visual": visual,
				"damage_dealt": 0.0,
				"damage_taken": 0.0,
				"fallen_wave": -1,
			}
		placements.append(unit)
	var order := 0
	var average_level := _average_level()
	for enemy in wave.enemies:
		var cell: Array = enemy.cell
		var unit_id := "e%02d" % order
		var edef := encounter_stats(_stage, index, enemy, average_level)
		var is_boss := bool(enemy.get("boss", false))
		placements.append({"id": unit_id, "team": "blue",
			"class_id": String(enemy.class_id),
			"position": Vector2(float(cell[0]) + 0.5, float(cell[1]) + 0.5),
			"definition": edef})
		_unit_meta[unit_id] = {
			"name": boss_title(_stage) if is_boss else "",
			"damage": float(edef.get("damage", 0.0)),
			"attack_interval": float(edef.get("attack_interval", 1.0)),
			"move_speed": float(edef.get("move_speed", 0.0)),
			"aoe_radius": float(edef.get("aoe_radius", 0.0)),
		}
		# 首领换一身造型：它和杂兵是同一个战斗职业，就只有造型能把"这是个大家伙"说清楚。
		if is_boss:
			_bosses[unit_id] = true
			_visuals[unit_id] = boss_visual(_stage)
		else:
			_visuals[unit_id] = String(ENEMY_VISUALS.get(String(enemy.class_id), ""))
		var visual_id := String(_visuals.get(unit_id, ""))
		if not visual_id.is_empty():
			_codex_seen.append(visual_id)
		order += 1
	var sim: RefCounted = Sim.new()
	sim.include_impact_directions = true
	var started: Array[String] = sim.start(map_of(_stage).duplicate(true), placements, definitions,
		{"random_seed": random_seed, "max_units": SLOTS.size(),
			"timeout": wave_limit(_stage) * BATTLE_TEMPO})
	if started.is_empty():
		_sim = sim
	return started


func _drain() -> void:
	for event in _sim.drain_events():
		var kind := String(event.get("type", event.get("kind", "")))
		if kind == "damage":
			var amount := maxf(0.0, float(event.get("amount", 0.0)))
			var src := String(event.get("source_id", ""))
			var dst := String(event.get("target_id", ""))
			if _stats.has(src):
				_stats[src]["damage_dealt"] = float(_stats[src]["damage_dealt"]) + amount
			if _stats.has(dst):
				_stats[dst]["damage_taken"] = float(_stats[dst]["damage_taken"]) + amount
			if amount >= 0.5:
				_damage_serial += 1
				_damage_popups.append({
					"serial": _damage_serial,
					"target_id": dst,
					"source_id": src,
					"position": event.get("position", Vector2.ZERO),
					"amount": amount,
					"kind": String(event.get("kind", "melee")),
					"lethal": false,
					"life": DAMAGE_POPUP_LIFE,
					"duration": DAMAGE_POPUP_LIFE,
				})
				if _damage_popups.size() > 20:
					_damage_popups.remove_at(0)
		elif kind in ["death", "result"]:
			_events.append(event)
			if kind == "death":
				var victim := String(event.get("unit_id", event.get("id", "")))
				for pi in range(_damage_popups.size() - 1, -1, -1):
					if String(_damage_popups[pi].get("target_id", "")) == victim:
						_damage_popups[pi]["lethal"] = true
						break
				if _stats.has(victim) and int(_stats[victim]["fallen_wave"]) < 0:
					_stats[victim]["fallen_wave"] = _wave + 1
				if victim.begins_with("e"):
					var dead_visual := String(_visuals.get(victim, ""))
					if not dead_visual.is_empty():
						_codex_defeated.append(dead_visual)
		elif kind == "attack":
			# 出手了。记一个递增的号，界面据此整段播放攻击动作。
			_swing_count += 1
			_swings[String(event.get("source_id", ""))] = _swing_count
		elif kind == "hit":
			# 命中：位置是受击点，界面据此闪一下并画一个小火花。
			_impact_serial += 1
			var hit := {"serial":_impact_serial,"incoming":event.get("incoming",Vector2.ZERO),
				"position": event.get("position", Vector2.ZERO),
				"target_id": String(event.get("target_id", "")),
				"source_id": String(event.get("source_id", "")),
				"kind": String(event.get("kind", "melee")),
				"aoe_radius": float(event.get("aoe_radius", 0.0)),
				"life": HIT_LIFE}
			if hit.kind == "fireball":
				hit["recipients"] = event.get("recipients", [])
				hit["duration"] = SPELL_HIT_LIFE
				hit.life = SPELL_HIT_LIFE
			_hits.append(hit)


func snapshot() -> Dictionary:
	var waves := wave_count(_stage)
	var map_data: Dictionary = map_of(_stage) if _stage >= 0 else {}
	var base := {"active": active(), "stage": _stage, "wave": _wave, "waves": waves,
		"elapsed": _elapsed, "finished": _finished, "result": _result,
		# 同归于尽打下来的关：结算要显示成"惨胜"，成就系统据此判定。
		"mutual": _mutual,
		"reward": reward_for(_stage, true) if _stage >= 0 else {},
		# 地图原样交出去：界面要照 deployment 画部署带、照 terrain 画墙与固定位。
		"map": map_data.duplicate(true),
		"stage_id": stage_id_at(_stage) if _stage >= 0 else "",
		"stage_name": stage_name_at(_stage) if _stage >= 0 else "",
		"region": region_of(maxi(0, _stage)), "stage_no": stage_of(maxi(0, _stage)),
		"duel": is_duel(_stage) if _stage >= 0 else false,
		# 首领的名字（古树守望者 / 琥珀石像 / 星陨看守者），结算与 HUD 用它。
		"boss_title": boss_title(_stage) if _stage >= 0 else "",
		# 波次进度条要的是"本波打了多少"，不是整关的总时长，所以把两个口径都放出来。
		# 时限走 wave_limit()：首领波比普通波长，进度条的分母必须跟着变。
		"wave_elapsed": _wave_elapsed, "wave_seconds": wave_limit(_stage),
		"wave_pause": _pause > 0.0,
		"wave_pause_remaining": maxf(0.0, _pause),
		"wave_pause_total": WAVE_PAUSE,
		"unit_stats": _stats.duplicate(true),
		# 命中反馈：带剩余寿命，界面按它做闪白与火花，不需要自己算时间。
		"hits": _hits.duplicate(true), "hit_life": HIT_LIFE,
		"damage_popups": _damage_popups.duplicate(true),
		# 出手流水号：界面比较自己见过的号，变大了就播一次攻击动作。
		"swings": _swings.duplicate()}
	if _sim == null:
		base["units"] = []
		base["projectiles"] = []
		return base
	var snap: Dictionary = _sim.snapshot()
	var units: Array = snap.get("units", [])
	for unit in units:
		var id := String(unit.get("id", ""))
		# 战斗核心不认识美术，交给界面渲染时补一个 visual 字段。
		unit["visual"] = String(_visuals.get(id, ""))
		# 首领标记：界面据此放大贴图、把血条换成金色。
		unit["boss"] = _bosses.has(id)
		var meta: Dictionary = _unit_meta.get(id, {})
		for mk in meta:
			if not unit.has(mk) or (meta[mk] is String and not String(meta[mk]).is_empty()):
				unit[mk] = meta[mk]
	if _finished and _result == "defeat":
		base["defeat_reason"] = _defeat_reason(units)
	base["units"] = units
	base["projectiles"] = snap.get("projectiles", [])
	return base


## 失败到底是"打不动"还是"扛不住"。
## 超时 = 输出不够（人还活着，血没打完）；全灭 = 生存不够。
## 两者在玩家眼里都是"过不了"，但该补哪一栏完全不同 ——
## 只说"提升等级"等于什么都没说。
func _defeat_reason(units: Array) -> String:
	if units.is_empty():
		return ""
	for unit in units:
		if String(unit.get("team", "")) == "red" and float(unit.get("hp", 0.0)) > 0.0:
			return "timeout"
	return "wipe"


## 敌方数值：职业基准 × 关卡给的倍数 × 队伍平均等级系数。
## 攻击形态仍由 class_id 决定，这里只动数值。
static func encounter_stats(stage_index: int, wave_index: int, enemy: Dictionary, average_level: float) -> Dictionary:
	var result: Dictionary = Config.classes()[str(enemy.class_id)].duplicate()
	var steps := maxf(0.0, average_level - 1.0)
	var region: Dictionary = Data.REGIONS[region_of(stage_index)]
	var region_scale := pow(float(region.hp) / maxf(1.0, float(Data.REGIONS[0].hp)), REGION_DAMP)
	var scale := float(template_of(stage_index).get("scale", 1.0)) * region_scale
	var hp_scale := float(enemy.get("hp", 1.0)) * (1.0 + LEVEL_HP_STEP * steps) * scale * ENEMY_HP_TUNE * pow(WAVE_HP_DECAY, wave_index)
	var damage_scale := float(enemy.get("dmg", 1.0)) * (1.0 + LEVEL_DMG_STEP * steps) * scale * ENEMY_DMG_TUNE
	result.hp *= maxf(0.1, hp_scale)
	result.damage *= maxf(0.1, damage_scale)
	return result


func _average_level() -> float:
	var total := 0
	var count := 0
	for hero_id in _party:
		var member := _member(_roster, String(hero_id))
		if member.is_empty():
			continue
		total += int(member.get("level", 1))
		count += 1
	return float(total) / float(maxi(1, count))


## 传给战斗核心的"职业配置"只用来通过契约校验、并给敌人当数值基准。
## 我方每个单位的真实数值通过 placement.definition 单独携带，
## 这样同职业的两个角色（守卫/统领、法师/圣骑士）不会互相覆盖。
func _definitions() -> Dictionary:
	return Config.classes()


static func _member(roster: Array, id: String) -> Dictionary:
	for member in roster:
		if String(member.get("id", "")) == id:
			return member
	return {}
