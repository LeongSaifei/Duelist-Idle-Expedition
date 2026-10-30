shader_type canvas_item;
render_mode unshaded;
uniform float grass = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 p = floor(FRAGCOORD.xy);
	float grain = hash(p) - 0.5;
	float fleck = step(0.965, hash(floor(p / vec2(4.0, 2.0))));
	float rut = sin(UV.y * 24.0 + sin(UV.x * 35.0) * 0.4) * 0.008;
	vec3 base = mix(COLOR.rgb, vec3(0.80, 0.76, 0.62), 0.15);
	base += grain * 0.05 + fleck * vec3(0.065, 0.055, 0.025) + rut;
	base -= vec3(0.07, 0.055, 0.02) * (1.0 - UV.y) * grass;
	COLOR = vec4(base, COLOR.a);
}
