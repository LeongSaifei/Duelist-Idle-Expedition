shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_ground_light.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float grass = 0.0;
uniform vec3 canopy_centers;
varying vec2 camp_position;
void vertex() {
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// Leaves sit in stable, irregular patches at the foot of the deciduous trees.
vec3 leaf_litter(vec3 soil, vec2 p, vec2 spacing, float density, bool petals) {
	vec2 cell = floor(p / spacing);
	float seed = camp_hash(cell);
	vec2 center = (0.32 + 0.36 * vec2(seed, camp_hash(cell + 29.0))) * spacing;
	vec2 d = mod(p, spacing) - center;
	if (petals) { d *= vec2(1.65, 1.4); }
	float tilt = (camp_hash(cell + 12.0) - 0.5) * 1.05;
	d.y -= d.x * tilt;
	d /= vec2(2.1 + seed * 1.6, 1.0 + seed * 0.65);
	float outline = abs(d.x) + abs(d.y) * (0.85 + 0.2 * abs(d.x));
	float leaf = (1.0 - smoothstep(0.77, 1.09, outline)) * step(camp_hash(cell + 53.0), density);
	float shadow = (1.0 - smoothstep(0.65, 1.27, abs(d.x) + abs(d.y - 0.48))) * step(camp_hash(cell + 53.0), density);
	vec3 pigment = mix(vec3(0.48, 0.17, 0.075), vec3(0.93, 0.60, 0.21), seed);
	if (petals) { pigment = mix(vec3(0.88, 0.57, 0.59), vec3(1.0, 0.89, 0.85), seed); }
	pigment += vec3(0.10, 0.056, 0.019) * (1.0 - smoothstep(0.10, 0.40, abs(d.y))) * (1.0 - abs(d.x));
	return mix(soil * (1.0 - shadow * 0.23), pigment, leaf);
}

float rain_impact(vec2 p, float t, float rain) {
	vec2 spacing = vec2(14.0, 6.0);
	vec2 cell = floor(p / spacing);
	float seed = camp_hash(cell);
	float clock = t * (0.95 + seed * 0.5) + seed * 9.0;
	float phase = fract(clock);
	vec2 hit = cell + floor(clock) * 13.0;
	vec2 center = (0.32 + 0.36 * vec2(camp_hash(hit), camp_hash(hit + 17.0))) * spacing;
	vec2 d = mod(p, spacing) - center;
	float radius = length(d * vec2(0.88, 2.35));
	float ring = (1.0 - smoothstep(0.30, 1.05, abs(radius - (0.45 + phase * 4.7))))
		* (1.0 - smoothstep(0.16, 0.83, phase));
	float burst_phase = min(phase * 3.4, 1.0);
	vec2 spray = vec2(abs(d.x) - burst_phase * 2.1, d.y + sin(burst_phase * 3.14) * 1.8);
	float spray_mask = (1.0 - smoothstep(0.25, 0.88, length(spray))) * (1.0 - burst_phase);
	float impact = smoothstep(0.0, 0.12, rain * 0.55 - camp_hash(hit + 7.0));
	return max(ring, spray_mask) * impact;
}

// Each pellet meets the ground, rebounds twice, then settles briefly.
float hail_on_ground(vec2 p, float t) {
	vec2 spacing = vec2(15.0, 9.0);
	vec2 cell = floor(p / spacing);
	float seed = camp_hash(cell + 9.0);
	float phase = fract(t * (0.85 + seed * 0.6) + seed * 8.0);
	float bounce = phase < 0.55 ? 3.4 * sin(3.14159 * phase / 0.55) :
		1.5 * sin(3.14159 * clamp((phase - 0.55) / 0.30, 0.0, 1.0));
	vec2 d = mod(p, spacing) - vec2(3.0 + 5.0 * seed + 3.0 * phase, 6.4 - bounce);
	return (1.0 - smoothstep(0.65, 1.65, abs(d.x) + abs(d.y))) * (1.0 - smoothstep(0.85, 1.0, phase));
}

void fragment() {
	vec2 p = floor(FRAGCOORD.xy);
	float grain = hash(p) - 0.5;
	float fleck = step(0.962, hash(floor(p / vec2(4.0, 2.0))));
	float pebble = step(0.978, hash(floor(p / vec2(3.0, 2.0)) + vec2(17.0, 5.0)));
	// Subtle worn village cart ruts & bright center sand lane on the path, organic tuft border along grass edge.
	float rut_wave = sin(UV.x * 28.0) * 0.03;
	float rut_a = exp(-pow((UV.y - (0.34 + rut_wave)) * 9.5, 2.0));
	float rut_b = exp(-pow((UV.y - (0.72 + rut_wave)) * 9.5, 2.0));
	float cart_rut = (rut_a + rut_b) * (1.0 - grass) * 0.045;
	float center_worn = exp(-pow((UV.y - 0.52) * 3.6, 2.0)) * (1.0 - grass) * 0.032;
	float edge_fringe = (1.0 - smoothstep(0.0, 0.24, UV.y)) * (1.0 - grass) * step(0.45, camp_noise(floor(camp_position) * vec2(0.18, 0.45)));
	vec3 base = mix(COLOR.rgb, vec3(0.80, 0.76, 0.62), 0.15);
	base += grain * 0.048 + fleck * vec3(0.058, 0.050, 0.024) - pebble * vec3(0.045, 0.040, 0.032) * (1.0 - grass);
	base += vec3(0.036, 0.032, 0.020) * center_worn - vec3(0.055, 0.046, 0.030) * cart_rut;
	base -= vec3(0.07, 0.055, 0.02) * (1.0 - UV.y) * grass;
	vec2 scene_uv = camp_coordinates(camp_position);
	float t = TIME * motion_enabled;
	// Seasonal meadow palette: fresh spring sage, summer moss, autumn dry gold, winter muted frost-straw (no bright green under snow!).
	vec3 meadow = camp_climate.x < 0.5 ? vec3(0.88, 1.04, 0.79) :
		(camp_climate.x < 1.5 ? vec3(0.76, 0.96, 0.69) :
		(camp_climate.x < 2.5 ? vec3(1.04, 0.90, 0.72) : vec3(0.86, 0.85, 0.81)));
	vec2 terrain = floor(camp_position);
	base *= mix(vec3(1.0), meadow, grass);
	// Organic grass tufts softly creeping onto top edge of dirt path
	vec3 fringe_grass = vec3(0.60, 0.66, 0.50) * meadow;
	base = mix(base, fringe_grass, edge_fringe * 0.52);
	float sp = clamp(camp_microclimate.x, 0.0, 1.0);
	if (camp_climate.x < 0.5) {
		float cherry = 1.0 - smoothstep(8.0, 71.0, abs(terrain.x - canopy_centers.x));
		float petal_curve = mix(0.35, 1.0, smoothstep(0.18, 0.72, sp));
		base = leaf_litter(base, terrain, vec2(8.0, 5.8), 0.24 * cherry * petal_curve, true);
	} else if (camp_climate.x > 1.5 && camp_climate.x < 2.5) {
		vec3 distances = abs(vec3(terrain.x) - canopy_centers);
		float near_tree = 1.0 - smoothstep(9.0, 94.0, min(distances.x, min(distances.y, distances.z)));
		float patches = camp_noise(terrain * vec2(0.055, 0.10));
		float aut_curve = mix(0.45, 1.15, smoothstep(0.12, 0.85, sp));
		float density = (0.04 + near_tree * 0.17 + grass * 0.045) * aut_curve;
		base = leaf_litter(base, terrain, vec2(10.0, 5.8), density, false);
		base = leaf_litter(base, terrain + vec2(23.0, 41.0), vec2(8.6, 5.6), density * smoothstep(0.38, 0.75, patches), false);
	}
	if (camp_microclimate.z > 0.04) {
		base = mix(base, base * vec3(1.06, 0.95, 0.78) + vec3(0.04, 0.028, 0.012), clamp(camp_microclimate.z, 0.0, 1.0) * (0.28 + 0.22 * (1.0 - grass)));
	}
	float puddle = 0.0;
	float rain = camp_rain_rate(t);
	float water = clamp(camp_wetness + camp_ice.x, 0.0, 1.0);
	if (water > 0.0) {
		// Higher edges emerge first; water lingers in the same low spots as the path dries.
		float basin = camp_noise(terrain * vec2(0.06, 0.24));
		float edge = mix(0.94, 0.35, water);
		puddle = smoothstep(edge, edge + 0.14, basin) * smoothstep(0.0, 0.24, water);
		base *= mix(vec3(1.0), vec3(0.70, 0.77, 0.81), camp_wetness);
		base = mix(base, vec3(0.49, 0.58, 0.61) + grain * 0.03, puddle * (0.84 - 0.40 * grass));
		float frozen = camp_ice.x / water;
		float seam = 1.0 - smoothstep(0.01, 0.05, abs(camp_noise(terrain * vec2(0.15, 0.33)) - 0.5));
		base = mix(base, vec3(0.65, 0.80, 0.85) + grain * 0.035 + seam * 0.12, frozen * puddle * 0.92);
	}
	float ground_frost = max(camp_frost, camp_microclimate.w);
	if (ground_frost > 0.02) {
		float f_spark = camp_hash(floor(terrain * 0.8));
		float f_mask = (grass * 0.65 + (1.0 - grass) * 0.36) * (0.45 + 0.55 * camp_noise(terrain * vec2(0.11, 0.20)));
		vec3 rime_col = vec3(0.84, 0.93, 0.98) + step(0.93, f_spark) * 0.16;
		base = mix(base, rime_col, clamp(f_mask, 0.0, 1.0) * clamp(ground_frost, 0.0, 1.0) * (0.52 + 0.16 * clamp(camp_microclimate.w, 0.0, 1.0)));
	}
	float depth = mix(camp_climate.x > 2.5 ? 0.12 : 0.0, 1.0, camp_snow_depth.y);
	float snow_cover = 0.0;
	if (depth > 0.0) {
		float bank = camp_noise(terrain * vec2(0.056, 0.16));
		float track = abs(UV.y - (0.54 + 0.18 * sin(terrain.x * 0.026)));
		float drift = bank * 0.68 + grass * 0.19 + track * (1.0 - grass) * 0.52 + grain * 0.055;
		float edge = mix(0.90, 0.14, depth);
		float cover = smoothstep(edge, edge + 0.13, drift) * smoothstep(0.0, 0.22, depth);
		snow_cover = cover * (0.72 + 0.26 * depth);
		vec3 crust = mix(vec3(0.69, 0.77, 0.81), vec3(0.95, 0.96, 0.94), smoothstep(0.14, 0.75, drift + depth * 0.18));
		crust = mix(crust, crust * vec3(0.85, 0.95, 1.04) + step(0.46, grain) * 0.12, camp_ice.y);
		base = mix(base, crust + grain * 0.036, snow_cover);
	}
	vec3 albedo = base;
	base = camp_surface_light(base, scene_uv, t, 0.5);
	// Broad warm pools and cool, soft cloud shadows belong to the same field
	// as the roofs and canopy, rather than repeating at each small ground strip.
	base += vec3(0.06, 0.043, 0.015) * camp_sunbeams(scene_uv, t) * lighting_strength;
	vec3 spill_rgb = camp_ground_spill_rgb(camp_position);
	base += spill_rgb * vec3(0.58, 0.44, 0.30) * (0.30 + 0.70 * albedo);
	// Warm rippling streetlamp, doorway, afterglow & aurora reflections in rain puddles!
	if (puddle > 0.04 && (spill_rgb.r > 0.01 || camp_lightning_flash() > 0.05 || camp_phenomena_ext.x > 0.08 || camp_phenomena_ext.w > 0.08)) {
		float ripple = 0.72 + 0.28 * sin(terrain.y * 1.9 + t * 3.8 + sin(terrain.x * 0.4) * 2.0);
		vec3 refl = spill_rgb * vec3(0.95, 0.72, 0.36) * ripple * puddle * (1.0 - 0.5 * grass) * 0.68;
		refl += vec3(0.35, 0.44, 0.62) * camp_lightning_flash() * puddle * 0.55;
		refl += vec3(0.46, 0.22, 0.12) * clamp(camp_phenomena_ext.x, 0.0, 1.0) * ripple * puddle * (1.0 - 0.55 * grass) * 0.52;
		refl += vec3(0.12, 0.46, 0.36) * clamp(camp_phenomena_ext.w, 0.0, 1.0) * camp_daylight.x * ripple * puddle * (1.0 - 0.55 * grass) * 0.48;
		base += refl;
	}
	// Crisp pixel-grid snow crystal sparkle catching warm lamplight & moonlight!
	if (snow_cover > 0.25) {
		float sparkle_cell = hash(floor(camp_position * 0.5) + vec2(floor(t * 1.8) * 0.0, 13.0));
		float twinkle = 0.55 + 0.45 * sin(t * 2.4 + sparkle_cell * 24.0);
		float glint = step(0.955, sparkle_cell) * twinkle * snow_cover;
		float light_luma = max(spill_rgb.r, 0.18 * (1.0 - camp_daylight.x) + 0.12 * camp_daylight.x);
		base += mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.90, 0.65), clamp(spill_rgb.r * 2.2, 0.0, 1.0)) * glint * light_luma * 0.75;
	}
	if (rain > 0.0 && motion_enabled > 0.0) {
		float splash = rain_impact(camp_position, t, rain) * (0.33 + 0.58 * puddle) * (1.0 - 0.32 * grass);
		vec3 splash_col = camp_ambient(vec3(0.87, 0.92, 0.95)) + spill_rgb * vec3(0.45, 0.32, 0.16);
		base = mix(base, splash_col, splash);
	}
	if (camp_storm.y > 0.0) {
		vec3 pellet_tint = camp_precipitation.y > 0.2 ? vec3(0.96, 0.98, 1.0) : vec3(0.84, 0.93, 0.99);
		base = mix(base, camp_ambient(pellet_tint), hail_on_ground(camp_position, t) * camp_storm.y);
	}
	COLOR = vec4(base, COLOR.a);
}
