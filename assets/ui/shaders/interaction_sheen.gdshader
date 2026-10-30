shader_type canvas_item;
render_mode unshaded;
uniform vec2 extent = vec2(100.0, 36.0);
uniform vec2 origin = vec2(0.0);
uniform float hover_amount = 0.0;
uniform float click_amount = 0.0;
uniform float sweep = 0.0;
varying vec2 position;
void vertex() { position = VERTEX; }
void fragment() {
	vec2 p = position - origin;
	vec2 uv = p / max(extent, vec2(1.0));
	float edge_distance = min(min(p.x, extent.x - p.x), min(p.y, extent.y - p.y));
	float edge = exp(-max(edge_distance, 0.0) * 0.7);
	float shine = exp(-pow((uv.x - (sweep * 1.4 - 0.2)) / 0.10, 2.0));
	float alpha = hover_amount * (edge * 0.26 + shine * (1.0 - sweep) * 0.16);
	float ring = exp(-pow((length((uv - 0.5) * extent) - (1.0 - click_amount) * length(extent) * 0.55) / 3.0, 2.0));
	alpha += ring * click_amount * 0.24;
	COLOR = vec4(vec3(1.0, 0.78, 0.39), alpha);
}
