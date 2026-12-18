shader_type canvas_item;
render_mode unshaded;
#include "res://assets/battle/shaders/lighting.gdshaderinc"
uniform sampler2D ukiyoe_clouds : filter_linear, repeat_disable;
uniform bool cave_haze=false;
uniform float fog_strength = 0.22;
uniform float island_depth = 0.0;
uniform vec2 view_size=vec2(1440,1080);
void vertex() { board_position=(VERTEX-board_origin)/max(cell_size,0.01); }
void fragment() {
	vec2 p=board_position;
	vec2 edge=abs((p-map_size*0.5)/max(map_size*0.5,vec2(1)));
	float fringe=smoothstep(0.62,1.25,max(edge.x,edge.y));
	float wisps=board_noise(p*vec2(0.52,1.1)+vec2(clock_seconds*0.035,clock_seconds*0.012));
	float fog=smoothstep(0.40,0.84,wisps)*fog_strength*(0.10+fringe*0.8);
	float base=exp(-pow((p.y-map_size.y-3.35)*1.3,2.0))*step(.1,island_depth);
	fog+=base*.06;
	vec2 q=p*0.9+vec2(clock_seconds*0.018,clock_seconds*0.035);
	vec2 id=floor(q), f=fract(q)-vec2(0.5);
	float mote=exp(-dot(f,f)*3600.0)*step(0.78,board_hash(id))*0.42;
	vec3 color=mix(vec3(.9608,.9333,.8588),vec3(1.0,.6431,.0),mote*2.0*(1.0-base));
	vec2 parallax=(board_origin+map_size*cell_size*.5-view_size*.5)/max(cell_size,.01)*.15;
	float foreground=0.0;
	if(island_depth>=.1) {
		for(int i=0;i<2;i++) {
			vec2 center=vec2(i==0 ? -.2 : map_size.x+.1,map_size.y+1.85+float(i)*.2);
			vec2 drift=vec2(sin(clock_seconds*.07+float(i)*2.0)*.40,cos(clock_seconds*.06+float(i))*.12);
			vec2 d=(p-center-drift-parallax)/vec2(2.7,1.15);
			foreground+=exp(-dot(d,d)*1.5)*(.72+.28*board_noise(p*1.4+clock_seconds*.018));
		}
	}
	foreground*=step(.1,island_depth);
	fog+=foreground*.62;
	color=mix(color,vec3(.956863,.933333,.858824),clamp(foreground,0.0,1.0));
	float billows=0.0;
	if(island_depth>=.1 && p.y>=map_size.y+1.5) {
		for(int i=0;i<9;i++) {
			float seed=float(i);
			vec2 center=vec2(mix(-1.2,map_size.x+1.2,seed/8.0),map_size.y+3.05+sin(seed*1.9)*.28);
			center+=vec2(sin(clock_seconds*.045+seed)*.18,cos(clock_seconds*.04+seed)*.08);
			vec2 d=(p-center)/vec2(1.45+board_hash(vec2(seed,7))*.65,.68+board_hash(vec2(seed,9))*.22);
			billows=max(billows,exp(-dot(d,d)*1.8));
		}
	}
	float sea=smoothstep(.08,.58,billows)*step(.1,island_depth);
	fog+=sea*.12;
	float contour=smoothstep(.28,.32,billows)*(1.0-smoothstep(.36,.40,billows));
	vec3 ivory=mix(vec3(.941176,.909804,.835294),vec3(.8353,.7686,.6353),contour*.22);
	color=mix(color,ivory,sea);
	// Keep the transition volumetric; no repeating dark curls across the cliff face.
	fog+=smoothstep(.1,.65,billows)*base*.08;
	float border=min(min(p.x+1.8,p.y+1.8),min(map_size.x+1.8-p.x,map_size.y+1.8+island_depth-p.y));
	float cloud_alpha=0.0;vec3 cloud_color=vec3(.941176,.909804,.835294);
	// Lowest cloud UV starts at map height + 2.55 - 0.10 plus parallax.
	if(island_depth>=.1 && p.y>=map_size.y+2.44+parallax.y) {
		for(int i=0;i<10;i++) {
			float width=clamp(map_size.x*.60+1.0,4.5,9.0);
			float spacing=width*.68;
			float count=ceil((map_size.x+4.0)/spacing)+3.0;
			if(float(i)>=count)break;
			vec2 center=vec2(mod(float(i)*spacing+clock_seconds*.7/max(cell_size,1.0),count*spacing)-spacing*1.5,map_size.y+2.55+sin(float(i)*2.1)*.10);
			vec2 uv=(p-center-parallax)/vec2(width,width*.375)+vec2(.5,0);
			if(uv.x>=0.0 && uv.x<=1.0 && uv.y>=0.0 && uv.y<=1.0) {
				vec4 layer=texture(ukiyoe_clouds,uv);
				cloud_alpha=1.0-(1.0-cloud_alpha)*(1.0-layer.a);
				cloud_color=mix(cloud_color,mix(vec3(.941176,.909804,.835294),layer.rgb,.45),layer.a);
			}
		}
	}
	cloud_alpha*=step(.1,island_depth);
	color=mix(color,cloud_color,cloud_alpha);
	float opacity=max(clamp(fog+mote*fringe,0.0,.94)*effect_strength,cloud_alpha*.96);
	color*=mix(ambient_color,key_color,.24)*mix(1.0,.73,night_mix);
	color*=mix(vec3(1.0),vec3(1.0,.91,.82),dusk_mix*.4);
	if(cave_haze) {
		color=mix(color,vec3(.45,.55,.53),.66);
		opacity*=.68;
	}
	COLOR=vec4(color,opacity*smoothstep(0.0,0.7,border));
}
