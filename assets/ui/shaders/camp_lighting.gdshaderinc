// One light field in authored camp coordinates: sprites never restart the cloud
// pattern at their own texture edges. The 1280x160 canvas scales as a unit.
uniform float lighting_strength : hint_range(0.0, 1.0) = 0.8;
global uniform vec3 camp_daylight;
// Season index, cloud cover, precipitation (+rain / -snow), low mist.
global uniform vec4 camp_climate;
// Storm shading, hail and electrical activity.
global uniform vec3 camp_storm;
// Signed horizontal wind, and independent rain / snow rates.
global uniform float camp_wind;
global uniform vec2 camp_precipitation;

// Accumulated snowfall on roofs (x) and the ground (y).
global uniform vec2 camp_snow_depth;
// Frozen puddle volume and the frozen fraction of the snow surface.
global uniform vec2 camp_ice;

float camp_rain_rate(float t) {
	float rate = camp_precipitation.x;
	// Thunder showers move past in bands, while steady rain keeps its intensity.
	return rate * mix(1.0, 0.77 + 0.23 * sin(t * 0.56), camp_storm.z);
}

vec3 camp_ambient(vec3 color) {
	vec3 moonlit = color * vec3(0.29, 0.39, 0.58) + vec3(0.014, 0.026, 0.055);
	vec3 ambient = mix(color, moonlit, camp_daylight.x);
	ambient *= mix(vec3(1.0), vec3(0.75, 0.81, 0.89), camp_climate.y * (1.0 - 0.55 * camp_daylight.x));
	ambient *= 1.0 - 0.14 * max(camp_storm.x, camp_storm.z);
	return ambient * mix(vec3(1.0), vec3(1.10, 0.84, 0.73), camp_daylight.y);
}

float camp_lamps() {
	return smoothstep(0.34, 0.83, camp_daylight.x);
}

vec3 camp_lamplight(vec3 color, float mask) {
	return mix(color, vec3(1.0, 0.74, 0.36), clamp(mask * camp_lamps(), 0.0, 1.0));
}
float camp_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float camp_noise(vec2 p) {
	vec2 cell = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(camp_hash(cell), camp_hash(cell + vec2(1.0, 0.0)), f.x),
		mix(camp_hash(cell + vec2(0.0, 1.0)), camp_hash(cell + vec2(1.0)), f.x), f.y);
}
vec2 camp_coordinates(vec2 canvas_position) {
	return (canvas_position - vec2(37.0, 34.0)) / vec2(1206.0, 124.0);
}
float camp_cloud_shadow(vec2 p, float t) {
	vec2 drift = vec2(-t * 0.008, t * 0.003);
	float clouds = camp_noise(vec2(p.x * 5.5 + p.y * 0.32, p.y * 1.1) + drift);
	clouds += camp_noise(vec2(p.x * 11.0, p.y * 2.2) + drift * 1.4) * 0.22;
	return smoothstep(0.38, 0.83, clouds);
}
float camp_sunbeams(vec2 p, float t) {
	float axis = p.x - p.y * (0.065 + 0.18 * camp_daylight.z) + sin(t * 0.07) * 0.004;
	float a = (axis - 0.245) / 0.032;
	float b = (axis - 0.405) / 0.060;
	float c = (axis - 0.690) / 0.042;
	return (exp(-a * a) + exp(-b * b) * 0.68 + exp(-c * c) * 0.55)
		* (1.0 - camp_cloud_shadow(p, t) * 0.55) * (1.0 - camp_daylight.x) * (1.0 - camp_climate.y);
}
vec3 camp_surface_light(vec3 color, vec2 p, float t, float facing) {
	float shade = camp_cloud_shadow(p, t);
	float shaft = camp_sunbeams(p, t);
	vec3 shadow_color = vec3(0.78, 0.85, 0.89);
	color *= mix(vec3(1.0), shadow_color, shade * lighting_strength * 0.65);
	color += vec3(1.0, 0.78, 0.43) * lighting_strength
		* (shaft * 0.09 + facing * (1.0 - shade * 0.6) * 0.055);
	return camp_ambient(color);
}
