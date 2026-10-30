extends RefCounted
## Data-only definitions: extend these tables to add classes and regions.

## 成长曲线通过策略对象提供，换曲线不需要改模型与界面。
const Growth = preload("res://scripts/models/growth_curve.gd")
const CURVE_KIND := Growth.KIND_EXPONENTIAL

## 每个角色有自己的生命/攻击斜率：等级上限只有 20 级，
## 靠斜率而不是靠等级差来拉开职业差异（满级时坦克生命约 6.1 倍、法师攻击约 7.3 倍）。
##
## visual_id 是**玩法与美术之间唯一的接缝**：美术侧（views/character_library.gd）
## 只认 assets/animations/characters/catalog.json 里的 38 个角色，界面按 visual_id
## 把成员绑到卡面与立绘上。缺了这个字段，成员在界面上就是"未绑定"——属性表全是「—」、
## 编队列表为空、突破/专精/觉醒按钮全部进不去。所以加角色时**必须同时给 visual_id**，
## tests/test_runner.gd::_test_art_binding() 会守住这条约定。
##
## 职业名必须**跟着立绘走**，不是反过来。美术目录里没有神职系人形素材
## （只有 `Familiars/*/Priest` 那两只猫狗），所以"牧师"这个概念在美术侧没有落脚点：
## 原来的 `cleric` 顶着 `Knight/Paladin`（圣骑：板甲举剑）却自称牧师，玩家第一眼就会问
## "穿铠甲拿剑的是牧师？"。现在承认立绘 = 圣骑士，职业名、技能名、材料说明全部对齐；
## 立绘是统帅的 `warden` 同理，改成"统领"。
## 改这里只动显示文案：存档存的是槽位号与 archetype（cleric / warden），旧档不受影响。
##
## ⚠️ `HEROES` 是**职业模板**，不是"这局有哪六个角色"。旅团里具体是谁、叫什么、
## 干哪一行，由存档里的 `slots` 决定（见 roll_slots）。改这里 = 改职业本身。
const HEROES = [
	{"id": "knight", "name": "莱恩", "job": "守卫", "role": "前排 · 坚守", "visual_id": "Humans/Knight/Bulwark", "hp": 210, "atk": 15, "def": 7, "interval": 1.5, "range": 0.15, "hp_step": 1.10, "atk_step": 1.07, "color": "84b5cf", "skill": "盾击", "detail": "前排近战，护甲折算成生命，替队伍吃下第一波冲击。", "material": "iron"},
	{"id": "ranger", "name": "希尔", "job": "游侠", "role": "后排 · 速射", "visual_id": "Humans/Ranger/Marksman", "hp": 122, "atk": 22, "def": 2, "interval": 1.05, "range": 3.5, "hp_step": 1.075, "atk_step": 1.095, "color": "9bc383", "skill": "连射", "detail": "远程射手，箭矢射程 3.8 格，是全场出手最快的一档。", "material": "wood"},
	{"id": "cleric", "name": "露米", "job": "圣骑士", "role": "后排 · 圣光", "visual_id": "Humans/Knight/Paladin", "hp": 140, "atk": 12, "def": 3, "interval": 1.6, "range": 2.5, "hp_step": 1.06, "atk_step": 1.11, "color": "ebcd87", "skill": "圣光冲击", "detail": "远程圣光弹，命中处溅射 0.8 格；攻击成长最高的一档。", "material": "ash"},
	{"id": "mage", "name": "薇拉", "job": "法师", "role": "后排 · 群攻", "visual_id": "Humans/Warlock/Sorcerer", "hp": 105, "atk": 30, "def": 1, "interval": 1.9, "range": 2.5, "hp_step": 1.06, "atk_step": 1.11, "color": "b49ed8", "skill": "流星火花", "detail": "远程火球，命中处溅射 0.8 格，清小怪最快。", "material": "dust"},
	{"id": "rogue", "name": "夜雀", "job": "刺客", "role": "前排 · 爆发", "visual_id": "Humans/Assassin/Assassin", "hp": 135, "atk": 25, "def": 3, "interval": 1.2, "range": 0.15, "hp_step": 1.07, "atk_step": 1.10, "color": "d69bad", "skill": "影袭", "detail": "前排近战，伤害最高、身板最脆，靠抢先手换血。", "material": "hide"},
	{"id": "warden", "name": "奥恩", "job": "统领", "role": "前排 · 厚甲", "visual_id": "Humans/Knight/Commander", "hp": 280, "atk": 12, "def": 11, "interval": 1.8, "range": 0.15, "hp_step": 1.10, "atk_step": 1.07, "color": "c7a67c", "skill": "战旗坚守", "detail": "前排厚甲，护甲与生命成长最高，站在最前面拖住敌人。", "material": "amber"}
]


## ── 兵装：一把白纸武器 + 一件白纸盔甲 ─────────────────────────────────────
## 不做词条随机、不做多槽位、不做自由搭配 —— 装备只有两件：
##
## - **武器是职业的东西**：一个职业一把，强化它 = 加这个职业的伤害与出手节奏，
##   吃的还是这条职业自己的材料线（守卫吃铁锭、游侠吃木材……）。所以"多招一个职业"
##   依然等于多一条材料线，只是这条线现在明明白白挂在"那个人的那把武器"上。
## - **盔甲是旅团的东西**：六个人共用一件，强化它 = 全队每一下少挨固定点伤害，
##   吃通用木材（营地本来就产，所以不招人也练得动）。
##
## 为什么盔甲不能按比例减伤：它是一件**所有人共用**的装备，比例减伤给"血多的前排"
## 的绝对收益远大于血少的后排 —— 等于花一件装备的钱偷偷改了职业分档。
## 固定值减伤正好相反：血少的人收益更大，补的正是"脆皮"这个缺口。
## 代价是必须给一个"最少造成 1 点"的下限，否则高韧性能把低伤害的小怪彻底免掉
## （见 point_circle/sim.gd 的 _apply_damage）。
##
## ⚠️ 白纸 = 没有词条、没有稀有度、没有品质。强化等级是唯一的成长轴。
const WEAPONS := {
	"knight": {"id": "bulwark_edge", "name": "坚守长刃", "note": "厚重的单手直刃，格挡时能当半面盾用"},
	"ranger": {"id": "longleaf_bow", "name": "长叶弓", "note": "营地老木匠给的第一把弓，弓臂上还留着树皮"},
	"cleric": {"id": "ash_censer", "name": "圣灰香炉", "note": "摇晃时会洒下温热的圣灰，也是最朴素的法器"},
	"mage": {"id": "dust_rod", "name": "晶尘法杖", "note": "一截枯枝，顶端粘着会发光的晶尘"},
	"rogue": {"id": "hide_fang", "name": "兽牙短刃", "note": "两把兽牙磨成的短刃，轻得几乎听不见声音"},
	"warden": {"id": "amber_pike", "name": "琥珀战戟", "note": "长杆尽头嵌着一块琥珀，举起来就是旗"}
}
const ARMOR := {"id": "plain_harness", "name": "白纸胸甲", "material": "wood",
	"note": "旅团共用的一件皮甲，谁上阵谁穿。强化的是甲片的衬垫层"}


## ── 槽位与新人 ───────────────────────────────────────────────────────────────
## 六个**槽位号**。存档里旅团成员的 id 就是这六个号，它表示"旅团第几号位"，
## 不再等于职业：这个号这局是什么职业、叫什么，存在存档的 `slots` 里，每局重掷。
##
## 槽位号刻意沿用了旧的角色 id（knight 等），这样旧存档和测试里的 "knight"
## 还能直接用，不必做一次全量改名。代价是同一个字符串有两层含义，
## 所以**凡是读职业的代码都必须走 archetype_of_member / archetype_of_slot**，
## 不许再写 Data.hero(member.id)。
const SLOTS := ["knight", "ranger", "cleric", "mage", "rogue", "warden"]

