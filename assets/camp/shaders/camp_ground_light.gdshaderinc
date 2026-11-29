// Canvas-space footprint center, horizontal falloff radius and base intensity.
uniform vec4 ground_lights[16];
// RGB tint and live brightness multiplier (a = 0..1) per light source.
uniform vec4 ground_light_colors[16];
uniform int light_count = 0;

vec3 camp_ground_spill_rgb(vec2 position) {
	vec3 spill = vec3(0.0);
	float lamp_env = max(camp_lamps(), max(camp_night_schedule.y, camp_night_schedule.z));
	if (lamp_env > 0.005 || camp_night_schedule.w > 0.2) {
		int count = min(light_count, 16);
		for (int i = 0; i < count; i++) {
			vec4 light = ground_lights[i];
			vec4 tint = ground_light_colors[i];
			bool has_tint = (tint.r + tint.g + tint.b) > 0.01;
			float live = has_tint ? tint.a : lamp_env;
			if (live <= 0.002 || light.z <= 0.5 || light.w <= 0.002) {
				continue;
			}
			vec3 rgb = has_tint ? tint.rgb : vec3(1.0, 0.66, 0.28);
			vec2 radii = vec2(light.z, 3.2 + light.z * 0.25);
			vec2 delta = (position - light.xy) / radii;
			float falloff = light.w * live * exp(-dot(delta, delta));
			spill += rgb * falloff;
		}
	}
	return min(spill, vec3(1.35));
}

float camp_ground_spill(vec2 position) {
	vec3 rgb = camp_ground_spill_rgb(position);
	return min(max(rgb.r, max(rgb.g, rgb.b)), 1.2);
}
