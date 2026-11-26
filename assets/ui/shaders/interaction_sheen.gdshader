shader_type canvas_item;
render_mode unshaded;
// Tactile Japanese wood/washi/seal physical feedback:
// - Hover: subtle overhead sunlight catch-light strictly on the upper bevel (never fogs text).
// - Press: physical recessed shadow occlusion (darkens & seats downward — zero white flash, zero Material ripple).
// - Primary Seal Press (seal_mode > 0.5): brief deep-cinnabar hanko ink-settle rim with subtle paper-fiber texture.
uniform vec2 extent = vec2(100.0, 36.0);
uniform vec2 origin = vec2(0.0);
uniform float hover_amount = 0.0;
uniform float click_amount = 0.0;
uniform float sweep = 0.0;
uniform float seal_mode = 0.0;
varying vec2 position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	position = VERTEX;
}

void fragment() {
	vec2 p = position - origin;
	vec2 uv = p / max(extent, vec2(1.0));
	float press = clamp(click_amount, 0.0, 1.0);
	float hov = clamp(hover_amount, 0.0, 1.0) * (1.0 - press * 0.85);

	// 1. Hover: crisp 2px overhead sunlit bevel catch-light only — zero cloudy glow over button copy.
	float top_bevel = exp(-max(p.y, 0.0) * 0.72) * smoothstep(0.0, 3.0, p.x) * smoothstep(0.0, 3.0, extent.x - p.x);
	vec3 col = vec3(1.0, 0.97, 0.89);
	float alpha = hov * top_bevel * 0.16;

	// 2. Press: physical recessed shadow occlusion (top inner shadow deepens + gentle tonal press dip, never bright/white).
	if (press > 0.001) {
		float top_recess = exp(-max(p.y, 0.0) * 0.24);
		float side_recess = exp(-min(max(p.x, 0.0), max(extent.x - p.x, 0.0)) * 0.45) * 0.35;
		float fiber = 0.82 + 0.18 * hash(floor(p * 1.2));
		// Standard wood/paper button: warm dark umber recession shadow.
		vec3 wood_shadow = vec3(0.14, 0.10, 0.06);
		float wood_alpha = press * (0.07 + top_recess * 0.18 + side_recess * 0.10) * fiber;

		// Primary Vermilion Seal: deep cinnabar hanko ink-settle along inner perimeter + weighted center press.
		float edge_d = min(min(max(p.x, 0.0), max(extent.x - p.x, 0.0)), min(max(p.y, 0.0), max(extent.y - p.y, 0.0)));
		float stamp_rim = exp(-pow((edge_d - 1.5) / 1.4, 2.0)) * fiber;
		vec3 seal_ink = vec3(0.26, 0.07, 0.04);
		float seal_alpha = press * (0.10 + top_recess * 0.16 + stamp_rim * 0.22);

		vec3 press_col = mix(wood_shadow, seal_ink, seal_mode);
		float press_a = mix(wood_alpha, seal_alpha, seal_mode);
		// Blend press occlusion cleanly over any residual hover highlight.
		float out_a = press_a + alpha * (1.0 - press_a);
		col = (press_col * press_a + col * alpha * (1.0 - press_a)) / max(out_a, 0.0001);
		alpha = out_a;
	}

	COLOR = vec4(col, clamp(alpha, 0.0, 0.42));
}
