extends RefCounted
## 营地邻里（NPC）纯数据模型：10 位有名有姓的町民、匠师、长者与村落灵伴。
## 管理结识状态、情谊等级（Lv.0..5）、偏好赠礼、季节/天气/天象情境对白与回礼规则。
## 不依赖场景树；所有状态写入统一经 GameModel.execute("npc_interact", "<id>@<verb>")。

const BOND_THRESHOLDS := [0, 20, 50, 100, 180, 300]
const BOND_TITLES := ["萍水相逢", "初识", "熟络", "知交", "莫逆", "营地挚友"]
const GROUPS := ["町民", "匠师", "长者", "灵伴"]
const DAILY_TOKEN_CAP := 3

const NPCS := [
	{
		"id": "innkeeper_osuzu",
		"name": "阿铃",
		"title": "旅店女将",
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
		"talk_label": "寒暄问安",
		"gift_label": "赠松木柴薪",
		"story_label": "闲话町内",
		"gift_cost": {"wood": 15},
		"gift_name": "松木柴薪",
		"token_reward": {"gold": 15},
		"story_reward": {"wood": 8},
		"clue": "常在居所门廊清扫迎客，点击或拜访寒暄即可收录。",
		"bio": "守着居所町家十余载的利落女将，总穿着洁白割烹着围裙。谁家晒被忘了收、哪位远行武者晚归没吃热饭，全记在她的心头。",
		"bond_note": "「其实我年轻时也想随商队去看看三境以外的海岸呢。如今守着这盏暖灯，听你们带回远方的故事，倒比亲眼走一遭更踏实。」",
		"habit": "晴日清扫门廊、夏日撑青瓷和纸伞，傍晚准时点亮门前提灯。",
		"greetings": {
			"clear": "今日日头正好，我刚把客房的被褥拿出来晒透，旅团今晚一定睡得安稳。",
			"rain": "外头落雨了，灶上刚煮好热姜茶，进门先擦擦鞋底歇口气吧。",
			"snow": "下雪天最费炭火，我已给每间房多添了半盆白炭，暖和得很。",
			"fog": "晨雾这么浓，门前的灯笼得多点一会儿，免得晚归的旅人找不见路。",
			"summer_sun": "日头毒得很，出门记得避着檐阴走，桌上有刚井镇过的麦茶！",
			"rainbow": "快看东边那道虹！雨后放晴，店里连茶香都跟着明快起来了。",
			"evening": "暮色降下来了，居所的灯我都一一拨亮了，远征的伙伴随时能归巢。",
			"late_night": "夜深了还不歇息么？厨房温着一碗米汤，莫要熬坏了身子。",
		},
		"gift_reply": "哎呀，正愁明早烧汤的松木不够干爽呢，你可真是贴心！",
		"stories": [
			"听过路行商说，沼泽深处的雾气带着苦草味，只有常年带草药包的旅人识得路。",
			"咱们营地刚搭起茅檐那会儿，风一吹就哗啦作响，如今瞧瞧这满街烟火，真像梦一样。",
			"橘猫蜜柑挑嘴得很，唯独对刚晒好的小鱼干挪不开步子，你可以去檐下逗逗它。",
		],
	},
	{
		"id": "blacksmith_genzo",
		"name": "源藏",
		"title": "炉火铁匠",
		"group": "匠师",
		"facility": "forge",
		"facility_label": "兵装炉坊",
		"villager_role": "blacksmith",
		"archetype": "man",
		"garment": "apron",
		"tunic": "383436",
		"accent": "99704e",
		"hat": "headband",
		"habitat": "Forge",
		"unlock_camp": 1,
		"talk_label": "问候炉火",
		"gift_label": "赠粗炼铁锭",
		"story_label": "请教锻艺",
		"gift_cost": {"iron": 3},
		"gift_name": "粗炼铁锭",
		"token_reward": {"gold": 15},
		"story_reward": {"gold": 12},
		"clue": "整日在兵装炉坊前挥锤锻铁，寒暄即可收录。",
		"bio": "话不多却从不熄火的老铁匠。额缠白布、身围厚皮围裙，锤声从清晨一直敲到日落，连深夜炭槽里都留着一线暗红余烬。",
		"bond_note": "「好刃不靠花哨纹饰，靠的是千锤百炼后还留得住一分韧劲。你带出来的旅团，便有这股子铁性。」",
		"habit": "白日守在铁砧旁火星四溅，起雨时麻利盖好炭窑退回檐下。",
		"greetings": {
			"clear": "火候正好！铁砧烧得透红，今天能打出三把好坯子。",
			"rain": "下雨天潮气重，铁胚容易生锈，我先把风箱压小歇一会儿。",
			"snow": "雪天反而好打铁，屋里炉火旺，外头雪花落到檐上滋滋作响。",
			"fog": "雾重看不清远山，不过盯着炉心这一寸火光就够了。",
			"summer_sun": "三伏天守着炭炉确实晒人，好在喝口凉井水又是一条好汉。",
			"rainbow": "难得停锤抬头看天，这道彩虹的颜色倒像淬火时的蓝紫回火纹。",
			"evening": "日头落了，该封炉留炭，明早一拉风箱火就又能起。",
			"late_night": "炉底还压着暗红炭火呢，夜里冷，靠近炉坊借点暖气吧。",
		},
		"gift_reply": "哼，这批铁锭质地扎实、杂质少，正好拿来给旅团试打新护手！",
		"stories": [
			"刀刃淬火最讲究听声——入水一刹若如松涛清脆，这把器物便成了一半。",
			"你瞧兵装坊屋檐虽未开门做买卖，可炉火一天未断，哪天真要开炉打造神兵也随时应手。",
			"小豆总爱趴在篱笆外数火星，我专门给铁砧侧加了块木挡板，免得烫着孩子。",
		],
	},
	{
		"id": "storyteller_soan",
		"name": "宗安翁",
		"title": "庭院说书长者",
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
		"talk_label": "拱手请安",
		"gift_label": "奉清茶一盏",
		"story_label": "听一段旧闻",
		"gift_cost": {"gold": 25},
		"gift_name": "清茶一盏",
		"token_reward": {"wood": 10},
		"story_reward": {"gold": 15},
		"clue": "常在本阵门前为孩童讲古说书，寒暄即可收录。",
		"bio": "须发银白的博学老者，一柄折扇、一根竹杖走遍旧日山川。如今定居本阵前院，天晴时便摇着折扇给小豆与路人讲起三境奇谈。",
		"bond_note": "「老夫记了一辈子旁人的功业，如今最盼着写进竹简的，是你们这座营地从一间茅屋长成城郭的岁月。」",
		"habit": "晴暖夏日撑素金遮阳伞，酷暑与狂风寒冬会早早回屋避寒，望夜喜出庭赏月。",
		"greetings": {
			"clear": "春风拂檐，正宜讲一段古。团长可有闲暇听老夫说上两句？",
			"rain": "雨打青瓦，最添古意。老夫正坐在廊下温茶，顺道整理旧年笔录。",
			"snow": "老骨头禁不住严霜冷雪，只在窗边看孩子们堆雪人，倒也快活。",
			"fog": "雾锁远峰，古人谓之山灵吐息，行军切莫急躁。",
			"summer_sun": "夏日骄阳似火，老夫撑起遮阳伞慢行两步，摇扇听蝉也是清福。",
			"rainbow": "虹霓贯空！旧书载雨霁见虹乃祥瑞之兆，连孩童都乐得直蹦呢。",
			"full_moon": "十五望夜月色如练，正是赏月论道的好时光。",
			"blood_moon": "赤月悬空，古历称此夜灵气凝结，星台上的秘银怕是要多生几分辉光。",
			"evening": "晚风渐凉，老夫收起折扇准备回屋点灯读书了。",
		},
		"gift_reply": "妙极，妙极！茶汤清亮回甘，今日这折旧闻老夫定要讲得格外精彩！",
		"stories": [
			"每逢十五望夜与赤月之宵，天象加护往往令营地星台凝聚更快，不妨多留意历书。",
			"远征途中遇见的异兽各有习性，多翻翻异闻图鉴，往往能看出几分破敌窍门。",
			"从前本阵门前只有三两过客，如今你看这来往推车担水的，已颇有小町气象了。",
		],
	},
	{
		"id": "shrine_kaede",
		"name": "枫",
		"title": "守阁巫女",
		"group": "町民",
		"facility": "achievements",
		"facility_label": "功绩绘马阁",
		"villager_role": "shrine_keeper",
		"archetype": "woman",
		"garment": "miko",
		"tunic": "f2ecde",
		"accent": "b53e2e",
		"hat": "ribbon",
		"habitat": "Shrine",
		"unlock_camp": 1,
		"talk_label": "轻声致意",
		"gift_label": "献净坛星尘",
		"story_label": "求一签寄语",
		"gift_cost": {"dust": 2},
		"gift_name": "净坛星尘",
		"token_reward": {"gold": 15},
		"story_reward": {"gold": 14},
		"clue": "身着白衣绯袴守候在功绩阁鸟居旁，寒暄即可收录。",
		"bio": "负责拂拭功绩阁绘马与记刻旅团功勋的清雅巫女。朱红发带在微风里轻轻飘动，无论晨曦还是夜灯下都从容守礼。",
		"bond_note": "「每一枚挂上木架的绘马，都刻着旅团一步步走来的印记。愿风雪与长夜，都温柔待你们。」",
		"habit": "晨扫鸟居石阶，夏日撑樱粉和纸遮阳伞，夏夜赏流萤、望夜立于阁前观月。",
		"greetings": {
			"clear": "安好。刚替功绩阁的木架拂去浮尘，今天阳光照在绘马上格外温润。",
			"rain": "细雨洗净了鸟居的朱漆，阁内香火正静，欢迎来檐下避雨。",
			"snow": "白雪映着朱红鸟居，是功绩阁一年里最清幽的景致。",
			"fog": "雾气漫过石灯笼时，阁前倒像浮在云端一般静谧。",
			"summer_sun": "盛夏正午日照灼人，撑起和纸阳伞慢行，心情也会随之澄明。",
			"rainbow": "看啊，彩虹恰好弯在功绩阁屋檐之上，真像天赐的一笔朱彩。",
			"fireflies": "夏夜的流萤飘过鸟居时，连灯笼的光都柔和了几分。",
			"evening": "晚灯点亮了，阁前清静，若有未领的功绩赏赐别忘了来取。",
		},
		"gift_reply": "好澄澈的星尘，用来净拭绘马阁的铜铃再合适不过了，多谢你。",
		"stories": [
			"功绩阁里除了明面上的功勋，还留着许多「秘闻」盲印，专赏出奇制胜的旅团。",
			"听说在望夜或风雨交加的日子出征获胜，绘马架上会悄悄显出一枚特别的旧印。",
			"清晨薄雾未散时，偶尔能看见琥珀摇着尾巴从鸟居下钻过去追落叶呢。",
		],
	},
	{
		"id": "child_komame",
		"name": "小豆",
		"title": "风车童子",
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
		"talk_label": "摸头打招呼",
		"gift_label": "递三色团子",
		"story_label": "一起玩风车",
		"gift_cost": {"gold": 15},
		"gift_name": "三色团子",
		"token_reward": {"wood": 10},
		"story_reward": {"gold": 10},
		"clue": "总在居所门前蹦跳玩耍的活泼孩童，寒暄即可收录。",
		"bio": "全营地最有朝气的小家伙。春天追樱瓣、夏天换上甚平举风车追流萤、冬天套上红棉袄裹着围巾团雪球，总是跟在柴犬琥珀后头满街跑。",
		"bond_note": "「等我再长高一截，也要背起木剑跟着团长去远征！在此之前，我先帮你把营地的风车都吹转起来！」",
		"habit": "晴天蹦跳嬉戏、雨后爱踩小水洼、看见彩虹会举起双手跳着欢呼；刮大风或夜深时乖乖回屋。",
		"greetings": {
			"clear": "团长团长！你看我跑得快不快，琥珀都快追不上我啦！",
			"rain": "呜哇下雨不能出去踩水洼了……等雨停我一定第一个冲出去看彩虹！",
			"snow": "下小雪啦！我戴好红围巾穿好棉袄了，咱们等会儿一起堆小雪人好不好？",
			"fog": "雾蒙蒙的，阿铃姐不让我跑太远，我就乖乖在门廊边转风车！",
			"summer_sun": "夏天的小风车转得呼呼响！等天黑了，我还想抓一只萤火虫照亮床头！",
			"rainbow": "哇——是七色大彩虹！！团长快看快看，它挂在天上好高呀！",
			"fireflies": "嘿咻！萤火虫飞到那边去啦！轻一点，别吓跑它们！",
			"evening": "阿铃姐喊我回家吃晚饭啦，明天白天再陪我玩哦！",
		},
		"gift_reply": "哇！是三色团子！粉的白的绿的我都最喜欢——谢谢团长！",
		"stories": [
			"我偷偷数过，居所屋顶下住着蜜柑，它晒太阳的时候尾巴尖会一晃一晃的！",
			"宗安爷爷讲的沼泽巨菇怪好大好吓人，不过有团长在，我一点儿也不怕！",
			"刚才我在路边捡到几枚圆滚滚的松果，偷偷藏在本阵台阶下当宝贝啦。",
		],
	},
	{
		"id": "watchman_tetsuzo",
		"name": "铁造",
		"title": "巡夜更夫",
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
		"talk_label": "问候巡夜",
		"gift_label": "赠防风松明",
		"story_label": "打听夜闻",
		"gift_cost": {"wood": 12},
		"gift_name": "防风松明",
		"token_reward": {"gold": 15},
		"story_reward": {"wood": 10},
		"clue": "深夜独行提灯击柝的守夜人，于邻里名录或深夜街头寒暄即可收录。",
		"bio": "白日歇息、深夜独挑暖黄油灯与木柝巡遍五处屋檐的寡言更夫。风雨再冷，只要非极端暴风，总能听见他笃笃安稳的击柝声。",
		"bond_note": "「整座营地睡熟的时候，听见一两声平静的打更，大伙儿梦里都安生。能替你们守夜，是铁造的本分。」",
		"habit": "深夜 00:00–05:00 提灯巡行全街，雨雪夜自动披草编蓑衣，赤月夜格外警觉。",
		"greetings": {
			"clear": "白天我多在厢房补觉，趁清闲给木柝上了点桐油，夜里敲着更脆亮。",
			"rain": "雨夜路滑，披上蓑衣戴好斗笠照样巡完一圈，放心。",
			"snow": "雪夜踩在积雪上咯吱响，反倒连屋顶结没结厚冰都听得一清二楚。",
			"meteors": "刚才巡到竞技场口，抬头撞见好几道流星划过北天，真稀罕。",
			"blood_moon": "今夜赤月挂天，我把木柝敲得密了些，巡遍五处门锁皆平安无恙。",
			"late_night": "天干物燥，小心火烛——团长这么晚还醒着？长街一切安宁，安心歇着吧。",
			"evening": "暮灯刚起，待会儿宵禁之后，长街就交给我来照看。",
		},
		"gift_reply": "上好的干松明，遇风不灭，这下大雾夜里也能照出十步远了，谢过团长！",
		"stories": [
			"夜里一时过后，各家窗火依次熄灭，只剩门牌与五盏街灯亮着，那光景最让人心安。",
			"有回流星雨落满半边天，连橘猫蜜柑都蹲在窗台上盯着看了半宿。",
			"强风暴雨时我也不会硬撑，先检查好门栓就回廊下避风——安全第一。",
		],
	},
	{
		"id": "pet_mikan",
		"name": "蜜柑",
		"title": "檐下橘猫",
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
		"talk_label": "轻抚下巴",
		"gift_label": "喂晒干小鱼",
		"story_label": "晒太阳打盹",
		"gift_cost": {"gold": 15},
		"gift_name": "晒干小鱼",
		"token_reward": {"gold": 12},
		"story_reward": {"gold": 15},
		"clue": "常在居所门廊暖檐下打盹伸懒腰的胖橘，轻抚即可收录。",
		"bio": "一身圆滚滚柑橘虎斑毛色的旅店常客。平日最爱眯起眼睛在居所木檐下晒日光浴，心情好时会竖起白尖尾巴蹭蹭路人的靴筒。",
		"bond_note": "「呼噜……呼噜……（它把毛茸茸的脑袋整个埋进你掌心，顺带把不知从哪儿叼来的亮晶晶小铜板推到你脚边。）」",
		"habit": "晴暖昼夜蜷在居所檐下小憩或缓步巡游，遇雨雪寒风会立刻钻回温暖室内。",
		"greetings": {
			"clear": "喵呜～（蜜柑眯起眼翻了个圆润的肚皮，轻轻甩了甩白尖尾巴。）",
			"rain": "咪……（它听见雨点打檐，缩在干爽门帘后头舔着前爪。）",
			"snow": "喵！（雪太冷啦，蜜柑把自己团成一只橘色汤圆烤着炉火。）",
			"summer_sun": "呼噜……（它找了块最凉快的檐阴摊成一张猫饼，耳朵微微一抖。）",
			"rainbow": "喵？（蜜柑仰着脑袋，好奇地盯着天边飘过的七彩光晕。）",
			"evening": "喵呜～（暖黄灯笼照在橘毛上，它满足地伸了个大大的懒腰。）",
		},
		"gift_reply": "喵嗷！！（蜜柑眼睛瞬间瞪圆，咔哧咔哧把小鱼干吃得干干净净，围着你转了两圈呼噜不停！）",
		"stories": [
			"蜜柑沿着瓦檐轻巧走了一圈，忽然跳下来，嘴里叼着一枚闪闪发亮的旧铜钱送给你！",
			"它慢悠悠踩着你的衣摆踏起奶来，暖融融的重量让人瞬间忘了旅途疲惫。",
			"听说蜜柑和柴犬琥珀表面互相装不熟，天冷时却会悄悄挨在门廊同一块暖阳里打盹。",
		],
	},
	{
		"id": "pet_kohaku",
		"name": "琥珀",
		"title": "庭院柴犬",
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
		"talk_label": "挠挠耳朵",
		"gift_label": "给耐咬皮绳",
		"story_label": "抛树枝嬉戏",
		"gift_cost": {"hide": 2},
		"gift_name": "耐咬皮绳",
		"token_reward": {"wood": 10},
		"story_reward": {"wood": 12},
		"clue": "系着红围巾在居所旁陪孩童奔跑的柴犬，互动即可收录。",
		"bio": "戴着朱红小领巾的赤色柴犬，尾巴永远蓬松地卷在背上。只要有人路过或是雨后现出彩虹，它便会原地蹦跶着摇起螺旋桨般的尾巴。",
		"bond_note": "「汪呜！（琥珀叼着最珍爱的小木枝一路小跑冲过来，把湿润的小鼻子轻轻顶在你手背上，满眼都是欢喜。）」",
		"habit": "晴天陪小豆满院子撒欢，连温和的小雪天也爱在雪里打滚；下雨或夜晚乖乖回屋睡觉。",
		"greetings": {
			"clear": "汪！汪！（琥珀竖起尖耳朵，卷尾巴摇得飞快，在你脚边转了个圈！）",
			"rain": "呜……（它把下巴搭在门槛上眼巴巴望着雨丝，等你摸摸头。）",
			"snow": "汪呜！！（雪花落在它鼻尖上，琥珀兴奋地在浅雪里一跳一跳地扑雪花！）",
			"summer_sun": "哈啊哈啊～（它吐着粉红小舌头在树荫下歇脚，看见你又立刻精神起来！）",
			"rainbow": "汪汪！（琥珀跟着小豆一起冲着彩虹蹦高高，红领巾一甩一甩的！）",
			"evening": "呜～（跑了一整天累啦，琥珀蜷在干草垫上轻轻摇了两下尾巴。）",
		},
		"gift_reply": "汪呜！！（琥珀高兴地叼起新皮绳甩来甩去，前爪欢快地拍着地面邀你拔河！）",
		"stories": [
			"你随手抛出一根松枝，琥珀箭一般冲出去，不到片刻竟顺带叼回了一捆整齐干木柴！",
			"琥珀把脑袋歪成四十五度认真听你说话，红领巾下的小铃铛叮当作响。",
			"每次远征队伍凯旋归来，总是琥珀第一个听见脚步声，提前冲到街口摇尾巴迎接。",
		],
	},
	{
		"id": "tea_maiden_hotaru",
		"name": "萤",
		"title": "茶屋花娘",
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
		"talk_label": "品茗闲谈",
		"gift_label": "赠花蜜琥珀",
		"story_label": "聆听茶道",
		"gift_cost": {"amber": 2},
		"gift_name": "花蜜琥珀",
		"token_reward": {"gold": 18},
		"story_reward": {"gold": 18},
		"clue": "营地扩建至 Lv.6 后现身于本阵茶亭，寒暄即可收录。",
		"bio": "随营地扩建而来、在本阵旁支起花茶席的温婉姑娘。发间插着椿花金簪，四季茶单从樱花煎茶换到秋桂焙茶，夏日更爱撑起淡粉和纸伞。",
		"bond_note": "「这一盏四时茶，春借落樱、夏借清风、秋借丹枫、冬借初雪。愿团长忙里偷闲时，总能在此喝上一口热茶。」",
		"habit": "晴日在本阵茶亭候客、夏日撑樱粉阳伞，夏夜赏流萤、望夜与长者同赏清辉。",
		"greetings": {
			"clear": "团长请坐，刚沏好的新茶正透着青香，不急着赶路便歇一盏茶的工夫吧。",
			"rain": "听雨煮茶最是清雅，雨声落进廊下，茶香反倒比晴日更绵长。",
			"snow": "雪天煮一壶炭火焙茶，配两块温热的粟米糕，最解寒意。",
			"summer_sun": "夏日日头明艳，我撑起樱粉和纸伞替茶席遮阴，还备了冷泡青茶呢。",
			"rainbow": "雨霁虹起，茶碗里竟也映进了一小段七彩天光，真美呀。",
			"fireflies": "流萤点点飞过茶亭时，真像替夏夜撒了一把碎金。",
		},
		"gift_reply": "好透亮的花蜜琥珀！融进新茶里定会带着温柔的草木甜香，谢谢团长！",
		"stories": [
			"我按节气记了整整一本茶录：清明前采嫩芽，立秋后焙老叶，和营地历书正好合拍。",
			"来茶亭歇脚的游侠们常说，咱们营地的四季风物比王都还要动人几分。",
			"夏天我替小豆糊了一把迷你小风车，结果他欢喜得整整绕着本阵跑了三圈。",
		],
	},
	{
		"id": "monk_genkai",
		"name": "玄海",
		"title": "云游行脚僧",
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
		"talk_label": "合十问禅",
		"gift_label": "奉沉香灵灰",
		"story_label": "听四境见闻",
		"gift_cost": {"ash": 2},
		"gift_name": "沉香灵灰",
		"token_reward": {"gold": 20},
		"story_reward": {"wood": 14},
		"clue": "营地扩建至 Lv.12 后驻锡功绩阁，寒暄即可收录。",
		"bio": "身披素袍、挂着云游见闻卷轴的老禅师。踏遍远征诸境后慕营地兴盛而来，常在功绩阁碑亭前静观风雪与古卷。",
		"bond_note": "「贫僧行脚半生，见过无数城寨兴衰。唯有心系邻里、善待一草一木一猫一犬之处，灯火方能长明。」",
		"habit": "晴日在功绩阁读碑行禅，望夜赏月静思，风雨严寒时于阁内抄录四境风物志。",
		"greetings": {
			"clear": "阿弥陀佛。清风徐来，营地气象日新，团长辛苦了。",
			"rain": "一雨滋万物，静听檐滴，亦是难得的清修光景。",
			"snow": "雪覆千山万物静，正是整理见闻卷轴的好时节。",
			"fog": "雾中行路不求疾，但求步步着实，治营亦如是。",
			"rainbow": "虚空生彩霓，来去皆无碍，见之令人心生欢喜。",
			"full_moon": "明月照大千，今夜清辉遍洒营地，殊胜难得。",
		},
		"gift_reply": "善哉，此沉香灵灰清正安神，夜里抄经点上一撮，满室皆宁。",
		"stories": [
			"贫僧曾在炼狱与虚空交界处见过异象，那些强敌虽猛，却皆畏阵型稳健之师。",
			"异闻图鉴不仅录魔物强弱，更记下此间邻里烟火——这才是旅团真正的根脉。",
			"若得空常与营地诸位邻里叙旧，彼此心气相通，连漫长挂机岁月也会温柔许多。",
		],
	},
]


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in NPCS:
		ids.append(String(entry.id))
	return ids