## 名字池。名字不带任何数值，它只负责让"这批人"看起来真的是另一批人。
##
## **名字不绑职业**：职业每局重掷（见 roll_slots），绑死会出现"换个职业就得换名字"
## 的荒唐联动；反过来固定"一个职业只有一个名字"也不行 —— 那等于把 6 个模板名
## 当成 6 个角色的身份，随机化就白做了。
##
## 池子要远大于"一局最多 6 人"，因为**刷新大厅会重新掷名**，而且新名字要避开
## 已经入队的人（refresh_lobby 会把现有名字当 taken 传进来）。
## 30 个名字时这段逻辑是漏的：先招了"莱恩"，再刷大厅掷出"莱恩"，旅团里就两个莱恩。
const HIRE_NAMES := [
	# 六个模板默认名（旧存档 / identity_slots 用得到，池子里也必须留着）
	"莱恩", "希尔", "露米", "薇拉", "夜雀", "奥恩",
	# 早期那批
	"陶恩", "米拉", "塞琳", "柯尔", "诺娅", "格里姆", "伊莎", "洛肯", "瑟拉", "阿尔文",
	"黛丝", "卡伊", "梅芙", "洛尔", "希雅", "维恩", "塔娜", "艾德", "芙蕾", "莱戈",
	"宁芙", "铎尔", "薇恩", "桑达",
	# 扩充：短促的战士系
	"塞恩", "凯恩", "泰伦", "索尔", "亚瑟", "泽尔", "恩佐", "古斯", "赫斯", "维克",
	"沃恩", "西德", "亚兰", "哲罗", "雷格", "达伦", "巴洛", "霍尔", "格雷", "奥托",
	# 扩充：柔和的神职 / 法系系
	"塞拉菲", "奥菲", "罗莎", "达莲", "埃德加", "希尔达", "洛薇", "诺兰", "艾琳", "贝拉",
	"露娜", "蕾娜", "温蒂", "阿黛", "波琳", "采薇", "黛安", "菲奥", "露西", "诺瓦",
	"索菲", "泰莎", "薇琪", "雪伦", "伊莎贝尔", "玛尔", "尤拉", "米娅", "艾薇", "希尔薇",
	# 扩充：偏中性的森林 / 荒野系
	"卡缪", "伊莱", "米尔", "阿尔托", "莱茵", "葛雷", "洛兰", "提姆", "克斯", "席恩",
	"艾德加", "奥德", "德文", "芬恩", "加洛", "海伦", "伊果", "朱诺", "马修", "尼尔",
	"欧文", "帕姆", "昆恩", "乌玛", "维托", "西格", "阿诺", "贝恩", "卡洛", "迪兰",
	"埃文", "佛朗", "盖尔", "海德", "杰斯", "柯南", "拉斐", "摩根", "诺依", "奥林",
	"佩斯", "罗宾", "陶乐", "乌尔", "沃克", "希德", "伊万", "泽恩", "特雷", "兰斯",
]

## 开局那两个人不许交给运气：一号位永远是前排（守卫 / 统领），
## 二号位永远是输出（游侠 / 刺客 / 法师）。否则掷出"两个前排"开局连第一关都过不去，
## 而开局这三个人是不能刷新的（刷新大厅只换没入队的人）。
const OPENING_TANKS := ["knight", "warden"]
const OPENING_DPS := ["ranger", "rogue", "mage"]


## 槽位的职业。member 上带了 archetype 就直接用，否则回落到 id
## （旧存档 / 测试里没绑定的场合，等于"槽位号就是职业"）。
static func archetype_of_member(member: Dictionary) -> String:
	var stored := String(member.get("archetype", ""))
	if not stored.is_empty():
		return stored
	return String(member.get("id", ""))


static func archetype_of_slot(slots: Dictionary, slot_id: String) -> String:
	var entry: Dictionary = slots.get(slot_id, {})
	return String(entry.get("archetype", slot_id))


static func slot_name(slots: Dictionary, slot_id: String) -> String:
	var entry: Dictionary = slots.get(slot_id, {})
	return String(entry.get("name", String(hero(slot_id).get("name", slot_id))))


## 把「槽位」和「职业模板」拼成界面/战斗要的那一条：
## 职业、数值、立绘、专精全来自模板，只有 id 和 name 被槽位覆盖。
static func slot_hero(slots: Dictionary, slot_id: String) -> Dictionary:
	var template: Dictionary = hero(archetype_of_slot(slots, slot_id)).duplicate(true)
	if template.is_empty():
		return {}
	template["id"] = slot_id
	template["slot"] = slot_id
	template["archetype"] = archetype_of_slot(slots, slot_id)
	template["name"] = slot_name(slots, slot_id)
	return template


## 掷一批新人。
##
## 职业**不重复**（六个槽位是六个职业的一个排列），名字不重复。
## 为什么不做成"可重复"：旅团界面是**按美术素材**建卡的（一个立绘一张卡，
## 见 character_browser.gd::add_character），两个槽位抽到同一职业就会挤在同一张卡上，
## 后一个把前一个顶掉、直接看不见。所以"这局两个同职业"要等旅团网格改成按槽位建卡
## 之后才能放出来 —— 模型这边 roll_slots 换成可重复抽样就行，界面那层得先跟上。
##
## `taken` 是**已经入队的名字**：刷新大厅时传进来，新人不许和老人重名。
## 池子被占满时退化成允许重名（总比掷不出来强），但正常情况池子远大于 6 人。
static func roll_slots(seed_value: int, taken: Array = []) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = []
	for entry in HEROES:
		pool.append(String(entry.id))
	var remaining_names: Array = []
	for name in HIRE_NAMES:
		if not taken.has(name):
			remaining_names.append(name)
	if remaining_names.size() < SLOTS.size():
		remaining_names = HIRE_NAMES.duplicate()
	var result := {}
	for slot_index in SLOTS.size():
		var slot_id := String(SLOTS[slot_index])
		var archetype := ""
		if slot_index == 0:
			archetype = _take_from(pool, OPENING_TANKS, rng)
		elif slot_index == 1:
			archetype = _take_from(pool, OPENING_DPS, rng)
		else:
			archetype = _take_any(pool, rng)
		var name_index := rng.randi_range(0, remaining_names.size() - 1)
		result[slot_id] = {"archetype": archetype, "name": String(remaining_names[name_index])}
		remaining_names.remove_at(name_index)
	return result


## 从候选里优先取一个"池子里还有"的，没有就退化成随便取一个。
static func _take_from(pool: Array, preferred: Array, rng: RandomNumberGenerator) -> String:
	var candidates: Array = []
	for archetype in preferred:
		if pool.has(archetype):
			candidates.append(archetype)
	if candidates.is_empty():
		return _take_any(pool, rng)
	var pick := String(candidates[rng.randi_range(0, candidates.size() - 1)])
	pool.erase(pick)
	return pick


static func _take_any(pool: Array, rng: RandomNumberGenerator) -> String:
	var pick := String(pool[rng.randi_range(0, pool.size() - 1)])
	pool.erase(pick)
	return pick


