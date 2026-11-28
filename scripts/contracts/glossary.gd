@tool
extends RefCounted
## 全游戏统一术语词典（唯一真相源，纯静态契约，零视图依赖、零磁盘 I/O）。
##
## 命名原则：和风雅称、易懂、字数少（资材/职业/双队/情谊统一 2 字为主，场所全称 ≤ 5 字、短称 2 字）。
## 权威规范文档：docs/GLOSSARY.md；防漂移静态检查：python3 tools/check_glossary.py --docs。
##
## 【维护铁律（所有开发者与 AI Agent 必读）】
## 凡新增或修改任意游戏正式术语，必须同步完成三处更新：
##   1. 在本文件登记正式名，并将被替换的旧称谓加入 RETIRED_TERMS（同步维护 validate_self()）；
##   2. 同步更新权威文档 docs/GLOSSARY.md 及对应业务文档（通俗说明文案同步收口至 copy_catalog.gd）；
##   3. 提交或同步前必须通过 `python3 tools/check_glossary.py --docs` 与 `tests/test_runner.gd`。
## 禁止在业务模型或视图脚本中硬编码重复词表或私自改名。

const Spacing = preload("res://scripts/contracts/copy_spacing.gd")

const GAME_TITLE := "远征旅团"

## ── 1. 八大资材（统一 2 字，按展示顺序排列）──────────────────────────────────
const RESOURCE_ORDER: Array[String] = [
	"gold",
	"wood",
	"iron",
	"hide",
	"dust",
	"ash",
	"amber",
	"metals",
]

const MATERIAL_ORDER: Array[String] = [
	"wood",
	"iron",
	"hide",
	"dust",
	"ash",
	"amber",
]

const RESOURCES := {
	"gold": "金币",
	"wood": "木材",
	"iron": "铁锭",
	"hide": "兽皮",
	"dust": "星尘",
	"ash": "灵灰",
	"amber": "琥珀",
	"metals": "秘银",
}

## ── 2. 六大可玩职业（零重名和风 2 字，与 docs/animation/sprite/sprite_list.xlsx 同步）──
const JOB_ORDER: Array[String] = [
	"knight",
	"ranger",
	"cleric",
	"mage",
	"rogue",
	"warden",
]

const JOBS := {
	"knight": "重卫",
	"ranger": "弓侍",
	"cleric": "祈师",
	"mage": "术师",
	"rogue": "暗忍",
	"warden": "统帅",
}

const JOB_MATERIALS := {
	"knight": "iron",
	"ranger": "wood",
	"cleric": "ash",
	"mage": "dust",
	"rogue": "hide",
	"warden": "amber",
}

## ── 3. 管理页面与营地场所（全称雅致 ≤ 5 字，短称/牌匾 2–3 字）─────────────────
const PAGE_ORDER: Array[String] = [
	"expedition",
	"roster",
	"camp",
	"pvp",
	"settings",
	"achievements",
	"almanac",
	"codex",
	"forge",
	"bag",
	"shop",
]

const PAGE_SHORT := {
	"expedition": "远征",
	"roster": "居所",
	"camp": "本阵",
	"pvp": "演武",
	"settings": "设置",
	"achievements": "功绩",
	"almanac": "历书",
	"codex": "图鉴",
	"forge": "兵装",
	"bag": "行囊",
	"shop": "万屋",
}

const PAGE_FULL := {
	"expedition": "远征",
	"roster": "居所",
	"camp": "本阵",
	"pvp": "演武道场",
	"settings": "案头书斋",
	"achievements": "功绩阁",
	"almanac": "历书",
	"codex": "异闻博物帖",
	"forge": "锻造坊",
	"bag": "行囊",
	"shop": "商铺",
}

const FACILITY_PLAQUES := {
	"roster": "居所",
	"forge": "兵装",
	"camp": "本阵",
	"achievements": "功绩阁",
	"pvp": "演武道场",
	"shop": "万屋",
}

## 本阵室内子厅（关键处留和风特色「本阵 / 茶亭 / 万屋」，去生僻词）
const CAMP_HALLS_FULL := {
	"expansion": "主殿",
	"store": "库房",
	"visitors": "招贤馆",
	"neighbors": "茶亭",
	"shop": "万屋",
}

