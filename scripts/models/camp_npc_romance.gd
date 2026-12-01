extends RefCounted
## 营地邻里暧昧值（心动 0..100）、多选约会分支小事件、营地和风祝言成婚与伴侣双人羁绊引擎。
## 严格限定成年适龄邻里（自动排除孩童、宠物、长者与出家僧侣）；单伴侣制，支持随时和平解除。
## 纯数据规则模块，零场景树依赖。

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")
const Limits = preload("res://scripts/models/camp_npc_daily_limits.gd")
const Keepsakes = preload("res://scripts/models/camp_npc_keepsakes.gd")
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
const UNLOCK_BOND_LEVEL := 3
const MARRY_BOND_LEVEL := 4
const MAX_ROMANCE := 100
const MARRY_ITEM_ID := "red_string_knot"
const DIVORCE_ROMANCE_RESET := 45

const ROMANCE_THRESHOLDS := [0, 25, 55, 90]
const ROMANCE_TITLES := ["微澜", "倾心", "眷恋", "意定"]

## 21 位成年适龄可结缘邻里（按伴侣羁绊流派分组：craft 工匠武艺 / merchant 商旅居民 / grace 风雅茶药）
const ROMANCE_ARCHETYPES := {
	# 商旅居民派：营地产出 +12% / 商铺购−5% 售+6% / 远征金木 +10%
	"innkeeper_osuzu": "merchant",
	"watchman_tetsuzo": "merchant",
	"steward_kurobe": "merchant",
	"well_goro": "merchant",
	"neighbor_oharu": "merchant",
	"snow_worker_yohei": "merchant",
	"leaf_woman_akine": "merchant",
	"market_woman_kayo": "merchant",
	# 工匠武艺派：锻造省金 −8% / 专属产材 +12% / 出征全队攻防士气 +6%
	"blacksmith_genzo": "craft",
	"drummer_raizo": "craft",
	"carpenter_tatsukichi": "craft",
	"forge_hand_shinta": "craft",
	"sparrer_kenji": "craft",
	"taiko_master_jin": "craft",
	"guard_toranosuke": "craft",
	"banner_man_kage": "craft",
	# 风雅巫茶派：远征金木 +12% / 珍玩掉率 +18% / 秘银提速 +12% / 全队生命+6% 攻速+5%
	"shrine_kaede": "grace",
	"tea_maiden_hotaru": "grace",
	"herbalist_chizuru": "grace",
	"lantern_ayane": "grace",
	"noble_lady_fuji": "grace",
}

const ARCHETYPE_BONUSES := {
	"merchant": {
		"title": "烟火同心",
		"camp_prod": 0.12,
		"shop_buy_disc": 0.05,
		"shop_sell_bonus": 0.06,
		"expedition_loot": 0.10,
	},
	"craft": {
		"title": "淬火并肩",
		"forge_discount": 0.08,
		"mat_prod": 0.12,
		"combat_atk": 0.06,
		"combat_def": 0.06,
	},
	"grace": {
		"title": "风雅长伴",
		"expedition_loot": 0.12,
		"curio_drop": 0.18,
		"metal_speed": 0.12,
		"combat_hp": 0.06,
		"combat_spd": 0.05,
	},
}

