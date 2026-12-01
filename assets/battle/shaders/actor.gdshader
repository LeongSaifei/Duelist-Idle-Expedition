shader_type canvas_item;
render_mode unshaded;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hit_flash_color : source_color = vec4(1.0, .94, .82, 1.0);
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
uniform vec3 motion_pose = vec3(0.0);
uniform float turn_squeeze = 1.0;

void vertex() {
	VERTEX.x *= turn_squeeze;
	float lever = max(0.0, -VERTEX.y);
	float shoulder = clamp(VERTEX.x, -lever * .8, lever * .8);
	vec2 combined_xy = reaction_pose.xy + motion_pose.xy;
	float combined_z = reaction_pose.z + motion_pose.z;
	VERTEX.xy += combined_xy * lever;
	VERTEX.y += combined_z * lever - combined_xy.x * shoulder * .38;
}

void fragment() {
	vec3 ink = COLOR.rgb;
	vec3 luma = vec3(.30, .59, .11);
	float value = dot(ink, luma);
	// Shadows carry more of the environment than faces and metal highlights.
	ink *= mix(vec3(1.0), scene_ambient, mix(.62, .18, smoothstep(.18, .82, value)));
	// One authored pixel, independent of animation sheet density and camera zoom.
	// dFdx keeps the key on the same world side when the actor turns.
	vec2 step_uv = TEXTURE_PIXEL_SIZE * source_density;
	vec2 right = vec2(step_uv.x * sign(dFdx(UV.x)), 0.);
	vec2 down = vec2(0., step_uv.y);
	float west = texture(TEXTURE, UV - right).a;
	float north = texture(TEXTURE, UV - down).a;
	vec4 east = texture(TEXTURE, UV + right);
	vec4 south = texture(TEXTURE, UV + down);
	float lit_edge = max((1. - west) * .76, 1. - north);
	float far_edge = max(1. - east.a, (1. - south.a) * .84) * (1. - lit_edge);
	float body = smoothstep(.40, .94, COLOR.a);
	float key = max(actor_key.r, max(actor_key.g, actor_key.b));
	// Internal pixel-plane relief: catches armor bevels, cloth folds and blade ridges.
	float lower = mix(value, dot(south.rgb, luma), south.a);
	float trailing = mix(value, dot(east.rgb, luma), east.a);
	float plane = smoothstep(.04, .28, value - mix(lower, trailing, .42));
	float shade_fill = 1. - dot(scene_ambient, luma);
	ink += scene_ambient * shade_fill * (.14 + .12 * plane) * smoothstep(.04, .29, value)
			* (1. - smoothstep(.49, .78, value)) * body;
	// Subtle specular gleam on metallic/bright ridges without blowing out faces or paper.
	float spec_mask = plane * smoothstep(.52, .88, value) * body;
	vec3 key_color = max(actor_key, vec3(.14, .13, .11));
	ink += key_color * (.28 * smoothstep(.06, .42, value) * (1. - smoothstep(.52, .89, value))
			+ .32 * plane + lit_edge * (.58 + .54 * sqrt(value))) * body;
	ink += mix(vec3(1.0, .96, .88), key_color + vec3(.45), .45) * spec_mask * .22;
	// Chromatic cool-ink shadow side bevel instead of flat gray darkening.
	float shadow_amt = far_edge * (.68 * key + .24 * frost_edge * smoothstep(.45, .78, value)) * body;
	ink = mix(ink, ink * vec3(.72, .77, .90), clamp(shadow_amt, 0.0, .75));
	// Grounded warm bounce on downward-facing edges near the floor.
	float ground_edge = (1. - south.a) * (1. - lit_edge) * smoothstep(.08, .55, value) * body;
	ink += scene_ambient * vec3(1.04, .96, .84) * ground_edge * .065;
	if (combat_depth) {
		float edge_fill = lit_edge * smoothstep(.035, .28, value) * (1.0 - smoothstep(.56, .86, value));
		ink += mix(vec3(.88, .89, .82), scene_ambient, .52) * edge_fill * body * .12;
		ink = mix(ink, ink * vec3(.84, .87, .95), .24 * far_edge * body * smoothstep(.40, .85, value));
	}
	float chroma = max(ink.r, max(ink.g, ink.b)) - min(ink.r, min(ink.g, ink.b));
	ink *= 1.0 - .15 * ordinary_swing * smoothstep(.70, .96, value) * (1.0 - smoothstep(.10, .27, chroma));
	// Only the struck actor receives this light. Pick its incoming rim in world space,
	// extending one soft bevel step inward so directional hits read cleanly on dark & bright maps.
	vec2 imp_in = max(-impact_from, vec2(0.0));
	vec2 imp_out = max(impact_from, vec2(0.0));
	float contact_outer = dot(imp_in, vec2(1. - west, 1. - north))
			+ dot(imp_out, vec2(1. - east.a, 1. - south.a));
	float west2 = texture(TEXTURE, UV - right * 2.0).a;
	float east2 = texture(TEXTURE, UV + right * 2.0).a;
	float contact_inner = dot(imp_in, vec2(1. - west2, 0.0)) + dot(imp_out, vec2(1. - east2, 0.0));
	float contact = clamp(contact_outer + contact_inner * .42, 0.0, 1.0);
	// Fire/element reflects off the silhouette from the ground while leaving faces legible.
	float ember_edge = max(1. - south.a, max(1. - west, 1. - east.a) * .78);
	ink = mix(ink, spell_color.rgb, ember_rim * ember_edge * body * .88);
	vec2 low = vec2(1. - west, 1. - north);
	vec2 high = vec2(1. - east.a, 1. - south.a);
	vec3 reflected = combat_color_0 * (.28 + .85 * light_edge(combat_directions.xy, low, high))
		+ combat_color_1 * (.28 + .85 * light_edge(combat_directions.zw, low, high));
	ink += min(reflected, vec3(.52)) * body;
	// Preserve dark ink silhouette lines slightly during hit flash so strikes feel crisp, not washed out.
	float flash_weight = hit_flash * (.16 + .76 * contact) * smoothstep(.03, .22, value + .12);
	COLOR.rgb = mix(ink, hit_flash_color.rgb, flash_weight);
}
