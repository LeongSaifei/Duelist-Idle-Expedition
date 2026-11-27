extends RefCounted
## 营地邻里（NPC）纯数据模型：14 位有名有姓的町民、匠师、长者与村落灵伴。
## 管理结识状态、情谊等级（Lv.0..5）、营历日限次节律、每日心愿、每日小托付、雅玩小戏、
## 围炉煮茶雅集、知交暖意加成、天时共赏彩蛋与精简情境对白。
## 不依赖场景树；所有状态写入统一经 GameModel.execute("npc_interact", "<id>@<verb>")。

const Glossary = preload("res://scripts/contracts/glossary.gd")
const Ext = preload("res://scripts/models/camp_npc_roster_ext.gd")
const Keepsakes = preload("res://scripts/models/camp_npc_keepsakes.gd")
const Lines = preload("res://scripts/models/camp_npc_lines.gd")

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
const BOND_TITLES := ["初见", "初识", "熟络", "知交", "莫逆", "挚友"]
const GROUPS := ["町民", "匠师", "长者", "灵伴"]
const UNLOCK_TIERS := [1, 6, 12, 21, 30]

## 营历日（20 分钟/日）情谊节律：防连点刷满，保持跨日跨季的温和陪伴感。
const GREET_BOND := 10
const GIFT_BOND := 20
const WISH_GIFT_BOND := 35
const MOMENT_BOND := 18
const PLAY_BOND_BASE := 12
const PLAY_BOND_GREAT := 16
const FAVOR_BOND := 22
const VENUE_BOND := 14
const COURTYARD_VENUE_BOND := 12
const WAKE_BOND_PENALTY := 5
const TEA_PARTY_BOND := 6
const TEA_PARTY_WOOD_COST := 10
const TEA_SPIRIT_MAX := 6
const TEA_PARTY_SPIRIT_COST := 2
const TOAST_GOLD_COST := 18
const TOAST_BOND_BASE := 16
const TOAST_BOND_GREAT := 24
const LESSON_BOND_BASE := 15
const LESSON_BOND_GREAT := 25
const RUMOR_GOLD_COST := 16
const RUMOR_BOND := 8
const RUMOR_DAILY_CAP := 3
const DILEMMA_WIN_BOND := 22
const DILEMMA_POUT_PENALTY := 3
const DILEMMA_DAILY_CAP := 2
const CHARM_BOND_LEVEL := 3
const CHARM_BOND_BONUS := 6
const DAILY_TOKEN_CAP := 3

## 营地七大可漫游建筑场所元数据（每个场所拥有独立的主题互动名称与默认回礼风格）
const VENUES := {
	"courtyard": {"label": "本阵庭院", "short": "庭院", "action": "庭院同行", "badge": "伴游", "bond": COURTYARD_VENUE_BOND, "outdoor": true},
	"storehouse": {"label": "库房", "short": "库房", "action": "协理盘库", "badge": "盘库", "bond": VENUE_BOND, "outdoor": false},
	"teahouse": {"label": "招贤馆", "short": "招贤", "action": "馆中评贤", "badge": "评贤", "bond": VENUE_BOND, "outdoor": false},
	"residence": {"label": "居所町家", "short": "居所", "action": "照料起居", "badge": "起居", "bond": VENUE_BOND, "outdoor": false},
	"dojo": {"label": "演武道场", "short": "道场", "action": "演武助威", "badge": "助威", "bond": VENUE_BOND, "outdoor": false},
	"shrine": {"label": "功绩阁", "short": "功绩阁", "action": "拂尘祈愿", "badge": "祈愿", "bond": VENUE_BOND, "outdoor": false},
	"veranda": {"label": "茶亭", "short": "茶亭", "action": "围炉叙话", "badge": "茶叙", "bond": GREET_BOND, "outdoor": false},
	"forge": {"label": "兵装锻坊", "short": "锻坊", "action": "助火锻打", "badge": "助锻", "bond": VENUE_BOND, "outdoor": false},
	"shop": {"label": "万屋商铺", "short": "万屋", "action": "理账盘货", "badge": "理账", "bond": VENUE_BOND, "outdoor": false},
}

## 14 位邻里与灵伴的四时辰日常活动路径（晨 morning / 昼 midday / 暮 evening / 夜 night）
## 每位角色都拥有连贯的营地动线，使土藏库房、招贤茶寮、居所町家、演武道场与本阵庭院随时都有鲜活邻里出入。
const ROUTINES := {
	"innkeeper_osuzu": {
		"morning": {"venue": "residence", "activity": "大堂扫尘通风"},
		"midday": {"venue": "residence", "activity": "晒被通风理客房"},
		"evening": {"venue": "residence", "activity": "拨亮暖灯温姜汤"},
		"night": {"venue": "veranda", "activity": "茶亭收盏理茶器"},
	},
	"blacksmith_genzo": {
		"morning": {"venue": "storehouse", "activity": "挑拣粗铁矿坯"},
		"midday": {"venue": "dojo", "activity": "检视兵刃卷口"},
		"evening": {"venue": "teahouse", "activity": "歇锤饮碗粗茶"},
		"night": {"venue": "storehouse", "activity": "封好铁箱查余火"},
	},
	"storyteller_soan": {
		"morning": {"venue": "teahouse", "activity": "晨开折扇备茶话"},
		"midday": {"venue": "teahouse", "activity": "品评来客风骨"},
		"evening": {"venue": "courtyard", "activity": "赏暮色记营地志"},
		"night": {"venue": "teahouse", "activity": "馆中灯下倚几眠"},
	},
	"shrine_kaede": {
		"morning": {"venue": "shrine", "activity": "晨拂绘马阁青阶"},
		"midday": {"venue": "shrine", "activity": "检点绘马阁星尘"},
		"evening": {"venue": "shrine", "activity": "焚安神清香整理绘马"},
		"night": {"venue": "shrine", "activity": "绘马阁内静夜安眠"},
	},
	"child_komame": {
		"morning": {"venue": "courtyard", "activity": "追风转四叶风车"},
		"midday": {"venue": "dojo", "activity": "学武者比划木剑"},
		"evening": {"venue": "courtyard", "activity": "暮风里收小风车"},
		"night": {"venue": "residence", "activity": "居所听故事安眠"},
	},
	"watchman_tetsuzo": {
		"morning": {"venue": "storehouse", "activity": "交班查验库门锁"},
		"midday": {"venue": "teahouse", "activity": "檐角打盹歇脚"},
		"evening": {"venue": "dojo", "activity": "巡检道场夜灯芯"},
		"night": {"venue": "courtyard", "activity": "提灯击柝巡长街"},
	},
	"pet_mikan": {
		"morning": {"venue": "residence", "activity": "居所榻榻米晒暖"},
		"midday": {"venue": "storehouse", "activity": "粮垛旁守鼠打盹"},
		"evening": {"venue": "teahouse", "activity": "炉火旁蜷尾讨鱼"},
		"night": {"venue": "residence", "activity": "暖炉边呼噜安睡"},
	},
	"pet_kohaku": {
		"morning": {"venue": "dojo", "activity": "道场边摇尾看操"},
		"midday": {"venue": "courtyard", "activity": "砾石地撒欢叼枝"},
		"evening": {"venue": "storehouse", "activity": "库房前候运货车"},
		"night": {"venue": "courtyard", "activity": "本阵门阶卧守夜"},
	},
	"tea_maiden_hotaru": {
		"morning": {"venue": "teahouse", "activity": "炭火细筛焙新茶"},
		"midday": {"venue": "courtyard", "activity": "采樱拾叶试新茗"},
		"evening": {"venue": "teahouse", "activity": "为远客布盏添香"},
		"night": {"venue": "veranda", "activity": "茶亭封茶罐记火"},
	},
	"monk_genkai": {
		"morning": {"venue": "shrine", "activity": "绘马阁前静诵经卷"},
		"midday": {"venue": "teahouse", "activity": "馆中观人谈禅机"},
		"evening": {"venue": "shrine", "activity": "檐下焚香祈旅安"},
		"night": {"venue": "courtyard", "activity": "庭院观月听松风"},
	},
	"herbalist_chizuru": {
		"morning": {"venue": "courtyard", "activity": "庭院采露晒百草"},
		"midday": {"venue": "residence", "activity": "配制活络草药汤"},
		"evening": {"venue": "shrine", "activity": "绘马阁添置安神药香"},
		"night": {"venue": "residence", "activity": "灯下细捣安神膏"},
	},
	"drummer_raizo": {
		"morning": {"venue": "dojo", "activity": "擂响晨鼓振军心"},
		"midday": {"venue": "courtyard", "activity": "日头下紧绷鼓皮"},
		"evening": {"venue": "dojo", "activity": "击暮鼓收演武操"},
		"night": {"venue": "teahouse", "activity": "馆中畅饮舒筋骨"},
	},
	"carpenter_tatsukichi": {
		"morning": {"venue": "storehouse", "activity": "检材量尺选杉木"},
		"midday": {"venue": "courtyard", "activity": "修缮本阵檐木梁"},
		"evening": {"venue": "residence", "activity": "检修居所箱阶梯"},
		"night": {"venue": "storehouse", "activity": "收好木刨与墨斗"},
	},
	"child_koume": {
		"morning": {"venue": "residence", "activity": "窗台折青羽纸鹤"},
		"midday": {"venue": "teahouse", "activity": "赠远客祈福纸鹤"},
		"evening": {"venue": "courtyard", "activity": "廊前放纸船追风"},
		"night": {"venue": "residence", "activity": "居所檐下数星子"},
	},
}

## 场所专属差异化交互库：同一位邻里在不同建筑会给出截然不同的动作名、情境台词与物资回礼！
const VENUE_INTERACTIONS := {
	"storehouse": {
		"innkeeper_osuzu": {"verb": "帮点柴薪", "line": "理出几捆干松柴，添进库垛。", "repeat": "库里柴薪码齐了，安心。", "reward": {"wood": 15}},
		"blacksmith_genzo": {"verb": "挑拣好铁", "line": "架底藏着块好粗铁，留给你。", "repeat": "铁锭堆稳了，随时开炉。", "reward": {"iron": 1}},
		"shrine_kaede": {"verb": "归置星尘", "line": "扫拢匣边净尘，分毫未废。", "repeat": "星尘匣已封好防潮。", "reward": {"dust": 1}},
		"watchman_tetsuzo": {"verb": "核对锁钥", "line": "铜锁闩实，顺道拾了些散钱。", "repeat": "库门锁稳，放心去忙。", "reward": {"gold": 22}},
		"pet_mikan": {"verb": "巡仓捉鼠", "line": "喵呜！赶走粮鼠，叼回枚铜钱！", "repeat": "呼噜……粮垛上眯眼舔爪。", "reward": {"gold": 18}},
		"pet_kohaku": {"verb": "助推木车", "line": "汪呜！滚落的木楔叼回来啦！", "repeat": "汪！守在运货木车旁摇尾。", "reward": {"wood": 14}},
		"herbalist_chizuru": {"verb": "分拣琥珀", "line": "药柜深处理出粒透亮松脂琥珀。", "repeat": "药罐干湿分明，绝不返潮。", "reward": {"amber": 1}},
		"carpenter_tatsukichi": {"verb": "裁整杉料", "line": "木垛重新码齐，腾出十来根杉木。", "repeat": "这批杉木笔直，扩建正合用。", "reward": {"wood": 18}},
		"_default": {"verb": "协理盘库", "line": "盘了一遍货架，理出不少盈余。", "repeat": "库房清点完毕，账目分明。", "reward": {"gold": 20}},
	},
	"teahouse": {
		"blacksmith_genzo": {"verb": "论器评客", "line": "那新客虎口茧厚，是把好手。", "repeat": "喝完粗茶，咱回炉坊敲铁。", "reward": {"gold": 20}},
		"storyteller_soan": {"verb": "评点群贤", "line": "招贤馆藏龙卧虎，老夫替你相面。", "repeat": "茶香配豪气，招贤馆越发热闹。", "reward": {"gold": 24}},
		"shrine_kaede": {"verb": "奉香静气", "line": "焚一缕清檀，愿来客皆怀赤诚。", "repeat": "炉香袅袅，宾客神色舒展。", "reward": {"dust": 1}},
		"watchman_tetsuzo": {"verb": "打听街闻", "line": "过路客说关隘松了，赠点茶资。", "repeat": "歇过这刻，天黑再去巡街。", "reward": {"gold": 20}},
		"pet_mikan": {"verb": "蹭客讨鱼", "line": "喵～蹭到小鱼干和赏钱啦！", "repeat": "呼噜呼噜……暖炉旁眯眼。", "reward": {"gold": 18}},
		"tea_maiden_hotaru": {"verb": "试品新茗", "line": "头春新茶出锅，先奉团长润喉。", "repeat": "炭火正匀，满席茶香清远。", "reward": {"wood": 14, "gold": 12}},
		"monk_genkai": {"verb": "以茶观心", "line": "一盏清茶照人心，座中多缘客。", "repeat": "善哉，心静则贤才自来。", "reward": {"gold": 24}},
		"drummer_raizo": {"verb": "敬茶交豪杰", "line": "刚与壮士碰了一碗，痛快！", "repeat": "茶碗碰得脆响，够气派！", "reward": {"gold": 22}},
		"child_koume": {"verb": "赠客纸鹤", "line": "送了大哥哥青纸鹤，回我糖钱！", "repeat": "纸鹤摆茶案，大家看着欢喜。", "reward": {"gold": 18}},
		"_default": {"verb": "馆中评贤", "line": "馆中闲叙半盏茶，颇有所得。", "repeat": "茶汤尚温，不妨再坐片刻。", "reward": {"gold": 22}},
	},
	"residence": {
		"innkeeper_osuzu": {"verb": "同晒棉被", "line": "趁好风抖净被褥，今晚好眠。", "repeat": "灶上温着热米汤，随时喝。", "reward": {"wood": 15}},
		"storyteller_soan": {"verb": "灯下校简", "line": "多谢扶灯，这段佳话越写越顺。", "repeat": "居所夜灯暖融，最宜伏案。", "reward": {"gold": 22}},
		"child_komame": {"verb": "分吃团子", "line": "阿铃姐的三色团子，分你最甜的！", "repeat": "吃饱团子，明早院里转风车！", "reward": {"gold": 16}},
		"pet_mikan": {"verb": "榻上撸猫", "line": "喵呜～翻出暖肚皮惹得满堂笑！", "repeat": "呼噜……蜷在阳光里不想动。", "reward": {"gold": 18}},
		"pet_kohaku": {"verb": "守门贴贴", "line": "汪呜！叼来卷干净兽皮垫门槛！", "repeat": "汪！歪头替大家看守大门。", "reward": {"hide": 1}},
		"monk_genkai": {"verb": "诵经安宅", "line": "清音绕梁，居所诸君心神俱安。", "repeat": "心安之处即是家宅。", "reward": {"gold": 22}},
		"herbalist_chizuru": {"verb": "分送药汤", "line": "给武者备了药汤，赠你干草药。", "repeat": "趁热饮碗姜枣汤，筋骨舒展。", "reward": {"wood": 14, "gold": 10}},
		"carpenter_tatsukichi": {"verb": "加固箱阶", "line": "阶梯加了暗楔，再不吱呀响了。", "repeat": "梁柱门闩全检过，结实得很。", "reward": {"wood": 18}},
		"child_koume": {"verb": "窗台折鹤", "line": "给每位英雄都折了平安纸鹤挂檐！", "repeat": "风一吹，一排纸鹤轻轻转！", "reward": {"gold": 18}},
		"_default": {"verb": "照料起居", "line": "打理完居所大堂，屋里暖融融。", "repeat": "大堂收拾妥当，诸位安心歇。", "reward": {"wood": 14}},
	},
	"dojo": {
		"blacksmith_genzo": {"verb": "试刃磨锋", "line": "替刀刃校了重心，挥着顺手三分。", "repeat": "兵刃无卷口，尽管上场切磋。", "reward": {"iron": 1}},
		"child_komame": {"verb": "挥木剑助威", "line": "嘿哈！替旅团呐喊，旗开得胜！", "repeat": "等我长高，也要上沙盘布阵！", "reward": {"gold": 18}},
		"watchman_tetsuzo": {"verb": "拨亮战灯", "line": "四角风灯芯剪齐了，晚练亮堂。", "repeat": "夜练留意脚下，别磕着木沿。", "reward": {"gold": 20}},
		"pet_kohaku": {"verb": "场边助阵", "line": "汪汪！绕沙盘撒欢跑，士气大振！", "repeat": "汪呜！亮眼蹲在军阵旁看操。", "reward": {"gold": 18}},
		"monk_genkai": {"verb": "观阵点拨", "line": "阵势稳如磐石，进退皆有法度。", "repeat": "静中见动，方是武道真意。", "reward": {"gold": 24}},
		"drummer_raizo": {"verb": "擂鼓提士气", "line": "咚！三通战鼓震营盘，士气如虹！", "repeat": "鼓面正紧，随时再起三通！", "reward": {"gold": 24}},
		"_default": {"verb": "演武助威", "line": "道场旁喝彩助威，军心大振！", "repeat": "阵势整齐，演武气势十足。", "reward": {"gold": 20}},
	},
	"courtyard": {
		"storyteller_soan": {"verb": "庭前听古", "line": "折扇一展，听老夫讲段三境旧事。", "repeat": "好茶配旧闻，庭院风日正好。", "reward": {"gold": 18}},
		"shrine_kaede": {"verb": "同扫青阶", "line": "谢你共扫落花，愿今日顺遂。", "repeat": "石阶净朗，风声都清脆几分。", "reward": {"gold": 18}},
		"child_komame": {"verb": "同转风车", "line": "风车转成彩圈啦，接住小松果！", "repeat": "院子里的风最轻快啦！", "reward": {"wood": 12}},
		"watchman_tetsuzo": {"verb": "同行巡院", "line": "四下平安无虞，赏钱分你买茶。", "repeat": "平安无事，夜里尽管安睡。", "reward": {"gold": 18}},
		"pet_kohaku": {"verb": "庭院抛枝", "line": "汪呜！叼回木枝，还刨出干松木！", "repeat": "汪！砾石地上摇尾转圈。", "reward": {"wood": 12}},
		"tea_maiden_hotaru": {"verb": "拾花试茶", "line": "接几瓣新樱焙入茶，清香极了。", "repeat": "光线柔和，最宜晒茶筛叶。", "reward": {"gold": 18}},
		"monk_genkai": {"verb": "庭下听风", "line": "同听一阵松风，心胸豁然开朗。", "repeat": "月色与清风，皆不费一钱。", "reward": {"gold": 20}},
		"herbalist_chizuru": {"verb": "帮翻药筛", "line": "多亏帮翻草药，晒透清香扑鼻。", "repeat": "日头正暖，药草干得真快。", "reward": {"wood": 12}},
		"drummer_raizo": {"verb": "晒鼓试音", "line": "牛皮晒透，敲一声浑厚震瓦！", "repeat": "待会扛回道场擂晚鼓去！", "reward": {"gold": 18}},
		"carpenter_tatsukichi": {"verb": "量檐修木", "line": "廊檐换了新榫，余料留给你。", "repeat": "木头合缝，风雨不漏一滴。", "reward": {"wood": 14}},
		"child_koume": {"verb": "廊前放船", "line": "纸船漂远啦，送你折好的小星！", "repeat": "风一吹纸船拐弯，真好玩！", "reward": {"gold": 16}},
		"_default": {"verb": "庭院同行", "line": "暖阳庭院并肩闲步，真舒心。", "repeat": "院里风轻云淡，随时来歇脚。", "reward": {"gold": 16}},
	},
	"shrine": {
		"shrine_kaede": {"verb": "拂尘挂绘马", "line": "绘马高悬，清铃送福！", "repeat": "绘马轻摆，一路顺遂。", "reward": {"dust": 1, "gold": 14}},
		"monk_genkai": {"verb": "抄录功绩志", "line": "近绩入简，赠一撮灵灰。", "repeat": "功业存简，善念留心。", "reward": {"ash": 1, "gold": 12}},
		"_default": {"verb": "拂尘祈愿", "line": "阁前合掌祈福，诸事顺遂！", "repeat": "阁内清幽，绘马铭记荣光。", "reward": {"gold": 18}},
	},
	"forge": {
		"blacksmith_genzo": {"verb": "拉风箱助锻", "line": "火色正好！这锭好铁归你。", "repeat": "炉火正旺，随时来打兵装。", "reward": {"iron": 1, "gold": 16}},
		"_default": {"verb": "助火锻打", "line": "帮炉坊添了把好炭，利落！", "repeat": "炭火稳当，锤声不停。", "reward": {"iron": 1, "gold": 14}},
	},
	"shop": {
		"innkeeper_osuzu": {"verb": "理账盘货", "line": "货架理齐了，赏你份茶钱！", "repeat": "万屋货足，老熟客照价折。", "reward": {"gold": 22, "wood": 10}},
		"_default": {"verb": "照看货架", "line": "帮着码齐了新货，多谢搭手！", "repeat": "货架齐整，客来如云。", "reward": {"gold": 20}},
	},
}
## 每位达到 Lv.3「知交」的邻里带来 +2% 营地基础金币/木材产出暖意加成（上限 +20%，纯正向）。
const BOND_BLESSING_PER_FRIEND := 0.02
const BOND_BLESSING_CAP := 0.20