## 只掷名字（换一批大厅用）。
##
## **换一批不再重掷职业**：六个槽位必须是六个职业的一个排列，而旅团里已经占了几个，
## 剩下的职业集合就是"补集"，没有自由度。之前的写法在这里重新抽了一次职业，
## 于是抽出了"两个槽位同职业"——旅团是按立绘建卡的，重复职业会互相顶掉，
## 表现就是编队条上有人灰着、名单里少一个人。（2026-10-28 修）
static func roll_names(seed_value: int, count: int, taken: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = []
	for name in HIRE_NAMES:
		if not taken.has(name):
			pool.append(String(name))
	if pool.size() < count:
		pool = HIRE_NAMES.duplicate()
	var out: Array = []
	for i in count:
		if pool.is_empty():
			break
		var index := rng.randi_range(0, pool.size() - 1)
		out.append(String(pool[index]))
		pool.remove_at(index)
	return out


## 槽位纠错：保证"六个槽位 = 六个职业的一个排列"。
##
## 成员的职业**不能动**（等级、天赋、材料线都已经焊在他身上），所以先让成员占位，
## 再从缺掉的职业里给非成员槽位补。重复的槽位保留第一个、后面的让位。
## 读档时跑一次，把历史上"换一批"造出来的脏数据修回去。
static func normalize_slots(slots: Dictionary, member_ids: Array) -> Dictionary:
	var fixed := {}
	var result := {}
	# 第一轮：成员槽位的职业原样保留（重复的只认第一个）。
	for slot_id in SLOTS:
		var id := String(slot_id)
		if not member_ids.has(id):
			continue
		var archetype := archetype_of_slot(slots, id)
		if not hero(archetype).is_empty() and not fixed.has(archetype):
			fixed[archetype] = true
		result[id] = {"archetype": archetype, "name": slot_name(slots, id)}
	var spare: Array = []
	for entry in HEROES:
		var archetype := String(entry.id)
		if not fixed.has(archetype) and not _slot_holds_archetype(result, archetype):
			spare.append(archetype)
	# 第二轮：非成员槽位先尽量保留自己的职业，撞车或越界才从 spare 里补。
	for slot_id in SLOTS:
		var id := String(slot_id)
		if result.has(id):
			continue
		var current := archetype_of_slot(slots, id)
		var usable := not hero(current).is_empty() and not _slot_holds_archetype(result, current)
		if usable:
			result[id] = {"archetype": current, "name": slot_name(slots, id)}
			spare.erase(current)
			continue
		var pick: String = String(spare[0]) if not spare.is_empty() else current
		if not spare.is_empty():
			spare.remove_at(0)
		result[id] = {"archetype": pick, "name": slot_name(slots, id)}
	return result


static func _slot_holds_archetype(result: Dictionary, archetype: String) -> bool:
	for key in result:
		if String(result[key].get("archetype", "")) == archetype:
			return true
	return false


## 没掷过槽位时的身份映射：槽位号 == 职业，名字用模板里的。
## 测试和旧存档都落在这里，行为与"随机之前"完全一致。
static func identity_slots() -> Dictionary:
	var result := {}
	for slot_id in SLOTS:
		result[slot_id] = {"archetype": slot_id, "name": String(hero(slot_id).get("name", slot_id))}
	return result

## 材料分两条线：
## - 木材是营地通用工料：营火每 150 秒产一次，同时供营火扩建和游侠的装备强化；
## - 其余五种是职业专属料，**只有招到对应职业的成员才会开始产出**。
##   所以"解锁一个职业"不只是多一个人，还打通了一条材料线——这是职业锁真正的收益。
const MATERIALS = [
	{"id": "wood", "name": "木材", "note": "营地通用工料 · 营火扩建与游侠装备"},
	{"id": "iron", "name": "铁锭", "note": "守卫的甲料 · 莱恩的装备强化"},
	{"id": "hide", "name": "兽皮", "note": "刺客的轻甲料 · 夜雀的装备强化"},
	{"id": "dust", "name": "晶尘", "note": "法师的法术料 · 薇拉的装备强化"},
	{"id": "ash", "name": "圣灰", "note": "圣骑士的祝祷料 · 露米的装备强化"},
	{"id": "amber", "name": "琥珀脂", "note": "统领的甲胄料 · 奥恩的装备强化"}
]

## 职业解锁：起始就是开局这三人（和 starting_state 的 roster / party 一致），
## 剩下三人各挂一个前置门槛，走成"三条线各自往深里走"的树，而不是一次全开。
## 条件全部是单调量（已有成员的最高等级 / 营火等级），所以解锁状态**是派生量、不写存档**：
## 既不用加字段，也不会出现"条件满足了又被锁回去"。
const UNLOCKS = {
	"rogue": {"of": "knight", "level": 5},
	"mage": {"of": "cleric", "level": 8},
	"warden": {"of": "ranger", "level": 12, "camp": 6}
}

## 远征（养成战斗）入口开关。关卡表、奖励表、首通记录与战斗内核都在，
## 关掉只是不绑定 provider —— 界面会停在"暂未开放"的禁用态。
## 关卡结构是「一个区域 5 关 × 3 个区域」：1~4 是可无限刷的挑战关卡，第 5 关是区域决斗。
## 数值阶梯在 expedition.gd 的 STAGE_TEMPLATES 里，回归测试会钉住"每关都不比前一关便宜"。
const EXPEDITION_ENABLED := true

## 玩法角色 → 美术资源。返回空串表示该角色还没接入美术。
static func visual_of(id: String) -> String:
	var base: Dictionary = hero(id)
	return String(base.get("visual_id", ""))


## 角色 → 他的装备强化要吃哪条材料线。
static func material_of(id: String) -> String:
	return String(hero(id).get("material", "wood"))


static func material(mat_id: String) -> Dictionary:
	for entry in MATERIALS:
		if entry.id == mat_id:
			return entry
	return {"id": mat_id, "name": mat_id, "note": ""}


static func material_name(mat_id: String) -> String:
	return String(material(mat_id).name)


## 某个职业的白纸武器。材料线跟 HEROES 的 material 走，**不在 WEAPONS 里再抄一遍**：
## 一个职业只该有一条材料线，抄两份迟早会走样（改了一处忘了另一处）。
static func weapon(archetype: String) -> Dictionary:
	var entry: Dictionary = WEAPONS.get(archetype, {})
	if entry.is_empty():
		return {}
	var result := entry.duplicate()
	result["material"] = material_of(archetype)
	return result


static func weapon_name(archetype: String) -> String:
	return String(weapon(archetype).get("name", "空手"))


## 白纸盔甲：全旅团一件，所以它没有"属于谁"的问题，名字直接给。
static func armor_name() -> String:
	return String(ARMOR.name)


## 专属料每 3 个营地周期结算一次（= 90 秒）。
## 为什么不是每个周期：按周期算，铁锭在营火 Lv20 能到 2160/小时，而守卫满强化只要六百多，
## 一小时就吃完，之后整条材料线彻底闲置 —— 材料变成没有意义的摆设。
## 放慢一档后，满强化约需 9~10 小时，和金币、木材落在同一量级。
const MATERIAL_EVERY_N_CAMP_TICKS := 3


## 每个材料周期的产量。木材跟营火等级走（`ceil(camp×0.08)`，Lv1~12 都是 1 份）；
## 专属料慢一档，营火每 8 级才多产 1 份——它只喂一个角色，不需要跟木材一样快。
static func material_income(mat_id: String, camp: int) -> int:
	if mat_id == "wood":
		return camp_wood(camp)
	return maxi(1, 1 + int(camp / 8))


## 当前有哪些材料线在产出：招到谁就产谁的那条，没招的职业不产。
static func material_lines(roster: Array, camp: int) -> Dictionary:
	var lines := {}
	for member in roster:
		var mat_id := material_of(archetype_of_member(member))
		if lines.has(mat_id):
			continue
		lines[mat_id] = material_income(mat_id, camp)
	return lines


## 职业解锁表 **已停用**（2026-10-28）。
##
## 原来的规则是"守卫练到 Lv.5 才解锁刺客"，本意是给成长加一条链，实际效果是：
## 旅团占掉三个职业之后，剩下的恰好是三个带锁的职业 —— 大厅里三张卡全是灰的
## 「未解锁」，一个能招的都没有；而"换一批"只换名字不换职业（职业集合由旅团决定），
## 玩家刷一百次还是这三张灰卡。招募等于死掉。
##
## 现在：六个职业里**没入队的都能招**，只受营火名额（roster_cap）和金币约束。
## UNLOCKS 表先留着（以后要重做"解锁"这条线时还有参考价值），但不再拦人。
static func unlock_state(_archetype: String, _roster: Array, _camp: int) -> Dictionary:
	return {"ok": true, "text": "", "hint": ""}

## 奖励按区域**指数**抬（40 / 400 / 4,000，每区 ×10），关卡内按序号线性抬 25%：
## 原来三个区域是 24 / 48 / 82，区域之间只差 3 倍，而营火成本是指数的 ——
## 结果就是"越往后打越穷"，第三区域刷一场的钱还不够补第一级营火的零头。
## 现在每进一个区域，单场收益跟着抬一个数量级，和营火的分段指数对上。
##
## 关卡掉落整体**除以 5**（40/20 → 8/4 等）：和"所有价格 ×5"（PRICE_SCALE）
## 是同一次调整的两面，两条产出线必须同比缩水，否则"推图"和"挂机"的性价比会立刻失衡 ——
## 只砍营地会变成必须推图（挂机党被劝退），只砍关卡会让推图失去意义。
## 首通大奖、重复刷 0.55 折扣、决斗关 ×3 与秘银的规则都不动。
static var REGIONS := [
	{"name": "风语林地", "subtitle": "WHISPERING WOODS", "enemy": "苔原史莱姆", "boss": "古树守望者", "hp": 72, "atk": 10, "gold": 8, "wood": 4, "color": "76ad87"},
	{"name": "琥珀荒原", "subtitle": "AMBER HIGHLANDS", "enemy": "荒原掠夺者", "boss": "琥珀石像", "hp": 175, "atk": 19, "gold": 80, "wood": 40, "color": "c8a46d"},
	{"name": "暮色遗迹", "subtitle": "TWILIGHT RUINS", "enemy": "遗迹幽影", "boss": "星陨看守者", "hp": 335, "atk": 30, "gold": 800, "wood": 400, "color": "a49ccc"}
]

## 专精：Lv.10 突破后二选一，不可逆（洗点消耗 1 秘银）。
## 所有效果都落在战斗核心已有的字段上，不扩展核心。
const SPECS = {
	"knight": [
		{"id": "bulwark", "name": "铁壁", "desc": "生命成长 +15%，后摇 0.15 → 0.10 秒", "hp_mult": 1.15, "backswing": 0.10},
		{"id": "vanguard", "name": "先锋", "desc": "攻击成长 +15%，移速 1.5 → 1.8 格/秒", "atk_mult": 1.15, "move_speed": 1.8}
	],
	"warden": [
		{"id": "bark", "name": "树皮", "desc": "生命成长 +15%，护甲 +3", "hp_mult": 1.15, "armor": 3},
		{"id": "thorn", "name": "荆棘", "desc": "攻击成长 +15%，射程 0.15 → 0.6 格", "atk_mult": 1.15, "range": 0.6}
	],
	"rogue": [
		{"id": "shadow", "name": "影刃", "desc": "攻击成长 +20%，攻击间隔 +10%", "atk_mult": 1.20, "interval_mult": 1.10},
		{"id": "swift", "name": "迅刃", "desc": "攻击间隔 −12%，攻击成长 −8%", "atk_mult": 0.92, "interval_mult": 0.88}
	],
	"ranger": [
		{"id": "sniper", "name": "狙击", "desc": "射程 3.5 → 4.2 格，攻击间隔 +8%", "range": 4.2, "interval_mult": 1.08},
		{"id": "rapid", "name": "连射", "desc": "攻击间隔 −15%，射程 3.5 → 3.2 格", "range": 3.2, "interval_mult": 0.85}
	],
	"mage": [
		{"id": "flame", "name": "炎术", "desc": "溅射半径 0.8 → 1.1 格", "aoe_radius": 1.1},
		{"id": "arcane", "name": "秘术", "desc": "射程 2.5 → 3.1 格", "range": 3.1}
	],
	"cleric": [
		{"id": "zeal", "name": "狂信", "desc": "攻击成长 +15%，射程 2.5 → 2.8 格", "atk_mult": 1.15, "range": 2.8},
		{"id": "grace", "name": "恩泽", "desc": "生命成长 +15%，后摇 0.2 → 0.12 秒", "hp_mult": 1.15, "backswing": 0.12}
	]
}

## 成就分三阶段，判定口径（kind）完全相同，只是"这件事属于哪个阶段"。
##
## 阶段不只是分组：**同一阶段里的成就按顺序刚好能教会玩家一条链**。
##   一 · 扎下营盘：先有地方住、有人可用 —— 招募 → 营火 → 等级，三件事互为前提；
##   二 · 磨砺自身：等级到 5 之后解锁突破，突破解锁专精，强化补足战力；
##   三 · 远行千里：把旅团推到上限 —— 集齐人马、满强化、高营火。
## 所以玩家照着阶段往下做，就是一份不用读说明书的引导。
const ACHIEVEMENT_STAGES := [
	{"id": 1, "name": "一 · 扎下营盘", "note": "先有地方住、有人可用。"},
	{"id": 2, "name": "二 · 磨砺自身", "note": "把一个人的上限推到突破与专精。"},
	{"id": 3, "name": "三 · 远行千里", "note": "把整支旅团推到上限。"},
	# 秘闻不参与主线引导：它是给"已经会玩的人"留的另一个方向 ——
	# 不做攻略上的下一步，而是奖励一种具体的、有点反常的玩法。
	{"id": 4, "name": "四 · 秘闻", "note": "不属于养成主线的事。没做到之前，册子上只留一个问号。"},
]
## 阶段表的查询口。放在 Data 这一层是因为它纯查表、不涉及任何判定逻辑；
## 界面（成就册分节）和判定层（achievements.gd）都从这里取，避免各写一份兜底文案。
static func achievement_stage(stage: int) -> Dictionary:
	for entry in ACHIEVEMENT_STAGES:
		if int(entry.id) == stage:
			return entry
	return {"id": stage, "name": "第 %d 段" % stage, "note": ""}


## 成就表：达成即发放**基础资源**奖励（金币 / 木材 / 秘银）。
##
## 2026-10-28 改动：以前成就"只记录、不给东西"，玩家看到弹窗却什么都没拿到，
## 正反馈是空的。现在每条成就都带 reward，并在解锁的那一帧真正入账。
##
## 奖励口径（刻意保守，不许推翻养成曲线）：
## - 只发基础资源，不发战力、不发成员、不发等级 —— 拿到奖励仍然要自己去点升级，
##   成就感来自"马上能再推进一步"，而不是"直接跳过一个阶段"；
## - 量级按"解锁时那档营火的 2~6 小时产量"定（营火 Lv.1 = 120 金/时 + 120 木/时，
##   Lv.10 = 240 金/时 + 120 木/时，Lv.20 = 360 金/时 + 240 木/时）；
##   全部 15 条加起来的金币总量约等于养成总需求的四分之一 —— 是一笔明显的补贴，
##   但远不足以替代挂机；
## - 秘银只在最后一条（齐头并进）给 1 枚：它是唯一不可挂机刷的资源（12 小时 1 枚），
##   给一枚等于"提前半天"，刚好够一次突破/觉醒，不会让星台失去意义。
const ACHIEVEMENTS = [
	{"id": "first_party", "name": "初结旅团", "desc": "招募第 4 名成员", "kind": "roster", "goal": 4,
		"stage": 1, "reward": {"wood": 40}},
	{"id": "camp_5", "name": "薪火渐旺", "desc": "营火扩建到 Lv.5", "kind": "camp", "goal": 5,
		"stage": 1, "reward": {"wood": 80}},
	{"id": "level_5", "name": "小有所成", "desc": "任意成员达到 Lv.5", "kind": "any_level", "goal": 5,
		"stage": 1, "reward": {"gold": 120}},
	{"id": "break_first", "name": "初破桎梏", "desc": "首次完成突破", "kind": "broken", "goal": 1,
		"stage": 2, "reward": {"gold": 400}},
	{"id": "spec_first", "name": "道有专攻", "desc": "首次选定专精", "kind": "spec", "goal": 1,
		"stage": 2, "reward": {"wood": 150}},
	{"id": "gear_5", "name": "初试锋芒", "desc": "任意成员装备强化到 +5", "kind": "any_gear", "goal": 5,
		"stage": 2, "reward": {"gold": 600}},
	{"id": "level_10", "name": "独当一面", "desc": "任意成员达到 Lv.10", "kind": "any_level", "goal": 10,
		"stage": 2, "reward": {"gold": 1200}},
	{"id": "camp_10", "name": "灯火可亲", "desc": "营火扩建到 Lv.10", "kind": "camp", "goal": 10,
		"stage": 2, "reward": {"wood": 400}},
	{"id": "gold_10000", "name": "小有积蓄", "desc": "同时持有 10,000 金币", "kind": "gold", "goal": 10000,
		"stage": 2, "reward": {"wood": 300}},
	{"id": "full_roster", "name": "群英荟萃", "desc": "集齐全部 6 名成员", "kind": "roster", "goal": 6,
		"stage": 3, "reward": {"wood": 800}},
	{"id": "spec_all", "name": "博采众长", "desc": "集齐 8 种专精", "kind": "spec", "goal": 8,
		"stage": 3, "reward": {"gold": 2500}},
	{"id": "gear_10", "name": "百炼成钢", "desc": "任意成员装备强化到 +10", "kind": "any_gear", "goal": 10,
		"stage": 3, "reward": {"gold": 3500}},
	{"id": "camp_20", "name": "灯火通明", "desc": "营火扩建到 Lv.20", "kind": "camp", "goal": 20,
		"stage": 3, "reward": {"wood": 1500}},
	{"id": "level_20", "name": "登峰造极", "desc": "任意成员达到 Lv.20", "kind": "any_level", "goal": 20,
		"stage": 3, "reward": {"gold": 5000}},
	{"id": "all_level_10", "name": "齐头并进", "desc": "所有已招募成员达到 Lv.10", "kind": "all_level", "goal": 10,
		"stage": 3, "reward": {"metals": 1}},

	# ── 秘闻（隐藏成就）──────────────────────────────────────────────────────
	# 判定不写在这里：复合条件（"几个人 + 打成什么样"）用 `test` 指向
	# Achievements._condition() 里的一个命名条件，"进度条"模型套不住。
	# `hidden: true` 的条目在解锁前**名字和描述都被遮蔽**（见 Achievements.evaluate），
	# 册子上只显示一个问号 —— 它们不给玩家"下一步该做什么"，
	# 只给"原来还能这么玩"。
	{"id": "lone_wolf", "name": "独行客", "desc": "只带一个人上阵，还连赢三关",
		"test": "lone_wolf", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 600}},
	{"id": "bare_hands", "name": "赤手空拳", "desc": "全员装备 +0，打穿任意一个区域的决斗",
		"test": "bare_hands", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 800}},
	{"id": "even_keel", "name": "步调一致", "desc": "四人以上、等级完全齐平，且都到 Lv.5",
		"test": "even_keel", "goal": 1, "stage": 4, "hidden": true, "reward": {"wood": 300}},
	{"id": "carry", "name": "一人成军", "desc": "某人的等级比第二高的人高出 10 级",
		"test": "carry", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 500}},
	{"id": "hoarder", "name": "仓廪实", "desc": "六条材料线各囤到 60，一条都没花掉",
		"test": "hoarder", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 800}},
	{"id": "gambler", "name": "手气不错", "desc": "大厅「换一批」累计 25 次",
		"test": "gambler", "goal": 1, "stage": 4, "hidden": true, "reward": {"wood": 400}},
	{"id": "awakened", "name": "破茧", "desc": "让一名成员完成觉醒",
		"test": "awakened", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 1200}},
	{"id": "mutual", "name": "同归于尽", "desc": "最后一刀换掉了最后一个敌人，自己也躺下了",
		"test": "mutual_wipe", "goal": 1, "stage": 4, "hidden": true, "reward": {"gold": 600}},
	{"id": "all_clear", "name": "走遍三境", "desc": "三个区域 15 关全部首通",
		"test": "all_clear", "goal": 1, "stage": 4, "hidden": true, "reward": {"metals": 1}},
]

