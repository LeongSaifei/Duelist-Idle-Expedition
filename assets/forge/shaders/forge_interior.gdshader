shader_type canvas_item;
render_mode unshaded;


#include "res://assets/camp/shaders/interior_window.gdshaderinc"
uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform float furnace_flare : hint_range(0.0, 1.0) = 0.0;
uniform float anvil_flare : hint_range(0.0, 1.0) = 0.0;
uniform float cauldron_flare : hint_range(0.0, 1.0) = 0.0;
uniform float tier = 0.0;

float radial_pool(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / max(radii, vec2(0.001));
	return exp(-dot(d, d) * 2.15);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Quantize every light gradient onto the exact 560x350 pixel grid.
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);

	float t = elapsed * motion_enabled;
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);

	vec3 color = tex.rgb;

	// Gentle evening/weather atmosphere harmony (smithy stays warm & readable, never muddy).
	color = mix(color, color * vec3(0.82, 0.85, 0.96), night * 0.42);
	color = mix(color, color * vec3(1.04, 0.94, 0.86), twilight * 0.24);
	color = mix(color, color * vec3(0.95, 0.97, 1.02), rain * 0.22);
	color = mix(color, color * vec3(0.98, 1.00, 1.04), snow * 0.16);

	// 1. Slanted sunlit / moonlit shafts descending from the two clerestory windows
	float moon_up = smoothstep(-0.04, 0.10, camp_celestial.w);
	vec3 day_beam = mix(vec3(1.00, 0.94, 0.78), vec3(1.00, 0.74, 0.44), twilight * 0.8);
	vec3 beam_col = mix(day_beam, vec3(0.58, 0.74, 1.00), night * 0.88);
	float beam_power = mix(0.11, 0.14, twilight) * (1.0 - rain * 0.45);
	beam_power = mix(beam_power, 0.065 * (0.3 + 0.7 * moon_up), night);

	float y_prog = clamp((q_uv.y - 0.22) / 0.62, 0.0, 1.0);
	float shaft_l = smoothstep(0.11, 0.02, abs(q_uv.x - (0.415 + y_prog * camp_window_slant() * 0.6))) * smoothstep(0.0, 0.18, y_prog) * smoothstep(1.0, 0.22, y_prog);
	float shaft_r = smoothstep(0.11, 0.02, abs(q_uv.x - (0.775 + y_prog * camp_window_slant() * 0.6))) * smoothstep(0.0, 0.18, y_prog) * smoothstep(1.0, 0.22, y_prog);
	color += beam_col * (shaft_l + shaft_r) * beam_power * camp_window_transmission();

	// 2. Live flickering Tatara furnace hearth firelight & warm flagstone floor bounce!
	float flick = 0.90 + 0.06 * sin(t * 7.8) + 0.04 * sin(t * 13.4 + 1.1);
	float hearth_core = radial_pool(q_uv, vec2(0.154, 0.565), vec2(0.085, 0.115)) * flick;
	float hearth_bounce = radial_pool(q_uv, vec2(0.168, 0.695), vec2(0.210, 0.220)) * flick;
	float f_boost = 1.0 + furnace_flare * 0.95;
	color += vec3(1.00, 0.56, 0.18) * hearth_core * (0.28 + night * 0.16) * f_boost;
	color += vec3(1.00, 0.48, 0.16) * hearth_bounce * (0.14 + night * 0.14) * f_boost;

	// 3. Hot blade blank glow on the anvil
	float a_flick = 0.93 + 0.07 * sin(t * 9.2 + 0.7);
	float anvil_pool = radial_pool(q_uv, vec2(0.442, 0.605), vec2(0.075, 0.085)) * a_flick;
	color += vec3(1.00, 0.64, 0.24) * anvil_pool * (0.15 + night * 0.12 + anvil_flare * 0.34);

	// 4. Copper cauldron brazier ember pool & golden oil sheen
	float c_flick = 0.92 + 0.08 * sin(t * 6.4 + 2.3);
	float cauld_pool = radial_pool(q_uv, vec2(0.740, 0.755), vec2(0.085, 0.095)) * c_flick;
	color += vec3(1.00, 0.52, 0.18) * cauld_pool * (0.16 + night * 0.12 + cauldron_flare * 0.30);

	// 5. Warm hanging Chōchin lantern glow pools (1 always, +1 right lantern at high tier, + desk lamp at mid tier)
	float lan_flick = 0.95 + 0.05 * sin(t * 3.1 + 0.5);
	float lan_pow = mix(0.14, 0.30, max(night, twilight * 0.55)) * lan_flick;
	color += vec3(1.00, 0.78, 0.38) * radial_pool(q_uv, vec2(0.328, 0.225), vec2(0.12, 0.18)) * lan_pow;
	if (tier >= 1.5) {
		color += vec3(1.00, 0.80, 0.42) * radial_pool(q_uv, vec2(0.930, 0.475), vec2(0.08, 0.12)) * lan_pow * 0.85;
	}
	if (tier >= 2.5) {
		color += vec3(1.00, 0.78, 0.38) * radial_pool(q_uv, vec2(0.682, 0.225), vec2(0.12, 0.18)) * lan_pow;
	}

	// 6. Subtle floating sunlit dust / warm hearth motes quantized to 560x350 pixels
	float mote = 0.0;
	for (int i = 0; i < 8; i++) {
		float fi = float(i);
		float mx = fract(0.12 + fi * 0.118 + sin(t * (0.14 + fi * 0.02) + fi) * 0.03);
		float my = fract(0.72 - t * (0.025 + fi * 0.004) + fi * 0.21);
		vec2 mp = floor(vec2(mx, my) * vec2(560.0, 350.0));
		float hit = step(length(px - mp), 0.75);
		float vis = 0.45 + 0.55 * sin(t * 2.2 + fi * 1.9);
		mote = max(mote, hit * vis * step(0.18, q_uv.y) * step(q_uv.y, 0.84));
	}
	color += mix(vec3(1.00, 0.84, 0.48), vec3(1.00, 0.60, 0.26), step(q_uv.x, 0.38)) * mote * 0.26 * motion_enabled;

	COLOR = interior_window(tex, color, UV, vec4(194,75,278,38), motion_enabled);
}
