extends RefCounted
## 「器物卷」全仓物品图鉴目录与状态投影适配器（Codex 7.0）
## 零跨分支硬依赖：与 BagShop（24 款补给/礼盒/珍玩/四时风物）、GameData（7 种资材）、
## ForgeWorkshop（6 款刀铭 + 4 款战备药油）共 45 件物品 100% 对齐，
## 运行时直接读取 presentation.bag / presentation.forge / presentation.material_rows 实时推导
## 「持有（owned）/ 曾得（discovered）/ 未拥（unowned）」三阶收录态与当前持有数、估值、来源线索。

const Data = preload("res://scripts/models/game_data.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")
const CopyCatalog = preload("res://scripts/contracts/copy_catalog.gd")

const CATEGORY_ORDER := ["all", "materials", "supplies", "gifts", "curios", "gear"]
const CATEGORY_LABELS := {
	"all": "全部",
	"materials": "资材",
	"supplies": "补给",
	"gifts": "礼盒",
	"curios": "珍玩",
	"gear": "兵装",
}
const SEASON_NAMES := ["春", "夏", "秋", "冬"]

const RARITY_LABELS := {
	"common": "凡品",
	"uncommon": "雅物",
	"rare": "名品",
	"epic": "秘珍",
}
const RARITY_COLORS := {
	"common": Color("7d6b56"),
	"uncommon": Color("466b43"),
	"rare": Color("486d8f"),
	"epic": Color("a8422b"),
}

