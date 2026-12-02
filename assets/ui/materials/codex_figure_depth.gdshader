shader_type canvas_item;
render_mode unshaded;

// Restrained 2.5D pixel-art figure-ground depth & materiality shader for Codex specimens.
// Adds directional top-left sunlit rim, internal fold plane bevel, subtle metallic gleam,
// cool ink-wash shadow bevel, and whisper-soft 1-texel shadow-side relief without outer borders.
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float relief_alpha : hint_range(0.0, 0.4) = 0.22;
uniform vec3 rim_tint : source_color = vec3(1.0, 0.94, 0.80);

varying vec4 v_tint;

void vertex() {
	v_tint = COLOR;
}

float in_bounds(vec2 uv) {
	return step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec3 luma = vec3(0.30, 0.59, 0.11);

	if (tex.a > 0.12) {
		vec2 uv_ul = UV - px * vec2(1.0, 1.0);
		vec2 uv_u  = UV - px * vec2(0.0, 1.0);
		vec2 uv_l  = UV - px * vec2(1.0, 0.0);
		vec2 uv_dr = UV + px * vec2(1.0, 1.0);
		vec2 uv_d  = UV + px * vec2(0.0, 1.0);
		vec2 uv_r  = UV + px * vec2(1.0, 0.0);

		float a_ul = texture(TEXTURE, clamp(uv_ul, vec2(0.0), vec2(1.0))).a * in_bounds(uv_ul);
		float a_u  = texture(TEXTURE, clamp(uv_u,  vec2(0.0), vec2(1.0))).a * in_bounds(uv_u);
		float a_l  = texture(TEXTURE, clamp(uv_l,  vec2(0.0), vec2(1.0))).a * in_bounds(uv_l);
		vec4 s_dr  = texture(TEXTURE, clamp(uv_dr, vec2(0.0), vec2(1.0)));
		vec4 s_d   = texture(TEXTURE, clamp(uv_d,  vec2(0.0), vec2(1.0)));
		vec4 s_r   = texture(TEXTURE, clamp(uv_r,  vec2(0.0), vec2(1.0)));
		float a_dr = s_dr.a * in_bounds(uv_dr);
		float a_d  = s_d.a * in_bounds(uv_d);
		float a_r  = s_r.a * in_bounds(uv_r);

		float val = dot(tex.rgb, luma);
		// Internal fold & plate bevel: illuminates top-left facing ridges inside the sprite.
		float lower = mix(val, dot(s_d.rgb, luma), a_d);
		float right_v = mix(val, dot(s_r.rgb, luma), a_r);
		float plane = smoothstep(0.04, 0.28, val - mix(lower, right_v, 0.44));

		// Directional sunlight from upper-left: sculpts head/shoulders without any outer border.
		float rim_tl = clamp(max(tex.a - a_ul, 0.0) * 0.72 + max(tex.a - a_u, 0.0) * 0.36 + max(tex.a - a_l, 0.0) * 0.24, 0.0, 1.0);
		// Opposite shadow-side bevel on lower-right edge gives tactile 3D roundness.
		float rim_br = clamp(max(tex.a - a_dr, 0.0) * 0.72 + max(tex.a - a_d, 0.0) * 0.32, 0.0, 1.0);

		// Gentle foreground tonal lift so the character naturally reads one plane closer than the misty backdrop.
		vec3 col = tex.rgb;
		vec3 lifted = (col - vec3(0.45)) * 1.07 + vec3(0.47);
		col = mix(col, clamp(lifted, 0.0, 1.0), 0.80 * strength);

		// Apply warm top-left sunlight rim, internal fold bevel, and crisp metallic specular glint.
		col += rim_tint * ((0.185 * rim_tl + 0.075 * plane) * strength);
		col += vec3(1.0, 0.97, 0.90) * (plane * smoothstep(0.54, 0.88, val) * 0.14 * strength);
		// Cool atmospheric ink shadow bevel on bottom-right.
		col = mix(col, col * vec3(0.74, 0.78, 0.88), 0.50 * rim_br * strength);

		COLOR = vec4(clamp(col, 0.0, 1.0), tex.a) * v_tint;
	} else if (relief_alpha * strength > 0.005) {
		// Whisper-soft 1-texel shadow-side diorama relief ONLY on bottom-right (never a 4-sided outline).
		vec2 uv_sh = UV - px * vec2(1.0, 1.0);
		float behind = texture(TEXTURE, clamp(uv_sh, vec2(0.0), vec2(1.0))).a * in_bounds(uv_sh);
		if (behind > 0.35) {
			COLOR = vec4(0.10, 0.08, 0.065, relief_alpha * strength * behind * v_tint.a);
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		COLOR = vec4(0.0);
	}
}
