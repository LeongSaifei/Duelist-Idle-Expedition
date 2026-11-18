shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D normal_texture : filter_nearest, repeat_disable;
uniform vec2 world_foot=vec2(0.0);
uniform float art_scale=1.0;
uniform float locked=0.0;
uniform float emphasis=0.0;
uniform float selected=0.0;
uniform float press_amount=0.0;
uniform float world_x=0.0;
uniform vec4 atlas_rect=vec4(0.0,0.0,0.2,0.333333);
uniform bool foliage=false;

void fragment() {
 // Evaluate light on the native pixel centers, including at high DPI.
 vec2 pixel=floor((UV-atlas_rect.xy)/TEXTURE_PIXEL_SIZE)+vec2(.5);
 vec2 local=pixel/vec2(192.0);
 vec2 sample_uv=atlas_rect.xy+pixel*TEXTURE_PIXEL_SIZE;
 vec4 art=texture(TEXTURE,sample_uv);
 if(foliage && art.g>art.r+.015 && art.g>art.b+.010 && local.y<.62) {
  sample_uv.x+=floor(expedition_gust(world_foot+pixel*art_scale)*.8+.5)*TEXTURE_PIXEL_SIZE.x;
  art=texture(TEXTURE,clamp(sample_uv,atlas_rect.xy+TEXTURE_PIXEL_SIZE*.5,atlas_rect.xy+atlas_rect.zw-TEXTURE_PIXEL_SIZE*.5));
 }
 float grey=dot(art.rgb,vec3(.25,.60,.15));
 // Bound each sample to this cell. Sampling the built-in texture directly also
 // supports Godot's dummy renderer, which rejects sampler function arguments.
 vec2 cell_pixel=(sample_uv-atlas_rect.xy)/TEXTURE_PIXEL_SIZE;
 float west=cell_pixel.x>1.0 ? texture(TEXTURE,sample_uv-vec2(TEXTURE_PIXEL_SIZE.x,0.0)).a : 0.0;
 float north=cell_pixel.y>1.0 ? texture(TEXTURE,sample_uv-vec2(0.0,TEXTURE_PIXEL_SIZE.y)).a : 0.0;
 float east=cell_pixel.x<191.0 ? texture(TEXTURE,sample_uv+vec2(TEXTURE_PIXEL_SIZE.x,0.0)).a : 0.0;
 float south=cell_pixel.y<191.0 ? texture(TEXTURE,sample_uv+vec2(0.0,TEXTURE_PIXEL_SIZE.y)).a : 0.0;
 float rim=max(art.a-west,art.a-north);
 vec2 p=world_foot+(pixel-vec2(96.0,176.0))*art_scale;
 vec3 normal=normalize(texture(normal_texture,sample_uv).rgb*2.0-1.0);
 float height=max(0.0,(176.0-pixel.y)*art_scale);
 art.rgb=expedition_lit(art.rgb,p,normal,height);
 art.rgb*=1.0-smoothstep(.78,.92,local.y)*.12;
 art.rgb+=sun_color*.12*rim*(1.0-expedition_cloud_shadow(p,height)*.68);
 art.rgb*=1.0+selected*.08+emphasis*.04;
 art.rgb+=vec3(.12,.10,.06)*press_amount;
 vec3 dormant=mix(art.rgb,vec3(grey*.94,grey*.96,grey*.89),.70);
 art.rgb=mix(art.rgb,dormant,locked*.98);
 // A warm pixel rim follows only the silhouette, never the texture rectangle.
 float neighbor=max(max(west,north),max(east,south));
 float halo=max(0.0,neighbor-art.a)*max(selected*.40,emphasis*.22)*(1.0-locked);
 art.rgb=mix(art.rgb,vec3(1.0,.84,.49),halo);
 art.a=max(art.a,halo);
 art.a*=mix(1.0,.64,locked);
 COLOR=art;
}
