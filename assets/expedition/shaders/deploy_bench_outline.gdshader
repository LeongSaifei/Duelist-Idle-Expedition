shader_type canvas_item;
render_mode unshaded;

uniform bool muted = false;
uniform float pixel_step = 1.0;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

float frame_mask(vec2 uv) {
	return float(all(greaterThanEqual(uv, frame_uv.xy)) && all(lessThan(uv, frame_uv.zw)));
}

void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	if (muted) {
		float gray = dot(sprite.rgb, vec3(0.2126, 0.7152, 0.0722));
		COLOR = vec4(vec3(mix(0.28, 0.69, gray)), sprite.a * 0.78) * tint;
	} else {
		vec2 px = TEXTURE_PIXEL_SIZE * pixel_step;
		vec2 x_step = vec2(px.x, 0.0);
		vec2 y_step = vec2(0.0, px.y);
		vec2 left = UV - x_step;
		vec2 right = UV + x_step;
		vec2 top = UV - y_step;
		vec2 bottom = UV + y_step;
		float edge = max(
			max(texture(TEXTURE, left).a * frame_mask(left), texture(TEXTURE, right).a * frame_mask(right)),
			max(texture(TEXTURE, top).a * frame_mask(top), texture(TEXTURE, bottom).a * frame_mask(bottom))
		);
		float alpha = max(sprite.a, edge * 0.95);
		vec3 ink = mix(vec3(1.0), sprite.rgb, sprite.a / max(alpha, 0.0001));
		COLOR = vec4(ink, alpha) * tint;
	}
}
