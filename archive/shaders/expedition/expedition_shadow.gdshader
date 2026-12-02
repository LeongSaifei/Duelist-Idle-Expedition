shader_type canvas_item;
render_mode unshaded;
#include "res://assets/expedition/shaders/expedition_lighting.gdshaderinc"
uniform vec2 world_foot=vec2(0.0);
uniform float ground_y=58.0;
uniform float extent=64.0;
uniform float opacity=.17;
varying float elevation;
void vertex() {
 float height=ground_y-VERTEX.y;
 elevation=clamp(height/max(extent,1.0),0.0,1.0);
 vec2 projection=-sun_direction.xy/max(sun_direction.z,.1);
 VERTEX.x+=height*projection.x;
 VERTEX.y=ground_y+height*projection.y;
}
void fragment() {
 float alpha=texture(TEXTURE,UV).a;
 float direct=1.0-expedition_cloud_shadow(world_foot,0.0)*.68;
 COLOR=vec4(.12,.19,.19,alpha*opacity*(1.0-elevation*.35)*direct);
}
