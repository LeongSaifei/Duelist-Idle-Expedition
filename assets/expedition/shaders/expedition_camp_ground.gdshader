shader_type canvas_item;
render_mode unshaded;
#include "res://assets/expedition/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D strata_atlas : filter_nearest, repeat_disable;
uniform sampler2D strata_normals : filter_nearest, repeat_disable;
varying vec2 plane_position;
varying vec4 ground_tint;

void vertex() {
	plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
	ground_tint=COLOR;
}

void fragment() {
	vec3 blend=expedition_biome_pair(plane_position);
	// Native full-resolution 768x384 cartographic lower scroll.
	vec2 uv=vec2(fract(UV.x/768.0),clamp(UV.y/384.0,.003,.997));
	vec2 first=vec2(uv.x,(blend.x+uv.y)/float(biome_count));
	vec2 second=vec2(uv.x,(blend.y+uv.y)/float(biome_count));
	vec3 map_col=mix(texture(strata_atlas,first).rgb,texture(strata_atlas,second).rgb,blend.z);
	vec3 normal=normalize(mix(texture(strata_normals,first).rgb,texture(strata_normals,second).rgb,blend.z)*2.0-1.0);

	float night=expedition_region_night(plane_position);
	float rain_w=expedition_region_weight(plane_position,3);
	vec3 lit_col=expedition_lit(map_col,plane_position,normal,0.0);

	// By day: luminous warm Echizen-washi scroll.
	// By rain: mist-cooled celadon scroll.
	// By night/dusk: authentic indigo-dyed / twilight-smoked Japanese scroll (clear, never muddy black).
	float grade_mix=mix(0.30,0.88,night);
	vec3 graded=mix(map_col,lit_col,grade_mix);
	if(rain_w>0.01) {
		graded=mix(graded,graded*vec3(0.88,0.95,0.96),rain_w*0.55);
	}
	// Preserve warm molten/crimson accents painted into volcanic ground rivers.
	float ember_paint=smoothstep(0.75,0.92,map_col.r)*smoothstep(0.32,0.70,map_col.g)*(1.0-smoothstep(0.40,0.65,map_col.b));
	graded=mix(graded,map_col*1.12+vec3(0.10,0.04,0.0),ember_paint*night*0.80);

	graded*=1.0-smoothstep(140.0,360.0,UV.y)*(0.09+night*0.07);
	float edge=1.0-smoothstep(2.0,10.0,UV.y);
	vec3 base=mix(graded,ground_tint.rgb*(1.0-night*0.45),edge*0.14);
	COLOR=vec4(base,ground_tint.a);
}
