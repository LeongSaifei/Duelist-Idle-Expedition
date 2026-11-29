shader_type canvas_item;
render_mode unshaded;

uniform float pixel_step = 1.0;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float frame_alpha(sampler2D sheet, vec2 uv) {
	if (any(lessThan(uv, frame_uv.xy)) || any(greaterThanEqual(uv, frame_uv.zw))) {
		return 0.0;
	}
	return texture(sheet, uv).a;
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	vec2 px = TEXTURE_PIXEL_SIZE * pixel_step;
	vec2 x_step = vec2(px.x, 0.0);
	vec2 y_step = vec2(0.0, px.y);
	float edge = max(
		max(frame_alpha(TEXTURE, UV - x_step), frame_alpha(TEXTURE, UV + x_step)),
		max(frame_alpha(TEXTURE, UV - y_step), frame_alpha(TEXTURE, UV + y_step))
	);
	float alpha = max(sprite.a, edge * 0.95);
	vec3 ink = mix(vec3(1.0), sprite.rgb, sprite.a / max(alpha, 0.0001));
	COLOR = vec4(ink, alpha) * tint;
}
