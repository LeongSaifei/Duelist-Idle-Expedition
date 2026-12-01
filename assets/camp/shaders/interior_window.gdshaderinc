#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_sky_field.gdshaderinc"
#include "res://assets/camp/shaders/camp_air_field.gdshaderinc"

// The cached room art stores sky (0.92), outdoor scenery (0.96) and interior
// woodwork (1.0) in alpha. The opaque room art occludes both weather layers.
vec4 interior_window(vec4 art, vec3 lit, vec2 uv, vec4 opening, float motion) {
	float shade = clamp(camp_climate.y * 0.28 + camp_storm.x * 0.18 + camp_climate.w * 0.08, 0.0, 0.62);
	vec3 indirect = lit * mix(vec3(1.0), vec3(0.66, 0.75, 0.88), shade);
	indirect += vec3(0.045, 0.012, 0.010) * clamp(camp_phenomena.z, 0.0, 1.0) * camp_daylight.x;
	indirect += vec3(0.032, 0.014, 0.008) * clamp(camp_phenomena_ext.x, 0.0, 1.0) * (1.0 - camp_daylight.x * 0.5);
	indirect += vec3(0.008, 0.026, 0.022) * clamp(camp_phenomena_ext.w, 0.0, 1.0) * camp_daylight.x;
	if (camp_rare_weather.x > 0.5 && camp_rare_weather.y > 0.05) {
		float ri = clamp(camp_rare_weather.y, 0.0, 1.0);
		if (camp_rare_weather.x < 1.5) {
			indirect = mix(indirect, indirect * vec3(0.56, 0.64, 0.86) + vec3(0.018, 0.014, 0.010), clamp(camp_rare_weather.z * 0.75 + ri * 0.20, 0.0, 0.80));
		} else if (camp_rare_weather.x < 3.5 && camp_rare_weather.x > 2.5) {
			indirect += vec3(0.018, 0.024, 0.032) * ri;
		} else if (camp_rare_weather.x < 4.5 && camp_rare_weather.x > 3.5) {
			indirect += vec3(0.028, 0.012, 0.018) * ri * (1.0 - camp_daylight.x * 0.6);
		} else if (camp_rare_weather.x > 4.5) {
			indirect += vec3(0.034, 0.008, 0.016) * ri;
		}
	}
	bool crim_flash = abs(camp_rare_weather.x - 5.0) < 0.25 && camp_rare_weather.y > 0.1;
	indirect += (crim_flash ? vec3(0.24, 0.10, 0.14) : vec3(0.15, 0.17, 0.22)) * camp_lightning_flash() * motion;
	if (art.a > 0.98 || art.a < 0.90) {
		return vec4(indirect, art.a);
	}
	vec2 pixel = uv * vec2(560.0, 350.0);
	vec2 vista = clamp((pixel - opening.xy) / opening.zw, vec2(0.0), vec2(1.0));
	vec3 outdoor = camp_decoration_weather(indirect, vista);
	if (art.a < 0.94) {
		outdoor = camp_sky_at(vista, opening.zw * 2.0, motion, false, pixel).rgb;
	}
	vec4 air = camp_air_at(vista, opening.zw * 2.0, motion, 1.0);
	outdoor = mix(outdoor, air.rgb, air.a);
	// Soft atmospheric mist haze & distant lightning glow inside window panes
	float dense_mist = clamp(camp_climate.w - 0.55, 0.0, 1.45);
	if (dense_mist > 0.01) {
		vec3 mist_tint = camp_ambient(vec3(0.84, 0.89, 0.92));
		outdoor = mix(outdoor, mist_tint, clamp(dense_mist * 0.24 * (0.45 + 0.55 * vista.y), 0.0, 0.42));
	}
	outdoor += vec3(0.20, 0.23, 0.28) * camp_lightning_flash() * motion;
	// Petals, autumn leaves and summer fireflies share the outdoor wind field.
	bool spring = camp_climate.x < 0.5;
	bool autumn = abs(camp_climate.x - 2.0) < 0.5;
	float flies = camp_phenomena.w;
	if ((spring || autumn || flies > 0.0) && max(camp_precipitation.x, camp_precipitation.y) < 0.1) {
		float t = TIME * motion;
		vec2 drift = vec2(camp_wind * t * 8.0 + sin(t + pixel.y * 0.08) * 1.5, t * 5.0);
		vec2 cell = (pixel - drift) / vec2(30.0, 25.0);
		float seed = camp_hash(floor(cell));
		vec2 mote = (fract(cell) - vec2(seed, camp_hash(floor(cell) + 11.0))) * vec2(30.0, 25.0);
		vec3 tint = flies > 0.0 ? vec3(0.92, 1.0, 0.56) : (spring ? vec3(0.96, 0.76, 0.8) : vec3(0.82, 0.4, 0.2));
		float strength = flies > 0.0 ? flies * (0.65 + 0.35 * sin(t + seed * 6.0)) : (1.0 - camp_daylight.x) * 0.7;
		outdoor = mix(outdoor, tint, strength * step(0.5, seed) * (1.0 - smoothstep(0.45, 1.1, length(mote))));
	}
	// Subtle indoor window corner frost crystals during freezing cold / 寒霜 / 雾凇 / 冻雨 / deep snow!
	float pane_frost = max(max(camp_frost * 0.75, camp_microclimate.w), camp_snow_depth.y * 0.55);
	if (pane_frost > 0.22) {
		float edge_d = min(min(vista.x, 1.0 - vista.x), min(vista.y, 1.0 - vista.y));
		float corner = (1.0 - smoothstep(0.0, 0.20, edge_d)) * (0.45 + 0.55 * camp_noise(pixel * 0.22));
		float crystal = step(0.66, camp_hash(floor(pixel * 0.5))) * 0.22;
		vec3 frost_col = camp_ambient(vec3(0.86, 0.94, 0.99));
		outdoor = mix(outdoor, frost_col, clamp((corner + crystal * corner) * smoothstep(0.22, 0.85, pane_frost) * 0.52, 0.0, 0.55));
	}
	// Subtle vertical raindrop glass beads gliding down window glass during rain / freezing rain!
	if (camp_precipitation.x > 0.28 && motion > 0.0) {
		float gt = TIME * motion;
		vec2 g_cell = floor((pixel - vec2(0.0, gt * 9.0)) / vec2(14.0, 18.0));
		float g_seed = camp_hash(g_cell + vec2(37.0, 19.0));
		vec2 g_d = fract((pixel - vec2(0.0, gt * 9.0)) / vec2(14.0, 18.0)) - vec2(0.5);
		float bead = step(0.78, g_seed) * (1.0 - smoothstep(0.06, 0.16, length(g_d * vec2(1.6, 0.55))));
		outdoor = mix(outdoor, camp_ambient(vec3(0.82, 0.90, 0.96)), bead * clamp(camp_precipitation.x * 0.25, 0.0, 0.36));
	}
	return vec4(outdoor, 1.0);
}
