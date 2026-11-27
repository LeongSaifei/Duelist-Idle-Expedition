extends RefCounted
## 行囊（背包）与万屋（商铺）纯数据与规则模型（无场景树依赖）。
## 1. 统一收纳全仓资产：8 种资材、锻坊实体刀铭、4 款战备药油，以及 3 大类 28 款实体物品
##    （消耗补给 / 邻里礼盒 / 风雅珍玩）。
## 2. 万屋商铺：固定常备货架 + 按营历日（journey_day）轮换的 4 格特惠摊（支持手摇招来新货）+ 寄售柜。
## 3. 复用万屋女将·阿铃（innkeeper_osuzu）情谊等级：每级购入 −3%（最高 −15%）、售出 +3%（最高 +15%）。
## 4. 严守经济边界：绝不售卖或回收秘银；全部商品购价严格高于最高加成售价（零套利）。

const Data = preload("res://scripts/models/game_data.gd")
const CampNpcs = preload("res://scripts/models/camp_npcs.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")
const ForgeWorkshop = preload("res://scripts/models/forge_workshop.gd")
const CalendarModel = preload("res://scripts/models/camp_calendar_model.gd")

const SEASON_NAMES := ["春", "夏", "秋", "冬"]

const PROPRIETOR_NPC_ID := "innkeeper_osuzu"
const BUY_DISCOUNT_PER_LEVEL := 0.03
const SELL_BONUS_PER_LEVEL := 0.03
const MAX_STACK := 999
const MAX_CHARM_WINS := 9
const MAX_TEMPER_STACK := 3
const MAX_DISPLAYED_CURIOS := 3
const DAILY_OFFER_COUNT := 4
const MAX_DAILY_RESTOCKS := 5
const RESTOCK_BASE_GOLD := 24
const FORTUNE_CHARM_WINS := 3
const FORTUNE_CHARM_BONUS := 0.35
const EDICT_CHARM_WINS := 3
const EDICT_EXTRA_MATS := 2
const DRUM_CHARM_WINS := 3
const SANDGLASS_SECONDS := 1800

## 10 款风雅珍玩的「床之间」雅室陈设加成（当季四时珍玩陈设效果翻倍）
const CURIO_DISPLAY_EFFECTS := {
	"celadon_censer": {"key": "bond_gain", "val": 0.04, "label": "邻里情谊 +4%", "theme": "炉香静气"},
	"makie_inro": {"key": "shop_sell_bonus", "val": 0.03, "label": "万屋回收 +3%", "theme": "金漆识货"},
	"brocade_tea_jar": {"key": "camp_prod", "val": 0.04, "label": "营地产出 +4%", "theme": "茶席生财"},
	"amber_netsuke": {"key": "curio_drop", "val": 0.08, "label": "珍玩掉率 +8%", "theme": "古珀引珍"},
	"ancient_mirror": {"key": "sandglass_bonus", "val": 0.08, "label": "沙漏/秋酿 +8%", "theme": "镜映星移"},
	"gold_leaf_fan": {"key": "shop_buy_disc", "val": 0.03, "label": "万屋购入 −3%", "theme": "金扇招客"},
	"sakura_branch_fan": {"key": "bond_gain", "val": 0.04, "label": "邻里情谊 +4%（春令翻倍）", "theme": "春樱雅赏", "season": 0},
	"firefly_lantern": {"key": "camp_prod", "val": 0.04, "label": "营地产出 +4%（夏令翻倍）", "theme": "夏萤栖庭", "season": 1},
	"maple_comb": {"key": "shop_sell_bonus", "val": 0.03, "label": "万屋回收 +3%（秋令翻倍）", "theme": "秋枫映漆", "season": 2},
	"snow_crystal_jade": {"key": "mat_prod", "val": 0.05, "label": "专属产材 +5%（冬令翻倍）", "theme": "冬雪凝晶", "season": 3},
}

## 4 组床之间雅集套组共鸣（同时陈设组内 ≥2 件即激活）
const CURIO_SETS := [
	{
		"id": "tea_salon",
		"name": "茶席清赏",
		"members": ["celadon_censer", "brocade_tea_jar"],
		"min_count": 2,
		"bonuses": {"bond_gain": 0.05, "camp_prod": 0.03},
		"text": "情谊 +5% · 营地产出 +3%",
	},
	{
		"id": "gold_lacquer",
		"name": "金漆博物",
		"members": ["makie_inro", "gold_leaf_fan"],
		"min_count": 2,
		"bonuses": {"shop_buy_disc": 0.02, "shop_sell_bonus": 0.03},
		"text": "万屋购 −2% · 售 +3%",
	},
	{
		"id": "star_relic",
		"name": "星琥寻幽",
		"members": ["amber_netsuke", "ancient_mirror"],
		"min_count": 2,
		"bonuses": {"curio_drop": 0.10, "sandglass_bonus": 0.06},
		"text": "珍玩掉率 +10% · 沙漏 +6%",
	},
	{
		"id": "four_seasons",
		"name": "四时风雅",
		"members": ["sakura_branch_fan", "firefly_lantern", "maple_comb", "snow_crystal_jade"],
		"min_count": 2,
		"bonuses": {"camp_prod": 0.04, "mat_prod": 0.04},
		"text": "营地产出 +4% · 专属产材 +4%",
	},
]

const RARITY_LABELS := {
	"common": "凡品",
	"uncommon": "雅物",
	"rare": "名品",
	"epic": "秘珍",
}

const RARITY_COLORS := {
	"common": "7d6b56",
	"uncommon": "466b43",
	"rare": "486d8f",
	"epic": "a8422b",
}

const CATEGORY_ORDER := ["all", "materials", "supplies", "gifts", "curios", "keepsakes", "gear"]
const CATEGORY_LABELS := {
	"all": "全部",
	"materials": "资材",
	"supplies": "补给",
	"gifts": "礼盒",
	"curios": "珍玩",
	"keepsakes": "信物",
	"gear": "兵装",
}

## 材料回收单价基数（经 Data.price() 缩放，严禁出售秘银）
const MATERIAL_SELL_BASE := {
	"wood": 2,
	"iron": 7,
	"hide": 7,
	"dust": 7,
	"ash": 7,
	"amber": 7,
}

## 每日特惠材料包配置（单位价格远高于回收单价，零套利）
const DAILY_MAT_PACKS := [
	{"mat": "wood", "qty": 12, "base_price": 72, "stock": 3},
	{"mat": "iron", "qty": 4, "base_price": 84, "stock": 3},
	{"mat": "hide", "qty": 4, "base_price": 84, "stock": 3},
	{"mat": "dust", "qty": 4, "base_price": 84, "stock": 3},
	{"mat": "ash", "qty": 4, "base_price": 84, "stock": 3},
	{"mat": "amber", "qty": 4, "base_price": 84, "stock": 3},
]

const ARTISAN_NPCS := ["blacksmith_genzo", "carpenter_tatsukichi", "drummer_raizo", "watchman_tetsuzo"]


static func is_artisan_npc(npc_id: String) -> bool:
	if ARTISAN_NPCS.has(npc_id):
		return true
	return String(CampNpcs.npc_of(npc_id).get("group", "")) == "匠师"

