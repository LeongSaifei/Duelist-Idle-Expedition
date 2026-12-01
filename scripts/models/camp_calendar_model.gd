extends RefCounted

const Occasions = preload("res://scripts/models/occasion_catalog.gd")
static var SPECS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["camp_calendar_model.specs"])

## 营地专属历法：从建营第 1 日起算第 1 年，一年四季（春/夏/秋/冬），每季固定 30 日，无星期。
static var SEASONS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["camp_calendar_model.seasons"])
const DAYS_PER_SEASON := 30
const SEASONS_PER_YEAR := 4
const DAYS_PER_YEAR := DAYS_PER_SEASON * SEASONS_PER_YEAR # 120 日/年
const DAYS_PER_SOLAR_TERM := 5

## 二十四节气（每年 120 日，每节气 5 日；每季各 6 节气，含通俗时令说明与营地微装扮）。
static var SOLAR_TERMS := [
	# 春 (0..5)
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom"), "decor": "plum", "major": true, "rain_bias": 0.85, "fog_bias": 1.10, "storm_bias": 0.45, "snow_bias": 0.30, "wind_bias": 1.05},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_2"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_2"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_2"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_2"), "decor": "plum", "major": false, "rain_bias": 1.35, "fog_bias": 1.25, "storm_bias": 0.70, "snow_bias": 0.10, "wind_bias": 0.95},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_3"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_3"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_3"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_3"), "decor": "kite", "major": false, "rain_bias": 1.15, "fog_bias": 0.95, "storm_bias": 1.40, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_4"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_4"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_4"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_4"), "decor": "kite", "major": true, "rain_bias": 1.00, "fog_bias": 1.00, "storm_bias": 1.00, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_5"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_5"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_5"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_5"), "decor": "kite", "major": true, "rain_bias": 1.10, "fog_bias": 0.90, "storm_bias": 0.85, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_6"), "season": 0, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_6"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_6"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_6"), "decor": "plum", "major": false, "rain_bias": 1.45, "fog_bias": 1.15, "storm_bias": 1.15, "snow_bias": 0.0, "wind_bias": 0.90},
	# 夏 (6..11)
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_7"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_7"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_7"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_7"), "decor": "wind_chime", "major": true, "rain_bias": 0.85, "fog_bias": 0.85, "storm_bias": 0.75, "snow_bias": 0.0, "wind_bias": 0.90},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_8"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_8"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_8"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_8"), "decor": "wind_chime", "major": false, "rain_bias": 1.05, "fog_bias": 0.90, "storm_bias": 0.95, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_9"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_9"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_9"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_9"), "decor": "wind_chime", "major": false, "rain_bias": 1.40, "fog_bias": 1.10, "storm_bias": 1.15, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_10"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_10"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_10"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_10"), "decor": "wind_chime", "major": true, "rain_bias": 1.05, "fog_bias": 0.80, "storm_bias": 1.25, "snow_bias": 0.0, "wind_bias": 0.95},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_11"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_11"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_11"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_11"), "decor": "wind_chime", "major": false, "rain_bias": 1.10, "fog_bias": 0.80, "storm_bias": 1.45, "snow_bias": 0.0, "wind_bias": 1.05},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_12"), "season": 1, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_12"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_12"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_12"), "decor": "wind_chime", "major": false, "rain_bias": 1.25, "fog_bias": 0.75, "storm_bias": 1.65, "snow_bias": 0.0, "wind_bias": 1.15},
	# 秋 (12..17)
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_13"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_13"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_13"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_13"), "decor": "persimmon", "major": true, "rain_bias": 0.95, "fog_bias": 1.00, "storm_bias": 0.90, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_14"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_14"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_14"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_14"), "decor": "persimmon", "major": false, "rain_bias": 0.90, "fog_bias": 1.05, "storm_bias": 0.80, "snow_bias": 0.0, "wind_bias": 1.05},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_15"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_15"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_15"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_15"), "decor": "persimmon", "major": false, "rain_bias": 0.85, "fog_bias": 1.55, "storm_bias": 0.55, "snow_bias": 0.0, "wind_bias": 0.90},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_16"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_16"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_16"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_16"), "decor": "persimmon", "major": true, "rain_bias": 0.75, "fog_bias": 1.15, "storm_bias": 0.50, "snow_bias": 0.0, "wind_bias": 1.00},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_17"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_17"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_17"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_17"), "decor": "persimmon", "major": false, "rain_bias": 0.85, "fog_bias": 1.30, "storm_bias": 0.45, "snow_bias": 0.0, "wind_bias": 1.15},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_18"), "season": 2, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_18"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_18"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_18"), "decor": "persimmon", "major": true, "rain_bias": 0.70, "fog_bias": 1.25, "storm_bias": 0.40, "snow_bias": 0.0, "wind_bias": 1.25},
	# 冬 (18..23)
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_19"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_19"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_19"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_19"), "decor": "brazier", "major": true, "rain_bias": 0.50, "fog_bias": 1.10, "storm_bias": 0.35, "snow_bias": 0.85, "wind_bias": 1.20},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_20"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_20"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_20"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_20"), "decor": "brazier", "major": false, "rain_bias": 0.25, "fog_bias": 1.05, "storm_bias": 0.30, "snow_bias": 1.20, "wind_bias": 1.15},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_21"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_21"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_21"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_21"), "decor": "brazier", "major": false, "rain_bias": 0.10, "fog_bias": 0.95, "storm_bias": 0.40, "snow_bias": 1.50, "wind_bias": 1.25},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_22"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_22"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_22"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_22"), "decor": "yuzu_hearth", "major": true, "rain_bias": 0.10, "fog_bias": 0.95, "storm_bias": 0.30, "snow_bias": 1.35, "wind_bias": 1.10},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_23"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_23"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_23"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_23"), "decor": "yuzu_hearth", "major": false, "rain_bias": 0.05, "fog_bias": 1.00, "storm_bias": 0.30, "snow_bias": 1.30, "wind_bias": 1.25},
	{"name": GameText.almanac_ui("camp_calendar_model.solar_terms.name_24"), "season": 3, "hint": GameText.almanac_ui("camp_calendar_model.solar_terms.hint_24"), "phenology": GameText.almanac_ui("camp_calendar_model.solar_terms.phenology_24"), "custom": GameText.almanac_ui("camp_calendar_model.solar_terms.custom_24"), "decor": "yuzu_hearth", "major": false, "rain_bias": 0.10, "fog_bias": 1.05, "storm_bias": 0.35, "snow_bias": 1.20, "wind_bias": 1.20},
]

## 八大岁时节假日（双轨触发：固定排入 120 日营历四季各 2 节 + 现实公历日期自动叠放）。
static var FESTIVALS: Array = Occasions.calendar("festival")

## 四类周期特殊事件（按季避开大节稳定排布，并可在开发模式一键试看）。
static var SPECIAL_EVENTS: Array = Occasions.calendar("event")

## 岁时节庆目录（12 项：8 大节假日 + 4 类营地事件）。
static var OCCASIONS_CATALOG: Array = Occasions.ROWS

## 五大标志性连日天气（每季固定展开 3~4 天连贯天气变化，避开八大节假日）。
static var SYNOPTIC_SPELLS := [
	{
		"id": "sakura_blizzard", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard.short"), "season": 0, "start_day": 17,
		"weathers": [0, 0, 1], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard_3")],
		"color": "c96c82",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sakura_blizzard.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short"), "gold_mult": 1.12, "wood_mult": 1.08, "metal_mult": 1.0, "material_mult": 1.0},
	},
	{
		"id": "spring_mist", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist.short"), "season": 0, "start_day": 5,
		"weathers": [25, 23, 18], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist_3")],
		"color": "b8835a",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.spring_mist.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_6"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_6"), "gold_mult": 1.12, "wood_mult": 1.15, "metal_mult": 1.0, "material_mult": 1.0},
	},
	{
		"id": "plum_rain", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain.short"), "season": 1, "start_day": 11,
		"weathers": [23, 2, 7, 15], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain_3"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain_4")],
		"color": "4a7d6c",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.plum_rain.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_2"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_2"), "gold_mult": 1.0, "wood_mult": 1.15, "metal_mult": 1.0, "material_mult": 1.08},
	},
	{
		"id": "sultry_thunder", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder.short"), "season": 1, "start_day": 19,
		"weathers": [27, 19, 5], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder_3")],
		"color": "a45e32",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.sultry_thunder.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_7"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_7"), "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.16, "material_mult": 1.12},
	},
	{
		"id": "typhoon_transit", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit.short"), "season": 1, "start_day": 25,
		"weathers": [12, 9, 0], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit_3")],
		"color": "45668c",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.typhoon_transit.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_3"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_3"), "gold_mult": 1.12, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.0},
	},
	{
		"id": "autumn_chill", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill.short"), "season": 2, "start_day": 24,
		"weathers": [1, 14, 0], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill_3")],
		"color": "b36830",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.autumn_chill.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_4"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_4"), "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.14},
	},
	{
		"id": "winter_blizzard", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard.short"), "season": 3, "start_day": 11,
		"weathers": [12, 22, 26, 0], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard_3"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard_4")],
		"color": "4a6e8a",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.winter_blizzard.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_5"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_5"), "gold_mult": 1.0, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.16},
	},
	{
		"id": "rime_freeze", "name": GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze.name"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze.short"), "season": 3, "start_day": 20,
		"weathers": [13, 17, 24], "phases": [GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze_2"), GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze_3")],
		"color": "5c8ca6",
		"desc": GameText.almanac_ui("camp_calendar_model.synoptic_spells.rime_freeze.desc"),
		"blessing": {"title": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.title_8"), "short": GameText.almanac_ui("camp_calendar_model.synoptic_spells.blessing.short_8"), "gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.14},
	},
]

static var SHICHEN_LABELS: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["camp_calendar_model.shichen_labels"])

