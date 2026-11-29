shader_type canvas_item;
render_mode unshaded;

// Tactile Japanese bound-almanac material shader:
// - Walnut desk tabletop woodgrain surrounding the open book
// - Woven indigo-cedar bookcloth cover with subtle crosshatch texture
// - Multi-layer stacked cream deckle page edges (书口叠页)
// - Curved handmade washi spread with kozo paper fibers, 3D spine valley curvature,
//   and real-time diurnal oil-lamp / dusk / rain / snow light bleed (high contrast preserved).

global uniform vec3 camp_daylight;
global uniform vec2 camp_precipitation;
uniform vec2 surface_size = vec2(1100.0, 560.0);
uniform float spine_x_norm : hint_range(0.15, 0.85) = 0.36;
uniform float motion_enabled : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

float rounded_box_sdf(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * surface_size;
	vec2 sz = max(surface_size, vec2(1.0));
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);
	float t = TIME * motion_enabled;

	// Outer book cover & inner washi spread bounds inside the full-canvas Cards rect.
	vec2 cover_min = vec2(12.0, 10.0);
	vec2 cover_max = vec2(sz.x - 12.0, sz.y - 14.0);
	vec2 cover_center = 0.5 * (cover_min + cover_max);
	vec2 cover_half = 0.5 * (cover_max - cover_min);

	vec2 paper_min = cover_min + vec2(12.0, 6.0);
	vec2 paper_max = cover_max - vec2(12.0, 9.0);
	vec2 paper_center = 0.5 * (paper_min + paper_max);
	vec2 paper_half = 0.5 * (paper_max - paper_min);

	float cover_d = rounded_box_sdf(px - cover_center, cover_half, 5.0);
	float paper_d = rounded_box_sdf(px - paper_center, paper_half, 3.0);

	// 1. Warm walnut veranda desk backdrop (subtle woodgrain visible around cover edges).
	float w_grain = fbm(vec2(px.x * 0.018, px.y * 0.14));
	float w_fine = noise(vec2(px.x * 0.08, px.y * 0.65));
	vec3 desk_col = mix(vec3(0.24, 0.185, 0.138), vec3(0.30, 0.235, 0.172), w_grain * 0.72 + w_fine * 0.28);
	// Desk ambient AO shadow cast by the elevated bound volume.
	float sh_d1 = rounded_box_sdf(px - (cover_center + vec2(0.0, 4.5)), cover_half + vec2(2.0, 2.0), 6.0);
	float sh_d2 = rounded_box_sdf(px - (cover_center + vec2(0.0, 2.2)), cover_half + vec2(0.5, 0.5), 5.0);
	float desk_shadow = (1.0 - smoothstep(0.0, 7.0, sh_d1)) * 0.36 + (1.0 - smoothstep(0.0, 3.5, sh_d2)) * 0.34;
	desk_col *= (1.0 - clamp(desk_shadow, 0.0, 0.68));
	// Soft night/dusk wood atmosphere.
	desk_col = mix(desk_col, desk_col * vec3(0.76, 0.78, 0.86), night * 0.45);
	desk_col = mix(desk_col, desk_col * vec3(1.06, 0.94, 0.84), twilight * 0.35);

	// 2. Woven indigo-walnut linen bookcloth cover (和本布装封面).
	float weave_x = sin(px.x * 2.4) * 0.5 + 0.5;
	float weave_y = sin(px.y * 2.4) * 0.5 + 0.5;
	float cloth = mix(weave_x, weave_y, 0.5) * 0.032 + (fbm(px * 0.06) - 0.5) * 0.045;
	float cover_grad = clamp((px.y - cover_min.y) / max(cover_max.y - cover_min.y, 1.0), 0.0, 1.0);
	vec3 cover_col = mix(vec3(0.265, 0.220, 0.180), vec3(0.185, 0.150, 0.122), cover_grad) + vec3(cloth);
	// Subtle indigo-slate undertone in woven cloth & specular top bevel.
	cover_col = mix(cover_col, vec3(0.19, 0.21, 0.23) + vec3(cloth), 0.24);
	float cover_top_hi = (1.0 - smoothstep(0.0, 2.2, abs(px.y - cover_min.y - 1.0))) * step(cover_min.x + 6.0, px.x) * step(px.x, cover_max.x - 6.0);
	cover_col += vec3(0.28, 0.23, 0.16) * cover_top_hi * 0.55;

	// 3. Stacked cream deckle book edges between cover and top spread (书口叠页层纹).
	vec2 stack_min = cover_min + vec2(4.0, 2.0);
	vec2 stack_max = cover_max - vec2(4.0, 3.0);
	float stack_d = rounded_box_sdf(px - 0.5 * (stack_min + stack_max), 0.5 * (stack_max - stack_min), 3.5);
	float sheet_stripe = sin(px.x * 2.1) * 0.5 + 0.5;
	float bot_stripe = sin(px.y * 2.6) * 0.5 + 0.5;
	float is_bot_edge = smoothstep(paper_max.y - 1.0, paper_max.y + 2.0, px.y);
	float edge_lines = mix(sheet_stripe, bot_stripe, is_bot_edge);
	float edge_depth = clamp(paper_d / 9.0, 0.0, 1.0);
	vec3 stack_col = mix(vec3(0.905, 0.865, 0.770), vec3(0.760, 0.700, 0.585), edge_depth);
	stack_col -= vec3(0.052, 0.044, 0.032) * edge_lines;

	// 4. Handmade sunlit kozo washi open pages with 3D cylindrical folio arch & spine valley.
	float spine_px = spine_x_norm * sz.x;
	float dx_spine = px.x - spine_px;
	float dist_spine = abs(dx_spine);

	// Real kozo fiber & organic handmade pulp noise.
	float pulp = fbm(px * 0.028) - 0.5;
	float fine_grain = (hash(floor(px * 1.15)) - 0.5) * 0.016;
	float kozo_fiber = smoothstep(0.72, 0.92, noise(px * vec2(0.09, 0.85))) * 0.012
		+ smoothstep(0.75, 0.93, noise(px * vec2(0.72, 0.11))) * 0.008;

	// Warm ivory washi base with very subtle warm parchment aging near outer page borders.
	vec2 page_uv = clamp((px - paper_min) / max(paper_max - paper_min, vec2(1.0)), 0.0, 1.0);
	float outer_age = pow(max(abs(page_uv.x - 0.5) * 2.0, abs(page_uv.y - 0.5) * 2.0), 3.0);
	vec3 washi = vec3(0.962, 0.936, 0.874) + vec3(pulp * 0.024 + fine_grain) - vec3(kozo_fiber * 0.75);
	washi -= vec3(0.026, 0.024, 0.020) * outer_age;

	// Smooth 3D folio arch & spine valley shading:
	// Left & right pages gently rise away from the center crease, catching warm directional light from top-left.
	float valley = exp(-dist_spine * dist_spine / (26.0 * 26.0));
	float deep_crease = exp(-dist_spine * dist_spine / (5.5 * 5.5));
	float right_lip = exp(-pow(dx_spine - 11.0, 2.0) / (18.0 * 18.0)) * step(0.0, dx_spine);
	float left_arch = exp(-pow(dx_spine + 42.0, 2.0) / (95.0 * 95.0)) * step(dx_spine, 0.0);
	washi *= (1.0 - valley * 0.145 - deep_crease * 0.135);
	washi += vec3(0.024, 0.021, 0.014) * right_lip + vec3(0.012, 0.010, 0.006) * left_arch;

	// Subtle horizontal laid-paper screen marks (漉き簀 / laid lines every ~24px).
	float laid = smoothstep(0.93, 1.0, sin(px.y * 0.2618) * 0.5 + 0.5);
	washi -= vec3(0.012, 0.010, 0.007) * laid;

	// Top catchlight & delicate gilded bottom deckle highlight.
	float paper_top_hi = 1.0 - smoothstep(0.0, 1.6, abs(px.y - paper_min.y - 0.6));
	washi += vec3(0.045, 0.040, 0.030) * paper_top_hi;

	// Real-time ambient daylight, dawn/dusk, rain, snow, and cozy night oil-lamp pool (high readability preserved!).
	float is_dusk = smoothstep(-0.15, 0.15, camp_daylight.z);
	// Dawn: soft sunlit apricot across left edge; Dusk: persimmon-gold veranda sun across right edge.
	float twi_beam = mix(smoothstep(0.80, 0.05, page_uv.x), smoothstep(0.20, 0.95, page_uv.x), is_dusk) * (1.0 - page_uv.y * 0.45);
	vec3 twi_mul = mix(vec3(1.028, 0.995, 0.960), vec3(1.036, 0.982, 0.920), is_dusk);
	washi = mix(washi, washi * twi_mul, twilight * (0.42 + 0.36 * twi_beam));
	// Rain/Snow: crisp cool veranda atmosphere without greying out paper.
	washi = mix(washi, washi * vec3(0.968, 0.986, 1.015), rain * 0.38);
	washi = mix(washi, washi * vec3(0.988, 1.002, 1.022), snow * 0.32);
	// Night: cozy warm oil-lamp (行灯) light pool drifting gently from upper-left desk corner,
	// with cool moonlit slate shading at the far outer edges while keeping crisp reading contrast.
	vec2 lamp_pos = vec2(0.32 + sin(t * 0.18) * 0.025, 0.28 + cos(t * 0.14) * 0.02);
	vec2 lamp_delta = (page_uv - lamp_pos) * vec2(1.05, 1.25);
	float lamp_pool = exp(-dot(lamp_delta, lamp_delta) * 2.1);
	float lamp_flicker = 1.0 + 0.020 * sin(t * 3.7) * sin(t * 7.3);
	vec3 night_washi = washi * vec3(0.840, 0.845, 0.865) + vec3(0.145, 0.098, 0.032) * lamp_pool * lamp_flicker;
	washi = mix(washi, night_washi, night * 0.82);

	// Compose Desk -> Bookcloth Cover -> Stacked Deckle Edges -> Washi Spread seamlessly with AA edges.
	vec3 col = desk_col;
	float m_cover = 1.0 - smoothstep(-0.7, 0.7, cover_d);
	col = mix(col, cover_col, m_cover);
	float m_stack = 1.0 - smoothstep(-0.7, 0.7, stack_d);
	col = mix(col, stack_col, m_stack);
	float m_paper = 1.0 - smoothstep(-0.7, 0.7, paper_d);
	col = mix(col, washi, m_paper);

	// Soft outer desk vignette grounding the open thread-bound volume on the walnut study desk.
	vec2 desk_uv = px / sz;
	float edge_vig = pow(max(abs(desk_uv.x - 0.5) * 2.0, abs(desk_uv.y - 0.5) * 2.0), 4.0);
	col *= (1.0 - edge_vig * 0.14 * (1.0 - m_paper));

	COLOR = vec4(col, 1.0);
}
