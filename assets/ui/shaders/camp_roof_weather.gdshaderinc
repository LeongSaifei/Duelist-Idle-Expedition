// R is the painted roof face. G is the signed distance to the eave in sprite/tile pixels.
// B (procedural only) marks the eave underside zone for winter icicles.
uniform sampler2D roof_atlas : filter_nearest, repeat_disable;
uniform int roof_tile = -1;
uniform sampler2D roof_mask : filter_nearest, repeat_disable, hint_default_black;
uniform bool use_procedural_roof = false;
global uniform float camp_roof_drip;

vec3 camp_roof_mask_sample(vec2 uv) {
	if (use_procedural_roof) {
		return texture(roof_mask, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
	}
	vec2 tile = vec2(float(roof_tile % 8), float(roof_tile / 8));
	vec2 inset = 0.5 / vec2(320.0, 240.0);
	vec2 rg = texture(roof_atlas, (tile + clamp(uv, inset, 1.0 - inset)) / vec2(8.0, 7.0)).rg;
	return vec3(rg, 0.0);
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
	bool has_seasonal_garnish = (camp_climate.x < 0.5 || (camp_climate.x > 1.5 && camp_climate.x < 2.5)) && lighting_strength > 0.01 && depth == 0.0;
	if ((!use_procedural_roof && roof_tile < 0) || (depth == 0.0 && water == 0.0 && camp_wetness == 0.0 && camp_storm.y == 0.0 && camp_roof_drip == 0.0 && camp_frost <= 0.01 && !has_seasonal_garnish)) {
		return vec4(albedo, 0.0);
	}
	vec3 mask = camp_roof_mask_sample(uv);
	float mask_h = use_procedural_roof ? max(float(textureSize(roof_mask, 0).y), 1.0) : 240.0;
	float edge = (mask.g * 255.0 - 128.0) * art_height / mask_h;
	// Subtle spring sakura petals & autumn fallen leaves resting on roof slopes (only when lit/in-scene).
	if (has_seasonal_garnish && mask.r > 0.5) {
		vec2 cell = floor(p * vec2(0.55, 0.65));
		float seed = camp_hash(cell + vec2(19.0, 7.0));
		if (camp_climate.x < 0.5) {
			float petal = step(0.935, seed) * smoothstep(-6.0, -0.5, edge);
			vec3 sakura = mix(vec3(0.95, 0.72, 0.76), vec3(1.0, 0.89, 0.90), camp_hash(cell + 3.0));
			albedo = mix(albedo, sakura, petal * 0.72 * lighting_strength);
		} else if (camp_climate.x > 1.5 && camp_climate.x < 2.5) {
			float leaf = step(0.915, seed) * smoothstep(-8.0, -0.5, edge);
			vec3 autumn = mix(vec3(0.84, 0.42, 0.16), vec3(0.94, 0.69, 0.25), camp_hash(cell + 11.0));
			albedo = mix(albedo, autumn, leaf * 0.78 * lighting_strength);
		}
	}
	if (depth > 0.0) {
		float grain = camp_hash(floor(p * 0.85));
		float drift = camp_noise(floor(p) * vec2(0.13, 0.25));
		float luma = dot(albedo, vec3(0.30, 0.57, 0.13));
		// The same sheltered pockets collect the first dusting and melt last.
		float pocket = drift * 0.70 + luma * 0.32 + grain * 0.08;
		float threshold = mix(0.90, 0.04, depth);
		float cover = smoothstep(threshold, threshold + 0.13, pocket);
		float lip = smoothstep(-2.0, -0.1, edge);
		vec3 snow = mix(vec3(0.93, 0.95, 0.96), vec3(0.63, 0.73, 0.81), lip * 0.82);
		snow *= 0.77 + 0.33 * luma + grain * 0.08;
		snow = mix(snow, snow * vec3(0.83, 0.94, 1.05) + step(0.94, grain) * 0.14, camp_ice.y);
		albedo = mix(albedo, snow, mask.r * cover * smoothstep(0.0, 0.24, depth) * (0.68 + 0.28 * depth));
	}
	// Crystalline silver-blue hoarfrost rime along roof tiles & eaves during 寒霜 / freezing clear nights!
	if (camp_frost > 0.02 && mask.r > 0.5) {
		float f_grain = camp_hash(floor(p * 0.9));
		float f_rim = smoothstep(-5.5, -0.3, edge) * 0.72 + step(0.76, f_grain) * 0.35;
		vec3 rime = vec3(0.84, 0.93, 0.98) + step(0.95, f_grain) * 0.14;
		albedo = mix(albedo, rime, clamp(f_rim, 0.0, 1.0) * clamp(camp_frost, 0.0, 1.0) * 0.58);
	}
	float runoff = 0.0;
	// Wet roof darkening & sky sheen (persists while wet even after rain pauses).
	float wet_surface = max(min(max(water, camp_storm.y), 1.0), camp_wetness * 0.85);
	if (wet_surface > 0.01 && mask.r > 0.5) {
		albedo *= mix(vec3(1.0), vec3(0.75, 0.84, 0.92), wet_surface * 0.75);
		float sheen = smoothstep(-5.0, -0.5, edge) * (0.5 + 0.5 * camp_hash(floor(p * 0.5)));
		albedo += vec3(0.11, 0.14, 0.18) * sheen * wet_surface * (1.0 - 0.55 * camp_daylight.x);
	}
	if (water > 0.0 || camp_storm.y > 0.0) {
		// Separate contact flashes run along different tiles of the eave.
		float spacing = 6.0;
		float slot = floor(p.x / spacing);
		float seed = camp_hash(vec2(slot, float(max(roof_tile, 1))));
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
		float seed = camp_hash(vec2(slot + 17.0, float(max(roof_tile, 1))));
		float x = mod(p.x, 12.0) - (2.0 + 8.0 * seed);
		float flow = smoothstep(0.0, 0.22, camp_roof_drip - 0.68 * seed);
		float phase = fract(t * (0.37 + seed * 0.22) + seed * 8.0);
		runoff = max(runoff, eave_drop(x, edge, phase, 0.72) * flow);
	}
	runoff *= (1.0 - step(0.998, mask.g)) * 0.79 * motion;
	// Crisp pixel-art winter icicles hanging from procedural roof eaves in frost/snow.
	if (use_procedural_roof && mask.b > 0.5 && camp_climate.x > 2.5 && (camp_snow_depth.x > 0.14 || camp_ice.y > 0.12)) {
		float ic_slot = floor(p.x / 4.0);
		float ic_seed = camp_hash(vec2(ic_slot, 131.0));
		float ic_len = (1.4 + ic_seed * 2.6) * clamp(max(camp_snow_depth.x, camp_ice.y), 0.25, 1.0);
		float local_x = abs(mod(p.x, 4.0) - 2.0);
		float taper = 1.0 - clamp(edge / max(ic_len, 0.5), 0.0, 1.0);
		float icicle = step(0.42, ic_seed) * step(0.05, edge) * step(edge, ic_len) * step(local_x, 0.85 * taper + 0.15);
		runoff = max(runoff, icicle * 0.82);
	}
	return vec4(albedo, runoff);
}
