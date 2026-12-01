// One light field in authored camp coordinates: sprites never restart the cloud
// pattern at their own texture edges. The 1280x160 canvas scales as a unit.
uniform float lighting_strength : hint_range(0.0, 1.0) = 0.8;
global uniform vec3 camp_daylight;
// Season index, cloud cover, precipitation (+rain / -snow), low mist.
global uniform vec4 camp_climate;
// Storm shading, hail and electrical activity.
global uniform vec3 camp_storm;
// Signed horizontal wind, and independent rain / snow rates.
global uniform float camp_wind;
global uniform vec2 camp_precipitation;

// Accumulated snowfall on roofs (x) and the ground (y).
global uniform vec2 camp_snow_depth;
// Frozen puddle volume and the frozen fraction of the snow surface.
global uniform vec2 camp_ice;
// Standing rain/melt surface wetness.
global uniform float camp_wetness;
// Active lightning bolt age (x >= 0 during storm) and strike index (y).
global uniform vec2 camp_lightning;
// Night & late-night lighting schedule: x=default window_lit, y=plaque_lamp, z=street_lamp, w=forge_hearth.
global uniform vec4 camp_night_schedule;
// Lunar phase (x in 0..1: 0=New, 0.25=First Quarter, 0.5=Full, 0.75=Last Quarter) and illumination (y in 0..1).
global uniform vec2 camp_moon;
// Live phenomena intensities: x=rainbow, y=meteors, z=blood_moon, w=fireflies.
global uniform vec4 camp_phenomena;
// Strict astronomical positions: x=sun_x(0..1 E->W), y=sun_alt(-0.5..1), z=moon_x(0..1 E->W), w=moon_alt(-0.5..1).
global uniform vec4 camp_celestial;
// Surface & airborne crystalline hoarfrost intensity (0..1).
global uniform float camp_frost;
// Extended dynamic sky phenomena: x=afterglow(火烧云), y=halo(日/月晕), z=double_rainbow(双虹), w=aurora(寒夜极光).
global uniform vec4 camp_phenomena_ext;
// Fine microclimate: x=season_progress(0..1), y=heat_haze(酷暑/入道云), z=dust_haze(浮尘), w=rime_glaze(雾凇/冻雨).
global uniform vec4 camp_microclimate;
// Multi-year rare weather spectacle: x=rare_kind(1=日食,2=流星雨,3=钻石尘,4=花吹雪,5=赤霞雷暴), y=intensity, z=phase, w=accent.
global uniform vec4 camp_rare_weather;
global uniform float ui_motion_enabled;
global uniform float ui_shader_time;

float camp_lightning_flash() {
	if (camp_storm.z <= 0.0 || camp_lightning.x < 0.0) {
		return 0.0;
	}
	float age = camp_lightning.x;
	float main_pulse = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.08, 0.42, age));
	float restrike = smoothstep(0.18, 0.24, age) * (1.0 - smoothstep(0.26, 0.62, age)) * 0.55;
	return clamp(main_pulse + restrike, 0.0, 1.0) * camp_storm.z;
}

float camp_rain_rate(float t) {
	float rate = camp_precipitation.x;
	// Thunder showers move past in bands, while steady rain keeps its intensity.
	return rate * mix(1.0, 0.77 + 0.23 * sin(t * 0.56), camp_storm.z);
}