## 情谊分级功能解锁：Lv.1「初识」开放对酌、Lv.2「熟络」开放请教、Lv.4「莫逆」耗茶兴互动回礼翻倍。
const TOAST_MIN_LEVEL := 1
const LESSON_MIN_LEVEL := 2
const GENEROUS_LEVEL := 4
const GENEROUS_REWARD_MULT := 2
const GENEROUS_VERBS := ["venue", "play", "toast", "lesson", "moment"]

static var _npcs_merged: Array = []
static var _npc_index: Dictionary = {}
static var NPCS: Array:
	get:
		if _npcs_merged.is_empty():
			_npcs_merged.append_array(BASE_NPCS)
			_npcs_merged.append_array(Ext.EXTRA_NPCS)
		return _npcs_merged

const BASE_NPCS := [
	{
		"id": "innkeeper_osuzu",
		"name": Glossary.NPC_NAMES["innkeeper_osuzu"],
		"title": Glossary.NPC_TITLES["innkeeper_osuzu"],
		"group": "町民",
		"facility": "roster",
		"facility_label": "居所町家",
		"villager_role": "innkeeper",
		"archetype": "woman",
		"garment": "kappogi",
		"tunic": "5b8f88",
		"accent": "f2ecde",
		"hat": "bun",
		"habitat": "Inn",
		"unlock_camp": 1,
		"greet_verb": "斟茶问好",
		"anim_kind": "tea_pour",
		"gift_label": "赠松木柴薪",
		"gift_cost": {"wood": 15},
		"gift_name": "松木柴薪",
		"wish_icon": "wood",
		"token_reward": {"gold": 15},
		"wish_reward": {"gold": 25},
		"moment_reward": {"wood": 10},
		"clue": "常在居所门廊清扫迎客。",
		"bio": "守着居所十余载的利落女将，众人的冷暖饭食全记心头。",
		"bond_note": "「守着这盏暖灯听你们归来，比远行更踏实。」",
		"habit": "晴扫门廊，夏撑青伞，暮点暖灯。",
		"moments": {
			"rainbow": {"label": "同赏长虹", "line": "雨霁虹起，连茶香都明快了。"},
			"summer_sun": {"label": "共饮麦茶", "line": "刚井镇的麦茶，解暑正好！"},
			"occasion": {"label": "共庆佳节", "line": "佳节灯暖，灶上温着甜汤呢。"},
		},
		"greetings": {
			"clear": "被褥晒透了，今晚定睡得安稳。",
			"rain": "灶上温着热姜茶，进门歇脚吧。",
			"snow": "各间房都添了白炭，暖和得很。",
			"fog": "晨雾浓，门前灯笼多点一会儿。",
			"summer_sun": "日头毒，进廊喝盏井镇麦茶！",
			"rainbow": "快看东边那道虹，真明快呀。",
			"evening": "暮灯拨亮了，旅团随时能归巢。",
			"late_night": "夜深了，厨房温着一碗热米汤。",
			"repeat": "茶还热着呢，歇够了再忙。",
		},
		"gift_reply": "松木干爽耐烧，你可真贴心！",
		"wish_reply": "正愁明早缺干松木，解了燃眉急！",
	},
	{
		"id": "blacksmith_genzo",
		"name": Glossary.NPC_NAMES["blacksmith_genzo"],
		"title": Glossary.NPC_TITLES["blacksmith_genzo"],
		"group": "匠师",
		"facility": "forge",
		"facility_label": "兵装锻坊",
		"villager_role": "blacksmith",
		"archetype": "man",
		"garment": "apron",
		"tunic": "383436",
		"accent": "99704e",
		"hat": "headband",
		"habitat": "Forge",
		"unlock_camp": 1,
		"greet_verb": "拉风箱",
		"anim_kind": "forge_bellows",
		"gift_label": "赠粗炼铁锭",
		"gift_cost": {"iron": 3},
		"gift_name": "粗炼铁锭",
		"wish_icon": "iron",
		"token_reward": {"gold": 15},
		"wish_reward": {"gold": 30},
		"moment_reward": {"gold": 14},
		"clue": "整日在兵装锻坊前挥锤锻铁。",
		"bio": "寡言却永不熄火的老铁匠，锤声从清晨敲到日落。",
		"bond_note": "「好刃靠千锤后的韧劲，你的旅团便有这股铁性。」",
		"habit": "白日铁砧飞火，遇雨麻利盖炭避檐。",
		"moments": {
			"light_snow": {"label": "围炉听雪", "line": "雪落屋檐滋滋响，正好烤火。"},
			"rainbow": {"label": "观虹论淬", "line": "这道虹色，像极了蓝紫回火纹。"},
			"occasion": {"label": "举盏同庆", "line": "难得歇锤，今日同饮一盏！"},
		},
		"greetings": {
			"clear": "火候正好，今日能打三把好坯。",
			"rain": "雨天潮气重，先把风箱压小些。",
			"snow": "雪天炉火旺，屋里正暖和呢。",
			"fog": "雾再重，盯着炉心火光就够了。",
			"summer_sun": "三伏守炭炉，喝口凉水又精神。",
			"rainbow": "停锤看一眼彩虹，倒也清心。",
			"evening": "日落封炉留炭，明早一拉即起。",
			"late_night": "炭槽还有暗火，靠过来暖暖手。",
			"repeat": "拉风箱的力道稳当，有长进。",
		},
		"gift_reply": "好铁！杂质少，正好试打新护手。",
		"wish_reply": "正缺这批粗铁，手痒得很呐！",
	},
	{
		"id": "storyteller_soan",
		"name": Glossary.NPC_NAMES["storyteller_soan"],
		"title": Glossary.NPC_TITLES["storyteller_soan"],
		"group": "长者",
		"facility": "camp",
		"facility_label": "本阵庭院",
		"villager_role": "storyteller_elder",
		"archetype": "elder",
		"garment": "haori_elder",
		"tunic": "626a75",
		"accent": "f2ecde",
		"hat": "elder_beard",
		"habitat": "Courtyard",
		"unlock_camp": 1,
		"greet_verb": "同品一茗",
		"anim_kind": "chess_tea",
		"gift_label": "奉清茶一盏",
		"gift_cost": {"gold": 25},
		"gift_name": "清茶一盏",
		"wish_icon": "coin",
		"token_reward": {"wood": 10},
		"wish_reward": {"wood": 22},
		"moment_reward": {"gold": 16},
		"clue": "常在本阵前院摇扇说古。",
		"bio": "银发博学的老说书人，摇着折扇讲遍三境旧闻奇谈。",
		"bond_note": "「最盼写进竹简的，是这座营地长成城郭的岁月。」",
		"habit": "晴摇折扇，寒早归屋，望夜赏月。",
		"moments": {
			"full_moon": {"label": "共赏清辉", "line": "十五月色如练，正宜论道品茶。"},
			"blood_moon": {"label": "观月记异", "line": "赤月悬空，古历载此夜灵气盛。"},
			"rainbow": {"label": "观虹记瑞", "line": "雨霁见虹，书载乃祥瑞之兆。"},
			"occasion": {"label": "佳节说古", "line": "逢此良辰，且听老夫说一段古。"},
		},
		"greetings": {
			"clear": "春风拂檐，正宜摇扇说一段古。",
			"rain": "雨打青瓦，最添几分旧日古意。",
			"snow": "窗边看孩童戏雪，老夫也快活。",
			"fog": "雾锁远峰，行军切莫心浮气躁。",
			"summer_sun": "撑伞慢行听蝉鸣，亦是清福。",
			"rainbow": "虹霓贯空，连孩童都乐得直蹦。",
			"full_moon": "望夜月明如水，不妨小坐片刻。",
			"blood_moon": "赤月之宵，星台秘银怕要生辉。",
			"evening": "晚风微凉，该点灯整理旧笔录。",
			"repeat": "哈哈，这一盏茶回甘绵长呐。",
		},
		"gift_reply": "茶汤清亮回甘，今日定讲个痛快！",
		"wish_reply": "老夫正念着这口新茶，妙极妙极！",
	},
	{
		"id": "shrine_kaede",
		"name": Glossary.NPC_NAMES["shrine_kaede"],
		"title": Glossary.NPC_TITLES["shrine_kaede"],
		"group": "町民",
		"facility": "achievements",
		"facility_label": "功绩阁",
		"villager_role": "shrine_keeper",
		"archetype": "woman",
		"garment": "miko",
		"tunic": "f2ecde",
		"accent": "b53e2e",
		"hat": "ribbon",
		"habitat": "Shrine",
		"unlock_camp": 1,
		"greet_verb": "拂尘净铃",
		"anim_kind": "bell_sweep",
		"gift_label": "献净坛星尘",
		"gift_cost": {"dust": 2},
		"gift_name": "净坛星尘",
		"wish_icon": "dust",
		"token_reward": {"gold": 15},
		"wish_reward": {"gold": 28},
		"moment_reward": {"gold": 16},
		"clue": "守候在功绩阁鸟居前的清雅巫女。",
		"bio": "拂拭绘马、记刻功勋的守阁巫女，晨昏皆从容守礼。",
		"bond_note": "「每枚绘马皆刻旅团足迹，愿风雪温柔待你们。」",
		"habit": "晨扫青阶，夏夜赏萤，望夜观月。",
		"moments": {
			"fireflies": {"label": "灯下赏萤", "line": "流萤飘过鸟居，灯色都温柔了。"},
			"full_moon": {"label": "月下祈愿", "line": "清辉映绘马，愿旅团一路平安。"},
			"occasion": {"label": "同挂新绘马", "line": "佳节奉新牌，岁岁安宁无恙。"},
		},
		"greetings": {
			"clear": "安好。刚拂过绘马，日色正温润。",
			"rain": "细雨洗净朱漆，欢迎来檐下避雨。",
			"snow": "白雪映鸟居，一年里最清幽景致。",
			"fog": "雾漫石灯，阁前宛若浮在云端。",
			"summer_sun": "撑起和纸阳伞，暑意便淡了几分。",
			"rainbow": "彩虹弯在阁檐上，宛如一笔朱彩。",
			"fireflies": "流萤点点，夏夜格外静谧安然。",
			"evening": "晚灯点亮了，阁前清静宜小憩。",
			"repeat": "铜铃轻响一声，愿你今日顺遂。",
		},
		"gift_reply": "星尘澄澈，用来净拭铜铃极好。",
		"wish_reply": "正需星尘净坛，有劳团长挂心！",
	},
	{
		"id": "child_komame",
		"name": Glossary.NPC_NAMES["child_komame"],
		"title": Glossary.NPC_TITLES["child_komame"],
		"group": "町民",
		"facility": "roster",
		"facility_label": "居所空地",
		"villager_role": "play_child_a",
		"archetype": "child",
		"garment": "festival_vest",
		"tunic": "d96b38",
		"accent": "f4d47c",
		"hat": "child_bob",
		"habitat": "Inn",
		"unlock_camp": 1,
		"greet_verb": "转小风车",
		"anim_kind": "pinwheel",
		"gift_label": "递三色团子",
		"gift_cost": {"gold": 15},
		"gift_name": "三色团子",
		"wish_icon": "coin",
		"token_reward": {"wood": 10},
		"wish_reward": {"wood": 18},
		"moment_reward": {"gold": 12},
		"clue": "常在居所门前举风车奔跑。",
		"bio": "营地最有朝气的小家伙，常跟着柴犬琥珀满街追风。",
		"bond_note": "「等我长高了，也要背着木剑跟团长去远征！」",
		"habit": "晴追风车，雨后踩水，入夜早睡。",
		"moments": {
			"rainbow": {"label": "指天欢呼", "line": "哇——七色大彩虹挂在屋顶上啦！"},
			"fireflies": {"label": "一起追萤", "line": "轻一点！萤火虫飞到灯笼边啦！"},
			"light_snow": {"label": "堆小雪人", "line": "我滚好雪球啦，快给它插松枝！"},
			"occasion": {"label": "领节庆糖", "line": "过节真好，满街都是暖灯笼！"},
		},
		"greetings": {
			"clear": "团长你看，琥珀都快追不上我啦！",
			"rain": "等雨停了我第一个冲出去看彩虹！",
			"snow": "穿好红棉袄啦，咱们堆小雪人吧！",
			"fog": "雾太大，我乖乖在门廊转风车！",
			"summer_sun": "呼呼——夏天的小风车转得真快！",
			"rainbow": "快看快看，天上挂着大彩虹呀！",
			"fireflies": "嘿咻，别吓跑那只亮晶晶的萤虫！",
			"evening": "阿铃姐喊吃饭啦，明天再来玩哦！",
			"repeat": "呼——风车转起来啦，哈哈！",
		},
		"gift_reply": "哇是三色团子！粉的白的我都爱！",
		"wish_reply": "馋了一上午的团子！谢谢团长！",
	},
	{
		"id": "watchman_tetsuzo",
		"name": Glossary.NPC_NAMES["watchman_tetsuzo"],
		"title": Glossary.NPC_TITLES["watchman_tetsuzo"],
		"group": "匠师",
		"facility": "camp",
		"facility_label": "营地长街",
		"villager_role": "watchman",
		"archetype": "man",
		"garment": "ronin_cloak",
		"tunic": "383436",
		"accent": "f4d47c",
		"hat": "kasa",
		"habitat": "NightRoad",
		"unlock_camp": 1,
		"greet_verb": "拨亮夜灯",
		"anim_kind": "lantern_trim",
		"gift_label": "赠防风松明",
		"gift_cost": {"wood": 12},
		"gift_name": "防风松明",
		"wish_icon": "wood",
		"token_reward": {"gold": 15},
		"wish_reward": {"gold": 25},
		"moment_reward": {"wood": 12},
		"clue": "深夜提灯击柝巡遍全街的守夜人。",
		"bio": "昼伏夜出的寡言更夫，提油灯击木柝护佑营地五檐。",
		"bond_note": "「听见平静打更声，大伙梦里安生，便是本分。」",
		"habit": "深夜提灯巡街，雨雪披蓑，赤月警觉。",
		"moments": {
			"meteors": {"label": "夜巡观星", "line": "北天划过好几道流星，真稀罕。"},
			"blood_moon": {"label": "同巡赤夜", "line": "五处门锁皆安，今夜由我守着。"},
			"occasion": {"label": "添灯守岁", "line": "佳节灯火盛，更要留神火烛。"},
		},
		"greetings": {
			"clear": "刚给木柝上了桐油，夜里更脆亮。",
			"rain": "披蓑衣戴斗笠，照样巡遍五檐。",
			"snow": "雪夜静得很，长街平安无恙。",
			"meteors": "巡到街口撞见流星雨，难得一见。",
			"blood_moon": "赤月挂天，我把木柝敲得密了些。",
			"late_night": "小心火烛——长街安宁，早些歇吧。",
			"evening": "暮灯刚起，待会宵禁交给我照看。",
			"repeat": "灯芯拨亮了，照十步都清清楚楚。",
		},
		"gift_reply": "上好干松明，大雾夜也遇风不灭！",
		"wish_reply": "正愁松明见底，谢过团长雪中送炭！",
	},
	{
		"id": "pet_mikan",
		"name": Glossary.NPC_NAMES["pet_mikan"],
		"title": Glossary.NPC_TITLES["pet_mikan"],
		"group": "灵伴",
		"facility": "roster",
		"facility_label": "居所暖檐",
		"villager_role": "pet_cat",
		"archetype": "pet_cat",
		"garment": "cat",
		"tunic": "d9823b",
		"accent": "f5e5c8",
		"hat": "none",
		"habitat": "Inn",
		"unlock_camp": 1,
		"greet_verb": "轻抚下巴",
		"anim_kind": "pet_purr",
		"gift_label": "喂晒干小鱼",
		"gift_cost": {"gold": 15},
		"gift_name": "晒干小鱼",
		"wish_icon": "coin",
		"token_reward": {"gold": 12},
		"wish_reward": {"gold": 24},
		"moment_reward": {"gold": 15},
		"clue": "常在居所暖檐下打盹的胖橘猫。",
		"bio": "圆滚滚的柑橘虎斑猫，最爱在居所檐下晒日光浴。",
		"bond_note": "「呼噜……毛茸茸脑袋埋进掌心，推来枚小铜板。」",
		"habit": "晴暖蜷檐小憩，遇雨雪即钻回室内。",
		"moments": {
			"summer_sun": {"label": "檐阴小憩", "line": "呼噜……摊成暖烘烘的小猫饼。"},
			"rainbow": {"label": "仰望七彩", "line": "喵？歪头盯着彩虹直晃尾巴。"},
			"occasion": {"label": "系节庆铃", "line": "喵呜～新铃铛叮当轻响！"},
		},
		"greetings": {
			"clear": "喵呜～眯眼翻肚皮蹭蹭你。",
			"rain": "咪……缩在干檐下舔前爪。",
			"snow": "喵！团成橘汤圆烤着炭火。",
			"summer_sun": "呼噜……挑块檐阴打起盹。",
			"rainbow": "喵？好奇仰望天边七彩光。",
			"evening": "喵呜～暖灯下伸个大懒腰。",
			"repeat": "呼噜呼噜……舒服眯起双眼。",
		},
		"gift_reply": "喵嗷！咔哧吃完小鱼绕你呼噜。",
		"wish_reply": "喵呜！叼来亮铜板推你脚边！",
	},
	{
		"id": "pet_kohaku",
		"name": Glossary.NPC_NAMES["pet_kohaku"],
		"title": Glossary.NPC_TITLES["pet_kohaku"],
		"group": "灵伴",
		"facility": "roster",
		"facility_label": "町街草径",
		"villager_role": "pet_dog",
		"archetype": "pet_dog",
		"garment": "dog",
		"tunic": "cf8d48",
		"accent": "db5742",
		"hat": "none",
		"habitat": "Courtyard",
		"unlock_camp": 1,
		"greet_verb": "抛枝嬉戏",
		"anim_kind": "dog_fetch",
		"gift_label": "给耐咬皮绳",
		"gift_cost": {"hide": 2},
		"gift_name": "耐咬皮绳",
		"wish_icon": "hide",
		"token_reward": {"wood": 10},
		"wish_reward": {"wood": 20},
		"moment_reward": {"wood": 12},
		"clue": "系红领巾陪孩童奔跑的柴犬。",
		"bio": "戴朱红领巾的赤色柴犬，蓬松卷尾见人就欢快摇摆。",
		"bond_note": "「汪呜！叼着心爱木枝跑来，湿鼻子轻顶手背。」",
		"habit": "晴雪皆爱满院撒欢，夜雨乖乖入屋。",
		"moments": {
			"light_snow": {"label": "雪地打滚", "line": "汪呜！浅雪里一蹦一跳扑雪花！"},
			"rainbow": {"label": "追虹撒欢", "line": "汪汪！红领巾迎彩虹一甩一甩！"},
			"occasion": {"label": "讨节庆骨", "line": "汪！螺旋桨尾巴围着你转圈！"},
		},
		"greetings": {
			"clear": "汪！卷尾巴摇得飞快转圈！",
			"rain": "呜……下巴搭在门槛望雨丝。",
			"snow": "汪呜！浅雪里兴奋扑雪花！",
			"summer_sun": "哈啊～吐小舌头阴凉歇脚。",
			"rainbow": "汪汪！冲着天边彩虹蹦高高！",
			"evening": "呜～跑累蜷在草垫轻摇尾。",
			"repeat": "汪呜！敏捷叼回松枝邀玩！",
		},
		"gift_reply": "汪呜！叼起新皮绳邀你拔河！",
		"wish_reply": "汪汪！林边叼回一捆干木柴！",
	},
	{
		"id": "tea_maiden_hotaru",
		"name": Glossary.NPC_NAMES["tea_maiden_hotaru"],
		"title": Glossary.NPC_TITLES["tea_maiden_hotaru"],
		"group": "町民",
		"facility": "camp",
		"facility_label": "本阵茶亭",
		"villager_role": "tea_maiden",
		"archetype": "woman",
		"garment": "furisode",
		"tunic": "d98fa0",
		"accent": "f4d47c",
		"hat": "hairpin",
		"habitat": "Courtyard",
		"unlock_camp": 6,
		"greet_verb": "品四时茶",
		"anim_kind": "flower_tea",
		"gift_label": "赠花蜜琥珀",
		"gift_cost": {"amber": 2},
		"gift_name": "花蜜琥珀",
		"wish_icon": "amber",
		"token_reward": {"gold": 18},
		"wish_reward": {"gold": 36},
		"moment_reward": {"gold": 18},
		"clue": "营地升至 Lv.6 后入驻茶亭。",
		"bio": "在本阵支起花茶席的温婉姑娘，随四时更替焙茶。",
		"bond_note": "「四时茶香常在，愿团长忙里总有热茶可饮。」",
		"habit": "晴日候茶席，夏撑粉伞，夜赏流萤。",
		"moments": {
			"rainbow": {"label": "茶映长虹", "line": "茶碗里映进了一小段七彩天光呢。"},
			"fireflies": {"label": "茶亭观萤", "line": "流萤飞过茶席，像撒了一把碎金。"},
			"summer_sun": {"label": "冷泡青茶", "line": "撑起樱粉阳伞，共饮一盏冷泡茶。"},
			"occasion": {"label": "奉节气花茶", "line": "今日特调时令花茶，请团长慢用。"},
		},
		"greetings": {
			"clear": "新沏的四时茶透着青香，请慢用。",
			"rain": "听雨煮茶最清雅，茶香格外绵长。",
			"snow": "炭火焙茶配粟米糕，最解冬日寒。",
			"summer_sun": "替茶席备了冷泡青茶，消暑正好。",
			"rainbow": "雨霁虹起，茶汤也映出几分彩光。",
			"fireflies": "流萤点点，夏夜格外动人呀。",
			"repeat": "再续半盏清茶，歇一歇眉眼吧。",
		},
		"gift_reply": "透亮的花蜜琥珀，融进新茶格外甜！",
		"wish_reply": "正想调一壶琥珀花蜜茶，多谢团长！",
	},
	{
		"id": "monk_genkai",
		"name": Glossary.NPC_NAMES["monk_genkai"],
		"title": Glossary.NPC_TITLES["monk_genkai"],
		"group": "长者",
		"facility": "achievements",
		"facility_label": "功绩阁长廊",
		"villager_role": "chronicler",
		"archetype": "elder",
		"garment": "monk_robe",
		"tunic": "647a68",
		"accent": "f4d47c",
		"hat": "elder_bun",
		"habitat": "Shrine",
		"unlock_camp": 12,
		"greet_verb": "对坐听禅",
		"anim_kind": "zen_tea",
		"gift_label": "奉沉香灵灰",
		"gift_cost": {"ash": 2},
		"gift_name": "沉香灵灰",
		"wish_icon": "ash",
		"token_reward": {"gold": 20},
		"wish_reward": {"wood": 28},
		"moment_reward": {"wood": 16},
		"clue": "营地升至 Lv.12 后驻锡禅席。",
		"bio": "踏遍诸境慕名而来的老禅师，常于功绩阁静观古卷。",
		"bond_note": "「心系邻里、善待草木生灵之处，灯火方能长明。」",
		"habit": "晴读碑行禅，望夜赏月，雨雪抄卷。",
		"moments": {
			"full_moon": {"label": "望月坐禅", "line": "明月照大千，今夜清辉殊胜难得。"},
			"light_snow": {"label": "听雪抄卷", "line": "雪覆千山万物静，正好定心品茗。"},
			"occasion": {"label": "佳节祝安", "line": "阿弥陀佛，愿营地岁岁灯火长明。"},
		},
		"greetings": {
			"clear": "阿弥陀佛。清风徐来，营地气象日新。",
			"rain": "一雨滋万物，静听檐滴亦是清修。",
			"snow": "雪覆千山万物静，正宜整理古卷。",
			"fog": "雾中行路不求疾，步步着实便好。",
			"rainbow": "虚空生彩霓，见之令人心生欢喜。",
			"full_moon": "明月遍洒清辉，今夜殊胜难得。",
			"repeat": "心静茶自甘，团长不必挂怀尘务。",
		},
		"gift_reply": "善哉，此沉香灵灰清正安神。",
		"wish_reply": "夜里抄经正需此香，功德无量！",
	},
	{
		"id": "herbalist_chizuru",
		"name": Glossary.NPC_NAMES["herbalist_chizuru"],
		"title": Glossary.NPC_TITLES["herbalist_chizuru"],
		"group": "町民",
		"facility": "roster",
		"facility_label": "药草晾檐",
		"villager_role": "chatter_a",
		"archetype": "woman",
		"garment": "kosode",
		"tunic": "647a68",
		"accent": "e0a93b",
		"hat": "hairpin",
		"habitat": "Inn",
		"unlock_camp": 1,
		"greet_verb": "问草识药",
		"anim_kind": "herb_brew",
		"gift_label": "赠晨露星尘",
		"gift_cost": {"dust": 2},
		"gift_name": "晨露星尘",
		"wish_icon": "dust",
		"token_reward": {"gold": 15},
		"wish_reward": {"gold": 30},
		"moment_reward": {"gold": 16},
		"clue": "常在居所檐下晾晒草药香囊。",
		"bio": "熟稔百草香方的温静药师，常为归营武者备安神草。",
		"bond_note": "「草木淋雨见晴方成药性，旅团走过的路也一样。」",
		"habit": "晴晒药草，雾晨采露，夏撑薄荷伞。",
		"moments": {
			"rain": {"label": "听雨捣药", "line": "细雨润阶，药臼声听着格外静心。"},
			"fog": {"label": "雾晨采露", "line": "晨雾凝在艾叶上，正是入药好时辰。"},
			"rainbow": {"label": "晒药望虹", "line": "雨歇虹起，竹匾里的草香都醒了。"},
			"occasion": {"label": "赠节气香囊", "line": "缝了新香囊挂檐下，愿营地安康。"},
		},
		"greetings": {
			"clear": "刚晒好一匾干艾叶，清香扑鼻呢。",
			"rain": "雨天潮气重，先把草药收进茶亭。",
			"snow": "熬了生姜红枣汤，喝完浑身都暖。",
			"fog": "雾浓露重，草尖的露水最清冽。",
			"summer_sun": "备了薄荷安神囊，挂腰间最消暑。",
			"rainbow": "七彩映在药碾上，倒像染了花露。",
			"evening": "晚风起，该给竹匾盖上防露纱布。",
			"repeat": "这味陈皮配清茶，最是舒缓眉眼。",
		},
		"gift_reply": "星尘清冽纯净，研药提香再好不过！",
		"wish_reply": "正缺这味晨露星尘收方，多谢团长！",
	},
	{
		"id": "drummer_raizo",
		"name": Glossary.NPC_NAMES["drummer_raizo"],
		"title": Glossary.NPC_TITLES["drummer_raizo"],
		"group": "匠师",
		"facility": "pvp",
		"facility_label": "演武道场",
		"villager_role": "fighter_a",
		"archetype": "man",
		"garment": "hakama",
		"tunic": "b53e2e",
		"accent": "f4d47c",
		"hat": "headband_red",
		"habitat": "Courtyard",
		"unlock_camp": 1,
		"greet_verb": "击鼓振气",
		"anim_kind": "taiko_drum",
		"gift_label": "赠厚实兽皮",
		"gift_cost": {"hide": 2},
		"gift_name": "厚实兽皮",
		"wish_icon": "hide",
		"token_reward": {"gold": 16},
		"wish_reward": {"gold": 32},
		"moment_reward": {"gold": 18},
		"clue": "在演武道场挥槌擂鼓助威。",
		"bio": "守着道场大鼓的爽朗鼓手，鼓声震醒整条町街精气。",
		"bond_note": "「鼓声是敲给兄弟壮胆的，鼓响则旅团绝不后退！」",
		"habit": "晴日道场练鼓，雨护鼓皮，佳节擂庆。",
		"moments": {
			"rainbow": {"label": "击鼓迎虹", "line": "咚咚咚——好一道彩虹，正合擂鼓！"},
			"summer_sun": {"label": "赤日练鼓", "line": "三伏天挥槌出透汗，痛快得很！"},
			"occasion": {"label": "擂响祭典鼓", "line": "今夜祭典大鼓交给我，震亮整条街！"},
		},
		"greetings": {
			"clear": "刚绷紧鼓面，听这声儿多脆亮！",
			"rain": "雨天潮气伤鼓皮，先挪茶亭抹层油。",
			"snow": "雪天敲两记暖身鼓，比烤火还带劲！",
			"fog": "大雾天敲响引路鼓，远行客不迷路。",
			"summer_sun": "日头越烈，鼓点越要敲得利落！",
			"rainbow": "哈哈，彩虹搭桥，今日准有好兆头！",
			"evening": "收槌歇肩，来茶亭讨碗凉麦茶喝。",
			"repeat": "咚！这一槌力道足，好身手！",
		},
		"gift_reply": "好一张厚实牛皮，绷新鼓面正合适！",
		"wish_reply": "正愁旧鼓皮松了，团长送得太及时！",
	},
	{
		"id": "carpenter_tatsukichi",
		"name": Glossary.NPC_NAMES["carpenter_tatsukichi"],
		"title": Glossary.NPC_TITLES["carpenter_tatsukichi"],
		"group": "匠师",
		"facility": "camp",
		"facility_label": "本阵木作坊",
		"villager_role": "carpenter",
		"archetype": "man",
		"garment": "apron",
		"tunic": "99704e",
		"accent": "f2ecde",
		"hat": "headband",
		"habitat": "Forge",
		"unlock_camp": 6,
		"greet_verb": "刨木试榫",
		"anim_kind": "wood_plane",
		"gift_label": "赠上等杉木",
		"gift_cost": {"wood": 20},
		"gift_name": "上等杉木",
		"wish_icon": "wood",
		"token_reward": {"gold": 18},
		"wish_reward": {"gold": 35},
		"moment_reward": {"wood": 15},
		"clue": "营地升至 Lv.6 后驻守木作坊。",
		"bio": "一手建起飞檐茶廊的老木匠，纯凭榫卯咬合十丈梁。",
		"bond_note": "「见大伙围在茶亭歇脚，比任何赏银都舒坦。」",
		"habit": "白日抡刨修檐，雨雪验瓦，闲饮粗茶。",
		"moments": {
			"rain": {"label": "听雨验梁", "line": "听这落雨声，飞檐瓦槽一滴不漏！"},
			"light_snow": {"label": "检瓦护檐", "line": "雪压木梁吱呀响，结实得很呐。"},
			"occasion": {"label": "扎灯架彩", "line": "替茶亭扎好新灯架，今晚格外亮堂！"},
		},
		"greetings": {
			"clear": "木纹顺直，今天刨出来的木花真匀。",
			"rain": "正好听听檐水走得顺不顺畅。",
			"snow": "屋顶椽木加厚过，大雪也压不弯。",
			"fog": "雾重木头易返潮，先搁炉边烘干。",
			"summer_sun": "这片长檐荫凉宽，大伙儿都爱坐。",
			"rainbow": "雨过天晴，木香混着彩虹格外清爽。",
			"evening": "收好墨斗曲尺，喝盏热茶解解乏。",
			"repeat": "这一推刨稳当，丝滑得像绸缎！",
		},
		"gift_reply": "年轮细密的好杉木，做新茶几绝配！",
		"wish_reply": "正缺老杉木修茶亭栏杆，谢过团长！",
	},
	{
		"id": "child_koume",
		"name": Glossary.NPC_NAMES["child_koume"],
		"title": Glossary.NPC_TITLES["child_koume"],
		"group": "町民",
		"facility": "roster",
		"facility_label": "町街荷塘",
		"villager_role": "play_child_b",
		"archetype": "child",
		"garment": "jinbei",
		"tunic": "598eb8",
		"accent": "f2ecde",
		"hat": "twin_bun",
		"habitat": "Inn",
		"unlock_camp": 6,
		"greet_verb": "折纸千鹤",
		"anim_kind": "origami_crane",
		"gift_label": "赠晶莹琥珀",
		"gift_cost": {"amber": 1},
		"gift_name": "晶莹琥珀",
		"wish_icon": "amber",
		"token_reward": {"wood": 12},
		"wish_reward": {"wood": 24},
		"moment_reward": {"gold": 14},
		"clue": "营地升至 Lv.6 后在居所嬉戏。",
		"bio": "背竹网的灵巧小姑娘，爱折千羽鹤收落花与亮石子。",
		"bond_note": "「百只纸鹤挂檐下，愿大家每次出门平安带笑归！」",
		"habit": "晴追风车，夏夜扑萤，雨天茶亭折鹤。",
		"moments": {
			"fireflies": {"label": "纱网扑萤", "line": "嘘——抓到只小灯笼，放它飞！"},
			"rainbow": {"label": "数虹七色", "line": "红橙黄绿青蓝紫，一道都没漏掉！"},
			"light_snow": {"label": "滚大雪球", "line": "团长快来，咱们比谁滚得最圆！"},
			"occasion": {"label": "提花灯游街", "line": "小花灯亮啦，像抱着颗星星！"},
		},
		"greetings": {
			"clear": "团长你看，我新折的蓝纸鹤会飞哦！",
			"rain": "下雨天窝在茶亭折纸鹤最安逸啦。",
			"snow": "雪花落手心就化了，好冰好痒呀！",
			"fog": "雾蒙蒙的，好像藏着小精灵呢。",
			"summer_sun": "穿蓝甚平最凉快，待会去荷塘看鱼！",
			"rainbow": "哇！彩虹的颜色和我的彩纸一样亮！",
			"fireflies": "流萤飞起来啦，快看那一片小星光！",
			"evening": "把纸鹤挂好窗边，明早继续玩呀！",
			"repeat": "嘿嘿，这只纸鹤送给团长当护身符！",
		},
		"gift_reply": "哇像糖块一样透亮的琥珀！我珍藏好！",
		"wish_reply": "找了好久的亮晶晶琥珀！团长最好啦！",
	},
]

