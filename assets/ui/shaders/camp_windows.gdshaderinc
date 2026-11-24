// R = translucent pane or lamp, G = light spill on the surround,
// B = recessed opening. Tiles 0–38 follow the headquarters level artwork.
uniform sampler2D window_atlas : filter_linear, repeat_disable, hint_default_black;
uniform int window_tile = -1;

vec3 camp_window_mask(vec2 uv) {
	if (window_tile < 0 || camp_daylight.x <= 0.34) {
		return vec3(0.0);
	}
	vec2 tile = vec2(float(window_tile % 8), float(window_tile / 8));
	vec2 inset = 0.5 / vec2(256.0, 224.0);
	return texture(window_atlas, (tile + clamp(uv, inset, 1.0 - inset)) / vec2(8.0, 6.0)).rgb;
}

float camp_window_emission(vec3 mask, vec3 sprite) {
	float luminance = dot(sprite, vec3(0.299, 0.587, 0.114));
	float paper = mask.r * smoothstep(0.18, 0.68, luminance);
	float interior = mask.b * (0.36 + 0.10 * luminance);
	return clamp(paper + interior + 0.10 * mask.r, 0.0, 1.0);
}

vec3 camp_wall_light(vec3 shaded, vec3 albedo, vec3 mask) {
	// Plaster reflects more lamplight than the dark wooden frames around it.
	vec3 reflected = vec3(0.68, 0.36, 0.14) * (0.16 + albedo * 0.84);
	return shaded + reflected * mask.g * camp_lamps();
}