const CAMP_HALLS_SHORT := {
	"expansion": "主殿",
	"store": "库房",
	"visitors": "招贤",
	"neighbors": "茶亭",
	"shop": "万屋",
}

## NPC 作息场所 ID 对应玩家可见的正式页面或厅名。
const CAMP_VENUE_NAMES := {
	"courtyard": PAGE_FULL["camp"] + "庭院",
	"storehouse": CAMP_HALLS_FULL["store"],
	"teahouse": CAMP_HALLS_FULL["visitors"],
	"residence": PAGE_FULL["roster"],
	"dojo": PAGE_FULL["pvp"],
	"shrine": PAGE_FULL["achievements"],
	"veranda": CAMP_HALLS_FULL["neighbors"],
	"forge": PAGE_FULL["forge"],
	"shop": PAGE_FULL["shop"],
}

## 兵装锻坊四工位 & 万屋四工位
const FORGE_STATIONS := {
	"smelt": "熔炉",
	"inscriptions": "刀铭",
	"doctrines": "技艺",
	"oils": "药油",
}

const SHOP_STATIONS := {
	"daily": "特惠",
	"staples": "百货",
	"sell": "寄售",
	"caravan": "行商",
}

## 聚落与核心实体名
const SETTLEMENT_NAME := "营地"
const CAMPFIRE_NAME := "营火"
const GUILD_NAME := "旅团"
const ROSTER_BOOK_NAME := "花名册"

## ── 4. 双队并行编制（统一 2 字和风）──────────────────────────────────────────
const TEAM_NAMES: Array[String] = ["甲队", "乙队"]
const RESERVE_LABEL := "备战"
const RESERVE_SEAT := "备战席"

## ── 5. 邻里情谊六阶（统一称「情谊」，Lv.0–Lv.5）───────────────────────────────
const BOND_LABEL := "情谊"
const BOND_TITLES: Array[String] = ["初见", "初识", "熟络", "知交", "莫逆", "挚友"]

## ── 6. 天赋五档与属性名 ──────────────────────────────────────────────────────
const TALENT_TIERS := {
	"weak": "偏弱",
	"plain": "普通",
	"good": "良好",
	"great": "出众",
	"peerless": "绝世",
}

const STATS := {
	"hp": "生命",
	"atk": "攻击",
	"def": "护甲",
	"spd": "攻速",
	"range": "射程",
	"cost": "费用",
}

## ── 7. 统一操作动词（按钮短文案，单动词 ≤ 4 字）───────────────────────────────
const VERBS := {
	"train": "修习",
	"enhance": "强化",
	"breakthrough": "突破",
	"spec": "专精",
	"awaken": "觉醒",
	"reroll": "洗练",
	"recruit": "招募",
	"deploy": "出征",
	"retry": "再战",
	"retreat": "撤退",
	"claim": "领取",
	"smelt": "转料",
	"inscribe": "铭刻",
	"refine": "精锻",
	"salvage": "熔毁",
	"research": "研习",
	"brew": "熬制",
	"apply_oil": "涂抹",
	"buy": "购入",
	"sell": "寄售",
	"use": "使用",
}

## ── 8. 行囊 / 万屋物品与锻坊正式名（单真相源：物品统一 4 字，刀铭统一 3 字）────
static var ITEMS: Dictionary = preload("res://data/copy/item_names.json").data

# 刀铭配方基础名。实体刀铭名称由 CopyFormat.inscription_name() 加上阶数。
const INSCRIPTIONS := {
	"ironwall": "不动铭",
	"gale": "疾风铭",
	"farshot": "穿云铭",
	"ember": "炎纹铭",
	"poise": "迅斩铭",
	"vow": "护心铭",
}

const OILS := {
	"whetstone": "磨刀油",
	"ironwax": "护甲蜡",
	"windbalm": "疾行膏",
	"vermilion": "破阵油",
}

const DOCTRINES := {
	"tempering": "装备强化",
	"smelting": "熔炉提纯",
	"engraving": "刀铭工艺",
	"provisions": "药油调制",
}