static func npc_of(id: String) -> Dictionary:
	for entry in NPCS:
		if String(entry.id) == id:
			return entry
	return {}


static func is_known(id: String) -> bool:
	return not npc_of(id).is_empty()


static func role_to_npc_id(role_name: String) -> String:
	for entry in NPCS:
		if String(entry.villager_role) == role_name:
			return String(entry.id)
	# Also map traveling_monk to monk_genkai
	if role_name == "traveling_monk":
		return "monk_genkai"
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
	return block


static func entry_row(state: Dictionary, id: String) -> Dictionary:
	var block := ensure_state(state)
	var raw: Variant = block.entries.get(id, null)
	if raw is Dictionary:
		return raw
	return {"met": false, "bond": 0, "talks": 0, "gifts": 0, "stories": 0}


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


static func contextual_line(id: String, env := {}, verb := "talk", story_index := 0) -> String:
	var entry := npc_of(id)
	if entry.is_empty():
		return ""
	if verb == "gift":
		return String(entry.get("gift_reply", "多谢你的心意！"))
	if verb == "story":
		var stories: Array = entry.get("stories", [])
		if not stories.is_empty():
			return String(stories[posmod(story_index, stories.size())])
	var greetings: Dictionary = entry.get("greetings", {})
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
	if phase == "evening" and greetings.has("evening"):
		return String(greetings["evening"])
	return String(greetings.get("clear", "今日营地安好。"))


