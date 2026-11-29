shader_type canvas_item;
render_mode unshaded;
uniform bool ground_decoration = false;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_ground_light.gdshaderinc"
uniform bool cast_shadow = false;
uniform bool contact_shadow = false;
uniform bool receive_ground_light = false;
varying vec2 camp_position;

void vertex() {
	if (cast_shadow) {
		// Keep the contact edge anchored at the foot of the building; soften sun skew when overcast.
		float sun_clear = 1.0 - camp_climate.y * 0.75;
		VERTEX.x -= UV.y * 16.0 * camp_daylight.z * sun_clear;
		VERTEX.y += UV.y * 3.0 * camp_daylight.y * sun_clear;
	}
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	if (cast_shadow || contact_shadow) {
		// Realistic sun/snow/night/overcast-aware neutral ground shadows (replaces hardcoded green!).
		vec3 earth_shadow = vec3(0.14, 0.12, 0.10);
		vec3 snow_shadow = vec3(0.24, 0.32, 0.44);
		vec3 night_shadow = vec3(0.05, 0.07, 0.13);
		float snow = clamp(camp_snow_depth.y + (camp_climate.x > 2.5 ? 0.15 : 0.0), 0.0, 1.0);
		vec3 s_col = mix(earth_shadow, snow_shadow, snow);
		s_col = mix(s_col, night_shadow, camp_daylight.x * 0.85);
		float overcast_soft = contact_shadow ? (1.0 - 0.25 * camp_climate.y) : (1.0 - 0.62 * camp_climate.y);
		float night_fade = contact_shadow ? (1.0 - 0.35 * camp_daylight.x) : (1.0 + 0.35 * camp_daylight.y - 0.62 * camp_daylight.x);
		COLOR = vec4(s_col, clamp(COLOR.a * overcast_soft * night_fade, 0.0, 0.48));
	} else {
		vec3 col = camp_ambient(ground_decoration ? camp_decoration_weather(COLOR.rgb, UV) : COLOR.rgb);
		if (receive_ground_light) {
			col += camp_ground_spill_rgb(camp_position) * vec3(0.45, 0.34, 0.22) * (0.20 + 0.80 * COLOR.rgb);
		}
		COLOR.rgb = col;
	}
}
