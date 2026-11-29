shader_type canvas_item;
render_mode unshaded;
uniform vec2 card_size = vec2(80.0,120.0);
uniform float elevation : hint_range(0.0,1.0) = 0.0;
uniform float ema_roof_drop : hint_range(0.0, 16.0) = 0.0;
uniform vec3 shadow_tint = vec3(0.20, 0.22, 0.17);
uniform float shadow_strength : hint_range(0.5, 3.0) = 1.0;
uniform vec2 shadow_drift = vec2(0.0);
void fragment() {
	vec2 margin = vec2(12.0);
	vec2 extent = card_size+margin*2.0;
	vec2 offset = mix(vec2(0.5,1.8),vec2(3.5,6.5),elevation) + shadow_drift;
	vec2 p = UV*extent-margin-offset-card_size*0.5;
	vec2 half_sz = card_size*0.5;
	float top_drop = ema_roof_drop * clamp(abs(p.x) / max(half_sz.x, 1.0), 0.0, 1.0);
	vec2 q = vec2(abs(p.x) - (half_sz.x - 2.0), max(-p.y - (half_sz.y - top_drop - 2.0), p.y - (half_sz.y - 2.0)));
	float distance_to_card = length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-2.0;
	float blur = mix(2.2,5.8,elevation);
	float alpha = clamp(exp(-pow(max(distance_to_card,0.0)/blur,2.0))*mix(0.10,0.24,elevation)*shadow_strength, 0.0, 0.72);
	COLOR = vec4(shadow_tint,alpha);
}
