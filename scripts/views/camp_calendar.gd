extends RefCounted

## 营地专属历法：从建营第 1 日起算第 1 年，一年四季（春/夏/秋/冬），每季固定 30 日，无星期。
const SEASONS := ["春季", "夏季", "秋季", "冬季"]
const DAYS_PER_SEASON := 30
const SEASONS_PER_YEAR := 4
const DAYS_PER_YEAR := DAYS_PER_SEASON * SEASONS_PER_YEAR # 120 日/年
const DAYS_PER_SOLAR_TERM := 5

## 二十四节气（每年 120 日，每节气 5 日；每季各 6 节气，含物候三候与营地风物微装扮）。
const SOLAR_TERMS := [
	# 春 (0..5)
	{"name": "立春", "season": 0, "hint": "东风解冻", "phenology": "东风解冻 · 蛰虫始振", "custom": "门插迎春梅枝", "decor": "plum", "major": true, "rain_bias": 0.85, "fog_bias": 1.10, "storm_bias": 0.45, "snow_bias": 0.30, "wind_bias": 1.05},
	{"name": "雨水", "season": 0, "hint": "初雨润土", "phenology": "獭祭鱼 · 草木萌动", "custom": "檐下听春雨", "decor": "plum", "major": false, "rain_bias": 1.35, "fog_bias": 1.25, "storm_bias": 0.70, "snow_bias": 0.10, "wind_bias": 0.95},
	{"name": "惊蛰", "season": 0, "hint": "春雷初动", "phenology": "桃始华 · 仓庚鸣", "custom": "微风试纸鸢", "decor": "kite", "major": false, "rain_bias": 1.15, "fog_bias": 0.95, "storm_bias": 1.40, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": "春分", "season": 0, "hint": "昼夜均分", "phenology": "玄鸟至 · 雷乃发声", "custom": "春昼放纸鸢", "decor": "kite", "major": true, "rain_bias": 1.00, "fog_bias": 1.00, "storm_bias": 1.00, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": "清明", "season": 0, "hint": "风轻景明", "phenology": "桐始华 · 虹始见", "custom": "踏青系彩鸢", "decor": "kite", "major": true, "rain_bias": 1.10, "fog_bias": 0.90, "storm_bias": 0.85, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": "谷雨", "season": 0, "hint": "春雨绵长", "phenology": "萍始生 · 戴胜降桑", "custom": "品新茶赏暮春", "decor": "plum", "major": false, "rain_bias": 1.45, "fog_bias": 1.15, "storm_bias": 1.15, "snow_bias": 0.0, "wind_bias": 0.90},
	# 夏 (6..11)
	{"name": "立夏", "season": 1, "hint": "晴暖初长", "phenology": "蝼蝈鸣 · 王瓜生", "custom": "檐角悬玻璃风铃", "decor": "wind_chime", "major": true, "rain_bias": 0.85, "fog_bias": 0.85, "storm_bias": 0.75, "snow_bias": 0.0, "wind_bias": 0.90},
	{"name": "小满", "season": 1, "hint": "夏云渐起", "phenology": "苦菜秀 · 麦秋至", "custom": "风铃听初夏", "decor": "wind_chime", "major": false, "rain_bias": 1.05, "fog_bias": 0.90, "storm_bias": 0.95, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": "芒种", "season": 1, "hint": "时雨溽湿", "phenology": "螳螂生 · 鵙始鸣", "custom": "煮梅挂风铃", "decor": "wind_chime", "major": false, "rain_bias": 1.40, "fog_bias": 1.10, "storm_bias": 1.15, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": "夏至", "season": 1, "hint": "白昼极永", "phenology": "鹿角解 · 蜩始鸣", "custom": "摇扇听风铃", "decor": "wind_chime", "major": true, "rain_bias": 1.05, "fog_bias": 0.80, "storm_bias": 1.25, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": "小暑", "season": 1, "hint": "伏热蒸腾", "phenology": "温风至 · 蟋蟀居宇", "custom": "纳凉听铃声", "decor": "wind_chime", "major": false, "rain_bias": 1.10, "fog_bias": 0.80, "storm_bias": 1.45, "snow_bias": 0.0, "wind_bias": 1.05},
	{"name": "大暑", "season": 1, "hint": "骤雨急雷", "phenology": "腐草为萤 · 大雨时行", "custom": "挥扇避伏暑", "decor": "wind_chime", "major": false, "rain_bias": 1.25, "fog_bias": 0.75, "storm_bias": 1.65, "snow_bias": 0.0, "wind_bias": 1.15},
	# 秋 (12..17)
	{"name": "立秋", "season": 2, "hint": "凉风初至", "phenology": "凉风至 · 白露生", "custom": "初秋晒新果", "decor": "persimmon", "major": true, "rain_bias": 0.95, "fog_bias": 1.00, "storm_bias": 0.90, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": "处暑", "season": 2, "hint": "余暑渐消", "phenology": "鹰乃祭鸟 · 天地始肃", "custom": "檐下晒秋实", "decor": "persimmon", "major": false, "rain_bias": 0.90, "fog_bias": 1.05, "storm_bias": 0.80, "snow_bias": 0.0, "wind_bias": 1.05},
	{"name": "白露", "season": 2, "hint": "晨露凝雾", "phenology": "鸿雁来 · 玄鸟归", "custom": "悬吊秋柿串", "decor": "persimmon", "major": false, "rain_bias": 0.85, "fog_bias": 1.55, "storm_bias": 0.55, "snow_bias": 0.0, "wind_bias": 0.90},
	{"name": "秋分", "season": 2, "hint": "天朗气清", "phenology": "雷始收声 · 水始涸", "custom": "檐廊晒红柿", "decor": "persimmon", "major": true, "rain_bias": 0.75, "fog_bias": 1.15, "storm_bias": 0.50, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": "寒露", "season": 2, "hint": "露寒林疏", "phenology": "鸿雁来宾 · 菊有黄华", "custom": "赏菊悬红柿", "decor": "persimmon", "major": false, "rain_bias": 0.85, "fog_bias": 1.30, "storm_bias": 0.45, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": "霜降", "season": 2, "hint": "浅霜落叶", "phenology": "豺乃祭兽 · 草木黄落", "custom": "霜前收秋柿", "decor": "persimmon", "major": true, "rain_bias": 0.70, "fog_bias": 1.25, "storm_bias": 0.40, "snow_bias": 0.0, "wind_bias": 1.25},
	# 冬 (18..23)
	{"name": "立冬", "season": 3, "hint": "朔风初肃", "phenology": "水始冰 · 地始冻", "custom": "门廊添炭火盆", "decor": "brazier", "major": true, "rain_bias": 0.50, "fog_bias": 1.10, "storm_bias": 0.35, "snow_bias": 0.85, "wind_bias": 1.20},
	{"name": "小雪", "season": 3, "hint": "初雪微霰", "phenology": "虹藏不见 · 闭塞成冬", "custom": "围炭炉温茶", "decor": "brazier", "major": false, "rain_bias": 0.25, "fog_bias": 1.05, "storm_bias": 0.30, "snow_bias": 1.20, "wind_bias": 1.15},
	{"name": "大雪", "season": 3, "hint": "彤云飞雪", "phenology": "鹖鴠不鸣 · 虎始交", "custom": "炭盆暖冬雪", "decor": "brazier", "major": false, "rain_bias": 0.10, "fog_bias": 0.95, "storm_bias": 0.40, "snow_bias": 1.50, "wind_bias": 1.25},
	{"name": "冬至", "season": 3, "hint": "长夜寒至", "phenology": "蚯蚓结 · 麋角解", "custom": "围炉温柚子汤", "decor": "yuzu_hearth", "major": true, "rain_bias": 0.10, "fog_bias": 0.95, "storm_bias": 0.30, "snow_bias": 1.35, "wind_bias": 1.10},
	{"name": "小寒", "season": 3, "hint": "冰坚风厉", "phenology": "雁北乡 · 鹊始巢", "custom": "炉火添薪防寒", "decor": "yuzu_hearth", "major": false, "rain_bias": 0.05, "fog_bias": 1.00, "storm_bias": 0.30, "snow_bias": 1.30, "wind_bias": 1.25},
	{"name": "大寒", "season": 3, "hint": "岁暮霜深", "phenology": "鸡乳 · 水泽腹坚", "custom": "腊月扫尘迎岁", "decor": "yuzu_hearth", "major": false, "rain_bias": 0.10, "fog_bias": 1.05, "storm_bias": 0.35, "snow_bias": 1.20, "wind_bias": 1.20},
]

## 八大岁时节假日（双轨触发：固定排入 120 日营历四季各 2 节 + 现实公历日期自动叠放）。
const FESTIVALS := [
	{
		"id": "new_year", "name": "元日新年", "short": "新年", "season": 0, "day": 1,
		"real_dates": [[1, 1], [1, 2], [1, 3]], "color": "b53a2a",
		"desc": "岁首立门松悬注连绳，全营红白垂幔迎春贺岁",
		"blessing": {"title": "贺岁迎春", "short": "金币 +12% · 木材 +12%", "gold_mult": 1.12, "wood_mult": 1.12, "metal_mult": 1.0, "material_mult": 1.0},
	},
	{
		"id": "hanami", "name": "花见樱祭", "short": "花见", "season": 0, "day": 15,
		"real_dates": [[4, 1], [4, 2], [4, 3], [4, 4], [4, 5]], "color": "c96c82",
		"desc": "春樱盛放满蹊，樱色灯笼与野宴红毡映满营街",
		"blessing": {"title": "樱下雅集", "short": "金币 +10% · 招贤微折", "gold_mult": 1.10, "wood_mult": 1.05, "metal_mult": 1.0, "material_mult": 1.0, "recruit_discount": 0.10},
	},
	{
		"id": "tanabata", "name": "星河七夕", "short": "七夕", "season": 1, "day": 7,
		"real_dates": [[7, 7]], "color": "4e6fa8",
		"desc": "翠竹悬五色许愿短册，夏夜星灯摇曳祈愿",
		"blessing": {"title": "星河祈愿", "short": "秘银 +12% · 材料 +10%", "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.12, "material_mult": 1.10},
	},
	{
		"id": "summer_matsuri", "name": "夏祭花火", "short": "夏祭", "season": 1, "day": 22,
		"real_dates": [[8, 13], [8, 14], [8, 15], [8, 16]], "color": "c74934",
		"desc": "红白祭灯与屋台沿街点亮，夜空绽放像素花火",
		"blessing": {"title": "夏祭盛典", "short": "金币 +12% · 材料 +10%", "gold_mult": 1.12, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.10},
	},
	{
		"id": "mid_autumn", "name": "中秋望月", "short": "中秋", "season": 2, "day": 15,
		"real_dates": [[9, 15], [9, 16], [9, 17]], "color": "c99234",
		"desc": "金秋满月当空，月见团子芒草台与玉兔灯映庭",
		"blessing": {"title": "月满秋实", "short": "秘银 +15% · 金币 +10%", "gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.0},
	},
	{
		"id": "halloween", "name": "万圣百鬼夜", "short": "万圣", "season": 2, "day": 28,
		"real_dates": [[10, 30], [10, 31]], "color": "cf7228",
		"desc": "南瓜灯映照深秋街巷，孩童戴巫帽提篮夜游讨糖",
		"blessing": {"title": "百鬼嘉年", "short": "材料 +15% · 金币 +10%", "gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.15},
	},
	{
		"id": "christmas", "name": "圣夜圣诞", "short": "圣诞", "season": 3, "day": 25,
		"real_dates": [[12, 24], [12, 25], [12, 26]], "color": "b5362e",
		"desc": "松柏点亮星顶彩灯与礼盒堆，全营戴红帽迎圣诞",
		"blessing": {"title": "圣夜馈赠", "short": "金币 +15% · 材料 +12%", "gold_mult": 1.15, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.12},
	},
	{
		"id": "new_years_eve", "name": "除夜岁末", "short": "除夜", "season": 3, "day": 30,
		"real_dates": [[12, 31]], "color": "b8442a",
		"desc": "岁末篝火映雪守岁，跨年烟火辞旧迎新",
		"blessing": {"title": "守岁迎新", "short": "金币/木材 +12% · 秘银 +10%", "gold_mult": 1.12, "wood_mult": 1.12, "metal_mult": 1.10, "material_mult": 1.0},
	},
]

## 四类周期特殊事件（按季避开大节稳定排布，并可在开发模式一键试看）。
const SPECIAL_EVENTS := [
	{
		"id": "caravan_market", "name": "行商集市", "short": "集市", "color": "b87d32",
		"desc": "远方商队入营支起彩棚货摊，居民围观采买好物",
		"blessing": {"title": "商队惠市", "short": "金币 +10% · 招贤微折", "gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.0, "recruit_discount": 0.12},
	},
	{
		"id": "lantern_night", "name": "天灯夜游", "short": "天灯", "color": "d48d36",
		"desc": "暮色降临暖金天灯冉冉升空，映亮夜色山峦",
		"blessing": {"title": "天灯寄福", "short": "秘银 +12% · 材料 +8%", "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.12, "material_mult": 1.08},
	},
	{
		"id": "bonfire_feast", "name": "篝火丰宴", "short": "丰宴", "color": "c4542e",
		"desc": "营地支起大锅篝火，众人围炉举杯共庆丰收",
		"blessing": {"title": "围炉丰宴", "short": "木材 +15% · 金币 +10%", "gold_mult": 1.10, "wood_mult": 1.15, "metal_mult": 1.0, "material_mult": 1.0},
	},
	{
		"id": "starlight_watch", "name": "星夜观象", "short": "观象", "color": "45648a",
		"desc": "夜空澄澈星河低垂，铜仪微光伴众人共观星象",
		"blessing": {"title": "观星悟道", "short": "秘银 +15% · 材料 +10%", "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.10},
	},
]

## 岁时节庆风物志目录（12 印：8 大节假日 + 4 类特殊事件，与天象 12 印并列收于御朱印帖）。
const OCCASIONS_CATALOG := [
	{"id": "new_year", "name": "元日新年", "kind": "festival", "hint": "春初门松注连绳，辞旧迎新"},
	{"id": "hanami", "name": "花见樱祭", "kind": "festival", "hint": "仲春樱灯毛毡，落花雅集"},
	{"id": "tanabata", "name": "星河七夕", "kind": "festival", "hint": "夏夜翠竹短册，星彩祈愿"},
	{"id": "summer_matsuri", "name": "夏祭花火", "kind": "festival", "hint": "红白祭灯屋台，夜空烟花"},
	{"id": "mid_autumn", "name": "中秋望月", "kind": "festival", "hint": "秋望团子芒草，玉兔金灯"},
	{"id": "halloween", "name": "万圣百鬼夜", "kind": "festival", "hint": "南瓜灯阵幽火，戴帽夜游"},
	{"id": "christmas", "name": "圣夜圣诞", "kind": "festival", "hint": "松柏彩灯礼盒，红帽迎雪"},
	{"id": "new_years_eve", "name": "除夜岁末", "kind": "festival", "hint": "守岁篝火钟声，跨年烟火"},
	{"id": "caravan_market", "name": "行商集市", "kind": "event", "hint": "商队彩棚货摊，熙攘采买"},
	{"id": "lantern_night", "name": "天灯夜游", "kind": "event", "hint": "暖金天灯升空，满城星火"},
	{"id": "bonfire_feast", "name": "篝火丰宴", "kind": "event", "hint": "围炉大锅欢宴，炊烟举杯"},
	{"id": "starlight_watch", "name": "星夜观象", "kind": "event", "hint": "清夜铜仪观星，银河低垂"},
]

const SHICHEN_LABELS := ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]

## 朔望月八相（与每季 30 日严格对齐：初一朔/新月、初八上弦、十五望/满月、廿三下弦）。
const MOON_PHASES := [
	{"id": 0, "name": "新月", "short": "朔", "alias": "朔 · 新月"},
	{"id": 1, "name": "蛾眉月", "short": "眉", "alias": "蛾眉月"},
	{"id": 2, "name": "上弦月", "short": "上弦", "alias": "上弦月"},
	{"id": 3, "name": "盈凸月", "short": "盈", "alias": "盈凸月"},
	{"id": 4, "name": "满月", "short": "望", "alias": "望 · 满月"},
	{"id": 5, "name": "亏凸月", "short": "亏", "alias": "亏凸月"},
	{"id": 6, "name": "下弦月", "short": "下弦", "alias": "下弦月"},
	{"id": 7, "name": "残月", "short": "残", "alias": "晦 · 残月"},
]

## 天象风物志目录（12 项可收录奇观与代表天象，低调记录于历书见闻）。
const PHENOMENA_CATALOG := [
	{"id": "rainbow", "name": "雨后彩虹", "hint": "阵雨初霁，午后斜阳穿云所见七色虹桥"},
	{"id": "fireflies", "name": "夏夜流萤", "hint": "晴暖静风之夏夜，庭院与草间萤火点点"},
	{"id": "meteors", "name": "新月流星", "hint": "朔月清朗之夜，高空偶有像素流星掠过"},
	{"id": "blood_moon", "name": "望夜赤月", "hint": "罕见跨季望夜，铜红月蚀辉映山峦营地"},
	{"id": "full_moon", "name": "清辉望月", "hint": "每季十五，满月银辉洒满本阵与居所"},
	{"id": "first_snow", "name": "初雪飞霰", "hint": "冬令霜寒，洁白雪花飘落屋檐瓦脊"},
	{"id": "thunderstorm", "name": "夏雷急雨", "hint": "疾风闪电与骤雨共振，檐下听雷"},
	{"id": "morning_mist", "name": "山岚晨雾", "hint": "破晓薄雾漫过林梢，近午渐霁放晴"},
	{"id": "dense_fog", "name": "浓雾漫山", "hint": "沉沉云雾漫过山腰屋檐，林间静谧深幽"},
	{"id": "hoarfrost", "name": "寒霜凝晶", "hint": "深秋寒冬清冽霜降，瓦脊草尖覆满银霜"},
	{"id": "sunshower", "name": "狐嫁晴雨", "hint": "斜阳穿雨洒金丝，常伴清透长虹"},
	{"id": "sleet", "name": "冻雨飞霰", "hint": "秋冬之交寒雨挟雪齐落，炉火愈暖"},
]

# List indices are stored in display preferences. Append new forecasts here.
# Sky = cloud cover, precipitation (+rain / -snow), mist.
# Storm = storm shading, hail, lightning. Odds = spring, summer, autumn, winter (%).
# Regime: 0=晴朗/微雾, 1=云阴, 2=轻降水, 3=强降水/雷暴.
const WEATHERS := [
	{"name": "晴天", "sky": Vector3.ZERO, "storm": Vector3.ZERO, "odds": Vector4i(24,28,31,19), "regime": 0, "warmth_amp": 1.6, "cool_offset": 0.0},
	{"name": "多云", "sky": Vector3(0.56,0,0), "storm": Vector3.ZERO, "odds": Vector4i(13,12,14,13), "regime": 1, "warmth_amp": -0.9, "cool_offset": -0.2},
	{"name": "小雨", "sky": Vector3(0.82,1,0.12), "storm": Vector3.ZERO, "odds": Vector4i(13,6,7,0), "regime": 2, "warmth_amp": -1.4, "cool_offset": -1.4},
	{"name": "薄雾", "sky": Vector3(0.5,0,1), "storm": Vector3.ZERO, "odds": Vector4i(7,2,9,7), "regime": 0, "warmth_amp": -0.8, "cool_offset": -0.7},
	{"name": "小雪", "sky": Vector3(0.78,-1,0.24), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,18), "regime": 2, "warmth_amp": -1.2, "cool_offset": -1.8},
	{"name": "雷阵雨", "sky": Vector3(0.98,2.1,0.38), "storm": Vector3(0.39,0,1), "odds": Vector4i(5,11,3,0), "regime": 3, "warmth_amp": -1.8, "cool_offset": -2.6},
	{"name": "大雨", "sky": Vector3(1,2.65,0.48), "storm": Vector3(0.18,0,0), "odds": Vector4i(4,8,3,0), "regime": 3, "warmth_amp": -2.0, "cool_offset": -3.0},
	{"name": "中雨", "sky": Vector3(0.92,1.62,0.23), "storm": Vector3(0.08,0,0), "odds": Vector4i(9,8,5,0), "regime": 2, "warmth_amp": -1.7, "cool_offset": -2.1},
	{"name": "冰雹", "sky": Vector3(0.96,0,0.14), "storm": Vector3(0.29,1,0), "odds": Vector4i(2,2,1,1), "regime": 3, "warmth_amp": -1.5, "cool_offset": -2.8},
	{"name": "飓风", "sky": Vector3(1,2.4,0.58), "storm": Vector3(1,0,0), "odds": Vector4i(0,2,1,0), "regime": 3, "warmth_amp": -2.2, "cool_offset": -3.2},
	{"name": "闪电", "sky": Vector3(0.85,0,0), "storm": Vector3(0.14,0,1), "odds": Vector4i(2,4,2,0), "regime": 3, "warmth_amp": -0.9, "cool_offset": -1.2},
	{"name": "大雪", "sky": Vector3(0.98,-2.6,0.66), "storm": Vector3(0.36,0,0), "odds": Vector4i(0,0,0,11), "regime": 3, "warmth_amp": -1.6, "cool_offset": -3.2},
	{"name": "阴天", "sky": Vector3(1,0,0.05), "storm": Vector3.ZERO, "odds": Vector4i(10,8,10,13), "regime": 1, "warmth_amp": -1.6, "cool_offset": -0.5},
	{"name": "浓雾", "sky": Vector3(0.76,0,1.85), "storm": Vector3.ZERO, "odds": Vector4i(5,2,6,5), "regime": 0, "warmth_amp": -1.1, "cool_offset": -1.2},
	{"name": "寒霜", "sky": Vector3(0.16,0,0.28), "storm": Vector3.ZERO, "odds": Vector4i(1,0,5,8), "regime": 0, "warmth_amp": 0.4, "cool_offset": -3.6, "frost": 1.0},
	{"name": "太阳雨", "sky": Vector3(0.32,0.88,0.14), "storm": Vector3.ZERO, "odds": Vector4i(4,7,2,0), "regime": 2, "warmth_amp": 0.8, "cool_offset": -0.4},
	{"name": "雨夹雪", "sky": Vector3(0.92,-0.65,0.44), "storm": Vector3(0.06,0,0), "odds": Vector4i(1,0,1,5), "regime": 2, "warmth_amp": -1.5, "cool_offset": -2.5, "rates": Vector2(0.85, 0.92)},
]
# Seasonal midpoint lows near 04:00 and highs near 16:00, in degrees Celsius.
const TEMPERATURE_RANGE := [Vector2(3, 19), Vector2(18, 32), Vector2(-2, 16), Vector2(-10, 6)]

const MAX_RAIN := 2.65
const MAX_SNOW := 2.6
const SECONDS_PER_DATE := 86400
const CYCLE := 1200.0
const MAX_OFFLINE_DAYS := 24
var origin := 0 # Developer day offset relative to earned game_seconds day (0 in normal play).
var season_override := -1
var weather_override := -1
var festival_override := "" # Empty = auto; or festival id (e.g. "christmas") for instant preview.
var event_override := "" # Empty = auto; or special event id (e.g. "caravan_market") for instant preview.
var real_world_festivals_enabled := true # Auto-overlay matching real-world system date (e.g. Dec 24-26 Christmas).
# Missing channels follow the almanac. Percentages and direction can be pinned separately.
var overrides := {}

static var _season_weather_cache: Dictionary = {}

## 连续全年气温曲线（0..120 营历年内连续日序），在四季中点精确过各季基准范围且跨季平滑无悬崖跳变。
static func annual_temperature_bounds(year_day_pos: float) -> Vector2:
	var wrapped := fposmod(year_day_pos, float(DAYS_PER_YEAR))
	var phi := (wrapped - 14.5) * TAU / float(DAYS_PER_YEAR)
	var mean := 10.25 + 2.0 * cos(phi) + 13.5 * sin(phi) - 1.25 * cos(2.0 * phi)
	var half_amp := 8.0 - 0.5 * cos(phi) - 0.5 * sin(phi) + 0.5 * cos(2.0 * phi)
	return Vector2(mean - half_amp, mean + half_amp)

static func _synoptic_temp_anomaly(day: int) -> float:
	# Multi-day reproducible warm/cold airmass wave (~6-day synoptic period).
	var block := floori(float(day - 1) / 6.0)
	var prev_shift := (float(posmod(hash(Vector2i(block - 1, 509)), 201)) / 100.0 - 1.0) * 2.4
	var curr_shift := (float(posmod(hash(Vector2i(block, 509)), 201)) / 100.0 - 1.0) * 2.4
	var t := float((day - 1) % 6) / 6.0
	return lerpf(prev_shift, curr_shift, smoothstep(0.0, 1.0, t))

## 计算营地实时温度：
## - 仅传 (season, minute) 时沿用四季中点基准日温曲线（兼容单元测试）；
## - 传入 day / weather / wind 时，叠加全年连续节气曲线、冷暖气团波及降水云层消光制冷。
static func temperature_at(season: int, minute: float, day := -1, weather := -1, wind := 0.0) -> float:
	var clamped_season := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var m := clampf(minute, 0.0, 1440.0)
	var warmth := 0.5 - 0.5 * cos((m - 240.0) * TAU / 1440.0)
	var bounds: Vector2
	var front_shift := 0.0
	if day >= 1:
		var d := date_dict(day)
		var eff_season := clamped_season if clamped_season != int(d.season) else int(d.season)
		var year_day_pos := float(eff_season * DAYS_PER_SEASON + (int(d.day) - 1)) + clampf(m / 1440.0, 0.0, 0.999)
		bounds = annual_temperature_bounds(year_day_pos)
		front_shift = _synoptic_temp_anomaly(day)
	else:
		bounds = TEMPERATURE_RANGE[clamped_season]
	var weather_delta := 0.0
	if weather >= 0 and weather < WEATHERS.size():
		var w: Dictionary = WEATHERS[weather]
		var amp: float = float(w.get("warmth_amp", 0.0))
		var cool: float = float(w.get("cool_offset", 0.0))
		weather_delta = cool + amp * (warmth - 0.35)
	var wind_mix := -absf(wind) * 0.45 * (0.3 + 0.7 * warmth) if weather >= 0 else 0.0
	return lerpf(bounds.x, bounds.y, warmth) + front_shift + weather_delta + wind_mix

## 体感温度：低温叠加强风产生风寒；炎热静风略显闷热。
static func feels_like_at(air_temp: float, wind_strength: float, weather := 0) -> float:
	var w_spd := clampf(absf(wind_strength), 0.0, 1.0)
	var wet_chill := -0.9 if weather in [2, 5, 6, 7, 8, 9] else (-0.4 if weather in [3, 4, 11] else 0.0)
	if air_temp <= 16.0:
		var cold_weight := clampf((16.0 - air_temp) / 24.0, 0.15, 1.0)
		return air_temp - w_spd * 4.8 * cold_weight + wet_chill
	if air_temp >= 25.0:
		var humid := 1.4 if weather in [1, 2, 5, 7, 12] else 0.7
		return air_temp + humid * (1.0 - w_spd * 0.75) - w_spd * 1.1
	return air_temp - w_spd * 1.3 + wet_chill * 0.5

## 查询某日的日最低温与日最高温范围 {min, max}，与 Hero 实时气温共用同一套模型。
func daily_temperature_bounds(day: int, apply_overrides := true) -> Vector2:
	var state := conditions(day, apply_overrides)
	var s := int(state.season)
	var w := int(state.weather)
	var morning_wind := absf(wind_at(day, 240.0))
	var afternoon_wind := absf(wind_at(day, 960.0))
	var t_low := temperature_at(s, 240.0, day, w, morning_wind)
	var t_high := temperature_at(s, 960.0, day, w, afternoon_wind)
	return Vector2(minf(t_low, t_high), maxf(t_low, t_high))

static func default_rates(weather: int) -> Vector2:
	var spec: Dictionary = WEATHERS[clampi(weather, 0, WEATHERS.size() - 1)]
	if spec.has("rates"):
		return spec.rates
	var amount: float = spec.sky.y
	return Vector2(maxf(amount, 0.0), maxf(-amount, 0.0))

func precipitation(weather: int) -> Vector2:
	var rates := default_rates(weather)
	if overrides.has("rain"):
		rates.x = overrides.rain * MAX_RAIN / 100.0
	if overrides.has("snow"):
		rates.y = overrides.snow * MAX_SNOW / 100.0
	return rates

func wind_at(day: int, minute: float) -> float:
	# Six reproducible wind periods per camp day; blend through calm when the wind turns.
	var period := day * 6 + floori(minute / 240.0)
	var blend := smoothstep(0.0, 45.0, fposmod(minute, 240.0))
	var previous := _period_wind(period - 1)
	var current := _period_wind(period)
	var natural := lerpf(previous, current, blend)
	var term := solar_term_at(day)
	var wind_mul := clampf(float(term.get("wind_bias", 1.0)), 0.75, 1.35)
	var strength := clampf(absf(natural) * wind_mul, 0.0, 1.0)
	if overrides.has("wind"):
		strength = overrides.wind * 0.01
	var direction: int = overrides.get("direction", 0 if natural < 0.0 else 1)
	return -strength if direction == 0 else strength

static func _period_wind(period: int) -> float:
	var roll := hash(Vector2i(period, 771))
	var strength := pow(posmod(roll, 101) * 0.01, 1.5)
	var direction := posmod(hash(Vector2i(period, 413)), 2)
	return -strength if direction == 0 else strength

## 1-based 营历总日数（从 0 秒起每 1200 秒 = 20 分钟推进 1 日，0 秒即第 1 年春季第 1 日 00:00）。
static func game_day(game_seconds: float) -> int:
	return 1 + floori(maxf(0.0, game_seconds) / CYCLE + 1.0e-6 / 1440.0)

## 0-based 周期计数（每 1200 秒进 1；与 00:00 跨日对齐）。
static func cycle_day(seconds: float) -> int:
	return floori(seconds / CYCLE + 1.0e-6 / 1440.0)

## 1-based 日数拆分为 {year, season (0..3), month (1..4), day (1..30), year_day (1..120)}。
static func date_dict(day_num: int) -> Dictionary:
	var zero := maxi(0, day_num - 1)
	var year := zero / DAYS_PER_YEAR + 1
	var season := (zero / DAYS_PER_SEASON) % SEASONS_PER_YEAR
	var day_in_season := (zero % DAYS_PER_SEASON) + 1
	var year_day := (zero % DAYS_PER_YEAR) + 1
	return {"year": year, "season": season, "month": season + 1, "day": day_in_season, "year_day": year_day}

static func solar_term_index(day_num: int, season_override_idx := -1) -> int:
	var d := date_dict(day_num)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	var local_term := clampi((int(d.day) - 1) / DAYS_PER_SOLAR_TERM, 0, 5)
	return s * 6 + local_term

static func solar_term_at(day_num: int, season_override_idx := -1) -> Dictionary:
	var d := date_dict(day_num)
	var idx := solar_term_index(day_num, season_override_idx)
	var base: Dictionary = SOLAR_TERMS[idx]
	var term_day := ((int(d.day) - 1) % DAYS_PER_SOLAR_TERM) + 1
	var entry := base.duplicate()
	entry["index"] = idx
	entry["term_day"] = term_day
	entry["is_first_day"] = term_day == 1
	return entry

## 按季节与日序返回日出/日落时刻与白昼时长：夏至白昼最长（约 05:05~19:15），冬至最短（约 07:05~16:55）。
static func sun_window_at(day_num: int, season_override_idx := -1) -> Dictionary:
	var d := date_dict(day_num)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	var year_day_pos := float(s * DAYS_PER_SEASON + (int(d.day) - 1))
	# Peak summer solstice near day 47 (夏至中段), winter solstice near day 107 (冬至中段).
	var summer_factor := sin((year_day_pos - 17.0) * TAU / float(DAYS_PER_YEAR))
	var half_span := 360.0 + summer_factor * 68.0 # ±68m around 6h half-day -> ~9.7h to 14.3h daylight
	var sunrise := 720.0 - half_span
	var sunset := 720.0 + half_span
	var sr := roundi(sunrise)
	var ss := roundi(sunset)
	return {
		"sunrise": sunrise,
		"sunset": sunset,
		"sunrise_text": "%02d:%02d" % [sr / 60, sr % 60],
		"sunset_text": "%02d:%02d" % [ss / 60, ss % 60],
		"daylight_hours": (sunset - sunrise) / 60.0,
	}

static func shichen_at(minute: float) -> Dictionary:
	var m := fposmod(minute, 1440.0)
	var idx := int(floori(fposmod(m + 60.0, 1440.0) / 120.0)) % 12
	var sub_min := fposmod(m + 60.0, 120.0)
	var half := "初" if sub_min < 60.0 else "正"
	var stem := String(SHICHEN_LABELS[idx])
	return {
		"index": idx,
		"name": stem + "时",
		"precise": stem + half,
	}


## 按营历日数（每季固定 30 日对齐一轮朔望月）计算真实月相：
## 初一 (day 1) = 0.00 新月(朔)；初八 (day 8) = 0.25 上弦月；十五 (day 15) = 0.50 满月(望)；廿三 (day 23) = 0.75 下弦月。
static func moon_phase_at(day_num: int) -> Dictionary:
	var d := date_dict(maxi(1, day_num))
	var dom := int(d.day) # 1..30
	var phase := 0.0
	if dom <= 8:
		phase = float(dom - 1) / 7.0 * 0.25
	elif dom <= 15:
		phase = 0.25 + float(dom - 8) / 7.0 * 0.25
	elif dom <= 23:
		phase = 0.50 + float(dom - 15) / 8.0 * 0.25
	else:
		phase = 0.75 + float(dom - 23) / 8.0 * 0.25
	phase = fposmod(phase, 1.0)
	var illumination := 0.5 * (1.0 - cos(phase * TAU))
	var phase_id := 0
	if dom == 1:
		phase_id = 0
	elif dom < 8:
		phase_id = 1
	elif dom == 8:
		phase_id = 2
	elif dom < 15:
		phase_id = 3
	elif dom == 15:
		phase_id = 4
	elif dom < 23:
		phase_id = 5
	elif dom == 23:
		phase_id = 6
	else:
		phase_id = 7
	var spec: Dictionary = MOON_PHASES[phase_id]
	var is_key := dom == 1 or dom == 8 or dom == 15 or dom == 23
	return {
		"phase": phase,
		"illumination": illumination,
		"id": phase_id,
		"name": String(spec.name),
		"short": String(spec.short),
		"alias": String(spec.alias),
		"is_key": is_key,
		"lunar_day": dom,
	}


## 北半球三维球面明暗界线评估：u∈[-1,1]（右正左负），v∈[-1,1]；返回 > 0 为受光面，<= 0 为暗面。
static func moon_lit_at(u: float, v: float, phase: float) -> float:
	var r2 := u * u + v * v
	if r2 > 1.0:
		return -2.0
	var z := sqrt(maxf(0.0, 1.0 - r2))
	var angle := fposmod(phase, 1.0) * TAU
	return u * sin(angle) - z * cos(angle)


## 严格天文日月运行评估：
## - 太阳：按当日真实日出→季节天顶（夏高 ~0.94 / 冬斜 ~0.48）→日落自东(0.08)向西(0.92)行进，并输出光线倾角 sun_slant。
## - 月亮：按真实月相滞后太阳（moon_hour = solar_hour - phase*24h）：满月 18:00 东升/子夜中天/06:00 西落；上弦午后升/黄昏中天/午夜落；下弦午夜升/清晨中天；晴朗白天处于地平线上时输出白昼淡月可见度 moon_day_vis。
static func celestial_at(day_num: int, season: int, minute: float) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var m := fposmod(minute, 1440.0)
	var sun := sun_window_at(safe_day, s)
	var sr := float(sun.sunrise)
	var ss := float(sun.sunset)
	var day_span := maxf(180.0, ss - sr)
	var year_day_pos := float(s * DAYS_PER_SEASON + (int(d.day) - 1))
	var summer_factor := sin((year_day_pos - 17.0) * TAU / float(DAYS_PER_YEAR))
	var sun_max_alt := lerpf(0.48, 0.94, 0.5 + 0.5 * summer_factor)

	var sun_x := 0.5
	var sun_alt := -0.45
	if m >= sr and m <= ss:
		var u_sun := clampf((m - sr) / day_span, 0.0, 1.0)
		sun_x = lerpf(0.08, 0.92, u_sun)
		sun_alt = sin(u_sun * PI) * sun_max_alt
	else:
		var night_span := maxf(180.0, 1440.0 - day_span)
		var elapsed_night := (m - ss) if m > ss else (m + 1440.0 - ss)
		var u_n := clampf(elapsed_night / night_span, 0.0, 1.0)
		sun_x = lerpf(0.92, 0.08, u_n)
		sun_alt = -sin(u_n * PI) * 0.48
	var sun_above := sun_alt > -0.02
	var sun_slant := clampf(((sun_x - 0.5) * 2.0) / maxf(0.32, maxf(sun_alt, 0.0) + 0.16), -1.85, 1.85)

	# 严格天文月行：月相每增 0.25，升落比太阳滞后 6 小时；满月冬高夏低。
	var moon := moon_phase_at(safe_day)
	var phase := float(moon.phase)
	var lum := float(moon.illumination)
	var moon_hour := fposmod(m / 60.0 - phase * 24.0, 24.0)
	var moon_max_alt := clampf(0.76 - 0.14 * summer_factor * cos(phase * TAU), 0.52, 0.92)
	var moon_x := 0.5
	var moon_alt := -0.45
	if moon_hour >= 6.0 and moon_hour <= 18.0:
		var u_m := clampf((moon_hour - 6.0) / 12.0, 0.0, 1.0)
		moon_x = lerpf(0.08, 0.92, u_m)
		moon_alt = sin(u_m * PI) * moon_max_alt
	else:
		var below_h := (moon_hour - 18.0) if moon_hour > 18.0 else (moon_hour + 6.0)
		var u_mb := clampf(below_h / 12.0, 0.0, 1.0)
		moon_x = lerpf(0.92, 0.08, u_mb)
		moon_alt = -sin(u_mb * PI) * 0.45
	var moon_above := moon_alt > -0.02
	var moon_day_vis := clampf(smoothstep(0.04, 0.22, moon_alt) * smoothstep(0.14, 0.42, lum), 0.0, 1.0)

	return {
		"sun_x": sun_x,
		"sun_alt": sun_alt,
		"sun_max_alt": sun_max_alt,
		"sun_above": sun_above,
		"sun_slant": sun_slant,
		"sun_deg": roundi(rad_to_deg(asin(clampf(sun_alt, -1.0, 1.0)))),
		"moon_x": moon_x,
		"moon_alt": moon_alt,
		"moon_above": moon_above,
		"moon_day_vis": moon_day_vis,
		"moon_hour": moon_hour,
		"moon_phase": phase,
		"moon_illumination": lum,
		"vector": Vector4(sun_x, sun_alt, moon_x, moon_alt),
	}


## 跨季罕见赤月（每 2 季一遇：如第 1 年夏/冬十五、第 2 年春/秋十五）。
static func is_blood_moon_day(day_num: int) -> bool:
	var d := date_dict(maxi(1, day_num))
	return int(d.day) == 15 and ((int(d.year) + int(d.season)) % 2 == 0)


## 日内微气候演进（每 20 分钟营历日内的 4 时段动态演变：晨雾午晴 / 午后阵雨 / 雨霁见虹 / 夜寒凝霜，配湿度与气压）。
static func intraday_profile(day_num: int, base_weather: int, season: int, minute: float) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var m := fposmod(minute, 1440.0)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(base_weather, 0, WEATHERS.size() - 1)
	var regime := int(WEATHERS[w].regime)
	var roll_mist := float(posmod(hash(Vector3i(safe_day, s, 4111)), 100)) / 100.0
	var roll_shower := float(posmod(hash(Vector3i(safe_day, s, 6197)), 100)) / 100.0

	var has_morning_mist := (w in [0, 1, 3]) and (s != 1) and (roll_mist < 0.38 or w == 3)
	var has_afternoon_shower := (w == 1) and (s in [0, 1, 2]) and roll_shower < 0.34
	var has_post_shower := has_afternoon_shower or (w in [2, 5, 7] and (roll_shower < 0.52 or safe_day % 4 == 0))

	var mist_boost := 0.0
	if has_morning_mist and m >= 270.0 and m <= 570.0:
		mist_boost = sin(PI * clampf((m - 270.0) / 300.0, 0.0, 1.0)) * (0.42 if w != 3 else 0.18)

	var shower_strength := 0.0
	if has_afternoon_shower and m >= 810.0 and m <= 975.0:
		shower_strength = sin(PI * clampf((m - 810.0) / 165.0, 0.0, 1.0))

	var post_shower := 0.0
	if has_post_shower and m >= 940.0 and m <= 1110.0:
		post_shower = sin(PI * clampf((m - 940.0) / 170.0, 0.0, 1.0))

	var diurnal_dry := 0.5 - 0.5 * cos((m - 240.0) * TAU / 1440.0)
	var base_hum := 0.44 if regime == 0 else (0.64 if regime == 1 else (0.84 if regime == 2 else 0.93))
	if w == 3:
		base_hum = 0.86
	var humidity := clampf(base_hum + (1.0 - diurnal_dry) * 0.14 + mist_boost * 0.20 + shower_strength * 0.24 - 0.08 * diurnal_dry, 0.24, 0.99)

	var base_p := 1020.0 if regime == 0 else (1012.0 if regime == 1 else (1004.0 if regime == 2 else 996.0))
	var wave_p := sin(float(safe_day) * 0.55 + float(s) * 1.4) * 5.0
	var pressure := roundi(clampf(base_p + wave_p - shower_strength * 4.0 + post_shower * 3.0, 990.0, 1030.0))
	var trend := "升" if (post_shower > 0.15 or (regime == 0 and wave_p > 1.2)) else ("降" if (shower_strength > 0.15 or regime >= 2 or wave_p < -1.8) else "稳")

	var t_night := temperature_at(s, 180.0, safe_day, w, 0.1)
	var has_frost := t_night <= 2.0 and regime <= 1
	var frost_now := clampf((2.0 - t_night) / 6.0, 0.25, 1.0) if (has_frost and (m >= 1320.0 or m <= 400.0)) else 0.0

	var pattern_tag := ""
	if has_post_shower:
		pattern_tag = "雨霁见虹"
	elif has_afternoon_shower:
		pattern_tag = "午后阵雨"
	elif has_frost:
		pattern_tag = "夜寒凝霜"
	elif has_morning_mist:
		pattern_tag = "晨雾午晴"

	return {
		"humidity": humidity,
		"pressure_hpa": pressure,
		"pressure_trend": trend,
		"mist_boost": mist_boost,
		"shower_strength": shower_strength,
		"post_shower": post_shower,
		"frost_now": frost_now,
		"has_morning_mist": has_morning_mist,
		"has_afternoon_shower": has_afternoon_shower,
		"has_post_shower": has_post_shower,
		"has_frost": has_frost,
		"pattern_tag": pattern_tag,
	}


## 实时天象奇观评估（雨后彩虹 / 夏夜流萤 / 新月流星 / 望夜赤月），返回给全局着色器、本阵、小人与风物志。
static func phenomena_at(day_num: int, season: int, weather: int, minute: float, wind := 0.0, temp := 12.0, daylight_x := -1.0) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, WEATHERS.size() - 1)
	var m := fposmod(minute, 1440.0)
	var dark := daylight_x
	if dark < 0.0:
		var ang := fposmod((m / 1440.0) - 0.5, 1.0) * TAU
		dark = (1.0 - cos(ang)) * 0.5
	var moon := moon_phase_at(safe_day)
	var intra := intraday_profile(safe_day, w, s, m)

	# 1. 雨后彩虹：阵雨/雨日午后 15:40..18:30 或太阳雨白天阳光穿雨
	var rainbow := 0.0
	if w == 15 and dark < 0.58:
		rainbow = clampf(0.90 * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)
	elif float(intra.post_shower) > 0.05 and dark < 0.58:
		rainbow = clampf(float(intra.post_shower) * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)

	# 2. 夏夜流萤：夏季晴/多云/薄雾、微风、干燥夜晚
	var fireflies := 0.0
	if s == 1 and dark >= 0.42 and (w in [0, 1, 3]) and absf(wind) < 0.55:
		fireflies = clampf(smoothstep(0.42, 0.72, dark) * (1.0 - clampf(absf(wind) * 1.4, 0.0, 0.75)), 0.0, 1.0)

	# 3. 新月流星：朔/残月低月光且晴朗/寒霜深空之夜
	var meteors := 0.0
	if float(moon.illumination) <= 0.16 and (w in [0, 14]) and dark >= 0.50:
		meteors = clampf(smoothstep(0.50, 0.80, dark) * (1.0 - float(moon.illumination) * 4.5), 0.0, 1.0)

	# 4. 望夜赤月：跨季罕见赤月满月之夜（晴/多云/薄雾/寒霜）
	var blood_moon := 0.0
	if is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14]) and dark >= 0.40:
		blood_moon = clampf(smoothstep(0.40, 0.72, dark), 0.0, 1.0)

	var active_ids: Array[String] = []
	if rainbow >= 0.18:
		active_ids.append("rainbow")
	if fireflies >= 0.20:
		active_ids.append("fireflies")
	if meteors >= 0.20:
		active_ids.append("meteors")
	if blood_moon >= 0.20:
		active_ids.append("blood_moon")
	if int(moon.id) == 4 and dark >= 0.45 and (w in [0, 1, 3, 14]):
		active_ids.append("full_moon")
	if w in [4, 11]:
		active_ids.append("first_snow")
	if w in [5, 10]:
		active_ids.append("thunderstorm")
	if w == 3 or float(intra.mist_boost) >= 0.18:
		active_ids.append("morning_mist")
	if w == 13:
		active_ids.append("dense_fog")
	if w == 14 or float(intra.frost_now) >= 0.45:
		active_ids.append("hoarfrost")
	if w == 15:
		active_ids.append("sunshower")
	if w == 16:
		active_ids.append("sleet")

	# 简短 4 字天象预报签（供历书单页展示当日最值得期待的天象）
	var highlight_tag := ""
	if is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14]):
		highlight_tag = "赤月奇观"
	elif w == 15:
		highlight_tag = "狐嫁晴雨"
	elif w == 14:
		highlight_tag = "寒霜凝晶"
	elif w == 13:
		highlight_tag = "浓雾漫山"
	elif w == 16:
		highlight_tag = "雨霰交加"
	elif float(intra.has_post_shower):
		highlight_tag = "雨霁见虹"
	elif int(moon.id) == 4:
		highlight_tag = "今夜望月"
	elif float(moon.illumination) <= 0.16 and (w in [0, 14]):
		highlight_tag = "新月流星"
	elif s == 1 and (w in [0, 1, 3]):
		highlight_tag = "夏夜流萤"
	else:
		highlight_tag = String(intra.pattern_tag)

	return {
		"rainbow": rainbow,
		"meteors": meteors,
		"blood_moon": blood_moon,
		"fireflies": fireflies,
		"vector": Vector4(rainbow, meteors, blood_moon, fireflies),
		"active_ids": active_ids,
		"highlight_tag": highlight_tag,
		"intraday": intra,
	}


static func festival_by_id(fid: String) -> Dictionary:
	if fid.is_empty():
		return {}
	for spec: Dictionary in FESTIVALS:
		if String(spec.id) == fid:
			return spec.duplicate(true)
	return {}


static func special_event_by_id(eid: String) -> Dictionary:
	if eid.is_empty():
		return {}
	for spec: Dictionary in SPECIAL_EVENTS:
		if String(spec.id) == eid:
			return spec.duplicate(true)
	return {}


## 检查现实系统公历日期是否命中节日彩蛋窗口（支持测试注入 real_date = {"month": 12, "day": 25}）。
static func real_world_festival_for_date(real_date: Dictionary = {}) -> Dictionary:
	var dt: Dictionary = real_date if not real_date.is_empty() else Time.get_date_dict_from_system()
	var m := int(dt.get("month", 0))
	var d := int(dt.get("day", 0))
	if m < 1 or d < 1:
		return {}
	for spec: Dictionary in FESTIVALS:
		var pairs: Array = spec.get("real_dates", [])
		for pair in pairs:
			if pair is Array and pair.size() >= 2 and int(pair[0]) == m and int(pair[1]) == d:
				var out := spec.duplicate(true)
				out["source"] = "real_world"
				return out
	return {}


## 查询 120 日营历中某日对应的固有节日（四季各 2 节）。
static func camp_festival_at(day_num: int, season_override_idx := -1) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	var dom := int(d.day)
	for spec: Dictionary in FESTIVALS:
		if int(spec.season) == s and int(spec.day) == dom:
			var out := spec.duplicate(true)
			out["source"] = "calendar"
			return out
	return {}


## 双轨节日解析：开发试看 > 营历固定节日 > 现实日期自动叠放。
func active_festival(day_num: int, apply_overrides := true, real_date: Dictionary = {}) -> Dictionary:
	if apply_overrides and not festival_override.is_empty():
		var forced := festival_by_id(festival_override)
		if not forced.is_empty():
			forced["source"] = "preview"
			return forced
	if apply_overrides and not event_override.is_empty():
		return {}
	var s_ovr := season_override if apply_overrides else -1
	var cal_fest := camp_festival_at(day_num, s_ovr)
	if not cal_fest.is_empty():
		return cal_fest
	if apply_overrides and real_world_festivals_enabled and origin == 0 and season_override < 0:
		return real_world_festival_for_date(real_date)
	return {}


## 查询 120 日营历中某日的周期性特殊事件（每季固定排布 2 场，永不与 8 大节假日撞日）。
static func camp_special_event_at(day_num: int, season_override_idx := -1, weather := -1) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	if not camp_festival_at(safe_day, s).is_empty():
		return {}
	var block := (safe_day - 1) / DAYS_PER_SEASON
	var dom := int(d.day)
	# Two deterministic non-festival windows per 30-day season: early (days 5..12) and late (days 18..26).
	var slot_a := 5 + posmod(hash(Vector3i(block, s, 311)), 8)
	if not camp_festival_at((block * DAYS_PER_SEASON) + slot_a, s).is_empty():
		slot_a = 10 if slot_a != 10 else 11
	var slot_b := 18 + posmod(hash(Vector3i(block, s, 617)), 9)
	if not camp_festival_at((block * DAYS_PER_SEASON) + slot_b, s).is_empty():
		slot_b = 20 if slot_b != 20 else 21
	var ev_idx := -1
	if dom == slot_a:
		ev_idx = posmod(block * 2 + s, SPECIAL_EVENTS.size())
	elif dom == slot_b:
		ev_idx = posmod(block * 2 + s + 2, SPECIAL_EVENTS.size())
	if ev_idx < 0:
		return {}
	var spec: Dictionary = SPECIAL_EVENTS[ev_idx]
	var eid := String(spec.id)
	# Outdoor sky-gazing / sky-lantern events naturally yield to severe storms; caravan/feast only yield to blizzard/hurricane/hail.
	if weather >= 0:
		if eid in ["lantern_night", "starlight_watch"] and weather in [5, 6, 8, 9, 11]:
			return {}
		if eid in ["caravan_market", "bonfire_feast"] and weather in [8, 9, 11]:
			return {}
	var out := spec.duplicate(true)
	out["source"] = "calendar"
	return out


func active_special_event(day_num: int, weather := -1, apply_overrides := true) -> Dictionary:
	if apply_overrides and not event_override.is_empty():
		var forced := special_event_by_id(event_override)
		if not forced.is_empty():
			forced["source"] = "preview"
			return forced
	if apply_overrides and not festival_override.is_empty():
		return {}
	var s_ovr := season_override if apply_overrides else -1
	return camp_special_event_at(day_num, s_ovr, weather)


## 纯正向「时令天时 / 岁时节庆」轻度祝福（所有倍率 >= 1.0，零负面惩罚）。
static func climate_blessing_at(day_num: int, season: int, weather: int, _minute := 720.0, festival_id := "", event_id := "") -> Dictionary:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, WEATHERS.size() - 1)
	var moon := moon_phase_at(safe_day)
	var term := solar_term_at(safe_day, s)

	var base := {
		"id": "",
		"title": "",
		"short": "",
		"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.0,
		"recruit_discount": 0.0,
	}
	if is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14]):
		base = {
			"id": "blood_moon_blessing",
			"title": "赤月映星",
			"short": "秘银 +25% · 金币 +10%",
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.25, "material_mult": 1.0,
		}
	elif int(moon.id) == 4:
		base = {
			"id": "full_moon_blessing",
			"title": "月华映星",
			"short": "秘银 +15% · 金币 +8%",
			"gold_mult": 1.08, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.0,
		}
	elif bool(term.is_first_day):
		base = {
			"id": "solar_term_blessing",
			"title": "%s启令" % String(term.name),
			"short": "金币/木材 +10%",
			"gold_mult": 1.10, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 15:
		base = {
			"id": "sunshower_blessing",
			"title": "狐嫁晴雨",
			"short": "金币 +12% · 木材 +10%",
			"gold_mult": 1.12, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 14:
		base = {
			"id": "hoarfrost_blessing",
			"title": "霜华凝露",
			"short": "材料 +12% · 秘银 +10%",
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.12,
		}
	elif w == 13:
		base = {
			"id": "dense_fog_blessing",
			"title": "雾锁林幽",
			"short": "木材 +10% · 秘银 +8%",
			"gold_mult": 1.0, "wood_mult": 1.10, "metal_mult": 1.08, "material_mult": 1.0,
		}
	elif w == 16:
		base = {
			"id": "sleet_blessing",
			"title": "雨霰淬炉",
			"short": "材料 +14% · 木材 +8%",
			"gold_mult": 1.0, "wood_mult": 1.08, "metal_mult": 1.0, "material_mult": 1.14,
		}
	elif w in [2, 7]:
		base = {
			"id": "rain_wood_blessing",
			"title": "雨润林木",
			"short": "木材 +12%",
			"gold_mult": 1.0, "wood_mult": 1.12, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w in [4, 11]:
		base = {
			"id": "snow_forge_blessing",
			"title": "瑞雪映炉",
			"short": "材料凝聚 +15%",
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.15,
		}
	elif w == 0:
		base = {
			"id": "clear_harvest_blessing",
			"title": "晴暖丰收",
			"short": "金币 +10%",
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.0,
		}

	var occ: Dictionary = festival_by_id(festival_id)
	if occ.is_empty() and festival_id.is_empty():
		occ = camp_festival_at(safe_day, s)
	if occ.is_empty():
		occ = special_event_by_id(event_id)
		if occ.is_empty() and event_id.is_empty():
			occ = camp_special_event_at(safe_day, s, w)
	if not occ.is_empty() and occ.has("blessing"):
		var ob: Dictionary = occ.blessing
		return {
			"id": "occasion_" + String(occ.id),
			"title": String(ob.get("title", occ.name)),
			"short": String(ob.get("short", "")),
			"gold_mult": minf(1.30, maxf(float(base.get("gold_mult", 1.0)), float(ob.get("gold_mult", 1.0))) + (0.04 if float(base.get("gold_mult", 1.0)) > 1.0 and float(ob.get("gold_mult", 1.0)) > 1.0 else 0.0)),
			"wood_mult": minf(1.30, maxf(float(base.get("wood_mult", 1.0)), float(ob.get("wood_mult", 1.0))) + (0.04 if float(base.get("wood_mult", 1.0)) > 1.0 and float(ob.get("wood_mult", 1.0)) > 1.0 else 0.0)),
			"metal_mult": minf(1.35, maxf(float(base.get("metal_mult", 1.0)), float(ob.get("metal_mult", 1.0))) + (0.04 if float(base.get("metal_mult", 1.0)) > 1.0 and float(ob.get("metal_mult", 1.0)) > 1.0 else 0.0)),
			"material_mult": minf(1.30, maxf(float(base.get("material_mult", 1.0)), float(ob.get("material_mult", 1.0))) + (0.04 if float(base.get("material_mult", 1.0)) > 1.0 and float(ob.get("material_mult", 1.0)) > 1.0 else 0.0)),
			"recruit_discount": clampf(maxf(float(base.get("recruit_discount", 0.0)), float(ob.get("recruit_discount", 0.0))), 0.0, 0.15),
		}
	return base

## 将 {year, season(0..3) 或 month(1..4), day(1..30)} 转为 1-based 营历总日数。
static func date_number(date: Dictionary) -> int:
	var year := maxi(1, int(date.get("year", 1)))
	var season := int(date.get("season", int(date.get("month", 1)) - 1))
	season = clampi(season, 0, SEASONS_PER_YEAR - 1)
	var day_in_season := clampi(int(date.get("day", 1)), 1, DAYS_PER_SEASON)
	return (year - 1) * DAYS_PER_YEAR + season * DAYS_PER_SEASON + day_in_season

static func format_short_date(day_num: int) -> String:
	var d := date_dict(day_num)
	return "%d-%d-%02d" % [int(d.year), int(d.season) + 1, int(d.day)]

static func format_date(day_num: int) -> String:
	var d := date_dict(day_num)
	return "第 %d 年 %s %d 日" % [int(d.year), SEASONS[int(d.season)], int(d.day)]

## 解析 "年-季-日"（如 "1-1-01"、"2-4-30"），季 1~4，日 1~30。
static func parse_date(value: String) -> Dictionary:
	var parts := value.strip_edges().split("-")
	if parts.size() != 3:
		return {}
	for part in parts:
		if part.is_empty() or not part.is_valid_int() or part.begins_with("+") or part.begins_with("-"):
			return {}
	var year := int(parts[0])
	var season_one := int(parts[1])
	var day := int(parts[2])
	if year < 1 or year > 9999 or season_one < 1 or season_one > SEASONS_PER_YEAR or day < 1 or day > DAYS_PER_SEASON:
		return {}
	return {"year": year, "season": season_one - 1, "month": season_one, "day": day}

static func _regime_transition_weight(prev_regime: int, next_regime: int) -> float:
	if prev_regime < 0:
		return 1.0
	var diff := absi(prev_regime - next_regime)
	if diff == 0:
		return 1.85 if prev_regime <= 2 else 1.15
	if diff == 1:
		return 1.35
	if diff == 2:
		return 0.55
	return 0.25

static func _term_weather_multiplier(weather_idx: int, term: Dictionary) -> float:
	match weather_idx:
		0:
			return 1.0
		1, 12:
			return 0.85 + 0.25 * float(term.get("rain_bias", 1.0))
		2, 6, 7:
			return float(term.get("rain_bias", 1.0))
		3:
			return float(term.get("fog_bias", 1.0))
		13:
			return float(term.get("fog_bias", 1.0)) * 1.15
		14:
			var tname := String(term.get("name", ""))
			if tname in ["寒露", "霜降", "小寒", "大寒"]:
				return 1.75
			if tname in ["立冬", "冬至", "小雪", "立春"]:
				return 1.25
			return 0.45
		15:
			return float(term.get("rain_bias", 1.0)) * 1.05
		16:
			return 0.45 * float(term.get("rain_bias", 1.0)) + 0.85 * float(term.get("snow_bias", 1.0))
		4, 11:
			return float(term.get("snow_bias", 1.0))
		5, 8, 9, 10:
			return float(term.get("storm_bias", 1.0))
	return 1.0

static func _season_weather_block(block_idx: int, season: int) -> PackedInt32Array:
	var key := Vector2i(block_idx, season)
	if _season_weather_cache.has(key):
		return _season_weather_cache[key]
	var seq := PackedInt32Array()
	seq.resize(DAYS_PER_SEASON)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(block_idx, season, 9277))
	var prev_weather := -1
	for i in DAYS_PER_SEASON:
		var term: Dictionary = SOLAR_TERMS[season * 6 + clampi(i / DAYS_PER_SOLAR_TERM, 0, 5)]
		var prev_regime := -1 if prev_weather < 0 else int(WEATHERS[prev_weather].regime)
		# Multi-day atmospheric moisture tide inside each 30-day season.
		var phase := rng.randf_range(-0.15, 0.15)
		var moisture := 0.5 + 0.5 * sin(float(i) * TAU / 9.5 + float(block_idx) * 1.7) + phase
		var total_w := 0.0
		var weights: Array[float] = []
		weights.resize(WEATHERS.size())
		for w_idx in WEATHERS.size():
			var base_odds := float(WEATHERS[w_idx].odds[season])
			if base_odds <= 0.0:
				weights[w_idx] = 0.0
				continue
			var regime := int(WEATHERS[w_idx].regime)
			var w := base_odds * _term_weather_multiplier(w_idx, term) * _regime_transition_weight(prev_regime, regime)
			if regime >= 2:
				w *= lerpf(0.60, 1.55, clampf(moisture, 0.0, 1.0))
			elif regime == 0:
				w *= lerpf(1.45, 0.65, clampf(moisture, 0.0, 1.0))
			weights[w_idx] = maxf(0.05, w)
			total_w += weights[w_idx]
		var roll := rng.randf() * total_w
		var chosen := 0
		for w_idx in WEATHERS.size():
			if weights[w_idx] <= 0.0:
				continue
			roll -= weights[w_idx]
			if roll <= 0.0:
				chosen = w_idx
				break
		seq[i] = chosen
		prev_weather = chosen
	if _season_weather_cache.size() > 64:
		_season_weather_cache.clear()
	_season_weather_cache[key] = seq
	return seq

func conditions(day: int, apply_overrides := true) -> Dictionary:
	var safe_day := maxi(1, day)
	var d := date_dict(safe_day)
	var season := season_override if apply_overrides else -1
	if season < 0:
		season = int(d.season)
	var weather := weather_override if apply_overrides else -1
	if weather < 0:
		var block := (safe_day - 1) / DAYS_PER_SEASON
		var seq := _season_weather_block(block, season)
		weather = int(seq[(safe_day - 1) % DAYS_PER_SEASON])
	var term := solar_term_at(safe_day, season)
	var sun := sun_window_at(safe_day, season)
	var moon := moon_phase_at(safe_day)
	var fest := active_festival(safe_day, apply_overrides)
	var ev := {} if not fest.is_empty() else active_special_event(safe_day, weather, apply_overrides)
	var occ_id := String(fest.get("id", ev.get("id", "")))
	var occ_name := String(fest.get("name", ev.get("name", "")))
	var occ_short := String(fest.get("short", ev.get("short", "")))
	var occ_kind := "festival" if not fest.is_empty() else ("event" if not ev.is_empty() else "")
	return {
		"day": safe_day,
		"year": int(d.year),
		"season_natural": int(d.season),
		"day_of_season": int(d.day),
		"year_day": int(d.year_day),
		"date": format_short_date(safe_day),
		"date_label": format_date(safe_day),
		"season": season,
		"weather": weather,
		"weather_name": String(WEATHERS[weather].name),
		"solar_term": int(term.index),
		"solar_term_name": String(term.name),
		"solar_term_day": int(term.term_day),
		"solar_term_hint": String(term.hint),
		"solar_term_phenology": String(term.get("phenology", "")),
		"solar_term_custom": String(term.get("custom", "")),
		"solar_term_decor": String(term.get("decor", "")),
		"solar_term_major": bool(term.get("major", false)),
		"festival": fest,
		"festival_id": String(fest.get("id", "")),
		"festival_name": String(fest.get("name", "")),
		"festival_short": String(fest.get("short", "")),
		"festival_source": String(fest.get("source", "")),
		"special_event": ev,
		"special_event_id": String(ev.get("id", "")),
		"special_event_name": String(ev.get("name", "")),
		"special_event_short": String(ev.get("short", "")),
		"occasion_id": occ_id,
		"occasion_name": occ_name,
		"occasion_short": occ_short,
		"occasion_kind": occ_kind,
		"sunrise": float(sun.sunrise),
		"sunset": float(sun.sunset),
		"sunrise_text": String(sun.sunrise_text),
		"sunset_text": String(sun.sunset_text),
		"moon_phase": float(moon.phase),
		"moon_illumination": float(moon.illumination),
		"moon_phase_id": int(moon.id),
		"moon_name": String(moon.name),
		"moon_short": String(moon.short),
		"moon_alias": String(moon.alias),
		"is_key_moon": bool(moon.is_key),
	}


## Shared night & late-night lights-out schedule (minute in 0..1439, building_stagger in 0..1):
## - Evening 18:00-22:30 (1080..1350): windows, plaques, streetlamps & forge all warmly lit.
## - Staggered lights-out 22:30-23:30 (1350..1410): buildings extinguish windows in sequence.
## - Late night 23:30-05:00 (1410..1440 & 0..300): ALL building windows dark (0.0);
##   only doorway plaques & streetlamps stay lit; forge hearth banks down to faint crimson embers (0.14).
## - Dawn wake-up 05:30+ (330..400): buildings gently stir/relight briefly before daylight takes over.
static func night_schedule(minute: float, building_stagger := 0.5) -> Dictionary:
	var m := fposmod(minute, 1440.0)
	var stagger := clampf(building_stagger, 0.0, 1.0)
	var dusk_on := smoothstep(1035.0, 1085.0, m)
	var out_start := 1350.0 + stagger * 46.0
	var out_end := out_start + 14.0
	var evening_win := dusk_on * (1.0 - smoothstep(out_start, out_end, m))
	var wake_start := 325.0 + (1.0 - stagger) * 14.0
	var dawn_win := smoothstep(wake_start, wake_start + 16.0, m) * (1.0 - smoothstep(365.0, 400.0, m)) * 0.62
	var window_lit := clampf(maxf(evening_win, dawn_win), 0.0, 1.0)
	var late_night := 0.0
	if m >= 1410.0 or m < 300.0:
		late_night = 1.0
	elif m >= 1350.0:
		late_night = smoothstep(1350.0, 1410.0, m)
	elif m < 330.0:
		late_night = 1.0 - smoothstep(300.0, 330.0, m)
	var night_stay := smoothstep(1035.0, 1085.0, m) if m >= 720.0 else (1.0 - smoothstep(345.0, 390.0, m))
	var plaque_lamp := night_stay * (1.0 - 0.06 * late_night)
	var street_lamp := smoothstep(1030.0, 1080.0, m) if m >= 720.0 else (1.0 - smoothstep(345.0, 390.0, m))
	var forge_hearth := 1.0
	if m >= 1362.0:
		forge_hearth = lerpf(1.0, 0.14, smoothstep(1362.0, 1398.0, m))
	elif m < 305.0:
		forge_hearth = 0.14
	elif m < 350.0:
		forge_hearth = lerpf(0.14, 1.0, smoothstep(305.0, 350.0, m))
	var phase := "day"
	if m >= 1410.0 or m < 300.0:
		phase = "late_night"
	elif m >= 1350.0:
		phase = "curfew"
	elif m >= 1080.0:
		phase = "evening"
	elif m >= 1030.0:
		phase = "dusk"
	elif m < 390.0:
		phase = "dawn"
	return {
		"minute": m,
		"window_lit": window_lit,
		"plaque_lamp": plaque_lamp,
		"street_lamp": street_lamp,
		"forge_hearth": forge_hearth,
		"late_night": late_night,
		"phase": phase,
	}


static func night_schedule_vec4(minute: float, building_stagger := 0.5) -> Vector4:
	var s := night_schedule(minute, building_stagger)
	return Vector4(float(s.window_lit), float(s.plaque_lamp), float(s.street_lamp), float(s.forge_hearth))


static func is_severe_weather(weather_id: int, rain_rate: float, snow_rate: float, storm: Vector3, wind_strength: float) -> bool:
	if absf(wind_strength) >= 0.75:
		return true
	if weather_id in [5, 6, 8, 9, 11]:
		return true
	if rain_rate >= 1.85 or snow_rate >= 1.65:
		return true
	if storm.y > 0.15 or storm.x >= 0.30 or (storm.z >= 0.50 and rain_rate > 0.35):
		return true
	return false