## ── 9. 36 件挚友信物正式名（全 4 字和风雅称，零资材撞词）──────────────────────
const KEEPSAKES := {
	"ks_innkeeper_osuzu": "黄杨算盘",
	"ks_blacksmith_genzo": "红炉铁印",
	"ks_storyteller_soan": "评书折扇",
	"ks_shrine_kaede": "神乐巫铃",
	"ks_child_komame": "彩纸风车",
	"ks_watchman_tetsuzo": "巡夜铜灯",
	"ks_pet_mikan": "招财猫铃",
	"ks_pet_kohaku": "编绳犬圈",
	"ks_tea_maiden_hotaru": "樱花茶簪",
	"ks_monk_genkai": "古檀禅珠",
	"ks_herbalist_chizuru": "百草香囊",
	"ks_drummer_raizo": "演武太鼓",
	"ks_carpenter_tatsukichi": "栋梁墨斗",
	"ks_child_koume": "金箔纸鹤",
	"ks_steward_kurobe": "黄铜仓钥",
	"ks_well_goro": "青竹水瓢",
	"ks_neighbor_oharu": "蓝染织巾",
	"ks_tea_elder_moku": "窑变茶碗",
	"ks_story_child_kanta": "绘卷木剑",
	"ks_forge_hand_shinta": "赤铜原矿",
	"ks_sparrer_kenji": "白布缠带",
	"ks_snow_worker_yohei": "老杉炭夹",
	"ks_snow_child_yuki": "琉璃雪兔",
	"ks_leaf_woman_akine": "红枫书签",
	"ks_taiko_master_jin": "桧木鼓槌",
	"ks_herb_grandma_sae": "银杏药罐",
	"ks_bellows_boy_toru": "铜嘴火折",
	"ks_arena_kid_ryota": "道场小旗",
	"ks_market_woman_kayo": "行商砝码",
	"ks_guard_toranosuke": "城门腰札",
	"ks_lantern_ayane": "朱漆灯坠",
	"ks_arena_master_gan": "磐石功印",
	"ks_wandering_monk_ku": "星纹锡杖",
	"ks_banner_man_kage": "织金旗穗",
	"ks_noble_lady_fuji": "紫藤香盒",
	"ks_festival_child_maru": "金鱼面具",
}

## ── 10. 36 位营地邻里正式姓名与头衔（姓名全局唯一、头衔统一 4 字）──────────────
const NPC_NAMES := {
	"innkeeper_osuzu": "阿铃",
	"blacksmith_genzo": "源藏",
	"storyteller_soan": "宗安翁",
	"shrine_kaede": "枫",
	"child_komame": "小豆",
	"watchman_tetsuzo": "铁造",
	"pet_mikan": "蜜柑",
	"pet_kohaku": "小珀",
	"tea_maiden_hotaru": "萤",
	"monk_genkai": "玄海",
	"herbalist_chizuru": "千鹤",
	"drummer_raizo": "雷藏",
	"carpenter_tatsukichi": "辰吉",
	"child_koume": "小梅",
	"steward_kurobe": "九郎兵卫",
	"well_goro": "五郎",
	"neighbor_oharu": "阿春",
	"tea_elder_moku": "茂久翁",
	"story_child_kanta": "勘太",
	"forge_hand_shinta": "新太",
	"sparrer_kenji": "健司",
	"snow_worker_yohei": "与平",
	"snow_child_yuki": "阿雪",
	"leaf_woman_akine": "秋音",
	"taiko_master_jin": "仁助",
	"herb_grandma_sae": "佐江婆",
	"bellows_boy_toru": "彻",
	"arena_kid_ryota": "良太",
	"market_woman_kayo": "加代",
	"guard_toranosuke": "虎之助",
	"lantern_ayane": "绫音",
	"arena_master_gan": "岩翁",
	"wandering_monk_ku": "空海师",
	"banner_man_kage": "景胜",
	"noble_lady_fuji": "藤夫人",
	"festival_child_maru": "小丸",
}