## 等级改成「指数墙 + 硬墙」两层：
## - 指数墙：成本 40 × 1.92^L，每级贵一倍，是真正让人慢下来的东西；
## - 硬墙：`level_cap(camp)`，天花板挂在营火等级上，想练得更高级必须先扩营火。
## MAX_LEVEL 只是"指数墙已经彻底走不动"的绝对上限，留给存档校验用，不是玩法天花板。
##
## ⚠ 从这里往下，凡是走 `static var` 的数值都是**测试期的热改参数**：
## 设置 → 开发测试 → 数值编辑器 会直接改它们，改完立刻生效（见 scripts/models/tuning.gd）。
## 调用点一律写 `Data.XXX`，所以正式版把 tuning 那段删掉、这些改回 `const` 即可，别处不用动。
static var MAX_LEVEL := 40
## 硬墙 = 这个底数 + 营火等级。营火 Lv.1 → 练到 Lv.6。
static var LEVEL_CAP_BASE := 5
static var MAX_GEAR := 10

## 营火有两层约束，缺一不可：
## - 天花板 camp_cap()：每通关一个区域抬一档。关卡进度是营火的前置，躺着刷钱推不满。
## - 软墙：价格按 1.7 的指数走，天花板之内停在哪一级仍由玩家自己决定。
## 首版三个区域（通关 0/1/2 个）对应天花板 12 / 21 / 30。
static var CAMP_CAP_BASE := 12
static var CAMP_CAP_STEP := 9

