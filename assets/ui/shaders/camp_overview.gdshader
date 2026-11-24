shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/headquarters_tone.gdshaderinc"
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
#include "res://assets/ui/shaders/camp_windows.gdshaderinc"
#include "res://assets/ui/shaders/camp_roof_weather.gdshaderinc"
uniform float motion_enabled = 1.0;
uniform float elapsed = 0.0;
uniform float upgrade_flash : hint_range(0.0,1.0) = 0.0;
varying vec4 vertex_tint;
void vertex() {
	vertex_tint = COLOR;
}
void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	vec2 p = UV * vec2(160.0, 140.0);
	vec4 weather = camp_roof_weather(headquarters_tone(sprite.rgb), UV, p, 140.0, elapsed, motion_enabled);
	vec3 color = weather.rgb;
	float cloud = sin(UV.x*3.8+UV.y*2.0-elapsed*0.45)*0.5+0.5;
	color *= mix(vec3(1.0),vec3(0.93,0.95,0.97),cloud*0.45);
	float amber = smoothstep(0.12,0.30,sprite.r-sprite.b)*smoothstep(0.4,0.8,sprite.r);
	float flicker = sin(elapsed*2.1)*0.6+sin(elapsed*3.7+0.8)*0.4;
	color += vec3(0.018,0.012,0.006)*amber*flicker;
	vec3 mask = camp_window_mask(UV);
	color = camp_wall_light(camp_ambient(color), sprite.rgb, mask);
	color = camp_lamplight(color, camp_window_emission(mask, sprite.rgb));
	color += vec3(0.11,0.075,0.028)*upgrade_flash;
	// Fragment COLOR already includes the source texture; multiplying it again
	// squared the timber colors and alpha, creating harsh saturated shadows.
	float covered = sprite.a * (1.0 - weather.a) + weather.a;
	vec3 water = camp_ambient(vec3(0.80, 0.89, 0.92));
	COLOR = vertex_tint * vec4((color * sprite.a * (1.0 - weather.a) + water * weather.a) / max(covered, 0.00001), covered);
}
