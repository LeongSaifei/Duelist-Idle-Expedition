shader_type canvas_item;
// Pixel-quantized 560x350 Japanese Yorozuya merchant shop interior lighting shader.
// Renders warm paper chochin lantern glows, slanted clerestory daylight/moonlight shafts,
// subtle dusk tinting, and drifting golden dust motes without breaking crisp pixel density.

#include "res://assets/camp/shaders/interior_window.gdshaderinc"
uniform float time_sec = 0.0;
uniform float night_weight : hint_range(0.0, 1.0) = 0.0;
uniform float dusk_weight : hint_range(0.0, 1.0) = 0.0;
uniform float motion_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float tier_mid : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 px = floor(UV * vec2(560.0, 350.0)) + vec2(0.5);
	vec2 q_uv = px / vec2(560.0, 350.0);
	vec4 base = texture(TEXTURE, UV);
	vec3 col = base.rgb;

	// Ambient interior dusk & moonlight cooling (keep warm shop cozy, never pitch black)
	vec3 dusk_tint = mix(vec3(1.0), vec3(1.03, 0.90, 0.78), dusk_weight * 0.55);
	vec3 night_tint = mix(vec3(1.0), vec3(0.64, 0.70, 0.84), night_weight * 0.68);
	col *= dusk_tint * night_tint;

	float flicker = 1.0 + 0.035 * sin(time_sec * 3.1) * motion_enabled + 0.02 * sin(time_sec * 6.7) * motion_enabled;

	// Right paper chochin lantern warm glow (374, 86)
	vec2 l1 = vec2(374.0, 86.0);
	float d1 = length((px - l1) * vec2(1.0, 0.85));
	float glow1 = exp(-d1 * d1 / 11500.0) * (0.16 + 0.28 * night_weight + 0.12 * dusk_weight) * flicker;
	col += vec3(1.0, 0.74, 0.38) * glow1;

	// Left paper chochin lantern (unlocked at Camp Lv.5+)
	if (tier_mid > 0.5) {
		vec2 l2 = vec2(191.0, 86.0);
		float d2 = length((px - l2) * vec2(1.0, 0.85));
		float glow2 = exp(-d2 * d2 / 10500.0) * (0.15 + 0.25 * night_weight + 0.10 * dusk_weight) * flicker;
		col += vec3(1.0, 0.76, 0.42) * glow2;
	}

	// Warm counter oil-lamp bounce over the abacus & ledger (276, 198)
	vec2 lc = vec2(276.0, 198.0);
	float dc = length((px - lc) * vec2(0.75, 1.25));
	float counter_glow = exp(-dc * dc / 9000.0) * (0.08 + 0.18 * night_weight + 0.08 * dusk_weight);
	col += vec3(1.0, 0.80, 0.48) * counter_glow;

	// Slanted clerestory sun/moon light shafts from center & left lattice windows
	float sun_strength = (1.0 - night_weight * 0.72);
	vec3 shaft_col = mix(vec3(1.0, 0.94, 0.78), vec3(0.70, 0.82, 1.0), night_weight);
	float s1 = smoothstep(70.0, 118.0, px.y) * (1.0 - smoothstep(185.0, 290.0, px.y));
	float slant1 = px.x - (px.y - 72.0) * camp_window_slant();
	float beam1 = smoothstep(208.0, 224.0, slant1) * (1.0 - smoothstep(336.0, 352.0, slant1));
	float beam2 = smoothstep(42.0, 56.0, slant1) * (1.0 - smoothstep(148.0, 162.0, slant1));
	col += shaft_col * (beam1 + beam2 * 0.85) * s1 * (0.095 * sun_strength * camp_window_transmission());

	// Subtle drifting golden dust motes inside the light shafts
	if (motion_enabled > 0.5 && (beam1 + beam2) * s1 > 0.15) {
		vec2 cell = floor((px + vec2(-time_sec * 4.0, time_sec * 2.5)) / 14.0);
		vec2 local = fract((px + vec2(-time_sec * 4.0, time_sec * 2.5)) / 14.0);
		float h = hash12(cell);
		if (h > 0.86 && length(local - vec2(0.5)) < 0.16) {
			float pulse = 0.5 + 0.5 * sin(time_sec * 2.4 + h * 30.0);
			col += vec3(1.0, 0.92, 0.72) * 0.22 * pulse * s1;
		}
	}

	// Soft edge vignette keeping focus on stalls & proprietor counter
	vec2 centered = (q_uv - vec2(0.5, 0.48)) * vec2(1.45, 1.30);
	float vig = 1.0 - clamp(dot(centered, centered) * 0.22, 0.0, 0.24);
	col *= vig;

	COLOR = interior_window(base, col, UV, vec4(46,70,302,50), motion_enabled);
}