## 月相八相（每季 30 天一轮：第 1 天新月、第 8 天上弦月、第 15 天满月、第 23 天下弦月）。
static var MOON_PHASES := [
	{"id": 0, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias")},
	{"id": 1, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_2"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_2"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_2")},
	{"id": 2, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_3"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_3"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_3")},
	{"id": 3, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_4"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_4"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_4")},
	{"id": 4, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_5"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_5"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_5")},
	{"id": 5, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_6"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_6"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_6")},
	{"id": 6, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_7"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_7"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_7")},
	{"id": 7, "name": GameText.almanac_ui("camp_calendar_model.moon_phases.name_8"), "short": GameText.almanac_ui("camp_calendar_model.moon_phases.short_8"), "alias": GameText.almanac_ui("camp_calendar_model.moon_phases.alias_8")},
]

## 天象奇观目录（12 项可收录奇观与代表天气）。
static var PHENOMENA_CATALOG: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["camp_calendar_model.phenomena_catalog"])

# List indices are stored in display preferences. Append new forecasts here.
# Sky = cloud cover, precipitation (+rain / -snow), mist.
# Storm = storm shading, hail, lightning. Odds = spring, summer, autumn, winter (%).
# Regime: 0=晴朗/微雾, 1=云阴, 2=轻降水, 3=强降水/雷暴.
static var WEATHERS := [
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name"), "sky": Vector3.ZERO, "storm": Vector3.ZERO, "odds": Vector4i(15,16,17,12), "regime": 0, "warmth_amp": 1.6, "cool_offset": 0.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_2"), "sky": Vector3(0.56,0,0), "storm": Vector3.ZERO, "odds": Vector4i(9,8,10,8), "regime": 1, "warmth_amp": -0.9, "cool_offset": -0.2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_3"), "sky": Vector3(0.82,1,0.12), "storm": Vector3.ZERO, "odds": Vector4i(8,6,5,0), "regime": 2, "warmth_amp": -1.4, "cool_offset": -1.4},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_4"), "sky": Vector3(0.5,0,1), "storm": Vector3.ZERO, "odds": Vector4i(5,2,5,5), "regime": 0, "warmth_amp": -0.8, "cool_offset": -0.7},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_5"), "sky": Vector3(0.78,-1,0.24), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,10), "regime": 2, "warmth_amp": -1.2, "cool_offset": -1.8},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_6"), "sky": Vector3(0.98,2.1,0.38), "storm": Vector3(0.39,0,1), "odds": Vector4i(5,7,3,0), "regime": 3, "warmth_amp": -1.8, "cool_offset": -2.6},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_7"), "sky": Vector3(1,2.65,0.48), "storm": Vector3(0.18,0,0), "odds": Vector4i(4,8,3,0), "regime": 3, "warmth_amp": -2.0, "cool_offset": -3.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_8"), "sky": Vector3(0.92,1.62,0.23), "storm": Vector3(0.08,0,0), "odds": Vector4i(7,7,5,0), "regime": 2, "warmth_amp": -1.7, "cool_offset": -2.1},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_9"), "sky": Vector3(0.96,0,0.14), "storm": Vector3(0.29,1,0), "odds": Vector4i(2,2,1,1), "regime": 3, "warmth_amp": -1.5, "cool_offset": -2.8},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_10"), "sky": Vector3(1,2.4,0.58), "storm": Vector3(1,0,0), "odds": Vector4i(0,2,1,0), "regime": 3, "warmth_amp": -2.2, "cool_offset": -3.2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_11"), "sky": Vector3(0.85,0,0), "storm": Vector3(0.14,0,1), "odds": Vector4i(2,4,2,0), "regime": 3, "warmth_amp": -0.9, "cool_offset": -1.2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_12"), "sky": Vector3(0.98,-2.6,0.66), "storm": Vector3(0.36,0,0), "odds": Vector4i(0,0,0,9), "regime": 3, "warmth_amp": -1.6, "cool_offset": -3.2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_13"), "sky": Vector3(1,0,0.05), "storm": Vector3.ZERO, "odds": Vector4i(7,6,6,8), "regime": 1, "warmth_amp": -1.6, "cool_offset": -0.5},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_14"), "sky": Vector3(0.76,0,1.85), "storm": Vector3.ZERO, "odds": Vector4i(5,2,5,5), "regime": 0, "warmth_amp": -1.1, "cool_offset": -1.2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_15"), "sky": Vector3(0.16,0,0.28), "storm": Vector3.ZERO, "odds": Vector4i(1,0,5,6), "regime": 0, "warmth_amp": 0.4, "cool_offset": -3.6, "frost": 1.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_16"), "sky": Vector3(0.32,0.88,0.14), "storm": Vector3.ZERO, "odds": Vector4i(4,7,2,0), "regime": 2, "warmth_amp": 0.8, "cool_offset": -0.4},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_17"), "sky": Vector3(0.92,-0.65,0.44), "storm": Vector3(0.06,0,0), "odds": Vector4i(1,0,1,5), "regime": 2, "warmth_amp": -1.5, "cool_offset": -2.5, "rates": Vector2(0.85, 0.92)},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_18"), "sky": Vector3(0.28,0,0.68), "storm": Vector3.ZERO, "odds": Vector4i(0,0,1,6), "regime": 0, "warmth_amp": 0.2, "cool_offset": -4.2, "frost": 1.0, "rime": 1.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_19"), "sky": Vector3(0.24,0,0), "storm": Vector3.ZERO, "odds": Vector4i(6,4,6,4), "regime": 0, "warmth_amp": 1.1, "cool_offset": -0.5, "wind_floor": 0.64},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_20"), "sky": Vector3(0.14,0,0), "storm": Vector3.ZERO, "odds": Vector4i(0,7,0,0), "regime": 0, "warmth_amp": 2.6, "cool_offset": 3.4, "heat_haze": 1.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_21"), "sky": Vector3(0.95,1.35,0.42), "storm": Vector3(0.18,0,0), "odds": Vector4i(0,0,1,5), "regime": 2, "warmth_amp": -1.8, "cool_offset": -3.6, "frost": 0.85, "rime": 0.95, "rates": Vector2(1.35, 0.0)},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_22"), "sky": Vector3(0.42,0,0.34), "storm": Vector3.ZERO, "odds": Vector4i(4,0,5,0), "regime": 1, "warmth_amp": 0.5, "cool_offset": 0.4, "dust_haze": 1.0, "wind_floor": 0.46},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_23"), "sky": Vector3(1.0,-2.6,0.92), "storm": Vector3(0.68,0,0), "odds": Vector4i(0,0,0,6), "regime": 3, "warmth_amp": -2.0, "cool_offset": -4.6, "frost": 0.85, "rime": 0.55, "wind_floor": 0.86},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_24"), "sky": Vector3(0.76,0.92,0.88), "storm": Vector3.ZERO, "odds": Vector4i(7,5,3,0), "regime": 2, "warmth_amp": -1.2, "cool_offset": -1.0, "wind_cap": 0.28},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_25"), "sky": Vector3(0.86,-1.15,0.28), "storm": Vector3(0.14,0.52,0), "odds": Vector4i(1,0,4,6), "regime": 2, "warmth_amp": -1.4, "cool_offset": -2.6, "frost": 0.55, "rates": Vector2(0.0, 1.15)},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_26"), "sky": Vector3(0.20,0,0.72), "storm": Vector3.ZERO, "odds": Vector4i(7,0,7,0), "regime": 0, "warmth_amp": 1.4, "cool_offset": 0.2, "warm_mist": 1.0},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_27"), "sky": Vector3(1.0,-2.1,0.62), "storm": Vector3(0.52,0,0.88), "odds": Vector4i(0,0,0,4), "regime": 3, "warmth_amp": -1.9, "cool_offset": -3.8, "frost": 0.75, "rime": 0.40},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_28"), "sky": Vector3(0.88,0,0.36), "storm": Vector3(0.46,0,0.28), "odds": Vector4i(0,7,2,0), "regime": 1, "warmth_amp": 1.8, "cool_offset": 2.2, "sultry": 1.0, "wind_cap": 0.10},
	# 多年跨度稀世奇观天气（ID 28..32，odds=0 不稀释四季常规权重，由 rare_weather_at 跨年精准排程）
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_29"), "sky": Vector3(0.08,0,0.04), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,0), "regime": 0, "warmth_amp": -1.2, "cool_offset": -3.5, "rare_kind": 1},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_30"), "sky": Vector3(0.04,0,0.0), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,0), "regime": 0, "warmth_amp": 0.9, "cool_offset": -0.8, "rare_kind": 2},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_31"), "sky": Vector3(0.08,0,0.22), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,0), "regime": 0, "warmth_amp": 0.3, "cool_offset": -5.5, "frost": 1.0, "rime": 0.85, "rare_kind": 3},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_32"), "sky": Vector3(0.18,0,0.26), "storm": Vector3.ZERO, "odds": Vector4i(0,0,0,0), "regime": 0, "warmth_amp": 1.4, "cool_offset": 0.6, "wind_floor": 0.62, "warm_mist": 0.55, "rare_kind": 4},
	{"name": GameText.almanac_ui("camp_calendar_model.weathers.name_33"), "sky": Vector3(1.0,2.55,0.52), "storm": Vector3(0.86,0,1.0), "odds": Vector4i(0,0,0,0), "regime": 3, "warmth_amp": -1.6, "cool_offset": -2.2, "wind_floor": 0.72, "rare_kind": 5},
]
const REGULAR_WEATHER_COUNT := 28
const RARE_WEATHER_IDS := [28, 29, 30, 31, 32]
const RARE_WEATHER_SPECS := [
	{"id": 28, "key": "solar_eclipse", "rare_kind": 1, "every_years": 3, "first_year": 3, "season": 1, "day": 1, "color": "c89438"},
	{"id": 29, "key": "meteor_storm", "rare_kind": 2, "every_years": 2, "first_year": 2, "season": 2, "day": 1, "color": "5279b8"},
	{"id": 30, "key": "diamond_dust", "rare_kind": 3, "every_years": 3, "first_year": 3, "season": 3, "day": 27, "color": "7db2d4"},
	{"id": 31, "key": "sakura_gale", "rare_kind": 4, "every_years": 4, "first_year": 4, "season": 0, "day": 16, "color": "d46c86"},
	{"id": 32, "key": "crimson_tempest", "rare_kind": 5, "every_years": 5, "first_year": 5, "season": 1, "day": 29, "color": "b83a44"},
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
var prayer_mode := "" # "" | "sunny" (正挂晴天娃娃) | "rainy" (倒挂祈雨娃娃)
var prayer_target_day := 0 # 1-based camp day that this prayer gently nudges (always today + 1)
# Missing channels follow the almanac. Percentages and direction can be pinned separately.
var overrides := {}

var clock_offset_seconds := 0.0
var _gameplay_day := -1
var _gameplay_origin := 0
var _gameplay_sig := []
var _gameplay_context := {}


## ── 玩法气候联动查询（单源入口）───────────────────────────────────────────────
static func context_of(model: Variant) -> Dictionary:
	if model != null and "camp_calendar_context" in model:
		var ctx: Variant = model.camp_calendar_context
		if ctx is Dictionary:
			return ctx
	return {}


static func is_rare_weather(weather_idx: int) -> bool:
	return weather_idx in RARE_WEATHER_IDS


static func rare_weather_spec(weather_idx: int) -> Dictionary:
	for sp: Dictionary in RARE_WEATHER_SPECS:
		if int(sp.id) == weather_idx:
			var out := sp.duplicate(true)
			out["name"] = String(WEATHERS[weather_idx].name)
			return out
	return {}


static func rare_weather_by_key(key: String) -> Dictionary:
	for sp: Dictionary in RARE_WEATHER_SPECS:
		if String(sp.key) == key:
			var wid := int(sp.id)
			var out := sp.duplicate(true)
			out["name"] = String(WEATHERS[wid].name)
			return out
	return {}


## 多年跨度稀世奇观天气确定性排程（第 1 年零触发，第 2～5 年起按 2～5 年周期落位，与所有节庆/锋面/特殊事件/常规极光 0 冲突）。
static func rare_weather_at(day_num: int, season_override_idx := -1) -> int:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var year := int(d.year)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	var dom := int(d.day)
	for sp: Dictionary in RARE_WEATHER_SPECS:
		var first_y := int(sp.first_year)
		var every_y := int(sp.every_years)
		if year >= first_y and (year - first_y) % every_y == 0 and s == int(sp.season) and dom == int(sp.day):
			return int(sp.id)
	return -1


static func rare_weather_vector_at(weather_idx: int, minute: float, _sun: Dictionary, dark: float) -> Vector4:
	var w := clampi(weather_idx, 0, WEATHERS.size() - 1)
	var rk := float(WEATHERS[w].get("rare_kind", 0))
	if rk <= 0.0:
		return Vector4.ZERO
	var m := fposmod(minute, 1440.0)
	match int(rk):
		1:
			# 日食：白昼 09:30–16:30 渐入渐出，11:30–14:30 食甚（中心 13:00）
			var dist := absf(m - 780.0)
			var partial := 1.0 - smoothstep(130.0, 230.0, dist)
			var totality := 1.0 - smoothstep(45.0, 125.0, dist)
			var day_mask := 1.0 - smoothstep(0.55, 0.80, dark)
			var intensity := clampf(partial * day_mask, 0.0, 1.0)
			var phase := clampf(totality * day_mask, 0.0, 1.0)
			var baily := clampf(sin(clampf(partial - totality * 0.45, 0.0, 1.0) * PI), 0.0, 1.0)
			return Vector4(1.0, intensity, phase, baily)
		2:
			# 流星雨：暮色至深夜高密度星瀑，晴昼保留清朗天宇
			var night_pow := clampf(smoothstep(0.28, 0.66, dark), 0.0, 1.0)
			return Vector4(2.0, night_pow, night_pow, 0.85 * night_pow)
		3:
			# 钻石尘：全日极寒悬浮细冰晶，白昼高光日柱 + 夜间清冷月柱
			var sun_pillar := clampf(1.0 - dark * 0.72, 0.22, 1.0)
			return Vector4(3.0, 1.0, sun_pillar, 0.92)
		4:
			# 花吹雪：全日盛春绯云旋樱花瀑，白昼最明媚、夜间柔光飘瓣
			var bloom_glow := clampf(1.0 - dark * 0.42, 0.48, 1.0)
			return Vector4(4.0, 1.0, bloom_glow, 0.95)
		5:
			# 赤霞雷暴：全天赤紫超级雷云，16:30–18:30 暮间开隙必挂双虹
			var break_win := smoothstep(970.0, 1020.0, m) * (1.0 - smoothstep(1090.0, 1140.0, m))
			return Vector4(5.0, 1.0, break_win, 1.0 - break_win * 0.45)
	return Vector4.ZERO


static func next_rare_weather_after(day_num: int, max_days := 720) -> Dictionary:
	var start := maxi(1, day_num)
	for offset in range(0, maxi(1, max_days) + 1):
		var d_n := start + offset
		var rw := rare_weather_at(d_n)
		if rw >= 0:
			var sp := rare_weather_spec(rw)
			var dd := date_dict(d_n)
			sp["day_num"] = d_n
			sp["days_away"] = offset
			sp["year"] = int(dd.year)
			sp["season_name"] = String(SEASONS[int(dd.season)])
			sp["date"] = format_short_date(d_n)
			return sp
	return {}


static func rare_weathers_in_year(year_num: int) -> Array[Dictionary]:
	var y := maxi(1, year_num)
	var out: Array[Dictionary] = []
	for sp: Dictionary in RARE_WEATHER_SPECS:
		var first_y := int(sp.first_year)
		var every_y := int(sp.every_years)
		if y >= first_y and (y - first_y) % every_y == 0:
			var wid := int(sp.id)
			var s_idx := int(sp.season)
			var dom := int(sp.day)
			var d_n := (y - 1) * DAYS_PER_YEAR + s_idx * DAYS_PER_SEASON + dom
			var item := rare_weather_spec(wid)
			item["day_num"] = d_n
			item["year"] = y
			item["season_name"] = String(SEASONS[s_idx])
			item["date"] = format_short_date(d_n)
			out.append(item)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.day_num) < int(b.day_num))
	return out


