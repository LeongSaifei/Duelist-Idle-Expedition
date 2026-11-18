shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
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
 vec2 uv=vec2(fract(UV.x/768.0),clamp(UV.y/384.0,.005,.995));
 vec2 first=vec2(uv.x,(blend.x+uv.y)/float(biome_count));
 vec2 second=vec2(uv.x,(blend.y+uv.y)/float(biome_count));
 vec3 rock=mix(texture(strata_atlas,first).rgb,texture(strata_atlas,second).rgb,blend.z);
 vec3 normal=mix(texture(strata_normals,first).rgb,texture(strata_normals,second).rgb,blend.z);
 normal=normalize(normal*2.0-1.0);
 float edge=1.0-smoothstep(2.0,17.0,UV.y);
 rock=mix(vec3(.36,.40,.39),rock,.84);
 rock*=1.0-smoothstep(50.0,230.0,UV.y)*.18;
 vec3 base=mix(rock,ground_tint.rgb,edge*.22);
 COLOR=vec4(expedition_lit(base,plane_position,normal,0.0),ground_tint.a);
}
