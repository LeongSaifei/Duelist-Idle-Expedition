shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
uniform float motion_enabled = 1.0;
varying vec4 vertex_tint;
varying vec2 camp_position;
void vertex() {
	vertex_tint = COLOR;
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float t = TIME * motion_enabled;
	float weight = pow(1.0 - UV.y, 2.0);
	vec2 uv = UV + vec2(sin(t * 1.5 + UV.y * 3.0) * 0.004 * weight, 0.0);
	vec4 tex = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0)));
	vec3 color = mix(tex.rgb, vec3(0.78, 0.77, 0.59), 0.055);
	color = camp_surface_light(color, camp_coordinates(camp_position), t, weight * 0.8);
	COLOR = vec4(color, tex.a) * vertex_tint;
}