static func weather_category_for(weather_idx: int) -> String:
	if weather_idx in [2, 5, 6, 7, 9, 15, 23, 32]:
		return "rain"
	if weather_idx in [3, 4, 8, 11, 13, 14, 16, 17, 20, 22, 24, 26, 30]:
		return "snow"
	return "sunny"


static func is_quench_weather(ctx: Dictionary) -> bool:
	if ctx.is_empty():
		return false
	var w := int(ctx.get("weather", 0))
	if w in [2, 3, 4, 5, 6, 7, 8, 9, 11, 14, 15, 16, 17, 19, 20, 22, 23, 24, 26, 27, 28, 30, 32]:
		return true
	var intra: Dictionary = ctx.get("intraday", {}) if ctx.get("intraday") is Dictionary else {}
	if w == 1 and float(intra.get("shower_strength", 0.0)) >= 0.20:
		return true
	if float(intra.get("frost_now", 0.0)) >= 0.35:
		return true
	var sp := String(ctx.get("spell_id", ""))
	if sp in ["plum_rain", "cold_snap"] and w != 0:
		return true
	var day_n := maxi(1, int(ctx.get("day", 1)))
	return is_blood_moon_day(day_n) and (w in [0, 1, 3, 14, 17, 18, 19, 25])


static func weather_resonance_matched(ctx: Dictionary, resonance: String) -> bool:
	if ctx.is_empty() or resonance.is_empty():
		return false
	var w := int(ctx.get("weather", 0))
	var sp := String(ctx.get("spell_id", ""))
	var phen: Dictionary = ctx.get("phenomena", {})
	var active_ids: Array = phen.get("active_ids", []) if phen is Dictionary else []
	var intra: Dictionary = ctx.get("intraday", {}) if ctx.get("intraday") is Dictionary else (phen.get("intraday", {}) if phen is Dictionary and phen.get("intraday") is Dictionary else {})
	match resonance:
		"rain":
			return w in [2, 5, 6, 7, 9, 15, 20, 23, 32] or (w == 1 and float(intra.get("shower_strength", 0.0)) >= 0.20) or (sp == "plum_rain" and w != 0)
		"night_celestial":
			var day_n := maxi(1, int(ctx.get("day", 1)))
			return bool(ctx.get("is_night", false)) or int(ctx.get("moon_phase_id", 0)) == 4 or is_blood_moon_day(day_n) or is_aurora_day(day_n) or w in [26, 28, 29] or active_ids.has("meteors") or active_ids.has("blood_moon") or active_ids.has("fireflies") or active_ids.has("aurora") or active_ids.has("solar_eclipse") or active_ids.has("meteor_storm")
		"sunny_rainbow":
			return w in [0, 15, 18, 19, 25, 31] or active_ids.has("rainbow") or active_ids.has("sunshower") or active_ids.has("sakura_gale")
		"snow_frost":
			return w in [3, 4, 8, 11, 13, 14, 16, 17, 20, 22, 24, 26, 30] or float(intra.get("frost_now", 0.0)) >= 0.35 or (sp == "cold_snap" and w != 0)
	return false


## 远征天时战利（纯正向）：雨/雪/风霜/夜战/锋面季候/祈晴祈雨/满月与赤月/多年稀世天气给予额外金币与木材加成；常规晴昼保持 0。
static func expedition_weather_bonus(ctx: Dictionary) -> Dictionary:
	if ctx.is_empty():
		return {"active": false, "gold_pct": 0.0, "wood_pct": 0.0}
	var w_idx := int(ctx.get("weather", 0))
	var day_n := maxi(1, int(ctx.get("day", 1)))
	var has_weather_bonus := (
		w_idx in [2, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32]
		or bool(ctx.get("is_night", false))
		or not String(ctx.get("spell_id", "")).is_empty()
		or bool(ctx.get("prayer_active", false))
		or int(ctx.get("moon_phase_id", 0)) == 4
		or is_blood_moon_day(day_n)
		or is_aurora_day(day_n)
	)
	if not has_weather_bonus:
		return {"active": false, "gold_pct": 0.0, "wood_pct": 0.0}
	var clim_bl: Dictionary = ctx.get("blessing", {})
	var cap := 0.35 if is_rare_weather(w_idx) else 0.25
	var g_pct := clampf(float(clim_bl.get("gold_mult", 1.0)) - 1.0, 0.0, cap) * 0.6
	var w_pct := clampf(float(clim_bl.get("wood_mult", 1.0)) - 1.0, 0.0, cap) * 0.6
	if g_pct < 0.001 and w_pct < 0.001:
		g_pct = 0.12 if is_rare_weather(w_idx) else 0.06
	return {"active": true, "gold_pct": g_pct, "wood_pct": w_pct}


## 从天气编号与可选日内微气候统一派生画窗大气参数（供历书预报、独立告知卡与场景预览共用）。
static func vista_atmosphere(weather_idx: int, intraday: Dictionary = {}) -> Dictionary:
	var w := clampi(weather_idx, 0, WEATHERS.size() - 1)
	var w_spec: Dictionary = WEATHERS[w]
	var rates := default_rates(w)
	var storm_v: Vector3 = w_spec.get("storm", Vector3.ZERO) if w_spec.get("storm") is Vector3 else Vector3.ZERO
	var sky_v: Vector3 = w_spec.get("sky", Vector3.ZERO) if w_spec.get("sky") is Vector3 else Vector3.ZERO
	var sh_rate := float(intraday.get("shower_strength", 0.0)) if w == 1 else 0.0
	var r_spec := rare_weather_spec(w)
	return {
		"rain": maxf(rates.x, sh_rate * 0.55),
		"snow": rates.y,
		"hail": float(storm_v.y),
		"mist": clampf(float(sky_v.z) + float(intraday.get("mist_boost", 0.0)), 0.0, 2.0),
		"frost": maxf(float(w_spec.get("frost", 0.0)), float(intraday.get("frost_now", 0.0))),
		"heat_haze": float(w_spec.get("heat_haze", 0.0)),
		"dust_haze": float(w_spec.get("dust_haze", 0.0)),
		"warm_mist": float(w_spec.get("warm_mist", 0.0)),
		"sultry": float(w_spec.get("sultry", 0.0)),
		"rime_glaze": float(w_spec.get("rime", 0.0)),
		"wind_floor": float(w_spec.get("wind_floor", 0.0)),
		"wind_cap": float(w_spec.get("wind_cap", 1.0)),
		"rare_kind": int(w_spec.get("rare_kind", 0)),
		"rare_key": String(r_spec.get("key", "")),
	}


