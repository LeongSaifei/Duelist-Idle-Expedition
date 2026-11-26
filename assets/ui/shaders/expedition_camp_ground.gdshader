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
 vec2 raw_uv=vec2(fract(UV.x/768.0),clamp(UV.y/384.0,.005,.995));
 // Crisp 384x192 ukiyo-e washi cartographic lower scroll.
 vec2 uv=(floor(raw_uv*vec2(384.0,192.0))+0.5)/vec2(384.0,192.0);
 vec2 first=vec2(uv.x,(blend.x+uv.y)/float(biome_count));
 vec2 second=vec2(uv.x,(blend.y+uv.y)/float(biome_count));
 vec3 map_col=mix(texture(strata_atlas,first).rgb,texture(strata_atlas,second).rgb,blend.z);
 vec3 normal=mix(texture(strata_normals,first).rgb,texture(strata_normals,second).rgb,blend.z);
 normal=normalize(normal*2.0-1.0);
 float edge=1.0-smoothstep(2.0,10.0,UV.y);
 // Preserve warm golden-washi parchment brightness while adding gentle tabletop depth near the bottom rail.
 vec3 warm_lit=mix(map_col,expedition_lit(map_col,plane_position,normal,0.0),0.36);
 warm_lit*=1.0-smoothstep(120.0,320.0,UV.y)*0.10;
 vec3 base=mix(warm_lit,ground_tint.rgb,edge*0.14);
 COLOR=vec4(base,ground_tint.a);
}
