shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D normal_texture : filter_nearest, repeat_disable;
varying vec2 plane_position;
vec2 atlas_uv(vec2 uv,float row) {
 return vec2(clamp(uv.x,.0007,.9993),(row+clamp(uv.y,.0014,.9986))/float(biome_count));
}
float panorama_u(float region) {
 float origin=biome_origins[int(region)];
 float travel=(plane_position.x-origin-(camera_x-origin)*.26)/1024.0;
 return 1.0-abs(fract(travel*.5)*2.0-1.0);
}
void vertex() {
 plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
}
void fragment() {
 vec3 blend=expedition_biome_pair(plane_position);
	// Mirrored world coordinates keep a crisp 384x192 War-Table relief grid and no exposed tile seam.
	vec2 uv=(floor(vec2(panorama_u(blend.x),UV.y)*vec2(384.0,192.0))+0.5)/vec2(384.0,192.0);
	vec2 uv_b=(floor(vec2(panorama_u(blend.y),UV.y)*vec2(384.0,192.0))+0.5)/vec2(384.0,192.0);
	vec2 first=atlas_uv(uv,blend.x),second=atlas_uv(uv_b,blend.y);
	vec4 original=mix(texture(TEXTURE,first),texture(TEXTURE,second),blend.z);
	float foliage=step(original.r*.92,original.g)*step(original.b*1.18,original.g);
	float gust=floor(expedition_gust(plane_position)*.7+.5);
	uv.x+=gust*(1.0/384.0)*foliage*(1.0-smoothstep(.15,.85,uv.y));
	uv_b.x+=gust*(1.0/384.0)*foliage*(1.0-smoothstep(.15,.85,uv_b.y));
 first=atlas_uv(uv,blend.x);second=atlas_uv(uv_b,blend.y);
 vec4 a=texture(TEXTURE,first),b=texture(TEXTURE,second);
 float alpha=mix(a.a,b.a,blend.z);
 if(alpha<.01)discard;
 vec4 art=vec4(mix(a.rgb*a.a,b.rgb*b.a,blend.z)/max(alpha,.001),alpha);
 vec3 normal=normalize(mix(texture(normal_texture,first).rgb,texture(normal_texture,second).rgb,blend.z)*2.0-1.0);
 vec3 lit=mix(art.rgb,expedition_lit(art.rgb,plane_position,normal,0.0),0.48);
 float wet=step(art.r*1.06,art.b)*step(art.r*1.08,art.g);
 float ripple=pow(max(0.0,sin(uv.y*740.0-clock_seconds*3.1+uv.x*90.0)),20.0);
 lit+=sun_color*ripple*wet*.045;
 float haze=.10+uv.y*.03+.010*sin(clock_seconds*.13+uv.x*6.0);
 vec3 fog=mix(vec3(.94,.90,.80),mix(biome_horizon[int(blend.x)],biome_horizon[int(blend.y)],blend.z),.42);
 COLOR=vec4(mix(lit,fog,haze),art.a);
}
