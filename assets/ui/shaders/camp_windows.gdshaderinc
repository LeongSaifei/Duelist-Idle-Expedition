// Legacy atlas: R = translucent pane or lamp, G = light spill on surround, B = recessed opening.
// Procedural light_mask: R = interior shoji windows, G = doorway plaques & entry/street lanterns, B = forge hearth fire.
uniform sampler2D window_atlas : filter_linear, repeat_disable, hint_default_black;
uniform int window_tile = -1;
uniform sampler2D light_mask : filter_nearest, repeat_disable, hint_default_black;
uniform bool use_procedural_light = false;
// Per-building illumination channels (driven by CampDock / CampOverviewArt from night_schedule).
// Negative value (-1.0) falls back to global camp_night_schedule.
uniform float window_lit = -1.0;
uniform float plaque_lit = -1.0;
uniform float hearth_lit = -1.0;
uniform float is_streetlamp = 0.0;

float camp_effective_window_lit() {
	return window_lit >= 0.0 ? window_lit : camp_night_schedule.x;
}

float camp_effective_plaque_lit() {
	if (is_streetlamp > 0.5) {
		return plaque_lit >= 0.0 ? plaque_lit : camp_night_schedule.z;
	}
	return plaque_lit >= 0.0 ? plaque_lit : camp_night_schedule.y;
}

float camp_effective_hearth_lit() {
	return hearth_lit >= 0.0 ? hearth_lit : camp_night_schedule.w;
}