const NPC_TITLES := {
	"innkeeper_osuzu": "万屋女将",
	"blacksmith_genzo": "炉火铁匠",
	"storyteller_soan": "说书长者",
	"shrine_kaede": "守阁巫女",
	"child_komame": "风车童子",
	"watchman_tetsuzo": "巡夜更夫",
	"pet_mikan": "檐下橘猫",
	"pet_kohaku": "庭院柴犬",
	"tea_maiden_hotaru": "茶屋花娘",
	"monk_genkai": "云游行僧",
	"herbalist_chizuru": "町街药师",
	"drummer_raizo": "演武鼓手",
	"carpenter_tatsukichi": "本阵栋梁",
	"child_koume": "捕萤童女",
	"steward_kurobe": "本阵管事",
	"well_goro": "汲水伙计",
	"neighbor_oharu": "织布邻妇",
	"tea_elder_moku": "长椅茶客",
	"story_child_kanta": "听书小童",
	"forge_hand_shinta": "运矿学徒",
	"sparrer_kenji": "演武剑手",
	"snow_worker_yohei": "铲雪壮工",
	"snow_child_yuki": "堆雪童子",
	"leaf_woman_akine": "扫叶清妇",
	"taiko_master_jin": "擂鼓师兄",
	"herb_grandma_sae": "晒药采娘",
	"bellows_boy_toru": "司炉学童",
	"arena_kid_ryota": "演武学童",
	"market_woman_kayo": "市集货娘",
	"guard_toranosuke": "本阵门卫",
	"lantern_ayane": "提灯巫女",
	"arena_master_gan": "道场宗师",
	"wandering_monk_ku": "苦行禅师",
	"banner_man_kage": "掌旗武士",
	"noble_lady_fuji": "雅席贵妇",
	"festival_child_maru": "祭典欢童",
}

## ── 11. 十大远征地域正式名（统一 2 字和风）────────────────────────────────────
const REGIONS: Array[String] = [
	"风林", "秋原", "古迹", "苇泽", "菌窟",
	"晶洞", "霜林", "雪岭", "岩谷", "古垒",
]

## ── 12. 淘汰漂移词映射（供静态检查脚本与单测共享，严禁回流至界面文案）─────────
const RETIRED_TERMS := {
	"晶尘": "星尘",
	"圣灰": "灵灰",
	"琥珀脂": "琥珀",
	"铁卫": "重卫",
	"神射手": "弓侍",
	"圣骑": "祈师",
	"圣职": "祈师",
	"统领": "统帅",
	"守望": "统帅",
	"竞技场": "演武道场",
	"兵装炉坊": "兵装锻坊",
	"兵装工坊": "兵装锻坊",
	"兵装二炉": "兵装锻坊",
	"成就册": "功绩阁",
	"功绩绘马阁": "功绩阁",
	"背包": "行囊",
	"一队": "甲队",
	"二队": "乙队",
	"营地挚友": "挚友",
	"契友": "挚友",
	"好感": "情谊",
	"旅店女将": "万屋女将",
	"万屋掌柜": "万屋女将",
	"演武小迷弟": "演武学童",
	"琥珀算盘": "黄杨算盘",
	"编绳小狗项圈": "编绳犬圈",
	"绘本勇者木剑": "绘卷木剑",
	"道场涂鸦战旗": "道场小旗",
	"宇治煎茶匣": "宇治茶匣",
	"京果子礼盒": "京果礼盒",
	"名匠砥石匣": "名匠砥石",
	"樱吹雪团扇": "樱雪团扇",
	"烤热蜜柑": "烤热蜜橘",
	"风语林地": "风林",
	"普请": "扩建",
	"土藏库房": "库房",
	"土蔵库房": "库房",
	"招贤茶寮": "招贤馆",
	"町街茶亭": "茶亭",
	"邻里茶话": "茶亭",
	"万屋货摊": "万屋",
	"日替": "特惠",
	"回收典当": "寄售",
	"本境已筑成": "当前上限已满",
	"群贤皆已归帐": "暂无可招募成员",
	"入帐产出": "产出",
	"注连绳": "祈福绳",
	"短册": "祈福签",
	"蹲踞": "石水钵",
	"暖廊": "茶亭",
	"岁时礼仪": "节庆祈福",
	"萍水相逢": "初见",
	"现貌": "当前",
	"领受挚友信物": "领信物",
	"请送行符": "领御守",
	"强行叫醒": "叫醒",
	"心意已达": "今日已赠",
	"煮茶邀众": "围炉煮茶",
	"油膏": "药油",
	"军械研造": "工坊技艺",
	"断流铭": "迅斩铭",
	"磨刀火油": "磨刀油",
	"玄甲封蜡": "护甲蜡",
	"疾行风膏": "疾行膏",
	"破阵朱砂": "破阵油",
	"百炼淬火": "装备强化",
	"精炉提纯": "熔炉提纯",
	"名匠铭艺": "刀铭工艺",
	"战备司库": "药油调制",
}


