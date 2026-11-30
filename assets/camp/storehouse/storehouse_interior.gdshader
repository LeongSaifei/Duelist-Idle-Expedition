shader_type canvas_item;
render_mode unshaded;


#include "res://assets/camp/shaders/interior_window.gdshaderinc"
uniform float tier = 0.0;
uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform vec2 focus_uv = vec2(0.5, 0.5);
uniform float selection_strength : hint_range(0.0, 1.0) = 0.0;
uniform float door_flash : hint_range(0.0, 1.0) = 0.0;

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
	color = mix(color, color * vec3(0.95, 0.97, 1.03), rain * 0.25);
	color = mix(color, color * vec3(0.98, 1.00, 1.04), snow * 0.20);

	// 1. Slanted architectural sunlight / dusk / moonbeam pouring through the open left Kura vault archway
	vec3 day_beam = vec3(1.00, 0.95, 0.78);
	vec3 dusk_beam = vec3(1.00, 0.72, 0.40);
	vec3 night_beam = vec3(0.58, 0.75, 1.00);
	vec3 beam_col = mix(day_beam, dusk_beam, twilight * 0.85);
	beam_col = mix(beam_col, night_beam, night * 0.86);

	float arch_prog = clamp((q_uv.y - 0.24) / 0.74, 0.0, 1.0);
	float arch_cx = 0.095 + arch_prog * camp_window_slant();
	float arch_half = mix(0.055, 0.155, arch_prog);
	float arch_lat = smoothstep(1.0, 0.12, abs(q_uv.x - arch_cx) / max(0.01, arch_half));
	float arch_vert = smoothstep(0.0, 0.14, arch_prog) * smoothstep(1.0, 0.30, arch_prog);
	float arch_mask = arch_lat * arch_vert * step(0.24, q_uv.y);
	// Bright diagonal floor spill pool along left cedar boards
	float floor_spill = step(0.77, q_uv.y) * smoothstep(0.32, 0.04, abs(q_uv.x - (0.14 + (q_uv.y - 0.77) * 0.45))) * smoothstep(1.0, 0.80, q_uv.y);
	float arch_power = mix(0.13, 0.15, twilight) * (1.0 - rain * 0.44);
	arch_power = mix(arch_power, 0.08, night) * camp_window_transmission() + door_flash * 0.16;
	color += mix(beam_col, vec3(1.0, 0.84, 0.46), door_flash) * (arch_mask * 0.85 + floor_spill * 0.65) * arch_power;

	// 2. Slanted barred ventilation window light shafts angling across the upper storage shelves
	float vent_mask = 0.0;
	for (int i = 0; i < 3; i++) {
		float vx = (i == 0 ? 0.277 : (i == 1 ? 0.534 : 0.795));
		float vp = clamp((q_uv.y - 0.17) / 0.44, 0.0, 1.0);
		float vcx = vx + vp * camp_window_slant() * 0.55;
		float vlat = smoothstep(1.0, 0.18, abs(q_uv.x - vcx) / mix(0.052, 0.088, vp));
		float vvert = smoothstep(0.0, 0.12, vp) * smoothstep(1.0, 0.22, vp);
		// Subtle iron bar shadow stripes projected inside each shaft
		float bars = 0.68 + 0.32 * smoothstep(0.12, 0.28, abs(fract((q_uv.x - vp * 0.14) * 58.0) - 0.5));
		vent_mask += vlat * vvert * bars * step(0.17, q_uv.y);
	}
	color += beam_col * clamp(vent_mask, 0.0, 1.0) * mix(0.095, 0.055, night) * camp_window_transmission() * (1.0 - rain * 0.38);

	// 3. Four warm flickering hanging Kura lanterns illuminating the storage shelves
	float lan_power = mix(0.12, 0.30, max(night, twilight * 0.55)) * (1.0 + min(tier, 4.0) * 0.03);
	vec2 lan_pos[4] = vec2[4](
		vec2(0.186, 0.152), vec2(0.418, 0.152), vec2(0.675, 0.152), vec2(0.918, 0.152)
	);
	float lan_sum = 0.0;
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float flick = 0.94 + 0.06 * sin(t * (2.6 + fi * 0.37) + fi * 1.9);
		lan_sum += radial_pool(q_uv, lan_pos[i], vec2(0.15, 0.24)) * flick;
	}
	color += vec3(1.0, 0.78, 0.38) * lan_sum * lan_power;

	// 4. Floating pixel dust motes drifting across the warm archway & shelf air
	float mote = 0.0;
	for (int i = 0; i < 12; i++) {
		float fi = float(i);
		float mx = fract(0.07 + fi * 0.083 + t * 0.007 * (0.6 + hash2(vec2(fi, 2.0))));
		float my = fract(0.20 + fi * 0.061 + sin(t * 0.6 + fi * 1.5) * 0.024);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += 0.18 + 0.10 * sin(t * 2.1 + fi * 1.7);
		}
	}
	color += beam_col * mote * (0.35 + 0.65 * max(arch_mask, vent_mask));

	// 5. Eaves & floor vignette + smooth focus spotlight on hovered bay
	float top_ao = smoothstep(0.08, 0.0, q_uv.y) * 0.16;
	float bot_ao = smoothstep(0.92, 1.0, q_uv.y) * 0.14;
	float side_ao = smoothstep(0.04, 0.0, min(q_uv.x, 1.0 - q_uv.x)) * 0.12;
	color *= 1.0 - (top_ao + bot_ao + side_ao);

	if (selection_strength > 0.001) {
		float spot = radial_pool(q_uv, focus_uv, vec2(0.15, 0.22));
		float dim_outside = mix(0.90, 1.07, spot);
		color *= mix(1.0, dim_outside, selection_strength);
		color += vec3(0.05, 0.036, 0.015) * spot * selection_strength;
	}

	COLOR = interior_window(tex, clamp(color, 0.0, 1.0), UV, (UV.x < 0.18 ? vec4(22,78,60,192) : vec4(122,44,356,22)), motion_enabled);
}
