shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
global uniform vec2 camp_lightning;
uniform float motion_enabled = 1.0;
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
	float cloud = cloud_bank(UV, t);
	if (abs(camp_wind) > 0.0) {
		cloud = mix(cloud, cloud_bank(UV, sign(camp_wind) * t * 7.0), abs(camp_wind));
	}
	sky = mix(sky, vec3(1.0, 0.97, 0.88), smoothstep(0.48, 0.76, cloud) * 0.64);
	float light = exp(-dot((UV - vec2(0.28, 0.1)) * vec2(2.0, 0.8), (UV - vec2(0.28, 0.1)) * vec2(2.0, 0.8)) * 3.0);
	sky += vec3(0.06, 0.035, 0.0) * light;
	sky += vec3(0.045, 0.032, 0.012) * camp_sunbeams(UV, t) * lighting_strength;
	vec3 night = mix(vec3(0.072, 0.108, 0.206), vec3(0.235, 0.325, 0.421), UV.y);
	night += vec3(0.045, 0.055, 0.068) * smoothstep(0.52, 0.78, cloud);
	sky = mix(sky, night, camp_daylight.x);
	vec3 sunset = mix(vec3(0.53, 0.46, 0.57), vec3(0.98, 0.70, 0.44), UV.y);
	vec2 sun_offset = (UV - vec2(0.5 + 0.28 * camp_daylight.z, 0.42)) * vec2(3.5, 1.0);
	sunset += vec3(0.28, 0.12, 0.035) * exp(-dot(sun_offset, sun_offset) * 8.0);
	sky = mix(sky, sunset + (cloud - 0.5) * 0.09, camp_daylight.y * 0.82);
	vec2 sky_pixel = floor(UV * vec2(1206.0, 124.0));
	vec2 moon = sky_pixel - vec2(226.0 + 35.0 * camp_daylight.z, 18.0 + 29.0 * (1.0 - camp_daylight.x));
	float halo = exp(-dot(moon, moon) / 210.0);
	float disc = 1.0 - smoothstep(5.0, 6.1, length(moon));
	float stars = step(0.9983, hash(sky_pixel)) * (1.0 - smoothstep(0.2, 0.78, UV.y));
	sky += smoothstep(0.52, 0.94, camp_daylight.x) * (vec3(0.14, 0.17, 0.18) * halo + vec3(0.70, 0.70, 0.58) * disc
		+ vec3(0.53, 0.56, 0.59) * stars * (1.0 - cloud * 0.75));
	vec3 overcast = mix(vec3(0.58, 0.65, 0.69), vec3(0.79, 0.81, 0.79), UV.y);
	overcast = mix(overcast, vec3(0.12, 0.16, 0.23) + UV.y * 0.12, camp_daylight.x);
	sky = mix(sky, overcast + (cloud - 0.5) * 0.24, camp_climate.y);
	float severity = max(max(camp_storm.x, camp_storm.z), max(camp_precipitation.x - 1.0, 0.0) * 0.42);
	sky *= 1.0 - severity * (0.18 + 0.17 * (1.0 - UV.y));
	if (camp_storm.z > 0.0 && camp_lightning.x >= 0.0) {
		float seed = 17.0 + camp_lightning.y * motion_enabled;
		float age = camp_lightning.x;
		float pulse = smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.21, 0.95, age));
		float origin = (0.17 + 0.62 * hash(vec2(seed, 8.0))) * 1206.0;
		vec2 p = sky_pixel - vec2(origin, 1.0);
		float trunk = abs(p.x - bolt_x(p.y, seed));
		float branch_y = p.y - 26.0;
		float branch_x = bolt_x(26.0, seed) - branch_y * 0.65 + bolt_x(branch_y, seed + 2.0) - bolt_x(0.0, seed + 2.0);
		float fork = (1.0 - smoothstep(0.4, 1.4, abs(p.x - branch_x))) * step(0.0, branch_y) * (1.0 - smoothstep(18.0, 31.0, branch_y));
		float bolt = max(1.0 - smoothstep(0.6, 1.9, trunk), fork) * (1.0 - smoothstep(60.0, 88.0, p.y));
		float glow = exp(-abs(p.x) * 0.012) * (1.0 - UV.y);
		sky += vec3(0.66, 0.70, 0.82) * (bolt + 0.29 * glow) * mix(0.24, pulse, motion_enabled) * camp_storm.z;
	}
	float grain = (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.018;
	COLOR = vec4(sky + grain, 1.0);
}