## 邻里雅玩小戏（每人每营历日限 1 次，免费游玩，纯正向情谊 + 小额回礼，丰富日常互动感）。
const PLAY_GAMES := {
	"innkeeper_osuzu": {"label": "猜新茶香", "kind": "tea_guess",
		"great_tag": "一口识茶", "great_line": "哇，团长竟猜中是头采焙茶！", "great_reward": {"gold": 18},
		"good_tag": "茶韵相投", "good_line": "茶香清甜，陪我试新茶最开心啦。", "good_reward": {"gold": 10}},
	"blacksmith_genzo": {"label": "试锻一锤", "kind": "forge_strike",
		"great_tag": "金石清鸣", "great_line": "铛——火星笔直，绝佳的一锤！", "great_reward": {"iron": 1, "gold": 10},
		"good_tag": "火候稳当", "good_line": "落锤不偏不倚，好臂力！", "good_reward": {"gold": 12}},
	"storyteller_soan": {"label": "手谈一局", "kind": "go_match",
		"great_tag": "妙手连珠", "great_line": "妙啊！这一手飞压令老夫拍案！", "great_reward": {"gold": 20},
		"good_tag": "棋逢知音", "good_line": "胜负无妨，得此清雅一局足矣。", "good_reward": {"wood": 12}},
	"shrine_kaede": {"label": "摇御神签", "kind": "omikuji",
		"great_tag": "御神·大吉", "great_line": "大吉！清风送瑞，万事顺遂无虞。", "great_reward": {"dust": 1, "gold": 12},
		"good_tag": "御神·中吉", "good_line": "中吉之签，平顺安宁即是福缘。", "good_reward": {"gold": 12}},
	"child_komame": {"label": "斗小风车", "kind": "pinwheel_race",
		"great_tag": "风车飞旋", "great_line": "哇！你的风车转得比我还快呀！", "great_reward": {"wood": 16},
		"good_tag": "顺风同乐", "good_line": "呼呼——两只风车一起转真好看！", "good_reward": {"wood": 10}},
	"watchman_tetsuzo": {"label": "合敲木柝", "kind": "clapper_rhythm",
		"great_tag": "梆声清越", "great_line": "笃笃笃！节奏分毫不差，真利落。", "great_reward": {"wood": 16},
		"good_tag": "稳步同巡", "good_line": "梆声沉稳，整条街听着都踏实。", "good_reward": {"gold": 10}},
	"pet_mikan": {"label": "举逗猫棒", "kind": "cat_teaser",
		"great_tag": "飞扑命中", "great_line": "喵嗷！翻滚抱住羽毛呼噜不停！", "great_reward": {"gold": 18},
		"good_tag": "懒洋蹭手", "good_line": "喵呜～拍两下蹭进你手心。", "good_reward": {"gold": 10}},
	"pet_kohaku": {"label": "抛木枝玩", "kind": "dog_branch",
		"great_tag": "凌空衔枝", "great_line": "汪呜！半空叼住木枝狂摇尾！", "great_reward": {"wood": 16},
		"good_tag": "撒欢绕圈", "good_line": "汪汪！叼回松枝轻顶你膝盖。", "good_reward": {"wood": 10}},
	"tea_maiden_hotaru": {"label": "斗茶点花", "kind": "tea_whisk",
		"great_tag": "雪沫浮花", "great_line": "茶沫如雪，团长好手艺！", "great_reward": {"amber": 1, "gold": 10},
		"good_tag": "花影浮盏", "good_line": "盏中清香悠长，真是雅致。", "good_reward": {"gold": 14}},
	"monk_genkai": {"label": "抽禅语签", "kind": "zen_lot",
		"great_tag": "禅签·明心", "great_line": "心若止水，处处皆见明月。", "great_reward": {"ash": 1, "gold": 12},
		"good_tag": "禅签·安然", "good_line": "行住坐卧皆修行，平安即福。", "good_reward": {"wood": 14}},
	"herbalist_chizuru": {"label": "配节气香", "kind": "sachet_mix",
		"great_tag": "妙香盈袖", "great_line": "艾草陈皮相合，好一缕清香！", "great_reward": {"dust": 1, "gold": 10},
		"good_tag": "草木清和", "good_line": "香气柔和安神，送给旅团解乏。", "good_reward": {"gold": 12}},
	"drummer_raizo": {"label": "击鼓合拍", "kind": "taiko_beat",
		"great_tag": "雷动三通", "great_line": "痛快！三通鼓震得人心敞亮！", "great_reward": {"hide": 1, "gold": 10},
		"good_tag": "鼓韵铿锵", "good_line": "节奏稳健有力，气势更足！", "good_reward": {"gold": 12}},
	"carpenter_tatsukichi": {"label": "对榫试卯", "kind": "joinery_fit",
		"great_tag": "天衣无缝", "great_line": "咔哒严丝合缝，好手眼呐！", "great_reward": {"wood": 20},
		"good_tag": "稳妥咬合", "good_line": "榫头服帖结实，经得起风雨。", "good_reward": {"wood": 12}},
	"child_koume": {"label": "比折纸鹤", "kind": "origami_fold",
		"great_tag": "金翼双鹤", "great_line": "哇！你的纸鹤翅膀真神气！", "great_reward": {"amber": 1, "wood": 8},
		"good_tag": "彩纸同折", "good_line": "嘻嘻，摆在茶亭栏杆排一排！", "good_reward": {"wood": 12}},
}