## 16 款行囊与万屋专属实体物品（全部满足 sell_base <= 0.48 * buy_base，零套利）
const ITEMS := [
	# ── 消耗补给（6）──
	{
		"id": "timber_bundle",
		"name": Glossary.ITEMS["timber_bundle"],
		"category": "supplies",
		"rarity": "common",
		"camp": 1,
		"staple": true,
		"buy_base": 56,
		"sell_base": 22,
		"use_kind": "open_wood",
		"use_label": "拆封入库",
		"short": "拆开得木材",
		"desc": CopyCatalog.ITEM_DESCS["timber_bundle"],
	},
	{
		"id": "sandglass",
		"name": Glossary.ITEMS["sandglass"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 1,
		"staple": true,
		"buy_base": 140,
		"sell_base": 58,
		"use_kind": "camp_harvest",
		"use_label": "翻转催产",
		"short": "瞬结 30 分钟营地产出",
		"desc": CopyCatalog.ITEM_DESCS["sandglass"],
	},
	{
		"id": "fortune_omamori",
		"name": Glossary.ITEMS["fortune_omamori"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 1,
		"staple": true,
		"buy_base": 130,
		"sell_base": 54,
		"use_kind": "charm_fortune",
		"use_label": "佩带祈福",
		"short": "3 场远征胜局金木 +35%",
		"desc": CopyCatalog.ITEM_DESCS["fortune_omamori"],
	},
	{
		"id": "artisan_crate",
		"name": Glossary.ITEMS["artisan_crate"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 2,
		"staple": true,
		"buy_base": 180,
		"sell_base": 76,
		"use_kind": "open_mats",
		"use_label": "开箱收料",
		"short": "五系专属材料各 +4",
		"desc": CopyCatalog.ITEM_DESCS["artisan_crate"],
	},
	{
		"id": "reroll_talisman",
		"name": Glossary.ITEMS["reroll_talisman"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 2,
		"staple": true,
		"buy_base": 160,
		"sell_base": 68,
		"use_kind": "reroll_hero",
		"use_label": "施符洗练",
		"short": "免费重掷成员天赋",
		"desc": CopyCatalog.ITEM_DESCS["reroll_talisman"],
	},
	{
		"id": "swift_edict",
		"name": Glossary.ITEMS["swift_edict"],
		"category": "supplies",
		"rarity": "epic",
		"camp": 3,
		"staple": true,
		"buy_base": 220,
		"sell_base": 92,
		"use_kind": "charm_edict",
		"use_label": "悬令寻珍",
		"short": "3 胜局附赠材料且珍玩掉率翻倍",
		"desc": CopyCatalog.ITEM_DESCS["swift_edict"],
	},
	{
		"id": "temper_sand",
		"name": Glossary.ITEMS["temper_sand"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 2,
		"staple": true,
		"buy_base": 176,
		"sell_base": 72,
		"use_kind": "temper_forge",
		"use_label": "撒砂淬火",
		"short": "下次刀铭铭刻或精锻材料减半",
		"desc": CopyCatalog.ITEM_DESCS["temper_sand"],
	},
	{
		"id": "weather_incense",
		"name": Glossary.ITEMS["weather_incense"],
		"category": "supplies",
		"rarity": "uncommon",
		"camp": 1,
		"staple": true,
		"buy_base": 96,
		"sell_base": 38,
		"use_kind": "weather_pray",
		"use_label": "燃香祈候",
		"short": "随营地实时天气赐予当令资材",
		"desc": CopyCatalog.ITEM_DESCS["weather_incense"],
	},
	{
		"id": "recruit_invite",
		"name": Glossary.ITEMS["recruit_invite"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 1,
		"staple": true,
		"buy_base": 152,
		"sell_base": 62,
		"use_kind": "recruit_lobby",
		"use_label": "递帖招贤",
		"short": "免费刷新来访者，保底 1 名出众",
		"desc": CopyCatalog.ITEM_DESCS["recruit_invite"],
	},
	{
		"id": "war_drum_order",
		"name": Glossary.ITEMS["war_drum_order"],
		"category": "supplies",
		"rarity": "rare",
		"camp": 2,
		"staple": true,
		"buy_base": 168,
		"sell_base": 68,
		"use_kind": "charm_drum",
		"use_label": "击鼓护油",
		"short": "3 场远征胜局免扣药油次数",
		"desc": CopyCatalog.ITEM_DESCS["war_drum_order"],
	},

	# ── 邻里风物礼盒（4）──
	{
		"id": "uji_tea_box",
		"name": Glossary.ITEMS["uji_tea_box"],
		"category": "gifts",
		"rarity": "common",
		"camp": 1,
		"staple": true,
		"buy_base": 80,
		"sell_base": 32,
		"use_kind": "gift_npc",
		"bond_gain": 30,
		"use_label": "赠予邻里",
		"short": "任意邻里情谊 +30",
		"desc": CopyCatalog.ITEM_DESCS["uji_tea_box"],
	},
	{
		"id": "wagashi_box",
		"name": Glossary.ITEMS["wagashi_box"],
		"category": "gifts",
		"rarity": "uncommon",
		"camp": 1,
		"staple": true,
		"buy_base": 110,
		"sell_base": 46,
		"use_kind": "gift_npc",
		"bond_gain": 38,
		"use_label": "赠予邻里",
		"short": "任意邻里情谊 +38",
		"desc": CopyCatalog.ITEM_DESCS["wagashi_box"],
	},
	{
		"id": "whetstone_gift",
		"name": Glossary.ITEMS["whetstone_gift"],
		"category": "gifts",
		"rarity": "uncommon",
		"camp": 2,
		"staple": true,
		"buy_base": 120,
		"sell_base": 50,
		"use_kind": "gift_npc",
		"bond_gain": 30,
		"artisan_bond_gain": 48,
		"use_label": "赠予邻里",
		"short": "情谊 +30（匠师武人 +48）",
		"desc": CopyCatalog.ITEM_DESCS["whetstone_gift"],
	},
	{
		"id": "carved_inu",
		"name": Glossary.ITEMS["carved_inu"],
		"category": "gifts",
		"rarity": "epic",
		"camp": 4,
		"staple": true,
		"buy_base": 230,
		"sell_base": 96,
		"use_kind": "gift_npc",
		"bond_gain": 60,
		"use_label": "赠予邻里",
		"short": "任意邻里情谊 +60",
		"desc": CopyCatalog.ITEM_DESCS["carved_inu"],
	},

	# ── 风雅珍玩（6 · 远征掉落 & 商铺奇货 · 收藏或高价寄售）──
	{
		"id": "celadon_censer",
		"name": Glossary.ITEMS["celadon_censer"],
		"category": "curios",
		"rarity": "uncommon",
		"camp": 1,
		"staple": false,
		"buy_base": 240,
		"sell_base": 105,
		"drop_weight": 30,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["celadon_censer"],
	},
	{
		"id": "makie_inro",
		"name": Glossary.ITEMS["makie_inro"],
		"category": "curios",
		"rarity": "uncommon",
		"camp": 1,
		"staple": false,
		"buy_base": 300,
		"sell_base": 135,
		"drop_weight": 26,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["makie_inro"],
	},
	{
		"id": "brocade_tea_jar",
		"name": Glossary.ITEMS["brocade_tea_jar"],
		"category": "curios",
		"rarity": "rare",
		"camp": 2,
		"staple": false,
		"buy_base": 440,
		"sell_base": 195,
		"drop_weight": 18,
		"min_region": 1,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["brocade_tea_jar"],
	},
	{
		"id": "amber_netsuke",
		"name": Glossary.ITEMS["amber_netsuke"],
		"category": "curios",
		"rarity": "rare",
		"camp": 3,
		"staple": false,
		"buy_base": 540,
		"sell_base": 240,
		"drop_weight": 14,
		"min_region": 2,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["amber_netsuke"],
	},
	{
		"id": "ancient_mirror",
		"name": Glossary.ITEMS["ancient_mirror"],
		"category": "curios",
		"rarity": "epic",
		"camp": 4,
		"staple": false,
		"buy_base": 760,
		"sell_base": 340,
		"drop_weight": 9,
		"min_region": 3,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["ancient_mirror"],
	},
	{
		"id": "gold_leaf_fan",
		"name": Glossary.ITEMS["gold_leaf_fan"],
		"category": "curios",
		"rarity": "epic",
		"camp": 5,
		"staple": false,
		"buy_base": 960,
		"sell_base": 430,
		"drop_weight": 6,
		"min_region": 4,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "可珍藏或于万屋高价变现",
		"desc": CopyCatalog.ITEM_DESCS["gold_leaf_fan"],
	},

	# ── 四时风物（8 · 春夏秋冬各 2 款：1 实用雅物 + 1 岁时珍玩，零套利）──
	{
		"id": "sakura_mochi",
		"name": Glossary.ITEMS["sakura_mochi"],
		"category": "gifts",
		"rarity": "uncommon",
		"season": 0,
		"camp": 1,
		"staple": false,
		"buy_base": 105,
		"sell_base": 44,
		"use_kind": "gift_npc",
		"bond_gain": 36,
		"season_bond_gain": 52,
		"use_label": "赠予邻里",
		"short": "春令限定 · 情谊 +36（春季 +52）",
		"desc": CopyCatalog.ITEM_DESCS["sakura_mochi"],
	},
	{
		"id": "sakura_branch_fan",
		"name": Glossary.ITEMS["sakura_branch_fan"],
		"category": "curios",
		"rarity": "rare",
		"season": 0,
		"camp": 1,
		"staple": false,
		"buy_base": 380,
		"sell_base": 168,
		"drop_weight": 22,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "春季珍玩 · 收藏或高价卖出",
		"desc": CopyCatalog.ITEM_DESCS["sakura_branch_fan"],
	},
	{
		"id": "furin_chime",
		"name": Glossary.ITEMS["furin_chime"],
		"category": "gifts",
		"rarity": "uncommon",
		"season": 1,
		"camp": 1,
		"staple": false,
		"buy_base": 110,
		"sell_base": 46,
		"use_kind": "gift_npc",
		"bond_gain": 36,
		"season_bond_gain": 52,
		"use_label": "赠予邻里",
		"short": "夏令限定 · 情谊 +36（夏季 +52）",
		"desc": CopyCatalog.ITEM_DESCS["furin_chime"],
	},
	{
		"id": "firefly_lantern",
		"name": Glossary.ITEMS["firefly_lantern"],
		"category": "curios",
		"rarity": "rare",
		"season": 1,
		"camp": 1,
		"staple": false,
		"buy_base": 420,
		"sell_base": 185,
		"drop_weight": 22,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "夏季珍玩 · 收藏或高价卖出",
		"desc": CopyCatalog.ITEM_DESCS["firefly_lantern"],
	},
	{
		"id": "osmanthus_sake",
		"name": Glossary.ITEMS["osmanthus_sake"],
		"category": "supplies",
		"rarity": "rare",
		"season": 2,
		"camp": 1,
		"staple": false,
		"buy_base": 145,
		"sell_base": 60,
		"use_kind": "seasonal_brew",
		"use_label": "温酒助兴",
		"short": "秋令限定 · 收 20 分产出 + 招财 2 场",
		"desc": CopyCatalog.ITEM_DESCS["osmanthus_sake"],
	},
	{
		"id": "maple_comb",
		"name": Glossary.ITEMS["maple_comb"],
		"category": "curios",
		"rarity": "rare",
		"season": 2,
		"camp": 1,
		"staple": false,
		"buy_base": 460,
		"sell_base": 205,
		"drop_weight": 22,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "秋季珍玩 · 收藏或高价卖出",
		"desc": CopyCatalog.ITEM_DESCS["maple_comb"],
	},
	{
		"id": "yuzu_brazier_pack",
		"name": Glossary.ITEMS["yuzu_brazier_pack"],
		"category": "supplies",
		"rarity": "rare",
		"season": 3,
		"camp": 1,
		"staple": false,
		"buy_base": 145,
		"sell_base": 60,
		"use_kind": "seasonal_hearth",
		"use_label": "添炭暖炉",
		"short": "冬令限定 · 赠木料 + 寻珍 2 场",
		"desc": CopyCatalog.ITEM_DESCS["yuzu_brazier_pack"],
	},
	{
		"id": "snow_crystal_jade",
		"name": Glossary.ITEMS["snow_crystal_jade"],
		"category": "curios",
		"rarity": "epic",
		"season": 3,
		"camp": 1,
		"staple": false,
		"buy_base": 620,
		"sell_base": 275,
		"drop_weight": 18,
		"min_region": 0,
		"use_kind": "curio",
		"use_label": "万屋寄售",
		"short": "冬季珍玩 · 收藏或高价卖出",
		"desc": CopyCatalog.ITEM_DESCS["snow_crystal_jade"],
	},
]


static func default_inventory() -> Dictionary:
	return {
		"items": {},
		"discovered": [],
		"displayed_curios": [],
		"locked_items": [],
		"unseen": [],
		"charms": {
			"fortune_wins": 0,
			"edict_wins": 0,
			"drum_wins": 0,
			"temper_ready": 0,
		},
		"stats": {
			"used_total": 0,
			"curios_found": 0,
		},
	}


static func default_shop() -> Dictionary:
	return {
		"day": 0,
		"restock_count": 0,
		"offers": [],
		"stats": {
			"bought_total": 0,
			"sold_total": 0,
			"gold_spent": 0,
			"gold_earned": 0,
		},
	}


static func ensure_inventory(state: Dictionary) -> Dictionary:
	if not state.get("inventory") is Dictionary:
		state["inventory"] = default_inventory()
	var inv: Dictionary = state["inventory"]
	if not inv.get("items") is Dictionary:
		inv["items"] = {}
	if not inv.get("discovered") is Array:
		inv["discovered"] = []
	if not inv.get("displayed_curios") is Array:
		inv["displayed_curios"] = []
	if not inv.get("locked_items") is Array:
		inv["locked_items"] = []
	if not inv.get("unseen") is Array:
		inv["unseen"] = []
	if not inv.get("charms") is Dictionary:
		inv["charms"] = {"fortune_wins": 0, "edict_wins": 0, "drum_wins": 0, "temper_ready": 0}
	var charms: Dictionary = inv["charms"]
	charms["fortune_wins"] = clampi(int(charms.get("fortune_wins", 0)), 0, MAX_CHARM_WINS)
	charms["edict_wins"] = clampi(int(charms.get("edict_wins", 0)), 0, MAX_CHARM_WINS)
	charms["drum_wins"] = clampi(int(charms.get("drum_wins", 0)), 0, MAX_CHARM_WINS)
	charms["temper_ready"] = clampi(int(charms.get("temper_ready", 0)), 0, MAX_TEMPER_STACK)
	if not inv.get("stats") is Dictionary:
		inv["stats"] = {"used_total": 0, "curios_found": 0}
	return inv


static func ensure_shop(state: Dictionary) -> Dictionary:
	if not state.get("shop") is Dictionary:
		state["shop"] = default_shop()
	var sh: Dictionary = state["shop"]
	if not sh.get("offers") is Array:
		sh["offers"] = []
	if not sh.get("stats") is Dictionary:
		sh["stats"] = {"bought_total": 0, "sold_total": 0, "gold_spent": 0, "gold_earned": 0}
	return sh


static func item_def(item_id: String) -> Dictionary:
	for entry: Dictionary in ITEMS:
		if String(entry.id) == item_id:
			return entry
	return {}


static func is_known_item(item_id: String) -> bool:
	return not item_def(item_id).is_empty()


static func curio_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in ITEMS:
		if String(entry.category) == "curios":
			out.append(entry)
	return out


static func seasonal_item_defs(season_filter := -1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in ITEMS:
		var s := int(entry.get("season", -1))
		if s >= 0 and (season_filter < 0 or s == season_filter):
			out.append(entry)
	return out


static func seasonal_discovered_ids(state: Dictionary) -> Array[String]:
	var inv := ensure_inventory(state)
	var disc: Array = inv.discovered
	var out: Array[String] = []
	for entry: Dictionary in seasonal_item_defs():
		var iid := String(entry.id)
		if disc.has(iid) or item_qty(state, iid) > 0:
			out.append(iid)
	return out


static func seasonal_discovered_count(state: Dictionary) -> int:
	return seasonal_discovered_ids(state).size()


static func current_season_for_state(state: Dictionary) -> int:
	var day_n := CalendarModel.game_day(float(state.get("game_seconds", Data.STARTING_DAY_SECONDS)))
	return int(CalendarModel.date_dict(day_n).season)


static func season_tag_for(entry: Dictionary) -> String:
	var s := int(entry.get("season", -1))
	if s >= 0 and s < SEASON_NAMES.size():
		return "%s令限定" % SEASON_NAMES[s]
	return ""


static func item_qty(state: Dictionary, item_id: String) -> int:
	var inv := ensure_inventory(state)
	return maxi(0, int((inv.items as Dictionary).get(item_id, 0)))


static func add_item(state: Dictionary, item_id: String, qty: int, mark_unseen := true) -> int:
	if qty <= 0 or not is_known_item(item_id):
		return 0
	var inv := ensure_inventory(state)
	var items: Dictionary = inv.items
	var cur := maxi(0, int(items.get(item_id, 0)))
	var nxt := mini(MAX_STACK, cur + qty)
	items[item_id] = nxt
	var disc: Array = inv.discovered
	if not disc.has(item_id):
		disc.append(item_id)
	if mark_unseen and nxt > cur:
		var unseen: Array = inv.unseen
		if not unseen.has(item_id):
			unseen.append(item_id)
	return nxt - cur


static func remove_item(state: Dictionary, item_id: String, qty: int) -> bool:
	if qty <= 0:
		return false
	var inv := ensure_inventory(state)
	var items: Dictionary = inv.items
	var cur := maxi(0, int(items.get(item_id, 0)))
	if cur < qty:
		return false
	var rem := cur - qty
	if rem == 0:
		items.erase(item_id)
		(inv.displayed_curios as Array).erase(item_id)
		(inv.unseen as Array).erase(item_id)
	else:
		items[item_id] = rem
	return true


static func is_curio_id(item_id: String) -> bool:
	return CURIO_DISPLAY_EFFECTS.has(item_id)


static func displayed_curio_ids(state: Dictionary) -> Array[String]:
	var inv := ensure_inventory(state)
	var out: Array[String] = []
	for cid in inv.displayed_curios:
		var s := String(cid)
		if is_curio_id(s) and item_qty(state, s) > 0 and not out.has(s) and out.size() < MAX_DISPLAYED_CURIOS:
			out.append(s)
	return out


static func is_curio_displayed(state: Dictionary, item_id: String) -> bool:
	return displayed_curio_ids(state).has(item_id)


static func is_item_locked(state: Dictionary, item_id: String) -> bool:
	var inv := ensure_inventory(state)
	return (inv.locked_items as Array).has(item_id)


static func is_item_unseen(state: Dictionary, item_id: String) -> bool:
	var inv := ensure_inventory(state)
	return (inv.unseen as Array).has(item_id)


static func mark_item_seen(state: Dictionary, item_id := "") -> bool:
	var inv := ensure_inventory(state)
	var unseen: Array = inv.unseen
	if item_id.is_empty():
		if unseen.is_empty():
			return false
		unseen.clear()
		return true
	if unseen.has(item_id):
		unseen.erase(item_id)
		return true
	return false


static func can_sell_item_qty(state: Dictionary, item_id: String, qty := 1) -> Dictionary:
	if not is_known_item(item_id):
		return {"ok": false, "reason": "找不到这件器物", "max_qty": 0}
	var have := item_qty(state, item_id)
	if have <= 0:
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["sell_missing"], "max_qty": 0}
	if is_item_locked(state, item_id):
		return {"ok": false, "reason": CopyCatalog.FEEDBACK["sell_locked"], "max_qty": 0}
	var reserve := 1 if is_curio_displayed(state, item_id) else 0
	var max_q := maxi(0, have - reserve)
	if max_q < maxi(1, qty):
		return {"ok": false, "reason": "该珍玩正陈设于床之间，取下后方可售出最后 1 件", "max_qty": max_q}
	return {"ok": true, "reason": "", "max_qty": max_q}


static func curio_display_bonuses(state: Dictionary) -> Dictionary:
	var disp := displayed_curio_ids(state)
	var cur_season := current_season_for_state(state)
	var bonuses := {
		"bond_gain": 0.0,
		"shop_sell_bonus": 0.0,
		"shop_buy_disc": 0.0,
		"camp_prod": 0.0,
		"mat_prod": 0.0,
		"curio_drop": 0.0,
		"sandglass_bonus": 0.0,
	}
	var in_season_ids: Array[String] = []
	for cid: String in disp:
		var fx: Dictionary = CURIO_DISPLAY_EFFECTS.get(cid, {})
		if fx.is_empty():
			continue
		var k := String(fx.key)
		var v := float(fx.val)
		var s := int(fx.get("season", -1))
		if s >= 0 and s == cur_season:
			v *= 2.0
			in_season_ids.append(cid)
		bonuses[k] = float(bonuses.get(k, 0.0)) + v

	var active_sets: Array[Dictionary] = []
	for sdef: Dictionary in CURIO_SETS:
		var matched := 0
		for mid in sdef.members:
			if disp.has(String(mid)):
				matched += 1
		if matched >= int(sdef.min_count):
			active_sets.append({
				"id": String(sdef.id),
				"name": String(sdef.name),
				"text": String(sdef.text),
				"matched": matched,
			})
			var s_bon: Dictionary = sdef.bonuses
			for bk in s_bon:
				bonuses[String(bk)] = float(bonuses.get(String(bk), 0.0)) + float(s_bon[bk])

	var labels := {
		"camp_prod": "营地产出 +%d%%",
		"mat_prod": "专属产材 +%d%%",
		"bond_gain": "邻里情谊 +%d%%",
		"shop_buy_disc": "万屋购 −%d%%",
		"shop_sell_bonus": "万屋售 +%d%%",
		"curio_drop": "珍玩掉率 +%d%%",
		"sandglass_bonus": "沙漏增效 +%d%%",
	}
	var summary: Array[String] = []
	for lk in ["camp_prod", "mat_prod", "bond_gain", "shop_buy_disc", "shop_sell_bonus", "curio_drop", "sandglass_bonus"]:
		var pct := int(round(float(bonuses.get(lk, 0.0)) * 100.0))
		if pct > 0:
			summary.append(String(labels[lk]) % pct)
	return {
		"bonuses": bonuses,
		"active_sets": active_sets,
		"summary": summary,
		"in_season_ids": in_season_ids,
	}


## ── 女将·阿铃（innkeeper_osuzu）商铺情谊加成 ─────────────────────────────────────
static func proprietor_bond_level(state: Dictionary) -> int:
	var row := CampNpcs.entry_row(state, PROPRIETOR_NPC_ID)
	return CampNpcs.bond_level_for(int(row.get("bond", 0)))


static func buy_discount_pct(state: Dictionary) -> int:
	var base := int(round(float(proprietor_bond_level(state)) * BUY_DISCOUNT_PER_LEVEL * 100.0))
	var ks_disc := int(round(float(CampNpcs.Keepsakes.total_bonuses(state).get("shop_buy_disc", 0.0)) * 100.0))
	var cur_disc := int(round(float((curio_display_bonuses(state).bonuses as Dictionary).get("shop_buy_disc", 0.0)) * 100.0))
	return mini(24, base + ks_disc + cur_disc)


static func sell_bonus_pct(state: Dictionary) -> int:
	var base := int(round(float(proprietor_bond_level(state)) * SELL_BONUS_PER_LEVEL * 100.0))
	var ks_bonus := int(round(float(CampNpcs.Keepsakes.total_bonuses(state).get("shop_sell_bonus", 0.0)) * 100.0))
	var cur_bonus := int(round(float((curio_display_bonuses(state).bonuses as Dictionary).get("shop_sell_bonus", 0.0)) * 100.0))
	return mini(28, base + ks_bonus + cur_bonus)


static func buy_price_of(state: Dictionary, base_price: int, extra_discount_pct := 0) -> int:
	var disc := float(buy_discount_pct(state)) / 100.0
	var deal := clampf(float(extra_discount_pct) / 100.0, 0.0, 0.30)
	var raw := float(maxi(1, base_price)) * (1.0 - deal) * (1.0 - disc)
	return maxi(1, Data.price(int(round(raw))))


static func sell_price_of(state: Dictionary, base_price: int) -> int:
	var bonus := float(sell_bonus_pct(state)) / 100.0
	var raw := float(maxi(1, base_price)) * (1.0 + bonus)
	return maxi(1, Data.price(int(round(raw))))


static func item_buy_price(state: Dictionary, item_id: String, extra_discount_pct := 0) -> int:
	var def := item_def(item_id)
	if def.is_empty():
		return 0
	return buy_price_of(state, int(def.buy_base), extra_discount_pct)


static func item_sell_price(state: Dictionary, item_id: String) -> int:
	var def := item_def(item_id)
	if def.is_empty():
		return 0
	return sell_price_of(state, int(def.sell_base))


static func material_sell_price(state: Dictionary, mat_id: String) -> int:
	if not MATERIAL_SELL_BASE.has(mat_id):
		return 0
	return sell_price_of(state, int(MATERIAL_SELL_BASE[mat_id]))


static func inscription_sell_price(state: Dictionary, tier: int) -> int:
	var table: Array[int] = [48, 120, 240]
	var base: int = table[clampi(tier - 1, 0, 2)]
	return sell_price_of(state, base)


static func restock_cost(state: Dictionary) -> int:
	var sh := ensure_shop(state)
	var n := clampi(int(sh.get("restock_count", 0)), 0, MAX_DAILY_RESTOCKS)
	var base := buy_price_of(state, RESTOCK_BASE_GOLD * (1 + n), 0)
	var disc := clampf(float(CampNpcs.Keepsakes.total_bonuses(state).get("restock_disc", 0.0)), 0.0, 0.45)
	return maxi(1, int(round(float(base) * (1.0 - disc))))


static func wood_bundle_amount(camp: int) -> int:
	return 45 + maxi(1, camp) * 8


## ── 营历日替特惠摊（确定性 4 格，绝不含秘银）─────────────────────────────────────
static func ensure_daily_offers(state: Dictionary, current_day: int) -> Array:
	var sh := ensure_shop(state)
	var day_n := maxi(1, current_day)
	if int(sh.get("day", 0)) != day_n or (sh.get("offers", []) as Array).size() != DAILY_OFFER_COUNT:
		sh["day"] = day_n
		sh["restock_count"] = 0
		sh["offers"] = _roll_daily_offers(state, day_n, 0)
	return sh["offers"]


static func reroll_daily_offers(state: Dictionary, current_day: int) -> Array:
	var sh := ensure_shop(state)
	var day_n := maxi(1, current_day)
	if int(sh.get("day", 0)) != day_n:
		sh["day"] = day_n
		sh["restock_count"] = 0
	else:
		sh["restock_count"] = mini(MAX_DAILY_RESTOCKS, int(sh.get("restock_count", 0)) + 1)
	sh["offers"] = _roll_daily_offers(state, day_n, int(sh.restock_count))
	return sh["offers"]


static func _hash_pick(seed_val: int, day_n: int, restock_n: int, slot_i: int, modulo: int) -> int:
	if modulo <= 1:
		return 0
	var h := absi((seed_val * 73856093) ^ (day_n * 19349663) ^ ((restock_n + 1) * 83492791) ^ ((slot_i + 1) * 2654435761))
	return h % modulo


static func _roll_daily_offers(state: Dictionary, day_n: int, restock_n: int) -> Array:
	var seed_val := int(state.get("seed", 0))
	var camp := maxi(1, int(state.get("camp", 1)))
	var offers: Array = []

	# Slot 0: Discounted Material Pack (wood or one of 5 class materials; NEVER metal)
	var m_idx := _hash_pick(seed_val, day_n, restock_n, 0, DAILY_MAT_PACKS.size())
	var m_pack: Dictionary = DAILY_MAT_PACKS[m_idx]
	var m_disc := 20 if _hash_pick(seed_val, day_n, restock_n, 10, 2) == 0 else 25
	offers.append({
		"slot": 0,
		"kind": "material",
		"target_id": String(m_pack.mat),
		"qty": int(m_pack.qty),
		"base_price": int(m_pack.base_price),
		"discount_pct": m_disc,
		"stock": int(m_pack.stock),
		"bought": 0,
	})

	# Slot 1: Discounted Supply Item (filtered by camp level; current-season supplies boosted ×2)
	var cur_season := int(CalendarModel.date_dict(day_n).season)
	var supply_pool: Array[Dictionary] = []
	for entry: Dictionary in ITEMS:
		var es := int(entry.get("season", -1))
		if String(entry.category) == "supplies" and camp >= int(entry.camp) and (es < 0 or es == cur_season):
			supply_pool.append(entry)
			if es == cur_season:
				supply_pool.append(entry)
	var s_def: Dictionary = supply_pool[_hash_pick(seed_val, day_n, restock_n, 1, supply_pool.size())]
	offers.append({
		"slot": 1,
		"kind": "item",
		"target_id": String(s_def.id),
		"qty": 1,
		"base_price": int(s_def.buy_base),
		"discount_pct": 20,
		"stock": 2,
		"bought": 0,
	})

	# Slot 2: Discounted Neighbor Gift OR Unlocked Battle Oil (current-season gifts boosted ×2)
	var slot2_pool: Array[Dictionary] = []
	for entry: Dictionary in ITEMS:
		var es := int(entry.get("season", -1))
		if String(entry.category) == "gifts" and camp >= int(entry.camp) and (es < 0 or es == cur_season):
			var g_row := {"kind": "item", "id": String(entry.id), "base_price": int(entry.buy_base)}
			slot2_pool.append(g_row)
			if es == cur_season:
				slot2_pool.append(g_row)
	for oil: Dictionary in ForgeWorkshop.OILS:
		var req_camp := int(oil.get("camp", 1))
		if camp >= req_camp:
			slot2_pool.append({"kind": "oil", "id": String(oil.id), "base_price": 76})
	var p2: Dictionary = slot2_pool[_hash_pick(seed_val, day_n, restock_n, 2, slot2_pool.size())]
	offers.append({
		"slot": 2,
		"kind": String(p2.kind),
		"target_id": String(p2.id),
		"qty": 1,
		"base_price": int(p2.base_price),
		"discount_pct": 20,
		"stock": 2,
		"bought": 0,
	})

	# Slot 3: Curio Collector Find (current-season curios featured ×2 alongside general curios)
	var curio_pool: Array[Dictionary] = []
	for entry: Dictionary in ITEMS:
		var es := int(entry.get("season", -1))
		if String(entry.category) == "curios" and camp >= int(entry.camp) and (es < 0 or es == cur_season):
			curio_pool.append(entry)
			if es == cur_season:
				curio_pool.append(entry)
	var c_def: Dictionary = curio_pool[_hash_pick(seed_val, day_n, restock_n, 3, curio_pool.size())]
	var c_disc := 15 if _hash_pick(seed_val, day_n, restock_n, 13, 2) == 0 else 20
	offers.append({
		"slot": 3,
		"kind": "item",
		"target_id": String(c_def.id),
		"qty": 1,
		"base_price": int(c_def.buy_base),
		"discount_pct": c_disc,
		"stock": 1,
		"bought": 0,
	})
	return offers


## ── 远征风雅珍玩掉落（纯确定性，无 SL 漂移；当令四季珍玩随季节轮换掉落）─────────────
static func roll_expedition_curio(state: Dictionary, region: int, stage: int, edict_active: bool, season_override := -1) -> String:
	var wins := int(state.get("wins", 0))
	var seed_val := int(state.get("seed", 0))
	var boss: bool = (stage == Data.DUEL_STAGE)
	var chance := 65 if boss else 22
	if edict_active:
		chance = mini(95, chance * 2)
	var ks_curio := float(CampNpcs.Keepsakes.total_bonuses(state).get("curio_drop", 0.0))
	var disp_curio := float((curio_display_bonuses(state).bonuses as Dictionary).get("curio_drop", 0.0))
	var curio_bonus := ks_curio + disp_curio
	if curio_bonus > 0.001:
		chance = mini(95, int(round(float(chance) * (1.0 + curio_bonus))))
	var roll := absi((seed_val * 31337) ^ ((wins + 1) * 19937) ^ ((region + 1) * 997) ^ (stage * 131)) % 100
	if roll >= chance:
		return ""
	var cur_season := season_override if season_override >= 0 else current_season_for_state(state)
	var pool: Array[Dictionary] = []
	var total_w := 0
	for entry: Dictionary in ITEMS:
		var es := int(entry.get("season", -1))
		if String(entry.category) == "curios" and region >= int(entry.get("min_region", 0)) and (es < 0 or es == cur_season):
			pool.append(entry)
			total_w += int(entry.get("drop_weight", 10))
	if pool.is_empty() or total_w <= 0:
		return ""
	var pick := absi((seed_val * 7919) ^ ((wins + 3) * 4099) ^ (region * 257) ^ (stage * 53)) % total_w
	var acc := 0
	for entry: Dictionary in pool:
		acc += int(entry.get("drop_weight", 10))
		if pick < acc:
			return String(entry.id)
	return String(pool[0].id)


static func roll_edict_bonus_material(state: Dictionary, region: int, stage: int) -> String:
	var mats := ["iron", "hide", "dust", "ash", "amber"]
	var seed_val := int(state.get("seed", 0))
	var wins := int(state.get("wins", 0))
	var idx := absi((seed_val * 1013) ^ ((wins + 1) * 613) ^ (region * 97) ^ (stage * 29)) % mats.size()
	return mats[idx]


## ── 视图快照投影（只读副本，供 BagPage / ShopPage / ExpeditionPage 消费）────────────
static func _read_inventory(state: Dictionary) -> Dictionary:
	var raw: Variant = state.get("inventory", null)
	var probe := {"inventory": (raw as Dictionary).duplicate(true) if raw is Dictionary else default_inventory()}
	return ensure_inventory(probe)


static func _read_shop(state: Dictionary) -> Dictionary:
	var raw: Variant = state.get("shop", null)
	var probe := {"shop": (raw as Dictionary).duplicate(true) if raw is Dictionary else default_shop()}
	return ensure_shop(probe)


static func _read_daily_offers(state: Dictionary, sh: Dictionary, current_day: int) -> Array:
	var day_n := maxi(1, current_day)
	var existing: Array = sh.get("offers", []) if sh.get("offers") is Array else []
	if int(sh.get("day", 0)) == day_n and existing.size() == DAILY_OFFER_COUNT:
		return existing
	return _roll_daily_offers(state, day_n, 0)


static func snapshot_bag(model) -> Dictionary:
	var st: Dictionary = model.state
	var inv := _read_inventory(st)
	var camp := maxi(1, int(st.get("camp", 1)))
	var forge_snap: Dictionary = ForgeWorkshop.snapshot(model)
	var slots_out: Array = []

	# 1. Materials (7 stored resources: wood, iron, hide, dust, ash, amber, metal)
	for entry: Dictionary in Data.MATERIALS:
		var mid := String(entry.id)
		var amt: int = int(st.wood) if mid == "wood" else int(model.material_amount(mid))
		slots_out.append({
			"key": "mat:" + mid,
			"kind": "material",
			"id": mid,
			"icon_id": mid,
			"name": String(entry.name),
			"category": "materials",
			"rarity": "common" if mid == "wood" else "uncommon",
			"qty": amt,
			"sellable": MATERIAL_SELL_BASE.has(mid) and amt > 0,
			"sell_unit": material_sell_price(st, mid),
			"short": String(entry.note),
			"desc": CopyCatalog.FEEDBACK["material_bag_desc_fmt"] % String(entry.note),
			"usable": false,
		})
	var metals := int(st.get("metals", 0))
	slots_out.append({
		"key": "mat:metal",
		"kind": "material",
		"id": "metal",
		"icon_id": "metal",
		"name": "秘银",
		"category": "materials",
		"rarity": "epic",
		"qty": metals,
		"sellable": false,
		"sell_unit": 0,
		"short": "稀缺突破与觉醒圣材（上限 %d）" % Data.METAL_CAP,
		"desc": CopyCatalog.MATERIAL_DESCS["metal"],
		"usable": false,
	})

	# 2. Tangible Bag Items (supplies, gifts, curios & seasonal specialties)
	var cur_season_bag := current_season_for_state(st)
	var owned_map: Dictionary = inv.items
	var curio_disp := displayed_curio_ids(st)
	var curio_bon := curio_display_bonuses(st)
	var in_season_disp: Array = curio_bon.in_season_ids
	var locked_list: Array = inv.locked_items
	var unseen_list: Array = inv.unseen
	var unseen_by_cat := {"all": 0, "materials": 0, "supplies": 0, "gifts": 0, "curios": 0, "keepsakes": 0, "gear": 0}
	for entry: Dictionary in ITEMS:
		var iid := String(entry.id)
		var qty := maxi(0, int(owned_map.get(iid, 0)))
		if qty <= 0:
			continue
		var use_kind := String(entry.use_kind)
		var desc_txt := String(entry.desc)
		var item_season := int(entry.get("season", -1))
		if use_kind == "open_wood":
			desc_txt = CopyCatalog.FEEDBACK["timber_bundle_desc_fmt"] % wood_bundle_amount(camp)
		var is_disp := curio_disp.has(iid)
		var is_locked := locked_list.has(iid)
		var is_unseen := unseen_list.has(iid)
		var sell_chk := can_sell_item_qty(st, iid, 1)
		var fx: Dictionary = CURIO_DISPLAY_EFFECTS.get(iid, {})
		var disp_in_season := in_season_disp.has(iid)
		var disp_fx_text := String(fx.get("label", ""))
		if disp_in_season and not disp_fx_text.is_empty():
			disp_fx_text += "（当令×2）"
		if is_unseen:
			unseen_by_cat["all"] = int(unseen_by_cat["all"]) + 1
			var ucat := String(entry.category)
			unseen_by_cat[ucat] = int(unseen_by_cat.get(ucat, 0)) + 1
		slots_out.append({
			"key": "item:" + iid,
			"kind": "item",
			"id": iid,
			"icon_id": iid,
			"name": String(entry.name),
			"category": String(entry.category),
			"rarity": String(entry.rarity),
			"season": item_season,
			"season_tag": season_tag_for(entry),
			"in_season": item_season >= 0 and item_season == cur_season_bag,
			"qty": qty,
			"owner": "陈" if is_disp else "",
			"can_display": is_curio_id(iid),
			"displayed": is_disp,
			"display_effect_text": disp_fx_text,
			"display_in_season": disp_in_season,
			"locked": is_locked,
			"unseen": is_unseen,
			"sellable": bool(sell_chk.ok),
			"sell_max_qty": int(sell_chk.max_qty),
			"sell_block_reason": String(sell_chk.reason),
			"sell_unit": item_sell_price(st, iid),
			"short": String(entry.short),
			"desc": desc_txt,
			"usable": use_kind != "curio",
			"use_kind": use_kind,
			"use_label": String(entry.use_label),
			"bond_gain": int(entry.get("bond_gain", 0)),
			"artisan_bond_gain": int(entry.get("artisan_bond_gain", 0)),
			"season_bond_gain": int(entry.get("season_bond_gain", 0)),
		})

	# 2b. Lv.5 Neighbor Keepsakes ("挚友信物" · strictly non-sellable, hybrid passive + max-3 equipped)
	var ks_owned := CampNpcs.Keepsakes.owned_ids(st)
	var ks_equipped := CampNpcs.Keepsakes.equipped_ids(st)
	for ks_id: String in ks_owned:
		var ks := CampNpcs.Keepsakes.keepsake_of_id(ks_id)
		if ks.is_empty():
			continue
		var giver_id := String(ks.npc_id)
		var giver := CampNpcs.npc_of(giver_id)
		var giver_name := String(giver.get("name", giver_id))
		var giver_title := String(giver.get("title", Glossary.bond_title(5)))
		var is_eq := ks_equipped.has(ks_id)
		slots_out.append({
			"key": "ks:" + ks_id,
			"kind": "keepsake",
			"id": ks_id,
			"icon_id": ks_id,
			"name": String(ks.name),
			"category": "keepsakes",
			"rarity": "epic",
			"qty": 1,
			"owner": "佩" if is_eq else "",
			"equipped": is_eq,
			"sellable": false,
			"sell_unit": 0,
			"npc_id": giver_id,
			"npc_name": giver_name,
			"npc_title": giver_title,
			"quote": String(ks.quote),
			"passive_text": String(ks.passive_text),
			"equip_text": String(ks.equip_text),
			"short": "%s · %s" % [giver_name, String(ks.equip_text)],
			"desc": String(ks.quote),
			"usable": true,
			"use_kind": "equip_keepsake",
			"use_label": "卸下信物" if is_eq else "随身佩带",
		})

	# 3. Forged Inscriptions (from ForgeWorkshop rack)
	for ins: Dictionary in forge_snap.get("rack", []):
		var uid := int(ins.uid)
		var tier := int(ins.tier)
		var owner_id := String(ins.get("owner", ""))
		var owner_name := String(ins.get("owner_name", ""))
		var rarity := "uncommon" if tier == 1 else ("rare" if tier == 2 else "epic")
		var romans: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ"]
		var roman: String = romans[clampi(tier - 1, 0, 2)]
		slots_out.append({
			"key": "ins:%d" % uid,
			"kind": "inscription",
			"id": String(ins.kind),
			"uid": uid,
			"icon_id": "ins_" + String(ins.kind),
			"name": "%s · %s阶" % [String(ins.name), roman],
			"category": "gear",
			"rarity": rarity,
			"tier": tier,
			"qty": 1,
			"owner": owner_id,
			"owner_name": owner_name,
			"owner_locked": bool(ins.get("owner_locked", false)),
			"sellable": owner_id.is_empty(),
			"sell_unit": inscription_sell_price(st, tier),
			"short": String(ins.get("effect_text", "")),
			"desc": "%s。%s" % [String(ins.get("desc", "")), ("当前佩于 %s 兵刃之上。" % owner_name) if not owner_name.is_empty() else "当前置于刃架，可一键佩于任意成员或于万屋寄售。"],
			"usable": true,
			"use_kind": "equip_inscription",
			"use_label": "佩戴 / 拆装",
		})

	# 4. Battle Oils (from ForgeWorkshop oils)
	for oil: Dictionary in forge_snap.get("oils", []):
		var stock := int(oil.stock)
		if stock <= 0:
			continue
		var oid := String(oil.id)
		slots_out.append({
			"key": "oil:" + oid,
			"kind": "oil",
			"id": oid,
			"icon_id": "oil_" + oid,
			"name": String(oil.name),
			"category": "gear",
			"rarity": "rare" if int(oil.get("camp", 1)) >= 2 else "uncommon",
			"qty": stock,
			"sellable": false,
			"sell_unit": 0,
			"short": "%s（%d 胜场）" % [String(oil.effect_text), int(oil.charges)],
			"desc": CopyCatalog.FEEDBACK["oil_bag_desc_fmt"] % [String(oil.desc), Glossary.team_name(0), Glossary.team_name(1)],
			"usable": true,
			"use_kind": "apply_oil",
			"use_label": "涂抹出征队",
			"apply_actions": oil.get("apply_actions", []),
		})

	# Counts per category & curio/keepsake collection progress
	var counts := {"all": 0, "materials": 0, "supplies": 0, "gifts": 0, "curios": 0, "keepsakes": 0, "gear": 0}
	for s: Dictionary in slots_out:
		if int(s.qty) > 0:
			counts["all"] = int(counts["all"]) + 1
			var cat := String(s.category)
			counts[cat] = int(counts.get(cat, 0)) + 1

	var curio_total := curio_defs().size()
	var curio_disc := 0
	var disc_list: Array = inv.discovered
	for cdef: Dictionary in curio_defs():
		if disc_list.has(String(cdef.id)):
			curio_disc += 1

	var disp_curio_entries: Array = []
	for cid: String in curio_disp:
		var cdef := item_def(cid)
		var fx: Dictionary = CURIO_DISPLAY_EFFECTS.get(cid, {})
		var is_s := in_season_disp.has(cid)
		var fx_txt := String(fx.get("label", ""))
		if is_s and not fx_txt.is_empty():
			fx_txt += "（当令×2）"
		disp_curio_entries.append({
			"id": cid,
			"name": String(cdef.get("name", cid)),
			"icon_id": cid,
			"rarity": String(cdef.get("rarity", "rare")),
			"effect_text": fx_txt,
			"in_season": is_s,
		})

	var charms: Dictionary = inv.charms
	return {
		"slots": slots_out,
		"counts": counts,
		"charms": {
			"fortune_wins": int(charms.get("fortune_wins", 0)),
			"edict_wins": int(charms.get("edict_wins", 0)),
			"drum_wins": int(charms.get("drum_wins", 0)),
			"temper_ready": int(charms.get("temper_ready", 0)),
		},
		"curio_discovered": curio_disc,
		"curio_total": curio_total,
		"displayed_curios": curio_disp,
		"displayed_curio_entries": disp_curio_entries,
		"curio_max_displayed": MAX_DISPLAYED_CURIOS,
		"curio_active_sets": curio_bon.active_sets,
		"curio_bonus_summary": curio_bon.summary,
		"unseen_count": int(unseen_by_cat["all"]),
		"unseen_by_category": unseen_by_cat,
		"keepsake_count": ks_owned.size(),
		"keepsake_total": CampNpcs.Keepsakes.KEEPSAKES.size(),
		"keepsake_max_equipped": CampNpcs.Keepsakes.MAX_EQUIPPED,
		"equipped_keepsakes": ks_equipped,
		"keepsake_bonus_summary": CampNpcs.Keepsakes.active_bonus_summary(st),
		"seasonal_discovered": seasonal_discovered_count(st),
		"seasonal_total": seasonal_item_defs().size(),
		"seasonal_discovered_ids": seasonal_discovered_ids(st),
		"discovered": (inv.discovered as Array).duplicate(),
		"proprietor": _proprietor_snapshot(st),
		"team_oils": forge_snap.get("team_oils", []),
		"targets": forge_snap.get("targets", []),
		"used_total": int((inv.stats as Dictionary).get("used_total", 0)),
		"curios_found": int((inv.stats as Dictionary).get("curios_found", 0)),
	}


static func snapshot_shop(model) -> Dictionary:
	var st: Dictionary = model.state
	var camp := maxi(1, int(st.get("camp", 1)))
	var day_n: int = model.journey_day()
	var sh := _read_shop(st)
	var raw_offers := _read_daily_offers(st, sh, day_n)
	var gold := int(st.get("gold", 0))
	var forge_block := ForgeWorkshop._read_block(st)

	# 1. Daily Rotating Offers
	var daily_out: Array = []
	for i in raw_offers.size():
		var row: Dictionary = raw_offers[i]
		var kind := String(row.kind)
		var tid := String(row.target_id)
		var qty := int(row.qty)
		var stock := int(row.stock)
		var bought := int(row.bought)
		var rem := maxi(0, stock - bought)
		var disc := int(row.discount_pct)
		var price := buy_price_of(st, int(row.base_price), disc)
		var orig_price := buy_price_of(st, int(row.base_price), 0)
		var label := tid
		var icon_id := tid
		var rarity := "common"
		var short_txt := ""
		var desc_txt := ""
		var extra_block := ""
		var season_tag := ""
		if kind == "material":
			label = "%s ×%d" % [Data.material_name(tid), qty]
			icon_id = tid
			rarity = "common" if tid == "wood" else "uncommon"
			short_txt = "今日特惠资材包"
			desc_txt = "折价补货 %d 份%s，立买立入库。" % [qty, Data.material_name(tid)]
		elif kind == "oil":
			var odef := ForgeWorkshop.oil_def(tid)
			label = String(odef.get("name", tid))
			icon_id = "oil_" + tid
			rarity = "rare" if int(odef.get("camp", 1)) >= 2 else "uncommon"
			short_txt = String(odef.get("effect_text", "战备药油"))
			desc_txt = String(odef.get("desc", ""))
			if int((forge_block.oils as Dictionary).get(tid, 0)) >= ForgeWorkshop.OIL_STOCK_CAP:
				extra_block = "该药油库存已满（%d/%d）" % [ForgeWorkshop.OIL_STOCK_CAP, ForgeWorkshop.OIL_STOCK_CAP]
		else:
			var idef := item_def(tid)
			label = String(idef.get("name", tid))
			icon_id = tid
			rarity = String(idef.get("rarity", "common"))
			short_txt = String(idef.get("short", ""))
			desc_txt = String(idef.get("desc", ""))
			season_tag = season_tag_for(idef)
			if item_qty(st, tid) >= MAX_STACK:
				extra_block = "行囊该物已满"
		var reason := ""
		if rem <= 0:
			reason = "今日已售罄"
		elif not extra_block.is_empty():
			reason = extra_block
		elif gold < price:
			reason = "还差 %d 金币" % (price - gold)
		daily_out.append({
			"slot": i,
			"kind": kind,
			"target_id": tid,
			"icon_id": icon_id,
			"name": label,
			"qty": qty,
			"rarity": rarity,
			"season_tag": season_tag,
			"discount_pct": disc,
			"price": price,
			"orig_price": orig_price,
			"stock": stock,
			"remaining": rem,
			"short": short_txt,
			"desc": desc_txt,
			"action": {"ok": reason.is_empty(), "reason": reason},
		})

	# 2. Permanent Staples Shelf
	var staples_out: Array = []
	for entry: Dictionary in ITEMS:
		if not bool(entry.get("staple", false)):
			continue
		var iid := String(entry.id)
		var req_camp := int(entry.camp)
		var unlocked := camp >= req_camp
		var price := item_buy_price(st, iid, 0)
		var owned := item_qty(st, iid)
		var desc_txt := String(entry.desc)
		if String(entry.use_kind) == "open_wood":
			desc_txt = CopyCatalog.FEEDBACK["timber_bundle_desc_fmt"] % wood_bundle_amount(camp)
		var reason := ""
		if not unlocked:
			reason = "营火 Lv.%d 进货" % req_camp
		elif owned >= MAX_STACK:
			reason = "行囊该物已满"
		elif gold < price:
			reason = "还差 %d 金币" % (price - gold)
		staples_out.append({
			"id": iid,
			"icon_id": iid,
			"name": String(entry.name),
			"category": String(entry.category),
			"rarity": String(entry.rarity),
			"camp": req_camp,
			"unlocked": unlocked,
			"price": price,
			"owned": owned,
			"short": String(entry.short),
			"desc": desc_txt,
			"action": {"ok": reason.is_empty(), "reason": reason},
		})

	# 3. Consignment Sellable Rows (curios first, then gifts/supplies, then materials, then unequipped inscriptions)
	var sell_out: Array = []
	var dup_curio_gold := 0
	var dup_curio_count := 0
	for cat_filter in ["curios", "gifts", "supplies"]:
		for entry: Dictionary in ITEMS:
			if String(entry.category) != cat_filter:
				continue
			var iid := String(entry.id)
			var qty := item_qty(st, iid)
			if qty <= 0:
				continue
			var sell_chk := can_sell_item_qty(st, iid, 1)
			var max_sell := int(sell_chk.max_qty)
			var unit_p := item_sell_price(st, iid)
			if cat_filter == "curios" and qty > 1 and not is_item_locked(st, iid):
				dup_curio_count += (qty - 1)
				dup_curio_gold += (qty - 1) * unit_p
			if max_sell <= 0:
				continue
			var short_sell := ("床之间陈设中 · 留 1 件，余 %d 件可售" % max_sell) if is_curio_displayed(st, iid) else String(entry.short)
			sell_out.append({
				"key": "item:" + iid,
				"kind": "item",
				"id": iid,
				"icon_id": iid,
				"name": String(entry.name),
				"category": cat_filter,
				"rarity": String(entry.rarity),
				"qty": max_sell,
				"unit_price": unit_p,
				"short": short_sell,
			})
	for mid: String in ["wood", "iron", "hide", "dust", "ash", "amber"]:
		var amt: int = int(st.wood) if mid == "wood" else int(model.material_amount(mid))
		if amt <= 0:
			continue
		sell_out.append({
			"key": "mat:" + mid,
			"kind": "material",
			"id": mid,
			"icon_id": mid,
			"name": Data.material_name(mid),
			"category": "materials",
			"rarity": "common" if mid == "wood" else "uncommon",
			"qty": amt,
			"unit_price": material_sell_price(st, mid),
			"short": "富余资材按时价回收",
		})
	var forge_snap: Dictionary = ForgeWorkshop.snapshot(model)
	for ins: Dictionary in forge_snap.get("rack", []):
		if not String(ins.get("owner", "")).is_empty():
			continue
		var uid := int(ins.uid)
		var tier := int(ins.tier)
		var romans_s: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ"]
		var roman: String = romans_s[clampi(tier - 1, 0, 2)]
		sell_out.append({
			"key": "ins:%d" % uid,
			"kind": "inscription",
			"id": String(ins.kind),
			"uid": uid,
			"icon_id": "ins_" + String(ins.kind),
			"name": "%s · %s阶" % [String(ins.name), roman],
			"category": "gear",
			"rarity": "uncommon" if tier == 1 else ("rare" if tier == 2 else "epic"),
			"qty": 1,
			"unit_price": inscription_sell_price(st, tier),
			"short": String(ins.get("effect_text", "")),
		})

	var rc := restock_cost(st)
	var r_used := int(sh.get("restock_count", 0))
	var r_reason := ""
	if r_used >= MAX_DAILY_RESTOCKS:
		r_reason = "今日已招货 %d 次，明日再上新" % MAX_DAILY_RESTOCKS
	elif gold < rc:
		r_reason = "还差 %d 金币" % (rc - gold)

	return {
		"day": day_n,
		"camp": camp,
		"gold": gold,
		"daily": daily_out,
		"staples": staples_out,
		"sell_rows": sell_out,
		"dup_curio_count": dup_curio_count,
		"dup_curio_gold": dup_curio_gold,
		"restock": {
			"cost": rc,
			"used": r_used,
			"max": MAX_DAILY_RESTOCKS,
			"ok": r_reason.is_empty(),
			"reason": r_reason,
		},
		"proprietor": _proprietor_snapshot(st),
		"stats": (sh.get("stats", {}) as Dictionary).duplicate(true),
	}


static func _proprietor_snapshot(state: Dictionary) -> Dictionary:
	var lv := proprietor_bond_level(state)
	return {
		"id": PROPRIETOR_NPC_ID,
		"name": Glossary.npc_name(PROPRIETOR_NPC_ID),
		"title": Glossary.npc_title(PROPRIETOR_NPC_ID),
		"bond_level": lv,
		"bond_title": CampNpcs.bond_title(lv),
		"buy_discount_pct": buy_discount_pct(state),
		"sell_bonus_pct": sell_bonus_pct(state),
	}