## 护甲：每级 +0.5，折算成有效生命。战斗核心没有防御属性，
## 所以防御在这里被重新定义为"等价生命"，映射见 stat_mapper.gd。
##
## ⚠️ 装备物品化（2026-10-30）之后，这条只服务**本局的自动战斗**（game_model 的
## begin_battle/_damage 那套按 tick 打的旧战场）。2D 战斗核心那条线用的是
## 白纸盔甲给的固定减伤 toughness，见 armor_toughness()。
const ARMOR_PER_LEVEL := 0.5

## 白纸盔甲每级给的固定减伤 = 这个底数 × 等级^1.5（指数见 ARMOR_TOUGHNESS_POW）。
## +1 是 0.6、+5 是 6.1、+10 是 17.4；敌人每一下的伤害在 8~45 之间，
## 所以前期能吃掉一大半、后期大约吃三成 —— 和它的价格曲线同一条形状。
static var ARMOR_TOUGHNESS_BASE := 0.55
const ARMOR_TOUGHNESS_POW := 1.5

## 突破与觉醒：两个里程碑各消耗 1 枚秘银；突破同时解锁专精（免费选择一次）。
## 门槛从 10/20 改成 5/10：等级曲线整体收紧一倍（原来够 20 级的资源现在只够 10 级），
## 这两个门槛按**同样的花费水位**平移——新 Lv.10 的花费（15,373）就是旧 Lv.20 的（15,412）。
## 门槛不动的话觉醒会落在 1,050 万金币上，直接变成不可达的死内容。
static var BREAK_LEVEL := 5
static var AWAKEN_LEVEL := 10
const METAL_PER_MILESTONE := 1
const RESPEC_COST := 1

## 秘银是唯一不可挂机刷的资源：12 小时产 1 枚，最多存 3 枚。
const METAL_PERIOD := 43200
const METAL_CAP := 3

## 营地结算周期：30 秒一跳。**不要动它**。
##
## 历史：最早 5 秒一跳（+1 金币很好看，但一小时 720 跳把所有价格推到四位数），
## 改成 30 秒后单位时间产出降到 1/6、价格整体除以 6，节奏不变而屏幕上的数字小一号。
##
## 曾经试过把周期拉长到 150 秒来砍产出，被否掉了：铁锭那条线每 3 跳才结算一次，
## 150 秒周期下就是 7.5 分钟才 +1 —— 一格资源隔七分半才动一次，玩家会以为它停了。
## **正确做法是把"出口"（所有价格）乘 5，周期保持 30 秒**：
## 每 30 秒仍然看得见金币/木材 +1、每 90 秒看得见铁 +1，只是要买的东西贵 5 倍。
## 数学上和"产出 ÷5"完全等价（买得起的时间一样），但反馈颗粒度保住了。
## 关卡掉落同步 ÷5（见 REGIONS），两条产出线的相对性价比保持不变。
static var CAMP_PERIOD := 30.0

## 所有资源出口的价格乘子。和 CAMP_PERIOD 一起决定经济节奏，改之前先看上面那段。
##
## 只乘"花出去"的量：升级、强化、营火扩建、招募、天赋/大厅刷新。
## 不乘秘银（星台按真实时间产，12 小时 1 枚，和营地周期无关）。
## 关卡奖励不乘 —— 它已经在 REGIONS 里 ÷5 了，再乘就变成没收益。
static var PRICE_SCALE := 5

static var CAMP_GOLD_PER_LEVEL := 0.15
static var CAMP_WOOD_PER_LEVEL := 0.08
## 营火扩建是"底数 × 1.7^(c-1)"。底数从 1.22 抬到 1.7：
## 1.22 的曲线太缓，营火几乎不构成约束；1.7 之后扩建是真正的主轴消费，
## 而且和角色升级（底数 1.6）咬在一起——想练高级就得先扩营火，想扩营火就得先攒钱。
##
## **Lv.11 起换成 1.35**：全段 1.7 的话，Lv.30 的累计成本是 1.37 亿金币，
## 而三个区域 15 关的首通总和才 1,528 金币 —— 天花板 12/21/30 永远摸不到，
## "区域进度 → 营地上限"这条链等于没接上（真正卡人的一直是钱，不是进度）。
## 分段的理由：前 10 级的标定（Lv.1→10 = 3,360 金币）是拿经济自洽性测试锁过的，
## 动它会把前期节奏和四条资源线的比例一起推翻，而坏的只有后段。
static var CAMP_UPGRADE_RATE := 1.7
static var CAMP_UPGRADE_RATE_LATE := 1.35
static var CAMP_UPGRADE_KNEE := 10
static var CAMP_UPGRADE_GOLD := 20.0
static var CAMP_UPGRADE_WOOD := 10.0
## 营火扩建从 Lv.2 起还要吃铁锭：铁锭是守卫那条线，等于"想扩建就得养一个前排"。
## 4 ÷ 6 取整到 1 —— 铁锭本来就走 maxi(1, ...)，Lv.1~3 的价都是 1 枚。
static var CAMP_UPGRADE_IRON := 1.0
## 专属料比木材贵这么多：专属料只喂一个角色，按木材的量会瞬间吃满。
const SPECIALTY_FORGE_RATE := 1.35

## 队伍容量是**三条独立的曲线**，都挂在大本营上：
## - 派遣：一次能带几个人出征（2 → 4）
## - 招募：旅团里最多能有几个人（4 → 6）
## - 职业：最多同时拥有几种职业（3 → 6，一职业一人，所以实践中它等于招募上限）
## 分开定是为了以后同职业出第二个角色时不用改结构。
const PARTY_LIMIT := 4
const ROSTER_LIMIT := 6
const JOB_LIMIT := 6

## ── 并行挂机（多开） ─────────────────────────────────────────────────────────
## 一个挂机位 = 一支队伍守着一关反复刷。**每 2 名成员就能多开一个挂机位**，
## 于是"多练角色"直接变成"多一条产出线" —— 这是并行挂机存在的唯一理由：
## 只能开一个挂机时，四个角色一起上阵是最优解，练第五个角色毫无回报。
##
## 为什么按「人数 ÷ 2」而不是「人数 ÷ 派遣槽位」：派遣槽位随营火从 2 涨到 4，
## 用它做除数的话营火 Lv.12 时 6 个人反而只能开 1 队（6÷4=1），
## 人练得越多开得越少 —— 恰好反了。固定 2 人一档，人数是唯一的自变量：
## 3 人 1 个、4~5 人 2 个、6 人 3 个，一路看得见回报。
##
## 「人数够」只是必要条件：每个挂机位仍然要过派遣槽位与费用预算两道门，
## 而且**一个成员不能同时出现在两个挂机里**，所以人多不等于自动多开得起来。
const IDLE_MEMBERS_PER_SLOT := 2
## 硬上限**挂在招募上限上**，不是一个另填的数字：旅团最多 6 人，6 ÷ 2 = 3 队。
## 写成 4 的话那条规则永远兑现不了（招不到第 8 个人），界面还会一直提示
## "再招 2 人可开第 4 个挂机" —— 一句玩家永远做不到的话。
const IDLE_SLOTS_LIMIT := ROSTER_LIMIT / IDLE_MEMBERS_PER_SLOT


## 旅团里这么多人，能同时开几个挂机。
static func idle_slots(roster_size: int) -> int:
	return clampi(int(maxi(0, roster_size) / IDLE_MEMBERS_PER_SLOT), 1, IDLE_SLOTS_LIMIT)


## 还要再招/再练几个人才能多开一个挂机位（已经到顶返回 -1）。
## 界面拿它写"再招 1 人就能开第 2 个挂机"，不让玩家自己算。
static func next_idle_slot_gap(roster_size: int) -> int:
	var slots := idle_slots(roster_size)
	if slots >= IDLE_SLOTS_LIMIT:
		return -1
	return maxi(1, (slots + 1) * IDLE_MEMBERS_PER_SLOT - int(maxi(0, roster_size)))


static func curve() -> RefCounted:
	return Growth.make(CURVE_KIND)


static func hero(id: String) -> Dictionary:
	for item in HEROES:
		if item.id == id:
			return item
	return {}


static func specs_for(id: String) -> Array:
	return SPECS.get(id, [])


static func spec_of(id: String, spec_id: String) -> Dictionary:
	if spec_id.is_empty():
		return {}
	for entry in specs_for(id):
		if entry.id == spec_id:
			return entry
	return {}


