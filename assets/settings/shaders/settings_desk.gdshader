shader_type canvas_item;
render_mode unshaded;

#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"

uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;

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
	// Quantize lighting & dust motes onto the exact 560x350 pixel grid (matches residence & storehouse).
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);

	float t = elapsed * motion_enabled;
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float is_dusk = smoothstep(-0.15, 0.15, camp_daylight.z);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);

	vec3 color = tex.rgb;
	float lum = dot(color, vec3(0.299, 0.587, 0.114));
	float is_paper = smoothstep(0.45, 0.72, lum);

	// Subtle ambient daylight & weather temperature bleed (distinct dawn apricot vs dusk persimmon; keeps washi crisp).
	vec3 twi_mul = mix(vec3(1.022, 0.996, 0.966), vec3(1.030, 0.986, 0.938), is_dusk);
	color = mix(color, color * twi_mul, twilight * 0.56 * is_paper);
	color = mix(color, color * vec3(0.970, 0.956, 0.930), night * 0.44 * is_paper);
	color = mix(color, color * vec3(0.968, 0.986, 1.014), rain * 0.38 * is_paper);
	color = mix(color, color * vec3(0.990, 1.004, 1.022), snow * 0.32 * is_paper);

	// 1. Soft diagonal shoji window light shaft slanting gently from upper-left across the open ledger.
	vec3 day_beam = vec3(1.00, 0.96, 0.84);
	vec3 twi_beam = mix(vec3(1.00, 0.86, 0.66), vec3(1.00, 0.74, 0.44), is_dusk);
	vec3 night_beam = vec3(0.64, 0.78, 1.00);
	vec3 beam_col = mix(day_beam, twi_beam, twilight * 0.85);
	beam_col = mix(beam_col, night_beam, night * 0.82);

	float y_prog = clamp(q_uv.y / 0.78, 0.0, 1.0);
	float beam_cx = 0.22 + y_prog * camp_window_slant();
	float beam_half = mix(0.14, 0.28, y_prog);
	float lat = smoothstep(1.0, 0.15, abs(q_uv.x - beam_cx) / max(0.01, beam_half));
	float vert = smoothstep(0.0, 0.12, y_prog) * smoothstep(1.0, 0.30, y_prog);
	float beam_mask = lat * vert;
	float beam_strength = mix(0.048, 0.062, twilight) * (1.0 - rain * 0.35);
	beam_strength = mix(beam_strength, 0.036, night);
	color += beam_col * beam_mask * beam_strength * camp_window_transmission();

	// 2. Warm flickering andon desk lantern pool radiating from upper-left corner.
	float flick = 0.95 + 0.05 * sin(t * 2.8 + 0.4) * cos(t * 1.3 + 1.1);
	float lan_pool = radial_pool(q_uv, vec2(0.04, 0.04), vec2(0.24, 0.32)) * flick;
	float lan_power = mix(0.08, 0.20, max(night, twilight * 0.65));
	color += vec3(1.0, 0.80, 0.42) * lan_pool * lan_power * mix(1.0, 0.45, is_paper);

	// 3. Sparse pixel-quantized sunlit / lantern dust motes drifting across upper-left window shaft.
	float mote = 0.0;
	for (int i = 0; i < 8; i++) {
		float fi = float(i);
		float mx = fract(0.06 + fi * 0.073 + t * 0.005 * (0.55 + hash2(vec2(fi, 2.0))));
		float my = fract(0.08 + fi * 0.081 + sin(t * 0.55 + fi * 1.7) * 0.020);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += 0.16 + 0.09 * sin(t * 1.9 + fi * 2.1);
		}
	}
	color += beam_col * mote * (0.25 + 0.75 * max(beam_mask, lan_pool));

	// 4. Gentle desk perimeter vignette (preserves center page clarity).
	float edge_x = smoothstep(0.035, 0.0, min(q_uv.x, 1.0 - q_uv.x)) * 0.14;
	float edge_y = smoothstep(0.045, 0.0, min(q_uv.y, 1.0 - q_uv.y)) * 0.16;
	color *= 1.0 - (edge_x + edge_y);

	COLOR = vec4(clamp(color, 0.0, 1.0), tex.a);
}
