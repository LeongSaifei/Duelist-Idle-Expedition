shader_type canvas_item;
render_mode unshaded;
#include "res://assets/expedition/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D normal_texture : filter_nearest, repeat_disable;
varying vec2 plane_position;

vec2 atlas_uv(vec2 uv,float row) {
	return vec2(clamp(uv.x,.0007,.9993),(row+clamp(uv.y,.0014,.9986))/float(biome_count));
}

float panorama_u(float region) {
	float origin=biome_origins[int(region)];
	if (plane_position.x >= biome_repeat.x + 180.0 || (plane_position.x >= biome_repeat.x - 180.0 && region == 0.0)) {
		origin += biome_repeat.y;
	}
	float travel=(plane_position.x-origin-(camera_x-origin)*.26)/1024.0;
	return 1.0-abs(fract(travel*.5)*2.0-1.0);
}

void vertex() {
	plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
}

void fragment() {
	vec3 blend=expedition_biome_pair(plane_position);
	// Native full-resolution 768x384 ukiyo-e mountain panorama.
	vec2 uv=vec2(panorama_u(blend.x),UV.y);
	vec2 uv_b=vec2(panorama_u(blend.y),UV.y);
	vec2 first=atlas_uv(uv,blend.x),second=atlas_uv(uv_b,blend.y);
	vec4 original=mix(texture(TEXTURE,first),texture(TEXTURE,second),blend.z);
	float foliage=step(original.r*.92,original.g)*step(original.b*1.18,original.g);
	float gust=floor(expedition_gust(plane_position)*.65+.5);
	uv.x+=gust*(1.0/768.0)*foliage*(1.0-smoothstep(.15,.85,uv.y));
	uv_b.x+=gust*(1.0/768.0)*foliage*(1.0-smoothstep(.15,.85,uv_b.y));
	first=atlas_uv(uv,blend.x);second=atlas_uv(uv_b,blend.y);
	vec4 a=texture(TEXTURE,first),b=texture(TEXTURE,second);
	float alpha=mix(a.a,b.a,blend.z);
	if(alpha<.01)discard;
	vec4 art=vec4(mix(a.rgb*a.a,b.rgb*b.a,blend.z)/max(alpha,.001),alpha);
	vec3 normal=normalize(mix(texture(normal_texture,first).rgb,texture(normal_texture,second).rgb,blend.z)*2.0-1.0);

	float night=expedition_region_night(plane_position);
	float rain_w=expedition_region_weight(plane_position,3);
	vec3 reg_sun=expedition_region_sun(plane_position);
	vec3 reg_amb=expedition_region_ambient(plane_position);
	vec3 horizon=mix(biome_horizon[int(blend.x)],biome_horizon[int(blend.y)],blend.z);

	// Per-region lighting: crisp sunlit pigment by day, luminous moonlit indigo/ember grade by night.
	vec3 lit_full=expedition_lit(art.rgb,plane_position,normal,0.0);
	float grade_mix=mix(0.46,0.88,night);
	vec3 lit=mix(art.rgb,lit_full,grade_mix);

	// Preserve glowing lava / shrine lantern accents painted into volcanic or night panoramas.
	float warm_glow=smoothstep(0.76,0.92,art.r)*smoothstep(0.36,0.72,art.g)*(1.0-smoothstep(0.42,0.68,art.b));
	lit=mix(lit,art.rgb*1.18+vec3(0.14,0.07,0.02),warm_glow*night*0.85);

	// Gentle moon/sun ridge rim so mountain silhouettes stay crisp at night.
	float up_rim=max(0.0,dot(normal,normalize(vec3(-0.3,-0.8,0.5))));
	lit+=reg_sun*up_rim*night*0.09;

	// Subtle water shimmer on rivers/pools.
	float wet=step(art.r*1.06,art.b)*step(art.r*1.08,art.g);
	float ripple=pow(max(0.0,sin(uv.y*740.0-clock_seconds*3.1+uv.x*90.0)),20.0);
	lit+=reg_sun*ripple*wet*(0.045+night*0.03);

	// Atmospheric depth mist harmonizing with the region's true horizon color.
	float haze=0.10+uv.y*0.04+rain_w*0.14+0.008*sin(clock_seconds*.13+uv.x*6.0);
	vec3 fog=mix(horizon,reg_amb*0.95,night*0.35);
	COLOR=vec4(mix(lit,fog,clamp(haze,0.0,0.34)),art.a);
}
