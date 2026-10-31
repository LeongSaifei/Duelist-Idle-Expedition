shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
uniform float motion_enabled = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
void fragment() {
	float t = TIME * motion_enabled;
	vec3 sky = mix(vec3(0.74, 0.84, 0.82), vec3(0.94, 0.91, 0.80), smoothstep(0.0, 1.0, UV.y));
	float cloud = noise(UV * vec2(9.0, 3.3) + vec2(t * 0.012, 0.0));
	cloud = cloud * 0.7 + noise(UV * vec2(21.0, 6.0) + vec2(t * 0.018, 0.0)) * 0.3;
	sky = mix(sky, vec3(1.0, 0.97, 0.88), smoothstep(0.48, 0.76, cloud) * 0.64);
	float light = exp(-dot((UV - vec2(0.28, 0.1)) * vec2(2.0, 0.8), (UV - vec2(0.28, 0.1)) * vec2(2.0, 0.8)) * 3.0);
	sky += vec3(0.06, 0.035, 0.0) * light;
	sky += vec3(0.045, 0.032, 0.012) * camp_sunbeams(UV, t) * lighting_strength;
	float grain = (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.018;
	COLOR = vec4(sky + grain, 1.0);
}
