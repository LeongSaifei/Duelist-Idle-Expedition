// R is the painted roof face. G is the signed distance to the eave in tile pixels.
uniform sampler2D roof_atlas : filter_nearest, repeat_disable;
uniform int roof_tile = -1;
global uniform float camp_roof_drip;

vec2 camp_roof_mask(vec2 uv) {
	vec2 tile = vec2(float(roof_tile % 8), float(roof_tile / 8));
	vec2 inset = 0.5 / vec2(320.0, 240.0);
	return texture(roof_atlas, (tile + clamp(uv, inset, 1.0 - inset)) / vec2(8.0, 7.0)).rg;
}

// A bead gathers under the eave before falling across the wall or transparent overhang.
float eave_drop(float x, float edge, float phase, float release) {
	float bead = smoothstep(0.14, release, phase);
	float fall = max(phase - release, 0.0) / (1.0 - release);
	float drop_y = 0.4 + fall * fall * 11.4;
	vec2 d = vec2(x / 0.78, (edge - drop_y) / (1.0 + fall * 1.4));
	return (1.0 - smoothstep(0.35, 1.15, length(d))) * bead * (1.0 - smoothstep(0.86, 1.0, phase));
}

// The runoff layer can fall in front of a wall or across transparent space under an overhang.
vec4 camp_roof_weather(vec3 albedo, vec2 uv, vec2 p, float art_height, float t, float motion) {
	float water = camp_rain_rate(t * motion);
	float depth = mix(camp_climate.x > 2.5 ? 0.09 : 0.0, 1.0, camp_snow_depth.x);
	if (roof_tile < 0 || (depth == 0.0 && water == 0.0 && camp_storm.y == 0.0 && camp_roof_drip == 0.0)) { return vec4(albedo, 0.0); }
	vec2 mask = camp_roof_mask(uv);
	float edge = (mask.g * 255.0 - 128.0) * art_height / 240.0;
	if (depth > 0.0) {
		float grain = camp_hash(floor(p * 0.85));
		float drift = camp_noise(floor(p) * vec2(0.13, 0.25));
		float luma = dot(albedo, vec3(0.30, 0.57, 0.13));
		// The same sheltered pockets collect the first dusting and melt last.
		float pocket = drift * 0.70 + luma * 0.32 + grain * 0.08;
		float threshold = mix(0.90, 0.04, depth);
		float cover = smoothstep(threshold, threshold + 0.13, pocket);
		float lip = smoothstep(-2.0, -0.1, edge);
		vec3 snow = mix(vec3(0.93, 0.95, 0.95), vec3(0.63, 0.73, 0.79), lip * 0.82);
		snow *= 0.77 + 0.33 * luma + grain * 0.08;
		snow = mix(snow, snow * vec3(0.83, 0.94, 1.05) + step(0.94, grain) * 0.12, camp_ice.y);
		albedo = mix(albedo, snow, mask.r * cover * smoothstep(0.0, 0.24, depth) * (0.65 + 0.30 * depth));
	}
	float runoff = 0.0;
	if (water > 0.0 || camp_storm.y > 0.0) {
		albedo *= mix(vec3(1.0), vec3(0.76, 0.85, 0.92), mask.r * 0.8 * min(max(water, camp_storm.y), 1.0));
		// Separate contact flashes run along different tiles of the eave.
		float spacing = 6.0;
		float slot = floor(p.x / spacing);
		float seed = camp_hash(vec2(slot, float(roof_tile)));
		float x = mod(p.x, spacing) - spacing * (0.16 + seed * 0.68);
		float phase = fract(t * (0.9 + seed * 0.75) + seed * 7.0);
		float impact = smoothstep(0.0, 0.14, max(water * 0.65, camp_storm.y) - camp_hash(vec2(slot, 71.0)));
		float burst = smoothstep(0.0, 0.10, phase) * (1.0 - smoothstep(0.14, 0.39, phase));
		vec2 spray = vec2(abs(x) - phase * 6.5, edge + 0.6 + sin(min(phase * 3.0, 1.0) * 3.14) * 1.7);
		float glint = 1.0 - smoothstep(0.35, 1.15, length(spray));
		albedo += vec3(0.47, 0.59, 0.64) * glint * burst * motion * mask.r * impact;
		if (camp_storm.y > 0.0) {
			vec2 pellet = vec2(x - (phase - 0.5) * 2.8, edge + sin(phase * 3.14159) * 3.5 + 0.5);
			float ice = (1.0 - smoothstep(0.5, 1.4, length(pellet))) * mask.r * motion;
			albedo = mix(albedo, vec3(0.83, 0.91, 0.98), ice * camp_storm.y);
		}
		runoff = eave_drop(x, edge, phase, 0.42) * step(0.32, seed) * impact * min(water, 1.0);
	}
	if (camp_roof_drip > 0.0 && motion > 0.0) {
		float slot = floor(p.x / 12.0);
		float seed = camp_hash(vec2(slot + 17.0, float(roof_tile)));
		float x = mod(p.x, 12.0) - (2.0 + 8.0 * seed);
		float flow = smoothstep(0.0, 0.22, camp_roof_drip - 0.68 * seed);
		float phase = fract(t * (0.37 + seed * 0.22) + seed * 8.0);
		runoff = max(runoff, eave_drop(x, edge, phase, 0.72) * flow);
	}
	runoff *= (1.0 - step(0.998, mask.g)) * 0.79 * motion;
	return vec4(albedo, runoff);
}