static func effective_wind_for_weather(base_wind: float, weather_idx: int) -> float:
	var w := clampi(weather_idx, 0, WEATHERS.size() - 1)
	var spec: Dictionary = WEATHERS[w]
	var out := base_wind
	var floor_spd := float(spec.get("wind_floor", 0.0))
	if floor_spd > 0.0 and absf(out) < floor_spd:
		out = -floor_spd if out < 0.0 else floor_spd
	var cap_spd := float(spec.get("wind_cap", 1.0))
	if cap_spd < 1.0 and absf(out) > cap_spd:
		out = -cap_spd if out < 0.0 else cap_spd
	return out


static func season_progress_at(day_num: int, minute := 720.0) -> float:
	var d := date_dict(maxi(1, day_num))
	var frac := clampf(fposmod(minute, 1440.0) / 1440.0, 0.0, 1.0)
	return clampf((float(int(d.day) - 1) + frac) / float(DAYS_PER_SEASON), 0.0, 1.0)


## 无实例化轻量单日自然气候查询（供商铺日替货架等纯静态规则直接查当候天气/锋面/月相）。
static func daily_conditions_light(day_num: int) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var season := int(d.season)
	var block := (safe_day - 1) / DAYS_PER_SEASON
	var seq := _season_weather_block(block, season)
	var weather := int(seq[(safe_day - 1) % DAYS_PER_SEASON])
	var spell := synoptic_spell_at(safe_day, season)
	var moon := moon_phase_at(safe_day)
	return {
		"day": safe_day,
		"season": season,
		"weather": weather,
		"weather_category": weather_category_for(weather),
		"spell_id": String(spell.get("id", "")),
		"moon_phase_id": int(moon.id),
		"is_night": false,
		"phenomena": {},
	}


func apply_gameplay_settings(values: Dictionary, festival := "", event := "") -> void:
	var raw: Variant = values.get("camp_environment", {})
	var settings: Dictionary = raw if raw is Dictionary else {}
	var developer: bool = settings.get("developer", false) == true
	var offset: Variant = values.get("camp_clock_offset", 0.0)
	clock_offset_seconds = fposmod(float(offset), CYCLE) if (offset is float or offset is int) and is_finite(float(offset)) else 0.0
	var shift: Variant = settings.get("origin", 0)
	origin = shift if developer and shift is int and absi(shift) <= 120000 else 0
	if int(settings.get("calendar_version", 1)) < 2 and origin < -1000:
		origin = 0
	season_override = _override_index(settings.get("season"), SEASONS.size()) if developer else -1
	weather_override = _override_index(settings.get("weather"), WEATHERS.size()) if developer else -1
	festival_override = festival if developer else ""
	event_override = event if developer else ""
	restore_weather_prayer(settings.get("weather_prayer"))
	_gameplay_day = -1


static func _override_index(value: Variant, count: int) -> int:
	return value if value is int and value >= -1 and value < count else -1


func normalize_gameplay_origin(seconds: float) -> void:
	var base_day := game_day(maxf(0.0, seconds + clock_offset_seconds))
	if base_day + origin < 1:
		origin = 0
		_gameplay_day = -1


func gameplay_at(seconds: float) -> Dictionary:
	var eff_sec := maxf(0.0, seconds + clock_offset_seconds)
	var base_day := game_day(eff_sec)
	var effective_origin := origin if base_day + origin >= 1 else 0
	var day := base_day + effective_origin
	var minute := fposmod(eff_sec, CYCLE) / CYCLE * 1440.0
	var hour_bucket := clampi(floori(minute / 60.0), 0, 23)
	var sig := [day, effective_origin, hour_bucket, prayer_mode, prayer_target_day, season_override, weather_override, festival_override, event_override]
	if day != _gameplay_day or effective_origin != _gameplay_origin or sig != _gameplay_sig:
		var ctx := conditions(day, true, effective_origin)
		var sr := float(ctx.get("sunrise", 360.0))
		var ss := float(ctx.get("sunset", 1080.0))
		var dl := daylight_at_minute(minute, sr, ss)
		var s_idx := int(ctx.get("season", 0))
		var w_idx := int(ctx.get("weather", 0))
		var wind := effective_wind_for_weather(wind_at(day, minute, true), w_idx)
		var temp := temperature_at(s_idx, minute, day, w_idx, wind)
		var phen := phenomena_at(day, s_idx, w_idx, minute, wind, temp, dl.x)
		var intra: Dictionary = phen.get("intraday", {}) if phen is Dictionary and phen.get("intraday") is Dictionary else {}
		var w_cat := weather_category_for(w_idx)
		if w_idx == 1 and float(intra.get("shower_strength", 0.0)) >= 0.20:
			w_cat = "rain"
		ctx["minute"] = minute
		ctx["is_night"] = dl.x >= 0.5
		ctx["wind"] = wind
		ctx["temperature"] = temp
		ctx["intraday"] = intra
		ctx["weather_category"] = w_cat
		ctx["phenomena"] = phen
		ctx["quench_weather"] = is_quench_weather(ctx)
		_gameplay_context = ctx
		_gameplay_day = day
		_gameplay_origin = effective_origin
		_gameplay_sig = sig
	return _gameplay_context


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
	var wet_chill := -1.3 if weather in [22, 26] else (-1.1 if weather == 20 else (-0.9 if weather in [2, 5, 6, 7, 8, 9, 16, 23, 24] else (-0.75 if weather == 17 else (-0.6 if weather == 14 else (-0.4 if weather in [3, 4, 11, 13, 15] else 0.0)))))
	if air_temp <= 16.0:
		var cold_weight := clampf((16.0 - air_temp) / 24.0, 0.15, 1.0)
		return air_temp - w_spd * 4.8 * cold_weight + wet_chill
	if air_temp >= 25.0:
		var humid := 2.6 if weather == 27 else (2.2 if weather == 19 else (1.6 if weather == 23 else (1.4 if weather in [1, 2, 5, 7, 12, 13, 15] else 0.7)))
		return air_temp + humid * (1.0 - w_spd * 0.75) - w_spd * 1.1
	return air_temp - w_spd * 1.3 + wet_chill * 0.5

## 查询某日的日最低温与日最高温范围 {min, max}，与 Hero 实时气温共用同一套模型。
func daily_temperature_bounds(day: int, apply_overrides := true) -> Vector2:
	if apply_overrides and overrides.has("temperature"):
		var pinned := float(overrides.temperature)
		return Vector2(pinned, pinned)
	var state := conditions(day, apply_overrides)
	var s := int(state.season)
	var w := int(state.weather)
	var morning_wind := absf(wind_at(day, 240.0, apply_overrides))
	var afternoon_wind := absf(wind_at(day, 960.0, apply_overrides))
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

