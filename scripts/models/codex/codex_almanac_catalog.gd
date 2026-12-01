extends RefCounted
const CopyFormat = preload("res://scripts/contracts/copy_format.gd")
## 「岁时卷」纯净四目观天岁时数据目录（Codex 8.0）
## 严格收录 53 枚纯气候与岁时印录，与「器物卷」（物品）及「历书」（预报/祈天工具）职责彻底分离：
##   1. phenomena — 12 罕见天象奇观
##   2. spells    — 5 多日季候锋面
##   3. terms     — 24 节气物候（四季各 6 气）
##   4. occasions — 12 岁时节庆与营地事件（8 传统节庆 + 4 周期事件）

const Calendar = preload("res://scripts/models/camp/camp_calendar_model.gd")
const CodexContract = preload("res://scripts/contracts/codex_contract.gd")

const CAT_PHENOMENA := "phenomena"
const CAT_RARE := "rare"
const CAT_SPELLS := "spells"
const CAT_TERMS := "terms"
const CAT_OCCASIONS := "occasions"

const CATEGORY_ORDER := [CAT_PHENOMENA, CAT_RARE, CAT_SPELLS, CAT_TERMS, CAT_OCCASIONS]
static var CATEGORY_LABELS := {
	CAT_PHENOMENA: GameText.almanac_ui("codex_almanac_catalog.category_labels"),
	CAT_RARE: GameText.almanac_ui("codex_almanac_catalog.category_labels_5"),
	CAT_SPELLS: GameText.almanac_ui("codex_almanac_catalog.category_labels_2"),
	CAT_TERMS: GameText.almanac_ui("codex_almanac_catalog.category_labels_3"),
	CAT_OCCASIONS: GameText.almanac_ui("codex_almanac_catalog.category_labels_4"),
}
static var CATEGORY_TITLES := {
	CAT_PHENOMENA: GameText.almanac_ui("codex_almanac_catalog.category_titles"),
	CAT_RARE: GameText.almanac_ui("codex_almanac_catalog.category_titles_5"),
	CAT_SPELLS: GameText.almanac_ui("codex_almanac_catalog.category_titles_2"),
	CAT_TERMS: GameText.almanac_ui("codex_almanac_catalog.category_titles_3"),
	CAT_OCCASIONS: GameText.almanac_ui("codex_almanac_catalog.category_titles_4"),
}
static var SEASON_NAMES: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["codex_almanac_catalog.season_names"])
static var SEASON_SHORT: Array = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["codex_almanac_catalog.season_short"])

static var ENTRY_STORIES: Dictionary = preload("res://scripts/contracts/glossary.gd").resolve_copy_data(preload("res://data/copy/labels/almanac_ui.json").data["codex_almanac_catalog.entry_stories"])