## 个性化约会情境库（3 选 1：choice_idx 0/1/2；best_idx 指定最戳心坎的选项，warm_idx 为次佳，余下为害羞停滞）
const DATE_SCENARIOS := {
	"innkeeper_osuzu": {
		"title": "暮灯收帐",
		"prompt": "打烊后灯笼微晃，铃子捧来两碗热米汤：“今晚总算闲下来，想先做什么？”",
		"choices": ["替她揉揉酸肩再对账", "陪她坐在廊下慢慢喝汤", "顺口问明天食材够不够"],
		"best": 0, "warm": 1,
		"replies": [
			"唔……手劲刚刚好！你再这样体贴，我可要赖着你一辈子啦。",
			"热汤配晚风最舒坦，有你陪着，收摊都不觉得累。",
			"哈哈，就知道你惦记后厨！账本明早再算，先喝口热的吧。",
		],
	},
	"blacksmith_genzo": {
		"title": "夜炉铁花",
		"prompt": "炉火渐转为暗红余烬，源藏递来半杯温清酒，难得沉默片刻。",
		"choices": ["夸他敲出的铁花比烟火还亮", "安静陪他烤火碰杯", "追问明天要打几把长刀"],
		"best": 1, "warm": 0,
		"replies": [
			"哼……铁花烫手，但你在炉边坐着，倒觉得夜没那么冷了。",
			"……嗯。不用多说，能这样并肩烤火就够了。",
			"……傻小子，收工了还谈打铁。喝你的酒。",
		],
	},
	"shrine_kaede": {
		"title": "绘马听铃",
		"prompt": "晚风拂过功绩阁檐铃，枫取出一枚空白红绳绘马轻声看你。",
		"choices": ["写下愿与她岁岁同看樱雪", "替她拂去发梢落下的花瓣", "祝旅团今年战利翻番"],
		"best": 0, "warm": 1,
		"replies": [
			"这般郑重的祈愿……神明听见了，我也记在心里了。",
			"呀……你靠得这么近，神乐铃都要替我心跳乱响啦。",
			"呵呵，很像你的风格呢，那我便替旅团添一笔平安签吧。",
		],
	},
	"tea_maiden_hotaru": {
		"title": "樱下点茶",
		"prompt": "萤在茶亭角落留了两只青瓷小盏：“今日试了新窨的樱花茶，尝尝看？”",
		"choices": ["细品后说茶香不及眼前人", "认真记下她焙茶的火候细节", "一口闷完喊再来一碗"],
		"best": 0, "warm": 1,
		"replies": [
			"讨厌……茶烟都遮不住脸红了，以后只为你留这一盏。",
			"真难得你连炭火细处都留心，下回教你亲手点一盏。",
			"扑哧，慢点喝呀，烫着舌头可别怪我！",
		],
	},
	"herbalist_chizuru": {
		"title": "月廊捣药",
		"prompt": "千鹤在檐下借着月光分装安神香囊，轻笑道：“你闻，缺了哪味香？”",
		"choices": ["牵起她沾着草香的手腕细闻", "猜是缺了一缕晒干的橘皮香", "老实说闻着像清凉薄荷糖"],
		"best": 0, "warm": 1,
		"replies": [
			"脉搏都叫你按快了……这味心跳，草药书里可没写怎么治。",
			"鼻子真灵！加了陈橘皮，睡前放枕边最安神。",
			"哈哈，那盒怪味糖真给你留下阴影啦？",
		],
	},
	"carpenter_tatsukichi": {
		"title": "檐上观星",
		"prompt": "辰吉收起墨斗坐在新修的杉木檐角，朝你招手：“上来吹吹风？”",
		"choices": ["挨着他坐下聊以后想盖的小屋", "夸他修的屋檐严丝合缝", "问他房梁还能加高几尺"],
		"best": 0, "warm": 1,
		"replies": [
			"真要盖间只属于咱俩的小木屋，我连窗棂花纹都想好啦！",
			"哈哈，懂行！能让你住得安稳，木活再累都值。",
			"喂喂，约会时候别像监工似的查尺寸呀！",
		],
	},
	"lantern_ayane": {
		"title": "花灯漫步",
		"prompt": "绫音提着一盏新糊的绯红纸灯笼，在暮色小径回眸轻笑。",
		"choices": ["牵手共提一盏灯慢走一圈", "帮她挡住吹歪火苗的夜风", "夸这灯笼晚上巡逻挺亮堂"],
		"best": 0, "warm": 1,
		"replies": [
			"灯影把咱俩叠在一起了呢……这条路，真希望走得再慢些。",
			"风一被你挡住，手心也跟着暖起来了，谢谢你。",
			"唔，铁造大哥才会这么夸灯笼吧，真是拿你没办法！",
		],
	},
	"noble_lady_fuji": {
		"title": "雅席焚香",
		"prompt": "藤乃掩扇轻笑，焚起一缕冷紫藤香：“难得清静，君欲听何曲？”",
		"choices": ["邀她共赏月色，不必奏曲", "请她指点古雅香道礼仪", "问她最喜欢营地哪道点心"],
		"best": 0, "warm": 1,
		"replies": [
			"此言深得我心。明月清风在侧，有君相伴，胜过丝竹千曲。",
			"君倒是有这份雅兴，且坐近些，我慢慢教你辨香。",
			"呵呵，倒也直率可爱，铃子的热红豆汤我确实偏爱。",
		],
	},
	"watchman_tetsuzo": {
		"title": "五更提灯",
		"prompt": "更漏未起，铁造替你拢了拢防风披肩，提着铜油灯停在廊口：“风凉，还走吗？”",
		"choices": ["陪他走完东檐西巷这一圈", "伸手替他理正斗笠系绳", "问他今夜门闩都查稳了没"],
		"best": 0, "warm": 1,
		"replies": [
			"……嗯。长街冷清了十来年，今夜有你并肩，灯都暖三分。",
			"咳……你手倒巧。往后夜里风大，别总一个人往外跑。",
			"五门皆妥。走吧，别在风口久站。",
		],
	},
	"steward_kurobe": {
		"title": "灯下拨珠",
		"prompt": "总账终于合拢，九郎放下紫檀算盘，替你斟了盏温茶：“今日结余，可想听听？”",
		"choices": ["笑说全营最珍贵的家当正是他", "陪他细细把冬粮账再核一遍", "问加代今天又抹了多少零头"],
		"best": 0, "warm": 1,
		"replies": [
			"咳……这话算盘可拨不出来。往后我的账册，头一页便只记着你。",
			"有你这般稳当的帮手同席，千笔细账也不觉枯燥了。",
			"唉，提她作甚……今日休沐，咱们单喝这盏清茶罢。",
		],
	},
	"well_goro": {
		"title": "井畔冰瓜",
		"prompt": "暮色清凉，五郎从古井里吊起一只冰得透心的西瓜，憨笑着切出最甜一牙递给你。",
		"choices": ["接过瓜顺手替他擦去额角水珠", "坐在井台边和他碰瓜大口吃", "夸他今年挑水臂力又长进了"],
		"best": 0, "warm": 1,
		"replies": [
			"嘿、嘿嘿……俺脸都烧得比三伏天还热啦！以后头口甜水全留给你！",
			"痛快！跟你一块蹲井台啃冰瓜，比赴山珍海味席还美！",
			"哈哈，那可不！往后重活累活尽管交俺就是！",
		],
	},
	"neighbor_oharu": {
		"title": "檐下试锦",
		"prompt": "春奈展开一匹刚染透的紫藤素绫，比划着你的肩宽轻声问：“这花色可衬你？”",
		"choices": ["夸她亲手裁的衣裳比京绸还暖", "请她教自己穿针绣一朵小梅花", "问这块布洗水后容不容易缩"],
		"best": 0, "warm": 1,
		"replies": [
			"净说甜话哄我……既然喜欢，今晚便连夜替你把袖口绣好。",
			"你这手握惯兵刃的倒肯学针线？来，我握着你手走头三针。",
			"放心，我浸了三遍温水定色，绝不缩水掉色呢。",
		],
	},
	"snow_worker_yohei": {
		"title": "暖炉姜茶",
		"prompt": "收完木锹，与平在炭炉上烤了两大块焦香年糕，挠着头笑问：“趁热分一块？”",
		"choices": ["挨着炉火与他分吃一块热年糕", "替他拍掉棉袄肩头沾着的木屑", "问他明早还要清哪条石阶"],
		"best": 0, "warm": 1,
		"replies": [
			"嘿嘿，跟你分着吃，这年糕甜得直往心坎里钻！天冷别冻着手脚。",
			"哎呀，这点木屑算啥……被你这么照料，俺倒不好意思啦！",
			"东院西廊都清妥了！今儿咱不聊干活，专心烤火喝姜茶！",
		],
	},
	"leaf_woman_akine": {
		"title": "书页藏枫",
		"prompt": "秋音从旧诗卷里取出两枚压得平整如玉的红枫书签，柔声问你：“挑哪一枚？”",
		"choices": ["选叶脉相连的那枚，请她留另一枚", "请她讲讲拾到这片枫叶时的晴日", "夸今年院子里的红叶扫得真干净"],
		"best": 0, "warm": 1,
		"replies": [
			"同枝双叶，一页给你、一页留我……如此一来，四季便都不散了。",
			"那日刚下过细雨，红叶落满青阶，我一眼就想着要留给你看呢。",
			"呵呵，扫净了路，才好留几片最完好的秋色夹进书里呀。",
		],
	},
	"market_woman_kayo": {
		"title": "货摊挑珍",
		"prompt": "集市收摊后，加代神秘兮兮掀开红漆小匣：“压箱底的稀罕货，单给你挑一件。”",
		"choices": ["笑说不要货品，只想约她吃碗甜汤", "帮她一起清点今日货箱收尾", "认真问这匣京绸转手能赚几成"],
		"best": 0, "warm": 1,
		"replies": [
			"哎哟，团长这张嘴比京城绸缎还叫人心动！走，今晚我请客！",
			"真贴心，有你搭把手，收摊快了一倍，心口也热乎乎的。",
			"哈哈，跟我算起利钱啦？自家人的买卖，怎么算都不亏！",
		],
	},
	"drummer_raizo": {
		"title": "暮鼓同听",
		"prompt": "收操后道场只剩晚风拂过牛皮大鼓，雷藏递来一支红漆鼓槌：“来合一段慢拍？”",
		"choices": ["与他并肩轻敲慢拍，听鼓声共振", "夸他不急不躁时格外让人心安", "问他明天还找不找健司抢先招"],
		"best": 0, "warm": 1,
		"replies": [
			"哈哈，心有灵犀！原来慢鼓敲起来，比三通急鼓更让人心跳加快！",
			"咳……头一回有人夸我沉稳！为了你，往后我也多学两分细心。",
			"喂喂，好不容易咱俩独处，提那个木头剑手干啥呀！",
		],
	},
	"forge_hand_shinta": {
		"title": "余炭烤栗",
		"prompt": "熄炉后的炭槽还暖烘烘的，新太红着耳根捧出一包剥好的糖炒板栗递给你。",
		"choices": ["夹起一颗喂给他，夸他剥得极好", "夸他这阵子落锤比从前稳当多了", "问他今天搬了几篓粗铁矿石"],
		"best": 0, "warm": 1,
		"replies": [
			"哇、团长亲自喂我……这比师父夸我打成名刀还要高兴一百倍！",
			"真的吗？有你这句话，我明早天没亮就爬起来练锤！",
			"今天搬了七篓！不过……现在只想陪你安安静静吃栗子啦。",
		],
	},
	"sparrer_kenji": {
		"title": "月廊拭剑",
		"prompt": "月光洒满道场木廊，健司将木剑平放膝上，难得主动递来一盏清茶。",
		"choices": ["坐到他身旁，说有他在格外安心", "请他指点自己收剑时的手腕力道", "问他今晚要不要再加练五十挥"],
		"best": 0, "warm": 1,
		"replies": [
			"……嗯。我话不多，但只要你在身旁，我的剑永远护着你。",
			"来，握稳剑柄。手心莫紧，我陪你慢拆这一势。",
			"夜深了，不必再练。先喝茶。",
		],
	},
	"taiko_master_jin": {
		"title": "鼓台望星",
		"prompt": "仁助靠在鼓台栏杆旁吹着晚风，拍拍身侧木阶笑道：“上来歇歇，这儿看星最敞亮。”",
		"choices": ["靠在他宽厚肩旁一起数夜空星子", "听他讲年轻时走遍祭典擂鼓的往事", "问他大鼓油毡防潮铺严实了没"],
		"best": 0, "warm": 1,
		"replies": [
			"哈哈，别动……这一刻心里头比擂响十面大鼓还踏实畅快！",
			"往事说不完，但我最想记住的，还是往后和你并肩的每一晚。",
			"早盖严实啦！难得吹晚风，咱们歇会儿不提库房琐事。",
		],
	},
	"guard_toranosuke": {
		"title": "城门听风",
		"prompt": "换岗间隙，虎之助摘下斗笠站在灯影里，把一块温热的烤红薯塞进你手里。",
		"choices": ["掰开一半递还给他，并肩守这一刻", "轻声叮嘱他雨雪守门别忘了加衣", "问他今晚东门巡检有没有异样"],
		"best": 0, "warm": 1,
		"replies": [
			"……有你在城门边陪着，这一更的风雪都不觉得寒了。",
			"多谢挂怀。只要想到屋里有你候着，我便会好好保重自己。",
			"城门内外万无一失。红薯趁热吃，别凉了。",
		],
	},
	"banner_man_kage": {
		"title": "旗下温酒",
		"prompt": "旗绳拴稳后，景胜难得大方温了一小壶米酒，眼神炽热地举盏望向你。",
		"choices": ["与他碰盏，说愿同他共守这面红旗", "笑他今晚居然舍得多点一盆炭火", "问他明早旗台要不要换新旗穗"],
		"best": 0, "warm": 1,
		"replies": [
			"好！军旗在、你在，我景胜此生便再无所求，干了这杯！",
			"哼，炭钱能省，可不能叫你挨冻！往后炉火只管为你烧旺。",
			"旗穗早备妥了。今晚月色好，莫谈杂务，先饮此盏！",
		],
	},
}

