shader_type canvas_item;
uniform bool frost_edge = false;
uniform bool combat_depth = false;
uniform vec4 combat_area = vec4(0.0); // center and padded half extent in board coordinates
// Receives only the dedicated lantern light mask; UI and actors use another mask.
#include "res://assets/battle/shaders/lighting.gdshaderinc"

uniform sampler2D ground_atlas : filter_nearest, repeat_disable;
uniform vec4 cedar_regions[4];
uniform bool surface_blend_ready = false;

int surface_code(vec2 p) {
	return int(round(texture(terrain_mask,(floor(p)+vec2(2.5))/(map_size+vec2(4))).a*255.0));
}
vec3 cedar_tex(vec2 p,int variant) {
	vec4 region=cedar_regions[variant];
	vec2 texel=1.0/vec2(textureSize(ground_atlas,0));
	vec2 uv=region.xy+texel*.5+fract(p)*(region.zw-texel);
	return texture(ground_atlas,uv).rgb;
}
#include "res://assets/battle/shaders/marsh.gdshaderinc"

uniform bool biome_surface=false;
void vertex() {
	board_position=geometry_cell>0.0 ? VERTEX/geometry_cell : (VERTEX-board_origin)/max(cell_size,0.01);
	primitive_tint=COLOR;
}
float stone_height(vec3 tex,vec2 pixel) {
	vec2 f=mod(pixel,vec2(64.0));
	float edge=min(min(f.x,64.0-f.x),min(f.y,64.0-f.y));
	float bevel=smoothstep(0.6,4.0,edge);
	return bevel*0.045+dot(tex,vec3(0.3,0.5,0.2))*0.03;
}
#include "res://assets/battle/shaders/fieldwork.gdshaderinc"

void fragment() {
	vec4 base=texture(TEXTURE,UV)*primitive_tint;
	vec2 e=TEXTURE_PIXEL_SIZE;
	float dx=stone_height(texture(TEXTURE,UV+vec2(e.x,0)).rgb,(UV+vec2(e.x,0))/e)-stone_height(texture(TEXTURE,UV-vec2(e.x,0)).rgb,(UV-vec2(e.x,0))/e);
	float dy=stone_height(texture(TEXTURE,UV+vec2(0,e.y)).rgb,(UV+vec2(0,e.y))/e)-stone_height(texture(TEXTURE,UV-vec2(0,e.y)).rgb,(UV-vec2(0,e.y))/e);
	vec3 normal=normalize(vec3(-dx*3.0,-dy*3.0,1.0));
	vec2 p=board_position, f=fract(p), c=floor(p);
	float damp=max(max(board_wet(c+vec2(-1,0))*(1.0-smoothstep(0.0,0.5,f.x)),board_wet(c+vec2(1,0))*(1.0-smoothstep(0.0,0.5,1.0-f.x))),
		max(board_wet(c+vec2(0,-1))*(1.0-smoothstep(0.0,0.5,f.y)),board_wet(c+vec2(0,1))*(1.0-smoothstep(0.0,0.5,1.0-f.y))));
	vec3 color=base.rgb;
	if(!biome_surface) {
		color=base.rgb*mix(vec3(1),vec3(0.75,0.83,0.82),damp*effect_strength);
		color=board_light(color,p,normal,1.0);
		if(surface_blend_ready && surface_code(p)%4==2) {
			vec3 stone=base.rgb*mix(vec3(.96,.97,.93),vec3(.46,.57,.72),night_mix);
			stone*=1.0-board_shadow(p)*.17-damp*.06;
			color=mix(color,stone,.82);
		}
		if(surface_blend_ready && e.x<.5 && e.y<.5) {
			bool apron = p.x<0.0 || p.y<0.0 || p.x>=map_size.x || p.y>=map_size.y;
			if(marsh_island && (apron || surface_code(p)%4==1)) {
				color=marsh_surface(p,base.rgb,normal,cedar_tex(p,(surface_code(p)/4)%4));
			}
		}
	}
	float edge=min(min(p.x,map_size.x-p.x),min(p.y,map_size.y-p.y));
	if(biome_surface) {
		vec2 pixel=floor(p*48.0)/48.0;
		float patches=board_noise(pixel*.72)+.36*board_noise(pixel*3.1);
		float clouds=board_noise(pixel*.34+vec2(clock_seconds*.012,0.0));
		color=biome_floor(base.rgb,pixel,edge)*(ambient_color*.89+key_color*key_strength*.66);
		color*=.90+.14*patches+.07*clouds-.13*damp-.20*board_shadow(p);
		color+=lamp_irradiance(p,normal)*.035;
		float verge=1.0-smoothstep(-.80,.40,edge+.58*(patches-.58));
		color*=mix(vec3(1.0),vec3(.84,.88,.84),verge);
	}
	if(frost_edge) {
		float irregular=board_noise(p*.55);
		float outside=biome_surface ? 1.0-smoothstep(-.65,.32,edge+.5*(irregular-.5)) : 1.0-step(0.0,edge);
		float drift=outside*(.18+.10*irregular)+(1.0-outside)*exp(-max(edge,0.0)*2.5)*(.035+.045*irregular);
		color=mix(color,vec3(.79,.81,.80)*mix(1.0,.64,night_mix),drift);
	}
	// Moonlight crosses the slate in one broad diagonal wash; keep shadows at the banks.
	float moon_axis=(p.x+.43*p.y)/max(map_size.x,1.0)-.78;
	float moonlight=exp(-moon_axis*moon_axis*15.0)*(1.0-.55*board_shadow(p));
	color+=vec3(.066,.088,.096)*moonlight*night_mix*effect_strength;
	if(!biome_surface)color*=1.0-exp(-abs(edge)*9.0)*.035;
	if(e.x>.5 && e.y>.5)color=base.rgb;
	if (combat_depth) {
		float interior = smoothstep(.28, 1.7, edge);
		vec2 relative = (p - combat_area.xy) / max(combat_area.zw, vec2(1.0));
		float focus = 1.0 - smoothstep(.32, 1.35, length(relative));
		float luminance = dot(color, vec3(.30,.59,.11));
		// Compress high-frequency tones under the fighters while preserving the biome hue.
		float quiet_luma = mix(luminance, .31, .28 * interior);
		color += vec3(quiet_luma - luminance);
		color = mix(color, vec3(quiet_luma), .12 * interior);
		color *= mix(.86, 1.03, focus);
	}
	NORMAL=normal;
	COLOR=vec4(color+combat_light(p, 0.0)*(.24+.24*max(normal.z, 0.0)),base.a);
}
