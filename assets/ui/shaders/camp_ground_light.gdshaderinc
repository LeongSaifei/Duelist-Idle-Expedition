// Canvas-space footprint center, horizontal falloff radius and intensity.
uniform vec4 ground_lights[8];
uniform int light_count = 0;

float camp_ground_spill(vec2 position) {
	float spill = 0.0;
	if (camp_daylight.x > 0.34) {
		for (int i = 0; i < light_count; i++) {
			vec4 light = ground_lights[i];
			vec2 radii = vec2(light.z, 3.0 + light.z * 0.24);
			vec2 delta = (position - light.xy) / radii;
			spill += light.w * exp(-dot(delta, delta));
		}
	}
	return min(spill, 1.2) * camp_lamps();
}
