shader_type canvas_item;
render_mode unshaded;
#include "res://assets/battle/shaders/lighting.gdshaderinc"
global uniform vec2 camp_moon;
global uniform vec4 camp_phenomena;
global uniform vec2 camp_precipitation;
global uniform vec4 camp_celestial;
uniform sampler2D scroll_backdrop : filter_nearest, repeat_disable;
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
	vec2 moon_pos=vec2(mix(.14,.86,clamp(camp_celestial.z,0.0,1.0)),clamp(.38-max(camp_celestial.w,0.0)*.24,.10,.38));
	float moon_above=smoothstep(-0.04,0.06,camp_celestial.w);
	vec2 moon_axis=(scroll_uv-moon_pos)*vec2(aspect,1.0);
	float moon_distance=length(moon_axis);
	float moon_r=.026;
	float moon_disc=(1.0-smoothstep(moon_r-.002,moon_r+.0015,moon_distance))*moon_above;
	float moon_lum=clamp(camp_moon.y,0.0,1.0);
	float blood=clamp(camp_phenomena.z,0.0,1.0);
	float moon_angle=camp_moon.x*6.28318530718;
	vec2 m_uv=moon_axis/moon_r;
	float m_z=sqrt(max(0.0,1.0-dot(m_uv,m_uv)));
	float terminator=m_uv.x*sin(moon_angle)-m_z*cos(moon_angle);
	float lit_mask=smoothstep(-0.08,0.10,terminator)*moon_disc;
	float halo=exp(-moon_distance*moon_distance*68.0)*mix(0.18,1.15,moon_lum)*moon_above;
	float cloud_band=board_noise(uv*vec2(4.0,17.0)+vec2(clock_seconds*.008,0.0));
	vec3 halo_col=mix(vec3(.085,.10,.105),vec3(.24,.085,.065),blood);
	vec3 moon_col=mix(vec3(.94,.90,.75),vec3(.90,.35,.22),blood);
	vec3 dark_orb=mix(vec3(.11,.15,.22),vec3(.20,.08,.08),blood);
	night+=halo_col*halo*(.55+.45*cloud_band)*sky_visibility;
	night=mix(night,dark_orb,moon_disc*(1.0-lit_mask)*.48*sky_visibility);
	night=mix(night,moon_col,lit_mask*(.82+.14*cloud_band)*sky_visibility);
	// Subtle directional daytime solar glow following camp_celestial.xy (outdoor only via sky_visibility).
	float sun_above=smoothstep(-0.02,0.12,camp_celestial.y)*(1.0-night_mix)*sky_visibility;
	if (sun_above > 0.02) {
		vec2 sun_pos=vec2(mix(.14,.86,clamp(camp_celestial.x,0.0,1.0)),clamp(.38-max(camp_celestial.y,0.0)*.26,.09,.38));
		float s_d=length((scroll_uv-sun_pos)*vec2(aspect,1.0));
		float low_sun=1.0-smoothstep(0.08,0.55,max(camp_celestial.y,0.0));
		color+=mix(vec3(.18,.15,.08),vec3(.26,.14,.05),low_sun)*exp(-s_d*s_d*18.0)*sun_above;
	}
	color=mix(color,night,night_mix);
	// Outdoor-only subtle rainbow sheen & gentle atmospheric precipitation veil (strictly disabled in caves where sky_visibility==0).
	float rb=clamp(camp_phenomena.x,0.0,1.0)*(1.0-night_mix)*sky_visibility;
	if (rb > 0.02) {
		float rb_d=length((scroll_uv-vec2(.76,.56))*vec2(aspect*.68,1.0));
		float rb_band=(rb_d-.34)/.065;
		if (rb_band >= 0.0 && rb_band <= 1.0 && scroll_uv.y < .52) {
			float rb_fade=smoothstep(0.0,0.22,rb_band)*(1.0-smoothstep(0.78,1.0,rb_band));
			vec3 rb_col=rb_band<.33 ? mix(vec3(.92,.46,.42),vec3(.94,.78,.44),rb_band/.33) :
				(rb_band<.66 ? mix(vec3(.94,.78,.44),vec3(.48,.76,.86),(rb_band-.33)/.33) :
				mix(vec3(.48,.76,.86),vec3(.68,.54,.84),(rb_band-.66)/.34));
			color=mix(color,rb_col,rb_fade*rb*.22);
		}
	}
	float sky_rain=clamp(camp_precipitation.x/2.4,0.0,1.0)*sky_visibility;
	float sky_snow=clamp(camp_precipitation.y/2.4,0.0,1.0)*sky_visibility;
	if (sky_rain > 0.05 && scroll_uv.y < 0.55) {
		float streak=step(0.93,board_noise(vec2(scroll_uv.x*75.0+scroll_uv.y*22.0,scroll_uv.y*16.0-clock_seconds*9.0)));
		color+=vec3(0.68,0.78,0.86)*streak*sky_rain*0.12*(1.0-scroll_uv.y*1.4);
	}
	if (sky_snow > 0.05 && scroll_uv.y < 0.60) {
		float flake=step(0.955,board_noise(vec2(scroll_uv.x*42.0+sin(clock_seconds+scroll_uv.y*10.0)*0.4,scroll_uv.y*28.0-clock_seconds*2.2)));
		color+=vec3(0.92,0.95,0.98)*flake*sky_snow*0.18*(1.0-scroll_uv.y*1.2);
	}
	COLOR=vec4(color,1);
}
