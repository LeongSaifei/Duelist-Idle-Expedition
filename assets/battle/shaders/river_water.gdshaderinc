// All dimensions are tactical cells. Filtering premultiplied data keeps a dry bank
// from pulling a bend towards a default direction. Level is distance along wet cells.
uniform sampler2D river_field : filter_linear, repeat_disable;
#include "res://assets/battle/shaders/river_material.gdshaderinc"
uniform float river_scale = 1.;
uniform float shore_width = .38;

vec2 river_grid(vec2 p) {
	// Invert the alternating displacement at the two sides of a water mesh cell.
	float x = p.x-.12*sin(p.y*.82)-.035*sin(p.y*2.);
	float k = round(x), d = .055*sin(p.y*1.1)*cos(k*3.14159);
	float offset = x-k-d;
	return vec2(k+offset/(1.-2.*d*sign(offset)),p.y);
}

float river_shore(vec2 grid) {
	vec2 c=floor(grid), f=fract(grid);
	float nearest=1.5;
	for(int y=-1;y<=1;y++) {
		for(int x=-1;x<=1;x++) {
			if(x==0 && y==0)continue;
			vec2 offset=vec2(float(x),float(y));
			// Extend the bank's last cell normally across the apron, just like the mesh.
			vec2 neighbor=clamp(c+offset,vec2(0),map_size-1.);
			if(board_wet(neighbor)>.5)continue;
			vec2 delta=max(abs(f-offset-.5)-.5,vec2(0));
			nearest=min(nearest,length(delta));
		}
	}
	return nearest;
}

// Crossfade two short advections. Illuminated flecks follow the local tangent
// even at an elbow, without the stretching a continuously offset flow map produces.
float drift(vec2 p,vec2 v,float travel,vec2 freq) {
	float a=fract(travel), b=fract(travel+.5);
	return mix(board_noise((p-v*a)*freq),board_noise((p-v*b)*freq),abs(2.*a-1.));
}

