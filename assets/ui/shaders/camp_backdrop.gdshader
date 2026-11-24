shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/camp_lighting.gdshaderinc"
uniform bool cast_shadow = false;

void vertex() {
	if (cast_shadow) {
		// Keep the contact edge anchored at the foot of the building.
		VERTEX.x -= UV.y * 16.0 * camp_daylight.z;
		VERTEX.y += UV.y * 3.0 * camp_daylight.y;
	}
}

void fragment() {
	COLOR.rgb = camp_ambient(COLOR.rgb);
	if (cast_shadow) {
		COLOR.a *= 1.0 + 0.42 * camp_daylight.y - 0.55 * camp_daylight.x;
	}
}
