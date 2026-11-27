class_name PageContract
extends RefCounted
## Standard cross-page environment value object and optional lifecycle adapter contract.
## Bridges unified EnvironmentContext dictionaries cleanly to existing page APIs without breaking legacy signatures.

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
]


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
	}


static func validate_environment(env: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	for key in ENVIRONMENT_KEYS:
		if not env.has(key):
			errors.append("missing environment key: " + key)
	return errors
