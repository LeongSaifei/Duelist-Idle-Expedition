// Coordinates are in tactical cells. Snap fine marks to the ground atlas's native density.
uniform bool marsh_island = false;
uniform float marsh_seed = 0.0;

uniform sampler2D ferry_field : filter_linear, repeat_disable;
uniform sampler2D marsh_strata : filter_nearest, repeat_disable;
uniform sampler2D towpath_earth : filter_nearest, repeat_disable;
uniform vec4 earth_rect;
uniform vec2 porch_position = vec2(-100.0);

vec3 marsh_light(vec2 p, vec3 normal) {
	float shade=1.0-.25*board_shadow(p)-.07*board_noise(p*.42+clock_seconds*.008);
	return mix(vec3(1.0),ambient_color*shade+key_color*key_strength*.50+lamp_irradiance(p,normal)*.22,effect_strength);
}

vec3 marsh_surface(vec2 position, vec3 tile, vec3 normal, vec3 grain) {
	vec2 p = (floor(position * 64.0) + 0.5) / 64.0;
	vec2 salt=vec2(marsh_seed,0.0);
	vec4 field=texture(ferry_field,(p+2.0)/(map_size+4.0));
	float distance_to_water=field.r*6.0;
	float edge=min(min(p.x,map_size.x-p.x),min(p.y,map_size.y-p.y));
	float outside_reach=max(0.0,-edge);
	// The working bank is wider than the opposite towpath. Decks end in straight-cut boards.
	float apron_deck=.09-outside_reach;
	float pier_width=1.30+1.35*(1.0-field.g)+.16*(1.0-field.b);
	vec2 cut=vec2(floor(p.x*4.0)/4.0, floor(p.y*3.0)/3.0);
	float course_distance=texture(ferry_field,(cut+2.0)/(map_size+4.0)).r*6.0;
	float quay=pier_width-course_distance+.095*(board_hash(vec2(floor(p.y*3.0),marsh_seed))-.5);
	float porch=min(1.38-abs(p.x-porch_position.x),1.28-abs(p.y-porch_position.y));
	float deck=min(max(min(apron_deck,quay),porch),.60-field.a+.03*board_noise(p*6.0));
	float front=map_size.y+.09;
	float left=-.09, right=map_size.x+.09;
	float patches=board_noise(p*.94+salt);
	float fractures=board_noise(p*4.6+salt);
	float land=distance_to_water-.99+.32*(patches-.5)+.11*(fractures-.5);
	// Continue a river across the apron where its last tactical cell meets the shore.
	bool outside=any(lessThan(p,vec2(0.0))) || any(greaterThanEqual(p,map_size));
	bool mouth=false;
	if(outside) {
		// The water pass owns the clipped mouth. Leave damp earth under and
		// beside it so a second painted channel cannot escape the real outlet.
		vec2 boundary=clamp(floor(p),vec2(0),map_size-1.);
		mouth=board_wet(boundary)>.5;
		if(mouth)deck=-1.;
		land=max(land,.045);
	}
	vec3 albedo;
	if (deck >= 0.0) {
		// Vary course widths in pairs; stagger short repairs and long, unbroken planks.
		float pair_id=floor(p.y/.63);
		float pair_y=fract(p.y/.63)*.63;
		float split=.23+.15*board_hash(vec2(pair_id,marsh_seed));
		float row=pair_id*2.0+step(split,pair_y);
		float width=pair_y<split ? split : .63-split;
		float v=pair_y<split ? pair_y : pair_y-split;
		float board_end=board_hash(vec2(row,marsh_seed));
		float length_cells=1.7+2.2*board_end;
		float along=p.x/length_cells+board_end;
		float plank=board_hash(vec2(floor(along),row)+salt);
		float gap=min(min(v,width-v),min(fract(along),1.0-fract(along))*length_cells);
		float worn=dot(grain,vec3(.38,.48,.14));
		float grain_mark=board_noise(vec2(p.x*1.8+plank*8.0,p.y*31.0));
		float ring=abs(sin(p.y*78.0+3.4*board_noise(vec2(p.x*1.7,row))));
		albedo=mix(vec3(.30,.256,.207),vec3(.65,.561,.434),worn+.17*plank);
		albedo+=vec3(.045,.038,.025)*step(.58,grain_mark)*step(.67,ring);
		albedo*=1.0-.13*step(ring,.11)*step(.59,grain_mark);
		albedo*=mix(.59,1.0,smoothstep(.0,.028,gap));
		albedo+=vec3(.064,.054,.037)*(1.0-smoothstep(.018,.046,v));
		float nail=length(vec2(abs(fract(along+.5)-.5)*length_cells-.075,v-width*.28));
		albedo*=mix(.63,1.0,smoothstep(.009,.023,nail));
		albedo*=mix(vec3(.73,.81,.84),vec3(1),smoothstep(.5,1.45,distance_to_water));
	} else {
		float silt=board_noise(p*vec2(2.0,7.0)+salt);
		float grit=dot(tile,vec3(.30,.54,.16));
		// Four authored earth tiles carry the same fine, broken marks as the camp props.
		vec2 yard=p*.78;
		vec2 uv=1.0-abs(fract(yard*.5)*2.0-1.0);
		vec2 page=earth_rect.xy+.5+uv*(earth_rect.zw-1.0);
		vec3 soil=texture(towpath_earth,page/vec2(textureSize(towpath_earth,0))).rgb;
		vec2 uv2=1.0-abs(fract((p.yx*.63+.32)*.5)*2.0-1.0);
		vec2 page2=earth_rect.xy+vec2(earth_rect.z,0)+.5+uv2*(earth_rect.zw-1.0);
		soil=mix(soil,texture(towpath_earth,page2/vec2(textureSize(towpath_earth,0))).rgb,.18+.25*patches);
		// Draw retreating tide marks in patches of exposed mud along the reed bank.
		float wash=sin(p.y*18.+p.x*4.+2.8*patches+1.1*fractures);
		float damp_flat=(1.-smoothstep(.85,2.25,distance_to_water))*smoothstep(.38,.68,silt);
		soil+=vec3(.042,.035,.022)*step(.78,wash)*damp_flat;
		soil*=1.-.065*step(.85,-wash)*damp_flat;
		float turf=smoothstep(.44,.60,patches+.12*(fractures-.5));
		soil*=vec3(1.04,1.01,.93)*(.92+.12*grit);
		soil=mix(soil,soil*vec3(.81,.93,.72),turf*(outside_reach>0.0 ? .89 : .48));
		vec2 shore_uv=vec2(fract((p.x+p.y*.65)/9.0),.040+.027*fract(p.y*1.5));
		vec3 shale=texture(marsh_strata,shore_uv).rgb;
		float grains=dot(shale,vec3(.32,.53,.15));
		soil+=vec3((grains-.29)*.08)*smoothstep(.0,.45,outside_reach);
		float trail=smoothstep(.15,.86,field.a);
		soil=mix(soil,soil*vec3(1.16,1.14,1.065),trail);
		vec2 fleck=floor(p*48.0);
		float tuft=step(.63,fractures)*step(.52,patches)*step(.51,board_noise(fleck*vec2(.34,.72)));
		soil+=vec3(.054,.058,.032)*tuft*(1.0-trail);
		soil*=1.0-.26*(1.0-smoothstep(.0,.14,abs(quay+.036)))*step(-.03,edge)*(1.0-trail);
		// Three bank faces: wet silt at water level, dark turf undercut, broken grass lip.
		float bank=land+(fractures-.5)*.12;
		if(edge>=0.0)bank=max(.04+.40*trail,bank);
		vec3 mud=shale*.60+vec3(.15,.142,.112);
		soil=mix(mud,soil,smoothstep(.08,.20,bank));
		soil*=1.0-.24*(1.0-smoothstep(.018,.058,abs(bank-.105)));
		soil+=vec3(.095,.087,.057)*(1.0-smoothstep(.015,.047,abs(bank-.171)))*step(.38,fractures);
		albedo=mix(mud*.79,soil,smoothstep(-.015,.015,bank));
		albedo+=vec3(.115,.115,.087)*(1.0-smoothstep(.012,.05,abs(bank+.047)))*step(.44,silt);
		albedo*=1.0-.16*(1.0-smoothstep(.0,.13,-deck))*step(.0,edge);
		float under_front = p.y-front;
		if(quay>0.0 && !mouth && p.x>left && p.x<right && under_front>0.0 && under_front<.145) {
			float splice=step(.045,fract(p.x*.47));
			albedo=mix(vec3(.19,.165,.14),vec3(.37,.32,.25),splice*(.45+.50*silt));
			albedo+=vec3(.068,.061,.047)*(1.0-smoothstep(.016,.044,under_front));
		}
		if(quay>0.0 && !mouth && p.x>right && p.x<right+.046 && p.y>0.0 && p.y<front)
			albedo=mix(albedo,vec3(.205,.19,.155),.91);
	}
	return albedo * marsh_light(p,normal);
}
