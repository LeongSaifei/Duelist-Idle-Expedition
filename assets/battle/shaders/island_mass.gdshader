shader_type canvas_item;
render_mode unshaded;
#include "res://assets/battle/shaders/lighting.gdshaderinc"
uniform bool marsh_island = false;
uniform bool biome_surface=false;
uniform bool quartz=false;
#include "res://assets/battle/shaders/river_material.gdshaderinc"
void vertex() {
	board_position=geometry_cell>0.0 ? VERTEX/geometry_cell : (VERTEX-board_origin)/max(cell_size,0.01);
	primitive_tint=COLOR;
}
void fragment() {
	float depth=1.0-primitive_tint.a;
	float vein_light=0.0;
	float opacity=1.0-smoothstep(.28,.86,depth);
	// Broad chiseled planes and a shaded shelf, with gentle aerial perspective below.
	float plane=board_noise(vec2(board_position.x*1.1,depth*.28));
	float shelf=exp(-pow((depth-.11)*13.0,2.0));
	vec3 stone=primitive_tint.rgb*mix(.88,1.12,plane)*(1.0-shelf*.15);
	float strata=1.0-smoothstep(.0,.05,abs(fract(depth*3.0+plane*.09)-.5));
	stone*=1.0-strata*.045;
	stone+=vec3(.13,.14,.13)*(1.0-smoothstep(.0,.055,depth))*.18;
	stone=mix(stone,vec3(.75,.76,.73),smoothstep(.28,.92,depth)*.30);
	if (marsh_island || biome_surface) {
		// Perimeter UVs follow both edges of each tapered face. A vein crossing
		// the lip therefore keeps its attachment as the cut narrows below it.
		vec3 cut=texture(TEXTURE,UV).rgb;
		if(quartz) {
			// Only the mineral ridges in the authored section return the cool light.
			vein_light=smoothstep(.09,.19,cut.g-cut.r)*smoothstep(.48,.76,cut.g);
		}
		stone=cut*primitive_tint.rgb*mix(1.04,.82,smoothstep(.22,.9,depth));
		stone=mix(stone,vec3(.58,.62,.59),smoothstep(.45,.96,depth)*.26);
		opacity=1.0-smoothstep(.58,.96,depth);
	}
	float rim=exp(-depth*5.0)*(.54+.46*plane);
	stone*=ambient_color+key_color*key_strength*rim;
	stone*=mix(1.0,.88,night_mix);
	stone+=vec3(.09,.19,.18)*vein_light*(.6+key_strength);
	// Only clipped outlet strips carry this vertex tag. UV.x is shared across
	// adjoining cells and faces, so a broad fall never breaks into tile-sized sheets.
	if(primitive_tint.g<.01 && primitive_tint.r>.99) {
		vec2 film=floor(UV*vec2(48.,68.))/vec2(48.,68.);
		float x=film.x, drop=film.y, time=clock_seconds*(.35+river_speed);
		float ribs=board_noise(vec2(x*8.,.38*drop-time*.21));
		float threads=board_noise(vec2(x*32.+drop*.7,drop*5.-time*2.7));
		float lip=(1.-smoothstep(.0,.09,drop))*(.54+.44*ribs);
		vec3 bed=vec3(.25,.39,.39), silk=vec3(.67,.76,.71);
		float cover=.48+.37*ribs, shine=.15+.36*ribs+.24*step(.69,threads);
		if(water_motif==WATER_ICE_SHELF || water_motif==WATER_FRAZIL || water_motif==WATER_FLOES){
			float fang=board_noise(vec2(x*12.,3.));
			float ice=step(.54,fang)*step(drop,(fang-.49)*1.44);
			bed=vec3(.27,.43,.49); silk=vec3(.77,.86,.86);
			shine=.18+.27*threads+.46*ice;cover+=ice*.15;
			if(water_motif==WATER_FRAZIL){shine+=.23*step(.72,threads+drop*.14);cover*=.87;}
			if(water_motif==WATER_FLOES)shine+=.12*step(.52,fang)*step(drop,.24);
		} else if(water_motif==WATER_PRISM || water_motif==WATER_GLASS || water_motif==WATER_MIRROR){
			bed=vec3(.13,.23,.29); silk=mix(vec3(.39,.66,.66),vec3(.56,.54,.70),ribs);
			shine=.18+.44*step(.58,ribs)*threads;
			if(water_motif==WATER_GLASS){silk=vec3(.53,.60,.60);shine*=.80;}
			if(water_motif==WATER_MIRROR)shine=.13+.31*threads*threads;
		} else if(water_motif==WATER_BAMBOO || water_motif==WATER_RIFFLE || water_motif==WATER_SHOAL || water_motif==WATER_BREAKER){
			cover=.23+.65*smoothstep(.22,.58,ribs);
			shine+=.18*smoothstep(.56,.78,threads+drop*.12);
			if(water_motif==WATER_BREAKER)shine+=.23*lip*(.5+.5*sin(time*3.1));
			if(water_motif==WATER_SHOAL)cover*=.64+.36*step(.36,board_noise(vec2(x*11.,1.)));
		} else if(water_motif==WATER_REED_SHADOW || water_motif==WATER_PADS || water_motif==WATER_LEAF_DRIFTS || water_motif==WATER_PETALS){
			// Dark gaps split the discharge at roots and trailing vegetation.
			float roots=board_noise(vec2(x*7.,1.));
			cover=(.19+.61*ribs)*(.51+.49*smoothstep(.19,.49,roots));
			shine*=.80;bed=vec3(.27,.35,.30);
		} else if(water_motif==WATER_SAND_RIBS || water_motif==WATER_BRINE){
			// Deposits form a fixed mineral comb above a thinner moving film.
			float salt=step(.64,board_noise(vec2(x*17.,1.)))*step(drop,.12+.12*ribs);
			float crust=water_motif==WATER_BRINE ? salt : salt*.28;
			cover=.24+.42*ribs+.22*crust;shine=.21+.26*threads+.40*crust;
			silk=vec3(.77,.75,.62);
		} else if(water_motif==WATER_THERMAL || water_motif==WATER_DRIP){
			float drops=step(.65,ribs)*smoothstep(.49,.76,threads);
			cover=.16+.46*ribs+.17*drops;
			shine=.18+.38*drops+.22*lip;
			if(water_motif==WATER_THERMAL)shine+=.14*drop*threads;
		} else if(water_motif==WATER_WIND || water_motif==WATER_FIBER){
			float filaments=board_noise(vec2(x*22.+drop*sin(time*.65)*2.,drop*4.-time*2.));
			cover=.20+.44*ribs+.22*filaments;
			shine=.20+.32*smoothstep(.49,.72,filaments);
		} else {
			// A masonry sill breaks into broad bays and narrow joints.
			float seam=abs(fract(x*(water_motif==WATER_KILN?3.:1.6))-.5);
			cover=.36+.42*ribs-.24*(1.-smoothstep(.018,.10,seam));
			if(water_motif==WATER_TERRACE)shine+=lip*.22;
			if(water_motif==WATER_KILN){bed=vec3(.34,.36,.31);silk=vec3(.67,.70,.60);}
		}
		float spray=smoothstep(.38,.93,drop)*threads;
		stone=mix(bed,silk,clamp(shine+.26*lip+.14*spray,0.,1.))*(ambient_color+key_color*key_strength*.22);
		opacity=clamp(cover+lip*.15,0.,1.)*(1.-smoothstep(.50+.23*ribs,1.,drop));
	}
	COLOR=vec4(stone,opacity);
}
