shader_type canvas_item;
render_mode unshaded;

// Crisp pixel-quantized Japanese Dojo Engawa & Courtyard backdrop matching pixel characters.
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_sky_field.gdshaderinc"
#include "res://assets/camp/shaders/camp_air_field.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float ground_ratio = 0.80;
uniform vec2 extent = vec2(320.0);

float portrait_hash(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

void fragment() {
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float t = TIME * motion_enabled;

	// Quantize into crisp 3px pixel-art texels so the dojo stage shares exact pixel density with the hero sprite!
	vec2 tex_res = max(vec2(64.0, 64.0), floor(extent / 3.0));
	vec2 px = floor(UV * tex_res);
	vec2 uv = (px + 0.5) / tex_res;

	float floor_y = ground_ratio - 0.14;
	float baseboard_y = floor_y - 0.045;
	float rail_y = floor_y - 0.36;
	float eaves_y = 0.09;

	vec3 color = vec3(0.88, 0.84, 0.75);

	if (uv.y >= floor_y) {
		// Pixelated hinoki/cedar dojo engawa floorboards with perspective plank seams & warm wood grain.
		float fy = (uv.y - floor_y) / max(1.0 - floor_y, 0.01);
		vec3 wood_top = vec3(0.76, 0.65, 0.50);
		vec3 wood_bot = vec3(0.60, 0.49, 0.36);
		color = mix(wood_top, wood_bot, fy);
		// Horizontal plank seams stepped cleanly on pixel grid.
		float plank_idx = floor(fy * 5.0);
		float plank_f = fract(fy * 5.0);
		float grain = (portrait_hash(vec2(floor(px.x * 0.25), plank_idx + 3.0)) - 0.5) * 0.045;
		color += vec3(grain, grain * 0.85, grain * 0.65);
		if (plank_f < 0.09) {
			color *= 0.82;
		} else if (plank_f < 0.17) {
			color *= 1.05;
		}
		// Subtle vertical plank end-joints staggered per row.
		float joint = fract(uv.x * 3.0 + mod(plank_idx, 2.0) * 0.5);
		if (joint < 0.018 && fy > 0.06) {
			color *= 0.86;
		}
		// Soft cast shadow from back wall onto floorboard edge.
		float wall_ao = exp(-fy * 11.0);
		color *= 1.0 - 0.16 * wall_ao;
	} else if (uv.y >= baseboard_y) {
		// Dark cedar dojo baseboard (巾木) separating shoji screen from engawa floor.
		float by = (uv.y - baseboard_y) / max(floor_y - baseboard_y, 0.005);
		color = mix(vec3(0.42, 0.32, 0.23), vec3(0.32, 0.24, 0.17), by);
		if (by < 0.20) {
			color = vec3(0.55, 0.43, 0.31);
		}
	} else if (uv.y >= eaves_y) {
		// Back wall: central warm backlit Japanese Shoji screen flanked by plaster dojo wall & timber pillars.
		float shoji_l = 0.14;
		float shoji_r = 0.86;
		float pillar_w = 0.045;
		bool in_left_pillar = abs(uv.x - shoji_l) < pillar_w * 0.5;
		bool in_right_pillar = abs(uv.x - shoji_r) < pillar_w * 0.5;
		if (in_left_pillar || in_right_pillar) {
			float side_u = in_left_pillar ? (uv.x - (shoji_l - pillar_w * 0.5)) / pillar_w : (uv.x - (shoji_r - pillar_w * 0.5)) / pillar_w;
			color = mix(vec3(0.36, 0.27, 0.19), vec3(0.52, 0.40, 0.29), smoothstep(0.15, 0.55, side_u));
		} else if (uv.x > shoji_l && uv.x < shoji_r) {
			// Translucent Shoji washi lattice glowing with outdoor sky / garden silhouette & warm interior lantern!
			float su = (uv.x - shoji_l) / (shoji_r - shoji_l);
			float sv = (uv.y - eaves_y) / max(baseboard_y - eaves_y, 0.01);
			vec3 day_shoji = mix(vec3(0.90, 0.88, 0.80), vec3(0.96, 0.92, 0.83), sv);
			vec3 dusk_shoji = mix(vec3(0.88, 0.72, 0.58), vec3(0.95, 0.84, 0.68), sv);
			vec3 night_shoji = mix(vec3(0.54, 0.56, 0.62), vec3(0.76, 0.68, 0.54), sv);
			color = mix(day_shoji, dusk_shoji, twilight * 0.65);
			color = mix(color, night_shoji, night * 0.60);
			// Soft pixelated pine/bamboo branch shadow cast onto the shoji paper from the garden outside!
			vec2 pane = vec2(su, sv);
			vec2 pane_size = extent * vec2(shoji_r - shoji_l, baseboard_y - eaves_y);
			vec3 sky = camp_sky_at(pane, pane_size, motion_enabled, false, px).rgb;
			vec4 air = camp_air_at(pane, pane_size, motion_enabled, 1.0);
			color = mix(color, mix(sky, air.rgb, air.a), 0.26);
			float sway = sin(t * 0.65 + su * 3.0) * camp_wind * 0.025;
			float branch1 = smoothstep(0.06, 0.0, abs((sv - 0.32) - (su - 0.15) * 0.25 + sway)) * step(su, 0.52);
			float leaf_d = sin(su * 26.0 + sway * 18.0) * cos(sv * 18.0);
			float foliage = step(camp_climate.x > 2.5 ? 0.78 : (camp_climate.x > 1.5 ? 0.58 : 0.45), leaf_d) * step(sv, 0.52) * step(su, 0.44);
			color *= 1.0 - 0.08 * max(branch1, foliage * 0.7);
			// Crisp pixel cedar shoji kumiko lattice grid (4 cols x 4 rows + lower solid kick-panel).
			if (sv > 0.78) {
				// Lower wooden kick-board (腰板) of the sliding shoji door.
				color = mix(vec3(0.54, 0.42, 0.30), vec3(0.45, 0.34, 0.24), (sv - 0.78) / 0.22);
				if (sv < 0.815) {
					color = vec3(0.64, 0.51, 0.37);
				}
			} else {
				float gx = fract(su * 4.0);
				float gy = fract(sv * 5.0);
				bool is_bar = gx < 0.055 || gx > 0.945 || gy < 0.065 || gy > 0.935 || abs(su - 0.5) < 0.018;
				if (is_bar) {
					color = vec3(0.46, 0.35, 0.25);
				}
			}
		} else {
			// Flanking warm lime-plaster dojo walls (漆喰壁) with subtle stucco speckle.
			float plaster = (portrait_hash(px) - 0.5) * 0.028;
			color = vec3(0.84, 0.80, 0.71) + vec3(plaster);
			// Subtle horizontal cedar wall rail (長押).
			if (abs(uv.y - rail_y) < 0.016) {
				color = vec3(0.44, 0.33, 0.23);
			}
		}
	} else {
		// Upper dojo timber crossbeam / eaves (鴨居) grounding the top of the pixel stage.
		float ey = uv.y / max(eaves_y, 0.01);
		color = mix(vec3(0.36, 0.27, 0.19), vec3(0.49, 0.38, 0.27), ey);
		if (ey > 0.82) {
			color = vec3(0.28, 0.20, 0.14);
		}
	}

	// Harmonize gently with camp dusk & night + cozy warm dojo lantern pool around the character!
	color = mix(color, color * vec3(1.03, 0.93, 0.80), twilight * 0.42);
	color = mix(color, color * vec3(0.72, 0.74, 0.82), night * 0.42);
	color *= mix(0.86, 1.0, camp_window_transmission());
	vec2 lantern = (uv - vec2(0.50, ground_ratio - 0.14)) * vec2(1.3, 1.8);
	float warmth = exp(-2.2 * dot(lantern, lantern)) * (0.28 + max(night * 0.70, twilight * 0.45));
	color += vec3(0.11, 0.08, 0.035) * warmth;

	// Crisp pixel-quantized contact shadow directly beneath the warrior's feet.
	vec2 foot = (uv - vec2(0.50, ground_ratio)) * extent;
	vec2 shadow_radius = vec2(min(extent.x * 0.14, 42.0), clamp(extent.y * 0.015, 2.5, 5.5));
	float shadow = exp(-dot(foot / shadow_radius, foot / shadow_radius));
	color *= 1.0 - 0.26 * shadow;

	COLOR *= vec4(color, 1.0);
}
