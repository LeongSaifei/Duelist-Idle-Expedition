shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
uniform bool weather_window = false;
uniform float motion_enabled = 1.0;
uniform vec2 extent = vec2(1206.0, 124.0);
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
void fragment() {
	float t = TIME * motion_enabled;
	vec3 sky = mix(vec3(0.74, 0.84, 0.82), vec3(0.94, 0.91, 0.80), smoothstep(0.0, 1.0, UV.y));
	vec3 zenith = camp_climate.x < 0.5 ? vec3(0.71, 0.85, 0.84) :
		(camp_climate.x < 1.5 ? vec3(0.47, 0.74, 0.85) :
		(camp_climate.x < 2.5 ? vec3(0.82, 0.79, 0.67) : vec3(0.65, 0.75, 0.85)));
	sky = mix(zenith, sky, smoothstep(0.0, 0.92, UV.y));
	vec2 cloud_uv = UV * vec2(extent.x / 1206.0, extent.y / 124.0);
	float cloud = cloud_bank(cloud_uv, t);
	if (abs(camp_wind) > 0.0) {
		cloud = mix(cloud, cloud_bank(cloud_uv, sign(camp_wind) * t * 7.0), abs(camp_wind));
	}
	sky = mix(sky, vec3(1.0, 0.97, 0.88), smoothstep(0.48, 0.76, cloud) * 0.64);
	float sun_alt = camp_celestial.y;
	vec2 sun_uv = vec2(clamp(camp_celestial.x, 0.05, 0.95), clamp(0.86 - max(sun_alt, -0.10) * 0.74, 0.08, 0.94));
	float low_sun = 1.0 - smoothstep(0.06, 0.56, max(sun_alt, 0.0));
	float sun_above = smoothstep(-0.06, 0.06, sun_alt);
	float light = exp(-dot((UV - sun_uv) * vec2(2.2, 0.95), (UV - sun_uv) * vec2(2.2, 0.95)) * 3.2) * sun_above;
	sky += mix(vec3(0.08, 0.06, 0.02), vec3(0.14, 0.075, 0.025), low_sun) * light * (1.0 - camp_climate.y * 0.75);
	vec3 beam_tint = mix(vec3(0.050, 0.038, 0.016), vec3(0.085, 0.050, 0.018), low_sun);
	sky += beam_tint * camp_sunbeams(UV, t) * lighting_strength;
	vec3 night = mix(vec3(0.068, 0.104, 0.198), vec3(0.215, 0.305, 0.405), UV.y);
	night += vec3(0.042, 0.052, 0.068) * smoothstep(0.52, 0.78, cloud);
	sky = mix(sky, night, camp_daylight.x);
	// Luminous ukiyo-e twilight centered on the true rising/setting sun azimuth!
	vec3 sunset_top = vec3(0.27, 0.31, 0.44);
	vec3 sunset_mid = vec3(0.64, 0.45, 0.46);
	vec3 sunset_bot = vec3(0.95, 0.65, 0.39);
	vec3 sunset = UV.y < 0.48
		? mix(sunset_top, sunset_mid, smoothstep(0.0, 0.48, UV.y))
		: mix(sunset_mid, sunset_bot, smoothstep(0.48, 1.0, UV.y));
	vec2 sun_offset = (UV - vec2(sun_uv.x, 0.62)) * vec2(2.8, 1.15);
	sunset += vec3(0.28, 0.14, 0.045) * exp(-dot(sun_offset, sun_offset) * 6.0);
	sky = mix(sky, sunset + (cloud - 0.5) * 0.085, camp_daylight.y * 0.86);
	vec2 sky_pixel = floor(UV * extent);
	// Stepped pixel daytime Sun disc & warm corona moving along true astronomical (sun_x, sun_alt).
	float sun_disc_vis = sun_above * (1.0 - smoothstep(0.52, 0.82, camp_daylight.x)) * (1.0 - clamp(camp_climate.y * 0.85, 0.0, 0.92)) * (1.0 - clamp((camp_climate.w - 0.6) * 0.7, 0.0, 0.85));
	if (sun_disc_vis > 0.01) {
		vec2 sun_center = floor(sun_uv * extent);
		vec2 sun_d = sky_pixel - sun_center;
		float sun_r = weather_window ? 6.8 : 5.2;
		float s_dist = length(sun_d);
		float s_disc = 1.0 - smoothstep(sun_r - 0.8, sun_r + 0.4, s_dist);
		float s_corona = exp(-dot(sun_d, sun_d) / (weather_window ? 290.0 : 190.0));
		vec3 s_col = mix(vec3(1.0, 0.96, 0.82), vec3(1.0, 0.72, 0.40), low_sun * 0.75);
		sky += (s_col * s_corona * 0.28 + s_col * s_disc * 0.72) * sun_disc_vis;
	}
	// Strict astronomical lunar position (moon_x, moon_alt) with translucent daytime pale moon!
	float moon_alt = camp_celestial.w;
	float moon_above = smoothstep(-0.04, 0.06, moon_alt);
	vec2 moon_uv = vec2(clamp(camp_celestial.z, 0.06, 0.94), clamp(0.84 - max(moon_alt, 0.0) * 0.68, 0.10, 0.86));
	vec2 moon_center = floor(moon_uv * extent);
	vec2 moon = sky_pixel - moon_center;
	float moon_r = weather_window ? 8.2 : 6.0;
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
	float halo = exp(-dot(moon, moon) / (weather_window ? 320.0 : 210.0)) * mix(0.14, 1.18, moon_lum);
	vec3 halo_col = mix(vec3(0.14, 0.18, 0.21), vec3(0.32, 0.11, 0.08), blood);
	float stars = step(0.9983, hash(sky_pixel)) * (1.0 - smoothstep(0.2, 0.78, UV.y)) * (1.0 - moon_disc * moon_above);
	float star_boost = mix(1.36, 0.80, moon_lum * moon_above);
	float night_vis = smoothstep(0.52, 0.94, camp_daylight.x);
	sky += night_vis * (
		moon_above * (halo_col * halo + moon_lit_col * lit_mask + moon_dark_col * moon_disc)
		+ vec3(0.53, 0.56, 0.60) * stars * star_boost * (1.0 - cloud * 0.75)
	);
	// Clear-sky translucent daytime pale moon when quarter/gibbous moon rides above the daytime horizon!
	float day_moon_vis = (1.0 - night_vis) * smoothstep(0.06, 0.24, moon_alt) * smoothstep(0.14, 0.42, moon_lum)
		* (1.0 - clamp(camp_climate.y * 0.85, 0.0, 1.0)) * (1.0 - clamp(camp_climate.w * 0.55, 0.0, 0.95));
	if (day_moon_vis > 0.01) {
		sky = mix(sky, vec3(0.92, 0.95, 0.98) * (1.0 - maria * 0.65), lit_mask * day_moon_vis * 0.36);
	}
	// Crisp diagonal pixel shooting meteors on clear dark New Moon nights.
	float meteor_strength = clamp(camp_phenomena.y, 0.0, 1.0) * night_vis;
	if (meteor_strength > 0.02) {
		float m_cyc = motion_enabled > 0.5 ? fract(t * 0.16) : 0.42;
		float m_idx = motion_enabled > 0.5 ? floor(t * 0.16) : 1.0;
		float m_gate = smoothstep(0.05, 0.16, m_cyc) * (1.0 - smoothstep(0.42, 0.58, m_cyc));
		vec2 m_origin = weather_window
			? vec2((0.14 + 0.58 * hash(vec2(m_idx, 3.1))) * extent.x, 12.0 + 18.0 * hash(vec2(m_idx, 7.3)))
			: vec2((0.16 + 0.64 * hash(vec2(m_idx, 3.1))) * extent.x, (10.0 + 24.0 * hash(vec2(m_idx, 7.3))) * extent.y / 124.0);
		vec2 m_dir = normalize(vec2(1.0, 0.38));
		vec2 m_head = m_origin + m_dir * (m_cyc * 92.0);
		vec2 rel = sky_pixel - m_head;
		float along = dot(rel, -m_dir);
		float perp = abs(dot(rel, vec2(-m_dir.y, m_dir.x)));
		float trail = step(0.0, along) * (1.0 - smoothstep(0.0, 26.0, along)) * (1.0 - smoothstep(0.5, 1.7, perp));
		sky += vec3(0.92, 0.95, 1.0) * trail * m_gate * meteor_strength * 0.85;
	}
	// Soft ukiyo-e pastel post-shower rainbow arc arching across the open sky.
	float rainbow_strength = clamp(camp_phenomena.x, 0.0, 1.0) * (1.0 - smoothstep(0.35, 0.65, camp_daylight.x));
	if (rainbow_strength > 0.02) {
		vec2 rb_center = weather_window
			? vec2(extent.x * 0.72, 118.0)
			: vec2(extent.x * 0.68, extent.y * 1.15);
		float rb_r = weather_window ? 104.0 : (extent.y * 0.98);
		float rb_w = weather_window ? 16.0 : max(10.0, extent.y * 0.14);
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
	}
	vec3 overcast = mix(vec3(0.58, 0.65, 0.69), vec3(0.79, 0.81, 0.79), UV.y);
	overcast = mix(overcast, vec3(0.12, 0.16, 0.23) + UV.y * 0.12, camp_daylight.x);
	sky = mix(sky, overcast + (cloud - 0.5) * 0.24, camp_climate.y);
	float severity = max(max(camp_storm.x, camp_storm.z), max(camp_precipitation.x - 1.0, 0.0) * 0.42);
	sky *= 1.0 - severity * (0.18 + 0.17 * (1.0 - UV.y));
	if (camp_storm.z > 0.0 && camp_lightning.x >= 0.0) {
		float seed = 17.0 + camp_lightning.y * motion_enabled;
		float age = camp_lightning.x;
		float pulse = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.21, 0.95, age));
		float origin = (0.17 + 0.62 * hash(vec2(seed, 8.0))) * extent.x;
		vec2 p = sky_pixel - vec2(origin, 1.0);
		float trunk = abs(p.x - bolt_x(p.y, seed));
		float branch_y = p.y - 26.0;
		float branch_x = bolt_x(26.0, seed) - branch_y * 0.65 + bolt_x(branch_y, seed + 2.0) - bolt_x(0.0, seed + 2.0);
		float fork = (1.0 - smoothstep(0.4, 1.4, abs(p.x - branch_x))) * step(0.0, branch_y) * (1.0 - smoothstep(18.0, 31.0, branch_y));
		float bolt = max(1.0 - smoothstep(0.6, 1.9, trunk), fork) * (1.0 - smoothstep(60.0, 88.0, p.y));
		float glow = exp(-abs(p.x) * 0.012) * (1.0 - UV.y);
		sky += vec3(0.66, 0.70, 0.82) * (bolt + 0.29 * glow) * mix(0.24, pulse, motion_enabled) * camp_storm.z;
	}
	if (weather_window) {
		// Preserve the camp's muted ukiyo-e palette with gentle ink-wash depth and subtle framing.
		float top_depth = mix(0.82, 1.0, smoothstep(0.0, 0.36, UV.y));
		sky *= mix(top_depth, 1.0, camp_daylight.x * 0.55);
		vec2 solar = (UV - sun_uv) * extent / max(extent.y, 1.0);
		float sunlight = (1.0 - camp_climate.y) * (1.0 - camp_daylight.x) * sun_above;
		sky += mix(vec3(0.24, 0.19, 0.10), vec3(0.32, 0.18, 0.07), low_sun) * sunlight * exp(-length(solar) * 6.0);
		// Subtle warm washi vignette ties the live sky to the parchment almanac.
		vec2 centered = (UV - 0.5) * vec2(1.12, 1.05);
		float vignette = smoothstep(0.32, 0.88, length(centered));
		sky = mix(sky, sky * vec3(0.84, 0.82, 0.78), vignette * 0.42);
		// Crisp wooden window sill rim around the perimeter.
		vec2 px = UV * extent;
		float edge_dist = min(min(px.x, extent.x - px.x), min(px.y, extent.y - px.y));
		float outer_rim = 1.0 - smoothstep(1.2, 2.0, edge_dist);
		float inner_line = smoothstep(2.2, 2.8, edge_dist) * (1.0 - smoothstep(3.2, 3.8, edge_dist));
		sky = mix(sky, vec3(0.29, 0.23, 0.18), outer_rim * 0.85);
		sky = mix(sky, vec3(0.77, 0.67, 0.48), inner_line * 0.38);
	}
	float grain = (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.018;
	COLOR = vec4(sky + grain, 1.0);
}