## Resolves explicit references before any caller fills positional or named parameters.
static var _term_pattern := RegEx.create_from_string("\\[\\[term:([A-Z_]+)(?:/([a-zA-Z0-9_]+))?\\]\\]")
static var _term_sources := {
	"RESOURCES": RESOURCES, "JOBS": JOBS, "PAGE_SHORT": PAGE_SHORT, "PAGE_FULL": PAGE_FULL,
	"FACILITY_PLAQUES": FACILITY_PLAQUES, "CAMP_HALLS_FULL": CAMP_HALLS_FULL,
	"CAMP_HALLS_SHORT": CAMP_HALLS_SHORT, "CAMP_VENUE_NAMES": CAMP_VENUE_NAMES,
	"FORGE_STATIONS": FORGE_STATIONS, "SHOP_STATIONS": SHOP_STATIONS,
	"TALENT_TIERS": TALENT_TIERS, "STATS": STATS, "VERBS": VERBS,
	"ITEMS": ITEMS, "INSCRIPTIONS": INSCRIPTIONS, "OILS": OILS, "DOCTRINES": DOCTRINES,
	"KEEPSAKES": KEEPSAKES, "NPC_NAMES": NPC_NAMES, "NPC_TITLES": NPC_TITLES,
	"GAME_TITLE": GAME_TITLE, "SETTLEMENT_NAME": SETTLEMENT_NAME, "CAMPFIRE_NAME": CAMPFIRE_NAME,
	"GUILD_NAME": GUILD_NAME, "ROSTER_BOOK_NAME": ROSTER_BOOK_NAME, "RESERVE_LABEL": RESERVE_LABEL,
	"RESERVE_SEAT": RESERVE_SEAT, "BOND_LABEL": BOND_LABEL, "TEAM_NAMES": TEAM_NAMES,
	"BOND_TITLES": BOND_TITLES, "REGIONS": REGIONS,
}


const COPY_ICON_PATTERN := "\\[\\[icon:([a-z0-9_]+)\\]\\]"
static var _icon_pattern := RegEx.create_from_string(COPY_ICON_PATTERN)


static var RESOURCE_NOTES: Dictionary = resolve_copy_data(preload("res://data/copy/resource_notes.json").data)

static var RESOURCE_SHORT_TIPS: Dictionary = resolve_copy_data(preload("res://data/copy/resource_tooltips.json").data)



static func resolve_copy(text: String, keep_icons := false) -> String:
	var resolved := Spacing.replace_legacy(_resolve_copy_terms(text))
	if not keep_icons and resolved.contains("[[icon:"):
		for token in _icon_pattern.search_all(resolved):
			var id := token.get_string(1)
			if RESOURCES.has(id):
				resolved = resolved.replace(token.get_string(), String(RESOURCES[id]))
	return resolved


static func _resolve_copy_terms(text: String) -> String:
	if not text.contains("[[term:"):
		return text
	var output := ""
	var index := 0
	for reference in _term_pattern.search_all(text):
		var key := reference.get_string(2)
		var source: Variant = _term_sources.get(reference.get_string(1))
		var value: Variant = null
		if source is Dictionary:
			value = source.get(key)
		elif source is Array and key.is_valid_int() and key == str(key.to_int()) and key.to_int() < source.size():
			value = source[key.to_int()]
		elif source is String and key.is_empty():
			value = source
		output += text.substr(index, reference.get_start() - index)
		if value == null:
			push_error("Unknown copy term " + reference.get_string())
		output += reference.get_string() if value == null else String(value)
		index = reference.get_end()
	return output + text.substr(index)


static func resolve_copy_data(data: Variant) -> Variant:
	if data is String:
		return resolve_copy(data)
	if data is Dictionary:
		var resolved := {}
		for key in data:
			resolved[key] = resolve_copy_data(data[key])
		return resolved
	if data is Array:
		return data.map(resolve_copy_data)
	return data


