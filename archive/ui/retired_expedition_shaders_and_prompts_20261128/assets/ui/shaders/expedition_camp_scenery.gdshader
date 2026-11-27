shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform float atmosphere=0.0;
uniform float foliage=0.0;
varying vec2 plane_position;
varying vec4 vertex_tint;
void vertex() {
 plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
 vertex_tint=COLOR;
}
void fragment() {
 vec2 uv=UV;
 vec4 original=texture(TEXTURE,uv);
 float tips=1.0-smoothstep(.35,.92,uv.y);
 float plant=step(original.r*.95,original.g)*step(original.b*1.1,original.g);
 uv.x+=floor(expedition_gust(plane_position)*tips*.75+.5)*TEXTURE_PIXEL_SIZE.x*plant*foliage;
 vec4 art=texture(TEXTURE,uv);
 if(art.a<.01)discard;
 // Native camp frames supply their own delicate color clusters and motion.
 float leaf=step(art.b*1.25,art.g)*smoothstep(.25,.55,art.g);
 float luma=dot(art.rgb,vec3(.299,.587,.114));
 vec3 albedo=mix(art.rgb,vec3(.87,.96,.80)*luma,leaf*foliage*.80);
 vec3 lit=expedition_lit(albedo,plane_position,vec3(0,0,1),0.0);
 lit=mix(lit,vec3(.62,.69,.68),atmosphere);
 COLOR=vec4(lit,art.a)*vertex_tint;
}
