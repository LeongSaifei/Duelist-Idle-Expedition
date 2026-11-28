shader_type canvas_item;
render_mode unshaded;

global uniform vec3 camp_daylight;

uniform vec4 uv_bounds = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 frame_uv_clamp = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 light_dir = vec2(-0.62, -0.78);
uniform vec2 fill_dir = vec2(0.75, -0.66);
uniform float sun_exposure : hint_range(0.0, 1.5) = 1.0;
uniform float fill_strength : hint_range(0.0, 1.5) = 0.55;
uniform float rim_strength : hint_range(0.0, 1.0) = 0.44;
uniform float depth_dim : hint_range(0.0, 1.0) = 0.0;
uniform float hover_lift : hint_range(0.0, 1.0) = 0.0;

bool in_frame(vec2 uv) {
	return uv.x >= frame_uv_clamp.x && uv.x <= frame_uv_clamp.z && uv.y >= frame_uv_clamp.y && uv.y <= frame_uv_clamp.w;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}
	vec3 col = tex.rgb * COLOR.rgb;

	float night = clamp(camp_daylight.x, 0.0, 1.0);
	float twilight = clamp(camp_daylight.y, 0.0, 1.0);

	// Normalized position within the hero's visible silhouette (0=top/left, 1=bottom/right)
	vec2 local_uv = clamp((UV - uv_bounds.xy) / max(uv_bounds.zw, vec2(0.0001)), vec2(0.0), vec2(1.0));

	// Key sunlight / moonlight color + warm Chochin lantern / hibachi fill color
	vec3 day_key = vec3(1.00, 0.94, 0.78);
	vec3 dusk_key = vec3(1.00, 0.80, 0.54);
	vec3 night_key = vec3(0.72, 0.86, 1.00);
	vec3 key_col = mix(mix(day_key, dusk_key, twilight * 0.82), night_key, night * 0.85);
	vec3 lantern_col = vec3(1.00, 0.81, 0.48);
	vec3 tatami_bounce = mix(vec3(0.96, 0.90, 0.74), vec3(0.62, 0.68, 0.82), night * 0.75);

	// 1. Luminous 3-point indoor lighting (bright key light + warm lantern fill + gentle form shade, never muddy)
	vec2 centered = (local_uv - vec2(0.5, 0.44)) * 2.0;
	float ndotl = clamp(dot(centered, normalize(light_dir)), -1.0, 1.0);
	float ndotf = clamp(dot(centered, normalize(fill_dir)), -1.0, 1.0);
	float key_side = smoothstep(-0.22, 0.85, ndotl);
	float shadow_side = smoothstep(0.10, 0.95, -ndotl);
	float fill_side = smoothstep(-0.10, 0.90, ndotf);

	// Overall warm room ambient lift so characters feel sunlit & alive inside the bright tatami hall
	float amb_boost = mix(0.075, 0.045, night) + sun_exposure * 0.035;
	col = col * (1.0 + amb_boost) + key_col * (0.030 * (1.0 - night * 0.35));

	// Sunlit key side glow
	col = mix(col, col * vec3(1.13, 1.09, 1.02) + key_col * 0.085, key_side * (0.68 + sun_exposure * 0.22) * (1.0 - night * 0.25));

	// Gentle luminous shadow side (only soft 7% depth modeling, warmed by lantern bounce)
	col *= mix(vec3(1.0), mix(vec3(0.93, 0.91, 0.93), vec3(0.86, 0.88, 0.96), night), shadow_side * 0.65);

	// Warm Chochin lantern & hibachi secondary fill light
	col += lantern_col * (col * 0.14 + vec3(0.048)) * fill_side * fill_strength * mix(0.72, 1.12, max(night, twilight * 0.55));

	// 2. Warm cream tatami floor bounce light rising softly onto legs/hem + subtle sole grounding
	float bounce_band = smoothstep(0.42, 0.84, local_uv.y) * (1.0 - smoothstep(0.88, 1.0, local_uv.y));
	col += tatami_bounce * bounce_band * 0.055 * (1.0 - night * 0.45);
	float foot_ao = smoothstep(0.88, 1.0, local_uv.y);
	col *= mix(vec3(1.0), vec3(0.89, 0.85, 0.84), foot_ao * 0.72);

	// 3. Soft overhead skylight & lantern dome on head and shoulders
	float top_lift = 1.0 - smoothstep(0.0, 0.38, local_uv.y);
	col += mix(key_col, lantern_col, 0.35) * top_lift * 0.075 * (1.0 - night * 0.25);

	// 4. Crisp 1-texel backlit key rim + warm lantern secondary catchlight
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 dir_step = normalize(light_dir);
	vec2 fill_step = normalize(fill_dir);
	vec2 uv_light = UV + dir_step * px;
	vec2 uv_up = UV + vec2(0.0, -1.0) * px;
	vec2 uv_side = UV + vec2(sign(dir_step.x), 0.0) * px;
	vec2 uv_fill = UV + fill_step * px;
	float a_light = in_frame(uv_light) ? texture(TEXTURE, uv_light).a : 0.0;
	float a_up = in_frame(uv_up) ? texture(TEXTURE, uv_up).a : 0.0;
	float a_side = in_frame(uv_side) ? texture(TEXTURE, uv_side).a : 0.0;
	float a_fill = in_frame(uv_fill) ? texture(TEXTURE, uv_fill).a : 0.0;
	float edge_key = max(step(a_light, 0.25), max(step(a_side, 0.25) * 0.78, step(a_up, 0.25) * 0.82));
	float rim_mask = clamp(edge_key, 0.0, 1.0) * (1.0 - foot_ao * 0.80);
	col = mix(col, max(col + key_col * 0.44, key_col * 0.94), rim_mask * rim_strength);

	float fill_rim = step(a_fill, 0.25) * (1.0 - rim_mask * 0.7) * (1.0 - foot_ao * 0.80);
	col += lantern_col * fill_rim * 0.22 * fill_strength * mix(0.75, 1.15, max(night, twilight * 0.6));

	// 5. Subtle airy back-row depth haze (bright & readable, softly recessed behind foreground heroes)
	col = mix(col, col * vec3(0.95, 0.94, 0.95) + key_col * 0.028, depth_dim * (1.0 - rim_mask * 0.6));

	// 6. Interactive warm lantern lift on hover / selection
	col += vec3(0.11, 0.088, 0.048) * hover_lift;

	COLOR = vec4(clamp(col, vec3(0.0), vec3(1.0)), tex.a * COLOR.a);
}
