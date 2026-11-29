shader_type canvas_item;
render_mode unshaded;

uniform vec4 shadow_tint : source_color = vec4(0.11, 0.07, 0.06, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float mask = step(0.15, tex.a);
	COLOR = vec4(shadow_tint.rgb, mask * COLOR.a * shadow_tint.a);
}
