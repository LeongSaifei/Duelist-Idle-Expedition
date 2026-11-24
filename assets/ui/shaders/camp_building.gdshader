shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
#include "res://assets/ui/shaders/camp_windows.gdshaderinc"
#include "res://assets/ui/shaders/camp_ground_light.gdshaderinc"
#include "res://assets/ui/shaders/camp_roof_weather.gdshaderinc"
uniform bool preserve_base_color = false;
uniform float hover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float press_amount : hint_range(0.0, 1.0) = 0.0;
uniform float motion_enabled = 1.0;
varying vec4 vertex_tint;
varying vec2 camp_position;
void vertex() {
	vertex_tint = COLOR;
	camp_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 color = tex.rgb;
	if (!preserve_base_color) {
		color = mix(vec3(luminance), tex.rgb, 0.83);
		// Existing static grade for the other town buildings.
		color = mix(color, vec3(0.66, 0.62, 0.50), 0.18 * (1.0 - luminance));
		color += vec3(0.035, 0.030, 0.020);
	}
	vec2 scene_uv = camp_coordinates(camp_position);
	float facing = 1.0 - smoothstep(0.1, 0.85, UV.y);
	float art_height = abs(dFdy(camp_position.y)) / max(abs(dFdy(UV.y)), 0.000001);
	vec4 weather = camp_roof_weather(color, UV, camp_position, art_height, TIME, motion_enabled);
	color = camp_surface_light(weather.rgb, scene_uv, TIME * motion_enabled, facing);
	// A narrow upper-left silhouette highlight, clipped to the original alpha.
	float exposed_edge = max(tex.a - texture(TEXTURE, UV - TEXTURE_PIXEL_SIZE * vec2(1.0, 1.0)).a, 0.0);
	color += mix(vec3(0.12, 0.085, 0.035), vec3(0.05, 0.075, 0.12), camp_daylight.x)
		* exposed_edge * facing * lighting_strength;
	// A little light from the path reaches nearby steps and lower walls.
	color += vec3(0.26, 0.14, 0.05) * (0.13 + tex.rgb) * camp_ground_spill(camp_position);
	vec3 mask = camp_window_mask(UV);
	float lit = camp_window_emission(mask, tex.rgb);
	color = camp_lamplight(camp_wall_light(color, tex.rgb, mask), lit);
	color = max(color, tex.rgb * clamp(lit, 0.0, 1.0) * camp_lamps());
	float rim = 0.0;
	vec2 offset = TEXTURE_PIXEL_SIZE * 3.0;
	rim = max(rim, texture(TEXTURE, UV + vec2(offset.x, 0.0)).a);
	rim = max(rim, texture(TEXTURE, UV - vec2(offset.x, 0.0)).a);
	rim = max(rim, texture(TEXTURE, UV + vec2(0.0, offset.y)).a);
	rim = max(rim, texture(TEXTURE, UV - vec2(0.0, offset.y)).a);
	float outline = max(rim - tex.a, 0.0) * hover_amount;
	float light = hover_amount * (0.13 + 0.025 * sin(TIME * motion_enabled * 1.4 + UV.y * 3.0));
	color += vec3(1.0, 0.74, 0.33) * (light + press_amount * 0.16);
	color = mix(color, vec3(1.0, 0.83, 0.48), outline);
	// The guard stays in front of the warm room visible through the lookout.
	float room = mask.b * camp_lamps() * (1.0 - tex.a);
	color = mix(color, vec3(0.79, 0.50, 0.24), room);
	float alpha = max(tex.a + room * 0.66, outline * 0.85);
	vec3 water = camp_ambient(vec3(0.80, 0.89, 0.92));
	float covered = alpha * (1.0 - weather.a) + weather.a;
	COLOR = vec4((color * alpha * (1.0 - weather.a) + water * weather.a) / max(covered, 0.00001), covered) * vertex_tint;
}