## 12 天象奇观精准触发条件与天时加成（与 camp_calendar_model.gd 评估规则严格一致）
static var PHENOMENA_META := {
	"rainbow": {
		"season_idx": 0, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.rainbow.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.rainbow.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.rainbow.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.rainbow.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.rainbow.blessing_short"),
		"mood": "rainbow",
	},
	"fireflies": {
		"season_idx": 1, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.fireflies.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.fireflies.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.fireflies.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.fireflies.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.fireflies.blessing_short"),
		"mood": "fireflies",
	},
	"meteors": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteors.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteors.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteors.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteors.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteors.blessing_short"),
		"mood": "meteors",
	},
	"blood_moon": {
		"season_idx": 2, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.blood_moon.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.blood_moon.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.blood_moon.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.blood_moon.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.blood_moon.blessing_short"),
		"mood": "blood_moon",
	},
	"full_moon": {
		"season_idx": 2, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.full_moon.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.full_moon.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.full_moon.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.full_moon.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.full_moon.blessing_short"),
		"mood": "full_moon",
	},
	"first_snow": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.first_snow.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.first_snow.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.first_snow.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.first_snow.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.first_snow.blessing_short"),
		"mood": "snow",
	},
	"thunderstorm": {
		"season_idx": 1, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.thunderstorm.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.thunderstorm.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.thunderstorm.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.thunderstorm.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.thunderstorm.blessing_short"),
		"mood": "thunder",
	},
	"morning_mist": {
		"season_idx": 0, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.morning_mist.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.morning_mist.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.morning_mist.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.morning_mist.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.morning_mist.blessing_short"),
		"mood": "mist",
	},
	"dense_fog": {
		"season_idx": 2, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.dense_fog.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.dense_fog.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.dense_fog.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.dense_fog.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.dense_fog.blessing_short"),
		"mood": "dense_fog",
	},
	"hoarfrost": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.hoarfrost.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.hoarfrost.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.hoarfrost.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.hoarfrost.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.hoarfrost.blessing_short"),
		"mood": "frost",
	},
	"sunshower": {
		"season_idx": 0, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sunshower.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sunshower.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sunshower.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sunshower.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sunshower.blessing_short"),
		"mood": "sunshower",
	},
	"sleet": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sleet.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sleet.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sleet.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sleet.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sleet.blessing_short"),
		"mood": "sleet",
	},
	"afterglow": {
		"season_idx": 2, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.afterglow.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.afterglow.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.afterglow.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.afterglow.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.afterglow.blessing_short"),
		"mood": "afterglow",
	},
	"halo": {
		"season_idx": 0, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.halo.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.halo.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.halo.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.halo.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.halo.blessing_short"),
		"mood": "halo",
	},
	"double_rainbow": {
		"season_idx": 1, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.double_rainbow.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.double_rainbow.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.double_rainbow.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.double_rainbow.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.double_rainbow.blessing_short"),
		"mood": "double_rainbow",
	},
	"aurora": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.aurora.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.aurora.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.aurora.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.aurora.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.aurora.blessing_short"),
		"mood": "aurora",
	},
	"solar_eclipse": {
		"season_idx": 1, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.solar_eclipse.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.solar_eclipse.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.solar_eclipse.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.solar_eclipse.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.solar_eclipse.blessing_short"),
		"mood": "solar_eclipse", "rare": true, "weather_id": 28, "every_years": 3, "accent_hex": "c89438",
	},
	"meteor_storm": {
		"season_idx": 2, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteor_storm.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteor_storm.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteor_storm.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteor_storm.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.meteor_storm.blessing_short"),
		"mood": "meteor_storm", "rare": true, "weather_id": 29, "every_years": 2, "accent_hex": "5279b8",
	},
	"diamond_dust": {
		"season_idx": 3, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.diamond_dust.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.diamond_dust.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.diamond_dust.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.diamond_dust.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.diamond_dust.blessing_short"),
		"mood": "diamond_dust", "rare": true, "weather_id": 30, "every_years": 3, "accent_hex": "7db2d4",
	},
	"sakura_gale": {
		"season_idx": 0, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sakura_gale.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sakura_gale.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sakura_gale.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sakura_gale.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.sakura_gale.blessing_short"),
		"mood": "sakura_gale", "rare": true, "weather_id": 31, "every_years": 4, "accent_hex": "d46c86",
	},
	"crimson_tempest": {
		"season_idx": 1, "season_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.crimson_tempest.season_text"), "window_text": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.crimson_tempest.window_text"),
		"trigger": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.crimson_tempest.trigger"),
		"blessing_title": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.crimson_tempest.blessing_title"), "blessing_short": GameText.almanac_ui("codex_almanac_catalog.phenomena_meta.crimson_tempest.blessing_short"),
		"mood": "crimson_tempest", "rare": true, "weather_id": 32, "every_years": 5, "accent_hex": "b83a44",
	},
}

