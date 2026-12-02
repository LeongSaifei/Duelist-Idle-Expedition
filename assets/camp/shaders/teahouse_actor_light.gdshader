shader_type canvas_item;
render_mode unshaded;

#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"

uniform float selected_boost : hint_range(0.0, 1.0) = 0.0;
uniform float hover_boost : hint_range(0.0, 1.0) = 0.0;
uniform float depth_dim : hint_range(0.0, 1.0) = 0.0;

varying vec4 v_tint;

void vertex() {
	v_tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.01) {
		discard;
	}

	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);

	// Pixel-exact directional rim lighting from upper-left shoji veranda window
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a_top = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
	float a_left = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
	float a_tl = texture(TEXTURE, UV - px).a;
	float a_bot = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_right = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;

	float rim_top = clamp(tex.a - a_top, 0.0, 1.0);
	float rim_left = clamp(tex.a - a_left, 0.0, 1.0);
	float rim_tl = clamp(tex.a - a_tl, 0.0, 1.0);
	float rim = clamp(rim_top * 0.65 + rim_left * 0.45 + rim_tl * 0.35, 0.0, 1.0);

	// Opposite-side subtle silhouette shading (bottom-right volume anchor)
	float shade_edge = clamp((tex.a - a_bot) * 0.55 + (tex.a - a_right) * 0.45, 0.0, 1.0);

	// Interior ambient color harmony matching Tea House daylight / dusk / night lanterns
	vec3 day_tint = vec3(1.02, 1.00, 0.96);
	vec3 dusk_tint = vec3(1.05, 0.92, 0.80);
	vec3 night_tint = vec3(0.76, 0.81, 0.94);
	vec3 env_tint = mix(day_tint, dusk_tint, twilight * 0.72);
	env_tint = mix(env_tint, night_tint, night * 0.76);

	vec3 day_rim = vec3(1.00, 0.95, 0.78);
	vec3 dusk_rim = vec3(1.00, 0.76, 0.44);
	vec3 night_rim = vec3(0.76, 0.88, 1.00);
	vec3 rim_col = mix(day_rim, dusk_rim, twilight * 0.82);
	rim_col = mix(rim_col, night_rim, night * 0.78);

	// Warm lantern highlight boost on hover / selection
	float focus = max(selected_boost, hover_boost * 0.65);
	vec3 color = tex.rgb * mix(env_tint, vec3(1.06, 1.02, 0.95), focus * 0.55);

	// Gentle back-row atmospheric depth recession (lifted cleanly when hovered/selected)
	float rec = depth_dim * (1.0 - focus);
	color = mix(color, color * vec3(0.92, 0.91, 0.93), rec);

	// Subtle volume shading on shadow-side edges + crisp directional rim glow on light-facing edges
	color *= (1.0 - shade_edge * 0.14);
	float rim_strength = mix(0.24, 0.36, focus) * mix(1.0, 0.85, night * 0.5);
	color *= mix(0.84, 1.0, camp_window_transmission());
	color += rim_col * rim * rim_strength * camp_window_transmission();

	// Warm soft golden focus edge pulse when selected
	if (selected_boost > 0.01) {
		float all_edge = clamp(rim + shade_edge, 0.0, 1.0);
		color += vec3(1.0, 0.86, 0.50) * all_edge * selected_boost * 0.14;
	}

	COLOR = vec4(color, tex.a) * v_tint;
}