vec3 camp_ambient(vec3 color) {
	float moon_lum = clamp(camp_moon.y, 0.0, 1.0);
	float blood = clamp(camp_phenomena.z, 0.0, 1.0);
	float moon_boost = mix(0.87, 1.13, moon_lum);
	vec3 moon_tint = mix(vec3(0.27, 0.37, 0.56), vec3(0.40, 0.26, 0.34), blood * 0.65);
	vec3 moon_floor = mix(vec3(0.010, 0.021, 0.046), vec3(0.032, 0.014, 0.018), blood * 0.75);
	vec3 moonlit = color * moon_tint * moon_boost + moon_floor * mix(0.75, 1.25, moon_lum);
	vec3 ambient = mix(color, moonlit, camp_daylight.x);
	ambient *= mix(vec3(1.0), vec3(0.75, 0.81, 0.89), camp_climate.y * (1.0 - 0.55 * camp_daylight.x));
	ambient *= 1.0 - 0.14 * max(camp_storm.x, camp_storm.z);
	ambient *= mix(vec3(1.0), vec3(1.10, 0.84, 0.73), camp_daylight.y);
	if (camp_phenomena_ext.x > 0.02) {
		ambient = mix(ambient, ambient * vec3(1.14, 0.84, 0.72) + vec3(0.032, 0.012, 0.008), clamp(camp_phenomena_ext.x, 0.0, 1.0) * 0.36);
	}
	if (camp_phenomena_ext.w > 0.02 && camp_daylight.x > 0.35) {
		ambient += vec3(0.010, 0.032, 0.026) * clamp(camp_phenomena_ext.w, 0.0, 1.0) * camp_daylight.x;
	}
	float dust_v = max(camp_microclimate.z, 0.0);
	float warm_mist_v = max(-camp_microclimate.z, 0.0);
	float sultry_v = max(-camp_microclimate.y, 0.0);
	if (dust_v > 0.02) {
		ambient = mix(ambient, ambient * vec3(1.08, 0.96, 0.80) + vec3(0.028, 0.020, 0.008) * (1.0 - camp_daylight.x * 0.65), clamp(dust_v, 0.0, 1.0) * 0.44);
	}
	if (warm_mist_v > 0.02) {
		ambient = mix(ambient, ambient * vec3(1.07, 0.99, 0.94) + vec3(0.030, 0.020, 0.014) * (1.0 - camp_daylight.x * 0.70), clamp(warm_mist_v, 0.0, 1.0) * 0.36);
	}
	if (sultry_v > 0.02) {
		ambient = mix(ambient, ambient * vec3(0.94, 0.87, 0.80) + vec3(0.018, 0.012, 0.006), clamp(sultry_v, 0.0, 1.0) * 0.42);
	}
	float chill_glaze = max(clamp(camp_frost, 0.0, 1.0) * 0.40, clamp(camp_microclimate.w, 0.0, 1.0) * 0.48);
	if (chill_glaze > 0.01) {
		ambient = mix(ambient, ambient * vec3(0.94, 0.99, 1.07) + vec3(0.014, 0.020, 0.030) * (1.0 - camp_daylight.x * 0.55), chill_glaze);
	}
	// Multi-year rare weather unified scene tint (affects buildings, ground, trees & indoor bounce).
	float rk = camp_rare_weather.x;
	float ri = clamp(camp_rare_weather.y, 0.0, 1.0);
	if (rk > 0.5 && ri > 0.01) {
		if (rk < 1.5) {
			// 日食：白昼骤暗为幽蓝暮色并带微弱灼金日冕边缘光
			float ec = clamp(camp_rare_weather.z * 0.78 + ri * 0.22, 0.0, 0.92);
			vec3 ec_col = color * vec3(0.24, 0.31, 0.50) + vec3(0.026, 0.020, 0.014) * (0.5 + 0.5 * camp_rare_weather.w);
			ambient = mix(ambient, ec_col, ec * (1.0 - camp_daylight.x * 0.85));
		} else if (rk < 2.5) {
			// 流星雨：清澈银靛星雨辉光
			ambient += vec3(0.014, 0.022, 0.044) * ri;
		} else if (rk < 3.5) {
			// 钻石尘：极寒澄空银白冰晶折射清辉
			ambient = mix(ambient, ambient * vec3(0.96, 1.03, 1.12) + vec3(0.028, 0.034, 0.044) * camp_rare_weather.z, ri * 0.42);
		} else if (rk < 4.5) {
			// 花吹雪：满庭绯粉樱光暖晕
			ambient = mix(ambient, ambient * vec3(1.09, 0.94, 0.98) + vec3(0.034, 0.016, 0.022) * camp_rare_weather.z, ri * 0.42);
		} else {
			// 赤霞雷暴：赤紫超雷云浓烈压境光感
			ambient = mix(ambient, ambient * vec3(1.06, 0.70, 0.78) + vec3(0.036, 0.008, 0.016), ri * 0.48);
		}
	}
	float flash = camp_lightning_flash();
	if (flash > 0.001) {
		bool crimson_bolt = abs(camp_rare_weather.x - 5.0) < 0.25 && camp_rare_weather.y > 0.1;
		vec3 flash_mul = crimson_bolt ? vec3(0.95, 0.42, 0.56) : vec3(0.58, 0.68, 0.88);
		vec3 flash_add = crimson_bolt ? vec3(0.12, 0.04, 0.08) : vec3(0.06, 0.09, 0.15);
		ambient += color * flash_mul * flash + flash_add * flash;
	}
	return ambient;
}

