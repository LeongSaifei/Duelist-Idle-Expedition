shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform vec2 extent = vec2(1206.0, 124.0);
float hash(float p) { return fract(sin(p * 127.1) * 43758.5453); }
void fragment() {
	float t = TIME * motion_enabled;
	vec3 light_color = vec3(1.0, 0.88, 0.63);
	vec2 scene_uv = UV * extent / vec2(1206.0, 124.0);
	float rays = camp_sunbeams(scene_uv, t) * lighting_strength * 0.28 * (1.0 - UV.y * 0.55);
	float alpha = rays;
	for (int i = 0; i < 20; i++) {
		float seed = float(i) + 1.0;
		vec2 at = vec2(fract(hash(seed) + t * (0.004 + hash(seed + 9.0) * 0.004)), fract(hash(seed + 30.0) + t * (0.016 + hash(seed + 19.0) * 0.022)));
		at.x += sin(t * 0.6 + seed) * 0.004;
		vec2 delta = (UV - at) * extent;
		float petal = exp(-dot(delta * vec2(0.75, 1.5), delta * vec2(0.75, 1.5)) / 1.6);
		alpha += petal * 0.55;
	}
	COLOR = vec4(light_color, min(alpha, 0.65));
}
