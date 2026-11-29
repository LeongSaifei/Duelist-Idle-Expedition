shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_ground_light.gdshaderinc"

// Ground moisture and snow height in the same units as the relief in the texture.
uniform vec2 surface = vec2(0.0);
varying vec4 tint;
varying vec2 camp_position;
void vertex() {
	tint = COLOR;
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
void fragment() {
	vec4 leaf = texture(TEXTURE, UV);
	float cover = smoothstep(leaf.a - 0.035, leaf.a + 0.035, surface.y);
	vec3 wet = leaf.rgb * mix(vec3(1.0), vec3(0.59, 0.64, 0.68), surface.x);
	float fleck = camp_hash(floor(UV / TEXTURE_PIXEL_SIZE));
	vec3 snow = mix(vec3(0.74, 0.81, 0.85), vec3(0.95, 0.96, 0.94), 0.3 + fleck * 0.7);
	vec3 albedo = mix(wet, snow, cover);
	vec3 col = camp_ambient(albedo);
	col += camp_ground_spill_rgb(camp_position) * vec3(0.45, 0.34, 0.22) * (0.25 + 0.75 * albedo);
	COLOR = vec4(col, step(0.001, leaf.a)) * tint;
}
