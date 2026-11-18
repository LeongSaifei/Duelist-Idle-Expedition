shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D normal_texture : filter_nearest, repeat_disable;
uniform sampler2D water_mask : filter_nearest, repeat_disable;
uniform float layer_role=0.0;
uniform float parallax=.2;
uniform float wind_strength=0.0;
uniform float repeat_x=1.0;
varying vec2 plane_position;
varying vec4 vertex_tint;
void vertex() {
	plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
	vertex_tint=COLOR;
}
void fragment() {
	vec2 uv=UV;
	if(layer_role>2.5 && layer_role<3.5)uv.x=fract(uv.x*repeat_x-clock_seconds*wind_velocity.x*.001+camera_x*.00005);
	vec4 original=texture(TEXTURE,uv);
	float green=step(original.r*1.035,original.g)*step(original.b*.99,original.g);
	if(layer_role>.5 && layer_role<1.5)green*=1.0-texture(TEXTURE,uv-vec2(0.0,TEXTURE_PIXEL_SIZE.y*2.0)).a;
	float tip=1.0-smoothstep(.54,.98,uv.y);
	if(wind_strength>0.0 && green>.5)uv.x+=floor(expedition_gust(plane_position)*tip*wind_strength+.5)*TEXTURE_PIXEL_SIZE.x;
	vec4 art=texture(TEXTURE,uv);
	if(art.a<.01)discard;
	vec3 normal=normalize(texture(normal_texture,uv).rgb*2.0-1.0);
	vec3 lit=expedition_lit(art.rgb,plane_position,normal,0.0);
	if(layer_role<.5) {
		// Mountains move by camera parallax and changing atmosphere, never rubber deformation.
		float haze=.04+.025*sin(clock_seconds*.15+UV.y*8.0);
		lit=mix(lit,vec3(.77,.83,.81),haze);
	}
	if(layer_role>2.5 && layer_role<3.5)lit=mix(art.rgb,lit,.24);
	if(layer_role>3.5) {
		float wet=texture(water_mask,UV).r;
		float ripple=sin(uv.y*440.0+uv.x*95.0-clock_seconds*3.1);
		vec3 ripple_normal=normalize(vec3(cos(uv.y*440.0-clock_seconds*3.1)*.17,sin(uv.x*95.0-clock_seconds*2.2)*.20,1.0));
		vec3 water=expedition_lit(art.rgb,plane_position,ripple_normal,0.0);
		float spec=pow(max(0.0,dot(reflect(-normalize(sun_direction),ripple_normal),vec3(0,0,1))),28.0);
		water+=sun_color*(spec*.26+pow(max(ripple,0.0),18.0)*.11);
		lit=mix(lit,water,wet);
	}
	COLOR=vec4(lit,art.a)*vertex_tint;
	if(layer_role>2.5 && layer_role<3.5) {
		vec3 blend=expedition_biome_pair(plane_position);
		float left_cave=step(3.5,blend.x)*(1.0-step(5.5,blend.x));
		float right_cave=step(3.5,blend.y)*(1.0-step(5.5,blend.y));
		COLOR.a*=1.0-mix(left_cave,right_cave,blend.z);
	}
}
