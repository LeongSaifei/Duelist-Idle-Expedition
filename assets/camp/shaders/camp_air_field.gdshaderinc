// One small precipitation cell in logical camp pixels keeps drops crisp at every window size.
float precipitation(vec2 p, float t, float strength, bool snow, bool hail) {
	vec2 spacing = snow ? vec2(24.0, 18.0) : vec2(19.0, 22.0);
	spacing *= 0.78;
	float slope = -camp_wind * (1.4 + 0.12 * sin(t * 1.9));
	if (snow) {
		p.x += sin(p.y * 0.035 + t * 0.7) * 2.0;
		slope = -camp_wind * 2.4;
	}
	p.x += slope * p.y;
	float speed = snow ? 14.0 : (hail ? 105.0 : 86.0);
	p -= vec2(0.0, t * speed);
	vec2 cell = floor(p / spacing);
	// Reveal individual trajectories as the rain builds. Their positions stay stable.
	float density = clamp(strength * 0.53, 0.0, 1.1);
	float visible_drop = smoothstep(0.0, 0.10, density - camp_hash(cell + 61.0));
	vec2 center = 0.18 + vec2(camp_hash(cell), camp_hash(cell + 31.0)) * 0.64;
	vec2 delta = (fract(p / spacing) - center) * spacing;
	if (hail) {
		float edge = abs(delta.x) + abs(delta.y) * 0.85;
		return visible_drop * (1.0 - smoothstep(1.0, 2.1, edge)) * (delta.y < 0.0 ? 1.0 : 0.68);
	}
	delta /= snow ? vec2(0.95 + strength * 0.23) : vec2(0.63 + strength * 0.08, 3.0 + strength);
	return visible_drop * (1.0 - smoothstep(0.3, 1.4, length(delta))) * (0.45 + 0.55 * camp_hash(cell + 7.0));
}
float falling_layer(vec2 p, float t, float strength, bool snow) {
	if (strength <= 0.0) { return 0.0; }
	float drops = precipitation(p, t, strength, snow, false);
	if (strength > 1.4) {
		float distant = precipitation(p * 1.52 + vec2(39.0, 16.0), t * 0.81, strength, snow, false);
		drops = max(drops, distant * min(0.66, (strength - 1.4) * 0.7));
	}
	return drops;
}
vec4 camp_air_at(vec2 uv, vec2 field_size, float motion, float layer_opacity) {
	float t = TIME * motion;
	float low_sun = 1.0 - smoothstep(0.06, 0.56, max(camp_celestial.y, 0.0));
	vec3 light_color = mix(vec3(1.0, 0.90, 0.68), vec3(1.0, 0.72, 0.40), low_sun * 0.8);
	vec2 scene_uv = uv * field_size / vec2(1206.0, 124.0);
	float rays = camp_sunbeams(scene_uv, t) * lighting_strength * (0.28 + 0.10 * low_sun) * (1.0 - uv.y * 0.52);
	float alpha = rays;
	float mist_base = clamp(camp_climate.w, 0.0, 1.0);
	float dense_fog = clamp(camp_climate.w - 1.0, 0.0, 1.0);
	float mist = mist_base * (0.08 + 0.29 * exp(-12.25 * (uv.y - 0.68) * (uv.y - 0.68)))
		* (0.7 + 0.3 * camp_noise(scene_uv * vec2(6.0, 2.0) - vec2(t * 0.025, 0.0)));
	if (dense_fog > 0.01) {
		float bank_hi = camp_noise(scene_uv * vec2(3.8, 1.8) - vec2(t * 0.016, 0.0));
		float bank_lo = camp_noise(scene_uv * vec2(7.2, 2.6) + vec2(t * 0.022, 0.0));
		float veil = (0.24 + 0.34 * smoothstep(0.22, 0.95, uv.y)) * (0.62 + 0.38 * mix(bank_hi, bank_lo, uv.y));
		mist += dense_fog * veil * 0.68;
	}
	vec2 p = uv * field_size;
	float drops = 0.52 * falling_layer(p, t, camp_rain_rate(t), false);
	float flakes = 0.85 * falling_layer(p + vec2(11.0, 23.0), t, camp_precipitation.y, true);
	float ice = 0.0;
	if (camp_storm.y > 0.0) {
		ice = 0.85 * precipitation(p + vec2(17.0, 9.0), t, camp_storm.y * 1.5, false, true);
	}
	// Sparkling hoarfrost / rime diamond-dust ice motes drifting gently in freezing clear air!
	float frost_glint = 0.0;
	float frost_air = max(camp_frost, camp_microclimate.w);
	if (frost_air > 0.05) {
		vec2 f_cell = floor((p + vec2(sin(t * 0.5 + p.y * 0.04) * 4.0, -t * 4.5)) / vec2(16.0, 14.0));
		float f_seed = camp_hash(f_cell + vec2(91.0, 17.0));
		float twk = 0.5 + 0.5 * sin(t * (2.6 + f_seed * 3.0) + f_seed * 19.0);
		vec2 f_delta = fract((p + vec2(sin(t * 0.5 + p.y * 0.04) * 4.0, -t * 4.5)) / vec2(16.0, 14.0)) - vec2(0.5);
		frost_glint = step(0.84, f_seed) * (1.0 - smoothstep(0.06, 0.14, length(f_delta))) * twk * clamp(frost_air, 0.0, 1.0) * 0.72;
	}
	// Warm drifting sandy dust motes & ochre haze during 浮尘!
	float dust_motes = 0.0;
	float dust_haze = clamp(camp_microclimate.z, 0.0, 1.0);
	float warm_mist = clamp(-camp_microclimate.z, 0.0, 1.0);
	if (dust_haze > 0.04) {
		vec2 d_p = p - vec2(camp_wind * t * 28.0, t * 2.5);
		vec2 d_cell = floor(d_p / vec2(18.0, 12.0));
		float d_seed = camp_hash(d_cell + vec2(43.0, 71.0));
		vec2 d_delta = fract(d_p / vec2(18.0, 12.0)) - vec2(0.5);
		dust_motes = step(0.76, d_seed) * (1.0 - smoothstep(0.08, 0.22, length(d_delta))) * dust_haze * 0.42;
		mist += dust_haze * (0.12 + 0.18 * smoothstep(0.25, 0.95, uv.y)) * (0.72 + 0.28 * camp_noise(scene_uv * vec2(5.5, 2.2) - vec2(camp_wind * t * 0.06, 0.0)));
	}
	// Blizzard wind-whipped snow-drift veil (暴风雪) when heavy snow meets strong gale!
	if (camp_precipitation.y > 1.8 && abs(camp_wind) > 0.55) {
		float bliz = smoothstep(1.8, 2.5, camp_precipitation.y) * smoothstep(0.55, 0.85, abs(camp_wind));
		float drift_wisp = camp_noise(scene_uv * vec2(8.5, 3.2) - vec2(camp_wind * t * 0.16, t * 0.04));
		mist += bliz * (0.16 + 0.22 * smoothstep(0.28, 0.96, uv.y)) * (0.6 + 0.4 * drift_wisp);
	}
	// Post-rain sunlit evaporation mist wisps gently lifting from wet ground after rain clears!
	float steam = 0.0;
	if (camp_wetness > 0.20 && camp_precipitation.x < 0.16 && camp_daylight.x < 0.46 && camp_climate.y < 0.65) {
		float evap = smoothstep(0.20, 0.58, camp_wetness) * (1.0 - smoothstep(0.22, 0.46, camp_daylight.x)) * (1.0 - camp_climate.y * 0.8);
		float s_band = smoothstep(0.56, 0.96, uv.y) * (1.0 - smoothstep(0.95, 1.0, uv.y));
		float wisp = camp_noise(scene_uv * vec2(10.0, 4.0) + vec2(-camp_wind * t * 0.03, t * 0.05));
		steam = evap * s_band * smoothstep(0.42, 0.78, wisp) * 0.22;
	}
	// Subtle summer heat-haze golden shimmer near the ground in 酷暑!
	float shimmer = 0.0;
	if (camp_microclimate.y > 0.15 && camp_daylight.x < 0.42) {
		float h_band = smoothstep(0.58, 0.96, uv.y);
		float wave = 0.5 + 0.5 * sin(p.y * 0.55 - t * 4.2 + sin(p.x * 0.18 + t * 1.4) * 2.0);
		shimmer = clamp(camp_microclimate.y, 0.0, 1.0) * h_band * wave * 0.085;
	}
	vec3 mist_color = mix(vec3(0.84, 0.86, 0.84), vec3(0.32, 0.38, 0.45), camp_daylight.x);
	if (dust_haze > 0.04) {
		vec3 dust_col = mix(vec3(0.85, 0.74, 0.54), vec3(0.36, 0.30, 0.24), camp_daylight.x);
		mist_color = mix(mist_color, dust_col, dust_haze * 0.82);
	}
	if (warm_mist > 0.04) {
		vec3 wm_col = mix(vec3(0.98, 0.89, 0.80), vec3(0.34, 0.36, 0.46), camp_daylight.x);
		mist_color = mix(mist_color, wm_col, warm_mist * 0.85);
	}
	float sunshower_mix = (1.0 - camp_daylight.x) * (1.0 - smoothstep(0.30, 0.65, camp_climate.y)) * smoothstep(0.02, 0.25, camp_precipitation.x);
	vec3 rain_col = mix(vec3(0.65, 0.76, 0.83), vec3(0.98, 0.90, 0.68), sunshower_mix * 0.75);
	// Freezing rain (冻雨) streaks gleam with crisp icy pale-cyan clarity!
	rain_col = mix(rain_col, vec3(0.84, 0.94, 1.0), clamp(camp_microclimate.w, 0.0, 1.0) * 0.78);
	// Graupel (霰雪) pellets are pearl-white when paired with snow, vs cool cyan ice for summer hail!
	vec3 pellet_col = camp_precipitation.y > 0.2 ? vec3(0.96, 0.98, 1.0) : vec3(0.78, 0.91, 0.99);
	vec3 water_color = rain_col * drops + vec3(0.91, 0.93, 0.92) * flakes + vec3(0.86, 0.96, 1.0) * frost_glint + vec3(0.88, 0.76, 0.52) * dust_motes + vec3(0.94, 0.95, 0.93) * steam + vec3(1.0, 0.92, 0.72) * shimmer;
	float coverage = alpha + mist + drops + flakes + ice + frost_glint + dust_motes + steam + shimmer;
	return vec4((light_color * alpha + mist_color * mist + water_color + pellet_col * ice) / max(coverage, 0.0001), min(coverage, 0.88) * layer_opacity);
}
