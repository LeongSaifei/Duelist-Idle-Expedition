// Shared world-space irradiance. Every surface receives the same per-region
// time-of-day sun/moon, clouds and finite local lantern lights.
uniform float clock_seconds=0.0;
uniform float camera_x=0.0;
uniform vec2 map_origin=vec2(0.0);
uniform vec3 sun_direction=vec3(-.55,-.36,1.0);
uniform vec3 sun_color=vec3(1.0,.88,.66);
uniform vec3 ambient_color=vec3(.66,.74,.81);
uniform float sun_energy=.46;
uniform float local_energy=1.0;
uniform sampler2D cloud_texture : filter_linear, repeat_enable;
uniform int light_count=0;
uniform vec2 light_positions[8];
uniform vec4 light_colors[8];
uniform float light_radii[8];
uniform vec2 wind_velocity=vec2(8.0,2.0);
uniform vec2 biome_edges=vec2(968.0,1948.0);
uniform int biome_count=10;
uniform vec2 biome_repeat=vec2(1.0e8,0.0);
uniform float biome_boundaries[9];
uniform float biome_origins[10];
uniform vec4 biome_tones[10];
uniform vec3 biome_zenith[10];
uniform vec3 biome_horizon[10];
uniform vec3 biome_ambient[10];
uniform vec3 biome_sun[10];
uniform float biome_night[10];
uniform float biome_sun_energy[10];
uniform float has_biome_lighting=0.0;

vec3 expedition_biome_pair(vec2 p) {
	if (p.x >= biome_repeat.x - 180.0) {
		if (p.x < biome_repeat.x + 180.0) {
			return vec3(float(biome_count - 1), 0.0, smoothstep(biome_repeat.x - 180.0, biome_repeat.x + 180.0, p.x));
		}
		p.x -= biome_repeat.y;
	}
	for(int i=0;i<9;i++) {
		if(i>=biome_count-1)break;
		float edge=biome_boundaries[i];
		if(p.x<edge-180.0)return vec3(float(i),float(i),0.0);
		if(p.x<edge+180.0)return vec3(float(i),float(i+1),smoothstep(edge-180.0,edge+180.0,p.x));
	}
	return vec3(float(biome_count-1),float(biome_count-1),0.0);
}

vec3 expedition_biome(vec2 p) {
	float highland=smoothstep(biome_edges.x-180.0,biome_edges.x+180.0,p.x);
	float ruins=smoothstep(biome_edges.y-180.0,biome_edges.y+180.0,p.x);
	return vec3(1.0-highland,highland*(1.0-ruins),ruins);
}

float expedition_blend_weight(vec3 blend, int target) {
	float w=0.0;
	if(int(blend.x)==target) w+=1.0-blend.z;
	if(int(blend.y)==target) w+=blend.z;
	return w;
}

float expedition_region_weight(vec2 p, int target) {
	return expedition_blend_weight(expedition_biome_pair(p),target);
}

float expedition_blend_night(vec3 blend) {
	if(has_biome_lighting<0.5)return 0.0;
	return mix(biome_night[int(blend.x)],biome_night[int(blend.y)],blend.z);
}

float expedition_region_night(vec2 p) {
	return expedition_blend_night(expedition_biome_pair(p));
}

vec3 expedition_blend_ambient(vec3 blend) {
	if(has_biome_lighting<0.5)return ambient_color;
	return mix(biome_ambient[int(blend.x)],biome_ambient[int(blend.y)],blend.z);
}

vec3 expedition_region_ambient(vec2 p) {
	return expedition_blend_ambient(expedition_biome_pair(p));
}

vec3 expedition_blend_sun(vec3 blend) {
	if(has_biome_lighting<0.5)return sun_color;
	return mix(biome_sun[int(blend.x)],biome_sun[int(blend.y)],blend.z);
}

vec3 expedition_region_sun(vec2 p) {
	return expedition_blend_sun(expedition_biome_pair(p));
}

float expedition_region_sun_energy(vec2 p) {
	if(has_biome_lighting<0.5)return sun_energy;
	vec3 blend=expedition_biome_pair(p);
	return mix(biome_sun_energy[int(blend.x)],biome_sun_energy[int(blend.y)],blend.z);
}

vec3 expedition_palette(vec3 albedo,vec2 p) {
	vec3 blend=expedition_biome_pair(p);
	vec4 tone=mix(biome_tones[int(blend.x)],biome_tones[int(blend.y)],blend.z);
	float grey=dot(albedo,vec3(.299,.587,.114));
	return mix(vec3(grey),albedo,tone.a)*tone.rgb;
}

float expedition_cloud_shadow(vec2 p,float height) {
	vec2 projected=p-sun_direction.xy/max(sun_direction.z,.1)*height;
	vec2 uv=projected/vec2(1000.0,210.0)+vec2(-clock_seconds*wind_velocity.x*.001,.12);
	return texture(cloud_texture,uv).a;
}

float expedition_gust(vec2 p) {
	return sin(clock_seconds*1.35-p.x*.009)+.38*sin(clock_seconds*2.2-p.y*.019);
}

vec3 expedition_irradiance(vec2 p,vec3 normal,float height) {
	float cloud=expedition_cloud_shadow(p,height);
	float diffuse=max(0.0,dot(normalize(normal),normalize(sun_direction)));
	vec3 amb=expedition_region_ambient(p);
	vec3 sun_c=expedition_region_sun(p);
	float sun_e=expedition_region_sun_energy(p);
	vec3 energy=amb+sun_c*sun_e*diffuse*(1.0-cloud*.52);
	for(int i=0;i<8;i++) {
		if(i>=light_count)break;
		vec2 delta=light_positions[i]-p;
		float radius=max(light_radii[i],1.0);
		float attenuation=pow(max(0.0,1.0-length(delta)/radius),2.0);
		vec3 ray=normalize(vec3(delta,32.0-height*.18));
		energy+=light_colors[i].rgb*light_colors[i].a*attenuation*local_energy*(.42+.58*max(0.0,dot(normal,ray)));
	}
	return energy;
}

vec3 expedition_lit(vec3 albedo,vec2 p,vec3 normal,float height) {
	return expedition_palette(albedo,p)*expedition_irradiance(p,normal,height);
}
