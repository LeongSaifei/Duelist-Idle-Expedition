#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
#include "res://assets/camp/shaders/camp_sky_field.gdshaderinc"
#include "res://assets/camp/shaders/camp_air_field.gdshaderinc"

// The cached room art stores sky (0.92), outdoor scenery (0.96) and interior
// woodwork (1.0) in alpha. The opaque room art occludes both weather layers.
vec4 interior_window(vec4 art, vec3 lit, vec2 uv, vec4 opening, float motion) {
	float shade = clamp(camp_climate.y * 0.28 + camp_storm.x * 0.18 + camp_climate.w * 0.08, 0.0, 0.62);
	vec3 indirect = lit * mix(vec3(1.0), vec3(0.66, 0.75, 0.88), shade);
	indirect += vec3(0.15, 0.17, 0.22) * camp_lightning_flash() * motion;
	if (art.a > 0.98 || art.a < 0.90) {
		return vec4(indirect, art.a);
	}
	vec2 pixel = uv * vec2(560.0, 350.0);
	vec2 vista = clamp((pixel - opening.xy) / opening.zw, vec2(0.0), vec2(1.0));
	vec3 outdoor = camp_decoration_weather(indirect, vista);
	if (art.a < 0.94) {
		outdoor = camp_sky_at(vista, opening.zw * 2.0, motion, false, pixel).rgb;
	}
	vec4 air = camp_air_at(vista, opening.zw * 2.0, motion, 1.0);
	outdoor = mix(outdoor, air.rgb, air.a);
	// Petals, autumn leaves and summer fireflies share the outdoor wind field.
	bool spring = camp_climate.x < 0.5;
	bool autumn = abs(camp_climate.x - 2.0) < 0.5;
	float flies = camp_phenomena.w;
	if ((spring || autumn || flies > 0.0) && max(camp_precipitation.x, camp_precipitation.y) < 0.1) {
		float t = TIME * motion;
		vec2 drift = vec2(camp_wind * t * 8.0 + sin(t + pixel.y * 0.08) * 1.5, t * 5.0);
		vec2 cell = (pixel - drift) / vec2(30.0, 25.0);
		float seed = camp_hash(floor(cell));
		vec2 mote = (fract(cell) - vec2(seed, camp_hash(floor(cell) + 11.0))) * vec2(30.0, 25.0);
		vec3 tint = flies > 0.0 ? vec3(0.92, 1.0, 0.56) : (spring ? vec3(0.96, 0.76, 0.8) : vec3(0.82, 0.4, 0.2));
		float strength = flies > 0.0 ? flies * (0.65 + 0.35 * sin(t + seed * 6.0)) : (1.0 - camp_daylight.x) * 0.7;
		outdoor = mix(outdoor, tint, strength * step(0.5, seed) * (1.0 - smoothstep(0.45, 1.1, length(mote))));
	}
	return vec4(outdoor, 1.0);
}
