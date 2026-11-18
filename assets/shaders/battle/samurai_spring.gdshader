shader_type canvas_item;
render_mode unshaded;
uniform float clock_seconds=0.0;
void fragment() {
	vec4 tex=texture(TEXTURE,UV);
	float wet=step(tex.r*1.35,tex.g)*step(tex.r*1.4,tex.b);
	wet*=smoothstep(.16,.22,UV.y)*(1.0-smoothstep(.66,.73,UV.y));
	wet*=smoothstep(.20,.27,UV.x)*(1.0-smoothstep(.68,.74,UV.x));
	float ripple=sin(UV.x*190.0+UV.y*130.0-clock_seconds*1.7)*sin(UV.y*240.0+clock_seconds*1.2);
	tex.rgb+=vec3(.025,.055,.06)*ripple*wet;
	float cloud=step(.56,UV.y)*step(.01,tex.a)*(1.0-step(.95,tex.a))*step(.25,min(tex.r,min(tex.g,tex.b)));
	vec4 drifting=texture(TEXTURE,UV+vec2(sin(clock_seconds*.18+UV.y*8.0)*.0015,0));
	tex=mix(tex,drifting,cloud*.7);
	COLOR=tex;
}
