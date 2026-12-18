shader_type canvas_item;
render_mode unshaded;
#include "res://assets/expedition/shaders/expedition_lighting.gdshaderinc"
uniform vec2 extent=vec2(800,600);
uniform vec3 region_tint=vec3(.46,.62,.49);
uniform vec2 focus_point=vec2(-2.0);
uniform float focus_active=0.0;

float sky_hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}

float sky_noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(sky_hash(i),sky_hash(i+vec2(1,0)),f.x),mix(sky_hash(i+vec2(0,1)),sky_hash(i+vec2(1,1)),f.x),f.y);
}

void fragment() {
	vec2 p=vec2(camera_x+UV.x*extent.x,UV.y*extent.y);
	vec3 blend=expedition_biome_pair(p);
	vec3 zenith=mix(biome_zenith[int(blend.x)],biome_zenith[int(blend.y)],blend.z);
	vec3 horizon=mix(biome_horizon[int(blend.x)],biome_horizon[int(blend.y)],blend.z);
	float night=expedition_blend_night(blend);
	float rain_w=expedition_blend_weight(blend,3);
	float fungal_w=expedition_blend_weight(blend,4);
	float crystal_w=expedition_blend_weight(blend,5);
	float blizzard_w=expedition_blend_weight(blend,7);
	float basalt_w=expedition_blend_weight(blend,8);
	float ashen_w=expedition_blend_weight(blend,9);
	float ember_w=clamp(basalt_w+ashen_w,0.0,1.0);
	float day_w=1.0-smoothstep(0.14,0.52,night);
	float night_w=smoothstep(0.52,0.82,night);
	float dusk_w=smoothstep(0.18,0.42,night)*(1.0-smoothstep(0.60,0.86,night));

	// Authentic woodblock sky bokashi: luminous and distinct per biome & time-of-day.
	vec3 sky=mix(zenith,horizon,pow(clamp(UV.y/0.76,0.0,1.0),0.88));

	// Subtle handmade washi paper fiber texture.
	float fiber=sky_hash(floor(p));
	sky+=vec3(.011,.009,.006)*(step(.96,fiber)-step(fiber,.04))*(0.45+0.55*day_w);

	// Soft drifting woodblock clouds tinted by weather & time-of-day.
	float cloud_speed=1.4+rain_w*3.4+blizzard_w*6.0+ember_w*2.2;
	float cloud=sky_noise(vec2((p.x*.11-clock_seconds*cloud_speed)/150.0,UV.y*3.2))*.66
	           +sky_noise(vec2((p.x*.24-clock_seconds*cloud_speed*1.6)/150.0,UV.y*6.4))*.34;
	vec3 cloud_col=mix(vec3(.99,.96,.89),horizon*1.12,0.42+night*0.38);
	cloud_col=mix(cloud_col,vec3(.30,.40,.42),rain_w*0.72);
	cloud_col=mix(cloud_col,vec3(.24,.12,.12),ashen_w*0.80);
	float cloud_alpha=(0.24+rain_w*0.34+blizzard_w*0.28+ember_w*0.24-night_w*0.08)*smoothstep(.46-rain_w*0.14-blizzard_w*0.12,.76,cloud)*(1.0-smoothstep(.30,.68,UV.y));
	sky=mix(sky,cloud_col,clamp(cloud_alpha,0.0,0.62));

	// EXTREME Ch3 Stormy Rain Sky: heavy brooding rain-sheets + periodic distant sheet-lightning flash!
	if(rain_w>0.01) {
		float sheet=sky_noise(vec2((p.x*0.045+UV.y*48.0-clock_seconds*2.8),UV.y*2.0));
		sky=mix(sky,vec3(.34,.45,.47),rain_w*0.26*(0.45+0.55*sheet));
		float cycle=fract(clock_seconds*.145);
		float flash=exp(-pow((cycle-.12)*38.0,2.0))+0.65*exp(-pow((cycle-.165)*46.0,2.0));
		float bolt_zone=exp(-pow((UV.x-.62)*4.2,2.0))*(1.0-smoothstep(.08,.56,UV.y));
		sky+=vec3(.74,.90,.98)*flash*rain_w*(0.28+0.42*bolt_zone);
	}

	// EXTREME Ch5 Crystal Cavern: shimmering celestial aurora / prism ribbons arcing overhead!
	if(crystal_w>0.01) {
		float ribbon1=exp(-pow((UV.y-.19-sin(UV.x*5.2+clock_seconds*.55)*.055)*13.0,2.0));
		float ribbon2=exp(-pow((UV.y-.28-cos(UV.x*4.0-clock_seconds*.42)*.05)*15.0,2.0));
		float shimmer=.68+.32*sin(UV.x*18.0-clock_seconds*1.8);
		vec3 aur_col=mix(vec3(.26,.78,1.0),vec3(.62,.46,.98),sin(UV.x*3.0+clock_seconds*.3)*.5+.5);
		sky+=aur_col*(ribbon1*.34+ribbon2*.22)*shimmer*crystal_w;
	}

	// EXTREME Ch4 Fungal Cavern: pulsing bioluminescent ceiling glow
	if(fungal_w>0.01) {
		float bio=sky_noise(vec2(p.x*.012,UV.y*4.0-clock_seconds*.08));
		float pulse=.75+.25*sin(clock_seconds*1.4+UV.x*5.0);
		sky+=vec3(.12,.48,.42)*smoothstep(.45,.82,bio)*(1.0-smoothstep(.20,.65,UV.y))*pulse*fungal_w*.45;
	}

	// EXTREME Ch7 Snow Peaks Blizzard: howling wind-streaked sky squall
	if(blizzard_w>0.01) {
		float streak=sky_noise(vec2(UV.x*4.0+UV.y*12.0+clock_seconds*1.6,UV.y*14.0));
		sky=mix(sky,vec3(.88,.91,.96),blizzard_w*0.24*smoothstep(.42,.80,streak));
	}

	// Daytime warm sun glow (upper-left ukiyo-e sun).
	if(day_w>0.01) {
		vec2 sd=(UV-vec2(.22,.14))*vec2(1.65,1.0);
		float sunlight=exp(-dot(sd,sd)*2.6);
		sky+=vec3(.11,.08,.034)*sunlight*day_w*(1.0-rain_w*0.92);
	}

	// EXTREME Volcanic & Burning Fortress horizon inferno glow (pulsing with firelight!).
	if(dusk_w>0.01 || ember_w>0.01) {
		float low_band=exp(-pow((UV.y-0.46)*3.8,2.0));
		float flicker=.84+.16*sin(clock_seconds*3.8+UV.x*5.0)+.08*sin(clock_seconds*8.3+UV.x*11.0);
		vec3 glow_col=mix(vec3(.98,.58,.38),mix(vec3(.98,.42,.16),vec3(1.0,.28,.12),ashen_w),clamp(ember_w,0.0,1.0));
		sky+=glow_col*low_band*(dusk_w*0.20+basalt_w*0.30*flicker+ashen_w*0.44*flicker);
	}

	// Starry moonlit night sky: crisp 2px twinkling pixel stars + crescent/blood-amber moon!
	if(night_w>0.01) {
		vec2 star_cell=floor(vec2(camera_x*0.08+UV.x*extent.x,UV.y*extent.y)/2.0);
		float s_rand=sky_hash(star_cell*1.37+vec2(13.7,29.1));
		float sky_band=(1.0-smoothstep(0.06,0.46,UV.y))*step(0.02,UV.y);
		if(s_rand>0.9940 && sky_band>0.01) {
			float twinkle=0.58+0.42*sin(clock_seconds*(1.6+fract(s_rand*97.0)*2.4)+s_rand*62.8);
			float bright=smoothstep(0.9940,0.9994,s_rand);
			vec3 star_tint=mix(vec3(0.84,0.92,1.0),vec3(1.0,0.94,0.76),fract(s_rand*53.0));
			sky+=star_tint*(0.45+0.55*bright)*twinkle*sky_band*night_w*(1.0-ashen_w*0.55);
		}
		// Luminous Japanese ukiyo-e crescent moon (pale ivory in Ruins/Crystal, smoldering crimson-amber in Ashen Fort).
		vec2 aspect=vec2(extent.x/max(extent.y,1.0),1.0);
		vec2 moon_uv=vec2(0.73,0.16);
		vec2 md=(UV-moon_uv)*aspect;
		float dist=length(md);
		float moon_halo=exp(-dist*dist*32.0)*0.28+exp(-dist*dist*7.5)*0.14;
		vec3 moon_col=mix(vec3(0.98,0.95,0.82),vec3(1.0,0.52,0.30),clamp(ember_w*0.92,0.0,1.0));
		sky+=moon_col*moon_halo*night_w;
		float outer_disk=1.0-smoothstep(0.036,0.040,dist);
		float cut_disk=1.0-smoothstep(0.031,0.035,length(md-vec2(0.016,-0.008)));
		float crescent=clamp(outer_disk-cut_disk*0.92,0.0,1.0);
		sky=mix(sky,moon_col*1.10,crescent*night_w*0.94);
	}

	COLOR=vec4(sky,1.0);
}
