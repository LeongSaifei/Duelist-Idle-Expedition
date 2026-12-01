extends RefCounted
## 营地邻里 12 大节庆专属互动引擎 & 全 36 位邻里「结伴同游」个性互动库（NPC 5.0）。
## 纯数据规则模块，零场景树依赖，不循环引用 CampNpcs / BagShop。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Occasions = preload("res://scripts/models/occasion_catalog.gd")
const Glossary = preload("res://scripts/contracts/glossary.gd")

const FESTIVAL_BOND_BASE := 24
const FESTIVAL_SPOUSE_BONUS := 10
const FESTIVAL_ROMANCE_GAIN := 8
const FESTIVAL_EXTRA_DROP_PCT := 35

const STROLL_MIN_LEVEL := 1
const STROLL_BOND_BASE := 18
const STROLL_ROMANCE_GAIN := 6

const FESTIVAL_SPECS := {
	"new_year": {
		"name": "新年",
		"verb": "共饮屠苏",
		"party_caption": "新年茶宴",
		"item_id": "trinket_fest_new_year",
		"accent": "e0523d",
		"trim": "fae088",
		"reward": {"gold": 28, "wood": 14},
		"spouse_line": "岁首第一盏屠苏酒，愿新岁朝朝暮暮都与你并肩迎春！",
		"child_line": "新年好呀！快收下门松好运，今年也要一起玩个痛快！",
		"monk_line": "岁首钟声清越，贫僧祝君新岁福慧双增、旅途平安。",
		"noble_line": "春风入屠苏，愿贵营新岁如初樱舒展、万象更新呢。",
	},
	"hanami": {
		"name": "花见",
		"verb": "樱下分团",
		"party_caption": "花见茶宴",
		"item_id": "trinket_fest_hanami",
		"accent": "e68ea6",
		"trim": "fff2f5",
		"reward": {"gold": 24, "wood": 16},
		"spouse_line": "落樱拂过肩头，和你分吃这串三色团子，便是春天最甜的滋味。",
		"child_line": "哇！樱花瓣掉进团子碟里啦，快来跟我一起接花瓣！",
		"monk_line": "一瓣落樱映清茶，万般浮华皆如春风拂面，善哉。",
		"noble_line": "樱吹雪映朱席，今日花见风雅，绝不输京城岚山呢。",
	},
	"tanabata": {
		"name": "七夕",
		"verb": "同系祈签",
		"party_caption": "七夕茶宴",
		"item_id": "trinket_fest_tanabata",
		"accent": "4f78c4",
		"trim": "fae294",
		"reward": {"dust": 2, "gold": 20},
		"spouse_line": "我在最顶上的翠竹挂了双人祈签，愿岁岁今朝都与你共赏星河。",
		"child_line": "我把大大的愿望全写满五彩签啦，挂最高处星星准能看见！",
		"monk_line": "银河低垂、签影摇风，心诚之处自有清辉照拂。",
		"noble_line": "墨落星笺，愿今夜织女银汉见证此间知音长伴。",
	},
	"summer_matsuri": {
		"name": "夏祭",
		"verb": "檐下观火",
		"party_caption": "夏祭茶宴",
		"item_id": "trinket_fest_summer_matsuri",
		"accent": "d94e34",
		"trim": "ffe07d",
		"reward": {"gold": 28, "amber": 1},
		"spouse_line": "漫天花火再绚烂，也比不过火光映在你眉眼间的这一刻。",
		"child_line": "砰——金色大烟花炸开啦！团长快看，跟星星雨一样！",
		"monk_line": "花火刹那绚烂、人间欢笑满街，皆是难得的清凉福缘。",
		"noble_line": "红白灯笼伴烟火盛放，夏夜喧闹倒也别有一番风致呢。",
	},
	"mid_autumn": {
		"name": "中秋",
		"verb": "月见分饼",
		"party_caption": "中秋茶宴",
		"item_id": "trinket_fest_mid_autumn",
		"accent": "d9a236",
		"trim": "fff6dc",
		"reward": {"gold": 26, "dust": 1},
		"spouse_line": "月圆灯暖，这一盏桂花清露与月见团子，只愿年年与你同享。",
		"child_line": "玉兔灯亮晶晶！团子圆滚滚的，先分给团长最大那一颗！",
		"monk_line": "清辉遍照三千界，众生安居乐业便是世间最圆之月。",
		"noble_line": "桂香浮动、玉盘高悬，此时与君举盏咏月最是风雅。",
	},
	"halloween": {
		"name": "万圣",
		"verb": "南瓜讨糖",
		"party_caption": "万圣茶宴",
		"item_id": "trinket_fest_halloween",
		"accent": "d96c26",
		"trim": "7c54a8",
		"reward": {"amber": 1, "gold": 24},
		"spouse_line": "不给糖就赖着你不走哟——来，这罐南瓜蜜糖咱俩悄悄分。",
		"child_line": "不给糖就捣蛋！嘻嘻，我的鬼面南瓜灯吓到你了没？",
		"monk_line": "百鬼夜游本是童趣欢戏，以笑驱寒，亦是人间善缘。",
		"noble_line": "南瓜灯火摇曳生趣，偶一为之的奇夜嘉年倒颇叫人开怀。",
	},
	"christmas": {
		"name": "圣诞",
		"verb": "拆圣夜礼",
		"party_caption": "圣诞茶宴",
		"item_id": "trinket_fest_christmas",
		"accent": "bd342c",
		"trim": "f7f2e4",
		"reward": {"gold": 32, "wood": 16},
		"spouse_line": "松枝彩灯下藏了只给你的红绒袜礼盒——圣夜快乐，我的心上人。",
		"child_line": "圣诞快乐！红绒袜里鼓囊囊的全是糖果和惊喜，快拆开看看！",
		"monk_line": "冬夜寒重而人心炙热，互赠暖礼、共度佳节，善哉善哉。",
		"noble_line": "瑞雪映冬青彩灯，这份圣夜礼意清雅温暖，实令我欢喜。",
	},
	"new_years_eve": {
		"name": "除夜",
		"verb": "围炉守岁",
		"party_caption": "除夜茶宴",
		"item_id": "trinket_fest_new_years_eve",
		"accent": "c44b2c",
		"trim": "fae08c",
		"reward": {"gold": 30, "ash": 1},
		"spouse_line": "除夕钟声一响又是一年，往后每一个岁末寒夜，我都陪你围炉守岁。",
		"child_line": "我要撑住不打瞌睡，跟团长一起数完最后一声除夕大钟！",
		"monk_line": "百八钟鸣涤尽旧尘，愿旅团来岁无灾无难、步履从容。",
		"noble_line": "炭火暖炉伴跨年钟响，辞旧迎新之际有君在侧，甚幸。",
	},
	"caravan_market": {
		"name": "集市",
		"verb": "集市淘珍",
		"party_caption": "集市茶宴",
		"item_id": "trinket_fest_caravan_market",
		"accent": "c78834",
		"trim": "f7e2a6",
		"reward": {"gold": 30, "iron": 1},
		"spouse_line": "趁商队摆摊给你挑了件最趁手的小奇物，走，咱俩再逛一圈！",
		"child_line": "彩棚摊位上有好多亮闪闪的新奇玩意，快陪我一起去瞧！",
		"monk_line": "四方商旅云集此处，足见营地兴旺仁厚，功德无量。",
		"noble_line": "远商带来的香料丝缎颇有几分京味，不妨一同细细品鉴。",
	},
	"lantern_night": {
		"name": "天灯",
		"verb": "共放天灯",
		"party_caption": "天灯茶宴",
		"item_id": "trinket_fest_lantern_night",
		"accent": "e08636",
		"trim": "fff3b8",
		"reward": {"dust": 2, "gold": 22},
		"spouse_line": "把咱俩的心愿写在同一盏暖金天灯上吧，看它稳稳飞向星海。",
		"child_line": "呼——天灯越飞越高啦，满天都是咱们营地的小星星！",
		"monk_line": "千灯齐升照彻夜空，愿每一缕暖光都护佑远行赤子。",
		"noble_line": "万盏暖金天灯缓缓浮空，此景绝美，值得谱入今夜和歌。",
	},
	"bonfire_feast": {
		"name": "丰宴",
		"verb": "篝火举杯",
		"party_caption": "丰宴茶宴",
		"item_id": "trinket_fest_bonfire_feast",
		"accent": "c9522e",
		"trim": "f7c86b",
		"reward": {"wood": 20, "gold": 22},
		"spouse_line": "大锅炖肉香气正浓，最嫩的那一串先留给你，今晚放开吃个痛快！",
		"child_line": "哇！篝火烤肉串滋滋冒香，全营地一块开丰宴最开心啦！",
		"monk_line": "炊烟袅袅、众志成城，丰收之喜惠及满营，贫僧随喜赞叹。",
		"noble_line": "围炉欢宴虽无丝竹，这份坦荡豪情却比宫宴更叫人动容呢。",
	},
	"starlight_watch": {
		"name": "观象",
		"verb": "铜仪观星",
		"party_caption": "观象茶宴",
		"item_id": "trinket_fest_starlight_watch",
		"accent": "456896",
		"trim": "f4d67c",
		"reward": {"dust": 2, "gold": 20},
		"spouse_line": "银河低垂如瀑，能牵着你的手一起辨认星轨，今夜格外难忘。",
		"child_line": "哇塞！通过铜星盘能数清好多颗亮星星，团长快替我指北斗！",
		"monk_line": "仰观星河辽阔、俯察营火微暖，天地同心，妙不可言。",
		"noble_line": "澄夜星河灿若碎玉，与君拨仪观象，真乃尘外清欢。",
	},
}

