shader_type canvas_item;
render_mode unshaded;

uniform vec2 surface_size = vec2(1000.0, 600.0);
uniform float motion_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.012;
varying vec2 paper_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
void vertex() {
	paper_position = VERTEX;
}
void fragment() {
	vec2 p = paper_position;
	vec2 uv = p / max(surface_size, vec2(1.0));
	float t = TIME * motion_enabled;
	// Fixed fibers and uneven pulp: no frame-to-frame television noise.
	float grain = hash(floor(p * 1.35)) - 0.5;
	float pulp = noise(p * 0.045) - 0.5;
	float fiber = smoothstep(0.69, 0.9, noise(p * vec2(0.14, 1.1)));
	vec3 paper = COLOR.rgb + vec3(grain * grain_strength + pulp * 0.012 - fiber * 0.006);
	float edge = pow(clamp(length((uv - 0.5) * vec2(1.0, 0.8)), 0.0, 1.0), 2.0);
	paper -= vec3(0.025, 0.020, 0.012) * edge;
	// Broad warm light drifts slowly over the material, beneath all text.
	vec2 light_center = vec2(0.25 + sin(t * 0.12) * 0.17, 0.28 + cos(t * 0.09) * 0.12);
	float light = exp(-dot((uv - light_center) * vec2(1.1, 1.4), (uv - light_center) * vec2(1.1, 1.4)) * 4.0);
	paper += vec3(0.018, 0.013, 0.006) * light;
	// Sparse dust caught in the light. Aspect correction keeps each mote round.
	float dust = 0.0;
	for (int i = 0; i < 12; i++) {
		float seed = float(i);
		vec2 at = vec2(fract(hash(vec2(seed, 8.0)) + t * (0.002 + hash(vec2(seed, 3.0)) * 0.003)),
			fract(hash(vec2(seed, 5.0)) - t * (0.004 + hash(vec2(seed, 4.0)) * 0.003)));
		vec2 delta = (uv - at) * surface_size;
		float r = 0.8 + hash(vec2(seed, 1.0)) * 1.2;
		dust += exp(-dot(delta, delta) / (r * r)) * (0.25 + 0.15 * sin(t * 0.8 + seed));
	}
	COLOR = vec4(paper + vec3(0.06, 0.045, 0.02) * dust, COLOR.a);
}
