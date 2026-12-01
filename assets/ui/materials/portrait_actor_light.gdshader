shader_type canvas_item;
render_mode unshaded;
// Tactile pixel-art portrait materiality for Residence & Roster cards (zero outer border).
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a <= 0.05) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec3 luma = vec3(0.30, 0.59, 0.11);
		float val = dot(tex.rgb, luma);
		float a_ul = texture(TEXTURE, UV - px * vec2(1.0, 1.0)).a;
		vec4 s_d = texture(TEXTURE, UV + vec2(0.0, px.y));
		vec4 s_r = texture(TEXTURE, UV + vec2(px.x, 0.0));
		float a_dr = texture(TEXTURE, UV + px * vec2(1.0, 1.0)).a;
		float facing = max(tex.a - a_ul, 0.0);
		float back = max(tex.a - a_dr, 0.0) * (1.0 - facing);
		float plane = smoothstep(0.045, 0.28, val - mix(mix(val, dot(s_d.rgb, luma), s_d.a), mix(val, dot(s_r.rgb, luma), s_r.a), 0.42));
		vec3 color = tex.rgb * vec3(1.035, 1.02, 1.0);
		color += vec3(0.17, 0.15, 0.10) * facing;
		color += vec3(0.08, 0.075, 0.06) * plane;
		color += vec3(0.12, 0.115, 0.10) * plane * smoothstep(0.55, 0.88, val);
		color = mix(color, color * vec3(0.80, 0.83, 0.91), back * 0.36);
		COLOR = vec4(clamp(color, 0.0, 1.0), tex.a) * tint;
	}
}
