shader_type canvas_item;
render_mode unshaded;
#include "res://assets/ui/shaders/headquarters_tone.gdshaderinc"
uniform float elapsed = 0.0;
uniform float upgrade_flash : hint_range(0.0,1.0) = 0.0;
varying vec4 vertex_tint;
void vertex() {
	vertex_tint = COLOR;
}
void fragment() {
	vec4 sprite = texture(TEXTURE, UV);
	vec3 color = headquarters_tone(sprite.rgb);
	float cloud = sin(UV.x*3.8+UV.y*2.0-elapsed*0.45)*0.5+0.5;
	color *= mix(vec3(1.0),vec3(0.93,0.95,0.97),cloud*0.45);
	float amber = smoothstep(0.12,0.30,sprite.r-sprite.b)*smoothstep(0.4,0.8,sprite.r);
	float flicker = sin(elapsed*2.1)*0.6+sin(elapsed*3.7+0.8)*0.4;
	color += vec3(0.018,0.012,0.006)*amber*flicker;
	color += vec3(0.11,0.075,0.028)*upgrade_flash;
	// Fragment COLOR already includes the source texture; multiplying it again
	// squared the timber colors and alpha, creating harsh saturated shadows.
	COLOR = vertex_tint * vec4(color,sprite.a);
}