## 8 大多日季候锋面兜底目录（与主线 CampCalendarModel.SYNOPTIC_SPELLS 保持 100% 一致）
static var FALLBACK_SPELLS := [
	{
		"id": "sakura_blizzard", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard.short"), "season": 0, "start_day": 17,
		"weathers": [0, 0, 1], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard_3")],
		"color": "c96c82",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sakura_blizzard.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short")},
	},
	{
		"id": "spring_mist", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist.short"), "season": 0, "start_day": 5,
		"weathers": [25, 23, 18], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist_3")],
		"color": "b8835a",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.spring_mist.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_6"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_6")},
	},
	{
		"id": "plum_rain", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain.short"), "season": 1, "start_day": 11,
		"weathers": [23, 2, 7, 15], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain_3"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain_4")],
		"color": "4a7d6c",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.plum_rain.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_2"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_2")},
	},
	{
		"id": "sultry_thunder", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder.short"), "season": 1, "start_day": 19,
		"weathers": [27, 19, 5], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder_3")],
		"color": "a45e32",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.sultry_thunder.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_7"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_7")},
	},
	{
		"id": "typhoon_transit", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit.short"), "season": 1, "start_day": 25,
		"weathers": [12, 9, 0], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit_3")],
		"color": "45668c",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.typhoon_transit.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_3"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_3")},
	},
	{
		"id": "autumn_chill", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill.short"), "season": 2, "start_day": 24,
		"weathers": [1, 14, 0], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill_3")],
		"color": "b36830",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.autumn_chill.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_4"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_4")},
	},
	{
		"id": "winter_blizzard", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard.short"), "season": 3, "start_day": 11,
		"weathers": [12, 22, 26, 0], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard_3"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard_4")],
		"color": "4a6e8a",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.winter_blizzard.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_5"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_5")},
	},
	{
		"id": "rime_freeze", "name": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze.name"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze.short"), "season": 3, "start_day": 20,
		"weathers": [13, 17, 24], "phases": [GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze_2"), GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze_3")],
		"color": "5c8ca6",
		"desc": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.rime_freeze.desc"),
		"blessing": {"title": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.title_8"), "short": GameText.almanac_ui("codex_almanac_catalog.fallback_spells.blessing.short_8")},
	},
]


static func _synoptic_spells_source() -> Array:
	var scr: Script = Calendar
	while scr != null:
		var cmap := scr.get_script_constant_map()
		if cmap.has("SYNOPTIC_SPELLS"):
			var val: Variant = cmap["SYNOPTIC_SPELLS"]
			if val is Array and not (val as Array).is_empty():
				return val
		scr = scr.get_base_script()
	return FALLBACK_SPELLS


static func _format_real_dates(pairs: Array) -> String:
	if pairs.is_empty():
		return ""
	var first: Array = pairs[0]
	var last: Array = pairs[pairs.size() - 1]
	if first.size() < 2 or last.size() < 2:
		return ""
	var m0 := int(first[0])
	var d0 := int(first[1])
	var m1 := int(last[0])
	var d1 := int(last[1])
	if pairs.size() == 1:
		return GameText.codex_ui("codex_almanac_catalog.format_real_dates") % [m0, d0]
	if m0 == m1:
		return GameText.codex_ui("codex_almanac_catalog.format_real_dates_2") % [m0, d0, d1]
	return GameText.codex_ui("codex_almanac_catalog.format_real_dates_3") % [m0, d0, m1, d1]


static func total_count() -> int:
	return Calendar.PHENOMENA_CATALOG.size() + _synoptic_spells_source().size() + Calendar.SOLAR_TERMS.size() + Calendar.OCCASIONS_CATALOG.size()


