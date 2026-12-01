shader_type canvas_item;
render_mode unshaded;

// Real-time 560x350 pixel-quantized lighting & atmosphere shader for Forge close-up tabletops.
// mode: 0 = Smelt furnace, 1 = Inscriptions anvil, 2 = Doctrines scroll desk, 3 = Oils copper cauldron.
uniform int mode = 0;
global uniform float ui_shader_time;
global uniform float ui_motion_enabled;
uniform float action_flare : hint_range(0.0, 1.0) = 0.0;
uniform float heat_level : hint_range(0.0, 1.0) = 0.35;
uniform float danger_flare : hint_range(0.0, 1.0) = 0.0;
uniform vec4 oil_tint : source_color = vec4(0.84, 0.30, 0.18, 1.0);
uniform float night_amt : hint_range(0.0, 1.0) = 0.0;
uniform float twilight_amt : hint_range(0.0, 1.0) = 0.0;
uniform vec2 pointer_uv = vec2(-1.0, -1.0);
uniform float pointer_active : hint_range(0.0, 1.0) = 0.0;

float radial_pool(vec2 uv, vec2 center, vec2 radii) {
	vec2 d = (uv - center) / max(radii, vec2(0.001));
	return exp(-dot(d, d) * 2.15);
}

void fragment() {
	vec2 px = floor(UV * vec2(560.0, 350.0));
	vec2 q_uv = (px + 0.5) / vec2(560.0, 350.0);
	float t = ui_shader_time * ui_motion_enabled;

	// Subtle quantized heat-shimmer rising above roaring furnace (mode 0) & copper cauldron (mode 3)
	vec2 sample_uv = UV;
	if (ui_motion_enabled > 0.5 && mode == 0) {
		float shim_mask = radial_pool(q_uv, vec2(0.500, 0.340), vec2(0.115, 0.145));
		float wave_x = sin(q_uv.y * 78.0 - t * 11.5 + sin(q_uv.x * 24.0)) * (0.0014 + action_flare * 0.0018);
		sample_uv.x += wave_x * shim_mask;
	} else if (ui_motion_enabled > 0.5 && mode == 3) {
		float shim_mask = radial_pool(q_uv, vec2(0.500, 0.380), vec2(0.145, 0.120));
		float wave_x = sin(q_uv.y * 64.0 - t * 7.8 + q_uv.x * 16.0) * (0.0011 + action_flare * 0.0015);
		sample_uv.x += wave_x * shim_mask;
	}

	vec4 tex = texture(TEXTURE, sample_uv);
	vec3 color = tex.rgb;
	// Gentle daylight/night workshop atmosphere harmony (keeps craft surfaces crisp & warm).
	color = mix(color, color * vec3(0.86, 0.89, 0.98), night_amt * 0.34);
	color = mix(color, color * vec3(1.04, 0.95, 0.87), twilight_amt * 0.20);

	if (mode == 0) {
		// ── 材料熔炉特写：红砖炉心跃动暖光 + 导流石槽熔液脉冲 + 周边木石暖反光 ──
		float flick = 0.90 + 0.06 * sin(t * 8.2) + 0.04 * sin(t * 14.1 + 1.3);
		float boost = 1.0 + action_flare * 1.15 + heat_level * 0.38;
		float hearth = radial_pool(q_uv, vec2(0.500, 0.435), vec2(0.155, 0.185)) * flick;
		float bounce = radial_pool(q_uv, vec2(0.500, 0.650), vec2(0.320, 0.280)) * flick;
		color += vec3(1.00, 0.54, 0.18) * hearth * (0.36 + night_amt * 0.14) * boost;
		color += vec3(1.00, 0.46, 0.16) * bounce * (0.14 + night_amt * 0.10) * boost;
		// Molten stone channel glow when pouring!
		float chute = smoothstep(0.032, 0.006, abs(q_uv.y - 0.474)) * smoothstep(0.57, 0.61, q_uv.x) * smoothstep(0.73, 0.68, q_uv.x);
		float wave = 0.55 + 0.45 * sin((q_uv.x * 26.0 - t * 9.5));
		color += vec3(1.00, 0.64, 0.22) * chute * (0.20 + action_flare * 0.88 * wave);
	} else if (mode == 1) {
		// ── 刀铭铁砧特写：砧面红热余光 + 锻锤白热闪烁 + 左侧熔毁炭火脉冲 ──
		float flick = 0.92 + 0.08 * sin(t * 7.4 + 0.6);
		float anvil_glow = radial_pool(q_uv, vec2(0.500, 0.505), vec2(0.155, 0.130)) * flick;
		color += mix(vec3(1.00, 0.56, 0.20), vec3(1.00, 0.93, 0.74), action_flare) * anvil_glow * (0.12 + heat_level * 0.24 + action_flare * 0.58);
		// Left salvage hearth ember glow intensifies when dragging medallion or arming salvage!
		float salv_pool = radial_pool(q_uv, vec2(0.140, 0.600), vec2(0.115, 0.130)) * flick;
		color += vec3(1.00, 0.36, 0.14) * salv_pool * (0.24 + danger_flare * 0.70);
		// Soft twin overhead rack lanterns
		float lan = 0.12 + night_amt * 0.14;
		color += vec3(1.00, 0.80, 0.46) * radial_pool(q_uv, vec2(0.18, 0.16), vec2(0.24, 0.20)) * lan;
		color += vec3(1.00, 0.80, 0.46) * radial_pool(q_uv, vec2(0.82, 0.16), vec2(0.24, 0.20)) * lan;
	} else if (mode == 2) {
		// ── 工坊技艺案台特写：左上青铜油灯摇曳暖光 + 宣纸柔光 + 落印金辉 ──
		float sway = 0.93 + 0.05 * sin(t * 3.4 + 0.4) + 0.02 * sin(t * 7.1);
		float lamp = radial_pool(q_uv, vec2(0.068, 0.125), vec2(0.360, 0.400)) * sway;
		color += vec3(1.00, 0.78, 0.42) * lamp * (0.24 + night_amt * 0.18);
		float seal_bloom = radial_pool(q_uv, vec2(0.500, 0.490), vec2(0.340, 0.280));
		color += vec3(1.00, 0.76, 0.36) * seal_bloom * action_flare * 0.32;
	} else {
		// ── 战备药油铜釜特写：釜底红炭跃动 + 药油主题色微光反光 + 杉木架暖晕 ──
		float flick = 0.91 + 0.06 * sin(t * 6.8 + 1.7) + 0.03 * sin(t * 11.9);
		float boost = 1.0 + action_flare * 0.95;
		float firebox = radial_pool(q_uv, vec2(0.500, 0.678), vec2(0.135, 0.105)) * flick;
		color += vec3(1.00, 0.50, 0.16) * firebox * (0.38 + night_amt * 0.14) * boost;
		// Colored soup glow reflecting softly off cauldron rim & underside of upper shelf
		float soup_glow = radial_pool(q_uv, vec2(0.500, 0.465), vec2(0.190, 0.145)) * (0.94 + 0.06 * sin(t * 4.5));
		color += oil_tint.rgb * soup_glow * (0.24 + action_flare * 0.38);
		// Warm shelf lamp pools
		color += vec3(1.00, 0.80, 0.44) * radial_pool(q_uv, vec2(0.500, 0.240), vec2(0.400, 0.170)) * (0.12 + night_amt * 0.12);
	}

	// Interactive soft cursor warm lantern / metallic specular sweep (catches iron, copper, brass & lacquer!)
	if (pointer_active > 0.01 && pointer_uv.x >= 0.0) {
		float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
		float spec_boost = mix(0.55, 1.35, smoothstep(0.22, 0.68, luma));
		float cursor_pool = radial_pool(q_uv, pointer_uv, vec2(0.130, 0.165)) * pointer_active;
		color += vec3(1.00, 0.84, 0.56) * cursor_pool * 0.085 * spec_boost;
	}

	// Subtle quantized rising warmth motes (quiet & alive, zero noise when reduced motion)
	float mote = 0.0;
	for (int i = 0; i < 8; i++) {
		float fi = float(i);
		float mx = fract(0.14 + fi * 0.11 + sin(t * (0.18 + fi * 0.03) + fi * 1.7) * 0.035);
		float my = fract(0.80 - t * (0.030 + fi * 0.005) + fi * 0.17);
		vec2 mp = floor(vec2(mx, my) * vec2(560.0, 350.0));
		float hit = step(length(px - mp), 0.75);
		float vis = 0.40 + 0.60 * sin(t * 2.5 + fi * 2.1);
		mote = max(mote, hit * vis * step(0.10, q_uv.y) * step(q_uv.y, 0.88));
	}
	vec3 mote_col = (mode == 3) ? mix(vec3(1.0, 0.84, 0.50), oil_tint.rgb, 0.45) : vec3(1.0, 0.78, 0.42);
	color += mote_col * mote * (0.22 + action_flare * 0.28) * ui_motion_enabled;

	// Subtle cinematic warm vignette grounding all four edges of the physical workbench
	vec2 vig_d = (q_uv - vec2(0.5)) * vec2(1.05, 1.12);
	float vig = 1.0 - smoothstep(0.46, 0.84, length(vig_d)) * 0.18;
	color *= vig;

	COLOR = vec4(color, tex.a);
}