## 全 36 位邻里专属「结伴同游」个性互动（Lv.1 起解锁，耗 1 茶兴、0 资材，每日每位 1 次）
const STROLL_SPECS := {
	"innkeeper_osuzu": {"verb": "逛町街试吃", "tag": "满载欢喜", "line": "沿着町街尝遍新出炉点心，跟你逛街最省心啦！", "reward": {"gold": 20, "wood": 8}},
	"blacksmith_genzo": {"verb": "檐下看铁花", "tag": "火星映夜", "line": "收锤出来透透气。……嗯，跟你走一圈挺好。", "reward": {"iron": 1, "gold": 12}},
	"storyteller_soan": {"verb": "庭前踱步", "tag": "一路佳话", "line": "步步皆景、处处有典，这一趟又攒下三段新书！", "reward": {"gold": 18, "dust": 1}},
	"shrine_kaede": {"verb": "沿鸟居慢行", "tag": "铃影清幽", "line": "微风拂过朱红鸟居，与你同行，石阶都温柔几分。", "reward": {"dust": 1, "gold": 14}},
	"child_komame": {"verb": "满院追风", "tag": "风车疾旋", "line": "呼呼——绕着营地跑了一整圈，风车转得超快！", "reward": {"wood": 14, "gold": 10}},
	"watchman_tetsuzo": {"verb": "并肩巡檐", "tag": "五门皆安", "line": "东檐西巷走了一遭，有你同行，巡街轻松不少。", "reward": {"gold": 18, "wood": 10}},
	"pet_mikan": {"verb": "暖檐晒太阳", "tag": "呼噜贴贴", "line": "喵呜～领着你找到最暖和的青瓦角落，舒舒服服眯起眼！", "reward": {"gold": 18}},
	"pet_kohaku": {"verb": "草径撒欢", "tag": "满径欢腾", "line": "汪呜！拉着你冲过草径绕庭院跑了两圈，顺路刨出好木！", "reward": {"wood": 16}},
	"tea_maiden_hotaru": {"verb": "采露赏花", "tag": "花香满袖", "line": "沿荷塘采了几片嫩叶与晨露，回去刚好点一盏新茶。", "reward": {"amber": 1, "gold": 12}},
	"monk_genkai": {"verb": "林径行禅", "tag": "步步生莲", "line": "徐行不疾、松风入怀，与施主同游一遭，心境愈明。", "reward": {"ash": 1, "gold": 14}},
	"herbalist_chizuru": {"verb": "辨识野草", "tag": "百草盈筐", "line": "墙角石缝间竟藏着上好野艾，多亏你陪我细看！", "reward": {"dust": 1, "gold": 14}},
	"drummer_raizo": {"verb": "道场逛一圈", "tag": "气势如虹", "line": "哈哈，绕着道场吼两嗓子舒展筋骨，浑身都是劲！", "reward": {"hide": 1, "gold": 14}},
	"carpenter_tatsukichi": {"verb": "验廊查榫", "tag": "梁柱稳固", "line": "陪我挨处敲了遍木梁，听这清脆回响，百年不晃！", "reward": {"wood": 18, "gold": 10}},
	"child_koume": {"verb": "荷塘看鱼", "tag": "锦鳞戏水", "line": "嘘——红鲤鱼游过来吐泡泡啦，我折只纸船陪它玩！", "reward": {"amber": 1, "gold": 10}},
	"steward_kurobe": {"verb": "巡库盘点", "tag": "井井有条", "line": "沿库房长廊巡检了一遍，粮木丰足，心里格外踏实。", "reward": {"gold": 22}},
	"well_goro": {"verb": "绕井纳凉", "tag": "清泉沁心", "line": "走累了吧？蹲古井边捧口甜井水洗把脸，爽快！", "reward": {"wood": 16, "gold": 10}},
	"neighbor_oharu": {"verb": "长廊赏布", "tag": "紫绫随风", "line": "微风吹得一排紫藤布帘轻晃，和你边走边聊真舒心。", "reward": {"hide": 1, "gold": 14}},
	"tea_elder_moku": {"verb": "看云散步", "tag": "云淡风轻", "line": "老骨头难得挪挪步，边走边看天边云势，痛快！", "reward": {"gold": 18, "wood": 10}},
	"story_child_kanta": {"verb": "寻宝探险", "tag": "勇者巡游", "line": "嘿哈！这趟营地大探险发现了三处秘密宝藏地！", "reward": {"gold": 16, "wood": 10}},
	"forge_hand_shinta": {"verb": "逛矿堆歇脚", "tag": "满载元气", "line": "卸下矿篓跟你慢走一圈，肩膀都不酸啦，干劲满满！", "reward": {"iron": 1, "gold": 10}},
	"sparrer_kenji": {"verb": "林下缓步", "tag": "收势养气", "line": "习武亦须张弛有度。与你慢走片刻，气息更沉稳了。", "reward": {"iron": 1, "gold": 12}},
	"snow_worker_yohei": {"verb": "踏阶巡路", "tag": "步履稳当", "line": "把东廊西阶全踩实了一遍，一块松砖都没有，踏实！", "reward": {"wood": 16, "gold": 12}},
	"snow_child_yuki": {"verb": "雪庭寻趣", "tag": "童心烂漫", "line": "沿着屋檐数了一路冰棱和小石子，跟你逛最好玩啦！", "reward": {"gold": 18, "wood": 8}},
	"leaf_woman_akine": {"verb": "枫径拾秋", "tag": "红叶盈袖", "line": "沿着枫径慢慢挑了几片无瑕落叶，这一趟收获满满。", "reward": {"amber": 1, "gold": 12}},
	"taiko_master_jin": {"verb": "绕街听风", "tag": "豪情满怀", "line": "吹着穿堂风听全街烟火声，比任何曲调都动听！", "reward": {"hide": 1, "gold": 14}},
	"herb_grandma_sae": {"verb": "药圃踱步", "tag": "药香悠远", "line": "晒药架边转了一圈，瞧你气色红润，婆婆心里舒坦。", "reward": {"dust": 1, "gold": 14}},
	"bellows_boy_toru": {"verb": "巷口透气", "tag": "清风解暑", "line": "离开炭炉出来吹阵凉风真舒服，顺路捡到块好铁坯！", "reward": {"iron": 1, "gold": 10}},
	"arena_kid_ryota": {"verb": "绕场热身", "tag": "步法生风", "line": "嘿哈！跟着团长跑完一圈步法，感觉自己又变强啦！", "reward": {"gold": 16, "wood": 10}},
	"market_woman_kayo": {"verb": "逛摊看行情", "tag": "商机处处", "line": "沿街转一圈摸清了货价，顺手替你淘了份小红利！", "reward": {"gold": 24}},
	"guard_toranosuke": {"verb": "城墙缓巡", "tag": "四境安宁", "line": "与团长同巡城门外廓，四野风平浪静，甚是安心。", "reward": {"iron": 1, "gold": 14}},
	"lantern_ayane": {"verb": "灯廊漫步", "tag": "灯影柔长", "line": "并肩走过百盏灯廊，风铃轻和，夜色都柔软起来。", "reward": {"dust": 1, "gold": 16}},
	"arena_master_gan": {"verb": "庭院散步", "tag": "从容气度", "line": "行步如阵、呼吸似潮，老夫与你走这一趟甚是惬意。", "reward": {"gold": 22}},
	"wandering_monk_ku": {"verb": "随缘行脚", "tag": "自在清风", "line": "不拘去处、随风而步，与君同游半刻，便是修行。", "reward": {"ash": 1, "gold": 14}},
	"banner_man_kage": {"verb": "检旗巡台", "tag": "旌旗猎猎", "line": "绕旗台走了一圈，风向极顺，今儿旅团必有佳音！", "reward": {"gold": 18, "wood": 12}},
	"noble_lady_fuji": {"verb": "紫藤径漫步", "tag": "清欢难得", "line": "撑伞缓行花荫之下，有君伴游，胜却京城十里春风。", "reward": {"amber": 1, "gold": 18}},
	"festival_child_maru": {"verb": "满街寻乐", "tag": "欢笑满路", "line": "叮铃铃！跟团长逛一圈，感觉整条街都在开庙会！", "reward": {"gold": 20, "wood": 8}},
}