## 开局只派 2 人上阵：营火 Lv.1 的派遣上限就是 2（`party_cap(1)` = 2），
## 露米留在旅团待命——"带谁出门"从第一秒就是个决定，不是把三个人都塞进去。
## 想带 3 人要营火 Lv.4，带 4 人要 Lv.8。
## `seed_value` = 0 表示**不随机**（槽位号 == 职业、名字用模板里的）：
## 测试和旧存档都靠这个默认值保持可复现，行为跟随机之前完全一致。
## 真正开新局时由 GameModel 传一个随机种子进来，那才掷出一批新人。
static func starting_state(seed_value := 0) -> Dictionary:
	var slots := identity_slots() if seed_value == 0 else roll_slots(seed_value)
	var roster: Array = []
	var talents := {}
	# 全员先roll一遍：没招募的人也要有天赋，"待招募天赋随人"就是从这里来的。
	for slot_id in SLOTS:
		talents[slot_id] = {"attempt": 0}
		# 开局营火 Lv.1，只能抽到"偏弱 / 普通"两档：高天赋是推到营火之后才有的东西。
		# 种子掺进本局随机的 salt：换了人，天赋当然要重掷。
		# seed 0 不加 salt —— 那样"不随机的一局"跟随机化之前逐位一致，测试才好守。
		var salt: String = slot_id if seed_value == 0 else talent_salt(slot_id, seed_value)
		talents[slot_id].merge(roll_talent(salt, 0, 1), true)
	# 开局送三个槽位，上阵两个。这两个位置由 roll_slots 保证是"前排 + 输出"。
	for slot_id in SLOTS.slice(0, 3):
		roster.append({"id": slot_id, "archetype": archetype_of_slot(slots, slot_id),
			"level": 1, "gear": 0, "broken": false, "awakened": false, "spec": "",
			"talent": _talent_values(talents[slot_id])})
	return {"version": 6, "gold": 27, "wood": 4, "metals": 0, "camp": 1, "region": 0,
		# 白纸盔甲是**全旅团共用的一件**，所以它的强化等级是顶层字段，
		# 不挂在成员身上 —— 挂六份就会出现"六个人穿着不同等级的同一件甲"。
		"armor_gear": 0,
		"unlocked": 0, "stage": 1, "wins": 0, "roster": roster, "talents": talents,
		"party": SLOTS.slice(0, 2), "auto_advance": true,
		"achievements": [], "metal_clock": 0.0, "cleared": [],
		# 本局的随机身份：slots 决定"这个槽位是哪个职业、叫什么"，
		# seed 是重掷大厅的依据。重置进度 = 换一个 seed = 换一批人 = 天赋跟着重来。
		"slots": slots, "seed": seed_value, "lobby_rolled": 0,
		# 区域进度：每个区域累积了多少场可刷胜场（满 PROGRESS_FULL 解锁该区域决斗）。
		# 追随者不单独存：它就是「已首通关卡」列表的长度，少一个可以写错的字段。
		"progress": {}, "talent_free_at": 0,
		# 用"同归于尽"打下来的关数。只在结算里 +1，成就「同归于尽」靠它判定；
		# 留着计数而不是布尔，是因为这个数字本身就有炫耀价值（打了多少次换家）。
		"mutual_wins": 0,
		"materials": {"iron": 0, "hide": 0, "dust": 0, "ash": 0, "amber": 0},
		"last_seen": int(Time.get_unix_time_from_system())}


## 天赋种子里的 salt：同一个人在同一批人里第 n 次测定的结果要稳定，
## 但**换一局**（seed 变了）或**换一批大厅**（batch 变了）就该完全不同。
##
## batch 这一项是必须的：只掺 seed 的话，同一个槽位在大厅里换了多少批，
## 抽出来的三项倍率永远是同一组数 —— 换人只是换了个名字，天赋纹丝不动，
## 那"刷大厅追求更好的天赋"这个动机就根本不存在。
static func talent_salt(slot_id: String, seed_value: int, batch := 0) -> String:
	return "%s#%d#%d" % [slot_id, seed_value, batch]


## 从天赋表里抽出"只有三项倍率"的那部分，成员身上存的就是它。
static func _talent_values(entry: Dictionary) -> Dictionary:
	return {"hp": float(entry.get("hp", 1.0)), "atk": float(entry.get("atk", 1.0)),
		"spd": float(entry.get("spd", 1.0))}


## 硬墙：营火每升 1 级，角色等级上限 +1，封顶 MAX_LEVEL。
## 营火 Lv.1 时只能练到 Lv.6，想练到 Lv.15 得先把营火推到 Lv.10。
## 底数从 10 降到 5：营火本身有天花板（见 camp_cap），等级上限跟着收紧，
## 才能在"区域进度 → 营火 → 等级"这条链上留下推图的动力。
static func level_cap(camp_level: int) -> int:
	return mini(MAX_LEVEL, LEVEL_CAP_BASE + maxi(0, camp_level))


static func party_cap(camp_level: int) -> int:
	return mini(PARTY_LIMIT, 2 + int(maxi(0, camp_level) / 4))


static func roster_cap(camp_level: int) -> int:
	return mini(ROSTER_LIMIT, 4 + int(maxi(0, camp_level) / 6))


static func job_cap(camp_level: int) -> int:
	# 底数从 3 抬到 4：六个槽位是六个职业的排列、一职业一人，所以"职业种数"
	# 和"旅团人数"在实战里是同一件事。底数定成 3 的时候，开局那三个成员正好把
	# 职业名额占满 —— 大厅里刷出来的新人**一个都招不进来**，而原因写的是
	# "营火 Lv.X 时最多只能拥有 3 种职业"，玩家理解不了（看起来就是招募坏了）。
	# 现在它不会比人数上限更早咬人，只在"同职业出第二个人"之后才需要单独收紧。
	return mini(JOB_LIMIT, 4 + int(maxi(0, camp_level) / 4))


## 某个容量要到第几级营火才会再涨一档（已经到顶时返回 -1）。
## 界面用它显示"再把营火推到 Lv.8 就能派 4 个人"，避免玩家猜门槛。
static func next_tier_camp(camp_level: int, cap_value: int, limit: int, step: int) -> int:
	if cap_value >= limit:
		return -1
	return (int(maxi(0, camp_level) / step) + 1) * step


static func armor(level: int) -> float:
	return ARMOR_PER_LEVEL * maxi(0, level - 1)


## 盔甲强化等级 → **固定减伤**（每挨一下少扣这么多血，最少扣 1 点）。
##
## 指数 1.5 是专门的：敌人每一下的伤害随区域与等级从 8 左右涨到 40 左右（约 5 倍），
## 线性韧性到后期只剩零头，会让"越往后越贵"的强化变成纯亏本；超线性才让韧性和价格
## 落在同一条曲线上。0.55 × 10^1.5 ≈ 17.4，这是 +10 时的上限。
static func armor_toughness(gear: int) -> float:
	if gear <= 0:
		return 0.0
	return snappedf(ARMOR_TOUGHNESS_BASE * pow(float(gear), ARMOR_TOUGHNESS_POW), 0.1)


## 养成倍率。装备物品化之后**武器和盔甲各管一路**：
## - 武器（`gear`）：攻击 × gear_mult、攻击间隔 × gear_interval_mult。生命一点不加。
## - 盔甲（存档里的 `armor_gear`）：不在这里，它走 armor_toughness() 的固定减伤。
##
## 所以这个函数只回答"这个人的**攻击**现在是多少"。生命完全由等级、天赋、专精决定；
## 以前 gear 同时乘生命，是因为一件装备既是武器又是甲 —— 现在不是了。
static func growth_multipliers(member: Dictionary) -> Dictionary:
	var strategy := curve()
	var archetype := archetype_of_member(member)
	var base: Dictionary = hero(archetype)
	var spec: Dictionary = spec_of(archetype, String(member.get("spec", "")))
	var steps := maxi(0, int(member.get("level", 1)) - 1)
	var hp_mult: float = strategy.growth_mult(steps, float(base.get("hp_step", 1.09)))
	var atk_mult: float = strategy.growth_mult(steps, float(base.get("atk_step", 1.09)))
	hp_mult *= float(spec.get("hp_mult", 1.0))
	atk_mult *= float(spec.get("atk_mult", 1.0))
	var weapon_mult: float = strategy.gear_mult(int(member.get("gear", 0)))
	# 天赋：三项独立乘上去。敏捷是"攻速"口径，所以作用在攻击间隔上要做倒数，
	# 乘的是 1/倍率 —— 1.10 的敏捷 = 间隔 ×0.909，而不是间隔 ×1.10。
	var talent: Dictionary = member.get("talent", {})
	var speed := maxf(0.5, float(talent.get("spd", 1.0)))
	return {"hp": hp_mult * float(talent.get("hp", 1.0)),
		"damage": atk_mult * weapon_mult * float(talent.get("atk", 1.0)),
		"interval": strategy.gear_interval_mult(int(member.get("gear", 0))) / speed}


## `armor_gear` = 存档里那件共用白纸盔甲的强化等级。它是**全旅团状态**，不在成员身上，
## 所以必须由调用方带进来（模型从 state.armor_gear 取，远征从 begin() 的入参取）。
static func stats(member: Dictionary, armor_gear := 0) -> Dictionary:
	var precise := stats_precise(member, armor_gear)
	return {"hp": int(round(float(precise.hp))), "atk": int(round(float(precise.atk))),
		"def": int(round(float(precise.def))), "toughness": int(round(float(precise.toughness))),
		"interval": snappedf(float(precise.interval), 0.01),
		"range": snappedf(float(precise.range), 0.1)}


