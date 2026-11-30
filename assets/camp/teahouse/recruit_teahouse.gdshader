shader_type canvas_item;
render_mode unshaded;


#include "res://assets/camp/shaders/interior_window.gdshaderinc"
uniform vec4 window_opening = vec4(204,68,144,84);
uniform float tier = 0.0;
uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform vec2 focus_uv = vec2(0.5, 0.72);
uniform float selection_strength : hint_range(0.0, 1.0) = 0.0;
uniform float refresh_veil : hint_range(0.0, 1.0) = 0.0;
uniform float hearth_flare : hint_range(0.0, 1.0) = 0.0;

float hash2(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float radial_pool(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / max(radii, vec2(0.001));
	return exp(-dot(d, d) * 2.2);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);

	float t = elapsed * motion_enabled;
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);

	vec3 color = tex.rgb;
	color = mix(color, color * vec3(0.95, 0.97, 1.03), rain * 0.28);
	color = mix(color, color * vec3(0.98, 1.00, 1.04), snow * 0.24);

	// 1. Slanted shoji Kumiko lattice sunlight / dusk / moonlight shaft onto woven tatami floor
	vec3 day_beam = vec3(1.00, 0.96, 0.80);
	vec3 dusk_beam = vec3(1.00, 0.72, 0.40);
	vec3 night_beam = vec3(0.58, 0.76, 1.00);
	vec3 beam_col = mix(day_beam, dusk_beam, twilight * 0.86);
	beam_col = mix(beam_col, night_beam, night * 0.88);

	float slant = camp_window_slant();
	float floor_t = clamp((q_uv.y - 0.51) / 0.48, 0.0, 1.0);
	float sx = q_uv.x - floor_t * slant * 0.50;
	float floor_fade = smoothstep(0.0, 0.08, floor_t) * smoothstep(1.0, 0.60, floor_t);
	float in_win = smoothstep(0.28, 0.30, sx) * smoothstep(0.71, 0.69, sx);
	// Soft Kumiko shoji frame grid shadow on left & right flanking screens
	float in_open = smoothstep(0.36, 0.38, sx) * smoothstep(0.62, 0.60, sx);
	float v_bar = smoothstep(0.07, 0.17, abs(fract((sx - 0.28) * 28.0) - 0.5));
	float h_bar = smoothstep(0.08, 0.19, abs(fract(floor_t * 6.5) - 0.5));
	float lattice = mix(0.45 + 0.55 * v_bar * h_bar, 1.0, in_open);
	float floor_light = in_win * floor_fade * lattice * step(0.51, q_uv.y);

	// Airborne diagonal sunbeam veil descending from the veranda window
	float air_t = clamp((q_uv.y - 0.20) / 0.62, 0.0, 1.0);
	float air_cx = 0.493 + air_t * 0.11;
	float air_lat = smoothstep(1.0, 0.14, abs(q_uv.x - air_cx) / mix(0.14, 0.24, air_t));
	float air_vert = smoothstep(0.0, 0.18, air_t) * smoothstep(1.0, 0.28, air_t);
	float air_mask = air_lat * air_vert * step(0.20, q_uv.y);

	float sun_power = mix(0.135, 0.155, twilight) * (1.0 - rain * 0.48);
	sun_power = mix(sun_power, 0.085, night) * camp_window_transmission();
	color += beam_col * floor_light * sun_power * 1.12;
	color += beam_col * air_mask * sun_power * 0.42;

	// 2. Two warm flickering paper tea lanterns flanking the shoji veranda
	float flick_l = 0.94 + 0.06 * sin(t * 2.9 + 0.5);
	float flick_r = 0.94 + 0.06 * sin(t * 2.6 + 2.2);
	float lan_power = mix(0.11, 0.28, max(night, twilight * 0.55)) * (1.0 + min(tier, 4.0) * 0.03);
	float pool_l = radial_pool(q_uv, vec2(0.243, 0.182), vec2(0.14, 0.23)) * flick_l;
	float pool_r = radial_pool(q_uv, vec2(0.728, 0.182), vec2(0.14, 0.23)) * flick_r;
	color += vec3(1.0, 0.78, 0.38) * (pool_l + pool_r) * lan_power;

	// 3. Simmering tea brazier charcoal ember glow + click flare
	float hearth_flick = 0.88 + 0.12 * sin(t * 7.8);
	float hearth_pool = radial_pool(q_uv, vec2(0.832, 0.488), vec2(0.10, 0.14)) * hearth_flick;
	color += vec3(1.0, 0.56, 0.20) * hearth_pool * (mix(0.14, 0.29, night) + hearth_flare * 0.34);

	// 4. Floating pixel dust motes catching shoji sunlight
	float mote = 0.0;
	for (int i = 0; i < 10; i++) {
		float fi = float(i);
		float mx = fract(0.24 + fi * 0.053 + t * 0.008 * (0.6 + hash2(vec2(fi, 3.0))));
		float my = fract(0.24 + fi * 0.061 + sin(t * 0.65 + fi * 1.6) * 0.025);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += 0.20 + 0.12 * sin(t * 2.2 + fi * 1.9);
		}
	}
	color += beam_col * mote * (0.40 + 0.60 * max(air_mask, floor_light));

	// 5. Soft architectural vignette + selection spotlight + refresh light veil
	float top_ao = smoothstep(0.08, 0.0, q_uv.y) * 0.15;
	float bot_ao = smoothstep(0.91, 1.0, q_uv.y) * 0.14;
	float side_ao = smoothstep(0.04, 0.0, min(q_uv.x, 1.0 - q_uv.x)) * 0.12;
	color *= 1.0 - (top_ao + bot_ao + side_ao);

	if (selection_strength > 0.001) {
		float spot = radial_pool(q_uv, focus_uv, vec2(0.20, 0.28));
		float dim_outside = mix(0.85, 1.06, spot);
		color *= mix(1.0, dim_outside, selection_strength);
		color += vec3(0.055, 0.042, 0.018) * spot * selection_strength;
	}

	if (refresh_veil > 0.001) {
		color = mix(color, vec3(0.96, 0.90, 0.76), refresh_veil * 0.34);
	}

	COLOR = interior_window(tex, clamp(color, 0.0, 1.0), UV, window_opening, motion_enabled);
}