static func is_known_festival(occasion_id: String) -> bool:
	return FESTIVAL_SPECS.has(occasion_id)


static func festival_spec(occasion_id: String) -> Dictionary:
	var raw: Dictionary = FESTIVAL_SPECS.get(occasion_id, {})
	if raw.is_empty():
		return {}
	var out := raw.duplicate(true)
	var live_name := festival_name(occasion_id)
	out["name"] = live_name
	out["party_caption"] = festival_party_caption(occasion_id)
	return out


static func festival_name(occasion_id: String) -> String:
	if not FESTIVAL_SPECS.has(occasion_id):
		return ""
	var live := String(Glossary.OCCASIONS.get(occasion_id, ""))
	if not live.is_empty():
		return live
	return String((FESTIVAL_SPECS.get(occasion_id, {}) as Dictionary).get("name", ""))


static func festival_item_id(occasion_id: String) -> String:
	return String((FESTIVAL_SPECS.get(occasion_id, {}) as Dictionary).get("item_id", ""))


static func festival_party_caption(occasion_id: String) -> String:
	var nm := festival_name(occasion_id)
	return ("%s茶宴" % nm) if not nm.is_empty() else ""


static func festival_line_for(npc_id: String, occasion_id: String, is_spouse := false) -> String:
	var spec: Dictionary = FESTIVAL_SPECS.get(occasion_id, {})
	if spec.is_empty():
		return ""
	if is_spouse and not String(spec.get("spouse_line", "")).is_empty():
		return String(spec.spouse_line)
	var npc := Catalog.neighbor(npc_id)
	var arch := String(npc.get("archetype", "man"))
	var grp := String(npc.get("group", "resident"))
	if npc_id in ["monk_genkai", "wandering_monk_ku"] and not String(spec.get("monk_line", "")).is_empty():
		return String(spec.monk_line)
	if npc_id == "noble_lady_fuji" and not String(spec.get("noble_line", "")).is_empty():
		return String(spec.noble_line)
	if arch == "child" and not String(spec.get("child_line", "")).is_empty():
		return String(spec.child_line)
	var occ_dlg: Dictionary = Occasions.by_field("dialogue").get(occasion_id, {})
	var lines: Dictionary = occ_dlg.get("lines", {})
	var base := String(lines.get(grp, lines.get("resident", "")))
	if not base.is_empty():
		return base
	return "佳节同庆，愿旅团岁岁安康！"


static func stroll_spec_of(npc_id: String) -> Dictionary:
	if STROLL_SPECS.has(npc_id):
		return (STROLL_SPECS[npc_id] as Dictionary).duplicate(true)
	return {
		"verb": "结伴同游",
		"tag": "漫步尽兴",
		"line": "陪着你沿着营地慢走一圈，心里格外敞亮！",
		"reward": {"gold": 18},
	}
