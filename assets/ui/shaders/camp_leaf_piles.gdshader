shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"

// Ground moisture and snow height in the same units as the relief in the texture.
uniform vec2 surface = vec2(0.0);
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 leaf = texture(TEXTURE, UV);
	float cover = smoothstep(leaf.a - 0.035, leaf.a + 0.035, surface.y);
	vec3 wet = leaf.rgb * mix(vec3(1.0), vec3(0.59, 0.64, 0.68), surface.x);
	float fleck = camp_hash(floor(UV / TEXTURE_PIXEL_SIZE));
	vec3 snow = mix(vec3(0.74, 0.81, 0.85), vec3(0.95, 0.96, 0.94), 0.3 + fleck * 0.7);
	COLOR = vec4(camp_ambient(mix(wet, snow, cover)), step(0.001, leaf.a)) * tint;
}
