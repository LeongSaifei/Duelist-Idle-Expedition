shader_type canvas_item;
render_mode unshaded;
#include "res://assets/shaders/battle/lighting.gdshaderinc"

uniform int floating_leaf_count=0;
uniform vec2 floating_leaf_positions[3];
void vertex() {
	board_position=(VERTEX-board_origin)/max(cell_size,0.01);
	primitive_tint=COLOR;
}
void fragment() {
	vec2 p=board_position, c=floor(p);
	float horizontal=board_wet(c+vec2(-1,0))+board_wet(c+vec2(1,0));
	float vertical=board_wet(c+vec2(0,-1))+board_wet(c+vec2(0,1));
	vec2 flow=normalize(vec2(0.18+horizontal,0.7+vertical));
	float t=clock_seconds;
	vec2 wave=vec2(sin(p.y*6.4-t*1.4),cos(p.x*5.7+t*1.1))*0.015;
	vec2 local=fract(p*0.5-flow*t*0.052+wave);
	vec2 source=floor(UV/TEXTURE_PIXEL_SIZE/64.0)*64.0;
	vec4 tex=texture(TEXTURE,(source+vec2(0.5)+local*63.0)*TEXTURE_PIXEL_SIZE);
	vec3 normal=normalize(vec3(cos(p.y*6.4-t*1.4)*0.15,sin(p.x*5.7+t*1.1)*0.12,1.0));
	float ripple=pow(max(0.0,sin(dot(p,vec2(7.3,9.4))-t*2.0)),22.0);
	float foam=(1.0-smoothstep(0.22,0.40,bank_distance(p)))*smoothstep(0.48,0.78,board_noise(p*8.0-flow*t*0.9));
	float shallow=1.0-smoothstep(.08,.48,bank_distance(p));
	vec3 color=mix(vec3(.494118,.623529,.647059),vec3(.627451,.752941,.776471),shallow*.6);
	color=mix(color,tex.rgb,.02);
	float north_shadow=(1.0-board_wet(c+vec2(0,-1)))*(1.0-smoothstep(.0,8.0/max(cell_size,1.0),fract(p.y)));
	color*=1.0-north_shadow*.32;
	float leaf_shape=0.0;
	for(int i=0;i<3;i++) {
		if(i>=floating_leaf_count)break;
		vec2 leaf=p-floating_leaf_positions[i]-vec2(sin(t*.6+float(i))*.035,cos(t*.45+float(i))*.025);
		float lobed=length(leaf)*(1.0+.25*cos(atan(leaf.y,leaf.x)*5.0));
		leaf_shape=max(leaf_shape,1.0-smoothstep(.045,.065,lobed));
	}
	vec3 leaf_color=season_code<.5 ? vec3(.76,.59,.59) : vec3(.560784,.113725,.129412);
	color=mix(color,leaf_color,leaf_shape*(season_code>2.5 || (season_code>.5 && season_code<1.5) ? 0.0 : 1.0));
	color+=vec3(.10,.12,.12)*ripple*0.10*effect_strength;
	color=mix(color,vec3(.627451,.752941,.776471),foam*0.25*effect_strength);
	color+=lamp_irradiance(p,normal)*0.085*(0.4+0.6*ripple)*effect_strength;
	color*=mix(vec3(1.0),vec3(.48,.64,.79),night_mix);
	COLOR=vec4(color,tex.a*primitive_tint.a);
}