const DEFAULT_DATE_TEMPLATES := {
	"merchant": {
		"title": "夜市散步",
		"prompt": "暮色灯火初上，对方递来一串刚烤好的甜团子，笑着望向你。",
		"choices": ["分吃一串团子并肩看灯", "帮对方理好被风吹乱的衣襟", "聊起今天营地的收成账目"],
		"best": 0, "warm": 1,
		"replies": [
			"哈哈，和你分吃一串团子，比独自逛十趟集市都甜！",
			"哎呀，这么细心……风都不觉得凉了，谢谢你。",
			"哈哈，三句话离不开营地家业，不过这也挺让人安心的。",
		],
	},
	"craft": {
		"title": "歇工小叙",
		"prompt": "收工后的木廊安静下来，对方拍了拍身旁空位：“难得闲会儿，坐。”",
		"choices": ["递上热毛巾认真听对方聊手艺", "夸对方专注时的模样格外耀眼", "问明天工坊排班紧不紧"],
		"best": 1, "warm": 0,
		"replies": [
			"咳……直球夸人谁顶得住啊！明儿给你单独打件顺手物件。",
			"难得有人耐着性子听我唠叨手艺，心里舒坦多了。",
			"喂，好不容易歇会儿，咱们先别提排班啦！",
		],
	},
	"grace": {
		"title": "庭廊赏月",
		"prompt": "清辉洒满石水钵，对方轻声唤你并肩望向夜空。",
		"choices": ["轻声说今晚月色因你更柔", "递上一件披风替对方挡夜露", "顺口问明天会不会下雨"],
		"best": 0, "warm": 1,
		"replies": [
			"这般温柔的话，叫人今夜怕是睡不着觉了……",
			"披风还带着你的暖意呢，心里安稳极了。",
			"呵呵，倒也务实，明日应是个晴好天气呢。",
		],
	},
}