## 每日茶亭小托付（每营历日随机 2 位已解锁邻里发布以物易物 / 暖心小委托，+22 情谊并回赠实用物资）。
const DAILY_FAVORS := {
	"innkeeper_osuzu": {"label": "补绣坐垫", "cost": {"hide": 1}, "reward": {"gold": 32, "wood": 10}, "reply": "新皮垫耐坐多了，茶资请收下！"},
	"blacksmith_genzo": {"label": "添炉松炭", "cost": {"wood": 15}, "reward": {"iron": 2, "gold": 12}, "reply": "火旺铁熟，这俩铁锭带走！"},
	"storyteller_soan": {"label": "换旧竹简", "cost": {"wood": 12}, "reward": {"dust": 1, "gold": 22}, "reply": "新竹简润手，古卷星尘赠你！"},
	"shrine_kaede": {"label": "换绘马木", "cost": {"wood": 14}, "reward": {"dust": 2, "gold": 14}, "reply": "新绘马清香，星尘聊表谢意。"},
	"child_komame": {"label": "寻宝零食", "cost": {"gold": 12}, "reward": {"iron": 1, "wood": 14}, "reply": "林边捡的好东西换给你！"},
	"watchman_tetsuzo": {"label": "换巡夜鞋", "cost": {"hide": 1}, "reward": {"wood": 18, "gold": 20}, "reply": "新皮靴防滑耐走，谢过团长！"},
	"pet_mikan": {"label": "馋嘴小鱼", "cost": {"gold": 10}, "reward": {"amber": 1, "gold": 14}, "reply": "喵呜！叼来颗亮晶晶琥珀！"},
	"pet_kohaku": {"label": "林边挖宝", "cost": {"gold": 10}, "reward": {"hide": 1, "wood": 14}, "reply": "汪呜！树根下刨出宝贝给你！"},
	"tea_maiden_hotaru": {"label": "换茶罐料", "cost": {"iron": 1}, "reward": {"amber": 2, "gold": 18}, "reply": "铁罐最留香，两颗琥珀谢礼！"},
	"monk_genkai": {"label": "结缘香烛", "cost": {"gold": 20}, "reward": {"ash": 2, "wood": 12}, "reply": "善哉，二份沉香灵灰结缘。"},
	"herbalist_chizuru": {"label": "搭晾药架", "cost": {"wood": 14}, "reward": {"dust": 2, "gold": 16}, "reply": "药架稳当极了，星尘请收好！"},
	"drummer_raizo": {"label": "修鼓铜扣", "cost": {"iron": 1}, "reward": {"hide": 2, "gold": 16}, "reply": "鼓扣牢固，厚皮送给旅团！"},
	"carpenter_tatsukichi": {"label": "磨新刨刃", "cost": {"iron": 1}, "reward": {"wood": 28, "gold": 16}, "reply": "刨刃锋利，余下杉木全搬走！"},
	"child_koume": {"label": "换彩纸墨", "cost": {"gold": 14}, "reward": {"amber": 1, "dust": 1}, "reply": "把最闪亮的小宝贝分给你！"},
}


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in NPCS:
		ids.append(String(entry.id))
	return ids


static func npc_of(id: String) -> Dictionary:
	if _npc_index.is_empty():
		for entry in NPCS:
			_npc_index[String(entry.id)] = entry
	return _npc_index.get(id, {})


static func is_known(id: String) -> bool:
	return not npc_of(id).is_empty()


## 情谊分级功能解锁判定（未解锁的动作在茶案/小茶托中静默隐藏，模型层同样拒绝执行）。
static func is_verb_unlocked(verb: String, bond_level: int) -> bool:
	match verb:
		"toast":
			return bond_level >= TOAST_MIN_LEVEL
		"lesson":
			return bond_level >= LESSON_MIN_LEVEL
		"charm":
			return bond_level >= CHARM_BOND_LEVEL
		"keepsake":
			return bond_level >= Keepsakes.REQUIRED_BOND_LEVEL
	return true


## Lv.4「莫逆」起，耗茶兴的场所互动 / 雅玩 / 对酌 / 请教 / 共赏回礼翻倍（不含心愿、托付与问候小礼）。
static func reward_mult_for(verb: String, bond_level: int) -> int:
	if bond_level >= GENEROUS_LEVEL and GENEROUS_VERBS.has(verb):
		return GENEROUS_REWARD_MULT
	return 1


static func scale_reward(reward: Dictionary, mult: int) -> Dictionary:
	var out := {}
	for k in reward:
		out[k] = int(reward[k]) * maxi(1, mult)
	return out


## 营中大事（远征凯旋 / 决斗首胜 / 新人入团 / 营地扩建）记入当日标记；同日多件保留更醒目者。
static func record_news(state: Dictionary, kind: String, current_day: int) -> void:
	if not Lines.is_valid_news(kind):
		return
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	var cur_kind := String(block.get("news_kind", ""))
	if int(block.get("news_day", 0)) == day_n and not cur_kind.is_empty():
		if int(Lines.NEWS_PRIORITY.get(kind, 0)) < int(Lines.NEWS_PRIORITY.get(cur_kind, 0)):
			return
	block["news_day"] = day_n
	block["news_kind"] = kind


static func news_today(state: Dictionary, current_day: int) -> String:
	var block := ensure_state(state)
	if int(block.get("news_day", 0)) != maxi(1, current_day):
		return ""
	var kind := String(block.get("news_kind", ""))
	return kind if Lines.is_valid_news(kind) else ""


static func role_to_npc_id(role_name: String) -> String:
	for entry in NPCS:
		if String(entry.villager_role) == role_name:
			return String(entry.id)
	return ""


static func is_unlocked(id: String, camp_level: int) -> bool:
	var entry := npc_of(id)
	if entry.is_empty():
		return false
	return camp_level >= int(entry.get("unlock_camp", 1))


static func bond_level_for(points: int) -> int:
	var lvl := 0
	for i in range(1, BOND_THRESHOLDS.size()):
		if points >= int(BOND_THRESHOLDS[i]):
			lvl = i
	return lvl


static func bond_title(level: int) -> String:
	return String(BOND_TITLES[clampi(level, 0, BOND_TITLES.size() - 1)])


static func next_threshold(level: int) -> int:
	var next_i := clampi(level + 1, 0, BOND_THRESHOLDS.size() - 1)
	return int(BOND_THRESHOLDS[next_i])


static func default_state() -> Dictionary:
	return {
		"entries": {},
		"daily_tokens_day": 1,
		"daily_tokens_used": 0,
		"tea_spirit_day": 1,
		"tea_spirit_used": 0,
		"rumor_day": 1,
		"rumor_used": 0,
		"dilemma_day": 1,
		"dilemmas_done": [],
		"seen_pairs": [],
		"charm_day": 0,
		"charm_npc_id": "",
		"tea_party_day": 0,
		"tea_parties": 0,
		"favors_done": 0,
		"venue_visits": 0,
		"welcomed_tiers": [1],
		"keepsakes": [],
		"equipped_keepsakes": [],
		"news_day": 0,
		"news_kind": "",
	}


