// Patterns are measured in board cells from the actual landmark footing and river mask.
uniform int biome_code = -1;
uniform float meadow_wind = 0.0;
uniform vec2 landmark_foot = vec2(-100.0);

float worn_line(float distance, float width) {
	return 1.0-smoothstep(width,width+.018,abs(distance));
}

vec3 flagstones(vec2 p, vec3 stone, float scale) {
	vec2 q=p*vec2(1.7,2.9)*scale;
	q.x+=mod(floor(q.y),2.)*.5;
	vec2 f=fract(q);
	float grout=min(min(f.x,1.-f.x),min(f.y,1.-f.y));
	float block=board_hash(floor(q));
	float face=.90+.19*block;
	float rim=1.-smoothstep(.012,.054,min(f.x,f.y));
	return stone*(face-.19*(1.-smoothstep(.012,.043,grout))+.13*rim);
}

vec3 biome_floor(vec3 base,vec2 p,float edge) {
	vec2 local=p-landmark_foot;
	float chips=board_noise(p*2.6+marsh_seed)+.29*board_noise(p*10.);
	float weathered=smoothstep(.22,.85,chips);
	float radius=length(local*vec2(1.,1.16));
	float back=1.-smoothstep(.42,2.0,abs(local.y));
	float wear=abs(local.x+.18*sin(local.y*1.5));
	vec3 rock=base*vec3(.82,.84,.82)+vec3(.12,.115,.10);
	float patch=0.;
	// Broad deposits follow board coordinates; each atlas cut supplies only local grain.
	float deposit=board_noise(p*.30+vec2(marsh_seed,7.))+.26*board_noise(p*.91);
	if(biome_code==0 || biome_code==1) {
		float loam=smoothstep(.48,.79,deposit+.12*sin(p.y*1.4+p.x*.52));
		float duff=board_noise(p*vec2(4.,8.));
		base=mix(base,vec3(.48,.395,.282)*(.88+.19*duff),loam*.61);
		float canopy=smoothstep(.41,.76,board_noise(p*.43+vec2(.2,marsh_seed))+.12*duff);
		base*=1.-.13*canopy;
	} else if(biome_code==5 || biome_code==9) {
		float dust=smoothstep(.41,.83,deposit);
		base=mix(base,vec3(.52,.455,.389)*(.86+.19*chips),dust*.63);
	} else if(biome_code==7 || biome_code==8) {
		float flowstone=board_noise(p*vec2(.48,.33)+marsh_seed)+.13*board_noise(p*1.46);
		float rim=fract(flowstone*4.3+p.y*.43+p.x*.14);
		float apron=smoothstep(.45,.77,deposit)*smoothstep(.26,.69,chips);
		base=mix(base,vec3(.338,.39,.382)*(.74+.33*flowstone),.42+.23*apron);
		base+=(vec3(.088,.093,.073)*(1.-smoothstep(.025,.16,rim))-
			vec3(.062,.07,.064)*smoothstep(.81,.99,rim))*apron;
	} else if(biome_code==12 || biome_code==13 || biome_code==14) {
		float burial=smoothstep(.57,.87,deposit+.09*chips);
		base=mix(base,vec3(.39,.40,.31)*(.89+.18*chips),burial*.57);
	}
	if(biome_code==0 || biome_code==2 || biome_code==12 || biome_code==14) {
		// Stone courts and the old sluice have sunk paving, broken by turf at their edges.
		float end=biome_code==12 ? 2.3 : 4.3;
		float spur=max((1.-smoothstep(1.05,1.48,wear))*(1.-smoothstep(end,end+.8,local.y)),back*.74);
		patch=smoothstep(.22,.78,spur+chips*.48-.30);
		vec3 paving=flagstones(p,rock,biome_code==2 ? .78 : 1.);
		if(biome_code==12)paving*=vec3(.87,.95,.83);
		base=mix(base,paving,patch*.91);
	} else if(biome_code==1) {
		// The work platform belongs to the waterwheel. It follows its chosen dry bank.
		float pad=max(abs(local.x)/1.58,abs(local.y-.29)/.98);
		patch=1.-smoothstep(.96,1.,pad);
		float row=floor(local.y*5.);
		float end=fract(local.x*.74+board_hash(vec2(row,1.)));
		float seam=min(fract(local.y*5.),end);
		float grain=board_noise(p*vec2(3.,43.));
		vec3 bamboo=mix(vec3(.36,.32,.23),vec3(.61,.55,.38),.25+.46*grain+.17*board_hash(vec2(row,9.)));
		bamboo*=.77+.23*smoothstep(.01,.06,seam);
		base=mix(base,bamboo,patch);
	} else if(biome_code==3) {
		// Concentric engraved brass arcs around the dial; breaks follow worn stones.
		vec2 hub=(p-map_size*.5)*vec2(1.,1.12);
		float r=length(hub), theta=atan(hub.y,hub.x);
		float orbit=max(worn_line(r-2.15,.018),worn_line(r-2.04,.009));
		float ticks=step(.96,cos(theta*48.))*step(1.88,r)*step(r,2.04);
		float compass=worn_line(sin(theta*4.)*r,.015)*smoothstep(.55,1.,r)*step(r,1.88);
		base=mix(base,vec3(.60,.57,.46),max(orbit,max(ticks,compass))*.52*weathered);
	} else if(biome_code==4 || biome_code==6 || biome_code==10) {
		float track=local.x-local.y*(biome_code==6 ? -.21 : .16)+.09*sin(local.y);
		float rail=worn_line(abs(track)-.29,.09)*(1.-smoothstep(2.,5.6,local.y));
		float frost=1.-smoothstep(-.55,.95,edge+chips*.76-.4);
		base=mix(base,vec3(.75,.79,.75),frost*.42);
		if(biome_code==10)rail=worn_line(fract(radius*3.9)-.5,.055)*(1.-smoothstep(1.1,2.8,radius));
		base*=1.-rail*.21*weathered;
	} else if(biome_code==5 || biome_code==8) {
		float shear=p.x*.59+p.y*.81+board_noise(p*.63+marsh_seed)*.84;
		float seam=worn_line(fract(shear*.63)-.5,.014)*smoothstep(.43,.82,chips);
		base=mix(base,biome_code==5 ? vec3(.62,.37,.24) : vec3(.60,.75,.73),seam*.48);
	} else if(biome_code==7) {
		// Colonies form scalloped mats around the bases; the open centre stays readable.
		float mat=radius+.51*board_noise(p*3.1);
		float lip=worn_line(mat-1.48,.067)+worn_line(mat-1.78,.028);
		base=mix(base,vec3(.34,.39,.30),.53*(1.-smoothstep(1.,1.63,mat)));
		base=mix(base,vec3(.64,.62,.45),min(1.,lip)*.37*weathered);
	} else if(biome_code==9 || biome_code==11 || biome_code==13) {
		float lane=1.-smoothstep(.7,1.22,wear+chips*.34);
		base=mix(base,rock,lane*(1.-smoothstep(2.,5.,local.y))*.51);
		if(biome_code==11) {
			float chalk=worn_line(local.y-3.15,.029)*step(abs(local.x),.95);
			base=mix(base,vec3(.71,.65,.49),chalk*weathered*.75);
		} else if(biome_code==13) {
			base=mix(base,vec3(.25,.25,.25),.20*smoothstep(.71,1.,chips)*back);
		}
	}
	if(biome_code==15) {
		// Broad slip faces cross several cells, above the atlas's finer sand ripples.
		float dune=sin(p.y*1.9+p.x*.48+2.7*deposit);
		base*=1.+.09*dune-.10*smoothstep(.68,1.,dune)*weathered;
	} else if(biome_code==16) {
		float wrack=smoothstep(.66,.86,deposit+.12*chips);
		base=mix(base,vec3(.30,.39,.33),wrack*.36);
	} else if(biome_code==17) {
		float fissure=1.-smoothstep(.008,.045,abs(deposit-.72));
		base*=1.-fissure*.23;
		base+=vec3(.115,.048,.021)*fissure*smoothstep(.60,.94,chips)*effect_strength;
	} else if(biome_code==18) {
		float gust=sin(p.x*1.42+p.y*.78+deposit*2.4-clock_seconds*1.05);
		float tips=smoothstep(.53,.90,gust)*(.38+.62*weathered);
		base+=vec3(.079,.066,.028)*tips*meadow_wind*effect_strength;
	} else if(biome_code==19) {
		float bloom=smoothstep(.38,.84,deposit+.06*chips);
		base=mix(base,vec3(.82,.81,.71),bloom*.35);
	} else if(biome_code==20) {
		float strand=smoothstep(.38,.86,deposit+.13*sin(p.y*1.6+p.x*.58));
		base*=.89+.15*strand;
	} else if(biome_code==21) {
		float fracture=abs(fract(p.x*.47-p.y*.88+deposit*.5)-.5);
		base+=vec3(.046,.059,.066)*(1.-smoothstep(.008,.036,fracture))*weathered;
	} else if(biome_code==22) {
		float swath=sin(p.x*.93+p.y*2.7+.54*sin(p.x*1.39));
		base=mix(base,vec3(.65,.60,.42),smoothstep(.42,.94,swath)*.27*weathered);
	} else if(biome_code==23) {
		float wrack=smoothstep(.55,.89,deposit+.10*sin(p.y*3.+p.x));
		base=mix(base,vec3(.36,.39,.28),wrack*.29);
	} else if(biome_code==24) {
		float bedding=sin(1.6*p.x+3.6*p.y+deposit*3.);
		base+=vec3(.045,.041,.031)*smoothstep(.71,.98,bedding)*weathered;
	} else if(biome_code==25) {
		float mat_end=1.-smoothstep(.01,.06,abs(fract(p.x*.49+.014*sin(p.y))-.5));
		base*=1.-.12*mat_end;
	} else if(biome_code==26) {
		float cover=smoothstep(.59,.94,deposit+.14*sin(p.y*4.+.72*p.x));
		base=mix(base,vec3(.39,.42,.28),cover*.42);
	} else if(biome_code==27) {
		float vein=abs(fract(p.x*.41+p.y*.65+deposit*.62)-.5);
		base+=vec3(.052,.070,.075)*(1.-smoothstep(.008,.026,vein))*weathered;
	} else if(biome_code==28) {
		float soot=smoothstep(.55,.92,deposit+.10*chips);
		base*=1.-.17*soot;
	}
	return base;
}
