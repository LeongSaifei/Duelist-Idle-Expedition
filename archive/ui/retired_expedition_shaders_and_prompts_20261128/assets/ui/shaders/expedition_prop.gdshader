shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/expedition_lighting.gdshaderinc"
uniform sampler2D normal_texture : filter_nearest, repeat_disable;
uniform vec2 cell_size=vec2(64.0);
uniform float wind_strength=1.0;
uniform float height_scale=.33;
varying vec2 plane_position;
varying vec4 primitive_tint;
void vertex() {
	plane_position=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy-map_origin+vec2(camera_x,0.0);
	primitive_tint=COLOR;
}
void fragment() {
	vec2 uv=UV;
	vec4 art=texture(TEXTURE,uv);
	vec2 pixel=mod(floor(uv/TEXTURE_PIXEL_SIZE),cell_size);
	vec2 cell=floor(uv/TEXTURE_PIXEL_SIZE/cell_size);
	float green=step(art.r*1.035,art.g)*step(art.b*.99,art.g);
	float tip=1.0-smoothstep(cell_size.y*.15,cell_size.y*.92,pixel.y);
	float shift=floor(expedition_gust(plane_position)*tip*wind_strength+.5);
	vec2 moved=uv+vec2(shift*TEXTURE_PIXEL_SIZE.x,0.0);
	vec2 low=cell*cell_size*TEXTURE_PIXEL_SIZE+TEXTURE_PIXEL_SIZE*.5;
	vec2 high=low+(cell_size-vec2(1.0))*TEXTURE_PIXEL_SIZE;
	if(green>.5)uv=clamp(moved,low,high);
	art=texture(TEXTURE,uv);
	if(art.a<.005)discard;
	vec3 normal=normalize(texture(normal_texture,uv).rgb*2.0-1.0);
	vec3 color=expedition_lit(art.rgb,plane_position,normal,max(0.0,cell_size.y-pixel.y)*height_scale);
	if(max(max(primitive_tint.r,primitive_tint.g),primitive_tint.b)<.36)color=vec3(1.0);
	COLOR=vec4(color,art.a)*primitive_tint;
}
