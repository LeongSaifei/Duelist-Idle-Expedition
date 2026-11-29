shader_type canvas_item;
render_mode unshaded;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 spell_color : source_color = vec4(1., .65, .32, 1.);
uniform float ember_rim : hint_range(0.0, 1.0) = 0.0;
uniform vec2 impact_from = vec2(0.0);
uniform vec3 scene_ambient = vec3(1.0);
uniform float frost_edge = 0.0;
uniform vec3 actor_key = vec3(0.0);
uniform float source_density = 1.0;
uniform float ordinary_swing = 0.0;
uniform bool combat_depth = false;
uniform vec3 combat_color_0 = vec3(0.0);
uniform vec3 combat_color_1 = vec3(0.0);
uniform vec4 combat_directions = vec4(0.0);

float light_edge(vec2 direction, vec2 low, vec2 high) {
	return dot(max(-direction, vec2(0.0)), low) + dot(max(direction, vec2(0.0)), high);
}


uniform vec3 reaction_pose = vec3(0.0);

void vertex() {
	float lever = max(0.0, -VERTEX.y);
	float shoulder = clamp(VERTEX.x, -lever * .8, lever * .8);
	VERTEX.xy += reaction_pose.xy * lever;
	VERTEX.y += reaction_pose.z * lever - reaction_pose.x * shoulder * .38;
}

void fragment() {
	vec3 ink = COLOR.rgb;
	float value = dot(ink, vec3(.30, .59, .11));
	// Shadows carry more of the environment than faces and metal highlights.
	ink *= mix(vec3(1.0), scene_ambient, mix(.63, .20, smoothstep(.18, .82, value)));
	// One authored pixel, independent of animation sheet density and camera zoom.
	// dFdx keeps the key on the same world side when the actor turns.
	vec2 step_uv = TEXTURE_PIXEL_SIZE * source_density;
	vec2 right = vec2(step_uv.x * sign(dFdx(UV.x)), 0.);
	vec2 down = vec2(0., step_uv.y);
	float west = texture(TEXTURE, UV - right).a;
	float north = texture(TEXTURE, UV - down).a;
	vec4 east = texture(TEXTURE, UV + right);
	vec4 south = texture(TEXTURE, UV + down);
	float lit_edge = max((1.-west)*.75, 1.-north);
	float far_edge = max(1.-east.a, (1.-south.a)*.83) * (1.-lit_edge);
	float body = smoothstep(.40,.94,COLOR.a);
	float key = max(actor_key.r,max(actor_key.g,actor_key.b));
	// Use existing changes of value to pick up a fold or plate before its dark side.
	// Treat transparent neighbours as the same value; the silhouette has its own key.
	vec3 luma = vec3(.30,.59,.11);
	float lower = mix(value,dot(south.rgb,luma),south.a);
	float trailing = mix(value,dot(east.rgb,luma),east.a);
	float plane = smoothstep(.045,.30,value-mix(lower,trailing,.40));
	float shade_fill = 1.-dot(scene_ambient,luma);
	ink += scene_ambient * shade_fill * (.13+.10*plane) * smoothstep(.04,.29,value)
			* (1.-smoothstep(.49,.78,value)) * body;
	// Hold a little fill in the middle values so folds stay legible under cave light.
	ink += actor_key * (.28*smoothstep(.06,.42,value)*(1.-smoothstep(.52,.89,value))
			+ .30*plane + lit_edge*(.57+.54*sqrt(value))) * body;
	ink *= 1. - far_edge * (.72*key + .25*frost_edge*smoothstep(.45,.78,value)) * body;
	if (combat_depth) {
		float edge_fill = lit_edge * smoothstep(.035,.28,value) * (1.0-smoothstep(.56,.86,value));
		ink += mix(vec3(.85,.87,.80), scene_ambient, .55) * edge_fill * body * .105;
		ink *= 1.0 - .10 * far_edge * body * smoothstep(.44,.85,value);
	}
	float chroma = max(ink.r, max(ink.g, ink.b)) - min(ink.r, min(ink.g, ink.b));
	ink *= 1.0 - .16 * ordinary_swing * smoothstep(.70, .96, value) * (1.0 - smoothstep(.10, .27, chroma));
	// Only the struck actor receives this light. Pick its incoming rim in world space.
	float contact = dot(max(-impact_from,vec2(0)),vec2(1.-west,1.-north))
			+ dot(max(impact_from,vec2(0)),vec2(1.-east.a,1.-south.a));
	// Fire reflects off the silhouette from the ground. Leave clothing and faces legible.
	float ember_edge = max(1.-south.a, max(1.-west, 1.-east.a)*.76);
	ink = mix(ink, spell_color.rgb, ember_rim * ember_edge * body * .88);
	vec2 low = vec2(1.-west, 1.-north);
	vec2 high = vec2(1.-east.a, 1.-south.a);
	vec3 reflected = combat_color_0 * (.25 + .82 * light_edge(combat_directions.xy, low, high))
		+ combat_color_1 * (.25 + .82 * light_edge(combat_directions.zw, low, high));
	ink += min(reflected, vec3(.47)) * body;
	COLOR.rgb = mix(ink, vec3(1.0, .93, .80), hit_flash*(.11+.70*clamp(contact,0.,1.)));
}
