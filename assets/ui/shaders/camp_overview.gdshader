shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/headquarters_tone.gdshaderinc"
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
#include "res://assets/ui/shaders/camp_windows.gdshaderinc"
#include "res://assets/ui/shaders/camp_roof_weather.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float elapsed = 0.0;
uniform float upgrade_flash : hint_range(0.0,1.0) = 0.0;
uniform float hover_amount : hint_range(0.0,1.0) = 0.0;
uniform float blueprint_mode : hint_range(0.0,1.0) = 0.0;
uniform vec2 sprite_size = vec2(160.0, 140.0);
varying vec4 vertex_tint;
void vertex() {
	vertex_tint = COLOR;
}
void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	vec2 p = UV * sprite_size;
	vec4 weather = camp_roof_weather(headquarters_tone(sprite.rgb), UV, p, sprite_size.y, elapsed, motion_enabled);
	vec3 color = weather.rgb;
	float cloud = sin(UV.x*3.8+UV.y*2.0-elapsed*0.45)*0.5+0.5;
	color *= mix(vec3(1.0),vec3(0.93,0.95,0.97),cloud*0.45);
	color = camp_ambient(color);
	float air_halo = 0.0;
	if (use_procedural_light) {
		vec4 lit_res = camp_apply_procedural_lights(color, sprite.rgb, UV, TEXTURE_PIXEL_SIZE, sprite.a, elapsed, motion_enabled);
		color = lit_res.rgb;
		air_halo = lit_res.a;
	} else {
		float amber = smoothstep(0.12,0.30,sprite.r-sprite.b)*smoothstep(0.4,0.8,sprite.r);
		float flicker = sin(elapsed*2.1)*0.6+sin(elapsed*3.7+0.8)*0.4;
		color += vec3(0.018,0.012,0.006)*amber*flicker;
		vec3 mask = camp_window_mask(UV);
		color = camp_wall_light(color, sprite.rgb, mask);
		color = camp_lamplight(color, camp_window_emission(mask, sprite.rgb));
	}
	// Architectural Blueprint Elevation Mode ("天守普请台"): indigo cyanotype edge-lit drafting render!
	if (blueprint_mode > 0.001) {
		float lum = dot(sprite.rgb, vec3(0.299, 0.587, 0.114));
		vec2 px = TEXTURE_PIXEL_SIZE;
		float lum_r = dot(texture(TEXTURE, UV + vec2(px.x, 0.0)).rgb, vec3(0.299, 0.587, 0.114));
		float lum_d = dot(texture(TEXTURE, UV + vec2(0.0, px.y)).rgb, vec3(0.299, 0.587, 0.114));
		float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		float a_l = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
		float a_u = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		float edge = clamp((abs(lum - lum_r) + abs(lum - lum_d)) * 3.4 + (4.0 * sprite.a - (a_r + a_l + a_u + a_d)) * 0.9, 0.0, 1.0);
		vec3 bp_fill = mix(vec3(0.11, 0.24, 0.42), vec3(0.24, 0.46, 0.68), lum * 0.85);
		vec3 bp_line = vec3(0.84, 0.96, 1.00);
		float scan = 0.92 + 0.08 * sin((UV.y * 80.0 - elapsed * motion_enabled * 2.5));
		vec3 bp_col = mix(bp_fill, bp_line, clamp(edge * 1.15, 0.0, 1.0)) * scan;
		color = mix(color, bp_col, blueprint_mode);
		air_halo *= (1.0 - blueprint_mode);
	}
	// Unified subtle warm hover lift & atmospheric rim highlight (zero wireframe outline).
	float hover_rim = 0.0;
	if (hover_amount > 0.001) {
		vec2 off = TEXTURE_PIXEL_SIZE * 1.5;
		float nbr = max(
			max(texture(TEXTURE, UV + vec2(off.x, 0.0)).a, texture(TEXTURE, UV - vec2(off.x, 0.0)).a),
			max(texture(TEXTURE, UV + vec2(0.0, off.y)).a, texture(TEXTURE, UV - vec2(0.0, off.y)).a)
		);
		hover_rim = max(nbr - sprite.a, 0.0) * hover_amount;
		float pulse = 0.88 + 0.12 * sin(elapsed * motion_enabled * 2.2 + UV.y * 3.0);
		color += vec3(0.12, 0.088, 0.038) * hover_amount * pulse * sprite.a;
		if (sprite.a < 0.05 && hover_rim > 0.01) {
			color = vec3(1.0, 0.84, 0.48);
		} else {
			color = mix(color, vec3(1.0, 0.86, 0.52), hover_rim * 0.55);
		}
	}
	if (upgrade_flash > 0.001) {
		float wave = 0.5 + 0.5 * sin((1.0 - UV.y) * 5.0 - (1.0 - upgrade_flash) * 8.0);
		color += vec3(0.18, 0.13, 0.048) * upgrade_flash * (0.65 + 0.35 * wave) * sprite.a;
	}
	float base_alpha = max(max(sprite.a, air_halo * 0.46), hover_rim * 0.52);
	float covered = base_alpha * (1.0 - weather.a) + weather.a;
	vec3 water = camp_ambient(vec3(0.80, 0.89, 0.92));
	COLOR = vertex_tint * vec4((color * base_alpha * (1.0 - weather.a) + water * weather.a) / max(covered, 0.00001), covered);
}
