extends RefCounted
## Extended 22-Resident Roster (bringing total to 36 = 1:1 with every CampVillagers resident & seasonal role),
## plus 12 Bespoke Festival/Event Moments, Extended Weather Moments, Sleep Profiles, and Shrine Venue Interactions.

const Catalog = preload("res://scripts/models/gameplay_catalog.gd")


static var EXTRA_NPCS: Array:
	get:
		return Catalog.table("camp_npcs", "extra", Catalog.EMPTY_ARRAY)

## 扩建 22 位邻里的个人天时共赏（每人 2 条，按人设挑选天象 / 天气；回礼沿用各自 moment_reward）。
static var EXTRA_MOMENTS: Dictionary:
	get:
		return Catalog.table("camp_npcs", "extra_moments", Catalog.EMPTY_DICTIONARY)

## 12 大节庆与特殊事件专属互动表（每节皆有独立手绘绘马图案、专属动作名、分性格台词、头饰与节庆回礼！）
static var FESTIVAL_MOMENTS: Dictionary:
	get:
		return Catalog.table("camp_npcs", "festival_moments", Catalog.EMPTY_DICTIONARY)

## 细化特殊天气共赏绘马（覆盖太阳雨、寒霜、冻雨、雷阵雨、浓雾、初雪、暴雪等全天气谱！）
static var WEATHER_MOMENTS: Dictionary:
	get:
		return Catalog.table("camp_npcs", "weather_moments", Catalog.EMPTY_DICTIONARY)

## 夜晚熟睡被叫醒时的专属怨念/迷糊台词（触发 -5 情谊扣减！）
static var WAKE_GRUMBLES: Dictionary:
	get:
		return Catalog.table("camp_npcs", "wake_grumbles", Catalog.EMPTY_DICTIONARY)

## 16 组营地活态邻里关系网（覆盖 28 位邻里）：同处一室触发静默日常气泡；每日随机 1-2 对亮起轻抉择微标（支持一方 +22 / 另一方吃醋 -3）。
static var SOCIAL_PAIRS: Array:
	get:
		return Catalog.table("camp_npcs", "social_pairs", Catalog.EMPTY_ARRAY)

## 四大派系「送行御守」护符配置（Lv.3+ 知交每日全营地择一请领，耗 1 茶兴，当日生效）。
static var CHARM_PROFILES: Dictionary:
	get:
		return Catalog.table("camp_npcs", "charm_profiles", Catalog.EMPTY_DICTIONARY)
