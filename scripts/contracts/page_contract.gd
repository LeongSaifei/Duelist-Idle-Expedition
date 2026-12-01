class_name PageContract
extends RefCounted
## Standard cross-page environment value object and optional lifecycle adapter contract.
## Carries live environment values to pages without passing the dock node.
const CalendarModel = preload("res://scripts/models/camp/camp_calendar_model.gd")

const ENVIRONMENT_KEYS: Array[String] = [
	"daylight",
	"season",
	"sky_z",
	"wind",
	"minute",
	"weather",
	"rain_rate",
	"snow_rate",
	"snow_depth",
	"wetness",
	"storm",
	"moon_phase",
	"phenomena_vec",
	"celestial_vec",
	"frost",
	"camp_level",
	"npc_env",
	"festival_id",
	"event_id",
	"term_decor",
	"weather_category",
	"weather_label",
	"calendar_context",
]


## Standalone page scenes do not have a management-window input dispatcher.
static func route_standalone_shortcut(page: Control, event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	if not page.is_visible_in_tree() or not page.get_window().visible:
		return
	var services := AppServices.of(page)
	var owner: Node = page
	while services != null and owner != null and not owner is Window:
		if owner.has_meta("game_page") and services.pages.get_node_by_key(str(owner.get_meta("game_page"))) == owner:
			return
		owner = owner.get_parent()
	var viewport := page.get_viewport()
	var focus := viewport.gui_get_focus_owner()
	if not (focus is LineEdit or focus is TextEdit) and page.handle_shortcut(event, viewport):
		viewport.set_input_as_handled()


static func make_environment(camp_dock: Node, presentation: Dictionary = {}) -> Dictionary:
	if not is_instance_valid(camp_dock):
		return {}
	var cond: Dictionary = camp_dock.conditions if "conditions" in camp_dock and camp_dock.conditions is Dictionary else {}
	var weather_obj: Variant = camp_dock.weather if "weather" in camp_dock else null
	var phen: Dictionary = camp_dock.phenomena if "phenomena" in camp_dock and camp_dock.phenomena is Dictionary else {}
	var intra_d: Dictionary = phen.get("intraday", {}) if phen.get("intraday") is Dictionary else {}
	var base_frost := float(weather_obj.frost) if weather_obj != null and "frost" in weather_obj else 0.0
	var eff_frost := maxf(base_frost, float(intra_d.get("frost_now", 0.0)) * 0.65)
	var npc_env: Dictionary = {}
	if "villagers" in camp_dock and is_instance_valid(camp_dock.villagers) and camp_dock.villagers.has_method("current_env_context"):
		npc_env = camp_dock.villagers.current_env_context()
		npc_env["minute"] = float(camp_dock.current_minute) if "current_minute" in camp_dock else 0.0
	var weather_rates := Vector2(weather_obj.rates) if weather_obj != null and "rates" in weather_obj else Vector2.ZERO
	var blessing: Dictionary = camp_dock.climate_blessing if "climate_blessing" in camp_dock and camp_dock.climate_blessing is Dictionary else {}
	var hq_level := int(camp_dock.headquarters_level) if "headquarters_level" in camp_dock else 1
	var camp_snap: Variant = presentation.get("camp", {})
	var camp_level := int(camp_snap.get("level", hq_level)) if camp_snap is Dictionary else hq_level
	return {
		"daylight": Vector3(camp_dock.daylight) if "daylight" in camp_dock and camp_dock.daylight is Vector3 else Vector3.ZERO,
		"season": int(cond.get("season", 0)),
		"sky_z": float(weather_obj.sky.z) if weather_obj != null and "sky" in weather_obj else 0.0,
		"wind": float(camp_dock.wind) if "wind" in camp_dock else 0.0,
		"minute": float(camp_dock.current_minute) if "current_minute" in camp_dock else 720.0,
		"weather": int(cond.get("weather", 0)),
		"rain_rate": float(weather_obj.rates.x) if weather_obj != null and "rates" in weather_obj else 0.0,
		"snow_rate": float(weather_obj.rates.y) if weather_obj != null and "rates" in weather_obj else 0.0,
		"snow_depth": float(weather_obj.snow_depth.y) if weather_obj != null and "snow_depth" in weather_obj else 0.0,
		"wetness": float(weather_obj.wetness) if weather_obj != null and "wetness" in weather_obj else 0.0,
		"storm": Vector3(weather_obj.storm) if weather_obj != null and "storm" in weather_obj else Vector3.ZERO,
		"moon_phase": float(cond.get("moon_phase", 0.5)),
		"phenomena_vec": Vector4(camp_dock.phenomena_vec) if "phenomena_vec" in camp_dock else Vector4.ZERO,
		"celestial_vec": Vector4(camp_dock.celestial_vec) if "celestial_vec" in camp_dock else Vector4.ZERO,
		"frost": eff_frost,
		"camp_level": camp_level,
		"npc_env": npc_env,
		"festival_id": String(camp_dock.active_festival_id) if "active_festival_id" in camp_dock else "",
		"event_id": String(camp_dock.active_event_id) if "active_event_id" in camp_dock else "",
		"term_decor": String(camp_dock.active_term_decor) if "active_term_decor" in camp_dock else "",
		"weather_category": weather_category(cond, weather_rates),
		"weather_label": String(cond.get("weather_name", cond.get("weather_label", GameText.interface("page_contract.make_environment")))),
		"calendar_context": {
			"day": int(cond.get("day", 0)),
			"festival_id": String(cond.get("festival_id", "")),
			"special_event_id": String(cond.get("special_event_id", "")),
			"occasion_id": String(cond.get("occasion_id", "")),
			"occasion_name": String(cond.get("occasion_name", "")),
			"occasion_kind": String(cond.get("occasion_kind", "")),
			"blessing": blessing.duplicate(true),
		},
	}


static func make_page_environment(camp_dock: Control, clock_text: String, chronicle: Dictionary,
		event: StringName, minute: int) -> Dictionary:
	return {
		"conditions": camp_dock.conditions,
		"active_phenomena": camp_dock.phenomena.get("active_ids", []),
		"temperature": camp_dock.temperature,
		"target_rates": camp_dock.weather.target_rates,
		"overrides": camp_dock.calendar.overrides,
		"season_override": camp_dock.calendar.season_override,
		"weather_override": camp_dock.calendar.weather_override,
		"festival_override": camp_dock.calendar.festival_override,
		"event_override": camp_dock.calendar.event_override,
		"clock_text": clock_text,
		"climate_chronicle": chronicle,
		"display_event": event,
		"display_minute": minute,
	}


static func weather_category(conditions: Dictionary, rates: Vector2) -> String:
	if rates.x > 0.05:
		return "rain"
	if rates.y > 0.05:
		return "snow"
	var raw: Variant = conditions.get("weather", conditions.get("weather_id", "sunny"))
	if raw is int:
		return CalendarModel.weather_category_for(int(raw))
	var id := str(raw.get("id", raw.get("kind", "sunny")) if raw is Dictionary else raw).to_lower()
	for tag in ["rain", "storm", "drizzle", "typhoon", "shower"]:
		if id.contains(tag):
			return "rain"
	for tag in ["snow", "fog", "frost", "mist", "sleet", "cold"]:
		if id.contains(tag):
			return "snow"
	return "sunny"


static func validate_environment(env: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ENVIRONMENT_KEYS:
		if not env.has(key):
			errors.append("missing environment key: " + key)
	return errors
