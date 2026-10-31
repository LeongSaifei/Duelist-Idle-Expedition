shader_type canvas_item;
render_mode unshaded;
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 step_uv = TEXTURE_PIXEL_SIZE;
	float facing = max(tex.a - texture(TEXTURE, UV - step_uv * vec2(1.0, 1.0)).a, 0.0);
	vec3 color = tex.rgb * vec3(1.035, 1.02, 1.0);
	color += vec3(0.17, 0.15, 0.095) * facing;
	COLOR = vec4(color, tex.a) * tint;
}
