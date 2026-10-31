shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float grass = 0.0;
varying vec2 camp_position;
void vertex() {
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = floor(FRAGCOORD.xy);
	float grain = hash(p) - 0.5;
	float fleck = step(0.965, hash(floor(p / vec2(4.0, 2.0))));
	float rut = sin(UV.y * 24.0 + sin(UV.x * 35.0) * 0.4) * 0.008;
	vec3 base = mix(COLOR.rgb, vec3(0.80, 0.76, 0.62), 0.15);
	base += grain * 0.05 + fleck * vec3(0.065, 0.055, 0.025) + rut;
	base -= vec3(0.07, 0.055, 0.02) * (1.0 - UV.y) * grass;
	vec2 scene_uv = camp_coordinates(camp_position);
	float t = TIME * motion_enabled;
	base = camp_surface_light(base, scene_uv, t, 0.5);
	// Broad warm pools and cool, soft cloud shadows belong to the same field
	// as the roofs and canopy, rather than repeating at each small ground strip.
	base += vec3(0.06, 0.043, 0.015) * camp_sunbeams(scene_uv, t) * lighting_strength;
	COLOR = vec4(base, COLOR.a);
}
