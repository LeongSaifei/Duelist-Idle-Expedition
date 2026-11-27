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
	// Evaluate light on native pixel centers, including at high DPI.
	vec2 pixel=floor((UV-atlas_rect.xy)/TEXTURE_PIXEL_SIZE)+vec2(.5);
	vec2 local=pixel/vec2(192.0);
	vec2 sample_uv=atlas_rect.xy+pixel*TEXTURE_PIXEL_SIZE;
	vec4 art=texture(TEXTURE,sample_uv);
	if(foliage && art.g>art.r+.015 && art.g>art.b+.010 && local.y<.62) {
		sample_uv.x+=floor(expedition_gust(world_foot+pixel*art_scale)*.8+.5)*TEXTURE_PIXEL_SIZE.x;
		art=texture(TEXTURE,clamp(sample_uv,atlas_rect.xy+TEXTURE_PIXEL_SIZE*.5,atlas_rect.xy+atlas_rect.zw-TEXTURE_PIXEL_SIZE*.5));
	}
	vec3 raw_rgb=art.rgb;
	float grey=dot(raw_rgb,vec3(.25,.60,.15));

	vec2 cell_pixel=(sample_uv-atlas_rect.xy)/TEXTURE_PIXEL_SIZE;
	vec2 px=TEXTURE_PIXEL_SIZE;
	float west=cell_pixel.x>1.0 ? texture(TEXTURE,sample_uv-vec2(px.x,0.0)).a : 0.0;
	float north=cell_pixel.y>1.0 ? texture(TEXTURE,sample_uv-vec2(0.0,px.y)).a : 0.0;
	float east=cell_pixel.x<191.0 ? texture(TEXTURE,sample_uv+vec2(px.x,0.0)).a : 0.0;
	float south=cell_pixel.y<191.0 ? texture(TEXTURE,sample_uv+vec2(0.0,px.y)).a : 0.0;
	float nw=(cell_pixel.x>1.0 && cell_pixel.y>1.0) ? texture(TEXTURE,sample_uv+vec2(-px.x,-px.y)).a : 0.0;
	float ne=(cell_pixel.x<191.0 && cell_pixel.y>1.0) ? texture(TEXTURE,sample_uv+vec2(px.x,-px.y)).a : 0.0;
	float sw=(cell_pixel.x>1.0 && cell_pixel.y<191.0) ? texture(TEXTURE,sample_uv+vec2(-px.x,px.y)).a : 0.0;
	float se=(cell_pixel.x<191.0 && cell_pixel.y<191.0) ? texture(TEXTURE,sample_uv+vec2(px.x,px.y)).a : 0.0;
	float west2=cell_pixel.x>2.0 ? texture(TEXTURE,sample_uv-vec2(px.x*2.0,0.0)).a : 0.0;
	float north2=cell_pixel.y>2.0 ? texture(TEXTURE,sample_uv-vec2(0.0,px.y*2.0)).a : 0.0;
	float east2=cell_pixel.x<190.0 ? texture(TEXTURE,sample_uv+vec2(px.x*2.0,0.0)).a : 0.0;
	float south2=cell_pixel.y<190.0 ? texture(TEXTURE,sample_uv+vec2(0.0,px.y*2.0)).a : 0.0;

	float rim=max(art.a-west,art.a-north);
	vec2 p=world_foot+(pixel-vec2(96.0,176.0))*art_scale;
	vec3 normal=normalize(texture(normal_texture,sample_uv).rgb*2.0-1.0);
	float height=max(0.0,(176.0-pixel.y)*art_scale);
	float night=expedition_region_night(p);
	vec3 reg_sun=expedition_region_sun(p);

	// Detect self-luminous warm pixels (lanterns, glowing windows, flames, gold)
	// and bioluminescent cool pixels (glowing fungi & crystals) so they shine at night.
	float warm_glow=smoothstep(0.76,0.92,raw_rgb.r)*smoothstep(0.40,0.74,raw_rgb.g)*(1.0-smoothstep(0.56,0.82,raw_rgb.b));
	float hot_core=smoothstep(0.92,0.99,raw_rgb.r)*smoothstep(0.84,0.96,raw_rgb.g)*smoothstep(0.52,0.82,raw_rgb.b);
	float cool_glow=smoothstep(0.56,0.86,raw_rgb.b)*smoothstep(0.62,0.90,raw_rgb.g)*(1.0-smoothstep(0.46,0.68,raw_rgb.r));
	float emissive=clamp(max(max(warm_glow,hot_core),cool_glow*0.85),0.0,1.0)*(1.0-locked*0.80);

	// Strong foreground pigment separation: keep stage landmarks crisper and more saturated
	// than the softer atmospheric landscape behind them.
	vec3 lit=expedition_lit(raw_rgb,p,normal,height);
	vec3 vivid=clamp(mix(vec3(grey),raw_rgb,1.16),0.0,1.0);
	vec3 night_floor=vivid*(0.76+0.14*selected+0.10*emphasis);
	vec3 day_body=mix(vivid,lit,0.28);
	vec3 night_body=max(lit*1.20,night_floor*mix(vec3(1.0),expedition_region_ambient(p)*1.55,0.65));
	vec3 body=mix(day_body,night_body,night);
	body*=1.0-smoothstep(.82,.96,local.y)*.08;
	body+=reg_sun*(0.16+night*0.14)*rim*(1.0-expedition_cloud_shadow(p,height)*.45);

	// Restore & boost warm lantern/window/crystal glow.
	vec3 glow_col=raw_rgb*(1.14+night*0.26)+vec3(0.18,0.11,0.03)*(warm_glow+hot_core)*(0.28+night*0.90);
	art.rgb=min(mix(body,glow_col,emissive),vec3(1.0));

	art.rgb=min(art.rgb*(1.04+selected*.09+emphasis*.07),vec3(1.0));
	art.rgb+=vec3(.12,.10,.06)*press_amount;

	// Locked landmarks read as crisp matte carved stone instead of washed-out ghosts.
	vec3 dormant=mix(art.rgb,vec3(grey*.84,grey*.85,grey*.81),.62);
	art.rgb=mix(art.rgb,dormant,locked*.92);

	// Always-on ukiyo-e paper/moonlight key-plate separation contour around the landmark silhouette
	// so every stage icon pops cleanly over hills, rivers, trees, snow, and night skies.
	float ring1=max(max(west,north),max(east,south));
	float ring_diag=max(max(nw,ne),max(sw,se));
	float ring2=max(max(west2,north2),max(east2,south2));
	float edge1=max(0.0,max(ring1,ring_diag*0.85)-art.a);
	float edge2=max(0.0,ring2-max(art.a,ring1));

	vec3 base_halo_col=mix(vec3(0.99,0.96,0.88),vec3(0.96,0.89,0.72),night);
	float base_a1=mix(0.66,0.58,night)*mix(1.0,0.34,locked);
	float base_a2=mix(0.24,0.22,night)*mix(1.0,0.16,locked);

	float focus_strength=max(selected,emphasis*0.85)*(1.0-locked);
	vec3 focus_col=mix(vec3(1.0,0.84,0.40),vec3(1.0,0.90,0.52),night);
	vec3 halo_col=mix(base_halo_col,focus_col,focus_strength);
	float halo_a=max(edge1*mix(base_a1,0.96,focus_strength),edge2*mix(base_a2,0.56,focus_strength));

	if(art.a<0.5 && halo_a>0.01) {
		art.rgb=halo_col;
		art.a=halo_a;
	} else {
		art.a*=mix(1.0,.80,locked);
	}
	COLOR=art;
}
