shader_type canvas_item;
render_mode unshaded;
#include "res://assets/battle/shaders/lighting.gdshaderinc"
uniform float wind_strength = 0.55;
void vertex() {
	vec2 p=geometry_cell>0.0 ? VERTEX/geometry_cell : (VERTEX-board_origin)/max(cell_size,0.01);
	float tip=COLOR.a;
	float gust=sin(clock_seconds*2.0+p.x*0.7)+0.32*sin(clock_seconds*2.6+p.y*1.7);
	VERTEX.x+=gust*(geometry_cell>0.0 ? geometry_cell : cell_size)*0.032*tip*tip*wind_strength;
	VERTEX.y+=sin(clock_seconds*1.1+p.x)*(geometry_cell>0.0 ? geometry_cell : cell_size)*0.009*tip*wind_strength;
	COLOR.a=1.0;
	primitive_tint=COLOR;
	board_position=p;
}
void fragment() {
	vec4 tex=texture(TEXTURE,UV)*primitive_tint;
	if (tex.a<0.005) discard;
	vec3 normal=normalize(vec3(-0.15,-0.2,1));
	float value=dot(tex.rgb,vec3(.30,.59,.11));
	vec3 pigment=mix(vec3(value),tex.rgb,.65);
	pigment*=ambient_color*.89+key_color*key_strength*.48;
	vec3 color=mix(board_light(tex.rgb,board_position,normal,0.9),pigment,.80);
	COLOR=vec4(color+combat_light(board_position, .16)*0.40,tex.a);
}