vec3 camp_window_mask(vec2 uv) {
	if (use_procedural_light) {
		return texture(light_mask, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	}
	if (window_tile < 0 || camp_daylight.x <= 0.34) {
		return vec3(0.0);
	}
	vec2 tile = vec2(float(window_tile % 8), float(window_tile / 8));
	vec2 inset = 0.5 / vec2(256.0, 224.0);
	return texture(window_atlas, (tile + clamp(uv, inset, 1.0 - inset)) / vec2(8.0, 6.0)).rgb;
}

float camp_window_emission(vec3 mask, vec3 sprite) {
	float luminance = dot(sprite, vec3(0.299, 0.587, 0.114));
	float paper = mask.r * smoothstep(0.18, 0.68, luminance);
	float interior = mask.b * (0.36 + 0.10 * luminance);
	return clamp(paper + interior + 0.10 * mask.r, 0.0, 1.0);
}

vec3 camp_wall_light(vec3 shaded, vec3 albedo, vec3 mask) {
	// Plaster reflects more lamplight than the dark wooden frames around it.
	vec3 reflected = vec3(0.68, 0.36, 0.14) * (0.16 + albedo * 0.84);
	return shaded + reflected * mask.g * camp_lamps();
}

// Multi-channel procedural emission + soft wall bounce + soft night-air halo (alpha-extending!).
// Returns vec4(emissive_rgb_addition_or_mix_color, halo_alpha_outside_sprite).
vec4 camp_apply_procedural_lights(vec3 shaded, vec3 albedo, vec2 uv, vec2 texel, float tex_alpha, float t, float motion) {
	vec3 lm = texture(light_mask, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float w_on = camp_effective_window_lit();
	float p_on = camp_effective_plaque_lit();
	float h_on = camp_effective_hearth_lit();
	float flick_w = 0.96 + 0.04 * sin(t * 2.7 * motion + uv.x * 9.0 + uv.y * 5.0);
	float flick_p = 0.94 + 0.06 * sin(t * 3.4 * motion + uv.x * 13.0);
	float flick_h = 0.84 + 0.16 * (sin(t * 6.2 * motion + uv.x * 18.0) * 0.6 + sin(t * 10.5 * motion + uv.y * 14.0) * 0.4);

	// 1. Soft multi-ring bounce & night-air halo from neighboring emitting pixels (respecting live channels!).
	vec3 bounce = vec3(0.0);
	float air_halo = 0.0;
	if (w_on > 0.01 || p_on > 0.01 || h_on > 0.01) {
		vec2 dirs[8] = vec2[8](
			vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0),
			vec2(0.707, 0.707), vec2(-0.707, 0.707), vec2(0.707, -0.707), vec2(-0.707, -0.707)
		);
		float win_spill = 0.0;
		float plq_spill = 0.0;
		float hrt_spill = 0.0;
		for (int i = 0; i < 8; i++) {
			vec3 s1 = texture(light_mask, clamp(uv + dirs[i] * texel * 2.4, vec2(0.0), vec2(1.0))).rgb;
			vec3 s2 = texture(light_mask, clamp(uv + dirs[i] * texel * 5.2, vec2(0.0), vec2(1.0))).rgb;
			win_spill += s1.r * 0.65 + s2.r * 0.35;
			plq_spill += s1.g * 0.68 + s2.g * 0.42;
			hrt_spill += s1.b * 0.70 + s2.b * 0.38;
		}
		win_spill *= (w_on / 8.0);
		plq_spill *= (p_on / 8.0);
		hrt_spill *= (h_on / 8.0);
		vec3 hearth_tint = mix(vec3(0.55, 0.10, 0.02), vec3(1.0, 0.50, 0.14), smoothstep(0.16, 0.55, h_on));
		float hearth_bounce_scale = mix(0.22, 0.78, smoothstep(0.16, 0.55, h_on));
		// Warm reflected light on surrounding plaster/wood walls
		vec3 surf = 0.22 + albedo * 0.78;
		bounce += vec3(0.95, 0.62, 0.24) * surf * win_spill * 0.52 * flick_w;
		bounce += vec3(1.0, 0.70, 0.28) * surf * plq_spill * (is_streetlamp > 0.5 ? 0.85 : 0.54) * flick_p;
		bounce += hearth_tint * surf * hrt_spill * hearth_bounce_scale * flick_h;
		// Soft warm glow extending gently into the night air outside the silhouette
		float night_air = smoothstep(0.25, 0.75, camp_daylight.x);
		float air_sum = plq_spill * (is_streetlamp > 0.5 ? 1.45 : 0.88) + win_spill * 0.38 + hrt_spill * mix(0.12, 0.45, smoothstep(0.16, 0.55, h_on));
		air_halo = clamp(air_sum * night_air, 0.0, 0.68);
	}

	vec3 color = shaded + bounce * step(0.1, tex_alpha);
	// 2. Direct emissive channels on the lit panes / plaques / hearth themselves
	if (lm.r > 0.01 && w_on > 0.01) {
		vec3 win_col = mix(vec3(0.98, 0.72, 0.34), vec3(1.0, 0.87, 0.54), clamp(lm.r * 0.85, 0.0, 1.0)) * flick_w;
		color = mix(color, win_col, clamp(lm.r * w_on * 0.94, 0.0, 0.96));
	}
	if (lm.g > 0.01 && p_on > 0.01) {
		vec3 plq_col = mix(vec3(0.96, 0.72, 0.36), vec3(1.0, 0.90, 0.58), clamp(lm.g, 0.0, 1.0)) * flick_p;
		float strength = clamp(lm.g * p_on * (is_streetlamp > 0.5 ? 0.98 : 0.88), 0.0, 0.98);
		color = mix(color, max(plq_col, albedo * vec3(1.12, 0.94, 0.68)), strength);
	}
	if (lm.b > 0.01 && h_on > 0.01) {
		// Layered forge fire: dark smoky upper cavity, rich crimson-orange flames, warm gold heart only in deepest coals (never a flat yellow box!).
		float ember_phase = smoothstep(0.16, 0.55, h_on);
		float coal_bed = smoothstep(0.84, 0.98, lm.b);
		float flame_wave = 0.82 + 0.18 * sin(t * 7.2 * motion + uv.x * 36.0 - uv.y * 22.0);
		vec3 banked = vec3(0.46, 0.08, 0.02) * (0.72 + 0.28 * sin(t * 1.7 * motion + uv.x * 11.0));
		vec3 deep_ember = vec3(0.56, 0.14, 0.04);
		vec3 mid_flame = vec3(0.92, 0.38, 0.09);
		vec3 core_gold = vec3(1.0, 0.76, 0.28);
		float heat = clamp(lm.b * flick_h * flame_wave, 0.0, 1.0);
		vec3 roaring = heat < 0.68
			? mix(deep_ember, mid_flame, smoothstep(0.28, 0.68, heat))
			: mix(mid_flame, core_gold, smoothstep(0.68, 0.98, heat));
		vec3 fire_col = mix(banked, roaring, ember_phase);
		float late_mix = coal_bed * 0.52;
		float active_mix = clamp(smoothstep(0.22, 0.92, lm.b) * 0.92, 0.0, 0.92);
		float fire_mix = mix(late_mix, active_mix, ember_phase);
		color = mix(color, fire_col, fire_mix);
	}
	// Outside the sprite silhouette, tint the soft night-air halo warm amber-gold
	if (tex_alpha < 0.05 && air_halo > 0.005) {
		vec3 halo_col = mix(vec3(1.0, 0.74, 0.32), vec3(1.0, 0.84, 0.46), is_streetlamp);
		color = halo_col;
	}
	return vec4(color, air_halo);
}