const WEDDING_VOWS := {
	"innkeeper_osuzu": "“往后营地灶火长明，账本归你，我也归你——欢迎回家，我的当家的！”",
	"blacksmith_genzo": "“铁百炼才成钢，人认定便是一生。往后风雨，我替你挡着。”",
	"shrine_kaede": "“红绳既系，愿神明见证：岁岁花开、朝朝暮暮，我都与你同守此间。”",
	"tea_maiden_hotaru": "“浮生茶一盏，只愿与你慢慢续水，从春樱喝到冬雪。”",
	"herbalist_chizuru": "“百草解千乏，唯有你最暖心。余生平安喜乐，我亲自替你照料。”",
	"carpenter_tatsukichi": "“榫卯相扣，风雨不移。这辈子最得意的梁柱，就是咱俩的家！”",
	"lantern_ayane": "“万家灯火再亮，最想照归的那个人始终是你。”",
	"noble_lady_fuji": "“既结同心，荣辱与共。往后雅席清茶，唯君共赏。”",
	"watchman_tetsuzo": "“五更长街我替大伙守着，这一盏归家暖灯，往后只为你长明。”",
	"steward_kurobe": "“千笔总账总有算尽之日，唯有与你共度之情分，愿记到白头。”",
	"well_goro": "“井水常清，真心不改！往后苦活累活全归俺，甜日子全留给你！”",
	"neighbor_oharu": "“一针一线缝进春秋，往后四季寒暖的衣裳，都由我亲手替你裁。”",
	"snow_worker_yohei": "“不管冬雪多厚、山路多滑，俺一辈子都抢在头里把路给你清平！”",
	"leaf_woman_akine": "“拾尽满院秋枫，都不及牵起你的手暖心。愿与你岁岁珍藏四时光景。”",
	"market_woman_kayo": "“走遍十里集市，最划算的一笔定情买卖，便是把自己托付给你啦！”",
	"drummer_raizo": "“战鼓敲响热血，唯你让我心安！往后不管是沙场还是烟火，我都陪你闯！”",
	"forge_hand_shinta": "“从前总想着打一把绝世好刀，如今最想铸的，是护你一世周全的家！”",
	"sparrer_kenji": "“千招归于一念。往后余生，我的剑锋只护你身前。”",
	"taiko_master_jin": "“低鼓稳阵，真心不移！有我仁助在你身后托底，天塌下来也不怕！”",
	"guard_toranosuke": "“城门在，家便在；你在，我心便安。此生如守孤城，绝不负你。”",
	"banner_man_kage": "“红旗所指皆是归途！往后荣辱生死，我景胜唯与你并肩同立！”",
}

