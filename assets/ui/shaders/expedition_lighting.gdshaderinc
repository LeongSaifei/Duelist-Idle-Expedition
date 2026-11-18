// Shared world-space irradiance. Every surface receives the same sun, clouds
// and finite local lights; the UI is outside this material system.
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
uniform float biome_boundaries[9];
uniform float biome_origins[10];
uniform vec4 biome_tones[10];
uniform vec3 biome_zenith[10];
uniform vec3 biome_horizon[10];

vec3 expedition_biome_pair(vec2 p) {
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
	vec3 energy=ambient_color+sun_color*sun_energy*diffuse*(1.0-cloud*.68);
	for(int i=0;i<8;i++) {
		if(i>=light_count)break;
		vec2 delta=light_positions[i]-p;
		float radius=max(light_radii[i],1.0);
		float attenuation=pow(max(0.0,1.0-length(delta)/radius),2.0);
		vec3 ray=normalize(vec3(delta,32.0-height*.18));
		energy+=light_colors[i].rgb*light_colors[i].a*attenuation*local_energy*(.30+.70*max(0.0,dot(normal,ray)));
	}
	return energy;
}
vec3 expedition_lit(vec3 albedo,vec2 p,vec3 normal,float height) {
	return expedition_palette(albedo,p)*expedition_irradiance(p,normal,height);
}
