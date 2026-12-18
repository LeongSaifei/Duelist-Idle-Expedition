shader_type canvas_item;
render_mode unshaded;
#include "res://assets/expedition/shaders/expedition_lighting.gdshaderinc"
uniform vec2 extent=vec2(1120.0,700.0);

float hash(vec2 p) {return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float fbm(vec2 p) {
	return noise(p)*.60+noise(p*2.03)*.27+noise(p*4.07)*.13;
}

void fragment() {
	float t=clock_seconds;
	vec2 wp=vec2(camera_x+UV.x*extent.x,UV.y*extent.y);
	vec3 blend=expedition_biome_pair(wp);
	float w_rain=expedition_blend_weight(blend,3);
	float w_fungal=expedition_blend_weight(blend,4);
	float w_crystal=expedition_blend_weight(blend,5);
	float w_frost=expedition_blend_weight(blend,6);
	float w_blizzard=expedition_blend_weight(blend,7);
	float w_basalt=expedition_blend_weight(blend,8);
	float w_ashen=expedition_blend_weight(blend,9);
	float w_ruins=expedition_blend_weight(blend,2);
	float w_autumn=expedition_blend_weight(blend,1);
	float w_fire=clamp(w_basalt+w_ashen,0.0,1.0);

	// Base valley mist (gentle in temperate zones)
	vec2 flow=UV*vec2(5.4,3.4)+vec2(-t*.014-camera_x*.00045,t*.003);
	float billow=fbm(flow);
	float near_cloud=smoothstep(.28,.70,billow)*smoothstep(.74,1.08,UV.y);
	float sides=pow(abs(UV.x-.5)*2.0,2.6);
	float side_cloud=smoothstep(.38,.76,billow)*sides*smoothstep(.22,.85,UV.y)*.36;
	float valley=exp(-pow((UV.y-.67-noise(flow*.7)*.10)*16.0,2.0))*smoothstep(.40,.73,billow);

	vec3 mist_col=vec3(.74,.80,.78);
	float alpha=near_cloud*.07+side_cloud*.045+valley*.035;

	// Warm amber afternoon dust haze in Ch1 Autumn Highland
	if(w_autumn>0.01) {
		mist_col=mix(mist_col,vec3(.92,.74,.48),w_autumn*.75);
		alpha+=w_autumn*near_cloud*.06;
	}

	// Cool silver nocturnal perimeter atmosphere in Ch2 Moonlit Ruins
	if(w_ruins>0.01) {
		float vig=smoothstep(0.32,0.98,length((UV-vec2(.5,.52))*vec2(1.15,1.05)));
		mist_col=mix(mist_col,vec3(.14,.22,.42),w_ruins*.68);
		alpha+=w_ruins*(vig*.15+valley*.06);
	}

	// EXTREME Ch3 Torrential Rain: fast diagonal storm squall mist + dark thunderhead edge vignette + sheet lightning!
	if(w_rain>0.01) {
		vec2 squall_uv=UV*vec2(4.2,2.6)+vec2(t*.16+UV.y*.55-camera_x*.0005,-t*.06);
		float squall=fbm(squall_uv);
		float storm_vig=smoothstep(0.28,0.96,length((UV-vec2(.5,.56))*vec2(1.1,1.1)));
		float cycle=fract(t*.145);
		float flash=(exp(-pow((cycle-.12)*38.0,2.0))+0.65*exp(-pow((cycle-.165)*46.0,2.0)))*w_rain;
		vec3 rain_col=mix(vec3(.24,.36,.38),vec3(.78,.90,.92),clamp(squall*.65+flash*.85,0.0,1.0));
		mist_col=mix(mist_col,rain_col,w_rain*.90);
		alpha+=w_rain*(smoothstep(.34,.78,squall)*.18+storm_vig*.18+flash*.16);
	}

	// EXTREME Ch4 Fungal Cavern: thick swirling toxic-emerald bioluminescent spore miasma
	if(w_fungal>0.01) {
		vec2 miasma_uv=UV*vec2(4.6,3.0)+vec2(-t*.032-camera_x*.0005,t*.022);
		float miasma=fbm(miasma_uv);
		float floor_fog=smoothstep(.46,1.02,UV.y)*smoothstep(.26,.74,miasma);
		float cave_vig=smoothstep(0.30,0.96,length((UV-vec2(.5,.54))*vec2(1.15,1.08)));
		float pulse=.80+.20*sin(t*1.6+UV.x*4.0);
		vec3 spore_col=mix(vec3(.08,.24,.24),vec3(.26,.82,.70),floor_fog*.65*pulse);
		mist_col=mix(mist_col,spore_col,w_fungal*.92);
		alpha+=w_fungal*(floor_fog*.24+cave_vig*.22);
	}

	// EXTREME Ch5 Crystal Cavern: frigid sapphire resonance + shimmering aurora-cyan veil
	if(w_crystal>0.01) {
		float wave=sin(UV.x*9.0+t*.8+noise(UV*3.0)*2.4)*.5+.5;
		float prism=smoothstep(.45,.90,wave)*(1.0-smoothstep(.15,.72,UV.y));
		float cave_vig=smoothstep(0.32,0.98,length((UV-vec2(.5,.52))*vec2(1.15,1.08)));
		vec3 crys_col=mix(vec3(.10,.20,.40),vec3(.48,.82,1.0),prism*.65);
		mist_col=mix(mist_col,crys_col,w_crystal*.88);
		alpha+=w_crystal*(prism*.16+cave_vig*.18);
	}

	// Ch6 Frostwood: crisp icy blue ground chill
	if(w_frost>0.01) {
		vec2 chill_uv=UV*vec2(4.5,3.2)+vec2(t*.045-camera_x*.0005,0.0);
		float chill=smoothstep(.35,.78,fbm(chill_uv))*smoothstep(.58,1.0,UV.y);
		mist_col=mix(mist_col,vec3(.78,.89,.96),w_frost*.85);
		alpha+=w_frost*(chill*.14+sides*.08);
	}

	// EXTREME Ch7 Snow Peaks BLIZZARD: howling slanted whiteout snow-squall sheets & freezing edge frost!
	if(w_blizzard>0.01) {
		vec2 gust1=UV*vec2(2.8,5.8)+vec2(t*.34+UV.y*1.35-camera_x*.0006,-t*.09);
		vec2 gust2=UV*vec2(5.2,9.0)+vec2(t*.52+UV.y*1.65,-t*.14);
		float whiteout=smoothstep(.30,.74,fbm(gust1))*.70+smoothstep(.42,.80,noise(gust2))*.30;
		float frost_vig=smoothstep(0.36,0.98,length((UV-vec2(.5,.52))*vec2(1.12,1.08)));
		float gust_pulse=.72+.28*sin(t*1.35+UV.x*2.2);
		vec3 bliz_col=mix(vec3(.72,.80,.90),vec3(.96,.98,1.0),clamp(whiteout*.85,0.0,1.0));
		mist_col=mix(mist_col,bliz_col,w_blizzard*.95);
		alpha+=w_blizzard*(whiteout*.26*gust_pulse+frost_vig*.20);
	}

	// EXTREME Ch8 Basalt Rift & Ch9 Ashen Fort: pulsing magma heat underglow + billowing smoke & inferno edge vignette!
	if(w_fire>0.01) {
		vec2 smoke_uv=UV*vec2(4.0,3.2)+vec2(-t*.075-camera_x*.0005,t*.095);
		float smoke=fbm(smoke_uv);
		float heat_pulse=.78+.22*sin(t*2.6+UV.x*3.5);
		float bottom_glow=smoothstep(.58,1.04,UV.y)*(.55+.45*smoke)*heat_pulse;
		float top_smoke=(1.0-smoothstep(.04,.50,UV.y))*smoothstep(.34,.78,smoke);
		float fire_vig=smoothstep(0.30,0.96,length((UV-vec2(.5,.54))*vec2(1.12,1.06)));
		vec3 lava_col=mix(vec3(.96,.38,.12),vec3(1.0,.62,.20),bottom_glow);
		vec3 soot_col=mix(vec3(.14,.09,.10),vec3(.24,.12,.10),w_basalt);
		vec3 combined=mix(soot_col,lava_col,clamp(bottom_glow*1.35,0.0,1.0));
		mist_col=mix(mist_col,combined,w_fire*.95);
		float inferno_boost=1.0+w_ashen*.35;
		alpha+=w_fire*(bottom_glow*.22*inferno_boost+top_smoke*.20*inferno_boost+fire_vig*.18);
	}

	COLOR=vec4(mist_col,clamp(alpha,0.0,0.46));
}
