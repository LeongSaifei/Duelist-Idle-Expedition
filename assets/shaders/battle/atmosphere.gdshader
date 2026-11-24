shader_type canvas_item;
render_mode unshaded;
#include "res://assets/shaders/battle/lighting.gdshaderinc"
uniform sampler2D scroll_backdrop : filter_linear, repeat_disable;
uniform vec2 view_size=vec2(1440,1080);
uniform bool painted_landscape=false;
uniform float sky_visibility=1.0;
varying vec2 scroll_uv;
void vertex() { scroll_uv=VERTEX/max(view_size,vec2(1)); board_position=(VERTEX-board_origin)/max(cell_size,.01); }
void fragment() {
	// Cover the viewport without extending clamped edge pixels into horizontal stripes.
	float aspect=view_size.x/max(view_size.y,1.0);
	vec2 cover=aspect>1.5 ? vec2(1.0,1.5/aspect) : vec2(aspect/1.5,1.0);
	vec2 camera=(board_origin+map_size*cell_size*.5-view_size*.5)/max(view_size,vec2(1));
	vec2 uv=(scroll_uv-.5)*cover+.5+clamp(camera,vec2(-.6),vec2(.6))*.035;
	vec3 paper=vec3(.909804,.874510,.784314);
	vec3 wash=texture(scroll_backdrop,clamp(uv,vec2(0),vec2(1))).rgb;
	float pigment=painted_landscape ? mix(.97,.83,sky_visibility) : .65;
	vec3 color=mix(paper,wash,pigment);
	float drift=board_noise(board_position*vec2(.24,.7)+vec2(clock_seconds*.012,0));
	float cloud=exp(-pow((scroll_uv.y-.87-drift*.10)*12.0,2.0));
	color=mix(color,vec3(.956863,.933333,.858824),cloud*.22*sky_visibility);
	float sun=exp(-dot((scroll_uv-vec2(.24,.16))*vec2(1.3,1.6),(scroll_uv-vec2(.24,.16))*vec2(1.3,1.6))*4.0);
	color=mix(color,vec3(1.0,.963,.864),sun*.10*sky_visibility);
	float vignette=smoothstep(.25,.90,length((scroll_uv-.5)*vec2(1,.85)));
	color*=1.0-vignette*.055;
	// Low-angle light catches pale ridges; the shaded valleys retain local pigment.
	float relief=smoothstep(.23,.86,dot(wash,vec3(.30,.59,.11)));
	float grazing=(1.0-smoothstep(.36,1.45,key_elevation))*relief;
	color*=mix(ambient_color,vec3(1.0),.22);
	color+=key_color*key_strength*(.08+.30*grazing)*(.40+.60*sun)*sky_visibility;
	float horizon=exp(-pow((scroll_uv.y-.39)*4.7,2.0));
	float low_light=(1.0-smoothstep(.36,1.45,key_elevation))*(1.0-night_mix);
	color=mix(color,key_color,sky_visibility*horizon*low_light*relief*.14);
	// In enclosed halls the lit rock near the opening carries the time of day.
	float opening=exp(-pow((uv.x-.27-uv.y*.16)*3.2,2.0))*relief;
	color+=key_color*opening*key_strength*.45*(1.0-sky_visibility);
	float luminance=dot(color,vec3(.3,.59,.11));
	float ridge=smoothstep(.42,.88,luminance);
	vec3 night=wash*ambient_color*(.33+.22*ridge);
	night+=key_color*(.045+.095*ridge);
	night*=.86+.14*scroll_uv.y;
	vec2 moon_axis=(scroll_uv-vec2(.19,.20))*vec2(aspect,1.0);
	float moon_distance=length(moon_axis);
	float halo=exp(-moon_distance*moon_distance*68.0);
	float cloud_band=board_noise(uv*vec2(4.0,17.0)+vec2(clock_seconds*.008,0.0));
	night+=vec3(.085,.10,.105)*halo*(.55+.45*cloud_band)*sky_visibility;
	night=mix(night,vec3(.94,.90,.75), (1.0-smoothstep(.024,.027,moon_distance))*(.78+.16*cloud_band)*sky_visibility);
	color=mix(color,night,night_mix);
	float border=min(min(scroll_uv.x,1.0-scroll_uv.x),min(scroll_uv.y,1.0-scroll_uv.y));
	color=mix(color,vec3(.658824,.588235,.478431),(1.0-smoothstep(.002,.004,border))*.25);
	COLOR=vec4(color,1);
}
