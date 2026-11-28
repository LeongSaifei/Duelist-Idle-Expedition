extends RefCounted
## Canonical contract for the Camp Calendar & Almanac (营地历书):
## calendar geometry, view modes, occasion kinds, audio event kinds, chronicle/conditions/blessing schemas and validators.

const VIEW_CALENDAR := "calendar"
const VIEW_FORECAST := "forecast"
const VALID_VIEW_MODES := [
	VIEW_CALENDAR,
	VIEW_FORECAST,
]

const CHRONICLE_PHENOMENA := "phenomena"
const CHRONICLE_TERMS := "terms"
const CHRONICLE_OCCASIONS := "occasions"
const CHRONICLE_SPELLS := "spells"
const CHRONICLE_KEYS := [
	CHRONICLE_PHENOMENA,
	CHRONICLE_TERMS,
	CHRONICLE_OCCASIONS,
	CHRONICLE_SPELLS,
]

const OCCASION_FESTIVAL := "festival"
const OCCASION_EVENT := "event"
const VALID_OCCASION_KINDS := [
	"",
	OCCASION_FESTIVAL,
	OCCASION_EVENT,
]

## Teru Teru Bozu (晴天娃娃) weather prayer modes for tomorrow (+1 day).
const PRAYER_NONE := ""
const PRAYER_SUNNY := "sunny"
const PRAYER_RAINY := "rainy"
const VALID_PRAYER_MODES := [
	PRAYER_NONE,
	PRAYER_SUNNY,
	PRAYER_RAINY,
]

## Almanac procedural paper-folio audio event kinds emitted via AlmanacPage.page_turned.
const SOUND_BOOK_OPEN := "book_open"
const SOUND_MONTH := "month"
const SOUND_DAY := "day"
const SOUND_SEAL := "seal"
const SOUND_INK_BRUSH := "ink_brush"
const SOUND_FOCUS_TICK := "focus_tick"
const SOUND_CURVE_TICK := "curve_tick"
const SOUND_BOUNDARY := "boundary"
const VALID_SOUNDS := [
	SOUND_BOOK_OPEN,
	SOUND_MONTH,
	SOUND_DAY,
	SOUND_SEAL,
	SOUND_INK_BRUSH,
	SOUND_FOCUS_TICK,
	SOUND_CURVE_TICK,
	SOUND_BOUNDARY,
]

## Canonical camp-calendar geometry and catalog invariants.
const FORECAST_DAYS := 7
const DAYS_PER_SEASON := 30
const SEASONS_PER_YEAR := 4
const DAYS_PER_YEAR := DAYS_PER_SEASON * SEASONS_PER_YEAR # 120
const SOLAR_TERMS_COUNT := 24
const WEATHER_COUNT := 17
const FESTIVAL_COUNT := 8
const SPECIAL_EVENT_COUNT := 4
const SYNOPTIC_SPELLS_COUNT := 5
const PHENOMENA_COUNT := 12
const OCCASIONS_COUNT := FESTIVAL_COUNT + SPECIAL_EVENT_COUNT # 12

## Required keys returned by CampCalendarModel.conditions() / CampDock.conditions.
const CONDITIONS_KEYS := [
	"day",
	"year",
	"season_natural",
	"day_of_season",
	"year_day",
	"date",
	"date_label",
	"season",
	"weather",
	"weather_name",
	"solar_term",
	"solar_term_name",
	"solar_term_day",
	"solar_term_hint",
	"solar_term_phenology",
	"solar_term_custom",
	"solar_term_decor",
	"solar_term_major",
	"festival",
	"festival_id",
	"festival_name",
	"festival_short",
	"festival_source",
	"special_event",
	"special_event_id",
	"special_event_name",
	"special_event_short",
	"occasion_id",
	"occasion_name",
	"occasion_short",
	"occasion_kind",
	"sunrise",
	"sunset",
	"sunrise_text",
	"sunset_text",
	"moon_phase",
	"moon_illumination",
	"moon_phase_id",
	"moon_name",
	"moon_short",
	"moon_alias",
	"is_key_moon",
]

## Required multiplier & display keys returned by CampCalendarModel.climate_blessing_at().
const BLESSING_KEYS := [
	"id",
	"title",
	"short",
	"gold_mult",
	"wood_mult",
	"metal_mult",
	"material_mult",
]


static func is_valid_view_mode(mode: String) -> bool:
	return VALID_VIEW_MODES.has(mode)


static func is_valid_sound(kind: String) -> bool:
	return VALID_SOUNDS.has(kind)


static func is_valid_occasion_kind(kind: String) -> bool:
	return VALID_OCCASION_KINDS.has(kind)


static func is_valid_prayer_mode(mode: String) -> bool:
	return VALID_PRAYER_MODES.has(mode)


## Returns an isolated, schema-complete climate_chronicle dictionary with all three buckets.
static func normalize_chronicle(raw: Dictionary) -> Dictionary:
	var out := {}
	for key: String in CHRONICLE_KEYS:
		var bucket: Array = []
		var src: Variant = raw.get(key, [])
		if src is Array:
			for item in src:
				var s := String(item)
				if not s.is_empty() and not bucket.has(s):
					bucket.append(s)
		out[key] = bucket
	return out


## Validates climate_chronicle shape. Returns empty array on success.
static func validate_chronicle(chronicle: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in CHRONICLE_KEYS:
		if not chronicle.has(key):
			errors.append("climate_chronicle missing key: " + key)
		elif not (chronicle[key] is Array):
			errors.append("climate_chronicle.%s must be Array" % key)
	return errors


## Validates that a climate blessing respects the strict pure-positive (>= 1.0x) invariant.
static func validate_blessing(blessing: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in BLESSING_KEYS:
		if not blessing.has(key):
			errors.append("climate blessing missing key: " + key)
	if not errors.is_empty():
		return errors
	for mult_key: String in ["gold_mult", "wood_mult", "metal_mult", "material_mult"]:
		if float(blessing.get(mult_key, 0.0)) < 1.0:
			errors.append("climate blessing %s must be >= 1.0 (got %s)" % [mult_key, str(blessing.get(mult_key))])
	if float(blessing.get("recruit_discount", 0.0)) < 0.0:
		errors.append("climate blessing recruit_discount must be >= 0.0")
	return errors


## Validates CampCalendarModel.conditions() / CampDock.conditions dictionary completeness & ranges.
static func validate_conditions(cond: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key: String in CONDITIONS_KEYS:
		if not cond.has(key):
			errors.append("calendar conditions missing key: " + key)
	if not errors.is_empty():
		return errors
	if int(cond.day) < 1 or int(cond.year) < 1:
		errors.append("calendar conditions day/year must be >= 1")
	var s := int(cond.season)
	if s < 0 or s >= SEASONS_PER_YEAR:
		errors.append("calendar conditions season out of range: " + str(s))
	var d_s := int(cond.day_of_season)
	if d_s < 1 or d_s > DAYS_PER_SEASON:
		errors.append("calendar conditions day_of_season out of range: " + str(d_s))
	var w := int(cond.weather)
	if w < 0 or w >= WEATHER_COUNT:
		errors.append("calendar conditions weather out of range: " + str(w))
	var occ_kind := String(cond.occasion_kind)
	if not is_valid_occasion_kind(occ_kind):
		errors.append("calendar conditions invalid occasion_kind: " + occ_kind)
	if not String(cond.festival_id).is_empty() and not String(cond.special_event_id).is_empty():
		errors.append("calendar conditions festival and special_event must not collide")
	return errors
