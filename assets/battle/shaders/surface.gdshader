shader_type canvas_item;
render_mode unshaded;
#include "res://assets/battle/shaders/lighting.gdshaderinc"

uniform bool ferry_pigments=false;
void vertex() {
	board_position=geometry_cell>0.0 ? VERTEX/geometry_cell : (VERTEX-board_origin)/max(cell_size,0.01);
	primitive_tint=COLOR;
}
void fragment() {
	vec4 tex=texture(TEXTURE,UV);
	if (tex.a<0.005) discard;
	vec2 e=TEXTURE_PIXEL_SIZE;
	float left=dot(texture(TEXTURE,UV-vec2(e.x,0)).rgb,vec3(0.3,0.5,0.2));
	float right=dot(texture(TEXTURE,UV+vec2(e.x,0)).rgb,vec3(0.3,0.5,0.2));
	float up=dot(texture(TEXTURE,UV-vec2(0,e.y)).rgb,vec3(0.3,0.5,0.2));
	float down=dot(texture(TEXTURE,UV+vec2(0,e.y)).rgb,vec3(0.3,0.5,0.2));
	vec3 normal=normalize(vec3((left-right)*1.2,(up-down)*1.2,1));
	vec3 albedo=tex.rgb*primitive_tint.rgb;
	float opacity=tex.a*primitive_tint.a;

	vec3 color=board_light(albedo,board_position,normal,0.65);
	if(ferry_pigments) {
		vec3 natural=albedo*(ambient_color*(1.0-.20*board_shadow(board_position))+
			key_color*key_strength*max(dot(normal,normalize(vec3(-.55,-.65,key_elevation))),0.0));
		natural+=lamp_irradiance(board_position,normal)*albedo*.15;
		color=mix(natural,color,.13);
	}
	COLOR=vec4(color+combat_light(board_position, .22)*0.40,opacity);
}