## 全仓 41 件标准器物目录（与 BagShop / ForgeWorkshop / Data.MATERIALS / ItemIcons 1:1 对齐）
const CATALOG := [
	# ── 资材（7）──
	{"id": "wood", "kind": "material", "icon_id": "wood", "name": Glossary.RESOURCES["wood"], "category": "materials", "rarity": "common",
		"source": "营地伐木场产出 · 远征战利", "jump": "bag",
		"short": "营地扩建与游侠兵装基础资材",
		"desc": CopyCatalog.MATERIAL_DESCS["wood"]},
	{"id": "iron", "kind": "material", "icon_id": "iron", "name": Glossary.RESOURCES["iron"], "category": "materials", "rarity": "uncommon",
		"source": "招募重卫/祈师后营地产出 · 熔炉转料", "jump": "forge",
		"short": "守卫系强化与营火扩建核心料",
		"desc": CopyCatalog.MATERIAL_DESCS["iron"]},
	{"id": "hide", "kind": "material", "icon_id": "hide", "name": Glossary.RESOURCES["hide"], "category": "materials", "rarity": "uncommon",
		"source": "招募刺客后营地产出 · 熔炉转料", "jump": "forge",
		"short": "刺客轻甲与疾风铭所需皮革",
		"desc": CopyCatalog.MATERIAL_DESCS["hide"]},
	{"id": "dust", "kind": "material", "icon_id": "dust", "name": Glossary.RESOURCES["dust"], "category": "materials", "rarity": "uncommon",
		"source": "招募法师后营地产出 · 熔炉转料", "jump": "forge",
		"short": "术士法杖与星晶刀铭魔导粉",
		"desc": CopyCatalog.MATERIAL_DESCS["dust"]},
	{"id": "ash", "kind": "material", "icon_id": "ash", "name": Glossary.RESOURCES["ash"], "category": "materials", "rarity": "uncommon",
		"source": "招募统帅/祈师后营地产出 · 熔炉转料", "jump": "forge",
		"short": "祈师强化与破阵油材料",
		"desc": CopyCatalog.MATERIAL_DESCS["ash"]},
	{"id": "amber", "kind": "material", "icon_id": "amber", "name": Glossary.RESOURCES["amber"], "category": "materials", "rarity": "uncommon",
		"source": "招募重装/前锋后营地产出 · 熔炉转料", "jump": "forge",
		"short": "护甲蜡与重甲打造材料",
		"desc": CopyCatalog.MATERIAL_DESCS["amber"]},
	{"id": "metal", "kind": "material", "icon_id": "metal", "name": Glossary.RESOURCES["metals"], "category": "materials", "rarity": "epic",
		"source": "星台周期凝结 · 区域决斗首通", "jump": "bag",
		"short": "突破与终阶觉醒稀缺材料",
		"desc": CopyCatalog.MATERIAL_DESCS["metal"]},

	# ── 消耗补给（12：常备 10 + 四时 2）──
	{"id": "timber_bundle", "kind": "item", "icon_id": "timber_bundle", "name": Glossary.ITEMS["timber_bundle"], "category": "supplies", "rarity": "common",
		"camp": 1, "buy_base": 56, "sell_base": 22, "source": "万屋常备 · 营火 Lv.1", "jump": "shop",
		"short": "打开立即获得木材（随营火成长）",
		"desc": CopyCatalog.ITEM_DESCS["timber_bundle"]},
	{"id": "sandglass", "kind": "item", "icon_id": "sandglass", "name": Glossary.ITEMS["sandglass"], "category": "supplies", "rarity": "rare",
		"camp": 1, "buy_base": 140, "sell_base": 58, "source": "万屋常备 · 营火 Lv.1", "jump": "shop",
		"short": "立刻收取 30 分钟营地产出",
		"desc": CopyCatalog.ITEM_DESCS["sandglass"]},
	{"id": "fortune_omamori", "kind": "item", "icon_id": "fortune_omamori", "name": Glossary.ITEMS["fortune_omamori"], "category": "supplies", "rarity": "rare",
		"camp": 1, "buy_base": 130, "sell_base": 54, "source": "万屋常备 · 营火 Lv.1", "jump": "shop",
		"short": "接下来 3 场远征胜利金币与木材 +35%",
		"desc": CopyCatalog.ITEM_DESCS["fortune_omamori"]},
	{"id": "artisan_crate", "kind": "item", "icon_id": "artisan_crate", "name": Glossary.ITEMS["artisan_crate"], "category": "supplies", "rarity": "rare",
		"camp": 2, "buy_base": 180, "sell_base": 76, "source": "万屋常备 · 营火 Lv.2", "jump": "shop",
		"short": "五种专属材料各 +4",
		"desc": CopyCatalog.ITEM_DESCS["artisan_crate"]},
	{"id": "reroll_talisman", "kind": "item", "icon_id": "reroll_talisman", "name": Glossary.ITEMS["reroll_talisman"], "category": "supplies", "rarity": "rare",
		"camp": 2, "buy_base": 160, "sell_base": 68, "source": "万屋常备 · 营火 Lv.2", "jump": "shop",
		"short": "免费重掷成员三项天赋",
		"desc": CopyCatalog.ITEM_DESCS["reroll_talisman"]},
	{"id": "swift_edict", "kind": "item", "icon_id": "swift_edict", "name": Glossary.ITEMS["swift_edict"], "category": "supplies", "rarity": "epic",
		"camp": 3, "buy_base": 220, "sell_base": 92, "source": "万屋常备 · 营火 Lv.3", "jump": "shop",
		"short": "3 场胜局附赠材料，珍玩掉率翻倍",
		"desc": CopyCatalog.ITEM_DESCS["swift_edict"]},
	{"id": "temper_sand", "kind": "item", "icon_id": "temper_sand", "name": Glossary.ITEMS["temper_sand"], "category": "supplies", "rarity": "rare",
		"camp": 2, "buy_base": 176, "sell_base": 72, "source": "万屋常备 · 营火 Lv.2", "jump": "forge",
		"short": "下次打造或升阶刀铭省半料（叠 3）",
		"desc": CopyCatalog.ITEM_DESCS["temper_sand"]},
	{"id": "weather_incense", "kind": "item", "icon_id": "weather_incense", "name": Glossary.ITEMS["weather_incense"], "category": "supplies", "rarity": "common",
		"camp": 1, "buy_base": 96, "sell_base": 38, "source": "万屋常备 · 营火 Lv.1", "jump": "bag",
		"short": "顺应营地当下晴雨霜雪赐予资材",
		"desc": CopyCatalog.ITEM_DESCS["weather_incense"]},
	{"id": "recruit_invite", "kind": "item", "icon_id": "recruit_invite", "name": Glossary.ITEMS["recruit_invite"], "category": "supplies", "rarity": "rare",
		"camp": 1, "buy_base": 152, "sell_base": 62, "source": "万屋常备 · 营火 Lv.1", "jump": "camp",
		"short": "招贤馆免费换批，保底「出众」旅人",
		"desc": CopyCatalog.ITEM_DESCS["recruit_invite"]},
	{"id": "war_drum_order", "kind": "item", "icon_id": "war_drum_order", "name": Glossary.ITEMS["war_drum_order"], "category": "supplies", "rarity": "epic",
		"camp": 2, "buy_base": 168, "sell_base": 68, "source": "万屋常备 · 营火 Lv.2", "jump": "expedition",
		"short": "3 场胜局护住剑油耐久不消耗",
		"desc": CopyCatalog.ITEM_DESCS["war_drum_order"]},
	{"id": "osmanthus_sake", "kind": "item", "icon_id": "osmanthus_sake", "name": Glossary.ITEMS["osmanthus_sake"], "category": "supplies", "rarity": "rare",
		"season": 2, "camp": 1, "buy_base": 145, "sell_base": 60, "source": "秋季万屋每日特惠 · 秋季礼仪", "jump": "shop",
		"short": "秋季限定 · 收 20 分钟产出 + 招财 2 场",
		"desc": CopyCatalog.ITEM_DESCS["osmanthus_sake"]},
	{"id": "yuzu_brazier_pack", "kind": "item", "icon_id": "yuzu_brazier_pack", "name": Glossary.ITEMS["yuzu_brazier_pack"], "category": "supplies", "rarity": "rare",
		"season": 3, "camp": 1, "buy_base": 145, "sell_base": 60, "source": "冬季万屋每日特惠 · 冬季礼仪", "jump": "shop",
		"short": "冬季限定 · 得木材材料 + 寻珍 2 场",
		"desc": CopyCatalog.ITEM_DESCS["yuzu_brazier_pack"]},

	# ── 邻里礼盒（6：常备 4 + 四时 2）──
	{"id": "uji_tea_box", "kind": "item", "icon_id": "uji_tea_box", "name": Glossary.ITEMS["uji_tea_box"], "category": "gifts", "rarity": "common",
		"camp": 1, "buy_base": 80, "sell_base": 32, "source": "万屋常备 · 营火 Lv.1", "jump": "shop",
		"short": "任意邻里情谊 +30（不占每日次数）",
		"desc": CopyCatalog.ITEM_DESCS["uji_tea_box"]},
	{"id": "wagashi_box", "kind": "item", "icon_id": "wagashi_box", "name": Glossary.ITEMS["wagashi_box"], "category": "gifts", "rarity": "uncommon",
		"camp": 1, "buy_base": 110, "sell_base": 46, "source": "万屋常备 · 营火 Lv.1", "jump": "shop",
		"short": "任意邻里情谊 +38",
		"desc": CopyCatalog.ITEM_DESCS["wagashi_box"]},
	{"id": "whetstone_gift", "kind": "item", "icon_id": "whetstone_gift", "name": Glossary.ITEMS["whetstone_gift"], "category": "gifts", "rarity": "uncommon",
		"camp": 2, "buy_base": 120, "sell_base": 50, "source": "万屋常备 · 营火 Lv.2", "jump": "shop",
		"short": "情谊 +30（匠师武人 +48）",
		"desc": CopyCatalog.ITEM_DESCS["whetstone_gift"]},
	{"id": "carved_inu", "kind": "item", "icon_id": "carved_inu", "name": Glossary.ITEMS["carved_inu"], "category": "gifts", "rarity": "epic",
		"camp": 4, "buy_base": 230, "sell_base": 96, "source": "万屋常备 · 营火 Lv.4", "jump": "shop",
		"short": "任意邻里情谊 +60",
		"desc": CopyCatalog.ITEM_DESCS["carved_inu"]},
	{"id": "sakura_mochi", "kind": "item", "icon_id": "sakura_mochi", "name": Glossary.ITEMS["sakura_mochi"], "category": "gifts", "rarity": "uncommon",
		"season": 0, "camp": 1, "buy_base": 105, "sell_base": 44, "source": "春季万屋每日特惠 · 花见樱祭", "jump": "shop",
		"short": "春季限定 · 情谊 +36（春季 +52）",
		"desc": CopyCatalog.ITEM_DESCS["sakura_mochi"]},
	{"id": "furin_chime", "kind": "item", "icon_id": "furin_chime", "name": Glossary.ITEMS["furin_chime"], "category": "gifts", "rarity": "uncommon",
		"season": 1, "camp": 1, "buy_base": 110, "sell_base": 46, "source": "夏季万屋每日特惠 · 夏祭花火", "jump": "shop",
		"short": "夏季限定 · 情谊 +36（夏季 +52）",
		"desc": CopyCatalog.ITEM_DESCS["furin_chime"]},

	# ── 风雅珍玩（10：远征古器 6 + 四时珍玩 4）──
	{"id": "celadon_censer", "kind": "item", "icon_id": "celadon_censer", "name": Glossary.ITEMS["celadon_censer"], "category": "curios", "rarity": "uncommon",
		"camp": 1, "buy_base": 240, "sell_base": 105, "source": "全地区远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["celadon_censer"]},
	{"id": "makie_inro", "kind": "item", "icon_id": "makie_inro", "name": Glossary.ITEMS["makie_inro"], "category": "curios", "rarity": "uncommon",
		"camp": 1, "buy_base": 300, "sell_base": 135, "source": "全地区远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["makie_inro"]},
	{"id": "brocade_tea_jar", "kind": "item", "icon_id": "brocade_tea_jar", "name": Glossary.ITEMS["brocade_tea_jar"], "category": "curios", "rarity": "rare",
		"camp": 2, "buy_base": 440, "sell_base": 195, "source": "第 2 地区起远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["brocade_tea_jar"]},
	{"id": "amber_netsuke", "kind": "item", "icon_id": "amber_netsuke", "name": Glossary.ITEMS["amber_netsuke"], "category": "curios", "rarity": "rare",
		"camp": 3, "buy_base": 540, "sell_base": 240, "source": "第 3 地区起远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["amber_netsuke"]},
	{"id": "ancient_mirror", "kind": "item", "icon_id": "ancient_mirror", "name": Glossary.ITEMS["ancient_mirror"], "category": "curios", "rarity": "epic",
		"camp": 4, "buy_base": 760, "sell_base": 340, "source": "第 4 地区起远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["ancient_mirror"]},
	{"id": "gold_leaf_fan", "kind": "item", "icon_id": "gold_leaf_fan", "name": Glossary.ITEMS["gold_leaf_fan"], "category": "curios", "rarity": "epic",
		"camp": 5, "buy_base": 960, "sell_base": 430, "source": "第 5 地区起远征掉落 · 万屋特惠摊", "jump": "expedition",
		"short": "可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["gold_leaf_fan"]},
	{"id": "sakura_branch_fan", "kind": "item", "icon_id": "sakura_branch_fan", "name": Glossary.ITEMS["sakura_branch_fan"], "category": "curios", "rarity": "rare",
		"season": 0, "camp": 1, "buy_base": 380, "sell_base": 168, "source": "春季远征 · 春季万屋或花见樱祭", "jump": "expedition",
		"short": "春季珍玩 · 可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["sakura_branch_fan"]},
	{"id": "firefly_lantern", "kind": "item", "icon_id": "firefly_lantern", "name": Glossary.ITEMS["firefly_lantern"], "category": "curios", "rarity": "rare",
		"season": 1, "camp": 1, "buy_base": 420, "sell_base": 185, "source": "夏季远征 · 夏季万屋或夏祭花火", "jump": "expedition",
		"short": "夏季珍玩 · 可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["firefly_lantern"]},
	{"id": "maple_comb", "kind": "item", "icon_id": "maple_comb", "name": Glossary.ITEMS["maple_comb"], "category": "curios", "rarity": "rare",
		"season": 2, "camp": 1, "buy_base": 460, "sell_base": 205, "source": "秋季远征 · 秋季万屋或百鬼夜", "jump": "expedition",
		"short": "秋季珍玩 · 可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["maple_comb"]},
	{"id": "snow_crystal_jade", "kind": "item", "icon_id": "snow_crystal_jade", "name": Glossary.ITEMS["snow_crystal_jade"], "category": "curios", "rarity": "epic",
		"season": 3, "camp": 1, "buy_base": 620, "sell_base": 275, "source": "冬季远征 · 冬季万屋或除夜守岁", "jump": "expedition",
		"short": "冬季珍玩 · 可收藏或在万屋高价出售",
		"desc": CopyCatalog.ITEM_DESCS["snow_crystal_jade"]},

	# ── 兵装锻件与战备药油（10：6 实体刀铭 + 4 战备药油）──
	{"id": "ins_ironwall", "kind": "inscription", "forge_kind": "ironwall", "icon_id": "ins_ironwall", "name": Glossary.INSCRIPTIONS["ironwall"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 铁锭 + 琥珀铭刻", "jump": "forge",
		"short": "重甲护体 · 提升生命与护甲（Ⅰ~Ⅲ阶）",
		"desc": CopyCatalog.INSCRIPTION_DESCS["ironwall"]},
	{"id": "ins_gale", "kind": "inscription", "forge_kind": "gale", "icon_id": "ins_gale", "name": Glossary.INSCRIPTIONS["gale"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 兽皮 + 木材铭刻", "jump": "forge",
		"short": "轻锋疾进 · 缩短攻速间隔与移速",
		"desc": CopyCatalog.INSCRIPTION_DESCS["gale"]},
	{"id": "ins_farshot", "kind": "inscription", "forge_kind": "farshot", "icon_id": "ins_farshot", "name": Glossary.INSCRIPTIONS["farshot"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 木材 + 星尘铭刻", "jump": "forge",
		"short": "远望贯空 · 延展射程与攻击",
		"desc": CopyCatalog.INSCRIPTION_DESCS["farshot"]},
	{"id": "ins_ember", "kind": "inscription", "forge_kind": "ember", "icon_id": "ins_ember", "name": Glossary.INSCRIPTIONS["ember"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 星尘 + 铁锭铭刻", "jump": "forge",
		"short": "炽焰广域 · 强化攻击与法术溅射",
		"desc": CopyCatalog.INSCRIPTION_DESCS["ember"]},
	{"id": "ins_poise", "kind": "inscription", "forge_kind": "poise", "icon_id": "ins_poise", "name": Glossary.INSCRIPTIONS["poise"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 灵灰 + 兽皮铭刻", "jump": "forge",
		"short": "收势凌厉 · 缩短后摇与攻击增幅",
		"desc": CopyCatalog.INSCRIPTION_DESCS["poise"]},
	{"id": "ins_vow", "kind": "inscription", "forge_kind": "vow", "icon_id": "ins_vow", "name": Glossary.INSCRIPTIONS["vow"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊 · 琥珀 + 灵灰铭刻", "jump": "forge",
		"short": "攻守兼修 · 均衡增益生命与攻击",
		"desc": CopyCatalog.INSCRIPTION_DESCS["vow"]},
	{"id": "oil_whetstone", "kind": "oil", "oil_id": "whetstone", "icon_id": "oil_whetstone", "name": Glossary.OILS["whetstone"], "category": "gear", "rarity": "uncommon",
		"camp": 1, "source": "兵装锻坊调配 · 万屋特惠", "jump": "forge",
		"short": "全队攻击 +14%（按胜场计次）",
		"desc": CopyCatalog.OIL_DESCS["whetstone"]},
	{"id": "oil_ironwax", "kind": "oil", "oil_id": "ironwax", "icon_id": "oil_ironwax", "name": Glossary.OILS["ironwax"], "category": "gear", "rarity": "uncommon",
		"camp": 1, "source": "兵装锻坊调配 · 万屋特惠", "jump": "forge",
		"short": "全队生命 +16% · 护甲 +4",
		"desc": CopyCatalog.OIL_DESCS["ironwax"]},
	{"id": "oil_windbalm", "kind": "oil", "oil_id": "windbalm", "icon_id": "oil_windbalm", "name": Glossary.OILS["windbalm"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊调配 · 营火 Lv.2", "jump": "forge",
		"short": "出手间隔 −10% · 移速 +0.2",
		"desc": CopyCatalog.OIL_DESCS["windbalm"]},
	{"id": "oil_vermilion", "kind": "oil", "oil_id": "vermilion", "icon_id": "oil_vermilion", "name": Glossary.OILS["vermilion"], "category": "gear", "rarity": "rare",
		"camp": 2, "source": "兵装锻坊调配 · 营火 Lv.2", "jump": "forge",
		"short": "全队攻防 +12% · 射程 +0.2",
		"desc": CopyCatalog.OIL_DESCS["vermilion"]},
]


static func total_count() -> int:
	return CATALOG.size()


static func resolve_entries(presentation: Dictionary) -> Array[Dictionary]:
	var bag: Dictionary = presentation.get("bag", {})
	var forge: Dictionary = presentation.get("forge", {})

	# 1. Build live lookup maps from BagShop.snapshot_bag(), ForgeWorkshop.snapshot(), and base presentation
	var slot_by_id := {}
	var discovered_map := {}
	for d_id in bag.get("discovered", []):
		discovered_map[String(d_id)] = true
	for s_id in bag.get("seasonal_discovered_ids", []):
		discovered_map[String(s_id)] = true

	var ins_counts := {}
	var ins_max_tier := {}
	var ins_owners := {}
	for sl in bag.get("slots", []):
		var slot: Dictionary = sl
		var skind := String(slot.get("kind", ""))
		var sid := String(slot.get("id", ""))
		if skind == "inscription":
			ins_counts[sid] = int(ins_counts.get(sid, 0)) + 1
			ins_max_tier[sid] = maxi(int(ins_max_tier.get(sid, 0)), int(slot.get("tier", 1)))
			var own := String(slot.get("owner_name", ""))
			if not own.is_empty() and not ins_owners.has(sid):
				ins_owners[sid] = own
		elif skind == "oil":
			slot_by_id["oil_" + sid] = slot
		else:
			slot_by_id[sid] = slot

	# Also read ForgeWorkshop snapshot directly (covers equipped/rack inscriptions and active team oils)
	for ins in forge.get("rack", []):
		var row: Dictionary = ins
		var kind := String(row.get("kind", ""))
		if not ins_counts.has(kind):
			ins_counts[kind] = 0
		if bag.is_empty():
			ins_counts[kind] = int(ins_counts.get(kind, 0)) + 1
		ins_max_tier[kind] = maxi(int(ins_max_tier.get(kind, 0)), int(row.get("tier", 1)))
		var own := String(row.get("owner_name", ""))
		if not own.is_empty() and not ins_owners.has(kind):
			ins_owners[kind] = own

	var oil_stocks := {}
	for oil in forge.get("oils", []):
		var orow: Dictionary = oil
		var oid := String(orow.get("id", ""))
		oil_stocks[oid] = maxi(int(oil_stocks.get(oid, 0)), int(orow.get("stock", 0)))
	for toil in forge.get("team_oils", []):
		var trow: Dictionary = toil
		var oid := String(trow.get("id", ""))
		if not oid.is_empty() and int(trow.get("charges", 0)) > 0:
			discovered_map["oil_" + oid] = true

	# Fallback material quantities from base GameModel.snapshot() (works even without bag_shop)
	var base_mats := {
		"wood": int(presentation.get("wood", 0)),
		"metal": int(presentation.get("metals", 0)),
		"iron": int(presentation.get("iron", 0)),
	}
	for mrow in presentation.get("material_rows", []):
		var md: Dictionary = mrow
		var mid := String(md.get("id", ""))
		base_mats[mid] = maxi(int(base_mats.get(mid, 0)), int(md.get("amount", 0)))

	# 2. Project all 41 catalog entries into unified read-only Codex rows
	var out: Array[Dictionary] = []
	for i in CATALOG.size():
		var spec: Dictionary = CATALOG[i]
		if spec.id == "metal":
			spec = spec.duplicate()
			spec.desc = CopyCatalog.material_desc("metal", CopyFormat.duration_words(Data.METAL_PERIOD))
		var cid := String(spec.id)
		var kind := String(spec.kind)
		var qty := 0
		var discovered := false
		var sell_unit := int(spec.get("sell_base", 0))
		var live_desc := String(spec.desc)
		var extra_meta := ""

		if kind == "material":
			if slot_by_id.has(cid):
				var srow: Dictionary = slot_by_id[cid]
				qty = int(srow.get("qty", 0))
				sell_unit = int(srow.get("sell_unit", sell_unit))
			else:
				qty = int(base_mats.get(cid, 0))
		elif kind == "item":
			if slot_by_id.has(cid):
				var srow: Dictionary = slot_by_id[cid]
				qty = int(srow.get("qty", 0))
				sell_unit = int(srow.get("sell_unit", sell_unit))
				var dtxt := String(srow.get("desc", ""))
				if not dtxt.is_empty():
					live_desc = dtxt
			discovered = discovered_map.has(cid)
		elif kind == "inscription":
			var fkind := String(spec.get("forge_kind", ""))
			qty = int(ins_counts.get(fkind, 0))
			var mt := int(ins_max_tier.get(fkind, 0))
			if mt > 0:
				var romans: Array[String] = ["Ⅰ", "Ⅱ", "Ⅲ"]
				extra_meta = "最高 %s阶" % romans[clampi(mt - 1, 0, 2)]
				if ins_owners.has(fkind):
					extra_meta += " · %s佩带" % String(ins_owners[fkind])
		elif kind == "oil":
			var oid := String(spec.get("oil_id", ""))
			qty = int(oil_stocks.get(oid, 0))
			if slot_by_id.has(cid):
				qty = maxi(qty, int((slot_by_id[cid] as Dictionary).get("qty", 0)))
			discovered = discovered_map.has(cid)

		var state := CodexContract.STATE_OWNED if qty > 0 else (CodexContract.STATE_DISCOVERED if discovered else CodexContract.STATE_UNOWNED)
		var season_idx := int(spec.get("season", -1))
		var season_tag := ("%s季限定" % SEASON_NAMES[season_idx]) if (season_idx >= 0 and season_idx < SEASON_NAMES.size()) else ""

		out.append({
			"serial": i + 1,
			"id": cid,
			"kind": kind,
			"icon_id": String(spec.icon_id),
			"name": String(spec.name),
			"category": String(spec.category),
			"rarity": String(spec.rarity),
			"season": season_idx,
			"season_tag": season_tag,
			"qty": qty,
			"state": state,
			"owned": state == CodexContract.STATE_OWNED,
			"collected": state != CodexContract.STATE_UNOWNED,
			"sell_unit": sell_unit,
			"buy_base": int(spec.get("buy_base", 0)),
			"source": String(spec.source),
			"jump": String(spec.jump),
			"short": String(spec.short),
			"desc": live_desc,
			"extra_meta": extra_meta,
		})
	return out


static func summary_counts(entries: Array[Dictionary]) -> Dictionary:
	var owned := 0
	var discovered := 0
	var unowned := 0
	for e in entries:
		var st := String(e.get("state", CodexContract.STATE_UNOWNED))
		if st == CodexContract.STATE_OWNED:
			owned += 1
		elif st == CodexContract.STATE_DISCOVERED:
			discovered += 1
		else:
			unowned += 1
	return {
		"owned": owned,
		"discovered": discovered,
		"collected": owned + discovered,
		"unowned": unowned,
		"total": entries.size(),
	}
