shader_type canvas_item;
render_mode unshaded;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	// COLOR already includes the sprite texture and its per-actor modulation.
	// Mix light into opaque texels, rather than multiplying dark fur by white.
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.94, 0.78), hit_flash * 0.75);
}
