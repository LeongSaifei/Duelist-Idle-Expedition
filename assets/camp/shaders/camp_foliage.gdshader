shader_type canvas_item;
render_mode unshaded;
uniform bool ground_decoration = false;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_ground_light.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float canopy_bend_pixels = 2.0;
uniform bool spring_blossoms = false;
varying vec4 vertex_tint;
varying vec2 camp_position;
void vertex() {
	vertex_tint = COLOR;
	float phase = MODEL_MATRIX[3].x * 0.031;
	float gust = 0.20 * sin(TIME * 1.9 + phase) + 0.12 * sin(TIME * 3.1 + phase * 1.7);
	VERTEX.x += (1.0 - UV.y) * canopy_bend_pixels * camp_wind * (1.0 + motion_enabled * gust);
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	float t = TIME * motion_enabled;
	float weight = pow(1.0 - UV.y, 2.0);
	vec4 tex = texture(TEXTURE, UV);
	vec3 color = mix(tex.rgb, vec3(0.78, 0.77, 0.59), 0.055);
	float leaf = smoothstep(0.22, 0.65, max(color.r, color.g));
	float luma = dot(color, vec3(0.30, 0.58, 0.12));
	vec3 leaves;
	if (camp_climate.x < 0.5) {
		leaves = spring_blossoms ? vec3(1.05, 0.86, 0.89) * luma + vec3(0.13, 0.09, 0.10) :
			vec3(0.82, 0.99, 0.65) * luma + vec3(0.08, 0.09, 0.06);
	} else if (camp_climate.x < 1.5) {
		leaves = vec3(0.52, 0.89, 0.51) * luma + vec3(0.03, 0.10, 0.04);
	} else if (camp_climate.x < 2.5) {
		leaves = vec3(1.22, 0.73, 0.34) * luma + vec3(0.09, 0.04, 0.01);
	} else {
		leaves = vec3(0.61, 0.70, 0.77) * luma + vec3(0.29, 0.30, 0.29);
	}
	color = mix(color, leaves, leaf * 0.83);
	if (ground_decoration) color = camp_decoration_weather(color, UV);
	vec3 base_albedo = color;
	color = camp_surface_light(color, camp_coordinates(camp_position), t, weight * 0.8);
	color += camp_ground_spill_rgb(camp_position) * vec3(0.38, 0.28, 0.18) * (0.18 + 0.82 * base_albedo);
	COLOR = vec4(color, tex.a) * vertex_tint;
}