static func snapshot(state: Dictionary, camp_level: int, current_day: int) -> Dictionary:
	var block := ensure_state(state)
	var used_today := int(block.get("daily_tokens_used", 0)) if int(block.get("daily_tokens_day", 1)) == current_day else 0
	var items: Array = []
	var by_id := {}
	for entry in NPCS:
		var id := String(entry.id)
		var row := entry_row(state, id)
		var pts := int(row.get("bond", 0))
		var lvl := bond_level_for(pts)
		var unlocked := camp_level >= int(entry.unlock_camp)
		var cur_floor := int(BOND_THRESHOLDS[lvl])
		var nxt := next_threshold(lvl)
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
			"talks": int(row.get("talks", 0)),
			"gifts": int(row.get("gifts", 0)),
			"stories": int(row.get("stories", 0)),
			"talk_label": String(entry.talk_label),
			"gift_label": String(entry.gift_label),
			"story_label": String(entry.story_label),
			"gift_name": String(entry.gift_name),
			"gift_cost": (entry.gift_cost as Dictionary).duplicate(true),
			"gift_cost_text": cost_label(entry.gift_cost),
			"story_unlocked": lvl >= 1,
			"bond_note_unlocked": lvl >= 3,
			"clue": String(entry.clue),
			"bio": String(entry.bio),
			"bond_note": String(entry.bond_note),
			"habit": String(entry.habit),
		}
		items.append(data)
		by_id[id] = data
	return {
		"items": items,
		"by_id": by_id,
		"met_count": met_count(state),
		"total": NPCS.size(),
		"max_bond_level": max_bond_level(state),
		"total_interactions": total_interactions(state),
		"daily_tokens_remaining": maxi(0, DAILY_TOKEN_CAP - used_today),
	}