static func is_known_resource(id: String) -> bool:
	return RESOURCES.has(id)


static func resource_name(id: String) -> String:
	return String(RESOURCES.get(id, id))


static func resource_note(id: String) -> String:
	return String(RESOURCE_NOTES.get(id, ""))


static func resource_tip(id: String) -> String:
	return String(RESOURCE_SHORT_TIPS.get(id, resource_name(id)))


## 供 ResourceText 内联图标匹配使用的正则：排除「琥珀根付」「琥珀石像」「琥珀清酒」与旧称「柴犬琥珀」误匹配。
static func resource_regex_pattern() -> String:
	return "(?<!柴犬)(金币|木材|铁锭|兽皮|星尘|灵灰|琥珀|秘银)(?!根付|石像|清酒)"


static func is_known_job(id: String) -> bool:
	return JOBS.has(id)


static func job_name(id: String) -> String:
	return String(JOBS.get(id, id))


static func job_material(id: String) -> String:
	return String(JOB_MATERIALS.get(id, ""))


static func page_short(key: String) -> String:
	return String(PAGE_SHORT.get(key, key))


static func page_full(key: String) -> String:
	return String(PAGE_FULL.get(key, page_short(key)))


static func page_names_map() -> Dictionary:
	return PAGE_SHORT.duplicate()


static func window_title(page_key: String) -> String:
	var label := page_full(page_key)
	if label.is_empty():
		return GAME_TITLE
	return Spacing.join_parts([GAME_TITLE, label])


static func facility_plaque(key: String) -> String:
	return String(FACILITY_PLAQUES.get(key, page_short(key)))


static func camp_hall_name(room_key: String, short := false) -> String:
	if short:
		return String(CAMP_HALLS_SHORT.get(room_key, room_key))
	return String(CAMP_HALLS_FULL.get(room_key, room_key))


static func camp_venue_name(venue_id: String) -> String:
	return String(CAMP_VENUE_NAMES.get(venue_id, "营地"))


static func forge_station_name(station_key: String) -> String:
	return String(FORGE_STATIONS.get(station_key, station_key))


static func shop_station_name(station_key: String) -> String:
	return String(SHOP_STATIONS.get(station_key, station_key))


static func team_name(index: int) -> String:
	if index >= 0 and index < TEAM_NAMES.size():
		return TEAM_NAMES[index]
	return "第 %d 队" % (index + 1)


static func team_lineup_caption(index: int) -> String:
	return "%s出阵" % team_name(index)


static func team_member_taken_reason(index: int) -> String:
	return "该成员已在%s" % team_name(index)


static func team_stage_busy_reason(index: int) -> String:
	return "%s正在此关交战" % team_name(index)


static func bond_title(level: int) -> String:
	return BOND_TITLES[clampi(level, 0, BOND_TITLES.size() - 1)]


static func talent_tier_name(tier_id: String) -> String:
	return String(TALENT_TIERS.get(tier_id, tier_id))


static func stat_name(stat_id: String) -> String:
	return String(STATS.get(stat_id, stat_id))


static func verb(action_key: String) -> String:
	return String(VERBS.get(action_key, action_key))


static func item_name(item_id: String) -> String:
	return String(ITEMS.get(item_id, item_id))


static func inscription_name(kind_id: String) -> String:
	return String(INSCRIPTIONS.get(kind_id, kind_id))


static func oil_name(oil_id: String) -> String:
	return String(OILS.get(oil_id, oil_id))


static func doctrine_name(doc_id: String) -> String:
	return String(DOCTRINES.get(doc_id, doc_id))


static func keepsake_name(ks_id: String) -> String:
	return String(KEEPSAKES.get(ks_id, ks_id))


static func npc_name(npc_id: String) -> String:
	return String(NPC_NAMES.get(npc_id, npc_id))


static func npc_title(npc_id: String) -> String:
	return String(NPC_TITLES.get(npc_id, ""))


static func npc_display(npc_id: String) -> String:
	var n := npc_name(npc_id)
	var t := npc_title(npc_id)
	return Spacing.join_parts([n, t]) if not t.is_empty() else n


