shader_type canvas_item;
render_mode unshaded;
uniform vec2 card_size = vec2(80.0,120.0);
uniform float elevation : hint_range(0.0,1.0) = 0.0;
void fragment() {
	vec2 margin = vec2(12.0);
	vec2 extent = card_size+margin*2.0;
	vec2 offset = mix(vec2(0.5,1.5),vec2(3.5,6.0),elevation);
	vec2 p = UV*extent-margin-offset-card_size*0.5;
	vec2 q = abs(p)-(card_size*0.5-vec2(2.0));
	float distance_to_card = length(max(q,vec2(0.0)))+min(max(q.x,q.y),0.0)-2.0;
	float blur = mix(2.0,5.5,elevation);
	float alpha = exp(-pow(max(distance_to_card,0.0)/blur,2.0))*mix(0.10,0.24,elevation);
	COLOR = vec4(0.20,0.22,0.17,alpha);
}
