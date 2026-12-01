extends SceneTree
## Regression suite for Combat Impact VFX & Audio Polish 2.0:
## - Pillar 1: 3-beat pixel starbursts, gravity-driven bouncing debris, wave-long persistent battle scars
## - Pillar 2: Two-stage elemental hit flash, hitstop local target jitter, strong-contrast woodblock kill-flash, shockwaves & micro-zoom punch
## - Pillar 3: Guard/parry/shell/heavy-sub procedural cues & short-window combat pitch tension
## - Invariants: Zero view_zoom/view_pan mutation, layer lockstep, reduced-motion cleanup, zero light-slot pollution.

const Battle := preload("res://scripts/views/expedition/battle/expedition_battle.gd")
const ImpactPolish := preload("res://scripts/views/expedition/battle/expedition_impact_polish.gd")
const Examples := preload("res://scripts/battle_art/board_art_examples.gd")
const UiAudio := preload("res://scripts/views/shared/audio/ui_audio.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + label)


func run() -> void:
	_test_audio_cues_and_pcm_peaks()
	_test_two_stage_elemental_flash_and_combo_pitch()
	_test_bouncing_debris_and_caps()

	var battle := Battle.new()
	root.add_child(battle)
	battle.size = Vector2(1120, 700)
	var map: Dictionary = Examples.expedition_map("pass").map

	_test_guard_sfx_and_elemental_shader_param(battle, map)
	battle.clear()
	_test_hitstop_jitter_kill_flash_zoom_lockstep(battle, map)
	battle.clear()
	_test_scars_wave_lifecycle_and_reduced_motion(battle, map)
	battle.clear()

	battle.queue_free()
	await process_frame
	print("IMPACT_VFX_POLISH_RESULT: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _pcm_metrics(wav: AudioStreamWAV) -> Dictionary:
	if wav == null or wav.data.size() < 4:
		return {"samples": 0, "peak": 0.0, "rms": 0.0}
	var raw: PackedByteArray = wav.data
	var n := raw.size() / 2
	var peak := 0.0
	var sq := 0.0
	for i in n:
		var lo := int(raw[i * 2])
		var hi := int(raw[i * 2 + 1])
		var s := lo | (hi << 8)
		if s >= 32768:
			s -= 65536
		var v := absf(float(s) / 32768.0)
		if v > peak:
			peak = v
		sq += v * v
	return {"samples": n, "peak": peak, "rms": sqrt(sq / maxf(1.0, float(n)))}


func _test_audio_cues_and_pcm_peaks() -> void:
	for kind: String in ["parry_clang", "guard_block", "shell_deflect", "heavy_sub"]:
		check(UiAudio.KNOWN_KINDS.has(kind), "UiAudio.KNOWN_KINDS registers %s" % kind)
		check(UiAudio.KIND_COOLDOWN_MS.has(kind), "UiAudio.KIND_COOLDOWN_MS registers %s" % kind)
	var cues := {
		"parry_clang": UiAudio._build_parry_clang(),
		"guard_block": UiAudio._build_guard_block(),
		"shell_deflect": UiAudio._build_shell_deflect(),
		"heavy_sub": UiAudio._build_heavy_sub(),
	}
	for name: String in cues.keys():
		var m := _pcm_metrics(cues[name])
		check(int(m.samples) > 1000, "%s PCM has substantial duration (%d samples)" % [name, int(m.samples)])
		check(float(m.rms) > 0.02, "%s PCM is audible (rms=%.4f)" % [name, float(m.rms)])
		check(float(m.peak) <= 0.985, "%s PCM has zero hard clipping (peak=%.4f)" % [name, float(m.peak)])


func _test_two_stage_elemental_flash_and_combo_pitch() -> void:
	var polish := ImpactPolish.new()
	var host := Battle.new()
	host._motion_enabled = true
	host.snapshot = {"paused": false}
	# Verify two-stage elemental flash transitions from ivory onset to element hue
	for mat: String in ["fire", "ice", "electric", "toxin", "arcane", "guard"]:
		var uid := "u_" + mat
		polish.flash_meta[uid] = {"color": polish.material_flash_color(mat), "age": 0.0}
		var stage1 := polish.flash_color_for(uid)
		polish.flash_meta[uid]["age"] = 0.085
		var stage2 := polish.flash_color_for(uid)
		var target := polish.material_flash_color(mat)
		check(stage1.r > 0.82 and stage1.g > 0.80, "Stage 1 flash for %s is white-hot ivory (got %s)" % [mat, str(stage1)])
		check(stage2.is_equal_approx(target), "Stage 2 flash for %s settles on element hue (got %s vs %s)" % [mat, str(stage2), str(target)])
		check(not stage1.is_equal_approx(stage2), "Stage 1 and Stage 2 flash differ visually for %s" % mat)

	# Combo pitch ramp & reset
	check(is_equal_approx(polish.combo_pitch_multiplier(), 1.0), "Initial combo pitch multiplier is 1.0")
	for i in 8:
		polish.register_hit(host, "t1", Vector2(4, 3), Vector2(4, 3.4), Vector2.RIGHT, Vector2.RIGHT, "blade", Color.WHITE, false, false, false)
	var ramped := polish.combo_pitch_multiplier()
	check(ramped > 1.04 and ramped <= 1.056, "Combo pitch ramps within +4..+5.5%% cap (got %.4f)" % ramped)
	polish.advance(ImpactPolish.COMBO_WINDOW_SECONDS + 0.1)
	check(is_equal_approx(polish.combo_pitch_multiplier(), 1.0), "Combo pitch resets to 1.0 after quiet window")
	host.free()


func _test_bouncing_debris_and_caps() -> void:
	var polish := ImpactPolish.new()
	var host := Battle.new()
	root.add_child(host)
	host.size = Vector2(1120, 700)
	host._motion_enabled = true
	host.snapshot = {"paused": false}

	# Spawn one heavy burst and trace debris bounce physics
	polish.register_hit(host, "e1", Vector2(5.0, 3.0), Vector2(5.0, 3.5), Vector2.RIGHT, Vector2(0.8, -0.6), "fire", Color("#ff9852"), true, false, false)
	check(polish.impact_bursts.size() == 1, "Single hit spawns 1 three-beat starburst")
	check(polish.debris.size() == 5, "Heavy hit spawns 5 debris particles (got %d)" % polish.debris.size())
	check(float(polish.debris[0].z) > 0.05, "Debris spawns airborne above ground plane")

	var saw_bounce := false
	var saw_settled := false
	for _step in 65:
		polish.advance(0.01)
		for p: Dictionary in polish.debris:
			if bool(p.bounced):
				saw_bounce = true
				if is_zero_approx(float(p.z)) and is_zero_approx(float(p.vz)):
					saw_settled = true
	check(saw_bounce, "Gravity-driven debris bounces off ground plane")
	check(saw_settled or polish.debris.size() < 5, "Debris settles cleanly or expires without NaN")

	# Stress-test caps
	for i in 45:
		polish.register_hit(host, "e1", Vector2(5.0, 3.0), Vector2(5.0 + float(i % 4) * 0.1, 3.5), Vector2.RIGHT, Vector2.RIGHT, "fire", Color("#ff9852"), true, true, false, "arrow")
	check(polish.impact_bursts.size() <= ImpactPolish.MAX_BURSTS, "Starburst cap <= %d (got %d)" % [ImpactPolish.MAX_BURSTS, polish.impact_bursts.size()])
	check(polish.debris.size() <= ImpactPolish.MAX_DEBRIS, "Debris cap <= %d (got %d)" % [ImpactPolish.MAX_DEBRIS, polish.debris.size()])
	check(polish.battle_scars.size() <= ImpactPolish.MAX_SCARS, "Battle scars cap <= %d (got %d)" % [ImpactPolish.MAX_SCARS, polish.battle_scars.size()])
	check(polish.shockwaves.size() <= ImpactPolish.MAX_SHOCKWAVES, "Shockwaves cap <= %d (got %d)" % [ImpactPolish.MAX_SHOCKWAVES, polish.shockwaves.size()])
	host.queue_free()


func _unit(id: String, visual: String, team: String, pos: Vector2, hp: float = 200.0, boss: bool = false) -> Dictionary:
	return {
		"id": id,
		"name": id,
		"visual": visual,
		"team": team,
		"position": pos,
		"facing": Vector2.RIGHT if team == "blue" else Vector2.LEFT,
		"hp": hp,
		"max_hp": 200.0,
		"phase": "idle",
		"boss": boss,
		"radius": 0.48 if boss else 0.32,
	}


func _make_snap(map: Dictionary, units: Array, hits: Array, wave: int = 1, finished: bool = false) -> Dictionary:
	return {
		"map": map,
		"stage_id": "impact_polish_qa",
		"wave": wave,
		"phase": "combat",
		"paused": false,
		"finished": finished,
		"units": units,
		"hits": hits,
		"projectiles": [],
		"swings": {},
		"swing_ticks": {},
		"settlement": {},
	}


func _test_guard_sfx_and_elemental_shader_param(battle: Battle, map: Dictionary) -> void:
	var heard: Array[String] = []
	battle.sfx_requested.connect(func(kind: String, _db: float, _side: int): heard.append(kind))

	var u_iron := _unit("iron", "Humans/Monk/IronFist", "blue", Vector2(4.0, 3.5))
	var u_guard := _unit("guard", "Humans/Knight/Guardian", "blue", Vector2(4.0, 5.0))
	var u_crab := _unit("crab", "Monsters/Abyssal/CrabBrute", "red", Vector2(7.0, 3.5))
	var u_mage := _unit("mage", "Humans/Warlock/Electromancer", "blue", Vector2(3.0, 4.0))
	var u_pyro := _unit("pyro", "Humans/Warlock/Pyromancer", "blue", Vector2(3.0, 5.2))
	var u_foe := _unit("foe", "Monsters/Undead/BoneReaper", "red", Vector2(7.0, 5.0))
	var u_foe2 := _unit("foe2", "Monsters/Undead/DreadKnight", "red", Vector2(7.2, 5.6))
	var units := [u_iron, u_guard, u_crab, u_mage, u_pyro, u_foe, u_foe2]

	battle.set_snapshot(_make_snap(map, units, [], 1))
	heard.clear()

	# Trigger 3 distinct guard classes + 1 heavy electric hit (layers heavy_sub) + 1 fire hit (warm flame flash)
	var hits := [
		{"serial": 1, "source_id": "foe", "source_visual": "Monsters/Undead/BoneReaper", "target_id": "iron", "position": Vector2(4.0, 3.5), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 2, "source_id": "foe", "source_visual": "Monsters/Undead/BoneReaper", "target_id": "guard", "position": Vector2(4.0, 5.0), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 3, "source_id": "mage", "source_visual": "Humans/Warlock/Electromancer", "target_id": "crab", "position": Vector2(7.0, 3.5), "life": 0.25, "heavy": false, "kind": "melee"},
		{"serial": 4, "source_id": "mage", "source_visual": "Humans/Warlock/Electromancer", "target_id": "foe", "position": Vector2(7.0, 5.0), "life": 0.25, "heavy": true, "kind": "ranged", "release_index": 1},
		{"serial": 5, "source_id": "pyro", "source_visual": "Humans/Warlock/Pyromancer", "target_id": "foe2", "position": Vector2(7.2, 5.6), "life": 0.25, "heavy": true, "kind": "ranged", "release_index": 1},
	]
	battle.set_snapshot(_make_snap(map, units, hits, 1))

	check(heard.has("parry_clang"), "IronFist guard emits parry_clang (heard=%s)" % str(heard))
	check(heard.has("guard_block"), "Guardian guard emits guard_block (heard=%s)" % str(heard))
	check(heard.has("shell_deflect"), "CrabBrute guard emits shell_deflect (heard=%s)" % str(heard))
	check(heard.has("heavy_sub"), "Heavy elemental hit layers heavy_sub cue (heard=%s)" % str(heard))

	# Advance into Stage 2 of hit flash and verify shader parameter hit_flash_color is applied
	battle._process(0.06)
	var foe2_sprite: AnimatedSprite2D = battle._sprites.get("foe2")
	check(foe2_sprite != null and foe2_sprite.material is ShaderMaterial, "Target sprite has ShaderMaterial")
	if foe2_sprite != null and foe2_sprite.material is ShaderMaterial:
		var mat := foe2_sprite.material as ShaderMaterial
		var col: Color = mat.get_shader_parameter("hit_flash_color")
		check(col.r > 0.90 and col.b < 0.72, "Fire hit writes warm flame hit_flash_color to actor.gdshader (got %s)" % str(col))


func _test_hitstop_jitter_kill_flash_zoom_lockstep(battle: Battle, map: Dictionary) -> void:
	var boss := _unit("boss", "Monsters/Inferno/PitLord", "red", Vector2(7.0, 4.0), 500.0, true)
	var hero := _unit("hero", "Humans/Samurai/SwordSaint", "blue", Vector2(5.2, 4.0), 300.0, false)
	battle.set_snapshot(_make_snap(map, [hero, boss], [], 1))
	battle._process(0.02)

	var zoom_before := battle.view_zoom
	var pan_before := battle.view_pan
	var _lights_before := battle._combat_light.lights.size()

	# Boss heavy hit -> 26% dim + shockwave + hitstop jitter ONLY on struck target + zoom punch
	var boss_hit := [{
		"serial": 10,
		"source_id": "boss",
		"source_visual": "Monsters/Inferno/PitLord",
		"target_id": "hero",
		"position": Vector2(5.2, 4.0),
		"life": 0.25,
		"heavy": true,
		"kind": "melee",
		"weight": 1.3,
	}]
	battle.set_snapshot(_make_snap(map, [hero, boss], boss_hit, 1))
	check(is_equal_approx(battle._impact_polish.impact_flash_dim, 0.26), "Boss heavy triggers 26%% focus dim (got %.2f)" % battle._impact_polish.impact_flash_dim)
	check(not battle._impact_polish.impact_flash_kill, "Boss heavy is focus dim, not kill-slash gleam")
	check(battle._impact_polish.shockwaves.size() >= 1, "Boss heavy spawns expanding ground shockwave")
	check(battle._impact_polish.zoom_punch > 0.01, "Boss heavy triggers micro-zoom punch")
	check(battle._hitstop_active, "Boss heavy activates hitstop")

	# Step during hitstop: struck target jitters, attacker stays steady, layers stay in exact lockstep!
	battle._process(0.016)
	var hero_jitter := battle._impact_polish.jitter_offset_for(battle, "hero")
	var boss_jitter := battle._impact_polish.jitter_offset_for(battle, "boss")
	check(hero_jitter.length() > 0.5, "Struck target jitters during hitstop (got %s)" % str(hero_jitter))
	check(boss_jitter == Vector2.ZERO, "Attacker does NOT jitter during hitstop")
	check(is_equal_approx(battle.view_zoom, zoom_before), "Micro-zoom punch never mutates view_zoom")
	check(battle.view_pan.is_equal_approx(pan_before), "Micro-zoom punch never mutates view_pan")
	check(battle._effects.position == battle._actors.position and battle._actors.position == battle._foreground.position and battle._foreground.position == battle._overlay.position,
		"All 4 world layers stay in strict position lockstep under zoom_punch + shake")
	check(battle._effects.scale == battle._actors.scale and battle._actors.scale == battle._foreground.scale and battle._foreground.scale == battle._overlay.scale,
		"All 4 world layers stay in strict scale lockstep under zoom_punch")
	var lights_mid := battle._combat_light.lights.size()
	battle._impact_polish.register_hit(battle, "hero", Vector2(5.2, 3.6), Vector2(5.2, 4.0), Vector2.LEFT, Vector2.LEFT, "fire", Color("#ff9852"), true, true, false)
	battle._update_combat_lighting(0.016)
	check(battle._combat_light.lights.size() == lights_mid, "ImpactPolish itself consumes ZERO _combat_light slots")

	# Let hitstop expire -> jitter clears
	for _i in 12:
		battle._process(0.016)
	check(battle._impact_polish.hitstop_jitter.is_empty(), "Hitstop jitter clears cleanly after hitstop ends")

	# Boss kill -> 38% woodblock dim + 1-frame kill-slash gleam!
	var dead_boss := boss.duplicate()
	dead_boss["hp"] = 0.0
	dead_boss["phase"] = "dead"
	battle.set_snapshot(_make_snap(map, [hero, dead_boss], [], 1, false))
	check(is_equal_approx(battle._impact_polish.impact_flash_dim, 0.38), "Boss kill triggers 38%% strong-contrast woodblock dim (got %.2f)" % battle._impact_polish.impact_flash_dim)
	check(battle._impact_polish.impact_flash_kill, "Boss kill activates 1-frame ivory diagonal kill-slash gleam")
	check(is_equal_approx(battle._impact_polish.current_backdrop_dim(), 0.38), "Current backdrop dim holds 38%% at onset")


func _test_scars_wave_lifecycle_and_reduced_motion(battle: Battle, map: Dictionary) -> void:
	var a := _unit("a", "Humans/Warlock/Pyromancer", "blue", Vector2(4.0, 4.0))
	var b := _unit("b", "Monsters/Undead/BoneReaper", "red", Vector2(6.5, 4.0))
	battle.set_snapshot(_make_snap(map, [a, b], [], 1))

	# Spawn frost + fire + crack scars on dry ground
	battle._impact_polish.register_hit(battle, "b", Vector2(6.5, 3.6), Vector2(6.5, 4.0), Vector2.RIGHT, Vector2.RIGHT, "ice", Color("#a6e3ff"), false, false, false)
	battle._impact_polish.register_hit(battle, "b", Vector2(6.5, 3.6), Vector2(6.5, 4.0), Vector2.RIGHT, Vector2.RIGHT, "fire", Color("#ff9852"), true, false, false)
	battle._impact_polish.register_hit(battle, "b", Vector2(6.5, 3.6), Vector2(6.5, 4.0), Vector2.RIGHT, Vector2.RIGHT, "blunt", Color("#e2c295"), true, true, false)
	check(battle._impact_polish.battle_scars.size() == 3, "Dry ground hits record 3 persistent battle scars (got %d)" % battle._impact_polish.battle_scars.size())

	# Water tiles must NOT receive ground scars
	battle._impact_surfaces[Vector2i(2, 2)] = "water"
	battle._impact_polish.register_hit(battle, "b", Vector2(2.4, 2.1), Vector2(2.4, 2.4), Vector2.RIGHT, Vector2.RIGHT, "fire", Color("#ff9852"), true, false, false)
	check(battle._impact_polish.battle_scars.size() == 3, "Water tiles skip persistent ground scars")

	# Reduced motion immediately clears bursts/debris/shockwaves/dim/zoom_punch/jitter
	battle.set_motion_enabled(false)
	check(battle._impact_polish.impact_bursts.is_empty(), "Reduced motion clears starbursts")
	check(battle._impact_polish.debris.is_empty(), "Reduced motion clears debris")
	check(battle._impact_polish.shockwaves.is_empty(), "Reduced motion clears shockwaves")
	check(is_zero_approx(battle._impact_polish.impact_flash_dim), "Reduced motion clears impact_flash_dim")
	check(is_zero_approx(battle._impact_polish.zoom_punch), "Reduced motion clears zoom_punch")
	check(battle._impact_polish.hitstop_jitter.is_empty(), "Reduced motion clears hitstop_jitter")
	battle.set_motion_enabled(true)

	# Wave transition clears persistent scars automatically
	battle.set_snapshot(_make_snap(map, [a, b], [], 2))
	check(battle._impact_polish.battle_scars.is_empty(), "Wave change clears previous wave's persistent battle scars")
