extends RefCounted
## 36 位满级挚友（Lv.5「挚友」）专属收藏信物目录与双层混合效果引擎（无场景树依赖）。
## - 第一层（收藏常驻光环）：只要收进行囊即永久生效微幅轻松挂机/生活品质加成，全收集有扎实底蕴；
## - 第二层（随身佩带，最多 3 件）：激活高辨识度生活品质特技（营产/沙漏/万屋/锻造/寻珍/茶兴），少扰动战斗数值平衡。

const Glossary = preload("res://scripts/contracts/glossary.gd")

const MAX_EQUIPPED := 3
const REQUIRED_BOND_LEVEL := 5

## 36 位具名邻里专属收藏信物（顺序与 CampNpcs.NPCS 一一对应，绝不可在万屋出售）
const KEEPSAKES := [
	# ── 14 核心营地邻里 ──
	{
		"id": "ks_innkeeper_osuzu", "npc_id": "innkeeper_osuzu", "name": Glossary.KEEPSAKES["ks_innkeeper_osuzu"],
		"shape": "abacus", "pal_main": "b87a34", "pal_trim": "f4d68c",
		"quote": "「老算盘赠你，买卖更称心。」",
		"passive_key": "shop_sell_bonus", "passive_val": 0.015, "passive_text": "万屋寄售溢价 +1.5%",
		"equip_key": "shop_buy_disc", "equip_val": 0.06, "equip_text": "万屋采买折上折 −6%",
	},
	{
		"id": "ks_blacksmith_genzo", "npc_id": "blacksmith_genzo", "name": Glossary.KEEPSAKES["ks_blacksmith_genzo"],
		"shape": "stamp", "pal_main": "4c4e57", "pal_trim": "de633a",
		"quote": "「打了一辈子的铁印，敲铁省心。」",
		"passive_key": "forge_discount", "passive_val": 0.015, "passive_text": "装备强化省金 +1.5%",
		"equip_key": "forge_discount", "equip_val": 0.08, "equip_text": "装备强化再省金 +8%",
	},
	{
		"id": "ks_storyteller_soan", "npc_id": "storyteller_soan", "name": Glossary.KEEPSAKES["ks_storyteller_soan"],
		"shape": "fan", "pal_main": "d9c9a8", "pal_trim": "3e5773",
		"quote": "「这把老折扇，留你慢慢品茶。」",
		"passive_key": "camp_prod", "passive_val": 0.015, "passive_text": "营地金木产出 +1.5%",
		"equip_key": "tea_spirit_max", "equip_val": 1.0, "equip_text": "每日茶兴上限 +1",
	},
	{
		"id": "ks_shrine_kaede", "npc_id": "shrine_kaede", "name": Glossary.KEEPSAKES["ks_shrine_kaede"],
		"shape": "bell", "pal_main": "c44635", "pal_trim": "f7dc8e",
		"quote": "「清铃响处，便是功绩阁祝安。」",
		"passive_key": "metal_speed", "passive_val": 0.02, "passive_text": "星台秘银提速 +2%",
		"equip_key": "metal_speed", "equip_val": 0.15, "equip_text": "星台秘银产出提速 +15%",
	},
	{
		"id": "ks_child_komame", "npc_id": "child_komame", "name": Glossary.KEEPSAKES["ks_child_komame"],
		"shape": "pinwheel", "pal_main": "d95b43", "pal_trim": "69a874",
		"quote": "「转最快的送你，风起好运来！」",
		"passive_key": "expedition_loot", "passive_val": 0.015, "passive_text": "远征结算金木 +1.5%",
		"equip_key": "expedition_loot", "equip_val": 0.12, "equip_text": "远征结算金木 +12%",
	},
	{
		"id": "ks_watchman_tetsuzo", "npc_id": "watchman_tetsuzo", "name": Glossary.KEEPSAKES["ks_watchman_tetsuzo"],
		"shape": "lantern", "pal_main": "3f4c5e", "pal_trim": "f7c866",
		"quote": "「带盏稳火铜灯，归途不迷路。」",
		"passive_key": "sandglass_bonus", "passive_val": 0.02, "passive_text": "时之沙漏收益 +2%",
		"equip_key": "sandglass_bonus", "equip_val": 0.18, "equip_text": "时之沙漏收益 +18%",
	},
	{
		"id": "ks_pet_mikan", "npc_id": "pet_mikan", "name": Glossary.KEEPSAKES["ks_pet_mikan"],
		"shape": "cat_bell", "pal_main": "de8437", "pal_trim": "f7dc8e",
		"quote": "「喵～蹭亮的小铜铃，推给你。」",
		"passive_key": "curio_drop", "passive_val": 0.03, "passive_text": "风雅珍玩掉率 +3%",
		"equip_key": "curio_drop", "equip_val": 0.25, "equip_text": "远征风雅珍玩掉率 +25%",
	},
	{
		"id": "ks_pet_kohaku", "npc_id": "pet_kohaku", "name": Glossary.KEEPSAKES["ks_pet_kohaku"],
		"shape": "collar", "pal_main": "a8422b", "pal_trim": "e8d4ad",
		"quote": "「汪！红白结绳，留给你作伴。」",
		"passive_key": "scavenge_chance", "passive_val": 0.02, "passive_text": "远征凯旋额外特产概率 +2%",
		"equip_key": "scavenge_chance", "equip_val": 0.20, "equip_text": "远征凯旋额外衔回特产 +20%",
	},
	{
		"id": "ks_tea_maiden_hotaru", "npc_id": "tea_maiden_hotaru", "name": Glossary.KEEPSAKES["ks_tea_maiden_hotaru"],
		"shape": "hairpin", "pal_main": "db8ea0", "pal_trim": "f7e2a8",
		"quote": "「花簪沾着茶香，愿案头常芬。」",
		"passive_key": "bond_gain", "passive_val": 0.02, "passive_text": "邻里情谊增速 +2%",
		"equip_key": "bond_gain", "equip_val": 0.15, "equip_text": "全营邻里情谊获取 +15%",
	},
	{
		"id": "ks_monk_genkai", "npc_id": "monk_genkai", "name": Glossary.KEEPSAKES["ks_monk_genkai"],
		"shape": "beads", "pal_main": "5c3d28", "pal_trim": "d9ad52",
		"quote": "「檀珠一串，伴君静观星移。」",
		"passive_key": "metal_speed", "passive_val": 0.02, "passive_text": "星台秘银提速 +2%",
		"equip_key": "tea_spirit_max", "equip_val": 1.0, "equip_text": "每日茶兴上限 +1",
	},
	{
		"id": "ks_herbalist_chizuru", "npc_id": "herbalist_chizuru", "name": Glossary.KEEPSAKES["ks_herbalist_chizuru"],
		"shape": "sachet", "pal_main": "4e785a", "pal_trim": "e8d8a2",
		"quote": "「配了艾草丁香，行囊防潮驱乏。」",
		"passive_key": "mat_prod", "passive_val": 0.02, "passive_text": "营地专属材料产出 +2%",
		"equip_key": "mat_prod", "equip_val": 0.12, "equip_text": "营地五系特产材料 +12%",
	},
	{
		"id": "ks_drummer_raizo", "npc_id": "drummer_raizo", "name": Glossary.KEEPSAKES["ks_drummer_raizo"],
		"shape": "drum", "pal_main": "9e3a2b", "pal_trim": "f2e2c2",
		"quote": "「行前轻敲两下，士气战利倍增！」",
		"passive_key": "expedition_loot", "passive_val": 0.015, "passive_text": "远征结算金木 +1.5%",
		"equip_key": "expedition_loot", "equip_val": 0.12, "equip_text": "远征结算金木 +12%",
	},
	{
		"id": "ks_carpenter_tatsukichi", "npc_id": "carpenter_tatsukichi", "name": Glossary.KEEPSAKES["ks_carpenter_tatsukichi"],
		"shape": "inkpot", "pal_main": "6e482b", "pal_trim": "d6b87c",
		"quote": "「一砖一木准绳，皆在这墨斗里。」",
		"passive_key": "camp_prod", "passive_val": 0.015, "passive_text": "营地金木产出 +1.5%",
		"equip_key": "camp_prod", "equip_val": 0.10, "equip_text": "营地金木产出 +10%",
	},
	{
		"id": "ks_child_koume", "npc_id": "child_koume", "name": Glossary.KEEPSAKES["ks_child_koume"],
		"shape": "crane", "pal_main": "e6b85c", "pal_trim": "faf2de",
		"quote": "「百只里最好看的，藏进你行囊。」",
		"passive_key": "curio_drop", "passive_val": 0.03, "passive_text": "风雅珍玩掉率 +3%",
		"equip_key": "dilemma_cap", "equip_val": 1.0, "equip_text": "每日双人茶话评理 +1 次",
	},

	# ── 22 扩建与町街邻里 ──
	{
		"id": "ks_steward_kurobe", "npc_id": "steward_kurobe", "name": Glossary.KEEPSAKES["ks_steward_kurobe"],
		"shape": "key", "pal_main": "b88e3e", "pal_trim": "f7e2a8",
		"quote": "「库房副钥交你，粮木皆安稳。」",
		"passive_key": "camp_prod", "passive_val": 0.015, "passive_text": "营地金木产出 +1.5%",
		"equip_key": "camp_prod", "equip_val": 0.10, "equip_text": "营地金木产出 +10%",
	},
	{
		"id": "ks_well_goro", "npc_id": "well_goro", "name": Glossary.KEEPSAKES["ks_well_goro"],
		"shape": "teacup", "pal_main": "5c8256", "pal_trim": "d9d0b4",
		"quote": "「清井水配新茶，老竹瓢赠你！」",
		"passive_key": "camp_prod", "passive_val": 0.015, "passive_text": "营地金木产出 +1.5%",
		"equip_key": "tea_party_wood_disc", "equip_val": 4.0, "equip_text": "围炉煮茶省木 −4",
	},
	{
		"id": "ks_neighbor_oharu", "npc_id": "neighbor_oharu", "name": Glossary.KEEPSAKES["ks_neighbor_oharu"],
		"shape": "sachet", "pal_main": "3c5a78", "pal_trim": "e8dec8",
		"quote": "「七染蓝草小帕，擦拭器物正好。」",
		"passive_key": "shop_sell_bonus", "passive_val": 0.015, "passive_text": "万屋寄售溢价 +1.5%",
		"equip_key": "shop_sell_bonus", "equip_val": 0.10, "equip_text": "万屋寄售全品溢价 +10%",
	},
	{
		"id": "ks_tea_elder_moku", "npc_id": "tea_elder_moku", "name": Glossary.KEEPSAKES["ks_tea_elder_moku"],
		"shape": "teacup", "pal_main": "786350", "pal_trim": "a2c4b4",
		"quote": "「三十年老茶碗，釉色温润赠知音。」",
		"passive_key": "bond_gain", "passive_val": 0.02, "passive_text": "邻里情谊增速 +2%",
		"equip_key": "bond_gain", "equip_val": 0.15, "equip_text": "全营邻里情谊获取 +15%",
	},
	{
		"id": "ks_story_child_kanta", "npc_id": "story_child_kanta", "name": Glossary.KEEPSAKES["ks_story_child_kanta"],
		"shape": "charm", "pal_main": "a67c4e", "pal_trim": "c94635",
		"quote": "「分你小木剑，长大一起去远征！」",
		"passive_key": "bond_gain", "passive_val": 0.02, "passive_text": "邻里情谊增速 +2%",
		"equip_key": "rumor_cap", "equip_val": 1.0, "equip_text": "每日打听风声上限 +1",
	},
	{
		"id": "ks_forge_hand_shinta", "npc_id": "forge_hand_shinta", "name": Glossary.KEEPSAKES["ks_forge_hand_shinta"],
		"shape": "ore", "pal_main": "b8603c", "pal_trim": "f0b878",
		"quote": "「矿底淘的好胚，留给最铁的朋友。」",
		"passive_key": "mat_prod", "passive_val": 0.02, "passive_text": "营地专属材料产出 +2%",
		"equip_key": "mat_prod", "equip_val": 0.12, "equip_text": "营地五系特产材料 +12%",
	},
	{
		"id": "ks_sparrer_kenji", "npc_id": "sparrer_kenji", "name": Glossary.KEEPSAKES["ks_sparrer_kenji"],
		"shape": "collar", "pal_main": "dfd6c0", "pal_trim": "3e526b",
		"quote": "「切磋百场不松，绑手最稳当。」",
		"passive_key": "forge_discount", "passive_val": 0.015, "passive_text": "装备强化省金 +1.5%",
		"equip_key": "forge_discount", "equip_val": 0.08, "equip_text": "装备强化再省金 +8%",
	},
	{
		"id": "ks_snow_worker_yohei", "npc_id": "snow_worker_yohei", "name": Glossary.KEEPSAKES["ks_snow_worker_yohei"],
		"shape": "inkpot", "pal_main": "4a3d35", "pal_trim": "e88342",
		"quote": "「大雪封路不怕，炉火烧到天明。」",
		"passive_key": "sandglass_bonus", "passive_val": 0.02, "passive_text": "时之沙漏收益 +2%",
		"equip_key": "sandglass_bonus", "equip_val": 0.18, "equip_text": "时之沙漏收益 +18%",
	},
	{
		"id": "ks_snow_child_yuki", "npc_id": "snow_child_yuki", "name": Glossary.KEEPSAKES["ks_snow_child_yuki"],
		"shape": "crane", "pal_main": "cfe4f2", "pal_trim": "d95b43",
		"quote": "「不化的雪兔子，揣兜里凉丝丝！」",
		"passive_key": "curio_drop", "passive_val": 0.03, "passive_text": "风雅珍玩掉率 +3%",
		"equip_key": "curio_drop", "equip_val": 0.25, "equip_text": "远征风雅珍玩掉率 +25%",
	},
	{
		"id": "ks_leaf_woman_akine", "npc_id": "leaf_woman_akine", "name": Glossary.KEEPSAKES["ks_leaf_woman_akine"],
		"shape": "fan", "pal_main": "b8442a", "pal_trim": "f2c97d",
		"quote": "「最红的秋枫，夹在账簿里正合适。」",
		"passive_key": "bond_gain", "passive_val": 0.02, "passive_text": "邻里情谊增速 +2%",
		"equip_key": "tea_party_wood_disc", "equip_val": 4.0, "equip_text": "围炉煮茶省木 −4",
	},
	{
		"id": "ks_taiko_master_jin", "npc_id": "taiko_master_jin", "name": Glossary.KEEPSAKES["ks_taiko_master_jin"],
		"shape": "drum", "pal_main": "c49a5c", "pal_trim": "8c362a",
		"quote": "「十场祭典好鼓槌，赠予知音。」",
		"passive_key": "expedition_loot", "passive_val": 0.015, "passive_text": "远征结算金木 +1.5%",
		"equip_key": "scavenge_chance", "equip_val": 0.20, "equip_text": "远征凯旋额外衔回特产 +20%",
	},
	{
		"id": "ks_herb_grandma_sae", "npc_id": "herb_grandma_sae", "name": Glossary.KEEPSAKES["ks_herb_grandma_sae"],
		"shape": "sachet", "pal_main": "b89e48", "pal_trim": "597349",
		"quote": "「山野好药晒透，四季都不愁料。」",
		"passive_key": "mat_prod", "passive_val": 0.02, "passive_text": "营地专属材料产出 +2%",
		"equip_key": "mat_prod", "equip_val": 0.12, "equip_text": "营地五系特产材料 +12%",
	},
	{
		"id": "ks_bellows_boy_toru", "npc_id": "bellows_boy_toru", "name": Glossary.KEEPSAKES["ks_bellows_boy_toru"],
		"shape": "lantern", "pal_main": "a66e32", "pal_trim": "ffbe55",
		"quote": "「轻吹即燃，拉风箱练的好手艺！」",
		"passive_key": "forge_discount", "passive_val": 0.015, "passive_text": "装备强化省金 +1.5%",
		"equip_key": "sandglass_bonus", "equip_val": 0.18, "equip_text": "时之沙漏收益 +18%",
	},
	{
		"id": "ks_arena_kid_ryota", "npc_id": "arena_kid_ryota", "name": Glossary.KEEPSAKES["ks_arena_kid_ryota"],
		"shape": "banner", "pal_main": "3c5a78", "pal_trim": "f2d479",
		"quote": "「亲手画的小战旗，挂行囊可威风！」",
		"passive_key": "scavenge_chance", "passive_val": 0.02, "passive_text": "远征凯旋额外特产概率 +2%",
		"equip_key": "expedition_loot", "equip_val": 0.12, "equip_text": "远征结算金木 +12%",
	},
	{
		"id": "ks_market_woman_kayo", "npc_id": "market_woman_kayo", "name": Glossary.KEEPSAKES["ks_market_woman_kayo"],
		"shape": "abacus", "pal_main": "9e793e", "pal_trim": "e8d294",
		"quote": "「走南闯北准星砝码，摇货不吃亏。」",
		"passive_key": "restock_disc", "passive_val": 0.03, "passive_text": "万屋招货省金 −3%",
		"equip_key": "restock_disc", "equip_val": 0.25, "equip_text": "万屋手摇招货省金 −25%",
	},
	{
		"id": "ks_guard_toranosuke", "npc_id": "guard_toranosuke", "name": Glossary.KEEPSAKES["ks_guard_toranosuke"],
		"shape": "stamp", "pal_main": "5c402c", "pal_trim": "d9ad52",
		"quote": "「见札如见亲信，全营为你敞开。」",
		"passive_key": "camp_prod", "passive_val": 0.015, "passive_text": "营地金木产出 +1.5%",
		"equip_key": "camp_prod", "equip_val": 0.10, "equip_text": "营地金木产出 +10%",
	},
	{
		"id": "ks_lantern_ayane", "npc_id": "lantern_ayane", "name": Glossary.KEEPSAKES["ks_lantern_ayane"],
		"shape": "lantern", "pal_main": "b83c2c", "pal_trim": "fae096",
		"quote": "「提灯照有缘人，引来稀世珍玩。」",
		"passive_key": "curio_drop", "passive_val": 0.03, "passive_text": "风雅珍玩掉率 +3%",
		"equip_key": "curio_drop", "equip_val": 0.25, "equip_text": "远征风雅珍玩掉率 +25%",
	},
	{
		"id": "ks_arena_master_gan", "npc_id": "arena_master_gan", "name": Glossary.KEEPSAKES["ks_arena_master_gan"],
		"shape": "ore", "pal_main": "595e66", "pal_trim": "d6c294",
		"quote": "「稳如磐石致远，留予勤勉掌阵人。」",
		"passive_key": "forge_discount", "passive_val": 0.015, "passive_text": "装备强化省金 +1.5%",
		"equip_key": "forge_discount", "equip_val": 0.08, "equip_text": "装备强化再省金 +8%",
	},
	{
		"id": "ks_wandering_monk_ku", "npc_id": "wandering_monk_ku", "name": Glossary.KEEPSAKES["ks_wandering_monk_ku"],
		"shape": "beads", "pal_main": "6d7f94", "pal_trim": "e8d49c",
		"quote": "「四海星辉一缕，留予星台凝炼。」",
		"passive_key": "metal_speed", "passive_val": 0.02, "passive_text": "星台秘银提速 +2%",
		"equip_key": "metal_speed", "equip_val": 0.15, "equip_text": "星台秘银产出提速 +15%",
	},
	{
		"id": "ks_banner_man_kage", "npc_id": "banner_man_kage", "name": Glossary.KEEPSAKES["ks_banner_man_kage"],
		"shape": "banner", "pal_main": "8f3428", "pal_trim": "f7dc8e",
		"quote": "「旌旗所指粮道通，金穗挂你行囊。」",
		"passive_key": "scavenge_chance", "passive_val": 0.02, "passive_text": "远征凯旋额外特产概率 +2%",
		"equip_key": "scavenge_chance", "equip_val": 0.20, "equip_text": "远征凯旋额外衔回特产 +20%",
	},
	{
		"id": "ks_noble_lady_fuji", "npc_id": "noble_lady_fuji", "name": Glossary.KEEPSAKES["ks_noble_lady_fuji"],
		"shape": "hairpin", "pal_main": "6f548c", "pal_trim": "f2d896",
		"quote": "「京中莳绘小盒，识货商贾皆爱。」",
		"passive_key": "shop_buy_disc", "passive_val": 0.01, "passive_text": "万屋采买折上折 −1%",
		"equip_key": "shop_sell_bonus", "equip_val": 0.10, "equip_text": "万屋寄售全品溢价 +10%",
	},
	{
		"id": "ks_festival_child_maru", "npc_id": "festival_child_maru", "name": Glossary.KEEPSAKES["ks_festival_child_maru"],
		"shape": "cat_bell", "pal_main": "d94e3b", "pal_trim": "faf0da",
		"quote": "「戴上如逛庙会，天天聊得开心！」",
		"passive_key": "bond_gain", "passive_val": 0.02, "passive_text": "邻里情谊增速 +2%",
		"equip_key": "rumor_cap", "equip_val": 1.0, "equip_text": "每日打听风声上限 +1",
	},
]