## 未取整的属性，供成长预览使用：低攻击力的角色每级增量不足 1 点时，
## 直接显示整数会变成"+0"，看起来像没成长。
##
## `def` 与 `toughness` 现在是两个东西，别混：
## - `def` 是本局**自动战斗**（game_model.begin_battle）用的旧防御口径，
##   仍然是"职业底数 + 等级 × 0.5 + 专精"，行为和装备物品化之前一模一样；
## - `toughness` 是 2D 战斗内核用的**固定减伤**，来源只有那件共用盔甲。
## 两套口径暂时并存是刻意的：换掉旧战场不在这次改动的范围内，混着改会把两边都弄坏。
static func stats_precise(member: Dictionary, armor_gear := 0) -> Dictionary:
	var archetype := archetype_of_member(member)
	var base: Dictionary = hero(archetype)
	if base.is_empty():
		return {"hp": 0.0, "atk": 0.0, "def": 0.0, "toughness": 0.0, "interval": 1.0, "range": 0.0}
	var mult: Dictionary = growth_multipliers(member)
	var spec: Dictionary = spec_of(archetype, String(member.get("spec", "")))
	return {"hp": float(base.hp) * float(mult.hp),
		"atk": float(base.atk) * float(mult.damage),
		"def": float(base.def) + armor(int(member.get("level", 1))) + float(spec.get("armor", 0.0)),
		"toughness": armor_toughness(armor_gear),
		"interval": float(base.interval) * float(mult.interval) * float(spec.get("interval_mult", 1.0)),
		"range": float(spec.get("range", base.range))}


## ── 价格规范化 ─────────────────────────────────────────────────────────────
## 所有"要花多少钱"的地方都过这一道，让价格看上去是整齐的数：
## - 最高位是 1：最多三位有效数字，保留三位时末位必须是 0 或 5（167 → 165，1234 → 1,250）
## - 最高位 2~4：最多两位有效数字（34,567 → 35,000）
## - 最高位 5~9：最多两位有效数字，且末位为偶数（55,555 → 56,000，73 → 74）
## - 个位数不动（7 就是 7，"保留几位"对一位数没有意义）
##
## 为什么在**成本函数里**收，而不是只在界面上收：按钮写 3,400、实际扣 3,360
## 是最让人不信任的那类 bug。要整齐就连真正付的钱一起整齐。
static func price(value: int) -> int:
	if value < 10:
		return maxi(0, value)
	var text := str(value)
	var digits := text.length()
	var lead := int(text.substr(0, 1))
	if digits == 2:
		# 两位数最多也就两位有效数字，能管的只有"最高位 ≥5 时末位为偶数"。
		return int(round(float(value) / 2.0)) * 2 if lead >= 5 else value
	if lead == 1:
		# 三位有效数字，末位限定 0/5 —— 等价于"必须是 5×步长 的整数倍"。
		var unit := 5 * int(pow(10, maxi(0, digits - 3)))
		return int(round(float(value) / float(unit))) * unit
	var step := int(pow(10, maxi(0, digits - 2)))
	if lead >= 5:
		# 末位偶数 —— 等价于"必须是 2×步长 的整数倍"。
		var even_unit := 2 * step
		return int(round(float(value) / float(even_unit))) * even_unit
	return int(round(float(value) / float(step))) * step


## 三个价格函数都先乘 PRICE_SCALE 再走 price() 取整：
## 乘在**取整之前**，整齐度才不会被 5 倍放大成"2500、3500"这种丑数。
static func level_cost(member: Dictionary) -> int:
	return _scaled(curve().level_cost(int(member.get("level", 1))))


static func forge_cost(member: Dictionary) -> int:
	return _scaled(curve().forge_cost(int(member.get("gear", 0))))


## 强化要付的金币。材料是"哪条线"，金币是通用门票，两者同时扣。
static func forge_gold_cost(member: Dictionary) -> int:
	return _scaled(curve().forge_gold_cost(int(member.get("gear", 0))))


## ── 白纸盔甲的强化价格 ────────────────────────────────────────────────────
## 盔甲是**全旅团共用一件**，所以它按"等级"报价，不挂在任何成员身上。
## 材料和武器走同一条曲线，但材料固定是木材（营地通用工料）：
## 不绑定任何职业，才符合"六个职业共用一件甲"。
static func armor_forge_amount(gear: int) -> int:
	return _scaled(curve().forge_cost(gear))


static func armor_forge_gold_cost(gear: int) -> int:
	return _scaled(curve().forge_gold_cost(gear))


static func armor_forge_material() -> String:
	return String(ARMOR.material)


## 出口价格的统一入口：先放大 5 倍，再交给 price() 取整。
static func _scaled(raw: float) -> int:
	return price(int(round(float(raw) * float(PRICE_SCALE))))


## 强化吃哪条线。木材那条（游侠）沿用原来的低成本曲线，其余五条用专属料系数：
## 专属料只喂一个角色，如果还按木材的量，六个角色会在一小时内全部吃满。
static func forge_material(member: Dictionary) -> String:
	return material_of(archetype_of_member(member))


static func forge_amount(member: Dictionary) -> int:
	var base := forge_cost(member)
	if forge_material(member) == "wood":
		return base
	# 专属料乘完系数之后再收一次：材料数量也是摆在按钮上的价格，同样要整齐。
	return price(int(round(float(base) * SPECIALTY_FORGE_RATE)))


## 营火价格的指数：前 10 级走 1.7（前期标定不动），之后走 1.35（后段要能真的爬到）。
## 三个成本函数共用这一份，免得某一条线偷偷用回全段 1.7。
static func _camp_pow(camp_level: int) -> float:
	var steps := maxi(0, camp_level - 1)
	var head := mini(steps, CAMP_UPGRADE_KNEE)
	return pow(CAMP_UPGRADE_RATE, head) * pow(CAMP_UPGRADE_RATE_LATE, maxi(0, steps - CAMP_UPGRADE_KNEE))


static func camp_upgrade_iron(camp_level: int) -> int:
	return maxi(1, _scaled(CAMP_UPGRADE_IRON * _camp_pow(camp_level)))


## 营火天花板：通关几个区域就能扩到第几级。
## 关卡进度是营火的前置，所以"躺着刷钱把营火推满"这条路被堵住了。
static func camp_cap(cleared_regions: int) -> int:
	return CAMP_CAP_BASE + CAMP_CAP_STEP * maxi(0, cleared_regions)


## ── 队伍费用 ────────────────────────────────────────────────────────────────
## 只卡人数的话，最优解永远是"带最强的四个"；加上费用之后高天赋成员更贵，
## 编队才需要取舍。费用 = 职业基础 + 天赋档位加成（取三项里最高的一档）。
const HERO_COST := {"knight": 4, "ranger": 3, "cleric": 3, "mage": 4, "rogue": 3, "warden": 5}
const TALENT_COST_BONUS := {"weak": 0, "plain": 0, "good": 1, "great": 2, "peerless": 3}
## 营火 Lv.1 的编队预算。**必须是 9**：开局那两人是掷出来的，
## 最贵的一组是"统领 5 + 法师 4"= 9（营火 Lv.1 只有偏弱/普通两档天赋，不加工本费）。
## 定成 8 的时候，掷出这一组会让开局队伍超预算 —— 界面显示"费用 9/8"，
## 而读档时 restore_state 会按预算裁编队，直接把第二个人踢出队伍。
const COST_BUDGET_BASE := 9
const COST_BUDGET_STEP := 1


static func party_budget(camp_level: int) -> int:
	return COST_BUDGET_BASE + COST_BUDGET_STEP * maxi(0, camp_level - 1)


static func member_cost(member: Dictionary) -> int:
	var base := int(HERO_COST.get(archetype_of_member(member), 3))
	var talent: Dictionary = member.get("talent", {})
	var bonus := 0
	for key in TALENT_KEYS:
		bonus = maxi(bonus, int(TALENT_COST_BONUS.get(talent_tier_id(float(talent.get(key, 1.0))), 0)))
	return base + bonus


## ── 关卡进度、追随者与区域决斗 ───────────────────────────────────────────────
## 一个区域 5 关：1~4 关是可无限刷的挑战关卡，第 5 关是只有一档奖励的区域决斗。
## 进度按胜场累积（可重复刷同一关），决斗另需追随者门槛；
## 追随者只在**首次通关**某关时累积，所以"往回刷早关"刷不出决斗。
const STAGES_PER_REGION := 5
const DUEL_STAGE := 5
const PROGRESS_FULL := 4
const DUEL_FOLLOWERS := 3
## 区域决斗首通的那一枚秘银。秘银是突破/觉醒的唯一货币（星台 12 小时 1 枚、上限 3 枚），
## 所以这一枚约等于 12 小时的挂机产出，是真正有分量的首通大奖。
const DUEL_METALS := 1
## 重复刷同一关只给这个折扣档。它是**两条挂机线在奖励结构上的分界**：
## 营地挂机稳定全额，关卡线首通有大奖、重复刷要打折，所以往前推才是划算的。
static var REPEAT_RATE := 0.55

## 关卡名按序号取，不按区域取：同一序号在三个区域里是同一类地形，
## 只是敌人换皮、数值按区域系数抬。这样以后加区域不用再想一遍命名。
const STAGE_NAMES := ["外围巡哨", "纵深推进", "补给截断", "前锋营寨", "区域决斗"]