const SPOUSE_WHISPERS_BY_ID := {
	"innkeeper_osuzu": [
		"早起灶上给你温了热米汤配小菜，趁热吃了再忙，家当交给我看稳着呢！",
		"回来啦？账本早就合上了，快坐下歇歇腿，今晚只管享清福！",
	],
	"blacksmith_genzo": [
		"……早。顺手把你随身器物打磨了一遍，出门留神。",
		"炉火还温着，别站在风口。坐过来烤烤火。",
	],
	"shrine_kaede": [
		"清晨拂阶时替你求了枚平安签，愿你今日诸事顺遂，早些归来。",
		"铜铃轻响，我就知道是你回来了。茶盏温在廊下，快歇歇吧。",
	],
	"tea_maiden_hotaru": [
		"今晨新窨的花茶添了一勺暖胃花蜜，出门前先抿两口润润喉吧。",
		"四时茶席永远留着你身旁那只青瓷盏，归来真好。",
	],
	"herbalist_chizuru": [
		"给你装了新配的驱乏安神香囊，挂在腰间，远行夜宿也不易着凉。",
		"把手腕伸过来让我诊一诊脉——嗯，气色稳当，今晚煮锅红枣汤补补。",
	],
	"carpenter_tatsukichi": [
		"天刚亮就顺手给你雕了件小木摆件，出门忙完记得早些回家歇脚！",
		"咱家的檐角梁柱我都验过十遍了，再大的风雨也吹不散这暖窝。",
	],
	"lantern_ayane": [
		"廊口那盏最亮的绯红灯笼已替你添满灯油，无论多晚归来都照着你。",
		"风铃轻晃，夜露微凉，快进屋暖暖手吧。",
	],
	"noble_lady_fuji": [
		"晨起焚了一炉紫藤清香，略备些薄资与点心，愿君今日事事称心。",
		"繁华千场终归寂静，唯有与君同坐品茗，最是清欢难得呢。",
	],
	"watchman_tetsuzo": [
		"五更收班顺手替你备了干松明与暖食，白天我补一觉，傍晚再陪你。",
		"门闩皆已检妥。有我守着长街，你只管安心歇息。",
	],
	"steward_kurobe": [
		"今早库房结余已拨出一份暖心用度给你，出门在外切莫委屈了自己。",
		"总账理得一丝不苟，唯独给你留的茶点，我向来多算三分。",
	],
	"well_goro": [
		"天没亮就打了头桶甜井水冰好瓜果，忙累了赶紧回家喝口解解乏！",
		"俺把屋里水缸和柴垛全添满啦，你啥都别操心，只管舒坦歇着！",
	],
	"neighbor_oharu": [
		"替你把披风领口又密密缝了一道防风暗针，早晚凉，记得披上呀。",
		"新绣的素帕沾着晒透的阳光味儿，给你塞进行囊擦汗用。",
	],
	"snow_worker_yohei": [
		"一早把门前石阶扫得干干净净，炉上温着红糖姜茶，喝完再出门！",
		"不管外头刮风还是落雪，回到咱屋里头永远热乎乎的！",
	],
	"leaf_woman_akine": [
		"挑了片最匀净的红枫夹进你手札里，愿你今日所见皆如秋晴般温柔。",
		"院中落叶已扫拢成堆，茶水正温，慢慢歇一会儿吧。",
	],
	"market_woman_kayo": [
		"今早行商刚到一批尖货，最精致的那份我先替当家的截下来啦！",
		"外头银钱算得再清，回家见到你这一笑，才算今天真赚到了！",
	],
	"drummer_raizo": [
		"一大早替你备好干粮零嘴，今儿无论去哪儿闯荡，精气神都得拉满！",
		"哈哈，回来啦？大鼓都收好啦，今晚只听你慢慢讲白天的趣事！",
	],
	"forge_hand_shinta": [
		"天刚蒙蒙亮我就烤好了热栗子装进布袋，趁热揣怀里暖手又顶饿！",
		"今天练锤又被师父夸有长进啦！快歇着，端茶倒水的活儿全交给我！",
	],
	"sparrer_kenji": [
		"早起替你检过护腕与行囊，万全无虞。早去早回。",
		"……回来了就好。茶温着，坐下歇息。",
	],
	"taiko_master_jin": [
		"清晨备了些厚实补给放案头，出门在外放手去干，家里有我顶着！",
		"忙了一整日肩酸了吧？坐下喝碗热茶，今晚好好松快松快！",
	],
	"guard_toranosuke": [
		"营门内外一切安好，替你留了份热食在案边，切莫饿着肚子奔波。",
		"平安归来便是最好的捷报。夜风寒，早些入屋歇息。",
	],
	"banner_man_kage": [
		"红旗迎风正顺，今日定有好彩头！薄礼备妥，愿你凯旋归来！",
		"炉火烧得旺着呢，卸下一身疲乏，今晚咱俩好好喝一盏！",
	],
}

