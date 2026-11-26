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
 vec2 p_px=floor(vec2(camera_x+UV.x*extent.x,UV.y*extent.y)/2.0)*2.0;
 vec2 p=vec2(camera_x+UV.x*extent.x,UV.y*extent.y);
 vec3 blend=expedition_biome_pair(p);
 vec3 zenith=mix(biome_zenith[int(blend.x)],biome_zenith[int(blend.y)],blend.z);
 vec3 horizon=mix(biome_horizon[int(blend.x)],biome_horizon[int(blend.y)],blend.z);
 // Warm antique golden-washi parchment sky (ukiyo-e scroll wash).
 zenith=mix(zenith,vec3(.91,.86,.75),.56);
 horizon=mix(horizon,vec3(.96,.92,.82),.68);
 float sky_band=floor(UV.y*20.0)/20.0;
 vec3 sky=mix(zenith,horizon,smoothstep(0.0,1.0,sky_band));
 // Subtle handmade washi fiber speckle + horizontal suyari-gasumi golden cloud wash.
 float fiber=sky_hash(p_px*.5);
 sky+=vec3(.018,.014,.008)*(step(.94,fiber)-step(fiber,.05));
 float cloud_band=sky_noise(vec2((p_px.x*.10-floor(clock_seconds*1.2)*.5)/150.0,floor(UV.y*14.0)/4.0));
 sky=mix(sky,vec3(.98,.94,.84),smoothstep(.56,.72,cloud_band)*.26*(1.0-smoothstep(.24,.64,UV.y)));
 float sunlight=exp(-dot((UV-vec2(.22,.14))*vec2(1.7,.95),(UV-vec2(.22,.14))*vec2(1.7,.95))*2.4);
 sky+=vec3(.052,.036,.014)*sunlight;
 COLOR=vec4(sky,1);
}
