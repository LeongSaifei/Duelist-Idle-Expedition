shader_type canvas_item;
render_mode unshaded;

#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"

uniform float elapsed = 0.0;
uniform float motion_enabled = 1.0;
uniform float lantern_level = 0.72;
uniform float spine_u = 0.486;
uniform vec4 book_rect = vec4(0.050, 0.040, 0.866, 0.903);
uniform float curl_drag = 0.0;
uniform vec3 page_daylight = vec3(0.0, 0.0, 0.0);

float hash2(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float radial_pool(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / max(radii, vec2(0.001));
	return exp(-dot(d, d) * 2.05);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Quantize lighting, curvature & dust motes onto the exact 560x350 2x pixel grid.
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);

	float t = elapsed * motion_enabled;
	vec3 dl = vec3(
		max(camp_daylight.x, page_daylight.x),
		max(camp_daylight.y, page_daylight.y),
		abs(camp_daylight.z) > 0.01 ? camp_daylight.z : page_daylight.z
	);
	float night = clamp(dl.x, 0.0, 1.0);
	float twilight = clamp(dl.y, 0.0, 1.0);
	float is_dusk = smoothstep(-0.15, 0.15, dl.z);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);
	float lan = clamp(lantern_level, 0.0, 1.0);

	vec3 color = tex.rgb;
	float lum = dot(color, vec3(0.299, 0.587, 0.114));
	float in_book = step(book_rect.x, q_uv.x) * step(q_uv.x, book_rect.x + book_rect.z)
		* step(book_rect.y, q_uv.y) * step(q_uv.y, book_rect.y + book_rect.w);
	float is_paper = in_book * smoothstep(0.42, 0.72, lum);

	// 1. Ambient daylight & weather temperature bleed (keeps washi ink readability pristine).
	vec3 twi_mul = mix(vec3(1.028, 0.994, 0.958), vec3(1.036, 0.980, 0.928), is_dusk);
	color = mix(color, color * twi_mul, twilight * 0.56 * is_paper);
	color = mix(color, color * vec3(0.958, 0.946, 0.924), night * 0.46 * is_paper);
	color = mix(color, color * vec3(0.964, 0.986, 1.016), rain * 0.38 * is_paper);
	color = mix(color, color * vec3(0.990, 1.005, 1.024), snow * 0.32 * is_paper);

	// Distinct warm candlelit study vs crisp cool shoji window morning shift.
	vec3 candle_paper = vec3(1.026, 0.986, 0.916);
	vec3 window_paper = vec3(0.974, 0.992, 1.020);
	vec3 candle_desk = vec3(1.050, 0.960, 0.860);
	vec3 window_desk = vec3(0.930, 0.965, 1.030);
	vec3 paper_mul = mix(window_paper, candle_paper, lan);
	vec3 desk_mul = mix(window_desk, candle_desk, lan);
	color *= mix(desk_mul, paper_mul, is_paper);

	// 2. Cylindrical open-book arch shading along the stitched spine valley + subtle edge warmth.
	if (in_book > 0.5) {
		float spine_world_u = book_rect.x + book_rect.z * spine_u;
		float dx = q_uv.x - spine_world_u;
		float half_w = max(0.05, book_rect.z * 0.5);
		float ndx = clamp(dx / half_w, -1.0, 1.0);
		// Soft warm crest highlight on both left and right page arches (stronger on right page facing light).
		float crest_pos = ndx > 0.0 ? 0.30 : 0.36;
		float arch_hi = exp(-pow((abs(ndx) - crest_pos) / 0.25, 2.0)) * (ndx > 0.0 ? 0.044 : 0.032);
		// Deepening into the center stitched spine valley + gentle outer-edge rolloff.
		float valley = exp(-pow(ndx / 0.082, 2.0)) * 0.105;
		float outer_roll = smoothstep(0.84, 1.0, abs(ndx)) * 0.032;
		color *= (1.0 + arch_hi - valley - outer_roll);

		// Curved page-lift shadow & rim highlight when user drags a bottom page corner.
		if (abs(curl_drag) > 0.01) {
			float cd = abs(curl_drag);
			float corner_u = curl_drag > 0.0 ? (book_rect.x + book_rect.z) : book_rect.x;
			float corner_v = book_rect.y + book_rect.w;
			float dist_c = length((q_uv - vec2(corner_u, corner_v)) * vec2(1.12, 0.84));
			float wave = smoothstep(0.38 * cd + 0.06, 0.0, dist_c);
			float rim = exp(-pow((dist_c - (0.20 * cd + 0.03)) / 0.04, 2.0));
			color *= (1.0 - wave * 0.12 * cd);
			color += vec3(1.0, 0.96, 0.86) * rim * 0.055 * cd;
		}
	}

	// 3. Diagonal shoji window light shaft (crisp & luminous when lantern is off / daytime).
	vec3 day_beam = vec3(1.00, 0.97, 0.88);
	vec3 twi_beam = mix(vec3(1.00, 0.86, 0.66), vec3(1.00, 0.74, 0.44), is_dusk);
	vec3 night_beam = vec3(0.66, 0.80, 1.00);
	vec3 beam_col = mix(day_beam, twi_beam, twilight * 0.85);
	beam_col = mix(beam_col, night_beam, night * 0.80);

	float y_prog = clamp(q_uv.y / 0.84, 0.0, 1.0);
	float beam_cx = 0.25 + y_prog * camp_window_slant();
	float beam_half = mix(0.15, 0.31, y_prog);
	float lat = smoothstep(1.0, 0.10, abs(q_uv.x - beam_cx) / max(0.01, beam_half));
	float vert = smoothstep(0.0, 0.10, y_prog) * smoothstep(1.0, 0.24, y_prog);
	float beam_mask = lat * vert;
	float beam_strength = mix(0.068, 0.024, lan) * (1.0 - rain * 0.30);
	beam_strength = mix(beam_strength, 0.026, night);
	color += beam_col * beam_mask * beam_strength * camp_window_transmission();

	// 4. Warm flickering andon desk lantern pool radiating across upper-left desk & open pages.
	float flick = 0.935 + 0.065 * sin(t * 3.1 + 0.5) * cos(t * 1.7 + 1.1) + 0.02 * sin(t * 6.4);
	float lan_core = radial_pool(q_uv, vec2(0.025, 0.100), vec2(0.11, 0.16)) * flick;
	float lan_pool = radial_pool(q_uv, vec2(0.095, 0.175), vec2(0.46, 0.54)) * flick;
	float lan_bounce = radial_pool(q_uv, vec2(0.32, 0.28), vec2(0.48, 0.46)) * flick;
	float lan_power = lan * mix(0.20, 0.28, max(night, twilight * 0.6));
	color += vec3(1.00, 0.77, 0.36) * lan_pool * lan_power * mix(1.0, 0.32, is_paper);
	color += vec3(1.00, 0.84, 0.48) * lan_bounce * lan * 0.055 * is_paper;
	color += vec3(1.00, 0.89, 0.54) * lan_core * lan * 0.38 * (1.0 - is_paper);

	// Subtle warm candlelight rim glint on lower-left brass loupe & lower-right seal box.
	float prop_glint = radial_pool(q_uv, vec2(0.024, 0.84), vec2(0.045, 0.08)) * lan * 0.14;
	prop_glint += radial_pool(q_uv, vec2(0.96, 0.91), vec2(0.045, 0.06)) * lan * 0.09;
	color += vec3(1.0, 0.84, 0.48) * prop_glint * flick;

	// 5. 12 layered pixel-quantized sunlit / candlelit dust motes drifting lazily over upper-left desk & margin.
	float mote = 0.0;
	for (int i = 0; i < 12; i++) {
		float fi = float(i);
		float depth = 0.45 + 0.55 * hash2(vec2(fi, 5.0));
		float mx = fract(0.02 + fi * 0.071 + t * 0.0042 * depth);
		float my = fract(0.05 + fi * 0.079 + sin(t * (0.45 + depth * 0.25) + fi * 1.9) * 0.024);
		vec2 m_px = floor(vec2(mx * 560.0, my * 350.0));
		if (abs(px.x - m_px.x) < 0.6 && abs(px.y - m_px.y) < 0.6) {
			mote += (0.12 + 0.10 * sin(t * 1.9 + fi * 2.3)) * depth;
		}
	}
	vec3 mote_col = mix(beam_col, vec3(1.0, 0.88, 0.56), lan * 0.78);
	color += mote_col * mote * (0.24 + 0.76 * max(beam_mask, lan_pool * lan));

	// 6. Gentle study-desk perimeter vignette (deepens cozy intimacy when lantern is lit).
	float vig = mix(0.11, 0.25, lan);
	float edge_x = smoothstep(0.048, 0.0, min(q_uv.x, 1.0 - q_uv.x)) * vig;
	float edge_y = smoothstep(0.058, 0.0, min(q_uv.y, 1.0 - q_uv.y)) * (vig + 0.04);
	color *= 1.0 - (edge_x + edge_y);

	COLOR = vec4(clamp(color, 0.0, 1.0), tex.a);
}