const SPOUSE_WHISPERS := [
	"早安！清晨给你备了暖心手作，出门远征万事小心。",
	"回来啦？廊下一直给你留着灯，快过来歇歇脚。",
	"今日风和日丽，晚些收工咱们再去茶亭并肩坐会儿吧。",
	"悄悄塞了点小玩意进你行囊，见了可别笑我偏心哟。",
]


static func is_romanceable(npc_id: String) -> bool:
	return ROMANCE_ARCHETYPES.has(npc_id)


static func archetype_of(npc_id: String) -> String:
	return String(ROMANCE_ARCHETYPES.get(npc_id, ""))


static func _bond_level_of(state: Dictionary, npc_id: String) -> int:
	var raw: Variant = (state.get("npc_bonds", {}) as Dictionary).get("entries", {}).get(npc_id, {})
	var pts := int((raw as Dictionary).get("bond", 0)) if raw is Dictionary else 0
	var lvl := 0
	for i in range(1, BOND_THRESHOLDS.size()):
		if pts >= int(BOND_THRESHOLDS[i]):
			lvl = i
	return lvl


static func _row_of(state: Dictionary, npc_id: String) -> Dictionary:
	var entries: Variant = (state.get("npc_bonds", {}) as Dictionary).get("entries", {})
	if entries is Dictionary and (entries as Dictionary).get(npc_id) is Dictionary:
		return (entries as Dictionary)[npc_id]
	return {}