static func region_name(index: int) -> String:
	if index >= 0 and index < REGIONS.size():
		return REGIONS[index]
	return "第 %d 域" % (index + 1)


## 契约自检：确保词典完整、无空值、无重名且正式词不落入淘汰词清单。
static func validate_self() -> Array[String]:
	var errors: Array[String] = []
	for rid in RESOURCE_ORDER:
		if not RESOURCES.has(rid) or String(RESOURCES[rid]).is_empty():
			errors.append("missing resource term: " + rid)
		if not RESOURCE_NOTES.has(rid) or not RESOURCE_SHORT_TIPS.has(rid):
			errors.append("missing resource note/tip: " + rid)
	for jid in JOB_ORDER:
		if not JOBS.has(jid) or String(JOBS[jid]).is_empty():
			errors.append("missing job term: " + jid)
		if not RESOURCES.has(String(JOB_MATERIALS.get(jid, ""))):
			errors.append("invalid job material mapping: " + jid)
	for pid in PAGE_ORDER:
		if not PAGE_SHORT.has(pid) or not PAGE_FULL.has(pid):
			errors.append("missing page term: " + pid)
	if TEAM_NAMES.size() < 2:
		errors.append("TEAM_NAMES must define at least 2 teams")
	if BOND_TITLES.size() != 6:
		errors.append("BOND_TITLES must define 6 tiers (Lv.0..Lv.5)")
	if REGIONS.size() != 10:
		errors.append("REGIONS must define 10 expedition regions")
	if ITEMS.is_empty():
		errors.append("ITEMS is empty")
	if KEEPSAKES.size() != 36:
		errors.append("KEEPSAKES must define 36 keepsakes")
	if NPC_NAMES.size() != 36 or NPC_TITLES.size() != 36:
		errors.append("NPC_NAMES and NPC_TITLES must define 36 camp neighbors")
	var res_set := {}
	for rv in RESOURCES.values():
		res_set[String(rv)] = true
	var seen_npc := {}
	for nid in NPC_NAMES:
		var nm := String(NPC_NAMES[nid])
		if nm.is_empty() or seen_npc.has(nm):
			errors.append("duplicate/empty NPC name: " + nm)
		seen_npc[nm] = true
		if res_set.has(nm):
			errors.append("NPC name collides with resource: " + nm)
		var nt := String(NPC_TITLES.get(nid, ""))
		if nt.length() != 4:
			errors.append("NPC title must be 4 chars: %s -> %s" % [nid, nt])
	var seen_item := {}
	for iid in ITEMS:
		var inm := String(ITEMS[iid])
		if inm.length() != 4 or seen_item.has(inm):
			errors.append("item name must be unique 4 chars: %s -> %s" % [iid, inm])
		seen_item[inm] = true
	var seen_ks := {}
	for kid in KEEPSAKES:
		var knm := String(KEEPSAKES[kid])
		if knm.length() != 4 or seen_ks.has(knm):
			errors.append("keepsake name must be unique 4 chars: %s -> %s" % [kid, knm])
		seen_ks[knm] = true
		for rv in res_set:
			if knm.contains(String(rv)):
				errors.append("keepsake name contains resource word '%s': %s" % [String(rv), knm])
	# Verify no canonical value collides with a retired term.
	var canonical_values: Array[String] = []
	for d in [RESOURCES, JOBS, PAGE_SHORT, PAGE_FULL, FACILITY_PLAQUES, CAMP_HALLS_FULL, CAMP_HALLS_SHORT, CAMP_VENUE_NAMES, FORGE_STATIONS, SHOP_STATIONS, TALENT_TIERS, STATS, VERBS, ITEMS, INSCRIPTIONS, OILS, DOCTRINES, KEEPSAKES, NPC_NAMES, NPC_TITLES]:
		for v in (d as Dictionary).values():
			canonical_values.append(String(v))
	for v in TEAM_NAMES:
		canonical_values.append(v)
	for v in BOND_TITLES:
		canonical_values.append(v)
	for v in REGIONS:
		canonical_values.append(v)
	for cv in canonical_values:
		if RETIRED_TERMS.has(cv):
			errors.append("canonical term collides with RETIRED_TERMS: " + cv)
	return errors
