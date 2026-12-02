shader_type canvas_item;
// Top-down Japanese traveler's wooden desk atmosphere shader (1120x700).
// Couples camp daylight (dawn/day/dusk/night), live weather (rain streaks / snow cool tint),
// slanted shoji window mullion light shaft, flickering brass traveler's oil lamp glow,
// and subtle drifting golden dust motes.
global uniform float ui_shader_time;
uniform float night_weight : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_weight : hint_range(0.0, 1.0) = 0.0;
uniform float rain_weight : hint_range(0.0, 1.0) = 0.0;
uniform float snow_weight : hint_range(0.0, 1.0) = 0.0;
uniform float season_idx = 0.0;
global uniform float ui_motion_enabled;
uniform float lamp_power : hint_range(0.3, 1.8) = 1.0;
uniform vec2 lamp_uv = vec2(0.92, 0.09);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = floor(uv * vec2(560.0, 350.0)) + vec2(0.5);
	vec2 q_uv = px / vec2(560.0, 350.0);

	// 1. Aged hinoki / walnut tabletop planks with subtle grain & beveled seams
	float plank_id = floor(q_uv.y * 7.0);
	float plank_local = fract(q_uv.y * 7.0);
	float plank_tone = (hash12(vec2(plank_id, 3.7)) - 0.5) * 0.045;
	float grain = sin(q_uv.x * 16.0 + plank_id * 2.1 + sin(q_uv.y * 28.0) * 0.7) * 0.014;
	float fine_grain = (hash12(floor(px * vec2(0.25, 1.0))) - 0.5) * 0.018;
	vec3 wood = vec3(0.205, 0.142, 0.098) + vec3(plank_tone, plank_tone * 0.78, plank_tone * 0.56);
	wood += vec3(grain + fine_grain, (grain + fine_grain) * 0.76, (grain + fine_grain) * 0.52);

	// Recessed horizontal plank seams + subtle top highlight catch
	float seam_dark = 1.0 - smoothstep(0.0, 0.018, plank_local) * smoothstep(0.0, 0.018, 1.0 - plank_local);
	float seam_hi = smoothstep(0.015, 0.032, plank_local) * (1.0 - smoothstep(0.032, 0.055, plank_local));
	wood *= (1.0 - seam_dark * 0.24);
	wood += vec3(0.032, 0.024, 0.016) * seam_hi;

	// Subtle tabletop texture modulation if bound
	vec4 tex_col = texture(TEXTURE, uv);
	wood = mix(wood, wood * (0.78 + tex_col.rgb * 0.42), tex_col.a * 0.36);

	// 2. Ambient day/dusk/night & weather tinting (keep tabletop rich, never crushed black)
	vec3 dusk_tint = mix(vec3(1.0), vec3(1.06, 0.87, 0.72), dusk_weight * 0.65);
	vec3 night_tint = mix(vec3(1.0), vec3(0.60, 0.66, 0.82), night_weight * 0.72);
	vec3 rain_tint = mix(vec3(1.0), vec3(0.86, 0.91, 0.98), rain_weight * 0.42);
	vec3 snow_tint = mix(vec3(1.0), vec3(0.90, 0.95, 1.04), snow_weight * 0.45);
	vec3 col = wood * dusk_tint * night_tint * rain_tint * snow_tint;

	// 3. Slanted shoji window light shaft falling across top-left desk
	float sun_strength = (1.0 - night_weight * 0.74) * (1.0 - rain_weight * 0.34);
	float slant_x = q_uv.x - q_uv.y * 0.42;
	float window_mask = smoothstep(-0.04, 0.06, slant_x) * (1.0 - smoothstep(0.42, 0.56, slant_x))
		* smoothstep(0.0, 0.08, q_uv.y) * (1.0 - smoothstep(0.46, 0.82, q_uv.y));
	// Crisp shoji wood lattice mullion shadows inside the beam
	float gx = abs(fract((slant_x + 0.08) * 6.0) - 0.5);
	float gy = abs(fract((q_uv.y + 0.04) * 5.0) - 0.5);
	float lattice = smoothstep(0.025, 0.065, gx) * smoothstep(0.025, 0.065, gy);
	float beam = window_mask * mix(0.45, 1.0, lattice);

	// Rain streaks gliding softly across the shoji light shaft
	if (rain_weight > 0.04 && beam > 0.05) {
		float rt = ui_shader_time * ui_motion_enabled;
		float streak = sin((slant_x * 48.0 + q_uv.y * 14.0) - rt * 3.8);
		float drop_dapple = smoothstep(0.45, 0.95, streak) * rain_weight;
		beam *= (1.0 - drop_dapple * 0.24);
	}

	vec3 shaft_col = mix(vec3(1.0, 0.94, 0.78), vec3(0.68, 0.80, 1.0), night_weight * 0.85);
	if (snow_weight > 0.05) {
		shaft_col = mix(shaft_col, vec3(0.84, 0.93, 1.05), snow_weight * 0.55);
	}
	col += shaft_col * beam * (0.12 * sun_strength + 0.045 * night_weight);

	// 4. Warm brass traveler's oil lamp glow (right side hero pool + breathing flicker)
	float flicker = 1.0 + (0.032 * sin(ui_shader_time * 3.4) + 0.018 * sin(ui_shader_time * 7.9)) * ui_motion_enabled;
	vec2 d_lamp = (q_uv - lamp_uv) * vec2(1.42, 0.98);
	float r2_lamp = dot(d_lamp, d_lamp);
	float lamp_core = exp(-r2_lamp * 18.0) * 0.34 * lamp_power * flicker;
	float lamp_pool = exp(-r2_lamp * 3.4) * (0.14 + 0.26 * night_weight + 0.10 * dusk_weight) * lamp_power * flicker;
	col += vec3(1.0, 0.80, 0.44) * lamp_core;
	col += vec3(1.0, 0.72, 0.36) * lamp_pool;

	// Secondary soft warm bounce across the right appraisal cloth mat
	vec2 d_mat = (q_uv - vec2(0.77, 0.45)) * vec2(1.35, 1.15);
	float mat_glow = exp(-dot(d_mat, d_mat) * 6.5) * (0.06 + 0.11 * night_weight) * lamp_power;
	col += vec3(1.0, 0.82, 0.52) * mat_glow;

	// 5. Drifting golden dust motes in lamp pool & window shaft
	if (ui_motion_enabled > 0.5 && (beam > 0.14 || lamp_pool > 0.10)) {
		vec2 drift = vec2(-ui_shader_time * 3.2, ui_shader_time * 1.8);
		vec2 cell = floor((px + drift) / 18.0);
		vec2 loc = fract((px + drift) / 18.0);
		float h = hash12(cell);
		if (h > 0.89 && length(loc - vec2(0.5)) < 0.14) {
			float pulse = 0.5 + 0.5 * sin(ui_shader_time * 2.1 + h * 40.0);
			float vis = max(beam, lamp_pool * 1.4);
			col += vec3(1.0, 0.92, 0.72) * 0.24 * pulse * vis;
		}
	}

	// 6. Soft desk-edge vignette & carved bevel along bottom edge
	vec2 c_uv = (q_uv - vec2(0.5, 0.49)) * vec2(1.38, 1.28);
	float vig = 1.0 - clamp(dot(c_uv, c_uv) * 0.26, 0.0, 0.34);
	col *= vig;
	float bottom_bevel = smoothstep(0.965, 1.0, q_uv.y);
	col *= (1.0 - bottom_bevel * 0.28);

	COLOR = vec4(col, 1.0);
}