static func resolve_entries(chronicle: Dictionary, live_context := {}) -> Array[Dictionary]:
	var seen_ph: Array = chronicle.get("phenomena", [])
	var seen_sp: Array = chronicle.get("spells", [])
	var seen_tm: Array = chronicle.get("terms", [])
	var seen_occ: Array = chronicle.get("occasions", [])

	var active_term := String(live_context.get("solar_term_name", ""))
	var active_spell := String(live_context.get("spell_id", ""))
	var active_occ := String(live_context.get("occasion_id", ""))
	var active_ph: Array = live_context.get("active_phenomena", [])

	var out: Array[Dictionary] = []

	# 1. 天象奇观 (16) + 多年稀世奇观 (5)
	var ph_idx := 0
	var rare_idx := 0
	for i in Calendar.PHENOMENA_CATALOG.size():
		var spec: Dictionary = Calendar.PHENOMENA_CATALOG[i]
		var pid := String(spec.id)
		var meta: Dictionary = PHENOMENA_META.get(pid, {})
		var is_rare := bool(meta.get("rare", false))
		var cat := CAT_RARE if is_rare else CAT_PHENOMENA
		var idx_in_cat := rare_idx if is_rare else ph_idx
		if is_rare:
			rare_idx += 1
		else:
			ph_idx += 1
		var is_active := active_ph.has(pid)
		var is_collected := seen_ph.has(pid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		out.append({
			"key": ("%s:%s" % [cat, pid]),
			"id": pid,
			"category": cat,
			"index": idx_in_cat,
			"is_rare": is_rare,
			"weather_id": int(meta.get("weather_id", -1)),
			"every_years": int(meta.get("every_years", 0)),
			"accent_hex": String(meta.get("accent_hex", "9e4232")),
			"name": String(spec.name),
			"season_idx": int(meta.get("season_idx", 0)),
			"mood": String(meta.get("mood", pid)),
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_1_key"),
			"fact_1_val": String(meta.get("season_text", GameText.codex_ui("codex_almanac_catalog.resolve_entries"))),
			"fact_2_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_key"),
			"fact_2_val": String(meta.get("window_text", GameText.codex_ui("codex_almanac_catalog.resolve_entries_2"))),
			"fact_3_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_key"),
			"fact_3_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_val") if is_active else (GameText.codex_ui("codex_almanac_catalog.resolve_entries_3") if is_collected else GameText.codex_ui("codex_almanac_catalog.resolve_entries_4")),
			"trigger_label": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label"),
			"trigger_text": String(meta.get("trigger", spec.hint)),
			"blessing_title": String(meta.get("blessing_title", "")),
			"blessing_short": String(meta.get("blessing_short", "")),
			"lore": String(spec.hint),
		})

	# 2. 季候天气 (5)
	var spells_src := _synoptic_spells_source()
	for i in spells_src.size():
		var spec: Dictionary = spells_src[i]
		var sid := String(spec.id)
		var s_idx := clampi(int(spec.get("season", 0)), 0, 3)
		var start_d := int(spec.get("start_day", 1))
		var phases: Array = spec.get("phases", [])
		var dur := maxi(1, (spec.get("weathers", []) as Array).size())
		var end_d := start_d + dur - 1
		var bl: Dictionary = spec.get("blessing", {})
		var is_active := (not active_spell.is_empty() and active_spell == sid)
		var is_collected := seen_sp.has(sid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		var phase_chain := " → ".join(PackedStringArray(phases))
		out.append({
			"key": "spells:" + sid,
			"id": sid,
			"category": CAT_SPELLS,
			"index": i,
			"name": String(spec.name),
			"season_idx": s_idx,
			"mood": sid,
			"accent_hex": String(spec.get("color", "5c7a8a")),
			"phases": phases,
			"duration": dur,
			"start_day": start_d,
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_1_key"),
			"fact_1_val": SEASON_NAMES[s_idx],
			"fact_2_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_key_2"),
			"fact_2_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_val") % [SEASON_SHORT[s_idx], start_d, end_d],
			"fact_3_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_key_2"),
			"fact_3_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_val_2") % dur,
			"trigger_label": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label_2"),
			"trigger_text": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_text") % [phase_chain, SEASON_NAMES[s_idx], start_d],
			"blessing_title": String(bl.get("title", "")),
			"blessing_short": String(bl.get("short", "")),
			"lore": String(spec.get("desc", "")),
		})

	# 3. 二十四节气 (24)
	for i in Calendar.SOLAR_TERMS.size():
		var spec: Dictionary = Calendar.SOLAR_TERMS[i]
		var tname := String(spec.name)
		var s_idx := clampi(int(spec.get("season", i / 6)), 0, 3)
		var local_slot := i % 6
		var d0 := local_slot * 5 + 1
		var d1 := d0 + 4
		var is_major := bool(spec.get("major", false))
		var phen := String(spec.get("phenology", spec.get("hint", "")))
		var custom := String(spec.get("custom", ""))
		var is_active := (not active_term.is_empty() and active_term == tname)
		var is_collected := seen_tm.has(tname) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		out.append({
			"key": "terms:" + str(i),
			"id": tname,
			"category": CAT_TERMS,
			"index": i,
			"name": tname,
			"season_idx": s_idx,
			"mood": "season_%d" % s_idx,
			"major": is_major,
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_1_key"),
			"fact_1_val": SEASON_NAMES[s_idx],
			"fact_2_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_key_2"),
			"fact_2_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_val") % [SEASON_SHORT[s_idx], d0, d1],
			"fact_3_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_key_3"),
			"fact_3_val": custom if not custom.is_empty() else String(spec.get("hint", "")),
			"trigger_label": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label_3"),
			"trigger_text": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_text_2") % [SEASON_NAMES[s_idx], d0],
			"blessing_title": GameText.codex_ui("codex_almanac_catalog.resolve_entries.blessing_title") % tname,
			"blessing_short": GameText.codex_ui("codex_almanac_catalog.resolve_entries.blessing_short"),
			"lore": CopyFormat.meta(phen, custom) if not custom.is_empty() else phen,
		})

	# 4. 岁时节庆与营地事件 (12: 8 传统节庆 + 4 营地事件)
	for i in Calendar.OCCASIONS_CATALOG.size():
		var spec: Dictionary = Calendar.OCCASIONS_CATALOG[i]
		var oid := String(spec.id)
		var kind := String(spec.get("kind", "festival"))
		var is_fest := kind == "festival"
		var full: Dictionary = Calendar.festival_by_id(oid) if is_fest else Calendar.special_event_by_id(oid)
		var s_idx := clampi(int(full.get("season", i % 4)), 0, 3) if is_fest else (i % 4)
		var bl: Dictionary = full.get("blessing", {})
		var is_active := (not active_occ.is_empty() and active_occ == oid)
		var is_collected := seen_occ.has(oid) or is_active
		var state := "active" if is_active else ("collected" if is_collected else "unseen")
		var sched_short := ""
		var trigger_txt := ""
		if is_fest:
			var fday := int(full.get("day", 1))
			sched_short = GameText.codex_ui("codex_almanac_catalog.resolve_entries.sched_short") % [SEASON_SHORT[s_idx], fday]
			var real_str := _format_real_dates(full.get("real_dates", []))
			trigger_txt = GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_txt") % [SEASON_NAMES[s_idx], fday]
			if not real_str.is_empty():
				trigger_txt += GameText.codex_ui("codex_almanac_catalog.resolve_entries_6") % real_str
			else:
				trigger_txt += "。"
		else:
			sched_short = GameText.codex_ui("codex_almanac_catalog.resolve_entries.sched_short_2")
			if oid in ["lantern_night", "starlight_watch"]:
				trigger_txt = GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_txt_2")
			else:
				trigger_txt = GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_txt_3")
		out.append({
			"key": "occasions:" + oid,
			"id": oid,
			"category": CAT_OCCASIONS,
			"index": i,
			"kind": kind,
			"name": String(spec.name),
			"season_idx": s_idx,
			"mood": oid,
			"accent_hex": String(full.get("color", "9e4232")),
			"state": state,
			"collected": is_collected,
			"active": is_active,
			"fact_1_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_1_key_2"),
			"fact_1_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries_7") if is_fest else GameText.codex_ui("codex_almanac_catalog.resolve_entries_8"),
			"fact_2_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_2_key_2"),
			"fact_2_val": sched_short,
			"fact_3_key": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_key"),
			"fact_3_val": GameText.codex_ui("codex_almanac_catalog.resolve_entries.fact_3_val_3") if is_active else (GameText.codex_ui("codex_almanac_catalog.resolve_entries_3") if is_collected else GameText.codex_ui("codex_almanac_catalog.resolve_entries_4")),
			"trigger_label": GameText.codex_ui("codex_almanac_catalog.resolve_entries.trigger_label_4"),
			"trigger_text": trigger_txt,
			"blessing_title": String(bl.get("title", "")),
			"blessing_short": String(bl.get("short", "")),
			"lore": String(full.get("desc", spec.hint)),
		})

	for entry in out:
		entry["story"] = String(ENTRY_STORIES.get(entry.key, ""))

	return out


static func summary_counts(entries: Array[Dictionary]) -> Dictionary:
	var by_cat := {}
	for c in CATEGORY_ORDER:
		by_cat[c] = {"collected": 0, "total": 0, "has_active": false}
	var total_col := 0
	for ent in entries:
		var cat := String(ent.get("category", ""))
		if not by_cat.has(cat):
			continue
		by_cat[cat]["total"] = int(by_cat[cat]["total"]) + 1
		if bool(ent.get("collected", false)):
			by_cat[cat]["collected"] = int(by_cat[cat]["collected"]) + 1
			total_col += 1
		if bool(ent.get("active", false)):
			by_cat[cat]["has_active"] = true
	return {
		"collected": total_col,
		"total": entries.size(),
		"by_category": by_cat,
	}
