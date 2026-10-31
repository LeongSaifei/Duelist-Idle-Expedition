shader_type canvas_item;
render_mode unshaded;
uniform float motion_enabled = 1.0;
uniform vec2 extent = vec2(320.0, 320.0);
float hash(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void fragment() {
	float t = TIME * motion_enabled;
	vec2 q = (UV - vec2(0.52, 0.57)) * vec2(1.2, 0.82);
	float glow = exp(-dot(q,q) * 11.0);
	float edge = smoothstep(0.22,0.72,length(q));
	float axis = UV.x + UV.y * 0.22 + sin(t*0.09)*0.025;
	float rays = pow(max(0.0,sin(axis*15.0)),10.0) * (1.0-UV.y) * 0.055;
	float dust = 0.0;
	for(int i=0;i<12;i++) {
		float seed = float(i)+1.0;
		vec2 at = vec2(fract(hash(seed)+sin(t*0.13+seed)*0.018),fract(hash(seed+19.0)-t*(0.006+hash(seed+7.0)*0.007)));
		vec2 d = (UV-at)*extent;
		dust += exp(-dot(d,d)/1.3)*0.18*glow;
	}
	vec3 light_color = mix(vec3(1.0,0.94,0.76),vec3(0.16,0.24,0.24),edge);
	COLOR = vec4(light_color,clamp(glow*0.11+edge*0.10+rays+dust,0.0,0.28));
}
