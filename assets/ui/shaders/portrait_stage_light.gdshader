shader_type canvas_item;
render_mode unshaded;

uniform float motion_enabled = 1.0;
uniform float ground_ratio = 0.8;
uniform vec2 extent = vec2(320.0);

float hash(vec2 p) {
	vec3 n = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	n += dot(n, n.yzx + 33.33);
	return fract((n.x + n.y) * n.z);
}

float wash(vec2 p) {
	vec2 cell = floor(p);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), w.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0)), w.x), w.y);
}

// Each ridge descends into a different valley. The pigment fades below its crest.
float ridge(vec2 uv, float valley, float crest, float depth, float seed) {
	float side = smoothstep(0.05, 0.68, abs(uv.x - valley));
	// Intersect slanted faces at uneven intervals to form an ink-wash skyline.
	float x = uv.x * 7.5 + seed;
	float shoulder = mix(hash(vec2(floor(x), seed)), hash(vec2(floor(x) + 1.0, seed)), fract(x));
	float detail = wash(vec2(uv.x * 30.0, seed));
	float top = crest - side * depth - (0.025 + 0.083 * side) * shoulder - 0.009 * detail;
	float below = uv.y - top;
	float edge_width = max(0.0014, 0.85 / max(extent.y, 1.0));
	float folds = wash(vec2(uv.x * 30.0 + below * 16.0, seed));
	float ink = 1.0 - smoothstep(0.0, 0.15, below);
	return smoothstep(-edge_width, edge_width, below) * ink * (0.77 + 0.29 * folds);
}

// Sparse grass silhouettes at the outer edges of the bank, in screen proportions.
float grass(vec2 p, float t) {
	float stem = 0.0;
	for (int i = 0; i < 7; i++) {
		float seed = float(i);
		float root = 0.03 + 0.16 * hash(vec2(seed, 2.0));
		float height = 0.023 + 0.047 * hash(vec2(seed, 8.0));
		float u = clamp(p.y / height, 0.0, 1.0);
		float lean = 0.008 + 0.023 * hash(vec2(seed, 4.0));
		float x = root + (lean + 0.003 * sin(t + seed)) * u * u;
		float width = mix(0.0018, 0.00015, u);
		float aa = 0.65 / max(extent.x, 1.0);
		stem = max(stem, (1.0 - smoothstep(width, width + aa, abs(p.x - x)))
				* (1.0 - smoothstep(height - aa, height + aa, p.y)));
	}
	return stem;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * 0.18 * motion_enabled;
	float side = smoothstep(0.10, 0.52, abs(uv.x - 0.5));
	float pigment = wash(uv * vec2(18.0, 12.0)) - 0.5;
	vec3 ivory = vec3(0.90, 0.875, 0.79);
	vec3 sky = mix(vec3(0.67, 0.74, 0.73), ivory, smoothstep(-0.18, 0.64, uv.y));
	vec2 light = (uv - vec2(0.65, 0.30)) * vec2(1.5, 1.0);
	sky += vec3(0.085, 0.064, 0.036) * exp(-4.0 * dot(light, light));
	// Broad, slow bands of vapour dissolve before they reach the silhouette.
	float vapour = wash(vec2(uv.x * 2.8 + 0.16 * sin(t * 0.43), uv.y * 11.0 + 4.0));
	vec3 color = sky + (vapour - 0.5) * (0.017 + 0.036 * side);
	color = mix(color, vec3(0.63, 0.70, 0.68), ridge(uv, 0.65, 0.52, 0.19, 5.1) * (0.24 + 0.38 * side));
	color = mix(color, vec3(0.51, 0.62, 0.61), ridge(uv, 0.37, 0.58, 0.14, 9.3) * (0.19 + 0.49 * side));
	color = mix(color, vec3(0.44, 0.54, 0.51), ridge(uv, 0.58, 0.65, 0.10, 16.7) * (0.15 + 0.49 * side));

	// The pale lake and its broken reflections occupy a narrow band behind the bank.
	float water = smoothstep(0.612, 0.676, uv.y);
	color = mix(color, vec3(0.73, 0.79, 0.75) + pigment * 0.024, water * 0.78);
	float ripple = wash(vec2(uv.x * 13.0 + 0.2 * sin(t), uv.y * 154.0));
	color += vec3(0.058, 0.056, 0.047) * smoothstep(0.64, 0.90, ripple) * water * side;

	float bank = ground_ratio - 0.065 + 0.016 * sin(uv.x * 6.0 - 0.5)
			+ (wash(vec2(uv.x * 8.0, 5.0)) - 0.5) * 0.012;
	float shore = smoothstep(bank - 0.005, bank + 0.005, uv.y);
	vec3 sand = mix(ivory, vec3(0.72, 0.72, 0.62), smoothstep(bank, 1.10, uv.y));
	float silt = wash(vec2(uv.x * 11.0 + uv.y, uv.y * 82.0));
	color = mix(color, sand + pigment * 0.008 + (silt - 0.5) * 0.022 * side, shore);
	float height = (bank - uv.y) * extent.y / max(extent.x, 1.0);
	if (side > 0.60 && height >= 0.0 && height < 0.075) {
		bool right = uv.x > 0.5;
		vec2 p = vec2(right ? (1.0 - uv.x) * 1.3 : uv.x, height * (right ? 1.45 : 1.0));
		color = mix(color, vec3(0.50, 0.54, 0.44), grass(p, t) * 0.52);
	}

	vec2 foot = (uv - vec2(0.50, ground_ratio)) * extent;
	vec2 shadow_radius = vec2(min(extent.x * 0.13, 38.0), clamp(extent.y * 0.013, 1.8, 5.0));
	float shadow = exp(-dot(foot / shadow_radius, foot / shadow_radius));
	color *= 1.0 - 0.19 * shadow;
	float grain = hash(floor(uv * extent)) - 0.5;
	COLOR *= vec4(color + pigment * 0.011 + grain * 0.012, 1.0);
}
