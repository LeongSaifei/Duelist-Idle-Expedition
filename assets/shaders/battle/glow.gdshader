shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://assets/shaders/battle/lighting.gdshaderinc"
void vertex() { board_position=(VERTEX-board_origin)/max(cell_size,0.01); }
void fragment() {
	float glow=0.0;
	for (int i=0;i<32;i++) {
		if (i>=light_count) break;
		vec2 d=board_position-light_positions[i];
		if (dot(d,d)>4.0) continue;
		glow+=(exp(-dot(d,d)/0.08)*0.23+exp(-dot(d,d)/0.42)*0.07)*flame(i);
	}
	COLOR=vec4(vec3(1.0,0.643137,0.0),min(glow,0.70)*effect_strength);
}
