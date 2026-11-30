shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
uniform bool weather_window = false;
uniform float motion_enabled = 1.0;
uniform vec2 extent = vec2(1206.0, 124.0);
#include "res://assets/camp/shaders/camp_sky_field.gdshaderinc"

void fragment() {
	COLOR = camp_sky_at(UV, extent, motion_enabled, weather_window, FRAGCOORD.xy);
}