static func ensure_state(state: Dictionary) -> Dictionary:
	if not state.get("npc_bonds", null) is Dictionary:
		state["npc_bonds"] = default_state()
	var block: Dictionary = state["npc_bonds"]
	if not block.get("entries", null) is Dictionary:
		block["entries"] = {}
	if not (block.get("daily_tokens_day", 1) is int or block.get("daily_tokens_day", 1) is float):
		block["daily_tokens_day"] = 1
	if not (block.get("daily_tokens_used", 0) is int or block.get("daily_tokens_used", 0) is float):
		block["daily_tokens_used"] = 0
	if not (block.get("tea_spirit_day", 1) is int or block.get("tea_spirit_day", 1) is float):
		block["tea_spirit_day"] = 1
	if not (block.get("tea_spirit_used", 0) is int or block.get("tea_spirit_used", 0) is float):
		block["tea_spirit_used"] = 0
	if not (block.get("rumor_day", 1) is int or block.get("rumor_day", 1) is float):
		block["rumor_day"] = 1
	if not (block.get("rumor_used", 0) is int or block.get("rumor_used", 0) is float):
		block["rumor_used"] = 0
	if not (block.get("dilemma_day", 1) is int or block.get("dilemma_day", 1) is float):
		block["dilemma_day"] = 1
	if not block.get("dilemmas_done", null) is Array:
		block["dilemmas_done"] = []
	if not block.get("seen_pairs", null) is Array:
		block["seen_pairs"] = []
	if not (block.get("charm_day", 0) is int or block.get("charm_day", 0) is float):
		block["charm_day"] = 0
	if not block.get("charm_npc_id", "") is String:
		block["charm_npc_id"] = ""
	if not (block.get("tea_party_day", 0) is int or block.get("tea_party_day", 0) is float):
		block["tea_party_day"] = 0
	if not (block.get("tea_parties", 0) is int or block.get("tea_parties", 0) is float):
		block["tea_parties"] = 0
	if not (block.get("favors_done", 0) is int or block.get("favors_done", 0) is float):
		block["favors_done"] = 0
	if not (block.get("venue_visits", 0) is int or block.get("venue_visits", 0) is float):
		block["venue_visits"] = 0
	if not block.get("welcomed_tiers", null) is Array:
		block["welcomed_tiers"] = [1]
	if not block.get("keepsakes", null) is Array:
		block["keepsakes"] = []
	if not block.get("equipped_keepsakes", null) is Array:
		block["equipped_keepsakes"] = []
	if not (block.get("news_day", 0) is int or block.get("news_day", 0) is float):
		block["news_day"] = 0
	if not block.get("news_kind", "") is String:
		block["news_kind"] = ""
	return block


static func entry_row(state: Dictionary, id: String) -> Dictionary:
	var block := ensure_state(state)
	var raw: Variant = block.entries.get(id, null)
	if raw is Dictionary:
		return {
			"met": bool(raw.get("met", false)),
			"bond": int(raw.get("bond", 0)),
			"talks": int(raw.get("talks", 0)),
			"gifts": int(raw.get("gifts", 0)),
			"stories": int(raw.get("stories", 0)),
			"greet_day": int(raw.get("greet_day", 0)),
			"gift_day": int(raw.get("gift_day", 0)),
			"moment_day": int(raw.get("moment_day", 0)),
			"moment_tag": String(raw.get("moment_tag", "")),
			"play_day": int(raw.get("play_day", 0)),
			"favor_day": int(raw.get("favor_day", 0)),
			"venue_day": int(raw.get("venue_day", 0)),
			"venue_last": String(raw.get("venue_last", "")),
			"wake_day": int(raw.get("wake_day", 0)),
			"toast_day": int(raw.get("toast_day", 0)),
			"lesson_day": int(raw.get("lesson_day", 0)),
			"rumor_day": int(raw.get("rumor_day", 0)),
		}
	return {
		"met": false,
		"bond": 0,
		"talks": 0,
		"gifts": 0,
		"stories": 0,
		"greet_day": 0,
		"gift_day": 0,
		"moment_day": 0,
		"moment_tag": "",
		"play_day": 0,
		"favor_day": 0,
		"venue_day": 0,
		"venue_last": "",
		"wake_day": 0,
		"toast_day": 0,
		"lesson_day": 0,
		"rumor_day": 0,
	}


static func tea_spirit_max(state: Dictionary) -> int:
	return TEA_SPIRIT_MAX + int(Keepsakes.total_bonuses(state).get("tea_spirit_max", 0.0))


static func rumor_daily_cap(state: Dictionary) -> int:
	return RUMOR_DAILY_CAP + int(Keepsakes.total_bonuses(state).get("rumor_cap", 0.0))


static func dilemma_daily_cap(state: Dictionary) -> int:
	return DILEMMA_DAILY_CAP + int(Keepsakes.total_bonuses(state).get("dilemma_cap", 0.0))


static func tea_party_wood_cost(state: Dictionary) -> int:
	return maxi(2, TEA_PARTY_WOOD_COST - int(Keepsakes.total_bonuses(state).get("tea_party_wood_disc", 0.0)))


static func tea_spirit_used_today(state: Dictionary, current_day: int) -> int:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	if int(block.get("tea_spirit_day", 1)) != day_n:
		return 0
	return clampi(int(block.get("tea_spirit_used", 0)), 0, tea_spirit_max(state))


static func tea_spirit_remaining(state: Dictionary, current_day: int) -> int:
	return maxi(0, tea_spirit_max(state) - tea_spirit_used_today(state, current_day))


static func rumors_used_today(state: Dictionary, current_day: int) -> int:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	if int(block.get("rumor_day", 1)) != day_n:
		return 0
	return clampi(int(block.get("rumor_used", 0)), 0, rumor_daily_cap(state))


static func rumors_remaining(state: Dictionary, current_day: int) -> int:
	return maxi(0, rumor_daily_cap(state) - rumors_used_today(state, current_day))


static func tier_unlocked_npcs(tier_level: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in NPCS:
		if int(entry.get("unlock_camp", 1)) == tier_level:
			out.append(entry)
	return out


static func pending_welcome_tier(state: Dictionary, camp_level: int) -> int:
	var block := ensure_state(state)
	var welcomed: Array = block.get("welcomed_tiers", [1])
	for t in UNLOCK_TIERS:
		if int(t) > 1 and camp_level >= int(t) and not welcomed.has(int(t)):
			return int(t)
	return 0


static func ack_welcome_tier(state: Dictionary, tier_level: int) -> void:
	var block := ensure_state(state)
	var welcomed: Array = block.get("welcomed_tiers", [1])
	if not welcomed.has(1):
		welcomed.append(1)
	if UNLOCK_TIERS.has(tier_level) and not welcomed.has(tier_level):
		welcomed.append(tier_level)
	block["welcomed_tiers"] = welcomed


static func is_nocturnal(id: String) -> bool:
	if id == "watchman_tetsuzo":
		return true
	var entry := npc_of(id)
	return bool(entry.get("nocturnal", false))


static func is_sleeping(id: String, env := {}, daylight := Vector3.ZERO) -> bool:
	var entry := npc_of(id)
	if entry.is_empty():
		return false
	if is_nocturnal(id):
		return false
	var phase := String(env.get("phase", ""))
	if env.has("minute") and float(env.get("minute", -1.0)) >= 0.0:
		var m := fposmod(float(env.get("minute", 660.0)), 1440.0)
		var hr := m / 60.0
		var sleep_hr := float(entry.get("sleep_hour", 21.0 if String(entry.get("archetype", "")) == "child" else 22.0))
		if hr >= sleep_hr or hr < 5.5:
			return true
		return false
	if phase == "late_night" or daylight.x >= 0.56:
		return true
	return false


static func sleep_grumble_line(id: String) -> String:
	var entry := npc_of(id)
	var grp := String(entry.get("group", "町民"))
	var pool: Array = Ext.WAKE_GRUMBLES.get(grp, Ext.WAKE_GRUMBLES["町民"])
	if pool.is_empty():
		return "唔……大晚上扰人清梦……"
	return String(pool[posmod(absi(id.hash()), pool.size())])


static func home_venue_of(id: String) -> String:
	var entry := npc_of(id)
	if entry.has("home_venue"):
		return String(entry.home_venue)
	var routine := _routine_of(id)
	for slot_k in ["morning", "evening", "midday"]:
		var v := String(routine.get(slot_k, {}).get("venue", ""))
		if not v.is_empty() and v != "veranda":
			return v
	match String(entry.get("facility", "camp")):
		"roster":
			return "residence"
		"forge":
			return "storehouse"
		"achievements":
			return "shrine"
		"pvp":
			return "dojo"
		_:
			return "courtyard"


static func _routine_of(id: String) -> Dictionary:
	if ROUTINES.has(id):
		return ROUTINES[id]
	var entry := npc_of(id)
	if entry.has("routine") and entry.routine is Dictionary:
		return entry.routine
	return {}


static func is_valid_venue(venue_id: String) -> bool:
	return VENUES.has(venue_id)


static func venue_label(venue_id: String) -> String:
	return String(VENUES.get(venue_id, {}).get("label", "营地"))


static func time_slot_for(env := {}, daylight := Vector3.ZERO) -> String:
	if env.has("minute") and float(env.get("minute", -1.0)) >= 0.0:
		var m := fposmod(float(env.get("minute", 660.0)), 1440.0)
		if m >= 330.0 and m < 630.0:
			return "morning"
		if m >= 630.0 and m < 990.0:
			return "midday"
		if m >= 990.0 and m < 1260.0:
			return "evening"
		return "night"
	var phase := String(env.get("phase", ""))
	if phase == "late_night" or daylight.x >= 0.54:
		return "night"
	if phase == "evening" or daylight.y >= 0.28:
		return "evening"
	if phase == "dawn":
		return "morning"
	if phase == "morning":
		return "morning"
	return "midday"


static func _indoor_shelter_for(id: String) -> Dictionary:
	match id:
		"blacksmith_genzo", "carpenter_tatsukichi", "watchman_tetsuzo":
			return {"venue": "storehouse", "activity": "避雨整备物料"}
		"storyteller_soan", "tea_maiden_hotaru", "monk_genkai":
			return {"venue": "teahouse", "activity": "馆中避雨叙话"}
		_:
			return {"venue": "residence", "activity": "居所檐下避雨"}


static func current_schedule_for(id: String, env := {}, daylight := Vector3.ZERO) -> Dictionary:
	var routine := _routine_of(id)
	if routine.is_empty():
		return {"slot": "midday", "venue": home_venue_of(id), "venue_label": venue_label(home_venue_of(id)), "activity": "营地闲步", "sleeping": is_sleeping(id, env, daylight)}
	var slot := time_slot_for(env, daylight)
	var stop: Dictionary = routine.get(slot, routine.get("midday", {"venue": home_venue_of(id), "activity": "营地闲步"}))
	var v_id := String(stop.get("venue", home_venue_of(id)))
	var act := String(stop.get("activity", "营地闲步"))
	var asleep := is_sleeping(id, env, daylight)
	if asleep:
		act = "安稳熟睡中"
	else:
		# Weather-aware indoor shelter: storms & rain send outdoor walkers indoors cleanly!
		var wmode := String(env.get("weather_mode", "clear"))
		if wmode in ["severe", "lightning", "hurricane", "hail"] and v_id == "courtyard" and not is_nocturnal(id):
			var sh := _indoor_shelter_for(id)
			v_id = String(sh.venue)
			act = String(sh.activity)
		elif wmode in ["rain", "moderate_rain", "sleet"] and v_id == "courtyard" and (id.begins_with("pet_") or id.begins_with("child_") or id.begins_with("story_child") or id.begins_with("snow_child")):
			var sh := _indoor_shelter_for(id)
			v_id = String(sh.venue)
			act = String(sh.activity)
	return {
		"slot": slot,
		"venue": v_id,
		"venue_label": venue_label(v_id),
		"activity": act,
		"sleeping": asleep,
	}


static func schedule_summary_for(id: String) -> String:
	var routine := _routine_of(id)
	if routine.is_empty():
		return ""
	var labels := [["morning", "晨"], ["midday", "昼"], ["evening", "暮"], ["night", "夜"]]
	var parts: Array[String] = []
	for pair in labels:
		var stop: Dictionary = routine.get(pair[0], {})
		var v_id := String(stop.get("venue", "veranda"))
		var short_v := String(VENUES.get(v_id, {}).get("short", "茶亭"))
		parts.append("%s·%s" % [String(pair[1]), short_v])
	return " → ".join(parts)


static func venue_interaction_spec(id: String, venue_id: String) -> Dictionary:
	var v_meta: Dictionary = VENUES.get(venue_id, VENUES["courtyard"])
	var entry := npc_of(id)
	var v_acts: Dictionary = entry.get("venue_acts", {})
	var spec: Dictionary = {}
	if v_acts.has(venue_id):
		spec = v_acts[venue_id]
	else:
		var v_map: Dictionary = VENUE_INTERACTIONS.get(venue_id, {})
		spec = v_map.get(id, v_map.get("_default", {}))
	var bond_amt := int(v_meta.get("bond", VENUE_BOND))
	return {
		"venue_id": venue_id,
		"venue_label": String(v_meta.get("label", "营地")),
		"verb": String(spec.get("verb", v_meta.get("action", "亲近闲叙"))),
		"badge": String(v_meta.get("badge", "互动")),
		"bond": bond_amt,
		"line": String(spec.get("line", "在这儿遇见团长真巧，一起歇会儿吧！")),
		"repeat": String(spec.get("repeat", "今日这儿已打理妥当，回头再聊。")),
		"reward": (spec.get("reward", {"gold": 16}) as Dictionary).duplicate(true),
	}


## Returns unlocked NPCs strictly scheduled at `venue_id` right now (zero cross-venue cloning!).
static func venue_cast(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO, max_count := 4) -> Array[Dictionary]:
	if not VENUES.has(venue_id):
		return []
	var out: Array[Dictionary] = []
	var slot := time_slot_for(env, daylight)
	for entry in NPCS:
		if out.size() >= max_count:
			break
		var id := String(entry.id)
		if camp_level < int(entry.get("unlock_camp", 1)):
			continue
		var cur := current_schedule_for(id, env, daylight)
		if String(cur.venue) == venue_id:
			var ispec := venue_interaction_spec(id, venue_id)
			out.append({
				"id": id,
				"name": String(entry.name),
				"title": String(entry.title),
				"activity": String(cur.activity),
				"action_label": String(ispec.verb),
				"venue_id": venue_id,
				"slot": slot,
				"sleeping": bool(cur.get("sleeping", false)),
			})
	return out


## Deterministic per-camp-day Daily Favor selection (2 unlocked neighbors distinct from Daily Wishes when possible).
static func daily_favor_ids(current_day: int, camp_level: int) -> Array[String]:
	var pool: Array[String] = []
	for entry in NPCS:
		if camp_level >= int(entry.get("unlock_camp", 1)):
			pool.append(String(entry.id))
	if pool.is_empty():
		return []
	var wishes := daily_wish_ids(current_day, camp_level)
	var preferred: Array[String] = []
	for pid in pool:
		if not wishes.has(pid):
			preferred.append(pid)
	var src: Array[String] = preferred if preferred.size() >= 2 else pool
	var day_n := maxi(1, current_day)
	var out: Array[String] = []
	var first_idx := posmod(day_n * 5 + 2, src.size())
	out.append(src[first_idx])
	if src.size() >= 3:
		var second_idx := posmod(first_idx + 1 + posmod(day_n, src.size() - 1), src.size())
		if second_idx == first_idx:
			second_idx = posmod(first_idx + 1, src.size())
		out.append(src[second_idx])
	return out


static func has_daily_favor(id: String, current_day: int, camp_level: int) -> bool:
	return daily_favor_ids(current_day, camp_level).has(id)


static func play_spec_of(id: String) -> Dictionary:
	if PLAY_GAMES.has(id):
		return PLAY_GAMES[id]
	var entry := npc_of(id)
	if entry.has("play") and entry.play is Dictionary:
		return entry.play
	return {}


static func favor_spec_of(id: String) -> Dictionary:
	if DAILY_FAVORS.has(id):
		return DAILY_FAVORS[id]
	var entry := npc_of(id)
	if entry.has("favor") and entry.favor is Dictionary:
		return entry.favor
	return {}


## Deterministic-fair micro-game roll (pure-positive: ~40% great +16 / ~60% good +12, zero save-scum drift).
static func roll_play_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := play_spec_of(id)
	if spec.is_empty():
		return {"great": false, "bond": PLAY_BOND_BASE, "tag": "尽兴而归", "line": "今日同乐甚欢。", "reward": {"gold": 10}}
	var h := absi(id.hash() + current_day * 37 + prior_count * 13) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": PLAY_BOND_GREAT if is_great else PLAY_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", "尽兴而归")),
		"line": String(spec.get("great_line" if is_great else "good_line", "今日同乐甚欢。")),
		"reward": (spec.get("great_reward" if is_great else "good_reward", {"gold": 10}) as Dictionary).duplicate(true),
	}