static var _by_id: Dictionary = {}
static var _by_npc: Dictionary = {}


static func _ensure_index() -> void:
	if not _by_id.is_empty():
		return
	for entry: Dictionary in KEEPSAKES:
		_by_id[String(entry.id)] = entry
		_by_npc[String(entry.npc_id)] = entry


static func keepsake_of_npc(npc_id: String) -> Dictionary:
	_ensure_index()
	return _by_npc.get(npc_id, {})


static func keepsake_of_id(ks_id: String) -> Dictionary:
	_ensure_index()
	return _by_id.get(ks_id, {})


static func is_known(ks_id: String) -> bool:
	_ensure_index()
	return _by_id.has(ks_id)


static func owned_ids(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var block: Variant = state.get("npc_bonds", {})
	if not block is Dictionary:
		return out
	var raw: Variant = (block as Dictionary).get("keepsakes", [])
	if raw is Array:
		for item in raw:
			var sid := String(item)
			if is_known(sid) and not out.has(sid):
				out.append(sid)
	return out


static func equipped_ids(state: Dictionary) -> Array[String]:
	var owned := owned_ids(state)
	var out: Array[String] = []
	var block: Variant = state.get("npc_bonds", {})
	if not block is Dictionary:
		return out
	var raw: Variant = (block as Dictionary).get("equipped_keepsakes", [])
	if raw is Array:
		for item in raw:
			var sid := String(item)
			if owned.has(sid) and not out.has(sid):
				out.append(sid)
				if out.size() >= MAX_EQUIPPED:
					break
	return out


static func is_owned(state: Dictionary, ks_id: String) -> bool:
	return owned_ids(state).has(ks_id)


static func is_npc_claimed(state: Dictionary, npc_id: String) -> bool:
	var ks := keepsake_of_npc(npc_id)
	return not ks.is_empty() and is_owned(state, String(ks.id))


static func is_equipped(state: Dictionary, ks_id: String) -> bool:
	return equipped_ids(state).has(ks_id)


static func can_claim_for(state: Dictionary, npc_id: String, bond_level: int) -> bool:
	if bond_level < REQUIRED_BOND_LEVEL:
		return false
	var ks := keepsake_of_npc(npc_id)
	if ks.is_empty():
		return false
	return not is_owned(state, String(ks.id))


## 汇总当前全部已收录信物的「收藏常驻光环」+ 最多 3 件「随身佩带特技」总加成（带合理软上限）
static func total_bonuses(state: Dictionary) -> Dictionary:
	var totals := {
		"camp_prod": 0.0,
		"mat_prod": 0.0,
		"metal_speed": 0.0,
		"sandglass_bonus": 0.0,
		"forge_discount": 0.0,
		"shop_buy_disc": 0.0,
		"shop_sell_bonus": 0.0,
		"restock_disc": 0.0,
		"expedition_loot": 0.0,
		"curio_drop": 0.0,
		"scavenge_chance": 0.0,
		"bond_gain": 0.0,
		"tea_spirit_max": 0.0,
		"rumor_cap": 0.0,
		"dilemma_cap": 0.0,
		"tea_party_wood_disc": 0.0,
	}
	var owned := owned_ids(state)
	if owned.is_empty():
		return totals
	var eq := equipped_ids(state)
	for ks_id in owned:
		var ks := keepsake_of_id(ks_id)
		if ks.is_empty():
			continue
		var pk := String(ks.get("passive_key", ""))
		if totals.has(pk):
			totals[pk] = float(totals[pk]) + float(ks.get("passive_val", 0.0))
		if eq.has(ks_id):
			var ek := String(ks.get("equip_key", ""))
			if totals.has(ek):
				totals[ek] = float(totals[ek]) + float(ks.get("equip_val", 0.0))

	# Cozy, balanced caps across full 36-keepsake collection + 3 equipped perks
	totals["camp_prod"] = minf(0.35, float(totals["camp_prod"]))
	totals["mat_prod"] = minf(0.35, float(totals["mat_prod"]))
	totals["metal_speed"] = minf(0.35, float(totals["metal_speed"]))
	totals["sandglass_bonus"] = minf(0.45, float(totals["sandglass_bonus"]))
	totals["forge_discount"] = minf(0.20, float(totals["forge_discount"]))
	totals["shop_buy_disc"] = minf(0.15, float(totals["shop_buy_disc"]))
	totals["shop_sell_bonus"] = minf(0.25, float(totals["shop_sell_bonus"]))
	totals["restock_disc"] = minf(0.40, float(totals["restock_disc"]))
	totals["expedition_loot"] = minf(0.30, float(totals["expedition_loot"]))
	totals["curio_drop"] = minf(0.60, float(totals["curio_drop"]))
	totals["scavenge_chance"] = minf(0.40, float(totals["scavenge_chance"]))
	totals["bond_gain"] = minf(0.40, float(totals["bond_gain"]))
	totals["tea_spirit_max"] = minf(2.0, float(totals["tea_spirit_max"]))
	totals["rumor_cap"] = minf(2.0, float(totals["rumor_cap"]))
	totals["dilemma_cap"] = minf(1.0, float(totals["dilemma_cap"]))
	totals["tea_party_wood_disc"] = minf(6.0, float(totals["tea_party_wood_disc"]))
	return totals


## 返回当前全部生效（常驻 + 随身佩带）信物加成的精简中文标签列表（纯模型层格式化，供行囊与面板展示）
static func active_bonus_summary(state: Dictionary) -> Array[String]:
	return format_bonuses(total_bonuses(state))


static func format_bonuses(totals: Dictionary) -> Array[String]:
	var specs := [
		["tea_spirit_max", "茶兴上限", "int", "+"],
		["camp_prod", "营产", "pct", "+"],
		["mat_prod", "特产材料", "pct", "+"],
		["metal_speed", "秘银提速", "pct", "+"],
		["forge_discount", "强化省金", "pct", "−"],
		["shop_buy_disc", "万屋采买", "pct", "−"],
		["shop_sell_bonus", "万屋寄售", "pct", "+"],
		["restock_disc", "招货省金", "pct", "−"],
		["sandglass_bonus", "沙漏收益", "pct", "+"],
		["expedition_loot", "远征金木", "pct", "+"],
		["curio_drop", "珍玩掉率", "pct", "+"],
		["scavenge_chance", "凯旋拾遗", "pct", "+"],
		["bond_gain", "情谊增速", "pct", "+"],
		["rumor_cap", "风声上限", "int", "+"],
		["dilemma_cap", "评理次数", "int", "+"],
		["tea_party_wood_disc", "煮茶省木", "int", "−"],
	]
	var out: Array[String] = []
	for sp: Array in specs:
		var k := String(sp[0])
		var lbl := String(sp[1])
		var mode := String(sp[2])
		var sign_ch := String(sp[3])
		var v := float(totals.get(k, 0.0))
		if v <= 0.0001:
			continue
		if mode == "int":
			out.append("%s %s%d" % [lbl, sign_ch, int(round(v))])
		else:
			var pct := v * 100.0
			var num_txt := ("%d%%" % int(round(pct))) if absf(pct - round(pct)) < 0.05 else ("%.1f%%" % pct)
			out.append("%s %s%s" % [lbl, sign_ch, num_txt])
	return out