func wind_at(day: int, minute: float, apply_overrides := true) -> float:
	# Six reproducible wind periods per camp day; blend through calm when the wind turns.
	var period := day * 6 + floori(minute / 240.0)
	var blend := smoothstep(0.0, 45.0, fposmod(minute, 240.0))
	var previous := _period_wind(period - 1)
	var current := _period_wind(period)
	var natural := lerpf(previous, current, blend)
	var term := solar_term_at(day, season_override if apply_overrides else -1)
	var wind_mul := clampf(float(term.get("wind_bias", 1.0)), 0.75, 1.35)
	var strength := clampf(absf(natural) * wind_mul, 0.0, 1.0)
	if apply_overrides and overrides.has("wind"):
		strength = overrides.wind * 0.01
	var direction: int = overrides.get("direction", 0 if natural < 0.0 else 1) if apply_overrides else (0 if natural < 0.0 else 1)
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
	var half := GameText.camp_ui("camp_calendar_model.shichen_at.half") if sub_min < 60.0 else GameText.camp_ui("camp_calendar_model.shichen_at.half_2")
	var stem := String(SHICHEN_LABELS[idx])
	return {
		"index": idx,
		"name": stem + GameText.camp_ui("camp_calendar_model.shichen_at"),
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


## 隆冬极罕见寒夜极光（严冬新月/残月澄夜，每年 2 夜：冬季第 21 日与第 28 日）。
static func is_aurora_day(day_num: int) -> bool:
	var d := date_dict(maxi(1, day_num))
	return int(d.season) == 3 and (int(d.day) == 21 or int(d.day) == 28)


static func _natural_weather_at(day_num: int) -> int:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var block := (safe_day - 1) / DAYS_PER_SEASON
	var seq := _season_weather_block(block, int(d.season))
	return int(seq[(safe_day - 1) % DAYS_PER_SEASON])


## 日内微气候演进（每 20 分钟营历日内的 4 时段动态演变：晨雾午晴 / 午后阵雨 / 雨霁见虹 / 夜寒凝霜，配湿度与气压）。
## 确定性三段式日内天气演变弧线（晨 00:00–10:00 / 昼 10:00–16:30 / 暮夜 16:30–24:00）。
## 保持当日主天气 ID 稳定不变（兼容图鉴、账本与多日锋面），同时让真实营地与历书预报自然演绎变天节奏。
static func intraday_weather_arc(day_num: int, base_weather: int, season: int) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(base_weather, 0, WEATHERS.size() - 1)
	var roll := float(posmod(hash(Vector3i(safe_day, s, 8821)), 100)) / 100.0
	var morning := w
	var midday := w
	var evening := w
	var shifts: Array[Dictionary] = []

	if w == 25 and (s == 0 or s == 2):
		# 晴岚：晨起金桃山岚 → 午间晴朗 → 傍晚复起薄岚映晚霞
		morning = 25
		midday = 0
		evening = 25 if roll < 0.55 else 0
		shifts.append({"minute": 600.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		if evening != midday:
			shifts.append({"minute": 1020.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 27 and s == 1 and roll < 0.62:
		# 暑闷：晨间多云 → 午间暑闷压云 → 傍晚雷阵雨解暑
		morning = 1
		midday = 27
		evening = 5
		shifts.append({"minute": 630.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 990.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 19 and s == 1 and roll < 0.40:
		# 酷暑：晨晴 → 午酷暑 → 午后太阳雨（生虹）
		morning = 0
		midday = 19
		evening = 15
		shifts.append({"minute": 630.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 960.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 13 and (s == 2 or s == 3) and roll < 0.48:
		# 大雾：晨浓雾 → 午后转雾凇（冬）或薄雾（秋）→ 晚晴
		morning = 13
		midday = 17 if s == 3 else 3
		evening = 0
		shifts.append({"minute": 600.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 1020.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 4 and s == 3 and roll < 0.38:
		# 小雪：晨小雪 → 午霰雪 → 入夜大雪
		morning = 4
		midday = 24
		evening = 11
		shifts.append({"minute": 660.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 1080.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 23 and (s == 0 or s == 1) and roll < 0.44:
		# 烟雨：晨烟雨 → 午细雨 → 暮薄雾
		morning = 23
		midday = 2
		evening = 3
		shifts.append({"minute": 660.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 1050.0, "weather": evening, "name": String(WEATHERS[evening].name)})
	elif w == 1 and (s == 0 or s == 2) and roll < 0.30:
		# 多云：晨薄雾 → 昼多云 → 午后太阳雨
		morning = 3
		midday = 1
		evening = 15
		shifts.append({"minute": 570.0, "weather": midday, "name": String(WEATHERS[midday].name)})
		shifts.append({"minute": 960.0, "weather": evening, "name": String(WEATHERS[evening].name)})

	var has_arc := not shifts.is_empty()
	var chain: Array[String] = [String(WEATHERS[morning].name)]
	if midday != morning:
		chain.append(String(WEATHERS[midday].name))
	if evening != midday:
		chain.append(String(WEATHERS[evening].name))
	return {
		"has_arc": has_arc,
		"morning": morning,
		"midday": midday,
		"evening": evening,
		"shifts": shifts,
		"summary": " → ".join(PackedStringArray(chain)) if has_arc else String(WEATHERS[w].name),
	}


static func intraday_weather_at(day_num: int, base_weather: int, season: int, minute: float) -> int:
	var arc := intraday_weather_arc(day_num, base_weather, season)
	if not bool(arc.has_arc):
		return clampi(base_weather, 0, WEATHERS.size() - 1)
	var m := fposmod(minute, 1440.0)
	var cur := int(arc.morning)
	for sh: Dictionary in arc.shifts:
		if m >= float(sh.minute):
			cur = int(sh.weather)
	return cur


static func intraday_profile(day_num: int, base_weather: int, season: int, minute: float) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var m := fposmod(minute, 1440.0)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(base_weather, 0, WEATHERS.size() - 1)
	var regime := int(WEATHERS[w].regime)
	var roll_mist := float(posmod(hash(Vector3i(safe_day, s, 4111)), 100)) / 100.0
	var roll_shower := float(posmod(hash(Vector3i(safe_day, s, 6197)), 100)) / 100.0

	var has_morning_mist := (w in [0, 1, 3, 17, 23, 25]) and (s != 1 or w == 23) and (roll_mist < 0.38 or w in [3, 17, 23, 25])
	var has_afternoon_shower := (w == 1) and (s in [0, 1, 2]) and roll_shower < 0.34
	var has_post_shower := w == 15 or has_afternoon_shower or (w in [2, 5, 7, 23] and (roll_shower < 0.52 or safe_day % 4 == 0))

	var mist_boost := 0.0
	if has_morning_mist and m >= 270.0 and m <= 570.0:
		mist_boost = sin(PI * clampf((m - 270.0) / 300.0, 0.0, 1.0)) * (0.42 if w not in [3, 17] else 0.18)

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
	elif w == 13:
		base_hum = 0.94
	elif w == 14:
		base_hum = 0.72
	elif w == 15:
		base_hum = 0.78
	elif w == 17:
		base_hum = 0.88
	elif w == 18:
		base_hum = 0.40
	elif w == 19:
		base_hum = 0.58
	elif w == 20:
		base_hum = 0.91
	elif w == 21:
		base_hum = 0.28
	elif w == 22:
		base_hum = 0.88
	elif w == 23:
		base_hum = 0.94
	elif w == 24:
		base_hum = 0.76
	elif w == 25:
		base_hum = 0.72
	elif w == 26:
		base_hum = 0.90
	elif w == 27:
		base_hum = 0.86
	var humidity := clampf(base_hum + (1.0 - diurnal_dry) * 0.14 + mist_boost * 0.20 + shower_strength * 0.24 - 0.08 * diurnal_dry, 0.20, 0.99)

	var base_p := 1020.0 if regime == 0 else (1012.0 if regime == 1 else (1004.0 if regime == 2 else 996.0))
	if w == 13:
		base_p = 1013.0
	elif w == 17:
		base_p = 1024.0
	elif w == 19:
		base_p = 1007.0
	elif w == 20:
		base_p = 1003.0
	elif w in [22, 26]:
		base_p = 994.0
	elif w == 27:
		base_p = 1001.0
	elif w == 25:
		base_p = 1018.0
	var wave_p := sin(float(safe_day) * 0.55 + float(s) * 1.4) * 5.0
	var pressure := roundi(clampf(base_p + wave_p - shower_strength * 4.0 + post_shower * 3.0, 990.0, 1030.0))
	var trend := GameText.camp_ui("camp_calendar_model.intraday_profile.trend") if (post_shower > 0.15 or (regime == 0 and wave_p > 1.2)) else (GameText.camp_ui("camp_calendar_model.intraday_profile") if (shower_strength > 0.15 or regime >= 2 or wave_p < -1.8) else GameText.camp_ui("camp_calendar_model.intraday_profile_2"))

	var t_night := temperature_at(s, 180.0, safe_day, w, 0.1)
	var has_frost := w in [14, 17, 20] or (t_night <= 2.0 and regime <= 1)
	var frost_now := 1.0 if w in [14, 17] else (0.85 if w == 20 else (clampf((2.0 - t_night) / 6.0, 0.25, 1.0) if (has_frost and (m >= 1320.0 or m <= 400.0)) else 0.0))

	var pattern_tag := ""
	if has_post_shower:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag")
	elif has_afternoon_shower:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_2")
	elif has_frost:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_3")
	elif has_morning_mist:
		pattern_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag_4")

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


## 实时天象奇观评估（雨后彩虹 / 夏夜流萤 / 新月流星 / 望夜赤月 + 火烧云 / 日月晕 / 双虹 / 寒夜极光），返回给全局着色器、本阵、小人与风物志。
static func phenomena_at(day_num: int, season: int, weather: int, minute: float, wind := 0.0, temp := 12.0, daylight_x := -1.0) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, WEATHERS.size() - 1)
	var m := fposmod(minute, 1440.0)
	var sun := sun_window_at(safe_day, s)
	var dl_est := daylight_at_minute(m, float(sun.sunrise), float(sun.sunset))
	var dark := daylight_x if daylight_x >= 0.0 else dl_est.x
	var twilight := dl_est.y
	var moon := moon_phase_at(safe_day)
	var intra := intraday_profile(safe_day, w, s, m)

	# 1. 雨后彩虹：阵雨/雨日午后 15:40..18:30 或太阳雨白天阳光穿雨
	var rainbow := 0.0
	if w == 15 and dark < 0.58:
		rainbow = clampf(0.90 * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)
	elif float(intra.post_shower) > 0.05 and dark < 0.58:
		rainbow = clampf(float(intra.post_shower) * (1.0 - smoothstep(0.32, 0.58, dark)), 0.0, 1.0)

	# 2. 夏夜流萤：夏季晴/多云/薄雾/酷暑、微风、干燥夜晚
	var fireflies := 0.0
	if s == 1 and dark >= 0.42 and (w in [0, 1, 3, 19]) and absf(wind) < 0.55:
		fireflies = clampf(smoothstep(0.42, 0.72, dark) * (1.0 - clampf(absf(wind) * 1.4, 0.0, 0.75)), 0.0, 1.0)

	# 3. 新月流星：朔/残月低月光且晴朗/寒霜/雾凇/晴风/酷暑/晴岚深空之夜
	var meteors := 0.0
	if float(moon.illumination) <= 0.16 and (w in [0, 14, 17, 18, 19, 25]) and dark >= 0.50:
		meteors = clampf(smoothstep(0.50, 0.80, dark) * (1.0 - float(moon.illumination) * 4.5), 0.0, 1.0)

	# 4. 望夜赤月：跨季罕见赤月满月之夜（晴/多云/薄雾/寒霜/雾凇/晴风/酷暑/晴岚）
	var blood_moon := 0.0
	if is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]) and dark >= 0.40:
		blood_moon = clampf(smoothstep(0.40, 0.72, dark), 0.0, 1.0)

	# 5. 火烧云（朝霞 / 晚霞）：雨霁或湿润晴朗晨昏（静默诗意天象；晴岚晨昏格外绚烂）
	var afterglow := 0.0
	if twilight > 0.18 and (w in [0, 1, 15, 18, 19, 25]):
		var flare_roll := float(posmod(hash(Vector3i(safe_day, s, 8821)), 100)) / 100.0
		var afterglow_ok := w == 25 or bool(intra.has_post_shower) or w == 15 or float(intra.humidity) >= 0.54 or flare_roll < 0.46
		if afterglow_ok:
			var boost := 1.0 if (w == 25 or bool(intra.has_post_shower) or w == 15) else 0.78
			afterglow = clampf(smoothstep(0.18, 0.76, twilight) * boost, 0.0, 1.0)

	# 6. 日晕 / 月晕（风圈）：次日转雨雪前，日月外凝出淡彩冰晶光环（静默看天征兆）
	var halo := 0.0
	if w in [0, 1, 3, 14, 17, 18, 19, 25]:
		var tomorrow_w := _natural_weather_at(safe_day + 1)
		if tomorrow_w in [2, 4, 5, 6, 7, 8, 9, 11, 16, 20, 22, 23, 24, 26]:
			if dark < 0.45:
				halo = clampf(0.76 * (1.0 - smoothstep(0.24, 0.45, dark)), 0.0, 1.0)
			elif float(moon.illumination) >= 0.35 and dark >= 0.52:
				halo = clampf(0.82 * smoothstep(0.52, 0.80, dark) * smoothstep(0.32, 0.65, float(moon.illumination)), 0.0, 1.0)

	# 7. 双虹（霓）：强彩虹外侧浮现反色淡彩副虹（静默奇观）；赤霞雷暴暮间开隙必挂巨幅双虹
	if w == 29 and dark >= 0.35:
		meteors = maxf(meteors, clampf(smoothstep(0.35, 0.65, dark), 0.0, 1.0))
	if w == 32 and m >= 985.0 and m <= 1125.0:
		var break_r := smoothstep(985.0, 1020.0, m) * (1.0 - smoothstep(1090.0, 1125.0, m))
		rainbow = maxf(rainbow, break_r)
	var double_rainbow := clampf(smoothstep(0.48, 0.90, rainbow) * 0.88, 0.0, 1.0)
	if w == 32 and m >= 985.0 and m <= 1125.0:
		double_rainbow = maxf(double_rainbow, rainbow)

	# 8. 寒夜极光：隆冬极罕见澄澈寒夜，天际青绿紫微光流帘（接入居中立绘）
	var aurora := 0.0
	if s == 3 and is_aurora_day(safe_day) and (w in [0, 14, 17, 18]) and dark >= 0.48:
		aurora = clampf(smoothstep(0.48, 0.80, dark), 0.0, 1.0)

	var w_spec: Dictionary = WEATHERS[w]
	var rare_spec := rare_weather_spec(w)
	var rare_key := String(rare_spec.get("key", ""))
	var rare_kind := int(w_spec.get("rare_kind", 0))
	var rare_vec := rare_weather_vector_at(w, m, sun, dark)
	var s_prog := season_progress_at(safe_day, m)
	var heat_haze := clampf(
		float(w_spec.get("heat_haze", 0.0)) * (1.0 - smoothstep(0.28, 0.58, dark))
		+ (0.36 * (1.0 - smoothstep(0.24, 0.48, dark)) if (s == 1 and w == 0 and temp >= 29.0) else 0.0),
		0.0, 1.0
	)
	var sultry := clampf(float(w_spec.get("sultry", 0.0)), 0.0, 1.0)
	var dust_haze := clampf(float(w_spec.get("dust_haze", 0.0)), 0.0, 1.0)
	var warm_mist := clampf(float(w_spec.get("warm_mist", 0.0)), 0.0, 1.0)
	var rime_glaze := clampf(maxf(float(w_spec.get("rime", 0.0)), 0.42 if w == 14 else 0.0), 0.0, 1.0)
	# Signed microclimate channels: y (>0 heat_haze, <0 sultry); z (>0 dust_haze, <0 warm_mist)
	var micro_y := -sultry if sultry > 0.01 else heat_haze
	var micro_z := -warm_mist if warm_mist > 0.01 else dust_haze

	var active_ids: Array[String] = []
	if not rare_key.is_empty():
		active_ids.append(rare_key)
	if rainbow >= 0.18:
		active_ids.append("rainbow")
	if fireflies >= 0.20:
		active_ids.append("fireflies")
	if meteors >= 0.20:
		active_ids.append("meteors")
	if blood_moon >= 0.20:
		active_ids.append("blood_moon")
	if afterglow >= 0.35:
		active_ids.append("afterglow")
	if halo >= 0.35:
		active_ids.append("halo")
	if double_rainbow >= 0.35:
		active_ids.append("double_rainbow")
	if aurora >= 0.22:
		active_ids.append("aurora")
	if int(moon.id) == 4 and dark >= 0.45 and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		active_ids.append("full_moon")
	if w in [4, 11, 22, 24, 26]:
		active_ids.append("first_snow")
	if w in [5, 10, 26, 32]:
		active_ids.append("thunderstorm")
	if w in [3, 23, 25] or float(intra.mist_boost) >= 0.18:
		active_ids.append("morning_mist")
	if w == 13:
		active_ids.append("dense_fog")
	if w in [14, 17, 30] or float(intra.frost_now) >= 0.45:
		active_ids.append("hoarfrost")
	if w == 15:
		active_ids.append("sunshower")
	if w == 16:
		active_ids.append("sleet")

	# 简短天象提示（供历书展示当日最值得期待的天象）
	var highlight_tag := ""
	if w == 28:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_21")
	elif w == 29:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_22")
	elif w == 30:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_23")
	elif w == 31:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_24")
	elif w == 32:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_25")
	elif is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag")
	elif s == 3 and is_aurora_day(safe_day) and (w in [0, 14, 17, 18]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_9")
	elif w == 26:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_19")
	elif w == 22:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_15")
	elif w == 15:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_2")
	elif w == 17:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_10")
	elif w == 20:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_13")
	elif w == 23:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_16")
	elif w == 24:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_17")
	elif w == 25:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_18")
	elif w == 27:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_20")
	elif w == 19:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_12")
	elif w == 18:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_11")
	elif w == 21:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_14")
	elif w == 14:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_3")
	elif w == 13:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_4")
	elif w == 16:
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_5")
	elif bool(intra.has_post_shower):
		highlight_tag = GameText.camp_ui("camp_calendar_model.intraday_profile.pattern_tag")
	elif int(moon.id) == 4 and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_6")
	elif float(moon.illumination) <= 0.16 and (w in [0, 14, 17, 18, 19, 25]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_7")
	elif s == 1 and (w in [0, 1, 3, 19]):
		highlight_tag = GameText.camp_ui("camp_calendar_model.phenomena_at.highlight_tag_8")
	else:
		highlight_tag = String(intra.pattern_tag)

	return {
		"rainbow": rainbow,
		"meteors": meteors,
		"blood_moon": blood_moon,
		"fireflies": fireflies,
		"afterglow": afterglow,
		"halo": halo,
		"double_rainbow": double_rainbow,
		"aurora": aurora,
		"season_progress": s_prog,
		"heat_haze": heat_haze,
		"sultry": sultry,
		"dust_haze": dust_haze,
		"warm_mist": warm_mist,
		"rime_glaze": rime_glaze,
		"vector": Vector4(rainbow, meteors, blood_moon, fireflies),
		"ext_vector": Vector4(afterglow, halo, double_rainbow, aurora),
		"microclimate_vector": Vector4(s_prog, micro_y, micro_z, rime_glaze),
		"rare_vector": rare_vec,
		"rare_kind": rare_kind,
		"rare_key": rare_key,
		"active_ids": active_ids,
		"highlight_tag": highlight_tag,
		"intraday": intra,
	}


## 按季节真实日出/日落计算任意时刻（0..1440 分）的天色向量 Vector3(darkness, twilight, sun_side)，
## 与 CampDock.daylight_at 100% 同源，供历书风物画窗做零副作用的任意时辰天色预览。
static func daylight_at_minute(minute: float, sunrise_min := 360.0, sunset_min := 1080.0) -> Vector3:
	var m := fposmod(minute, 1440.0)
	var angle := fposmod((m / 1440.0) - 0.5, 1.0) * TAU
	if sunrise_min > 60.0 and sunset_min > sunrise_min + 120.0 and sunset_min < 1380.0:
		var half_day_am := maxf(60.0, 720.0 - sunrise_min)
		var half_day_pm := maxf(60.0, sunset_min - 720.0)
		if m >= sunrise_min and m <= 720.0:
			angle = -PI * 0.5 * (720.0 - m) / half_day_am
		elif m > 720.0 and m <= sunset_min:
			angle = PI * 0.5 * (m - 720.0) / half_day_pm
		elif m > sunset_min:
			angle = PI * 0.5 + PI * 0.5 * (m - sunset_min) / maxf(60.0, 1440.0 - sunset_min)
		else:
			angle = -PI + PI * 0.5 * m / sunrise_min
	var darkness := (1.0 - cos(angle)) * 0.5
	var twilight := 1.0 - smoothstep(0.0, 0.46, absf(darkness - 0.48))
	return Vector3(darkness, twilight, sin(angle))


## 扫描某营历日 00:00..24:00 全部可观测时段天象窗口（晨雾 / 午后阵雨 / 彩虹 / 流萤 / 流星 / 赤月），
## 供 24h 温差曲线绘制克制矿彩色带与悬停浮签提示。
static func daily_phenomenon_windows(day_num: int, season: int, weather: int, wind_hint := 0.15) -> Array[Dictionary]:
	var safe_day := maxi(1, day_num)
	var s := clampi(season, 0, SEASONS_PER_YEAR - 1)
	var w := clampi(weather, 0, WEATHERS.size() - 1)
	var sun := sun_window_at(safe_day, s)
	var sr := float(sun.sunrise)
	var ss := float(sun.sunset)
	const STEP := 15
	const SAMPLES := 96 # 24 * 4
	var scores := {}
	for sp: Dictionary in SPECS:
		var arr: Array[float] = []
		arr.resize(SAMPLES)
		arr.fill(0.0)
		scores[String(sp.id)] = arr

	var arr_bm: Array[float] = scores["blood_moon"]
	var arr_rb: Array[float] = scores["rainbow"]
	var arr_mt: Array[float] = scores["meteors"]
	var arr_ff: Array[float] = scores["fireflies"]
	var arr_sh: Array[float] = scores["shower"]
	var arr_ms: Array[float] = scores["morning_mist"]

	for idx in SAMPLES:
		var m := float(idx * STEP)
		var dl := daylight_at_minute(m, sr, ss)
		var ph := phenomena_at(safe_day, s, w, m, wind_hint, 12.0, dl.x)
		var intra: Dictionary = ph.get("intraday", {})
		arr_bm[idx] = float(ph.get("blood_moon", 0.0))
		arr_rb[idx] = float(ph.get("rainbow", 0.0))
		arr_mt[idx] = float(ph.get("meteors", 0.0))
		arr_ff[idx] = float(ph.get("fireflies", 0.0))
		arr_sh[idx] = float(intra.get("shower_strength", 0.0)) if w == 1 else 0.0
		arr_ms[idx] = float(intra.get("mist_boost", 0.0)) if (w in [0, 1, 2]) else 0.0

	var out: Array[Dictionary] = []
	for sp: Dictionary in SPECS:
		var pid := String(sp.id)
		var arr: Array[float] = scores[pid]
		var thresh := 0.20 if pid != "morning_mist" else 0.16
		var in_seg := false
		var seg_start := 0
		var peak_idx := 0
		var peak_val := 0.0
		for idx in range(SAMPLES + 1):
			var v := arr[idx] if idx < SAMPLES else 0.0
			if v >= thresh:
				if not in_seg:
					in_seg = true
					seg_start = idx
					peak_idx = idx
					peak_val = v
				elif v > peak_val:
					peak_val = v
					peak_idx = idx
			elif in_seg:
				in_seg = false
				var start_m := float(seg_start * STEP)
				var end_m := float(idx * STEP)
				if end_m - start_m >= 30.0:
					var lbl := String(sp.name)
					if pid == "rainbow" and w != 15:
						lbl = String(sp.alt_name)
					out.append({
						"id": pid,
						"name": lbl,
						"start_min": start_m,
						"end_min": minf(1440.0, end_m),
						"peak_min": float(peak_idx * STEP) + float(STEP) * 0.5,
						"color_hex": String(sp.color),
					})
	return out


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
func active_festival(day_num: int, apply_overrides := true, real_date: Dictionary = {}, effective_origin: Variant = null) -> Dictionary:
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
	var festival_origin: int = origin if effective_origin == null else int(effective_origin)
	if apply_overrides and real_world_festivals_enabled and festival_origin == 0 and season_override < 0:
		return real_world_festival_for_date(real_date)
	return {}


## 查询 120 日营历中某日的周期性特殊事件（每季固定排布 2 场，永不与 8 大节假日撞日）。
static func camp_special_event_at(day_num: int, season_override_idx := -1, weather := -1) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	if not camp_festival_at(safe_day, s).is_empty():
		return {}
	if rare_weather_at(safe_day, s) >= 0 or is_rare_weather(weather):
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
		if eid in ["lantern_night", "starlight_watch"] and weather in [5, 6, 8, 9, 11, 20, 22, 26]:
			return {}
		if eid in ["caravan_market", "bonfire_feast"] and weather in [8, 9, 11, 20, 22, 26]:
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
	if w == 28:
		base = {
			"id": "solar_eclipse_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_25"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_25"),
			"gold_mult": 1.20, "wood_mult": 1.0, "metal_mult": 1.40, "material_mult": 1.25,
		}
	elif w == 29:
		base = {
			"id": "meteor_storm_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_26"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_26"),
			"gold_mult": 1.25, "wood_mult": 1.25, "metal_mult": 1.25, "material_mult": 1.25,
		}
	elif w == 30:
		base = {
			"id": "diamond_dust_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_27"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_27"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.35, "material_mult": 1.30,
		}
	elif w == 31:
		base = {
			"id": "sakura_gale_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_28"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_28"),
			"gold_mult": 1.35, "wood_mult": 1.30, "metal_mult": 1.0, "material_mult": 1.0,
			"recruit_discount": 0.15,
		}
	elif w == 32:
		base = {
			"id": "crimson_tempest_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_29"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_29"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.50, "material_mult": 1.35,
		}
	elif is_blood_moon_day(safe_day) and (w in [0, 1, 3, 14, 17, 18, 19, 25]):
		base = {
			"id": "blood_moon_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short"),
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.25, "material_mult": 1.0,
		}
	elif int(moon.id) == 4:
		base = {
			"id": "full_moon_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_2"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_2"),
			"gold_mult": 1.08, "wood_mult": 1.0, "metal_mult": 1.15, "material_mult": 1.0,
		}
	elif bool(term.is_first_day):
		base = {
			"id": "solar_term_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_3") % String(term.name),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_3"),
			"gold_mult": 1.10, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 15:
		base = {
			"id": "sunshower_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_4"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_4"),
			"gold_mult": 1.12, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 14:
		base = {
			"id": "hoarfrost_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_5"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_5"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.12,
		}
	elif w == 13:
		base = {
			"id": "dense_fog_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_6"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_6"),
			"gold_mult": 1.0, "wood_mult": 1.10, "metal_mult": 1.08, "material_mult": 1.0,
		}
	elif w == 16:
		base = {
			"id": "sleet_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_7"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_7"),
			"gold_mult": 1.0, "wood_mult": 1.08, "metal_mult": 1.0, "material_mult": 1.14,
		}
	elif w in [2, 7]:
		base = {
			"id": "rain_wood_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_8"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_8"),
			"gold_mult": 1.0, "wood_mult": 1.12, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w in [5, 10]:
		base = {
			"id": "thunder_temper_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_9"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_9"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.08, "material_mult": 1.12,
		}
	elif w in [6, 9]:
		base = {
			"id": "storm_rain_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_10"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_10"),
			"gold_mult": 1.0, "wood_mult": 1.15, "metal_mult": 1.0, "material_mult": 1.08,
		}
	elif w == 8:
		base = {
			"id": "hail_crystal_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_11"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_11"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.08, "material_mult": 1.14,
		}
	elif w in [4, 11]:
		base = {
			"id": "snow_forge_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_12"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_12"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.15,
		}
	elif w == 17:
		base = {
			"id": "rime_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_14"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_14"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.14,
		}
	elif w == 18:
		base = {
			"id": "breezy_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_15"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_15"),
			"gold_mult": 1.10, "wood_mult": 1.08, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 19:
		base = {
			"id": "heatwave_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_16"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_16"),
			"gold_mult": 1.08, "wood_mult": 1.0, "metal_mult": 1.12, "material_mult": 1.0,
		}
	elif w == 20:
		base = {
			"id": "freezing_rain_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_17"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_17"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.14,
		}
	elif w == 21:
		base = {
			"id": "dust_haze_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_18"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_18"),
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.08,
		}
	elif w == 22:
		base = {
			"id": "blizzard_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_19"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_19"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.10, "material_mult": 1.16,
		}
	elif w == 23:
		base = {
			"id": "misty_rain_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_20"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_20"),
			"gold_mult": 1.08, "wood_mult": 1.14, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 24:
		base = {
			"id": "graupel_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_21"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_21"),
			"gold_mult": 1.0, "wood_mult": 1.08, "metal_mult": 1.0, "material_mult": 1.14,
		}
	elif w == 25:
		base = {
			"id": "sun_mist_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_22"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_22"),
			"gold_mult": 1.12, "wood_mult": 1.10, "metal_mult": 1.0, "material_mult": 1.0,
		}
	elif w == 26:
		base = {
			"id": "thundersnow_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_23"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_23"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.14, "material_mult": 1.12,
		}
	elif w == 27:
		base = {
			"id": "sultry_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_24"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_24"),
			"gold_mult": 1.0, "wood_mult": 1.0, "metal_mult": 1.12, "material_mult": 1.10,
		}
	elif w == 0:
		base = {
			"id": "clear_harvest_blessing",
			"title": GameText.camp_ui("camp_calendar_model.climate_blessing_at.title_13"),
			"short": GameText.camp_ui("camp_calendar_model.climate_blessing_at.short_13"),
			"gold_mult": 1.10, "wood_mult": 1.0, "metal_mult": 1.0, "material_mult": 1.0,
		}

	var occ: Dictionary = {}
	if not festival_id.is_empty():
		occ = festival_by_id(festival_id)
	elif not event_id.is_empty():
		occ = special_event_by_id(event_id)
	else:
		occ = camp_festival_at(safe_day, s)
		if occ.is_empty():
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
	# Synoptic spell resonance (pure-positive, yields to festivals/special events & Blood Moon)
	if String(base.get("id", "")) != "blood_moon_blessing":
		var spell := synoptic_spell_at(safe_day, s)
		if not spell.is_empty() and spell.has("blessing"):
			var sb: Dictionary = spell.blessing
			return {
				"id": "spell_" + String(spell.id),
				"title": String(sb.get("title", spell.name)),
				"short": String(sb.get("short", "")),
				"gold_mult": minf(1.28, maxf(float(base.get("gold_mult", 1.0)), float(sb.get("gold_mult", 1.0)))),
				"wood_mult": minf(1.28, maxf(float(base.get("wood_mult", 1.0)), float(sb.get("wood_mult", 1.0)))),
				"metal_mult": minf(1.30, maxf(float(base.get("metal_mult", 1.0)), float(sb.get("metal_mult", 1.0)))),
				"material_mult": minf(1.28, maxf(float(base.get("material_mult", 1.0)), float(sb.get("material_mult", 1.0)))),
				"recruit_discount": float(base.get("recruit_discount", 0.0)),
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
	return GameText.camp_ui("camp_calendar_model.format_date") % [int(d.year), SEASONS[int(d.season)], int(d.day)]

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
			if tname in [GameText.camp_ui("camp_calendar_model.term_weather_multiplier"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_2"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_3"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_4")]:
				return 1.75
			if tname in [GameText.camp_ui("camp_calendar_model.term_weather_multiplier_5"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_6"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_7"), GameText.camp_ui("camp_calendar_model.term_weather_multiplier_8")]:
				return 1.25
			return 0.45
		15:
			return float(term.get("rain_bias", 1.0)) * 1.05
		16:
			return 0.45 * float(term.get("rain_bias", 1.0)) + 0.85 * float(term.get("snow_bias", 1.0))
		17:
			return 0.55 * float(term.get("fog_bias", 1.0)) + 0.95 * float(term.get("snow_bias", 1.0))
		18:
			return float(term.get("wind_bias", 1.0)) * 1.15
		19:
			return 1.35 if int(term.get("season", 0)) == 1 else 0.0
		20:
			return 0.40 * float(term.get("rain_bias", 1.0)) + 1.05 * float(term.get("snow_bias", 1.0))
		21:
			return float(term.get("wind_bias", 1.0)) * (1.25 - 0.35 * clampf(float(term.get("rain_bias", 1.0)) - 0.8, 0.0, 1.0))
		22:
			return float(term.get("snow_bias", 1.0)) * float(term.get("wind_bias", 1.0))
		23:
			return 0.65 * float(term.get("rain_bias", 1.0)) + 0.55 * float(term.get("fog_bias", 1.0))
		24:
			return 0.85 * float(term.get("snow_bias", 1.0)) + 0.35 * float(term.get("wind_bias", 1.0))
		25:
			return 0.75 * float(term.get("fog_bias", 1.0)) + 0.35
		26:
			return 0.90 * float(term.get("snow_bias", 1.0)) + 0.45 * float(term.get("storm_bias", 1.0))
		27:
			return 0.70 * float(term.get("storm_bias", 1.0)) + 0.40 * float(term.get("rain_bias", 1.0))
		4, 11:
			return float(term.get("snow_bias", 1.0))
		5, 8, 9, 10:
			return float(term.get("storm_bias", 1.0))
	return 1.0

## 查询某日是否处于五大标志性多日锋面季候期内（返回含 day_index 1..duration 与 phase_label 的字典，否则空字典）。
static func synoptic_spell_at(day_num: int, season_override_idx := -1) -> Dictionary:
	var safe_day := maxi(1, day_num)
	var d := date_dict(safe_day)
	var s := clampi(season_override_idx, 0, SEASONS_PER_YEAR - 1) if season_override_idx >= 0 else int(d.season)
	var dom := int(d.day)
	for spec: Dictionary in SYNOPTIC_SPELLS:
		if int(spec.season) != s:
			continue
		var st := int(spec.start_day)
		var weathers: Array = spec.weathers
		var dur := weathers.size()
		if dom >= st and dom < st + dur:
			var idx := dom - st
			var phases: Array = spec.phases
			var out := spec.duplicate(true)
			out["day_index"] = idx + 1
			out["duration"] = dur
			out["spell_weather"] = int(weathers[idx])
			out["phase_label"] = String(phases[idx]) if idx < phases.size() else String(spec.name)
			return out
	return {}


## 晴天娃娃（照照坊主）祈天仪式：仅作用于明日（today_day + 1），明日结束后自动解下。
func set_weather_prayer(mode: String, today_day: int) -> Dictionary:
	var clean := mode if mode in ["", "sunny", "rainy"] else ""
	prayer_mode = clean
	prayer_target_day = (maxi(1, today_day) + 1) if not clean.is_empty() else 0
	_gameplay_day = -1
	_gameplay_sig = []
	return {"mode": prayer_mode, "target_day": prayer_target_day}


func clear_expired_prayer(today_day: int) -> bool:
	if prayer_target_day > 0 and today_day > prayer_target_day:
		prayer_mode = ""
		prayer_target_day = 0
		_gameplay_day = -1
		_gameplay_sig = []
		return true
	return false


func weather_prayer_state() -> Dictionary:
	return {"mode": prayer_mode, "target_day": prayer_target_day}


func restore_weather_prayer(raw: Variant) -> void:
	prayer_mode = ""
	prayer_target_day = 0
	if raw is Dictionary:
		var m := String(raw.get("mode", ""))
		var td := int(raw.get("target_day", 0))
		if m in ["sunny", "rainy"] and td >= 2:
			prayer_mode = m
			prayer_target_day = td
	_gameplay_day = -1
	_gameplay_sig = []


func prayer_applied_weather(day_num: int, natural_weather: int, season: int) -> int:
	if is_rare_weather(natural_weather):
		return natural_weather
	if prayer_mode.is_empty() or day_num != prayer_target_day:
		return natural_weather
	if prayer_mode == "sunny":
		if natural_weather in [5, 6, 9, 23]:
			return 15 # 暴风骤雨/烟雨在祈晴下化作温柔太阳雨
		if natural_weather in [8, 11, 20, 22, 24, 26]:
			return 1 # 冰雹/大雪/冻雨/暴风雪/霰雪/雷雪化为静谧多云
		if natural_weather in [2, 3, 4, 7, 10, 12, 13, 16, 17, 21, 27]:
			return 0 # 晴天放晴
		return natural_weather
	if prayer_mode == "rainy":
		if natural_weather in [0, 1, 12, 14, 18, 19, 21, 25, 27]:
			if season == 3:
				return 4 # 冬令祈雨化作初雪
			return 15 if (day_num % 2 == 1) else 2 # 奇日太阳雨、偶日细雨润土
		return natural_weather
	return natural_weather


static func _season_weather_block(block_idx: int, season: int, depth := 0) -> PackedInt32Array:
	var key := Vector2i(block_idx, season)
	if _season_weather_cache.has(key):
		return _season_weather_cache[key]
	var prev_weather := -1
	if block_idx > 0 and depth < 4:
		var prev_season := posmod(season - 1, SEASONS_PER_YEAR)
		var prev_seq := _season_weather_block(block_idx - 1, prev_season, depth + 1)
		if prev_seq.size() == DAYS_PER_SEASON:
			prev_weather = int(prev_seq[DAYS_PER_SEASON - 1])
	var seq := PackedInt32Array()
	seq.resize(DAYS_PER_SEASON)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(block_idx, season, 9277))
	for i in DAYS_PER_SEASON:
		var day_num := block_idx * DAYS_PER_SEASON + i + 1
		var rare_w := rare_weather_at(day_num, season)
		if rare_w >= 0:
			seq[i] = rare_w
			prev_weather = rare_w
			continue
		var spell := synoptic_spell_at(day_num, season)
		if not spell.is_empty():
			seq[i] = int(spell.spell_weather)
			prev_weather = seq[i]
			continue
		var term: Dictionary = SOLAR_TERMS[season * 6 + clampi(i / DAYS_PER_SOLAR_TERM, 0, 5)]
		var prev_regime := -1 if prev_weather < 0 else int(WEATHERS[prev_weather].regime)
		# Multi-day atmospheric moisture tide inside each 30-day season.
		var phase := rng.randf_range(-0.15, 0.15)
		var moisture := 0.5 + 0.5 * sin(float(i) * TAU / 9.5 + float(block_idx) * 1.7) + phase
		var require_blood_sky := is_blood_moon_day(day_num)
		var require_aurora_sky := (season == 3 and is_aurora_day(day_num))
		var total_w := 0.0
		var weights: Array[float] = []
		weights.resize(WEATHERS.size())
		for w_idx in WEATHERS.size():
			var base_odds := float(WEATHERS[w_idx].odds[season])
			if base_odds <= 0.0:
				weights[w_idx] = 0.0
				continue
			if require_aurora_sky and not (w_idx in [0, 14, 17, 18]):
				weights[w_idx] = 0.0
				continue
			if require_blood_sky and not (w_idx in [0, 1, 3, 14, 17, 18, 19, 25]):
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

func conditions(day: int, apply_overrides := true, effective_origin: Variant = null) -> Dictionary:
	var safe_day := maxi(1, day)
	var d := date_dict(safe_day)
	var season := season_override if apply_overrides else -1
	if season < 0:
		season = int(d.season)
	var spell := synoptic_spell_at(safe_day, season)
	var prayer_active := false
	var active_prayer_mode := ""
	var weather := weather_override if apply_overrides else -1
	if weather < 0:
		var block := (safe_day - 1) / DAYS_PER_SEASON
		var seq := _season_weather_block(block, season)
		weather = int(seq[(safe_day - 1) % DAYS_PER_SEASON])
		if not prayer_mode.is_empty() and safe_day == prayer_target_day:
			weather = prayer_applied_weather(safe_day, weather, season)
			prayer_active = true
			active_prayer_mode = prayer_mode
	var term := solar_term_at(safe_day, season)
	var sun := sun_window_at(safe_day, season)
	var moon := moon_phase_at(safe_day)
	var fest := active_festival(safe_day, apply_overrides, {}, effective_origin)
	var ev := {} if not fest.is_empty() else active_special_event(safe_day, weather, apply_overrides)
	var occ_id := String(fest.get("id", ev.get("id", "")))
	var occ_name := String(fest.get("name", ev.get("name", "")))
	var occ_kind := "festival" if not fest.is_empty() else ("event" if not ev.is_empty() else "")
	var rare_sp := rare_weather_spec(weather)
	return {
		"day": safe_day,
		"blessing": climate_blessing_at(safe_day, season, weather, 720.0, str(fest.get("id", "")), str(ev.get("id", ""))),
		"year": int(d.year),
		"season_natural": int(d.season),
		"day_of_season": int(d.day),
		"year_day": int(d.year_day),
		"date": format_short_date(safe_day),
		"date_label": format_date(safe_day),
		"season": season,
		"weather": weather,
		"weather_name": String(WEATHERS[weather].name),
		"is_rare_weather": not rare_sp.is_empty(),
		"rare_weather_key": String(rare_sp.get("key", "")),
		"rare_weather_every_years": int(rare_sp.get("every_years", 0)),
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
		"festival_source": String(fest.get("source", "")),
		"special_event": ev,
		"special_event_id": String(ev.get("id", "")),
		"special_event_name": String(ev.get("name", "")),
		"occasion_id": occ_id,
		"occasion_name": occ_name,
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
		"synoptic_spell": spell,
		"spell_id": String(spell.get("id", "")),
		"spell_name": String(spell.get("name", "")),
		"spell_short": String(spell.get("short", "")),
		"spell_day": int(spell.get("day_index", 0)),
		"spell_duration": int(spell.get("duration", 0)),
		"spell_phase": String(spell.get("phase_label", "")),
		"prayer_active": prayer_active,
		"prayer_mode": active_prayer_mode,
	}


## Shared night & late-night lights-out schedule (minute in 0..1439, building_stagger in 0..1):
## - Evening 18:00-22:30 (1080..1350): windows, plaques, streetlamps & forge all warmly lit.
## - Staggered lights-out 22:30-23:30 (1350..1410): buildings extinguish windows in sequence.
## - Late night 23:30-05:00 (1410..1440 & 0..300): ALL building windows dark (0.0);
##   only doorway plaques & streetlamps stay lit; forge hearth banks down to faint crimson embers (0.14).
## - Dawn wake-up 05:30+ (330..400): buildings gently stir/relight briefly before daylight takes over.
static func night_schedule(minute: float, building_stagger := 0.5, sunrise_min := -1.0, sunset_min := -1.0) -> Dictionary:
	var m := fposmod(minute, 1440.0)
	var stagger := clampf(building_stagger, 0.0, 1.0)
	var use_seasonal := sunrise_min > 0.0 and sunset_min > sunrise_min and sunset_min < 1340.0
	var dusk_start := (sunset_min - 45.0) if use_seasonal else 1035.0
	var dusk_end := (sunset_min + 5.0) if use_seasonal else 1085.0
	var dawn_off_start := (sunrise_min - 15.0) if use_seasonal else 345.0
	var dawn_off_end := (sunrise_min + 30.0) if use_seasonal else 390.0
	var dusk_on := smoothstep(dusk_start, dusk_end, m)
	var out_start := 1350.0 + stagger * 46.0
	var out_end := out_start + 14.0
	var evening_win := dusk_on * (1.0 - smoothstep(out_start, out_end, m))
	var wake_start := minf(325.0, dawn_off_start - 20.0) + (1.0 - stagger) * 14.0
	var dawn_win := smoothstep(wake_start, wake_start + 16.0, m) * (1.0 - smoothstep(dawn_off_start + 20.0, dawn_off_end + 10.0, m)) * 0.62
	var window_lit := clampf(maxf(evening_win, dawn_win), 0.0, 1.0)
	var late_night := 0.0
	if m >= 1410.0 or m < 300.0:
		late_night = 1.0
	elif m >= 1350.0:
		late_night = smoothstep(1350.0, 1410.0, m)
	elif m < 330.0:
		late_night = 1.0 - smoothstep(300.0, 330.0, m)
	var night_stay := smoothstep(dusk_start, dusk_end, m) if m >= 720.0 else (1.0 - smoothstep(dawn_off_start, dawn_off_end, m))
	var plaque_lamp := night_stay * (1.0 - 0.06 * late_night)
	var street_lamp := smoothstep(dusk_start - 5.0, dusk_end - 5.0, m) if m >= 720.0 else (1.0 - smoothstep(dawn_off_start, dawn_off_end, m))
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
	elif m >= dusk_end - 5.0:
		phase = "evening"
	elif m >= dusk_start - 5.0:
		phase = "dusk"
	elif m < dawn_off_end:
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


static func night_schedule_vec4(minute: float, building_stagger := 0.5, sunrise_min := -1.0, sunset_min := -1.0) -> Vector4:
	var s := night_schedule(minute, building_stagger, sunrise_min, sunset_min)
	return Vector4(float(s.window_lit), float(s.plaque_lamp), float(s.street_lamp), float(s.forge_hearth))


static func is_severe_weather(weather_id: int, rain_rate: float, snow_rate: float, storm: Vector3, wind_strength: float) -> bool:
	if absf(wind_strength) >= 0.75:
		return true
	if weather_id in [5, 6, 8, 9, 11, 20, 22, 26, 32]:
		return true
	if rain_rate >= 1.85 or snow_rate >= 1.65:
		return true
	if storm.y > 0.15 or storm.x >= 0.30 or (storm.z >= 0.50 and rain_rate > 0.35):
		return true
	return false


static func _static_init() -> void:
	preload("res://scripts/services/cache_registry.gd").register(clear_cache)


static func clear_cache() -> void:
	_season_weather_cache.clear()
