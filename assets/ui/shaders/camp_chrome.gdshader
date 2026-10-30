shader_type canvas_item;
render_mode unshaded;
varying vec2 paper_position;
void vertex() { paper_position = VERTEX; }
float grain(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float fine = grain(floor(paper_position * 1.3)) - 0.5;
	float pulp = grain(floor(paper_position / vec2(12.0, 2.0))) - 0.5;
	COLOR = vec4(COLOR.rgb + fine * 0.025 + pulp * 0.008, COLOR.a);
}
