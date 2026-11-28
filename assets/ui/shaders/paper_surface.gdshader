shader_type canvas_item;
render_mode unshaded;

global uniform vec3 camp_daylight;
global uniform vec2 camp_precipitation;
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
	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);
	float is_dusk = smoothstep(-0.15, 0.15, camp_daylight.z);
	float rain = clamp(camp_precipitation.x, 0.0, 1.0);
	float snow = clamp(camp_precipitation.y, 0.0, 1.0);
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float light_surface = smoothstep(0.32, 0.65, lum);

	// Dual-axis handmade kozo paper fibers and gentle deckle pulp variation.
	float grain = hash(floor(p * 1.35)) - 0.5;
	float pulp = noise(p * 0.042) - 0.5;
	float fiber_h = smoothstep(0.70, 0.90, noise(p * vec2(0.12, 1.05)));
	float fiber_v = smoothstep(0.74, 0.92, noise(p * vec2(0.95, 0.14)));
	vec3 paper = COLOR.rgb + vec3(grain * grain_strength + pulp * 0.014 - fiber_h * 0.0055 - fiber_v * 0.0035);

	// Distinct Dawn Apricot vs Dusk Persimmon, Cozy Night Lantern, Rain Slate & Snow Ivory bleed (crisp reading preserved).
	vec3 dawn_mul = vec3(1.028, 0.996, 0.968);
	vec3 dusk_mul = vec3(1.036, 0.984, 0.932);
	vec3 twi_mul = mix(dawn_mul, dusk_mul, is_dusk);
	paper = mix(paper, paper * twi_mul, twilight * 0.68 * light_surface);
	paper = mix(paper, paper * vec3(0.965, 0.952, 0.928), night * 0.56 * light_surface);
	paper = mix(paper, paper * vec3(0.964, 0.984, 1.016), rain * 0.44 * light_surface);
	paper = mix(paper, paper * vec3(0.988, 1.004, 1.024), snow * 0.38 * light_surface);

	float edge = pow(clamp(length((uv - 0.5) * vec2(1.0, 0.8)), 0.0, 1.0), 2.0);
	paper -= vec3(0.022, 0.018, 0.012) * edge * (1.0 + night * 0.65);

	// Warm shoji / andon lantern light pool drifting softly beneath text (brightens warmly at twilight & night).
	vec2 light_center = vec2(0.32 + sin(t * 0.11) * 0.12, 0.24 + cos(t * 0.08) * 0.09);
	float light = exp(-dot((uv - light_center) * vec2(1.02, 1.30), (uv - light_center) * vec2(1.02, 1.30)) * 3.1);
	float flicker = 1.0 + 0.018 * sin(t * 3.4) * cos(t * 5.7) * night;
	paper += vec3(0.026, 0.019, 0.008) * light * flicker * (1.0 + max(night * 0.95, twilight * 0.55));

	// Whisper-subtle dappled foliage/rain shadow sway near upper-left corner on light paper.
	float sway = noise(vec2(uv.x * 4.5 + sin(t * 0.22) * 0.25, uv.y * 3.5 + t * (0.04 + rain * 0.08)));
	float corner_mask = (1.0 - smoothstep(0.0, 0.42, uv.x)) * (1.0 - smoothstep(0.0, 0.36, uv.y));
	paper -= vec3(0.014, 0.012, 0.008) * smoothstep(0.55, 0.85, sway) * corner_mask * light_surface;

	// Sparse sunlit / lantern dust motes.
	float dust = 0.0;
	for (int i = 0; i < 10; i++) {
		float seed = float(i);
		vec2 at = vec2(fract(hash(vec2(seed, 8.0)) + t * (0.0018 + hash(vec2(seed, 3.0)) * 0.0025)),
			fract(hash(vec2(seed, 5.0)) - t * (0.0035 + hash(vec2(seed, 4.0)) * 0.0028)));
		vec2 delta = (uv - at) * surface_size;
		float r = 0.8 + hash(vec2(seed, 1.0)) * 1.1;
		dust += exp(-dot(delta, delta) / (r * r)) * (0.22 + 0.14 * sin(t * 0.8 + seed));
	}
	COLOR = vec4(paper + vec3(0.055, 0.042, 0.020) * dust, COLOR.a);
}
