float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), f.x), f.y);
}
// Two connected, piecewise-linear paths light up inside the cloud bank.
float bolt_x(float y, float seed) {
	float rung = y / 8.0;
	float jag = mix(hash(vec2(floor(rung), seed)), hash(vec2(floor(rung) + 1.0, seed)), fract(rung));
	return y * 0.22 + (jag - 0.5) * 14.0;
}
float cloud_bank(vec2 uv, float drift) {
	return noise(uv * vec2(9.0, 3.3) + vec2(-drift * 0.012, 0.0)) * 0.7
		+ noise(uv * vec2(21.0, 6.0) + vec2(-drift * 0.018, 0.0)) * 0.3;
}
vec4 camp_sky_at(vec2 uv, vec2 field_size, float motion, bool framed, vec2 screen_px) {
	float t = TIME * motion;
	vec3 sky = mix(vec3(0.74, 0.84, 0.82), vec3(0.94, 0.91, 0.80), smoothstep(0.0, 1.0, uv.y));
	vec3 zenith = camp_climate.x < 0.5 ? vec3(0.71, 0.85, 0.84) :
		(camp_climate.x < 1.5 ? vec3(0.47, 0.74, 0.85) :
		(camp_climate.x < 2.5 ? vec3(0.82, 0.79, 0.67) : vec3(0.65, 0.75, 0.85)));
	sky = mix(zenith, sky, smoothstep(0.0, 0.92, uv.y));
	vec2 cloud_uv = uv * vec2(field_size.x / 1206.0, field_size.y / 124.0);
	float cloud = cloud_bank(cloud_uv, t);
	if (abs(camp_wind) > 0.0) {
		cloud = mix(cloud, cloud_bank(cloud_uv, sign(camp_wind) * t * 7.0), abs(camp_wind));
	}
	sky = mix(sky, vec3(1.0, 0.97, 0.88), smoothstep(0.48, 0.76, cloud) * 0.64);
	// Towering summer cumulonimbus anvil clouds (入道云) on scorching 酷暑 / Dog Days afternoons!
	float heat_haze = clamp(camp_microclimate.y, 0.0, 1.0) * (1.0 - smoothstep(0.32, 0.62, camp_daylight.x));
	if (heat_haze > 0.04) {
		vec2 anvil_p = vec2((uv.x - 0.74) * 3.4, (uv.y - 0.56) * 2.1);
		float tower = exp(-pow(anvil_p.x * 1.45, 2.0)) * smoothstep(0.95, 0.18, uv.y) * smoothstep(0.06, 0.34, uv.y);
		float puffs = noise(vec2(uv.x * 14.0 - t * 0.008, uv.y * 10.0)) * 0.55 + noise(vec2(uv.x * 26.0, uv.y * 18.0)) * 0.45;
		float cumulonimbus = smoothstep(0.30, 0.66, tower * (0.65 + 0.55 * puffs));
		vec3 anvil_col = mix(vec3(0.82, 0.86, 0.90), vec3(1.0, 0.98, 0.93), smoothstep(0.75, 0.20, uv.y));
		sky = mix(sky, anvil_col, cumulonimbus * heat_haze * 0.76);
	}
	float sun_alt = camp_celestial.y;
	vec2 sun_uv = vec2(clamp(camp_celestial.x, 0.05, 0.95), clamp(0.86 - max(sun_alt, -0.10) * 0.74, 0.08, 0.94));
	float low_sun = 1.0 - smoothstep(0.06, 0.56, max(sun_alt, 0.0));
	float sun_above = smoothstep(-0.06, 0.06, sun_alt);
	float light = exp(-dot((uv - sun_uv) * vec2(2.2, 0.95), (uv - sun_uv) * vec2(2.2, 0.95)) * 3.2) * sun_above;
	sky += mix(vec3(0.08, 0.06, 0.02), vec3(0.14, 0.075, 0.025), low_sun) * light * (1.0 - camp_climate.y * 0.75);
	vec3 beam_tint = mix(vec3(0.050, 0.038, 0.016), vec3(0.085, 0.050, 0.018), low_sun);
	sky += beam_tint * camp_sunbeams(uv, t) * lighting_strength;
	vec3 night = mix(vec3(0.068, 0.104, 0.198), vec3(0.215, 0.305, 0.405), uv.y);
	night += vec3(0.042, 0.052, 0.068) * smoothstep(0.52, 0.78, cloud);
	sky = mix(sky, night, camp_daylight.x);
	// Luminous ukiyo-e twilight centered on the true rising/setting sun azimuth!
	vec3 sunset_top = vec3(0.27, 0.31, 0.44);
	vec3 sunset_mid = vec3(0.64, 0.45, 0.46);
	vec3 sunset_bot = vec3(0.95, 0.65, 0.39);
	vec3 sunset = uv.y < 0.48
		? mix(sunset_top, sunset_mid, smoothstep(0.0, 0.48, uv.y))
		: mix(sunset_mid, sunset_bot, smoothstep(0.48, 1.0, uv.y));
	vec2 sun_offset = (uv - vec2(sun_uv.x, 0.62)) * vec2(2.8, 1.15);
	sunset += vec3(0.28, 0.14, 0.045) * exp(-dot(sun_offset, sun_offset) * 6.0);
	sky = mix(sky, sunset + (cloud - 0.5) * 0.085, camp_daylight.y * 0.86);
	// Fiery dawn/dusk afterglow clouds (火烧云 / 朝霞晚霞) igniting cloud undersides in crimson-gold!
	float afterglow = clamp(camp_phenomena_ext.x, 0.0, 1.0);
	if (afterglow > 0.02) {
		float blaze_band = smoothstep(0.08, 0.62, uv.y) * (1.0 - smoothstep(0.82, 1.0, uv.y));
		float cloud_fire = smoothstep(0.34, 0.74, cloud) * (0.55 + 0.45 * blaze_band);
		vec3 blaze_col = mix(vec3(0.86, 0.30, 0.24), vec3(1.0, 0.68, 0.32), smoothstep(0.18, 0.78, uv.y));
		sky = mix(sky, blaze_col, clamp(cloud_fire * afterglow * 0.62 + blaze_band * afterglow * 0.24, 0.0, 0.78));
	}
	vec2 sky_pixel = floor(uv * field_size);
	// Stepped pixel daytime Sun disc & warm corona moving along true astronomical (sun_x, sun_alt).
	float dust_haze = clamp(camp_microclimate.z, 0.0, 1.0);
	float warm_mist = clamp(-camp_microclimate.z, 0.0, 1.0);
	float sultry = clamp(-camp_microclimate.y, 0.0, 1.0);
	float rare_kind = camp_rare_weather.x;
	float rare_int = clamp(camp_rare_weather.y, 0.0, 1.0);
	float rare_phase = clamp(camp_rare_weather.z, 0.0, 1.0);
	float rare_acc = clamp(camp_rare_weather.w, 0.0, 1.0);
	float eclipse_tot = (abs(rare_kind - 1.0) < 0.25) ? clamp(rare_phase * 0.88 + rare_int * 0.22, 0.0, 1.0) * (1.0 - camp_daylight.x * 0.85) : 0.0;
	if (eclipse_tot > 0.01) {
		// 360-degree eclipsed twilight sky: deep obsidian-indigo zenith with glowing copper-gold horizon band!
		vec3 ec_sky = mix(vec3(0.038, 0.062, 0.148), vec3(0.30, 0.21, 0.22), smoothstep(0.28, 1.0, uv.y));
		sky = mix(sky, ec_sky, eclipse_tot * 0.90);
	}
	if (abs(rare_kind - 4.0) < 0.25 && rare_int > 0.01) {
		// 花吹雪：盛春绯樱粉桃天幕与远山樱云
		vec3 sak_day = mix(vec3(0.92, 0.72, 0.80), vec3(1.0, 0.89, 0.87), smoothstep(0.0, 0.95, uv.y));
		vec3 sak_night = mix(vec3(0.18, 0.14, 0.24), vec3(0.34, 0.22, 0.29), uv.y);
		sky = mix(sky, mix(sak_day, sak_night, camp_daylight.x) + (cloud - 0.5) * 0.09, rare_int * 0.54);
	}
	float sun_disc_vis = sun_above * (1.0 - smoothstep(0.52, 0.82, camp_daylight.x)) * (1.0 - clamp(camp_climate.y * 0.85, 0.0, 0.92)) * (1.0 - clamp((camp_climate.w - 0.6) * 0.7, 0.0, 0.85));
	if (sun_disc_vis > 0.01) {
		vec2 sun_center = floor(sun_uv * field_size);
		vec2 sun_d = sky_pixel - sun_center;
		float sun_r = framed ? 6.8 : 5.2;
		float s_dist = length(sun_d);
		float s_disc = 1.0 - smoothstep(sun_r - 0.8, sun_r + 0.4, s_dist);
		float s_corona = exp(-dot(sun_d, sun_d) / (framed ? 290.0 : 190.0));
		vec3 s_col = mix(vec3(1.0, 0.96, 0.82), vec3(1.0, 0.72, 0.40), max(low_sun * 0.75, dust_haze * 0.70));
		if (eclipse_tot > 0.05) {
			// 日食黑日与灼金脉动日冕 + 贝利珠钻戒光点
			float ang = atan(sun_d.y, sun_d.x);
			float streamers = 0.68 + 0.32 * sin(ang * 4.0 + t * 0.35) * cos(ang * 2.0 - t * 0.2);
			float ec_r = sun_r * 1.15;
			float black_disc = 1.0 - smoothstep(ec_r - 0.9, ec_r + 0.35, s_dist);
			float inner_ring = exp(-pow((s_dist - ec_r * 1.06) / 1.45, 2.0));
			float outer_cor = exp(-max(s_dist - ec_r, 0.0) / (framed ? 11.0 : 8.5)) * streamers;
			vec2 bead_d = sun_d - vec2(ec_r * 0.74, -ec_r * 0.66);
			float bead = exp(-dot(bead_d, bead_d) / 5.5) * (0.45 + 0.55 * rare_acc);
			sky += (vec3(1.0, 0.82, 0.42) * inner_ring * 1.15 + vec3(0.96, 0.72, 0.42) * outer_cor * 0.52 + vec3(1.0, 0.98, 0.88) * bead * 1.15) * eclipse_tot * sun_disc_vis;
			sky = mix(sky, vec3(0.025, 0.032, 0.068), black_disc * eclipse_tot * sun_disc_vis);
		} else {
			sky += (s_col * s_corona * (0.28 + dust_haze * 0.14) + s_col * s_disc * (0.72 - dust_haze * 0.28)) * sun_disc_vis;
		}
		// 钻石尘：极寒澄空笔直耀眼的金银日柱（Sun Pillar）与双侧幻日（Sundogs）
		if (abs(rare_kind - 3.0) < 0.25 && rare_int > 0.05) {
			float pillar = exp(-pow(sun_d.x / (framed ? 3.8 : 3.0), 2.0)) * exp(-abs(sun_d.y) / (framed ? 52.0 : 38.0));
			float dog_off = framed ? 24.0 : 18.0;
			float dog_l = exp(-dot((sun_d + vec2(dog_off, 0.0)) * vec2(0.75, 1.3), (sun_d + vec2(dog_off, 0.0)) * vec2(0.75, 1.3)) / 18.0);
			float dog_r = exp(-dot((sun_d - vec2(dog_off, 0.0)) * vec2(0.75, 1.3), (sun_d - vec2(dog_off, 0.0)) * vec2(0.75, 1.3)) / 18.0);
			sky += (vec3(0.96, 0.96, 1.0) * pillar * 0.62 + vec3(0.86, 0.94, 1.0) * (dog_l + dog_r) * 0.48) * rare_int * sun_disc_vis;
		}
		// Atmospheric 22-degree ice-crystal Solar Halo (日晕 / 风圈) foreshadowing next-day rain or snow!
		float solar_halo = clamp(camp_phenomena_ext.y, 0.0, 1.0) * (1.0 - smoothstep(0.30, 0.55, camp_daylight.x));
		if (solar_halo > 0.02) {
			float hr = framed ? 24.0 : 18.0;
			float ring = exp(-pow((s_dist - hr) / 2.2, 2.0));
			vec3 ring_col = mix(vec3(1.0, 0.86, 0.68), vec3(0.76, 0.90, 1.0), smoothstep(hr - 2.0, hr + 2.0, s_dist));
			sky += ring_col * ring * solar_halo * sun_disc_vis * 0.34;
		}
	}
	// Strict astronomical lunar position (moon_x, moon_alt) with translucent daytime pale moon!
	float moon_alt = camp_celestial.w;
	float moon_above = smoothstep(-0.04, 0.06, moon_alt);
	vec2 moon_uv = vec2(clamp(camp_celestial.z, 0.06, 0.94), clamp(0.84 - max(moon_alt, 0.0) * 0.68, 0.10, 0.86));
	vec2 moon_center = floor(moon_uv * field_size);
	vec2 moon = sky_pixel - moon_center;
	float moon_r = framed ? 8.2 : 6.0;
	float moon_dist = length(moon);
	float moon_disc = 1.0 - smoothstep(moon_r - 0.9, moon_r + 0.3, moon_dist);
	float moon_lum = clamp(camp_moon.y, 0.0, 1.0);
	float moon_angle = camp_moon.x * 6.28318530718;
	vec2 m_uv = moon / max(moon_r, 1.0);
	float m_z = sqrt(max(0.0, 1.0 - dot(m_uv, m_uv)));
	float terminator = m_uv.x * sin(moon_angle) - m_z * cos(moon_angle);
	float lit_mask = smoothstep(-0.06, 0.10, terminator) * moon_disc;
	float maria = noise(m_uv * 3.4 + vec2(1.7, 2.3)) * 0.14;
	float blood = clamp(camp_phenomena.z, 0.0, 1.0);
	vec3 moon_lit_col = mix(vec3(0.84, 0.82, 0.68), vec3(0.90, 0.34, 0.22), blood) * (1.0 - maria * (1.0 + blood * 0.45));
	// Faint slate-blue earthshine on unlit hemisphere so New Moon & thin crescents remain subtly tangible.
	vec3 moon_dark_col = mix(vec3(0.065, 0.095, 0.145), vec3(0.16, 0.06, 0.06), blood) * (1.0 - smoothstep(0.0, 0.5, lit_mask));
	float halo = exp(-dot(moon, moon) / (framed ? 320.0 : 210.0)) * mix(0.14, 1.18, moon_lum);
	vec3 halo_col = mix(vec3(0.14, 0.18, 0.21), vec3(0.32, 0.11, 0.08), blood);
	float stars = step(0.9983, hash(sky_pixel)) * (1.0 - smoothstep(0.2, 0.78, uv.y)) * (1.0 - moon_disc * moon_above);
	float star_boost = mix(1.36, 0.80, moon_lum * moon_above);
	float night_vis = smoothstep(0.52, 0.94, camp_daylight.x);
	sky += night_vis * (
		moon_above * (halo_col * halo + moon_lit_col * lit_mask + moon_dark_col * moon_disc)
		+ vec3(0.53, 0.56, 0.60) * stars * star_boost * (1.0 - cloud * 0.75)
	);
	// 日食白昼现星！
	if (eclipse_tot > 0.15) {
		sky += vec3(0.72, 0.78, 0.92) * stars * eclipse_tot * (1.0 - night_vis) * 1.15;
	}
	// Atmospheric Lunar Halo (月晕 / 风圈) around bright moon before next-day rain or snow!
	float lunar_halo = clamp(camp_phenomena_ext.y, 0.0, 1.0) * night_vis * moon_above * smoothstep(0.30, 0.65, moon_lum);
	if (lunar_halo > 0.02) {
		float mhr = framed ? 26.0 : 19.0;
		float mring = exp(-pow((moon_dist - mhr) / 2.2, 2.0));
		vec3 mring_col = mix(vec3(0.84, 0.88, 0.96), vec3(0.68, 0.84, 0.98), smoothstep(mhr - 2.0, mhr + 2.0, moon_dist));
		sky += mring_col * mring * lunar_halo * 0.36;
	}
	// Ultra-rare deep-winter emerald-violet Aurora curtain (寒夜极光) undulating across upper night sky!
	float aurora_str = clamp(camp_phenomena_ext.w, 0.0, 1.0) * night_vis * (1.0 - clamp(camp_climate.y * 0.85, 0.0, 0.92));
	if (aurora_str > 0.02) {
		float wave_a = sin(uv.x * 7.2 + t * 0.24) * 0.08 + sin(uv.x * 15.5 - t * 0.36) * 0.035;
		float wave_b = sin(uv.x * 5.0 - t * 0.18 + 2.1) * 0.07;
		float curtain_a = exp(-pow((uv.y - (0.30 + wave_a)) / 0.15, 2.0)) * (0.55 + 0.45 * sin(uv.x * 26.0 + t * 0.55));
		float curtain_b = exp(-pow((uv.y - (0.20 + wave_b)) / 0.12, 2.0)) * (0.50 + 0.50 * sin(uv.x * 19.0 - t * 0.42 + 1.4));
		float v_fade = smoothstep(0.02, 0.16, uv.y) * (1.0 - smoothstep(0.48, 0.78, uv.y));
		vec3 aur_col_a = mix(vec3(0.22, 0.90, 0.64), vec3(0.32, 0.72, 0.92), smoothstep(0.16, 0.44, uv.y));
		vec3 aur_col_b = mix(vec3(0.48, 0.38, 0.86), vec3(0.24, 0.86, 0.68), smoothstep(0.08, 0.32, uv.y));
		sky += (aur_col_a * curtain_a * 0.42 + aur_col_b * curtain_b * 0.28) * v_fade * aurora_str;
	}
	// Clear-sky translucent daytime pale moon when quarter/gibbous moon rides above the daytime horizon!
	float day_moon_vis = (1.0 - night_vis) * smoothstep(0.06, 0.24, moon_alt) * smoothstep(0.14, 0.42, moon_lum)
		* (1.0 - clamp(camp_climate.y * 0.85, 0.0, 1.0)) * (1.0 - clamp(camp_climate.w * 0.55, 0.0, 0.95));
	if (day_moon_vis > 0.01) {
		sky = mix(sky, vec3(0.92, 0.95, 0.98) * (1.0 - maria * 0.65), lit_mask * day_moon_vis * 0.36);
	}
	// Crisp diagonal pixel shooting meteors on clear dark New Moon nights.
	float meteor_strength = clamp(camp_phenomena.y, 0.0, 1.0) * night_vis;
	if (meteor_strength > 0.02) {
		float m_cyc = motion > 0.5 ? fract(t * 0.16) : 0.42;
		float m_idx = motion > 0.5 ? floor(t * 0.16) : 1.0;
		float m_gate = smoothstep(0.05, 0.16, m_cyc) * (1.0 - smoothstep(0.42, 0.58, m_cyc));
		vec2 m_origin = framed
			? vec2((0.14 + 0.58 * hash(vec2(m_idx, 3.1))) * field_size.x, 12.0 + 18.0 * hash(vec2(m_idx, 7.3)))
			: vec2((0.16 + 0.64 * hash(vec2(m_idx, 3.1))) * field_size.x, (10.0 + 24.0 * hash(vec2(m_idx, 7.3))) * field_size.y / 124.0);
		vec2 m_dir = normalize(vec2(1.0, 0.38));
		vec2 m_head = m_origin + m_dir * (m_cyc * 92.0);
		vec2 rel = sky_pixel - m_head;
		float along = dot(rel, -m_dir);
		float perp = abs(dot(rel, vec2(-m_dir.y, m_dir.x)));
		float trail = step(0.0, along) * (1.0 - smoothstep(0.0, 26.0, along)) * (1.0 - smoothstep(0.5, 1.7, perp));
		sky += vec3(0.92, 0.95, 1.0) * trail * m_gate * meteor_strength * 0.85;
	}
	// 两年一遇稀世奇观「流星雨」：6 道交错金银星瀑倾泻天幕！
	if (abs(rare_kind - 2.0) < 0.25 && rare_int > 0.04) {
		float ms_vis = rare_int * max(night_vis, smoothstep(0.26, 0.64, camp_daylight.x));
		vec2 ms_dir = normalize(vec2(1.0, 0.42));
		for (int mi = 0; mi < 6; mi++) {
			float mf = float(mi);
			float rate = 0.26 + mf * 0.045;
			float cyc = motion > 0.5 ? fract(t * rate + mf * 0.19) : fract(0.22 + mf * 0.16);
			float idx = motion > 0.5 ? floor(t * rate + mf * 0.19) : (mf + 3.0);
			float gate = smoothstep(0.03, 0.14, cyc) * (1.0 - smoothstep(0.52, 0.78, cyc));
			vec2 org = vec2(
				(0.05 + 0.82 * hash(vec2(idx + mf * 13.0, 5.7))) * field_size.x,
				(0.04 + 0.34 * hash(vec2(idx + mf * 17.0, 9.1))) * field_size.y
			);
			vec2 head = org + ms_dir * (cyc * (framed ? 96.0 : 126.0));
			vec2 rel = sky_pixel - head;
			float along = dot(rel, -ms_dir);
			float perp = abs(dot(rel, vec2(-ms_dir.y, ms_dir.x)));
			float len_t = (mi % 2 == 0) ? 38.0 : 24.0;
			float tr = step(0.0, along) * (1.0 - smoothstep(0.0, len_t, along)) * (1.0 - smoothstep(0.45, 1.85, perp));
			float spark = exp(-dot(rel, rel) / 4.2);
			vec3 mcol = (mi % 2 == 0) ? vec3(1.0, 0.90, 0.64) : vec3(0.84, 0.94, 1.0);
			sky += (mcol * tr * 0.95 + vec3(1.0, 0.98, 0.90) * spark * 0.85) * gate * ms_vis;
		}
	}
	// Soft ukiyo-e pastel post-shower rainbow arc arching across the open sky.
	float rainbow_strength = clamp(camp_phenomena.x, 0.0, 1.0) * (1.0 - smoothstep(0.35, 0.65, camp_daylight.x));
	if (rainbow_strength > 0.02) {
		vec2 rb_center = framed
			? vec2(field_size.x * 0.72, 118.0)
			: vec2(field_size.x * 0.68, field_size.y * 1.15);
		float rb_r = framed ? 104.0 : (field_size.y * 0.98);
		float rb_w = framed ? 16.0 : max(10.0, field_size.y * 0.14);
		float d_rb = length((sky_pixel - rb_center) * vec2(0.72, 1.0));
		float band = (d_rb - (rb_r - rb_w * 0.5)) / max(rb_w, 1.0);
		if (band >= 0.0 && band <= 1.0 && sky_pixel.y < rb_center.y - 4.0) {
			float arch_fade = smoothstep(0.0, 0.20, band) * (1.0 - smoothstep(0.80, 1.0, band));
			vec3 spec = band < 0.25 ? mix(vec3(0.92, 0.45, 0.40), vec3(0.95, 0.74, 0.42), band / 0.25) :
				(band < 0.50 ? mix(vec3(0.95, 0.74, 0.42), vec3(0.58, 0.84, 0.56), (band - 0.25) / 0.25) :
				(band < 0.75 ? mix(vec3(0.58, 0.84, 0.56), vec3(0.46, 0.72, 0.90), (band - 0.50) / 0.25) :
				mix(vec3(0.46, 0.72, 0.90), vec3(0.68, 0.54, 0.86), (band - 0.75) / 0.25)));
			sky = mix(sky, spec, arch_fade * rainbow_strength * 0.34);
		}
		// Secondary reversed-spectrum outer rainbow (双虹 / 霓) on strong sunshowers & clearings!
		float double_rb = clamp(camp_phenomena_ext.z, 0.0, 1.0) * rainbow_strength;
		if (double_rb > 0.04) {
			float rb2_r = rb_r + rb_w * 1.45;
			float rb2_w = rb_w * 1.15;
			float band2 = (d_rb - (rb2_r - rb2_w * 0.5)) / max(rb2_w, 1.0);
			if (band2 >= 0.0 && band2 <= 1.0 && sky_pixel.y < rb_center.y - 4.0) {
				float inv_b = 1.0 - band2;
				float arch2 = smoothstep(0.0, 0.22, band2) * (1.0 - smoothstep(0.78, 1.0, band2));
				vec3 spec2 = inv_b < 0.25 ? mix(vec3(0.92, 0.45, 0.40), vec3(0.95, 0.74, 0.42), inv_b / 0.25) :
					(inv_b < 0.50 ? mix(vec3(0.95, 0.74, 0.42), vec3(0.58, 0.84, 0.56), (inv_b - 0.25) / 0.25) :
					(inv_b < 0.75 ? mix(vec3(0.58, 0.84, 0.56), vec3(0.46, 0.72, 0.90), (inv_b - 0.50) / 0.25) :
					mix(vec3(0.46, 0.72, 0.90), vec3(0.68, 0.54, 0.86), (inv_b - 0.75) / 0.25)));
				sky = mix(sky, spec2, arch2 * double_rb * 0.19);
			}
		}
	}
	vec3 overcast = mix(vec3(0.58, 0.65, 0.69), vec3(0.79, 0.81, 0.79), uv.y);
	overcast = mix(overcast, vec3(0.12, 0.16, 0.23) + uv.y * 0.12, camp_daylight.x);
	sky = mix(sky, overcast + (cloud - 0.5) * 0.24, camp_climate.y);
	// 五年一遇「赤霞雷暴」：翻涌绯红与紫绛超级雷云
	if (abs(rare_kind - 5.0) < 0.25 && rare_int > 0.04) {
		vec3 crim_day = mix(vec3(0.24, 0.10, 0.18), vec3(0.74, 0.24, 0.26), smoothstep(0.22, 0.88, cloud * 0.75 + uv.y * 0.45));
		vec3 crim_night = mix(vec3(0.11, 0.05, 0.12), vec3(0.36, 0.12, 0.16), smoothstep(0.20, 0.90, cloud * 0.70 + uv.y * 0.45));
		sky = mix(sky, mix(crim_day, crim_night, camp_daylight.x), rare_int * (0.78 - rare_phase * 0.35));
	}
	// Warm sandy-ochre atmospheric dust veil (浮尘) visually distinct from cool grey fog!
	if (dust_haze > 0.02) {
		vec3 dust_day = mix(vec3(0.78, 0.69, 0.52), vec3(0.88, 0.77, 0.58), smoothstep(0.15, 0.95, uv.y));
		vec3 dust_night = mix(vec3(0.19, 0.17, 0.16), vec3(0.28, 0.24, 0.20), uv.y);
		vec3 dust_sky = mix(dust_day, dust_night, camp_daylight.x);
		sky = mix(sky, dust_sky, dust_haze * (0.34 + 0.24 * smoothstep(0.25, 1.0, uv.y)));
	}
	// Luminous golden-peach ukiyo-e sunlit valley mist (晴岚 / 春霞) bathing the lower horizon!
	if (warm_mist > 0.02) {
		vec3 wm_day = mix(vec3(0.95, 0.85, 0.76), vec3(1.0, 0.92, 0.82), smoothstep(0.35, 1.0, uv.y));
		vec3 wm_night = vec3(0.24, 0.26, 0.34);
		vec3 wm_col = mix(wm_day, wm_night, camp_daylight.x);
		sky = mix(sky, wm_col, warm_mist * smoothstep(0.24, 1.0, uv.y) * 0.44);
	}
	// Brooding copper-slate pre-storm low cloud deck (暑闷) with heavy humid suspense!
	if (sultry > 0.02) {
		vec3 sul_day = mix(vec3(0.42, 0.40, 0.44), vec3(0.66, 0.56, 0.48), smoothstep(0.20, 1.0, uv.y));
		vec3 sul_night = vec3(0.14, 0.13, 0.17);
		sky = mix(sky, mix(sul_day, sul_night, camp_daylight.x), sultry * 0.42);
	}
	float severity = max(max(camp_storm.x, camp_storm.z), max(camp_precipitation.x - 1.0, 0.0) * 0.42);
	sky *= 1.0 - severity * (0.18 + 0.17 * (1.0 - uv.y));
	if (camp_storm.z > 0.0 && camp_lightning.x >= 0.0) {
		float seed = 17.0 + camp_lightning.y * motion;
		float age = camp_lightning.x;
		float pulse = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.21, 0.95, age));
		float origin = (0.17 + 0.62 * hash(vec2(seed, 8.0))) * field_size.x;
		vec2 p = sky_pixel - vec2(origin, 1.0);
		float trunk = abs(p.x - bolt_x(p.y, seed));
		float branch_y = p.y - 26.0;
		float branch_x = bolt_x(26.0, seed) - branch_y * 0.65 + bolt_x(branch_y, seed + 2.0) - bolt_x(0.0, seed + 2.0);
		float fork = (1.0 - smoothstep(0.4, 1.4, abs(p.x - branch_x))) * step(0.0, branch_y) * (1.0 - smoothstep(18.0, 31.0, branch_y));
		float bolt = max(1.0 - smoothstep(0.6, 1.9, trunk), fork) * (1.0 - smoothstep(60.0, 88.0, p.y));
		float glow = exp(-abs(p.x) * 0.012) * (1.0 - uv.y);
		// Thundersnow (雷雪) glows crisp ice-violet-blue; Crimson Tempest (赤霞雷暴) cracks vivid scarlet-magenta; sultry heat-lightning glows warm horizon sheet!
		bool crimson_storm = abs(rare_kind - 5.0) < 0.25 && rare_int > 0.1;
		vec3 bolt_col = crimson_storm ? vec3(1.0, 0.52, 0.68) : (camp_precipitation.y > 0.4 ? vec3(0.62, 0.76, 1.0) : (sultry > 0.3 ? vec3(0.92, 0.78, 0.64) : vec3(0.66, 0.70, 0.82)));
		float bolt_vis = sultry > 0.3 ? (0.38 * glow) : (bolt + 0.29 * glow);
		sky += bolt_col * bolt_vis * mix(0.24, pulse, motion) * camp_storm.z * (crimson_storm ? 1.38 : 1.0);
	}
	if (framed) {
		// Preserve the camp's muted ukiyo-e palette with gentle ink-wash depth and subtle framing.
		float top_depth = mix(0.82, 1.0, smoothstep(0.0, 0.36, uv.y));
		sky *= mix(top_depth, 1.0, camp_daylight.x * 0.55);
		vec2 solar = (uv - sun_uv) * field_size / max(field_size.y, 1.0);
		float sunlight = (1.0 - camp_climate.y) * (1.0 - camp_daylight.x) * sun_above;
		sky += mix(vec3(0.24, 0.19, 0.10), vec3(0.32, 0.18, 0.07), low_sun) * sunlight * exp(-length(solar) * 6.0);
		// Subtle warm washi vignette ties the live sky to the parchment almanac.
		vec2 centered = (uv - 0.5) * vec2(1.12, 1.05);
		float vignette = smoothstep(0.32, 0.88, length(centered));
		sky = mix(sky, sky * vec3(0.84, 0.82, 0.78), vignette * 0.42);
		// Crisp wooden window sill rim around the perimeter.
		vec2 px = uv * field_size;
		float edge_dist = min(min(px.x, field_size.x - px.x), min(px.y, field_size.y - px.y));
		float outer_rim = 1.0 - smoothstep(1.2, 2.0, edge_dist);
		float inner_line = smoothstep(2.2, 2.8, edge_dist) * (1.0 - smoothstep(3.2, 3.8, edge_dist));
		sky = mix(sky, vec3(0.29, 0.23, 0.18), outer_rim * 0.85);
		sky = mix(sky, vec3(0.77, 0.67, 0.48), inner_line * 0.38);
	}
	float grain = (hash(floor(screen_px)) - 0.5) * 0.018;
	return vec4(sky + grain, 1.0);
}
