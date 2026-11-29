shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec2 extent = vec2(1206.0, 124.0);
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
void fragment() {
	float t = TIME * motion_enabled;
	float low_sun = 1.0 - smoothstep(0.06, 0.56, max(camp_celestial.y, 0.0));
	vec3 light_color = mix(vec3(1.0, 0.90, 0.68), vec3(1.0, 0.72, 0.40), low_sun * 0.8);
	vec2 scene_uv = UV * extent / vec2(1206.0, 124.0);
	float rays = camp_sunbeams(scene_uv, t) * lighting_strength * (0.28 + 0.10 * low_sun) * (1.0 - UV.y * 0.52);
	float alpha = rays;
	float mist_base = clamp(camp_climate.w, 0.0, 1.0);
	float dense_fog = clamp(camp_climate.w - 1.0, 0.0, 1.0);
	float mist = mist_base * (0.08 + 0.29 * exp(-12.25 * (UV.y - 0.68) * (UV.y - 0.68)))
		* (0.7 + 0.3 * camp_noise(scene_uv * vec2(6.0, 2.0) - vec2(t * 0.025, 0.0)));
	if (dense_fog > 0.01) {
		float bank_hi = camp_noise(scene_uv * vec2(3.8, 1.8) - vec2(t * 0.016, 0.0));
		float bank_lo = camp_noise(scene_uv * vec2(7.2, 2.6) + vec2(t * 0.022, 0.0));
		float veil = (0.24 + 0.34 * smoothstep(0.22, 0.95, UV.y)) * (0.62 + 0.38 * mix(bank_hi, bank_lo, UV.y));
		mist += dense_fog * veil * 0.68;
	}
	vec2 p = UV * extent;
	float drops = 0.52 * falling_layer(p, t, camp_rain_rate(t), false);
	float flakes = 0.85 * falling_layer(p + vec2(11.0, 23.0), t, camp_precipitation.y, true);
	float ice = 0.0;
	if (camp_storm.y > 0.0) {
		ice = 0.85 * precipitation(p + vec2(17.0, 9.0), t, camp_storm.y * 1.5, false, true);
	}
	// Sparkling hoarfrost diamond-dust ice motes drifting gently in freezing clear air!
	float frost_glint = 0.0;
	if (camp_frost > 0.05) {
		vec2 f_cell = floor((p + vec2(sin(t * 0.5 + p.y * 0.04) * 4.0, -t * 4.5)) / vec2(16.0, 14.0));
		float f_seed = camp_hash(f_cell + vec2(91.0, 17.0));
		float twk = 0.5 + 0.5 * sin(t * (2.6 + f_seed * 3.0) + f_seed * 19.0);
		vec2 f_delta = fract((p + vec2(sin(t * 0.5 + p.y * 0.04) * 4.0, -t * 4.5)) / vec2(16.0, 14.0)) - vec2(0.5);
		frost_glint = step(0.86, f_seed) * (1.0 - smoothstep(0.06, 0.14, length(f_delta))) * twk * clamp(camp_frost, 0.0, 1.0) * 0.65;
	}
	vec3 mist_color = mix(vec3(0.84, 0.86, 0.84), vec3(0.32, 0.38, 0.45), camp_daylight.x);
	float sunshower_mix = (1.0 - camp_daylight.x) * (1.0 - smoothstep(0.30, 0.65, camp_climate.y)) * smoothstep(0.02, 0.25, camp_precipitation.x);
	vec3 rain_col = mix(vec3(0.65, 0.76, 0.83), vec3(0.98, 0.90, 0.68), sunshower_mix * 0.75);
	vec3 water_color = rain_col * drops + vec3(0.91, 0.93, 0.92) * flakes + vec3(0.86, 0.96, 1.0) * frost_glint;
	float coverage = alpha + mist + drops + flakes + ice + frost_glint;
	COLOR = vec4((light_color * alpha + mist_color * mist + water_color + vec3(0.78, 0.91, 0.99) * ice) / max(coverage, 0.0001), min(coverage, 0.88) * opacity);
}
