shader_type canvas_item;
render_mode blend_add;
// Pure additive 1120x700 (560x350 pixel-quantized) candlelight & sunbeam lighting pass for ShopCloseupStage.
// Additive blending preserves deep velvety mahogany, rich crimson damask, and royal indigo Aizome blacks
// while adding glowing warm paper-lantern pools, beeswax candle flicker, slanted daytime shoji sunbeams,
// pinpoint golden dust motes, and a delicate cursor-following brass/lacquer warm sheen.
global uniform vec3 camp_daylight;
global uniform float ui_shader_time;
global uniform float ui_motion_enabled;
uniform vec2 cursor_uv = vec2(0.5, 0.5);
uniform float cursor_active : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float night_weight = clamp(camp_daylight.x, 0.0, 1.0);
	float dusk_weight = clamp(camp_daylight.y, 0.0, 1.0);
	vec2 px = floor(UV * vec2(560.0, 350.0)) + vec2(0.5);

	float flicker = 1.0 + ui_motion_enabled * (
		0.035 * sin(ui_shader_time * 3.4)
		+ 0.022 * sin(ui_shader_time * 7.3 + 1.2)
		+ 0.012 * cos(ui_shader_time * 12.1)
	);

	vec3 glow = vec3(0.0);

	// 1. Overhead Edo paper chochin lantern warm pool illuminating center tabletop
	vec2 lamp_pos = vec2(280.0, 74.0);
	float d_lamp = length((px - lamp_pos) * vec2(0.64, 1.05));
	float lamp_glow = exp(-d_lamp * d_lamp / 38000.0) * (0.055 + 0.095 * night_weight + 0.055 * dusk_weight) * flicker;
	glow += vec3(1.0, 0.76, 0.38) * lamp_glow;

	// 2. Far-left foreground beeswax tabletop candle (28, 268 in 560x350) warming Suzuko & cedar counter
	vec2 candle_pos = vec2(28.0, 268.0);
	float d_candle = length((px - candle_pos) * vec2(0.88, 1.12));
	float c_flicker = 1.0 + ui_motion_enabled * (0.07 * sin(ui_shader_time * 5.8 + 0.7) + 0.04 * sin(ui_shader_time * 11.4));
	float candle_glow = exp(-d_candle * d_candle / 5200.0) * (0.12 + 0.16 * night_weight + 0.07 * dusk_weight) * c_flicker;
	glow += vec3(1.0, 0.68, 0.26) * candle_glow;

	// 3. Daytime slanted warm shoji sunbeams across upper tabletop
	float sun_w = clamp(1.0 - night_weight * 0.84, 0.0, 1.0);
	float vert_env = smoothstep(24.0, 72.0, px.y) * (1.0 - smoothstep(195.0, 280.0, px.y));
	float slant = px.x - (px.y - 28.0) * 0.44;
	float b1 = smoothstep(82.0, 114.0, slant) * (1.0 - smoothstep(190.0, 224.0, slant));
	float b2 = smoothstep(294.0, 324.0, slant) * (1.0 - smoothstep(400.0, 434.0, slant));
	float beam = (b1 + b2 * 0.85) * vert_env;
	vec3 shaft_col = mix(vec3(1.0, 0.92, 0.72), vec3(1.0, 0.78, 0.48), dusk_weight);
	glow += shaft_col * (beam * 0.075 * sun_w);

	// 4. Crisp jewel-like pinpoint golden dust motes (1 logical 560x350 px = 2x2 screen px!)
	if (ui_motion_enabled > 0.5) {
		vec2 drift = px + vec2(-ui_shader_time * 3.4, -ui_shader_time * 1.9);
		vec2 cell = floor(drift / 22.0);
		vec2 loc = fract(drift / 22.0);
		float h = hash12(cell);
		if (h > 0.88 && abs(loc.x - 0.5) < 0.032 && abs(loc.y - 0.5) < 0.032) {
			float pulse = 0.25 + 0.75 * sin(ui_shader_time * 2.5 + h * 42.0);
			float vis = clamp(beam * sun_w * 1.6 + lamp_glow * 5.0 + candle_glow * 2.5, 0.0, 1.0);
			glow += vec3(1.0, 0.90, 0.62) * (0.42 * pulse * vis);
		}
	}

	// 5. Cursor-following delicate warm candlelight reflection sweep on brass & lacquer
	if (cursor_active > 0.01) {
		vec2 cur_px = cursor_uv * vec2(560.0, 350.0);
		float d_cur = length(px - cur_px);
		float cur_glow = exp(-d_cur * d_cur / 3400.0) * 0.085 * cursor_active * flicker;
		glow += vec3(1.0, 0.86, 0.56) * cur_glow;
	}

	COLOR = vec4(glow * intensity, 1.0);
}