## 关卡在存档里的唯一标识。自动战斗与远征共用同一套 id，
## 所以"这一关通过了没有"不会出现两份互相打架的记录。
static func stage_id(region: int, stage: int) -> String:
	return "r%d_s%d" % [maxi(0, region) + 1, maxi(1, stage)]


## 关卡奖励的**唯一口径**：自动战斗与远征都从这里取，
## 不会出现"打同一关、两条线给不同的钱"。
## 挑战关卡 = 区域基准 × (1 + 0.25 × (序号-1))；区域决斗 = 再多三倍并附一枚秘银（只有首通发）。
## 木材始终是金币的一半 —— 营火成本也是 2:1，两条资源线同一比例，谁都不会单独卡住。
static func stage_reward(region: int, stage: int) -> Dictionary:
	var base: Dictionary = REGIONS[clampi(region, 0, REGIONS.size() - 1)]
	var step := maxi(1, stage)
	var scale := 1.0 + 0.25 * float(step - 1)
	var gold := int(round(float(base.gold) * scale))
	var wood := int(round(float(base.wood) * scale))
	var metals := 0
	if stage >= DUEL_STAGE:
		gold *= 3
		wood *= 3
		metals = DUEL_METALS
	return {"gold": gold, "wood": wood, "metals": metals}


## 首通 / 重复刷的实际到手额。first_clear 由存档里的「已通关」列表决定。
static func stage_payout(region: int, stage: int, first_clear: bool) -> Dictionary:
	var full := stage_reward(region, stage)
	if first_clear:
		return {"gold": int(full.gold), "wood": int(full.wood), "metals": int(full.metals)}
	return {"gold": int(floor(float(full.gold) * REPEAT_RATE)),
		"wood": int(floor(float(full.wood) * REPEAT_RATE)), "metals": 0}


## 招募价：底数 30（乘 PRICE_SCALE 后是 150），每多一人 +20（×5 = +100）。
## 第一个额外成员（第 4 人）150 金币 ≈ 25 分钟的营地收入，但它是"职业线 +1"，
## 后面的每个都是独立材料线，所以涨幅按人数而不是按营火。
static var RECRUIT_BASE := 30
static var RECRUIT_STEP := 20


static func recruit_cost(roster_size: int) -> int:
	return _scaled(RECRUIT_BASE + maxi(0, roster_size - 3) * RECRUIT_STEP)


## 天赋：体质（生命）/ 力量（伤害）/ 敏捷（攻速）三个**互相独立**的倍率，
## 招募时随人定下，之后终身有效——它是乘在成长曲线之上的常数，
## 所以 Lv.20 的那个人依旧比同级的另一个多那 12%。
##
## 档位不是等概率（见 TALENT_TIERS）：偏弱与普通占多数，出众以上是长期的小概率惊喜。
const TALENT_KEYS := ["hp", "atk", "spd"]
const TALENT_LABELS := {"hp": "体质", "atk": "力量", "spd": "敏捷"}
## 天赋改成**离散档位**：每档一个固定倍率，档内不再随机。
## 这样界面能直接说"这是出众档"，玩家读得懂；连续倍率只能显示成一个小数。
##
## `camp` 是该档位进入候选池所需的最低营火等级——营火不够时高档位根本抽不到。
## 这条把"抽到更好的天赋"变成"先把营火推上去"，和区域进度接成一条链。
const TALENT_TIERS := [
	{"id": "weak", "name": "偏弱", "mult": 0.97, "weight": 40.0, "camp": 1},
	{"id": "plain", "name": "普通", "mult": 1.00, "weight": 34.0, "camp": 1},
	{"id": "good", "name": "良好", "mult": 1.05, "weight": 18.0, "camp": 3},
	{"id": "great", "name": "出众", "mult": 1.12, "weight": 6.0, "camp": 6},
	{"id": "peerless", "name": "绝世", "mult": 1.18, "weight": 2.0, "camp": 10},
]
## 每日免费刷一次人选；再想刷就付这个价。常量直接写死乘好的值（PRICE_SCALE=5）。
const TALENT_REFRESH_COST := 100
const TALENT_FREE_PERIOD := 86400
## 刷整批新人比刷一个人贵一档：一次换掉大厅里所有还没入队的人的名字与天赋。
## 所以不能按单人的价收。每日免费额度是共用的（talent_free_at 只有一份）。
const LOBBY_REFRESH_COST := 300


## 新开一局用的随机种子。0 是保留值（=不随机），所以这里必须避开 0。
static func new_run_seed() -> int:
	var stamp := int(Time.get_unix_time_from_system() * 1000.0)
	var jitter := int(Time.get_ticks_usec() & 0xFFFF)
	return absi((stamp + jitter) & 0x7FFFFFFF) + 1


## 天赋是「随人」的：同一个人每次重开世界都会roll出同一组，
## 靠 hero_id + 第几次刷新 做一个稳定的 64 位散列当种子。
## 这样存档里只要记 attempt，天赋本身可以随时重算，也不会因为 RNG 状态漂移。
static func talent_seed(hero_id: String, attempt: int) -> int:
	var value := 1469598103934665603
	for i in hero_id.length():
		value = (value ^ hero_id.unicode_at(i)) * 1099511628211
		value = value & 0x7FFFFFFFFFFFFFFF
	return (value ^ ((attempt + 1) * 2654435761)) & 0x7FFFFFFFFFFFFFFF


## 当前营火等级能抽到的档位池。营火不够时高档位不在池子里——这是"高天赋要等营火"的落点。
static func talent_pool(camp_level: int) -> Array:
	var pool: Array = []
	for tier in TALENT_TIERS:
		if int(tier.camp) <= maxi(1, camp_level):
			pool.append(tier)
	if pool.is_empty():
		pool.append(TALENT_TIERS[0])
	return pool


## 按档位池抽三个倍率。camp_level 决定"能抽到多高"，
## 但结果一旦写进存档就不再随营火变化——想借营火上分只能主动刷新。
static func roll_talent(hero_id: String, attempt: int, camp_level := 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = talent_seed(hero_id, attempt)
	var pool := talent_pool(camp_level)
	var talent := {}
	for key in TALENT_KEYS:
		talent[key] = float(_sample_tier(rng, pool).mult)
	# 保底：三项都落在偏弱档时会让人觉得"这个角色废了"，
	# 随机把其中一项抬到普通档——不改上限，只去掉体感最差的结果。
	var best := 0.0
	for key in TALENT_KEYS:
		best = maxf(best, float(talent[key]))
	if best <= float(TALENT_TIERS[0].mult) + 0.001:
		var pick: String = TALENT_KEYS[rng.randi_range(0, TALENT_KEYS.size() - 1)]
		talent[pick] = float(TALENT_TIERS[1].mult)
	return talent


## 按权重选一个档位。
static func _sample_tier(rng: RandomNumberGenerator, pool: Array) -> Dictionary:
	var total := 0.0
	for tier in pool:
		total += float(tier.weight)
	var roll := rng.randf() * total
	for tier in pool:
		var weight := float(tier.weight)
		if roll > weight:
			roll -= weight
			continue
		return tier
	return pool[pool.size() - 1]


## 倍率 → 档位。给界面显示"这是出众档"用，也和费用挂钩（越高越贵）。
static func talent_tier_of(value: float) -> Dictionary:
	var best: Dictionary = TALENT_TIERS[0]
	var best_gap := 99.0
	for tier in TALENT_TIERS:
		var gap: float = absf(float(tier.mult) - value)
		if gap < best_gap:
			best_gap = gap
			best = tier
	return best


## 某一项的档位名，给界面用。
static func talent_tier(value: float) -> String:
	return String(talent_tier_of(value).name)


static func talent_tier_id(value: float) -> String:
	return String(talent_tier_of(value).id)


## 营火能抽到的最高档（界面用来提示"再升几级能抽到出众"）。
static func next_talent_gate(camp_level: int) -> Dictionary:
	for tier in TALENT_TIERS:
		if int(tier.camp) > maxi(1, camp_level):
			return {"name": String(tier.name), "camp": int(tier.camp)}
	return {}


static func camp_gold(camp_level: int) -> int:
	return maxi(1, int(ceil(camp_level * CAMP_GOLD_PER_LEVEL)))


static func camp_wood(camp_level: int) -> int:
	return maxi(1, int(ceil(camp_level * CAMP_WOOD_PER_LEVEL)))


static func camp_upgrade_gold(camp_level: int) -> int:
	return _scaled(CAMP_UPGRADE_GOLD * _camp_pow(camp_level))


## 木材跟着金币走（恒为一半），但**自己也要过一遍取整**。
## 直接用"金币的一半"会冒出不合规的数：13,500 的一半是 6,750（末位 7，最高位 6 要求偶数），
## 165 的一半是 82.5。所以先按金币算比例，再走 `price()`，允许两边差个一两趴 ——
## "木材只是金币的影子、不会单独卡人"这个设计意图还在，但价格先得整齐。
static func camp_upgrade_wood(camp_level: int) -> int:
	var ratio := CAMP_UPGRADE_WOOD / CAMP_UPGRADE_GOLD
	return maxi(1, price(int(round(float(camp_upgrade_gold(camp_level)) * ratio))))
