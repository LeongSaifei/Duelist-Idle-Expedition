shader_type canvas_item;
uniform bool frost_edge = false;
// Receives only the dedicated lantern light mask; UI and actors use another mask.
#include "res://assets/shaders/battle/lighting.gdshaderinc"

uniform sampler2D ground_atlas : filter_nearest, repeat_disable;
uniform sampler2D slate_atlas : filter_nearest, repeat_disable;
uniform sampler2D karesansui_atlas : filter_nearest, repeat_disable;
uniform vec4 cedar_regions[4];
uniform vec4 slate_regions[4];
uniform vec4 karesansui_regions[4];
uniform bool surface_blend_ready = false;

int surface_code(vec2 p) {
	return int(round(texture(terrain_mask,(floor(p)+vec2(2.5))/(map_size+vec2(4))).a*255.0));
}
vec3 surface_tex(vec2 p,int kind,int variant) {
	vec4 region=cedar_regions[variant];
	if(kind==2)region=slate_regions[variant];
	if(kind==3)region=karesansui_regions[variant];
	vec2 texel=1.0/vec2(textureSize(ground_atlas,0));
	if(kind==2)texel=1.0/vec2(textureSize(slate_atlas,0));
	if(kind==3)texel=1.0/vec2(textureSize(karesansui_atlas,0));
	vec2 uv=region.xy+texel*.5+fract(p)*(region.zw-texel);
	if(kind==2)return texture(slate_atlas,uv).rgb;
	if(kind==3)return texture(karesansui_atlas,uv).rgb;
	return texture(ground_atlas,uv).rgb;
}
#include "res://assets/shaders/battle/marsh.gdshaderinc"

vec3 garden_surface(vec3 original,vec2 p,vec3 normal,float damp) {
	int code=surface_code(p);
	int kind=code%4;
	bool outside=p.x<0.0 || p.y<0.0 || p.x>=map_size.x || p.y>=map_size.y;
	if(kind==0 && !outside)return original;
	// This continuous, static warp breaks the rectangular patch, not the tile grid.
	vec2 warp=vec2(board_noise(p*.75+vec2(11,3)),board_noise(p*.75+vec2(2,19)))-.5;
	vec2 q=p+warp*.80;
	q.x+=sin(p.y*2.8)*.10+sin(p.y*6.5)*.035;
	float sand=texture(terrain_mask,(q+vec2(2))/(map_size+vec2(4))).b;
	if(kind==0 && sand<.001)return original;
	vec3 wood=original;
	if(kind==3 || outside) {
		int wood_kind=1, wood_variant=0;
		float nearest=1000.0;
		for(int y=-1;y<=1;y++) {
			for(int x=-1;x<=1;x++) {
				vec2 at=floor(p)+vec2(float(x),float(y));
				int neighbor=surface_code(at), neighbor_kind=neighbor%4;
				float distance=length(p-at-.5);
				if((neighbor_kind==1 || neighbor_kind==2) && distance<nearest) {
					nearest=distance;wood_kind=neighbor_kind;wood_variant=(neighbor/4)%4;
				}
			}
		}
		wood=board_light(surface_tex(p,wood_kind,wood_variant),p,normal,1.0);
	}
	int variant=kind==3 ? (code/4)%4 : int(board_hash(floor(p))*4.0);
	vec3 grit=surface_tex(p,3,variant);
	float grain=clamp((dot(grit,vec3(.30,.59,.11))-.60)/.35,0.0,1.0);
	vec3 gravel=mix(vec3(.67,.62,.52),vec3(.75,.70,.60),grain);
	float rakes=pow(.5+.5*sin((p.x+.07*sin(p.y*.85))*36.0),12.0);
	float clouds=board_noise(p*vec2(.31,.23)+vec2(clock_seconds*.015,-clock_seconds*.006));
	gravel*=1.0-rakes*.025-board_shadow(p)*.18-clouds*.025-damp*.08;
	gravel+=lamp_irradiance(p,normal)*.025;
	return mix(wood,gravel,smoothstep(.40,.60,sand));
}

uniform bool biome_surface=false;
void vertex() {
	board_position=(VERTEX-board_origin)/max(cell_size,0.01);
	primitive_tint=COLOR;
}
float stone_height(vec3 tex,vec2 pixel) {
	vec2 f=mod(pixel,vec2(64.0));
	float edge=min(min(f.x,64.0-f.x),min(f.y,64.0-f.y));
	float bevel=smoothstep(0.6,4.0,edge);
	return bevel*0.045+dot(tex,vec3(0.3,0.5,0.2))*0.03;
}
#include "res://assets/shaders/battle/fieldwork.gdshaderinc"

void fragment() {
	vec4 base=texture(TEXTURE,UV)*primitive_tint;
	vec2 e=TEXTURE_PIXEL_SIZE;
	float dx=stone_height(texture(TEXTURE,UV+vec2(e.x,0)).rgb,(UV+vec2(e.x,0))/e)-stone_height(texture(TEXTURE,UV-vec2(e.x,0)).rgb,(UV-vec2(e.x,0))/e);
	float dy=stone_height(texture(TEXTURE,UV+vec2(0,e.y)).rgb,(UV+vec2(0,e.y))/e)-stone_height(texture(TEXTURE,UV-vec2(0,e.y)).rgb,(UV-vec2(0,e.y))/e);
	vec3 normal=normalize(vec3(-dx*3.0,-dy*3.0,1.0));
	vec2 p=board_position, f=fract(p), c=floor(p);
	float damp=max(max(board_wet(c+vec2(-1,0))*(1.0-smoothstep(0.0,0.5,f.x)),board_wet(c+vec2(1,0))*(1.0-smoothstep(0.0,0.5,1.0-f.x))),
		max(board_wet(c+vec2(0,-1))*(1.0-smoothstep(0.0,0.5,f.y)),board_wet(c+vec2(0,1))*(1.0-smoothstep(0.0,0.5,1.0-f.y))));
	vec3 color=base.rgb*mix(vec3(1),vec3(0.75,0.83,0.82),damp*effect_strength);
	color=board_light(color,p,normal,1.0);
	if(surface_blend_ready && surface_code(p)%4==2) {
		vec3 stone=base.rgb*mix(vec3(.96,.97,.93),vec3(.46,.57,.72),night_mix);
		stone*=1.0-board_shadow(p)*.17-damp*.06;
		color=mix(color,stone,.82);
	}
	if(surface_blend_ready && e.x<.5 && e.y<.5) {
		bool apron = p.x<0.0 || p.y<0.0 || p.x>=map_size.x || p.y>=map_size.y;
		if(marsh_island && (apron || surface_code(p)%4==1)) {
			color=marsh_surface(p,base.rgb,normal,surface_tex(p,1,(surface_code(p)/4)%4));
		} else {
			color=garden_surface(color,p,normal,damp);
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
	NORMAL=normal;
	COLOR=vec4(color,base.a);
}