float camp_lamps() {
	float ec_lamp = (abs(camp_rare_weather.x - 1.0) < 0.25) ? clamp(camp_rare_weather.z * 0.95 + camp_rare_weather.y * 0.35, 0.0, 1.0) : 0.0;
	return max(smoothstep(0.34, 0.83, camp_daylight.x), ec_lamp);
}

vec3 camp_lamplight(vec3 color, float mask) {
	return mix(color, vec3(1.0, 0.74, 0.36), clamp(mask * camp_lamps(), 0.0, 1.0));
}
float camp_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float camp_noise(vec2 p) {
	vec2 cell = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(camp_hash(cell), camp_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(camp_hash(cell + vec2(0.0, 1.0)), camp_hash(cell + vec2(1.0)), f.x), f.y);
}
vec2 camp_coordinates(vec2 canvas_position) {
	return (canvas_position - vec2(37.0, 34.0)) / vec2(1206.0, 124.0);
}
float camp_cloud_shadow(vec2 p, float t) {
	vec2 drift = vec2(-t * 0.008, t * 0.003);
	float clouds = camp_noise(vec2(p.x * 5.5 + p.y * 0.32, p.y * 1.1) + drift);
	clouds += camp_noise(vec2(p.x * 11.0, p.y * 2.2) + drift * 1.4) * 0.22;
	return smoothstep(0.38, 0.83, clouds);
}
float camp_sunbeams(vec2 p, float t) {
	float sun_above = smoothstep(-0.02, 0.14, camp_celestial.y);
	float slant = clamp((camp_celestial.x - 0.5) * 1.45 / max(0.32, max(camp_celestial.y, 0.0) + 0.16), -1.35, 1.35);
	float axis = p.x + p.y * slant * 0.24 + sin(t * 0.07) * 0.004;
	float a = (axis - (0.20 + camp_celestial.x * 0.14)) / 0.036;
	float b = (axis - (0.36 + camp_celestial.x * 0.14)) / 0.064;
	float c = (axis - (0.64 + camp_celestial.x * 0.14)) / 0.044;
	float fog_damp = 1.0 - clamp((camp_climate.w - 0.75) * 0.65, 0.0, 0.75);
	return (exp(-a * a) + exp(-b * b) * 0.68 + exp(-c * c) * 0.55)
		* (1.0 - camp_cloud_shadow(p, t) * 0.55) * sun_above * (1.0 - camp_daylight.x) * (1.0 - camp_climate.y * 0.82) * fog_damp;
}
vec3 camp_surface_light(vec3 color, vec2 p, float t, float facing) {
	float shade = camp_cloud_shadow(p, t);
	float shaft = camp_sunbeams(p, t);
	float low_sun = 1.0 - smoothstep(0.08, 0.58, max(camp_celestial.y, 0.0));
	vec3 sun_tint = mix(vec3(1.0, 0.88, 0.64), vec3(1.0, 0.68, 0.36), low_sun * 0.78);
	vec3 shadow_color = vec3(0.78, 0.85, 0.89);
	color *= mix(vec3(1.0), shadow_color, shade * lighting_strength * 0.65);
	color += sun_tint * lighting_strength
		* (shaft * (0.095 + 0.045 * low_sun) + facing * (1.0 - shade * 0.6) * (0.055 + 0.025 * low_sun));
	return camp_ambient(color);
}

vec3 camp_decoration_weather(vec3 color, vec2 uv) {
	color *= mix(vec3(1.0), vec3(0.72, 0.79, 0.82), camp_wetness);
	float exposure = 1.0 - smoothstep(0.1, 0.85, uv.y);
	float ice_coat = max(camp_microclimate.w, camp_frost * 0.65);
	color = mix(color, vec3(0.84, 0.94, 0.99), exposure * ice_coat * 0.55);
	return mix(color, vec3(0.88, 0.92, 0.92), exposure * camp_snow_depth.y);
}


// Direct illumination through a window follows the active sun or moon.
float camp_window_slant() {
	float azimuth = mix(camp_celestial.x, camp_celestial.z, camp_daylight.x);
	return clamp((0.5 - azimuth) * 0.8, -0.36, 0.36);
}

float camp_window_transmission() {
	return clamp(1.0 - camp_climate.y * 0.72 - camp_climate.w * 0.18 - camp_storm.x * 0.3, 0.04, 1.0);
}
