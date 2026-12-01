shader_type canvas_item;
render_mode unshaded;
global uniform vec3 camp_daylight;
global uniform vec2 camp_precipitation;
uniform vec2 extent = vec2(80.0, 120.0);
uniform vec2 light_pointer = vec2(0.0);
uniform float elevation : hint_range(0.0, 1.0) = 0.0;
uniform float paper_strength : hint_range(0.0, 1.0) = 1.0;
global uniform float ui_motion_enabled;
uniform float shrine_daylight_strength : hint_range(0.0, 1.0) = 0.0;
varying vec2 paper_position;
varying vec4 vertex_tint;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453); }
float pulp(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1.0,0.0)),f.x),mix(hash(i+vec2(0.0,1.0)),hash(i+vec2(1.0)),f.x),f.y);
}
void vertex() { paper_position = VERTEX; vertex_tint = COLOR; }
void fragment() {
	vec4 base = texture(TEXTURE,UV) * vertex_tint;
	vec2 p = paper_position;
	vec2 uv = p / max(extent,vec2(1.0));
	float fiber = pulp(p*vec2(0.13,0.85));
	float grain = hash(floor(p*1.7))-0.5;
	float relief_x = pulp((p+vec2(1.0,0.0))*0.3)-pulp((p-vec2(1.0,0.0))*0.3);
	float relief_y = pulp((p+vec2(0.0,1.0))*0.3)-pulp((p-vec2(0.0,1.0))*0.3);
	vec3 normal = normalize(vec3(relief_x*0.4,relief_y*0.4,1.0));
	vec3 light = normalize(vec3(-0.5+light_pointer.x*0.3,-0.65+light_pointer.y*0.2,1.0));
	float lambert = dot(normal,light);
	float direction = (1.0-uv.x)*0.028 - uv.y*0.035;
	float t = TIME*ui_motion_enabled;
	vec2 center = vec2(0.28,0.25)+light_pointer*0.16+vec2(sin(t*0.28)*0.015,0.0);
	float soft_light = exp(-dot((uv-center)*vec2(1.0,0.7),(uv-center)*vec2(1.0,0.7))*5.0);
	float sheen = soft_light*elevation*0.065;
	vec3 color = base.rgb + (grain*0.035+(fiber-0.5)*0.028)*paper_strength;
	color += vec3(1.0,0.88,0.65)*(direction+(lambert-0.77)*0.10+sheen);
	if (shrine_daylight_strength > 0.001) {
		float night = clamp(camp_daylight.x, 0.0, 1.0);
		float twilight = clamp(camp_daylight.y, 0.0, 1.0);
		float is_dusk = smoothstep(-0.15, 0.15, camp_daylight.z);
		float rain = clamp(camp_precipitation.x, 0.0, 1.0);
		float snow = clamp(camp_precipitation.y, 0.0, 1.0);
		float lantern = exp(-dot((uv - vec2(0.5, 0.16)) * vec2(0.95, 1.4), (uv - vec2(0.5, 0.16)) * vec2(0.95, 1.4)) * 2.5);
		vec3 twi_mul = mix(vec3(1.024, 0.994, 0.962), vec3(1.036, 0.980, 0.922), is_dusk);
		vec3 dusk_tint = mix(color, color * twi_mul, twilight * 0.62);
		dusk_tint = mix(dusk_tint, dusk_tint * vec3(0.968, 0.985, 1.014), rain * 0.36);
		dusk_tint = mix(dusk_tint, dusk_tint * vec3(0.990, 1.004, 1.020), snow * 0.30);
		vec3 night_tint = mix(dusk_tint, dusk_tint * vec3(0.955, 0.938, 0.910) + vec3(0.038, 0.026, 0.009) * lantern, night * 0.64);
		color = mix(color, night_tint, shrine_daylight_strength);
	}
	// Paper thickness is a soft lower-plane shade, never an outlined selection.
	color -= vec3(0.055,0.046,0.03)*smoothstep(0.94,1.0,uv.y)*paper_strength;
	COLOR = vec4(color,base.a);
}
