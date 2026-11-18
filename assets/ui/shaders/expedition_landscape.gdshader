shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform vec2 extent=vec2(800,600);
uniform vec3 region_tint=vec3(.46,.62,.49);
uniform vec2 focus_point=vec2(-2.0);
uniform float focus_active=0.0;
float sky_hash(vec2 p) {return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float sky_noise(vec2 p) {
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(sky_hash(i),sky_hash(i+vec2(1,0)),f.x),mix(sky_hash(i+vec2(0,1)),sky_hash(i+vec2(1)),f.x),f.y);
}
void fragment() {
 vec2 p=vec2(camera_x+UV.x*extent.x,UV.y*extent.y);
 vec3 blend=expedition_biome_pair(p);
 vec3 zenith=mix(biome_zenith[int(blend.x)],biome_zenith[int(blend.y)],blend.z);
 vec3 horizon=mix(biome_horizon[int(blend.x)],biome_horizon[int(blend.y)],blend.z);
 vec3 sky=mix(zenith,horizon,smoothstep(0.0,1.0,UV.y));
 float cloud=sky_noise(vec2((p.x*.16-clock_seconds*1.8)/130.0,UV.y*3.3));
 sky=mix(sky,vec3(.85,.86,.80),smoothstep(.48,.76,cloud)*.18);
 float sunlight=exp(-dot((UV-vec2(.28,.1))*vec2(2,.8),(UV-vec2(.28,.1))*vec2(2,.8))*3.0);
 sky+=vec3(.035,.024,.009)*sunlight;
 COLOR=vec4(sky,1);
}