static func toast_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	var arch := String(entry.get("archetype", "man"))
	var grp := String(entry.get("group", "町民"))
	if arch == "child":
		return {
			"label": "共饮甜茶",
			"cost": {"gold": 12},
			"tea_cost": 1,
			"great_tag": "甜茶微酣",
			"good_tag": "欢声笑语",
			"great_line": "蜂蜜麦茶真甜，松果分给你！",
			"good_line": "和团长喝甜茶最开心啦！",
			"great_reward": {"wood": 18, "amber": 1},
			"good_reward": {"wood": 12},
		}
	if grp == "灵伴" or arch in ["pet_cat", "pet_dog"]:
		return {
			"label": "赏小零嘴",
			"cost": {"gold": 14},
			"tea_cost": 1,
			"great_tag": "心满意足",
			"good_tag": "贴贴撒娇",
			"great_line": "咔哧嚼完零嘴，叼来小宝贝！",
			"good_line": "摇尾蹭蹭掌心，呼噜暖融融。",
			"great_reward": {"amber": 1, "gold": 16},
			"good_reward": {"wood": 12},
		}
	if grp == "长者":
		return {
			"label": "烹茶夜话",
			"cost": {"gold": TOAST_GOLD_COST},
			"tea_cost": 1,
			"great_tag": "促膝长谈",
			"good_tag": "清谈尽欢",
			"great_line": "三盏清茗，听老夫道段旧秘。",
			"good_line": "茶淡情长，对坐小叙甚欢。",
			"great_reward": {"dust": 1, "gold": 18},
			"good_reward": {"wood": 14},
		}
	if grp == "匠师":
		return {
			"label": "对酌小饮",
			"cost": {"gold": TOAST_GOLD_COST},
			"tea_cost": 1,
			"great_tag": "酒酣耳热",
			"good_tag": "举盏痛饮",
			"great_line": "痛快！微醺见真情，好料收好！",
			"good_line": "好酒解乏，明早更有干劲！",
			"great_reward": {"iron": 1, "gold": 18},
			"good_reward": {"wood": 14},
		}
	return {
		"label": "对酌小饮",
		"cost": {"gold": TOAST_GOLD_COST},
		"tea_cost": 1,
		"great_tag": "微醺交心",
		"good_tag": "清酌尽兴",
		"great_line": "两盏薄酒敞心扉，小礼请收下！",
		"good_line": "晚风配小酌，营地日子真有味。",
		"great_reward": {"amber": 1, "gold": 16},
		"good_reward": {"wood": 12},
	}


static func roll_toast_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := toast_spec_of(id)
	var h := absi(id.hash() + current_day * 53 + prior_count * 17) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": TOAST_BOND_GREAT if is_great else TOAST_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", "小酌尽欢")),
		"line": String(spec.get("great_line" if is_great else "good_line", "这一盏喝得真痛快！")),
		"reward": (spec.get("great_reward" if is_great else "good_reward", {"wood": 12}) as Dictionary).duplicate(true),
	}


static func lesson_spec_of(id: String) -> Dictionary:
	match id:
		"blacksmith_genzo":
			return {
				"label": "请教淬火", "cost": {"iron": 1}, "tea_cost": 1,
				"great_tag": "火候顿悟", "good_tag": "熟稔锻理",
				"great_line": "青白火色落水，淬锋摸着门道了！",
				"good_line": "铁性刚柔并济，多看炉火自有数。",
				"great_reward": {"iron": 2, "gold": 18}, "good_reward": {"gold": 22},
			}
		"carpenter_tatsukichi":
			return {
				"label": "请教木艺", "cost": {"wood": 12}, "tea_cost": 1,
				"great_tag": "巧构榫卯", "good_tag": "墨斗初成",
				"great_line": "严丝合缝！这几根老杉木带回去。",
				"good_line": "顺着木纹下刨，省力又结实。",
				"great_reward": {"wood": 28, "gold": 14}, "good_reward": {"wood": 20},
			}
		"drummer_raizo":
			return {
				"label": "习演武律", "cost": {"hide": 1}, "tea_cost": 1,
				"great_tag": "鼓韵贯气", "good_tag": "稳拍凝神",
				"great_line": "步法合鼓点，冲阵气势涨三分！",
				"good_line": "沉肩坠肘，呼吸跟稳鼓点便好。",
				"great_reward": {"hide": 2, "gold": 16}, "good_reward": {"gold": 22},
			}
		"herbalist_chizuru":
			return {
				"label": "辨草问药", "cost": {"wood": 10}, "tea_cost": 1,
				"great_tag": "妙识百草", "good_tag": "初通药性",
				"great_line": "一眼认出山艾陈皮配伍，真聪慧！",
				"good_line": "闻香辨燥湿，认几味止血草没错。",
				"great_reward": {"dust": 1, "amber": 1}, "good_reward": {"dust": 1},
			}
		"shrine_kaede":
			return {
				"label": "习净坛礼", "cost": {"wood": 10}, "tea_cost": 1,
				"great_tag": "清心合鸣", "good_tag": "执铃端正",
				"great_line": "铃音清越，阁前绘马随风轻和。",
				"good_line": "心静则手稳，拂尘亦是修心。",
				"great_reward": {"dust": 2, "gold": 12}, "good_reward": {"dust": 1},
			}
	var entry := npc_of(id)
	var grp := String(entry.get("group", "町民"))
	var arch := String(entry.get("archetype", "man"))
	if grp == "灵伴" or arch in ["pet_cat", "pet_dog"]:
		return {
			"label": "驯宠习艺", "cost": {"hide": 1}, "tea_cost": 1,
			"great_tag": "默契十足", "good_tag": "灵巧听令",
			"great_line": "翻滚接住暗号，叼回意外好礼！",
			"good_line": "竖耳听懂手势，围着你欢快转圈。",
			"great_reward": {"amber": 1, "wood": 18}, "good_reward": {"wood": 16},
		}
	if grp == "匠师":
		return {
			"label": "请教匠艺", "cost": {"wood": 12}, "tea_cost": 1,
			"great_tag": "匠心独运", "good_tag": "手艺精进",
			"great_line": "好眼力！诀窍传你，边料一并带走。",
			"good_line": "熟能生巧，慢慢琢磨自出细活。",
			"great_reward": {"iron": 1, "gold": 20}, "good_reward": {"gold": 22},
		}
	if grp == "长者":
		return {
			"label": "求教古策", "cost": {"wood": 10}, "tea_cost": 1,
			"great_tag": "豁然开朗", "good_tag": "获益匪浅",
			"great_line": "孺子可教！领此章法事半功倍。",
			"good_line": "温故知新，旧人经验少走弯路。",
			"great_reward": {"ash": 1, "gold": 16}, "good_reward": {"gold": 20},
		}
	if arch == "child":
		return {
			"label": "学折手工", "cost": {"wood": 8}, "tea_cost": 1,
			"great_tag": "巧手生花", "good_tag": "童趣盎然",
			"great_line": "团长折得真巧，亮石子当拜师礼！",
			"good_line": "角对角压平就好，摆廊下真好看！",
			"great_reward": {"amber": 1, "gold": 12}, "good_reward": {"gold": 18},
		}
	return {
		"label": "请教营务", "cost": {"wood": 10}, "tea_cost": 1,
		"great_tag": "条理分明", "good_tag": "得心应手",
		"great_line": "一点就通！顺手理出几笔余材。",
		"good_line": "营务重在细水长流，搭手便轻松。",
		"great_reward": {"wood": 22, "gold": 14}, "good_reward": {"gold": 20},
	}


static func roll_lesson_outcome(id: String, current_day: int, prior_count: int) -> Dictionary:
	var spec := lesson_spec_of(id)
	var h := absi(id.hash() + current_day * 71 + prior_count * 19) % 10
	var is_great := h < 4
	return {
		"great": is_great,
		"bond": LESSON_BOND_GREAT if is_great else LESSON_BOND_BASE,
		"tag": String(spec.get("great_tag" if is_great else "good_tag", "有所进益")),
		"line": String(spec.get("great_line" if is_great else "good_line", "今日请教颇有所得。")),
		"reward": (spec.get("great_reward" if is_great else "good_reward", {"gold": 18}) as Dictionary).duplicate(true),
	}


static func rumor_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	var grp := String(entry.get("group", "町民"))
	var arch := String(entry.get("archetype", "man"))
	var lbl := "打听风声"
	if grp == "灵伴" or arch in ["pet_cat", "pet_dog"]:
		lbl = "嗅探寻踪"
	elif arch == "child":
		lbl = "打听趣闻"
	return {
		"label": lbl,
		"cost": {"gold": RUMOR_GOLD_COST},
		"tea_cost": 0,
	}


static func generate_rumor_line(state: Dictionary, camp_level: int, current_day: int, speaker_id: String, _env := {}) -> Dictionary:
	var day_n := maxi(1, current_day)
	# 1. Reveal an unfulfilled Daily Wish holder!
	for wid in daily_wish_ids(day_n, camp_level):
		if wid == speaker_id:
			continue
		var wrow := entry_row(state, wid)
		if int(wrow.get("gift_day", 0)) != day_n:
			var wnpc := npc_of(wid)
			if not wnpc.is_empty():
				return {
					"tag": "心愿风声",
					"line": "听说%s今日正念着「%s」。" % [String(wnpc.name), String(wnpc.get("gift_name", "心意礼"))],
				}
	# 2. Reveal an unfulfilled Daily Favor holder!
	for fid in daily_favor_ids(day_n, camp_level):
		if fid == speaker_id:
			continue
		var frow := entry_row(state, fid)
		if int(frow.get("favor_day", 0)) != day_n:
			var fnpc := npc_of(fid)
			var fspec := favor_spec_of(fid)
			if not fnpc.is_empty() and not fspec.is_empty():
				return {
					"tag": "托付风声",
					"line": "%s今日托办「%s」，回礼颇丰。" % [String(fnpc.name), String(fspec.get("label", "小托付"))],
				}
	# 3. Reveal next upcoming Camp Unlock Tier!
	for t in UNLOCK_TIERS:
		if int(t) > camp_level:
			var newcomers := tier_unlocked_npcs(int(t))
			var sample_name := String(newcomers[0].name) if not newcomers.is_empty() else "远客"
			return {
				"tag": "远客风声",
				"line": "营火升至 Lv.%d，%s等新邻便会来投。" % [int(t), sample_name],
			}
	# 4. Rich atmospheric fallback rumor
	var pool := [
		"雨霁见虹与望月夜，檐下常现奇缘。",
		"多结「知交」，全营柴米钱粮更兴旺。",
		"深夜唯有更夫与夜行侠客守灯。",
		"各时辰逛逛库房道场，常遇熟人搭手。",
	]
	return {
		"tag": "町街风声",
		"line": String(pool[posmod(absi(speaker_id.hash() + day_n * 11), pool.size())]),
	}


## Curates 2-3 rich extra verbs tailored to the NPC so menus stay rich yet uncluttered (max 5-6 total artifacts).
static func curated_extra_verbs(id: String, has_favor: bool, has_moment: bool, max_extras := 2, bond_level := 5) -> Array[String]:
	var out: Array[String] = []
	if has_moment and out.size() < max_extras:
		out.append("moment")
	if has_favor and out.size() < max_extras:
		out.append("favor")
	var entry := npc_of(id)
	var grp := String(entry.get("group", "町民"))
	var order: Array[String]
	match grp:
		"匠师", "灵伴":
			order = ["lesson", "toast", "rumor"]
		"长者":
			order = ["rumor", "toast", "lesson"]
		_:
			order = ["toast", "rumor", "lesson"]
	for v in order:
		if out.size() >= max_extras:
			break
		if not out.has(v) and is_verb_unlocked(v, bond_level):
			out.append(v)
	return out


static func _snap_resource_amount(snap: Dictionary, res_key: String) -> int:
	if res_key == "gold":
		return int(snap.get("gold", 0))
	if res_key == "wood":
		return int(snap.get("wood", 0))
	var mats: Dictionary = snap.get("materials", {})
	for mrow in snap.get("material_rows", []):
		if mrow is Dictionary and String(mrow.get("id", "")) == res_key:
			return int(mrow.get("amount", 0))
	return int(mats.get(res_key, 0))


