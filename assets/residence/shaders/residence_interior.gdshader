shader_type canvas_item;
render_mode unshaded;


#include "res://assets/camp/shaders/interior_window.gdshaderinc"
uniform float floor_idx = 0.0;
uniform float tier = 0.0;
uniform float has_up_stairs = 1.0;
uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform vec2 focus_uv = vec2(0.5, 0.70);
uniform float selection_strength : hint_range(0.0, 1.0) = 0.0;
uniform float hibachi_flare : hint_range(0.0, 1.0) = 0.0;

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
	// Quantize all lighting gradients & dust motes onto the exact 560x350 pixel grid.
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);

	float t = elapsed * motion_enabled;
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);

	vec3 color = tex.rgb;

	// Weather & daylight atmosphere harmony (bright & breathable, never muddy).
	color = mix(color, color * vec3(0.95, 0.97, 1.03), rain * 0.28);
	color = mix(color, color * vec3(0.98, 1.00, 1.04), snow * 0.22);

	// 1. Slanted Architectural Sunlight / Moonlight Shafts & Kumiko Lattice Floor Shadows!
	float low_sun = 1.0 - smoothstep(0.08, 0.56, max(camp_celestial.y, 0.0));
	float moon_up = smoothstep(-0.04, 0.10, camp_celestial.w);
	vec3 day_beam_col = mix(vec3(1.00, 0.95, 0.78), vec3(1.00, 0.76, 0.44), low_sun * 0.72);
	vec3 dusk_beam_col = vec3(1.00, 0.72, 0.38);
	vec3 night_beam_col = vec3(0.58, 0.76, 1.00);
	vec3 beam_col = mix(day_beam_col, dusk_beam_col, twilight * 0.85);
	beam_col = mix(beam_col, night_beam_col, night * 0.88);
	float sun_power = mix(0.145, 0.185, max(twilight, low_sun * 0.6)) * (1.0 - rain * 0.50) * smoothstep(-0.04, 0.12, camp_celestial.y);
	sun_power = mix(sun_power, 0.095 * (0.28 + 0.72 * moon_up), night) * camp_window_transmission();

	// Floor plane zone starts at wall_y (176 / 350 = 0.503) down to 0.94
	float on_floor = smoothstep(0.495, 0.525, q_uv.y) * smoothstep(0.96, 0.89, q_uv.y);
	float floor_depth = clamp((q_uv.y - 0.503) / 0.43, 0.0, 1.0);
	// True directional beam slant shifts across the tatami from morning (+right) -> noon (0) -> afternoon (-left)!
	float active_x = mix(camp_celestial.x, camp_celestial.z, night);
	float active_alt = mix(max(camp_celestial.y, 0.08), max(camp_celestial.w, 0.12), night);
	float slant = clamp(-(active_x - 0.5) * 0.30 / max(0.35, active_alt + 0.20), -0.18, 0.18);
	float floor_light = 0.0;

	if (floor_idx < 0.5) {
		// 1F: Main courtyard doorway shaft + faint side shoji Kumiko lattice dappling on tatami!
		float beam_cx = 0.460 + floor_depth * slant;
		float door_half = mix(0.112, 0.145, floor_depth);
		float door_patch = smoothstep(door_half + 0.025, door_half - 0.015, abs(q_uv.x - beam_cx));
		// Subtle shoji lattice sunlit panes on left & right of main doorway patch
		float side_l = smoothstep(0.055, 0.032, abs(q_uv.x - (beam_cx - 0.175)));
		float side_r = smoothstep(0.055, 0.032, abs(q_uv.x - (beam_cx + 0.175)));
		float grid_x = step(0.18, fract((q_uv.x - floor_depth * slant) * 34.0));
		float grid_y = step(0.22, fract(floor_depth * 6.5));
		float shoji_dapple = (side_l + side_r) * grid_x * grid_y * 0.42;
		floor_light = (door_patch + shoji_dapple) * on_floor;
	} else if (floor_idx < 1.5) {
		// 2F: Elliptical Marumado round-window sun patch with delicate bamboo lattice bars
		vec2 patch_c = vec2(0.468 + floor_depth * slant, 0.72);
		vec2 d = (q_uv - patch_c) / vec2(0.135, 0.165);
		float circ = smoothstep(1.05, 0.72, dot(d, d));
		float bars_v = smoothstep(0.004, 0.011, abs(q_uv.x - patch_c.x))
			* smoothstep(0.004, 0.011, abs(abs(q_uv.x - patch_c.x) - 0.044));
		float bar_h = smoothstep(0.006, 0.014, abs(q_uv.y - patch_c.y));
		floor_light = circ * (0.45 + 0.55 * bars_v * bar_h) * on_floor;
	} else {
		// 3F: Wide 3-pane attic skylight sun patch with mullion shadows
		float beam_cx = 0.475 + floor_depth * slant * 0.7;
		float sky_patch = smoothstep(0.185, 0.145, abs(q_uv.x - beam_cx));
		float mull_l = smoothstep(0.005, 0.012, abs(q_uv.x - (beam_cx - 0.062)));
		float mull_r = smoothstep(0.005, 0.012, abs(q_uv.x - (beam_cx + 0.062)));
		float mull_h = smoothstep(0.008, 0.018, abs(floor_depth - 0.48));
		floor_light = sky_patch * (0.52 + 0.48 * mull_l * mull_r * mull_h) * on_floor;
	}
	color += beam_col * floor_light * sun_power;

	// Soft airborne light veil descending from doorway/window to floor
	float y_prog = clamp((q_uv.y - 0.22) / 0.68, 0.0, 1.0);
	float air_cx = 0.465 + y_prog * slant * 0.85;
	float air_half = mix(0.115, 0.170, y_prog);
	float air_mask = smoothstep(1.0, 0.15, abs(q_uv.x - air_cx) / air_half)
		* smoothstep(0.0, 0.22, y_prog) * smoothstep(1.0, 0.30, y_prog) * step(0.22, q_uv.y);
	color += beam_col * air_mask * sun_power * 0.42;

	// 2. Warm radial Chōchin lantern pools
	float flicker_a = 0.94 + 0.06 * sin(t * 3.1 + 0.4);
	float flicker_b = 0.94 + 0.06 * sin(t * 2.7 + 2.1);
	vec2 lan_l = vec2(0.200, 0.246);
	vec2 lan_r = vec2(0.729, 0.246);
	if (floor_idx > 0.5 && floor_idx < 1.5) {
		lan_l = vec2(0.328, 0.246);
		lan_r = vec2(0.604, 0.246);
	} else if (floor_idx >= 1.5) {
		lan_l = vec2(0.279, 0.246);
		lan_r = vec2(0.639, 0.246);
	}
	float lan_power = mix(0.18, 0.36, max(night, twilight * 0.55)) * (1.0 + min(tier, 4.0) * 0.04);
	float pool_l = radial_pool(q_uv, lan_l, vec2(0.16, 0.26)) * flicker_a;
	float pool_r = radial_pool(q_uv, lan_r, vec2(0.16, 0.26)) * flicker_b;
	// Wide warm ambient scatter from overhead lanterns bathing the upper tatami & standing troupe
	float scatter_l = radial_pool(q_uv, lan_l + vec2(0.02, 0.34), vec2(0.24, 0.30)) * flicker_a * 0.42;
	float scatter_r = radial_pool(q_uv, lan_r + vec2(-0.02, 0.34), vec2(0.24, 0.30)) * flicker_b * 0.42;
	color += vec3(1.0, 0.82, 0.46) * (pool_l + pool_r + scatter_l + scatter_r) * lan_power;

	// 3. 1F Hibachi brazier ember pool (intensifies when clicked!) & stairwell glow
	if (floor_idx < 0.5) {
		float hearth_flick = 0.90 + 0.10 * sin(t * 8.5);
		float hearth_pool = radial_pool(q_uv, vec2(0.740, 0.482), vec2(0.115, 0.165)) * hearth_flick;
		color += vec3(1.0, 0.58, 0.22) * hearth_pool * (mix(0.18, 0.34, night) + hibachi_flare * 0.28);
	} else {
		float down_pool = radial_pool(q_uv, vec2(0.048, 0.48), vec2(0.08, 0.16));
		color += vec3(1.0, 0.82, 0.48) * down_pool * mix(0.06, 0.16, night);
	}
	if (has_up_stairs > 0.5) {
		float up_pool = radial_pool(q_uv, vec2(0.935, 0.25), vec2(0.075, 0.14));
		color += vec3(1.0, 0.84, 0.50) * up_pool * mix(0.06, 0.18, night);
	}

	// 4. Pixel-quantized floating dust motes catching the window light
	float mote = 0.0;
	for (int i = 0; i < 10; i++) {
		float fi = float(i);
		float mx = fract(0.28 + fi * 0.046 + t * 0.008 * (0.6 + hash2(vec2(fi, 1.0))));
		float my = fract(0.24 + fi * 0.061 + sin(t * 0.65 + fi * 1.7) * 0.025);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += 0.20 + 0.12 * sin(t * 2.2 + fi * 1.9);
		}
	}
	color += beam_col * mote * (air_mask + floor_light * 0.6) * (1.0 - night * 0.35);

	// 5. Gentle architectural corner vignette AO for diorama room depth
	vec2 vc = (q_uv - vec2(0.48, 0.52)) * vec2(1.0, 1.15);
	float vig = smoothstep(0.42, 0.88, length(vc));
	color *= (1.0 - vig * mix(0.11, 0.18, night));

	// 6. Subtle studio focus spotlight when a character drawer is open
	if (selection_strength > 0.005) {
		float focus_pool = radial_pool(q_uv, focus_uv, vec2(0.26, 0.34));
		float dim = mix(1.0, 0.78 + 0.28 * focus_pool, selection_strength);
		color *= dim;
		color += vec3(1.0, 0.90, 0.68) * focus_pool * 0.055 * selection_strength;
	}

	COLOR = interior_window(tex, clamp(color, vec3(0.0), vec3(1.0)), UV, (floor_idx < 0.5 ? vec4(192,68,132,94) : (floor_idx < 1.5 ? vec4(218,71,88,88) : vec4(176,64,180,68))), motion_enabled);
}
