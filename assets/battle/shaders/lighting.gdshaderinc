// All effects share board-cell coordinates, never screen UVs or atlas-cell UVs.
uniform vec2 board_origin = vec2(0.0);
uniform vec2 map_size = vec2(10.0, 8.0);
uniform float cell_size = 64.0;
uniform float geometry_cell = 0.0;
uniform float clock_seconds = 0.0;
uniform float effect_strength = 0.85;
uniform vec3 ambient_color = vec3(0.65, 0.73, 0.84);
uniform vec3 key_color = vec3(1.0, 0.85, 0.60);
uniform float key_elevation = 0.8;
uniform float key_strength = 0.42;
uniform float night_mix = 0.0;
uniform float dusk_mix = 0.0;
uniform sampler2D terrain_mask : filter_linear, repeat_disable;
uniform vec3 lamp_color=vec3(1.0,0.643137,0.0);
uniform int light_count = 0;
uniform vec2 light_positions[32];
varying vec2 board_position;
varying vec4 primitive_tint;

float board_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1,311.7))) * 43758.5453);
}
float board_noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(board_hash(i),board_hash(i+vec2(1,0)),f.x),mix(board_hash(i+vec2(0,1)),board_hash(i+vec2(1)),f.x),f.y);
}
float board_wet(vec2 p) {
	if (p.x<0.0 || p.y<0.0 || p.x>=map_size.x || p.y>=map_size.y) return 0.0;
	return step(0.5,texture(terrain_mask,(floor(p)+vec2(2.5))/(map_size+vec2(4.0))).r);
}
float board_shadow(vec2 p) {
	vec2 drift=vec2(sin(clock_seconds*0.7+p.y)*0.025,0.0);
	return texture(terrain_mask,(p+vec2(2.0)+drift)/(map_size+vec2(4.0))).g;
}
float bank_distance(vec2 p) {
	vec2 f=fract(p), c=floor(p);
	float a=mix(f.x,2.0,board_wet(c+vec2(-1,0)));
	float b=mix(1.0-f.x,2.0,board_wet(c+vec2(1,0)));
	float d=mix(f.y,2.0,board_wet(c+vec2(0,-1)));
	float e=mix(1.0-f.y,2.0,board_wet(c+vec2(0,1)));
	return min(min(a,b),min(d,e));
}
float flame(int index) {
	return 0.94+0.035*sin(clock_seconds*5.7+float(index)*2.4)+0.025*sin(clock_seconds*11.3+float(index));
}
vec3 lamp_irradiance(vec2 p,vec3 normal) {
	vec3 result=vec3(0.0);
	for (int i=0;i<32;i++) {
		if (i>=light_count) break;
		vec2 delta=light_positions[i]-p;
		if (dot(delta,delta)>2.25) continue;
		float falloff=pow(max(0.0,1.0-length(delta)/1.5),2.0)*flame(i);
		vec3 direction=normalize(vec3(delta,1.6));
		result+=lamp_color*falloff*(0.20+max(0.0,dot(normal,direction))*0.80);
	}
	return result;
}
vec3 scroll_palette(vec3 c) {
	float v=clamp(dot(c,vec3(.30,.59,.11)),0.0,1.0);
	vec3 ink=vec3(.1373,.1294,.1176),paper=vec3(.9098,.8745,.7843);
	vec3 base=mix(ink,paper,clamp((v-.035)/.88,0.0,1.0));
	float pale=smoothstep(.40,.84,v);
	float warm=smoothstep(1.05,1.5,c.r/max(c.b,.015))*(1.0-pale);
	vec3 wood=mix(vec3(.352941,.270588,.207843),vec3(.419608,.321569,.243137),smoothstep(.12,.5,v))*(.95+v*.35);
	base=mix(base,wood,warm);
	float green=smoothstep(1.02,1.25,c.g/max(c.r,.015))*(1.0-pale);
	base=mix(base,mix(ink,vec3(.3608,.4196,.3059),smoothstep(.06,.55,v)),green);
	float red=smoothstep(1.8,3.0,c.r/max(c.g,.015))*smoothstep(1.3,1.9,c.r/max(c.b,.015));
	base=mix(base,mix(vec3(.5608,.1137,.1294),vec3(.7216,.2314,.1490),smoothstep(.12,.6,v)),red);
	return mix(base,mix(vec3(.8471,.8078,.7255),paper,smoothstep(.60,.95,v)),pale);
}
vec3 board_light(vec3 color,vec2 p,vec3 normal,float facing) {
	float clouds=board_noise(p*vec2(0.31,0.23)+vec2(clock_seconds*0.015,-clock_seconds*0.006));
	float canopy=board_shadow(p);
	float axis=p.x*0.46-p.y*0.26;
	float shafts=pow(0.5+0.5*sin(axis*3.0+0.20*sin(clock_seconds*0.13)),8.0);
	float directional=max(0.0,dot(normal,normalize(vec3(-0.55,-0.65,key_elevation))));
	vec3 illumination=ambient_color*(1.0-0.25*canopy-0.13*clouds);
	illumination+=key_color*key_strength*directional*(0.65+shafts*0.50)*(1.0-canopy*0.65);
	vec3 lamps=lamp_irradiance(p,normal);
	illumination+=lamps*0.25;
	vec3 lit=color*illumination;
	lit+=key_color*shafts*0.024*facing+lamps*0.026;
	vec3 painted=scroll_palette(mix(color,lit,effect_strength));
	// Apply the time-of-day AFTER the washi palette so moonlight stays cool.
	painted*=mix(vec3(1.0),vec3(.58,.69,.86),night_mix);
	painted*=mix(vec3(1.0),vec3(1.03,.91,.82),dusk_mix*.45);
	return painted+lamps*.065*night_mix;
}

// XY are board cells, Z is height, W is inverse squared reach. The last entry bounds the lit region.
uniform int combat_light_count = 0;
uniform vec4 combat_light_positions[7];
uniform vec4 combat_light_colors[6];

vec3 combat_light(vec2 point, float height) {
	vec4 bounds = combat_light_positions[6];
	if (combat_light_count == 0 || any(lessThan(point, bounds.xy)) || any(greaterThan(point, bounds.zw))) {
		return vec3(0.0);
	}
	vec3 irradiance = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		if (i >= combat_light_count) { break; }
		vec4 light = combat_light_positions[i];
		vec3 delta = vec3(light.xy - point, (light.z - height) * 0.75);
		float falloff = max(0.0, 1.0 - dot(delta, delta) * light.w);
		irradiance += combat_light_colors[i].rgb * falloff * falloff;
	}
	return min(irradiance, vec3(0.65));
}
