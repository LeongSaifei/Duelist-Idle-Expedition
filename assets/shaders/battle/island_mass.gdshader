shader_type canvas_item;
render_mode unshaded;
#include "res://assets/shaders/battle/lighting.gdshaderinc"
void vertex() {
	board_position=(VERTEX-board_origin)/max(cell_size,.01);
	primitive_tint=COLOR;
}
void fragment() {
	float depth=1.0-primitive_tint.a;
	float opacity=1.0-smoothstep(.40,.94,depth);
	// Broad chiseled planes and a shaded shelf, with gentle aerial perspective below.
	float plane=board_noise(vec2(board_position.x*1.1,depth*.28));
	float shelf=exp(-pow((depth-.11)*13.0,2.0));
	vec3 stone=primitive_tint.rgb*mix(.88,1.12,plane)*(1.0-shelf*.15);
	float strata=1.0-smoothstep(.0,.05,abs(fract(depth*3.0+plane*.09)-.5));
	stone*=1.0-strata*.045;
	stone+=vec3(.13,.14,.13)*(1.0-smoothstep(.0,.055,depth))*.18;
	stone=mix(stone,vec3(.75,.76,.73),smoothstep(.28,.92,depth)*.30);
	stone*=mix(vec3(1.0),vec3(.58,.69,.86),night_mix);
	COLOR=vec4(stone,opacity);
}
