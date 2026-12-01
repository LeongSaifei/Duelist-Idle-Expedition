shader_type canvas_item;
render_mode unshaded;
#include "res://assets/camp/shaders/camp_lighting.gdshaderinc"
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec2 extent = vec2(1206.0, 124.0);
#include "res://assets/camp/shaders/camp_air_field.gdshaderinc"

void fragment() {
	COLOR = camp_air_at(UV, extent, ui_motion_enabled, opacity);
}