vec3 river_paint(vec2 p,vec2 grid,float shore) {
	vec4 sample_field=texture(river_field,(grid+2.)/(map_size+4.));
	vec3 field=sample_field.rgb/max(sample_field.a,.001);
	float speed=length(field.xy);
	vec2 tangent=field.xy/max(speed,.001);
	float t=clock_seconds*river_speed, scale=river_scale;
	float seed=mod(marsh_seed,31.);
	vec2 bed=p+vec2(seed*.39,seed*.23);
	float rock=board_noise(bed*2.3), broad=board_noise(bed*.94);
	float driftmark=drift(bed,tangent,t,vec2(4.4,5.7)*scale);
	float edge=1.-smoothstep(.025,shore_width+.095*(rock-.5),shore);
	float beat=(field.z-t)*scale*12.+rock*4.;
	// Pools have small local reflections, with no directional transport.
	if(speed<.03)beat=rock*11.+clock_seconds*.32;
	float crest=smoothstep(.76,.95,cos(beat))*smoothstep(.38,.70,driftmark);
	float foam=smoothstep(.61,.78,driftmark)*edge;
	float moving_light=.40+.60*effect_strength;
	vec3 deep=vec3(.225,.335,.35), shallow=vec3(.46,.54,.46);
	vec3 glint=vec3(.68,.75,.67);
	float ink=.0, shine=crest*.27, opaque=.0;
	vec3 deposit=vec3(.66,.68,.59);
	if(water_motif==WATER_BAMBOO) { // Bamboo: refracted pebbles, diagonal culm shadows, broken sun on riffles.
		deep=vec3(.17,.32,.30); shallow=vec3(.52,.57,.40);
		float cane=p.x*.92+p.y*.33+.025*sin(clock_seconds*.64+p.y)+.11*(driftmark-.5);
		float stand=floor(cane*.68);
		float stem=fract(cane*.68)-(.22+.54*board_hash(vec2(stand,seed)));
		float shadow=1.-smoothstep(.012,.040,abs(stem));
		float joint=step(.86,fract(p.y*1.95+stand*.42));
		float leaves=smoothstep(.48,.72,board_noise(vec2(cane*3.3,p.y*2.1)));
		float canopy=.28+.72*smoothstep(.36,.70,broad+.22*edge);
		ink=canopy*(.20*shadow+.07*joint*shadow+.10*leaves);
		vec2 streambed=(bed+tangent*(driftmark-.5)*.045)*6.;
		vec2 gravel_cell=floor(streambed);
		vec2 stone=fract(streambed)-.5;
		float gravel=board_hash(gravel_cell);
		stone-=.22*vec2(gravel-.5,board_hash(gravel_cell+5.)-.5);
		float pebble=step(length(stone*vec2(1.,1.48)),.17+.13*gravel)*edge*step(.49,gravel);
		ink+=.21*pebble;
		float pebble_light=pebble*step(stone.x+stone.y,-.06);
		float wake=dot(stone,tangent), across=abs(stone.x*tangent.y-stone.y*tangent.x);
		float split=step(.04,wake)*step(wake,.44)*(1.-smoothstep(.01,.054,abs(across-.14-wake*.38)));

		shine=crest*(.57+.26*edge)*(1.-canopy*leaves*.54)+pebble_light*.37+split*edge*step(.67,gravel)*(.15+.23*driftmark);
	} else if(water_motif==WATER_ICE_SHELF || water_motif==WATER_FRAZIL || water_motif==WATER_FLOES) {
		// The shelf and fracture lines are anchored to the bank. Slush travels in open leads.
		deep=vec3(.18,.32,.36); shallow=vec3(.39,.52,.54); deposit=vec3(.70,.79,.79);
		float shelves=shore_width*(.42+.90*rock)+.09*(board_noise(bed*7.)-.5);
		// Leave a visible open lead even in a single-cell neck.
		shelves=.46*(1.-exp(-3.*shelves));
		float seam=abs(fract(p.x*1.3+p.y*.74+board_noise(floor(bed*8.)/8.*2.)*.53)-.5);
		float shelf=1.-smoothstep(shelves-.014,shelves+.014,shore);
		if(water_motif==WATER_FRAZIL)shelf*=.56;
		opaque=shelf;
		deposit-=vec3(.16,.13,.11)*(1.-smoothstep(.009,.034,seam));
		deposit+=vec3(.15)*step(shelves-.046,shore);
		float frostgrain=board_noise(floor(bed*16.)*.72);
		deposit+=vec3(.048)*step(.62,frostgrain)*step(.40,rock);
		ink=.29*(1.-smoothstep(.015,.10,shore-shelves))*step(shelves,shore);
		float slush=smoothstep(.61,.73,driftmark)*step(.52,rock);
		if(water_motif==WATER_FLOES)slush=smoothstep(.61,.665,drift(bed,tangent,t,vec2(2.,3.)))*(.75+.25*step(.6,rock));
		shine=crest*.14+slush*(water_motif==WATER_FRAZIL?.67:.46);
	} else if(water_motif==WATER_PRISM || water_motif==WATER_GLASS || water_motif==WATER_MIRROR) {
		// Mineral faces are fixed overhead. Only their broken reflection moves.
		deep=vec3(.09,.16,.205); shallow=vec3(.20,.32,.34);
		vec2 facet=bed*vec2(1.1,1.45)+vec2((driftmark-.5)*.12,0);
		float cut=fract(facet.x+.63*facet.y), opposite=fract(facet.x-.76*facet.y);
		float face=board_hash(floor(vec2(facet.x+.63*facet.y,facet.x-.76*facet.y)));
		float seam=1.-smoothstep(.008,.07,min(cut,opposite));
		if(water_motif==WATER_PRISM){
			glint=mix(vec3(.43,.74,.72),vec3(.60,.56,.74),face);
			float lode=smoothstep(.32,.69,broad+.18*edge);
			float split=1.-smoothstep(.012,.042,abs(cut-.093-.017*driftmark));
			shine=lode*smoothstep(.39,.73,face)*(.085+.67*seam+.22*split)*(.38+.62*driftmark)+crest*.17;
		} else if(water_motif==WATER_GLASS){
			glint=vec3(.66,.67,.62);
			shine=.31*step(.61,face)*seam+.09*crest; ink=.17*step(.48,cut);
		} else {
			float moon=sin(p.y*18.+driftmark*4.4);
			shine=smoothstep(.77,.98,moon)*smoothstep(.53,.74,broad)*.47;
		}
	} else if(water_motif==WATER_REED_SHADOW || water_motif==WATER_PADS || water_motif==WATER_LEAF_DRIFTS || water_motif==WATER_PETALS || water_motif==WATER_FIBER) {
		deep=vec3(.25,.34,.30); shallow=vec3(.52,.55,.39);
		vec2 patch=bed*vec2(1.5,1.8);
		vec2 id=floor(patch); vec2 f=fract(patch)-.5;
		float h=board_hash(id);
		f-=vec2(h-.5,board_hash(id+3.)-.5)*.44;
		f-=tangent*.06*sin(t*2.7+h*12.);
		float leaf=abs(f.x+.48*f.y)*2.9+abs(f.y);
		if(water_motif==WATER_REED_SHADOW){
			float stems=abs(fract(p.x*4.4+p.y*.95+driftmark*.20)-.5);
			ink=edge*(1.-smoothstep(.02,.09,stems))*.36;
			shine=crest*.16+foam*.17;
		} else if(water_motif==WATER_PADS){
			opaque=step(length(f),.12+h*.09)*step(.36,h)*step(.12,edge+.25*rock)*step(.03,abs(f.y)+max(0.,-f.x));
			deposit=mix(vec3(.31,.41,.30),vec3(.49,.54,.35),step(0.,f.x+f.y));
			shine=crest*.13;
		} else {
			if(water_motif==WATER_FIBER){leaf=abs(f.x-f.y*.28)*5.4+abs(f.y)*.7;deposit=vec3(.72,.69,.55);}
			else if(water_motif==WATER_PETALS){leaf=length(f*vec2(1.3,1.))+.012*sin(atan(f.y,f.x)*4.);deposit=vec3(.77,.64,.61);}
			else deposit=vec3(.61,.47,.31);
			opaque=step(leaf,water_motif==WATER_PETALS?.07:.14)*step(.46,h);
			shine=crest*.23;
		}
	} else if(water_motif==WATER_DRIP || water_motif==WATER_THERMAL) {
		float rings=length(fract(bed*.86)-.5);
		float age=fract(clock_seconds*(water_motif==WATER_DRIP?.34:.56)+board_hash(floor(bed*.86)));
		float ring=1.-smoothstep(.008,.035,abs(rings-age*.48));
		deep=water_motif==WATER_DRIP?vec3(.17,.24,.26):vec3(.26,.28,.27);
		shine=ring*(1.-age)*.54+crest*.13;
		if(water_motif==WATER_THERMAL)shine+=edge*smoothstep(.63,.80,driftmark)*.26;
	} else if(water_motif==WATER_SHOAL || water_motif==WATER_RIFFLE || water_motif==WATER_BREAKER || water_motif==WATER_TERRACE) {
		deep=vec3(.21,.35,.36); shallow=vec3(.53,.57,.47);
		if(water_motif==WATER_SHOAL){
			float gravel=board_noise(floor(bed*14.)*.78);
			ink=edge*.22*step(gravel,.40);
			shine=.48*crest+.24*foam+edge*.14*step(.64,gravel);
		} else if(water_motif==WATER_BREAKER){
			float wash=cos(shore*19.-t*4.2+rock*4.);
			shine=.56*edge*smoothstep(.62,.92,wash)+.22*crest;
		} else if(water_motif==WATER_TERRACE){
			float ledge=fract(field.z*2.+.20*rock);
			shine=smoothstep(.75,.95,ledge)*(.24+.36*driftmark)+crest*.19;
		} else shine=crest*(.54+.36*rock)+foam*.32;
	} else if(water_motif==WATER_SAND_RIBS || water_motif==WATER_BRINE || water_motif==WATER_KILN) {
		deep=vec3(.29,.36,.34); shallow=water_motif==WATER_KILN?vec3(.58,.45,.33):vec3(.61,.57,.43);
		float ribs=fract(shore*6.2+rock*1.2);
		if(water_motif==WATER_BRINE){
			opaque=step(shore,shore_width*.39*rock)*step(.36,rock);
			deposit=vec3(.78,.77,.67);
			shine=crest*.11+edge*.38*step(.79,ribs);
		} else if(water_motif==WATER_KILN){
			ink=edge*.23*step(.47,board_noise(floor(bed*8.)*.70)); shine=.25*crest+.11*foam;
		} else {ink=.18*edge*step(.75,ribs); shine=.28*crest+.13*edge*step(.44,ribs);}
	} else if(water_motif==WATER_WIND) {
		// Wind catspaws travel in little groups over the broader current.
		float comb=cos(p.x*15.+p.y*31.-clock_seconds*1.7+driftmark*3.);
		shine=smoothstep(.63,.97,comb)*smoothstep(.53,.69,broad)*.40+crest*.17;
	} else {
		float ashlar=board_noise(floor(bed*vec2(2.,3.))*.81);
		ink=edge*.27*step(.38,ashlar);
		shine=.22*crest+.19*edge*step(.61,ashlar)*driftmark;
	}
	vec3 water=mix(deep,shallow,.14+.44*edge+.19*broad+.14*driftmark)*(1.-ink);
	water=mix(water,glint,clamp(shine*moving_light,0.,.82));
	water=mix(water,deposit,opaque);
	vec3 lit=ambient_color*(1.-.14*board_shadow(p))+key_color*key_strength*(.22+.42*shine);
	return water*mix(vec3(1.),lit,effect_strength)+lamp_irradiance(p,vec3(0,0,1))*(.045+.075*shine)*effect_strength;
}
