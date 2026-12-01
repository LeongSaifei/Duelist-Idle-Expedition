shader_type canvas_item;
render_mode unshaded;

#include "res://assets/camp/shaders/interior_window.gdshaderinc"

uniform vec4 window_opening = vec4(52.0, 56.0, 224.0, 94.0);
uniform float tier = 0.0;
uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform float blueprint_mode : hint_range(0.0, 1.0) = 0.0;
uniform float upgrade_flash : hint_range(0.0, 1.0) = 0.0;
uniform float lantern_flare : hint_range(0.0, 1.0) = 0.0;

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
	color = mix(color, color * vec3(0.95, 0.97, 1.03), rain * 0.24);
	color = mix(color, color * vec3(0.98, 1.00, 1.04), snow * 0.20);
	// Slight quiet dimming when night falls so the Andon desk lantern & scale model glow warmly
	color *= mix(1.0, 0.78, night * 0.85);

	// 1. Slanted sunlight / dusk / moonlight shaft entering the wide Shoin Kumiko window
	vec3 day_beam = vec3(1.00, 0.95, 0.78);
	vec3 dusk_beam = vec3(1.00, 0.72, 0.40);
	vec3 night_beam = vec3(0.58, 0.76, 1.00);
	vec3 beam_col = mix(day_beam, dusk_beam, twilight * 0.86);
	beam_col = mix(beam_col, night_beam, night * 0.88);

	float slant = camp_window_slant();
	float beam_t = clamp((q_uv.y - 0.38) / 0.54, 0.0, 1.0);
	float sx = q_uv.x - beam_t * slant * 0.42;
	float in_win = smoothstep(0.08, 0.12, sx) * smoothstep(0.50, 0.46, sx);
	float beam_vert = smoothstep(0.0, 0.14, beam_t) * smoothstep(1.0, 0.42, beam_t);
	float sun_power = mix(0.13, 0.15, twilight) * (1.0 - rain * 0.44);
	sun_power = mix(sun_power, 0.075, night) * camp_window_transmission();
	color += beam_col * in_win * beam_vert * step(0.38, q_uv.y) * sun_power;

	// 2. Warm flickering Andon desk lantern (行灯) on the left corner of the architect's table
	float flick = 0.93 + 0.07 * sin(t * 3.1 + 0.4);
	float lamp_power = mix(0.18, 0.40, max(night, twilight * 0.62)) * (1.0 + min(tier, 4.0) * 0.025) + lantern_flare * 0.36;
	float lamp_pool = radial_pool(q_uv, vec2(0.132, 0.695), vec2(0.16 + lantern_flare * 0.04, 0.24 + lantern_flare * 0.04)) * flick;
	color += vec3(1.00, 0.76, 0.36) * lamp_pool * lamp_power;

	// 3. Soft warm spotlight centered on the architectural scale model / drafting tabletop
	float table_pool = radial_pool(q_uv, vec2(0.323, 0.74), vec2(0.24, 0.18));
	color += mix(vec3(1.0, 0.86, 0.56), vec3(0.55, 0.82, 1.0), blueprint_mode) * table_pool * (0.06 + blueprint_mode * 0.08 + upgrade_flash * 0.22);

	// 4. Floating pixel dust motes catching window light over the drafting table
	float mote = 0.0;
	for (int i = 0; i < 10; i++) {
		float fi = float(i);
		float mx = fract(0.10 + fi * 0.044 + t * 0.007 * (0.6 + hash2(vec2(fi, 5.0))));
		float my = fract(0.20 + fi * 0.068 + sin(t * 0.62 + fi * 1.7) * 0.024);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += 0.18 + 0.10 * sin(t * 2.0 + fi * 1.8);
		}
	}
	color += beam_col * mote * (0.35 + 0.65 * in_win * beam_vert);

	// 5. Architectural eaves & corner vignette
	float top_ao = smoothstep(0.08, 0.0, q_uv.y) * 0.15;
	float bot_ao = smoothstep(0.92, 1.0, q_uv.y) * 0.14;
	float side_ao = smoothstep(0.04, 0.0, min(q_uv.x, 1.0 - q_uv.x)) * 0.12;
	color *= 1.0 - (top_ao + bot_ao + side_ao);

	// Subtle cool-indigo dim on room edges when drafting cyanotype blueprint is spread open
	if (blueprint_mode > 0.01) {
		color = mix(color, color * vec3(0.84, 0.90, 0.98), blueprint_mode * 0.28);
	}

	COLOR = interior_window(tex, clamp(color, 0.0, 1.0), UV, window_opening, motion_enabled);
}