static func _tea_remaining(state: Dictionary, day: int) -> int:
	var block: Dictionary = state.get("npc_bonds", {}) if state.get("npc_bonds") is Dictionary else {}
	var tmax := Limits.tea_max(Keepsakes.total_bonuses(state))
	var tused := Limits.tea_used(block, maxi(1, day), tmax)
	return maxi(0, tmax - tused)


static func _inv_qty(state: Dictionary, item_id: String) -> int:
	var inv: Variant = state.get("inventory", {})
	if inv is Dictionary and (inv as Dictionary).get("items") is Dictionary:
		return maxi(0, int(((inv as Dictionary)["items"] as Dictionary).get(item_id, 0)))
	return 0


static func romance_value(state: Dictionary, npc_id: String) -> int:
	if not is_romanceable(npc_id):
		return 0
	return clampi(int(_row_of(state, npc_id).get("romance", 0)), 0, MAX_ROMANCE)


static func romance_tier(val: int) -> int:
	var tier := 0
	for i in range(1, ROMANCE_THRESHOLDS.size()):
		if val >= int(ROMANCE_THRESHOLDS[i]):
			tier = i
	return tier


static func romance_title(val: int, is_spouse := false) -> String:
	if is_spouse:
		return "伴侣"
	return String(ROMANCE_TITLES[clampi(romance_tier(val), 0, ROMANCE_TITLES.size() - 1)])


static func spouse_id(state: Dictionary) -> String:
	var block: Dictionary = state.get("npc_bonds", {}) if state.get("npc_bonds") is Dictionary else {}
	var sid := String(block.get("spouse_id", ""))
	return sid if is_romanceable(sid) else ""


static func is_spouse(state: Dictionary, npc_id: String) -> bool:
	return not npc_id.is_empty() and spouse_id(state) == npc_id


static func can_date(state: Dictionary, npc_id: String, day: int) -> Dictionary:
	if not is_romanceable(npc_id):
		return {"ok": false, "code": &"npc.romance_ineligible"}
	if _bond_level_of(state, npc_id) < UNLOCK_BOND_LEVEL:
		return {"ok": false, "code": &"npc.romance_bond"}
	if int(_row_of(state, npc_id).get("date_day", 0)) == day:
		return {"ok": false, "code": &"npc.date_used"}
	if _tea_remaining(state, day) < 1:
		return {"ok": false, "code": &"npc.tea_exhausted"}
	return {"ok": true}


static func can_marry(state: Dictionary, npc_id: String) -> Dictionary:
	if not is_romanceable(npc_id):
		return {"ok": false, "code": &"npc.romance_ineligible"}
	var cur_spouse := spouse_id(state)
	if not cur_spouse.is_empty():
		return {"ok": false, "code": &"npc.marry_already_married"}
	if _bond_level_of(state, npc_id) < MARRY_BOND_LEVEL:
		return {"ok": false, "code": &"npc.marry_bond"}
	if romance_value(state, npc_id) < MAX_ROMANCE:
		return {"ok": false, "code": &"npc.marry_romance"}
	if _inv_qty(state, MARRY_ITEM_ID) < 1:
		return {"ok": false, "code": &"npc.marry_knot_missing"}
	return {"ok": true}


static func can_claim_spouse_gift(state: Dictionary, npc_id: String, day: int) -> Dictionary:
	if not is_spouse(state, npc_id):
		return {"ok": false, "code": &"npc.spouse_gift_not_spouse"}
	if int(_row_of(state, npc_id).get("spouse_gift_day", 0)) == day:
		return {"ok": false, "code": &"npc.spouse_gift_used"}
	return {"ok": true}


static func date_scenario_for(npc_id: String) -> Dictionary:
	if DATE_SCENARIOS.has(npc_id):
		return DATE_SCENARIOS[npc_id]
	var arch := archetype_of(npc_id)
	return DEFAULT_DATE_TEMPLATES.get(arch, DEFAULT_DATE_TEMPLATES["merchant"])