## Single source of truth for minimalist Cost Chip hover slips: returns ONLY [{kind, amount, affordable}].
## Returns empty Array for 0-cost or already-completed actions so zero unnecessary tooltip is ever shown!
static func action_cost_items(id: String, verb: String, snap: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var tea_rem := int(npcs_data.get("tea_spirit_remaining", TEA_SPIRIT_MAX))
	var by_id: Dictionary = npcs_data.get("by_id", {})
	var info: Dictionary = by_id.get(id, {})
	var entry := npc_of(id)
	match verb:
		"codex", "keepsake":
			return out
		"wake":
			out.append({"kind": "bond", "amount": WAKE_BOND_PENALTY, "affordable": false})
			return out
		"tea_party":
			if bool(npcs_data.get("tea_party_done", false)):
				return out
			var tp_wood := int(npcs_data.get("tea_party_cost", TEA_PARTY_WOOD_COST))
			out.append({"kind": "tea", "amount": TEA_PARTY_SPIRIT_COST, "affordable": tea_rem >= TEA_PARTY_SPIRIT_COST})
			out.append({"kind": "wood", "amount": tp_wood, "affordable": _snap_resource_amount(snap, "wood") >= tp_wood})
			return out
		"greet":
			if bool(info.get("greeted_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"venue":
			if bool(info.get("venue_done_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"play":
			if bool(info.get("played_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"moment":
			if bool(info.get("moment_done_today", false)):
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"gift":
			if bool(info.get("gifted_today", false)):
				return out
			var gcost: Dictionary = info.get("gift_cost", entry.get("gift_cost", {}))
			for k in gcost:
				var amt := int(gcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"favor":
			if bool(info.get("favor_done_today", false)):
				return out
			var fcost: Dictionary = info.get("favor_cost", favor_spec_of(id).get("cost", {}))
			for k in fcost:
				var amt := int(fcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"toast":
			if bool(info.get("toasted_today", false)) or not is_verb_unlocked("toast", int(info.get("bond_level", 0))):
				return out
			var tspec := toast_spec_of(id)
			out.append({"kind": "tea", "amount": int(tspec.get("tea_cost", 1)), "affordable": tea_rem >= int(tspec.get("tea_cost", 1))})
			var tcost: Dictionary = tspec.get("cost", {})
			for k in tcost:
				var amt := int(tcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"lesson":
			if bool(info.get("lesson_done_today", false)) or not is_verb_unlocked("lesson", int(info.get("bond_level", 0))):
				return out
			var lspec := lesson_spec_of(id)
			out.append({"kind": "tea", "amount": int(lspec.get("tea_cost", 1)), "affordable": tea_rem >= int(lspec.get("tea_cost", 1))})
			var lcost: Dictionary = lspec.get("cost", {})
			for k in lcost:
				var amt := int(lcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"rumor":
			if bool(info.get("rumor_done_today", false)) or int(npcs_data.get("rumors_remaining", RUMOR_DAILY_CAP)) <= 0:
				return out
			var rspec := rumor_spec_of(id)
			var rcost: Dictionary = rspec.get("cost", {})
			for k in rcost:
				var amt := int(rcost[k])
				if amt > 0:
					out.append({"kind": String(k), "amount": amt, "affordable": _snap_resource_amount(snap, String(k)) >= amt})
			return out
		"charm":
			if bool(npcs_data.get("charm_claimed_today", false)) or int(info.get("bond_level", 0)) < CHARM_BOND_LEVEL:
				return out
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
		"dilemma":
			out.append({"kind": "tea", "amount": 1, "affordable": tea_rem >= 1})
			return out
	return out


static func _format_reward_brief(reward: Dictionary) -> String:
	var parts: Array[String] = []
	for key in Glossary.RESOURCE_ORDER:
		var k := String(key)
		var amt := int(reward.get(k, 0))
		if amt <= 0:
			continue
		if k == "gold":
			parts.append("金币 +%d" % amt)
		elif k == "wood":
			parts.append("木材 +%d" % amt)
		else:
			parts.append("%s ×%d" % [Glossary.resource_name(k), amt])
	return "、".join(parts)


## 通俗易懂的邻里互动按钮短称与悬停说明（供小茶托、茶案与围炉共用，零视图依赖）。
static func action_plain_ui(id: String, verb: String, snap: Dictionary, venue_id := "veranda", env := {}) -> Dictionary:
	var npcs_data: Dictionary = snap.get("camp_npcs", {})
	var info: Dictionary = (npcs_data.get("by_id", {}) as Dictionary).get(id, {})
	var entry := npc_of(id)
	var arch := String(entry.get("archetype", "man"))
	var grp := String(entry.get("group", "町民"))
	var is_pet := (grp == "灵伴" or arch in ["pet_cat", "pet_dog"])
	match verb:
		"greet":
			if bool(info.get("greeted_today", false)):
				return {"caption": "再聊聊", "detail": "免费闲聊（今日已加过情谊）"}
			return {"caption": "打招呼", "detail": "聊天问好 · 情谊 +%d" % GREET_BOND}
		"venue":
			if bool(info.get("venue_done_today", false)):
				return {"caption": "再聊聊", "detail": "免费闲聊（今日已加过情谊）"}
			var vspec := venue_interaction_spec(id, venue_id)
			var vb := int(vspec.get("bond", VENUE_BOND))
			var vrew := _format_reward_brief(vspec.get("reward", {}))
			var d := ("聊天互动 · 情谊 +%d，得 %s" % [vb, vrew]) if not vrew.is_empty() else ("聊天问好 · 情谊 +%d" % vb)
			return {"caption": "打招呼", "detail": d}
		"play":
			var pspec := play_spec_of(id)
			var pname := String(info.get("play_label", pspec.get("label", "小游戏")))
			if bool(info.get("played_today", false)):
				return {"caption": "今日已玩", "detail": "今日已玩过，明日再来"}
			return {
				"caption": "逗逗它" if is_pet else "玩一局",
				"detail": "%s · 情谊 +%d~%d 与小礼" % [pname, PLAY_BOND_BASE, PLAY_BOND_GREAT],
			}
		"gift":
			if bool(info.get("gifted_today", false)):
				return {"caption": "今日已赠", "detail": "今日已送过日常礼，明日再来"}
			var gname := String(entry.get("gift_name", "心意礼"))
			var wish_p := bool(info.get("wish_pending", false))
			if wish_p:
				return {
					"caption": "心愿送礼",
					"detail": "送今日心愿「%s」 · 情谊翻倍 +%d" % [gname, GIFT_BOND * 2],
				}
			return {
				"caption": "送礼",
				"detail": "送出「%s」 · 情谊 +%d" % [gname, GIFT_BOND],
			}
		"bag_gift":
			return {"caption": "送礼盒", "detail": "送行囊里的礼盒 · 立刻加情谊，不占每日次数"}
		"favor":
			var fspec := favor_spec_of(id)
			var fname := String(info.get("favor_label", fspec.get("label", "小委托")))
			if bool(info.get("favor_done_today", false)):
				return {"caption": "今日已帮", "detail": "今日委托已完成"}
			var frew := _format_reward_brief(fspec.get("reward", {}))
			var fdet := ("帮「%s」 · 情谊 +%d，得 %s" % [fname, FAVOR_BOND, frew]) if not frew.is_empty() else ("帮「%s」 · 情谊 +%d" % [fname, FAVOR_BOND])
			return {"caption": "帮个忙", "detail": fdet}
		"moment":
			var moment := active_moment_for(id, env)
			var mlabel := String(moment.get("label", "共赏"))
			if bool(info.get("moment_done_today", false)):
				return {"caption": "今日已赏", "detail": "今日已共赏过"}
			return {"caption": mlabel, "detail": "趁今日天时一起互动 · 情谊 +%d 与小礼" % MOMENT_BOND}
		"toast":
			if bool(info.get("toasted_today", false)):
				return {"caption": "今日已喂" if is_pet else "今日已喝", "detail": "今日已小聚过，明日再来"}
			var cap := "喂零食" if is_pet else ("请喝甜茶" if arch == "child" else ("请喝茶" if grp == "长者" else "请喝一杯"))
			return {
				"caption": cap,
				"detail": "一起小聚 · 情谊 +%d~%d 与材料回礼" % [TOAST_BOND_BASE, TOAST_BOND_GREAT],
			}
		"lesson":
			var lspec := lesson_spec_of(id)
			var lname := String(info.get("lesson_label", lspec.get("label", "请教技艺")))
			if bool(info.get("lesson_done_today", false)):
				return {"caption": "今日已学", "detail": "今日已请教过，明日再来"}
			return {
				"caption": "请教",
				"detail": "%s · 情谊 +%d~%d 与材料回礼" % [lname, LESSON_BOND_BASE, LESSON_BOND_GREAT],
			}
		"rumor":
			var rem := int(npcs_data.get("rumors_remaining", RUMOR_DAILY_CAP))
			if bool(info.get("rumor_done_today", false)) or rem <= 0:
				return {"caption": "今日已问", "detail": "今日已打听过消息"}
			return {
				"caption": "打听消息",
				"detail": "打听今日谁有心愿或委托（今余 %d 次）" % rem,
			}
		"charm":
			var cspec := charm_spec_of(id)
			var csum := String(cspec.get("summary", "今日远征与营地增益"))
			return {"caption": "领护身符", "detail": "今日加成：%s" % csum}
		"keepsake":
			var ks := Keepsakes.keepsake_of_npc(id)
			var kname := String(ks.get("name", "挚友信物"))
			return {"caption": "领信物", "detail": "满级免费领专属信物「%s」" % kname}
		"wake":
			return {"caption": "叫醒", "detail": "吵醒可继续互动，但会扣 %d 点情谊" % WAKE_BOND_PENALTY}
		"codex":
			return {"caption": "看档案", "detail": "打开图鉴看传记、喜好与信物"}
		"tea_party":
			if bool(npcs_data.get("tea_party_done", false)):
				return {"caption": "今日已聚", "detail": "今日已围炉聚过，明日再来"}
			return {"caption": "围炉煮茶", "detail": "邀全营邻里喝茶，全员一起加情谊"}
	return {"caption": "", "detail": ""}


static func close_friend_count(state: Dictionary) -> int:
	var count := 0
	for id in all_ids():
		if bond_level_for(int(entry_row(state, id).get("bond", 0))) >= 3:
			count += 1
	return count


## 4-Faction Differentiated Passive Warmth (Lv.3+ 知交 by group: 町民/匠师/长者/灵伴).
static func faction_blessings(state: Dictionary) -> Dictionary:
	var counts := {"町民": 0, "匠师": 0, "长者": 0, "灵伴": 0}
	for entry in NPCS:
		var id := String(entry.id)
		if bond_level_for(int(entry_row(state, id).get("bond", 0))) >= 3:
			var grp := String(entry.get("group", "町民"))
			counts[grp] = int(counts.get(grp, 0)) + 1
	var town_n := int(counts["町民"])
	var craft_n := int(counts["匠师"])
	var elder_n := int(counts["长者"])
	var pet_n := int(counts["灵伴"])
	return {
		"counts": counts,
		"gold_wood_bonus": minf(0.16, float(town_n) * 0.02),
		"mat_bonus": minf(0.18, float(craft_n) * 0.03),
		"forge_discount": minf(0.12, float(craft_n) * 0.02),
		"metal_bonus": minf(0.16, float(elder_n) * 0.04),
		"expedition_gold_bonus": minf(0.12, float(elder_n) * 0.03),
		"scavenge_chance": minf(0.40, float(pet_n) * 0.20),
	}


## Pure-positive camp warmth blessing (preserves legacy callers while reflecting 4-faction warmth).
static func bond_blessing_bonus(state: Dictionary) -> float:
	var fb := faction_blessings(state)
	var base := minf(BOND_BLESSING_CAP, float(close_friend_count(state)) * BOND_BLESSING_PER_FRIEND)
	return maxf(float(fb.get("gold_wood_bonus", 0.0)), base * 0.5)


static func bond_blessing_mult(state: Dictionary) -> float:
	return 1.0 + bond_blessing_bonus(state)


static func social_pair_of(pair_id: String) -> Dictionary:
	for pair in Ext.SOCIAL_PAIRS:
		if String(pair.id) == pair_id:
			return pair
	return {}


static func is_known_pair(pair_id: String) -> bool:
	return not social_pair_of(pair_id).is_empty()


static func pairs_for_npc(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		if String(pair.a) == id or String(pair.b) == id:
			out.append(pair)
	return out


static func seen_pairs_for_npc(state: Dictionary, id: String) -> Array[Dictionary]:
	var block := ensure_state(state)
	var seen: Array = block.get("seen_pairs", [])
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		var pid := String(pair.id)
		if seen.has(pid) and (String(pair.a) == id or String(pair.b) == id):
			out.append(pair)
	return out


static func dilemmas_done_today(state: Dictionary, current_day: int) -> Array[String]:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	if int(block.get("dilemma_day", 1)) != day_n:
		return []
	var out: Array[String] = []
	for pid in block.get("dilemmas_done", []):
		out.append(String(pid))
	return out


static func dilemmas_remaining(state: Dictionary, current_day: int) -> int:
	return maxi(0, dilemma_daily_cap(state) - dilemmas_done_today(state, current_day).size())


## Returns all social pairs currently awake together inside `venue_id` (for silent ambient banter).
static func ambient_pairs_in_venue(venue_id: String, camp_level: int, env := {}, daylight := Vector3.ZERO) -> Array[Dictionary]:
	var cast := venue_cast(venue_id, camp_level, env, daylight, 8)
	var awake_ids := {}
	for row in cast:
		if not bool(row.get("sleeping", false)):
			awake_ids[String(row.id)] = true
	var out: Array[Dictionary] = []
	for pair in Ext.SOCIAL_PAIRS:
		if awake_ids.has(String(pair.a)) and awake_ids.has(String(pair.b)):
			out.append(pair)
	return out


## Returns unresolved social dilemmas currently available in `venue_id` (respects daily cap).
static func active_dilemmas_in_venue(state: Dictionary, venue_id: String, camp_level: int, current_day: int, env := {}, daylight := Vector3.ZERO) -> Array[Dictionary]:
	var done := dilemmas_done_today(state, current_day)
	if done.size() >= dilemma_daily_cap(state):
		return []
	var out: Array[Dictionary] = []
	for pair in ambient_pairs_in_venue(venue_id, camp_level, env, daylight):
		if not done.has(String(pair.id)):
			out.append(pair)
	return out


static func charm_spec_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	if entry.is_empty():
		return {}
	var grp := String(entry.get("group", "町民"))
	var base: Dictionary = (Ext.CHARM_PROFILES.get(grp, Ext.CHARM_PROFILES["町民"]) as Dictionary).duplicate(true)
	base["npc_id"] = id
	base["npc_name"] = String(entry.name)
	base["group"] = grp
	base["palette_main"] = String(entry.get("tunic", base.get("palette_main", "b53e2e")))
	base["palette_trim"] = String(entry.get("accent", base.get("palette_trim", "f4d47c")))
	return base


static func active_charm(state: Dictionary, current_day: int) -> Dictionary:
	var block := ensure_state(state)
	var day_n := maxi(1, current_day)
	var cid := String(block.get("charm_npc_id", ""))
	if int(block.get("charm_day", 0)) != day_n or cid.is_empty() or not is_known(cid):
		return {"active": false}
	var spec := charm_spec_of(cid)
	spec["active"] = true
	return spec


static func tea_party_count(state: Dictionary) -> int:
	return int(ensure_state(state).get("tea_parties", 0))


static func favors_completed_count(state: Dictionary) -> int:
	return int(ensure_state(state).get("favors_done", 0))


## Deterministic per-camp-day wish selection (1-2 unlocked neighbors, zero save RNG drift).
static func daily_wish_ids(current_day: int, camp_level: int) -> Array[String]:
	var pool: Array[String] = []
	for entry in NPCS:
		if camp_level >= int(entry.get("unlock_camp", 1)):
			pool.append(String(entry.id))
	if pool.is_empty():
		return []
	var day_n := maxi(1, current_day)
	var out: Array[String] = []
	# 公平轮转：步长与池大小互质，保证每位已解锁邻里都会轮到「今日心愿」（旧公式 day*3 在 36 人池中只覆盖 12 人）。
	var n := pool.size()
	var stride := 1
	for s in [7, 5, 11, 13, 17, 19, 23]:
		if n > int(s) and _gcd(int(s), n) == 1:
			stride = int(s)
			break
	var first_idx := posmod((day_n - 1) * stride, n)
	out.append(pool[first_idx])
	if n >= 4:
		var second_idx := posmod(first_idx + n / 2, n)
		if second_idx == first_idx:
			second_idx = posmod(first_idx + 1, n)
		out.append(pool[second_idx])
	return out


static func _gcd(a: int, b: int) -> int:
	var x := absi(a)
	var y := absi(b)
	while y != 0:
		var t := x % y
		x = y
		y = t
	return x


static func has_daily_wish(id: String, current_day: int, camp_level: int) -> bool:
	return daily_wish_ids(current_day, camp_level).has(id)


## 个人天时共赏表：核心 14 人写在 BASE_NPCS.moments，扩建 22 人集中维护于 Ext.EXTRA_MOMENTS。
static func personal_moments_of(id: String) -> Dictionary:
	var entry := npc_of(id)
	var own: Dictionary = entry.get("moments", {})
	if not own.is_empty():
		return own
	return Ext.EXTRA_MOMENTS.get(id, {})


## Resolves whether a special festival, weather, or phenomenon shared moment is currently available for this NPC.
static func active_moment_for(id: String, env := {}) -> Dictionary:
	var entry := npc_of(id)
	if entry.is_empty():
		return {}
	# 1. Bespoke 12 Festivals & Special Events (every festival gets its own painted Ema, dialogue & reward!)
	var occ := String(env.get("occasion", ""))
	if not occ.is_empty() and Ext.FESTIVAL_MOMENTS.has(occ):
		var fspec: Dictionary = Ext.FESTIVAL_MOMENTS[occ]
		var grp := String(entry.get("group", "町民"))
		var lines: Dictionary = fspec.get("lines", {})
		return {
			"key": "occasion:" + occ,
			"label": String(fspec.get("label", "共庆佳节")),
			"line": String(lines.get(grp, "佳节良辰，愿旅团常安！")),
			"ema_variant": String(fspec.get("ema_variant", occ)),
			"reward": (fspec.get("reward", {"gold": 20}) as Dictionary).duplicate(true),
		}
	var moments: Dictionary = personal_moments_of(id)
	# 2. Sky phenomena (rainbow, blood_moon, fireflies, meteors, full_moon)
	var phenom := String(env.get("phenomenon", ""))
	if not phenom.is_empty():
		if moments.has(phenom):
			var m: Dictionary = moments[phenom]
			return {"key": phenom, "label": String(m.get("label", "共赏天时")), "line": String(m.get("line", "")), "ema_variant": phenom}
		match phenom:
			"rainbow":
				return {"key": "rainbow", "label": "同赏长虹", "line": "雨霁见长虹，今日必有好运！", "ema_variant": "rainbow"}
			"fireflies":
				return {"key": "fireflies", "label": "夏夜赏萤", "line": "流萤漫过屋檐，夏夜格外温柔。", "ema_variant": "fireflies"}
			"full_moon":
				return {"key": "full_moon", "label": "共赏清辉", "line": "十五明月当空，不妨驻足共赏。", "ema_variant": "full_moon"}
			"blood_moon":
				return {"key": "blood_moon", "label": "同观赤月", "line": "赤月罕见奇观，大伙守望相助。", "ema_variant": "blood_moon"}
			"meteors":
				return {"key": "meteors", "label": "流星许愿", "line": "流星划过夜空，许个平安愿！", "ema_variant": "meteors"}
	# 3. Granular Weather Moments (sunshower, hoarfrost, sleet, thunderstorm, dense_fog, hail, hurricane, snow, rain, summer_sun)
	var wkey := String(env.get("weather_key", ""))
	if not wkey.is_empty() and Ext.WEATHER_MOMENTS.has(wkey):
		var wm: Dictionary = Ext.WEATHER_MOMENTS[wkey]
		return {
			"key": "weather:" + wkey,
			"label": String(wm.get("label", "共赏天时")),
			"line": String(wm.get("line", "")),
			"ema_variant": String(wm.get("ema_variant", "rain")),
			"reward": (wm.get("reward", {"gold": 16}) as Dictionary).duplicate(true),
		}
	var wmode := String(env.get("weather_mode", "clear"))
	if wmode in ["rain", "moderate_rain", "severe", "lightning"] and moments.has("rain"):
		var m: Dictionary = moments["rain"]
		return {"key": "rain", "label": String(m.get("label", "听雨小叙")), "line": String(m.get("line", "")), "ema_variant": "rain"}
	if wmode == "fog" and moments.has("fog"):
		var m: Dictionary = moments["fog"]
		return {"key": "fog", "label": String(m.get("label", "雾晨同游")), "line": String(m.get("line", "")), "ema_variant": "fog"}
	if wmode == "light_snow" and moments.has("light_snow"):
		var m: Dictionary = moments["light_snow"]
		return {"key": "light_snow", "label": String(m.get("label", "雪中同乐")), "line": String(m.get("line", "")), "ema_variant": "light_snow"}
	if bool(env.get("summer_sun", false)) and moments.has("summer_sun"):
		var m: Dictionary = moments["summer_sun"]
		return {"key": "summer_sun", "label": String(m.get("label", "檐阴小憩")), "line": String(m.get("line", "")), "ema_variant": "summer_sun"}
	return {}


static func moment_reward_for(id: String, moment_tag: String) -> Dictionary:
	if moment_tag.begins_with("occasion:"):
		var occ := moment_tag.trim_prefix("occasion:")
		if Ext.FESTIVAL_MOMENTS.has(occ):
			return (Ext.FESTIVAL_MOMENTS[occ].get("reward", {"gold": 20}) as Dictionary).duplicate(true)
	elif moment_tag.begins_with("weather:"):
		var wk := moment_tag.trim_prefix("weather:")
		if Ext.WEATHER_MOMENTS.has(wk):
			return (Ext.WEATHER_MOMENTS[wk].get("reward", {"gold": 16}) as Dictionary).duplicate(true)
	var entry := npc_of(id)
	return (entry.get("moment_reward", {"gold": 14}) as Dictionary).duplicate(true)


static func met_count(state: Dictionary) -> int:
	var block := ensure_state(state)
	var count := 0
	for id in all_ids():
		if bool(block.entries.get(id, {}).get("met", false)):
			count += 1
	return count


static func total_interactions(state: Dictionary) -> int:
	var block := ensure_state(state)
	var total := 0
	for id in all_ids():
		var row: Dictionary = block.entries.get(id, {})
		total += int(row.get("talks", 0)) + int(row.get("gifts", 0)) + int(row.get("stories", 0))
	return total


static func max_bond_level(state: Dictionary) -> int:
	var best := 0
	for id in all_ids():
		var pts := int(entry_row(state, id).get("bond", 0))
		best = maxi(best, bond_level_for(pts))
	return best


static func pets_bond_reached(state: Dictionary, min_level: int) -> bool:
	var cat_lvl := bond_level_for(int(entry_row(state, "pet_mikan").get("bond", 0)))
	var dog_lvl := bond_level_for(int(entry_row(state, "pet_kohaku").get("bond", 0)))
	return cat_lvl >= min_level and dog_lvl >= min_level


static func cost_label(cost: Dictionary) -> String:
	var names := {
		"gold": "金币",
		"wood": "木材",
		"iron": "铁锭",
		"hide": "兽皮",
		"dust": "星尘",
		"ash": "灵灰",
		"amber": "琥珀",
	}
	var parts: Array[String] = []
	for key in cost:
		var amt := int(cost[key])
		if amt > 0:
			parts.append("%s ×%d" % [String(names.get(key, key)), amt])
	return "、".join(parts)


static func short_cost_label(cost: Dictionary) -> String:
	var names := {
		"gold": "金",
		"wood": "木",
		"iron": "铁",
		"hide": "皮",
		"dust": "尘",
		"ash": "灰",
		"amber": "琥珀",
	}
	var parts: Array[String] = []
	for key in cost:
		var amt := int(cost[key])
		if amt > 0:
			parts.append("%d%s" % [amt, String(names.get(key, key))])
	return "/".join(parts)


## 情境对白择句。bond_level < 0 时保持旧版纯情境行为（兼容旧调用）；
## bond_level >= 0 时启用情谊三档语气、营中大事贺词与复聊轻逗轮换（按营历日 / 互动序号确定性择句，零存档随机漂移）。
static func contextual_line(id: String, env := {}, verb := "greet", story_index := 0, bond_level := -1, day := 0, news_kind := "") -> String:
	var entry := npc_of(id)
	if entry.is_empty():
		return ""
	if verb == "wish_gift":
		return String(entry.get("wish_reply", entry.get("gift_reply", "正合心意，多谢！")))
	if verb == "gift":
		return String(entry.get("gift_reply", "多谢你的心意！"))
	if verb == "favor":
		var fspec := favor_spec_of(id)
		if not fspec.is_empty():
			return String(fspec.get("reply", "帮了大忙，多谢团长！"))
	if verb == "moment":
		var m := active_moment_for(id, env)
		if not m.is_empty() and not String(m.get("line", "")).is_empty():
			return String(m.line)
	if verb == "repeat":
		var g_rep: Dictionary = entry.get("greetings", {})
		if bond_level >= 0:
			var pool: Array[String] = []
			if g_rep.has("repeat"):
				pool.append(String(g_rep["repeat"]))
			pool.append_array(Lines.poke_lines(id))
			if not pool.is_empty():
				return pool[posmod(story_index, pool.size())]
		if g_rep.has("repeat"):
			return String(g_rep["repeat"])
	var greetings: Dictionary = entry.get("greetings", {})
	if bond_level >= 0 and verb == "greet" and Lines.is_valid_news(news_kind):
		var nl := Lines.news_line(news_kind, String(entry.get("group", "町民")))
		if not nl.is_empty():
			return nl
	var phenom := String(env.get("phenomenon", ""))
	if not phenom.is_empty() and greetings.has(phenom):
		return String(greetings[phenom])
	var phase := String(env.get("phase", "day"))
	if phase == "late_night" and greetings.has("late_night"):
		return String(greetings["late_night"])
	var mode := String(env.get("weather_mode", "clear"))
	if mode in ["rain", "moderate_rain", "severe", "lightning"] and greetings.has("rain"):
		return String(greetings["rain"])
	if mode == "light_snow" and greetings.has("snow"):
		return String(greetings["snow"])
	if mode == "fog" and greetings.has("fog"):
		return String(greetings["fog"])
	if bool(env.get("summer_sun", false)) and greetings.has("summer_sun"):
		return String(greetings["summer_sun"])
	var plain := String(greetings.get("evening", "")) if (phase == "evening" and greetings.has("evening")) else String(greetings.get("clear", "今日营地安好。"))
	if bond_level >= 0:
		var tl := Lines.tier_line(id, bond_level)
		# 平常天时：按营历日交替「情谊专属问候 / 应时问候」，挚友档更常说体己话。
		var tier_bias := 2 if Lines.tier_of(bond_level) == Lines.TIER_FRIEND else 1
		if not tl.is_empty() and posmod(day + absi(id.hash()) % 5, tier_bias + 1) < tier_bias:
			return tl
	return plain


## 视图层统一反馈择句：优先模型回传的 custom_line，否则按回传的情谊等级 / 营历日 / 序号 / 大事标记择句。
static func feedback_line(result: Dictionary, env := {}) -> String:
	var custom := String(result.get("custom_line", ""))
	if not custom.is_empty():
		return custom
	return contextual_line(
		String(result.get("npc_id", "")),
		env,
		String(result.get("verb", "greet")),
		int(result.get("line_index", 0)),
		int(result.get("bond_level", -1)),
		int(result.get("line_day", 0)),
		String(result.get("news_kind", ""))
	)


static func snapshot(state: Dictionary, camp_level: int, current_day: int, env := {}) -> Dictionary:
	# Read-only projection: normalize on a detached npc_bonds copy so snapshot() never mutates live state.
	var raw_bonds: Variant = state.get("npc_bonds", null)
	var read_state := {"npc_bonds": (raw_bonds as Dictionary).duplicate(true) if raw_bonds is Dictionary else default_state()}
	var block := ensure_state(read_state)
	var day_n := maxi(1, current_day)
	var used_today := int(block.get("daily_tokens_used", 0)) if int(block.get("daily_tokens_day", 1)) == day_n else 0
	var tea_max := tea_spirit_max(read_state)
	var tea_used := tea_spirit_used_today(read_state, day_n)
	var tea_rem := maxi(0, tea_max - tea_used)
	var rumor_cap := rumor_daily_cap(read_state)
	var rumor_used := rumors_used_today(read_state, day_n)
	var rumor_rem := maxi(0, rumor_cap - rumor_used)
	var dil_cap := dilemma_daily_cap(read_state)
	var tp_wood := tea_party_wood_cost(read_state)
	var ks_bonuses := Keepsakes.total_bonuses(read_state)
	var ks_owned := Keepsakes.owned_ids(read_state)
	var ks_equipped := Keepsakes.equipped_ids(read_state)
	var wishes := daily_wish_ids(day_n, camp_level)
	var favors := daily_favor_ids(day_n, camp_level)
	var tea_party_done := int(block.get("tea_party_day", 0)) == day_n
	var items: Array = []
	var by_id := {}
	var has_attention := not tea_party_done
	for entry in NPCS:
		var id := String(entry.id)
		var row := entry_row(read_state, id)
		var pts := int(row.get("bond", 0))
		var lvl := bond_level_for(pts)
		var unlocked := camp_level >= int(entry.unlock_camp)
		var cur_floor := int(BOND_THRESHOLDS[lvl])
		var nxt := next_threshold(lvl)
		var greeted_today := int(row.get("greet_day", 0)) == day_n
		var gifted_today := int(row.get("gift_day", 0)) == day_n
		var moment_done_today := int(row.get("moment_day", 0)) == day_n
		var played_today := int(row.get("play_day", 0)) == day_n
		var favor_done_today := int(row.get("favor_day", 0)) == day_n
		var venue_done_today := int(row.get("venue_day", 0)) == day_n
		var toasted_today := int(row.get("toast_day", 0)) == day_n
		var lesson_done_today := int(row.get("lesson_day", 0)) == day_n
		var rumor_done_today := int(row.get("rumor_day", 0)) == day_n
		var cur_sched := current_schedule_for(id, env)
		var has_wish := unlocked and wishes.has(id)
		var wish_pending := has_wish and not gifted_today
		var has_favor := unlocked and favors.has(id)
		var favor_pending := has_favor and not favor_done_today
		var fspec := favor_spec_of(id)
		var pspec := play_spec_of(id)
		var tspec := toast_spec_of(id)
		var lspec := lesson_spec_of(id)
		var rspec := rumor_spec_of(id)
		var ks := Keepsakes.keepsake_of_npc(id)
		var ks_id := String(ks.get("id", ""))
		var ks_claimed := not ks_id.is_empty() and ks_owned.has(ks_id)
		var ks_claimable := unlocked and not ks_id.is_empty() and lvl >= Keepsakes.REQUIRED_BOND_LEVEL and not ks_claimed
		var moment_info := active_moment_for(id, env) if unlocked else {}
		var moment_pending := not moment_info.is_empty() and not moment_done_today
		if unlocked and (not bool(row.get("met", false)) or wish_pending or favor_pending or moment_pending or ks_claimable):
			has_attention = true
		var fcost: Dictionary = (fspec.get("cost", {}) as Dictionary).duplicate(true)
		var frew: Dictionary = (fspec.get("reward", {}) as Dictionary).duplicate(true)
		var data := {
			"id": id,
			"name": String(entry.name),
			"title": String(entry.title),
			"group": String(entry.group),
			"facility": String(entry.facility),
			"facility_label": String(entry.facility_label),
			"archetype": String(entry.archetype),
			"garment": String(entry.garment),
			"tunic": String(entry.tunic),
			"accent": String(entry.accent),
			"hat": String(entry.hat),
			"habitat": String(entry.habitat),
			"unlock_camp": int(entry.unlock_camp),
			"unlocked": unlocked,
			"met": bool(row.get("met", false)),
			"bond": pts,
			"bond_level": lvl,
			"bond_title": bond_title(lvl),
			"bond_floor": cur_floor,
			"bond_next": nxt,
			"bond_max": lvl >= BOND_THRESHOLDS.size() - 1,
			"keepsake_id": ks_id,
			"keepsake_name": String(ks.get("name", "")),
			"keepsake_claimed": ks_claimed,
			"keepsake_claimable": ks_claimable,
			"keepsake_equipped": not ks_id.is_empty() and ks_equipped.has(ks_id),
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
			"greet_day": int(row.get("greet_day", 0)),
			"gift_day": int(row.get("gift_day", 0)),
			"moment_day": int(row.get("moment_day", 0)),
			"play_day": int(row.get("play_day", 0)),
			"favor_day": int(row.get("favor_day", 0)),
			"venue_day": int(row.get("venue_day", 0)),
			"venue_last": String(row.get("venue_last", "")),
			"venue_done_today": venue_done_today,
			"wake_day": int(row.get("wake_day", 0)),
			"woken_today": int(row.get("wake_day", 0)) == day_n,
			"toast_day": int(row.get("toast_day", 0)),
			"toasted_today": toasted_today,
			"toast_label": String(tspec.get("label", "对酌小饮")),
			"toast_cost": (tspec.get("cost", {}) as Dictionary).duplicate(true),
			"toast_unlocked": is_verb_unlocked("toast", lvl),
			"lesson_day": int(row.get("lesson_day", 0)),
			"lesson_done_today": lesson_done_today,
			"lesson_label": String(lspec.get("label", "请教技艺")),
			"lesson_cost": (lspec.get("cost", {}) as Dictionary).duplicate(true),
			"lesson_unlocked": is_verb_unlocked("lesson", lvl),
			"generous": lvl >= GENEROUS_LEVEL,
			"rumor_day": int(row.get("rumor_day", 0)),
			"rumor_done_today": rumor_done_today,
			"rumor_label": String(rspec.get("label", "打听风声")),
			"rumor_cost": (rspec.get("cost", {}) as Dictionary).duplicate(true),
			"sleeping": bool(cur_sched.get("sleeping", false)),
			"home_venue": home_venue_of(id),
			"home_venue_label": venue_label(home_venue_of(id)),
			"current_venue": String(cur_sched.get("venue", "veranda")),
			"current_venue_label": String(cur_sched.get("venue_label", "茶亭")),
			"current_activity": String(cur_sched.get("activity", "营地闲步")),
			"schedule_summary": schedule_summary_for(id),
			"greeted_today": greeted_today,
			"gifted_today": gifted_today,
			"moment_done_today": moment_done_today,
			"played_today": played_today,
			"play_label": String(pspec.get("label", "同乐一局")),
			"play_kind": String(pspec.get("kind", "tea_guess")),
			"has_wish": has_wish,
			"wish_pending": wish_pending,
			"wish_icon": String(entry.get("wish_icon", "coin")),
			"has_favor": has_favor,
			"favor_pending": favor_pending,
			"favor_done_today": favor_done_today,
			"favor_label": String(fspec.get("label", "小委托")),
			"favor_cost": fcost,
			"favor_short_cost": short_cost_label(fcost),
			"favor_cost_text": cost_label(fcost),
			"favor_reward": frew,
			"favor_short_reward": short_cost_label(frew),
			"favor_reward_text": cost_label(frew),
			"moment": moment_info,
			"moment_pending": moment_pending,
			"greet_verb": String(entry.get("greet_verb", "打招呼")),
			"anim_kind": String(entry.get("anim_kind", "tea_pour")),
			"gift_label": String(entry.gift_label),
			"gift_name": String(entry.gift_name),
			"gift_cost": (entry.gift_cost as Dictionary).duplicate(true),
			"gift_cost_text": cost_label(entry.gift_cost),
			"gift_short_cost": short_cost_label(entry.gift_cost),
			"bond_note_unlocked": lvl >= 3,
			"clue": String(entry.clue),
			"bio": String(entry.bio),
			"bond_note": String(entry.bond_note),
			"habit": String(entry.habit),
		}
		items.append(data)
		by_id[id] = data
	var close_friends := close_friend_count(read_state)
	var fbless := faction_blessings(read_state)
	var blessing_pct := int(round(bond_blessing_bonus(read_state) * 100.0))
	var charm_now := active_charm(read_state, day_n)
	var dil_done := dilemmas_done_today(read_state, day_n)
	var seen_p: Array = (block.get("seen_pairs", []) as Array).duplicate()
	var p_tier := pending_welcome_tier(read_state, camp_level)
	var p_npcs: Array[String] = []
	if p_tier > 1:
		for ne in tier_unlocked_npcs(p_tier):
			p_npcs.append(String(ne.id))
	return {
		"day": day_n,
		"items": items,
		"by_id": by_id,
		"wish_ids": wishes,
		"favor_ids": favors,
		"tea_party_done": tea_party_done,
		"tea_party_cost": tp_wood,
		"tea_party_spirit_cost": TEA_PARTY_SPIRIT_COST,
		"tea_spirit_max": tea_max,
		"tea_spirit_used": tea_used,
		"tea_spirit_remaining": tea_rem,
		"rumor_daily_cap": rumor_cap,
		"rumors_remaining": rumor_rem,
		"dilemmas_done": dil_done,
		"dilemmas_remaining": maxi(0, dil_cap - dil_done.size()),
		"seen_pairs": seen_p,
		"active_charm": charm_now,
		"charm_claimed_today": bool(charm_now.get("active", false)),
		"faction_blessings": fbless,
		"keepsakes": ks_owned.duplicate(),
		"equipped_keepsakes": ks_equipped.duplicate(),
		"keepsake_bonuses": ks_bonuses,
		"news_kind": news_today(read_state, day_n),
		"tea_parties": int(block.get("tea_parties", 0)),
		"favors_done": int(block.get("favors_done", 0)),
		"venue_visits": int(block.get("venue_visits", 0)),
		"pending_welcome_tier": p_tier,
		"pending_welcome_npcs": p_npcs,
		"close_friends": close_friends,
		"bond_blessing_pct": blessing_pct,
		"has_attention": has_attention,
		"met_count": met_count(read_state),
		"total": NPCS.size(),
		"max_bond_level": max_bond_level(read_state),
		"total_interactions": total_interactions(read_state),
		"daily_tokens_remaining": maxi(0, DAILY_TOKEN_CAP - used_today),
	}