static func resolve_date_choice(npc_id: String, choice_idx: int) -> Dictionary:
	var sc := date_scenario_for(npc_id)
	var choices: Array = sc.get("choices", [])
	if choice_idx < 0 or choice_idx >= choices.size():
		return {"ok": false}
	var best_i := int(sc.get("best", 0))
	var warm_i := int(sc.get("warm", 1))
	var replies: Array = sc.get("replies", [])
	var line := String(replies[choice_idx]) if choice_idx < replies.size() else "今夜月色真美。"
	if choice_idx == best_i:
		return {"ok": true, "grade": "best", "romance_gain": 22, "bond_gain": 12, "tag": "怦然心动", "line": line}
	if choice_idx == warm_i:
		return {"ok": true, "grade": "warm", "romance_gain": 12, "bond_gain": 8, "tag": "情意渐浓", "line": line}
	return {"ok": true, "grade": "shy", "romance_gain": 3, "bond_gain": 4, "tag": "微微羞赧", "line": line}


static func wedding_vow_for(npc_id: String) -> String:
	if WEDDING_VOWS.has(npc_id):
		return String(WEDDING_VOWS[npc_id])
	var npc := Catalog.neighbor(npc_id)
	return "“红绳为凭，此心不移。%s愿与你共度营地四时寒暑！”" % String(npc.get("name", "我"))


static func spouse_whisper(npc_id: String, day: int) -> String:
	var pool: Array = SPOUSE_WHISPERS_BY_ID.get(npc_id, SPOUSE_WHISPERS)
	if pool.is_empty():
		pool = SPOUSE_WHISPERS
	var idx := posmod(absi(npc_id.hash() + day * 13), pool.size())
	return String(pool[idx])


## 读取当前伴侣的差异化双人羁绊加成（未成婚返回全 0 字典）
static func spouse_bonuses(state: Dictionary) -> Dictionary:
	var sid := spouse_id(state)
	if sid.is_empty():
		return {}
	var arch := archetype_of(sid)
	var spec: Dictionary = ARCHETYPE_BONUSES.get(arch, {})
	if spec.is_empty():
		return {}
	var out := spec.duplicate()
	out["spouse_id"] = sid
	out["spouse_name"] = String(Catalog.neighbor(sid).get("name", sid))
	out["archetype"] = arch
	return out


static func spouse_bonus_summary(state: Dictionary) -> String:
	var b := spouse_bonuses(state)
	if b.is_empty():
		return ""
	var parts: Array[String] = []
	if float(b.get("camp_prod", 0.0)) > 0.0:
		parts.append("营地产出 +%d%%" % int(round(float(b.camp_prod) * 100.0)))
	if float(b.get("mat_prod", 0.0)) > 0.0:
		parts.append("专属产材 +%d%%" % int(round(float(b.mat_prod) * 100.0)))
	if float(b.get("forge_discount", 0.0)) > 0.0:
		parts.append("锻造 −%d%%" % int(round(float(b.forge_discount) * 100.0)))
	if float(b.get("shop_buy_disc", 0.0)) > 0.0:
		parts.append("购入 −%d%%" % int(round(float(b.shop_buy_disc) * 100.0)))
	if float(b.get("shop_sell_bonus", 0.0)) > 0.0:
		parts.append("寄售 +%d%%" % int(round(float(b.shop_sell_bonus) * 100.0)))
	if float(b.get("expedition_loot", 0.0)) > 0.0:
		parts.append("远征战利 +%d%%" % int(round(float(b.expedition_loot) * 100.0)))
	if float(b.get("curio_drop", 0.0)) > 0.0:
		parts.append("珍玩掉率 +%d%%" % int(round(float(b.curio_drop) * 100.0)))
	if float(b.get("metal_speed", 0.0)) > 0.0:
		parts.append("秘银凝练 +%d%%" % int(round(float(b.metal_speed) * 100.0)))
	if float(b.get("combat_atk", 0.0)) > 0.0:
		parts.append("士气攻防 +%d%%" % int(round(float(b.combat_atk) * 100.0)))
	if float(b.get("combat_hp", 0.0)) > 0.0:
		parts.append("士气生命 +%d%%" % int(round(float(b.combat_hp) * 100.0)))
	if float(b.get("combat_spd", 0.0)) > 0.0:
		parts.append("士气攻速 +%d%%" % int(round(float(b.combat_spd) * 100.0)))
	return "%s（%s）" % [String(b.get("title", "同心羁绊")), CopyFormat.join_meta(parts)]
